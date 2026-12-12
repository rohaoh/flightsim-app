// JS RegExp 대응 도우미 (match / replace(콜백) / matchAll)
import Foundation

private var _rxCache: [String: NSRegularExpression] = [:]
func rxMake(_ pattern: String, ci: Bool = false) -> NSRegularExpression? {
    let k = (ci ? "i:" : "s:") + pattern
    if let r = _rxCache[k] { return r }
    guard let r = try? NSRegularExpression(pattern: pattern, options: ci ? [.caseInsensitive] : []) else { return nil }
    _rxCache[k] = r; return r
}
/// str.match(re) (g 없음): [전체, 그룹1, ...] (참여하지 않은 그룹은 nil), 없으면 nil
func rxExec(_ pattern: String, _ s: String, ci: Bool = false) -> [String?]? {
    guard let re = rxMake(pattern, ci: ci) else { return nil }
    let ns = s as NSString
    guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
    var out: [String?] = []
    for i in 0..<m.numberOfRanges { let r = m.range(at: i); out.append(r.location == NSNotFound ? nil : ns.substring(with: r)) }
    return out
}
/// str.replace(/re/g, fn) (all=false 면 첫 항목만)
func rxReplace(_ s: String, _ pattern: String, ci: Bool = false, all: Bool = true, _ fn: ([String?]) -> String) -> String {
    guard let re = rxMake(pattern, ci: ci) else { return s }
    let ns = s as NSString; var out = "", last = 0
    let ms = re.matches(in: s, range: NSRange(location: 0, length: ns.length))
    for m in (all ? ms : Array(ms.prefix(1))) {
        out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
        var g: [String?] = []
        for i in 0..<m.numberOfRanges { let r = m.range(at: i); g.append(r.location == NSNotFound ? nil : ns.substring(with: r)) }
        out += fn(g); last = m.range.location + m.range.length
    }
    out += ns.substring(from: last); return out
}
/// [...str.matchAll(/re/g)]: (매치 문자열, UTF-16 시작 위치)
func rxAll(_ pattern: String, _ s: String, ci: Bool = false) -> [(String, Int)] {
    guard let re = rxMake(pattern, ci: ci) else { return [] }
    let ns = s as NSString
    return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).map { (ns.substring(with: $0.range), $0.range.location) }
}
func rxT(_ pattern: String, _ s: String, ci: Bool = false) -> Bool { return rxExec(pattern, s, ci: ci) != nil }
