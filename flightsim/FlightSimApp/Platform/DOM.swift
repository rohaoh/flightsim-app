// DOM 대응 (UI 상태 모델): 원본 코드가 만드는 요소 트리·속성·클래스·스타일·이벤트를 그대로 흉내 낸다.
// SwiftUI 화면은 이 트리를 읽어 그린다(DOMRev 가 바뀔 때마다 갱신). 게임 코드는 원본과 같은 호출을 쓴다.
import Foundation

var DOMRev = 0
var DOMNotify: (() -> Void)? = nil
/// 스타일에 영향 없는 변경(글자 내용만)은 domTouchText: DOMRev 만 올리고 DOMStyleRev 는 그대로 (스타일 캐시 유지)
var DOMStyleRev = 0
var DOMTouchTally: [String: Int]? = nil
func domTouch(_ f: String = #function, _ l: Int = #line) { if DOMTouchTally != nil { DOMTouchTally!["\(f):\(l)", default: 0] += 1 }; DOMRev &+= 1; DOMStyleRev &+= 1; DOMNotify?() }
/// 인라인 스타일만 바뀐 요소: 그 요소와 후손의 스타일 캐시만 무효화
var DOMDirty: [El] = []
func domTouchStyle(_ e: El?) { if let e = e { if DOMTouchTally != nil { DOMTouchTally!["S:\(e.tag)#\(e.id).\(e.kids.count)", default: 0] += 1 }; DOMDirty.append(e); DOMRev &+= 1; DOMNotify?() } else { domTouch() } }
@inline(__always) func domTouchText() { DOMRev &+= 1; DOMNotify?() }

struct DRect { var left = 0.0, top = 0.0, width = 0.0, height = 0.0
    var right: Double { return left + width }
    var bottom: Double { return top + height }
    var x: Double { return left }
    var y: Double { return top } }

final class TouchPt { var identifier = 0, clientX = 0.0, clientY = 0.0; init(_ i: Int = 0, _ x: Double = 0, _ y: Double = 0) { identifier = i; clientX = x; clientY = y } }
final class Ev {
    var type: String
    var target: El? = nil, currentTarget: El? = nil
    var clientX = 0.0, clientY = 0.0, pageX = 0.0, pageY = 0.0, offsetX = 0.0, offsetY = 0.0
    var pointerId = 1, pointerType = "mouse", button = 0, buttons = 0, isPrimary = true
    var deltaX = 0.0, deltaY = 0.0
    var key = "", code = "", shiftKey = false, ctrlKey = false, altKey = false, metaKey = false, repeat_ = false
    var touches: [TouchPt] = [], changedTouches: [TouchPt] = []
    var detail: Any? = nil, data: Any? = nil
    var defaultPrevented = false, stopped = false
    init(_ t: String) { type = t }
    func preventDefault() { defaultPrevented = true }
    func stopPropagation() { stopped = true }
    func stopImmediatePropagation() { stopped = true }
}

final class ClassList {
    var items: [String] = []
    unowned var owner: El
    init(_ o: El) { owner = o }
    func contains(_ c: String) -> Bool { return items.contains(c) }
    func add(_ c: String...) { var ch = false; for x in c where !items.contains(x) && !x.isEmpty { items.append(x); ch = true }; if ch { domTouch(); owner.notifyAttr() } }
    func insert(_ c: String) { add(c) }
    func remove(_ c: String...) { var ch = false; for x in c where items.contains(x) { items.removeAll { $0 == x }; ch = true }; if ch { domTouch(); owner.notifyAttr() } }
    @discardableResult func toggle(_ c: String, _ force: Bool? = nil) -> Bool {
        let on = force ?? !items.contains(c)
        let had = items.contains(c)
        if on { if !had { items.append(c) } } else { items.removeAll { $0 == c } }
        if on != had { domTouch(); owner.notifyAttr() }
        return on
    }
    func replace(_ a: String, _ b: String) { if let i = items.firstIndex(of: a) { items[i] = b; domTouch() } }
    var string: String { get { return items.joined(separator: " ") } set { items = newValue.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }).map(String.init); domTouch() } }
    var length: Int { return items.count }
}
final class StyleDecl {
    weak var owner: El?
    var props: [String: String] = [:]
    var order: [String] = []
    subscript(_ k: String) -> String? {
        get { return props[StyleDecl.norm(k)] }
        set { let n = StyleDecl.norm(k); let before = props[n]; if let v = newValue, !v.isEmpty { if props[n] == nil { order.append(n) }; props[n] = v } else { props[n] = nil; order.removeAll { $0 == n } }; if props[n] != before { domTouchStyle(owner) } }
    }
    static func norm(_ k: String) -> String {
        if k.hasPrefix("--") || !k.contains(where: { $0.isUppercase }) { return k }
        var o = ""; for ch in k { if ch.isUppercase { o += "-" + ch.lowercased() } else { o.append(ch) } }; return o
    }
    var display: String { get { return props["display"] ?? "" } set { self["display"] = newValue } }
    func setProperty(_ k: String, _ v: String) { self[k] = v }
    /// setProperty(k, v, 'important') — cssText 직렬화처럼 `값 !important` 로 보관
    func setProperty(_ k: String, _ v: String, _ pr: String) { self[k] = pr.isEmpty ? v : v + " !" + pr }
    func removeProperty(_ k: String) { self[k] = nil }
    func getPropertyValue(_ k: String) -> String { return props[k] ?? "" }
    var cssText: String {
        get { return order.map { $0 + ":" + (props[$0] ?? "") }.joined(separator: ";") }
        set {
            props = [:]; order = []
            for d in newValue.split(separator: ";") { let kv = d.split(separator: ":", maxSplits: 1); if kv.count == 2 { let k = kv[0].trimmingCharacters(in: .whitespaces), v = kv[1].trimmingCharacters(in: .whitespaces); if !k.isEmpty { props[k] = v; order.append(k) } } }
            domTouchStyle(owner)
        }
    }
}
final class Dataset {
    unowned var owner: El
    init(_ o: El) { owner = o }
    static func attr(_ k: String) -> String { var o = "data-"; for ch in k { if ch.isUppercase { o += "-" + ch.lowercased() } else { o.append(ch) } }; return o }
    subscript(_ k: String) -> String? { get { return owner.attrs[Dataset.attr(k)] } set { owner.setAttribute(Dataset.attr(k), newValue) } }
}

