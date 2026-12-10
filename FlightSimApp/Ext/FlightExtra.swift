// js/ext/71-flightextra.js : 비행 물리 보강 3종
/* ===== 비행 물리 보강 3종 =====
 1) (지면효과 양력 보정: 플레어에서 뜬다는 보고로 제거)
 2) 엔진 정지 비대칭: 좌우 엔진 출력이 다르면 약한 쪽으로 롤(최대 약 .06rad/s)·요가 더 생긴다(지금은 요만 약하게 있었다). 방향타로 받아낼 수 있다.
 3) 측풍 지상 풍향계 효과: 지상 활주 중 옆바람이 있으면 기수가 바람 쪽으로 돌려 한다(15~80 속도에서). 방향타·조향으로 받아낸다.
 `?noflightextra` 로 끈다. */
import Foundation

func ext71_initFlightExtra() {
    if rxT("[?&]noflightextra", Query.search) { return }
    let s0 = step, U = V3(), Rr = V3(), W = V3(), E = Euler(), Q = Quaternion()
    step = { dt in
        s0(dt)
        if st == nil || st.dead || st.ej { return }
        let p = P.position, q = P.quaternion, v = st.v, gh = Swift.max(0, terrain(p.x, p.z)), agl = p.y - gh - (st.gd > 0.8 ? HG : HB)
        if st.air {
            U.set(0, 1, 0).applyQuaternion(q)
            var nz = 1.0; if let n = PHYS?.nz, n.isFinite { nz = Swift.max(0, Swift.min(2, n)) }; _ = nz
            // (지면효과 양력 보정은 플레어에서 기체가 떠오른다는 보고로 제거 — 74-landassist 가 접지 직전 상승을 눌러 준다)
            let d = (st.cut[0] != 0 || ew(0) == 0 ? 0 : st.n1[0]) - (st.cut[1] != 0 || ew(1) == 0 ? 0 : st.n1[1])
            if abs(d) > 0.05 && agl > 4 {
                let f = Swift.min(1, st.ias / 60); E.set(0, -d * 0.12 * f * dt, -d * 0.06 * f * dt); Q.setFromEuler(E); q.multiply(Q).normalize()
            }
        } else if WX != nil {
            let sp = hypot(v.x, v.z, 0)
            if sp > 15 {
                Rr.set(1, 0, 0).applyQuaternion(q)
                let w = WX!.vec(W, p, performanceNow() / 1000, 0, 1), cw = w.dot(Rr), f = sp < 80 ? 1.0 : 0.5
                q.multiply(Q.setFromEuler(E.set(0, cw * 0.004 * Swift.min(1, (sp - 15) / 25) * f * dt, 0))).normalize()
            }
        }
    }
}
