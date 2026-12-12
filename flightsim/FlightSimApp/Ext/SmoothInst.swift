// ext/99d-smooth.js 변환 (3/4): 6) 화면 밖 인스턴스 빼기, 7) 먼 지형 8칸 단계(?terrlod8), 8) ?fps 표시, 9) ?fps 진단 버튼
/* ===== 6) 화면 밖 인스턴스 빼기: 컬링이 꺼진 큰 인스턴스 묶음(마을 나무·도시 건물 등)
 - 500m 칸으로 나눠, 카메라 시야나 그 수면 반사 시야(거울)에 걸리는 칸의 인스턴스만 앞으로 모아 그림. 안 보이는 것만 빠지므로 화면은 동일.
 - 그림자를 드리우는 묶음, 매 프레임 바뀌는 묶음, 다른 코드가 나중에 고치는 묶음은 건드리지 않음(고치면 즉시 원래대로). */
import Foundation
#if canImport(Metal)
import Metal
#endif

final class InstCell { var ix: [Int] = [], b = Box3(Vector3(1e9, 1e9, 1e9), Vector3(-1e9, -1e9, -1e9)) }
final class InstIt {
    let o: InstancedMesh, n: Int, om: [Float], oc: [Float]?, cl: [InstCell], rmax: Double
    var vis: [UInt8], ver = -1, cver = -1, off = false
    init(o: InstancedMesh, n: Int, om: [Float], oc: [Float]?, cl: [InstCell], rmax: Double) { self.o = o; self.n = n; self.om = om; self.oc = oc; self.cl = cl; self.rmax = rmax; vis = [UInt8](repeating: 2, count: cl.count) }
}
final class InstT {
    var list: [InstIt] = []
    var on = !rxT("[?&]noinst", Query.search)
    var tick: (Camera) -> Void = { _ in }
}
let PERF_INST = InstT()

