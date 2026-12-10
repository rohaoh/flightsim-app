// ext/99b-a320ck.js 변환: A320 조종석 실내 (에어버스 색·패널·푸시버튼·조명). ?noa320ck 로 끄기.
import Foundation

private let FONTK = "\"Arial Narrow\",\"Helvetica Neue\",Arial,sans-serif", WHK = "#f3f1ea"
private let Wk = 2048.0, Hk = 512.0
private func Xk(_ x: Double) -> Double { return (x + 1.2) / 2.4 * Wk }
private func Yk(_ y: Double) -> Double { return (0.3 - y) / 0.6 * Hk }
private func SXk(_ v: Double) -> Double { return v / 2.4 * Wk }
private func SYk(_ v: Double) -> Double { return v / 0.6 * Hk }
private func rrk(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) {
    g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath()
}
private struct GroupK { let t: String, x0: Double, x1: Double, y0: Double, y1: Double }
private let GROUPSK: [GroupK] = [
    GroupK(t: "AUTO BRK", x0: -1.165, x1: -0.905, y0: -0.305, y1: -0.24),
    GroupK(t: "ENG / SYS", x0: -1.165, x1: -0.89, y0: -0.232, y1: -0.104),
    GroupK(t: "AUTO FLT", x0: -0.755, x1: -0.425, y0: -0.232, y1: -0.104),
    GroupK(t: "EXT LT", x0: -0.886, x1: -0.49, y0: -0.305, y1: -0.245),
    GroupK(t: "ENG MASTER", x0: -0.215, x1: 0.215, y0: -0.29, y1: -0.096),
    GroupK(t: "BRK / SPLR", x0: 0.235, x1: 0.44, y0: -0.236, y1: -0.104),
    GroupK(t: "TRIM / WIPER", x0: 0.235, x1: 0.44, y0: -0.31, y1: -0.245),
    GroupK(t: "LDG GEAR", x0: 0.545, x1: 0.755, y0: -0.285, y1: -0.096),
    GroupK(t: "BRK & N/W", x0: 0.96, x1: 1.11, y0: -0.225, y1: -0.096),
    GroupK(t: "CLOCK", x0: -0.42, x1: -0.325, y0: -0.255, y1: -0.145),
    GroupK(t: "STBY", x0: -0.33, x1: -0.23, y0: -0.255, y1: -0.145)]

