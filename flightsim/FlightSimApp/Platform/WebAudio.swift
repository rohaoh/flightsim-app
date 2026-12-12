import Foundation
#if canImport(AVFoundation)
import AVFoundation
#endif

/* ===== WebAudio 호환 소프트웨어 오디오 그래프 =====
 원본은 AudioContext(GainNode/BiquadFilterNode/OscillatorNode/AudioBufferSourceNode/AnalyserNode)를 직접 쓴다.
 같은 API 로 노드 그래프를 Swift 로 구현하고(128 프레임 블록, 스테레오), AVAudioEngine 의 AVAudioSourceNode 가 이 그래프를 끌어가서 소리를 낸다.
 AudioParam 자동화(setValueAtTime / linear / exponential / setTargetAtTime)는 WebAudio 사양대로 계산한다. */

private let audioLock = NSLock()
let AUDIO_BLOCK = 128

final class AudioBufferW {
    var channels: [[Float]]; let sampleRate: Double
    init(_ nch: Int, _ length: Int, _ sr: Double) { channels = [[Float]](repeating: [Float](repeating: 0, count: length), count: nch); sampleRate = sr }
    var length: Int { return channels.first?.count ?? 0 }
    var duration: Double { return Double(length) / sampleRate }
    var numberOfChannels: Int { return channels.count }
    func getChannelData(_ c: Int) -> [Float] { return channels[c] }
    func setChannelData(_ c: Int, _ d: [Float]) { audioLock.lock(); channels[c] = d; audioLock.unlock() }
}

final class AudioParamW {
    enum Kind { case setValue, linear, exp, target }
    struct Ev { var kind: Kind; var v: Double; var t: Double; var tc: Double }
    private var base: Double
    private var baseTgt: (tg: Double, t0: Double, tc: Double, start: Double)? = nil
    private var baseT = -Double.infinity
    private var events: [Ev] = []
    weak var ctx: AudioContextW?
    var inputs: [AudioNodeW] = []
    init(_ v: Double, _ ctx: AudioContextW?) { base = v; self.ctx = ctx }
    var value: Double {
        get { audioLock.lock(); defer { audioLock.unlock() }; return evalNow() }
        set { audioLock.lock(); base = newValue; baseTgt = nil; audioLock.unlock() }
    }
    private func evalNow() -> Double { return valueAt(ctx?.currentTime ?? 0).0 }
    private func insert(_ e: Ev) {
        let now = ctx?.currentTime ?? 0
        prune(now)
        var i = events.count
        while i > 0 && events[i - 1].t > e.t { i -= 1 }
        events.insert(e, at: i)
    }
    @discardableResult func setValueAtTime(_ v: Double, _ t: Double) -> AudioParamW { audioLock.lock(); insert(Ev(kind: .setValue, v: v, t: t, tc: 0)); audioLock.unlock(); return self }
    @discardableResult func linearRampToValueAtTime(_ v: Double, _ t: Double) -> AudioParamW { audioLock.lock(); insert(Ev(kind: .linear, v: v, t: t, tc: 0)); audioLock.unlock(); return self }
    @discardableResult func exponentialRampToValueAtTime(_ v: Double, _ t: Double) -> AudioParamW { audioLock.lock(); insert(Ev(kind: .exp, v: v, t: t, tc: 0)); audioLock.unlock(); return self }
    @discardableResult func setTargetAtTime(_ v: Double, _ t: Double, _ tc: Double) -> AudioParamW { audioLock.lock(); insert(Ev(kind: .target, v: v, t: t, tc: tc)); audioLock.unlock(); return self }
    @discardableResult func cancelScheduledValues(_ t: Double) -> AudioParamW { audioLock.lock(); events.removeAll { $0.t >= t }; audioLock.unlock(); return self }
    private func tgtVal(_ g: (tg: Double, t0: Double, tc: Double, start: Double), _ t: Double) -> Double {
        if g.tc <= 0 { return g.tg }
        return g.tg + (g.start - g.tg) * exp(-(t - g.t0) / g.tc)
    }
    /// 시각 t 에서의 값 (자동화 이벤트만). 두 번째 반환값은 처리(적용)한 이벤트 개수.
    private func valueAt(_ t: Double) -> (Double, Int) {
        var cur = base, curT = baseT, tgt = baseTgt; var used = 0
        func curVal() -> Double { return tgt != nil ? tgtVal(tgt!, curT) : cur }
        for e in events {
            switch e.kind {
            case .setValue:
                if e.t <= t { cur = e.v; curT = e.t; tgt = nil; used += 1 } else { return (tgt != nil ? tgtVal(tgt!, t) : cur, used) }
            case .target:
                if e.t <= t { let s = tgt != nil ? tgtVal(tgt!, e.t) : cur; cur = s; curT = e.t; tgt = (tg: e.v, t0: e.t, tc: e.tc, start: s); used += 1 } else { return (tgt != nil ? tgtVal(tgt!, t) : cur, used) }
            case .linear, .exp:
                if e.t <= t { cur = e.v; curT = e.t; tgt = nil; used += 1 }
                else {
                    let v0 = tgt != nil ? tgtVal(tgt!, max(curT, e.t - 0)) : cur
                    let t0 = curT.isFinite ? curT : t
                    if e.t <= t0 { return (e.v, used) }
                    let k = min(1, max(0, (t - t0) / (e.t - t0)))
                    if e.kind == .linear { return (v0 + (e.v - v0) * k, used) }
                    if v0 <= 0 || e.v <= 0 { return (k >= 1 ? e.v : v0, used) }
                    return (v0 * pow(e.v / v0, k), used)
                }
            }
        }
        return (tgt != nil ? tgtVal(tgt!, t) : cur, used)
    }
    private func prune(_ now: Double) {
        if events.isEmpty { return }
        var cur = base, curT = baseT, tgt = baseTgt; var n = 0
        for e in events {
            if e.t > now { break }
            switch e.kind {
            case .setValue: cur = e.v; curT = e.t; tgt = nil
            case .target: let s = tgt != nil ? tgtVal(tgt!, e.t) : cur; cur = s; curT = e.t; tgt = (tg: e.v, t0: e.t, tc: e.tc, start: s)
            case .linear, .exp: cur = e.v; curT = e.t; tgt = nil
            }
            n += 1
        }
        if n > 0 { base = cur; baseT = curT; baseTgt = tgt; events.removeFirst(n) }
    }
    /// 렌더 스레드에서 블록 시작 시각의 값(연결된 입력 합산 포함)
    func blockValue(_ t: Double, _ blockId: Int, _ frames: Int) -> Double {
        var v = valueAt(t).0
        for n in inputs { let b = n.pull(blockId, frames); var s = 0.0; for i in 0..<frames { s += Double(b.l[i]) }; v += s / Double(max(1, frames)) }
        return v
    }
}

