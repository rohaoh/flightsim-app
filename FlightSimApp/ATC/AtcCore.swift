// js/02-atc-core.js: ATCIcon / ATCData / AC / RWY / ATCController / ATCLogic / ATCManager / UI
// (원본은 IIFE 안의 객체들. 이후 03~06 이 메서드를 감싸므로 해당 메서드는 클로저 프로퍼티로 둔다)
import Foundation

/* ---------------- ATCIcon ---------------- */
let ATCIconP: [String: String] = [
    "mic": "<rect x=\"9\" y=\"3\" width=\"6\" height=\"11\" rx=\"3\"/><path d=\"M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21M8.5 21h7\"/>",
    "spk": "<path d=\"M4 9.5h3.5L12 5.5v13l-4.5-4H4z\"/><path d=\"M15.5 9a4 4 0 0 1 0 6M18 6.5a7.5 7.5 0 0 1 0 11\"/>",
    "spkOff": "<path d=\"M4 9.5h3.5L12 5.5v13l-4.5-4H4z\"/><path d=\"M16 9.5l5 5M21 9.5l-5 5\"/>",
    "lang": "<path d=\"M3.5 6h9M8 4v2M5.5 6c.8 3.2 3 5.6 6 7M11 6c-.9 3.6-3.4 6.4-7 8\"/><path d=\"M13.5 20l3.5-9 3.5 9M14.8 17h4.4\"/>",
    "list": "<path d=\"M8 6h12M8 12h12M8 18h12\"/><circle cx=\"4\" cy=\"6\" r=\".9\"/><circle cx=\"4\" cy=\"12\" r=\".9\"/><circle cx=\"4\" cy=\"18\" r=\".9\"/>",
    "radio": "<path d=\"M12 13v8M8.5 21h7\"/><circle cx=\"12\" cy=\"10\" r=\"1.6\"/><path d=\"M8.6 6.6a4.8 4.8 0 0 0 0 6.8M15.4 6.6a4.8 4.8 0 0 1 0 6.8M5.8 3.8a8.8 8.8 0 0 0 0 12.4M18.2 3.8a8.8 8.8 0 0 1 0 12.4\"/>",
    "send": "<path d=\"M4 12l16-8-6 16-2.5-6.5z\"/><path d=\"M11.5 13.5L20 4\"/>",
    "left": "<path d=\"M17 20v-7a4 4 0 0 0-4-4H5\"/><path d=\"M9 5L5 9l4 4\"/>",
    "right": "<path d=\"M7 20v-7a4 4 0 0 1 4-4h8\"/><path d=\"M15 5l4 4-4 4\"/>",
    "straight": "<path d=\"M12 21V4M7 9l5-5 5 5\"/>",
    "warn": "<path d=\"M12 3.5L21.5 20h-19z\"/><path d=\"M12 10v4.5M12 17.3v.2\"/>",
    "stop": "<path d=\"M8.2 3h7.6L21 8.2v7.6L15.8 21H8.2L3 15.8V8.2z\"/><path d=\"M7.5 12h9\"/>",
    "down": "<path d=\"M12 4v15M6.5 13.5L12 19l5.5-5.5\"/>",
    "push": "<path d=\"M12 3v12M7.5 10.5L12 15l4.5-4.5\"/><path d=\"M5 20h14\"/>"]
func ATCIcon(_ k: String, _ cls: String? = nil) -> String {
    return "<svg class=\"aic" + (cls != nil && !cls!.isEmpty ? " " + cls! : "") + "\" viewBox=\"0 0 24 24\" aria-hidden=\"true\">" + (ATCIconP[k] ?? "") + "</svg>"
}
let LS_ON = "sim_atc_on", LS_OPEN = "sim_atc_open"

/* ---------------- ATCData ---------------- */
struct ATCStation { let id: String, short: String, name: String, local: Bool, duties: [String] }
final class ATCLogE { var t: Double, from: String, stn: String, fq: Double, text: String, old = false
    init(_ t: Double, _ from: String, _ stn: String, _ fq: Double, _ text: String) { self.t = t; self.from = from; self.stn = stn; self.fq = fq; self.text = text } }
final class ATCClear { var type: String, text: String, runway: String? = nil, gate: String? = nil, alt: Double? = nil, t: Double? = nil, route: Route? = nil
    init(_ type: String, _ text: String) { self.type = type; self.text = text } }
final class ATCPending {
    var type: String, next: String? = nil, gate: String? = nil, runway: String? = nil, text = "", rb = "", alt: Double? = nil
    var to: String? = nil, ap: Int? = nil, freq: Double? = nil, station: String = "", t: Double = 0
    var route: Route? = nil, hdg: Double? = nil, auto = false
    init(_ type: String) { self.type = type }
}
struct ATCHandoff { var to: String }
struct ATCCallsign { var tel = "", num = "", reg = "", airline = "" }

