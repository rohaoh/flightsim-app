// 원본: js/core/01-world.js — 월드 정의 (시드, 공항, 도시, 산, 도로, 지형 함수)
import Foundation

var ckF = 0.0, fc = 0.0, fcY = 0.0, fcPt = 0.0, fcS = 150.0
final class FcMT { var f = 0.0, r = 0.0, u = 0.0
    func set(_ k: String, _ v: Double) { switch k { case "f": f = v; case "r": r = v; case "u": u = v; default: break } } }
let fcM = FcMT()
let fcP = Vector3()
@inline(__always) func rnd(_ a: Double, _ b: Double) -> Double { return a + random() * (b - a) }
@inline(__always) func cl(_ x: Double, _ a: Double, _ b: Double) -> Double { return Swift.max(a, Swift.min(b, x)) }
func rv(_ m: Double) -> Vector3 { return Vector3(rnd(-m, m), rnd(-m, m), rnd(-m, m)) }

var GFX: String = {
    let g = LS.get("sim_gfx")
    return (g == "low" || g == "mid") ? g! : "high"
}()
var VB: Int = { return LS.get("sim_vb") == "0" ? 0 : 1 }()
func envK() -> Double { return GFX == "low" ? 0.35 : 1 }

final class CabinT { var max = 0.0 }
let CABIN = CabinT()
var WMAXU = UniformValue(0.0), WOPU = UniformValue(0.0), WOT = UniformValue(nil), WEM = UniformValue(nil)
final class TKT { var w = 0.12, t = 0.1, wa = 0.85 }
let TK = TKT()

struct GQT { var dm: Double; var cs: [Double]; var tr: Double; var pr: Double; var sh: Int }
var GQ: GQT = {
    switch GFX {
    case "low": return GQT(dm: 0.5, cs: [32, 24], tr: 0.3, pr: 1, sh: 1024)
    case "mid": return GQT(dm: 0.75, cs: [48, 32], tr: 0.6, pr: 1.5, sh: 2048)
    default: return GQT(dm: 1, cs: [64, 40], tr: 1, pr: 2, sh: 4096)
    }
}()

/* ===================== 월드 정의 ===================== */
let SEED: Double = {
    if let m = Query.match("[?&]seed=(\\d+)") {
        let v = toUint32(parseFloat(m[1]))
        return Double(v != 0 ? v : 1)
    }
    return Double(toInt32(random() * 1e9) as Int32) + 1
}()
let MAPKEY: String = {
    var v: String? = nil
    if let m = Query.match("[?&]size=([sml])") { v = m[1] }
    if v == nil { v = LS.get("sim_map") }
    if let s = v, ["s", "m", "l"].contains(s) { return s }
    return "l"
}()
let MAPSZ: Double = ["s": 1.0, "m": 1.35, "l": 1.7][MAPKEY]!

/// 원본의 srng(): mulberry32
var _srngA: UInt32 = toUint32(SEED)
func srng() -> Double {
    _srngA = _srngA &+ 0x6D2B79F5
    var t = imul(_srngA ^ (_srngA >> 15), 1 | _srngA)
    t = (t &+ imul(t ^ (t >> 7), 61 | t)) ^ t
    return Double(t ^ (t >> 14)) / 4294967296
}
let HUE = (srng() - 0.5) * 0.05

/// 활주로 (RW / RW2 / ARW 공용)
final class Rwy {
    var id = "", name = "", sn = ""
    var ct: Double = 0
    var x = 0.0, z = 0.0, w = 60.0, len = 0.0, el = 0.0
    var ts = 0.0
    var ex: [[Double]] = []
    var xr = 0.0
    var tz: Double? = nil
    var sl: Double? = nil
    var u = 0.0
    var p: Rwy? = nil
    // 보조 활주로(ARW)
    var dx = 0.0, dz = 0.0, h = 0.0, sh = 0.0, ch = 0.0
    var tx: TaxiRwy? = nil
    // 03-airport 에서 추가되는 값
    var tp = "", gz: [Double] = [], TL = 0.0, seg: [[Double]] = [], dc = 0.0, dl = 0.0
    var g1: [Double]? = nil, gc: [Double]? = nil, g2: [Double]? = nil, cs: [Double] = [], hz: [Double] = []
    init() {}
}
/// ARW 의 tx (유도로 구간)
final class TaxiRwy {
    var x = 0.0, z = 0.0, len = 0.0, w = 24.0, el = 0.0, sh = 0.0, ch = 0.0, hx = 0.0, hz = 0.0
}

