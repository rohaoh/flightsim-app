// 박스 트리: DOM + 스타일시트 -> Box (스타일 적용 결과). 텍스트 측정 프로토콜.
import Foundation

struct FontKey: Hashable { var family: String; var size: Double; var weight: Double; var italic: Bool }
struct FontMetrics { var ascent: Double, descent: Double, leading: Double }
protocol TextMeasurer {
    func width(_ s: String, _ f: FontKey, _ letterSpacing: Double) -> Double
    func metrics(_ f: FontKey) -> FontMetrics
}
/// 글꼴 엔진 없이 쓰는 근사 측정 (리눅스 시험 실행용)
struct ApproxText: TextMeasurer {
    func width(_ s: String, _ f: FontKey, _ ls: Double) -> Double {
        var w = 0.0
        for u in s.unicodeScalars {
            let v = u.value
            if v >= 0x1100 && (v < 0x1200 || (v >= 0x2E80 && v < 0xA000) || (v >= 0xAC00 && v < 0xD7B0) || (v >= 0xFF00 && v < 0xFF61)) { w += f.size }
            else if v == 32 { w += f.size * 0.3 }
            else if v >= 48 && v <= 57 { w += f.size * 0.56 }
            else if v >= 65 && v <= 90 { w += f.size * 0.64 }
            else { w += f.size * 0.52 }
            w += ls
        }
        return w * (f.weight >= 600 ? 1.04 : 1)
    }
    func metrics(_ f: FontKey) -> FontMetrics { return FontMetrics(ascent: f.size * 0.93, descent: f.size * 0.27, leading: 0) }
}
var uiText: TextMeasurer = ApproxText()
private var widthCache: [String: Double] = [:]
func textWidth(_ s: String, _ st: Style) -> Double {
    // CoreText treats a zero size as its default font, unlike CSS icon-only labels.
    if st.fontSize <= 0 { return 0 }
    let k = st.fontFamily + "|" + String(st.fontSize) + "|" + String(st.fontWeight) + (st.fontItalic ? "i" : "") + "|" + String(st.letterSpacing) + "|" + s
    if let w = widthCache[k] { return w }
    if widthCache.count > 40000 { widthCache.removeAll() }
    let w = uiText.width(s, FontKey(family: st.fontFamily, size: st.fontSize, weight: st.fontWeight, italic: st.fontItalic), st.letterSpacing)
    widthCache[k] = w; return w
}
func fontMetrics(_ st: Style) -> FontMetrics { return uiText.metrics(FontKey(family: st.fontFamily, size: st.fontSize, weight: st.fontWeight, italic: st.fontItalic)) }
func lineHeightOf(_ st: Style) -> Double { if let l = st.lineHeight { return l }; let m = fontMetrics(st); return m.ascent + m.descent + m.leading }

/// 한 줄 안의 글자 조각 (부모 블록 좌표, 테두리 상자 원점 기준)
struct TextFrag { var x: Double, y: Double, w: Double, h: Double, baseline: Double, text: String; unowned var box: Box }
/// 인라인 요소(배경/테두리가 있는 span 등)의 한 줄 조각
struct InlinePiece { var x0: Double, x1: Double, y0: Double, y1: Double; unowned var box: Box }