final class ATCDataT {
    let STATION_ORDER = ["GROUND", "TOWER", "DEPARTURE", "CENTER", "APPROACH"]
    let STATIONS: [String: ATCStation] = [
        "GROUND": ATCStation(id: "GROUND", short: "GND", name: "Ground", local: true, duties: ["푸시백 허가", "택싱 허가", "지상 이동 관제", "착륙 후 게이트 유도"]),
        "TOWER": ATCStation(id: "TOWER", short: "TWR", name: "Tower", local: true, duties: ["이륙 허가", "착륙 허가", "활주로 관리", "활주로 횡단"]),
        "DEPARTURE": ATCStation(id: "DEPARTURE", short: "DEP", name: "Departure", local: false, duties: ["이륙 후 상승 관제", "출발 경로", "항로 관제소 이관"]),
        "CENTER": ATCStation(id: "CENTER", short: "CTR", name: "Center", local: false, duties: ["순항 고도 관제", "항로 관제", "접근 관제소 이관"]),
        "APPROACH": ATCStation(id: "APPROACH", short: "APP", name: "Approach", local: false, duties: ["강하 관제", "접근 유도", "타워 이관"])]
    let FREQ: [String: [Double]] = ["GROUND": [121.900, 121.800, 121.750, 121.650, 121.700], "TOWER": [118.100, 118.300, 118.500, 118.700, 118.900], "DEPARTURE": [124.000, 124.200, 124.350, 124.500, 124.650], "CENTER": [132.450], "APPROACH": [119.100, 119.250, 119.400, 119.550, 119.700]]
    let STATES = ["PARKED", "PUSHBACK_REQUESTED", "PUSHBACK_CLEARED", "TAXI_REQUESTED", "TAXI_CLEARED", "TAXIING", "HOLD_SHORT", "TAKEOFF_REQUESTED", "TAKEOFF_CLEARED", "AIRBORNE", "DEPARTURE", "CENTER", "APPROACH", "LANDING_CLEARED", "LANDED", "GROUND"]
    let STATE_KO: [String: String] = ["PARKED": "주기 중", "PUSHBACK_REQUESTED": "푸시백 요청", "PUSHBACK_CLEARED": "푸시백 허가", "TAXI_REQUESTED": "택싱 요청", "TAXI_CLEARED": "택싱 허가", "TAXIING": "택싱 중", "HOLD_SHORT": "활주로 대기", "TAKEOFF_REQUESTED": "이륙 요청", "TAKEOFF_CLEARED": "이륙 허가", "AIRBORNE": "이륙", "DEPARTURE": "출발", "CENTER": "순항", "APPROACH": "접근", "LANDING_CLEARED": "착륙 허가", "LANDED": "착륙", "GROUND": "지상 (착륙 후)"]
    var on = false, station = "GROUND", airport = 0, state = "PARKED"
    var clearance: ATCClear? = nil      // 현재 유효한 허가
    var pending: ATCPending? = nil      // 관제사가 발부했지만 조종사 복창 전인 허가
    var handoff: ATCHandoff? = nil      // 관제사가 지시한 이관
    var pbDone = false, pbSeen = false, busy = false, log: [ATCLogE] = [], LOG_MAX = 200
    var callsign = ATCCallsign()
    var viewRev = 0.0, expected: String? = nil
    func freqOf(_ stn: String, _ ap: Int) -> Double { let a = FREQ[stn] ?? [0]; return a[Swift.min(a.count - 1, Swift.max(0, ap))] }
    func cs() -> String { return callsign.tel + " " + callsign.num }
    lazy var pushHook: (String, String, String?) -> ATCLogE = { [unowned self] a, b, c in self.pushBase(a, b, c) }
    @discardableResult func push(_ from: String, _ text: String, _ stn: String? = nil) -> ATCLogE { return pushHook(from, text, stn) }
    func pushBase(_ from: String, _ text: String, _ stn: String? = nil) -> ATCLogE {
        let e = ATCLogE(dateNow(), from, stn ?? station, freqOf(stn ?? station, airport), text); log.append(e)
        if log.count > LOG_MAX { log.removeSubrange(0..<(log.count - LOG_MAX)) }; return e
    }
    func callAp(_ ap: Int, _ c: ATCController) -> String { return (c.local ? (ap >= 0 && ap < RW.count ? RW[ap].sn + " " : "") : "") + c.name }
}
let ATCData = ATCDataT()
let T = ATCData

/* ---------------- 항공기 상태 읽기 ---------------- */
enum ATCAC {
    /// 82-net-atc 가 참가자 쪽에서 임시로 false 로 바꾼다 (원본: a.ok=()=>false)
    static var okHook: () -> Bool = { st != nil && P != nil && inMenu == 0 }
    static func ok() -> Bool { return okHook() }
    static func pos() -> V3 { return P.position }
    static func gs() -> Double { return hypot(st.v.x, st.v.z, 0) }
    static func air() -> Bool { return st.air }
    static func dead() -> Bool { return st.dead || st.ej }
    static func hdg() -> Double { let h = att().hd; return h.isNaN ? 0 : h }
    static func agl() -> Double { let p = P.position; return p.y - terrain(p.x, p.z) }
    static func altFt() -> Double { return P.position.y * 3.281 }
    static func atGate() -> Bool { return st.gate != nil }
    static func inPushback() -> Bool { return st.pb != nil }
    static func nearestAirport() -> (i: Int, d: Double) {
        let p = P.position; var b = -1, bd = 1e18
        for (i, r) in RW.enumerated() { let d = hypot(p.x - r.x, p.z - r.z, 0); if d < bd { bd = d; b = i } }
        return (b, bd)
    }
    static func distTo(_ i: Int) -> Double { if i < 0 || i >= RW.count { return 1e9 }; let r = RW[i], p = P.position; return hypot(p.x - r.x, p.z - r.z, 0) }
    static func depIx() -> Int { return st.dep ?? CFG.dep }
    static func dstIx() -> Int { return st.tgt }
    static func onRunway(_ m: Double = 0) -> Rwy? { let p = P.position; return rwAt(p.x, p.z, m) }
}

/* ---------------- 활주로 이름 ---------------- */
struct RwyPick { var rw: Rwy; var north: Bool; var name: String; var kind = "main", why = "", hw = 0.0, xw = 0.0 }
final class RwyT {
    // 기존 코드: 주 활주로 mkRwTex(...,'36',ts>0?'L':'R','18',ts>0?'R':'L'), 보조(RW2) RTf(ts)='36'+(ts>0?'R':'L')
    lazy var name: (Rwy?, Bool) -> String = { [unowned self] rw, north in self.nameBase(rw, north) }
    func nameBase(_ rw: Rwy?, _ north: Bool) -> String {
        guard let rw = rw else { return "—" }
        if ARW.contains(where: { $0 === rw }) { // ARW: 방위로 번호 계산
            var h = jsMod(atan2(rw.sh, -rw.ch) * 57.2958 + 360, 360); if !north { h = jsMod(h + 180, 360) }
            var n = Int(jsRound(h / 10)) % 36; if n == 0 { n = 36 }
            return padStart(String(n), 2, "0") + " (" + rw.id.replacingOccurrences(of: rw.p?.id ?? "", with: "") + ")"
        }
        let main = rw.p == nil, ts = main ? rw.ts : rw.p!.ts, L = main ? (ts > 0 ? "L" : "R") : (ts > 0 ? "R" : "L"), Rr = L == "L" ? "R" : "L"
        return north ? "36" + L : "18" + Rr
    }
    // 임시 배정 규칙: 목적지 방향으로 출발
    lazy var departure: (Int, Int) -> RwyPick = { [unowned self] ap, dst in self.departureBase(ap, dst) }
    func departureBase(_ ap: Int, _ dst: Int) -> RwyPick {
        let a = RW[ap], b: Rwy? = dst >= 0 && dst < RW.count ? RW[dst] : nil
        let north = b == nil || b === a ? true : (b!.z < a.z)
        return RwyPick(rw: a, north: north, name: self.name(a, north))
    }
    func arrival(_ ap: Int) -> RwyPick { let a = RW[ap], p = P.position; let north = p.z > a.z; return RwyPick(rw: a, north: north, name: name(a, north)) }
}
let RWY = RwyT()

