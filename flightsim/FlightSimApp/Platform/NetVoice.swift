// 음성 대화(원본: WebRTC 오디오 트랙 + AudioContext 믹서) 네이티브 대체
// 마이크 -> 16kHz 모노 Int16 PCM, 20ms(320샘플) 조각 -> 연결의 'a' 채널.
// 방장이 믹서: 참가자 목소리와 방장 마이크를 섞어 각 참가자에게 (그 사람 목소리는 빼고) 보낸다 (VoiceMixer).
import Foundation

let VOICE_RATE = 16000.0
let VOICE_FRAME = 320   // 20ms

/// Int16 LE 조각 <-> [Int16]
func pcmToSamples(_ d: Data) -> [Int16] {
    let n = d.count / 2
    var out = [Int16](repeating: 0, count: n)
    d.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
        for i in 0..<n { out[i] = Int16(bitPattern: UInt16(raw[2 * i]) | (UInt16(raw[2 * i + 1]) << 8)) }
    }
    return out
}
func samplesToPcm(_ s: [Int16]) -> Data {
    var d = Data(capacity: s.count * 2)
    for v in s { let u = UInt16(bitPattern: v); d.append(UInt8(u & 255)); d.append(UInt8(u >> 8)) }
    return d
}
/// 소리 크기(0~1): 원본 lvl() 의 최대 진폭과 같은 척도
func pcmLevel(_ s: [Int16]) -> Double {
    var m = 0.0
    for v in s { let a = abs(Double(v)) / 32768.0; if a > m { m = a } }
    return m
}

/// 방장 믹서: 원본의 hubMix() (참가자별 목적지에 '자기 목소리 제외' 합성) 대응
final class VoiceMixer {
    private var q: [Int: [[Int16]]] = [:]
    private let maxQ = 8
    func ingest(_ id: Int, _ pcm: Data) {
        var a = q[id] ?? []
        a.append(pcmToSamples(pcm)); if a.count > maxQ { a.removeFirst(a.count - maxQ) }
        q[id] = a
    }
    func drop(_ id: Int) { q[id] = nil }
    func clear() { q = [:] }
    struct Out { var perDest: [Int: Data]; var hostOut: Data; var level: [Int: Double] }
    /// ids: 열려 있는 참가자 id 들. 방장 마이크(id 0)는 hostMic 으로 따로 받는다(없으면 무음).
    func tick(ids: [Int], hostMic: [Int16]?) -> Out {
        var frames: [Int: [Int16]] = [:], level: [Int: Double] = [:]
        for id in ids {
            if var a = q[id], !a.isEmpty { let f = a.removeFirst(); q[id] = a; frames[id] = f; level[id] = pcmLevel(f) }
        }
        if let m = hostMic { frames[0] = m; level[0] = pcmLevel(m) }
        func mix(_ skip: Int) -> [Int16] {
            var acc = [Int32](repeating: 0, count: VOICE_FRAME)
            for (id, f) in frames where id != skip {
                for i in 0..<Swift.min(f.count, VOICE_FRAME) { acc[i] += Int32(f[i]) }
            }
            return acc.map { Int16(Swift.max(-32768, Swift.min(32767, $0))) }
        }
        var per: [Int: Data] = [:]
        for d in ids { per[d] = samplesToPcm(mix(d)) }
        // 방장이 듣는 소리: 참가자 목소리만 (자기 마이크는 제외)
        return Out(perDest: per, hostOut: samplesToPcm(mix(0)), level: level)
    }
}

#if canImport(AVFoundation)
import AVFoundation

/// 마이크 입력 + 스피커 출력
final class VoiceEngine {
    static let shared = VoiceEngine()
    var volume = 1.0
    /// 마이크에서 20ms 조각이 나올 때마다 (메인 스레드)
    var onMicFrame: ((Data) -> Void)? = nil
    private(set) var micRunning = false
    private var engine: AVAudioEngine? = nil
    private var src: AVAudioSourceNode? = nil
    private let lock = NSLock()
    private var ring: [Float] = []
    private var acc: [Int16] = []
    private var conv: AVAudioConverter? = nil

