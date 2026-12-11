// CSS 값 해석: 색, 길이(px/%/vw/vh/em/rem/calc/min/max/clamp/env), 그라디언트, 그림자, 변환.
import Foundation

struct CSSColor: Equatable {
    var r = 0.0, g = 0.0, b = 0.0, a = 1.0
    static let transparent = CSSColor(r: 0, g: 0, b: 0, a: 0)
    static let black = CSSColor(r: 0, g: 0, b: 0, a: 1)
    static let white = CSSColor(r: 1, g: 1, b: 1, a: 1)
    var isClear: Bool { return a <= 0 }
    func withAlpha(_ k: Double) -> CSSColor { var c = self; c.a *= k; return c }

    static let named: [String: (Int, Int, Int)] = [
        "white": (255, 255, 255), "black": (0, 0, 0), "red": (255, 0, 0), "green": (0, 128, 0), "blue": (0, 0, 255),
        "gray": (128, 128, 128), "grey": (128, 128, 128), "yellow": (255, 255, 0), "orange": (255, 165, 0),
        "silver": (192, 192, 192), "cyan": (0, 255, 255), "aqua": (0, 255, 255), "magenta": (255, 0, 255), "lime": (0, 255, 0),
        "navy": (0, 0, 128), "teal": (0, 128, 128), "purple": (128, 0, 128), "pink": (255, 192, 203), "gold": (255, 215, 0), "brown": (165, 42, 42),
    ]

