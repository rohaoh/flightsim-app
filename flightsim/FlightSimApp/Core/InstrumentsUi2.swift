// 07-instruments-ui.js (UI 구성부): 버튼 아이콘, 조작 패널, 다이얼, 스로틀, ui()
import Foundation

/* ===================== UI ===================== */
final class BTT {
    var m: [String: El] = [:]
    subscript(_ k: String) -> El { get { return m[k] ?? El(tag: "button") } set { m[k] = newValue } }
    var sd: El { return self["sd"] }; var sa: El { return self["sa"] }; var sr: El { return self["sr"] }; var ss: El { return self["ss"] }; var sf: El { return self["sf"] }
}
let BT = BTT()
let BIC: [(String, String)] = [("coin", "M12 3a9 9 0 100 18 9 9 0 000-18zM14.5 9.5c-.5-1-1.5-1.5-2.5-1.5-1.4 0-2.5.8-2.5 2s1 1.7 2.5 2 2.5.8 2.5 2-1.1 2-2.5 2c-1 0-2-.5-2.5-1.5M12 6v2M12 16v2"), ("tug", "M3 16V8h9v8M12 11h5l3 3v2M3 16h17M7 19a2 2 0 100-4 2 2 0 000 4zM16 19a2 2 0 100-4 2 2 0 000 4z"), ("gear", "M12 3v6M8 9h8M12 11a4 4 0 100 8 4 4 0 000-8z"), ("flap", "M3 7h18M5 12h12l4 5H5z"), ("brake", "M12 3a9 9 0 100 18 9 9 0 000-18zM12 9a3 3 0 100 6 3 3 0 000-6z"), ("assist", "M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z M9 12l2 2 4-4"), ("cam", "M3 8h4l2-3h6l2 3h4v11H3zM12 11a3 3 0 100 6 3 3 0 000-6z"), ("spoil", "M3 18h18M6 18l2-8h8l2 8"), ("rev", "M9 14L4 9l5-5M4 9h10a6 6 0 010 12h-3"), ("up", "M12 19V5M6 11l6-6 6 6"), ("down", "M12 5v14M6 13l6 6 6-6"), ("tup", "M6 15l6-6 6 6"), ("tdn", "M6 9l6 6 6-6"), ("sun", "M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6L7 7M17 17l1.4 1.4M5.6 18.4L7 17M17 7l1.4-1.4M12 8a4 4 0 100 8 4 4 0 000-8z"), ("plane", "M21 16v-2l-8-5V3.5a1.5 1.5 0 00-3 0V9l-8 5v2l8-2.5V19l-2 1.5V22l3.5-1 3.5 1v-1.5L13 19v-5.5z"), ("land", "M12 3v12M6 11l6 6 6-6M4 21h16"), ("ring", "M12 4a8 8 0 100 16 8 8 0 000-16zM12 9a3 3 0 100 6 3 3 0 000-6z"), ("free", "M4 12l16-8-6 16-2-7z"), ("play", "M7 4l13 8-13 8z"), ("clock", "M12 3a9 9 0 100 18 9 9 0 000-18zM12 7v5l3 2"), ("plus", "M12 5v14M5 12h14"), ("minus", "M5 12h14"), ("engine", "M5 8h9l4 2v4l-4 2H5zM9 12h3M2 10v4"), ("fuel", "M5 21V5a2 2 0 012-2h6a2 2 0 012 2v16M4 21h10M15 9h2a2 2 0 012 2v5a1.5 1.5 0 003 0V9l-3-3M7 8h6"), ("power", "M12 3v9M6.4 6.4a8 8 0 1011.2 0"), ("left", "M15 6l-6 6 6 6"), ("right", "M9 6l6 6-6 6"), ("rew", "M11 7l-5 5 5 5M18 7l-5 5 5 5"), ("ff", "M6 7l5 5-5 5M13 7l5 5-5 5"), ("nav", "M12 2l7 19-7-4-7 4z"), ("handle", "M12 3v8M7 11h10v4H7zM12 15v6"), ("drop", "M12 3s6 6 6 11a6 6 0 01-12 0c0-5 6-11 6-11z"), ("eject", "M5 15l7-9 7 9zM5 19h14"), ("fire", "M12 3c1 4 5 5 5 10a5 5 0 01-10 0c0-2 1-3 2-4 0 2 1 3 2 3 0-3-1-6 1-9z"), ("warn", "M12 3l10 18H2zM12 10v5M12 18v.01"), ("restart", "M4 12a8 8 0 018-8 8 8 0 016 3M20 4v5h-5M20 12a8 8 0 01-8 8 8 8 0 01-6-3M4 20v-5h5"), ("globe", "M12 3a9 9 0 100 18 9 9 0 000-18zM3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18"), ("snd", "M4 9v6h4l5 4V5L8 9zM16 9a4 4 0 010 6"), ("mute", "M4 9v6h4l5 4V5L8 9zM17 9l5 6M22 9l-5 6"), ("gyro", "M8 3h8a1 1 0 011 1v16a1 1 0 01-1 1H8a1 1 0 01-1-1V4a1 1 0 011-1zM11 18h2"), ("layout", "M4 4h7v7H4zM13 4h7v4h-7zM13 11h7v9h-7zM4 14h7v6H4z"), ("hud", "M12 3v4M12 17v4M3 12h4M17 12h4M12 9a3 3 0 100 6 3 3 0 000-6z"), ("gauge", "M4 18a8 8 0 1116 0M12 18l4-6"), ("help", "M12 3a9 9 0 100 18 9 9 0 000-18zM9.5 9.5a2.5 2.5 0 115 0c0 1.5-2.5 2-2.5 3.5M12 17v.01"), ("zin", "M11 4a7 7 0 100 14 7 7 0 000-14zM21 21l-5-5M8 11h6M11 8v6"), ("zout", "M11 4a7 7 0 100 14 7 7 0 000-14zM21 21l-5-5M8 11h6"), ("pc", "M3 5h18v11H3zM8 20h8M12 16v4"), ("fold", "M6 9l6 6 6-6"), ("swap", "M7 4L3 8l4 4M3 8h14M17 20l4-4-4-4M21 16H7")]
let ICR: [(String, String)] = [("소화제", "drop"), ("핸들", "handle"), ("탈출", "eject"), ("화재", "fire"), ("폭발|파괴", "warn"), ("^(활주로|공중)$", "restart"), ("방향→", "nav"), ("고도.*[−-]", "down"), ("고도", "up"), ("방향.*[−-]", "left"), ("방향", "right"), ("속도.*[−-]", "rew"), ("속도", "ff"), ("AP", "power"), ("기어", "gear"), ("플랩", "flap"), ("브레이크", "brake"), ("보조", "assist"), ("시점", "cam"), ("스포일러", "spoil"), ("역추진", "rev"), ("트림 ▲", "tup"), ("트림 ▼", "tdn"), ("낮/", "sun"), ("출발 공항", "plane"), ("도착 공항", "land"), ("링", "ring"), ("자유 비행", "free"), ("시작", "play"), ("시간 연동", "clock"), ("시각 \\+", "plus"), ("시각", "minus"), ("엔진", "engine"), ("연료", "fuel"), ("자동착륙|접근", "land")]
func icFor(_ t: String) -> String? { for (r, n) in ICR { if reTest(r, t) { return n } }; return nil }
func svgIcon(_ d: String) -> String { return encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='#000' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'><path d='" + d + "'/></svg>") }

@discardableResult
func grp(_ par: El, _ title: String, _ items: [(String, () -> Void, String?)], _ open: Bool = false) -> El {
    let d = el("details", "", par); if open { d.open = true }; el("summary", "", d).textContent = title
    let g = el("div", "g", d)
    for (t, f, id) in items {
        let b = el("button", "", g); b.textContent = t
        do { if let n = icFor(t) { b.dataset["ic"] = n } }
        b.onclick = { _ in snd.initAudio(); f() }
        if let id = id { BT[id] = b }
    }
    return d
}
@discardableResult
func grp(_ par: El, _ title: String, _ items: [(String, () -> Void)], _ open: Bool = false) -> El {
    return grp(par, title, items.map { ($0.0, $0.1, nil as String?) }, open)
}

final class DragT { var id: String; var o: Double; var n: Int; init(_ id: String, _ o: Double, _ n: Int) { self.id = id; self.o = o; self.n = n } }
var LKL: [(String, String)] = [("nav", "항법등 (NAV)"), ("bcn", "비콘 (BCN)"), ("stb", "스트로브 (STRB)"), ("lnd", "착륙등 (LAND)"), ("txi", "택싱등 (TAXI)"), ("tof", "이탈등 (RWY T/O)"), ("logo", "로고등 (LOGO)")]

func core07_initUi() {
    do { // 아이콘 CSS
        let stl = document.createElement("style")
        stl.textContent = BIC.map { (k, d) in "[data-ic=\"" + k + "\"]{--m:url(\"data:image/svg+xml," + svgIcon(d) + "\")}" }.joined(separator: "\n")
        document.head.appendChild(stl)
    }
    do {
        let m: [(String, String)] = [("tbmo", "coin"), ("tbe", "layout"), ("tbu", "hud"), ("tbr", "globe"), ("tbm", "snd"), ("tbs", "clock"), ("tbp", "gauge"), ("gyroBtn", "gyro"), ("tbzi", "zin"), ("tbzo", "zout"), ("tbv", "pc"), ("tbh", "help"), ("apToggle", "power"), ("apRoute", "nav"), ("nsw", "swap")]
        for (k, v) in m { if let b = document.getElementById(k) { b.dataset["ic"] = v } }
        for k in ["tbm", "tbs", "tbzi", "tbzo", "tbh", "tbr"] { document.getElementById(k)?.classList.add("ico") }
        for b in document.querySelectorAll("[data-ap]") {
            let parts = (b.dataset["ap"] ?? "").split(separator: ":", omittingEmptySubsequences: false).map(String.init); let k = parts[0], d = Double(parts.count > 1 ? parts[1] : "") ?? 0
            b.dataset["ic"] = k == "a" ? (d < 0 ? "down" : "up") : k == "h" ? (d < 0 ? "left" : "right") : (d < 0 ? "rew" : "ff")
        }
    }
    do {
        for g in document.querySelectorAll(".apGroup") {
            guard let b0 = g.querySelector("[data-ap]") else { continue }
            let parts = (b0.dataset["ap"] ?? "").split(separator: ":", omittingEmptySubsequences: false).map(String.init); let k = parts[0], step = abs(Double(parts.count > 1 ? parts[1] : "") ?? 0)
            var t = ""
            for i in 0..<24 { let a = i * 15; t += "<line x1=\"32\" y1=\"3\" x2=\"32\" y2=\"" + (i % 2 != 0 ? "5.5" : "7.5") + "\" stroke=\"" + (i % 2 != 0 ? "#6f8796" : "#cfe6f3") + "\" stroke-width=\"1.6\" transform=\"rotate(" + String(a) + " 32 32)\"/>" }
            let dl = document.createElement("div"); dl.className = "dial"
            dl.innerHTML = "<svg viewBox=\"0 0 64 64\"><circle cx=\"32\" cy=\"32\" r=\"31\" fill=\"#10171d\" stroke=\"#000\" stroke-width=\"1.5\"/>" + t + "<g class=\"kn\"><circle cx=\"32\" cy=\"32\" r=\"21\" fill=\"url(#kg)\" stroke=\"#0b0d0f\" stroke-width=\"1.5\"/><circle cx=\"32\" cy=\"32\" r=\"21\" fill=\"none\" stroke=\"#ffffff22\" stroke-width=\"3\" stroke-dasharray=\"1.6 2.2\"/><circle cx=\"32\" cy=\"32\" r=\"14\" fill=\"#2a3239\" stroke=\"#ffffff30\"/><line x1=\"32\" y1=\"14\" x2=\"32\" y2=\"24\" stroke=\"#fff\" stroke-width=\"3\" stroke-linecap=\"round\"/></g><defs><radialGradient id=\"kg\" cx=\".35\" cy=\".3\"><stop offset=\"0\" stop-color=\"#7b8894\"/><stop offset=\"1\" stop-color=\"#2b333b\"/></radialGradient></defs></svg><i class=\"dm\">−</i><i class=\"dp\">+</i>"
            let kn = dl.querySelector(".kn")!
            var rot = 0.0, acc = 0.0, last = 0.0, mv = 0.0, down = false
            let fireD: (Double) -> Void = { n in
                snd.initAudio(); apAdj(k, n * step); rot += n * 30; kn.setAttribute("transform", "rotate(" + jsNumberString(rot) + " 32 32)")
            }
            let ang: (Ev) -> Double = { e in let r = dl.getBoundingClientRect(); return atan2(e.clientY - r.top - r.height / 2, e.clientX - r.left - r.width / 2) * 180 / Double.pi }
            dl.addEventListener("pointerdown") { e in down = true; mv = 0; acc = 0; last = ang(e); dl.setPointerCapture(e.pointerId) }
            dl.addEventListener("pointermove") { e in
                if !down { return }
                let a = ang(e); var d = a - last; if d > 180 { d -= 360 }; if d < -180 { d += 360 }; last = a; mv += abs(d); acc += d
                while acc >= 30 { acc -= 30; fireD(1) }; while acc <= -30 { acc += 30; fireD(-1) }
            }
            dl.addEventListener("pointerup") { e in
                if !down { return }; down = false
                if mv < 8 { let r = dl.getBoundingClientRect(); fireD(e.clientX > r.left + r.width / 2 ? 1 : -1) }
            }
            dl.addEventListener("pointercancel") { _ in down = false }
            dl.addEventListener("wheel") { e in e.preventDefault(); fireD(e.deltaY < 0 ? 1 : -1) }
            g.appendChild(dl); if let ar = g.querySelector("#apRoute") { g.appendChild(ar) }
        }
    }
    do {
        let c = DOM("cockpit"), b = DOM("pfdOnly"); b.dataset["ic"] = "gauge"
        b.onclick = { _ in let on = c.classList.toggle("po"); b.toggle("on", on); b.textContent = on ? "전체" : "PFD만" }
    }
    let L = DOM("L"), Rt = DOM("Rt")
    grp(L, "조종", [("기어 (G)", gear, "g"), ("플랩 (V)", flap, "f"), ("브레이크 (B)", brk, "b"), ("보조 (T)", asst, "a"), ("시점 (C)", camN, nil), ("스포일러 (Z)", spl, nil), ("역추진 (N)", rev, nil), ("트림 ▲ (])", { trm(0.05) }, nil), ("트림 ▼ ([)", { trm(-0.05) }, nil), ("낮/노을/밤 (L)", sky, nil)], true)
    grp(L, "비행 설정", [("출발 공항", cycDep, "sd"), ("도착 공항", cycDst, "sa"), ("도착 게이트 변경", {
        CFG.dgate = Double((Int(CFG.dgate) + 1) % 99); if st.pax == 0 { st.tg = nil }; if let g = tgGate() { toast("도착 게이트 " + g.n) }
    }, nil), ("링 표시", cycRing, "sr"), ("자유 비행 (링·임무 없이)", freeT, "sf"), ("이 설정으로 시작 (활주로)", { CFG.st = "rwy"; reset(false) }, nil), ("이 설정으로 시작 (게이트)", { CFG.st = "gate"; reset(false) }, nil), ("이 설정으로 시작 (공중)", { reset(true) }, nil)], true)
    grp(L, "하늘·시간", [("시간 연동", skySyncT, "ss"), ("시각 +1h", { skyHr(1) }, nil), ("시각 −1h", { skyHr(-1) }, nil)], true)
    grp(L, "엔진·연료", [("엔진1 (K=전체)", { engT(0) }, "e0"), ("엔진2", { engT(1) }, "e1"), ("엔진 전체 (K)", { engT(2) }, nil), ("연료 시스템 (J)", fuelT, "fs"), ("연료 보급 패널 (한도·연료차)", { fspT?() }, nil)], true)
    do {
        let d = el("details", "", L); el("summary", "", d).textContent = "공항 · 연료 시세"; let g = el("div", "h", d)
        g.style.cssText = "max-width:236px;line-height:1.6;font-size:11px"
        let upd: () -> Void = {
            if P == nil || st == nil || !d.open { return }
            let p = P.position
            var RR: [(i: Int, sn: String, d: Double, b: Double, pr: Double)] = []
            for (i, r) in RW.enumerated() { let dx = r.x - p.x, dz = r.z - p.z; RR.append((i: i, sn: r.sn, d: hypot(dx, dz, 0), b: jsMod(atan2(dx, -dz) * 57.2958 + 360, 360), pr: fuelP(i))) }
            let mn = RR.map { $0.pr }.min() ?? Double.infinity
            RR.sort { $0.d < $1.d }
            g.innerHTML = RR.map { o -> String in
                let isT = o.i == st.tgt && !CFG.free
                var s = "<div" + (isT ? " style=\"color:#7fe3ff\"" : "") + ">" + (isT ? "> " : "") + "<b>" + o.sn + "</b> " + (apD(o.i).big ? "대형" : "소형") + " · "
                s += (o.d >= 1000 ? toFixed(o.d / 1000, 1) + "km" : jsNumberString(jsRound(o.d)) + "m") + " " + padStart(jsNumberString(jsMod(jsRound(o.b), 360)), 3, "0") + "° · $" + toFixed(o.pr, 2)
                s += (o.pr == mn ? " <span style=\"color:#34d399\">최저</span>" : "") + "</div>"
                return s
            }.joined()
        }
        d.addEventListener("toggle") { _ in upd() }; _ = setInterval(upd, 1000)
    }
    do {
        let cp: () -> Void = { let E = ltEff(); for (k, _) in LKL { LSW[k] = E[k] ? 1 : 0 } }
        var litems: [(String, () -> Void, String?)] = [("자동 조명 (AUTO)", { if LSW.auto != 0 { cp(); LSW.auto = 0 } else { LSW.auto = 1 } }, "lt_auto")]
        for (k, n) in LKL { litems.append((n, { if LSW.auto != 0 { cp(); LSW.auto = 0 }; LSW[k] = LSW[k] != 0 ? 0 : 1 }, "lt_" + k)) }
        grp(L, "조명", litems, true)
        _ = setInterval({
            if st == nil || P == nil { return }
            let E = ltEff()
            BT["lt_auto"].toggle("on", LSW.auto != 0); BT["lt_auto"].textContent = "조명 " + (LSW.auto != 0 ? "자동 (AUTO)" : "수동 (MANUAL)")
            for (k, n) in LKL { let b = BT["lt_" + k]; b.toggle("on", E[k]); b.textContent = n + (E[k] ? " ON" : " OFF") }
            if let qa = _elRegistry["ltqA"] {
                qa.toggle("on", LSW.auto != 0); qa.textContent = "AUTO " + (LSW.auto != 0 ? "ON" : "OFF")
                for (k, _) in LKL { let q = DOM("ltq_" + k); q.toggle("on", E[k]); q.querySelector("i")?.textContent = E[k] ? "ON" : "OFF" }
            }
        }, 300)
        do {
            let css = document.createElement("style"); css.textContent = "#ltq{display:none;position:fixed;right:calc(var(--sr,0px) + 8px);bottom:calc(var(--sb,0px) + 130px);z-index:8;width:176px;padding:8px;background:rgba(8,15,22,.86);border:1px solid var(--ln);border-radius:12px;gap:5px;flex-direction:column}#ltq.o{display:flex}#ltq b{font-size:12px;opacity:.8;text-align:center}#ltq button{display:flex;justify-content:space-between;align-items:center;padding:6px 10px;font-size:13px;font-weight:700;border-radius:8px}#ltq button i{font-style:normal;font-size:11px;opacity:.7}"; document.head.appendChild(css)
            let q = el("div", "", document.body); q.id = "ltq"; el("b", "", q).textContent = "기체 조명 (O)"
            let ba = el("button", "", q); ba.id = "ltqA"
            ba.onpointerdown = { e in e.preventDefault(); e.stopPropagation(); if LSW.auto != 0 { cp(); LSW.auto = 0 } else { LSW.auto = 1 } }
            for (k, n) in LKL {
                let b = el("button", "", q); b.id = "ltq_" + k; b.innerHTML = "<span>" + reReplace(n, " \\(.*\\)", "") + "</span><i>OFF</i>"
                b.onpointerdown = { e in e.preventDefault(); e.stopPropagation(); if LSW.auto != 0 { cp(); LSW.auto = 0 }; LSW[k] = LSW[k] != 0 ? 0 : 1 }
            }
            ltqT = { _ = q.classList.toggle("o") }; DOM("tbl").onclick = { _ in ltqT?() }
        }
    }
    grp(L, "오토파일럿 (P)", [("AP 켜기/끄기", apT, "p"), ("고도 −500", { apAdj("a", -500) }, nil), ("고도 +500", { apAdj("a", 500) }, nil), ("방향 −10°", { apAdj("h", -10) }, nil), ("방향 +10°", { apAdj("h", 10) }, nil), ("속도 −10", { apAdj("s", -10) }, nil), ("속도 +10", { apAdj("s", 10) }, nil), ("방향→활주로", apTo, nil)])
    grp(Rt, "비상 절차", [("1 엔진1 핸들", { handle(0) }, "h0"), ("3 엔진1 소화제", { bottle(0) }, "b0"), ("2 엔진2 핸들", { handle(1) }, "h1"), ("4 엔진2 소화제", { bottle(1) }, "b1"), ("X 비상탈출", ejectBtn, "ej")], true)
    grp(Rt, "고장 발생", [("7 엔진1 화재", { fire(0) }, nil), ("8 엔진2 화재", { fire(1) }, nil), ("5 좌엔진 폭발", { killEng(0) }, nil), ("6 우엔진 폭발", { killEng(1) }, nil), ("9 꼬리 파괴", killTail, nil), ("0 좌익 파괴", { killWing(0) }, nil), ("\\ 우익 파괴", { killWing(1) }, nil), ("' 동체 폭발", { destroyPart("f") }, nil)])
    grp(Rt, "외관", [("와이퍼 ON/OFF", wiperT, nil)])
    do {
        let d = grp(Rt, "기체 상태 (탭=즉시 파괴)", [(String, () -> Void, String?)]())
        d.querySelector(".g")!.innerHTML =
            "<svg id=\"sch\" viewBox=\"0 0 160 150\"><polygon id=\"sv-w0\" data-p=\"w0\" points=\"70,56 14,90 16,102 70,84\"/><polygon id=\"sv-w1\" data-p=\"w1\" points=\"90,56 146,90 144,102 90,84\"/>" +
            "<rect id=\"sv-e0\" data-p=\"e0\" x=\"42\" y=\"64\" width=\"11\" height=\"24\" rx=\"4\"/><rect id=\"sv-e1\" data-p=\"e1\" x=\"107\" y=\"64\" width=\"11\" height=\"24\" rx=\"4\"/>" +
            "<polygon id=\"sv-t\" data-p=\"t\" points=\"76,120 48,136 50,144 80,136 110,144 112,136 84,120\"/>" +
            "<path id=\"sv-f\" data-p=\"f\" d=\"M 80 10 C 87 10 90 26 90 42 L 90 116 L 84 138 L 76 138 L 70 116 L 70 42 C 70 26 73 10 80 10 Z\"/></svg>"
        for e in d.querySelectorAll("[data-p]") { e.addEventListener("click") { _ in destroyPart(e.dataset["p"] ?? "") } }
    }
    grp(L, "ILS 착륙", [("활주로 찾아 자동착륙", autoLand, nil), ("자동착륙 (I)", appr, nil), ("접근 상황에서 시작", apprStart, nil)], true)
    do {
        let d = grp(L, "체크리스트", [(String, () -> Void, String?)](), true); d.querySelector(".g")!.id = "ck"; DOM("ck").style["cursor"] = "pointer"
        DOM("ck").onclick = { _ in CKP = CKP < 0 ? 0 : CKP >= 6 ? -1 : CKP + 1 }
    }
    grp(Rt, "다시 시작", [("활주로", { CFG.st = "rwy"; reset(false) }), ("게이트", { CFG.st = "gate"; reset(false) }), ("공중", { reset(true) })])
    /*FIT*/
    do {
        let css = document.createElement("style")
        css.textContent = "#cockpit,body.mob #cockpit{width:340px}#cockpit.po,body.mob #cockpit.po{width:520px}#cockpit.folded,body.mob #cockpit.folded{width:250px}" +
            "body.ext3 #L{align-items:flex-start}body.ext3 #L,body.ext3.mob #L{max-width:none}body.ext3 #L .ctlg{padding:4px 5px}body.ext3 #L .ctlg .g{grid-template-columns:repeat(5,32px);min-width:0;max-width:none;gap:4px}" +
            "body.ext3 #L .ctlg .g button{width:32px;height:32px;min-height:32px;padding:0;gap:0;font-size:0;justify-content:center}body.ext3 #L .ctlg .g button::before{content:\"\";flex:none;width:19px;height:19px;background:#fff;-webkit-mask:var(--m) center/contain no-repeat;mask:var(--m) center/contain no-repeat}body.ext3 #L .ctlg .g button::after{display:none}"
        document.head.appendChild(css)
        let PG = ["M12 3v10M8 17a2 2 0 104 0 2 2 0 10-4 0M12 17a2 2 0 104 0", "M3 9h11l7 7M3 9v3h10", "M12 4a8 8 0 100 16 8 8 0 100-16M9 15V9h4a2 2 0 010 4H9", "M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6zM9 12l2 2 4-4", "M3 7h4l2-3h6l2 3h4v12H3zM12 10a3 3 0 100 6 3 3 0 100-6", "M3 17h18M5 17L17 8M12 3v5M9 5l3-3 3 3", "M20 12H7M11 7l-5 5 5 5M20 6v12", "M12 20V5M6 11l6-6 6 6M5 21h14", "M12 4v15M6 13l6 6 6-6M5 3h14", "M12 8a4 4 0 100 8 4 4 0 100-8M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5M17.5 17.5L19 19M19 5l-1.5 1.5M6.500 17.5L5 19"]
        if let sum = document.querySelectorAll("#L summary").first(where: { $0.textContent == "조종" }), let d = sum.parentNode {
            d.classList.add("ctlg")
            for (i, b) in d.querySelectorAll(".g button").enumerated() {
                if i >= PG.count { continue }
                b.title = b.textContent; b.setAttribute("aria-label", b.textContent); b.dataset["ic"] = "pg"; b.style.setProperty("--m", "url(\"data:image/svg+xml," + svgIcon(PG[i]) + "\")")
            }
        }
    }
    addEventListener("resize") { _ in uiFit() }
    _ = setInterval({ document.body.classList.toggle("ext3", cm != 1 && !document.body.classList.contains("easy")); uiFit() }, 300)
    /*ENDFIT*/
    DOM("r1").onclick = { _ in reset(false) }; DOM("r2").onclick = { _ in reset(true) }; DOM("r0").onclick = { _ in DOM("msg").style["display"] = "none" }
    do {
        let TQ = DOM("tq"), FQ = DOM("fq"), H = 130.0, top = 10.0, tr = H - 20
        var drag: DragT? = nil
        let yv: (Ev, El) -> Double = { e, q in let r = q.getBoundingClientRect(); return (e.clientY - r.top) * (r.height != 0 ? q.offsetHeight / r.height : 1) }
        let pos: (Int) -> Double = { i in cl(st.thr + st.td[i], 0, 1) }
        let tm: (Ev) -> Void = { e in
            guard let drag = drag else { return }
            let i = drag.id == "t0" ? 0 : 1; var p = cl(1 - (yv(e, TQ) - top - drag.o) / tr, 0, 1); if abs(p - 0.5) < 0.025 { p = 0.5 }
            let n = p < 0.02 ? 0 : p > 0.98 ? 2 : p == 0.5 ? 1 : -1; if n >= 0 && n != drag.n { snd.click() }; drag.n = n
            if e.shiftKey { st.thr = p; st.td = [0, 0] } else { st.td[i] = cl(p - st.thr, -1, 1) }
        }
        let tb = DOM("tbar")
        tb.onpointerdown = { e in
            THT = nil; e.preventDefault(); e.stopPropagation(); tb.setPointerCapture(e.pointerId); let a = (pos(0) + pos(1)) / 2
            tb.dataset["o"] = jsNumberString(yv(e, TQ) - top - (1 - a) * tr); tb.dataset["n"] = "-1"
        }
        tb.onpointermove = { e in
            guard let o = tb.dataset["o"] else { return }
            var p = cl(1 - (yv(e, TQ) - top - (Double(o) ?? 0)) / tr, 0, 1); if abs(p - 0.5) < 0.025 { p = 0.5 }
            let n = p < 0.02 ? 0 : p > 0.98 ? 2 : p == 0.5 ? 1 : -1; if n >= 0 && String(n) != tb.dataset["n"] { snd.click() }; tb.dataset["n"] = String(n); st.thr = p; st.td = [0, 0]
        }
        tb.onpointerup = { _ in tb.dataset["o"] = nil }; tb.onpointercancel = { _ in tb.dataset["o"] = nil }
        let fm: (Ev) -> Void = { e in
            if st.dead { return }
            let f = cl(jsRound(3 - (yv(e, FQ) - top) / tr * 3), 0, 3); if f != st.flap { st.flap = f; snd.click() }
        }
        for (id, q, fn) in [("t0", TQ, tm), ("t1", TQ, tm), ("fh", FQ, fm)] as [(String, El, (Ev) -> Void)] {
            let h = DOM(id)
            h.onpointerdown = { e in
                THT = nil; e.preventDefault(); e.stopPropagation(); h.setPointerCapture(e.pointerId)
                drag = DragT(id, id == "fh" ? 0 : yv(e, q) - top - (1 - pos(id == "t0" ? 0 : 1)) * tr, -1); h.dataset["d"] = "1"
            }
            h.onpointermove = { e in if h.dataset["d"] != nil { fn(e) } }
            h.ondblclick = { _ in st.td = [0, 0]; snd.click() }
            let rel: (Ev) -> Void = { _ in h.dataset["d"] = nil; drag = nil }
            h.onpointerup = rel; h.onpointercancel = rel
        }
        let gh = DOM("gh")
        gh.onpointerdown = { e in e.preventDefault(); e.stopPropagation(); gh.setPointerCapture(e.pointerId); gh.dataset["y"] = jsNumberString(e.clientY) }
        gh.onpointerup = { e in
            let y0 = Double(gh.dataset["y"] ?? "") ?? 0; gh.dataset["y"] = nil
            let d = e.clientY - y0, want = abs(d) < 6 ? st.gt == 0 : d > 0
            if (st.gt != 0) != want { gear() }
        }
        gh.onpointercancel = { _ in gh.dataset["y"] = nil }
        UL = {
            let fy = top + (1 - st.flap / 3) * tr, gy = top + (st.gt != 0 ? 0.78 : 0.05) * (tr - 30)
            DOM("tbar").style["top"] = jsNumberString(top + (1 - (pos(0) + pos(1)) / 2) * tr) + "px"; DOM("t0").style["top"] = jsNumberString(top + (1 - pos(0)) * tr) + "px"; DOM("t1").style["top"] = jsNumberString(top + (1 - pos(1)) * tr) + "px"
            if ap.on != 0 { st.td = [0, 0] }
            DOM("fh").style["top"] = jsNumberString(fy) + "px"; DOM("gh").style["top"] = jsNumberString(gy) + "px"
            let mv = st.gd > 0.03 && st.gd < 0.97 && !st.dead, dn = st.gd >= 0.97
            for i in 0..<3 { DOM("gl" + String(i)).className = mv ? "lr" : dn ? "lg" : "" }
            DOM("tv").textContent = jsNumberString(jsRound(pos(0) * 100)) + "/" + jsNumberString(jsRound(pos(1) * 100))
        }
    }
    for (i, e) in document.querySelectorAll("#tq .sc i").enumerated() {
        let v = [1.0, 0.5, 0.0][i], nm = ["TO/GA", "HALF", "IDLE"][i]
        e.addEventListener("pointerdown") { ev in ev.stopPropagation(); ev.preventDefault() }
        e.addEventListener("click") { _ in
            snd.initAudio(); if st.dead || st.ej { return }
            if ap.on != 0 { toast("오토파일럿이 스로틀을 제어 중이야", "w"); return }
            THT = v; st.td = [0, 0]; toast("스로틀 → " + nm + " (천천히 이동)")
        }
    }
    do {
        let sel = DOM("mMap")
        sel.value = MAPKEY
        sel.onchange = { _ in LS.set("sim_map", sel.value); AppLifecycle.setSearch("?seed=" + jsNumberString(SEED) + "&size=" + sel.value) }
    }
    DOM("tbr").textContent = "#" + jsNumberString(jsMod(SEED, 1000)); DOM("tbr").onclick = { _ in AppLifecycle.setSearch("?seed=" + String(Int(rnd01() * 1e9) + 1)) }; DOM("tbm").onclick = { _ in muteT() }; DOM("tbs").onclick = { _ in slowT() }
    do { let b = document.createElement("button"); b.id = "tbff"; b.textContent = ""; b.dataset["ic"] = "ff"; b.classList.add("ico"); DOM("tbs").after(b); b.onclick = { _ in ffT() } }
    DOM("tbp").onclick = { _ in pfdOn = pfdOn == 0 ? 1 : 0; DOM("cockpit").style["display"] = pfdOn != 0 ? "block" : "none" }
    DOM("foldPfd").onclick = { _ in
        let c = DOM("cockpit"); _ = c.classList.toggle("folded"); DOM("foldPfd").textContent = c.classList.contains("folded") ? "펼치기" : "접기"; DOM("foldPfd").dataset["ic"] = c.classList.contains("folded") ? "tup" : "tdn"; DOM("foldPfd").setAttribute("aria-expanded", c.classList.contains("folded") ? "false" : "true")
    }
    DOM("apToggle").onclick = { _ in snd.initAudio(); apT() }
    do { var lt = 0.0; DOM("apRoute").onclick = { _ in snd.initAudio(); let n = performanceNow(); if n - lt < 500 { lt = 0; apNavT() } else { lt = n; apTo() } } }
    for b in document.querySelectorAll("[data-ap]") {
        b.onclick = { _ in snd.initAudio(); let parts = (b.dataset["ap"] ?? "").split(separator: ":", omittingEmptySubsequences: false).map(String.init); apAdj(parts[0], Double(parts.count > 1 ? parts[1] : "") ?? 0) }
    }
    DOM("stx").onclick = { _ in DOM("stl").style["display"] = "none" }; DOM("tbh").onclick = { _ in DOM("hp").style["display"] = "flex" }; DOM("tbf").onclick = { _ in fcT() }
    do {
        let F: [String: () -> Void] = ["gear": { gear() }, "flap": { flap() }, "spl": { spl() }, "ap": { apT() }, "nav": { apTo() }, "lnav": { apNavT() }, "aland": { autoLand() }, "splm": { splStep(-1) }, "e0": { engT(0) }, "e1": { engT(1) }, "wiper": { wpCycle() }, "fuel": { fuelT() }, "sky": { sky() }, "ltq": { ltqT?() }, "mute": { muteT() }, "ctr": { LK.y = 0; LK.p = 0 }, "aU": { apAdj("a", 500) }, "aD": { apAdj("a", -500) }, "hL": { apAdj("h", -10) }, "hR": { apAdj("h", 10) }, "sU": { apAdj("s", 10) }, "sD": { apAdj("s", -10) }]
        for b in document.querySelectorAll("#ckb button") { b.addEventListener("pointerdown") { e in e.preventDefault(); e.stopPropagation(); snd.initAudio(); F[b.dataset["f"] ?? ""]?() } }
    }
    DOM("tbc").onclick = { _ in let f = DOM("tb").classList.toggle("fold"); DOM("tbc").textContent = f ? "▼" : "▲" }
    do {
        var mt = 0.0
        DOM("tbmain").onclick = { _ in
            let n = performanceNow()
            if n - mt < 2500 { mt = 0; if fc != 0 { fcT() }; menuOpen() } else { mt = n; toast("한 번 더 누르면 메인 화면으로 나갑니다", "w") }
        }
    }
    for b in document.querySelectorAll("#fcp button") {
        let k = b.dataset["k"] ?? "", s = Double(b.dataset["s"] ?? "") ?? 0
        b.addEventListener("pointerdown") { e in e.preventDefault(); e.stopPropagation(); fcM.set(k, s) }
        for t in ["pointerup", "pointerleave", "pointercancel"] { b.addEventListener(t) { _ in fcM.set(k, 0) } }
    }
    DOM("hpx").onclick = { _ in DOM("hp").style["display"] = "none" }
    DOM("nsw").onclick = { _ in
        if st.pax != 0 { toast("승객 탑승 중에는 목적지를 바꿀 수 없어", "w"); return }
        if BK != nil { toast("예약 중에는 패드에서 항공편을 바꿔요", "w"); return }
        st.tgt = (st.tgt + 1) % RW.count; routeSet(); toast("목표 활주로: " + RW[st.tgt].name)
    }
}

var uiFitLast: [String: (k: Double, o: String)] = [:]
func uiFit() {
    let W = innerWidth, H = innerHeight
    func cl_(_ v: Double, _ a: Double, _ b: Double) -> Double { return Swift.max(a, Swift.min(b, v)) }
    let el: (String) -> El? = { document.getElementById($0) }
    func set(_ e: El?, _ k: Double, _ o: String) {
        guard let e = e else { return }
        if e.classes.contains("cu") { e.style["transform"] = nil; e.style["transform-origin"] = nil; uiFitLast[e.id] = nil; return }
        // 스케일이 1.5% 미만으로 흔들리는 것은 무시한다: 스케일 -> 요소 위치/--bh -> 다시 스케일 되먹임으로 값이 한쪽에 수렴하지 않고 오가면 매번 전체 스타일/레이아웃을 다시 하게 된다
        if let last = uiFitLast[e.id], last.o == o, Swift.abs(last.k - k) < 0.015, !(e.style["transform"] ?? "").isEmpty { return }
        uiFitLast[e.id] = (k, o)
        e.style["transform-origin"] = o; e.style["transform"] = "scale(" + toFixed(k, 3) + ")"
    }
    let ck = el("cockpit"), th = el("thr"); var ckW = 0.0, ckH = 0.0, thH = 0.0
    if let ck = ck, ck.offsetHeight != 0 {
        let f = ck.classes.contains("folded"), k = cl_(Swift.min(W * (ck.classes.contains("po") ? 0.6 : 0.46) / ck.offsetWidth, H * 0.45 / ck.offsetHeight), 0.4, 1.15)
        set(ck, k, f ? "right bottom" : "left bottom"); if !f { ckW = ck.offsetWidth * k; ckH = ck.offsetHeight * k }
    }
    if let th = th, th.offsetHeight != 0 {
        let k = cl_(Swift.min((W - ckW - 24) / th.offsetWidth, H * 0.42 / th.offsetHeight), 0.45, 1)
        set(th, k, "right bottom"); thH = th.offsetHeight * k
    }
    let bar = el("tb"), bb = bar != nil && bar!.offsetHeight != 0 ? bar!.getBoundingClientRect().bottom : 0
    for (id, below, o) in [("L", ckH, "left top"), ("Rt", thH, "right top")] {
        guard let e = el(id) else { continue }
        e.style["top"] = !e.classes.contains("cu") && bb > 0 && bb < H * 0.4 ? jsNumberString(jsRound(bb + 6)) + "px" : ""
        let k = cl_(Swift.min(W / 900, H / 720), 0.62, 1); set(e, k, o)
        if e.classes.contains("cu") { e.style["max-height"] = ""; continue }
        e.style["max-height"] = jsNumberString(jsRound(Swift.max(110, H - e.offsetTop - below - 18) / k)) + "px"
    }
}

func paint(_ id: String, _ c: String, _ s: String, _ o: Double? = nil) {
    let e = DOM(id); e.setAttribute("fill", c); e.setAttribute("stroke", s); e.style["opacity"] = jsNumberString(o ?? 1)
}
func ui() {
    ckU()
    do {
        for i in 0..<2 {
            let on = st.cut[i] == 0 && ew(i) != 0 && st.edead[i] == 0
            BT["e" + String(i)].toggle("on", on)
            BT["e" + String(i)].textContent = (engO.count > 2 ? (i != 0 ? "우측 엔진" : "좌측 엔진") : "엔진" + String(i + 1)) + (st.edead[i] != 0 || ew(i) == 0 ? " 파손" : on ? " ON" : " OFF")
        }
        BT["fs"].toggle("on", st.fsys); cfgU(); ringU(); BT["fs"].textContent = "연료 시스템 (J) " + (st.fsys ? "ON" : "OFF"); mi()
    }
    BT["g"].toggle("on", st.gt != 0); BT["f"].textContent = "플랩 (V) " + jsNumberString(st.flap); BT["b"].toggle("on", st.brake != 0); BT["a"].toggle("on", st.assist != 0); BT["p"].toggle("on", ap.on != 0)
    for i in 0..<2 {
        BT["h" + String(i)].toggle("used", st.cut[i] != 0); BT["h" + String(i)].toggle("bad", st.fire[i] > 0 && st.cut[i] == 0); BT["b" + String(i)].textContent = (i != 0 ? "4 엔진2" : "3 엔진1") + " 소화제 ×" + jsNumberString(st.bot[i]); BT["b" + String(i)].toggle("used", st.bot[i] == 0)
    }
    BT["ej"].toggle("bad", st.ej); UL()
    let OK = ["#10b981", "#a7f3d0"], FI = ["#f59e0b", "#fef08a"], DE = ["#991b1b", "#f87171"]
    for i in 0..<2 {
        let w = st.wing[i] != 0 ? OK : DE; paint("sv-w" + String(i), w[0], w[1], st.wing[i] != 0 ? 1 : 0.45)
        let e = st.edead[i] != 0 || ew(i) == 0 ? DE : st.fire[i] > 0 ? FI : st.cut[i] != 0 ? ["#64748b", "#cbd5e1"] : OK
        paint("sv-e" + String(i), e[0], e[1], st.edead[i] != 0 || ew(i) == 0 ? 0.45 : 1)
    }
    do { let a = st.tail != 0 ? OK : DE; paint("sv-t", a[0], a[1], st.tail != 0 ? 1 : 0.45) }
    do { let a = st.dead ? DE : OK; paint("sv-f", a[0], a[1], st.dead ? 0.45 : 1) }
    DOM("apState").textContent = ap.on != 0 ? "ENGAGED" + (ap.appr != 0 ? " · ILS" : ap.nav != 0 ? " · LNAV" : "") + (ap.taOn != 0 ? " · TERR" : "") : "STANDBY"; DOM("apRoute").toggle("on", ap.nav != 0); DOM("apState").style["color"] = ap.on != 0 ? "#4ade80" : "#f6bd55"
    DOM("apToggle").textContent = ap.on != 0 ? "DISENGAGE" : "AP ENGAGE"; DOM("apToggle").toggle("on", ap.on != 0)
    DOM("apAlt").textContent = jsNumberString(jsRound(ap.altT * 3.281 / 100) * 100) + " FT"; DOM("apHdg").textContent = padStart(jsNumberString(jsMod(jsRound(ap.hdgT), 360)), 3, "0") + "°"; DOM("apSpd").textContent = jsNumberString(jsRound(ap.spdT * 1.944)) + " KT"
    let b = brgTo(); DOM("na").style["transform"] = "rotate(" + jsNumberString(b.b - att().hd) + "deg)"
    do { let nb = DOM("nav").getBoundingClientRect(); if nb.height > 0 { DOM("mi").style["top"] = jsNumberString(jsRound(nb.bottom + 4)) + "px" } }
    DOM("nt").textContent = RW[st.tgt].sn + " " + (b.d >= 1000 ? toFixed(b.d / 1000, 1) + "km" : jsNumberString(jsRound(b.d)) + "m") + " · " + padStart(jsNumberString(jsMod(jsRound(b.b), 360)), 3, "0") + "°"
}

/// 07 의 최상위 실행 코드를 원래 순서대로 (PFD -> UI -> 입력 -> 배치 편집 -> HUD). Boot.swift 에서 호출.
func core07_init() {
    core07_initPfd()
    core07_initUi()
    core07_initInput()
    core07_initLayout()
    core07_initHud()
}
