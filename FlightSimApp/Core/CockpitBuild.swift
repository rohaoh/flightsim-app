// 08-cockpit.js (4/5): 조종석 3D 모델 (rbox, 셸 텍스처, buildCockpit)
import Foundation

var RBG: [String: BufferGeometry] = [:]
func rbox(_ w: Double, _ h: Double, _ d: Double) -> BufferGeometry {
    let r = Swift.min(0.012, w * 0.3, h * 0.3, d * 0.3), k = [w, h, d].map { toFixed($0, 3) }.joined(separator: ",")
    if let g = RBG[k] { return g }
    let sh = Shape(), a = w / 2 - r, b = h / 2 - r
    sh.moveTo(-a, -b); sh.lineTo(a, -b); sh.lineTo(a, b); sh.lineTo(-a, b); sh.closePath()
    let dp = Swift.max(0.0001, d - 2 * r)
    var o = ExtrudeOptions(); o.depth = dp; o.bevelEnabled = true; o.bevelThickness = r; o.bevelSize = r; o.bevelSegments = 2; o.curveSegments = 1
    let g = ExtrudeGeometry(sh, o); g.translate(0, 0, -dp / 2); RBG[k] = g; return g
}
final class CkShellKit { var wall: CanvasTexture, ceil: CanvasTexture, carpet: CanvasTexture, fabric: CanvasTexture, cb: CanvasTexture, shield: CanvasTexture, rmp: CanvasTexture
    init(wall: CanvasTexture, ceil: CanvasTexture, carpet: CanvasTexture, fabric: CanvasTexture, cb: CanvasTexture, shield: CanvasTexture, rmp: CanvasTexture) { self.wall = wall; self.ceil = ceil; self.carpet = carpet; self.fabric = fabric; self.cb = cb; self.shield = shield; self.rmp = rmp } }
var CKS: CkShellKit? = nil
func ckShellTex() -> CkShellKit {
    if let c = CKS { return c }
    func mk(_ w: Int, _ h: Int, _ fn: (Canvas2DContext, Double, Double) -> Void, _ rx: Double = 1, _ ry: Double = 1) -> CanvasTexture {
        let c = Canvas2D(w, h); let g = c.getContext("2d"); fn(g, Double(w), Double(h))
        let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA); t.wrapS = RepeatWrapping; t.wrapT = RepeatWrapping; t.repeat_.set(rx, ry); return t
    }
    func noise(_ g: Canvas2DContext, _ w: Double, _ h: Double, _ n: Int, _ a: Double) {
        for _ in 0..<n { g.fillStyle = random() < 0.5 ? "rgba(255,255,255," + jsNumberString(rnd(0.01, a)) + ")" : "rgba(0,0,0," + jsNumberString(rnd(0.02, a * 1.6)) + ")"; g.fillRect(rnd(0, w), rnd(0, h), rnd(1, 3), rnd(1, 3)) }
    }
    let kit = CkShellKit(
        wall: mk(256, 256, { g, w, h in
            g.fillStyle = "#4a4f54"; g.fillRect(0, 0, w, h); noise(g, w, h, 2500, 0.05); g.strokeStyle = "rgba(0,0,0,.5)"; g.lineWidth = 3; g.strokeRect(0, 0, w, h); g.beginPath(); g.moveTo(w / 2, 0); g.lineTo(w / 2, h); g.stroke(); g.strokeStyle = "rgba(255,255,255,.14)"; g.lineWidth = 2; g.strokeRect(5, 5, w - 10, h - 10); g.fillStyle = "rgba(0,0,0,.5)"
            for (x, y) in [(12.0, 12.0), (w - 12, 12), (12, h - 12), (w - 12, h - 12)] { g.beginPath(); g.arc(x, y, 3, 0, 7); g.fill() }
        }, 2, 2),
        ceil: mk(256, 256, { g, w, h in g.fillStyle = "#5a6066"; g.fillRect(0, 0, w, h); noise(g, w, h, 1800, 0.04); g.strokeStyle = "rgba(0,0,0,.35)"; g.lineWidth = 2; g.strokeRect(0, 0, w, h) }, 3, 4),
        carpet: mk(128, 128, { g, w, h in g.fillStyle = "#2a2e34"; g.fillRect(0, 0, w, h); noise(g, w, h, 3000, 0.14) }, 4, 6),
        fabric: mk(128, 128, { g, w, h in
            g.fillStyle = "#2c3646"; g.fillRect(0, 0, w, h); noise(g, w, h, 1500, 0.08); g.strokeStyle = "rgba(255,255,255,.1)"; g.lineWidth = 2
            var x = 8.0; while x < w { g.beginPath(); g.moveTo(x, 0); g.lineTo(x, h); g.stroke(); x += 16 }
        }, 2, 2),
        cb: mk(512, 460, { g, w, h in
            g.fillStyle = "#0b0d0f"; g.fillRect(0, 0, w, h); g.fillStyle = "#d6dde2"; g.font = "bold 18px sans-serif"; g.textAlign = "center"; g.fillText("CIRCUIT BREAKERS", w / 2, 22); g.font = "bold 11px sans-serif"
            let rowsL = Array("ABCDEFGHJKLM")
            for r in 0..<12 {
                g.fillStyle = "#8a949b"; g.textAlign = "left"; g.fillText(String(rowsL[r]), 6, 52 + Double(r) * 32)
                for c in 0..<19 {
                    let x = 34 + Double(c) * 24, y = 46 + Double(r) * 32, q: Double = random()
                    g.fillStyle = "#1b2024"; g.fillRect(x - 8, y - 12, 16, 26); g.fillStyle = q < 0.55 ? "#e6e9ea" : q < 0.8 ? "#15181a" : "#d6b800"; g.beginPath(); g.arc(x, y, 6, 0, 7); g.fill(); g.strokeStyle = "#59636b"; g.lineWidth = 1; g.stroke()
                    if r % 3 == 2 { g.fillStyle = "#8a949b"; g.fillRect(x - 9, y + 16, 18, 1) }
                }
            }
        }, 1, 1),
        shield: mk(256, 256, { g, w, h in
            g.fillStyle = "#121417"; g.fillRect(0, 0, w, h); noise(g, w, h, 5000, 0.07); g.strokeStyle = "rgba(255,255,255,.07)"; g.lineWidth = 2
            var x = 0.0; while x < w { g.beginPath(); g.moveTo(x, 0); g.lineTo(x, h); g.stroke(); x += 64 }
        }, 6, 2),
        rmp: mk(256, 96, { g, w, h in
            g.fillStyle = "#14181b"; g.fillRect(0, 0, w, h)
            for i in 0..<2 {
                let x = 8 + Double(i) * 124
                g.fillStyle = "#07090a"; g.fillRect(x, 8, 116, 80); g.strokeStyle = "#59636b"; g.lineWidth = 2; g.strokeRect(x, 8, 116, 80); g.fillStyle = "#02060a"; g.fillRect(x + 8, 14, 100, 26)
                g.save(); g.shadowColor = "#ff9a1f"; g.shadowBlur = 8; g.fillStyle = "#ffb347"; g.font = "bold 20px monospace"; g.textAlign = "center"; g.fillText(i != 0 ? "121.500" : "118.700", x + 58, 34); g.restore()
                g.fillStyle = "#d6dde2"; g.font = "bold 10px sans-serif"; g.fillText(i != 0 ? "VHF 2" : "VHF 1", x + 58, 54)
                for b in 0..<5 { g.fillStyle = "#2b3238"; g.fillRect(x + 8 + Double(b) * 21, 62, 18, 18); g.strokeStyle = "#000"; g.strokeRect(x + 8 + Double(b) * 21, 62, 18, 18) }
            }
        }, 1, 1))
    CKS = kit; return kit
}

