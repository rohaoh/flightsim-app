import Foundation

/* ===== 공항 확장: 유도로 · 계류장 · 게이트 · 탑승교 · 사다리차 · 터그 푸시백 ===== */
struct StnPt { var x: Double; var z: Double }
struct StnRd { var x: Double; var z0: Double; var z1: Double }
struct Stn {
    var train: [StnPt] = [], fuel: [StnPt] = [], cater: [StnPt] = [], gpu: [StnPt] = [], fire: [StnPt] = [], depot: [StnPt] = []
    var rd: [StnRd] = [], maint: [StnPt] = []
    func list(_ t: String) -> [StnPt] {
        switch t {
        case "train": return train
        case "fuel": return fuel
        case "cater": return cater
        case "gpu": return gpu
        case "fire": return fire
        case "depot": return depot
        case "maint": return maint
        default: return []
        }
    }
    mutating func push(_ t: String, _ p: StnPt) {
        switch t {
        case "train": train.append(p)
        case "fuel": fuel.append(p)
        case "cater": cater.append(p)
        case "gpu": gpu.append(p)
        case "fire": fire.append(p)
        default: break
        }
    }
}
var STN = Stn()
struct Obs { var x: Double; var z: Double; var hx: Double; var hz: Double }
var OBS: [Obs] = []
var PK: [[Double]] = []
func obsAdd(_ x: Double, _ z: Double, _ hx: Double, _ hz: Double) { OBS.append(Obs(x: x, z: z, hx: hx, hz: hz)) }
var _os = false
func obsScan() {
    if _os { return }
    _os = true
    let b = Box3()
    for o in S.children {
        guard let o = o as? Mesh, let geo = o.geometry as BufferGeometry? else { continue }
        let t = geo.type
        if t != "BoxGeometry" && t != "CylinderGeometry" { continue }
        if o.material.transparent && o.material.opacity < 0.5 { continue }
        b.setFromObject(o)
        let h = b.max.y - b.min.y, dx = b.max.x - b.min.x, dz = b.max.z - b.min.z
        if !(h >= 5 && dx >= 3 && dz >= 3 && dx < 1000 && dz < 1000) { continue }
        if t == "CylinderGeometry" && (dx < 8 || h < 6) { continue }
        let cx = (b.min.x + b.max.x) / 2, cz = (b.min.z + b.max.z) / 2
        var dup = false
        for q in OBS { if abs(q.x - cx) < 2 && abs(q.z - cz) < 2 && abs(q.hx - dx / 2) < 3 && abs(q.hz - dz / 2) < 3 { dup = true; break } }
        if !dup { OBS.append(Obs(x: cx, z: cz, hx: dx / 2, hz: dz / 2)) }
    }
}
func obsIn(_ x: Double, _ z: Double, _ m: Double) -> Bool {
    for o in OBS { if abs(x - o.x) < o.hx + m && abs(z - o.z) < o.hz + m { return true } }
    return false
}
func pkOk(_ x: Double, _ z: Double, _ m: Double, _ r: Double) -> Bool {
    if obsIn(x, z, m) { return false }
    for q in PK { if hypot(q[0] - x, q[1] - z) < r { return false } }
    PK.append([x, z]); return true
}

/// 탑승교 그룹(JS 의 G.u 를 담는다)
final class BridgeGroup: Group {
    var u: BridgeU!
    override func makeInstance() -> Object3D { return BridgeGroup() }
}
final class BridgeHV {
    var g: BufferGeometry, tg: Mesh, N: Int, K: Int
    var xf: [Double], yf: [Double], zN: [Double], V0: [Float], yc: [Double]
    var zFlat: Double
    var hit: [Double?]? = nil
    var t = 0.0, tg0 = 0.0, tgt = 0.0
    var rc: Raycaster? = nil
    init(g: BufferGeometry, tg: Mesh, N: Int, K: Int, xf: [Double], yf: [Double], zN: [Double], V0: [Float], yc: [Double], zFlat: Double) {
        self.g = g; self.tg = tg; self.N = N; self.K = K; self.xf = xf; self.yf = yf; self.zN = zN; self.V0 = V0; self.yc = yc; self.zFlat = zFlat
    }
}
final class BridgeU {
    var secs: [(g: Group, gl: Mesh)]
    var Y: Group, Pt: Group, col: Group, legs: [Mesh], beam: Mesh, cab: Group, hood: Group
    var L1: Double, s: Double?
    var pk: String? = nil, hk: String? = nil
    var hv: BridgeHV? = nil
    init(secs: [(g: Group, gl: Mesh)], Y: Group, Pt: Group, col: Group, legs: [Mesh], beam: Mesh, cab: Group, hood: Group, L1: Double, s: Double?) {
        self.secs = secs; self.Y = Y; self.Pt = Pt; self.col = col; self.legs = legs; self.beam = beam; self.cab = cab; self.hood = hood; self.L1 = L1; self.s = s
    }
}
final class GarageGroup: Group {
    var u: Mesh!
    override func makeInstance() -> Object3D { return GarageGroup() }
}
/// 게이트 (GS / GA 항목)
final class Gate {
    var x = 0.0, z = 0.0, r = 13.0
    var i = 0
    var n = ""
    var ts = 0.0
    var el = 0.0
    var yaw = 0.0
    var br: BridgeGroup
    var door: Mesh
    var dr = 0.0, cur = 0.0
    var ox = 0.0, oz = 0.0, cu = 0.0, zl = 0.0, sz = 0.0, pbL = 0.0
    var ex: [String: Any] = [:]
    init(br: BridgeGroup, door: Mesh) { self.br = br; self.door = door }
}
var GS: [Gate] = []
var PVR: [[Double]] = []
let XF = V3(), XL = V3(), XA = V3(), XB = V3(), ED = Euler(), QD = QT()
let NG = 12.96, TUGH = NG + 7.3, PR = 30.0
var pbT = 0.0, tugV = V3(), tugP = V3(), tugOK = 0.0
func pvAt(_ x: Double, _ z: Double) -> Bool {
    for r in PVR { if x >= r[0] && x <= r[1] && z >= r[2] && z <= r[3] { return true } }
    return false
}
let TUGO = Group()
final class BridgeMats { var body: MeshStandardMaterial, dark: MeshStandardMaterial, grey: MeshStandardMaterial, blue: MeshStandardMaterial, glass: MeshStandardMaterial, yel: MeshBasicMaterial, tire: MeshStandardMaterial
    init() {
        body = mat(0xdfe4e8, ["roughness": 0.55, "metalness": 0.2]); dark = mat(0x2b3036, ["roughness": 0.9]); grey = mat(0x7b838b, ["roughness": 0.6, "metalness": 0.3]); blue = mat(0x0b4f7d, ["roughness": 0.5])
        glass = MeshStandardMaterial(["color": 0x10202e, "roughness": 0.15, "metalness": 0.5]); yel = MeshBasicMaterial(["color": 0xfacc15]); tire = mat(0x15181c, ["roughness": 0.95])
    } }
var BM: BridgeMats? = nil
var RT2: TugReturn? = nil
let BR_R = [-15.0, -46.9], BR_C = [-5.6, -12.5], BR_YR = 5.1, BR_YD = 3.35

/// 상태 표시용 캔버스 라벨 스프라이트(공항 내 반복 코드)
func fzSprite(_ cv: Canvas2D) -> Sprite {
    return Sprite(SpriteMaterial(["map": CanvasTexture(cv), "transparent": true, "depthWrite": false]))
}
func posGeo(_ a: [Double]) -> BufferGeometry {
    let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(a, 3))
    var n = [Double](); for _ in 0..<(a.count / 3) { n.append(contentsOf: [0, 1, 0]) }
    g.setAttribute("normal", BufferAttribute(n, 3)); return g
}

