// GLSL 스타일 전처리기: #include 해석, 반복 펼치기(unroll), #if/#ifdef 평가로 조건 없는 평평한 텍스트 생성
// (three.js WebGLProgram 의 resolveIncludes / replaceLightNums / unrollLoops 와 같은 동작)
import Foundation

/// 정의 표 (순서 유지: 출력에서 #define 을 같은 순서로 낸다)
final class PPDefines {
    var table: [String: String] = [:]
    var order: [String] = []
    func set(_ k: String, _ v: String = "") { if table[k] == nil { order.append(k) }; table[k] = v }
    func unset(_ k: String) { table[k] = nil; order.removeAll { $0 == k } }
    func has(_ k: String) -> Bool { return table[k] != nil }
}

enum ShaderPP {
    /// #include <이름> 재귀 해석. lib 에 없으면 nil 대신 빈 문자열이 아니라 오류 문자열을 남긴다.
    static func resolveIncludes(_ s: String, _ lib: [String: String]) -> String {
        if !s.contains("#include") { return s }
        var out = ""
        out.reserveCapacity(s.utf8.count * 2)
        s.enumerateLines { line, _ in
            let t = line.drop(while: { $0 == " " || $0 == "\t" })
            if t.hasPrefix("#include") {
                let r = t.dropFirst(8).drop(while: { $0 == " " })
                if r.hasPrefix("<"), let e = r.firstIndex(of: ">") {
                    let name = String(r[r.index(after: r.startIndex)..<e])
                    if let c = lib[name] { out += resolveIncludes(c, lib); out += "\n"; return }
                    out += "#error missing_include_" + name + "\n"; return
                }
            }
            out += line; out += "\n"
        }
        return out
    }

