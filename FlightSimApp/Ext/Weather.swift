import Foundation

/* ===== 날씨: 자동(랜덤) / 지정 · 비·눈 강수 표현 · 와이퍼/방빙(ANTI ICE) 안내 · 지상 제빙 =====
 - 날씨 값은 모두 시뮬레이터가 만든 가상 데이터(실제 기상 아님).
 - 물리(양력·항력)는 바꾸지 않음. 결빙(ICE)은 표시·경고용 상태값.
 - 기존 WX(바람) 모듈의 obs/metar 를 감싸서 강수·시정·구름을 반영 → ATC 기상 브리핑/METAR 에 자동 반영. */

struct WxpType { var ko: String, en: String, m: String, p: Double, vis: Int, rain = false, snow = false, ts = false }
struct WxpHere { var ap: Int, k: String, T: WxpType, int: Double }

private let wxpTYPES: [String: WxpType] = [
    "CLR": WxpType(ko: "맑음", en: "", m: "", p: 0, vis: 10), "CLD": WxpType(ko: "흐림", en: "overcast", m: "", p: 0, vis: 10),
    "RA": WxpType(ko: "비", en: "moderate rain", m: "RA", p: 0.55, vis: 6, rain: true), "HRA": WxpType(ko: "폭우", en: "heavy rain", m: "+RA", p: 1, vis: 2, rain: true),
    "SN": WxpType(ko: "눈", en: "snow", m: "SN", p: 0.7, vis: 3, snow: true), "TS": WxpType(ko: "뇌우", en: "thunderstorm with rain", m: "TSRA", p: 0.85, vis: 4, rain: true, ts: true)]
private let wxpORDER = ["CLR", "CLD", "RA", "HRA", "SN", "TS"]
private let wxpICONS: [String: String] = [
    "CLR": "<circle cx=\"12\" cy=\"12\" r=\"4.5\"/><path d=\"M12 2v2.5M12 19.5V22M2 12h2.5M19.5 12H22M4.9 4.9l1.8 1.8M17.3 17.3l1.8 1.8M4.9 19.1l1.8-1.8M17.3 6.7l1.8-1.8\"/>",
    "CLD": "<path d=\"M7 18h10.5a4 4 0 0 0 .4-8A6 6 0 0 0 6.3 11 3.5 3.5 0 0 0 7 18z\"/>",
    "RA": "<path d=\"M7 14h10.5a4 4 0 0 0 .4-8A6 6 0 0 0 6.3 7 3.5 3.5 0 0 0 7 14z\"/><path d=\"M9 17l-1 3M13 17l-1 3M17 17l-1 3\"/>",
    "HRA": "<path d=\"M7 13h10.5a4 4 0 0 0 .4-8A6 6 0 0 0 6.3 6 3.5 3.5 0 0 0 7 13z\"/><path d=\"M8 15.5l-1.5 5M12 15.5l-1.5 5M16 15.5l-1.5 5\"/>",
    "SN": "<path d=\"M7 13h10.5a4 4 0 0 0 .4-8A6 6 0 0 0 6.3 6 3.5 3.5 0 0 0 7 13z\"/><path d=\"M8 17h.01M12 19h.01M16 17h.01M10 21h.01M14 21h.01\" stroke-width=\"2.6\"/>",
    "TS": "<path d=\"M7 13h10.5a4 4 0 0 0 .4-8A6 6 0 0 0 6.3 6 3.5 3.5 0 0 0 7 13z\"/><path d=\"M12.5 13l-2.5 4h3l-2 4\"/>"]
private func wxpIc(_ k: String, _ s: Double? = nil) -> String {
    let z = jsNumberString(s ?? 18)
    return "<svg viewBox=\"0 0 24 24\" width=\"" + z + "\" height=\"" + z + "\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\">" + (wxpICONS[k] ?? "undefined") + "</svg>"
}

