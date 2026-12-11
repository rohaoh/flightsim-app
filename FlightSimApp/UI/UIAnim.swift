// CSS 애니메이션 (@keyframes): opacity / transform / outline-color / box-shadow / background-position 만 보간한다
// (원본 CSS 가 쓰는 속성). 레이아웃에 영향을 주지 않는 속성이라 배치 후 박스 스타일에 직접 덮어쓴다.
import Foundation

struct CSSAnimSpec {
    var name = "", dur = 0.0, delay = 0.0, iter = 1.0, alt = false, fillF = false, fillB = false
    var timing = "ease"
    static func parse(_ s: String) -> CSSAnimSpec? {
        let str = s.trimmingCharacters(in: .whitespaces)
        if str.isEmpty || str == "none" { return nil }
        var a = CSSAnimSpec(); var times = 0
        for t in cssSplit(str, " ") {
            if t.hasSuffix("ms"), let v = Double(t.dropLast(2)) { if times == 0 { a.dur = v } else { a.delay = v }; times += 1 }
            else if t.hasSuffix("s"), let v = Double(t.dropLast(1)) { if times == 0 { a.dur = v * 1000 } else { a.delay = v * 1000 }; times += 1 }
            else if t == "infinite" { a.iter = .infinity }
            else if let n = Double(t) { a.iter = n }
            else if t == "alternate" || t == "alternate-reverse" { a.alt = true }
            else if t == "forwards" || t == "both" { a.fillF = true; if t == "both" { a.fillB = true } }
            else if t == "backwards" { a.fillB = true }
            else if t == "normal" || t == "reverse" || t == "running" || t == "paused" { }
            else if t == "ease" || t == "linear" || t == "ease-in" || t == "ease-out" || t == "ease-in-out" || t.hasPrefix("steps(") || t.hasPrefix("cubic-bezier(") { a.timing = t }
            else if a.name.isEmpty { a.name = t }
        }
        return a.name.isEmpty ? nil : a
    }
}

enum UIAnim {
    // ---- 타이밍 함수 ----
    static func bezier(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ x: Double) -> Double {
        func bx(_ t: Double) -> Double { let u = 1 - t; return 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t }
        func by(_ t: Double) -> Double { let u = 1 - t; return 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t }
        var lo = 0.0, hi = 1.0
        for _ in 0..<40 { let m = (lo + hi) / 2; if bx(m) < x { lo = m } else { hi = m } }
        return by((lo + hi) / 2)
    }
    static func ease(_ f: String, _ t: Double) -> Double {
        switch f {
        case "linear": return t
        case "ease": return bezier(0.25, 0.1, 0.25, 1, t)
        case "ease-in": return bezier(0.42, 0, 1, 1, t)
        case "ease-out": return bezier(0, 0, 0.58, 1, t)
        case "ease-in-out": return bezier(0.42, 0, 0.58, 1, t)
        default:
            if f.hasPrefix("cubic-bezier(") {
                let a = f.dropFirst(13).dropLast().split(separator: ",").map { Double($0.trimmingCharacters(in: .whitespaces)) ?? 0 }
                if a.count == 4 { return bezier(a[0], a[1], a[2], a[3], t) }
            }
            if f.hasPrefix("steps(") {
                let a = f.dropFirst(6).dropLast().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                let n = Swift.max(1, Int(a.first ?? "1") ?? 1); let start = a.count > 1 && (a[1] == "start" || a[1] == "jump-start")
                if t >= 1 { return 1 }
                let k = start ? Double(Int(t * Double(n)) + 1) : Double(Int(t * Double(n)))
                return Swift.min(1, k / Double(n))
            }
            return t
        }
    }

