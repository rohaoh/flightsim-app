// js/ext/60-tts.js : TTS 음성 개선
/* ===== TTS 음성 개선 =====
 - 음성 품질 순위: Natural/Neural/Online/Enhanced/Premium/Google 음성 우선, macOS 장난 음성(Bubbles·Zarvox 등) 제외
 - ATC: 관제소(GROUND/TOWER/DEPARTURE/APPROACH/CENTER)마다 서로 다른 좋은 음성 배정(부족하면 같은 음성 + 속도 차이)
 - 무전 느낌: 관제 송신 시작/끝에 짧은 스켈치(잡음) — WebAudio, 음소거면 무음
 - 발음 보정: QNH·ILS·ATIS·kt·FL·RWY 등 약어, 한국어 문장은 가장 좋은 한국어 음성으로
 - 크롬 장문 끊김 방지(일시정지/재개 keepalive)
 기존 say()/VO 를 감싸서 동작(호출 방식 그대로).
 (원본의 iOS WebKit 전용 우회 코드(첫 터치 unlock, speak/cancel 재시도, speaking 재정의, ATCManager.later 즉시 호출)는
  WebKit 의 speechSynthesis 제한 때문에 필요했던 것으로, AVSpeechSynthesizer 네이티브에는 해당 제한이 없어 옮기지 않는다) */
import Foundation

#if os(iOS)
private let tts_isIOS = true
#else
private let tts_isIOS = false
#endif
private let TTS_BAD = "espeak|festival|robot|compact|novelty|bad news|bubbles|whisper|zarvox|trinoids|cellos|boing|organ|bells|good news|jester|hysterical|albert|fred|junior|kathy|ralph|superstar|bahh|wobble|grandma|grandpa|rocko|eddy|flo\\b|reed|sandy|shelley"
private let TTS_BADI = "espeak|festival|robot|novelty|bad news|bubbles|whisper|zarvox|trinoids|cellos|boing|organ|bells|good news|jester|hysterical|albert|fred|junior|kathy|ralph|superstar|bahh|wobble|grandma|grandpa|rocko|eddy|flo\\b|reed|sandy|shelley"

private func ttsScore(_ v: SpeechVoice, _ lang: String) -> Double {
    let n = (v.name + " " + v.voiceURI).lowercased(), L = v.lang; var s = 0.0
    if lang == "en" {
        if !rxTest("^en", L, ci: true) { return -1 }
        s += rxTest("^en[-_](us)", L, ci: true) ? 30 : rxTest("^en[-_](gb|au|ie|ca)", L, ci: true) ? 26 : 18
    } else if lang == "ko" { if !rxTest("^ko", L, ci: true) { return -1 }; s += 30 }
    if rxTest("natural|neural", n) { s += 70 }; if rxTest("online", n) { s += 30 }; if rxTest("premium", n) { s += 45 }; if rxTest("enhanced", n) { s += 35 }; if rxTest("google", n) { s += 40 }
    if rxTest("samantha|alex|daniel|karen|moira|tessa|serena|aaron|nicky|evan|zoe|ava|allison|tom|susan|aria|jenny|guy|davis|ryan|sonia|libby|natasha|william|yuna|sora|minsu|heami|sunhi|injoon", n) { s += 22 }
    if rxTest(tts_isIOS ? TTS_BADI : TTS_BAD, n) { s -= 200 }; if v.localService { s += 3 }
    return s
}

final class TTSVT {
    var en: [SpeechVoice] = [], ko: SpeechVoice? = nil, map: [String: SpeechVoice] = [:]
    func refresh() {
        let L = speechSynthesis.getVoices(); if L.isEmpty { return }
        func ranked(_ lang: String) -> [SpeechVoice] {
            let a = L.enumerated().map { (i: $0.offset, v: $0.element, s: ttsScore($0.element, lang)) }.filter { $0.s > 0 }
            return a.sorted { $0.s != $1.s ? $0.s > $1.s : $0.i < $1.i }.map { $0.v }
        }
        en = ranked("en")
        let k = ranked("ko"); ko = k.first; map = [:]
        if let e = en.first { VO.v = e; VO.ko = false; VO.ready = true }
    }
    // 관제소별 음성: 가능한 한 서로 다른 음성(같은 이름 제외), 기장 콜아웃 음성(en[0])은 마지막에 재사용
    let STN = ["TOWER", "GROUND", "APPROACH", "DEPARTURE", "CENTER"]
    func forStation(_ stn: String) -> SpeechVoice? {
        if en.isEmpty { refresh() }; if en.isEmpty { return nil }; if let m = map[stn] { return m }
        let pool = en.count > 1 ? Array(en.dropFirst()) + [en[0]] : en
        let used = Set(map.values.map { $0.name }), i = STN.firstIndex(of: stn) ?? -1
        let v = pool.first(where: { !used.contains($0.name) }) ?? pool[(i < 0 ? 0 : i) % pool.count]
        map[stn] = v; return v
    }
    func cfg(_ stn: String) -> TTSVCfg {
        let bases: [String: (Double, Double)] = ["GROUND": (1.0, 1), "TOWER": (0.98, 1), "DEPARTURE": (1.03, 1), "APPROACH": (1.0, 1), "CENTER": (0.95, 1)]
        let base = bases[stn] ?? (1, 1); let v = forStation(stn)
        let dup = v != nil && map.values.filter { $0.voiceURI == v!.voiceURI && $0.name == v!.name }.count > 1
        let nat = v != nil && rxTest("natural|neural|online|premium|enhanced|google", v!.name, ci: true)
        let idx = Double(STN.firstIndex(of: stn) ?? -1)
        return TTSVCfg(voice: v, rate: base.0 * (dup ? 1 + (idx - 2) * 0.04 : 1), pitch: nat ? 1 : (dup ? 0.9 + idx * 0.05 : 1))
    }
}
let TTSV = TTSVT()

