// js/ext/74b-autobrake.js : 오토브레이크 + 자동 지상 스포일러
/* ===== 오토브레이크 + 자동 지상 스포일러 =====
 Q 키(또는 화면 오른쪽 아래 표시 클릭)로 OFF -> 1 -> 2 -> 3 -> MAX 순환. 지상(활주로·유도로)에서만 바꿀 수 있고 착륙 전에 미리 걸어 둔다.
 - 접지 후(스로틀 아이들, 바퀴가 땅에 닿음) 스포일러를 자동으로 최대로 펴고, 목표 감속도(1: 1.6 / 2: 2.6 / 3: 3.6 m/s^2, MAX: 최대)를 유지하도록 브레이크를 자동으로 밟는다.
 - 조종사가 브레이크(B)를 누르거나 스로틀을 올리면(역추진 제외 50% 이상) 해제. 속도가 3m/s 아래로 내려가면 정지 후 해제.
 `?noautobrake` 로 끈다. */
import Foundation

func ext74b_initAutoBrake() {
    if rxT("[?&]noautobrake", Query.search) { return }
    let LV = ["OFF", "1", "2", "3", "MAX"], TG = [0, 1.6, 2.6, 3.6, 99.0]
    var lv = 0, act = 0; var pst: FlightState? = nil; var sp0 = 0.0, dec = 0.0
    let el = document.createElement("div"); el.style.cssText = "position:fixed;right:12px;bottom:56px;z-index:30;padding:3px 9px;border-radius:6px;font:600 12px system-ui;background:rgba(10,20,30,.65);color:#9fb3c8;border:1px solid rgba(255,255,255,.18);cursor:pointer;display:none;user-select:none"
    document.body.appendChild(el)
    func ui() {
        let m = inMenu != 0
        el.style["display"] = !m && st != nil && !st.dead ? "block" : "none"; el.textContent = "AUTO BRK " + LV[lv] + (act != 0 ? " *" : "")
        el.style["color"] = act != 0 ? "#3ddc84" : lv != 0 ? "#ffd24a" : "#9fb3c8"
    }
    func cyc() {
        if st == nil || st.dead { return }
        if st.air && st.gd < 0.5 { toast("오토브레이크는 착륙 전에 설정해요", "w"); return }
        lv = (lv + 1) % 5; act = 0; toast("오토브레이크 " + LV[lv]); ui()
    }
    el.onclick = { _ in cyc() }
    addEventListener("keydown") { e in if e.code == "KeyQ" && !e.repeat_ && !e.ctrlKey && !e.metaKey && !e.altKey && !rxTest("INPUT|TEXTAREA|SELECT", e.target?.tagName ?? "") { cyc() } }
    let s0 = step
    let b0 = brkHook
    brkHook = { if act != 0 || lv != 0 { lv = 0; act = 0; ui() }; b0() }
    step = { dt in
        s0(dt)
        if st == nil || st.dead { return }
        if st !== pst { pst = st; lv = 0; act = 0; dec = 0 }
        let on = !st.air && st.gd > 0.5, sp = hypot(st.v.x, st.v.z, 0)
        if !on { if st.air && act != 0 { act = 0 }; sp0 = sp; dec = 0; ui(); return }
        if lv != 0 && act == 0 && st.landed != nil && sp > 12 && st.thr < 0.3 { act = 1 } // 접지 판정: 착륙 기록이 생기고 아이들
        if act != 0 {
            let th = st.thr
            if sp < 3 || (th > 0.5 && st.rev == 0) { if th > 0.5 { st.brake = 0 }; act = 0; lv = 0; ui(); return }
            st.spl = 3
            dec += ((sp0 - sp) / Swift.max(dt, 0.001) - dec) * Swift.min(1, dt * 3)
            if lv == 4 { st.brake = 1 } else {
                let want = TG[lv]
                if dec < want - 0.25 { st.brake = 1 } else if dec > want + 0.25 { st.brake = 0 }
            }
        }
        sp0 = sp; ui()
    }
    _ = setInterval({ ui() }, 500)
}
