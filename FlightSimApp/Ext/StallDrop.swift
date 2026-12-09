// js/ext/69-stalldrop.js : 실속 때 날개 떨어짐
/* ===== 실속 때 날개 떨어짐 =====
 core 는 실속 중 좌우로 살짝 흔들리기만 해서(±0.1rad/s 정도) 실속에 들어가도 기체가 얌전했다.
 실제로는 한쪽 날개가 먼저 실속해 그쪽으로 급히 기울고, 기수가 옆으로 돌며 내려간다(기수 내림은 91-flightphys 의 피치 모델에 PHYS.bS 로 전달).
 - st.stall(받음각 0.3rad 초과, 속도 25 이상, 지상 8m 초과)이 이어지면 0.7초에 걸쳐 한쪽(실속마다 무작위)으로 롤·요가 커지고 기수가 내려간다.
 - 깊은 실속일수록(받음각 초과분) 세다. 롤 최대 1.0rad/s.
 - 실속에서 벗어나면(받음각이 내려가면) 힘이 0.5초 안에 사라진다. 회복법: 기수를 내려 받음각을 줄이고 출력을 올린다.
 - 지상·사망·날개 파손 상태에서는 쓰지 않는다. `?nostalldrop` 로 끈다. */
import Foundation

func ext69_initStallDrop() {
    if rxT("[?&]nostalldrop", Query.search) { return }
    let s0 = step, F = V3(), U = V3(), E = Euler(), Q = Quaternion()
    var t = 0.0, side = 1.0; var pst: FlightState? = nil
    step = { dt in
        s0(dt)
        if st == nil || st.dead { phGet().bS = 0; return }
        if pst !== st { pst = st; t = 0 }
        if !st.stall || !st.air || st.wing[0] == 0 || st.wing[1] == 0 {
            t = Swift.max(0, t - dt * 2); if t <= 0 { phGet().bS = 0; return }
        } else { if t <= 0 { let r: Double = random(); side = r < 0.5 ? -1 : 1 }; t = Swift.min(1.5, t + dt) }
        let v = st.v, sp = v.length(); if !(sp > 25) { return }
        let q = P.quaternion; F.set(0, 0, -1).applyQuaternion(q); U.set(0, 1, 0).applyQuaternion(q)
        let al = atan2(-v.dot(U), Swift.max(v.dot(F), 1)), depth = Swift.max(0, al - 0.3), ramp = Swift.min(1, t / 0.7) * (st.stall ? 1 : Swift.min(1, t / 0.5))
        let k = ramp * Swift.min(1, 0.45 + 3 * depth)
        phGet().bS = -0.3 * k; E.set(0, 0.3 * side * k * dt, 1.0 * side * k * dt); Q.setFromEuler(E); q.multiply(Q).normalize()
    }
}
