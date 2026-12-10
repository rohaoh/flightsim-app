import Foundation

/* ===== 지상 인력: 관절 보행 인물 + 차량 겹침 방지 ===== */
final class LegRec { let hip: Group, kn: Group, ft: Group, s: Double; init(_ hip: Group, _ kn: Group, _ ft: Group, _ s: Double) { self.hip = hip; self.kn = kn; self.ft = ft; self.s = s } }
final class ArmRec { let sh: Group, el: Group, s: Double; init(_ sh: Group, _ el: Group, _ s: Double) { self.sh = sh; self.el = el; self.s = s } }
final class PersonU {
    var body: Group, tor: Group, hd: Group
    var legs: [LegRec], arms: [ArmRec]
    var ph: Double, a = 0.0
    var last: V3? = nil
    var reach = 0.0
    var pad: Bool
    var work = 0.0
    var ride = false
    init(body: Group, tor: Group, hd: Group, legs: [LegRec], arms: [ArmRec], ph: Double, pad: Bool) { self.body = body; self.tor = tor; self.hd = hd; self.legs = legs; self.arms = arms; self.ph = ph; self.pad = pad }
}
final class PersonGroup: Group {
    var p: PersonU!
    override func makeInstance() -> Object3D { return PersonGroup() }
}
var PPL: [PersonGroup] = []
var _fm: [String: MeshStandardMaterial] = [:]
func FM(_ c: Int, _ r: Double) -> MeshStandardMaterial {
    let k = String(c) + "/" + jsNumberString(r)
    if let m = _fm[k] { return m }
    let m = MeshStandardMaterial(["color": c, "roughness": r, "metalness": 0]); _fm[k] = m; return m
}
func PICK<T>(_ a: [T]) -> T { return a[Int(floor(random() * Double(a.count)))] }
@discardableResult func mkPerson(_ o: [String: Any] = [:]) -> PersonGroup {
    let V = VK
    let w = PersonGroup()
    let SKC: Int = (o["skin"] as? Int) ?? PICK([0xf3cfb0, 0xe3b48c, 0xd09a72, 0xb07a52, 0x8d5a3b, 0x6b4429])
    let HRC: Int = (o["hair"] as? Int) ?? PICK([0x15110e, 0x2a1d14, 0x4a3222, 0x7a5a36, 0x2b2b2d, 0x8a8a8a])
    let skin = FM(SKC, 0.62), vest = FM((o["vest"] as? Int) ?? 0xf97316, 0.8), shirt = FM((o["shirt"] as? Int) ?? 0x334155, 0.9), pants = FM(PICK([0x1f2a3a, 0x2b2f36, 0x3a3f2b, 0x30343c]), 0.92), boot = V.rub!, hair = FM(HRC, 0.8)
    let refl = MeshStandardMaterial(["color": 0xe5e7eb, "metalness": 0.6, "roughness": 0.25, "emissive": 0x8a8f94, "emissiveIntensity": 0.55])
    func cap(_ p: Object3D, _ r0: Double, _ r1: Double, _ l: Double, _ mt: Material, _ y: Double) {
        V.add(p, CylinderGeometry(r0, r1, l, 12), mt, 0, y, 0); V.add(p, SphereGeometry(r0, 12, 8), mt, 0, y + l / 2, 0); V.add(p, SphereGeometry(r1, 12, 8), mt, 0, y - l / 2, 0)
    }
    func grp(_ p: Object3D, _ x: Double, _ y: Double, _ z: Double) -> Group { let g = Group(); g.position.set(x, y, z); p.add(g); return g }
    let body = grp(w, 0, 0, 0)
    var legs: [LegRec] = [], arms: [ArmRec] = []
    for s in [-1.0, 1.0] {
        let hip = grp(body, s * 0.105, 0.93, 0); cap(hip, 0.088, 0.068, 0.4, pants, -0.21)
        let kn = grp(hip, 0, -0.43, 0); cap(kn, 0.068, 0.052, 0.38, pants, -0.2); V.add(kn, CylinderGeometry(0.064, 0.064, 0.05, 12), refl, 0, -0.3, 0)
        let ft = grp(kn, 0, -0.43, 0); V.prof(ft, [[-0.19, -0.07], [0.08, -0.07], [0.08, 0.05], [-0.05, 0.05], [-0.19, -0.01]], 0.12, boot, 0.025); legs.append(LegRec(hip, kn, ft, s))
    }
    cap(body, 0.15, 0.15, 0.04, pants, 0.95); V.add(body, CylinderGeometry(0.154, 0.154, 0.03, 18), V.dk, 0, 0.985, 0); V.box(body, 0.04, 0.03, 0.01, V.chr, 0, 0.985, -0.155)
    let tor = grp(body, 0, 0.98, 0); V.prof(tor, [[-0.11, 0], [0.11, 0], [0.135, 0.34], [0.09, 0.5], [-0.09, 0.5], [-0.135, 0.34]], 0.37, vest, 0.065)
    for y in [0.1, 0.2] { V.box(tor, 0.378, 0.036, 0.268, refl, 0, y, 0) }
    for x in [-0.1, 0.1] { for z in [-0.138, 0.138] { V.box(tor, 0.036, 0.27, 0.008, refl, x, 0.35, z * 0.96) } }
    V.box(tor, 0.012, 0.42, 0.01, V.dk, 0, 0.24, -0.14); V.box(tor, 0.07, 0.11, 0.04, V.dk, 0.11, 0.36, -0.15)
    for s in [-1.0, 1.0] {
        let sh = grp(tor, s * 0.235, 0.43, 0); cap(sh, 0.062, 0.048, 0.24, shirt, -0.13)
        let el = grp(sh, 0, -0.28, 0); cap(el, 0.047, 0.036, 0.22, shirt, -0.12); V.add(el, CylinderGeometry(0.045, 0.045, 0.035, 10), refl, 0, -0.18, 0)
        do {
            let hg = grp(el, 0, -0.3, 0); V.box(hg, 0.07, 0.085, 0.032, skin, 0, -0.045, 0)
            for f in 0..<4 {
                let fg = grp(hg, (Double(f) - 1.5) * 0.017, -0.092, 0); fg.rotation.x = -0.28; V.box(fg, 0.015, 0.04, 0.015, skin, 0, -0.02, 0)
                let f2 = grp(fg, 0, -0.04, 0); f2.rotation.x = -0.45; V.box(f2, 0.0135, 0.032, 0.0135, skin, 0, -0.015, 0)
            }
            let th = grp(hg, -s * 0.04, -0.04, 0); th.rotation.z = s * 0.5; th.rotation.x = -0.2; V.box(th, 0.018, 0.045, 0.018, skin, 0, -0.02, 0); V.add(el, SphereGeometry(0.04, 10, 8), skin, 0, -0.295, 0)
        }
        arms.append(ArmRec(sh, el, s))
    }
    let hd = grp(tor, 0, 0.56, 0); V.add(hd, CylinderGeometry(0.05, 0.055, 0.09, 10), skin, 0, 0, 0)
    let head = V.add(hd, SphereGeometry(0.115, 18, 14), skin, 0, 0.12, 0); head.scale.set(0.92, 1.1, 1)
    do {
        let nz = V.add(hd, SphereGeometry(0.026, 10, 8), skin, 0, 0.1, -0.118); nz.scale.set(0.9, 1.25, 1.1)
        for x in [-0.042, 0.042] {
            let ew = V.add(hd, SphereGeometry(0.0175, 10, 8), FM(0xf5f5f2, 0.4), x, 0.142, -0.104); ew.scale.set(1.1, 0.7, 0.55); V.add(hd, SphereGeometry(0.0085, 8, 6), FM(0x1b1410, 0.3), x, 0.142, -0.111)
            let br = V.box(hd, 0.045, 0.007, 0.012, hair, x, 0.17, -0.108); br.rotation.z = x > 0 ? -0.08 : 0.08; let ear = V.add(hd, SphereGeometry(0.026, 8, 6), skin, x * 2.55, 0.12, 0.004); ear.scale.set(0.45, 1, 0.75)
        }
        V.box(hd, 0.042, 0.006, 0.01, FM(0x8a4b45, 0.5), 0, 0.062, -0.11); let ha = V.add(hd, SphereGeometry(0.121, 16, 10, 0, Double.pi, 0, 2.05), hair, 0, 0.12, 0.004); ha.scale.set(0.92, 1.1, 1)
        let col = V.add(hd, TorusGeometry(0.06, 0.018, 6, 16), shirt, 0, -0.03, 0); col.rotation.x = Double.pi / 2
    }
    let helmet = (o["helmet"] as? Int) ?? 0xfacc15
    V.add(hd, SphereGeometry(0.135, 20, 10, 0, 6.2832, 0, 1.45), V.paint(helmet), 0, 0.155, 0); V.add(hd, CylinderGeometry(0.148, 0.148, 0.016, 22), V.paint(helmet), 0, 0.17, -0.012)
    for x in [-0.122, 0.122] { V.cyl(hd, 0.055, 0.05, V.paint(0xdc2626), x, 0.115, 0.005, "x", 14) }
    _ = V.add(hd, TorusGeometry(0.128, 0.012, 6, 20, Double.pi), V.dk, 0, 0.12, 0.005)
    let padOn = (o["pad"] as? Bool) ?? ((o["pad"] as? Int ?? 0) != 0)
    if padOn { let p = V.box(arms[0].el, 0.22, 0.015, 0.3, V.dk, 0, -0.33, -0.06); V.box(p, 0.18, 0.006, 0.25, V.hl, 0, 0.012, 0) }
    let big = (o["big"] as? Bool) ?? ((o["big"] as? Int ?? 0) != 0)
    let sx = 0.9 * (0.94 + random() * 0.1) * (big ? 1.06 : 1), sy = 0.9 * (0.95 + random() * 0.1), sz = 0.9 * (0.94 + random() * 0.1) * (big ? 1.06 : 1)
    w.scale.set(sx, sy, sz)
    w.p = PersonU(body: body, tor: tor, hd: hd, legs: legs, arms: arms, ph: random() * 6, pad: padOn)
    w.visible = false; S.add(w); PPL.append(w); return w
}
let _pl = V3(), _eb2 = Box3()
func engRects(_ y0: Double) -> [[Double]] {
    var r: [[Double]] = []
    for e in engO {
        let g = e.g
        _eb2.setFromObject(g)
        if y0 < _eb2.max.y && y0 + 1.62 > _eb2.min.y { r.append([_eb2.min.x - 0.7, _eb2.max.x + 0.7, _eb2.min.z - 0.7, _eb2.max.z + 0.7]) }
    }
    return r
}
func segHitR(_ ax: Double, _ az: Double, _ bx: Double, _ bz: Double, _ q: [Double]) -> Bool {
    var t0 = 0.0, t1 = 1.0; let dx = bx - ax, dz = bz - az
    for (p, lo, hi, a) in [(dx, q[0], q[1], ax), (dz, q[2], q[3], az)] {
        if abs(p) < 1e-9 { if a < lo || a > hi { return false } }
        else {
            var u = (lo - a) / p, v = (hi - a) / p
            if u > v { let t = u; u = v; v = t }
            t0 = Swift.max(t0, u); t1 = Swift.min(t1, v); if t0 > t1 { return false }
        }
    }
    return true
}
// 엔진·건물에 막히면 모서리를 돌아서 가는 중간 목표점
func detour(_ px: Double, _ pz: Double, _ tx: Double, _ tz: Double, _ y0: Double) -> [Double]? {
    var rs = engRects(y0)
    for o in OBS { rs.append([o.x - o.hx - 0.8, o.x + o.hx + 0.8, o.z - o.hz - 0.8, o.z + o.hz + 0.8]) }
    for q in rs {
        if tx > q[0] && tx < q[1] && tz > q[2] && tz < q[3] { continue }
        if px > q[0] && px < q[1] && pz > q[2] && pz < q[3] { continue }
        if !segHitR(px, pz, tx, tz, q) { continue }
        var best: [Double]? = nil, bd = 1e9
        for (cx, cz) in [(q[0] - 0.4, q[2] - 0.4), (q[0] - 0.4, q[3] + 0.4), (q[1] + 0.4, q[2] - 0.4), (q[1] + 0.4, q[3] + 0.4)] {
            if segHitR(px, pz, cx, cz, q) { continue }
            let d = hypot(cx - px, cz - pz) + hypot(tx - cx, tz - cz)
            if d < bd { bd = d; best = [cx, cz] }
        }
        if let b = best { return b }
    }
    return nil
}
/// ext/84-cabin 이 감싸므로 호출은 pplClipHook 를 거친다 (원본의 window.pplClip 대응)
var pplClipHook: (Object3D) -> Void = { pplClipBase($0) }
func pplClip(_ w: Object3D) { pplClipHook(w) }
func pplClipBase(_ w: Object3D) {
    let y0 = w.position.y
    for o in OBS {
        let dx = w.position.x - o.x, dz = w.position.z - o.z, ex = o.hx + 0.8, ez = o.hz + 0.8
        if abs(dx) < ex && abs(dz) < ez {
            if ex - abs(dx) < ez - abs(dz) { w.position.x = o.x + (jsSign(dx) != 0 ? jsSign(dx) : 1) * ex } else { w.position.z = o.z + (jsSign(dz) != 0 ? jsSign(dz) : 1) * ez }
        }
    }
    for e in engO {
        let g = e.g
        _eb2.setFromObject(g)
        if w.position.x > _eb2.min.x - 0.5 && w.position.x < _eb2.max.x + 0.5 && w.position.z > _eb2.min.z - 0.5 && w.position.z < _eb2.max.z + 0.5 && y0 < _eb2.max.y && y0 + 1.62 > _eb2.min.y {
            let cx = (_eb2.min.x + _eb2.max.x) / 2, cz = (_eb2.min.z + _eb2.max.z) / 2, hx = (_eb2.max.x - _eb2.min.x) / 2 + 0.5, hz = (_eb2.max.z - _eb2.min.z) / 2 + 0.5, dx = w.position.x - cx, dz = w.position.z - cz
            if hx - abs(dx) < hz - abs(dz) { w.position.x = cx + (jsSign(dx) != 0 ? jsSign(dx) : 1) * hx } else { w.position.z = cz + (jsSign(dz) != 0 ? jsSign(dz) : 1) * hz }
        }
    }
    if y0 > ((st != nil && st!.gate != nil) ? st!.gate!.el : P.position.y) + 0.4 { return }
    for h in [0.5, 1.55] {
        _pl.set(w.position.x, y0 + h, w.position.z); _ = fus.worldToLocal(_pl)
        if _pl.z < -10.6 || _pl.z > 10.8 { continue }
        let R = acRad(_pl.z) + 0.03
        if hypot(_pl.x, _pl.y) < R {
            let nx = (Swift.max(0, R * R - _pl.y * _pl.y)).squareRoot(); _pl.x = (_pl.x < 0 ? -1 : 1) * nx; _ = fus.localToWorld(_pl); w.position.x = _pl.x; w.position.z = _pl.z; break
        }
    }
}
/// ext/82-people 가 감싸므로 호출은 pplTickHook 를 거친다 (원본의 window.pplTick 대응)
var pplTickHook: (Double) -> Void = { pplTickBase($0) }
func pplTick(_ dt: Double) { pplTickHook(dt) }
func pplTickBase(_ dt: Double) {
    let T = performanceNow() * 0.001
    for w in PPL {
        let u = w.p!
        if !w.visible { u.last = nil; continue }
        if !u.ride { pplClip(w) }
        let d: Double = u.last != nil ? hypot(w.position.x - u.last!.x, w.position.z - u.last!.z) : 0
        if u.last == nil { u.last = V3() }; u.last!.copy(w.position)
        let v = d / Swift.max(dt, 0.001), mv: Double = (v > 0.12 && d < 2 && !u.ride) ? 1 : 0
        u.a += (mv - u.a) * Swift.min(1, dt * 7); if mv != 0 { u.ph += d * 4.1 }
        let a = u.a, s = sin(u.ph), c = cos(u.ph)
        if u.ride { for l in u.legs { l.hip.rotation.x = 1.45; l.kn.rotation.x = -1.45; l.ft.rotation.x = 0 } }
        else {
            for (i, l) in u.legs.enumerated() {
                let q: Double = i != 0 ? -1 : 1, sw = s * q
                l.hip.rotation.x = sw * 0.55 * a; l.kn.rotation.x = -(0.08 + Swift.max(0, c * q) * 0.95) * a; l.ft.rotation.x = (Swift.max(0, c * q) * 0.95 - sw * 0.55 + 0.08) * a * 0.8
            }
        }
        for (i, m) in u.arms.enumerated() {
            let q: Double = i != 0 ? 1 : -1
            var x = s * q * 0.5 * a, e = 0.18 + 0.3 * a
            if u.pad && i == 0 { x = 0.45; e = 1.15 }
            let r = u.reach
            if r > 0 { x += (2.55 + sin(T * 7 + Double(i)) * 0.05 * u.work - x) * r; e += (0.35 - e) * r }
            m.sh.rotation.x = x; m.el.rotation.x = e; m.sh.rotation.z = m.s * 0.07 * (1 - r)
        }
        u.body.position.y = abs(c) * 0.045 * a - 0.02 * a; u.tor.rotation.x = -0.07 * a + u.reach * 0.05; u.tor.rotation.y = s * 0.07 * a; u.hd.rotation.y = (1 - a) * (1 - u.reach) * sin(T * 0.8 + u.ph) * 0.35; u.hd.rotation.x = u.reach * 0.4
    }
}
func face(_ w: Object3D, _ dx: Double, _ dz: Double) { if dx * dx + dz * dz > 1e-6 { w.rotation.y = atan2(-dx, -dz) } }

