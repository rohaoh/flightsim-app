import Foundation

/* ATC 입력 개선
   1) 전송 버튼/제안 항목을 눌러도 키보드가 뜨지 않게(전송 후 입력창 포커스 해제, 제안 선택 때 포커스 이동 금지)
   2) 음성 인식 결과가 나오면 바로 아래에 제안 항목 표시(입력창에 포커스를 주지 않음)
   3) 통신 두절/수신 범위 밖에서 요청을 보내면 로그에 ----- NO RESPOND ----- 한 줄만 표시
   ?noatcfix 로 끔. */
private var atcFixTries = 0
private var atcFixTimer: TimerID? = nil
private func atcFixNoResp() -> Bool { return ATCData.on && (ATCLogic.connection() == "LOST" || ATCLogic.connection() == "RANGE") }
private func atcFixInstall() -> Bool {
    guard let inp = gid("atcIn"), let snd0 = gid("atcSend"), let sg = gid("atcSg") else { return false }
    let hint = gid("atcHint")
    // 1) 포커스 억제: 제안 선택 클릭 중에는 입력창 focus() 호출을 무시
    var nof = false
    inp.focusGuard = { nof }
    sg.addEventListener("click", capture: true) { _ in nof = true; setTimeout({ nof = false }, 0) }
    sg.addEventListener("pointerdown") { e in e.preventDefault() } // 눌러도 입력창이 포커스를 얻거나 잃지 않게
    // 전송 버튼: 전송만 하고 키보드는 닫음
    snd0.addEventListener("pointerdown") { e in e.preventDefault() }
    snd0.onclick = { _ in snd.initAudio(); _ = ATCComm.send(inp.value); inp.blur() }
    // 2) 음성 인식 직후 제안 항목 표시
    if let hint = hint {
        hint.observeMutations {
            let t = hint.textContent; if !t.hasPrefix("인식됨") { return }
            inp.dispatchEvent(Ev("input"))
            if !sg.classList.contains("open") { let v = inp.value; inp.value = ""; inp.dispatchEvent(Ev("input")); inp.value = v } // 일치하는 문장이 없으면 기본 추천 목록
        }
    }
    // 3) NO RESPOND
    let s0 = ATCComm.send
    ATCComm.send = { text in
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && atcFixNoResp() { ATCManager.sys("----- NO RESPOND -----"); inp.value = ""; ATCComm.hint("", ""); return SendRes(ok: false) }
        return s0(text)
    }
    let r0 = ATCManager.request
    ATCManager.request = { t, o in
        if atcFixNoResp() { ATCManager.sys("----- NO RESPOND -----"); return ATCCheck(ok: false, reason: "no response", silent: true) }
        return r0(t, o)
    }
    return true
}
func ext58_initAtcFix() {
    if rxT("[?&]noatcfix", Query.search) { return }
    atcFixTimer = setInterval({
        atcFixTries += 1
        if atcFixInstall() || atcFixTries > 40 { if let t = atcFixTimer { clearInterval(t) } }
    }, 500)
}
