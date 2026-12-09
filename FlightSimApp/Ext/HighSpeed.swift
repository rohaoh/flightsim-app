// js/ext/70-highspeed.js : 고속 비행 보강
/* ===== 고속 비행 보강: 마하 떨림·턱, 플랩·기어 속도 한계 경고 =====
 - 마하 0.86 을 넘으면 기체가 떨리고(버페팅), 0.87 부터는 기수가 서서히 내려간다(마하 턱). 마하가 높을수록 세다.
   기수를 당겨 받아내거나 속도를 줄이면 된다. 경고 문구는 한 번 띄운다.
 - 플랩이 내려가 있는데 230kt 초과, 기어가 내려가 있는데 270kt 초과이면 경고(8초에 한 번). 260kt 초과가 4초 이어지면 플랩이 파손돼(올려지고 이후 사용 불가) 착륙 속도가 올라간다. 기어를 내린 채 300kt 를 넘으면 기어 도어 저항으로 감속이 커진다.
 지상·사망·정지 상태에서는 동작하지 않는다. `?nohighspeed` 로 끈다. */
import Foundation

func ext70_initHighSpeed() {
    if rxT("[?&]nohighspeed", Query.search) { return }
    let s0 = step
    var wM = 0.0, wF = 0.0, wG = 0.0, oF = 0.0, oG = 0.0; var pst: FlightState? = nil
    step = { dt in
        s0(dt)
        if st !== pst { pst = st; oF = 0; oG = 0 }
        let PH = phGet(); if st == nil || st.dead || !st.air { PH.bM = 0; return }
        let p = P.position, sp = st.v.length(), kt = st.ias * 1.944, n = performanceNow()
        let mach = sp / (340.3 - 0.0045 * Swift.min(Swift.max(p.y, 0), 11000))
        PH.bM = 0
        if mach > 0.86 {
            let o = Swift.min(0.12, mach - 0.86)
            shake = Swift.max(shake, Swift.min(0.5, o * 5))
            PH.bM = mach > 0.87 ? -Swift.min(0.6, (mach - 0.87) * 8) : 0
            if n - wM > 8000 { wM = n; toast("마하 한계 근접 — 기체 떨림, 속도를 줄여", "w") }
        }
        if st.fp > 0.5 && kt > 260 && st.flapBad == 0 {
            oF += dt; if oF > 4 { st.flapBad = 1; st.flap = 0; toast("플랩 파손 — 과속으로 플랩이 손상됐다. 더 이상 쓸 수 없다", "w"); snd.alarm("warning") }
        } else { oF = Swift.max(0, oF - dt) }
        if st.gd > 0.1 && kt > 300 { oG += dt; st.v.multiplyScalar(1 - Swift.min(0.03, 0.0006 * (kt - 300)) * dt * 10) } else { oG = 0 }
        if st.fp > 0.5 && kt > 230 && n - wF > 8000 { wF = n; toast("플랩 속도 초과 — 속도를 줄이거나 플랩을 올려", "w") }
        if st.gd > 0.1 && kt > 270 && n - wG > 8000 { wG = n; toast("기어 속도 초과 — 속도를 줄여", "w") }
    }
    let f0 = flapHook
    flapHook = { if st != nil && st.flapBad != 0 { toast("플랩 파손 — 사용 불가", "w"); return }; f0() }
}
