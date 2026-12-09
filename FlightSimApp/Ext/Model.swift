import Foundation

/* ===== 기체 모델 개선 =====
 1) 꼬리 로고가 꼬리(러더)를 따라가게: 로고 데칼이 수직꼬리(고정부)와 러더(가동부)에 걸쳐 있어 러더가 움직이면 로고가 떠 있었음
    → 로고를 힌지선(시위 0.68)에서 둘로 나눠 고정부/러더 힌지 그룹에 각각 붙임. 꼬리 파괴 시에도 함께 떨어져 나감.
 2) 정전기 방전봉(static discharger): 주날개·수평꼬리·수직꼬리 끝 뒷전
 3) 레이돔(기수 돔): 이음선 링 + 레이돔 도장 톤 구분
 모두 build() 직후 덧붙이는 방식 — 기존 기체 메시는 그대로. */

private let mdV = Vector3(), mdV2 = Vector3()
private func mdMap(_ m: Material) -> Texture? {
    if let a = m as? MeshStandardMaterial { return a.map }
    if let b = m as? MeshBasicMaterial { return b.map }
    return nil
}
/* ---- 1) 꼬리 로고 분할 ---- */
@discardableResult func model6_splitLogo() -> Int {
    guard let tailG = tailG, let rud = surf.first(where: { $0.kind == "rud" }) else { return 0 }
    let h = rud.h; var n = 0
    var logos: [Mesh] = []
    for o in tailG.children {
        guard let mo = o as? Mesh, mdMap(mo.material) != nil, mo.material.transparent, mo.material.polygonOffset, let pa = mo.geometry.attributes["position"], pa.count == 195 else { continue }
        logos.append(mo)
    }
    for lg in logos {
        let g = lg.geometry, PA = g.attributes["position"]!, U = g.attributes["uv"]!, NC = 15, NR = 13, c0 = 0.38, c1 = 0.88, jh = (0.68 - c0) / (c1 - c0) * 14, jr = (0.69 - c0) / (c1 - c0) * 14
        func mk(_ cols: [Double]) -> BufferGeometry {
            var pos: [Double] = [], uv: [Double] = [], ix: [Int] = []; let w = cols.count
            for i in 0..<NR {
                for c in cols {
                    let j0 = Swift.min(13, Int(c.rounded(.down))), t = c - Double(j0), a = i * NC + j0, b = a + 1
                    pos.append(PA.getX(a) + (PA.getX(b) - PA.getX(a)) * t); pos.append(PA.getY(a) + (PA.getY(b) - PA.getY(a)) * t); pos.append(PA.getZ(a) + (PA.getZ(b) - PA.getZ(a)) * t)
                    uv.append(U.getX(a) + (U.getX(b) - U.getX(a)) * t); uv.append(U.getY(a) + (U.getY(b) - U.getY(a)) * t)
                }
            }
            for i in 0..<(NR - 1) { for j in 0..<(w - 1) { let a = i * w + j, b = a + w; ix.append(contentsOf: [a, b, a + 1, b, b + 1, a + 1]) } }
            let q = BufferGeometry(); q.setAttribute("position", BufferAttribute(pos, 3)); q.setAttribute("uv", BufferAttribute(uv, 2)); q.setIndex(ix); q.computeVertexNormals(); return q
        }
        var fixedCols: [Double] = []; var j = 0
        while Double(j) <= jh.rounded(.down) { fixedCols.append(Double(j)); j += 1 }
        fixedCols.append(jh)
        var movCols: [Double] = [jr]; j = Int(jr.rounded(.up))
        while j <= 14 { movCols.append(Double(j)); j += 1 }
        let fm = Mesh(mk(fixedCols), lg.material), mm = Mesh(mk(movCols), lg.material)
        fm.position.copy(lg.position); fm.quaternion.copy(lg.quaternion); fm.scale.copy(lg.scale); fm.castShadow = lg.castShadow; mm.castShadow = lg.castShadow; fm.renderOrder = lg.renderOrder; mm.renderOrder = lg.renderOrder
        mm.position.copy(lg.position).sub(h.position); mm.quaternion.copy(lg.quaternion); mm.scale.copy(lg.scale)
        tailG.remove(lg); lg.geometry.dispose(); tailG.add(fm); h.add(mm); n += 1
    }
    return n
}
/* ---- 정점 헬퍼: 그룹의 모든 정점(기체 P 로컬 좌표) ---- */
private func vertsIn(_ root: Object3D) -> [Double] {
    var out: [Double] = []; P.updateMatrixWorld(true)
    root.traverse { o in
        guard let mo = o as? Mesh, let a = mo.geometry.attributes["position"] else { return }
        let st = Swift.max(1, Int((Double(a.count) / 1500).rounded(.down)))
        var i = 0
        while i < a.count { mdV.fromBufferAttribute(a, i).applyMatrix4(mo.matrixWorld); _ = P.worldToLocal(mdV); out.append(mdV.x); out.append(mdV.y); out.append(mdV.z); i += st }
    }
    return out
}
private func dMat() -> MeshStandardMaterial { return MeshStandardMaterial(["color": 0x1b1e21, "roughness": 0.6, "metalness": 0.3]) }
@discardableResult private func rod(_ par: Object3D, _ pLocal: Vector3, _ len: Double, _ r: Double, _ m: Material, _ dir: Vector3? = nil) -> Mesh {
    let o = Mesh(CylinderGeometry(r * 0.5, r, len, 6), m); o.userData["noBatch"] = 1
    mdV2.copy(pLocal); _ = P.localToWorld(mdV2); _ = par.worldToLocal(mdV2); o.position.copy(mdV2)
    let d = (dir ?? Vector3(0, 0, 1)).clone(); _ = P.localToWorld(d.add(pLocal)); _ = par.worldToLocal(d); d.sub(o.position).normalize()
    o.quaternion.setFromUnitVectors(Vector3(0, 1, 0), d); o.position.addScaledVector(d, len * 0.5); par.add(o); return o
}
/* ---- 2) 정전기 방전봉 ---- */
@discardableResult func model6_dischargers() -> Int {
    let m = dMat(); var n = 0
    func onTip(_ grp: Object3D, _ side: Double) {
        let vs = vertsIn(grp); if vs.isEmpty { return }
        var xT = 0.0; var i = 0
        while i < vs.count { if side * vs[i] > xT { xT = side * vs[i] }; i += 3 }
        if xT < 1 { return }
        for off in [0.12, 0.75, 1.5] {
            let xs = xT - off; var bz = -1e9, by = 0.0; i = 0
            while i < vs.count { if abs(side * vs[i] - xs) < 0.25 && vs[i + 2] > bz { bz = vs[i + 2]; by = vs[i + 1] }; i += 3 }
            if bz > -1e9 { rod(grp, Vector3(side * xs, by, bz - 0.03), 0.38, 0.014, m); n += 1 }
        }
    }
    wingG.forEach { w in
        let vs = vertsIn(w); var sx = 0.0; var i = 0
        while i < vs.count { sx += vs[i]; i += 3 }
        onTip(w, sx < 0 ? -1 : 1)
    }
    if let tailG = tailG {
        for o in tailG.children where o is Group && o.scale.x != 0 && abs(o.rotation.z) > 0.05 {
            let vs = vertsIn(o); var sx = 0.0; var i = 0
            while i < vs.count { sx += vs[i]; i += 3 }
            onTip(o, sx < 0 ? -1 : 1)
        }
        // 수직꼬리 끝
        let vs = vertsIn(tailG); var yT = -1e9; var i = 1
        while i < vs.count { if vs[i] > yT { yT = vs[i] }; i += 3 }
        var bz = -1e9; i = 0
        while i < vs.count { if vs[i + 1] > yT - 0.35 && abs(vs[i]) < 0.2 && vs[i + 2] > bz { bz = vs[i + 2] }; i += 3 }
        if bz > -1e9 { rod(tailG, Vector3(0, yT - 0.12, bz - 0.02), 0.36, 0.014, m); n += 1 }
    }
    return n
}
/* ---- 3) 레이돔 ---- */
@discardableResult func model6_radome() -> Int {
    let vs = vertsIn(fus); if vs.isEmpty { return 0 }
    var zN = 1e9; var i = 2
    while i < vs.count { if vs[i] < zN { zN = vs[i] }; i += 3 }
    let zs = zN + 1.05; var cy = 0.0, cx = 0.0, k = 0.0; var ring: [Int] = []
    i = 0
    while i < vs.count { if abs(vs[i + 2] - zs) < 0.12 { ring.append(i); cx += vs[i]; cy += vs[i + 1]; k += 1 }; i += 3 }
    if k < 6 { return 0 }
    cx /= k; cy /= k
    var r = 0.0
    for i in ring { r = Swift.max(r, hypot(vs[i] - cx, vs[i + 1] - cy, 0)) }
    if r < 0.2 { return 0 }
    let m = MeshStandardMaterial(["color": 0x8d949b, "roughness": 0.45, "metalness": 0.5]), t = Mesh(TorusGeometry(r * 1.004, 0.012, 6, 56), m); t.userData["noBatch"] = 1
    mdV2.set(cx, cy, zs); _ = P.localToWorld(mdV2); _ = fus.worldToLocal(mdV2); t.position.copy(mdV2)
    let ax = Vector3(0, 0, 1); _ = P.localToWorld(ax.add(Vector3(cx, cy, zs))); _ = fus.worldToLocal(ax); ax.sub(t.position).normalize(); t.quaternion.setFromUnitVectors(Vector3(0, 0, 1), ax); fus.add(t); return 1
}
func ext50_initModel() {
    let b0 = build
    build = { b0(); _ = model6_splitLogo(); _ = model6_dischargers(); _ = model6_radome() }
    // 이미 만들어진 기체(메뉴 배경)에도 적용
    if P != nil && P.userData["m6"] == nil { P.userData["m6"] = 1; _ = model6_splitLogo(); _ = model6_dischargers(); _ = model6_radome() }
}
