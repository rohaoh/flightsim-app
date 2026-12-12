// ext/99-a320.js 변환 (2/3: E/WD · SD · ISIS)
import Foundation

private func s0(_ x: Double) -> String { return jsNumberString(x) }
// A320 N1/EGT 원호 게이지: 흰 눈금(안쪽 5·10 숫자), 빨간 한계 구간, 녹색 바늘, 회색 테두리 숫자창(소수점 작은 글자), 청록 추력 레버 원
func a3_gauge(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ r: Double, _ val: Double, _ max: Double, _ amb: Double?, _ red: Double?, _ lab: String, _ txt: String, _ cmd: Double?) {
    let a0 = Double.pi * 0.78, a1 = Double.pi * 2.02
    func ang(_ v: Double) -> Double { return a0 + (a1 - a0) * cl(v / max, 0, 1) }
    g.shadowColor = A3_WHT; g.shadowBlur = 2; g.strokeStyle = A3_WHT; g.lineWidth = 3.2; g.beginPath(); g.arc(x, y, r, a0, ang((red != nil && red! != 0) ? red! : max)); g.stroke()
    if let rd = red, rd != 0 { g.strokeStyle = A3_RED; g.shadowColor = A3_RED; g.lineWidth = 6; g.beginPath(); g.arc(x, y, r, ang(rd), a1); g.stroke() }
    g.shadowBlur = 0
    let nt = max > 500 ? 5.0 : max / 10; var k = 0.0
    while k <= nt {
        defer { k += 1 }
        let v = max > 500 ? k * max / 5 : k * 10; if v > max { break }
        let q = ang(v), big = max > 500 || jsMod(k, 5) == 0; let ll = big ? 10.0 : 6.0
        a3_L(g, x + cos(q) * r, y + sin(q) * r, x + cos(q) * (r - ll), y + sin(q) * (r - ll), A3_WHT, big ? 2.4 : 1.6)
        if max <= 200 && (k == 5 || k == 10) { a3_T(g, s0(k), x + cos(q) * (r - 20), y + sin(q) * (r - 20) + 6, A3_WHT, "bold 15px m") }
    }
    let q = ang(val); g.strokeStyle = A3_GRN; g.lineWidth = 4; g.shadowColor = A3_GRN; g.shadowBlur = 3; g.beginPath(); g.moveTo(x + cos(q) * r * 0.22, y + sin(q) * r * 0.22); g.lineTo(x + cos(q) * (r + 6), y + sin(q) * (r + 6)); g.stroke(); g.shadowBlur = 0
    if let cm = cmd { let c = ang(cm); g.strokeStyle = A3_CYN; g.lineWidth = 2.4; g.shadowColor = A3_CYN; g.shadowBlur = 2; g.beginPath(); g.arc(x + cos(c) * (r + 11), y + sin(c) * (r + 11), 5, 0, 7); g.stroke(); g.shadowBlur = 0 }
    // 숫자창
    let bw = max > 500 ? 58.0 : 76.0, bh = max > 500 ? 26.0 : 32.0; g.fillStyle = "#000"; g.fillRect(x + 2, y + 4, bw, bh); g.strokeStyle = "#8f969c"; g.lineWidth = 2; g.strokeRect(x + 2, y + 4, bw, bh)
    if let dot = txt.firstIndex(of: "."), txt.distance(from: txt.startIndex, to: dot) > 0 {
        a3_T(g, String(txt[txt.startIndex..<dot]), x + bw - 22, y + bh, A3_GRN, max > 500 ? "bold 21px m" : "bold 27px m", "right"); a3_T(g, String(txt[dot...]), x + bw - 4, y + bh, A3_GRN, "bold 19px m", "right")
    } else { a3_T(g, txt, x + bw - 5, y + bh - (max > 500 ? 3 : 1), A3_GRN, max > 500 ? "bold 21px m" : "bold 27px m", "right") }
}
func a3_ewd(_ g: Canvas2DContext, _ d: A3Data) {
    a3_bezel(g); let N = Double(A3_N)
    do {
        let lim = d.air ? (d.alt < 1500 && st.thr > 0.9 ? "TOGA" : "CL") : "TOGA", lv = lim == "TOGA" ? "95.0" : toFixed(89.4 - Swift.max(0, d.alt - 20000) / 1e4, 1)
        a3_T(g, lim, N - 74, 22, A3_CYN, "bold 17px m", "right"); a3_T(g, lv, N - 24, 22, A3_GRN, "bold 19px m", "right"); a3_T(g, "%", N - 8, 22, A3_CYN, "bold 14px m", "right")
    }
    let n1: [Double] = [0, 1].map { i in st.cut[i] != 0 ? Swift.max(0, st.n1[i] * 100 * 0.3) : st.n1[i] * 100 }
    for i in 0..<2 {
        let x = i != 0 ? 360.0 : 120.0; let n = n1[i], off = st.cut[i] != 0
        if off && n < 2 { a3_T(g, "XX", x + 30, 110, A3_AMB, "bold 26px monospace") } else { a3_gauge(g, x, 92, 62, n, 110, nil, 100, "N1", toFixed(n, 1), st.thr * 100) }
        let egt = off ? 20 : 380 + n * 4.6 + (st.fire[i] > 0 ? 400 : 0); a3_gauge(g, x, 232, 44, egt, 1100, nil, 1060, "EGT", s0(jsRound(egt)), nil)
    }
    a3_T(g, "N1", 240, 96, A3_WHT, "bold 18px monospace"); a3_T(g, "%", 240, 118, A3_CYN, "bold 15px monospace"); a3_T(g, "EGT", 240, 232, A3_WHT, "bold 18px monospace"); a3_T(g, "°C", 240, 252, A3_CYN, "bold 15px monospace")
    let n2: [Double] = [0, 1].map { i in st.cut[i] != 0 ? 0 : 58 + st.n1[i] * 41 }
    let ff: [Double] = [0, 1].map { i in st.cut[i] != 0 ? 0 : jsRound(FB * (0.05 + 1.1 * Swift.max(0, (st.n1[i] - 0.2) / 0.8)) * 3600) }
    a3_T(g, toFixed(n2[0], 1), 150, 306, A3_GRN, "bold 22px monospace"); a3_T(g, "N2", 240, 306, A3_WHT, "bold 18px monospace"); a3_T(g, toFixed(n2[1], 1), 390, 306, A3_GRN, "bold 22px monospace")
    a3_T(g, s0(ff[0]), 150, 338, A3_GRN, "bold 22px monospace"); a3_T(g, "FF", 240, 338, A3_WHT, "bold 18px monospace"); a3_T(g, "KG/H", 240, 356, A3_CYN, "bold 13px monospace"); a3_T(g, s0(ff[1]), 390, 338, A3_GRN, "bold 22px monospace")
    a3_L(g, 0, 372, N, 372, A3_WHT, 2)
    // FOB / 플랩
    a3_T(g, "FOB :", 12, 402, A3_WHT, "bold 18px monospace", "left"); a3_T(g, s0(jsRound(st.fuel / 10) * 10), 96, 402, A3_GRN, "bold 22px monospace", "left"); a3_T(g, "KG", 190, 402, A3_CYN, "bold 15px monospace", "left")
    do {
        let fp = st.fp, conf = ["0", "1", "2", "3", "FULL"][Swift.min(4, Swift.max(0, Int(jsRound(fp * 4 / 3))))]
        a3_T(g, "S", 318, 394, A3_WHT, "bold 16px monospace"); a3_T(g, "F", 468, 394, A3_WHT, "bold 16px monospace"); a3_T(g, "FLAP", 393, 394, A3_WHT, "bold 15px monospace")
        for k in 0..<4 { let kd = Double(k); g.fillStyle = "#8a9096"; g.fillRect(336 + kd * 14, 404 + kd * 4, 4, 4); g.fillRect(410 + kd * 14, 404 + kd * 4, 4, 4) }
        g.fillStyle = A3_GRN; let sx = cl(fp / 3, 0, 1)
        g.beginPath(); g.moveTo(388 - sx * 50, 402 + sx * 14); g.lineTo(380 - sx * 50, 410 + sx * 14); g.lineTo(396 - sx * 50, 410 + sx * 14); g.fill()
        g.beginPath(); g.moveTo(398 + sx * 60, 402 + sx * 14); g.lineTo(390 + sx * 60, 410 + sx * 14); g.lineTo(406 + sx * 60, 410 + sx * 14); g.fill()
        a3_T(g, fp > 0.05 ? conf : "", 393, 436, A3_GRN, "bold 18px monospace")
    }
    a3_L(g, 0, 446, N, 446, A3_WHT, 2)
    // 메모
    var memo: [String] = []; var warn: [(String, String)] = []
    if st.fire[0] > 0 || st.fire[1] > 0 { warn.append(("ENG " + (st.fire[0] > 0 ? "1" : "2") + " FIRE", A3_RED)) }
    if (st.cut[0] != 0 || st.cut[1] != 0) && st.air { warn.append(("ENG " + (st.cut[0] != 0 ? "1" : "2") + " SHUT DOWN", A3_AMB)) }
    if st.stall { warn.append(("STALL", A3_RED)) }; if let nz = PHYS?.nz, nz > 2.5 { warn.append(("OVERSTRESS", A3_RED)) }
    if st.fuel < 1500 { warn.append(("FUEL LO LVL", A3_AMB)) }
    if !st.air && st.hasTO == 0 { memo += ["T.O", "  AUTO BRK MAX", "  SIGNS ON", "  SPLRS ARM", "  FLAPS T.O", "  T.O CONFIG NORM"] }
    else if d.air && d.alt < 2000 && (st.gd > 0.5 || st.fp > 1) { memo += ["LDG", "  GEAR " + (st.gd > 0.9 ? "DN" : "DN....."), "  SIGNS ON", "  SPLRS ARM", "  FLAPS " + (st.fp > 2.5 ? "FULL" : ".....FULL")] }
    else { if st.pax != 0 { memo.append("SEAT BELTS") }; if ap.on != 0 { memo.append("") } }
    var y = 472.0
    for w in warn { a3_T(g, w.0, 12, y, w.1, "bold 18px monospace", "left"); y += 22 }
    for m in memo {
        if y > N - 6 { break }
        a3_T(g, m, !warn.isEmpty ? 260 : 12, !warn.isEmpty ? 472 + Double(memo.firstIndex(of: m)!) * 22 : y, (m == "T.O" || m == "LDG") ? A3_WHT : A3_CYN, "bold 17px monospace", "left"); if warn.isEmpty { y += 22 }
    }
}
/* ---------- SD ---------- */
func a3_sd(_ g: Canvas2DContext, _ d: A3Data) {
    a3_bezel(g); let N = Double(A3_N); let page = d.air ? "CRUISE" : "WHEEL"; a3_T(g, page, N / 2, 30, A3_WHT, "bold 22px monospace"); a3_L(g, N / 2 - 56, 36, N / 2 + 56, 36, A3_WHT, 2)
    if d.air {
        a3_T(g, "ENG", 40, 76, A3_WHT, "bold 18px monospace", "left"); a3_T(g, "F.USED", N / 2, 104, A3_WHT, "bold 16px monospace"); a3_T(g, "KG", N / 2, 124, A3_CYN, "bold 14px monospace")
        let f0 = (A320.fuel0 != nil && A320.fuel0! != 0) ? A320.fuel0! : st.fuel; let used = Swift.max(0, f0 - st.fuel)
        for s in [-1.0, 1.0] {
            let x = N / 2 + s * 140, bi = s > 0 ? 1 : 0
            a3_T(g, s0(jsRound(used / 20) * 10), x, 110, A3_GRN, "bold 22px monospace")
            a3_T(g, toFixed(st.cut[bi] != 0 ? 0 : 12.5 + st.n1[bi] * 3, 1), x, 170, A3_GRN, "bold 22px monospace")
            a3_T(g, toFixed(st.cut[bi] != 0 ? 0 : 0.6 + st.n1[bi] * 0.4, 1), x, 224, A3_GRN, "bold 20px monospace")
        }
        a3_T(g, "OIL", N / 2, 166, A3_WHT, "bold 16px monospace"); a3_T(g, "QT", N / 2, 184, A3_CYN, "bold 14px monospace"); a3_T(g, "VIB N1", N / 2, 222, A3_WHT, "bold 15px monospace")
        a3_L(g, 20, 250, N - 20, 250, A3_WHT, 2); a3_T(g, "AIR", 40, 280, A3_WHT, "bold 18px monospace", "left")
        let ca = Swift.min(8000, d.alt * 0.26), dp = Swift.max(0, (d.alt - ca) / 2000 * 0.95); a3_T(g, "LDG ELEV AUTO", 300, 280, A3_WHT, "bold 15px monospace"); a3_T(g, "0", 460, 280, A3_GRN, "bold 18px monospace")
        a3_T(g, "ΔP", 70, 320, A3_WHT, "bold 16px monospace"); a3_T(g, toFixed(dp, 1), 70, 346, A3_GRN, "bold 22px monospace"); a3_T(g, "CAB V/S", 220, 320, A3_WHT, "bold 16px monospace"); a3_T(g, s0(jsRound(cl(d.vs * 0.3, -750, 750) / 50) * 50), 220, 346, A3_GRN, "bold 22px monospace"); a3_T(g, "CAB ALT", 390, 320, A3_WHT, "bold 16px monospace"); a3_T(g, s0(jsRound(ca / 50) * 50), 390, 346, A3_GRN, "bold 22px monospace")
        a3_T(g, "CKPT 22   FWD 23   AFT 22 °C", N / 2, 392, A3_GRN, "bold 16px monospace")
    } else {
        a3_T(g, "BRAKES", N / 2, 70, A3_WHT, "bold 18px monospace"); let bt = jsRound((A320.bt.isNaN || A320.bt == 0) ? 0 : A320.bt)
        for x in [90.0, 170, 342, 422] { a3_T(g, s0(bt), x, 110, bt > 300 ? A3_AMB : A3_GRN, "bold 20px monospace"); g.strokeStyle = "#8a9096"; g.lineWidth = 2; g.strokeRect(x - 30, 124, 60, 44) }
        a3_T(g, "°C", N / 2, 110, A3_CYN, "bold 14px monospace"); a3_T(g, "REL", N / 2, 150, A3_WHT, "bold 14px monospace")
        for (x, y) in [(N / 2, 210.0), (130.0, 250.0), (N / 2 + 126, 250.0)] {
            g.fillStyle = st.gd > 0.9 ? A3_GRN : st.gd > 0.1 ? A3_AMB : "#333"
            for k in 0..<3 { let kd = Double(k); g.beginPath(); g.moveTo(x - 20 + kd * 14, y); g.lineTo(x - 12 + kd * 14, y + 16); g.lineTo(x - 28 + kd * 14, y + 16); g.fill() }
        }
        a3_T(g, "NORM", N / 2, 300, A3_GRN, "bold 18px monospace"); a3_T(g, "AUTO BRK", N / 2, 340, A3_WHT, "bold 16px monospace"); a3_T(g, st.brake != 0 ? "ON" : "MAX", N / 2, 364, A3_GRN, "bold 18px monospace")
    }
    a3_L(g, 0, 420, N, 420, A3_WHT, 2); a3_L(g, 170, 420, 170, N, A3_WHT, 2); a3_L(g, 342, 420, 342, N, A3_WHT, 2)
    let sat = jsRound(15 - d.alt * 0.00198), tat = jsRound(sat + d.tas * d.tas / 7592 / 1.94 / 1.94 * 0 + d.mach * d.mach * (273 + sat) * 0.2)
    a3_T(g, "TAT", 14, 450, A3_WHT, "bold 16px monospace", "left"); a3_T(g, (tat > 0 ? "+" : "") + s0(tat), 70, 450, A3_GRN, "bold 18px monospace", "left"); a3_T(g, "°C", 120, 450, A3_CYN, "bold 14px monospace", "left")
    a3_T(g, "SAT", 14, 480, A3_WHT, "bold 16px monospace", "left"); a3_T(g, (sat > 0 ? "+" : "") + s0(sat), 70, 480, A3_GRN, "bold 18px monospace", "left"); a3_T(g, "°C", 120, 480, A3_CYN, "bold 14px monospace", "left")
    let (uh, um) = a3_utcHM(dateNow()); a3_T(g, padStart(String(uh), 2, "0") + " H " + padStart(String(um), 2, "0"), N / 2, 470, A3_GRN, "bold 22px monospace")
    a3_T(g, "GW", 354, 450, A3_WHT, "bold 16px monospace", "left"); a3_T(g, s0(jsRound(d.m / 100) * 100), 400, 450, A3_GRN, "bold 18px monospace", "left"); a3_T(g, "CG", 354, 480, A3_WHT, "bold 16px monospace", "left"); a3_T(g, "27.5", 400, 480, A3_GRN, "bold 18px monospace", "left"); a3_T(g, "%", 460, 480, A3_CYN, "bold 14px monospace", "left")
}
/* ---------- ISIS ---------- */
// 통합 대기계기: 자세(피치 눈금·롤 눈금), 왼쪽 속도 테이프, 오른쪽 고도 테이프, 노란 기준, 아래 기압·위 마하
func a3_isis(_ g: Canvas2DContext, _ d: A3Data) {
    a3_bezel(g); let N = Double(A3_N); let cx = 256.0, cy = 262.0, ppd = 6.4
    g.save(); g.beginPath(); g.rect(0, 40, N, N - 80); g.clip(); g.translate(cx, cy); g.rotate(-d.bk * A3_D2R); let off = d.pi * ppd
    var gr = g.createLinearGradient(0, -400 + off, 0, off); gr.addColorStop(0, "#0d4c9e"); gr.addColorStop(1, "#2f86e0"); g.fillStyle = gr; g.fillRect(-500, -900 + off, 1000, 900)
    gr = g.createLinearGradient(0, off, 0, off + 300); gr.addColorStop(0, "#8a5427"); gr.addColorStop(1, "#5a3414"); g.fillStyle = gr; g.fillRect(-500, off, 1000, 900); a3_L(g, -500, off, 500, off, A3_WHT, 2.6)
    g.save(); g.beginPath(); g.rect(-90, -150, 180, 280); g.clip()
    var k = -30.0
    while k <= 30 {
        defer { k += 2.5 }
        if k == 0 { continue }; let y = off - k * ppd, w = jsMod(k, 10) == 0 ? 90.0 : jsMod(k, 5) == 0 ? 50.0 : 22.0; a3_L(g, -w / 2, y, w / 2, y, A3_WHT, 2.2)
        if jsMod(k, 10) == 0 { a3_T(g, s0(abs(k)), -w / 2 - 16, y + 7, A3_WHT, "bold 18px m"); a3_T(g, s0(abs(k)), w / 2 + 16, y + 7, A3_WHT, "bold 18px m") }
    }
    g.restore(); g.restore()
    // 롤 눈금
    g.save(); g.translate(cx, cy)
    for a in [-45.0, -30, -20, -10, 0, 10, 20, 30, 45] { let q = (a - 90) * A3_D2R, l = (jsMod(a, 30) == 0 || a == 0) ? 16.0 : 9.0; a3_L(g, cos(q) * 150, sin(q) * 150, cos(q) * (150 + l), sin(q) * (150 + l), A3_WHT, 2.4) }
    g.strokeStyle = A3_WHT; g.lineWidth = 2.2; g.beginPath(); g.arc(0, 0, 150, (-135) * A3_D2R, (-45) * A3_D2R); g.stroke(); g.rotate(-d.bk * A3_D2R); a3_tri(g, [0, -148, -10, -130, 10, -130], A3_YEL); g.restore()
    // 기체 기호
    g.fillStyle = "#000"; g.fillRect(cx - 82, cy - 5, 52, 12); g.fillRect(cx + 30, cy - 5, 52, 12); g.fillStyle = A3_YEL; g.fillRect(cx - 80, cy - 3, 48, 8); g.fillRect(cx + 32, cy - 3, 48, 8); g.fillRect(cx - 5, cy - 5, 10, 10)
    // 속도 테이프
    let tw = 86.0, sy0 = 70.0, sh = N - 160; g.fillStyle = "rgba(40,46,52,.92)"; g.fillRect(0, sy0, tw, sh); g.save(); g.beginPath(); g.rect(0, sy0, tw, sh); g.clip()
    var v = floor((d.kt - 60) / 10) * 10
    while v <= d.kt + 60 {
        defer { v += 10 }
        if v < 30 { continue }; let y = cy - (v - d.kt) * 3.2; a3_L(g, tw - 14, y, tw, y, A3_WHT, 2); if jsMod(v, 20) == 0 { a3_T(g, s0(v), tw - 20, y + 7, A3_WHT, "bold 20px m", "right") }
    }
    g.restore()
    // 고도 테이프
    let ax = N - tw; g.fillStyle = "rgba(40,46,52,.92)"; g.fillRect(ax, sy0, tw, sh); g.save(); g.beginPath(); g.rect(ax, sy0, tw, sh); g.clip()
    var h = floor((d.alt - 600) / 100) * 100
    while h <= d.alt + 600 {
        defer { h += 100 }
        let y = cy - (h - d.alt) * 0.33; a3_L(g, ax, y, ax + (jsMod(h, 500) != 0 ? 8 : 14), y, A3_WHT, 2); if jsMod(h, 500) == 0 { a3_T(g, s0(h), N - 6, y + 7, A3_WHT, "bold 18px m", "right") }
    }
    g.restore()
    // 현재값 창
    g.fillStyle = "#000"; g.fillRect(2, cy - 20, tw - 4, 40); a3_box(g, 2, cy - 20, tw - 4, 40, A3_YEL, 2.4); a3_T(g, s0(jsRound(d.kt)), tw / 2, cy + 11, A3_WHT, "bold 28px m")
    g.fillStyle = "#000"; g.fillRect(ax + 2, cy - 20, tw - 4, 40); a3_box(g, ax + 2, cy - 20, tw - 4, 40, A3_YEL, 2.4); a3_T(g, s0(jsRound(Swift.max(0, d.alt) / 10) * 10), N - 6, cy + 10, A3_WHT, "bold 24px m", "right")
    // 상하 정보
    g.fillStyle = "#000"; g.fillRect(0, 0, N, 40); g.fillRect(0, N - 40, N, 40)
    a3_T(g, d.mach > 0.3 ? "M ." + padStart(s0(jsRound(d.mach * 100)), 2, "0") : "", 60, 30, A3_WHT, "bold 20px m"); a3_T(g, padStart(s0(jsRound(d.hd)), 3, "0"), cx, 30, A3_WHT, "bold 22px m"); a3_box(g, cx - 30, 8, 60, 28, A3_WHT, 1.6)
    a3_T(g, "STD", cx, N - 12, A3_CYN, "bold 24px m"); a3_T(g, s0(jsRound(Swift.max(0, d.alt) * 0.3048)) + " M", N - 8, N - 12, A3_CYN, "bold 18px m", "right")
}
