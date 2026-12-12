// 07-instruments-ui.js (입력 / 배치 편집 / 진짜 HUD / 사출 조종사·낙하산 / 줌·PC·모바일 모드)
import Foundation

/* ===================== 입력 ===================== */
final class PtRec { var id: Int; var x: Double; var y: Double; init(_ id: Int, _ x: Double, _ y: Double) { self.id = id; self.x = x; self.y = y } }
final class PinchT { var d: Double, mx: Double, my: Double; init(_ d: Double, _ mx: Double, _ my: Double) { self.d = d; self.mx = mx; self.my = my } }
var KF: [String: () -> Void] = [:]
var PT2: [PtRec] = []          // Map(pointerId -> {x,y}) : 삽입 순서 유지
var pinch: PinchT? = nil
var dx0 = 0.0, dy0 = 0.0, lx = 0.0, ly = 0.0
func lookBy(_ dx: Double, _ dy: Double) { LK.y = cl(LK.y - dx * 0.004, -2.8, 2.8); LK.p = cl(LK.p - dy * 0.004, -1.2, 1); LK.t = performanceNow() }
func pt2Set(_ id: Int, _ x: Double, _ y: Double) { if let r = PT2.first(where: { $0.id == id }) { r.x = x; r.y = y } else { PT2.append(PtRec(id, x, y)) } }

func core07_initInput() {
    do {
        var gyT: TimerID? = nil, gyLong = false
        let gb = DOM("gyroBtn"), gc: () -> Void = { clearTimeout(gyT) }
        gb.addEventListener("pointerdown") { _ in
            gyLong = false; gc()
            gyT = setTimeout({ if gyro.enabled { gyLong = true; gyroCalibrate(); toast("자이로 중립 자세 재설정", "g") } }, 650)
        }
        for t in ["pointerup", "pointerleave", "pointercancel"] { gb.addEventListener(t) { _ in gc() } }
        gb.addEventListener("click") { _ in if gyLong { gyLong = false; return }; gyroToggle() }
    }
    KF = ["KeyK": { engT(2) }, "KeyJ": fuelT, "Equal": { zoomBy(1.2) }, "Minus": { zoomBy(1 / 1.2) }, "NumpadAdd": { zoomBy(1.2) }, "NumpadSubtract": { zoomBy(1 / 1.2) }, "KeyI": appr, "KeyZ": spl, "KeyY": { splStep(-1) }, "KeyN": rev, "KeyL": sky, "KeyO": { ltqT?() }, "BracketRight": { trm(0.05) }, "BracketLeft": { trm(-0.05) }, "KeyG": gear, "KeyV": flap, "KeyP": apT, "KeyC": camN, "KeyX": ejectBtn, "KeyB": brk, "KeyT": asst, "KeyM": muteT, "Space": slowT, "KeyH": { DOM("hp").style["display"] = DOM("hp").style["display"] == "flex" ? "none" : "flex" },
        "Digit1": { handle(0) }, "Digit2": { handle(1) }, "Digit3": { bottle(0) }, "Digit4": { bottle(1) }, "Digit5": { killEng(0) }, "Digit6": { killEng(1) }, "Digit7": { fire(0) }, "Digit8": { fire(1) }, "Digit9": killTail, "Digit0": { killWing(0) }, "Backslash": { killWing(1) }, "Quote": { destroyPart("f") }]
    addEventListener("keydown") { e in
        snd.initAudio(); K[e.code] = true
        if e.code == "KeyR" || e.code == "KeyF" || e.code.hasPrefix("Shift") || e.code.hasPrefix("Control") { THT = nil }
        if e.code.hasPrefix("Arrow") || e.code == "Space" || e.code.hasPrefix("Control") || e.code == "Quote" { e.preventDefault() }
        if let f = KF[e.code], !e.repeat_ { f() }
    }
    addEventListener("keyup") { e in K[e.code] = false }
    let cv = R.domElement
    cv.addEventListener("contextmenu") { e in e.preventDefault() }
    cv.addEventListener("pointerdown") { e in
        snd.initAudio()
        if e.isPrimary { PT2.removeAll(); pinch = nil }
        pt2Set(e.pointerId, e.clientX, e.clientY); cv.setPointerCapture(e.pointerId)
        if PT2.count >= 2 {
            let a = PT2[0], b = PT2[1]; pinch = PinchT(hypot(a.x - b.x, a.y - b.y, 0), (a.x + b.x) / 2, (a.y + b.y) / 2); dr.on = 0; dr.x = 0; dr.y = 0; LK.on = 0; return
        }
        dx0 = e.clientX; lx = e.clientX; dy0 = e.clientY; ly = e.clientY
        if e.pointerType == "mouse" && e.button == 2 { LK.on = 1; LK.t = performanceNow(); return }
        dr.on = 1; dr.x = 0; dr.y = 0
    }
    cv.addEventListener("pointermove") { e in
        if PT2.contains(where: { $0.id == e.pointerId }) { pt2Set(e.pointerId, e.clientX, e.clientY) }
        if let pn = pinch, PT2.count >= 2 {
            let a = PT2[0], b = PT2[1], d = hypot(a.x - b.x, a.y - b.y, 0), mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2
            if pn.d > 8 && d > 8 && abs(d - pn.d) > 0.5 { zoomBy(d / pn.d) }
            let ddx = mx - pn.mx, ddy = my - pn.my
            if cm == 1 && !st.dead { lookBy(ddx, ddy) } else if cm == 2 || st.dead { orb.y -= ddx * 0.006; orb.p = cl(orb.p + ddy * 0.005, -0.3, 1.4) }
            pn.d = d; pn.mx = mx; pn.my = my; return
        }
        if LK.on != 0 { lookBy(e.clientX - lx, e.clientY - ly); lx = e.clientX; ly = e.clientY; return }
        if dr.on == 0 { return }
        if fc != 0 { fcY -= (e.clientX - lx) * 0.005; fcPt = cl(fcPt - (e.clientY - ly) * 0.005, -1.5, 1.5); lx = e.clientX; ly = e.clientY; return }
        if cm == 2 || st.dead { orb.y -= (e.clientX - lx) * 0.006; orb.p = cl(orb.p + (e.clientY - ly) * 0.005, -0.3, 1.4); lx = e.clientX; ly = e.clientY }
        else {
            dr.x = cl((e.clientX - dx0) / 90, -1, 1); dr.y = cl((e.clientY - dy0) / 90, -1, 1); if abs(dr.x) < 0.12 { dr.x = 0 }; if abs(dr.y) < 0.12 { dr.y = 0 }
        }
    }
    let up: (Ev) -> Void = { e in
        PT2.removeAll { $0.id == e.pointerId }; if PT2.count < 2 { pinch = nil }
        if PT2.count == 0 { dr.on = 0; dr.x = 0; dr.y = 0; LK.on = 0 }
    }
    cv.addEventListener("pointerup", up); cv.addEventListener("pointercancel", up); cv.addEventListener("lostpointercapture", up)
    addEventListener("pointerup", capture: true) { e in if PT2.contains(where: { $0.id == e.pointerId }) { up(e) } }
    addEventListener("pointercancel", capture: true) { e in if PT2.contains(where: { $0.id == e.pointerId }) { up(e) } }
    addEventListener("blur") { _ in PT2.removeAll(); pinch = nil; dr.on = 0; dr.x = 0; dr.y = 0; LK.on = 0 }
    cv.addEventListener("wheel") { e in zoomBy(exp(-e.deltaY * 0.0012)) }
    addEventListener("resize") { _ in C.aspect = innerWidth / innerHeight; C.updateProjectionMatrix(); R.setSize(Int(innerWidth), Int(innerHeight)) }
}

