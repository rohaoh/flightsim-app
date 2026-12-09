import Foundation

/* ===== 공력 보강: 실속 이후·옆미끄럼 저항 =====
 core step() 의 항력은 CD = 기본 + 유도항력(CL² 에 비례) + 장치 + 마하 로 계산되는데, CL 이 상한(2.3)에 걸리고 실속 뒤로 떨어지기 때문에
 받음각이 아주 커져도(깊은 실속, 기수를 든 채 하강) 항력이 거의 늘지 않아 비행기가 실제보다 훨씬 덜 감속한다.
 또 옆미끄럼(be)이 커져도 옆힘만 있고 항력은 늘지 않는다.
 → step() 뒤에 '평판 항력'을 더한다: 받음각 0.28rad(실속 직전)를 넘은 만큼 1.2·sin²(초과분), 옆미끄럼 0.08rad 를 넘은 만큼 0.9·sin²(초과분).
   평소 비행(받음각·옆미끄럼이 작은 때)에는 값이 0 이라 아무 변화가 없다. `?noaeroplus` 로 끈다. */
private let apF = Vector3(), apU = Vector3(), apRr = Vector3()
func ext61b_initAeroPlus() {
    if rxT("[?&]noaeroplus", Query.search) || P == nil { return }
    let s0 = step
    step = { dt in
        s0(dt)
        if st == nil || st.dead || !st.air || P == nil { return }
        let v = st.v, sp = v.length(); if !(sp > 20) { return }
        let q = P.quaternion; apF.set(0, 0, -1).applyQuaternion(q); apU.set(0, 1, 0).applyQuaternion(q); apRr.set(1, 0, 0).applyQuaternion(q)
        let vf = v.dot(apF), vu = v.dot(apU), vr = v.dot(apRr), al = atan2(-vu, Swift.max(vf, 1)), be = atan2(vr, Swift.max(vf, 1))
        let a1 = Swift.max(0, abs(al) - 0.28), b1 = Swift.max(0, abs(be) - 0.08); if a1 == 0 && b1 == 0 { return }
        let sa = sin(Swift.min(a1, 1.2)), sb = sin(Swift.min(b1, 1.2)), cdx = 1.2 * sa * sa + 0.9 * sb * sb
        let rho = 1.225 * exp(-Swift.max(P.position.y, 0) / 8500), m = EM + st.fuel + Double(Int(st.pax)) * 95
        let a = 0.5 * rho * sp * sp * WA * cdx / Swift.max(m, 1000)
        v.multiplyScalar(1 - Swift.min(0.5, a * dt / sp))
    }
}
