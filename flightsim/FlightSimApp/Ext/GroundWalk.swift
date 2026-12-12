import Foundation

// ext/87-groundwalk.js: 주차 중 지상 걷기(3인칭 / 1인칭)
/* ===== 주차 중 지상 걷기(3인칭 / 1인칭) =====
 - 기체가 지상에 멈춰 있을 때만(속도 거의 0) 툴바 '걷기' 버튼으로 켬: 3인칭 → 1인칭 → 끔.
 - 걷는 사람은 기존 mkPerson(지상 작업자와 같은 인물·보행 동작, 82-people 이 3D 인체로 바꿔 줌)을 그대로 씀.
   충돌도 기존 pplClip(장애물·엔진·동체) 그대로.
 - 이동: WASD/방향키(Shift 빠르게), 모바일은 객실 걷기와 같은 조이스틱. 시선은 화면 끌기.
 - 기체가 움직이기 시작하거나(지상 이동·이륙) 객실 시점을 켜면 자동으로 끄고 원래 시점으로 돌아감.
 - 기존 코드는 camU 를 감싸기만 함. ?nogwalk 로 끄기. */

/// window.GW  (on: 0/1/2 — 끔/3인칭/1인칭)
final class GWT {
    var k = 0, av: PersonGroup? = nil, yaw = 0.0, pit = -0.15, pos = Vector3(), fp = false
    var on: Bool { return k != 0 }
    func set(_ v: Double) { GWK.set(Int(v)) }
}
var GW: GWT? = nil

enum GWK {
    static var btn: El? = nil
    static var dragD: (x: Double, y: Double)? = nil
    static let E = Euler(), T = Vector3()
    static var GWv: GWT { return GW! }

