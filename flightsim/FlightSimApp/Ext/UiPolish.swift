// js/ext/72-uipolish.js : UI 다듬기
/* ===== UI 다듬기 =====
 - 좌측 '비행 설정' 카드: 긴 이름의 시작 버튼('이 설정으로 시작 (활주로)' 등)과 '자유 비행'이 2열 칸에서 세 줄로 접혀 지저분했다.
   → 이 버튼들만 한 줄 전체 폭을 쓰게 한다(글자·기능 그대로).
 `?nouipolish` 로 끈다. */
import Foundation

func ext72_initUiPolish() {
    if rxT("[?&]nouipolish", Query.search) { return }
    guard let L = document.getElementById("L") else { return }
    func fix() {
        for b in L.querySelectorAll(".g button") {
            let t = b.textContent.trimmingCharacters(in: .whitespacesAndNewlines)
            if rxTest("^(이 설정으로 시작|자유 비행|도착 게이트 변경)", t) && b.style["grid-column"] != "1 / -1" { b.style["grid-column"] = "1 / -1" }
        }
    }
    fix(); L.observeSubtree { fix() }
}
