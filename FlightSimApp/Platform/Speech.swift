// window.speechSynthesis / SpeechSynthesisUtterance 대응 (TTS = AVSpeechSynthesizer)
import Foundation
#if canImport(AVFoundation)
import AVFoundation
#endif

struct SpeechVoice { var name: String; var voiceURI: String; var lang: String; var localService: Bool }
final class SpeechUtterance {
    var text: String
    var voice: SpeechVoice? = nil
    var lang = ""
    var rate = 1.0, pitch = 1.0, volume = 1.0
    var onend: (() -> Void)? = nil
    var onerror: (() -> Void)? = nil
    init(_ t: String) { text = t }
}
protocol SpeechBackend: AnyObject {
    func getVoices() -> [SpeechVoice]
    func speak(_ u: SpeechUtterance)
    func cancel()
    func pause()
    func resume()
    var speaking: Bool { get }
    var pending: Bool { get }
}
final class NullSpeech: SpeechBackend {
    func getVoices() -> [SpeechVoice] { return [] }
    func speak(_ u: SpeechUtterance) { u.onend?() }
    func cancel() {}
    func pause() {}
    func resume() {}
    var speaking: Bool { return false }
    var pending: Bool { return false }
}
#if canImport(AVFoundation)
final class AVSpeech: NSObject, SpeechBackend, AVSpeechSynthesizerDelegate {
    let syn = AVSpeechSynthesizer()
    var done: [ObjectIdentifier: SpeechUtterance] = [:]
    var queued = 0
    override init() { super.init(); syn.delegate = self }
    func getVoices() -> [SpeechVoice] {
        return AVSpeechSynthesisVoice.speechVoices().map { SpeechVoice(name: $0.name, voiceURI: $0.identifier, lang: $0.language, localService: true) }
    }
    func speak(_ u: SpeechUtterance) {
        let x = AVSpeechUtterance(string: u.text)
        if let v = u.voice { x.voice = AVSpeechSynthesisVoice(identifier: v.voiceURI) } else { x.voice = AVSpeechSynthesisVoice(language: u.lang.isEmpty ? "en-US" : u.lang) }
        // 웹 rate 1.0 = 기본 속도 → AVSpeech 기본(0.5)에 대응
        x.rate = Float(Swift.max(Double(AVSpeechUtteranceMinimumSpeechRate), Swift.min(Double(AVSpeechUtteranceMaximumSpeechRate), u.rate * Double(AVSpeechUtteranceDefaultSpeechRate))))
        x.pitchMultiplier = Float(Swift.max(0.5, Swift.min(2, u.pitch))); x.volume = Float(Swift.max(0, Swift.min(1, u.volume)))
        done[ObjectIdentifier(x)] = u; queued += 1; syn.speak(x)
    }
    func cancel() { syn.stopSpeaking(at: .immediate) }
    func pause() { _ = syn.pauseSpeaking(at: .immediate) }
    func resume() { _ = syn.continueSpeaking() }
    var speaking: Bool { return syn.isSpeaking }
    var pending: Bool { return queued > 0 && !syn.isSpeaking }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish x: AVSpeechUtterance) { if let u = done.removeValue(forKey: ObjectIdentifier(x)) { queued -= 1; u.onend?() } }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel x: AVSpeechUtterance) { if let u = done.removeValue(forKey: ObjectIdentifier(x)) { queued -= 1; u.onerror?() } }
}
#endif
final class SpeechSynth {
    var backend: SpeechBackend
    var onvoiceschanged: (() -> Void)? = nil
    /// 감싸기용 훅 (원본의 speechSynthesis.speak / cancel 덮어쓰기 대응, ext/65-ttsdebug)
    var speakHook: ((SpeechUtterance, (SpeechUtterance) -> Void) -> Void)? = nil
    var cancelHook: ((() -> Void) -> Void)? = nil
    init() {
        #if canImport(AVFoundation)
        backend = AVSpeech()
        #else
        backend = NullSpeech()
        #endif
    }
    func getVoices() -> [SpeechVoice] { return backend.getVoices() }
    func speak(_ u: SpeechUtterance) { if let h = speakHook { h(u) { [unowned self] x in self.backend.speak(x) } } else { backend.speak(u) } }
    func cancel() { if let h = cancelHook { h { [unowned self] in self.backend.cancel() } } else { backend.cancel() } }
    func pause() { backend.pause() }
    func resume() { backend.resume() }
    var speaking: Bool { return backend.speaking }
    var pending: Bool { return backend.pending }
}
let speechSynthesis = SpeechSynth()
/// 정규식 검사 (JS RegExp.test 대응)
func rxTest(_ pattern: String, _ s: String, ci: Bool = false) -> Bool {
    guard let r = try? NSRegularExpression(pattern: pattern, options: ci ? [.caseInsensitive] : []) else { return false }
    return r.firstMatch(in: s, options: [], range: NSRange(s.startIndex..., in: s)) != nil
}