extension Object3D {
    /// JS 의 userData.x 접근(없으면 기본값)
    func ud<T>(_ k: String, _ d: T) -> T { return (userData[k] as? T) ?? d }
}
var VEH: [Object3D] = []
struct VBox { var x0: Double, x1: Double, z0: Double, z1: Double }
struct OBB { var x: Double, z: Double, ax: [Double], az: [Double], hx: Double, hz: Double }
func vehBox(_ g: Object3D) -> VBox {
    if let fb = g.userData["fb"] as? VBox { return fb }
    let p = g.position.clone(), r = g.rotation.y, sc = g.scale.x
    g.position.set(0, 0, 0); g.rotation.y = 0; g.scale.setScalar(1); g.updateMatrixWorld(true)
    let b = Box3(), t = Box3()
    func walk(_ o: Object3D) {
        if !o.visible && o !== g { return }
        if let m = o as? Mesh {
            if m.geometry.boundingBox == nil { m.geometry.computeBoundingBox() }
            b.union(t.copy(m.geometry.boundingBox!).applyMatrix4(o.matrixWorld))
        }
        for c in o.children { walk(c) }
    }
    walk(g)
    g.position.copy(p); g.rotation.y = r; g.scale.setScalar(sc); g.updateMatrixWorld(true)
    let fb = VBox(x0: b.min.x * 0.9, x1: b.max.x * 0.9, z0: b.min.z + 0.15, z1: b.max.z - 0.15)
    g.userData["fb"] = fb; return fb
}
func obb(_ g: Object3D) -> OBB {
    let b = vehBox(g), k = g.scale.x, c = cos(g.rotation.y), s = sin(g.rotation.y), cx = (b.x0 + b.x1) / 2 * k, cz = (b.z0 + b.z1) / 2 * k
    return OBB(x: g.position.x + cx * c + cz * s, z: g.position.z - cx * s + cz * c, ax: [c, -s], az: [s, c], hx: (b.x1 - b.x0) / 2 * k, hz: (b.z1 - b.z0) / 2 * k)
}
func obbHit(_ A: OBB, _ B: OBB) -> Bool {
    let dx = B.x - A.x, dz = B.z - A.z
    for n in [A.ax, A.az, B.ax, B.az] {
        func pr(_ o: OBB) -> Double { return o.hx * abs(o.ax[0] * n[0] + o.ax[1] * n[1]) + o.hz * abs(o.az[0] * n[0] + o.az[1] * n[1]) }
        if abs(dx * n[0] + dz * n[1]) > pr(A) + pr(B) { return false }
    }
    return true
}
// 이동한 직후 호출: 다른 차와 겹치면 직전 위치로 되돌리고 true (서로 막히면 14초 뒤 통과)
let _eb = Box3()
func engHit(_ me: OBB) -> Bool {
    if engO.isEmpty { return false }
    for e in engO {
        let g = e.g
        _eb.setFromObject(g)
        let cx = (_eb.min.x + _eb.max.x) / 2, cz = (_eb.min.z + _eb.max.z) / 2, hx = (_eb.max.x - _eb.min.x) / 2 + 1.5, hz = (_eb.max.z - _eb.min.z) / 2 + 1.5
        if obbHit(me, OBB(x: cx, z: cz, ax: [1, 0], az: [0, 1], hx: hx, hz: hz)) { return true }
    }
    return false
}
func wallHit(_ me: OBB) -> Bool {
    for o in OBS { if obbHit(me, OBB(x: o.x, z: o.z, ax: [1, 0], az: [0, 1], hx: o.hx, hz: o.hz)) { return true } }
    return false
}
@discardableResult func vehGuard(_ g: Object3D, _ dt: Double) -> Bool {
    if g.userData["lat"] == nil { g.userData["lat"] = 0.0; g.userData["keep"] = 0.0; g.userData["ld"] = 1.0 }
    var lat: Double = g.ud("lat", 0.0), keep: Double = g.ud("keep", 0.0), ld: Double = g.ud("ld", 1.0)
    // 1) 원래 경로 위치에서 다른 차와 겹치는지 확인 → 멈추지 않고 옆으로 비켜 지나간다
    var me = obb(g); var oth: OBB? = nil
    for o in VEH { if o !== g && o.visible { let ob = obb(o); if obbHit(me, ob) { oth = ob; break } } }
    if let oth = oth { if keep <= 0 { ld = ((me.x - oth.x) * me.ax[0] + (me.z - oth.z) * me.ax[1]) >= 0 ? 1 : -1 }; keep = 1.4 }
    else { keep = Swift.max(0, keep - dt) }
    let tg: Double = keep > 0 ? ld * (me.hx + 2.2) : 0; lat += (tg - lat) * Swift.min(1, dt * 3.2)
    if abs(lat) > 0.02 { g.position.x += me.ax[0] * lat; g.position.z += me.ax[1] * lat; me = obb(g) }
    // 2) 건물·엔진 여유 구역에 걸려도 멈추지 않는다: 옆으로 비키던 중이면 원래 경로로 돌아와 계속 진행
    if abs(lat) > 0.02 && (wallHit(me) || engHit(me)) { g.position.x -= me.ax[0] * lat; g.position.z -= me.ax[1] * lat; lat = 0; keep = 0 }
    g.userData["lat"] = lat; g.userData["keep"] = keep; g.userData["ld"] = ld
    g.userData["hold"] = 0.0; return false
}
func vehReset() {
    for g in VEH where !g.visible && (g.userData["hold"] == nil || (g.ud("hold", 0.0) == 0)) {
        g.userData["ok"] = nil; g.userData["wt"] = 0.0; g.userData["lat"] = 0.0; g.userData["keep"] = 0.0
    }
}
// 연결 작업자: p=0 차량 옆 → 케이블/호스를 끌고 이동 → p=1 연결. 연결 후 rest(0→1) 동안 차량 옆으로 복귀
func crewLink(_ w: PersonGroup, _ mesh_: Mesh, _ plug: Object3D, _ step: Object3D?, _ A: V3, _ B: V3, _ el: Double, _ p: Double, _ rest: Double, _ rad: Double, _ fwdOut: V3) {
    let out = fwdOut, S0 = V3(A.x + out.x * 0.8, el, A.z + out.z * 0.8), U = V3(B.x + out.x * 0.42, el, B.z + out.z * 0.42)
    func sm(_ x: Double) -> Double { return x * x * (3 - 2 * x) }
    let wk = sm(cl((p - 0.12) / 0.63, 0, 1)), up = sm(cl((p - 0.77) / 0.17, 0, 1)), rs = sm(cl(rest, 0, 1)), hh = Swift.max(0, B.y - el - 2.05)
    let q = wk * (1 - rs), pos = V3().lerpVectors(S0, U, q); pos.y = el + (p > 0.75 && rs <= 0 ? hh * cl((p - 0.75) / 0.05, 0, 1) : 0); w.visible = p > 0.001; w.position.copy(pos)
    let dir = V3().subVectors(U, S0)
    if rs > 0 && rs < 1 { face(w, -dir.x, -dir.z) } else if rs >= 1 { face(w, B.x - pos.x, B.z - pos.z) } else if wk < 1 { face(w, dir.x, dir.z) } else { face(w, B.x - U.x, B.z - U.z) }
    w.p.reach = rs > 0 ? 0 : up; w.p.work = up >= 1 ? 1 : 0
    if let step = step { step.visible = hh > 0.15 && w.visible; if step.visible { step.position.set(U.x, el, U.z); step.scale.set(1, hh, 1) } }
    if p < 0.12 { mesh_.visible = false; plug.visible = false; return }
    let f = V3(-sin(w.rotation.y), 0, -cos(w.rotation.y)), hand = V3(pos.x + f.x * 0.32, pos.y + 1.02, pos.z + f.z * 0.32), E = (rs > 0 || p >= 0.995) ? B.clone() : hand.lerp(B, up)
    let g1 = V3().lerpVectors(A, E, 0.2), g2 = V3().lerpVectors(A, E, 0.68); g1.y = el + 0.07; g2.y = el + 0.07; g1.addScaledVector(out, 0.35); g2.addScaledVector(out, 0.45)
    let pts: [Vector3] = [A.clone(), V3(A.x + out.x * 0.3, Swift.max(el + 0.3, A.y - 0.55), A.z + out.z * 0.3), g1, g2, V3(E.x + out.x * 0.16, Swift.max(el + 0.1, E.y - 0.8), E.z + out.z * 0.16), V3(E.x, E.y - 0.2, E.z), E]
    mesh_.geometry.dispose(); mesh_.geometry = TubeGeometry(CatmullRomCurve3(pts, false, "centripetal"), 48, rad, 8, false); mesh_.visible = true; plug.position.copy(E); plug.visible = true
}
func mkStep() -> Group {
    let g = Group(), V = VK
    V.box(g, 0.85, 0.07, 0.85, V.hz, 0, 0.99, 0)
    for x in [-0.38, 0.38] { for z in [-0.38, 0.38] { V.box(g, 0.07, 1, 0.07, V.chr, x, 0.5, z) } }
    for y in [0.33, 0.66] { for z in [-0.38, 0.38] { V.box(g, 0.76, 0.03, 0.04, V.chr, 0, y, z) } }
    g.visible = false; S.add(g); return g
}
final class FuelCrew { let w: PersonGroup, s: Group; init(_ w: PersonGroup, _ s: Group) { self.w = w; self.s = s } }
var FCR: FuelCrew? = nil
func fuelCrew() -> FuelCrew { if let f = FCR { return f }; FCR = FuelCrew(mkPerson(["vest": 0xd9f20b, "helmet": 0xffffff]), mkStep()); return FCR! }
func FSV_BASE(_ a: ApD) -> Double { return a.big ? 420 : 240 }
let FSV_KG = 0.09, FVG = Group(), FVT = Group(), FVC = Group(), FHM = mat(0x20252b, ["roughness": 0.8]), FNZ = Group()
let FHS = Mesh(BufferGeometry(), FHM)
let FV1 = V3(), FV2 = V3(), FV3 = V3(), FV4 = V3(), FQE = Euler(), FQQ = QT()
func core04_initFuel() {
    let V = VK
    func B(_ p: Object3D, _ w: Double, _ h: Double, _ d: Double, _ m: Material, _ x: Double, _ y: Double, _ z: Double) { V.box(p, w, h, d, m, x, y, z) }
    @discardableResult func C(_ p: Object3D, _ r: Double, _ l: Double, _ m: Material, _ x: Double, _ y: Double, _ z: Double, _ ax: String? = nil, _ n: Int? = nil) -> Mesh { return V.cyl(p, r, l, m, x, y, z, ax, n) }
    func pn(_ c: Int) -> MeshPhysicalMaterial { return V.paint(c) }
    // 급유 탱크로리
    V.chassis(FVT, 2.4, -4.2, 4.4, 0.85); V.cab(FVT, 2.35, -4.55, -2.35, 1.0, 1.75, 0xf1f5f9)
    for z in [-3.5, 1.7, 3.2] { for x in [-1.13, 1.13] { V.wheel(FVT, x, z, 0.55, 0.4) } }
    do {
        let t = C(FVT, 1.15, 5.6, pn(0xe8edf1), 0, 2.25, 1.15, "z", 40); t.scale.y = 0.88
        for z in [-1.65, 3.95] { let e = V.add(FVT, SphereGeometry(1.15, 32, 16), pn(0xe8edf1), 0, 2.25, z); e.scale.set(1, 0.88, 0.28) }
        for z in [-1.2, 0.35, 1.9, 3.45] { let r = C(FVT, 1.165, 0.09, V.chr, 0, 2.25, z, "z", 40); r.scale.y = 0.88 }
        let r = C(FVT, 1.158, 0.42, pn(0xdc2626), 0, 2.25, 1.15, "z", 40); r.scale.y = 0.88
        B(FVT, 0.7, 0.06, 5.2, V.dk, 0, 3.29, 1.15); for z in [-0.4, 1.15, 2.7] { C(FVT, 0.26, 0.14, V.chr, 0, 3.36, z) }; V.rail(FVT, [[-0.45, -1.4], [-0.45, 1.15], [-0.45, 3.7]], 3.3, 0.42)
        for x in [-0.3, 0.3] { V.rod(FVT, [x, 0.7, 4.52], [x, 3.35, 4.2], 0.025, V.chr) }; for i in 0..<8 { B(FVT, 0.6, 0.03, 0.03, V.chr, 0, 0.9 + Double(i) * 0.31, 4.5 - Double(i) * 0.04) }
        V.sides(FVT, "JET A-1", "#111827", 2.4, 0.6, 1.17, 2.55, 0.4); V.sides(FVT, "FLAMMABLE", "#b91c1c", 1.6, 0.4, 1.17, 2.0, 2.9)
        B(FVT, 0.4, 0.75, 1.3, pn(0x374151), 1.2, 1.55, 0.6); _ = C(FVT, 0.3, 0.2, V.chr, 1.45, 1.6, 0.3, "x", 24); C(FVT, 0.2, 0.23, V.rub, 1.45, 1.6, 0.3, "x", 20); for i in 0..<4 { C(FVT, 0.07, 0.03, i % 2 != 0 ? V.hl : V.chr, 1.42, 1.75, 0.8 + Double(i) * 0.17, "x") }
        C(FVT, 0.12, 0.55, pn(0xdc2626), 1.15, 1.35, -1.8)
    }
    // 급유 카트 (연료 구역)
    V.chassis(FVC, 1.7, -1.7, 1.7, 0.55); V.prof(FVC, [[-1.2, 0.68], [1.4, 0.68], [1.4, 1.95], [0.9, 2.25], [-1.2, 2.25]], 1.6, pn(0xf97316), 0.1)
    for z in [-1.15, 1.15] { for x in [-0.88, 0.88] { V.wheel(FVC, x, z, 0.36, 0.28) } }
    B(FVC, 0.2, 0.8, 1.2, V.dk, 0.82, 1.55, 0.3); C(FVC, 0.27, 0.16, V.chr, 0.94, 1.5, 0.05, "x", 22); for i in 0..<3 { C(FVC, 0.08, 0.03, V.chr, 0.93, 1.8, 0.45 + Double(i) * 0.2, "x") }; V.sides(FVC, "FUEL", "#fff", 1.2, 0.4, 0.81, 2.05, -0.5); V.beacon(FVC, 0, 2.33, -0.5); V.rod(FVC, [0, 0.55, -1.75], [0, 0.75, -2.5], 0.05, V.dk)
    FBC = mesh(SphereGeometry(0.1, 8, 8), MeshBasicMaterial(["color": 0xffa500]), 0, 2.95, -3.6); FVT.add(FBC!)
    FVG.add(FVT, FVC); FVG.visible = false; S.add(FVG); FHS.frustumCulled = false; FHS.visible = false; S.add(FHS)
    FNZ.add(mesh(CylinderGeometry(0.09, 0.09, 0.35, 10), mat(0xfacc15))); FNZ.visible = false; S.add(FNZ)
}
func foClear() {
    FO = nil; ACD.fuel = 0; FVG.userData["fb"] = nil; FVG.userData["ok"] = nil; FVG.userData["hold"] = 0.0
    if let f = FCR { f.w.visible = false; f.s.visible = false }
    FVG.visible = false; FHS.visible = false; FNZ.visible = false
}
func foPort(_ o: V3) -> V3? {
    guard let w = wingG.first, let fp = w.userData["fp"] as? V3 else { return nil }
    P.updateMatrixWorld(true); return w.localToWorld(o.copy(fp))
}

