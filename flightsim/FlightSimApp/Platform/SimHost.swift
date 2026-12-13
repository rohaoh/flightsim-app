// 플랫폼 뷰(MTKView / UI 오버레이)와 시뮬레이터 코어를 잇는 호스트. UI 프레임워크에 의존하지 않는다.
// 웹의 브라우저 역할: 창 크기(window.innerWidth), 프레임 구동(requestAnimationFrame), 입력 이벤트 전달.
import Foundation

final class SimHost {
    static let shared = SimHost()
    private(set) var booted = false
    private(set) var bootOK = false
    /// 화면 좌표의 요소 찾기 (UI 레이아웃이 연결한다). nil 이면 3D 캔버스(R.domElement)가 대상.
    var hitTest: ((Double, Double) -> El?)? = nil
    /// 부트가 끝난 뒤(맵 선택 화면이면 false) 한 번 호출
    var onBooted: ((Bool) -> Void)? = nil
    var pressedButtons = 0
    /// UI 가 바뀌어 다시 그려야 할 때 (오버레이 뷰가 연결)
    var onUIChanged: (() -> Void)? = nil
    private var uiDirty = false
    private var nextUIPaintAt = 0.0
    private var uiUrgent = false   // 클릭/키 입력: 스로틀을 건너뛰고 바로 다시 그린다

    /// 창 크기 설정 (w,h: 점 단위, scale: 화면 배율)
    func setWindow(_ w: Double, _ h: Double, scale: Double) {
        let changed = Display.innerWidth != w || Display.innerHeight != h || Display.devicePixelRatio != scale
        Display.innerWidth = w; Display.innerHeight = h; Display.devicePixelRatio = scale
        document.documentElement.rect = DRect(left: 0, top: 0, width: w, height: h)
        document.body.rect = DRect(left: 0, top: 0, width: w, height: h)
        if booted && changed { window.dispatchEvent(Ev("resize")) }
        if hitTest == nil { hitTest = { UIRoot.shared.hit($0, $1) } }
    }

    /// 첫 프레임 전에 한 번: 부트
    func bootIfNeeded() {
        if booted { return }
        booted = true
        RAF.driven = true
        ImageDecode.install(); NativeGlue.install()
        bootOK = appBoot()
        onBooted?(bootOK)
    }

    /// 디스플레이 링크 한 프레임
    func frame() {
        if !booted { bootIfNeeded() }
        // The map chooser runs before the renderer is created; keep updating its UI.
        R?.domElement.rect = DRect(left: 0, top: 0, width: Display.innerWidth, height: Display.innerHeight)
        RAF.pump()
        // Submit 3D work before CPU overlay drawing so the GPU can start immediately.
        if let m = R as? MetalRenderer { m.endFrame() }
        if UIRoot.shared.update(width: Display.innerWidth, height: Display.innerHeight, scale: Display.devicePixelRatio) {
            if UIRoot.shared.geometryChanged { UIRoot.shared.updateRects() }
            uiDirty = true
        }
        // UI 오버레이는 CPU(CoreGraphics)로 그려서 한 번에 수십 ms 가 든다. 3D 가 프레임을 얻도록 직전 그리기 시간의 2배가 지난 뒤에만 다시 그린다
        if uiDirty {
            let now = CFAbsoluteTimeGetCurrent()
            if uiUrgent || now >= nextUIPaintAt {
                uiDirty = false; uiUrgent = false
                onUIChanged?()
                let dt = CFAbsoluteTimeGetCurrent() - now
                // 메뉴(정지 화면 + 장식용 애니메이션)는 그리기 시간의 4배를 쉬어 UI 가 CPU 의 약 20% 이하만 쓰게 하고, 비행 중 계기/HUD 는 2배로 더 자주 갱신한다
                nextUIPaintAt = now + dt * (inMenu != 0 ? 4 : 2)
            }
        }
    }

    func setHidden(_ h: Bool) {
        if Display.documentHidden == h { return }
        Display.documentHidden = h
        document.dispatchEvent(Ev("visibilitychange"))
        if h { window.dispatchEvent(Ev("pagehide")); window.dispatchEvent(Ev("blur")) } else { window.dispatchEvent(Ev("focus")) }
    }