func core03_initGround() {
    func mk(_ w: Double, _ h: Double, _ d: Double, _ m: Material, _ x: Double = 0, _ y: Double = 0, _ z: Double = 0) -> Mesh {
        let o = mesh(BoxGeometry(w, h, d), m, x, y, z); o.castShadow = true; o.receiveShadow = true; return o
    }
    func bmC(_ c: Int) -> MeshBasicMaterial { return MeshBasicMaterial(["color": c]) }
    let YL = bmC(0xfacc15), SL = mat(0x3a3f45), AP = mat(0x5a626b)
    let FM = MeshStandardMaterial(["color": 0x3a3f45, "roughness": 0.9, "side": DoubleSide, "polygonOffset": true, "polygonOffsetFactor": -2, "polygonOffsetUnits": -2])
    let LM = MeshBasicMaterial(["color": 0xfacc15, "side": DoubleSide, "polygonOffset": true, "polygonOffsetFactor": -3, "polygonOffsetUnits": -3])
    func lb(_ t: String, _ c: String) -> Sprite {
        let cv = Canvas2D(128, 48); let g = cv.getContext("2d")
        g.fillStyle = "rgba(8,15,22,.85)"; g.fillRect(0, 0, 128, 48); g.strokeStyle = c; g.lineWidth = 3; g.strokeRect(2, 2, 124, 44)
        g.fillStyle = c; g.font = "bold 28px sans-serif"; g.textAlign = "center"; g.fillText(t, 64, 34)
        let sp = fzSprite(cv); sp.scale.set(15, 5.6, 1); return sp
    }
    _ = {
        let c = Canvas2D(256, 1024); let g = c.getContext("2d")
        g.scale(2, 2); g.fillStyle = "#2d3238"; g.fillRect(0, 0, 128, 512); g.fillStyle = "#e5e7eb"; g.fillRect(4, 0, 3, 512); g.fillRect(121, 0, 3, 512)
        var y = 40.0; while y < 470 { g.fillRect(62, y, 4, 14); y += 26 }
        for i in 0..<6 { g.fillRect(12 + Double(i) * 17, 10, 6, 40); g.fillRect(12 + Double(i) * 17, 462, 6, 40) }
        let t = CanvasTexture(c); t.anisotropy = Int(MAXA)
        return MeshStandardMaterial(["map": t, "roughness": 0.7, "color": 0x8c8c8c, "polygonOffset": true, "polygonOffsetFactor": -4, "polygonOffsetUnits": -4])
    }()
    let TPLm: [String: (String, Int)] = ["ALPHA": ("incheon", 14), "BRAVO": ("H", 16), "CHARLIE": ("bar", 10), "DELTA": ("bar", 8), "ECHO": ("H", 12)]
    for r in RW {
        let (t, n) = TPLm[r.id] ?? ("bar", 8)
        let gap: Double = t == "bar" ? 0 : 190, h = t == "bar" ? n : n >> 1
        var z: [Double] = []
        for k in 0..<n { z.append(-270 + (Double(k) - Double(n - 1) / 2) * 95 + (gap != 0 ? (k >= h ? gap / 2 : -gap / 2) : 0)) }
        r.tp = t; r.gz = z; r.TL = jsRound(z[n - 1] - z[0] + 115); r.seg = [[-270, r.TL]]; r.dc = -270; r.dl = r.TL
        if t == "incheon" {
            let g1: [Double] = [-1085, -990, -895, -800, -515, -420, -325, -230], gc: [Double] = [-30, 65, 160, 255, 350, 445]
            let g2: [Double] = [895, 990, 1085, 1180, 1465, 1560, 1655, 1750]
            r.g1 = g1; r.gc = gc; r.g2 = g2; z = g1 + gc + g2; r.gz = z; r.TL = jsRound(z[13] - z[0] + 115)
            r.seg = [[(g1[0] + g1[7]) / 2, g1[7] - g1[0] + 115], [1322, g1[7] - g1[0] + 115]]
            r.cs = [(gc[0] + gc[5]) / 2, gc[5] - gc[0] + 115]; r.hz = [-1020, 1680]; r.dc = -1020; r.dl = r.seg[0][1]
        }
    }
    for (idx, rw) in RW.enumerated() {
        let ts = rw.ts, el = rw.el
        var FV: [Double] = [], YV: [Double] = []
        func X(_ u: Double) -> Double { return rw.x + ts * u }
        func Z(_ z: Double) -> Double { return rw.z + z }
        func rect(_ u0: Double, _ u1: Double, _ z0: Double, _ z1: Double, _ m: Material, _ h: Double, _ y: Double) {
            let o = mesh(BoxGeometry(u1 - u0, h, z1 - z0), m, X((u0 + u1) / 2), el + y, Z((z0 + z1) / 2)); o.receiveShadow = true; S.add(o)
        }
        func pv(_ u0: Double, _ u1: Double, _ z0: Double, _ z1: Double) {
            let a = X(u0), b = X(u1)
            PVR.append([Swift.min(a, b), Swift.max(a, b), Z(z0), Z(z1)])
        }
        func slab(_ u0: Double, _ u1: Double, _ z0: Double, _ z1: Double, _ m: Material? = nil) {
            rect(u0, u1, z0, z1, m ?? SL, 0.14, 0.07); pv(u0, u1, z0, z1)
        }
        func lt(_ u0: Double, _ u1: Double, _ z0: Double, _ z1: Double) {
            if z1 - z0 > u1 - u0 {
                var z = z0
                while z <= z1 { for u in [u0, u1] { GLP.append(contentsOf: [X(u), el + 1, Z(z), 0.25, 0.45, 1, 9]) }; z += 36 }
            } else {
                var u = u0
                while u <= u1 { for z in [z0, z1] { GLP.append(contentsOf: [X(u), el + 1, Z(z), 0.25, 0.45, 1, 9]) }; u += 36 }
            }
        }
        // 모서리 둥근 필렛: (uc,zc)=직각 모서리, du/dz=포장 바깥쪽 방향
        func fil(_ uc: Double, _ zc: Double, _ du: Double, _ dz: Double, _ rr: Double = 18) {
            let r = rr != 0 ? rr : 18
            let Ou = uc + du * r, Oz = zc + dz * r
            var pt: [[Double]] = []
            for i in 0...10 { let t = Double(i) / 10 * Double.pi / 2; pt.append([Ou - du * r * sin(t), Oz - dz * r * cos(t)]) }
            for i in 0..<10 { for q in [[uc, zc], pt[i], pt[i + 1]] { FV.append(contentsOf: [X(q[0]), el + 0.145, Z(q[1])]) } }
        }
        // 노란 유도선 리본
        func rib(_ pts: [[Double]]) {
            if pts.count < 2 { return }
            for i in 0..<(pts.count - 1) {
                let a = pts[i], b = pts[i + 1], dx = b[0] - a[0], dz = b[1] - a[1], l = hypot(dx, dz) != 0 ? hypot(dx, dz) : 1, nx = -dz / l * 0.4, nz = dx / l * 0.4
                let q: [[Double]] = [[a[0] + nx, a[1] + nz], [a[0] - nx, a[1] - nz], [b[0] + nx, b[1] + nz], [b[0] - nx, b[1] - nz]]
                for k in [0, 1, 2, 1, 3, 2] { YV.append(contentsOf: [X(q[k][0]), el + 0.17, Z(q[k][1])]) }
            }
        }
        func ar(_ cu: Double, _ cz: Double, _ r: Double, _ a0: Double, _ a1: Double) -> [[Double]] {
            var o: [[Double]] = []
            for i in 0...14 { let a = (a0 + (a1 - a0) * Double(i) / 14) * Double.pi / 180; o.append([cu + r * cos(a), cz + r * sin(a)]) }
            return o
        }
        let GZ = rw.gz, TL = rw.TL, CZ = -270.0, Z0 = GZ[0] - 90, Z1 = GZ[GZ.count - 1] + 65
        // 활주로 2
        for (k, e) in rw.ex.enumerated() {
            let eu = e[0], L = e[1]
            let pg = PlaneGeometry(60, L); pg.rotateX(-Double.pi / 2); let o = mesh(pg, RTf(ts), X(eu), el + 0.08, Z(0)); o.receiveShadow = true; S.add(o); pv(eu - 30, eu + 30, -L / 2, L / 2)
            var zz = -L / 2
            while zz <= L / 2 { for u in [eu - 30, eu + 30] { GLP.append(contentsOf: [X(u), el + 1.4, Z(zz), 1, 0.95, 0.7, 15]) }; zz += 60 }
            if k != 0 {
                slab(eu - 60, eu - 36, -1772, 1772); lt(eu - 60, eu - 36, -1772, 1772); rib([[eu - 48, -1772], [eu - 48, 1772]])
                for z in [-1760.0, 1760] { slab(560, eu - 36, z - 12, z + 12); rib([[560, z], [eu - 48, z]]) }
                for z in [-L * 0.4, -L * 0.15, L * 0.15, L * 0.4] { slab(eu - 36, eu - 30, z - 12, z + 12); rib([[eu - 48, z], [eu - 30, z]]) }
            }
        }
        for a in ARW where a.p === rw {
            let pg = PlaneGeometry(a.w, a.len); pg.rotateX(-Double.pi / 2); let o = mesh(pg, RTf(1), a.x, el + 0.08, a.z); o.rotation.y = a.h; o.receiveShadow = true; S.add(o)
            var tt = -a.len / 2
            while tt <= a.len / 2 {
                for sd in [-1.0, 1.0] { let f = sd * (a.w / 2 + 2); GLP.append(contentsOf: [a.x + a.sh * tt + a.ch * f, el + 1.4, a.z + a.ch * tt - a.sh * f, 1, 0.95, 0.7, 15]) }
                tt += 60
            }
            let t = a.tx!, th = atan2(t.sh, t.ch), tg = PlaneGeometry(t.w, t.len), yg = PlaneGeometry(0.8, t.len); tg.rotateX(-Double.pi / 2); yg.rotateX(-Double.pi / 2)
            let to = mesh(tg, FM, t.x, el + 0.07, t.z), yo = mesh(yg, LM, t.x, el + 0.1, t.z); to.rotation.y = th; yo.rotation.y = th; to.receiveShadow = true; S.add(to, yo)
            var q = 0.0
            while q <= t.len { for sd in [-1.0, 1.0] { GLP.append(contentsOf: [t.hx + t.sh * q + t.ch * sd * 12, el + 1, t.hz + t.ch * q - t.sh * sd * 12, 0.25, 0.45, 1, 9]) }; q += 36 }
            q = 0
            while q < t.len + 12 { PVR.append([t.hx + t.sh * q - 16, t.hx + t.sh * q + 16, t.hz + t.ch * q - 16, t.hz + t.ch * q + 16]); q += 24 }
        }
        func hold(_ u: Double, _ z0: Double, _ s: Double) {
            for o in [0, -1.2 * s] { rib([[u + o, z0 - 11.5], [u + o, z0 + 11.5]]) }
            for o in [3.6 * s, 4.8 * s] { var a = z0 - 11.5; while a < z0 + 11 { rib([[u + o, a], [u + o, a + 1.2]]); a += 2.4 } }
            for k in -3...3 { GLP.append(contentsOf: [X(u + 1.2 * s), el + 0.5, Z(z0 + Double(k) * 3.6), 1, 0.12, 0.08, 11]) }
        }
        if rw.id == "ALPHA" {
            let uc = 600.0
            func U(_ d: Double) -> Double { return uc + ts * d }
            let Cx = rw.x + ts * uc
            func W(_ d: Double) -> Double { return Cx + d }
            func mn(_ a: Double, _ b: Double) -> (Double, Double) { return (Swift.min(U(a), U(b)), Swift.max(U(a), U(b))) }
            func tx(_ d0: Double, _ d1: Double, _ z0: Double, _ z1: Double) { let (a, b) = mn(d0, d1); slab(a, b, z0, z1); lt(a, b, z0, z1) }
            func pa(_ d0: Double, _ d1: Double, _ z0: Double, _ z1: Double) { let (a, b) = mn(d0, d1); rect(a, b, z0, z1, AP, 0.12, 0.06); pv(a, b, z0, z1) }
            func rc(_ d0: Double, _ d1: Double, _ z0: Double, _ z1: Double, _ m: Material, _ h: Double, _ y: Double) { let (a, b) = mn(d0, d1); rect(a, b, z0, z1, m, h, y) }
            let gm = mat(0xcfd6dd), rf = mat(0x6b7480), gl = MeshStandardMaterial(["color": 0x8fc3dc, "metalness": 0.5, "roughness": 0.12, "transparent": true, "opacity": 0.55, "depthWrite": false])
            @discardableResult func bx(_ w: Double, _ h: Double, _ dd: Double, _ m: Material, _ d: Double, _ z: Double, _ y: Double? = nil) -> Mesh {
                let o = mk(w, h, dd, m, W(d), el + (y == nil ? h / 2 : y!), Z(z)); S.add(o); return o
            }
            @discardableResult func bxr(_ w: Double, _ h: Double, _ dd: Double, _ m: Material, _ d: Double, _ z: Double, _ th: Double) -> Mesh {
                let o = bx(w, h, dd, m, d, z); o.rotation.y = th; return o
            }
            pa(-490, 490, -560, 560); pa(-430, 430, 560, 1760); pa(-430, 430, -1760, -560)
            for sd in [-1.0, 1.0] {
                tx(sd * 490 - 12, sd * 490 + 12, -2050, 2050); rib([[U(sd * 490), -2050], [U(sd * 490), 2050]]); rib([[U(sd * 150), -540], [U(sd * 150), 540]])
                for sg in [-1.0, 1.0] { tx(sd * 300 - 12, sd * 300 + 12, sg > 0 ? 560 : -1760, sg > 0 ? 1760 : -560) }
                for z in [-1650.0, -1000, -350, 350, 1000, 1650] {
                    let dE: Double = sd > 0 ? 570 : 577.5, a: Double = sd > 0 ? 502 : -dE - 2, b: Double = sd > 0 ? dE + 2 : -502
                    tx(a, b, z - 12, z + 12); rib([[U(sd * 530), z], [U(sd * (dE + 2)), z]])
                    for e in [1.0, -1.0] {
                        var o: [[Double]] = []
                        for i in 0...14 {
                            let an = (-90 * e + ((sd > 0 ? -180 * e : 0) + 90 * e) * Double(i) / 14) * Double.pi / 180
                            o.append([U(sd * 530 + 40 * cos(an)), z + 40 * e + 40 * sin(an)])
                        }
                        rib(o)
                        fil(U(sd * 502), z + 12 * e, ts * sd, e); fil(U(sd * dE), z + 12 * e, -ts * sd, e)
                    }
                    hold(U(sd * 545), z, ts * sd)
                }
            }
            // 바둑판 유도로망: 남북 4줄(±150,±300,±490) × 동서 6줄. 교차점마다 둥근 모서리 + 노란 유도선
            do {
                let EW: [Double] = [-1650, -1000, -575, 575, 1000, 1650]
                for sd in [-1.0, 1.0] {
                    for zr in [[-1760.0, -560], [560, 1760]] {
                        tx(sd * 150 - 12, sd * 150 + 12, zr[0], zr[1]); rib([[U(sd * 150), zr[0]], [U(sd * 150), zr[1]]]); rib([[U(sd * 300), zr[0]], [U(sd * 300), zr[1]]])
                    }
                    rib([[U(sd * 150), 540], [U(sd * 150), 560]]); rib([[U(sd * 150), -560], [U(sd * 150), -540]])
                }
                for z in EW {
                    tx(-490, 490, z - 12, z + 12); rib([[U(-490), z], [U(490), z]])
                    for sd in [-1.0, 1.0] {
                        for e in [1.0, -1.0] { fil(U(sd * 478), z + 12 * e, -ts * sd, e) }
                        for xc in [150.0, 300] { for a in [-1.0, 1.0] { for e in [1.0, -1.0] { fil(U(sd * xc + 12 * a), z + 12 * e, ts * a, e) } } }
                    }
                }
            }
            var gateN = 0
            func mkGate(_ d: Double, _ zc: Double, _ tf: Double, _ nm: String) {
                let nx = W(d), gx = nx - tf * NG, gz = Z(zc), br = makeBridge(gx, el, gz, -tf * Double.pi / 2), gr = makeGarage(gx, el, gz, -tf * Double.pi / 2); S.add(br, gr)
                rib([[U(d - tf * 58), zc], [U(d), zc]]); rc(d - 0.7, d + 0.7, zc - 7, zc + 7, YL, 0.04, 0.17)
                do {
                    let sU = ts * tf, Cc = U(d - tf * 58)
                    for e in [1.0, -1.0] { rib(sU > 0 ? ar(Cc, zc + 40 * e, 40, 180, e > 0 ? 270 : 90) : ar(Cc, zc + 40 * e, 40, 0, e > 0 ? -90 : 90)) }
                }
                let l = lb(nm, "#22d3ee"); l.position.set(W(d + tf * 35), el + 23, gz); S.add(l)
                let bm = Mesh(CylinderGeometry(6, 6, 40, 20, 1, true), MeshBasicMaterial(["color": 0x22d3ee, "transparent": true, "opacity": 0.2, "side": DoubleSide, "depthWrite": false])); bm.position.set(nx, el + 20, gz); S.add(bm)
                let g = Gate(br: br, door: gr.u); g.x = gx; g.z = gz; g.r = 13; g.i = idx; g.n = nm; g.ts = tf; g.el = el; g.yaw = -tf * Double.pi / 2; g.dr = 0; g.cur = 0
                g.ox = nx - tf * 388; g.oz = rw.z; g.cu = 388 - NG; g.zl = zc; g.sz = zc < 0 ? -1 : 1; g.pbL = 388 - NG - 290 - PR + PR * Double.pi / 2 + 14
                GA.append(g); GS.append(g)
            }
            let ZS: [Double] = [-285, -190, -95, 0, 95, 190, 285]
            for (d, tf) in [(-248.0, -1.0), (-52, 1), (52, -1), (248, 1)] { for z in ZS { gateN += 1; mkGate(d, z, tf, String(rw.sn.first!) + String(gateN)) } }
            bx(40, 16, 660, gm, 0, 0); bx(40.6, 6, 660.6, gl, 0, 0, 9); bx(44, 0.8, 664, rf, 0, 0, 16.4); boxSkin(W(0), el, Z(0), 40, 16, 660, 0)
            for sg in [-1.0, 1.0] {
                boxSkin(W(sg * 355), el, Z(0), 150, 20, 500, 0); bx(150, 20, 500, gm, sg * 355, 0); bx(152, 0.8, 504, rf, sg * 355, 0, 20.4)
                for i in 0..<9 {
                    let a = (-58 + Double(i) * 14.5) * Double.pi / 180
                    boxSkin(W(sg * (130 + 265 * cos(a))), el, Z(265 * sin(a)), 70, 20, 82, -sg * a); bxr(70, 20, 82, gm, sg * (130 + 265 * cos(a)), 265 * sin(a), -sg * a)
                    bxr(72, 0.8, 84, rf, sg * (130 + 265 * cos(a)), 265 * sin(a), -sg * a).position.y = el + 20.4
                }
                for s2 in [-1.0, 1.0] { bxr(30, 16, 128, gm, sg * 237, s2 * 360, atan2(-sg * 125, s2 * 30)) }
                let l = lb(sg < 0 ? "T1" : "T2", "#facc15"); l.scale.set(40, 15, 1); l.position.set(W(sg * 355), el + 34, Z(0)); S.add(l)
            }
            do { let l = lb("CONCOURSE", "#facc15"); l.scale.set(60, 15, 1); l.position.set(W(0), el + 28, Z(-345)); S.add(l) }
            for d in [-262.0, -36, 36, 262] {
                bx(10, 5, 14, gl, d, 47, 2.5); bx(12, 0.6, 16, rf, d, 47, 5.3); bx(8, 0.4, 10, mat(0x1b2026), d, 47, 0.2)
                let l = lb("셔틀 ▼", "#38bdf8"); l.scale.set(12, 4.5, 1); l.position.set(W(d), el + 9, Z(47)); S.add(l)
            }
            let hm = mat(0xc3c9d0), dm = mat(0x2a3441), fw = mat(0xe8ecef), fr = mat(0xc81e1e)
            for sg in [-1.0, 1.0] {
                for k in 0..<10 {
                    let z = sg * (640 + Double(k) * 100)
                    if [575.0, 1000, 1650].contains(where: { abs(abs(z) - $0) < 56 }) { continue }
                    for d in [-365.0, -245, 245, 365] { bx(70, 9, 80, hm, d, z); bx(71, 1.4, 81, dm, d, z, 9.6) }
                    if k % 2 == 0 { for d in [-185.0, 185] { bx(24, 8, 40, fw, d, z); bx(25, 1.2, 41, fr, d, z, 8.4) } }
                    if k % 3 == 1 { for d in [-430.0, 430] { bx(40, 13, 90, hm, d, z - 45) } }
                }
            }
            do {
                var ms: [[Double]] = []
                for sd in [-1.0, 1.0] {
                    var z = -427.5
                    while z <= 427.5 { ms.append([sd * 100, z]); ms.append([sd * 200, z]); z += 95 }
                    /* 게이트 사이(유도선 위 아님) */
                    for sg in [-1.0, 1.0] { var z = 700.0; while z <= 1700 { if z != 1000 { ms.append([sd * 365, sg * z]); ms.append([sd * 200, sg * z]) }; z += 100 } }
                }
                for m in ms { addMast(W(m[0]), el, Z(m[1]), W(m[0] * 0.8), Z(m[1]), 0) }
            }
            S.add(Mesh(posGeo(FV), FM), Mesh(posGeo(YV), LM))
            continue
        }
        // 평행 유도로
        do {
            let TZ = rw.tz ?? 1700, TY = rw.tz ?? 1400
            slab(98, 122, -TZ, TZ); lt(98, 122, -TZ, TZ); rib([[110, -TZ], [110, TZ]])
            slab(548, 572, -TY, TY); lt(548, 572, -TY, TY); rib([[560, -TY], [560, TY]])
        }
        // 활주로1 ↔ 유도로: 곡선 진출 유도선 + 둥근 모서리
        for z in [-1650.0, -1000, -350, 350, 1000, 1650] {
            slab(28, 100, z - 12, z + 12); rib([[22, z], [70, z]])
            for d in [1.0, -1.0] { rib(ar(70, z + 40 * d, 40, -90 * d, 0)) }
            fil(30, z + 12, 1, 1); fil(30, z - 12, 1, -1); fil(98, z + 12, -1, 1); fil(98, z - 12, -1, -1); hold(54, z, -1)
        }
        // 활주로2 ↔ 유도로
        for z in [-1300.0, -650, 650, 1300] {
            slab(570, 620, z - 12, z + 12); rib([[620, z], [590, z]])
            for d in [1.0, -1.0] { rib(ar(590, z + 30 * d, 30, -90 * d, -180 * d)) }
            fil(572, z + 12, 1, 1); fil(572, z - 12, 1, -1); fil(617.5, z + 12, -1, 1); fil(617.5, z - 12, -1, -1); hold(596, z, 1)
        }
        // 계류장 + 순환 유도로
        rect(140, 427, Z0, Z1, AP, 0.12, 0.06); pv(140, 427, Z0, Z1)
        slab(110, 560, Z0 - 22, Z0 + 2); slab(110, 560, Z1 + 18, Z1 + 42); slab(278, 302, Z0 - 22, rw.g1 != nil ? rw.g1![7] + 40 : Z1 + 42)
        for zc in [Z0 - 10, Z1 + 30] {
            rib([[140, zc], [530, zc]])
            for d in [1.0, -1.0] { rib(ar(140, zc + 30 * d, 30, -90 * d, -180 * d)); rib(ar(530, zc + 30 * d, 30, -90 * d, 0)) }
            fil(122, zc + 12, 1, 1); fil(122, zc - 12, 1, -1); fil(548, zc + 12, -1, 1); fil(548, zc - 12, -1, -1)
        }
        fil(278, Z0 + 2, -1, 1); fil(302, Z0 + 2, 1, 1); fil(278, Z1 + 18, -1, -1); fil(302, Z1 + 18, 1, -1)
        rib([[290, Z0 + 20], [290, rw.g1 != nil ? rw.g1![7] + 30 : Z1]])
        if rw.g2 != nil { slab(278, 302, rw.cs[0] + rw.cs[1] / 2 + 22, Z1 + 42); rib([[290, rw.cs[0] + rw.cs[1] / 2 + 30], [290, Z1 + 30]]) }
        for e in [1.0, -1.0] { rib(ar(290 + 30 * e, Z0 + 20, 30, e > 0 ? 180 : 0, e > 0 ? 270 : -90)); rib(ar(290 + 30 * e, Z1, 30, e > 0 ? 180 : 0, 90)) }
        // 터미널
        for sc in rw.seg { S.add(mk(46, 1.2, sc[1], mat(0x94a3b8), X(443), el + 18.8, Z(sc[0]))) }
        do {
            let lm = mat(0xcfd6dd), gl2 = MeshStandardMaterial(["color": 0x8fc3dc, "metalness": 0.5, "roughness": 0.12, "transparent": true, "opacity": 0.55, "depthWrite": false, "side": DoubleSide])
            if rw.tp == "H" { boxSkin(X(516), el, Z(CZ), 48, 18, TL, 0) }
            if rw.tp == "H" { S.add(mk(48, 18, TL, lm, X(516), el + 9, Z(CZ)), mk(50, 0.8, TL + 4, mat(0x6b7480), X(516), el + 18.4, Z(CZ)), mk(30, 9, 40, lm, X(479), el + 11, Z(CZ))) }
            if rw.tp == "incheon" {
                for (si, s0) in rw.seg.enumerated() {
                    let DD = rw.hz[si], first = si == 0
                    S.add(mk(72, 24, 300, lm, X(504), el + 12, Z(DD)))
                    do {
                        let sg: Double = first ? 1 : -1
                        for i in 0..<9 {
                            let a = (-70 + Double(i) * 17.5) * Double.pi / 180, cu = 504 + 80 * sin(a), zz = DD - sg * 110 - sg * 80 * cos(a), th = atan2(ts * cos(a), sg * sin(a)), o = mk(30, 25, 28, lm, X(cu), el + 12.5, Z(zz))
                            o.rotation.y = th; S.add(o)
                            let r2 = mk(32, 0.8, 30, mat(0x6b7480), X(cu), el + 25.4, Z(zz)); r2.rotation.y = th; S.add(r2)
                        }
                    }
                    if first {
                        let Lm = rw.hz[1] - rw.hz[0], pm = mat(0x9aa5b1), pc = mat(0x7b838b)
                        S.add(mk(7, 1.6, Lm, pm, X(490), el + 7, Z((rw.hz[0] + rw.hz[1]) / 2)), mk(190, 1.6, 6, pm, X(395), el + 4, Z(rw.cs[0])))
                        var q = 0.0
                        while q <= Lm { S.add(mk(2, 7, 2, pc, X(490), el + 3.5, Z(rw.hz[0] + q))); q += 60 }
                    }
                    let ar2 = CylinderGeometry(36, 36, 300, 28, 1, false, Double.pi / 2, Double.pi); ar2.rotateX(Double.pi / 2)
                    let hh = mesh(ar2, gl2, X(504), el + 24, Z(DD)); hh.scale.y = 0.5; S.add(hh)
                    for sg in [-1.0, 1.0] {
                        let hz = s0[0] + sg * (s0[1] / 2 + 20)
                        S.add(mk(141, 17, 40, lm, X(395.5), el + 8.5, Z(hz)), mk(143, 0.8, 42, mat(0x6b7480), X(395.5), el + 17.4, Z(hz)), mk(141.4, 6, 40.4, gl2, X(395.5), el + 9, Z(hz)))
                    }
                }
            }
        }
        // 게이트 8개: 앞바퀴(노즈 기어)가 정지선(u=388)에 서도록 기체 중심은 정지선 12.96m 뒤
        let cu = 388 - NG
        let G1: [Double] = rw.g1 != nil ? rw.g1! + rw.g2! : GZ
        for k in 0..<G1.count {
            let zc = G1[k], gx = X(cu), gz = Z(zc), sz: Double = zc < -270 ? -1 : 1
            let br = makeBridge(gx, el, gz, -ts * Double.pi / 2), gr = makeGarage(gx, el, gz, -ts * Double.pi / 2); S.add(br, gr)
            rib([[330, zc], [388, zc]]); for d in [1.0, -1.0] { rib(ar(330, zc + 40 * d, 40, 180, d > 0 ? 270 : 90)) }
            rect(387.3, 388.7, zc - 7, zc + 7, YL, 0.04, 0.17)
            let nm = String(rw.sn.first!) + String(k < 8 ? k + 1 : k + 13)
            let l = lb(nm, "#22d3ee"); l.position.set(X(423), el + 23, gz); S.add(l)
            let bm = Mesh(CylinderGeometry(6, 6, 40, 20, 1, true), MeshBasicMaterial(["color": 0x22d3ee, "transparent": true, "opacity": 0.2, "side": DoubleSide, "depthWrite": false])); bm.position.set(X(388), el + 20, gz); S.add(bm)
            let g = Gate(br: br, door: gr.u); g.x = gx; g.z = gz; g.r = 13; g.i = idx; g.n = nm; g.ts = ts; g.el = el; g.yaw = -ts * Double.pi / 2; g.dr = 0; g.cur = 0
            g.ox = rw.x; g.oz = rw.z; g.cu = cu; g.zl = zc; g.sz = sz; g.pbL = cu - 290 - PR + PR * Double.pi / 2 + 14
            GA.append(g); GS.append(g)
        }
        if let gcL = rw.gc {
            let lm = mat(0xcfd6dd), gl3 = MeshStandardMaterial(["color": 0x8fc3dc, "metalness": 0.5, "roughness": 0.12, "transparent": true, "opacity": 0.55, "depthWrite": false]), zc0 = rw.cs[0], L0 = rw.cs[1], zs = gcL[0] - 60
            slab(121, 145, zs, Z1 + 42); slab(421, 445, zs, Z1 + 42); rib([[133, zs + 20], [133, Z1]]); rib([[433, zs + 20], [433, Z1]])
            S.add(mk(40, 16, L0, lm, X(283), el + 8, Z(zc0)), mk(40.6, 6, L0 + 0.6, gl3, X(283), el + 9, Z(zc0)), mk(44, 0.8, L0 + 4, mat(0x6b7480), X(283), el + 16.4, Z(zc0)))
            for sd in [0.0, 1.0] {
                let t2 = sd != 0 ? -ts : ts, su: Double = sd != 0 ? 335 : 231, ox = rw.x + ts * (sd != 0 ? 723 : su - 388)
                func X2(_ u: Double) -> Double { return ox + t2 * u }
                for (k, zc) in gcL.enumerated() {
                    let gx = X2(cu), gz = Z(zc), br = makeBridge(gx, el, gz, -t2 * Double.pi / 2), gr = makeGarage(gx, el, gz, -t2 * Double.pi / 2)
                    let nm = String(rw.sn.first!) + String(Int(8 + sd * 6) + k + 1), cA = sd != 0 ? su + 58 : su - 58; S.add(br, gr)
                    rib([[su, zc], [cA, zc]])
                    for d in [1.0, -1.0] { rib(sd != 0 ? ar(cA, zc + 40 * d, 40, 0, d > 0 ? -90 : 90) : ar(cA, zc + 40 * d, 40, 180, d > 0 ? 270 : 90)) }
                    rect(su - 0.7, su + 0.7, zc - 7, zc + 7, YL, 0.04, 0.17)
                    let l = lb(nm, "#22d3ee"); l.position.set(X(283), el + 22, gz); S.add(l)
                    let bm = Mesh(CylinderGeometry(6, 6, 40, 20, 1, true), MeshBasicMaterial(["color": 0x22d3ee, "transparent": true, "opacity": 0.2, "side": DoubleSide, "depthWrite": false])); bm.position.set(X2(388), el + 20, gz); S.add(bm)
                    let g = Gate(br: br, door: gr.u); g.x = gx; g.z = gz; g.r = 13; g.i = idx; g.n = nm; g.ts = t2; g.el = el; g.yaw = -t2 * Double.pi / 2; g.dr = 0; g.cur = 0
                    g.ox = ox; g.oz = rw.z; g.cu = cu; g.zl = zc; g.sz = 1; g.pbL = cu - 290 - PR + PR * Double.pi / 2 + 14
                    GA.append(g); GS.append(g)
                }
            }
        }

        // 계류장 대형 투광등 마스트(게이트 쪽 위주) + 터미널 내부 조명
        do {
            var pts: [[Double]] = []
            var k = -1
            while k < GZ.count {
                let z = (k < 0 ? GZ[0] - 95 : GZ[k]) + 47.5
                pts.append([405, z]); pts.append([315, z]); if k % 2 == 0 { pts.append([230, z]) }
                k += 1
            }
            for z in [Z0, Z1] { pts.append([405, z]); pts.append([315, z]) }
            let n = pts.count
            let pm2 = InstancedMesh(CylinderGeometry(0.5, 0.8, 30, 8), mat(0x7b838b), n), hm = InstancedMesh(BoxGeometry(7, 1.2, 2.2), MeshBasicMaterial(["color": 0xfff1c8]), n)
            let gm = InstancedMesh(CircleGeometry(50, 32), MeshBasicMaterial(["map": POOLTEX(), "color": 0xffe6a8, "transparent": true, "opacity": 0, "depthWrite": false, "blending": AdditiveBlending, "fog": false, "polygonOffset": true, "polygonOffsetFactor": -6, "polygonOffsetUnits": -6]), n), D = Object3D()
            gm.material.userData["k"] = 0.62; hm.material.userData["k"] = 1; APLM.append(gm.material)
            for (i, q) in pts.enumerated() {
                let x = X(q[0]), z = Z(q[1])
                D.rotation.set(0, 0, 0); D.position.set(x, el + 15, z); D.updateMatrix(); pm2.setMatrixAt(i, D.matrix)
                D.rotation.set(0, -ts * Double.pi / 2, 0); D.position.set(x, el + 30.4, z); D.updateMatrix(); hm.setMatrixAt(i, D.matrix)
                D.rotation.set(-Double.pi / 2, 0, 0); D.position.set(x, el + 0.5, z); D.updateMatrix(); gm.setMatrixAt(i, D.matrix)
            }
            for m in [pm2, hm] { m.frustumCulled = false; S.add(m) }
            for q in pts {
                let mx = X(q[0]), mz = Z(q[1]), ax = X(q[0] + (360 - q[0]) * 0.4)
                MAST.append([mx, el + 29, mz, ax, el, mz]); GLP.append(contentsOf: [mx, el + 30, mz, 1, 0.92, 0.72, 24])
            }
            let core = MeshBasicMaterial(["color": 0x243038]); core.userData["col"] = 1; APLM.append(core)
            let glass = MeshStandardMaterial(["color": 0x8fc4e4, "metalness": 0.75, "roughness": 0.06, "transparent": true, "opacity": 0.3, "depthWrite": false]), frm = mat(0x2d3640)
            for sc in rw.seg {
                let SC = sc[0], SL = sc[1]
                boxSkin(X(443), el, Z(SC), 36, 17.6, SL, 0); S.add(mk(33, 16.6, SL - 6, core, X(443), el + 8.9, Z(SC)), mk(36, 17.6, SL, glass, X(443), el + 9.4, Z(SC)), mk(36.6, 0.6, SL, frm, X(443), el + 0.3, Z(SC)))
                for sd in [-1.0, 1.0] {
                    let fx = X(443 + sd * 18.2)
                    for yy in [0.8, 6.5, 12.2, 18.2] { S.add(mk(0.5, 0.5, SL, frm, fx, el + yy, Z(SC))) }
                    let NM = Int(jsRound(SL / 12.2)), mm = InstancedMesh(BoxGeometry(0.5, 17.6, 0.7), frm, NM)
                    for i in 0..<NM { D.rotation.set(0, 0, 0); D.position.set(fx, el + 9.4, Z(SC - SL / 2 + Double(i) * 12.2)); D.updateMatrix(); mm.setMatrixAt(i, D.matrix) }
                    mm.frustumCulled = false; S.add(mm)
                }
            }
        }
        // 추가 연료 구역 3개 (계류장 서쪽 빈 공간)
        for fzz in (rw.g1 != nil ? [Z0 + 130, Z0 + 330, Z0 + 530] : [Z0 + 130, (Z0 + Z1) / 2 - 30, Z1 - 90]) {
            let fu = 205.0, fx = X(fu), fzp = Z(fzz)
            rect(fu - 16, fu + 16, fzz - 16, fzz + 16, mat(0x6a4a20), 0.06, 0.1)
            let bcn = Mesh(CylinderGeometry(6, 6, 45, 20, 1, true), MeshBasicMaterial(["color": 0xfb923c, "transparent": true, "opacity": 0.24, "side": DoubleSide, "depthWrite": false])); bcn.position.set(fx, el + 22, fzp); S.add(bcn)
            let cv = Canvas2D(256, 64); let g2 = cv.getContext("2d")
            g2.fillStyle = "rgba(8,15,22,.8)"; g2.fillRect(0, 0, 256, 64); g2.strokeStyle = "#fb923c"; g2.lineWidth = 4; g2.strokeRect(2, 2, 252, 60); g2.fillStyle = "#fb923c"; g2.font = "bold 26px sans-serif"; g2.textAlign = "center"; g2.fillText("연료 구역", 128, 42)
            let lbs = fzSprite(cv); lbs.scale.set(44, 11, 1); lbs.position.set(fx, el + 53, fzp); S.add(lbs)
            let tk = mesh(CylinderGeometry(1.6, 1.6, 7, 12), mat(0xf1f5f9), fx + 9, el + 2.9, fzp); tk.rotation.x = Double.pi / 2; S.add(tk, mesh(BoxGeometry(3, 2.4, 3), mat(0xef4444), fx + 9, el + 1.7, fzp + 5.5))
            for y in [6.0, 26, 46] { GLP.append(contentsOf: [fx, el + y, fzp, 0.98, 0.57, 0.24, 36]) }
            FZ.append(FZItem(x: fx, z: fzp, r: 17, i: idx))
        }
        S.add(Mesh(posGeo(FV), FM), Mesh(posGeo(YV), LM))
    }
    // 터그 트럭 (앞=-z, 예인봉이 앞쪽)
    do {
        let wm = mat(0x111827), yw = mat(0xf59e0b), dk = mat(0x374151), gl = mat(0x0b1220)
        func wh(_ x: Double, _ z: Double) -> Mesh {
            let g = CylinderGeometry(0.55, 0.55, 0.5, 24); g.rotateZ(Double.pi / 2)
            return mesh(g, wm, x, 0.55, z)
        }
        TUGO.add(mk(3.2, 0.7, 6.6, dk, 0, 0.8, 0), mk(3, 1, 4.4, yw, 0, 1.6, 0.6), mk(2.6, 1.3, 2.3, mat(0xfbbf24), 0, 2.75, 1.5), mk(2.5, 0.75, 0.08, gl, 0, 2.95, 0.35), mk(0.06, 0.75, 1.7, gl, 1.31, 2.95, 1.5), mk(0.06, 0.75, 1.7, gl, -1.31, 2.95, 1.5),
                 mk(3.3, 0.4, 0.15, mat(0x111827), 0, 0.95, -3.35), mk(0.9, 0.15, 0.1, bmC(0xffffff), -1, 1.4, -2.7), mk(0.9, 0.15, 0.1, bmC(0xffffff), 1, 1.4, -2.7),
                 mk(0.4, 0.4, 4.4, dk, 0, 0.7, -5.4), mk(1, 0.4, 1, mat(0xef4444), 0, 0.7, -7.2), mesh(CylinderGeometry(0.25, 0.3, 0.35, 10), bmC(0xff9500), 0, 3.55, 1.9), wh(1.7, -2.2), wh(-1.7, -2.2), wh(1.7, 2.2), wh(-1.7, 2.2))
        TUGO.visible = false; S.add(TUGO)
    }
}

