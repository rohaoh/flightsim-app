// 캐스케이드: 규칙 매칭, 인라인 style, var() 치환, inherit/initial/unset, 단축 속성 전개.
import Foundation

enum CSSCascade {
    static let inherited: Set<String> = [
        "color", "font-family", "font-size", "font-style", "font-weight", "line-height", "letter-spacing", "text-align", "text-transform",
        "white-space", "visibility", "cursor", "pointer-events", "user-select", "-webkit-user-select", "font-variant-numeric", "text-shadow",
        "word-break", "list-style", "fill", "stroke", "stroke-width", "stroke-linecap", "stroke-linejoin", "touch-action", "-webkit-tap-highlight-color",
    ]
    static func isInherited(_ n: String) -> Bool { return n.hasPrefix("--") || inherited.contains(n) }

    // ---- 값 치환 ----
    static func substVars(_ v0: String, _ custom: PropMap, depth: Int = 0) -> String {
        if !v0.utf8.contains(UInt8(ascii: "(")) { return v0 }
        var v = v0
        var guardN = 0
        while let r = v.range(of: "var(") , guardN < 40 {
            guardN += 1
            // 짝이 맞는 ')' 찾기
            var d = 0, end = r.upperBound; var idx = r.lowerBound
            var found = false
            while idx < v.endIndex { let ch = v[idx]; if ch == "(" { d += 1 } else if ch == ")" { d -= 1; if d == 0 { end = v.index(after: idx); found = true; break } }; idx = v.index(after: idx) }
            if !found { break }
            let inner = String(v[v.index(r.lowerBound, offsetBy: 4)..<v.index(before: end)])
            var name = inner, fb: String? = nil
            if let c = inner.firstIndex(of: ",") { name = String(inner[..<c]); fb = String(inner[inner.index(after: c)...]).trimmingCharacters(in: .whitespaces) }
            name = name.trimmingCharacters(in: .whitespaces)
            var rep = custom[name]
            if rep == nil { rep = fb ?? "" }
            if depth < 8 { rep = substVars(rep!, custom, depth: depth + 1) }
            v.replaceSubrange(r.lowerBound..<end, with: rep!)
        }
        return v
    }

    // ---- 단축 속성 ----
    static func box4(_ v: String) -> [String]? {
        let p = cssSplit(v, " "); if p.isEmpty { return nil }
        switch p.count { case 1: return [p[0], p[0], p[0], p[0]]; case 2: return [p[0], p[1], p[0], p[1]]; case 3: return [p[0], p[1], p[2], p[1]]; default: return Array(p.prefix(4)) }
    }
    static let borderStyles: Set<String> = ["none", "solid", "dashed", "dotted", "double", "hidden", "groove", "ridge", "inset", "outset"]
    static func isLenToken(_ t: String) -> Bool { guard let f = t.first else { return false }; return f.isNumber || f == "." || f == "-" || f == "+" || t.hasPrefix("calc(") || t.hasPrefix("min(") || t.hasPrefix("max(") || t.hasPrefix("clamp(") || t.hasPrefix("var(") }