final class WXPT {
    var mode: String = lsG("sim_wxp_mode") == "manual" ? "manual" : "auto"
    var sel: String = { let v = lsG("sim_wxp_sel"); return v != nil && wxpTYPES[v!] != nil ? v! : "RA" }()
    let TYPES = wxpTYPES, ORDER = wxpORDER
    let PERIOD = 15.0 * 60 * 1000
    func icon(_ k: String, _ s: Double? = nil) -> String { return wxpIc(k, s) }
    func typeKo(_ k: String) -> String { return TYPES[k]?.ko ?? "undefined" }
    func typeEn(_ k: String) -> String { return TYPES[k]?.en ?? "" }
    /// 82-net-sync 가 참가자 쪽에서 감싼다 (원본: WXP.at=function)
    lazy var atHook: (Int) -> String = { [unowned self] ap in self.atBase(ap) }
    func at(_ ap: Int) -> String { return atHook(ap) }
    func atBase(_ ap: Int) -> String {
        if mode == "manual" { return sel }
        let per = (dateNow() / PERIOD).rounded(.down), r = wxHash(jsNumberString(SEED) + ":wxp:" + String(ap) + ":" + jsNumberString(per))
        return r < 0.34 ? "CLR" : r < 0.58 ? "CLD" : r < 0.76 ? "RA" : r < 0.83 ? "HRA" : r < 0.94 ? "SN" : "TS"
    }
    func nearestAp() -> Int {
        if P == nil { return 0 }
        var b = 0; var bd = 1e18
        for (i, r) in RW.enumerated() { let d = hypot(P.position.x - r.x, P.position.z - r.z, 0); if d < bd { bd = d; b = i } }
        return b
    }
    func here() -> WxpHere {
        let ap = nearestAp(), k = at(ap), T = TYPES[k]!
        let alt = P != nil ? P.position.y - Swift.max(0, terrain(P.position.x, P.position.z)) : 0
        let top = T.snow ? 2200.0 : 2800.0, f = T.p != 0 ? Swift.max(0, Swift.min(1, (top - alt) / 600)) : 0
        return WxpHere(ap: ap, k: k, T: T, int: T.p * f)
    }
    func setMode(_ m: String) { mode = m == "manual" ? "manual" : "auto"; lsS("sim_wxp_mode", mode); changed() }
    func setSel(_ k: String) { if TYPES[k] == nil { return }; sel = k; lsS("sim_wxp_sel", k); mode = "manual"; lsS("sim_wxp_mode", "manual"); changed() }
    func changed() {
        ADV.t = 0; ATCData.viewRev = Double(Int(ATCData.viewRev)) + 1; wxPanelRender(); let h = here()
        toast("날씨: " + (mode == "auto" ? "자동(랜덤) — " : "지정 — ") + TYPES[h.k]!.ko + " (" + RW[h.ap].sn + ")", "g")
    }
    /// 원본 WXP.panel = panelToggle (on 생략 시 토글)
    func panel(_ on: Bool? = nil) { wxPanelToggle(on) }
    func deice() { wxDeice() }
}
var WXP: WXPT? = nil

final class AICET {
    var eng = 0.0, wing = 0.0, ice = 0.0, deice = 0.0
    func get(_ k: String) -> Double { return k == "eng" ? eng : wing }
    func set(_ k: String, _ v: Bool) {
        if k == "eng" { eng = v ? 1 : 0 } else { wing = v ? 1 : 0 }
        toast((k == "eng" ? "ENG" : "WING") + " ANTI ICE " + (v ? "ON" : "OFF"), v ? "g" : ""); snd.click(); wxPanelRender()
    }
    func tog(_ k: String) { set(k, get(k) == 0) }
}
let AICE = AICET()

private final class AdvT { var t = 0.0, last = "" }
private let ADV = AdvT()
private let wxBOX = (x: 140.0, y: 90.0, z: 140.0), wxNR = 3200, wxNS = 2600
private var wxRP = [Float](repeating: 0, count: 3200 * 6), wxSP = [Float](repeating: 0, count: 2600 * 3)
private var wxRG: BufferGeometry! = nil, wxSG: BufferGeometry! = nil
private var wxRain: LineSegments! = nil, wxSnow: Points! = nil
private let wxW3 = Vector3(), wxVA = Vector3()
private var wxLastT = 0.0, wxFlash = 0.0, wxIceLast = 0.0
private var wxFL: El! = nil, wxAdv: El! = nil, wxPn: El! = nil, wxBTN: El! = nil
private func wrapA(_ v: Double, _ h: Double) -> Double { return v > h ? v - 2 * h : v < -h ? v + 2 * h : v }

