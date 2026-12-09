// js/ext/73-layout.js : 화면 배치 개선
/* ===== 화면 배치 개선 =====
 1) 조종석 버튼 막대(#ckb: 기어·플랩·AP 등)가 비행 계기판 위에 떠서 화면 가운데를 가리고 왼쪽 카드와 겹쳤다.
    → 계기판(왼쪽)과 스로틀·플랩·기어(오른쪽) 사이의 빈 바닥 중앙에 놓는다(너비는 그 사이에 맞춤, 넘치면 옆으로 밀기).
    계기판이 넓어진 모드(PFD만, 조종석 시점 등)나 좁은 화면(760px 미만)에서는 기존 위치를 그대로 쓴다.
 2) 왼쪽 위 '조종' 카드는 4×2 아이콘 격자라 세로 공간을 차지했다 → 한 줄 10칸(900px 이상, 좁으면 5칸 2줄)으로 펼친다(좁으면 알아서 줄바꿈).
 3) '비행 설정' 카드(공항·링·시작 버튼)는 지상 대기 때만 필요하다 → 이륙하거나 25kt 이상으로 움직이면 한 번 접는다(다시 펼치면 그대로 유지).
 `?nolayout` 로 끈다. */
import Foundation

func ext73_initLayout() {
    if rxT("[?&]nolayout", Query.search) { return }
    let css = document.createElement("style")
    css.textContent = """
body.ckside #ckb{left:var(--ckl,320px);right:var(--ckr,290px);transform:none;width:auto;bottom:calc(var(--sb,0px) + 6px)}
body #L details.ctlg .g{grid-template-columns:repeat(5,32px)!important;min-width:0!important;max-width:none!important}
@media(min-width:900px){body #L details.ctlg .g{grid-template-columns:repeat(10,32px)!important}}
"""
    document.head.appendChild(css)
    let ck = document.getElementById("cockpit"), thr = document.getElementById("thr"), kb = document.getElementById("ckb")
    func layout() {
        guard let ck = ck, let kb = kb else { return }
        let wide = innerWidth >= 760; var on = false
        if wide && getComputedStyle(kb).display != "none" && getComputedStyle(ck).display != "none" {
            let r = ck.getBoundingClientRect(); let t: DRect? = (thr != nil && getComputedStyle(thr!).display != "none") ? thr!.getBoundingClientRect() : nil
            if r.width > 0 && r.width <= 340 && r.left < innerWidth / 2 && r.bottom > innerHeight - 40 {
                let l = jsRound(r.right + 8), rr = (t != nil && t!.width > 0 && t!.left > innerWidth / 2) ? jsRound(innerWidth - t!.left + 8) : 8
                if innerWidth - l - rr >= 320 { on = true; let b = document.body.style; b.setProperty("--ckl", jsNumberString(l) + "px"); b.setProperty("--ckr", jsNumberString(rr) + "px") }
            }
        }
        _ = document.body.classList.toggle("ckside", on)
    }
    var pst: FlightState? = nil; var autoDone: FlightState? = nil   // st._lAuto 대응
    func autoFold() {
        if st == nil || (st === pst && autoDone === st) { return }; if st !== pst { pst = st }
        if st.dead || !(st.air || st.ias * 1.944 > 25) { return }
        autoDone = st
        for d in document.querySelectorAll("#L details") { if let s = d.querySelector("summary"), rxTest("비행 설정", s.textContent) { d.open = false } }
    }
    _ = setInterval({ layout(); autoFold() }, 400)
    addEventListener("resize") { _ in layout() }
}
