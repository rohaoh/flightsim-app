// js/ext/10-drawbatch.js: 성능: 정적 메시 자동 배칭 (디테일·화질 유지, 드로우 콜만 감소)
// - 씬 최상위에 흩어진 "움직이지 않는" 불투명 메시를 같은 재질·같은 셀(400m)끼리 하나로 합친다.
// - 지오메트리/재질/텍스처는 그대로 -> 화면 결과 동일.
// - 안전장치: 원본이 visible/material/geometry 변경, 이동, remove/add 되면 해당 배치를 즉시 해제(원래 메시 복원).
// - ?nobatch 쿼리나 UserDefaults sim_nobatch=1 로 끌 수 있음.
import Foundation

let PB_CELL = 400.0, PB_MAXV = 4000, PB_MAXB = 180000, PB_STABLE = 6000.0
final class PBBatch {
    var mesh: Mesh, list: [Object3D], snaps: [[Double]], dead = false, vc: [[Double]]? = nil, inst = false, cm = false, src: Material? = nil
    init(mesh: Mesh, list: [Object3D], snaps: [[Double]]) { self.mesh = mesh; self.list = list; self.snaps = snaps }
}
struct PBSeen { var t: Double, s: [Double], m: Material, g: BufferGeometry }
struct PBStat { var merged = 0, batches = 0, unbatched = 0, inst = 0, instObj = 0 }
final class PBT {
    var batches: [PBBatch] = []
    var mem: [Int: PBBatch] = [:]               // 객체 id -> 배치 (원본: WeakMap)
    var byParent: [Int: [Object3D]] = [:]
    var seen: [Int: PBSeen] = [:]
    var stat = PBStat()
    var off: Bool
    var debug = false, noInst = false, menuOk = false
    init() { off = rxT("[?&]nobatch\\b", Query.search) || lsG("sim_nobatch") == "1" }
    func setOff(_ v: Bool) { off = v; lsS("sim_nobatch", v ? "1" : ""); if v { for b in batches { pbUnbatch(b, "off") } } }
    func mem2() -> [String: Any] { return ["geo": R.info.memory.geometries, "tex": R.info.memory.textures, "calls": R.info.render.calls, "merged": stat.merged, "batches": stat.batches, "unbatched": stat.unbatched] }
}
let PERF_BATCH = PBT()
private let VCOFF = rxT("[?&]novcbatch", Query.search)
private var VCM: [String: Material] = [:]
private let ICELL = 2000.0, IMIN = 6
private let _M4 = Matrix4(), _N3 = Matrix3(), _VV = Vector3(), _WP = Vector3()