private func paintPan(_ g: Canvas2DContext, _ legend: Bool) {
    if !legend {
        var gr = g.createLinearGradient(0, 0, 0, Hk); gr.addColorStop(0, "#74828d"); gr.addColorStop(0.55, "#6a7883"); gr.addColorStop(1, "#5f6c76"); g.fillStyle = gr; g.fillRect(0, 0, Wk, Hk)
        // 미세 질감(분체 도장)
        for _ in 0..<16000 {
            let a: Double = random(), r1: Double = random(), r2: Double = random(), r3: Double = random(), r4: Double = random(), r5: Double = random(), r6: Double = random()
            g.fillStyle = a < 0.5 ? "rgba(255,255,255," + jsNumberString(0.012 + r1 * 0.03) + ")" : "rgba(0,0,0," + jsNumberString(0.015 + r1 * 0.04) + ")"
            g.fillRect(r2 * Wk, r3 * Hk, 1 + r4 * 1.6, 1 + r5 * 1.6); _ = r6
        }
        // 윗부분(글레어실드 앞면) 짙은 회색
        gr = g.createLinearGradient(0, 0, 0, Yk(0.155)); gr.addColorStop(0, "#2c3236"); gr.addColorStop(1, "#3a4146"); g.fillStyle = gr; g.fillRect(0, 0, Wk, Yk(0.155))
        g.fillStyle = "rgba(0,0,0,.45)"; g.fillRect(0, Yk(0.155), Wk, 3); g.fillStyle = "rgba(255,255,255,.12)"; g.fillRect(0, Yk(0.155) + 3, Wk, 2)
        // 표시기 줄: 살짝 들어간 판
        g.fillStyle = "rgba(0,0,0,.12)"; g.fillRect(0, Yk(0.15), Wk, Yk(-0.1) - Yk(0.15)); g.fillStyle = "rgba(0,0,0,.35)"; g.fillRect(0, Yk(-0.1), Wk, 2); g.fillStyle = "rgba(255,255,255,.14)"; g.fillRect(0, Yk(-0.1) + 2, Wk, 2)
        // 패널 이음선(조종사 / 중앙 / 부조종사 패널)
        for x in [-0.735, -0.445, 0.225, 0.765] { g.fillStyle = "rgba(0,0,0,.42)"; g.fillRect(Xk(x) - 1.5, Yk(-0.1), 3, Hk); g.fillStyle = "rgba(255,255,255,.12)"; g.fillRect(Xk(x) + 1.5, Yk(-0.1), 1.5, Hk) }
        // Dzus 나사
        func dz(_ x: Double, _ y: Double) {
            let r = g.createRadialGradient(x - 1.5, y - 1.5, 0.5, x, y, 6); r.addColorStop(0, "#b9c2c8"); r.addColorStop(1, "#48525a"); g.fillStyle = r; g.beginPath(); g.arc(x, y, 5.5, 0, 7); g.fill()
            g.strokeStyle = "rgba(0,0,0,.6)"; g.lineWidth = 1.4; g.beginPath(); g.moveTo(x - 4, y + 1.5); g.lineTo(x + 4, y - 1.5); g.stroke()
        }
        for x in [-1.19, -0.75, -0.72, -0.46, -0.43, 0.21, 0.24, 0.75, 0.78, 1.19] { for y in [-0.115, -0.29] { dz(Xk(x), Yk(y)) } }
        var xx = -1.15; while xx < 1.2 { dz(Xk(xx), Yk(0.165)); xx += 0.23 }
        // 버튼 자리 홈
        for (bx, by, _, k) in CKB {
            let wd = k == "gr" || k == "fl" || k == "sb", ro = k == "mt" || k == "vw" || k == "dim", w = SXk(wd ? 0.058 : 0.052), h = SYk(0.046), x = Xk(bx) - w / 2, y = Yk(by) - h / 2
            g.fillStyle = "#14181b"; if ro { g.beginPath(); g.arc(Xk(bx), Yk(by), SXk(0.027), 0, 7); g.fill() } else { rrk(g, x, y, w, h, 3); g.fill() }
            g.strokeStyle = "rgba(255,255,255,.16)"; g.lineWidth = 1.2
            if ro { g.beginPath(); g.arc(Xk(bx), Yk(by), SXk(0.027) + 1, 0, Double.pi) } else { g.beginPath(); g.moveTo(x, y + h + 1); g.lineTo(x + w, y + h + 1) }
            g.stroke()
        }
        // 자동 브레이크 버튼(LO/MED/MAX), BRK & N/W 표시등 자리
        func pb(_ cx: Double, _ cy: Double) { let w = SXk(0.056), h = SYk(0.042), x = Xk(cx) - w / 2, y = Yk(cy) - h / 2; g.fillStyle = "#121518"; rrk(g, x, y, w, h, 3); g.fill(); g.fillStyle = "#1d2226"; rrk(g, x + 3, y + 3, w - 6, h - 6, 2); g.fill() }
        for x in [-1.1, -1.03, -0.96] { pb(x, -0.27) }
        for a in [(1.0, -0.13), (1.07, -0.13), (1.0, -0.193), (1.07, -0.193)] { pb(a.0, a.1) }
        // 착륙장치 패널 바탕
        g.fillStyle = "rgba(0,0,0,.18)"; g.fillRect(Xk(0.555), Yk(-0.1), SXk(0.19), SYk(0.178))
        g.fillStyle = "#101315"; g.fillRect(Xk(0.65) - 9, Yk(-0.15), 18, Yk(-0.262) - Yk(-0.15))
        for x in [0.6, 0.65, 0.7] { g.fillStyle = "#111416"; g.beginPath(); g.arc(Xk(x), Yk(-0.12), 20, 0, 7); g.fill(); g.strokeStyle = "rgba(255,255,255,.2)"; g.lineWidth = 1.5; g.stroke() }
        // 엔진 마스터 패널 바탕
        g.fillStyle = "rgba(0,0,0,.16)"; g.fillRect(Xk(-0.205), Yk(-0.09), SXk(0.41), SYk(0.19))
        for x in [-0.13, 0.0, 0.13] { g.fillStyle = "#121518"; g.fillRect(Xk(x) - SXk(0.03), Yk(-0.19), SXk(0.06), SYk(0.075)) }
        // 시계·대기계기 테 자리
        for x in [-0.37, -0.28] { g.fillStyle = "#0c0e10"; g.beginPath(); g.arc(Xk(x), Yk(-0.2), SXk(0.045) + 9, 0, 7); g.fill() }
        do {
            let x = Xk(-0.37), y = Yk(-0.2), r = SXk(0.045); g.save(); g.beginPath(); g.arc(x, y, r, 0, 7); g.clip(); g.fillStyle = "#101214"; g.fillRect(x - r, y - r, 2 * r, 2 * r)
            g.strokeStyle = "#eceae2"
            for i in 0..<60 { let a = Double(i) * Double.pi / 30, l = i % 5 != 0 ? 4.0 : 9.0; g.lineWidth = i % 5 != 0 ? 1.2 : 2.4; g.beginPath(); g.moveTo(x + cos(a) * (r - 2 - l), y + sin(a) * (r - 2 - l)); g.lineTo(x + cos(a) * (r - 2), y + sin(a) * (r - 2)); g.stroke() }
            g.fillStyle = "#eceae2"; g.font = "600 13px " + FONTK; g.textAlign = "center"; g.textBaseline = "middle"
            for i in 1...12 { let a = Double(i) * Double.pi / 6 - Double.pi / 2; let n = (i * 5) % 60; g.fillText(String(n == 0 ? 60 : n), x + cos(a) * (r - 20), y + sin(a) * (r - 20)) }
            g.fillStyle = "#050607"; g.fillRect(x - 22, y + 8, 44, 16); g.fillStyle = "#3cff7a"; g.font = "600 12px " + FONTK; g.fillText("12:00", x, y + 16)
            g.strokeStyle = "#eceae2"; g.lineWidth = 3; g.beginPath(); g.moveTo(x, y); g.lineTo(x + r * 0.55, y - r * 0.5); g.stroke(); g.restore()
        }
        do {
            let x = Xk(-0.28), y = Yk(-0.2), r = SXk(0.045); g.save(); g.beginPath(); g.arc(x, y, r, 0, 7); g.clip(); g.fillStyle = "#2f7fd0"; g.fillRect(x - r, y - r, 2 * r, r); g.fillStyle = "#7a4a22"; g.fillRect(x - r, y, 2 * r, r)
            g.fillStyle = "#fff"; g.fillRect(x - r, y - 1, 2 * r, 2)
            for k in [-2, -1, 1, 2] { let w = k % 2 != 0 ? 14.0 : 24.0; g.fillRect(x - w / 2, y - Double(k) * 9 - 0.8, w, 1.6) }
            g.fillStyle = "#ffd400"; g.fillRect(x - r * 0.62, y - 2, r * 0.38, 4); g.fillRect(x + r * 0.24, y - 2, r * 0.38, 4); g.fillRect(x - 2, y - 2, 4, 4); g.restore()
            g.strokeStyle = "#c9cdd0"; g.lineWidth = 2; g.beginPath(); g.arc(x, y, r, 0, 7); g.stroke()
        }
    }
    // ---- 글씨(인쇄 흰 글씨 = 밤에는 일체형 조명) ----
    g.fillStyle = WHK; g.strokeStyle = legend ? "rgba(255,244,226,.9)" : "rgba(243,241,234,.75)"; g.textAlign = "center"; g.textBaseline = "middle"
    for G in GROUPSK {
        let x0 = Xk(G.x0), x1 = Xk(G.x1), y0 = Yk(G.y1), y1 = Yk(G.y0); g.font = "600 15px " + FONTK; let tw = g.measureText(G.t).width + 12, cx = (x0 + x1) / 2
        g.lineWidth = 1.6; g.beginPath(); g.moveTo(cx - tw / 2, y0); g.lineTo(x0 + 6, y0); g.arcTo(x0, y0, x0, y0 + 6, 6); g.lineTo(x0, y1 - 6); g.arcTo(x0, y1, x0 + 6, y1, 6); g.lineTo(x1 - 6, y1); g.arcTo(x1, y1, x1, y1 - 6, 6); g.lineTo(x1, y0 + 6); g.arcTo(x1, y0, x1 - 6, y0, 6); g.lineTo(cx + tw / 2, y0); g.stroke()
        g.fillText(G.t, cx, y0)
    }
    g.font = "600 13px " + FONTK
    for a in [("LO", -1.1), ("MED", -1.03), ("MAX", -0.96)] { g.fillText(a.0, Xk(a.1), Yk(-0.27) - SYk(0.012)) }
    for a in [("SKID", 1.0, -0.13), ("N/W", 1.07, -0.13), ("AUTO", 1.0, -0.193), ("BRK", 1.07, -0.193)] { g.fillText(a.0, Xk(a.1), Yk(a.2) - SYk(0.012)) }
    for a in [("ENG 1", -0.13), ("ENG 2", 0.0), ("FUEL SYS", 0.13)] { g.fillText(a.0, Xk(a.1), Yk(-0.115)) }
    g.font = "600 11px " + FONTK; for x in [-0.13, 0.0, 0.13] { g.fillText("ON", Xk(x), Yk(-0.2) - 4); g.fillText("OFF", Xk(x), Yk(-0.25) + 6) }
    g.fillText("UP", Xk(0.585), Yk(-0.17)); g.fillText("DN", Xk(0.585), Yk(-0.25))
    for a in [("LEFT", 0.6), ("NOSE", 0.65), ("RIGHT", 0.7)] { g.fillText(a.0, Xk(a.1), Yk(-0.152)) }
    g.font = "600 10px " + FONTK; g.fillText("LOUD SPKR", Xk(-0.82), Yk(-0.125)); g.fillText("PNL FLOOD", Xk(0.86), Yk(-0.125))
}

