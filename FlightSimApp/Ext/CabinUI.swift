import Foundation

// ext/84-cabin.js (4/4 뒷부분): 객실 시점(카메라·창 가리기·날개 자르기), 걷기, 툴바 버튼, camU/build/pplClip/pplTick 감싸기
struct CabSCam { var pos: Vector3, yaw: Double, pit: Double }

final class CabWCL {
    var L: [Plane] = [Plane(Vector3(-1, 0, 0), 0), Plane(Vector3(1, 0, 0), 0), Plane(Vector3(0, -1, 0), 0)]
    var W: [Plane] = []
    var mats: [Material] = []
    var fus: Object3D? = nil
    var spr: [Object3D] = []
    var k = 0
    init() { W = L.map { $0.clone() } }
}

extension CAB {
    static var hidden: [Object3D] = []
    static var btn: El? = nil
    static var JOY: El? = nil
    static var WK: [String: Bool] = [:]
    static var WJx = 0.0, WJy = 0.0
    static let WCL = CabWCL()
    static var dragD: (x: Double, y: Double)? = nil
    static var tapP: (x: Double, y: Double, t: Double)? = nil

    static func isIn(_ o: Object3D, _ G: Object3D?) -> Bool { var q: Object3D? = o; while let n = q { if n === G { return true }; q = n.parent }; return false }

