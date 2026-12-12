// js/ext/20-pad-os.js: Flight Pad OS: 실제 태블릿 OS 스타일 홈 · 앱 아이콘(자체 SVG 픽토그램)
// 기능: 마지막 선택 기억 · 가까운 공항 버튼 · 예상 비행 시간(기종별 순항 속도) · 탑승 이력 앱(최근 5건)
//       · 알림 배지(탑승 대기/도착 임박) · 설정 앱(밝은 테마·글자 크기)
// 기존 tabRender/tabAct/tabSelInit/settle 은 감싸기만 하고 원래 동작은 그대로 호출.
import Foundation

func padF0(_ n: Double) -> String { return toLocale(jsRound(n)) }
/* ---------- 기종별 순항 속도 (m/s) ----------
 코드에 기종별 순항 속도 값은 없고, 오토파일럿 기본 목표 속도 ap.spdT=125 m/s(≈243kt)와
 체크리스트 "순항 속도 220~300kt" 범위만 있음 → 표준형은 AP 기본값, 소형/대형은 그 범위 안에서 정한 값(가상). */
let PAD_CRZ: [Double] = [125, 116, 136]
func padAcType() -> ACTItem { let i = ACI >> 1; return i < ACT.count ? ACT[i] : ACT[0] }
struct FlightTimeRes { var air: Double, block: Double, kt: Double, d: Double }
func padFlightTime(_ a: Int, _ b: Int) -> FlightTimeRes? {
    guard a >= 0 && a < RW.count && b >= 0 && b < RW.count else { return nil }
    let A = RW[a], B = RW[b], d = hypot(A.x - B.x, A.z - B.z, 0), crz = padAcType().crz ?? 125
    let air = d * 1.15 / crz + 240   /* 경로 굴곡 15% + 상승·강하·접근 4분 */
    return FlightTimeRes(air: air, block: air + 360, kt: jsRound(crz * 1.944), d: d)
}
var PAD_ETA: (Int, Int) -> FlightTimeRes? = { a, b in padFlightTime(a, b) }
func padMmss(_ s: Double) -> String { let m = jsRound(s / 60); return m < 60 ? "약 " + jsNumberString(m) + "분" : "약 " + jsNumberString((m / 60).rounded(.down)) + "시간 " + jsNumberString(jsMod(m, 60)) + "분" }

/* ---------- 탑승 이력 ---------- */
final class HistE {
    var t = 0.0, a = 0, b = 0, an = "", bn = "", pax = 0.0, fare = 0.0, fee = 0.0, fuel = 0.0, gate = 0.0, svc = 0.0, ops = 0.0, bonus = 0.0, net = 0.0, ac = "", no = ""
    func dict() -> [String: Any] { return ["t": t, "a": a, "b": b, "an": an, "bn": bn, "pax": pax, "fare": fare, "fee": fee, "fuel": fuel, "gate": gate, "svc": svc, "ops": ops, "bonus": bonus, "net": net, "ac": ac, "no": no] }
    static func from(_ d: [String: Any]) -> HistE {
        let e = HistE(); func n(_ k: String) -> Double { return (d[k] as? NSNumber)?.doubleValue ?? 0 }
        e.t = n("t"); e.a = Int(n("a")); e.b = Int(n("b")); e.an = (d["an"] as? String) ?? ""; e.bn = (d["bn"] as? String) ?? ""; e.pax = n("pax"); e.fare = n("fare"); e.fee = n("fee"); e.fuel = n("fuel")
        e.gate = n("gate"); e.svc = n("svc"); e.ops = n("ops"); e.bonus = n("bonus"); e.net = n("net"); e.ac = (d["ac"] as? String) ?? ""; e.no = (d["no"] as? String) ?? ""; return e
    }
}
final class PadHistT {
    var list: [HistE] = { if let a = jsonParse(lsG("sim_hist")) as? [[String: Any]] { return a.map { HistE.from($0) } }; return [] }()
    var unseen = false
    func add(_ e: HistE) {
        list.insert(e, at: 0); if list.count > 30 { list.removeLast(list.count - 30) }
        lsS("sim_hist", jsonStringify(list.map { $0.dict() })); unseen = true; padBadge()
    }
}
let PAD_HIST = PadHistT()
/* ---------- 설정 ---------- */
final class PadSetT {
    var theme = lsG("pad_theme") ?? "dark", fs: Double = { let v = lsG("pad_fs"); return v != nil && !v!.isEmpty ? (Double(v!) ?? 1) : 1 }()
    func apply() {
        guard let s = gid("tabS") else { return }
        _ = s.classList.toggle("lt", theme == "light" || (theme == "auto" && !(SKT.h < 6.5 || SKT.h > 19)))
        s.style.setProperty("--fz", jsNumberString(fs))
    }
    func set(_ k: String, _ v: String) {
        if k == "theme" { theme = v } else if k == "fs" { fs = Double(v) ?? 1 }
        lsS(k == "theme" ? "pad_theme" : "pad_fs", v); apply(); tabRender()
    }
}
let PAD_SET = PadSetT()

