// 블록 / 인라인 포맷 컨텍스트
import Foundation

extension UILayout {
    /// 블록 수준 상자를 배치: 너비/높이 결정 + 내용 배치. 결과는 b.w, b.h (테두리 상자). 위치는 호출자가 정한다.
    func layoutBlockLevel(_ b: Box, cbW: Double, cbH: Double?, forceW: Double?, forceH: Double?, parentIsFlex: Bool, shrink: Bool = false) {
        let st = b.style
        let hp = hPad(b), vp = vPad(b)
        var bw: Double
        if let fw = forceW { bw = fw }
        else if let r = b.replaced { bw = replacedBox(b, r).0 }
        else if let w = resolve(st.width, b, base: cbW) { bw = w + (st.boxSizingBorder ? 0 : hp) }
        else if shrink || parentIsFlex {
            // 흐름 크기에 맞춤: min(max-content, 가능한 너비)
            let avail = Swift.max(minContent(b), cbW - st.margin.l - st.margin.r)
            bw = Swift.min(maxContent(b), avail)
            if let ar = st.aspect, let fh = forceH { bw = fh * ar }
        }
        else { bw = cbW - st.margin.l - st.margin.r }
        // min/max
        let cwBefore = Swift.max(0, bw - hp)
        let cw = clampW(b, st.boxSizingBorder ? cwBefore : cwBefore, cbW: cbW)
        // box-sizing: border-box 이면 clampW 가 min/max 를 border-box 기준으로 비교하도록 hPad 보정됨
        bw = cw + hp
        b.contentW = cw
        // 높이
        var fixedContentH: Double? = nil
        if let fh = forceH { fixedContentH = Swift.max(0, fh - vp) }
        else if let r = b.replaced { fixedContentH = Swift.max(0, replacedBox(b, r).1 - vp) }
        else if let h = resolve(st.height, b, base: cbH) { fixedContentH = Swift.max(0, h - (st.boxSizingBorder ? vp : 0)) }
        else if let ar = st.aspect { fixedContentH = Swift.max(0, bw / ar - vp) }
        b.w = bw
        if b.replaced == nil { layoutContent(b, contentW: cw, definiteH: fixedContentH) }
        var ch = fixedContentH ?? b.contentH
        ch = clampH(b, ch, cbH: cbH)
        b.contentH = ch
        b.h = ch + vp
        // Percentage corner radii need the final box size (e.g. the loading ring's 50%).
        // Resolving them during style construction has no percentage base and yields zero.
        func radius(_ corner: String, fallback: Double) -> Double {
            guard let value = st.p["border-\(corner)-radius"]?.components(separatedBy: " ").first else { return fallback }
            return Swift.max(0, st.len(value, base: Swift.min(b.w, b.h)) ?? fallback)
        }
        b.style.radius = (
            radius("top-left", fallback: st.radius.tl),
            radius("top-right", fallback: st.radius.tr),
            radius("bottom-right", fallback: st.radius.br),
            radius("bottom-left", fallback: st.radius.bl)
        )
        // 스크롤 영역
        b.scrollW = Swift.max(b.scrollW, cw); b.scrollH = Swift.max(b.scrollH, ch)
        if let e = b.el { e.scrollWidth = b.scrollW + hp; e.scrollHeight = b.scrollH + vp }
        // 이 상자가 절대 배치 기준이면 대기 중인 절대 상자를 배치
        if b.isPositioned || b.style.hasTransform || b === root { placeAbs(b, cbW: b.w, cbH: b.h) }
    }

    /// 내용 배치: 자식 종류에 따라 분기. 결과: b.contentH (+ 자식 위치)
    func layoutContent(_ b: Box, contentW: Double, definiteH: Double?) {
        b.frags = []; b.pieces = []; b.absKids = []; b.baseline = nil; b.lineCount = 0
        switch b.style.display {
        case .flex, .inlineFlex: layoutFlex(b, contentW: contentW, definiteH: definiteH)
        case .grid, .inlineGrid: layoutGrid(b, contentW: contentW, definiteH: definiteH)
        default:
            if b.replaced != nil { b.contentH = definiteH ?? 0; return }
            layoutBlockContent(b, contentW: contentW, definiteH: definiteH)
        }
    }

