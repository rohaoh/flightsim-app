import Foundation

/* ===== 성능: 기체 정지 부품 병합 (화면 결과 동일, 그리기 호출만 감소) =====
 기체(P)는 움직이는 물체라 씬 자동 배칭(10-drawbatch) 대상이 아니라서, 메시 하나가 그리기 호출 하나(그림자 패스에서 또 하나)였다.
 build() 직후 "같은 부모 그룹 안에서 같은 재질 객체를 쓰는 정지한 불투명 메시"를 부모 기준 좌표로 구워 하나로 합친다.
 - 부모 그룹(조종면·기어·팬 등 움직이는 단위)은 그대로이므로 동작은 같다. 재질·텍스처·삼각형·그림자 설정 불변.
 - 합치지 않는 것: 조명 렌즈·글로우, 날개 휨 대상, 엔진 불꽃/블러, 그루터기, 투명(팬 블레이드 제외), 셰이더 재질, 자식이 있는 메시, userData 가 있는 메시, 조종석(CK.G).
 - 객실 시점(84-cabin)이 숨기는 창 부품(aWl 속성, 정점 63개의 가운데 막힌 원판)은 같은 숨김 규칙이 적용되도록 별도 묶음으로 만들고 aWl 을 채워 넣는다.
 ?noacmerge 로 끔. 진단: ACMERGE (stats) */

final class ACMERGET {
    var meshes = 0, merged = 0, calls = 0, off = false, softUnbatched = 0, softMerged = 0, dedup = 0, wingMats = 0
    func isSoft(_ o: Object3D) -> Bool { return SMEM[o.id] != nil }
    func softCount() -> Int { return SB.count }
}
let ACMERGE = ACMERGET()

private final class SoftB {
    let node: Object3D, list: [Object3D], mesh: Mesh, snaps: [Double], mats: [Material]
    var dead = false
    init(node: Object3D, list: [Object3D], mesh: Mesh, snaps: [Double], mats: [Material]) { self.node = node; self.list = list; self.mesh = mesh; self.snaps = snaps; self.mats = mats }
}
private var SB: [ObjectIdentifier: SoftB] = [:]
private var SBOrder: [SoftB] = []
private var SMEM: [Int: SoftB] = [:]
private var SPAR: [Int: [Object3D]] = [:]

private let amM4 = Matrix4(), amN3 = Matrix3(), amV = Vector3()

// 84-cabin 의 exteriorWin 과 같은 판정: 가운데가 막힌 창 둘레 원판인가
private func capDisc(_ g: BufferGeometry) -> Bool {
    guard let p = g.attributes["position"], p.count == 63 else { return false }
    for i in 1..<21 { if abs(p.getX(i) - p.getX(0)) + abs(p.getY(i) - p.getY(0)) + abs(p.getZ(i) - p.getZ(0)) > 1e-6 { return false } }
    return true
}
private func cabinHide(_ o: Mesh) -> Bool { return o.geometry.attributes["aWl"] != nil || capDisc(o.geometry) }

private func protSet() -> Set<Int> {
    var s = Set<Int>()
    if let L = LTS {
        for k in ["nav", "bcn", "stb", "lnd", "txi", "tof"] { L.list2(k).forEach { s.insert($0.id) } }
        for (_, v) in L.lm { v.forEach { s.insert($0.id) } }
    }
    wingG.forEach { w in if let rd = w.userData["rid"] as? [RidRec] { rd.forEach { s.insert($0.o.id) } } }
    engO.forEach { e in s.insert(e.flame.id); s.insert(e.blur.id) }
    stump.values.forEach { s.insert($0.id) }
    return s
}
private func userDataOk(_ o: Object3D) -> Bool { for k in o.userData.keys { if k != "noBatch" && k != "m51" { return false } }; return true }
private func eligible(_ o: Object3D, _ prot: Set<Int>, _ fan: Object3D?) -> Mesh? {
    guard let me = o as? Mesh, !(o is InstancedMesh), !(o is SkinnedMesh), o.visible, o.children.isEmpty, !prot.contains(o.id) else { return nil }
    let m = me.material, g = me.geometry
    if me.isMaterialArray || g.attributes["position"] == nil || !g.morphAttributes.isEmpty { return nil }
    if m is MeshBasicMaterial || m is ShaderMaterial || m is PointsMaterial || m is LineBasicMaterial { return nil }
    if m.transparent && o.parent !== fan { return nil }
    if o.onBeforeRender != nil || !userDataOk(o) { return nil }
    for (_, a) in g.attributes { if a.normalized { return nil } }
    return me
}

