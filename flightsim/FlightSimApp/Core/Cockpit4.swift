// 08-cockpit.js (5/5): 경고 확인, 스탠바이/오버헤드 알림, 아지랑이, 와이퍼, ckUpdate, 직접 조작(핫스팟), 전원 부팅, 포인터 이벤트
import Foundation

/// 패드(태블릿) 한 대 (원본 padBuild 가 돌려주는 메시 pd 와 그 userData)
final class PadDeck { var o: Object3D, ud: PadUD
    init(_ o: Object3D, _ ud: PadUD) { self.o = o; self.ud = ud }
    var rp: V3 { return ud.rp }
    var rq: Quaternion { return ud.rq }
    var sc: Double { return ud.sc } }

var WPM = 0
let WPN = ["OFF", "SLOW", "FAST"]

var OAN: CkTex? = nil
func ckOan(_ g: Canvas2DContext) {
    g.fillStyle = "#0a0c0e"; g.fillRect(0, 0, 1024, 56)
    if st == nil { return } // 원본: try{ckOan()}catch — st 가 null 이면 TypeError 가 삼켜짐
    let L: [(String, Bool, String)] = [("ENG 1 FIRE", st.fire[0] > 0, "#ff3b2a"), ("ENG 2 FIRE", st.fire[1] > 0, "#ff3b2a"), ("ENG 1 OFF", st.cut[0] != 0, "#ffb020"), ("ENG 2 OFF", st.cut[1] != 0, "#ffb020"), ("FUEL LOW", st.fsys && st.fuel < 2500, "#ffb020"), ("GEAR DN", st.gt != 0, "#2cff7a"), ("A/P ON", ap.on != 0, "#2cff7a"), ("SPD BRK", st.spl != 0, "#ffb020")]
    for (i, a) in L.enumerated() {
        let x = 8 + Double(i) * 126; g.fillStyle = a.1 ? a.2 : "#14181b"; g.fillRect(x, 6, 116, 44); g.strokeStyle = "#59636b"; g.lineWidth = 3; g.strokeRect(x, 6, 116, 44)
        g.fillStyle = a.1 ? "#050505" : "#ffbe6a"; g.globalAlpha = a.1 ? 1 : 0.55; g.font = "bold 18px sans-serif"; g.textAlign = "center"; g.fillText(a.0, x + 58, 35); g.globalAlpha = 1
    }
}
var STBY: CkTex? = nil
func ckStby(_ g: Canvas2DContext) {
    g.fillStyle = "#07090b"; g.fillRect(0, 0, 128, 256)
    func d(_ cy: Double, _ v: Double, _ mx: Double, _ t: String) {
        g.save(); g.translate(64, cy); g.fillStyle = "#0d1114"; g.beginPath(); g.arc(0, 0, 54, 0, 7); g.fill(); g.strokeStyle = "#cfd6dc"; g.lineWidth = 2; g.stroke()
        for i in 0...10 { let a = 2.356 + Double(i) / 10 * 4.712; g.beginPath(); g.moveTo(cos(a) * 44, sin(a) * 44); g.lineTo(cos(a) * 52, sin(a) * 52); g.stroke() }
        let a = 2.356 + cl(v / mx, 0, 1) * 4.712; g.strokeStyle = "#fff"; g.lineWidth = 3; g.beginPath(); g.moveTo(0, 0); g.lineTo(cos(a) * 40, sin(a) * 40); g.stroke()
        g.fillStyle = "#9fb3c1"; g.font = "bold 14px sans-serif"; g.textAlign = "center"; g.fillText(t, 0, 26); g.restore()
    }
    if st == nil { return } // 원본: try{ckStby()}catch — st 가 null 이면 TypeError 가 삼켜짐
    d(66, st.ias * 1.944, 400, "IAS kt"); d(190, P.position.y * 3.281, 40000, "ALT ft")
}
func KT0() -> CkTexKit? { return CKT }
func mwAck() {
    let t = DOM("al").textContent; if t.isEmpty { toast("확인할 경고/주의 없음"); return }
    MWACK = t; DOM("al").classList.add("ack"); toast("MASTER WARNING/CAUTION 확인 — 점멸·경고음 정지", "g")
}

