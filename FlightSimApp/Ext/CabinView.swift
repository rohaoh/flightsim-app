import Foundation

// ext/84-cabin.js (4/4 중 앞부분): 머리 위 짐칸(문 열림/닫힘 · 가방 · 승무원이 닫기)
/* ===== 머리 위 짐칸: 문 열림/닫힘 · 안쪽 가방 · 승무원이 닫기 =====
 - 짐칸을 1.1~1.3m 칸으로 나눠 칸마다 위 경첩 문(위로 약 72° 열림). 안쪽은 바닥·뒷벽·천장 안감 + 칸막이.
 - 게이트에 서 있고 푸시백 전: 열림. 가방은 탑승 인원 비율만큼 보임(탑승 중엔 늘고 하차 중엔 줄어듦), 사람 없으면 빈 짐칸.
 - 푸시백 요청(st.pb 생김) 순간: 객실 시점이 아니면 곧바로 모두 닫힘. 객실 시점이면 통로마다 승무원이 앞에서 뒤로 걸으며 지나가는 칸을 닫음
   (도중에 객실 시점을 끄면 남은 칸도 바로 닫힘). 이륙 후·푸시백 뒤엔 닫힌 채로, 다시 게이트에 서면 열림. */

struct BinArgs {
    var G: Group, hw: (Double, Double) -> Double, yF: Double, yC: Double, yBb: Double, yBt: Double, binD: Double
    var Z0: Double, Z1: Double, ZF: Double, ZA: Double, E1: CabLay, B1: CabLay, binM: Material, C: CabBinC?
}

final class BSTT {
    var shut: Bool? = nil, pb = false, crew: [CabCrew] = [], pend = false
}
private func rn() -> Double { let q: Double = random(); return q }

extension CAB {
    static let BST = BSTT()