/* ---- 발음 보정 ---- */
func ttsFix(_ t: String) -> String {
    var x = t
    x = rxReplace(x, "\\bQNH\\b") { _ in "Q N H" }; x = rxReplace(x, "\\bILS\\b") { _ in "I L S" }; x = rxReplace(x, "\\bATIS\\b") { _ in "atis" }
    x = rxReplace(x, "\\bVOR\\b") { _ in "V O R" }; x = rxReplace(x, "\\bRWY\\b", ci: true) { _ in "runway" }
    x = rxReplace(x, "\\bFL\\s?(\\d{2,3})\\b") { m in "flight level " + jg(m, 1).map { String($0) }.joined(separator: " ") }
    x = rxReplace(x, "(\\d)\\s?kts?\\b", ci: true) { m in jg(m, 1) + " knots" }
    x = rxReplace(x, "\\bft\\b") { _ in "feet" }; x = rxReplace(x, "\\bNM\\b") { _ in "miles" }
    x = rxReplace(x, "\\bATC\\b") { _ in "A T C" }; x = rxReplace(x, "\\bGPWS\\b") { _ in "G P W S" }; x = rxReplace(x, "\\s+,") { _ in "," }
    return x
}

/* ---- 스켈치(무전 잡음) ---- */
private var tts_nb: AudioBufferW? = nil
func ttsSquelch(_ vol: Double?) {
    if snd.mute { return }; guard let c = snd.c else { return }
    if tts_nb == nil {
        let n = Int((c.sampleRate * 0.12).rounded(.down)); let b = c.createBuffer(1, n, c.sampleRate)
        var d = [Float](repeating: 0, count: n)
        for i in 0..<n { let q: Double = random(); d[i] = Float((q * 2 - 1) * (1 - Double(i) / Double(n))) }
        b.setChannelData(0, d); tts_nb = b
    }
    let s = c.createBufferSource(), bp = c.createBiquadFilter(), g = c.createGain()
    s.buffer = tts_nb; bp.type = "bandpass"; bp.frequency.value = 2200; bp.Q.value = 0.8
    g.gain.value = (vol != nil && vol! != 0) ? vol! : 0.07
    s.connect(bp); bp.connect(g); g.connect(c.destination); s.start()
}

private var tts_ka: TimerID? = nil
func ext60_initTts() {
    TTSV.refresh()
    let oc = speechSynthesis.onvoiceschanged
    speechSynthesis.onvoiceschanged = { oc?(); TTSV.refresh() }
    TTSV_cfg = { TTSV.cfg($0) }
    let s0 = sayHook
    sayHook = { t, gap, pr, o0 in
        var o = o0; var x = t; let ko = rxTest("[가-힣]", t)
        if !ko && !rxTest("^\\d+$", t) { x = ttsFix(t) }
        if ko, let kv = TTSV.ko {
            var n = o ?? SayOpts(); n.voice = kv; n.rate = (o?.rate != nil && o!.rate! != 0) ? o!.rate! : 1.02; n.pitch = 1; o = n
        }
        let atc = o != nil && (o!.voice != nil || o!.onend != nil)
        if atc, let r0 = o!.rate, r0 != 0, let p0 = o!.pitch, p0 != 0 {
            var n = o!; let a: Double = random(), b: Double = random()
            n.rate = r0 * (1 + (a - 0.5) * 0.08); n.pitch = Swift.max(0.5, Swift.min(2, p0 * (1 + (b - 0.5) * 0.12))); o = n
        }
        if atc, let e0 = o?.onend { var n = o!; n.onend = { ttsSquelch(0.05); e0() }; o = n }
        let r = s0(x, gap, pr, o)
        if r == true {
            if atc { ttsSquelch(0.07) }
            clearInterval(tts_ka)
            let v = o?.voice ?? VO.v
            if !tts_isIOS, let v = v, !v.localService {
                var k0 = performanceNow()
                tts_ka = setInterval({
                    if !speechSynthesis.speaking { clearInterval(tts_ka); return }
                    if performanceNow() - k0 > 12500 { k0 = performanceNow(); speechSynthesis.pause(); speechSynthesis.resume() }
                }, 1000)
            }
        }
        return r
    }
}