let RW: [Rwy] = {
    func mk(_ id: String, _ name: String, _ x: Double, _ z: Double, ct: Double = 0) -> Rwy {
        let r = Rwy(); r.id = id; r.name = name; r.sn = id; r.ct = ct; r.x = x; r.z = z; r.w = 60; r.len = 3600; r.el = 4; return r
    }
    let a = [mk("ALPHA", "도심 공항 ALPHA", 0, 0, ct: 1), mk("BRAVO", "도심 공항 BRAVO", 1500, -7500, ct: 1),
             mk("CHARLIE", "외곽 공항 CHARLIE (서쪽)", -3300, -2500), mk("DELTA", "외곽 공항 DELTA (동쪽)", 4800, -2200),
             mk("ECHO", "외곽 공항 ECHO (북서쪽)", -2500, -9500)]
    for (i, r) in a.enumerated() { r.ts = i != 0 ? 1 : -1 }
    for r in a {
        r.ex = EXC[r.id] ?? [[640, 3000]]
        r.xr = Swift.max(0, r.ex[r.ex.count - 1][0] - 640)
        if r.id != "ALPHA" { r.xr = Swift.max(r.xr, 1300) }
    }
    a[0].tz = 2050; a[0].sl = 3000
    return a
}()
let EXC: [String: [[Double]]] = ["ALPHA": [[1200, 3000]]]
let ARC: [String: [[Double]]] = [
    "ALPHA": [[2500, -2600, 3000, 58], [2900, 1300, 2800, -38], [-2700, -3600, 2600, 102]],
    "BRAVO": [[-2400, -1800, 2800, 72], [-2500, 2000, 3000, -48]],
    "CHARLIE": [[-2500, -1500, 2800, 28], [-2400, 2200, 2600, 118], [3300, -2600, 3000, -62]],
    "DELTA": [[-2300, 2300, 2800, 76], [2600, -2700, 2600, -24], [2700, 2400, 3000, 148]],
    "ECHO": [[-2500, -1800, 2800, 44], [-2400, 2100, 3000, -72]]]
let RW2: [Rwy] = {
    var out: [Rwy] = []
    for r in RW {
        for (k, e) in r.ex.enumerated() {
            let n = Rwy(); n.id = r.id + String(k + 2); n.name = r.name + " · 활주로 " + String(k + 2); n.sn = r.sn
            n.u = e[0]; n.x = r.x + r.ts * e[0]; n.z = r.z; n.w = 60; n.len = e[1]; n.el = r.el; n.p = r
            out.append(n)
        }
    }
    return out
}()
let RWA: [Rwy] = RW + RW2
let ARW: [Rwy] = {
    var out: [Rwy] = []
    for r in RW {
        for (k, a) in (ARC[r.id] ?? []).enumerated() {
            let dx = a[0], dz = a[1], len = a[2], h = a[3]
            let q = h * Double.pi / 180
            let n = Rwy(); n.id = r.id + "R" + String(k + 1); n.name = r.name + " · 활주로 R" + String(k + 1); n.sn = r.sn
            n.dx = dx; n.dz = dz; n.x = r.x + dx; n.z = r.z + dz; n.w = 60; n.len = len; n.el = r.el; n.p = r
            n.h = q; n.sh = sin(q); n.ch = cos(q)
            out.append(n)
        }
    }
    return out
}()