    static func binsBuild(_ c: BinArgs) -> CabBins {
        let G = c.G, hw = c.hw, yF = c.yF, yBb = c.yBb, yBt = c.yBt, binD = c.binD, ZF = c.ZF, ZA = c.ZA, binM = c.binM
        _ = yF
        let B = CabBins()
        let inM = cabMat(["color": 0xc4c9cd, "roughness": 0.8, "side": DoubleSide]), divM = cabMat(["color": 0xe2e5e3, "roughness": 0.6, "side": DoubleSide])
        func doorG(_ z0: Double, _ z1: Double, _ prof: (Double) -> [[Double]], _ hx: Double, _ hy: Double) -> BufferGeometry {
            let g = sweep(z0, z1, 2, prof), p = g.attributes["position"]!, u = g.attributes["uv"]!
            var L = 0.0
            do { let pr = prof((z0 + z1) / 2); var j = 1; while j < pr.count { L += hypot(pr[j][0] - pr[j - 1][0], pr[j][1] - pr[j - 1][1], 0); j += 1 } }
            for i in 0..<(p.array.count / 3) {
                let ux = Double(u.array[i * 2])
                u.array[i * 2] = Float((Double(p.array[i * 3 + 2]) - z0) / (z1 - z0)); u.array[i * 2 + 1] = Float(1 - ux / L)
                p.array[i * 3] = Float(Double(p.array[i * 3]) - hx); p.array[i * 3 + 1] = Float(Double(p.array[i * 3 + 1]) - hy)
            }
            g.computeVertexNormals(); return g
        }
        @discardableResult func mkDoor(_ z0: Double, _ z1: Double, _ prof: (Double) -> [[Double]], _ hx: Double, _ hy: Double, _ face: Double, _ owner: String) -> CabBinDoor {
            let pv = Group(); pv.position.set(hx, hy, 0)
            let m = Mesh(doorG(z0, z1, prof, hx, hy), binM); m.material = binM; pv.add(m); G.add(pv)
            let d = CabBinDoor(pv, face, owner, (z0 + z1) / 2); B.doors.append(d); return d
        }
        struct Slot { var x: Double, y: Double, z: Double, dmax: Double, w: Double }
        var slots: [Slot] = []   // 가방 자리 {x,y,z,d(깊이 방향 x 크기 한도)}
        func segs(_ a: Double, _ b: Double) -> [[Double]] {
            let L = b - a, n = Swift.max(1, Int(jsRound(L / 1.2))); var out: [[Double]] = []
            for i in 0..<n { out.append([a + L * Double(i) / Double(n), a + L * Double(i + 1) / Double(n)]) }
            return out
        }
        // 좌우 짐칸
        let za = ZF + 0.05, zb = ZA - 0.05
        for sd in [-1.0, 1.0] {
            func P(_ z: Double) -> (xo: Double, xt: Double, xi: Double) { let xo = hw(z, yBb + 0.03) - 0.01, xt = hw(z, yBt) - 0.01, xi = xo - binD; return (xo, xt, xi) }
            func M(_ pts: [[Double]]) -> [[Double]] { return sd > 0 ? pts : pts.map { [-$0[0], $0[1]] }.reversed() }
            // 껍데기: 윗턱 + 바닥·뒷벽
            G.add(Mesh(sweep(za, zb, 24, { z in let p = P(z); return M([[p.xt, yBt], [p.xi + 0.12, yBt + 0.01]]) }), inM))
            G.add(Mesh(sweep(za, zb, 24, { z in let p = P(z); return M([[p.xi + 0.05, yBb], [p.xo, yBb], [p.xo + 0.005, (yBb + yBt) / 2], [p.xt, yBt]]) }), inM))
            let face: (Double) -> [[Double]] = { z in let xi = P(z).xi; return M([[xi + 0.12, yBt + 0.01], [xi + 0.02, yBt - 0.06], [xi - 0.03, yBb + 0.18], [xi, yBb + 0.02], [xi + 0.05, yBb]]) }
            let S_ = segs(za, zb)
            for sg in S_ {
                let z0 = sg[0], z1 = sg[1]; let xi = P((z0 + z1) / 2).xi
                mkDoor(z0 + 0.006, z1 - 0.006, face, sd * (xi + 0.12), yBt + 0.01, -sd, sd < 0 ? "L" : "R")
                let k = Swift.max(1, Int(floor((z1 - z0 - 0.06) / 0.37)))
                for j in 0..<k {
                    let zz = z0 + 0.04 + (z1 - z0 - 0.08) * (Double(j) + 0.5) / Double(k), xo = P(zz).xo
                    slots.append(Slot(x: sd * ((xi + 0.05 + xo) / 2), y: yBb + 0.012, z: zz, dmax: Swift.min(0.52, xo - xi - 0.1), w: (z1 - z0 - 0.08) / Double(k)))
                }
            }
            for z in [za] + S_.map({ $0[1] }) {
                let p = P(z), xo = p.xo, xt = p.xt, xi = p.xi
                let pts = M([[xt, yBt], [xi + 0.12, yBt + 0.01], [xi + 0.02, yBt - 0.06], [xi - 0.03, yBb + 0.18], [xi, yBb + 0.02], [xi + 0.05, yBb], [xo, yBb]])
                let sh = Shape(); for (i, q) in pts.enumerated() { if i != 0 { sh.lineTo(q[0], q[1]) } else { sh.moveTo(q[0], q[1]) } }; sh.closePath()
                let m = Mesh(ShapeGeometry(sh), divM); m.position.z = z; G.add(m)
            }
        }
        // 가운데 짐칸(통로 둘)
        if let C = c.C {
            let xl = C.xl, xr = C.xr, yb = C.yb, yt = C.yt
            let z0c = Swift.max(c.Z0 + 0.6, ZF + 0.1), z1c = Swift.min(c.Z1 - 0.4, ZA - 0.1), yh = Swift.min(yt, yb + 0.42), xm = (xl + xr) / 2
            G.add(Mesh(sweep(z0c, z1c, 8, { _ in [[xl + 0.1, yb], [xr - 0.1, yb]] }), inM))
            G.add(Mesh(sweep(z0c, z1c, 8, { _ in [[xl, yt], [xl, yh]] }), binM)); G.add(Mesh(sweep(z0c, z1c, 8, { _ in [[xr, yh], [xr, yt]] }), binM))
            G.add(Mesh(sweep(z0c, z1c, 8, { _ in [[xm, yb], [xm, yh]] }), inM)); G.add(Mesh(sweep(z0c, z1c, 8, { _ in [[xl, yh], [xr, yh]] }), inM))
            let S_ = segs(z0c, z1c)
            for sg in S_ {
                let z0 = sg[0], z1 = sg[1]
                mkDoor(z0 + 0.006, z1 - 0.006, { _ in [[xl, yh], [xl, yb + 0.16], [xl + 0.03, yb + 0.03], [xl + 0.1, yb]] }, xl, yh, -1, "CL")
                mkDoor(z0 + 0.006, z1 - 0.006, { _ in [[xr - 0.1, yb], [xr - 0.03, yb + 0.03], [xr, yb + 0.16], [xr, yh]] }, xr, yh, 1, "CR")
                let k = Swift.max(1, Int(floor((z1 - z0 - 0.06) / 0.37)))
                for j in 0..<k {
                    let zz = z0 + 0.04 + (z1 - z0 - 0.08) * (Double(j) + 0.5) / Double(k)
                    for s2 in [-1.0, 1.0] { slots.append(Slot(x: xm + s2 * (xm - xl) / 2, y: yb + 0.012, z: zz, dmax: Swift.min(0.52, (xr - xl) / 2 - 0.1), w: (z1 - z0 - 0.08) / Double(k))) }
                }
            }
            for z in [z0c] + S_.map({ $0[1] }) { let m = Mesh(PlaneGeometry(xr - xl - 0.02, yh - yb), divM); m.position.set(xm, (yb + yh) / 2, z); G.add(m) }
        }
        // 가방(인스턴싱): 바퀴 달린 가방은 눕혀서 깊이 방향으로, 가끔 배낭·더플(낮고 둥근 것)
        if !slots.isEmpty {
            let geo = rb(1, 1, 1, 0.12); geo.computeBoundingBox()
            do { let bb = geo.boundingBox!, sz = bb.getSize(Vector3()), cc = bb.getCenter(Vector3()); geo.translate(-cc.x, -cc.y, -cc.z); geo.scale(1 / sz.x, 1 / sz.y, 1 / sz.z) }
            let im = InstancedMesh(geo, cabMat(["roughness": 0.55, "metalness": 0.05]), slots.count); let o = Object3D(), cl = Color()
            let pal = [0x1f2328, 0x2b2f36, 0x3b4a5c, 0x5a2430, 0x1d3a5f, 0x6b6f74, 0x8a5a2b, 0x2e4a3a, 0xb8bcc0, 0x7a1f2a, 0x384050]
            let keyed: [(Double, Slot)] = slots.map { (rn(), $0) }
            let ord = keyed.enumerated().sorted { a, b in a.element.0 != b.element.0 ? a.element.0 < b.element.0 : a.offset < b.offset }.map { $0.element.1 }   // 무작위 순서 → count 만큼 앞에서부터 보임
            for (i, q) in ord.enumerated() {
                let soft = rn() < 0.25
                let h = soft ? 0.16 + rn() * 0.05 : 0.2 + rn() * 0.04
                let d = Swift.min(q.dmax, soft ? 0.38 + rn() * 0.1 : 0.44 + rn() * 0.08)
                let w = Swift.min(q.w - 0.03, soft ? 0.3 : 0.3 + rn() * 0.06)
                o.position.set(q.x + (rn() - 0.5) * 0.03, q.y + h / 2, q.z + (rn() - 0.5) * 0.03)
                let ry = (rn() - 0.5) * 0.12, rz = soft ? (rn() - 0.5) * 0.2 : 0.0
                o.rotation.set(0, ry, rz); o.scale.set(d, h, w); o.updateMatrix(); im.setMatrixAt(i, o.matrix)
                cl.setHex(pal[Int(rn() * Double(pal.count))]); im.setColorAt(i, cl)
            }
            im.count = 0; im.frustumCulled = false; G.add(im); B.bags = im; B.N = slots.count
        }
        // 처음 상태: 지금 닫혀 있어야 하면 닫힌 채로
        let sh = BST.shut ?? shutNow()
        for d in B.doors { d.cur = sh ? 0 : 1; d.tgt = d.cur; pose(d) }
        return B
    }
    static func pose(_ d: CabBinDoor) { let e = d.cur * d.cur * (3 - 2 * d.cur); d.pv.rotation.z = d.face * 1.25 * e }
    static func shutNow() -> Bool { if st == nil { return true }; if st.air || st.pb != nil { return true }; return st.gate == nil }
    static func crewClear() {
        for c in BST.crew { let w = c.w; w.visible = false; if let p = w.parent { p.remove(w) }; if let i = PPL.firstIndex(where: { $0 === w }) { PPL.remove(at: i) } }
        BST.crew = []
    }
    static func closeAll(_ inst: Bool) { guard let B = CV.bins else { return }; for d in B.doors { d.tgt = 0; if inst { d.cur = 0; pose(d) } } }

