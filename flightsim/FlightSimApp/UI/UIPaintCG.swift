// CoreGraphics / CoreText 로 박스 목록을 그린다 (macOS / iOS).
#if canImport(CoreGraphics) && canImport(CoreText)
import Foundation
import CoreGraphics
import CoreText

// MARK: 글꼴

enum UIFonts {
    static var cache: [FontKey: CTFont] = [:]
    static func font(_ k: FontKey) -> CTFont {
        if let f = cache[k] { return f }
        var base: CTFont? = nil
        for fam0 in k.family.split(separator: ",") {
            let fam = fam0.trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
            if fam == "system-ui" || fam == "-apple-system" || fam == "BlinkMacSystemFont" || fam == "ui-sans-serif" || fam == "sans-serif" || fam == "Segoe UI" || fam == "Pretendard" { break }
            if fam == "monospace" || fam == "ui-monospace" { base = CTFontCreateWithName("Menlo" as CFString, k.size, nil); break }
            if fam == "serif" { base = CTFontCreateWithName("Times New Roman" as CFString, k.size, nil); break }
            let f = CTFontCreateWithName(fam as CFString, k.size, nil)
            if (CTFontCopyFamilyName(f) as String).lowercased() == fam.lowercased() { base = f; break }
        }
        var f = base ?? CTFontCreateUIFontForLanguage(.system, k.size, nil) ?? CTFontCreateWithName("Helvetica" as CFString, k.size, nil)
        var traits: CTFontSymbolicTraits = []
        if k.weight >= 600 { traits.insert(.traitBold) }
        if k.italic { traits.insert(.traitItalic) }
        if !traits.isEmpty, let g = CTFontCreateCopyWithSymbolicTraits(f, k.size, nil, traits, traits) { f = g }
        cache[k] = f
        return f
    }
}

struct CTTextMeasurer: TextMeasurer {
    func width(_ s: String, _ f: FontKey, _ ls: Double) -> Double {
        if s.isEmpty || f.size <= 0 { return 0 }
        let font = UIFonts.font(f)
        let attr = NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        let line = CTLineCreateWithAttributedString(attr)
        return CTLineGetTypographicBounds(line, nil, nil, nil) + ls * Double(s.count)
    }
    func metrics(_ f: FontKey) -> FontMetrics {
        if f.size <= 0 { return FontMetrics(ascent: 0, descent: 0, leading: 0) }
        let font = UIFonts.font(f)
        return FontMetrics(ascent: CTFontGetAscent(font), descent: CTFontGetDescent(font), leading: CTFontGetLeading(font))
    }
}

// MARK: 도우미

extension CSSColor { var cg: CGColor { return CGColor(srgbRed: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: CGFloat(a)) } }

func rrectPath(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: (Double, Double, Double, Double)) -> CGPath {
    var (tl, tr, br, bl) = r
    let s = Swift.min(1, w / Swift.max(1e-9, Swift.max(tl + tr, bl + br)), h / Swift.max(1e-9, Swift.max(tl + bl, tr + br)))
    if s < 1 { tl *= s; tr *= s; br *= s; bl *= s }
    let p = CGMutablePath()
    if tl + tr + br + bl <= 0 { p.addRect(CGRect(x: x, y: y, width: w, height: h)); return p }
    p.move(to: CGPoint(x: x + tl, y: y))
    p.addLine(to: CGPoint(x: x + w - tr, y: y))
    if tr > 0 { p.addArc(center: CGPoint(x: x + w - tr, y: y + tr), radius: tr, startAngle: -Double.pi / 2, endAngle: 0, clockwise: false) }
    p.addLine(to: CGPoint(x: x + w, y: y + h - br))
    if br > 0 { p.addArc(center: CGPoint(x: x + w - br, y: y + h - br), radius: br, startAngle: 0, endAngle: Double.pi / 2, clockwise: false) }
    p.addLine(to: CGPoint(x: x + bl, y: y + h))
    if bl > 0 { p.addArc(center: CGPoint(x: x + bl, y: y + h - bl), radius: bl, startAngle: Double.pi / 2, endAngle: Double.pi, clockwise: false) }
    p.addLine(to: CGPoint(x: x, y: y + tl))
    if tl > 0 { p.addArc(center: CGPoint(x: x + tl, y: y + tl), radius: tl, startAngle: Double.pi, endAngle: Double.pi * 1.5, clockwise: false) }
    p.closeSubpath()
    return p
}
func affine(_ m: Mat) -> CGAffineTransform { return CGAffineTransform(a: m.a, b: m.b, c: m.c, d: m.d, tx: m.tx, ty: m.ty) }

// MARK: 그라디언트

struct GradParsed { var kind: String; var angle: Double; var circle: Bool; var closest: Bool; var cx: String; var cy: String; var rx: String?; var ry: String?; var stops: [(CSSColor, [String])] }

