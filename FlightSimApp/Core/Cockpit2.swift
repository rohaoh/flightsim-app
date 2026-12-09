// 08-cockpit.js (2/5): 조종석 캔버스 텍스처, EICAS, ND
import Foundation

func ckTextures() -> CkTexKit {
    func mk(_ w: Int, _ h: Int, _ mip: Bool = false) -> CkTex {
        let c = Canvas2D(w, h); let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA)
        if !mip { t.generateMipmaps = false; t.minFilter = LinearFilter }
        return CkTex(c, t)
    }
    let K = CkTexKit()
    K.pfd = mk(1320, 630); K.eic = mk(1024, 680); K.nd = mk(1024, 680); K.mcp = mk(3072, 384); K.pan = mk(4096, 1024, true); K.ovh = mk(4096, 1024, true); K.shn = mk(128, 128); K.pfd2 = mk(1024, 488); K.nd2 = mk(1024, 680); K.lcd = mk(256, 170); K.mim = mk(1024, 256)
    for k in [K.eic!, K.nd!, K.nd2!, K.mcp!, K.pan!, K.ovh!] { k.g.scale(2, 2) }; K.ovh.g.scale(2, 2)
    do {
        let g = K.pan.g, w = 2048.0, h = 512.0
        func X(_ x: Double) -> Double { return (x + 1.2) / 2.4 * w }
        func Y(_ y: Double) -> Double { return (0.3 - y) / 0.6 * h }
        let gr = g.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, "#2d343a"); gr.addColorStop(1, "#1b2025"); g.fillStyle = gr; g.fillRect(0, 0, w, h)
        for _ in 0..<7000 { g.fillStyle = random() < 0.5 ? "rgba(255,255,255," + jsNumberString(rnd(0.01, 0.045)) + ")" : "rgba(0,0,0," + jsNumberString(rnd(0.02, 0.08)) + ")"; g.fillRect(rnd(0, w), rnd(0, h), rnd(1, 3), rnd(1, 3)) }
        for _ in 0..<500 { g.fillStyle = "rgba(255,255,255," + jsNumberString(rnd(0.008, 0.03)) + ")"; g.fillRect(0, rnd(0, h), w, 1) }
        g.strokeStyle = "rgba(0,0,0,.55)"; g.lineWidth = 3; for x in [-0.72, 0.74] { g.beginPath(); g.moveTo(X(x), 0); g.lineTo(X(x), h); g.stroke() }
        func rc(_ cx: Double, _ cy: Double, _ ww: Double, _ hh: Double, _ dim: Bool = false) {
            let x = X(cx - ww / 2) - 12, y = Y(cy + hh / 2) - 12, w2 = ww / 2.4 * w + 24, h2 = hh / 0.6 * h + 24
            g.save(); g.shadowColor = "rgba(0,0,0,.85)"; g.shadowBlur = 26; g.fillStyle = "#000"; g.fillRect(x, y, w2, h2); g.restore()
            g.fillStyle = dim ? "#0a1017" : "#07090b"; g.fillRect(x, y, w2, h2); g.strokeStyle = "#59636b"; g.lineWidth = 4; g.strokeRect(x, y, w2, h2)
            do {
                let bg = g.createLinearGradient(0, y, 0, y + h2); bg.addColorStop(0, "rgba(255,255,255,.2)"); bg.addColorStop(0.12, "rgba(0,0,0,0)"); bg.addColorStop(0.88, "rgba(0,0,0,0)"); bg.addColorStop(1, "rgba(255,255,255,.1)")
                g.fillStyle = bg; g.fillRect(x, y, w2, h2); g.strokeStyle = "rgba(0,0,0,.85)"; g.lineWidth = 6; g.strokeRect(x + 6, y + 6, w2 - 12, h2 - 12)
            }
            g.fillStyle = "#8a949b"
            for (sx, sy) in [(x + 8, y + 8), (x + w2 - 8, y + 8), (x + 8, y + h2 - 8), (x + w2 - 8, y + h2 - 8)] { g.beginPath(); g.arc(sx, sy, 3, 0, 7); g.fill() }
        }
        rc(-0.9, 0.025, 0.42, 0.2); rc(-0.5, 0.025, 0.3, 0.2); rc(0, 0.075, 0.3, 0.098); rc(0, -0.027, 0.3, 0.098); rc(-0.26, 0.025, 0.1, 0.2); rc(0.5, 0.025, 0.3, 0.2); rc(0.9, 0.025, 0.42, 0.2)
        do {
            // (원본: sc 함수를 정의만 하고 호출하지 않는다)
            let sc: (Double, Int) -> Void = { cx, kind in
                let x = X(cx - 0.1) + 2, y = Y(0.125) + 2, ww = 0.2 / 2.4 * w - 4, hh = 0.2 / 0.6 * h - 4; g.save(); g.beginPath(); g.rect(x, y, ww, hh); g.clip()
                if kind == 0 {
                    let hz = y + hh * 0.5; var a = g.createLinearGradient(0, y, 0, hz); a.addColorStop(0, "#1d5fa8"); a.addColorStop(1, "#4a8fd0"); g.fillStyle = a; g.fillRect(x, y, ww, hh / 2)
                    a = g.createLinearGradient(0, hz, 0, y + hh); a.addColorStop(0, "#7a4a24"); a.addColorStop(1, "#3a2210"); g.fillStyle = a; g.fillRect(x, hz, ww, hh / 2)
                    g.strokeStyle = "#fff"; g.lineWidth = 2; g.beginPath(); g.moveTo(x, hz); g.lineTo(x + ww, hz); g.stroke(); g.fillStyle = "rgba(0,0,0,.55)"; g.fillRect(x, y, ww * 0.14, hh); g.fillRect(x + ww * 0.86, y, ww * 0.14, hh)
                    g.fillStyle = "#ffe600"; g.fillRect(x + ww * 0.3, hz - 1.5, ww * 0.16, 3); g.fillRect(x + ww * 0.54, hz - 1.5, ww * 0.16, 3)
                } else {
                    g.fillStyle = "#04070a"; g.fillRect(x, y, ww, hh); g.strokeStyle = "#8fb3c6"; g.lineWidth = 1.5; g.beginPath(); g.arc(x + ww / 2, y + hh * 0.85, hh * 0.7, Double.pi * 1.1, Double.pi * 1.9); g.stroke(); g.strokeStyle = "#3ddc84"; g.lineWidth = 2; g.beginPath(); g.moveTo(x + ww / 2, y + hh * 0.85); g.lineTo(x + ww / 2, y + hh * 0.2); g.stroke()
                    g.fillStyle = "#fff"; g.beginPath(); g.moveTo(x + ww / 2, y + hh * 0.78); g.lineTo(x + ww / 2 + 5, y + hh * 0.9); g.lineTo(x + ww / 2 - 5, y + hh * 0.9); g.closePath(); g.fill()
                }
                g.restore(); g.fillStyle = "rgba(255,255,255,.07)"; g.fillRect(x, y, ww, hh * 0.2)
            }
            _ = sc
        }
        do {
            let an: (Double, Double, String, String) -> Void = { cx, cy, t, c in
                let x = X(cx) - 24, y = Y(cy) - 11; g.fillStyle = "#050607"; g.fillRect(x - 2, y - 2, 52, 26); g.save(); g.shadowColor = c; g.shadowBlur = 8; g.fillStyle = c; g.fillRect(x, y, 48, 22); g.restore(); g.fillStyle = "#04120a"; g.font = "bold 12px sans-serif"; g.textAlign = "center"; g.fillText(t, x + 24, y + 15)
            }
            for (i, a) in [("LO", "#3ddc84"), ("MED", "#3dc0ff"), ("MAX", "#ffb020")].enumerated() { an(-1.1 + Double(i) * 0.07, -0.262, a.0, a.1) }
            an(1.0, -0.1, "SKID", "#3ddc84"); an(1.07, -0.1, "N/W", "#3dc0ff"); an(1.0, -0.18, "AUTO", "#3ddc84"); an(1.07, -0.18, "BRK", "#ffb020")
        }
        do {
            let gg: (Double, Double, Int) -> Void = { cx, cy, kind in
                let x = X(cx), y = Y(cy), r = 0.045 / 2.4 * w; g.save(); g.fillStyle = "#050607"; g.beginPath(); g.arc(x, y, r + 7, 0, 7); g.fill(); g.strokeStyle = "#8a949b"; g.lineWidth = 4; g.stroke(); g.beginPath(); g.arc(x, y, r, 0, 7); g.clip()
                if kind == 0 {
                    g.fillStyle = "#e8ecee"; g.fillRect(x - r, y - r, 2 * r, 2 * r); g.strokeStyle = "#111"; g.lineWidth = 2
                    for i in 0..<12 { let a = Double(i) * Double.pi / 6; g.beginPath(); g.moveTo(x + cos(a) * (r - 9), y + sin(a) * (r - 9)); g.lineTo(x + cos(a) * (r - 2), y + sin(a) * (r - 2)); g.stroke() }
                    g.lineWidth = 3; g.beginPath(); g.moveTo(x, y); g.lineTo(x + r * 0.35, y - r * 0.35); g.stroke(); g.lineWidth = 2; g.beginPath(); g.moveTo(x, y); g.lineTo(x - r * 0.1, y - r * 0.7); g.stroke(); g.strokeStyle = "#e8541a"; g.beginPath(); g.moveTo(x, y); g.lineTo(x + r * 0.6, y + r * 0.3); g.stroke()
                } else {
                    g.fillStyle = "#2b6cb0"; g.fillRect(x - r, y - r, 2 * r, r); g.fillStyle = "#6b4423"; g.fillRect(x - r, y, 2 * r, r); g.fillStyle = "#fff"; g.fillRect(x - r, y - 1, 2 * r, 2); g.fillStyle = "#ffd400"; g.fillRect(x - r * 0.6, y - 1.5, r * 0.4, 3); g.fillRect(x + r * 0.2, y - 1.5, r * 0.4, 3)
                }
                g.restore(); g.fillStyle = "rgba(255,255,255,.12)"; g.beginPath(); g.ellipse(x - r * 0.3, y - r * 0.4, r * 0.5, r * 0.25, -0.5, 0, 7); g.fill()
            }
            gg(-0.37, -0.2, 0); gg(-0.28, -0.2, 1)
        }
        // (labs 배열은 정의만 되고 쓰이지 않는다)
        g.textAlign = "center"
        for (bx_, by_, bl_, _) in CKB {
            let x = X(bx_ - 0.026), y = Y(by_ + 0.023), ww = 0.052 / 2.4 * w, hh = 0.046 / 0.6 * h
            g.fillStyle = "#0b0e10"; g.fillRect(x, y, ww, hh); g.strokeStyle = "#59636b"; g.lineWidth = 2; g.strokeRect(x, y, ww, hh); g.fillStyle = "rgba(255,186,96,.96)"; g.font = "bold 13px sans-serif"; g.fillText(bl_, x + ww / 2, y - 5)
        }
        let gx = X(0.55), gy = Y(-0.06), gw = 0.2 / 2.4 * w, gh = 0.215 / 0.6 * h
        g.fillStyle = "#14181b"; g.fillRect(gx, gy, gw, gh); g.strokeStyle = "#8a949b"; g.lineWidth = 3; g.strokeRect(gx, gy, gw, gh)
        g.fillStyle = "#cfd6da"; g.font = "bold 20px sans-serif"; g.fillText("LDG GEAR", X(0.65), gy + 24); g.strokeStyle = "#59636b"; g.lineWidth = 2
        for x in [0.6, 0.65, 0.7] { g.beginPath(); g.arc(X(x), Y(-0.1), 20, 0, 7); g.stroke() }
        g.fillStyle = "#050607"; g.fillRect(X(0.65) - 8, Y(-0.15), 16, Y(-0.255) - Y(-0.15)); g.fillStyle = "#8a949b"; g.font = "14px sans-serif"; g.fillText("UP", X(0.58), Y(-0.17)); g.fillText("DN", X(0.58), Y(-0.25))
        do {
            let bx0 = X(-0.21), by0 = Y(-0.085), bw = 0.42 / 2.4 * w, bh = 0.2 / 0.6 * h
            g.fillStyle = "#0a1017"; g.fillRect(bx0, by0, bw, bh); g.strokeStyle = "#59636b"; g.lineWidth = 3; g.strokeRect(bx0, by0, bw, bh); g.fillStyle = "#cfd6da"; g.font = "bold 19px sans-serif"; g.textAlign = "center"
            for a in [("ENG 1", -0.13), ("ENG 2", 0.0), ("FUEL SYS", 0.13)] { g.fillText(a.0, X(a.1), Y(-0.115)) }
        }
    }
    do { ovhBase(K.ovh.g, 1024, 256) }
    K.ovhB = Canvas2D(2048, 512); K.ovhB.getContext("2d").drawImage(K.ovh.c, 0, 0)
    do {
        let g = K.shn.g, gr = g.createLinearGradient(0, 0, 128, 128); gr.addColorStop(0, "rgba(255,255,255,0)"); gr.addColorStop(0.38, "rgba(255,255,255,0)"); gr.addColorStop(0.5, "rgba(255,255,255,.9)"); gr.addColorStop(0.62, "rgba(255,255,255,0)"); gr.addColorStop(1, "rgba(255,255,255,0)"); g.fillStyle = gr; g.fillRect(0, 0, 128, 128)
    }
    do {
        let g = K.lcd.g, w = 256.0, h = 170.0
        var x = 0.0; while x < w { g.fillStyle = "rgba(0,0,0,.10)"; g.fillRect(x + 2, 0, 1, h); x += 3 }
        var y = 0.0; while y < h { g.fillStyle = "rgba(0,0,0,.08)"; g.fillRect(0, y + 2, w, 1); y += 3 }
        let r = g.createRadialGradient(w / 2, h / 2, h * 0.45, w / 2, h / 2, w * 0.62); r.addColorStop(0, "rgba(0,0,0,0)"); r.addColorStop(1, "rgba(0,0,0,.42)"); g.fillStyle = r; g.fillRect(0, 0, w, h)
        let d = g.createLinearGradient(0, 0, w * 0.5, h * 0.6); d.addColorStop(0, "rgba(255,255,255,.13)"); d.addColorStop(0.5, "rgba(255,255,255,0)"); g.fillStyle = d; g.fillRect(0, 0, w, h); K.lcd.t.needsUpdate = true
    }
    do {
        let bl: (Canvas2D, Int, Int) -> Canvas2D = { src, sw, sh in
            var cur = src
            while cur.width > sw * 2 { let c = Canvas2D(cur.width >> 1, Swift.max(sh, cur.height >> 1)); c.getContext("2d").drawImage(cur, 0, 0, Double(c.width), Double(c.height)); cur = c }
            let c = Canvas2D(sw, sh); let g = c.getContext("2d"); g.drawImage(cur, 0, 0, Double(sw), Double(sh)); g.globalCompositeOperation = "multiply"; g.drawImage(c, 0, 0); g.drawImage(c, 0, 0); return c
        }
        K.ovhG = bl(K.ovh.c, 256, 64); K.panG = bl(K.pan.c, 256, 64)
    }
    return K
}
func drawEicas(_ g: Canvas2DContext, _ w: Double, _ h: Double) {
    g.fillStyle = "#04070a"; g.fillRect(0, 0, w, h); g.textAlign = "center"; let hh = h / 2
    for i in 0..<2 {
        let cx = 70 + Double(i) * 130, cy = 92.0, r = 44.0, n = cl(st.n1[i], 0, 1), bad = st.cut[i] != 0 || ew(i) == 0, col = st.fire[i] > 0 ? "#ff4538" : bad ? "#ffb020" : "#3ddc84", a1 = 2.356 + 4.712 * n
        g.lineWidth = 8; g.strokeStyle = "#27313a"; g.beginPath(); g.arc(cx, cy, r, 2.356, 7.068); g.stroke(); g.strokeStyle = col; g.beginPath(); g.arc(cx, cy, r, 2.356, a1); g.stroke()
        g.lineWidth = 3; g.strokeStyle = "#fff"; g.beginPath(); g.moveTo(cx, cy); g.lineTo(cx + cos(a1) * (r - 8), cy + sin(a1) * (r - 8)); g.stroke()
        g.fillStyle = col; g.font = "bold 22px monospace"; g.fillText(toFixed(n * 100, 1), cx, cy + 40); g.fillStyle = "#9fb3c1"; g.font = "13px monospace"; g.fillText("N1 ENG " + (engO.count > 2 ? (i != 0 ? "R" : "L") : String(i + 1)), cx, cy - r - 8)
    }
    g.textAlign = "left"; g.font = "bold 16px monospace"
    func row(_ x: Double, _ y: Double, _ a: String, _ b: String, _ c: String? = nil) { g.fillStyle = "#9fb3c1"; g.fillText(a, x, y); g.fillStyle = c ?? "#3ddc84"; g.fillText(b, x + 80, y) }
    let n0 = cl(st.n1[0], 0, 1), n1 = cl(st.n1[1], 0, 1)
    g.fillStyle = "#38e8ff"; g.fillText("E/WD", 290, 20)
    row(290, 44, "EGT 1", jsNumberString(jsRound(300 + n0 * 520)) + "°"); row(290, 66, "EGT 2", jsNumberString(jsRound(300 + n1 * 520)) + "°")
    row(290, 88, "FF 1", jsNumberString(jsRound(n0 * 2400)) + " KG/H"); row(290, 110, "FF 2", jsNumberString(jsRound(n1 * 2400)) + " KG/H")
    row(290, 132, "THR", jsNumberString(jsRound(st.thr * 100)) + " %"); row(290, 154, "OIL P", jsNumberString(jsRound(40 + n0 * 30)) + " PSI")
    g.strokeStyle = "#59636b"; g.lineWidth = 2; g.beginPath(); g.moveTo(8, hh); g.lineTo(w - 8, hh); g.stroke()
    let al = DOM("al").textContent; if !al.isEmpty { g.fillStyle = "#ff4538"; g.font = "bold 17px system-ui"; g.textAlign = "center"; g.fillText(String(al.prefix(32)), w / 2, hh - 8); g.textAlign = "left" }
    g.font = "bold 16px monospace"; g.fillStyle = "#38e8ff"; g.fillText("SD", 20, hh + 22)
    row(20, hh + 50, "FUEL", jsNumberString(jsRound(st.fuel)) + " KG", st.fuel < 1500 ? "#ffb020" : "#3ddc84"); row(20, hh + 76, "FLAP", jsNumberString(st.flap))
    row(20, hh + 154, "SPD BRK", st.spl != 0 ? ("EXT " + jsNumberString(st.spl) + "/3") : "RET", st.spl != 0 ? "#ffb020" : "#3ddc84"); row(20, hh + 102, "TRIM", (st.trim >= 0 ? "+" : "") + toFixed(st.trim * 100, 0)); row(20, hh + 128, "BRK", st.brake != 0 ? "ON" : "OFF", st.brake != 0 ? "#ffb020" : "#3ddc84")
    let gc = st.gd > 0.95 ? "#3ddc84" : st.gd < 0.05 ? "#8fa3b0" : "#ff4538"
    g.fillStyle = "#9fb3c1"; g.fillText("GEAR", 270, hh + 50); g.fillStyle = gc; g.fillText(st.gd > 0.95 ? "DOWN" : st.gd < 0.05 ? "UP" : "TRANSIT", 350, hh + 50)
    for a in [(410.0, hh + 84), (375.0, hh + 110), (445.0, hh + 110)] { g.fillStyle = "#0a1017"; g.fillRect(a.0 - 14, a.1 - 14, 28, 28); g.strokeStyle = gc; g.lineWidth = 2; g.strokeRect(a.0 - 14, a.1 - 14, 28, 28); g.fillStyle = gc; g.fillRect(a.0 - 8, a.1 - 8, 16, 16) }
}
func drawND(_ g: Canvas2DContext, _ w: Double, _ h: Double) {
    let a = att(); g.fillStyle = "#04070a"; g.fillRect(0, 0, w, h); let cx = w / 2, cy = h * 0.55, r = 128.0, D = Double.pi / 180
    g.save(); g.beginPath(); g.rect(0, 0, w, h); g.clip(); g.translate(cx, cy); g.rotate(-a.hd * D)
    g.strokeStyle = "#8fb3c6"; g.lineWidth = 2; g.beginPath(); g.arc(0, 0, r, 0, 6.2832); g.stroke(); g.fillStyle = "#cfe3ee"; g.font = "bold 18px monospace"; g.textAlign = "center"
    var d = 0; while d < 360 {
        g.save(); g.rotate(Double(d) * D); let big = d % 30 == 0; g.beginPath(); g.moveTo(0, -r); g.lineTo(0, -r + (big ? 16 : 8)); g.stroke()
        if big { g.fillText(d == 0 ? "N" : d == 90 ? "E" : d == 180 ? "S" : d == 270 ? "W" : jsNumberString(Double(d) / 10), 0, -r + 36) }
        g.restore(); d += 10
    }
    g.save(); g.strokeStyle = "rgba(143,179,198,.5)"; g.lineWidth = 1.5; g.setLineDash([4, 7]); g.beginPath(); g.arc(0, 0, r / 2, 0, 6.2832); g.stroke(); g.restore()
    let b = brgTo(); g.save(); g.rotate(b.b * D); g.strokeStyle = "#ff6bd6"; g.lineWidth = 3; g.beginPath(); g.moveTo(0, -14); g.lineTo(0, -r + 4); g.stroke(); g.fillStyle = "#ff6bd6"; g.beginPath(); g.moveTo(0, -r - 6); g.lineTo(8, -r + 8); g.lineTo(-8, -r + 8); g.closePath(); g.fill(); g.restore()
    g.save(); g.rotate(ap.hdgT * D); g.strokeStyle = "#38bdf8"; g.lineWidth = 4; g.beginPath(); g.moveTo(-14, -r - 2); g.lineTo(-14, -r + 10); g.moveTo(14, -r - 2); g.lineTo(14, -r + 10); g.stroke(); g.restore(); g.restore()
    g.fillStyle = "#fff"; g.beginPath(); g.moveTo(cx, cy - 22); g.lineTo(cx + 12, cy + 14); g.lineTo(cx, cy + 7); g.lineTo(cx - 12, cy + 14); g.closePath(); g.fill()
    g.strokeStyle = "#fff"; g.lineWidth = 2; g.beginPath(); g.moveTo(cx, cy - r - 6); g.lineTo(cx, cy - r + 16); g.stroke()
    g.fillStyle = "#04070a"; g.fillRect(cx - 34, 6, 68, 28); g.strokeStyle = "#8fb3c6"; g.strokeRect(cx - 34, 6, 68, 28); g.fillStyle = "#3ddc84"; g.font = "bold 22px monospace"; g.fillText(padStart(jsNumberString(jsRound(a.hd)), 3, "0") + "°", cx, 28)
    g.textAlign = "left"; g.font = "16px monospace"; g.fillStyle = "#ff6bd6"; g.fillText(RW[st.tgt].sn, 10, 26); g.fillStyle = "#cfe3ee"; g.fillText(toFixed(b.d / 1000, 1) + " KM", 10, 48); g.fillText("GS " + jsNumberString(jsRound(st.v.length() * 1.944)) + " KT", 10, 70)
    g.textAlign = "right"; g.fillStyle = "#38bdf8"; g.fillText("SEL " + padStart(jsNumberString(jsMod(jsRound(ap.hdgT), 360)), 3, "0") + "°", w - 10, 26); g.fillStyle = ap.nav != 0 ? "#ff6bd6" : "#cfe3ee"; g.fillText(ap.appr != 0 ? "ILS" : ap.nav != 0 ? "LNAV" : "HDG", w - 10, 48); g.fillStyle = "#8fb3c6"; g.fillText("RNG 10", w - 10, 70)
}
