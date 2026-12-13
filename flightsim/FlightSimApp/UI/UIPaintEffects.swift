// mask / filter / backdrop-filter / url() 이미지 (SVG data URL, PNG·JPEG data URL).
// 마스크·필터가 있는 상자는 따로 비트맵에 그린 뒤 알파를 곱하거나 필터를 걸어 본 화면에 합친다.
#if canImport(CoreGraphics) && canImport(CoreText)
import Foundation
import CoreGraphics
#if canImport(CoreImage)
import CoreImage
#endif
#if canImport(ImageIO)
import ImageIO
#endif

// MARK: url() 이미지

final class UIImg {
    enum Kind { case svg(El), bitmap(CGImage) }
    let kind: Kind; let w: Double, h: Double
    init(kind: Kind, w: Double, h: Double) { self.kind = kind; self.w = w; self.h = h }
    static var cache: [String: UIImg?] = [:]
    static func load(_ css: String) -> UIImg? {
        let t = css.trimmingCharacters(in: .whitespaces)
        if let c = cache[t] { return c }
        var out: UIImg? = nil
        if t.hasPrefix("url("), t.hasSuffix(")") {
            var u = String(t.dropFirst(4).dropLast()).trimmingCharacters(in: .whitespaces)
            if (u.hasPrefix("\"") && u.hasSuffix("\"")) || (u.hasPrefix("'") && u.hasSuffix("'")) { u = String(u.dropFirst().dropLast()) }
            out = fromURL(u)
        }
        cache[t] = out; return out
    }
    static func fromURL(_ u: String) -> UIImg? {
        guard u.hasPrefix("data:"), let comma = u.firstIndex(of: ",") else { return nil }
        let head = String(u[u.index(u.startIndex, offsetBy: 5)..<comma]); let body = String(u[u.index(after: comma)...])
        var data: Data? = nil; var text: String? = nil
        if head.hasSuffix(";base64") { data = Data(base64Encoded: body) ; if head.hasPrefix("image/svg+xml"), let d = data { text = String(data: d, encoding: .utf8) } }
        else { text = body.removingPercentEncoding ?? body; data = text?.data(using: .utf8) }
        if head.hasPrefix("image/svg+xml") {
            guard let s = text else { return nil }
            for e in HTMLParser.parse(s) where e.tag == "svg" {
                var w = 0.0, h = 0.0
                if let v = e.attrs["viewBox"] { let p = v.split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }; if p.count == 4 { w = p[2]; h = p[3] } }
                if let a = e.attrs["width"], let d = Double(a.replacingOccurrences(of: "px", with: "")) { w = d }
                if let a = e.attrs["height"], let d = Double(a.replacingOccurrences(of: "px", with: "")) { h = d }
                return UIImg(kind: .svg(e), w: w, h: h)
            }
            return nil
        }
        #if canImport(ImageIO)
        if let d = data, let src = CGImageSourceCreateWithData(d as CFData, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) {
            return UIImg(kind: .bitmap(img), w: Double(img.width), h: Double(img.height))
        }
        #endif
        return nil
    }
}