// [x,z,반경,높이]
var FT: [[Double]] = [[-900, 300, 900, 130], [-1200, -700, 850, 200], [950, -200, 800, 110], [1100, 700, 950, 170],
    [-900, -3500, 1050, 380], [-1600, -4100, 800, 300], [2500, -3100, 1200, 520], [3400, -3900, 900, 350], [400, -4500, 600, 150],
    [500, -6600, 900, 170], [3000, -6300, 1100, 430], [2900, -7900, 950, 330], [700, -8200, 850, 230],
    [-2800, -6700, 1500, 700], [4300, -7100, 1600, 780], [1700, -9900, 1700, 650]]
// 도시 부지 [중심x, 중심z, 반폭x, 반폭z]
var CITY: [[Double]] = [[750, -250, 550, 1000], [550, -7500, 600, 1100]]
func cityD(_ x: Double, _ z: Double) -> Double {
    var m = 1e18
    for i in 0..<CITY.count {
        let c = CITY[i]
        let a = Swift.max(0, abs(x - c[0]) - c[2]), b = Swift.max(0, abs(z - c[1]) - c[3]), d = a * a + b * b
        if d < m { m = d }
    }
    return m.squareRoot()
}
func hs(_ i: Double, _ j: Double) -> Double {
    let n = sin(i * 127.1 + j * 311.7 + SEED * 0.0173) * 43758.5453
    return n - floor(n)
}
func nz(_ x: Double, _ z: Double) -> Double {
    let i = floor(x), j = floor(z), fx = x - i, fz = z - j
    let u = fx * fx * (3 - 2 * fx), w = fz * fz * (3 - 2 * fz)
    return (hs(i, j) * (1 - u) + hs(i + 1, j) * u) * (1 - w) + (hs(i, j + 1) * (1 - u) + hs(i + 1, j + 1) * u) * w
}
func landQ(_ x: Double, _ z: Double) -> Double {
    let v = nz(x * 0.00065 + 7.3, z * 0.00065 + 3.1) * 0.7 + nz(x * 0.0021 + 1.7, z * 0.0021 + 9.2) * 0.3
    let e = cl(Swift.min(x - (500 - 13700 * MAPSZ), (500 + 13700 * MAPSZ) - x, z - (-5750 - 14700 * MAPSZ), (-5750 + 14700 * MAPSZ) - z) / 700, 0, 1)
    let q = cl((v - 0.46) / 0.07, 0, 1)
    return q * q * (3 - 2 * q) * e
}

