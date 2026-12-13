// UI 파이프라인: DOM -> 스타일시트 -> 박스 트리 -> 레이아웃 -> 그리기 목록. 히트 테스트와 기본 동작(폼, 스크롤, 클릭).
import Foundation

final class UIRoot {
    static let shared = UIRoot()
    let sheets = StyleSheetSet()
    let layout = UILayout()
    var rootBox: Box?
    var ops: [PaintOp] = []
    var baseSheetsReady = false
    var styleSig = ""
    var lastRev = -1
    var lastW = 0.0, lastH = 0.0
    var lastHover: El? = nil, lastActive: El? = nil
    var lastFocus: El? = nil
    var canvasEls: [(El, Box)] = []
    private var scrollElements: [El] = []
    private(set) var geometryChanged = false
    var canvasSig = 0
    var scrollSig = 0
    var forcePaint = true
    var usesHoverRules = false
    // 통계
    var lastBuildMS = 0.0, boxCount = 0, buildCount = 0

    init() {
        #if canImport(CoreText)
        uiText = CTTextMeasurer()
        #endif
    }
    private var builtSheets = StyleSheetSet()
    let styleCache = StyleCache()
    private var sheetRev = -1, sheetGen = 0
    func ensureSheets() {
        if baseSheetsReady && sheetRev == DOMStyleRev { return }
        sheetRev = DOMStyleRev
        // <style> 요소 수집
        var sig = ""
        var styleEls: [El] = []
        document.documentElement.traverse { e in if e.tag == "style" { styleEls.append(e); sig += "|" + String(e.textContent.hashValue) } }
        if baseSheetsReady && sig == styleSig { return }
        styleSig = sig; baseSheetsReady = true
        let s = StyleSheetSet()
        s.add(css: UA_CSS)
        for f in INDEX_CSS { s.add(css: f.text) }
        for e in styleEls { s.add(css: e.textContent) }
        builtSheets = s; sheetGen += 1
        usesHoverRules = s.rules.contains { r in r.sel.parts.contains { $0.p.pseudo.contains("hover") || $0.p.pseudo.contains("active") } }
        lastRev = -1
    }

