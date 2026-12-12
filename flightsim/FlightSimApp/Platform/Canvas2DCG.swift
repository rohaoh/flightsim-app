// HTML Canvas 2D 의 CoreGraphics + CoreText 백엔드 (Apple 플랫폼 전용)
// 좌표계: 왼쪽 위가 원점(아래로 증가)이 되도록 컨텍스트를 한 번 뒤집고, 캔버스의 변환 행렬(ctm)은 따로 들고 있다가
// 그릴 때만 컨텍스트에 곱한다. 경로는 만든 시점의 변환을 곱해 '기본 공간'에 저장한다(캔버스 규격과 동일).
#if canImport(CoreGraphics) && canImport(CoreText)
import Foundation
import CoreGraphics
import CoreText

final class CGCanvasBackend: Canvas2DBackend {
    struct State {
        var ctm = CGAffineTransform.identity
        var fill: CanvasStyle = .color(Color(0, 0, 0), 1)
        var stroke: CanvasStyle = .color(Color(0, 0, 0), 1)
        var lineWidth = 1.0
        var lineCap = "butt", lineJoin = "miter"
        var miterLimit = 10.0
        var dash: [Double] = [], dashOffset = 0.0
        var alpha = 1.0
        var composite = "source-over"
        var font = "10px sans-serif"
        var textAlign = "start", textBaseline = "alphabetic"
        var shadowBlur = 0.0, shadowColor = "rgba(0,0,0,0)", shadowOX = 0.0, shadowOY = 0.0
        var filter = "none"
    }
    var w: Int, h: Int
    var ctx: CGContext
    var data: UnsafeMutableRawPointer
    var st = State()
    var stack: [State] = []
    var path = CGMutablePath()          // 기본 공간(뒤집기만 적용된 공간)의 경로
    var cur: CGPoint? = nil
    static let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    init(_ w: Int, _ h: Int) {
        self.w = Swift.max(1, w); self.h = Swift.max(1, h)
        data = UnsafeMutableRawPointer.allocate(byteCount: self.w * self.h * 4, alignment: 16)
        data.initializeMemory(as: UInt8.self, repeating: 0, count: self.w * self.h * 4)
        ctx = CGCanvasBackend.makeContext(data, self.w, self.h)
    }
    deinit { data.deallocate() }

    static func makeContext(_ data: UnsafeMutableRawPointer, _ w: Int, _ h: Int) -> CGContext {
        let c = CGContext(data: data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: 1, y: -1)
        c.setAllowsAntialiasing(true); c.setShouldAntialias(true)
        c.interpolationQuality = .medium
        return c
    }

    // (resize 도 그리기 번호를 올림)
    func resize(_ nw: Int, _ nh: Int) {
        rev &+= 1
        w = Swift.max(1, nw); h = Swift.max(1, nh)
        data.deallocate()
        data = UnsafeMutableRawPointer.allocate(byteCount: w * h * 4, alignment: 16)
        data.initializeMemory(as: UInt8.self, repeating: 0, count: w * h * 4)
        ctx = CGCanvasBackend.makeContext(data, w, h)
        st = State(); stack = []; path = CGMutablePath(); cur = nil
    }

    // MARK: 도우미

    func cgColor(_ c: Color, _ a: Double) -> CGColor {
        return CGColor(colorSpace: CGCanvasBackend.space, components: [CGFloat(c.r), CGFloat(c.g), CGFloat(c.b), CGFloat(a)])!
    }
    func P(_ x: Double, _ y: Double) -> CGPoint { return CGPoint(x: x, y: y).applying(st.ctm) }   // 사용자 -> 기본 공간

    func userPath() -> CGPath {
        if st.ctm.isIdentity { return path }
        let inv = st.ctm.inverted()
        return path.copy(using: [inv]) ?? path
    }
    func withUser(_ body: () -> Void) {
        ctx.saveGState()
        ctx.concatenate(st.ctm)
        body()
        ctx.restoreGState()
    }