/* APU 배기 아지랑이: 화면 일부를 텍스처로 복사해 배기구 뒤쪽 영역에서 굴절(일렁임) 왜곡 */
final class HazeT {
    var S: Int, tex: DataTexture, mat: ShaderMaterial, m: Mesh
    var v2 = Vector2(), o = Vector2(), pc = Vector3(), p = V3(), d = V3(), n = 0, bad = false
    init(_ S: Int, _ tex: DataTexture, _ mat: ShaderMaterial, _ m: Mesh) { self.S = S; self.tex = tex; self.mat = mat; self.m = m }
}
var HZ: HazeT? = nil
func hazeInit() {
    let Z = 768, tex = DataTexture([UInt8](repeating: 0, count: Z * Z * 4), Z, Z, RGBAFormat); tex.minFilter = LinearFilter; tex.magFilter = LinearFilter; tex.generateMipmaps = false
    // MSL 규약: 원본 GLSL 과 같은 이름/식 (vec2->float2, texture2D->sample, discard->discard_fragment)
    let mat = ShaderMaterial(["uniforms": ["tBack": UniformValue(tex), "uOrigin": UniformValue(Vector2()), "uSize": UniformValue(Double(Z)), "uTime": UniformValue(0.0), "uPx": UniformValue(4.0), "uFade": UniformValue(0.0)] as [String: UniformValue],
        "varyings": "float2 vUv;",
        "vertexShader": "vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*float4(position,1.0);",
        "fragmentShader": "float2 p=vUv-.5;float r=length(p*float2(1.0,1.1));float mask=smoothstep(.5,.08,r)*u.uFade;if(mask<=.001)discard_fragment();float2 sp=gl_FragCoord.xy-u.uOrigin;if(sp.x<2.||sp.y<2.||sp.x>u.uSize-2.||sp.y>u.uSize-2.)discard_fragment();float t=u.uTime;float2 q=float2(vUv.x*7.0,vUv.y*9.0-t*2.2);float nx=sin(q.x*2.3+q.y*1.7+t*1.3)+sin(q.y*3.1-q.x*1.9-t*.9)*.7+sin(q.x*5.2+q.y*4.1+t*2.1)*.4;float ny=sin(q.x*1.7-q.y*2.2-t*1.1)+sin(q.y*2.9+q.x*2.4+t*1.7)*.7+sin(q.x*4.4-q.y*5.3-t*1.9)*.4;float2 off=float2(nx,ny)*u.uPx*.45*mask;float2 uv=clamp((sp+off)/u.uSize,float2(.003),float2(.997));gl_FragColor=float4(t_tBack.sample(s_tBack,uv).rgb,min(1.0,mask*1.6));",
        "transparent": true, "depthWrite": false, "depthTest": true])
    let m = Mesh(PlaneGeometry(1, 1), mat); m.renderOrder = 40; m.frustumCulled = false; m.castShadow = false; m.receiveShadow = false; m.visible = false
    let hz = HazeT(Z, tex, mat, m); HZ = hz
    m.onBeforeRender = { r, sc, cam, _, _, _ in
        if cam !== C || hz.bad { return }
        let u = mat.uniforms; hz.pc.copy(m.position).applyMatrix4(cam.matrixWorldInverse); if hz.pc.z > -0.5 { u["uFade"]!.value = 0.0; return }
        _ = r.getDrawingBufferSize(hz.v2); let bw = hz.v2.x, bh = hz.v2.y, Z2 = Double(hz.S)
        if bw < Z2 || bh < Z2 { hz.bad = true; u["uFade"]!.value = 0.0; m.visible = false; return }
        hz.pc.copy(m.position).project(cam)
        let ox = Swift.max(0, Swift.min(bw - Z2, jsRound((hz.pc.x * 0.5 + 0.5) * bw - Z2 / 2))), oy = Swift.max(0, Swift.min(bh - Z2, jsRound((hz.pc.y * 0.5 + 0.5) * bh - Z2 / 2))); _ = hz.o.set(ox, oy)
        if hz.n < 8 { _ = r.glError() }; r.copyFramebufferToTexture(hz.tex, hz.o); let bad = hz.n < 8 && r.glError(); hz.n += 1
        if bad { hz.bad = true; u["uFade"]!.value = 0.0; m.visible = false; return }
        u["uOrigin"]!.value = Vector2().copy(hz.o)
    }
    S.add(m)
}
func wpCycle() { wpSet((WPM + 1) % 3) }
/* 와이퍼: 크랭크식 코사인 왕복(양 끝에서 속도 0) · OFF 시 현재 왕복을 마치고 정위치(수평 파킹)에 정지 */
func wpTick(_ dt: Double) {
    guard let CK = CK else { return }
    let f = WPM == 2 ? 1.5 : 0.8
    if WPM != 0 { WPPH = jsMod(WPPH + dt * f, 1) } else if WPPH > 0 { WPPH += dt * 0.8; if WPPH >= 1 { WPPH = 0 } }
    let u = 0.5 - 0.5 * cos(WPPH * 6.2832), a = 1.45 - 1.8 * u
    for w in CK.WPR { w.g.rotation.z = -w.s * a }
}
/// ext/99b-a320ck 가 감싸므로 훅을 거친다 (원본의 window.ckUpdate 대응)
var ckUpdateHook: (Double, Int) -> Void = { dt, fr in ckUpdateBase(dt, fr) }
func ckUpdate(_ dt: Double, _ fr: Int) { ckUpdateHook(dt, fr) }
func ckUpdateBase(_ dt: Double, _ fr: Int) {
    pwrTick(dt); guard let CK = CK else { return }
    let on = CK.G.visible
    do {
        let pw = PWR.ok != 0 ? 1.0 : 0.0
        CK.SLT.forEach { o in o.l.intensity = on && pw != 0 ? o.i[tod] * CKBR : 0 }
        CK.STR.forEach { m in m.opacity = on ? [0.5, 0.85, 1][tod] * pw * ((m.userData["k"] as? Double) ?? 1) * Swift.min(1.2, CKBR) : 0 }
        CK.SPL.forEach { m in m.opacity = on ? [0.03, 0.12, 0.26][tod] * pw * ((m.userData["k"] as? Double) ?? 1) * Swift.min(1.3, CKBR) : 0 }
    }
    CK.L.intensity = on ? [0.28, 0.5, 0.8][tod] : 0
    CK.LX.forEach { o in o.l.intensity = on ? o.i[tod] : 0 }
    do { let gk = [0.04, 0.12, 0.3][tod]; CK.GLW.forEach { m in m.opacity = gk * ((m.userData["k"] as? Double) ?? 1) } }
    if let L2 = CK.L.userData["L2"] as? PointLight { L2.intensity = on ? [0.14, 0.24, 0.4][tod] : 0 }
    ckGlare(on); ckVig(on); ckFilm(on); ckQual(on); if !on { CKEX = 1; return }; wpTick(dt)
    do {
        let sf = [1, 0.5, 0.12][tod], tx = KT0()!.shn.t; tx.offset.set(-LK.y * 0.7, LK.p * 0.7)
        for o in CK.SH { (o.m.material as! MeshBasicMaterial).opacity = (0.07 + 0.05 * Swift.min(1, abs(LK.y) * 2 + abs(LK.p) * 2)) * o.k * sf * (1 + Swift.max(0, SUND.y) * 0.8) * (GFX == "low" ? 0 : 1) }
    }
    let KT = CKT!, k = Swift.min(1, dt * 10); ckHotTick(dt); padTick(dt, fr)
    let br = [1, 0.85, 0.62][tod] * CKBR
    if let PLT = CK.PLT { (PLT.material as! MeshBasicMaterial).color.setScalar(br * 0.85) }
    CK.BLM.forEach { m in (m.material as! MeshBasicMaterial).opacity = CKQ > 0 ? [0.08, 0.3, 0.6][tod] * Swift.min(1.3, CKBR) : 0 }
    (CK.pan.material as! MeshBasicMaterial).color.setRGB(br, br * (tod > 0 ? 0.9 : 1), br * (tod > 0 ? 0.74 : 1))
    (CK.OG.material as! MeshBasicMaterial).color.setRGB(br * 0.9, br * 0.9 * (tod > 0 ? 0.9 : 1), br * 0.9 * (tod > 0 ? 0.72 : 1))
    CK.MC.forEach { m in (m.material as! MeshBasicMaterial).color.setScalar(br) }
    CK.YK.forEach { y in y.wh.rotation.z += (-ctl.r * 0.35 - y.wh.rotation.z) * k; y.g.rotation.x += (ctl.p * 0.3 - y.g.rotation.x) * k }
    CK.TL.forEach { l in l.rotation.x = 0.55 - st.thr }; CK.TW.forEach { w in w.rotation.x += (st.trim * 8 - w.rotation.x) * k }; CK.FL.rotation.x = 0.5 - st.flap / 3 * 0.9; CK.SB.rotation.x = 0.45 - st.spl * 0.95
    CK.GH.position.y += ((st.gt != 0 ? -0.235 : -0.175) - CK.GH.position.y) * k * 0.6
    CK.BT.forEach { b in let on = b.g?() ?? false, f = b.hs?.fl ?? 0; b.cap.position.z = 0.01 - 0.007 * f; b.mt.emissive.setHex(on ? b.oc : f > 0.1 ? 0x555555 : 0) }
    CK.OS.forEach { s in let on = s.g?() ?? false; s.lv.rotation.x += ((on ? -0.5 : 0.5) - s.lv.rotation.x) * k; (s.tip.material as! MeshBasicMaterial).color.setHex(on ? 0x2cff7a : 0xff3b2a) }
    let gc = st.gd > 0.95 ? 0x2cff7a : st.gd < 0.05 ? 0x16261c : 0xff3b2a
    do {
        let bl2 = jsMod(performanceNow(), 600) < 300; var sx = [0, 1].map { i in st.cut[i] == 0 && ew(i) != 0 && st.edead[i] == 0 }; sx.append(st.fsys)
        CK.ES.enumerated().forEach { (i, e) in
            let on = sx[i], f = i < 2 && st.fire[i] > 0
            (e.lamp.material as! MeshBasicMaterial).color.setHex(f ? (bl2 ? 0xffb020 : 0xff3b2a) : on ? 0x2cff7a : 0xff3b2a); (e.tip.material as! MeshBasicMaterial).color.setHex(on ? 0x2cff7a : 0xff3b2a); e.lv.rotation.x += ((on ? -0.5 : 0.5) - e.lv.rotation.x) * k
        }
    }
    // 원본: if(0){...} 도달 불가 블록 (오버헤드 정적 그리기) -- 생략
    CK.GL.forEach { m in (m.material as! MeshBasicMaterial).color.setHex(gc) }
    let al0 = DOM("al").textContent; if al0.isEmpty { MWACK = "" }
    let al = !al0.isEmpty && al0 != MWACK ? al0 : "", bl = jsMod(performanceNow(), 700) < 350
    let cp: [String] = al.isEmpty ? [] : al.components(separatedBy: " · ")
    func isC(_ p: String) -> Bool { return reTest("기어 내려|연료 부족|정지|TERRAIN|플랩 과속", p) }
    let hasC = cp.contains(where: isC), hasW = cp.contains(where: { !isC($0) })
    (CK.WM.material as! MeshBasicMaterial).color.setHex(hasW && bl ? 0xff3b2a : 0x3a0c08); (CK.CM.material as! MeshBasicMaterial).color.setHex(hasC && !hasW ? 0xffb020 : 0x3a2a06)
    (CK.WG[0].material as! MeshBasicMaterial).opacity = hasW && bl ? 0.95 : 0; (CK.WG[1].material as! MeshBasicMaterial).opacity = hasC && !hasW ? 0.7 : 0
    let q = CKQ
    do {
        var tg = 1.0
        if q > 0 { _ = C.getWorldDirection(GV); let sd = Swift.max(0, SUND.dot(GV) - 0.45), ds = cl(-(LK.p + 0.25) * 2.2, -1, 1), sk = [1, 0.6, 0.25][tod]; tg = 1 + ds * 0.2 * sk - sd * 0.35 * sk * (q == 2 ? 1 : 0.6) }
        CKEX += (tg - CKEX) * Swift.min(1, dt * (tg > CKEX ? 0.9 : 1.8))
    }
    CK.EXT.forEach { m in m.visible = q > 0 }; CK.LCDM.forEach { m in m.visible = false }
    if fr % 2 == 0 {
        drawPFD3(KT.pfd.g); KT.pfd.t.needsUpdate = true
        if q > 0 && (q == 2 || fr % 4 == 0) { let g2 = KT.pfd2.g; g2.setTransform(1, 0, 0, 1, 0, 0); g2.drawImage(KT.pfd.c, 0, 0, 1024, 488); KT.pfd2.t.needsUpdate = true }
    }
    if q > 0 && fr % 6 == 3 && (q == 2 || fr % 12 == 3) { KT.nd2.g.setTransform(2, 0, 0, 2, 0, 0); drawND(KT.nd2.g, 512, 340); KT.nd2.t.needsUpdate = true }
    if q > 0 && fr % 12 == 1 { drawMimic() }; if fr % 30 == 5 { drawMCDU() }
    if OVD != nil && fr % 6 == 5 { ovhDyn() }
    if let OAN = OAN, fr % 6 == 4 { ckOan(OAN.g); OAN.t.needsUpdate = true }
    if let STBY = STBY, fr % 6 == 2 { ckStby(STBY.g); STBY.t.needsUpdate = true }
    if fr % 6 == 0 {
        [KT.eic!, KT.nd!].forEach { o in o.g.setTransform(2, 0, 0, 2, 0, 0) }; KT.mcp.g.setTransform(3, 0, 0, 3, 0, 0)
        drawEicas(KT.eic.g, 512, 340); KT.eic.t.needsUpdate = true; drawND(KT.nd.g, 512, 340); KT.nd.t.needsUpdate = true; drawMCP(KT.mcp.g); KT.mcp.t.needsUpdate = true
    }
    ckPower(dt)
}

