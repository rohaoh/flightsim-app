// 09-loop-groundops-tablet.js (14/?): loadStart, 기체 선택 화면(3D 미리보기 · 풍동용 실루엣), 시작 시퀀스, 성능 오버레이(?perf)
import Foundation

func loadStartBase(_ free: Bool) {
    if loading != 0 { return }; loading = 1; snd.initAudio()
    DOM("loadTip").textContent = "Tip: " + TIPS[Int(rnd01() * Double(TIPS.count))]; DOM("load").hidden = false
    let aiD = Double(DOM(free ? "mFree" : "mDep").value) ?? Double.nan
    let ai: Int? = aiD.isNaN ? nil : Int(aiD), rw = (ai != nil && ai! >= 0 && ai! < RW.count) ? RW[ai!] : RW[0], t0 = performanceNow()
    tFocus(rw.x, rw.z)
    let RR = 6000.0; var tot = 0.0
    for j in 0..<CNZ { for i in 0..<CNX { let dx = X0 + (Double(i) + 0.5) * CH - rw.x, dz = Z0 + (Double(j) + 0.5) * CH - rw.z; if dx * dx + dz * dz < RR * RR { tot += 2 } } }
    tot = Swift.max(1, tot)
    func nearby(_ q: TQItem) -> Bool {
        let dx = X0 + (Double(q.i) + 0.5) * CH - rw.x
        let dz = Z0 + (Double(q.j) + 0.5) * CH - rw.z
        return dx * dx + dz * dz < RR * RR
    }
    func wait() {
        let rem = Double(TQ.filter(nearby).count + ((TQc.map(nearby) ?? false) ? 1 : 0))
        let done = Swift.max(0, tot - rem), pr = jsRound(done / tot * 100)
        DOM("loadTip").textContent = "지형 생성 중… " + jsNumberString(Swift.max(0, Swift.min(99, pr))) + "% (" + jsNumberString(done) + "/" + jsNumberString(tot) + ")"
        let ready = tReady(rw.x, rw.z, RR)
        if (ready && performanceNow() - t0 > 900) || performanceNow() - t0 > 45000 {
            DOM("loadTip").textContent = ready ? "지형 생성 완료 100%" : "주변 지형은 비행 중 계속 생성됩니다"
            menuStart(free); DOM("load").hidden = true; loading = 0
        } else { setTimeout({ wait() }, 60) }
    }
    wait()
}
var loadStart: (Bool) -> Void = { loadStartBase($0) }

// ---- 기체 선택 미리보기 ----
var strobe: [Object3D] = []
final class PrevItem { let g: Group, fans: [Object3D], lts: LightSet?, r: Double, fy: Double
    init(_ g: Group, _ fans: [Object3D], _ lts: LightSet?, _ r: Double, _ fy: Double) { self.g = g; self.fans = fans; self.lts = lts; self.r = r; self.fy = fy } }
struct SilRes { var mask: [UInt8]; var s: Double; var hh: Double; var vh: Double }
final class AcHookT {
    var K: () -> Int = { 0 }
    var sel: (Int) -> Void = { _ in }
    var fill: () -> Void = {}
    var refresh: (Int) -> Void = { _ in }
    var sil: (String, Int, Int) -> SilRes? = { _, _, _ in nil }
}
var acHook = AcHookT()
var acOpen: (Int) -> Void = { _ in }
var acLs: [(Light, Double)] = []

