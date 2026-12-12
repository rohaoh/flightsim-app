// 09-loop-groundops-tablet.js (7/?): 가상 태블릿 (비행 예약 / 탑승권)
import Foundation

final class Booking { var on = 0.0, tg = 0, tgg: Gate? = nil, dep = 0, no = "", gt: Gate? = nil, fc = "std" }
var BK: Booking? = nil
final class TabSel { var dep = 0, dg = 0, tg = 0, tgg = 0 }
final class TabT { var pg = "home", open = 0, sel: TabSel? = nil }
let TAB = TabT()

func bkGates(_ i: Int) -> [Gate] { return GA.filter { $0.i == i } }
func bkOK(_ q: Gate) -> Bool { return BK != nil && BK!.on == 0 && q.i == BK!.dep && (BK!.gt == nil || q === BK!.gt) }
func bkTarget() -> XZPos? {
    guard let BK = BK else { return nil }
    if let g = BK.gt { return g }
    var b: Gate? = nil, bd = 1e18; let p = P.position
    for q in bkGates(BK.dep) { let d = hypot(p.x - q.x, p.z - q.z, 0); if d < bd { bd = d; b = q } }
    if let b = b { return b }; return RW[BK.dep]
}
/// ext/70-economy 가 감싸므로 호출은 bkMakeHook 를 거친다 (원본의 window.bkMake 대응)
var bkMakeHook: (Int, Int, Int, Int) -> Void = { bkMakeBase($0, $1, $2, $3) }
func bkMake(_ dep: Int, _ dgi: Int, _ tg: Int, _ tgi: Int) { bkMakeHook(dep, dgi, tg, tgi) }
func bkMakeBase(_ dep: Int, _ dgi: Int, _ tg: Int, _ tgi: Int) {
    let dg = bkGates(dep), tgg = bkGates(tg); let b = Booking()
    b.dep = dep; b.tg = tg; b.gt = dg.isEmpty ? nil : dg[dgi % dg.count]; b.tgg = tgg.isEmpty ? nil : tgg[tgi % tgg.count]; b.no = "FS" + String(100 + dep * 10 + tg * 3); b.on = 0; BK = b
}
func bkInit(_ free: Bool) {
    BK = nil; if free || st == nil { return }
    let dep = CFG.dep, tg = CFG.dst, gl = bkGates(dep), gi = Int(CFG.gate), g: Gate? = CFG.st == "gate" && gi >= 0 && gi < gl.count ? gl[gi] : nil
    bkMake(dep, 0, tg, Int(CFG.dgate)); BK!.gt = g; if st.pax != 0 { BK!.on = 1; st.dep = dep; st.tg = BK!.tgg }
}
var tabSelInit: () -> Void = { tabSelInitBase() }   // ext 가 감싼다
func tabSelInitBase() {
    var best = 0, bd = 1e18
    for (i, r) in RW.enumerated() { let d = hypot(P.position.x - r.x, P.position.z - r.z, 0); if d < bd { bd = d; best = i } }
    let s = TabSel(); s.dep = best; s.dg = 0; s.tg = (best + 1) % RW.count; s.tgg = 0; TAB.sel = s
}
var tabAct: (String) -> Void = { a in tabActBase(a) }   // ext 가 감싼다
func tabActBase(_ a: String) {
    if TAB.sel == nil { tabSelInit() }; let S = TAB.sel!, n = RW.count
    func m(_ v: Int, _ d: Int, _ l: Int) -> Int { return ((v + d) % l + l) % l }
    if a == "cancel" { if let b = BK, b.on == 0 { BK = nil; toast("예약을 취소했어요") } }
    else if a == "swap" { let t = S.dep; S.dep = S.tg; S.tg = t; S.dg = 0; S.tgg = 0 }
    else if a == "book" {
        if BK != nil { toast("이미 예약이 있어요", "w"); return }; if st.pax != 0 { toast("승객 탑승 중이에요", "w"); return }
        bkMake(S.dep, S.dg, S.tg, S.tgg); let g = BK!.gt; bagBooked?()
        if CFG.free { CFG.free = false; CFG.fb = 1; CFG.dst = BK!.tg; if st.pax == 0 { st.tgt = CFG.dst }; routeSet() } // 자유 비행 중 즉석 승객: 임무로 전환, 하차 후 자유 비행 복귀
        toast("예약 완료 " + BK!.no + " — " + RW[BK!.dep].sn + (g != nil ? " 게이트 " + g!.n : "") + "까지 직접 이동하세요 (순간이동 없음)", "g")
    } else {
        let k = String(a.dropLast()), d = a.hasSuffix("+") ? 1 : -1
        if k == "dep" { S.dep = m(S.dep, d, n); if S.dep == S.tg { S.tg = m(S.tg, 1, n) }; S.dg = 0 }
        else if k == "dg" { S.dg = m(S.dg, d, bkGates(S.dep).isEmpty ? 1 : bkGates(S.dep).count) }
        else if k == "tg" { S.tg = m(S.tg, d, n); if S.tg == S.dep { S.tg = m(S.tg, d, n) }; S.tgg = 0 }
        else if k == "tgg" { S.tgg = m(S.tgg, d, bkGates(S.tg).isEmpty ? 1 : bkGates(S.tg).count) }
    }
    tabRender()
}
func tabKm(_ m: Double) -> String { return m < 1000 ? jsNumberString(jsRound(m)) + " m" : toFixed(m / 1000, 1) + " km" }
func tabNav() -> String {
    guard let BK = BK else { return "" }
    let p = P.position
    let o: (x: Double, z: Double) = BK.on != 0 ? (BK.tgg != nil ? (BK.tgg!.x, BK.tgg!.z) : (RW[BK.tg].x, RW[BK.tg].z)) : (bkTarget().map { ($0.x, $0.z) } ?? (RW[BK.dep].x, RW[BK.dep].z))
    let d = hypot(p.x - o.x, p.z - o.z, 0)
    var h = #"<div class="ds">"# + (BK.on != 0 ? "도착 게이트" : "출발 게이트") + "까지 " + tabKm(d) + "</div>"
    if BK.on != 0 {
        let A = RW[BK.dep], B = RW[BK.tg], tt = hypot(A.x - B.x, A.z - B.z, 0), t = tt != 0 ? tt : 1, r = Swift.max(0, Swift.min(100, jsRound((1 - d / t) * 100)))
        h += #"<div class="pg"><i style="width:"# + jsNumberString(r) + #"%"></i></div>"#
    }
    return h
}
var gopsHtml: (() -> String)? = nil
var mapHtml: (() -> String)? = nil
var tabRender: () -> Void = { tabRenderBase() }   // ext 가 감싼다
func tabRenderBase() {
    func f(_ n: Double) -> String { return toLocale(jsRound(n)) }
    let pg = TAB.pg, now = Date(); let cal = Calendar.current
    func gn(_ i: Int, _ k: Int) -> String { let L = bkGates(i); return !L.isEmpty ? L[k % L.count].n : "-" }
    if TAB.sel == nil { tabSelInit() }
    DOM("tabT").textContent = padStart(String(cal.component(.hour, from: now)), 2, "0") + ":" + padStart(String(cal.component(.minute, from: now)), 2, "0"); DOM("tabBk").style["visibility"] = pg == "home" ? "hidden" : "visible"
    DOM("tabH").textContent = ["home": "홈", "book": "비행 예약", "pass": "탑승권", "gops": "지상조업", "map": "공항 지도"][pg] ?? ""; var h = ""
    func est(_ a: Int, _ b: Int) -> (km: Double, px: Double, fare: Double, fee: Double) {
        let R = RW[a], T = RW[b], km = hypot(R.x - T.x, R.z - T.z, 0) / 1000, px = jsRound((PXL + PXH) / 2)
        return (km, px, jsRound(px * (40 + km * 6) * (apD(a).fm + apD(b).fm) / 2), apD(b).fee)
    }
    func stat() -> String { return BK!.on != 0 ? "비행 중 — 도착 게이트에 접현하면 하차" : "탑승 대기 — " + RW[BK!.dep].sn + (BK!.gt != nil ? " 게이트 " + BK!.gt!.n : " 게이트") + "까지 직접 이동하세요" }
    let cancelBtn = #"<button class="go cx" data-b="cancel">예약 취소</button>"#
    if pg == "home" {
        h = #"<div class="ap"><button data-t="book"><i>✈</i>비행 예약</button><button data-t="pass"><i>▤</i>탑승권</button><button data-t="gops"><i>🛠</i>지상조업</button><button data-t="map"><i>🗺</i>공항 지도</button></div>"#
        if let BK = BK { h += #"<div class="cd" style="margin-top:12px"><small>내 예약 "# + BK.no + #"</small><div class="rt"><div>"# + RW[BK.dep].sn + #"</div><span>✈</span><div style="text-align:right">"# + RW[BK.tg].sn + #"</div></div><div class="stt">"# + stat() + "</div>" + tabNav() + (BK.on != 0 ? "" : cancelBtn) + "</div>" }
    } else if pg == "book" {
        if let BK = BK {
            let e = est(BK.dep, BK.tg)
            h = #"<div class="cd"><small>항공편 "# + BK.no + #" · 예약됨</small><div class="rt"><div>"# + RW[BK.dep].sn + "<small>" + RW[BK.dep].name + #"</small></div><span>✈</span><div style="text-align:right">"# + RW[BK.tg].sn + "<small>" + RW[BK.tg].name + "</small></div></div>"
            h += #"<div class="kv"><div>출발 게이트<b>"# + (BK.gt != nil ? BK.gt!.n : "아무 게이트") + "</b></div><div>도착 게이트<b>" + (BK.tgg != nil ? BK.tgg!.n : "-") + "</b></div><div>거리<b>" + toFixed(e.km, 1) + " km</b></div><div>탑승 승객<b>" + (st.pax != 0 ? jsNumberString(st.pax) + "명" : "탑승 전") + "</b></div>"
            h += "<div>예상 운임<b>$" + f(st.pax != 0 ? jsRound(st.pax * (40 + e.km * 6) * (apD(BK.dep).fm + apD(BK.tg).fm) / 2) : e.fare) + "</b></div><div>도착 착륙료<b>$" + f(e.fee) + #"</b></div></div><div class="stt">"# + stat() + "</div>" + tabNav() + (BK.on != 0 ? "" : cancelBtn) + "</div>"
        } else {
            let S = TAB.sel!, e = est(S.dep, S.tg)
            h = #"<div class="cd"><div class="sr"><span>출발 공항</span><button data-b="dep-">‹</button><b>"# + RW[S.dep].sn + " · " + RW[S.dep].name + #"</b><button data-b="dep+">›</button></div><div class="sr"><span>출발 게이트</span><button data-b="dg-">‹</button><b>"# + gn(S.dep, S.dg) + #"</b><button data-b="dg+">›</button></div>"#
            h += #"<button class="sw" data-b="swap">⇅ 출발·도착 바꾸기</button><div class="sr"><span>도착 공항</span><button data-b="tg-">‹</button><b>"# + RW[S.tg].sn + " · " + RW[S.tg].name + #"</b><button data-b="tg+">›</button></div><div class="sr"><span>도착 게이트</span><button data-b="tgg-">‹</button><b>"# + gn(S.tg, S.tgg) + #"</b><button data-b="tgg+">›</button></div>"#
            h += #"<div class="kv"><div>거리<b>"# + toFixed(e.km, 1) + " km</b></div><div>예상 운임 (평균 " + jsNumberString(e.px) + "명)<b>$" + f(e.fare) + "</b></div><div>도착 착륙료<b>$" + f(e.fee) + "</b></div><div>도착 연료 시세<b>$" + toFixed(fuelP(S.tg), 2) + #"/kg</b></div></div><button class="go" data-b="book">예약하기</button>"#
            h += #"<div class="nt">예약해도 순간이동하지 않아요"# + (CFG.free ? " (자유 비행 중 예약하면 승객 임무로 바뀌고, 하차하면 자유 비행으로 돌아와요)" : "") + ". 출발 공항까지 이동해 예약한 게이트에 접현해야 탑승하고, 도착 게이트에 접현해야 하차해요.</div></div>"
        }
    } else {
        if let BK = BK {
            h = #"<div class="cd"><div class="rt"><div>"# + RW[BK.dep].sn + "<small>출발</small></div><span>✈</span><div style=\"text-align:right\">" + RW[BK.tg].sn + #"<small>도착</small></div></div><div class="kv"><div>항공편<b>"# + BK.no + "</b></div><div>좌석<b>1A</b></div><div>탑승자<b>CAPTAIN</b></div><div>출발 게이트<b>" + (BK.gt != nil ? BK.gt!.n : "아무 게이트") + "</b></div><div>도착 게이트<b>" + (BK.tgg != nil ? BK.tgg!.n : "-") + "</b></div><div>상태<b>" + (BK.on != 0 ? "탑승 완료" : "탑승 전") + #"</b></div></div>"# + tabNav() + #"<div class="bc"></div></div>"#
        } else { h = #"<div class="cd">탑승권이 없어요.<br><small>「비행 예약」에서 항공편을 예약하세요.</small></div>"# }
    }
    if pg == "gops", let gh = gopsHtml { h = gh() } else if pg == "map", let mh = mapHtml { h = mh() }
    let B = DOM("tabB")
    if (B.userData["h"] as? String) != h {
        let y = B.scrollTop, same = (B.userData["p"] as? String) == pg; B.userData["h"] = h; B.userData["p"] = pg; B.innerHTML = h
        if same { B.scrollTop = y; B.style["animation"] = "none" } else { B.style["animation"] = ""; B.scrollTop = 0 }
    }
}
var tabToggle: (Bool) -> Void = { on in tabToggleBase(on) }   // ext 가 감싼다
func tabToggleBase(_ on: Bool) {
    TAB.open = on ? 1 : 0; DOM("tab").hidden = !on; _ = DOM("tbt").classList.toggle("on", on); if on { TAB.pg = "home"; tabRender() }; padSync(on)
}
func core09_initTablet() {
    DOM("tbt").onclick = { _ in tabToggle(TAB.open == 0) }
    DOM("tab").addEventListener("click") { e in
        let b = e.target?.closest("[data-t]"); if e.target?.closest("[data-x]") != nil || e.target?.id == "tab" { tabToggle(false); return }; if let b = b { TAB.pg = b.dataset["t"] ?? ""; tabRender() }
    }
    document.querySelector("#tabS .hm")!.onclick = { _ in if TAB.pg == "home" { tabToggle(false) } else { TAB.pg = "home"; tabRender() } }
    for ev in ["pointerdown", "touchstart", "mousedown", "wheel"] { DOM("tab").addEventListener(ev) { e in e.stopPropagation() } }
    DOM("tab").addEventListener("click") { e in if let b = e.target?.closest("[data-b]") { tabAct(b.dataset["b"] ?? "") } }
    addEventListener("keydown") { e in if TAB.open != 0 && e.key == "Escape" { tabToggle(false) } }
    setInterval({ if TAB.open != 0 { tabRender() } }, 2000)
}