typealias AudioBlock = (l: [Float], r: [Float])

class AudioNodeW {
    weak var ctx: AudioContextW?
    var inputs: [AudioNodeW] = []
    private var cacheId = -1
    private var cache: AudioBlock = (l: [], r: [])
    init(_ ctx: AudioContextW?) { self.ctx = ctx }
    @discardableResult func connect(_ n: AudioNodeW) -> AudioNodeW { audioLock.lock(); if !n.inputs.contains(where: { $0 === self }) { n.inputs.append(self) }; audioLock.unlock(); return n }
    func connect(_ p: AudioParamW) { audioLock.lock(); if !p.inputs.contains(where: { $0 === self }) { p.inputs.append(self) }; audioLock.unlock() }
    func disconnect() {
        audioLock.lock()
        if let c = ctx { c.allNodes.forEach { n in n.inputs.removeAll { $0 === self } }; c.destination.inputs.removeAll { $0 === self } }
        audioLock.unlock()
    }
    func mixInputs(_ id: Int, _ frames: Int) -> AudioBlock {
        var l = [Float](repeating: 0, count: frames), r = l
        for n in inputs { let b = n.pull(id, frames); for i in 0..<frames { l[i] += b.l[i]; r[i] += b.r[i] } }
        return (l: l, r: r)
    }
    func pull(_ id: Int, _ frames: Int) -> AudioBlock {
        if cacheId == id { return cache }
        cacheId = id; cache = (l: [Float](repeating: 0, count: frames), r: [Float](repeating: 0, count: frames))   // 순환 보호
        cache = process(id, frames); return cache
    }
    func process(_ id: Int, _ frames: Int) -> AudioBlock { return mixInputs(id, frames) }
}

final class GainNodeW: AudioNodeW {
    let gain: AudioParamW
    override init(_ ctx: AudioContextW?) { gain = AudioParamW(1, ctx); super.init(ctx) }
    override func process(_ id: Int, _ frames: Int) -> AudioBlock {
        var b = mixInputs(id, frames); let g = Float(gain.blockValue(ctx?.blockTime ?? 0, id, frames))
        for i in 0..<frames { b.l[i] *= g; b.r[i] *= g }
        return b
    }
}