final class Box {
    var el: El?
    var text = ""
    var isText = false
    var anon = false
    var pseudo: String? = nil
    var style: Style
    var kids: [Box] = []
    weak var parent: Box?
    // 결과 (부모 상자의 테두리 상자 원점 기준)
    var x = 0.0, y = 0.0, w = 0.0, h = 0.0
    var frags: [TextFrag] = []
    var pieces: [InlinePiece] = []
    var baseline: Double? = nil           // 첫/마지막 줄 기준선 (테두리 상자 위 기준)
    var contentW = 0.0, contentH = 0.0    // 내용 크기
    var scrollW = 0.0, scrollH = 0.0      // 스크롤 가능 내용 크기
    var staticX = 0.0, staticY = 0.0      // 절대 배치용 원래 흐름 위치
    var absKids: [Box] = []
    var replaced: String? = nil           // canvas / svg / img / input / select / textarea / button 등
    var listIndex = 0
    var anonWrap: Box? = nil              // 플렉스 컨테이너 안 글자가 감싸이는 익명 항목 (배치와 그리기가 같은 상자를 쓰도록 보관)
    var inFlow: Bool { return style.position != .absolute && style.position != .fixed }
    var isPositioned: Bool { return style.position != .staticP }
    var tfm: (tx: Double, ty: Double, sx: Double, sy: Double, rot: Double)? = nil
    var lineCount = 0
    init(el: El?, style: Style) { self.el = el; self.style = style }
    var padBox: (l: Double, t: Double) { return (style.border.l.w, style.border.t.w) }
    /// 내용 영역 원점 (테두리 상자 기준)
    var contentOrigin: (x: Double, y: Double) { return (style.border.l.w + style.padding.l, style.border.t.w + style.padding.t) }
    var isBlockLevel: Bool { switch style.display { case .block, .flex, .grid, .listItem: return true; default: return false } }
    var isAtomicInline: Bool { return style.display == .inlineBlock || style.display == .inlineFlex || style.display == .inlineGrid || replaced != nil }
}

/// 문서 -> 박스 트리
/// 요소별 계산 스타일 캐시: 스타일에 영향 주는 DOM 변경(DOMStyleRev)·뷰포트·hover/active/focus·시트가 같으면 재사용
final class StyleCache {
    struct Ent { var props: PropMap; var style: Style; var ver: Int; var pver: Int; var stale = false }
    struct PEnt { var v: Int; var r: (PropMap, Style)? }
    var key = ""
    var main: [ObjectIdentifier: Ent] = [:]
    var before: [ObjectIdentifier: PEnt] = [:]
    var after: [ObjectIdentifier: PEnt] = [:]
    var counter = 0
    var hits = 0, misses = 0
    func nextVer() -> Int { counter &+= 1; return counter }
    /// 인라인 스타일이 바뀐 요소: 그 요소만 다시 계산 (계산값이 같으면 후손은 그대로 재사용)
    func invalidate(_ e: El) { let o = ObjectIdentifier(e); if main[o] != nil { main[o]!.stale = true }; before[o] = nil; after[o] = nil }
    var clears = 0, lastKey = ""
    func validate(_ k: String) { if k != key { clears += 1; lastKey = key; key = k; main.removeAll(keepingCapacity: true); before.removeAll(keepingCapacity: true); after.removeAll(keepingCapacity: true) } }
}
final class BoxBuilder {
    var cache: StyleCache? = nil
    let sheets: StyleSheetSet
    var vw: Double, vh: Double
    var sa = 0.0, sb = 0.0, sl = 0.0, sr = 0.0
    var nodes = 0
    init(sheets: StyleSheetSet, vw: Double, vh: Double) { self.sheets = sheets; self.vw = vw; self.vh = vh }

