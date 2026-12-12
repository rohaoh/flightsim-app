// js/05-atc-auto.js: 자동 관제 (관제사 선행 교신, 이관, 안전 검사)
import Foundation

var AUTO_ONCE = Set<String>()
func autoOnce(_ k: String) -> Bool { if AUTO_ONCE.contains(k) { return false }; AUTO_ONCE.insert(k); return true }
func autoDrop(_ p: String) { for k in Array(AUTO_ONCE) where k.hasPrefix(p) { AUTO_ONCE.remove(k) } }
func autoCallAp(_ stn: String) -> String { return ATCData.callAp(ATCLogic.apFor(stn), A.controllers[stn]!) }
func autoFq(_ stn: String) -> String { return toFixed(T.freqOf(stn, ATCLogic.apFor(stn)), 3) }
let PENDING_TTL = 45000.0

/* ---------------- 공통: 관제사 선행 교신 ---------------- */
final class ATCAutoT {
    var enabled = true, log: [(t: Double, k: String)] = [], last = 0.0
    func free() -> Bool { return T.on && AC_OK() && !ATCAC.dead() && ATCLogic.connection() == "OK" && !T.busy && T.pending == nil }
    // 정보성 교신 (복창 불필요)
    @discardableResult func say(_ text: String, _ key: String? = nil) -> Bool {
        if let k = key, !autoOnce(k) { return false }
        A.later { A.atc(text, nil) }; note(key ?? text); return true
    }
    // 이관 지시 (복창 시 Turn 1 readback이 주파수를 바꾼다)
    @discardableResult func handoff(_ to: String, _ pre: String, _ key: String?) -> Bool {
        if let k = key, !autoOnce(k) { return false }
        let ap = ATCLogic.apFor(to), f = T.freqOf(to, ap)
        A.later {
            if T.pending != nil { return }
            T.handoff = ATCHandoff(to: to)
            let p = ATCPending("FREQ_CHANGE"); p.next = ATCLogic.STATE_FOR_STATION[to]; p.to = to; p.ap = ap; p.freq = f
            p.text = (!pre.isEmpty ? pre + " " : "") + "contact " + ATCData.callAp(ap, A.controllers[to]!) + " on " + toFixed(f, 3) + "."
            p.rb = toFixed(f, 3); p.station = T.station; p.t = dateNow(); p.auto = true
            T.pending = p; A.atc(p.text, nil); A.emit("clearance", ["pending": p])
        }
        note(key); return true
    }
    // 복창이 필요한 허가
    @discardableResult func clear(_ p: ATCPending, _ key: String?) -> Bool {
        if let k = key, !autoOnce(k) { return false }
        A.later {
            if T.pending != nil { return }
            p.station = T.station; p.t = dateNow(); p.auto = true
            T.pending = p; A.atc(p.text, nil); A.emit("clearance", ["pending": p])
        }
        note(key); return true
    }
    func note(_ k: String?) { log.append((t: dateNow(), k: k ?? "undefined")); if log.count > 60 { log.removeFirst() } }
    // 긴급 교신: 응답 대기/허가 대기와 상관없이 즉시 (우선순위 높음)
    func urgent(_ text: String, _ key: String? = nil) {
        if let k = key, !autoOnce(k) { return }
        if !T.on || !AC_OK() { return }
        A.atc(text, nil)
        A.warn(rxReplace(text, "^[^,]+, ", all: false) { _ in "" })
    }
}
let ATCAuto = ATCAutoT()

/* ---------------- 상태 추적 ---------------- */
var gateKey: String? = nil, parkT = 0.0, incT = 0.0, passSeen = false