/* ===== 공항 디테일: 터미널 지붕·간판·진입 캐노피·도로, 풍향계 ===== */
var APLM: [Material] = []
var APSOCK: [(g: Group, ph: Double)] = []
func core03_initDetail() {
    let sockTex: CanvasTexture = {
        let c = Canvas2D(8, 64); let g = c.getContext("2d")
        for i in 0..<8 { g.fillStyle = i % 2 != 0 ? "#f5f5f5" : "#ff6a1a"; g.fillRect(0, Double(i) * 8, 8, 8) }
        let t = CanvasTexture(c); t.wrapS = RepeatWrapping; t.wrapT = RepeatWrapping; return t
    }()
    let sockM = MeshStandardMaterial(["map": sockTex, "roughness": 0.9, "side": DoubleSide]), mastM = mat(0xeceff1)
    let frm = mat(0x2d3640), white = mat(0xe8ecef), roofM = mat(0xb9c0c7), roadM = mat(0x303338, ["roughness": 0.95]), curbM = mat(0x9aa1a8)
    let hallM = MeshStandardMaterial(["color": 0xbfdcec, "metalness": 0.5, "roughness": 0.1, "transparent": true, "opacity": 0.55, "depthWrite": false, "side": DoubleSide])
    let D = Object3D()
    for (idx, rw) in RW.enumerated() {
        _ = idx
        let ts = rw.ts, el = rw.el
        func X(_ u: Double) -> Double { return rw.x + ts * u }
        func Z(_ z: Double) -> Double { return rw.z + z }
        @discardableResult func box(_ w: Double, _ h: Double, _ d: Double, _ m: Material, _ u: Double, _ y: Double, _ z: Double) -> Mesh {
            let o = mesh(BoxGeometry(w, h, d), m, X(u), el + y, Z(z)); o.castShadow = true; o.receiveShadow = true; S.add(o); return o
        }
        let DL = rw.dl, DC = rw.dc
        if rw.id == "ALPHA" { continue }
        // 풍향계 (활주로 바깥쪽, 접근 구역 근처)
        do {
            let g = Group(); g.position.set(X(-48), el + 9, Z(900))
            let sk = CylinderGeometry(0.35, 1, 5, 12, 1, true); sk.rotateZ(-Double.pi / 2); sk.translate(2.5, 0, 0); let sm = mesh(sk, sockM); sm.rotation.z = -0.1; g.add(sm)
            S.add(g, mesh(CylinderGeometry(0.12, 0.2, 9, 6), mastM, X(-48), el + 4.5, Z(900))); APSOCK.append((g: g, ph: random() * 6))
        }
        // 지붕 가장자리 마감 + 지붕 설비
        box(0.9, 2.2, DL, white, 420.2, 19.9, DC); box(0.9, 2.2, DL, white, 465.8, 19.9, DC)
        do {
            let n = 34, im = InstancedMesh(BoxGeometry(1, 1, 1), roofM, n); var k = 0
            while k < n {
                let z = DC + (srng() - 0.5) * (DL - 40); if abs(z - DC) < 85 { continue }
                let sx = 3 + srng() * 5, sy = 1.2 + srng() * 1.8, sz = 3 + srng() * 6
                D.rotation.set(0, 0, 0); D.position.set(X(443 + (srng() - 0.5) * 26), el + 19.4 + sy / 2, Z(z)); D.scale.set(sx, sy, sz); D.updateMatrix(); im.setMatrixAt(k, D.matrix); k += 1
            }
            im.frustumCulled = false; S.add(im)
        }
        // 중앙 홀: 유리 아치 지붕 + 늑골
        do {
            let ar = CylinderGeometry(20, 20, 150, 24, 1, false, Double.pi / 2, Double.pi); ar.rotateX(Double.pi / 2); let h = mesh(ar, hallM, X(443), el + 19.4, Z(DC)); h.scale.y = 0.4; S.add(h)
            let tor = TorusGeometry(20, 0.25, 6, 24, Double.pi)
            for i in 0...12 { let r = mesh(tor, frm, X(443), el + 19.4, Z(DC - 75 + Double(i) * 12.5)); r.scale.y = 0.4; S.add(r) }
            box(40, 0.6, 150, frm, 443, 19.5, DC)
        }
        // 터미널 간판 (밤에는 발광)
        do {
            let cv = Canvas2D(1024, 96); let g = cv.getContext("2d"); g.fillStyle = "#0b3b66"; g.fillRect(0, 0, 1024, 96); g.fillStyle = "#e8f4ff"; g.font = "bold 62px Arial,Helvetica,sans-serif"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText(rw.sn + "  AIRPORT", 512, 52)
            let tx = CanvasTexture(cv); tx.anisotropy = Int(MAXA); let sm = MeshStandardMaterial(["map": tx, "emissiveMap": tx, "emissive": 0xffffff, "emissiveIntensity": 0.05, "roughness": 0.6]); APSG.append(sm)
            let pl = mesh(PlaneGeometry(110, 10.3), sm, X(419.6), el + 24.6, Z(DC)); pl.rotation.y = -ts * Double.pi / 2; S.add(pl); box(0.8, 10.7, 110.4, frm, 420.5, 24.6, DC)
        }
        // 육측 출발층 캐노피 + 기둥 + 진입도로 + 연석 + 차량
        box(18, 0.7, 140, white, 475, 8, DC)
        for i in 0..<9 { let c = mesh(CylinderGeometry(0.4, 0.4, 8, 8), frm, X(483.5), el + 4, Z(DC - 64 + Double(i) * 16)); c.castShadow = true; S.add(c) }
        do { let RL: Double = rw.tp == "bar" ? jsRound(DL * 0.36) : 0.01; box(26, 0.12, RL, roadM, 496, 0.06, DC); box(1, 0.3, RL, curbM, 483, 0.15, DC); box(1, 0.3, RL, curbM, 509, 0.15, DC) }
        do {
            let n = 26, im = InstancedMesh(BoxGeometry(1.9, 1.4, 4.4), mat(0xffffff), n), col = Color(), pal = [0xf1f5f9, 0x1f2937, 0x9ca3af, 0xb91c1c, 0x1d4ed8, 0xfacc15, 0x374151]
            for i in 0..<n {
                D.rotation.set(0, srng() < 0.5 ? 0 : Double.pi, 0); D.position.set(X(i % 2 != 0 ? 499 : 503), el + 0.8, Z(DC - 130 + srng() * 260)); D.scale.set(1, 1, 1); D.updateMatrix(); im.setMatrixAt(i, D.matrix)
                col.setHex(pal[Int(toInt32(srng() * Double(pal.count)))]); im.setColorAt(i, col)
            }
            im.frustumCulled = false; S.add(im)
        }
    }
}