/* ===================== 배치 편집 (이동/크기/숨김, 저장) ===================== */
final class LyC { var x: Double? = nil, y: Double? = nil, s: Double? = nil, hide: Bool? = nil }
final class LYT {
    let ids: [(String, String)] = [("cockpit", "계기판"), ("L", "좌 패널"), ("Rt", "우 패널"), ("thr", "스로틀"), ("nav", "내비")]
    var cfg: [String: LyC] = [:]; var hsv: Double? = nil, hcv: Double? = nil
    var edit = false
    var hs: [String: El] = [:]
}
let LY = LYT()
final class HCT { var s = 1.0, col = 0 }
let HC = HCT()
func core07_initLayout() {
    if let raw = LS.get("sim_layout") ?? Optional("{}"), let data = raw.data(using: .utf8), let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
        for (k, v) in o {
            if k == "_hs" { LY.hsv = (v as? NSNumber)?.doubleValue } else if k == "_hc" { LY.hcv = (v as? NSNumber)?.doubleValue }
            else if let d = v as? [String: Any] {
                let c = LyC(); c.x = (d["x"] as? NSNumber)?.doubleValue; c.y = (d["y"] as? NSNumber)?.doubleValue; c.s = (d["s"] as? NSNumber)?.doubleValue
                if let h = d["hide"] as? NSNumber { c.hide = h.boolValue }
                LY.cfg[k] = c
            }
        }
    }
    HC.s = (LY.hsv.flatMap { $0 == 0 ? nil : $0 } ?? 100) / 100; HC.col = Int(LY.hcv ?? 0)
    DOM("tbe").onclick = { _ in lyEdit(!LY.edit) }; DOM("ebd").onclick = { _ in lyEdit(false) }
    DOM("ebr").onclick = { _ in
        for (id, _) in LY.ids { LY.cfg[id] = nil; let e = DOM(id); e.classes.remove("cu", "hid"); e.style.removeProperty("--cx"); e.style.removeProperty("--cy"); e.style.removeProperty("--cs") }
        HC.s = 1; HC.col = 0; DOM("hs").value = "100"; lySave(); lyEdit(true)
    }
    DOM("hs").value = jsNumberString(jsRound(HC.s * 100)); DOM("hs").oninput = { e in HC.s = (Double(e.target?.value ?? "") ?? 0) / 100; lySave() }
    DOM("hcb").onclick = { _ in HC.col = (HC.col + 1) % 4; lySave() }
    _ = setInterval({ if LY.edit { lyHandles() } }, 100)
    for (id, _) in LY.ids { lyApply(id) }
}
func lySave() {
    LY.hsv = Double(jsRound(HC.s * 100)); LY.hcv = Double(HC.col)
    var o: [String: Any] = ["_hs": LY.hsv!, "_hc": LY.hcv!]
    for (k, c) in LY.cfg { var d: [String: Any] = [:]; if let x = c.x { d["x"] = x }; if let y = c.y { d["y"] = y }; if let s = c.s { d["s"] = s }; if let h = c.hide { d["hide"] = h }; o[k] = d }
    if let data = try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys]), let s = String(data: data, encoding: .utf8) { LS.set("sim_layout", s) }
}
func lyApply(_ id: String) {
    let e = DOM(id), c = LY.cfg[id]
    if let c = c, let cx = c.x {
        e.classes.add("cu"); e.style.setProperty("--cx", jsNumberString(cx) + "px"); e.style.setProperty("--cy", jsNumberString(c.y ?? 0) + "px"); e.style.setProperty("--cs", jsNumberString(c.s.flatMap { $0 == 0 ? nil : $0 } ?? 1))
    } else { e.classes.remove("cu") }
    e.toggle("hid", c?.hide == true)
}
func lyHandles() {
    for (id, _) in LY.ids {
        guard let h = LY.hs[id] else { continue }
        let e = DOM(id), r = e.getBoundingClientRect()
        h.style["left"] = jsNumberString(Swift.min(innerWidth - 30, r.right - 14)) + "px"; h.style["top"] = jsNumberString(Swift.min(innerHeight - 30, r.bottom - 14)) + "px"
    }
}
func lyBegin(_ id: String) {
    let e = DOM(id); e.classes.add("ed")
    e.addEventListener("click", capture: true) { ev in if LY.edit { ev.preventDefault(); ev.stopPropagation() } }
    e.addEventListener("pointerdown", capture: true) { ev in
        if !LY.edit { return }
        ev.preventDefault(); ev.stopPropagation()
        let r = e.getBoundingClientRect(); let c: LyC; if let cc = LY.cfg[id] { c = cc } else { c = LyC(); LY.cfg[id] = c }
        if c.x == nil { c.x = r.left; c.y = r.top; c.s = 1; lyApply(id) }
        let ox = ev.clientX - c.x!, oy = ev.clientY - c.y!; e.setPointerCapture(ev.pointerId)
        var mvId = 0, upId = 0
        let mv: (Ev) -> Void = { q in c.x = cl(q.clientX - ox, -r.width * 0.7, innerWidth - 30); c.y = cl(q.clientY - oy, -10, innerHeight - 30); lyApply(id) }
        let upf: (Ev) -> Void = { _ in e.removeEventListener(mvId); e.removeEventListener(upId); lySave() }
        mvId = e.addEventListener("pointermove", mv); upId = e.addEventListener("pointerup", upf)
    }
    let h = document.createElement("div"); h.className = "rsz"; h.textContent = "●"; document.body.appendChild(h); LY.hs[id] = h
    h.addEventListener("pointerdown") { ev in
        ev.preventDefault(); ev.stopPropagation()
        let r = e.getBoundingClientRect(); let c: LyC; if let cc = LY.cfg[id] { c = cc } else { c = LyC(); LY.cfg[id] = c }
        if c.x == nil { c.x = r.left; c.y = r.top; c.s = 1; lyApply(id) }
        let s0 = c.s.flatMap { $0 == 0 ? nil : $0 } ?? 1, w0 = r.width, x0 = ev.clientX; h.setPointerCapture(ev.pointerId)
        var mvId = 0, upId = 0
        let mv: (Ev) -> Void = { q in c.s = cl(s0 * (w0 + q.clientX - x0) / w0, 0.35, 2.4); lyApply(id) }
        let upf: (Ev) -> Void = { _ in h.removeEventListener(mvId); h.removeEventListener(upId); lySave() }
        mvId = h.addEventListener("pointermove", mv); upId = h.addEventListener("pointerup", upf)
    }
}
func lyEdit(_ on: Bool) {
    LY.edit = on; document.body.classList.toggle("editing", on)
    for (id, _) in LY.ids { if on && LY.hs[id] == nil { lyBegin(id) }; let e = DOM(id); e.toggle("ed", on); if on { e.classes.remove("hid") } }
    if !on { for (id, _) in LY.ids { lyApply(id) } }
    if on {
        DOM("ebl").innerHTML = LY.ids.map { (id, n) in "<label><input type=\"checkbox\" data-h=\"" + id + "\"" + (LY.cfg[id]?.hide == true ? "" : " checked") + "> " + n + "</label>" }.joined()
        for i in DOM("ebl").querySelectorAll("input") {
            i.onchange = { _ in
                let k = i.dataset["h"] ?? ""; let c: LyC; if let cc = LY.cfg[k] { c = cc } else { c = LyC(); LY.cfg[k] = c }
                c.hide = !i.checked; lySave()
            }
        }
        lyHandles()
    }
}

