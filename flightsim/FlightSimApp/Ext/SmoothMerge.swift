// ext/99d-smooth.js 변환 (2/4): 4) 고정 물체 합치기, 5) 비행기(P)·조종석(CK.G) 고정 부품 합치기 + 그림자 한 덩어리
/* ===== 4) 고정 물체 합치기: 건물·공항 구조물처럼 움직이지 않는 작은 상자들을 재질별로 한 덩어리로 =====
 - 맨 위 그룹(장면 바로 아래) 중 일반 메시가 8개 이상인 것만. 비행기·조종석·객실·바다는 제외.
 - 3초 동안 위치/표시가 그대로인 메시만 합침. 원본은 그대로 두고 레이어만 꺼서(31) 안 그림.
 - 이후 원본의 위치·표시·재질이 바뀌면 그 그룹은 즉시 원래대로 되돌림(보이는 결과 동일 유지). */
import Foundation

final class MergeRec {
    var made: [Mesh], used: [Mesh], a: [Double], U: [Material], f: MFP
    init(made: [Mesh], used: [Mesh], a: [Double], U: [Material], f: MFP) { self.made = made; self.used = used; self.a = a; self.U = U; self.f = f }
}
final class MergerState {
    var r: MergerRec? = nil
    var snap: (ms: [Mesh], N: [Object3D], a: [Double], U: [Material], f: MFP, R0: Object3D)? = nil
    var tries = 0, next = 0.0, root: Object3D? = nil, undos = 0
    var mats: [Material]? = nil
}
final class MergerRec {
    var made: [Mesh], used: [Mesh], cast: [Mesh], N: [Object3D], a: [Double], U: [Material], f: MFP
    init(made: [Mesh], used: [Mesh], cast: [Mesh], N: [Object3D], a: [Double], U: [Material], f: MFP) { self.made = made; self.used = used; self.cast = cast; self.N = N; self.a = a; self.U = U; self.f = f }
}
final class MergeT {
    var groups: [Int: (t: Object3D, r: MergeRec)] = [:]
    var on = !rxT("[?&]nomerge", Query.search), saved = 0
    var plane = MergerState(), cockpit = MergerState()
    func undoAll() { for (_, g) in groups { smUndo(g.t, g.r) } }
}
let PERF_MERGE = MergeT()
/// 재질 지문 (원본 mfp: {a: Float64Array, r: [map, emissiveMap, alphaMap, normalMap]})
struct MFP { var a: [Double]; var r: [Texture?] }

private let T4 = Matrix4(), IV = Matrix4()
private var pendM: [Int: (ms: [Mesh], a: [Double], U: [Material], f: MFP)] = [:]
private var NEVER = Set<Int>(), BAD = Set<Int>(), TRYM: [Int: Int] = [:], VT: [Int: [Double]] = [:]

