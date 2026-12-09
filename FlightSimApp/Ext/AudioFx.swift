import Foundation

/* 소리 보정 2가지 (기존 snd 오디오 그래프를 감싸서 적용)
   1) 객실 안(CABV.on)에서는 소리가 먹먹하게: 고음을 깎고 저음 웅웅거림을 살짝 키움(부드럽게 전환)
   2) 엔진 소리가 한결같지 않게: 느리게 흔들리는 작은 변화(크기 ±6%, 음높이 ±30센트)
   ?noaudiofx 로 끔. */
final class AUDIOFXT {
    var lpN: BiquadFilterNodeW? = nil, lsN: BiquadFilterNodeW? = nil, vgN: GainNodeW? = nil, done = false
    func lp() -> BiquadFilterNodeW? { return lpN }
    func ls() -> BiquadFilterNodeW? { return lsN }
    func vg() -> GainNodeW? { return vgN }
    func ok() -> Bool { return done }
}
let AUDIOFX = AUDIOFXT()
private var afCab = -1, afX1 = 0.0, afX2 = 0.0, afX3 = 0.0
private func afSetup() -> Bool {
    if AUDIOFX.done { return true }
    guard snd.ok, let c = snd.c, snd.mg != nil, snd.eg != nil, snd.tg != nil else { return false }
    let lp = c.createBiquadFilter(); lp.type = "lowpass"; lp.frequency.value = 22000; lp.Q.value = 0.6
    let ls = c.createBiquadFilter(); ls.type = "lowshelf"; ls.frequency.value = 220; ls.gain.value = 0
    let vg = c.createGain(); vg.gain.value = 1
    snd.mg.disconnect(); snd.mg.connect(ls); ls.connect(lp); lp.connect(c.destination)
    snd.eg.disconnect(); snd.tg.disconnect(); snd.eg.connect(vg); snd.tg.connect(vg); vg.connect(snd.mg)
    AUDIOFX.lpN = lp; AUDIOFX.lsN = ls; AUDIOFX.vgN = vg; AUDIOFX.done = true; return true
}
func ext57_initAudioFx() {
    if rxT("[?&]noaudiofx", Query.search) { return }
    setInterval({
        if !afSetup() { return }
        let c = snd.c!, t = c.currentTime, lp = AUDIOFX.lpN!, ls = AUDIOFX.lsN!, vg = AUDIOFX.vgN!
        let inCab = CABV?.on ?? false
        if (inCab ? 1 : 0) != afCab { afCab = inCab ? 1 : 0; lp.frequency.setTargetAtTime(inCab ? 520 : 22000, t, 0.18); ls.gain.setTargetAtTime(inCab ? 5 : 0, t, 0.18); lp.Q.value = inCab ? 0.9 : 0.6 }
        // 엔진 소리 변화(평균으로 돌아가는 느린 무작위 흔들림)
        afX1 += (random() - 0.5) * 0.5 - afX1 * 0.09; afX2 += (random() - 0.5) * 0.5 - afX2 * 0.09; afX3 += (random() - 0.5) * 0.5 - afX3 * 0.09
        afX1 = Swift.max(-1, Swift.min(1, afX1)); afX2 = Swift.max(-1, Swift.min(1, afX2)); afX3 = Swift.max(-1, Swift.min(1, afX3))
        vg.gain.setTargetAtTime((inCab ? 0.8 : 1) * (1 + 0.06 * afX1), t, 0.25)
        if let nf = snd.nf { nf.detune.setTargetAtTime(30 * afX2, t, 0.25) }
        if let to = snd.to { to.detune.setTargetAtTime(20 * afX3, t, 0.25) }
    }, 130)
}
