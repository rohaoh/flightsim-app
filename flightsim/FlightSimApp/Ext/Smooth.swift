// ext/99d-smooth.js 변환 (1/4): 부하 줄이기 — 캔버스 크기 가드, 자동 해상도(?dynres), 바다 반사 건너뛰기·작은 물체 생략
// 보이는 결과는 그대로. 나머지 절(4~10)은 SmoothMerge/SmoothInst/SmoothLight.swift.
import Foundation

/// window.__inRefl (반사 렌더 중 표시)
var WINREFL = 0
/// window.DYNRES
final class DynResT {
    var base = 1.0, lv = 0, K: [Double] = [1, 0.88, 0.77, 0.66], ema = 16.7, t = 0.0, want = 0, cool = 0.0, on = true
}
var DYNRES: DynResT? = nil
/// window.PERF
final class PerfSeenT { var seen: () -> Bool? = { nil }; var cells: () -> Int = { 0 } }
var PERF99 = PerfSeenT()   // window.PERF (99d) -- 코어 09 의 PERF 와 이름 충돌 -> PERF99
/// 99d 전체 공유 상태(원본은 즉시실행 함수 안 지역변수)
enum SM {
    static var oc: Mesh? = nil
    static var cells: [Double]? = nil
    static let FR = Frustum(), M4 = Matrix4(), SP = Sphere(), CS = 1000.0
    static var LST: [Mesh] = []
    static var lf = 0
    static var HID: [Object3D] = []
    static let WP = Vector3(), SZ = Vector2()
    static var LG: [Object3D]? = nil, NL: [Mesh] = [], LGi = 0
    static var tries = 0
}