    /* ---------- 객실 시점 ---------- */
    static func exteriorWin(_ on: Bool) {   // 바깥 창(가짜 실내 그림) 숨김/복원
        if on {
            hidden = []
            fus.traverse { o in
                guard let m = o as? Mesh, o.visible, !isIn(o, CV.G) else { return }
                let g = m.geometry; let p = g.attributes["position"]; var hide = g.attributes["aWl"] != nil
                // 창 둘레 원판(실링·프레임, 가운데가 막힌 것): 첫 줄 21개 정점이 모두 한 점(중심)
                if !hide, let p = p, p.count == 63 {
                    hide = true
                    for i in 1..<21 { if abs(p.getX(i) - p.getX(0)) + abs(p.getY(i) - p.getY(0)) + abs(p.getZ(i) - p.getZ(0)) > 1e-6 { hide = false; break } }
                }
                if hide { o.visible = false; hidden.append(o) }
            }
        } else { for o in hidden { o.visible = true }; hidden = [] }
    }
    @discardableResult static func ensure() -> Bool {
        if CV.G == nil || CV.fus !== fus || CV.G!.parent == nil {
            if let g = CV.G, let p = g.parent { p.remove(g) }
            _ = make()
        }
        return true
    }
    static func seatCam() -> CabSCam? {
        guard let _ = CV.G else { return nil }
        if CV.seat == 3 { return walkCam() }
        let E = CV.E1
        let eco = CV.rows.filter { !$0.b }; var zr = eco.isEmpty ? CV.rows[0] : eco[0]
        if !eco.isEmpty { for b in eco.dropFirst() { if abs(b.z) < abs(zr.z) { zr = b } } }
        let zMid = zr.z
        if CV.seat == 1 {
            let xs = CV.seats.filter { !$0.b && abs($0.z - zMid) < 0.01 }.map { $0.x }.sorted(), xw = xs.count > 1 ? xs[1] : (xs.first ?? 0)
            return CabSCam(pos: Vector3(xw, CV.yF + 1.16, zMid + 0.12), yaw: 0.95, pit: -0.1)
        }
        let ax = E.aisles.isEmpty ? 0 : E.aisles[0], zf = CV.ZF ?? CV.Z0
        return CabSCam(pos: Vector3(ax, CV.yF + 1.62, zf + (zf > CV.Z0 + 0.1 ? 0.3 : 0.55)), yaw: Double.pi, pit: -0.12)
    }
    static func setOn(_ k: Int) {
        CV.seat = k; CV.on = k != 0
        if CV.on {
            if !ensure() { CV.on = false; CV.seat = 0 }
            else { CV.G!.visible = true; exteriorWin(true); CV.ly = 0; CV.lp = 0; CV.pax = -1; if k == 3 { walkStart() } }
        } else {
            if let g = CV.G { g.visible = false }; exteriorWin(false); wingClip(false)
        }
        if let b = btn { b.classList.toggle("on", CV.on); b.textContent = ["객실", "객실·창가", "객실·통로", "객실·걷기"][CV.seat] }
        walkUI()
        toast(CV.on ? (CV.seat == 1 ? "객실 시점 — 창가석 (끌어서 둘러보기)" : CV.seat == 3 ? "객실 걷기 — WASD/방향키로 이동, Shift 빠르게, 끌어서 둘러보기" : "객실 시점 — 통로") : "객실 시점 끔")
    }
    /* 날개 상자가 객실 바닥 위로 살짝 솟는 부분: 객실 시점일 때만 동체 안·바닥 위 영역에서 잘라냄(바깥에서 보이는 날개는 그대로).
     clipIntersection: 세 평면 모두의 음(−)쪽 = |x|<동체 폭 && y>바닥 인 곳만 잘림. 끌 때는 평면을 멀리 보내(다시 컴파일 없이) 아무것도 안 자름. */
    static func hwMax() -> Double { return CV.s != 0 ? acRad(0) * CV.s : 2 }
    static func wingClip(_ on: Bool) {
        guard let G = CV.G else { return }
        if WCL.fus !== fus {
            WCL.fus = fus; WCL.mats = []; G.updateMatrixWorld(true)
            let inv = Matrix4().copy(G.matrixWorld).invert(), v = Vector3(), W = hwMax() + 0.1
            R.localClippingEnabled = true
            P.traverse { o in
                guard let me = o as? Mesh, !(o is InstancedMesh), let p = me.geometry.attributes["position"] else { return }
                var q: Object3D? = o; while let n = q { if n === G || n === fus { return }; q = n.parent }
                let m = Matrix4().multiplyMatrices(inv, o.matrixWorld); var hit = false; var i = 0
                while i < p.count && !hit {
                    v.fromBufferAttribute(p, i).applyMatrix4(m)
                    if abs(v.x) < W && v.y > CV.yF + 0.005 && v.y < CV.yF + 2.6 && v.z > CV.Z0 && v.z < CV.Z1 { hit = true }
                    i += 1
                }
                if hit {
                    for mt in me.materials {
                        if mt.clippingPlanes == nil { mt.clippingPlanes = WCL.W; mt.clipIntersection = true; mt.needsUpdate = true }
                        if !WCL.mats.contains(where: { $0 === mt }) { WCL.mats.append(mt) }
                    }
                }
            }
        }
        let W = hwMax() + 0.1
        // 평면(객실 좌표): x > −W, x < W, y > 바닥(+.004)
        WCL.L[0].set(Vector3(1, 0, 0), W); WCL.L[0].negate()
        WCL.L[1].set(Vector3(1, 0, 0), -W)
        WCL.L[2].set(Vector3(0, -1, 0), on ? CV.yF + 0.004 : 1e6)
        G.updateMatrixWorld(true)
        for (i, p) in WCL.L.enumerated() { WCL.W[i].copy(p).applyMatrix4(G.matrixWorld) }
        // 날개·꼬리 불빛 번짐(스프라이트)은 화면을 향한 큰 사각형이라 객실 안까지 들어와 뿌옇게 보임 → 객실 시점일 때만 카메라 레이어에서 뺌
        if on {
            let kk = WCL.k; WCL.k += 1
            if kk % 30 == 0 {
                P.traverse { o in
                    if !(o is Sprite) { return }
                    var q: Object3D? = o; while let n = q { if n === G { return }; q = n.parent }
                    if o.layers.mask == 1 { o.layers.set(30); WCL.spr.append(o) }
                }
            }
        } else if !WCL.spr.isEmpty { for o in WCL.spr { o.layers.set(0) }; WCL.spr = []; WCL.k = 0 }
    }