struct FilterOps {
    var blur = 0.0, brightness = 1.0, saturate = 1.0, contrast = 1.0
    var isIdentity: Bool { return blur == 0 && brightness == 1 && saturate == 1 && contrast == 1 }
    static func parse(_ s: String) -> FilterOps {
        var f = FilterOps()
        var i = s.startIndex
        while i < s.endIndex {
            guard let o = s[i...].firstIndex(of: "("), let c = s[o...].firstIndex(of: ")") else { break }
            let name = s[i..<o].trimmingCharacters(in: .whitespaces)
            let arg = s[s.index(after: o)..<c].trimmingCharacters(in: .whitespaces)
            func pct() -> Double? { if arg.hasSuffix("%") { return (Double(arg.dropLast()) ?? 100) / 100 }; return Double(arg) }
            switch name {
            case "blur": f.blur = Double(arg.replacingOccurrences(of: "px", with: "")) ?? 0
            case "brightness": if let v = pct() { f.brightness = v }
            case "saturate": if let v = pct() { f.saturate = v }
            case "contrast": if let v = pct() { f.contrast = v }
            default: break
            }
            i = s.index(after: c)
        }
        return f
    }
    /// 이미지에 필터를 건다 (CoreImage). 사용할 수 없으면 원본 그대로.
    /// scale < 1 이면 줄인 크기에서 블러한 뒤 줄인 크기 그대로 돌려준다 (호출한 쪽이 원래 영역에 늘려 그린다). 블러는 부드러워서 차이가 거의 없다
    func apply(_ img: CGImage, sigmaPx: Double, extent: CGRect, scale: Double = 1) -> CGImage {
        #if canImport(CoreImage)
        var ci = CIImage(cgImage: img)
        var sigmaPx = sigmaPx, extent = extent
        if scale < 1 { ci = ci.transformed(by: CGAffineTransform(scaleX: CGFloat(scale), y: CGFloat(scale))); sigmaPx *= scale; extent = extent.applying(CGAffineTransform(scaleX: CGFloat(scale), y: CGFloat(scale))) }
        let orig = ci.extent
        if sigmaPx > 0 { ci = ci.clampedToExtent(); if let f = CIFilter(name: "CIGaussianBlur") { f.setValue(ci, forKey: kCIInputImageKey); f.setValue(sigmaPx, forKey: kCIInputRadiusKey); if let o = f.outputImage { ci = o } } }
        if saturate != 1 || brightness != 1 || contrast != 1 {
            if let f = CIFilter(name: "CIColorControls") {
                f.setValue(ci, forKey: kCIInputImageKey); f.setValue(saturate, forKey: kCIInputSaturationKey); f.setValue(contrast, forKey: kCIInputContrastKey)
                if let o = f.outputImage { ci = o }
            }
            if brightness != 1, let f = CIFilter(name: "CIColorMatrix") {
                f.setValue(ci, forKey: kCIInputImageKey)
                f.setValue(CIVector(x: CGFloat(brightness), y: 0, z: 0, w: 0), forKey: "inputRVector")
                f.setValue(CIVector(x: 0, y: CGFloat(brightness), z: 0, w: 0), forKey: "inputGVector")
                f.setValue(CIVector(x: 0, y: 0, z: CGFloat(brightness), w: 0), forKey: "inputBVector")
                if let o = f.outputImage { ci = o }
            }
        }
        let rect = extent.isEmpty ? orig : extent
        if let out = UIPainter.ciContext.createCGImage(ci, from: rect) { return out }
        #endif
        return img
    }
}

extension UIPainter {
    #if canImport(CoreImage)
    static let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    #endif