    static func parked() -> Bool {
        if CABV != nil { return CAB.parked() }
        return st != nil && !st.air && !st.dead && st.v.length() < 0.6
    }
    static func gy(_ x: Double, _ z: Double) -> Double { if st != nil, let g = st.gate { return g.el }; return Swift.max(0, terrain(x, z)) }
    static func avatar() -> PersonGroup {
        if let a = GWv.av, a.parent != nil { return a }
        let w = mkPerson(["vest": 0xeef1f5, "shirt": 0xeef1f5]); w.userData["gw"] = 1; GWv.av = w; return w
    }
    static func start() {
        P.updateMatrixWorld(true)
        // 기체 왼쪽(앞문 쪽) 바깥에서 시작: 동체 반지름 + 3m
        let r = acRad(-6) + 3, p = fus.localToWorld(Vector3(-r, 0, -6))
        let w = avatar(); w.position.set(p.x, gy(p.x, p.z), p.z); w.visible = true
        // 기체 쪽을 보게
        let dx = P.position.x - p.x, dz = P.position.z - p.z; GWv.yaw = atan2(-dx, -dz); w.rotation.y = GWv.yaw; GWv.pit = -0.15
    }
    static func set(_ k0: Int) {
        var k = k0
        if k != 0 && !parked() { toast("기체가 지상에 멈춰 있을 때만 걸을 수 있어요", "w"); k = 0 }
        if k != 0 && CABV != nil && CAB.CV.on { CAB.setOn(0) }
        let was = GWv.on; GWv.k = k; GWv.fp = k == 2
        if k != 0 && !was { start() }; if k == 0, let a = GWv.av { a.visible = false }
        if CABV != nil { if k == 0 { for c in CAB.WK.keys { CAB.WK[c] = false } }; CAB.walkUI() }
        if let b = btn { b.classList.toggle("on", k != 0); b.textContent = ["걷기", "걷기·3인칭", "걷기·1인칭"][k] }
        toast(k != 0 ? (k == 1 ? "지상 걷기 — 3인칭 (WASD/방향키, Shift 빠르게, 끌어서 둘러보기)" : "지상 걷기 — 1인칭") : (was ? "걷기 끔 — 원래 시점" : ""))
    }
    /* 조종사 복장: 3D 인체로 바뀐 뒤 한 번 — 작업자 장비(안전모·귀마개) 숨김, 반사띠 없앰,
       흰 셔츠·남색 바지·검은 구두 + 정모(남색·검은 챙·금색 띠), 넥타이, 견장(검정 바탕 금줄 4개). 장식은 몸 표면을 광선으로 찾아 붙임. */
    static func dress(_ w: PersonGroup) {
        guard let st_ = w.userData["ppl"] as? PplState, w.userData["gwDressed"] == nil else { return }
        w.userData["gwDressed"] = 1
        w.traverse { o in if o.userData["pplGear"] != nil { o.visible = false } }
        let sk = st_.sk, U = sk.material.userData["u"] as? [String: UniformValue]
        if let U = U {
            (U["uVest"]!.value as! Color).set(0xeef1f5); (U["uShirt"]!.value as! Color).set(0xeef1f5); (U["uPants"]!.value as! Color).set(0x1a2132)
            (U["uBoot"]!.value as! Color).set(0x0b0c0e); (U["uRefl"]!.value as! Color).set(0xeef1f5)
        }
        w.updateMatrixWorld(true); var bones: [String: Bone] = [:]; for b in sk.skeleton.bones { bones[b.name] = b }
        typealias V = Vector3
        func loc(_ b: Bone) -> V { return w.worldToLocal(b.getWorldPosition(V())) }
        let rc = Raycaster()
        func hit(_ o: V, _ d: V) -> V? {
            rc.set(w.localToWorld(o.clone()), d.clone().transformDirection(w.matrixWorld))
            if let h = rc.intersectObject(sk, false).first { return w.worldToLocal(h.point.clone()) }; return nil
        }
        let navy = MeshStandardMaterial(["color": 0x141b2b, "roughness": 0.7]), blk = MeshStandardMaterial(["color": 0x0a0a0c, "roughness": 0.35, "metalness": 0.2])
        let gold = MeshStandardMaterial(["color": 0xc9a227, "roughness": 0.35, "metalness": 0.8]), tieM = MeshStandardMaterial(["color": 0x182238, "roughness": 0.6])
        func put(_ m: Object3D, _ bn: String) { w.add(m); m.updateMatrixWorld(true); if let b = bones[bn] { _ = b.attach(m) } }
        // 정모: 머리 꼭대기(위에서 아래로 광선)
        if let hb = bones["Head"] {
            let hp = loc(hb); let top = hit(V(hp.x, hp.y + 1, hp.z), V(0, -1, 0)) ?? V(hp.x, hp.y + 0.2, hp.z)
            let cap = Group(); let cr = Mesh(CylinderGeometry(0.125, 0.104, 0.07, 24), navy); cr.position.y = 0.005; cap.add(cr)
            let tp = Mesh(CylinderGeometry(0.142, 0.13, 0.022, 28), navy); tp.position.set(0, 0.046, 0.012); tp.scale.z = 1.08; cap.add(tp)
            let bd = Mesh(CylinderGeometry(0.106, 0.106, 0.028, 24, 1, true), blk); bd.position.y = -0.02; cap.add(bd)
            let gl = Mesh(TorusGeometry(0.104, 0.004, 6, 28), gold); gl.rotation.x = Double.pi / 2; gl.position.y = -0.006; cap.add(gl)
            let vs = Mesh(CylinderGeometry(0.1, 0.1, 0.008, 20, 1, false, Double.pi * 0.5, Double.pi), blk); vs.position.set(0, -0.034, -0.045); vs.rotation.x = -0.32; vs.scale.set(1, 1, 0.75); cap.add(vs)
            let bdg = Mesh(BoxGeometry(0.035, 0.028, 0.006), gold); bdg.position.set(0, 0.005, -0.112); cap.add(bdg)
            cap.position.set(top.x, top.y - 0.035, top.z + 0.008); put(cap, "Head")
        }
        // 넥타이: 목 아래에서 늘어뜨림 — 가슴 가운데 오목한 곳은 건너뛰고(좌우 몇 점 중 가장 앞), 가장 튀어나온 곳 아래로는 수직으로
        if let nk = bones["neck_01"] ?? bones["spine_03"] {
            let np = loc(nk); var pts: [V] = []; var zmin = 1e9
            for k in 0...18 {
                let y = np.y - 0.035 - Double(k) * 0.02; var zf: Double? = nil
                for x in [-0.035, 0, 0.035] { if let h = hit(V(x, y, -1), V(0, 0, 1)), zf == nil || h.z < zf! { zf = h.z } }
                guard let zz = zf else { continue }
                zmin = Swift.min(zmin, zz); pts.append(V(0, y, zmin - 0.01 - Swift.min(1, Double(pts.count) / 4) * 0.03))
            }
            var k = 0
            while k + 1 < pts.count {
                let a = pts[k], b = pts[k + 1], t = Double(k) / Double(pts.count - 1), wdt = k < 2 ? 0.032 : 0.045 + t * 0.03, len = a.distanceTo(b) + 0.006
                let m = Mesh(BoxGeometry(wdt, len, 0.008), tieM); m.position.copy(a).add(b).multiplyScalar(0.5); m.rotation.x = atan2(a.z - b.z, a.y - b.y); if k == pts.count - 2 { m.scale.x = 0.7 }
                put(m, m.position.y > np.y - 0.16 ? "spine_03" : "spine_02"); k += 1
            }
            if pts.count > 1 {
                let tip = pts[pts.count - 1], tg = Mesh(CylinderGeometry(0.038, 0.0, 0.045, 4, 1), tieM); tg.rotation.y = Double.pi / 4; tg.scale.set(1, 1, 0.2); tg.position.set(0, tip.y - 0.02, tip.z); put(tg, "spine_02")
            }
        }
        // 견장: 어깨 위(위에서 아래로 광선)
        for sd in ["l", "r"] {
            guard let ua = bones["upperarm_" + sd], let cl = bones["clavicle_" + sd] else { continue }
            let a = loc(cl), b = loc(ua), x = a.x + (b.x - a.x) * 0.75, z = a.z + (b.z - a.z) * 0.75
            guard let h = hit(V(x, b.y + 1, z), V(0, -1, 0)) else { continue }
            let g = Group(); let base = Mesh(BoxGeometry(0.11, 0.008, 0.05), blk); g.add(base)
            for k in 0..<4 {
                let st2 = Mesh(BoxGeometry(0.006, 0.003, 0.046), gold); st2.position.set((Double(k) - 1.5) * 0.014 * jsSign(x) + jsSign(x) * 0.02, 0.005, 0); g.add(st2)
            }
            g.position.set(x, h.y + 0.016, h.z); g.rotation.z = -jsSign(x) * 0.32; put(g, "clavicle_" + sd)
        }
    }
    static func tick(_ dt0: Double) {
        let dt = Swift.min(dt0 == 0 ? 0.016 : dt0, 0.05)
        if let a = GWv.av, a.userData["ppl"] != nil, a.userData["gwDressed"] == nil { dress(a) }
        let W = CABV != nil; let K_ = W ? CAB.WK : [:]; let Jx = W ? CAB.WJx : 0.0, Jy = W ? CAB.WJy : 0.0
        guard let w = GWv.av else { return }
        var f = 0.0, s = 0.0
        if K_["KeyW"] == true || K_["ArrowUp"] == true { f += 1 }; if K_["KeyS"] == true || K_["ArrowDown"] == true { f -= 1 }
        if K_["KeyD"] == true || K_["ArrowRight"] == true { s += 1 }; if K_["KeyA"] == true || K_["ArrowLeft"] == true { s -= 1 }
        f += -Jy; s += Jx
        let m = hypot(f, s, 0); if m > 1 { f /= m; s /= m }
        let sp = K_["ShiftLeft"] == true || K_["ShiftRight"] == true ? 4.2 : 1.5, y = GWv.yaw
        let dx = (-sin(y) * f + cos(y) * s) * sp * dt, dz = (-cos(y) * f - sin(y) * s) * sp * dt
        if dx != 0 || dz != 0 { w.position.x += dx; w.position.z += dz; w.rotation.y = atan2(-dx, -dz); pplClip(w) }
        w.position.y = gy(w.position.x, w.position.z)
        // 기체에서 너무 멀어지지 않게(600m)
        let ox = w.position.x - P.position.x, oz = w.position.z - P.position.z, d = hypot(ox, oz, 0)
        if d > 600 { w.position.x = P.position.x + ox / d * 600; w.position.z = P.position.z + oz / d * 600 }
    }
}