class El {
    var tag: String
    var id: String = "" { didSet { if !id.isEmpty { _elRegistry[id] = self }; attrs["id"] = id.isEmpty ? nil : id } }
    var textValue = ""                 // 텍스트 노드 내용
    var kids: [El] = []
    weak var parent: El? = nil
    var attrs: [String: String] = [:]
    var handlers: [String: (Ev) -> Void] = [:]
    var listeners: [(id: Int, type: String, fn: (Ev) -> Void, once: Bool, cap: Bool)] = []
    var rect = DRect()
    var layoutRect: DRect? = nil
    var clientSize: (width: Double, height: Double)? = nil
    var scrollTop = 0.0, scrollLeft = 0.0, scrollHeight = 0.0, scrollWidth = 0.0
    var value = "" { didSet { if value != oldValue { domTouch() } } }
    var checked = false { didSet { if checked != oldValue { domTouch() } } }
    var disabled = false { didSet { if disabled != oldValue { domTouch() } } }
    var open = false { didSet { if open != oldValue { domTouch() } } }
    var hidden = false { didSet { if hidden != oldValue { if hidden { attrs["hidden"] = "" } else { attrs["hidden"] = nil }; domTouch() } } }
    var selected = false { didSet { if selected != oldValue { domTouch() } } }
    var canvasRef: Canvas2D? = nil
    var userData: [String: Any] = [:]
    lazy var classes: ClassList = ClassList(self)
    var classList: ClassList { return classes }
    let style = StyleDecl()
    lazy var dataset: Dataset = Dataset(self)
    private static var nextL = 1

    init(_ idOrTag: String, tag: String? = nil) {
        if let t = tag { self.tag = t; self.id = idOrTag } else { self.tag = "div"; self.id = idOrTag }
        if !self.id.isEmpty { _elRegistry[self.id] = self; attrs["id"] = self.id }
    }
    init(tag: String) { self.tag = tag.lowercased(); style.owner = self }
    static func text(_ s: String) -> El { let e = El(tag: "#text"); e.textValue = s; return e }
    var isText: Bool { return tag == "#text" }

    // ---- 텍스트/HTML ----
    var textContent: String {
        get { if isText { return textValue }; var s = ""; for k in kids { s += k.textContent }; return s }
        set {
            if isText { textValue = newValue; if parent?.tag == "style" { domTouch() } else { domTouchText() }; notifyMutation(); return }
            if kids.count == 1 && kids[0].isText && kids[0].textValue == newValue { return }
            if kids.count == 1 && kids[0].isText && !newValue.isEmpty { kids[0].textValue = newValue; if tag == "style" { domTouch() } else { domTouchText() }; notifyChildren(); notifyMutation(); return }
            for k in kids { k.parent = nil }
            let onlyText = !kids.contains { !$0.isText }
            kids = newValue.isEmpty ? [] : [El.text(newValue)]; kids.forEach { $0.parent = self }; if onlyText && tag != "style" { domTouchStyle(self) } else { domTouch() }; notifyChildren(); notifyMutation()
        }
    }
    var innerText: String { get { return textContent } set { textContent = newValue } }
    var innerHTML: String {
        get { return kids.map { $0.outerHTML }.joined() }
        set { for k in kids { k.parent = nil }; kids = HTMLParser.parse(newValue); kids.forEach { $0.parent = self }; domTouch(); notifyChildren(); notifyMutation() }
    }
    var outerHTML: String {
        if isText { return HTMLParser.escape(textValue) }
        var s = "<" + tag
        for (k, v) in attrs.sorted(by: { $0.key < $1.key }) where k != "class" && k != "style" { s += " " + k + "=\"" + HTMLParser.escape(v, attr: true) + "\"" }
        if !classes.items.isEmpty { s += " class=\"" + classes.string + "\"" }
        let st = style.cssText; if !st.isEmpty { s += " style=\"" + st + "\"" }
        s += ">"; if HTMLParser.voidTags.contains(tag) { return s }
        return s + innerHTML + "</" + tag + ">"
    }
    var className: String { get { return classes.string } set { classes.string = newValue } }