/* ===================== 콕핏 직접 조작 (레이캐스팅 + 호버 하이라이트) ===================== */
/// 클릭 가능한 투명 판 (원본 메시 + userData {label, fn, fl, split, drag, gd})
final class HotRec: Mesh {
    var label = "", fn: ((Bool) -> Void)? = nil, fl = 0.0, split = false, drag = 0, gd = 0.0
}
typealias HotAdd = (Object3D, Double, Double, Double, Double, Double, String, ((Bool) -> Void)?, Bool, Int) -> HotRec

func ckHotInit(_ c: CockpitKit) {
    var HS: [HotRec] = []; c.hs = HS
    let PG: Group = c.PG, G = c.G, OG: Mesh = c.OG
    func add(_ par: Object3D, _ x: Double, _ y: Double, _ z: Double, _ w: Double, _ h: Double, _ label: String, _ fn: ((Bool) -> Void)?, _ split: Bool = false, _ drag: Int = 0) -> HotRec {
        let m = HotRec(PlaneGeometry(par === OG ? w : Swift.max(w, 0.066), par === OG ? h * 1.3 : Swift.max(h, 0.066)), MeshBasicMaterial(["color": 0x38e8ff, "transparent": true, "opacity": 0, "side": DoubleSide, "depthTest": false, "depthWrite": false, "toneMapped": false]))
        m.position.set(x, y, z); m.renderOrder = 20; par.add(m); m.label = label; m.fn = fn; m.fl = 0; m.split = split; m.drag = drag; HS.append(m); c.hs = HS; return m
    }
    func add0(_ par: Object3D, _ x: Double, _ y: Double, _ z: Double, _ w: Double, _ h: Double, _ label: String, _ fn: @escaping () -> Void) -> HotRec { return add(par, x, y, z, w, h, label, { _ in fn() }) }
    c.BT.forEach { b in b.hs = add0(PG, b.x, b.y, 0.025, 0.052, 0.05, b.l, CKA[b.k]!.0) }
    _ = add0(PG, 0.65, -0.185, 0.02, 0.1, 0.14, "랜딩기어 (G)", { gear() })
    for (i, a) in [("엔진 1 시동/정지", { engT(0) } as () -> Void), ("엔진 2 시동/정지", { engT(1) }), ("연료 시스템", { fuelT() })].enumerated() { _ = add0(PG, [-0.13, 0, 0.13][i], -0.215, 0.02, 0.07, 0.12, a.0, a.1) }
    _ = add0(PG, -1.12, 0.19, 0.02, 0.075, 0.075, "MASTER WARNING — 누르면 점멸·경고음 정지", mwAck)
    _ = add0(PG, -1.04, 0.19, 0.02, 0.075, 0.075, "MASTER CAUTION — 누르면 점멸·경고음 정지", mwAck)
    do {
        func X(_ px: Double) -> Double { return (px / 1024 - 0.5) * 0.88 }
        func Y(_ py: Double) -> Double { return 0.19 + (0.5 - py / 128) * 0.11 }
        func ad(_ px: Double, _ py: Double, _ w: Double, _ h: Double, _ l: String, _ fn: @escaping (Bool) -> Void, _ split: Bool = false) {
            let m = add(PG, X(px), Y(py), 0.03, w, h, l, fn, split); m.geometry.dispose(); m.geometry = PlaneGeometry(w, h)
        }
        let kn: [(String, String, Double)] = [("SPD 노브 (위 +5kt / 아래 −5kt)", "s", 5), ("HDG 노브 (위 +5° / 아래 −5°)", "h", 5), ("ALT 노브 (위 + / 아래 −, 100·1000ft)", "a", 100), ("V/S 노브 (위 +100 / 아래 −100 fpm)", "v", 100)]
        for (i, a) in kn.enumerated() {
            ad([178.0, 378, 578, 778][i], 64, 0.046, 0.07, a.0, { up in
                let d = a.1 == "a" ? (fcu1k != 0 ? 1000.0 : 100.0) : a.2
                if i < c.FK.count { c.FK[i].rotation.z += up ? -0.4 : 0.4 }
                apAdj(a.1, up ? d : -d)
            }, true)
        }
        for a in [("SPD 푸시: 현재 속도 유지", "s", 82.0), ("HDG 푸시: 현재 방향 유지", "h", 282.0), ("ALT 푸시: 현재 고도 고정", "a", 482.0), ("V/S 푸시: V/S 0", "v", 682.0)] { ad(a.2, 68, 0.117, 0.052, a.0, { _ in fcuPush(a.1) }) }
        ad(485, 114, 0.075, 0.018, "ALT 단위 100 ↔ 1000 ft", { _ in fcu1k = Double(Int(fcu1k) ^ 1); toast("ALT 노브 단위 " + (fcu1k != 0 ? "1000" : "100") + " ft") })
        let fk: [(String, () -> Void)] = [("LNAV · 경로 자동 추적 (켜기/끄기)", { apNavT() }), ("AP1", { fcuAP(1) }), ("AP2", { fcuAP(2) }), ("A/THR 자동스로틀", { fcuAthr() }), ("EXPED 급상승/하강", { fcuExp() }), ("APPR · ILS 자동착륙", { appr() })]
        for (i, a) in fk.enumerated() { ad(818 + Double(i % 3) * 66 + 29, 12 + Double(i / 3) * 58 + 25, 0.05, 0.043, a.0, { _ in a.1() }) }
    }
    _ = add0(G, -0.14, -0.64, -0.12, 0.09, 0.2, "플랩 (V)", { flap() })
    _ = add(G, 0.14, -0.64, -0.12, 0.09, 0.2, "에어브레이크 — 위쪽 클릭 +1단 / 아래쪽 클릭 −1단 (Z 순환 · Y 1단 접기)", { up in splStep(up ? 1 : -1) }, true)
    for s in [-1.0, 1.0] { _ = add(G, s * 0.05, -0.6, -0.12, 0.07, 0.42, "스로틀 — 위로 밀기 / 아래로 당기기", nil, false, 1); _ = add(G, s * 0.21, -0.65, -0.2, 0.1, 0.28, "트림 휠 — 위/아래 드래그", nil, false, 2) }
    c.PDK.enumerated().forEach { (k, p) in let h = add0(G, p.rp.x, p.rp.y, p.rp.z, 0.24 * p.sc, 0.18 * p.sc, "패드 꺼내기 — 비행 예약·탑승권", { padOut(k) }); h.quaternion.copy(p.rq) }
    if !c.MC.isEmpty { mcduHot(c) { a, b, c2, d, e, f, g, h in add(a, b, c2, d, e, f, g, h, false, 0) } }
    let ow = 1.9, oh = 0.475
    OVI.forEach { it in _ = add0(OG, ((it.x + it.w / 2) / 1024 - 0.5) * ow, (0.5 - (it.y + it.h / 2) / 256) * oh, 0.004, it.w / 1024 * ow, it.h / 256 * oh, "오버헤드: " + it.label, it.fn) }
}

