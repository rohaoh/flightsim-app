import Foundation

/* ===== 기체 외형 추가 개선 (build() 직후 덧붙이는 방식, 기존 메시 모양은 그대로) =====
 1) 엔진 파일론: 직육면체 → 앞전이 앞으로 기울고 뒷전이 깎인 유선형 (지오메트리 교체라 그리기 호출 증가 없음)
 2) 나셀 스트레이크: 엔진 안쪽 앞부분의 작은 와류 발생판 (엔진당 1메시)
 3) 화물칸 도어 윤곽: 동체 아래 옆면 앞/뒤 화물 도어 (전체 1메시로 병합)
 4) SK-300: 메인기어를 4륜 보기(앞뒤 2축)로 — 바퀴는 간략 구성(타이어+림)으로 그리기 호출 최소화
 5) 역추진 시 엔진 뒤 덮개가 뒤로 밀리며 안쪽 베인이 드러남 (엔진 하나씩 따로, 엔진 정지·화재차단 시 제외)
 ?noairframe 로 끔. */

private final class RevPart { let cas: Group, sl: Mesh
    var vv = 0.0
    init(cas: Group, sl: Mesh) { self.cas = cas; self.sl = sl } }

/* ---- 1) 파일론 ---- */
@discardableResult func airframe_pylons() -> Int {
    var n = 0
    for e in engO {
        guard let old = e.g.children.first(where: { o in
            guard let mo = o as? Mesh else { return false }
            return mo.geometry.type == "BoxGeometry" && abs((mo.geometry.parameters["width"] ?? 0) - 0.14) < 1e-3 && abs((mo.geometry.parameters["depth"] ?? 0) - 1.9) < 1e-3
        }) as? Mesh else { continue }
        if old.userData["m51"] != nil { continue }
        // (z, y) 단면: 상단은 앞으로 길게(날개 앞전 앞), 하단 앞전은 둥글게 후퇴, 뒷전 하단은 깎음
        let sh = Shape(); sh.moveTo(-0.55, -0.275); sh.lineTo(-0.9, -0.02); sh.lineTo(-1.22, 0.275); sh.lineTo(0.95, 0.275); sh.lineTo(0.95, 0.04); sh.lineTo(0.62, -0.275); sh.closePath()
        let g = ExtrudeGeometry(sh, ExtrudeOptions(curveSegments: 4, depth: 0.1, bevelEnabled: true, bevelThickness: 0.02, bevelSize: 0.02, bevelSegments: 2))
        g.rotateY(-Double.pi / 2); g.translate(0.05, 0, 0); g.computeVertexNormals()
        old.geometry.dispose(); old.geometry = g; old.userData["m51"] = 1; n += 1
    }
    return n
}

private func mergeGeo(_ list: [BufferGeometry]) -> BufferGeometry {
    var v: [Double] = [], nm: [Double] = [], ix: [Int] = []; var o = 0
    for g in list {
        let p = g.attributes["position"]!, q = g.attributes["normal"]!
        for i in 0..<p.count { v.append(p.getX(i)); v.append(p.getY(i)); v.append(p.getZ(i)); nm.append(q.getX(i)); nm.append(q.getY(i)); nm.append(q.getZ(i)) }
        let id = g.index!
        for i in 0..<id.count { ix.append(Int(id.array[i]) + o) }
        o += p.count
    }
    let r = BufferGeometry(); r.setAttribute("position", BufferAttribute(v, 3)); r.setAttribute("normal", BufferAttribute(nm, 3)); r.setIndex(ix); return r
}

/* ---- 2) 나셀 스트레이크 ---- */
@discardableResult func airframe_strakes() -> Int {
    var n = 0
    for e in engO {
        if e.g.userData["m51s"] != nil { continue }
        guard let ref = e.g.children.first(where: { $0 is Mesh && $0.userData["m51"] != nil }) as? Mesh else { continue }
        let sd = jsSign(e.g.position.x) != 0 ? jsSign(e.g.position.x) : 1, th = 1.05, r = 0.77
        var geo: [BufferGeometry] = []
        // 안쪽(-sd) 위쪽 45~60도 위치에 반경 방향 판 2장(앞 0.6m, 뒤 0.45m 간격)
        for (zc, len, ang) in [(-1.15, 0.5, th), (-0.8, 0.32, th + 0.3)] {
            let b = BoxGeometry(0.012, 0.16, len)
            b.rotateZ(sd * ang); let rr = r + 0.06; b.translate(-sd * sin(ang) * rr, cos(ang) * rr, zc); geo.append(b)
        }
        let m = Mesh(mergeGeo(geo), ref.material); m.userData["noBatch"] = 1; e.g.add(m); e.g.userData["m51s"] = 1; n += 1
    }
    return n
}