func ext99d_initSmooth() {
    /* ---- 1) 캔버스 width/height 같은 값 재설정 건너뛰기 ---- */
    R.domElement.szGuard = true
    // 3D 렌더러 픽셀 비율도 같은 값이면 setSize 연쇄 호출 안 함
    R.wrapSetPixelRatio { sp in { v in if v == R.getPixelRatio() { return }; sp(v) } }
    /* ---- 1b) 자동 해상도: ?dynres 로만 켬(기본 꺼짐) ---- */
    if rxT("[?&]dynres", Query.search) {
        let DR = DynResT(); DR.base = R.getPixelRatio(); DYNRES = DR
        var mine = false
        R.wrapSetPixelRatio { sp in { v in var v = v; if !mine { DR.base = v; v = Swift.max(1, v * DR.K[DR.lv]) }; sp(v) } }
        func apply() { mine = true; R.setPixelRatio(Swift.max(Swift.min(1, DR.base), DR.base * DR.K[DR.lv])); mine = false }
        var last = performanceNow(), slow = 0.0, fast = 0.0
        func loop() {
            let now = performanceNow(); let dt = now - last; last = now
            if DR.on && dt > 0 && dt < 250 && now > DR.cool {
                DR.ema += (dt - DR.ema) * 0.08
                if DR.ema > 20 { slow += dt; fast = 0 } else if DR.ema < 14 { fast += dt; slow = 0 } else { slow = Swift.max(0, slow - dt); fast = Swift.max(0, fast - dt) }
                if slow > 1500 && DR.lv < DR.K.count - 1 && DR.base * DR.K[DR.lv] > 1.01 { DR.want = 1; slow = 0 }
                else if fast > 4000 && DR.lv > 0 { DR.want = -1; fast = 0 }
            }
            requestAnimationFrame { loop() }
        }
        loop()
        // 장면 그리기 직전에만 실제 변경
        let ck0 = ckRenderHook
        ckRenderHook = {
            if DR.want != 0 { DR.lv = Swift.max(0, Swift.min(DR.K.count - 1, DR.lv + DR.want)); DR.want = 0; apply(); DR.cool = performanceNow() + 1200; DR.ema = 16.7 }
            ck0()
        }
    }
    /* ---- 2·3) 바다 반사 ---- */
    func build() -> Bool {
        guard let W = WATER, let wm = W.mat else { return false }
        S.traverse { o in if SM.oc == nil, let me = o as? Mesh, me.material === wm { SM.oc = me } }
        guard let oc = SM.oc else { return false }
        guard let b = wm.uniforms["bx"]?.value as? Vector4 else { return false }
        let x0 = b.x, z0 = b.y, Wd = b.z, H = b.w, M = 16000.0, CS = SM.CS
        // 수심 텍스처 해상도로 물 칸 찾기(상자 밖은 전부 바다)
        let gx = Int(((Wd + 2 * M) / CS).rounded(.up)), gz = Int(((H + 2 * M) / CS).rounded(.up)); var g = [UInt8](repeating: 0, count: gx * gz); let st = Swift.min(Wd, H) / 700
        for j in 0..<gz { for i in 0..<gx {
            let ax = x0 - M + Double(i) * CS, az = z0 - M + Double(j) * CS
            if ax < x0 || az < z0 || ax + CS > x0 + Wd || az + CS > z0 + H { g[j * gx + i] = 1; continue }
            var w: UInt8 = 0; var z = az + st / 2
            while z < az + CS && w == 0 { var x = ax + st / 2; while x < ax + CS { if W.depthAt(x, z) > 0 { w = 1; break }; x += st }; z += st }
            g[j * gx + i] = w
        } }
        // 한 칸 넓혀(해안 거품·선형 보간 여유) 중심점 목록으로
        var L: [Double] = []
        for j in 0..<gz { for i in 0..<gx {
            var w = false
            var dj = -1; while dj <= 1 && !w { for di in -1...1 { let a = i + di, c = j + dj; if a >= 0 && c >= 0 && a < gx && c < gz && g[c * gx + a] != 0 { w = true; break } }; dj += 1 }
            if w { L.append(x0 - M + (Double(i) + 0.5) * CS); L.append(z0 - M + (Double(j) + 0.5) * CS) }
        } }
        SM.cells = L
        let base = oc.onBeforeRender
        oc.onBeforeRender = { r, scene, cam, geo, mat, grp in
            if cam !== C || !W.refl { base?(r, scene, cam, geo, mat, grp); return }
            if !smSeen(cam) { W.U["useR"]?.value = 0.0; return }
            let g = CK?.G, v = g?.visible ?? false; if v { g!.visible = false }
            let hid = smTiny(r, cam); WINREFL = 1
            base?(r, scene, cam, geo, mat, grp)
            WINREFL = 0; if v { g!.visible = true }; for o in hid { o.visible = true }
        }
        return true
    }
    var tmr: TimerID? = nil
    tmr = setInterval({
        if build() { clearInterval(tmr); return }
        SM.tries += 1; if SM.tries > 120 { clearInterval(tmr) }
    }, 500)
    PERF99.seen = { SM.oc != nil ? smSeen(C) : nil }
    PERF99.cells = { SM.cells != nil ? SM.cells!.count / 2 : 0 }
    // 4) 5) 고정 물체·기체·조종석 합치기 → 6) 화면 밖 인스턴스 → 7) 지형 8칸 → 8) 9) ?fps → 10) 조명 (원본 순서)
    if !fsSkip("smmerge") { smMergeInit() }; if !fsSkip("sminst") { smInstInit() }; if !fsSkip("smterr") { smTerrLod8Init() }; smFpsInit(); smFpsDiagInit(); if !fsSkip("smlight") { smLightInit() } // TEMP-SKIP
}

/* 반사 화면(절반 해상도)에서 지름이 1픽셀도 안 되는 작은 물체는 반사 렌더에서만 잠깐 숨김.
   거울에 비친 위치까지 거리 = 카메라와 물체를 수면 기준으로 뒤집은 점 사이 거리. 자식이 있는 물체·인스턴스·물 자체는 제외. */
