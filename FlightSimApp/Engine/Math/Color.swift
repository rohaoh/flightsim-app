// three.js Color 대응 (ColorManagement 꺼짐: 16진 색을 그대로 사용)
import Foundation

final class Color {
    var r: Double = 1, g: Double = 1, b: Double = 1
    init() {}
    init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    init(_ hex: Int) { _ = setHex(hex) }
    init(_ css: String) { _ = set(css) }
    init(_ c: Color) { r = c.r; g = c.g; b = c.b }
    @discardableResult func set(_ hex: Int) -> Color { return setHex(hex) }
    @discardableResult func set(_ c: Color) -> Color { return copy(c) }
    @discardableResult func set(_ css: String) -> Color { return setStyle(css) }
    @discardableResult func setScalar(_ s: Double) -> Color { r = s; g = s; b = s; return self }
    @discardableResult func setHex(_ hex: Int) -> Color {
        let h = hex & 0xFFFFFF
        r = Double((h >> 16) & 255) / 255; g = Double((h >> 8) & 255) / 255; b = Double(h & 255) / 255
        return self
    }
    @discardableResult func setRGB(_ r: Double, _ g: Double, _ b: Double) -> Color { self.r = r; self.g = g; self.b = b; return self }
    @discardableResult func setHSL(_ h: Double, _ s: Double, _ l: Double) -> Color {
        let hh = ((h.truncatingRemainder(dividingBy: 1)) + 1).truncatingRemainder(dividingBy: 1)
        let ss = Swift.max(0, Swift.min(1, s)), ll = Swift.max(0, Swift.min(1, l))
        if ss == 0 { r = ll; g = ll; b = ll } else {
            let p = ll <= 0.5 ? ll * (1 + ss) : ll + ss - (ll * ss)
            let q = 2 * ll - p
            r = Color.hue2rgb(q, p, hh + 1.0 / 3.0); g = Color.hue2rgb(q, p, hh); b = Color.hue2rgb(q, p, hh - 1.0 / 3.0)
        }
        return self
    }
    static func hue2rgb(_ p: Double, _ q: Double, _ tt: Double) -> Double {
        var t = tt
        if t < 0 { t += 1 }; if t > 1 { t -= 1 }
        if t < 1.0 / 6.0 { return p + (q - p) * 6 * t }
        if t < 1.0 / 2.0 { return q }
        if t < 2.0 / 3.0 { return p + (q - p) * 6 * (2.0 / 3.0 - t) }
        return p
    }
    @discardableResult func setStyle(_ style: String) -> Color {
        let s = style.trimmingCharacters(in: .whitespaces).lowercased()
        if s.hasPrefix("#") {
            var h = String(s.dropFirst())
            if h.count == 3 { h = h.map { "\($0)\($0)" }.joined() }
            if let v = Int(h.prefix(6), radix: 16) { return setHex(v) }
            return self
        }
        if s.hasPrefix("rgb") {
            let nums = s.drop(while: { $0 != "(" }).dropFirst().prefix(while: { $0 != ")" }).split(separator: ",").map { parseFloat(String($0)) }
            if nums.count >= 3 { r = nums[0] / 255; g = nums[1] / 255; b = nums[2] / 255 }
            return self
        }
        if s.hasPrefix("hsl") {
            let nums = s.drop(while: { $0 != "(" }).dropFirst().prefix(while: { $0 != ")" }).split(separator: ",").map { parseFloat(String($0)) }
            if nums.count >= 3 { return setHSL(nums[0] / 360, nums[1] / 100, nums[2] / 100) }
            return self
        }
        if let hex = Color.named[s] { return setHex(hex) }
        return self
    }
    static let named: [String: Int] = ["white": 0xffffff, "black": 0x000000, "red": 0xff0000, "green": 0x008000, "blue": 0x0000ff,
        "yellow": 0xffff00, "orange": 0xffa500, "gray": 0x808080, "grey": 0x808080, "cyan": 0x00ffff, "magenta": 0xff00ff,
        "lime": 0x00ff00, "silver": 0xc0c0c0, "pink": 0xffc0cb, "purple": 0x800080, "brown": 0xa52a2a, "gold": 0xffd700, "transparent": 0x000000]
    func clone() -> Color { return Color(r, g, b) }
    @discardableResult func copy(_ c: Color) -> Color { r = c.r; g = c.g; b = c.b; return self }
    @discardableResult func add(_ c: Color) -> Color { r += c.r; g += c.g; b += c.b; return self }
    @discardableResult func addColors(_ a: Color, _ c: Color) -> Color { r = a.r + c.r; g = a.g + c.g; b = a.b + c.b; return self }
    @discardableResult func addScalar(_ s: Double) -> Color { r += s; g += s; b += s; return self }
    @discardableResult func sub(_ c: Color) -> Color { r = Swift.max(0, r - c.r); g = Swift.max(0, g - c.g); b = Swift.max(0, b - c.b); return self }
    @discardableResult func multiply(_ c: Color) -> Color { r *= c.r; g *= c.g; b *= c.b; return self }
    @discardableResult func multiplyScalar(_ s: Double) -> Color { r *= s; g *= s; b *= s; return self }
    @discardableResult func lerp(_ c: Color, _ a: Double) -> Color { r += (c.r - r) * a; g += (c.g - g) * a; b += (c.b - b) * a; return self }
    @discardableResult func lerpColors(_ c1: Color, _ c2: Color, _ a: Double) -> Color { r = c1.r + (c2.r - c1.r) * a; g = c1.g + (c2.g - c1.g) * a; b = c1.b + (c2.b - c1.b) * a; return self }
    func getHex() -> Int {
        let rr = Int(Swift.max(0, Swift.min(255, jsRound(r * 255)))), gg = Int(Swift.max(0, Swift.min(255, jsRound(g * 255)))), bb = Int(Swift.max(0, Swift.min(255, jsRound(b * 255))))
        return (rr << 16) + (gg << 8) + bb
    }
    func getHexString() -> String { let h = String(getHex(), radix: 16); return String(repeating: "0", count: 6 - h.count) + h }
    func getStyle() -> String {
        return "rgb(\(Int(jsRound(r * 255))),\(Int(jsRound(g * 255))),\(Int(jsRound(b * 255))))"
    }
    func getHSL() -> (h: Double, s: Double, l: Double) {
        let mx = Swift.max(r, g, b), mn = Swift.min(r, g, b)
        var hue = 0.0, sat = 0.0
        let lightness = (mn + mx) / 2.0
        if mn == mx { hue = 0; sat = 0 } else {
            let d = mx - mn
            sat = lightness <= 0.5 ? d / (mx + mn) : d / (2 - mx - mn)
            if mx == r { hue = (g - b) / d + (g < b ? 6 : 0) }
            else if mx == g { hue = (b - r) / d + 2 }
            else { hue = (r - g) / d + 4 }
            hue /= 6
        }
        return (hue, sat, lightness)
    }
    @discardableResult func offsetHSL(_ h: Double, _ s: Double, _ l: Double) -> Color {
        let c = getHSL()
        return setHSL(c.h + h, c.s + s, c.l + l)
    }
    func equals(_ c: Color) -> Bool { return c.r == r && c.g == g && c.b == b }
    @discardableResult func fromArray(_ a: [Double], _ o: Int = 0) -> Color { r = a[o]; g = a[o + 1]; b = a[o + 2]; return self }
    func toArray() -> [Double] { return [r, g, b] }
    @discardableResult func convertSRGBToLinear() -> Color {
        func f(_ c: Double) -> Double { return c < 0.04045 ? c * 0.0773993808 : pow(c * 0.9478672986 + 0.0521327014, 2.4) }
        r = f(r); g = f(g); b = f(b); return self
    }
    @discardableResult func convertLinearToSRGB() -> Color {
        func f(_ c: Double) -> Double { return c < 0.0031308 ? c * 12.92 : 1.055 * pow(c, 0.41666) - 0.055 }
        r = f(r); g = f(g); b = f(b); return self
    }
}
