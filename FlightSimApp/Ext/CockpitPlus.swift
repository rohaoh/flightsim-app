import Foundation
// 주의: 원본 window.CKP(86) 는 코어의 전역 let CKP(체크리스트 단계)와 이름이 겹쳐 Swift 에서는 CKPX 로 둔다

// ext/86-cockpit-plus.js: 조종석 실내 개선(겉모습)
/* ===== 조종석 실내 개선(겉모습) =====
 - 기존 3D 조종석(buildCockpit)은 그대로 두고, 만든 직후 덧붙인다. 조작(레이캐스트 버튼·계기)은 건드리지 않음.
 1) 조종사 좌석: 상자 모양 → 조형 좌석(받침 기둥·바닥 레일·조절 레버, 등판 곡면·옆 받침, 머리 받침, 양쪽 팔걸이, 양털 커버, 5점식 벨트·버클, 뒤 덮개·주머니).
    기존 좌석 상자는 숨김(삭제 아님). 옵저버(보조) 좌석은 그대로.
 2) 옆벽: 옆창 위 햇빛 가리개(반투명 갈색), 산소 마스크 보관함(O2), 컵홀더, 서류 집게.
 3) 천장: 돔 조명 하우징 2개, 천장 테두리 몰딩, 독서등(구스넥) 2개.
 ?nockplus 로 끄기. */

/// window.CKPLUS
final class CKPLUST { var n = 0, hidden = 0; var fo: Group? = nil; var foFail = false }
var CKPLUS: CKPLUST? = nil

private func jn(_ x: Double) -> String { return jsNumberString(x) }

