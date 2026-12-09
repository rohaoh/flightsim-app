import Foundation

/* ===== 일시정지 =====
 - ` (백틱) 또는 Pause 키: 비행·정비·정산 시간이 모두 멈춘다(카메라 돌려보기는 가능). 다시 누르면 이어서.
 - 빨리감기(ff)·슬로모션 값을 보관했다가 되돌리고, 소리(WebAudio)와 관제 음성도 같이 멈춘다.
 - 메뉴로 나가거나 빨리감기/슬로모션 버튼을 누르면 자동으로 풀린다(그때 고른 값이 우선). `?nopause` 로 끈다. */
final class PAUSET {
    var onV = false, sf = 1.0, ss = 0.0
    var lock: (() -> Bool)? = nil, lockMsg = ""
    var bd: El! = nil
    var on: Bool { return onV }
    func toggle() { pzSet(!onV, false) }
    func set(_ v: Bool) { pzSet(v, true) }
    func note(_ t: String?) { bd.textContent = (t == nil || t!.isEmpty) ? "일시정지 · ` 키로 계속" : t! }
}
let PAUSE = PAUSET()
private func pzSet(_ v: Bool, _ force: Bool) {
    if v == PAUSE.onV { return }
    if !force, let lk = PAUSE.lock, lk() { toast(PAUSE.lockMsg.isEmpty ? "지금은 일시정지를 바꿀 수 없어요" : PAUSE.lockMsg, "w"); return }
    if v {
        if inMenu != 0 || loading != 0 || (st != nil && st.dead) { return }
        PAUSE.onV = true; PAUSE.sf = ff; PAUSE.ss = slow; ff = 1e-4; slow = 0
        if snd.c != nil && snd.c!.state == "running" { snd.c!.suspend() }
        speechSynthesis.pause()
    } else {
        PAUSE.onV = false; if ff == 1e-4 { ff = PAUSE.sf }; if slow == 0 { slow = PAUSE.ss }
        if snd.c != nil && snd.c!.state == "suspended" { snd.c!.resume() }
        speechSynthesis.resume()
    }
    _ = PAUSE.bd.classList.toggle("on", PAUSE.onV); if !force { toast(PAUSE.onV ? "일시정지" : "계속", "") }
}
func ext63_initPause() {
    if rxT("[?&]nopause", Query.search) { return }
    let bd = document.createElement("div"); bd.id = "pzBadge"; bd.textContent = "일시정지 · ` 키로 계속"; PAUSE.bd = bd
    let css = document.createElement("style"); css.textContent = "#pzBadge{position:fixed;left:50%;top:max(64px,calc(env(safe-area-inset-top) + 56px));transform:translateX(-50%);z-index:9000;display:none;padding:9px 20px;border-radius:999px;background:#0b1a27e8;border:1px solid #7dd3fc88;color:#e6f6ff;font:700 14px/1.2 system-ui,sans-serif;letter-spacing:.03em;pointer-events:none;box-shadow:0 6px 24px #0008}#pzBadge.on{display:block}"
    document.head.appendChild(css); document.body.appendChild(bd)
    addEventListener("keydown", capture: true) { e in
        if e.code != "Backquote" && e.code != "Pause" { return }
        let t = e.target?.tagName; if t == "INPUT" || t == "TEXTAREA" || t == "SELECT" { return }
        if e.repeat_ { e.preventDefault(); return }
        e.preventDefault(); e.stopImmediatePropagation(); pzSet(!PAUSE.onV, false)
    }
    // 일시정지 중 빨리감기/슬로모션 버튼을 누르면(ff·slow 값이 바뀜) 그 선택을 존중하고 일시정지만 푼다
    setInterval({
        if !PAUSE.onV { return }
        if inMenu != 0 || loading != 0 || (st != nil && st.dead) { pzSet(false, false); return }
        if ff != 1e-4 || slow != 0 { PAUSE.onV = false; bd.classList.remove("on"); if snd.c?.state == "suspended" { snd.c!.resume() }; speechSynthesis.resume() }
    }, 200)
    // 터치 기기(키보드 없음)에서도 쓸 수 있게 툴바 버튼을 둔다
    if let tb = gid("tb") {
        let svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='#000' stroke-width='2.4' stroke-linecap='round'><path d='M8 5v14M16 5v14'/></svg>"
        let st_ = document.createElement("style"); st_.textContent = "[data-ic=\"pause\"]{--m:url(\"data:image/svg+xml," + encodeURIComponent(svg) + "\")}"; document.head.appendChild(st_)
        let b = document.createElement("button"); b.id = "tbpz"; b.setAttribute("type", "button"); b.dataset["ic"] = "pause"; b.textContent = "정지"; b.title = "일시정지 (` 키)"
        b.onclick = { _ in pzSet(!PAUSE.onV, false) }; tb.insertBefore(b, gid("tbzi"))
        setInterval({ _ = b.classList.toggle("on", PAUSE.onV) }, 250)
    }
}
