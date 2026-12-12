// js/06-wx-path.js (2/2): 비행 경로 평활화 (이륙 링 -> 순항 링 -> 착륙 링) + LNAV 연동, 안내선, 조종 보조 표시
import Foundation

let PHI_PLAN = 20.0, PHI_MAX = 24.0, AP_BANK = 25.0   // 계획 경사 20° · 허용 24° · 오토파일럿 한계 25°(기존 코드)
struct PArc { var s0: Double, s1: Double, R: Double, side: Double, dl: Double, bank: Double, x: Double, z: Double }
final class DPath {
    var x: [Double] = [], z: [Double] = [], s: [Double] = [], k: [Double] = [], arcs: [PArc] = [], L = 0.0, y: [Float] = []
    var sA: Double? = nil, sF: Double? = nil
    func idx(_ q: Double) -> Int {
        var lo = 0, hi = s.count - 1; if q <= 0 { return 0 }; if q >= s[hi] { return hi - 1 }
        while hi - lo > 1 { let md = (lo + hi) >> 1; if s[md] <= q { lo = md } else { hi = md } }
        return lo
    }
    func itp(_ a: (Int) -> Double, _ q: Double) -> Double {
        let i = idx(q), j = Swift.min(s.count - 1, i + 1), dd = s[j] - s[i], u = dd != 0 ? (q - s[i]) / dd : 0
        return a(i) + (a(j) - a(i)) * Swift.max(0, Swift.min(1, u))
    }
    func xAt(_ q: Double) -> Double { return itp({ self.x[$0] }, q) }
    func zAt(_ q: Double) -> Double { return itp({ self.z[$0] }, q) }
    func yAt(_ q: Double) -> Double { return itp({ Double(self.y[$0]) }, q) }
    func kAt(_ q: Double) -> Double { return k[Swift.min(k.count - 1, idx(q) + 1)] }
}
struct FPCur { var s: Double, e: Double, wca: Double, phi: Double, Vg: Double }
struct FPSum { var turns: Int, maxBank: Double, len: Double }
final class FPT {
    var path: DPath? = nil, built = false, k = 0, ffv = 0.0, fft = 0.0, cur: FPCur? = nil, bu: Double? = nil, sum: FPSum? = nil
    func ff() -> Double { return (performanceNow() - fft < 1500 && ap != nil && ap.on != 0 && ap.nav != 0 && ap.appr == 0) ? ffv : 0 }
    // ILS 추적 중 편류 보정각 (정풍/측풍 → 기수 방향 보정, 기존 ILS 횡편차 제어에 더함)
    func wcaAppr() -> Double { if !(ap != nil && ap.on != 0 && ap.appr != 0) || st == nil || !st.air { return 0 }; return wcaFor(0) }
}
let FP = FPT()
var FlightPath: FPT? = nil
final class DepxT { var rw: Rwy? = nil, dir: [Double]? = nil, u: Double? = nil, lk: Double? = nil, fr = 0.0, rot = false }
let DEPX = DepxT()

func tas() -> Double { let gs = hypot(st.v.x, st.v.z, 0); let a = hypot(st.v.x - WX!.mx, st.v.z - WX!.mz, 0); return Swift.max(40, a != 0 ? a : gs) }
func wcaFor(_ trk: Double) -> Double {
    let h = trk * D2R, cr = WX!.mx * cos(h) + WX!.mz * sin(h)
    return asin(Swift.max(-0.5, Swift.min(0.5, -cr / tas()))) * R2D
}
func Rturn(_ v: Double, _ phi: Double) -> Double { return v * v / (G * tan(phi * D2R)) }
func vPlan(_ s: Double, _ sA: Double, _ sF: Double) -> Double {
    let cur = st != nil && st.air ? Swift.min(170, tas()) : 0
    if s - sA < 14000 { return Swift.max(95, cur) }; if sF - s < 10000 { return 88 }
    let sp = ap != nil && ap.spdT != 0 ? ap.spdT : 120
    return Swift.max(110, Swift.min(160, Swift.max(sp, cur)))
}
/* 순항 경로가 기준으로 삼은 이륙 링 시작 거리(없으면 nil) */
func depU() -> Double? { if DEPX.rw != nil, let u = DEPX.u { return u }; if DEP.rw != nil, let u = DEP.u { return u }; return nil }

