import Foundation

/* ===== MCDU (실제 MCDU 방식) — 페이지 확장 · 스크래치패드 입력 · 전체 화면(태블릿형) =====
 - 기존 mcRows/drawMCDU/mcduHot/mcKey/mcLsk 를 감싸서 확장(원래 페이지·함수는 그대로 사용).
 - 스크래치패드에 값 입력 → LSK 눌러 필드 입력 (실제 MCDU 와 같은 방식). 잘못된 값은 FORMAT ERROR 등 메시지.
 - 상단 메뉴 "MCDU" 버튼 / 콕핏 MCDU 화면 더블클릭(더블탭) → 전체 화면.
 - 성능 값(V1/VR/V2, VAPP, 연료 예측)은 시뮬레이터 값으로 계산한 추정치. */

final class FMST {
    var flt = "SKY611", ci = 30.0, crz: Double? = nil, flex: Double? = nil, ph: String? = nil, fo = 0, mda: Double? = nil, dh: Double? = nil
    var vor = "", vorF: String? = nil, irs = 0.0, ffr = 6.0, lastF: Double? = nil, lastT = 0.0, appConf = "FULL", transAlt = 5000.0, thrRed = 1500.0, acc = 1500.0
}
let FMS = FMST()

private let mG = "#2cff7a", mW = "#ffffff", mM = "#ff6bd6", mCy = "#3dc0ff", mA = "#ffb020"
/// JS 단항 + (문자열 -> 숫자)
func mcNum(_ s: String) -> Double {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.isEmpty { return 0 }
    return Double(t) ?? Double.nan
}
private func mf(_ n: Double) -> Double { return jsRound(n) }
private func mfs(_ n: Double) -> String { return jsNumberString(jsRound(n)) }
private func mpd(_ v: Double, _ n: Int = 2) -> String { return padStart(jsNumberString(v), n, "0") }
private func mpdi(_ v: Int, _ n: Int = 2) -> String { return padStart(String(v), n, "0") }
private func mkt() -> Double { return st.ias * 1.944 }
private func mrow(_ ls: String, _ l: String, _ lc: String, _ lf: (() -> Void)? = nil, _ rs: String = "", _ r: String = "", _ rc: String? = nil, _ rf: (() -> Void)? = nil) -> MCRow {
    let o = MCRow(l, lc, lf, r, rc, rf); o.ls = ls; o.rs = rs; return o
}
private func msg(_ m: String) { mcMsg(m) }
private func mspad() -> String { return MC.sp.trimmingCharacters(in: .whitespaces).uppercased() }
private func take() -> String { let v = mspad(); MC.sp = ""; return v }
private func acT() -> ACTItem { let i = ACI >> 1; return i < ACT.count ? ACT[i] : ACT[0] }
private func depI() -> Int { return st.dep ?? CFG.dep }
private func destRw() -> Rwy? { return st.tgt >= 0 && st.tgt < RW.count ? RW[st.tgt] : nil }
private func gw() -> Double { return EM + Double(Int(st.pax)) * 95 + st.fuel }
private struct VSp { var v1: Double, vr: Double, v2: Double, vls: Double }
private func vspeeds() -> VSp {
    let vr0 = VR * 1.944, k = (gw() / (EM + PXH * 95 + FMAX * 0.6)).squareRoot()
    let vr = mf(vr0 * Swift.max(0.85, Swift.min(1.12, k)))
    return VSp(v1: vr - 4, vr: vr, v2: vr + 8, vls: mf(vr * 1.02))
}
private struct DW { var dir: Double, kt: Double, qnh: Int, tC: Int, hw: Double }
private func destWind() -> DW? {
    guard let wx = WX else { return nil }
    let t = st.tgt
    let s = wx.surface(t), o = wx.obs(t)
    return DW(dir: mf(s.dir), kt: mf(s.kt), qnh: o.qnh, tC: o.tC, hw: wx.comp(s, 360).hw)
}
private func phase() -> String {
    if let p = FMS.ph { return p }
    if !st.air { return "TO" }
    let crzM = (FMS.crz != nil ? FMS.crz! * 100 : ap.altT * 3.281) / 3.281
    if destD() < 16000 { return "APPR" }
    if st.v.y < -2.5 { return "DES" }
    if P.position.y < crzM - 60 && st.v.y > 0.8 { return "CLB" }
    return "CRZ"
}
private let PHS = ["TO", "CLB", "CRZ", "DES", "APPR", "GA"]
private func flTxt(_ ft: Double?) -> String {
    guard let ft = ft else { return "-----" }
    return ft >= FMS.transAlt ? "FL" + mpd(mf(ft / 100), 3) : jsNumberString(mf(ft / 10) * 10)
}
private struct WPt { var n: String, x: Double, z: Double, a: Double, k: String? = nil, i: Int? = nil }
// F-PLN 웨이포인트: NPL(링 경로)에서 방향 변화/거리 기준으로 추림
private func wpts() -> [WPt] {
    var L: [WPt] = []
    guard depI() >= 0 && depI() < RW.count, let tg = destRw() else { return L }
    let dp = RW[depI()]
    L.append(WPt(n: dp.sn + ("·" + RWY.departure(depI(), st.tgt).name), x: dp.x, z: dp.z, a: dp.el * 3.281, k: "dep"))
    if NPL.count > 0 {
        var last = NPL[0]; var lh: Double? = nil; var n = 1
        var i = 1
        while i < NPL.count - 1 {
            let p = NPL[i], h = atan2(NPL[i + 1].x - p.x, -(NPL[i + 1].z - p.z)), d = hypot(p.x - last.x, p.z - last.z, 0)
            if d > 3500 || (lh != nil && abs(jsMod((h - lh!) * 57.3 + 540, 360) - 180) > 14 && d > 900) {
                L.append(WPt(n: "WP" + mpdi(n), x: p.x, z: p.z, a: p.y * 3.281, k: nil, i: i)); n += 1; last = p
            }
            lh = h; i += 1
        }
    }
    if let npf = NPF { L.append(WPt(n: "FAF", x: npf.x, z: npf.z, a: npf.y * 3.281, k: "faf")) }
    L.append(WPt(n: tg.sn + "·" + "" + "RWY", x: tg.x, z: tg.z, a: tg.el * 3.281, k: "dst"))
    return L
}
private func brgDist(_ x: Double, _ z: Double) -> (b: Double, d: Double) {
    let p = P.position
    return (b: jsMod((atan2(x - p.x, -(z - p.z)) * 57.2958) + 360, 360), d: hypot(x - p.x, z - p.z, 0))
}
private func destD() -> Double { guard let t = destRw() else { return 0 }; return hypot(t.x - P.position.x, t.z - P.position.z, 0) }
private func efob() -> (t: Double, f: Double) {
    let d = destD(), gs = st.air ? Swift.max(60, st.v.length()) : (acT().crz ?? Double.nan), t = d / gs + (st.air ? 0 : 240)
    return (t: t, f: Swift.max(0, st.fuel - FMS.ffr * t))
}
private func clock(_ s: Double) -> String {
    let ms = dateNow() + s * 1000, sec = (ms / 1000).rounded(.down)
    let h = jsMod((sec / 3600).rounded(.down), 24), m = jsMod((sec / 60).rounded(.down), 60)
    return mpd(h) + mpd(m)
}
private func go(_ p: String) { MC.pg = p; FMS.fo = 0 }
private func tf1(_ x: Double) -> String { return toFixed(x, 1) }