func mcduHotBase(_ c: CockpitKit, _ add: HotAdd2) {
    let W = 0.15 / 256, H = 0.2578 / 440
    func X(_ px: Double) -> Double { return (px - 128) * W }
    func Y(_ py: Double) -> Double { return (220 - py) * H }
    c.MC.forEach { pl in
        let gm = pl.parent!
        func ad(_ px: Double, _ py: Double, _ w: Double, _ h: Double, _ l: String, _ fn: @escaping () -> Void) {
            let o = add(gm, X(px), Y(py), 0.004, w, h, l, { _ in fn() }); o.geometry.dispose(); o.geometry = PlaneGeometry(w * W, h * H); o.position.set(X(px), Y(py), 0.004)
        }
        for (i, t) in ["DIR", "PROG", "PERF", "INIT", "DATA", "F-PLN", "RAD", "FUEL", "SEC", "ATC", "MENU", "AIRPT"].enumerated() { ad(14 + Double(i % 4) * 58 + 26, 192 + Double(i / 4) * 24 + 9.5, 52, 19, "MCDU " + t, { mcKey(t, true) }) }
        for (i, t) in MCKS.enumerated() { ad(13 + Double(i % 6) * 40 + 17.5, 270 + Double(i / 6) * 23 + 9, 35, 18, "MCDU 키 " + t, { mcKey(t, false) }) }
        for k in 0..<6 { ad(9, 38 + Double(k) * 24, 20, 22, "MCDU 좌측 LSK " + String(k + 1), { mcLsk(0, k) }); ad(247, 38 + Double(k) * 24, 20, 22, "MCDU 우측 LSK " + String(k + 1), { mcLsk(1, k) }) }
    }
}
typealias HotAdd2 = (Object3D, Double, Double, Double, Double, Double, String, ((Bool) -> Void)?) -> HotRec
/// 원본의 mcduHot 전역 함수 (ext/30-mcdu 가 감싸므로 변수)
var mcduHot: (CockpitKit, HotAdd2) -> Void = { c, add in mcduHotBase(c, add) }