func smInstInit() {
    let IN = PERF_INST; var SEEN = Set<Int>(); var pend: [Int: [Int]] = [:]
    let FR = Frustum(), M4 = Matrix4(), BX = Box3(), CSZ = 500.0
    func cand(_ o: Object3D) -> InstancedMesh? {
        guard let im = o as? InstancedMesh, im.parent === S, !im.frustumCulled, !im.castShadow, im.count >= 200, im.instanceMatrix.usage != .dynamic, !SEEN.contains(im.id), !im.name.hasPrefix("treeNear") else { return nil }
        return im
    }
    func adopt(_ o: InstancedMesh) {
        SEEN.insert(o.id); let n = o.count, g = o.geometry; if g.boundingSphere == nil { g.computeBoundingSphere() }
        let r0 = g.boundingSphere!.radius, c0 = g.boundingSphere!.center, A = o.instanceMatrix.array
        let om = Array(A[0..<(n * 16)]), oc: [Float]? = o.instanceColor != nil ? Array(o.instanceColor!.array[0..<(n * 3)]) : nil
        var cells: [String: InstCell] = [:], corder: [String] = []; var rmax = 0.0
        for k in 0..<n {
            let e = k * 16, a0 = Double(A[e]), a1 = Double(A[e + 1]), a2 = Double(A[e + 2]), a4 = Double(A[e + 4]), a5 = Double(A[e + 5]), a6 = Double(A[e + 6]), a8 = Double(A[e + 8]), a9 = Double(A[e + 9]), a10 = Double(A[e + 10])
            let sx = hypot(a0, a1, a2), sy = hypot(a4, a5, a6), sz = hypot(a8, a9, a10), sc = Swift.max(sx, sy, sz), r = r0 * sc + 1
            let x = Double(A[e + 12]) + c0.x * sx, y = Double(A[e + 13]) + c0.y * sy, z = Double(A[e + 14]) + c0.z * sz
            let key = jsNumberString((x / CSZ).rounded(.down)) + "," + jsNumberString((z / CSZ).rounded(.down))
            var c = cells[key]; if c == nil { c = InstCell(); cells[key] = c; corder.append(key) }
            if r > rmax { rmax = r }; c!.ix.append(k)
            c!.b.min.x = Swift.min(c!.b.min.x, x - r); c!.b.min.y = Swift.min(c!.b.min.y, y - r); c!.b.min.z = Swift.min(c!.b.min.z, z - r)
            c!.b.max.x = Swift.max(c!.b.max.x, x + r); c!.b.max.y = Swift.max(c!.b.max.y, y + r); c!.b.max.z = Swift.max(c!.b.max.z, z + r)
        }
        let cl = corder.map { cells[$0]! }; for c in cl { c.b.applyMatrix4(o.matrixWorld) }
        IN.list.append(InstIt(o: o, n: n, om: om, oc: oc, cl: cl, rmax: rmax))
    }
    func release(_ it: InstIt) {
        let o = it.o
        if it.off { o.layers.set(0); it.off = false }
        o.instanceMatrix.array.replaceSubrange(0..<it.om.count, with: it.om)
        if let oc = it.oc, let ic = o.instanceColor { ic.array.replaceSubrange(0..<oc.count, with: oc) }
        o.count = it.n; o.instanceMatrix.needsUpdate = true; if let ic = o.instanceColor { ic.needsUpdate = true }
        if let i = IN.list.firstIndex(where: { $0 === it }) { IN.list.remove(at: i) }
    }
    IN.tick = { cam in
        if IN.list.isEmpty { return }
        cam.updateMatrixWorld(); M4.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse); FR.setFromProjectionMatrix(M4)
        for it in IN.list {
            let o = it.o
            if o.parent == nil { if let i = IN.list.firstIndex(where: { $0 === it }) { IN.list.remove(at: i) }; continue }
            if it.ver >= 0 && (o.instanceMatrix.version != it.ver || (o.instanceColor != nil && o.instanceColor!.version != it.cver)) { release(it); continue }
            var ch = false
            for i in 0..<it.cl.count {
                let b = it.cl[i].b; BX.min.set(b.min.x, -b.max.y, b.min.z); BX.max.set(b.max.x, -b.min.y, b.max.z)
                let v: UInt8 = FR.intersectsBox(b) || FR.intersectsBox(BX) ? 1 : 0; if v != it.vis[i] { it.vis[i] = v; ch = true }
            }
            if !ch { continue }
            let Cc = o.instanceColor != nil && it.oc != nil
            var w = 0
            for i in 0..<it.cl.count {
                if it.vis[i] == 0 { continue }
                for k in it.cl[i].ix {
                    o.instanceMatrix.array.replaceSubrange((w * 16)..<(w * 16 + 16), with: it.om[(k * 16)..<(k * 16 + 16)])
                    if Cc { o.instanceColor!.array.replaceSubrange((w * 3)..<(w * 3 + 3), with: it.oc![(k * 3)..<(k * 3 + 3)]) }
                    w += 1
                }
            }
            o.count = w
            if w == 0 { if !it.off { o.layers.mask = 0; o.layers.enable(31); it.off = true } } else if it.off { o.layers.set(0); it.off = false }
            o.instanceMatrix.needsUpdate = true; if Cc { o.instanceColor!.needsUpdate = true }
            it.ver = o.instanceMatrix.version; it.cver = o.instanceColor != nil ? o.instanceColor!.version : -1
        }
    }
    // 다른 카메라(반사 제외)가 장면을 그리면 그 순간은 전체를 그림
    R.wrapRender { _r in { sc, cam in
        if sc === S && cam !== C && WINREFL == 0 && !IN.list.isEmpty { for it in IN.list { release(it) } }
        _r(sc, cam)
    } }
    setInterval({
        if !IN.on || S == nil { return }
        for o in S.children {
            guard let im = cand(o) else { continue }
            let v = [im.instanceMatrix.version, im.instanceColor != nil ? im.instanceColor!.version : -1, im.count]
            guard let p = pend[im.id] else { pend[im.id] = v; continue }
            pend[im.id] = nil; if p[0] != v[0] || p[1] != v[1] || p[2] != v[2] { continue }
            adopt(im)
        }
    }, 2000)
}

/* ===== 7) 먼 지형 한 단계 더 단순화: 기존 3단계(1·2·4칸) 뒤에 8칸 단계 추가, 단계 거리도 조금 당김 =====
 - 정점·색·법선은 그대로, 먼 덩어리의 삼각형만 줄임. 이웃 틈은 기존 치마(skirt)가 가림. ?noterrlod8 로 끔 */