private func skipTop(_ t: Object3D) -> Bool {
    if t === P || t is Camera || t is Light { return true }
    if let ck = CK, t === ck.G { return true }
    if let cv = CABV, cv.G === t { return true }
    if let w = WATER, let wm = w.mat, let me = t as? Mesh, me.material === wm { return true }
    return false
}
private func eligible(_ o: Object3D) -> Bool {
    guard let me = o as? Mesh, !(me is InstancedMesh), !(me is SkinnedMesh), me.morphTargetInfluences == nil, !me.isMaterialArray, me.children.isEmpty,
          me.geometry.attributes["position"] != nil, me.onBeforeRender == nil, me.userData["noMerge"] == nil, !BAD.contains(me.id) else { return false }
    return true
}
private func vis(_ o: Object3D) -> Bool { var q: Object3D? = o; while let x = q { if !x.visible { return false }; q = x.parent }; return true }
private func jb(_ b: Bool) -> String { return b ? "true" : "false" }
private func u(_ t: Texture?) -> String { return t?.uuid ?? "" }
func smMh(_ m: Material) -> String {
    if m is ShaderMaterial || m.onBeforeCompile != nil { return "id" + String(ObjectIdentifier(m).hashValue) }
    var color = "", emissive = "", emi = "", rough = "", metal = "", map = "", emap = "", nmap = "", rmap = "", aomap = "", env = "", amap = "", envI = "", clearcoat = "", transmission = "", sheen = "", iridescence = ""
    if let b = m as? MeshBasicMaterial { color = b.color.getHexString(); map = u(b.map); aomap = u(b.aoMap); env = u(b.envMap); amap = u(b.alphaMap) }
    if let s = m as? MeshStandardMaterial {
        color = s.color.getHexString(); emissive = s.emissive.getHexString(); emi = jsNumberString(s.emissiveIntensity); rough = jsNumberString(s.roughness); metal = jsNumberString(s.metalness)
        map = u(s.map); emap = u(s.emissiveMap); nmap = u(s.normalMap); rmap = u(s.roughnessMap); aomap = u(s.aoMap); env = u(s.envMap); amap = u(s.alphaMap); envI = jsNumberString(s.envMapIntensity)
    }
    if let p = m as? MeshPhysicalMaterial { clearcoat = jsNumberString(p.clearcoat); transmission = jsNumberString(p.transmission); sheen = jsNumberString(p.sheen); iridescence = jsNumberString(p.iridescence) }
    let parts: [String] = [m.type, color, emissive, emi, rough, metal, map, emap, nmap, rmap, aomap, env, amap, jb(m.transparent), jsNumberString(m.opacity), String(m.side), jb(m.vertexColors), jb(m.flatShading), envI, jb(m.depthWrite), jb(m.depthTest), jsNumberString(m.alphaTest), jb(m.fog), jb(m.toneMapped), jb(m.polygonOffset), jsNumberString(m.polygonOffsetFactor), jb(m.wireframe), String(m.blending), jb(m.visible), clearcoat, transmission, sheen, iridescence, ""]
    return parts.joined(separator: ",")
}
private func sig(_ o: Object3D) -> String {
    let e = o.matrixWorld.elements
    return toFixed(e[0], 4) + toFixed(e[5], 4) + toFixed(e[10], 4) + toFixed(e[12], 2) + toFixed(e[13], 2) + toFixed(e[14], 2) + (o.visible ? "1" : "0") + smMh((o as! Mesh).material)
}
// 숫자 스냅샷(문자열 비교보다 수십 배 빠름): 월드행렬 주요 6값 + 표시 여부
private func snapA(_ ms: [Object3D]) -> [Double] {
    var a = [Double](repeating: 0, count: ms.count * 7)
    for i in 0..<ms.count { let e = ms[i].matrixWorld.elements, b = i * 7; a[b] = e[0]; a[b + 1] = e[5]; a[b + 2] = e[10]; a[b + 3] = e[12]; a[b + 4] = e[13]; a[b + 5] = e[14]; a[b + 6] = ms[i].visible ? 1 : 0 }
    return a
}
private func sameAt(_ o: Object3D, _ a: [Double], _ i: Int) -> Bool {
    let e = o.matrixWorld.elements, b = i * 7
    return a[b] == e[0] && a[b + 1] == e[5] && a[b + 2] == e[10] && a[b + 3] == e[12] && a[b + 4] == e[13] && a[b + 5] == e[14] && a[b + 6] == (o.visible ? 1 : 0)
}
private func uniqM(_ ms: [Mesh]) -> [Material] { var seen = Set<ObjectIdentifier>(), out: [Material] = []; for o in ms { let m = o.material; if seen.insert(ObjectIdentifier(m)).inserted { out.append(m) } }; return out }
private func visT(_ o: Object3D, _ t: Object3D) -> Bool { var q: Object3D? = o; while let x = q, x !== t { if !x.visible { return false }; q = x.parent }; return true }