private func seedP() {
    for i in 0..<wxNR {
        let x = (random() - 0.5) * wxBOX.x, y = (random() - 0.5) * wxBOX.y, z = (random() - 0.5) * wxBOX.z
        let a: [Double] = [x, y, z, x, y - 1, z]
        for j in 0..<6 { wxRP[i * 6 + j] = Float(a[j]) }
    }
    for i in 0..<wxNS {
        let a: [Double] = [(random() - 0.5) * wxBOX.x, (random() - 0.5) * wxBOX.y, (random() - 0.5) * wxBOX.z]
        for j in 0..<3 { wxSP[i * 3 + j] = Float(a[j]) }
    }
}

private func precipTick() {
    let now = performanceNow(), dt = Swift.min(0.1, (now - wxLastT) / 1000); wxLastT = now
    if C == nil || P == nil || inMenu != 0 { wxRain.visible = false; wxSnow.visible = false; return }
    guard let wxp = WXP else { return }
    let h = wxp.here(), T = h.T, I = h.int
    wxRain.position.copy(C.position); wxSnow.position.copy(C.position)
    // 바람(m/s, 불어가는 방향) + 기체 상대 속도(카메라가 기체를 따라가므로 빗줄기가 지나가는 느낌)
    if let wx = WX { _ = wx.vec(wxW3, P.position, 0, 50, 1) } else { wxW3.set(0, 0, 0) }
    let v: Vector3 = (st != nil && st.v != nil) ? wxVA.copy(st.v) : wxVA.set(0, 0, 0)
    if T.rain && I > 0.02 {
        wxRain.visible = true
        let n = Int((Double(wxNR) * Swift.min(1, I)).rounded(.down)), fall = 11.0, hx = wxBOX.x / 2, hy = wxBOX.y / 2, hz = wxBOX.z / 2
        let dx = (wxW3.x - v.x) * dt, dz = (wxW3.z - v.z) * dt, dy = (-fall - v.y) * dt
        let lx = (wxW3.x - v.x) * 0.06, ly = -(fall + Swift.max(0, v.y)) * 0.06 - 0.35, lz = (wxW3.z - v.z) * 0.06
        for i in 0..<wxNR {
            let o = i * 6
            var x = Double(wxRP[o]) + dx, y = Double(wxRP[o + 1]) + dy, z = Double(wxRP[o + 2]) + dz
            x = wrapA(x, hx); y = wrapA(y, hy); z = wrapA(z, hz)
            if i >= n { y = 1e5 }
            wxRP[o] = Float(x); wxRP[o + 1] = Float(y); wxRP[o + 2] = Float(z); wxRP[o + 3] = Float(x - lx); wxRP[o + 4] = Float(y - ly); wxRP[o + 5] = Float(z - lz)
        }
        let at = wxRG.attributes["position"]!; at.array = wxRP; at.needsUpdate = true; wxRain.material.opacity = 0.25 + 0.35 * Swift.min(1, I)
    } else { wxRain.visible = false }
    if T.snow && I > 0.02 {
        wxSnow.visible = true
        let n = Int((Double(wxNS) * Swift.min(1, I)).rounded(.down)), hx = wxBOX.x / 2, hy = wxBOX.y / 2, hz = wxBOX.z / 2, t = now / 1000
        for i in 0..<wxNS {
            let o = i * 3, fi = Double(i)
            let x = Double(wxSP[o]) + (wxW3.x - v.x) * dt + sin(t * 0.9 + fi) * 0.25 * dt
            let y = Double(wxSP[o + 1]) + (-1.3 - v.y) * dt
            let z = Double(wxSP[o + 2]) + (wxW3.z - v.z) * dt + cos(t * 0.7 + fi * 1.3) * 0.25 * dt
            wxSP[o] = Float(wrapA(x, hx)); wxSP[o + 1] = Float(i < n ? wrapA(y, hy) : 1e5); wxSP[o + 2] = Float(wrapA(z, hz))
        }
        let at = wxSG.attributes["position"]!; at.array = wxSP; at.needsUpdate = true
    } else { wxSnow.visible = false }
    // 뇌우: 가끔 번개(화면 플래시)
    if T.ts && I > 0.2 && random() < dt * 0.07 { wxFlash = 1 }
    wxFlash = Swift.max(0, wxFlash - dt * 3.5); wxFL.style["opacity"] = wxFlash > 0 ? toFixed(wxFlash * 0.55, 2) : "0"
}

