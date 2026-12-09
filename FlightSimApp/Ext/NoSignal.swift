import Foundation

/* 기체가 파괴(st.dead)되면 PFD 에 NO SIGNAL 표시.
   기존 drawPFD(HUD 계기)·drawPFD3(조종석 3D 계기)를 감싸서, 파괴 상태에서는 원래 그리기 대신 신호 없음 화면을 그린다.
   ?nonosignal 로 끔. */
func nosig(_ g: Canvas2DContext, _ w: Double, _ h: Double) {
    g.save(); g.shadowBlur = 0; g.globalAlpha = 1; g.fillStyle = "#030507"; g.fillRect(0, 0, w, h)
    // 약한 주사선 + 깜빡이는 글자(0.9초 주기)
    g.fillStyle = "rgba(120,150,170,.05)"; var y = 0.0; while y < h { g.fillRect(0, y, w, 1); y += 4 }
    let on = jsMod(performanceNow(), 1800) < 1300; g.textAlign = "center"; g.textBaseline = "middle"
    g.fillStyle = on ? "#9fb4c2" : "#3a4650"; g.font = "600 " + jsNumberString(jsRound(h * 0.13)) + "px system-ui,sans-serif"; g.fillText("-  NO SIGNAL  -", w / 2, h / 2)
    g.fillStyle = "#55626c"; g.font = "500 " + jsNumberString(jsRound(h * 0.055)) + "px system-ui,sans-serif"; g.fillText("PFD DATA LOST", w / 2, h / 2 + h * 0.12); g.restore()
}
func ext55_initNoSignal() {
    if rxT("[?&]nonosignal", Query.search) { return }
    func dead() -> Bool { return st != nil && st.dead != 0 }
    let d0 = drawPFD
    drawPFD = { a, kt, alt, vs, agl, spd in
        if dead() { if let c = gid("pfd") { let g = c.getContext("2d"); g.setTransform(3, 0, 0, 3, 0, 0); nosig(g, 440, 210); return } }
        d0(a, kt, alt, vs, agl, spd)
    }
    let d3 = drawPFD3
    drawPFD3 = { g in
        if dead() { g.setTransform(2, 0, 0, 2, 0, 0); nosig(g, 660, 315); return }
        d3(g)
    }
    // 파괴되면 Flight deck 숫자(SPEED, ALT, V/S, HDG, FUEL)를 ---로
    let h0 = hud
    hud = {
        h0()
        if dead() { for id in ["bSpd", "bAlt", "bVs", "bHdg", "bFu"] { if let e = gid(id) { e.textContent = "---"; e.style["color"] = "#5b6773" } } }
    }
}