    // ---- 속성 ----
    func getAttribute(_ k: String) -> String? {
        if k == "class" { return classes.items.isEmpty ? nil : classes.string }
        if k == "style" { let s = style.cssText; return s.isEmpty ? nil : s }
        return attrs[k]
    }
    var inSVG: Bool { var n: El? = self; while let x = n { if x.tag == "svg" { return true }; n = x.parent }; return false }
    func setAttribute(_ k: String, _ v: String?) {
        guard let v = v else { removeAttribute(k); return }
        if k == "class" { classes.string = v } else if k == "style" { style.cssText = v }
        else if k == "id" { id = v } else {
            if attrs[k] == v && k != "value" && k != "hidden" { return }
            attrs[k] = v
            // SVG 안쪽 그리기 속성은 CSS 선택자에 쓰이지 않는다: 스타일 캐시를 유지
            if k != "value" && k != "hidden" && k != "class" && k != "style" && k != "id" && inSVG { domTouchText(); return }
        }
        if k == "value" { value = v }
        if k == "hidden" { hidden = true }
        domTouch()
    }
    func removeAttribute(_ k: String) { if k == "class" { classes.items = [] } else if k == "style" { style.cssText = "" } else { attrs[k] = nil; if k == "hidden" { hidden = false } }; domTouch() }
    func hasAttribute(_ k: String) -> Bool { return getAttribute(k) != nil }
    var title: String { get { return attrs["title"] ?? "" } set { attrs["title"] = newValue; domTouch() } }
    var src: String { get { return attrs["src"] ?? "" } set { attrs["src"] = newValue; domTouch() } }
    var href: String { get { return attrs["href"] ?? "" } set { attrs["href"] = newValue; domTouch() } }
    var type: String { get { return attrs["type"] ?? "" } set { attrs["type"] = newValue; domTouch() } }
    var placeholder: String { get { return attrs["placeholder"] ?? "" } set { attrs["placeholder"] = newValue; domTouch() } }
    var tagName: String { return tag.uppercased() }

    // ---- 트리 ----
    var children: [El] { return kids.filter { !$0.isText } }
    var childNodes: [El] { return kids }
    var firstElementChild: El? { return kids.first { !$0.isText } }
    var lastElementChild: El? { return kids.last { !$0.isText } }
    var firstChild: El? { return kids.first }
    var lastChild: El? { return kids.last }
    var parentNode: El? { return parent }
    var nextSibling: El? { guard let p = parent, let i = p.kids.firstIndex(where: { $0 === self }), i + 1 < p.kids.count else { return nil }; return p.kids[i + 1] }
    var previousSibling: El? { guard let p = parent, let i = p.kids.firstIndex(where: { $0 === self }), i > 0 else { return nil }; return p.kids[i - 1] }
    var nextElementSibling: El? { var n = nextSibling; while let x = n, x.isText { n = x.nextSibling }; return n }
    @discardableResult func appendChild(_ c: El) -> El {
        c.parent?.removeChild(c); c.parent = self; kids.append(c); if !c.id.isEmpty { _elRegistry[c.id] = c }; domTouch(); notifyChildren(); return c
    }
    func append(_ cs: El...) { for c in cs { appendChild(c) } }
    func append(_ s: String) { appendChild(El.text(s)) }
    func prepend(_ c: El) { c.parent?.removeChild(c); c.parent = self; kids.insert(c, at: 0); domTouch() }
    @discardableResult func insertBefore(_ c: El, _ ref: El?) -> El {
        c.parent?.removeChild(c); c.parent = self
        if let r = ref, let i = kids.firstIndex(where: { $0 === r }) { kids.insert(c, at: i) } else { kids.append(c) }
        domTouch(); notifyChildren(); return c
    }
    @discardableResult func removeChild(_ c: El) -> El { if let i = kids.firstIndex(where: { $0 === c }) { kids.remove(at: i); c.parent = nil; domTouch(); notifyChildren() }; return c }
    func remove() { parent?.removeChild(self) }
    func replaceChildren(_ cs: [El] = []) { for k in kids { k.parent = nil }; kids = []; for c in cs { appendChild(c) }; domTouch() }
    /// insertAdjacentHTML(beforebegin | afterbegin | beforeend | afterend, html)
    func insertAdjacentHTML(_ pos: String, _ html: String) {
        let ns = HTMLParser.parse(html)
        switch pos {
        case "beforebegin": if let p = parent { for n in ns { p.insertBefore(n, self) } }
        case "afterbegin": for (i, n) in ns.enumerated() { n.parent?.removeChild(n); n.parent = self; kids.insert(n, at: i) }; domTouch(); notifyChildren()
        case "beforeend": for n in ns { appendChild(n) }
        case "afterend": if let p = parent { var ref = nextSibling; for n in ns { if let r = ref { p.insertBefore(n, r) } else { p.appendChild(n) }; ref = n.nextSibling } }
        default: break
        }
    }
    func after(_ c: El) { guard let p = parent else { return }; if let n = nextSibling { p.insertBefore(c, n) } else { p.appendChild(c) } }
    func before(_ c: El) { parent?.insertBefore(c, self) }
    func contains(_ c: El) -> Bool { var n: El? = c; while let x = n { if x === self { return true }; n = x.parent }; return false }
    func cloneNode(_ deep: Bool = true) -> El {
        let e = El(tag: tag); e.textValue = textValue; e.attrs = attrs.filter { $0.key != "id" }; e.classes.items = classes.items; e.style.props = style.props; e.style.order = style.order; e.value = value; e.checked = checked; e.open = open
        if deep { for k in kids { e.appendChild(k.cloneNode(true)) } }
        return e
    }
    func traverse(_ f: (El) -> Void) { f(self); for k in kids { k.traverse(f) } }

