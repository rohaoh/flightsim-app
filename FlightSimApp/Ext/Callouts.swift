// js/ext/74c-callouts.js : 표준 콜아웃 (이륙·착륙·정지)
/* ===== 표준 콜아웃 (이륙·착륙·정지) =====
 음성(say, 켜져 있을 때)과 화면 알림으로 승무원 호출을 한다.
 - 이륙 활주: "80 knots" -> "V1" -> "Rotate"(현재 무게·플랩 기준 VR) -> 이륙 후 "Positive rate"(상승률 +, 지면 3m 이상)
 - 접근: 전파고도 "Minimums"(DH 60m 근처, ILS 접근 중) / 접지 후 "Spoilers" , "Reverse green", "70 knots"
 속도 기준은 실속속도에서 계산: VR = 1.13*Vs(이륙 형상), V1 = VR-3kt (무게가 늘면 모두 올라간다).
 `?nocallouts` 로 끈다. */
import Foundation

struct CALLT { var vr: () -> Double, v1: () -> Double }
var CALL: CALLT? = nil

func ext74c_initCallouts() {
    if rxT("[?&]nocallouts", Query.search) { return }
    var done: [String: Double] = [:]; var pst: FlightState? = nil
    func vsT() -> Double {
        let fi = Swift.min(3, Swift.max(1, jsRound(st.flap != 0 ? st.flap : 1))), rho = 1.225 * exp(-Swift.max(P.position.y, 0) / 8500), m = EM + st.fuel + Double(Int(st.pax)) * 95
        return sqrt(2 * m * G / (rho * WA * Swift.min(2.3, 0.2 + FL[Int(fi)] + 1.5)))
    }
    CALL = CALLT(vr: { 1.13 * vsT() * 1.944 }, v1: { 1.13 * vsT() * 1.944 - 3 })
    let s0 = step
    func c(_ k: String, _ t: String, _ gap: Double? = nil) { if (done[k] ?? 0) != 0 { return }; done[k] = 1; say(t, gap ?? 60000, 1) }
    step = { dt in
        s0(dt)
        if st == nil || st.dead { return }
        if st !== pst { pst = st; done.removeAll() }
        let kt = st.ias * 1.944
        if !st.air {
            if st.landed != nil {
                if st.spl >= 2 { c("spl", "Spoilers") }; if st.rev != 0 && kt > 60 { c("rev", "Reverse green") }; if kt < 72 && kt > 10 { c("70", "70 knots") }; done["up"] = 0
            } else if st.thr > 0.8 && st.roll != 0 && kt > 20 {
                let vr = CALL!.vr(); if kt > 78 { c("80", "80 knots") }; if kt >= vr - 3 { c("v1", "V1") }; if kt >= vr { c("rot", "Rotate") }
            } else { for k in ["80", "v1", "rot", "pr", "spl", "rev", "70", "min"] { done[k] = 0 } }
        } else {
            let p = P.position, agl = p.y - Swift.max(0, terrain(p.x, p.z))
            if (done["rot"] ?? 0) != 0 && (done["pr"] ?? 0) == 0 && st.v.y > 1.5 && agl > 3 { c("pr", "Positive rate") }
            if st.landed == nil && ap != nil && ap.appr != 0 && agl < 65 && agl > 40 { c("min", "Minimums") }
            if agl > 200 { done["min"] = 0; done["70"] = 0; done["spl"] = 0; done["rev"] = 0 }
        }
    }
}
