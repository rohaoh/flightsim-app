// 레이아웃: 블록 / 인라인(줄 나누기) / 플렉스 / 그리드 / 절대·고정 배치.
import Foundation

final class UILayout {
    var vw = 1280.0, vh = 800.0
    var root: Box!
    var fixedList: [Box] = []
    var replacedSize: (Box) -> (Double, Double)? = { _ in nil }   // 캔버스/이미지 등 고유 크기

    // MARK: 진입
    func layout(root: Box, vw: Double, vh: Double) {
        self.root = root; self.vw = vw; self.vh = vh
        root.style.position = root.style.position == .staticP ? .relative : root.style.position
        let cbH = vh
        layoutBlockLevel(root, cbW: vw, cbH: cbH, forceW: vw, forceH: nil, parentIsFlex: false)
        root.x = 0; root.y = 0
        placeAbs(root, cbW: root.w, cbH: root.h)
    }

    // MARK: 도우미
    func ctx(_ b: Box, base: Double?) -> LenCtx { var c = b.style.ctx; c.percentBase = base; return c }
    func hPad(_ b: Box) -> Double { return b.style.padding.l + b.style.padding.r + b.style.border.l.w + b.style.border.r.w }
    func vPad(_ b: Box) -> Double { return b.style.padding.t + b.style.padding.b + b.style.border.t.w + b.style.border.b.w }
    func resolve(_ l: Len, _ b: Box, base: Double?) -> Double? { return l.resolve(base, b.style.ctx) }
    func clampW(_ b: Box, _ cw: Double, cbW: Double?) -> Double {
        // cw: 내용 너비 -> min/max 적용
        var w = cw
        let extra = b.style.boxSizingBorder ? hPad(b) : 0
        if let mx = resolve(b.style.maxW, b, base: cbW) { w = Swift.min(w, mx - extra) }
        if let mn = resolve(b.style.minW, b, base: cbW) { w = Swift.max(w, mn - extra) }
        return Swift.max(0, w)
    }
    func clampH(_ b: Box, _ ch: Double, cbH: Double?) -> Double {
        var h = ch
        let extra = b.style.boxSizingBorder ? vPad(b) : 0
        if let mx = resolve(b.style.maxH, b, base: cbH) { h = Swift.min(h, mx - extra) }
        if let mn = resolve(b.style.minH, b, base: cbH) { h = Swift.max(h, mn - extra) }
        return Swift.max(0, h)
    }
    func isWS(_ s: String) -> Bool { return s.unicodeScalars.allSatisfy { $0 == " " || $0 == "\n" || $0 == "\t" || $0 == "\r" } }