func drawBoot(_ b: CkTex, _ t: Double) {
    let g = b.g, gd = st.gt != 0 ? 1 : 0
    let L: [(String, Bool)] = [("ADIRS ALIGN", true), ("FADEC A/B", true), ("GEAR DN LOCKED", gd != 0), ("FUEL " + jsNumberString(jsRound(st.fuel)) + " KG", st.fuel > 500), ("PARK BRK " + (st.brake != 0 ? "SET" : "REL"), true)]
    g.fillStyle = "#020304"; g.fillRect(0, 0, 256, 128); g.textAlign = "left"; g.font = "bold 11px monospace"; g.fillStyle = "#2cff7a"; g.fillText("SELF TEST", 10, 16)
    for (i, l) in L.enumerated() {
        let k = t - 1 - Double(i) * 0.7
        if k > 0 { let ok = k > 0.5; g.fillStyle = !ok ? "#ffb020" : l.1 ? "#2cff7a" : "#ff5a4a"; g.fillText(l.0 + (!ok ? " ..." : l.1 ? "  OK" : "  CHECK"), 10, 38 + Double(i) * 15) }
    }
    g.strokeStyle = "#59636b"; g.lineWidth = 1; g.strokeRect(10, 112, 236, 8); g.fillStyle = "#3dc0ff"; g.fillRect(11, 113, 234 * Swift.min(1, Swift.max(0, (t - 0.8) / 4.4)), 6); b.t.needsUpdate = true
}
final class PWRT { var on = 0.0, t = 0.0, ok = 0.0, bt = -1.0 }
let PWR = PWRT()
func pwrTick(_ dt: Double) {
    if st == nil { return }
    let pw = bat() || gpuOk() || st.cut[0] == 0 || st.cut[1] == 0
    if pw && PWR.on == 0 { PWR.on = 1; PWR.t = 0; PWR.bt = -1 } else if !pw { PWR.on = 0 }
    if PWR.on != 0 { PWR.t += dt }
    let was = PWR.ok; PWR.ok = PWR.on != 0 && PWR.t >= 5.4 ? 1 : 0
    if PWR.ok != 0 && was == 0 && cm != 1 && !st.air && !st.dead { toast("콕핏 부팅 완료 — SELF TEST OK", "g") }
}
func ckPower(_ dt: Double) {
    guard let c = CK else { return }
    let boot = PWR.on != 0 && PWR.ok == 0 && PWR.t > 0.8
    if boot { let f = floor(PWR.t * 12); if f != PWR.bt { PWR.bt = f; drawBoot(c.PWB, PWR.t) } }
    c.PWO.forEach { m in
        m.visible = PWR.ok == 0; let mt = m.material as! MeshBasicMaterial, w: Texture? = boot ? c.PWB.t : nil
        if mt.map !== w { mt.map = w; mt.color.setHex(w != nil ? 0xffffff : 0x020304); mt.needsUpdate = true }
    }
    if PWR.ok == 0 {
        c.GLW.forEach { m in m.opacity = 0 }; c.GL.forEach { m in (m.material as! MeshBasicMaterial).color.setHex(0x0b100d) }; c.ES.forEach { e in (e.lamp.material as! MeshBasicMaterial).color.setHex(0x1a0a08) }
        (c.WM.material as! MeshBasicMaterial).color.setHex(0x3a0c08); (c.CM.material as! MeshBasicMaterial).color.setHex(0x3a2a06); c.WG.forEach { m in (m.material as! MeshBasicMaterial).opacity = 0 }
    }
}
func ckHotTick(_ dt: Double) {
    guard let c = CK, let hs = c.hs else { return }
    for m in hs {
        m.fl = Swift.max(0, m.fl - dt * 3); let t = Swift.max((m === ckHov ? 0.32 : 0) + m.fl * 0.55, m.gd != 0 ? 0.3 + 0.4 * (0.5 + 0.5 * sin(performanceNow() / 170)) : 0)
        let mt = m.material as! MeshBasicMaterial; mt.color.setHex(m.gd != 0 ? 0xffe14a : 0x38e8ff); mt.opacity += (t - mt.opacity) * Swift.min(1, dt * 18)
    }
}
let RC = Raycaster(), RV = Vector2()
var ckHov: HotRec? = nil
final class CkDragT { var id: Int, y: Double, t: Double, k: Int; init(_ id: Int, _ y: Double, _ t: Double, _ k: Int) { self.id = id; self.y = y; self.t = t; self.k = k } }
var ckDrag: CkDragT? = nil
final class CkTapT { var id: Int, x: Double, y: Double, t: Double, o: HotRec, up: Bool?; init(_ id: Int, _ x: Double, _ y: Double, _ t: Double, _ o: HotRec, _ up: Bool?) { self.id = id; self.x = x; self.y = y; self.t = t; self.o = o; self.up = up } }
var CKTP: CkTapT? = nil
var ckTip: El! = nil
func ckPick(_ e: Ev) -> (object: HotRec, point: Vector3)? {
    guard let CK = CK, let hs = CK.hs, cm == 1, !st.dead, CK.G.visible else { return nil }
    let r = R.domElement.getBoundingClientRect(); RV.set((e.clientX - r.left) / r.width * 2 - 1, -((e.clientY - r.top) / r.height) * 2 + 1); RC.setFromCamera(RV, C)
    if let h = RC.intersectObjects(hs, false).first, let o = h.object as? HotRec { return (o, h.point) }
    return nil
}
func ckTipSet(_ e: Ev, _ h: (object: HotRec, point: Vector3)?) {
    ckHov = h?.object; R.domElement.style["cursor"] = h != nil ? "pointer" : ""
    if let h = h { ckTip.textContent = h.object.label; ckTip.style["display"] = "block"; ckTip.style["left"] = jsNumberString(Swift.max(4, Swift.min(innerWidth - ckTip.offsetWidth - 6, e.clientX + 14))) + "px"; ckTip.style["top"] = jsNumberString(e.clientY + 16) + "px" } else { ckTip.style["display"] = "none" }
}
func ckUp(_ e: Ev) {
    if let p = CKTP, p.id == e.pointerId {
        CKTP = nil
        if e.type == "pointerup" && hypot(e.clientX - p.x, e.clientY - p.y, 0) < 10 && performanceNow() - p.t < 600 {
            if let h = ckPick(e), h.object === p.o { snd.initAudio(); let u = p.o; u.fl = 1; if u.split { u.fn?(p.up ?? false) } else { u.fn?(false) } }
        }
    }
    if let d = ckDrag, d.id == e.pointerId { ckDrag = nil }
    if e.pointerType != "mouse" { setTimeout({ ckTipSet(e, nil) }, 700) }
}
func core08_initPointer() {
    let cv = R.domElement
    ckTip = document.createElement("div"); ckTip.style.cssText = "position:fixed;z-index:30;pointer-events:none;padding:3px 8px;border-radius:6px;background:rgba(8,18,26,.92);border:1px solid #38e8ff;color:#bdf4ff;font:700 12px system-ui;display:none;white-space:nowrap"; document.body.appendChild(ckTip)
    addEventListener("pointermove", capture: true) { e in
        if let d = ckDrag {
            if d.id != e.pointerId { return }
            if d.k == 2 { st.trim = cl(d.t - (e.clientY - d.y) * 0.0025, -0.4, 0.4) } else { st.thr = cl(d.t - (e.clientY - d.y) * 0.008, 0, 1) }
            e.stopImmediatePropagation(); return
        }
        if e.target !== cv || e.pointerType != "mouse" { return }
        if cm != 1 { if ckHov != nil { ckTipSet(e, nil) }; return }
        ckTipSet(e, ckPick(e))
    }
    addEventListener("pointerdown", capture: true) { e in
        if e.target !== cv || (e.pointerType == "mouse" && e.button != 0) { return }
        guard let h = ckPick(e) else { return }
        let o = h.object
        if o.drag == 0 { CKTP = CkTapT(e.pointerId, e.clientX, e.clientY, performanceNow(), o, o.split ? o.worldToLocal(h.point.clone()).y > 0 : nil); return }
        e.stopImmediatePropagation(); e.preventDefault(); snd.initAudio()
        o.fl = 1
        if e.pointerType != "mouse" { ckTipSet(e, h) }
        if o.drag != 0 { THT = nil; ckDrag = CkDragT(e.pointerId, e.clientY, o.drag == 2 ? st.trim : st.thr, o.drag); cv.setPointerCapture(e.pointerId); return }
    }
    addEventListener("pointerup", capture: true, ckUp); addEventListener("pointercancel", capture: true, ckUp)
}