    // ---- 선택자 ----
    func matches(_ sel: String) -> Bool { return Selector.parse(sel).contains { $0.match(self, root: nil) } }
    func closest(_ sel: String) -> El? { let ss = Selector.parse(sel); var n: El? = self; while let x = n { if !x.isText, ss.contains(where: { $0.match(x, root: nil) }) { return x }; n = x.parent }; return nil }
    func querySelector(_ sel: String) -> El? { return querySelectorAll(sel).first }
    func querySelectorAll(_ sel: String) -> [El] {
        let ss = Selector.parse(sel); var out: [El] = []
        func walk(_ e: El) { for k in e.kids where !k.isText { if ss.contains(where: { $0.match(k, root: self) }) { out.append(k) }; walk(k) } }
        walk(self); return out
    }
    func getElementsByTagName(_ t: String) -> [El] { return querySelectorAll(t) }
    func getElementsByClassName(_ c: String) -> [El] { return querySelectorAll("." + c) }

    // ---- 이벤트 ----
    @discardableResult func addEventListener(_ type: String, capture: Bool = false, once: Bool = false, _ fn: @escaping (Ev) -> Void) -> Int {
        El.nextL += 1; let id = El.nextL; listeners.append((id: id, type: type, fn: fn, once: once, cap: capture)); return id
    }
    func removeEventListener(_ id: Int) { listeners.removeAll { $0.id == id } }
    func dispatchEvent(_ e: Ev) {
        if e.target == nil { e.target = self }
        // 경로: self -> parent ... -> document -> window
        var path: [El] = []; var n: El? = self
        while let x = n { path.append(x); n = x.parent }
        if !(self === document) && !(self === window) { path.append(document) }
        if !(self === window) { path.append(window) }
        // 캡처 단계 (바깥 -> 안)
        for x in path.reversed() where !(x === self) {
            if e.stopped { return }
            e.currentTarget = x
            for l in x.listeners where l.type == e.type && l.cap { if e.stopped { break }; l.fn(e); if l.once { x.removeEventListener(l.id) } }
        }
        if e.stopped { return }
        // 목표 + 버블 단계
        for (i, x) in path.enumerated() {
            if e.stopped { break }
            e.currentTarget = x
            if i == 0 { for l in x.listeners where l.type == e.type && l.cap { if e.stopped { break }; l.fn(e); if l.once { x.removeEventListener(l.id) } } }
            if let h = x.handlers[e.type] { h(e) }
            for l in x.listeners where l.type == e.type && !l.cap { if e.stopped { break }; l.fn(e); if l.once { x.removeEventListener(l.id) } }
        }
    }
    func click() { let e = Ev("click"); dispatchEvent(e) }
    /// MutationObserver(childList/characterData/subtree) 대응: 이 요소 또는 하위의 텍스트/자식이 바뀌면 호출
    var mutationObs: [() -> Void] = []
    func notifyMutation() { var n: El? = self; while let x = n { for f in x.mutationObs { f() }; n = x.parent } }
    func observeMutations(_ f: @escaping () -> Void) { mutationObs.append(f) }
    /// MutationObserver {childList:true} (직계 자식 변화) 대응
    var childObs: [() -> Void] = []
    /// MutationObserver {childList:true, subtree:true} 대응 (자손의 자식 변화도 받는다)
    var subObs: [() -> Void] = []
    func notifyChildren() { for f in childObs { f() }; var n: El? = self; while let x = n { for f in x.subObs { f() }; n = x.parent } }
    func observeSubtree(_ f: @escaping () -> Void) { subObs.append(f) }
    func observeChildren(_ f: @escaping () -> Void) { childObs.append(f) }
    /// MutationObserver {subtree:true, attributes:true, attributeFilter:['class']} 대응 (class 변화는 조상으로 전달)
    var attrObs: [() -> Void] = []
    func notifyAttr() { var n: El? = self; while let x = n { for f in x.attrObs { f() }; n = x.parent } }
    func observeClassChanges(_ f: @escaping () -> Void) { attrObs.append(f) }
    /// 원본 ext/58-atcfix 가 inp.focus 를 덮어쓰는 것의 대응: true 를 돌려주면 focus() 호출을 무시
    var focusGuard: (() -> Bool)? = nil
    func focus() { if let g = focusGuard, g() { return }; document.activeElement = self }
    func blur() { if document.activeElement === self { document.activeElement = nil } }
    func setPointerCapture(_ id: Int) {}
    func releasePointerCapture(_ id: Int) {}
    func scrollIntoView() {}
    func getBoundingClientRect() -> DRect { return rect }
    var clientWidth: Double { return clientSize?.width ?? rect.width }
    var clientHeight: Double { return clientSize?.height ?? rect.height }
    var offsetWidth: Double { return layoutRect?.width ?? rect.width }
    var offsetHeight: Double { return layoutRect?.height ?? rect.height }
    var offsetTop: Double { return layoutRect?.top ?? rect.top }
    var offsetLeft: Double { return layoutRect?.left ?? rect.left }
    // 자주 쓰는 on* 핸들러 (JS 의 el.onclick = fn)
    var onclick: ((Ev) -> Void)? { get { return handlers["click"] } set { handlers["click"] = newValue } }
    var ondblclick: ((Ev) -> Void)? { get { return handlers["dblclick"] } set { handlers["dblclick"] = newValue } }
    var onpointerdown: ((Ev) -> Void)? { get { return handlers["pointerdown"] } set { handlers["pointerdown"] = newValue } }
    var onpointermove: ((Ev) -> Void)? { get { return handlers["pointermove"] } set { handlers["pointermove"] = newValue } }
    var onpointerup: ((Ev) -> Void)? { get { return handlers["pointerup"] } set { handlers["pointerup"] = newValue } }
    var onpointercancel: ((Ev) -> Void)? { get { return handlers["pointercancel"] } set { handlers["pointercancel"] = newValue } }
    var onchange: ((Ev) -> Void)? { get { return handlers["change"] } set { handlers["change"] = newValue } }
    var oninput: ((Ev) -> Void)? { get { return handlers["input"] } set { handlers["input"] = newValue } }
    var onkeydown: ((Ev) -> Void)? { get { return handlers["keydown"] } set { handlers["keydown"] = newValue } }
    var onkeyup: ((Ev) -> Void)? { get { return handlers["keyup"] } set { handlers["keyup"] = newValue } }
    var onwheel: ((Ev) -> Void)? { get { return handlers["wheel"] } set { handlers["wheel"] = newValue } }
    var onfocus: ((Ev) -> Void)? { get { return handlers["focus"] } set { handlers["focus"] = newValue } }
    var onblur: ((Ev) -> Void)? { get { return handlers["blur"] } set { handlers["blur"] = newValue } }
    var onmousedown: ((Ev) -> Void)? { get { return handlers["mousedown"] } set { handlers["mousedown"] = newValue } }
    var onmouseup: ((Ev) -> Void)? { get { return handlers["mouseup"] } set { handlers["mouseup"] = newValue } }
    var onmousemove: ((Ev) -> Void)? { get { return handlers["mousemove"] } set { handlers["mousemove"] = newValue } }
    var onmouseenter: ((Ev) -> Void)? { get { return handlers["mouseenter"] } set { handlers["mouseenter"] = newValue } }
    var onmouseleave: ((Ev) -> Void)? { get { return handlers["mouseleave"] } set { handlers["mouseleave"] = newValue } }
    var ontouchstart: ((Ev) -> Void)? { get { return handlers["touchstart"] } set { handlers["touchstart"] = newValue } }
    var ontouchmove: ((Ev) -> Void)? { get { return handlers["touchmove"] } set { handlers["touchmove"] = newValue } }
    var ontouchend: ((Ev) -> Void)? { get { return handlers["touchend"] } set { handlers["touchend"] = newValue } }
    var onscroll: ((Ev) -> Void)? { get { return handlers["scroll"] } set { handlers["scroll"] = newValue } }
    var oncontextmenu: ((Ev) -> Void)? { get { return handlers["contextmenu"] } set { handlers["contextmenu"] = newValue } }
    var onload: ((Ev) -> Void)? { get { return handlers["load"] } set { handlers["load"] = newValue } }
    var onerror: ((Ev) -> Void)? { get { return handlers["error"] } set { handlers["error"] = newValue } }
    var ontoggle: ((Ev) -> Void)? { get { return handlers["toggle"] } set { handlers["toggle"] = newValue } }