    // MARK: 고유(내용) 너비
    func maxContent(_ b: Box) -> Double {
        if b.isText { return b.style.whiteSpace.hasPrefix("pre") ? b.text.split(separator: "\n", omittingEmptySubsequences: false).map { textWidth(String($0), b.style) }.max() ?? 0 : textWidth(collapse(b.text, b.style, trimEdges: false), b.style) }
        if let r = b.replaced { return replacedBox(b, r).0 }
        let inner = maxContentInner(b)
        return inner + hPad(b)
    }
    func minContent(_ b: Box) -> Double {
        if b.isText { var m = 0.0; for w in b.text.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }) { m = Swift.max(m, textWidth(String(w), b.style)) }; return b.style.wordBreakAll ? (b.text.unicodeScalars.map { textWidth(String($0), b.style) }.max() ?? 0) : m }
        if let r = b.replaced { return replacedBox(b, r).0 }
        return minContentInner(b) + hPad(b)
    }
    private func specifiedOuter(_ b: Box, _ mc: Double) -> Double {
        // 지정 너비(px)가 있으면 그것을 쓰고, 없으면 내용 너비
        if case .px(let v) = b.style.width { return v + (b.style.boxSizingBorder ? 0 : hPad(b)) }
        if case .calc(let s) = b.style.width, let v = CSSLen.parse(s, b.style.ctx) { return v + (b.style.boxSizingBorder ? 0 : hPad(b)) }
        return mc
    }
    private func outerMax(_ k: Box) -> Double {
        if !k.inFlow { return 0 }
        let m = k.style.margin.l + k.style.margin.r
        let mc = k.isText ? maxContent(k) : (k.replaced != nil ? replacedBox(k, k.replaced!).0 : maxContent(k))
        var w = k.isText ? mc : specifiedOuter(k, mc)
        if let mx = resolve(k.style.maxW, k, base: nil) { w = Swift.min(w, mx + (k.style.boxSizingBorder ? 0 : hPad(k))) }
        if let mn = resolve(k.style.minW, k, base: nil) { w = Swift.max(w, mn + (k.style.boxSizingBorder ? 0 : hPad(k))) }
        return w + m
    }
    private func outerMin(_ k: Box) -> Double {
        if !k.inFlow { return 0 }
        let m = k.style.margin.l + k.style.margin.r
        if case .px(let v) = k.style.width { return v + (k.style.boxSizingBorder ? 0 : hPad(k)) + m }
        return minContent(k) + m
    }
    func maxContentInner(_ b: Box) -> Double {
        switch b.style.display {
        case .flex, .inlineFlex:
            let kids = flexKids(b); let row = !b.style.flexDir.hasPrefix("column")
            if row { var s = 0.0; for k in kids { s += flexOuterMax(k) }; return s + Double(Swift.max(0, kids.count - 1)) * b.style.colGap }
            return kids.map { flexOuterMax($0) }.max() ?? 0
        case .grid, .inlineGrid:
            return gridIntrinsic(b, max: true)
        default:
            // 블록/인라인 혼합: 줄 단위로 합산
            var best = 0.0, cur = 0.0
            for k in b.kids {
                if k.isText {
                    if k.style.whiteSpace.hasPrefix("pre") { for (i, ln) in k.text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() { if i > 0 { best = Swift.max(best, cur); cur = 0 }; cur += textWidth(String(ln), k.style) } }
                    else { cur += textWidth(collapse(k.text, k.style, trimEdges: false), k.style) }
                }
                else if !k.inFlow { continue }
                else if k.isBlockLevel { best = Swift.max(best, cur); cur = 0; best = Swift.max(best, outerMax(k)) }
                else if k.style.display == .inline && k.replaced == nil && k.el?.tag != "br" { cur += maxContentInner(k) + hPad(k) + k.style.margin.l + k.style.margin.r }
                else if k.el?.tag == "br" { best = Swift.max(best, cur); cur = 0 }
                else { cur += outerMax(k) }
            }
            return Swift.max(best, cur)
        }
    }
    func minContentInner(_ b: Box) -> Double {
        switch b.style.display {
        case .flex, .inlineFlex:
            let kids = flexKids(b); let row = !b.style.flexDir.hasPrefix("column")
            if row && b.style.flexWrap == "nowrap" { var s = 0.0; for k in kids { s += flexOuterMin(k) }; return s + Double(Swift.max(0, kids.count - 1)) * b.style.colGap }
            return kids.map { flexOuterMin($0) }.max() ?? 0
        case .grid, .inlineGrid: return gridIntrinsic(b, max: false)
        default:
            var best = 0.0
            for k in b.kids {
                if k.isText { best = Swift.max(best, minContent(k)) }
                else if !k.inFlow { continue }
                else if k.style.display == .inline && k.replaced == nil { best = Swift.max(best, minContentInner(k) + hPad(k)) }
                else { best = Swift.max(best, outerMin(k)) }
            }
            return best
        }
    }
    func flexOuterMax(_ k: Box) -> Double { if k.isText { return maxContent(k) }; return outerMax(k) }
    func flexOuterMin(_ k: Box) -> Double {
        if k.isText { return minContent(k) }
        // flex 항목의 최소 크기: min-width 지정이 없으면 내용 최소
        return outerMin(k)
    }

    // MARK: 대체 요소 크기
    func replacedBox(_ b: Box, _ kind: String) -> (Double, Double) {
        let st = b.style
        let e = b.el
        var iw = 0.0, ih = 0.0
        switch kind {
        case "canvas":
            iw = Double(e?.attrs["width"] ?? "") ?? Double(e?.canvasRef?.width ?? 300); ih = Double(e?.attrs["height"] ?? "") ?? Double(e?.canvasRef?.height ?? 150)
        case "svg":
            var svgContext = st.ctx
            svgContext.percentBase = b.parent?.contentW
            iw = CSSLen.parse(e?.attrs["width"] ?? "", svgContext) ?? 300
            svgContext.percentBase = b.parent?.contentH
            ih = CSSLen.parse(e?.attrs["height"] ?? "", svgContext) ?? 150
            if e?.attrs["width"] == nil, e?.attrs["height"] == nil, let vb = e?.attrs["viewBox"] { let p = vb.split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }; if p.count == 4 { iw = p[2]; ih = p[3] } }
        case "img", "video":
            if let r = replacedSize(b) { iw = r.0; ih = r.1 } else { iw = Double(e?.attrs["width"] ?? "") ?? 0; ih = Double(e?.attrs["height"] ?? "") ?? 0 }
        case "select":
            var t = ""; var mw = 0.0
            for o in (e?.querySelectorAll("option") ?? []) { mw = Swift.max(mw, textWidth(o.textContent, st)) ; if o.selected { t = o.textContent } }
            _ = t; iw = mw + 28 + hPad(b); ih = lineHeightOf(st) + vPad(b)
            if let sw = resolve(st.width, b, base: nil) { iw = sw + (st.boxSizingBorder ? 0 : hPad(b)) }
            if let sh = resolve(st.height, b, base: nil) { ih = sh + (st.boxSizingBorder ? 0 : vPad(b)) }
            return (iw, ih)
        case "input", "textarea":
            let ty = e?.attrs["type"] ?? "text"
            if ty == "range" || ty == "checkbox" || ty == "radio" { iw = 0; ih = 0 }
            else if kind == "textarea" { iw = 180; ih = 40 } else { iw = 150; ih = lineHeightOf(st) + vPad(b) }
            if ty != "range", ty != "checkbox", ty != "radio" { let sz = Double(e?.attrs["size"] ?? "") ?? 20; iw = sz * st.fontSize * 0.55 + hPad(b) }
        default: break
        }
        // CSS 지정 크기
        let ws = resolve(st.width, b, base: b.parent.map { $0.contentW }), hs = resolve(st.height, b, base: nil)
        let extraW = st.boxSizingBorder ? 0 : hPad(b), extraH = st.boxSizingBorder ? 0 : vPad(b)
        if kind == "input" || kind == "textarea" {
            if let w = ws { iw = w + extraW } else if (e?.attrs["type"] ?? "text") == "range" { iw = 129 } else if (e?.attrs["type"] ?? "text") == "checkbox" { iw = 13 }
            if let h = hs { ih = h + extraH } else if (e?.attrs["type"] ?? "text") == "range" { ih = 16 } else if (e?.attrs["type"] ?? "text") == "checkbox" { ih = 13 }
            return (iw, ih)
        }
        let ratio = ih > 0 ? iw / ih : 1
        if let w = ws, let h = hs { return (w + extraW, h + extraH) }
        if let w = ws { return (w + extraW, (ih > 0 ? w / ratio : 0) + extraH) }
        if let h = hs { return ((ih > 0 ? h * ratio : iw) + extraW, h + extraH) }
        if st.aspect != nil, iw == 0 { return (0, 0) }
        return (iw, ih)
    }

    // MARK: 텍스트 정리
    func collapse(_ t: String, _ st: Style, trimEdges: Bool) -> String {
        var s = t
        if st.textTransform == "uppercase" { s = s.uppercased() } else if st.textTransform == "lowercase" { s = s.lowercased() } else if st.textTransform == "capitalize" { s = s.capitalized }
        if st.whiteSpace == "pre" || st.whiteSpace == "pre-wrap" { return s }
        var out = ""; var prevSpace = false
        for ch in s {
            if ch == " " || ch == "\n" || ch == "\t" || ch == "\r" { if !prevSpace { out.append(" "); prevSpace = true } }
            else { out.append(ch); prevSpace = false }
        }
        if trimEdges { out = out.trimmingCharacters(in: CharacterSet(charactersIn: " ")) }
        return out
    }
}
