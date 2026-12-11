// localStorage / sessionStorage / 주소 쿼리(?seed=&size=&fps ...) 대응
import Foundation

/// localStorage 대응 (UserDefaults)
enum LS {
    static let d = UserDefaults.standard
    static func get(_ k: String) -> String? { return d.string(forKey: "ls." + k) }
    static func set(_ k: String, _ v: String) { d.set(v, forKey: "ls." + k) }
    static func remove(_ k: String) { d.removeObject(forKey: "ls." + k) }
    static func clear() { for k in d.dictionaryRepresentation().keys where k.hasPrefix("ls.") { d.removeObject(forKey: k) } }
    static func keys() -> [String] { return d.dictionaryRepresentation().keys.filter { $0.hasPrefix("ls.") }.map { String($0.dropFirst(3)) } }
}
/// sessionStorage 대응 (프로세스 수명)
enum SS {
    static var store: [String: String] = [:]
    static func get(_ k: String) -> String? { return store[k] }
    static func set(_ k: String, _ v: String) { store[k] = v }
    static func remove(_ k: String) { store[k] = nil }
}

/// location.search 대응. 실행 인자("?size=s&fps" 형식 또는 "--size=s --fps")와 환경변수 FS_QUERY 에서 읽는다.
enum Query {
    static var search: String = {
        var parts: [String] = []
        // 앱 재시작(location.search 변경 / reload) 때 저장해 둔 주소 뒤 값 (한 번만 사용)
        if let nx = UserDefaults.standard.string(forKey: "fs_search_next") {
            UserDefaults.standard.removeObject(forKey: "fs_search_next")
            var s = nx; if s.hasPrefix("?") { s.removeFirst() }
            if !s.isEmpty { parts.append(contentsOf: s.split(separator: "&").map(String.init)) }
        }
        for a in CommandLine.arguments.dropFirst() {
            var s = a
            if s.hasPrefix("?") { s.removeFirst() }
            if s.hasPrefix("--") { s.removeFirst(2) }
            if !s.isEmpty { parts.append(contentsOf: s.split(separator: "&").map(String.init)) }
        }
        if let q = ProcessInfo.processInfo.environment["FS_QUERY"] {
            var s = q; if s.hasPrefix("?") { s.removeFirst() }
            parts.append(contentsOf: s.split(separator: "&").map(String.init))
        }
        return parts.isEmpty ? "" : "?" + parts.joined(separator: "&")
    }()
    /// /[?&]name(=|&|$)/ 검사
    static func has(_ name: String) -> Bool {
        for p in search.dropFirst().split(separator: "&") {
            let key = p.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
            if key == name { return true }
        }
        return false
    }
    static func value(_ name: String) -> String? {
        for p in search.dropFirst().split(separator: "&") {
            let kv = p.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            if kv.count == 2 && String(kv[0]) == name { return String(kv[1]) }
        }
        return nil
    }
    /// 정규식 검사 (원본의 /[?&]x=(\d+)/.exec(location.search) 형식 대응)
    static func match(_ pattern: String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = search as NSString
        guard let m = re.firstMatch(in: search, range: NSRange(location: 0, length: ns.length)) else { return nil }
        var out: [String] = []
        for i in 0..<m.numberOfRanges { let r = m.range(at: i); out.append(r.location == NSNotFound ? "" : ns.substring(with: r)) }
        return out
    }
}