    // ---- 캔버스 ----
    /// ext/99d-smooth: 캔버스 width/height 같은 값 재설정 건너뛰기 (guard)
    var szGuard = false
    var width: Double { get { return Double(canvas().width) } set { let n = Swift.max(0, Int(newValue)); if szGuard && canvas().width == n { return }; canvas().width = Int(newValue); attrs["width"] = String(Int(newValue)); domTouch() } }
    var height: Double { get { return Double(canvas().height) } set { let n = Swift.max(0, Int(newValue)); if szGuard && canvas().height == n { return }; canvas().height = Int(newValue); attrs["height"] = String(Int(newValue)); domTouch() } }
    func canvas() -> Canvas2D {
        if let c = canvasRef { return c }
        let c = Canvas2D(Int(Double(attrs["width"] ?? "300") ?? 300), Int(Double(attrs["height"] ?? "150") ?? 150)); canvasRef = c; return c
    }
    func getContext(_ kind: String = "2d") -> Canvas2DContext { return canvas().getContext(kind) }
}

var _elRegistry: [String: El] = [:]
/// document.getElementById (없으면 빈 요소를 만들어 등록: UI 화면이 채움)
func DOM(_ id: String) -> El {
    if let e = _elRegistry[id] { return e }
    let e = El(id); return e
}
func `$`(_ id: String) -> El { return DOM(id) }