var RDC: [String: CatmullRomCurve3] = [:]
func roadBez(_ o: V3, _ A: V3, _ C: V3, _ B: V3, _ t: Double) -> Bool {
    if STN.rd.isEmpty || hypot(A.x - B.x, A.z - B.z) < 45 { return false }
    let fw = hypot(A.x - C.x, A.z - C.z) > hypot(B.x - C.x, B.z - C.z), S_ = fw ? A : B, E = fw ? B : A
    var rd: StnRd? = nil, bd = 1e9
    for r in STN.rd { let d = abs(S_.x - r.x) + abs(E.x - r.x); if d < bd && S_.z > r.z0 - 200 && S_.z < r.z1 + 200 { bd = d; rd = r } }
    guard let rdd = rd, bd <= 1500 else { return false }
    let key = [S_.x, S_.z, C.x, C.z, E.x, E.z].map { String(toInt32($0)) }.joined(separator: ",")
    var cv = RDC[key]
    if cv == nil {
        func zc(_ v: Double) -> Double { return Swift.max(rdd.z0, Swift.min(rdd.z1, v)) }
        let raw: [V3] = [S_, V3(rdd.x, 0, zc(S_.z)), V3(rdd.x, 0, zc(C.z)), C, E].map { V3($0.x, 0, $0.z) }
        var pts: [V3] = []
        for q in raw { if pts.isEmpty || pts[pts.count - 1].distanceTo(q) > 2 { pts.append(q) } }
        cv = CatmullRomCurve3(pts, false, "centripetal"); if RDC.count > 40 { RDC.removeAll() }; RDC[key] = cv
    }
    let u = Swift.min(0.999, Swift.max(0, fw ? t : 1 - t)), q = cv!.getPoint(u), g = cv!.getTangent(u), s: Double = fw ? 1 : -1
    o.set(q.x, 0, q.z); FTX = g.x * s; FTZ = g.z * s; return true
}
func foBez0(_ o: V3, _ A: V3, _ C: V3, _ B: V3, _ t: Double) {
    if roadBez(o, A, C, B, t) { return }
    let a = (1 - t) * (1 - t), b = 2 * (1 - t) * t, c = t * t
    o.set(a * A.x + b * C.x + c * B.x, 0, a * A.z + b * C.z + c * B.z)
    let u = Swift.min(0.999, t)
    FTX = 2 * (1 - u) * (C.x - A.x) + 2 * u * (B.x - C.x); FTZ = 2 * (1 - u) * (C.z - A.z) + 2 * u * (B.z - C.z)
}
final class PathCache { var plain = false; var pts: [[Double]] = []; var cum: [Double] = [] }
var PCH: [String: PathCache] = [:]
let _pt = V3(), _fb = Box3()
func acRects() -> [[Double]] {
    var r: [[Double]] = []
    P.updateMatrixWorld(true); _fb.setFromObject(fus); r.append([_fb.min.x - 2.3, _fb.max.x + 2.3, _fb.min.z - 2.3, _fb.max.z + 2.3])
    for e in engO { let g = e.g; _fb.setFromObject(g); r.append([_fb.min.x - 1.8, _fb.max.x + 1.8, _fb.min.z - 1.8, _fb.max.z + 1.8]) }
    return r
}
func inR(_ a: [Double], _ q: [Double]) -> Bool { return a[0] > q[0] && a[0] < q[1] && a[1] > q[2] && a[1] < q[3] }
func detourPoly(_ ptsIn: [[Double]], _ rs: [[Double]]) -> [[Double]] {
    var pts = ptsIn
    func cr(_ q: [Double]) -> [[Double]] { return [[q[0] - 0.5, q[2] - 0.5], [q[0] - 0.5, q[3] + 0.5], [q[1] + 0.5, q[2] - 0.5], [q[1] + 0.5, q[3] + 0.5]] }
    func cl2(_ a: [Double], _ b: [Double], _ q: [Double]) -> Bool { return !segHitR(a[0], a[1], b[0], b[1], q) }
    func D(_ a: [Double], _ b: [Double]) -> Double { return hypot(a[0] - b[0], a[1] - b[1]) }
    for _ in 0..<80 {
        var fix = false
        var i = 0
        while i < pts.count - 1 && !fix {
            let a = pts[i], b = pts[i + 1]
            for q in rs {
                if inR(a, q) || inR(b, q) || !segHitR(a[0], a[1], b[0], b[1], q) { continue }
                let C = cr(q); var best: [[Double]]? = nil, bd = 1e9
                for c in C { if cl2(a, c, q) && cl2(c, b, q) { let d = D(a, c) + D(c, b); if d < bd { bd = d; best = [c] } } }
                if best == nil {
                    for (i1, c1) in C.enumerated() { for (i2, c2) in C.enumerated() where i1 != i2 { if cl2(a, c1, q) && cl2(c1, c2, q) && cl2(c2, b, q) { let d = D(a, c1) + D(c1, c2) + D(c2, b); if d < bd { bd = d; best = [c1, c2] } } } }
                }
                if let bb = best { pts.insert(contentsOf: bb, at: i + 1); fix = true; break }
            }
            i += 1
        }
        if !fix { break }
    }
    return pts
}
func foBez(_ o: V3, _ A: V3, _ C: V3, _ B: V3, _ t: Double) {
    obsScan()
    let key = [A.x, A.z, C.x, C.z, B.x, B.z, P.position.x, P.position.z, Double(OBS.count)].map { String(toInt32($0)) }.joined(separator: ",")
    var pc = PCH[key]
    if pc == nil {
        var rs = acRects(); for q in OBS { rs.append([q.x - q.hx - 3.2, q.x + q.hx + 3.2, q.z - q.hz - 3.2, q.z + q.hz + 3.2]) }
        var pts: [[Double]] = []
        for i in 0...40 { foBez0(_pt, A, C, B, Double(i) / 40); pts.append([_pt.x, _pt.z]) }
        var hit = false
        var i = 0
        while i < 40 && !hit {
            for q in rs { if !inR(pts[i], q) && !inR(pts[i + 1], q) && segHitR(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], q) { hit = true; break } }
            i += 1
        }
        let n = PathCache()
        if hit {
            pts = detourPoly(pts, rs); var cum: [Double] = [0]
            for i in 1..<pts.count { cum.append(cum[i - 1] + hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1])) }
            n.pts = pts; n.cum = cum
        } else { n.plain = true }
        if PCH.count > 60 { PCH.removeAll() }; PCH[key] = n; pc = n
    }
    let p = pc!
    if p.plain { foBez0(o, A, C, B, t); return }
    let T = p.cum[p.cum.count - 1], d = Swift.max(0, Swift.min(0.999, t)) * T
    var j = 1
    while j < p.cum.count - 1 && p.cum[j] < d { j += 1 }
    let a = p.pts[j - 1], b = p.pts[j], f = (d - p.cum[j - 1]) / Swift.max(1e-6, p.cum[j] - p.cum[j - 1])
    o.set(a[0] + (b[0] - a[0]) * f, 0, a[1] + (b[1] - a[1]) * f); FTX = b[0] - a[0]; FTZ = b[1] - a[1]
}
func foSteer(_ dt: Double, _ rate: Double, _ snap: Bool) {
    let want = atan2(-FTX, -FTZ), cur = FVG.rotation.y
    FVG.rotation.y = snap ? want : cur + Swift.max(-rate * dt, Swift.min(rate * dt, wrapA(want - cur)))
}
/// 연료 보급 작업 상태 (JS 의 FO 객체)
final class FuelOp {
    var mode: String, z: FZItem?, g: Gate?, i: Int
    var ph = 0, t = 0.0, tg: Double, add = 0.0, cf = 0.0, cs = 0.0, sa = 0.0, hp = 0.0, pr: Double, el: Double, vis = 0.0, sn = 0.0, sv = 0.0, yaw = 0.0
    var ol: V3
    var F: V3? = nil, sp: V3? = nil, s0: V3? = nil, c0: V3? = nil, s1: V3? = nil, c1: V3? = nil
    var rt = 0.0, lt: Double? = nil, back = 0.0, nt = 0.0, p3 = 0.0
    var h0: Double? = nil
    init(mode: String, z: FZItem?, g: Gate?, i: Int, tg: Double, pr: Double, el: Double, ol: V3) { self.mode = mode; self.z = z; self.g = g; self.i = i; self.tg = tg; self.pr = pr; self.el = el; self.ol = ol }
}
var FO: FuelOp? = nil
func foPlan() -> Bool {
    let T = ACT[ACI >> 1 < ACT.count ? ACI >> 1 : 0], R = FV1.set(1, 0, 0).applyQuaternion(P.quaternion), F = FV2.set(0, 0, -1).applyQuaternion(P.quaternion); R.y = 0; F.y = 0; R.normalize(); F.normalize()
    guard let pt = foPort(FV3) else { return false }
    let lat = 4.35 * T.s + 1.3 * T.s * T.e + 5.4, al = (pt.x - P.position.x) * F.x + (pt.z - P.position.z) * F.z
    let sp = V3(P.position.x - R.x * lat + F.x * (al + 0.6), 0, P.position.z - R.z * lat + F.z * (al + 0.6))
    let fo = FO!
    fo.F = F.clone(); fo.sp = sp; fo.s0 = sp.clone().addScaledVector(F, -40).addScaledVector(R, -30); fo.c0 = sp.clone().addScaledVector(F, -16); fo.s1 = sp.clone().addScaledVector(F, 18).addScaledVector(R, -36); fo.c1 = sp.clone().addScaledVector(F, 20)
    do { if let n = stnNear("fuel", sp) { fo.s0 = V3(n.x, 0, n.z); fo.s1 = fo.s0 } }
    return true
}
func foSum() -> String {
    let o = FO!
    var s = "+" + toLocale(jsRound(o.add)) + "kg (" + String(Int(jsRound(st!.fuel / FMAX * 100))) + "%)"
    if CFG.free { s += " · 자유 비행은 무료" }
    else { s += " · 연료비 -$" + toLocale(o.cf) + (o.cs != 0 ? " · 서비스비 -$" + toLocale(o.cs) : "") + " (잔액 $" + toLocale(MONEY) + ")" }
    return s
}
func foStart(_ mode: String, _ z: FZItem? = nil) {
    let st = st!
    let g: Gate? = mode == "gate" ? st.gate : nil, i = mode == "gate" ? g!.i : z!.i
    FO = FuelOp(mode: mode, z: z, g: g, i: i, tg: Swift.max(st.fuel, FMAX * FLIM / 100), pr: fuelP(i), el: mode == "gate" ? g!.el : RW[i].el, ol: mode == "gate" ? V3(1.5, 1.6, 0.3) : V3(1.0, 1.5, 0.05))
    FVT.visible = mode == "gate"; FVC.visible = mode != "gate"
    if mode == "gate" {
        if !CFG.free { let b = FSV_BASE(apD(i)); MONEY -= b; LED.svc += b; FO!.cs += b; sv() }
        if !foPlan() { foClear(); return }
        FO!.vis = 1; toast("연료차 호출 · 호출 서비스비 " + (CFG.free ? "무료" : "-$" + toLocale(FO!.cs)), "g")
    } else {
        FQE.setFromQuaternion(P.quaternion, .YXZ); FO!.yaw = jsRound(FQE.y / (Double.pi / 2)) * Double.pi / 2; toast("연료 구역 도착 — 자동 정렬 중", "g")
    }
}
func foAbort(_ msg: String) {
    guard let fo = FO else { return }
    if fo.ph >= 3 { return }
    if fo.vis == 0 { foClear(); FZarm = 0; toast(msg, "w"); return }
    fo.ph = 3; fo.t = 0; toast(msg, "w")
}
func fsCall() {
    guard let st = st, !st.dead, !st.air, !st.ej else { return }
    if FO != nil { if FO!.ph == 5 { disAll(); return }; foAbort("연료 보급을 취소했어요"); return }
    if !st.fsys { toast("연료 시스템이 OFF예요 — J 키로 켜세요", "w"); return }
    if st.pb != nil { toast("푸시백 중에는 보급할 수 없어요", "w"); return }
    if st.gate != nil { foStart("gate"); return }
    let p = P.position, z = FZ.first(where: { hypot(p.x - $0.x, p.z - $0.z) < $0.r })
    if let z = z, st.v.length() < 6 { foStart("zone", z); return }
    toast("게이트 정지선 안이나 연료 구역(주황 기둥)에서만 보급할 수 있어요", "w")
}
func foHose(_ t: Double) {
    let C = FCR
    guard let o = FO, o.vis != 0, FVG.visible, (o.ph == 1 || o.ph == 2 || o.ph == 3 || o.ph == 5) else {
        FHS.visible = false; FNZ.visible = false; ACD.fuel = 0; if let C = C { C.w.visible = false; C.s.visible = false }; return
    }
    FVG.updateMatrixWorld(true); let A = FVG.localToWorld(V3().copy(o.ol))
    guard let B = foPort(V3()) else { FHS.visible = false; FNZ.visible = false; return }
    let c = fuelCrew(), out = V3(A.x - B.x, 0, A.z - B.z).normalize(); var rest = 0.0
    if o.ph == 2 || o.ph == 5 { o.rt = o.rt + Swift.min(0.05, (t - (o.lt ?? t)) / 1000); rest = o.rt / 4 } else if o.ph == 3 && o.back > 0 { rest = o.back / 3 }
    o.lt = t
    ACD.fuel = (o.hp > 0.001 || o.ph == 1) ? 1 : 0; crewLink(c.w, FHS, FNZ, c.s, A, B, o.el, o.hp, rest, 0.075, out); if o.hp <= 0.001 { c.w.visible = o.ph == 1 }
    if FNG == nil { FNG = GL(0xfb923c, 0.8); FNZ.add(FNG!) }
    let fl = FO!.ph == 2; FNG!.visible = fl; if fl { FNG!.scale.setScalar(0.7 + 0.2 * sin(t * 0.012)) }
    FHM.emissive.setHex(fl ? 0xfb923c : 0); FHM.emissiveIntensity = fl ? 0.12 + 0.08 * sin(t * 0.01) : 0
}
var fuelOpsHook: (Double) -> Void = { dt in fuelOpsBase(dt) }
func fuelOps(_ dt: Double) { fuelOpsHook(dt) }
func fuelOpsBase(_ dt: Double) {
    guard let st = st, !st.dead, !st.ej, !st.air else { if FO != nil { foClear() }; return }
    let p = P.position, V = st.v, now = performanceNow()
    if FO != nil && !st.fsys && FO!.ph < 3 { foAbort("연료 시스템이 꺼져서 보급을 중단했어요") }
    if FO == nil {
        var z: FZItem? = nil; var near = false
        for q in FZ { let d = hypot(p.x - q.x, p.z - q.z); if d < q.r { z = q }; if d < q.r + 14 { near = true } }
        if !near { FZarm = 1; FZmsg = 0 }
        else if let z = z, FZarm != 0, st.fsys, st.pb == nil, st.gate == nil, V.length() < 6, st.thr < 0.3 {
            if st.fuel >= FMAX * FLIM / 100 - 1 {
                if FZmsg == 0 { FZmsg = 1; toast("연료가 한도(" + jsNumberString(FLIM) + "%) 이상이라 보급하지 않아요 — 연료 버튼에서 한도를 올려요", "w") }
            } else { foStart("zone", z) }
        }
        if let f = fsUi, now - FUt > 250 { FUt = now; f() }
        return
    }
    let o = FO!; o.t += dt
    if o.mode == "zone" && o.ph < 3 && st.thr > 0.3 { foAbort("추력을 올려서 연료 보급을 중단했어요") }
    var aligned = true
    if o.mode == "zone" && (o.ph <= 3 || o.ph == 5) {
        V.x = 0; V.z = 0; let k = Swift.min(1, dt * 1.6); p.x += (o.z!.x - p.x) * k; p.z += (o.z!.z - p.z) * k
        FQQ.setFromEuler(FQE.set(0, o.yaw, 0, .YXZ)); P.quaternion.slerp(FQQ, k); aligned = hypot(o.z!.x - p.x, o.z!.z - p.z) < 0.8 && P.quaternion.angleTo(FQQ) < 0.03
    }
    if o.ph == 0 {
        if o.vis == 0 {
            if aligned || o.t > 7 { if !foPlan() { foClear(); return }; o.vis = 1; o.t = 0 }
        } else {
            let D: Double = o.mode == "gate" ? Swift.max(8, drvT(o.s0!, o.sp!)) : 6, a = Swift.min(1, o.t / D), e = a * a * (3 - 2 * a)
            foBez(FV1, o.s0!, o.c0!, o.sp!, e); FVG.visible = true; FVG.position.set(FV1.x, o.el, FV1.z); foSteer(dt, 3, o.sn == 0); o.sn = 1
            if vehGuard(FVG, dt) { o.t -= dt } else if a >= 1 { o.ph = 1; o.t = 0 }
        }
    } else if o.ph == 1 {
        o.hp = Swift.min(1, o.t / 10)
        if o.t >= 10 { o.ph = 2; o.t = 0; toast("호스 연결 — 연료 보급 시작 (" + (o.mode == "gate" ? "연료차" : "충전기") + " · $" + toFixed(o.pr, 2) + "/kg)", "g") }
    } else if o.ph == 2 {
        let add = Swift.min(Swift.max(0, o.tg - st.fuel), (o.mode == "gate" ? 420 : 450) * dt); st.fuel += add; o.add += add
        if !CFG.free {
            st.fcA = st.fcA + add * o.pr; let c = floor(st.fcA); if c > 0 { st.fcA -= c; MONEY -= c; LED.fuel += c; o.cf += c }
            if o.mode == "gate" { o.sa += add * FSV_KG; let c2 = floor(o.sa); if c2 > 0 { o.sa -= c2; MONEY -= c2; LED.svc += c2; o.cs += c2 } }
            o.sv += dt; if o.sv > 1 { o.sv = 0; sv() }
        }
        if st.fuel >= o.tg - 0.5 { o.ph = 5; o.t = 0; toast("연료 보급 완료 · " + foSum() + " · 연결 유지 — \"모든 연결 해제\"로 분리", "g"); sv() }
    } else if o.ph == 5 {
        o.hp = 1
        if st.thr > 0.3 { o.nt -= dt; if o.nt < 0 { o.nt = 4; toast("연료차가 연결돼 있어요 — \"모든 연결 해제\"를 먼저 누르세요", "w") } }
    } else if o.ph == 3 {
        if o.h0 == nil { o.h0 = o.hp; let q = o.rt / 4; o.back = o.hp >= 1 ? 3 * cl(q.isNaN ? 0 : q, 0, 1) : 0; o.t = 0 }
        if o.back > 0 { o.back = Swift.max(0, o.back - dt) } else { o.p3 += dt }
        o.hp = Swift.max(0, o.h0! - o.p3 / 7); if o.hp <= 0 { o.ph = 4; o.t = 0; o.hp = 0; FZarm = 0 }
    } else {
        let a = Swift.min(1, o.t / Swift.max(7, drvT(o.s1!, o.sp!))), e = a * a * (3 - 2 * a)
        foBez(FV1, o.sp!, o.c1!, o.s1!, e); FVG.position.set(FV1.x, o.el, FV1.z); foSteer(dt, 2.4, false)
        if vehGuard(FVG, dt) { o.t -= dt } else if a >= 1 { foClear() }
    }
    if let b = FBC { b.visible = sin(now * 0.012) > 0 }
    foHose(now)
    if let f = fsUi, now - FUt > 250 { FUt = now; f() }
}

