// 09-loop-groundops-tablet.js (2/?): 지상 조업 -- 차량(GPU/청소/오수/계단), 고임목·꼬깔콘, 카트, 요원
import Foundation

func gbx(_ w: Double, _ h: Double, _ d: Double, _ c: Int, _ x: Double, _ y: Double, _ z: Double, _ p: Object3D) -> Mesh {
    let o = mesh(BoxGeometry(w, h, d), mat(c), x, y, z); o.castShadow = true; p.add(o); return o
}
func gcy(_ r: Double, _ l: Double, _ c: Int, _ x: Double, _ y: Double, _ z: Double, _ p: Object3D, _ rx: Bool = false) -> Mesh {
    let g = CylinderGeometry(r, r, l, 14); if rx { g.rotateX(Double.pi / 2) } else { g.rotateZ(Double.pi / 2) }
    let o = mesh(g, mat(c), x, y, z); o.castShadow = true; p.add(o); return o
}
let GVG = Group(), CVG = Group(), LVG = Group(), LHS = Mesh(BufferGeometry(), mat(0x2f6b3a, ["roughness": 0.75])), GHS = Mesh(BufferGeometry(), mat(0x14171b)), GPL = Group()
var WK: [PersonGroup] = []
let LNZ = Group()
let STG = Group()

/// 차량이 서는 자리/진입/퇴장 경로 (원본 plan() 이 돌려주는 객체)
final class GroundPlan { var F: V3, R: V3, sp: V3, s0: V3, c0: V3, s1: V3, c1: V3
    init(F: V3, R: V3, sp: V3, s0: V3, c0: V3, s1: V3, c1: V3) { self.F = F; self.R = R; self.sp = sp; self.s0 = s0; self.c0 = c0; self.s1 = s1; self.c1 = c1 } }

func gp0() -> GateProfile { return gpf() }
func ts() -> Double { return ((ACT[ACI >> 1 < ACT.count ? ACI >> 1 : 0]).s) / 1.8 }
func steer(_ g: Object3D, _ dt: Double, _ rate: Double, _ snap: Bool) {
    let want = atan2(-FTX, -FTZ), cur = g.rotation.y
    g.rotation.y = snap ? want : cur + Swift.max(-rate * dt, Swift.min(rate * dt, wrapA(want - cur)))
}
func plan(_ al: Double, _ lat: Double) -> GroundPlan {
    let R = V3(1, 0, 0).applyQuaternion(P.quaternion), F = V3(0, 0, -1).applyQuaternion(P.quaternion); R.y = 0; F.y = 0; R.normalize(); F.normalize()
    let sp = V3(P.position.x + R.x * lat + F.x * al, 0, P.position.z + R.z * lat + F.z * al)
    return GroundPlan(F: F, R: R, sp: sp, s0: sp.clone().addScaledVector(F, -55).addScaledVector(R, 14), c0: sp.clone().addScaledVector(F, -22), s1: sp.clone().addScaledVector(F, 60).addScaledVector(R, 14), c1: sp.clone().addScaledVector(F, 22))
}
func gnd() -> Double { return st.gate != nil ? st.gate!.el : P.position.y }

// --- 고임목 · 엔진 경고 꼬깔콘 (주차하면 자동 설치, 비용 없음) ---
final class ChsT { var on = 0.0, t = 0.0, still = 0.0, cw: [CrewRec]? = nil, rm = 0.0, pbq = 0.0, a: [Object3D] = [], b: [Object3D] = [] }
final class CrewRec { var L: [Object3D], i = 0, t = 0.0, ph = 0, h: PersonGroup, R: V3, n: Int, arr = 1, home: V3? = nil, done = 0, wt = 0.0, sn: V3? = nil
    init(L: [Object3D], h: PersonGroup, R: V3, n: Int) { self.L = L; self.h = h; self.R = R; self.n = n } }
final class CrtKart { var g: Group, ph = 0, t = 0.0, sp = 0.0, d = 0.0, i = 0, rds: [PersonGroup]? = nil, el = 0.0, tg = V3(), far: Double? = nil, cs: [CrewRec]? = nil
    init(_ g: Group) { self.g = g } }
let CHG = Group(), CHS = ChsT()
var CH_: [Mesh] = [], CN_: [Group] = []
var CCW: [PersonGroup] = []
var CRTS: [CrtKart] = []

