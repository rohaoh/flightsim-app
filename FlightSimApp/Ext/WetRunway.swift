// ext/97d-wetrunway.js 변환
/* ===== 젖은 활주로 =====
 비(약한 비~폭우·뇌우)가 내리면 활주로가 어두워지고 물웅덩이(거울처럼 매끈한 반사)가 생긴다. 비가 그치면 몇 분에 걸쳐 서서히 마른다.
 - 98-runway 의 활주로 셰이더가 읽는 공용 값 window.RWWET.value(0~1) 만 바꾼다. 재질·그리기 호출 변화 없음.
 - 젖음은 비 세기에 따라 약 25초 만에 차오르고, 마르는 데 약 5분. 비행 시작 직후에는 지금 날씨의 값으로 바로 맞춘다.
 - 젖은 활주로를 25m/s 이상으로 달리면 바퀴에서 물보라(기존 타이어 연기 입자 재사용)가 일어난다.
 `?nowetrwy` 로 끈다. */
import Foundation

/// window.RWWET
final class RwWetT { let u = UniformValue(0.0); var value: Double { get { return u.number } set { u.number = newValue } } }
var RWWET = RwWetT()

func ext97d_initWetRunway() {
    if rxT("[?&]nowetrwy", Query.search) { return }
    let W = RWWET; var last = performanceNow(); var first = true
    setInterval({
        let now = performanceNow(), dt = Swift.min(2, (now - last) / 1000); last = now
        if inMenu != 0 { return }
        var tg = 0.0
        if let wxp = WXP { let h = wxp.here(); if h.T.rain && h.int > 0.05 { tg = Swift.min(1, 0.45 + h.int * 0.8) } }
        if first { first = false; W.value = tg; return }
        W.value += tg > W.value ? (tg - W.value) * Swift.min(1, dt / 25) : -Swift.min(W.value, dt / 300)
    }, 500)
    let s0 = step
    step = { dt in
        s0(dt)
        if W.value > 0.3 && st != nil && !st.air && !st.dead {
            let sp = hypot(st.v.x, st.v.z, 0); let rr: Double = random()
            if sp > 25 && P.position.y < 60 && rwAt(P.position.x, P.position.z, 20) != nil && rr < dt * 9 * W.value * Swift.min(1, (sp - 25) / 40) { tireSmoke(1, 0.6) }
        }
    }
}