private func iceTick() {
    let n = performanceNow(), dt = Swift.min(0.5, (n - wxIceLast) / 1000); wxIceLast = n
    if P == nil || st == nil || inMenu != 0 { return }
    guard let wxp = WXP else { return }
    let h = wxp.here()
    let cold = h.T.snow || (h.int > 0 && WX != nil && WX!.obs(h.ap).tC <= 0)
    if AICE.deice > 0 { AICE.deice = Swift.max(0, AICE.deice - dt); AICE.ice = Swift.max(0, AICE.ice - dt * 0.08); return }
    if cold && h.int > 0.05 && AICE.wing == 0 { AICE.ice = Swift.min(1, AICE.ice + dt * h.int * (st.air ? 0.006 : 0.002)) }
    else { AICE.ice = Swift.max(0, AICE.ice - dt * (AICE.wing != 0 ? 0.02 : 0.002)) }
}

private func advTick() {
    if P == nil || st == nil || inMenu != 0 { wxAdv.hidden = true; return }
    guard let wxp = WXP else { return }
    let h = wxp.here(), T = h.T, wpm = WPM
    var msgs: [(String, String)] = []
    if h.int > 0.05 && (T.rain || T.snow) {
        if wpm == 0 { msgs.append(("wiper", T.snow ? "눈 — 와이퍼를 켜세요" : (h.k == "HRA" || h.k == "TS" ? "폭우 — 와이퍼를 FAST로 켜세요" : "비 — 와이퍼를 켜세요"))) }
        else if (h.k == "HRA" || h.k == "TS") && wpm < 2 { msgs.append(("wiper", "폭우 — 와이퍼를 FAST로 올리세요")) }
    }
    if T.snow && h.int > 0.05 {
        if AICE.eng == 0 || AICE.wing == 0 { msgs.append(("ice", "눈 — ENG·WING ANTI ICE(방빙)를 켜세요")) }
        if !st.air && AICE.ice > 0.15 && AICE.deice == 0 { msgs.append(("ice", "기체에 눈·얼음이 쌓였어요 — 이륙 전 지상 제빙을 요청하세요")) }
    }
    if AICE.ice > 0.35 && st.air { msgs.append(("ice", "ICE DETECTED — WING ANTI ICE ON")) }
    wxAdv.hidden = msgs.isEmpty
    if msgs.isEmpty { ADV.last = ""; return }
    var html = ""
    for m in msgs {
        let svg = m.0 == "wiper" ? "<svg viewBox=\"0 0 24 24\" width=\"16\" height=\"16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\"><path d=\"M4 18a8 8 0 0 1 16 0\"/><path d=\"M12 18L7 8\"/></svg>" : "<svg viewBox=\"0 0 24 24\" width=\"16\" height=\"16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\"><path d=\"M12 2v20M4.9 7l14.2 10M4.9 17L19.1 7M9 4l3 2 3-2M9 20l3-2 3 2\"/></svg>"
        html += "<div class=\"" + m.0 + "\">" + svg + "<span>" + m.1 + "</span></div>"
    }
    if (wxAdv.userData["_h"] as? String) != html { wxAdv.userData["_h"] = html; wxAdv.innerHTML = html }
    let key = msgs.map { $0.1 }.joined(separator: "|"), n = performanceNow()
    if key != ADV.last || n - ADV.t > 40000 {
        ADV.last = key; ADV.t = n; toast(msgs[0].1, "w")
        if msgs[0].0 == "ice" && st.air { say("Ice detected", 30000, 1) }
    }
}

/* ---- 지상 제빙 요청 ---- */
func wxDeice() {
    if st == nil || st.air { toast("지상에서만 제빙할 수 있어요", "w"); return }
    if AICE.deice != 0 { return }
    let fee = CFG.free ? 0.0 : jsRound(250 + AICE.ice * 600)
    if fee != 0 { MONEY -= fee; LED.svc += fee }
    AICE.deice = 20
    toast("제빙차 작업 시작 (약 20초)" + (fee != 0 ? " · 제빙비 -$" + toLocale(fee) : " · 자유 비행 무료"), "g")
    setTimeout({ AICE.ice = 0; toast("제빙 완료 — 홀드오버 시간 안에 이륙하세요", "g"); wxPanelRender() }, 20000)
    wxPanelRender()
}

