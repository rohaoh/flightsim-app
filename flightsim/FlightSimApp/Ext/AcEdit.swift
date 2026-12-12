import Foundation

// ext/88-acedit.js: 기체 편집기 — 기체 선택 화면(#acp)에 '기체 편집' 모드를 붙인다
/* 기체 편집기: 기체 선택 화면(#acp)에 '기체 편집' 모드를 붙인다.
   화면 구성(편집 중): 가운데 = 큰 화면(기체 3D / 풍동 시각화 탭), 왼쪽 = 작은 옵션, 오른쪽 = 성능 팝업(항력계수·최고속도 등).
   - 기본 기종을 골라 엔진(1~4발, 터보팬/터보프롭), 날개, 윙렛, 꼬리, 동체(지름·길이·기수/꼬리 모양·재질·색), 좌석을 고치고
     3D 미리보기로 바로 확인, 슬롯(최대 CUSMAX개)에 저장한다. 저장분은 기체 목록에 기종으로 들어간다.
   - 형상 데이터/계산은 js/core/05-aircraft.js (SPD, makeEng, customType, aeroOf, perfOf), 미리보기는 09 의 acHook, 풍동은 88-windtunnel.js(WT). */

private let ACED_CSS = #"""

#acp.ed{background:#050c16;display:grid;grid-template-columns:262px minmax(0,1fr);gap:10px}
#acp.ed #acL,#acp.ed #acI,#acp.ed #acB{display:none}
#aed{display:none;flex-direction:column;gap:2px;overflow:auto;font-size:11px;padding-right:3px;min-height:0}
#acp.ed #aed{display:flex}
#aed details{border-bottom:1px solid #ffffff1c}
#aed summary{cursor:pointer;padding:6px 2px;font-size:12px;font-weight:700;color:#8fd3ff;list-style:none;display:flex;justify-content:space-between}
#aed summary::after{content:'+';opacity:.6}#aed details[open] summary::after{content:'-'}
#aed summary::-webkit-details-marker{display:none}
#aed .bd{display:flex;flex-direction:column;gap:3px;padding:0 0 7px}
#aed label{display:flex;flex-direction:row;align-items:center;gap:6px;justify-content:space-between;text-align:left;margin:0;font-size:11px}
#aed label span{flex:0 0 78px;color:#cfe6f5;font-size:11px;line-height:1.15}
#aed input[type=range]{flex:1;min-width:0;height:18px;margin:0}
#aed output{flex:0 0 34px;text-align:right;color:#8fd3ff;font-size:11px}
#aed input[type=checkbox]{width:18px;height:18px;margin:0}
#menu #aed select,#aed select,#aed input[type=text]{flex:1;min-width:0;font-size:11px;padding:3px 4px;border-radius:6px;background:#0b1a2a;color:#fff;border:1px solid var(--ln)}
#aed .bt{display:flex;gap:5px;flex-wrap:wrap;position:sticky;bottom:0;background:#050c16f2;padding:6px 0 2px;margin-top:auto}#aed .bt button{flex:1 1 40%;font-size:12px!important;padding:7px 4px!important}
#acp.ed #acR{display:flex;flex-direction:column;min-width:0;min-height:0;overflow:hidden}
#acp.ed #acV{flex:1;min-height:0;display:flex;flex-direction:column;gap:6px;padding:6px}
#aTb{display:flex;flex-wrap:wrap;gap:5px;align-items:center;font-size:11px}
#aTb button{font-size:12px!important;padding:5px 11px!important;border-radius:99px!important;background:#0f1b27!important;border:1px solid var(--ln)!important}
#aTb button.on{background:#1b4d73!important;border-color:#5fb4ea!important}
#aTb label{display:flex;flex-direction:row;align-items:center;gap:4px;color:#cfe6f5;margin:0}
#aTb select{font-size:11px;padding:3px 4px;width:auto;flex:none}
#aTb input[type=range]{width:90px}
#aTb .sp{flex:1}
#aSt{position:relative;flex:1;min-height:240px}
#acp.ed #acC{position:absolute;inset:0;width:100%;height:100%;border-radius:8px}
#aep{position:absolute;top:8px;right:8px;width:214px;max-height:calc(100% - 16px);overflow:auto;background:rgba(7,16,27,.93);border:1px solid #2c4a60;border-radius:10px;padding:8px 10px;font-size:11px;color:#dbeaf5;z-index:3;box-shadow:0 6px 20px #0008;text-align:left}
#aep[hidden]{display:none}
#aep h5{margin:8px 0 3px;font-size:11px;color:#8fd3ff;letter-spacing:.03em}#aep h5:first-child{margin-top:0}
#aep .r{display:flex;justify-content:space-between;gap:8px;padding:2px 0;border-bottom:1px solid #ffffff10}
#aep .r b{color:#fff;font-weight:700;text-align:right}
#aep .big{font-size:17px;font-weight:800;color:#7fd4ff}
#aep .bar{height:4px;border-radius:3px;background:#ffffff1c;margin:3px 0 1px;overflow:hidden}#aep .bar i{display:block;height:100%;background:#4fb4f0}
#aep summary{cursor:pointer;color:#8fd3ff;font-weight:700;padding:4px 0;font-size:11px}#aep small{display:block;opacity:.65;line-height:1.35;margin-top:3px}
@media(max-width:640px){#acp.ed{grid-template-columns:1fr;grid-template-rows:minmax(0,52vh) minmax(0,1fr)}#acp.ed #acR{order:-1}#aep{width:190px}}
"""#

final class AcEdState { var cfg: CusCfg, slot: Int, idx: Int; init(_ c: CusCfg, _ s: Int, _ i: Int) { cfg = c; slot = s; idx = i } }

enum ACED {
    typealias SLRow = (key: String, label: String, lo: Double, hi: Double, step: Double)
    static let FMN = ["도장 (기본)", "복합재 (무광)", "연마 알루미늄", "광택 도장", "티타늄"]
    static let FCOL: [(String, Int?)] = [("기본(흰색)", nil), ("아이보리", 0xf1ead6), ("은색", 0xcfd5db), ("연청색", 0xc9dcee), ("연회색", 0xb8bec4), ("진회색", 0x6b737b), ("빨강", 0xc0392b), ("파랑", 0x1f5fa8), ("초록", 0x2e8b57), ("노랑", 0xe8b923)]
    static let SL: [(String, String, [SLRow])] = [
        ("wing", "날개", [("ws", "길이", 0.6, 1.5, 0.01), ("wc", "코드(폭)", 0.5, 1.5, 0.01), ("wtp", "날개끝 폭 비", 0.3, 1.3, 0.01), ("wth", "두께", 0.6, 1.6, 0.01), ("wsw", "후퇴각", -0.1, 0.6, 0.01), ("wd", "상반각", -0.1, 0.15, 0.005), ("wy", "날개 높이", -0.15, 1.5, 0.01), ("wz", "앞뒤 위치", -1, 1, 0.02)]),
        ("wl", "윙렛", [("wlh", "높이", 0.4, 1.8, 0.02)]),
        ("tail", "꼬리", [("hs", "수평꼬리 길이", 0.5, 1.6, 0.01), ("hc", "수평꼬리 폭", 0.5, 1.5, 0.01), ("hd", "수평꼬리 상반각", -0.1, 0.3, 0.01), ("vs", "수직꼬리 높이", 0.6, 1.6, 0.01), ("vc", "수직꼬리 폭", 0.6, 1.5, 0.01)]),
        ("fus", "동체", [("fd", "지름", 0.7, 1.4, 0.01), ("fl", "길이", 0.7, 1.4, 0.01), ("fn", "기수 둥글기", 0.85, 1.5, 0.01), ("tf", "꼬리 둥글기", 0.7, 1.4, 0.01), ("gx", "주기어 간격", 1, 3, 0.05)])]
    static let SHP = "FSAC1:"

    static var acp: El! = nil, P: El! = nil, V: El! = nil, C: El! = nil, Tb: El! = nil, St: El! = nil, Pp: El! = nil, edBtn: El! = nil
    static var ED: AcEdState? = nil
    static var tm: TimerID? = nil, fkT: TimerID? = nil, wtT: TimerID? = nil, popT: TimerID? = nil
    static var tab = "body", popOpen = true, fkPct = 1.0, fkInfo = "", fkKey = ""

    static func g(_ id: String) -> El { return document.getElementById(id)! }
    static func tst(_ m: String) { toast(m) }
    static func nDef() -> Int { return ACT.firstIndex(where: { $0.cus }) ?? ACT.count }
    static func n2(_ x: Double) -> String { return jsNumberString(x) }
    static func cloneCfg(_ c: CusCfg) -> CusCfg {
        let o = CusCfg(); o.name = c.name; o.base = c.base; o.livery = c.livery; o.spec = c.spec; o.seats = c.seats
        let e = CusEng(); e.n = c.eng.n; e.kind = c.eng.kind; e.mount = c.eng.mount; e.sc = c.eng.sc; e.tm = c.eng.tm; o.eng = e; return o
    }
    static func fromBase(_ b: Int) -> CusCfg {
        let B = ACT[b], SP = specOf(B), e = B.eng ?? engLayout(B)
        let c = CusCfg(); c.name = "MY-" + String(CUS.count + 1); c.base = b; c.livery = 0; c.spec = SP.toDict()
        let ce = CusEng(); ce.n = e.count; ce.kind = e.contains(where: { $0.kind == "prop" }) ? "prop" : "fan"; ce.mount = e.allSatisfy({ $0.mount == "fuse" }) ? "fuse" : "wing"; ce.sc = B.e; ce.tm = 1
        c.eng = ce; c.seats = B.px[1]; return c
    }
    // ---- 성능 팝업 ----
    static func f1(_ v: Double, _ d: Int) -> String { return toFixed(v, d) }
    static func kmh(_ v: Double) -> String { return n2(jsRound(v * 3.6)) + " km/h (" + n2(jsRound(v * 1.944)) + " kt)" }
    static func row(_ k: String, _ v: String) -> String { return "<div class=\"r\"><span>" + k + "</span><b>" + v + "</b></div>" }
    static func pop() { if popT != nil { return }; popT = setTimeout({ popT = nil; popNow() }, 150) }
    static func popNow() {
        guard let E = ED, Pp != nil else { return }
        guard E.idx < ACT.count else { return }; let t = ACT[E.idx]; let p = perfOf(t)
        let a = acStats(t), w = WT?.res, wv: String? = (WT != nil && WT!.vis && w != nil) ? w!.view : nil
        let s = E.cfg.spec; var h = ""
        if let wvv = wv, let w = w {
            _ = wvv
            h += "<h5>풍동 해석 (2D LBM)</h5>"
            let calc = w.ready < 0.5
            if w.view == "wing" {
                h += row("양력 계수 Cl", "<span class=\"big\">" + (calc ? "계산 중" : f1(w.cl, 2)) + "</span>") + row("항력 계수 Cd", "<span class=\"big\">" + (calc ? "계산 중" : f1(w.cd, 3)) + "</span>")
                h += row("Cl / Cd", w.cd > 0 && w.ready >= 0.5 ? f1(w.cl / w.cd, 1) : "-") + row("두께비 t/c", f1((w.tc ?? 0) * 100, 1) + " %") + row("코드", f1(w.chord ?? 0, 2) + " m")
            } else {
                h += row(w.view == "top" ? "Cd (평면 투영)" : "Cd (측면 투영)", "<span class=\"big\">" + (calc ? "계산 중" : f1(w.cd, 3)) + "</span>") + row("투영 높이", f1(w.wid ?? 0, 1) + " m") + row("전장", f1(w.len ?? 0, 1) + " m")
            }
            h += row("레이놀즈수 (해석)", n2(jsRound(w.re ?? 0))) + "<div class=\"bar\"><i style=\"width:" + n2(jsRound(w.ready * 100)) + "%\"></i></div><small>" + (w.ready < 1 ? "흐름이 안정되는 중... " + n2(jsRound(w.ready * 100)) + "%" : "안정화됨 (값은 계속 평균)") + "</small>"
        }
        h += "<h5>항력 계수 (비행 모델)</h5>" + row("영양력 항력 CD0", "<span class=\"big\">" + f1(p.CD0, 4) + "</span>") + row("유도항력 계수 k", "<b>" + f1(p.CDI, 4) + "</b>") + row("최대 양항비 L/D", "<b>" + f1(p.LDmax, 1) + "</b>")
        h += "<h5>속도</h5>" + row("최고속도 (해면)", "<span class=\"big\">" + kmh(p.vmax0) + "</span>") + row("최고속도 (10 km)", kmh(p.vmax10)) + row("실속 (플랩 전개)", kmh(p.vsFull)) + row("실속 (깨끗한 형상)", kmh(p.vsClean))
        let sfn = s["fn"] ?? 1, stf = s["tf"] ?? 1
        h += "<h5>동체 항력 보정 (CFD)</h5>"
        if sfn == 1 && stf == 1 { h += row("기준 형상", "x1.00") }
        else {
            h += row("Cd 비 (현재/기준)", "x" + f1(s["fk"] ?? 1, 2))
            if fkPct < 1 { h += "<div class=\"bar\"><i style=\"width:" + n2(jsRound(fkPct * 100)) + "%\"></i></div><small>기준 형상과 비교하는 해석 중... " + n2(jsRound(fkPct * 100)) + "%</small>" } else { h += "<small>" + fkInfo + "</small>" }
        }
        h += "<details><summary>기체 제원</summary>" + row("운항 중량", f1(p.m / 1000, 1) + " t") + row("총 추력", f1(p.thrust / 1000, 0) + " kN") + row("추력/중량", f1(p.TW, 2)) + row("날개 면적", f1(p.WA, 0) + " m2")
        h += row("날개폭", f1(p.span, 1) + " m") + row("종횡비", f1(p.AR, 1)) + row("엔진 / 좌석", String(a.n) + "발 / " + n2(t.px[1]) + "석") + "</details>"
        h += "<small>해석은 낮은 레이놀즈수의 2D 격자볼츠만 계산이라 절대값은 실기체와 다르며, 모양을 바꿨을 때의 상대 비교용이다. 최고속도 등은 이 게임의 비행 모델 기준이다.</small>"
        let keep = Pp.querySelector("details"); let open = keep != nil && keep!.open
        Pp.innerHTML = h
        if open { if let d = Pp.querySelector("details") { d.open = true } }
    }
    // ---- 상단 툴바: 탭 + 풍동 옵션 + 성능 버튼 ----
    static func toolbar() {
        let tabs = [("body", "기체"), ("side", "풍동: 측면"), ("top", "풍동: 평면"), ("wing", "풍동: 날개 단면")]; let w = WT
        var h = ""
        for (k, n) in tabs { h += "<button data-t=\"" + k + "\" class=\"" + (tab == k ? "on" : "") + "\"" + (k != "body" && w == nil ? " disabled" : "") + ">" + n + "</button>" }
        if tab != "body", let W = w {
            h += "<label>표시<select id=\"aFl\"><option value=\"speed\"" + (W.field == "speed" ? " selected" : "") + ">속도</option><option value=\"vort\"" + (W.field == "vort" ? " selected" : "") + ">와도</option><option value=\"pres\"" + (W.field == "pres" ? " selected" : "") + ">압력</option></select></label>"
            h += "<label><input type=\"checkbox\" id=\"aSm\"" + (W.streams ? " checked" : "") + ">유선</label>"
            if tab == "wing" {
                h += "<label>받음각<input type=\"range\" id=\"aAo\" min=\"-4\" max=\"16\" step=\"1\" value=\"" + n2(W.aoa) + "\"><output id=\"aAoV\">" + n2(W.aoa) + "</output></label>"
                h += "<label>스팬 위치<input type=\"range\" id=\"aEt\" min=\"0\" max=\"1\" step=\"0.05\" value=\"" + n2(W.eta) + "\"><output id=\"aEtV\">" + n2(jsRound(W.eta * 100)) + "%</output></label>"
            }
        }
        h += "<span class=\"sp\"></span><button id=\"aPp\" class=\"" + (popOpen ? "on" : "") + "\">성능</button>"; Tb.innerHTML = h
        for b in Tb.querySelectorAll("button[data-t]") { b.onclick = { _ in setTab(b.dataset["t"] ?? "") } }
        func q(_ id: String) -> El? { return document.getElementById(id) }
        if let e = q("aFl") { e.onchange = { ev in WT!.setOpt(field: ev.target!.value) } }
        if let e = q("aSm") { e.onchange = { ev in WT!.setOpt(streams: ev.target!.checked) } }
        if let e = q("aAo") { e.oninput = { ev in q("aAoV")!.textContent = ev.target!.value; WT!.setOpt(aoa: Double(ev.target!.value) ?? 0) } }
        if let e = q("aEt") { e.oninput = { ev in let v = Double(ev.target!.value) ?? 0; q("aEtV")!.textContent = n2(jsRound(v * 100)) + "%"; WT!.setOpt(eta: v) } }
        q("aPp")!.onclick = { _ in popOpen = !popOpen; Pp.hidden = !popOpen; q("aPp")!.classList.toggle("on", popOpen) }
    }
    static func setTab(_ t: String) {
        tab = t
        if let W = WT {
            W.type = { if let E = ED, E.idx >= 0 && E.idx < ACT.count { return ACT[E.idx] }; return nil }
            if t == "body" { W.show(false) } else { W.view = t; W.show(true); W.setView(t) }
        }
        C.style["visibility"] = t == "body" ? "visible" : "hidden"; toolbar(); pop()
    }
    // ---- 적용(미리보기 갱신) ----
    static func apply(_ now: Bool = false, _ noFk: Bool = false) {
        clearTimeout(tm)
        func go() {
            guard let E = ED else { return }; let c = E.cfg
            c.eng.n = Swift.max(1, Swift.min(4, c.eng.n ?? 0))
            if c.eng.mount == "fuse" && !(c.eng.n == 2 && c.eng.kind == "fan") { c.eng.mount = "wing" }
            do {
                let cap = seatCap(c)
                if (c.seats ?? 0) > cap { c.seats = cap; if let e = document.getElementById("aeSt") { e.setAttribute("max", n2(cap)); e.value = n2(cap); e.nextSibling?.textContent = n2(cap) } }
            }
            let t = customType(c); t.al = [c.livery % ACL.count, (c.livery + 1) % ACL.count]
            if E.idx < ACT.count { ACT[E.idx] = t } else { ACT.append(t) }
            let k = E.idx * 2; acHook.refresh(k); if acHook.K() != k { acHook.sel(k) }; if !noFk { fkCheck() }; pop()
            if tab != "body" && WT != nil { clearTimeout(wtT); wtT = setTimeout({ WT!.refresh() }, 300) }
        }
        if now { go() } else { tm = setTimeout({ go() }, 220) }
    }
    static func specKey(_ c: CusCfg) -> String { return n2(c.spec["fn"] ?? 1) + "/" + n2(c.spec["tf"] ?? 1) }
    static func fkCheck() {
        guard WT != nil, let E = ED else { return }
        let c = E.cfg, key = specKey(c); if key == fkKey { return }; fkKey = key; clearTimeout(fkT)
        if (c.spec["fn"] ?? 1) == 1 && (c.spec["tf"] ?? 1) == 1 { c.spec["fk"] = 1; fkPct = 1; fkInfo = ""; return }
        fkPct = 0; c.spec["fk"] = 1
        fkT = setTimeout({
            guard let E = ED else { return }; let cfgAt = E.cfg; let sp = specOf(spec: cfgAt.spec)
            WT!.fuseFk(sp, { fk, a, b in
                guard let E2 = ED, E2.cfg === cfgAt, key == specKey(cfgAt) else { return }
                cfgAt.spec["fk"] = fk; fkPct = 1
                fkInfo = a != nil ? "단면 Cd " + f1(a!, 2) + " / 기준 " + f1(b ?? 0, 2) + " (항력 반영됨)" : ""; apply(true, true)
            }, { p in fkPct = p; pop() })
        }, 700)
    }
    static func rg(_ id: String, _ l: String, _ v: Double, _ a: Double, _ b: Double, _ st: Double) -> String {
        return "<label><span>" + l + "</span><input type=\"range\" id=\"" + id + "\" min=\"" + n2(a) + "\" max=\"" + n2(b) + "\" step=\"" + n2(st) + "\" value=\"" + n2(v) + "\"><output>" + toFixed(v, 2) + "</output></label>"
    }
    static func sec(_ t: String, _ body: String, _ open: Bool) -> String { return "<details" + (open ? " open" : "") + "><summary>" + t + "</summary><div class=\"bd\">" + body + "</div></details>" }
    static func build() {
        guard let E = ED else { return }; let c = E.cfg, s = c.spec, e = c.eng
        let nm = (c.name ?? "").replacingOccurrences(of: "\"", with: "")
        var b = "<label><span>이름</span><input type=\"text\" id=\"aeN\" maxlength=\"16\" value=\"" + nm + "\"></label>"
        b += "<label><span>기본 기체</span><select id=\"aeB\">"
        for (i, t) in ACT.prefix(nDef()).enumerated() { b += "<option value=\"" + String(i) + "\"" + (i == c.base ? " selected" : "") + ">" + t.n + "</option>" }
        b += "</select></label><label><span>항공사 도장</span><select id=\"aeL\">"
        for (i, l) in ACL.enumerated() { b += "<option value=\"" + String(i) + "\"" + (i == c.livery ? " selected" : "") + ">" + l.n + "</option>" }
        b += "</select></label>"
        do { let cap = seatCap(c); c.seats = Swift.min((c.seats ?? 0) != 0 ? c.seats! : cap, cap)
            b += "<label><span>좌석 수</span><input type=\"range\" id=\"aeSt\" min=\"2\" max=\"" + n2(cap) + "\" step=\"1\" value=\"" + n2(c.seats!) + "\"><output>" + n2(c.seats!) + "</output></label>" }
        var h = sec("기본", b, true)
        let en = e.n ?? 0, ek = e.kind ?? "", em = e.mount ?? ""
        var b2 = "<label><span>개수</span><select id=\"aeEn\">"
        for n in 1...4 { b2 += "<option" + (n == en ? " selected" : "") + ">" + String(n) + "</option>" }
        b2 += "</select></label><label><span>종류</span><select id=\"aeEk\"><option value=\"fan\"" + (ek == "fan" ? " selected" : "") + ">터보팬</option><option value=\"prop\"" + (ek == "prop" ? " selected" : "") + ">터보프롭</option></select></label>"
        b2 += "<label><span>장착</span><select id=\"aeEm\"><option value=\"wing\"" + (em == "wing" ? " selected" : "") + ">날개</option><option value=\"fuse\"" + (em == "fuse" ? " selected" : "") + ">동체 후방(2발 팬)</option></select></label>"
        b2 += rg("aeEs", "엔진 크기", e.sc ?? 1, 0.4, 1.5, 0.01) + rg("aeEt", "출력 배율", e.tm ?? 1, 0.4, 2.2, 0.01)
        h += sec("엔진", b2, true)
        for (k, n, L) in SL {
            var bb = ""
            if k == "wl" { bb += "<label><span>윙렛 사용</span><input type=\"checkbox\" id=\"aeWl\"" + ((s["wl"] ?? 0) != 0 ? " checked" : "") + "></label>" }
            if k == "tail" { bb += "<label><span>T형 꼬리</span><input type=\"checkbox\" id=\"aeTt\"" + ((s["tt"] ?? 0) != 0 ? " checked" : "") + "></label>" }
            for r in L { bb += rg("ae_" + r.key, r.label, s[r.key] ?? 0, r.lo, r.hi, r.step) }
            if k == "fus" {
                bb += "<label><span>동체 재질</span><select id=\"aeFm\">"
                for (i, m) in FMN.enumerated() { bb += "<option value=\"" + String(i) + "\"" + (Double(i) == (s["fm"] ?? 0) ? " selected" : "") + ">" + m + "</option>" }
                bb += "</select></label><label><span>동체 색</span><select id=\"aeFc\">"
                for (i, q) in FCOL.enumerated() { bb += "<option value=\"" + String(i) + "\"" + ((q.1 != nil ? Double(q.1!) : nil) == s["fc"] ? " selected" : "") + ">" + q.0 + "</option>" }
                bb += "</select></label>"
            }
            h += sec(n, bb, false)
        }
        h += "<div class=\"bt\"><button id=\"aeSv\">저장</button><button id=\"aeGo\">저장하고 출발</button><button id=\"aeDl\">삭제</button><button id=\"aeCn\">닫기</button><button id=\"aeCp\">공유 코드 복사</button><button id=\"aeIm\">코드 불러오기</button></div>"
        let keep = P.querySelectorAll("details").map { $0.open }; P.innerHTML = h
        if !keep.isEmpty { for (i, d) in P.querySelectorAll("details").enumerated() { if i < keep.count { d.open = keep[i] } } }
        wire()
    }
    static func wire() {
        guard let E = ED else { return }; let c = E.cfg, e = c.eng
        func q(_ id: String) -> El { return g(id) }
        q("aeN").oninput = { ev in let t = ev.target!.value.trimmingCharacters(in: .whitespacesAndNewlines); c.name = t.isEmpty ? "커스텀" : t }
        q("aeB").onchange = { ev in
            let n = c.name, l = c.livery, f = fromBase(Int(Double(ev.target!.value) ?? 0)); f.name = n; f.livery = l; ED!.cfg = f; fkKey = ""; fkCheck(); build(); apply(true)
        }
        q("aeL").onchange = { ev in c.livery = Int(Double(ev.target!.value) ?? 0); apply(true) }
        q("aeSt").oninput = { ev in c.seats = Double(ev.target!.value) ?? 0; ev.target!.nextSibling?.textContent = n2(c.seats!); apply() }
        q("aeEn").onchange = { ev in e.n = Int(Double(ev.target!.value) ?? 0); build(); apply(true) }
        q("aeEk").onchange = { ev in e.kind = ev.target!.value; build(); apply(true) }
        q("aeEm").onchange = { ev in e.mount = ev.target!.value; apply(true) }
        q("aeEs").oninput = { ev in e.sc = Double(ev.target!.value) ?? 0; ev.target!.nextSibling?.textContent = toFixed(e.sc!, 2); apply() }
        q("aeEt").oninput = { ev in e.tm = Double(ev.target!.value) ?? 0; ev.target!.nextSibling?.textContent = toFixed(e.tm!, 2); apply() }
        for (_, _, L) in SL { for r in L {
            let key = r.key
            q("ae_" + key).oninput = { ev in let v = Double(ev.target!.value) ?? 0; c.spec[key] = v; ev.target!.nextSibling?.textContent = toFixed(v, 2); apply() }
        } }
        q("aeWl").onchange = { ev in c.spec["wl"] = ev.target!.checked ? 1 : 0; apply(true) }
        q("aeTt").onchange = { ev in c.spec["tt"] = ev.target!.checked ? 1 : 0; apply(true) }
        q("aeFm").onchange = { ev in c.spec["fm"] = Double(ev.target!.value) ?? 0; apply(true) }
        q("aeFc").onchange = { ev in
            let i = Int(Double(ev.target!.value) ?? 0)
            if let col = FCOL[i].1 { c.spec["fc"] = Double(col) } else { c.spec["fc"] = nil }; apply(true)
        }
        q("aeSv").onclick = { _ in save(false) }; q("aeGo").onclick = { _ in save(true) }
        q("aeDl").onclick = { _ in
            if ED!.slot >= 0 && confirm("이 기체를 삭제할까요?") { CUS.remove(at: ED!.slot); cusSave(); close(true) } else { close(false) }
        }
        q("aeCn").onclick = { _ in close(false) }
        q("aeCp").onclick = { _ in shareCopy() }; q("aeIm").onclick = { _ in shareLoad() }
        q("aeDl").style["display"] = E.slot >= 0 ? "" : "none"
    }
    /* 공유 코드: 형상을 짧은 글자열로 만들어 복사/붙여넣기 (다른 사람·다른 기기와 기체 주고받기). 불러올 때는 모든 값을 슬라이더 범위로 보정 */
    static func shareEnc(_ c: CusCfg) -> String {
        var o: [String: Any] = ["n": c.name ?? "", "b": c.base, "l": c.livery, "t": c.seats ?? 0, "s": c.spec, "e": c.eng.toJSON()]
        if c.seats == nil { o["t"] = NSNull() }
        return SHP + btoaUTF8(jsonStringify(o))
    }
    struct ShareErr: Error {}
    static func i0(_ v: Any?) -> Int { if let d = v as? Double { return d.isFinite && abs(d) < 2e9 ? Int(d) : 0 }; if let n = v as? NSNumber { return n.intValue }; return 0 }
    static func numv(_ v: Any?, _ lo: Double, _ hi: Double, _ d: Double) -> Double {
        if let n = v as? NSNumber, !(v is Bool) { let x = n.doubleValue; if x.isFinite { return Swift.max(lo, Swift.min(hi, x)) } }
        return d
    }
    static func truthy(_ v: Any?) -> Bool { if let n = v as? NSNumber { return n.doubleValue != 0 }; if let s = v as? String { return !s.isEmpty }; return false }
    static func shareDec(_ txt: String?) throws -> CusCfg {
        let m = (txt ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !m.hasPrefix(SHP) { throw ShareErr() }
        guard let js = atobUTF8(String(m.dropFirst(SHP.count))), let o = jsonParse(js) as? [String: Any] else { throw ShareErr() }
        let nb = nDef(), b = Swift.max(0, Swift.min(nb - 1, i0(o["b"]))), f = fromBase(b)
        var rng: [String: (Double, Double)] = [:]; for (_, _, L) in SL { for r in L { rng[r.key] = (r.lo, r.hi) } }
        let os = o["s"] as? [String: Any]
        for (k, r) in rng { f.spec[k] = numv(os?[k], r.0, r.1, f.spec[k] ?? 0) }
        f.spec["wl"] = truthy(os?["wl"]) ? 1 : 0; f.spec["tt"] = truthy(os?["tt"]) ? 1 : 0
        f.spec["fm"] = Double(Swift.max(0, Swift.min(FMN.count - 1, i0(os?["fm"]))))
        var fcv: Double? = nil
        if let osv = os { let raw = osv["fc"]; if raw == nil || raw is NSNull { fcv = nil } else if let n = raw as? NSNumber, FCOL.contains(where: { $0.1 != nil && Double($0.1!) == n.doubleValue }) { fcv = n.doubleValue } }
        f.spec["fc"] = fcv
        let e = (o["e"] as? [String: Any]) ?? [:]
        let en = i0(e["n"]); f.eng.n = Swift.max(1, Swift.min(4, en != 0 ? en : (f.eng.n ?? 0)))
        f.eng.kind = (e["kind"] as? String) == "prop" ? "prop" : "fan"; f.eng.mount = (e["mount"] as? String) == "fuse" ? "fuse" : "wing"
        f.eng.sc = numv(e["sc"], 0.4, 1.5, f.eng.sc ?? 1); f.eng.tm = numv(e["tm"], 0.4, 2.2, 1)
        f.livery = Swift.max(0, i0(o["l"])); let ot = i0(o["t"]); f.seats = Double(Swift.max(1, Swift.min(600, ot != 0 ? ot : Int(f.seats ?? 1))))
        var nmv = "공유"; if let ns = o["n"] as? String, !ns.isEmpty { nmv = ns }; f.name = String(nmv.prefix(16)); return f
    }
    static func shareCopy() {
        let code = shareEnc(ED!.cfg)
        if clipboardWriteText(code) { tst("공유 코드를 복사했어요") } else { _ = prompt("공유 코드 (복사하세요)", code) }
    }
    static func shareLoad() {
        guard let t = prompt("공유 코드를 붙여넣으세요", ""), !t.isEmpty else { return }
        let f: CusCfg; do { f = try shareDec(t) } catch { tst("코드를 읽을 수 없어요"); return }
        ED!.cfg = f; fkKey = ""; fkCheck(); build(); apply(true); tst("불러왔어요: " + (f.name ?? "") + " (저장하면 슬롯에 담겨요)")
    }
    static func endEdit() {
        ED = nil; clearTimeout(tm); clearTimeout(fkT); clearTimeout(wtT); acp.classList.remove("ed")
        if let W = WT { W.show(false); W.fuseFk(Spec(), { _, _, _ in }) }
        C.style["visibility"] = "visible"
    }
    static func save(_ go: Bool) {
        guard let E = ED else { return }; let c = E.cfg; if c.name == nil || c.name!.isEmpty { c.name = "커스텀" }
        if E.slot >= 0 { CUS[E.slot] = c }
        else if CUS.count >= CUSMAX { tst("저장 슬롯이 가득 찼어요 (최대 " + String(CUSMAX) + "개) — 기존 기체를 삭제하세요"); return }
        else { CUS.append(c); E.slot = CUS.count - 1 }
        cusSave(); let idx = nDef() + E.slot; cusRebuild(); endEdit(); acHook.fill(); acHook.sel(idx * 2); acHook.refresh(idx * 2); tst("저장했어요: " + (c.name ?? ""))
        if go { g("acGo").click() }
    }
    static func close(_ sel: Bool) { endEdit(); cusRebuild(); acHook.fill(); if sel { acHook.sel(0) } }
    static func open() {
        let k = acHook.K(), i = k >> 1; guard i < ACT.count else { return }; let T = ACT[i]
        var cfg: CusCfg, slot = -1
        if T.cus { slot = i - nDef(); cfg = cloneCfg(CUS[slot]) } else { cfg = fromBase(i); if CUS.count >= CUSMAX { tst("저장 슬롯이 가득 찼어요 (최대 " + String(CUSMAX) + "개)"); return } }
        ED = AcEdState(cfg, slot, slot >= 0 ? i : ACT.count); if slot < 0 { cfg.name = "MY-" + String(CUS.count + 1) }
        fkKey = specKey(cfg); fkPct = 1; fkInfo = ""; tab = "body"; Pp.hidden = !popOpen
        acp.classList.add("ed"); build(); toolbar(); apply(true, true)
    }
}

func ext88ed_initAcEdit() {
    guard document.getElementById("acp") != nil else { return }
    typealias A = ACED
    A.acp = A.g("acp")
    let style = document.createElement("style"); style.textContent = ACED_CSS; document.head.appendChild(style)
    A.P = document.createElement("div"); A.P.id = "aed"; A.acp.insertBefore(A.P, A.g("acR"))
    // 가운데 큰 화면: 툴바 + 스테이지(3D 캔버스, 풍동 캔버스, 성능 팝업)
    A.V = A.g("acV"); A.C = A.g("acC"); A.Tb = document.createElement("div"); A.St = document.createElement("div"); A.Pp = document.createElement("div")
    A.Tb.id = "aTb"; A.St.id = "aSt"; A.Pp.id = "aep"; A.V.insertBefore(A.Tb, A.V.firstChild); A.V.insertBefore(A.St, A.Tb.nextSibling); A.St.appendChild(A.C); A.St.appendChild(A.Pp)
    if let W = WT { W.initStage(A.St) }
    if let W = WT { W.on = { _ in A.pop() } }
    let b = document.createElement("button"); b.id = "acEd"; b.textContent = "기체 편집"; A.edBtn = b
    b.onclick = { _ in A.open() }; A.g("acB").insertBefore(b, A.g("acBk"))
    // 선택이 바뀔 때 버튼 이름: 커스텀이면 '이 기체 편집', 아니면 '복제해서 편집'
    let sel0 = acHook.sel
    acHook.sel = { k in sel0(k); if (k >> 1) < ACT.count { b.textContent = ACT[k >> 1].cus ? "이 기체 편집" : "복제해서 편집" } }
    A.g("acBk").addEventListener("click") { _ in if A.ED != nil { A.endEdit(); cusRebuild(); acHook.fill() } }
}
