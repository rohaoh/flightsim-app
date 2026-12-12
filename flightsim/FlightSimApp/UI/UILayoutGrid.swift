// 그리드 레이아웃
import Foundation

struct TDef {
    var minPx: Double? = nil, maxPx: Double? = nil, maxFr: Double? = nil
    var minAuto = false, maxAuto = false
    var minContent = false, maxContent = false
}
struct GridItem { var box: Box; var c0 = 0, c1 = 1, r0 = 0, r1 = 1 }   // [c0,c1) 열, [r0,r1) 행

extension UILayout {
    // MARK: 트랙 목록 파싱
    func parseTracks(_ s: String, avail: Double?, gap: Double, ctx: LenCtx) -> [TDef] {
        var out: [TDef] = []
        func one(_ t: String) -> TDef {
            var d = TDef()
            if t == "auto" { d.minAuto = true; d.maxAuto = true; return d }
            if t == "min-content" { d.minContent = true; d.maxContent = true; return d }
            if t == "max-content" { d.minContent = false; d.maxContent = true; d.minAuto = true; return d }
            if t.hasSuffix("fr"), let f = Double(t.dropLast(2)) { d.minAuto = true; d.maxFr = f; return d }
            if t.hasPrefix("minmax("), t.hasSuffix(")") {
                let p = cssSplit(String(t.dropFirst(7).dropLast()), ",")
                if p.count == 2 {
                    let a = one(p[0]), b = one(p[1])
                    d.minPx = a.minPx ?? a.maxPx; d.minAuto = a.minAuto && a.minPx == nil && a.maxPx == nil; d.minContent = a.minContent
                    d.maxPx = b.maxPx; d.maxFr = b.maxFr; d.maxAuto = b.maxAuto; d.maxContent = b.maxContent
                    if b.maxFr == nil && b.maxPx == nil && !b.maxAuto && !b.maxContent { d.maxAuto = true }
                    return d
                }
            }
            var c = ctx; c.percentBase = avail
            if let v = CSSLen.parse(t, c) { d.minPx = v; d.maxPx = v; return d }
            d.minAuto = true; d.maxAuto = true; return d
        }
        for t in cssSplit(s, " ") where !t.isEmpty {
            if t.hasPrefix("repeat("), t.hasSuffix(")") {
                let inner = cssSplit(String(t.dropFirst(7).dropLast()), ",")
                guard inner.count >= 2 else { continue }
                let list = cssSplit(inner[1...].joined(separator: ","), " ").map(one)
                var n = Int(inner[0]) ?? 1
                if inner[0] == "auto-fill" || inner[0] == "auto-fit" {
                    let mn = list.map { $0.minPx ?? $0.maxPx ?? 0 }.reduce(0, +) + Double(Swift.max(0, list.count - 1)) * gap
                    if let a = avail, mn > 0 { n = Swift.max(1, Int((a + gap) / (mn + gap))) } else { n = 1 }
                }
                for _ in 0..<Swift.max(0, n) { out.append(contentsOf: list) }
            } else { out.append(one(t)) }
        }
        return out
    }