/* ===================== 진짜 HUD (3D 화면 위 심볼만) ===================== */
var hc: El! = nil, hx: Canvas2DContext! = nil
let HCOL = ["#5dff9a", "#ffd34d", "#ffffff", "#7fe3ff"]
let hv = V3(), hf = V3()
var hudOn = 0.0
func hudSize() {
    let d = Swift.min(devicePixelRatio == 0 ? 1 : devicePixelRatio, 2.5)
    hc.width = innerWidth * d; hc.height = innerHeight * d; hx.setTransform(d, 0, 0, d, 0, 0)
}
func hudT() {
    hudOn = hudOn == 0 ? 1 : 0; document.body.classList.toggle("hudmode", hudOn != 0); DOM("tbu").toggle("on", hudOn != 0)
    if hudOn != 0 { cm = 1; toast("HUD 모드 — 조종석 시점. 배치 버튼으로 크기·색 조절, U 로 해제", "g") } else { hx.clearRect(0, 0, innerWidth, innerHeight) }
}
func core07_initHud() {
    hc = DOM("hudc"); hx = hc.getContext("2d")
    hudSize(); addEventListener("resize") { _ in hudSize() }
    DOM("tbu").onclick = { _ in hudT() }; KF["KeyU"] = hudT
}
func hp(_ x: Double, _ y: Double, _ z: Double) -> (Double, Double, Bool) {
    hv.set(x, y, z).multiplyScalar(3000).add(C.position)
    let front = V3(x, y, z).dot(C.getWorldDirection(hf)) > 0.15
    hv.project(C); return ((hv.x * 0.5 + 0.5) * innerWidth, (-hv.y * 0.5 + 0.5) * innerHeight, front)
}
func hd3(_ az: Double, _ el: Double) -> (Double, Double, Double) { return (sin(az) * cos(el), sin(el), -cos(az) * cos(el)) }
@inline(__always) func hpv(_ v: (Double, Double, Double)) -> (Double, Double, Bool) { return hp(v.0, v.1, v.2) }
func hudDraw() {
    if hudOn == 0 { return }
    let W = innerWidth, H = innerHeight, s = HC.s * Swift.min(1, Swift.max(0.6, Swift.min(W, H) / 520)), col = HCOL[HC.col], cx = W / 2, cy = H / 2, D = Double.pi / 180
    hx.clearRect(0, 0, W, H); C.updateMatrixWorld()
    let a = att(), hr = a.hd * D, spd = st.v.length(), kt = st.ias * 1.944, alt = P.position.y * 3.281, vs = st.v.y * 196.85
    hx.strokeStyle = col; hx.fillStyle = col; hx.lineWidth = 1.8; hx.shadowColor = "rgba(0,30,10,.9)"; hx.shadowBlur = 4; hx.lineJoin = "round"
    func T(_ t: String, _ x: Double, _ y: Double, _ sz: Double, _ al: String? = nil) { hx.font = "bold " + jsNumberString(sz * s) + "px \"B612\",monospace"; hx.textAlign = al ?? "center"; hx.fillText(t, x, y) }
    func line(_ p: (Double, Double, Bool), _ q: (Double, Double, Bool)) { if p.2 && q.2 { hx.moveTo(p.0, p.1); hx.lineTo(q.0, q.1) } }
    // 수평선 + 피치 래더 (월드 좌표 고정 = 실제 HUD처럼 정합)
    hx.beginPath()
    var el = -30
    while el <= 30 {
        let e = Double(el) * D
        if el == 0 { line(hpv(hd3(hr - 40 * D, 0)), hpv(hd3(hr - 5 * D, 0))); line(hpv(hd3(hr + 5 * D, 0)), hpv(hd3(hr + 40 * D, 0))); el += 5; continue }
        let t = (el > 0 ? -1.0 : 1.0) * 0.025
        for sg in [-1.0, 1.0] {
            let p0 = hpv(hd3(hr + sg * 4 * D, e)), p1 = hpv(hd3(hr + sg * 11 * D, e)); _ = hpv(hd3(hr + sg * 11 * D, e + t * (el > 0 ? -1 : 1) * -1))
            if el < 0 { let m = hpv(hd3(hr + sg * 7.5 * D, e)); line(p0, m) } else { line(p0, p1) }
            line(p1, (p1.0, p1.1 + (el > 0 ? 10 : -10) * s, p1.2))
        }
        el += 5
    }
    hx.stroke()
    el = -30
    while el <= 30 {
        if el != 0 {
            let p = hpv(hd3(hr + 13.5 * D, Double(el) * D)), q = hpv(hd3(hr - 13.5 * D, Double(el) * D))
            if p.2 { T(String(abs(el)), p.0, p.1 + 4 * s, 11, "center") }
            if q.2 { T(String(abs(el)), q.0, q.1 + 4 * s, 11, "center") }
        }
        el += 10
    }
    // 기수 기준(보어사이트) + 비행경로 벡터
    P.updateMatrixWorld(true); let f = hf.set(0, 0, -1).applyQuaternion(P.quaternion).clone(), bs = hp(f.x, f.y, f.z)
    if bs.2 { hx.beginPath(); hx.moveTo(bs.0 - 14 * s, bs.1); hx.lineTo(bs.0 - 5 * s, bs.1); hx.moveTo(bs.0 + 14 * s, bs.1); hx.lineTo(bs.0 + 5 * s, bs.1); hx.moveTo(bs.0, bs.1 - 5 * s); hx.lineTo(bs.0, bs.1 - 12 * s); hx.stroke() }
    if spd > 8 {
        let vv = hp(st.v.x / spd, st.v.y / spd, st.v.z / spd)
        if vv.2 { hx.beginPath(); hx.arc(vv.0, vv.1, 8 * s, 0, 7); hx.moveTo(vv.0 - 8 * s, vv.1); hx.lineTo(vv.0 - 22 * s, vv.1); hx.moveTo(vv.0 + 8 * s, vv.1); hx.lineTo(vv.0 + 22 * s, vv.1); hx.moveTo(vv.0, vv.1 - 8 * s); hx.lineTo(vv.0, vv.1 - 17 * s); hx.stroke() }
    }
    // 헤딩 테이프(상단)
    do {
        let w = 170 * s, y0 = cy - H * 0.34; hx.save(); hx.beginPath(); hx.rect(cx - w, y0 - 26 * s, w * 2, 50 * s); hx.clip(); hx.beginPath()
        for d in -40...40 { let dd = jsRound(a.hd) + Double(d), x = cx + (dd - a.hd) * 4 * s; if jsMod(dd, 5) != 0 { continue }; hx.moveTo(x, y0); hx.lineTo(x, y0 + (jsMod(dd, 10) != 0 ? 5 : 10) * s) }
        hx.stroke()
        for d in -40...40 {
            let dd = jsRound(a.hd) + Double(d); if jsMod(dd, 10) != 0 { continue }
            let n = jsMod(jsMod(dd, 360) + 360, 360), x = cx + (dd - a.hd) * 4 * s
            T(jsMod(n, 90) == 0 ? String(Array("NESW")[Int(n / 90)]) : String(Int(n / 10)), x, y0 - 4 * s, 12)
        }
        hx.restore()
        hx.beginPath(); hx.moveTo(cx, y0 + 13 * s); hx.lineTo(cx - 5 * s, y0 + 21 * s); hx.lineTo(cx + 5 * s, y0 + 21 * s); hx.closePath(); hx.fill(); T(padStart(jsNumberString(jsMod(jsRound(a.hd), 360)), 3, "0"), cx, y0 - 30 * s, 15)
    }
    // 속도 / 고도 / 수직속도
    let lxp = cx - Swift.min(W * 0.3, 250 * s), rx = cx + Swift.min(W * 0.3, 250 * s)
    hx.strokeRect(lxp - 34 * s, cy - 12 * s, 68 * s, 24 * s); T(jsNumberString(jsRound(kt)), lxp, cy + 7 * s, 20); T("KT", lxp, cy - 18 * s, 10); if ap.on != 0 { T("▸" + jsNumberString(jsRound(ap.spdT * 1.944)), lxp, cy + 34 * s, 12) }
    do { let m = spd / (340.3 - 0.0045 * Swift.min(Swift.max(P.position.y, 0), 11000)); if m > 0.4 { T("M" + String(toFixed(m, 2).dropFirst()), lxp, cy + 50 * s, 12) } }
    hx.strokeRect(rx - 40 * s, cy - 12 * s, 80 * s, 24 * s); T(jsNumberString(jsRound(alt / 10) * 10), rx, cy + 7 * s, 20); T("FT", rx, cy - 18 * s, 10); if ap.on != 0 { T(jsNumberString(jsRound(ap.altT * 3.281 / 10) * 10) + " ◂", rx, cy + 34 * s, 12) }
    T((vs > 0 ? "+" : "") + jsNumberString(jsRound(vs / 10) * 10) + " fpm", rx, cy + 52 * s, 13)
    let gh = Swift.max(0, terrain(P.position.x, P.position.z)), agl = (P.position.y - gh - (st.gd > 0.8 ? HG : HB)) * 3.281; if st.air && agl < 2500 { T("RA " + jsNumberString(jsRound(agl / 5) * 5), rx, cy + 68 * s, 14) }
    // 하단 상태
    let bot = cy + H * 0.3
    T("THR " + jsNumberString(jsRound(st.thr * 100)) + "%   FLAP " + jsNumberString(st.flap) + "   " + (st.gd > 0.95 ? "GEAR ▼" : st.gd < 0.05 ? "GEAR ▲" : "GEAR …") + (st.brake != 0 ? "   BRK" : "") + (ap.on != 0 ? "   AP" : ""), cx, bot, 13)
    let bg = brgTo(); T(RW[st.tgt].sn + " " + (bg.d >= 1000 ? toFixed(bg.d / 1000, 1) + "km" : jsNumberString(jsRound(bg.d)) + "m") + "  " + padStart(jsNumberString(jsMod(jsRound(bg.b), 360)), 3, "0") + "°", cx, bot + 18 * s, 12)
    // ILS 편차
    do {
        let q = ils()
        if st.air && q.d > 0 && q.d < 10000 {
            let lo = cl(q.x / 150, -1, 1), gv = cl((q.h - q.gs) / 60, -1, 1)
            hx.beginPath(); hx.moveTo(cx - 80 * s, bot - 26 * s); hx.lineTo(cx + 80 * s, bot - 26 * s); hx.moveTo(cx, bot - 32 * s); hx.lineTo(cx, bot - 20 * s); hx.stroke(); hx.beginPath(); hx.arc(cx - lo * 80 * s, bot - 26 * s, 6 * s, 0, 7); hx.stroke()
            hx.beginPath(); hx.moveTo(rx + 70 * s, cy - 60 * s); hx.lineTo(rx + 70 * s, cy + 60 * s); hx.stroke(); hx.beginPath(); hx.arc(rx + 70 * s, cy + gv * 60 * s, 6 * s, 0, 7); hx.stroke()
        }
    }
    if st.stall { T("STALL", cx, cy + H * 0.18, 26) }
}