    /* ===== 오토파일럿 중 객실 걷기(서서 돌아다니기) =====
     - 객실 버튼: 창가 → 통로 → (오토파일럿 켜져 있으면) 걷기 → 끔. 오토파일럿이 꺼지면 통로 시점으로 돌아감.
     - 이동: WASD/방향키(Shift 빠르게), 모바일은 왼쪽 아래 조이스틱. 시선은 화면 끌기.
     - 충돌: 좌석 줄 근처에서는 통로 안에서만, 줄 사이가 넓은 곳(앞·뒤 구역, 등급 경계)은 측벽까지. 화장실·갤리 칸은 들어가지 않음. */
    static func apOn() -> Bool { return ap != nil && ap.on != 0 }
    // 주차 중: 지상·정지(속도 거의 0)·생존 — 이때도 객실을 걸어 다닐 수 있음
    static func parked() -> Bool { return st != nil && !st.air && !st.dead && !st.ej && st.v.length() < 0.6 }
    static func walkAllowed() -> Bool { return apOn() || parked() || NETGuestOn() }
    static func walkStart() {
        let zf = CV.ZF ?? CV.Z0, z0 = zf + (zf > CV.Z0 + 0.1 ? 0.3 : 0.55), r = CV.rows.first
        let A = (r != nil && r!.b ? CV.B1 : CV.E1).aisles
        CV.wx = A.isEmpty ? 0 : A[0]; CV.wz = z0; CV.wy = Double.pi; CV.ly = 0; CV.lp = 0
        if !walkOK(CV.wx, CV.wz) {
            var best: (Double, Double)? = nil; var bd = 1e9
            var z = CV.Z0
            while z < CV.Z1 {
                var x = -2.5
                while x <= 2.5 { if walkOK(x, z) { let d = hypot(x - CV.wx, z - CV.wz, 0); if d < bd { bd = d; best = (x, z) } }; x += 0.05 }
                z += 0.1
            }
            if let b = best { CV.wx = b.0; CV.wz = b.1 }
        }
    }
    static func walkOK(_ x: Double, _ z: Double) -> Bool {
        let ZF = CV.ZF ?? CV.Z0, ZA = CV.ZA ?? CV.Z1, lo = ZF > CV.Z0 + 0.1 ? ZF - 0.6 : CV.Z0 + 0.35, hi = ZA < CV.Z1 - 0.1 ? ZA + 0.68 : CV.Z1 - 0.35
        if z < lo || z > hi { return false }
        if abs(x) > CV.hw(z, CV.yF + 1.0) - 0.45 { return false }
        var r: CabRow? = nil; var dm = 1e9
        for q in CV.rows { let d = abs(q.z - z); if d < dm { dm = d; r = q } }
        guard let rr = r, dm <= 0.55 else { return true }
        let A = (rr.b ? CV.B1 : CV.E1).aisles, hw = rr.b ? 0.15 : 0.12
        for a in A { if abs(x - a) < hw { return true } }
        return false
    }
    static func walkTick(_ dt0: Double) {
        let dt = Swift.min(dt0 == 0 ? 0.016 : dt0, 0.05); var f = 0.0, s = 0.0
        if WK["KeyW"] == true || WK["ArrowUp"] == true { f += 1 }; if WK["KeyS"] == true || WK["ArrowDown"] == true { f -= 1 }
        if WK["KeyD"] == true || WK["ArrowRight"] == true { s += 1 }; if WK["KeyA"] == true || WK["ArrowLeft"] == true { s -= 1 }
        f += -WJy; s += WJx
        let m = hypot(f, s, 0); if m > 1 { f /= m; s /= m }
        let sp = (WK["ShiftLeft"] == true || WK["ShiftRight"] == true ? 2.2 : 1.25), yaw = CV.wy + CV.ly
        let fx = -sin(yaw), fz = -cos(yaw), rx = cos(yaw), rz = -sin(yaw), dx = (fx * f + rx * s) * sp * dt, dz = (fz * f + rz * s) * sp * dt
        if walkOK(CV.wx + dx, CV.wz + dz) { CV.wx += dx; CV.wz += dz } else if walkOK(CV.wx + dx, CV.wz) { CV.wx += dx } else if walkOK(CV.wx, CV.wz + dz) { CV.wz += dz }
        let v = Swift.min(1, hypot(dx, dz, 0) / dt / 1.25); CV.wv += (v - CV.wv) * Swift.min(1, dt * 8); CV.wt += dt * (6 + 4 * CV.wv) * CV.wv
    }
    static func walkCam() -> CabSCam {
        let b = sin(CV.wt * 2) * 0.022 * CV.wv
        return CabSCam(pos: Vector3(CV.wx + sin(CV.wt) * 0.012 * CV.wv, CV.yF + 1.62 + b, CV.wz), yaw: CV.wy, pit: -0.05)
    }
    static func walkInput() -> Bool { return (CV.on && CV.seat == 3) || (GW?.on ?? false) }
    // 모바일 조이스틱(걷기 모드에서만 보임)
    static func walkUI() {
        let on = walkInput()
        if on && JOY == nil {
            let J = document.createElement("div"); JOY = J; J.id = "cabjoy"
            J.style.cssText = "position:fixed;left:22px;bottom:96px;width:120px;height:120px;border-radius:50%;background:rgba(20,24,30,.28);border:2px solid rgba(255,255,255,.35);z-index:40;touch-action:none;display:none"
            let k = document.createElement("div"); k.style.cssText = "position:absolute;left:38px;top:38px;width:44px;height:44px;border-radius:50%;background:rgba(255,255,255,.55);pointer-events:none"
            J.appendChild(k); document.body.appendChild(J)
            var id: Int? = nil
            let mv: (Ev) -> Void = { e in
                let r = J.getBoundingClientRect(); var x = (e.clientX - r.left - 60) / 46, y = (e.clientY - r.top - 60) / 46
                let m = hypot(x, y, 0); if m > 1 { x /= m; y /= m }
                WJx = x; WJy = y; k.style["transform"] = "translate(" + jsNumberString(x * 38) + "px," + jsNumberString(y * 38) + "px)"
            }
            J.addEventListener("pointerdown") { e in id = e.pointerId; J.setPointerCapture(e.pointerId); mv(e); e.stopPropagation() }
            J.addEventListener("pointermove") { e in if e.pointerId == id { mv(e); e.stopPropagation() } }
            let up: (Ev) -> Void = { e in if e.pointerId != id { return }; id = nil; WJx = 0; WJy = 0; k.style["transform"] = "" }
            J.addEventListener("pointerup", up); J.addEventListener("pointercancel", up)
        }
        if let J = JOY { J.style["display"] = on && matchMedia("(pointer:coarse)") ? "block" : "none" }
        if !on { WJx = 0; WJy = 0; for k in WK.keys { WK[k] = false } }
    }