    // MARK: 포인터

    func pointer(_ type: String, x: Double, y: Double, id: Int = 1, button: Int = 0, kind: String = "mouse", primary: Bool = true) {
        let tgt = hitTest?(x, y) ?? R?.domElement ?? document.body
        let e = Ev(type)
        e.target = tgt
        e.clientX = x; e.clientY = y; e.pageX = x; e.pageY = y
        e.offsetX = x - tgt.rect.left; e.offsetY = y - tgt.rect.top
        e.pointerId = id; e.pointerType = kind; e.button = button; e.isPrimary = primary
        if type == "pointerdown" { pressedButtons |= (1 << button) } else if type == "pointerup" || type == "pointercancel" { pressedButtons &= ~(1 << button) }
        e.buttons = pressedButtons
        if type == "pointerdown" || type == "pointerup" { uiUrgent = true; uiDirty = true }
        if type == "pointerdown", tgt !== R?.domElement { UIInteract.shared.down(tgt, x: x, y: y, kind: kind) }
        if type == "pointermove" { UIInteract.shared.move(x: x, y: y, kind: kind, buttons: pressedButtons) }
        tgt.dispatchEvent(e)
        if type == "pointerup" || type == "pointercancel" {
            if type == "pointerup", tgt !== R?.domElement || UIInteract.shared.downTarget != nil { UIInteract.shared.up(tgt, x: x, y: y, kind: kind) }
            else { UIInteract.shared.downTarget = nil; UIState.active = nil }
        }
        // 마우스 호환 이벤트 (원본이 mousedown 도 쓴다)
        if kind == "mouse", type == "pointerdown" { let m = Ev("mousedown"); m.target = tgt; m.clientX = x; m.clientY = y; m.button = button; tgt.dispatchEvent(m) }
        // 터치는 원본 touch* 이벤트도 함께 보낸다 (touches 는 간단히 한 점)
        if kind == "touch" {
            let name = type == "pointerdown" ? "touchstart" : type == "pointermove" ? "touchmove" : type == "pointerup" ? "touchend" : "touchcancel"
            let t = Ev(name); t.target = tgt; t.clientX = x; t.clientY = y
            let tp = TouchPt(id, x, y)
            t.changedTouches = [tp]; t.touches = (type == "pointerup" || type == "pointercancel") ? [] : [tp]
            tgt.dispatchEvent(t)
        }
    }
    func wheel(x: Double, y: Double, dx: Double, dy: Double) {
        let tgt = hitTest?(x, y) ?? R?.domElement ?? document.body
        let e = Ev("wheel"); e.target = tgt; e.clientX = x; e.clientY = y; e.deltaX = dx; e.deltaY = dy
        tgt.dispatchEvent(e)
        if !e.defaultPrevented, let sc = UIRoot.shared.scrollable(from: tgt, dx: dx, dy: dy) { UIRoot.shared.scroll(sc, dx: dx, dy: dy) }
    }
    func contextMenu(x: Double, y: Double) {
        let tgt = hitTest?(x, y) ?? R?.domElement ?? document.body
        let e = Ev("contextmenu"); e.target = tgt; e.clientX = x; e.clientY = y; tgt.dispatchEvent(e)
    }

    // MARK: 키보드

    func key(_ down: Bool, key: String, code: String, shift: Bool = false, ctrl: Bool = false, alt: Bool = false, meta: Bool = false, repeat_: Bool = false) {
        let e = Ev(down ? "keydown" : "keyup")
        uiUrgent = true; uiDirty = true
        e.key = key; e.code = code; e.shiftKey = shift; e.ctrlKey = ctrl; e.altKey = alt; e.metaKey = meta; e.repeat_ = repeat_
        let tgt = document.activeElement ?? document.body
        e.target = tgt
        tgt.dispatchEvent(e)
        if down && !e.defaultPrevented && !(ctrl && key.lowercased() == "c") { _ = UIInteract.shared.keyEdit(key, ctrl: ctrl, meta: meta, shift: shift) }
    }
}