func pbIsStaticParent(_ p: Object3D?) -> Bool {
    guard let p = p else { return false }
    if p === S { return true }
    return (p.type == "Group" || p.type == "Object3D") && p.parent === S && p.visible && !jsB(p.userData["pbBatch"])
}
func pbOk(_ o: Object3D) -> Bool {
    guard let mo = o as? Mesh, !(o is InstancedMesh), pbIsStaticParent(o.parent), o.children.isEmpty, o.visible, o.frustumCulled else { return false }
    let g = mo.geometry
    if mo.isMaterialArray { return false }
    let m = mo.material
    if m.transparent || m.opacity < 1 || m.alphaTest > 0 || m is ShaderMaterial { return false }
    guard let pos = g.attributes["position"], pos.count <= PB_MAXV, g.attributes["tangent"] == nil else { return false }
    if !g.morphAttributes.isEmpty || mo.morphTargetInfluences != nil || o.renderOrder != 0 || o.onBeforeRender != nil || o.layers.mask != 1 || jsB(o.userData["noBatch"]) { return false }
    for (_, a) in g.attributes { if a is InstancedBufferAttribute { return false } }
    return true
}
func pbSn1(_ o: Object3D, _ a: inout [Double]) {
    let p = o.position, q = o.quaternion, s = o.scale
    a.append(contentsOf: [p.x, p.y, p.z, q.x, q.y, q.z, q.w, s.x, s.y, s.z, o.visible ? 1 : 0])
}
func pbSnap(_ o: Object3D) -> [Double] { var a: [Double] = []; pbSn1(o, &a); if let p = o.parent, p !== S { pbSn1(p, &a) }; return a }
func pbSame(_ o: Object3D, _ a: [Double]) -> Bool { let b = pbSnap(o); if b.count != a.count { return false }; for i in 0..<b.count where b[i] != a[i] { return false }; return true }
func pbAkey(_ g: BufferGeometry) -> String {
    return g.attributes.keys.sorted().map { k -> String in let a = g.attributes[k]!; return k + String(a.itemSize) + (a.normalized ? "n" : "") + "Float32Array" }.joined(separator: ",")
}
func pbMeshOf(_ o: Object3D) -> Mesh { return o as! Mesh }
/* --- 병합 --- */
func pbMerge(_ list: [Object3D], _ vc: Bool) -> BufferGeometry {
    var nv = 0, ni = 0
    for o in list { let g = pbMeshOf(o).geometry; nv += g.attributes["position"]!.count; ni += g.index != nil ? g.index!.count : g.attributes["position"]!.count }
    let g0 = pbMeshOf(list[0]).geometry, out = BufferGeometry(); var A: [String: [Float]] = [:]
    for (k, a) in g0.attributes { A[k] = [Float](repeating: 0, count: nv * a.itemSize) }
    var idx = [UInt32](repeating: 0, count: ni); var vo = 0, io = 0
    for o in list {
        let g = pbMeshOf(o).geometry, n = g.attributes["position"]!.count; o.updateWorldMatrix(true, false); _M4.copy(o.matrixWorld); _N3.getNormalMatrix(_M4)
        for k in Array(A.keys) {
            let a = g.attributes[k]!, sz = a.itemSize
            if k == "position" {
                for i in 0..<n { _VV.fromBufferAttribute(a, i).applyMatrix4(_M4); A[k]![(vo + i) * 3] = Float(_VV.x); A[k]![(vo + i) * 3 + 1] = Float(_VV.y); A[k]![(vo + i) * 3 + 2] = Float(_VV.z) }
            } else if k == "normal" {
                for i in 0..<n { _VV.fromBufferAttribute(a, i).applyMatrix3(_N3).normalize(); A[k]![(vo + i) * 3] = Float(_VV.x); A[k]![(vo + i) * 3 + 1] = Float(_VV.y); A[k]![(vo + i) * 3 + 2] = Float(_VV.z) }
            } else {
                let src = a.array; for i in 0..<(n * sz) { A[k]![vo * sz + i] = src[i] }
            }
        }
        if let gi = g.index { let s = gi.array; for i in 0..<s.count { idx[io + i] = s[i] + UInt32(vo) }; io += s.count }
        else { for i in 0..<n { idx[io + i] = UInt32(vo + i) }; io += n }
        vo += n
    }
    for (k, arr) in A { let a = g0.attributes[k]!; out.setAttribute(k, BufferAttribute(arr, a.itemSize, a.normalized)) }
    if vc {
        var ca = [Float](repeating: 0, count: nv * 3); var o2 = 0
        for o in list { let mo = pbMeshOf(o), n = mo.geometry.attributes["position"]!.count, c = matColor(mo.material)!; for i in 0..<n { ca[(o2 + i) * 3] = Float(c.r); ca[(o2 + i) * 3 + 1] = Float(c.g); ca[(o2 + i) * 3 + 2] = Float(c.b) }; o2 += n }
        out.setAttribute("color", BufferAttribute(ca, 3))
    }
    out.setIndex(IndexBuffer(idx)); out.computeBoundingSphere(); out.computeBoundingBox(); return out
}
/* 색만 다른 재질(건물마다 색이 달라 같은 재질이 거의 없음) → 색을 정점 색으로 구워 한 재질로 합침. 정점 색은 재질 색과 같은 식으로 곱해져 화면 동일.
 재질 값(색·발광·거칠기 등)이 나중에 바뀌면 watch() 가 배치를 해제한다. ?novcbatch 로 끔. */
