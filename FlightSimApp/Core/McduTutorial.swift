// 09-loop-groundops-tablet.js (9/?): MCDU 사용법 익히기 (인터랙티브 튜토리얼, 실제 게임 상태는 건드리지 않음)
import Foundation

final class MtT { var o = 0, s = 0, pg = "MENU", sp = "", msg = "", tgt: Int? = nil, gear = 0, flap = 0, clr = 0, gt = 0, tm: TimerID? = nil }
let MT = MtT()
let MTK: [String] = "1234567890".map { String($0) } + [".", "+/-"] + "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { String($0) } + ["/", "SP", "DEL", "CLR"]
let MTF = ["F-PLN", "PROG", "PERF", "INIT", "DATA", "FUEL", "RAD", "SEC", "ATC", "MENU", "AIRPT", "DIR"]
func mtCode() -> String { return String((RW.count > 1 ? RW[1] : RW[0]).sn).uppercased() }
func mtE(_ x: String) -> String { return x.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;") }
func mtReset() { clearTimeout(MT.tm); MT.s = 0; MT.pg = "MENU"; MT.sp = ""; MT.msg = ""; MT.tgt = nil; MT.gear = 0; MT.flap = 0; MT.clr = 0; MT.gt = 0 }
func mtMsg(_ m: String) { MT.msg = m; clearTimeout(MT.tm); MT.tm = setTimeout({ MT.msg = ""; if MT.o != 0 { mtDraw() } }, 2500) }
struct MtRow { var l = "", lc: String? = nil, lf: (() -> Void)? = nil, r: String? = nil, rc: String? = nil, rf: (() -> Void)? = nil }
func mtPages() -> (t: String, r: [MtRow]) {
    let G = "#2cff7a", W = "#fff", M = "#ff6bd6", C = "#3dc0ff", A = "#ffb020"
    func row(_ l: String, _ lc: String? = nil, _ lf: (() -> Void)? = nil, _ r: String? = nil, _ rc: String? = nil, _ rf: (() -> Void)? = nil) -> MtRow { return MtRow(l: l, lc: lc, lf: lf, r: r, rc: rc, rf: rf) }
    let mn: () -> Void = { MT.pg = "MENU" }
    func pg(_ n: String) -> () -> Void { return { MT.pg = n } }
    let dp = RW[0].sn, tg = MT.tgt == nil ? "----" : RW[MT.tgt!].sn
    func setD(_ i: Int) { if i == 0 { mtMsg("SAME AS DEPARTURE"); return }; MT.tgt = i; MT.sp = ""; mtMsg("DEST " + RW[i].sn + " SET") }
    func demo(_ t: String) -> (t: String, r: [MtRow]) { return (t, [row("TRAINING PAGE", A), row("NO LIVE DATA", W), row(""), row(""), row(""), row("<MENU", G, mn)]) }
    switch MT.pg {
    case "F-PLN":
        return ("ACTIVE / F-PLN", [row("FROM " + dp, G), row("TO   " + tg, M, {
            let q = MT.sp.trimmingCharacters(in: .whitespaces).uppercased(), i = RW.firstIndex { String($0.sn).uppercased() == q }
            if q.isEmpty { mtMsg("TYPE AIRPORT + PRESS LSK"); return }; if i == nil { mtMsg("NOT IN DATABASE"); return }; setD(i!)
        }), row("DIST --KM", C, nil, "ETA --:--", C), row("SPD ---KT", G, nil, "ALT -----FT", G), row("<DIR TO", W, pg("DIR")), row("<MENU", G, mn)])
    case "DIR", "AIRPT":
        return (MT.pg == "DIR" ? "DIRECT TO" : "AIRPORTS", RW.prefix(5).enumerated().map { (i, a) in row("<" + a.sn + (i == MT.tgt ? " *" : ""), i == MT.tgt ? M : G, { setD(i) }) } + [row("<MENU", G, mn)])
    case "PERF":
        return ("PERF", [row("VR ---KT", G), row("<FLAP " + String(MT.flap), W, { MT.flap = (MT.flap + 1) % 4 }), row("<GEAR " + (MT.gear != 0 ? "DOWN" : "UP"), W, { MT.gear ^= 1; MT.gt = 1 }), row(""), row(""), row("<MENU", G, mn)])
    case "PROG", "INIT", "DATA", "FUEL", "RAD", "SEC", "ATC": return demo(MT.pg)
    default:
        return ("MCDU MENU", [row("<F-PLN", G, pg("F-PLN"), "AIRPT>", G, pg("AIRPT")), row("<PROG", G, pg("PROG"), "RAD>", G, pg("RAD")), row("<PERF", G, pg("PERF"), "SEC>", G, pg("SEC")), row("<INIT", G, pg("INIT"), "ATC>", G, pg("ATC")), row("<DATA", G, pg("DATA"), "DIR>", G, pg("DIR")), row("<FUEL", G, pg("FUEL"))])
    }
}
struct MtStep { var t: () -> String; var hl: (() -> [String])? = nil; var ok: (() -> Bool)? = nil; var nx = 0 }
let MTS: [MtStep] = [
    MtStep(t: { "화면은 맨 위 제목, 6줄 내용, 맨 아래 입력칸(스크래치패드)으로 되어 있어요. 줄 양옆의 작은 회색 버튼은 그 줄을 선택하는 LSK예요." }, nx: 1),
    MtStep(t: { "아래 기능 키 중 F-PLN 을 눌러 비행 계획 페이지를 열어요." }, hl: { ["k:F-PLN"] }, ok: { MT.pg == "F-PLN" }),
    MtStep(t: { "키패드로 도착 공항 코드 " + mtCode() + " 를 입력해요. 입력한 글자는 맨 아래 입력칸에 나타나요." }, hl: { let c = mtCode(), x = MT.sp; return c.hasPrefix(x) ? ["k:" + String(Array(c)[x.count])] : ["k:CLR", "k:DEL"] }, ok: { MT.sp == mtCode() }),
    MtStep(t: { "TO 줄(위에서 두 번째) 왼쪽 LSK 를 눌러 입력칸의 공항을 도착지로 확정해요." }, hl: { ["l:L2"] }, ok: { MT.tgt != nil && String(RW[MT.tgt!].sn).uppercased() == mtCode() }),
    MtStep(t: { "잘못 입력했을 땐 CLR 로 한 글자씩, DEL 로 전부 지워요. 글자를 하나 입력한 뒤 CLR 을 눌러 보세요." }, hl: { [!MT.sp.isEmpty ? "k:CLR" : "k:A"] }, ok: { MT.clr != 0 }),
    MtStep(t: { "기능 키 PERF 를 눌러 성능 페이지로 가요. MENU 키로는 언제든 메뉴로 돌아올 수 있어요." }, hl: { ["k:PERF"] }, ok: { MT.pg == "PERF" }),
    MtStep(t: { "세 번째 줄 왼쪽 LSK 를 눌러 기어를 내려 보세요. 줄 앞에 < 가 붙은 항목은 눌러서 동작시킬 수 있어요." }, hl: { ["l:L3"] }, ok: { MT.gt != 0 }),
    MtStep(t: { "완료! 실제 콕핏 MCDU 도 같은 방식이에요. 기능 키로 페이지 이동 → 키패드로 입력 → LSK 로 확정." }, nx: 2)]
func mtBuild() {
    let fk: String = MTF.map { (k: String) -> String in "<button data-k=\"" + k + "\" data-h=\"k:" + k + "\">" + k + "</button>" }.joined()
    let kk: String = MTK.map { (k: String) -> String in "<button data-k=\"" + k + "\" data-h=\"k:" + k + "\">" + k + "</button>" }.joined()
    var h: String = #"<div class="mh"><b>MCDU 사용법 익히기</b><button data-c="x">✕</button></div><div id="mcG"></div><div id="mcSc"></div><div id="mcF">"#
    h += fk; h += #"</div><div id="mcK">"#; h += kk; h += "</div>"
    DOM("mcW").innerHTML = h
}
func mtDraw() {
    let p = mtPages(), S = MTS[MT.s], hl = S.hl != nil ? S.hl!() : []
    var h = #"<div></div><div class="ti">"# + mtE(p.t) + "</div><div></div>"
    for k in 0..<6 {
        let r = k < p.r.count ? p.r[k] : MtRow()
        h += "<button class=\"ls\" data-l=\"L" + String(k + 1) + "\" data-h=\"l:L" + String(k + 1) + "\"></button><div class=\"tx\"><span style=\"color:" + (r.lc ?? "#fff") + "\">" + mtE(r.l) + "</span><span style=\"color:" + (r.rc ?? "#fff") + "\">" + mtE(r.r ?? "") + "</span></div><button class=\"ls\" data-l=\"R" + String(k + 1) + "\" data-h=\"l:R" + String(k + 1) + "\"></button>"
    }
    h += #"<div></div><div class="sp" style="color:"# + (!MT.msg.isEmpty ? "#ffb020" : "#fff") + "\">" + mtE(!MT.msg.isEmpty ? MT.msg : (!MT.sp.isEmpty ? MT.sp + "_" : "[         ]")) + "</div><div></div>"; DOM("mcSc").innerHTML = h
    DOM("mcG").innerHTML = "<small>단계 " + String(MT.s + 1) + " / " + String(MTS.count) + "</small>" + mtE(S.t()) + (S.nx == 1 ? #"<br><button data-c="nx">다음</button>"# : S.nx == 2 ? #"<br><button data-c="rs">다시 하기</button><button data-c="x">닫기</button>"# : "")
    for b in DOM("mcW").querySelectorAll("[data-h]") { _ = b.classList.toggle("hi", hl.contains(b.dataset["h"] ?? "")) }
}
func mtKey(_ t: String) {
    if MTF.contains(t) { MT.pg = t; MT.msg = ""; return }
    if t == "CLR" { if !MT.sp.isEmpty { MT.sp = String(MT.sp.dropLast()); MT.clr = 1 } else { MT.msg = "" } } else if t == "DEL" { MT.sp = "" } else if t == "SP" { if MT.sp.count < 14 { MT.sp += " " } }
    else if t == "+/-" { MT.sp = MT.sp.first == "-" ? String(MT.sp.dropFirst()) : "-" + MT.sp } else if MT.sp.count < 14 { MT.sp += t }
}
func mtOpen() { mtReset(); mtBuild(); MT.o = 1; DOM("mcT").hidden = false; mtDraw() }
func mtClose() { MT.o = 0; clearTimeout(MT.tm); DOM("mcT").hidden = true; DOM("hp").style["display"] = "flex" }
func core09_initMcduTutorial() {
    DOM("hpMc").onclick = { _ in DOM("hp").style["display"] = "none"; mtOpen() }
    DOM("mcT").addEventListener("click") { e in
        let b = e.target?.closest("button"), d = b?.dataset
        if e.target?.id == "mcT" || d?["c"] == "x" { mtClose(); return }; guard let b = b else { return }
        if d?["c"] == "nx" { MT.s += 1; mtDraw(); return }; if d?["c"] == "rs" { mtReset(); mtDraw(); return }
        if let k = b.dataset["k"] { mtKey(k) }
        else if let l = b.dataset["l"] {
            let ch = Array(l), idx = Int(String(ch[1]))! - 1, pr = mtPages().r, r: MtRow? = idx < pr.count ? pr[idx] : nil, f = r != nil ? (ch[0] == "R" ? r!.rf : r!.lf) : nil
            if let f = f { f() }
        }
        let S = MTS[MT.s]; if let ok = S.ok, ok() { MT.s += 1 }; mtDraw()
    }
    for ev in ["pointerdown", "touchstart", "mousedown", "wheel"] { DOM("mcT").addEventListener(ev) { e in e.stopPropagation() } }
    addEventListener("keydown") { e in if MT.o != 0 && e.key == "Escape" { mtClose() } }
}