    func blend(_ s: String) -> CGBlendMode {
        switch s {
        case "source-over": return .normal
        case "source-in": return .sourceIn
        case "source-out": return .sourceOut
        case "source-atop": return .sourceAtop
        case "destination-over": return .destinationOver
        case "destination-in": return .destinationIn
        case "destination-out": return .destinationOut
        case "destination-atop": return .destinationAtop
        case "lighter": return .plusLighter
        case "copy": return .copy
        case "xor": return .xor
        case "multiply": return .multiply
        case "screen": return .screen
        case "overlay": return .overlay
        case "darken": return .darken
        case "lighten": return .lighten
        case "color-dodge": return .colorDodge
        case "color-burn": return .colorBurn
        case "hard-light": return .hardLight
        case "soft-light": return .softLight
        case "difference": return .difference
        case "exclusion": return .exclusion
        case "hue": return .hue
        case "saturation": return .saturation
        case "color": return .color
        case "luminosity": return .luminosity
        default: return .normal
        }
    }

    /// 그리기 전에 CG 상태를 캔버스 상태와 맞춘다
    func applyState() {
        ctx.setLineWidth(CGFloat(st.lineWidth))
        switch st.lineCap { case "round": ctx.setLineCap(.round); case "square": ctx.setLineCap(.square); default: ctx.setLineCap(.butt) }
        switch st.lineJoin { case "round": ctx.setLineJoin(.round); case "bevel": ctx.setLineJoin(.bevel); default: ctx.setLineJoin(.miter) }
        ctx.setMiterLimit(CGFloat(st.miterLimit))
        if st.dash.isEmpty { ctx.setLineDash(phase: 0, lengths: []) }
        else { ctx.setLineDash(phase: CGFloat(st.dashOffset), lengths: st.dash.map { CGFloat($0) }) }
        ctx.setAlpha(CGFloat(st.alpha))
        ctx.setBlendMode(blend(st.composite))
        let (sc, sa) = parseCSSColor(st.shadowColor)
        if sa > 0 && (st.shadowBlur != 0 || st.shadowOX != 0 || st.shadowOY != 0) {
            ctx.setShadow(offset: CGSize(width: CGFloat(st.shadowOX), height: CGFloat(-st.shadowOY)), blur: CGFloat(st.shadowBlur), color: cgColor(sc, sa))
        } else {
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
        }
    }

    func gradient(_ g: CanvasGradient) -> CGGradient? {
        if g.stops.isEmpty { return nil }
        var comps: [CGFloat] = [], locs: [CGFloat] = []
        for s in g.stops { comps += [CGFloat(s.1.r), CGFloat(s.1.g), CGFloat(s.1.b), CGFloat(s.2)]; locs.append(CGFloat(s.0)) }
        return CGGradient(colorSpace: CGCanvasBackend.space, colorComponents: comps, locations: locs, count: g.stops.count)
    }
    func drawGradient(_ g: CanvasGradient) {
        guard let cg = gradient(g) else { return }
        let opt: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        if g.radial { ctx.drawRadialGradient(cg, startCenter: CGPoint(x: g.x0, y: g.y0), startRadius: CGFloat(g.r0), endCenter: CGPoint(x: g.x1, y: g.y1), endRadius: CGFloat(g.r1), options: opt) }
        else { ctx.drawLinearGradient(cg, start: CGPoint(x: g.x0, y: g.y0), end: CGPoint(x: g.x1, y: g.y1), options: opt) }
    }
    func drawPattern(_ p: Canvas2D) {
        guard let img = (p.backend as? CGCanvasBackend)?.image() else { return }
        let b = ctx.boundingBoxOfClipPath
        let tw = CGFloat(p.width), th = CGFloat(p.height)
        if tw <= 0 || th <= 0 || b.isInfinite || b.isNull { return }
        var y = floor(b.minY / th) * th
        while y < b.maxY {
            var x = floor(b.minX / tw) * tw
            while x < b.maxX {
                ctx.saveGState(); ctx.translateBy(x: x, y: y + th); ctx.scaleBy(x: 1, y: -1)
                ctx.draw(img, in: CGRect(x: 0, y: 0, width: tw, height: th)); ctx.restoreGState()
                x += tw
            }
            y += th
        }
    }