    // ---- 보간 값 ----
    struct Vals {
        var opacity: Double? = nil
        var tf: (tx: Double, ty: Double, sx: Double, sy: Double, rot: Double)? = nil
        var outline: CSSColor? = nil
        var shadows: [CSSShadow]? = nil
        var bgpos: String? = nil
    }
    static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { return a + (b - a) * t }
    static func lerpC(_ a: CSSColor, _ b: CSSColor, _ t: Double) -> CSSColor { return CSSColor(r: lerp(a.r, b.r, t), g: lerp(a.g, b.g, t), b: lerp(a.b, b.b, t), a: lerp(a.a, b.a, t)) }
    static func tfOf(_ s: Style) -> (Double, Double, Double, Double, Double) {
        var tx = 0.0, ty = 0.0
        if case .px(let v) = s.tx { tx = v }; if case .px(let v) = s.ty { ty = v }
        return (tx, ty, s.sx, s.sy, s.rot)
    }
    static func splitPos(_ p: String) -> [(Double, String)]? {
        var out: [(Double, String)] = []
        for t in cssSplit(p, " ") {
            if t.hasSuffix("%"), let v = Double(t.dropLast()) { out.append((v, "%")) }
            else if t.hasSuffix("px"), let v = Double(t.dropLast(2)) { out.append((v, "px")) }
            else if let v = Double(t) { out.append((v, "px")) }
            else { return nil }
        }
        if out.count == 1 { out.append((out[0].1 == "%" ? 50 : 0, out[0].1)) }
        return out.count == 2 ? out : nil
    }
    /// 키프레임 선언들에서 base(원래 스타일)를 기준으로 값을 만든다.
    static func values(_ decls: [CSSDecl], _ base: Style) -> Vals {
        var v = Vals()
        for d in decls {
            switch d.name {
            case "opacity": v.opacity = Double(d.value.trimmingCharacters(in: .whitespaces))
            case "transform": var s = Style(); if d.value != "none" { StyleBuilder.parseTransform(d.value, &s) }; v.tf = tfOf(s)
            case "outline-color": v.outline = CSSColor.parse(d.value)
            case "box-shadow": v.shadows = StyleBuilder.parseShadows(d.value, base)
            case "background-position": v.bgpos = d.value
            default: break
            }
        }
        return v
    }
    static func mix(_ a: Vals, _ b: Vals, _ t: Double, _ base: Style) -> Vals {
        var o = Vals()
        if a.opacity != nil || b.opacity != nil { o.opacity = lerp(a.opacity ?? base.opacity, b.opacity ?? base.opacity, t) }
        if a.tf != nil || b.tf != nil {
            let bt = tfOf(base); let x = a.tf ?? bt, y = b.tf ?? bt
            o.tf = (lerp(x.0, y.0, t), lerp(x.1, y.1, t), lerp(x.2, y.2, t), lerp(x.3, y.3, t), lerp(x.4, y.4, t))
        }
        if a.outline != nil || b.outline != nil { o.outline = lerpC(a.outline ?? base.outline.color, b.outline ?? base.outline.color, t) }
        if a.shadows != nil || b.shadows != nil {
            let x = a.shadows ?? base.shadows, y = b.shadows ?? base.shadows
            if x.count == y.count { var r: [CSSShadow] = []; for i in 0..<x.count { var s = x[i]; s.x = lerp(x[i].x, y[i].x, t); s.y = lerp(x[i].y, y[i].y, t); s.blur = lerp(x[i].blur, y[i].blur, t); s.spread = lerp(x[i].spread, y[i].spread, t); s.color = lerpC(x[i].color, y[i].color, t); r.append(s) }; o.shadows = r }
            else { o.shadows = t < 0.5 ? x : y }
        }
        if a.bgpos != nil || b.bgpos != nil {
            let baseP = base.bgLayers.first?.pos ?? "0% 0%"
            if let x = splitPos(a.bgpos ?? baseP), let y = splitPos(b.bgpos ?? baseP) {
                func f(_ i: Int) -> String { return x[i].1 == y[i].1 ? "\(lerp(x[i].0, y[i].0, t))\(x[i].1)" : (t < 0.5 ? "\(x[i].0)\(x[i].1)" : "\(y[i].0)\(y[i].1)") }
                o.bgpos = f(0) + " " + f(1)
            } else { o.bgpos = t < 0.5 ? (a.bgpos ?? baseP) : (b.bgpos ?? baseP) }
        }
        return o
    }
    /// elapsed(ms) 시점의 스타일을 base 에 덮어 돌려준다.
    static func styled(_ base: Style, _ spec: CSSAnimSpec, _ frames: [CSSKeyframe], elapsed: Double) -> Style {
        var t = elapsed - spec.delay
        if t < 0 { if !spec.fillB { return base }; t = 0 }
        let total = spec.dur * spec.iter
        var prog: Double, iterIdx = 0
        if spec.dur <= 0 { prog = 1 }
        else if t >= total && total.isFinite { if !spec.fillF { return base }; prog = 1; iterIdx = Int(spec.iter) - 1; if spec.iter.truncatingRemainder(dividingBy: 1) != 0 { prog = spec.iter.truncatingRemainder(dividingBy: 1); iterIdx = Int(spec.iter) } }
        else { let k = t / spec.dur; iterIdx = Int(k); prog = k - Double(iterIdx) }
        if spec.alt && iterIdx % 2 == 1 { prog = 1 - prog }
        // 키프레임 목록 (from/to 없으면 base 값)
        var fr = frames.sorted { $0.pct < $1.pct }
        if fr.first?.pct != 0 { fr.insert(CSSKeyframe(pct: 0, decls: []), at: 0) }
        if fr.last?.pct != 100 { fr.append(CSSKeyframe(pct: 100, decls: [])) }
        let p100 = prog * 100
        var i = 0
        while i + 1 < fr.count - 1 && fr[i + 1].pct <= p100 { i += 1 }
        let a = fr[i], b = fr[Swift.min(i + 1, fr.count - 1)]
        let span = b.pct - a.pct
        let local = span <= 0 ? 1 : Swift.max(0, Swift.min(1, (p100 - a.pct) / span))
        let e = ease(spec.timing, local)
        let v = mix(values(a.decls, base), values(b.decls, base), e, base)
        var s = base
        if let o = v.opacity { s.opacity = o }
        if let f = v.tf { s.hasTransform = true; s.tx = .px(f.tx); s.ty = .px(f.ty); s.sx = f.sx; s.sy = f.sy; s.rot = f.rot }
        if let c = v.outline { s.outline.color = c }
        if let sh = v.shadows { s.shadows = sh }
        if let bp = v.bgpos { for k in 0..<s.bgLayers.count { s.bgLayers[k].pos = bp } }
        return s
    }
}