    // MARK: 배치 계획
    func lineIndex(_ s: String, _ total: Int) -> (Int?, Int?) {   // (선 번호 0기준, span)
        let t = s.trimmingCharacters(in: .whitespaces)
        if t == "auto" || t.isEmpty { return (nil, nil) }
        if t.hasPrefix("span") { return (nil, Int(t.dropFirst(4).trimmingCharacters(in: .whitespaces)) ?? 1) }
        if let n = Int(t) { return (n > 0 ? n - 1 : total + 1 + n, nil) }
        return (nil, nil)
    }
    func gridPlan(_ b: Box, nCols: Int, nRowsExplicit: Int) -> (items: [GridItem], rows: Int, cols: Int) {
        let st = b.style
        let colFlow = st.gridFlow.hasPrefix("column")
        var items: [GridItem] = []
        var occ: [[Bool]] = []                    // occ[row][col]
        var cols = Swift.max(1, nCols), rows = Swift.max(0, nRowsExplicit)
        func ensure(_ r: Int, _ c: Int) { while occ.count <= r { occ.append(Array(repeating: false, count: Swift.max(cols, 1))) }; for i in occ.indices where occ[i].count <= c { occ[i].append(contentsOf: Array(repeating: false, count: c + 1 - occ[i].count)) } }
        func free(_ r: Int, _ c: Int, _ rs: Int, _ cs: Int) -> Bool { ensure(r + rs - 1, c + cs - 1); for i in r..<(r + rs) { for j in c..<(c + cs) where occ[i][j] { return false } }; return true }
        func mark(_ r: Int, _ c: Int, _ rs: Int, _ cs: Int) { ensure(r + rs - 1, c + cs - 1); for i in r..<(r + rs) { for j in c..<(c + cs) { occ[i][j] = true } }; rows = Swift.max(rows, r + rs); cols = Swift.max(cols, c + cs) }
        let kids = b.kids.filter { !$0.isText && $0.inFlow }
        var curR = 0, curC = 0
        for k in kids {
            let s = k.style
            let (cs0, cspan0) = lineIndex(s.gcStart, cols), (ce0, cspan1) = lineIndex(s.gcEnd, cols)
            let (rs0, rspan0) = lineIndex(s.grStart, rows), (re0, rspan1) = lineIndex(s.grEnd, rows)
            var cspan = 1, rspan = 1
            if let a = cspan0 { cspan = a } else if let a = cspan1 { cspan = a } else if let a = cs0, let e = ce0 { cspan = Swift.max(1, e - a) }
            if let a = rspan0 { rspan = a } else if let a = rspan1 { rspan = a } else if let a = rs0, let e = re0 { rspan = Swift.max(1, e - a) }
            var c0: Int? = cs0 ?? (cspan1 != nil && ce0 != nil ? ce0! - cspan : nil), r0: Int? = rs0 ?? (rspan1 != nil && re0 != nil ? re0! - rspan : nil)
            if cspan0 == nil && cspan1 != nil, cs0 == nil, let e = ce0 { c0 = Swift.max(0, e - cspan) }
            if let c = c0, let r = r0 { ensure(r + rspan - 1, c + cspan - 1); mark(r, c, rspan, cspan); items.append(GridItem(box: k, c0: c, c1: c + cspan, r0: r, r1: r + rspan)); continue }
            if let c = c0 {   // 열 고정, 행 자동
                var r = 0; while !free(r, c, rspan, cspan) { r += 1 }
                mark(r, c, rspan, cspan); items.append(GridItem(box: k, c0: c, c1: c + cspan, r0: r, r1: r + rspan)); continue
            }
            if let r = r0 {   // 행 고정, 열 자동
                var c = 0; while !free(r, c, rspan, cspan) { c += 1; if c + cspan > Swift.max(cols, 1) && !colFlow { c = 0; break } }
                mark(r, c, rspan, cspan); items.append(GridItem(box: k, c0: c, c1: c + cspan, r0: r, r1: r + rspan)); continue
            }
            // 완전 자동 (희소 배치)
            if !colFlow {
                while true {
                    if curC + cspan > Swift.max(cols, nCols) { curC = 0; curR += 1; continue }
                    if free(curR, curC, rspan, cspan) { break }
                    curC += 1
                }
                mark(curR, curC, rspan, cspan); items.append(GridItem(box: k, c0: curC, c1: curC + cspan, r0: curR, r1: curR + rspan)); curC += cspan
            } else {
                let nr = Swift.max(rows, nRowsExplicit, 1)
                while true {
                    if curR + rspan > nr { curR = 0; curC += 1; continue }
                    if free(curR, curC, rspan, cspan) { break }
                    curR += 1
                }
                mark(curR, curC, rspan, cspan); items.append(GridItem(box: k, c0: curC, c1: curC + cspan, r0: curR, r1: curR + rspan)); curR += rspan
            }
        }
        return (items, Swift.max(rows, 1), Swift.max(cols, 1))
    }

