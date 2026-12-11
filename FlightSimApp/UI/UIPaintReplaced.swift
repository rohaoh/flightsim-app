// 대체 요소 그리기: canvas, svg, input(text/range/checkbox/radio), select, textarea
#if canImport(CoreGraphics) && canImport(CoreText)
import Foundation
import CoreGraphics
import CoreText

let UI_ACCENT = CSSColor(r: 0, g: 117.0 / 255, b: 1, a: 1)

extension UIPainter {
    func contentRect(_ b: Box) -> CGRect {
        let s = b.style
        let x = s.border.l.w + s.padding.l, y = s.border.t.w + s.padding.t
        return CGRect(x: x, y: y, width: Swift.max(0, b.w - x - s.border.r.w - s.padding.r), height: Swift.max(0, b.h - y - s.border.b.w - s.padding.b))
    }
    func paintReplaced(_ b: Box, _ kind: String) {
        let s = b.style
        if !s.visibility { return }
        let r = contentRect(b)
        switch kind {
        case "canvas":
            if let cv = b.el?.canvasRef, let be = cv.backend as? CGCanvasBackend, let img = be.image(), r.width > 0, r.height > 0 {
                ctx.saveGState()
                ctx.addPath(rrectPath(0, 0, b.w, b.h, (s.radius.tl, s.radius.tr, s.radius.br, s.radius.bl))); ctx.clip()
                ctx.translateBy(x: r.minX, y: r.maxY); ctx.scaleBy(x: 1, y: -1)
                ctx.interpolationQuality = .medium
                ctx.draw(img, in: CGRect(x: 0, y: 0, width: r.width, height: r.height))
                ctx.restoreGState()
            }
        case "svg": paintSVG(b, r)
        case "input": paintInput(b, r)
        case "textarea": paintTextarea(b, r)
        case "select": paintSelect(b, r)
        default: break
        }
    }

