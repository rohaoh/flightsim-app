// js/ext/70-economy.js : 경제 모델 개선
/* ===== 경제 모델 개선 =====
 기존: 승객 수 = 기종 범위 안 무작위, 운임 = 승객 × (40 + km×6) × 공항 계수, 착륙료 = 공항 고정, 운항 원가 없음.
 개선 (모두 시뮬레이터용 가상 수치):
  · 수요 기반 탑승률: 공항 규모 · 거리 · 시간대(출퇴근 피크/심야) · 평판 · 운임 등급 · ±8% 변동
  · 운임 등급(할인/일반/프리미엄): 운임과 탑승률이 반대로 움직임, 만석 근처면 수요 프리미엄 +8%
  · 거리 체감 운임: 15km 이후 km당 단가 감소
  · 운항 원가: 승무원 인건비(블록 분당) · 정비 적립(비행 분당 + 사이클당) · 항로 관제료(km × 중량) · 기종별 착륙료 보정(MTOW)
  · 서비스 품질: 정시 도착 보너스 / 지연 보상, 착륙 품질(완벽 +, 거친 착륙 승객 보상)
  · 평판(0~100%): 위 결과로 오르내리고 다음 비행 탑승률에 반영
 기존 코드의 운임 지급·비용 차감은 그대로 두고, 정산(settle) 시점에 차액만 더하거나 뺌. 자유 비행은 영향 없음. */
import Foundation

struct EcoType { var crew: Double, mtm: Double, cyc: Double, land: Double, mtow: Double }
struct EcoClass { var k: String, n: String, fare: Double, lf: Double }
struct EcoDemand { var lf: Double, sz: Double, dist: Double, tod: Double, rep: Double, c: Double }
struct EcoOps { var crew: Double, mnt: Double, nav: Double, land: Double, sum: Double }
struct EcoEst { var d: EcoDemand, pax: Double, fare: Double, o: EcoOps, fuel: Double, fees: Double, profit: Double }
final class EcoCur { var no: String, fc: String, t0: Double, air: Double, lf: Double
    init(no: String, fc: String, t0: Double, air: Double, lf: Double) { self.no = no; self.fc = fc; self.t0 = t0; self.air = air; self.lf = lf } }

private let ECO_TYPE: [EcoType] = [ /* 기종 인덱스 순: SK-200, RJ-100, SK-300 */
    EcoType(crew: 26, mtm: 14, cyc: 180, land: 1.0, mtow: 78), EcoType(crew: 18, mtm: 10, cyc: 120, land: 0.7, mtow: 45), EcoType(crew: 38, mtm: 22, cyc: 280, land: 1.5, mtow: 150),
    EcoType(crew: 14, mtm: 8, cyc: 90, land: 0.6, mtow: 23), EcoType(crew: 60, mtm: 38, cyc: 420, land: 2.4, mtow: 370), EcoType(crew: 6, mtm: 5, cyc: 60, land: 0.4, mtow: 18), EcoType(crew: 42, mtm: 26, cyc: 320, land: 1.7, mtow: 190)]
private let ECO_CLASS: [EcoClass] = [EcoClass(k: "econ", n: "할인", fare: 0.85, lf: 1.15), EcoClass(k: "std", n: "일반", fare: 1, lf: 1), EcoClass(k: "prem", n: "프리미엄", fare: 1.3, lf: 0.8)]
func ecoClass(_ k: String) -> EcoClass? { return ECO_CLASS.first(where: { $0.k == k }) }
private func ecoCl(_ v: Double, _ a: Double, _ b: Double) -> Double { return Swift.max(a, Swift.min(b, v)) }
private func ecoF0(_ n: Double) -> String { return toLocale(jsRound(n)) }