    /// 트랙 크기 결정. sizeOf(item, axis) 로 내용 크기를 구한다.
    func sizeTracks(_ defs: [TDef], items: [(start: Int, span: Int, minC: Double, maxC: Double)], avail: Double?, gap: Double, stretchAuto: Bool) -> [Double] {
        var sizes = Array(repeating: 0.0, count: defs.count), caps = Array(repeating: Double.infinity, count: defs.count)
        for (i, d) in defs.enumerated() {
            if let m = d.minPx { sizes[i] = m }
            if let m = d.maxPx { caps[i] = m }
        }
        // 내용에 따른 크기 (span 1 먼저, 다음 span 큰 것)
        for pass in 0..<2 {
            for it in items where (pass == 0) == (it.span == 1) {
                let tr = Array(it.start..<Swift.min(defs.count, it.start + it.span)); if tr.isEmpty { continue }
                // 자동/내용 트랙만 영향
                let contentTracks = tr.filter { defs[$0].minAuto || defs[$0].maxAuto || defs[$0].minContent || defs[$0].maxContent }
                if contentTracks.isEmpty { continue }
                let fixed = tr.filter { !contentTracks.contains($0) }.map { sizes[$0] }.reduce(0, +) + Double(tr.count - 1) * gap
                for t in contentTracks {
                    let d = defs[t]
                    let need = (d.maxContent && !d.minContent ? it.maxC : (d.maxAuto || d.maxFr != nil ? (d.maxFr != nil ? it.minC : it.maxC) : it.minC))
                    let share = Swift.max(0, need - fixed) / Double(contentTracks.count)
                    if d.maxFr != nil { sizes[t] = Swift.max(sizes[t], pass == 0 ? it.minC / 1 : share) }
                    else { sizes[t] = Swift.max(sizes[t], share) }
                    if caps[t] < sizes[t] { sizes[t] = caps[t] }
                }
            }
        }
        // fr 분배
        let frSum = defs.compactMap { $0.maxFr }.reduce(0, +)
        if let a = avail {
            let used = sizes.enumerated().filter { defs[$0.offset].maxFr == nil }.map { $0.element }.reduce(0, +) + Double(Swift.max(0, defs.count - 1)) * gap
            if frSum > 0 {
                var rem = a - used; var fr = frSum
                var done = Array(repeating: false, count: defs.count)
                var changed = true
                while changed && fr > 0 {
                    changed = false
                    let per = Swift.max(0, rem) / fr
                    for (i, d) in defs.enumerated() where d.maxFr != nil && !done[i] {
                        let want = per * (d.maxFr ?? 0)
                        if sizes[i] > want { rem -= sizes[i]; fr -= d.maxFr ?? 0; done[i] = true; changed = true }
                    }
                }
                let per = fr > 0 ? Swift.max(0, rem) / fr : 0
                for (i, d) in defs.enumerated() where d.maxFr != nil && !done[i] { sizes[i] = Swift.max(sizes[i], per * (d.maxFr ?? 0)) }
            } else if stretchAuto {
                let autos = defs.indices.filter { defs[$0].maxAuto }
                if !autos.isEmpty { let tot = sizes.reduce(0, +) + Double(Swift.max(0, defs.count - 1)) * gap; let extra = a - tot; if extra > 0 { for i in autos { sizes[i] += extra / Double(autos.count) } } }
            }
        } else {
            for (i, d) in defs.enumerated() where d.maxFr != nil { sizes[i] = Swift.max(sizes[i], items.filter { $0.start <= i && i < $0.start + $0.span }.map { $0.maxC / Double($0.span) }.max() ?? 0) }
        }
        return sizes
    }

    func gridDefs(_ b: Box, contentW: Double?) -> (cols: [TDef], rows: [TDef]) {
        let st = b.style
        let c = parseTracks(st.gridCols, avail: contentW, gap: st.colGap, ctx: st.ctx)
        let r = parseTracks(st.gridRows, avail: nil, gap: st.rowGap, ctx: st.ctx)
        return (c, r)
    }
    func autoDef(_ s: String, ctx: LenCtx) -> TDef { return parseTracks(s, avail: nil, gap: 0, ctx: ctx).first ?? { var d = TDef(); d.minAuto = true; d.maxAuto = true; return d }() }

    func gridIntrinsic(_ b: Box, max: Bool) -> Double {
        let st = b.style
        let (cd0, rd0) = gridDefs(b, contentW: nil); _ = rd0
        let plan = gridPlan(b, nCols: cd0.count, nRowsExplicit: 0)
        var cd = cd0; while cd.count < plan.cols { cd.append(autoDef(st.gridAutoCols, ctx: st.ctx)) }
        let its = plan.items.map { (start: $0.c0, span: $0.c1 - $0.c0, minC: self.outerMinW($0.box), maxC: self.outerMaxW($0.box)) }
        let sizes = sizeTracks(cd, items: its, avail: nil, gap: st.colGap, stretchAuto: false)
        let s = sizes.reduce(0, +) + Double(Swift.max(0, sizes.count - 1)) * st.colGap
        _ = max
        return s
    }
    func outerMinW(_ k: Box) -> Double { return minContent(k) + k.style.margin.l + k.style.margin.r }
    func outerMaxW(_ k: Box) -> Double {
        var w = maxContent(k)
        if case .px(let v) = k.style.width { w = v + (k.style.boxSizingBorder ? 0 : hPad(k)) }
        return w + k.style.margin.l + k.style.margin.r
    }