/* ---------------- ATCController ---------------- */
final class ATCController {
    let id: String, short: String, name: String, local: Bool, duties: [String]
    var handles: [String]
    static var HANDLES: [String: [String]] = ["GROUND": ["PUSHBACK", "TAXI", "TAXI_IN", "FREQ_CHANGE"], "TOWER": ["TAKEOFF", "LANDING", "FREQ_CHANGE"], "DEPARTURE": ["CLIMB", "FREQ_CHANGE"], "CENTER": ["CLIMB", "FREQ_CHANGE"], "APPROACH": ["FREQ_CHANGE"]]
    init(_ d: ATCStation) { id = d.id; short = d.short; name = d.name; local = d.local; duties = d.duties; handles = ATCController.HANDLES[d.id] ?? [] }
    func freq(_ ap: Int) -> Double { return ATCData.freqOf(id, STN_AP(ap)) }
    func STN_AP(_ ap: Int) -> Int { return local ? ap : ap }
    func canHandle(_ type: String) -> Bool { return handles.contains(type) }
    func label(_ ap: Int) -> String { return ATCData.callAp(ap, self) }
}
var CTRL: [String: ATCController] = { var d: [String: ATCController] = [:]; for k in ATCData.STATION_ORDER { d[k] = ATCController(ATCData.STATIONS[k]!) }; return d }()

/* ---------------- ATCLogic ---------------- */
struct ATCCheck { var ok = false, reason: String? = nil, atc: String? = nil, silent = false, to: String? = nil, selfTune = false
    init(ok: Bool, reason: String? = nil, atc: String? = nil, silent: Bool = false, to: String? = nil) { self.ok = ok; self.reason = reason; self.atc = atc; self.silent = silent; self.to = to } }
struct ATCAction { var type: String, label: String, why: String? = nil, rb = false }
// 허용된 상태 전환
let TRANS: [String: [String]] = ["PARKED": ["PUSHBACK_REQUESTED", "TAXI_REQUESTED", "HOLD_SHORT", "AIRBORNE"], "PUSHBACK_REQUESTED": ["PUSHBACK_CLEARED", "PARKED"], "PUSHBACK_CLEARED": ["TAXI_REQUESTED", "PARKED"],
    "TAXI_REQUESTED": ["TAXI_CLEARED", "PARKED", "PUSHBACK_CLEARED", "GROUND"], "TAXI_CLEARED": ["TAXIING", "HOLD_SHORT", "PARKED"], "TAXIING": ["HOLD_SHORT", "TAXI_CLEARED", "PARKED", "AIRBORNE"],
    "HOLD_SHORT": ["TAKEOFF_REQUESTED", "TAXIING", "AIRBORNE"], "TAKEOFF_REQUESTED": ["TAKEOFF_CLEARED", "HOLD_SHORT"], "TAKEOFF_CLEARED": ["AIRBORNE", "HOLD_SHORT"],
    "AIRBORNE": ["DEPARTURE", "CENTER", "APPROACH", "LANDED"], "DEPARTURE": ["CENTER", "APPROACH", "LANDED"], "CENTER": ["APPROACH", "DEPARTURE", "LANDED"], "APPROACH": ["LANDING_CLEARED", "CENTER", "LANDED"],
    "LANDING_CLEARED": ["LANDED", "APPROACH"], "LANDED": ["GROUND", "AIRBORNE"], "GROUND": ["PARKED", "TAXIING", "AIRBORNE", "GROUND"]]
var ONCE = Set<String>()

