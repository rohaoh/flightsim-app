// js/04-atc-comm.js: 한국어 번역 / 음성 출력 큐 / 음성 입력 / 문장 해석 / 추가 요청 / ATCComm / 기록 표시 / 입력 UI
import Foundation

let LSC_mute = "sim_atc_mute", LSC_ko = "sim_atc_ko", LSC_flt = "sim_atc_flt", LSC_log = "sim_atc_log"
func lsG(_ k: String) -> String? { return LS.get(k) }
func lsS(_ k: String, _ v: String) { LS.set(k, v) }
func jg(_ m: [String?], _ i: Int) -> String { return i < m.count ? (m[i] ?? "") : "" }

/* ---------------- 한국어 번역 (로컬 규칙) ---------------- */
func joinDot(_ v: String) -> String { return v.replacingOccurrences(of: ", ", with: "·") }
let KO_RULES: [(String, ([String?]) -> String?)] = [
    ("^new route, (.*)$", { m in "새 경로: " + (KO_BODY(jg(m, 1)) ?? "null") }),
    ("^taxi to holding point (\\w+) runway (\\w+)(?: via ([\\w, ]+))?\\. Hold short of runway (\\w+)\\.$", { m in "활주로 " + jg(m, 2) + " 대기 지점 " + jg(m, 1) + "까지 " + (!jg(m, 3).isEmpty ? joinDot(jg(m, 3)) + " 경유 " : "") + "택싱. 활주로 " + jg(m, 4) + " 앞에서 대기." }),
    ("^taxi to holding point runway (\\w+)\\. Hold short of runway (\\w+)\\.$", { m in "활주로 " + jg(m, 1) + " 대기 지점까지 택싱. 활주로 " + jg(m, 2) + " 앞에서 대기." }),
    ("^taxi to gate (\\w+)(?: via ([\\w, ]+))?\\.$", { m in "게이트 " + jg(m, 1) + "까지 " + (!jg(m, 2).isEmpty ? joinDot(jg(m, 2)) + " 경유 " : "") + "택싱." }),
    ("^taxi to the apron\\.$", { _ in "계류장으로 택싱." }),
    ("^pushback approved(?: from gate (\\w+))?\\. Advise ready for taxi\\.$", { m in (!jg(m, 1).isEmpty ? "게이트 " + jg(m, 1) + " " : "") + "푸시백 허가. 택싱 준비되면 알려 주세요." }),
    ("^start-up approved\\. Advise ready for pushback\\.$", { _ in "시동 허가. 푸시백 준비되면 알려 주세요." }),
    ("^wind calm, runway (\\w+), cleared for takeoff\\.$", { m in "바람 잔잔, 활주로 " + jg(m, 1) + " 이륙 허가." }),
    ("^wind calm, runway (\\w+), cleared to land\\.$", { m in "바람 잔잔, 활주로 " + jg(m, 1) + " 착륙 허가." }),
    ("^climb and maintain flight level (\\d+)\\.$", { m in "비행고도 FL" + jg(m, 1) + "까지 상승 후 유지." }),
    ("^climb and maintain (\\d+) feet\\.$", { m in jg(m, 1) + "피트까지 상승 후 유지." }),
    ("^contact (.+?) on ([\\d.]+)\\.$", { m in jg(m, 1) + " " + jg(m, 2) + "로 교신하세요." }),
    ("^Contact (.+?) on ([\\d.]+) for that request\\.$", { m in "해당 요청은 " + jg(m, 1) + " " + jg(m, 2) + "로 하세요." }),
    ("^fly heading (\\d+), vectors for runway (\\w+)\\.$", { m in "방위 " + jg(m, 1) + "로 비행, 활주로 " + jg(m, 2) + " 레이더 유도." }),
    ("^progressive taxi: turn (left|right) onto (\\w+) in (\\d+) meters\\.$", { m in "단계별 택싱: " + jg(m, 3) + "m 앞에서 " + (jg(m, 1) == "left" ? "좌회전" : "우회전") + "하여 " + jg(m, 2) + "로." }),
    ("^progressive taxi: continue straight, hold short of runway (\\w+) in (\\d+) meters\\.$", { m in "단계별 택싱: 직진, " + jg(m, 2) + "m 앞 활주로 " + jg(m, 1) + " 앞에서 대기." }),
    ("^progressive taxi: continue to gate (\\w+), (\\d+) meters\\.$", { m in "단계별 택싱: 게이트 " + jg(m, 1) + "까지 직진 " + jg(m, 2) + "m." }),
    ("^read you five by five\\.$", { _ in "감도 양호 (5/5)." }),
    ("^say again\\.$", { _ in "다시 말씀해 주세요." }),
    ("^negative, (.*)$", { m in "아닙니다. " + (KO_BODY(jg(m, 1)) ?? "null") }),
    ("^runway is (\\w+), read back again\\.$", { m in "활주로는 " + jg(m, 1) + "입니다. 다시 복창하세요." }),
    ("^frequency is ([\\d.]+), read back again\\.$", { m in "주파수는 " + jg(m, 1) + "입니다. 다시 복창하세요." }),
    ("^altitude is (.+?), read back again\\.$", { m in "고도는 " + jg(m, 1) + "입니다. 다시 복창하세요." }),
    ("^read back (.+)\\.$", { m in jg(m, 1) + " 복창이 필요합니다." }),
    ("^Station calling, standby\\.$", { _ in "호출국, 대기하세요." }),
    ("^Remain this frequency\\.$", { _ in "현재 주파수를 유지하세요." }),
    ("^Pushback required before taxi\\. Request pushback\\.$", { _ in "택싱 전 푸시백이 필요합니다. 푸시백을 요청하세요." }),
    ("^Standby, complete pushback first\\.$", { _ in "대기, 푸시백을 먼저 마치세요." }),
    ("^Report pushback complete first\\.$", { _ in "푸시백 완료를 먼저 보고하세요." }),
    ("^Hold position, runway occupied\\.$", { _ in "현 위치 대기, 활주로 사용 중." }),
    ("^Unable, report holding short of the runway\\.$", { _ in "불가, 활주로 대기 위치에서 보고하세요." }),
    ("^Unable, stop the aircraft(?: first| at the holding point)?\\.$", { _ in "불가, 항공기를 먼저 정지하세요." }),
    ("^Unable, you are airborne\\.$", { _ in "불가, 비행 중입니다." }),
    ("^Unable, you are on the ground\\.$", { _ in "불가, 지상에 있습니다." }),
    ("^Unable, you are not at a gate\\.$", { _ in "불가, 게이트에 있지 않습니다." }),
    ("^Unable, you are on the runway\\.$", { _ in "불가, 활주로 위에 있습니다." }),
    ("^Unable, you are not at the airport\\.$", { _ in "불가, 공항에 있지 않습니다." }),
    ("^Unable, not on approach\\.$", { _ in "불가, 접근 중이 아닙니다." }),
    ("^Continue approach, too far for landing clearance\\.$", { _ in "접근 계속, 착륙 허가를 받기엔 너무 멉니다." }),
    ("^Pushback already in progress\\.$", { _ in "이미 푸시백 진행 중입니다." }),
    ("^Vacate the runway first\\.$", { _ in "먼저 활주로를 벗어나세요." }),
    ("^Contact ground for taxi instructions\\.$", { _ in "택싱 지시는 그라운드에 요청하세요." }),
    ("^Unable (pushback|taxi|route revision|taxi to gate)(?: clearance)? in current phase(?: \\((\\w+)\\))?\\.$", { m in
        let map: [String: String] = ["pushback": "푸시백", "taxi": "택싱", "route revision": "경로 재지정", "taxi to gate": "게이트 택싱"]
        let w = jg(m, 1); let s = jg(m, 2)
        return "현재 단계" + (!s.isEmpty ? "(" + s + ")" : "") + "에서는 " + (map[w.lowercased()] ?? w) + " 불가."
    }),
    ("^unable taxi clearance, say position, you are not on a taxiway\\.$", { _ in "택싱 허가 불가, 유도로 위에 있지 않습니다. 위치를 알려 주세요." }),
    ("^unable taxi clearance, no valid taxi route\\.$", { _ in "택싱 허가 불가, 유효한 경로가 없습니다." }),
    ("^unable route revision, taxiway data not available at this airport\\.$", { _ in "경로 재지정 불가, 이 공항은 유도로 데이터가 없습니다." }),
    ("^Unable, ([\\w ]+?) not available\\.$", { m in "불가, " + jg(m, 1) + " 제공 안 됨." }),
    ("^Unable\\.?$", { _ in "불가." }),
    // 조종사
    ("^request pushback(?: from gate (\\w+))?( and start-?up)?$", { m in (!jg(m, 1).isEmpty ? "게이트 " + jg(m, 1) + " " : "") + "푸시백" + (!jg(m, 2).isEmpty ? " 및 시동" : "") + " 요청" }),
    ("^request start-?up$", { _ in "시동 요청" }),
    ("^request taxi to runway (\\w+)$", { m in "활주로 " + jg(m, 1) + "까지 택싱 요청" }),
    ("^request taxi to gate(?: (\\w+))?$", { m in (!jg(m, 1).isEmpty ? "게이트 " + jg(m, 1) + "까지 " : "게이트까지 ") + "택싱 요청" }),
    ("^(?:request taxi|ready for taxi)$", { _ in "택싱 요청" }),
    ("^request taxi route revision$", { _ in "택싱 경로 재지정 요청" }),
    ("^request progressive taxi$", { _ in "단계별 택싱 안내 요청" }),
    ("^(?:holding short, )?ready for (?:departure|takeoff)(?: runway (\\w+))?$", { m in (!jg(m, 1).isEmpty ? "활주로 " + jg(m, 1) + " " : "") + "이륙 준비 완료" }),
    ("^request takeoff$", { _ in "이륙 요청" }),
    ("^request landing(?: runway (\\w+))?$", { m in (!jg(m, 1).isEmpty ? "활주로 " + jg(m, 1) + " " : "") + "착륙 요청" }),
    ("^request climb(?: to (.+))?$", { m in (!jg(m, 1).isEmpty ? jg(m, 1) + "까지 " : "") + "상승 요청" }),
    ("^request frequency change$", { _ in "주파수 변경 요청" }),
    ("^request vectors$", { _ in "레이더 유도 요청" }),
    ("^radio check$", { _ in "감도 확인" }),
    ("^(?:wilco|roger)$", { _ in "알겠습니다" }),
    ("^taxi to holding point (\\w+) runway (\\w+)(?: via ([\\w, ]+))?, hold short runway (\\w+)$", { m in "활주로 " + jg(m, 2) + " 대기 지점 " + jg(m, 1) + "까지 " + (!jg(m, 3).isEmpty ? joinDot(jg(m, 3)) + " 경유 " : "") + "택싱, 활주로 " + jg(m, 2) + " 앞 대기" }),
    ("^taxi to holding point runway (\\w+), hold short runway (\\w+)$", { m in "활주로 " + jg(m, 1) + " 대기 지점까지 택싱, 앞에서 대기" }),
    ("^taxi to gate (\\w+)(?: via ([\\w, ]+))?$", { m in "게이트 " + jg(m, 1) + "까지 " + (!jg(m, 2).isEmpty ? joinDot(jg(m, 2)) + " 경유 " : "") + "택싱" }),
    ("^pushback approved$", { _ in "푸시백 허가 확인" }), ("^start-?up approved$", { _ in "시동 허가 확인" }),
    ("^cleared for takeoff runway (\\w+)$", { m in "활주로 " + jg(m, 1) + " 이륙 허가 확인" }), ("^cleared to land runway (\\w+)$", { m in "활주로 " + jg(m, 1) + " 착륙 허가 확인" }),
    ("^climb and maintain (.+)$", { m in
        var a = rxReplace(jg(m, 1), "flight level (\\d+)", ci: true, all: false) { g in "FL" + jg(g, 1) }
        a = rxReplace(a, " feet", ci: true, all: false) { _ in "피트" }
        return a + "까지 상승 유지"
    }),
    ("^([\\d.]{5,7})$", { m in jg(m, 1) + " 주파수로 변경" }), ("^heading (\\d+)$", { m in "방위 " + jg(m, 1) })]