/* ---------- 푸시버튼 글씨 아틀라스 ---------- */
private let CWk = 128.0, CHk = 112.0
private var ATL: (t: CanvasTexture, cols: Int, rows: Int)? = nil
private func atlas() -> (t: CanvasTexture, cols: Int, rows: Int) {
    if let a = ATL { return a }
    let n = CKB.count, cols = 8, rows = Int((Double(n) / Double(cols)).rounded(.up)); let c = Canvas2D(cols * Int(CWk), rows * Int(CHk)); let g = c.getContext("2d")
    g.textAlign = "center"; g.textBaseline = "middle"
    for (i, b) in CKB.enumerated() {
        let l = b.2; let x = Double(i % cols) * CWk, y = Double(i / cols) * CHk; g.fillStyle = "rgba(255,250,240,.96)"; var f = 38; g.font = "600 \(f)px " + FONTK
        while g.measureText(l).width > CWk - 14 && f > 18 { f -= 2; g.font = "600 \(f)px " + FONTK }
        g.fillText(l, x + CWk / 2, y + 40); g.strokeStyle = "rgba(255,255,255,.22)"; g.lineWidth = 2; g.strokeRect(x + 18, y + 72, CWk - 36, 26)
    }
    let t = CanvasTexture(c); t.colorSpace = SRGBColorSpace; t.anisotropy = Int(MAXA); ATL = (t, cols, rows); return ATL!
}