final class ATCLogicT {
    let RANGE_LOCAL = 9000.0       // GROUND/TOWER 수신 범위 (m)
    let TWR_R = 6500.0, APP_R = 12000.0, DEP_R = 7000.0
    let STATE_FOR_STATION: [String: String] = ["DEPARTURE": "DEPARTURE", "CENTER": "CENTER", "APPROACH": "APPROACH"]
    lazy var check: (String, String?) -> ATCCheck = { [unowned self] t, s in self.checkBase(t, s) }
    lazy var actions: () -> [ATCAction] = { [unowned self] in self.actionsBase() }
    // 관제소별 담당 공항
    func apFor(_ stn: String) -> Int {
        if !ATCAC.ok() { return T.airport }
        let dep = ATCAC.depIx(), dst = ATCAC.dstIx()
        if stn == "DEPARTURE" { return dep }; if stn == "APPROACH" { return dst }; if stn == "CENTER" { return T.airport }
        if ATCAC.air() { return ATCAC.distTo(dst) < ATCAC.distTo(dep) ? dst : dep }
        let n = ATCAC.nearestAirport().i; return n < 0 ? T.airport : n
    }
    func once(_ k: String) -> Bool { if ONCE.contains(k) { return false }; ONCE.insert(k); return true }
    func clearOnce(_ prefix: String) { for k in Array(ONCE) where k.hasPrefix(prefix) { ONCE.remove(k) } }
    @discardableResult func setState(_ s: String, _ why: String? = nil) -> Bool {
        if s == T.state { return true }
        let ok = (TRANS[T.state] ?? []).contains(s)
        if !ok { print("[ATC] 거부된 상태 전환", T.state, "→", s, why ?? ""); return false }
        let pv = T.state; T.state = s; ATCManager.emit("state", ["state": s, "why": why as Any]); if pv != s { autoPrev = pv }; return true
    }
    var autoPrev: String? = nil   // 05-atc-auto: ATCAuto._prev
    func forceState(_ s: String) { autoPrev = T.state; T.state = s; ATCManager.emit("state", ["state": s, "why": "sync"]) }
    func connection() -> String {
        if !T.on { return "OFF" }; if !ATCAC.ok() { return "IDLE" }; if ATCAC.dead() { return "LOST" }
        let c = CTRL[T.station]!; if c.local && ATCAC.distTo(T.airport) > RANGE_LOCAL { return "RANGE" }; return "OK"
    }
    // 현재 항공기 상황에서 담당해야 할 관제소 (이관 판단용)
    func expectedStation() -> String {
        if !ATCAC.ok() { return T.station }
        let air = ATCAC.air(), s = T.state
        if !air {
            if ["HOLD_SHORT", "TAKEOFF_REQUESTED", "TAKEOFF_CLEARED"].contains(s) { return T.station == "GROUND" ? "TOWER" : T.station }
            if s == "LANDED" { return ATCAC.onRunway(0) != nil || ATCAC.gs() > 15 ? "TOWER" : "GROUND" }
            return "GROUND"
        }
        let dep = ATCAC.depIx(), dst = ATCAC.dstIx(), dd = ATCAC.distTo(dep), dt = ATCAC.distTo(dst), agl = ATCAC.agl()
        if dst != dep && dt < TWR_R && ["APPROACH", "LANDING_CLEARED"].contains(s) { return "TOWER" }
        if dst != dep && dt < APP_R && !(dd < DEP_R && ["AIRBORNE", "DEPARTURE"].contains(s)) { return "APPROACH" }
        if dd < DEP_R && agl < 1500 / 3.281 && ["AIRBORNE", "TAKEOFF_CLEARED"].contains(s) && T.station == "TOWER" { return agl > 120 ? "DEPARTURE" : "TOWER" }
        if dd < DEP_R && ["AIRBORNE", "DEPARTURE"].contains(s) { return "DEPARTURE" }
        return "CENTER"
    }
    // 조종사 요청 목록
    func actionsBase() -> [ATCAction] {
        var L: [ATCAction] = []; if !T.on || !ATCAC.ok() { return L }
        let s = T.state, stn = T.station, air = ATCAC.air()
        if T.pending != nil { L.append(ATCAction(type: "READBACK", label: "복창 (Readback)", why: nil, rb: true)) }
        func add(_ type: String, _ label: String, _ why: String? = nil) { L.append(ATCAction(type: type, label: label, why: why)) }
        if stn == "GROUND" && !air {
            if s == "PARKED" { add("PUSHBACK", "Request pushback", ATCAC.atGate() ? nil : "게이트에 있을 때만") }
            if s == "PARKED" || s == "PUSHBACK_CLEARED" { add("TAXI", "Request taxi", taxiBlock()) }
            if s == "GROUND" { add("TAXI_IN", "Request taxi to gate") }
        }
        if stn == "TOWER" { if s == "HOLD_SHORT" { add("TAKEOFF", "Request takeoff") }; if s == "APPROACH" { add("LANDING", "Request landing") } }
        if (stn == "DEPARTURE" || stn == "CENTER") && air { add("CLIMB", "Request climb") }
        let exp = expectedStation(); add("FREQ_CHANGE", "Request frequency change", T.handoff != nil ? nil : exp == stn ? "현재 관제소 유지" : nil)
        return L
    }
    func taxiBlock() -> String? {
        if ATCAC.inPushback() { return "푸시백 진행 중" }; if ATCAC.atGate() { return "게이트 — 푸시백 먼저" }; if ATCAC.onRunway(0) != nil { return "활주로 위" }; return nil
    }
    // 요청 검사
    func checkBase(_ type: String, _ sOv: String?) -> ATCCheck {
        if !T.on { return ATCCheck(ok: false, reason: "ATC OFF") }; if !ATCAC.ok() { return ATCCheck(ok: false, reason: "비행 중이 아님") }
        let cn = connection(); if cn == "RANGE" { return ATCCheck(ok: false, reason: "no response", silent: true) }; if cn != "OK" { return ATCCheck(ok: false, reason: "통신 불가") }
        if T.busy { return ATCCheck(ok: false, reason: "standby", atc: "Station calling, standby.") }
        if type == "READBACK" { return T.pending != nil ? ATCCheck(ok: true) : ATCCheck(ok: false, reason: "복창할 허가 없음") }
        let c = CTRL[T.station]!
        if !c.canHandle(type) {
            let to = ownerOf(type)
            return ATCCheck(ok: false, reason: "wrong station", atc: to != nil ? "Contact " + ATCData.callAp(apFor(to!), CTRL[to!]!) + " on " + toFixed(T.freqOf(to!, apFor(to!)), 3) + " for that request." : "Unable.")
        }
        let s = sOv ?? T.state, air = ATCAC.air(), gs = ATCAC.gs()
        func no(_ m: String) -> ATCCheck { return ATCCheck(ok: false, atc: m) }
        switch type {
        case "PUSHBACK":
            if air { return no("Unable, you are airborne.") }; if s != "PARKED" { return no("Unable pushback in current phase (" + s + ").") }
            if !ATCAC.atGate() { return no("Unable, you are not at a gate.") }; if ATCAC.inPushback() { return no("Pushback already in progress.") }
            if gs > 1 { return no("Unable, stop the aircraft first.") }; return ATCCheck(ok: true)
        case "TAXI":
            if air { return no("Unable, you are airborne.") }; if !["PARKED", "PUSHBACK_CLEARED"].contains(s) { return no("Unable taxi in current phase (" + s + ").") }
            let b = taxiBlock()
            if b == "푸시백 진행 중" { return no("Standby, complete pushback first.") }
            if b != nil { return no(ATCAC.atGate() ? "Pushback required before taxi. Request pushback." : "Unable, you are on the runway.") }
            if s == "PUSHBACK_CLEARED" && T.pbSeen && !T.pbDone { return no("Report pushback complete first.") }
            if ATCAC.nearestAirport().d > 4500 { return no("Unable, you are not at the airport.") }
            return ATCCheck(ok: true)
        case "TAXI_IN":
            if air || s != "GROUND" { return no("Unable taxi to gate in current phase.") }; if ATCAC.onRunway(0) != nil { return no("Vacate the runway first.") }; return ATCCheck(ok: true)
        case "TAKEOFF":
            if air { return no("Unable, you are airborne.") }; if s != "HOLD_SHORT" { return no("Unable, report holding short of the runway.") }
            if gs > 2 { return no("Unable, stop the aircraft at the holding point.") }
            if runwayOccupied() { return no("Hold position, runway occupied.") }; return ATCCheck(ok: true)
        case "LANDING":
            if !air { return no("Unable, you are on the ground.") }; if s != "APPROACH" { return no("Unable, not on approach.") }
            if ATCAC.distTo(ATCAC.dstIx()) > TWR_R * 1.6 { return no("Continue approach, too far for landing clearance.") }; return ATCCheck(ok: true)
        case "CLIMB":
            if !air { return no("Unable, you are on the ground.") }; return ATCCheck(ok: true)
        case "FREQ_CHANGE":
            if T.handoff != nil { return ATCCheck(ok: true) }
            let e = expectedStation(); if e == T.station { return no("Remain this frequency.") }; return ATCCheck(ok: true, to: e)
        default: break
        }
        return ATCCheck(ok: false, reason: "unknown")
    }
    func ownerOf(_ type: String) -> String? { for k in ATCData.STATION_ORDER { if CTRL[k]!.canHandle(type) && type != "FREQ_CHANGE" { return k } }; return nil }
    // 다른 항공기 데이터가 기존 코드에 없음 → 현재 점유자는 없음.
    func runwayOccupied() -> Bool { return false }
}
let ATCLogic = ATCLogicT()