    static func expand(_ name: String, _ v: String, into out: inout [(String, String)]) {
        let sides = ["top", "right", "bottom", "left"]
        switch name {
        case "margin", "padding":
            if let b = box4(v) { for (i, s) in sides.enumerated() { out.append((name + "-" + s, b[i])) } }
        case "inset":
            if let b = box4(v) { for (i, s) in sides.enumerated() { out.append((s, b[i])) } }
        case "border", "border-top", "border-right", "border-bottom", "border-left":
            let targets = name == "border" ? sides : [String(name.dropFirst(7))]
            var w = "medium", st = "none", col = "currentcolor"
            if v.trimmingCharacters(in: .whitespaces) == "none" || v.trimmingCharacters(in: .whitespaces) == "0" { w = "0"; st = "none" }
            else {
                for t in cssSplit(v, " ") { if borderStyles.contains(t) { st = t } else if isLenToken(t) || t == "thin" || t == "medium" || t == "thick" { w = t } else { col = t } }
            }
            for s in targets { out.append(("border-\(s)-width", w)); out.append(("border-\(s)-style", st)); out.append(("border-\(s)-color", col)) }
        case "border-width": if let b = box4(v) { for (i, s) in sides.enumerated() { out.append(("border-\(s)-width", b[i])) } }
        case "border-style": if let b = box4(v) { for (i, s) in sides.enumerated() { out.append(("border-\(s)-style", b[i])) } }
        case "border-color": if let b = box4(v) { for (i, s) in sides.enumerated() { out.append(("border-\(s)-color", b[i])) } }
        case "border-radius":
            let main = v.components(separatedBy: "/")[0]
            if let b = box4(main) { let cs = ["top-left", "top-right", "bottom-right", "bottom-left"]; for (i, c) in cs.enumerated() { out.append(("border-\(c)-radius", b[i])) } }
        case "gap": let p = cssSplit(v, " "); out.append(("row-gap", p.first ?? "0")); out.append(("column-gap", p.count > 1 ? p[1] : (p.first ?? "0")))
        case "overflow": let p = cssSplit(v, " "); out.append(("overflow-x", p.first ?? "visible")); out.append(("overflow-y", p.count > 1 ? p[1] : (p.first ?? "visible")))
        case "flex":
            let p = cssSplit(v, " ")
            if v == "none" { out.append(("flex-grow", "0")); out.append(("flex-shrink", "0")); out.append(("flex-basis", "auto")) }
            else if v == "auto" { out.append(("flex-grow", "1")); out.append(("flex-shrink", "1")); out.append(("flex-basis", "auto")) }
            else if p.count == 1 { if Double(p[0]) != nil { out.append(("flex-grow", p[0])); out.append(("flex-shrink", "1")); out.append(("flex-basis", "0px")) } else { out.append(("flex-grow", "1")); out.append(("flex-shrink", "1")); out.append(("flex-basis", p[0])) } }
            else if p.count == 2 { out.append(("flex-grow", p[0])); if Double(p[1]) != nil { out.append(("flex-shrink", p[1])); out.append(("flex-basis", "0px")) } else { out.append(("flex-shrink", "1")); out.append(("flex-basis", p[1])) } }
            else if p.count >= 3 { out.append(("flex-grow", p[0])); out.append(("flex-shrink", p[1])); out.append(("flex-basis", p[2])) }
        case "flex-flow":
            for t in cssSplit(v, " ") { if t.hasPrefix("row") || t.hasPrefix("column") { out.append(("flex-direction", t)) } else { out.append(("flex-wrap", t)) } }
        case "font":
            // [style] [variant] [weight] size[/line-height] family
            let toks = cssSplit(v, " "); var i = 0
            var style = "normal", weight = "normal"
            while i < toks.count {
                let t = toks[i]
                if t == "italic" || t == "oblique" { style = t; i += 1; continue }
                if t == "normal" || t == "small-caps" { i += 1; continue }
                if t == "bold" || t == "bolder" || t == "lighter" || (Int(t) != nil && Int(t)! >= 1 && Int(t)! <= 1000) { weight = t; i += 1; continue }
                break
            }
            if i < toks.count {
                var sz = toks[i]; var lh = "normal"
                if let sl = splitSlash(sz) { sz = sl.0; lh = sl.1 }
                else if i + 1 < toks.count, toks[i + 1].hasPrefix("/") { lh = String(toks[i + 1].dropFirst()); if lh.isEmpty, i + 2 < toks.count { lh = toks[i + 2]; i += 1 }; i += 1 }
                i += 1
                out.append(("font-style", style)); out.append(("font-weight", weight)); out.append(("font-size", sz)); out.append(("line-height", lh))
                out.append(("font-family", toks[min(i, toks.count)...].joined(separator: " ")))
            }
        case "background": expandBackground(v, &out)
        case "outline":
            var w = "medium", st = "none", col = "currentcolor"
            for t in cssSplit(v, " ") { if borderStyles.contains(t) { st = t } else if isLenToken(t) { w = t } else { col = t } }
            out.append(("outline-width", w)); out.append(("outline-style", st)); out.append(("outline-color", col))
        case "grid-column", "grid-row":
            let p = v.components(separatedBy: "/").map { $0.trimmingCharacters(in: .whitespaces) }
            out.append((name + "-start", p[0])); out.append((name + "-end", p.count > 1 ? p[1] : "auto"))
        case "place-items": let p = cssSplit(v, " "); out.append(("align-items", p[0])); out.append(("justify-items", p.count > 1 ? p[1] : p[0]))
        case "-webkit-backdrop-filter": out.append(("backdrop-filter", v))
        case "-webkit-user-select": out.append(("user-select", v))
        case "-webkit-mask": out.append(("mask", v))
        case "-webkit-background-clip": out.append(("background-clip", v))
        default: out.append((name, v))
        }
    }
    static func splitSlash(_ s: String) -> (String, String)? {
        var d = 0; let c = Array(s)
        for (i, ch) in c.enumerated() { if ch == "(" { d += 1 } else if ch == ")" { d -= 1 } else if ch == "/" && d == 0 { return (String(c[..<i]), String(c[(i + 1)...])) } }
        return nil
    }
    static func expandBackground(_ v: String, _ out: inout [(String, String)]) {
        let layers = cssSplit(v, ",")
        var imgs: [String] = [], poss: [String] = [], sizes: [String] = [], reps: [String] = [], color = "transparent"
        let repKw: Set<String> = ["repeat", "no-repeat", "repeat-x", "repeat-y", "space", "round"]
        let posKw: Set<String> = ["left", "right", "top", "bottom", "center"]
        for (li, l) in layers.enumerated() {
            var img = "none", pos = "0% 0%", size = "auto", rep = "repeat"
            var toks = cssSplit(l, " ")
            // "pos/size" 토큰 처리: 슬래시 앞뒤 공백 정규화
            var j = 0; var posToks: [String] = [], sizeToks: [String] = []; var inSize = false
            toks = toks.flatMap { t -> [String] in
                if t.hasPrefix("url(") || t.contains("gradient(") || t.hasPrefix("var(") { return [t] }
                if t.contains("/") && !t.contains("(") { let p = t.components(separatedBy: "/"); return [p[0], "/", p[1]].filter { !$0.isEmpty } }
                if t.contains("/") && t.hasPrefix("calc") == false { return [t] }
                return [t]
            }
            while j < toks.count {
                let t = toks[j]; j += 1
                if t == "/" { inSize = true; continue }
                if t.hasPrefix("url(") || t.contains("gradient(") || t == "none" { img = t; inSize = false; continue }
                if t.hasPrefix("var(") && !isLenToken(String(t.dropFirst(4))) { img = t; continue }
                if repKw.contains(t) { rep = t; continue }
                if inSize { sizeToks.append(t); continue }
                if posKw.contains(t) || (isLenToken(t) && !t.hasPrefix("var(")) { posToks.append(t); continue }
                if li == layers.count - 1 { color = t } 
            }
            if !posToks.isEmpty { pos = posToks.joined(separator: " ") }
            if !sizeToks.isEmpty { size = sizeToks.joined(separator: " ") }
            imgs.append(img); poss.append(pos); sizes.append(size); reps.append(rep)
        }
        out.append(("background-color", color)); out.append(("background-image", imgs.joined(separator: ", ")))
        out.append(("background-position", poss.joined(separator: ", "))); out.append(("background-size", sizes.joined(separator: ", "))); out.append(("background-repeat", reps.joined(separator: ", ")))
    }