func ext87_initGroundWalk() {
    if rxT("[?&]nogwalk", Query.search) { return }
    GW = GWT()
    let _camU = camUHook
    camUHook = { dt in
        let g = GWK.GWv
        if !g.on { _camU(dt); return }
        if !GWK.parked() || fc != 0 || (st != nil && st.dead) { GWK.set(0); toast("기체가 움직여 걷기를 끝냈어요 — 조종하세요", "w"); _camU(dt); return }
        let cm0 = cm; cm = 0; _camU(dt); cm = cm0
        if let ck = CK { ck.G.visible = false }; fus.visible = true
        GWK.tick(dt); let w = g.av!; w.visible = !g.fp
        let asp = innerWidth / innerHeight
        if g.fp {
            C.position.set(w.position.x, w.position.y + 1.62, w.position.z); GWK.E.set(g.pit, g.yaw, 0, .YXZ); C.quaternion.setFromEuler(GWK.E); camProj(asp < 1.2 ? 80 : 66, 0.05)
        } else {
            let dist = 4.2, h = 1.4, cp = cos(g.pit), sp = sin(g.pit)
            GWK.T.set(w.position.x, w.position.y + h, w.position.z)
            C.position.set(GWK.T.x + sin(g.yaw) * cp * dist, GWK.T.y - sp * dist + 0.4, GWK.T.z + cos(g.yaw) * cp * dist)
            let gg = GWK.gy(C.position.x, C.position.z) + 0.3; if C.position.y < gg { C.position.y = gg }
            C.up.set(0, 1, 0); C.lookAt(GWK.T); camProj(asp < 1.2 ? 72 : 60, 0.1)
        }
    }
    /* 끌어서 둘러보기 */
    R.domElement.addEventListener("pointerdown", capture: true) { e in
        if !GWK.GWv.on { return }; GWK.dragD = (e.clientX, e.clientY); e.stopImmediatePropagation()
    }
    addEventListener("pointermove", capture: true) { e in
        let g = GWK.GWv; guard g.on, let d = GWK.dragD else { return }
        g.yaw -= (e.clientX - d.x) * 0.005; g.pit = Swift.max(-1.2, Swift.min(g.fp ? 1.1 : 0.5, g.pit - (e.clientY - d.y) * 0.004)); GWK.dragD = (e.clientX, e.clientY); e.stopImmediatePropagation()
    }
    addEventListener("pointerup", capture: true) { _ in GWK.dragD = nil }
    /* 툴바 버튼(주차 중에만 보임) */
    do {
        let st_ = document.createElement("style")
        let svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='#000' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'><circle cx='13' cy='4' r='2'/><path d='M9 21l2-6 3 3v3M8 12l3-4 3 2 3 1M11 8l1 7'/></svg>"
        st_.textContent = "[data-ic=\"walk\"]{--m:url(\"data:image/svg+xml," + encodeURIComponent(svg) + "\")}"; document.head.appendChild(st_)
        if let tb = document.getElementById("tb") {
            let b = document.createElement("button"); GWK.btn = b; b.id = "tbwalk"; b.title = "지상 걷기 (주차 중: 3인칭 → 1인칭 → 끔)"; b.textContent = "걷기"; b.dataset["ic"] = "walk"; b.style["display"] = "none"
            b.onclick = { _ in GWK.set((GWK.GWv.k + 1) % 3) }
            tb.insertBefore(b, document.getElementById("tbcab") ?? document.getElementById("tbzi"))
        }
        _ = setInterval({ guard let b = GWK.btn else { return }; let ok = st != nil && GWK.parked(); b.style["display"] = ok || GWK.GWv.on ? "" : "none" }, 500)
    }
    // 기체가 다시 만들어지면 끔
    let _b = build; build = { if GWK.GWv.on { GWK.set(0) }; if let a = GWK.GWv.av { a.visible = false }; _b() }
}