/* ===================== 사출 조종사 / 낙하산 ===================== */
final class PilotRig {
    var fig: Group, seat: Group, head: Group
    var aL: (sh: Group, el: Group), aR: (sh: Group, el: Group), lL: (hp: Group, kn: Group), lR: (hp: Group, kn: Group)
    init(fig: Group, seat: Group, head: Group, aL: (sh: Group, el: Group), aR: (sh: Group, el: Group), lL: (hp: Group, kn: Group), lR: (hp: Group, kn: Group)) {
        self.fig = fig; self.seat = seat; self.head = head; self.aL = aL; self.aR = aR; self.lL = lL; self.lR = lR
    }
}
func makePilot() -> Object3D {
    let g = Group(), fig = Group(); fig.position.y = 0.95; g.add(fig)
    func sm(_ c: Int, _ r: Double? = nil, _ m: Double? = nil) -> MeshStandardMaterial { return MeshStandardMaterial(["color": c, "roughness": r ?? 0.75, "metalness": m ?? 0]) }
    let suit = sm(0xe3560f), suit2 = sm(0xc2470c, 0.8), gear = sm(0x2a3037, 0.8), skin = sm(0xd9a583, 0.6), helm = sm(0xf2f2ee, 0.22, 0.1), vis = sm(0x0e1822, 0.05, 0.7), boot = sm(0x1b1b1d, 0.7), web = sm(0x23272b, 0.9), metal = sm(0x8a8f95, 0.4, 0.6)
    vis.envMapIntensity = 2
    @discardableResult func add(_ p: Object3D, _ o: Object3D) -> Object3D { o.castShadow = true; p.add(o); return o }
    func cyl(_ a: Double, _ b: Double, _ h: Double, _ s: Int = 9) -> CylinderGeometry { return CylinderGeometry(a, b, h, s) }
    add(fig, mesh(BoxGeometry(0.36, 0.2, 0.22), suit2, 0, 0, 0))
    let torso = mesh(cyl(0.2, 0.16, 0.55, 12), suit, 0, 0.37, 0); torso.scale.z = 0.65; add(fig, torso)
    add(fig, mesh(BoxGeometry(0.48, 0.1, 0.2), suit, 0, 0.64, 0))
    add(fig, mesh(BoxGeometry(0.05, 0.5, 0.24), web, -0.1, 0.4, 0)); add(fig, mesh(BoxGeometry(0.05, 0.5, 0.24), web, 0.1, 0.4, 0)); add(fig, mesh(BoxGeometry(0.2, 0.07, 0.05), web, 0, 0.3, -0.13))
    add(fig, mesh(cyl(0.055, 0.065, 0.1, 8), skin, 0, 0.74, 0))
    let head = Group(); head.position.set(0, 0.88, 0); fig.add(head)
    add(head, mesh(SphereGeometry(0.105, 14, 12), skin, 0, 0, 0))
    add(head, mesh(SphereGeometry(0.14, 16, 12, 0, 6.2832, 0, 1.95), helm, 0, 0.02, 0))
    add(head, mesh(SphereGeometry(0.146, 14, 8, 4.712 - 0.75, 1.5, 0.95, 0.8), vis, 0, 0.02, 0))
    add(head, mesh(BoxGeometry(0.09, 0.07, 0.06), gear, 0, -0.04, -0.12))
    func arm(_ s: Double) -> (sh: Group, el: Group) {
        let sh = Group(); sh.position.set(s * 0.25, 0.62, 0); fig.add(sh); add(sh, mesh(cyl(0.052, 0.045, 0.3, 8), suit, 0, -0.15, 0))
        let el = Group(); el.position.y = -0.3; sh.add(el); add(el, mesh(cyl(0.045, 0.04, 0.27, 8), suit, 0, -0.135, 0)); add(el, mesh(SphereGeometry(0.05, 8, 6), gear, 0, -0.29, 0)); return (sh: sh, el: el)
    }
    func leg(_ s: Double) -> (hp: Group, kn: Group) {
        let hp = Group(); hp.position.set(s * 0.1, -0.05, 0); fig.add(hp); add(hp, mesh(cyl(0.085, 0.065, 0.44, 9), suit2, 0, -0.22, 0))
        let kn = Group(); kn.position.y = -0.44; hp.add(kn); add(kn, mesh(cyl(0.062, 0.05, 0.42, 9), suit2, 0, -0.21, 0)); add(kn, mesh(BoxGeometry(0.1, 0.09, 0.26), boot, 0, -0.45, -0.05)); return (hp: hp, kn: kn)
    }
    let aL = arm(-1), aR = arm(1), lL = leg(-1), lR = leg(1)
    let seat = Group()
    add(seat, mesh(BoxGeometry(0.5, 0.8, 0.08), gear, 0, 1.35, 0.2)); add(seat, mesh(BoxGeometry(0.46, 0.08, 0.46), gear, 0, 0.82, -0.02))
    add(seat, mesh(cyl(0.07, 0.09, 0.55, 10), metal, -0.14, 1.3, 0.3)); add(seat, mesh(cyl(0.07, 0.09, 0.55, 10), metal, 0.14, 1.3, 0.3)); add(seat, mesh(BoxGeometry(0.3, 0.16, 0.1), gear, 0, 1.82, 0.18))
    g.add(seat); g.userData = ["rig": PilotRig(fig: fig, seat: seat, head: head, aL: aL, aR: aR, lL: lL, lR: lR)]; pilotPose(g, 0); return g
}
func pilotPose(_ g: Object3D, _ hang: Double) {
    guard let u = g.userData["rig"] as? PilotRig else { return }
    if hang != 0 {
        u.lL.hp.rotation.set(0.12, 0, 0.04); u.lR.hp.rotation.set(0.12, 0, -0.04); u.lL.kn.rotation.x = -0.2; u.lR.kn.rotation.x = -0.2
        u.aL.sh.rotation.set(0, 0, 2.7); u.aR.sh.rotation.set(0, 0, -2.7); u.aL.el.rotation.z = -0.5; u.aR.el.rotation.z = 0.5
    } else {
        u.lL.hp.rotation.set(1.45, 0, 0); u.lR.hp.rotation.set(1.45, 0, 0); u.lL.kn.rotation.x = -1.5; u.lR.kn.rotation.x = -1.5
        u.aL.sh.rotation.set(0.9, 0, 0); u.aR.sh.rotation.set(0.9, 0, 0); u.aL.el.rotation.set(0.6, 0, 0); u.aR.el.rotation.set(0.6, 0, 0)
    }
    u.seat.visible = hang == 0
}
func makeChute() -> Object3D {
    let g = Group(), Rr = 5.2, geo = SphereGeometry(Rr, 24, 10, 0, 6.2832, 0, 1.32), pa = geo.attributes["position"]!
    var col: [Double] = []; let c1 = Color(0xff5a1f), c2 = Color(0xfff2e0)
    for i in 0..<pa.count {
        let a = atan2(pa.getZ(i), pa.getX(i)), c = Int(((a / 6.2832 + 0.5) * 12).rounded(.down)) % 2 != 0 ? c1 : c2
        col.append(c.r); col.append(c.g); col.append(c.b)
    }
    geo.setAttribute("color", Float32BufferAttribute(col, 3)); geo.scale(1, 0.66, 1)
    let can = Mesh(geo, MeshStandardMaterial(["vertexColors": true, "side": DoubleSide, "roughness": 0.85])); can.castShadow = true
    let rimY = Rr * cos(1.32) * 0.66, rimR = Rr * sin(1.32); can.position.y = -rimY; g.add(can)
    var pts: [Double] = []
    for i in 0..<12 { let a = Double(i) / 12 * 6.2832, x = cos(a) * rimR, z = sin(a) * rimR; pts.append(contentsOf: [x, 0, z, x > 0 ? 0.2 : -0.2, -6.05, 0]) }
    let lg = BufferGeometry(); lg.setAttribute("position", Float32BufferAttribute(pts, 3))
    g.add(LineSegments(lg, LineBasicMaterial(["color": 0xe6e6e6])))
    g.position.y = 7.6; return g
}