/* ===== 랜드사이드: 활주로 건너편 대형 주차장 + 공항철도 순환선(지하 터널) ===== */
var TRN: [(Double) -> Void] = []
func core03_initLandside() {
    func tex(_ w: Int, _ h: Int, _ f: (Canvas2DContext) -> Void) -> CanvasTexture {
        let c = Canvas2D(w, h); f(c.getContext("2d")); let t = CanvasTexture(c); t.wrapS = RepeatWrapping; t.wrapT = RepeatWrapping; t.anisotropy = Int(MAXA); return t
    }
    let stall = tex(64, 128) { g in
        g.fillStyle = "#50565f"; g.fillRect(0, 0, 64, 128); g.strokeStyle = "#f1f5f9"; g.lineWidth = 2
        var x = 1.0
        while x <= 64 { g.beginPath(); g.moveTo(x, 4); g.lineTo(x, 56); g.moveTo(x, 72); g.lineTo(x, 124); g.stroke(); x += 16 }
    }
    let gar = tex(128, 128) { g in
        g.fillStyle = "#aeb7c0"; g.fillRect(0, 0, 128, 128)
        for i in 0..<4 { g.fillStyle = "#2b3138"; g.fillRect(4, Double(i) * 32 + 8, 120, 18); g.fillStyle = "#d6dce2"; g.fillRect(0, Double(i) * 32 + 26, 128, 6) }
    }
    func tag(_ t: String, _ c: String, _ w: Double, _ h: Double) -> Sprite {
        let cv = Canvas2D(512, 128); let g = cv.getContext("2d")
        g.fillStyle = "rgba(8,15,22,.88)"; g.fillRect(0, 0, 512, 128); g.strokeStyle = c; g.lineWidth = 8; g.strokeRect(4, 4, 504, 120); g.fillStyle = c; g.font = "bold 62px sans-serif"; g.textAlign = "center"; g.fillText(t, 256, 86)
        let sp = fzSprite(cv); sp.scale.set(w, h, 1); return sp
    }
    let pal = [0xf1f5f9, 0x1f2937, 0x9ca3af, 0xb91c1c, 0x1d4ed8, 0xfacc15, 0x374151, 0x15803d]
    for rw in RW {
        if rw.tp == "incheon" && rw.id != "ALPHA" {
            let q = rw.ts
            func X0(_ u: Double) -> Double { return rw.x + q * u }
            let l1 = tag("일반동 TERMINAL", "#e8f4ff", 80, 20), l2 = tag("탑승동 CONCOURSE", "#facc15", 80, 20)
            l1.position.set(X0(504), rw.el + 50, rw.z + rw.dc); l2.position.set(X0(283), rw.el + 28, rw.z + rw.cs[0]); S.add(l1, l2)
        }
        if rw.id == "ALPHA" { continue }
        let ts = rw.ts, el = rw.el
        func X(_ u: Double) -> Double { return rw.x + ts * u }
        func Z(_ z: Double) -> Double { return rw.z + z }
        let CZ = -270.0, big = rw.tp != "bar", TL = rw.TL, U0 = 700.0, UW = 150.0
        let PL = jsRound(Swift.min(900, Swift.max(216, TL * (big ? 1.1 : 0.9))) / 18) * 18, D = Object3D()
        do {
            let pg = PlaneGeometry(UW, PL); pg.rotateX(-Double.pi / 2); let tm = stall.clone(); tm.needsUpdate = true; tm.repeatV.set(UW / 12, PL / 18)
            let lot = mesh(pg, MeshStandardMaterial(["map": tm, "roughness": 0.92, "polygonOffset": true, "polygonOffsetFactor": -2, "polygonOffsetUnits": -2]), X(U0 + UW / 2), el + 0.1, Z(CZ)); lot.receiveShadow = true; S.add(lot)
            let rows = Int(PL / 18), im = InstancedMesh(BoxGeometry(1.9, 1.4, 4.4), mat(0xffffff), rows * 100), col = Color(), gz: [Double] = big ? [CZ - 120, CZ + 120] : []
            var n = 0
            for r in 0..<rows {
                for o in [4.2, 13.8] {
                    for j in 0..<50 {
                        if srng() > 0.72 { continue }
                        let u = U0 + 1.5 + Double(j) * 3, z = CZ - PL / 2 + Double(r) * 18 + o
                        if big && u < 790 && gz.contains(where: { abs(z - $0) < 85 }) { continue }
                        D.position.set(X(u), el + 0.8, Z(z)); D.rotation.set(0, 0, 0); D.scale.set(1, 1, 1); D.updateMatrix(); im.setMatrixAt(n, D.matrix)
                        col.setHex(pal[Int(toInt32(srng() * Double(pal.count)))]); im.setColorAt(n, col); n += 1
                    }
                }
            }
            im.count = n; im.frustumCulled = false; S.add(im)
            for (i, g) in gz.enumerated() {
                let m = mesh(BoxGeometry(80, 30, 150), MeshStandardMaterial(["map": gar, "roughness": 0.85]), X(U0 + 42), el + 15, Z(g)); m.castShadow = true; m.receiveShadow = true; S.add(m)
                let t = tag("P" + String(i + 1), "#facc15", 50, 12.5); t.position.set(X(U0 + 42), el + 40, Z(g)); S.add(t)
            }
            let t = tag("주차장 PARKING", "#38bdf8", 100, 25); t.position.set(X(U0 + UW / 2), el + (big ? 60 : 38), Z(CZ)); S.add(t)
        }
        // 공항철도 순환선: 터미널역 → 유도로·활주로 2 아래 터널 → 주차장역 → 다시 순환
        let RZ: Double = rw.tp == "H" ? CZ + TL / 2 + 45 : rw.tp == "incheon" ? rw.dc + 210 : CZ
        let R = 10.0, A0 = 520.0, A1 = 1900.0, Ls = A1 - A0, Lc = Double.pi * R, Lt = 2 * Ls + 2 * Lc
        func pos(_ s0: Double) -> [Double] {
            let s = jsMod(jsMod(s0, Lt) + Lt, Lt)
            if s < Ls { return [A0 + s, RZ - R] }
            if s < Ls + Lc { let a = (s - Ls) / R; return [A1 + R * sin(a), RZ - R * cos(a)] }
            if s < 2 * Ls + Lc { return [A1 - (s - Ls - Lc), RZ + R] }
            let a = (s - 2 * Ls - Lc) / R; return [A0 - R * sin(a), RZ + R * cos(a)]
        }
        func sm(_ x: Double) -> Double { return x <= 0 ? 0 : x >= 1 ? 1 : x * x * (3 - 2 * x) }
        func dep(_ u: Double) -> Double { return sm((u - 535) / 16) * (1 - sm((u - 690) / 16)) }
        do {
            var rv: [Double] = []
            var s = 0.0
            while s < Lt {
                let a = pos(s), b = pos(s + 3)
                if dep(a[0]) > 0.02 || dep(b[0]) > 0.02 { s += 3; continue }
                let dx = b[0] - a[0], dz = b[1] - a[1], l = hypot(dx, dz) != 0 ? hypot(dx, dz) : 1, nx = -dz / l * 2.2, nz = dx / l * 2.2
                let q: [[Double]] = [[a[0] + nx, a[1] + nz], [a[0] - nx, a[1] - nz], [b[0] + nx, b[1] + nz], [b[0] - nx, b[1] - nz]]
                for k in [0, 1, 2, 1, 3, 2] { rv.append(contentsOf: [X(q[k][0]), el + 0.16, Z(q[k][1])]) }
                s += 3
            }
            let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(rv, 3)); g.computeVertexNormals()
            S.add(Mesh(g, MeshStandardMaterial(["color": 0x2a2f36, "roughness": 0.9, "side": DoubleSide, "polygonOffset": true, "polygonOffsetFactor": -3, "polygonOffsetUnits": -3])))
        }
        let conc = mat(0xd6dce2), dk = mat(0x1b2026)
        for (u, nm) in [(528.0, "공항철도 터미널역"), (722, "P1 주차장역"), (1010, "P2 장기주차장역"), (1410, "P3 장기주차장역"), (1810, "P4 장기주차장역")] {
            let pf = mesh(BoxGeometry(30, 0.9, 8), conc, X(u), el + 0.45, Z(RZ)); pf.receiveShadow = true; S.add(pf, mesh(BoxGeometry(30, 0.5, 14), conc, X(u), el + 6, Z(RZ)))
            for du in [-13.0, 13] { S.add(mesh(BoxGeometry(0.5, 6, 0.5), dk, X(u + du), el + 3, Z(RZ + 5)), mesh(BoxGeometry(0.5, 6, 0.5), dk, X(u + du), el + 3, Z(RZ - 5))) }
            let t = tag(nm, "#38bdf8", 50, 12.5); t.position.set(X(u), el + 16, Z(RZ)); S.add(t)
        }
        for u in [546.0, 699] { for sg in [-1.0, 1.0] { S.add(mesh(BoxGeometry(4, 5, 7), dk, X(u), el + 2.5, Z(RZ + sg * R))) } }
        let bodyM = mat(0xe8edf2, ["metalness": 0.3, "roughness": 0.4]), stM = mat(0x0b6fb4), glM = mat(0x10202e)
        for ph in [0.0, Lt / 2] {
            var cars: [Group] = []
            for _ in 0..<4 {
                let g = Group(); g.add(mesh(BoxGeometry(3.3, 3.4, 14.4), bodyM, 0, 2.2, 0), mesh(BoxGeometry(3.36, 0.9, 14.5), stM, 0, 1.5, 0), mesh(BoxGeometry(3.38, 1, 14.5), glM, 0, 2.9, 0)); g.frustumCulled = false; S.add(g); cars.append(g)
            }
            TRN.append { t in
                for (i, g) in cars.enumerated() {
                    let s = ph + t * 16 - Double(i) * 15.5, a = pos(s), b = pos(s + 4)
                    g.position.set(X(a[0]), el + 0.2 - 7 * dep(a[0]), Z(a[1])); g.rotation.y = atan2(ts * (b[0] - a[0]), b[1] - a[1])
                }
            }
        }
    }

    // ===== 대형 장기주차장 단지 (공항철도로 이동) + ALPHA 전용 철도/주차장 =====
    do {
        let carG = BoxGeometry(1.9, 1.4, 4.4), carM = mat(0xffffff), poleG = CylinderGeometry(0.4, 0.6, 14, 8), headG = BoxGeometry(4, 0.6, 1.6), poleM = mat(0x7b838b), headM = MeshBasicMaterial(["color": 0xfff1c8]), DD = Object3D(), cc = Color()
        func mkLots(_ G: Group, _ rw: Rwy, _ specs: [(Double, Double, Double, Double, String)]) {
            let LG = Group(); G.add(LG); var cx = 0.0, cn = 0.0
            for (pc, qc, pe, qe, lab) in specs {
                let pg = PlaneGeometry(pe, qe); pg.rotateX(-Double.pi / 2); let tm = stall.clone(); tm.needsUpdate = true; tm.repeatV.set(pe / 12, qe / 18)
                let lot = mesh(pg, MeshStandardMaterial(["map": tm, "roughness": 0.92, "polygonOffset": true, "polygonOffsetFactor": -2, "polygonOffsetUnits": -2]), pc, 0.1, qc); lot.receiveShadow = true; LG.add(lot)
                let rows = Int(floor(qe / 18)), pn = Int(floor(pe / 3)) - 1, im = InstancedMesh(carG, carM, rows * 2 * pn); var n = 0
                for r in 0..<rows {
                    for o in [4.2, 13.8] {
                        for j in 0..<pn {
                            if srng() > 0.62 { continue }
                            DD.position.set(pc - pe / 2 + 3 + Double(j) * 3, 0.8, qc - qe / 2 + Double(r) * 18 + o); DD.rotation.set(0, 0, 0); DD.scale.set(1, 1, 1); DD.updateMatrix(); im.setMatrixAt(n, DD.matrix)
                            cc.setHex(pal[Int(toInt32(srng() * Double(pal.count)))]); im.setColorAt(n, cc); n += 1
                        }
                    }
                }
                im.count = n; im.frustumCulled = false; LG.add(im)
                var pts: [[Double]] = []
                var p = pc - pe / 2 + 40
                while p <= pc + pe / 2 - 20 { var q = qc - qe / 2 + 45; while q <= qc + qe / 2 - 20 { pts.append([p, q]); q += 110 }; p += 110 }
                let pm = InstancedMesh(poleG, poleM, pts.count), hm = InstancedMesh(headG, headM, pts.count)
                for (i, t) in pts.enumerated() {
                    DD.position.set(t[0], 7, t[1]); DD.updateMatrix(); pm.setMatrixAt(i, DD.matrix); DD.position.set(t[0], 14.2, t[1]); DD.updateMatrix(); hm.setMatrixAt(i, DD.matrix)
                }
                pm.frustumCulled = false; hm.frustumCulled = false; LG.add(pm, hm)
                let t = tag(lab, "#facc15", 90, 22); t.position.set(pc, 36, qc); LG.add(t); cx += pc; cn += 1
                LG.userData["pts"] = ((LG.userData["pts"] as? [[Double]]) ?? []) + pts
            }
            G.updateMatrixWorld(true); let c = G.localToWorld(V3(cx / cn, 0, 0)); LG.userData["c"] = c
            for t in (LG.userData["pts"] as? [[Double]]) ?? [] {
                let w = G.localToWorld(V3(t[0], 13, t[1])), g2 = G.localToWorld(V3(t[0], 0, t[1]))
                MAST.append([w.x, w.y, w.z, g2.x, g2.y, g2.z]); GLP.append(contentsOf: [w.x, w.y + 1, w.z, 1, 0.92, 0.72, 20])
            }
            LOTG.append(LG)
        }
        // 비-ALPHA: 철도 연장선 양옆에 대형 주차장 3개소 × 2면
        for rw in RW {
            if rw.id == "ALPHA" { continue }
            let ts = rw.ts, RZ: Double = rw.tp == "H" ? -270 + rw.TL / 2 + 45 : rw.tp == "incheon" ? rw.dc + 210 : -270, G = Group()
            G.position.set(rw.x, rw.el, rw.z + RZ); G.rotation.y = ts > 0 ? 0 : Double.pi; S.add(G)
            var sp: [(Double, Double, Double, Double, String)] = []
            for (p, l) in [(1010.0, "P2 장기주차장"), (1410, "P3 장기주차장"), (1810, "P4 장기주차장")] { for sg in [-1.0, 1.0] { sp.append((p, sg * (28 + 225), 340, 450, l + (sg > 0 ? " A" : " B"))) } }
            mkLots(G, rw, sp)
        }
        // ALPHA: 터미널 북쪽 끝에서 지하 → 지상 철도, 장기주차장 3개소 × 2면
        do {
            let rw = RW[0], G = Group(); G.position.set(rw.x + rw.ts * 600, rw.el, rw.z); G.rotation.y = -Double.pi / 2; S.add(G)
            let R = 10.0, A0 = 350.0, A1 = 3060.0, Ls = A1 - A0, Lc = Double.pi * R, Lt = 2 * Ls + 2 * Lc
            func sm(_ x: Double) -> Double { return x <= 0 ? 0 : x >= 1 ? 1 : x * x * (3 - 2 * x) }
            func dep(_ p: Double) -> Double { return sm((p - 368) / 20) * (1 - sm((p - 2140) / 20)) }
            func pos(_ q0: Double) -> [Double] {
                let q = jsMod(jsMod(q0, Lt) + Lt, Lt)
                if q < Ls { return [A0 + q, -R] }
                if q < Ls + Lc { let a = (q - Ls) / R; return [A1 + R * sin(a), -R * cos(a)] }
                if q < 2 * Ls + Lc { return [A1 - (q - Ls - Lc), R] }
                let a = (q - 2 * Ls - Lc) / R; return [A0 - R * sin(a), R * cos(a)]
            }
            do {
                var rv: [Double] = []
                var q = 0.0
                while q < Lt {
                    let a = pos(q), b = pos(q + 3)
                    if dep(a[0]) > 0.02 || dep(b[0]) > 0.02 { q += 3; continue }
                    let dx = b[0] - a[0], dz = b[1] - a[1], l = hypot(dx, dz) != 0 ? hypot(dx, dz) : 1, nx = -dz / l * 2.2, nz = dx / l * 2.2
                    let Q: [[Double]] = [[a[0] + nx, a[1] + nz], [a[0] - nx, a[1] - nz], [b[0] + nx, b[1] + nz], [b[0] - nx, b[1] - nz]]
                    for k in [0, 1, 2, 1, 3, 2] { rv.append(contentsOf: [Q[k][0], 0.16, Q[k][1]]) }
                    q += 3
                }
                let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(rv, 3)); g.computeVertexNormals()
                G.add(Mesh(g, MeshStandardMaterial(["color": 0x2a2f36, "roughness": 0.9, "side": DoubleSide, "polygonOffset": true, "polygonOffsetFactor": -3, "polygonOffsetUnits": -3])))
            }
            let conc = mat(0xd6dce2), dk = mat(0x1b2026)
            for (p, nm) in [(352.0, "공항철도 터미널역"), (2350, "P1 장기주차장역"), (2680, "P2 장기주차장역"), (3010, "P3 장기주차장역")] {
                G.add(mesh(BoxGeometry(30, 0.9, 8), conc, p, 0.45, 0), mesh(BoxGeometry(30, 0.5, 14), conc, p, 6, 0))
                for du in [-13.0, 13] { G.add(mesh(BoxGeometry(0.5, 6, 0.5), dk, p + du, 3, 5), mesh(BoxGeometry(0.5, 6, 0.5), dk, p + du, 3, -5)) }
                let t = tag(nm, "#38bdf8", 50, 12.5); t.position.set(p, 16, 0); G.add(t)
            }
            let bodyM = mat(0xe8edf2, ["metalness": 0.3, "roughness": 0.4]), stM = mat(0x0b6fb4), glM = mat(0x10202e)
            for ph in [0.0, Lt / 2] {
                var cars: [Group] = []
                for _ in 0..<4 {
                    let g = Group(); g.add(mesh(BoxGeometry(3.3, 3.4, 14.4), bodyM, 0, 2.2, 0), mesh(BoxGeometry(3.36, 0.9, 14.5), stM, 0, 1.5, 0), mesh(BoxGeometry(3.38, 1, 14.5), glM, 0, 2.9, 0)); g.frustumCulled = false; G.add(g); cars.append(g)
                }
                TRN.append { t in
                    for (i, g) in cars.enumerated() {
                        let q = ph + t * 16 - Double(i) * 15.5, a = pos(q), b = pos(q + 4)
                        g.position.set(a[0], 0.2 - 7 * dep(a[0]), a[1]); g.rotation.y = atan2(b[0] - a[0], b[1] - a[1])
                    }
                }
            }
            var sp: [(Double, Double, Double, Double, String)] = []
            for (p, l) in [(2350.0, "P1 장기주차장"), (2680, "P2 장기주차장"), (3010, "P3 장기주차장")] { for sg in [-1.0, 1.0] { sp.append((p, sg * (28 + 225), 320, 450, l + (sg > 0 ? " A" : " B"))) } }
            mkLots(G, rw, sp)
        }
    }
}