    /// three: replaceLightNums / replaceClippingPlaneNums (단어 경계 없이 접두 겹침을 피하려 긴 이름부터)
    static func replaceNums(_ s: String, _ m: [(String, Int)]) -> String {
        // 바이트 단위로 직접 치환한다 (NSString 치환은 키마다 문자열 전체를 다시 만들어 느리다). 결과는 동일: 긴 이름부터, 왼쪽에서 오른쪽, 겹치지 않게
        var bytes = Array(s.utf8)
        for (k, v) in m.sorted(by: { $0.0.count > $1.0.count }) {
            let key = Array(k.utf8)
            guard let first = key.first, bytes.count >= key.count else { continue }
            let rep = Array(String(v).utf8)
            var out: [UInt8] = []
            var i = 0, copied = 0, hit = false
            let last = bytes.count - key.count
            while i <= last {
                if bytes[i] == first {
                    var j = 1
                    while j < key.count && bytes[i + j] == key[j] { j += 1 }
                    if j == key.count {
                        if !hit { hit = true; out.reserveCapacity(bytes.count) }
                        out.append(contentsOf: bytes[copied..<i]); out.append(contentsOf: rep)
                        i += key.count; copied = i
                        continue
                    }
                }
                i += 1
            }
            if hit { out.append(contentsOf: bytes[copied...]); bytes = out }
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// three: unrollLoops
    static func unrollLoops(_ s: String) -> String {
        if !s.contains("#pragma unroll_loop_start") { return s }
        guard let rx = try? NSRegularExpression(pattern: #"#pragma unroll_loop_start\s+for\s*\(\s*int\s+i\s*=\s*(\d+)\s*;\s*i\s*<\s*(\d+)\s*;\s*i\s*\+\+\s*\)\s*\{([\s\S]+?)\}\s+#pragma unroll_loop_end"#) else { return s }
        var result = ""
        var last = s.startIndex
        let ns = s as NSString
        for m in rx.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            let r = Range(m.range, in: s)!
            result += s[last..<r.lowerBound]
            let a = Int(ns.substring(with: m.range(at: 1)))!, b = Int(ns.substring(with: m.range(at: 2)))!
            let snippet = ns.substring(with: m.range(at: 3))
            var i = a
            while i < b {
                var t = snippet
                if let r2 = try? NSRegularExpression(pattern: #"\[\s*i\s*\]"#) {
                    t = r2.stringByReplacingMatches(in: t, range: NSRange(location: 0, length: (t as NSString).length), withTemplate: "[ " + String(i) + " ]")
                }
                t = t.replacingOccurrences(of: "UNROLLED_LOOP_INDEX", with: String(i))
                result += t
                i += 1
            }
            last = r.upperBound
        }
        result += s[last...]
        return result
    }

    // MARK: 조건식 평가

    private struct Lexer {
        var c: [UInt8]; var p = 0
        init(_ s: String) { c = Array(s.utf8) }
        mutating func ws() { while p < c.count && (c[p] == 32 || c[p] == 9) { p += 1 } }
    }

    /// 정수/실수 값을 Double 로 평가 (C 전처리기 식)
    static func evalExpr(_ s: String, _ d: PPDefines, _ depth: Int = 0) -> Double {
        var lx = Lexer(s)
        let v = parseOr(&lx, d, depth)
        return v
    }
    static func evalBool(_ s: String, _ d: PPDefines) -> Bool { return evalExpr(s, d) != 0 }

    private static func isIdStart(_ b: UInt8) -> Bool { return (b >= 65 && b <= 90) || (b >= 97 && b <= 122) || b == 95 }
    private static func isIdChar(_ b: UInt8) -> Bool { return isIdStart(b) || (b >= 48 && b <= 57) }

    private static func parseOr(_ l: inout Lexer, _ d: PPDefines, _ dp: Int) -> Double {
        var v = parseAnd(&l, d, dp)
        while true {
            l.ws()
            if l.p + 1 < l.c.count && l.c[l.p] == 124 && l.c[l.p + 1] == 124 { l.p += 2; let r = parseAnd(&l, d, dp); v = (v != 0 || r != 0) ? 1 : 0 } else { break }
        }
        return v
    }
    private static func parseAnd(_ l: inout Lexer, _ d: PPDefines, _ dp: Int) -> Double {
        var v = parseEq(&l, d, dp)
        while true {
            l.ws()
            if l.p + 1 < l.c.count && l.c[l.p] == 38 && l.c[l.p + 1] == 38 { l.p += 2; let r = parseEq(&l, d, dp); v = (v != 0 && r != 0) ? 1 : 0 } else { break }
        }
        return v
    }
    private static func parseEq(_ l: inout Lexer, _ d: PPDefines, _ dp: Int) -> Double {
        var v = parseRel(&l, d, dp)
        while true {
            l.ws()
            if l.p + 1 < l.c.count && l.c[l.p] == 61 && l.c[l.p + 1] == 61 { l.p += 2; v = (v == parseRel(&l, d, dp)) ? 1 : 0 }
            else if l.p + 1 < l.c.count && l.c[l.p] == 33 && l.c[l.p + 1] == 61 { l.p += 2; v = (v != parseRel(&l, d, dp)) ? 1 : 0 }
            else { break }
        }
        return v
    }
    private static func parseRel(_ l: inout Lexer, _ d: PPDefines, _ dp: Int) -> Double {
        var v = parseAdd(&l, d, dp)
        while true {
            l.ws()
            guard l.p < l.c.count else { break }
            let ch = l.c[l.p], nx: UInt8 = l.p + 1 < l.c.count ? l.c[l.p + 1] : 0
            if ch == 60 && nx == 61 { l.p += 2; v = v <= parseAdd(&l, d, dp) ? 1 : 0 }
            else if ch == 62 && nx == 61 { l.p += 2; v = v >= parseAdd(&l, d, dp) ? 1 : 0 }
            else if ch == 60 && nx != 60 { l.p += 1; v = v < parseAdd(&l, d, dp) ? 1 : 0 }
            else if ch == 62 && nx != 62 { l.p += 1; v = v > parseAdd(&l, d, dp) ? 1 : 0 }
            else { break }
        }
        return v
    }
    private static func parseAdd(_ l: inout Lexer, _ d: PPDefines, _ dp: Int) -> Double {
        var v = parseMul(&l, d, dp)
        while true {
            l.ws()
            guard l.p < l.c.count else { break }
            if l.c[l.p] == 43 { l.p += 1; v += parseMul(&l, d, dp) } else if l.c[l.p] == 45 { l.p += 1; v -= parseMul(&l, d, dp) } else { break }
        }
        return v
    }
    private static func parseMul(_ l: inout Lexer, _ d: PPDefines, _ dp: Int) -> Double {
        var v = parseUnary(&l, d, dp)
        while true {
            l.ws()
            guard l.p < l.c.count else { break }
            if l.c[l.p] == 42 { l.p += 1; v *= parseUnary(&l, d, dp) }
            else if l.c[l.p] == 47 { l.p += 1; let r = parseUnary(&l, d, dp); v = r == 0 ? 0 : (v / r).rounded(.towardZero) }
            else if l.c[l.p] == 37 { l.p += 1; let r = parseUnary(&l, d, dp); v = r == 0 ? 0 : v.truncatingRemainder(dividingBy: r) }
            else { break }
        }
        return v
    }
    private static func parseUnary(_ l: inout Lexer, _ d: PPDefines, _ dp: Int) -> Double {
        l.ws()
        guard l.p < l.c.count else { return 0 }
        let ch = l.c[l.p]
        if ch == 33 { l.p += 1; return parseUnary(&l, d, dp) == 0 ? 1 : 0 }
        if ch == 45 { l.p += 1; return -parseUnary(&l, d, dp) }
        if ch == 43 { l.p += 1; return parseUnary(&l, d, dp) }
        if ch == 40 { l.p += 1; let v = parseOr(&l, d, dp); l.ws(); if l.p < l.c.count && l.c[l.p] == 41 { l.p += 1 }; return v }
        if (ch >= 48 && ch <= 57) || ch == 46 {
            var q = l.p
            while q < l.c.count && ((l.c[q] >= 48 && l.c[q] <= 57) || l.c[q] == 46 || l.c[q] == 120 || (l.c[q] >= 97 && l.c[q] <= 102) || (l.c[q] >= 65 && l.c[q] <= 70) || l.c[q] == 101 || l.c[q] == 69) { q += 1 }
            let t = String(decoding: l.c[l.p..<q], as: UTF8.self)
            l.p = q
            if t.hasPrefix("0x") { return Double(Int(t.dropFirst(2), radix: 16) ?? 0) }
            return Double(t) ?? 0
        }
        if isIdStart(ch) {
            var q = l.p
            while q < l.c.count && isIdChar(l.c[q]) { q += 1 }
            let id = String(decoding: l.c[l.p..<q], as: UTF8.self)
            l.p = q
            if id == "defined" {
                l.ws()
                var paren = false
                if l.p < l.c.count && l.c[l.p] == 40 { paren = true; l.p += 1; l.ws() }
                var q2 = l.p
                while q2 < l.c.count && isIdChar(l.c[q2]) { q2 += 1 }
                let name = String(decoding: l.c[l.p..<q2], as: UTF8.self)
                l.p = q2
                if paren { l.ws(); if l.p < l.c.count && l.c[l.p] == 41 { l.p += 1 } }
                return d.has(name) ? 1 : 0
            }
            if id == "true" { return 1 }
            if id == "false" { return 0 }
            if let v = d.table[id], dp < 8 {
                let tv = v.trimmingCharacters(in: .whitespaces)
                if tv.isEmpty { return 0 }
                // 함수형 매크로 호출은 값 0 으로 취급 (식에서 쓰이지 않음)
                return evalExpr(tv, d, dp + 1)
            }
            return 0
        }
        l.p += 1
        return 0
    }

    // MARK: 조건부 컴파일 평탄화

    /// #if 계열을 평가해 활성 줄만 남긴다. #define/#undef 는 표에 반영하고 줄도 그대로 낸다. #pragma ctx_begin 만 남기고 나머지 #pragma/#extension/#version 은 버린다.
    static func flatten(_ text: String, _ d: PPDefines) -> String {
        struct Frame { var parentActive: Bool; var taken: Bool; var active: Bool }
        var stack: [Frame] = []
        var active = true
        var out = ""
        out.reserveCapacity(text.utf8.count)
        // 줄 이어붙이기(\) 처리
        var lines: [String] = []
        var acc = ""
        text.enumerateLines { l, _ in
            if l.hasSuffix("\\") { acc += l.dropLast() + " " } else { lines.append(acc + l); acc = "" }
        }
        if !acc.isEmpty { lines.append(acc) }
        for raw in lines {
            let t = raw.drop(while: { $0 == " " || $0 == "\t" })
            if t.hasPrefix("#") {
                let body = t.dropFirst().drop(while: { $0 == " " || $0 == "\t" })
                func word() -> (String, String) {
                    var w = ""; var i = body.startIndex
                    while i < body.endIndex, body[i].isLetter { w.append(body[i]); i = body.index(after: i) }
                    return (w, String(body[i...]).trimmingCharacters(in: .whitespaces))
                }
                let (w, rest) = word()
                switch w {
                case "if":
                    let pa = active
                    let v = pa && evalBool(rest, d)
                    stack.append(Frame(parentActive: pa, taken: v, active: v)); active = v
                case "ifdef":
                    let pa = active
                    let v = pa && d.has(rest.split(separator: " ").first.map(String.init) ?? rest)
                    stack.append(Frame(parentActive: pa, taken: v, active: v)); active = v
                case "ifndef":
                    let pa = active
                    let v = pa && !d.has(rest.split(separator: " ").first.map(String.init) ?? rest)
                    stack.append(Frame(parentActive: pa, taken: v, active: v)); active = v
                case "elif":
                    if var f = stack.popLast() {
                        if f.taken || !f.parentActive { f.active = false } else { let v = evalBool(rest, d); f.active = v; if v { f.taken = true } }
                        active = f.active; stack.append(f)
                    }
                case "else":
                    if var f = stack.popLast() {
                        if f.taken || !f.parentActive { f.active = false } else { f.active = true; f.taken = true }
                        active = f.active; stack.append(f)
                    }
                case "endif":
                    if let f = stack.popLast() { active = f.parentActive }
                case "define":
                    if active {
                        // 이름[(인자)] 값
                        var name = ""; var i = rest.startIndex
                        while i < rest.endIndex, rest[i].isLetter || rest[i].isNumber || rest[i] == "_" { name.append(rest[i]); i = rest.index(after: i) }
                        var val = String(rest[i...])
                        if !val.hasPrefix("(") { val = val.trimmingCharacters(in: .whitespaces) } else { val = "(fn)" }
                        d.set(name, val)
                        out += raw; out += "\n"
                    }
                case "undef":
                    if active { d.unset(rest); out += raw; out += "\n" }
                case "pragma":
                    if active && rest.hasPrefix("ctx_begin") { out += "#pragma ctx_begin\n" }
                case "error":
                    if active { out += raw; out += "\n" }
                default: break   // extension, version 등은 버린다
                }
                continue
            }
            if active { out += raw; out += "\n" }
        }
        return out
    }
}
