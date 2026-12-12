// js/ext/84-cabin.js 변환 (2/4): 좌석 등 화면(IFE) 구형 화면·앞판·ifeBuild, 편의시설(화장실·갤리)
import Foundation

private func jn(_ x: Double) -> String { return jsNumberString(x) }

extension CAB {
    /* ---------- 좌석 등 화면(IFE): 실제 기내 화면처럼 ----------
     - 화면 종류: 움직이는 지도(실제 비행 데이터: 현재 위치·방향·남은 거리·도착 예정·고도·속도, 1초마다 갱신) / 영상 메뉴 / 환영 화면 / 꺼짐(검은 유리).
     - 앞판: 검은 유광 베젤 + 아래 턱(USB-C·이어폰 단자·밝기 버튼), 뒤쪽 두께(둥근 상자). 화면에 유리 반사 그라데이션.
     - 객실 시점 창가석 바로 앞줄은 항상 지도. */
    static let IW = 512, IH = 358
    static func plane(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ s: Double, _ rot: Double, _ col: String = "#fff") {
        g.save(); g.translate(x, y); g.rotate(rot); g.scale(s, s); g.fillStyle = col; g.beginPath()
        g.moveTo(0, -20); g.quadraticCurveTo(3, -18, 3, -10); g.lineTo(3, -4); g.lineTo(20, 6); g.lineTo(20, 10); g.lineTo(3, 5); g.lineTo(2.5, 14); g.lineTo(8, 19); g.lineTo(8, 22); g.lineTo(0, 19.5)
        g.lineTo(-8, 22); g.lineTo(-8, 19); g.lineTo(-2.5, 14); g.lineTo(-3, 5); g.lineTo(-20, 10); g.lineTo(-20, 6); g.lineTo(-3, -4); g.lineTo(-3, -10); g.quadraticCurveTo(-3, -18, 0, -20); g.fill(); g.restore()
    }
    static func gloss(_ g: Canvas2DContext, _ w: Double, _ h: Double) {
        let gr = g.createLinearGradient(0, 0, w * 0.7, h); gr.addColorStop(0, "rgba(255,255,255,.10)"); gr.addColorStop(0.45, "rgba(255,255,255,.03)"); gr.addColorStop(0.46, "rgba(255,255,255,0)"); g.fillStyle = gr; g.fillRect(0, 0, w, h)
    }
    static func logo(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ sz: Double, _ a: Double? = nil) {
        g.save(); g.globalAlpha = a ?? 1; plane(g, x, y, sz / 40, -0.5, "#7fc4ff"); g.fillStyle = "#e8f3ff"; g.font = "bold " + jn(sz * 0.55) + "px sans-serif"; g.textAlign = "left"; g.textBaseline = "middle"; g.fillText("FLIGHTSIM AIR", x + sz * 0.6, y); g.restore()
    }
    static func drawMap(_ g: Canvas2DContext, _ w: Double, _ h: Double) {
        let ok = st != nil
        let sea = g.createLinearGradient(0, 0, 0, h); sea.addColorStop(0, "#0a2d4d"); sea.addColorStop(1, "#0f4870"); g.fillStyle = sea; g.fillRect(0, 0, w, h)
        let mh = h - 70; var px = 0.0, pz = 0.0, hd = 0.0; var dep: Rwy? = nil, dst: Rwy? = nil
        if ok { px = P.position.x; pz = P.position.z; let f = Vector3(0, 0, -1).applyQuaternion(P.quaternion); hd = atan2(f.x, -f.z); dep = RW[CFG.dep]; dst = CFG.free ? nil : RW[CFG.dst] }
        var pts: [[Double]] = ok ? RW.map { [$0.x, $0.z] } + [[px, pz]] : [[0, 0]]
        var x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9
        for p in pts { x0 = Swift.min(x0, p[0]); x1 = Swift.max(x1, p[0]); z0 = Swift.min(z0, p[1]); z1 = Swift.max(z1, p[1]) }
        pts = []
        let span = Swift.max(Swift.max(x1 - x0, (z1 - z0) * w / mh), 2000) * 1.25, cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, k = w / span
        func M(_ x: Double, _ z: Double) -> [Double] { return [w / 2 + (x - cx) * k, mh / 2 + (z - cz) * k] }
        // 땅(공항 주변 부드러운 섬) + 위경도 격자
        if ok { for r in RW { let ab = M(r.x, r.z), a = ab[0], b = ab[1], gr = g.createRadialGradient(a, b, 4, a, b, 70); gr.addColorStop(0, "rgba(88,128,86,.95)"); gr.addColorStop(0.6, "rgba(70,110,72,.75)"); gr.addColorStop(1, "rgba(60,100,70,0)"); g.fillStyle = gr; g.beginPath(); g.arc(a, b, 70, 0, 7); g.fill() } }
        g.strokeStyle = "rgba(160,200,235,.12)"; g.lineWidth = 1
        for i in 1..<8 { g.beginPath(); g.moveTo(Double(i) * w / 8, 0); g.lineTo(Double(i) * w / 8, mh); g.stroke() }
        for i in 1..<5 { g.beginPath(); g.moveTo(0, Double(i) * mh / 5); g.lineTo(w, Double(i) * mh / 5); g.stroke() }
        // 항로: 출발→도착 점선, 지나온 길 실선
        let pp = M(px, pz)
        if let dep = dep, let dst = dst {
            let a = M(dep.x, dep.z), b = M(dst.x, dst.z); g.setLineDash([8, 7]); g.strokeStyle = "rgba(255,255,255,.75)"; g.lineWidth = 2.5; g.beginPath(); g.moveTo(pp[0], pp[1]); g.lineTo(b[0], b[1]); g.stroke(); g.setLineDash([])
            g.strokeStyle = "#ffd34d"; g.lineWidth = 3.5; g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(pp[0], pp[1]); g.stroke()
        }
        if ok {
            g.font = "bold 15px sans-serif"; g.textAlign = "center"
            for r in RW {
                let ab = M(r.x, r.z), a = ab[0], b = ab[1], hot = r === dep || r === dst
                g.fillStyle = hot ? "#fff" : "rgba(220,235,250,.7)"; g.beginPath(); g.arc(a, b, hot ? 5 : 3.5, 0, 7); g.fill(); g.fillStyle = hot ? "#fff" : "rgba(220,235,250,.75)"; g.fillText(r.sn, a, b - 11)
            }
        }
        plane(g, pp[0], pp[1], 0.95, hd, "#ffffff")
        logo(g, 18, 20, 22, 0.9)
        // 아래 정보 띠
        g.fillStyle = "rgba(4,14,26,.88)"; g.fillRect(0, mh, w, h - mh); g.fillStyle = "#2f86d6"; g.fillRect(0, mh, w, 3)
        var kmh = 0.0, ft = 0.0, dkm = 0.0, eta = "--:--", to = "자유 비행"
        if ok {
            kmh = jsRound(st.v.length() * 3.6); ft = Swift.max(0, jsRound(P.position.y * 3.281 / 10) * 10)
            if let dst = dst { to = dst.sn; let d = hypot(dst.x - px, dst.z - pz, 0); dkm = d / 1000; let s = d / Swift.max(60, st.v.length()); eta = jn(floor(s / 3600)) + ":" + padStart(jn(jsMod(floor(s / 60), 60)), 2, "0") }
        }
        let col: [[String]] = [["목적지", to], ["남은 거리", dst != nil ? toFixed(dkm, dkm < 10 ? 1 : 0) + " km" : "—"], ["도착까지", dst != nil ? eta : "—"], ["고도", toLocale(ft) + " ft"], ["속도", jn(kmh) + " km/h"]]
        for (i, c) in col.enumerated() { let x = 12 + Double(i) * (w - 24) / 5; g.textAlign = "left"; g.fillStyle = "#8fb8dc"; g.font = "13px sans-serif"; g.fillText(c[0], x, mh + 24); g.fillStyle = "#fff"; g.font = "bold 19px sans-serif"; g.fillText(c[1], x, mh + 50) }
        gloss(g, w, h)
    }
    static func drawMenu(_ g: Canvas2DContext, _ w: Double, _ h: Double) {
        let bg = g.createLinearGradient(0, 0, 0, h); bg.addColorStop(0, "#10141f"); bg.addColorStop(1, "#1b2235"); g.fillStyle = bg; g.fillRect(0, 0, w, h)
        g.fillStyle = "rgba(0,0,0,.4)"; g.fillRect(0, 0, w, 40); logo(g, 14, 20, 20)
        let tabs = ["영화", "TV", "음악", "게임", "지도"]; g.font = "bold 14px sans-serif"; g.textAlign = "center"
        for (i, t) in tabs.enumerated() { let x = 260 + Double(i) * 50; g.fillStyle = i == 0 ? "#fff" : "#8d97ad"; g.fillText(t, x, 25); if i == 0 { g.fillStyle = "#3ba0ff"; g.fillRect(x - 16, 33, 32, 3) } }
        // 추천 배너
        let hb = g.createLinearGradient(16, 52, w - 16, 180); hb.addColorStop(0, "#5a1f3d"); hb.addColorStop(0.55, "#b4532b"); hb.addColorStop(1, "#f2b13a"); g.fillStyle = hb; g.fillRect(16, 52, w - 32, 128)
        g.fillStyle = "rgba(255,255,255,.16)"; g.beginPath(); g.arc(w - 110, 150, 90, 0, 7); g.fill(); g.fillStyle = "rgba(0,0,0,.25)"; g.beginPath(); g.moveTo(w - 260, 180); g.lineTo(w - 150, 92); g.lineTo(w - 60, 180); g.fill()
        g.textAlign = "left"; g.fillStyle = "#fff"; g.font = "bold 26px sans-serif"; g.fillText("이번 달 추천", 32, 104); g.font = "15px sans-serif"; g.fillStyle = "rgba(255,255,255,.85)"; g.fillText("새 영화 · 드라마 120편 이상", 32, 130)
        g.fillStyle = "#fff"; g.fillRect(32, 146, 74, 24); g.fillStyle = "#111"; g.font = "bold 13px sans-serif"; g.fillText("▶ 재생", 44, 163)
        g.fillStyle = "#fff"; g.font = "bold 14px sans-serif"; g.fillText("새로 나온 영화", 16, 204)
        let pal = [["#1d3b6b", "#4fa3e0"], ["#3d1b4d", "#c255a8"], ["#14412f", "#5cc48a"], ["#4a3212", "#e0a04a"], ["#2a2a2a", "#9aa4b2"]], lab = ["드라마", "액션", "가족", "다큐", "코미디"]
        for i in 0..<5 {
            let x = 16 + Double(i) * 97, y = 214.0, pw = 86.0, ph = 112.0, gr = g.createLinearGradient(x, y, x + pw, y + ph); gr.addColorStop(0, pal[i][0]); gr.addColorStop(1, pal[i][1]); g.fillStyle = gr; g.fillRect(x, y, pw, ph)
            g.fillStyle = "rgba(255,255,255,.22)"
            if i % 2 != 0 { g.beginPath(); g.arc(x + pw * 0.6, y + ph * 0.4, 26, 0, 7); g.fill() } else { g.beginPath(); g.moveTo(x + 10, y + ph - 30); g.lineTo(x + pw / 2, y + 22); g.lineTo(x + pw - 10, y + ph - 30); g.fill() }
            g.fillStyle = "rgba(0,0,0,.55)"; g.fillRect(x, y + ph - 24, pw, 24); g.fillStyle = "#fff"; g.font = "12px sans-serif"; g.textAlign = "center"; g.fillText(lab[i], x + pw / 2, y + ph - 8); g.textAlign = "left"
        }
        gloss(g, w, h)
    }
    static func drawWelcome(_ g: Canvas2DContext, _ w: Double, _ h: Double) {
        let bg = g.createRadialGradient(w * 0.7, h * 0.3, 20, w * 0.6, h * 0.5, w * 0.8); bg.addColorStop(0, "#2a6fb0"); bg.addColorStop(1, "#0a1d38"); g.fillStyle = bg; g.fillRect(0, 0, w, h)
        g.strokeStyle = "rgba(255,255,255,.08)"; g.lineWidth = 40; g.beginPath(); g.arc(w * 0.85, h * 1.1, h * 0.9, Double.pi, 1.5 * Double.pi); g.stroke()
        plane(g, w * 0.74, h * 0.36, 2.6, 0.9, "rgba(255,255,255,.9)"); logo(g, 24, 30, 24)
        g.textAlign = "left"; g.fillStyle = "#fff"; g.font = "bold 40px sans-serif"; g.fillText("환영합니다", 28, h * 0.58); g.font = "20px sans-serif"; g.fillStyle = "#cfe6ff"; g.fillText("Welcome aboard", 30, h * 0.58 + 32)
        g.fillStyle = "rgba(255,255,255,.14)"; g.fillRect(28, h - 58, w - 56, 34); g.fillStyle = "#fff"; g.font = "14px sans-serif"; g.fillText("화면을 눌러 시작하세요  ·  좌석벨트를 매 주세요", 42, h - 36); gloss(g, w, h)
    }
    static func drawOff(_ g: Canvas2DContext, _ w: Double, _ h: Double) {
        g.fillStyle = "#050608"; g.fillRect(0, 0, w, h); let gr = g.createLinearGradient(0, 0, w, h); gr.addColorStop(0, "rgba(255,255,255,.07)"); gr.addColorStop(0.5, "rgba(255,255,255,.015)"); gr.addColorStop(0.51, "rgba(255,255,255,0)"); g.fillStyle = gr; g.fillRect(0, 0, w, h); logo(g, w / 2 - 90, h / 2, 22, 0.12)
    }
    static func drawFace(_ g: Canvas2DContext, _ w: Double, _ h: Double) {   // 앞판(베젤 + 아래 턱): 화면 자리는 뒤에 가려짐
        let gr = g.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, "#1b1e22"); gr.addColorStop(1, "#0e1013"); g.fillStyle = gr; g.fillRect(0, 0, w, h)
        g.strokeStyle = "rgba(255,255,255,.10)"; g.lineWidth = 3; g.strokeRect(2, 2, w - 4, h - 4)
        let cy = h - 22; g.fillStyle = "#000"; g.beginPath(); g.roundRect(w / 2 - 60, cy - 6, 22, 12, 6); g.fill(); g.strokeStyle = "#555c63"; g.lineWidth = 1.5; g.stroke()   // USB-C
        g.beginPath(); g.arc(w / 2 - 14, cy, 6, 0, 7); g.fillStyle = "#000"; g.fill(); g.stroke()   // 이어폰
        for (x, t) in [(w / 2 + 18, "−"), (w / 2 + 46, "+")] { g.beginPath(); g.arc(x, cy, 9, 0, 7); g.fillStyle = "#22262b"; g.fill(); g.stroke(); g.fillStyle = "#aab3bb"; g.font = "bold 13px sans-serif"; g.textAlign = "center"; g.fillText(t, x, cy + 5) }
        g.fillStyle = "#3ddc84"; g.beginPath(); g.arc(w - 16, cy, 2.5, 0, 7); g.fill()
    }
    final class IfeX { var map: CanvasTexture, menu: CanvasTexture, wel: CanvasTexture, off: CanvasTexture, face: CanvasTexture
        init(_ a: CanvasTexture, _ b: CanvasTexture, _ c: CanvasTexture, _ d: CanvasTexture, _ e: CanvasTexture) { map = a; menu = b; wel = c; off = d; face = e }
        func get(_ k: String) -> CanvasTexture { switch k { case "map": return map; case "menu": return menu; case "wel": return wel; default: return off } } }
    static var IFEXv: IfeX? = nil
    static func ifeTex() -> IfeX {
        if let x = IFEXv { return x }
        let X = IfeX(
            tex(IW, IH, { @MainActor g, w, h in drawMap(g, w, h) }),
            tex(IW, IH, { @MainActor g, w, h in drawMenu(g, w, h) }),
            tex(IW, IH, { @MainActor g, w, h in drawWelcome(g, w, h) }),
            tex(IW, IH, { @MainActor g, w, h in drawOff(g, w, h) }),
            tex(256, 256, { @MainActor g, w, h in drawFace(g, w, h) })
        )
        for t in [X.map, X.menu, X.wel, X.off, X.face] { t.wrapS = ClampToEdgeWrapping; t.wrapT = ClampToEdgeWrapping }
        IFEXv = X; return X
    }
    static func ifeBuild(_ G: Group, _ seats: [CabSeat], _ rows: [CabRow], _ yF: Double) {
        let X = ifeTex()
        func h1(_ i: Double) -> Double { let x = sin(i * 91.17 + 12.3) * 43758.5453; return x - floor(x) }
        let eco = rows.filter { !$0.b }
        var zMr = rows[0]; if !eco.isEmpty { zMr = eco[0]; for b in eco.dropFirst() { if abs(b.z) < abs(zMr.z) { zMr = b } } }
        let zM = zMr.z
        var front: CabRow? = nil
        for b in eco.filter({ $0.z < zM - 0.01 }) { if front == nil || b.z > front!.z { front = b } }
        var kindA: [String] = []
        for (i, q) in seats.enumerated() {
            if let f = front, !q.b, abs(q.z - f.z) < 0.01 { kindA.append("map"); continue }
            let r = h1(Double(i)); kindA.append(r < 0.38 ? "map" : r < 0.66 ? "menu" : r < 0.82 ? "wel" : "off")
        }
        let kind = IfeBox<String>(kindA)
        let o = Object3D()
        func place(_ q: CabSeat) -> Matrix4 { o.position.set(q.x, yF + 0.98 * q.sc[1], q.z + 0.372 * q.sc[2]); o.rotation.set(0, 0, 0); o.scale.set(q.sc[0], q.sc[1], 1); o.updateMatrix(); return o.matrix }
        func IM(_ g: BufferGeometry, _ m: Material, _ list: [CabSeat]) -> InstancedMesh? {
            if list.isEmpty { return nil }
            let im = InstancedMesh(g, m, list.count); for (j, q) in list.enumerated() { im.setMatrixAt(j, place(q)) }; im.frustumCulled = false; G.add(im); return im
        }
        // 화면
        let S2: IFE2Inst? = IFE2?.make(G, seats.count, kind, { i in place(seats[i]) }, { CV.on }, { k in CV.ife?.kinds = k })
        let gS = PlaneGeometry(0.2, 0.14); gS.translate(0, 0, 0.0012); gS.rotateX(0.2)
        // 화면은 종류별 InstancedMesh(용량=좌석 수). 누르면 좌석마다 종류·밝기를 바꾸고 인스턴스를 다시 배치한다(CV.ifeTap).
        let KS = ["map", "menu", "wel", "off"]; let bright = S2 != nil ? S2!.bright : IfeBox<Double>([Double](repeating: 1, count: seats.count)); let cc = Color()
        var scr: [String: InstancedMesh] = S2 != nil ? S2!.scr : [:]
        var legacyIdx: [String: [Int]] = [:]
        func legacyApply() {
            for k in KS {
                let im = scr[k]!; var idx: [Int] = []
                for (i, _) in seats.enumerated() where kind.a[i] == k { idx.append(i) }
                im.count = idx.count
                for (j, si) in idx.enumerated() { im.setMatrixAt(j, place(seats[si])); im.setColorAt(j, cc.setScalar(bright.a[si])) }
                im.instanceMatrix.needsUpdate = true; im.instanceColor?.needsUpdate = true; legacyIdx[k] = idx; im.boundingSphere = nil
            }
            var kinds: [String: Int] = [:]; for k in kind.a { kinds[k] = (kinds[k] ?? 0) + 1 }; CV.ife?.kinds = kinds
        }
        let apply: () -> Void = S2 != nil ? S2!.apply : legacyApply
        if S2 == nil {
            for k in KS { let im = InstancedMesh(gS, MeshBasicMaterial(["map": X.get(k), "toneMapped": true, "fog": false]), seats.count); im.frustumCulled = false; G.add(im); scr[k] = im }
        }
        // 앞판 + 뒤 두께
        let gF = PlaneGeometry(0.224, 0.19); gF.translate(0, -0.019, 0); gF.rotateX(0.2); let faceIM = IM(gF, cabMat(["map": X.face, "roughness": 0.3, "metalness": 0.1]), seats)
        let gB = rb(0.226, 0.192, 0.03, 0.014); gB.translate(0, -0.019, -0.0155); gB.rotateX(0.2); _ = IM(gB, cabMat(["color": 0x141619, "roughness": 0.35, "metalness": 0.15]), seats)
        let ife = CabIfeT(kind, bright); ife.n = seats.count; ife.scr = scr; ife.faceIM = faceIM; ife.apply = apply; ife.s2 = S2; CV.ife = ife; apply()
        // 화면/단자부를 눌렀을 때: 화면=다음 화면(꺼짐→환영→영화 메뉴→지도→꺼짐), 아래 턱의 −/+=밝기, 턱의 왼쪽=전원
        let NEXT = ["off": "wel", "wel": "menu", "menu": "map", "map": "off"], NM = ["off": "꺼짐", "wel": "환영 화면", "menu": "영화 메뉴", "map": "비행 지도"]
        CV.ifeTap = { hit in
            let o = hit.object
            if let f = faceIM, o === f {
                guard let si = hit.instanceId, let u = hit.uv, !(u.y > 0.2) else { return false }
                if u.x > 0.5 && u.x < 0.63 { bright.a[si] = Swift.max(0.2, bright.a[si] - 0.2); apply(); toast("화면 밝기 " + jn(jsRound(bright.a[si] * 100)) + "%"); return true }
                if u.x >= 0.63 && u.x < 0.76 { bright.a[si] = Swift.min(1, bright.a[si] + 0.2); apply(); toast("화면 밝기 " + jn(jsRound(bright.a[si] * 100)) + "%"); return true }
                if u.x < 0.45 { kind.a[si] = kind.a[si] == "off" ? "wel" : "off"; apply(); toast("화면 " + (kind.a[si] == "off" ? "끔" : "켬")); return true }
                return false
            }
            if let s2 = S2, s2.tap(hit) { return true }
            for k in KS where scr[k] === o {
                guard let iid = hit.instanceId, let ix = legacyIdx[k], iid < ix.count else { return false }
                let si = ix[iid]; kind.a[si] = NEXT[kind.a[si]] ?? "off"; apply(); toast("화면: " + (NM[kind.a[si]] ?? "")); return true
            }
            return false
        }
    }
    /* ---------- 편의시설: 화장실(실내 포함)·갤리(카트·오븐·커피메이커)·화장실 안내등 ----------
     - 앞쪽: 왼쪽 화장실 + 오른쪽 갤리, 뒤쪽: 양쪽 화장실 + 가운데 갤리. 동체 곡면을 따라 깎은 칸막이 상자.
     - 화장실 문은 가운데(통로) 쪽 벽에 있음. 사용 중(문 닫힘·빨간 OCCUPIED) / 비어 있음(접이문 열림·안이 보임·초록 VACANT).
     - 승객이 있으면 가끔 사용 상태가 바뀜(무작위). 승객이 없으면 모두 비어 있음. */
    final class Ftx { var doorO: CanvasTexture!, doorV: CanvasTexture!, indO: CanvasTexture!, indV: CanvasTexture!, signO: CanvasTexture!, signV: CanvasTexture!, mirror: CanvasTexture!, vinyl: CanvasTexture!, lam: CanvasTexture! }
    static var FTXv: Ftx? = nil
    static func pict(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ s: Double, _ col: String) {   // 남·녀 그림 기호
        g.fillStyle = col
        g.beginPath(); g.arc(x - s * 0.55, y - s * 0.62, s * 0.16, 0, 7); g.fill(); g.fillRect(x - s * 0.75, y - s * 0.42, s * 0.4, s * 0.62); g.fillRect(x - s * 0.72, y + s * 0.2, s * 0.14, s * 0.5); g.fillRect(x - s * 0.52, y + s * 0.2, s * 0.14, s * 0.5)
        g.beginPath(); g.arc(x + s * 0.55, y - s * 0.62, s * 0.16, 0, 7); g.fill(); g.beginPath(); g.moveTo(x + s * 0.55, y - s * 0.44); g.lineTo(x + s * 0.85, y + s * 0.25); g.lineTo(x + s * 0.25, y + s * 0.25); g.closePath(); g.fill(); g.fillRect(x + s * 0.42, y + s * 0.25, s * 0.1, s * 0.45); g.fillRect(x + s * 0.58, y + s * 0.25, s * 0.1, s * 0.45)
        g.fillRect(x - s * 0.03, y - s * 0.8, s * 0.06, s * 1.55)
    }
    static func ftex() -> Ftx {
        if let f = FTXv { return f }
        func door(_ occ: Bool) -> CanvasTexture {
            return tex(160, 480, { g, w, h in
                g.fillStyle = "#e4e6e2"; g.fillRect(0, 0, w, h); noise(g, w, h, 2500, 0.03); g.strokeStyle = "rgba(0,0,0,.22)"; g.lineWidth = 3; g.strokeRect(3, 3, w - 6, h - 6)
                g.strokeStyle = "rgba(0,0,0,.12)"; g.lineWidth = 2; g.beginPath(); g.moveTo(w / 2, 8); g.lineTo(w / 2, h - 8); g.stroke()   // 접이문 가운데 경첩선
                g.fillStyle = "#2b3138"; g.fillRect(w / 2 - 46, 70, 92, 40); g.fillStyle = occ ? "#ff4d4d" : "#5dff8a"; g.font = "bold 15px sans-serif"; g.textAlign = "center"; g.fillText(occ ? "OCCUPIED" : "VACANT", w / 2, 96)
                g.fillStyle = "#ffffff"; g.fillRect(w / 2 - 40, 140, 80, 80); pict(g, w / 2, 182, 52, "#2d3a4a")
                g.fillStyle = "#b9c0c5"; g.fillRect(w - 36, 230, 14, 60); g.fillStyle = "#8e979d"; g.fillRect(w - 34, 232, 10, 56)   // 손잡이
                g.fillStyle = "#c9ced1"; g.fillRect(w / 2 - 26, 300, 52, 20); g.fillStyle = "#7b848a"; g.fillRect(w / 2 - 22, 304, 44, 12); g.fillStyle = "#d33"; g.beginPath(); g.arc(w / 2, 262, 13, 0, 7); g.fill(); g.fillStyle = "#fff"; g.fillRect(w / 2 - 8, 260, 16, 4)
            }, 1, 1)
        }
        func ind(_ occ: Bool) -> CanvasTexture { return tex(128, 40, { g, w, h in g.fillStyle = "#1c2127"; g.fillRect(0, 0, w, h); g.fillStyle = occ ? "#ff4d4d" : "#5dff8a"; g.font = "bold 18px sans-serif"; g.textAlign = "center"; g.fillText(occ ? "OCCUPIED" : "VACANT", w / 2, 27) }) }
        func sign(_ occ: Bool) -> CanvasTexture { return tex(160, 64, { g, w, h in g.fillStyle = "#20262d"; g.fillRect(0, 0, w, h); g.fillStyle = "#fff"; g.fillRect(8, 8, 64, 48); pict(g, 40, 34, 30, "#20262d"); g.fillStyle = occ ? "#ff4d4d" : "#3ddc84"; g.beginPath(); g.arc(116, 32, 16, 0, 7); g.fill() }) }
        let F = Ftx()
        F.doorO = door(true); F.doorV = door(false); F.indO = ind(true); F.indV = ind(false); F.signO = sign(true); F.signV = sign(false)
        F.mirror = tex(256, 256, { g, w, h in let gr = g.createLinearGradient(0, 0, w, h); gr.addColorStop(0, "#c9d6de"); gr.addColorStop(0.5, "#8ea2ae"); gr.addColorStop(1, "#b6c4cc"); g.fillStyle = gr; g.fillRect(0, 0, w, h); g.fillStyle = "rgba(255,255,255,.25)"; g.beginPath(); g.moveTo(30, 0); g.lineTo(90, 0); g.lineTo(10, h); g.lineTo(-50, h); g.fill() })
        F.vinyl = tex(256, 256, { g, w, h in
            g.fillStyle = "#8a9096"; g.fillRect(0, 0, w, h); noise(g, w, h, 6000, 0.08); g.strokeStyle = "rgba(0,0,0,.15)"
            var i = 0.0; while i <= w { g.beginPath(); g.moveTo(i, 0); g.lineTo(i, h); g.stroke(); g.beginPath(); g.moveTo(0, i); g.lineTo(w, i); g.stroke(); i += 64 }
        }, 2, 2)
        F.lam = tex(256, 256, { g, w, h in g.fillStyle = "#eceeea"; g.fillRect(0, 0, w, h); noise(g, w, h, 3000, 0.025) }, 1, 1)
        FTXv = F; return F
    }
    // 갤리 앞면 그림(폭 W m, 높이 1.95 m). 아래 카트 칸(실제 카트는 3D), 작업대 위 오븐·커피메이커·보관함
    static func galleyTex(_ W: Double, _ nc: Int, _ cw: Double) -> CanvasTexture {
        let PX = 260.0, w = jsRound(W * PX), h = jsRound(1.95 * PX)
        return tex(Int(w), Int(h), { g, _, _ in
            func Y(_ m: Double) -> Double { return h - m * PX }   // 바닥에서 m 미터 높이 → 픽셀
            g.fillStyle = "#c3c9ce"; g.fillRect(0, 0, w, h)
            for _ in 0..<900 { let q: Double = rnd01(); g.fillStyle = q < 0.5 ? "rgba(255,255,255,.18)" : "rgba(0,0,0,.06)"; let a: Double = rnd01(), b: Double = rnd01(), c: Double = rnd01(); g.fillRect(a * w, b * h, c * 60 + 10, 1) }   // 스테인리스 결
            // 아래: 카트 칸(어두운 홈) + 오른쪽 쓰레기통 칸
            g.fillStyle = "#2a2f34"; for i in 0..<nc { g.fillRect((0.1 + Double(i) * cw) * PX, Y(1.02), (cw - 0.02) * PX, 1.02 * PX) }
            let bx = (0.1 + Double(nc) * cw) * PX
            if w - bx > 40 { g.fillStyle = "#b4bbc0"; g.fillRect(bx + 6, Y(1.0), w - bx - 16, 0.98 * PX); g.fillStyle = "#8a9399"; g.fillRect(bx + 14, Y(0.92), w - bx - 32, 0.1 * PX); g.fillStyle = "#e8ecef"; g.font = "bold 13px sans-serif"; g.fillText("WASTE", bx + 16, Y(0.6)) }
            // 작업대 그림자
            g.fillStyle = "rgba(0,0,0,.25)"; g.fillRect(0, Y(1.08), w, 6)
            // 위: 오븐 2(검은 유리창), 커피메이커 2, 나머지 보관함(빨간 걸쇠)
            let top = 1.12, ht = 0.72; var x = 0.08
            func oven() {
                let ow = 0.5; g.fillStyle = "#8d959b"; g.fillRect(x * PX, Y(top + ht), ow * PX, ht * PX); g.fillStyle = "#14181c"; g.fillRect((x + 0.05) * PX, Y(top + ht - 0.12), (ow - 0.1) * PX, (ht - 0.3) * PX); g.fillStyle = "#e9edf0"; g.fillRect((x + 0.05) * PX, Y(top + ht - 0.06), (ow - 0.1) * PX, 5)
                g.fillStyle = "#0e2a18"; g.fillRect((x + 0.06) * PX, Y(top + 0.14), 0.16 * PX, 0.07 * PX); g.fillStyle = "#3ddc84"; g.font = "bold 12px monospace"; g.fillText("12:40", (x + 0.075) * PX, Y(top + 0.085)); g.fillStyle = "#555d63"
                for k in 0..<3 { g.beginPath(); g.arc((x + 0.3 + Double(k) * 0.06) * PX, Y(top + 0.11), 7, 0, 7); g.fill() }
                x += ow + 0.04
            }
            func coffee() {
                let cw2 = 0.34; g.fillStyle = "#1e2226"; g.fillRect(x * PX, Y(top + ht), cw2 * PX, ht * PX); g.fillStyle = "#3a4046"; g.fillRect((x + 0.04) * PX, Y(top + ht - 0.06), (cw2 - 0.08) * PX, 0.18 * PX)
                g.fillStyle = "#9aa2a8"; g.fillRect((x + 0.12) * PX, Y(top + 0.36), 0.1 * PX, 0.05 * PX); g.fillStyle = "#d8dde0"; g.fillRect((x + 0.09) * PX, Y(top + 0.3), 0.16 * PX, 0.22 * PX)   // 포트
                g.fillStyle = "#ffb84d"; g.beginPath(); g.arc((x + 0.06) * PX, Y(top + 0.6), 5, 0, 7); g.fill(); x += cw2 + 0.04
            }
            if W > 1.4 { oven() }; if W > 2.2 { oven() }; coffee(); if W > 1.9 { coffee() }
            let rest = W - x - 0.06
            if rest > 0.2 {
                let cols = Swift.max(1, Int(jsRound(rest / 0.3))), cw3 = rest / Double(cols)
                for r in 0..<2 { for c in 0..<cols {
                    let xx = x + Double(c) * cw3, yy = top + Double(r) * ht / 2
                    g.fillStyle = "#d2d7db"; g.fillRect(xx * PX + 2, Y(yy + ht / 2) + 2, cw3 * PX - 4, ht / 2 * PX - 4); g.strokeStyle = "rgba(0,0,0,.25)"; g.strokeRect(xx * PX + 2, Y(yy + ht / 2) + 2, cw3 * PX - 4, ht / 2 * PX - 4)
                    g.fillStyle = "#d33"; g.fillRect((xx + cw3 / 2) * PX - 6, Y(yy + ht / 4) - 4, 12, 8)
                } }
            }
            // 맨 위 가림판 + 조명
            g.fillStyle = "#e7eae8"; g.fillRect(0, 0, w, Y(top + ht + 0.02)); g.fillStyle = "#fff6dc"; g.fillRect(12, Y(top + ht + 0.04), w - 24, 4)
            g.fillStyle = "#5f676d"; g.font = "bold 15px sans-serif"; g.fillText("GALLEY", 16, 24)
        }, 1, 1)
    }
    struct FacArgs { var G: Group, hw: (Double, Double) -> Double, Ri: (Double) -> Double, yF: Double, yC: Double, Z0: Double, Z1: Double, ZF: Double, ZA: Double, fd: Double, ad: Double, E1: CabLay, B1: CabLay }
    static func facilities(_ c: FacArgs) -> CabFac {
        let G = c.G, hw = c.hw, Ri = c.Ri, yF = c.yF, yC = c.yC, Z0 = c.Z0, Z1 = c.Z1, ZF = c.ZF, ZA = c.ZA, fd = c.fd, ad = c.ad
        let X = ftex(), F = CabFac()
        let lamM = cabMat(["map": X.lam!, "roughness": 0.45, "side": DoubleSide]), whiteM = cabMat(["color": 0xf4f4f2, "roughness": 0.35]), steel = cabMat(["color": 0xb9c0c5, "roughness": 0.3, "metalness": 0.6]), dark = cabMat(["color": 0x2a2f34, "roughness": 0.5])
        func hullX(_ z: Double, _ y: Double) -> Double { return Swift.max(0, hw(z, y) - 0.025) }
        func yTop(_ z: Double, _ xi: Double) -> Double { return Swift.min(yC, sqrt(Swift.max(0, pow(Ri(z), 2) - xi * xi)) - 0.03) }
        func xiAt(_ z: Double) -> Double { return Swift.max(0.45, hw(z, yF + 1.0) - 1.0) }
        // 동체 곡면을 따라 깎은 칸막이 상자(안쪽 벽은 따로)
        func shell(_ sd: Double, _ z0: Double, _ z1: Double, _ xi: Double) -> Double {
            func prof(_ z: Double) -> [[Double]] {
                let yT = yTop(z, xi); var pts: [[Double]] = [[xi, yT]]; let xT = hullX(z, yT)
                if xT > xi + 0.01 { pts.append([xT, yT]) }
                for j in 1...8 { let y = yT - (yT - yF) * Double(j) / 8; pts.append([Swift.max(xi, hullX(z, y)), y]) }
                pts.append([xi, yF])
                return sd > 0 ? pts : pts.map { [-$0[0], $0[1]] }.reversed()
            }
            G.add(Mesh(sweep(z0, z1, 6, prof), lamM))
            for z in [z0, z1] {
                let pr = prof(z), sh = Shape()
                for (i, p) in pr.enumerated() { if i != 0 { sh.lineTo(p[0], p[1]) } else { sh.moveTo(p[0], p[1]) } }
                sh.closePath(); let g = ShapeGeometry(sh); g.translate(0, 0, z); G.add(Mesh(g, lamM))
            }
            return Swift.min(yTop(z0, xi), yTop(z1, xi))
        }
        // 안쪽 벽(z-y 평면, x=sd*xi). hole=[za,zb,yh] 이면 문 구멍
        func innerWall(_ sd: Double, _ z0: Double, _ z1: Double, _ xi: Double, _ yT: Double, _ hole: [Double]?, _ mat: Material? = nil) {
            let sh = Shape(); sh.moveTo(z0, yF); sh.lineTo(z1, yF); sh.lineTo(z1, yT); sh.lineTo(z0, yT); sh.closePath()
            if let hole = hole { let h = Path(); h.moveTo(hole[0], yF); h.lineTo(hole[0], yF + hole[2]); h.lineTo(hole[1], yF + hole[2]); h.lineTo(hole[1], yF); h.closePath(); sh.holes.append(h) }
            let g = ShapeGeometry(sh); let p = g.attributes["position"]!
            for i in 0..<p.count { let z = p.getX(i), y = p.getY(i); p.setXYZ(i, sd * xi, y, z) }
            g.computeVertexNormals()
            let u = g.attributes["uv"]!; for i in 0..<u.count { u.setXY(i, p.getZ(i), p.getY(i)) }
            G.add(Mesh(g, mat ?? lamM))
        }
        // 문/판(z-y 평면 사각형): 중심 z, 아래 y, 폭, 높이, 벽에서 띄울 거리
        @discardableResult func wallQuad(_ sd: Double, _ xi: Double, _ zc: Double, _ y0: Double, _ wd: Double, _ ht: Double, _ mat: Material, _ off: Double) -> Mesh {
            let g = PlaneGeometry(wd, ht); g.rotateY(sd > 0 ? -Double.pi / 2 : Double.pi / 2); let m = Mesh(g, mat); m.position.set(sd * (xi - off), y0 + ht / 2, zc)
            if sd < 0 { m.scale.x = 1 }; G.add(m); return m
        }
        // 화장실 하나. zs = 세면대 쪽 끝벽, dir = 변기 쪽 방향(+1/−1)
        @discardableResult func lav(_ sd: Double, _ z0: Double, _ z1: Double, _ zs: Double, _ dir: Double) -> Double {
            let xi = xiAt((z0 + z1) / 2), yT = shell(sd, z0, z1, xi), L = abs(z1 - z0), dz0 = zs + dir * 0.5, dz1 = zs + dir * 1.12, da = Swift.min(dz0, dz1), db = Swift.max(dz0, dz1)
            innerWall(sd, z0, z1, xi, yT, [da, db, 1.9])
            // 실내(로컬: x' 안쪽벽→동체, z' 세면대벽→변기, y 바닥 기준)
            let I = Group(); I.position.set(sd * xi, yF, zs); I.scale.set(sd, 1, dir); G.add(I)
            @discardableResult func ad_(_ g: BufferGeometry, _ m: Material, _ x: Double, _ y: Double, _ z: Double, _ rx: Double = 0, _ ry: Double = 0, _ rz: Double = 0) -> Mesh {
                let o = Mesh(g, m); o.position.set(x, y, z); o.rotation.set(rx, ry, rz); I.add(o); return o
            }
            let pv = PlaneGeometry(1.1, L); pv.rotateX(-Double.pi / 2)
            ad_(pv, cabMat(["map": X.vinyl!, "roughness": 0.6]), 0.55, 0.004, L / 2)
            ad_(rb(0.8, 0.8, 0.43, 0.02), lamM, 0.47, 0.42, 0.235); ad_(rb(0.84, 0.05, 0.47, 0.02), whiteM, 0.47, 0.845, 0.245)
            ad_(CylinderGeometry(0.13, 0.1, 0.03, 20), steel, 0.47, 0.86, 0.24); ad_(BoxGeometry(0.025, 0.11, 0.025), steel, 0.47, 0.92, 0.05); ad_(BoxGeometry(0.025, 0.02, 0.1), steel, 0.47, 0.97, 0.1)
            ad_(PlaneGeometry(0.76, 0.66), cabMat(["map": X.mirror!, "roughness": 0.08, "metalness": 0.5]), 0.47, 1.3, 0.006)
            ad_(PlaneGeometry(0.7, 0.035), MeshBasicMaterial(["color": 0xfff3d6, "fog": false]), 0.47, 1.67, 0.008)
            ad_(rb(0.1, 0.16, 0.06, 0.01), whiteM, 0.82, 1.15, 0.04)   // 비누·종이 수건
            let tz = L - 0.38; ad_(rb(0.44, 0.46, 0.26, 0.04), whiteM, 0.45, 0.23, L - 0.14); ad_(CylinderGeometry(0.2, 0.15, 0.38, 24), whiteM, 0.45, 0.19, tz)
            ad_(TorusGeometry(0.165, 0.028, 10, 28), cabMat(["color": 0xdedfdc, "roughness": 0.4]), 0.45, 0.395, tz, Double.pi / 2)
            ad_(rb(0.36, 0.42, 0.03, 0.05), cabMat(["color": 0xdedfdc, "roughness": 0.4]), 0.45, 0.62, L - 0.27, -0.18); ad_(CylinderGeometry(0.025, 0.025, 0.012, 14), steel, 0.7, 0.75, L - 0.02, Double.pi / 2)
            ad_(rb(0.6, 0.4, 0.06, 0.03), lamM, 0.45, 1.35, L - 0.04)   // 기저귀 교환대(접힘)
            ad_(CylinderGeometry(0.012, 0.012, 0.5, 8), steel, 0.92, 1.0, L * 0.55, Double.pi / 2)   // 손잡이 봉
            let ceilG = PlaneGeometry(0.45, 0.25); ceilG.rotateX(Double.pi / 2)
            ad_(ceilG, MeshBasicMaterial(["color": 0xf6f8ff, "fog": false]), 0.45, yT - yF - 0.01, L / 2)   // 천장 조명
            // 문: 닫힘(사용 중) 판 / 열림(접힌 두 장) + 문 위 표시등
            let zc = (da + db) / 2, door = wallQuad(sd, xi, zc, yF, 0.6, 1.9, cabMat(["map": X.doorO!, "roughness": 0.45]), 0.002)
            let fold = Group()
            for k in 0..<2 {
                let pg = PlaneGeometry(0.3, 1.88); let m = Mesh(pg, cabMat(["map": X.doorV!, "roughness": 0.45, "side": DoubleSide]))
                m.position.set(sd * (xi + 0.15), yF + 0.95, (dir > 0 ? db : da) + (dir > 0 ? -1 : 1) * (0.02 + Double(k) * 0.035)); m.rotation.y = 0; fold.add(m)
            }
            G.add(fold)
            let ind = wallQuad(sd, xi, zc, yF + 1.98, 0.22, 0.07, MeshBasicMaterial(["map": X.indV!, "fog": false]), 0.006)
            let q: Double = rnd01(); F.lav.append(CabLav(door, fold, ind, 5 + q * 30)); return xi
        }
        // 갤리 앞면(로컬: 앞면 z=0 이 −z 를 봄, x 가운데 기준, y 바닥)
        func galley(_ W: Double, _ px: Double, _ pz: Double, _ ry: Double, _ yT: Double) {
            if W < 0.9 { return }
            let Gg = Group(); Gg.position.set(px, yF, pz); Gg.rotation.y = ry; G.add(Gg)
            let cw = 0.33, nc = Swift.max(1, Swift.min(8, Int(floor((W - 0.45) / cw)))); let gm = cabMat(["map": galleyTex(W, nc, cw), "roughness": 0.35, "metalness": 0.25])
            let f = Mesh(PlaneGeometry(W, 1.95), gm); f.position.set(0, 0.975, -0.001); f.rotation.y = Double.pi; Gg.add(f)
            if yT - yF > 1.97 { let t = Mesh(PlaneGeometry(W, yT - yF - 1.95), lamM); t.position.set(0, 1.95 + (yT - yF - 1.95) / 2, -0.001); t.rotation.y = Double.pi; Gg.add(t) }
            let ws = Mesh(rb(W, 0.04, 0.14, 0.012), steel); ws.position.set(0, 1.06, -0.06); Gg.add(ws)   // 작업대
            for i in 0..<nc {
                let x = -W / 2 + 0.1 + Double(i) * cw + (cw - 0.02) / 2; let cf = Mesh(rb(cw - 0.05, 0.98, 0.05, 0.012), cabMat(["color": 0xd5dade, "roughness": 0.3, "metalness": 0.4])); cf.position.set(x, 0.5, -0.02); Gg.add(cf)
                let hb = Mesh(CylinderGeometry(0.011, 0.011, cw - 0.1, 8), dark); hb.rotation.z = Double.pi / 2; hb.position.set(x, 0.9, -0.06); Gg.add(hb)
                let lt = Mesh(BoxGeometry(0.05, 0.03, 0.02), cabMat(["color": i % 3 != 0 ? 0x2f9e44 : 0xc92a2a, "roughness": 0.5])); lt.position.set(x, 0.8, -0.05); Gg.add(lt)
            }
            for x in [-W / 2 + 0.33, -W / 2 + 0.87] where x + 0.25 < W / 2 { let h = Mesh(CylinderGeometry(0.01, 0.01, 0.36, 8), steel); h.rotation.z = Double.pi / 2; h.position.set(x, 1.79, -0.03); Gg.add(h) }   // 오븐 손잡이
        }
        // 사인(천장에 매단 화장실 안내등)
        func sign(_ x: Double, _ z: Double) {
            let g = BoxGeometry(0.32, 0.13, 0.05), m = Mesh(g, materials: [dark, dark, dark, dark, MeshBasicMaterial(["map": X.signV!, "fog": false]), MeshBasicMaterial(["map": X.signV!, "fog": false])]); m.position.set(x, yC - 0.1, z); G.add(m)
            let rod = Mesh(CylinderGeometry(0.008, 0.008, 0.12, 6), steel); rod.position.set(x, yC - 0.01, z); G.add(rod); F.signs.append(m)
        }
        // 앞쪽 구역
        if fd > 0 {
            let z0 = Z0 + 0.02, z1 = ZF - 0.7; lav(-1, z0, z1, z1, -1); let xi = xiAt((z0 + z1) / 2), yT = shell(1, z0, z1, xi); innerWall(1, z0, z1, xi, yT, nil); galley(z1 - z0 - 0.1, xi - 0.002, (z0 + z1) / 2, Double.pi / 2, yT)
            for ax in c.B1.aisles { sign(ax, ZF - 0.35) }
        }
        // 뒤쪽 구역
        if ad > 0 {
            let z0 = ZA + 0.75, z1 = Z1 - 0.02; let xi = lav(-1, z0, z1, z0, 1); lav(1, z0, z1, z0, 1); let zg = Z1 - 0.8, yT = yTop(zg, 0)
            galley(2 * (xi - 0.03), 0, zg, 0, Swift.min(yC, yT))   // 가운데 갤리 몸통(옆·위 막음)
            let body = Mesh(BoxGeometry(2 * (xi - 0.03), Swift.min(yC, yT) - yF, 0.78), lamM); body.position.set(0, yF + (Swift.min(yC, yT) - yF) / 2, zg + 0.39); G.add(body)
            for ax in c.E1.aisles { sign(ax, ZA + 0.35) }
        }
        return F
    }
    // 화장실 사용 상태 바꾸기(승객 있을 때만 사용 중이 될 수 있음)
    static func facTick(_ dt: Double) {
        guard let F = CV.fac else { return }
        let X = ftex(), busy = Int(CV.pax) > 0; var any = false
        for o in F.lav {
            o.t -= dt
            if o.t <= 0 || (!busy && o.occ) {
                let q: Double = rnd01(); o.occ = busy ? (q < 0.45) : false; let q2: Double = rnd01(); o.t = 20 + q2 * 70; o.door.visible = o.occ; o.fold.visible = !o.occ
                let im = o.ind.material as! MeshBasicMaterial; im.map = o.occ ? X.indO : X.indV; im.needsUpdate = true
            }
            if !o.occ { any = true }
        }
        let m: Texture = any ? X.signV : X.signO
        for s in F.signs { for k in [4, 5] { if let bm = s.materials[k] as? MeshBasicMaterial, bm.map !== m { bm.map = m; bm.needsUpdate = true } } }
    }
}