func smTerrLod8Init() {
    if !rxT("[?&]terrlod8", Query.search) { return }   // 기본 꺼짐(먼 지형 디테일 유지). ?terrlod8 로만 켬
    let MOB = matchMedia("(pointer:coarse)"); var I8: IndexBuffer? = nil, ready = false; var fr = 0
    func mk(_ n: Int, _ k: Int) -> IndexBuffer {
        var a: [UInt32] = []; var j = 0
        while j < n { var i = 0; while i < n { let A = j * (n + 1) + i, B = A + k, C2 = A + k * (n + 1), D = C2 + k; for v in [A, C2, B, B, C2, D] { a.append(UInt32(v)) }; i += k }; j += k }
        return IndexBuffer(a)
    }
    func initF() -> Bool {
        guard let TL = TERR_LOD, !TL.off, CS.truncatingRemainder(dividingBy: 8) == 0 else { return false }
        I8 = mk(Int(CS), 8); TL.d1 = MOB ? 3000 : 3500; TL.d2 = MOB ? 6000 : 7000; TL.d3 = MOB ? 9000 : 11000; ready = true; return true
    }
    func loop() {
        if !ready { _ = initF() }
        if ready { fr += 1; if (fr & 3) == 1, let TL = TERR_LOD {
            let cp = C.position
            for m in TL.list {
                let x0 = m.position.x, z0 = m.position.z, dx = Swift.max(x0 - cp.x, 0, cp.x - (x0 + CH)), dz = Swift.max(z0 - cp.z, 0, cp.z - (z0 + CH)), d = hypot(dx, dz, Swift.max(0, cp.y - 600) * 0.5)
                if (m.userData["lv"] as? Int) == 2 {
                    if m.geometry.index !== I8 { m.userData["i4"] = m.geometry.index }
                    if d > TL.d3 + 250 && m.geometry.index !== I8 { m.geometry.setIndex(I8!) }
                    else if d < TL.d3 && m.geometry.index === I8, let i4 = m.userData["i4"] as? IndexBuffer { m.geometry.setIndex(i4) }
                }
            }
        } }
        requestAnimationFrame { loop() }
    }
    loop()
}

/* ===== 8) ?fps : 개발자용 성능 표시 (FPS·프레임 시간·그리기 호출·삼각형·해상도 등) ===== */
func smFpsInit() {
    if !rxT("[?&]fps", Query.search) { return }
    let d = document.createElement("div"); d.id = "fpsDev"; d.style.cssText = "position:fixed;left:6px;top:calc(env(safe-area-inset-top,0px) + 54px);z-index:99999;font:11px/1.35 ui-monospace,Menlo,monospace;color:#d7ffd9;background:rgba(0,0,0,.72);padding:6px 8px;border-radius:6px;pointer-events:none;white-space:pre;min-width:170px"
    document.body.appendChild(d); R.info.autoReset = false
    var fr = 0.0, t0 = performanceNow(), last = t0, mx = 0.0, ft: [Double] = [], calls = 0.0, tris = 0.0, rn = 0.0
    R.wrapRender { _r in { s, c in rn += 1; _r(s, c) } }
    func loop() {
        let now = performanceNow(); let dt = now - last; last = now
        if dt > 0 { ft.append(dt); if dt > mx { mx = dt } }
        let I = R.info.render; calls += Double(I.calls); tris += Double(I.triangles); fr += 1; R.info.reset()
        if now - t0 >= 500 {
            let fps = fr * 1000 / (now - t0), avg = (now - t0) / Swift.max(1, fr), sorted = ft.sorted(), p95i = Int((Double(sorted.count) * 0.95).rounded(.down)), p95 = p95i < sorted.count ? sorted[p95i] : avg
            let sz = Vector2(); _ = R.getDrawingBufferSize(sz); let mem = "-"
            let col = fps >= 55 ? "#7dff8a" : fps >= 40 ? "#ffd84d" : "#ff6b6b"
            var s = "<b style=\"color:" + col + ";font-size:15px\">" + toFixed(fps, 0) + " FPS</b>\n"
            s += "프레임 " + toFixed(avg, 1) + "ms  최대 " + toFixed(mx, 0) + "ms  p95 " + toFixed(p95, 0) + "\n"
            s += "그리기 " + String(Int(jsRound(calls / fr))) + "  삼각형 " + toFixed(tris / fr / 1e6, 2) + "M\n"
            s += "렌더 호출 " + toFixed(rn / fr, 1) + "  해상도 " + String(Int(sz.x)) + "x" + String(Int(sz.y)) + " @" + toFixed(R.getPixelRatio(), 2) + (DYNRES != nil ? " (자동 " + String(Int(jsRound(DYNRES!.K[DYNRES!.lv] * 100))) + "%)" : "") + "\n"
            s += "텍스처 " + String(R.info.memory.textures) + "  지오메트리 " + String(R.info.memory.geometries) + "  JS " + mem + "\n"
            s += "합침 " + String(PERF_MERGE.saved) + "  화면밖 묶음 " + String(PERF_INST.list.count) + "  지형LOD " + (TERR_LOD != nil && TERR_LOD!.lv.count > 0 ? TERR_LOD!.lv.map { String($0) }.joined(separator: "/") : "-")
            d.innerHTML = s
            t0 = now; fr = 0; ft = []; mx = 0; calls = 0; tris = 0; rn = 0
        }
        requestAnimationFrame { loop() }
    }
    loop()
}

