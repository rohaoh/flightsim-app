// 스타일시트 파서 + 선택자 매칭 + 캐스케이드(상속/var()/단축 속성 전개).
import Foundation

typealias PropMap = [String: String]

struct CSSDecl { var name: String; var value: String; var important: Bool }

final class CSSRuleEntry {
    var sel: Selector
    var spec: Int
    var pseudoEl: String?          // "before" / "after"
    var decls: [CSSDecl]
    var order: Int
    var media: [String]            // 이 규칙이 적용되는 미디어 조건(모두 만족해야 함)
    init(sel: Selector, spec: Int, pseudoEl: String?, decls: [CSSDecl], order: Int, media: [String]) { self.sel = sel; self.spec = spec; self.pseudoEl = pseudoEl; self.decls = decls; self.order = order; self.media = media }
}
struct CSSKeyframe { var pct: Double; var decls: [CSSDecl] }

/// 문서 전체 스타일시트 (여러 파일을 순서대로 합친다)
final class StyleSheetSet {
    var rules: [CSSRuleEntry] = []
    var keyframes: [String: [CSSKeyframe]] = [:]
    // 가장 오른쪽 선택자 요소로 색인
    var byId: [String: [CSSRuleEntry]] = [:], byClass: [String: [CSSRuleEntry]] = [:], byTag: [String: [CSSRuleEntry]] = [:], anyRules: [CSSRuleEntry] = []
    private var nextOrder = 0

