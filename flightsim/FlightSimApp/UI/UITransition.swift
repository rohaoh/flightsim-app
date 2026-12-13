// CSS transition: 다시 만들 때 바뀐 값(배경·글자색·테두리색·그림자·변환·투명도·너비·밝기)을 시간에 따라 보간한다.
// 스타일이 바뀌면 이전에 보이던 값에서 새 값으로 transition-duration 동안 움직인다.
import Foundation

struct TSnap {
    var bg = CSSColor.transparent, color = CSSColor.black
    var bc: [CSSColor] = [CSSColor.black, CSSColor.black, CSSColor.black, CSSColor.black]
    var shadows: [CSSShadow] = []
    var tf: (tx: Double, ty: Double, sx: Double, sy: Double, rot: Double) = (0, 0, 1, 1, 0)
    var opacity = 1.0, w = 0.0, bright = 1.0
}
enum TProp: Int { case bg, color, border, shadow, transform, opacity, width, filter }
struct TSpec { var props: [String]; var dur: Double; var delay: Double; var timing: String }

final class TState {
    var target: TSnap, cur: TSnap
    struct Run { var from: TSnap; var start: Double; var dur: Double; var delay: Double; var timing: String }
    var act: [TProp: Run] = [:]
    init(_ s: TSnap) { target = s; cur = s }
}

enum UITrans {
    static var specCache: [String: [TSpec]] = [:]
    static func parse(_ s: String) -> [TSpec] {
        if let c = specCache[s] { return c }
        var out: [TSpec] = []
        let str = s.trimmingCharacters(in: .whitespaces)
        if !str.isEmpty && str != "none" {
            for part in cssSplit(str, ",") {
                var sp = TSpec(props: [], dur: 0, delay: 0, timing: "ease"); var times = 0
                for t in cssSplit(part, " ") {
                    if t.hasSuffix("ms"), let v = Double(t.dropLast(2)) { if times == 0 { sp.dur = v } else { sp.delay = v }; times += 1 }
                    else if t.hasSuffix("s"), let v = Double(t.dropLast(1)) { if times == 0 { sp.dur = v * 1000 } else { sp.delay = v * 1000 }; times += 1 }
                    else if t == "ease" || t == "linear" || t == "ease-in" || t == "ease-out" || t == "ease-in-out" || t.hasPrefix("steps(") || t.hasPrefix("cubic-bezier(") { sp.timing = t }
                    else { sp.props.append(t) }
                }
                if sp.dur > 0 || sp.delay > 0 { out.append(sp) }
            }
        }
        specCache[s] = out; return out
    }
    static func snap(_ b: Box) -> TSnap {
        let s = b.style; var t = TSnap()
        t.bg = s.bg; t.color = s.color; t.bc = [s.border.t.color, s.border.r.color, s.border.b.color, s.border.l.color]
        t.shadows = s.shadows
        t.tf = (s.tx.resolve(b.w, s.ctx) ?? 0, s.ty.resolve(b.h, s.ctx) ?? 0, s.sx, s.sy, s.rot)
        t.opacity = s.opacity; t.w = b.w
        if let r = s.filterStr.range(of: "brightness("), let e = s.filterStr[r.upperBound...].firstIndex(of: ")") {
            let v = s.filterStr[r.upperBound..<e].trimmingCharacters(in: .whitespaces)
            t.bright = v.hasSuffix("%") ? (Double(v.dropLast()) ?? 100) / 100 : (Double(v) ?? 1)
        }
        return t
    }
    static func differs(_ a: TSnap, _ b: TSnap, _ p: TProp) -> Bool {
        switch p {
        case .bg: return a.bg != b.bg
        case .color: return a.color != b.color
        case .border: return a.bc != b.bc
        case .shadow:
            if a.shadows.count != b.shadows.count { return true }
            for i in 0..<a.shadows.count { let x = a.shadows[i], y = b.shadows[i]; if x.x != y.x || x.y != y.y || x.blur != y.blur || x.spread != y.spread || x.color != y.color || x.inset != y.inset { return true } }
            return false
        case .transform: return a.tf.tx != b.tf.tx || a.tf.ty != b.tf.ty || a.tf.sx != b.tf.sx || a.tf.sy != b.tf.sy || a.tf.rot != b.tf.rot
        case .opacity: return a.opacity != b.opacity
        case .width: return abs(a.w - b.w) > 0.01
        case .filter: return a.bright != b.bright
        }
    }
    static func names(_ p: TProp) -> [String] {
        switch p {
        case .bg: return ["background", "background-color", "all"]
        case .color: return ["color", "all"]
        case .border: return ["border-color", "border", "all"]
        case .shadow: return ["box-shadow", "all"]
        case .transform: return ["transform", "all"]
        case .opacity: return ["opacity", "all"]
        case .width: return ["width", "all"]
        case .filter: return ["filter", "all"]
        }
    }
    static func spec(_ specs: [TSpec], _ p: TProp) -> TSpec? {
        let n = names(p)
        var found: TSpec? = nil
        for sp in specs where sp.props.contains(where: { n.contains($0) }) { found = sp }   // 뒤의 것이 우선
        return found
    }
    /// 현재 보이는 값(진행 중이면 보간값)
    static func mixed(_ st: TState, _ now: Double) -> TSnap {
        var r = st.target
        for (p, run) in st.act {
            let t0 = now - run.start - run.delay
            let k = run.dur <= 0 ? 1 : Swift.max(0, Swift.min(1, t0 / run.dur))
            if t0 < 0 { assign(&r, run.from, p); continue }
            let e = UIAnim.ease(run.timing, k)
            switch p {
            case .bg: r.bg = UIAnim.lerpC(run.from.bg, st.target.bg, e)
            case .color: r.color = UIAnim.lerpC(run.from.color, st.target.color, e)
            case .border: r.bc = (0..<4).map { UIAnim.lerpC(run.from.bc[$0], st.target.bc[$0], e) }
            case .shadow:
                let x = run.from.shadows, y = st.target.shadows
                if x.count == y.count { r.shadows = (0..<x.count).map { i in var s = x[i]; s.x = UIAnim.lerp(x[i].x, y[i].x, e); s.y = UIAnim.lerp(x[i].y, y[i].y, e); s.blur = UIAnim.lerp(x[i].blur, y[i].blur, e); s.spread = UIAnim.lerp(x[i].spread, y[i].spread, e); s.color = UIAnim.lerpC(x[i].color, y[i].color, e); return s } }
                else { r.shadows = e < 0.5 ? x : y }
            case .transform:
                let a = run.from.tf, b = st.target.tf
                r.tf = (UIAnim.lerp(a.tx, b.tx, e), UIAnim.lerp(a.ty, b.ty, e), UIAnim.lerp(a.sx, b.sx, e), UIAnim.lerp(a.sy, b.sy, e), UIAnim.lerp(a.rot, b.rot, e))
            case .opacity: r.opacity = UIAnim.lerp(run.from.opacity, st.target.opacity, e)
            case .width: r.w = UIAnim.lerp(run.from.w, st.target.w, e)
            case .filter: r.bright = UIAnim.lerp(run.from.bright, st.target.bright, e)
            }
        }
        return r
    }
    static func assign(_ r: inout TSnap, _ s: TSnap, _ p: TProp) {
        switch p {
        case .bg: r.bg = s.bg; case .color: r.color = s.color; case .border: r.bc = s.bc; case .shadow: r.shadows = s.shadows
        case .transform: r.tf = s.tf; case .opacity: r.opacity = s.opacity; case .width: r.w = s.w; case .filter: r.bright = s.bright
        }
    }
    static let all: [TProp] = [.bg, .color, .border, .shadow, .transform, .opacity, .width, .filter]
}