final class BiquadFilterNodeW: AudioNodeW {
    var type = "lowpass"
    let frequency: AudioParamW, Q: AudioParamW, gain: AudioParamW, detune: AudioParamW
    private var z1 = [0.0, 0.0], z2 = [0.0, 0.0]
    override init(_ ctx: AudioContextW?) { frequency = AudioParamW(350, ctx); Q = AudioParamW(1, ctx); gain = AudioParamW(0, ctx); detune = AudioParamW(0, ctx); super.init(ctx) }
    override func process(_ id: Int, _ frames: Int) -> AudioBlock {
        var b = mixInputs(id, frames); let t = ctx?.blockTime ?? 0, sr = ctx?.sampleRate ?? 48000
        let f0 = frequency.blockValue(t, id, frames) * pow(2, detune.blockValue(t, id, frames) / 1200), q = Q.blockValue(t, id, frames), gdb = gain.blockValue(t, id, frames)
        let fc = min(max(f0, 1), sr / 2 - 1), w0 = 2 * Double.pi * fc / sr, cw = cos(w0), sw = sin(w0)
        let A = pow(10, gdb / 40), alpha = sw / (2 * (q > 0 ? (type == "lowpass" || type == "highpass" ? pow(10, q / 20) : q) : 1e-6))
        var b0 = 1.0, b1 = 0.0, b2 = 0.0, a0 = 1.0, a1 = 0.0, a2 = 0.0
        switch type {
        case "lowpass": b0 = (1 - cw) / 2; b1 = 1 - cw; b2 = (1 - cw) / 2; a0 = 1 + alpha; a1 = -2 * cw; a2 = 1 - alpha
        case "highpass": b0 = (1 + cw) / 2; b1 = -(1 + cw); b2 = (1 + cw) / 2; a0 = 1 + alpha; a1 = -2 * cw; a2 = 1 - alpha
        case "bandpass": b0 = alpha; b1 = 0; b2 = -alpha; a0 = 1 + alpha; a1 = -2 * cw; a2 = 1 - alpha
        case "notch": b0 = 1; b1 = -2 * cw; b2 = 1; a0 = 1 + alpha; a1 = -2 * cw; a2 = 1 - alpha
        case "peaking": b0 = 1 + alpha * A; b1 = -2 * cw; b2 = 1 - alpha * A; a0 = 1 + alpha / A; a1 = -2 * cw; a2 = 1 - alpha / A
        case "lowshelf":
            let s2 = 2 * sqrt(A) * (sw / 2 * sqrt((A + 1 / A) * (1 / 1 - 1) + 2))
            b0 = A * ((A + 1) - (A - 1) * cw + s2); b1 = 2 * A * ((A - 1) - (A + 1) * cw); b2 = A * ((A + 1) - (A - 1) * cw - s2)
            a0 = (A + 1) + (A - 1) * cw + s2; a1 = -2 * ((A - 1) + (A + 1) * cw); a2 = (A + 1) + (A - 1) * cw - s2
        case "highshelf":
            let s2 = 2 * sqrt(A) * (sw / 2 * sqrt((A + 1 / A) * (1 / 1 - 1) + 2))
            b0 = A * ((A + 1) + (A - 1) * cw + s2); b1 = -2 * A * ((A - 1) + (A + 1) * cw); b2 = A * ((A + 1) + (A - 1) * cw - s2)
            a0 = (A + 1) - (A - 1) * cw + s2; a1 = 2 * ((A - 1) - (A + 1) * cw); a2 = (A + 1) - (A - 1) * cw - s2
        default: break
        }
        let nb0 = b0 / a0, nb1 = b1 / a0, nb2 = b2 / a0, na1 = a1 / a0, na2 = a2 / a0
        for ch in 0..<2 {
            for i in 0..<frames {
                let x = Double(ch == 0 ? b.l[i] : b.r[i]), y = nb0 * x + z1[ch]
                z1[ch] = nb1 * x - na1 * y + z2[ch]; z2[ch] = nb2 * x - na2 * y
                if ch == 0 { b.l[i] = Float(y) } else { b.r[i] = Float(y) }
            }
        }
        return b
    }
}