private func scan() {
    if !PERF_MERGE.on || S == nil { return }
    for t in S.children {
        if PERF_MERGE.groups[t.id] != nil || NEVER.contains(t.id) || skipTop(t) { continue }
        var ms: [Mesh] = []; t.traverse { o in if eligible(o) && vis(o) { ms.append(o as! Mesh) } }
        if ms.count < 8 { pendM[t.id] = nil; continue }
        guard let p = pendM[t.id] else { let U = uniqM(ms); pendM[t.id] = (ms, snapA(ms), U, mfp(U)); continue }
        pendM[t.id] = nil; let mc = mdiff(p.U, p.f)
        var ok: [Mesh] = []; for (i, o) in p.ms.enumerated() { if o.parent != nil && vis(o) && sameAt(o, p.a, i) && !(mc != nil && mc!.contains(ObjectIdentifier(o.material))) { ok.append(o) } }
        if ok.count >= 8 { smMerge(t, ok) }
    }
}
private func key(_ o: Mesh) -> String {
    let g = o.geometry, a = g.attributes.keys.sorted().joined(separator: ",")
    return smMh(o.material) + "|" + a + "|" + (g.index != nil ? "1" : "0") + "|" + jb(o.castShadow) + jb(o.receiveShadow) + "|" + String(o.renderOrder) + "|" + jb(o.frustumCulled)
}
private func smMerge(_ t: Object3D, _ ms: [Mesh]) {
    t.updateMatrixWorld(true); IV.copy(t.matrixWorld).invert()
    var B: [String: [Mesh]] = [:], order: [String] = []
    for o in ms { let k = key(o); if B[k] == nil { order.append(k) }; B[k, default: []].append(o) }
    var made: [Mesh] = [], used: [Mesh] = []
    for k in order {
        let L = B[k]!; if L.count < 2 { continue }
        let parts = L.map { o -> BufferGeometry in let g = o.geometry.clone(); T4.multiplyMatrices(IV, o.matrixWorld); g.applyMatrix4(T4); return g }
        guard let g = smCat(parts) else { continue }; parts.forEach { $0.dispose() }; let o0 = L[0]
        if ProcessInfo.processInfo.environment["FS_MERGELOG"] != nil { // TEMP-MERGELOG
            let bb = g.boundingBox, mt = o0.material as? MeshStandardMaterial, mb = o0.material as? MeshBasicMaterial
            let col = (mt?.color ?? mb?.color)?.getHexString() ?? "-"
            var mx = 0.0, mn = 1e18, mi = 0; for (i, q) in L.enumerated() { let w = q.matrixWorld.elements; let sc = abs(w[0]) + abs(w[5]) + abs(w[10]); if sc > mx { mx = sc; mi = i }; mn = Swift.min(mn, sc) }
            let src = L[mi].geometry.boundingBox
            FileHandle.standardError.write(("MERGELOG top=\(t.name) n=\(L.count) type=\(o0.material.type) col=\(col) bbox=\(bb?.min.x ?? 0),\(bb?.min.y ?? 0),\(bb?.min.z ?? 0)..\(bb?.max.x ?? 0),\(bb?.max.y ?? 0),\(bb?.max.z ?? 0) maxScale=\(mx) minScale=\(mn) srcType=\(L[mi].geometry.type) srcBB=\(src?.min.x ?? 0),\(src?.min.y ?? 0),\(src?.min.z ?? 0)..\(src?.max.x ?? 0),\(src?.max.y ?? 0),\(src?.max.z ?? 0)\n").data(using: .utf8)!)
        }
        let m = Mesh(g, o0.material); m.castShadow = o0.castShadow; m.receiveShadow = o0.receiveShadow; m.renderOrder = o0.renderOrder; m.frustumCulled = o0.frustumCulled; m.userData["noMerge"] = 1; m.name = "merged"; m.raycastOff = true
        t.add(m); made.append(m)
        for o in L { o.layers.mask = 0; o.layers.enable(31); used.append(o) }
    }
    if made.isEmpty { return }
    do { let U = uniqM(used); PERF_MERGE.groups[t.id] = (t, MergeRec(made: made, used: used, a: snapA(used), U: U, f: mfp(U))) }
    PERF_MERGE.saved += used.count - made.count
}
func smCat(_ gs: [BufferGeometry]) -> BufferGeometry? {
    let names = Array(gs[0].attributes.keys); var vc = 0, ic = 0; let idx = gs[0].index != nil
    for g in gs { vc += g.attributes["position"]!.count; ic += idx ? (g.index?.count ?? 0) : 0 }
    let out = BufferGeometry()
    for n in names.sorted() {
        let a0 = gs[0].attributes[n]!, sz = a0.itemSize; var arr = [Float](); arr.reserveCapacity(vc * sz)
        for g in gs {
            guard let a = g.attributes[n], a.itemSize == sz else { return nil }
            arr.append(contentsOf: a.array[0..<(a.count * sz)])
        }
        out.setAttribute(n, BufferAttribute(arr, sz))
    }
    if idx {
        var I = [UInt32](); I.reserveCapacity(ic); var b: UInt32 = 0
        for g in gs { guard let ix = g.index else { return nil }; for v in ix.array { I.append(v + b) }; b += UInt32(g.attributes["position"]!.count) }
        out.setIndex(I)
    }
    out.computeBoundingSphere(); out.computeBoundingBox(); return out
}
private func smUndoLocal(_ t: Object3D, _ r: MergeRec) {
    for m in r.made { t.removeFromParent2(m); m.geometry.dispose() }
    for o in r.used { o.layers.set(0) }
    PERF_MERGE.groups[t.id] = nil; PERF_MERGE.saved -= r.used.count - r.made.count
}
func smUndo(_ t: Object3D, _ r: MergeRec) { smUndoLocal(t, r) }
private extension Object3D { func removeFromParent2(_ c: Object3D) { removeRaw(c) } }
// 원본이 바뀌면 되돌림(바뀐 그룹은 다시 합치지 않음)
private func watch() {
    for (_, g) in PERF_MERGE.groups {
        let t = g.t, r = g.r
        if t.parent == nil { PERF_MERGE.groups[t.id] = nil; continue }
        var bad = false
        for i in 0..<r.used.count { let o = r.used[i]; if o.parent == nil || !sameAt(o, r.a, i) || !visT(o, t) { bad = true; BAD.insert(o.id) } }
        let mc = mdiff(r.U, r.f); if let mc = mc { bad = true; for o in r.used { if mc.contains(ObjectIdentifier(o.material)) { BAD.insert(o.id) } } }
        if bad { smUndo(t, r); let n = (TRYM[t.id] ?? 0) + 1; TRYM[t.id] = n; if n >= 4 { NEVER.insert(t.id) } }
    }
}

