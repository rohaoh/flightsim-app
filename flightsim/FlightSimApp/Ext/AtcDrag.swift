// js/ext/75-atcdrag.js : ATC 창 이동
/* ===== ATC 창 이동 =====
 ATC 창(#atcP)은 오른쪽 위에 고정돼 있어 다른 패널·지도를 가렸다.
 - 머리줄(ATC 글자 부분)을 끌어서 원하는 곳으로 옮긴다(마우스·터치). 위치는 저장되어 다음 실행에도 유지된다.
 - 5픽셀 이상 움직였을 때만 이동으로 보고, 그때는 접기/펼치기가 눌리지 않는다. 그냥 누르면 예전처럼 접기/펼치기.
 - 머리줄을 두 번 누르면(더블클릭) 원래 위치로 돌아간다. 화면 크기가 바뀌면 화면 밖으로 나가지 않게 보정한다.
 `?noatcdrag` 로 끈다. */
import Foundation

func ext75_initAtcDrag() {
    if rxT("[?&]noatcdrag", Query.search) { return }
    guard let P = document.getElementById("atcP"), let H = document.getElementById("atcH") else { return }
    let KEY = "sim_atcpos"; var pos: (x: Double, y: Double)? = nil
    if let o = jsonParse(lsG(KEY) ?? "null") as? [String: Any], let x = (o["x"] as? NSNumber)?.doubleValue, let y = (o["y"] as? NSNumber)?.doubleValue { pos = (x, y) }
    H.style["touch-action"] = "none"; H.title = "끌어서 이동 · 두 번 누르면 원위치"
    func clampPos() {
        guard var p = pos else { return }
        let w = P.offsetWidth != 0 ? P.offsetWidth : 252
        p.x = Swift.max(-w + 60, Swift.min(innerWidth - 60, p.x)); p.y = Swift.max(0, Swift.min(innerHeight - 40, p.y)); pos = p
    }
    func apply() {
        guard pos != nil else { P.style.removeProperty("left"); P.style.removeProperty("top"); P.style.removeProperty("right"); return }
        clampPos(); let p = pos!
        P.style.setProperty("left", jsNumberString(p.x) + "px", "important"); P.style.setProperty("top", jsNumberString(p.y) + "px", "important"); P.style.setProperty("right", "auto", "important")
    }
    func save() { if let p = pos { lsS(KEY, jsonStringify(["x": p.x, "y": p.y])) } else { LS.remove(KEY) } }
    apply(); addEventListener("resize") { _ in apply() }
    var drag: (id: Int, ox: Double, oy: Double, sx: Double, sy: Double)? = nil; var moved = false
    H.addEventListener("pointerdown") { e in
        if e.button > 0 || e.target?.closest("button") != nil { return }
        let r = P.getBoundingClientRect()
        drag = (e.pointerId, e.clientX - r.left, e.clientY - r.top, e.clientX, e.clientY); moved = false; H.setPointerCapture(e.pointerId)
    }
    H.addEventListener("pointermove") { e in
        guard let d = drag, e.pointerId == d.id else { return }
        if !moved && hypot(e.clientX - d.sx, e.clientY - d.sy, 0) < 5 { return }
        moved = true; e.preventDefault()
        pos = (e.clientX - d.ox, e.clientY - d.oy); apply()
    }
    let end: (Ev) -> Void = { e in
        guard let d = drag, e.pointerId == d.id else { return }
        drag = nil; if moved { save(); _ = setTimeout({ moved = false }, 0) }
    }
    H.addEventListener("pointerup", end); H.addEventListener("pointercancel", end)
    // 끌고 난 뒤의 click 은 접기/펼치기로 가지 않게 막는다
    H.addEventListener("click", capture: true) { e in if moved { e.stopImmediatePropagation(); e.preventDefault() } }
    H.addEventListener("dblclick") { e in if e.target?.closest("button") != nil { return }; pos = nil; apply(); save() }
}