    func layoutGrid(_ b: Box, contentW: Double, definiteH: Double?) {
        let st = b.style
        let org = b.contentOrigin
        var (cd, rd) = gridDefs(b, contentW: contentW)
        let plan = gridPlan(b, nCols: cd.count, nRowsExplicit: rd.count)
        while cd.count < plan.cols { cd.append(autoDef(st.gridAutoCols, ctx: st.ctx)) }
        while rd.count < plan.rows { rd.append(autoDef(st.gridAutoRows, ctx: st.ctx)) }
        // 열 크기
        let cItems = plan.items.map { (start: $0.c0, span: $0.c1 - $0.c0, minC: self.outerMinW($0.box), maxC: self.outerMaxW($0.box)) }
        let colW = sizeTracks(cd, items: cItems, avail: contentW, gap: st.colGap, stretchAuto: true)
        func span(_ s: [Double], _ a: Int, _ e: Int, _ gap: Double) -> Double { var t = 0.0; for i in a..<e { t += s[i] }; return t + Double(Swift.max(0, e - a - 1)) * gap }
        // 항목 내용 높이로 행 크기 결정
        var itemH: [Double] = Array(repeating: 0, count: plan.items.count)
        for (i, it) in plan.items.enumerated() {
            let k = it.box; let s = k.style
            let aw = span(colW, it.c0, it.c1, st.colGap) - s.margin.l - s.margin.r
            let stretchW = (s.justifySelf == "auto" ? st.justifyItems : s.justifySelf) == "stretch" && s.width.isAuto
            layoutBlockLevel(k, cbW: aw, cbH: nil, forceW: stretchW ? Swift.max(0, aw) : nil, forceH: nil, parentIsFlex: false, shrink: !stretchW)
            itemH[i] = k.h + s.margin.t + s.margin.b
        }
        let rItems = plan.items.enumerated().map { (start: $0.element.r0, span: $0.element.r1 - $0.element.r0, minC: itemH[$0.offset], maxC: itemH[$0.offset]) }
        let rowH = sizeTracks(rd, items: rItems, avail: definiteH, gap: st.rowGap, stretchAuto: definiteH != nil && st.alignContent == "stretch")
        // 위치
        var colX = [Double](repeating: 0, count: colW.count), rowY = [Double](repeating: 0, count: rowH.count)
        var x = 0.0; for i in colW.indices { colX[i] = x; x += colW[i] + st.colGap }
        var y = 0.0; for i in rowH.indices { rowY[i] = y; y += rowH[i] + st.rowGap }
        for it in plan.items {
            let k = it.box; let s = k.style
            let aw = span(colW, it.c0, it.c1, st.colGap), ah = span(rowH, it.r0, it.r1, st.rowGap)
            let jw = s.justifySelf == "auto" ? st.justifyItems : s.justifySelf, al = s.alignSelf == "auto" ? (st.alignItems == "normal" ? "stretch" : st.alignItems) : s.alignSelf
            let fw: Double? = (jw == "stretch" && s.width.isAuto) ? Swift.max(0, aw - s.margin.l - s.margin.r) : nil
            let fh: Double? = (al == "stretch" && s.height.isAuto) ? Swift.max(0, ah - s.margin.t - s.margin.b) : nil
            layoutBlockLevel(k, cbW: aw - s.margin.l - s.margin.r, cbH: ah, forceW: fw, forceH: fh, parentIsFlex: false, shrink: fw == nil)
            var px = colX[it.c0] + s.margin.l, py = rowY[it.r0] + s.margin.t
            switch jw { case "end", "flex-end", "right": px += aw - k.w - s.margin.l - s.margin.r; case "center": px += (aw - k.w - s.margin.l - s.margin.r) / 2; default: break }
            switch al { case "end", "flex-end": py += ah - k.h - s.margin.t - s.margin.b; case "center": py += (ah - k.h - s.margin.t - s.margin.b) / 2; default: break }
            k.x = org.x + px; k.y = org.y + py
            if s.position == .relative { applyRelative(k, cbW: contentW, cbH: definiteH) }
        }
        for k in b.kids where !k.isText && !k.inFlow { registerAbsOne(b, k, staticX: org.x, staticY: org.y) }
        let total = (rowH.reduce(0, +) + Double(Swift.max(0, rowH.count - 1)) * st.rowGap)
        b.contentH = definiteH ?? total
        b.scrollW = Swift.max(contentW, colW.reduce(0, +) + Double(Swift.max(0, colW.count - 1)) * st.colGap); b.scrollH = Swift.max(b.contentH, total)
    }
}
