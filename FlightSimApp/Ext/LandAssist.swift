// js/ext/74-landassist.js : 착륙 보조
/* ===== 착륙 보조 =====
 일반 착륙·동체착륙·비상착륙 모두 '접지 직전 순간'이 너무 어려웠다(하강률·기울기·기수 각도를 한꺼번에 맞춰야 함).
 오토파일럿이 꺼진 상태로 지면 18m 안에 들어오면 다음을 도와 준다(기어 내림/올림 무관).
 - 하강률 완화: 목표 하강률을 높이에 비례(18m: 3.1m/s → 0m: 0.6m/s)로 두고, 그보다 빨리 내려가면 부드럽게 끌어올린다(내려가는 쪽으로는 절대 밀지 않는다).
 - 뜸 억제: 10m 아래에서 출력이 낮은(스로틀 40% 미만) 채 위로 떠오르면(플레어 때 기체가 뜨는 현상) 상승 속도를 부드럽게 눌러 준다. 이륙·복행(출력 높음)에는 쓰지 않는다.
 - 수평 보조: 10m 아래에서는 기울기를 천천히 0 으로 되돌린다.
 - 기수 보조: 4m 아래에서 기수가 수평보다 숙여져 있으면 천천히 들어 올린다(기수부터 접지 방지).
 지상·AP 접근·사망·엔진 파손으로 이미 추락 중일 때는 쓰지 않는다. 최초 1회 안내 문구. `?nolandassist` 로 끈다. */
import Foundation

func ext74_initLandAssist() {
    if rxT("[?&]nolandassist", Query.search) { return }
    let s0 = step, U = V3(), F = V3(), Rr = V3(), E = Euler(), Q = Quaternion()
    var told = 0; var pst: FlightState? = nil
    step = { dt in
        s0(dt)
        if st == nil || st.dead || !st.air || st.ej || st.ditch != nil || ap.on != 0 { return }
        if pst !== st { pst = st; told = 0 }
        let p = P.position, v = st.v, gh = Swift.max(0, terrain(p.x, p.z)), agl = p.y - gh - (st.gd > 0.8 ? HG : HB)
        if !(agl > 0 && agl < 18) || st.ias * 1.944 < 60 { return }
        let want = -(0.6 + agl * 0.14)
        if v.y < want {
            if told == 0 { told = 1; toast("착륙 보조: 접지 직전 하강률을 부드럽게 줄여 준다", "g") }
            v.y += (want - v.y) * Swift.min(1, dt * 1.2)
        }
        if agl < 10 && v.y > 0.2 && st.thr < 0.4 { v.y -= v.y * Swift.min(1, dt * 1.6) * (1 - agl / 10) }
        let q = P.quaternion; U.set(0, 1, 0).applyQuaternion(q); F.set(0, 0, -1).applyQuaternion(q); Rr.set(1, 0, 0).applyQuaternion(q)
        var ex = 0.0, ez = 0.0
        if agl < 10 { let bk = atan2(-Rr.y, U.y); if abs(bk) < 0.6 { ez = bk * 1.5 * dt } }
        if agl < 4 { let pi = asin(Swift.max(-1, Swift.min(1, F.y))); if pi < 0.02 { ex = (0.04 - pi) * 1.5 * dt } }
        if ex != 0 || ez != 0 { E.set(ex, 0, ez); Q.setFromEuler(E); q.multiply(Q).normalize() }
    }
}
