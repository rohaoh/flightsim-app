// js/ext/76-paxdiversion.js : 승객을 태운 채 다른 공항에 내렸을 때
/* ===== 승객을 태운 채 다른 공항에 내렸을 때 =====
 core 는 승객 하차를 '목적지 공항의 도착 게이트'에서만 처리한다. 승객을 태운 채 비상 착륙·회항·대체 공항 착륙을 하면
 승객이 영원히 내리지 못하고, 목적지 변경(N 버튼)도 예약(비행 예약)도 '승객 탑승 중'으로 막혀 게임이 막혔다.
 - 승객이 타 있고, 지상에서 목적지가 아닌 공항의 게이트에 접현해 3초(탑승교가 있으면 연결 완료 후) 지나면
   그 공항을 새 목적지로 바꾸고, 평소와 같은 하차 절차(진행 막대·정산)가 이어진다.
 - 운임은 평소 공식(출발지→새 목적지 거리)대로 계산된다. 단 출발 공항으로 되돌아온 경우(회항)는 운임·게이트료·서비스료 없이 잔액을 그대로 둔다
   (같은 공항을 오가며 돈을 버는 것을 막는다).
 추가 1) 도착 게이트 변경: 승객이 타 있으면 '도착 게이트 변경' 버튼이 아무 일도 하지 않았다(목적지 게이트가 처음에 정해져 저장되기 때문).
        → 승객이 타 있어도 누를 때마다 목적지 공항의 다음 게이트로 바뀌고 예약(탑승권)의 도착 게이트도 같이 바뀐다.
 추가 2) 승객을 모두 내려 준 뒤 '다시 시작 → 공중'을 누르면 곧바로 새 승객이 타 있었다 → 하차를 마친 직후의 공중 재시작은 승객 0명으로 시작한다
        (새 승객은 예약·탑승 절차로 태운다. 추락·미하차 상태에서의 재시작은 예전처럼 승객이 탄 채 시작).
 `?nopaxdiv` 로 끈다. */
import Foundation

final class DivertInfo { var home: Bool; var money: Double; init(_ h: Bool, _ m: Double) { home = h; money = m } }
private var paxDone = 0.0   // window.__paxDone

func ext76_initPaxDiversion() {
    if rxT("[?&]nopaxdiv", Query.search) { return }
    let m0 = misHook; var t = 0.0; var pst: FlightState? = nil
    misHook = { dt in
        if st == nil || st.dead || st.ej || CFG.free { m0(dt); return }
        if pst !== st { pst = st; t = 0 }
        let g = st.gate
        if st.pax > 0 && !st.air && g != nil && g!.i != st.tgt && st.pb == nil && st.divert == nil && (g!.cur >= 0.98) {
            t += dt
            if t > 3 {
                t = 0; let home = g!.i == (st.dep ?? CFG.dep)
                st.divert = DivertInfo(home, MONEY); st.tgt = g!.i; st.tg = g; routeSet()
                toast((home ? "출발 공항으로 회항" : "대체 공항 도착") + " — 이 게이트에서 승객이 하차합니다" + (home ? " (운임 없음)" : ""), "g")
            }
        } else { t = 0 }
        let had = st.pax; m0(dt)
        if had > 0 && st.pax == 0 && !st.air { paxDone = 1 } else if st.pax > 0 { paxDone = 0 }
        if st.divert != nil && had > 0 && st.pax == 0 { let d = st.divert!; st.divert = nil; if d.home { MONEY = d.money; sv() } }
    }
    // 도착 게이트 변경 (승객이 타 있을 때)
    document.addEventListener("click", capture: true) { e in
        guard let b = e.target?.closest("#L button"), rxTest("^도착 게이트 변경", b.textContent.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }
        if st == nil || !(st.pax > 0) || CFG.free { return }
        e.stopImmediatePropagation(); e.preventDefault()
        let L = GS.filter { $0.i == st.tgt }; if L.isEmpty { return }
        CFG.dgate = Double((Int(CFG.dgate) + 1) % 99); let g = L[Int(CFG.dgate) % L.count]
        st.tg = g; if BK != nil { BK!.tgg = g }
        toast("도착 게이트 " + g.n, "g")
    }
    // 하차를 마친 직후의 '공중' 재시작은 승객 없이
    let r0 = resetHook
    resetHook = { air in
        let done = paxDone; r0(air)
        if air && done != 0 && st != nil && !CFG.free { st.pax = 0; st.bd = 0; st.bok = 0; st.tg = nil; paxDone = 0 }
    }
}