enum CKPX {
    final class Texs { var fleece: CanvasTexture!, leather: CanvasTexture!, o2: CanvasTexture! }
    static var TX: Texs? = nil
    static func texs() -> Texs {
        if let t = TX { return t }
        let T = Texs()
        T.fleece = CAB.tex(256, 256, { g, w, h in
            g.fillStyle = "#cdbf9f"; g.fillRect(0, 0, w, h)
            for _ in 0..<5200 {
                let x = rnd(0, w), y = rnd(0, h), r = rnd(1.5, 4.5), l = rnd(-28, 26)
                g.fillStyle = "rgba(" + jn(205 + l) + "," + jn(191 + l) + "," + jn(159 + l) + ",.55)"; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill()
            }
            for _ in 0..<900 { g.fillStyle = "rgba(90,75,50,.12)"; g.beginPath(); g.arc(rnd(0, w), rnd(0, h), rnd(1, 2.5), 0, 7); g.fill() }
        }, 2, 2)
        T.leather = CAB.tex(256, 256, { g, w, h in
            g.fillStyle = "#2a2622"; g.fillRect(0, 0, w, h)
            for _ in 0..<9000 { let q: Double = random(); g.fillStyle = q < 0.5 ? "rgba(255,255,255,.035)" : "rgba(0,0,0,.08)"; g.fillRect(rnd(0, w), rnd(0, h), rnd(1, 3), rnd(1, 2)) }
            g.strokeStyle = "rgba(0,0,0,.35)"; g.lineWidth = 2; g.setLineDash([5, 4]); g.strokeRect(10, 10, w - 20, h - 20); g.setLineDash([])
        }, 1, 1)
        T.o2 = CAB.tex(128, 96, { g, w, h in
            g.fillStyle = "#3a4046"; g.fillRect(0, 0, w, h); g.strokeStyle = "#8a939a"; g.lineWidth = 3; g.strokeRect(2, 2, w - 4, h - 4); g.fillStyle = "#e8eef2"; g.font = "bold 26px sans-serif"; g.textAlign = "center"; g.fillText("O₂", w / 2 - 18, 40)
            g.fillStyle = "#22c55e"; g.fillRect(w / 2 + 8, 22, 30, 14); g.fillStyle = "#d9dde1"; g.font = "bold 11px sans-serif"; g.fillText("PRESS TO TEST", w / 2, 70); g.fillText("& RESET", w / 2, 84)
        })
        TX = T; return T
    }
    static func M(_ o: [String: Any]) -> MeshStandardMaterial {
        var p: [String: Any] = ["roughness": 0.8, "metalness": 0]; for (k, v) in o { p[k] = v }; return MeshStandardMaterial(p)
    }
    static func rb(_ w: Double, _ h: Double, _ d: Double, _ r0: Double) -> BufferGeometry {
        let r = Swift.min(r0, w / 2 - 0.001, h / 2 - 0.001); let s = Shape(), a = w / 2 - r, b = h / 2 - r
        s.moveTo(-a, -h / 2); s.lineTo(a, -h / 2); s.quadraticCurveTo(w / 2, -h / 2, w / 2, -b); s.lineTo(w / 2, b); s.quadraticCurveTo(w / 2, h / 2, a, h / 2); s.lineTo(-a, h / 2)
        s.quadraticCurveTo(-w / 2, h / 2, -w / 2, b); s.lineTo(-w / 2, -b); s.quadraticCurveTo(-w / 2, -h / 2, -a, -h / 2)
        let bv = Swift.min(r * 0.8, d / 2 - 0.001), dp = Swift.max(0.001, d - 2 * bv)
        let g = ExtrudeGeometry(s, ExtrudeOptions(curveSegments: 6, depth: dp, bevelEnabled: true, bevelThickness: bv, bevelSize: bv * 0.85, bevelSegments: 4)); g.translate(0, 0, -dp / 2)
        // 상자 UV → 위치 기반(텍스처가 늘어나지 않게)
        let p = g.attributes["position"]!, u = g.attributes["uv"]!, n = g.attributes["normal"]!
        for i in 0..<(p.array.count / 3) {
            let ax = abs(Double(n.array[i * 3])), ay = abs(Double(n.array[i * 3 + 1]))
            u.array[i * 2] = Float(ax > 0.6 ? Double(p.array[i * 3 + 2]) * 2 : Double(p.array[i * 3]) * 2)
            u.array[i * 2 + 1] = Float(ay > 0.6 ? Double(p.array[i * 3 + 2]) * 2 : Double(p.array[i * 3 + 1]) * 2)
        }
        return g
    }
    @discardableResult static func add(_ p: Object3D, _ g: BufferGeometry, _ m: Material, _ x: Double, _ y: Double, _ z: Double, _ rx: Double = 0, _ ry: Double = 0, _ rz: Double = 0) -> Mesh {
        let o = Mesh(g, m); o.position.set(x, y, z); o.rotation.set(rx, ry, rz); o.castShadow = true; o.receiveShadow = true; p.add(o); return o
    }
    /* ---------- 조종사 좌석 하나(원점: 좌석 중심 바닥 기준, 앞 = −z) ---------- */
    static func pilotSeat(_ T: Texs) -> Group {
        let S = Group(); S.name = "ckSeat+"
        let met = M(["color": 0x6f777e, "metalness": 0.75, "roughness": 0.35]), dk = M(["color": 0x1c2024, "roughness": 0.6, "metalness": 0.2]), shell = M(["color": 0x3b4147, "roughness": 0.45, "metalness": 0.1])
        let lea = M(["map": T.leather!, "roughness": 0.55]), fl = M(["map": T.fleece!, "roughness": 0.95, "color": 0xffffff]), strap = M(["color": 0x22262b, "roughness": 0.7]), chrome = M(["color": 0xc8cfd5, "metalness": 0.95, "roughness": 0.2])
        // 바닥 레일(앞뒤) + 받침 기둥 + 받침 판
        for x in [-0.15, 0.15] { add(S, rb(0.05, 0.035, 0.95, 0.012), met, x, 0.02, 0.05) }
        add(S, rb(0.34, 0.06, 0.5, 0.02), dk, 0, 0.08, 0.08)
        add(S, CylinderGeometry(0.075, 0.095, 0.32, 20), dk, 0, 0.27, 0.1)
        add(S, CylinderGeometry(0.06, 0.06, 0.06, 20), chrome, 0, 0.44, 0.1)
        add(S, rb(0.42, 0.05, 0.42, 0.02), shell, 0, 0.48, 0.08)
        // 조절 레버(앞 아래)
        do { add(S, CylinderGeometry(0.008, 0.008, 0.16, 8), chrome, 0.17, 0.42, -0.12, 0, 0, Double.pi / 2); add(S, SphereGeometry(0.018, 12, 8), dk, 0.25, 0.42, -0.12) }
        // 좌석 방석(가죽 바탕 + 양털 커버) + 옆 받침
        add(S, rb(0.5, 0.1, 0.5, 0.045), lea, 0, 0.56, 0.06, -0.05)
        add(S, rb(0.42, 0.035, 0.44, 0.016), fl, 0, 0.62, 0.05, -0.05)
        for x in [-0.22, 0.22] { add(S, rb(0.07, 0.07, 0.46, 0.03), lea, x, 0.62, 0.06, -0.05) }
        // 등판: 곡면(아래 허리 받침 + 위), 뒤 덮개, 옆 받침
        let B = Group(); B.position.set(0, 0.6, 0.33); B.rotation.x = 0.17; S.add(B)
        add(B, rb(0.5, 0.42, 0.12, 0.05), lea, 0, 0.22, 0); add(B, rb(0.5, 0.4, 0.12, 0.05), lea, 0, 0.62, 0.02)
        add(B, rb(0.42, 0.36, 0.03, 0.015), fl, 0, 0.22, -0.065); add(B, rb(0.42, 0.34, 0.03, 0.015), fl, 0, 0.6, -0.045)
        for x in [-0.24, 0.24] { add(B, rb(0.07, 0.66, 0.16, 0.03), lea, x, 0.4, -0.03, 0, x > 0 ? -0.18 : 0.18, 0) }
        add(B, rb(0.52, 0.86, 0.04, 0.04), shell, 0, 0.42, 0.08); add(B, rb(0.36, 0.28, 0.02, 0.01), dk, 0, 0.28, 0.105)   // 뒤 주머니
        // 머리 받침
        add(B, rb(0.3, 0.2, 0.12, 0.05), lea, 0, 0.97, 0.0); add(B, rb(0.24, 0.14, 0.02, 0.01), fl, 0, 0.97, -0.065)
        for x in [-0.08, 0.08] { add(B, CylinderGeometry(0.009, 0.009, 0.1, 8), chrome, x, 0.85, 0.02) }
        // 팔걸이(양쪽, 접이식)
        for x in [-0.3, 0.3] { add(S, rb(0.07, 0.06, 0.34, 0.025), lea, x, 0.82, 0.03); add(S, rb(0.05, 0.3, 0.05, 0.015), shell, x, 0.66, 0.2, 0.2, 0, 0) }
        // 5점식 벨트: 어깨 2, 허리 2, 다리 1 + 버클
        for x in [-0.11, 0.11] { add(B, BoxGeometry(0.05, 0.75, 0.008), strap, x, 0.48, -0.088) }
        for x in [-0.15, 0.15] { add(S, BoxGeometry(0.13, 0.008, 0.05), strap, x, 0.66, -0.02, 0, x > 0 ? -0.5 : 0.5, 0) }
        add(S, BoxGeometry(0.05, 0.008, 0.14), strap, 0, 0.645, -0.1)
        add(S, CylinderGeometry(0.045, 0.045, 0.018, 20), chrome, 0, 0.665, 0.0, Double.pi / 2 * 0, 0, 0)
        return S
    }
    /* ---------- 덧붙이기 ---------- */
    static func enhance(_ ck: CockpitKit?) {
        guard let ck = ck, ck.G.userData["plus"] == nil else { return }
        let G = ck.G, T = texs(); G.userData["plus"] = 1; let KP = CKPLUS!
        // 1) 기존 좌석 상자 숨김: 좌석 영역 안(직속 자식, 위치 기준)
        for s in [-1.0, 1.0] {
            let sx = s * 0.5
            for o in G.children {
                guard let m = o as? Mesh, o.visible, m.geometry.type == "BoxGeometry" || m.geometry.type == "ExtrudeGeometry" else { continue }
                let p = o.position
                if abs(p.x - sx) < 0.34 && p.y > -1.25 && p.y < 0.72 && p.z > -0.12 && p.z < 0.86 { o.visible = false; o.userData["ckOld"] = 1; KP.hidden += 1 }
            }
            let S = pilotSeat(T); S.position.set(sx, -1.25, 0.12); G.add(S)
        }
        // 2) 옆벽: 누빈 패널(벽 상단 넓은 면 위에 덧댐), 햇빛 가리개, O2 보관함, 컵홀더, 서류 집게
        let visor = MeshPhysicalMaterial(["color": 0x5a3a1c, "transparent": true, "opacity": 0.55, "roughness": 0.2, "side": DoubleSide, "depthWrite": false])
        let frm = M(["color": 0x2a3036, "roughness": 0.5, "metalness": 0.3]), dk = M(["color": 0x15181b, "roughness": 0.6]), chrome = M(["color": 0xc8cfd5, "metalness": 0.95, "roughness": 0.2])
        for s in [-1.0, 1.0] {
            // 옆창 햇빛 가리개(위로 접힌 상태, 레일)
            do {
                let v = Mesh(PlaneGeometry(0.55, 0.3), visor); v.position.set(s * 1.19, 0.74, -1.05); v.rotation.set(-0.15, -s * Double.pi / 2, 0); v.renderOrder = 3; G.add(v)
                add(G, rb(0.6, 0.03, 0.03, 0.01), frm, s * 1.2, 0.9, -1.05); add(G, rb(0.03, 0.02, 0.58, 0.008), frm, s * 1.205, 0.9, -1.05, 0, 0, 0)
            }
            // 산소 마스크 보관함(옆 콘솔 바깥쪽)
            do {
                add(G, rb(0.2, 0.12, 0.16, 0.02), frm, s * 1.13, -0.68, 0.3)
                let lab = Mesh(PlaneGeometry(0.18, 0.135), M(["map": T.o2!, "roughness": 0.5])); lab.position.set(s * 1.13, -0.618, 0.3); lab.rotation.x = -Double.pi / 2; G.add(lab)
            }
            // 컵홀더
            do {
                let cup = add(G, CylinderGeometry(0.045, 0.04, 0.07, 20, 1, true), dk, s * 1.13, -0.72, 0.05)
                let cm = cup.material.clone(); cm.side = DoubleSide; cup.material = cm
                add(G, TorusGeometry(0.045, 0.006, 8, 24), chrome, s * 1.13, -0.686, 0.05, Double.pi / 2, 0, 0)
            }
            // 서류 집게(옆 창틀 아래)
            do {
                add(G, rb(0.22, 0.3, 0.012, 0.008), M(["color": 0xe9e6dc, "roughness": 0.9]), s * 1.235, 0.12, -0.35, 0, -s * Double.pi / 2, 0)
                add(G, rb(0.12, 0.03, 0.02, 0.006), chrome, s * 1.228, 0.26, -0.35, 0, -s * Double.pi / 2, 0)
            }
            // 독서등(구스넥, 옆벽 위쪽)
            do {
                add(G, TorusGeometry(0.12, 0.01, 8, 20, Double.pi / 2), dk, s * 1.15, 0.55, 0.45, 0, s > 0 ? Double.pi : 0, 0); add(G, CylinderGeometry(0.025, 0.035, 0.06, 14), dk, s * 1.03, 0.67, 0.45, 0, 0, s * Double.pi / 2)
                add(G, CircleGeometry(0.022, 14), MeshBasicMaterial(["color": 0xfff2d0, "toneMapped": false]), s * 1.0, 0.67, 0.45, 0, s * Double.pi / 2, 0)
            }
        }
        // 3) 천장: 돔 조명 하우징 + 테두리 몰딩
        for z in [0.35, -0.75] { add(G, CylinderGeometry(0.13, 0.15, 0.03, 28), frm, 0, 1.125, z); add(G, TorusGeometry(0.12, 0.008, 8, 28), chrome, 0, 1.11, z, Double.pi / 2, 0, 0) }
        for s in [-1.0, 1.0] { add(G, rb(0.05, 0.05, 3.2, 0.02), frm, s * 1.24, 1.12, -0.15) }
        add(G, rb(2.45, 0.05, 0.05, 0.02), frm, 0, 1.12, 1.55)
        KP.n += 1
    }
    /* ---------- 부기장(오른쪽 좌석, 앉은 3D 사람: 객실 승객과 같은 굽기 재사용) ----------
     흰 셔츠·남색 바지 제복 + 헤드셋(머리띠·이어컵·마이크). 사람 모델/머리카락이 다 불러와진 뒤 붙음. ?nofo 로 끄기. */
    static let FO_DY = 0.19, FO_DZ = 0.0
    static func addFO() {
        guard let ck = CK else { return }; let G = ck.G; if G.userData["fo"] != nil { return }
        let pe = PEOPLE
        guard pe.ready, let male = pe.male, CABV != nil else { return }
        CAB.loadHair(); if !CAB.HAIRok { return }
        G.userData["fo"] = 1
        var hm: [String: Object3D] = [:]; if let h = CAB.HAIR["simpleparted"] { hm["simpleparted"] = h }
        let g = CAB.bakeSeated(male, hm)(["simpleparted"])
        func at(_ hx: Int) -> InstancedBufferAttribute { let c = Color(hx); return InstancedBufferAttribute([Float(c.r), Float(c.g), Float(c.b)], 3) }
        g.setAttribute("aShirt", at(0xe9edf2)); g.setAttribute("aPants", at(0x1a2132)); g.setAttribute("aHairC", at(0x17110d))
        let im = InstancedMesh(g, CAB.paxMat(male.tex[0]), 1); im.setMatrixAt(0, Matrix4()); im.frustumCulled = false; im.raycastOff = true
        let F = Group(); F.name = "firstOfficer"; F.position.set(0.5, -1.25 + FO_DY, 0.12 + FO_DZ); F.add(im)
        // 머리 위치(가장 높은 점 근처 평균) → 헤드셋
        let p = g.attributes["position"]!; var top = -9.0
        let cnt = p.array.count / 3
        for i in 0..<cnt { top = Swift.max(top, Double(p.array[i * 3 + 1])) }
        var hx = 0.0, hz = 0.0, hn = 0.0, xmin = 9.0, xmax = -9.0
        for i in 0..<cnt {
            let x = Double(p.array[i * 3]), y = Double(p.array[i * 3 + 1]), z = Double(p.array[i * 3 + 2])
            if y > top - 0.22 { hx += x; hz += z; hn += 1 }
            if y > top - 0.2 && y < top - 0.08 { xmin = Swift.min(xmin, x); xmax = Swift.max(xmax, x) }
        }
        hx /= hn; hz /= hn; let hw = Swift.max(0.07, (xmax - xmin) / 2) + 0.012, hc = top - 0.11
        let dk = M(["color": 0x1b1e22, "roughness": 0.5]), pad = M(["color": 0x111315, "roughness": 0.8]), HS = Group(); HS.position.set(hx, hc, hz); F.add(HS)
        add(HS, TorusGeometry(hw, 0.009, 8, 28, Double.pi), dk, 0, 0, 0)
        for s in [-1.0, 1.0] { add(HS, CylinderGeometry(0.045, 0.045, 0.03, 20), pad, s * hw, -0.02, 0, 0, 0, Double.pi / 2) }
        do {
            let b = Mesh(TubeGeometry(QuadraticBezierCurve3(Vector3(-hw, -0.03, 0), Vector3(-hw + 0.01, -0.1, -0.08), Vector3(-0.03, -0.13, -0.11)), 12, 0.004, 6), dk); HS.add(b)
            add(HS, SphereGeometry(0.012, 10, 8), pad, -0.03, -0.13, -0.11)
        }
        HS.traverse { $0.raycastOff = true }; G.add(F); CKPLUS!.fo = F
    }
}

func ext86_initCockpitPlus() {
    if rxT("[?&]nockplus", Query.search) { return }
    CKPLUS = CKPLUST()
    if !rxT("[?&]nofo", Query.search) { _ = setInterval({ CKPX.addFO() }, 700) }
    // 이미 만들어진 조종석 + 이후 다시 만들 때
    let _b = buildCockpitHook
    buildCockpitHook = { let r = _b(); CKPX.enhance(r); return r }
    if let ck = CK { CKPX.enhance(ck) }
    print("[ckplus] 조종석 개선 모듈")
}
