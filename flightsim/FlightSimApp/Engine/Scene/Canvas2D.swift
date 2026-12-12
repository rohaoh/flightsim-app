// HTML Canvas 2D 컨텍스트 대응 (포터블 명령 기록 + 플랫폼 백엔드)
// CoreGraphics 백엔드는 Platform/Canvas2DCG.swift 에 있고, 이 파일은 상태·API 만 정의한다.
import Foundation

enum CanvasStyle {
    case color(Color, Double)         // r,g,b + alpha
    case linearGradient(CanvasGradient)
    case radialGradient(CanvasGradient)
    case pattern(Canvas2D)
}
final class CanvasGradient {
    var x0: Double, y0: Double, r0: Double, x1: Double, y1: Double, r1: Double
    var radial: Bool
    var stops: [(Double, Color, Double)] = []
    init(linear x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) { self.x0 = x0; self.y0 = y0; self.x1 = x1; self.y1 = y1; r0 = 0; r1 = 0; radial = false }
    init(radial x0: Double, _ y0: Double, _ r0: Double, _ x1: Double, _ y1: Double, _ r1: Double) { self.x0 = x0; self.y0 = y0; self.r0 = r0; self.x1 = x1; self.y1 = y1; self.r1 = r1; radial = true }
    func addColorStop(_ o: Double, _ css: String) { let (c, a) = parseCSSColor(css); stops.append((o, c, a)) }
}

/// "rgba(1,2,3,.5)", "#abc", "red" 등 CSS 색 -> (Color, alpha)
func parseCSSColor(_ css: String) -> (Color, Double) {
    let s = css.trimmingCharacters(in: .whitespaces).lowercased()
    if s.hasPrefix("rgba") || s.hasPrefix("rgb") {
        let inner = s.drop(while: { $0 != "(" }).dropFirst().prefix(while: { $0 != ")" })
        let parts = inner.split(whereSeparator: { $0 == "," || $0 == " " || $0 == "/" }).map { String($0) }
        let nums = parts.map { p -> Double in p.hasSuffix("%") ? parseFloat(p) / 100 * 255 : parseFloat(p) }
        if nums.count >= 3 {
            var a = 1.0
            if parts.count >= 4 { a = parts[3].hasSuffix("%") ? parseFloat(parts[3]) / 100 : parseFloat(parts[3]) }
            return (Color(nums[0] / 255, nums[1] / 255, nums[2] / 255), a)
        }
    }
    if s.hasPrefix("hsla") || s.hasPrefix("hsl") {
        let inner = s.drop(while: { $0 != "(" }).dropFirst().prefix(while: { $0 != ")" })
        let parts = inner.split(whereSeparator: { $0 == "," || $0 == " " || $0 == "/" }).map { String($0) }
        if parts.count >= 3 {
            let c = Color().setHSL(parseFloat(parts[0]) / 360, parseFloat(parts[1]) / 100, parseFloat(parts[2]) / 100)
            let a = parts.count >= 4 ? parseFloat(parts[3]) : 1
            return (c, a)
        }
    }
    if s == "transparent" { return (Color(0, 0, 0), 0) }
    if s.hasPrefix("#") {
        var h = String(s.dropFirst())
        var a = 1.0
        if h.count == 4 { h = h.map { "\($0)\($0)" }.joined() }
        if h.count == 8 { a = Double(Int(h.suffix(2), radix: 16) ?? 255) / 255; h = String(h.prefix(6)) }
        if h.count == 3 { h = h.map { "\($0)\($0)" }.joined() }
        return (Color(Int(h, radix: 16) ?? 0), a)
    }
    return (Color(s), 1)
}

struct TextMetrics { var width: Double }

/// 캔버스 요소 (document.createElement('canvas') 대응)
final class Canvas2D {
    var width: Int { didSet { if width != oldValue { backend.resize(width, height) } } }
    var height: Int { didSet { if height != oldValue { backend.resize(width, height) } } }
    var style: [String: String] = [:]
    let backend: Canvas2DBackend
    lazy var ctx: Canvas2DContext = Canvas2DContext(self)
    init(_ w: Int = 300, _ h: Int = 150) {
        width = w; height = h
        backend = makeCanvasBackend(w, h)
    }
    func getContext(_ kind: String = "2d") -> Canvas2DContext { return ctx }
}

/// 플랫폼 백엔드 프로토콜
protocol Canvas2DBackend: AnyObject {
    /// 그리기 연산이 일어날 때마다 늘어나는 번호 (UI 가 다시 그릴지 판단)
    var rev: Int { get }
    func resize(_ w: Int, _ h: Int)
    func execute(_ op: CanvasOp)
    func measureText(_ text: String, _ font: String) -> Double
    func readPixels() -> [UInt8]          // RGBA 8 (premultiplied 해제됨), 위에서 아래
    func putPixels(_ rgba: [UInt8], _ w: Int, _ h: Int, _ dx: Int, _ dy: Int)
}

