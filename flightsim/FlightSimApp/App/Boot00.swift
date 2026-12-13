// js/00-boot.js: 맵 크기 선택(첫 실행) / 오류 표시
// - Node.prototype.textContent 가드(같은 텍스트면 다시 쓰지 않음)는 브라우저 DOM 최적화였고, mini-DOM(El)의 textContent 세터가 같은 값이면 건너뛴다.
// - addEventListener('error') / console.error 가로채기는 네이티브에서 showErr 를 직접 호출하는 `reportConsoleError` 로 대응.
import Foundation

/// 첫 실행에서 맵 크기를 물어야 하는지 (원본: localStorage sim_map 도 없고 ?size=s|m|l 도 없을 때)
func boot00_needsMapChoice() -> Bool {
    #if !os(macOS)
    // iOS/iPadOS 는 앱을 스스로 다시 실행할 수 없어(선택 즉시 종료됨) 첫 실행의 맵 선택 오버레이가 부팅을 막는다.
    // 가벼운 소형 맵으로 바로 시작하고, 크기는 메뉴의 "맵 크기"에서 바꿀 수 있다
    if (LS.get("sim_map") ?? "").isEmpty { LS.set("sim_map", "s") }
    #endif
    let v = LS.get("sim_map")
    if v != nil && !v!.isEmpty { return false }
    return Query.match("[?&]size=[sml]") == nil
}
/// 맵 크기 선택 오버레이 (원본 DOM 구조 그대로). 선택하면 sim_map 저장 후 ?size=k 로 다시 시작
func boot00_mapChooser() -> El {
    let o = document.createElement("div")
    o.style.cssText = "position:fixed;inset:0;z-index:99999;display:flex;align-items:center;justify-content:center;background:#07121f;color:#fff;font-family:system-ui,sans-serif;padding:16px"
    let sdm = Query.match("[?&]seed=(\\d+)"); let sd: String? = sdm != nil && sdm!.count > 1 ? sdm![1] : nil
    let opts: [[String]] = [["s", "소형", "가볍고 빠름 · 기존 크기"], ["m", "중형", "가로·세로 1.35배"], ["l", "대형 (증설)", "가로·세로 1.7배 · 권장"]]
    var btns = ""
    for q in opts {
        btns += "<button data-k=\"" + q[0] + "\" style=\"display:block;width:100%;margin:8px 0;padding:14px;border-radius:12px;border:1px solid #2b5b86;background:#0e2a45;color:#fff;font-size:16px;cursor:pointer\"><b>" + q[1] + "</b><br><span style=\"opacity:.7;font-size:12px\">" + q[2] + "</span></button>"
    }
    o.innerHTML = "<div style=\"max-width:420px;width:100%;text-align:center\"><div style=\"font-size:22px;font-weight:700;margin-bottom:6px\">맵 크기 선택</div><div style=\"opacity:.7;font-size:13px;margin-bottom:18px\">처음 한 번만 묻습니다. 나중에 메인 메뉴에서 바꿀 수 있어요.</div>" + btns + "</div>"
    o.onclick = { e in
        guard let b = e.target?.closest("button") else { return }; let k = b.dataset["k"] ?? ""
        LS.set("sim_map", k)
        let q = (sd != nil ? "?seed=" + sd! + "&" : "?") + "size=" + k
        AppLifecycle.setSearch(q)
    }
    document.documentElement.appendChild(o); return o
}
func showErr(_ m: String) {
    var d = document.getElementById("err")
    if d == nil {
        let e = document.createElement("div"); e.id = "err"
        e.style.cssText = "position:fixed;left:8px;right:8px;top:40%;z-index:30;background:#5a1812;color:#fff;padding:8px;font:12px monospace;user-select:text"
        e.onclick = { _ in e.remove() }; document.body.appendChild(e); d = e
    }
    d!.textContent = d!.textContent + m + " | "
}
/// console.error 가로채기: 원본은 첫 300자를 오류 배너로 표시
func reportConsoleError(_ items: [Any]) {
    let s = items.map { "\($0)" }.joined(separator: " ")
    print("[ERROR]", s); showErr(String(s.prefix(300)))
}