/// buildCockpit() 가 돌려주는 객체 (원본의 R0)
final class CkBtnRec { var x: Double, y: Double, l: String, k: String, cap: Mesh, mt: MeshStandardMaterial, oc: Int, g: (() -> Bool)?, hs: HotRec? = nil
    init(x: Double, y: Double, l: String, k: String, cap: Mesh, mt: MeshStandardMaterial, oc: Int, g: (() -> Bool)?) { self.x = x; self.y = y; self.l = l; self.k = k; self.cap = cap; self.mt = mt; self.oc = oc; self.g = g } }
final class YkRec { var g: Group, wh: Group; init(_ g: Group, _ wh: Group) { self.g = g; self.wh = wh } }
final class OsRec { var k: String, lv: Group, tip: Mesh, g: (() -> Bool)?; init(_ k: String, _ lv: Group, _ tip: Mesh, _ g: (() -> Bool)?) { self.k = k; self.lv = lv; self.tip = tip; self.g = g } }
final class EsRec { var lamp: Mesh, lv: Group, tip: Mesh; init(_ lamp: Mesh, _ lv: Group, _ tip: Mesh) { self.lamp = lamp; self.lv = lv; self.tip = tip } }
final class ShRec { var m: Mesh, k: Double; init(_ m: Mesh, _ k: Double) { self.m = m; self.k = k } }
final class SltRec { var l: PointLight, i: [Double]; init(_ l: PointLight, _ i: [Double]) { self.l = l; self.i = i } }
final class WprRec { var g: Group, s: Double; init(_ g: Group, _ s: Double) { self.g = g; self.s = s } }
final class CockpitKit {
    var G: Group = Group()
    var PDK: [PadDeck] = [], PWO: [Mesh] = [], PWB: CkTex! = nil, FK: [Group] = [], SH: [ShRec] = []
    var L: PointLight! = nil
    var pan: Mesh! = nil, OG: Mesh! = nil, YK: [YkRec] = [], TL: [Group] = [], TW: [Group] = [], FL: Group! = nil, SB: Group! = nil, GH: Group! = nil, GL: [Mesh] = []
    var WM: Mesh! = nil, CM: Mesh! = nil, WG: [Mesh] = [], ES: [EsRec] = [], PG: Group! = nil, BT: [CkBtnRec] = [], OS: [OsRec] = [], MC: [Mesh] = []
    var LX: [SltRec] = [], STR: [MeshBasicMaterial] = [], SPL: [MeshBasicMaterial] = [], SLT: [SltRec] = [], GLW: [MeshBasicMaterial] = []
    var PLT: Mesh? = nil, EXT: [Mesh] = [], LCDM: [Mesh] = [], BLM: [Mesh] = [], WPR: [WprRec] = []
    var hs: [HotRec]? = nil
}
var CK: CockpitKit? = nil

