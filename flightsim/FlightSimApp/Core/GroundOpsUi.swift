// 09-loop-groundops-tablet.js (10/?): 모든 연결 해제 + 연료 패널 지상 조업 항목/툴바 버튼
import Foundation

// --- 모든 연결 해제 ---
func disAll() {
    var n = 0
    if let FO = FO { if FO.ph == 5 { FO.ph = 3; FO.t = 0; n = 1 } else if FO.ph < 3 { foAbort("연료 보급을 중단했어요"); n = 1 } }
    if CLN.ph == 5 { CLN.ph = 4; CLN.t = 0; n = 1 }
    if GPS.ph == 0 { gpuClear(); n = 1 } else if GPS.ph == 1 || GPS.ph == 2 { GPS.ph = 3; GPS.t = 0; n = 1 }
    if let SVX = SVX { for q in [SVX.cat, SVX.bag] {
        if q.ph == 1 || q.ph == 3 { q.ph = 2; q.t = 0; n = 1 }
        else if q.ph == 0 { q.ph = -1; q.G?.visible = false; n = 1; if q === SVX.bag { svxHideTrain?() } }
    } }
    if n != 0 { toast("모든 연결 해제 — 연료차 · GPU · 케이터링 · 수하물 철수", "g") } else { toast("분리할 장비가 없어요") }
}

func core09_initGroundOpsUi() {
    let sty = document.createElement("style")
    sty.textContent = [("plug", "M9 3v5M15 3v5M7 8h10v4a5 5 0 01-10 0zM12 17v4"), ("unplug", "M4 4l16 16M9 3v4M15 3v3M7 8h6M17 11v1a5 5 0 01-7 4.5M12 17v4")].map { (k: String, d: String) -> String in
        "[data-ic=\"" + k + "\"]{--m:url(\"data:image/svg+xml," + svgIcon(d) + "\")}" }.joined(separator: "\n")
    document.head.appendChild(sty)
    let q = DOM("fsp"), tb = DOM("tb")
    q.querySelector("b")?.textContent = "연료 · 지상 조업"
    let sg = el("small", "", q), sc = el("small", "", q), st2 = el("small", "", q), b1 = el("button", "", q), b2 = el("button", "", q)
    b1.dataset["ic"] = "plug"; b2.dataset["ic"] = "unplug"; b1.textContent = "GPU 트럭 호출"; b2.textContent = "모든 연결 해제"
    b1.onclick = { _ in snd.initAudio(); gpuCall() }; b2.onclick = { _ in snd.initAudio(); disAll() }
    setInterval({
        if st == nil || !q.classList.contains("o") { return }
        let gs = ["접근 중", "케이블 연결 중", "전원 공급 중 (APU 불필요)", "분리 중", "복귀 중"]
        let fs = ["접근 중", "호스 연결 중", "보급 중", "분리 중", "복귀 중", "연결 유지"]
        let gtxt: String = GPS.ph < 0 ? "없음" : gs[Int(GPS.ph)]
        let ftxt: String = FO != nil ? " · 연료차: " + fs[FO!.ph] : ""
        sg.textContent = "GPU: " + gtxt + ftxt
        let ct: [String] = ["도착 중", "객실 진입", "청소 중", "퇴장", "철수", "연결 유지"]
        sc.textContent = "청소팀: " + (CLN.ph < 0 ? "대기" : ct[Int(CLN.ph)])
        st2.textContent = "오물통 " + jsNumberString(jsRound(TK.w * 100)) + "% · 쓰레기 " + jsNumberString(jsRound(TK.t * 100)) + "% · 급수 " + jsNumberString(jsRound(TK.wa * 100)) + "%"
        b1.textContent = GPS.ph < 0 ? "GPU 트럭 호출" : GPS.ph == 2 ? "GPU 전원 공급 중" : "GPU 작업 중"; b1.disabled = GPS.ph >= 0
        let svBusy = SVX != nil && (SVX!.cat.ph == 3 || SVX!.bag.ph == 3)
        b2.disabled = FO == nil && GPS.ph < 0 && CLN.ph != 5 && !svBusy
    }, 500)
    let b = document.createElement("button"); b.textContent = "연결 해제"; b.dataset["ic"] = "unplug"; b.title = "연료차·GPU 등 모든 연결 해제"; b.onclick = { _ in disAll() }; tb.appendChild(b)
    let g = document.createElement("button"); g.textContent = "GPU"; g.dataset["ic"] = "plug"; g.title = "GPU 전원차 호출 (APU 대신 외부전원)"; g.onclick = { _ in gpuCall() }; tb.appendChild(g)
}