    // MARK: 블록 내용
    func layoutBlockContent(_ b: Box, contentW: Double, definiteH: Double?, floatsDone: Bool = false, orgOverride: (x: Double, y: Double)? = nil) {
        var org = orgOverride ?? b.contentOrigin
        var y = 0.0
        var kids = b.kids
        // float:left/right — 흐름에서 빼 두고 줄 폭을 줄인다 (맨 위에 놓인 부동 상자 기준)
        var contentW = contentW
        let floatKids = kids.filter { !$0.isText && ($0.style.floatSide == "left" || $0.style.floatSide == "right") && $0.style.position != .absolute && $0.style.position != .fixed }
        if !floatsDone && !floatKids.isEmpty && b.style.display != .flex && b.style.display != .inlineFlex && b.style.display != .grid {
            var leftW = 0.0, rightW = 0.0
            for f in floatKids {
                if f.style.display == .inline || f.style.display == .listItem { f.style.display = .block }
                layoutBlockLevel(f, cbW: contentW, cbH: definiteH, forceW: nil, forceH: nil, parentIsFlex: false, shrink: true)
                let st = f.style
                if st.floatSide == "left" { f.x = org.x + leftW + st.margin.l; leftW += f.w + st.margin.l + st.margin.r }
                else { f.x = org.x + contentW - rightW - f.w - st.margin.r; rightW += f.w + st.margin.l + st.margin.r }
                f.y = org.y + st.margin.t
            }
            kids = kids.filter { k in !floatKids.contains { $0 === k } }
            org = (x: org.x + leftW, y: org.y)
            contentW = Swift.max(0, contentW - leftW - rightW)
            b.kids = kids
            layoutBlockContent(b, contentW: contentW, definiteH: definiteH, floatsDone: true, orgOverride: org)
            // 부동 상자는 일반 흐름 뒤에 그린다 (CSS 도 부동 상자가 일반 블록 위에 그려진다)
            b.kids = b.kids + floatKids
            return
        }
        // 인라인만 있으면 인라인 컨텍스트, 섞이면 익명 블록으로 감싼다
        let hasBlock = kids.contains { !$0.isText && $0.inFlow && $0.isBlockLevel }
        if !hasBlock {
            let r = layoutInline(b, items: kids, contentW: contentW, originX: org.x, originY: org.y)
            b.contentH = r.height
            b.baseline = r.baseline
            registerAbs(b, kids)
            return
        }
        // 인라인 묶음을 익명 블록으로
        var out: [Box] = []; var run: [Box] = []
        func flush() {
            if run.isEmpty { return }
            // 공백만 있는 묶음은 건너뜀
            if run.allSatisfy({ $0.isText && isWS($0.text) }) { run = []; return }
            let a = Box(el: nil, style: b.style); a.anon = true; a.parent = b
            var s = b.style; s.display = .block; s.padding = Edge(); s.margin = Edge(); s.border = (BorderSide(), BorderSide(), BorderSide(), BorderSide()); s.bg = .clear0; s.bgLayers = []; s.shadows = []; s.width = .auto; s.height = .auto; s.minW = .auto; s.minH = .auto; s.maxW = .auto; s.maxH = .auto; s.radius = (0, 0, 0, 0); s.position = .staticP; s.hasTransform = false; s.opacity = 1
            a.style = s; a.kids = run; for k in run { k.parent = a }
            out.append(a); run = []
        }
        for k in kids {
            if k.isText || !k.isBlockLevel || !k.inFlow {
                if !k.inFlow && !k.isText { out.append(k); continue }       // 절대 상자는 순서만 유지
                run.append(k)
            } else { flush(); out.append(k) }
        }
        flush()
        kids = out
        // 세로 쌓기 (인접 형제 마진 겹침)
        var prevMB: Double? = nil
        b.kids = kids
        for k in kids {
            if !k.inFlow { registerAbsOne(b, k, staticX: org.x, staticY: org.y + y); continue }
            let st = k.style
            let mt = st.margin.t
            if let pm = prevMB { y += (pm >= 0 && mt >= 0) ? Swift.max(pm, mt) : pm + mt } else { y += mt }
            layoutBlockLevel(k, cbW: contentW, cbH: definiteH, forceW: nil, forceH: nil, parentIsFlex: false)
            let free = contentW - k.w - st.margin.l - st.margin.r
            var kx = st.margin.l
            if st.marginAuto.l && st.marginAuto.r { kx += Swift.max(0, free) / 2 } else if st.marginAuto.l { kx += Swift.max(0, free) }
            k.x = org.x + kx; k.y = org.y + y
            if k.style.position == .relative { applyRelative(k, cbW: contentW, cbH: definiteH) }
            y += k.h
            prevMB = st.margin.b
        }
        // 마지막 아래 마진은 부모에 패딩/테두리가 있을 때만 안에 포함 (없으면 바깥으로 겹쳐 나감)
        if let pm = prevMB, vPad(b) > 0 { y += pm }
        b.contentH = y
        if let last = kids.last(where: { $0.inFlow }) { b.baseline = last.baseline.map { last.y + $0 } }
    }

    func applyRelative(_ k: Box, cbW: Double, cbH: Double?) {
        let st = k.style
        if let l = resolve(st.left, k, base: cbW) { k.x += l } else if let r = resolve(st.right, k, base: cbW) { k.x -= r }
        if let t = resolve(st.top, k, base: cbH) { k.y += t } else if let bt = resolve(st.bottom, k, base: cbH) { k.y -= bt }
    }

