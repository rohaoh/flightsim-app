// 09-loop-groundops-tablet.js (1/?): 시점 초기화 버튼, 쉬운 조작, 가이드, 연료 보급 패널
import Foundation

var fsUi: (() -> Void)? = nil

func core09_initButtons() {
    /* ===================== 루프 ===================== */
    do {
        let rb = document.createElement("button"); rb.textContent = "⌖ 시점 초기화"; rb.title = "시점을 정면으로 되돌리기"; rb.style.cssText = "position:fixed;right:12px;top:calc(var(--st,0px) + 96px);z-index:9;padding:8px 12px;border-radius:8px;border:1px solid #4c7186;background:rgba(10,22,32,.88);color:#cfe9f7;font:700 13px system-ui;display:none;touch-action:manipulation"
        rb.onclick = { _ in LK.y = 0; LK.p = 0; LK.t = performanceNow(); ZM.f = 1 }; document.body.appendChild(rb)
        setInterval({ rb.style["display"] = (cm == 1 && inMenu == 0 && loading == 0 && !st.dead && (abs(LK.y) > 0.01 || abs(LK.p) > 0.01 || ZM.f != 1)) ? "block" : "none" }, 200)
    }
    do {
        let eb = document.createElement("button"); eb.className = "ez keep"; eb.textContent = "쉬운 조작"; eb.title = "콕핏 안에서 모든 조작 (안내 숨김 · 내비/목표만 표시)"
        func set(_ on: Bool) {
            _ = document.body.classList.toggle("easy", on); _ = eb.classList.toggle("on", on); LS.set("ez", on ? "1" : "")
            if on { if fc != 0 { fcT() }; cm = 1; LK.y = 0; LK.p = 0; ZM.f = 1 }
        }
        eb.onclick = { _ in set(!document.body.classList.contains("easy")) }; _ = DOM("tb").insertBefore(eb, DOM("tbe"))
        setInterval({ if document.body.classList.contains("easy") && cm != 1 && fc == 0 && inMenu == 0 { cm = 1 } }, 250)
        if LS.get("ez") == "1" { setTimeout({ set(true) }, 600) }
    }
    do {
        let gb = document.createElement("button"); gb.className = "ez keep"; gb.textContent = "가이드"; gb.title = "전원·엔진 시동 순서를 하이라이트로 안내"
        let bn = document.createElement("div"); bn.style.cssText = "position:fixed;left:50%;transform:translateX(-50%);top:calc(var(--st,0px) + 56px);z-index:12;padding:8px 14px;border-radius:10px;background:rgba(10,22,32,.93);border:1px solid #ffe14a;color:#fff6c2;font:700 14px/1.35 system-ui;display:none;text-align:center;max-width:92vw"; document.body.appendChild(bn)
        let OV = "오버헤드(고개를 위로)"
        struct GStep { var t: () -> String; var w: String; var h: String; var ok: () -> Bool }
        let GD: [GStep] = [
            GStep(t: { "BAT 1 켜기" }, w: OV + " ELEC", h: "오버헤드: BAT 1$", ok: { APU.b1 != 0 }),
            GStep(t: { "BAT 2 켜기" }, w: OV + " ELEC", h: "오버헤드: BAT 2$", ok: { APU.b2 != 0 }),
            GStep(t: { "APU MASTER 켜기" }, w: OV + " APU", h: "오버헤드: APU MASTER", ok: { APU.am != 0 }),
            GStep(t: { "APU START 누르기" }, w: OV + " APU", h: "오버헤드: APU START", ok: { APU.as != 0 || APU.n > 0 }),
            GStep(t: { "APU 시동 중… " + jsNumberString(jsRound(APU.n * 100)) + "% (AVAIL 점등까지 대기)" }, w: "", h: "^$", ok: { APU.n >= 1 }),
            GStep(t: { "APU BLEED 켜기" }, w: OV + " APU", h: "오버헤드: APU BLEED", ok: { APU.bl != 0 }),
            GStep(t: { "엔진 1 시동" }, w: "오버헤드 ENG 또는 중앙 페데스탈 스위치", h: "^엔진 1 시동|오버헤드: ENG 1$", ok: { st.cut[0] == 0 }),
            GStep(t: { "엔진 2 시동" }, w: "오버헤드 ENG 또는 중앙 페데스탈 스위치", h: "^엔진 2 시동|오버헤드: ENG 2$", ok: { ENBK[1] == 0 || st.cut[1] == 0 }),
            GStep(t: { "APU MASTER 끄기 (선택, 엔진은 계속 가동)" }, w: OV + " APU", h: "오버헤드: APU MASTER", ok: { APU.am == 0 }),
            GStep(t: { "파킹 브레이크 해제 (ABRK)" }, w: "정면 하단 패널", h: "^ABRK$", ok: { st.brake == 0 })]
        var on = 0, gi = 0, done = 0
        func clr() { if let c = CK, let hs = c.hs { hs.forEach { $0.gd = 0 } } }
        func off() { on = 0; bn.style["display"] = "none"; gb.classList.remove("on"); clr() }
        gb.onclick = { _ in if on != 0 { off(); return }; on = 1; gi = 0; done = 0; gb.classList.add("on"); if fc != 0 { fcT() }; cm = 1 }
        _ = DOM("tb").insertBefore(gb, DOM("tbe"))
        setInterval({
            if on == 0 || st == nil { return }
            while gi < GD.count && GD[gi].ok() { gi += 1 }
            if gi >= GD.count { clr(); bn.style["display"] = "block"; bn.textContent = "✔ 시동 완료 — 스로틀을 밀어 이륙하세요"; if done == 0 { done = 1; setTimeout({ off() }, 4500) }; return }
            let g = GD[gi]; if let c = CK, let hs = c.hs { hs.forEach { $0.gd = reTest(g.h, $0.label) ? 1 : 0 } }
            bn.style["display"] = "block"; bn.innerHTML = String(gi + 1) + "/" + String(GD.count) + " · " + g.t() + (!g.w.isEmpty ? "<br><small style=\"font-weight:500;color:#ffe9a0\">" + g.w + (cm != 1 ? " · 조종석 시점으로 전환하세요" : "") + "</small>" : "")
        }, 150)
    }
    do {
        let css = document.createElement("style"); css.textContent = "#fsp{display:none;position:fixed;left:calc(var(--sl,0px) + 8px);bottom:calc(var(--sb,0px) + 130px);z-index:8;width:232px;padding:10px;background:rgba(8,15,22,.9);border:1px solid var(--ln);border-radius:12px;gap:6px;flex-direction:column;font-size:12px;color:#fff}#fsp.o{display:flex}#fsp b{font-size:13px}#fsp small{opacity:.85;line-height:1.5}#fsp input{width:100%}#fsp button{justify-content:center}"; document.head.appendChild(css)
        let q = el("div", "", document.body); q.id = "fsp"; q.addEventListener("pointerdown") { e in e.stopPropagation() }; el("b", "", q).textContent = "연료 보급"
        let sA = el("small", "", q), lb = el("small", "", q), r = el("input", "", q); r.type = "range"; r.setAttribute("min", "10"); r.setAttribute("max", "100"); r.setAttribute("step", "5"); r.value = jsNumberString(FLIM); let sE = el("small", "", q), bt = el("button", "", q); bt.dataset["ic"] = "fuel"
        let upd: () -> Void = {
            if st == nil || P == nil || !q.classList.contains("o") { return }
            let p = P.position, z = FZ.first { hypot(p.x - $0.x, p.z - $0.z, 0) < $0.r }, gate = st.gate, i = FO != nil ? FO!.i : gate != nil ? gate!.i : z != nil ? z!.i : apIx(p.x, p.z), tg = FMAX * FLIM / 100, need = Swift.max(0, tg - st.fuel), pr = fuelP(i), ph = ["정렬·이동 중", "호스 연결 중", "보급 중", "호스 분리 중", "연료차 복귀 중", "연결 유지 중"]
            sA.textContent = "연료 " + toLocale(jsRound(st.fuel)) + " / " + toLocale(FMAX) + " kg (" + jsNumberString(jsRound(st.fuel / FMAX * 100)) + "%)" + (FO != nil ? " · " + ph[FO!.ph] : ""); lb.textContent = "충전 한도 " + jsNumberString(FLIM) + "% (" + toLocale(jsRound(tg)) + " kg)"
            let gm = FO != nil ? FO!.mode == "gate" : gate != nil
            sE.textContent = CFG.free ? "자유 비행은 무료" : "예상 연료비 $" + toLocale(jsRound(need * pr)) + (gm ? " + 서비스비 $" + toLocale(FSV_BASE(apD(i)) + jsRound(need * FSV_KG)) + " (연료차 호출비 포함)" : " (연료 구역은 서비스비 없음)")
            bt.textContent = FO != nil ? (FO!.ph == 5 ? "모든 연결 해제" : "보급 취소") : gate != nil ? "연료차 호출" : z != nil ? "보급 시작" : "게이트 · 연료 구역에서 사용"; bt.disabled = FO == nil && gate == nil && z == nil
        }
        fsUi = upd
        r.oninput = { _ in FLIM = Double(r.value) ?? 0; LS.set("sim_flim", jsNumberString(FLIM)); if let fo = FO, fo.ph < 3 { fo.tg = Swift.max(st.fuel, FMAX * FLIM / 100) }; upd() }; r.onchange = { _ in r.blur() }; bt.onclick = { _ in snd.initAudio(); fsCall(); upd() }
        fspT = { _ = q.classList.toggle("o"); upd() }; setInterval(upd, 500)
        let b = document.createElement("button"); b.textContent = "연료"; b.dataset["ic"] = "fuel"; b.title = "연료 보급 · 충전 한도 · 연료차 호출"; b.onclick = { _ in fspT?() }; DOM("tb").appendChild(b)
    }
}