func stnNear(_ ty: String, _ p: V3) -> StnPt? {
    obsScan(); var b: StnPt? = nil, bd = 1e9; let fb = Box3(); fb.setFromObject(fus); fb.expandByScalar(3)
    for q in ((ty != "depot" && STN.maint.contains { hypot($0.x - p.x, $0.z - p.z, 0) < 1800 }) ? STN.maint : STN.list(ty)) {
        let d = hypot(q.x - p.x, q.z - p.z, 0); if d >= bd || d >= 1800 || obsIn(q.x, q.z, 4) { continue }
        var ok = true
        var i = 0
        while i <= 24 && ok {
            let t = Double(i) / 24 * 0.6, x = q.x + (p.x - q.x) * t, z = q.z + (p.z - q.z) * t
            if obsIn(x, z, 4) || (!fb.isEmpty() && x > fb.min.x && x < fb.max.x && z > fb.min.z && z < fb.max.z) { ok = false }
            i += 1
        }
        if ok { bd = d; b = q }
    }
    return b
}
func drvT(_ s0: V3, _ sp: V3) -> Double { return Swift.max(7, hypot(s0.x - sp.x, s0.z - sp.z, 0) / 9) }
func drvT(_ pl: GroundPlan) -> Double { return drvT(pl.s0, pl.sp) }

