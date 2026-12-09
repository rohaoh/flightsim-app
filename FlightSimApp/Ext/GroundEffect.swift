// js/ext/74d-groundeffect.js : 지면 효과
/* ===== 지면 효과 =====
 날개폭 정도 이내로 지면에 가까워지면 날개 아래 공기가 눌려 양력이 늘고 유도항력이 줄어든다. 착륙 플레어에서 기체가 '뜨는' 느낌(플로트)이 생기고, 너무 빨리 들어오면 활주로 위를 길게 떠 간다.
 - 전파고도 1.5m ~ 날개폭 정도(35m) 사이에서만 작용. 양력 +최대 7%(고도 3.5m 부근), 항력 최대 -약 2%/초 효과(속도 약간 유지).
 - 지상·조종 불능·사망 상태에서는 작용하지 않는다. 경사가 크면(>35도) 약해진다. `?noge` 로 끈다. */
import Foundation

func ext74d_initGroundEffect() {
    if rxT("[?&]noge", Query.search) { return }
    let s0 = step, B = 35.0
    step = { dt in
        s0(dt)
        if st == nil || !st.air || st.dead || st.ditch != nil { return }
        let p = P.position, gh = Swift.max(0, terrain(p.x, p.z)), agl = p.y - gh - (st.gd > 0.8 ? HG : HB)
        if agl < 1.5 || agl > B { return }
        let x = 1 - agl / B, k = 0.09 * x * x * Swift.max(0, 1 - abs(att().bk) / 0.6)
        st.v.y += G * k * dt
        st.v.multiplyScalar(1 + k * 0.25 * dt)
    }
}
