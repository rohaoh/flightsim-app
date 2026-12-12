// DOM UI 를 그려서 3D 화면 위에 얹는 뷰 (입력은 아래의 SimMTKView 가 받아 UIRoot 로 히트 테스트한다).
#if canImport(SwiftUI) && canImport(CoreGraphics) && canImport(CoreText)
import SwiftUI
import CoreGraphics

#if os(macOS)
import AppKit
typealias PlatformView = NSView
#else
import UIKit
typealias PlatformView = UIView
#endif

final class UIDrawView: PlatformView {
    private var bctx: CGContext?
    private var bw = 0, bh = 0
    private var scale = 2.0
    #if os(macOS)
    override var isFlipped: Bool { return true }
    override var wantsUpdateLayer: Bool { return true }
    override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true; layer?.contentsGravity = .topLeft; layer?.isOpaque = false }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { return nil }
    #else
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; isUserInteractionEnabled = false; layer.contentsGravity = .topLeft }
    required init?(coder: NSCoder) { fatalError() }
    #endif
    private var hostLayer: CALayer? {
        #if os(macOS)
        return layer
        #else
        return layer
        #endif
    }

    func refresh() {
        let sc = Display.devicePixelRatio
        let w = Int((bounds.width * CGFloat(sc)).rounded()), h = Int((bounds.height * CGFloat(sc)).rounded())
        if w <= 0 || h <= 0 { return }
        if bctx == nil || w != bw || h != bh {
            bw = w; bh = h
            bctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        }
        guard let c = bctx else { return }
        c.saveGState()
        c.clear(CGRect(x: 0, y: 0, width: w, height: h))
        c.scaleBy(x: CGFloat(sc), y: CGFloat(sc))
        c.translateBy(x: 0, y: bounds.height); c.scaleBy(x: 1, y: -1)
        UIPainter(ctx: c, scale: sc).paint(UIRoot.shared.ops)
        c.restoreGState()
        let img = c.makeImage()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        hostLayer?.contents = img
        hostLayer?.contentsScale = CGFloat(sc)
        CATransaction.commit()
    }
}

#if os(macOS)
struct UIOverlayView: NSViewRepresentable {
    func makeNSView(context: Context) -> UIDrawView {
        let v = UIDrawView(frame: .zero)
        SimHost.shared.onUIChanged = { [weak v] in v?.refresh() }
        UIInteract.shared.presentSelect = { sel, opts, done in
            let m = NSMenu()
            let t = SelectMenuTarget(done)
            for (i, o) in opts.enumerated() { let it = NSMenuItem(title: o.textContent, action: #selector(SelectMenuTarget.pick(_:)), keyEquivalent: ""); it.tag = i; it.target = t; it.state = o.selected ? .on : .off; m.addItem(it) }
            objc_setAssociatedObject(m, "t", t, .OBJC_ASSOCIATION_RETAIN)
            let r = sel.rect
            let loc = NSPoint(x: r.left, y: r.bottom)
            m.popUp(positioning: opts.first(where: { $0.selected }).flatMap { o in m.items.first { $0.title == o.textContent } }, at: loc, in: v)
            t.finish()
        }
        ClipboardBridge.read = { NSPasteboard.general.string(forType: .string) ?? "" }
        return v
    }
    func updateNSView(_ v: UIDrawView, context: Context) {}
}
final class SelectMenuTarget: NSObject {
    var done: (Int?) -> Void; var picked: Int? = nil
    init(_ d: @escaping (Int?) -> Void) { done = d }
    @objc func pick(_ s: NSMenuItem) { picked = s.tag }
    func finish() { done(picked) }
}
#else
struct UIOverlayView: UIViewRepresentable {
    func makeUIView(context: Context) -> UIDrawView {
        let v = UIDrawView(frame: .zero)
        SimHost.shared.onUIChanged = { [weak v] in v?.refresh() }
        UIInteract.shared.presentSelect = { [weak v] sel, opts, done in
            guard let host = v, let vc = host.window?.rootViewController else { done(nil); return }
            let a = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
            for (i, o) in opts.enumerated() { a.addAction(UIAlertAction(title: (o.selected ? "✓ " : "") + o.textContent, style: .default) { _ in done(i) }) }
            a.addAction(UIAlertAction(title: "취소", style: .cancel) { _ in done(nil) })
            if let p = a.popoverPresentationController { p.sourceView = host; let r = sel.rect; p.sourceRect = CGRect(x: r.left, y: r.top, width: r.width, height: r.height) }
            var top = vc; while let n = top.presentedViewController { top = n }
            top.present(a, animated: true)
        }
        ClipboardBridge.read = { UIPasteboard.general.string ?? "" }
        return v
    }
    func updateUIView(_ v: UIDrawView, context: Context) {}
}
#endif
#endif
