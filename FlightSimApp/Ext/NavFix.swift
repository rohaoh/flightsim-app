import Foundation

// ext/88-navfix.js: 맵 크기 변경·새 시드 — 주소 쿼리로 이동하지 않고 같은 주소를 다시 불러옴
/* ===== 맵 크기 변경·새 시드: 주소 쿼리(?seed=&size=)로 이동하지 않고 같은 주소를 다시 불러옴 =====
 - 일부 호스팅에서 쿼리가 붙은 요청이 페이지 대신 파일 다운로드(documents.txt 등)로 응답하는 문제 회피.
 - 값은 sessionStorage 'sim_nav' 에 담아 두고, 다시 열 때 index.html 앞부분(navRestore)이 history.replaceState 로
   쿼리를 주소에만 붙여(요청 없음) 기존 코드가 그대로 읽게 한 뒤, 다 읽고 나면 주소에서 다시 뺀다. */

/// window.__navQ (navRestore 가 sessionStorage sim_nav 를 읽어 두는 값)
var __navQ: String? = nil

enum NAVFIX {
    static func go(_ q: String) {
        SS.set("sim_nav", q)   // sessionStorage.setItem — 실패(예외) 경로는 네이티브 SS 에 없음
        // history.replaceState(null,'',location.pathname+location.hash) : 주소 표시줄이 없으므로 대응 없음
        AppLifecycle.reload()
    }
}

func ext88nav_initNavFix() {
    if let sel = document.getElementById("mMap") {
        sel.onchange = { _ in LS.set("sim_map", sel.value); NAVFIX.go("?seed=" + jsNumberString(SEED) + "&size=" + sel.value) }
    }
    if let tbr = document.getElementById("tbr") {
        tbr.onclick = { _ in NAVFIX.go("?seed=" + String(Int(random() * 1e9) + 1) + "&size=" + MAPKEY) }
    }
    // 다시 연 뒤: 쿼리를 다 읽었으면 주소에서 제거(새로고침해도 쿼리 요청이 안 가게)
    addEventListener("sim-ready") { _ in
        if __navQ != nil { /* history.replaceState(null,'',location.pathname+location.hash) : 대응 없음 */ }
    }
}