    /// 재생 시작(없으면 만든다)
    @discardableResult func startPlayback() -> Bool {
        if engine != nil { return true }
        #if os(iOS)
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try s.setActive(true)
        } catch { return false }
        #endif
        let e = AVAudioEngine()
        guard let fmt = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: VOICE_RATE, channels: 1, interleaved: false) else { return false }
        let node = AVAudioSourceNode(format: fmt) { [weak self] _, _, frames, abl in
            guard let self = self else { return noErr }
            let list = UnsafeMutableAudioBufferListPointer(abl)
            self.lock.lock()
            let n = Int(frames)
            for b in list {
                guard let p = b.mData?.assumingMemoryBound(to: Float.self) else { continue }
                for i in 0..<n { p[i] = i < self.ring.count ? self.ring[i] * Float(self.volume) : 0 }
            }
            self.ring.removeFirst(Swift.min(n, self.ring.count))
            self.lock.unlock()
            return noErr
        }
        e.attach(node)
        do { try e.connectNode(node, to: e.mainMixerNode, format: fmt); try e.start() } catch { return false }
        engine = e; src = node
        return true
    }
    /// 받은 PCM 을 재생 대기열에 쌓는다 (너무 밀리면 오래된 것을 버린다)
    func play(_ pcm: Data) {
        if engine == nil && !startPlayback() { return }
        let s = pcmToSamples(pcm)
        lock.lock()
        for v in s { ring.append(Float(v) / 32768.0) }
        let cap = Int(VOICE_RATE * 0.4)
        if ring.count > cap { ring.removeFirst(ring.count - cap) }
        lock.unlock()
    }
    func clearPlayback() { lock.lock(); ring = []; lock.unlock() }

    /// 마이크 권한을 받고 캡처를 시작한다. 허용되지 않으면 false.
    func startMic(_ done: @escaping (Bool) -> Void) {
        if micRunning { done(true); return }
        AVCaptureDevice.requestAccess(for: .audio) { ok in
            DispatchQueue.main.async {
                if !ok { done(false); return }
                done(self.beginCapture())
            }
        }
    }
    private func beginCapture() -> Bool {
        _ = startPlayback()
        guard let e = engine else { return false }
        let input = e.inputNode
        let inFmt = input.outputFormat(forBus: 0)
        guard let outFmt = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: VOICE_RATE, channels: 1, interleaved: false),
              let cv = AVAudioConverter(from: inFmt, to: outFmt) else { return false }
        conv = cv
        let ratio = VOICE_RATE / inFmt.sampleRate
        do {
            try input.installAudioTap(onBus: 0, bufferSize: 1024, format: inFmt) { [weak self] readOnlyBuffer, _ in
                let buf = AVAudioPCMBuffer(copying: readOnlyBuffer)
                let cap = AVAudioFrameCount(Double(buf.frameLength) * ratio + 16)
                guard let ob = AVAudioPCMBuffer(pcmFormat: outFmt, frameCapacity: cap) else { return }
                var fed = false
                var err: NSError? = nil
                cv.convert(to: ob, error: &err) { _, st in
                    if fed { st.pointee = .noDataNow; return nil }
                    fed = true; st.pointee = .haveData; return buf
                }
                guard err == nil, let ch = ob.floatChannelData?[0] else { return }
                let n = Int(ob.frameLength)
                var chunk: [Int16] = []
                chunk.reserveCapacity(n)
                for i in 0..<n { chunk.append(Int16(Swift.max(-1, Swift.min(1, ch[i])) * 32767)) }
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.acc.append(contentsOf: chunk)
                    while self.acc.count >= VOICE_FRAME {
                        let f = Array(self.acc[0..<VOICE_FRAME]); self.acc.removeFirst(VOICE_FRAME)
                        self.onMicFrame?(samplesToPcm(f))
                    }
                }
            }
        } catch { conv = nil; return false }
        micRunning = true
        return true
    }
    func stopMic() {
        if !micRunning { return }
        engine?.inputNode.removeTap(onBus: 0)
        micRunning = false; acc = []
    }
    func stopAll() {
        stopMic(); engine?.stop(); engine = nil; src = nil; clearPlayback()
    }
}

#else

final class VoiceEngine {
    static let shared = VoiceEngine()
    var volume = 1.0
    var onMicFrame: ((Data) -> Void)? = nil
    private(set) var micRunning = false
    @discardableResult func startPlayback() -> Bool { return false }
    func play(_ pcm: Data) {}
    func clearPlayback() {}
    func startMic(_ done: @escaping (Bool) -> Void) { done(false) }
    func stopMic() {}
    func stopAll() {}
}

#endif