    // MARK: SVG 그리기 (inline svg 와 url() 이미지 공용)
    func paintSVGTree(_ e: El, in r: CGRect, fill: String, stroke: String, strokeW: Double, color: CSSColor) {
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
        var root = SVGPaint(); root.fill = fill; root.stroke = stroke; root.strokeW = strokeW; root.color = color
        for k in e.kids where !k.isText { drawSVG(k, root) }
        ctx.restoreGState()
    }
    func drawImage(_ im: UIImg, in r: CGRect) {
        switch im.kind {
        case .svg(let e): paintSVGTree(e, in: r, fill: "black", stroke: "none", strokeW: 1, color: CSSColor.black)
        case .bitmap(let img):
            ctx.saveGState(); ctx.translateBy(x: r.minX, y: r.maxY); ctx.scaleBy(x: 1, y: -1)
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: r.width, height: r.height)); ctx.restoreGState()
        }
    }

    // MARK: mask 문자열 -> 배경 레이어
    static func parseMask(_ s: String) -> BGLayer? {
        let str = s.trimmingCharacters(in: .whitespaces)
        if str.isEmpty || str == "none" { return nil }
        var img = "none", rep = "repeat"; var pos: [String] = [], size: [String] = []; var inSize = false
        for t0 in cssSplit(str, " ") {
            var toks: [String] = [t0]
            if !t0.hasPrefix("url(") && !t0.contains("(") && t0.contains("/") && t0 != "/" { toks = t0.components(separatedBy: "/").flatMap { [$0, "/"] }.dropLast().filter { !$0.isEmpty } }
            for t in toks {
                if t == "/" { inSize = true; continue }
                if t.hasPrefix("url(") || t.contains("gradient(") { img = t; continue }
                if t == "repeat" || t == "no-repeat" || t == "repeat-x" || t == "repeat-y" || t == "space" || t == "round" { rep = t; continue }
                if inSize { size.append(t) } else { pos.append(t) }
            }
        }
        if img == "none" { return nil }
        return BGLayer(image: img, pos: pos.isEmpty ? "0% 0%" : pos.joined(separator: " "), size: size.isEmpty ? "auto" : size.joined(separator: " "), repeat_: rep)
    }

    // MARK: 비트맵 그룹 (mask / filter)
    func needsOffscreen(_ s: Style) -> Bool {
        if !s.maskStr.isEmpty && s.maskStr != "none" { return true }
        let f = FilterOps.parse(s.filterStr); return !f.isIdentity
    }
    func beginOffscreen(_ b: Box, _ m: Mat, local: CGRect? = nil) {
        let t0 = ctx.ctm
        let full = affine(m).concatenating(t0)
        let f = FilterOps.parse(b.style.filterStr)
        let margin = f.blur * 3 * Double(t0.a.magnitude)
        let r = (local ?? CGRect(x: 0, y: 0, width: b.w, height: b.h)).applying(full).insetBy(dx: -margin, dy: -margin).integral
        let bounds = CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height)
        var rr = r.intersection(bounds)
        if rr.isNull || rr.width < 1 || rr.height < 1 { rr = CGRect(x: 0, y: 0, width: 1, height: 1) }
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let bi = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let off = CGContext(data: nil, width: Int(rr.width), height: Int(rr.height), bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: bi) else { groupStack.append(nil); return }
        off.concatenate(t0.concatenating(CGAffineTransform(translationX: -rr.minX, y: -rr.minY)))
        groupStack.append(OffscreenGroup(parent: ctx, rect: rr, t0: t0, box: b, m: m, ow: Int(rr.width), oh: Int(rr.height)))
        ctx = off
    }
    func endOffscreen() {
        guard let g = groupStack.popLast() else { return }
        guard let g = g else { return }
        let off = ctx
        // 마스크: 같은 크기의 빈 비트맵에 마스크 이미지를 그린 뒤 destinationIn 으로 곱한다
        if let ml = UIPainter.parseMask(g.box.style.maskStr) {
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let bi = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            if let mc = CGContext(data: nil, width: g.ow, height: g.oh, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: bi) {
                mc.concatenate(g.t0.concatenating(CGAffineTransform(translationX: -g.rect.minX, y: -g.rect.minY)))
                ctx = mc
                ctx.concatenate(affine(g.m))
                paintBGLayer(ml, g.box)
                ctx = off
                if let mimg = mc.makeImage() {
                    off.saveGState(); off.setBlendMode(.destinationIn)
                    off.concatenate(off.ctm.inverted())
                    off.draw(mimg, in: CGRect(x: 0, y: 0, width: g.ow, height: g.oh))
                    off.restoreGState()
                }
            }
        }
        guard var img = off.makeImage() else { ctx = g.parent; return }
        let f = FilterOps.parse(g.box.style.filterStr)
        if !f.isIdentity { img = f.apply(img, sigmaPx: f.blur * Double(g.t0.a.magnitude), extent: CGRect(x: 0, y: 0, width: g.ow, height: g.oh)) }
        ctx = g.parent
        ctx.saveGState()
        ctx.setAlpha(CGFloat(g.box.style.opacity))
        if let ds = dropShadow(g.box.style.filterStr) { ctx.concatenate(affine(g.m)); ctx.setShadow(offset: CGSize(width: ds.x, height: -ds.y), blur: CGFloat(ds.blur), color: ds.color.cg); ctx.concatenate(affine(g.m).inverted()) }
        ctx.concatenate(g.t0.inverted())
        ctx.draw(img, in: CGRect(x: g.rect.minX, y: g.rect.minY, width: CGFloat(g.ow), height: CGFloat(g.oh)))
        ctx.restoreGState()
    }

    // MARK: backdrop-filter
    func paintBackdrop(_ b: Box, _ rad: (Double, Double, Double, Double)) {
        if ProcessInfo.processInfo.environment["FS_NOBACKDROP"] != nil { return } // TEMP-NOBACKDROP
        let f = FilterOps.parse(b.style.backdropStr)
        if f.isIdentity { return }
        let t = ctx.ctm
        let sigma = f.blur * Double(t.a.magnitude)
        let dev = CGRect(x: 0, y: 0, width: b.w, height: b.h).applying(t).integral
        let bounds = CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height)
        let r = dev.intersection(bounds)
        if r.isNull || r.width < 1 || r.height < 1 { return }
        let m = Swift.max(0, ceil(sigma * 3))
        let ext = r.insetBy(dx: -m, dy: -m).intersection(bounds)
        // CGImage 의 y 는 위에서부터
        func flip(_ q: CGRect) -> CGRect { return CGRect(x: q.minX, y: CGFloat(ctx.height) - q.maxY, width: q.width, height: q.height) }
        guard let snap = ctx.makeImage() else { return }
        guard let crop = snap.cropping(to: flip(ext)) else { return }
        let inner = CGRect(x: r.minX - ext.minX, y: r.minY - ext.minY, width: r.width, height: r.height)
        let out = f.apply(crop, sigmaPx: sigma, extent: inner, scale: sigma >= 8 ? 0.25 : 1)
        ctx.saveGState()
        ctx.addPath(rrectPath(0, 0, b.w, b.h, rad)); ctx.clip()
        ctx.concatenate(t.inverted())
        ctx.interpolationQuality = .high
        ctx.draw(out, in: r)
        ctx.restoreGState()
    }
}

struct OffscreenGroup { var parent: CGContext; var rect: CGRect; var t0: CGAffineTransform; var box: Box; var m: Mat; var ow: Int; var oh: Int }
#endif