/* ---------------- ATCManager ---------------- */
var atcListeners: [String: [(id: Int, f: ([String: Any]) -> Void)]] = [:]
var atcListenerId = 0
let PILOT_TXT: [String: ([String: Any]) -> String] = ["PUSHBACK": { _ in "Request pushback" }, "TAXI": { _ in "Request taxi" }, "TAXI_IN": { _ in "Request taxi to gate" }, "TAKEOFF": { _ in "Holding short, ready for departure" }, "LANDING": { _ in "Request landing" }, "CLIMB": { _ in "Request climb" }, "FREQ_CHANGE": { _ in "Request frequency change" }]

final class ATCManagerT {
    var _st: FlightState? = nil, _air: Bool? = nil, _timer: TimerID? = nil, _pend: TimerID? = nil
    var _opt: Double? = nil  // A._opt.alt
    // 이후 모듈(03~06)이 감싸는 메서드들
    lazy var respond: (String, String, ATCCheck) -> Void = { [unowned self] a, b, c in self.respondBase(a, b, c) }
    lazy var readback: (String?) -> ATCCheck = { [unowned self] t in self.readbackBase(t) }
    lazy var request: (String, [String: Any]?) -> ATCCheck = { [unowned self] t, o in self.requestBase(t, o) }
    lazy var atc: (String, String?) -> Void = { [unowned self] t, s in self.atcBase(t, s) }
    lazy var pilot: (String) -> Void = { [unowned self] t in self.pilotBase(t) }
    lazy var sys: (String) -> Void = { [unowned self] t in self.sysBase(t) }
    lazy var tick: () -> Void = { [unowned self] in self.tickBase() }
    lazy var sync: (Bool) -> Void = { [unowned self] f in self.syncBase(f) }
    let data = T, controllers = CTRL, logic = ATCLogic

