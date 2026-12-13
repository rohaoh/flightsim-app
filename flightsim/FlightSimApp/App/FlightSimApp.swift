// 앱 진입점: SwiftUI + MetalKit (iOS 17+ / iPadOS / macOS 멀티플랫폼).
// 구성: 아래층 = MTKView(3D, 디스플레이 링크가 시뮬레이터 루프 구동), 위층 = DOM UI 오버레이(UI/UIOverlay.swift).
#if canImport(SwiftUI) && canImport(MetalKit)
import SwiftUI
import MetalKit

@main
struct FlightSimNativeApp: App {
    @Environment(\.scenePhase) private var phase
    var body: some SwiftUI.Scene {
        WindowGroup {
            RootView()
                .ignoresSafeArea()
                .background(SwiftUI.Color.black)
                #if os(macOS)
                .frame(minWidth: 960, minHeight: 600)
                #endif
                #if os(iOS)
                .statusBarHidden(true)               // 상단 바(시간/와이파이/배터리)는 숨기고, 아래에 작은 상태 표시를 따로 둔다
                .persistentSystemOverlays(.hidden)
                #endif
        }
        .onChange(of: phase) { _, p in SimHost.shared.setHidden(p != .active) }
    }
}

struct RootView: View {
    @Environment(\.displayScale) private var displayScale
    var body: some View {
        GeometryReader { geo in
            ZStack {
                MetalHostView()
                UIOverlayView().allowsHitTesting(false)
                #if os(iOS)
                BottomStatusView().allowsHitTesting(false)
                #endif
            }
            .onAppear { updateSize(geo.size) }
            .onChange(of: geo.size) { _, s in updateSize(s) }
        }
    }
    private func updateSize(_ s: CGSize) {
        let sc = Double(displayScale)
        SimHost.shared.setWindow(Double(s.width), Double(s.height), scale: sc)
    }
}

#if os(iOS)
/// 화면 왼쪽 아래 구석의 작은 상태 표시 (배경 없음): "12월 13일 23:05 · 배터리 87%"
struct BottomStatusView: View {
    private static let fmt: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "ko_KR"); f.dateFormat = "M월 d일 HH:mm"; return f }()
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let lv = UIDevice.current.batteryLevel
            let bat = lv < 0 ? "--%" : "\(Int((lv * 100).rounded()))%"
            Text(Self.fmt.string(from: ctx.date) + " · 배터리 " + bat)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(SwiftUI.Color.white.opacity(0.6))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .onAppear { UIDevice.current.isBatteryMonitoringEnabled = true }
    }
}
#endif

/// 화면 크기를 그대로 받는 MTKView (프레임 구동 + 입력)
final class SimMTKView: MTKView {
    #if os(macOS)
    override var acceptsFirstResponder: Bool { return true }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); window?.makeFirstResponder(self) }
    private func pt(_ e: NSEvent) -> (Double, Double) { let p = convert(e.locationInWindow, from: nil); return (Double(p.x), Double(bounds.height - p.y)) }
    override func mouseDown(with e: NSEvent) { let p = pt(e); SimHost.shared.pointer("pointerdown", x: p.0, y: p.1, button: 0) }
    override func mouseDragged(with e: NSEvent) { let p = pt(e); SimHost.shared.pointer("pointermove", x: p.0, y: p.1, button: 0) }
    override func mouseUp(with e: NSEvent) { let p = pt(e); SimHost.shared.pointer("pointerup", x: p.0, y: p.1, button: 0) }
    override func mouseMoved(with e: NSEvent) { let p = pt(e); SimHost.shared.pointer("pointermove", x: p.0, y: p.1, button: 0) }
    override func rightMouseDown(with e: NSEvent) { let p = pt(e); SimHost.shared.contextMenu(x: p.0, y: p.1); SimHost.shared.pointer("pointerdown", x: p.0, y: p.1, button: 2) }
    override func rightMouseUp(with e: NSEvent) { let p = pt(e); SimHost.shared.pointer("pointerup", x: p.0, y: p.1, button: 2) }
    override func rightMouseDragged(with e: NSEvent) { let p = pt(e); SimHost.shared.pointer("pointermove", x: p.0, y: p.1, button: 2) }
    override func scrollWheel(with e: NSEvent) { let p = pt(e); SimHost.shared.wheel(x: p.0, y: p.1, dx: Double(-e.scrollingDeltaX), dy: Double(-e.scrollingDeltaY) * (e.hasPreciseScrollingDeltas ? 1 : 16)) }
    override func keyDown(with e: NSEvent) { SimKeys.send(true, e.charactersIgnoringModifiers ?? "", Int(e.keyCode), e.modifierFlags, e.isARepeat) }
    override func keyUp(with e: NSEvent) { SimKeys.send(false, e.charactersIgnoringModifiers ?? "", Int(e.keyCode), e.modifierFlags, false) }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for t in trackingAreas { removeTrackingArea(t) }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil))
    }
    #else
    private var ids: [ObjectIdentifier: Int] = [:]
    private var nextId = 1
    private func idOf(_ t: UITouch) -> Int { let k = ObjectIdentifier(t); if let i = ids[k] { return i }; let i = nextId; nextId += 1; ids[k] = i; return i }
    private func send(_ type: String, _ ts: Set<UITouch>) {
        for t in ts { let p = t.location(in: self); let id = idOf(t)
            SimHost.shared.pointer(type, x: Double(p.x), y: Double(p.y), id: id, kind: "touch", primary: id == ids.values.min())
            if type == "pointerup" || type == "pointercancel" { ids[ObjectIdentifier(t)] = nil }
        }
    }
    override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) { send("pointerdown", t) }
    override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) { send("pointermove", t) }
    override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) { send("pointerup", t) }
    override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) { send("pointercancel", t) }
    override var canBecomeFirstResponder: Bool { return true }
    override func didMoveToWindow() { super.didMoveToWindow(); becomeFirstResponder() }
    override func pressesBegan(_ presses: Set<UIPress>, with e: UIPressesEvent?) { for p in presses { if let k = p.key { SimKeys.send(true, k.charactersIgnoringModifiers, k.keyCode, k.modifierFlags) } } }
    override func pressesEnded(_ presses: Set<UIPress>, with e: UIPressesEvent?) { for p in presses { if let k = p.key { SimKeys.send(false, k.charactersIgnoringModifiers, k.keyCode, k.modifierFlags) } } }
    override func pressesCancelled(_ presses: Set<UIPress>, with e: UIPressesEvent?) { pressesEnded(presses, with: e) }
    #endif
}