    func build(root: El) -> Box? {
        return make(root, parentProps: nil, parentStyle: nil, pver: 0)
    }
    private func make(_ e: El, parentProps: PropMap?, parentStyle: Style?, pver: Int) -> Box? {
        if e.isText { return nil }
        if e.hidden { return nil }
        let props: PropMap, st: Style, ver: Int
        let oid = ObjectIdentifier(e)
        if let c = cache, let ent = c.main[oid], !ent.stale, ent.pver == pver { props = ent.props; st = ent.style; ver = ent.ver; c.hits += 1 }
        else {
            let p = CSSCascade.compute(e, parent: parentProps, sheets: sheets)
            props = p
            if let c = cache {
                if let old = c.main[oid], old.pver == pver, old.props == p { st = old.style; ver = old.ver; c.main[oid]!.stale = false; c.hits += 1 }
                else {
                    st = (p["display"] ?? "").trimmingCharacters(in: .whitespaces) == "none" ? Style() : StyleBuilder.build(p, parent: parentStyle, vw: vw, vh: vh, rem: 16, sa: sa, sb: sb, sl: sl, sr: sr)
                    ver = c.nextVer(); c.main[oid] = StyleCache.Ent(props: p, style: st, ver: ver, pver: pver); c.misses += 1
                }
            } else {
                st = (p["display"] ?? "").trimmingCharacters(in: .whitespaces) == "none" ? Style() : StyleBuilder.build(p, parent: parentStyle, vw: vw, vh: vh, rem: 16, sa: sa, sb: sb, sl: sl, sr: sr)
                ver = 0
            }
        }
        if (props["display"] ?? "").trimmingCharacters(in: .whitespaces) == "none" { return nil }
        let b = Box(el: e, style: st)
        nodes += 1
        switch e.tag {
        case "canvas", "svg", "img", "video": b.replaced = e.tag
        case "input": b.replaced = "input"
        case "select": b.replaced = "select"
        case "textarea": b.replaced = "textarea"
        default: break
        }
        if b.replaced != nil && e.tag != "svg" { return b }       // 자식 없음 (svg 는 그리기 때문에 DOM 에서 직접 읽는다)
        if e.tag == "svg" { return b }
        // 자식
        var kidsEls = e.kids
        if e.tag == "details" && !e.open { kidsEls = kidsEls.filter { !$0.isText && $0.tag == "summary" } }
        if let pb = makePseudo(e, "before", props, st, ver) { b.kids.append(pb) }
        for k in kidsEls {
            if k.isText {
                if st.display == .none { continue }
                let t = Box(el: nil, style: st); t.isText = true; t.text = k.textValue; t.parent = b
                var ts = st; ts.display = .inline; t.style = ts
                b.kids.append(t)
            } else if let kb = make(k, parentProps: props, parentStyle: st, pver: ver) {
                kb.parent = b; b.kids.append(kb)
                if kb.style.display == .contents { /* 자식을 부모로 끌어올림 */ b.kids.removeLast(); for gk in kb.kids { gk.parent = b; b.kids.append(gk) } }
            }
        }
        if let pa = makePseudo(e, "after", props, st, ver) { b.kids.append(pa) }
        for k in b.kids { k.parent = b }
        // 목록 번호
        if e.tag == "ol" || e.tag == "ul" { var n = 0; for k in b.kids where k.style.display == .listItem { n += 1; k.listIndex = n } }
        return b
    }
    private func makePseudo(_ e: El, _ which: String, _ parentProps: PropMap, _ parentStyle: Style, _ ever: Int) -> Box? {
        let oid = ObjectIdentifier(e)
        let props: PropMap, st: Style
        if let c = cache, let hit = (which == "before" ? c.before[oid] : c.after[oid]), hit.v == ever {
            guard let h = hit.r else { return nil }
            props = h.0; st = h.1
        } else {
            let p = CSSCascade.compute(e, parent: parentProps, sheets: sheets, pseudo: which)
            guard let c = p["content"], c != "none", c != "normal", (p["display"] ?? "inline") != "none" else {
                if let cc = cache { if which == "before" { cc.before[oid] = StyleCache.PEnt(v: ever, r: nil) } else { cc.after[oid] = StyleCache.PEnt(v: ever, r: nil) } }
                return nil
            }
            props = p
            st = StyleBuilder.build(props, parent: parentStyle, vw: vw, vh: vh, rem: 16, sa: sa, sb: sb, sl: sl, sr: sr)
            if let cc = cache { if which == "before" { cc.before[oid] = StyleCache.PEnt(v: ever, r: (props, st)) } else { cc.after[oid] = StyleCache.PEnt(v: ever, r: (props, st)) } }
        }
        let c = props["content"]!
        let b = Box(el: nil, style: st); b.pseudo = which; b.anon = true
        let txt = StyleBuilder.unquote(c)
        if !txt.isEmpty { let t = Box(el: nil, style: st); t.isText = true; t.text = txt; t.parent = b; var ts = st; ts.display = .inline; t.style = ts; b.kids.append(t) }
        return b
    }
}