enum GradientParser {
    static func parse(_ s: String) -> GradParsed? {
        guard let o = s.firstIndex(of: "("), s.hasSuffix(")") else { return nil }
        let fn = String(s[..<o]).trimmingCharacters(in: .whitespaces)
        let body = String(s[s.index(after: o)..<s.index(before: s.endIndex)])
        var parts = cssSplit(body, ",")
        var g = GradParsed(kind: fn.contains("conic") ? "conic" : (fn.contains("radial") ? "radial" : "linear"), angle: fn.contains("conic") ? 0 : 180, circle: false, closest: false, cx: "50%", cy: "50%", rx: nil, ry: nil, stops: [])
        if let f = parts.first, CSSColor.parse(cssSplit(f, " ").first ?? "") == nil, !(f.hasPrefix("rgb") || f.hasPrefix("hsl") || f.hasPrefix("var(")) {
            parts.removeFirst()
            let toks = cssSplit(f, " ")
            if g.kind == "conic" {
                // conic-gradient([from <각도>] [at <x> <y>], 색정지점...)
                var i = 0
                while i < toks.count {
                    let t = toks[i]
                    if t == "from", i + 1 < toks.count {
                        let a = toks[i + 1]
                        if a.hasSuffix("deg") { g.angle = Double(a.dropLast(3)) ?? 0 } else if a.hasSuffix("turn") { g.angle = (Double(a.dropLast(4)) ?? 0) * 360 } else if a.hasSuffix("rad") { g.angle = (Double(a.dropLast(3)) ?? 0) * 180 / Double.pi }
                        i += 1
                    } else if t == "at" { if i + 1 < toks.count { g.cx = toks[i + 1] }; if i + 2 < toks.count { g.cy = toks[i + 2] }; i += 2 }
                    i += 1
                }
            } else if g.kind == "linear" {
                if let t = toks.first {
                    if t.hasSuffix("deg") { g.angle = Double(t.dropLast(3)) ?? 180 }
                    else if t.hasSuffix("turn") { g.angle = (Double(t.dropLast(4)) ?? 0.5) * 360 }
                    else if t == "to" {
                        let d = Array(toks.dropFirst())
                        if d == ["top"] { g.angle = 0 } else if d == ["right"] { g.angle = 90 } else if d == ["bottom"] { g.angle = 180 } else if d == ["left"] { g.angle = 270 }
                        else if Set(d) == ["top", "right"] { g.angle = 45 } else if Set(d) == ["bottom", "right"] { g.angle = 135 } else if Set(d) == ["bottom", "left"] { g.angle = 225 } else if Set(d) == ["top", "left"] { g.angle = 315 }
                    }
                }
            } else {
                var i = 0; var sizes: [String] = []
                while i < toks.count {
                    let t = toks[i]
                    if t == "circle" { g.circle = true } else if t == "ellipse" { g.circle = false }
                    else if t == "closest-side" || t == "closest-corner" { g.closest = true }
                    else if t == "farthest-side" || t == "farthest-corner" { g.closest = false }
                    else if t == "at" { if i + 1 < toks.count { g.cx = toks[i + 1] }; if i + 2 < toks.count { g.cy = toks[i + 2] }; i += 2 }
                    else { sizes.append(t) }
                    i += 1
                }
                if sizes.count >= 1 { g.rx = sizes[0] }; if sizes.count >= 2 { g.ry = sizes[1] } else if sizes.count == 1 { g.ry = sizes[0] }
            }
        }
        for p in parts {
            let toks = cssSplit(p, " ")
            guard let first = toks.first, let c = CSSColor.parse(first) ?? (first.lowercased() == "currentcolor" ? CSSColor.black : nil) else { continue }
            g.stops.append((c, Array(toks.dropFirst())))
        }
        return g.stops.count >= 2 ? g : nil
    }
    /// conic 색 정지점: 위치는 각도(deg/turn/rad) 또는 퍼센트이고 한 바퀴(360deg)를 1 로 본 0...1 로 돌려준다
    static func resolveConicStops(_ g: GradParsed) -> [(CSSColor, Double)] {
        func frac(_ p: String) -> Double? {
            if p.hasSuffix("deg") { return Double(p.dropLast(3)).map { $0 / 360 } }
            if p.hasSuffix("turn") { return Double(p.dropLast(4)) }
            if p.hasSuffix("rad") { return Double(p.dropLast(3)).map { $0 / (2 * Double.pi) } }
            if p.hasSuffix("%") { return Double(p.dropLast(1)).map { $0 / 100 } }
            return nil
        }
        var out: [(CSSColor, Double?)] = []
        for (c, pos) in g.stops {
            if pos.isEmpty { out.append((c, nil)) } else { for p in pos { out.append((c, frac(p))) } }
        }
        if out.isEmpty { return [] }
        if out[0].1 == nil { out[0].1 = 0 }
        if out[out.count - 1].1 == nil { out[out.count - 1].1 = 1 }
        var i = 0
        while i < out.count {
            if out[i].1 == nil {
                var j = i; while j < out.count && out[j].1 == nil { j += 1 }
                let a = out[i - 1].1!, b = out[j].1!
                for k in i..<j { out[k].1 = a + (b - a) * Double(k - i + 1) / Double(j - i + 1) }
                i = j
            } else { i += 1 }
        }
        var prev = 0.0
        return out.map { let v = Swift.max(prev, $0.1!); prev = v; return ($0.0, v) }
    }
    /// 색 정지점: (색, 위치 0...1)
    static func resolveStops(_ g: GradParsed, length: Double, ctx: LenCtx) -> [(CSSColor, Double)] {
        var out: [(CSSColor, Double?)] = []
        for (c, pos) in g.stops {
            if pos.isEmpty { out.append((c, nil)) }
            else {
                for p in pos { var cc = ctx; cc.percentBase = length; if let v = CSSLen.parse(p, cc) { out.append((c, length > 0 ? v / length : 0)) } else { out.append((c, nil)) } }
            }
        }
        if out.isEmpty { return [] }
        if out[0].1 == nil { out[0].1 = 0 }
        if out[out.count - 1].1 == nil { out[out.count - 1].1 = 1 }
        // 빈 위치 채우기
        var i = 0
        while i < out.count {
            if out[i].1 == nil {
                var j = i; while j < out.count && out[j].1 == nil { j += 1 }
                let a = out[i - 1].1!, b = out[j].1!
                for k in i..<j { out[k].1 = a + (b - a) * Double(k - i + 1) / Double(j - i + 1) }
                i = j
            } else { i += 1 }
        }
        var prev = 0.0
        return out.map { let v = Swift.max(prev, $0.1!); prev = v; return ($0.0, v) }
    }
}