final class Document: El {
    var body: El = El(tag: "body")
    var head: El = El(tag: "head")
    var documentElement: El = El(tag: "html")
    var fullscreenElement: El? = nil
    var activeElement: El? = nil
    var visibilityHidden = false
    init() { super.init(tag: "#document"); documentElement.append(head, body) }
    func getElementById(_ id: String) -> El? { return _elRegistry[id] }
    func createElement(_ t: String) -> El { return El(tag: t.lowercased()) }
    func createElementNS(_ ns: String, _ t: String) -> El { return El(tag: t) }
    func createTextNode(_ s: String) -> El { return El.text(s) }
    override func querySelectorAll(_ sel: String) -> [El] { return documentElement.querySelectorAll(sel) }
    override func querySelector(_ sel: String) -> El? { return documentElement.querySelector(sel) }
}
let document = Document()
let window: El = El(tag: "#window")
/// window.addEventListener
@discardableResult func addEventListener(_ type: String, capture: Bool = false, once: Bool = false, _ fn: @escaping (Ev) -> Void) -> Int { return window.addEventListener(type, capture: capture, once: once, fn) }
func el(_ t: String, _ c: String? = nil, _ p: El? = nil) -> El {
    let e = document.createElement(t); if let c = c, !c.isEmpty { e.className = c }; if let p = p { p.appendChild(e) }; return e
}