private func mergeList(_ list: [Mesh], _ hide: Bool) -> BufferGeometry {
    var nv = 0, ni = 0; let idx = list[0].geometry.index != nil
    for o in list { let g = o.geometry; nv += g.attributes["position"]!.count; ni += idx ? g.index!.count : 0 }
    var names = Array(list[0].geometry.attributes.keys).sorted(); if hide && !names.contains("aWl") { names.append("aWl") }
    let out = BufferGeometry(); var arr: [String: [Float]] = [:]; var sizes: [String: Int] = [:]
    for n in names { let src = list[0].geometry.attributes[n], sz = src != nil ? src!.itemSize : 1; sizes[n] = sz; arr[n] = [Float](repeating: 0, count: nv * sz) }
    var I: [UInt32] = idx ? [UInt32](repeating: 0, count: ni) : []; var vo = 0, io = 0
    for o in list {
        o.updateMatrix(); amM4.copy(o.matrix); amN3.getNormalMatrix(amM4)
        let flip = amM4.determinant() < 0, g = o.geometry, PA = g.attributes["position"]!, c = PA.count
        for n in names {
            guard let a = g.attributes[n] else { continue } // aWl 보충분은 0
            let sz = a.itemSize, A = a.array
            if n == "position" {
                for i in 0..<c { amV.set(Double(A[i * 3]), Double(A[i * 3 + 1]), Double(A[i * 3 + 2])).applyMatrix4(amM4); arr[n]![(vo + i) * 3] = Float(amV.x); arr[n]![(vo + i) * 3 + 1] = Float(amV.y); arr[n]![(vo + i) * 3 + 2] = Float(amV.z) }
            } else if n == "normal" {
                for i in 0..<c { amV.set(Double(A[i * 3]), Double(A[i * 3 + 1]), Double(A[i * 3 + 2])).applyMatrix3(amN3).normalize(); arr[n]![(vo + i) * 3] = Float(amV.x); arr[n]![(vo + i) * 3 + 1] = Float(amV.y); arr[n]![(vo + i) * 3 + 2] = Float(amV.z) }
            } else {
                for i in 0..<A.count { arr[n]![vo * sz + i] = A[i] }
            }
        }
        if idx {
            let X = g.index!.array, k = g.index!.count
            var i = 0
            while i < k {
                let a = X[i] + UInt32(vo), b = X[i + 1] + UInt32(vo), d = X[i + 2] + UInt32(vo)
                if flip { I[io + i] = a; I[io + i + 1] = d; I[io + i + 2] = b } else { I[io + i] = a; I[io + i + 1] = b; I[io + i + 2] = d }
                i += 3
            }
            io += k
        } else if flip { /* 비인덱스 + 반전: 삼각형 정점 순서 교환 */
            var i = 0
            while i + 2 < c {
                for n in ["position", "normal", "uv"] {
                    if arr[n] == nil { continue }
                    let s = n == "uv" ? 2 : 3, o1 = (vo + i + 1) * s, o2 = (vo + i + 2) * s
                    for q in 0..<s { let t = arr[n]![o1 + q]; arr[n]![o1 + q] = arr[n]![o2 + q]; arr[n]![o2 + q] = t }
                }
                i += 3
            }
        }
        vo += c
    }
    for n in names { out.setAttribute(n, BufferAttribute(arr[n]!, sizes[n]!)) }
    if idx { out.setIndex(I) }
    out.computeBoundingSphere(); out.computeBoundingBox(); return out
}