    // 짧게 눌렀을 때(끌지 않음) 좌석 화면 조작
    static func tap(_ x: Double, _ y: Double) {
        guard let ife = CV.ife else { return }
        let cvs = R.domElement, r = cvs.getBoundingClientRect(), rc = Raycaster(); rc.far = 4
        let nd = Vector2((x - r.left) / r.width * 2 - 1, -((y - r.top) / r.height * 2 - 1))
        C.updateMatrixWorld(true); CV.G!.updateMatrixWorld(true); rc.setFromCamera(nd, C)
        var objs: [Object3D] = []; if let f = ife.faceIM { objs.append(f) }; for (_, v) in ife.scr { objs.append(v) }
        let hits = rc.intersectObjects(objs, false)
        for h in hits { if CV.ifeTap(h) { return } }
    }

    static func ext84_initCabin() {
        if rxT("[?&]nocabin", Query.search) { return }
        if CABV == nil { CABV = CABVT() }
        CV.abd = 1
        // 기체가 다시 만들어지면 다음 진입 때 새로 만든다 (원본: build 를 감쌈)
        let _b = build; build = { _b(); if CV.on { setOn(0) }; CV.G = nil }
        // 객실 승무원은 지상 인물 충돌(장애물·동체 밀어내기)에서 뺌
        let _pc = pplClipHook; pplClipHook = { w in if w.userData["cab"] != nil { return }; _pc(w) }
        // 승무원 팔 자세: 지상 인물 보행 동작(pplTick) 뒤에 짐칸 쪽 팔만 옆·위로 들어 올리고 다시 뼈에 맞춤
        let _pt = pplTickHook
        pplTickHook = { dt in
            _pt(dt); if BST.crew.isEmpty { return }
            let PE = PEOPLE
            for c in BST.crew {
                if c.r == 0 || !c.w.visible { continue }; guard let u = c.w.p else { continue }
                guard let a = u.arms.first(where: { $0.s == c.armS }) else { continue }
                let r = c.r; func L(_ x: Double, _ y: Double) -> Double { return x + (y - x) * r }
                a.sh.rotation.x = L(a.sh.rotation.x, 0.55); a.sh.rotation.z = L(a.sh.rotation.z, c.armS * CV.abd * 2.35); a.el.rotation.x = L(a.el.rotation.x, 0.35)
                u.hd.rotation.x = L(u.hd.rotation.x, -0.3); u.hd.rotation.y = L(u.hd.rotation.y, c.armS * CV.abd * -0.25 * 0); u.tor.rotation.z = L(u.tor.rotation.z, -c.armS * CV.abd * 0.06)
                if c.w.userData["ppl"] != nil { PE._sync(c.w) }
            }
        }
        // camU 감싸기
        let _camU = camUHook
        camUHook = { dt in
            binState(dt)
            let ok = CV.on && fc == 0 && st != nil && !st.dead && !(pil != nil && cm == 3)
            if !ok { if CV.on && st != nil && st.dead { setOn(0) }; _camU(dt); return }
            let cm0 = cm; cm = 0; _camU(dt); cm = cm0
            if CV.fus !== fus && !ensure() { return }
            if let ck = CK { ck.G.visible = false }; fus.visible = true; CV.G!.visible = true
            wingClip(true)
            facTick(dt)
            let pn = paxNow(); if pn != CV.pax { setPax(pn) }
            cabLight(dt)
            if CV.seat == 3 {
                if !walkAllowed() {
                    let why = apOn() || !st.air ? "기체가 움직여" : "오토파일럿이 꺼져"
                    setOn(0); toast(why + " 원래 시점으로 돌아왔어요 — 조종하세요", "w"); _camU(dt); return
                } else { walkTick(dt) }
            }
            guard let sc = seatCam() else { return }
            P.updateMatrixWorld(true); C.position.copy(CV.G!.localToWorld(sc.pos.clone()))
            E.set(sc.pit + CV.lp, sc.yaw + CV.ly, 0, .YXZ); C.quaternion.copy(P.quaternion).multiply(Q.setFromEuler(E))
            let asp = innerWidth / innerHeight; camProj(asp < 1.2 ? 82 : 68, 0.05)
        }
        /* 끌어서 둘러보기(객실 시점에서만; 비행 조종 드래그 대신) */
        R.domElement.addEventListener("pointerdown", capture: true) { e in
            if !CV.on { return }; dragD = (e.clientX, e.clientY); tapP = (e.clientX, e.clientY, performanceNow()); e.stopImmediatePropagation()
        }
        addEventListener("pointermove", capture: true) { e in
            guard CV.on, let d = dragD else { return }
            CV.ly = CV.seat == 3 ? CV.ly - (e.clientX - d.x) * 0.004 : Swift.max(-2.6, Swift.min(2.6, CV.ly - (e.clientX - d.x) * 0.004))
            CV.lp = Swift.max(-1, Swift.min(0.9, CV.lp - (e.clientY - d.y) * 0.004)); dragD = (e.clientX, e.clientY); e.stopImmediatePropagation()
        }
        addEventListener("pointerup", capture: true) { e in
            if let t = tapP, CV.on, performanceNow() - t.t < 450, hypot(e.clientX - t.x, e.clientY - t.y, 0) < 8 { tap(e.clientX, e.clientY) }
            tapP = nil; dragD = nil
        }
        /* 툴바 버튼 */
        do {
            let st_ = document.createElement("style")
            let svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='#000' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><path d='M7 4v9a2 2 0 002 2h7l2 5M7 13h8M9 4h0M16 15v-3a1 1 0 00-1-1H9'/></svg>"
            st_.textContent = "[data-ic=\"seat\"]{--m:url(\"data:image/svg+xml," + encodeURIComponent(svg) + "\")}"; document.head.appendChild(st_)
            if let tb = document.getElementById("tb") {
                let b = document.createElement("button"); btn = b; b.id = "tbcab"; b.title = "객실 시점 (창가석 → 통로 → 끔)"; b.textContent = "객실"; b.dataset["ic"] = "seat"
                b.onclick = { _ in
                    if let g = GW, g.on { g.set(0) }
                    if fc != 0 && CV.seat == 0 { fcT() }
                    setOn(CV.seat == 2 && walkAllowed() ? 3 : CV.seat >= 2 ? 0 : CV.seat + 1)
                }
                tb.insertBefore(b, document.getElementById("tbzi"))
            }
        }
        let KS: Set<String> = ["KeyW", "KeyA", "KeyS", "KeyD", "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", "ShiftLeft", "ShiftRight"]
        addEventListener("keydown", capture: true) { e in
            if !walkInput() || !KS.contains(e.code) { return }
            if let t = e.target, t.tagName == "INPUT" || t.tagName == "TEXTAREA" { return }
            WK[e.code] = true; e.preventDefault(); e.stopImmediatePropagation()
        }
        addEventListener("keyup", capture: true) { e in
            if KS.contains(e.code) && WK[e.code] == true { WK[e.code] = false; if walkInput() { e.stopImmediatePropagation() } }
        }
        addEventListener("blur") { _ in for k in WK.keys { WK[k] = false } }
        // 지도 화면(IFE) 1초마다 다시 그리기
        _ = setInterval({
            guard CV.on, let X = IFEXv, let c = X.map.canvas else { return }
            drawMap(c.getContext("2d"), Double(c.width), Double(c.height)); X.map.needsUpdate = true
        }, 1000)
        print("[cabin] 객실 모듈")
    }
}