final class ECOT {
    var fc = "std", rep = 0.5, cur: EcoCur? = nil, air = 0.0
    init() {
        if let k = lsG("eco_fc"), ecoClass(k) != nil { fc = k }
        if let r = lsG("eco_rep") { rep = mcNum(r) }
    }
    func tIdx() -> Int { return ACI >> 1 }
    func type() -> EcoType {
        let i = tIdx()
        if i >= 0 && i < ECO_TYPE.count { return ECO_TYPE[i] }
        if i >= 0 && i < ACT.count { let b = ACT[i].base; if b >= 0 && b < ECO_TYPE.count { return ECO_TYPE[b] } }
        return ECO_TYPE[0]
    }
    func setFc(_ k: String) { if ecoClass(k) == nil { return }; fc = k; lsS("eco_fc", k) }
    func setRep(_ v: Double) { rep = ecoCl(v, 0, 1); lsS("eco_rep", toFixed(rep, 3)) }
    func km(_ a: Int, _ b: Int) -> Double { return hypot(RW[a].x - RW[b].x, RW[a].z - RW[b].z, 0) / 1000 }
    /* 수요 → 예상 탑승률 */
    func demand(_ a: Int, _ b: Int, _ fc0: String?, _ h0: Double? = nil) -> EcoDemand {
        func big(_ i: Int) -> Bool { return apD(i).big }
        let sz = big(a) && big(b) ? 0.9 : (big(a) || big(b)) ? 0.8 : 0.68, km = self.km(a, b), dist = km < 8 ? 0.85 : km <= 25 ? 1.0 : 0.95
        let h = h0 ?? SKT.h; let tod = (h >= 7 && h < 9.5) || (h >= 17 && h < 20.5) ? 1.12 : (h >= 22 || h < 5.5) ? 0.7 : 1.0
        let rep = 0.85 + 0.3 * self.rep, c = (ecoClass(fc0 ?? self.fc) ?? ecoClass(self.fc)!).lf
        return EcoDemand(lf: ecoCl(sz * dist * tod * rep * c, 0.3, 1), sz: sz, dist: dist, tod: tod, rep: rep, c: c)
    }
    func paxFor(_ a: Int, _ b: Int, _ fc: String?) -> Double {
        let d = demand(a, b, fc), hi = PXH, lo = PXL, q: Double = random()
        return ecoCl(Double(jsRound(hi * d.lf * (0.92 + q * 0.16))), Double(jsRound(lo * 0.4)), hi)
    }
    /* 1인 운임 (거리 체감) */
    func fareFor(_ a: Int, _ b: Int, _ pax: Double, _ fc0: String?) -> Double {
        let km = self.km(a, b), base = 45 + Swift.min(km, 15) * 6 + Swift.max(0, km - 15) * 4, fm = (apD(a).fm + apD(b).fm) / 2, hi = PXH
        let cf = (ecoClass(fc0 ?? fc) ?? ecoClass(fc)!).fare
        return Double(jsRound(pax * base * fm * cf * (pax / hi > 0.95 ? 1.08 : 1)))
    }
    /* 운항 원가 */
    func ops(_ a: Int, _ b: Int, _ blockS: Double, _ airS: Double, _ pax: Double) -> EcoOps {
        let T = type(), km = self.km(a, b), w = EM / 1000 + pax * 0.095 + T.mtow * 0.25
        let crew = Double(jsRound(T.crew * blockS / 60)), mnt = Double(jsRound(T.mtm * airS / 60 + T.cyc)), nav = Double(jsRound(km * 9 * sqrt(w / 50))), land = Double(jsRound(apD(b).fee * (T.land - 1)))
        return EcoOps(crew: crew, mnt: mnt, nav: nav, land: land, sum: crew + mnt + nav + land)
    }
    /* 예약 화면용 추정 */
    func estimate(_ a: Int, _ b: Int, _ fc: String?) -> EcoEst {
        let d = demand(a, b, fc), hi = PXH, pax = Double(jsRound(hi * d.lf)), e = PAD_ETA(a, b) ?? FlightTimeRes(air: 600, block: 960, kt: 0, d: 0)
        let fare = fareFor(a, b, pax, fc), o = ops(a, b, e.block, e.air, pax), fuelKg = FMS.ffr * e.air, fuel = Double(jsRound(fuelKg * fuelP(b)))
        let fees = apD(b).fee + Double(jsRound(apD(b).fee * 0.45)) + Double(jsRound(pax * 7 + (apD(b).big ? 450 : 180)))
        return EcoEst(d: d, pax: pax, fare: fare, o: o, fuel: fuel, fees: fees, profit: fare - o.sum - fuel - fees)
    }
}
let ECO = ECOT()