    // MARK: 절대 배치 등록/배치
    func registerAbs(_ b: Box, _ kids: [Box]) {
        for k in kids where !k.isText && !k.inFlow { registerAbsOne(b, k, staticX: k.staticX, staticY: k.staticY) }
    }
    func registerAbsOne(_ parent: Box, _ k: Box, staticX: Double, staticY: Double) {
        k.staticX = staticX; k.staticY = staticY
        var cb: Box? = parent
        if k.style.position == .fixed { cb = root }
        else { while let c = cb, !(c.isPositioned || c.style.hasTransform || c === root) { cb = c.parent } }
        (cb ?? root).absKids.append(k)
    }
    func offsetFrom(_ box: Box, to cb: Box) -> (Double, Double) {
        var x = 0.0, y = 0.0; var n: Box? = box
        while let c = n, c !== cb { x += c.x; y += c.y; if let p = c.parent, p !== cb { x -= (p.style.overflowX != "visible" ? p.el?.scrollLeft ?? 0 : 0); y -= (p.style.overflowY != "visible" ? p.el?.scrollTop ?? 0 : 0) }; n = c.parent }
        return (x, y)
    }
    func placeAbs(_ cb: Box, cbW: Double, cbH: Double) {
        let list = cb.absKids; cb.absKids = []
        for a in list {
            let st = a.style
            let isFixed = st.position == .fixed
            // 포함 블록: padding box (고정은 뷰포트)
            let pw = isFixed ? vw : cbW - cb.style.border.l.w - cb.style.border.r.w
            let ph = isFixed ? vh : cbH - cb.style.border.t.w - cb.style.border.b.w
            let bl = isFixed ? 0 : cb.style.border.l.w, bt = isFixed ? 0 : cb.style.border.t.w
            let l = resolve(st.left, a, base: pw), r = resolve(st.right, a, base: pw), t = resolve(st.top, a, base: ph), bo = resolve(st.bottom, a, base: ph)
            let hp = hPad(a), vp = vPad(a)
            var forceW: Double? = nil, forceH: Double? = nil
            if let w = resolve(st.width, a, base: pw) { forceW = w + (st.boxSizingBorder ? 0 : hp) }
            else if let l = l, let r = r { forceW = pw - l - r - st.margin.l - st.margin.r }
            if let h = resolve(st.height, a, base: ph) { forceH = h + (st.boxSizingBorder ? 0 : vp) }
            else if let t = t, let bo = bo { forceH = ph - t - bo - st.margin.t - st.margin.b }
            let avail = (l != nil || r != nil) ? pw - (l ?? 0) - (r ?? 0) : pw
            layoutBlockLevel(a, cbW: Swift.max(0, avail), cbH: ph, forceW: forceW, forceH: forceH, parentIsFlex: false, shrink: forceW == nil)
            // 위치 (포함 블록 padding box 원점 기준)
            var ax: Double, ay: Double
            let (px, py): (Double, Double) = isFixed ? (0, 0) : (0, 0)
            _ = (px, py)
            if let l = l { ax = bl + l + st.margin.l }
            else if let r = r { ax = bl + pw - r - a.w - st.margin.r }
            else { // 정적 위치
                let off = isFixed ? (0.0, 0.0) : offsetFrom(a.parent ?? cb, to: cb)
                ax = (isFixed ? absOrigin(a.parent ?? cb).0 : off.0) + a.staticX + st.margin.l
                if isFixed { ax = absOrigin(a.parent ?? cb).0 + a.staticX + st.margin.l }
                // 정적 위치는 부모 좌표 -> cb 좌표로 변환 (부모 오프셋 더한 뒤 이후 부모 기준으로 되돌림)
            }
            if let t = t { ay = bt + t + st.margin.t }
            else if let bo = bo { ay = bt + ph - bo - a.h - st.margin.b }
            else { let off = isFixed ? absOrigin(a.parent ?? cb) : offsetFrom(a.parent ?? cb, to: cb); ay = off.1 + a.staticY + st.margin.t }
            if st.marginAuto.l && st.marginAuto.r && l != nil && r != nil { ax = bl + (l ?? 0) + Swift.max(0, (pw - (l ?? 0) - (r ?? 0) - a.w)) / 2 }
            if st.marginAuto.t && st.marginAuto.b && t != nil && bo != nil { ay = bt + (t ?? 0) + Swift.max(0, (ph - (t ?? 0) - (bo ?? 0) - a.h)) / 2 }
            // 좌표를 부모(a.parent) 기준으로 변환
            if isFixed {
                let o = absOrigin(a.parent ?? cb)
                a.x = ax - o.0; a.y = ay - o.1
            } else {
                let off = offsetFrom(a.parent ?? cb, to: cb)
                if a.parent === cb || a.parent == nil { a.x = ax; a.y = ay } else { a.x = ax - off.0; a.y = ay - off.1 }
            }
            if cb === root && !isFixed && a.parent !== cb { /* offsetFrom 이 이미 처리 */ }
        }
    }
    /// 상자의 문서 좌표 원점 (루트 기준 누적)
    func absOrigin(_ b: Box) -> (Double, Double) {
        var x = 0.0, y = 0.0; var n: Box? = b
        while let c = n { x += c.x; y += c.y; if let p = c.parent { x -= (p.style.overflowX != "visible" ? p.el?.scrollLeft ?? 0 : 0); y -= (p.style.overflowY != "visible" ? p.el?.scrollTop ?? 0 : 0) }; n = c.parent }
        return (x, y)
    }
}

extension CSSColor { static var clear0: CSSColor { return .transparent } }