/* ---- 5) 비행기(P)·조종석(CK.G) 고정 부품 합치기 + 그림자 한 덩어리 ----
 - 루트 기준 상대 위치가 그대로인 부품만 재질별로 합침. 그림자는 재질과 상관없이 모양만 필요하므로 전부 한 덩어리(색은 안 그림)로.
 - 매 프레임 그리기 직전에 부품 위치·표시·재질(색·밝기·텍스처)을 검사해 하나라도 바뀌면 그 프레임부터 원본으로 되돌림.
 - 원본은 레이어 31로만 옮기므로 클릭 판정(레이캐스트)은 원본 그대로 동작(합친 덩어리는 클릭 판정 없음). */
func mfp(_ U: [Material]) -> MFP {
    var a = [Double](repeating: 0, count: U.count * 12), r: [Texture?] = []
    for (i, m) in U.enumerated() {
        let b = i * 12; var c: Color? = nil, e: Color? = nil, ei = 0.0, env = 0.0, ro = 0.0
        var map: Texture? = nil, emap: Texture? = nil, amap: Texture? = nil, nmap: Texture? = nil
        if let x = m as? MeshBasicMaterial { c = x.color; map = x.map; amap = x.alphaMap }
        if let x = m as? MeshStandardMaterial { c = x.color; e = x.emissive; ei = x.emissiveIntensity; env = x.envMapIntensity; ro = x.roughness; map = x.map; emap = x.emissiveMap; amap = x.alphaMap; nmap = x.normalMap }
        a[b] = c?.r ?? 0; a[b + 1] = c?.g ?? 0; a[b + 2] = c?.b ?? 0; a[b + 3] = e?.r ?? 0; a[b + 4] = e?.g ?? 0; a[b + 5] = e?.b ?? 0; a[b + 6] = ei; a[b + 7] = m.opacity; a[b + 8] = m.visible ? 1 : 0; a[b + 9] = Double(m.version); a[b + 10] = env; a[b + 11] = ro
        r.append(map); r.append(emap); r.append(amap); r.append(nmap)
    }
    return MFP(a: a, r: r)
}
func mdiff(_ U: [Material], _ f: MFP) -> Set<ObjectIdentifier>? {
    let t = mfp(U); var ch = Set<ObjectIdentifier>()
    for i in 0..<t.a.count where t.a[i] != f.a[i] { ch.insert(ObjectIdentifier(U[i / 12])) }
    for i in 0..<t.r.count where t.r[i] !== f.r[i] { ch.insert(ObjectIdentifier(U[i / 4])) }
    return ch.isEmpty ? nil : ch
}
private var SHM: [Int: MeshBasicMaterial] = [:]
private func shMat(_ side: Int) -> MeshBasicMaterial { if let m = SHM[side] { return m }; let m = MeshBasicMaterial(["colorWrite": false, "depthWrite": false, "side": side]); SHM[side] = m; return m }
private func okShadow(_ m: Material) -> Bool { return m.alphaTest == 0 && ((m as? MeshBasicMaterial)?.alphaMap ?? (m as? MeshStandardMaterial)?.alphaMap) == nil && !m.transparent && !(m is ShaderMaterial) && m.onBeforeCompile == nil }
private func nsnap(_ N: [Object3D]) -> [Double] {
    var a = [Double](repeating: 0, count: N.count * 11)
    for (i, q) in N.enumerated() { let b = i * 11; a[b] = q.position.x; a[b + 1] = q.position.y; a[b + 2] = q.position.z; a[b + 3] = q.quaternion.x; a[b + 4] = q.quaternion.y; a[b + 5] = q.quaternion.z; a[b + 6] = q.quaternion.w; a[b + 7] = q.scale.x; a[b + 8] = q.scale.y; a[b + 9] = q.scale.z; a[b + 10] = q.visible ? 1 : 0 }
    return a
}
private func ndiff(_ N: [Object3D], _ a: [Double]) -> [Object3D] {
    var bad: [Object3D] = []
    for i in 0..<N.count { let q = N[i], b = i * 11; if a[b] != q.position.x || a[b + 1] != q.position.y || a[b + 2] != q.position.z || a[b + 3] != q.quaternion.x || a[b + 4] != q.quaternion.y || a[b + 5] != q.quaternion.z || a[b + 6] != q.quaternion.w || a[b + 7] != q.scale.x || a[b + 8] != q.scale.y || a[b + 9] != q.scale.z || a[b + 10] != (q.visible ? 1 : 0) { bad.append(q) } }
    return bad
}
private func ckG() -> Object3D? { return CK?.G }

