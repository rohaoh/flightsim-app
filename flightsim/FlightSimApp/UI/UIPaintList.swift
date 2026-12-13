// 그리기 순서(쌓임 맥락) 목록: 박스 트리 -> PaintOp 배열. 그리기와 히트 테스트가 같은 목록을 쓴다.
import Foundation

struct Mat {
    var a = 1.0, b = 0.0, c = 0.0, d = 1.0, tx = 0.0, ty = 0.0
    static let identity = Mat()
    func translated(_ x: Double, _ y: Double) -> Mat { var m = self; m.tx += a * x + c * y; m.ty += b * x + d * y; return m }
    /// self * o  (o 를 먼저 적용)
    func concat(_ o: Mat) -> Mat {
        return Mat(a: a * o.a + c * o.b, b: b * o.a + d * o.b, c: a * o.c + c * o.d, d: b * o.c + d * o.d, tx: a * o.tx + c * o.ty + tx, ty: b * o.tx + d * o.ty + ty)
    }
    func apply(_ x: Double, _ y: Double) -> (Double, Double) { return (a * x + c * y + tx, b * x + d * y + ty) }
    func inverted() -> Mat? {
        let det = a * d - b * c; if abs(det) < 1e-12 { return nil }
        let ia = d / det, ib = -b / det, ic = -c / det, id = a / det
        return Mat(a: ia, b: ib, c: ic, d: id, tx: -(ia * tx + ic * ty), ty: -(ib * tx + id * ty))
    }
    var isIdentityScaleless: Bool { return abs(a - 1) < 1e-9 && abs(d - 1) < 1e-9 && abs(b) < 1e-9 && abs(c) < 1e-9 }
}

final class ClipNode {
    let parent: ClipNode?
    let mat: Mat
    let w: Double, h: Double
    let radii: (Double, Double, Double, Double)
    init(parent: ClipNode?, mat: Mat, w: Double, h: Double, radii: (Double, Double, Double, Double)) { self.parent = parent; self.mat = mat; self.w = w; self.h = h; self.radii = radii }
    func contains(_ x: Double, _ y: Double) -> Bool {
        guard let inv = mat.inverted() else { return false }
        let p = inv.apply(x, y)
        if p.0 < 0 || p.1 < 0 || p.0 > w || p.1 > h { return false }
        return parent?.contains(x, y) ?? true
    }
}

enum PaintOp {
    case box(Box, Mat, ClipNode?)
    case clipBegin(ClipNode)
    case clipEnd
    case groupBegin(Box, Mat)         // opacity / filter / mask
    case groupEnd
}

final class PaintListBuilder {
    var ops: [PaintOp] = []
    let layout: UILayout
    private struct Deferred { var box: Box; var parentMat: Mat; var z: Int; var seq: Int; var clip: ClipNode? }
    private var seq = 0
    init(layout: UILayout) { self.layout = layout }

    func build(root: Box) -> [PaintOp] {
        ops = []; seq = 0
        var list: [Deferred] = []
        emit(root, parentMat: .identity, clip: nil, deferred: &list, asContext: true)
        flush(&list)
        return ops
    }
    private func flush(_ list: inout [Deferred]) {
        let sorted = list.sorted { $0.z != $1.z ? $0.z < $1.z : $0.seq < $1.seq }
        list = []
        for d in sorted { var sub: [Deferred] = []; emit(d.box, parentMat: d.parentMat, clip: d.clip, deferred: &sub, asContext: true); flush(&sub) }
    }
    /// position:sticky — 가장 가까운 스크롤 조상 안에서 top/bottom 한계에 붙는다 (부모 상자 밖으로는 나가지 않는다)
    func stickyOffset(_ b: Box) -> Double {
        let s = b.style
        var sc: Box? = b.parent
        var ay = b.y   // 스크롤 조상 내용 좌표계에서 b 의 위쪽 y
        while let c = sc, !(c.style.overflowY != "visible" || c.style.overflowX != "visible") { ay += c.y; sc = c.parent }
        guard let scb = sc else { return 0 }
        let scy = scb.el?.scrollTop ?? 0
        let portH = scb.h - scb.style.border.t.w - scb.style.border.b.w
        // 부모 상자(스크롤 조상 좌표계)
        var pTop = ay - b.y, pBottom = pTop
        if let p = b.parent, p !== scb { pTop = ay - b.y; pBottom = pTop + p.h - p.style.border.b.w - p.style.padding.b }
        else { pTop = 0; pBottom = Swift.max(scb.scrollH, portH) }
        var d = 0.0
        if let t = s.top.resolve(portH, s.ctx) {
            let visual = ay - scy
            if visual < t { d = t - visual }
            d = Swift.min(d, Swift.max(0, pBottom - (ay + b.h)))
        } else if let bt = s.bottom.resolve(portH, s.ctx) {
            let visualBottom = ay + b.h - scy
            if visualBottom > portH - bt { d = (portH - bt) - visualBottom }
            d = Swift.max(d, Swift.min(0, pTop - ay))
        }
        return d
    }
    func boxMatrix(_ b: Box, _ parentMat: Mat) -> Mat {
        var m = parentMat.translated(b.x, b.y)
        let s = b.style
        if s.position == .sticky { let d = stickyOffset(b); if d != 0 { m = m.translated(0, d) } }
        if s.hasTransform {
            let ox = b.w * s.originX, oy = b.h * s.originY
            let tx = s.tx.resolve(b.w, s.ctx) ?? 0, ty = s.ty.resolve(b.h, s.ctx) ?? 0
            m = m.translated(ox + tx, oy + ty)
            if s.rot != 0 { let r = s.rot * Double.pi / 180, cs = cos(r), sn = sin(r); m = m.concat(Mat(a: cs, b: sn, c: -sn, d: cs, tx: 0, ty: 0)) }
            if s.sx != 1 || s.sy != 1 { m = m.concat(Mat(a: s.sx, b: 0, c: 0, d: s.sy, tx: 0, ty: 0)) }
            m = m.translated(-ox, -oy)
        }
        return m
    }
    private func establishesContext(_ b: Box) -> Bool { return b.style.zIndex != nil && (b.isPositioned || (b.parent?.style.display == .flex || b.parent?.style.display == .grid)) || b.style.opacity < 1 || b.style.hasTransform || !b.style.filterStr.isEmpty }