enum CanvasOp {
    case save, restore
    case translate(Double, Double), rotate(Double), scale(Double, Double)
    case transform(Double, Double, Double, Double, Double, Double), setTransform(Double, Double, Double, Double, Double, Double), resetTransform
    case beginPath, closePath, moveTo(Double, Double), lineTo(Double, Double)
    case quadraticCurveTo(Double, Double, Double, Double), bezierCurveTo(Double, Double, Double, Double, Double, Double)
    case arc(Double, Double, Double, Double, Double, Bool), arcTo(Double, Double, Double, Double, Double)
    case ellipse(Double, Double, Double, Double, Double, Double, Double, Bool)
    case rect(Double, Double, Double, Double)
    case fill(rule: String), stroke, clip(rule: String)
    case fillRect(Double, Double, Double, Double), strokeRect(Double, Double, Double, Double), clearRect(Double, Double, Double, Double)
    case fillText(String, Double, Double, Double?), strokeText(String, Double, Double, Double?)
    case drawCanvas(Canvas2D, Double, Double, Double, Double, Double, Double, Double, Double)
    case drawImage(ImageData, Double, Double, Double, Double, Double, Double, Double, Double)
    case setFillStyle(CanvasStyle), setStrokeStyle(CanvasStyle)
    case setLineWidth(Double), setLineCap(String), setLineJoin(String), setMiterLimit(Double)
    case setLineDash([Double]), setLineDashOffset(Double)
    case setGlobalAlpha(Double), setComposite(String)
    case setFont(String), setTextAlign(String), setTextBaseline(String)
    case setShadow(blur: Double, color: String, ox: Double, oy: Double)
    case setFilter(String)
}