// PAPI, 터미널
final class PapiRec { let m: Mesh, i: Int; var w: Bool, s: Double; init(m: Mesh, i: Int, w: Bool, s: Double) { self.m = m; self.i = i; self.w = w; self.s = s } }
var PAPI: [PapiRec] = []
func core04_initPapi() {
    for rw in RW {
        for i in 0..<4 {
            let pp = mesh(BoxGeometry(3, 1.5, 2), MeshBasicMaterial(["color": i < 2 ? 0xffffff : 0xff2222]), rw.x - rw.w / 2 - 12 - Double(i) * 7, rw.el + 1, rw.z + rw.len / 2 - 300); S.add(pp); PAPI.append(PapiRec(m: pp, i: i, w: i < 2, s: 1))
        }
        let sx: Double = rw === RW[0] ? 1 : -1, x = rw.x + sx * 105
        // (원본의 if(0){...} 죽은 분기는 실행되지 않으므로 옮기지 않음)
        S.add(mesh(BoxGeometry(16, 7, 64), mat(0xe2d9c8), x, rw.el + 3.5, rw.z - 220), mesh(BoxGeometry(17, 3, 60), pm(0x12344d, 100), x, rw.el + 4, rw.z - 220), mesh(BoxGeometry(18, 1, 68), mat(0x8b3a2e), x, rw.el + 7.5, rw.z - 220), mesh(BoxGeometry(60, 0.15, 60), mat(0x4a4a44), x + sx * 60, rw.el + 0.1, rw.z - 220))
        let wx = rw.x - sx * (rw.w / 2 + 40), wz = rw.z + rw.len / 2 - 200, wc = mesh(ConeGeometry(1, 4.5, 10, 1, true), mat(0xff7a1a, ["side": DoubleSide]), wx + 2.2, rw.el + 8.6, wz); wc.rotation.z = -Double.pi / 2
        S.add(mesh(CylinderGeometry(0.25, 0.25, 9, 6), mat(0xf1f5f9), wx, rw.el + 4.5, wz), wc)
    }
}