    /// 도형을 채운다(shape: 사용자 공간 경로를 컨텍스트에 더하는 클로저)
    func paintFill(_ shape: () -> Void, _ rule: CGPathFillRule) {
        withUser {
            applyState()
            switch st.fill {
            case .color(let c, let a):
                ctx.setFillColor(cgColor(c, a)); shape(); ctx.fillPath(using: rule)
            case .linearGradient(let g), .radialGradient(let g):
                ctx.saveGState(); shape(); ctx.clip(using: rule); drawGradient(g); ctx.restoreGState()
            case .pattern(let p):
                ctx.saveGState(); shape(); ctx.clip(using: rule); drawPattern(p); ctx.restoreGState()
            }
        }
    }
    func paintStroke(_ shape: () -> Void) {
        withUser {
            applyState()
            switch st.stroke {
            case .color(let c, let a):
                ctx.setStrokeColor(cgColor(c, a)); shape(); ctx.strokePath()
            case .linearGradient(let g), .radialGradient(let g):
                ctx.saveGState(); shape(); ctx.replacePathWithStrokedPath(); ctx.clip(); drawGradient(g); ctx.restoreGState()
            case .pattern(let p):
                ctx.saveGState(); shape(); ctx.replacePathWithStrokedPath(); ctx.clip(); drawPattern(p); ctx.restoreGState()
            }
        }
    }

    // MARK: 글꼴