struct QP { var x: Double, z: Double, an = false }
func buildPath() {
    FP.path = nil; FP.built = false; if NPL.isEmpty || CFG.free || st == nil { return }
    guard st.tgt >= 0 && st.tgt < RW.count, let F = NPF else { return }; let t = RW[st.tgt]; let n0 = NPL.count
    // 출발 기준: A(이륙 링 끝 +800) · 진입 방향 dv
    var A0 = [NPL[0].x, NPL[0].z], a0 = NPL[0].y; var dv: [Double]
    if DEPX.rw != nil, let d = DEPX.dir, let du = DEPX.u, (!st.air || DEPX.fr != 0) { let r = DEPX.rw!, u = du + 5600 + 800; A0 = [r.x + d[0] * u, r.z + d[1] * u]; a0 = r.el + HG + 22 + 5600 * 0.07 + 56; dv = d }
    else if !st.air { dv = [0, RPk == "N" ? -1 : 1] }
    else {
        if depLead() != nil && DEPX.rw == nil { dv = [0, DEP.dz] }
        else { let gs = hypot(st.v.x, st.v.z, 0); if gs > 20 { dv = [st.v.x / gs, st.v.z / gs] } else { let h = att().hd * D2R; dv = [sin(h), -cos(h)] } }
    }
    let pre = [A0[0] - dv[0] * 1500, A0[1] - dv[1] * 1500]
    // 제어점: 출발 직선 → 기존 순항 링(지형 회피 경로) → 최종 진입 픽스 F → 진입 직선(활공 경로)
    let fz = F.z, E = [t.x, fz - 7200]; var Q: [QP] = [QP(x: pre[0], z: pre[1], an: true), QP(x: A0[0], z: A0[1], an: true)]
    if n0 - 1 > 1 { for i in 1..<(n0 - 1) { let q = NPL[i], rx = q.x - A0[0], rz = q.z - A0[1]; if rx * dv[0] + rz * dv[1] < 1200 && hypot(rx, rz, 0) < 4000 { continue }; Q.append(QP(x: q.x, z: q.z)) } }
    Q.append(QP(x: F.x, z: F.z, an: true)); Q.append(QP(x: E[0], z: E[1], an: true))
    // 출발 직선 끝(A)에서 큰 방향 전환(역방향 등)은 필렛으로 불가 → 경사 20° 반경으로 실제 선회 호를 만들어 넣음
    turnAt(&Q, 1)
    // 선회 반경(경사 20°, 배풍 최악) → 필렛. 다리 길이가 부족하면 비고정 점 제거
    var fl = fillets(Q, a0, F.y)
    for _ in 0..<80 { fl = fillets(Q, a0, F.y); if fl.bad == 0 { break }; Q.remove(at: fl.bad) }
    guard let D = dense(Q, fl.t, fl.R) else { return }
    // 진행거리 sA(A0), sF(F)
    func proj(_ x: Double, _ z: Double) -> Double { var b = 1e18, bs = 0.0; for i in 0..<D.x.count { let d = (D.x[i] - x) * (D.x[i] - x) + (D.z[i] - z) * (D.z[i] - z); if d < b { b = d; bs = D.s[i] } }; return bs }
    let sA = proj(A0[0], A0[1]), sF = proj(F.x, F.z); D.sA = sA; D.sF = sF
    altProfile(D, a0, F.y, sA, sF)
    for i in 0..<D.arcs.count { let a = D.arcs[i], w = WX!.at(a.x, 1200, a.z), v = vPlan(a.s0, sA, sF) + hypot(w.x, w.z, 0); D.arcs[i].bank = atan(v * v / (G * a.R)) * R2D }
    // 링 배치: 이륙 링(800m) → 1600 → 2400 → 순항 간격 → 2400 → 1600 → F → 착륙 링(800m)
    let span = sF - sA, sp = Swift.max(3200, span / 16); var S0: [Double] = [sA]; var s = sA, gi = 0; let G0g = [1600.0, 2400.0]
    while true { let g = gi < G0g.count ? G0g[gi] : sp; gi += 1; s += g; if s > sF - 4000 - sp * 0.4 { break }; S0.append(s) }
    for q in [sF - 4000, sF - 1600, sF] where q > sA + 800 { S0.append(q) }
    for a in D.arcs { if a.dl < 12 * D2R { continue }; let nk = Swift.max(1, Int(jsRound(a.dl / (30 * D2R)))); for j in 0..<nk { S0.append(a.s0 + (a.s1 - a.s0) * (Double(j) + 0.5) / Double(nk)) } }
    S0 = S0.enumerated().sorted { $0.element != $1.element ? $0.element < $1.element : $0.offset < $1.offset }.map { $0.element }
    var S2: [Double] = []
    for q in S0 {
        if q < sA - 1 || q > sF + 1 { continue }
        if let l = S2.last, q - l < 700 && q != sF { continue }
        if let l = S2.last, q == sF && q - l < 700 { S2.removeLast() }
        S2.append(q)
    }
    while S2.count > RR.count { var i = S2.count - 2; while i > 0 && S2.count > RR.count { S2.remove(at: i); i -= 2 } }
    let P3 = S2.map { V3(D.xAt($0), D.yAt($0), D.zAt($0)) }
    NPL = P3
    for (i, m) in RR.enumerated() {
        if i < NPL.count {
            let s0 = S2[i], a = [D.xAt(s0 - 60), D.yAt(s0 - 60), D.zAt(s0 - 60)], b = [D.xAt(s0 + 60), D.yAt(s0 + 60), D.zAt(s0 + 60)], dir = V3(b[0] - a[0], b[1] - a[1], b[2] - a[2]).normalize()
            m.m.position.copy(NPL[i]); m.m.lookAt(NPL[i].clone().add(dir)); m.d.copy(dir); m.on = 1
        } else { m.on = 0 }
    }
    RRn = 0; FP.path = D; FP.built = true; FP.k = 0; FP.bu = depU()
    var mx = 0.0; for a in D.arcs { mx = Swift.max(mx, a.bank) }
    FP.sum = FPSum(turns: D.arcs.filter { $0.dl > 5 * D2R }.count, maxBank: mx, len: D.L)
}
func turnAt(_ Q: inout [QP], _ i: Int) {
    if Q.count < i + 2 { return }; let Ai = Q[i], Pv = Q[i - 1]; var ux = Ai.x - Pv.x, uz = Ai.z - Pv.z; let l = hypot(ux, uz, 0); let ll = l != 0 ? l : 1; ux /= ll; uz /= ll
    // 목표점: A 뒤 첫 제어점 중 A에서 충분히 먼 점
    let w = WX!.at(Ai.x, 1200, Ai.z), R = Rturn(vPlan(0, 0, 1e9) + hypot(w.x, w.z, 0), PHI_PLAN), stp = 4 * D2R
    var k = i + 1; while k < Q.count - 1 && !Q[k].an && hypot(Q[k].x - Ai.x, Q[k].z - Ai.z, 0) < 2.5 * R { k += 1 }
    let Wp = Q[k], dx = Wp.x - Ai.x, dz = Wp.z - Ai.z, hh = hypot(dx, dz, 0), dl = acos(Swift.max(-1, Swift.min(1, (dx * ux + dz * uz) / (hh != 0 ? hh : 1)))); if dl < 45 * D2R { return }
    if k > i + 1 { Q.removeSubrange((i + 1)..<k) }
    func sim(_ side: Double) -> [QP]? {
        var h = atan2(ux, -uz), x = Ai.x, z = Ai.z; var pts: [QP] = []
        for n in 0..<95 {
            let bx = Wp.x - x, bz = Wp.z - z, bh = atan2(bx, -bz), e = atan2(sin(bh - h), cos(bh - h)); if abs(e) < stp && n > 0 { return pts }
            let h2 = h + side * stp, c = 2 * R * sin(stp / 2), hm = h + side * stp / 2; x += sin(hm) * c; z += -cos(hm) * c; h = h2; pts.append(QP(x: x, z: z, an: true))
        }
        return nil
    }
    let sg = jsSign(ux * dz - uz * dx), side0 = sg == 0 ? 1.0 : sg
    guard var pts = sim(side0) ?? sim(-side0), !pts.isEmpty else { return }
    // 4° 간격 점을 1개씩 걸러 사용 (필렛이 사이를 다시 둥글게 만듦)
    let cnt = pts.count; pts = pts.enumerated().filter { $0.offset % 2 == 1 || $0.offset == cnt - 1 }.map { $0.element }
    Q.insert(contentsOf: pts, at: i + 1)
}
struct FilletRes { var bad: Int, t: [Double], R: [Double] }
func fillets(_ Q: [QP], _ a0: Double, _ fy: Double) -> FilletRes {
    let m = Q.count; var t = [Double](repeating: 0, count: m), R = t, need = t, dl = t
    var u: [(x: Double, z: Double, l: Double)] = []
    for i in 0..<(m - 1) { let dx = Q[i + 1].x - Q[i].x, dz = Q[i + 1].z - Q[i].z, l = hypot(dx, dz, 0), ll = l != 0 ? l : 1; u.append((x: dx / ll, z: dz / ll, l: l)) }
    var LT = 0.0; for q in u { LT += q.l }; let sFq = LT - u[m - 2].l; var s = 0.0
    for i in 1..<(m - 1) {
        s += u[i - 1].l; let c = Swift.max(-1, Swift.min(1, u[i - 1].x * u[i].x + u[i - 1].z * u[i].z)); dl[i] = acos(c); if dl[i] < 0.003 { continue }
        if dl[i] > 170 * D2R { return FilletRes(bad: Q[i].an ? (i + 1 < m - 1 && !Q[i + 1].an ? i + 1 : (!Q[i - 1].an ? i - 1 : 0)) : i, t: t, R: R) }
        let w = WX!.at(Q[i].x, 1200, Q[i].z), W = hypot(w.x, w.z, 0), v = vPlan(s, 1500, sFq) + W; R[i] = Rturn(v, PHI_PLAN); need[i] = R[i] * tan(dl[i] / 2)
    }
    for i in 1..<(m - 1) {
        if need[i] == 0 { continue }; let li = u[i - 1].l, lo = u[i].l
        let shI = need[i - 1] != 0 ? li * need[i] / (need[i] + need[i - 1]) : (i - 1 == 0 ? li * 0.9 : li)
        let shO = need[i + 1] != 0 ? lo * need[i] / (need[i] + need[i + 1]) : (i + 1 == m - 1 ? lo * 0.6 : lo)
        t[i] = Swift.min(need[i], Swift.min(shI, shO)); let Re = t[i] / tan(dl[i] / 2); R[i] = Re
    }
    // 허용 경사 초과 점 찾기 (고정점이면 이웃 비고정점 제거)
    var worst = 0, wb = 0.0; s = 0
    for i in 1..<(m - 1) {
        s += u[i - 1].l; if t[i] == 0 { continue }
        let w = WX!.at(Q[i].x, 1200, Q[i].z), v = vPlan(s, 1500, sFq) + hypot(w.x, w.z, 0), bank = atan(v * v / (G * R[i])) * R2D
        if bank > PHI_MAX && bank > wb { wb = bank; worst = i }
    }
    if worst != 0 { var k = worst; if Q[k].an { k = (k + 1 < m - 1 && !Q[k + 1].an) ? k + 1 : (!Q[k - 1].an ? k - 1 : 0) }; if k != 0 { return FilletRes(bad: k, t: t, R: R) } }
    return FilletRes(bad: 0, t: t, R: R)
}
func dense(_ Q: [QP], _ t: [Double], _ R: [Double]) -> DPath? {
    var X: [Double] = [], Z: [Double] = [], S: [Double] = [], K: [Double] = [], arcs: [PArc] = []; var s = 0.0
    func push(_ x: Double, _ z: Double, _ k: Double) { if !X.isEmpty { s += hypot(x - X[X.count - 1], z - Z[Z.count - 1], 0) }; X.append(x); Z.append(z); S.append(s); K.append(k) }
    let m = Q.count; var cx = Q[0].x, cz = Q[0].z; push(cx, cz, 0)
    func line(_ x: Double, _ z: Double) { let l = hypot(x - cx, z - cz, 0), n = Swift.max(1, Int((l / 150).rounded(.up))); for j in 1...n { push(cx + (x - cx) * Double(j) / Double(n), cz + (z - cz) * Double(j) / Double(n), 0) }; cx = x; cz = z }
    for i in 1..<(m - 1) {
        let a = Q[i - 1], b = Q[i], c = Q[i + 1], l1 = hypot(b.x - a.x, b.z - a.z, 0), l2 = hypot(c.x - b.x, c.z - b.z, 0)
        let L1 = l1 != 0 ? l1 : 1, L2 = l2 != 0 ? l2 : 1, u1 = [(b.x - a.x) / L1, (b.z - a.z) / L1], u2 = [(c.x - b.x) / L2, (c.z - b.z) / L2]
        if t[i] == 0 { line(b.x, b.z); continue }
        let ti = [b.x - u1[0] * t[i], b.z - u1[1] * t[i]], to = [b.x + u2[0] * t[i], b.z + u2[1] * t[i]]
        let sg = jsSign(u1[0] * u2[1] - u1[1] * u2[0]), side = sg == 0 ? 1.0 : sg, rgt = [-u1[1], u1[0]], Ri = R[i], C = [ti[0] + rgt[0] * side * Ri, ti[1] + rgt[1] * side * Ri]
        line(ti[0], ti[1]); let s0 = s, a0 = atan2(ti[1] - C[1], ti[0] - C[0]); var da = atan2(to[1] - C[1], to[0] - C[0]) - a0
        while da > Double.pi { da -= 2 * Double.pi }; while da < -Double.pi { da += 2 * Double.pi }
        let n = Swift.max(2, Swift.max(Int((abs(da) / (3 * D2R)).rounded(.up)), Int((Ri * abs(da) / 150).rounded(.up))))
        for j in 1...n { let q = a0 + da * Double(j) / Double(n); push(C[0] + Ri * cos(q), C[1] + Ri * sin(q), side / Ri) }
        cx = to[0]; cz = to[1]
        let w = WX!.at(b.x, 1200, b.z), v = vPlan(s0, 1500, 1e9) + hypot(w.x, w.z, 0)
        arcs.append(PArc(s0: s0, s1: s, R: Ri, side: side, dl: abs(da), bank: atan(v * v / (G * Ri)) * R2D, x: b.x, z: b.z))
    }
    line(Q[m - 1].x, Q[m - 1].z); if X.count < 2 { return nil }
    let D = DPath(); D.x = X; D.z = Z; D.s = S; D.k = K; D.arcs = arcs; D.L = s; D.y = [Float](repeating: 0, count: X.count); return D
}
func altProfile(_ D: DPath, _ a0: Double, _ fy: Double, _ sA: Double, _ sF: Double) {
    let n = D.x.count; var fl = [Float](repeating: 0, count: n), req = fl; let H0 = Swift.min(900, (sF - sA) * 0.1)
    func IN(_ i: Int) -> Bool { return D.s[i] > sA && D.s[i] < sF }
    for i in 0..<n {
        if !IN(i) { continue }
        let j = Swift.min(n - 1, i + 1), k = j == i ? i - 1 : i, dx = D.x[j] - D.x[k], dz = D.z[j] - D.z[k], l0 = hypot(dx, dz, 0), l = l0 != 0 ? l0 : 1, nx = -dz / l, nz = dx / l; var m = 0.0
        for o in [-350.0, -175, 0, 175, 350] { m = Swift.max(m, obsH(D.x[i] + nx * o, D.z[i] + nz * o)) }
        fl[i] = Float(m + CLR + HG)
    }
    func gUp(_ i: Int) -> Double { return D.s[i] - sA < 8000 ? 0.07 : 0.05 }
    let gDn = 0.0524
    // req: 지형 하한 + "앞의 높은 지형까지 상승 가능" 조건 (뒤에서부터 상승 한계 역산)
    var i = n - 1
    while i >= 0 {
        req[i] = fl[i]; if i < n - 1 && IN(i) && IN(i + 1) { req[i] = Float(Swift.max(Double(req[i]), Double(req[i + 1]) - gUp(i) * (D.s[i + 1] - D.s[i]))) }
        i -= 1
    }
    for i in 0..<n {
        let s = D.s[i]
        if s <= sA { D.y[i] = Float(a0 - (sA - s) * 0.07) } else if s >= sF { D.y[i] = Float(fy - (s - sF) * 0.0524) }
        else { let u = (s - sA) / (sF - sA); D.y[i] = Float(Swift.min(3500, Swift.max(Double(req[i]), a0 * (1 - u) + fy * u + H0 * 4 * u * (1 - u)))) }
    }
    // F(활공 진입 고도)까지 3° 이하로 내려갈 수 있게 하강 시작점 보정 — req 아래로는 내리지 않음
    i = n - 2
    while i >= 0 { if IN(i) { D.y[i] = Float(Swift.max(Double(req[i]), Swift.min(Double(D.y[i]), Double(D.y[i + 1]) + gDn * (D.s[i + 1] - D.s[i])))) }; i -= 1 }
    // 출발 고도에서 상승 한계 (지형 하한이 더 높으면 지형 우선)
    for i in 1..<n { if !IN(i) { continue }; D.y[i] = Float(Swift.max(Double(req[i]), Swift.min(Double(D.y[i]), Double(D.y[i - 1]) + gUp(i) * (D.s[i] - D.s[i - 1])))) }
    // 수직 전환 둥글게 (약 750m 이동 평균, 하한 재적용)
    var sm = D.y
    if n > 4 { for i in 2..<(n - 2) {
        let s = D.s[i]; if s <= sA + 300 || s >= sF - 300 { continue }
        let sum: Double = Double(D.y[i - 2]) + Double(D.y[i - 1]) + Double(D.y[i]) + Double(D.y[i + 1]) + Double(D.y[i + 2])
        sm[i] = Float(Swift.max(Double(req[i]), sum / 5))
    } }
    D.y = sm
}
// 현재 위치의 경로 투영
struct TrackRes { var s: Double, e: Double, chi: Double }
func track(_ p: V3) -> TrackRes? {
    guard let D = FP.path else { return nil }; let n = D.x.count; var b = 1e18, bi = FP.k; let i0 = Swift.max(0, FP.k - 15), i1 = Swift.min(n - 2, FP.k + 120)
    func scan(_ a: Int, _ z: Int) {
        if a > z { return }
        for i in a...z {
            let ax = D.x[i], az = D.z[i], dx = D.x[i + 1] - ax, dz = D.z[i + 1] - az, L2 = dx * dx + dz * dz, LL = L2 != 0 ? L2 : 1
            let u = Swift.max(0, Swift.min(1, ((p.x - ax) * dx + (p.z - az) * dz) / LL)), qx = p.x - ax - dx * u, qz = p.z - az - dz * u, d = qx * qx + qz * qz
            if d < b { b = d; bi = i }
        }
    }
    scan(i0, i1); if b > 9e6 { scan(0, n - 2) }; FP.k = bi
    let i = bi, ax = D.x[i], az = D.z[i], dx = D.x[i + 1] - ax, dz = D.z[i + 1] - az, l0 = hypot(dx, dz, 0), l = l0 != 0 ? l0 : 1, ux = dx / l, uz = dz / l
    let u = Swift.max(0, Swift.min(1, ((p.x - ax) * ux + (p.z - az) * uz) / l))
    let s = D.s[i] + u * l, e = (p.x - ax) * -uz + (p.z - az) * ux
    return TrackRes(s: s, e: e, chi: hdgOf(ux, uz))
}