/* ---------------- 자동 관제 (1Hz) ---------------- */
func autoTick() {
    if !T.on || !AC_OK() || !ATCAuto.enabled { return }
    let s = T.state, stn = T.station, air = ATCAC.air(), gs = ATCAC.gs(), now = dateNow(), L = ATCLogic
    // 복창 없는 허가 만료 → 다시 지시할 수 있게
    if let p = T.pending, now - p.t > PENDING_TTL {
        T.pending = nil; if p.type == "FREQ_CHANGE" { T.handoff = nil }
        if s.hasSuffix("_REQUESTED") { let pv = L.autoPrev; L.forceState(pv != nil && !pv!.hasSuffix("_REQUESTED") ? pv! : "PARKED") }
        A.sys("복창 없음 — " + p.type + " 허가 만료 (다시 요청하거나 관제사 재지시 대기)"); autoDrop("ho-"); autoDrop("cl-"); autoUIx()
    }
    autoSafety(s, stn, air, gs)
    if !ATCAuto.free() { return }
    // 1) 게이트 대기: 푸시백 안내
    if !air && s == "PARKED" && stn == "GROUND" && ATCAC.atGate() && gs < 0.5 {
        let g = st.gate!.n; if gateKey != g { gateKey = g; parkT = now }
        if now - parkT > 8000 && !(st.bd > 0) { ATCAuto.say(autoCallAp("GROUND") + ", gate " + g + ", advise ready for pushback.", "gate-" + g) }
    } else if !ATCAC.atGate() { gateKey = nil }
    // 3) 활주로 대기선 도착 → 정지 지시 + TOWER 이관
    if !air && s == "HOLD_SHORT" && stn == "GROUND" {
        let rw = (T.clearance?.runway).flatMap { $0.isEmpty ? nil : $0 } ?? RWY.departure(T.airport, ATCAC.dstIx()).name
        ATCAuto.handoff("TOWER", "hold short runway " + rw + ",", "ho-twr-dep")
    }
    // 4) 이륙 후 → DEPARTURE 이관 (AGL 150m 이상)
    if air && s == "AIRBORNE" && (stn == "TOWER" || stn == "GROUND") && ATCAC.agl() > 150 { ATCAuto.handoff("DEPARTURE", "", "ho-dep") }
    // 5) 출발 관제권 이탈 → CENTER
    if air && stn == "DEPARTURE" && L.expectedStation() == "CENTER" { ATCAuto.handoff("CENTER", "", "ho-ctr") }
    // 6) 목적지 접근 → APPROACH
    if air && stn == "CENTER" && L.expectedStation() == "APPROACH" { ATCAuto.handoff("APPROACH", "descend at pilot discretion,", "ho-app") }
    // 7) 접근 관제 → TOWER
    if air && stn == "APPROACH" && L.expectedStation() == "TOWER" { ATCAuto.handoff("TOWER", "", "ho-twr-arr") }
    // 8) TOWER: 최종 접근 중 착륙 허가 (조종사가 먼저 요청하지 않았을 때)
    if air && stn == "TOWER" && s == "APPROACH" && ATCAC.distTo(ATCAC.dstIx()) < L.TWR_R {
        let a = RWY.arrival(ATCAC.dstIx()); let p = ATCPending("LANDING"); p.next = "LANDING_CLEARED"; p.runway = a.name
        p.text = (WX?.windPhrase(ATCAC.dstIx()) ?? "wind calm") + ", runway " + a.name + ", cleared to land."; p.rb = "Cleared to land runway " + a.name
        ATCAuto.clear(p, "cl-land")
    }
    // 9) 착륙 후 활주로 이탈 → GROUND 이관
    if !air && s == "LANDED" && stn == "TOWER" && ATCAC.onRunway(0) == nil && gs < 15 { ATCAuto.handoff("GROUND", "runway vacated,", "ho-gnd-arr") }
    // 10) GROUND: 착륙 후 게이트 택싱 허가 (경로 포함, 복창 필요)
    if !air && s == "GROUND" && stn == "GROUND" && T.clearance == nil && gs < 12 && autoOnce("cl-taxiin") { A.later { if T.pending == nil { A.respond("TAXI_IN", "GROUND", ATCCheck(ok: false)) } } }
    autoUIx()
}

/* ---------------- 안전 검사 ---------------- */
func autoSafety(_ s: String, _ stn: String, _ air: Bool, _ gs: Double) {
    // 허가 없는 활주로 진입 / 이륙 활주
    if !air && ATCAC.onRunway(0) != nil && gs > 1.5 && !["TAKEOFF_CLEARED", "LANDED", "LANDING_CLEARED"].contains(s) && !(taxiCrossOnCleared?() ?? false) {
        if incT == 0 { incT = dateNow() }
        if dateNow() - incT > 700 { ATCAuto.urgent(T.cs() + ", stop immediately, you are not cleared onto the runway.", "inc") }
    } else if ATCAC.onRunway(30) == nil { incT = 0; autoDrop("inc") }
    // 택싱 정지선 통과 (TaxiGuide)
    let G = TaxiGuide
    if G.route != nil && G.passed && !passSeen { passSeen = true; if T.state != "TAKEOFF_CLEARED" { ATCAuto.urgent(T.cs() + ", hold position, you crossed the holding point without clearance.", "pass") } }
    if G.route == nil || !G.passed { passSeen = false; autoDrop("pass") }
    // 지상 과속 택싱 (활주로 밖 30kt 초과)
    if !air && ATCAC.onRunway(0) == nil && gs > 15.5 && ["TAXIING", "TAXI_CLEARED", "GROUND"].contains(s) { ATCAuto.urgent(T.cs() + ", reduce taxi speed.", "spd-" + String(Int(dateNow() / 60000))) }
}

/* ---------------- 패널: 공항별 유도로 지원 표시 + 자동 관제 표시 ---------------- */
var autoUIxK: String? = nil
func autoUIx() {
    guard let nt = document.getElementById("atcNt") else { return }
    var el = document.getElementById("atcAu")
    if el == nil { let e = document.createElement("div"); e.id = "atcAu"; e.className = "nt"; nt.parent?.insertBefore(e, nt.nextSibling); el = e }
    let sup = RW.enumerated().map { (i: Int, r: Rwy) -> String in r.sn + (NET.aps.contains(i) ? "" : " (미지원)") }.joined(separator: " · ")
    let k = sup + "|" + (ATCAuto.enabled ? "true" : "false")
    if autoUIxK == k && el!.parent != nil { return }; autoUIxK = k
    el!.textContent = "자동 관제 " + (ATCAuto.enabled ? "ON" : "OFF") + " · 유도로 안내: " + sup
}