private func smList() {
    SM.LST = []
    S.traverse { o in
        guard let me = o as? Mesh, !(me is InstancedMesh), me.children.isEmpty, me !== SM.oc else { return }
        let g = me.geometry; if g.boundingSphere == nil { g.computeBoundingSphere() }
        if let bs = g.boundingSphere, bs.radius < 60 { SM.LST.append(me) }
    }
}
// 목록 갱신은 한 번에 다 하지 않고 프레임마다 1500개씩 나눠서(멈칫 방지)
private func smListStep() {
    if SM.LG == nil {
        var st: [Object3D] = [S], out: [Object3D] = []
        while let o = st.popLast() { out.append(o); for c in o.children { st.append(c) } }
        SM.LG = out; SM.LGi = 0; SM.NL = []
    }
    for _ in 0..<1500 {
        if SM.LGi >= SM.LG!.count { SM.LST = SM.NL; SM.LG = nil; return }
        let o = SM.LG![SM.LGi]; SM.LGi += 1
        guard let me = o as? Mesh, !(me is InstancedMesh), me.children.isEmpty, me !== SM.oc else { continue }
        let g = me.geometry; if g.attributes["position"] == nil { continue }
        if g.boundingSphere == nil { g.computeBoundingSphere() }
        if let bs = g.boundingSphere, bs.radius < 60 { SM.NL.append(me) }
    }
}
func smTiny(_ r: Renderer, _ cam: Camera) -> [Object3D] {
    SM.HID.removeAll()
    if SM.LST.isEmpty { smList() } else { SM.lf += 1; if SM.LG != nil || SM.lf % 180 == 0 { smListStep() } }
    _ = r.getDrawingBufferSize(SM.SZ)
    let MOBQ = matchMedia("(pointer:coarse)"), h = SM.SZ.y * (MOBQ ? 0.33 : 0.5), fov = (cam as? PerspectiveCamera)?.fov ?? 60
    let foc = h / (2 * tan((fov != 0 ? fov : 60) * Double.pi / 360)), ce = cam.matrixWorld.elements, cx = ce[12], cy = ce[13], cz = ce[14]
    let TH = (WATER != nil && WATER!.fast) ? 2.5 : 1.0   // 고속 비행 중에는 반사에서 2.5픽셀 미만 물체까지 생략(평소 1픽셀)
    for o in SM.LST {
        if !o.visible { continue }; guard let bs = o.geometry.boundingSphere else { continue }; let e = o.matrixWorld.elements
        let sc = (Swift.max(e[0] * e[0] + e[1] * e[1] + e[2] * e[2], e[4] * e[4] + e[5] * e[5] + e[6] * e[6], e[8] * e[8] + e[9] * e[9] + e[10] * e[10])).squareRoot()
        SM.WP.copy(bs.center).applyMatrix4(o.matrixWorld); let dx = SM.WP.x - cx, dy = SM.WP.y + cy, dz = SM.WP.z - cz, d = (dx * dx + dy * dy + dz * dz).squareRoot()
        if d > 1 && bs.radius * sc * 2 * foc / d < TH {
            if PERF_BATCH.mem[o.id] != nil { continue }   /* 정적 배칭에 합쳐진 원본은 visible 을 건드리면 배치가 매 프레임 풀린다 */
            o.visible = false; SM.HID.append(o)
        }
    }
    // 인스턴스 묶음(건물·나무): 보이는 칸 중 가장 가까운 칸에서도 가장 큰 인스턴스가 1픽셀 미만이면 반사에서만 숨김
    for it in PERF_INST.list {
        let o = it.o; if !o.visible || o.count == 0 || it.rmax == 0 { continue }; var dm = 1e12
        for i in 0..<it.cl.count {
            if it.vis[i] == 0 { continue }; let b = it.cl[i].b
            let dx = Swift.max(b.min.x - cx, 0, cx - b.max.x), dy = Swift.max(b.min.y + cy, 0, -cy - b.max.y), dz = Swift.max(b.min.z - cz, 0, cz - b.max.z), d = (dx * dx + dy * dy + dz * dz).squareRoot()
            if d < dm { dm = d }
        }
        if dm > 1 && it.rmax * 2 * foc / dm < TH { o.visible = false; SM.HID.append(o) }
    }
    return SM.HID
}
// 카메라 시야 + 안개 끝 거리 안에 물 칸이 하나라도 있는지
func smSeen(_ cam: Camera) -> Bool {
    guard let cells = SM.cells else { return true }
    cam.updateMatrixWorld(); SM.M4.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse); SM.FR.setFromProjectionMatrix(SM.M4)
    let p = cam.getWorldPosition(Vector3()), fogFar = (S.fog != nil && S.fog!.far != 0) ? S.fog!.far : cam.far, far_ = fogFar + SM.CS, f2 = far_ * far_, r = SM.CS * 0.75; SM.SP.radius = r
    var k = 0
    while k < cells.count {
        let dx = cells[k] - p.x, dz = cells[k + 1] - p.z; k += 2
        if dx * dx + dz * dz > f2 { continue }
        SM.SP.center.set(cells[k - 2], 0, cells[k - 1]); if SM.FR.intersectsSphere(SM.SP) { return true }
    }
    return false
}
