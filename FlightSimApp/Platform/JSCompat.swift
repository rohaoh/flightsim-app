// JS 의미 보존용 호환 헬퍼 (Math.imul, >>>0, Math.round, toFixed, Math.random 등)
import Foundation

@inline(__always) func imul(_ a: UInt32, _ b: UInt32) -> UInt32 { return a &* b }
@inline(__always) func imul(_ a: Int, _ b: Int) -> Int { return Int(Int32(truncatingIfNeeded: a) &* Int32(truncatingIfNeeded: b)) }
/// JS ToInt32 (x|0)
@inline(__always) func toInt32(_ x: Double) -> Int32 {
    if x.isNaN || x.isInfinite { return 0 }
    let t = x.rounded(.towardZero)
    let m = t.truncatingRemainder(dividingBy: 4294967296.0)
    let u = m < 0 ? m + 4294967296.0 : m
    return Int32(truncatingIfNeeded: UInt32(u))
}
/// JS ToUint32 (x>>>0)
@inline(__always) func toUint32(_ x: Double) -> UInt32 {
    if x.isNaN || x.isInfinite { return 0 }
    let t = x.rounded(.towardZero)
    let m = t.truncatingRemainder(dividingBy: 4294967296.0)
    let u = m < 0 ? m + 4294967296.0 : m
    return UInt32(u)
}
/// JS Math.round (반올림, .5 는 +무한대 방향)
@inline(__always) func jsRound(_ x: Double) -> Double { return (x + 0.5).rounded(.down) }
/// JS 의 % (피제수 부호 유지, fmod 와 동일)
@inline(__always) func jsMod(_ a: Double, _ b: Double) -> Double { return fmod(a, b) }
/// Math.sign
@inline(__always) func jsSign(_ x: Double) -> Double { return x > 0 ? 1 : (x < 0 ? -1 : (x.isNaN ? Double.nan : 0)) }
/// Math.trunc
@inline(__always) func trunc(_ x: Double) -> Double { return x.rounded(.towardZero) }
/// Math.random
@inline(__always) func rnd01() -> Double { return Double.random(in: 0..<1) }
/// Math.hypot (다인수)
@inline(__always) func hypot(_ a: Double, _ b: Double, _ c: Double) -> Double { return (a * a + b * b + c * c).squareRoot() }
/// Math.fround
@inline(__always) func fround(_ x: Double) -> Double { return Double(Float(x)) }
/// Math.clz32
@inline(__always) func clz32(_ x: Double) -> Int { return toUint32(x).leadingZeroBitCount }
/// Math.log2 / log10 / cbrt / atan2 래퍼는 Foundation 제공
@inline(__always) func clamp(_ x: Double, _ a: Double, _ b: Double) -> Double { return max(a, min(b, x)) }

/// Number.prototype.toFixed
func toFixed(_ x: Double, _ d: Int = 0) -> String {
    if x.isNaN { return "NaN" }
    if x.isInfinite { return x < 0 ? "-Infinity" : "Infinity" }
    if abs(x) >= 1e21 { return jsNumberString(x) }
    // JS toFixed 는 정확한 십진 값 기준 반올림(half up on exact value)
    var s = String(format: "%.\(d)f", x)
    // "-0.00" -> "-0.00" (JS: (-0.001).toFixed(2) = "-0.00") 그대로 둠, 단 -0 자체는 "0"
    if x == 0 && x.sign == .minus { s = String(format: "%.\(d)f", 0.0) }
    return s
}
/// Number -> String (JS 규칙에 가깝게: 정수는 소수점 없이)
func jsNumberString(_ x: Double) -> String {
    if x.isNaN { return "NaN" }
    if x.isInfinite { return x < 0 ? "-Infinity" : "Infinity" }
    if x == x.rounded() && abs(x) < 1e21 {
        if abs(x) < 9.007199254740992e15 { return String(Int64(x)) }
        return String(format: "%.0f", x)
    }
    var s = "\(x)"
    if s.hasSuffix(".0") { s.removeLast(2) }
    if s.contains("e") {
        // Swift: 1e-07 -> JS: 1e-7
        s = s.replacingOccurrences(of: "e-0", with: "e-").replacingOccurrences(of: "e+0", with: "e+")
        if !s.contains("e-") && s.contains("e") && !s.contains("e+") { s = s.replacingOccurrences(of: "e", with: "e+") }
    }
    return s
}
/// parseFloat
func parseFloat(_ s: String) -> Double {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    var end = t.startIndex
    var seenDot = false, seenE = false, seenDigit = false
    var i = t.startIndex
    if i < t.endIndex, t[i] == "+" || t[i] == "-" { i = t.index(after: i) }
    while i < t.endIndex {
        let c = t[i]
        if c.isNumber && c.isASCII { seenDigit = true; end = t.index(after: i) }
        else if c == "." && !seenDot && !seenE { seenDot = true }
        else if (c == "e" || c == "E") && seenDigit && !seenE {
            seenE = true
            let n = t.index(after: i)
            if n < t.endIndex, t[n] == "+" || t[n] == "-" { i = n }
        } else { break }
        i = t.index(after: i)
    }
    return Double(String(t[t.startIndex..<end])) ?? Double.nan
}
func parseInt(_ s: String, _ radix: Int = 10) -> Double {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    var neg = false; var i = t.startIndex
    if i < t.endIndex, t[i] == "-" || t[i] == "+" { neg = t[i] == "-"; i = t.index(after: i) }
    var v: Double = 0; var any = false
    while i < t.endIndex, let d = t[i].hexDigitValue ?? (t[i].isLetter ? Int(t[i].asciiValue ?? 0) - 87 : nil), d >= 0, d < radix {
        v = v * Double(radix) + Double(d); any = true; i = t.index(after: i)
    }
    return any ? (neg ? -v : v) : Double.nan
}
/// 현재 시간(ms) — Date.now()
func dateNow() -> Double { return (Date().timeIntervalSince1970 * 1000.0).rounded(.down) }
/// performance.now()
let _perfStart = ProcessInfo.processInfo.systemUptime
/// 시험용: 값을 넣으면 시계를 고정한다(원본 대조 시험에서 사용, 평소 nil)
var performanceFixed: Double? = nil
func performanceNow() -> Double { if let f = performanceFixed { return f }; return (ProcessInfo.processInfo.systemUptime - _perfStart) * 1000.0 }