func atc05_init() {
    A.on("state") { d in if (d["why"] as? String) == "sync" { AUTO_ONCE.removeAll(); gateKey = nil; parkT = 0 } }
    setInterval({ autoTick() }, 1000)
    /* ---------------- 이벤트 기반 자동 교신 ---------------- */
    A.on("pushbackComplete") { _ in if T.on && T.station == "GROUND" { setTimeout({ if ATCAuto.free() { ATCAuto.say("pushback complete, request taxi when ready.", "pbdone") } }, 1200) } }
    A.on("taxiTurn") { d in
        guard T.on, T.station == "GROUND", let t = d["turn"] as? TurnRec, t.dir != "STRAIGHT" else { return }
        if autoOnce("turn-" + jsNumberString(jsRound(t.s)) + "-" + (t.onto ?? "undefined")) {
            if T.busy || T.pending != nil { A.sys("회전 안내: " + (t.dir == "LEFT" ? "좌회전" : "우회전") + " → " + (t.onto ?? "undefined")); return }
            A.atc("turn " + t.dir.lowercased() + " onto " + (t.onto ?? "undefined") + ".", nil)
        }
    }
    A.on("taxiOffRoute") { _ in ATCAuto.urgent(T.cs() + ", you appear off the cleared route, hold position and request new routing.", "off-" + String(TaxiGuide.route != nil ? Int(TaxiGuide.route!.length) : 0)) }
    A.on("handoff") { d in
        if d["self"] != nil { return }; let to = (d["to"] as? String) ?? ""; autoDrop("cl-")
        setTimeout({
            if !T.on || T.station != to { return }
            if to == "TOWER" && T.state == "HOLD_SHORT" {
                let rw = (T.clearance?.runway).flatMap { $0.isEmpty ? nil : $0 } ?? RWY.departure(T.airport, ATCAC.dstIx()).name
                ATCAuto.say(autoCallAp("TOWER") + ", hold short runway " + rw + ", report ready for departure.", "c-twr")
            } else if to == "DEPARTURE" {
                let cur = Double(jsRound(ATCAC.altFt() / 1000)) * 1000, alt = Swift.max(6000, cur + 3000)
                let fl = alt >= 18000 ? "flight level " + jsNumberString(alt / 100) : jsNumberString(alt) + " feet"
                let p = ATCPending("CLIMB"); p.next = nil; p.alt = alt; p.text = autoCallAp("DEPARTURE") + ", radar contact, climb and maintain " + fl + "."; p.rb = "Climb and maintain " + fl
                ATCAuto.clear(p, "c-dep")
            } else if to == "CENTER" { ATCAuto.say(autoCallAp("CENTER") + ", radar contact, maintain present altitude.", "c-ctr") }
            else if to == "APPROACH" { let a = RWY.arrival(ATCAC.dstIx()); ATCAuto.say(autoCallAp("APPROACH") + ", expect visual approach runway " + a.name + ", report field in sight.", "c-app") }
            else if to == "TOWER" && ["APPROACH", "LANDING_CLEARED"].contains(T.state) { ATCAuto.say(autoCallAp("TOWER") + ", continue approach.", "c-twr-arr") }
        }, 1800)
    }
    A.on("airborne") { _ in if ATCLogic.autoPrev != "TAKEOFF_CLEARED" { ATCAuto.urgent(T.cs() + ", you departed without takeoff clearance, contact " + autoCallAp("TOWER") + " on " + autoFq("TOWER") + " immediately.", "to-noclr-" + jsNumberString(dateNow())) } }
    A.on("landed") { d in if d["cleared"] as? Bool != true { ATCAuto.urgent(T.cs() + ", you landed without clearance, vacate the runway and contact " + autoCallAp("GROUND") + ".", "ld-noclr-" + jsNumberString(dateNow())) } }
    /* ---------------- 푸시백 연동 ---------------- */
    let _acts = ATCLogic.actions
    ATCLogic.actions = {
        var Lx = _acts()
        if T.on && AC_OK() && T.station == "GROUND" && T.state == "PUSHBACK_CLEARED" && ATCAC.atGate() && !ATCAC.inPushback() && !T.pbDone { Lx.insert(ATCAction(type: "PB_START", label: "Start pushback (T)", why: nil), at: 0) }
        return Lx
    }
    let _req = A.request
    A.request = { type, opt in
        if type == "PB_START" { pbReq(); A.sys("조종사: 기존 푸시백 기능 실행 (pbReq)"); return ATCCheck(ok: true) }
        return _req(type, opt)
    }
    // 허가 없이 기존 푸시백(T 키 등)을 시작하면 Turn 1이 경고 — 여기서는 관제사 음성 경고 추가
    let _tick = A.tick
    A.tick = { _tick(); if T.on && AC_OK() && ATCAC.inPushback() && T.state == "PARKED" && T.station == "GROUND" { ATCAuto.urgent(T.cs() + ", pushback not approved, stop pushback and request clearance.", "pb-noclr") } }
    setTimeout({ autoUIx() }, 500)
    print("[AUTO] mixed ATC ready")
}