/* ===== 9) ?fps 진단 버튼: 항목을 하나씩 꺼서 FPS 변화로 병목 찾기 + GPU 이름 표시 ===== */
func smFpsDiagInit() {
    if !rxT("[?&]fps", Query.search) { return }
    var gpu = "?"
    #if canImport(Metal)
    if let dev = MTLCreateSystemDefaultDevice() { gpu = dev.name }
    #endif
    let box = document.createElement("div"); box.style.cssText = "position:fixed;left:6px;top:calc(env(safe-area-inset-top,0px) + 150px);z-index:99999;font:11px ui-monospace,Menlo,monospace;color:#cfe;background:rgba(0,0,0,.72);padding:5px 6px;border-radius:6px;max-width:260px"
    box.innerHTML = "<div style=\"margin-bottom:4px;word-break:break-all\">GPU: " + gpu.replacingOccurrences(of: "<", with: "") + "</div>"; document.body.appendChild(box)
    func ocean() -> Object3D? { var o: Object3D? = nil; if let w = WATER, let wm = w.mat { S.traverse { x in if o == nil, let me = x as? Mesh, me.material === wm { o = x } } }; return o }
    func skyL() -> [Object3D] { return S.children.filter { o in guard let me = o as? Mesh, me.material is ShaderMaterial else { return false }; return !(WATER != nil && me.material === WATER!.mat) } }
    func terr() -> [Object3D] { return tMat != nil ? S.children.filter { ($0 as? Mesh)?.material === tMat } : [] }
    func inst() -> [Object3D] { return S.children.filter { $0 is InstancedMesh } }
    var OFF: [String: Bool] = [:]; var prS: Double? = nil
    let T: [(String, String, () -> [Object3D])] = [("ocean", "바다", { if let o = ocean() { return [o] }; return [] }), ("sky", "하늘", skyL), ("terr", "지형", terr), ("inst", "나무·건물", inst), ("plane", "기체", { P != nil ? [P] : [] })]
    @discardableResult func mk(_ lbl: String, _ fn: @escaping (El) -> Void) -> El {
        let b = document.createElement("button"); b.textContent = lbl
        b.style.cssText = "margin:2px;padding:3px 6px;font:11px ui-monospace,Menlo,monospace;background:#234;color:#cfe;border:1px solid #567;border-radius:4px;cursor:pointer"
        b.onclick = { _ in fn(b) }; box.appendChild(b); return b
    }
    func mark(_ b: El, _ off: Bool) { b.style["background"] = off ? "#722" : "#234"; b.style["textDecoration"] = off ? "line-through" : "" }
    for (k, l, get) in T {
        mk(l) { b in OFF[k] = !(OFF[k] ?? false); mark(b, OFF[k]!); if !OFF[k]! { for o in get() { o.visible = true } } }
    }
    mk("후처리") { b in if let p = POST { p.on = !p.on; mark(b, !p.on) } }
    mk("그림자") { b in sunL.castShadow = !sunL.castShadow; mark(b, !sunL.castShadow) }
    mk("반사") { b in if let w = WATER { w.refl = !w.refl; if !w.refl { w.U["useR"]?.value = 0.0 }; mark(b, !w.refl) } }
    mk("해상도½") { b in
        if prS == nil { prS = R.getPixelRatio(); if let dr = DYNRES { dr.on = false }; R.setPixelRatio(prS! * 0.5); mark(b, true) }
        else { R.setPixelRatio(prS!); prS = nil; if let dr = DYNRES { dr.on = true }; mark(b, false) }
    }
    var hudOn = false
    mk("HUD·계기") { b in
        hudOn = !hudOn; mark(b, hudOn)
        for id in ["hudc", "pfd", "cockpit", "thr", "L", "Rt"] { if let e = document.getElementById(id) { e.style["visibility"] = hudOn ? "hidden" : "" } }
    }
    func loop() { for (k, _, get) in T { if OFF[k] == true { for o in get() { o.visible = false } } }; requestAnimationFrame { loop() } }
    loop()
}