var MC_PAGES: [String: () -> MCPage] = [:]
private var mcP0: () -> MCPage = { mcRowsBase() }
private var mcLsk0: (Int, Int) -> Void = { _, _ in }
private var mcKey0: (String, Bool) -> Void = { _, _ in }
private var mcOv: El! = nil
private var mcBTN: El! = nil
private var mcIv: TimerID? = nil
private var mcLastTap = 0.0

private func mcPages() {
    var P_ = MC_PAGES
    P_["MENU"] = {
        return MCPage(t: "MCDU MENU", r: [mrow("", " <FMGC", mG, { go("INIT") }, "", "AIRPORTS>", mW, { go("AIRPT") }), mrow("", " <F-PLN", mW, { go("F-PLN") }, "", "DIR TO>", mW, { go("DIR") }),
            mrow("", " <PERF", mW, { go("PERF") }, "", "ATC COMM>", mW, { go("ATCC") }), mrow("", " <FUEL PRED", mW, { go("FUEL") }, "", "DATA>", mW, { go("DATA") }),
            mrow("", " <PROG", mW, { go("PROG") }, "", "ENG/A-ICE>", mW, { go("SEC") }), mrow("", " <RAD NAV", mW, { go("RAD") }, "", "AP/FCU>", mW, { go("AP") })])
    }
    P_["INIT"] = {
        let dp: Rwy? = depI() >= 0 && depI() < RW.count ? RW[depI()] : nil, tg = destRw()
        let irs = FMS.irs != 0 ? Swift.min(1, (performanceNow() - FMS.irs) / 8000) : (st.air ? 1.0 : 0.0)
        let dw = destWind()
        let r0 = mrow("CO RTE", "NONE", mCy, nil, "FROM/TO", (dp != nil ? dp!.sn : "----") + "/" + (tg != nil ? tg!.sn : "----"), mCy, {
            let v = take()
            guard let m = rxExec("^([A-Z]+)?/?([A-Z]+)$", v) else { msg("FORMAT ERROR"); return }
            guard let i = RW.firstIndex(where: { $0.sn == (m[2] ?? "") }) else { msg("NOT IN DATABASE"); return }
            if let a = m[1], !a.isEmpty, RW.firstIndex(where: { $0.sn == a }) != depI() { msg("NOT ALLOWED"); return }
            mcDest(i)
        })
        let r1 = mrow("ALTN/CO RTE", "----/NONE", mCy, nil, "", irs >= 1 ? "IRS ALIGNED" : irs > 0 ? "ALIGN " + mfs(irs * 100) + "%" : "ALIGN IRS>", irs >= 1 ? mG : mA, { if FMS.irs == 0 { FMS.irs = performanceNow() } })
        let r2 = mrow("FLT NBR", FMS.flt, mCy, {
            let v = take()
            if !rxT("^[A-Z0-9]{2,8}$", v) { msg("FORMAT ERROR"); return }
            FMS.flt = v
        })
        let r3 = mrow("COST INDEX", jsNumberString(FMS.ci), mCy, {
            let v = mcNum(take())
            if !(v >= 0 && v <= 999) { msg("ENTRY OUT OF RANGE"); return }
            FMS.ci = mf(v)
        }, "TROPO", "36090", mCy)
        let crzL = (FMS.crz != nil ? "FL" + mpd(FMS.crz!, 3) : "-----") + "/" + (FMS.crz != nil ? mfs(15 - FMS.crz! * 100 * 0.00198) + "°" : "---°")
        let r4 = mrow("CRZ FL/TEMP", crzL, FMS.crz != nil ? mCy : mA, {
            let v = rxReplace(take(), "^FL", all: false) { _ in "" }, n = mcNum(v)
            if !(n >= 10 && n <= 410) { msg("ENTRY OUT OF RANGE"); return }
            FMS.crz = mf(n); mcMsg("CRZ FL" + mpd(FMS.crz!, 3) + " SET")
        }, "GND TEMP", (dw != nil ? String(dw!.tC) : "--") + "°", mCy)
        let r5 = mrow("", FMS.crz != nil ? "<CRZ ALT → FCU" : "", mW, FMS.crz != nil ? { ap.altT = FMS.crz! * 100 / 3.281; mcMsg("FCU ALT " + jsNumberString(FMS.crz! * 100)) } : nil, "", "INIT B>", mW, { go("INITB") })
        return MCPage(t: "INIT", r: [r0, r1, r2, r3, r4, r5])
    }
    P_["INITB"] = {
        let e = PAD_ETA(depI(), st.tgt), trip: Double? = e != nil ? mf(FMS.ffr * e!.air) : nil, zfw = gw() - st.fuel
        let tripT: String = trip != nil ? tf1(trip! / 1000) + "/" + mpd((e!.air / 3600).rounded(.down)) + mpd(jsMod(mf(e!.air / 60), 60)) : "---.-/----"
        let lw: String = trip != nil ? tf1((zfw + st.fuel - 200 - trip!) / 1000) : "---.-"
        let ex: String = trip != nil ? tf1((st.fuel - trip! - 1700) / 1000) : "--.-"
        return MCPage(t: "INIT B", r: [mrow("ZFW/ZFWCG", tf1(zfw / 1000) + "/28.0", mCy, nil, "BLOCK", tf1(st.fuel / 1000), mCy), mrow("TAXI", "0.2", mCy, nil, "TRIP/TIME", tripT, mG),
            mrow("RTE RSV/%", "0.5/5.0", mCy, nil, "FINAL/TIME", "1.0/0030", mCy), mrow("TOW", tf1((zfw + st.fuel - 200) / 1000), mG, nil, "LW", lw, mG),
            mrow("PAX", String(Int(st.pax)), mG, nil, "EXTRA/TIME", ex, mG), mrow("", "<INIT A", mW, { go("INIT") }, "", "", mW)])
    }
    P_["F-PLN"] = {
        let L = wpts()
        if L.count < 2 { return MCPage(t: "F-PLN", r: [mrow("", "NO F-PLN", mA), mrow("", "(자유 비행/목적지 없음)", mW), mrow("", "", mW), mrow("", "", mW), mrow("", "", mW), mrow("", " <INIT", mW, { go("INIT") })]) }
        let p = P.position
        var ti = L.count - 1
        for i in 1..<L.count {
            let a = L[i]; let b = brgDist(a.x, a.z)
            if b.d > 400 {
                let prev = L[i - 1], seg = hypot(a.x - prev.x, a.z - prev.z, 0), rem = hypot(a.x - p.x, a.z - p.z, 0)
                if rem < seg + 300 { ti = i; break }
            }
        }
        FMS.fo = Swift.max(0, Swift.min(FMS.fo, L.count - 5))
        var R_: [MCRow] = []
        for k in 0..<5 {
            let i = FMS.fo + k
            if i >= L.count { R_.append(mrow("", "", mW)); continue }
            let w = L[i], bd = brgDist(w.x, w.z)
            let sp2 = w.k == "dep" ? "---" : (w.k == "dst" || w.k == "faf") ? mfs(vspeeds().vls + 5) : mfs(ap.spdT * 1.944)
            let ls: String = i == 0 ? "FROM" : i == ti ? "TO  BRG" + mpd(mf(bd.b), 3) + "° " + toFixed(bd.d / 1852, 0) + "NM" : (i < ti ? "" : toFixed(bd.d / 1852, 0) + "NM")
            let altS = w.a >= FMS.transAlt ? " FL" + mpd(mf(w.a / 100), 3) : padStart(jsNumberString(mf(w.a / 10) * 10), 5, " ")
            R_.append(mrow(ls, w.n, i == ti ? mM : i < ti ? mW : mG, nil, i == 0 ? "SPD/ALT" : "", sp2 + "/" + altS, i == ti ? mM : mG))
        }
        let e = efob()
        R_.append(mrow("DEST   TIME", destRw()!.sn + "   " + clock(e.t), mW, nil, "DIST  EFOB", mfs(destD() / 1852) + "  " + tf1(e.f / 1000), mW, { FMS.fo += 4; if FMS.fo > L.count - 5 { FMS.fo = 0 } }))
        var pg = MCPage(t: (st.air ? "FROM " : "") + (depI() >= 0 && depI() < RW.count ? RW[depI()].sn : "") + "     " + FMS.flt, r: R_)
        pg.scroll = L.count > 5
        return pg
    }
    P_["PERF"] = {
        let ph = phase(), v = vspeeds(), dw = destWind()
        let ix = PHS.firstIndex(of: ph) ?? -1
        let nx = { FMS.ph = PHS[(ix + 1) % PHS.count] }, pv = { FMS.ph = PHS[(ix + PHS.count - 1) % PHS.count] }
        let tail = mrow("", " <PHASE PREV", mW, pv, "", FMS.ph != nil ? "AUTO PHASE>" : "NEXT PHASE>", mW, FMS.ph != nil ? { FMS.ph = nil } : nx)
        if ph == "TO" {
            return MCPage(t: "TAKE OFF RWY " + RWY.departure(depI(), st.tgt).name, r: [mrow("V1", jsNumberString(v.v1), mCy, nil, "FLP RETR", "F=" + mfs(v.vr + 20), mG), mrow("VR", jsNumberString(v.vr), mCy, nil, "SLT RETR", "S=" + mfs(v.vr + 40), mG),
                mrow("V2", jsNumberString(v.v2), mCy, nil, "CLEAN", "O=" + mfs(v.vr + 60), mG), mrow("TRANS ALT", jsNumberString(FMS.transAlt), mCy, {
                    let n = mcNum(take())
                    if !(n >= 1000 && n <= 18000) { msg("ENTRY OUT OF RANGE"); return }
                    FMS.transAlt = mf(n / 10) * 10
                }, "FLAPS/THS", jsNumberString(st.flap) + "/UP0.0", mCy, {
                    let n = mcNum(take())
                    if !(n >= 0 && n <= 3) { msg("FORMAT ERROR"); return }
                    var k = 0
                    while st.flap != n { let kk = k; k += 1; if !(kk < 4) { break }; flap() }
                }),
                mrow("THR RED/ACC", jsNumberString(FMS.thrRed) + "/" + jsNumberString(FMS.acc), mCy, {
                    guard let m = rxExec("^(\\d{3,5})?/?(\\d{3,5})?$", take()) else { msg("FORMAT ERROR"); return }
                    if let a = m[1], !a.isEmpty { FMS.thrRed = mcNum(a) }
                    if let b = m[2], !b.isEmpty { FMS.acc = mcNum(b) }
                }, "FLEX TO TEMP", FMS.flex != nil ? jsNumberString(FMS.flex!) + "°" : "[ ]°", FMS.flex != nil ? mCy : mA, {
                    let n = mcNum(take())
                    if !(n >= -20 && n <= 70) { msg("ENTRY OUT OF RANGE"); return }
                    FMS.flex = mf(n)
                }), tail])
        }
        if ph == "CLB" || ph == "DES" || ph == "GA" {
            return MCPage(t: ph == "CLB" ? "CLB" : ph == "DES" ? "DES" : "GO AROUND", r: [mrow("ACT MODE", ap.exp != 0 ? "EXPEDITE" : "MANAGED", mG, nil, "", ap.exp != 0 ? "" : "EXPEDITE>", mW, { fcuExp() }), mrow("CI", jsNumberString(FMS.ci), mCy),
                mrow("MANAGED", "*" + mfs(ap.spdT * 1.944) + "/." + mfs(60 + FMS.ci / 10), mG), mrow("PRESEL", "[  ]", mCy, {
                    let n = mcNum(take())
                    if !(n >= 100 && n <= 350) { msg("ENTRY OUT OF RANGE"); return }
                    ap.spdT = n / 1.944; mcMsg("SPD " + jsNumberString(n) + " KT SELECTED")
                }, "", ""),
                mrow("", "", mW, nil, "V/S", mfs(st.v.y * 196.85) + " FPM", mG), tail])
        }
        if ph == "CRZ" {
            let tdD: Double? = FMS.crz != nil ? (FMS.crz! * 100 / 3.281 - (destRw() != nil ? destRw()!.el : 0)) / tan(3 / 57.3) : nil
            let tdT: String = tdD != nil ? "T/D " + toFixed(Swift.max(0, destD() - tdD!) / 1852, 0) + "NM" : ""
            return MCPage(t: "CRZ", r: [mrow("ACT MODE", "MANAGED", mG, nil, "CRZ", FMS.crz != nil ? "FL" + mpd(FMS.crz!, 3) : flTxt(ap.altT * 3.281), mCy), mrow("CI", jsNumberString(FMS.ci), mCy),
                mrow("MANAGED", "*" + mfs((acT().crz ?? Double.nan) * 1.944) + "/." + mfs(60 + FMS.ci / 10), mG, { ap.spdT = acT().crz ?? Double.nan; mcMsg("ECON SPD " + mfs((acT().crz ?? Double.nan) * 1.944)) }), mrow("PRESEL", "[  ]", mCy, {
                    let n = mcNum(take())
                    if !(n >= 100 && n <= 350) { msg("ENTRY OUT OF RANGE"); return }
                    ap.spdT = n / 1.944
                }, "DES CABIN RATE", "-350FT/MN", mCy),
                mrow("", tdT, mG, nil, "", ""), tail])
        }
        // APPR
        let vapp = mf(v.vls + Swift.max(5, Swift.min(15, (dw != nil ? Swift.max(0, dw!.hw) : 0) / 3)))
        return MCPage(t: "APPR", r: [mrow("QNH", dw != nil ? String(dw!.qnh) : "----", mCy, nil, "FLP RETR", "F=" + mfs(v.vr + 20), mG), mrow("TEMP", dw != nil ? String(dw!.tC) + "°" : "---", mCy, nil, "SLT RETR", "S=" + mfs(v.vr + 40), mG),
            mrow("MAG WIND", dw != nil ? mpd(dw!.dir, 3) + "°/" + mpd(dw!.kt, 3) : "---°/---", mCy, nil, "CLEAN", "O=" + mfs(v.vr + 60), mG), mrow("TRANS ALT", jsNumberString(FMS.transAlt), mCy, nil, "VAPP", jsNumberString(vapp), mCy),
            mrow("BARO", "MDA " + (FMS.mda != nil ? jsNumberString(FMS.mda!) : "[  ]"), FMS.mda != nil ? mCy : mA, {
                let n = mcNum(take())
                if !(n >= 0 && n <= 5000) { msg("ENTRY OUT OF RANGE"); return }
                FMS.mda = mf(n)
            }, "LDG CONF", FMS.appConf == "FULL" ? "CONF3 / *FULL" : "*CONF3 / FULL", mCy, { FMS.appConf = FMS.appConf == "FULL" ? "3" : "FULL" }), tail])
    }
    P_["PROG"] = {
        let ph = phase(), e = efob(), tg = destRw()
        let bd = tg != nil ? brgDist(tg!.x, tg!.z) : (b: 0.0, d: 0.0)
        let crz = FMS.crz != nil ? "FL" + mpd(FMS.crz!, 3) : flTxt(ap.altT * 3.281)
        let rec = mf(Swift.min(390, 100 + (1 - gw() / (EM * 1.9)) * 400))
        return MCPage(t: ph + "  " + FMS.flt, r: [mrow("CRZ", crz, mM, nil, "REC MAX", "FL" + mpd(Swift.max(100, rec), 3), mM), mrow("", "<REPORT", mW, { let r = ATCManager.request("FREQ_CHANGE", nil); _ = r }, "", ""),
            mrow("BRG / DIST TO", tg != nil ? mpd(mf(bd.b), 3) + "° / " + tf1(bd.d / 1852) + "NM" : "---° /----", mG, nil, "TO", tg != nil ? tg!.sn : "----", mG), mrow("PREDICTIVE", "GPS PRIMARY", mG, nil, "", ""),
            mrow("REQUIRED  ESTIMATED", "0.5NM    0.05NM", mG, nil, "ACCUR", "HIGH", mG), mrow("UTC  ETA", clock(e.t), mG, nil, "EFOB", tf1(e.f / 1000), mG)])
    }
    P_["FUEL"] = {
        let e = efob(), tg = destRw(), eta = PAD_ETA(depI(), st.tgt)
        let ex = Swift.max(0, e.f - 1500)
        let blk: String = eta != nil ? mpd((eta!.block / 3600).rounded(.down)) + mpd(jsMod(mf(eta!.block / 60), 60)) : "----"
        return MCPage(t: "FUEL PRED", r: [mrow("AT", tg != nil ? tg!.sn : "----", mG, nil, "UTC  EFOB", clock(e.t) + "  " + tf1(e.f / 1000), mG), mrow("", "", mW, nil, "", ""),
            mrow("GW/CG", tf1(gw() / 1000) + "/28.0", mG, nil, "FOB", tf1(st.fuel / 1000) + " (" + mfs(st.fuel / FMAX * 100) + "%)", mG), mrow("FUEL FLOW", tf1(FMS.ffr * 3.6) + " T/H", mG, nil, "RSV/%", "0.5/5.0", mCy),
            mrow("FINAL/TIME", "1.0/0030", mCy, nil, "EXTRA/TIME", tf1((e.f - 1500) / 1000) + "/" + mpd(mf(ex / FMS.ffr / 60 / 60)) + mpd(jsMod(mf(ex / FMS.ffr / 60), 60)), e.f < 1500 ? mA : mG),
            mrow("", " <FUEL SYS " + (st.fsys ? "ON" : "OFF"), mA, { fuelT() }, "", "BLOCK TIME " + blk, mW)])
    }
    P_["RAD"] = {
        let t = st.tgt, tg = destRw(), ils = t >= 0 ? toFixed(108.1 + Double((t * 7) % 20) * 0.2, 2) : "---.--", crs = 360.0
        return MCPage(t: "RADIO NAV", r: [mrow("VOR1/FREQ", !FMS.vor.isEmpty ? FMS.vor + "/" + (FMS.vorF ?? "---.--") : "[  ]/[  .  ]", mCy, {
                guard let m = rxExec("^([A-Z]{2,4})?/?(1[01]\\d\\.\\d{1,2})?$", take()) else { msg("FORMAT ERROR"); return }
                if let a = m[1], !a.isEmpty { FMS.vor = a }
                if let b = m[2], !b.isEmpty { FMS.vorF = b }
            }, "FREQ/VOR2", "[  .  ]/[  ]", mCy),
            mrow("CRS", "[ ]", mCy, nil, "CRS", "[ ]", mCy), mrow("ILS /FREQ", (tg != nil ? String(tg!.sn.prefix(3)) + "I" : "---") + "/" + ils, mM, nil, "", "", mW), mrow("CRS", mpd(crs, 3) + "°", mM, nil, "", ""),
            mrow("ADF1/FREQ", "[  ]/[    ]", mCy, nil, "", ap.appr != 0 ? "APPR ARMED" : "APPR ARM>", ap.appr != 0 ? mG : mW, { appr() }), mrow("", " <MENU", mW, { go("MENU") })])
    }
    P_["ATCC"] = {
        let T = ATCData, on = T.on
        func fqs() -> String { let q = T.freqOf(T.station, T.airport); return q != 0 ? toFixed(q, 3) : "" }
        func rq(_ k: String) -> () -> Void {
            return {
                if !on { mcMsg("ATC OFF"); return }
                let r = ATCManager.request(k, nil); mcMsg(r.ok ? "REQUEST SENT" : "REQUEST REJECTED")
            }
        }
        return MCPage(t: "ATC COMM", r: [mrow(on ? T.station + " " + fqs() : "ATC OFF", " <PUSHBACK", mW, rq("PUSHBACK"), "", "WX BRIEF>", mW, rq("WX_BRIEF")),
            mrow("", " <TAXI", mW, rq("TAXI"), "", "TAXI TO GATE>", mW, rq("TAXI_IN")), mrow("", " <READY DEP", mW, rq("TAKEOFF"), "", "CLIMB>", mW, rq("CLIMB")),
            mrow("", " <LANDING", mW, rq("LANDING"), "", "FREQ CHG>", mW, rq("FREQ_CHANGE")), mrow("STATE", !T.state.isEmpty ? T.state : "----", mG, nil, "", ""), mrow("", " <MENU", mW, { go("MENU") }, "", "SYS>", mW, { go("SYS") })])
    }
    P_["SEC"] = {
        let AI = AICE
        let eng = AI?.eng ?? false, wing = AI?.wing ?? false
        let iceS: String = AI?.ice != nil ? mfs(AI!.ice! * 100) + "%" : "--"
        let wxs: String = WXP != nil ? (WXP!.typeEn(WXP!.hereKind()).uppercased().isEmpty ? "CLEAR" : WXP!.typeEn(WXP!.hereKind()).uppercased()) : ""
        return MCPage(t: "ENG / ANTI ICE", r: [mrow("ENG 1", st.cut[0] != 0 ? " <START" : " <SHUT DOWN", st.cut[0] != 0 ? mA : mG, { engT(0) }, "ENG ANTI ICE", (eng ? "ON" : "OFF") + ">", eng ? mG : mW, { AICE?.tog("eng") }),
            mrow("ENG 2", st.cut[1] != 0 ? " <START" : " <SHUT DOWN", st.cut[1] != 0 ? mA : mG, { engT(1) }, "WING ANTI ICE", (wing ? "ON" : "OFF") + ">", wing ? mG : mW, { AICE?.tog("wing") }),
            mrow("N1", mfs(st.n1[0] * 100) + "% / " + mfs(st.n1[1] * 100) + "%", mG, nil, "WIPER", WPN[WPM] + ">", mW, { wpCycle() }),
            mrow("ICE", iceS, (AI?.ice ?? 0) > 0.35 ? mA : mG, nil, "WX", wxs, mG), mrow("", "", mW), mrow("", " <MENU", mW, { go("MENU") })])
    }
    MC_PAGES = P_
}