// FT 지터/배치 (모듈 로드 시 한 번 실행되는 초기화 블록들 — 원본 순서 유지)
var APOS: [[Double]] = []
let _worldInit: Bool = {
    _ = HUE   // 원본: HUE 가 srng 의 첫 호출
    for i in 0..<FT.count {
        let n = i < 4
        FT[i][0] += (srng() - 0.5) * (n ? 160 : 700)
        FT[i][1] += (srng() - 0.5) * (n ? 160 : 700)
        FT[i][2] *= n ? 0.9 + srng() * 0.2 : 0.8 + srng() * 0.45
        FT[i][3] *= n ? 0.8 + srng() * 0.4 : 0.6 + srng() * 0.85
    }
    for i in 0..<FT.count { if i >= 4 { FT[i][2] *= 0.8; FT[i][3] *= 0.85 } }
    // 랜덤 공항 배치 (시드마다 다름)
    do {
        let ox = 500.0, oz = -5750.0, SX = 2.05 * MAPSZ, SZ = 1.95 * MAPSZ
        for i in 0..<FT.count where i >= 4 {
            FT[i][0] = ox + (FT[i][0] - ox) * SX; FT[i][1] = oz + (FT[i][1] - oz) * SZ
            FT[i][2] *= 1.15; FT[i][3] *= 1.1
        }
        let dflt: [[Double]] = [[0, 0], [1500, -7500], [-3300, -2500], [4800, -2200], [-2500, -9500]]
        func score(_ x: Double, _ z: Double, _ ts: Double, _ city: [Double]?) -> Double {
            var g = 0.0, n = 0.0
            for a in -1...3 { for b in -6...6 { n += 1; g += landQ(x + ts * Double(a) * 330, z + Double(b) * 330) } }
            if let city = city {
                for (a, b) in [(0.0, 0.0), (-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)] {
                    n += 3; g += 3 * landQ(city[0] + a * city[2], city[1] + b * city[3])
                }
            }
            return g / n
        }
        for i in 0..<5 {
            let ts: Double = i != 0 ? 1 : -1
            var got: [Double]? = nil
            var best = -1.0
            var minD = 7000 * (1 + (MAPSZ - 1) * 0.5)
            var t = 0, v = 0
            while t < Int(20000 * MAPSZ) && v < 700 {
                defer { t += 1 }
                if t % 3000 == 2999 { minD *= 0.85 }
                let x = 500 + (srng() - 0.5) * 24600 * MAPSZ, z = -5750 + (srng() - 0.5) * 26100 * MAPSZ
                if APOS.contains(where: { hypot($0[0] - x, $0[1] - z) < minD }) { continue }
                var skip = false
                for (k, f) in FT.enumerated() where k >= 4 {
                    if hypot(x + ts * 450 - f[0], z - f[1]) < f[2] * 1.9 + 1700 { skip = true; break }
                }
                if skip { continue }
                do {
                    var hi = false
                    var dz = -4500.0
                    while dz <= 4500 && !hi {
                        var dx = -300.0
                        while dx <= 900 && !hi {
                            let px = x + ts * dx, pz = z + dz
                            for k in 4..<FT.count {
                                let f = FT[k], ex = px - f[0], ez = pz - f[1]
                                if f[3] * exp(-(ex * ex + ez * ez) / (f[2] * f[2] * 0.42)) > 25 { hi = true; break }
                            }
                            dx += 300
                        }
                        dz += 300
                    }
                    if hi { continue }
                }
                v += 1
                let city: [Double]? = i == 0 ? [x + 750, z - 250, 550, 1000] : i == 1 ? [x - 950, z, 600, 1100] : nil
                let sc = score(x, z, ts, city)
                if sc > best { best = sc; got = [jsRound(x), jsRound(z)] }
            }
            APOS.append(got ?? dflt[i])
        }
        for (i, q) in APOS.enumerated() { RW[i].x = q[0]; RW[i].z = q[1] }
        for r in RW2 { r.x = r.p!.x + r.p!.ts * r.u; r.z = r.p!.z }
        for a in ARW {
            a.x = a.p!.x + a.dx; a.z = a.p!.z + a.dz
            let p = a.p!, ts = p.ts, far = a.dx * ts < 0
            let lim = (far ? (p.tz ?? 1700) : (p.tz ?? 1400)) - 60
            let hx = p.x + ts * (far ? 110 : (p.xr != 0 ? 1090 : 560))
            let hz = p.z + Swift.max(-lim, Swift.min(lim, a.dz))
            let e1 = [a.x + a.sh * a.len / 2, a.z + a.ch * a.len / 2], e2 = [a.x - a.sh * a.len / 2, a.z - a.ch * a.len / 2]
            let e = hypot(e1[0] - hx, e1[1] - hz) < hypot(e2[0] - hx, e2[1] - hz) ? e1 : e2
            let dx = e[0] - hx, dz = e[1] - hz, L = hypot(dx, dz)
            let t = TaxiRwy()
            t.x = (hx + e[0]) / 2; t.z = (hz + e[1]) / 2; t.len = L; t.w = 24; t.el = p.el; t.sh = dx / L; t.ch = dz / L; t.hx = hx; t.hz = hz
            a.tx = t
        }
        CITY[0] = [RW[0].x + 750, RW[0].z - 250, 550, 1000]; CITY[1] = [RW[1].x - 950, RW[1].z, 600, 1100]
        for i in 0..<4 { FT[i][0] += RW[0].x; FT[i][1] += RW[0].z }
    }
    // 랜덤 도시: 평야 위, 활주로/산/다른 도시와 안 겹치게
    do {
        func fit(_ x: Double, _ z: Double, _ hx: Double, _ hz: Double) -> Bool {
            for rw in RW { if abs(x - rw.x) < hx + rw.w * 3 + 700 && abs(z - rw.z) < hz + rw.len * 0.62 + 900 { return false } }
            for c in CITY { if abs(x - c[0]) < hx + c[2] + 500 && abs(z - c[1]) < hz + c[3] + 500 { return false } }
            for f in FT { if hypot(x - f[0], z - f[1]) < f[2] * 1.7 + hypot(hx, hz) { return false } }
            for (a, b) in [(0.0, 0.0), (-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)] { if landQ(x + a * hx, z + b * hz) < 0.98 { return false } }
            return true
        }
        for i in 2..<RW.count {
            if srng() < 0.6 {
                for _ in 0..<400 {
                    let rw = RW[i], hx = 260 + srng() * 430, hz = 320 + srng() * 560
                    let x = rw.x + (srng() < 0.5 ? -1 : 1) * (1500 + srng() * 1300), z = rw.z + (srng() - 0.5) * 3000
                    if fit(x, z, hx, hz) { CITY.append([jsRound(x), jsRound(z), jsRound(hx), jsRound(hz)]); break }
                }
            }
        }
        var n = 0, t = 0
        while n < Int(jsRound(24 * MAPSZ * MAPSZ)) && Double(t) < 20000 * MAPSZ * MAPSZ {
            defer { t += 1 }
            let hx = 260 + srng() * 430, hz = 320 + srng() * 560, x = 500 + (srng() - 0.5) * 26000 * MAPSZ, z = -5750 + (srng() - 0.5) * 27500 * MAPSZ
            if fit(x, z, hx, hz) { CITY.append([jsRound(x), jsRound(z), jsRound(hx), jsRound(hz)]); n += 1 }
        }
    }
    // 랜덤 산지: 산맥(봉우리 줄) + 평야 위 낮은 구릉
    do {
        func clr(_ x: Double, _ z: Double, _ r: Double) -> Bool {
            for rw in RW { if abs(x - rw.x) < r * 1.4 + rw.w * 3 + 500 && abs(z - rw.z) < r * 1.4 + rw.len * 0.62 + 700 { return false } }
            for c in CITY { if abs(x - c[0]) < r * 1.5 + c[2] + 400 && abs(z - c[1]) < r * 1.5 + c[3] + 400 { return false } }
            return true
        }
        var k = 0, t = 0
        while k < Int(jsRound(5 * MAPSZ * MAPSZ)) && Double(t) < 1500 * MAPSZ * MAPSZ {
            defer { t += 1 }
            let cx = 500 + (srng() - 0.5) * 23500 * MAPSZ, cz = -5750 + (srng() - 0.5) * 26000 * MAPSZ
            if !clr(cx, cz, 1800) { continue }
            k += 1
            let ang = srng() * 6.28, n = 3 + Int(toInt32(srng() * 2))
            for i in 0..<n {
                let d = (Double(i) - Double(n) / 2) * 1300 + srng() * 500
                let x = cx + cos(ang) * d + (srng() - 0.5) * 500, z = cz + sin(ang) * d + (srng() - 0.5) * 500, r = 650 + srng() * 800
                if !clr(x, z, r) { continue }
                FT.append([x, z, r, 240 + srng() * 330 * (1 - abs(Double(i) - Double(n) / 2) / Double(n) * 0.8)])
            }
        }
        k = 0; t = 0
        while k < Int(jsRound(10 * MAPSZ * MAPSZ)) && Double(t) < 1200 * MAPSZ * MAPSZ {
            defer { t += 1 }
            let x = 500 + (srng() - 0.5) * 26400 * MAPSZ, z = -5750 + (srng() - 0.5) * 27400 * MAPSZ, r = 450 + srng() * 500
            if !clr(x, z, r) { continue }
            k += 1
            FT.append([x, z, r, 50 + srng() * 90])
        }
    }
    return true
}()