var ATC_KO_EXTRA: [(String, ([String?]) -> String?)] = []
func KO_BODY(_ b0: String) -> String? {
    let b = b0.trimmingCharacters(in: .whitespacesAndNewlines)
    for (re, f) in ATC_KO_EXTRA { if let m = rxExec(re, b, ci: true) { if let r = f(m) { return r } } }
    for (re, f) in KO_RULES { if let m = rxExec(re, b, ci: true) { return f(m) } }
    return nil
}
func atcTranslate(_ msg: ATCLogE) -> String? {
    if msg.from == "SYS" || msg.from == "WARN" { return nil }
    let tx = msg.text, cs = T.cs(); var pre = "", body = tx
    if msg.from == "ATC" {
        if let r = tx.range(of: ", "), tx.distance(from: tx.startIndex, to: r.lowerBound) > 0 { pre = String(tx[tx.startIndex..<r.lowerBound]); body = String(tx[r.upperBound...]) }
    } else {
        let esc = NSRegularExpression.escapedPattern(for: cs)
        body = rxReplace(tx, ",?\\s*" + esc + "$", ci: true, all: false) { _ in "" }
    }
    if let k = KO_BODY(body) { return (!pre.isEmpty ? pre + ", " : "") + k }
    return nil
}

/* ---------------- 음성 출력 ---------------- */
struct VoiceCfg { var rate: Double, pitch: Double, vi: Int }
let VOICE_CFG: [String: VoiceCfg] = ["GROUND": VoiceCfg(rate: 1.0, pitch: 0.95, vi: 0), "TOWER": VoiceCfg(rate: 0.95, pitch: 0.85, vi: 1), "DEPARTURE": VoiceCfg(rate: 1.02, pitch: 1.0, vi: 2), "CENTER": VoiceCfg(rate: 0.9, pitch: 0.8, vi: 3), "APPROACH": VoiceCfg(rate: 0.96, pitch: 1.05, vi: 4)]
final class SpItem { var text: String, stn: String, pr: Int, t: Double; init(_ t: String, _ s: String, _ p: Int, _ n: Double) { text = t; stn = s; pr = p; self.t = n } }
struct TTSVCfg { var voice: SpeechVoice?; var rate: Double; var pitch: Double }
var TTSV_cfg: ((String) -> TTSVCfg)? = nil   // window.TTSV.cfg (ext)

