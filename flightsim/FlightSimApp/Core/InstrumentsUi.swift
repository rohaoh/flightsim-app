// 07-instruments-ui.js : 계기판/HUD (PFD 그리기, hud()) + UI 구성
import Foundation

/* ===================== 계기판/HUD ===================== */
var px: Canvas2DContext! = nil
func TX(_ s: String, _ x: Double, _ y: Double, _ sz: Double, _ c: String, _ al: String? = nil) {
    px.font = jsNumberString(sz) + "px system-ui"; px.fillStyle = c; px.textAlign = al ?? "left"; px.fillText(s, x, y)
}
var pfdOn = 1.0
/// ResizeObserver 의 fit (화면이 크기를 바꿀 때마다 호출)
func pfdFit() {
    let cv = DOM("pfd")
    let cw = cv.clientWidth; if cw == 0 { return }
    let w = Swift.max(660, Swift.min(1320, jsRound(cw * (devicePixelRatio == 0 ? 1 : devicePixelRatio) * 1.5)))
    if Double(cv.canvas().width) != w {
        cv.canvas().width = Int(w); cv.canvas().height = Int(jsRound(w * 210 / 440))
        px.setTransform(w / 440, 0, 0, w / 440, 0, 0)
    }
}
func core07_initPfd() {
    px = DOM("pfd").getContext("2d"); px.setTransform(3, 0, 0, 3, 0, 0)
    pfdFit()
}
/* ===== 새 PFD (440x210 논리 좌표) ===== */
func gaugeArc(_ cx: Double, _ cy: Double, _ r: Double, _ val: Double, _ label: String, _ col: String, _ lb: String) {
    px.lineWidth = 4; px.strokeStyle = "#26323c"; px.beginPath(); px.arc(cx, cy, r, Double.pi * 0.8, Double.pi * 2.2); px.stroke(); px.strokeStyle = col; px.beginPath(); px.arc(cx, cy, r, Double.pi * 0.8, Double.pi * (0.8 + 1.4 * cl(val, 0, 1.05))); px.stroke()
    let an = Double.pi * (0.8 + 1.4 * cl(val, 0, 1.05)); px.lineWidth = 1.5; px.strokeStyle = "#fff"; px.beginPath(); px.moveTo(cx + cos(an) * (r - 9), cy + sin(an) * (r - 9)); px.lineTo(cx + cos(an) * (r + 2), cy + sin(an) * (r + 2)); px.stroke()
    TX(toFixed(val * 100, 0), cx, cy + 4, 12, "#e8f6ff", "center"); TX(label, cx, cy + r + 11, 9, lb, "center")
}
/* ===== PFD 롤링 드럼 + 오각형 포인터 ===== */
var dspK: Double? = nil, dspA: Double? = nil
func drumCol(_ cx: Double, _ c0: Double, _ r: Double, _ lh: Double, _ fmt: (Int) -> String?) {
    let b = Int(r.rounded(.down))
    var k = b - 1
    while k <= b + 2 {
        let y = c0 + 6 + (Double(k) - r) * lh
        if y < c0 - 16 || y > c0 + 22 { k += 1; continue }
        if let s = fmt(k) { px.fillText(s, cx, y) }
        k += 1
    }
}
let dgt: (Int) -> String? = { k in k <= 0 ? nil : String(k % 10) }
func pfdBoxes(_ kt0: Double, _ alt0: Double, _ C0: Double) {
    let kt = Swift.max(0, kt0), alt = Swift.max(0, alt0)
    if dspK == nil || abs(dspK! - kt) > 150 { dspK = kt } else { dspK! += (kt - dspK!) * 0.35 }
    if dspA == nil || abs(dspA! - alt) > 3000 { dspA = alt } else { dspA! += (alt - dspA!) * 0.3 }
    let K = dspK!, A = dspA!, H = 12.0
    func car(_ v: Double, _ u: Double) -> Double { return Swift.max(0, jsMod(v / u, 10) - 9) }
    func pent(_ tip: Double, _ x1: Double, _ x2: Double) {
        px.beginPath(); px.moveTo(x1, C0 - H); px.lineTo(x2, C0 - H); px.lineTo(tip, C0); px.lineTo(x2, C0 + H); px.lineTo(x1, C0 + H); px.closePath()
    }
    func shade(_ x: Double, _ w: Double) {
        let g = px.createLinearGradient(0, C0 - H, 0, C0 + H); g.addColorStop(0, "rgba(0,0,0,.85)"); g.addColorStop(0.3, "rgba(0,0,0,0)"); g.addColorStop(0.7, "rgba(0,0,0,0)"); g.addColorStop(1, "rgba(0,0,0,.85)"); px.fillStyle = g; px.fillRect(x, C0 - H, w, H * 2)
    }
    px.save(); pent(52, 0, 42); px.fillStyle = "#000"; px.fill(); px.save(); px.clip()
    px.font = "bold 16px system-ui"; px.textAlign = "center"; px.fillStyle = st.stall ? "#ff4538" : "#3ddc84"
    drumCol(35, C0, K, 17) { k in String(((k % 10) + 10) % 10) }
    drumCol(25, C0, (K / 10).rounded(.down) + car(K, 1), 17, dgt)
    drumCol(15, C0, (K / 100).rounded(.down) + car(K, 10), 17, dgt)
    shade(0, 42); px.restore(); px.strokeStyle = "#ffd400"; px.lineWidth = 1.5; pent(52, 0, 42); px.stroke(); px.restore()
    px.save(); pent(388, 440, 398); px.fillStyle = "#000"; px.fill(); px.save(); px.clip()
    px.textAlign = "center"; px.fillStyle = "#3ddc84"; px.font = "bold 14px system-ui"
    let cr = Swift.max(0, jsMod(A, 100) / 20 - 4)
    drumCol(403, C0, (A / 10000).rounded(.down) + Swift.max(0, jsMod(A / 1000, 10) - 9), 17, dgt)
    drumCol(411.5, C0, (A / 1000).rounded(.down) + Swift.max(0, jsMod(A / 100, 10) - 9), 17, dgt)
    drumCol(420, C0, (A / 100).rounded(.down) + cr, 17, dgt)
    px.font = "bold 13px system-ui"
    drumCol(432.5, C0, A / 20, 17) { k in padStart(String(((k * 20) % 100 + 100) % 100), 2, "0") }
    shade(388, 52); px.restore(); px.strokeStyle = "#ffd400"; px.lineWidth = 1.5; pent(388, 440, 398); px.stroke(); px.restore()
}
var drawPFD: (AttState, Double, Double, Double, Double, Double) -> Void = { a, kt, alt, vs, agl, spd in drawPFDBase(a, kt, alt, vs, agl, spd) }   // ext 가 감싼다
func drawPFDBase(_ a: AttState, _ kt: Double, _ alt: Double, _ vs: Double, _ agl: Double, _ spd: Double) {
    let lb = "#7fa8bf", tx = "#e8f6ff", mg = "#ff6bd6", C0 = 87.0, CX = 220.0, K = 183.3, gh = Swift.max(0, terrain(P.position.x, P.position.z))
    px.fillStyle = "#05090d"; px.fillRect(0, 0, 440, 210)
    // ADI
    px.save(); px.beginPath(); px.rect(54, 16, 332, 142); px.clip(); px.translate(CX, C0); px.rotate(-a.bk); px.translate(0, a.pi * K)
    var g = px.createLinearGradient(0, -400, 0, 0); g.addColorStop(0, "#143f80"); g.addColorStop(1, "#78b9ea"); px.fillStyle = g; px.fillRect(-500, -600, 1000, 600)
    g = px.createLinearGradient(0, 0, 0, 400); g.addColorStop(0, "#8c6d3e"); g.addColorStop(1, "#3b2a14"); px.fillStyle = g; px.fillRect(-500, 0, 1000, 600)
    px.strokeStyle = "#fff"; px.lineWidth = 1.6; px.beginPath(); px.moveTo(-500, 0); px.lineTo(500, 0); px.stroke(); px.lineWidth = 1.2; px.fillStyle = "#fff"
    for k in -12...12 {
        if k == 0 { continue }
        let y = Double(-k) * 5 * 3.2, w: Double = k % 2 != 0 ? 14 : 30
        px.beginPath(); px.moveTo(-w, y); px.lineTo(w, y); px.stroke()
        if k % 2 == 0 { TX(String(abs(k * 5)), -w - 14, y + 3, 9, "#fff"); TX(String(abs(k * 5)), w + 3, y + 3, 9, "#fff") }
    }
    do {
        let gam = asin(cl(st.v.y / Swift.max(spd, 1), -1, 1)), trk = atan2(st.v.x, -st.v.z), da = cl(jsMod(trk - a.hd / 57.2958 + 9.4248, 6.2832) - 3.1416, -0.5, 0.5)
        if spd > 8 {
            let fx = da * K, fy = -gam * K
            px.strokeStyle = "#3ddc84"; px.lineWidth = 1.6; px.beginPath(); px.arc(fx, fy, 4, 0, 7); px.moveTo(fx - 12, fy); px.lineTo(fx - 4, fy); px.moveTo(fx + 4, fy); px.lineTo(fx + 12, fy); px.moveTo(fx, fy - 4); px.lineTo(fx, fy - 9); px.stroke()
        }
    }
    px.restore()
    px.save(); px.translate(CX, C0 + 8); px.strokeStyle = "#e8f6ff"; px.fillStyle = "#e8f6ff"; px.lineWidth = 1.2
    for d in [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60] as [Double] {
        let an = (d - 90) * Double.pi / 180, r0 = 70.0, r1: Double = jsMod(d, 30) == 0 ? 62 : 65
        px.beginPath(); px.moveTo(cos(an) * r0, sin(an) * r0); px.lineTo(cos(an) * r1, sin(an) * r1); px.stroke()
    }
    px.rotate(-a.bk); px.beginPath(); px.moveTo(0, -70); px.lineTo(-5, -61); px.lineTo(5, -61); px.closePath(); px.fill(); px.restore()
    px.strokeStyle = "#ffd400"; px.lineWidth = 3; px.beginPath(); px.moveTo(CX - 44, C0); px.lineTo(CX - 16, C0); px.lineTo(CX - 16, C0 + 7); px.moveTo(CX + 44, C0); px.lineTo(CX + 16, C0); px.lineTo(CX + 16, C0 + 7); px.stroke(); px.fillStyle = "#ffd400"; px.fillRect(CX - 2, C0 - 2, 4, 4)
    // 속도/고도 테이프
    func tape(_ x0: Double, _ w: Double, _ val: Double, _ step: Double, _ ppu: Double, _ right: Bool, _ fmt: (Double) -> String, _ extra: ((Double) -> Double, Double, Double) -> Void) {
        px.save(); px.fillStyle = "rgba(10,18,26,.88)"; px.fillRect(x0, 16, w, 142); px.beginPath(); px.rect(x0, 16, w, 142); px.clip(); px.strokeStyle = "#d6e8f2"; px.fillStyle = "#d6e8f2"; px.lineWidth = 1; px.font = "9px system-ui"
        let c = C0
        let yv: (Double) -> Double = { v in c - (v - val) / step * ppu }
        extra(yv, x0, w)
        let b = (val / step).rounded(.down) * step
        for k in -5...6 {
            let v = b + Double(k) * step, y = yv(v)
            if y < 16 || y > 158 { continue }
            let mj = jsMod(jsRound(v / step), 2) == 0
            px.beginPath(); px.moveTo(right ? x0 : x0 + w, y); px.lineTo(right ? x0 + (mj ? 9 : 5) : x0 + w - (mj ? 9 : 5), y); px.stroke()
            if mj && v >= 0 { px.textAlign = right ? "left" : "right"; px.fillText(fmt(v), right ? x0 + 12 : x0 + w - 12, y + 3) }
        }
        px.restore()
    }
    tape(0, 52, kt, 10, 16, false, { v in jsNumberString(jsRound(v)) }) { yv, x0, w in
        px.fillStyle = "#e0301f"; let y = yv(330); px.fillRect(x0 + w - 4, 16, 4, Swift.max(0, y - 16)); px.fillStyle = "#ffb020"
        if st.flap != 0 { let lim = [0, 230, 200, 180][Int(st.flap)], y2 = yv(Double(lim)); px.fillRect(x0 + w - 4, 16, 4, Swift.max(0, y2 - 16)) }
        if st.air { px.fillStyle = "#e0301f"; let vs0 = yv(95 - st.flap * 8); px.fillRect(x0 + w - 4, vs0, 4, 160) }
    }
    tape(388, 52, alt, 100, 22, true, { v in jsNumberString(jsRound(v)) }) { yv, x0, w in
        let yg = yv(gh * 3.281); if yg < 158 { px.fillStyle = "rgba(122,90,44,.85)"; px.fillRect(x0, yg, w, 160) }
    }
    if ap.on != 0 {
        px.fillStyle = mg; let ty = cl(C0 - (ap.spdT * 1.944 - kt) / 10 * 16, 18, 156); px.beginPath(); px.moveTo(52, ty); px.lineTo(46, ty - 4); px.lineTo(46, ty + 4); px.fill()
        let ay = cl(C0 - (ap.altT * 3.281 - alt) / 100 * 22, 18, 156); px.beginPath(); px.moveTo(388, ay); px.lineTo(394, ay - 4); px.lineTo(394, ay + 4); px.fill()
    }
    // 현재값 박스
    pfdBoxes(kt, alt, C0)
    let mach = spd / (340.3 - 0.0045 * Swift.min(Swift.max(P.position.y, 0), 11000)); if mach > 0.4 { TX("M " + String(toFixed(mach, 2).dropFirst()), 26, 170, 10, lb, "center") }
    // VSI
    do {
        let vx = 366.0, vy = cl(vs / 1000 * 34, -62, 62)
        px.fillStyle = "rgba(10,18,26,.85)"; px.fillRect(vx, 16, 20, 142); px.strokeStyle = "#8fb3c8"; px.lineWidth = 1
        for k in -2...2 {
            px.beginPath(); px.moveTo(vx, C0 - Double(k) * 34); px.lineTo(vx + 6, C0 - Double(k) * 34); px.stroke()
            if k != 0 { TX(String(abs(k)), vx + 14, C0 - Double(k) * 34 + 3, 8, lb, "center") }
        }
        px.strokeStyle = vs < -1800 ? "#ff4538" : "#3ddc84"; px.lineWidth = 2; px.beginPath(); px.moveTo(vx + 20, C0); px.lineTo(vx + 6, C0 - vy); px.stroke()
        if abs(vs) > 150 { TX((vs > 0 ? "+" : "") + jsNumberString(jsRound(vs / 50) * 50), vx + 10, vy > 0 ? C0 - vy - 4 : C0 - vy + 12, 9, tx, "center") }
    }
    // 전파고도
    if agl * 3.281 < 2500 && st.air { TX(jsNumberString(jsRound(agl * 3.281 / 5) * 5), CX, 150, 13, agl * 3.281 < 200 ? "#ffb020" : "#3ddc84", "center") }
    // FMA
    px.fillStyle = "#0a121a"; px.fillRect(0, 0, 440, 15); px.strokeStyle = "#26323c"; px.beginPath(); px.moveTo(0, 15); px.lineTo(440, 15); px.stroke()
    TX(st.air ? (ap.on != 0 ? "SPEED" : "MAN THR") : "GROUND", 50, 11, 10, "#3ddc84"); TX(ap.appr != 0 ? "G/S" : ap.on != 0 ? "ALT / VS" : "", 140, 11, 10, "#3ddc84"); TX(ap.appr != 0 ? "LOC" : ap.on != 0 ? "HDG" : "", 230, 11, 10, "#3ddc84"); TX(ap.on != 0 ? "AP 1" : "", 320, 11, 10, "#fff"); TX(st.assist != 0 ? "STAB" : "", 380, 11, 10, "#fff")
    // 헤딩 테이프
    px.fillStyle = "rgba(10,18,26,.9)"; px.fillRect(54, 160, 332, 20); px.save(); px.beginPath(); px.rect(54, 160, 332, 20); px.clip(); px.fillStyle = "#d6e8f2"; px.strokeStyle = "#d6e8f2"; px.font = "9px system-ui"; px.textAlign = "center"
    for k in -24...24 {
        let d = jsRound(a.hd / 5) * 5 + Double(k) * 5, x = CX + (d - a.hd) * 3.4
        px.fillRect(x, 160, 1, jsMod(d, 10) != 0 ? 4 : 8)
        if jsMod(d, 10) == 0 {
            let n = jsMod(jsMod(d, 360) + 360, 360)
            px.fillText(jsMod(n, 90) == 0 ? String(Array("NESW")[Int(n / 90)]) : jsNumberString(n / 10), x, 177)
        }
    }
    if ap.on != 0 { let hx = CX + (jsMod(ap.hdgT - a.hd + 540, 360) - 180) * 3.4; px.fillStyle = mg; px.fillRect(cl(hx, 56, 384) - 2, 160, 4, 6) }
    px.restore()
    px.fillStyle = "#ffd400"; px.beginPath(); px.moveTo(CX, 181); px.lineTo(CX - 4, 187); px.lineTo(CX + 4, 187); px.fill(); TX(padStart(jsNumberString(jsMod(jsRound(a.hd), 360)), 3, "0") + "°", CX, 200, 13, tx, "center")
    // 엔진/상태
    for i in 0..<2 {
        let c = st.fire[i] > 0 ? "#ff4538" : (st.cut[i] != 0 || ew(i) == 0 ? "#667788" : "#3ddc84")
        gaugeArc(20 + Double(i) * 34, 190, 13, st.n1[i], "N1 " + (engO.count > 2 ? (i != 0 ? "R" : "L") : String(i + 1)), c, lb)
    }
    TX(st.fsys ? "연료 " + toFixed(st.fuel / 1000, 1) + "t" : "연료 ∞", 398, 176, 10, lb, "center")
    let L: [(String, String)] = [("기어 " + (st.gd > 0.95 ? "▼" : st.gd < 0.05 ? "▲" : "…"), st.gt != 0 ? "#3ddc84" : tx), ("플랩 " + jsNumberString(st.flap), tx), ("BRK " + (st.brake != 0 ? "ON" : "OFF"), st.brake != 0 ? "#ffb020" : lb)]
    for (k, l) in L.enumerated() { TX(l.0, 414, 187 + Double(k) * 10, 10, l.1, "center") }
}
func pfdNeed() -> Bool {
    if let ck = CK, ck.G.visible { return true }
    let b = document.body.classList
    return !(DOM("cockpit").classList.contains("folded") || b.contains("cmk") || b.contains("hudmode") || b.contains("inmenu"))
}
var MWACK = ""
var hud: () -> Void = { hudBase() }   // ext 가 감싼다
func hudBase() {
    do { let tt = performanceNow() * 0.001; for q in TRN { q(tt) } }
    do { let kk = Swift.max(0.45, Swift.min(1, (NI) * 1.6)); for m in APSG { (m as! MeshStandardMaterial).emissiveIntensity = 0.05 + 1.0 * kk } }
    do { let tt = performanceNow() * 0.001; for q in APSOCK { q.g.rotation.y = (WX?.sockYaw(q) ?? -Double.pi / 2) + sin(tt * 0.7 + q.ph) * 0.28 + sin(tt * 2.1 + q.ph) * 0.06 } }
    spotUpd()
    do {
        let k = 0.1 + 0.9 * Swift.max(0.5, Swift.min(1, NI * 1.6))
        for m in APLM {
            let isCol = (m.userData["col"] as? Bool) ?? (((m.userData["col"] as? Double) ?? 0) != 0)
            if isCol { (m as! MeshBasicMaterial).color.setRGB(0.14 + 0.86 * k, 0.19 + 0.67 * k, 0.25 + 0.3 * k) } else { m.opacity = ((m.userData["k"] as? Double) ?? 0) * k }
        }
    }
    document.body.classList.toggle("cmk", cm == 1 && !st.dead); document.body.classList.toggle("vbx", VB != 0 && !(cm == 1 && !st.dead))
    let a = att(), spd = st.v.length(), kt = st.ias * 1.944, alt = P.position.y * 3.281, vs = st.v.y * 196.85
    let gh = Swift.max(0, terrain(P.position.x, P.position.z)), H = st.gd > 0.8 ? HG : HB, agl = Swift.max(0, P.position.y - gh - H)
    let vmo = VMO?.kt ?? 340
    if pfdNeed() { drawPFD(a, kt, alt, vs, agl, spd) }
    do {
        let bs = DOM("bSpd"); bs.textContent = jsNumberString(jsRound(kt)); bs.style["color"] = st.stall || kt > vmo ? "#ff4538" : "#3ddc84"
        DOM("bAlt").textContent = jsNumberString(jsRound(alt / 10) * 10)
        let bv = DOM("bVs"); bv.textContent = (vs > 0 ? "+" : "") + jsNumberString(jsRound(vs / 50) * 50); bv.style["color"] = vs < -1800 ? "#ff4538" : "#3ddc84"
        DOM("bHdg").textContent = padStart(jsNumberString(jsMod(jsRound(a.hd), 360)), 3, "0")
        let bf = DOM("bFu"); bf.textContent = st.fsys ? toFixed(st.fuel / 1000, 1) : "∞"; bf.style["color"] = st.fsys && st.fuel < 1800 ? "#ffb020" : "#3ddc84"
    }
    var W: [String] = []
    for i in 0..<2 {
        if st.fire[i] > 0 { W.append("엔진" + String(i + 1) + " 화재") }
        else if st.edead[i] != 0 && ew(i) != 0 { W.append("엔진" + String(i + 1) + " 파손") }
        else if st.cut[i] != 0 && ew(i) != 0 && st.air { W.append("엔진" + String(i + 1) + " 정지") }
    }
    if st.tail == 0 { W.append("꼬리 파괴") }; if st.wing[0] == 0 { W.append("좌익 파괴") }; if st.wing[1] == 0 { W.append("우익 파괴") }; if st.stall { W.append("실속") }; if kt > vmo { W.append("과속") }
    if st.flap != 0 && kt > Double([0, 230, 200, 180][Int(st.flap)]) { W.append("플랩 과속") }
    if st.fsys && st.fuel < 1800 && st.fuel > 0 { W.append("연료 부족") }
    var crit = 0
    if st.air && !st.dead {
        let p = P.position, v = st.v, sink = -v.y, landing = st.gt != 0 && sink < 7
        var hit = st.hitC ?? 99
        // 전방 지형 예측(지형 8번 조회)은 4프레임에 한 번만 계산 — 경보는 약 1초 단위로 유지돼 체감 차이 없음
        st.hitF = st.hitF + 1
        if (Int(st.hitF) & 3) == 1 || st.hitC == nil {
            hit = 99
            var t = 2.0
            while t <= 16 {
                let x = p.x + v.x * t, z = p.z + v.z * t
                if landing && rwAt(x, z, 150) != nil { t += 2; continue }
                if p.y + v.y * t - H < Swift.max(0, terrain(x, z)) + 10 { hit = t; break }
                t += 2
            }
            st.hitC = hit
        }
        let now = performanceNow()
        if sink > 8 && agl / sink < 10 || hit <= 6 && agl > 15 { st.puT = now + 1000 } else if hit <= 16 && agl > 20 { st.trT = now + 1000 }
        if now < st.puT { W.insert("PULL UP", at: 0); crit = 2 } else if now < st.trT { W.insert("TERRAIN 전방 지형", at: 0); crit = 1 }
        if agl < 150 && st.gt == 0 && spd < 110 && v.y < -1 { W.append("기어 내려"); crit = Swift.max(crit, 1) }
    }
    if st.stall { crit = 2 }
    let alT = W.prefix(3).joined(separator: " · "); if alT.isEmpty { MWACK = "" }; let ackd = !MWACK.isEmpty && alT == MWACK
    if !st.dead && !ackd && (crit != 0 || st.fire[0] > 0 || st.fire[1] > 0) { snd.alarm(crit == 2 ? "stall" : "warning") }
    DOM("al").textContent = alT; DOM("al").classList.toggle("ack", ackd)
    if !st.dead {
        let ft = agl * 3.281
        if st.air && st.v.y < -0.5 { for aa in [1000, 500, 100, 50, 40, 30, 20, 10] as [Double] { if ft <= aa && ft > aa * 0.85 { say(jsNumberString(aa), 15000, 1) } } }
        if st.stall { say("Stall, stall", 2500, 2) } else if W.first == "PULL UP" { say("Pull up", 2500, 2) } else if let w0 = W.first, w0.hasPrefix("TERRAIN"), ap.appr == 0 { say("Terrain", 4000, 2) }
        else if st.air && agl < 1000 * 0.3048 && agl > 15 && -st.v.y > 5 + agl * 0.02 && ap.appr == 0 { say("Sink rate", 5000, 1) } else if st.air && abs(a.bk) > 0.66 && agl < 300 { say("Bank angle", 5000, 1) } else if kt > vmo { say("Overspeed", 5000, 1) }
        if W.contains("기어 내려") { say("Too low, gear") }; if !st.air && st.thr > 0.5 && kt > 143 && kt < 155 { say("Rotate", 20000) }
        let q = ils()
        if st.air && q.d > 0 && q.d < 10000 {
            func dm(_ x: Double, _ y: Double) { px.fillStyle = "#ff6bd6"; px.fillRect(x - 4, y - 4, 8, 8) }
            dm(220 - cl(q.x / 150, -1, 1) * 70, 152); dm(64, 87 + cl((q.h - q.gs) / 60, -1, 1) * 60)
            if ap.appr != 0 { TX("APPR", 220, 30, 12, "#3ddc84", "center") }
        }
    }
    snd.eng(st.thr, ((st.cut[0] != 0 || ew(0) == 0 ? 0 : 0.5) + (st.cut[1] != 0 || ew(1) == 0 ? 0 : 0.5)), kt, st.dead)
}