/* ---- 3) 화물칸 도어 윤곽 (동체 곡면 위, 기존 이음선 a=2.1 / 2.6 사이) ---- */
private let AF_PR: [[Double]] = [[-10.6, 0.035], [-10.25, 0.18], [-9.65, 0.48], [-8.8, 0.88], [-7.7, 1.18], [-6.2, 1.38], [-3.8, 1.48], [0, 1.5], [4.8, 1.46], [7.3, 1.3], [9.1, 0.98], [10.2, 0.58], [10.8, 0.12]]
private func afRad(_ z: Double) -> Double {
    var i = 1
    while i < AF_PR.count - 1 && z > AF_PR[i][0] { i += 1 }
    let a = AF_PR[i - 1], b = AF_PR[i]
    return a[1] + (b[1] - a[1]) * Swift.min(1, Swift.max(0, (z - a[0]) / (b[0] - a[0])))
}
@discardableResult func airframe_cargo() -> Int {
    if fus.userData["m51c"] != nil { return 0 }
    var v: [Double] = [], ix: [Int] = []; let OFF = 0.017
    func pt(_ z: Double, _ a: Double, _ sd: Double) -> [Double] { let r = afRad(z) + OFF; return [sd * r * sin(a), r * cos(a), z] }
    // (z,a) 공간의 사각 띠: [z0,z1]×[a0,a1]
    func quadStrip(_ z0: Double, _ z1: Double, _ a0: Double, _ a1: Double, _ sd: Double, _ nz: Int, _ na: Int) {
        let b = v.count / 3
        for i in 0...nz { for j in 0...na { v.append(contentsOf: pt(z0 + (z1 - z0) * Double(i) / Double(nz), a0 + (a1 - a0) * Double(j) / Double(na), sd)) } }
        for i in 0..<nz { for j in 0..<na { let p = b + i * (na + 1) + j, q = p + na + 1; ix.append(contentsOf: [p, q, p + 1, q, q + 1, p + 1]) } }
    }
    let W = 0.022, AW = 0.016
    func door(_ z0: Double, _ z1: Double, _ a0: Double, _ a1: Double, _ sd: Double) {
        quadStrip(z0, z1, a0, a0 + AW, sd, 10, 1); quadStrip(z0, z1, a1 - AW, a1, sd, 10, 1); quadStrip(z0, z0 + W, a0, a1, sd, 1, 6); quadStrip(z1 - W, z1, a0, a1, sd, 1, 6)
        // 도어 손잡이(작은 사각 홈)
        let zc = (z0 + z1) / 2, ac = a0 + (a1 - a0) * 0.62; quadStrip(zc - 0.09, zc + 0.09, ac - 0.025, ac + 0.025, sd, 2, 1)
    }
    for sd in [-1.0, 1.0] { door(-4.85, -3.75, 2.2, 2.52, sd); door(3.55, 4.7, 2.2, 2.52, sd) }
    let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(v, 3)); g.setIndex(ix); g.computeVertexNormals()
    let m = Mesh(g, MeshStandardMaterial(["color": 0x8a929a, "roughness": 0.6, "metalness": 0.4, "side": DoubleSide, "polygonOffset": true, "polygonOffsetFactor": -3, "polygonOffsetUnits": -3]))
    m.userData["noBatch"] = 1; fus.add(m); fus.userData["m51c"] = 1; return 1
}

/* ---- 4) SK-300 4륜 보기 ---- */
@discardableResult func airframe_bogie() -> Int {
    if (ACI >> 1) != 2 || gearG.userData["m51b"] != nil { return 0 }
    let u = gearU; var n = 0; let steel = MeshStandardMaterial(["color": 0x3a4046, "metalness": 0.8, "roughness": 0.4])
    for q in u.rg {
        if !q.main { continue }
        let rg = q.g, ws = u.wh.filter { $0.parent === rg }; if ws.count < 2 { continue }
        let Z = 0.55
        for w in ws {
            // 간략 복제: 타이어 + 양쪽 휠 디스크(앞 4개 자식은 타이어/디스크/림/허브, 17번째부터 반대쪽)
            let c = Group(), ch = w.children
            for i in [0, 1, 2, 3, 17, 18, 19, 20] { if i < ch.count { c.add(ch[i].clone()) } }
            c.position.set(w.position.x, w.position.y, Z); w.position.z = -Z; rg.add(c); u.wh.append(c)
        }
        // 보기 빔: 두 축을 잇는 대들보 + 중심 피벗
        let x0 = ws[0].position.x, x1 = ws[ws.count - 1].position.x
        for x in [x0, x1] { let b = Mesh(CylinderGeometry(0.045, 0.045, 2 * Z, 10).rotateX(Double.pi / 2), steel); b.position.set(x * 0.55, -1.25, 0); b.userData["noBatch"] = 1; rg.add(b) }
        let ax = Mesh(CylinderGeometry(0.05, 0.05, (x1 - x0) + 0.1, 12).rotateZ(Double.pi / 2), steel); ax.position.set(0, -1.25, Z); ax.userData["noBatch"] = 1; rg.add(ax); n += 1
    }
    gearG.userData["m51b"] = 1; return n
}