final class MetalCoordinator: NSObject, MTKViewDelegate {
    weak var view: MTKView?
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    func draw(in view: MTKView) {
        if let m = R as? MetalRenderer, m.drawableProvider == nil {
            m.drawableProvider = { [weak view] in
                guard let v = view, let d = v.currentDrawable else { return nil }
                return (d.texture, d)
            }
            m.drawableSizeChanged = { [weak view] w, h in view?.drawableSize = CGSize(width: w, height: h) }
        }
        SimHost.shared.frame()
    }
}

#if os(macOS)
struct MetalHostView: NSViewRepresentable {
    func makeCoordinator() -> MetalCoordinator { MetalCoordinator() }
    func makeNSView(context: Context) -> SimMTKView { makeSimView(context.coordinator) }
    func updateNSView(_ v: SimMTKView, context: Context) {}
}
#else
struct MetalHostView: UIViewRepresentable {
    func makeCoordinator() -> MetalCoordinator { MetalCoordinator() }
    func makeUIView(context: Context) -> SimMTKView { makeSimView(context.coordinator) }
    func updateUIView(_ v: SimMTKView, context: Context) {}
}
#endif

private func makeSimView(_ c: MetalCoordinator) -> SimMTKView {
    // 렌더러를 먼저 만들어 같은 Metal 장치를 쓴다 (부트 때 R = makeMetalRenderer())
    let v = SimMTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
    v.colorPixelFormat = .bgra8Unorm
    v.depthStencilPixelFormat = .invalid
    v.framebufferOnly = false
    v.preferredFramesPerSecond = 120
    v.enableSetNeedsDisplay = false
    v.isPaused = false
    v.autoResizeDrawable = false
    v.delegate = c
    c.view = v
    #if !os(macOS)
    let kp = KeyboardProxy(frame: .zero); v.addSubview(kp)
    UIInteract.shared.wantsKeyboard = { [weak kp, weak v] on in
        if on { _ = kp?.becomeFirstResponder() } else { _ = kp?.resignFirstResponder(); _ = v?.becomeFirstResponder() }
    }
    #endif
    return v
}

#if !os(macOS)
/// 소프트 키보드 입력용 보이지 않는 뷰
final class KeyboardProxy: UIView, UIKeyInput {
    var hasText: Bool { return true }
    override var canBecomeFirstResponder: Bool { return true }
    func insertText(_ text: String) {
        for ch in text {
            let k = ch == "\n" ? "Enter" : String(ch)
            SimHost.shared.key(true, key: k, code: "", shift: false)
            SimHost.shared.key(false, key: k, code: "", shift: false)
        }
    }
    func deleteBackward() { SimHost.shared.key(true, key: "Backspace", code: "Backspace"); SimHost.shared.key(false, key: "Backspace", code: "Backspace") }
    var autocorrectionType: UITextAutocorrectionType { get { .no } set {} }
    var autocapitalizationType: UITextAutocapitalizationType { get { .none } set {} }
    var spellCheckingType: UITextSpellCheckingType { get { .no } set {} }
    override func pressesBegan(_ presses: Set<UIPress>, with e: UIPressesEvent?) { for p in presses { if let k = p.key { SimKeys.send(true, k.charactersIgnoringModifiers, k.keyCode, k.modifierFlags) } } }
    override func pressesEnded(_ presses: Set<UIPress>, with e: UIPressesEvent?) { for p in presses { if let k = p.key { SimKeys.send(false, k.charactersIgnoringModifiers, k.keyCode, k.modifierFlags) } } }
}
#endif

/// 키보드 이벤트 변환 (KeyboardEvent.key / code)
enum SimKeys {
    #if os(macOS)
    static func send(_ down: Bool, _ chars: String, _ keyCode: Int, _ f: NSEvent.ModifierFlags, _ rep: Bool) {
        let (key, code) = KeyMap.fromMac(chars, keyCode, shift: f.contains(.shift))
        SimHost.shared.key(down, key: key, code: code, shift: f.contains(.shift), ctrl: f.contains(.control), alt: f.contains(.option), meta: f.contains(.command), repeat_: rep)
    }
    #else
    static func send(_ down: Bool, _ chars: String, _ usage: UIKeyboardHIDUsage, _ f: UIKeyModifierFlags) {
        let (key, code) = KeyMap.fromHID(chars, Int(usage.rawValue), shift: f.contains(.shift))
        SimHost.shared.key(down, key: key, code: code, shift: f.contains(.shift), ctrl: f.contains(.control), alt: f.contains(.alternate), meta: f.contains(.command))
    }
    #endif
}
#endif
