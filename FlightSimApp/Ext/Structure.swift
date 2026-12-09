// js/ext/67-structure.js : 과속 기체 파손
/* ===== 과속 기체 파손 =====
 과하중(+3.75G / -1.5G)은 91-flightphys.js 가 이미 처리한다. 여기서는 빠져 있던 과속만 다룬다.
 - 지시대기속도 380kt 를 넘으면 응력이 쌓인다(넘은 정도 /80 per 초). 0.6 에서 경고, 1 이 되면 꼬리날개(떨림)가 먼저, 다음엔 날개가 떨어진다.
 - 한계 안으로 들어오면 천천히 줄어든다. 지상·사망 상태에서는 쌓이지 않는다. `?nostructure` 로 끈다. */
import Foundation

func ext67_initStructure() {
    if rxT("[?&]nostructure", Query.search) { return }
    let s0 = step; var sx = 0.0, warnT = 0.0; var pst: FlightState? = nil
    step = { dt in
        s0(dt)
        if st !== pst { pst = st; sx = 0; warnT = 0 }
        if st == nil || st.dead || !st.air || P == nil || P.position.y < 30 { return }
        let kt = st.ias * 1.944
        var r = 0.0
        if kt > 380 { r = (kt - 380) / 80 }
        if r > 0 { sx += r * dt } else { sx = Swift.max(0, sx - 0.25 * dt) }
        if sx >= 0.6 && sx < 1 { let n = performanceNow(); if n - warnT > 6000 { warnT = n; toast("과속! 기체 떨림 — 속도를 줄여", "w"); snd.alarm("warning") } }
        if sx >= 1 {
            sx = 0.45
            if st.tail != 0 { killTail() } else { let rr: Double = random(); killWing(st.wing[0] != 0 && st.wing[1] != 0 ? (rr < 0.5 ? 0 : 1) : st.wing[0] != 0 ? 0 : 1) }
        }
    }
}