// 도시: 도로, 건물(인스턴스), 야간 창문
var cityM: [Material] = []
var blds = OrderedMap<String, [[Double]]>()
func bldsAdd(_ key: String, _ b: [Double]) { var l = blds[key] ?? []; l.append(b); blds[key] = l }
func core04_initCity() {
    func tex(_ wall: String, _ glass: String) -> [Material] {
        let c = Canvas2D(64, 128), e = Canvas2D(64, 128)
        let g = c.getContext("2d"), k = e.getContext("2d")
        g.fillStyle = wall; g.fillRect(0, 0, 64, 128); k.fillStyle = "#000"; k.fillRect(0, 0, 64, 128)
        var y = 4.0
        while y < 124 {
            var x = 4.0
            while x < 60 {
                g.fillStyle = glass; g.fillRect(x, y, 5, 5)
                if random() < 0.4 { k.fillStyle = random() < 0.8 ? "#ffd27a" : "#bfe0ff"; k.fillRect(x, y, 5, 5) }
                x += 8
            }
            y += 8
        }
        let t = [c, e].map { (v: Canvas2D) -> CanvasTexture in let q = CanvasTexture(v); q.encoding = sRGBEncoding; q.anisotropy = Int(MAXA); return q }
        let side = MeshStandardMaterial(["map": t[0], "emissiveMap": t[1], "emissive": 0xffffff, "emissiveIntensity": 0, "roughness": 0.5, "metalness": 0.25]); cityM.append(side)
        let roof = mat(0x6b6f73); return [side, side, roof, roof, side, side]
    }
    let kinds = [tex("#b9b2a6", "#34495c"), tex("#8a5a48", "#26333f"), tex("#5d7f9c", "#a9d4ee"), tex("#d7dade", "#40576b")]
    var list: [[[Double]]] = [[], [], [], []]
    let road = mat(0x33363b), line = mat(0xd8c34a)
    // 도시: 사각형 안에서 중심은 빽빽하고 가장자리는 들쭉날쭉한 유기적 모양(잡음), 공원·빈터, 가장자리는 낮은 주택가. 도로는 건물이 있는 구간만.
    for (ci, cc) in CITY.enumerated() {
        let cx = cc[0], cz = cc[1], hx = cc[2], hz = cc[3]
        let sd = Double(ci) * 7.31 + SEED * 0.001
        func den(_ x: Double, _ z: Double) -> Double {
            let e = hypot((x - cx) / hx, (z - cz) / hz, 0)
            let n = nz(x * 0.0042 + sd, z * 0.0042 - sd) * 0.7 + nz(x * 0.013 - sd, z * 0.013 + sd) * 0.3
            return Swift.max(0, 1.14 - e * (0.74 + 0.6 * n) - (nz(x * 0.011 + sd * 2, z * 0.011 - sd) > 0.8 ? 0.6 : 0))
        }
        var x = cx - hx
        while x <= cx + hx {
            var a = 1e9, b = -1e9
            var z = cz - hz
            while z <= cz + hz { if den(x, z) > 0.1 { a = Swift.min(a, z); b = Swift.max(b, z) }; z += 45 }
            if b > a { S.add(mesh(BoxGeometry(14, 0.5, b - a + 14), road, x, 3.6, (a + b) / 2), mesh(BoxGeometry(0.7, 0.52, b - a + 14), line, x, 3.62, (a + b) / 2)) }
            x += 90
        }
        var z = cz - hz
        while z <= cz + hz {
            var a = 1e9, b = -1e9
            var x = cx - hx
            while x <= cx + hx { if den(x, z) > 0.1 { a = Swift.min(a, x); b = Swift.max(b, x) }; x += 45 }
            if b > a { S.add(mesh(BoxGeometry(b - a + 14, 0.48, 14), road, (a + b) / 2, 3.6, z)) }
            z += 90
        }
        x = cx - hx + 45
        while x < cx + hx {
            z = cz - hz + 45
            while z < cz + hz {
                let core = Swift.max(0, 1 - hypot((x - cx - 150) / hx, (z - cz) / hz, 0))
                for dx in [-19.0, 19.0] {
                    for dz in [-19.0, 19.0] {
                        let dd = den(x + dx, z + dz), y = terrain(x + dx, z + dz)
                        if y > 12 || y < 2.5 || random() > Swift.min(1, (dd - 0.06) / 0.4) || random() < 0.05 { continue }
                        let low = dd < 0.42
                        let w = low ? rnd(12, 22) : rnd(18, 30), d = low ? rnd(12, 22) : rnd(18, 30)
                        let h = low ? rnd(5, 12) : rnd(9, 24) + (random() < core ? rnd(25, 130) * core : 0)
                        let k = h > 55 ? 2 + Int(random() * 2) : Int(random() * 4)
                        list[k].append([x + dx, y, z + dz, w, h, d])
                        let key = String(Int(floor((x + dx) / 90))) + "," + String(Int(floor((z + dz) / 90)))
                        bldsAdd(key, [x + dx, y + h, z + dz, w / 2, d / 2])
                    }
                }
                z += 90
            }
            x += 90
        }
    }
    let box = BoxGeometry(1, 1, 1); box.translate(0, 0.5, 0); let o = Object3D()
    for (k, l) in list.enumerated() {
        let im = InstancedMesh(box, kinds[k][0], l.count); im.materials = kinds[k]
        for (i, b) in l.enumerated() { o.position.set(b[0], b[1], b[2]); o.scale.set(b[3], b[4], b[5]); o.updateMatrix(); im.setMatrixAt(i, o.matrix) }
        im.castShadow = true; im.receiveShadow = true; im.frustumCulled = false; S.add(im)
    }
}
func hitCity(_ p: V3) -> Bool {
    guard let l = blds[String(Int(floor(p.x / 90))) + "," + String(Int(floor(p.z / 90)))] else { return false }
    return l.contains { b in p.y - 2 < b[1] && abs(p.x - b[0]) < b[3] + 3 && abs(p.z - b[2]) < b[4] + 3 }
}

/* ===== 도로 메시 + 자동차 ===== */
let CAR_R = 2400.0
final class CarRun { var P: [[Double]]; var cum: [Double]; var L: Double; init(_ P: [[Double]], _ cum: [Double], _ L: Double) { self.P = P; self.cum = cum; self.L = L } }
final class CarRec { let r: CarRun; var s0: Double, v: Double; let d: Double, id: Int; var vis: Int, col: Int
    init(r: CarRun, s0: Double, v: Double, d: Double, id: Int, vis: Int, col: Int) { self.r = r; self.s0 = s0; self.v = v; self.d = d; self.id = id; self.vis = vis; self.col = col } }
final class CarGroup { var x: Double, z: Double, r: Double; var m: Object3D?; var runs: [CarRun]; var cars: [CarRec] = []; var spd: [Double]; var on = 0
    init(x: Double, z: Double, r: Double, m: Object3D?, runs: [CarRun], spd: [Double]) { self.x = x; self.z = z; self.r = r; self.m = m; self.runs = runs; self.spd = spd } }
var CG: [CarGroup] = []
let CO = Object3D()
var carMesh: InstancedMesh? = nil, lampMesh: InstancedMesh? = nil, lampMat: MeshBasicMaterial? = nil
func core04_initRoads() {
    let asph: CanvasTexture = {
        let c = Canvas2D(64, 128); let g = c.getContext("2d"); g.fillStyle = "#3b3e43"; g.fillRect(0, 0, 64, 128)
        for _ in 0..<500 { let v = Int(40 + random() * 40); g.fillStyle = "rgba(" + String(v) + "," + String(v) + "," + String(v) + ",.35)"; g.fillRect(rnd(0, 64), rnd(0, 128), rnd(1, 3), rnd(1, 3)) }
        g.fillStyle = "#e8e8e8"; g.fillRect(3, 0, 2, 128); g.fillRect(59, 0, 2, 128); g.fillStyle = "#e0b92e"; g.fillRect(31, 0, 2, 64)
        let t = CanvasTexture(c); t.wrapS = RepeatWrapping; t.wrapT = RepeatWrapping; t.anisotropy = Int(MAXA); t.encoding = sRGBEncoding; return t
    }()
    let rmat = MeshStandardMaterial(["map": asph, "roughness": 0.92, "metalness": 0, "polygonOffset": true, "polygonOffsetFactor": -3, "polygonOffsetUnits": -3])
    func mkRun(_ P: [[Double]]) -> CarRun {
        var cum = [0.0]
        if P.count > 1 { for i in 1..<P.count { cum.append(cum[i - 1] + hypot(P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1], 0)) } }
        return CarRun(P, cum, cum[cum.count - 1])
    }
    func ribbon(_ r: CarRun, _ w: Double, _ ex: Double = 0, _ dy: Double = 0.3) -> BufferGeometry {
        var pos: [Double] = [], uv: [Double] = [], ix: [Int] = []
        let n = r.P.count, hw = (w != 0 ? w : 11) / 2 + ex
        for i in 0..<n {
            let a = r.P[Swift.max(0, i - 1)], b = r.P[Swift.min(n - 1, i + 1)], dx = b[0] - a[0], dz = b[1] - a[1]
            let l0 = hypot(dx, dz, 0), l = l0 != 0 ? l0 : 1, nx = -dz / l * hw, nz2 = dx / l * hw, p = r.P[i]
            for s in [-1.0, 1.0] { let x = p[0] + nx * s, z = p[1] + nz2 * s; pos.append(contentsOf: [x, terrain(x, z) + dy, z]); uv.append(contentsOf: [s < 0 ? 0 : 1, r.cum[i] / 16]) }
        }
        for i in 0..<(n - 1) { let a = i * 2; ix.append(contentsOf: [a, a + 1, a + 2, a + 1, a + 3, a + 2]) }
        let g = BufferGeometry(); g.setAttribute("position", Float32BufferAttribute(pos, 3)); g.setAttribute("uv", Float32BufferAttribute(uv, 2)); g.setIndex(ix); g.computeVertexNormals(); return g
    }
    let smat = MeshStandardMaterial(["color": 0x6e6a5a, "roughness": 1, "polygonOffset": true, "polygonOffsetFactor": -2, "polygonOffsetUnits": -2])
    for rd in ROADS {
        let P = rd.p, r = mkRun(P), m = Group(), ra = Mesh(ribbon(r, rd.w), rmat), rb = Mesh(ribbon(r, rd.w, 2.6, 0.2), smat)
        ra.receiveShadow = true; rb.receiveShadow = true; m.add(rb, ra); S.add(m)
        let cx = P.reduce(0.0) { $0 + $1[0] } / Double(P.count), cz = P.reduce(0.0) { $0 + $1[1] } / Double(P.count)
        var rad = 0.0; for p in P { rad = Swift.max(rad, hypot(p[0] - cx, p[1] - cz, 0)) }
        CG.append(CarGroup(x: cx, z: cz, r: rad + 20, m: m, runs: [r], spd: [20, 30]))
    }
    do {
        let pg = CircleGeometry(15, 28); pg.rotateX(-Double.pi / 2)
        let pmm = MeshStandardMaterial(["color": 0x3b3e43, "roughness": 0.95, "polygonOffset": true, "polygonOffsetFactor": -4, "polygonOffsetUnits": -4])
        for v in VIL { let o = mesh(pg, pmm, v[0], terrain(v[0], v[1]) + 0.34, v[1]); o.receiveShadow = true; S.add(o) }
    }
    for cc in CITY {
        let cx = cc[0], cz = cc[1], hx = cc[2], hz = cc[3]
        var rs: [CarRun] = []
        var x = cx - hx; while x <= cx + hx { rs.append(mkRun([[x, cz - hz, 3.86], [x, cz + hz, 3.86]])); x += 90 }
        var z = cz - hz; while z <= cz + hz { rs.append(mkRun([[cx - hx, z, 3.86], [cx + hx, z, 3.86]])); z += 90 }
        CG.append(CarGroup(x: cx, z: cz, r: hypot(hx, hz, 0) + 20, m: nil, runs: rs, spd: [8, 14]))
    }
    var CN = 0; let PAL = [0xf2f2f2, 0xf2f2f2, 0x1a1a1c, 0x9aa0a6, 0xb8261a, 0x1f4f9c, 0x2d6b3f, 0xd9a22b, 0x5b5f66]
    for g in CG {
        let n = g.runs.count == 1 ? Swift.max(1, Int(jsRound(g.runs[0].L / 340))) : 26
        var k = 0
        while k < n && CN < 1600 {
            let r = g.runs[Int(floor(srng() * Double(g.runs.count)))]
            let s0 = srng() * r.L, v = g.spd[0] + srng() * (g.spd[1] - g.spd[0]), d: Double = srng() < 0.5 ? 1 : -1, col = PAL[Int(floor(srng() * Double(PAL.count)))]
            g.cars.append(CarRec(r: r, s0: s0, v: v, d: d, id: CN, vis: 0, col: col)); CN += 1
            k += 1
        }
    }
    for g in CG {
        var by: [ObjectIdentifier: [CarRec]] = [:], order: [CarRun] = []
        for c in g.cars { c.v = (g.spd[0] + g.spd[1]) / 2; let key = ObjectIdentifier(c.r); if by[key] == nil { by[key] = []; order.append(c.r) }; by[key]!.append(c) }
        for r in order { let a = by[ObjectIdentifier(r)]!
            for d in [1.0, -1.0] { let b = a.filter { $0.d == d }; for (i, c) in b.enumerated() { c.s0 = (Double(i) + 0.5) / Double(b.count) * r.L } } }
    }
    if CN != 0 {
        let B = BoxGeometry(1, 1, 1), K = [0.02, 0.02, 0.02]
        let carG = mg([MgPart(g: B, s: [1.9, 0.7, 4.4], p: [0, 0.7, 0], c: [1, 1, 1]), MgPart(g: B, s: [1.65, 0.55, 2.3], p: [0, 1.3, -0.25], c: [0.1, 0.13, 0.17]),
            MgPart(g: B, s: [0.28, 0.6, 0.7], p: [-0.9, 0.3, 1.4], c: K), MgPart(g: B, s: [0.28, 0.6, 0.7], p: [0.9, 0.3, 1.4], c: K), MgPart(g: B, s: [0.28, 0.6, 0.7], p: [-0.9, 0.3, -1.4], c: K), MgPart(g: B, s: [0.28, 0.6, 0.7], p: [0.9, 0.3, -1.4], c: K)])
        let lampG = mg([MgPart(g: B, s: [0.4, 0.2, 0.1], p: [-0.65, 0.78, 2.2], c: [1, 0.96, 0.8]), MgPart(g: B, s: [0.4, 0.2, 0.1], p: [0.65, 0.78, 2.2], c: [1, 0.96, 0.8]), MgPart(g: B, s: [0.4, 0.2, 0.1], p: [-0.65, 0.8, -2.2], c: [1, 0.05, 0.03]), MgPart(g: B, s: [0.4, 0.2, 0.1], p: [0.65, 0.8, -2.2], c: [1, 0.05, 0.03])])
        lampMat = MeshBasicMaterial(["vertexColors": true])
        carMesh = InstancedMesh(carG, MeshStandardMaterial(["vertexColors": true, "roughness": 0.35, "metalness": 0.55]), CN); lampMesh = InstancedMesh(lampG, lampMat!, CN)
        CO.position.set(0, -9999, 0); CO.scale.setScalar(0); CO.updateMatrix(); let cc = Color()
        for g in CG { for c in g.cars { carMesh!.setColorAt(c.id, cc.setHex(c.col)); carMesh!.setMatrixAt(c.id, CO.matrix); lampMesh!.setMatrixAt(c.id, CO.matrix) } }
        carMesh!.instanceColor!.needsUpdate = true
        for m in [carMesh!, lampMesh!] { m.frustumCulled = false; S.add(m) }
    }
}