/* ===== 공항 확장: 격납고 단지 · 화물창고 · 소방서 · 연료 저장소 · 울타리 · 계류장 지상 차량 ===== */
func core03_initExpand() {
    func hx(_ h: Int) -> [Double] { return [Double((h >> 16) & 255) / 255, Double((h >> 8) & 255) / 255, Double(h & 255) / 255] }
    let B = BoxGeometry(1, 1, 1), WHL = CylinderGeometry(1, 1, 1, 10), TKG = CylinderGeometry(1, 1, 1, 14)
    WHL.rotateZ(Double.pi / 2); TKG.rotateX(Double.pi / 2)
    func bx(_ sx: Double, _ sy: Double, _ sz: Double, _ x: Double, _ y: Double, _ z: Double, _ c: Int) -> MgPart { return MgPart(g: B, s: [sx, sy, sz], p: [x, y, z], c: hx(c)) }
    func wh(_ x: Double, _ y: Double, _ z: Double, _ r: Double) -> MgPart { return MgPart(g: WHL, s: [0.35, r, r], p: [x, y, z], c: hx(0x15181c)) }
    func tk(_ r: Double, _ l: Double, _ x: Double, _ y: Double, _ z: Double, _ c: Int) -> MgPart { return MgPart(g: TKG, s: [r, r, l], p: [x, y, z], c: hx(c)) }
    func tractor() -> [MgPart] { return [bx(1.7, 0.8, 2.6, 0, 0.8, 0, 0xf2b705), bx(1.6, 1.1, 1.3, 0, 1.6, -0.4, 0xf2b705), bx(1.7, 0.1, 1.5, 0, 2.2, -0.4, 0x30363d), wh(0.9, 0.4, -0.9, 0.4), wh(-0.9, 0.4, -0.9, 0.4), wh(0.9, 0.4, 0.9, 0.4), wh(-0.9, 0.4, 0.9, 0.4)] }
    func train() -> [MgPart] {
        var a = tractor(); let tn = [0x2f3a46, 0x7c4a2d, 0x1f2937]
        for i in 0..<3 {
            let z = 4.2 + Double(i) * 4
            a.append(contentsOf: [bx(2, 0.2, 3.4, 0, 0.65, z, 0x8d97a2), bx(1.7, 1, 2.9, 0, 1.25, z, tn[i]), wh(0.95, 0.35, z - 1.1, 0.35), wh(-0.95, 0.35, z - 1.1, 0.35), wh(0.95, 0.35, z + 1.1, 0.35), wh(-0.95, 0.35, z + 1.1, 0.35), bx(0.15, 0.15, 1.3, 0, 0.55, z - 2.3, 0x30363d)])
        }
        return a
    }
    func wheels6() -> [MgPart] { return [wh(1.2, 0.55, -3.2, 0.55), wh(-1.2, 0.55, -3.2, 0.55), wh(1.2, 0.55, 1.6, 0.55), wh(-1.2, 0.55, 1.6, 0.55), wh(1.2, 0.55, 3.4, 0.55), wh(-1.2, 0.55, 3.4, 0.55)] }
    func fuel() -> [MgPart] { return [bx(2.5, 0.5, 9, 0, 0.9, 0, 0x2a2f35), bx(2.4, 1.8, 2.2, 0, 1.9, -3.4, 0xf1f5f9), tk(1.2, 6, 0, 2.1, 1.2, 0xe8edf1), tk(1.25, 0.8, 0, 2.1, 1.2, 0xdc2626)] + wheels6() }
    func cater() -> [MgPart] { return [bx(2.5, 0.5, 9, 0, 0.9, 0, 0x2a2f35), bx(2.3, 1.7, 2, 0, 1.8, -3.2, 0xf1f5f9), bx(2.5, 2.6, 5, 0, 3.4, 1.2, 0xdfe5ea), bx(2.52, 0.4, 5.02, 0, 3, 1.2, 0x1d4ed8)] + wheels6() }
    func gpu() -> [MgPart] { return [bx(1, 1, 1.6, 0, 0.9, 0, 0xf2b705), bx(0.12, 0.12, 1.2, 0, 0.5, -1.4, 0x30363d), wh(0.55, 0.35, 0.4, 0.35), wh(-0.55, 0.35, 0.4, 0.35)] }
    func fire() -> [MgPart] { return [bx(2.5, 0.5, 9, 0, 0.9, 0, 0x2a2f35), bx(2.4, 1.8, 2.2, 0, 1.9, -3.4, 0xc81e1e), tk(1.2, 6, 0, 2.1, 1.2, 0xc81e1e), bx(0.6, 0.2, 6, 0, 3.5, 1.2, 0xe5e7eb), bx(2.45, 0.3, 6.2, 0, 1.5, 1.2, 0xf1f5f9)] + wheels6() }
    let VM = MeshStandardMaterial(["vertexColors": true, "roughness": 0.65, "metalness": 0.12]), D = Object3D()
    let GEO: [String: BufferGeometry] = ["train": mg(train()), "fuel": mg(fuel()), "cater": mg(cater()), "gpu": mg(gpu()), "fire": mg(fire())]
    let metalM = mat(0xb4bdc6, ["metalness": 0.35, "roughness": 0.5, "side": DoubleSide]), wallM = mat(0x9aa7b5), doorM = mat(0x39434f)
    let fenceTex: CanvasTexture = {
        let c = Canvas2D(32, 32); let g = c.getContext("2d")
        g.strokeStyle = "rgba(175,180,186,1)"; g.lineWidth = 1.6; g.beginPath(); g.moveTo(0, 0); g.lineTo(32, 32); g.moveTo(32, 0); g.lineTo(0, 32); g.moveTo(-16, 16); g.lineTo(16, 48); g.moveTo(16, -16); g.lineTo(48, 16); g.stroke()
        let t = CanvasTexture(c); t.wrapS = RepeatWrapping; t.wrapT = RepeatWrapping; t.anisotropy = Int(MAXA); return t
    }()
    let LKEYS = ["train", "fuel", "cater", "gpu", "fire"]
    for (idx, rw) in RW.enumerated() {
        let ts = rw.ts, el = rw.el
        func X(_ u: Double) -> Double { return rw.x + ts * u }
        func Z(_ z: Double) -> Double { return rw.z + z }
        @discardableResult func box(_ w: Double, _ h: Double, _ d: Double, _ m: Material, _ u: Double, _ y: Double, _ z: Double) -> Mesh {
            let o = mesh(BoxGeometry(w, h, d), m, X(u), el + y, Z(z)); o.castShadow = true; o.receiveShadow = true; S.add(o); return o
        }
        if rw.id == "ALPHA" { continue }
        let accent = mat(idx % 2 != 0 ? 0x059669 : 0x2563eb), SH: Double = rw.tp == "incheon" ? -1820 : Swift.max(0, rw.gz[rw.gz.count - 1] + 65 - 130)
        // 격납고 단지(문은 램프·유도로 쪽을 향함)
        box(78, 0.14, 300, mat(0x585f68), 161, 0.07, 365 + SH)
        func hangar(_ L: Double, _ Wd: Double, _ wallH: Double, _ rise: Double, _ u: Double, _ z: Double) {
            let g = Group(); g.position.set(X(u), el, Z(z))
            let ar = CylinderGeometry(Wd / 2, Wd / 2, L, 24, 1, false, 0, Double.pi); ar.rotateZ(Double.pi / 2); let rf = mesh(ar, metalM, 0, wallH, 0); rf.scale.y = rise / (Wd / 2); rf.castShadow = true; rf.receiveShadow = true
            let wl = mesh(BoxGeometry(L, wallH, Wd), wallM, 0, wallH / 2, 0); wl.castShadow = true; wl.receiveShadow = true
            let dh = wallH + rise * 0.55, dX = -ts * (L / 2 + 0.1)
            g.add(wl, rf, mesh(BoxGeometry(L + 0.4, 1.2, Wd + 0.4), accent, 0, wallH - 0.8, 0), mesh(BoxGeometry(0.5, dh, Wd * 0.8), doorM, dX, dh / 2, 0))
            for i in -3...3 { g.add(mesh(BoxGeometry(0.6, dh, 0.25), mat(0x1f2730), dX, dh / 2, Double(i) * Wd * 0.8 / 6)) }
            obsAdd(X(u), Z(z), L / 2 + 1, Wd / 2 + 1); S.add(g)
        }
        for z in [275.0, 365, 455] { hangar(70, 80, 6, 14, 235, z + SH) }
        if rw.tp == "incheon" {
            let Q = mat(0x585f68), FW = mat(0xe8ecef), FR = mat(0xc81e1e)
            box(24, 0.14, 845, Q, 290, 0.07, -1618); box(80, 0.14, 420, Q, 160, 0.07, -1830); box(150, 0.14, 420, Q, 370, 0.07, -1830)
            for k in 0..<5 { let z = -1640 - Double(k) * 95; hangar(70, 80, 6, 14, 235, z); hangar(70, 80, 6, 14, 341, z) }
            for k in 0..<4 {
                let z = -1700 - Double(k) * 100; obsAdd(X(400), Z(z), 13, 21); box(24, 8, 40, FW, 400, 4, z); box(25, 1.2, 41, FR, 400, 8.4, z)
                for i in 0..<3 { box(0.4, 5.5, 8, mat(0xb91c1c), 387.8, 2.75, z - 12 + Double(i) * 12) }
            }
            for k in 0..<3 {
                let kd = Double(k)
                obsAdd(X(490), Z(-1730 - kd * 150), 31, 71); box(60, 13, 140, mat(0xc3c9d0), 490, 6.5, -1730 - kd * 150); box(61, 1, 141, accent, 490, 13.2, -1730 - kd * 150)
                for i in 0..<6 { box(0.4, 5, 5.5, doorM, 459.8, 2.5, -1790 - kd * 150 + Double(i) * 20) }
            }
            for u in [530.0, 555] { for z in [-1990.0, -1960, -1930] { let t = mesh(CylinderGeometry(9, 9, 12, 20), mat(0xe9ecef, ["metalness": 0.2, "roughness": 0.5]), X(u), el + 6, Z(z)); t.castShadow = true; t.receiveShadow = true; S.add(t) } }
        } else {
            for z in [545.0, 635] { hangar(70, 80, 6, 14, 235, z + SH); box(78, 0.14, 100, mat(0x585f68), 161, 0.07, z + SH) }
        }
        // 화물/정비 창고 + 하역구
        box(60, 13, 140, mat(0xc3c9d0), 368, 6.5, 410 + SH); box(61, 1, 141, accent, 368, 13.2, 410 + SH); obsAdd(X(368), Z(410 + SH), 31, 71)
        for i in 0..<6 { box(0.4, 5, 5.5, doorM, 337.8, 2.5, 360 + Double(i) * 20 + SH) }
        // 정비동 추가 (일반 공항)
        if rw.tp != "incheon" {
            for zz in [530.0, 600] {
                box(50, 12, 40, mat(0xc3c9d0), 368, 6, zz + SH); box(51, 1, 41, accent, 368, 12.2, zz + SH); obsAdd(X(368), Z(zz + SH), 26, 21)
                for i in 0..<3 { box(0.4, 5, 8, doorM, 342.8, 2.5, zz - 12 + Double(i) * 12 + SH) }
            }
        }
        // 소방서 + 소방차
        obsAdd(X(470), Z(250 + SH), 13, 21); box(24, 8, 40, mat(0xe8ecef), 470, 4, 250 + SH); box(25, 1.2, 41, mat(0xc81e1e), 470, 8.4, 250 + SH)
        for i in 0..<3 { box(0.4, 5.5, 8, mat(0xb91c1c), 457.8, 2.75, 238 + Double(i) * 12 + SH) }
        // 연료 저장소
        box(56, 0.2, 56, mat(0x7a7f85), 507.5, 0.1, 575 + SH)
        for u in [495.0, 520] {
            for z in [560.0, 590] {
                let t = mesh(CylinderGeometry(9, 9, 12, 20), mat(0xe9ecef, ["metalness": 0.2, "roughness": 0.5]), X(u), el + 6, Z(z + SH)); t.castShadow = true; t.receiveShadow = true
                S.add(t, mesh(ConeGeometry(9.2, 1.6, 20), mat(0xc3c9d0), X(u), el + 12.8, Z(z + SH)))
            }
        }
        // 외곽 울타리 (활주로 진입축은 열어 둠)
        do {
            func seg(_ u0: Double, _ z0: Double, _ u1: Double, _ z1: Double) {
                let x0 = X(u0), x1 = X(u1), a = Z(z0), b = Z(z1), L = hypot(x1 - x0, b - a), ft = fenceTex.clone(); ft.needsUpdate = true; ft.repeatV.set(L / 1.6, 1.5)
                let m = MeshStandardMaterial(["map": ft, "alphaTest": 0.4, "side": DoubleSide, "roughness": 0.6, "metalness": 0.4]), pl = mesh(PlaneGeometry(L, 2.4), m, (x0 + x1) / 2, el + 1.3, (a + b) / 2)
                pl.rotation.y = -atan2(b - a, x1 - x0); S.add(pl)
                let n = Swift.max(2, Int(jsRound(L / 15))), im = InstancedMesh(CylinderGeometry(0.07, 0.07, 2.8, 5), mat(0x8d97a2), n + 1)
                for i in 0...n { D.rotation.set(0, 0, 0); D.scale.set(1, 1, 1); D.position.set(x0 + (x1 - x0) * Double(i) / Double(n), el + 1.4, a + (b - a) * Double(i) / Double(n)); D.updateMatrix(); im.setMatrixAt(i, D.matrix) }
                im.frustumCulled = false; S.add(im)
            }
            do {
                let FE = 715 + rw.xr, FZv: Double = rw.tz != nil ? rw.tz! + 110 : 1860
                seg(-112, -FZv, -112, FZv); seg(FE, -FZv, FE, FZv)
                for z in [-FZv, FZv] { seg(60, z, FE, z); seg(-112, z, -60, z) }
            }
        }
        // 계류장 지상 차량
        var L: [String: [[Double]]] = [:]
        for k in LKEYS { L[k] = [] }
        func put(_ t: String, _ u: Double, _ z: Double, _ yaw: Double) {
            if !pkOk(X(u), Z(z), 4, 7) { return }
            L[t]!.append([X(u), Z(z), yaw]); if u >= 395 { STN.push(t, StnPt(x: X(u), z: Z(z))) }
        }
        let GG = rw.gz
        var k = -1
        while k < GG.count {
            let zc = (k < 0 ? GG[0] - 95 : GG[k]) + 47.5, fl: Double = k % 2 != 0 ? Double.pi : 0
            put("train", 401, zc + (fl != 0 ? 14 : -14), fl)
            let ty = ["fuel", "cater", "gpu"][((k + 2) % 3 + 3) % 3]; put(ty, 414, zc + (k % 2 != 0 ? -9 : 9), k % 2 != 0 ? 0 : Double.pi); if ty == "gpu" { put("gpu", 414, zc + (k % 2 != 0 ? 9 : -9), 0) }
            put("train", 240, zc + (fl != 0 ? -14 : 14), fl != 0 ? 0 : Double.pi); put("gpu", 250, zc - 8, Double.pi / 2); put(k % 2 != 0 ? "fuel" : "cater", 258, zc + 3, 0)
            k += 1
        }
        do {
            let tr = L["train"]!.filter { abs(($0[0] - rw.x) * ts - 401) < 2 }
            if !tr.isEmpty {
                let cx = tr.reduce(0.0) { $0 + $1[0] } / Double(tr.count), cz = tr.reduce(0.0) { $0 + $1[1] } / Double(tr.count); STN.depot.append(StnPt(x: cx, z: cz))
                do {
                    let zs = tr.map { $0[1] }, z0 = zs.min()! - 60, z1 = zs.max()! + 60, rx = rw.x + ts * 408
                    STN.rd.append(StnRd(x: rx, z0: z0, z1: z1)); S.add(mesh(BoxGeometry(6, 0.12, z1 - z0), mat(0x2a2d31), rx, el + 0.06, (z0 + z1) / 2), mesh(BoxGeometry(0.3, 0.13, z1 - z0), mat(0xf5d90a), rx, el + 0.07, (z0 + z1) / 2))
                }
                S.add(mesh(BoxGeometry(10, 0.16, 22), mat(0x585f68), cx, el + 0.08, cz))
                let cv = Canvas2D(256, 64); let g2 = cv.getContext("2d")
                g2.fillStyle = "rgba(8,15,22,.8)"; g2.fillRect(0, 0, 256, 64); g2.strokeStyle = "#f59e0b"; g2.lineWidth = 4; g2.strokeRect(2, 2, 252, 60); g2.fillStyle = "#f59e0b"; g2.font = "bold 24px sans-serif"; g2.textAlign = "center"; g2.fillText("수하물 집하장", 128, 42)
                let sp = fzSprite(cv); sp.scale.set(44, 11, 1); sp.position.set(cx, el + 16, cz); S.add(sp)
            }
        }
        for i in 0..<3 { put("fire", 449, 238 + Double(i) * 12 + SH, ts * Double.pi / 2) }
        for i in 0..<4 { put(i % 2 != 0 ? "cater" : "fuel", 331, 370 + Double(i) * 30 + SH, Double.pi / 2 * ts) }
        for i in 0..<4 { STN.maint.append(StnPt(x: X(316), z: Z(370 + Double(i) * 30 + SH))) }
        do {
            let cv = Canvas2D(256, 64); let g2 = cv.getContext("2d")
            g2.fillStyle = "rgba(8,15,22,.8)"; g2.fillRect(0, 0, 256, 64); g2.strokeStyle = "#38bdf8"; g2.lineWidth = 4; g2.strokeRect(2, 2, 252, 60); g2.fillStyle = "#38bdf8"; g2.font = "bold 26px sans-serif"; g2.textAlign = "center"; g2.fillText("정비 센터", 128, 42)
            let sp = fzSprite(cv); sp.scale.set(44, 11, 1); sp.position.set(X(331), el + 22, Z(415 + SH)); S.add(sp)
        }
        if rw.tp == "incheon" {
            for s0 in rw.seg {
                for t in LKEYS {
                    L[t] = L[t]!.filter { q in
                        let u = (q[0] - rw.x) * ts
                        return !(u > 318 && u < 470 && [-1.0, 1.0].contains(where: { g in abs(q[1] - Z(s0[0] + g * (s0[1] / 2 + 20))) < 30 }))
                    }
                }
            }
        }
        for t in LKEYS {
            let a = L[t]!; if a.isEmpty { continue }
            let im = InstancedMesh(GEO[t]!, VM, a.count)
            for (i, q) in a.enumerated() { D.rotation.set(0, q[2], 0); D.scale.set(1, 1, 1); D.position.set(q[0], el + 0.13, q[1]); D.updateMatrix(); im.setMatrixAt(i, D.matrix) }
            im.frustumCulled = false; im.castShadow = true; S.add(im)
        }
    }

    // ===== ALPHA 중앙부 채우기: 연료 구역 · 연료 저장소 · 격납고 단지 · 화물창고 · 소방서 · 지상 차량 =====
    do {
        let rw = RW[0], ts = rw.ts, el = rw.el, Cx = rw.x + ts * 600
        func W(_ d: Double) -> Double { return Cx + d }
        func Z(_ z: Double) -> Double { return rw.z + z }
        let acc = mat(0x2563eb), pad = mat(0x585f68), roadM2 = mat(0x303338, ["roughness": 0.95])
        @discardableResult func box(_ w: Double, _ h: Double, _ d: Double, _ m: Material, _ dd: Double, _ y: Double, _ z: Double) -> Mesh {
            let o = mesh(BoxGeometry(w, h, d), m, W(dd), el + y, Z(z)); o.castShadow = true; o.receiveShadow = true; S.add(o); return o
        }
        func hang(_ dd: Double, _ z: Double, _ sd: Double) {
            let L = 70.0, Wd = 80.0, wH = 6.0, rs = 14.0, g = Group(); g.position.set(W(dd), el, Z(z))
            let ar = CylinderGeometry(Wd / 2, Wd / 2, L, 24, 1, false, 0, Double.pi); ar.rotateZ(Double.pi / 2); let rf = mesh(ar, metalM, 0, wH, 0); rf.scale.y = rs / (Wd / 2); rf.castShadow = true; rf.receiveShadow = true
            let wl = mesh(BoxGeometry(L, wH, Wd), wallM, 0, wH / 2, 0); wl.castShadow = true; wl.receiveShadow = true; let dh = wH + rs * 0.55, dX = sd * (L / 2 + 0.1)
            g.add(wl, rf, mesh(BoxGeometry(L + 0.4, 1.2, Wd + 0.4), acc, 0, wH - 0.8, 0), mesh(BoxGeometry(0.5, dh, Wd * 0.8), doorM, dX, dh / 2, 0))
            for i in -3...3 { g.add(mesh(BoxGeometry(0.6, dh, 0.25), mat(0x1f2730), dX, dh / 2, Double(i) * Wd * 0.8 / 6)) }
            obsAdd(W(dd), Z(z), L / 2 + 1, Wd / 2 + 1); S.add(g)
        }
        var VL: [String: [[Double]]] = [:]
        for k in LKEYS { VL[k] = [] }
        func put(_ t: String, _ dd: Double, _ z: Double, _ yaw: Double) {
            if !pkOk(W(dd), Z(z), 4, 7) { return }
            VL[t]!.append([W(dd), Z(z), yaw]); STN.push(t, StnPt(x: W(dd), z: Z(z)))
        }
        func lab(_ t: String, _ c: String, _ w: Double, _ h: Double, _ x: Double, _ y: Double, _ z: Double) {
            let cv = Canvas2D(256, 64); let g = cv.getContext("2d")
            g.fillStyle = "rgba(8,15,22,.8)"; g.fillRect(0, 0, 256, 64); g.strokeStyle = c; g.lineWidth = 4; g.strokeRect(2, 2, 252, 60); g.fillStyle = c; g.font = "bold 26px sans-serif"; g.textAlign = "center"; g.fillText(t, 128, 42)
            let sp = fzSprite(cv); sp.scale.set(w, h, 1); sp.position.set(x, y, z); S.add(sp)
        }
        for sg in [-1.0, 1.0] {
            // 서비스 도로(중앙축)
            box(14, 0.12, 1060, roadM2, 0, 0.06, sg * 1115)
            // 소방서 + 소방차 3대
            obsAdd(W(0), Z(sg * 650), 16, 21); box(30, 8, 40, mat(0xe8ecef), 0, 4, sg * 650); box(31, 1.2, 41, mat(0xc81e1e), 0, 8.4, sg * 650); for i in 0..<3 { box(8, 5.5, 0.4, mat(0xb91c1c), -10 + Double(i) * 10, 2.75, sg * (650 - 20.3)) }
            for i in 0..<3 { put("fire", -10 + Double(i) * 10, sg * 616, 0) }
            // 연료 저장소: 대형 탱크 6기 + 방유제 패드
            box(120, 0.14, 100, mat(0x7a7f85), -75, 0.07, sg * 735)
            for dd in [-105.0, -75, -45] {
                for z in [710.0, 760] {
                    let t = mesh(CylinderGeometry(9, 9, 12, 20), mat(0xe9ecef, ["metalness": 0.2, "roughness": 0.5]), W(dd), el + 6, Z(sg * z)); t.castShadow = true; t.receiveShadow = true
                    S.add(t, mesh(ConeGeometry(9.2, 1.6, 20), mat(0xc3c9d0), W(dd), el + 12.8, Z(sg * z)))
                }
            }
            lab("연료 저장소", "#fb923c", 44, 11, W(-75), el + 24, Z(sg * 735))
            // 화물/정비 창고
            obsAdd(W(75), Z(sg * 735), 56, 31); box(110, 13, 60, mat(0xc3c9d0), 75, 6.5, sg * 735); box(111, 1, 61, acc, 75, 13.2, sg * 735)
            for i in 0..<7 { box(5.5, 5, 0.4, doorM, 30 + Double(i) * 15, 2.5, sg * (735 - 30.3)) }
            STN.depot.append(StnPt(x: W(75), z: Z(sg * (735 - 55)))); lab("수하물 집하장", "#f59e0b", 44, 11, W(75), el + 16, Z(sg * (735 - 55))); box(120, 0.14, 50, pad, 75, 0.07, sg * (735 - 55)); lab("화물 터미널", "#38bdf8", 44, 11, W(75), el + 22, Z(sg * 735))
            // 연료 충전 구역 2개소(유도로 바로 옆): 항공기가 들어와 보급
            for (dd, zz) in [(-108.0, sg * 900), (108.0, sg * 900)] {
                let fx = W(dd), fz = Z(zz); box(34, 0.1, 34, mat(0x6a4a20), dd, 0.19, zz)
                let bcn = Mesh(CylinderGeometry(6, 6, 45, 20, 1, true), MeshBasicMaterial(["color": 0xfb923c, "transparent": true, "opacity": 0.24, "side": DoubleSide, "depthWrite": false])); bcn.position.set(fx, el + 22, fz); S.add(bcn)
                lab("연료 구역", "#fb923c", 44, 11, fx, el + 53, fz)
                let tk = mesh(CylinderGeometry(1.6, 1.6, 7, 12), mat(0xf1f5f9), fx + (dd < 0 ? -9 : 9), el + 2.9, fz); tk.rotation.x = Double.pi / 2; S.add(tk, mesh(BoxGeometry(3, 2.4, 3), mat(0xef4444), fx + (dd < 0 ? -9 : 9), el + 1.7, fz + 5.5))
                for y in [6.0, 26, 46] { GLP.append(contentsOf: [fx, el + y, fz, 0.98, 0.57, 0.24, 36]) }
                FZ.append(FZItem(x: fx, z: fz, r: 17, i: 0))
            }
            // 격납고 단지: 중앙축 양옆 5동씩, 문은 유도로(±150) 쪽
            for k in 0..<5 {
                let kd = Double(k), z = sg * (1070 + kd * 95)
                for sd in [-1.0, 1.0] { hang(sd * 75, z, sd); box(34, 0.14, 90, pad, sd * 121, 0.07, z) }
                put("gpu", -122, z + 10, Double.pi / 2); put("fuel", 122, z - 12, 0); put(k % 2 != 0 ? "cater" : "train", -122, z - 14, 0)
            }
            box(90, 0.14, 40, pad, 0, 0.07, sg * 1550); box(50, 13, 40, mat(0xc3c9d0), 0, 6.5, sg * 1560); box(51, 1, 41, acc, 0, 13.2, sg * 1560); lab("정비동", "#38bdf8", 44, 11, W(0), el + 22, Z(sg * 1560)); obsAdd(W(0), Z(sg * 1560), 26, 21)
            // 정비동 추가: 1560열 좌우 + 1625열 3동 (서비스 도로 끝)
            for (dd, zz) in [(-90.0, 1560.0), (90, 1560), (-90, 1625), (0, 1625), (90, 1625)] {
                let z = sg * zz
                box(50, 13, 40, mat(0xc3c9d0), dd, 6.5, z); box(51, 1, 41, acc, dd, 13.2, z); obsAdd(W(dd), Z(z), 26, 21); box(60, 0.14, 28, pad, dd, 0.07, z - sg * 34); lab("정비동", "#38bdf8", 34, 8, W(dd), el + 20, Z(z))
                for i in 0..<3 { box(10, 5, 0.4, doorM, dd - 12 + Double(i) * 12, 2.5, z - sg * 20.3) }
            }
        }
        for t in LKEYS {
            let a = VL[t]!; if a.isEmpty { continue }
            let im = InstancedMesh(GEO[t]!, VM, a.count)
            for (i, q) in a.enumerated() { D.rotation.set(0, q[2], 0); D.scale.set(1, 1, 1); D.position.set(q[0], el + 0.13, q[1]); D.updateMatrix(); im.setMatrixAt(i, D.matrix) }
            im.frustumCulled = false; im.castShadow = true; S.add(im)
        }
    }
}