func pbMsnap(_ m: Material) -> [Double] {
    let c = matColor(m), s = m as? MeshStandardMaterial
    return [c?.r ?? 0, c?.g ?? 0, c?.b ?? 0, s != nil ? Double(s!.emissive.getHex()) : 0, s?.emissiveIntensity ?? 0, s?.roughness ?? 0, s?.metalness ?? 0, m.opacity, s?.envMapIntensity ?? 0]
}
func pbMkey(_ m: Material) -> String { if let k = m.mkeyCache { return k }; let k = materialJsonKey(m); m.mkeyCache = k; return k }
func pbVcMat(_ m: Material) -> Material {
    let k = pbMkey(m); if let c = VCM[k] { return c }
    let c = m.clone(); (c as? HasColor)?.color.setRGB(1, 1, 1); c.vertexColors = true; c.needsUpdate = true; VCM[k] = c; return c
}
func pbInCity(_ m: Material) -> Bool { return cityM.contains(where: { $0 === m }) }
func pbVcOk(_ o: Object3D) -> Bool {
    let mo = pbMeshOf(o), m = mo.material, g = mo.geometry
    return !VCOFF && matColor(m) != nil && !m.vertexColors && g.attributes["color"] == nil && !(m is MeshBasicMaterial) && m.onBeforeCompile == nil && !pbInCity(m) && !jsB(m.userData["noBatch"]) && !jsB(o.userData["noVC"])
}
func pbRegister(_ b: PBBatch, _ list: [Object3D]) {
    for o in list {
        if let P0 = o.parent, let i = P0.children.firstIndex(where: { $0 === o }) { P0.children.remove(at: i) }  // parent 는 유지 (참조 코드 호환)
        PERF_BATCH.mem[o.id] = b
        if let P0 = o.parent { PERF_BATCH.byParent[P0.id, default: []].append(o) }
        o.trapFn = { [unowned b] _ in pbUnbatch(b, "set") }
    }
}
@discardableResult func pbMakeBatch(_ list: [Object3D], _ vc: Bool = false) -> PBBatch {
    let o0 = pbMeshOf(list[0]), geo = pbMerge(list, vc), m = Mesh(geo, vc ? pbVcMat(o0.material) : o0.material)
    m.castShadow = o0.castShadow; m.receiveShadow = o0.receiveShadow; m.matrixAutoUpdate = false; m.updateMatrix(); m.userData["pbBatch"] = 1; m.name = "PB"
    let b = PBBatch(mesh: m, list: list, snaps: list.map { pbSnap($0) }); if vc { b.vc = list.map { pbMsnap(pbMeshOf($0).material) } }
    S.add(m)
    pbRegister(b, list)
    /* 원본 GPU 버퍼 해제(OOM 완화) — 데이터는 남아 있어 해제 시 자동 재업로드 */
    var seenG: [ObjectIdentifier] = []; for o in list { let g = pbMeshOf(o).geometry; if !seenG.contains(ObjectIdentifier(g)) { seenG.append(ObjectIdentifier(g)); g.dispose() } }
    PERF_BATCH.batches.append(b); PERF_BATCH.stat.merged += list.count; PERF_BATCH.stat.batches += 1; return b
}
/* --- 같은 종류(같은 모양·같은 재질, 색만 다른 것 포함) 반복 구조물 → InstancedMesh --- */
func pbH(_ p: [Float]) -> Int32 {
    var x: Int32 = 0; let st = Swift.max(1, p.count / 64); var i = 0
    while i < p.count { let r = Int64(jsRound(Double(p[i]) * 1000)); x = Int32(truncatingIfNeeded: Int64(x &* 31) + r); i += st }
    return x
}
func pbHi(_ p: [UInt32]) -> Int32 {
    var x: Int32 = 0; let st = Swift.max(1, p.count / 64); var i = 0
    while i < p.count { x = Int32(truncatingIfNeeded: Int64(x &* 31) + Int64(p[i]) * 1000); i += st }
    return x
}
func pbGkey(_ g: BufferGeometry) -> String {
    if let k = g.gkeyCache { return k }
    if g.boundingBox == nil { g.computeBoundingBox() }; let b = g.boundingBox!
    let bb = [b.min.x, b.min.y, b.min.z, b.max.x, b.max.y, b.max.z].map { toFixed($0, 3) }.joined(separator: ",")
    let pos = g.attributes["position"]!, uv = g.attributes["uv"]
    let k = pbAkey(g) + "|" + String(pos.count) + "|" + String(g.index != nil ? g.index!.count : 0) + "|" + bb + "|" + String(pbH(pos.array)) + "|" + String(uv != nil ? pbH(uv!.array) : 0) + "|" + String(g.index != nil ? pbHi(g.index!.array) : 0)
    g.gkeyCache = k; return k
}
@discardableResult func pbMakeInst(_ list: [Object3D], _ cm: Bool) -> PBBatch {
    let o0 = pbMeshOf(list[0]), geo = o0.geometry.clone(), mat = cm ? o0.material.clone() : o0.material; if cm { (mat as? HasColor)?.color.setRGB(1, 1, 1) }
    let im = InstancedMesh(geo, mat, list.count)
    for (i, o) in list.enumerated() { o.updateWorldMatrix(true, false); im.setMatrixAt(i, o.matrixWorld); if cm { im.setColorAt(i, matColor(pbMeshOf(o).material)!) } }
    im.castShadow = o0.castShadow; im.receiveShadow = o0.receiveShadow; im.matrixAutoUpdate = false; im.computeBoundingSphere(); im.userData["pbBatch"] = 1; im.name = "PBI"
    let b = PBBatch(mesh: im, list: list, snaps: list.map { pbSnap($0) }); b.inst = true; b.cm = cm; b.src = o0.material; S.add(im)
    pbRegister(b, list)
    var seenG: [ObjectIdentifier] = []; for o in list { let g = pbMeshOf(o).geometry; if !seenG.contains(ObjectIdentifier(g)) { seenG.append(ObjectIdentifier(g)); g.dispose() } }
    PERF_BATCH.batches.append(b); PERF_BATCH.stat.merged += list.count; PERF_BATCH.stat.batches += 1; PERF_BATCH.stat.inst += 1; PERF_BATCH.stat.instObj += list.count; return b
}
// 색만 다른 재질: 원본 재질의 다른 값(야간 발광 등)을 따라가게
func pbSyncInst(_ b: PBBatch) {
    guard let m = b.mesh.material as? MeshStandardMaterial, let s = b.src as? MeshStandardMaterial else {
        if let s = b.src { b.mesh.material.opacity = s.opacity }; syncInstColors(b); return
    }
    m.emissive.copy(s.emissive); m.emissiveIntensity = s.emissiveIntensity; m.envMapIntensity = s.envMapIntensity; m.roughness = s.roughness; m.metalness = s.metalness; m.opacity = s.opacity
    syncInstColors(b)
}
private func syncInstColors(_ b: PBBatch) {
    guard let im = b.mesh as? InstancedMesh, let ic = im.instanceColor else { return }; var d = false
    for (i, o) in b.list.enumerated() {
        guard let c = matColor(pbMeshOf(o).material) else { continue }
        if ic.array[i * 3] != Float(c.r) || ic.array[i * 3 + 1] != Float(c.g) || ic.array[i * 3 + 2] != Float(c.b) { ic.array[i * 3] = Float(c.r); ic.array[i * 3 + 1] = Float(c.g); ic.array[i * 3 + 2] = Float(c.b); d = true }
    }
    if d { ic.needsUpdate = true }
}
func pbUnbatch(_ b: PBBatch, _ why: String) {
    if b.dead { return }; b.dead = true; PERF_BATCH.batches.removeAll { $0 === b }; S.removeRaw(b.mesh); b.mesh.geometry.dispose()
    for o in b.list {
        PERF_BATCH.mem[o.id] = nil; o.trapFn = nil
        if let P0 = o.parent {
            PERF_BATCH.byParent[P0.id]?.removeAll { $0 === o }
            if !P0.children.contains(where: { $0 === o }) { P0.children.append(o) }
        }
        PERF_BATCH.seen[o.id] = nil
    }
    PERF_BATCH.stat.unbatched += b.list.count; PERF_BATCH.stat.batches -= 1; PERF_BATCH.stat.merged -= b.list.count
    if PERF_BATCH.debug { print("[PERF] unbatch", b.list.count, why) }
}
func pbCellBig(_ o: Object3D) -> String { _ = o.getWorldPosition(_WP); return "B" + jsNumberString((_WP.x / (PB_CELL * 4)).rounded(.down)) + "," + jsNumberString((_WP.z / (PB_CELL * 4)).rounded(.down)) }
func pbCellOf(_ o: Object3D) -> String { _ = o.getWorldPosition(_WP); return jsNumberString((_WP.x / PB_CELL).rounded(.down)) + "," + jsNumberString((_WP.z / PB_CELL).rounded(.down)) }
func pbShadowBits(_ o: Object3D) -> String { return (o.castShadow ? "1" : "0") + (o.receiveShadow ? "1" : "0") }