/* ---------- 상태 / 배지 ---------- */
struct PadState { var k: String, t: String, d: String }
func padState() -> PadState? {
    guard let bk = BK else { return nil }
    if bk.on == 0 { return PadState(k: "board", t: "탑승 대기", d: RW[bk.dep].sn + (bk.gt != nil ? " 게이트 " + bk.gt!.n : "") + "에서 승객이 기다려요") }
    let o: XZPos = bk.tgg ?? RW[bk.tg], d = hypot(P.position.x - o.x, P.position.z - o.z, 0)
    if d < 7000 { return PadState(k: "arr", t: "도착 임박", d: RW[bk.tg].sn + "까지 " + (d < 1000 ? jsNumberString(jsRound(d)) + " m" : toFixed(d / 1000, 1) + " km")) }
    return nil
}
func padBadge() {
    let s = padState(); if let tb = gid("tbt") { _ = tb.classList.toggle("bdg", s != nil || PAD_HIST.unseen); _ = tb.classList.toggle("arr", s != nil && s!.k == "arr") }
}

/* ---------- 아이콘 (자체 픽토그램) ---------- */
func padSV(_ p: String, _ sw: String = "1.9") -> String { return "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"" + sw + "\" stroke-linecap=\"round\" stroke-linejoin=\"round\">" + p + "</svg>" }
let PAD_IC: [String: String] = [
    "book": padSV(#"<path d="M2.5 13.5l7.5-2V5a1.5 1.5 0 013 0v6.5l8 3v2l-8-1.6V19l2 1.5V22L12 21l-3 1v-1.5l2-1.5v-4.1l-8.5 1.6z" fill="currentColor" stroke="none"/>"#),
    "pass": padSV(#"<rect x="3" y="5" width="18" height="14" rx="2.5"/><path d="M15 5v14" stroke-dasharray="2 2"/><path d="M6.5 10h5M6.5 13.5h3.5"/>"#),
    "gops": padSV(#"<path d="M3 15h11V8h3.5l3 4v3H22"/><circle cx="7" cy="17" r="2"/><circle cx="17" cy="17" r="2"/><path d="M3 15V9h7v6"/>"#),
    "map": padSV(#"<path d="M9 4L3 6.5v13.5L9 17.5l6 2.5 6-2.5V4l-6 2.5z"/><path d="M9 4v13.5M15 6.5V20"/>"#),
    "hist": padSV(#"<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/><path d="M3.5 12H1.8M3.8 7.5L2.6 6.6"/>"#),
    "wx": padSV(#"<circle cx="8.5" cy="8.5" r="3"/><path d="M8.5 2.5v1.3M2.5 8.5h1.3M4.3 4.3l.9.9M12.7 4.3l-.9.9"/><path d="M9 19h9a3.5 3.5 0 00.3-7A5 5 0 009 13a3 3 0 000 6z"/>"#),
    "mcdu": padSV(#"<rect x="4" y="2.5" width="16" height="19" rx="2"/><rect x="7" y="5" width="10" height="6.5" rx=".8"/><path d="M7.5 14.5h.01M10.5 14.5h.01M13.5 14.5h.01M16.5 14.5h.01M7.5 17.5h.01M10.5 17.5h.01M13.5 17.5h.01M16.5 17.5h.01" stroke-width="2.6"/>"#),
    "set": padSV(#"<circle cx="12" cy="12" r="3"/><path d="M12 2.5l1.6 2.6 3-.6.6 3 2.6 1.6-1.3 2.9 1.3 2.9-2.6 1.6-.6 3-3-.6L12 21.5l-1.6-2.6-3 .6-.6-3-2.6-1.6L5.5 12 4.2 9.1l2.6-1.6.6-3 3 .6z"/>"#),
    "back": padSV(#"<path d="M15 5l-7 7 7 7"/>"#, "2.4"), "close": padSV(#"<path d="M6 6l12 12M18 6L6 18"/>"#, "2.2"),
    "sig": #"<svg viewBox="0 0 18 12" fill="currentColor"><rect x="0" y="8" width="3" height="4" rx=".8"/><rect x="5" y="5.5" width="3" height="6.5" rx=".8"/><rect x="10" y="3" width="3" height="9" rx=".8"/><rect x="15" y="0" width="3" height="12" rx=".8" opacity=".35"/></svg>"#,
    "wifi": #"<svg viewBox="0 0 16 12" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M1.5 4.5a9.5 9.5 0 0113 0M4 7.3a6 6 0 018 0"/><circle cx="8" cy="10" r="1" fill="currentColor" stroke="none"/></svg>"#,
    "bat": #"<svg viewBox="0 0 26 12"><rect x=".7" y=".7" width="21.6" height="10.6" rx="3" fill="none" stroke="currentColor" stroke-opacity=".5" stroke-width="1.2"/><rect x="2.3" y="2.3" width="15.4" height="7.4" rx="1.6" fill="currentColor"/><path d="M23.8 4v4a2 2 0 000-4z" fill="currentColor" opacity=".5"/></svg>"#,
    "near": padSV(#"<circle cx="12" cy="12" r="7"/><circle cx="12" cy="12" r="2.4" fill="currentColor"/><path d="M12 1.5V5M12 19v3.5M1.5 12H5M19 12h3.5"/>"#),
    "plane": padSV(#"<path d="M2.5 13.5l7.5-2V5a1.5 1.5 0 013 0v6.5l8 3v2l-8-1.6V19l2 1.5V22L12 21l-3 1v-1.5l2-1.5v-4.1l-8.5 1.6z" fill="currentColor" stroke="none"/>"#)]
func ic(_ k: String) -> String { return PAD_IC[k] ?? "undefined" }
let PAD_APPS: [[String]] = [["book", "비행 예약", "#0a84ff", "#5ac8fa"], ["pass", "탑승권", "#ff9f0a", "#ffcc00"], ["gops", "지상조업", "#30d158", "#34c759"], ["map", "공항 지도", "#32ade6", "#64d2ff"],
    ["hist", "탑승 이력", "#5e5ce6", "#bf5af2"], ["wx", "날씨", "#0a84ff", "#7dd3fc"], ["mcdu", "MCDU", "#1c1c1e", "#48484a"], ["set", "설정", "#8e8e93", "#aeaeb2"]]
let PAD_DOCK = ["book", "pass", "map", "set"]
/// dot: nil=없음, ""=점만, 그 외 문자열=배지 글자
func padAppBtn(_ k: String, _ lbl: Bool, _ dot: String?) -> String {
    let a = PAD_APPS.first(where: { $0[0] == k })!
    var s = "<button class=\"app\" " + (k == "mcdu" ? "data-q=\"mcdu\"" : "data-t=\"" + k + "\"") + " aria-label=\"" + a[1] + "\"><i style=\"--a:" + a[2] + ";--b:" + a[3] + "\">" + ic(k)
    if let d = dot { s += "<em>" + d + "</em>" }
    s += "</i>" + (lbl ? "<span>" + a[1] + "</span>" : "") + "</button>"
    return s
}

/* ---------- 프레임 업그레이드 (상태 표시줄 · 버튼 아이콘) ---------- */
func padFrame() {
    guard let s = gid("tabS"), s.userData["_os"] == nil else { return }; s.userData["_os"] = 1; s.classList.add("os")
    if let sb = s.querySelector(".sb") { sb.innerHTML = "<span class=\"ck\"><span id=\"tabT\"></span><i id=\"tabDot\"></i></span><span class=\"isl\"></span><span class=\"ri\">" + ic("sig") + ic("wifi") + "<b id=\"tabBat\">100</b>" + ic("bat") + "</span>" }
    if let bk = gid("tabBk") { bk.innerHTML = ic("back") }
    if let x = s.querySelector(".hd [data-x]") { x.innerHTML = ic("close") }
    PAD_SET.apply()
}
func padHM(_ d: Date) -> String { let c = Calendar.current; return padStart(String(c.component(.hour, from: d)), 2, "0") + ":" + padStart(String(c.component(.minute, from: d)), 2, "0") }
func padStatus() {
    let now = Date(); if let t = gid("tabT") { t.textContent = padHM(now) }
    let s = padState(); if let d = gid("tabDot") { d.className = s != nil ? s!.k : ""; d.title = s != nil ? s!.t : "" }
    if let b = gid("tabBat") { b.textContent = jsNumberString(Swift.max(20, 100 - (performanceNow() / 60000).rounded(.down).truncatingRemainder(dividingBy: 80))) }
}
func padNearest() -> Int { var b = 0, bd = 1e18; for (i, r) in RW.enumerated() { let d = hypot(P.position.x - r.x, P.position.z - r.z, 0); if d < bd { bd = d; b = i } }; return b }
func padGoNearest() {
    if TAB.sel == nil { tabSelInit() }; let S = TAB.sel!, n = padNearest(); S.dep = n; S.dg = 0; if S.tg == n { S.tg = (n + 1) % RW.count; S.tgg = 0 }
    padSaveSel(); toast("가장 가까운 공항: " + RW[n].sn, "g"); tabRender()
}
func padSaveSel() { if let s = TAB.sel { lsS("sim_tabsel", jsonStringify(["dep": s.dep, "dg": s.dg, "tg": s.tg, "tgg": s.tgg])) } }

/* ---------- 내 페이지들 ---------- */
let PAD_TITLE: [String: String] = ["home": "", "hist": "탑승 이력", "set": "설정", "wx": "날씨"]
func padHomeHtml() -> String {
    let now = Date(), s = padState(), days = Array("일월화수목금토"), cal = Calendar.current
    let date = String(cal.component(.month, from: now)) + "월 " + String(cal.component(.day, from: now)) + "일 " + String(days[cal.component(.weekday, from: now) - 1]) + "요일"
    var w = "<div class=\"wg\"><div class=\"clk\"><b>" + padHM(now) + "</b><small>" + date + "</small></div>"
    if let bk = BK {
        let e = padFlightTime(bk.dep, bk.tg)
        w += "<div class=\"bkw" + (s != nil ? " " + s!.k : "") + "\" data-t=\"pass\"><small>" + (s != nil ? s!.t : "내 예약") + " · " + bk.no + "</small><div class=\"rt\"><b>" + RW[bk.dep].sn + "</b>" + ic("plane") + "<b>" + RW[bk.tg].sn + "</b></div><small>"
        w += (s != nil ? s!.d : (bk.on != 0 ? "비행 중" : "탑승 전")) + (e != nil ? " · 비행 " + padMmss(e!.air) : "") + "</small></div>"
    } else {
        let h = PAD_HIST.list.first
        w += "<div class=\"bkw\" data-t=\"book\"><small>예약 없음</small><div class=\"rt\"><b>" + (TAB.sel != nil ? RW[TAB.sel!.dep].sn : "—") + "</b>" + ic("plane") + "<b>" + (TAB.sel != nil ? RW[TAB.sel!.tg].sn : "—") + "</b></div><small>"
        w += (h != nil ? "최근: " + h!.an + " → " + h!.bn + " · 순이익 " + (h!.net < 0 ? "−" : "+") + "$" + padF0(abs(h!.net)) : "눌러서 항공편 예약") + "</small></div>"
    }
    w += "</div>"
    var grid = "<div class=\"grid\">"
    for a in PAD_APPS where !PAD_DOCK.contains(a[0]) { grid += padAppBtn(a[0], true, a[0] == "hist" && PAD_HIST.unseen ? "" : nil) }
    grid += "</div>"
    var dock = "<div class=\"dock\">"
    for k in PAD_DOCK { dock += padAppBtn(k, false, (k == "book" || k == "pass") && s != nil ? (k == "pass" ? (s!.k == "arr" ? "!" : "1") : nil) : nil) }
    dock += "</div>"
    return "<div class=\"home\">" + w + grid + dock + "</div>"
}
func padHistHtml() -> String {
    PAD_HIST.unseen = false; padBadge(); let L = Array(PAD_HIST.list.prefix(5))
    if L.isEmpty { return "<div class=\"cd\">아직 완료한 비행이 없어요.<br><small>승객 수송 임무를 마치고 도착 게이트에서 하차하면 여기에 기록돼요.</small></div>" }
    var tot = 0.0; for e in PAD_HIST.list { tot += e.net }
    var h = "<div class=\"hs\"><div class=\"sum\"><div><small>총 비행</small><b>" + String(PAD_HIST.list.count) + "회</b></div><div><small>누적 순이익</small><b class=\"" + (tot < 0 ? "m" : "p") + "\">" + (tot < 0 ? "−" : "+") + "$" + padF0(abs(tot)) + "</b></div></div>"
    let cal = Calendar.current
    for e in L {
        let d = Date(timeIntervalSince1970: e.t / 1000)
        h += "<div class=\"it\"><div class=\"r1\"><b>" + e.an + "</b>" + ic("plane") + "<b>" + e.bn + "</b><span>" + String(cal.component(.month, from: d)) + "/" + String(cal.component(.day, from: d)) + " " + padHM(d) + "</span></div>"
        h += "<div class=\"kv\"><div>운임 (" + jsNumberString(e.pax) + "명)<b class=\"p\">+$" + padF0(e.fare) + "</b></div><div>착륙료<b class=\"m\">−$" + padF0(e.fee) + "</b></div>"
        h += "<div>연료·게이트·서비스·운항<b class=\"m\">−$" + padF0(e.fuel + e.gate + e.svc + e.ops) + "</b></div><div>순이익<b class=\"" + (e.net < 0 ? "m" : "p") + "\">" + (e.net < 0 ? "−" : "+") + "$" + padF0(abs(e.net)) + "</b></div></div>"
        h += "<small>" + (!e.no.isEmpty ? e.no + " · " : "") + e.ac + "</small></div>"
    }
    h += "<button class=\"go cx\" data-q=\"hclr\">이력 지우기</button></div>"
    return h
}
func padSetHtml() -> String {
    func seg(_ k: String, _ v: String, _ t: String, _ cur: String) -> String { return "<button class=\"" + (cur == v ? "on" : "") + "\" data-q=\"set:" + k + ":" + v + "\">" + t + "</button>" }
    let th = PAD_SET.theme, fs = jsNumberString(PAD_SET.fs), at = padAcType()
    var h = "<div class=\"st\"><div class=\"grp\"><div class=\"gl\">화면</div><div class=\"row\"><span>테마</span><div class=\"seg\">" + seg("theme", "dark", "다크", th) + seg("theme", "light", "라이트", th) + seg("theme", "auto", "자동", th) + "</div></div>"
    h += "<div class=\"row\"><span>글자 크기</span><div class=\"seg\">" + seg("fs", jsNumberString(0.9), "작게", fs) + seg("fs", jsNumberString(1), "보통", fs) + seg("fs", jsNumberString(1.15), "크게", fs) + seg("fs", jsNumberString(1.3), "아주 크게", fs) + "</div></div></div>"
    h += "<div class=\"grp\"><div class=\"gl\">기억된 선택</div><div class=\"row\"><span>예약 화면 출발·도착</span><b>" + (TAB.sel != nil ? RW[TAB.sel!.dep].sn + " → " + RW[TAB.sel!.tg].sn : "—") + "</b></div><div class=\"row\"><span>초기화</span><button class=\"sm\" data-q=\"selclr\">지우기</button></div></div>"
    let pb = PERF_BATCH.off ? "꺼짐" : String(PERF_BATCH.stat.merged) + "개 → " + String(PERF_BATCH.stat.batches) + "묶음"
    h += "<div class=\"grp\"><div class=\"gl\">정보</div><div class=\"row\"><span>기종</span><b>" + at.n + "</b></div><div class=\"row\"><span>순항 속도 (예상 시간 계산용)</span><b>" + jsNumberString(jsRound((at.crz ?? 125) * 1.944)) + " kt</b></div><div class=\"row\"><span>성능: 정적 메시 배칭</span><b>" + pb + "</b></div></div></div>"
    return h
}
func padWxHtml() -> String {
    guard let wxp = WXP else { return "<div class=\"cd\">날씨 모듈 없음</div>" }
    let nr = padNearest(); var L: [Int] = []
    var src = [nr, TAB.sel != nil ? TAB.sel!.dep : nr, TAB.sel != nil ? TAB.sel!.tg : (nr + 1) % RW.count]; if let bk = BK { src.append(bk.dep); src.append(bk.tg) }
    for i in src where !L.contains(i) { L.append(i) }
    var h = "<div class=\"wxl\">"
    for i in L {
        let k = wxp.at(i), o: WxObs? = WX?.obs(i)
        h += "<div class=\"cd wxc\"><div class=\"wi\">" + wxp.icon(k, 36) + "</div><div><b>" + RW[i].sn + " · " + wxp.typeKo(k) + "</b><small>"
        if let o = o { h += String(o.tC) + "° · 바람 " + padStart(jsNumberString(jsRound(o.s.dir)), 3, "0") + "° " + jsNumberString(jsRound(o.s.kt)) + "kt · 시정 " + (o.vis >= 10 ? "10km+" : String(o.vis) + "km") }
        h += "</small><small class=\"mt\">" + (WX != nil ? WX!.metar(i) : "") + "</small></div></div>"
    }
    h += "<button class=\"go\" data-q=\"wxp\">날씨 설정 열기 (자동/지정 · 와이퍼 · 방빙)</button></div>"
    return h
}
func padInject(_ pg: String, _ B: El) {
    if pg != "book" || B.querySelector("[data-x6]") != nil { return }
    let S = TAB.sel, booked = BK != nil
    let a: Int? = booked ? BK!.dep : S?.dep, b: Int? = booked ? BK!.tg : S?.tg
    let e: FlightTimeRes? = a != nil ? padFlightTime(a!, b ?? -1) : nil, kv = B.querySelector(".kv")
    if let kv = kv, let e = e {
        let d = document.createElement("div"); d.dataset["x6"] = "1"
        d.innerHTML = "예상 비행 시간<b>" + padMmss(e.air) + "</b><small class=\"eta\">블록 " + padMmss(e.block) + " · " + (padAcType().n.split(separator: " ", omittingEmptySubsequences: false).first.map(String.init) ?? "") + " 순항 " + jsNumberString(e.kt) + "kt 기준</small>"
        kv.appendChild(d)
    }
    if !booked, let row = B.querySelector("[data-b=\"dep-\"]") {
        let n = document.createElement("button"); n.className = "nr"; n.dataset["q"] = "near"; n.dataset["x6"] = "1"; n.innerHTML = ic("near") + "<span>가까운 공항</span>"; row.parent?.after(n)
    }
}

func ext20_initPadOS() {
    for (i, t) in ACT.enumerated() { if t.crz == nil { t.crz = i < PAD_CRZ.count ? PAD_CRZ[i] : 125 } }
    /* ---------- 마지막 선택 기억 ---------- */
    let sel0 = tabSelInit
    tabSelInit = {
        sel0(); let n = RW.count
        if let s = jsonParse(lsG("sim_tabsel")) as? [String: Any], let dep = (s["dep"] as? NSNumber)?.intValue, let tg = (s["tg"] as? NSNumber)?.intValue, dep >= 0, dep < n, tg >= 0, tg < n, dep != tg {
            let sel = TabSel(); sel.dep = dep; sel.dg = (s["dg"] as? NSNumber)?.intValue ?? 0; sel.tg = tg; sel.tgg = (s["tgg"] as? NSNumber)?.intValue ?? 0; TAB.sel = sel
        }
    }
    let act0 = tabAct; tabAct = { a in act0(a); padSaveSel() }
    // 메인 메뉴 출발/도착 선택도 기억
    do {
        let ids = ["mDep", "mDst", "mFree"]; let sv = (jsonParse(lsG("sim_menusel")) as? [String: Any]) ?? [:]
        for id in ids {
            guard let e = gid(id) else { continue }
            if let sj = sv[id], !(sj is NSNull) {
                let sk = (sj as? String) ?? "\(sj)"; if let ix = Int(sk), ix >= 0, ix < e.options.count, sk != e.value { e.value = sk }
            }
            e.addEventListener("change") { _ in
                var o = (jsonParse(lsG("sim_menusel")) as? [String: Any]) ?? [:]
                for k in ids { if let el = gid(k) { o[k] = el.value } }
                lsS("sim_menusel", jsonStringify(o))
            }
        }
        if let d = gid("mDep"), let t = gid("mDst"), d.value == t.value { t.value = String(((Int(d.value) ?? 0) + 1) % RW.count) }
    }
    /* ---------- 탑승 이력: settle 감싸기 ---------- */
    let s0 = settle
    settle = { a, b, pax, fare in
        let L = LED; let net = fare - L.fuel - L.fee - L.gate - L.svc - L.ops + L.bonus
        let e = HistE(); e.t = dateNow(); e.a = a; e.b = b; e.an = a >= 0 && a < RW.count ? RW[a].sn : ""; e.bn = b >= 0 && b < RW.count ? RW[b].sn : ""
        e.pax = pax; e.fare = fare; e.fee = L.fee; e.fuel = L.fuel; e.gate = L.gate; e.svc = L.svc; e.ops = L.ops; e.bonus = L.bonus; e.net = net; e.ac = padAcType().n; e.no = BK?.no ?? ""
        PAD_HIST.add(e); s0(a, b, pax, fare)
    }
    setInterval({ padBadge() }, 1500)
    /* ---------- tabRender 감싸기 ---------- */
    let r0 = tabRender
    tabRender = {
        padFrame(); let pg = TAB.pg, B = gid("tabB")!
        if let title = PAD_TITLE[pg] {
            if TAB.sel == nil { tabSelInit() }
            gid("tabBk")!.style["visibility"] = pg == "home" ? "hidden" : "visible"; gid("tabH")!.textContent = title
            let h = pg == "home" ? padHomeHtml() : pg == "hist" ? padHistHtml() : pg == "set" ? padSetHtml() : padWxHtml()
            if (B.userData["_h"] as? String) != h {
                let y = B.scrollTop, same = (B.userData["_p"] as? String) == pg
                B.userData["_h"] = h; B.userData["_p"] = pg; B.innerHTML = h
                if same { B.scrollTop = y; B.style["animation"] = "none" } else { B.style["animation"] = ""; B.scrollTop = 0 }
            }
        } else { r0(); padInject(pg, B) }
        _ = gid("tabS")!.classList.toggle("hm0", pg == "home"); padStatus()
    }
    /* ---------- 클릭 처리 (내 액션: data-q) ---------- */
    gid("tab")!.addEventListener("click") { e in
        guard let b = e.target?.closest("[data-q]"), let q = b.dataset["q"] else { return }
        if q == "near" { padGoNearest() }
        else if q == "mcdu" { tabToggle(false); MCDUX?.open() }
        else if q == "wxp" { tabToggle(false); WXP?.panel(true) }
        else if q == "hclr" { if confirm("탑승 이력을 모두 지울까요? 되돌릴 수 없어요.") { PAD_HIST.list = []; lsS("sim_hist", "[]"); tabRender() } }
        else if q == "selclr" { lsS("sim_tabsel", ""); TAB.sel = nil; tabSelInit(); tabRender() }
        else if q.hasPrefix("set:") { let p = q.components(separatedBy: ":"); if p.count >= 3 { PAD_SET.set(p[1], p[2]) } }
    }
    /* 열 때 OS 프레임 적용 */
    let tg0 = tabToggle; tabToggle = { on in padFrame(); tg0(on); padBadge() }
    padFrame(); padBadge()
    print("[PAD] OS ready")
}