// ===== 탑승교(제트브리지): 로툰다 + 3단 신축 터널 + 회전 캡 + 캐노피 + 바퀴 지지대. 기체 좌표계(코=-z, 좌현=-x) =====
func makeBridge(_ gx: Double, _ el: Double, _ gz: Double, _ yaw: Double) -> BridgeGroup {
    if BM == nil { BM = BridgeMats() }
    let bmm = BM!
    let G = BridgeGroup(); G.position.set(gx, el, gz); G.rotation.y = yaw
    @discardableResult func bx(_ w: Double, _ h: Double, _ d: Double, _ m: Material, _ x: Double, _ y: Double, _ z: Double, _ p: Object3D? = nil) -> Mesh {
        let o = mesh(BoxGeometry(w, h, d), m, x, y, z); o.castShadow = true; o.receiveShadow = true; (p ?? G).add(o); return o
    }
    @discardableResult func cy(_ r: Double, _ h: Double, _ m: Material, _ x: Double, _ y: Double, _ z: Double, _ p: Object3D? = nil) -> Mesh {
        let o = mesh(CylinderGeometry(r, r, h, 24), m, x, y, z); o.castShadow = true; o.receiveShadow = true; (p ?? G).add(o); return o
    }
    let dx = BR_C[0] - BR_R[0], dz = BR_C[1] - BR_R[1], L1 = hypot(dx, dz), th = atan2(dx, dz)
    // 로툰다(터미널 접속부) + 기둥
    cy(3.1, 3.6, bmm.body, BR_R[0], BR_YR + 1.4, BR_R[1]); cy(3.14, 0.35, bmm.blue, BR_R[0], BR_YR + 0.9, BR_R[1]); cy(0.6, BR_YR - 0.4, bmm.grey, BR_R[0], (BR_YR - 0.4) / 2, BR_R[1])
    let Y = Group(); Y.position.set(BR_R[0], 0, BR_R[1]); Y.rotation.y = th; G.add(Y)
    let Pt = Group(); Pt.position.set(0, BR_YR, 0); Pt.rotation.x = atan((BR_YR - BR_YD) / L1); Y.add(Pt)
    // 3단 신축 터널
    var secs: [(g: Group, gl: Mesh)] = []
    for wh in [[3.4, 3.0], [3.1, 2.8], [2.8, 2.6]] {
        let w = wh[0], h = wh[1]
        let g = Group(); Pt.add(g); bx(w, h, 1, bmm.body, 0, h / 2, 0, g); bx(w + 0.04, 0.22, 1, bmm.blue, 0, h * 0.3, 0, g); let gl = bx(w + 0.06, 0.8, 1, bmm.glass, 0, h * 0.68, 0, g); bx(w - 0.2, 0.12, 1, bmm.dark, 0, 0.06, 0, g)
        secs.append((g: g, gl: gl))
    }
    // 바퀴 달린 지지대
    let col = Group(); Y.add(col)
    var legs: [Mesh] = []
    for x in [-1.15, 1.15] {
        let l = bx(0.35, 1, 0.35, bmm.grey, x, 0.5, 0, col)
        let cg = CylinderGeometry(0.45, 0.45, 0.35, 16); cg.rotateZ(Double.pi / 2)
        let w = mesh(cg, bmm.tire, x, 0.45, 0); col.add(w); legs.append(l)
    }
    let beam = bx(2.9, 0.3, 0.5, bmm.grey, 0, 1, 0, col)
    // 회전 캡 + 캐노피
    let cab = Group(); Y.add(cab); cy(1.65, 3.1, bmm.body, 0, 1.55, 0, cab); bx(3.0, 3.1, 2.8, bmm.body, 0, 1.55, 1.4, cab); bx(3.04, 0.8, 1.6, bmm.glass, 0, 2.1, 1.5, cab); bx(3.02, 0.14, 2.8, bmm.yel, 0, 0.1, 1.4, cab); let hood = Group(); cab.add(hood)
    G.u = BridgeU(secs: secs, Y: Y, Pt: Pt, col: col, legs: legs, beam: beam, cab: cab, hood: hood, L1: L1, s: -1)
    bridgeSet(G, 0); return G
}
/* 탑승교 끝(후드): 뒤쪽은 캐빈 단면, 앞쪽은 동체 원통 곡면을 따라 굽어 붙는 주름관 + 고무 가스켓 */
func bridgeHood(_ u: BridgeU, _ gp: GateProfile) {
    let H = u.hood
    while let c = H.children.last { H.children.removeLast(); (c as? Mesh)?.geometry.dispose() }
    let sc = gp.sc != 0 ? gp.sc : 1.8, D = -gp.cx, Y0 = 1.05 * sc / 1.8, Rf = 1.28 * sc + 0.02
    func zf(_ y: Double) -> Double { let d = y - Y0; return D - (Swift.max(0.05, Rf * Rf - d * d)).squareRoot() }
    let N = 56, K = 8
    func sgn(_ v: Double) -> Double { return v > 0 ? 1 : (v < 0 ? -1 : 0) }
    func se(_ t: Double, _ n: Double) -> (Double, Double) { let c = cos(t), q = sin(t); return (sgn(c) * pow(abs(c), 2 / n), sgn(q) * pow(abs(q), 2 / n)) }
    let B = (a: 1.5, b: 1.55, yc: 1.55, n: 10.0), F = (a: 1.1, b: 1.15, yc: 1.15, n: 5.0)
    var V: [Double] = [], ix: [Int] = [], front: [Vector3] = [], hvX: [Double] = [], hvY: [Double] = [], hvZ: [Double] = [], hvC: [Double] = []
    for k in 0...K {
        let f = Double(k) / Double(K), e = f * f * (3 - 2 * f)
        for i in 0..<N {
            let t = Double(i) / Double(N) * Double.pi * 2
            let (bx_, by_) = se(t, B.n), (fx, fy) = se(t, F.n)
            let xb = bx_ * B.a, yb = B.yc + by_ * B.b, xf = fx * F.a, yf = F.yc + fy * F.b, zF = zf(yf)
            let x = xb + (xf - xb) * e, y = yb + (yf - yb) * e, z = 2.8 + (zF - 2.8) * f
            let yc = B.yc + (F.yc - B.yc) * e
            if i == 0 { hvC.append(yc) }
            V.append(contentsOf: [x, y, z])
            if k == K { front.append(Vector3(xf, yf, zF - 0.08)); hvX.append(xf); hvY.append(yf); hvZ.append(zF - 0.08) }
        }
    }
    for k in 0..<K { for i in 0..<N { let a = k * N + i, b = k * N + (i + 1) % N, c = a + N, d = b + N; ix.append(contentsOf: [a, b, c, b, d, c]) } }
    let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(V, 3)); g.setIndex(ix); g.computeVertexNormals()
    let bm = Mesh(g, MeshStandardMaterial(["color": 0x2b3036, "roughness": 0.9, "side": DoubleSide])); bm.castShadow = true; H.add(bm)
    let tg = Mesh(TubeGeometry(CatmullRomCurve3(front, true), N * 2, 0.15, 8, true), rubM()); H.add(tg)
    u.hv = BridgeHV(g: g, tg: tg, N: N, K: K, xf: hvX, yf: hvY, zN: hvZ, V0: V.map { Float($0) }, yc: hvC, zFlat: (hvZ.max() ?? 0) + 0.4)
    bridgeHoodApply(u, 0)
}
var _rub: MeshStandardMaterial? = nil
func rubM() -> MeshStandardMaterial {
    if let r = _rub { return r }
    _rub = MeshStandardMaterial(["color": 0x0f1113, "roughness": 0.96, "metalness": 0]); return _rub!
}
// 고무 패킹: 접근 중에는 살짝 접혀 있다가, 기체에 닿을 때 동체 곡면/각도에 맞춰 늘어나 밀착
func bridgeHoodApply(_ u: BridgeU, _ e: Double) {
    let hv = u.hv!, N = hv.N, K = hv.K, pos = hv.g.attributes["position"]!, V0 = hv.V0, amp = 0.075 * sin(Double.pi * e)
    var zf: [Double] = []
    // 접근 중에는 평평한 끝면 + 촘촘히 접힌 주름관, 기체에 닿으면 천천히 펴지며 동체 곡면/문에 밀착
    for i in 0..<N {
        let zh: Double = (hv.hit != nil && hv.hit![i] != nil) ? hv.hit![i]! : hv.zN[i]
        zf.append(hv.zFlat + (zh - hv.zFlat) * e)
    }
    for k in 0...K {
        let f = Double(k) / Double(K), pl: Double = (k > 0 && k < K) ? 1 + (k % 2 != 0 ? amp : 0) : 1, yc = hv.yc[k]
        for i in 0..<N {
            let o = (k * N + i) * 3
            pos.setXYZ(k * N + i, Double(V0[o]) * pl, yc + (Double(V0[o + 1]) - yc) * pl, k != 0 ? 2.8 + (zf[i] - 2.8) * f : Double(V0[o + 2]))
        }
    }
    pos.needsUpdate = true; hv.g.computeVertexNormals(); hv.g.computeBoundingSphere()
    var pts: [Vector3] = []
    for (i, z) in zf.enumerated() { pts.append(Vector3(hv.xf[i], hv.yf[i], z - 0.02)) }
    hv.tg.geometry.dispose(); hv.tg.geometry = TubeGeometry(CatmullRomCurve3(pts, true), N * 2, 0.15, 8, true)
}
func bridgeFit(_ u: BridgeU, _ s: Double) {
    guard let hv = u.hv else { return }
    hv.tgt = s >= 0.999 ? 1 : 0
    if hv.tgt != 0 && hv.hit == nil {
        let H = u.hood; H.updateWorldMatrix(true, true); fus.updateWorldMatrix(true, true)
        let rc: Raycaster
        if let r = hv.rc { rc = r } else { rc = Raycaster(); hv.rc = rc }
        let dir = V3(0, 0, -1).transformDirection(H.matrixWorld); rc.far = 8; rc.camera = C
        var hit: [Double?] = []
        for i in 0..<hv.N {
            let o = H.localToWorld(V3(hv.xf[i], hv.yf[i], hv.zN[i] + 3)); rc.set(o, dir)
            let h = rc.intersectObject(fus, true).first(where: { ($0.object is Mesh) && $0.object.visible })
            hit.append(h != nil ? H.worldToLocal(h!.point.clone()).z + 0.02 : nil)
        }
        hv.hit = hit
    }
}
func hoodTick(_ dt: Double) {
    for g in GS {
        guard let u = g.br.u, let hv = u.hv else { continue }
        let d = hv.tgt - hv.t; if abs(d) < 1e-4 { continue }
        hv.t += (d > 0 ? 1.0 : -1.0) * Swift.min(abs(d), dt * (d > 0 ? 0.2 : 0.5)); let x = hv.t
        if hv.tgt == 0 && hv.t <= 0 { hv.hit = nil }
        bridgeHoodApply(u, x * x * (3 - 2 * x))
    }
}
func bridgeSet(_ br: BridgeGroup, _ s: Double) {
    let u = br.u!, gp = gpf()
    if u.s == s && u.pk == gp.pk { return }
    u.s = s; u.pk = gp.pk
    if u.hk != gp.pk { u.hk = gp.pk; bridgeHood(u, gp) }
    let bdx = gp.cx - BR_R[0], bdz = gp.cz - BR_R[1], bth = atan2(bdx, bdz); u.L1 = hypot(bdx, bdz); u.Y.rotation.y = bth; u.Pt.rotation.x = atan((BR_YR - gp.yd) / u.L1)
    func sm(_ x: Double) -> Double { return x * x * (3 - 2 * x) }
    let ex = sm(cl(s / 0.75, 0, 1)), sw = sm(cl((s - 0.3) / 0.7, 0, 1)), Lt = 12 + (u.L1 - 12) * ex, fl = BR_YR - (BR_YR - gp.yd) * Lt / u.L1
    let e2 = 9 + (Lt - 9) * 0.5, R: [[Double]] = [[0, 9], [3, e2], [e2 - 6, Lt]]
    for (k, q) in u.secs.enumerated() {
        let a = R[k][0], b = R[k][1], n = b - a
        q.g.scale.z = n; q.g.position.z = (a + b) / 2; q.gl.scale.z = Swift.max(0.05, (n - 0.8) / n)
    }
    u.col.position.set(0, 0, Lt - 1); let h = Swift.max(0.3, fl - 0.2)
    for l in u.legs { l.scale.y = h; l.position.y = h / 2 }
    u.beam.position.y = h - 0.1
    u.cab.position.set(0, fl, Lt); u.cab.rotation.y = sw * (Double.pi / 2 - bth); bridgeFit(u, s)
}