private func mcOvRender() {
    guard let ov = mcOv, !ov.hidden else { return }
    guard let sc = gid("mcScr") else { return }
    if PWR.ok == 0 { sc.innerHTML = "<div class=\"off\">" + (PWR.on != 0 ? "SELF TEST…" : "NO POWER<br><small>BAT 1·2 또는 GPU/엔진 전원을 켜세요</small>") + "</div>"; return }
    let pg = mcRows(), now = performanceNow(); if !MC.msg.isEmpty && now > MC.mt { MC.msg = "" }
    func esc(_ s: String) -> String { return s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;") }
    var h = "<div class=\"t\">" + esc(pg.t) + (pg.scroll ? "<span>↓↑</span>" : "") + "</div>"
    for k in 0..<6 {
        let r: MCRow? = k < pg.r.count ? pg.r[k] : nil
        h += "<div class=\"ln s\"><span>" + esc(r?.ls ?? "") + "</span><span>" + esc(r?.rs ?? "") + "</span></div><div class=\"ln\"><span style=\"color:" + (r?.lc ?? mW) + "\">" + esc(r?.l ?? "") + "</span><span style=\"color:" + (r?.rc ?? mW) + "\">" + esc(r?.r ?? "") + "</span></div>"
    }
    h += "<div class=\"sp" + (!MC.msg.isEmpty ? " m" : "") + "\">" + esc(!MC.msg.isEmpty ? MC.msg : MC.sp) + (!MC.msg.isEmpty ? "" : "<i></i>") + "</div>"
    if (sc.userData["_h"] as? String) != h { sc.userData["_h"] = h; sc.innerHTML = h }
}
private func mcPress(_ k: String) {
    if k == "x" { mcClose(); return }
    if k == "UP" { FMS.fo = Swift.max(0, FMS.fo - 1); mcOvRender(); return }
    if k == "DN" { FMS.fo += 1; mcOvRender(); return }
    if k == "OVFY" { return }
    if k == "CLR" && MC.sp.isEmpty && !MC.msg.isEmpty { MC.msg = ""; mcOvRender(); return }
    mcKey(k, false); snd.click()
}
private func mcOpen() { mcOv.hidden = false; _ = mcBTN.classList.toggle("on", true); mcOvRender(); if let t = mcIv { clearInterval(t) }; mcIv = setInterval({ mcOvRender() }, 500) }
private func mcClose() { mcOv.hidden = true; _ = mcBTN.classList.toggle("on", false); if let t = mcIv { clearInterval(t); mcIv = nil } }

final class MCDUXT: MCDUXProto {
    var FMS: FMST { return Mcdu_FMS }
    func open() { mcOpen() }
    func close() { mcClose() }
    func toggle() { if mcOv.hidden { mcOpen() } else { mcClose() } }
}
private let Mcdu_FMS = FMS

func ext30_initMcdu() {
    // 비행 번호
    let cs = ATCData.callsign
    if !cs.tel.isEmpty { FMS.flt = "SKY" + (cs.num.isEmpty ? "611" : cs.num)  // 원본 cs.icao 는 없는 속성(undefined -> "SKY") }
    // 연료 유량(kg/s) 실측 평활
    setInterval({
        guard st != nil else { return }
        let n = performanceNow()
        if let lf = FMS.lastF, n > FMS.lastT {
            let r = (lf - st.fuel) / ((n - FMS.lastT) / 1000)
            if r >= 0 && r < 80 { FMS.ffr += (Swift.max(0.5, r) - FMS.ffr) * 0.15 }
        }
        FMS.lastF = st.fuel; FMS.lastT = n
    }, 2000)
    mcPages()
    mcP0 = mcRows
    mcRows = {
        let pg = MC.pg == "ATC" ? "ATCC" : MC.pg
        if pg == "AP" { MC.pg = "INIT"; var r = mcP0(); MC.pg = "AP"; r.t = "AP / FCU"; return r }
        if pg == "SYS" { MC.pg = "ATC"; var r = mcP0(); MC.pg = "SYS"; r.t = "SYSTEM"; return r }
        if let pf = MC_PAGES[pg] { return pf() }
        if pg == "MENU" || !["DIR", "AIRPT", "DATA"].contains(pg) { return MC_PAGES["MENU"]!() }
        return mcP0()
    }
    // LSK: 스크래치패드 값이 있는데 입력 불가 필드면 NOT ALLOWED
    mcLsk0 = mcLsk
    mcLsk = { side, k in
        if PWR.ok == 0 { return }
        let rows = mcRows().r
        let r: MCRow? = k < rows.count ? rows[k] : nil
        if let r = r, (side != 0 ? r.rf : r.lf) == nil && !MC.sp.trimmingCharacters(in: .whitespaces).isEmpty { mcMsg("NOT ALLOWED"); return }
        /* 원본 mcLsk 는 mcRows()[k] 를 읽어 LSK 가 동작하지 않던 버그 → 여기서 직접 처리 */
        if let r = r, let fn = (side != 0 ? r.rf : r.lf) { fn(); drawMCDU() }
        mcOvRender()
    }
    mcKey0 = mcKey
    mcKey = { t, fn in
        if fn && t != MC.pg { FMS.fo = 0 }
        mcKey0(t, fn); mcOvRender()
    }
    /* ---- 3D 화면 그리기: 작은 라벨(ls/rs) 지원 ---- */
    drawMCDU = {
        guard let m = MCDR, st != nil, st.v != nil else { return }
        let g = m.g, pg = mcRows(), now = performanceNow(); if !MC.msg.isEmpty && now > MC.mt { MC.msg = "" }
        g.fillStyle = "#14181b"; g.fillRect(0, 0, 256, 192); g.fillStyle = "#020503"; g.fillRect(18, 14, 220, 166); g.strokeStyle = "#000"; g.lineWidth = 4; g.strokeRect(18, 14, 220, 166)
        g.strokeStyle = "#4a545b"; g.lineWidth = 3; g.beginPath(); g.moveTo(2, 192); g.lineTo(2, 2); g.lineTo(254, 2); g.lineTo(254, 192); g.stroke()
        if PWR.ok == 0 { m.t.needsUpdate = true; return }
        g.font = "bold 11px monospace"; g.textAlign = "center"; g.fillStyle = "#fff"; g.fillText(String(pg.t.prefix(30)), 128, 25); if pg.scroll { g.fillStyle = "#fff"; g.fillText("↓↑", 224, 25) }
        for k in 0..<6 {
            g.fillStyle = "#59636b"; g.fillRect(4, 32 + Double(k) * 24, 10, 12); g.fillRect(242, 32 + Double(k) * 24, 10, 12)
            if k >= pg.r.count { continue }
            let r = pg.r[k]; let y = 43 + Double(k) * 24
            g.font = "8px monospace"; g.fillStyle = "#e8e8e8"; if !r.ls.isEmpty { g.textAlign = "left"; g.fillText(r.ls, 22, y - 11) }; if !r.rs.isEmpty { g.textAlign = "right"; g.fillText(r.rs, 234, y - 11) }
            g.font = "bold 11px monospace"; if !r.l.isEmpty { g.textAlign = "left"; g.fillStyle = r.lc; g.fillText(r.l, 22, y) }; if let rr = r.r, !rr.isEmpty { g.textAlign = "right"; if let rc = r.rc { g.fillStyle = rc }; g.fillText(rr, 234, y) }
        }
        g.textAlign = "left"; g.font = "bold 11px monospace"; if !MC.msg.isEmpty { g.fillStyle = "#ffb020"; g.fillText(MC.msg, 22, 176) } else { g.fillStyle = "#fff"; g.fillText(!MC.sp.isEmpty ? MC.sp + (jsMod(now, 900) < 450 ? "_" : " ") : "", 22, 176) }
        m.t.needsUpdate = true
    }
    setInterval({ if cm == 1 { drawMCDU() } }, 1000)

    /* ---- 전체 화면 MCDU (태블릿형 오버레이) ---- */
    let ov = document.createElement("div"); ov.id = "mcX"; ov.hidden = true; mcOv = ov
    let FK: [(String, String)] = [("DIR", "DIR"), ("PROG", "PROG"), ("PERF", "PERF"), ("INIT", "INIT"), ("DATA", "DATA"), ("F-PLN", "F-PLN"), ("RAD", "RAD<br>NAV"), ("FUEL", "FUEL<br>PRED"), ("SEC", "SEC<br>F-PLN"), ("ATCC", "ATC<br>COMM"), ("MENU", "MCDU<br>MENU"), ("AIRPT", "AIR<br>PORT")]
    let KEYS: [String] = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { String($0) } + ["SP", "/", "OVFY", "CLR"]
    func btns(_ items: [String], _ f: (String) -> String) -> String { var o = ""; for it in items { o += f(it) }; return o }
    var html = "<div class=\"dev\"><div class=\"top\"><b>MCDU</b><small>더블클릭/더블탭으로 열기 · Esc 닫기 · 키보드로 입력</small><button data-k=\"x\" aria-label=\"닫기\"><svg viewBox=\"0 0 24 24\" width=\"18\" height=\"18\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\"><path d=\"M6 6l12 12M18 6L6 18\"/></svg></button></div>"
    let lskL: String = btns(["0", "1", "2", "3", "4", "5"]) { (i: String) -> String in "<button data-l=\"0" + i + "\"></button>" }
    let lskR: String = btns(["0", "1", "2", "3", "4", "5"]) { (i: String) -> String in "<button data-l=\"1" + i + "\"></button>" }
    html += "<div class=\"mid\"><div class=\"lsk\">" + lskL + "</div><div class=\"scr\" id=\"mcScr\"></div><div class=\"lsk\">" + lskR + "</div></div>"
    var fkS = ""
    for k in FK { fkS += "<button data-p=\"" + k.0 + "\">" + k.1 + "</button>" }
    html += "<div class=\"fk\">" + fkS + "<button data-k=\"UP\">▲</button><button data-k=\"DN\">▼</button></div>"
    let numS: String = btns(["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "+/-"]) { (k: String) -> String in "<button data-k=\"" + k + "\">" + k + "</button>" }
    let alpS: String = btns(KEYS) { (k: String) -> String in "<button data-k=\"" + k + "\"" + (k == "CLR" ? " class=\"clr\"" : "") + ">" + k + "</button>" }
    html += "<div class=\"kb\"><div class=\"num\">" + numS + "</div><div class=\"alp\">" + alpS + "</div></div></div>"
    ov.innerHTML = html
    document.body.appendChild(ov)
    for t in ["pointerdown", "touchstart", "mousedown", "wheel"] { ov.addEventListener(t) { e in e.stopPropagation() } }
    ov.addEventListener("click") { e in
        guard let b = e.target?.closest("button") else { return }
        if let l = b.dataset["l"] { let a = Array(l); mcLsk(Int(String(a[0])) ?? 0, Int(String(a[1])) ?? 0); return }
        if let p = b.dataset["p"] { mcKey(p, true); return }
        if let k = b.dataset["k"] { mcPress(k) }
    }
    addEventListener("keydown", capture: true) { e in
        if mcOv.hidden { return }
        let k = e.key
        if k == "Escape" { mcClose(); e.preventDefault(); e.stopImmediatePropagation(); return }
        if let tg = e.target, rxT("INPUT|TEXTAREA", tg.tagName) { return }
        var t: String? = nil
        if rxT("^[a-z0-9]$", k, ci: true) { t = k.uppercased() } else if k == "." || k == "/" { t = k } else if k == " " { t = "SP" } else if k == "Backspace" { t = "CLR" } else if k == "Delete" { t = "DEL" } else if k == "-" || k == "+" { t = "+/-" }
        else if k == "ArrowUp" { t = "UP" } else if k == "ArrowDown" { t = "DN" }
        else if rxT("^F([1-9]|1[0-2])$", k) { mcKey(FK[Int(k.dropFirst())! - 1].0, true); e.preventDefault(); e.stopImmediatePropagation(); return }
        if let t = t { mcPress(t); e.preventDefault() }
        e.stopImmediatePropagation()
    }
    addEventListener("keyup", capture: true) { e in if !mcOv.hidden { e.stopImmediatePropagation() } }
    MCDUX = MCDUXT()

    /* ---- 상단 메뉴 버튼 ---- */
    let BTN = document.createElement("button"); BTN.id = "tbmc"; BTN.textContent = "MCDU"; BTN.title = "MCDU 전체 화면 (콕핏 MCDU 더블클릭으로도 열림)"; BTN.onclick = { _ in if mcOv.hidden { mcOpen() } else { mcClose() } }; mcBTN = BTN
    if let tb = gid("tb") { if let ref = gid("tbt") { tb.insertBefore(BTN, ref) } else { tb.appendChild(BTN) } }

    /* ---- 콕핏 MCDU 화면 더블클릭/더블탭 → 전체 화면 ---- */
    let dbl: (Bool) -> Void = { _ in let n = performanceNow(); if n - mcLastTap < 450 { mcLastTap = 0; mcOpen() } else { mcLastTap = n } }
    let hot0 = mcduHot
    mcduHot = { c, add in
        hot0(c, add)
        let Wd = 0.15 / 256, H = 0.2578 / 440
        c.MC.forEach { pl in
            let gm = pl.parent!, o = add(gm, 0, 0, 0.003, 0.05, 0.05, "MCDU 화면 — 더블클릭(더블탭)하면 전체 화면", dbl)
            o.geometry.dispose(); o.geometry = PlaneGeometry(220 * Wd, 150 * H); o.position.set((128 - 128) * Wd, (220 - 97) * H, 0.003)
        }
    }
    addEventListener("dblclick") { e in
        if !mcOv.hidden { return }
        if let h = ckPick(e), h.object.label.hasPrefix("MCDU") { mcOpen() }
    }
}
