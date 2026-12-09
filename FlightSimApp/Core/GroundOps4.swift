// 09-loop-groundops-tablet.js (6/?): 케이터링 · 수하물 정식 서비스 (실제 문 위치에 맞춰 접속)
import Foundation

final class SvxPl { var sp: V3, s0: V3, c0: V3; init(_ sp: V3, _ s0: V3, _ c0: V3) { self.sp = sp; self.s0 = s0; self.c0 = c0 } }
final class SvcQ {
    var ph = -1, u = 0.0, t = 0.0, fee = 0.0, el = 0.0, sill = 0.0, D = 0.0, sn = 0.0, m = 0, k = 1.0, dur = 0.0, w = 0.0, nt = 0.0
    var fl = false, ld = false, re = false
    var R = V3(), F = V3(), pl: SvxPl! = nil, tr: SvxPl? = nil, G: Group? = nil
}
final class SVXT { var cat = SvcQ(), bag = SvcQ() }
var SVX: SVXT? = nil

let CTG = Group(), CTL = Group(), BGG = Group(), BTR = Group(), BELT = Group(), SCS = Group()
var LG: [Group] = [], svxHyd: [Mesh] = [], svxRl: [Mesh] = [], svxEnds: [Mesh] = [], svxPist: [Mesh] = [], svxStack: [Group] = [], svxBm = Group()
var HW: PersonGroup! = nil, CW: [PersonGroup] = []
var bagBooked: (() -> Void)? = nil
var svxHideTrain: (() -> Void)? = nil
var catCall: (() -> Void)? = nil
var bagCall: (() -> Void)? = nil

