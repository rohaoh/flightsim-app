// js/ext/66-silentnotice.js : iPad/iPhone 무음 모드 안내
/* ===== iPad/iPhone 무음 모드 안내 =====
 iOS 는 무음 모드(제어 센터의 벨 모양)가 켜져 있으면 시스템 음성(관제·경고 콜아웃)이 나오지 않는다.
 (엔진 소리 같은 WebAudio 는 재생 세션 설정으로 나와서 헷갈리기 쉽다.) 웹에서는 무음 모드를 감지할 수 없으므로
 iOS 에서 게임을 시작할 때 안내를 한 번 띄운다. '다시 보지 않기'를 누르면 이후 숨긴다. `?nosilentnotice` 로 끈다. */
import Foundation

struct SILENTNOTICET { var show: () -> Void }
var SILENTNOTICE: SILENTNOTICET? = nil

func ext66_initSilentNotice() {
    if rxT("[?&]nosilentnotice", Query.search) { return }
    #if os(iOS)
    if lsG("sim_nosilent") == "1" { return }
    let css = document.createElement("style"); css.textContent = "#snBox{position:fixed;left:50%;top:max(70px,calc(env(safe-area-inset-top) + 62px));transform:translateX(-50%);z-index:10040;width:min(460px,92vw);padding:14px 16px;border-radius:16px;background:linear-gradient(180deg,#10283a,#0b1b29);border:1px solid #ffb02099;color:#e6f6ff;font:14px/1.5 system-ui,-apple-system,sans-serif;box-shadow:0 12px 40px #000a}#snBox b{display:block;color:#ffcf66;font-size:15px;margin-bottom:3px}#snBox p{margin:0 0 10px;color:#cfe6f5}#snBox div{display:flex;gap:8px;justify-content:flex-end}#snBox button{padding:9px 14px;border-radius:10px;border:1px solid #2c4a60;background:#10263a;color:#e6f6ff;font:600 13px system-ui;cursor:pointer}#snBox button.p{background:linear-gradient(180deg,#2fa9ee,#1a79b4);border-color:#2fa9ee;color:#fff}"
    document.head.appendChild(css)
    var shown = false
    func show() {
        if shown { return }; shown = true; let b = document.createElement("div"); b.id = "snBox"; b.setAttribute("role", "alert")
        b.innerHTML = "<b>소리가 안 나면 무음 모드를 확인하세요</b><p>무음 모드(제어 센터의 벨 모양)가 켜져 있으면 관제 음성과 경고 음성이 나오지 않아요. 끄고 음량을 올려 주세요. 엔진 소리는 무음 모드여도 나올 수 있어요.</p><div><button class=\"n\">다시 보지 않기</button><button class=\"p\">확인</button></div>"
        document.body.appendChild(b); let close = { b.remove() }
        b.querySelector(".p")?.addEventListener("click") { _ in close() }
        b.querySelector(".n")?.addEventListener("click") { _ in lsS("sim_nosilent", "1"); close() }
        _ = setTimeout({ close() }, 25000)
    }
    // 게임 시작(메뉴의 시작 버튼) 직후에 안내
    let m0 = menuStart
    menuStart = { f in m0(f); _ = setTimeout({ show() }, 1200) }
    SILENTNOTICE = SILENTNOTICET(show: show)
    #endif
}
