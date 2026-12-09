// js/ext/65-ttsdebug.js : 음성 진단 화면 (?ttsdebug)
/* ===== 음성 진단 화면 (?ttsdebug) =====
 iPad 등 기기에서 음성이 왜 안 나오는지 보려고, 발화 호출·시작·끝·오류와 상태를 화면 왼쪽 아래에 시간순으로 보여 준다.
 주소 끝에 &ttsdebug 를 붙였을 때만 동작(평소엔 아무 영향 없음). 패널을 누르면 접고 펼친다. */
import Foundation

func ext65_initTtsDebug() {
    if !rxT("[?&]ttsdebug", Query.search) { return }
    let SS = speechSynthesis; let box = document.createElement("pre")
    box.style.cssText = "position:fixed;left:4px;bottom:4px;z-index:99998;margin:0;max-width:94vw;max-height:46vh;overflow:hidden;padding:6px 8px;border-radius:8px;background:#000c;color:#9ef0b0;font:11px/1.35 ui-monospace,Menlo,monospace;white-space:pre-wrap;word-break:break-all;pointer-events:auto"
    document.body.appendChild(box)
    var L: [String] = [], open = true; let t0 = performanceNow()
    func draw() { box.textContent = open ? L.joined(separator: "\n") : "[진단 접힘 - 누르면 펼침]" }
    func log(_ m: String) { L.append(toFixed((performanceNow() - t0) / 1000, 1) + " " + m); if L.count > 16 { L.removeFirst() }; draw() }
    box.addEventListener("click") { e in open = !open; draw(); e.stopPropagation() }
    func ver() -> String {
        return "mode=0 v=" + String(SS.getVoices().count) + " nat(sp=" + (SS.speaking ? "1" : "0") + ",pe=" + (SS.pending ? "1" : "0") + ",pa=0) ctx=" + (snd.c?.state ?? "-") + " mute=" + (snd.mute ? "1" : "0") + " ok=" + (snd.ok ? "1" : "0")
    }
    log("진단 시작 UA=? " + ver())
    SS.speakHook = { u, next in
        let q: Double = random(); let id = String(String(Int(q * 46656), radix: 36).prefix(3)), tx = String(u.text.prefix(22))
        log("speak#" + id + " \"" + tx + "\" vol=" + jsNumberString(u.volume) + " voice=" + (u.voice?.name ?? "기본") + " act=?")
        let oe = u.onend, oer = u.onerror
        u.onend = { log("  #" + id + " end"); oe?() }
        u.onerror = { log("  #" + id + " error"); oer?() }
        next(u)
    }
    SS.cancelHook = { next in log("cancel()"); next() }
    let s1 = sayHook
    sayHook = { t, g, pr, o in
        let r = s1(t, g, pr, o)
        log("say(\"" + String(t.prefix(18)) + "\") → " + (r == true ? "발화" : "무시됨") + " mute=" + (snd.mute ? "1" : "0") + " ok=" + (snd.ok ? "1" : "0"))
        return r
    }
    for t in ["touchend", "click", "keydown"] { addEventListener(t, capture: true) { _ in log("입력:" + t + " act=?") } }
    _ = setInterval({ log(ver()) }, 5000)
}