final class Canvas2DContext {
    unowned let canvas: Canvas2D
    var backend: Canvas2DBackend { return canvas.backend }
    init(_ c: Canvas2D) { canvas = c }
    // 상태 (읽기용으로 보관)
    var fillStyle: Any = "#000" { didSet { backend.execute(.setFillStyle(Canvas2DContext.style(fillStyle))) } }
    var strokeStyle: Any = "#000" { didSet { backend.execute(.setStrokeStyle(Canvas2DContext.style(strokeStyle))) } }
    var lineWidth = 1.0 { didSet { backend.execute(.setLineWidth(lineWidth)) } }
    var lineCap = "butt" { didSet { backend.execute(.setLineCap(lineCap)) } }
    var lineJoin = "miter" { didSet { backend.execute(.setLineJoin(lineJoin)) } }
    var miterLimit = 10.0 { didSet { backend.execute(.setMiterLimit(miterLimit)) } }
    var globalAlpha = 1.0 { didSet { backend.execute(.setGlobalAlpha(globalAlpha)) } }
    var globalCompositeOperation = "source-over" { didSet { backend.execute(.setComposite(globalCompositeOperation)) } }
    var font = "10px sans-serif" { didSet { backend.execute(.setFont(font)) } }
    var textAlign = "start" { didSet { backend.execute(.setTextAlign(textAlign)) } }
    var textBaseline = "alphabetic" { didSet { backend.execute(.setTextBaseline(textBaseline)) } }
    var lineDashOffset = 0.0 { didSet { backend.execute(.setLineDashOffset(lineDashOffset)) } }
    var shadowBlur = 0.0 { didSet { pushShadow() } }
    var shadowColor = "rgba(0,0,0,0)" { didSet { pushShadow() } }
    var shadowOffsetX = 0.0 { didSet { pushShadow() } }
    var shadowOffsetY = 0.0 { didSet { pushShadow() } }
    var filter = "none" { didSet { backend.execute(.setFilter(filter)) } }
    var imageSmoothingEnabled = true
    var imageSmoothingQuality = "low"
    var letterSpacing = "0px"
    private func pushShadow() { backend.execute(.setShadow(blur: shadowBlur, color: shadowColor, ox: shadowOffsetX, oy: shadowOffsetY)) }
    static func style(_ v: Any) -> CanvasStyle {
        switch v {
        case let s as String: let (c, a) = parseCSSColor(s); return .color(c, a)
        case let c as Color: return .color(c, 1)
        case let g as CanvasGradient: return g.radial ? .radialGradient(g) : .linearGradient(g)
        case let p as Canvas2D: return .pattern(p)
        default: return .color(Color(0, 0, 0), 1)
        }
    }
    func save() { backend.execute(.save) }
    func restore() { backend.execute(.restore) }
    func translate(_ x: Double, _ y: Double) { backend.execute(.translate(x, y)) }
    func rotate(_ a: Double) { backend.execute(.rotate(a)) }
    func scale(_ x: Double, _ y: Double) { backend.execute(.scale(x, y)) }
    func transform(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double) { backend.execute(.transform(a, b, c, d, e, f)) }
    func setTransform(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double) { backend.execute(.setTransform(a, b, c, d, e, f)) }
    func resetTransform() { backend.execute(.resetTransform) }
    func beginPath() { backend.execute(.beginPath) }
    func closePath() { backend.execute(.closePath) }
    func moveTo(_ x: Double, _ y: Double) { backend.execute(.moveTo(x, y)) }
    func lineTo(_ x: Double, _ y: Double) { backend.execute(.lineTo(x, y)) }
    func quadraticCurveTo(_ a: Double, _ b: Double, _ c: Double, _ d: Double) { backend.execute(.quadraticCurveTo(a, b, c, d)) }
    func bezierCurveTo(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double) { backend.execute(.bezierCurveTo(a, b, c, d, e, f)) }
    func arc(_ x: Double, _ y: Double, _ r: Double, _ s: Double, _ e: Double, _ ccw: Bool = false) { backend.execute(.arc(x, y, r, s, e, ccw)) }
    func arcTo(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ r: Double) { backend.execute(.arcTo(x1, y1, x2, y2, r)) }
    func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rot: Double, _ s: Double, _ e: Double, _ ccw: Bool = false) { backend.execute(.ellipse(x, y, rx, ry, rot, s, e, ccw)) }
    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { backend.execute(.rect(x, y, w, h)) }
    func roundRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) {
        let rr = Swift.min(r, Swift.min(abs(w), abs(h)) / 2)
        moveTo(x + rr, y); lineTo(x + w - rr, y); arcTo(x + w, y, x + w, y + rr, rr)
        lineTo(x + w, y + h - rr); arcTo(x + w, y + h, x + w - rr, y + h, rr)
        lineTo(x + rr, y + h); arcTo(x, y + h, x, y + h - rr, rr)
        lineTo(x, y + rr); arcTo(x, y, x + rr, y, rr); closePath()
    }
    func fill(_ rule: String = "nonzero") { backend.execute(.fill(rule: rule)) }
    func stroke() { backend.execute(.stroke) }
    func clip(_ rule: String = "nonzero") { backend.execute(.clip(rule: rule)) }
    /// JS 의 g.fillRect = function... 덮어쓰기 대응 (ext/99b-a320ck)
    var fillRectIntercept: ((Double, Double, Double, Double) -> Void)? = nil
    func fillRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { if let f = fillRectIntercept { f(x, y, w, h); return }; backend.execute(.fillRect(x, y, w, h)) }
    func fillRectRaw(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { backend.execute(.fillRect(x, y, w, h)) }
    func strokeRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { backend.execute(.strokeRect(x, y, w, h)) }
    func clearRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { backend.execute(.clearRect(x, y, w, h)) }
    func fillText(_ t: String, _ x: Double, _ y: Double, _ maxWidth: Double? = nil) { backend.execute(.fillText(t, x, y, maxWidth)) }
    func strokeText(_ t: String, _ x: Double, _ y: Double, _ maxWidth: Double? = nil) { backend.execute(.strokeText(t, x, y, maxWidth)) }
    func measureText(_ t: String) -> TextMetrics { return TextMetrics(width: backend.measureText(t, font)) }
    func setLineDash(_ d: [Double]) { backend.execute(.setLineDash(d)) }
    func createLinearGradient(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> CanvasGradient { return CanvasGradient(linear: x0, y0, x1, y1) }
    func createRadialGradient(_ x0: Double, _ y0: Double, _ r0: Double, _ x1: Double, _ y1: Double, _ r1: Double) -> CanvasGradient { return CanvasGradient(radial: x0, y0, r0, x1, y1, r1) }
    func createPattern(_ c: Canvas2D, _ rep: String = "repeat") -> Canvas2D { return c }
    func drawImage(_ c: Canvas2D, _ dx: Double, _ dy: Double) { backend.execute(.drawCanvas(c, 0, 0, Double(c.width), Double(c.height), dx, dy, Double(c.width), Double(c.height))) }
    func drawImage(_ c: Canvas2D, _ dx: Double, _ dy: Double, _ dw: Double, _ dh: Double) { backend.execute(.drawCanvas(c, 0, 0, Double(c.width), Double(c.height), dx, dy, dw, dh)) }
    func drawImage(_ c: Canvas2D, _ sx: Double, _ sy: Double, _ sw: Double, _ sh: Double, _ dx: Double, _ dy: Double, _ dw: Double, _ dh: Double) { backend.execute(.drawCanvas(c, sx, sy, sw, sh, dx, dy, dw, dh)) }
    func drawImage(_ im: ImageData, _ dx: Double, _ dy: Double, _ dw: Double? = nil, _ dh: Double? = nil) {
        backend.execute(.drawImage(im, 0, 0, Double(im.width), Double(im.height), dx, dy, dw ?? Double(im.width), dh ?? Double(im.height)))
    }
    func getImageData(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> ImageData {
        let all = backend.readPixels()
        let out = ImageData(w, h)
        for j in 0..<h { for i in 0..<w {
            let sx = x + i, sy = y + j
            if sx >= 0 && sx < canvas.width && sy >= 0 && sy < canvas.height {
                let s = (sy * canvas.width + sx) * 4, d = (j * w + i) * 4
                out.data[d] = all[s]; out.data[d + 1] = all[s + 1]; out.data[d + 2] = all[s + 2]; out.data[d + 3] = all[s + 3]
            }
        } }
        return out
    }
    func putImageData(_ im: ImageData, _ dx: Int, _ dy: Int) { backend.putPixels(im.data, im.width, im.height, dx, dy) }
    func createImageData(_ w: Int, _ h: Int) -> ImageData { return ImageData(w, h) }
}
