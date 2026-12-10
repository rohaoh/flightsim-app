// 08-cockpit.js (3/5): 3D 조종석용 PFD, 오버헤드 패널, FCU, MCP, MCDU
import Foundation

var drawPFD3: (Canvas2DContext) -> Void = { g in drawPFD3Base(g) }   // ext 가 감싼다
func drawPFD3Base(_ g: Canvas2DContext) {
    g.setTransform(2, 0, 0, 2, 0, 0)
    let W = 660.0, H = 315.0, D = Double.pi / 180, a = att(), kt = Swift.max(0, st.ias * 1.944), alt = P.position.y * 3.281, vs = st.v.y * 196.85, pit = a.pi / D, hd = a.hd
    let agl = (P.position.y - Swift.max(0, terrain(P.position.x, P.position.z))) * 3.281, ppd = 5.4, CX = W / 2, CY = 128.0
    g.fillStyle = "#000"; g.fillRect(0, 0, W, H)
    g.save(); g.beginPath(); g.rect(0, 0, W, 262); g.clip(); g.translate(CX, CY); g.rotate(-a.bk); g.translate(0, pit * ppd)
    var gr = g.createLinearGradient(0, -600, 0, 0); gr.addColorStop(0, "#1c4fa8"); gr.addColorStop(1, "#4d93e8"); g.fillStyle = gr; g.fillRect(-800, -800, 1600, 800)
    gr = g.createLinearGradient(0, 0, 0, 500); gr.addColorStop(0, "#8a6232"); gr.addColorStop(1, "#3b2610"); g.fillStyle = gr; g.fillRect(-800, 0, 1600, 800)
    g.strokeStyle = "#fff"; g.lineWidth = 2; g.beginPath(); g.moveTo(-800, 0); g.lineTo(800, 0); g.stroke()
    g.fillStyle = "#fff"; g.font = "bold 12px monospace"; g.textAlign = "center"; g.lineWidth = 1.5
    var p = -30.0
    while p <= 30 {
        if p != 0 {
            let y = -p * ppd, big = jsMod(p, 10) == 0, mid = jsMod(p, 5) == 0, w: Double = big ? 70 : mid ? 36 : 16
            if !big && !mid && abs(p) > 10 { p += 2.5; continue }
            g.beginPath(); g.moveTo(-w / 2, y); g.lineTo(w / 2, y); g.stroke()
            if big { g.fillText(jsNumberString(abs(p)), -w / 2 - 14, y + 4); g.fillText(jsNumberString(abs(p)), w / 2 + 14, y + 4) }
        }
        p += 2.5
    }
    g.restore()
    g.save(); g.translate(CX, CY); g.strokeStyle = "#fff"; g.lineWidth = 2; g.beginPath(); g.arc(0, 0, 118, -Double.pi / 2 - 60 * D, -Double.pi / 2 + 60 * D); g.stroke()
    for t in [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60] as [Double] { g.save(); g.rotate(t * D); g.beginPath(); g.moveTo(0, -118); g.lineTo(0, -118 - (jsMod(t, 30) == 0 ? 14 : 8)); g.stroke(); g.restore() }
    g.rotate(-a.bk); g.fillStyle = "#ffd400"; g.beginPath(); g.moveTo(0, -116); g.lineTo(-8, -102); g.lineTo(8, -102); g.closePath(); g.fill(); g.restore()
    g.strokeStyle = "#ffd400"; g.lineWidth = 5; g.beginPath(); g.moveTo(CX - 95, CY); g.lineTo(CX - 35, CY); g.lineTo(CX - 35, CY + 12); g.moveTo(CX + 95, CY); g.lineTo(CX + 35, CY); g.lineTo(CX + 35, CY + 12); g.stroke(); g.fillStyle = "#ffd400"; g.fillRect(CX - 4, CY - 4, 8, 8)
    g.fillStyle = "rgba(0,0,0,.45)"; g.fillRect(0, 0, W, 22); g.font = "bold 14px monospace"; g.textAlign = "center"; g.fillStyle = "#3dff90"
    let fma: [(String, Double)] = [(ap.on != 0 && ap.noAt == 0 ? "SPEED" : "MAN THR", 0.1), (ap.appr != 0 ? "G/S" : ap.on != 0 ? (ap.vsOn != 0 ? "V/S" : "ALT") : "", 0.32), (ap.appr != 0 ? "LOC" : ap.nav != 0 ? "NAV" : ap.on != 0 ? "HDG" : "", 0.5), (ap.on != 0 ? "AP" + (ap.appr != 0 ? "1+2" : (ap.ch == 3 ? "1+2" : ap.ch == 2 ? "2" : "1")) : "", 0.78), (ap.on != 0 ? "A/THR" : "", 0.93)]
    for a2 in fma { g.fillText(a2.0, W * a2.1, 16) }
    // 속도 테이프
    g.fillStyle = "rgba(22,28,36,.93)"; g.fillRect(0, 26, 92, 204); g.save(); g.beginPath(); g.rect(0, 26, 92, 204); g.clip(); g.font = "bold 15px monospace"; g.textAlign = "right"; g.fillStyle = "#fff"; g.strokeStyle = "#fff"; g.lineWidth = 2
    let sy: (Double) -> Double = { v in 128 - (v - kt) * 2.6 }
    var v = Swift.max(0, ((kt - 50) / 10).rounded(.down) * 10)
    while v <= kt + 50 { let y = sy(v); g.beginPath(); g.moveTo(92, y); g.lineTo(80, y); g.stroke(); if jsMod(v, 20) == 0 { g.fillText(jsNumberString(v), 70, y + 5) }; v += 10 }
    do { let y = cl(sy(ap.spdT * 1.944), 32, 224); g.fillStyle = "#ff4fd8"; g.beginPath(); g.moveTo(92, y); g.lineTo(76, y - 8); g.lineTo(76, y + 8); g.closePath(); g.fill() }
    g.restore()
    g.fillStyle = "#000"; g.fillRect(0, 114, 74, 28); g.strokeStyle = "#ffd400"; g.lineWidth = 2; g.strokeRect(0, 114, 74, 28); g.fillStyle = "#fff"; g.font = "bold 20px monospace"; g.textAlign = "right"; g.fillText(jsNumberString(jsRound(kt)), 66, 136)
    // 고도 테이프
    g.fillStyle = "rgba(22,28,36,.93)"; g.fillRect(568, 26, 92, 204); g.save(); g.beginPath(); g.rect(568, 26, 92, 204); g.clip(); g.font = "bold 14px monospace"; g.textAlign = "left"; g.fillStyle = "#fff"; g.strokeStyle = "#fff"; g.lineWidth = 2
    let ay: (Double) -> Double = { v in 128 - (v - alt) * 0.34 }
    var v2 = ((alt - 380) / 20).rounded(.down) * 20
    while v2 <= alt + 380 { let y = ay(v2); g.beginPath(); g.moveTo(568, y); g.lineTo(jsMod(v2, 100) == 0 ? 582 : 575, y); g.stroke(); if jsMod(v2, 100) == 0 && v2 >= 0 { g.fillText(jsNumberString(v2), 586, y + 5) }; v2 += 20 }
    do { let y = cl(ay(ap.altT * 3.281), 32, 224); g.fillStyle = "#38e8ff"; g.beginPath(); g.moveTo(568, y); g.lineTo(584, y - 8); g.lineTo(584, y + 8); g.closePath(); g.fill() }
    g.restore()
    g.fillStyle = "#000"; g.fillRect(586, 114, 74, 28); g.strokeStyle = "#ffd400"; g.lineWidth = 2; g.strokeRect(586, 114, 74, 28); g.fillStyle = "#fff"; g.font = "bold 19px monospace"; g.textAlign = "right"; g.fillText(jsNumberString(Swift.max(0, jsRound(alt / 20) * 20)), 654, 135)
    g.font = "bold 15px monospace"; g.fillStyle = "#3dff90"; g.textAlign = "center"; g.fillText("V/S " + (vs >= 0 ? "+" : "") + jsNumberString(jsRound(vs / 50) * 50), 614, 248)
    if agl < 2500 { g.fillStyle = "#ffb020"; g.font = "bold 20px monospace"; g.fillText(jsNumberString(Swift.max(0, jsRound(agl / 10) * 10)), CX, 236); g.font = "bold 11px monospace"; g.fillText("RA", CX, 222) }
    // 방위 테이프
    g.fillStyle = "#14181d"; g.fillRect(0, 262, W, 53); g.save(); g.beginPath(); g.rect(92, 262, W - 184, 53); g.clip(); g.strokeStyle = "#fff"; g.fillStyle = "#fff"; g.lineWidth = 2; g.font = "bold 14px monospace"; g.textAlign = "center"
    var d = ((hd - 34) / 5).rounded(.down) * 5
    while d <= hd + 34 {
        let x = CX + (d - hd) * 7.2, h2 = jsMod(jsMod(jsRound(d), 360) + 360, 360)
        g.beginPath(); g.moveTo(x, 262); g.lineTo(x, jsMod(d, 10) == 0 ? 276 : 270); g.stroke(); if jsMod(d, 10) == 0 { g.fillText(padStart(jsNumberString(h2 / 10), 2, "0"), x, 296) }
        d += 5
    }
    do { let df = jsMod(ap.hdgT - hd + 540, 360) - 180, x = CX + cl(df, -33, 33) * 7.2; g.fillStyle = "#38e8ff"; g.beginPath(); g.moveTo(x, 262); g.lineTo(x - 8, 276); g.lineTo(x + 8, 276); g.closePath(); g.fill() }
    g.restore()
    g.fillStyle = "#ffd400"; g.beginPath(); g.moveTo(CX, 262); g.lineTo(CX - 8, 274); g.lineTo(CX + 8, 274); g.closePath(); g.fill(); g.fillStyle = "#fff"; g.font = "bold 15px monospace"; g.textAlign = "center"; g.fillText(padStart(jsNumberString(jsMod(jsRound(hd), 360)), 3, "0") + "°", CX, 311)
}