/* ---------- 적용 ---------- */
final class A320CKT {
    var done: CockpitKit? = nil, lg: Mesh? = nil, bars: [(b: CkBtnRec, bm: MeshBasicMaterial)] = [], leg: [MeshBasicMaterial] = []
    var mats: [(m: MeshStandardMaterial, c: Color)] = [], ws: Material? = nil, og: Mesh? = nil, err = false
}
var A320CK = A320CKT()
private let COLk: [Int: Int] = [0x1d2226: 0x7a848b, 0x2a3138: 0x66747f, 0x20262b: 0x2e353a, 0x353a40: 0x59646d]
private let OGS = 1.05, OGA = 1.309
private var AIRBG = 0
private var kf = 0
private var HID: [Object3D] = [], HIDC: CockpitKit? = nil

private func mapOfK(_ m: Material) -> Texture? { if let b = m as? MeshBasicMaterial { return b.map }; if let s = m as? MeshStandardMaterial { return s.map }; return nil }
private func poseOG() {
    guard let o = A320CK.og else { return }; o.userData["ovFix"] = 1; let half = 0.475 * OGS / 2
    o.scale.setScalar(OGS); o.rotation.set(OGA, 0, 0); o.position.set(0, 0.81 + half * cos(OGA), -1.61 + half * sin(OGA))
}
private func apply() {
    guard let c = CK, c.PG != nil, c.pan != nil else { return }
    if A320CK.done === c { return }; A320CK.done = c; A320CK.bars = []; A320CK.leg = []; A320CK.mats = []; A320CK.ws = nil
    let KT = CKT!
    // 1) 패널 그림
    do { let g = KT.pan.g; g.save(); g.setTransform(2, 0, 0, 2, 0, 0); g.clearRect(0, 0, Wk, Hk); paintPan(g, false); g.restore(); KT.pan.t.needsUpdate = true }
    // 일체형 조명(글씨만): 가산 합성 판
    do {
        let cv = Canvas2D(Int(Wk) * 2, Int(Hk) * 2); let g = cv.getContext("2d"); g.setTransform(2, 0, 0, 2, 0, 0); g.shadowColor = "rgba(255,236,200,.9)"; g.shadowBlur = 6; paintPan(g, true)
        let t = CanvasTexture(cv); t.colorSpace = SRGBColorSpace; t.anisotropy = Int(MAXA)
        let m = Mesh(PlaneGeometry(2.4, 0.6), MeshBasicMaterial(["map": t, "color": 0xffe9c8, "transparent": true, "opacity": 0, "blending": AdditiveBlending, "depthWrite": false, "toneMapped": false])); m.position.z = 0.0062; m.renderOrder = 6; c.PG.add(m); A320CK.lg = m
    }
    // 기존 패널 번짐(주황 블룸)·99-a320 띠 숨김
    if c.BLM.count > 1 { c.BLM[1].visible = false }; if c.BLM.count > 0, let bm = c.BLM[0].material as? MeshBasicMaterial { bm.color.setHex(0xffe6c0) }
    c.PG.children.forEach { o in if let me = o as? Mesh, let w = me.geometry.parameters["width"], let h = me.geometry.parameters["height"], abs(w - 2.26) < 0.001 && abs(h - 0.26) < 0.001 { me.visible = false } }
    // 2) 재질 색(에어버스 팔레트)
    let CT = ckShellTex(); var seen = Set<ObjectIdentifier>()
    c.G.traverse { o in
        guard let me = o as? Mesh else { return }; let mm = me.material; if seen.contains(ObjectIdentifier(mm)) { return }; seen.insert(ObjectIdentifier(mm))
        guard let m = mm as? MeshStandardMaterial else { return }
        if m.map === CT.wall { m.color.setRGB(2.05, 2.08, 2.1); A320CK.mats.append((m, m.color.clone())); return }
        if m.map === CT.ceil { m.color.setRGB(1.95, 1.97, 2.0); A320CK.mats.append((m, m.color.clone())); return }
        if m.map === CT.carpet { m.color.setRGB(1.05, 1.12, 1.3); return }
        if m.map != nil { return }; let h = m.color.getHex(); if let n = COLk[h] { m.color.setHex(n); A320CK.mats.append((m, m.color.clone())) }
    }
    // 앞유리 와이퍼 자국 판: 밤에는 거의 안 보이게
    c.G.children.forEach { o in if let me = o as? Mesh, let w = me.geometry.parameters["width"], let h = me.geometry.parameters["height"], abs(w - 2.4) < 0.001 && abs(h - 0.8) < 0.001 && me.material.transparent { A320CK.ws = me.material } }
    // 3) 푸시버튼: 짙은 회색 몸체 + 흰 글씨 + ON 막대
    let A = atlas()
    for (i, b) in c.BT.enumerated() {
        b.mt.color.setHex(0x2a2f33); b.mt.roughness = 0.55; b.mt.metalness = 0.15
        let u0 = Double(i % A.cols) / Double(A.cols), v1 = 1 - Double(i / A.cols) / Double(A.rows), u1 = u0 + 1 / Double(A.cols), v0 = v1 - 1 / Double(A.rows)
        let gq = PlaneGeometry(0.04, 0.034); let uv = gq.attributes["uv"]!; for k in 0..<uv.count { uv.setXY(k, uv.getX(k) != 0 ? u1 : u0, uv.getY(k) != 0 ? v1 : v0) }
        let lm = MeshBasicMaterial(["map": A.t, "transparent": true, "depthWrite": false, "toneMapped": false, "color": 0xd8d6cf]); let lp = Mesh(gq, lm); lp.position.z = 0.0106; lp.renderOrder = 7; b.cap.add(lp); A320CK.leg.append(lm)
        let bm = MeshBasicMaterial(["color": 0x0c1a10, "toneMapped": false]); let bar = Mesh(PlaneGeometry(0.02, 0.0055), bm); bar.position.set(0, -0.0105, 0.0108); bar.renderOrder = 8; b.cap.add(bar); A320CK.bars.append((b, bm))
    }
    // 4) 조명: 주황 LED 줄 숨김, 번짐·광원은 따뜻한 흰색
    let strSet = Set(c.STR.map { ObjectIdentifier($0) }); c.G.traverse { o in if let me = o as? Mesh, strSet.contains(ObjectIdentifier(me.material)) { me.visible = false } }
    c.SPL.forEach { $0.color.setHex(0xffe2b8) }
    for (i, s) in c.SLT.enumerated() { s.l.color.setHex(0xffe6c4); let a = c.SLT.count; s.i = s.i.map { $0 * (i == a - 1 ? 0.45 : 1.15) } }
    // 추력 레버·플랩·스피드브레이크 손잡이: 짙은 회색(실기처럼), 금속 축은 그대로
    do {
        let hm = MeshStandardMaterial(["color": 0x23282c, "roughness": 0.5, "metalness": 0.25])
        var ls: [Object3D] = c.TL; if let fl = c.FL { ls.append(fl) }
        ls.forEach { l in l.traverse { o in if let me = o as? Mesh, let sm = me.material as? MeshStandardMaterial, sm.metalness < 0.5, sm.color.getHex() != 0x08090b { me.material = hm } } }
    }
    // 5) 착륙장치 표시등 위치(새 테두리 안), 전원 꺼짐 덮개·표시기 번짐을 새 표시기 자리로
    c.GL.forEach { $0.position.y = -0.12 }
    let NX: [String: Double] = ["-0.9": -0.95, "-0.5": -0.72, "0.5": 0.72, "0.9": 0.95]
    func key(_ x: Double) -> String { return jsNumberString(jsRound(x * 10) / 10) }
    do {
        let sps: [[Double]] = [[-0.95, 0.025, 0.19], [-0.72, 0.025, 0.19], [0, 0.025, 0.426, 0.19], [0.72, 0.025, 0.19], [0.95, 0.025, 0.19], [-0.535, 0.06, 0.11]]
        for (i, m) in c.PWO.prefix(6).enumerated() {
            if m.parent !== c.PG { continue }; let p = m.geometry.parameters, sp = sps[i]
            m.position.x = sp[0]; m.position.y = sp[1]; m.scale.set(sp[2] / (p["width"] ?? 1), (sp.count > 3 ? sp[3] : sp[2]) / (p["height"] ?? 1), 1)
        }
    }
    do {
        let gs = Set(c.GLW.map { ObjectIdentifier($0) })
        c.PG.children.forEach { o in if let me = o as? Mesh, gs.contains(ObjectIdentifier(me.material)), abs(me.position.y - 0.025) < 0.001, let n = NX[key(me.position.x)] { me.position.x = n } }
    }
    // 6) 오버헤드 패널: 앞유리 윗선 바로 위에서 시작해 머리 위로 15° 올라가는 실제 배치(천장 위로 숨던 문제 수정)
    c.G.children.forEach { o in
        if o is Group && o !== c.PG && abs(o.rotation.x - 1.133) < 0.01 && abs(o.position.y - 0.89) < 0.01 { o.visible = false }
        if let me = o as? Mesh, let w = me.geometry.parameters["width"], let h = me.geometry.parameters["height"], abs(w - 2.4) < 0.001 && abs(h - 0.22) < 0.001 && abs(me.position.z + 0.99) < 0.01 { me.visible = false }
    }
    A320CK.og = c.OG; poseOG()
    // 코어가 자리를 채우지 않은 인스턴스(단위 행렬 그대로 = 1m 상자)가 패널 한가운데 보이던 문제 → 개수 0
    do { let m4 = Matrix4(), I = Matrix4(); c.OG.children.forEach { o in if let im = o as? InstancedMesh, im.count > 0 { im.getMatrixAt(0, m4); if m4.equals(I) { im.count = 0 } } } }
    do {
        let wm = MeshStandardMaterial(["color": 0x7a848b, "roughness": 0.85]), fm = MeshStandardMaterial(["color": 0x8c959b, "roughness": 0.8])
        // 앞유리 위 벽(유리 위쪽 띠를 막음) + 오버헤드 앞 덮개
        let w = Mesh(BoxGeometry(2.5, 0.36, 0.03), wm); w.position.set(0, 0.96, -1.70); c.G.add(w)
        let fr = Mesh(BoxGeometry(2.1, 0.03, 0.2), fm); fr.position.set(0, 0.79, -1.66); fr.rotation.x = 0.2; c.G.add(fr)
        // 오버헤드 테두리(옆·뒤)
        let og = Group(); og.position.copy(c.OG.position); og.rotation.copy(c.OG.rotation); c.G.add(og)
        let sx = OGS * 1.9 / 2, sy = OGS * 0.475 / 2
        for a in [[0, sy + 0.015, 2 * sx + 0.06, 0.03], [0, -sy - 0.015, 2 * sx + 0.06, 0.03], [-sx - 0.015, 0, 0.03, 2 * sy], [sx + 0.015, 0, 0.03, 2 * sy]] { let b = Mesh(BoxGeometry(a[2], a[3], 0.05), fm); b.position.set(a[0], a[1], -0.012); og.add(b) }
        let back = Mesh(BoxGeometry(2 * sx + 0.06, 2 * sy + 0.06, 0.02), wm); back.position.z = -0.035; og.add(back)
    }
    // 7) 오버헤드 그림을 에어버스 블루그레이 바탕으로 다시 그림(스위치 위치 그대로)
    if let ovh = CKT?.ovh { let g = ovh.g; g.save(); AIRBG = 1; ovhBase(g, 1024, 256); AIRBG = 0; g.restore(); ovh.t.needsUpdate = true; ovhDyn(true) }
    print("[a320ck] 에어버스 조종석 적용")
}
private func keep() {
    guard let c = CK else { return }
    for o in HID { o.visible = false }
    kf += 1; if kf % 15 != 0 && HIDC === c { return }; HIDC = c
    let KT = CKT!; var old = Set<ObjectIdentifier>([ObjectIdentifier(KT.pfd.t), ObjectIdentifier(KT.nd.t), ObjectIdentifier(KT.eic.t), ObjectIdentifier(KT.nd2.t), ObjectIdentifier(KT.pfd2.t)]); if let l = KT.lcd { old.insert(ObjectIdentifier(l.t)) }
    HID = []
    c.PG.children.forEach { o in
        guard let me = o as? Mesh else { return }; let p = me.geometry.parameters
        if let mp = mapOfK(me.material), old.contains(ObjectIdentifier(mp)) { me.visible = false; HID.append(me); return }
        if let w = p["width"], let h = p["height"], abs(w - 2.26) < 0.001 && abs(h - 0.26) < 0.001 { me.visible = false; HID.append(me) }
    }
    if let og = c.OG, og.position.y > 1.0 || abs(og.rotation.x - OGA) > 0.01 { A320CK.og = og; poseOG() }
}
func ext99b_initA320ck() {
    if rxT("[?&]noa320ck", Query.search) { return }
    // 오버헤드 바탕(ovhBase 첫 fillRect)만 에어버스 색으로
    let ob = ovhBaseHook
    ovhBaseHook = { g, w, h in
        if AIRBG == 0 { ob(g, w, h); return }
        var n = 0
        g.fillRectIntercept = { x, y, ww, hh in
            if n == 0 { n += 1; let gr = g.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, "#74828d"); gr.addColorStop(1, "#66737d"); g.fillStyle = gr; g.fillRectRaw(x, y, ww, hh); return }
            n += 1; g.fillRectRaw(x, y, ww, hh)
        }
        defer { g.fillRectIntercept = nil }
        ob(g, w, h)
    }
    let u0 = ckUpdateHook
    ckUpdateHook = { dt, fr in
        u0(dt, fr)
        guard let CK = CK, CK.G.visible else { return }
        apply()
        let br = CKBR, pw = PWR.ok != 0 ? 1.0 : 0.0, td = tod
        // 패널 바탕: 낮엔 그대로, 밤엔 어둡게(색 틴트 없이)
        keep()
        do { let mk = [1, 0.72, 0.36][td]; for o in A320CK.mats { o.m.color.copy(o.c).multiplyScalar(mk) }; if let ws = A320CK.ws { ws.opacity = [1, 0.55, 0.2][td] } }
        let pk = [1, 0.5, 0.15][td]; if let pm = CK.pan.material as? MeshStandardMaterial { pm.color.setRGB(pk, pk, pk * 1.02) } else if let pm = CK.pan.material as? MeshBasicMaterial { pm.color.setRGB(pk, pk, pk * 1.02) }
        if let og = CK.OG, let om = og.material as? MeshBasicMaterial { om.color.setScalar([0.95, 0.5, 0.16][td] * Swift.min(1.2, br)) } else if let og = CK.OG, let om = og.material as? MeshStandardMaterial { om.color.setScalar([0.95, 0.5, 0.16][td] * Swift.min(1.2, br)) }
        if let lg = A320CK.lg { lg.material.opacity = [0, 0.5, 0.95][td] * pw * Swift.min(1.3, br) }
        let lk = [0.86, 0.8, 0.95][td] * (pw != 0 ? 1 : 0.35); for m in A320CK.leg { m.color.setRGB(lk, lk * 0.98, lk * 0.93) }
        for o in A320CK.bars { let on = o.b.g?() ?? false; o.b.mt.emissive.setHex(0); o.bm.color.setHex(on && pw != 0 ? 0x3cff7a : 0x0c1a10) }
    }
}
