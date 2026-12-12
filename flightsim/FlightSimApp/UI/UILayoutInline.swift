// 인라인 포맷 컨텍스트: 단어 나누기, 줄 쌓기, 정렬, 인라인 상자 조각
import Foundation

private enum Tok {
    case word(String, Box, Double)
    case space(Double, Box)
    case atomic(Box, Double)         // 바깥 너비 (마진 포함)
    case open(Box, Double), close(Box, Double)
    case br
}

extension UILayout {
    func layoutInline(_ b: Box, items: [Box], contentW: Double, originX: Double, originY: Double) -> (height: Double, baseline: Double?) {
        var toks: [Tok] = []
        let bst = b.style
        let pre = bst.whiteSpace == "pre" || bst.whiteSpace == "pre-wrap"
        let nowrap = bst.whiteSpace == "nowrap" || bst.whiteSpace == "pre"
        var prevSpace = true       // 줄 처음의 공백은 무시

        func emitText(_ t: Box) {
            let st = t.style
            let wsPre = st.whiteSpace == "pre" || st.whiteSpace == "pre-wrap"
            let txt = collapse(t.text, st, trimEdges: false)
            if wsPre {
                var seg = ""
                func flushSeg() { if !seg.isEmpty { toks.append(.word(seg, t, textWidth(seg, st))); seg = "" } }
                for ch in txt { if ch == "\n" { flushSeg(); toks.append(.br) } else if ch == " " && st.whiteSpace == "pre-wrap" { flushSeg(); toks.append(.space(textWidth(" ", st), t)) } else { seg.append(ch) } }
                flushSeg(); prevSpace = false; return
            }
            var word = ""
            func flushWord() { if !word.isEmpty { toks.append(.word(word, t, textWidth(word, st))); word = ""; prevSpace = false } }
            for ch in txt {
                if ch == " " { flushWord(); if !prevSpace { toks.append(.space(textWidth(" ", st), t)); prevSpace = true } }
                else { word.append(ch) }
            }
            flushWord()
        }
        func walk(_ list: [Box]) {
            for k in list {
                if k.isText { emitText(k); continue }
                if !k.inFlow { registerAbsOne(b, k, staticX: originX, staticY: originY); continue }
                if k.el?.tag == "br" { toks.append(.br); prevSpace = true; continue }
                if k.isAtomicInline || k.isBlockLevel {
                    // 인라인 블록: 먼저 크기를 정한다
                    layoutBlockLevel(k, cbW: contentW, cbH: nil, forceW: nil, forceH: nil, parentIsFlex: false, shrink: true)
                    toks.append(.atomic(k, k.w + k.style.margin.l + k.style.margin.r)); prevSpace = false
                    continue
                }
                // 인라인 요소
                let st = k.style
                let l = st.margin.l + st.padding.l + st.border.l.w, r = st.margin.r + st.padding.r + st.border.r.w
                toks.append(.open(k, l)); walk(k.kids); toks.append(.close(k, r))
            }
        }
        walk(items)
        if toks.isEmpty { return (0, nil) }

        // ---- 줄 나누기 ----
        typealias Line = [Tok]
        var lines: [Line] = []; var cur: Line = []; var curW = 0.0
        var hasContent = false
        func trimTrailing() { while let l = cur.last, case .space(let w, _) = l { cur.removeLast(); curW -= w } }
        func endLine() { trimTrailing(); lines.append(cur); cur = []; curW = 0; hasContent = false }
        for t in toks {
            switch t {
            case .br: cur.append(t); endLine(); prevSpace = true
            case .space(let w, _): if hasContent { cur.append(t); curW += w } 
            case .open(_, let w), .close(_, let w): cur.append(t); curW += w
            case .word(let s, let bx, let w):
                if !nowrap && hasContent && curW + w > contentW + 0.01 { endLine() }
                if !nowrap && w > contentW + 0.01 && bx.style.wordBreakAll {
                    // 글자 단위로 쪼갬
                    var piece = ""; var pw = 0.0
                    for ch in s { let cw = textWidth(String(ch), bx.style); if curW + pw + cw > contentW && (hasContent || !piece.isEmpty) { if !piece.isEmpty { cur.append(.word(piece, bx, pw)); curW += pw; hasContent = true }; endLine(); piece = ""; pw = 0 }; piece.append(ch); pw += cw }
                    if !piece.isEmpty { cur.append(.word(piece, bx, pw)); curW += pw; hasContent = true }
                } else { cur.append(t); curW += w; hasContent = true }
            case .atomic(_, let w):
                if !nowrap && hasContent && curW + w > contentW + 0.01 { endLine() }
                cur.append(t); curW += w; hasContent = true
            }
        }
        if !cur.isEmpty { endLine() }
        // 끝의 빈 줄 제거 (br 로 끝나면 마지막 빈 줄은 생기지 않음)
        while let l = lines.last, l.isEmpty, lines.count > 1 { lines.removeLast() }

        // ---- 줄 배치 ----
        let strutM = fontMetrics(bst), strutL = lineHeightOf(bst)
        var y = 0.0
        var lastBaseline: Double? = nil
        let ellipsis = bst.textOverflowEllipsis && bst.overflowX != "visible"
        var li = -1
        while li + 1 < lines.count {
            li += 1; let line = lines[li]
            // 측정
            var A = 0.0, D = 0.0
            func addMetric(_ asc: Double, _ desc: Double, _ L: Double) { let hl = (L - (asc + desc)) / 2; A = Swift.max(A, asc + hl); D = Swift.max(D, desc + hl) }
            let hasAny = line.contains { t in switch t { case .word, .atomic: return true; default: return false } }
            if hasAny || li == 0 { addMetric(strutM.ascent, strutM.descent, strutL) }
            for t in line {
                switch t {
                case .word(_, let bx, _): let m = fontMetrics(bx.style); addMetric(m.ascent, m.descent, lineHeightOf(bx.style))
                case .space(_, let bx): let m = fontMetrics(bx.style); addMetric(m.ascent, m.descent, lineHeightOf(bx.style))
                case .atomic(let bx, _):
                    let bl = bx.baseline ?? bx.h
                    let above = bl + bx.style.margin.t, below = bx.h - bl + bx.style.margin.b
                    if bx.style.verticalAlign == "middle" { let half = (bx.h + bx.style.margin.t + bx.style.margin.b) / 2, mid = strutM.ascent * 0.35; A = Swift.max(A, half + mid); D = Swift.max(D, half - mid) }
                    else { A = Swift.max(A, above); D = Swift.max(D, below) }
                default: break
                }
            }
            let lineH = A + D
            // 너비 합산 + 정렬
            var lw = 0.0
            for t in line { switch t { case .word(_, _, let w): lw += w; case .space(let w, _): lw += w; case .atomic(_, let w): lw += w; case .open(_, let w), .close(_, let w): lw += w; case .br: break } }
            var off = 0.0
            let free = contentW - lw
            let ta = bst.textAlign
            if ta == "center" { off = free / 2 } else if ta == "right" || ta == "end" { off = free }
            if free < 0 && !ellipsis { off = ta == "left" || ta == "start" ? 0 : (ta == "center" ? free / 2 : free) ; if ta == "center" || ta == "right" || ta == "end" { off = Swift.max(off, Swift.min(0, free)) } }
            var x = originX + off
            let top = originY + y, base = top + A
            // 인라인 요소 조각
            var openStack: [(Box, Double)] = []
            var buf = "", bufBox: Box? = nil, bufX = 0.0, bufW = 0.0
            func flushBuf() {
                if let bx = bufBox, !buf.isEmpty {
                    let m = fontMetrics(bx.style)
                    let tr = ellipsisTrim(buf, bufW, bx, &x, contentW: contentW, enable: ellipsis, startX: bufX - originX)
                    b.frags.append(TextFrag(x: bufX, y: base - m.ascent, w: tr.1, h: m.ascent + m.descent, baseline: base, text: tr.0, box: bx))
                }
                buf = ""; bufBox = nil; bufW = 0
            }
            func closePiece(_ bx: Box, from sx: Double, to ex: Double) {
                let st = bx.style
                let hasPaint = st.bg.a > 0 || !st.bgLayers.isEmpty || st.border.t.w > 0 || st.border.b.w > 0 || st.border.l.w > 0 || st.border.r.w > 0 || !st.shadows.isEmpty
                if !hasPaint { return }
                let m = fontMetrics(st)
                let y0 = base - m.ascent - st.padding.t - st.border.t.w
                b.pieces.append(InlinePiece(x0: sx, x1: ex, y0: y0, y1: y0 + m.ascent + m.descent + st.padding.t + st.padding.b + st.border.t.w + st.border.b.w, box: bx))
            }
            for t in line {
                switch t {
                case .word(let s, let bx, let w):
                    if bufBox !== bx { flushBuf(); bufBox = bx; bufX = x }
                    buf += s; bufW += w; x += w
                case .space(let w, let bx):
                    if bufBox !== bx { flushBuf(); bufBox = bx; bufX = x }
                    buf += " "; bufW += w; x += w
                case .atomic(let bx, let ow):
                    flushBuf()
                    let bl = bx.baseline ?? bx.h
                    var by = base - bl - 0
                    if bx.style.verticalAlign == "middle" { by = base - strutM.ascent * 0.35 - bx.h / 2 }
                    bx.x = x + bx.style.margin.l; bx.y = by
                    if bx.style.position == .relative { applyRelative(bx, cbW: contentW, cbH: nil) }
                    x += ow
                case .open(let bx, let w): flushBuf(); openStack.append((bx, x + bx.style.margin.l)); x += w
                case .close(let bx, let w):
                    flushBuf()
                    x += w
                    if let i = openStack.lastIndex(where: { $0.0 === bx }) { let (_, sx) = openStack[i]; openStack.remove(at: i); closePiece(bx, from: sx, to: x - bx.style.margin.r) }
                case .br: break
                }
            }
            flushBuf()
            // 줄 끝에서 아직 열려 있는 인라인 요소는 이 줄까지 조각을 만들고 다음 줄에서 이어 간다
            for (bx, sx) in openStack { closePiece(bx, from: sx, to: x) }
            // 다음 줄에서 이어짐 처리는 호출 순서상 위 .open 에서 새로 시작하지 않으므로, 열린 상자를 다음 줄 앞에 가상 open 으로 넣어 준다
            if li + 1 < lines.count && !openStack.isEmpty {
                var next = lines[li + 1]
                next.insert(contentsOf: openStack.map { Tok.open($0.0, 0) }, at: 0)
                lines[li + 1] = next
            }
            lastBaseline = base
            y += lineH
        }
        b.lineCount = lines.count
        return (y, lastBaseline.map { $0 })
    }

    /// 말줄임: 한 줄 안에서 너비가 넘치면 글자를 잘라 …
    private func ellipsisTrim(_ text: String, _ w: Double, _ bx: Box, _ x: inout Double, contentW: Double, enable: Bool, startX: Double) -> (String, Double) {
        guard enable, startX + w > contentW + 0.01 else { return (text, w) }
        let el = "…"; let ew = textWidth(el, bx.style)
        var s = text; var cw = w
        while !s.isEmpty && startX + cw + ew > contentW { let ch = s.removeLast(); cw -= textWidth(String(ch), bx.style) }
        return (s + el, cw + ew)
    }
}