    // ---- 요소 스타일 계산 ----
    /// 요소의 최종 속성. parent: 부모 계산 결과.
    static var expandMemo: [String: [(String, String)]] = [:]
    static func compute(_ e: El, parent: PropMap?, sheets: StyleSheetSet, pseudo: String? = nil, extra: [CSSDecl] = []) -> PropMap {
        struct Cand { var d: CSSDecl; var imp: Bool; var spec: Int; var order: Int }
        var cands: [Cand] = []
        for r in sheets.candidates(for: e) {
            if r.pseudoEl != pseudo { continue }
            if !r.media.isEmpty && !MediaEval.eval(r.media) { continue }
            if !CSSMatch.match(r.sel, e) { continue }
            for d in r.decls { cands.append(Cand(d: d, imp: d.important, spec: r.spec, order: r.order)) }
        }
        if pseudo == nil {
            let inl = e.style
            for (i, k) in inl.order.enumerated() {
                guard var v = inl.props[k] else { continue }
                var imp = false
                if let r = v.range(of: "!") , v[r.lowerBound...].replacingOccurrences(of: " ", with: "") == "!important" { v = String(v[..<r.lowerBound]).trimmingCharacters(in: .whitespaces); imp = true }
                cands.append(Cand(d: CSSDecl(name: k, value: v, important: imp), imp: imp, spec: 1_000_000, order: 1_000_000 + i))
            }
        }
        for (i, d) in extra.enumerated() { cands.append(Cand(d: d, imp: d.important, spec: 2_000_000, order: 2_000_000 + i)) }
        cands.sort { a, b in a.imp != b.imp ? !a.imp : (a.spec != b.spec ? a.spec < b.spec : a.order < b.order) }
        // 1) 사용자 지정 속성(--x) 먼저: 부모 것을 상속
        var custom: PropMap = [:]
        if let p = parent { for (k, v) in p where k.hasPrefix("--") { custom[k] = v } }
        for c in cands where c.d.name.hasPrefix("--") { custom[c.d.name] = substVars(c.d.value, custom) }
        // 2) 일반 속성
        var out: PropMap = custom
        if let p = parent { for (k, v) in p where isInherited(k) && !k.hasPrefix("--") { out[k] = v } }
        for c in cands where !c.d.name.hasPrefix("--") {
            let val = substVars(c.d.value, custom)
            let ek = c.d.name + "\u{1}" + val
            var items: [(String, String)]
            if let m = expandMemo[ek] { items = m } else {
                items = []
                expand(c.d.name, val, into: &items)
                if expandMemo.count > 20000 { expandMemo.removeAll() }
                expandMemo[ek] = items
            }
            for (n, v) in items {
                switch v {
                case "inherit": if let pv = parent?[n] { out[n] = pv } else { out[n] = nil }
                case "initial": out[n] = nil
                case "unset": if isInherited(n) { if let pv = parent?[n] { out[n] = pv } else { out[n] = nil } } else { out[n] = nil }
                default: out[n] = v
                }
            }
        }
        return out
    }
}