// ===== 터그 격납고: 기체 우측 앞(터미널 쪽)에 위치, 기체 쪽 벽에 셔터 문. 기체 좌표계(코=-z, 우현=+x) =====
func makeGarage(_ gx: Double, _ el: Double, _ gz: Double, _ yaw: Double) -> GarageGroup {
    let G = GarageGroup(); G.position.set(gx, el, gz); G.rotation.y = yaw
    let wl = mat(0xcbd2d9, ["roughness": 0.8]), rf = mat(0x5f6a75, ["roughness": 0.7, "metalness": 0.2]), fl = mat(0x2a2f35, ["roughness": 0.95])
    @discardableResult func bx(_ w: Double, _ h: Double, _ d: Double, _ m: Material, _ x: Double, _ y: Double, _ z: Double) -> Mesh {
        let o = mesh(BoxGeometry(w, h, d), m, x, y, z); o.castShadow = true; o.receiveShadow = true; G.add(o); return o
    }
    bx(0.4, 5.5, 10, wl, 53.3, 2.75, -43); bx(12, 5.5, 0.4, wl, 47.5, 2.75, -47.8); bx(12, 5.5, 0.4, wl, 47.5, 2.75, -38.2)
    bx(0.4, 5.5, 2.5, wl, 41.7, 2.75, -46.75); bx(0.4, 5.5, 2.5, wl, 41.7, 2.75, -39.25); bx(0.4, 1.1, 5, wl, 41.7, 4.95, -43)
    bx(13, 0.45, 11.2, rf, 47.5, 5.75, -43); bx(11.6, 0.08, 9.6, fl, 47.5, 0.05, -43); bx(0.1, 0.25, 5.1, BM!.yel, 41.45, 4.55, -43)
    let door = bx(0.25, 4.4, 5, BM!.grey, 41.5, 2.2, -43); G.u = door; return G
}
func pbPath(_ g: Gate, _ s0: Double) -> [Double] {
    var s = s0
    let S1 = g.cu - 290 - PR, A = PR * Double.pi / 2, sz = g.sz
    if s <= S1 { return [g.cu - s, g.zl, -1, 0] }
    s -= S1
    if s <= A { let f = s / PR; return [g.cu - S1 - PR * sin(f), g.zl - sz * PR + sz * PR * cos(f), -cos(f), -sz * sin(f)] }
    s -= A
    return [290, g.zl - sz * PR - sz * s, 0, -sz]
}
func wrapA(_ a: Double) -> Double { return atan2(sin(a), cos(a)) }
func tugSteer(_ tx: Double, _ tz: Double, _ dt: Double, _ rate: Double) {
    let want = atan2(-tx, -tz), cur = TUGO.rotation.y
    TUGO.rotation.y = cur + Swift.max(-rate * dt, Swift.min(rate * dt, wrapA(want - cur)))
}
// 기종 프로필: 모델 z는 s*l, x/y는 s 배. 앞바퀴(모델 z=-7.2)가 항상 정지선에 서고, 도어는 앞바퀴 바로 뒤
struct GateProfile { var pk: String; var sc: Double; var k: Double; var ng: Double; var dl: Double; var yd: Double; var cx: Double; var cz: Double; var tc: Double; var pf: Double }
var _gp: GateProfile? = nil
var _gk = ""
let _ngw = V3()
func gpf() -> GateProfile {
    let T: ACTItem? = (ACI >> 1) >= 0 && (ACI >> 1) < ACT.count ? ACT[ACI >> 1] : nil
    let ts = T?.s ?? 1.8, tl = T?.l ?? 1
    let flv: Double = (T?.spec?["fl"] != nil && T!.spec!["fl"]! != 0) ? T!.spec!["fl"]! : 1
    let key = jsNumberString(ts) + "/" + jsNumberString(tl) + "/" + jsNumberString(flv)
    if _gk == key { return _gp! }
    _gk = key
    let k = ts * tl * flv, ng = 7.2 * k
    _gp = GateProfile(pk: key, sc: ts, k: k, ng: ng, dl: NG - ng, yd: 3.35 * ts / 1.8, cx: -(3.35 + 1.25 * ts), cz: -(NG - 0.26 * k), tc: Swift.max(0.85, Swift.min(1.2, ts / 1.8)), pf: Swift.max(0.8, Swift.min(1.2, 1.8 / ts)))
    return _gp!
}
func pxT(_ n: Double) -> Double { return Swift.max(3.5, 7 * n / 143) }
func bez(_ o: V3, _ A: V3, _ C: V3, _ B: V3, _ t: Double) {
    let a = (1 - t) * (1 - t), b = 2 * (1 - t) * t, c = t * t
    o.set(a * A.x + b * C.x + c * B.x, 0, a * A.z + b * C.z + c * B.z)
}
func tgGate() -> Gate? {
    guard let st = st, !CFG.free else { return nil }
    if st.tg == nil || st.tg!.i != st.tgt {
        let L = GS.filter { $0.i == st.tgt }
        st.tg = L[st.tgt == CFG.dst ? Int(toInt32(CFG.dgate)) % L.count : Int(floor(random() * Double(L.count)))]
    }
    return st.tg
}
func svcLeaving(_ q: SvcQ) -> Bool { return q.ph < 0 || (q.ph == 2 && !q.re) }
final class PBState {
    var ph = 0, t = 0.0, d = 0.0
    var g: Gate
    var S0: V3? = nil, C: V3? = nil, P0: V3? = nil, n: V3? = nil, R: V3? = nil
    var wm = false
    init(g: Gate, d: Double) { self.g = g; self.d = d }
}
final class TugReturn {
    var g: Gate, A: V3, C: V3, B: V3
    var D: Double, t = 0.0, ph = 0, open = 0.0
    init(g: Gate, A: V3, C: V3, B: V3, D: Double) { self.g = g; self.A = A; self.C = C; self.B = B; self.D = D }
}
var pbReqHook: () -> Void = { pbReqBase() }
func pbReq() { pbReqHook() }
func pbReqBase() {
    guard let st = st, !st.dead, !st.air, st.pb == nil else { return }
    if CLN.ph >= 0 && CLN.ph != 4 { toast(CLN.ph == 5 ? "청소 차량이 연결돼 있어요 — \"모든 연결 해제\" 후 푸시백하세요" : "청소팀이 작업 중이에요 — 끝날 때까지 기다려요", "w"); return }
    if let sx = SVX, !(svcLeaving(sx.cat) && svcLeaving(sx.bag)) { toast("케이터링·수하물 차량이 작업·연결 중이에요 — \"모든 연결 해제\"를 먼저 누르세요", "w"); return }
    if (FO != nil && FO!.ph != 3 && FO!.ph != 4) || (GPS.ph >= 0 && GPS.ph < 3) { toast("연료차·GPU가 연결돼 있어요 — \"모든 연결 해제\"를 먼저 누르세요", "w"); return }
    RT2 = nil
    guard let gate = st.gate else { toast("게이트 정지선 안에 서야 터그를 부를 수 있어요", "w"); return }
    if st.bd > 0 { toast("승객 탑승/하차가 끝날 때까지 기다려요", "w"); return }
    if chRemoving() { return }
    st.pb = PBState(g: gate, d: -(P.position.x - gate.x) * gate.ts); tugOK = 0; TUGO.scale.setScalar(gpf().tc)
    var pf = 0.0
    if !CFG.free && st.pax != 0 { pf = apD(st.dep == nil ? CFG.dep : st.dep!).big ? 350 : 150; MONEY -= pf; LED.svc += pf; sv() }
    toast("터그 트럭 호출 — 푸시백 준비" + (pf != 0 ? " · 서비스료 -$" + toLocale(pf) : ""), "g")
}
var gateTickHook: (Double) -> Void = { dt in gateTickBase(dt) }
func gateTick(_ dt: Double) { gateTickHook(dt) }
func gateTickBase(_ dt: Double) {
    hoodTick(dt)
    guard let st = st else { return }
    let p = P.position, V = st.v, gp = gpf(), dl = gp.dl, ngd: Double = (st.ngd != nil && st.ngd! != 0) ? st.ngd! : gp.ng
    if !st.dead && !st.air && st.pb == nil {
        if st.gate == nil {
            if V.length() < 3.2 {
                for g in GS {
                    if hypot(p.x - (g.x + g.ts * dl), p.z - g.z) < g.r {
                        st.gate = g; toast("게이트 " + g.n + " 접현 · " + (ACT[ACI >> 1 < ACT.count ? ACI >> 1 : 0]).n + " (앞바퀴 정지선 · 탑승교 도어 높이 맞춤)", "g"); break
                    }
                }
            }
        } else {
            let g = st.gate!, k = Swift.min(1, dt * 2.2)
            P.updateMatrixWorld(true); _ = gearG.children[0].getWorldPosition(_ngw)
            do { let ex = g.ox + g.ts * 388 - _ngw.x, ez = g.z - _ngw.z; p.x += ex * k; p.z += ez * k; st.ngd = (_ngw.x - p.x) * g.ts }
            QD.setFromEuler(ED.set(0, g.yaw, 0, .YXZ)); P.quaternion.slerp(QD, k); V.x = 0; V.z = 0
            if st.thr > 0.2 { pbT -= dt; if pbT < 0 { pbT = 4; toast("게이트에 묶여 있어요 — 푸시백(T)이 필요해요", "w") } }
        }
    }
    if let pb = st.pb, !st.dead {
        let g = pb.g, L = XL.set(0, 0, -g.ts), T = TUGO; pb.t += dt; V.x = 0; V.z = 0
        let nose = XF.set(g.ts, 0, 0), H = XB.set(g.x, 0, g.z).addScaledVector(nose, NG + 7.3 * gp.tc)
        if pb.ph == 0 { // 곡선 접근: 옆 대기구역 → 노즈 앞, 도착 시 기체를 정면으로 바라봄
            let D = 9.0, a = Swift.min(1, pb.t / D), e = a * a * (3 - 2 * a)
            if pb.S0 == nil { let o = XA.set(g.x, 0, g.z); pb.S0 = o.clone().addScaledVector(nose, 43).addScaledVector(L, -44); pb.C = o.clone().addScaledVector(nose, 43) }
            T.visible = true; bez(XA, pb.S0!, pb.C!, H, e); T.position.copy(XA)
            let t1 = Swift.min(0.999, e), dx = 2 * (1 - t1) * (pb.C!.x - pb.S0!.x) + 2 * t1 * (H.x - pb.C!.x), dz = 2 * (1 - t1) * (pb.C!.z - pb.S0!.z) + 2 * t1 * (H.z - pb.C!.z)
            if tugOK == 0 { T.rotation.y = atan2(-dx, -dz); tugOK = 1 } else { tugSteer(dx, dz, dt, 3) }
            if a >= 1 { pb.ph = 1; pb.t = 0 }
        } else if pb.ph == 1 {
            T.position.copy(H); T.rotation.y = g.yaw + Double.pi
            let hooked = (FO != nil && FO!.ph == 3) || GPS.ph == 3 || (SVX != nil && [SVX!.cat, SVX!.bag].contains(where: { $0.ph == 2 && $0.u > 0 }))
            if hooked && !pb.wm { pb.wm = true; toast("터그 대기 — 호스·케이블·장비가 분리되면 출발해요") }
            if pb.t > 1.4 && !hooked { pb.ph = 2; toast("푸시백 시작", "g") }
        } else if pb.ph == 2 { // 곡선 푸시백: 직선 → 90° 회전 → 유도선 위로
            let sp = Swift.max(0.6, Swift.min(4 * gp.pf, Swift.min(0.6 + pb.t * 1.2 * gp.pf, 0.6 + (g.pbL - pb.d) * 0.7)))
            pb.d = Swift.min(g.pbL, pb.d + sp * dt)
            let q = pbPath(g, pb.d), tx = g.ts * q[2], tz = q[3]; p.x = g.ox + g.ts * q[0]; p.z = g.oz + q[1]
            let yaw = atan2(tx, tz); P.quaternion.setFromEuler(ED.set(0, yaw, 0, .YXZ))
            T.position.set(p.x - tx * (ngd + 7.3 * gp.tc), 0, p.z - tz * (ngd + 7.3 * gp.tc)); T.rotation.y = yaw + Double.pi
            if pb.d >= g.pbL - 1e-3 { pb.ph = 3; pb.t = 0; pb.P0 = T.position.clone(); pb.n = V3(-tx, 0, -tz); pb.R = V3(-pb.n!.z, 0, pb.n!.x) }
        } else { // 해제: 터그 분리 후 기체는 자유, 터그는 격납고로 복귀
            if pb.t > 1.5 {
                let o = V3(g.x, 0, g.z), C = o.clone().addScaledVector(XF.set(g.ts, 0, 0), 43), B = C.clone().addScaledVector(XL.set(0, 0, -g.ts), -44), A = pb.P0!.clone(), len = A.distanceTo(C) + C.distanceTo(B)
                RT2 = TugReturn(g: g, A: A, C: C, B: B, D: Swift.max(10, len / 6.5)); st.pb = nil; st.gate = nil; st.pa = 0; toast("푸시백 완료 — 브레이크 해제 후 유도선을 따라 이동!", "g")
            }
        }
        T.position.y = g.el
    } else if TUGO.visible && RT2 == nil { TUGO.visible = false }
    if let r = RT2 {
        let T = TUGO; r.t += dt; T.visible = true; T.position.y = r.g.el
        if r.ph == 0 {
            let a = Swift.min(1, r.t / r.D), e = a * a * (3 - 2 * a); bez(XA, r.A, r.C, r.B, e); T.position.x = XA.x; T.position.z = XA.z
            let t1 = Swift.min(0.999, e), dx = 2 * (1 - t1) * (r.C.x - r.A.x) + 2 * t1 * (r.B.x - r.C.x), dz = 2 * (1 - t1) * (r.C.z - r.A.z) + 2 * t1 * (r.B.z - r.C.z); tugSteer(dx, dz, dt, 2.4)
            r.open = a > 0.7 ? 1 : 0; if a >= 1 { r.ph = 1; r.t = 0 }
        } else {
            r.open = r.t < 1.2 ? 1 : 0; if r.t > 1.8 { T.visible = false; RT2 = nil }
        }
    }
    for g in GS {
        let o: Double = ((st.pb != nil && st.pb!.g === g && st.pb!.ph == 0 && st.pb!.t < 4) || (RT2 != nil && RT2!.g === g && RT2!.open != 0)) ? 1 : 0
        g.dr += (o - g.dr) * Swift.min(1, dt * 3); let k = 1 - 0.97 * g.dr; g.door.scale.y = k; g.door.position.y = 4.4 - 2.2 * k
        let t: Double = (g === st.gate && st.pb == nil) ? 1 : 0
        if abs(g.cur - t) > 0.001 { g.cur += (t - g.cur > 0 ? 1.0 : -1.0) * Swift.min(abs(t - g.cur), dt * 0.2); bridgeSet(g.br, g.cur) }
    }
}

/* ===== 연료 보급: 게이트 연료차 + 연료 구역 자동 정렬/충전기 ===== */
var FNG: Object3D? = nil
var FLIM: Double = { if let s = LS.get("sim_flim"), let v = Double(s), v >= 10 && v <= 100 { return v }; return 100 }()
var FZarm = 1.0, FZmsg = 0.0, FBC: Mesh? = nil, FUt = 0.0, FTX = 0.0, FTZ = 0.0

/* ===== 지상조업 차량 정밀 모델 키트 ===== */
final class WheelRec { let w: Group, r: Double; init(_ w: Group, _ r: Double) { self.w = w; self.r = r } }
final class VKKit {
    var M: [String: Material] = [:]
    func m(_ k: String, _ o: [String: Any]) -> MeshStandardMaterial {
        if let e = M[k] as? MeshStandardMaterial { return e }
        let x = MeshStandardMaterial(o); M[k] = x; return x
    }
    func paint(_ c: Int) -> MeshPhysicalMaterial {
        if let e = M["p" + String(c)] as? MeshPhysicalMaterial { return e }
        let x = MeshPhysicalMaterial(["color": c, "metalness": 0.35, "roughness": 0.32, "clearcoat": 1, "clearcoatRoughness": 0.12]); M["p" + String(c)] = x; return x
    }
    var dk: MeshStandardMaterial!, rub: MeshStandardMaterial!, chr: MeshStandardMaterial!, gls: MeshStandardMaterial!, hl: MeshStandardMaterial!, tl: MeshStandardMaterial!
    var am: MeshBasicMaterial!, hz: MeshStandardMaterial!
    var bcs: [Mesh] = []
    init() {
        dk = m("dk", ["color": 0x1d2227, "metalness": 0.45, "roughness": 0.6]); rub = m("rub", ["color": 0x0e0f11, "roughness": 0.93]); chr = m("chr", ["color": 0xc7ced6, "metalness": 0.95, "roughness": 0.22])
        gls = m("gls", ["color": 0x12283a, "metalness": 0.7, "roughness": 0.06]); hl = m("hl", ["color": 0xffffff, "emissive": 0xfff2cc, "emissiveIntensity": 0.9]); tl = m("tl", ["color": 0x7a0b0b, "emissive": 0xff2a1a, "emissiveIntensity": 0.7])
        am = MeshBasicMaterial(["color": 0xffa500])
        hz = {
            let c = Canvas2D(256, 32); let g = c.getContext("2d")
            g.fillStyle = "#facc15"; g.fillRect(0, 0, 256, 32); g.fillStyle = "#111"
            var x = -32.0
            while x < 256 { g.beginPath(); g.moveTo(x, 32); g.lineTo(x + 16, 32); g.lineTo(x + 48, 0); g.lineTo(x + 32, 0); g.fill(); x += 32 }
            let t = CanvasTexture(c); t.encoding = sRGBEncoding
            return MeshStandardMaterial(["map": t, "roughness": 0.6])
        }()
    }
    @discardableResult func add(_ p: Object3D, _ g: BufferGeometry, _ mt: Material, _ x: Double, _ y: Double, _ z: Double) -> Mesh {
        let o = mesh(g, mt, x, y, z); o.castShadow = true; o.receiveShadow = true; p.add(o); return o
    }
    @discardableResult func box(_ p: Object3D, _ w: Double, _ h: Double, _ d: Double, _ mt: Material, _ x: Double, _ y: Double, _ z: Double) -> Mesh {
        return add(p, BoxGeometry(w, h, d), mt, x, y, z)
    }
    @discardableResult func cyl(_ p: Object3D, _ r: Double, _ l: Double, _ mt: Material, _ x: Double, _ y: Double, _ z: Double, _ ax: String? = nil, _ n: Int? = nil) -> Mesh {
        let g = CylinderGeometry(r, r, l, n ?? 16)
        if ax == "x" { g.rotateZ(Double.pi / 2) } else if ax == "z" { g.rotateX(Double.pi / 2) }
        return add(p, g, mt, x, y, z)
    }
    @discardableResult func rod(_ p: Object3D, _ a: [Double], _ b: [Double], _ r: Double, _ mt: Material) -> Mesh {
        let A = V3(a[0], a[1], a[2]), d = V3(b[0], b[1], b[2]).sub(A), l = d.length()
        let o = add(p, CylinderGeometry(r, r, l, 8), mt, 0, 0, 0)
        o.position.copy(A).addScaledVector(d, 0.5)
        o.quaternion.setFromUnitVectors(V3(0, 1, 0), d.normalize()); return o
    }
    // 옆모습 [z,y] 윤곽을 폭 w 로 밀어낸 모서리 둥근 차체
    @discardableResult func prof(_ p: Object3D, _ pts: [[Double]], _ w: Double, _ mt: Material, _ bv: Double = 0.06) -> Mesh {
        let s = Shape()
        for (i, q) in pts.enumerated() { if i != 0 { s.lineTo(q[0], q[1]) } else { s.moveTo(q[0], q[1]) } }
        let g = ExtrudeGeometry(s, ExtrudeOptions(depth: w - 2 * bv, bevelEnabled: true, bevelThickness: bv, bevelSize: bv, bevelOffset: -bv, bevelSegments: 3))
        g.translate(0, 0, -(w - 2 * bv) / 2); g.rotateY(-Double.pi / 2); g.computeVertexNormals(); return add(p, g, mt, 0, 0, 0)
    }
    func wheel(_ p: Object3D, _ x: Double, _ z: Double, _ r: Double, _ wd: Double) {
        let w = Group(); let sx: Double = x > 0 ? 1 : (x < 0 ? -1 : 1); w.position.set(x, r, z); p.add(w)
        let lp: [Vector2] = [[r * 0.6, -wd / 2], [r * 0.9, -wd / 2], [r, -wd * 0.34], [r, wd * 0.34], [r * 0.9, wd / 2], [r * 0.6, wd / 2]].map { Vector2($0[0], $0[1]) }
        let tg = LatheGeometry(lp, 28); tg.rotateZ(Double.pi / 2); add(w, tg, rub, 0, 0, 0)
        for o in [-0.18, 0, 0.18] { let t = add(w, TorusGeometry(r * 1.001, 0.008, 4, 28), dk, o * wd, 0, 0); t.rotation.y = Double.pi / 2 }
        cyl(w, r * 0.6, wd * 0.8, chr, 0, 0, 0, "x", 24); cyl(w, r * 0.42, 0.03, dk, sx * wd * 0.41, 0, 0, "x", 20); cyl(w, r * 0.16, 0.1, chr, sx * wd * 0.45, 0, 0, "x", 10)
        for i in 0..<6 { let a = Double(i) * Double.pi / 3; cyl(w, r * 0.045, 0.05, chr, sx * wd * 0.45, cos(a) * r * 0.29, sin(a) * r * 0.29, "x", 6) }
        let f = add(p, TorusGeometry(r * 1.16, 0.045, 6, 20, Double.pi), dk, x, r, z); f.rotation.y = Double.pi / 2; f.scale.z = wd * 9
        var arr = (p.userData["wh"] as? [WheelRec]) ?? []; arr.append(WheelRec(w, r)); p.userData["wh"] = arr
    }
    func beacon(_ p: Object3D, _ x: Double, _ y: Double, _ z: Double) {
        cyl(p, 0.12, 0.06, dk, x, y, z)
        let b = add(p, SphereGeometry(0.11, 12, 8, 0, 6.2832, 0, 1.57), am.clone() as! Material, x, y + 0.03, z); bcs.append(b)
    }
    func lamps(_ p: Object3D, _ w: Double, _ y: Double, _ zf: Double, _ zr: Double? = nil) {
        for s in [-1.0, 1.0] {
            box(p, 0.32, 0.18, 0.05, chr, s * w * 0.34, y, zf); box(p, 0.24, 0.12, 0.06, hl, s * w * 0.34, y, zf - 0.012)
            if let zr = zr { box(p, 0.22, 0.14, 0.05, tl, s * w * 0.38, y, zr); box(p, 0.1, 0.14, 0.055, am, s * w * 0.25, y, zr) }
        }
    }
    // 운전실: 경사 앞유리 + 옆창 + 문틀/손잡이 + 사이드미러 + 그릴 + 번호판 + 경광등
    func cab(_ p: Object3D, _ w: Double, _ z0: Double, _ z1: Double, _ y0: Double, _ h: Double, _ c: Int) {
        let y1 = y0 + h, mid = y0 + h * 0.48, L = z1 - z0
        prof(p, [[z0, y0], [z1, y0], [z1, y1], [z0 + L * 0.34, y1], [z0 + 0.06, mid], [z0, mid - 0.08]], w, paint(c), 0.09)
        let ws = box(p, w * 0.86, hypot(L * 0.28, y1 - mid) * 0.82, 0.03, gls, 0, (mid + y1) / 2 + 0.01, z0 + 0.06 + (L * 0.34 - 0.06) / 2 - 0.035); ws.rotation.x = atan2(L * 0.34 - 0.06, y1 - mid)
        for s in [-1.0, 1.0] {
            let x = s * (w / 2 + 0.006); let q = Group(); p.add(q)
            prof(q, [[z0 + 0.22, mid + 0.08], [z1 - 0.16, mid + 0.08], [z1 - 0.16, y1 - 0.14], [z0 + L * 0.4, y1 - 0.14]], 0.02, gls, 0.004).position.x = x
            for z in [z0 + L * 0.36, z1 - 0.1] { box(q, 0.015, h * 0.9, 0.025, dk, x, y0 + h * 0.48, z) }
            box(q, 0.015, 0.025, L * 0.58, dk, x, y0 + 0.08, z0 + L * 0.65); box(q, 0.05, 0.05, 0.2, chr, x + s * 0.01, mid - 0.1, z1 - 0.32)
            rod(p, [s * w / 2, mid + 0.1, z0 + 0.2], [s * (w / 2 + 0.24), mid + 0.22, z0 + 0.1], 0.022, dk); box(p, 0.09, 0.34, 0.19, dk, s * (w / 2 + 0.27), mid + 0.27, z0 + 0.1); box(p, 0.012, 0.28, 0.14, chr, s * (w / 2 + 0.27), mid + 0.27, z0 + 0.2)
            box(p, 0.26, 0.05, L * 0.4, chr, s * (w / 2 - 0.02), y0 - 0.17, z0 + L * 0.62)
        }
        box(p, w * 0.5, 0.2, 0.04, dk, 0, y0 + 0.24, z0 - 0.012); for i in 0..<4 { box(p, w * 0.46, 0.012, 0.02, chr, 0, y0 + 0.17 + Double(i) * 0.047, z0 - 0.036) }
        box(p, w + 0.08, 0.22, 0.22, dk, 0, y0 - 0.06, z0 + 0.04); box(p, 0.5, 0.13, 0.02, paint(0xf8fafc), 0, y0 - 0.06, z0 - 0.08); lamps(p, w, y0 + 0.2, z0 - 0.02)
        rod(p, [-0.18, mid + 0.06, z0 + 0.01], [0.3, mid + 0.3, z0 + L * 0.14], 0.012, dk); beacon(p, 0, y1 + 0.03, z1 - L * 0.3)
    }
    func chassis(_ p: Object3D, _ w: Double, _ z0: Double, _ z1: Double, _ y: Double) {
        for s in [-1.0, 1.0] { box(p, 0.16, 0.28, z1 - z0, dk, s * w * 0.27, y, (z0 + z1) / 2) }
        var z = z0 + 0.3; while z < z1 { box(p, w * 0.6, 0.1, 0.12, dk, 0, y, z); z += 1.1 }
        for s in [-1.0, 1.0] { box(p, 0.06, 0.14, (z1 - z0) * 0.42, hz, s * (w / 2 - 0.02), y, (z0 + z1) / 2); cyl(p, 0.23, 0.8, chr, s * w * 0.34, y - 0.08, (z0 + z1) / 2 - 0.2, "z") }
        box(p, w, 0.2, 0.14, hz, 0, y - 0.02, z1); for s in [-1.0, 1.0] { box(p, 0.22, 0.14, 0.05, tl, s * w * 0.38, y + 0.2, z1 + 0.08); box(p, 0.1, 0.14, 0.055, am, s * w * 0.25, y + 0.2, z1 + 0.08) }
    }
    func rail(_ p: Object3D, _ pts: [[Double]], _ y: Double, _ h: Double) {
        for i in 0..<pts.count {
            let a = pts[i]; cyl(p, 0.025, h, chr, a[0], y + h / 2, a[1], nil, 8)
            if i != 0 { let b = pts[i - 1]; for v in [h, h * 0.55] { rod(p, [a[0], y + v, a[1]], [b[0], y + v, b[1]], 0.02, chr) } }
        }
    }
    @discardableResult func label(_ p: Object3D, _ t: String, _ col: String, _ w: Double, _ h: Double, _ x: Double, _ y: Double, _ z: Double, _ ry: Double) -> Mesh {
        let c = Canvas2D(512, 128); let g = c.getContext("2d")
        g.fillStyle = col; g.font = "bold 78px Arial,sans-serif"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText(t, 256, 66, 500)
        let tx = CanvasTexture(c); tx.encoding = sRGBEncoding
        let o = add(p, PlaneGeometry(w, h), MeshStandardMaterial(["map": tx, "transparent": true, "roughness": 0.5]), x, y, z); o.rotation.y = ry; o.castShadow = false; return o
    }
    func sides(_ p: Object3D, _ t: String, _ col: String, _ w: Double, _ h: Double, _ x: Double, _ y: Double, _ z: Double) {
        label(p, t, col, w, h, x, y, z, Double.pi / 2); label(p, t, col, w, h, -x, y, z, -Double.pi / 2)
    }
    func blink() {
        let t = performanceNow() * 0.006
        for (i, b) in bcs.enumerated() { (b.material as! MeshBasicMaterial).color.setHex(sin(t + Double(i) * 1.7) > 0.2 ? 0xffb300 : 0x5a3500) }
    }
    func roll(_ g: Object3D) {
        if !g.visible { g.userData["lp"] = nil; return }
        let p = g.position
        if let lp = g.userData["lp"] as? V3 {
            let dx = p.x - lp.x, dz = p.z - lp.z, d = (-sin(g.rotation.y) * dx - cos(g.rotation.y) * dz) / (g.scale.x != 0 ? g.scale.x : 1)
            g.traverse { o in if let wh = o.userData["wh"] as? [WheelRec] { for q in wh { q.w.rotation.x -= d / q.r } } }
            lp.copy(p)
        } else { let lp = V3(); g.userData["lp"] = lp; lp.copy(p) }
    }
}
let VK = VKKit()