let APW = V3()
func aprLine(_ a: BufferAttribute, _ k0: Int) -> Int {
    var k = k0; guard st.tgt >= 0 && st.tgt < APR.count else { return k }; let g = APR[st.tgt]; var n = 0
    for m in g {
        if !m.visible || k >= a.array.count - 6 { continue }
        _ = m.getWorldPosition(APW); a.array[k] = Float(APW.x); k += 1; a.array[k] = Float(APW.y); k += 1; a.array[k] = Float(APW.z); k += 1; n += 1
    }
    if n != 0 { let rw = RW[st.tgt]; a.array[k] = Float(rw.x); k += 1; a.array[k] = Float(rw.el + HG + 4); k += 1; a.array[k] = Float(rw.z + rw.len / 2 - 300); k += 1 }
    return k
}
func pathLine() {
    guard let D = FP.path, FP.built, RL.visible else { return }; let a = RL.geometry.attributes["position"]!, p = P.position; var k = 0
    a.array[k] = Float(p.x); k += 1; a.array[k] = Float(p.y); k += 1; a.array[k] = Float(p.z); k += 1
    /* 이륙 링이 남아 있으면 안내선이 그 링들을 차례로 지나 경로(순항 링)로 이어지게 */
    if RRn < 1 { for r in DEP.r where r.visible && k < a.array.count - 3 { a.array[k] = Float(r.position.x); k += 1; a.array[k] = Float(r.position.y); k += 1; a.array[k] = Float(r.position.z); k += 1 } }
    let tr: TrackRes? = st.air ? track(p) : nil, s0 = tr != nil ? tr!.s : (D.sA ?? 0), end = Swift.min(D.L, (D.sF ?? D.L) + 200), stp = Swift.max(150, (end - s0) / 400)
    var s = s0 + stp
    while s <= end && k < a.array.count - 3 { a.array[k] = Float(D.xAt(s)); k += 1; a.array[k] = Float(D.yAt(s)); k += 1; a.array[k] = Float(D.zAt(s)); k += 1; s += stp }
    k = aprLine(a, k); RL.geometry.setDrawRange(0, k / 3); a.needsUpdate = true
}
func arwRings() {
    let p = P.position, show = !CFG.free && (CFG.ring > 0 || (ap != nil && ap.nav != 0)) && !st.dead, gs0 = hypot(st.v.x, st.v.z, 0)
    if !st.air && st.landed == nil {
        if let rw = DEP.rw, isARW(rw) {
            let h = att().hd * D2R, sg0 = jsSign(sin(h) * rw.sh - cos(h) * rw.ch), sg = sg0 == 0 ? 1.0 : sg0, dir = [rw.sh * sg, rw.ch * sg]
            if DEPX.rw !== rw || DEPX.dir == nil || DEPX.dir![0] != dir[0] { DEPX.rw = rw; DEPX.dir = dir; DEPX.lk = nil }
            let uP = (p.x - rw.x) * dir[0] + (p.z - rw.z) * dir[1]
            if DEPX.lk == nil || gs0 < 2.5 { DEPX.lk = uP + minTO(rw, gs0) }
            DEPX.u = Swift.max(DEPX.lk!, uP + 350 + gs0 * 2); DEPX.fr = 0
        } else { DEPX.rw = nil; DEPX.dir = nil }
    } else if let rw = DEPX.rw {
        let al = (p.x - rw.x) * DEPX.dir![0] + (p.z - rw.z) * DEPX.dir![1]
        if !st.air || !show || al > DEPX.u! + 5600 + 900 || p.y - rw.el > 900 || hypot(p.x - rw.x, p.z - rw.z, 0) > 14000 { DEPX.rw = nil; DEPX.dir = nil }
        else { DEPX.fr = 1; DEP.rw = rw; DEP.fr = 1; DEP.u = DEPX.u }
    }
    guard let rw = DEPX.rw, let d = DEPX.dir, let du = DEPX.u else { if DEPX.rot { DEPX.rot = false; for m in DEP.r { m.rotation.set(0, 0, 0) } }; return }
    DEPX.rot = true; var nx = true
    for (i, m) in DEP.r.enumerated() {
        let s = Double(i) * 800, x = rw.x + d[0] * (du + s), z = rw.z + d[1] * (du + s)
        m.position.set(x, rw.el + HG + 22 + s * 0.07, z); m.lookAt(x + d[0] * 10, m.position.y + 0.7, z + d[1] * 10)
        let vis = show && ((x - p.x) * d[0] + (z - p.z) * d[1]) > 60; m.visible = vis
        if vis { let f = nx; nx = false; let mm = m.material as! MeshBasicMaterial; mm.color.setHex(f ? 0xfacc15 : 0x38bdf8); mm.opacity = f ? 0.85 : 0.35 }
    }
}