// ---- HTML 파서 ----
enum HTMLParser {
    static let voidTags: Set<String> = ["br", "img", "input", "hr", "meta", "link", "source", "wbr", "col", "area", "base", "param", "track", "embed"]
    static func escape(_ s: String, attr: Bool = false) -> String {
        var o = ""; for ch in s { switch ch { case "&": o += "&amp;"; case "<": o += "&lt;"; case ">": o += "&gt;"; case "\"" where attr: o += "&quot;"; default: o.append(ch) } }; return o
    }
    static func unescape(_ s: String) -> String {
        if !s.contains("&") { return s }
        var o = s
        for (a, b) in [("&nbsp;", "\u{00a0}"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&times;", "×"), ("&minus;", "−"), ("&middot;", "·"), ("&amp;", "&")] { o = o.replacingOccurrences(of: a, with: b) }
        return o
    }
    static func parse(_ html: String) -> [El] {
        let c = Array(html); var i = 0; let root = El(tag: "#frag"); var stack: [El] = [root]
        func cur() -> El { return stack[stack.count - 1] }
        func isNameCh(_ ch: Character) -> Bool { return ch.isLetter || ch.isNumber || ch == "-" || ch == "_" || ch == ":" }
        while i < c.count {
            if c[i] == "<" {
                if i + 3 < c.count, c[i + 1] == "!", c[i + 2] == "-", c[i + 3] == "-" { // 주석
                    var j = i + 4; while j + 2 < c.count && !(c[j] == "-" && c[j + 1] == "-" && c[j + 2] == ">") { j += 1 }; i = j + 3; continue
                }
                if i + 1 < c.count, c[i + 1] == "!" { while i < c.count && c[i] != ">" { i += 1 }; i += 1; continue }
                if i + 1 < c.count, c[i + 1] == "/" { // 닫는 태그
                    var j = i + 2; var name = ""; while j < c.count && c[j] != ">" { name.append(c[j]); j += 1 }; i = j + 1
                    let nm = name.trimmingCharacters(in: .whitespaces).lowercased()
                    if let k = stack.lastIndex(where: { $0.tag == nm }), k > 0 { stack.removeLast(stack.count - k) }
                    continue
                }
                if i + 1 < c.count, isNameCh(c[i + 1]) {
                    var j = i + 1; var name = ""; while j < c.count && isNameCh(c[j]) { name.append(c[j]); j += 1 }
                    let e = El(tag: name.lowercased()); var selfClose = false
                    while j < c.count && c[j] != ">" {
                        if c[j] == "/" { selfClose = true; j += 1; continue }
                        if c[j] == " " || c[j] == "\n" || c[j] == "\t" || c[j] == "\r" { j += 1; continue }
                        var an = ""; while j < c.count && !(c[j] == "=" || c[j] == ">" || c[j] == " " || c[j] == "/" || c[j] == "\n" || c[j] == "\t") { an.append(c[j]); j += 1 }
                        var av = ""; var has = false
                        while j < c.count && (c[j] == " " || c[j] == "\n" || c[j] == "\t") { j += 1 }
                        if j < c.count, c[j] == "=" {
                            has = true; j += 1; while j < c.count && (c[j] == " " || c[j] == "\n" || c[j] == "\t") { j += 1 }
                            if j < c.count, c[j] == "\"" || c[j] == "'" { let q = c[j]; j += 1; while j < c.count && c[j] != q { av.append(c[j]); j += 1 }; j += 1 }
                            else { while j < c.count && c[j] != " " && c[j] != ">" { av.append(c[j]); j += 1 } }
                        }
                        let k = an.lowercased(); let v = unescape(av)
                        if k == "class" { e.classes.items = v.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }).map(String.init) }
                        else if k == "style" { e.style.cssText = v }
                        else if k == "id" { e.id = v }
                        else if k == "hidden" { e.hidden = true; e.attrs["hidden"] = "" }
                        else if k == "open" { e.open = true; e.attrs["open"] = "" }
                        else if k == "value" { e.value = v; e.attrs["value"] = v }
                        else if k == "checked" { e.checked = true; e.attrs["checked"] = "" }
                        else if k == "disabled" { e.disabled = true; e.attrs["disabled"] = "" }
                        else if !k.isEmpty { e.attrs[k] = has ? v : "" }
                    }
                    i = j + 1
                    cur().kids.append(e); e.parent = cur()
                    if e.tag == "script" || e.tag == "style" { // 원문 그대로
                        var raw = ""; let close = "</" + e.tag
                        while i < c.count { if c[i] == "<", String(c[i..<Swift.min(c.count, i + close.count)]).lowercased() == close { break }; raw.append(c[i]); i += 1 }
                        while i < c.count && c[i] != ">" { i += 1 }; i += 1
                        if !raw.isEmpty { let t = El.text(raw); t.parent = e; e.kids.append(t) }
                        continue
                    }
                    if !selfClose && !voidTags.contains(e.tag) { stack.append(e) }
                    continue
                }
            }
            var t = ""; while i < c.count && c[i] != "<" { t.append(c[i]); i += 1 }
            if !t.isEmpty { let tn = El.text(unescape(t)); tn.parent = cur(); cur().kids.append(tn) }
            if i < c.count && c[i] == "<" && !(i + 1 < c.count && (isNameCh(c[i + 1]) || c[i + 1] == "/" || c[i + 1] == "!")) { cur().kids.append(El.text("<")); i += 1 }
        }
        let out = root.kids; out.forEach { $0.parent = nil }; return out
    }
}