/// ext/86-cockpit-plus 가 감싸므로 호출은 buildCockpitHook 를 거친다 (원본의 window.buildCockpit 대응)
var buildCockpitHook: () -> CockpitKit = { buildCockpitBase() }
func buildCockpit() -> CockpitKit { return buildCockpitHook() }
func buildCockpitBase() -> CockpitKit {
    if CKT == nil { CKT = ckTextures() }; let KT = CKT!
    let G = Group(); G.position.set(0, 2.5, -13.6); G.visible = false; P.add(G)
    func M(_ c: Int, _ r: Double? = nil, _ m: Double? = nil) -> MeshStandardMaterial { return MeshStandardMaterial(["color": c, "roughness": r ?? 0.85, "metalness": m ?? 0, "emissive": 0x07090b]) }
    let dk = M(0x1d2226), dk2 = M(0x2a3138), mtl = M(0x8a929a, 0.18, 0.85), blk = M(0x08090b, 0.7), sea = M(0x353a40, 0.95), rd = M(0xb8261a, 0.3, 0.1), dkg = M(0x20262b, 0.28, 0.15)
    _ = sea
    func hasMap(_ m: Material) -> Bool { return ((m as? MeshStandardMaterial)?.map != nil) || ((m as? MeshBasicMaterial)?.map != nil) }
    @discardableResult func bx(_ w: Double, _ h: Double, _ d: Double, _ m: Material, _ x: Double, _ y: Double, _ z: Double, _ p: Object3D? = nil) -> Mesh {
        let o = mesh(hasMap(m) || Swift.max(w, h, d) > 0.7 ? BoxGeometry(w, h, d) : rbox(w, h, d), m, x, y, z); (p ?? G).add(o); return o
    }
    @discardableResult func pln(_ map: Texture, _ w: Double, _ h: Double, _ x: Double, _ y: Double, _ z: Double, _ p: Object3D? = nil) -> Mesh {
        let o = Mesh(PlaneGeometry(w, h), MeshBasicMaterial(["map": map, "toneMapped": false])); o.position.set(x, y, z); (p ?? G).add(o); return o
    }
    @discardableResult func dot(_ col: Int, _ r: Double, _ x: Double, _ y: Double, _ z: Double, _ p: Object3D) -> Mesh {
        let o = Mesh(CircleGeometry(r, 16), MeshBasicMaterial(["color": col, "toneMapped": false])); o.position.set(x, y, z); p.add(o); return o
    }
    let D = 2.85, ZC = -0.425; _ = D; _ = ZC
    let CT = ckShellTex()
    func TM(_ map: Texture, _ r: Double? = nil) -> MeshStandardMaterial { return MeshStandardMaterial(["map": map, "bumpMap": map, "bumpScale": 2, "roughness": (r == nil || r == 0) ? 0.9 : r!, "metalness": 0, "emissive": 0x090b0d]) }
    let wallM = TM(CT.wall), ceilM = TM(CT.ceil), carM = TM(CT.carpet, 0.97), seatM = TM(CT.fabric, 0.8), gsM = TM(CT.shield, 0.96), leaM = M(0x2a2420, 0.55, 0.05)
    bx(2.6, 0.06, 3.45, carM, 0, -1.25, -0.125); bx(2.6, 0.06, 3.45, ceilM, 0, 1.15, -0.125); bx(2.6, 2.4, 0.08, wallM, 0, -0.05, 1.6)
    for zz in [0.35, -0.75] { let dl = mesh(CylinderGeometry(0.09, 0.09, 0.02, 18), MeshBasicMaterial(["color": 0xfff2d0, "toneMapped": false]), 0, 1.11, zz); G.add(dl) }
    bx(0.95, 1.95, 0.05, M(0x6c7378, 0.7), -0.45, -0.26, 1.55); bx(1.02, 0.05, 0.07, dk2, -0.45, 0.73, 1.56); bx(0.05, 1.95, 0.07, dk2, -0.95, -0.26, 1.56); bx(0.05, 1.95, 0.07, dk2, 0.05, -0.26, 1.56); bx(0.04, 0.16, 0.05, mtl, -0.12, -0.3, 1.5); bx(0.1, 0.14, 0.02, blk, -0.12, -0.05, 1.52); bx(0.05, 0.012, 0.012, MeshBasicMaterial(["color": 0x2cff7a, "toneMapped": false]), -0.12, -0.0, 1.51)
    G.add(mesh(CylinderGeometry(0.07, 0.07, 0.32, 14), rd, -1.15, -0.78, 1.45), mesh(CylinderGeometry(0.02, 0.02, 0.1, 8), mtl, -1.15, -0.57, 1.45))
    bx(0.45, 0.08, 0.45, seatM, 0.9, -0.45, 1.2); bx(0.45, 0.8, 0.08, seatM, 0.9, -0.05, 1.52); bx(0.06, 0.8, 0.06, dk2, 0.9, -0.85, 1.2)
    for s in [-1.0, 1.0] {
        bx(0.08, 2.4, 1.9, wallM, s * 1.29, -0.05, 0.65); bx(0.08, 1.05, 1.55, dk2, s * 1.29, -0.745, -1.075); bx(0.08, 0.34, 1.55, dk2, s * 1.29, 0.98, -1.075); bx(0.07, 1.3, 0.1, dk, s * 1.24, 0.39, -1.78); bx(0.07, 1.2, 0.08, dk, s * 1.27, 0.38, -0.35); bx(0.1, 0.05, 1.5, blk, s * 1.27, -0.19, -1.1)
        do { let cbp = Mesh(PlaneGeometry(1.0, 0.9), TM(CT.cb, 0.6)); cbp.position.set(s * 1.245, 0.15, 0.85); cbp.rotation.y = -s * Double.pi / 2; G.add(cbp); bx(0.03, 0.95, 1.06, dk2, s * 1.255, 0.15, 0.85) }
        do {
            let sx = s * 0.5; bx(0.5, 0.12, 0.52, seatM, sx, -0.62, 0.15); bx(0.46, 0.06, 0.5, seatM, sx, -0.54, 0.15); bx(0.5, 0.9, 0.14, seatM, sx, -0.1, 0.46).rotation.x = -0.08; bx(0.1, 0.55, 0.2, seatM, sx - 0.2, -0.45, 0.3); bx(0.1, 0.55, 0.2, seatM, sx + 0.2, -0.45, 0.3)
            bx(0.3, 0.26, 0.12, leaM, sx, 0.52, 0.5); bx(0.04, 0.3, 0.08, mtl, sx - 0.08, 0.36, 0.5); bx(0.04, 0.3, 0.08, mtl, sx + 0.08, 0.36, 0.5)
            bx(0.08, 0.05, 0.42, dk2, sx - s * 0.27, -0.4, 0.12); bx(0.04, 0.2, 0.05, dk, sx - s * 0.27, -0.5, 0.3)
            bx(0.045, 0.75, 0.012, M(0x15181a, 0.8), sx - 0.1, 0.2, 0.395); bx(0.045, 0.75, 0.012, M(0x15181a, 0.8), sx + 0.1, 0.2, 0.395); bx(0.06, 0.03, 0.014, mtl, sx, -0.05, 0.4)
            bx(0.3, 0.6, 0.3, dk, sx, -0.95, 0.2); bx(0.44, 0.04, 1.0, mtl, sx, -1.2, 0.3)
        }
        bx(0.5, 0.45, 1.1, dk2, s * 1.02, -0.98, -0.15); bx(0.36, 0.012, 0.5, blk, s * 1.02, -0.753, -0.3); bx(0.12, 0.012, 0.14, dkg, s * 1.1, -0.753, 0.25)
        G.add(mesh(CylinderGeometry(0.012, 0.012, 0.09, 10).rotateZ(Double.pi / 2), mtl, s * 1.12, -0.72, -0.62), mesh(SphereGeometry(0.022, 12, 8), dkg, s * 1.07, -0.72, -0.62))
        for o in [-0.11, 0.11] { let p = bx(0.14, 0.2, 0.02, mtl, s * 0.5 + o, -1.08, -0.68); p.rotation.x = -0.5 }; bx(0.4, 0.04, 0.3, dk2, s * 0.5, -1.2, -0.62)
    }
    bx(2.6, 0.07, 0.3, dk, 0, 1.03, -1.8); bx(0.06, 1.2, 0.1, dk, 0, 0.38, -1.8); bx(0.06, 1.2, 0.012, blk, 0, 0.38, -1.745); bx(0.012, 1.2, 0.02, dk2, -0.032, 0.38, -1.74); bx(0.012, 1.2, 0.02, dk2, 0.032, 0.38, -1.74)
    for s in [-1.0, 1.0] {
        let ap = bx(0.045, 1.28, 0.08, dk, s * 0.8, 0.36, -1.8); ap.rotation.z = -s * 0.09; bx(0.05, 1.28, 0.012, blk, s * 0.8, 0.36, -1.752).rotation.z = -s * 0.09
        bx(0.06, 0.04, 1.4, dk, s * 1.27, 0.9, -1.0); bx(0.06, 0.04, 1.4, dk, s * 1.27, -0.2, -1.0); bx(0.03, 0.04, 1.4, blk, s * 1.22, 0.77, -1.0)
    }
    bx(2.5, 0.05, 0.06, blk, 0, 0.77, -1.77); bx(2.5, 0.04, 0.05, blk, 0, -0.19, -1.77)
    do {
        let og = Group(); og.position.set(0, 0.89, -0.69); og.rotation.x = 1.133; og.scale.setScalar(1.2); G.add(og); bx(2.0, 0.05, 0.04, dk2, 0, 0.25, 0, og); bx(2.0, 0.05, 0.04, dk2, 0, -0.25, 0, og); bx(0.05, 0.5, 0.04, dk2, -0.98, 0, 0, og); bx(0.05, 0.5, 0.04, dk2, 0.98, 0, 0, og); bx(0.05, 0.5, 0.04, dk2, 0, 0, 0, og).visible = false
    }
    bx(2.4, 0.22, 0.05, dk2, 0, 1.04, -0.99); bx(0.05, 0.4, 0.75, dk2, -1.2, 0.95, -0.7); bx(0.05, 0.4, 0.75, dk2, 1.2, 0.95, -0.7)
    bx(2.5, 0.07, 0.65, gsM, 0, -0.255, -1.425); bx(2.5, 0.012, 0.6, gsM, 0, -0.214, -1.425); G.add(mesh(CylinderGeometry(0.035, 0.035, 2.5, 14).rotateZ(Double.pi / 2), gsM, 0, -0.25, -1.1)); bx(2.5, 0.4, 0.1, dk, 0, -1.05, -0.85)
    let gl = Mesh(PlaneGeometry(2.4, 0.76), MeshBasicMaterial(["map": KT.shn.t, "transparent": true, "opacity": 0.1, "depthWrite": false, "toneMapped": false])); gl.position.set(0, 0.16, -1.76); G.add(gl); gl.material.blending = AdditiveBlending
    let PG = Group(); PG.position.set(0, -0.522, -1.025); PG.rotation.x = -0.4712; G.add(PG)
    var SH: [ShRec] = []
    @discardableResult func sheen(_ w: Double, _ h: Double, _ x: Double, _ y: Double, _ z: Double, _ p: Object3D, _ k: Double) -> Mesh {
        let m = Mesh(PlaneGeometry(w, h), MeshBasicMaterial(["map": KT.shn.t, "transparent": true, "opacity": 0.1, "blending": AdditiveBlending, "depthWrite": false, "toneMapped": false])); m.position.set(x, y, z); m.renderOrder = 6; p.add(m); SH.append(ShRec(m, k)); return m
    }
    let pan = pln(KT.pan.t, 2.4, 0.6, 0, 0, 0, PG)
    sheen(2.4, 0.6, 0, 0, 0.007, PG, 0.5)
    pln(KT.pfd.t, 0.42, 0.2, -0.9, 0.025, 0.004, PG)
    do {
        func mh(_ y: Double, _ top: Bool) -> Mesh {
            let o = pln(KT.eic.t, 0.3, 0.098, 0, y, 0.004, PG), u = o.geometry.attributes["uv"]!
            for i in 0..<u.count { u.setY(i, u.getY(i) * 0.5 + (top ? 0.5 : 0)) }; return o
        }
        _ = mh(0.075, true); _ = mh(-0.027, false)
    }
    do {
        let SBc = Canvas2D(128, 256); let SBt = CanvasTexture(SBc); SBt.encoding = sRGBEncoding; SBt.anisotropy = Int(MAXA); STBY = CkTex(SBc, SBt); ckStby(STBY!.g); SBt.needsUpdate = true; pln(SBt, 0.1, 0.2, -0.26, 0.025, 0.004, PG)
        for sx in [-1.0, 1.0] {
            let c = Canvas2D(256, 128); let g = c.getContext("2d"); g.fillStyle = "#0b0d0f"; g.fillRect(0, 0, 256, 128); g.strokeStyle = "#59636b"; g.lineWidth = 4; g.strokeRect(2, 2, 252, 124); g.save(); g.shadowColor = "#3ddc84"; g.shadowBlur = 10; g.fillStyle = "#3ddc84"; g.font = "bold 34px monospace"; g.textAlign = "center"; g.fillText("Std", 128, 48); g.restore()
            g.fillStyle = "#8a949b"; g.font = "bold 14px sans-serif"; g.fillText("BARO  LS  CSTR  WPT  VOR.D", 128, 76)
            for i in 0..<5 { g.fillStyle = "#2b3238"; g.fillRect(24 + Double(i) * 42, 88, 34, 26); g.fillStyle = i % 2 != 0 ? "#2cff7a" : "#ffb020"; g.fillRect(30 + Double(i) * 42, 92, 22, 3) }
            let t = CanvasTexture(c); t.encoding = sRGBEncoding; pln(t, 0.2, 0.1, sx * 0.62, 0.19, 0.004, PG)
        }
    }
    pln(KT.nd.t, 0.3, 0.2, -0.5, 0.025, 0.004, PG); pln(KT.mcp.t, 0.88, 0.11, 0, 0.19, 0.004, PG)
    let EXT = [pln(KT.pfd2.t, 0.42, 0.2, 0.9, 0.025, 0.004, PG), pln(KT.nd2.t, 0.3, 0.2, 0.5, 0.025, 0.004, PG)]; var LCDM: [Mesh] = []
    do {
        let lm = MeshBasicMaterial(["map": KT.lcd.t, "transparent": true, "depthWrite": false, "toneMapped": false])
        for a in [(0.42, -0.9), (0.3, -0.5), (0.3, 0.0), (0.3, 0.5), (0.42, 0.9)] { let o = Mesh(PlaneGeometry(a.0, 0.2), lm); o.position.set(a.1, 0.025, 0.006); o.renderOrder = 5; PG.add(o); LCDM.append(o) }
    }
    sheen(0.42, 0.2, -0.9, 0.025, 0.008, PG, 1); sheen(0.3, 0.2, -0.5, 0.025, 0.008, PG, 1); sheen(0.3, 0.2, 0, 0.025, 0.008, PG, 1); sheen(0.3, 0.2, 0.5, 0.025, 0.008, PG, 1); sheen(0.42, 0.2, 0.9, 0.025, 0.008, PG, 1); sheen(0.88, 0.11, 0, 0.19, 0.008, PG, 0.8); SH.append(ShRec(gl, 1.2))
    func mkLens(_ x: Double, _ a: String, _ b: String) -> Mesh {
        let c = Canvas2D(128, 112); let g = c.getContext("2d"); g.fillStyle = "#f4f1ea"; g.fillRect(0, 0, 128, 112)
        let gr = g.createRadialGradient(64, 56, 10, 64, 56, 84); gr.addColorStop(0, "rgba(255,255,255,0)"); gr.addColorStop(1, "rgba(0,0,0,.3)"); g.fillStyle = gr; g.fillRect(0, 0, 128, 112)
        g.strokeStyle = "rgba(0,0,0,.2)"; g.lineWidth = 2; g.strokeRect(3, 3, 122, 106); g.beginPath(); g.moveTo(8, 56); g.lineTo(120, 56); g.stroke()
        g.fillStyle = "#4a4a4a"; g.font = "bold 25px sans-serif"; g.textAlign = "center"; g.fillText(a, 64, 42); g.fillText(b, 64, 86)
        let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA)
        bx(0.07, 0.062, 0.012, blk, x, 0.19, 0.0, PG); bx(0.062, 0.054, 0.004, mtl, x, 0.19, 0.0055, PG)
        let o = Mesh(PlaneGeometry(0.054, 0.047), MeshBasicMaterial(["map": t, "color": 0x3a0c08, "toneMapped": false])); o.position.set(x, 0.19, 0.0078); PG.add(o); return o
    }
    let WM = mkLens(-1.12, "MASTER", "WARN"), CM = mkLens(-1.04, "MASTER", "CAUT")
    var WG: [Mesh] = []
    for (i, col) in [0xff3b2a, 0xffa020].enumerated() {
        let m = MeshBasicMaterial(["map": glowTex(), "color": col, "transparent": true, "opacity": 0, "blending": AdditiveBlending, "depthWrite": false, "toneMapped": false]), o = Mesh(PlaneGeometry(0.2, 0.17), m)
        o.position.set(-1.12 + Double(i) * 0.08, 0.19, 0.016); o.renderOrder = 8; PG.add(o); WG.append(o)
    }
    let gls = MeshStandardMaterial(["color": 0xffffff, "roughness": 0.06, "metalness": 0, "transparent": true, "opacity": 0.2, "depthWrite": false])
    do { for x in [-1.12, -1.04] { let d = Mesh(PlaneGeometry(0.056, 0.049), gls); d.position.set(x, 0.19, 0.0085); d.renderOrder = 6; PG.add(d) } }
    var GLW: [MeshBasicMaterial] = []
    do {
        func gm(_ w: Double, _ h: Double, _ x: Double, _ y: Double, _ c: Int, _ k: Double) {
            let m = MeshBasicMaterial(["map": glowTex(), "color": c, "transparent": true, "opacity": 0, "blending": AdditiveBlending, "depthWrite": false, "toneMapped": false]); m.userData["k"] = k
            let o = Mesh(PlaneGeometry(w, h), m); o.position.set(x, y, 0.012); o.renderOrder = 7; PG.add(o); GLW.append(m)
        }
        gm(0.7, 0.45, -0.9, 0.025, 0x9fe8ff, 1); gm(0.5, 0.4, -0.5, 0.025, 0x9fe8ff, 0.9); gm(0.5, 0.4, 0, 0.025, 0x9fffd0, 0.9); gm(0.5, 0.4, 0.5, 0.025, 0x9fe8ff, 0.9); gm(0.7, 0.45, 0.9, 0.025, 0x9fe8ff, 1); gm(1.5, 0.3, 0, 0.19, 0xffa030, 0.8); gm(2.4, 0.22, 0, -0.2, 0xff9a30, 0.45)
    }
    let GL = [0.6, 0.65, 0.7].map { x in dot(0x16261c, 0.014, x, -0.1, 0.005, PG) }
    let ES: [EsRec] = [-0.13, 0, 0.13].map { x in
        let lamp = dot(0xff3b2a, 0.013, x, -0.158, 0.006, PG); bx(0.05, 0.07, 0.01, blk, x, -0.225, 0.004, PG)
        let lv = Group(); lv.position.set(x, -0.225, 0.01); PG.add(lv); lv.add(mesh(CylinderGeometry(0.006, 0.006, 0.045, 8).rotateX(Double.pi / 2), mtl, 0, 0, 0.022))
        let tip = Mesh(SphereGeometry(0.011, 10, 8), MeshBasicMaterial(["color": 0xff3b2a, "toneMapped": false])); tip.position.set(0, 0, 0.047); lv.add(tip); return EsRec(lamp, lv, tip)
    }
    let GH = Group(); GH.position.set(0.65, -0.175, 0.012); PG.add(GH)
    GH.add(mesh(CylinderGeometry(0.009, 0.009, 0.05, 8).rotateX(Double.pi / 2), mtl, 0, 0, 0.025), mesh(CylinderGeometry(0.026, 0.026, 0.014, 16).rotateX(Double.pi / 2), rd, 0, 0, 0.056))
    let FK: [Group] = [-0.2871, -0.1152, 0.0568, 0.2287].map { x in
        let kn = Group(); kn.position.set(x, 0.19, 0.006); PG.add(kn)
        kn.add(mesh(CylinderGeometry(0.021, 0.023, 0.016, 20).rotateX(Double.pi / 2), { let m = M(0x15181a, 0.35, 0.7); m.flatShading = true; return m }(), 0, 0, 0.008))
        kn.add(mesh(CylinderGeometry(0.015, 0.015, 0.006, 24).rotateX(Double.pi / 2), mtl, 0, 0, 0.018)); bx(0.003, 0.012, 0.002, M(0xf2f4f5, 0.4), 0, 0.009, 0.022, kn); return kn
    }
    let MCL: [Mesh] = {
        let c = Canvas2D(256, 440); let g = c.getContext("2d"); g.fillStyle = "#14181b"; g.fillRect(0, 0, 256, 440); g.strokeStyle = "#4a545b"; g.lineWidth = 3; g.strokeRect(2, 2, 252, 436)
        g.fillStyle = "#020503"; g.fillRect(18, 14, 220, 166); g.strokeStyle = "#000"; g.lineWidth = 4; g.strokeRect(18, 14, 220, 166)
        g.font = "bold 14px monospace"; g.textAlign = "center"; g.fillStyle = "#fff"; g.fillText("ACTIVE / F-PLN", 128, 34)
        g.textAlign = "left"; let ln: [(String, String)] = [("FROM", "#9fb3c1"), ("  " + (RW.first?.sn ?? "----"), "#2cff7a"), ("TO", "#9fb3c1"), ("  ----", "#ff6bd6"), ("DIST  TIME", "#9fb3c1"), ("  ---   --:--", "#3dc0ff")]
        for (i, l) in ln.enumerated() { g.fillStyle = l.1; g.fillText(l.0, 26, 58 + Double(i) * 20) }
        g.fillStyle = "#2cff7a"; g.fillText("<RETURN", 26, 174)
        g.fillStyle = "#59636b"; for i in 0..<6 { g.fillRect(4, 28 + Double(i) * 24, 10, 12); g.fillRect(242, 28 + Double(i) * 24, 10, 12) }
        let fk = ["DIR", "PROG", "PERF", "INIT", "DATA", "F-PLN", "RAD", "FUEL", "SEC", "ATC", "MENU", "AIRPT"]
        for (i, t) in fk.enumerated() { let x = 14 + Double(i % 4) * 58, y = 192 + Double(i / 4) * 24; g.fillStyle = "#2b3238"; g.fillRect(x, y, 52, 19); g.strokeStyle = "#07090a"; g.lineWidth = 2; g.strokeRect(x, y, 52, 19); g.fillStyle = "#e6ebee"; g.font = "bold 10px sans-serif"; g.textAlign = "center"; g.fillText(t, x + 26, y + 13) }
        for (i, t) in MCKS.enumerated() { let x = 13 + Double(i % 6) * 40, y = 270 + Double(i / 6) * 23; g.fillStyle = i < 12 ? "#3a4249" : "#2b3238"; g.fillRect(x, y, 35, 18); g.strokeStyle = "#07090a"; g.lineWidth = 2; g.strokeRect(x, y, 35, 18); g.fillStyle = "#e6ebee"; g.font = "bold 11px sans-serif"; g.textAlign = "center"; g.fillText(t, x + 17, y + 13) }
        let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA); MCDR = CkTex(c, t)
        return [-0.135, 0.135].map { x in
            let gm = Group(); gm.position.set(x, -0.615, -0.5); gm.rotation.x = -1.25; G.add(gm); bx(0.158, 0.2618, 0.05, dk2, 0, 0, -0.0245, gm)
            let pl = Mesh(PlaneGeometry(0.15, 0.2578), MeshBasicMaterial(["map": t, "toneMapped": false])); pl.position.z = 0.0015; gm.add(pl); bx(0.13, 0.06, 0.3, dk, x, -0.695, -0.5); bx(0.13, 0.08, 0.06, dk, x, -0.66, -0.62); return pl
        }
    }()
    let yk = M(0x16191c, 0.5, 0.3), rub = M(0x0b0c0d, 0.9); var YK: [YkRec] = []
    for s in [-1.0, 1.0] {
        let y = Group(); y.position.set(s * 0.95, -0.752, -0.15); G.add(y)
        bx(0.1, 0.026, 0.13, dk2, 0, 0.01, 0, y); bx(0.07, 0.012, 0.1, blk, 0, 0.026, 0, y)
        y.add(mesh(CylinderGeometry(0.03, 0.04, 0.03, 18), rub, 0, 0.04, 0))
        let pv = Group(); pv.position.set(0, 0.055, 0); y.add(pv); let wh = Group(); pv.add(wh)
        wh.add(mesh(CylinderGeometry(0.012, 0.016, 0.07, 12), yk, 0, 0.03, 0))
        let hd = Group(); hd.position.set(0, 0.1, 0); hd.rotation.set(-0.1, 0, s * 0.2); wh.add(hd)
        bx(0.04, 0.1, 0.054, yk, 0, 0.02, 0, hd); bx(0.046, 0.026, 0.06, yk, 0, 0.07, -0.002, hd)
        hd.add(mesh(CylinderGeometry(0.008, 0.008, 0.006, 12), rd, 0, 0.087, -0.014)); hd.add(mesh(SphereGeometry(0.006, 8, 6), blk, 0, 0.087, 0.016))
        bx(0.012, 0.03, 0.014, blk, 0, 0.03, -0.034, hd); bx(0.05, 0.04, 0.05, yk, s * 0.03, -0.04, 0.012, hd)
        YK.append(YkRec(pv, wh))
    }
    bx(0.46, 0.16, 0.9, dk2, 0, -0.8, -0.35); bx(0.4, 0.01, 0.8, blk, 0, -0.715, -0.35); bx(0.11, 0.03, 0.2, dk2, 0, -0.72, -0.52)
    for i in 0..<6 { bx(0.016, 0.004, 0.016, MeshBasicMaterial(["color": i % 3 != 0 ? 0xffa030 : 0x2cff7a, "toneMapped": false]), -0.032 + Double(i % 3) * 0.032, -0.703, -0.58 + Double(i / 3) * 0.04) }
    var TW: [Group] = []
    for s in [-1.0, 1.0] {
        bx(0.032, 0.004, 0.46, M(0x000000), s * 0.05, -0.7135, -0.12)
        do {
            let tw = Group(); tw.position.set(s * 0.21, -0.70, -0.2); tw.scale.setScalar(1.7); G.add(tw); let wm = M(0x15181a, 0.55, 0.2), wh = M(0xf2f4f5, 0.4)
            tw.add(mesh(CylinderGeometry(0.07, 0.07, 0.034, 32).rotateZ(Double.pi / 2), wm, 0, 0, 0)); tw.add(mesh(CylinderGeometry(0.05, 0.05, 0.04, 24).rotateZ(Double.pi / 2), dkg, 0, 0, 0))
            for i in 0..<24 { let a = Double(i) / 24 * Double.pi * 2, b = bx(0.036, 0.014, 0.008, i % 6 == 0 ? wh : blk, 0, sin(a) * 0.072, cos(a) * 0.072, tw); b.rotation.x = -a }
            bx(0.07, 0.05, 0.16, dk2, s * 0.21, -0.74, -0.2); bx(0.016, 0.016, 0.04, rd, s * 0.21, -0.565, -0.2); TW.append(tw)
        }
    }
    do { let rm = pln(CT.rmp, 0.34, 0.12, 0, -0.708, -0.29); rm.rotation.x = -1.37; (rm.material as! MeshBasicMaterial).color.setScalar(1) }
    var PLT: Mesh? = nil; var WPR: [WprRec] = []
    do {
        let c = Canvas2D(300, 800); let g = c.getContext("2d"); g.fillStyle = "rgba(230,235,238,.92)"; g.strokeStyle = "rgba(230,235,238,.85)"; g.lineWidth = 2; g.font = "bold 15px sans-serif"; g.textAlign = "center"
        for a in [(735.0, "IDLE"), (640.0, "CLB"), (545.0, "TOGA")] { for x in [100.0, 200.0] { g.beginPath(); g.moveTo(x - 20, a.0); g.lineTo(x - 10, a.0); g.moveTo(x + 10, a.0); g.lineTo(x + 20, a.0); g.stroke() }; g.fillText(a.1, 150, a.0 + 5) }
        g.font = "bold 12px sans-serif"; for f in 0..<4 { let y = 630 + 0.14 * sin(0.5 - Double(f) * 0.3) * 1000; g.beginPath(); g.moveTo(40, y); g.lineTo(52, y); g.stroke(); g.fillText(String(f), 64, y + 4) }; g.fillText("FLAP", 33, 470)
        for a in [(0.0, "RET"), (1.0, "FULL")] { let y = 630 + 0.14 * sin(0.45 - a.0 * 0.95) * 1000; g.beginPath(); g.moveTo(248, y); g.lineTo(260, y); g.stroke(); g.fillText(a.1, 236, y + 4) }; g.fillText("SPD BRK", 267, 470)
        let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA)
        let p = Mesh(PlaneGeometry(0.3, 0.8), MeshBasicMaterial(["map": t, "transparent": true, "depthWrite": false, "toneMapped": false, "polygonOffset": true, "polygonOffsetFactor": -2, "polygonOffsetUnits": -2])); p.position.set(0, -0.7085, -0.35); p.rotation.x = -Double.pi / 2; p.renderOrder = 2; G.add(p); PLT = p
    }
    func lever(_ x: Double, _ len: Double, _ m: Material, _ h: Double? = nil) -> Group {
        let l = Group(); l.position.set(x, -0.72, -0.12); G.add(l); bx(0.058, 0.012, 0.4, blk, x, -0.712, -0.12); bx(0.07, 0.02, 0.07, dkg, 0, 0.005, 0, l); l.add(mesh(CylinderGeometry(0.014, 0.018, len, 12), mtl, 0, len / 2, 0))
        let hd = Group(); hd.position.set(0, len, 0); l.add(hd); bx(0.07, 0.09, 0.11, m, 0, 0.04, -0.012, hd); bx(0.074, 0.012, 0.114, mtl, 0, 0.09, -0.012, hd)
        for i in 0..<4 { bx(0.058, 0.004, 0.008, blk, 0, 0.01 + Double(i) * 0.016, 0.036, hd) }
        if m === dk { hd.add(mesh(CylinderGeometry(0.009, 0.009, 0.006, 10).rotateX(Double.pi / 2), rd, 0, 0.05, 0.037)) }; return l
    }
    let TL = [lever(-0.05, 0.26, dk), lever(0.05, 0.26, dk)], FL = lever(-0.14, 0.14, mtl), SB = lever(0.14, 0.14, rd)
    let OG = pln(KT.ovh.t, 1.9, 0.475, 0, 0.89, -0.69); OG.rotation.x = 1.133; OG.scale.setScalar(1.2)
    do {
        let c = Canvas2D(2048, 512); let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.generateMipmaps = false; t.minFilter = LinearFilter; OVD = CkTex(c, t); OVD!.sig = ""
        let m = Mesh(PlaneGeometry(1.9, 0.475), MeshBasicMaterial(["map": t, "transparent": true, "depthWrite": false, "toneMapped": false])); m.position.z = 0.0045; m.renderOrder = 4; OG.add(m); ovhDyn(true)
    }
    do {
        let c = Canvas2D(1024, 56); let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA); OAN = CkTex(c, t); ckOan(OAN!.g); t.needsUpdate = true; pln(t, 1.9, 0.104, 0, 0.29, 0.03, OG)
    }
    do {
        let mm = Mesh(PlaneGeometry(1.9, 0.475), MeshBasicMaterial(["map": KT.mim.t, "transparent": true, "depthWrite": false, "toneMapped": false])); mm.position.z = 0.003; mm.renderOrder = 2; OG.add(mm)
        let fr = InstancedMesh(BoxGeometry(1, 1, 1), M(0x0a0c0e, 0.8), 40), sc2 = InstancedMesh(CylinderGeometry(0.004, 0.004, 0.003, 8).rotateX(Double.pi / 2), mtl, 40)
        // 원본: for(k=0;k<0;k++) -- 반복 0회
        for m in [fr, sc2] as [Mesh] { m.frustumCulled = false; OG.add(m) }; drawMimic()
    }
    var BLM: [Mesh] = []
    do {
        func bm(_ cv: Canvas2D, _ w: Double, _ h: Double, _ par: Object3D, _ z: Double) {
            let t = CanvasTexture(cv); t.encoding = sRGBEncoding; t.generateMipmaps = false; t.minFilter = LinearFilter
            let m = Mesh(PlaneGeometry(w, h), MeshBasicMaterial(["map": t, "transparent": true, "opacity": 0, "blending": AdditiveBlending, "depthWrite": false, "toneMapped": false])); m.position.z = z; m.renderOrder = 6; (m.material as! MeshBasicMaterial).color.setHex(0xffa84a); par.add(m); BLM.append(m)
        }
        bm(KT.ovhG, 1.9, 0.475, OG, 0.005); bm(KT.panG, 2.4, 0.6, PG, 0.0065)
    }
    // OS: OVS 는 비어 있어 계기 없음 (원본도 OVS=[] 이므로 dec 0개, 반환 빈 배열). InstancedMesh N=0 3개가 OG 에 붙는다.
    var OS: [OsRec] = []
    do {
        let bg = CylinderGeometry(0.013, 0.015, 0.01, 16).rotateX(Double.pi / 2).translate(0, 0, 0.004), sg = CylinderGeometry(0.0035, 0.0045, 0.04, 10).rotateX(Double.pi / 2), tg = SphereGeometry(0.008, 12, 8)
        let ib = InstancedMesh(bg, mtl, 0), is_ = InstancedMesh(sg, mtl, 0), it = InstancedMesh(tg, MeshBasicMaterial(["toneMapped": false]), 0)
        for m in [ib, is_, it] as [Mesh] { m.frustumCulled = false; OG.add(m) }
        OS = []
    }
    do {
        let kg = CylinderGeometry(0.011, 0.012, 0.012, 16).rotateX(Double.pi / 2).translate(0, 0, 0.006), tg = BoxGeometry(0.0025, 0.011, 0.002).translate(0, 0.0045, 0.013)
        let kb = InstancedMesh(kg, M(0x0d0f11, 0.5, 0.3), 20), kt = InstancedMesh(tg, MeshBasicMaterial(["color": 0xf2f4f5, "toneMapped": false]), 20)
        for m in [kb, kt] as [Mesh] { m.frustumCulled = false; OG.add(m) }
    }
    do {
        func aoT(_ top: Bool) -> CanvasTexture {
            let c = Canvas2D(4, 128); let g = c.getContext("2d"), gr = g.createLinearGradient(0, 0, 0, 128)
            gr.addColorStop(top ? 0 : 1, "rgba(0,0,0,.62)"); gr.addColorStop(top ? 1 : 0, "rgba(0,0,0,0)"); g.fillStyle = gr; g.fillRect(0, 0, 4, 128); return CanvasTexture(c)
        }
        let tT = aoT(true), tB = aoT(false)
        @discardableResult func ao(_ w: Double, _ h: Double, _ x: Double, _ y: Double, _ z: Double, _ ry: Double, _ t: Texture, _ p: Object3D? = nil) -> Mesh {
            let o = Mesh(PlaneGeometry(w, h), MeshBasicMaterial(["map": t, "transparent": true, "depthWrite": false, "toneMapped": false])); o.position.set(x, y, z); o.rotation.y = ry; o.renderOrder = 3; (p ?? G).add(o); return o
        }
        for s in [-1.0, 1.0] { ao(3.4, 0.55, s * 1.235, 0.88, -0.125, -s * Double.pi / 2, tT); ao(3.4, 0.45, s * 1.235, -1.0, -0.125, -s * Double.pi / 2, tB) }
        ao(2.5, 0.55, 0, 0.88, 1.55, Double.pi, tT); ao(2.5, 0.4, 0, -1.02, 1.55, Double.pi, tB); ao(2.4, 0.06, 0, 0.272, 0.0046, 0, tT, PG)
        let dg = Canvas2D(512, 256)
        do {
            let g = dg.getContext("2d"), gr = g.createLinearGradient(0, 0, 0, 256); gr.addColorStop(0, "rgba(18,58,88,.6)"); gr.addColorStop(0.28, "rgba(18,58,88,0)"); g.fillStyle = gr; g.fillRect(0, 0, 512, 256)
            for _ in 0..<900 { g.fillStyle = "rgba(255,255,255," + jsNumberString(rnd(0.02, 0.09)) + ")"; g.fillRect(rnd(0, 512), rnd(0, 256), rnd(1, 2.2), rnd(1, 2.2)) }
            g.strokeStyle = "rgba(255,255,255,.05)"; g.lineWidth = 1.5
            for cx in [110.0, 402.0] { var r = 60.0; while r < 250 { g.beginPath(); g.arc(cx, 256, r, Double.pi * 1.1, Double.pi * 1.9); g.stroke(); r += 26 } }
        }
        let dp = Mesh(PlaneGeometry(2.4, 0.8), MeshBasicMaterial(["map": CanvasTexture(dg), "transparent": true, "depthWrite": false, "toneMapped": false])); dp.position.set(0, 0.38, -1.742); dp.renderOrder = 4; G.add(dp)
        for s in [-1.0, 1.0] {
            let w2 = Group(); w2.position.set(s * 0.7, -0.16, -1.715); w2.rotation.z = s * 1.45; G.add(w2)
            w2.add(mesh(CylinderGeometry(0.022, 0.022, 0.02, 14).rotateX(Double.pi / 2), mtl, 0, 0, 0.004)); bx(0.022, 0.62, 0.012, mtl, 0, 0.31, 0, w2); bx(0.018, 0.52, 0.012, M(0x0a0a0a, 0.6), 0.03, 0.34, 0.008, w2); bx(0.022, 0.012, 0.008, blk, 0.014, 0.14, 0.004, w2); bx(0.022, 0.012, 0.008, blk, 0.014, 0.58, 0.004, w2)
            WPR.append(WprRec(w2, -s))
        }
    }
    let L = PointLight(0xeaf3ff, 0, 5.2, 2); L.position.set(0, 2.8, -13.9); P.add(L); let L2 = PointLight(0xeaf3ff, 0, 3.6, 2); L2.position.set(0, 2.5, -14.9); P.add(L2); L.userData["L2"] = L2
    func mkL(_ c: Int, _ d: Double, _ x: Double, _ y: Double, _ z: Double, _ iv: [Double]) -> SltRec { let l = PointLight(c, 0, d, 2); l.position.set(x, 2.5 + y, -13.6 + z); P.add(l); return SltRec(l, iv) }
    let LX = [mkL(0xfff2d8, 4.2, 0, 1.0, 0.35, [0.12, 0.25, 0]), mkL(0xffa550, 3.4, 0, 0.85, -0.8, [0, 0.3, 0.9]), mkL(0xffa550, 3.4, 0, -0.45, -0.7, [0, 0.3, 0.85]), mkL(0xff9a40, 3.4, 0, -0.5, 0.1, [0, 0.2, 0.65])]
    /* 줄(스트립) 조명: 돔 점광원 대신 패널 모서리를 따라 늘어선 LED 라인 + 길게 번지는 빛 + 라인 위에 나란히 놓은 낮은 광원 */
    var STR: [MeshBasicMaterial] = [], SPL: [MeshBasicMaterial] = [], SLT: [SltRec] = []
    do {
        L.visible = false; L2.visible = false; LX.forEach { $0.l.visible = false }
        @discardableResult func ln(_ par: Object3D, _ w: Double, _ h: Double, _ x: Double, _ y: Double, _ z: Double, _ c: Int, _ k: Double, _ rx: Double? = nil) -> Mesh {
            let m = MeshBasicMaterial(["color": c, "transparent": true, "opacity": 0, "toneMapped": false, "depthWrite": false]); m.userData["k"] = k
            let o = Mesh(PlaneGeometry(w, h), m); o.position.set(x, y, z); o.renderOrder = 8; if let rx = rx, rx != 0 { o.rotation.x = rx }; par.add(o); STR.append(m); return o
        }
        @discardableResult func sp(_ par: Object3D, _ w: Double, _ h: Double, _ x: Double, _ y: Double, _ z: Double, _ c: Int, _ k: Double, _ rx: Double? = nil) -> Mesh {
            let m = MeshBasicMaterial(["map": glowTex(), "color": c, "transparent": true, "opacity": 0, "blending": AdditiveBlending, "depthWrite": false, "toneMapped": false]); m.userData["k"] = k
            let o = Mesh(PlaneGeometry(w, h), m); o.position.set(x, y, z); o.renderOrder = 7; if let rx = rx, rx != 0 { o.rotation.x = rx }; par.add(o); SPL.append(m); return o
        }
        func pl2(_ x: Double, _ y: Double, _ z: Double, _ c: Int, _ d: Double, _ iv: [Double]) { let l = PointLight(c, 0, d, 2); l.position.set(x, y, z); G.add(l); SLT.append(SltRec(l, iv)) }
        // 오버헤드 패널: 위·아래 모서리 라인 + 초록/흰 백라이트 줄 (실제 A320 오버헤드처럼)
        ln(OG, 1.9, 0.008, 0, -0.232, 0.004, 0xff9a3c, 0.45)
        for y in [0.1, -0.1] { ln(OG, 1.8, 0.004, 0, y, 0.004, 0xff9a3c, 0.3) }
        sp(OG, 2.1, 0.3, 0, 0, 0.006, 0xff9a3c, 0.25)
        // 글레어실드 뒷모서리·윗모서리 라인
        ln(G, 2.4, 0.012, 0, -0.236, -1.07, 0xff9a3c, 0.8); ln(G, 2.4, 0.014, 0, -0.212, -1.2, 0xff9a3c, 0.6, -Double.pi / 2); sp(G, 2.5, 0.22, 0, -0.2, -1.12, 0xff9a3c, 0.6, -Double.pi / 2)
        // 계기 패널 윗모서리, 페데스탈 양옆 호박색 라인
        ln(PG, 2.4, 0.008, 0, 0.298, 0.014, 0xff9a3c, 0.7)
        for x in [-0.17, 0.17] { ln(G, 0.008, 0.7, x, -0.708, -0.35, 0xff9a3c, 0.9, -Double.pi / 2) }; sp(G, 0.5, 0.8, 0, -0.706, -0.35, 0xff9a3c, 0.8, -Double.pi / 2)
        // 광원: 오버헤드 라인 아래 3개, 글레어실드 2개, 페데스탈 1개 (기존 6개 점광원 자리를 대체)
        for x in [-0.7, 0, 0.7] { pl2(x, 0.62, -0.45, 0xff9a3c, 2, [0.02, 0.07, 0.12]) }
        for x in [-0.6, 0.6] { pl2(x, -0.12, -1.15, 0xff9a3c, 2.4, [0.05, 0.14, 0.28]) }
        pl2(0, -0.6, -0.35, 0xff9a3c, 2.2, [0, 0.25, 0.7])
    }
    let BT: [CkBtnRec] = CKB.map { (x, y, l, k) in
        let table: [String: (Int, Int)] = ["ap": (0x244a33, 0x14803a), "nav": (0x244a33, 0x14803a), "ln2": (0x244a33, 0x14803a), "wp": (0x1f3a52, 0x14803a), "e0": (0x4a3a1c, 0x14803a), "e1": (0x4a3a1c, 0x14803a), "fuel": (0x4a3a1c, 0x9a6a10), "lt": (0x4a4a2c, 0x8a8a20), "mt": (0x4a2424, 0x9a2a20), "gr": (0x1f3a52, 0x14803a), "fl": (0x3a3f46, 0x1a6a9a), "sb": (0x4a2424, 0x9a2a20), "dim": (0x2b2f34, 0x555555), "vw": (0x2b2f34, 0x555555)]
        let S: (Int, Int) = table[k] ?? (["nl", "bc", "st2", "ln", "tx"].contains(k) ? (0x2b3138, 0x1a6a9a) : (0x3a434b, 0x14803a))
        let ro = k == "mt" || k == "vw" || k == "dim", wd = k == "gr" || k == "fl" || k == "sb"
        let mt = MeshStandardMaterial(["color": S.0, "roughness": 0.4, "metalness": 0.3, "emissive": 0x000000])
        let cap = Mesh(ro ? CylinderGeometry(0.02, 0.022, 0.02, 20).rotateX(Double.pi / 2) : rbox(wd ? 0.05 : 0.044, 0.038, 0.02), mt); cap.position.set(x, y, 0.01); PG.add(cap)
        return CkBtnRec(x: x, y: y, l: l, k: k, cap: cap, mt: mt, oc: S.1, g: CKA[k]!.1)
    }
    var PWO: [Mesh] = []
    let PWB: CkTex = { let c = Canvas2D(256, 128); let t = CanvasTexture(c); t.encoding = sRGBEncoding; return CkTex(c, t) }()
    do {
        func mk(_ par: Object3D, _ w: Double, _ h: Double, _ x: Double, _ y: Double, _ z: Double) {
            let m = Mesh(PlaneGeometry(w, h), MeshBasicMaterial(["color": 0x020304, "transparent": true, "opacity": 1, "depthWrite": false, "toneMapped": false])); m.position.set(x, y, z); m.renderOrder = 9; par.add(m); PWO.append(m)
        }
        mk(PG, 0.42, 0.2, -0.9, 0.025, 0.0095); mk(PG, 0.3, 0.2, -0.5, 0.025, 0.0095); mk(PG, 0.3, 0.2, 0, 0.025, 0.0095); mk(PG, 0.3, 0.2, 0.5, 0.025, 0.0095); mk(PG, 0.42, 0.2, 0.9, 0.025, 0.0095); mk(PG, 0.1, 0.2, -0.26, 0.025, 0.0095); mk(PG, 0.88, 0.11, 0, 0.19, 0.0095); mk(OG, 1.9, 0.104, 0, 0.29, 0.031)
        MCL.forEach { pl in mk(pl.parent!, 0.15, 0.2578, 0, 0, 0.0025) }
    }
    let R0 = CockpitKit(); R0.G = G
    R0.PDK = padBuild(G, bx, dk2, mtl, M); R0.PWO = PWO; R0.PWB = PWB; R0.FK = FK; R0.SH = SH; R0.L = L; R0.pan = pan; R0.OG = OG; R0.YK = YK; R0.TL = TL; R0.TW = TW; R0.FL = FL; R0.SB = SB; R0.GH = GH; R0.GL = GL
    R0.WM = WM; R0.CM = CM; R0.WG = WG; R0.ES = ES; R0.PG = PG; R0.BT = BT; R0.OS = OS; R0.MC = MCL; R0.LX = LX; R0.STR = STR; R0.SPL = SPL; R0.SLT = SLT; R0.GLW = GLW; R0.PLT = PLT; R0.EXT = EXT; R0.LCDM = LCDM; R0.BLM = BLM; R0.WPR = WPR
    ckHotInit(R0); return R0
}