/* ===== 오버헤드 패널 (빽빽한 에어버스식 + 동작 연결) ===== */
final class OvItem {
    var id: String, x: Double, y: Double, w: Double, h: Double, label: String, k: String?, fire: Bool, ty: String
    var fn: () -> Void = {}
    init(id: String, x: Double, y: Double, w: Double, h: Double, label: String, k: String?, fire: Bool, ty: String) { self.id = id; self.x = x; self.y = y; self.w = w; self.h = h; self.label = label; self.k = k; self.fire = fire; self.ty = ty }
}
final class OvBState { var on: Int; init(_ on: Int) { self.on = on } }
var OVS: [Any] = [], OVB: [String: OvBState] = [:], OVI: [OvItem] = []
var OVD: CkTex? = nil

/// ext/99b-a320ck 가 감싸므로 훅을 거친다 (원본의 window.ovhBase 대응)
var ovhBaseHook: (Canvas2DContext, Double, Double) -> Void = { g, w, h in ovhBaseBase(g, w, h) }
func ovhBase(_ g: Canvas2DContext, _ w: Double, _ h: Double) { ovhBaseHook(g, w, h) }
func ovhBaseBase(_ g: Canvas2DContext, _ w: Double, _ h: Double) {
    OVI.removeAll()
    let gr = g.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, "#2d353c"); gr.addColorStop(1, "#1d2328"); g.fillStyle = gr; g.fillRect(0, 0, w, h)
    for _ in 0..<5000 { g.fillStyle = random() < 0.5 ? "rgba(255,255,255,.03)" : "rgba(0,0,0,.07)"; g.fillRect(rnd(0, w), rnd(0, h), rnd(1, 3), rnd(1, 3)) }
    let SEC: [(String, Double, Double, Int, [String])] = [
        ("ADIRS", 10, 26, 3, ["ADR 1", "ADR 2", "ADR 3", "IR 1", "IR 2", "IR 3"]),
        ("FLT CTL", 140, 26, 3, ["ELAC 1", "SEC 1", "FAC 1", "ELAC 2", "SEC 2", "FAC 2"]),
        ("FUEL", 270, 26, 4, ["L TK1", "L TK2", "CTR 1", "CTR 2", "R TK1", "R TK2", "X FEED", "FUEL SYS@fuel"]),
        ("ELEC", 440, 26, 4, ["BAT 1@ub1", "BAT 2@ub2", "-EXT PWR", "-APU GEN@ugn", "GEN 1", "GEN 2", "BUS TIE", "GALLEY"]),
        ("HYD", 610, 26, 3, ["ENG1 PUMP", "ELEC PUMP", "ENG2 PUMP", "PTU", "-RAT MAN", "Y ELEC"]),
        ("ANTI ICE", 740, 26, 3, ["-WING", "-ENG 1", "-ENG 2", "PROBE WIN", "ICE DET", "-TAIL"]),
        ("CALLS", 874, 26, 3, ["MECH", "ALL", "CAPT", "FWD", "AFT", "EMER"]),
        ("APU", 10, 146, 2, ["-APU MASTER@uam", "-APU START@ust", "-APU BLEED@ubl", "APU AVAIL@uav"]),
        ("FIRE", 100, 146, 3, ["!ENG1 FIRE@fh0", "!APU FIRE", "!ENG2 FIRE@fh1", "AGENT 1@ag0", "AGENT 2@ag1", "TEST"]),
        ("ENG", 230, 146, 3, ["ENG 1@e0", "ENG 2@e1", "IGN A/B", "MAN START 1", "MAN START 2", "FADEC GND"]),
        ("AIR COND", 360, 146, 4, ["PACK 1", "PACK 2", "HOT AIR", "-RAM AIR", "BLEED 1", "BLEED 2", "-APU BLEED@ubl", "X BLEED"]),
        ("SIGNS", 530, 146, 2, ["SEAT BELTS", "NO SMOKING", "EMER EXIT", "-CABIN CREW"]),
        ("EXT LT", 620, 146, 4, ["STROBE@st2", "BEACON@bc", "-WING", "NAV&LOGO@nl", "-RWY TURN", "LAND L@ln", "LAND R@ln", "NOSE@tx"]),
        ("INT LT", 790, 146, 2, ["DOME@lt", "PANEL LT@dim", "ANN LT@mt", "-STBY COMP"]),
        ("CAB PRESS", 882, 146, 3, ["MODE SEL", "-DITCHING", "LDG ELEV", "MAN V/S UP", "MAN V/S DN", "CAB FANS"]),
    ]
    let lab = "#ecd9ad"
    g.textAlign = "center"
    for (title, x0, y0, cols, list) in SEC {
        let rows = Double((list.count + cols - 1) / cols), pw = Double(cols) * 40 - 4
        g.fillStyle = "rgba(0,0,0,.28)"; g.fillRect(x0 - 5, y0 - 16, pw + 10, rows * 42 + 18); g.strokeStyle = "rgba(236,217,173,.55)"; g.lineWidth = 1.2; g.strokeRect(x0 - 5, y0 - 16, pw + 10, rows * 42 + 18)
        g.fillStyle = lab; g.font = "bold 8px sans-serif"; g.fillText(title, x0 + pw / 2, y0 - 6)
        g.strokeStyle = "rgba(236,217,173,.4)"; g.beginPath(); g.moveTo(x0 - 2, y0 - 3); g.lineTo(x0 + pw + 2, y0 - 3); g.stroke()
        for (i, raw) in list.enumerated() {
            var t = raw, fire = false, def = 1
            if t.first == "!" { fire = true; t = String(t.dropFirst()) }; if t.first == "-" { def = 0; t = String(t.dropFirst()) }
            let sp = t.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            let label = sp[0], k: String? = sp.count > 1 ? sp[1] : nil, cx = x0 + Double(i % cols) * 40, cy = y0 + Double(i / cols) * 42, id = title + ":" + label
            g.fillStyle = fire ? "#2a0c0a" : "#0b0e10"; g.fillRect(cx, cy, 36, 34); g.strokeStyle = fire ? "#c0301f" : "#56616a"; g.lineWidth = 1.4; g.strokeRect(cx + 0.5, cy + 0.5, 35, 34)
            g.fillStyle = "#161c20"; g.fillRect(cx + 4, cy + 2, 28, 6); g.fillRect(cx + 4, cy + 26, 28, 6)
            g.fillStyle = fire ? "#ff9a8a" : lab; g.font = "bold 6.5px sans-serif"
            let ws = label.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
            let fit: (String, Double, Double) -> Void = { t, x, y in
                var f = 6.5; g.font = "bold " + jsNumberString(f) + "px sans-serif"
                while g.measureText(t).width > 33 && f > 4 { f -= 0.5; g.font = "bold " + jsNumberString(f) + "px sans-serif" }
                g.fillText(t, x, y)
            }
            if ws.count > 1 { fit(ws.dropLast().joined(separator: " "), cx + 18, cy + 15); fit(ws[ws.count - 1], cx + 18, cy + 22) } else { fit(label, cx + 18, cy + 19) }
            ovStatic(g, ovType(id, label, fire), cx, cy, label, lab); OVB[id] = OvBState(def)
            let it = OvItem(id: id, x: cx, y: cy, w: 36, h: 34, label: label, k: k, fire: fire, ty: ovType(id, label, fire))
            if let k = k { it.fn = CKA[k]!.0 } else {
                it.fn = {
                    if fire { toast(label + " — 화재 시 핸들 1/2 → 소화제 3/4 (키보드)", "w"); return }
                    let b = OVB[id]!; b.on ^= 1; toast(label + (b.on != 0 ? " ON" : " OFF"))
                }
            }
            OVI.append(it)
        }
    }
}
func ovType(_ id: String, _ label: String, _ fire: Bool) -> String {
    let sec = String(id.split(separator: ":", omittingEmptySubsequences: false)[0])
    if fire || reTest("^AGENT", label) { return "g" }
    if reTest("^(DOME|PANEL LT|ANN LT|MODE SEL|LDG ELEV|CAB FANS)$", label) { return "k" }
    if sec == "EXT LT" || sec == "SIGNS" || reTest("^(ENG 1|ENG 2|FUEL SYS|IGN A/B)$", label) { return "t" }
    return "p"
}
func ovStatic(_ g: Canvas2DContext, _ ty: String, _ cx: Double, _ cy: Double, _ label: String, _ lab: String) {
    if ty == "p" || ty == "g" { return }
    g.fillStyle = "#0b0e10"; g.fillRect(cx, cy, 36, 34); g.strokeStyle = "#56616a"; g.lineWidth = 1.4; g.strokeRect(cx + 0.5, cy + 0.5, 35, 34)
    let fit: (String, Double, Double) -> Void = { t, x, y in
        var f = 6.5; g.font = "bold " + jsNumberString(f) + "px sans-serif"
        while g.measureText(t).width > 33 && f > 4 { f -= 0.5; g.font = "bold " + jsNumberString(f) + "px sans-serif" }
        g.fillStyle = lab; g.textAlign = "center"; g.fillText(t, x, y)
    }
    if ty == "t" { fit(label, cx + 18, cy + 9); g.fillStyle = "#1b2024"; g.beginPath(); g.arc(cx + 18, cy + 22, 7, 0, 7); g.fill(); g.strokeStyle = "#5d676e"; g.lineWidth = 1.5; g.stroke() }
    else {
        fit(label, cx + 18, cy + 31); g.fillStyle = "#15191c"; g.beginPath(); g.arc(cx + 18, cy + 15, 10.5, 0, 7); g.fill(); g.strokeStyle = "#7a858c"; g.lineWidth = 1.5; g.stroke(); g.strokeStyle = "#cfd6da"; g.lineWidth = 1
        for i in -2...2 { let a = Double(i) * 0.62; g.beginPath(); g.moveTo(cx + 18 + sin(a) * 12.5, cy + 15 - cos(a) * 12.5); g.lineTo(cx + 18 + sin(a) * 14.5, cy + 15 - cos(a) * 14.5); g.stroke() }
    }
}
func ovDyn(_ g: Canvas2DContext, _ it: OvItem, _ on: Bool, _ fr: Bool, _ bl: Bool) {
    let x = it.x, y = it.y, ty = it.ty; if ty == "p" { return }; g.save()
    if ty == "t" {
        let cx = x + 18, ty2 = on ? y + 8 : y + 31; g.lineCap = "round"; g.strokeStyle = "#d9e0e5"; g.lineWidth = 4.5; g.beginPath(); g.moveTo(cx, y + 22); g.lineTo(cx, ty2); g.stroke(); g.fillStyle = on ? "#3dc0ff" : "#8a949b"; g.beginPath(); g.arc(cx, ty2, 3, 0, 7); g.fill()
    } else if ty == "k" {
        let a = on ? 0.9 : -0.9; g.lineCap = "round"; g.strokeStyle = on ? "#3dc0ff" : "#e8edf0"; g.lineWidth = 2.6; g.beginPath(); g.moveTo(x + 18, y + 15); g.lineTo(x + 18 + sin(a) * 8, y + 15 - cos(a) * 8); g.stroke()
    } else if !on {
        g.beginPath(); g.rect(x + 2, y + 2, it.w - 4, it.h - 4); g.clip(); g.fillStyle = "rgba(205,45,32,.62)"; g.fillRect(x + 2, y + 2, it.w - 4, it.h - 4); g.strokeStyle = "rgba(255,255,255,.2)"; g.lineWidth = 1
        var i = -30.0; while i < 40 { g.beginPath(); g.moveTo(x + 2 + i, y + it.h - 2); g.lineTo(x + 32 + i, y + 2); g.stroke(); i += 8 }
        g.strokeStyle = "rgba(255,210,200,.75)"; g.strokeRect(x + 2.5, y + 2.5, it.w - 5, it.h - 5)
    } else { g.fillStyle = "rgba(205,45,32,.9)"; g.fillRect(x + 2, y - 3, it.w - 4, 4) }
    g.restore()
}
func ovFault(_ it: OvItem) -> Bool {
    let L = it.label
    if reTest("FIRE", L) { let i = reTest("1", L) ? 0 : reTest("2", L) ? 1 : -1; return i >= 0 && st.fire[i] > 0 }
    if reTest("ENG ?1|GEN 1", L) { return st.cut[0] != 0 }; if reTest("ENG ?2|GEN 2", L) { return st.cut[1] != 0 }
    if reTest("TK|FUEL", L) { return st.fsys && st.fuel < 500 }; return false
}
func ovhDyn(_ force: Bool = false) {
    guard let D = OVD, st != nil else { return }
    let bl = jsMod(performanceNow(), 800) < 400; var S: [(OvItem, Bool, Bool, Bool)] = []; var sig = PWR.ok != 0 ? "p" : "n"
    for it in OVI {
        let on = it.k != nil ? (CKA[it.k!]?.1?() ?? false) : OVB[it.id]!.on != 0, f = ovFault(it), fr = it.fire && f
        S.append((it, on, f, fr)); sig += (on ? "1" : "0") + (f ? "1" : "0") + (fr && bl ? "1" : "0")
    }
    if !force && sig == D.sig { return }; D.sig = sig; let g = D.g; g.setTransform(2, 0, 0, 2, 0, 0); g.clearRect(0, 0, 1024, 256)
    for (it, on, f, fr) in S {
        let x = it.x, y = it.y
        if fr && bl { g.save(); g.shadowColor = "#ff3b2a"; g.shadowBlur = 10; g.fillStyle = "#ff3b2a"; g.fillRect(x + 3, y + 3, it.w - 6, it.h - 6); g.restore() }
        if f && PWR.ok != 0 { g.save(); g.shadowColor = "#ffb020"; g.shadowBlur = 8; g.fillStyle = "#ffb020"; g.fillRect(x + 5, y + 3, it.w - 10, 5); g.restore() }
        if it.ty == "p" || it.ty == "g" {
            g.save()
            if PWR.ok == 0 { g.fillStyle = "#262b30" } else if on { g.shadowColor = "#3dc0ff"; g.shadowBlur = 6; g.fillStyle = "rgba(70,185,255,.85)" } else { g.shadowColor = "#fff"; g.shadowBlur = 6; g.fillStyle = "#f4f4f4" }
            g.fillRect(x + 5, y + it.h - 8, it.w - 10, 5); g.restore()
        }
        ovDyn(g, it, on, fr, bl)
    }
    D.t.needsUpdate = true
}
/* ===== FCU (오토파일럿 제어 모듈) ===== */
func fcuAP(_ n: Int) {
    if st.dead || st.ej { return }
    if ap.on == 0 { apT(); if ap.on != 0 { ap.ch = Double(n) }; return }
    if ap.appr != 0 { toast("APPR 중 AP 전환 불가", "w"); return }
    ap.ch = Double((Int(ap.ch == 0 ? 1 : ap.ch)) ^ n); if ap.ch == 0 { apT() } else { toast("AP " + (ap.ch == 3 ? "1+2" : ap.ch == 1 ? "1" : "2") + " 연결", "g") }
}
func fcuAthr() { ap.noAt = Double(Int(ap.noAt) ^ 1); toast("A/THR " + (ap.noAt != 0 ? "OFF — 스로틀 수동" : "ON"), ap.noAt != 0 ? "w" : "g") }
func fcuExp() { if ap.on == 0 { toast("AP를 먼저 켜세요", "w"); return }; ap.exp = Double(Int(ap.exp) ^ 1); toast("EXPED " + (ap.exp != 0 ? "ON" : "OFF"), ap.exp != 0 ? "g" : "") }
func fcuPush(_ k: String) {
    if ap.appr != 0 { toast("APPR 중에는 변경 불가", "w"); return }
    if k == "s" { ap.spdT = Swift.max(60 / 1.944, st.ias); toast("SPD 현재 속도 유지") } else if k == "h" { ap.nav = 0; ap.hdgT = jsMod(jsRound(att().hd), 360); toast("HDG 현재 방향 유지") }
    else if k == "a" { ap.altT = P.position.y; ap.vsOn = 0; toast("ALT 현재 고도 고정") } else { ap.vsOn = 1; ap.vsSel = 0; toast("V/S 0") }
}
func drawMCP(_ g: Canvas2DContext) {
    let W = 1024.0, H = 128.0; g.clearRect(0, 0, W, H)
    g.fillStyle = "#171b1e"; g.fillRect(0, 0, W, H); g.strokeStyle = "#050607"; g.lineWidth = 4; g.strokeRect(2, 2, W - 4, H - 4)
    let am = "#ffae3a", tx = "#e7dcc2", spd = jsRound(ap.spdT * 1.944), hdg = padStart(jsNumberString(jsMod(jsRound(ap.hdgT), 360)), 3, "0"), alt = jsRound(ap.altT * 3.281 / 100) * 100
    let win: (Double, String, String, String, String, Double) -> Void = { x, lbl, sub, val, ghost, size in
        g.fillStyle = tx; g.font = "bold 15px sans-serif"; g.textAlign = "left"; g.fillText(lbl, x, 30); g.fillStyle = "#8f9aa1"; g.font = "bold 10px sans-serif"; g.fillText(sub, x + g.measureText(lbl).width + 8, 30)
        g.fillStyle = "#020302"; g.fillRect(x, 38, 136, 60); g.strokeStyle = "#000"; g.lineWidth = 3; g.strokeRect(x, 38, 136, 60); g.strokeStyle = "rgba(255,255,255,.14)"; g.lineWidth = 1; g.strokeRect(x - 2, 36, 140, 64)
        g.textAlign = "right"; g.font = "bold " + jsNumberString(size) + "px monospace"; g.fillStyle = "rgba(255,150,30,.08)"; g.fillText(ghost, x + 128, 86)
        g.save(); g.shadowColor = "#ff9a1f"; g.shadowBlur = 14; g.fillStyle = am; g.fillText(val, x + 128, 86); g.restore()
    }
    win(14, "SPD", "MACH", jsNumberString(spd), "888", 46)
    win(214, "HDG", "TRK  LAT", hdg, "888", 46)
    win(414, "ALT", "LVL/CH", jsNumberString(alt), "88888", 38)
    let vs = ap.vsOn != 0 ? (ap.vsSel >= 0 ? "+" : "-") + padStart(jsNumberString(abs(jsRound(ap.vsSel * 196.85 / 100) * 100)), 4, "0") : "-----"
    win(614, "V/S", "FPA", vs, "-8888", 38)
    g.textAlign = "center"; g.font = "bold 10px sans-serif"; g.fillStyle = fcu1k != 0 ? "#8f9aa1" : am; g.fillText("100", 470, 116); g.fillStyle = fcu1k != 0 ? am : "#8f9aa1"; g.fillText("1000", 500, 116)
    g.fillStyle = "#8f9aa1"; g.fillText("PUSH LEVEL", 682, 116); g.fillText("PUSH HOLD", 82, 116); g.fillText("PUSH HOLD", 282, 116)
    // 노브
    for kx in [178.0, 378, 578, 778] { g.save(); g.fillStyle = "rgba(0,0,0,.55)"; g.beginPath(); g.arc(kx, 64, 31, 0, 7); g.fill(); g.strokeStyle = "#59636b"; g.lineWidth = 2; g.stroke(); g.restore() }
    // 버튼
    let chv = Int(ap.appr != 0 ? 3 : (ap.ch == 0 ? 1 : ap.ch))
    let lit: [Bool] = [ap.on != 0 && ap.nav != 0, ap.on != 0 && (chv & 1) != 0, ap.on != 0 && (chv & 2) != 0, ap.on != 0 && ap.noAt == 0, ap.on != 0 && ap.exp != 0, ap.appr != 0]
    for (i, t) in ["LNAV", "AP1", "AP2", "A/THR", "EXPED", "APPR"].enumerated() {
        let x = 818 + Double(i % 3) * 66, y = 12 + Double(i / 3) * 58
        g.fillStyle = "#262c30"; g.fillRect(x, y, 58, 50); g.strokeStyle = "#050607"; g.lineWidth = 2.5; g.strokeRect(x + 1, y + 1, 56, 48); g.fillStyle = "rgba(255,255,255,.08)"; g.fillRect(x + 2, y + 2, 54, 3)
        g.fillStyle = tx; g.font = "bold 13px sans-serif"; g.textAlign = "center"; g.fillText(t, x + 29, y + 24)
        g.fillStyle = "#0b0e0f"; g.fillRect(x + 9, y + 34, 40, 7); if lit[i] { g.save(); g.shadowColor = "#35f08a"; g.shadowBlur = 12; g.fillStyle = "#35f08a"; g.fillRect(x + 9, y + 34, 40, 7); g.restore() }
    }
}