    // MARK: 입력 요소
    func paintInput(_ b: Box, _ r: CGRect) {
        guard let e = b.el else { return }
        let s = b.style
        let ty = e.attrs["type"] ?? "text"
        switch ty {
        case "range":
            let mn = Double(e.attrs["min"] ?? "0") ?? 0, mx = Double(e.attrs["max"] ?? "100") ?? 100
            let v = Double(e.value.isEmpty ? (e.attrs["value"] ?? String((mn + mx) / 2)) : e.value) ?? mn
            let f = mx > mn ? Swift.max(0, Swift.min(1, (v - mn) / (mx - mn))) : 0
            let cy = b.h / 2, th = 8.0, tx0 = th, tx1 = b.w - th
            ctx.setFillColor(CSSColor(r: 0.82, g: 0.82, b: 0.82, a: 1).cg)
            ctx.addPath(rrectPath(0, cy - 2, b.w, 4, (2, 2, 2, 2))); ctx.fillPath()
            ctx.setFillColor(UI_ACCENT.cg)
            ctx.addPath(rrectPath(0, cy - 2, tx0 + (tx1 - tx0) * f, 4, (2, 2, 2, 2))); ctx.fillPath()
            ctx.setFillColor(UI_ACCENT.cg); ctx.fillEllipse(in: CGRect(x: tx0 + (tx1 - tx0) * f - th, y: cy - th, width: th * 2, height: th * 2))
            ctx.setFillColor(CSSColor.white.cg); ctx.fillEllipse(in: CGRect(x: tx0 + (tx1 - tx0) * f - 3, y: cy - 3, width: 6, height: 6))
        case "checkbox", "radio":
            let on = e.checked
            let rr = ty == "radio" ? b.w / 2 : 2.0
            ctx.setFillColor((on ? UI_ACCENT : CSSColor.white).cg); ctx.addPath(rrectPath(0, 0, b.w, b.h, (rr, rr, rr, rr))); ctx.fillPath()
            ctx.setStrokeColor((on ? UI_ACCENT : CSSColor(r: 0.46, g: 0.46, b: 0.46, a: 1)).cg); ctx.setLineWidth(1)
            ctx.addPath(rrectPath(0.5, 0.5, b.w - 1, b.h - 1, (rr, rr, rr, rr))); ctx.strokePath()
            if on {
                ctx.setStrokeColor(CSSColor.white.cg); ctx.setLineWidth(2); ctx.setLineCap(.round); ctx.setLineJoin(.round)
                if ty == "radio" { ctx.setFillColor(CSSColor.white.cg); ctx.fillEllipse(in: CGRect(x: b.w * 0.3, y: b.h * 0.3, width: b.w * 0.4, height: b.h * 0.4)) }
                else { ctx.move(to: CGPoint(x: b.w * 0.22, y: b.h * 0.52)); ctx.addLine(to: CGPoint(x: b.w * 0.42, y: b.h * 0.72)); ctx.addLine(to: CGPoint(x: b.w * 0.78, y: b.h * 0.3)); ctx.strokePath() }
            }
        default:
            ctx.saveGState(); ctx.clip(to: r)
            let focused = document.activeElement === e
            let shown = e.value.isEmpty && !focused || e.value.isEmpty ? e.placeholder : (ty == "password" ? String(repeating: "•", count: e.value.count) : e.value)
            var st = s
            if e.value.isEmpty { st.color = CSSColor(r: 0.46, g: 0.46, b: 0.46, a: 1) }
            let m = fontMetrics(st)
            let base = r.minY + (r.height - (m.ascent + m.descent)) / 2 + m.ascent
            var xoff = 0.0
            if focused { let tw = textWidth(shown, st); if tw > r.width - 2 { xoff = r.width - 2 - tw } }
            drawText(shown, x: r.minX + xoff, baseline: base, st: st)
            if focused && !e.value.isEmpty || focused {
                let caret = min(max(0, (e.userData["caret"] as? Int) ?? e.value.count), e.value.count)
                let pre = String(e.value.prefix(caret)); let cx = r.minX + xoff + textWidth(ty == "password" ? String(repeating: "•", count: pre.count) : pre, s)
                ctx.setStrokeColor(s.color.cg); ctx.setLineWidth(1); ctx.move(to: CGPoint(x: cx, y: base - m.ascent)); ctx.addLine(to: CGPoint(x: cx, y: base + m.descent)); ctx.strokePath()
            }
            ctx.restoreGState()
        }
    }
    func paintTextarea(_ b: Box, _ r: CGRect) {
        guard let e = b.el else { return }
        let s = b.style
        ctx.saveGState(); ctx.clip(to: r)
        let txt = e.value.isEmpty ? e.placeholder : e.value
        var st = s; if e.value.isEmpty { st.color = CSSColor(r: 0.46, g: 0.46, b: 0.46, a: 1) }
        let m = fontMetrics(st), lh = lineHeightOf(st)
        var y = r.minY + (lh - (m.ascent + m.descent)) / 2 + m.ascent - e.scrollTop
        for para in txt.components(separatedBy: "\n") {
            var line = ""
            for w in para.split(separator: " ", omittingEmptySubsequences: false) {
                let t = line.isEmpty ? String(w) : line + " " + w
                if textWidth(t, st) > r.width && !line.isEmpty { drawText(line, x: r.minX, baseline: y, st: st); y += lh; line = String(w) } else { line = t }
            }
            drawText(line, x: r.minX, baseline: y, st: st); y += lh
        }
        ctx.restoreGState()
    }
    func paintSelect(_ b: Box, _ r: CGRect) {
        guard let e = b.el else { return }
        let s = b.style
        let opts = e.options
        let sel = opts.first(where: { $0.selected }) ?? opts.first(where: { $0.value == e.value }) ?? opts.first
        ctx.saveGState(); ctx.clip(to: CGRect(x: r.minX, y: r.minY, width: Swift.max(0, r.width - 18), height: r.height))
        let m = fontMetrics(s)
        drawText(sel?.textContent ?? "", x: r.minX, baseline: r.minY + (r.height - (m.ascent + m.descent)) / 2 + m.ascent, st: s)
        ctx.restoreGState()
        // 화살표
        let cx = b.w - s.border.r.w - 11, cy = b.h / 2
        ctx.setStrokeColor(s.color.cg); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.move(to: CGPoint(x: cx - 3.5, y: cy - 1.5)); ctx.addLine(to: CGPoint(x: cx, y: cy + 2)); ctx.addLine(to: CGPoint(x: cx + 3.5, y: cy - 1.5)); ctx.strokePath()
    }