private func mergeKey(_ o: Mesh, _ hide: Bool?) -> String {
    let g = o.geometry
    var k = [o.material.uuid, o.castShadow ? "1" : "0", o.receiveShadow ? "1" : "0", jsNumberString(Double(o.renderOrder)), o.frustumCulled ? "1" : "0", String(o.layers.mask), g.index != nil ? "1" : "0", g.attributes.keys.sorted().joined(separator: ",")]
    if let h = hide { k.append(h ? "1" : "0") }
    return k.joined(separator: "|")
}
private func copyMeshProps(_ m: Mesh, _ first: Mesh) {
    m.castShadow = first.castShadow; m.receiveShadow = first.receiveShadow; m.renderOrder = first.renderOrder; m.frustumCulled = first.frustumCulled; m.layers.mask = first.layers.mask; m.userData["m52"] = 1
}
private func mergeNode(_ node: Object3D, _ prot: Set<Int>, _ fan: Object3D?) {
    var keys: [String] = [], buckets: [String: (list: [Mesh], hide: Bool)] = [:]
    for o in node.children {
        guard let me = eligible(o, prot, fan) else { continue }
        let hide = cabinHide(me), key = mergeKey(me, hide)
        if buckets[key] == nil { buckets[key] = (list: [], hide: hide); keys.append(key) }
        buckets[key]!.list.append(me)
    }
    for key in keys {
        let b = buckets[key]!; ACMERGE.meshes += b.list.count
        if b.list.count < 2 { ACMERGE.calls += 1; continue }
        let first = b.list[0], geo = mergeList(b.list, b.hide), m = Mesh(geo, first.material)
        copyMeshProps(m, first)
        node.add(m); for o in b.list { node.remove(o) }; ACMERGE.merged += b.list.count; ACMERGE.calls += 1
    }
}

/* 날개: wingBend 가 메시마다 재질을 복제(휨 셰이더 주입)해서 같은 재질이 수십 개로 갈라져 있다 → 속성이 완전히 같은 것끼리 한 재질로 통합.
 날개 하위에만 적용(동적으로 바뀌는 재질 — 창·로고·브레이크 열 — 은 날개에 없음). */
private func matSig(_ m: Material) -> String {
    func t(_ x: Texture?) -> String { return x != nil ? x!.uuid : "" }
    func d(_ x: Double) -> String { return jsNumberString(x) }
    var a: [String] = [m.type]
    if let s = m as? MeshStandardMaterial {
        a += [String(s.color.getHex()), String(s.emissive.getHex()), d(s.emissiveIntensity), d(s.roughness), d(s.metalness)]
    } else if let b = m as? MeshBasicMaterial { a += [String(b.color.getHex()), "", "", "", ""] } else { a += ["", "", "", "", ""] }
    a += [d(m.opacity), m.transparent ? "true" : "false", String(m.side)]
    if let s = m as? MeshStandardMaterial { a += [t(s.map), t(s.bumpMap), d(s.bumpScale), t(s.alphaMap), t(s.emissiveMap), t(s.envMap), d(s.envMapIntensity)] }
    else if let b = m as? MeshBasicMaterial { a += [t(b.map), "", "", t(b.alphaMap), "", t(b.envMap), ""] } else { a += ["", "", "", "", "", "", ""] }
    a += [m.polygonOffset ? "true" : "false", d(m.polygonOffsetFactor), d(m.polygonOffsetUnits)]
    if let p = m as? MeshPhysicalMaterial { a += [d(p.clearcoat), d(p.clearcoatRoughness)] } else { a += ["", ""] }
    a += [m.name, m.vertexColors ? "true" : "false", m.flatShading ? "true" : "false", m.depthWrite ? "true" : "false", m.depthTest ? "true" : "false", d(m.alphaTest)]
    // 원본은 onBeforeCompile.toString() (함수 원문). Swift 는 클로저 원문이 없어 존재 여부로 대신한다(날개의 휨 셰이더 주입은 모두 같은 함수).
    a += [m.onBeforeCompile != nil ? "obc" : "", m.customProgramCacheKey != nil ? m.customProgramCacheKey!() : ""]
    return a.joined(separator: "|")
}
private func dedupeWingMats() -> Int {
    var n = 0
    for w in wingG {
        var canon: [String: Material] = [:]
        w.traverse { o in
            guard let me = o as? Mesh, !me.isMaterialArray, !(me.material is ShaderMaterial) else { return }
            let k = matSig(me.material)
            if let c = canon[k] { if c !== me.material { me.material = c; n += 1 } } else { canon[k] = me.material }
        }
    }
    return n
}