final class SpT {
    var q: [SpItem] = [], cur: SpItem? = nil, recent: [String: Double] = [:], recentKeys: [String] = [], wd: TimerID? = nil, rt: TimerID? = nil
    func voices() -> [SpeechVoice] { return speechSynthesis.getVoices().filter { rxT("^en", $0.lang, ci: true) } }
    func voiceFor(_ stn: String) -> SpeechVoice? {
        let L = voices(), c = VOICE_CFG[stn] ?? VOICE_CFG["GROUND"]!; if L.count < 2 { return nil }
        let pref = L.filter { rxT("^en[-_]us", $0.lang, ci: true) }; let P2 = pref.count > 1 ? pref : L
        return P2[c.vi % P2.count]
    }
    // TTS 발음용 변환
    func spoken(_ text: String) -> String {
        let D = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "niner"]
        func dg(_ s: String) -> String { return s.map { c -> String in if c == "." { return "decimal" }; if let n = c.wholeNumberValue, n >= 0 && n < 10 { return D[n] }; return String(c) }.joined(separator: " ") }
        var t = rxReplace(text, "\\b(\\d{3})\\.(\\d{1,3})\\b") { m in
            var b = jg(m, 2); while b.hasSuffix("0") { b.removeLast() }
            return dg(jg(m, 1)) + " decimal " + dg(b.isEmpty ? "0" : b) }
        t = rxReplace(t, "\\brunway (\\d{2})([LRC])?\\b", ci: true) { m in
            let s = jg(m, 2).uppercased(); let side: [String: String] = ["L": "left", "R": "right", "C": "center"]
            return "runway " + dg(jg(m, 1)) + (!s.isEmpty ? " " + (side[s] ?? "") : "") }
        t = rxReplace(t, "\\bflight level (\\d{2,3})\\b", ci: true) { m in "flight level " + dg(jg(m, 1)) }
        t = rxReplace(t, "\\bheading (\\d{3})\\b", ci: true) { m in "heading " + dg(jg(m, 1)) }
        t = rxReplace(t, "\\b" + (!T.callsign.num.isEmpty ? T.callsign.num : "#none#") + "\\b") { _ in dg(T.callsign.num) }
        return t
    }
    lazy var enqueue: (String, String, Int?) -> Void = { [unowned self] a, b, c in self.enqueueBase(a, b, c) }
    func enqueueBase(_ text: String, _ stn: String, _ pr: Int?) {
        if ATCComm.muted || snd.mute { return }
        let n = dateNow(); if (recent[text] ?? 0) > n - 4000 || q.contains(where: { $0.text == text }) { return } // 중복 방지
        recent[text] = n; recentKeys.removeAll { $0 == text }; recentKeys.append(text)
        if recentKeys.count > 40 { let k = recentKeys.removeFirst(); recent[k] = nil }
        let it = SpItem(text, stn, pr ?? 1, n); q.append(it)
        q = q.enumerated().sorted { a, b in a.element.pr != b.element.pr ? a.element.pr > b.element.pr : (a.element.t != b.element.t ? a.element.t < b.element.t : a.offset < b.offset) }.map { $0.element }
        while q.count > 4 { q.removeLast() }
        if let c = cur, it.pr >= 3 && c.pr < 3 { speechSynthesis.cancel() }
        pump()
    }
    func pump() {
        if cur != nil || q.isEmpty { return }
        if speechSynthesis.speaking || speechSynthesis.pending { clearTimeout(rt); rt = setTimeout({ self.pump() }, 400); return } // 기존 콜아웃 우선
        let it = q.removeFirst(), c = VOICE_CFG[it.stn] ?? VOICE_CFG["GROUND"]!
        func done() { if self.cur !== it { return }; self.cur = nil; clearTimeout(self.wd); setTimeout({ self.pump() }, 250) }
        cur = it; let tv = TTSV_cfg?(it.stn)
        let ok = say(spoken(it.text), 0, 1, SayOpts(voice: tv != nil ? tv!.voice : voiceFor(it.stn), rate: tv != nil ? tv!.rate : c.rate, pitch: tv != nil ? tv!.pitch : c.pitch, onend: { done() })) ?? false
        if !ok { cur = nil; q.removeAll(); return }
        clearTimeout(wd); wd = setTimeout({ done() }, Swift.min(20000, 2500 + Double(it.text.count) * 90))
    }
    func stop() { q.removeAll(); if cur != nil { cur = nil; speechSynthesis.cancel() } }
}
let SP = SpT()

/* ---------------- 음성 입력 (SpeechRecognition 대응: Platform 이 구현을 넣는다) ---------------- */
protocol SpeechRecognizerProto: AnyObject {
    /// onResult(최종 후보들(없으면 nil), 중간 결과)
    func start(lang: String, onResult: @escaping ([String]?, String) -> Void, onError: @escaping (String) -> Void, onEnd: @escaping () -> Void) throws
    func stop()
}
var SR: SpeechRecognizerProto? = nil
final class MicT {
    var rec: SpeechRecognizerProto? = nil, on = false
    func start() {
        guard let r = SR else { ATCComm.hint("이 브라우저는 음성 인식을 지원하지 않아요 — 텍스트로 입력하세요", "bad"); return }
        if on { stop(); return }
        rec = r; on = true; UIc.mic(true); ATCComm.hint("듣는 중… 영어로 말하세요", "")
        do {
            try r.start(lang: "en-US", onResult: { fin, inter in
                if let alts = fin, !alts.isEmpty {
                    let f = alts.first { Parser.parse($0).type != "UNKNOWN" } ?? alts[0]
                    UIc.setInput(f, true); let p = Parser.parse(f)
                    ATCComm.hint(p.type == "UNKNOWN" ? "인식됨: \"" + f + "\" — 교신 문장으로 인식할 수 없어요. 수정하거나 다시 시도" : "인식됨 — 확인 후 전송 버튼을 누르세요", p.type == "UNKNOWN" ? "bad" : "ok")
                } else if !inter.isEmpty { UIc.setInput(inter, false) }
            }, onError: { e in
                let mm: [String: String] = ["no-speech": "음성이 들리지 않았어요", "not-allowed": "마이크 권한이 거부됨", "audio-capture": "마이크를 찾을 수 없음", "network": "네트워크 오류"]
                ATCComm.hint("음성 인식 실패 (" + (mm[e] ?? e) + ") — 마이크 버튼으로 다시 시도하거나 텍스트로 입력", "bad")
            }, onEnd: { self.on = false; UIc.mic(false) })
        } catch { on = false; UIc.mic(false); ATCComm.hint("음성 인식 시작 실패 — 다시 시도", "bad") }
    }
    func stop() { rec?.stop(); on = false; UIc.mic(false) }
}
let MIC = MicT()

