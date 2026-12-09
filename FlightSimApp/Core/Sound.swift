import Foundation

/* ===================== 사운드 (js/core/04-ground-people-roads.js 의 snd) ===================== */
final class SndT {
    var c: AudioContextW? = nil
    var mute = false, la = 0.0, ok = false
    var mg: GainNodeW! = nil, nb: AudioBufferW! = nil, nf: BiquadFilterNodeW! = nil, eg: GainNodeW! = nil, to: OscillatorNodeW! = nil, tg: GainNodeW! = nil
    let driver = AudioOutputDriver()
    func initAudio() {
        if let c = c { if c.state == "suspended" { c.resume(); driver.start(c) }; return }
        let c = AudioContextW(); self.c = c
        mg = c.createGain(); mg.gain.value = mute ? 0 : 0.45; mg.connect(c.destination)
        let n = Int(c.sampleRate * 2), b = c.createBuffer(1, n, c.sampleRate); var d = [Float](repeating: 0, count: n); var lo = 0.0
        for i in 0..<n { let q: Double = random(); let w = q * 2 - 1; let v = (lo + 0.04 * w) / 1.04; lo = v; d[i] = Float(v * 2.8) }
        b.setChannelData(0, d); nb = b
        let ns = c.createBufferSource(); ns.buffer = b; ns.loop = true; nf = c.createBiquadFilter(); nf.type = "bandpass"; nf.frequency.value = 260; nf.Q.value = 0.7
        eg = c.createGain(); eg.gain.value = 0.001; ns.connect(nf); nf.connect(eg); eg.connect(mg); ns.start()
        to = c.createOscillator(); to.type = "sawtooth"; to.frequency.value = 180; let tf = c.createBiquadFilter(); tf.type = "lowpass"; tf.frequency.value = 900
        tg = c.createGain(); tg.gain.value = 0.001; to.connect(tf); tf.connect(tg); tg.connect(mg); to.start(); ok = true
        c.resume(); driver.start(c)
    }
    func setMute(_ m: Bool) { mute = m; if let mg = mg, let c = c { mg.gain.setTargetAtTime(m ? 0 : 0.45, c.currentTime, 0.04) } }
    func eng(_ thr: Double, _ alive: Double, _ kt: Double, _ dead: Bool) {
        if !ok { return }; let n = c!.currentTime
        if dead || alive <= 0.01 { eg.gain.setTargetAtTime(0.001, n, 0.15); tg.gain.setTargetAtTime(0.001, n, 0.15); return }
        let pw = (0.12 + thr * 0.88) * alive; eg.gain.setTargetAtTime(0.08 + pw * 0.42 + Swift.min(kt / 350, 0.25) * 0.15, n, 0.08); nf.frequency.setTargetAtTime(180 + thr * 580, n, 0.08)
        to.frequency.setTargetAtTime(130 + thr * 390 * (0.7 + 0.3 * alive), n, 0.08); tg.gain.setTargetAtTime(0.01 + pw * 0.055, n, 0.08)
    }
    func osc(_ type: String, _ f1: Double, _ f2: Double, _ dur: Double, _ vol: Double, _ lp: Double? = nil) {
        if !ok || mute { return }; let c = self.c!, n = c.currentTime, o = c.createOscillator(), g = c.createGain(); o.type = type; o.frequency.setValueAtTime(f1, n); o.frequency.exponentialRampToValueAtTime(Swift.max(1, f2), n + dur)
        g.gain.setValueAtTime(vol, n); g.gain.exponentialRampToValueAtTime(0.001, n + dur)
        var x: AudioNodeW = o
        if let lp = lp { let f = c.createBiquadFilter(); f.type = "lowpass"; f.frequency.value = lp; o.connect(f); x = f }
        x.connect(g); g.connect(mg); o.start(n); o.stop(n + dur + 0.02)
    }
    func boom(_ sc: Double) {
        if !ok || mute { return }; let c = self.c!, n = c.currentTime, dur = Swift.min(2.6, 1 + sc * 0.65)
        osc("triangle", 110 + sc * 25, 22, dur * 0.75, Swift.min(1, 0.65 * sc))
        let ns = c.createBufferSource(); ns.buffer = nb; let f = c.createBiquadFilter(); f.type = "lowpass"; f.frequency.setValueAtTime(1400 * Swift.min(1.5, sc), n); f.frequency.exponentialRampToValueAtTime(140, n + dur)
        let g = c.createGain(); g.gain.setValueAtTime(Swift.min(1.2, 0.85 * sc), n); g.gain.exponentialRampToValueAtTime(0.001, n + dur); ns.connect(f); f.connect(g); g.connect(mg); ns.start(n); ns.stop(n + dur)
    }
    func touch(_ i: Double) { osc("sine", 95, 32, 0.24, 0.45 * Swift.min(1.3, i + 0.3)); osc("sawtooth", 1250, 880, 0.15, 0.06) }
    func gear() { osc("square", 140, 195, 0.45, 0.08, 350) }
    func click() { osc("square", 900, 450, 0.03, 0.06, 350) }
    func alarm(_ t: String) {
        if !ok || mute { return }; let n = c!.currentTime; if n - la < 0.85 { return }; la = n
        if t == "stall" { osc("sawtooth", 520, 390, 0.3, 0.09, 1800) } else { osc("square", 880, 660, 0.3, 0.09, 1800) }
    }
}
let snd = SndT()