// 도로변: 전신주 + 전선 + 가로수
func core04_initRoadside() {
    let B = BoxGeometry(1, 1, 1)
    let pg = mg([MgPart(g: B, s: [0.35, 9, 0.35], p: [0, 4.5, 0], c: [0.33, 0.26, 0.2]), MgPart(g: B, s: [3.2, 0.2, 0.2], p: [0, 8.4, 0], c: [0.28, 0.22, 0.17]), MgPart(g: B, s: [2.2, 0.18, 0.18], p: [0, 7.5, 0], c: [0.28, 0.22, 0.17])])
    let pmm = InstancedMesh(pg, MeshStandardMaterial(["vertexColors": true, "roughness": 0.9]), 2600), tm = InstancedMesh(TG.oak, TM, 7000)
    let o = Object3D(), col = Color(); var wv: [Double] = []; var np = 0, nt = 0
    func bad(_ x: Double, _ z: Double, _ m: Double) -> Bool { return inCity(x, z, m) || rwAt(x, z, m) != nil || platAt(x, z, 20) }
    for rd in ROADS {
        let P = rd.p, hw = (rd.w != 0 ? rd.w : 11) / 2
        var ap = 0.0, at = 0.0
        struct Pole { var x: Double, z: Double, y: Double, lx: Double, lz: Double }
        var prev: Pole? = nil
        var i = 1
        while i < P.count {
            defer { i += 1 }
            let a = P[i - 1], b = P[i], dx = b[0] - a[0], dz = b[1] - a[1], l0 = hypot(dx, dz, 0), l = l0 != 0 ? l0 : 1, tx = dx / l, tz = dz / l
            ap += l; at += l
            if ap >= 60 && np < 2600 {
                ap = 0
                let off = hw + 4.5, x = b[0] - tz * off, z = b[1] + tx * off, y = terrain(x, z)
                if bad(x, z, 40) || y < 1.5 { prev = nil }
                else {
                    o.position.set(x, y - 0.2, z); o.rotation.set(0, atan2(-tx, -tz), 0); o.scale.set(1, 1, 1); o.updateMatrix(); pmm.setMatrixAt(np, o.matrix); np += 1
                    let cur = Pole(x: x, z: z, y: y + 8.4, lx: -tz, lz: tx)
                    if let pv = prev, hypot(x - pv.x, z - pv.z, 0) < 90 {
                        for s in [-1.4, 0.0, 1.4] {
                            let x0 = pv.x + pv.lx * s, z0 = pv.z + pv.lz * s, x1 = x + cur.lx * s, z1 = z + cur.lz * s
                            wv.append(contentsOf: [x0, pv.y, z0, (x0 + x1) / 2, (pv.y + cur.y) / 2 - 0.8, (z0 + z1) / 2, (x0 + x1) / 2, (pv.y + cur.y) / 2 - 0.8, (z0 + z1) / 2, x1, cur.y, z1])
                        }
                    }
                    prev = cur
                }
            }
            if at >= 11 && nt < 7000 {
                at = 0; if srng() < 0.3 { continue }
                let sd: Double = srng() < 0.5 ? -1 : 1, off = hw + 7 + srng() * 10, x = b[0] - tz * off * sd, z = b[1] + tx * off * sd, y = terrain(x, z)
                if bad(x, z, 50) || y < 2.5 || y > 60 { continue }
                let th = 7 + srng() * 7
                o.position.set(x, y - 0.3, z); o.rotation.set(0, srng() * 6.28, 0); o.scale.set(th * 0.26, th * 0.72, th * 0.26); o.updateMatrix(); tm.setMatrixAt(nt, o.matrix)
                col.setRGB(0.85 + srng() * 0.3, 0.85 + srng() * 0.3, 0.85 + srng() * 0.3); tm.setColorAt(nt, col); nt += 1
            }
        }
    }
    pmm.count = np; tm.count = nt
    for m in [pmm, tm] { m.frustumCulled = false; m.castShadow = false; S.add(m) }
    pmm.castShadow = true
    if !wv.isEmpty {
        let lg = BufferGeometry(); lg.setAttribute("position", Float32BufferAttribute(wv, 3))
        let ls = LineSegments(lg, LineBasicMaterial(["color": 0x1b1b1d])); ls.frustumCulled = false; S.add(ls)
    }
}
func hideCar(_ c: CarRec) {
    if c.vis == 0 { return }
    CO.position.set(0, -9999, 0); CO.scale.setScalar(0); CO.updateMatrix(); carMesh!.setMatrixAt(c.id, CO.matrix); lampMesh!.setMatrixAt(c.id, CO.matrix); c.vis = 0
}
func carsTick(_ t: Double) {
    guard let carMesh = carMesh, let lampMesh = lampMesh else { return }
    let cp = C.position; var dirty = false
    lampMat!.color.setScalar(0.35 + 0.65 * Swift.min(1, NI * 1.3))
    for g in CG {
        let gd = hypot(cp.x - g.x, cp.z - g.z, 0)
        if let m = g.m { m.visible = gd < g.r + 13500 }
        if gd > g.r + CAR_R { if g.on != 0 { g.on = 0; for c in g.cars { hideCar(c) }; dirty = true }; continue }
        g.on = 1; dirty = true
        for c in g.cars {
            let r = c.r, L = r.L, cum = r.cum
            var s = jsMod(c.s0 + c.v * t, L); if c.d < 0 { s = L - s }
            var lo = 0, hi = cum.count - 1
            while hi - lo > 1 { let m = (lo + hi) >> 1; if cum[m] <= s { lo = m } else { hi = m } }
            let a = r.P[lo], b = r.P[hi], sg = cum[hi] - cum[lo], seg = sg != 0 ? sg : 1, u = (s - cum[lo]) / seg
            var fx = (b[0] - a[0]) / seg, fz = (b[1] - a[1]) / seg; if c.d < 0 { fx = -fx; fz = -fz }
            let x = a[0] + (b[0] - a[0]) * u - fz * 3, z = a[1] + (b[1] - a[1]) * u + fx * 3, dx = cp.x - x, dz = cp.z - z
            if dx * dx + dz * dz > CAR_R * CAR_R { hideCar(c); continue }
            CO.position.set(x, a[2] + (b[2] - a[2]) * u + 0.05, z); CO.rotation.set(0, atan2(fx, fz), 0); CO.scale.setScalar(1); CO.updateMatrix()
            carMesh.setMatrixAt(c.id, CO.matrix); lampMesh.setMatrixAt(c.id, CO.matrix); c.vis = 1
        }
    }
    if dirty { carMesh.instanceMatrix.needsUpdate = true; lampMesh.instanceMatrix.needsUpdate = true }
}