func svxLift(_ h: Double) {
    CTL.position.y = h; let y0 = 0.92, y1 = 2.5 + h, dy = y1 - y0, L = 3.6, dz = sqrt(Swift.max(0.1, L * L - dy * dy)); _ = dz
    for o in SCS.children { if let d = o.userData["d"] as? Double { o.position.y = (y0 + y1) / 2; o.scale.z = L; o.rotation.x = d * atan2(dy, dz) } }
    for o in svxHyd { o.position.y = (y0 + y1) / 2; o.scale.y = dy }
}
func svxSetBelt(_ rise: Double, _ len: Double) -> Double {
    let dy = 0.12 + (rise - 0.12) * 1, L = hypot(6.8, dy, 0); BELT.rotation.x = atan2(dy, 6.8); svxBm.scale.z = L; svxEnds[0].position.z = 0; svxEnds[1].position.z = -L
    let t = SVX!.bag.ph == 1 ? performanceNow() * 0.0004 : 0
    svxRl.enumerated().forEach { (i, r) in r.position.z = -L * jsMod(Double(i) / 22 + t, 1) }
    for p in svxPist { let top = 1.05 + dy * (4.2 / 6.8) - 0.18, h = Swift.max(0.15, top - 0.75); p.position.y = 0.75 + h / 2; p.scale.y = h }
    return L
}
func svxSm(_ x: Double) -> Double { return x * x * (3 - 2 * x) }
func svxTc(_ s: SvcQ, _ m: Int, _ msg: String) { if s.m & m == 0 { s.m |= m; toast(msg, "g") } }
func svxDrive(_ G: Object3D, _ pl: SvxPl, _ el: Double, _ e: Double, _ rv: Bool = false) {
    foBez(FV1, pl.s0, pl.c0, pl.sp, e); G.visible = true; G.position.set(FV1.x, el, FV1.z); G.rotation.y = atan2(-FTX, -FTZ) + (rv ? Double.pi : 0)
}
func svxCall(_ s: SvcQ, _ name: String, _ kind: String, _ base: Double, _ bigB: Double, _ per: Double, _ Dn: Double) {
    if st == nil || st.dead || st.air || st.ej { return }
    if s.ph >= 0 { toast(name + "가 이미 작업 중이에요", "w"); return }
    if st.pb != nil { toast("푸시백 중에는 부를 수 없어요", "w"); return }
    let p = P.position, z = st.gate != nil ? nil : FZ.first { hypot(p.x - $0.x, p.z - $0.z, 0) < $0.r }
    if st.gate == nil && !(z != nil && st.v.length() < 6) { toast("게이트 정지선 안이나 연료 구역에서만 " + name + "를 부를 수 있어요", "w"); return }
    let k = ts(), big = apD(st.gate != nil ? st.gate!.i : z!.i).big ? 1.0 : 0.0, pax = st.pax, fee = CFG.free ? 0.0 : jsRound((big != 0 ? bigB : base) + pax * per), el = gnd()
    let R = V3(1, 0, 0).applyQuaternion(P.quaternion), F = V3(0, 0, -1).applyQuaternion(P.quaternion); R.y = 0; F.y = 0; R.normalize(); F.normalize()
    let d = kind == "cat" ? AC_CT : AC_CG, door = acWorld((d.z0 + d.z1) / 2, d.a1, 0.04), tip = kind == "cat" ? 4.68 : 3.6
    // 문 바깥쪽에서 동체를 향해 직각으로 접근
    let sp = V3(door.x - R.x * tip * k, 0, door.z - R.z * tip * k)
    if kind == "cat" { let mx = acWorld((d.z0 + d.z1) / 2, 1.5708, 0.04), off = (mx.x - door.x) * R.x + (mx.z - door.z) * R.z; sp.addScaledVector(R, Swift.min(0, off)) }
    var s0 = sp.clone().addScaledVector(R, -20).addScaledVector(F, -16); let _n = stnNear(kind == "cat" ? "cater" : "depot", sp); if let n = _n { s0 = V3(n.x, 0, n.z) }; let c0 = sp.clone().addScaledVector(R, -13)
    s.ph = 0; s.t = 0; s.u = 0; s.fee = fee; s.el = el; s.sill = (door.y - el) / k; s.D = Swift.max(12, Swift.min(24, Dn + pax / 18)); s.sn = 0; s.m = 0; s.k = k; s.R = R; s.F = F; s.pl = SvxPl(sp, s0, c0); s.dur = Swift.max(7, hypot(s0.x - sp.x, s0.z - sp.z, 0) / 9); s.fl = kind == "bag" && CFG.free; s.ld = false; s.re = false; s.w = 0
    s.G!.scale.setScalar(k)
    if kind == "bag" {
        let tail = sp.clone().addScaledVector(R, -3.2 * k), o = tail.clone().addScaledVector(R, -3.6 * k).addScaledVector(F, -2.7 * k)
        s.tr = SvxPl(o, _n != nil ? s0.clone().addScaledVector(F, -9) : o.clone().addScaledVector(F, -34).addScaledVector(R, -9), o.clone().addScaledVector(F, -15)); BTR.scale.setScalar(k)
    }
    if fee != 0 { MONEY -= fee; LED.svc += fee; sv() }
    toast(name + " 호출" + (fee != 0 ? " · 서비스비 -$" + toLocale(fee) + (pax != 0 ? " (승객 " + jsNumberString(pax) + "명 기준)" : "") : " · 무료") + " (잔액 $" + toLocale(MONEY) + ")", "g")
}
func svxTick1(_ s: SvcQ, _ dt: Double, _ kind: String, _ work: (SvcQ, Double) -> Void) {
    let ak = kind == "cat" ? "cater" : "cargo"; if s.ph < 0 { return }; s.t += dt; if st.gate == nil && s.ph != 2 { st.v.x = 0; st.v.z = 0 }
    if s.ph == 0 {
        let a = Swift.min(1, s.t / s.dur); svxDrive(s.G!, s.pl, s.el, svxSm(a)); var h = vehGuard(s.G!, dt)
        if kind == "bag" { svxDrive(BTR, s.tr!, s.el, svxSm(a)); h = vehGuard(BTR, dt) || h }
        if h { s.t -= dt } else if a >= 1 { s.ph = 1; s.t = 0; s.w = s.ld ? s.D * 0.5 : 0 }
    } else if s.ph == 1 {
        ACD[ak] = 1; if s.t > 2 { s.u = Swift.min(1, s.u + dt / 2.5) }
        if s.u >= 1 && s.fl { s.ph = 3; s.t = 0; s.nt = 0; toast("자유 비행 · 수하물 차량은 연결만 해 둬요 (하역·탑재 생략) — 예약하면 집하장에서 짐을 싣고 와요", "g") }
        else if s.u >= 1 { s.w = s.w + dt; let q = Swift.min(1, s.w / s.D); work(s, q); if q >= 1 { s.ph = 3; s.t = 0; s.nt = 0 } }
    } else if s.ph == 3 {
        ACD[ak] = 1; if st.thr > 0.3 { s.nt = s.nt - dt; if s.nt < 0 { s.nt = 4; toast((kind == "cat" ? "케이터링 트럭" : "수하물 차량") + "이 연결돼 있어요 — \"모든 연결 해제\"를 먼저 누르세요", "w") } }
    } else if s.ph == 4 {
        ACD[ak] = 0; if s.t > 12 { s.ph = 0; s.t = 0; s.sn = 0; s.ld = true; toast("수하물 적재 완료 — 항공기로 되돌아가요", "g") }
    } else {
        if s.u > 0 { s.u = Swift.max(0, s.u - dt / 2.5); s.t = 0 }
        else {
            ACD[ak] = 0; let t2 = s.t - 2, a = cl(t2 / s.dur, 0, 1); var h = false
            if t2 > 0 { svxDrive(s.G!, s.pl, s.el, 1 - svxSm(a), true); h = vehGuard(s.G!, dt); if kind == "bag" { svxDrive(BTR, s.tr!, s.el, 1 - svxSm(a), true); h = vehGuard(BTR, dt) || h } }
            if h { s.t -= dt }
            else if a >= 1 {
                if s.re { s.re = false; s.ph = 4; s.t = 0; s.w = 0; s.m = 0; toast("수하물 집하장 도착 — 짐을 싣는 중", "g") }
                else { s.ph = -1; s.w = 0; s.G!.visible = false; if kind == "bag" { BTR.visible = false } }
            }
        }
    }
    if s.ph == 0 { s.w = 0 }
}
func svxCatWork(_ q: Double) {
    CTG.updateMatrixWorld(true)
    let mv = CTL.userData["mv"] as! [[Object3D]]
    mv.enumerated().forEach { (i, g) in
        let w = CW[i], lane = i != 0 ? 0.55 : -0.55, t0 = 0.06 + Double(i) * 0.07, E = 0.22, Dw = 0.3, X = 0.26, t = q - t0, ZP0 = -1.35, ZP1 = -5.45
        var zp = ZP0, turn = 0.0, ex = 0.0
        if t >= 0 && t < E { zp = ZP0 + (ZP1 - ZP0) * svxSm(t / E) } else if t >= E && t < E + Dw { zp = ZP1; turn = 0 }
        else if t >= E + Dw && t < E + Dw + X {
            let u2 = (t - E - Dw) / X, tt = 0.28; ex = 1
            if u2 < tt { zp = -5.1; turn = svxSm(u2 / tt) } else { zp = -5.1 + (ZP0 + 5.1) * svxSm((u2 - tt) / (1 - tt)); turn = 1 }
        } else if t >= E + Dw + X { turn = 1; ex = 1 }
        let inside = t >= E && t < E + Dw, zc = zp - 0.95
        func ln(_ z: Double) -> Double { return lane * (1 - svxSm(cl((-z - 3.3) / 1, 0, 1))) }
        let xc = ln(zc), xp = ln(zp), cv = !inside && zc > -4.78
        g.forEach { o in
            if o.userData["z0"] == nil { o.userData["z0"] = o.position.z; o.userData["x0"] = o.position.x }
            o.position.z = (o.userData["z0"] as! Double) + (zc + 1.75); o.position.x = (o.userData["x0"] as! Double) + (xc - lane); o.visible = cv
        }
        if q >= 0.99 { w.visible = false; return }
        if zp < -5.15 || inside { w.visible = false; return }
        w.position.copy(CTG.localToWorld(V3(xp, 2.64 + CTL.position.y, zp))); let ang = Double.pi * (ex != 0 ? turn : 0), d = V3(sin(ang), 0, -cos(ang)).transformDirection(CTG.matrixWorld); face(w, d.x, d.z); w.p.reach = ex != 0 ? 0.15 : 0.5; w.visible = true
    }
}
func svxTickAll(_ dt: Double) {
    let SV = SVX!, c = SV.cat, b = SV.bag; CW.forEach { $0.visible = false }; HW.visible = false
    svxTick1(c, dt, "cat") { s, q in
        svxCatWork(q)
        if q > 0.1 { svxTc(s, 1, "후방 문 개방 · 기내식 카트 교체 중") }; if q > 0.55 { svxTc(s, 2, "음료 · 간식 · 식자재 보충 중") }; if q > 0.9 { svxTc(s, 4, "케이터링 완료 · 연결 유지 — \"모든 연결 해제\"로 철수") }
    }
    if c.ph >= 0 { svxLift((c.sill - 2.64) * svxSm(c.u)) }
    svxTick1(b, dt, "bag") { s, q in
        if q > 0.05 && q < 0.5 { svxTc(s, 1, "수하물 하역 — 비행기 짐을 내려 차량에 실어요") }; if q > 0.52 { svxTc(s, 2, "수하물 탑재 — 차량의 짐을 비행기에 실어요") }; if q > 0.97 { svxTc(s, 4, "수하물 작업 완료 · 연결 유지 — \"모든 연결 해제\"로 철수") }
    }
    if b.ph >= 0 {
        let rise = b.sill - 1.05 - 0.06, L = svxSetBelt(0.12 + (rise - 0.12) * svxSm(b.u), 0), w = b.w, q = Swift.min(1, w / b.D), on = b.ph == 1 && b.u >= 1, load = q > 0.5, ang = BELT.rotation.x
        LG.enumerated().forEach { (i, o) in
            let u = jsMod(w * 0.2 + Double(i) / 7, 1), f = load ? u : 1 - u; o.visible = on && q < 0.99; o.position.set(0, 1.12 + sin(ang) * L * f, 3.2 - cos(ang) * L * f); o.rotation.x = ang; o.scale.setScalar(f > 0.96 ? Swift.max(0.05, (1 - f) * 25) : 1)
        }
        if on && q < 0.99 {
            BGG.updateMatrixWorld(true); HW.position.copy(BELT.localToWorld(V3(0, 0.05, -L - 0.7))); let d = V3(0, 0, -1).transformDirection(BELT.matrixWorld); face(HW, d.x, d.z); HW.p.reach = 0.3 + 0.3 * pow(sin(w * 2.2), 2); HW.p.work = 1; HW.visible = true
        }
        let n = Double(svxStack.count), have: Double = b.ph == 0 ? n : b.ph == 1 ? (load ? jsRound(n * (1 - (q - 0.5) * 2)) : jsRound(n * q * 2)) : (b.m & 4 != 0 ? 0 : n)
        svxStack.enumerated().forEach { (i, o) in o.visible = Double(i) < (b.ph == 0 ? n * 0.6 : b.ph == 1 && !load ? n * 0.6 + n * 0.4 * q * 2 : have) }
    }
    VK.roll(CTG); VK.roll(BGG); VK.roll(BTR)
}
func core09_initSvx() {
    let V = VK, pn = V.paint
    @discardableResult func B(_ p: Object3D, _ w: Double, _ h: Double, _ d: Double, _ m: Material, _ x: Double, _ y: Double, _ z: Double) -> Mesh { return V.box(p, w, h, d, m, x, y, z) }
    @discardableResult func C(_ p: Object3D, _ r: Double, _ l: Double, _ m: Material, _ x: Double, _ y: Double, _ z: Double, _ ax: String? = nil, _ n: Int? = nil) -> Mesh { return V.cyl(p, r, l, m, x, y, z, ax, n) }
    SVX = SVXT()
    // 케이터링 하이로더: 앞(-Z)=동체 쪽, 운전실 위로 접속 플랫폼
    V.chassis(CTG, 2.4, -3.2, 3.8, 0.78); V.cab(CTG, 2.3, -3.7, -1.9, 0.95, 1.4, 0xf1f5f9)
    for z in [-2.8, 1.7, 2.95] { for x in [-1.08, 1.08] { V.wheel(CTG, x, z, 0.48, 0.34) } }
    for x in [-1.25, 1.25] { for z in [-1.4, 0.4] { B(CTG, 0.5, 0.1, 0.14, V.dk, x * 1.1, 0.72, z); C(CTG, 0.06, 0.62, V.chr, x * 1.28, 0.36, z); C(CTG, 0.2, 0.07, V.dk, x * 1.28, 0.05, z) } }
    do {
        let bz = 1.2, L = 4.9
        B(CTL, 2.45, 2.15, L, pn(0xe9edf0), 0, 3.68, bz); B(CTL, 2.52, 0.16, L + 0.06, V.dk, 0, 2.56, bz); B(CTL, 2.5, 0.08, L + 0.04, V.chr, 0, 4.78, bz)
        for s in [-1.0, 1.0] {
            var z = -1.1; while z <= 3.6 { B(CTL, 0.02, 2.05, 0.03, V.chr, s * 1.232, 3.68, z); z += 0.52 }
            B(CTL, 0.02, 0.36, L, pn(0x1d4ed8), s * 1.24, 3.1, bz)
            for z in [-1.15, 3.55] { for y in [2.75, 4.6] { B(CTL, 0.05, 0.1, 0.16, s < 0 ? V.hl : V.dk, s * 1.245, y, z) } }
        }
        V.sides(CTL, "SKY CATERING", "#1d4ed8", 3.4, 0.8, 1.256, 4.0, bz)
        B(CTL, 1.4, 1.75, 0.03, V.dk, 0, 3.53, -1.27); for i in 0..<9 { B(CTL, 1.36, 0.02, 0.02, V.chr, 0, 2.75 + Double(i) * 0.19, -1.29) }
        // 앞 접속 플랫폼 (z -1.25 → -4.6) + 완충 범퍼 + 난간 + 접이식 차양
        B(CTL, 1.9, 0.12, 3.35, V.chr, 0, 2.58, -2.93); B(CTL, 1.94, 0.12, 0.14, V.hz, 0, 2.52, -4.55); B(CTL, 1.5, 0.1, 0.12, V.rub, 0, 2.6, -4.63)
        for s in [-1.0, 1.0] { V.rail(CTL, [[s * 0.92, -1.3], [s * 0.92, -2.4], [s * 0.92, -3.5], [s * 0.92, -4.45]], 2.64, 1.05); V.rod(CTL, [s * 0.9, 2.5, -4.2], [s * 0.9, 2.2, -1.3], 0.045, V.dk) }
        B(CTL, 2.0, 0.07, 1.2, pn(0x1d4ed8), 0, 4.66, -1.85)
        // 기내식 카트
        func cart(_ x: Double, _ z: Double) {
            let y0 = 2.64; B(CTL, 0.3, 0.84, 0.8, V.chr, x, y0 + 0.52, z); B(CTL, 0.32, 0.05, 0.82, V.dk, x, y0 + 0.1, z)
            for sx in [-1.0, 1.0] { for sz in [-1.0, 1.0] { C(CTL, 0.045, 0.04, V.dk, x + sx * 0.1, y0 + 0.045, z + sz * 0.33, "x", 10) } }
            B(CTL, 0.322, 0.03, 0.82, pn(0x1d4ed8), x, y0 + 0.98, z)
            for s in [-1.0, 1.0] { for yy in [0.38, 0.77] { B(CTL, 0.012, 0.34, 0.74, V.dk, x + s * 0.155, y0 + yy, z) }; for q in [-0.3, 0.3] { B(CTL, 0.02, 0.05, 0.06, V.hl, x + s * 0.158, y0 + 0.58, z + q) } }
            B(CTL, 0.36, 0.03, 0.03, V.chr, x, y0 + 0.92, z + 0.44); for sx in [-1.0, 1.0] { B(CTL, 0.03, 0.2, 0.03, V.chr, x + sx * 0.16, y0 + 0.84, z + 0.44) }
        }
        var mv: [[Object3D]] = []; for x in [-0.55, 0.55] { let n = CTL.children.count; cart(x, -1.75); mv.append(Array(CTL.children[n...])) }; CTL.userData["mv"] = mv
    }
    // 시저 리프트
    for s in [-1.0, 1.0] { for d in [-1.0, 1.0] { let o = B(SCS, 0.09, 0.12, 1, V.chr, s * 0.8, 0, 1.2); o.userData["d"] = d } }
    svxHyd = [-1.0, 1.0].map { s in C(SCS, 0.07, 1, V.chr, s * 0.35, 0, 1.2) }; CTG.add(SCS, CTL)
    svxLift(0)
    // 벨트 로더 (수하물 컨베이어 차량): 앞(-Z) 벨트 끝이 화물칸 문턱에 닿음
    V.chassis(BGG, 1.9, -1.9, 2.5, 0.55); for z in [-1.35, 1.7] { for x in [-0.92, 0.92] { V.wheel(BGG, x, z, 0.39, 0.3) } }
    V.prof(BGG, [[-1.9, 0.66], [2.4, 0.66], [2.4, 0.82], [-1.9, 0.82]], 1.7, pn(0xf59e0b), 0.04)
    do {
        let k = Group(); k.position.x = -1.0; BGG.add(k); V.prof(k, [[0.5, 0.8], [1.9, 0.8], [1.9, 1.25], [0.9, 1.35], [0.5, 1.1]], 0.62, pn(0xf59e0b), 0.06); B(k, 0.45, 0.1, 0.42, V.rub, 0, 1.32, 1.45); B(k, 0.45, 0.5, 0.1, V.rub, 0, 1.6, 1.72)
        let w = C(k, 0.17, 0.035, V.dk, 0, 1.57, 0.95, "z", 20); w.rotation.x = -0.4; V.rail(k, [[-0.3, 0.55], [-0.3, 1.9]], 0.85, 0.5); V.beacon(k, 0, 2.0, 1.75); V.rod(k, [0, 0.8, 1.75], [0, 2.0, 1.75], 0.025, V.dk)
    }
    let bm = svxBm; BELT.add(bm); B(bm, 1.0, 0.1, 1, V.rub, 0, 0, -0.5); B(bm, 1.06, 0.12, 1, V.dk, 0, -0.11, -0.5)
    for s in [-1.0, 1.0] { B(bm, 0.08, 0.2, 1, pn(0xf59e0b), s * 0.58, 0, -0.5); B(bm, 0.02, 0.05, 1, V.chr, s * 0.62, 0.12, -0.5) }
    svxRl = []; for _ in 0..<22 { svxRl.append(B(BELT, 0.96, 0.025, 0.035, V.dk, 0, 0.06, 0)) }
    svxEnds = [0, 1].map { _ in C(BELT, 0.1, 1.04, V.chr, 0, -0.03, 0, "x", 16) }
    BELT.position.set(0, 1.05, 3.2); BGG.add(BELT); svxPist = [-1.0, 1.0].map { s in C(BGG, 0.065, 1, V.chr, s * 0.4, 1, -1) }
    let COL = [0x7c2d12, 0x1e3a8a, 0x374151, 0x9f1239, 0x166534, 0x111827, 0xb45309]
    func bagM(_ i: Int) -> Group {
        let g = Group(), w = 0.62 + Double(i % 3) * 0.08, h = 0.32 + Double(i % 2) * 0.1
        V.prof(g, [[-0.25, 0], [0.25, 0], [0.25, h], [-0.25, h]], w, pn(COL[i % 7]), 0.07); for x in [-w * 0.25, w * 0.25] { B(g, 0.045, h + 0.012, 0.51, V.dk, x, h / 2, 0) }
        _ = V.add(g, TorusGeometry(0.09, 0.018, 6, 14, Double.pi), V.rub, 0, h, 0); B(g, 0.12, 0.01, 0.08, pn(0xf8fafc), 0.12, h + 0.008, 0.12); return g
    }
    for i in 0..<7 { let b = bagM(i); b.visible = false; BGG.add(b); LG.append(b) }
    // 수하물 트랙터 + 돌리 2대 (동체와 나란히)
    V.chassis(BTR, 1.55, -5.6, -3.7, 0.55); V.cab(BTR, 1.5, -5.6, -4.1, 0.72, 1.25, 0xf59e0b); for z in [-5.15, -4.05] { for x in [-0.74, 0.74] { V.wheel(BTR, x, z, 0.35, 0.27) } }
    svxStack = []
    for z in [-1.6] {
        V.chassis(BTR, 1.9, z - 1.7, z + 1.7, 0.55); B(BTR, 2.05, 0.1, 3.55, V.chr, 0, 0.76, z); for dz in [-1.25, 1.25] { for x in [-0.88, 0.88] { V.wheel(BTR, x, z + dz, 0.3, 0.22) } }
        for x in [-0.98, 0.98] { for dz in [-1.72, 0, 1.72] { B(BTR, 0.07, 1.35, 0.07, V.dk, x, 1.45, z + dz) } }; B(BTR, 2.1, 0.07, 3.6, pn(0x334155), 0, 2.15, z); B(BTR, 0.04, 1.25, 3.45, pn(0x475569), 0.98, 1.45, z)
        V.rod(BTR, [0, 0.55, z - 1.72], [0, 0.55, z - 2.35], 0.05, V.dk)
        for i in 0..<9 {
            let b = bagM(i + (z > 0 ? 3 : 0)); b.position.set(i % 2 != 0 ? 0.3 : -0.38, 0.82 + Double(Int(Double(i) / 6)) * 0.44, z - 1.1 + Double((i % 6) >> 1) * 1.1); b.rotation.y = Double(i % 3 - 1) * 0.09 + Double.pi / 2; BTR.add(b); svxStack.append(b)
        }
    }
    CTG.visible = false; BGG.visible = false; BTR.visible = false; S.add(CTG); S.add(BGG); S.add(BTR); VEH.append(CTG); VEH.append(BGG); VEH.append(BTR); SVX!.cat.G = CTG; SVX!.bag.G = BGG
    HW = mkPerson(["vest": 0xf59e0b, "helmet": 0xffffff])
    CW = [0, 1].map { _ in mkPerson(["vest": 0x1d4ed8, "helmet": 0xffffff, "shirt": 0xf1f5f9]) }
    HW.visible = false; CW.forEach { $0.visible = false }
    svxClear = {
        for q in [SVX!.cat, SVX!.bag] { q.ph = -1; q.u = 0; q.fl = false; q.re = false; CW.forEach { $0.visible = false }; HW.visible = false; if let g = q.G { g.visible = false } }
        BTR.visible = false; ACD.cargo = 0; ACD.cater = 0; svxLift(0)
    }
    bagBooked = {
        let s = SVX!.bag
        if s.ph == 3 && s.fl { s.fl = false; s.re = true; s.ph = 2; s.t = 0; s.nt = 0; toast("예약 확인 — 수하물 차량이 연결을 풀고 집하장에서 짐을 싣고 와요", "g") }
    }
    svxHideTrain = { BTR.visible = false }
    catCall = { svxCall(SVX!.cat, "케이터링 트럭", "cat", 140, 300, 9, 13) }
    bagCall = { svxCall(SVX!.bag, "수하물 차량", "bag", 90, 220, 5, 13) }
    svxTick = { dt in svxTickAll(dt) }
    let q = document.getElementById("fsp"), tb = DOM("tb")
    if let q = q {
        let sx = el("small", "", q), b3 = el("button", "", q), b4 = el("button", "", q); b3.textContent = "케이터링 트럭 호출"; b4.textContent = "수하물 차량 호출"
        b3.onclick = { _ in snd.initAudio(); catCall?() }; b4.onclick = { _ in snd.initAudio(); bagCall?() }
        let nm = ["접근 중", "작업 중", "철수 중", "연결 유지", "짐 싣는 중"]
        setInterval({
            if st == nil || !q.classList.contains("o") { return }; let SV = SVX!
            sx.textContent = "케이터링: " + (SV.cat.ph < 0 ? "대기" : nm[SV.cat.ph]) + " · 수하물: " + (SV.bag.ph < 0 ? "대기" : nm[SV.bag.ph])
            b3.disabled = SV.cat.ph >= 0; b4.disabled = SV.bag.ph >= 0
        }, 500)
    }
    for (t, f, h) in [("케이터링", { catCall?() } as () -> Void, "케이터링 트럭 호출 (기본료+승객당 요금)"), ("수하물", { bagCall?() }, "수하물 차량 호출 (기본료+승객당 요금)")] {
        let b = document.createElement("button"); b.textContent = t; b.title = h; b.onclick = { _ in f() }; tb.appendChild(b)
    }
}
