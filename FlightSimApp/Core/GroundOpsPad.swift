// 09-loop-groundops-tablet.js (11/?): 케이터링 · 수하물 패널 항목 + Flight Pad 앱 지상조업
import Foundation

func core09_initCatBagUi() {
    let SV = SVX!
    let q = DOM("fsp"), tb = DOM("tb")
    let sx = el("small", "", q), b3 = el("button", "", q), b4 = el("button", "", q); b3.textContent = "케이터링 트럭 호출"; b4.textContent = "수하물 차량 호출"
    b3.onclick = { _ in snd.initAudio(); catCall?() }; b4.onclick = { _ in snd.initAudio(); bagCall?() }
    let nm = ["접근 중", "작업 중", "철수 중", "연결 유지", "짐 싣는 중"]
    setInterval({
        if st == nil || !q.classList.contains("o") { return }
        sx.textContent = "케이터링: " + (SV.cat.ph < 0 ? "대기" : nm[SV.cat.ph]) + " · 수하물: " + (SV.bag.ph < 0 ? "대기" : nm[SV.bag.ph])
        b3.disabled = SV.cat.ph >= 0; b4.disabled = SV.bag.ph >= 0
    }, 500)
    let items: [(String, () -> Void, String)] = [("케이터링", { catCall?() }, "케이터링 트럭 호출 (기본료+승객당 요금)"), ("수하물", { bagCall?() }, "수하물 차량 호출 (기본료+승객당 요금)")]
    for (t, f, h) in items { let b = document.createElement("button"); b.textContent = t; b.title = h; b.onclick = { _ in f() }; tb.appendChild(b) }
}