// 조종 보조 표시: 다음 선회 경사·반경, 편류 보정
let FPIC = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 17c4 0 6-3 9-6s5-5 9-5\"/><path d=\"M17 4l4 2-2 4\"/><circle cx=\"3\" cy=\"17\" r=\"1.5\" fill=\"currentColor\"/></svg>"
var fpLast = ""
func fpTick() {
    guard let el = document.getElementById("fpInfo") else { return }; var h = ""
    if st != nil && st.air && !st.dead && !CFG.free && FP.path != nil && FP.built && RRn < NPL.count && (CFG.ring > 0 || (ap != nil && ap.nav != 0)) && inMenu == 0 {
        let p = P.position
        if let tr = track(p) {
            let D = FP.path!, nx = D.arcs.first(where: { $0.s1 > tr.s + 50 && $0.dl > 5 * D2R }), gs = hypot(st.v.x, st.v.z, 0), TA = tas(), w = hypot(WX!.mx, WX!.mz, 0), wca = wcaFor(tr.chi)
            var parts: [String] = []
            if let nx = nx {
                let dist = Swift.max(0, nx.s0 - tr.s), Vg = gs != 0 ? gs : TA, bank = atan(Vg * Vg / (G * nx.R)) * R2D
                var s = (nx.side > 0 ? "우" : "좌") + "선회 <b>" + jsNumberString(jsRound(bank)) + "°</b>" + (bank > AP_BANK ? " <span class=\"w\">(한계 초과 — 감속)</span>" : "")
                s += " · R " + toFixed(nx.R / 1000, 1) + "km · " + (dist < 1000 ? jsNumberString(jsRound(dist)) + "m" : toFixed(dist / 1000, 1) + "km") + " 후"
                parts.append(s)
            } else { parts.append("직선 구간") }
            parts.append("경로 편차 " + jsNumberString(jsRound(abs(tr.e))) + "m" + (abs(tr.e) > 30 ? (tr.e > 0 ? " 우" : " 좌") : ""))
            if w > 1 { parts.append("바람 " + jsNumberString(jsRound(w / 0.5144)) + "kt · 편류 보정 " + toFixed(abs(wca), 0) + "°" + (wca > 0 ? "R" : "L")) }
            if ap != nil && ap.on != 0 && ap.nav != 0 && FP.ff() != 0 { parts.append("LNAV 경사 " + jsNumberString(jsRound(FP.ff())) + "°") }
            h = FPIC + "<span>" + parts.joined(separator: " · ") + "</span>"
        }
    }
    if h != fpLast { fpLast = h; el.innerHTML = h; el.style["display"] = h.isEmpty ? "none" : "flex" }
}