/* ---------------- 문장 해석 (로컬 규칙) ---------------- */
let NUMW: [String: String] = ["zero": "0", "one": "1", "two": "2", "three": "3", "four": "4", "five": "5", "six": "6", "seven": "7", "eight": "8", "nine": "9", "niner": "9", "ten": "10", "tree": "3", "fife": "5"]
final class ParseRes { var type: String, t: String, gate: String? = nil, runway: String? = nil, alt: Double? = nil
    init(_ type: String, _ t: String) { self.type = type; self.t = t } }
struct ReadbackChk { var ok: Bool, why: String = "", ko: String = "" }
final class ParserT {
    func norm(_ s: String) -> String {
        var t = s.lowercased()
        t = rxReplace(t, "[\u{2010}-\u{2015}]") { _ in "-" }
        t = rxReplace(t, "[^a-z0-9.\\- ]+") { _ in " " }
        t = rxReplace(t, "\\b(zero|one|two|three|tree|four|five|fife|six|seven|eight|nine|niner)\\b") { m in NUMW[jg(m, 0)] ?? "" }
        t = rxReplace(t, "(\\d)\\s*\\b(?:decimal|point)\\b\\s*(?=\\d)") { m in jg(m, 1) + "." }
        t = rxReplace(t, "(\\d)\\s+(?=\\d)") { m in jg(m, 1) }
        t = rxReplace(t, "(\\d)\\s*\\.\\s*(\\d)") { m in jg(m, 1) + "." + jg(m, 2) }
        t = rxReplace(t, "\\b(\\d{1,2})\\s*(left|right|center)\\b") { m in jg(m, 1) + String(jg(m, 2).first!) }
        t = rxReplace(t, "\\b(\\d{1,2})\\s+([lrc])\\b") { m in jg(m, 1) + jg(m, 2) }
        t = rxReplace(t, "\\bthousand\\b") { _ in "000" }
        t = rxReplace(t, "(\\d)\\s+000\\b") { m in jg(m, 1) + "000" }
        t = rxReplace(t, "\\bhundred\\b") { _ in "00" }
        t = rxReplace(t, "(\\d)\\s+00\\b") { m in jg(m, 1) + "00" }
        t = rxReplace(t, "\\s+") { _ in " " }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    func alt(_ t: String) -> Double? {
        if let m = rxExec("flight ?level ?(\\d{2,3})|\\bfl ?(\\d{2,3})\\b", t) { let v = !jg(m, 1).isEmpty ? jg(m, 1) : jg(m, 2); return (Double(v) ?? 0) * 100 }
        if let m = rxExec("\\b(\\d{4,5})\\s*(?:feet|ft)?\\b", t) { return Double(jg(m, 1)) }
        return nil
    }
    func runway(_ t: String) -> String? {
        guard let m = rxExec("runway ?(\\d{1,2}[lrc]?)\\b", t) else { return nil }
        let r = jg(m, 1).uppercased(); return rxT("^\\d(\\D|$)", r) ? "0" + r : r
    }
    func freq(_ t: String) -> Double? { if let m = rxExec("\\b(1[1-3]\\d\\.\\d{1,3})\\b", t) { return Double(jg(m, 1)) }; return nil }
    lazy var parse: (String) -> ParseRes = { [unowned self] r in self.parseBase(r) }   // 06-wx-path 가 감싼다
    func parseBase(_ raw: String) -> ParseRes {
        let t = norm(raw); if t.isEmpty { return ParseRes("EMPTY", t) }
        let rq = rxT("\\b(request|requesting|ready|req)\\b", t)
        let P = T.pending
        if P != nil && !rq && !rxT("radio check|say again", t) { return ParseRes("READBACK", t) }
        if rxT("radio check", t) { return ParseRes("RADIO_CHECK", t) }
        if rxT("say again", t) { return ParseRes("SAYAGAIN", t) }
        if rxT("push ?back", t) { let r = ParseRes("PUSHBACK", t); r.gate = rxExec("gate (\\w+)", t).map { jg($0, 1) }; return r }
        if rxT("start ?-?up", t) { return ParseRes("STARTUP", t) }
        if rxT("progressive", t) { return ParseRes("PROGRESSIVE", t) }
        if rxT("revision|re-?route|new route|revised|alternate route", t) { return ParseRes("TAXI_REVISE", t) }
        if rxT("taxi", t) { let r = ParseRes(rxT("gate|stand|apron|parking", t) || T.state == "GROUND" ? "TAXI_IN" : "TAXI", t); r.runway = runway(t); return r }
        if rxT("take ?off|departure", t) { let r = ParseRes("TAKEOFF", t); r.runway = runway(t); return r }
        if rxT("\\bland(ing)?\\b", t) { return ParseRes("LANDING", t) }
        if rxT("vector", t) { return ParseRes("VECTORS", t) }
        if rxT("climb|higher|flight ?level", t) { let r = ParseRes("CLIMB", t); r.alt = alt(t); return r }
        if rxT("frequency|contact|switch|hand ?off|change over", t) { return ParseRes("FREQ_CHANGE", t) }
        return ParseRes("UNKNOWN", t)
    }
    // 복창 검사
    func checkReadback(_ t: String, _ P: ATCPending) -> ReadbackChk {
        func R(_ s: String) -> String { return s.lowercased() }
        func strip(_ s: String) -> String { return s.filter { !$0.isWhitespace } }
        func has(_ s: String) -> Bool { return strip(t).contains(strip(R(s))) }
        if let rw = P.runway, !rw.isEmpty {
            let r = runway(t)
            if let r = r, R(r) != R(rw) { return ReadbackChk(ok: false, why: "runway is " + rw + ", read back again.", ko: "활주로 불일치") }
            if r == nil && !has(rw) { return ReadbackChk(ok: false, why: "read back runway " + rw + ".", ko: "활주로 복창 누락") }
        }
        if let pf = P.freq, pf != 0 {
            let f = freq(t)
            if let f = f, abs(f - pf) > 0.004 { return ReadbackChk(ok: false, why: "frequency is " + toFixed(pf, 3) + ", read back again.", ko: "주파수 불일치") }
            if f == nil && !rxT("wilco|roger", t) { return ReadbackChk(ok: false, why: "read back frequency " + toFixed(pf, 3) + ".", ko: "주파수 복창 누락") }
        }
        if let pa = P.alt, pa != 0 {
            let a = alt(t)
            if let a = a, a != 0, a != pa { return ReadbackChk(ok: false, why: "altitude is " + (pa >= 18000 ? "flight level " + jsNumberString(pa / 100) : jsNumberString(pa) + " feet") + ", read back again.", ko: "고도 불일치") }
            if (a == nil || a == 0) && !rxT("wilco|roger", t) { return ReadbackChk(ok: false, why: "read back altitude.", ko: "고도 복창 누락") }
        }
        if let pg = P.gate, !pg.isEmpty, rxT("gate", t) {
            let g = rxExec("gate (\\w+)", t).map { jg($0, 1) }
            if let g = g, !g.isEmpty, R(g) != R(pg) { return ReadbackChk(ok: false, why: "gate is " + pg + ", read back again.", ko: "게이트 불일치") }
        }
        return ReadbackChk(ok: true)
    }
}
let Parser = ParserT()

/* ---------------- 추가 요청 처리 ---------------- */
func comm04_initHandles() {
    ATCController.HANDLES["GROUND"]!.append(contentsOf: ["STARTUP", "PROGRESSIVE"]); ATCController.HANDLES["APPROACH"]!.append("VECTORS")
    for (k, c) in CTRL { c.handles = ATCController.HANDLES[k] ?? [] }
}
func simple(_ type: String, _ text: String) -> ATCCheck {
    let L = ATCLogic, cn = L.connection(); if !T.on { return ATCCheck(ok: false, reason: "off") }
    if cn == "RANGE" { A.sys("응답 없음 — " + A.stationLabel() + " 수신 범위 밖"); return ATCCheck(ok: false) }; if cn != "OK" { return ATCCheck(ok: false) }
    A.pilot(text); if T.busy { A.atc("Station calling, standby.", nil); return ATCCheck(ok: false) }
    let c = A.controllers[T.station]!
    if !["RADIO_CHECK", "SAYAGAIN"].contains(type) && !c.canHandle(type) {
        let to = type == "VECTORS" ? "APPROACH" : "GROUND"
        A.later { A.atc("Contact " + ATCData.callAp(L.apFor(to), A.controllers[to]!) + " on " + toFixed(T.freqOf(to, L.apFor(to)), 3) + " for that request.", nil) }; return ATCCheck(ok: false)
    }
    A.later {
        switch type {
        case "RADIO_CHECK": A.atc("read you five by five.", nil)
        case "SAYAGAIN":
            let last = T.log.reversed().first { $0.from == "ATC" && $0.stn == T.station && !rxT("say again|Station calling", $0.text, ci: true) }
            if let last = last { if let r = last.text.range(of: ", "), last.text.distance(from: last.text.startIndex, to: r.lowerBound) > 0 { A.atc(String(last.text[r.upperBound...]), nil) } else { A.atc(last.text, nil) } } else { A.atc("no further instructions.", nil) }
        case "STARTUP":
            if st.air || !["PARKED", "PUSHBACK_CLEARED"].contains(T.state) { A.atc("Unable, start-up not available.", nil); break }
            let p = ATCPending("STARTUP"); p.next = nil; p.text = "start-up approved. Advise ready for pushback."; p.rb = "Start-up approved"; p.station = T.station; p.t = dateNow(); T.pending = p; A.atc(p.text, nil)
        case "VECTORS":
            if !st.air || T.state != "APPROACH" { A.atc("Unable, vectors not available.", nil); break }
            let a = RWY.arrival(ATCAC.dstIx()), r = a.rw, p = P.position, fz = r.z + (a.north ? 1 : -1) * (r.len / 2 + 8000)
            let hb = Double(jsRound(jsMod(atan2(r.x - p.x, -(fz - p.z)) * 57.2958 + 360, 360) / 5)) * 5
            var h = jsMod(hb, 360); if h == 0 { h = 360 }
            let hs = padStart(jsNumberString(h), 3, "0")
            let pp = ATCPending("VECTORS"); pp.next = nil; pp.text = "fly heading " + hs + ", vectors for runway " + a.name + "."; pp.rb = "Heading " + hs; pp.hdg = h; pp.runway = nil; pp.station = T.station; pp.t = dateNow(); T.pending = pp; A.atc(pp.text, nil)
        case "PROGRESSIVE":
            guard let R = TaxiGuide.route, ["TAXI_CLEARED", "TAXIING", "GROUND"].contains(T.state) else { A.atc("Unable progressive taxi, no taxi clearance active.", nil); break }
            let nx = TaxiGuide.next, h = R.holds.first
            if let nx = nx, nx.dir != "STRAIGHT" { A.atc("progressive taxi: turn " + nx.dir.lowercased() + " onto " + (nx.onto ?? "") + " in " + jsNumberString(Swift.max(0, jsRound(nx.s - TaxiGuide.s))) + " meters.", nil) }
            else if let h = h { A.atc("progressive taxi: continue straight, hold short of runway " + (h.runway ?? "") + " in " + jsNumberString(Swift.max(0, jsRound(h.s - TaxiGuide.s))) + " meters.", nil) }
            else { A.atc("progressive taxi: continue to gate " + (R.gate ?? "") + ", " + jsNumberString(Swift.max(0, jsRound(R.length - TaxiGuide.s))) + " meters.", nil) }
        default: break
        }
    }
    return ATCCheck(ok: true)
}

/* ---------------- ATCComm ---------------- */
struct SendRes { var ok: Bool, msg: String? = nil, type: String? = nil, p: ParseRes? = nil, warn = false }
final class TplItem { var text: String, type: String, ok: Bool, why: String, pref: Bool, top = false, sc = 0.0, hl: [(Int, Int)]? = nil
    init(_ text: String, _ type: String, _ ok: Bool, _ why: String, _ pref: Bool) { self.text = text; self.type = type; self.ok = ok; self.why = why; self.pref = pref } }
enum WhyV { case yes, no, text(String) }
struct CommCtx { var s: String, stn: String, air: Bool, gate: String?, rwy: String?, arr: String?, alt: Double, dg: String?, pending: ATCPending?, ok: Bool }

final class ATCCommT {
    var muted = lsG(LSC_mute) == "1", ko = lsG(LSC_ko) != "0", flt = lsG(LSC_flt) == "1"
    let speech = SP, mic = MIC, parser = Parser
    var _sv: TimerID? = nil
    func setMute(_ v: Bool) { muted = v; lsS(LSC_mute, v ? "1" : "0"); if v { SP.stop() }; UIc.tb() }
    func setKo(_ v: Bool) { ko = v; lsS(LSC_ko, v ? "1" : "0"); T.viewRev = Double(Int(T.viewRev) + 1); UIc.tb() }
    func setFilter(_ v: Bool) { flt = v; lsS(LSC_flt, v ? "1" : "0"); T.viewRev = Double(Int(T.viewRev) + 1); UIc.tb() }
    func hint(_ t: String, _ c: String) { UIc.hint(t, c) }
    // 전송 전 유효성 검사
    func validate(_ text: String) -> SendRes {
        if !T.on { return SendRes(ok: false, msg: "ATC가 꺼져 있어요") }; if !AC_OK() { return SendRes(ok: false, msg: "비행 중에만 교신할 수 있어요") }
        let p = Parser.parse(text); if p.type == "EMPTY" { return SendRes(ok: false, msg: "") }
        if p.type == "UNKNOWN" { return SendRes(ok: false, msg: "인식할 수 없는 요청 — 추천 문장을 사용하세요", type: p.type) }
        if p.type == "READBACK" { return SendRes(ok: true, msg: "복창: " + T.pending!.type, p: p) }
        let act = ATCLogic.actions().first { $0.type == p.type }, simpleT = ["RADIO_CHECK", "SAYAGAIN", "STARTUP", "VECTORS", "PROGRESSIVE"].contains(p.type)
        if !simpleT && act == nil && !A.controllers[T.station]!.canHandle(p.type) { return SendRes(ok: true, msg: "현재 관제소(" + A.controllers[T.station]!.short + ") 담당이 아님 — 관제사가 이관을 지시할 수 있어요", p: p, warn: true) }
        if let a = act, let w = a.why, !w.isEmpty { return SendRes(ok: true, msg: "현재 상태에서 거부될 수 있음: " + w, p: p, warn: true) }
        return SendRes(ok: true, msg: "전송 가능", p: p)
    }
    lazy var send: (String) -> SendRes = { [unowned self] t in self.sendBase(t) }
    func sendBase(_ text0: String) -> SendRes {
        let text = text0.trimmingCharacters(in: .whitespacesAndNewlines); let v = validate(text)
        if !v.ok { hint(v.msg ?? "", (v.msg ?? "").isEmpty ? "" : "bad"); return v }
        let p = v.p!; var r: ATCCheck? = nil
        if p.type == "READBACK" {
            let c = T.pending!, chk = Parser.checkReadback(p.t, c)
            if !chk.ok { A.pilot(text); A.later { A.atc("negative, " + chk.why, nil) }; hint("복창 오류: " + chk.ko, "bad"); return SendRes(ok: false) }
            r = A.request("READBACK", ["text": text])
        } else if ["RADIO_CHECK", "SAYAGAIN", "STARTUP", "VECTORS", "PROGRESSIVE"].contains(p.type) { r = simple(p.type, text) }
        else { if p.type == "CLIMB" { A._opt = p.alt }; r = A.request(p.type, ["text": text]) }
        hint(r != nil && r!.ok ? "전송됨" : "전송됨 (관제사 응답 확인)", r != nil && r!.ok ? "ok" : "")
        UIc.setInput("", true); UIc.sugg(); return SendRes(ok: r?.ok ?? false)
    }
    // 상황별 추천 문장
    func ctx() -> CommCtx {
        let ok = AC_OK(); let gate: String? = ok && st.gate != nil ? st.gate!.n : nil
        var rwy: String? = nil; if let cr = T.clearance?.runway, !cr.isEmpty { rwy = cr } else if ok { rwy = RWY.departure(T.airport, ATCAC.dstIx()).name }
        let arr: String? = ok && st.air ? RWY.arrival(ATCAC.dstIx()).name : nil, alt = ok ? Double(jsRound(ATCAC.altFt() / 1000)) * 1000 : 0
        var dg: String? = nil; if ok && T.state == "GROUND" { dg = tgGate()?.n }
        return CommCtx(s: T.state, stn: T.station, air: ok && st.air, gate: gate, rwy: rwy, arr: arr, alt: alt, dg: dg, pending: T.pending, ok: ok)
    }
    lazy var templates: () -> [TplItem] = { [unowned self] in self.templatesBase() }   // 06-wx-path 가 감싼다
    func templatesBase() -> [TplItem] {
        let c = ctx(), A2 = ATCLogic.actions(), S = c.s; var out: [TplItem] = []
        func av(_ t: String) -> WhyV { if let a = A2.first(where: { $0.type == t }) { if let w = a.why, !w.isEmpty { return .text(w) }; return .yes }; return .no }
        func nn(_ s: String?) -> String { return s ?? "null" }
        func add(_ text0: String, _ type: String, _ pref: Bool, _ why: WhyV? = nil) {
            let text = text0.trimmingCharacters(in: .whitespacesAndNewlines)
            if rxT("\\{|null|undefined", text) || out.contains(where: { $0.text == text }) { return }
            let a = why ?? av(type); var ok = false, w = ""
            switch a { case .yes: ok = true; w = ""; case .no: w = "현재 단계에서 사용 불가"; case .text(let s): w = s.isEmpty ? "현재 단계에서 사용 불가" : s }
            out.append(TplItem(text, type, ok, w, pref))
        }
        if let pd = c.pending, !pd.rb.isEmpty {
            let it = TplItem(pd.rb, "READBACK", true, "", true); it.top = true; out.append(it)
            if pd.type != "TAXI" && pd.type != "TAXI_REVISE" { out.append(TplItem("Wilco", "READBACK", true, "", true)) }
        }
        add("Request pushback", "PUSHBACK", S == "PARKED"); add("Request pushback from gate " + nn(c.gate), "PUSHBACK", S == "PARKED"); add("Request pushback and start-up", "PUSHBACK", S == "PARKED")
        add("Request start-up", "STARTUP", S == "PARKED", c.stn == "GROUND" && !c.air && ["PARKED", "PUSHBACK_CLEARED"].contains(S) ? .yes : .text("GROUND · 주기 중에만"))
        add("Request taxi", "TAXI", S == "PUSHBACK_CLEARED"); add("Request taxi to runway " + nn(c.rwy), "TAXI", S == "PUSHBACK_CLEARED"); add("Ready for taxi", "TAXI", S == "PUSHBACK_CLEARED")
        add("Request taxi to gate", "TAXI_IN", S == "GROUND"); add("Request taxi to gate " + (c.dg ?? ""), "TAXI_IN", S == "GROUND")
        add("Request taxi route revision", "TAXI_REVISE", S == "TAXIING" || S == "TAXI_CLEARED")
        add("Request progressive taxi", "PROGRESSIVE", S == "TAXIING" || S == "TAXI_CLEARED", c.stn == "GROUND" && TaxiGuide.route != nil ? .yes : .text("택싱 경로 허가 후"))
        add("Ready for departure", "TAKEOFF", S == "HOLD_SHORT"); add("Ready for takeoff", "TAKEOFF", S == "HOLD_SHORT"); add("Ready for departure runway " + nn(c.rwy), "TAKEOFF", S == "HOLD_SHORT"); add("Request takeoff", "TAKEOFF", S == "HOLD_SHORT")
        add("Request climb", "CLIMB", c.air && ["AIRBORNE", "DEPARTURE", "CENTER"].contains(S))
        if c.air { for d in [2000.0, 4000.0] { let a2 = c.alt + d; add("Request climb to " + (a2 >= 18000 ? "flight level " + jsNumberString(a2 / 100) : jsNumberString(a2) + " feet"), "CLIMB", ["DEPARTURE", "CENTER"].contains(S)) } }
        add("Request landing", "LANDING", S == "APPROACH"); add("Request landing runway " + nn(c.arr), "LANDING", S == "APPROACH")
        add("Request vectors", "VECTORS", S == "APPROACH", c.stn == "APPROACH" && S == "APPROACH" ? .yes : .text("APPROACH 관제 중에만"))
        add("Request frequency change", "FREQ_CHANGE", T.expected != nil && T.expected! != T.station)
        add("Radio check", "RADIO_CHECK", false, .yes); add("Say again", "SAYAGAIN", false, .yes)
        return out
    }
    func suggest(_ input: String) -> [TplItem] {
        let q = Parser.norm(input), qt = q.split(separator: " ").map(String.init), L2 = templates(); var res: [TplItem] = []
        for it in L2 {
            let low = it.text.lowercased(); var sc = 0.0; var hl: [(Int, Int)]? = nil
            if q.isEmpty { if !(it.pref && it.ok) && !it.top { continue }; sc = 10 }
            else if low.hasPrefix(input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) { sc = 100; hl = [(0, (input.trimmingCharacters(in: .whitespacesAndNewlines) as NSString).length)] }
            else {
                let ws = rxAll("\\S+", low); var wi = 0; var h: [(Int, Int)]? = []
                for tk in qt {
                    var f = false
                    while wi < ws.count {
                        let w = rxReplace(ws[wi].0, "[^a-z0-9.\\-]") { _ in "" }
                        if Parser.norm(w).hasPrefix(tk) || w.hasPrefix(tk) { h!.append((ws[wi].1, Swift.min((tk as NSString).length, (ws[wi].0 as NSString).length))); wi += 1; f = true; break }
                        wi += 1
                    }
                    if !f { h = nil; break }
                }
                if h == nil { continue }; hl = h; sc = 60
            }
            if it.ok { sc += 50 }; if it.pref { sc += 30 }; if it.top { sc += 200 }; sc -= Double(it.text.count) * 0.05
            it.sc = sc; it.hl = hl; res.append(it)
        }
        res = res.enumerated().sorted { $0.element.sc != $1.element.sc ? $0.element.sc > $1.element.sc : $0.offset < $1.offset }.map { $0.element }
        return Array(res.prefix(7))
    }
    // 교신 기록 저장 / 복원
    func save() {
        clearTimeout(_sv)
        _sv = setTimeout({
            let arr: [[String: Any]] = T.log.suffix(120).map { m in var d: [String: Any] = ["t": m.t, "from": m.from, "stn": m.stn, "fq": m.fq, "text": m.text]; if m.old { d["old"] = 1 }; return d }
            if let data = try? JSONSerialization.data(withJSONObject: arr), let s = String(data: data, encoding: .utf8) { lsS(LSC_log, s) }
        }, 1500)
    }
    func restore() {
        guard let raw = lsG(LSC_log), let data = raw.data(using: .utf8), let a = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]], !a.isEmpty else { return }
        var ls: [ATCLogE] = []
        for m in a { guard let tx = m["text"] as? String, !tx.isEmpty else { continue }
            let e = ATCLogE((m["t"] as? Double) ?? 0, (m["from"] as? String) ?? "", (m["stn"] as? String) ?? "", (m["fq"] as? Double) ?? 0, tx); e.old = true; ls.append(e) }
        let mk = ATCLogE(dateNow(), "SYS", T.station, 0, "— 이전 교신 기록 (저장됨) —"); mk.old = true; ls.append(mk)
        T.log.insert(contentsOf: ls, at: 0)
    }
}
let ATCComm = ATCCommT()

