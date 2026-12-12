// 상호작용 기본 동작: 클릭 합성, 체크박스/라디오/range/select/details/label, 텍스트 입력 편집, 터치 스크롤.
import Foundation

final class UIInteract {
    static let shared = UIInteract()
    var downTarget: El? = nil
    var downPos = (x: 0.0, y: 0.0)
    var lastPos = (x: 0.0, y: 0.0)
    var dragRange: El? = nil
    var scrollTarget: El? = nil
    var scrolled = false
    var moved = false
    /// select 를 누르면 UI 계층이 목록을 띄운다 (선택하면 index 로 콜백)
    var presentSelect: ((El, [El], @escaping (Int?) -> Void) -> Void)? = nil
    /// 텍스트 입력이 포커스되면 소프트 키보드 요청
    var wantsKeyboard: ((Bool) -> Void)? = nil

    func commonAncestor(_ a: El?, _ b: El?) -> El? {
        var n = a
        while let x = n { if x.contains(b ?? x) && b != nil { return x }; n = x.parent }
        return nil
    }

    // 포인터 누름
    func down(_ tgt: El, x: Double, y: Double, kind: String) {
        downTarget = tgt; downPos = (x, y); lastPos = (x, y); moved = false; scrolled = false
        UIState.active = tgt
        scrollTarget = kind == "touch" ? UIRoot.shared.scrollable(from: tgt, dx: 0, dy: 1) ?? UIRoot.shared.scrollable(from: tgt, dx: 1, dy: 0) : nil
        if tgt.tag == "input" && tgt.attrs["type"] == "range" && !tgt.disabled { dragRange = tgt; setRange(tgt, x: x, fire: "input") }
    }
    func move(x: Double, y: Double, kind: String, buttons: Int) {
        if let r = dragRange { setRange(r, x: x, fire: "input"); lastPos = (x, y); return }
        if kind == "touch", let sc = scrollTarget {
            let dy = lastPos.y - y, dx = lastPos.x - x
            if scrolled || hypot(x - downPos.x, y - downPos.y) > 6 { scrolled = true; UIRoot.shared.scroll(sc, dx: dx, dy: dy) }
        }
        if hypot(x - downPos.x, y - downPos.y) > 6 { moved = true }
        lastPos = (x, y)
        // 마우스 호버
        if kind == "mouse" { let h = UIRoot.shared.hit(x, y); if UIState.hover !== h { UIState.hover = h } }
    }
    /// 누름 해제: 클릭을 합성하고 기본 동작을 실행
    func up(_ tgt: El, x: Double, y: Double, kind: String) {
        defer { downTarget = nil; UIState.active = nil; dragRange = nil; scrollTarget = nil }
        if let r = dragRange { let e = Ev("change"); e.target = r; r.dispatchEvent(e); return }
        guard let d = downTarget else { return }
        if scrolled { return }
        guard let ca = commonAncestor(d, tgt) else { return }
        let c = Ev("click"); c.target = ca; c.clientX = x; c.clientY = y; c.pageX = x; c.pageY = y; c.button = 0
        if ca.disabled || (ca.closest("button")?.disabled ?? false) { return }
        activate(ca, c, x: x)
    }

