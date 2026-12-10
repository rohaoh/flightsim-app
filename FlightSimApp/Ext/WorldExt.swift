// ext/96-worldext.js 변환
/* ===== 끝없는 세계: 지도 밖 바다 너머로 시드 기반 섬·대륙이 계속 이어짐 =====
 - 기존 지도(TOX/TOZ/TW/TH) 안쪽은 그대로. 지도 경계에서 2.5km 까지는 깊어지는 바다,
   그 너머는 시드(SEED)로 정해지는 큰 잡음으로 섬·대륙(해변·평야·숲·산맥·설산)이 무한히 생김. 같은 시드면 같은 세계.
 - terrain() 을 감싸 지도 밖 높이를 돌려주므로 충돌·고도계·그림자·나무 배치가 모두 그대로 동작.
 - 카메라 주변 2km 덩어리를 거리순으로 하나씩 만듦(기존 buildTerrainChunk / buildTreeChunk 그대로 사용 → 같은 질감·LOD·나무 임포스터).
 - 바다: 지도 밖 수심 텍스처를 카메라 주변 24km 로 다시 구워 섬 둘레에 얕은 물·해안 거품이 생김.
 ?noworld 로 끄기. */
import Foundation

/// window.WEXT
final class WextT {
    var built = Set<String>(), n = 0, freed = 0
    var outer: (Double, Double) -> Double = { _, _ in 0 }
    var sweep: () -> Void = {}
}
var WEXT: WextT? = nil

