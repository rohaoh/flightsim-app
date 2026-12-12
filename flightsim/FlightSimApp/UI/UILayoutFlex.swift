// 플렉스 레이아웃
import Foundation

extension UILayout {
    func flexKids(_ b: Box) -> [Box] {
        var out: [Box] = []
        for k in b.kids {
            if k.isText { if isWS(k.text) { continue }; let a = anonItem(k, b); out.append(a); continue }
            if !k.inFlow { continue }
            out.append(k)
        }
        return out.enumerated().sorted { a, c in a.element.style.order != c.element.style.order ? a.element.style.order < c.element.style.order : a.offset < c.offset }.map { $0.element }
    }
    /// 텍스트 조각이 플렉스 항목이 될 때 익명 블록으로 감싼다
    func anonItem(_ t: Box, _ parent: Box) -> Box {
        let a = t.anonWrap ?? Box(el: nil, style: parent.style); a.anon = true; a.parent = parent; t.anonWrap = a
        var s = parent.style; s.display = .block; s.padding = Edge(); s.margin = Edge(); s.border = (BorderSide(), BorderSide(), BorderSide(), BorderSide()); s.bg = .transparent; s.bgLayers = []; s.shadows = []
        s.width = .auto; s.height = .auto; s.minW = .auto; s.minH = .auto; s.maxW = .auto; s.maxH = .auto; s.radius = (0, 0, 0, 0); s.position = .staticP; s.hasTransform = false; s.opacity = 1; s.grow = 0; s.shrink = 1; s.basis = .auto
        a.style = s; a.kids = [t]; t.parent = a
        return a
    }

    private struct Item {
        var box: Box
        var mainSize = 0.0       // 바깥 마진 제외, 테두리 상자 크기
        var crossSize = 0.0
        var base = 0.0
        var minMain = 0.0, maxMain = Double.infinity
        var frozen = false
        var mMainStart = 0.0, mMainEnd = 0.0, mCrossStart = 0.0, mCrossEnd = 0.0
        var autoMainStart = false, autoMainEnd = false, autoCrossStart = false, autoCrossEnd = false
        var grow = 0.0, shrink = 1.0
        var crossAuto = true
        var pos = 0.0, crossPos = 0.0
    }