extension Double {
    /// JS 처럼 truthy 판단 (0, NaN 은 false)
    var truthy: Bool { return self != 0 && !self.isNaN }
}
extension Int {
    var truthy: Bool { return self != 0 }
}
extension String {
    var truthy: Bool { return !self.isEmpty }
}
extension Array {
    /// JS 배열의 범위 밖 접근은 undefined — 옵셔널로
    subscript(safe i: Int) -> Element? { return i >= 0 && i < count ? self[i] : nil }
}

/// JS Array.prototype.sort 는 안정 정렬 (Swift 의 sort 는 문서상 비보장) -> 안정 정렬 헬퍼
extension Array {
    func jsSorted(_ by: (Element, Element) -> Double) -> [Element] {
        return enumerated().sorted { a, b in
            let d = by(a.element, b.element)
            if d != 0 { return d < 0 }
            return a.offset < b.offset
        }.map { $0.element }
    }
    mutating func jsSort(_ by: (Element, Element) -> Double) { self = jsSorted(by) }
}

/// 삽입 순서를 보존하는 Map (JS Map 대응)
struct OrderedMap<K: Hashable, V> {
    private(set) var keys: [K] = []
    private var dict: [K: V] = [:]
    subscript(k: K) -> V? {
        get { return dict[k] }
        set {
            if let nv = newValue { if dict[k] == nil { keys.append(k) }; dict[k] = nv }
            else if dict[k] != nil { dict[k] = nil; keys.removeAll { $0 == k } }
        }
    }
    var count: Int { return keys.count }
    var values: [V] { return keys.map { dict[$0]! } }
    func has(_ k: K) -> Bool { return dict[k] != nil }
    mutating func removeAll() { keys = []; dict = [:] }
    func forEach(_ f: (V, K) -> Void) { for k in keys { f(dict[k]!, k) } }
}

/// Number.prototype.toLocaleString() (en-US 기본: 천 단위 쉼표, 소수 최대 3자리)
func toLocale(_ x: Double) -> String {
    if x.isNaN { return "NaN" }
    if x.isInfinite { return x < 0 ? "-∞" : "∞" }
    let f = NumberFormatter()
    f.locale = Locale(identifier: "en_US"); f.numberStyle = .decimal; f.maximumFractionDigits = 3; f.minimumFractionDigits = 0; f.usesGroupingSeparator = true
    f.roundingMode = .halfUp
    return f.string(from: NSNumber(value: x)) ?? String(x)
}

/// String.prototype.padStart
func padStart(_ s: String, _ n: Int, _ c: String = " ") -> String { return s.count >= n ? s : String(repeating: c, count: n - s.count) + s }

/// encodeURIComponent
func encodeURIComponent(_ s: String) -> String {
    var o = ""
    let ok = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
    for ch in s { if ok.contains(ch) { o.append(ch) } else { for b in String(ch).utf8 { o += String(format: "%%%02X", b) } } }
    return o
}
/// RegExp.test / String.replace (첫 일치) 대응
func reTest(_ pattern: String, _ s: String) -> Bool {
    guard let re = try? NSRegularExpression(pattern: pattern) else { return false }
    return re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
}
func reReplace(_ s: String, _ pattern: String, _ with: String, all: Bool = false) -> String {
    guard let re = try? NSRegularExpression(pattern: pattern) else { return s }
    let ns = s as NSString
    if all { return re.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: ns.length), withTemplate: with) }
    guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return s }
    return ns.replacingCharacters(in: m.range, with: with)
}