func atc06_pathInit() {
    FlightPath = FP
    let _lnav = lnav
    lnav = { p, at in
        FP.fft = 0; ap.cap = 0
        if !st.air || CFG.free || NPL.isEmpty { _lnav(p, at); return }
        guard let D = FP.path, FP.built, RRn < NPL.count else {
            _lnav(p, at); if RRn >= NPL.count && ap.nav != 0 { ap.hdgT = wrap360(ap.hdgT + wcaFor(0)) }; return
        }
        // 경사 활주로 이륙 링 구간: 링 축 방향으로 (기존 로직은 남북 활주로 기준)
        if RRn < 1, DEPX.rw != nil, DEPX.fr != 0, let dd = DEPX.dir {
            var m: Mesh? = nil, lst: Mesh? = nil
            for r in DEP.r where r.visible { lst = r; if m == nil && ((r.position.x - p.x) * dd[0] + (r.position.z - p.z) * dd[1]) > 700 { m = r } }
            m = m ?? lst
            if let m = m { let brg = hdgOf(m.position.x - p.x, m.position.z - p.z); ap.hdgT = wrap360(brg + wcaFor(brg)); ap.altT = m.position.y; return }
        }
        let tro = track(p)
        if tro == nil || tro!.s < 5 { if DEPX.rw == nil { _lnav(p, at); return } }
        guard let tr = tro else { return }
        let gs = hypot(st.v.x, st.v.z, 0), Lx = Swift.max(500, gs * 7), chiC = wrap360(tr.chi - atan2(tr.e, Lx) * R2D), wca = wcaFor(chiC)
        let h = chiC * D2R, tc = [sin(h), -cos(h)], nc = [cos(h), sin(h)], cr = WX!.mx * nc[0] + WX!.mz * nc[1], TA = tas()
        let Vg = Swift.max(30, WX!.mx * tc[0] + WX!.mz * tc[1] + (Swift.max(1, TA * TA - cr * cr)).squareRoot())
        let kap = D.kAt(tr.s + Vg * 2.5), phi = Swift.max(-(AP_BANK - 1), Swift.min(AP_BANK - 1, atan(Vg * Vg * kap / G) * R2D))
        /* 선회 속도 상한: 앞으로 35초 안의 가장 급한 곡선을 경사 20도 이하로 돌 수 있는 속도까지만(너무 빠르면 반경이 커서 링을 못 지남). 코어 AP 가 ap.cap 을 속도 목표 상한으로 씀 */
        do {
            var km = 0.0; let la = Swift.max(3000, gs * 35); var q = 0.0
            while q <= la { km = Swift.max(km, abs(D.kAt(tr.s + q))); q += 250 }
            ap.cap = km > 1e-5 ? Swift.max(68, (G * tan(PHI_PLAN * D2R) / km).squareRoot() - hypot(WX!.mx, WX!.mz, 0) * 0.3) : 0
        }
        ap.hdgT = wrap360(chiC + wca); ap.altT = D.yAt(tr.s + Swift.max(600, gs * 10)); if RRn >= NPL.count - 3 { ap.spdT = Swift.min(ap.spdT, 95) }
        FP.ffv = phi; FP.fft = performanceNow(); FP.cur = FPCur(s: tr.s, e: tr.e, wca: wca, phi: phi, Vg: Vg)
    }
    let _rs = routeSet
    routeSet = { _rs(); buildPath() }
    // 링 수 확장(30 → 48) · 안내선 버퍼 확장
    for _ in RR.count..<48 {
        let m = Mesh(RingGeometry(38, 43, 36), MeshBasicMaterial(["color": 0x38bdf8, "transparent": true, "opacity": 0.4, "side": DoubleSide, "depthWrite": false, "fog": false]))
        m.visible = false; S.add(m); RR.append(RRec(m))
    }
    do {
        let old = RL.geometry.attributes["position"]
        var arr = [Float](repeating: 0, count: 3 * 420)
        if let o = old { let nn = Swift.min(o.array.count, 1260); for i in 0..<nn { arr[i] = o.array[i] } }
        RL.geometry.setAttribute("position", BufferAttribute(arr, 3))
    }
    let _ringU = ringU
    ringU = {
        _ringU(); arwRings()
        /* 활주로 위에서 이륙 링 위치(DEP.u)가 달라지면(정지 중 재계산, 굴러가기 시작, 위치 이동) 순항 링이 이륙 링 끝에 안 붙으므로 경로를 다시 만든다 */
        if !st.air && !st.dead && !CFG.free && FP.built && !NPL.isEmpty { if let u = depU(), let bu = FP.bu, abs(u - bu) > 25 && performanceNow() - RPt > 1200 { routeSet() } }
        pathLine()
        /* 순항 링을 모두 지난 뒤(경로 끝)에는 기본 안내선이 꺼지므로, 접근 링을 따라 시단까지 선을 이어 그림 */
        if !RL.visible && st.air && !st.dead && !CFG.free && (CFG.ring > 0 || (ap != nil && ap.nav != 0)) && RRn >= NPL.count {
            let p = P.position, a = RL.geometry.attributes["position"]!; var k = 0
            a.array[k] = Float(p.x); k += 1; a.array[k] = Float(p.y); k += 1; a.array[k] = Float(p.z); k += 1
            k = aprLine(a, k); if k > 3 { RL.visible = true; RL.geometry.setDrawRange(0, k / 3); a.needsUpdate = true }
        }
    }
    setInterval({ fpTick() }, 250)
}