    // 승무원 복장: 남색 재킷·바지(남) / 재킷·치마·스타킹(여), 흰 셔츠 깃, 넥타이(남)·스카프(여), 금색 날개 배지, 승객과 같은 머리 모델(여: 올림머리)
    static func crewDress(_ w: PersonGroup) {
        guard let st_ = w.userData["ppl"] as? PplState, w.userData["cabD"] == nil else { return }
        w.userData["cabD"] = 1; w.traverse { o in if o.userData["pplGear"] != nil { o.visible = false } }
        let sk = st_.sk, U = sk.material.userData["u"] as? [String: UniformValue], PE = PEOPLE
        let map = (sk.material as? MeshStandardMaterial)?.map
        let fem = PE.female?.tex.contains(where: { $0 === map }) ?? false
        let NAVY = 0x1b2645; w.userData["fem"] = fem
        if let U = U {
            (U["uVest"]!.value as! Color).set(NAVY); (U["uShirt"]!.value as! Color).set(NAVY); (U["uRefl"]!.value as! Color).set(NAVY)
            (U["uBoot"]!.value as! Color).set(0x0b0c0e); (U["uPants"]!.value as! Color).set(fem ? 0x2a2320 : 0x141a2e)
        }
        w.updateMatrixWorld(true); var bones: [String: Bone] = [:]; for b in sk.skeleton.bones { bones[b.name] = b }
        typealias V = Vector3
        func loc(_ b: Bone) -> V { return w.worldToLocal(b.getWorldPosition(V())) }
        let rc = Raycaster()
        func hit(_ o: V, _ d: V) -> V? {
            rc.set(w.localToWorld(o.clone()), d.clone().transformDirection(w.matrixWorld))
            if let h = rc.intersectObject(sk, false).first { return w.worldToLocal(h.point.clone()) }; return nil
        }
        func put(_ m: Object3D, _ bn: String) { w.add(m); m.updateMatrixWorld(true); if let b = bones[bn] { _ = b.attach(m) } }
        let whiteM = MeshStandardMaterial(["color": 0xf3f4f6, "roughness": 0.6]), goldM = MeshStandardMaterial(["color": 0xc9a227, "roughness": 0.35, "metalness": 0.8])
        let accM = MeshStandardMaterial(["color": fem ? 0xb3202e : 0x8c1c2b, "roughness": 0.55])
        // 머리카락: 승객 머리 모델(쉬는 자세 기준)을 머리 뼈의 현재 변형만큼 옮겨 붙임
        var hairOK = false
        do {
            let H: Object3D? = HAIRok ? HAIR[fem ? "buns" : "simpleparted"] : nil, hb = bones["Head"]
            if let H = H, let hb = hb {
                var root: Object3D = sk; while let p = root.parent, p !== st_.K { root = p }
                let hi = sk.skeleton.bones.firstIndex(where: { $0 === hb }) ?? 0
                let A = Matrix4().copy(sk.bindMatrixInverse).multiply(hb.matrixWorld).multiply(sk.skeleton.boneInverses[hi]).multiply(sk.bindMatrix)
                let Mm = Matrix4().copy(root.matrixWorld).invert().multiply(sk.matrixWorld)   // 몸 메시 ← 모델 뿌리
                let hc = H.clone()
                let hairCols = [0x100c0a, 0x1c140e, 0x261a12]
                hc.traverse { o in if let m = o as? Mesh { m.material = MeshStandardMaterial(["color": hairCols[Int(rn() * 3)], "roughness": 0.92, "metalness": 0, "envMapIntensity": 0.25]); m.castShadow = true } }
                root.updateMatrixWorld(true)
                let Wm = Matrix4().copy(sk.matrixWorld).multiply(A).multiply(Mm.clone().invert())   // 모델 공간 → 월드(머리 변형 포함)
                hc.matrixAutoUpdate = true
                let L = Matrix4().copy(hb.matrixWorld).invert().multiply(Wm); L.decompose(hc.position, hc.quaternion, hc.scale); hb.add(hc); hairOK = true
            }
        }
        if !hairOK, let hb = bones["Head"] {
            let hp = loc(hb), top = hit(V(hp.x, hp.y + 1, hp.z), V(0, -1, 0)) ?? V(hp.x, hp.y + 0.2, hp.z)
            let hm = MeshStandardMaterial(["color": 0x2a1d14, "roughness": 0.75])
            let cap = Mesh(SphereGeometry(0.112, 18, 12, 0, Double.pi * 2, 0, 1.6), hm); cap.position.set(top.x, top.y - 0.1, top.z + 0.012); put(cap, "Head")
        }
        // 셔츠 깃(흰 V) + 넥타이/스카프
        if let nk = bones["neck_01"] ?? bones["spine_03"] {
            let np = loc(nk), f0 = hit(V(0, np.y - 0.06, -1), V(0, 0, 1))
            if let f0 = f0 {
                let sh = Shape(); sh.moveTo(-0.055, 0); sh.lineTo(0.055, 0); sh.lineTo(0, -0.1); sh.closePath()
                let v = Mesh(ShapeGeometry(sh), whiteM); v.position.set(0, np.y - 0.02, f0.z - 0.012); v.rotation.y = Double.pi; v.rotation.x = -0.25; put(v, "spine_03")
            }
            if !fem {
                var pts: [V] = []; var zmin = 1e9
                for k in 0...15 {
                    let y = np.y - 0.05 - Double(k) * 0.02; var zf: Double? = nil
                    for x in [-0.035, 0, 0.035] { if let h = hit(V(x, y, -1), V(0, 0, 1)), zf == nil || h.z < zf! { zf = h.z } }
                    guard let zz = zf else { continue }
                    zmin = Swift.min(zmin, zz); pts.append(V(0, y, zmin - 0.014 - Swift.min(1, Double(pts.count) / 4) * 0.03))
                }
                var k = 0
                while k + 1 < pts.count {
                    let a = pts[k], b = pts[k + 1], t = Double(k) / Double(pts.count - 1)
                    let m = Mesh(BoxGeometry(k < 2 ? 0.028 : 0.04 + t * 0.025, a.distanceTo(b) + 0.006, 0.008), accM)
                    m.position.copy(a).add(b).multiplyScalar(0.5); m.rotation.x = atan2(a.z - b.z, a.y - b.y); put(m, m.position.y > np.y - 0.16 ? "spine_03" : "spine_02"); k += 1
                }
            } else {   // 목 스카프: 목 둘레 고리 + 옆으로 맨 매듭과 두 자락
                let r0 = hit(V(1, np.y, np.z), V(-1, 0, 0)), rx = r0 != nil ? abs(r0!.x) + 0.012 : 0.065
                let ring = Mesh(TorusGeometry(rx, 0.016, 8, 20), accM); ring.rotation.x = Double.pi / 2; ring.position.set(0, np.y - 0.01, np.z); ring.scale.set(1, 1.1, 1); put(ring, "neck_01")
                let kn = Mesh(SphereGeometry(0.022, 10, 8), accM); kn.position.set(-rx * 0.6, np.y - 0.03, np.z - rx * 0.85); put(kn, "neck_01")
                for (dx, ry) in [(-0.02, 0.3), (0.015, -0.2)] {
                    let t = Mesh(BoxGeometry(0.035, 0.07, 0.006), accM); t.position.set(-rx * 0.6 + dx, np.y - 0.075, np.z - rx * 0.85 - 0.005); t.rotation.z = ry; put(t, "spine_03")
                }
            }
        }
        // 금색 날개 배지(왼쪽 가슴)
        if let s3 = bones["spine_03"] {
            let p3 = loc(s3)
            if let h = hit(V(-0.09, p3.y + 0.06, -1), V(0, 0, 1)) {
                let g = Group(); let b = Mesh(BoxGeometry(0.07, 0.012, 0.004), goldM); g.add(b)
                for sx in [-1.0, 1.0] { let wg = Mesh(BoxGeometry(0.03, 0.008, 0.004), goldM); wg.position.set(sx * 0.03, 0.006, 0); wg.rotation.z = sx * 0.25; g.add(wg) }
                g.position.set(-0.09, p3.y + 0.06, h.z - 0.022); put(g, "spine_03")
            }
        }
        // 재킷 아랫단(허리~엉덩이 위를 감싸는 짧은 통) + 앞 단추 + 소매 금줄
        if let s1 = bones["spine_01"] ?? bones["pelvis"], let pv = bones["pelvis"] {
            let p1 = loc(s1), pp = loc(pv), yt = p1.y + 0.04, yb = pp.y - (fem ? 0.02 : 0.07)
            let sx = hit(V(1, (yt + yb) / 2, p1.z), V(-1, 0, 0)), fz = hit(V(0, (yt + yb) / 2, -1), V(0, 0, 1)), bz = hit(V(0, (yt + yb) / 2, 1), V(0, 0, -1))
            let tx = Swift.max(abs(bones["thigh_l"] != nil ? loc(bones["thigh_l"]!).x : 0.09), abs(bones["thigh_r"] != nil ? loc(bones["thigh_r"]!).x : 0.09))
            let rx = Swift.min(sx != nil ? abs(sx!.x) : 0.16, tx + 0.1) + 0.018, rf = (fz != nil ? abs(fz!.z - p1.z) : 0.12) + 0.02, rb_ = (bz != nil ? abs(bz!.z - p1.z) : 0.12) + 0.02
            let g = CylinderGeometry(1, 1.06, 1, 24, 2, true), q = g.attributes["position"]!
            for i in 0..<(q.array.count / 3) { let z = Double(q.array[i * 3 + 2]); q.array[i * 3 + 2] = Float(z * (z < 0 ? rf : rb_) / rx) }
            g.computeVertexNormals()
            let m = Mesh(g, MeshStandardMaterial(["color": NAVY, "roughness": 0.7, "side": DoubleSide])); m.scale.set(rx, yt - yb, rx); m.position.set(0, (yt + yb) / 2, p1.z); put(m, "spine_01")
            let btm = MeshStandardMaterial(["color": 0xd4af37, "roughness": 0.3, "metalness": 0.85])
            for k in 0..<(fem ? 2 : 3) {
                let y = yt + 0.05 + Double(k) * 0.08
                guard let h = hit(V(fem ? 0 : 0.04, y, -1), V(0, 0, 1)) else { continue }
                let bt = Mesh(SphereGeometry(0.011, 8, 6), btm); bt.scale.z = 0.5; bt.position.set(fem ? 0 : 0.04, y, h.z - (k != 0 ? 0.026 : 0.03)); put(bt, k != 0 ? "spine_02" : "spine_01")
            }
        }
        for sd in ["l", "r"] {
            guard let la = bones["lowerarm_" + sd], let hd = bones["hand_" + sd] else { continue }
            let a = loc(la), h = loc(hd), c = a.clone().lerp(h, 0.86), dir = h.clone().sub(a).normalize()
            let ring = Mesh(CylinderGeometry(0.043, 0.043, 0.016, 16, 1, true), goldM); ring.position.copy(c); ring.quaternion.setFromUnitVectors(V(0, 1, 0), dir); put(ring, "lowerarm_" + sd)
        }
        // 치마(여): 골반에서 무릎 위까지, 약간 퍼지는 남색
        if fem, let pv = bones["pelvis"], let cl = bones["calf_l"] ?? bones["calf_r"] {
            let pp = loc(pv), ky = loc(cl).y; let y0 = pp.y + 0.1, y1 = ky + 0.06
            let tx = Swift.max(abs(bones["thigh_l"] != nil ? loc(bones["thigh_l"]!).x : 0.09), abs(bones["thigh_r"] != nil ? loc(bones["thigh_r"]!).x : 0.09))
            var rx = tx + 0.165, rzf = 0.1, rzb = 0.11
            var y = pp.y + 0.06
            while y >= pp.y - 0.2 {
                if let fz = hit(V(0, y, -1), V(0, 0, 1)) { rzf = Swift.max(rzf, abs(fz.z - pp.z)) }
                for x in [-0.07, 0, 0.07] { if let bz = hit(V(x, y, 1), V(0, 0, -1)) { rzb = Swift.max(rzb, abs(bz.z - pp.z)) } }
                y -= 0.04
            }
            rx += 0.015; rzf = Swift.min(rzf, 0.17) + 0.03; rzb = Swift.min(rzb, 0.19) + 0.035
            let g = CylinderGeometry(1, 1.07, 1, 24, 4, true); let p = g.attributes["position"]!
            for i in 0..<(p.array.count / 3) { let z = Double(p.array[i * 3 + 2]); p.array[i * 3 + 2] = Float(z * (z < 0 ? rzf : rzb) / rx) }
            g.computeVertexNormals()
            let m = Mesh(g, MeshStandardMaterial(["color": NAVY, "roughness": 0.75, "side": DoubleSide])); m.scale.set(rx, y0 - y1, rx); m.position.set(0, (y0 + y1) / 2, pp.z); put(m, "pelvis")
        }
    }
    static func crewStart() -> Bool {
        crewClear(); guard CV.bins != nil else { return false }
        let E = CV.E1.aisles, Bb = CV.B1.aisles.isEmpty ? E : CV.B1.aisles; if E.isEmpty { return false }
        let rows = CV.rows, bR = rows.filter { $0.b }, zbx = !bR.isEmpty ? bR[bR.count - 1].z + 0.65 : -1e9
        let zf = CV.ZF ?? CV.Z0, za = CV.ZA ?? CV.Z1
        let z0 = (zf > CV.Z0 + 0.1 ? zf + 0.25 : CV.Z0 + 0.6), z1 = Swift.min(za + 0.3, CV.Z1 - 0.5)
        for (i, ex) in E.enumerated() {
            let bx = Bb.count == E.count ? Bb[i] : Bb[Swift.min(Bb.count - 1, i != 0 ? Bb.count - 1 : 0)]
            let w = mkPerson(["vest": 0x1d2b4f, "shirt": 0x1d2b4f]); w.userData["cab"] = 1; CV.G!.add(w); w.visible = true; w.rotation.y = Double.pi
            let own = E.count == 1 ? ["L", "R"] : i == 0 ? ["L", "CL"] : ["R", "CR"]
            BST.crew.append(CabCrew(w, ex, bx, z0 - Double(i) * 0.6, z1, own, zbx))
        }
        PEOPLE.seen = -1   // 인원 수가 같아도 새 인물을 3D 모델로 바꾸게
        return true
    }
    static func crewTick(_ dt: Double) {
        if BST.crew.isEmpty { return }
        let B = CV.bins; var done = true
        for c in BST.crew {
            let w = c.w, u = w.p
            if w.userData["cabD"] == nil && w.userData["ppl"] != nil { crewDress(w); w.userData["cabD"] = 1 }
            if c.wait > 0 { c.wait -= dt } else if c.z < c.z1 { c.z = Swift.min(c.z1, c.z + dt * 0.85) }
            if c.z < c.z1 || c.wait > 0 { done = false }
            let t = Swift.max(0, Swift.min(1, (c.z - (c.zbx - 0.5)) / 1)); let x = c.bx + (c.ex - c.bx) * (c.zbx > -1e8 ? t : 1)
            w.position.set(x, CV.yF, c.z); w.rotation.y = c.z < c.z1 ? Double.pi : 0
            // 지나가는 칸 닫기(손 뻗음)
            if let B = B {
                for d in B.doors where d.tgt > 0 && c.own.contains(d.owner) && abs(c.z - d.zc) < 0.25 && !(c.rt > 0 && c.rt < 0.8) {
                    c.rt = 1e-4; c.door = d; let sg = -jsSign(d.pv.position.x - x); c.armS = sg != 0 && !sg.isNaN ? sg : 1; c.wait = Swift.max(c.wait, 1.0)
                }
            }
            // 손 뻗어 닫기: 0~.35s 팔 올림 → .45s 에 문 닫기 시작 → 1.0s 내림
            if c.rt > 0 {
                c.rt += dt; if let d = c.door, c.rt > 0.4 { d.tgt = 0; d.dl = 0; c.door = nil }
                if c.rt > 1.05 { c.rt = 0 }
            }
            let rr = c.rt > 0 ? (c.rt < 0.35 ? c.rt / 0.35 : c.rt > 0.75 ? Swift.max(0, (1.05 - c.rt) / 0.3) : 1) : 0.0
            c.r = rr * rr * (3 - 2 * rr); if let u = u { u.reach = 0 }
            w.rotation.y += (c.z < c.z1 ? 1.0 : -1.0) * c.r * 0.35 * c.armS
        }
        if done, let B = B, B.doors.allSatisfy({ $0.tgt == 0 && $0.cur == 0 }) { BST.pend = false }
    }
    static func binState(_ dt0: Double) {
        let dt = Swift.min(dt0 == 0 ? 0.016 : dt0, 0.05); if st == nil { return }
        let pb = st.pb != nil, sh = shutNow()
        // 푸시백 요청 순간
        if pb && !BST.pb {
            if CV.on && CV.bins != nil { if !crewStart() { closeAll(true) }; BST.pend = true } else { closeAll(true); crewClear() }
        }
        BST.pb = pb
        let B = CV.bins
        if BST.shut != sh {
            BST.shut = sh
            if !sh, let B = B { for d in B.doors { d.tgt = 1; d.dl = rn() * 1.5; if !CV.on { d.cur = 1; pose(d) } }; crewClear() }
            if sh && B != nil && BST.crew.isEmpty { closeAll(!CV.on) }
        }
        guard let B = B else { return }
        // 객실 시점을 끄면 남은 칸 바로 닫고 승무원 정리
        if !CV.on && !BST.crew.isEmpty { closeAll(true); crewClear() }
        if st.air && !BST.crew.isEmpty { crewClear() }
        if CV.on {
            crewTick(dt)
            for d in B.doors {
                if d.dl > 0 { d.dl -= dt; continue }
                if d.cur != d.tgt { d.cur = d.tgt > d.cur ? Swift.min(d.tgt, d.cur + dt * 1.4) : Swift.max(d.tgt, d.cur - dt * 2.2); pose(d) }
            }
        }
        // 가방: 탑승 인원 비율(문이 하나라도 열려 있을 때만 의미 있음)
        if let bags = B.bags {
            let tot = Double(CV.seats.isEmpty ? 1 : CV.seats.count), pn = Swift.max(0, paxNow()), n = Int(jsRound(Double(B.N) * Swift.min(1, 0.92 * pn / Swift.max(1, tot * 0.85))))
            if bags.count != n { bags.count = n }
        }
    }
}