/* ---- 날씨 패널 (상단 메뉴 "날씨") ---- */
func wxPanelRender() {
    guard let pn = wxPn, !pn.hidden, let wxp = WXP else { return }
    let h = wxp.here(), o: WxObs? = WX?.obs(h.ap), wpn = WPN, wpm = WPM
    func seg(_ on: Bool, _ a: String, _ t: String) -> String { return "<button class=\"" + (on ? "on" : "") + "\" data-w=\"" + a + "\">" + t + "</button>" }
    var s = "<div class=\"hd\"><b>날씨</b><button data-w=\"x\" aria-label=\"닫기\"><svg viewBox=\"0 0 24 24\" width=\"16\" height=\"16\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\"><path d=\"M6 6l12 12M18 6L6 18\"/></svg></button></div>"
    s += "<div class=\"seg\">" + seg(wxp.mode == "auto", "auto", "자동 (랜덤)") + seg(wxp.mode == "manual", "manual", "지정") + "</div>"
    if wxp.mode == "manual" {
        var chips = "<div class=\"chips\">"
        for k in wxp.ORDER { chips += "<button class=\"" + (wxp.sel == k ? "on" : "") + "\" data-w=\"s:" + k + "\">" + wxpIc(k, 20) + "<span>" + wxp.TYPES[k]!.ko + "</span></button>" }
        s += chips + "</div>"
    } else { s += "<div class=\"nt\">공항마다 15분 간격으로 무작위 날씨가 바뀌어요 (가상 데이터).</div>" }
    var nowS = "<div class=\"now\">" + wxpIc(h.k, 34) + "<div><b>" + RW[h.ap].sn + " · " + wxp.TYPES[h.k]!.ko + "</b><small>"
    if let o = o { nowS += "기온 " + String(o.tC) + "° · 시정 " + (o.vis >= 10 ? "10km+" : String(o.vis) + "km") + " · QNH " + String(o.qnh) }
    nowS += "</small><small class=\"mt\">" + (WX != nil ? WX!.metar(h.ap) : "") + "</small></div></div>"
    s += nowS
    var rows = "<div class=\"rows\"><div class=\"r\"><span>와이퍼</span><b>" + wpn[wpm] + "</b><button data-w=\"wp\">전환</button></div>"
    rows += "<div class=\"r\"><span>ENG ANTI ICE</span><b class=\"" + (AICE.eng != 0 ? "g" : "") + "\">" + (AICE.eng != 0 ? "ON" : "OFF") + "</b><button data-w=\"ae\">전환</button></div>"
    rows += "<div class=\"r\"><span>WING ANTI ICE</span><b class=\"" + (AICE.wing != 0 ? "g" : "") + "\">" + (AICE.wing != 0 ? "ON" : "OFF") + "</b><button data-w=\"aw\">전환</button></div>"
    let dis = (AICE.deice != 0 || (st != nil && st.air)) ? " disabled" : ""
    rows += "<div class=\"r\"><span>기체 결빙</span><b class=\"" + (AICE.ice > 0.35 ? "w" : "") + "\">" + jsNumberString(jsRound(AICE.ice * 100)) + "%</b><button data-w=\"di\"" + dis + ">" + (AICE.deice != 0 ? "제빙 중…" : "지상 제빙") + "</button></div></div>"
    s += rows
    pn.innerHTML = s
}
func wxPanelToggle(_ on: Bool?) {
    wxPn.hidden = on == nil ? !wxPn.hidden : !on!
    if !wxPn.hidden { wxPanelRender() }
    _ = wxBTN.classList.toggle("on", !wxPn.hidden)
}