/* ===== 기체 화물칸 문 · 후방 케이터링 문 · 오수 서비스 포트 (좌현 = 2번 엔진 반대쪽) ===== */
final class ACDT {
    var cargo = 0.0, cater = 0.0, waste = 0.0, gpu = 0.0, fuel = 0.0, clean = 0.0
    static let keys = ["cargo", "cater", "waste", "gpu", "fuel", "clean"]
    subscript(_ k: String) -> Double {
        get { switch k { case "cargo": return cargo; case "cater": return cater; case "waste": return waste; case "gpu": return gpu; case "fuel": return fuel; default: return clean } }
        set { switch k { case "cargo": cargo = newValue; case "cater": cater = newValue; case "waste": waste = newValue; case "gpu": gpu = newValue; case "fuel": fuel = newValue; default: clean = newValue } }
    }
}
let ACD = ACDT()
var ACPR: [[Double]] = [[-10.6, 0.035], [-6.2, 1.38], [-3.8, 1.48], [0, 1.5], [4.8, 1.46], [7.3, 1.3], [9.1, 0.98], [10.2, 0.58], [10.8, 0.12]]
func acRad(_ z: Double) -> Double {
    var i = 1
    while i < ACPR.count - 1 && z > ACPR[i][0] { i += 1 }
    let a = ACPR[i - 1], b = ACPR[i]
    return a[1] + (b[1] - a[1]) * cl((z - a[0]) / (b[0] - a[0]), 0, 1)
}
func acPt(_ z: Double, _ a: Double, _ off: Double = 0) -> V3 { return V3(-(acRad(z) + off) * sin(a), (acRad(z) + off) * cos(a), z) }
struct DoorRect { var z0: Double, z1: Double, a0: Double, a1: Double }
let AC_CG = DoorRect(z0: 3.35, z1: 4.65, a0: 1.99, a1: 2.55), AC_CT = DoorRect(z0: 6.76, z1: 7.24, a0: 0.95, a1: 1.745), AC_GP = DoorRect(z0: -8.42, z1: -7.98, a0: 2.5, a1: 2.86), AC_CL = DoorRect(z0: 6.76, z1: 7.24, a0: -1.745, a1: -0.95)
let AC_WS = (z: 8.6, a: 2.84)
final class DoorPart { let g: Group, open: Group, H: V3; init(_ g: Group, _ open: Group, _ H: V3) { self.g = g; self.open = open; self.H = H } }
final class PanelPart { let open: Group, lid: Group; init(_ open: Group, _ lid: Group) { self.open = open; self.lid = lid } }
final class ACDoorSet {
    var u: [String: Double] = ["cargo": 0, "cater": 0, "waste": 0, "gpu": 0, "fuel": 0, "clean": 0]
    var cargo: DoorPart!, cater: DoorPart!, clean: DoorPart!
    var waste: PanelPart!, gpu: PanelPart!
    var fuel: PanelPart? = nil
}
func acDoors() -> ACDoorSet? {
    if let d = fus.userData["svd"] as? ACDoorSet { return d }
    let D = ACDoorSet()
    let LV = ACL[(ACT[ACI >> 1 < ACT.count ? ACI >> 1 : 0]).al[ACI & 1]]
    @discardableResult func patch(_ par: Object3D, _ d: DoorRect, _ off: Double, _ mt: Material, _ H: V3? = nil) -> Mesh {
        var v: [Double] = [], ix: [Int] = []; let N = 10
        for i in 0...N {
            for j in 0...N {
                let p = acPt(d.z0 + (d.z1 - d.z0) * Double(i) / Double(N), d.a0 + (d.a1 - d.a0) * Double(j) / Double(N), off)
                if let H = H { p.sub(H) }
                v.append(contentsOf: [p.x, p.y, p.z])
            }
        }
        for i in 0..<N { for j in 0..<N { let p = i * (N + 1) + j, q = p + N + 1; ix.append(contentsOf: [p, p + 1, q, q, p + 1, q + 1]) } }
        let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(v, 3)); g.setIndex(ix); g.computeVertexNormals(); let o = mesh(g, mt); par.add(o); return o
    }
    func edge(_ par: Object3D, _ d: DoorRect, _ off: Double, _ r: Double, _ mt: Material, _ H: V3? = nil) {
        var P4: [[Double]] = []
        for i in 0...10 { P4.append([d.z0 + (d.z1 - d.z0) * Double(i) / 10, d.a0]) }
        for i in 1...10 { P4.append([d.z1, d.a0 + (d.a1 - d.a0) * Double(i) / 10]) }
        for i in 1...10 { P4.append([d.z1 - (d.z1 - d.z0) * Double(i) / 10, d.a1]) }
        for i in 1..<10 { P4.append([d.z0, d.a1 - (d.a1 - d.a0) * Double(i) / 10]) }
        let pts: [Vector3] = P4.map { q in let p = acPt(q[0], q[1], off); if let H = H { p.sub(H) }; return p }
        par.add(mesh(TubeGeometry(CatmullRomCurve3(pts, true, "catmullrom", 0.05), 80, r, 5, true), mt))
    }
    func S2(_ o: [String: Any]) -> MeshStandardMaterial { var p: [String: Any] = ["side": DoubleSide]; for (k, v) in o { p[k] = v }; return MeshStandardMaterial(p) }
    let hole = S2(["color": 0x0b0d0f, "roughness": 0.95]), lit = S2(["color": 0x6b6a5c, "emissive": 0x55503a, "roughness": 0.8])
    let sill = S2(["color": 0xaab2ba, "metalness": 0.9, "roughness": 0.3]), seal = S2(["color": 0x1b1e22, "roughness": 0.8])
    let navy = MeshPhysicalMaterial(["color": LV.a, "metalness": 0.3, "roughness": 0.3, "clearcoat": 1, "side": DoubleSide]), white = MeshPhysicalMaterial(["color": 0xf3f5f7, "metalness": 0.18, "roughness": 0.28, "clearcoat": 1, "side": DoubleSide]), inner = S2(["color": 0x9aa56a, "roughness": 0.7])
    func door(_ d: DoorRect, _ H: V3, _ skin: Material) -> DoorPart {
        let open = Group(); fus.add(open); patch(open, d, 0.027, hole); patch(open, DoorRect(z0: d.z0 + 0.1, z1: d.z1 - 0.1, a0: d.a0 + 0.06, a1: d.a0 + (d.a1 - d.a0) * 0.4), 0.03, lit); edge(open, d, 0.034, 0.018, sill); open.visible = false
        let g = Group(); g.position.copy(H); fus.add(g); patch(g, d, 0.046, skin, H); patch(g, DoorRect(z0: d.z0 + 0.02, z1: d.z1 - 0.02, a0: d.a0 + 0.02, a1: d.a1 - 0.02), 0.036, inner, H); edge(g, d, 0.048, 0.007, seal, H)
        let hm = (d.z0 + d.z1) / 2, h = DoorRect(z0: hm - 0.09, z1: hm + 0.09, a0: d.a0 + (d.a1 - d.a0) * 0.62, a1: d.a0 + (d.a1 - d.a0) * 0.7); patch(g, h, 0.052, sill, H)
        return DoorPart(g, open, H)
    }
    D.cargo = door(AC_CG, acPt((AC_CG.z0 + AC_CG.z1) / 2, AC_CG.a0, 0.02), navy)
    do {
        let am = (AC_CT.a0 + AC_CT.a1) / 2; D.cater = door(AC_CT, acPt(AC_CT.z0, am, 0.0), white)
        let p = acPt((AC_CT.z0 + AC_CT.z1) / 2, 1.2, 0.056).sub(D.cater.H), w = mesh(SphereGeometry(0.055, 12, 8), VK.gls); w.position.copy(p); w.scale.x = 0.2; D.cater.g.add(w)
    }
    D.clean = door(AC_CL, acPt(AC_CL.z0, (AC_CL.a0 + AC_CL.a1) / 2, 0.0), white)
    // 매립형 서비스 패널: 닫으면 외피와 평평, 열면 안쪽 연결구가 보인다
    func panel(_ d: DoorRect, _ pins: [[Double]]) -> PanelPart {
        let open = Group(); fus.add(open); patch(open, d, 0.0225, hole); edge(open, d, 0.024, 0.006, sill)
        let z = (d.z0 + d.z1) / 2, a = (d.a0 + d.a1) / 2, n = acPt(z, a, 1).sub(acPt(z, a, 0)).normalize(), f = Group(); f.position.copy(acPt(z, a, 0.024)); f.quaternion.setFromUnitVectors(V3(0, 0, 1), n); open.add(f)
        for pin in pins {
            let x = pin[0], y = pin[1], r = pin[2], c = Int(pin[3])
            let m = MeshStandardMaterial(["color": c, "metalness": 0.8, "roughness": 0.35]); f.add(mesh(TorusGeometry(r, r * 0.22, 8, 20), m, x, y, 0.001), mesh(CircleGeometry(r * 0.7, 16), seal, x, y, 0.002))
        }
        open.visible = false; let H = acPt(z, d.a0, 0.0235), lid = Group(); lid.position.copy(H); fus.add(lid); patch(lid, d, 0.0235, navy, H); edge(lid, d, 0.024, 0.0022, seal, H)
        return PanelPart(open, lid)
    }
    D.waste = panel(DoorRect(z0: AC_WS.z - 0.15, z1: AC_WS.z + 0.15, a0: AC_WS.a - 0.13, a1: AC_WS.a + 0.13), [[0, 0, 0.06, Double(0xaab2ba)], [0.085, 0.05, 0.018, Double(0x2563eb)], [-0.085, 0.05, 0.018, Double(0xdc2626)]])
    D.gpu = panel(AC_GP, [[-0.07, 0.02, 0.032, Double(0xd4a017)], [0, 0.02, 0.032, Double(0xd4a017)], [0.07, 0.02, 0.032, Double(0xd4a017)], [-0.035, -0.065, 0.016, Double(0xaab2ba)], [0.035, -0.065, 0.016, Double(0xaab2ba)]])
    do {
        if let w = wingG.first, let f = w.userData["fp"] as? V3 {
            let g = Group(); g.position.set(f.x, f.y - 0.004, f.z); w.add(g)
            let open = Group(); g.add(open)
            let ca = CircleGeometry(0.15, 24); ca.rotateX(Double.pi / 2); let a = mesh(ca, hole)
            let tb = TorusGeometry(0.055, 0.014, 8, 20); tb.rotateX(Double.pi / 2); let b = mesh(tb, sill, 0, -0.006, 0); open.add(a, b); open.visible = false
            let lid = Group(); lid.position.set(0, -0.002, -0.155)
            let cl2 = CircleGeometry(0.155, 24); cl2.rotateX(Double.pi / 2)
            let l = mesh(cl2, S2(["color": 0xb8bec3, "metalness": 0.8, "roughness": 0.4]), 0, 0, 0.155); lid.add(l); g.add(lid); D.fuel = PanelPart(open, lid)
        }
    }
    fus.userData["svd"] = D; return D
}
func acDoorTick(_ dt: Double) {
    guard let D = acDoors() else { return }
    for k in ACDT.keys { let t = ACD[k], u = D.u[k]!; D.u[k] = u + cl(t - u, -dt * 0.55, dt * 0.55) }
    func e(_ x: Double) -> Double { return x * x * (3 - 2 * x) }
    let c = e(D.u["cargo"]!), t = D.u["cater"]!, w = e(D.u["waste"]!), gp = e(D.u["gpu"]!), fu = e(D.u["fuel"]!)
    D.cargo.open.visible = c > 0.01; D.cargo.g.rotation.z = -2.3 * c
    D.cater.open.visible = t > 0.01; let s = e(Swift.min(1, t * 3)), r = e(cl((t - 0.25) / 0.75, 0, 1)); D.cater.g.position.set(D.cater.H.x - 0.13 * s, D.cater.H.y, D.cater.H.z); D.cater.g.rotation.y = -2.85 * r
    let tc2 = D.u["clean"]!, s2 = e(Swift.min(1, tc2 * 3)), r2 = e(cl((tc2 - 0.25) / 0.75, 0, 1)); D.clean.open.visible = tc2 > 0.01; D.clean.g.position.set(D.clean.H.x + 0.13 * s2, D.clean.H.y, D.clean.H.z); D.clean.g.rotation.y = 2.85 * r2
    D.waste.open.visible = w > 0.01; D.waste.lid.rotation.z = -1.9 * w; D.gpu.open.visible = gp > 0.01; D.gpu.lid.rotation.z = -1.9 * gp
    if let fu2 = D.fuel { fu2.open.visible = fu > 0.01; fu2.lid.rotation.x = 1.8 * fu }
}
func acWorld(_ z: Double, _ a: Double, _ off: Double) -> V3 { fus.updateWorldMatrix(true, false); P.updateMatrixWorld(true); return fus.localToWorld(acPt(z, a, off)) }