    static func parse(_ s0: String) -> CSSColor? {
        let s = s0.trimmingCharacters(in: .whitespaces).lowercased()
        if s == "transparent" { return .transparent }
        if let n = named[s] { return CSSColor(r: Double(n.0) / 255, g: Double(n.1) / 255, b: Double(n.2) / 255, a: 1) }
        if s.hasPrefix("#") {
            let h = Array(s.dropFirst()); func v(_ i: Int, _ n: Int) -> Double? { let str = String(h[i..<(i + n)]); guard let x = Int(str, radix: 16) else { return nil }; return n == 1 ? Double(x * 17) / 255 : Double(x) / 255 }
            switch h.count {
            case 3: if let r = v(0, 1), let g = v(1, 1), let b = v(2, 1) { return CSSColor(r: r, g: g, b: b, a: 1) }
            case 4: if let r = v(0, 1), let g = v(1, 1), let b = v(2, 1), let a = v(3, 1) { return CSSColor(r: r, g: g, b: b, a: a) }
            case 6: if let r = v(0, 2), let g = v(2, 2), let b = v(4, 2) { return CSSColor(r: r, g: g, b: b, a: 1) }
            case 8: if let r = v(0, 2), let g = v(2, 2), let b = v(4, 2), let a = v(6, 2) { return CSSColor(r: r, g: g, b: b, a: a) }
            default: break
            }
            return nil
        }
        if let p = s.firstIndex(of: "("), s.hasSuffix(")") {
            let fn = String(s[..<p]); let body = String(s[s.index(after: p)..<s.index(before: s.endIndex)])
            let toks = body.replacingOccurrences(of: "/", with: " ").replacingOccurrences(of: ",", with: " ").split(whereSeparator: { $0 == " " }).map(String.init)
            func num(_ t: String, _ scale: Double) -> Double? { if t.hasSuffix("%") { return Double(t.dropLast()).map { $0 / 100 * scale } }; return Double(t) }
            if (fn == "rgb" || fn == "rgba") && toks.count >= 3 {
                guard let r = num(toks[0], 255), let g = num(toks[1], 255), let b = num(toks[2], 255) else { return nil }
                var a = 1.0; if toks.count >= 4 { a = num(toks[3], 1) ?? 1 }
                return CSSColor(r: min(1, max(0, r / 255)), g: min(1, max(0, g / 255)), b: min(1, max(0, b / 255)), a: min(1, max(0, a)))
            }
            if (fn == "hsl" || fn == "hsla") && toks.count >= 3 {
                guard let h = Double(toks[0].replacingOccurrences(of: "deg", with: "")), let sat = num(toks[1], 1), let l = num(toks[2], 1) else { return nil }
                var a = 1.0; if toks.count >= 4 { a = num(toks[3], 1) ?? 1 }
                let (r, g, b) = hslToRgb(h, sat, l); return CSSColor(r: r, g: g, b: b, a: a)
            }
        }
        return nil
    }
    private static func hslToRgb(_ h0: Double, _ s: Double, _ l: Double) -> (Double, Double, Double) {
        let h = (h0.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / 360
        if s == 0 { return (l, l, l) }
        let q = l < 0.5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q
        func f(_ t0: Double) -> Double { var t = t0; if t < 0 { t += 1 }; if t > 1 { t -= 1 }; if t < 1.0 / 6 { return p + (q - p) * 6 * t }; if t < 0.5 { return q }; if t < 2.0 / 3 { return p + (q - p) * (2.0 / 3 - t) * 6 }; return p }
        return (f(h + 1.0 / 3), f(h), f(h - 1.0 / 3))
    }
    /// 선형 보간 (그라디언트/전환)
    static func mix(_ a: CSSColor, _ b: CSSColor, _ t: Double) -> CSSColor {
        return CSSColor(r: a.r + (b.r - a.r) * t, g: a.g + (b.g - a.g) * t, b: a.b + (b.b - a.b) * t, a: a.a + (b.a - a.a) * t)
    }
}

/// 길이 계산 문맥
struct LenCtx {
    var vw = 1280.0, vh = 800.0
    var em = 16.0, rem = 16.0
    var percentBase: Double? = nil     // % 의 기준 (px)
    var sa = 0.0, sb = 0.0, sl = 0.0, sr = 0.0   // env(safe-area-inset-*)
}

/// 길이 식 (calc/min/max/clamp 포함). 해석 결과는 px, 기준이 없는 % 는 nil.
enum CSSLen {
    static func parse(_ s: String, _ c: LenCtx) -> Double? {
        var p = LenParser(Array(s.trimmingCharacters(in: .whitespaces)), c)
        guard let v = p.expr() else { return nil }
        p.ws(); return p.i >= p.s.count ? v : nil
    }
    /// 숫자(단위 없음) 포함 값: line-height, flex, opacity 등
    static func number(_ s: String) -> Double? { return Double(s.trimmingCharacters(in: .whitespaces)) }
}

struct LenParser {
    let s: [Character]; var i = 0; let c: LenCtx
    init(_ s: [Character], _ c: LenCtx) { self.s = s; self.c = c }
    mutating func ws() { while i < s.count && (s[i] == " " || s[i] == "\n" || s[i] == "\t") { i += 1 } }
    // expr := term (('+'|'-') term)*   (calc 안에서는 연산자 양쪽 공백 필수지만 느슨하게 처리)
    mutating func expr() -> Double? {
        guard var v = term() else { return nil }
        while true {
            ws(); guard i < s.count else { break }
            if s[i] == "+" { i += 1; guard let t = term() else { return nil }; v += t }
            else if s[i] == "-" , i + 1 < s.count, s[i + 1] == " " { i += 1; guard let t = term() else { return nil }; v -= t }
            else { break }
        }
        return v
    }
    mutating func term() -> Double? {
        guard var v = factor() else { return nil }
        while true {
            ws(); guard i < s.count else { break }
            if s[i] == "*" { i += 1; guard let t = factor() else { return nil }; v *= t }
            else if s[i] == "/" { i += 1; guard let t = factor(), t != 0 else { return nil }; v /= t }
            else { break }
        }
        return v
    }
    mutating func args() -> [Double]? {
        var out: [Double] = []
        while true {
            guard let v = expr() else { return nil }; out.append(v); ws()
            if i < s.count && s[i] == "," { i += 1; continue }
            if i < s.count && s[i] == ")" { i += 1; return out }
            return nil
        }
    }
    mutating func factor() -> Double? {
        ws(); guard i < s.count else { return nil }
        if s[i] == "(" { i += 1; guard let v = expr() else { return nil }; ws(); guard i < s.count, s[i] == ")" else { return nil }; i += 1; return v }
        if s[i] == "-" || s[i] == "+" { let neg = s[i] == "-"; i += 1; guard let v = factor() else { return nil }; return neg ? -v : v }
        if s[i].isLetter {
            var name = ""; while i < s.count && (s[i].isLetter || s[i] == "-") { name.append(s[i]); i += 1 }
            ws(); guard i < s.count, s[i] == "(" else { return nil }; i += 1
            switch name.lowercased() {
            case "calc": guard let v = expr() else { return nil }; ws(); guard i < s.count, s[i] == ")" else { return nil }; i += 1; return v
            case "min": guard let a = args(), !a.isEmpty else { return nil }; return a.min()
            case "max": guard let a = args(), !a.isEmpty else { return nil }; return a.max()
            case "clamp": guard let a = args(), a.count == 3 else { return nil }; return Swift.max(a[0], Swift.min(a[1], a[2]))
            case "env":
                var nm = ""; while i < s.count && s[i] != "," && s[i] != ")" { nm.append(s[i]); i += 1 }
                var fb = 0.0
                if i < s.count && s[i] == "," { i += 1; guard let f = expr() else { return nil }; fb = f }
                ws(); guard i < s.count, s[i] == ")" else { return nil }; i += 1
                switch nm.trimmingCharacters(in: .whitespaces) {
                case "safe-area-inset-top": return c.sa > 0 ? c.sa : fb
                case "safe-area-inset-bottom": return c.sb > 0 ? c.sb : fb
                case "safe-area-inset-left": return c.sl > 0 ? c.sl : fb
                case "safe-area-inset-right": return c.sr > 0 ? c.sr : fb
                default: return fb
                }
            default: return nil
            }
        }
        // 숫자 + 단위
        var num = ""; while i < s.count && (s[i].isNumber || s[i] == "." ) { num.append(s[i]); i += 1 }
        if i < s.count && (s[i] == "e" || s[i] == "E"), i + 1 < s.count, (s[i + 1].isNumber || s[i + 1] == "-") { num.append(s[i]); i += 1; while i < s.count && (s[i].isNumber || s[i] == "-") { num.append(s[i]); i += 1 } }
        guard let n = Double(num) else { return nil }
        var unit = ""; while i < s.count && (s[i].isLetter || s[i] == "%") { unit.append(s[i]); i += 1 }
        switch unit.lowercased() {
        case "", "px": return n
        case "%": guard let b = c.percentBase else { return nil }; return n / 100 * b
        case "vw": return n / 100 * c.vw
        case "vh", "dvh", "svh", "lvh": return n / 100 * c.vh
        case "vmin": return n / 100 * Swift.min(c.vw, c.vh)
        case "vmax": return n / 100 * Swift.max(c.vw, c.vh)
        case "em": return n * c.em
        case "rem": return n * c.rem
        case "pt": return n * 4 / 3
        case "ch": return n * c.em * 0.5
        case "deg", "s", "ms": return n
        default: return nil
        }
    }
}

/// 최상위 쉼표/공백 분리 (괄호 안은 건드리지 않음)
func cssSplit(_ s: String, _ sep: Character) -> [String] {
    var out: [String] = [], cur = "", d = 0, q: Character? = nil
    for ch in s {
        if let qq = q { cur.append(ch); if ch == qq { q = nil }; continue }
        if ch == "\"" || ch == "'" { q = ch; cur.append(ch); continue }
        if ch == "(" { d += 1 } else if ch == ")" { d -= 1 }
        if d == 0 && (sep == " " ? (ch == " " || ch == "\n" || ch == "\t") : ch == sep) { if !cur.isEmpty || sep != " " { out.append(cur) }; cur = "" } else { cur.append(ch) }
    }
    if !cur.isEmpty || sep != " " { out.append(cur) }
    return out.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !($0.isEmpty && sep == " ") }
}

struct CSSShadow { var x = 0.0, y = 0.0, blur = 0.0, spread = 0.0; var color = CSSColor(r: 0, g: 0, b: 0, a: 1); var inset = false }
struct CSSGradStop { var color: CSSColor; var pos: Double? }   // pos: 0...1 (또는 nil)
enum CSSGradient {
    case linear(angleDeg: Double, stops: [CSSGradStop])
    case radial(shape: String, cx: Double, cy: Double, stops: [CSSGradStop])
}