    /// 한 번 호출로 필요한 만큼 다시 만든다. 그릴 내용이 바뀌었으면 true.
    var lastBuildAt = -1000.0
    /// true 이면 다음 update 에서 지연 없이 바로 다시 만든다 (클릭 직후 등)
    var uiNeedsNow = false
    var tBox = 0.0, tLay = 0.0, tPaintList = 0.0, paintCount = 0
    @discardableResult func update(width: Double, height: Double, scale: Double) -> Bool {
        geometryChanged = false
        MediaEval.vw = width; MediaEval.vh = height; MediaEval.coarse = Display.pointerCoarse
        ensureSheets()
        var rebuild = lastRev != DOMRev || lastW != width || lastH != height
        if usesHoverRules && (lastHover !== UIState.hover || lastActive !== UIState.active) { rebuild = true }
        var focusChanged = false
        if lastFocus !== document.activeElement { rebuild = true; focusChanged = true; lastFocus = document.activeElement }
        var changed = forcePaint
        var listChanged = forcePaint
        // 글자/수치 갱신처럼 크기·상호작용 상태 변화가 없는 DOM 변경만 있으면 최대 20Hz 로 다시 만든다 (프레임마다 전체 재배치 방지)
        if rebuild && lastRev != -1 && lastW == width && lastH == height && lastHover === UIState.hover && lastActive === UIState.active && !focusChanged && !uiNeedsNow {
            if performanceNow() - lastBuildAt < 50 { rebuild = false }
        }
        if rebuild {
            lastBuildAt = performanceNow()
            let t0 = performanceNow()
            let bb = BoxBuilder(sheets: builtSheets, vw: width, vh: height)
            styleCache.validate("\(DOMStyleRev)|\(width)|\(height)|\(sheetGen)|\(UIState.hover.map { ObjectIdentifier($0).hashValue } ?? 0)|\(UIState.active.map { ObjectIdentifier($0).hashValue } ?? 0)|\(document.activeElement.map { ObjectIdentifier($0).hashValue } ?? 0)|\(Display.safeTop)|\(Display.safeBottom)|\(Display.safeLeft)|\(Display.safeRight)")
            if !DOMDirty.isEmpty { for e in DOMDirty { styleCache.invalidate(e) }; DOMDirty.removeAll(keepingCapacity: true) }
            bb.cache = styleCache
            bb.sa = Display.safeTop; bb.sb = Display.safeBottom; bb.sl = Display.safeLeft; bb.sr = Display.safeRight
            if let root = bb.build(root: document.documentElement) {
                tBox += performanceNow() - t0; let t1 = performanceNow()
                layout.replacedSize = { _ in nil }
                layout.layout(root: root, vw: width, vh: height)
                tLay += performanceNow() - t1
                rootBox = root
                boxCount = bb.nodes
            } else { rootBox = nil }
            lastRev = DOMRev; lastW = width; lastH = height; lastHover = UIState.hover; lastActive = UIState.active
            canvasEls = []
            scrollElements = []
            collectAnims()
            updateTransitions(performanceNow())
            if let r = rootBox { collectCanvases(r) }
            lastBuildMS = performanceNow() - t0; buildCount += 1
            changed = true; listChanged = true
        }
        // CSS 애니메이션 (20Hz)
        if !animBoxes.isEmpty || transitionsActive {
            let now = performanceNow()
            if rebuild || now - lastAnimAt >= 50 { lastAnimAt = now; if !animBoxes.isEmpty { applyAnims(now) }; _ = applyTransitions(now); changed = true; listChanged = true }
        }
        // 캔버스 내용 / 스크롤 변화
        var csig = 0
        for (e, _) in canvasEls { csig = csig &* 31 &+ (e.canvasRef?.backend.rev ?? 0) }
        if csig != canvasSig { canvasSig = csig; changed = true }
        var ssig = 0
        for e in scrollElements { ssig = ssig &* 31 &+ (Int(e.scrollTop * 4) &* 7 &+ Int(e.scrollLeft * 4)) }
        if ssig != scrollSig { scrollSig = ssig; changed = true; listChanged = true }
        // Canvas pixels are read at paint time; their revisions do not change box geometry.
        if listChanged, let r = rootBox {
            let t2 = performanceNow(); ops = PaintListBuilder(layout: layout).build(root: r); tPaintList += performanceNow() - t2; paintCount += 1
            geometryChanged = true
            forcePaint = false
        }
        return changed
    }
    // MARK: CSS 애니메이션
    struct AnimEnt { var box: Box; var base: Style; var spec: CSSAnimSpec; var frames: [CSSKeyframe]; var el: El }
    var transState: [ObjectIdentifier: TState] = [:]
    var transBoxes: [(Box, TState)] = []
    var animBoxes: [AnimEnt] = []
    var animStart: [ObjectIdentifier: (String, Double)] = [:]
    var lastAnimAt = 0.0
    private func collectAnims() {
        animBoxes = []
        guard let r = rootBox else { animStart = [:]; return }
        var seen = Set<ObjectIdentifier>()
        func walk(_ b: Box) {
            if let e = b.el, !b.style.animation.isEmpty, let spec = CSSAnimSpec.parse(b.style.animation), let fr = builtSheets.keyframes[spec.name] {
                let id = ObjectIdentifier(e); seen.insert(id)
                if animStart[id]?.0 != spec.name { animStart[id] = (spec.name, performanceNow()) }
                animBoxes.append(AnimEnt(box: b, base: b.style, spec: spec, frames: fr, el: e))
            }
            for k in b.kids { walk(k) }
        }
        walk(r)
        for k in animStart.keys where !seen.contains(k) { animStart[k] = nil }
    }
    private func applyAnims(_ now: Double) {
        for a in animBoxes {
            let st = animStart[ObjectIdentifier(a.el)]?.1 ?? now
            a.box.style = UIAnim.styled(a.base, a.spec, a.frames, elapsed: now - st)
        }
    }
    private func collectCanvases(_ b: Box) {
        if b.replaced == "canvas", let e = b.el { canvasEls.append((e, b)) }
        if b.style.overflowX != "visible" || b.style.overflowY != "visible", let e = b.el { scrollElements.append(e) }
        for k in b.kids { collectCanvases(k) }
    }
    // MARK: 히트 테스트
    /// 화면 좌표의 가장 위 요소. body/html 만 맞으면 nil (3D 화면이 받는다).
    func hit(_ x: Double, _ y: Double) -> El? {
        for op in ops.reversed() {
            guard case .box(let b, let m, let clip) = op else { continue }
            if !b.style.pointerEvents { continue }
            guard let inv = m.inverted() else { continue }
            let p = inv.apply(x, y)
            if let c = clip, !c.contains(x, y) { continue }
            // 글자 조각 (인라인 요소 포함)
            for f in b.frags.reversed() where p.0 >= f.x && p.0 <= f.x + f.w && p.1 >= f.y && p.1 <= f.y + f.h {
                if !f.box.style.pointerEvents { continue }
                var n: Box? = f.box
                while let c = n, c.el == nil { n = c.parent }
                if let e = n?.el { return e === document.documentElement || e === document.body ? nil : e }
            }
            if p.0 >= 0 && p.1 >= 0 && p.0 <= b.w && p.1 <= b.h, let e = b.el {
                if e === document.documentElement || e === document.body { continue }
                // 투명한 레이아웃 전용 상자도 이벤트를 받는다(웹과 동일). 단, 보이지 않는(visibility:hidden) 상자는 제외.
                if !b.style.visibility && b.replaced == nil { continue }
                return e
            }
        }
        return nil
    }
    func boxFor(_ e: El) -> (Box, Mat)? {
        for op in ops { if case .box(let b, let m, _) = op, b.el === e { return (b, m) } }
        return nil
    }
    /// 요소의 화면 사각형 (getBoundingClientRect 갱신용)
    private var measuredElements: [El] = []
    func updateRects() {
        // Elements removed by display:none must not retain the previous page's geometry.
        for e in measuredElements { e.rect = DRect(); e.layoutRect = DRect(); e.clientSize = (0, 0) }
        measuredElements.removeAll(keepingCapacity: true)
        for op in ops { if case .box(let b, let m, _) = op, let e = b.el {
            measuredElements.append(e)
            e.layoutRect = DRect(left: b.x, top: b.y, width: b.w, height: b.h)
            e.clientSize = (Swift.max(0, b.w - b.style.border.l.w - b.style.border.r.w), Swift.max(0, b.h - b.style.border.t.w - b.style.border.b.w))
            // Bounding rectangles include transforms; offset/client sizes do not.
            let ax = b.w * m.a, ay = b.w * m.b, bx = b.h * m.c, by = b.h * m.d
            e.rect = DRect(left: m.tx + Swift.min(0, ax) + Swift.min(0, bx),
                           top: m.ty + Swift.min(0, ay) + Swift.min(0, by),
                           width: abs(ax) + abs(bx), height: abs(ay) + abs(by))
            if b.style.overflowY != "visible" || b.style.overflowX != "visible" { e.scrollHeight = b.scrollH + b.style.padding.t + b.style.padding.b; e.scrollWidth = b.scrollW + b.style.padding.l + b.style.padding.r }
        } }
    }