    // MARK: SVG
    func paintSVG(_ b: Box, _ r: CGRect) {
        guard let e = b.el else { return }
        ctx.saveGState()
        ctx.clip(to: r)
        ctx.translateBy(x: r.minX, y: r.minY)
        var vb = (0.0, 0.0, r.width, r.height)
        if let v = e.attrs["viewBox"] { let p = v.split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }; if p.count == 4, p[2] > 0, p[3] > 0 { vb = (p[0], p[1], p[2], p[3]) } }
        let sc = Swift.min(r.width / vb.2, r.height / vb.3)
        let stretch = (e.attrs["preserveAspectRatio"] ?? "") == "none"
        let sx = stretch ? r.width / vb.2 : sc, sy = stretch ? r.height / vb.3 : sc
        ctx.translateBy(x: (r.width - vb.2 * sx) / 2, y: (r.height - vb.3 * sy) / 2)
        ctx.scaleBy(x: CGFloat(sx), y: CGFloat(sy)); ctx.translateBy(x: CGFloat(-vb.0), y: CGFloat(-vb.1))
        var root = SVGPaint(); root.fill = (b.style.fill.isEmpty ? "black" : b.style.fill); root.stroke = b.style.stroke.isEmpty ? "none" : b.style.stroke; root.strokeW = b.style.strokeWidth; root.color = b.style.color
        for k in e.kids where !k.isText { drawSVG(k, root) }
        ctx.restoreGState()
    }
    struct SVGPaint { var fill = "black", stroke = "none", strokeW = 1.0, opacity = 1.0, fillOp = 1.0, strokeOp = 1.0, cap = "butt", join = "miter", dash: [Double] = [], color = CSSColor.black }
    func svgColor(_ s: String, _ p: SVGPaint) -> CSSColor? {
        if s == "none" || s.isEmpty { return nil }
        if s == "currentColor" || s == "currentcolor" { return p.color }
        return CSSColor.parse(s)
    }
    func drawSVG(_ e: El, _ parent: SVGPaint) {
        var p = parent
        func attr(_ k: String) -> String? { return e.style[k] ?? e.attrs[k] }
        if let v = attr("fill") { p.fill = v }; if let v = attr("stroke") { p.stroke = v }
        if let v = attr("stroke-width"), let d = Double(v.replacingOccurrences(of: "px", with: "")) { p.strokeW = d }
        if let v = attr("opacity"), let d = Double(v) { p.opacity *= d }
        if let v = attr("fill-opacity"), let d = Double(v) { p.fillOp = d }; if let v = attr("stroke-opacity"), let d = Double(v) { p.strokeOp = d }
        if let v = attr("stroke-linecap") { p.cap = v }; if let v = attr("stroke-linejoin") { p.join = v }
        if let v = attr("stroke-dasharray") { p.dash = v.split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) } }
        if let v = attr("color"), let c = CSSColor.parse(v) { p.color = c }
        ctx.saveGState()
        if let t = e.attrs["transform"] { ctx.concatenate(svgTransform(t)) }
        func num(_ k: String) -> Double { return Double((e.attrs[k] ?? "0").replacingOccurrences(of: "px", with: "")) ?? 0 }
        var path: CGPath? = nil
        switch e.tag {
        case "g": for k in e.kids where !k.isText { drawSVG(k, p) }
        case "path": path = SVGPathParser.parse(e.attrs["d"] ?? "")
        case "circle": let c = num("r"); path = CGPath(ellipseIn: CGRect(x: num("cx") - c, y: num("cy") - c, width: c * 2, height: c * 2), transform: nil)
        case "ellipse": path = CGPath(ellipseIn: CGRect(x: num("cx") - num("rx"), y: num("cy") - num("ry"), width: num("rx") * 2, height: num("ry") * 2), transform: nil)
        case "rect":
            let rx = Double(e.attrs["rx"] ?? "") ?? Double(e.attrs["ry"] ?? "") ?? 0
            path = rrectPath(num("x"), num("y"), num("width"), num("height"), (rx, rx, rx, rx))
        case "line": let m = CGMutablePath(); m.move(to: CGPoint(x: num("x1"), y: num("y1"))); m.addLine(to: CGPoint(x: num("x2"), y: num("y2"))); path = m
        case "polyline", "polygon":
            let pts = (e.attrs["points"] ?? "").split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }
            let m = CGMutablePath(); var i = 0
            while i + 1 < pts.count { if i == 0 { m.move(to: CGPoint(x: pts[0], y: pts[1])) } else { m.addLine(to: CGPoint(x: pts[i], y: pts[i + 1])) }; i += 2 }
            if e.tag == "polygon" { m.closeSubpath() }
            path = m
        default: break
        }
        if let pa = path {
            if let c = svgColor(p.fill, p) { ctx.setFillColor(c.withAlpha(p.opacity * p.fillOp).cg); ctx.addPath(pa); ctx.fillPath() }
            if let c = svgColor(p.stroke, p) {
                ctx.setStrokeColor(c.withAlpha(p.opacity * p.strokeOp).cg); ctx.setLineWidth(CGFloat(p.strokeW))
                ctx.setLineCap(p.cap == "round" ? .round : p.cap == "square" ? .square : .butt); ctx.setLineJoin(p.join == "round" ? .round : p.join == "bevel" ? .bevel : .miter)
                if !p.dash.isEmpty { ctx.setLineDash(phase: 0, lengths: p.dash.map { CGFloat($0) }) }
                ctx.addPath(pa); ctx.strokePath()
            }
        }
        ctx.restoreGState()
    }
    func svgTransform(_ t: String) -> CGAffineTransform {
        var m = CGAffineTransform.identity
        var i = t.startIndex
        while i < t.endIndex {
            guard let o = t[i...].firstIndex(of: "("), let c = t[o...].firstIndex(of: ")") else { break }
            let name = t[i..<o].trimmingCharacters(in: .whitespaces)
            let a = t[t.index(after: o)..<c].split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }
            switch name {
            case "translate": m = CGAffineTransform(translationX: a.first ?? 0, y: a.count > 1 ? a[1] : 0).concatenating(m)
            case "scale": m = CGAffineTransform(scaleX: a.first ?? 1, y: a.count > 1 ? a[1] : (a.first ?? 1)).concatenating(m)
            case "rotate":
                let r = (a.first ?? 0) * Double.pi / 180
                if a.count >= 3 { m = CGAffineTransform(translationX: -a[1], y: -a[2]).concatenating(CGAffineTransform(rotationAngle: r)).concatenating(CGAffineTransform(translationX: a[1], y: a[2])).concatenating(m) } else { m = CGAffineTransform(rotationAngle: r).concatenating(m) }
            case "matrix": if a.count == 6 { m = CGAffineTransform(a: a[0], b: a[1], c: a[2], d: a[3], tx: a[4], ty: a[5]).concatenating(m) }
            default: break
            }
            i = t.index(after: c)
        }
        return m
    }
}