    var fontCache: [String: CTFont] = [:]
    func ctFont(_ css: String) -> CTFont {
        if let f = fontCache[css] { return f }
        var italic = false, bold = false, size = 10.0
        var famStart = css.startIndex
        let toks = css.split(separator: " ", omittingEmptySubsequences: true)
        var idx = 0
        var rest = css
        for t in toks {
            let s = String(t).lowercased()
            if s == "italic" || s == "oblique" { italic = true }
            else if s == "bold" || s == "bolder" || (Int(s) ?? 0) >= 600 { bold = true }
            else if s == "normal" || s == "lighter" || (Int(s) != nil) || s == "small-caps" { }
            else if s.hasSuffix("px") || s.hasSuffix("pt") {
                size = parseFloat(String(s.dropLast(2)))
                if s.hasSuffix("pt") { size = size * 96 / 72 }
                if let r = css.range(of: String(t)) { famStart = r.upperBound }
                break
            }
            idx += 1
        }
        rest = String(css[famStart...]).trimmingCharacters(in: .whitespaces)
        let fams = rest.split(separator: ",").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \"'")) }
        var f: CTFont? = nil
        for fam in fams {
            let l = fam.lowercased()
            var name: String? = nil
            switch l {
            case "sans-serif", "system-ui", "-apple-system", "ui-sans-serif": f = CTFontCreateUIFontForLanguage(.system, CGFloat(size), nil)
            case "monospace", "ui-monospace": name = "Menlo"
            case "serif": name = "Times New Roman"
            case "arial": name = "ArialMT"
            case "arial narrow": name = "ArialNarrow"
            case "helvetica": name = "Helvetica"
            default: name = fam
            }
            if f == nil, let n = name { let c = CTFontCreateWithName(n as CFString, CGFloat(size), nil); f = c }
            if f != nil { break }
        }
        var base = f ?? CTFontCreateUIFontForLanguage(.system, CGFloat(size), nil) ?? CTFontCreateWithName("Helvetica" as CFString, CGFloat(size), nil)
        var traits: CTFontSymbolicTraits = []
        if bold { traits.insert(.traitBold) }
        if italic { traits.insert(.traitItalic) }
        if !traits.isEmpty, let t = CTFontCreateCopyWithSymbolicTraits(base, CGFloat(size), nil, traits, traits) { base = t }
        fontCache[css] = base
        return base
    }
    func makeLine(_ text: String, _ font: CTFont) -> CTLine {
        let attrs: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): font,
                                                    NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    }
    func measureText(_ text: String, _ font: String) -> Double {
        let line = makeLine(text, ctFont(font))
        return Double(CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    func drawText(_ text: String, _ x: Double, _ y: Double, _ maxW: Double?, fill: Bool) {
        let font = ctFont(st.font)
        let line = makeLine(text, font)
        var asc: CGFloat = 0, desc: CGFloat = 0
        let width = Double(CTLineGetTypographicBounds(line, &asc, &desc, nil))
        var sx = 1.0
        if let m = maxW, m > 0, width > m { sx = m / width }
        var dx = 0.0
        switch st.textAlign { case "center": dx = -width * sx / 2; case "right", "end": dx = -width * sx; default: dx = 0 }
        var dy = 0.0
        let a = Double(asc), d = Double(desc)
        switch st.textBaseline {
        case "top", "hanging": dy = a
        case "middle": dy = (a - d) / 2
        case "bottom", "ideographic": dy = -d
        default: dy = 0
        }
        let style = fill ? st.fill : st.stroke
        withUser {
            applyState()
            ctx.translateBy(x: CGFloat(x + dx), y: CGFloat(y + dy)); ctx.scaleBy(x: CGFloat(sx), y: 1)
            ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
            ctx.textPosition = .zero
            switch style {
            case .color(let c, let al):
                if fill { ctx.setFillColor(cgColor(c, al)); ctx.setTextDrawingMode(.fill) }
                else { ctx.setStrokeColor(cgColor(c, al)); ctx.setTextDrawingMode(.stroke) }
                CTLineDraw(line, ctx)
            case .linearGradient(let g), .radialGradient(let g):
                ctx.saveGState(); ctx.setTextDrawingMode(.clip); CTLineDraw(line, ctx)
                ctx.concatenate(CGAffineTransform(scaleX: 1, y: 1)); drawGradient(g); ctx.restoreGState()
            case .pattern(let p):
                ctx.saveGState(); ctx.setTextDrawingMode(.clip); CTLineDraw(line, ctx); drawPattern(p); ctx.restoreGState()
            }
        }
    }

    // MARK: 이미지

    func image() -> CGImage? {
        return ctx.makeImage()
    }
    static func cgImage(_ d: ImageData) -> CGImage? {
        let bytes = d.data
        guard let prov = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: d.width, height: d.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: d.width * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: prov, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
    func drawImg(_ img: CGImage, _ sx: Double, _ sy: Double, _ sw: Double, _ sh: Double, _ dx: Double, _ dy: Double, _ dw: Double, _ dh: Double) {
        var im = img
        if sx != 0 || sy != 0 || Int(sw) != img.width || Int(sh) != img.height {
            guard let c = img.cropping(to: CGRect(x: sx, y: sy, width: sw, height: sh)) else { return }
            im = c
        }
        withUser {
            applyState()
            ctx.translateBy(x: CGFloat(dx), y: CGFloat(dy + dh)); ctx.scaleBy(x: 1, y: -1)
            ctx.draw(im, in: CGRect(x: 0, y: 0, width: dw, height: dh))
        }
    }

    // MARK: 실행

    var rev = 0
    func execute(_ op: CanvasOp) {
        rev &+= 1
        switch op {
        case .save: stack.append(st); ctx.saveGState()
        case .restore: if let s = stack.popLast() { st = s; ctx.restoreGState() }
        case .translate(let x, let y): st.ctm = CGAffineTransform(translationX: CGFloat(x), y: CGFloat(y)).concatenating(st.ctm)
        case .rotate(let a): st.ctm = CGAffineTransform(rotationAngle: CGFloat(a)).concatenating(st.ctm)
        case .scale(let x, let y): st.ctm = CGAffineTransform(scaleX: CGFloat(x), y: CGFloat(y)).concatenating(st.ctm)
        case .transform(let a, let b, let c, let d, let e, let f):
            st.ctm = CGAffineTransform(a: CGFloat(a), b: CGFloat(b), c: CGFloat(c), d: CGFloat(d), tx: CGFloat(e), ty: CGFloat(f)).concatenating(st.ctm)
        case .setTransform(let a, let b, let c, let d, let e, let f):
            st.ctm = CGAffineTransform(a: CGFloat(a), b: CGFloat(b), c: CGFloat(c), d: CGFloat(d), tx: CGFloat(e), ty: CGFloat(f))
        case .resetTransform: st.ctm = .identity
        case .beginPath: path = CGMutablePath(); cur = nil
        case .closePath: path.closeSubpath()
        case .moveTo(let x, let y): let p = P(x, y); path.move(to: p); cur = p
        case .lineTo(let x, let y):
            let p = P(x, y)
            if cur == nil { path.move(to: p) } else { path.addLine(to: p) }
            cur = p
        case .quadraticCurveTo(let cx, let cy, let x, let y):
            let c = P(cx, cy), p = P(x, y)
            if cur == nil { path.move(to: c) }
            path.addQuadCurve(to: p, control: c); cur = p
        case .bezierCurveTo(let c1x, let c1y, let c2x, let c2y, let x, let y):
            let c1 = P(c1x, c1y), c2 = P(c2x, c2y), p = P(x, y)
            if cur == nil { path.move(to: c1) }
            path.addCurve(to: p, control1: c1, control2: c2); cur = p
        case .arc(let x, let y, let r, let s, let e, let ccw):
            addEllipseArc(x, y, r, r, 0, s, e, ccw)
        case .ellipse(let x, let y, let rx, let ry, let rot, let s, let e, let ccw):
            addEllipseArc(x, y, rx, ry, rot, s, e, ccw)
        case .arcTo(let x1, let y1, let x2, let y2, let r):
            // 사용자 공간에서 접선 호를 만든 뒤 기본 공간으로 옮긴다
            let inv = st.ctm.inverted()
            let p0 = (cur ?? P(x1, y1)).applying(inv)
            let tmp = CGMutablePath()
            tmp.move(to: p0)
            tmp.addArc(tangent1End: CGPoint(x: x1, y: y1), tangent2End: CGPoint(x: x2, y: y2), radius: CGFloat(r))
            var t = st.ctm
            if let moved = tmp.copy(using: &t) {
                if cur == nil { path.addPath(moved) } else { path.addPath(moved) }
                cur = moved.currentPoint
            }
        case .rect(let x, let y, let w, let h):
            path.move(to: P(x, y)); path.addLine(to: P(x + w, y)); path.addLine(to: P(x + w, y + h)); path.addLine(to: P(x, y + h)); path.closeSubpath()
            cur = P(x, y)
        case .fill(let rule):
            let up = userPath()
            paintFill({ ctx.addPath(up) }, rule == "evenodd" ? .evenOdd : .winding)
        case .stroke:
            let up = userPath()
            paintStroke({ ctx.addPath(up) })
        case .clip(let rule):
            ctx.addPath(path); ctx.clip(using: rule == "evenodd" ? .evenOdd : .winding)
        case .fillRect(let x, let y, let w, let h):
            paintFill({ ctx.addRect(CGRect(x: x, y: y, width: w, height: h)) }, .winding)
        case .strokeRect(let x, let y, let w, let h):
            paintStroke({ ctx.addRect(CGRect(x: x, y: y, width: w, height: h)) })
        case .clearRect(let x, let y, let w, let h):
            withUser { ctx.setBlendMode(.copy); ctx.setShadow(offset: .zero, blur: 0, color: nil); ctx.setFillColor(CGColor(colorSpace: CGCanvasBackend.space, components: [0, 0, 0, 0])!); ctx.fill(CGRect(x: x, y: y, width: w, height: h)) }
        case .fillText(let t, let x, let y, let m): drawText(t, x, y, m, fill: true)
        case .strokeText(let t, let x, let y, let m): drawText(t, x, y, m, fill: false)
        case .drawCanvas(let c, let sx, let sy, let sw, let sh, let dx, let dy, let dw, let dh):
            if let img = (c.backend as? CGCanvasBackend)?.image() { drawImg(img, sx, sy, sw, sh, dx, dy, dw, dh) }
        case .drawImage(let d, let sx, let sy, let sw, let sh, let dx, let dy, let dw, let dh):
            if let img = CGCanvasBackend.cgImage(d) { drawImg(img, sx, sy, sw, sh, dx, dy, dw, dh) }
        case .setFillStyle(let s): st.fill = s
        case .setStrokeStyle(let s): st.stroke = s
        case .setLineWidth(let v): st.lineWidth = v
        case .setLineCap(let v): st.lineCap = v
        case .setLineJoin(let v): st.lineJoin = v
        case .setMiterLimit(let v): st.miterLimit = v
        case .setLineDash(let d): st.dash = d
        case .setLineDashOffset(let v): st.dashOffset = v
        case .setGlobalAlpha(let v): st.alpha = v
        case .setComposite(let v): st.composite = v
        case .setFont(let v): st.font = v
        case .setTextAlign(let v): st.textAlign = v
        case .setTextBaseline(let v): st.textBaseline = v
        case .setShadow(let b, let c, let ox, let oy): st.shadowBlur = b; st.shadowColor = c; st.shadowOX = ox; st.shadowOY = oy
        case .setFilter(let v): st.filter = v
        }
    }

    /// 원/타원 호: 단위 원 호를 (이동·회전·크기) 변환해 기본 공간 경로에 더한다
    func addEllipseArc(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rot: Double, _ s: Double, _ e: Double, _ ccw: Bool) {
        var t = CGAffineTransform(translationX: CGFloat(x), y: CGFloat(y))
        t = CGAffineTransform(rotationAngle: CGFloat(rot)).concatenating(t)
        let pre = CGAffineTransform(scaleX: CGFloat(rx), y: CGFloat(ry))
        let full = pre.concatenating(t).concatenating(st.ctm)
        let tmp = CGMutablePath()
        // 단위 원에서의 호 (화면이 아래로 증가하므로 캔버스의 시계 방향 = CG 의 clockwise: false)
        var delta = e - s
        let twoPi = 2 * Double.pi
        if !ccw { if delta >= twoPi { delta = twoPi } else { delta = delta.truncatingRemainder(dividingBy: twoPi); if delta < 0 { delta += twoPi } } }
        else { if delta <= -twoPi { delta = -twoPi } else { delta = delta.truncatingRemainder(dividingBy: twoPi); if delta > 0 { delta -= twoPi } } }
        tmp.addArc(center: .zero, radius: 1, startAngle: CGFloat(s), endAngle: CGFloat(s + delta), clockwise: ccw)
        var ft = full
        guard let moved = tmp.copy(using: &ft) else { return }
        let start = CGPoint(x: cos(s), y: sin(s)).applying(full)
        if cur == nil { path.move(to: start) } else { path.addLine(to: start) }
        path.addPath(moved)
        cur = moved.currentPoint
    }

    // MARK: 화소

    func readPixels() -> [UInt8] {
        let n = w * h * 4
        var out = [UInt8](repeating: 0, count: n)
        let src = data.bindMemory(to: UInt8.self, capacity: n)
        var i = 0
        while i < n {
            let a = Int(src[i + 3])
            if a == 0 { out[i] = 0; out[i + 1] = 0; out[i + 2] = 0; out[i + 3] = 0 }
            else if a == 255 { out[i] = src[i]; out[i + 1] = src[i + 1]; out[i + 2] = src[i + 2]; out[i + 3] = 255 }
            else {
                out[i] = UInt8(Swift.min(255, (Int(src[i]) * 255 + a / 2) / a)); out[i + 1] = UInt8(Swift.min(255, (Int(src[i + 1]) * 255 + a / 2) / a))
                out[i + 2] = UInt8(Swift.min(255, (Int(src[i + 2]) * 255 + a / 2) / a)); out[i + 3] = UInt8(a)
            }
            i += 4
        }
        return out
    }

    func putPixels(_ rgba: [UInt8], _ pw: Int, _ ph: Int, _ dx: Int, _ dy: Int) {
        rev &+= 1
        guard let img = CGCanvasBackend.cgImage(ImageData(pw, ph, rgba)) else { return }
        ctx.saveGState()
        ctx.setBlendMode(.copy); ctx.setAlpha(1); ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.translateBy(x: CGFloat(dx), y: CGFloat(dy + ph)); ctx.scaleBy(x: 1, y: -1)
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: pw, height: ph))
        ctx.restoreGState()
    }
}

func makeCanvasBackend(_ w: Int, _ h: Int) -> Canvas2DBackend { return CGCanvasBackend(w, h) }
#endif