    private func emit(_ b: Box, parentMat: Mat, clip: ClipNode?, deferred: inout [Deferred], asContext: Bool) {
        // opacity:0 는 서브트리 전체가 보이지 않는다. 그리지 않고 건너뛴다 (그룹 레이어를 만들면 보이지도 않는 요소마다 화면 크기 레이어 비용이 든다)
        if b.style.opacity <= 0.001 { return }
        let m = boxMatrix(b, parentMat)
        let s = b.style
        let grouped = s.opacity < 1 || (!s.filterStr.isEmpty && s.filterStr != "none") || !s.maskStr.isEmpty
        if grouped { ops.append(.groupBegin(b, m)) }
        ops.append(.box(b, m, clip))
        let clips = (s.overflowX != "visible" || s.overflowY != "visible") && b.replaced == nil
        var childClip = clip
        var localDeferred: [Deferred] = []
        if clips {
            let bl = s.border.l.w, bt = s.border.t.w
            let node = ClipNode(parent: clip, mat: m.translated(bl, bt), w: b.w - bl - s.border.r.w, h: b.h - bt - s.border.b.w, radii: s.radius)
            ops.append(.clipBegin(node)); childClip = node
        }
        let scx = clips ? (b.el?.scrollLeft ?? 0) : 0, scy = clips ? (b.el?.scrollTop ?? 0) : 0
        let childMat = m.translated(-scx, -scy)
        let listRef = clips || grouped || asContext || establishesContext(b)
        // 자식: 일반 흐름은 바로, 위치 지정/z-index 는 뒤로 미룸
        for k in b.kids {
            if k.isText {
                // 플렉스 컨테이너 안의 글자는 익명 항목이 배치 결과(frags)를 가진다
                if let a = k.anonWrap, a.parent === b, b.style.display == .flex || b.style.display == .inlineFlex {
                    var sub: [Deferred] = []
                    emit(a, parentMat: childMat, clip: childClip, deferred: &sub, asContext: false)
                    if listRef { localDeferred.append(contentsOf: sub) } else { deferred.append(contentsOf: sub) }
                }
                continue
            }
            let positioned = k.isPositioned
            let hasZ = k.style.zIndex != nil && (positioned || b.style.display == .flex || b.style.display == .inlineFlex || b.style.display == .grid)
            if positioned || hasZ {
                seq += 1
                let d = Deferred(box: k, parentMat: childMat, z: k.style.zIndex ?? 0, seq: seq, clip: childClip)
                if listRef { localDeferred.append(d) } else { deferred.append(d) }
            } else {
                var sub: [Deferred] = []
                emit(k, parentMat: childMat, clip: childClip, deferred: &sub, asContext: false)
                if listRef { localDeferred.append(contentsOf: sub) } else { deferred.append(contentsOf: sub) }
            }
        }
        if listRef { flush(&localDeferred) }
        if clips { ops.append(.clipEnd) }
        if grouped { ops.append(.groupEnd) }
    }
}