/* 같은 부모 안에서 속성이 완전히 같은 재질을 하나로 통합(병합 전처리). 런타임에 개별로 바뀌는 재질은 제외. */
private func protMats() -> Set<ObjectIdentifier> {
    var s = Set<ObjectIdentifier>()
    if let L = LTS { L.logoM.forEach { s.insert(ObjectIdentifier($0)) } }
    if let r = gearU.rot { s.insert(ObjectIdentifier(r)) }
    engO.forEach { e in
        s.insert(ObjectIdentifier(e.fm)); s.insert(ObjectIdentifier(e.blur.material))
        if let fm = e.flame as? Mesh { s.insert(ObjectIdentifier(fm.material)) }
        e.flame.traverse { o in if let mo = o as? Mesh { s.insert(ObjectIdentifier(mo.material)) } }
    }
    P.traverse { o in
        if let mo = o as? Mesh, mo.material.name == "win" || mo.material is MeshBasicMaterial || mo.material is ShaderMaterial { s.insert(ObjectIdentifier(mo.material)) }
    }
    return s
}
private func dedupeNode(_ node: Object3D, _ prot: Set<Int>, _ pm: Set<ObjectIdentifier>) -> Int {
    var canon: [String: Material]? = nil; var n = 0
    for o in node.children {
        guard let me = eligible(o, prot, nil) else { continue }
        let m = me.material
        if pm.contains(ObjectIdentifier(m)) || m.onBeforeCompile != nil { continue }
        if canon == nil { canon = [:] }
        let k = matSig(m)
        if let c = canon![k] { if c !== m { me.material = c; n += 1 } } else { canon![k] = m }
    }
    return n
}

/* ===== 조종석 소프트 병합 =====
 조종석(CK.G) 부품은 다른 모듈이 직접 잡고 움직일 수 있어서(요크·스위치 등) 영구 병합하지 않는다.
 합친 묶음의 원본은 씬에서 빼 두되 부모·참조는 그대로 두고, 렌더 직전마다 원본의 위치/회전/크기/가시성/재질이 바뀌었는지 검사한다.
 바뀌었으면 그 묶음만 같은 프레임에 즉시 원본으로 복원(이후 계속 개별 그리기) → 화면·동작 동일.
 remove/add/traverse 도 원본이 그대로 있는 것처럼 동작하게 후킹(10-drawbatch 와 같은 방식). */
private func snapTo(_ o: Object3D, _ a: inout [Double], _ i: Int) {
    let p = o.position, q = o.quaternion, s = o.scale
    a[i] = p.x; a[i + 1] = p.y; a[i + 2] = p.z; a[i + 3] = q.x; a[i + 4] = q.y; a[i + 5] = q.z; a[i + 6] = q.w; a[i + 7] = s.x; a[i + 8] = s.y; a[i + 9] = s.z; a[i + 10] = o.visible ? 1 : 0
}
private func softUnbatch(_ b: SoftB, _ why: String) {
    if b.dead { return }
    b.dead = true; SBOrder.removeAll { $0 === b }; SB[ObjectIdentifier(b)] = nil; ACMERGE.softUnbatched += 1
    b.node.removeRaw(b.mesh); b.mesh.geometry.dispose()
    for o in b.list {
        SMEM[o.id] = nil
        if var st = SPAR[b.node.id] { st.removeAll { $0 === o }; SPAR[b.node.id] = st }
        if !b.node.children.contains(where: { $0 === o }) { b.node.children.append(o) }
    }
}
private func attached(_ o: Object3D) -> Bool { var q: Object3D? = o; while let x = q { if x === S { return true }; q = x.parent }; return false }
private func softCheck() {
    if SBOrder.isEmpty { return }
    var a = [Double](repeating: 0, count: 11)
    for b in SBOrder {
        if b.dead { continue }
        if !attached(b.node) { // 지워진 기체의 묶음은 정리만
            b.dead = true; SBOrder.removeAll { $0 === b }; SB[ObjectIdentifier(b)] = nil
            for o in b.list { SMEM[o.id] = nil }; SPAR[b.node.id] = nil; continue
        }
        for i in 0..<b.list.count {
            let o = b.list[i]; snapTo(o, &a, 0); let s = b.snaps, k = i * 11
            var differ = (o as? Mesh)?.material !== b.mats[i] || o.parent !== b.node
            if !differ { for j in 0..<11 where a[j] != s[k + j] { differ = true; break } }
            if differ { softUnbatch(b, "changed"); break }
        }
    }
}
private func ckProt() -> Set<Int> {
    var s = Set<Int>(); var seen = Set<ObjectIdentifier>()
    func walk(_ v: Any, _ d: Int) {
        if d > 3 { return }
        if let o = v as? Object3D { s.insert(o.id); return }
        if v is Material || v is Texture || v is El || v is Vector3 { return }
        let mir = Mirror(reflecting: v)
        if mir.displayStyle == .class { if let obj = v as AnyObject? { let id = ObjectIdentifier(obj); if seen.contains(id) { return }; seen.insert(id) } }
        if mir.displayStyle == .optional { for c in mir.children { walk(c.value, d) }; return }
        if mir.displayStyle == .collection || mir.displayStyle == .set || mir.displayStyle == .dictionary || mir.displayStyle == .tuple { for c in mir.children { walk(c.value, d + 1) }; return }
        if mir.displayStyle == .class || mir.displayStyle == .struct { for c in mir.children { walk(c.value, d + 1) } }
    }
    if let ck = CK { for c in Mirror(reflecting: ck).children { walk(c.value, 0) } }
    return s
}
@discardableResult private func softMergeCockpit() -> Int {
    guard let g = CK?.G, g.userData["m52s"] == nil else { return 0 }
    g.userData["m52s"] = 1
    var prot = protSet(); ckProt().forEach { prot.insert($0) }
    var n = 0; var nodes: [Object3D] = []; g.traverse { nodes.append($0) }
    for node in nodes {
        var keys: [String] = [], buckets: [String: [Mesh]] = [:]
        for o in node.children {
            guard let me = eligible(o, prot, nil) else { continue }
            let key = mergeKey(me, nil)
            if buckets[key] == nil { buckets[key] = []; keys.append(key) }
            buckets[key]!.append(me)
        }
        for key in keys {
            let list = buckets[key]!; if list.count < 2 { continue }
            let first = list[0], geo = mergeList(list, false), m = Mesh(geo, first.material)
            copyMeshProps(m, first)
            var snaps = [Double](repeating: 0, count: list.count * 11)
            for (i, o) in list.enumerated() { snapTo(o, &snaps, i * 11) }
            let b = SoftB(node: node, list: list, mesh: m, snaps: snaps, mats: list.map { $0.material })
            node.add(m)
            for o in list {
                if let i = node.children.firstIndex(where: { $0 === o }) { node.children.remove(at: i) }
                SMEM[o.id] = b; SPAR[node.id, default: []].append(o)
            }
            SB[ObjectIdentifier(b)] = b; SBOrder.append(b); n += list.count
        }
    }
    ACMERGE.softMerged += n; return n
}