    // MARK: 스크롤
    func scrollable(from e: El?, dx: Double, dy: Double) -> El? {
        var n = e
        while let x = n {
            if let (b, _) = boxFor(x) {
                let s = b.style
                let canY = (s.overflowY == "auto" || s.overflowY == "scroll") && b.scrollH > b.contentH + 1 + 0
                let canX = (s.overflowX == "auto" || s.overflowX == "scroll") && b.scrollW > b.contentW + 1
                if (dy != 0 && canY) || (dx != 0 && canX) { return x }
            }
            n = x.parent
        }
        return nil
    }
    @discardableResult func scroll(_ e: El, dx: Double, dy: Double) -> Bool {
        guard let (b, _) = boxFor(e) else { return false }
        let maxY = Swift.max(0, b.scrollH - b.contentH - 0), maxX = Swift.max(0, b.scrollW - b.contentW)
        let ny = Swift.max(0, Swift.min(maxY, e.scrollTop + dy)), nx = Swift.max(0, Swift.min(maxX, e.scrollLeft + dx))
        let moved = ny != e.scrollTop || nx != e.scrollLeft
        e.scrollTop = ny; e.scrollLeft = nx
        if moved { let ev = Ev("scroll"); ev.target = e; e.dispatchEvent(ev) }
        return moved
    }
}
