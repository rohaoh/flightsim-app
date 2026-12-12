// js/ext/70b-envelope.js : 비행 한계(Vmo/Mmo) 현실화
/* ===== 비행 한계(Vmo/Mmo) 현실화 =====
 - 제트: Vmo 340kt(지시), Mmo 0.82. 프롭: Vmo 250kt, Mmo 0.50. (window.VMO.kt / .mach 로 계기가 읽는다)
 - 한계를 넘으면 계속 경보(과속 딸깍음)·떨림. Vmo+50kt(설계 급강하 속도)를 4초 넘게 유지하면 꼬리가 구조 파손된다.
 - 제트는 마하 0.80 부터 조파 항력이 급격히 늘어(CD +3.1*(M-0.8)^2) 해수면에서 500kt 이상 나가던 최고속이 사라진다.
 - 오토파일럿 속도 목표는 Vmo-10kt / Mmo-0.02 와 '고도 10,000ft 아래 250kt' 로 제한한다. 수동 비행에서 250kt 를 넘기면 한 번 안내한다.
 `?noenvelope` 로 끈다. */
import Foundation

func ext70b_initEnvelope() {
    if rxT("[?&]noenvelope", Query.search) { return }
    let s0 = step; var wO = 0.0, wA = 0.0, oD = 0.0; var pst: FlightState? = nil
    let V = VMOT(); VMO = V
    step = { dt in
        let pre = st != nil && st.air && !st.dead && st.ditch == nil && st.sinkW == 0
        s0(dt)
        if st !== pst { pst = st; oD = 0 }
        if st == nil || !st.air || st.dead { return }
        let pr = ENGS.count > 0 && ENGS.allSatisfy { $0.kind == "prop" }
        V.prop = pr ? 1 : 0; V.kt = pr ? 250 : 340; V.mach = pr ? 0.5 : 0.82
        let p = P.position, y = Swift.max(p.y, 0), sp = st.v.length(), kt = st.ias * 1.944, n = performanceNow()
        let mach = sp / (340.3 - 0.0045 * Swift.min(y, 11000))
        // 조파 항력(제트)
        if pre && !pr && mach > 0.8 {
            let rho = 1.225 * exp(-y / 8500), dc = 3.1 * (mach - 0.8) * (mach - 0.8), m = EM + st.fuel + Double(Int(st.pax)) * 95
            st.v.multiplyScalar(Swift.max(0, 1 - 0.5 * rho * sp * WA * dc / m * dt))
        }
        // 한계 초과 경보
        let over = kt > V.kt + 1 || mach > V.mach + 0.005
        if over {
            shake = Swift.max(shake, Swift.min(0.45, 0.06 + Swift.max(kt - V.kt, (mach - V.mach) * 400) * 0.004))
            snd.alarm("warning")
            if n - wO > 6000 { wO = n; toast("과속 — Vmo " + jsNumberString(V.kt) + "kt / M" + toFixed(V.mach, 2) + " 초과. 스로틀을 줄이고 스포일러로 감속", "w") }
        }
        // 설계 급강하 속도 초과 -> 꼬리 파손
        if kt > V.kt + 50 && st.tail != 0 { oD += dt; if oD > 4 { oD = 0; toast("구조 한계 초과 — 꼬리 날개가 떨어져 나갔다", "w"); killTail() } } else { oD = Swift.max(0, oD - dt * 0.5) }
        // 오토파일럿 속도 제한 + 250kt 규정
        let low = y < 3048
        if ap != nil && ap.on != 0 {
            let a = 340.3 - 0.0045 * Swift.min(y, 11000), cap = Swift.min((V.kt - 10) / 1.944, (V.mach - 0.02) * a * sqrt(exp(-y / 8500)))
            var c = Swift.min(cap, y < 3048 && st.landed == nil ? 250 / 1.944 : 1e9); if st.flap > 0 || st.gd > 0.1 { c = 1e9 }
            if ap.spdT > c && ap.appr == 0 { ap.spdT = Swift.max(c, 60) }
        } else if low && kt > 262 && !pr && st.fp < 0.5 && p.y > 152 && n - wA > 45000 { wA = n; toast("고도 10,000ft 아래는 지시 250kt 이하로 비행하세요", "w") }
    }
}