final class OscillatorNodeW: AudioNodeW {
    var type = "sine"
    let frequency: AudioParamW, detune: AudioParamW
    private var phase = 0.0, startT = Double.infinity, stopT = Double.infinity
    override init(_ ctx: AudioContextW?) { frequency = AudioParamW(440, ctx); detune = AudioParamW(0, ctx); super.init(ctx) }
    func start(_ t: Double = 0) { audioLock.lock(); startT = t; audioLock.unlock() }
    func stop(_ t: Double = 0) { audioLock.lock(); stopT = t; audioLock.unlock() }
    override func process(_ id: Int, _ frames: Int) -> AudioBlock {
        var l = [Float](repeating: 0, count: frames); let t0 = ctx?.blockTime ?? 0, sr = ctx?.sampleRate ?? 48000
        let f = frequency.blockValue(t0, id, frames) * pow(2, detune.blockValue(t0, id, frames) / 1200), dp = f / sr
        for i in 0..<frames {
            let t = t0 + Double(i) / sr
            if t < startT || t >= stopT { continue }
            let p = phase - phase.rounded(.down); var s = 0.0
            switch type {
            case "square": s = p < 0.5 ? 1 : -1
            case "sawtooth": s = 2 * p - 1
            case "triangle": s = 1 - 4 * abs(p - 0.5)
            default: s = sin(2 * Double.pi * p)
            }
            l[i] = Float(s); phase += dp
        }
        return (l: l, r: l)
    }
}

final class AudioBufferSourceNodeW: AudioNodeW {
    var buffer: AudioBufferW? = nil
    var loop = false
    let playbackRate: AudioParamW
    private var startT = Double.infinity, stopT = Double.infinity, offset = 0.0, pos = 0.0, started = false
    var onended: (() -> Void)? = nil
    override init(_ ctx: AudioContextW?) { playbackRate = AudioParamW(1, ctx); super.init(ctx) }
    func start(_ t: Double = 0, _ off: Double = 0) { audioLock.lock(); startT = t; offset = off; started = false; audioLock.unlock() }
    func stop(_ t: Double = 0) { audioLock.lock(); stopT = t; audioLock.unlock() }
    override func process(_ id: Int, _ frames: Int) -> AudioBlock {
        var l = [Float](repeating: 0, count: frames), r = l
        guard let b = buffer, b.length > 0 else { return (l: l, r: r) }
        let t0 = ctx?.blockTime ?? 0, sr = ctx?.sampleRate ?? 48000, rate = playbackRate.blockValue(t0, id, frames) * b.sampleRate / sr
        for i in 0..<frames {
            let t = t0 + Double(i) / sr
            if t < startT || t >= stopT { continue }
            if !started { started = true; pos = offset * b.sampleRate }
            var ip = Int(pos)
            if ip >= b.length { if loop { pos -= Double(b.length) * (pos / Double(b.length)).rounded(.down); ip = Int(pos) } else { stopT = t; let cb = onended; if cb != nil { DispatchQueue.main.async { cb!() } }; continue } }
            let fr = Float(pos - Double(ip)), n1 = ip + 1 < b.length ? ip + 1 : (loop ? 0 : ip)
            let c0 = b.channels[0], c1 = b.channels.count > 1 ? b.channels[1] : b.channels[0]
            l[i] = c0[ip] + (c0[n1] - c0[ip]) * fr; r[i] = c1[ip] + (c1[n1] - c1[ip]) * fr
            pos += rate
        }
        return (l: l, r: r)
    }
}

/// AnalyserNode: 통과시키면서 최근 샘플을 보관 (getByteTimeDomainData / getByteFrequencyData)
final class AnalyserNodeW: AudioNodeW {
    var fftSize = 2048, smoothingTimeConstant = 0.8
    private var ring = [Float](repeating: 0, count: 32768); private var wp = 0
    var frequencyBinCount: Int { return fftSize / 2 }
    override func process(_ id: Int, _ frames: Int) -> AudioBlock {
        let b = mixInputs(id, frames)
        for i in 0..<frames { ring[wp] = (b.l[i] + b.r[i]) * 0.5; wp = (wp + 1) % ring.count }
        return b
    }
    func getFloatTimeDomainData() -> [Float] {
        audioLock.lock(); defer { audioLock.unlock() }
        var o = [Float](repeating: 0, count: fftSize); for i in 0..<fftSize { o[i] = ring[(wp - fftSize + i + ring.count * 2) % ring.count] }; return o
    }
    func getByteTimeDomainData() -> [UInt8] { return getFloatTimeDomainData().map { UInt8(max(0, min(255, (Double($0) * 128 + 128).rounded()))) } }
    func getByteFrequencyData() -> [UInt8] {
        let x = getFloatTimeDomainData(), n = frequencyBinCount; var out = [UInt8](repeating: 0, count: n)
        let step = max(1, n / 64)   // 비용 절약: 64 구간만 DFT 후 보간
        var k = 0
        while k < n {
            var re = 0.0, im = 0.0
            for i in stride(from: 0, to: x.count, by: 4) { let w = 0.5 - 0.5 * cos(2 * Double.pi * Double(i) / Double(x.count)), a = 2 * Double.pi * Double(k) * Double(i) / Double(x.count); re += Double(x[i]) * w * cos(a); im -= Double(x[i]) * w * sin(a) }
            let mag = sqrt(re * re + im * im) / Double(x.count / 4), db = 20 * log10(max(1e-9, mag)), v = UInt8(max(0, min(255, ((db + 100) / 70 * 255).rounded())))
            for j in k..<min(n, k + step) { out[j] = v }
            k += step
        }
        return out
    }
}