    @discardableResult func on(_ ev: String, _ f: @escaping ([String: Any]) -> Void) -> () -> Void {
        atcListenerId += 1; let id = atcListenerId; atcListeners[ev, default: []].append((id, f))
        return { atcListeners[ev]?.removeAll { $0.id == id } }
    }
    func emit(_ ev: String, _ d: [String: Any] = [:]) { for l in atcListeners[ev] ?? [] { l.f(d) }; if ev != "tick" { UI.dirty = true } }
    func initAtc() {
        if _timer != nil { return }
        T.on = LS.get(LS_ON) == "1"
        _timer = setInterval({ self.tick() }, 250); UI.initUI(); emit("init"); print("[ATC] initialized", T.on ? "ON" : "OFF")
    }
    lazy var setOn: (Bool) -> Void = { [unowned self] v in self.setOnBase(v) }
    func setOnBase(_ v: Bool) {
        if T.on == v { return }; T.on = v; LS.set(LS_ON, v ? "1" : "0")
        if v { _st = nil; sync(true); sys("ATC ON — " + stationLabel() + " " + freqStr()) } else { clearTimeout(_pend); T.busy = false; T.pending = nil; T.handoff = nil; sys("ATC OFF — 기존 비행은 그대로 동작") }
        emit("power", ["on": v])
    }
    func stationLabel() -> String { return ATCData.callAp(T.airport, CTRL[T.station]!) }
    func freqStr() -> String { return toFixed(T.freqOf(T.station, T.airport), 3) }
    func sysBase(_ text: String) { T.push("SYS", text); emit("msg") }
    func warn(_ text: String, _ key: String? = nil) { if let k = key, !ATCLogic.once(k) { return }; T.push("WARN", text); emit("msg"); toast("ATC: " + text, "w") }
    func atcBase(_ text: String, _ stn: String? = nil) { T.push("ATC", T.cs() + ", " + text, stn); emit("msg") }
    func pilotBase(_ text0: String) {
        var text = text0.trimmingCharacters(in: .whitespacesAndNewlines)
        while let l = text.last, l == "." || l == "," || l.isWhitespace { text.removeLast() }
        let has = !T.callsign.num.isEmpty && text.lowercased().contains(T.callsign.num)
        T.push("PILOT", has ? text : text + ", " + T.cs()); emit("msg")
    }
    func updateCallsign() {
        let t = ACI >> 1 < ACT.count ? ACT[ACI >> 1] : ACT[0], li = t.al[ACI & 1], l = li < ACL.count ? ACL[li] : ACL[0]
        var h: UInt32 = 0; let s = l.r + "|" + jsNumberString(SEED)
        for u in s.utf16 { h = (h &* 31 &+ UInt32(u)) }
        T.callsign = ATCCallsign(tel: String(l.n.split(separator: " ", omittingEmptySubsequences: false).first ?? ""), num: String(100 + Int(h % 900)), reg: l.r, airline: l.n)
    }
    // 리셋/새 비행 감지 시 실제 항공기 상태로 관제 상태 재구성
    func syncBase(_ force: Bool) {
        if !ATCAC.ok() { return }; if !force && _st === st { return }
        _st = st; _air = ATCAC.air()
        clearTimeout(_pend); T.busy = false; T.pending = nil; T.handoff = nil; T.clearance = nil; T.pbDone = false; T.pbSeen = false; ONCE.removeAll(); updateCallsign()
        let na = ATCAC.nearestAirport(); T.airport = na.i < 0 ? 0 : na.i
        if ATCAC.air() {
            let d = ATCAC.distTo(ATCAC.dstIx())
            if d < ATCLogic.APP_R && ATCAC.dstIx() != ATCAC.depIx() { T.station = "APPROACH"; ATCLogic.forceState("APPROACH") } else { T.station = "CENTER"; ATCLogic.forceState("CENTER") }
            T.airport = ATCAC.dstIx()
        } else if ATCAC.onRunway(0) != nil {
            T.station = "TOWER"; ATCLogic.forceState("HOLD_SHORT"); T.clearance = ATCClear("LINEUP", "Lined up on runway")
        } else { T.station = "GROUND"; ATCLogic.forceState("PARKED") }
        if T.on { sys("비행 상태 동기화: " + T.state + " · " + stationLabel()) }
    }
    // 조종사 요청
    func requestBase(_ type: String, _ opt: [String: Any]?) -> ATCCheck {
        if !T.on { return ATCCheck(ok: false, reason: "ATC OFF") }
        let r = ATCLogic.check(type, nil), say = PILOT_TXT[type]
        if type == "READBACK" { if !r.ok { return r }; return readback(opt?["text"] as? String) }
        let typed = opt?["text"] as? String
        if (say != nil || (typed != nil && !typed!.isEmpty)) && r.reason != "no response" && type != "READBACK" { pilot(typed != nil && !typed!.isEmpty ? typed! : say!(opt ?? [:])) }
        if !r.ok {
            if r.silent {
                if type == "FREQ_CHANGE" {
                    let to = ATCLogic.expectedStation()
                    if to != T.station {
                        let from = T.station, tap = ATCLogic.apFor(to); T.station = to; T.airport = tap; T.pending = nil; T.handoff = nil
                        if let nx = ATCLogic.STATE_FOR_STATION[to] { ATCLogic.setState(nx, "self-tune") }
                        sys("응답 없음 — 조종사가 직접 주파수 변경: " + CTRL[from]!.short + " → " + CTRL[to]!.short + " " + toFixed(T.freqOf(to, tap), 3)); emit("handoff", ["from": from, "to": to, "self": 1])
                        var rr = ATCCheck(ok: true); rr.selfTune = true; return rr
                    }
                }
                sys("응답 없음 — " + stationLabel() + " 수신 범위 밖"); return r
            }
            if r.reason == "standby" { atc(r.atc ?? "", nil); return r }
            later { self.atc(r.atc ?? ("Unable. " + (r.reason ?? "")), nil); self.emit("reject", ["type": type]) }; return r
        }
        let prev = T.state
        if type == "PUSHBACK" { ATCLogic.setState("PUSHBACK_REQUESTED") }
        if type == "TAXI" { ATCLogic.setState("TAXI_REQUESTED") }
        if type == "TAKEOFF" { ATCLogic.setState("TAKEOFF_REQUESTED") }
        later { self.respond(type, prev, r) }; return ATCCheck(ok: true)
    }
    func later(_ f: @escaping () -> Void) {
        T.busy = true; UI.dirty = true; clearTimeout(_pend)
        let rr: Double = random()
        _pend = setTimeout({ T.busy = false; f(); UI.dirty = true }, 900 + rr * 700)
    }
    // 관제사 응답: 허가를 발부하고 조종사 복창을 기다린다
    func respondBase(_ type: String, _ prev: String, _ r: ATCCheck) {
        let ap = T.airport
        // 응답 지연 중 항공기 상태가 바뀌었으면 다시 검사
        let again = ATCLogic.check(type, prev)
        if !again.ok && again.reason != "standby" { if T.state.hasSuffix("_REQUESTED") { ATCLogic.forceState(prev) }; atc(again.atc ?? "Unable.", nil); return }
        switch type {
        case "PUSHBACK":
            let g = st.gate; let p = ATCPending(type); p.next = "PUSHBACK_CLEARED"; p.gate = g?.n
            p.text = "pushback approved" + (g != nil ? " from gate " + g!.n : "") + ". Advise ready for taxi."; p.rb = "Pushback approved"; T.pending = p
        case "TAXI":
            let d = RWY.departure(ap, ATCAC.dstIx()); let p = ATCPending(type); p.next = "TAXI_CLEARED"; p.runway = d.name
            p.text = "taxi to holding point runway " + d.name + ". Hold short of runway " + d.name + "."; p.rb = "Taxi to holding point runway " + d.name + ", hold short runway " + d.name; T.pending = p
        case "TAXI_IN":
            let g = tgGate(); let p = ATCPending(type); p.next = "GROUND"; p.gate = g?.n
            p.text = "taxi to " + (g != nil ? "gate " + g!.n : "the apron") + "."; p.rb = "Taxi to " + (g != nil ? "gate " + g!.n : "the apron"); T.pending = p
        case "TAKEOFF":
            let rw = ATCAC.onRunway(60) ?? RW[ap], north = ATCAC.hdg() < 90 || ATCAC.hdg() > 270, n = RWY.name(rw, north)
            let p = ATCPending(type); p.next = "TAKEOFF_CLEARED"; p.runway = n
            p.text = (WX != nil ? WX!.windPhrase(ap) : "wind calm") + ", runway " + n + ", cleared for takeoff."; p.rb = "Cleared for takeoff runway " + n; T.pending = p
        case "LANDING":
            let a = RWY.arrival(ATCAC.dstIx()); let p = ATCPending(type); p.next = "LANDING_CLEARED"; p.runway = a.name
            p.text = (WX != nil ? WX!.windPhrase(ATCAC.dstIx()) : "wind calm") + ", runway " + a.name + ", cleared to land."; p.rb = "Cleared to land runway " + a.name; T.pending = p
        case "CLIMB":
            let cur = jsRound(ATCAC.altFt() / 1000) * 1000, tgt = Swift.min(41000, cur + (cur < 10000 ? 3000 : 4000)), fl = tgt >= 18000 ? "flight level " + jsNumberString(tgt / 100) : jsNumberString(tgt) + " feet"
            let p = ATCPending(type); p.alt = tgt; p.text = "climb and maintain " + fl + "."; p.rb = "Climb and maintain " + fl; T.pending = p
        case "FREQ_CHANGE":
            let to = T.handoff != nil ? T.handoff!.to : (r.to ?? ""), tap = ATCLogic.apFor(to), fq = T.freqOf(to, tap)
            let p = ATCPending(type); p.next = ATCLogic.STATE_FOR_STATION[to]; p.to = to; p.ap = tap; p.freq = fq
            p.text = "contact " + ATCData.callAp(tap, CTRL[to]!) + " on " + toFixed(fq, 3) + "."; p.rb = toFixed(fq, 3); T.pending = p
        default: break
        }
        if let p = T.pending { p.station = T.station; p.t = dateNow(); atc(p.text, nil); emit("clearance", ["pending": p]) }
    }
    func readbackBase(_ tx: String?) -> ATCCheck {
        guard let c = T.pending else { return ATCCheck(ok: false) }
        if c.station != T.station { T.pending = nil; return ATCCheck(ok: false) }
        pilot(tx != nil && !tx!.isEmpty ? tx! : c.rb); T.pending = nil
        if c.type == "FREQ_CHANGE" {
            let from = T.station; T.station = c.to ?? T.station; T.handoff = nil; if let a = c.ap { T.airport = a }
            if let nx = c.next, T.state != nx { ATCLogic.setState(nx, "handoff") }
            if c.to == "GROUND" && T.state == "LANDED" { ATCLogic.setState("GROUND", "handoff") }
            sys("주파수 변경: " + CTRL[from]!.short + " → " + CTRL[c.to ?? T.station]!.short + " " + freqStr() + " (이전 교신 기록 유지)"); emit("handoff", ["from": from, "to": c.to ?? ""]); return ATCCheck(ok: true)
        }
        if let nx = c.next { ATCLogic.setState(nx, "readback") }
        let cl = ATCClear(c.type, c.text); cl.runway = c.runway; cl.gate = c.gate; cl.alt = c.alt; cl.t = dateNow(); T.clearance = cl
        if c.type == "PUSHBACK" { T.pbDone = false; T.pbSeen = false; sys("허가만 발부됨 — 실제 푸시백은 기존 푸시백 기능(T / MCDU ATC <PUSHBACK)으로 직접 시작") }
        if c.type == "TAXI" { sys("택싱 허가 — 항공기는 자동으로 움직이지 않음. 직접 지상 이동") }
        if c.type == "TAKEOFF" { sys("이륙 허가 — 스로틀은 직접 조작") }
        if c.type == "LANDING" { sys("착륙 허가 — 착륙은 직접 조종") }
        emit("cleared", ["clearance": cl]); return ATCCheck(ok: true)
    }
    // 항공기 상태 모니터링 (4Hz, 렌더 루프와 분리)
    func tickBase() {
        if !ATCAC.ok() { UI.render(); return }
        if _st !== st { sync(false) }
        if !T.on { UI.render(); return }
        if ATCAC.dead() { if ATCLogic.once("dead") { warn("통신 두절 — 항공기 손상") }; UI.render(); return }
        let s = T.state, air = ATCAC.air(), gs = ATCAC.gs(), wasAir = _air; _air = air
        // 푸시백: 기존 시스템(st.pb) 진행 감지
        if ATCAC.inPushback() { T.pbSeen = true; if s != "PUSHBACK_CLEARED" && ATCLogic.once("pb-noclr") { warn("푸시백 허가 없이 푸시백 시작됨") } }
        else if T.pbSeen && !T.pbDone && !ATCAC.atGate() { T.pbDone = true; sys("푸시백 완료 감지"); emit("pushbackComplete") }
        // 지상 이동
        if !air {
            if s == "TAXI_CLEARED" && gs > 2 && !ATCAC.inPushback() { ATCLogic.setState("TAXIING", "moving") }
            if (s == "TAXIING" || s == "TAXI_CLEARED") && gs < 1 && ATCAC.onRunway(0) == nil && ATCAC.onRunway(90) != nil && !(taxiCrossSuppress?() ?? false) {
                if ATCLogic.setState("HOLD_SHORT", "stopped near runway") { sys("활주로 대기 위치 정지 감지 — TOWER 이관 필요"); ATCLogic.clearOnce("rwy-") }
            }
            if ["PARKED", "PUSHBACK_CLEARED", "PUSHBACK_REQUESTED", "TAXI_REQUESTED"].contains(s) && gs > 3 && !ATCAC.inPushback() && ATCLogic.once("mv-" + s) { warn("택싱 허가 없이 이동 중") }
            if ATCAC.onRunway(0) != nil && !["TAKEOFF_CLEARED", "LANDED", "HOLD_SHORT"].contains(s) && gs > 1 && !(taxiCrossOnCleared?() ?? false) && ATCLogic.once("rwy-" + s) { warn("허가 없이 활주로 진입") }
            if s == "GROUND" && ATCAC.atGate() && gs < 0.5 { ATCLogic.setState("PARKED", "at gate"); sys("게이트 도착 — 주기 완료"); T.clearance = nil }
            if s == "LANDED" && ATCAC.onRunway(0) == nil && gs < 15 && ATCLogic.once("vacated") { sys("활주로 이탈 완료 — GROUND 이관 가능") }
        }
        // 이륙 / 착륙 감지 (항공기 실제 상태 기반)
        if air && wasAir == false { if s != "TAKEOFF_CLEARED" { warn("이륙 허가 없이 이륙함", "to-" + jsNumberString(dateNow())) }; ATCLogic.forceState("AIRBORNE"); T.clearance = nil; emit("airborne") }
        if !air && wasAir == true {
            let ok = s == "LANDING_CLEARED"; if !ok { warn("착륙 허가 없이 착지함") }
            ATCLogic.forceState("LANDED"); T.clearance = nil; T.airport = ATCAC.nearestAirport().i; ONCE.remove("vacated"); emit("landed", ["cleared": ok])
        }
        // 이관 가능 여부 표시
        let e = ATCLogic.expectedStation(); T.expected = e
        if T.station != "CENTER" && T.pending == nil { let a = ATCLogic.apFor(T.station); if a >= 0 { T.airport = a } }
        UI.render()
    }
}
let ATCManager = ATCManagerT()
var taxiCrossSuppress: (() -> Bool)? = nil
var taxiCrossOnCleared: (() -> Bool)? = nil
var atcLogView: (([ATCLogE], (String) -> String) -> String)? = nil