    func activate(_ e: El, _ c: Ev, x: Double) {
        // 체크박스/라디오는 클릭 처리기보다 먼저 상태가 바뀐다 (웹과 동일)
        var cur: El? = e
        var control: El? = nil
        while let n = cur { if n.tag == "input" || n.tag == "select" || n.tag == "textarea" || n.tag == "button" || n.tag == "summary" || n.tag == "label" { control = n; break }; cur = n.parent }
        if let ctl = control, ctl.tag == "input", ctl === e || e.contains(ctl) {
            let ty = ctl.attrs["type"] ?? "text"
            if ty == "checkbox" { ctl.checked.toggle(); domTouch() }
            else if ty == "radio" { selectRadio(ctl) }
        }
        e.dispatchEvent(c)
        if c.defaultPrevented { return }
        guard let ctl = control else { blurIfOutside(e); return }
        switch ctl.tag {
        case "input":
            let ty = ctl.attrs["type"] ?? "text"
            if ty == "checkbox" || ty == "radio" { fire(ctl, "input"); fire(ctl, "change") }
            else if ty == "range" { }
            else { focusInput(ctl, x: x) }
        case "textarea": focusInput(ctl, x: x)
        case "select": openSelect(ctl)
        case "summary":
            if let det = ctl.parent, det.tag == "details" { det.open.toggle(); domTouch(); fire(det, "toggle") }
        case "label":
            var target: El? = nil
            if let f = ctl.attrs["for"] { target = document.getElementById(f) } else { target = ctl.querySelector("input,select,textarea,button") }
            if let t = target, t !== e, !ctl.contains(e) || t.tag != "input" || true { if !(e === t || t.contains(e)) { let cc = Ev("click"); cc.target = t; activate(t, cc, x: x) } }
        default: break
        }
        if ctl.tag != "input" && ctl.tag != "textarea" { blurIfOutside(e) }
    }
    func fire(_ e: El, _ t: String) { let ev = Ev(t); ev.target = e; e.dispatchEvent(ev) }
    func blurIfOutside(_ e: El) {
        if let a = document.activeElement, !a.contains(e), a.tag == "input" || a.tag == "textarea" { a.blur(); fire(a, "blur"); wantsKeyboard?(false); domTouch() }
    }
    func selectRadio(_ r: El) {
        if let name = r.attrs["name"] { document.documentElement.traverse { if $0.tag == "input" && $0.attrs["type"] == "radio" && $0.attrs["name"] == name { $0.checked = false } } }
        r.checked = true; domTouch()
    }
    func focusInput(_ e: El, x: Double) {
        if document.activeElement !== e { document.activeElement?.blur(); e.focus(); fire(e, "focus") }
        if let (b, m) = UIRoot.shared.boxFor(e), let inv = m.inverted() {
            // 클릭 위치 -> 캐럿
            let p = inv.apply(x, 0).0 - b.style.border.l.w - b.style.padding.l
            var best = e.value.count, acc = 0.0
            var i = 0
            for ch in e.value { let w = textWidth(String(ch), b.style); if acc + w / 2 > p { best = i; break }; acc += w; i += 1 }
            e.userData["caret"] = best
        } else { e.userData["caret"] = e.value.count }
        wantsKeyboard?(true); domTouch()
    }
    func openSelect(_ s: El) {
        let opts = s.options
        presentSelect?(s, opts) { [weak self] idx in
            guard let i = idx, i >= 0, i < opts.count else { return }
            self?.chooseOption(s, i)
        }
    }
    func chooseOption(_ s: El, _ i: Int) {
        let opts = s.options
        guard i >= 0, i < opts.count else { return }
        for o in opts { o.selected = false }
        opts[i].selected = true; s.value = opts[i].value; domTouch()
        fire(s, "input"); fire(s, "change")
    }
    func setRange(_ r: El, x: Double, fire: String) {
        guard let (b, m) = UIRoot.shared.boxFor(r), let inv = m.inverted() else { return }
        let lx = inv.apply(x, 0).0
        let mn = Double(r.attrs["min"] ?? "0") ?? 0, mx = Double(r.attrs["max"] ?? "100") ?? 100, st = Double(r.attrs["step"] ?? "1") ?? 1
        let th = 8.0
        let f = Swift.max(0, Swift.min(1, (lx - th) / Swift.max(1, b.w - th * 2)))
        var v = mn + f * (mx - mn)
        if st > 0 { v = mn + ((v - mn) / st).rounded() * st }
        v = Swift.max(mn, Swift.min(mx, v))
        let s = v == v.rounded() ? String(Int(v)) : String(v)
        if r.value != s { r.value = s; domTouch(); self.fire(r, fire) }
    }

    // MARK: 키보드: 입력 요소 편집
    /// keydown 이 처리되지 않았을 때 포커스된 입력 요소에 적용. 소비했으면 true.
    func keyEdit(_ key: String, ctrl: Bool, meta: Bool, shift: Bool) -> Bool {
        guard let e = document.activeElement, e.tag == "input" || e.tag == "textarea" else { return false }
        let ty = e.attrs["type"] ?? "text"
        if ty == "range" {
            let st = Double(e.attrs["step"] ?? "1") ?? 1, mn = Double(e.attrs["min"] ?? "0") ?? 0, mx = Double(e.attrs["max"] ?? "100") ?? 100
            var v = Double(e.value) ?? mn; var d = 0.0
            if key == "ArrowRight" || key == "ArrowUp" { d = st } else if key == "ArrowLeft" || key == "ArrowDown" { d = -st } else { return false }
            v = Swift.max(mn, Swift.min(mx, v + d)); e.value = v == v.rounded() ? String(Int(v)) : String(v); domTouch(); fire(e, "input"); fire(e, "change"); return true
        }
        if ty == "checkbox" || ty == "radio" { if key == " " { e.checked.toggle(); domTouch(); fire(e, "input"); fire(e, "change"); return true }; return false }
        var caret = min(max(0, (e.userData["caret"] as? Int) ?? e.value.count), e.value.count)
        var chars = Array(e.value)
        var changed = false
        switch key {
        case "Backspace": if caret > 0 { chars.remove(at: caret - 1); caret -= 1; changed = true }
        case "Delete": if caret < chars.count { chars.remove(at: caret); changed = true }
        case "ArrowLeft": caret = max(0, caret - 1)
        case "ArrowRight": caret = min(chars.count, caret + 1)
        case "Home": caret = 0
        case "End": caret = chars.count
        case "Enter": if e.tag == "textarea" { chars.insert("\n", at: caret); caret += 1; changed = true } else { return true }
        default:
            if key.count == 1 && !ctrl && !meta {
                if let ml = Int(e.attrs["maxlength"] ?? ""), chars.count >= ml { return true }
                chars.insert(contentsOf: Array(key), at: caret); caret += 1; changed = true
            } else if (ctrl || meta) && key.lowercased() == "v" {
                let t = clipboardReadSync(); if !t.isEmpty { chars.insert(contentsOf: Array(t), at: caret); caret += t.count; changed = true }
            } else if (ctrl || meta) && key.lowercased() == "a" { caret = chars.count }
            else { return false }
        }
        e.userData["caret"] = caret
        if changed { e.value = String(chars); fire(e, "input") }
        domTouch()
        return true
    }
    /// 소프트 키보드 / IME 가 넘기는 문자열 삽입
    func insertText(_ s: String) {
        for ch in s { _ = keyEdit(String(ch) == "\n" ? "Enter" : String(ch), ctrl: false, meta: false, shift: false) }
    }
}
func clipboardReadSync() -> String { return ClipboardBridge.read?() ?? "" }
enum ClipboardBridge { static var read: (() -> String)? = nil }