// --- Flight Pad 앱: 지상조업 (연료차 · 터그 · GPU · 청소 · 케이터링 · 수하물) ---
func core09_initGopsPad() {
    let SX = SVX!, nm = ["접근 중", "작업 중", "철수 중", "연결 유지", "짐 싣는 중"]
    let fol = ["접근 중", "호스 연결 중", "보급 중", "분리 중", "복귀 중", "연결 유지"]
    let gpl = ["접근 중", "케이블 연결 중", "전원 공급 중", "분리 중", "복귀 중"]
    let cll = ["도착 중", "객실 진입", "청소 중", "퇴장", "철수", "연결 유지"]
    var lab: [String: () -> String] = [:], on: [String: () -> Bool] = [:], rel: [String: () -> Bool] = [:], btn: [String: () -> String] = [:], off: [String: () -> Bool] = [:]
    lab["fuel"] = { FO != nil ? fol[FO!.ph] : "대기" }
    lab["tug"] = { st.pb != nil ? "푸시백 진행 중" : "대기" }
    lab["gpu"] = { GPS.ph < 0 ? "대기" : gpl[Int(GPS.ph)] }
    lab["cln"] = { CLN.ph < 0 ? "대기" : cll[Int(CLN.ph)] }
    lab["insp"] = { INSP.ph == 0 ? "점검 중" : INSP.ph == 1 ? "완료" : "대기" }
    lab["cat"] = { SX.cat.ph < 0 ? "대기" : nm[SX.cat.ph] }
    lab["bag"] = { SX.bag.ph < 0 ? "대기" : nm[SX.bag.ph] }
    on["insp"] = { INSP.ph >= 0 }; on["fuel"] = { FO != nil }; on["tug"] = { st.pb != nil }; on["gpu"] = { GPS.ph >= 0 }; on["cln"] = { CLN.ph >= 0 }; on["cat"] = { SX.cat.ph >= 0 }; on["bag"] = { SX.bag.ph >= 0 }
    rel["insp"] = { false }; rel["cln"] = { CLN.ph == 5 }; rel["fuel"] = { FO != nil }; rel["gpu"] = { GPS.ph >= 0 && GPS.ph < 3 }; rel["cat"] = { SX.cat.ph == 3 }; rel["bag"] = { SX.bag.ph == 3 }
    btn["insp"] = { INSP.ph < 0 ? "호출" : "점검 중" }
    btn["fuel"] = { FO != nil ? (FO!.ph == 5 ? "연결 해제" : "보급 취소") : "호출" }
    btn["tug"] = { "푸시백 호출" }
    btn["gpu"] = { GPS.ph < 0 ? "호출" : GPS.ph < 3 ? "분리" : "철수 중" }
    btn["cln"] = { CLN.ph < 0 ? "호출" : CLN.ph == 5 ? "연결 해제" : "작업 중" }
    btn["cat"] = { SX.cat.ph < 0 ? "호출" : SX.cat.ph == 3 ? "연결 해제" : "작업 중" }
    btn["bag"] = { SX.bag.ph < 0 ? "호출" : SX.bag.ph == 3 ? "연결 해제" : "작업 중" }
    off["insp"] = { INSP.ph >= 0 }; off["tug"] = { st.pb != nil }; off["gpu"] = { GPS.ph >= 3 }; off["cln"] = { CLN.ph >= 0 && CLN.ph != 5 }
    off["cat"] = { SX.cat.ph >= 0 && SX.cat.ph != 3 }; off["bag"] = { SX.bag.ph >= 0 && SX.bag.ph != 3 }
    let SVS: [(String, String, String)] = [("insp", "🦺 외부 점검", "점검원 2명 · 무료"), ("fuel", "⛽ 연료차", "연료비 + 호출비"), ("gpu", "⚡ GPU 전원", "$80 (대형 $150)"), ("cln", "🧹 청소팀", "$160 (대형 $380) + 승객당 $2.2"), ("cat", "🍽 케이터링", "$140 (대형 $300) + 승객당 $9"), ("bag", "🧳 수하물", "$90 (대형 $220) + 승객당 $5")]
    gopsHtml = {
        if st == nil { return #"<div class="cd">비행 시작 후 사용할 수 있어요.</div>"# }
        let p = P.position
        let z: FZItem? = st.gate != nil ? nil : FZ.first { hypot(p.x - $0.x, p.z - $0.z, 0) < $0.r }
        let loc = st.gate != nil ? "게이트 정지선 안" : z != nil ? "연료 구역" : "호출 불가 — 게이트 정지선이나 연료 구역에 서세요"
        var h = #"<div class="cd"><small>위치</small><b>"# + loc + #"</b><div class="ds">잔액 $"# + toLocale(jsRound(MONEY)) + " · 이번 서비스비 $" + toLocale(jsRound(LED.svc)) + (CFG.free ? " · 자유 비행은 무료" : "") + "</div></div>"
        h += #"<div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:8px">"#
        for (k, n, pr) in SVS {
            _ = on[k]!(); let r = rel[k] != nil && rel[k]!(), d = off[k] != nil && off[k]!()
            h += #"<div class="cd" style="margin:0"><b>"# + n + "</b><small>" + pr + #"</small><div class="stt">"# + lab[k]!() + #"</div><button class="go"# + (r ? " cx" : "") + #"" data-g=""# + k + "\"" + (d ? " disabled" : "") + #" style="margin-top:6px;padding:8px;font-size:13px">"# + btn[k]!() + "</button></div>"
        }
        h += #"</div><div class="cd" style="margin-top:8px"><div class="sr"><span>충전 한도</span><button data-g="fl-">−</button><b>"# + jsNumberString(FLIM) + #"%</b><button data-g="fl+">＋</button></div></div>"#
        h += #"<button class="go cx" data-g="all">모든 연결 해제</button><div class="nt">호출은 게이트 정지선 안이나 연료 구역에서 가능하고, 케이터링·수하물·연료차·GPU는 연결 해제를 누를 때까지 붙어 있어요.</div>"#
        h += #"<button class="go" data-g="tug""# + (st.pb != nil ? " disabled" : "") + #" style="margin-top:22px;padding:12px;background:linear-gradient(#c62828,#7f1d1d);border-color:#ff5a4a">🚜 터그차 호출 (푸시백) · $150 (대형 $350)</button><div class="nt">"# + lab["tug"]!() + " · 실수로 누르지 않게 맨 아래에 따로 뒀어요</div>"
        return h
    }
    func flSet(_ d: Double) {
        FLIM = Swift.max(10, Swift.min(100, FLIM + d)); LS.set("sim_flim", jsNumberString(FLIM))
        if let fo = FO, fo.ph < 3 { fo.tg = Swift.max(st.fuel, FMAX * FLIM / 100) }
    }
    var act: [String: () -> Void] = [:]
    act["insp"] = { inspCall() }; act["fuel"] = { fsCall() }; act["tug"] = { pbReq() }
    act["gpu"] = { if GPS.ph < 0 { gpuCall() } else if GPS.ph == 0 { gpuClear() } else if GPS.ph < 3 { GPS.ph = 3; GPS.t = 0; toast("GPU 분리", "g") } }
    act["cln"] = {
        if CLN.ph == 5 { CLN.ph = 4; CLN.t = 0; toast("청소팀 철수", "g"); return }
        if CLN.ph >= 0 { return }
        if st == nil || st.gate == nil { toast("게이트 정지선 안에서만 청소팀을 부를 수 있어요", "w"); return }
        if st.bd > 0 || st.pb != nil { toast("승객 탑승/하차·푸시백이 끝난 뒤에 불러요", "w"); return }
        svcStart?(100, st.gate!.i)
    }
    act["cat"] = { let q = SX.cat; if q.ph == 3 { q.ph = 2; q.t = 0; toast("케이터링 철수", "g") } else { catCall?() } }
    act["bag"] = { let q = SX.bag; if q.ph == 3 { q.ph = 2; q.t = 0; toast("수하물 차량 철수", "g") } else { bagCall?() } }
    act["all"] = { disAll() }; act["fl-"] = { flSet(-10) }; act["fl+"] = { flSet(10) }
    DOM("tab").addEventListener("click") { e in
        guard let b = e.target?.closest("[data-g]"), !b.disabled else { return }
        snd.initAudio(); if let g = b.dataset["g"], let f = act[g] { f() } else { toast("지금은 사용할 수 없어요", "w") }
        _ = setTimeout({ tabRender() }, 60)
    }
    setInterval({ if TAB.open != 0 && TAB.pg == "gops" { tabRender() } }, 500)
}
