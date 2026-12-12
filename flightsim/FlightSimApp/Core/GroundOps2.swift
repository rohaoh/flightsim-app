// 09-loop-groundops-tablet.js (4/?): 지상 조업 -- GPU 전원차, 청소팀(객실 청소·오수), 자동 시동, 승객 창문 조명
import Foundation

final class GpsAs { var t = 0.0, n = 0 }
final class GpsT {
    var ph = -1.0, t = 0.0, hp = 0.0, sn = 0.0, rt = 0.0, h0: Double? = nil, p3 = 0.0, back = 0.0, el = 0.0, fee = 0.0, nt = 0.0
    var pl: GroundPlan! = nil, rp = V3(), ol = V3()
    var `as`: GpsAs? = nil
}
var GPS = GpsT()
final class ClnLv { var sp: V3, s0: V3, c0: V3, rp: V3; init(sp: V3, s0: V3, c0: V3, rp: V3) { self.sp = sp; self.s0 = s0; self.c0 = c0; self.rp = rp } }
final class ClnSt { var sp: V3, s0: V3, c0: V3; init(sp: V3, s0: V3, c0: V3) { self.sp = sp; self.s0 = s0; self.c0 = c0 } }
final class ClnT {
    var ph = -1.0, t = 0.0, hp = 0.0, el = 0.0, D = 0.0, fee = 0.0, ch = 0.0, k1 = 0.0, k2 = 0.0, k3 = 0.0, w0 = 0.0, t0 = 0.0, a0 = 0.0, sn = 0.0, nt = 0.0
    var pl: GroundPlan! = nil, dr = V3(), lv: ClnLv? = nil, st: ClnSt? = nil, dp: V3? = nil, vp: V3? = nil
}
var CLN = ClnT()
var svcStart: ((Double, Int) -> Void)? = nil
var svcReset: (() -> Void)? = nil
var svxClear: (() -> Void)? = nil
var inspOff: (() -> Void)? = nil