func ext70_initEconomy() {
    /* ---- 예약 시 운임 등급 저장 ---- */
    let m0 = bkMakeHook
    bkMakeHook = { a, b, c, d in m0(a, b, c, d); if let bk = BK { bk.fc = ECO.fc } }

    /* ---- 탑승 시 수요 기반 승객 수 · 블록/비행 시간 측정 ---- */
    var lock: String? = nil
    _ = setInterval({
        if st == nil || CFG.free { return }
        if let bk = BK, bk.on == 0, st.bd > 0, lock != bk.no + ":" + String(bk.dep) {
            lock = bk.no + ":" + String(bk.dep); st.bn = ECO.paxFor(bk.dep, bk.tg, bk.fc)
            ECO.cur = EcoCur(no: bk.no, fc: bk.fc.isEmpty ? "std" : bk.fc, t0: performanceNow(), air: 0, lf: st.bn / PXH)
        }
        if BK == nil { lock = nil }
        if let c = ECO.cur, st.pax != 0, st.air { c.air += 0.25 }
    }, 250)

    /* ---- 정산: 차액 반영 ---- */
    let s0 = settle
    settle = { a, b, pax, fare in
        if CFG.free { s0(a, b, pax, fare); return }
        let eta = PAD_ETA(a, b)
        let c: EcoCur = ECO.cur ?? EcoCur(no: "", fc: "std", t0: performanceNow() - ((eta?.block ?? 0) != 0 ? eta!.block : 900) * 1000, air: (eta?.air ?? 0) != 0 ? eta!.air : 600, lf: 0)
        let blockS = (performanceNow() - c.t0) / 1000, airS = c.air, myFare = ECO.fareFor(a, b, pax, c.fc), o = ECO.ops(a, b, blockS, airS, pax)
        let plan = eta != nil ? eta!.block : blockS, late = blockS - (plan * 1.5 + 120); var items: [(String, Double)] = []
        var bonus = 0.0, dRep = 0.0
        if late <= 0 { let v = Double(jsRound(myFare * 0.05)); bonus += v; items.append(("정시 도착 보너스", v)); dRep += 0.03 }
        else { let v = -Swift.min(Double(jsRound(myFare * 0.3)), Double(jsRound(pax * 15 * ceil(late / 300)))); bonus += v; items.append(("지연 보상 (" + jsNumberString(Double(jsRound(late / 60))) + "분 초과)", v)); dRep -= 0.06 }
        let ld = st.landed?.t ?? ""
        if rxTest("완벽", ld) { let v = Double(jsRound(myFare * 0.03)); bonus += v; items.append(("부드러운 착륙 보너스", v)); dRep += 0.05 }
        else if rxTest("거친|불시착", ld) { let v = -Double(jsRound(pax * 25)); bonus += v; items.append(("거친 착륙 승객 보상", v)); dRep -= 0.08 }
        let delta = (myFare - fare) + bonus - o.sum; MONEY += delta
        LED.ops = o.sum; LED.bonus = bonus
        let rep0 = ECO.rep; ECO.setRep(ECO.rep + dRep)
        s0(a, b, pax, myFare)
        /* 영수증에 행 추가 + 순이익 갱신 */
        if let box = document.getElementById("stb"), let tRow = box.querySelector(".r.t") {
            func F(_ v: Double) -> String { return "$" + ecoF0(abs(v)) }
            func row(_ t: String, _ v: Double) -> String { return "<div class=\"r\"><span>" + t + "</span><b class=\"" + (v < 0 ? "m" : "p") + "\">" + (v < 0 ? "−" : "+") + F(v) + "</b></div>" }
            let cn = ecoClass(c.fc)?.n ?? "", pct = jsRound(pax / PXH * 100)
            var html = "<div class=\"r eco\"><span><small>운임 등급 " + cn + " · 탑승률 " + jsNumberString(Double(pct)) + "% · 블록 " + jsNumberString(Double(jsRound(blockS / 60))) + "분 / 비행 " + jsNumberString(Double(jsRound(airS / 60))) + "분</small></span></div>"
            html += items.map { row($0.0, $0.1) }.joined()
            html += row("승무원 인건비", -o.crew) + row("정비 적립 (비행시간·사이클)", -o.mnt) + row("항로 관제료", -o.nav)
            if o.land != 0 { html += row("기종별 착륙료 보정 (" + jsNumberString(ECO.type().land * 100) + "%)", -o.land) }
            tRow.insertAdjacentHTML("beforebegin", html)
            if let b2 = tRow.querySelector("b") {
                let tx = b2.textContent; let digits = rxReplace(tx, "[^0-9]") { _ in "" }
                let n = mcNum(digits) * (rxTest("−", tx) ? -1 : 1) + bonus - o.sum
                b2.className = n < 0 ? "m" : "p"; b2.textContent = (n < 0 ? "−" : "+") + F(n)
            }
            tRow.insertAdjacentHTML("afterend", "<div class=\"r\"><span>평판</span><b>" + jsNumberString(Double(jsRound(rep0 * 100))) + "% → " + jsNumberString(Double(jsRound(ECO.rep * 100))) + "%</b></div>")
        }
        LED.ops = 0; LED.bonus = 0; ECO.cur = nil; sv()
    }

    /* ---- 예약 화면: 운임 등급 선택 + 수익 추정 ---- */
    func inject() {
        if TAB.pg != "book" { return }
        guard let B = document.getElementById("tabB"), B.querySelector("[data-eco6]") == nil else { return }
        let booked = BK != nil, S = TAB.sel; if !booked && S == nil { return }
        let a = booked ? BK!.dep : S!.dep, b = booked ? BK!.tg : S!.tg, fc = booked ? (BK!.fc.isEmpty ? "std" : BK!.fc) : ECO.fc, e = ECO.estimate(a, b, fc)
        let d = document.createElement("div"); d.className = "cd eco6"; d.dataset["eco6"] = "1"
        var h = ""
        if !booked {
            var btns = ""
            for c in ECO_CLASS { btns += "<button class=\"" + (c.k == fc ? "on" : "") + "\" data-eco=\"" + c.k + "\">" + c.n + "</button>" }
            h += "<div class=\"row6\"><span>운임 등급</span><div class=\"seg\">" + btns + "</div></div>"
        }
        let lfT = jsNumberString(Double(jsRound(e.d.lf * 100))), paxT = jsNumberString(e.pax)
        var p1 = "<div class=\"kv\"><div>예상 탑승률<b>" + lfT + "% (약 " + paxT + "명)</b></div>"
        p1 += "<div>예상 운임 수입<b class=\"p\">+$" + ecoF0(e.fare) + "</b></div>"
        let landTx = e.o.land != 0 ? " · 착륙료 보정 $" + ecoF0(e.o.land) : ""
        var p2 = "<div>운항 원가<b class=\"m\">−$" + ecoF0(e.o.sum) + "</b>"
        p2 += "<small>승무원 $" + ecoF0(e.o.crew) + " · 정비 $" + ecoF0(e.o.mnt) + " · 관제 $" + ecoF0(e.o.nav) + landTx + "</small></div>"
        var p3 = "<div>연료·공항 비용<b class=\"m\">−$" + ecoF0(e.fuel + e.fees) + "</b></div>"
        let pc = e.profit < 0 ? "m" : "p", ps = e.profit < 0 ? "−" : "+"
        p3 += "<div>예상 순이익<b class=\"" + pc + "\">" + ps + "$" + ecoF0(abs(e.profit)) + "</b></div>"
        let repT = jsNumberString(Double(jsRound(ECO.rep * 100)))
        let p4 = "<div>평판<b>" + repT + "%</b><small>정시·부드러운 착륙 ↑ / 지연·거친 착륙 ↓</small></div></div>"
        var p5 = "<div class=\"nt\">수요 요인: 공항 규모 ×" + toFixed(e.d.sz, 2) + " · 거리 ×" + toFixed(e.d.dist, 2)
        p5 += " · 시간대 ×" + toFixed(e.d.tod, 2) + " · 평판 ×" + toFixed(e.d.rep, 2) + " · 등급 ×" + toFixed(e.d.c, 2) + " (가상 수치)</div>"
        d.innerHTML = h + p1 + p2 + p3 + p4 + p5
        if let go = B.querySelector(".go"), !booked { go.before(d) } else { B.appendChild(d) }
    }
    let r0 = tabRender
    tabRender = { r0(); inject() }
    if let tab = document.getElementById("tab") {
        tab.addEventListener("click") { e in
            guard let b = e.target?.closest("[data-eco]") else { return }
            ECO.setFc(b.dataset["eco"] ?? ""); if let B = document.getElementById("tabB") { B.userData["h"] = nil }; tabRender()
        }
    }
}
