// 웹 브라우저 기능(confirm/alert/prompt, 공유, 카메라 QR 스캔, 음성 인식)을 Apple 프레임워크로 채우는 연결부.
// Apple 프레임워크가 없는 환경(리눅스 시험 실행)에서는 아무것도 하지 않는다.
import Foundation

enum NativeGlue {
    static var installed = false
    static func install() {
        if installed { return }; installed = true
        #if canImport(UIKit) && !os(macOS)
        NativeGlueUIKit.install()
        #elseif canImport(AppKit)
        NativeGlueAppKit.install()
        #endif
        #if canImport(Speech) && canImport(AVFoundation)
        SR = NativeSpeechRecognizer()
        #endif
    }
}
/// 비동기 UI 가 끝날 때까지 메인 런루프를 돌려 가며 기다린다 (confirm/prompt 처럼 값을 바로 돌려줘야 할 때)
func nativeWait(_ done: () -> Bool) { while !done() { RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.02)) } }

// MARK: 음성 인식 (webkitSpeechRecognition 대응)
#if canImport(Speech) && canImport(AVFoundation)
import Speech
import AVFoundation

final class NativeSpeechRecognizer: SpeechRecognizerProto {
    private var engine: AVAudioEngine? = nil
    private var request: SFSpeechAudioBufferRecognitionRequest? = nil
    private var task: SFSpeechRecognitionTask? = nil
    private var ended = false
    private var onEnd: (() -> Void)? = nil
    func start(lang: String, onResult: @escaping ([String]?, String) -> Void, onError: @escaping (String) -> Void, onEnd: @escaping () -> Void) throws {
        self.onEnd = onEnd; ended = false
        guard let rec = SFSpeechRecognizer(locale: Locale(identifier: lang)), rec.isAvailable else { throw NetErr("speech-unavailable") }
        SFSpeechRecognizer.requestAuthorization { st in
            DispatchQueue.main.async {
                if st != .authorized { onError("not-allowed"); self.finish(); return }
                self.begin(rec, onResult, onError)
            }
        }
    }
    private func begin(_ rec: SFSpeechRecognizer, _ onResult: @escaping ([String]?, String) -> Void, _ onError: @escaping (String) -> Void) {
        #if os(iOS)
        let s = AVAudioSession.sharedInstance()
        do { try s.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker]); try s.setActive(true, options: .notifyOthersOnDeactivation) } catch { onError("audio-capture"); finish(); return }
        #endif
        let e = AVAudioEngine(); let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        let input = e.inputNode; let fmt = input.outputFormat(forBus: 0)
        if fmt.sampleRate <= 0 { onError("audio-capture"); finish(); return }
        do {
            try input.installAudioTap(onBus: 0, bufferSize: 1024, format: fmt) { buf, _ in
                req.append(AVAudioPCMBuffer(copying: buf))
            }
        } catch { onError("audio-capture"); finish(); return }
        e.prepare()
        do { try e.start() } catch { onError("audio-capture"); finish(); return }
        engine = e; request = req
        task = rec.recognitionTask(with: req) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self = self, !self.ended else { return }
                if let r = result {
                    if r.isFinal {
                        let alts = r.transcriptions.prefix(3).map { $0.formattedString }
                        onResult(alts.isEmpty ? nil : alts, r.bestTranscription.formattedString); self.finish(); return
                    }
                    onResult(nil, r.bestTranscription.formattedString)
                }
                if let er = error as NSError? {
                    // 1110: 음성 없음
                    onError(er.code == 1110 ? "no-speech" : "network"); self.finish()
                }
            }
        }
    }
    func stop() { request?.endAudio(); finish() }
    private func finish() {
        if ended { return }; ended = true
        engine?.stop(); engine?.inputNode.removeTap(onBus: 0); engine = nil
        request?.endAudio(); request = nil; task?.cancel(); task = nil
        let cb = onEnd; onEnd = nil; cb?()
    }
}
#endif

// MARK: UIKit (iOS / iPadOS)
#if canImport(UIKit) && !os(macOS)
import UIKit
import AVFoundation

enum NativeGlueUIKit {
    static func top() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var vc = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })?.rootViewController ?? scenes.first?.windows.first?.rootViewController
        while let p = vc?.presentedViewController { vc = p }
        return vc
    }
    static func install() {
        confirmHook = { msg in
            var res: Bool? = nil
            let a = UIAlertController(title: nil, message: msg, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "취소", style: .cancel) { _ in res = false })
            a.addAction(UIAlertAction(title: "확인", style: .default) { _ in res = true })
            top()?.present(a, animated: true)
            nativeWait { res != nil }
            return res ?? false
        }
        alertHook = { msg in
            var done = false
            let a = UIAlertController(title: nil, message: msg, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "확인", style: .default) { _ in done = true })
            top()?.present(a, animated: true)
            nativeWait { done }
        }
        promptHook = { msg, def in
            var res: String?? = nil
            let a = UIAlertController(title: nil, message: msg, preferredStyle: .alert)
            a.addTextField { $0.text = def }
            a.addAction(UIAlertAction(title: "취소", style: .cancel) { _ in res = .some(nil) })
            a.addAction(UIAlertAction(title: "확인", style: .default) { _ in res = .some(a.textFields?.first?.text ?? "") })
            top()?.present(a, animated: true)
            nativeWait { res != nil }
            return res ?? nil
        }
        shareTextHook = { text in
            guard let t = top() else { return }
            let v = UIActivityViewController(activityItems: [text], applicationActivities: nil)
            v.popoverPresentationController?.sourceView = t.view
            v.popoverPresentationController?.sourceRect = CGRect(x: t.view.bounds.midX, y: t.view.bounds.midY, width: 1, height: 1)
            t.present(v, animated: true)
        }
        qrScanHook = { done in
            guard let t = top() else { done(nil, "카메라를 열 수 없어요"); return }
            let vc = QRScanVC(done: done)
            vc.modalPresentationStyle = .fullScreen
            t.present(vc, animated: true)
        }
    }
}