/// SVG path d 속성 해석
enum SVGPathParser {
    static func parse(_ d: String) -> CGPath {
        let path = CGMutablePath()
        let c = Array(d); var i = 0
        func skip() { while i < c.count && (c[i] == " " || c[i] == "," || c[i] == "\n" || c[i] == "\t" || c[i] == "\r") { i += 1 } }
        func num() -> Double? {
            skip(); var s = ""
            if i < c.count && (c[i] == "-" || c[i] == "+") { s.append(c[i]); i += 1 }
            var dot = false
            while i < c.count { if c[i].isNumber { s.append(c[i]); i += 1 } else if c[i] == "." && !dot { dot = true; s.append(c[i]); i += 1 } else { break } }
            if i < c.count, c[i] == "e" || c[i] == "E" { s.append(c[i]); i += 1; if i < c.count, c[i] == "-" || c[i] == "+" { s.append(c[i]); i += 1 }; while i < c.count && c[i].isNumber { s.append(c[i]); i += 1 } }
            return Double(s)
        }
        func flag() -> Bool? { skip(); guard i < c.count, c[i] == "0" || c[i] == "1" else { return nil }; let v = c[i] == "1"; i += 1; return v }
        var cx = 0.0, cy = 0.0, sx = 0.0, sy = 0.0, lcx = 0.0, lcy = 0.0, lastCmd: Character = " "
        var cmd: Character = " "
        while true {
            skip(); if i >= c.count { break }
            if c[i].isLetter { cmd = c[i]; i += 1 } else if cmd == " " { break }
            let rel = cmd.isLowercase
            switch Character(cmd.uppercased()) {
            case "M":
                guard let x = num(), let y = num() else { return path }
                cx = rel ? cx + x : x; cy = rel ? cy + y : y; sx = cx; sy = cy; path.move(to: CGPoint(x: cx, y: cy)); cmd = rel ? "l" : "L"
            case "L": guard let x = num(), let y = num() else { return path }; cx = rel ? cx + x : x; cy = rel ? cy + y : y; path.addLine(to: CGPoint(x: cx, y: cy))
            case "H": guard let x = num() else { return path }; cx = rel ? cx + x : x; path.addLine(to: CGPoint(x: cx, y: cy))
            case "V": guard let y = num() else { return path }; cy = rel ? cy + y : y; path.addLine(to: CGPoint(x: cx, y: cy))
            case "C":
                guard let x1 = num(), let y1 = num(), let x2 = num(), let y2 = num(), let x = num(), let y = num() else { return path }
                let a = rel ? cx + x1 : x1, b = rel ? cy + y1 : y1, cc = rel ? cx + x2 : x2, dd = rel ? cy + y2 : y2
                cx = rel ? cx + x : x; cy = rel ? cy + y : y
                path.addCurve(to: CGPoint(x: cx, y: cy), control1: CGPoint(x: a, y: b), control2: CGPoint(x: cc, y: dd)); lcx = cc; lcy = dd
            case "S":
                guard let x2 = num(), let y2 = num(), let x = num(), let y = num() else { return path }
                let a = (lastCmd == "C" || lastCmd == "S") ? 2 * cx - lcx : cx, b = (lastCmd == "C" || lastCmd == "S") ? 2 * cy - lcy : cy
                let cc = rel ? cx + x2 : x2, dd = rel ? cy + y2 : y2
                cx = rel ? cx + x : x; cy = rel ? cy + y : y
                path.addCurve(to: CGPoint(x: cx, y: cy), control1: CGPoint(x: a, y: b), control2: CGPoint(x: cc, y: dd)); lcx = cc; lcy = dd
            case "Q":
                guard let x1 = num(), let y1 = num(), let x = num(), let y = num() else { return path }
                let a = rel ? cx + x1 : x1, b = rel ? cy + y1 : y1
                cx = rel ? cx + x : x; cy = rel ? cy + y : y
                path.addQuadCurve(to: CGPoint(x: cx, y: cy), control: CGPoint(x: a, y: b)); lcx = a; lcy = b
            case "T":
                guard let x = num(), let y = num() else { return path }
                let a = (lastCmd == "Q" || lastCmd == "T") ? 2 * cx - lcx : cx, b = (lastCmd == "Q" || lastCmd == "T") ? 2 * cy - lcy : cy
                cx = rel ? cx + x : x; cy = rel ? cy + y : y
                path.addQuadCurve(to: CGPoint(x: cx, y: cy), control: CGPoint(x: a, y: b)); lcx = a; lcy = b
            case "A":
                guard let rx = num(), let ry = num(), let rot = num(), let fa = flag(), let fs = flag(), let x = num(), let y = num() else { return path }
                let ex = rel ? cx + x : x, ey = rel ? cy + y : y
                addArc(path, cx, cy, rx, ry, rot, fa, fs, ex, ey); cx = ex; cy = ey
            case "Z": path.closeSubpath(); cx = sx; cy = sy
            default: return path
            }
            lastCmd = Character(cmd.uppercased())
            if cmd == "z" || cmd == "Z" { cmd = " " }
        }
        return path
    }
    /// 호(arc) -> 3차 베지어 (SVG 구현 노트 F.6)
    static func addArc(_ p: CGMutablePath, _ x1: Double, _ y1: Double, _ rx0: Double, _ ry0: Double, _ rotDeg: Double, _ fa: Bool, _ fs: Bool, _ x2: Double, _ y2: Double) {
        var rx = abs(rx0), ry = abs(ry0)
        if rx == 0 || ry == 0 || (x1 == x2 && y1 == y2) { p.addLine(to: CGPoint(x: x2, y: y2)); return }
        let phi = rotDeg * Double.pi / 180, cp = cos(phi), sp = sin(phi)
        let dx = (x1 - x2) / 2, dy = (y1 - y2) / 2
        let x1p = cp * dx + sp * dy, y1p = -sp * dx + cp * dy
        let lam = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lam > 1 { let s = lam.squareRoot(); rx *= s; ry *= s }
        let num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
        let den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
        var co = den == 0 ? 0 : (Swift.max(0, num / den)).squareRoot()
        if fa == fs { co = -co }
        let cxp = co * rx * y1p / ry, cyp = -co * ry * x1p / rx
        let cx = cp * cxp - sp * cyp + (x1 + x2) / 2, cy = sp * cxp + cp * cyp + (y1 + y2) / 2
        func ang(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            let a = atan2(ux * vy - uy * vx, ux * vx + uy * vy); return a
        }
        let th1 = ang(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
        var dth = ang((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
        if !fs && dth > 0 { dth -= 2 * Double.pi } else if fs && dth < 0 { dth += 2 * Double.pi }
        let n = Swift.max(1, Int(ceil(abs(dth) / (Double.pi / 2))))
        let d = dth / Double(n)
        let t = 4.0 / 3.0 * tan(d / 4)
        var a = th1
        for _ in 0..<n {
            let b = a + d
            let ca = cos(a), sa = sin(a), cb = cos(b), sb = sin(b)
            let p1 = (ca - t * sa, sa + t * ca), p2 = (cb + t * sb, sb - t * cb), p3 = (cb, sb)
            func map(_ q: (Double, Double)) -> CGPoint { let x = rx * q.0, y = ry * q.1; return CGPoint(x: cp * x - sp * y + cx, y: sp * x + cp * y + cy) }
            p.addCurve(to: map(p3), control1: map(p1), control2: map(p2))
            a = b
        }
    }
}
#endif