/* ---------------- UI ---------------- */
final class UIcT {
    var el: [String: El] = [:], items: [TplItem] = [], ai = -1, open = false
    func initU() -> Bool {
        guard let ab = document.querySelector("#atcP .ab"), let rq = document.getElementById("atcRq") else { return false }; _ = ab
        let d = document.createElement("div"); d.id = "atcCm"
        d.innerHTML = "<div class=\"tb\"><button id=\"atcMute\" title=\"관제 음성 켜기/끄기\"></button><button id=\"atcKo\" title=\"한국어 번역 표시\"></button><button id=\"atcFlt\" title=\"교신 기록: 전체 / 현재 주파수\"></button></div>"
            + "<div class=\"ir\"><button id=\"atcMic\" title=\"음성 입력 (영어)\" aria-label=\"음성 입력\"></button><input id=\"atcIn\" type=\"text\" autocomplete=\"off\" autocapitalize=\"off\" spellcheck=\"false\" enterkeyhint=\"send\" placeholder=\"교신 입력 (예: request taxi)\"><button id=\"atcSend\" title=\"전송\" aria-label=\"전송\"></button></div>"
            + "<div id=\"atcSg\" role=\"listbox\"></div><div id=\"atcHint\"></div>"
        rq.parent?.insertBefore(d, rq)
        for k in ["atcMute", "atcKo", "atcFlt", "atcMic", "atcIn", "atcSend", "atcSg", "atcHint"] { if let e = document.getElementById(k) { el[k] = e } }
        let E = el
        E["atcMic"]!.innerHTML = ATCIcon("mic"); E["atcSend"]!.innerHTML = ATCIcon("send") + "<span> 전송</span>"
        if SR == nil { E["atcMic"]!.disabled = true; E["atcMic"]!.title = "이 브라우저는 음성 인식 미지원 — 텍스트로 입력하세요" }
        E["atcMute"]!.onclick = { _ in ATCComm.setMute(!ATCComm.muted) }; E["atcKo"]!.onclick = { _ in ATCComm.setKo(!ATCComm.ko) }; E["atcFlt"]!.onclick = { _ in ATCComm.setFilter(!ATCComm.flt) }
        E["atcMic"]!.onclick = { _ in snd.initAudio(); MIC.start() }
        let inp = E["atcIn"]!
        E["atcSend"]!.onclick = { _ in snd.initAudio(); _ = ATCComm.send(inp.value); inp.focus() }
        inp.addEventListener("input") { _ in self.sugg(true); self.live() }
        inp.addEventListener("focus") { _ in self.sugg(true) }
        inp.addEventListener("blur") { _ in setTimeout({ self.close() }, 180) }
        // 기존 비행 단축키로 새지 않도록 입력창 키 이벤트는 여기서 멈춘다
        for ev in ["keyup", "keypress"] { inp.addEventListener(ev) { e in e.stopPropagation() } }
        inp.addEventListener("keydown") { e in
            e.stopPropagation(); let k = e.key
            if k == "ArrowDown" || k == "ArrowUp" { if !self.open { self.sugg(true) }; self.move(k == "ArrowDown" ? 1 : -1); e.preventDefault(); return }
            if k == "Escape" { if self.open { self.close(); e.preventDefault() } else { inp.blur() }; return }
            if k == "Enter" {
                e.preventDefault(); if self.open && self.ai >= 0 { self.pick(self.ai); return }
                if !self.open { snd.initAudio(); _ = ATCComm.send(inp.value) } else { self.close() }; return
            }
            if k == "Tab" && self.open && self.ai >= 0 { e.preventDefault(); self.pick(self.ai) }
        }
        E["atcSg"]!.addEventListener("mousedown") { e in e.preventDefault() }
        E["atcSg"]!.addEventListener("click") { e in if let it = e.target?.closest("[data-i]") { self.pick(Int(it.dataset["i"] ?? "") ?? -1) } }
        tb(); return true
    }
    func tb() {
        let E = el; guard let mute = E["atcMute"], let koB = E["atcKo"], let fltB = E["atcFlt"] else { return }
        mute.innerHTML = ATCComm.muted ? ATCIcon("spkOff") + " 음성 꺼짐" : ATCIcon("spk") + " 관제 음성"; mute.classList.toggle("on", !ATCComm.muted)
        koB.innerHTML = ATCIcon("lang") + (ATCComm.ko ? " 한/EN" : " EN"); koB.classList.toggle("on", ATCComm.ko)
        fltB.innerHTML = ATCIcon(ATCComm.flt ? "radio" : "list") + (ATCComm.flt ? " 현재 주파수" : " 전체 기록"); fltB.classList.toggle("on", ATCComm.flt)
    }
    func hint(_ t: String, _ c: String) { guard let h = el["atcHint"] else { return }; h.textContent = t; h.className = c }
    func live() {
        let v = el["atcIn"]!.value; if v.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { hint("", ""); return }
        let r = ATCComm.validate(v)
        if !r.ok && r.type == "UNKNOWN" && items.contains(where: { $0.ok }) { hint("추천 문장을 고르세요 (방향키 · Enter)", ""); return }
        if !r.ok && r.type == "UNKNOWN" && !items.isEmpty { hint("추천 문장이 현재 단계에서 모두 사용 불가 (회색 항목에 사유 표시)", "bad"); return }
        hint(r.msg ?? "", r.ok ? (r.warn ? "bad" : "ok") : "bad")
    }
    func mic(_ on: Bool) { if let b = el["atcMic"] { b.classList.toggle("rec", on) } }
    func setInput(_ v: String, _ final: Bool) { guard let i = el["atcIn"] else { return }; i.value = v; i.style["color"] = final ? "" : "#8aa0b3"; if final { live() } }
    func sugg(_ show: Bool? = nil) {
        let E = el; guard let sg = E["atcSg"], let inp = E["atcIn"] else { return }
        if !T.on { close(); return }; let v = inp.value; if show == nil && !open { return }
        items = ATCComm.suggest(v); if items.isEmpty || (document.activeElement !== inp && show != true) { close(); return }
        func esc(_ s: String) -> String { return s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;") }
        var h = ""
        for (i, it) in items.enumerated() {
            var s = "", p = 0; let ns = it.text as NSString
            for (a, l) in it.hl ?? [] { s += esc(ns.substring(with: NSRange(location: p, length: a - p))) + "<mark>" + esc(ns.substring(with: NSRange(location: a, length: l))) + "</mark>"; p = a + l }
            s += esc(ns.substring(from: p))
            let k = ATCComm.ko ? KO_BODY(it.text) : nil
            h += "<div data-i=\"" + String(i) + "\" role=\"option\" class=\"" + (it.ok ? "" : "dis") + "\" title=\"" + esc(it.why) + "\"><span>" + s + "</span><small>" + esc(it.ok ? (k ?? "") : (it.why.isEmpty ? "불가" : it.why)) + "</small></div>"
        }
        sg.innerHTML = h
        ai = items.firstIndex { $0.ok } ?? -1; sg.classList.add("open"); open = true; hl()
    }
    func hl() {
        guard let sg = el["atcSg"] else { return }
        for (i, d) in sg.kids.enumerated() { d.classList.toggle("on", i == ai) }
        if ai >= 0 && ai < sg.kids.count { sg.kids[ai].scrollIntoView() }
    }
    func move(_ d: Int) {
        if items.isEmpty { return }; var i = ai
        for _ in 0..<items.count { i = (i + d + items.count) % items.count; if items[i].ok { break } }
        ai = i; hl()
    }
    func pick(_ i: Int) {
        guard i >= 0 && i < items.count else { return }; let it = items[i]; if !it.ok { return }
        setInput(it.text, true); close(); el["atcIn"]!.focus(); hint("선택됨 — 전송 버튼(또는 Enter)으로 보내세요", "ok") // 선택만으로 전송하지 않음
    }
    func close() { el["atcSg"]?.classList.remove("open"); open = false; ai = -1 }
}
let UIc = UIcT()

func atc04_init() {
    comm04_initHandles()
    // CLIMB: 요청 고도 반영
    let _respond = A.respond
    A.respond = { type, prev, r in
        if type == "CLIMB", let oa = A._opt, oa != 0 {
            let cur = ATCAC.altFt(), a = Double(jsRound(oa / 100)) * 100; A._opt = nil
            if a <= cur + 300 || a > 41000 { A.atc(a > 41000 ? "Unable, maximum flight level 410." : "Unable, requested altitude below present altitude.", nil); return }
            let fl = a >= 18000 ? "flight level " + jsNumberString(a / 100) : jsNumberString(a) + " feet"
            let p = ATCPending("CLIMB"); p.next = nil; p.alt = a; p.text = "climb and maintain " + fl + "."; p.rb = "Climb and maintain " + fl; p.station = T.station; p.t = dateNow(); T.pending = p
            A.atc(p.text, nil); A.emit("clearance", ["pending": p]); return
        }
        A._opt = nil; _respond(type, prev, r)
    }
    // 관제사 메시지 → 음성
    let _atc = A.atc
    A.atc = { text, stn in
        _atc(text, stn)
        if let m = T.log.last, m.from == "ATC" {
            let pr = rxT("negative|hold position|unable|incursion|stop", m.text, ci: true) ? 3 : rxT("cleared|taxi to|contact|climb|heading|hold short", m.text, ci: true) ? 2 : 1
            SP.enqueue(m.text, m.stn, pr)
        }
        ATCComm.save()
    }
    let _pilot = A.pilot; A.pilot = { t in _pilot(t); ATCComm.save() }
    let _sys = A.sys; A.sys = { t in _sys(t); ATCComm.save() }
    A.on("power") { d in if (d["on"] as? Bool) != true { SP.stop(); MIC.stop() }; UIc.tb() }
    // 기록 표시 (번역 · 주파수 필터)
    atcLogView = { log, esc in
        let fq = T.freqOf(T.station, T.airport); var L2 = log
        if ATCComm.flt { L2 = log.filter { ($0.from != "ATC" && $0.from != "PILOT") || abs($0.fq - fq) < 0.001 } }
        L2 = Array(L2.suffix(40)); if L2.isEmpty { return "<div class=\"S\">교신 기록 없음</div>" }
        return L2.map { m -> String in
            let cls = m.from == "ATC" ? "A" : m.from == "PILOT" ? "P" : m.from == "WARN" ? "W" : "S"
            let who = m.from == "ATC" ? (A.controllers[m.stn]?.short ?? m.stn) : m.from == "PILOT" ? "PLT" : m.from == "WARN" ? "!" : "SYS"
            let k = ATCComm.ko ? atcTranslate(m) : nil
            return "<div class=\"" + cls + "\"" + (m.old ? " style=\"opacity:.6\"" : "") + "><i>" + who + ((m.from == "ATC" || m.from == "PILOT") && m.fq != 0 ? " " + toFixed(m.fq, 1) : "") + "</i>" + esc(m.text) + (k != nil ? "<span class=\"ko\">" + esc(k!) + "</span>" : "") + "</div>"
        }.joined()
    }
    ATCComm.restore(); _ = UIc.initU(); T.viewRev = Double(Int(T.viewRev) + 1)
    A.on("state") { _ in if UIc.open { UIc.sugg() } }; A.on("clearance") { _ in if UIc.open { UIc.sugg() } }
    print("[COMM] ready · speech in:", SR != nil, "· speech out:", true)
}