// MARK: 그리기 실행기

final class UIPainter {
    var ctx: CGContext
    var scale: Double
    var fillVar: [String: String] = [:]
    var groupStack: [OffscreenGroup?] = []
    var groupOff: [Bool] = []
    init(ctx: CGContext, scale: Double) { self.ctx = ctx; self.scale = scale }

    func paint(_ ops: [PaintOp]) {
        for op in ops {
            switch op {
            case .box(let b, let m, _):
                ctx.saveGState(); ctx.concatenate(affine(m)); paintBox(b); ctx.restoreGState()
            case .clipBegin(let n):
                ctx.saveGState(); ctx.concatenate(affine(n.mat)); ctx.addPath(rrectPath(0, 0, n.w, n.h, n.radii)); ctx.clip()
                // 이후 .box 연산은 자체 행렬을 포함하므로 clip 은 장치 좌표에 고정된다
                ctx.concatenate(affine(n.mat).inverted())
            case .clipEnd: ctx.restoreGState()
            case .groupBegin(let b, let m):
                if needsOffscreen(b.style) { groupOff.append(true); beginOffscreen(b, m); continue }
                // opacity 만 있는 그룹: CG 투명 레이어는 크기와 무관하게 프레임당 약 17ms 가 들어, 범위가 제한된 비트맵 그룹으로 처리한다
                if b.style.opacity < 1 || dropShadow(b.style.filterStr) != nil, let lb = groupLayerBounds(b) { groupOff.append(true); beginOffscreen(b, m, local: lb); continue }
                groupOff.append(false)
                ctx.saveGState()
                ctx.setAlpha(CGFloat(b.style.opacity))
                if let ds = dropShadow(b.style.filterStr) { ctx.concatenate(affine(m)); ctx.setShadow(offset: CGSize(width: ds.x, height: -ds.y), blur: CGFloat(ds.blur), color: ds.color.cg); ctx.concatenate(affine(m).inverted()) }
                ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            case .groupEnd:
                if groupOff.popLast() == true { endOffscreen(); continue }
                ctx.endTransparencyLayer(); ctx.restoreGState()
            }
        }
    }
    /// opacity 그룹이 차지하는 영역 (박스 좌표). 자손이 위치 지정/변환이면 범위를 알 수 없어 nil (제한 없음)
    func groupLayerBounds(_ b: Box) -> CGRect? {
        var r = CGRect(x: 0, y: 0, width: b.w, height: b.h)
        var ok = true
        func walk(_ n: Box, _ ox: Double, _ oy: Double) {
            for k in n.kids where !k.isText {
                // fixed 는 뷰포트 기준이라 범위를 알 수 없다. absolute 는 부모가 위치 지정(= 포함 블록)일 때만 부모 기준 좌표로 쓴다. transform 은 여유분으로 흡수한다
                if k.style.position == .fixed || (k.style.position == .absolute && !n.isPositioned && n !== b) { ok = false; return }
                r = r.union(CGRect(x: ox + k.x, y: oy + k.y, width: k.w, height: k.h))
                walk(k, ox + k.x, oy + k.y); if !ok { return }
            }
        }
        walk(b, 0, 0)
        if !ok { return nil }
        // 그림자 여유
        return r.insetBy(dx: -48, dy: -48)
    }
    func dropShadow(_ f: String) -> CSSShadow? {
        guard let r = f.range(of: "drop-shadow(") else { return nil }
        let rest = f[r.upperBound...]; guard let e = rest.lastIndex(of: ")") else { return nil }
        let toks = cssSplit(String(rest[..<e]), " "); var nums: [Double] = []; var col = CSSColor(r: 0, g: 0, b: 0, a: 1)
        for t in toks { if let c = CSSColor.parse(t) { col = c } else if let n = CSSLen.parse(t, LenCtx()) { nums.append(n) } }
        guard nums.count >= 2 else { return nil }
        return CSSShadow(x: nums[0], y: nums[1], blur: nums.count > 2 ? nums[2] : 0, spread: 0, color: col, inset: false)
    }