final class DestinationNodeW: AudioNodeW {}

final class AudioContextW {
    let sampleRate: Double
    var state = "suspended"
    var allNodes: [AudioNodeW] = []
    let destination: DestinationNodeW
    private var frames = 0, blockId = 0
    var blockTime: Double { return Double(frames) / sampleRate }
    var currentTime: Double { return Double(frames) / sampleRate }
    private var listeners: [(String, () -> Void)] = []
    private var leftL: [Float] = [], leftR: [Float] = []
    init(sampleRate: Double = 48000) { self.sampleRate = sampleRate; destination = DestinationNodeW(nil); destination.ctx = self }
    private func reg<T: AudioNodeW>(_ n: T) -> T { audioLock.lock(); allNodes.append(n); audioLock.unlock(); return n }
    func createGain() -> GainNodeW { return reg(GainNodeW(self)) }
    func createBiquadFilter() -> BiquadFilterNodeW { return reg(BiquadFilterNodeW(self)) }
    func createOscillator() -> OscillatorNodeW { return reg(OscillatorNodeW(self)) }
    func createBufferSource() -> AudioBufferSourceNodeW { return reg(AudioBufferSourceNodeW(self)) }
    func createAnalyser() -> AnalyserNodeW { return reg(AnalyserNodeW(self)) }
    func createBuffer(_ nch: Int, _ length: Int, _ sr: Double) -> AudioBufferW { return AudioBufferW(nch, length, sr) }
    func addEventListener(_ type: String, _ fn: @escaping () -> Void) { listeners.append((type, fn)) }
    func setState(_ s: String) { if state != s { state = s; for l in listeners where l.0 == "statechange" { l.1() } } }
    func resume() { setState("running") }
    func suspend() { setState("suspended") }
    /// 출력 장치(렌더 스레드)가 호출: frames 프레임을 스테레오로 만들어 돌려준다.
    func render(_ n: Int) -> AudioBlock {
        audioLock.lock(); defer { audioLock.unlock() }
        while leftL.count < n {
            blockId += 1
            // 연결이 끊긴(도달 불가) 노드는 끌려오지 않는다. 끝난 소스 노드는 목적지에서 빠지면 자연히 정리된다.
            let b = destination.pull(blockId, AUDIO_BLOCK)
            leftL += b.l; leftR += b.r; frames += AUDIO_BLOCK
        }
        let o: AudioBlock = (l: Array(leftL[0..<n]), r: Array(leftR[0..<n]))
        leftL.removeFirst(n); leftR.removeFirst(n)
        return o
    }
    /// 테스트/오프라인: seconds 초 렌더
    func renderOffline(_ seconds: Double) -> AudioBlock {
        var l: [Float] = [], r: [Float] = []; var left = Int(seconds * sampleRate)
        while left > 0 { let k = min(left, AUDIO_BLOCK * 8); let b = render(k); l += b.l; r += b.r; left -= k }
        return (l: l, r: r)
    }
}

/// 출력 드라이버: AVAudioEngine + AVAudioSourceNode 가 AudioContextW 를 끌어간다.
final class AudioOutputDriver {
    #if canImport(AVFoundation)
    private var engine: AVAudioEngine? = nil
    #endif
    private(set) var running = false
    func start(_ ctx: AudioContextW) {
        #if canImport(AVFoundation)
        if running { return }
        let eng = AVAudioEngine()
        let fmt = AVAudioFormat(standardFormatWithSampleRate: ctx.sampleRate, channels: 2)!
        let src = AVAudioSourceNode(format: fmt) { _, _, frameCount, abl -> OSStatus in
            let n = Int(frameCount), b = ctx.render(n), list = UnsafeMutableAudioBufferListPointer(abl)
            for (ch, buf) in list.enumerated() {
                guard let p = buf.mData?.assumingMemoryBound(to: Float.self) else { continue }
                let s = ch == 0 ? b.l : b.r
                for i in 0..<n { p[i] = s[i] }
            }
            return noErr
        }
        eng.attach(src)
        do { try eng.connectNode(src, to: eng.mainMixerNode, format: fmt); try eng.start(); engine = eng; running = true } catch { running = false }
        #endif
    }
    func stop() {
        #if canImport(AVFoundation)
        engine?.stop(); engine = nil; running = false
        #endif
    }
}
