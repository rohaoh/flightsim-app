// 09-loop-groundops-tablet.js (3/?): 지상 조업 블록 초기화 (차량 모델, 고임목/꼬깔콘, 카트)
import Foundation

func core09_initGroundOps() {
    let V = VK, pn = V.paint
    @discardableResult func B(_ p: Object3D, _ w: Double, _ h: Double, _ d: Double, _ m: Material, _ x: Double, _ y: Double, _ z: Double) -> Mesh { return V.box(p, w, h, d, m, x, y, z) }
    @discardableResult func C(_ p: Object3D, _ r: Double, _ l: Double, _ m: Material, _ x: Double, _ y: Double, _ z: Double, _ ax: String? = nil, _ n: Int? = nil) -> Mesh { return V.cyl(p, r, l, m, x, y, z, ax, n) }
    // GPU 전원차 (앞쪽 = -Z)
    V.chassis(GVG, 1.8, -1.9, 1.9, 0.58); V.cab(GVG, 1.65, -2.05, -0.7, 0.74, 1.4, 0xf1f5f9)
    V.prof(GVG, [[-0.55, 0.72], [1.85, 0.72], [1.85, 2.08], [1.7, 2.22], [-0.4, 2.22], [-0.55, 2.08]], 1.75, pn(0xf2b705), 0.08)
    for z in [-1.35, 1.25] { for x in [-0.9, 0.9] { V.wheel(GVG, x, z, 0.39, 0.3) } }
    for s in [-1.0, 1.0] {
        for i in 0..<9 { B(GVG, 0.02, 0.045, 0.8, V.dk, s * 0.885, 1.2 + Double(i) * 0.09, 0.05) }
        B(GVG, 0.02, 1.05, 0.025, V.dk, s * 0.882, 1.45, 0.6); B(GVG, 0.03, 0.55, 0.7, pn(0xd9a404), s * 0.88, 1.5, 1.2); B(GVG, 0.05, 0.05, 0.2, V.chr, s * 0.9, 1.5, 1.0)
    }
    V.sides(GVG, "GPU 400Hz", "#111827", 1.1, 0.28, 0.9, 2.0, 0.9); C(GVG, 0.12, 0.55, V.dk, -0.45, 2.45, 1.35); C(GVG, 0.15, 0.06, V.chr, -0.45, 2.74, 1.35); B(GVG, 0.9, 0.06, 0.8, V.dk, 0.15, 2.27, 0.4)
    for i in 0..<6 { B(GVG, 0.86, 0.02, 0.05, V.chr, 0.15, 2.31, 0.1 + Double(i) * 0.13) }
    do { _ = V.add(GVG, TorusGeometry(0.34, 0.07, 8, 28), V.rub, 0, 1.35, 2.0); V.add(GVG, TorusGeometry(0.22, 0.06, 8, 24), V.rub, 0, 1.35, 2.03); C(GVG, 0.12, 0.2, V.chr, 0, 1.35, 1.95, "z") }
    // 객실 청소 차량 (앞쪽 = -Z)
    V.chassis(CVG, 2.2, -2.9, 2.8, 0.68); V.cab(CVG, 2.1, -3.1, -1.35, 0.85, 1.55, 0x2563eb)
    V.prof(CVG, [[-1.2, 0.85], [2.75, 0.85], [2.75, 2.95], [2.6, 3.08], [-1.05, 3.08], [-1.2, 2.95]], 2.2, pn(0xf1f5f9), 0.1)
    for z in [-2.25, 1.8] { for x in [-1.05, 1.05] { V.wheel(CVG, x, z, 0.43, 0.32) } }
    for s in [-1.0, 1.0] {
        B(CVG, 0.02, 0.3, 3.9, pn(0x2563eb), s * 1.108, 1.35, 0.78)
        for z in [-0.2, 0.55, 1.3] { B(CVG, 0.015, 1.8, 0.025, V.dk, s * 1.11, 1.95, z) }
        B(CVG, 0.04, 0.28, 0.05, V.chr, s * 1.12, 1.85, 0.7); V.sides(CVG, "CABIN SERVICE", "#1d4ed8", 2.8, 0.65, 1.116, 2.5, 0.8)
    }
    for i in 0..<10 { B(CVG, 1.9, 0.025, 0.02, V.chr, 0, 1.05 + Double(i) * 0.19, 2.76) }
    B(CVG, 2.0, 0.1, 0.4, V.chr, 0, 0.7, 3.05); V.rail(CVG, [[-1, -1], [-1, 0.8], [-1, 2.6]], 3.08, 0.25); V.rail(CVG, [[1, -1], [1, 0.8], [1, 2.6]], 3.08, 0.25); V.beacon(CVG, 0, 3.12, 2.3)
    // 오수(화장실) 서비스 차량 (앞쪽 = -Z, 오른쪽 뒤에서 호스)
    V.chassis(LVG, 2.0, -2.6, 2.6, 0.65); V.cab(LVG, 1.9, -2.85, -1.25, 0.82, 1.4, 0x0f766e)
    for z in [-2.05, 1.5] { for x in [-0.98, 0.98] { V.wheel(LVG, x, z, 0.41, 0.31) } }
    do {
        _ = C(LVG, 0.82, 2.9, pn(0x14b8a6), 0, 1.72, 0.45, "z", 32)
        for z in [-1.0, 1.9] { let e = V.add(LVG, SphereGeometry(0.82, 28, 14), pn(0x14b8a6), 0, 1.72, z); e.scale.z = 0.3 }
        for z in [-0.6, 0.45, 1.5] { C(LVG, 0.84, 0.08, V.chr, 0, 1.72, z, "z", 32) }
        C(LVG, 0.24, 0.14, V.chr, 0, 2.56, 0.45)
        B(LVG, 0.5, 0.65, 0.55, pn(0xf1f5f9), 0.68, 1.25, 2.3); let h = V.add(LVG, TorusGeometry(0.26, 0.065, 8, 26), V.paint(0x2f6b3a), 0.99, 1.3, 2.25); h.rotation.y = Double.pi / 2; C(LVG, 0.09, 0.1, V.chr, 0.98, 1.3, 2.25, "x")
        C(LVG, 0.28, 0.8, pn(0x2563eb), -0.5, 1.2, 2.35); V.sides(LVG, "LAVATORY SERVICE", "#fff", 2.2, 0.45, 0.835, 1.75, 0.45)
    }
    CVG.visible = false; LVG.visible = false; GVG.visible = false; S.add(GVG); S.add(CVG); S.add(LVG); GHS.frustumCulled = false; GHS.visible = false; S.add(GHS); LHS.frustumCulled = false; LHS.visible = false; S.add(LHS)
    VK.cyl(GPL, 0.13, 0.3, VK.paint(0xf2b705), 0, -0.05, 0); VK.cyl(GPL, 0.15, 0.06, VK.chr, 0, 0.12, 0); GPL.visible = false; S.add(GPL)
    VK.cyl(LNZ, 0.13, 0.22, VK.chr, 0, -0.1, 0); VK.cyl(LNZ, 0.15, 0.05, VK.paint(0x2f6b3a), 0, -0.22, 0); LNZ.visible = false; S.add(LNZ)
    for i in 0..<3 { WK.append(mkPerson(["vest": 0xf97316, "helmet": [0xfacc15, 0xffffff, 0x22c55e][i], "shirt": 0x1d4ed8])) }
    do {
        let H = 3.4, n = 12
        V.chassis(STG, 2.0, -0.4, 3.6, 0.7); V.cab(STG, 1.9, 2.4, 3.6, 0.8, 1.4, 0xf1f5f9); for z in [0.4, 3.0] { for x in [-0.98, 0.98] { V.wheel(STG, x, z, 0.42, 0.3) } }
        B(STG, 1.8, 0.12, 1.7, V.chr, 0, H, -0.95)
        for s in [-1.0, 1.0] {
            B(STG, 0.06, 0.9, 1.7, V.chr, s * 0.87, H + 0.5, -0.95); V.rod(STG, [s * 0.62, 1.2, 6.8], [s * 0.62, H + 0.95, -0.1], 0.03, V.chr)
            let sr = B(STG, 0.06, 0.14, 7.5, V.chr, s * 0.62, (H + 0.25) / 2, 3.3); sr.rotation.x = atan2(H - 0.25, 6.9)
        }
        for i in 0...n { B(STG, 1.2, 0.05, 0.34, V.hz, 0, 0.25 + (H - 0.25) * Double(i) / Double(n), 6.8 - 6.9 * Double(i) / Double(n)) }
        STG.visible = false; S.add(STG)
    }
    VEH.append(FVG); VEH.append(GVG); VEH.append(CVG); VEH.append(LVG); VEH.append(STG)
    // --- 고임목 · 엔진 경고 꼬깔콘 (주차하면 자동 설치, 비용 없음) ---
    CHG.visible = false; S.add(CHG)
    do {
        let sh = Shape(); sh.moveTo(0, 0); sh.lineTo(0.5, 0); sh.lineTo(0, 0.24); sh.lineTo(0, 0); let g = ExtrudeGeometry(sh, ExtrudeOptions(depth: 0.34, bevelEnabled: false)); g.translate(0, 0, -0.17); let m = mat(0xfacc15)
        for _ in 0..<6 { let o = Mesh(g, m); o.castShadow = true; CHG.add(o); CH_.append(o) }
        let cm = mat(0xff6a00), wm = mat(0xf8fafc), cg = ConeGeometry(0.2, 0.7, 16), bg = BoxGeometry(0.5, 0.04, 0.5), rg = CylinderGeometry(0.087, 0.127, 0.14, 16, 1, true)
        for _ in 0..<10 {
            let c = Group(); let a = Mesh(cg, cm), b = Mesh(bg, cm), r = Mesh(rg, wm); a.position.y = 0.39; b.position.y = 0.02; r.position.y = 0.39; a.castShadow = true; c.add(a, b, r); CHG.add(c); CN_.append(c)
        }
    }
    CCW = [mkPerson(["vest": 0xf97316, "helmet": 0xffffff]), mkPerson(["vest": 0xf97316, "helmet": 0xfacc15, "shirt": 0x1d4ed8])]
    CRTS = (0..<8).map { _ in
        let g = Group(), V = VK, bd = V.paint(0xf59e0b); V.box(g, 1.2, 0.14, 2.4, V.dk, 0, 0.4, 0); V.box(g, 1.25, 0.45, 0.8, bd, 0, 0.65, -0.85); V.box(g, 1.2, 0.1, 1.4, bd, 0, 0.46, 0.5); V.box(g, 1.0, 0.1, 0.5, V.dk, 0, 0.8, 0.15); V.box(g, 1.0, 0.5, 0.08, V.dk, 0, 1.05, 0.42)
        for x in [-0.6, 0.6] { for z in [-0.45, 0.5] { V.box(g, 0.05, 1.3, 0.05, V.dk, x, 1.3, z) } }
        V.box(g, 1.4, 0.06, 1.2, bd, 0, 1.95, 0.03); for x in [-0.62, 0.62] { for z in [-0.85, 0.95] { V.wheel(g, x, z, 0.28, 0.2) } }; V.beacon(g, 0, 2.0, 0.03); g.visible = false; S.add(g); return CrtKart(g)
    }
}