private func Merger(_ PM: MergerState, _ getRoot: @escaping () -> Object3D?, _ skip: ((Object3D) -> Bool)?) -> () -> Void {
    let nameDbg = PM === PERF_MERGE.plane ? "plane" : "cockpit"
    func ok(_ o: Object3D) -> Bool { let R0 = PM.root; var q: Object3D? = o; while let x = q, x !== R0 { if let s = skip, s(x) { return false }; q = x.parent }; return q != nil }
    func collect() -> [Mesh] { var ms: [Mesh] = []; PM.root!.traverse { o in if eligible(o) && vis(o) && ok(o) { ms.append(o as! Mesh) } }; return ms }
    func nodes(_ ms: [Mesh]) -> [Object3D] {
        var seen = Set<Int>(), N: [Object3D] = []
        for o in ms { var q: Object3D? = o; while let x = q, x !== PM.root { if seen.insert(x.id).inserted { N.append(x) }; q = x.parent } }
        return N
    }
    func merge(_ ms: [Mesh]) {
        let R0 = PM.root!; R0.updateMatrixWorld(true); IV.copy(R0.matrixWorld).invert()
        func rel(_ o: Mesh) -> BufferGeometry { let g = o.geometry.clone(); T4.multiplyMatrices(IV, o.matrixWorld); g.applyMatrix4(T4); return g }
        // 색만 다른 재질은 색을 정점에 구워 한 덩어리로(재질색×정점색 = 같은 결과). 그 외 속성은 모두 같아야 함
        func canBake(_ m: Material) -> Bool { return (m is MeshStandardMaterial || m is MeshBasicMaterial) && !(m is ShaderMaterial) && m.onBeforeCompile == nil }
        func colorOf(_ m: Material) -> Color? { return (m as? MeshStandardMaterial)?.color ?? (m as? MeshBasicMaterial)?.color }
        func mhNC(_ m: Material) -> String {
            let col = colorOf(m)!, c = col.getHex(); col.setHex(0xffffff); let v = m.vertexColors; m.vertexColors = true
            defer { col.setHex(c); m.vertexColors = v }
            return "NC|" + smMh(m)
        }
        var B: [String: [Mesh]] = [:], order: [String] = []
        for o in ms {
            let g = o.geometry, m = o.material, bake = canBake(m)
            let at = g.attributes.keys.filter { !bake || $0 != "color" }.sorted().joined(separator: ",")
            let k = (bake ? mhNC(m) : smMh(m)) + "|" + at + "|" + (g.index != nil ? "1" : "0") + "|" + jb(o.receiveShadow) + "|" + String(o.renderOrder) + "|" + jb(o.frustumCulled)
            if B[k] == nil { order.append(k) }; B[k, default: []].append(o)
        }
        var made: [Mesh] = [], used: [Mesh] = [], cast: [Mesh] = []
        for k0 in order {
            let L = B[k0]!; if L.count < 2 { continue }
            let bake = k0.hasPrefix("NC|") && L.contains { $0.material !== L[0].material || $0.geometry.attributes["color"] != nil }
            let parts = L.map { o -> BufferGeometry in
                let g = rel(o)
                if bake {
                    let n = g.attributes["position"]!.count, c = colorOf(o.material)!, ca = o.material.vertexColors ? g.attributes["color"] : nil; var arr = [Float](repeating: 0, count: n * 3)
                    for i in 0..<n { let r = ca?.getX(i) ?? 1, gg = ca?.getY(i) ?? 1, b = ca?.getZ(i) ?? 1; arr[i * 3] = Float(r * c.r); arr[i * 3 + 1] = Float(gg * c.g); arr[i * 3 + 2] = Float(b * c.b) }
                    g.setAttribute("color", BufferAttribute(arr, 3))
                }
                return g
            }
            guard let g = smCat(parts) else { continue }; parts.forEach { $0.dispose() }; let o0 = L[0]
            var mat = o0.material
            if bake { mat = o0.material.clone(); if let s = mat as? MeshStandardMaterial { s.color.setHex(0xffffff) } else if let s = mat as? MeshBasicMaterial { s.color.setHex(0xffffff) }; mat.vertexColors = true; if PM.mats == nil { PM.mats = [] }; PM.mats!.append(mat) }
            let m = Mesh(g, mat); m.castShadow = o0.castShadow && !okShadow(o0.material); m.receiveShadow = o0.receiveShadow; m.renderOrder = o0.renderOrder; m.frustumCulled = o0.frustumCulled; m.userData["noMerge"] = 1; m.name = "merged"; m.raycastOff = true
            R0.add(m); made.append(m)
            for o in L { o.layers.mask = 0; o.layers.enable(31); used.append(o) }
        }
        // 그림자: 합친 부품 + 혼자 남은 부품까지, 그림자 면 방향별 한 덩어리
        var SB: [Int: [Mesh]] = [:], sbOrder: [Int] = []
        for o in ms { if !o.castShadow || !okShadow(o.material) { continue }; let sd = o.material.side; if SB[sd] == nil { sbOrder.append(sd) }; SB[sd, default: []].append(o) }
        for sd in sbOrder {
            let L = SB[sd]!; if L.isEmpty { continue }
            let parts = L.map { o -> BufferGeometry in
                let g = BufferGeometry(); g.setAttribute("position", o.geometry.attributes["position"]!); if let ix = o.geometry.index { g.setIndex(ix) }
                let c = g.clone(); T4.multiplyMatrices(IV, o.matrixWorld); c.applyMatrix4(T4); return c
            }
            let allIdx = parts.allSatisfy { $0.index != nil }; let pp = allIdx ? parts : parts.map { $0.index != nil ? $0.toNonIndexed() : $0 }
            guard let g = smCat(pp) else { continue }
            let m = Mesh(g, shMat(sd)); m.castShadow = true; m.receiveShadow = false; m.frustumCulled = false; m.userData["noMerge"] = 1; m.name = "mergedShadow"; m.raycastOff = true; m.renderOrder = -1000000
            R0.add(m); made.append(m)
            for o in L { o.castShadow = false; cast.append(o) }
        }
        if made.isEmpty { return }
        var seen = Set<Int>(), all: [Mesh] = []; for o in used + cast { if seen.insert(o.id).inserted { all.append(o) } }
        let N = nodes(all), U = uniqM(all)
        PM.r = MergerRec(made: made, used: used, cast: cast, N: N, a: nsnap(N), U: U, f: mfp(U)); PERF_MERGE.saved += used.count + cast.count - made.count
        _ = nameDbg
    }
    func undo() {
        guard let r = PM.r else { return }; PM.undos += 1
        for m in r.made { m.parent?.removeRaw(m); m.geometry.dispose() }
        for o in r.used { o.layers.set(0) }; for o in r.cast { o.castShadow = true }
        PERF_MERGE.saved -= r.used.count + r.cast.count - r.made.count; PM.r = nil
        if let ms = PM.mats { ms.forEach { $0.dispose() }; PM.mats = nil }
        PM.snap = nil; PM.next = performanceNow() + 3000
    }
    func check() {
        guard let r = PM.r else { return }
        guard let R0 = getRoot(), R0 === PM.root, r.made[0].parent === R0 else { undo(); return }
        if let mc = mdiff(r.U, r.f) { for o in r.used + r.cast { if mc.contains(ObjectIdentifier(o.material)) { BAD.insert(o.id) } }; undo(); PM.tries += 1; return }
        let bad = ndiff(r.N, r.a)
        if !bad.isEmpty {
            var S2 = Set<Int>()
            for q in bad {
                let b = (r.N.firstIndex { $0 === q } ?? -1) * 11
                if r.a[b] != q.position.x || r.a[b + 1] != q.position.y || r.a[b + 2] != q.position.z || r.a[b + 3] != q.quaternion.x || r.a[b + 4] != q.quaternion.y || r.a[b + 5] != q.quaternion.z || r.a[b + 6] != q.quaternion.w || r.a[b + 7] != q.scale.x || r.a[b + 8] != q.scale.y || r.a[b + 9] != q.scale.z { S2.insert(q.id) }
            }
            let now = performanceNow()
            for q in bad where !S2.contains(q.id) { var t = (VT[q.id] ?? []).filter { now - $0 < 10000 }; t.append(now); VT[q.id] = t; if t.count >= 3 { S2.insert(q.id) } }
            for o in r.used + r.cast { var q: Object3D? = o; while let x = q, x !== PM.root { if S2.contains(x.id) { BAD.insert(o.id); break }; q = x.parent } }
            undo(); if !S2.isEmpty { PM.tries += 1 }
        }
    }
    func scan() {
        let R0 = getRoot()
        if !PERF_MERGE.on || PM.r != nil || PM.tries > 12 || R0 == nil || !vis(R0!) || performanceNow() < PM.next { return }
        let R = R0!
        if PM.snap == nil {
            PM.root = R; let ms = collect(); if ms.count < 8 { return }
            let N = nodes(ms), U = uniqM(ms); PM.snap = (ms, N, nsnap(N), U, mfp(U), R); return
        }
        let sn = PM.snap!; PM.snap = nil; if sn.R0 !== R { return }
        let mc = mdiff(sn.U, sn.f); if let mc = mc { for o in sn.ms { if mc.contains(ObjectIdentifier(o.material)) { BAD.insert(o.id) } } }
        let bad = Set(ndiff(sn.N, sn.a).map { $0.id })
        let good = sn.ms.filter { o in
            if o.parent == nil || !vis(o) || BAD.contains(o.id) { return false }
            var q: Object3D? = o; while let x = q, x !== R { if bad.contains(x.id) { return false }; q = x.parent }
            return true
        }
        if good.count >= 8 { PM.root = R; merge(good) }
    }
    setInterval({ scan() }, 1500)
    return check
}

func smMergeInit() {
    setInterval({ watch() }, 250)
    setInterval({ if P != nil { scan() } }, 3000)
    Raycaster.enable31 = true
    let checks: [() -> Void] = [
        Merger(PERF_MERGE.plane, { P }, { q in q === ckG() || (CABV != nil && CABV!.G === q) }),
        Merger(PERF_MERGE.cockpit, ckG, nil)]
    var bz = false
    R.wrapRender { _r in { sc, cam in
        if !bz && sc === S && cam === C {
            bz = true
            for c in checks { c() }
            PERF_INST.tick(cam); PERF_LIGHT?.tick(cam)
            bz = false
        }
        _r(sc, cam)
    } }
}