func ext96_initWorldExt() {
    if rxT("[?&]noworld", Query.search) { return }
    let MOB = matchMedia("(pointer:coarse)")
    let BX0 = 500 - 13700 * MAPSZ, BX1 = 500 + 13700 * MAPSZ, BZ0 = -5750 - 14700 * MAPSZ, BZ1 = -5750 + 14700 * MAPSZ
    let s1 = jsMod(SEED, 997) * 0.731 + 13.1, s2 = jsMod(SEED, 991) * 0.517 + 71.7, s3 = jsMod(SEED, 983) * 0.293 + 5.3
    func edgeD(_ x: Double, _ z: Double) -> Double { let a = Swift.max(0, BX0 - x, x - BX1), b = Swift.max(0, BZ0 - z, z - BZ1); return hypot(a, b, 0) }
    func outer(_ x: Double, _ z: Double, _ ed: Double) -> Double {
        let mk = cl((ed - 2500) / 3500, 0, 1), m = mk * mk * (3 - 2 * mk), deep = -6 - Swift.min(220, ed * 0.035)
        if m <= 0 { return deep }
        let v = nz(x * 0.00007 + s1, z * 0.00007 + s2) * 0.58 + nz(x * 0.00027 + s2, z * 0.00027 + s3) * 0.3 + nz(x * 0.0011 + s3, z * 0.0011 + s1) * 0.12
        let t = (v - 0.56) / 0.07 * m - (1 - m) * 3
        if t <= 0 { return Swift.max(deep, -1.5 + t * 55) }
        let tt = Swift.min(t, 4), r = 1 - abs(nz(x * 0.00055 + s3, z * 0.00055 + s1) * 2 - 1), mtn = pow(r, 3) * cl((t - 0.6) / 1.6, 0, 1) * 620 * nz(x * 0.00021 + s2, z * 0.00021 + s1)
        var h = 2.2 + tt * 14 + mtn
        if h > 6 { h += (nz(x * 0.004, z * 0.004) * 2 - 1) * Swift.min(30, h * 0.2) + (nz(x * 0.018, z * 0.018) - 0.5) * Swift.min(8, h * 0.08) }
        return h
    }
    let _terrain = terrainHook
    terrainHook = { x, z in let ed = edgeD(x, z); if ed <= 0 { return _terrain(x, z) }; return outer(x, z, ed) }
    let WX0 = WextT(); WEXT = WX0
    WX0.outer = { x, z in outer(x, z, edgeD(x, z)) }
    // 덩어리 스트리밍
    let R = MOB ? 6 : 8, MAXC = MOB ? 140 : 260
    func inside(_ ci: Int, _ cj: Int) -> Bool { return ci >= 0 && cj >= 0 && ci < CNX && cj < CNZ }
    func hasLand(_ ci: Int, _ cj: Int) -> Bool {
        let x0 = X0 + Double(ci) * CH, z0 = Z0 + Double(cj) * CH; var mx = -1e9
        for j in 0...6 { for i in 0...6 { let h = terrain(x0 + Double(i) * CH / 6, z0 + Double(j) * CH / 6); if h > mx { mx = h } } }
        return mx > -1.2
    }
    final class Job { var g: Gen, t: Gen, ph = 0; init(_ g: Gen, _ t: Gen) { self.g = g; self.t = t } }
    var job: Job? = nil; var scanT = 0.0
    var own: [String: [Object3D]] = [:]; var ownCount = 0; var lastS = 0.0
    func pick() -> (Int, Int, String)? {
        let cp = C.position, ci0 = Int(floor((cp.x - X0) / CH)), cj0 = Int(floor((cp.z - Z0) / CH)); var best: (Int, Int, String)? = nil; var bd = 1e18
        for dj in -R...R {
            for di in -R...R {
                let ci = ci0 + di, cj = cj0 + dj, k = String(ci) + "," + String(cj)
                if inside(ci, cj) || WX0.built.contains(k) { continue }
                let d = Double(di * di + dj * dj); if d > Double(R * R) || d >= bd { continue }
                best = (ci, cj, k); bd = d
            }
        }
        return best
    }
    func tick() {
        if C == nil { return }; let now = performanceNow()
        if job == nil {
            if now - scanT < 250 || ownCount >= MAXC { return }
            scanT = now; guard let p = pick() else { return }; WX0.built.insert(p.2)
            if !hasLand(p.0, p.1) { return }
            job = Job(buildTerrainChunk(p.0, p.1), buildTreeChunk(p.0, p.1)); WX0.n += 1
        }
        let t0 = performanceNow()
        while job != nil && performanceNow() - t0 < (MOB ? 4 : 7) {
            let it = job!.ph != 0 ? job!.t : job!.g, done = it.next()
            if done { if job!.ph != 0 { job = nil } else { job!.ph = 1 } }
        }
    }
    // 멀어진 덩어리 정리(메모리 상한 유지): 카메라에서 R+3 덩어리보다 먼 지도 밖 지형·나무를 해제
    func track() {
        for o in S.children {
            if o.userData["wx"] != nil || !(o is Mesh || o is Group) { continue }
            let p = o.position, ud = o.userData; var ci: Int, cj: Int
            if let c = ud["c"] as? [Double] { ci = Int(floor((c[0] - X0) / CH)); cj = Int(floor((c[1] - Z0) / CH)) }
            else if let me = o as? Mesh, me.material === tMat { ci = Int(jsRound((p.x - X0) / CH)); cj = Int(jsRound((p.z - Z0) / CH)) }
            else { o.userData["wx"] = NSNull(); continue }
            if inside(ci, cj) { o.userData["wx"] = NSNull(); continue }
            let k = String(ci) + "," + String(cj); o.userData["wx"] = k; own[k, default: []].append(o); ownCount = own.count
        }
    }
    func sweep() {
        let now = performanceNow(); if now - lastS < 3000 || job != nil { return }; lastS = now; track()
        let cp = C.position, ci0 = Int(floor((cp.x - X0) / CH)), cj0 = Int(floor((cp.z - Z0) / CH))
        for (k, list) in own {
            let ps = k.split(separator: ",").map { Int($0)! }, ci = ps[0], cj = ps[1]
            if Swift.max(abs(ci - ci0), abs(cj - cj0)) <= R + 3 { continue }
            for o in list {
                S.remove(o)
                o.traverse { m in if let me = m as? Mesh, me.geometry.userData["shared"] == nil, me.material === tMat { me.geometry.dispose() } }
                if let im = o as? InstancedMesh, let i = TREEM.firstIndex(where: { $0 === im }) { TREEM.remove(at: i) }
                if let tl = TERR_LOD, let me = o as? Mesh, let i = tl.list.firstIndex(where: { $0 === me }) { tl.list.remove(at: i) }
            }
            own[k] = nil; ownCount = own.count; WX0.built.remove(k); WX0.freed += 1
        }
    }
    WX0.sweep = { lastS = 0; sweep() }
    func loop() {
        if inMenu == 0 { tick(); sweep() }
        requestAnimationFrame { loop() }
    }
    requestAnimationFrame { loop() }
    // 지도 밖 수심 텍스처(카메라 주변)
    let DN = MOB ? 160 : 256, SPAN = 24000.0
    var dd = [UInt8](repeating: 0, count: DN * DN * 4); let DT = DataTexture(dd, DN, DN, RGBAFormat); DT.minFilter = LinearFilter; DT.magFilter = LinearFilter
    var dcx = 1e9, dcz = 1e9
    func depthBake() {
        guard let W = WATER, !W.U.isEmpty, C != nil else { return }; let cp = C.position
        if hypot(cp.x - dcx, cp.z - dcz, 0) < 5000 { return }
        if edgeD(cp.x, cp.z) <= 0 && edgeD(cp.x + SPAN / 2 * jsSign(cp.x - 500), cp.z) <= 0 && edgeD(cp.x, cp.z + SPAN / 2 * jsSign(cp.z + 5750)) <= 0 { return }
        dcx = jsRound(cp.x / 1000) * 1000; dcz = jsRound(cp.z / 1000) * 1000
        let x0 = dcx - SPAN / 2, z0 = dcz - SPAN / 2, st2 = SPAN / Double(DN), DM = W.DMAX != 0 ? W.DMAX : 250
        for j in 0..<DN {
            for i in 0..<DN {
                let x = x0 + (Double(i) + 0.5) * st2, z = z0 + (Double(j) + 0.5) * st2, ed = edgeD(x, z), k = (j * DN + i) * 4
                let h = ed > 0 ? outer(x, z, ed) : -60, dep = Swift.max(0, -h)
                dd[k] = UInt8(jsRound(Swift.min(1, dep / DM).squareRoot() * 255)); dd[k + 1] = UInt8(jsRound(Swift.min(1, dep / 9) * 255)); dd[k + 3] = 255
            }
        }
        DT.rawBytes = dd; DT.needsUpdate = true
        W.U["dm3"]!.value = DT; W.U["bx3"]!.vec4!.set(x0, z0, SPAN, SPAN)
    }
    setInterval({ depthBake() }, 1500)
    print("[world] 지도 밖 섬 생성 ON (seed " + jsNumberString(SEED) + ")")
}