/* ---------------- UI ---------------- */
final class ATCUI {
    var dirty = true, _k = "", el: [String: El] = [:]
    func initUI() {
        for k in ["atcP", "atcH", "atcDot", "atcSum", "atcOn", "atcSt", "atcFq", "atcCs", "atcPh", "atcCl", "atcCn", "atcLg", "atcRq", "atcNt"] { if let e = document.getElementById(k) { el[k] = e } }
        guard let P0 = el["atcP"], let H = el["atcH"], let On = el["atcOn"], let Rq = el["atcRq"] else { return }
        if let hi = document.getElementById("atcHi") { hi.innerHTML = ATCIcon("radio") }
        if LS.get(LS_OPEN) == "1" { P0.classList.add("open") }
        H.addEventListener("click") { ev in
            if ev.target === On { return }; P0.classList.toggle("open"); LS.set(LS_OPEN, P0.classList.contains("open") ? "1" : "0")
        }
        On.addEventListener("click") { ev in ev.stopPropagation(); ATCManager.setOn(!T.on) }
        Rq.addEventListener("click") { ev in guard let b = ev.target?.closest("button"), !b.disabled else { return }; _ = ATCManager.request(b.dataset["t"] ?? "", nil) }
        // 패널 안의 터치/클릭이 기존 화면 터치 조작으로 새지 않도록
        for t in ["pointerdown", "touchstart", "mousedown", "wheel"] { P0.addEventListener(t) { ev in ev.stopPropagation() } }
        dirty = true; render()
    }
    func render() {
        guard let P0 = el["atcP"], let On = el["atcOn"], let Dot = el["atcDot"], let Sum = el["atcSum"], let St = el["atcSt"], let Fq = el["atcFq"], let Cs = el["atcCs"], let Ph = el["atcPh"], let Cl = el["atcCl"], let Cn = el["atcCn"], let Lg = el["atcLg"], let Rq = el["atcRq"], let Nt = el["atcNt"] else { return }
        let cn = ATCLogic.connection(), c = CTRL[T.station]!, fq = toFixed(T.freqOf(T.station, T.airport), 3)
        let acts = ATCLogic.actions()
        var key = [T.on ? "true" : "false", T.station, String(T.airport), T.state, cn, T.busy ? "true" : "false"].joined(separator: "|")
        key += "|" + (T.pending != nil ? jsNumberString(T.pending!.t) : "") + "|" + (T.clearance?.t != nil ? jsNumberString(T.clearance!.t!) : "") + "|" + String(T.log.count) + "|" + String(Int(T.viewRev))
        key += "|" + (T.expected ?? "") + "|" + T.callsign.num + "|" + acts.map { $0.type + ($0.why ?? "") }.joined(separator: ",")
        if key == _k && !dirty { return }; _k = key; dirty = false
        P0.classList.toggle("off", !T.on); On.textContent = T.on ? "ON" : "OFF"; On.classList.toggle("on", T.on)
        Dot.className = "dot" + (cn == "OK" ? " ok" : cn == "RANGE" || cn == "IDLE" ? " wn" : cn == "OFF" ? "" : " bd")
        Sum.textContent = T.on ? c.short + " " + fq + " · " + T.state : "OFF"
        St.textContent = ATCData.callAp(T.airport, c); Fq.textContent = fq; Cs.textContent = T.cs() + (!T.callsign.reg.isEmpty ? " (" + T.callsign.reg + ")" : "")
        Ph.textContent = T.state + " · " + (T.STATE_KO[T.state] ?? ""); Ph.title = c.duties.joined(separator: ", ")
        if let p = T.pending { Cl.textContent = "복창 대기: " + p.type }
        else if let cl = T.clearance { Cl.textContent = cl.type + (cl.runway != nil && !cl.runway!.isEmpty ? " " + cl.runway! : "") + (cl.gate != nil && !cl.gate!.isEmpty ? " " + cl.gate! : "") }
        else { Cl.textContent = "없음" }
        let cnk: [String: String] = ["OK": "연결됨", "RANGE": "수신 범위 밖", "OFF": "꺼짐", "IDLE": "대기 (메뉴)", "LOST": "두절"]
        Cn.textContent = (cnk[cn] ?? "") + (T.busy ? " · 응답 대기" : "")
        func esc(_ s: String) -> String { return s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;") }
        if let lv = atcLogView { Lg.innerHTML = lv(T.log, esc) }
        else {
            var h = ""
            for m in T.log.suffix(30) {
                let cls = m.from == "ATC" ? "A" : m.from == "PILOT" ? "P" : m.from == "WARN" ? "W" : "S", who = m.from == "ATC" ? CTRL[m.stn]!.short : m.from == "PILOT" ? "PLT" : m.from == "WARN" ? "!" : "SYS"
                h += "<div class=\"" + cls + "\"><i>" + who + (m.from == "ATC" || m.from == "PILOT" ? " " + toFixed(m.fq, 1) : "") + "</i>" + esc(m.text) + "</div>"
            }
            Lg.innerHTML = h.isEmpty ? "<div class=\"S\">교신 기록 없음</div>" : h
        }
        Lg.scrollTop = Lg.scrollHeight
        Rq.innerHTML = acts.map { a in "<button data-t=\"" + a.type + "\"" + (a.rb ? " class=\"rb\"" : "") + (a.why != nil || T.busy ? " disabled" : "") + " title=\"" + esc(a.why ?? "") + "\">" + esc(a.label) + "</button>" }.joined()
        var ex = ""
        if let e = T.expected, e != T.station, T.on { ex = "이관 대상: " + CTRL[e]!.short + " " + toFixed(T.freqOf(e, ATCLogic.apFor(e)), 3) + " · " }
        Nt.textContent = T.on ? ex + "담당: " + c.duties.joined(separator: " · ") : "ATC가 꺼져 있어도 비행은 정상 동작합니다."
    }
}
let UI = ATCUI()

func atc02_init() { ATCManager.initAtc() }
