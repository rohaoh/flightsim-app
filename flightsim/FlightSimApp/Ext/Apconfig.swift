import Foundation

// ext/90-apconfig.js: LNAV 기체 형상 자동 관리
/* ===== LNAV 기체 형상 자동 관리 =====
 LNAV(경로 자동 추적) 중에는 AP 가 고도·방향·속도만 맡고 기어·플랩은 손대지 않아서, 이륙 뒤 기어를 안 올리면 계속 느리고
 플랩 1 인 채 가속하면 플랩 과속(260kt)으로 플랩이 부서졌다. 접근 때도 직접 속도를 줄이고 플랩·기어를 내려야 했다.
 LNAV 가 켜져 있을 때만(손으로 나는 중에는 건드리지 않음):
 - 이륙 후: 지상 60m 이상 + 상승 중이면 기어 올림, 고도 150m 이상 + 속도 165kt 이상이면 플랩을 한 단계씩 수납.
 - 도착 활주로 앞 26km 안(중심선 6km 이내): 속도 상한을 단계적으로(17km 220kt, 12km 194kt, 8km 175kt) 줄이고,
   플랩 1(17km·225kt 이하) → 플랩 2(12km·195kt 이하) → 기어 내림(9.5km·210kt 이하). 플랩 3 은 ILS 포착(appr)이 그대로 맡는다.
 `?noapconfig` 로 끈다. */

func ext90ap_initApconfig() {
    if rxT("[?&]noapconfig", Query.search) { return }
    let l0 = lnav; var tF = 0.0, tG = 0.0; var told: [String: FlightState] = [:]
    func say(_ k: String, _ m: String) { if told[k] === st { return }; told[k] = st; toast(m, "g") }
    func cfg(_ p: V3) {
        if !st.air || st.dead || st.ej || CFG.free { return }
        let now = performanceNow(), kt = st.ias * 1.944, agl = p.y - Swift.max(0, terrain(p.x, p.z)) - HG, q = ils(), fin = q.d > 0 && q.d < 26000 && abs(q.x) < 6000
        if !fin {
            if st.gt != 0 && agl > 60 && st.v.y > 1 && now > tG { st.gt = 0; tG = now + 2000; snd.gear(); say("gu", "LNAV: 기어 올림") }
            if st.flap > 0 && agl > 150 && kt > 165 && now > tF { st.flap -= 1; tF = now + 2500; say("fu", "LNAV: 플랩 수납") }
            return
        }
        let d = q.d, cap: Double = d > 19000 ? 0 : d > 16000 ? 113 : d > 11000 ? 100 : d > 7000 ? 90 : 0
        if cap != 0 { if let c0 = ap.cap, c0 != 0 { ap.cap = Swift.min(c0, cap) } else { ap.cap = cap } }
        if ap.appr != 0 { return }
        if d < 17000 && kt < 225 && st.flap < 1 && now > tF { st.flap = 1; tF = now + 2500; say("f1", "LNAV: 플랩 1") }
        if d < 12000 && kt < 195 && st.flap < 2 && now > tF { st.flap = 2; tF = now + 2500; say("f2", "LNAV: 플랩 2") }
        if d < 9500 && kt < 210 && st.gt == 0 && now > tG { st.gt = 1; tG = now + 2000; snd.gear(); say("gd", "LNAV: 기어 내림") }
    }
    lnav = { p, at in l0(p, at); cfg(p) }
}