final class GcrT { var w: PersonGroup, s: Group; init(_ w: PersonGroup, _ s: Group) { self.w = w; self.s = s } }
var GCR: GcrT? = nil
func gpuCrew() -> GcrT { if let g = GCR { return g }; GCR = GcrT(mkPerson(["vest": 0xff7a00]), mkStep()); return GCR! }
func gpuClear() {
    ACD.gpu = 0; if let g = GCR { g.w.visible = false; g.s.visible = false }; GPS.ph = -1; GPS.as = nil; GVG.visible = false; GHS.visible = false; GPL.visible = false
}
func clClear() {
    CLN.ph = -1; STG.visible = false; ACD.clean = 0; CVG.visible = false; LVG.visible = false; LHS.visible = false; LNZ.visible = false; ACD.waste = 0; WK.forEach { $0.visible = false }
}
func svcClear() { gpuClear(); clClear(); chOff(); svxClear?() }
func core09_initSvcHooks() {
    svcReset = {
        inspOff?(); gpuClear(); clClear(); chOff(); CABIN.max = 0; WMAXU.value = 0.0; TK.w = 0.12; TK.t = 0.1; TK.wa = 0.85; foClear(); svxClear?()
    }
    // --- 청소팀 ---
    svcStart = { pn, ti in
        if st == nil || st.gate == nil || !(pn > 0) { return }
        let k = ts(), g = gp0(), big = apD(ti).big ? 1.0 : 0.0
        TK.w = Swift.min(1, TK.w + pn / 180 * 0.8); TK.t = Swift.min(1, TK.t + pn / 180 * 0.9); TK.wa = Swift.max(0, TK.wa - pn / 180 * 0.7)
        let c = ClnT(); c.ph = 0; c.t = -3; c.hp = 0; c.pl = plan(-g.ng * 1.35, 7.2 * k + 1.2); c.dr = V3(0, 0, 0); c.el = gnd(); c.D = Swift.max(9, Swift.min(18, 8 + pn / 20)); c.fee = CFG.free ? 0 : jsRound(pn * 2.2 + (big != 0 ? 380 : 160)); c.ch = 0; c.k1 = 0; c.k2 = 0; c.k3 = 0; c.w0 = TK.w; c.t0 = TK.t; c.a0 = TK.wa
        CLN = c
        if let n = stnNear("cater", CLN.pl.sp) { CLN.pl.s0 = V3(n.x, 0, n.z); CLN.pl.s1 = CLN.pl.s0 }
    }
}
// --- GPU 호출 ---
func gpuCall() {
    if st == nil || st.dead || st.air || st.ej { return }
    if GPS.ph >= 0 { toast(GPS.ph == 2 ? "GPU 전원 공급 중 — 분리는 \"모든 연결 해제\" 버튼" : "GPU 트럭이 이미 작업 중이에요", "w"); return }
    if st.pb != nil { toast("푸시백 중에는 부를 수 없어요", "w"); return }
    let p = P.position, z = st.gate != nil ? nil : FZ.first { hypot(p.x - $0.x, p.z - $0.z, 0) < $0.r }
    if st.gate == nil && !(z != nil && st.v.length() < 6) { toast("게이트 정지선 안이나 연료 구역에서만 GPU 트럭을 부를 수 있어요", "w"); return }
    let i = st.gate != nil ? st.gate!.i : z!.i, k = ts(), g = gp0(), pl = plan(g.ng * 1.5, -(2.6 * k + 0.6)), fee = CFG.free ? 0.0 : (apD(i).big ? 150.0 : 80.0)
    let R = pl.R, F = pl.F; pl.s0 = pl.sp.clone().addScaledVector(R, -18).addScaledVector(F, 6); pl.c0 = pl.sp.clone().addScaledVector(F, 8); pl.s1 = pl.s0; pl.c1 = pl.c0
    if let n = stnNear("gpu", pl.sp) { pl.s0 = V3(n.x, 0, n.z); pl.s1 = pl.s0 }
    let gs = GpsT(); gs.ph = 0; gs.t = 0; gs.hp = 0; gs.sn = 0; gs.rt = 0; gs.h0 = nil; gs.p3 = 0; gs.back = 0; gs.el = gnd(); gs.pl = pl; gs.fee = fee; gs.rp = acWorld((AC_GP.z0 + AC_GP.z1) / 2, (AC_GP.a0 + AC_GP.a1) / 2, 0.05); gs.ol = V3(0, 1.35, 2.1); GPS = gs
    if fee != 0 { MONEY -= fee; LED.svc += fee; sv() }; toast("GPU 트럭 호출" + (fee != 0 ? " · 호출비 -$" + toLocale(fee) : " · 무료"), "g")
}
func gpuHose(_ dt: Double) {
    let g = GPS
    if !(g.ph >= 1 && g.ph <= 3) || !GVG.visible { GHS.visible = false; GPL.visible = false; ACD.gpu = 0; if let c = GCR { c.w.visible = false; c.s.visible = false }; return }
    GVG.updateMatrixWorld(true); let A = GVG.localToWorld(V3().copy(g.ol)), B = acWorld((AC_GP.z0 + AC_GP.z1) / 2, (AC_GP.a0 + AC_GP.a1) / 2, 0.05), out = V3(A.x - B.x, 0, A.z - B.z).normalize(), c = gpuCrew(); var rest = 0.0
    if g.ph == 2 { g.rt = g.rt + dt; rest = g.rt / 4 } else if g.ph == 3 && g.back > 0 { rest = g.back / 3 }
    ACD.gpu = g.hp > 0.001 || g.ph == 1 ? 1 : 0; crewLink(c.w, GHS, GPL, c.s, A, B, g.el, g.hp, rest, 0.055, out); if g.hp <= 0.001 { c.w.visible = g.ph == 1 }
}
func gpuTick(_ dt: Double) {
    let g = GPS; if g.ph < 0 { return }; g.t += dt; if st.gate == nil && g.ph <= 3 { st.v.x = 0; st.v.z = 0 }
    if g.ph == 0 {
        let a = Swift.min(1, g.t / drvT(g.pl)), e = a * a * (3 - 2 * a); foBez(FV1, g.pl.s0, g.pl.c0, g.pl.sp, e); GVG.visible = true; GVG.position.set(FV1.x, g.el, FV1.z); steer(GVG, dt, 3, g.sn == 0); g.sn = 1
        if vehGuard(GVG, dt) { g.t -= dt } else if a >= 1 { g.ph = 1; g.t = 0 }
    } else if g.ph == 1 {
        g.hp = Swift.min(1, g.t / 9); if g.t >= 9 { g.ph = 2; g.t = 0; toast("GPU 연결 — 외부전원 공급 중 · APU 없이도 전력 유지", "g") }
    } else if g.ph == 2 {
        g.hp = 1; if st.thr > 0.3 { g.nt = g.nt - dt; if g.nt < 0 { g.nt = 4; toast("GPU가 연결돼 있어요 — \"모든 연결 해제\"를 먼저 누르세요", "w") } }
    } else if g.ph == 3 {
        if g.h0 == nil { g.h0 = g.hp; g.back = g.hp >= 1 ? 3 * cl({ let v = g.rt / 4; return v.isNaN ? 0 : v }(), 0, 1) : 0 }
        if g.back > 0 { g.back = Swift.max(0, g.back - dt) } else { g.p3 = g.p3 + dt }
        g.hp = Swift.max(0, g.h0! - g.p3 / 7); if g.hp <= 0 { g.ph = 4; g.t = 0; g.hp = 0; toast("GPU 분리 완료", "g") }
    } else {
        let a = Swift.min(1, g.t / drvT(g.pl)), e = a * a * (3 - 2 * a); foBez(FV1, g.pl.sp, g.pl.c1, g.pl.s1, e); GVG.position.set(FV1.x, g.el, FV1.z); steer(GVG, dt, 2.4, false)
        if vehGuard(GVG, dt) { g.t -= dt } else if a >= 1 { gpuClear(); return }
    }
    gpuHose(dt)
}
func clTick(_ dt: Double) {
    let c = CLN; if c.ph < 0 { return }; c.t += dt
    if c.t < 0 { return }
    if c.ch == 0 { c.ch = 1; MONEY -= c.fee; LED.svc += c.fee; sv(); toast("청소팀 투입 · " + (c.fee != 0 ? "청소비 -$" + toLocale(c.fee) : "무료") + " (잔액 $" + toLocale(MONEY) + ")", "g") }
    let g = gp0(), k = ts()
    if c.lv == nil {
        let R = V3(1, 0, 0).applyQuaternion(P.quaternion), F = V3(0, 0, -1).applyQuaternion(P.quaternion); R.y = 0; F.y = 0; R.normalize(); F.normalize()
        let pt = acWorld(AC_WS.z, AC_WS.a, 0.03), sp = V3(pt.x - R.x * 3.6 * k - F.x * 3.2 * k, 0, pt.z - R.z * 3.6 * k - F.z * 3.2 * k)
        let lv = ClnLv(sp: sp, s0: sp.clone().addScaledVector(F, -34).addScaledVector(R, -10), c0: sp.clone().addScaledVector(F, -14), rp: pt); c.lv = lv
        if let n = stnNear("fuel", sp) { lv.s0 = V3(n.x, 0, n.z) }
        do {
            let dr = acWorld((AC_CL.z0 + AC_CL.z1) / 2, AC_CL.a0, 0.04), Hh = Swift.max(2.4, (dr.y - c.el) / k), ssp = V3(dr.x + R.x * 1.9 * k, 0, dr.z + R.z * 1.9 * k), n2 = stnNear("train", ssp)
            c.st = ClnSt(sp: ssp, s0: n2 != nil ? V3(n2!.x, 0, n2!.z) : ssp.clone().addScaledVector(R, 20).addScaledVector(F, -16), c0: ssp.clone().addScaledVector(R, 12)); STG.scale.set(k, k * cl(Hh / 3.4, 0.6, 1.8), k); STG.userData["fb"] = nil
        }
        LVG.scale.setScalar(k); CVG.scale.setScalar(k)
    }
    let lv = c.lv!, cst = c.st!
    func lvd(_ e: Double, _ rv: Bool) {
        foBez(FV1, lv.s0, lv.c0, lv.sp, e); LVG.visible = true; LVG.position.set(FV1.x, c.el, FV1.z); LVG.rotation.y = atan2(-FTX, -FTZ) + (rv ? Double.pi : 0)
        foBez(FV1, cst.s0, cst.c0, cst.sp, e); STG.visible = true; STG.position.set(FV1.x, c.el, FV1.z); STG.rotation.y = atan2(-FTX, -FTZ) + (rv ? Double.pi : 0)
    }
    if c.dp == nil { let R = c.pl.R, F = c.pl.F; c.dp = V3(P.position.x + R.x * 2.6 * k + F.x * -g.ng * 1.1, c.el, P.position.z + R.z * 2.6 * k + F.z * -g.ng * 1.1); c.vp = V3(c.pl.sp.x - R.x * 1.6, c.el, c.pl.sp.z - R.z * 1.6) }
    func walk(_ a: Double, _ fw: Bool) {
        STG.updateMatrixWorld(true)
        let P_ = [c.vp!.clone().setY(c.el), STG.localToWorld(V3(0, 0.25, 6.8)), STG.localToWorld(V3(0, 3.4, -0.6)), STG.localToWorld(V3(0, 3.4, -2.0))], Ls = [0, 1, 2].map { P_[$0].distanceTo(P_[$0 + 1]) }, T = Ls[0] + Ls[1] + Ls[2]
        WK.enumerated().forEach { (i, w) in
            let u = Swift.max(0, Swift.min(1, a * 1.2 - Double(i) * 0.12)), e = fw ? u : 1 - u; var d = e * T, j = 0
            while j < 2 && d > Ls[j] { d -= Ls[j]; j += 1 }
            let f = Ls[j] != 0 ? d / Ls[j] : 0, A = P_[j], B = P_[j + 1], o = (Double(i) - 1) * 0.25
            w.position.set(A.x + (B.x - A.x) * f + c.pl.F.x * o, A.y + (B.y - A.y) * f, A.z + (B.z - A.z) * f + c.pl.F.z * o); w.visible = true; let s = fw ? 1.0 : -1.0; face(w, (B.x - A.x) * s, (B.z - A.z) * s)
        }
    }
    if c.ph == 0 {
        let a = Swift.min(1, c.t / Swift.max(6, drvT(c.pl), drvT(lv.s0, lv.sp))), e = a * a * (3 - 2 * a); lvd(e, false); foBez(FV1, c.pl.s0, c.pl.c0, c.pl.sp, e); CVG.visible = true; CVG.position.set(FV1.x, c.el, FV1.z); steer(CVG, dt, 3, c.sn == 0); c.sn = 1
        let h1 = vehGuard(CVG, dt), h2 = vehGuard(LVG, dt); if h1 || h2 { c.t -= dt } else if a >= 1 { c.ph = 1; c.t = 0 }
    } else if c.ph == 1 {
        ACD.clean = 1; walk(Swift.min(1, c.t / 6), true); if c.t >= 6 { c.ph = 2; c.t = 0; WK.forEach { $0.visible = false } }
    } else if c.ph == 2 {
        ACD.clean = 1; let q = Swift.min(1, c.t / c.D)
        if q > 0.2 && c.k1 == 0 { c.k1 = 1; toast("객실 청소 · 쓰레기 수거 중", "g") }
        if q > 0.5 && c.k2 == 0 { c.k2 = 1; toast("오물통(화장실 탱크) 비우는 중", "g") }
        if q > 0.75 && c.k3 == 0 { c.k3 = 1; toast("급수 · 물품 보충 중", "g") }
        ACD.waste = q > 0.25 && q < 0.88 ? 1 : 0; c.hp = cl(Swift.min((q - 0.34) / 0.12, (0.84 - q) / 0.1), 0, 1)
        TK.t = c.t0 * (1 - Swift.min(1, q / 0.5)); TK.w = c.w0 * (1 - Swift.max(0, Swift.min(1, (q - 0.3) / 0.4))); TK.wa = c.a0 + (1 - c.a0) * Swift.max(0, Swift.min(1, (q - 0.6) / 0.4))
        if q >= 1 { TK.t = 0; TK.w = 0; TK.wa = 1; CABIN.max = 1; c.ph = 3; c.t = 0; c.hp = 0; ACD.waste = 0; toast("청소 완료 · 오물통 비움 · 창문 전부 개방 · 객실 조명 균일", "g") }
    } else if c.ph == 3 {
        ACD.clean = 1; walk(Swift.min(1, c.t / 6), false); if c.t >= 6 { c.ph = 5; c.t = 0; WK.forEach { $0.visible = false }; toast("청소팀 대기 중 — \"모든 연결 해제\"를 누르면 철수", "g") }
    } else if c.ph == 5 {
        if st.thr > 0.3 { c.nt = c.nt - dt; if c.nt < 0 { c.nt = 4; toast("청소 차량이 대기 중이에요 — \"모든 연결 해제\"를 먼저 누르세요", "w") } }
    } else {
        let a = Swift.min(1, c.t / Swift.max(6, drvT(c.pl), drvT(lv.s0, lv.sp))), e = a * a * (3 - 2 * a); lvd(1 - e, true); foBez(FV1, c.pl.sp, c.pl.c1, c.pl.s1, e); CVG.position.set(FV1.x, c.el, FV1.z); steer(CVG, dt, 2.4, false)
        let h1 = vehGuard(CVG, dt), h2 = vehGuard(LVG, dt); if h1 || h2 { c.t -= dt } else if a >= 1 { clClear(); return }
    }
    if c.ph == 2 && c.hp > 0.01 {
        LVG.updateMatrixWorld(true); let A = LVG.localToWorld(V3(1.02, 1.3, 2.25)), B = lv.rp, h = c.hp * c.hp * (3 - 2 * c.hp), E = A.clone().lerp(B, h), M1 = A.clone().lerp(E, 0.3), M2 = A.clone().lerp(E, 0.7); M1.y = c.el + 0.25; M2.y = c.el + 0.4 * (1 - h) + 0.5
        LHS.geometry.dispose(); LHS.geometry = TubeGeometry(CatmullRomCurve3([A, M1, M2, V3(E.x, E.y - 0.55, E.z), V3(E.x, E.y - 0.2, E.z)]), 36, 0.085, 8, false); LHS.visible = true; LNZ.visible = true; LNZ.position.copy(E)
    } else { LHS.visible = false; LNZ.visible = false }
}
// --- GPU 연결 시 외부 시점 자동 시동 (2번 → 1번) ---
func extStart(_ dt: Double) {
    if cm == 1 || st.air || st.dead || FO != nil { st.asT = 1; return }
    let thr = st.thr > 0.1, park = st.gate != nil && st.pb == nil && !thr
    if let pb = st.pb, pb.ph < 2 { st.asT = 1; return }
    let cand = park ? [1] : [1, 0]
    let i = cand.first { i in st.cut[i] != 0 && ew(i) != 0 && st.edead[i] == 0 && !(st.fire[i] > 0) && !(st.hnd != nil && st.hnd![i] != 0) && (thr || !(st.man != nil && st.man![i] != 0)) }
    if i == nil || (st.fsys && st.fuel <= 0) { st.asT = 1; return }
    st.asT = (st.asT ?? 1) - dt; if st.asT! <= 0 { APU.b1 = 1; APU.b2 = 1; engSet(i!, true); st.asT = 6 }
}
func autoStart(_ dt: Double) {
    if GPS.ph != 2 || cm == 1 || st.air || st.pb != nil { return }
    if GPS.as == nil { GPS.as = GpsAs() }; let a = GPS.as!; if a.n >= 3 { return }
    if a.n == 0 { APU.b1 = 1; APU.b2 = 1; if FO != nil { return }; a.n = 1; a.t = 0; toast("GPU 전원 확인 — 자동 시동 시작", "g") }
    a.t += dt
    if a.n == 1 && a.t > 2 { a.n = 2; a.t = 0; if st.cut[1] != 0 && ew(1) != 0 && st.edead[1] == 0 && !(st.man != nil && st.man![1] != 0) && !(st.hnd != nil && st.hnd![1] != 0) { engSet(1, true) } }
    else if a.n == 2 { a.n = 3 }
}
func paxWin(_ dt: Double) {
    let bd = !st.dead && !st.air && st.gate != nil && st.pax == 0 && st.bd > 0, hold = !st.dead && !st.air && st.gate != nil && st.pax != 0 && st.pb == nil && st.paxW > 0
    if bd { CABIN.max = 0; st.paxW = 1; PXN.value = Swift.min(1, st.bd * 1.15 + 0.08) }
    else if st.paxW != 0 && (st.air || st.pb != nil || st.gate == nil || st.pax == 0) { st.paxW = 0 }
    else if hold { st.paxH = st.paxH + dt; if st.paxH > 20 { st.paxW = 0 } }
    if bd { st.paxH = 0 }
    let tg = (bd || (st.paxW != 0 && st.pax != 0)) ? 1.0 : 0.0
    PXB.value = jsD(PXB.value) + cl(tg - jsD(PXB.value), -dt * 0.3, dt * 0.8); PXE.value = elec() ? 1.0 : 0.0
}
var ASYS = LS.get("sim_asys") == "0" ? 0 : 1