/* --- 주기 작업: 안정 객체 수집 → 배치, 배치 원본 이동 감시 --- */
func pbBatchRuns(_ L: [Object3D], _ vc: Bool, _ made: inout Int) {
    if L.count < 3 { return }; var cur: [Object3D] = [], nv = 0
    for o in L {
        let n = pbMeshOf(o).geometry.attributes["position"]!.count
        if nv + n > PB_MAXB && !cur.isEmpty { if cur.count >= 3 { pbMakeBatch(cur, vc); made += 1 }; cur = []; nv = 0 }
        cur.append(o); nv += n
    }
    if cur.count >= 3 { pbMakeBatch(cur, vc); made += 1 }
}
func pbScan() {
    if PERF_BATCH.off { return }
    let now = performanceNow(); var G = OMap<String, [Object3D]>(), GI = OMap<String, [Object3D]>()
    var cand: [Object3D] = []
    for c in S.children { if c is Mesh { cand.append(c) } else if (c.type == "Group" || c.type == "Object3D") && c.visible { for d in c.children where d is Mesh { cand.append(d) } } }
    for o in cand {
        if !pbOk(o) { continue }; let mo = pbMeshOf(o)
        guard let s = PERF_BATCH.seen[o.id] else { PERF_BATCH.seen[o.id] = PBSeen(t: now, s: pbSnap(o), m: mo.material, g: mo.geometry); continue }
        if !pbSame(o, s.s) || s.m !== mo.material || s.g !== mo.geometry { PERF_BATCH.seen[o.id] = PBSeen(t: now, s: pbSnap(o), m: mo.material, g: mo.geometry); continue }
        if now - s.t < PB_STABLE { continue }
        if !PERF_BATCH.noInst {
            _ = o.getWorldPosition(_WP)
            let ik = pbGkey(mo.geometry) + "|" + pbShadowBits(o) + "|" + jsNumberString((_WP.x / ICELL).rounded(.down)) + "," + jsNumberString((_WP.z / ICELL).rounded(.down))
            var L = GI[ik] ?? []; L.append(o); GI[ik] = L
        }
        let k = mo.material.uuid + "|" + pbAkey(mo.geometry) + "|" + pbShadowBits(o) + (mo.geometry.index != nil ? "i" : "n") + "|" + pbCellOf(o)
        var L = G[k] ?? []; L.append(o); G[k] = L
    }
    // 같은 모양 그룹 → 재질 같음(원본 재질 공유) / 색만 다름(인스턴스 색) 으로 나눠 인스턴싱
    var made = 0; var used = Set<Int>()
    for L in GI.values {
        if L.count < IMIN { continue }; var byM = OMap<String, [Object3D]>()
        for o in L { let m = pbMeshOf(o).material, key = "u" + m.uuid; if byM.has(key) { byM[key]!.append(o); continue }; byM[key] = [o] }
        var rest: [Object3D] = []
        for (_, A) in byM.entries { if A.count >= IMIN { pbMakeInst(A, false); made += 1; for o in A { used.insert(o.id) } } else { rest.append(contentsOf: A) } }
        var byC = OMap<String, [Object3D]>()
        for o in rest { let m = pbMeshOf(o).material; if pbInCity(m) || matColor(m) == nil { continue }; let k = pbMkey(m); var A = byC[k] ?? []; A.append(o); byC[k] = A }
        for A in byC.values where A.count >= IMIN { pbMakeInst(A, true); made += 1; for o in A { used.insert(o.id) } }
    }
    for (k, L) in G.entries { let F = L.filter { !used.contains($0.id) }; if F.count != L.count { G[k] = F } }
    for L in G.values { pbBatchRuns(L, false, &made) }
    // 남은 것(같은 재질이 셀당 3개 미만) → 재질 값이 같고 색만 다른 것끼리 정점 색으로 합침
    if !VCOFF {
        var V = OMap<String, [Object3D]>()
        for L in G.values { for o in L {
            if used.contains(o.id) || PERF_BATCH.mem[o.id] != nil || !pbVcOk(o) { continue }; let mo = pbMeshOf(o)
            let k = pbMkey(mo.material) + "|" + pbAkey(mo.geometry) + "|" + pbShadowBits(o) + (mo.geometry.index != nil ? "i" : "n") + "|" + (mo.geometry.attributes["position"]!.count <= 100 ? pbCellBig(o) : pbCellOf(o))
            var A = V[k] ?? []; A.append(o); V[k] = A
        } }
        for L in V.values { pbBatchRuns(L, true, &made) }
    }
    if made != 0 && PERF_BATCH.debug { print("[PERF] batches +" + String(made), PERF_BATCH.stat) }
}
func pbWatch() {
    for b in PERF_BATCH.batches {
        if b.cm && !b.dead { pbSyncInst(b) }
        if let vc = b.vc, !b.dead {
            var ch = false; var i = 0
            while i < b.list.count && !ch { let a = pbMsnap(pbMeshOf(b.list[i]).material), z = vc[i]; for j in 0..<a.count where a[j] != z[j] { ch = true; break }; i += 1 }
            if ch { for o in b.list { o.userData["noVC"] = 1 }; pbUnbatch(b, "material"); continue }
        }
        for i in 0..<b.list.count where !pbSame(b.list[i], b.snaps[i]) { pbUnbatch(b, "moved"); break }
    }
}
func ext10_initDrawBatch() {
    /* --- 원본을 건드리는 API 훅 --- */
    Object3D.removeHook = { o in if let b = PERF_BATCH.mem[o.id] { pbUnbatch(b, "remove") } }
    Object3D.addHook = { o in if let b = PERF_BATCH.mem[o.id] { pbUnbatch(b, "re-add") } }
    Object3D.traverseExtra = { me in if let st = PERF_BATCH.byParent[me.id], !st.isEmpty { return st }; return [] }
    setInterval({ if inMenu != 0 && !PERF_BATCH.menuOk { return }; pbScan() }, 3000)
    setInterval({ pbWatch() }, 1000)
    print("[PERF] static batcher " + (PERF_BATCH.off ? "OFF" : "ON"))
}