func axf(_ rw: Rwy, _ x: Double) -> Double {
    let u = (x - rw.x) * rw.ts
    return u > 0 ? Swift.max(0, u - 620 - rw.xr) : -u
}
var terrainHook: (Double, Double) -> Double = { terrainBase($0, $1) }
func terrain(_ x: Double, _ z: Double) -> Double { return terrainHook(x, z) }
func terrainBase(_ x: Double, _ z: Double) -> Double {
    _ = _worldInit
    var h = -6.0
    do { let d = cityD(x, z); if d < 150 { h = -6 + 9.5 * (1 - d / 150) } }
    for rw in RW {
        let dx = axf(rw, x), dz = abs(z - rw.z)
        let ex = Swift.max(0, dx - rw.w * 2.4), ez = Swift.max(0, dz - (rw.sl != nil && rw.sl! != 0 ? rw.sl! * 1.07 : rw.len * 0.62))
        let dn = (ex * ex / 57600 + ez * ez / 67600).squareRoot()
        if dn < 1 { let ih = -6 + (rw.el + 6) * 0.5 * (1 + cos(Double.pi * dn)); if ih > h { h = ih } }
    }
    for f in FT {
        let dx = x - f[0], dz = z - f[1], d2 = dx * dx + dz * dz, r2 = f[2] * f[2]
        if d2 < r2 * 2.5 {
            let b = f[3] * exp(-d2 / (r2 * 0.42)), rg = sin(x * 0.015) * cos(z * 0.015) * b * 0.08
            h = Swift.max(h, -4 + b + rg)
        }
    }
    do {
        let ls = landQ(x, z)
        if ls > 0 { let ph = -6 + (2.8 + nz(x * 0.004, z * 0.004) * 0.6 + 6) * ls; if ph > h { h = ph } }
    }
    if h > 6 {
        h += (nz(x * 0.004, z * 0.004) * 2 - 1) * Swift.min(32, h * 0.22) + (nz(x * 0.018, z * 0.018) - 0.5) * Swift.min(8, h * 0.08) + (nz(x * 0.07, z * 0.07) - 0.5) * Swift.min(2.5, h * 0.03)
    }
    for rw in RW {
        let dx = axf(rw, x), dz = abs(z - rw.z), sw = rw.w * 1.9, sl = (rw.sl != nil && rw.sl! != 0) ? rw.sl! : rw.len * 0.58, bl = 110.0
        if dx < sw + bl && dz < sl + bl {
            let ux = Swift.max(0, dx - sw) / bl, uz = Swift.max(0, dz - sl) / bl, t = Swift.min(1, (ux * ux + uz * uz).squareRoot()), s = t * t * (3 - 2 * t)
            h = rw.el * (1 - s) + h * s
        }
    }
    for a0 in ARW {
        var list: [(Double, Double, Double, Double, Double, Double, Double)] = []   // x,z,sh,ch,w,len,el
        list.append((a0.x, a0.z, a0.sh, a0.ch, a0.w, a0.len, a0.el))
        if let t = a0.tx { list.append((t.x, t.z, t.sh, t.ch, t.w, t.len, t.el)) }
        for a in list {
            let dx = x - a.0, dz = z - a.1, al = abs(dx * a.2 + dz * a.3), ac = abs(dx * a.3 - dz * a.2), sw = a.4 * 1.9, sl = a.5 * 0.58, bl = 110.0
            if ac < sw + bl && al < sl + bl {
                let ux = Swift.max(0, ac - sw) / bl, uz = Swift.max(0, al - sl) / bl, t = Swift.min(1, (ux * ux + uz * uz).squareRoot()), s = t * t * (3 - 2 * t)
                h = a.6 * (1 - s) + h * s
            }
        }
    }
    return h
}
func platAt(_ x: Double, _ z: Double, _ m: Double) -> Bool {
    for r in RW {
        let u = (x - r.x) * r.ts
        if u > -60 - m && u < 860 + r.xr + m && abs(z - r.z) < r.len / 2 + m + 60 { return true }
    }
    return false
}
func rwAt(_ x: Double, _ z: Double, _ m: Double) -> Rwy? {
    for rw in RWA { if abs(x - rw.x) <= rw.w / 2 + m && abs(z - rw.z) <= rw.len / 2 + m { return rw } }
    for a in ARW {
        let dx = x - a.x, dz = z - a.z, al = dx * a.sh + dz * a.ch, ac = dx * a.ch - dz * a.sh
        if abs(ac) <= a.w / 2 + m && abs(al) <= a.len / 2 + m { return a }
    }
    return nil
}