func crtRides(_ k: CrtKart) -> [PersonGroup] { if k.rds == nil { k.rds = [] }; return k.rds! }
func crtUnride(_ k: CrtKart) { if let r = k.rds { r.forEach { $0.p.ride = false } } }
func crtStop(_ i: Int) { if i < CRTS.count { let k = CRTS[i]; if k.ph != 0 { k.ph = 0; k.g.visible = false; crtUnride(k) } } }
func crtOff() { for (i, k) in CRTS.enumerated() { if k.ph != 0 { crtStop(i) }; crtUnride(k) } }
func crtStn(_ p: V3) -> V3? { if let n = stnNear("train", p), hypot(n.x - p.x, n.z - p.z, 0) > 40 { return V3(n.x, 0, n.z) }; return nil }
func crtSeat(_ k: CrtKart, _ w: PersonGroup, _ i: Int, _ n: Int) {
    let o: [Double] = n > 1 ? [[-0.28, 0.12], [0.28, 0.12]][i] : [0, 0.15]
    w.position.copy(k.g.localToWorld(V3(o[0], 0.09, o[1]))); w.rotation.y = k.g.rotation.y
}
// 퇴장: 두 요원이 한 카트를 같이 타고 정비 센터로 (센터가 없으면 멀리 사라짐)
func crtGoAll() {
    let cs = CHS.cw!.filter { $0.home != nil }; if cs.isEmpty { return }
    let kI = CHS.rm != 0 ? 2 : 0; if kI >= CRTS.count { return }; let k = CRTS[kI]
    let hm = cs[0].home!, sn = crtStn(hm), R = cs[0].R
    k.ph = 1; k.t = 0; k.sp = 0; k.d = 0; k.rds = cs.map { $0.h }; k.el = gnd(); let g = k.g; g.position.set(hm.x, k.el, hm.z)
    k.tg = sn ?? V3(hm.x + R.x * 260, 0, hm.z + R.z * 260); k.far = sn != nil ? 5 : 1e9; g.rotation.y = atan2(-(k.tg.x - hm.x), -(k.tg.z - hm.z)); g.visible = true; k.rds!.forEach { $0.p.ride = true; $0.visible = true }
}
// 입장: 정비 센터에서 한 카트에 같이 타고 와서 내려준다
func crtArriveAll(_ cs0: [CrewRec]) {
    let cs = cs0.filter { $0.home != nil }; if cs.isEmpty { return }
    let hm = cs[0].home!, sn = crtStn(hm), kI = 4 + (CHS.rm != 0 ? 2 : 0), k: CrtKart? = kI < CRTS.count ? CRTS[kI] : nil
    if sn == nil || k == nil { cs.forEach { $0.arr = 1; $0.h.visible = true }; return }
    let sn_ = sn!, k_ = k!
    cs.forEach { $0.arr = 0; $0.sn = sn_ }; k_.ph = 2; k_.t = 0; k_.sp = 0; k_.d = 0; k_.rds = cs.map { $0.h }; k_.cs = cs; k_.el = gnd(); k_.tg = hm.clone(); k_.far = 3.5; let g = k_.g; g.position.set(sn_.x, k_.el, sn_.z); g.rotation.y = atan2(-(hm.x - sn_.x), -(hm.z - sn_.z)); g.visible = true
    k_.rds!.forEach { $0.p.ride = true; $0.position.set(sn_.x, k_.el, sn_.z); $0.visible = true }
}
func crtTick(_ dt: Double) {
    for k in CRTS {
        if k.ph == 0 { continue }
        k.t += dt; let g = k.g, p = g.position; var tx = k.tg.x, tz = k.tg.z; let fd = hypot(tx - p.x, tz - p.z, 0)
        if let wp = detour(p.x, p.z, tx, tz, k.el) { tx = wp[0]; tz = wp[1] }
        let dx = tx - p.x, dz = tz - p.z, want = atan2(-dx, -dz); var df = want - g.rotation.y; df = atan2(sin(df), cos(df)); g.rotation.y += Swift.max(-2.6 * dt, Swift.min(2.6 * dt, df))
        let top = abs(df) > 1.1 ? 1.5 : fd < 12 ? 3.5 : 9.0; k.sp = Swift.min(top, k.sp + 4 * dt); let s = k.sp * dt; p.x += -sin(g.rotation.y) * s; p.z += -cos(g.rotation.y) * s; p.y = k.el; k.d += s; VK.roll(g)
        g.updateMatrixWorld(true); let rs: [PersonGroup] = k.ph == 3 ? [] : (k.rds ?? []); rs.enumerated().forEach { (i, w) in crtSeat(k, w, i, rs.count) }
        let near = k.far != nil && k.far! < 1e8 && fd < k.far!
        if k.ph == 1 { if near || k.d > ((k.far ?? 0) > 1e8 ? 120 : 900) || k.t > 90 { k.ph = 0; g.visible = false; rs.forEach { $0.visible = false; $0.p.ride = false } } }
        else if k.ph == 2 {
            if near || k.t > 90 {
                (k.cs ?? []).forEach { c in c.h.p.ride = false; c.h.position.set(c.home!.x, gnd(), c.home!.z); c.arr = 1 }
                k.ph = 3; k.t = 0; k.d = 0; k.sp = 0; k.tg = k.cs![0].sn!.clone(); k.far = 5
            }
        } else if k.ph == 3 { if near || k.t > 90 { k.ph = 0; g.visible = false } }
    }
}
func chOff(_ k: Bool = false) {
    CHS.on = 0; CHS.still = 0; CHG.visible = false; CCW.forEach { w in if !(k && w.p.ride) { w.visible = false } }; if !k { crtOff() }
    CHS.cw = nil; CHS.rm = 0; CHS.pbq = 0
}
@discardableResult func chRemoving() -> Bool {
    if CHS.rm != 0 { return true }; if CHS.on == 0 || CHS.cw == nil { return false }
    CHS.rm = 1; CHS.pbq = 1
    CHS.cw!.forEach { c in c.L = c.L.filter { $0.visible }; c.i = 0; c.ph = 0; c.t = 0; c.done = 0; crtStop(0); crtStop(2); crtStop(4); crtStop(6); if let hm = c.home { c.h.position.copy(hm) } }
    crtArriveAll(CHS.cw!); toast("요원이 고임목·꼬깔콘을 치우는 중 — 끝나면 터그차가 와요", "g"); return true
}
func crewGo() {
    let R = V3(1, 0, 0).applyQuaternion(P.quaternion); R.y = 0; R.normalize()
    CHS.cw = [CHS.a, CHS.b].enumerated().map { (i, L) in
        let h = CCW[i], c = CrewRec(L: L, h: h, R: R, n: i)
        if !L.isEmpty { let q = L[0].position; h.position.set(q.x + R.x * 16, gnd(), q.z + R.z * 16); c.home = h.position.clone(); h.visible = true }
        L.forEach { $0.userData["age"] = 0.0 }; return c
    }
    crtArriveAll(CHS.cw!)
}
func crewTick(_ dt: Double) {
    guard let cw = CHS.cw else { return }
    let k = (ACT[ACI >> 1 < ACT.count ? ACI >> 1 : 0]).s / 1.8
    func mvTo(_ h: Object3D, _ dx0: Double, _ dz0: Double, _ d0: Double) {
        var dx = dx0, dz = dz0, d = d0
        if let wp = detour(h.position.x, h.position.z, h.position.x + dx, h.position.z + dz, h.position.y) { dx = wp[0] - h.position.x; dz = wp[1] - h.position.z; let hh = hypot(dx, dz, 0); d = hh != 0 ? hh : 1e-6 }
        let s = Swift.min(d, 1.9 * dt); h.position.x += dx / d * s; h.position.z += dz / d * s; face(h, dx, dz)
    }
    for c in cw {
        if c.home == nil || c.done != 0 || c.arr == 0 { continue }
        let h = c.h, u = h.p!; h.position.y = gnd()
        if c.i >= c.L.count {
            let dx = c.home!.x - h.position.x, dz = c.home!.z - h.position.z, d = hypot(dx, dz, 0); u.reach = 0
            if d < 0.3 { if c.done == 0 { c.done = 1; if cw.allSatisfy({ $0.home == nil || $0.done != 0 }) { crtGoAll() } } } else { mvTo(h, dx, dz, d) }
            continue
        }
        let m = c.L[c.i], dx = m.position.x + c.R.x * 0.7 - h.position.x, dz = m.position.z + c.R.z * 0.7 - h.position.z, d = hypot(dx, dz, 0)
        if c.ph == 0 {
            c.wt = c.wt + dt
            if d < 0.15 || c.wt > 6 { c.ph = 1; c.t = 0; c.wt = 0 } else { mvTo(h, dx, dz, d); u.reach = Swift.max(0, u.reach - dt * 3) }
        } else {
            c.t += dt; face(h, m.position.x - h.position.x, m.position.z - h.position.z); u.reach = Swift.min(0.55, c.t * 3)
            if c.t > 0.6 && (CHS.rm != 0 ? m.visible : !m.visible) { m.visible = CHS.rm == 0; m.userData["age"] = 0.0 }
            if c.t > 1 { c.ph = 0; c.i += 1; u.reach = 0 }
        }
    }
    if CHS.rm != 0 && CHS.cw != nil && CHS.cw!.allSatisfy({ $0.home == nil || ($0.i >= $0.L.count && $0.done != 0) }) { let q = CHS.pbq; chOff(true); if q != 0 { pbReq() }; return }
    for m in CH_ where m.visible { let a = ((m.userData["age"] as? Double) ?? 0) + dt; m.userData["age"] = a; let g = Swift.max(0.001, Swift.min(1, a / 0.3)); m.scale.set(2 * k * g, 1.3 * k * g, 2.2 * k * g) }
    for m in CN_ where m.visible { let a = ((m.userData["age"] as? Double) ?? 0) + dt; m.userData["age"] = a; m.scale.setScalar(k * 0.75 * Swift.max(0.001, Swift.min(1, a / 0.3))) }
}
func chPlace() {
    let T = ACT[ACI >> 1 < ACT.count ? ACI >> 1 : 0], k = T.s / 1.8, y = gnd(); P.updateMatrixWorld(true)
    let F = V3(0, 0, -1).applyQuaternion(P.quaternion), R = V3(1, 0, 0).applyQuaternion(P.quaternion); F.y = 0; R.y = 0; F.normalize(); R.normalize()
    CHS.a = []; CHS.b = []; for m in CH_ { m.visible = false }; for c in CN_ { c.visible = false }; var n = 0
    for l in gearU.rg {
        let w = l.lg.getWorldPosition(V3())
        for d in [1.0, -1.0] {
            if n >= CH_.count { break }; let m = CH_[n]; let off = 0.43 * T.s * 0.8
            m.position.set(w.x + F.x * d * off, y, w.z + F.z * d * off); m.rotation.y = atan2(-F.z * d, F.x * d); m.scale.setScalar(0.001); CHS.a.append(m); n += 1
        }
    }
    let O: [[Double]] = [[6.2, 0], [4.6, 2.5], [4.6, -2.5], [0.5, 3.6], [0.5, -3.6]]; n = 0
    for e in engO.prefix(1) {
        let w = e.g.getWorldPosition(V3())
        for q in O { if n >= CN_.count { break }; let c = CN_[n]; c.position.set(w.x + F.x * q[0] * k + R.x * q[1] * k, y, w.z + F.z * q[0] * k + R.z * q[1] * k); c.scale.setScalar(0.001); CHS.b.append(c); n += 1 }
    }
    CHS.on = 1; CHS.t = 0; CHG.visible = true; crewGo(); toast("지상조업 요원 2명이 고임목과 엔진 경고 꼬깔콘을 놓는 중", "g")
}
func chTick(_ dt: Double) {
    let p = P.position, zn = st.gate != nil ? nil : FZ.first { hypot(p.x - $0.x, p.z - $0.z, 0) < $0.r }, at = st.gate != nil || zn != nil, sp = st.v.length()
    if CHS.on == 0 {
        if at && st.pb == nil && sp < 1.2 && st.thr < 0.3 { CHS.still += dt; if CHS.still > 2 { chPlace() } } else { CHS.still = 0 }
        return
    }
    if !at || st.pb != nil || sp > 3 || st.thr > 0.3 { chOff(); return }
    CHS.t += dt; crewTick(dt)
}