func core09_initAcPreview() {
    DOM("mGoF").onclick = { _ in acOpen(1) }; DOM("mGoP").onclick = { _ in acOpen(0) }
    func hx(_ n: Int) -> String { return "#" + padStart(String(n, radix: 16), 6, "0") }
    let L = DOM("acL"); var K = ACI, FR = 1
    let PS = Scene(), pc = PerspectiveCamera(32, 1.6, 0.5, 800)
    var PMC: [Int: PrevItem] = [:]
    let fg = CircleGeometry(90, 64); fg.rotateX(-Double.pi / 2)
    let fmat = MeshStandardMaterial(); fmat.color.setHex(0x16222e); fmat.roughness = 0.9; fmat.metalness = 0
    let floor = Mesh(fg, fmat)
    PS.background = Color(0x0b1a2a)
    let hh = HemisphereLight(0xdbeafe, 0x334455, 0.8); PS.add(hh)
    do { let a = DirectionalLight(0xfff3dc, 2.4); a.position.set(30, 50, 40); PS.add(a); let b = DirectionalLight(0x9fc8ff, 0.9); b.position.set(-40, 20, -30); PS.add(b); acLs = [(hh, 0.8), (a, 2.4), (b, 0.9)] }
    PS.add(floor)
    var cur: PrevItem? = nil, yaw = 0.7, pit = 0.22, zm = 1.0, drag = 0, lx = 0.0, ly = 0.0, idle = 0.0, lt = 0.0, rt: RenderTarget? = nil, img: ImageData? = nil, cw = 0, ch = 0
    let cv = DOM("acC"), cx = cv.getContext("2d")
    func mk(_ k: Int) -> PrevItem {
        let svP = P, svMdl = mdl, svFus = fus, svWing = wingG, svEng = engO, svTail = tailG, svGear = gearG, svStump = stump, svSurf = surf, svStrobe = strobe, svCK = CK, svACI = ACI
        let svHG = HG, svHB = HB, svFMAX = FMAX, svFB = FB, svTT = TT, svTMK = TMK, svEM = EM, svWA = WA, svVR = VR, svPXL = PXL, svPXH = PXH, svWPT = WPT, svLTS = LTS, svCD0 = CD0, svCDI = CDI, svENGS = ENGS, svEW = EW, svEA = EA, svEHW = EHW, svENBK = ENBK
        var pm: Object3D! = nil, fans: [Object3D] = [], lts: LightSet? = nil
        do {
            defer {
                P = svP; mdl = svMdl; fus = svFus; wingG = svWing; engO = svEng; tailG = svTail; gearG = svGear; stump = svStump; surf = svSurf; strobe = svStrobe; CK = svCK; ACI = svACI
                HG = svHG; HB = svHB; FMAX = svFMAX; FB = svFB; TT = svTT; TMK = svTMK; EM = svEM; WA = svWA; VR = svVR; PXL = svPXL; PXH = svPXH; WPT = svWPT; LTS = svLTS; CD0 = svCD0; CDI = svCDI; ENGS = svENGS; EW = svEW; EA = svEA; EHW = svEHW; ENBK = svENBK
            }
            wingG = []; engO = []; surf = []; strobe = []; ACI = k; build(); pm = P; S.remove(pm); lts = LTS; fans = engO.map { $0.fan }
            pm.traverse { o in if let m = o as? Mesh, let ms = m.materials.first as? MeshStandardMaterial { ms.envMapIntensity = 1.15 } }
        }
        pm.updateMatrixWorld(true)
        let bx = Box3()
        do { let tb = Box3(); pm.traverse { o in
            guard let m = o as? Mesh, o.userData["bm"] == nil else { return }
            if m.geometry.boundingBox == nil { m.geometry.computeBoundingBox() }
            tb.copy(m.geometry.boundingBox!).applyMatrix4(o.matrixWorld); bx.union(tb) } }
        let c = bx.getCenter(Vector3()), sz = bx.getSize(Vector3()); pm.position.sub(c)
        let g = Group(); g.add(pm)
        return PrevItem(g, fans, lts, sz.length() / 2, bx.min.y - c.y - 0.05)
    }
    func show(_ k: Int) {
        if let c = cur { PS.remove(c.g) }
        if PMC[k] == nil { PMC[k] = mk(k) }
        cur = PMC[k]; PS.add(cur!.g); floor.position.y = cur!.fy; zm = 1
    }
    func fit() {
        let dpr = Swift.min(Display.devicePixelRatio != 0 ? Display.devicePixelRatio : 1, 1.5)
        let w = Int(Swift.min(760, jsRound(cv.clientWidth * dpr))), h = Int(Swift.min(520, jsRound(cv.clientHeight * dpr)))
        if w < 8 || h < 8 || (w == cw && h == ch) { return }
        cw = w; ch = h; cv.width = Double(w); cv.height = Double(h)
        if rt == nil { rt = RenderTarget(w, h); rt!.texture.encoding = sRGBEncoding }
        rt!.setSize(w, h); img = cx.createImageData(w, h); pc.aspect = Double(w) / Double(h); pc.updateProjectionMatrix()
    }
    acTick = { t in
        if DOM("acp").hidden { acOn = 0; return }
        acOn = 1; guard let cur = cur else { return }; fit(); guard let rt = rt, img != nil else { return }
        var q0 = (t - lt) / 1000; if q0.isNaN || q0 == 0 { q0 = 0.016 }; let dt = Swift.min(0.05, q0); lt = t
        if idle > 0 { idle -= dt } else if drag == 0 { yaw += dt * 0.45 }
        for f in cur.fans { f.rotation.z += dt * 9 }
        ltApply(cur.lts, LightE(), t, 0)
        let d = cur.r * (pc.aspect < 1.3 ? 3.4 : 2.7) * zm, cp = cos(pit)
        pc.position.set(d * cp * sin(yaw), d * sin(pit), d * cp * cos(yaw)); pc.lookAt(0, 0, 0); PS.environment = S.environment
        let old = R.getRenderTarget(); R.setRenderTarget(rt); R.render(PS, pc); let buf = R.readRenderTargetPixels(rt, 0, 0, cw, ch); R.setRenderTarget(old)
        if buf.count >= cw * ch * 4 {
            var data = img!.data
            for y in 0..<ch { let s0 = y * cw * 4, d0 = (ch - 1 - y) * cw * 4; for k in 0..<(cw * 4) { data[d0 + k] = buf[s0 + k] } }
            img!.data = data
        }
        cx.putImageData(img!, 0, 0)
    }
    cv.addEventListener("pointerdown") { e in drag = 1; lx = e.clientX; ly = e.clientY; cv.setPointerCapture(e.pointerId) }
    cv.addEventListener("pointermove") { e in
        if drag == 0 { return }
        yaw -= (e.clientX - lx) * 0.01; pit = Swift.max(-0.15, Swift.min(1.2, pit + (e.clientY - ly) * 0.008)); lx = e.clientX; ly = e.clientY; idle = 2.5
    }
    let up: (Ev) -> Void = { _ in drag = 0 }; cv.addEventListener("pointerup", up); cv.addEventListener("pointercancel", up)
    cv.addEventListener("wheel") { e in e.preventDefault(); zm = Swift.max(0.55, Swift.min(1.8, zm * (e.deltaY > 0 ? 1.08 : 0.92))); idle = 2.5 }
    func row(_ k: String, _ v: String) -> String { return "<div>" + k + "<b>" + v + "</b></div>" }
    func draw() {
        let t = ACT[K >> 1], l = ACL[t.al[K & 1]]
        for (i, b) in L.kids.enumerated() { b.classList.toggle("on", i == (K >> 1)) }
        show(K)
        let fl = t.spec?["fl"] ?? 0, ws = t.spec?["ws"] ?? 0, ne = t.eng != nil ? t.eng!.count : 2
        var h = row("기종", t.n)
        h += row("항공사", l.n)
        h += row("좌석 (탑승객)", jsNumberString(t.px[0]) + "~" + jsNumberString(t.px[1]) + "명")
        h += row("전장", toFixed(21.4 * t.s * t.l * (fl != 0 ? fl : 1), 1) + " m")
        h += row("날개폭", toFixed(18 * t.s * (ws != 0 ? ws : 1), 1) + " m")
        h += row("엔진", String(ne) + "발 " + (t.eng != nil && t.eng!.contains { $0.kind == "prop" } ? "터보프롭" : "터보팬"))
        h += row("엔진 출력 (1기)", jsNumberString(t.t / 1000) + " kN")
        h += row("연료 탑재", jsNumberString(t.f / 1000) + " t")
        h += row("운항 중량 (만재)", toFixed((t.em + t.f) / 1000, 0) + " t")
        h += row("연료 소모", "표준 대비 ×" + toFixed(t.fb * Double(ne) / 2 / 6, 1))
        h += row("등록번호", l.r)
        let a = acStats(t)
        h += row("날개 면적", toFixed(a.a.WA, 0) + " m²") + row("종횡비", toFixed(a.a.AR, 1)) + row("추정 양항비", toFixed(a.LD, 1))
        DOM("acI").innerHTML = h
    }
    func fill() {
        L.innerHTML = ""
        for (i, t) in ACT.enumerated() {
            let a = t.al[0], b = document.createElement("button")
            b.innerHTML = "<span><i class=\"sw\" style=\"background:" + hx(ACL[a].a) + "\"></i>" + t.n + "</span><small>" + jsNumberString(t.px[0]) + "~" + jsNumberString(t.px[1]) + "석 · " + String(t.eng != nil ? t.eng!.count : 2) + "발</small>"
            b.onclick = { _ in K = i * 2; draw() }; L.appendChild(b)
        }
    }
    fill()
    acHook.K = { K }
    acHook.sel = { k in K = k; draw() }
    acHook.fill = {
        for k in Array(PMC.keys) { let t: ACTItem? = (k >> 1) < ACT.count ? ACT[k >> 1] : nil; if t == nil || t!.cus { PMC[k] = nil } }
        fill(); K = Swift.min(K, ACT.count * 2 - 1); draw()
    }
    acHook.refresh = { k in PMC[k] = nil; if K == k { draw() } }
    // 풍동용: 현재 미리보기 모델을 직교 투영(side: 옆면, top: 위)한 실루엣 마스크(1=기체). 반환 s=격자/미터, hh/vh=가로/세로 길이(m)
    acHook.sil = { view, W, H in
        guard let cur = cur else { return nil }
        let g = cur.g; g.updateMatrixWorld(true); let bb = Box3(), tb = Box3()
        g.traverse { o in
            guard let m = o as? Mesh, o.userData["bm"] == nil, o.visible else { return }
            if m.geometry.boundingBox == nil { m.geometry.computeBoundingBox() }
            tb.copy(m.geometry.boundingBox!).applyMatrix4(o.matrixWorld); bb.union(tb)
        }
        let c = bb.getCenter(Vector3()), sz = bb.getSize(Vector3()), top = view == "top", hh = sz.z, vh = top ? sz.x : sz.y, hc = c.z, vc = top ? c.x : c.y
        let s = Swift.min(0.6 * Double(W) / hh, 0.72 * Double(H) / vh), l = hc - 0.34 * Double(W) / s, t = vc + Double(H) / (2 * s)
        let cam = OrthographicCamera(l, l + Double(W) / s, t, t - Double(H) / s, 0.1, 3000)
        if top { cam.position.set(0, 400, 0); cam.up.set(1, 0, 0) } else { cam.position.set(-400, 0, 0) }
        cam.lookAt(0, 0, 0); cam.updateMatrixWorld(true)
        let rt = RenderTarget(W, H), ov = MeshBasicMaterial(); ov.color.setHex(0x000000); ov.side = DoubleSide
        var hid: [Object3D] = []; let bg = PS.background, fv = floor.visible, old = R.getRenderTarget()
        PS.traverse { o in if (o is Sprite || o is Line || o is Points || (o is Mesh && o.userData["bm"] != nil)) && o.visible { o.visible = false; hid.append(o) } }
        floor.visible = false; PS.background = Color(0xffffff); PS.overrideMaterial = ov
        var buf: [UInt8] = []
        do {
            defer { R.setRenderTarget(old); PS.overrideMaterial = nil; PS.background = bg; floor.visible = fv; hid.forEach { $0.visible = true }; rt.dispose(); ov.dispose() }
            R.setRenderTarget(rt); R.render(PS, cam); buf = R.readRenderTargetPixels(rt, 0, 0, W, H)
        }
        var mask = [UInt8](repeating: 0, count: W * H)
        for k in 0..<(W * H) { mask[k] = (k * 4 < buf.count && buf[k * 4] < 128) ? 1 : 0 }
        return SilRes(mask: mask, s: s, hh: hh, vh: vh)
    }
    acOpen = { f in FR = f; K = Swift.min(ACI, ACT.count * 2 - 1); DOM("acp").hidden = false; acOn = 1; draw() }
    DOM("acBk").onclick = { _ in DOM("acp").hidden = true }
    DOM("acGo").onclick = { _ in ACI = K; LS.set("sim_ac", String(ACI)); DOM("acp").hidden = true; loadStart(FR != 0) }
    DOM("rm").onclick = { _ in menuOpen() }
    addEventListener("keydown", capture: true) { e in if inMenu != 0 { e.stopImmediatePropagation() } }
    func mkSt(_ sId: String, _ gId: String, _ dId: String, _ lId: String, _ def: String) {
        let sS = DOM(sId), gS = DOM(gId), dS = DOM(dId), lb = DOM(lId)
        func fill() { gS.innerHTML = ""; let dv = Double(dS.value) ?? Double.nan; for (i, q) in GA.filter({ Double($0.i) == dv }).enumerated() { gS.add(Option("게이트 " + q.n, i)) } }
        func sh() { lb.style["display"] = sS.value == "gate" ? "" : "none" }
        sS.value = def; fill(); sh(); sS.onchange = { _ in sh() }; dS.addEventListener("change") { _ in fill() }
    }
    mkSt("mSt", "mG", "mFree", "mGl", "rwy"); mkSt("pSt", "pG", "mDep", "pGl", "gate")
    do {
        let d = DOM("mDst"), g2 = DOM("pG2")
        func f() { g2.innerHTML = ""; let dv = Double(d.value) ?? Double.nan; for (i, q) in GA.filter({ Double($0.i) == dv }).enumerated() { g2.add(Option("게이트 " + q.n, i)) } }
        f(); d.addEventListener("change") { _ in f() }; DOM("mDep").addEventListener("change") { _ in f() }
    }
    if let b = document.getElementById("boot") { b.remove() }
    menuOpen(); requestAnimationFrame { loop(performanceNow()) }
    core09_perfOverlay()
    gyroAuto()
}