final class QRScanVC: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    let session = AVCaptureSession(); var preview: AVCaptureVideoPreviewLayer? = nil
    var done: ((String?, String?) -> Void)?
    init(done: @escaping (String?, String?) -> Void) { self.done = done; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { fatalError() }
    override func viewDidLoad() {
        super.viewDidLoad(); view.backgroundColor = .black
        let btn = UIButton(type: .system); btn.setTitle("닫기", for: .normal); btn.setTitleColor(.white, for: .normal)
        btn.frame = CGRect(x: 16, y: 48, width: 80, height: 40); btn.addTarget(self, action: #selector(cancel), for: .touchUpInside)
        AVCaptureDevice.requestAccess(for: .video) { ok in
            DispatchQueue.main.async {
                guard ok, let dev = AVCaptureDevice.default(for: .video), let inp = try? AVCaptureDeviceInput(device: dev) else { self.finish(nil, "카메라 사용이 허용되지 않았어요"); return }
                if self.session.canAddInput(inp) { self.session.addInput(inp) }
                let out = AVCaptureMetadataOutput()
                if self.session.canAddOutput(out) { self.session.addOutput(out); out.setMetadataObjectsDelegate(self, queue: .main); out.metadataObjectTypes = [.qr] }
                let p = AVCaptureVideoPreviewLayer(session: self.session); p.videoGravity = .resizeAspectFill; p.frame = self.view.bounds
                self.view.layer.insertSublayer(p, at: 0); self.preview = p; self.view.addSubview(btn)
                DispatchQueue.global().async { self.session.startRunning() }
            }
        }
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); preview?.frame = view.bounds }
    @objc func cancel() { finish(nil, "스캔을 취소했어요") }
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objs: [AVMetadataObject], from: AVCaptureConnection) {
        if let o = objs.first as? AVMetadataMachineReadableCodeObject, let s = o.stringValue { finish(s, nil) }
    }
    func finish(_ s: String?, _ e: String?) {
        guard let d = done else { return }; done = nil
        session.stopRunning(); dismiss(animated: true) { d(s, e) }
    }
}
#endif

// MARK: AppKit (macOS)
#if canImport(AppKit) && !canImport(UIKit)
import AppKit
import AVFoundation

enum NativeGlueAppKit {
    static func install() {
        confirmHook = { msg in
            let a = NSAlert(); a.messageText = msg; a.addButton(withTitle: "확인"); a.addButton(withTitle: "취소")
            return a.runModal() == .alertFirstButtonReturn
        }
        alertHook = { msg in let a = NSAlert(); a.messageText = msg; a.addButton(withTitle: "확인"); _ = a.runModal() }
        promptHook = { msg, def in
            let a = NSAlert(); a.messageText = msg; a.addButton(withTitle: "확인"); a.addButton(withTitle: "취소")
            let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24)); f.stringValue = def; a.accessoryView = f
            return a.runModal() == .alertFirstButtonReturn ? f.stringValue : nil
        }
        shareTextHook = { text in
            guard let v = NSApp.keyWindow?.contentView else { return }
            NSSharingServicePicker(items: [text]).show(relativeTo: NSRect(x: v.bounds.midX, y: v.bounds.midY, width: 1, height: 1), of: v, preferredEdge: .minY)
        }
        qrScanHook = { done in
            let w = QRScanWindow(done: done); w.show()
        }
    }
}

final class QRScanWindow: NSObject, AVCaptureMetadataOutputObjectsDelegate, NSWindowDelegate {
    let session = AVCaptureSession(); var win: NSWindow? = nil; var done: ((String?, String?) -> Void)?
    static var live: QRScanWindow? = nil
    init(done: @escaping (String?, String?) -> Void) { self.done = done; super.init() }
    func show() {
        QRScanWindow.live = self
        AVCaptureDevice.requestAccess(for: .video) { ok in
            DispatchQueue.main.async {
                guard ok, let dev = AVCaptureDevice.default(for: .video), let inp = try? AVCaptureDeviceInput(device: dev) else { self.finish(nil, "카메라 사용이 허용되지 않았어요"); return }
                if self.session.canAddInput(inp) { self.session.addInput(inp) }
                let out = AVCaptureMetadataOutput()
                if self.session.canAddOutput(out) { self.session.addOutput(out); out.setMetadataObjectsDelegate(self, queue: .main); out.metadataObjectTypes = [.qr] }
                let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 360), styleMask: [.titled, .closable], backing: .buffered, defer: false)
                w.title = "QR 스캔"; w.delegate = self
                let v = NSView(frame: w.contentView!.bounds); v.wantsLayer = true
                let p = AVCaptureVideoPreviewLayer(session: self.session); p.videoGravity = .resizeAspectFill; p.frame = v.bounds; v.layer?.addSublayer(p)
                w.contentView = v; w.center(); w.makeKeyAndOrderFront(nil); self.win = w
                DispatchQueue.global().async { self.session.startRunning() }
            }
        }
    }
    func windowWillClose(_ notification: Notification) { finish(nil, "스캔을 취소했어요") }
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objs: [AVMetadataObject], from: AVCaptureConnection) {
        if let o = objs.first as? AVMetadataMachineReadableCodeObject, let s = o.stringValue { finish(s, nil) }
    }
    func finish(_ s: String?, _ e: String?) {
        guard let d = done else { return }; done = nil
        session.stopRunning(); win?.delegate = nil; win?.close(); win = nil; QRScanWindow.live = nil; d(s, e)
    }
}
#endif