// 농촌: 논, 가정집, 정원수
func core04_initRural() {
    let rr = srng
    let B = BoxGeometry(1, 1, 1); B.translate(0, 0.5, 0)
    func ok(_ x: Double, _ z: Double, _ m: Double) -> Bool {
        let y = terrain(x, z)
        return y > 2.5 && y < 4 && cityD(x, z) > m && rwAt(x, z, m + 150) == nil && !platAt(x, z, m) && (m > 100 || !onRoad(x, z, m))
    }
    func mk(_ g: BufferGeometry, _ m: Material, _ N: Int) -> InstancedMesh { let im = InstancedMesh(g, m, N); im.frustumCulled = false; im.receiveShadow = true; S.add(im); return im }
    let o = Object3D(), c = Color(), PN = Int(jsRound(7000 * MAPSZ * MAPSZ))
    let bd = mk(B, mat(0x7a8444, ["roughness": 0.95, "polygonOffset": true, "polygonOffsetFactor": -1, "polygonOffsetUnits": -1]), PN)
    let rf = mk(B, mat(0xffffff, ["roughness": 0.9, "polygonOffset": true, "polygonOffsetFactor": -1, "polygonOffsetUnits": -2]), PN)
    let wf = mk(B, mat(0x6d9bb8, ["roughness": 0.07, "metalness": 0.15, "envMapIntensity": 1.7, "polygonOffset": true, "polygonOffsetFactor": -1, "polygonOffsetUnits": -2]), PN)
    let RC = [0x5fa03a, 0x79b246, 0x9cc24f, 0xc2c54e, 0x4f9a45]; var seen = Set<String>(); var nb = 0, nr = 0, nw = 0
    func k2(_ x: Double, _ z: Double) -> String { return jsNumberString(x) + "," + jsNumberString(z) }
    var i = 0
    while Double(i) < 90000 * MAPSZ * MAPSZ && nb < PN {
        defer { i += 1 }
        let x = jsRound((TOX + (rr() - 0.5) * TW) / 70) * 70, z = jsRound((TOZ + (rr() - 0.5) * TH) / 52) * 52, key = k2(x, z)
        if seen.contains(key) || nz(x * 0.0016 + 3, z * 0.0016 + 8) < 0.52 || !ok(x, z, 40) { continue }
        var all = true
        for q in [[-1.0, -1.0], [1, -1], [-1, 1], [1, 1]] { let y = terrain(x + q[0] * 33, z + q[1] * 24); if !(y > 2.45 && y < 4) { all = false; break } }
        if !all { continue }
        seen.insert(key); let y = terrain(x, z)
        o.rotation.set(0, 0, 0); o.position.set(x, y - 0.35, z); o.scale.set(66, 0.85, 48); o.updateMatrix(); bd.setMatrixAt(nb, o.matrix); nb += 1
        o.scale.set(61, 1.1, 43); o.updateMatrix()
        if rr() < 0.3 { wf.setMatrixAt(nw, o.matrix); nw += 1 }
        else { rf.setMatrixAt(nr, o.matrix); c.setHex(RC[Int(rr() * 5)]); c.offsetHSL(0, 0, (rr() - 0.5) * 0.06); rf.setColorAt(nr, c); nr += 1 }
    }
    bd.count = nb; rf.count = nr; wf.count = nw
    let HN = 4600, TN = 5200, hb = mk(B, mat(0xffffff, ["roughness": 0.85, "emissive": 0x5a3a14, "emissiveIntensity": 0]), HN), rg = ConeGeometry(0.78, 1, 4); rg.rotateY(Double.pi / 4); rg.translate(0, 0.5, 0)
    let hr = mk(rg, mat(0xffffff, ["roughness": 0.8]), HN), tr = mk(TG.oak, TM, TN)
    cityM.append(hb.material)
    let WL = [0xf1e7d0, 0xe8e2d6, 0xd9c9a8, 0xf4f1ea, 0xcfd8dc], RL = [0xa8432f, 0x7a4a35, 0x3f5f7a, 0x5a5f66, 0x8b3a2e]; var nh = 0, nt = 0
    func near(_ x: Double, _ z: Double) -> Bool { return seen.contains(k2(jsRound(x / 70) * 70, jsRound(z / 52) * 52)) }
    var RH: [String: [[Double]]] = [:]
    func rd(_ x: Double, _ z: Double) -> Double {
        var m = 1e9; let a = Int(floor(x / 60)), b = Int(floor(z / 60))
        for i in (a - 1)...(a + 1) { for j in (b - 1)...(b + 1) { if let L = RH[String(i) + "," + String(j)] { for p in L { let d = hypot(p[0] - x, p[1] - z, 0) - p[2] / 2; if d < m { m = d } } } } }
        return m
    }
    func hok(_ x: Double, _ z: Double) -> Bool {
        let y = terrain(x, z); return y > 2.5 && y < 4.2 && cityD(x, z) > 40 && rwAt(x, z, 150) == nil && !platAt(x, z, 40) && !near(x, z) && rd(x, z) > 13
    }
    for rdd in ROADS {
        let P = rdd.p
        for i in 0..<P.count {
            let p = P[i], q = i + 1 < P.count ? P[i + 1] : p
            for f in [0.0, 0.5] { let x = p[0] + (q[0] - p[0]) * f, z = p[1] + (q[1] - p[1]) * f, k = String(Int(floor(x / 60))) + "," + String(Int(floor(z / 60))); RH[k, default: []].append([x, z, rdd.w != 0 ? rdd.w : 11]) }
        }
    }
    func addH(_ x: Double, _ z: Double, _ ry: Double, _ w: Double, _ d: Double, _ h: Double, _ rh: Double) -> Bool {
        if nh >= HN { return false }
        let y = terrain(x, z) - 0.25
        o.rotation.set(0, ry, 0); o.position.set(x, y, z); o.scale.set(w, h, d); o.updateMatrix(); hb.setMatrixAt(nh, o.matrix); c.setHex(WL[Int(rr() * 5)]); hb.setColorAt(nh, c)
        o.position.set(x, y + h, z); o.scale.set(w * 1.04, rh, d * 1.04); o.updateMatrix(); hr.setMatrixAt(nh, o.matrix); c.setHex(RL[Int(rr() * 5)]); hr.setColorAt(nh, c); nh += 1
        let key = String(Int(floor(x / 90))) + "," + String(Int(floor(z / 90)))
        bldsAdd(key, [x, y + h + rh * 0.4, z, Swift.max(w, d) / 2, Swift.max(w, d) / 2])
        var q = 0
        while q < 2 && nt < TN {
            defer { q += 1 }
            let tx = x + (rr() - 0.5) * 30, tz = z + (rr() - 0.5) * 30, ty = terrain(tx, tz)
            if ty < 2.5 || ty > 4.2 || near(tx, tz) || rd(tx, tz) < 9 || hypot(tx - x, tz - z, 0) < w * 0.7 { continue }
            let th = 6 + rr() * 6
            o.rotation.set(0, rr() * 6, 0); o.position.set(tx, ty - 0.3, tz); o.scale.set(th * 0.2, th * 0.72, th * 0.2); o.updateMatrix(); tr.setMatrixAt(nt, o.matrix)
            c.setRGB(0.85 + rr() * 0.3, 0.85 + rr() * 0.3, 0.85 + rr() * 0.3); tr.setColorAt(nt, c); nt += 1
        }
        return true
    }
    for v in VIL {
        let big = v.count > 2 && v[2] != 0, rad: Double = big ? 260 : 190, cap = big ? 46 : 28; var cnt = 0
        for rdd in ROADS {
            let P = rdd.p; var acc = 1e3; var i = 1
            while i < P.count && cnt < cap {
                defer { i += 1 }
                let a = P[i - 1], b = P[i], dx = b[0] - a[0], dz = b[1] - a[1], l0 = hypot(dx, dz, 0), l = l0 != 0 ? l0 : 1
                acc += l
                if hypot(b[0] - v[0], b[1] - v[1], 0) > rad || acc < 20 + rr() * 8 { continue }
                acc = 0; let tx = dx / l, tz = dz / l
                for sd in [-1.0, 1.0] {
                    if rr() < 0.25 { continue }
                    let off = (rdd.w != 0 ? rdd.w : 7) / 2 + 14 + rr() * 8, x = b[0] - tz * off * sd, z = b[1] + tx * off * sd
                    if !hok(x, z) { continue }
                    let d0 = 6 + rr() * 3.5, ry0 = atan2(-tz, tx)
                    if addH(x, z, ry0, 7 + rr() * 4, d0, 3 + rr() * 1.6, 2.1 + rr() * 1.3) { cnt += 1 }
                    let o2 = off + d0 + 9 + rr() * 5, x2 = b[0] - tz * o2 * sd, z2 = b[1] + tx * o2 * sd
                    if rr() < 0.5 && hok(x2, z2) && addH(x2, z2, ry0, 7 + rr() * 4, 6 + rr() * 3.5, 3 + rr() * 1.6, 2.1 + rr() * 1.3) { cnt += 1 }
                }
            }
        }
        // (원본의 for(k<0) 빈 루프는 실행되지 않음)
        for _ in 0..<8 {
            let an = rr() * 6.28, x = v[0] + cos(an) * 30, z = v[1] + sin(an) * 30
            if hok(x, z) { _ = addH(x, z, Double(Int(rr() * 4)) * 1.5708, 15 + rr() * 6, 10 + rr() * 3, 5 + rr() * 2, 3); break }
        }
    }
    hb.count = nh; hr.count = nh; tr.count = nt
}

// 야간 은은한 빛 번짐 (활주로·관제탑·승강장·도시·집)
var GLAP = 0
var GLM: ShaderMaterial!, GLO: Points!, GLMD: ShaderMaterial!, GLD: Points!
func core04_initGlow() {
    GLAP = GLP.count
    blds.forEach { a, _ in
        for b in a {
            let y: Double = Swift.max(3, b[1] * 0.55)
            let g: Double = 0.78 + random() * 0.1, bl: Double = 0.45 + random() * 0.15
            let sz: Double = Swift.min(Swift.max(b[3], b[4]) * 3.2 + 6, 46)
            GLP.append(contentsOf: [b[0], y, b[2], 1, g, bl, sz])
        }
    }
    let map: CanvasTexture = {
        let c = Canvas2D(64, 64); let g = c.getContext("2d"), gr = g.createRadialGradient(32, 32, 0, 32, 32, 32)
        gr.addColorStop(0, "rgba(255,255,255,1)"); gr.addColorStop(0.2, "rgba(255,255,255,.5)"); gr.addColorStop(0.55, "rgba(255,255,255,.12)"); gr.addColorStop(1, "rgba(255,255,255,0)")
        g.fillStyle = gr; g.fillRect(0, 0, 64, 64); return CanvasTexture(c)
    }()
    // 점 스프라이트용 MSL: attribute sz/cl 은 맨이름, gl_PointSize/gl_PointCoord 는 렌더러가 제공
    func glMat() -> ShaderMaterial {
        return ShaderMaterial(["transparent": true, "depthWrite": false, "blending": AdditiveBlending,
            "uniforms": ["uA": UniformValue(0.0), "uS": UniformValue(600.0), "uM": UniformValue(map)] as [String: UniformValue],
            "varyings": "float3 vC; float vF;",
            "vertexShader": "float4 mv=modelViewMatrix*float4(position,1.);float d=-mv.z;vC=cl;vF=1.-smoothstep(5000.,13000.,d);gl_PointSize=clamp(sz*u.uS/max(d,1.),1.5,70.);gl_Position=projectionMatrix*mv;",
            "fragmentShader": "float t=t_uM.sample(s_uM,gl_PointCoord).a;gl_FragColor=float4(vC,t*u.uA*vF);"])
    }
    GLM = glMat()
    GLO = {
        let n = GLP.count / 7; var ps = [Float](repeating: 0, count: n * 3), cs = [Float](repeating: 0, count: n * 3), sz = [Float](repeating: 0, count: n)
        for i in 0..<n { for k in 0..<3 { ps[i * 3 + k] = Float(GLP[i * 7 + k]); cs[i * 3 + k] = Float(GLP[i * 7 + 3 + k]) }; sz[i] = Float(GLP[i * 7 + 6]) }
        let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(ps, 3)); g.setAttribute("cl", BufferAttribute(cs, 3)); g.setAttribute("sz", BufferAttribute(sz, 1))
        let o = Points(g, GLM); o.frustumCulled = false; o.visible = false; S.add(o); return o
    }()
    // 공항 등화는 낮에도 켜 둔다 (도시 불빛은 밤에만)
    GLMD = glMat()
    GLD = {
        let g = BufferGeometry(), n = GLAP / 7
        let pa = GLO.geometry.attributes["position"]!.array, ca = GLO.geometry.attributes["cl"]!.array, sa = GLO.geometry.attributes["sz"]!.array
        let ps = Array(pa[0..<(n * 3)]), cs = Array(ca[0..<(n * 3)]), sz = sa[0..<n].map { Float(Double($0) * 0.55) }
        g.setAttribute("position", BufferAttribute(ps, 3)); g.setAttribute("cl", BufferAttribute(cs, 3)); g.setAttribute("sz", BufferAttribute(sz, 1))
        let o = Points(g, GLMD); o.frustumCulled = false; S.add(o); return o
    }()
}

// 구름 (스프라이트 기반 실사형 적운/층운/적란운 + 시간대별 색조)
func core04_initClouds() {
    clouds = Group()
    func cloudTex() -> CanvasTexture {
        let c = Canvas2D(256, 256); let g = c.getContext("2d")
        for _ in 0..<36 {
            let a = rnd(0, 6.283), rr = pow(random(), 0.7) * 86, x = 128 + cos(a) * rr * 1.25, y = 138 + sin(a) * rr * 0.55, rd = rnd(26, 54) * (1 - rr / 200), gr = g.createRadialGradient(x, y, 0, x, y, rd)
            gr.addColorStop(0, "rgba(255,255,255,.55)"); gr.addColorStop(0.55, "rgba(255,255,255,.27)"); gr.addColorStop(1, "rgba(255,255,255,0)"); g.fillStyle = gr; g.beginPath(); g.arc(x, y, rd, 0, 7); g.fill()
        }
        g.globalCompositeOperation = "source-atop"; let lg = g.createLinearGradient(0, 56, 0, 218); lg.addColorStop(0, "rgba(255,252,246,.55)"); lg.addColorStop(0.5, "rgba(235,240,248,0)"); lg.addColorStop(1, "rgba(118,134,162,.78)"); g.fillStyle = lg; g.fillRect(0, 0, 256, 256)
        g.globalCompositeOperation = "destination-out"; let fg = g.createLinearGradient(0, 188, 0, 238); fg.addColorStop(0, "rgba(0,0,0,0)"); fg.addColorStop(1, "rgba(0,0,0,1)"); g.fillStyle = fg; g.fillRect(0, 188, 256, 68)
        let t = CanvasTexture(c); t.encoding = sRGBEncoding; return t
    }
    let CT = [0, 1, 2, 3, 4].map { _ in cloudTex() }; var CMs: [Material] = []
    for t in CT { for k in 0..<3 { let m = SpriteMaterial(["map": t, "transparent": true, "depthWrite": false, "toneMapped": false, "opacity": 0.93]); m.userData = ["k": k]; CMs.append(m) } }
    for _ in 0..<150 {
        let kind = random() < 0.6 ? 0 : (random() < 0.65 ? 1 : 2), g = Group(), cnt = kind == 1 ? 10 : (kind == 2 ? 24 : 16)
        let W: Double = kind == 1 ? 1100 : (kind == 2 ? 560 : 480), Hh: Double = kind == 1 ? 70 : (kind == 2 ? 650 : 260)
        for i in 0..<cnt {
            let u = rnd(-1, 1), w = rnd(-1, 1), rr = Swift.min(1, u * u + w * w), yy = pow(random(), 1.2) * Hh * (1 - rr * 0.75), tier = yy > Hh * 0.62 ? 2 : (yy > Hh * 0.28 ? 1 : 0)
            let base: Double = kind == 1 ? rnd(220, 380) : rnd(150, 330)
            let s = base * (kind == 2 ? (1.15 - yy / Hh * 0.55) : 1) * (1 - rr * 0.35), sp = Sprite(CMs[(i % 5) * 3 + tier] as! SpriteMaterial)
            sp.position.set(u * W * 0.5, yy, w * W * 0.32); sp.scale.set(s * 1.25, s * 0.95, 1); g.add(sp)
        }
        g.position.set(rnd(-14000, 15000), rnd(550, 1900), rnd(-21000, 9500)); clouds.add(g)
    }
    cloudMats = CMs; S.add(clouds)
    cloudTint(0)
}
let CTINT: [[[Double]]] = [[[0.7, 0.76, 0.86], [0.93, 0.96, 1], [1, 1, 1]], [[0.5, 0.38, 0.45], [0.96, 0.66, 0.55], [1, 0.86, 0.7]], [[0.07, 0.09, 0.15], [0.13, 0.17, 0.26], [0.2, 0.25, 0.36]]]
func cloudTint(_ t: Int) { for m in cloudMats { let c = CTINT[t][m.userData["k"] as! Int]; (m as! SpriteMaterial).color.setRGB(c[0], c[1], c[2]) } }
// 그림자(블롭)
func core04_initShadowBlob() {
    let c = Canvas2D(128, 128); let g = c.getContext("2d"); g.fillStyle = "rgba(0,0,0,.6)"; g.shadowColor = "rgba(0,0,0,.85)"; g.shadowBlur = 7
    g.beginPath(); g.ellipse(64, 64, 6, 56, 0, 0, 7); g.fill(); g.beginPath(); g.moveTo(64, 46); g.lineTo(6, 82); g.lineTo(8, 92); g.lineTo(64, 72); g.lineTo(120, 92); g.lineTo(122, 82); g.closePath(); g.fill()
    g.beginPath(); g.moveTo(64, 100); g.lineTo(38, 118); g.lineTo(40, 122); g.lineTo(64, 112); g.lineTo(88, 122); g.lineTo(90, 118); g.closePath(); g.fill()
    let sg = PlaneGeometry(1, 1); sg.rotateX(-Double.pi / 2)
    let sh = mesh(sg, MeshBasicMaterial(["map": CanvasTexture(c), "transparent": true, "depthWrite": false, "polygonOffset": true, "polygonOffsetFactor": -8, "polygonOffsetUnits": -8, "fog": false]))
    sh.renderOrder = 1; shadow = sh; S.add(sh)
}