/* ===== 도로망 데이터: 도시·공항 연결, 바다/산/활주로 구간은 끊김 ===== */
func inCity(_ x: Double, _ z: Double, _ m: Double) -> Bool {
    return CITY.contains { abs(x - $0[0]) < $0[2] + m && abs(z - $0[1]) < $0[3] + m }
}
final class Road { var p: [[Double]] = []; var w = 0.0 }
var ROADS: [Road] = []
var VIL: [[Double]] = []
let _roadInit: Bool = {
    _ = _worldInit
    func okV(_ x: Double, _ z: Double, _ m: Double) -> Bool {
        let y = terrain(x, z)
        return y > 2.5 && y < 4 && cityD(x, z) > m && rwAt(x, z, m + 150) == nil && !platAt(x, z, m)
    }
    // 마을 52 + 도시 외곽 주거지 40
    var t = 0
    while t < 150000 && VIL.count < 280 {
        defer { t += 1 }
        let sub = VIL.count >= 150
        var x: Double, z: Double
        if sub {
            let c = CITY[Int(toInt32(srng() * Double(CITY.count)))], a = srng() * 6.2832
            x = c[0] + cos(a) * (c[2] + 300 + srng() * 1100); z = c[1] + sin(a) * (c[3] + 300 + srng() * 1100)
        } else {
            x = 500 + (srng() - 0.5) * 27500; z = -5750 + (srng() - 0.5) * 29500
        }
        if okV(x, z, 160) && okV(x + 70, z + 50, 160) && okV(x - 70, z - 50, 160) && VIL.allSatisfy({ hypot($0[0] - x, $0[1] - z) > (sub ? 420 : 1100) }) {
            VIL.append([x, z, sub ? 1 : 0])
        }
    }
    var RN: [[Double]] = []
    for c in CITY { RN.append([c[0], c[1], 0]) }
    for (i, rw) in RW.enumerated() { RN.append([rw.x + (i != 0 ? -1 : 1) * 175, rw.z - 220, 0]) }
    let NH = RN.count
    for v in VIL { RN.append([v[0], v[1], 1]) }
    var E = OrderedMap<String, [Int]>()
    func add(_ i: Int, _ j: Int) { E[String(Swift.min(i, j)) + "-" + String(Swift.max(i, j))] = [i, j] }
    func dd(_ i: Int, _ j: Int) -> Double { return hypot(RN[i][0] - RN[j][0], RN[i][1] - RN[j][1]) }
    do {
        var inT = [0]
        var rest = (0..<RN.count).filter { $0 != 0 }
        while !rest.isEmpty {
            var bi = -1, bj = -1, bd = 1e18
            for j in rest { for i in inT { let d = dd(i, j); if d < bd { bd = d; bi = i; bj = j } } }
            add(bi, bj); inT.append(bj); rest.removeAll { $0 == bj }
        }
    }
    for i in 0..<NH {
        let l = RN.indices.map { j in (j, dd(i, j)) }.filter { $0.0 < NH && $0.0 != i }.jsSorted { $0.1 - $1.1 }
        for q in l.prefix(2) { add(i, q.0) }
    }
    for (i, _) in RN.enumerated() where i >= NH {
        let l = RN.indices.map { j in (j, dd(i, j)) }.filter { $0.0 != i }.jsSorted { $0.1 - $1.1 }
        for (j, d) in l.prefix(2) { if d < 3200 { add(i, j) } }
    }
    // 지형을 따라 흐르는 경로: 가로 오프셋을 비터비로 골라 급경사·물·산을 피함
    func route(_ A: [Double], _ B: [Double]) -> [[Double]] {
        let d = hypot(B[0] - A[0], B[1] - A[1]), n = Swift.max(4, Int(ceil(d / 30))), ex = (B[0] - A[0]) / d, ez = (B[1] - A[1]) / d
        let O: [Double] = [-90, -60, -30, 0, 30, 60, 90], M = O.count
        var cs: [[[Double]]] = [], bk: [[Int]] = []
        for s in 0...n {
            let u = Double(s) / Double(n), env = Swift.min(1, sin(u * Double.pi) * Swift.min(3, d / 400))
            var row: [[Double]] = []
            for o in O {
                let k = o * env, x = A[0] + (B[0] - A[0]) * u - ez * k, z = A[1] + (B[1] - A[1]) * u + ex * k
                row.append([x, z, terrain(x, z), k])
            }
            cs.append(row)
        }
        var cost = [Double](repeating: 0, count: M)
        if n >= 1 {
            for s in 1...n {
                var nc: [Double] = [], bb: [Int] = []
                for m in 0..<M {
                    let q = cs[s][m]
                    let pen = (q[2] < 2.2 ? 500.0 : q[2] > 40 ? 300.0 : 0.0) + (q[2] > 14 ? (q[2] - 14) * 3 : 0)
                    var best = 1e18, bi = 0
                    for p in 0..<M {
                        let r = cs[s - 1][p], c = cost[p] + abs(q[2] - r[2]) * 14 + abs(q[3] - r[3]) * 1.6
                        if c < best { best = c; bi = p }
                    }
                    nc.append(best + pen); bb.append(bi)
                }
                cost = nc; bk.append(bb)
            }
        }
        var m = cost.firstIndex(of: cost.min()!)!
        var idx = [Int](repeating: 0, count: n + 1)
        var s = n
        while s >= 0 { idx[s] = m; if s > 0 { m = bk[s - 1][m] }; s -= 1 }
        var pts: [[Double]] = idx.enumerated().map { (s, m) in [cs[s][m][0], cs[s][m][1]] }
        for _ in 0..<9 {
            let src = pts
            pts = src.enumerated().map { (i, p) in (i == 0 || i == n) ? p : [(src[i - 1][0] + 2 * p[0] + src[i + 1][0]) / 4, (src[i - 1][1] + 2 * p[1] + src[i + 1][1]) / 4] }
        }
        return pts
    }
    E.forEach { (ij, _) in
        let i = ij[0], j = ij[1]
        let A = RN[i], B = RN[j]
        if hypot(A[0] - B[0], A[1] - B[1]) < 60 { return }
        let w = (A[2] != 0 || B[2] != 0) ? 7.0 : 11.5
        var cur: [[Double]] = []
        var py: Double? = nil
        func flush() {
            if cur.count > 6 { let r = Road(); r.p = cur; r.w = w; ROADS.append(r) }
            cur = []; py = nil
        }
        for pt in route(A, B) {
            let x = pt[0], z = pt[1]
            let y = terrain(x, z)
            if (A[2] != 0 && hypot(x - A[0], z - A[1]) < 16) || (B[2] != 0 && hypot(x - B[0], z - B[1]) < 16) { continue }
            if y > 1.9 && y < 40 && rwAt(x, z, 70) == nil && !platAt(x, z, 40) && !inCity(x, z, 15) && (py == nil || abs(y - py!) < 6.5) { cur.append([x, z, y]); py = y }
            else { flush() }
        }
        flush()
    }
    return true
}()
var RDK: Set<String> = {
    _ = _roadInit
    var s = Set<String>()
    for r in ROADS { for p in r.p { s.insert(String(Int(floor(p[0] / 40))) + "," + String(Int(floor(p[1] / 40)))) } }
    return s
}()
func onRoad(_ x: Double, _ z: Double, _ m: Double) -> Bool {
    let a = Int(floor((x - m - 6) / 40)), b = Int(floor((x + m + 6) / 40)), c = Int(floor((z - m - 6) / 40)), d = Int(floor((z + m + 6) / 40))
    if a > b || c > d { return false }
    for i in a...b { for j in c...d { if RDK.contains(String(i) + "," + String(j)) { return true } } }
    return false
}