// ---- CSS 선택자 ----
struct SelPart { var tag: String? = nil, id: String? = nil, classes: [String] = [], attrs: [(String, String?, String)] = [], pseudo: [String] = [], notSel: [SelPart] = [] }
struct Selector {
    var parts: [(comb: Character, p: SelPart)]    // comb: ' ' 자손, '>' 자식, '+' 인접
    static var cache: [String: [Selector]] = [:]
    static func parse(_ s: String) -> [Selector] {
        if let c = cache[s] { return c }
        var out: [Selector] = []
        for one in splitTop(s, ",") { let t = one.trimmingCharacters(in: .whitespacesAndNewlines); if !t.isEmpty { out.append(parseOne(t)) } }
        cache[s] = out; return out
    }
    static func splitTop(_ s: String, _ sep: Character) -> [String] {
        var out: [String] = [], cur = "", depth = 0, br = 0
        for ch in s { if ch == "(" { depth += 1 } else if ch == ")" { depth -= 1 } else if ch == "[" { br += 1 } else if ch == "]" { br -= 1 }
            if ch == sep && depth == 0 && br == 0 { out.append(cur); cur = "" } else { cur.append(ch) } }
        out.append(cur); return out
    }
    static func parseOne(_ s: String) -> Selector {
        var parts: [(Character, SelPart)] = []; let c = Array(s); var i = 0; var comb: Character = " "
        func ident() -> String { var o = ""; while i < c.count && (c[i].isLetter || c[i].isNumber || c[i] == "-" || c[i] == "_" || c[i] == "\\") { o.append(c[i]); i += 1 }; return o }
        while i < c.count {
            while i < c.count && (c[i] == " " || c[i] == "\n" || c[i] == "\t") { i += 1 }
            if i < c.count && (c[i] == ">" || c[i] == "+" || c[i] == "~") { comb = c[i]; i += 1; continue }
            if i >= c.count { break }
            var p = SelPart()
            if c[i] == "*" { i += 1 } else if c[i].isLetter { p.tag = ident().lowercased() }
            while i < c.count && c[i] != " " && c[i] != ">" && c[i] != "+" && c[i] != "~" {
                if c[i] == "#" { i += 1; p.id = ident() }
                else if c[i] == "." { i += 1; p.classes.append(ident()) }
                else if c[i] == "[" {
                    var j = i + 1; var body = ""; while j < c.count && c[j] != "]" { body.append(c[j]); j += 1 }; i = j + 1
                    var name = "", op: String? = nil, val = ""
                    if let r = body.range(of: "=") {
                        var nm = String(body[..<r.lowerBound]); val = String(body[r.upperBound...])
                        if let l = nm.last, "^$*~|".contains(l) { op = String(l) + "="; nm.removeLast() } else { op = "=" }
                        name = nm.trimmingCharacters(in: .whitespaces)
                        val = val.trimmingCharacters(in: .whitespaces); if val.count >= 2, (val.first == "\"" || val.first == "'") { val = String(val.dropFirst().dropLast()) }
                    } else { name = body.trimmingCharacters(in: .whitespaces) }
                    p.attrs.append((name, op, val))
                }
                else if c[i] == ":" {
                    i += 1; if i < c.count && c[i] == ":" { i += 1 }
                    let nm = ident()
                    if nm == "not", i < c.count, c[i] == "(" {
                        var j = i + 1; var depth = 1; var body = ""; while j < c.count { if c[j] == "(" { depth += 1 } else if c[j] == ")" { depth -= 1; if depth == 0 { break } }; body.append(c[j]); j += 1 }; i = j + 1
                        if let sel = parseOne(body).parts.first { p.notSel.append(sel.p) }
                    } else { p.pseudo.append(nm) }
                }
                else { i += 1 }
            }
            parts.append((comb, p)); comb = " "
        }
        return Selector(parts: parts)
    }
    static func matchPart(_ p: SelPart, _ e: El) -> Bool {
        if let t = p.tag, e.tag != t { return false }
        if let id = p.id, e.id != id { return false }
        for c in p.classes where !e.classes.contains(c) { return false }
        for (n, op, v) in p.attrs {
            guard let av = e.getAttribute(n) else { return false }
            guard let o = op else { continue }
            switch o { case "=": if av != v { return false }; case "^=": if !av.hasPrefix(v) { return false }; case "$=": if !av.hasSuffix(v) { return false }; case "*=": if !av.contains(v) { return false }; case "~=": if !av.split(separator: " ").contains(Substring(v)) { return false }; default: break }
        }
        for ps in p.pseudo {
            switch ps {
            case "first-child": if e.parent?.children.first !== e { return false }
            case "last-child": if e.parent?.children.last !== e { return false }
            case "checked": if !e.checked { return false }
            case "disabled": if !e.disabled { return false }
            default: break
            }
        }
        for n in p.notSel where matchPart(n, e) { return false }
        return true
    }
    func match(_ e: El, root: El?) -> Bool {
        func rec(_ idx: Int, _ el: El) -> Bool {
            guard Selector.matchPart(parts[idx].p, el) else { return false }
            if idx == 0 { return true }
            let comb = parts[idx].comb
            if comb == ">" { if let p = el.parent, !p.isText, p.tag != "#frag" { return rec(idx - 1, p) }; return false }
            if comb == "+" { if let p = el.parent, let i = p.children.firstIndex(where: { $0 === el }), i > 0 { return rec(idx - 1, p.children[i - 1]) }; return false }
            var n = el.parent; while let x = n { if x === root { return false }; if rec(idx - 1, x) { return true }; n = x.parent }; return false
        }
        if parts.isEmpty { return false }
        return rec(parts.count - 1, e)
    }
}

extension El {
    /// classList.toggle(name, force)
    func toggle(_ c: String, _ force: Bool) { _ = classes.toggle(c, force) }
}

extension El {
    /// Node.isConnected: 문서 트리에 붙어 있는지
    var isConnected: Bool { var e: El? = self; while let x = e { if x === document.documentElement { return true }; e = x.parent }; return false }
}

/// getComputedStyle(el).display 대응 (미니 DOM: hidden 이면 none, 인라인 display 가 있으면 그 값, 아니면 block)
struct ComputedStyleW { var display: String }
func getComputedStyle(_ e: El) -> ComputedStyleW {
    if e.hidden { return ComputedStyleW(display: "none") }
    return ComputedStyleW(display: e.style["display"] ?? "block")
}