func ext40_initWeather() {
    let wxp = WXPT(); WXP = wxp
    /* ---- 기존 WX(바람) obs / metar 확장 ---- */
    if let wx = WX {
        let o0 = wx.obs, m0 = wx.metar
        wx.obs = { ap in
            var o = o0(ap); let k = wxp.at(ap), T = wxp.TYPES[k]!
            o.wx = k; o.wxEn = T.en; o.wxKo = T.ko
            if T.p != 0 {
                o.vis = Swift.min(o.vis, T.vis); o.cl = [("broken", k == "HRA" || k == "TS" ? 800 : 1200), ("overcast", 3000)]
            } else if k == "CLD" { o.cl = [("broken", 2500), ("overcast", 5000)] }
            if T.snow { o.tC = Swift.min(o.tC, -2 - Int(jsRound(wxHash(String(ap) + "sn") * 4))); o.dew = o.tC - 1 }
            return o
        }
        wx.metar = { ap in
            let s = m0(ap), T = wxp.TYPES[wxp.at(ap)]!
            if T.m.isEmpty { return s }
            var a = s.components(separatedBy: " "); a.insert(T.m, at: Swift.min(4, a.count))
            var r = a.joined(separator: " ")
            if T.ts { r = rxReplace(r, "BKN(\\d{3})", all: false) { g in "BKN" + (g[1] ?? "") + "CB" } }
            return r
        }
    }
    /* ---- 강수 파티클 (카메라 주변 상자, 화질 영향 없음) ---- */
    let rg = BufferGeometry(); wxRG = rg; rg.setAttribute("position", BufferAttribute(wxRP, 3))
    let rain = LineSegments(rg, LineBasicMaterial(["color": 0xaebccc, "transparent": true, "opacity": 0.45, "depthWrite": false, "fog": true])); rain.frustumCulled = false; rain.visible = false; rain.userData["noBatch"] = 1; rain.renderOrder = 3; wxRain = rain
    let sg = BufferGeometry(); wxSG = sg; sg.setAttribute("position", BufferAttribute(wxSP, 3))
    let flake: CanvasTexture = {
        let c = Canvas2D(32, 32); let g = c.getContext("2d"), gr = g.createRadialGradient(16, 16, 0, 16, 16, 16)
        gr.addColorStop(0, "rgba(255,255,255,1)"); gr.addColorStop(0.5, "rgba(255,255,255,.7)"); gr.addColorStop(1, "rgba(255,255,255,0)"); g.fillStyle = gr; g.fillRect(0, 0, 32, 32); return CanvasTexture(c)
    }()
    let snow = Points(sg, PointsMaterial(["size": 0.55, "map": flake, "transparent": true, "opacity": 0.9, "depthWrite": false, "sizeAttenuation": true, "color": 0xffffff])); snow.frustumCulled = false; snow.visible = false; snow.userData["noBatch"] = 1; snow.renderOrder = 3; wxSnow = snow
    seedP()
    wxRG.attributes["position"]!.array = wxRP; wxSG.attributes["position"]!.array = wxSP
    S.add(rain); S.add(snow)
    wxLastT = performanceNow()
    let FL = document.createElement("div"); FL.style.cssText = "position:fixed;inset:0;pointer-events:none;background:#e8eeff;opacity:0;z-index:5;transition:none"; document.body.appendChild(FL); wxFL = FL
    func loop() { precipTick(); iceTick(); requestAnimationFrame { loop() } }
    loop()
    /* ---- 방빙(ANTI ICE) · 결빙 · 제빙 ---- */
    wxIceLast = performanceNow()
    /* ---- 와이퍼 / 방빙 안내 ---- */
    let adv = document.createElement("div"); adv.id = "wxAdv"; document.body.appendChild(adv); wxAdv = adv
    adv.addEventListener("click") { _ in wxPanelToggle(true) }
    setInterval({ advTick() }, 1000)
    /* ---- 날씨 패널 (상단 메뉴 "날씨") ---- */
    let pn = document.createElement("div"); pn.id = "wxPn"; pn.hidden = true; document.body.appendChild(pn); wxPn = pn
    for t in ["pointerdown", "touchstart", "mousedown", "wheel"] { pn.addEventListener(t) { e in e.stopPropagation() } }
    pn.addEventListener("click") { e in
        guard let b = e.target?.closest("[data-w]"), let a = b.dataset["w"] else { return }
        if a == "x" { wxPanelToggle(false); return }
        if a == "auto" || a == "manual" { wxp.setMode(a) } else if a.hasPrefix("s:") { wxp.setSel(String(a.dropFirst(2))) }
        else if a == "wp" { wpCycle() } else if a == "ae" { AICE.tog("eng") } else if a == "aw" { AICE.tog("wing") } else if a == "di" { wxDeice() }
        wxPanelRender()
    }
    setInterval({ if !pn.hidden { wxPanelRender() } }, 1500)
    let BTN = document.createElement("button"); BTN.id = "tbwx"; BTN.title = "날씨 — 자동(랜덤)/지정 · 와이퍼 · 방빙 · 제빙"; BTN.textContent = "날씨"; BTN.onclick = { _ in wxPanelToggle(nil) }; wxBTN = BTN
    if let tb = gid("tb") { if let ref = gid("tbt") { tb.insertBefore(BTN, ref) } else { tb.appendChild(BTN) } }
}