    func add(css: String) {
        let t = StyleSheetSet.stripComments(css)
        parseBlock(Array(t), 0, t.count, media: [])
    }
    static func stripComments(_ s: String) -> String {
        var out = ""; let c = Array(s); var i = 0
        while i < c.count {
            if c[i] == "/" && i + 1 < c.count && c[i + 1] == "*" { i += 2; while i + 1 < c.count && !(c[i] == "*" && c[i + 1] == "/") { i += 1 }; i += 2; continue }
            out.append(c[i]); i += 1
        }
        return out
    }
    private func matchBrace(_ c: [Character], _ open: Int) -> Int {
        var d = 0, i = open, q: Character? = nil
        while i < c.count {
            let ch = c[i]
            if let qq = q { if ch == qq { q = nil } } else if ch == "\"" || ch == "'" { q = ch } else if ch == "{" { d += 1 } else if ch == "}" { d -= 1; if d == 0 { return i } }
            i += 1
        }
        return c.count - 1
    }
    private func parseBlock(_ c: [Character], _ from: Int, _ to: Int, media: [String]) {
        var i = from
        while i < to {
            while i < to && (c[i] == " " || c[i] == "\n" || c[i] == "\t" || c[i] == "\r") { i += 1 }
            if i >= to { break }
            var j = i; var q: Character? = nil
            while j < to { let ch = c[j]; if let qq = q { if ch == qq { q = nil } } else if ch == "\"" || ch == "'" { q = ch } else if ch == "{" || ch == ";" { break }; j += 1 }
            if j >= to { break }
            let head = String(c[i..<j]).trimmingCharacters(in: .whitespacesAndNewlines)
            if c[j] == ";" { i = j + 1; continue }          // @import 등
            let end = matchBrace(c, j)
            if head.hasPrefix("@media") {
                let cond = String(head.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                parseBlock(c, j + 1, end, media: media + [cond])
            } else if head.hasPrefix("@keyframes") || head.hasPrefix("@-webkit-keyframes") {
                let name = head.split(separator: " ").last.map(String.init) ?? ""
                keyframes[name] = parseKeyframes(Array(c[(j + 1)..<end]))
            } else if head.hasPrefix("@") {
                // @supports / @font-face 등은 건너뜀
            } else {
                let decls = StyleSheetSet.parseDecls(String(c[(j + 1)..<end]))
                for s in Selector.splitTop(head, ",") {
                    let t = s.trimmingCharacters(in: .whitespacesAndNewlines); if t.isEmpty { continue }
                    var sels = Selector.parseOne(t)
                    var pe: String? = nil
                    if var last = sels.parts.last {
                        if let k = last.p.pseudo.firstIndex(where: { $0 == "before" || $0 == "after" }) { pe = last.p.pseudo[k]; last.p.pseudo.remove(at: k); sels.parts[sels.parts.count - 1] = last }
                    }
                    let r = CSSRuleEntry(sel: sels, spec: StyleSheetSet.specificity(sels), pseudoEl: pe, decls: decls, order: nextOrder, media: media)
                    nextOrder += 1; rules.append(r); index(r)
                }
            }
            i = end + 1
        }
    }
    private func parseKeyframes(_ c: [Character]) -> [CSSKeyframe] {
        var out: [CSSKeyframe] = []; var i = 0
        while i < c.count {
            while i < c.count && (c[i] == " " || c[i] == "\n" || c[i] == "\t") { i += 1 }
            var j = i; while j < c.count && c[j] != "{" { j += 1 }
            if j >= c.count { break }
            let head = String(c[i..<j]).trimmingCharacters(in: .whitespaces)
            let end = matchBrace(c, j)
            let decls = StyleSheetSet.parseDecls(String(c[(j + 1)..<end]))
            for h in head.split(separator: ",") {
                let k = h.trimmingCharacters(in: .whitespaces)
                let pct = k == "from" ? 0 : k == "to" ? 100 : (Double(k.replacingOccurrences(of: "%", with: "")) ?? 0)
                out.append(CSSKeyframe(pct: pct, decls: decls))
            }
            i = end + 1
        }
        return out.sorted { $0.pct < $1.pct }
    }
    static func parseDecls(_ s: String) -> [CSSDecl] {
        var out: [CSSDecl] = []
        for d in cssSplit(s, ";") {
            guard let k = d.firstIndex(of: ":") else { continue }
            let name = d[..<k].trimmingCharacters(in: .whitespaces).lowercased()
            var val = d[d.index(after: k)...].trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty { continue }
            var imp = false
            if let r = val.range(of: "!important", options: [.caseInsensitive, .backwards]) { imp = true; val = String(val[..<r.lowerBound]).trimmingCharacters(in: .whitespaces) }
            out.append(CSSDecl(name: name.hasPrefix("--") ? String(d[..<k].trimmingCharacters(in: .whitespaces)) : name, value: val, important: imp))
        }
        return out
    }
    static func specificity(_ s: Selector) -> Int {
        var a = 0, b = 0, c = 0
        for (_, p) in s.parts {
            if p.id != nil { a += 1 }
            b += p.classes.count + p.attrs.count + p.pseudo.count + p.notSel.count
            if p.tag != nil { c += 1 }
        }
        return a * 10000 + b * 100 + c
    }
    private func index(_ r: CSSRuleEntry) {
        guard let last = r.sel.parts.last?.p else { return }
        if let id = last.id { byId[id, default: []].append(r) }
        else if let c = last.classes.first { byClass[c, default: []].append(r) }
        else if let t = last.tag { byTag[t, default: []].append(r) }
        else { anyRules.append(r) }
    }
    func candidates(for e: El) -> [CSSRuleEntry] {
        var out = anyRules
        if let l = byId[e.id], !e.id.isEmpty { out += l }
        for c in e.classes.items { if let l = byClass[c] { out += l } }
        if let l = byTag[e.tag] { out += l }
        return out
    }
}

// MARK: 상태 / 매칭

enum UIState {
    static var hover: El? = nil
    static var active: El? = nil
    static func isDesc(_ e: El, of top: El?) -> Bool { var n: El? = top; while let x = n { if x === e { return true }; n = x.parent }; return false }
}

enum CSSMatch {
    static func part(_ p: SelPart, _ e: El) -> Bool {
        if let t = p.tag, e.tag != t { return false }
        if let id = p.id, e.id != id { return false }
        for c in p.classes where !e.classes.contains(c) { return false }
        for (n, op, v) in p.attrs {
            guard let av = e.getAttribute(n) else { return false }
            guard let o = op else { continue }
            switch o {
            case "=": if av != v { return false }
            case "^=": if !av.hasPrefix(v) { return false }
            case "$=": if !av.hasSuffix(v) { return false }
            case "*=": if !av.contains(v) { return false }
            case "~=": if !av.split(separator: " ").contains(where: { $0 == v }) { return false }
            case "|=": if !(av == v || av.hasPrefix(v + "-")) { return false }
            default: break
            }
        }
        for ps in p.pseudo {
            switch ps {
            case "first-child": if e.parent?.children.first !== e { return false }
            case "last-child": if e.parent?.children.last !== e { return false }
            case "checked": if !e.checked { return false }
            case "disabled": if !e.disabled { return false }
            case "enabled": if e.disabled { return false }
            case "hover": if !UIState.isDesc(e, of: UIState.hover) { return false }
            case "active": if !UIState.isDesc(e, of: UIState.active) { return false }
            case "focus": if document.activeElement !== e { return false }
            case "focus-within": if !UIState.isDesc(e, of: document.activeElement) { return false }
            case "empty": if !e.kids.isEmpty { return false }
            case "root": if e !== document.documentElement { return false }
            case "first-of-type": if e.parent?.children.first(where: { $0.tag == e.tag }) !== e { return false }
            case "last-of-type": if e.parent?.children.last(where: { $0.tag == e.tag }) !== e { return false }
            default: break
            }
        }
        for n in p.notSel where part(n, e) { return false }
        return true
    }
    static func match(_ s: Selector, _ e: El) -> Bool {
        func rec(_ idx: Int, _ el: El) -> Bool {
            guard part(s.parts[idx].p, el) else { return false }
            if idx == 0 { return true }
            let comb = s.parts[idx].comb
            switch comb {
            case ">": if let p = el.parent, !p.isText { return rec(idx - 1, p) }; return false
            case "+":
                if let p = el.parent { let k = p.children; if let i = k.firstIndex(where: { $0 === el }), i > 0 { return rec(idx - 1, k[i - 1]) } }; return false
            case "~":
                if let p = el.parent { let k = p.children; if let i = k.firstIndex(where: { $0 === el }) { for j in 0..<i where rec(idx - 1, k[j]) { return true } } }; return false
            default:
                var n = el.parent; while let x = n { if rec(idx - 1, x) { return true }; n = x.parent }; return false
            }
        }
        if s.parts.isEmpty { return false }
        return rec(s.parts.count - 1, e)
    }
}

// MARK: 미디어 쿼리

enum MediaEval {
    static var vw = 1280.0, vh = 800.0, coarse = false
    static func eval(_ conds: [String]) -> Bool { return conds.allSatisfy { evalOne($0) } }
    static func evalOne(_ c0: String) -> Bool {
        let c = c0.lowercased()
        for alt in c.split(separator: ",") {
            var ok = true
            for f in alt.components(separatedBy: "and") {
                let t = f.trimmingCharacters(in: .whitespaces)
                if t == "screen" || t == "all" || t.isEmpty { continue }
                guard t.hasPrefix("("), t.hasSuffix(")") else { if t == "print" { ok = false }; continue }
                let body = String(t.dropFirst().dropLast()); let kv = body.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                let k = kv[0], v = kv.count > 1 ? kv[1] : ""
                func px() -> Double { var lc = LenCtx(); lc.vw = vw; lc.vh = vh; return CSSLen.parse(v, lc) ?? 0 }
                switch k {
                case "max-width": if !(vw <= px()) { ok = false }
                case "min-width": if !(vw >= px()) { ok = false }
                case "max-height": if !(vh <= px()) { ok = false }
                case "min-height": if !(vh >= px()) { ok = false }
                case "orientation": if (v == "landscape") != (vw >= vh) { ok = false }
                case "pointer", "any-pointer": if (v == "coarse") != coarse { ok = false }
                case "hover", "any-hover": if (v == "hover") == coarse { ok = false }
                case "prefers-reduced-motion": if v != "no-preference" { ok = false }
                default: break
                }
            }
            if ok { return true }
        }
        return false
    }
}