private func acRun() {
    if ACMERGE.off || P == nil || P.userData["m52"] != nil { return }
    P.userData["m52"] = 1
    ACMERGE.meshes = 0; ACMERGE.merged = 0; ACMERGE.calls = 0
    let prot = protSet(); var skip = Set<Int>(); ACMERGE.wingMats = dedupeWingMats()
    if let g = CK?.G { skip.insert(g.id) }
    var fans = Set<Int>(); engO.forEach { fans.insert($0.fan.id) }
    var nodes: [Object3D] = []; P.traverse { nodes.append($0) }
    func inSkip(_ o: Object3D) -> Bool { var q: Object3D? = o; while let x = q { if skip.contains(x.id) { return true }; q = x.parent }; return false }
    let pm = protMats(); ACMERGE.dedup = 0
    for n in nodes {
        if inSkip(n) { continue }
        ACMERGE.dedup += dedupeNode(n, prot, pm); mergeNode(n, prot, fans.contains(n.id) ? n : nil)
    }
    softMergeCockpit()
}

func ext52_initAcMerge() {
    if rxT("[?&]noacmerge", Query.search) { return }
    let b0 = build
    build = { b0(); acRun() }
    // Object3D.prototype.remove/add/traverse 후킹 (앞선 10-drawbatch 후킹 뒤에 이어 붙인다)
    let rm0 = Object3D.removeHook, ad0 = Object3D.addHook, tv0 = Object3D.traverseExtra
    Object3D.removeHook = { o in if let b = SMEM[o.id] { softUnbatch(b, "remove") }; rm0?(o) }
    Object3D.addHook = { o in if let b = SMEM[o.id] { softUnbatch(b, "re-add") }; ad0?(o) }
    Object3D.traverseExtra = { me in
        var r = tv0?(me) ?? []
        if let st = SPAR[me.id], !st.isEmpty { r += st }
        return r
    }
    R.wrapRender { old in { s, c in softCheck(); old(s, c) } }
    acRun()
}