extension UIRoot {
    /// 다시 만든 직후: 새 목표값을 이전 목표와 비교해 transition 시작
    func updateTransitions(_ now: Double) {
        guard let r = rootBox else { transState = [:]; transBoxes = []; return }
        var seen = Set<ObjectIdentifier>(); var list: [(Box, TState)] = []
        func walk(_ b: Box) {
            if let e = b.el, !b.style.transition.isEmpty, b.style.transition != "none" {
                let specs = UITrans.parse(b.style.transition)
                if !specs.isEmpty {
                    let id = ObjectIdentifier(e); seen.insert(id)
                    let ns = UITrans.snap(b)
                    if let st = transState[id] {
                        let curNow = UITrans.mixed(st, now)
                        for p in UITrans.all where UITrans.differs(st.target, ns, p) {
                            if let sp = UITrans.spec(specs, p) { st.act[p] = TState.Run(from: curNow, start: now, dur: sp.dur, delay: sp.delay, timing: sp.timing) }
                            else { st.act[p] = nil }
                        }
                        st.target = ns
                        list.append((b, st))
                    } else {
                        let st = TState(ns); transState[id] = st; list.append((b, st))
                    }
                }
            }
            for k in b.kids { walk(k) }
        }
        walk(r)
        for k in transState.keys where !seen.contains(k) { transState[k] = nil }
        transBoxes = list
    }
    /// 진행 중인 transition 이 있으면 그 값을 박스 스타일에 덮어쓴다. 바뀐 게 있으면 true.
    func applyTransitions(_ now: Double) -> Bool {
        var any = false
        for (b, st) in transBoxes {
            if st.act.isEmpty { continue }
            let cur = UITrans.mixed(st, now)
            // 마지막 프레임도 적용하되, 전환하지 않는 속성은 원래 CSS 값을 보존한다.
            let active = Set(st.act.keys)
            for (p, run) in st.act where now - run.start - run.delay >= run.dur { st.act[p] = nil }
            let s0 = b.style
            var s = s0
            s.bg = cur.bg; s.border.t.color = cur.bc[0]; s.border.r.color = cur.bc[1]; s.border.b.color = cur.bc[2]; s.border.l.color = cur.bc[3]
            s.shadows = cur.shadows; s.opacity = cur.opacity
            if active.contains(.transform) { s.hasTransform = true; s.tx = .px(cur.tf.tx); s.ty = .px(cur.tf.ty); s.sx = cur.tf.sx; s.sy = cur.tf.sy; s.rot = cur.tf.rot }
            if active.contains(.filter) { s.filterStr = "brightness(\(cur.bright))" }
            if cur.color != s0.color { recolor(b, from: s0.color, to: cur.color) ; s.color = cur.color }
            b.style = s
            if active.contains(.width) { b.w = cur.w }
            any = true
        }
        return any
    }
    private func recolor(_ b: Box, from: CSSColor, to: CSSColor) {
        for k in b.kids { if k.style.color == from { k.style.color = to; recolor(k, from: from, to: to) } }
    }
    var transitionsActive: Bool { return transBoxes.contains { !$0.1.act.isEmpty } }
}