/* ---- 5) 역추진: 나셀 뒤쪽 덮개(트랜스레이팅 슬리브)가 뒤로 밀리며 안쪽 캐스케이드 베인이 드러남 (st.rev 에 반응) ---- */
private func NRf(_ z: Double) -> Double { return 0.71 + (0.56 - 0.71) * (z - 0.6) / 0.8 } // 나셀 반지름(z 0.6~1.4 구간 선형)
@discardableResult func airframe_revParts() -> Int {
    var n = 0
    for e in engO {
        let g = e.g; if g.userData["m51r"] != nil { continue }
        guard let ref = g.children.first(where: { $0 is Mesh && $0.userData["m51"] != nil }) as? Mesh else { continue }
        func prof(_ z0: Double, _ z1: Double, _ off: Double, _ N: Int) -> BufferGeometry {
            var a: [Vector2] = []
            for i in 0...N { let z = z0 + (z1 - z0) * Double(i) / Double(N); a.append(Vector2(NRf(z) + off, z)) }
            return LatheGeometry(a, 40).rotateX(Double.pi / 2)
        }
        let dark = MeshStandardMaterial(["color": 0x14171a, "roughness": 0.6, "metalness": 0.6, "side": DoubleSide])
        // 캐스케이드: 어두운 띠 + 방사 베인
        let cas = Group(); cas.add(Mesh(prof(0.62, 1.2, 0.006, 6), dark))
        var vg: [BufferGeometry] = []
        for i in 0..<30 { let b = BoxGeometry(0.012, 0.07, 0.5), an = Double(i) / 30 * Double.pi * 2, r = NRf(0.95) + 0.03; b.rotateZ(an); b.translate(-sin(an) * r, cos(an) * r, 0.92); vg.append(b) }
        let vm = Mesh(mergeGeo(vg), MeshStandardMaterial(["color": 0x6b737a, "roughness": 0.5, "metalness": 0.8])); cas.add(vm)
        // 슬리브: 나셀과 같은 흰 도장(파일론 재질 공유), 뒤로 슬라이드
        let sl = Mesh(prof(0.62, 1.4, 0.022, 8), ref.material)
        cas.visible = false; sl.visible = false; cas.userData["noBatch"] = 1; sl.userData["noBatch"] = 1
        g.add(cas); g.add(sl); g.userData["m51r"] = RevPart(cas: cas, sl: sl); n += 1
    }
    return n
}
func airframe_revTick(_ dt: Double) {
    if st == nil { return }
    for i in 0..<engO.count {
        guard let r = engO[i].g.userData["m51r"] as? RevPart else { continue }
        let live = !st.dead && !(i < st.edead.count && st.edead[i] != 0) && !(i < st.cut.count && st.cut[i] != 0) && ew(i) != 0, goal = st.rev != 0 && live ? 1.0 : 0.0
        let d = goal - r.vv; r.vv += jsSign(d) * Swift.min(abs(d), dt * 0.8)
        let k = r.vv * r.vv * (3 - 2 * r.vv), on = r.vv > 0.01; r.cas.visible = on; r.sl.visible = on
        if on { r.sl.position.z = 0.52 * k; r.sl.scale.set(1, 1, 1); r.cas.scale.set(1, 1, 1) }
    }
}
@discardableResult func airframe_all() -> [Int] { return [airframe_pylons(), airframe_strakes(), airframe_cargo(), airframe_bogie(), airframe_revParts()] }

func ext51_initAirframe() {
    if rxT("[?&]noairframe", Query.search) { return }
    let b0 = build
    build = { b0(); _ = airframe_all() }
    if P != nil && P.userData["m51"] == nil { P.userData["m51"] = 1; _ = airframe_all() }
    let fx0 = fx
    fx = { dt in airframe_revTick(dt); fx0(dt) }
}