    // MARK: 박스
    func paintBox(_ b: Box) {
        let s = b.style
        if !s.visibility && b.replaced == nil && b.frags.isEmpty { return }
        let w = b.w, h = b.h
        let rad = (s.radius.tl, s.radius.tr, s.radius.br, s.radius.bl)
        if s.visibility {
            if !s.backdropStr.isEmpty && s.backdropStr != "none" { paintBackdrop(b, rad) }
            // 바깥 그림자
            for sh in s.shadows where !sh.inset && (sh.color.a > 0) {
                ctx.saveGState()
                // 상자 바깥만: 상자 모양을 잘라 낸다
                let big = CGMutablePath(); big.addRect(CGRect(x: -5000, y: -5000, width: w + 10000, height: h + 10000)); big.addPath(rrectPath(0, 0, w, h, rad))
                ctx.addPath(big); ctx.clip(using: .evenOdd)
                ctx.setShadow(offset: CGSize(width: sh.x, height: -sh.y), blur: CGFloat(sh.blur), color: sh.color.cg)
                ctx.setFillColor(CGColor(gray: 0, alpha: 1))
                ctx.addPath(rrectPath(-sh.spread, -sh.spread, w + sh.spread * 2, h + sh.spread * 2, (rad.0 + sh.spread, rad.1 + sh.spread, rad.2 + sh.spread, rad.3 + sh.spread)))
                ctx.fillPath()
                ctx.restoreGState()
            }
            // 배경
            // html/body 배경은 웹에서 캔버스(= 3D 화면) 뒤에 깔린다. 여기서는 3D(MTKView)가 아래층이므로 오버레이가 덮지 않게 건너뛴다
            let isRootBG = b.el?.tag == "html" || b.el?.tag == "body"
            if !isRootBG && (s.bg.a > 0 || !s.bgLayers.isEmpty) {
                ctx.saveGState()
                ctx.addPath(rrectPath(0, 0, w, h, rad)); ctx.clip()
                if s.bgClipText { clipToGlyphs(b.frags.filter { $0.box.style.visibility }) }
                if s.bg.a > 0 { ctx.setFillColor(s.bg.cg); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h)) }
                for layer in s.bgLayers.reversed() { paintBGLayer(layer, b) }
                ctx.restoreGState()
            }
            // 안쪽 그림자
            for sh in s.shadows where sh.inset && sh.color.a > 0 {
                ctx.saveGState()
                ctx.addPath(rrectPath(0, 0, w, h, rad)); ctx.clip()
                let outer = CGMutablePath(); outer.addRect(CGRect(x: -5000, y: -5000, width: w + 10000, height: h + 10000))
                outer.addPath(rrectPath(sh.x + sh.spread, sh.y + sh.spread, w - sh.spread * 2, h - sh.spread * 2, rad))
                ctx.setShadow(offset: CGSize(width: sh.x, height: -sh.y), blur: CGFloat(sh.blur), color: sh.color.cg)
                ctx.setFillColor(sh.color.cg); ctx.addPath(outer); ctx.fillPath(using: .evenOdd)
                ctx.restoreGState()
            }
            paintBorders(b, rad)
            if s.outline.w > 0 {
                ctx.saveGState()
                let o = s.outlineOffset + s.outline.w / 2
                ctx.setStrokeColor(s.outline.color.cg); ctx.setLineWidth(CGFloat(s.outline.w))
                ctx.addPath(rrectPath(-o, -o, w + o * 2, h + o * 2, (rad.0 + o, rad.1 + o, rad.2 + o, rad.3 + o)))
                if s.outline.style == "dashed" { ctx.setLineDash(phase: 0, lengths: [CGFloat(s.outline.w * 3), CGFloat(s.outline.w * 2)]) }
                ctx.strokePath(); ctx.restoreGState()
            }
        }
        // 인라인 요소 조각 (배경/테두리)
        for pc in b.pieces { paintPiece(pc) }
        // 목록 표시
        if s.display == .listItem && !s.listStyleNone && s.visibility { paintMarker(b) }
        // 내용
        if let r = b.replaced { paintReplaced(b, r) }
        if s.visibility { for f in b.frags { paintFrag(f) } }
    }

    func paintPiece(_ pc: InlinePiece) {
        let s = pc.box.style
        let w = pc.x1 - pc.x0, h = pc.y1 - pc.y0
        ctx.saveGState(); ctx.translateBy(x: CGFloat(pc.x0), y: CGFloat(pc.y0))
        let rad = (s.radius.tl, s.radius.tr, s.radius.br, s.radius.bl)
        if s.bgClipText {
            // background-clip:text: 이 인라인 요소에 속한 글자 모양으로만 배경을 칠한다 (조각 좌표는 부모 블록 기준)
            ctx.saveGState(); ctx.translateBy(x: CGFloat(-pc.x0), y: CGFloat(-pc.y0))
            var owned: [TextFrag] = []
            if let host = hostBlock(of: pc.box) {
                owned = host.frags.filter { f in
                    var n: Box? = f.box; while let c = n, c !== host { if c === pc.box { return f.x >= pc.x0 - 0.5 && f.x < pc.x1 + 0.5 && f.y >= pc.y0 - 0.5 && f.y < pc.y1 + 0.5 }; n = c.parent }
                    return false
                }
            }
            clipToGlyphs(owned)
            ctx.translateBy(x: CGFloat(pc.x0), y: CGFloat(pc.y0))
            if s.bg.a > 0 { ctx.setFillColor(s.bg.cg); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h)) }
            for layer in s.bgLayers.reversed() { paintBGLayer(layer, pc.box, w: w, h: h) }
            ctx.restoreGState()
        } else if s.bg.a > 0 { ctx.setFillColor(s.bg.cg); ctx.addPath(rrectPath(0, 0, w, h, rad)); ctx.fillPath() }
        if s.border.t.w > 0 || s.border.l.w > 0 {
            ctx.setStrokeColor(s.border.t.color.cg); ctx.setLineWidth(CGFloat(s.border.t.w))
            ctx.addPath(rrectPath(s.border.t.w / 2, s.border.t.w / 2, w - s.border.t.w, h - s.border.t.w, rad)); ctx.strokePath()
        }
        ctx.restoreGState()
    }

    func paintMarker(_ b: Box) {
        let s = b.style
        let m = fontMetrics(s); let cy = (b.baseline ?? (b.style.padding.t + m.ascent)) - m.ascent * 0.35
        let isOl = b.parent?.el?.tag == "ol"
        if isOl {
            let t = "\(b.listIndex). "; let tw = textWidth(t, s)
            drawText(t, x: -tw, baseline: b.baseline ?? (s.padding.t + m.ascent), st: s)
        } else {
            ctx.setFillColor(s.color.cg); let r = s.fontSize * 0.14
            ctx.fillEllipse(in: CGRect(x: -s.fontSize * 0.7, y: cy - r, width: r * 2, height: r * 2))
        }
    }

    // MARK: 테두리
    func paintBorders(_ b: Box, _ rad: (Double, Double, Double, Double)) {
        let s = b.style, w = b.w, h = b.h
        let bt = s.border.t, br = s.border.r, bb = s.border.b, bl = s.border.l
        if bt.w <= 0 && br.w <= 0 && bb.w <= 0 && bl.w <= 0 { return }
        let uniform = bt.w == br.w && br.w == bb.w && bb.w == bl.w && bt.color == br.color && br.color == bb.color && bb.color == bl.color && bt.style == br.style && br.style == bb.style && bb.style == bl.style
        let outer = rrectPath(0, 0, w, h, rad)
        let inner = rrectPath(bl.w, bt.w, Swift.max(0, w - bl.w - br.w), Swift.max(0, h - bt.w - bb.w), (Swift.max(0, rad.0 - Swift.max(bl.w, bt.w)), Swift.max(0, rad.1 - Swift.max(br.w, bt.w)), Swift.max(0, rad.2 - Swift.max(br.w, bb.w)), Swift.max(0, rad.3 - Swift.max(bl.w, bb.w))))
        if uniform && (bt.style == "dashed" || bt.style == "dotted") {
            ctx.saveGState(); ctx.addPath(outer); ctx.clip()
            ctx.setStrokeColor(bt.color.cg); ctx.setLineWidth(CGFloat(bt.w * 2))
            ctx.setLineDash(phase: 0, lengths: bt.style == "dotted" ? [CGFloat(bt.w), CGFloat(bt.w)] : [CGFloat(bt.w * 3), CGFloat(bt.w * 2)])
            ctx.addPath(rrectPath(0, 0, w, h, rad)); ctx.strokePath(); ctx.restoreGState(); return
        }
        let ring = CGMutablePath(); ring.addPath(outer); ring.addPath(inner)
        if uniform {
            ctx.saveGState(); ctx.setFillColor(bt.color.cg); ctx.addPath(ring); ctx.fillPath(using: .evenOdd); ctx.restoreGState(); return
        }
        // 변마다 사다리꼴 영역으로 잘라 칠함
        func side(_ bs: BorderSide, _ poly: [CGPoint]) {
            if bs.w <= 0 { return }
            ctx.saveGState(); ctx.addLines(between: poly); ctx.closePath(); ctx.clip()
            ctx.setFillColor(bs.color.cg); ctx.addPath(ring); ctx.fillPath(using: .evenOdd); ctx.restoreGState()
        }
        let iw = bl.w, ih = bt.w, ir = br.w, ib = bb.w
        side(bt, [CGPoint(x: 0, y: 0), CGPoint(x: w, y: 0), CGPoint(x: w - ir, y: ih), CGPoint(x: iw, y: ih)])
        side(br, [CGPoint(x: w, y: 0), CGPoint(x: w, y: h), CGPoint(x: w - ir, y: h - ib), CGPoint(x: w - ir, y: ih)])
        side(bb, [CGPoint(x: w, y: h), CGPoint(x: 0, y: h), CGPoint(x: iw, y: h - ib), CGPoint(x: w - ir, y: h - ib)])
        side(bl, [CGPoint(x: 0, y: h), CGPoint(x: 0, y: 0), CGPoint(x: iw, y: ih), CGPoint(x: iw, y: h - ib)])
    }

    // MARK: 배경 레이어
    func paintBGLayer(_ l: BGLayer, _ b: Box, w ow: Double? = nil, h oh: Double? = nil) {
        let w = ow ?? b.w, h = oh ?? b.h
        let g = GradientParser.parse(l.image)
        var uimg: UIImg? = nil
        if g == nil { uimg = UIImg.load(l.image); if uimg == nil { return } }
        // 타일 크기
        var tw = w, th = h
        let sz = cssSplit(l.size, " ")
        if let im = uimg {
            let iw = im.w > 0 ? im.w : w, ih = im.h > 0 ? im.h : h
            tw = iw; th = ih
            if sz.first == "contain" || sz.first == "cover" {
                let k = sz.first == "contain" ? Swift.min(w / iw, h / ih) : Swift.max(w / iw, h / ih)
                tw = iw * k; th = ih * k
            } else if sz.count >= 1, sz[0] != "auto" {
                var c = b.style.ctx; c.percentBase = w; if let v = CSSLen.parse(sz[0], c) { tw = v; th = sz.count >= 2 && sz[1] != "auto" ? th : ih * (v / iw) }
                if sz.count >= 2, sz[1] != "auto" { c.percentBase = h; if let v = CSSLen.parse(sz[1], c) { th = v } }
            } else if sz.count >= 2, sz[1] != "auto" { var c = b.style.ctx; c.percentBase = h; if let v = CSSLen.parse(sz[1], c) { th = v; tw = iw * (v / ih) } }
        } else {
        if sz.count >= 1, sz[0] != "auto", sz[0] != "cover", sz[0] != "contain" { var c = b.style.ctx; c.percentBase = w; if let v = CSSLen.parse(sz[0], c) { tw = v } }
        if sz.count >= 2, sz[1] != "auto" { var c = b.style.ctx; c.percentBase = h; if let v = CSSLen.parse(sz[1], c) { th = v } }
        else if sz.count == 1, sz[0] != "auto", sz[0] != "cover", sz[0] != "contain" { th = h }
        }
        // 위치
        let ps = cssSplit(l.pos, " ")
        func pos(_ t: String?, _ free: Double) -> Double {
            guard let t = t else { return 0 }
            switch t { case "left", "top": return 0; case "right", "bottom": return free; case "center": return free / 2
            default: var c = b.style.ctx; c.percentBase = free; return CSSLen.parse(t, c) ?? 0 }
        }
        let px = pos(ps.first, w - tw), py = pos(ps.count > 1 ? ps[1] : (ps.first == "center" ? "center" : "0%"), h - th)
        let repX = l.repeat_ != "no-repeat" && l.repeat_ != "repeat-y", repY = l.repeat_ != "no-repeat" && l.repeat_ != "repeat-x"
        var x0 = px, y0 = py
        if repX && tw > 0 { while x0 > 0 { x0 -= tw } }
        if repY && th > 0 { while y0 > 0 { y0 -= th } }
        var x = x0
        var guardN = 0
        while x < w && guardN < 4000 {
            var y = y0
            while y < h && guardN < 4000 {
                if let g = g { drawGradientTile(g, x, y, tw, th, b) } else if let im = uimg { drawImage(im, in: CGRect(x: x, y: y, width: tw, height: th)) }
                guardN += 1
                if !repY || th <= 0 { break }; y += th
            }
            if !repX || tw <= 0 { break }; x += tw
        }
    }
    /// conic-gradient: 위쪽(0deg)에서 시계 방향으로 도는 각도에 따라 색을 칠한다. 사전곱 알파 공간에서 보간(CSS 규칙)
    func drawConicTile(_ g: GradParsed, _ w: Double, _ h: Double, _ b: Box) {
        let stops = GradientParser.resolveConicStops(g)
        guard stops.count >= 2, w > 0, h > 0 else { return }
        var c = b.style.ctx
        c.percentBase = w; let cx = CSSLen.parse(g.cx, c) ?? w / 2
        c.percentBase = h; let cy = CSSLen.parse(g.cy, c) ?? h / 2
        // 색 표 (한 바퀴를 N 칸으로)
        let N = 720
        var lut = [(Double, Double, Double, Double)](repeating: (0, 0, 0, 0), count: N + 1)
        for i in 0...N {
            let t = Double(i) / Double(N)
            var a = stops[0], bb = stops[stops.count - 1]
            if t <= stops[0].1 { bb = stops[0] } else if t >= stops[stops.count - 1].1 { a = stops[stops.count - 1] }
            else { for k in 0..<(stops.count - 1) where t >= stops[k].1 && t <= stops[k + 1].1 { a = stops[k]; bb = stops[k + 1]; break } }
            let span = bb.1 - a.1, u = span > 1e-9 && !(t <= stops[0].1) && !(t >= stops[stops.count - 1].1) ? (t - a.1) / span : 0
            let ca = a.0, cb = bb.0
            let pa = (ca.r * ca.a, ca.g * ca.a, ca.b * ca.a, ca.a), pb = (cb.r * cb.a, cb.g * cb.a, cb.b * cb.a, cb.a)
            lut[i] = (pa.0 + (pb.0 - pa.0) * u, pa.1 + (pb.1 - pa.1) * u, pa.2 + (pb.2 - pa.2) * u, pa.3 + (pb.3 - pa.3) * u)
        }
        // 비트맵 (장치 해상도, 너무 크면 제한)
        let k = Swift.min(Swift.max(1, scale), 4)
        let pw = Swift.max(1, Swift.min(1024, Int((w * k).rounded(.up)))), ph = Swift.max(1, Swift.min(1024, Int((h * k).rounded(.up))))
        var px = [UInt8](repeating: 0, count: pw * ph * 4)
        let from = g.angle * Double.pi / 180
        for y in 0..<ph {
            let dy = (Double(y) + 0.5) / Double(ph) * h - cy
            for x in 0..<pw {
                let dx = (Double(x) + 0.5) / Double(pw) * w - cx
                var th = atan2(dx, -dy) - from           // 위쪽 기준 시계 방향
                th = th.truncatingRemainder(dividingBy: 2 * Double.pi); if th < 0 { th += 2 * Double.pi }
                let v = lut[Swift.min(N, Int(th / (2 * Double.pi) * Double(N) + 0.5))]
                let o = (y * pw + x) * 4
                px[o] = UInt8(Swift.max(0, Swift.min(255, (v.0 * 255).rounded()))); px[o + 1] = UInt8(Swift.max(0, Swift.min(255, (v.1 * 255).rounded())))
                px[o + 2] = UInt8(Swift.max(0, Swift.min(255, (v.2 * 255).rounded()))); px[o + 3] = UInt8(Swift.max(0, Swift.min(255, (v.3 * 255).rounded())))
            }
        }
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        px.withUnsafeMutableBytes { raw in
            guard let bc = CGContext(data: raw.baseAddress, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: pw * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
                  let img = bc.makeImage() else { return }
            // 이 컨텍스트는 위가 y=0 이라 CGContext 의 뒤집힌 좌표계에 맞춰 위아래를 한 번 뒤집어 그린다
            ctx.saveGState(); ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)
            ctx.interpolationQuality = .high
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h)); ctx.restoreGState()
        }
    }
    func drawGradientTile(_ g: GradParsed, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ b: Box) {
        ctx.saveGState()
        ctx.clip(to: CGRect(x: x, y: y, width: w, height: h))
        ctx.translateBy(x: CGFloat(x), y: CGFloat(y))
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        if g.kind == "conic" {
            drawConicTile(g, w, h, b)
        } else if g.kind == "linear" {
            let a = g.angle * Double.pi / 180
            let sx = sin(a), sy = -cos(a)
            let len = abs(w * sx) + abs(h * sy)
            let cx = w / 2, cy = h / 2
            let stops = GradientParser.resolveStops(g, length: len, ctx: b.style.ctx)
            guard let grad = CGGradient(colorSpace: cs, colorComponents: stops.flatMap { [CGFloat($0.0.r), CGFloat($0.0.g), CGFloat($0.0.b), CGFloat($0.0.a)] }, locations: stops.map { CGFloat($0.1) }, count: stops.count) else { ctx.restoreGState(); return }
            let p0 = CGPoint(x: cx - sx * len / 2, y: cy - sy * len / 2), p1 = CGPoint(x: cx + sx * len / 2, y: cy + sy * len / 2)
            ctx.drawLinearGradient(grad, start: p0, end: p1, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        } else {
            var c = b.style.ctx
            func at(_ t: String, _ total: Double) -> Double { c.percentBase = total; return CSSLen.parse(t, c) ?? total / 2 }
            let cx = at(g.cx, w), cy = at(g.cy, h)
            var rx: Double, ry: Double
            if let a = g.rx { c.percentBase = w; rx = CSSLen.parse(a, c) ?? w / 2; c.percentBase = h; ry = CSSLen.parse(g.ry ?? a, c) ?? h / 2 }
            else if g.closest { rx = Swift.min(cx, w - cx, cy, h - cy); ry = rx; if !g.circle { rx = Swift.min(cx, w - cx); ry = Swift.min(cy, h - cy) } }
            else { let dx = Swift.max(cx, w - cx), dy = Swift.max(cy, h - cy); if g.circle { rx = hypot(dx, dy); ry = rx } else { rx = dx * 2.0.squareRoot(); ry = dy * 2.0.squareRoot() } }
            if g.closest && g.circle { let r = Swift.min(cx, w - cx, cy, h - cy); rx = r; ry = r }
            let stops = GradientParser.resolveStops(g, length: rx, ctx: b.style.ctx)
            guard rx > 0, ry > 0, let grad = CGGradient(colorSpace: cs, colorComponents: stops.flatMap { [CGFloat($0.0.r), CGFloat($0.0.g), CGFloat($0.0.b), CGFloat($0.0.a)] }, locations: stops.map { CGFloat($0.1) }, count: stops.count) else { ctx.restoreGState(); return }
            ctx.translateBy(x: CGFloat(cx), y: CGFloat(cy)); ctx.scaleBy(x: 1, y: CGFloat(ry / rx))
            ctx.drawRadialGradient(grad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: CGFloat(rx), options: [.drawsAfterEndLocation])
        }
        ctx.restoreGState()
    }

    // MARK: 글자
    /// 인라인 상자의 조각을 가진 가장 가까운 조상 블록
    func hostBlock(of b: Box) -> Box? {
        var n = b.parent
        while let c = n { if c.isBlockLevel || c.isAtomicInline || c.parent == nil { return c }; n = c.parent }
        return nil
    }
    /// 글자 윤곽을 현재 클립에 교차시킨다 (background-clip:text). 조각 좌표는 현재 좌표계 기준
    func clipToGlyphs(_ frags: [TextFrag]) {
        let path = CGMutablePath()
        for f in frags where !f.text.isEmpty && f.box.style.fontSize > 0 {
            let st = f.box.style
            let font = UIFonts.font(FontKey(family: st.fontFamily, size: st.fontSize, weight: st.fontWeight, italic: st.fontItalic))
            var attrs: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): font]
            if st.letterSpacing != 0 { attrs[NSAttributedString.Key(kCTKernAttributeName as String)] = st.letterSpacing }
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: f.text, attributes: attrs))
            for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
                let n = CTRunGetGlyphCount(run); if n == 0 { continue }
                var glyphs = [CGGlyph](repeating: 0, count: n), pos = [CGPoint](repeating: .zero, count: n)
                CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs); CTRunGetPositions(run, CFRange(location: 0, length: n), &pos)
                let attr = CTRunGetAttributes(run) as NSDictionary
                let rf = (attr[kCTFontAttributeName as String] as! CTFont?) ?? font
                for i in 0..<n {
                    guard let gp = CTFontCreatePathForGlyph(rf, glyphs[i], nil) else { continue }
                    // 글리프는 y 위쪽, 컨텍스트는 y 아래쪽이므로 뒤집어 기준선에 놓는다
                    path.addPath(gp, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: CGFloat(f.x) + pos[i].x, ty: CGFloat(f.baseline)))
                }
            }
        }
        if path.isEmpty { ctx.clip(to: .zero) } else { ctx.addPath(path); ctx.clip() }
    }
    func drawText(_ text: String, x: Double, baseline: Double, st: Style) {
        if text.isEmpty || st.fontSize <= 0 { return }
        let font = UIFonts.font(FontKey(family: st.fontFamily, size: st.fontSize, weight: st.fontWeight, italic: st.fontItalic))
        var attrs: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): font, NSAttributedString.Key(kCTForegroundColorAttributeName as String): st.color.cg]
        if st.letterSpacing != 0 { attrs[NSAttributedString.Key(kCTKernAttributeName as String)] = st.letterSpacing }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
        ctx.saveGState()
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        for sh in st.textShadows { ctx.setShadow(offset: CGSize(width: sh.x, height: -sh.y), blur: CGFloat(sh.blur), color: sh.color.cg) }
        ctx.textPosition = CGPoint(x: x, y: baseline)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
        if st.textDecoUnderline {
            let tw = textWidth(text, st)
            ctx.setStrokeColor(st.color.cg); ctx.setLineWidth(Swift.max(1, st.fontSize / 14))
            ctx.move(to: CGPoint(x: x, y: baseline + st.fontSize * 0.12)); ctx.addLine(to: CGPoint(x: x + tw, y: baseline + st.fontSize * 0.12)); ctx.strokePath()
        }
    }
    func paintFrag(_ f: TextFrag) {
        let st = f.box.style
        if !st.visibility { return }
        drawText(f.text, x: f.x, baseline: f.baseline, st: st)
    }
}
#endif