    func layoutFlex(_ b: Box, contentW: Double, definiteH: Double?) {
        let st = b.style
        let row = !st.flexDir.hasPrefix("column"), rev = st.flexDir.hasSuffix("reverse")
        let wrap = st.flexWrap != "nowrap"
        let org = b.contentOrigin
        let mainGap = row ? st.colGap : st.rowGap, crossGap = row ? st.rowGap : st.colGap
        let mainAvail: Double? = row ? contentW : definiteH
        let crossAvail: Double? = row ? definiteH : contentW
        var items: [Item] = []
        for k in flexKids(b) {
            var it = Item(box: k)
            let s = k.style
            if row { it.mMainStart = s.margin.l; it.mMainEnd = s.margin.r; it.mCrossStart = s.margin.t; it.mCrossEnd = s.margin.b; it.autoMainStart = s.marginAuto.l; it.autoMainEnd = s.marginAuto.r; it.autoCrossStart = s.marginAuto.t; it.autoCrossEnd = s.marginAuto.b }
            else { it.mMainStart = s.margin.t; it.mMainEnd = s.margin.b; it.mCrossStart = s.margin.l; it.mCrossEnd = s.margin.r; it.autoMainStart = s.marginAuto.t; it.autoMainEnd = s.marginAuto.b; it.autoCrossStart = s.marginAuto.l; it.autoCrossEnd = s.marginAuto.r }
            it.grow = s.grow; it.shrink = s.shrink
            let hp = hPad(k), vp = vPad(k), pad = row ? hp : vp
            let boxExtra = s.boxSizingBorder ? 0 : pad
            // flex-basis
            var basis: Double
            if let bs = resolve(s.basis, k, base: mainAvail) { basis = bs + boxExtra }
            else if let mainSpec = resolve(row ? s.width : s.height, k, base: mainAvail) { basis = mainSpec + boxExtra }
            else if row { basis = Swift.min(maxContent(k), 1e9) }
            else {
                // 세로 방향 자동 높이: 먼저 가로를 정해 배치해 보고 높이를 얻는다
                let cw = crossAvail ?? contentW
                layoutBlockLevel(k, cbW: cw, cbH: nil, forceW: crossFill(k, cw, true) , forceH: nil, parentIsFlex: true)
                basis = k.h
                if let ar = s.aspect, resolve(s.width, k, base: cw) != nil || true { _ = ar }
            }
            if let ar = s.aspect, row, resolve(s.height, k, base: definiteH) != nil { _ = ar }
            it.base = basis
            // min/max (주 축)
            let mn = resolve(row ? s.minW : s.minH, k, base: mainAvail), mx = resolve(row ? s.maxW : s.maxH, k, base: mainAvail)
            it.minMain = mn.map { $0 + boxExtra } ?? 0
            it.maxMain = mx.map { $0 + boxExtra } ?? Double.infinity
            // 자동 최소 크기: 내용 최소 (지정 너비/min 이 없을 때)
            if mn == nil && resolve(row ? s.width : s.height, k, base: mainAvail) == nil && row && s.overflowX == "visible" { it.minMain = Swift.min(minContent(k), basis) }
            it.mainSize = Swift.max(it.minMain, Swift.min(it.maxMain, basis))
            it.crossAuto = (row ? s.height : s.width).isAuto
            items.append(it)
        }
        // 줄 나누기
        var lines: [[Int]] = []
        if wrap, let ma = mainAvail {
            var cur: [Int] = []; var sum = 0.0
            for (i, it) in items.enumerated() {
                let outer = it.mainSize + it.mMainStart + it.mMainEnd
                if !cur.isEmpty && sum + mainGap + outer > ma + 0.01 { lines.append(cur); cur = []; sum = 0 }
                sum += (cur.isEmpty ? 0 : mainGap) + outer; cur.append(i)
            }
            if !cur.isEmpty { lines.append(cur) }
        } else { lines = [Array(items.indices)] }
        if lines.isEmpty { lines = [[]] }
        // 각 줄에서 유연 길이 결정
        var lineCross: [Double] = []
        let containerMain: Double
        if let ma = mainAvail { containerMain = ma }
        else { // 세로 방향 높이 자동: 항목 합
            var best = 0.0
            for ln in lines { var s = 0.0; for (j, i) in ln.enumerated() { s += items[i].mainSize + items[i].mMainStart + items[i].mMainEnd + (j > 0 ? mainGap : 0) }; best = Swift.max(best, s) }
            containerMain = best
        }
        for ln in lines {
            var free = containerMain - Double(Swift.max(0, ln.count - 1)) * mainGap
            for i in ln { free -= items[i].mainSize + items[i].mMainStart + items[i].mMainEnd }
            if ln.isEmpty { lineCross.append(0); continue }
            let growing = free > 0
            // 반복 해결
            for i in ln { items[i].frozen = false }
            for _ in 0..<(ln.count + 1) {
                var rem = containerMain - Double(Swift.max(0, ln.count - 1)) * mainGap
                var sumF = 0.0, scaled = 0.0
                for i in ln {
                    rem -= items[i].mMainStart + items[i].mMainEnd
                    if items[i].frozen { rem -= items[i].mainSize } else { rem -= items[i].base; sumF += growing ? items[i].grow : items[i].shrink; scaled += (growing ? 0 : items[i].shrink * items[i].base) }
                }
                if sumF == 0 { break }
                if growing && sumF < 1 { rem *= sumF }
                var violation = 0.0
                var tentative: [Int: Double] = [:]
                for i in ln where !items[i].frozen {
                    var sz = items[i].base
                    if growing { if rem > 0 { sz += rem * items[i].grow / Swift.max(sumF, 1e-9) } }
                    else if rem < 0 && scaled > 0 { sz += rem * (items[i].shrink * items[i].base) / scaled }
                    let c = Swift.max(items[i].minMain, Swift.min(items[i].maxMain, Swift.max(0, sz)))
                    violation += c - sz; tentative[i] = c
                }
                var anyFreeze = false
                for i in ln where !items[i].frozen {
                    let c = tentative[i]!
                    let raw = c - 0
                    _ = raw
                    let isMin = c == items[i].minMain && violation > 0 || c == items[i].maxMain && violation < 0
                    if violation == 0 || isMin { items[i].mainSize = c; items[i].frozen = true; anyFreeze = true }
                    else { items[i].mainSize = c }
                }
                if !anyFreeze { for i in ln { items[i].frozen = true } }
                if ln.allSatisfy({ items[$0].frozen }) { break }
            }
        }
        // 교차 크기: 각 항목을 주 크기를 확정해 배치
        for (li, ln) in lines.enumerated() {
            var lc = 0.0
            for i in ln {
                let k = items[i].box; let s = k.style
                let ms = items[i].mainSize
                if row {
                    var fh: Double? = nil
                    if let h = resolve(s.height, k, base: definiteH) { fh = h + (s.boxSizingBorder ? 0 : vPad(k)) }
                    layoutBlockLevel(k, cbW: contentW, cbH: definiteH, forceW: ms, forceH: fh, parentIsFlex: true)
                    items[i].crossSize = k.h
                } else {
                    let cw = crossAvail ?? contentW
                    let fillW = crossFill(k, cw, true)
                    layoutBlockLevel(k, cbW: cw, cbH: containerMain, forceW: fillW, forceH: ms, parentIsFlex: true)
                    items[i].crossSize = k.w
                }
                lc = Swift.max(lc, items[i].crossSize + items[i].mCrossStart + items[i].mCrossEnd)
            }
            _ = li
            lineCross.append(lc)
        }
        // 컨테이너 교차 크기
        let totalCrossLines = lineCross.reduce(0, +) + Double(Swift.max(0, lines.count - 1)) * crossGap
        let containerCross = crossAvail ?? totalCrossLines
        if lines.count == 1 && crossAvail != nil { lineCross[0] = containerCross }
        // align-content (줄이 여러 개일 때)
        var crossOffsets: [Double] = []
        var extraBetween = 0.0, startOff = 0.0
        if lines.count > 1 || crossAvail != nil {
            let freeC = containerCross - totalCrossLines
            if lines.count > 1 {
                switch st.alignContent {
                case "flex-start", "start": break
                case "flex-end", "end": startOff = freeC
                case "center": startOff = freeC / 2
                case "space-between": if freeC > 0 { extraBetween = freeC / Double(lines.count - 1) }
                case "space-around": if freeC > 0 { extraBetween = freeC / Double(lines.count); startOff = extraBetween / 2 }
                default: // stretch
                    if freeC > 0 { let add = freeC / Double(lines.count); for i in lineCross.indices { lineCross[i] += add } }
                }
            }
        }
        var cp = startOff
        for lc in lineCross { crossOffsets.append(cp); cp += lc + crossGap + extraBetween }
        // 위치 지정
        for (li, ln) in lines.enumerated() {
            var used = Double(Swift.max(0, ln.count - 1)) * mainGap
            var autoCount = 0
            for i in ln { used += items[i].mainSize + items[i].mMainStart + items[i].mMainEnd; if items[i].autoMainStart { autoCount += 1 }; if items[i].autoMainEnd { autoCount += 1 } }
            let free = containerMain - used
            var lead = 0.0, between = mainGap
            if autoCount > 0 && free > 0 { /* auto 마진이 남은 공간을 먹는다 */ }
            else {
                switch st.justify {
                case "flex-end", "end", "right": lead = free
                case "center": lead = free / 2
                case "space-between": if ln.count > 1 && free > 0 { between = mainGap + free / Double(ln.count - 1) }
                case "space-around": if free > 0 { let g = free / Double(ln.count); lead = g / 2; between = mainGap + g }
                case "space-evenly": if free > 0 { let g = free / Double(ln.count + 1); lead = g; between = mainGap + g }
                default: break
                }
            }
            var p = lead
            let order = rev ? Array(ln.reversed()) : ln
            if rev && !(autoCount > 0) { /* 역방향: 끝에서 시작 */ p = lead }
            for i in order {
                var it = items[i]
                let k = it.box; let s = k.style
                var ms = it.mMainStart, me = it.mMainEnd
                if autoCount > 0 && free > 0 { let share = free / Double(autoCount); if it.autoMainStart { ms += share }; if it.autoMainEnd { me += share } }
                p += ms
                it.pos = p
                p += it.mainSize + me + between
                // 교차 위치
                let lcSize = lineCross[li]
                var al = s.alignSelf == "auto" ? st.alignItems : s.alignSelf
                var cs = it.crossSize
                var cOff = it.mCrossStart
                if it.autoCrossStart || it.autoCrossEnd {
                    let fr = lcSize - cs - it.mCrossStart - it.mCrossEnd
                    if it.autoCrossStart && it.autoCrossEnd { cOff += fr / 2 } else if it.autoCrossStart { cOff += fr }
                    al = "none"
                }
                if al == "stretch" && it.crossAuto && !(it.autoCrossStart || it.autoCrossEnd) {
                    let target = Swift.max(0, lcSize - it.mCrossStart - it.mCrossEnd)
                    if target != cs {
                        if row { layoutBlockLevel(k, cbW: contentW, cbH: definiteH, forceW: it.mainSize, forceH: target, parentIsFlex: true) }
                        else { layoutBlockLevel(k, cbW: crossAvail ?? contentW, cbH: containerMain, forceW: target, forceH: it.mainSize, parentIsFlex: true) }
                        cs = row ? k.h : k.w
                    }
                } else if al == "flex-end" || al == "end" { cOff += lcSize - cs - it.mCrossStart - it.mCrossEnd }
                else if al == "center" { cOff += (lcSize - cs - it.mCrossStart - it.mCrossEnd) / 2 }
                else if al == "baseline" {
                    // 첫 줄 기준선 정렬 (단순화: 줄 안 최대 기준선에 맞춤)
                    var maxBase = 0.0
                    for j in ln { let kb = items[j].box; maxBase = Swift.max(maxBase, (kb.baseline ?? 0) + items[j].mCrossStart) }
                    cOff = maxBase - (k.baseline ?? 0)
                }
                it.crossPos = crossOffsets[li] + cOff
                items[i] = it
                if row { k.x = org.x + it.pos; k.y = org.y + it.crossPos } else { k.x = org.x + it.crossPos; k.y = org.y + it.pos }
                if s.position == .relative { applyRelative(k, cbW: contentW, cbH: definiteH) }
            }
        }
        // 절대 자식 등록
        for k in b.kids where !k.isText && !k.inFlow { registerAbsOne(b, k, staticX: org.x, staticY: org.y) }
        let mainTotal = containerMain
        b.contentH = row ? (definiteH ?? totalCrossLines) : (definiteH ?? mainTotal)
        if row, let f = lines.first?.first { b.baseline = items[f].box.baseline.map { items[f].box.y + $0 } }
        // 스크롤 영역
        var sw = 0.0, sh = 0.0
        for it in items { sw = Swift.max(sw, it.box.x - org.x + it.box.w + it.mCrossEnd * (row ? 0 : 1) + (row ? it.mMainEnd : 0)); sh = Swift.max(sh, it.box.y - org.y + it.box.h) }
        b.scrollW = Swift.max(contentW, sw); b.scrollH = Swift.max(b.contentH, sh)
    }

    /// 교차축 채움 너비 (stretch 가 아니면 shrink-to-fit)
    func crossFill(_ k: Box, _ cw: Double, _ vertical: Bool) -> Double? {
        let s = k.style
        if let w = resolve(s.width, k, base: cw) { return w + (s.boxSizingBorder ? 0 : hPad(k)) }
        let al = s.alignSelf == "auto" ? (k.parent?.style.alignItems ?? "stretch") : s.alignSelf
        if al == "stretch" && !s.marginAuto.l && !s.marginAuto.r { return Swift.max(0, cw - s.margin.l - s.margin.r) }
        return Swift.min(maxContent(k), Swift.max(minContent(k), cw - s.margin.l - s.margin.r))
    }
}