/* ===================== 줌 / 시점 회전 / PC·모바일 모드 ===================== */
final class ZMT { var c = 1.0, f = 1.0, e = 1.0 }
let ZM = ZMT()
final class LKT { var y = 0.0, p = 0.0, t = 0.0, on = 0.0 }
let LK = LKT()
let UPQ = QT(), HQ = QT(), HE = Euler()
func zoomBy(_ f: Double) {
    if fc != 0 { fcS = cl(fcS * f, 10, 4000); toast("프리캠 속도 " + jsNumberString(jsRound(fcS)) + " m/s"); return }
    if pil != nil && cm == 3 { ZM.e = cl(ZM.e / f, 0.3, 4) } else if st.dead || cm == 2 { orb.d = cl(orb.d / f, 8, 400) } else if cm == 1 { ZM.f = cl(ZM.f * f, 0.6, 3.5) } else { ZM.c = cl(ZM.c / f, 0.6, 3.5) }
}
var UIM = "p", UIS: String? = LS.get("sim_ui")
func uiAuto() -> String { return (Display.pointerCoarse || innerWidth <= 700) ? "m" : "p" }
func uiMode(_ m: String, _ save: Bool) {
    UIM = m; document.body.classList.toggle("mob", m == "m"); let b = DOM("tbv"); b.textContent = m == "m" ? "모바일" : "PC"; b.title = m == "m" ? "모바일 레이아웃 (누르면 PC)" : "PC 레이아웃 (누르면 모바일)"
    DPRinit(Swift.min(devicePixelRatio, GQ.pr, m == "m" ? 2 : 3), Swift.min(Double(GQ.sh), m == "m" ? 3072 : 4096))
    let sz = Swift.min(Double(GQ.sh), m == "m" ? 3072 : 4096)
    if let sh = sunL.shadow, sh.mapSize.x != sz { sh.mapSize.set(sz, sz); if let mp = sh.map { mp.dispose(); sh.map = nil } }
    hudSize(); if save { UIS = m; LS.set("sim_ui", m) }
}
func uiInit() {
    uiMode(UIS ?? uiAuto(), false); gfxInit(); vbInit(); DOM("tbv").onclick = { _ in uiMode(UIM == "m" ? "p" : "m", true) }; DOM("tbzi").onclick = { _ in zoomBy(1.25) }; DOM("tbzo").onclick = { _ in zoomBy(0.8) }
    addEventListener("resize") { _ in if UIS == nil { uiMode(uiAuto(), false) } }
}