/* ?perf 를 주소에 붙였을 때만 켜지는 성능 측정 오버레이 (평소엔 아무 것도 하지 않음) */
struct PerfRow { var t: Double, fps: Double, avg: Double, p95: Double, max: Double, long: Int, calls: Double, tris: Double, geo: Int, tex: Int, prog: Int, tq: Int }
final class PerfT { var log: [PerfRow] = []
    func dump() -> String {
        var parts: [String] = []
        for r in log {
            var o = "{\"t\":" + jsNumberString(r.t) + ",\"fps\":" + jsNumberString(r.fps)
            o += ",\"avg\":" + jsNumberString(r.avg) + ",\"p95\":" + jsNumberString(r.p95) + ",\"max\":" + jsNumberString(r.max)
            o += ",\"long\":" + String(r.long) + ",\"calls\":" + jsNumberString(r.calls) + ",\"tris\":" + jsNumberString(r.tris)
            o += ",\"geo\":" + String(r.geo) + ",\"tex\":" + String(r.tex) + ",\"prog\":" + String(r.prog)
            o += ",\"heapMB\":null,\"tq\":" + String(r.tq) + "}"
            parts.append(o)
        }
        return "[" + parts.joined(separator: ",") + "]"
    }
}
let PERF = PerfT()
func core09_perfOverlay() {
    if !Query.has("perf") { return }
    let el = document.createElement("pre")
    el.style.cssText = "position:fixed;left:4px;bottom:4px;z-index:99999;margin:0;padding:4px 6px;font:11px/1.35 monospace;color:#9f9;background:rgba(0,0,0,.7);pointer-events:none;white-space:pre"; document.body.appendChild(el)
    R.info.autoReset = false
    var last = performanceNow(), t0 = last, ft: [Double] = [], long = 0, nfr = 0.0, calls = 0.0, tris = 0.0
    func tick() {
        requestAnimationFrame { tick() }
        let t = performanceNow(), d = t - last; last = t; ft.append(d); if d > 33.4 { long += 1 }; nfr += 1
        let f = R.info.render; calls += Double(f.calls); tris += Double(f.triangles); R.info.reset()
        if t - t0 < 1000 { return }
        ft.sort(); let avg = ft.reduce(0, +) / Double(ft.count), p95 = ft[Int(floor(Double(ft.count) * 0.95))], mx = ft[ft.count - 1], m = R.info.memory
        let row = PerfRow(t: jsRound(t / 1000), fps: Double(toFixed(1000 / avg, 1)) ?? 0, avg: Double(toFixed(avg, 1)) ?? 0, p95: Double(toFixed(p95, 1)) ?? 0, max: Double(toFixed(mx, 1)) ?? 0, long: long, calls: jsRound(calls / nfr), tris: jsRound(tris / nfr), geo: m.geometries, tex: m.textures, prog: R.info.programs.count, tq: TQ.count + (TQc != nil ? 1 : 0))
        PERF.log.append(row); if PERF.log.count > 900 { PERF.log.removeFirst() }
        el.textContent = "FPS " + jsNumberString(row.fps) + "  avg " + jsNumberString(row.avg) + "ms  p95 " + jsNumberString(row.p95) + "  max " + jsNumberString(row.max) + "  >33ms:" + String(long) + "\ncalls " + jsNumberString(row.calls) + "  tris " + jsNumberString(row.tris) + "\ngeo " + String(row.geo) + "  tex " + String(row.tex) + "  prog " + String(row.prog) + "\nheap n/a  지형큐 " + String(row.tq)
        ft = []; long = 0; nfr = 0; calls = 0; tris = 0; t0 = t
    }
    requestAnimationFrame { tick() }
}