/* ===================== 파티클 ===================== */
final class Part {
    let s: Sprite; let v = V3(); var life = 0.0, max = 1.0, sz = 1.0, k = 0, g = 0.0, d = 1.0, sp = 0.0
    init(_ s: Sprite) { self.s = s }
}
var PT: [Part] = []
var ptex: CanvasTexture!
var pi = 0
// k: 0 연기, 1 불꽃, 2 소화제, 3 물
// 256px 절차적 텍스처: 연기(구름형)·화염·불꽃·섬광
var PX: [[Texture]] = []
let SC0 = Color(0x1d1a18), SC1 = Color(0x8d8883), DC = Color(0x9c8c72)
let FST: [(Double, Color)] = [(1, Color(0xfff4c8)), (0.65, Color(0xffa43a)), (0.35, Color(0xe5420f)), (0, Color(0x3a1006))]
func core04_initParticles() {
    ptex = {
        let c = Canvas2D(64, 64); let g = c.getContext("2d"), r = g.createRadialGradient(32, 32, 0, 32, 32, 32)
        r.addColorStop(0, "rgba(255,255,255,1)"); r.addColorStop(1, "rgba(255,255,255,0)"); g.fillStyle = r; g.fillRect(0, 0, 64, 64); return CanvasTexture(c)
    }()
    for _ in 0..<1700 {
        let s = Sprite(SpriteMaterial(["map": ptex!, "transparent": true, "depthWrite": false])); s.visible = false; S.add(s); PT.append(Part(s))
    }
    func mk(_ f: (Canvas2DContext) -> Void) -> Texture {
        let c = Canvas2D(256, 256); let g = c.getContext("2d"); f(g)
        let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA); return t
    }
    func blob(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ r: Double, _ a: Double) {
        let gr = g.createRadialGradient(x, y, 0, x, y, r)
        gr.addColorStop(0, "rgba(255,255,255," + jsNumberString(a) + ")"); gr.addColorStop(0.6, "rgba(255,255,255," + jsNumberString(a * 0.45) + ")"); gr.addColorStop(1, "rgba(255,255,255,0)")
        g.fillStyle = gr; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill()
    }
    func edge(_ g: Canvas2DContext) {
        g.globalCompositeOperation = "destination-in"; let gr = g.createRadialGradient(128, 128, 40, 128, 128, 126)
        gr.addColorStop(0, "#fff"); gr.addColorStop(1, "rgba(255,255,255,0)"); g.fillStyle = gr; g.fillRect(0, 0, 256, 256); g.globalCompositeOperation = "source-over"
    }
    func smoke() -> Texture {
        return mk { g in
            for _ in 0..<26 { let a = rnd(0, 6.283), d = random().squareRoot() * 66; blob(g, 128 + cos(a) * d, 128 + sin(a) * d, rnd(26, 54), rnd(0.25, 0.5)) }
            edge(g)
        }
    }
    func fire() -> Texture {
        return mk { g in
            for _ in 0..<18 { let a = rnd(0, 6.283), d = random().squareRoot() * 52; blob(g, 128 + cos(a) * d, 128 + sin(a) * d, rnd(24, 48), rnd(0.35, 0.7)) }
            blob(g, 128, 128, 70, 0.9); edge(g)
        }
    }
    let soft = mk { g in blob(g, 128, 128, 126, 1) }
    let spark = mk { g in
        let gr = g.createRadialGradient(128, 128, 0, 128, 128, 126)
        gr.addColorStop(0, "rgba(255,255,255,1)"); gr.addColorStop(0.1, "rgba(255,255,255,.9)"); gr.addColorStop(0.35, "rgba(255,255,255,.22)"); gr.addColorStop(1, "rgba(255,255,255,0)"); g.fillStyle = gr; g.fillRect(0, 0, 256, 256)
    }
    let flash = mk { g in
        blob(g, 128, 128, 126, 1)
        for ang in [0.0, 1.5708] {
            g.save(); g.translate(128, 128); g.rotate(ang); let gr = g.createLinearGradient(-126, 0, 126, 0)
            gr.addColorStop(0, "rgba(255,255,255,0)"); gr.addColorStop(0.5, "rgba(255,255,255,.85)"); gr.addColorStop(1, "rgba(255,255,255,0)")
            g.fillStyle = gr; g.beginPath(); g.ellipse(0, 0, 126, 5, 0, 0, 7); g.fill(); g.restore()
        }
    }
    let S3 = [smoke(), smoke(), smoke()], F3 = [fire(), fire(), fire()]
    PX = [S3, F3, [soft], [soft], [flash], [spark], [S3[0], S3[1]], [soft]]
}
func fireCol(_ o: Color, _ a: Double) {
    for i in 0..<3 {
        let A = FST[i], B = FST[i + 1]
        if a >= B.0 { o.copy(B.1).lerp(A.1, (a - B.0) / (A.0 - B.0)); return }
    }
    o.copy(FST[3].1)
}
func partLook(_ q: Part, _ a: Double, _ dt: Double) {
    let m = q.s.material, k = q.k, t = 1 - a; m.rotation += q.sp * dt
    if k == 0 { q.s.scale.setScalar(q.sz * (0.7 + 1.7 * t)); m.color.copy(SC0).lerp(SC1, Swift.min(1, t * 1.3)); m.opacity = Swift.min(1, t * 9) * a * 0.62 }
    else if k == 1 { q.s.scale.setScalar(q.sz * (0.55 + 0.9 * a)); fireCol(m.color, a); m.opacity = Swift.min(1, a * 1.8) }
    else if k == 2 { q.s.scale.setScalar(q.sz * (1.6 - 0.6 * a)); m.color.setHex(0xffffff); m.opacity = a * 0.8 }
    else if k == 3 { q.s.scale.setScalar(q.sz); m.color.setHex(0xcfe8ff); m.opacity = a * 0.85 }
    else if k == 4 { q.s.scale.setScalar(q.sz * (0.35 + 1.5 * t)); m.color.setHex(0xfff2d0); m.opacity = a * a }
    else if k == 5 { q.s.scale.setScalar(q.sz * (0.4 + 0.6 * a)); m.color.setHex(a > 0.55 ? 0xffe8a0 : 0xff6a20); m.opacity = Swift.min(1, a * 2) }
    else if k == 7 { q.s.scale.setScalar(q.sz * (0.8 + 0.9 * t)); m.color.setHex(0xe8eef2); m.opacity = Swift.min(1, t * 6) * a * 0.07 }
    else { q.s.scale.setScalar(q.sz * (0.8 + 1.6 * t)); m.color.copy(DC); m.opacity = a * 0.45 }
}
// k: 0 연기, 1 화염, 2 소화제, 3 물, 4 섬광, 5 불씨, 6 먼지
func em(_ p: V3, _ v: V3, _ life: Double, _ sz: Double, _ k: Int, _ g: Double = 0) {
    let q = PT[pi % PT.count]; pi += 1; let m = q.s.material
    q.s.visible = true; q.s.position.copy(p); q.v.copy(v); q.life = life; q.max = life; q.sz = sz; q.k = k; q.g = g
    q.d = g != 0 ? 0.2 : (k == 1 ? 1.5 : (k == 3 ? 0.3 : (k == 5 ? 0.25 : (k == 4 ? 0 : 0.7))))
    let L = k < PX.count ? PX[k] : PX[0]
    m.map = L[Int(random() * Double(L.count))]; q.sp = rnd(-1.2, 1.2); m.rotation = rnd(0, 6.283)
    m.blending = (k == 1 || k == 4 || k == 5) ? AdditiveBlending : NormalBlending
}
func puff(_ p: V3, _ n: Int) { for _ in 0..<n { em(p, rv(14), rnd(0.6, 1.4), rnd(5, 12), 1); em(p, rv(7), rnd(2, 4), rnd(8, 16), 0) } }
final class ShockWave { let m: Mesh; var life: Double, max: Double, sp: Double, flat: Bool
    init(m: Mesh, life: Double, max: Double, sp: Double, flat: Bool = false) { self.m = m; self.life = life; self.max = max; self.sp = sp; self.flat = flat } }
var SWV: [ShockWave] = []
let RING = RingGeometry(0.75, 1, 28)
var shake = 0.0
func ringMat(_ color: Int, _ opacity: Double) -> MeshBasicMaterial { return MeshBasicMaterial(["color": color, "transparent": true, "opacity": opacity, "side": DoubleSide, "depthWrite": false]) }
func _boomOld(_ p: V3, _ sc: Double, _ vb: V3?) {
    snd.boom(sc); shake = Swift.min(2.2, shake + 0.55 * sc); fl.position.copy(p); fl.intensity = 9 * sc
    let vv = vb != nil ? vb!.clone().multiplyScalar(0.3) : V3(), sz = Swift.min(sc, 1.8)
    var k = 0.0
    while k < 30 * sc { em(p.clone().add(rv(4 * sc)), rv(34 * sc).add(vv), rnd(0.8, 1.8), rnd(10, 24) * sz, 1); k += 1 }
    k = 0; while k < 24 * sc { em(p.clone().add(rv(4 * sc)), rv(13 * sc).add(vv), rnd(2.5, 5), rnd(14, 30) * sz, 0); k += 1 }
    k = 0; while k < 18 * sc { em(p, rv(55 * sc).add(vv), rnd(0.8, 1.8), rnd(2, 4), 1, 16); k += 1 }
    let m = mesh(RING, ringMat(0xffd180, 0.85)); m.position.copy(p); m.lookAt(C.position); m.scale.setScalar(2 * sc); S.add(m); SWV.append(ShockWave(m: m, life: 0.6, max: 0.6, sp: 60 * sc))
}
func boom(_ p: V3, _ sc: Double, _ vb: V3? = nil) {
    snd.boom(sc); shake = Swift.min(2.2, shake + 0.55 * sc); fl.position.copy(p); fl.intensity = 12 * sc
    let vv = vb != nil ? vb!.clone().multiplyScalar(0.3) : V3(), sz = Swift.min(sc, 1.8), Z = V3()
    em(p, Z, 0.3, 70 * sc, 4); em(p, Z, 0.55, 38 * sc, 4)
    var k = 0.0
    while k < 38 * sc { em(p.clone().add(rv(3 * sc)), rv(26 * sc).add(vv), rnd(0.7, 1.7), rnd(12, 26) * sz, 1); k += 1 }
    k = 0; while k < 16 * sc { em(p.clone().add(rv(2 * sc)), rv(9 * sc).add(V3(0, rnd(8, 22) * sc, 0)).add(vv), rnd(1, 2.2), rnd(14, 28) * sz, 1); k += 1 }
    k = 0; while k < 22 * sc { em(p.clone().add(rv(4 * sc)), rv(9 * sc).add(V3(0, rnd(10, 26), 0)).add(vv.clone().multiplyScalar(0.3)), rnd(3, 6.5), rnd(16, 34) * sz, 0); k += 1 }
    k = 0; while k < 12 * sc { let a = rnd(0, 6.283), r = rnd(10, 20) * sc; em(p.clone().add(V3(0, rnd(8, 16) * sc, 0)), V3(cos(a) * r, rnd(2, 8), sin(a) * r), rnd(2.5, 4.5), rnd(14, 26) * sz, 0); k += 1 }
    k = 0; while k < 40 * sc { em(p, rv(60 * sc).add(V3(0, rnd(8, 26) * sc, 0)).add(vv), rnd(0.8, 2.2), rnd(1.6, 3.6), 5, 18); k += 1 }
    let gh = Swift.max(0, terrain(p.x, p.z))
    if gh > 0.5 && p.y - gh < 70 {
        k = 0; while k < 18 * sc { let a = rnd(0, 6.283), r = rnd(14, 34) * sc; em(V3(p.x, gh + 1, p.z), V3(cos(a) * r, rnd(1, 4), sin(a) * r), rnd(1.6, 3), rnd(12, 22) * sz, 6); k += 1 }
        let gm = mesh(RING, ringMat(0xffe0b0, 0.7)); gm.position.set(p.x, gh + 0.6, p.z); gm.rotation.x = -Double.pi / 2; gm.scale.setScalar(3 * sc); S.add(gm); SWV.append(ShockWave(m: gm, life: 0.9, max: 0.9, sp: 48 * sc, flat: true))
    }
    let m = mesh(RING, ringMat(0xffd180, 0.85)); m.position.copy(p); m.lookAt(C.position); m.scale.setScalar(2 * sc); S.add(m); SWV.append(ShockWave(m: m, life: 0.6, max: 0.6, sp: 60 * sc))
}
func splash(_ p: V3, _ sc: Double) {
    var k = 0.0
    while k < 26 * sc { let a = rnd(0, 6.283), h = rnd(6, 22) * sc; em(V3(p.x, 0.5, p.z), V3(cos(a) * h, rnd(18, 46) * sc, sin(a) * h), rnd(1.2, 2.1), rnd(5, 12) * sc, 3, 24); k += 1 }
}
