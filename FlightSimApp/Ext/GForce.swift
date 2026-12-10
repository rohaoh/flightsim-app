import Foundation

/* G 표시(0.0G 형식) + 기동이 거칠 때 배경으로 작게 들리는 기체 삐걱 소리.
   G = 기체가 느끼는 수직 하중배수. 속도 변화(가속도)에서 중력을 더해 기체 위쪽 방향 성분으로 계산(수평 비행 1.0G, 당기면 +, 밀면 -).
   ?nogforce 로 끔. */
final class GFORCET { var g = 1.0, rate = 0.0
    func creak(_ s: Double) { gfCreak(s) } }
let GFORCE = GFORCET()
private let gfUp = Vector3(), gfA = Vector3(), gfPv = Vector3()
private var gfPt = 0.0, gfG = 1.0, gfHas = false, gfPst: AnyObject? = nil, gfShown = "", gfPg = 1.0, gfCd = 0.0
private var gfBG: El? = nil

func gfCreak(_ s: Double) {
    guard let c = snd.c, snd.ok, !snd.mute, snd.nb != nil, snd.mg != nil else { return }
    let t = c.currentTime, dur = 0.4 + random() * 0.7, f0: Double = 120 + random() * 300, vol = 0.01 + 0.035 * s
    let src = c.createBufferSource(); src.buffer = snd.nb; src.loop = true
    let bp = c.createBiquadFilter(); bp.type = "bandpass"; bp.Q.value = 12 + random() * 10; bp.frequency.setValueAtTime(f0, t); bp.frequency.linearRampToValueAtTime(f0 * (1 + (random() - 0.35) * 0.6), t + dur)
    let gn = c.createGain(); gn.gain.setValueAtTime(0, t); gn.gain.linearRampToValueAtTime(vol, t + dur * 0.3); gn.gain.linearRampToValueAtTime(0, t + dur)
    let lfo = c.createOscillator(), lg = c.createGain(); lfo.frequency.value = 14 + random() * 24; lg.gain.value = vol * 0.45; lfo.connect(lg); lg.connect(gn.gain) // 떨리는 마찰 느낌
    src.connect(bp); bp.connect(gn); gn.connect(snd.mg)
    src.start(t, random() * 1.5); lfo.start(t); src.stop(t + dur + 0.05); lfo.stop(t + dur + 0.05)
}
private func creakTick(_ dt: Double) {
    gfCd -= dt; if gfCd > 0 { return }
    if !st.air || st.dead { gfCd = 0.5; return }
    let s = Swift.min(1, Swift.max(0, (abs(GFORCE.g - 1) - 0.45) / 1.6) + Swift.min(0.5, GFORCE.rate * 0.12))
    if s < 0.12 { gfCd = 0.4; return }
    gfCreak(Swift.min(1, s)); gfCd = (0.5 + random() * 1.6) / (0.4 + s)
}
private func gfStep() {
    requestAnimationFrame { gfStep() }
    if st == nil || st.v == nil || P == nil { return }
    let t = performanceNow(), dt = (t - gfPt) / 1000; gfPt = t
    if st !== gfPst { gfPst = st; gfHas = false }
    if !(dt > 0) || dt > 0.25 || !gfHas { gfPv.copy(st.v); gfHas = true; return }
    let k = ff > 1 ? ff : 1
    gfA.copy(st.v).sub(gfPv).divideScalar(dt * k); gfPv.copy(st.v); gfA.y += 9.81
    gfUp.set(0, 1, 0).applyQuaternion(P.quaternion)
    var n = gfA.dot(gfUp) / 9.81; if !n.isFinite { n = 1 }; n = Swift.max(-3, Swift.min(7, n)) // 접지 순간 같은 한 프레임 튐은 상한으로 눌러둠
    gfG += (n - gfG) * Swift.min(1, dt / 0.15); GFORCE.g = gfG
    GFORCE.rate += ((abs(gfG - gfPg) / dt) - GFORCE.rate) * Swift.min(1, dt / 0.3); gfPg = gfG
    if let bG = gfBG {
        let s = toFixed(abs(gfG) < 0.05 ? 0 : gfG, 1)
        if s != gfShown { gfShown = s; bG.textContent = s; bG.style["color"] = (gfG > 3.5 || gfG < -1) ? "#ff4538" : (gfG > 2.2 || gfG < 0.2) ? "#ffb020" : "" }
    }
    creakTick(dt)
}
func ext56_initGForce() {
    if rxT("[?&]nogforce", Query.search) { return }
    if let bigR = gid("bigR"), gid("bG") == nil {
        let stl = document.createElement("style"); stl.textContent = "#bigR{grid-template-columns:repeat(6,minmax(0,1fr))}#bigR #bG{transition:color .15s}#bigR .gbox i{margin-left:0}"; document.head.appendChild(stl)
        let d = document.createElement("div"); d.className = "gbox"; d.innerHTML = "<small>G-FORCE</small><b id=\"bG\">1.0</b><i>G</i>"; bigR.appendChild(d)
    }
    gfBG = gid("bG")
    requestAnimationFrame { gfStep() }
}