/* ===== MCDU ===== */
final class MCT { var pg = "F-PLN", sp = "", msg = "", mt = 0.0 }
let MC = MCT()
let MCKS: [String] = ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "+/-"] + "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { String($0) } + ["/", "SP", "DEL", "CLR"]
struct MCPage { var t: String; var r: [MCRow]; var scroll = false }
final class MCRow {
    var l: String, lc: String, lf: (() -> Void)?, r: String?, rc: String?, rf: (() -> Void)?
    var ls = "", rs = ""
    init(_ l: String, _ lc: String, _ lf: (() -> Void)? = nil, _ r: String? = nil, _ rc: String? = nil, _ rf: (() -> Void)? = nil) { self.l = l; self.lc = lc; self.lf = lf; self.r = r; self.rc = rc; self.rf = rf }
}
func mcMsg(_ m: String) { MC.msg = m; MC.mt = performanceNow() + 2500; drawMCDU() }
var mcKey: (String, Bool) -> Void = { t, fn in mcKeyBase(t, fn) }
func mcKeyBase(_ t: String, _ fn: Bool) {
    if PWR.ok == 0 { return }
    if fn { MC.pg = t; MC.msg = ""; drawMCDU(); return }
    if t == "CLR" { if !MC.sp.isEmpty { MC.sp = String(MC.sp.dropLast()) } else { MC.msg = "" } }
    else if t == "DEL" { MC.sp = "" }
    else if t == "SP" { if MC.sp.count < 14 { MC.sp += " " } }
    else if t == "+/-" { MC.sp = MC.sp.first == "-" ? String(MC.sp.dropFirst()) : "-" + MC.sp }
    else if MC.sp.count < 14 { MC.sp += t }
    drawMCDU()
}
var mcLsk: (Int, Int) -> Void = { side, k in mcLskBase(side, k) }
func mcLskBase(_ side: Int, _ k: Int) {
    if PWR.ok == 0 { return }
    let rows = mcRows().r; if k >= rows.count { return }
    let r = rows[k]; let f = side != 0 ? r.rf : r.lf
    if let f = f { f(); drawMCDU() }
}
func mcDest(_ i: Int) {
    if i == (st.dep ?? 0) { mcMsg("SAME AS DEPARTURE"); return }
    st.tgt = i; MC.sp = ""; mcMsg("DEST " + RW[i].sn + " SET")
}
var mcRows: () -> MCPage = { mcRowsBase() }
func mcRowsBase() -> MCPage {
    let b = brgTo(), kt = st.ias * 1.944, alt = P.position.y * 3.281, gs = Swift.max(1, st.v.length()), eta = Swift.min(5999, b.d / gs)
    func f(_ n: Double) -> String { return jsNumberString(jsRound(n)) }
    func pd(_ v: Double) -> String { return padStart(jsNumberString(v), 2, "0") }
    let G = "#2cff7a", W = "#fff", M = "#ff6bd6", C = "#3dc0ff", A = "#ffb020"
    func row(_ l: String, _ lc: String, _ lf: (() -> Void)? = nil, _ r: String? = nil, _ rc: String? = nil, _ rf: (() -> Void)? = nil) -> MCRow { return MCRow(l, lc, lf, r, rc, rf) }
    let mn: () -> Void = { MC.pg = "MENU" }
    func pg(_ n: String) -> () -> Void { return { MC.pg = n } }
    let tg = st.tgt >= 0 && st.tgt < RW.count ? RW[st.tgt].sn : "----", dpi = st.dep ?? 0, dp = dpi >= 0 && dpi < RW.count ? RW[dpi].sn : "----"
    func onf(_ v: Bool) -> String { return v ? "ON" : "OFF" }
    switch MC.pg {
    case "F-PLN":
        return MCPage(t: "ACTIVE / F-PLN", r: [row("FROM " + dp, G), row("TO   " + tg, M, {
            let q = MC.sp.trimmingCharacters(in: .whitespaces).uppercased(), i = RW.firstIndex(where: { $0.sn == q })
            if q.isEmpty { mcMsg("TYPE AIRPORT + PRESS LSK"); return }; guard let ii = i else { mcMsg("NOT IN DATABASE"); return }; mcDest(ii)
        }), row("DIST " + toFixed(b.d / 1000, 1) + "KM", C, nil, "ETA " + pd((eta / 60).rounded(.down)) + ":" + pd(jsMod(eta, 60).rounded(.down)), C), row("SPD " + f(kt) + "KT", G, nil, "ALT " + f(alt) + "FT", G), row("<DIR TO", W, pg("DIR")), row("<MENU", G, mn)])
    case "DIR", "AIRPT":
        var rows: [MCRow] = []
        for (i, a) in RW.prefix(5).enumerated() { rows.append(row("<" + a.sn + (i == st.tgt ? " *" : ""), i == st.tgt ? M : G, { mcDest(i) }, f(hypot(P.position.x - a.x, P.position.z - a.z, 0) / 1000) + "KM", C)) }
        rows.append(row("<MENU", G, mn))
        return MCPage(t: MC.pg == "DIR" ? "DIRECT TO" : "AIRPORTS", r: Array(rows.prefix(6)))
    case "PROG":
        return MCPage(t: "PROGRESS", r: [row("TO " + tg, M), row("DIST " + toFixed(b.d / 1000, 1) + "KM", C), row("IAS " + f(kt) + "KT", G, nil, "ALT " + f(alt) + "FT", G), row("V/S " + f(st.v.y * 196.85) + "FPM", G), row("FUEL " + f(st.fuel) + "KG", A), row("<MENU", G, mn)])
    case "PERF":
        return MCPage(t: "PERF", r: [row("VR " + f(VR * 1.944) + "KT", G), row("<FLAP " + jsNumberString(st.flap), W, { flap() }), row("<GEAR " + (st.gt != 0 ? "DOWN" : "UP"), W, { gear() }, "SPD BRK>", A, { spl() }), row("TRIM " + (st.trim >= 0 ? "+" : "") + f(st.trim * 100), C, nil, "RESET>", A, { st.trim = 0 }), row("", W), row("<MENU", G, mn)])
    case "INIT":
        return MCPage(t: "INIT", r: [row("<A/P " + onf(ap.on != 0), G, { apT() }), row("<A/THR", G, { fcuAthr() }), row("<NAV", G, { apNavT() }), row("<APPR ILS", G, { appr() }), row("", W), row("<MENU", G, mn)])
    case "DATA":
        return MCPage(t: "DATA", r: [row("N1 ENG" + (engO.count > 2 ? " L " : "1 ") + f(st.n1[0] * 100) + "%", G), row("N1 ENG" + (engO.count > 2 ? " R " : "2 ") + f(st.n1[1] * 100) + "%", G), row("FUEL " + f(st.fuel) + "KG", A), row("PAX " + jsNumberString(Double(Int(st.pax))), C), row("THR " + f(st.thr * 100) + "%", G), row("<MENU", G, mn)])
    case "RAD":
        return MCPage(t: "RADIO NAV", r: [row("ILS " + tg, M), row("FREQ 110.30", C), row("<APPR ARM", G, { appr() }), row("", W), row("", W), row("<MENU", G, mn)])
    case "FUEL":
        return MCPage(t: "FUEL", r: [row("FOB " + f(st.fuel) + "KG", G), row(f(st.fuel / FMAX * 100) + "% FULL", C), row("<SYSTEM " + onf(st.fsys), A, { fuelT() }), row("", W), row("", W), row("<MENU", G, mn)])
    case "SEC":
        return MCPage(t: "ENGINES", r: [row("<ENG 1 " + (st.cut[0] != 0 ? "OFF" : "RUN"), st.cut[0] != 0 ? A : G, { engT(0) }), row("<ENG 2 " + (st.cut[1] != 0 ? "OFF" : "RUN"), st.cut[1] != 0 ? A : G, { engT(1) }), row("", W), row("", W), row("", W), row("<MENU", G, mn)])
    case "ATC":
        return MCPage(t: "ATC / SYS", r: [row("<MUTE ALARM", A, { muteT() }), row("<DAY/NIGHT", W, { sky() }), row("<PUSHBACK", C, { pbReq() }), row("<EMER EXIT x2", A, { ejectBtn() }), row("<SLOW MOTION", W, { slowT() }), row("<MENU", G, mn)])
    default:
        return MCPage(t: "MCDU MENU", r: [row("<F-PLN", G, pg("F-PLN"), "AIRPT>", G, pg("AIRPT")), row("<PROG", G, pg("PROG"), "RAD>", G, pg("RAD")), row("<PERF", G, pg("PERF"), "SEC>", G, pg("SEC")), row("<INIT", G, pg("INIT"), "ATC>", G, pg("ATC")), row("<DATA", G, pg("DATA"), "DIR>", G, pg("DIR")), row("<FUEL", G, pg("FUEL"))])
    }
}
var drawMCDU: () -> Void = { drawMCDUBase() }
func drawMCDUBase() {
    guard let m = MCDR, st != nil else { return }
    let g = m.g, pg = mcRows(), now = performanceNow(); if !MC.msg.isEmpty && now > MC.mt { MC.msg = "" }
    g.fillStyle = "#14181b"; g.fillRect(0, 0, 256, 192); g.fillStyle = "#020503"; g.fillRect(18, 14, 220, 166); g.strokeStyle = "#000"; g.lineWidth = 4; g.strokeRect(18, 14, 220, 166)
    g.strokeStyle = "#4a545b"; g.lineWidth = 3; g.beginPath(); g.moveTo(2, 192); g.lineTo(2, 2); g.lineTo(254, 2); g.lineTo(254, 192); g.stroke()
    g.font = "bold 12px monospace"; g.textAlign = "center"; g.fillStyle = "#fff"; g.fillText(pg.t, 128, 27)
    for k in 0..<6 {
        g.fillStyle = "#59636b"; g.fillRect(4, 32 + Double(k) * 24, 10, 12); g.fillRect(242, 32 + Double(k) * 24, 10, 12)
        if k >= pg.r.count { continue }
        let r = pg.r[k]; let y = 42 + Double(k) * 24
        if !r.l.isEmpty { g.textAlign = "left"; g.fillStyle = r.lc; g.fillText(r.l, 24, y) }
        if let rr = r.r, !rr.isEmpty { g.textAlign = "right"; g.fillStyle = r.rc ?? "#000"; g.fillText(rr, 232, y) }
    }
    g.textAlign = "left"
    if !MC.msg.isEmpty { g.fillStyle = "#ffb020"; g.fillText(MC.msg, 24, 176) } else { g.fillStyle = "#fff"; g.fillText(!MC.sp.isEmpty ? MC.sp + (jsMod(now, 900) < 450 ? "_" : " ") : "[         ]", 24, 176) }
    m.t.needsUpdate = true
}
/// 원본은 첫 줄이 `return;` 이라 아무 것도 하지 않는다 (엔진/연료 미믹 — 비활성).
func drawMimic() { return }
