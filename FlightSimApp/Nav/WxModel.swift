// js/06-wx-path.js (1/2): 기상 시스템(WX), 활주로 이름/배정, 기상 브리핑, 경사 활주로(ARW) 유도로, 활주로 횡단
// 기상 값은 모두 시뮬레이터가 생성한 가상 데이터 (실제 기상 아님).
import Foundation

let D2R = Double.pi / 180, R2D = 180 / Double.pi
func wrap360(_ h: Double) -> Double { return jsMod(jsMod(h, 360) + 360, 360) }
func dAng(_ a: Double, _ b: Double) -> Double { return jsMod(a - b + 540, 360) - 180 }
func wxHash(_ s: String) -> Double {
    var h: UInt32 = 2166136261
    for u in s.utf16 { h ^= UInt32(u); h = h &* 16777619 }
    return Double(h) / 4294967296
}
func hdgOf(_ x: Double, _ z: Double) -> Double { return wrap360(atan2(x, -z) * R2D) }
/// String(Math.round(d/10)*10%360||360).padStart(3,'0')
func wxH10(_ d: Double) -> String { var v = jsMod(Double(jsRound(d / 10)) * 10, 360); if v == 0 { v = 360 }; return padStart(jsNumberString(v), 3, "0") }
func isARW(_ r: Rwy) -> Bool { return ARW.contains(where: { $0 === r }) }

let WX_MODES = ["auto", "calm", "light", "strong", "cross"]
let WX_MODE_KO = ["auto": "자동", "calm": "무풍", "light": "약풍", "strong": "강풍", "cross": "강한 측풍"]
struct WxSurf { var dir: Double, kt: Double, gust: Double, ap: Int, el: Double }
struct WxComp { var hw: Double, xw: Double, xg: Double }
struct WxAt { var x: Double, z: Double, gust: Double }
struct WxObs { var s: WxSurf, tC: Int, dew: Int, qnh: Int, vis: Int, cl: [(String, Int)], letter: String, time: String
    var wxEn: String? = nil, wxKo: String? = nil, wx: String? = nil }
struct LastDep { var rw: Rwy; var name: String; var ap: Int }
struct ReqRwy { var name: String; var ap: Int; var t: Double }

final class WXT {
    var mode: String = { let m = lsG("sim_wx_mode"); return m != nil && WX_MODES.contains(m!) ? m! : "auto" }()
    var mx = 0.0, mz = 0.0      // 마지막 물리 스텝의 평균 바람(경계층 감쇠 적용, m/s, 바람이 불어가는 방향)
    var reqRwy: ReqRwy? = nil, lastDep: LastDep? = nil
    var ko: [String: String] = [:], koKeys: [String] = []
    var _c: [Int: (tb: Int, v: WxSurf)] = [:], sockC: [ObjectIdentifier: (wt: Double, wy: Double?)] = [:]
    let SEEDK = jsNumberString(SEED)
    func setMode(_ m: String) {
        mode = WX_MODES.contains(m) ? m : "auto"; lsS("sim_wx_mode", mode); _c = [:]; T.viewRev = Double(Int(T.viewRev) + 1)
        toast("바람: " + (WX_MODE_KO[mode] ?? "") + " — " + phraseKo(surface(T.airport)), "g")
        if st != nil && !NPL.isEmpty { routeSet() }
    }
    func cycle() { setMode(WX_MODES[(WX_MODES.firstIndex(of: mode)! + 1) % WX_MODES.count]) }
    /// 82-net-sync 가 참가자 쪽에서 방장 시각축으로 바꾼다 (원본: WX.t=function)
    var tHook: () -> Double = { performanceNow() / 1000 }
    func t() -> Double { return tHook() }
    // 공항 지상풍 (from 방위, kt, 돌풍 kt) — 시드 기반, 천천히 변화
    func surface(_ ap0: Int?) -> WxSurf {
        let ap = ap0 ?? 0; let tb = Int((t() * 2).rounded(.down))
        if let ck = _c[ap], ck.tb == tb { return ck.v }
        let v = _surf(ap); _c[ap] = (tb: tb, v: v); return v
    }
    func _surf(_ ap: Int) -> WxSurf {
        let r = ap >= 0 && ap < RW.count ? RW[ap] : RW[0], k = SEEDK + ":" + String(ap), t = self.t(), m = mode
        let base = 200 + wxHash(SEEDK + "wd") * 140, loc = (wxHash(k + "d") - 0.5) * 30
        var dir = 0.0, kt = 0.0, g = 0.0
        if m == "calm" { dir = base; kt = 0 }
        else if m == "light" { dir = base + loc; kt = 8 }
        else if m == "strong" { dir = base + loc + 8 * sin(t / 500); kt = 24 + 2 * sin(t / 170); g = 34 }
        else if m == "cross" { dir = (wxHash(SEEDK + "xc") < 0.5 ? 270 : 90) + loc * 0.3; kt = 22; g = 28 }
        else {
            dir = base + loc + 18 * sin(t / 700 + wxHash(k) * 6)
            let k1: Double = 4 + wxHash(SEEDK + "ws") * 10, k2: Double = 0.85 + wxHash(k + "s") * 0.3
            kt = Swift.max(0, k1 * k2 + 3 * sin(t / 430 + 1))
            let gu = wxHash(k + "g") > 0.55 && kt > 8; g = gu ? Double(jsRound(kt + 6 + 3 * sin(t / 90))) : 0
        }
        kt = Swift.max(0, kt); return WxSurf(dir: wrap360(dir), kt: kt, gust: g > kt + 4 ? g : 0, ap: ap, el: r.el)
    }
    // 위치별 바람: 공항 지상풍을 거리 가중 보간 + 고도 증가(풍속↑ · 우편향)
    func at(_ x: Double, _ y: Double, _ z: Double) -> WxAt {
        var sx = 0.0, sz = 0.0, sw = 0.0, gs = 0.0
        for i in 0..<RW.count {
            let r = RW[i], s = surface(i), d = hypot(x - r.x, z - r.z, 0), w = 1 / (d * d + 4e6)
            sx += w * -sin(s.dir * D2R) * s.kt; sz += w * cos(s.dir * D2R) * s.kt; sw += w; gs += w * (s.gust != 0 ? s.gust - s.kt : 0)
        }
        sx /= sw; sz /= sw; gs /= sw
        let h = Swift.max(0, y), f = 1 + 1.3 * Swift.min(h, 4000) / 4000, vr = 25 * Swift.min(h, 3000) / 3000 * D2R, c = cos(vr), s2 = sin(vr)
        // 우편향(veer): 바람 방향이 고도와 함께 시계 방향으로 회전
        let rx = sx * c - sz * s2, rz = sx * s2 + sz * c, K = 0.5144 * f
        return WxAt(x: rx * K, z: rz * K, gust: gs * 0.5144)
    }
    // 물리 스텝용 (기존 경계층 감쇠 wk 그대로 사용 → 지상 조작·착지 동작 변화 없음)
    func vec(_ out: V3, _ p: V3, _ tn: Double, _ agl: Double, _ wk: Double) -> V3 {
        let w = at(p.x, p.y, p.z), gf = 1 + Swift.min(1.5, w.gust / 6)
        mx = w.x * wk; mz = w.z * wk
        let vx: Double = w.x + (sin(tn * 0.7) * 1.5 + sin(tn * 2.3)) * gf, vy: Double = sin(tn * 1.9) * 0.8 * gf, vz: Double = w.z + sin(tn * 1.1) * gf
        return out.set(vx, vy, vz).multiplyScalar(wk)
    }
    func sockYaw(_ q: (g: Group, ph: Double)) -> Double {
        let t = self.t(), id = ObjectIdentifier(q.g)
        if let c = sockC[id], c.wt != 0, t - c.wt < 1, let wy = c.wy { return wy }
        var cur = sockC[id] ?? (wt: 0, wy: nil); cur.wt = t
        let p = q.g.position, w = at(p.x, 0, p.z), s = hypot(w.x, w.z, 0)
        if s > 0.4 || cur.wy == nil { cur.wy = s > 0.4 ? atan2(-w.x, -w.z) : -Double.pi / 2 }
        sockC[id] = cur; return cur.wy!
    }
    func comp(_ s: WxSurf, _ rwHdg: Double) -> WxComp {
        let a = (s.dir - rwHdg) * D2R
        return WxComp(hw: s.kt * cos(a), xw: s.kt * sin(a), xg: (s.gust != 0 ? s.gust : s.kt) * abs(sin(a)))
    }
    func windPhrase(_ ap: Int) -> String {
        let s = surface(ap); if s.kt < 3 { return "wind calm" }
        return "wind " + wxH10(s.dir) + " at " + jsNumberString(jsRound(s.kt)) + (s.gust != 0 ? " gusting " + jsNumberString(jsRound(s.gust)) : "")
    }
    func phraseKo(_ s: WxSurf) -> String {
        if s.kt < 3 { return "바람 잔잔" }
        return wxH10(s.dir) + "° " + jsNumberString(jsRound(s.kt)) + "kt" + (s.gust != 0 ? " 돌풍 " + jsNumberString(jsRound(s.gust)) + "kt" : "")
    }
    // 가상 관측값 (시드 생성 — 실제 기상 아님)
    lazy var obs: (Int) -> WxObs = { [unowned self] ap in self.obsBase(ap) }
    func obsBase(_ ap: Int) -> WxObs {
        let s = surface(ap), k = SEEDK + ":o:" + String(ap), h = SKT.h, el = s.el
        let tC = Int(jsRound(15 + 7 * sin((h - 9) / 24 * 2 * Double.pi) + (wxHash(k + "t") - 0.5) * 6 - el * 0.0065))
        let dew = tC - Int(jsRound(3 + wxHash(k + "dp") * 7))
        let q1: Double = 1003 + wxHash(SEEDK + "q") * 18, q2: Double = (wxHash(k + "q") - 0.5) * 4 + 1.5 * sin(t() / 900)
        let qnh = Int(jsRound(q1 + q2))
        let vis = mode == "strong" ? 8 : mode == "cross" ? 9 : 10; var cl: [(String, Int)] = []
        let c1 = wxHash(k + "c1"), c2 = wxHash(k + "c2")
        if c1 > 0.25 { cl.append((c1 > 0.75 ? "scattered" : "few", Int(jsRound((2 + c1 * 3) * 10)) * 100)) }
        if c2 > 0.5 { cl.append((c2 > 0.85 ? "broken" : "scattered", Int(jsRound((6 + c2 * 4) * 10)) * 100)) }
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ"), li = (Int(h.rounded(.down)) + ap * 3 + WX_MODES.firstIndex(of: mode)! * 5) % 26
        let hh = padStart(String(Int(h.rounded(.down))), 2, "0"), mm = padStart(String(Int((jsMod(h, 1) * 60 / 10).rounded(.down)) * 10), 2, "0")
        return WxObs(s: s, tC: tC, dew: dew, qnh: qnh, vis: vis, cl: cl, letter: String(letters[li]), time: hh + mm)
    }
    lazy var metar: (Int) -> String = { [unowned self] ap in self.metarBase(ap) }
    func metarBase(_ ap: Int) -> String {
        let o = obs(ap), s = o.s
        let w = s.kt < 3 ? "00000KT" : wxH10(s.dir) + padStart(jsNumberString(jsRound(s.kt)), 2, "0") + (s.gust != 0 ? "G" + jsNumberString(jsRound(s.gust)) : "") + "KT"
        let cm: [String: String] = ["few": "FEW", "scattered": "SCT", "broken": "BKN", "overcast": "OVC"]
        var cs: [String] = []; for q in o.cl { cs.append((cm[q.0] ?? "undefined") + padStart(jsNumberString(Double(q.1) / 100), 3, "0")) }
        let c = !o.cl.isEmpty ? cs.joined(separator: " ") : "NSC"
        func tf(_ v: Int) -> String { return (v < 0 ? "M" : "") + padStart(String(abs(v)), 2, "0") }
        let sn = ap >= 0 && ap < RW.count ? RW[ap].sn : "undefined"
        return sn + " " + o.time + "Z " + w + " " + (o.vis >= 10 ? "9999" : String(o.vis * 1000)) + " " + c + " " + tf(o.tC) + "/" + tf(o.dew) + " Q" + String(o.qnh)
    }
}
var WX: WXT? = nil

/* ============================ 2) 활주로 이름 · 바람 기반 배정 ============================ */
func nameNum(_ h: Double) -> String { var n = Int(jsRound(h / 10)) % 36; if n == 0 { n = 36 }; return padStart(String(n), 2, "0") }
struct ARWNames { var fwd: String? = nil, back: String? = nil }
var ARWN: [ObjectIdentifier: ARWNames] = [:]   // ARW 객체 → {fwd: 이름(sh,ch 방향), back: 이름}
func nameARW() {
    struct GE { var a: Rwy; var sg: Double; var n: String; var off: Double }
    var grp: [String: [GE]] = [:]
    for a in ARW { for sg in [1.0, -1.0] {
        let h = hdgOf(a.sh * sg, a.ch * sg), n = nameNum(h), key = a.p!.id + ":" + n, rgt = [cos(h * D2R), sin(h * D2R)]
        grp[key, default: []].append(GE(a: a, sg: sg, n: n, off: a.x * rgt[0] + a.z * rgt[1]))
    } }
    for (_, g0) in grp {
        let g = g0.enumerated().sorted { $0.element.off != $1.element.off ? $0.element.off < $1.element.off : $0.offset < $1.offset }.map { $0.element }
        let suf: [String] = g.count == 1 ? [""] : g.count == 2 ? ["L", "R"] : ["L", "C", "R"]
        for (i, q) in g.enumerated() {
            var o = ARWN[ObjectIdentifier(q.a)] ?? ARWNames()
            let nm = q.n + (i < suf.count ? suf[i] : "")
            if q.sg > 0 { o.fwd = nm } else { o.back = nm }
            ARWN[ObjectIdentifier(q.a)] = o
        }
    }
}
func arwDirName(_ a: Rwy, _ dx: Double, _ dz: Double) -> String? { let o = ARWN[ObjectIdentifier(a)] ?? ARWNames(); return (dx * a.sh + dz * a.ch) >= 0 ? o.fwd : o.back }
func rwHdg(_ rw: Rwy, _ name: String) -> Double {
    if isARW(rw) { let o = ARWN[ObjectIdentifier(rw)] ?? ARWNames(); return name == o.fwd ? hdgOf(rw.sh, rw.ch) : hdgOf(-rw.sh, -rw.ch) }
    return name.hasPrefix("36") ? 360 : 180
}
struct DepC { var rw: Rwy, north: Bool, name: String, kind: String, len: Double, hdg: Double; var hw = 0.0, xw = 0.0, xg = 0.0 }
var _nameBase: ((Rwy?, Bool) -> String)! = nil
var _depBase: ((Int, Int) -> RwyPick)! = nil
// 출발 활주로 후보 (택싱 진입점이 있는 방향만)
func depCands(_ ap: Int) -> [DepC] {
    var out: [DepC] = []; guard ap >= 0 && ap < RW.count else { return out }; let a = RW[ap]
    let sup = NET.aps.contains(ap)
    func has(_ n: String) -> Bool { return !sup || !(NET.entries[String(ap) + ":" + n] ?? []).isEmpty }
    for north in [true, false] { let n = _nameBase(a, north); if has(n) { out.append(DepC(rw: a, north: north, name: n, kind: "main", len: a.len, hdg: north ? 360 : 180)) } }
    if let r2 = RWA.first(where: { $0.p === a }) { for north in [true, false] { let n = _nameBase(r2, north); if has(n) { out.append(DepC(rw: r2, north: north, name: n, kind: "rw2", len: r2.len, hdg: north ? 360 : 180)) } } }
    for r in ARW where r.p === a {
        let o = ARWN[ObjectIdentifier(r)] ?? ARWNames()
        for (nn, sg) in [(o.fwd, 1.0), (o.back, -1.0)] {
            if let n = nn, !n.isEmpty, sup, has(n) { let h = hdgOf(r.sh * sg, r.ch * sg); out.append(DepC(rw: r, north: cos(h * D2R) > 0, name: n, kind: "arw", len: r.len, hdg: h)) }
        }
    }
    return out
}
let XW_LIM = 20.0, TW_LIM = 5.0

/* ============================ 3) 기상 브리핑 요청 (WX_BRIEF) ============================ */
func cloudTxt(_ o: WxObs) -> String { return !o.cl.isEmpty ? o.cl.map { $0.0 + " " + String($0.1) + " feet" }.joined(separator: ", ") : "no significant cloud" }
func cloudKo(_ o: WxObs) -> String {
    let m = ["few": "구름 조금", "scattered": "구름 산재", "broken": "구름 많음", "overcast": "구름 덮임"]
    return !o.cl.isEmpty ? o.cl.map { (m[$0.0] ?? "undefined") + " " + String($0.1) + "ft" }.joined(separator: ", ") : "유의 구름 없음"
}
func xwTxt(_ s: WxSurf, _ h: Double) -> (String, String) {
    let c = WX!.comp(s, h); if s.kt < 3 { return ("", "") }
    let x = Int(jsRound(abs(c.xw))), hw = Int(jsRound(c.hw))
    var en = "", ko = ""
    if x >= 3 { en += ", crosswind " + String(x) + " knots from the " + (c.xw > 0 ? "right" : "left"); ko += ", " + (c.xw > 0 ? "우" : "좌") + "측풍 " + String(x) + "kt" }
    if hw < -1 { en += ", tailwind " + String(-hw) + " knots"; ko += ", 배풍 " + String(-hw) + "kt" }
    return (en, ko)
}
func AC_DST() -> Int? { return st != nil ? ATCAC.dstIx() : nil }
func briefing(_ destOnly: Bool) -> (en: String, ko: String) {
    let ok = st != nil, air = ok && st.air, ap = T.airport, dst = AC_DST(); var en = "", ko = ""
    func part(_ i: Int, _ isDep: Bool) -> (en: String, ko: String) {
        let o = WX!.obs(i), s = o.s, w = WX!.windPhrase(i), nm = i >= 0 && i < RW.count ? RW[i].sn : "undefined"
        var rw = "", rh = 0.0
        if isDep { let d = RWY.departure(i, dst ?? -1); rw = d.name; rh = rwHdg(d.rw, d.name) } else { rw = _nameBase(RW[i], true); rh = 360 }
        let xw = xwTxt(s, rh)
        var e = nm + " information " + o.letter + ", time " + o.time + ", " + w + ", visibility " + (o.vis >= 10 ? "10 kilometers or more" : String(o.vis) + " kilometers")
        e += (o.wxEn != nil && !o.wxEn!.isEmpty ? ", " + o.wxEn! : "") + ", " + cloudTxt(o) + ", temperature " + String(o.tC) + ", dewpoint " + String(o.dew) + ", QNH " + String(o.qnh)
        e += ", " + (isDep ? "departure" : "expect") + " runway " + rw + xw.0
        var k = nm + " 정보 " + o.letter + " (" + o.time + "Z): " + WX!.phraseKo(s) + ", 시정 " + (o.vis >= 10 ? "10km 이상" : String(o.vis) + "km")
        k += (o.wxKo != nil && !o.wxKo!.isEmpty && o.wx != "CLR" ? ", " + o.wxKo! : "") + ", " + cloudKo(o) + ", 기온 " + String(o.tC) + "° / 이슬점 " + String(o.dew) + "°, QNH " + String(o.qnh)
        k += ", " + (isDep ? "출발" : "예상") + " 활주로 " + rw + xw.1
        return (e, k)
    }
    if !air && !destOnly {
        let a = part(ap, true); en = a.en; ko = a.ko
        if let d = dst, d != ap { let b = part(d, false); en += ". Destination " + b.en; ko += ". 목적지 " + b.ko }
    } else {
        let b = part(dst ?? ap, false); en = b.en; ko = b.ko
        if air {
            let p = P.position, w = WX!.at(p.x, p.y, p.z), spd = jsRound(hypot(w.x, w.z, 0) / 0.5144), fr = wrap360(hdgOf(-w.x, -w.z))
            en += ". Wind at your altitude " + wxH10(fr) + " at " + jsNumberString(spd); ko += ". 현재 고도 바람 " + wxH10(fr) + "° " + jsNumberString(spd) + "kt"
        }
    }
    return (en + ".", ko + " (시뮬레이터 생성 기상)")
}

/* ============================ 4) 경사 활주로(ARW) 유도로 + 활주로 횡단 ============================ */
struct ARWSupE { var ap: Int, dep: String, conn: String, cross: [String] }
var ARWSUP: [String: ARWSupE] = [:]
func buildARW() {
    let pv = MeshStandardMaterial(["color": 0x3b3f45, "roughness": 0.95]), yl = MeshBasicMaterial(["color": 0xfacc15])
    struct Best { var e: TEdge; var u: Double; var d: Double; var x: Double; var z: Double }
    struct StopP { var s: Double; var n: TNode; var cross: String? = nil; var pair: String? = nil }
    struct Xs { var r: Rwy; var s0: Double; var s1: Double = 0 }
    for (ap, rw) in RW.enumerated() {
        if !NET.aps.contains(ap) { continue }
        let list = ARW.filter { $0.p === rw }; if list.isEmpty { continue }
        let el = NET.el[ap] ?? rw.el, B = mkB(ap, { x, z in [x, z] }, el)
        var lanes = TAXI_EDGES.filter { $0.ap == ap && !$0.closed && ($0.runwayEntry ?? "").isEmpty && $0.pts.count == 2 }
        let rws = RWA.filter { $0 === rw || $0.p === rw}
        func inRw(_ x: Double, _ z: Double) -> Rwy? { return rws.first(where: { abs(x - $0.x) <= $0.w / 2 && abs(z - $0.z) <= $0.len / 2 }) }
        for (k, a) in list.enumerated() {
            guard let t = a.tx else { continue }; let nm = "W" + String(k + 1)
            // (1) 유도로망 연결점 J: H(hx,hz) 위의 직선 간선, 없으면 hz를 지나는 가장 가까운 세로 유도로
            var best: Best? = nil
            for e in lanes {
                let p0 = e.pts[0], p1 = e.pts[1], dx = p1[0] - p0[0], dz = p1[1] - p0[1], L2 = dx * dx + dz * dz; if L2 < 1 { continue }
                let u = ((t.hx - p0[0]) * dx + (t.hz - p0[1]) * dz) / L2; if u < 0 || u > 1 { continue }
                let d = hypot(t.hx - p0[0] - dx * u, t.hz - p0[1] - dz * u, 0)
                if d < 30 && (best == nil || d < best!.d) { best = Best(e: e, u: u, d: d, x: p0[0] + dx * u, z: p0[1] + dz * u) }
            }
            if best == nil {
                for e in lanes {
                    let p0 = e.pts[0], p1 = e.pts[1]; if abs(p1[0] - p0[0]) > 1 { continue }
                    let z0 = Swift.min(p0[1], p1[1]), z1 = Swift.max(p0[1], p1[1]); if t.hz < z0 || t.hz > z1 { continue }
                    let d = abs(p0[0] - t.hx)
                    if best == nil || d < best!.d { best = Best(e: e, u: (t.hz - p0[1]) / (p1[1] - p0[1]), d: d, x: p0[0], z: t.hz) }
                }
            }
            guard let bst = best else { NET.whyS[String(ap) + ":" + a.id] = "연결 유도로 없음"; continue }
            let e = bst.e, nf = NODE[e.from]!, nt = NODE[e.to]!; var J: TNode
            if hypot(bst.x - nf.x, bst.z - nf.z, 0) < 4 { J = nf } else if hypot(bst.x - nt.x, bst.z - nt.z, 0) < 4 { J = nt }
            else {
                J = B.node(bst.x, bst.z, NodeOpt(taxiwayName: (e.taxiwayName ?? "null") + "/" + nm)); e.closed = true; NET.closedWhy[e.id] = "ARW 연결로 분기점에서 분할"
                if let i = lanes.firstIndex(where: { $0 === e }) { lanes.remove(at: i) }
                let e1 = B.edge(nf, J, e.taxiwayName, EdgeOpt(direction: e.direction)), e2 = B.edge(J, nt, e.taxiwayName, EdgeOpt(direction: e.direction)); lanes.append(e1); lanes.append(e2)
            }
            // (2) 경로 폴리라인 J → H → 활주로 끝(e)
            let ea = [a.x + a.sh * a.len / 2, a.z + a.ch * a.len / 2], eb = [a.x - a.sh * a.len / 2, a.z - a.ch * a.len / 2]
            let tE = hypot(ea[0] - t.hx, ea[1] - t.hz, 0) < hypot(eb[0] - t.hx, eb[1] - t.hz, 0) ? ea : eb
            var PL: [[Double]] = [[J.x, J.z]]; if hypot(J.x - t.hx, J.z - t.hz, 0) > 3 { PL.append([t.hx, t.hz]) }; PL.append(tE)
            var cum: [Double] = [0]; for i in 1..<PL.count { cum.append(cum[i - 1] + hypot(PL[i][0] - PL[i - 1][0], PL[i][1] - PL[i - 1][1], 0)) }
            let LL = cum[cum.count - 1]
            func at(_ s: Double) -> [Double] {
                var i = 1
                while i < PL.count { if s <= cum[i] || i == PL.count - 1 { let dd = cum[i] - cum[i - 1]; let u = (s - cum[i - 1]) / (dd != 0 ? dd : 1); return [PL[i - 1][0] + (PL[i][0] - PL[i - 1][0]) * u, PL[i - 1][1] + (PL[i][1] - PL[i - 1][1]) * u] }; i += 1 }
                return PL[PL.count - 1]
            }
            func slice(_ s0: Double, _ s1: Double) -> [[Double]] {
                var o = [at(s0)]; if PL.count > 2 { for i in 1..<(PL.count - 1) where cum[i] > s0 && cum[i] < s1 { o.append(PL[i]) } }; o.append(at(s1)); return o
            }
            // (3) 횡단 활주로 구간 (2m 간격 검사)
            var xs: [Xs] = []; var cur: Xs? = nil; var s = 0.0
            while s <= LL { let q = at(s), r = inRw(q[0], q[1]); if let r = r, cur == nil { cur = Xs(r: r, s0: s) }; if r == nil, var c = cur { c.s1 = s; xs.append(c); cur = nil }; s += 2 }
            if var c = cur { c.s1 = LL; xs.append(c) }
            var st0: [StopP] = [StopP(s: 0, n: J)]
            for c in xs {
                let sI = Swift.max(4, c.s0 - 45), sO = Swift.min(LL - 90, c.s1 + 45), cn = RWY_NAME(c.r), pair = cn.n + "/" + cn.s, qi = at(sI), qo = at(sO)
                let hi = B.node(qi[0], qi[1], NodeOpt(type: "crossHold", taxiwayName: nm, crossing: cn.n)), ho = B.node(qo[0], qo[1], NodeOpt(type: "crossHold", taxiwayName: nm, crossing: cn.n))
                st0.append(StopP(s: sI, n: hi, cross: cn.n, pair: pair)); st0.append(StopP(s: sO, n: ho))
            }
            let dep = arwDirName(a, a.x - tE[0], a.z - tE[1]) ?? "undefined", opp = arwDirName(a, -(a.x - tE[0]), -(a.z - tE[1])) ?? "undefined", rs = dep + "/" + opp, sH = LL - 75, qh = at(sH)
            let H = B.node(qh[0], qh[1], NodeOpt(type: "hold", holdShort: true, taxiwayName: nm, runwayEntry: rs)), R = B.node(tE[0], tE[1], NodeOpt(type: "runway", taxiwayName: "RWY", runwayEntry: rs))
            st0.append(StopP(s: sH, n: H))
            for i in 0..<(st0.count - 1) {
                let p = st0[i], q = st0[i + 1]; if q.s - p.s < 1 { continue }
                var o = EdgeOpt(pts: slice(p.s, q.s)); if let c = p.cross { o.crossing = c }
                let ed = B.edge(p.n, q.n, nm, o); if let c = p.cross { ed.crossing = c; ed.crossPair = p.pair }
            }
            _ = B.edge(H, R, nm, EdgeOpt(pts: slice(sH, LL), direction: "oneway", runwayEntry: rs))
            B.entry(dep, H.id, nm, a.len, 0); ARWSUP[a.id] = ARWSupE(ap: ap, dep: dep, conn: nm, cross: xs.map { RWY_NAME($0.r).n })
            // (4) 기존 포장이 없는 연결 구간(J→H)만 포장·중앙선 추가 (+ 지면 판정 PVR)
            if PL.count == 3 {
                let p0 = PL[0], p1 = PL[1], dx = p1[0] - p0[0], dz = p1[1] - p0[1], l = hypot(dx, dz, 0), cx = (p0[0] + p1[0]) / 2, cz = (p0[1] + p1[1]) / 2, th = atan2(dx, dz)
                let g1 = PlaneGeometry(24, l + 24); g1.rotateX(-Double.pi / 2); let g2 = PlaneGeometry(0.8, l); g2.rotateX(-Double.pi / 2)
                let m1 = Mesh(g1, pv), m2 = Mesh(g2, yl)
                m1.position.set(cx, el + 0.065, cz); m2.position.set(cx, el + 0.1, cz); m1.rotation.y = th; m2.rotation.y = th; m1.receiveShadow = true; S.add(m1, m2)
                var q = 0.0; while q <= l { let x = p0[0] + dx * q / l, z = p0[1] + dz * q / l; PVR.append([x - 16, x + 16, z - 16, z + 16]); q += 24 }
            }
        }
        for kk in Array(NET.entries.keys) { NET.entries[kk]!.sort { $0.tora > $1.tora } }
    }
}

// 경로 결과에 활주로 횡단 정보 추가 + 허가 문구에 "cross runway X"
var EMAP: [String: TEdge] = [:], EMAPn = -1
func emap() -> [String: TEdge] { if EMAPn != TAXI_EDGES.count { EMAP = Dictionary(TAXI_EDGES.map { ($0.id, $0) }, uniquingKeysWith: { _, b in b }); EMAPn = TAXI_EDGES.count }; return EMAP }
final class TaxiCrossT {
    func near() -> RouteCross? {
        let G0 = TaxiGuide; guard let r = G0.route, !r.crossings.isEmpty else { return nil }
        return r.crossings.first(where: { G0.s > $0.sIn - 60 && G0.s < $0.sOut + 40 && G0.lat < 35 })
    }
    func onCleared() -> Bool { return near() != nil }
    // 최종 정지선이 아직 멀고 횡단 구간 근처면 "활주로 대기(HOLD_SHORT)" 자동 판정을 막음
    func suppress() -> Bool {
        let G0 = TaxiGuide; guard let r = G0.route, !r.crossings.isEmpty else { return false }
        return (r.length - G0.s) > 150 && r.crossings.contains(where: { G0.s > $0.sIn - 120 && G0.s < $0.sOut + 60 })
    }
}
let TaxiCross = TaxiCrossT()

var wxLast = "", wxElInit = false, saidX = Set<String>()
let WIC = "<svg class=\"wxi\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\"><path d=\"M3 8h11a3 3 0 1 0-3-3\"/><path d=\"M3 12h16a3 3 0 1 1-3 3\"/><path d=\"M3 16h7\"/></svg>"
func wxRender() {
    guard let nt = document.getElementById("atcNt") else { return }; var el = document.getElementById("atcWx")
    if el == nil {
        let e = document.createElement("div"); e.id = "atcWx"; e.className = "nt"; let au = document.getElementById("atcAu"), ref = au ?? nt
        ref.parent?.insertBefore(e, ref.nextSibling)
        e.addEventListener("click") { ev in
            guard let b = ev.target?.closest("button") else { return }; ev.stopPropagation()
            if b.dataset["k"] == "mode" { WX!.cycle() } else if b.dataset["k"] == "brief" { _ = A.request("WX_BRIEF", nil) }
        }
        el = e
    }
    let ap = T.airport, s = WX!.surface(ap), d: RwyPick? = RWY.departure(ap, AC_DST() ?? -1), air = st != nil && st.air
    let sn = ap >= 0 && ap < RW.count ? RW[ap].sn : "undefined"
    var line = "기상 " + sn + " " + WX!.phraseKo(s) + " · QNH " + String(WX!.obs(ap).qnh)
    if let d = d, !air { line += " · 출발 활주로 " + d.name + (!d.why.isEmpty ? " (" + d.why + ")" : "") }
    var h = WIC + "<span class=\"wxt\">" + line + "<small>" + WX!.metar(ap) + " · 시뮬레이터 생성 기상"
    h += (!ARWSUP.isEmpty ? " · 경사 활주로 " + String(ARWSUP.count) + "개 유도로 안내" : "") + "</small></span><button data-k=\"mode\" title=\"바람 모드 변경\">바람: " + (WX_MODE_KO[WX!.mode] ?? "") + "</button>"
    if h != wxLast { wxLast = h; el!.innerHTML = h }
}

func atc06_init() {
    if WX != nil { return }
    WX = WXT(); let W = WX!
    nameARW()
    // 이름 규칙 확장: 경사 활주로(ARW)는 실제 방위 번호 (기존 "R1" 병기 대신 교신용 번호)
    _nameBase = RWY.name; _depBase = RWY.departure; let _name = _nameBase!, _dep = _depBase!
    RWY.name = { rw, north in
        guard let rw = rw, isARW(rw) else { return _name(rw, north) }
        let o = ARWN[ObjectIdentifier(rw)] ?? ARWNames(), p = P.position, on = rwAt(p.x, p.z, 0) === rw
        if on { let h = att().hd * D2R; return arwDirName(rw, sin(h), -cos(h)) ?? "undefined" }
        if let ld = W.lastDep, ld.rw === rw { return ld.name }
        let fN = cos(hdgOf(rw.sh, rw.ch) * D2R) > 0
        return (north == fN ? o.fwd : o.back) ?? "undefined"
    }
    RWY.departure = { ap, dst in
        let C = depCands(ap), s = W.surface(ap); var pick: DepC? = nil; var why = ""
        var rq: DepC? = nil
        if let rr = W.reqRwy, dateNow() - rr.t < 90000 && rr.ap == ap { rq = C.first(where: { $0.name.uppercased() == rr.name }) }
        func fromD(_ d: RwyPick) -> DepC { return DepC(rw: d.rw, north: d.north, name: d.name, kind: "main", len: 0, hdg: d.north ? 360 : 180) }
        if let r = rq { pick = r; why = "조종사 요청" }
        else if s.kt < 4 || C.isEmpty { let d = _dep(ap, dst); pick = C.first(where: { $0.name == d.name }) ?? fromD(d); why = "바람 약함 — 목적지 방향" }
        else {
            var sc: [DepC] = []
            for c in C { var cc = c; let k = W.comp(s, c.hdg); cc.hw = k.hw; cc.xw = k.xw; cc.xg = k.xg; if cc.hw >= -TW_LIM { sc.append(cc) } }
            let pr = sc.filter { $0.kind != "arw" && $0.xg <= XW_LIM }.enumerated().sorted { a, b in
                let ka = a.element.hw + (a.element.kind == "main" ? 0.5 : 0), kb = b.element.hw + (b.element.kind == "main" ? 0.5 : 0)
                return ka != kb ? ka > kb : a.offset < b.offset
            }.map { $0.element }
            if !pr.isEmpty { pick = pr[0]; why = pick!.hw >= 3 ? "정풍 " + jsNumberString(jsRound(pick!.hw)) + "kt" : "측풍 " + jsNumberString(jsRound(abs(pick!.xw))) + "kt (한계 " + jsNumberString(XW_LIM) + "kt 이내)" }
            else {
                let all = sc.enumerated().sorted { $0.element.xg != $1.element.xg ? $0.element.xg < $1.element.xg : $0.offset < $1.offset }.map { $0.element }
                pick = all.first; why = pick != nil ? "측풍 최소 (" + jsNumberString(jsRound(abs(pick!.xw))) + "kt)" : ""
                if pick == nil { let d = _dep(ap, dst); pick = fromD(d); why = "배풍 — 기본 규칙" }
            }
        }
        let pk = pick!, c = W.comp(s, pk.hdg != 0 ? pk.hdg : 360)
        W.lastDep = LastDep(rw: pk.rw, name: pk.name, ap: ap)
        return RwyPick(rw: pk.rw, north: pk.north, name: pk.name, kind: pk.kind, why: why, hw: c.hw, xw: c.xw)
    }
    // 기상 브리핑 요청
    let _acts = ATCLogic.actions
    ATCLogic.actions = {
        var Lx = _acts()
        if T.on && st != nil && inMenu == 0 { Lx.append(ATCAction(type: "WX_BRIEF", label: "Request weather briefing", why: ATCLogic.connection() == "OK" ? nil : "수신 불가")) }
        return Lx
    }
    let _req = A.request
    A.request = { type, opt in
        if type != "WX_BRIEF" { return _req(type, opt) }
        if !T.on { return ATCCheck(ok: false, reason: "ATC OFF") }
        let cn = ATCLogic.connection()
        if cn == "RANGE" { A.sys("응답 없음 — " + A.stationLabel() + " 수신 범위 밖"); return ATCCheck(ok: false) }
        if cn != "OK" { return ATCCheck(ok: false) }
        let tx = (opt?["text"] as? String) ?? "", dest = rxT("destination|arrival|enroute", tx, ci: true)
        A.pilot(!tx.isEmpty ? rxReplace(tx, ",?\\s*$", all: false) { _ in "" } : "Request weather briefing")
        if T.busy { A.atc("Station calling, standby.", nil); return ATCCheck(ok: false) }
        A.later {
            let b = briefing(dest)
            if W.ko[b.en] == nil { W.koKeys.append(b.en) } else { W.koKeys.removeAll { $0 == b.en }; W.koKeys.append(b.en) }
            W.ko[b.en] = b.ko; if W.koKeys.count > 40 { let k = W.koKeys.removeFirst(); W.ko[k] = nil }
            A.atc(b.en, nil); A.emit("wxBrief", ["text": b.en])
        }
        return ATCCheck(ok: true)
    }
    // 통신(Turn 3) 연동: 문장 인식 · 추천 문장 · 한국어 번역
    let _parse = Parser.parse
    Parser.parse = { raw in
        let t = Parser.norm(raw)
        if !t.isEmpty && rxT("\\b(weather|atis|metar|briefing|wx)\\b", t) && !(T.pending != nil && !rxT("\\b(request|requesting|req)\\b", t)) { return ParseRes("WX_BRIEF", t) }
        let r = _parse(raw); if r.type == "TAXI", let rw = r.runway, !rw.isEmpty { W.reqRwy = ReqRwy(name: rw.uppercased(), ap: T.airport, t: dateNow()) }
        return r
    }
    let _tp = ATCComm.templates
    ATCComm.templates = {
        var out = _tp(); let c = ATCComm.ctx(), ok = ATCLogic.connection() == "OK"
        func add(_ text: String, _ pref: Bool) { if !out.contains(where: { $0.text == text }) { out.append(TplItem(text, "WX_BRIEF", ok, ok ? "" : "수신 불가", pref)) } }
        add("Request weather briefing", c.s == "PARKED"); add("Request ATIS information", false); add("Request destination weather", c.air && ["CENTER", "APPROACH"].contains(c.s))
        if !c.air && ["PARKED", "PUSHBACK_CLEARED"].contains(c.s) {
            for d in depCands(T.airport) where d.kind == "arw" { let text = "Request taxi to runway " + d.name; if !out.contains(where: { $0.text == text }) { out.append(TplItem(text, "TAXI", true, "", false)) } }
        }
        return out
    }
    ATC_KO_EXTRA = [
        ("^(.*)$", { m in let v = W.ko[jg(m, 1)]; return v != nil && !v!.isEmpty ? v : nil }),
        ("^(wind calm|wind (\\d{3}) at (\\d+)(?: gusting (\\d+))?), runway (\\w+), cleared for takeoff\\.$", { m in
            (!jg(m, 2).isEmpty ? "바람 " + jg(m, 2) + "° " + jg(m, 3) + "kt" + (!jg(m, 4).isEmpty ? " 돌풍 " + jg(m, 4) + "kt" : "") : "바람 잔잔") + ", 활주로 " + jg(m, 5) + " 이륙 허가." }),
        ("^(wind calm|wind (\\d{3}) at (\\d+)(?: gusting (\\d+))?), runway (\\w+), cleared to land\\.$", { m in
            (!jg(m, 2).isEmpty ? "바람 " + jg(m, 2) + "° " + jg(m, 3) + "kt" + (!jg(m, 4).isEmpty ? " 돌풍 " + jg(m, 4) + "kt" : "") : "바람 잔잔") + ", 활주로 " + jg(m, 5) + " 착륙 허가." }),
        ("^taxi to holding point (\\w+) runway (\\w+)(?: via ([\\w, ]+?))?, cross runway (\\w+)\\. Hold short of runway (\\w+)\\.$", { m in
            "활주로 " + jg(m, 2) + " 대기 지점 " + jg(m, 1) + "까지 " + (!jg(m, 3).isEmpty ? jg(m, 3).replacingOccurrences(of: ", ", with: "·") + " 경유 " : "") + "택싱, 활주로 " + jg(m, 4) + " 횡단 허가. 활주로 " + jg(m, 5) + " 앞에서 대기." }),
        ("^Request (weather briefing|ATIS information|destination weather)$", { m in let k = jg(m, 1); return rxT("dest", k, ci: true) ? "목적지 기상 요청" : rxT("atis", k, ci: true) ? "ATIS 정보 요청" : "기상 브리핑 요청" })]
    buildARW()
    let _route = TaxiwayRouter.route
    TaxiwayRouter.route = { o in
        let r = _route(o)
        if r.ok {
            let M = emap()
            func sOf(_ n: TNode) -> Double { var b = 1e9, bs = 0.0; for i in 0..<r.points.count { let d = hypot(r.points[i][0] - n.x, r.points[i][1] - n.z, 0); if d < b { b = d; bs = r.cum[i] } }; return bs }
            r.crossings = []
            for q in r.edges {
                if let e = M[q.id], let cr = e.crossing, !cr.isEmpty {
                    guard let nf = TAXI_NODES.first(where: { $0.id == q.from }), let nt = TAXI_NODES.first(where: { $0.id == q.to }) else { continue }
                    let a = sOf(nf), b = sOf(nt); r.crossings.append(RouteCross(runway: cr, sIn: Swift.min(a, b), sOut: Swift.max(a, b)))
                }
            }
        }
        return r
    }
    let _ph = TaxiGuide.phrase
    TaxiGuide.phrase = { r in
        var s = _ph(r)
        if let r = r, !r.crossings.isEmpty { var c: [String] = []; for q in r.crossings where !c.contains(q.runway) { c.append(q.runway) }; s += ", cross runway " + c.joined(separator: " and runway ") }
        return s
    }
    taxiCrossSuppress = { TaxiCross.suppress() }; taxiCrossOnCleared = { TaxiCross.onCleared() }
    atc06_pathInit()
    setInterval({ wxRender() }, 1000)
    // 활주로 횡단 접근 안내 (허가된 횡단만)
    setInterval({
        let G0 = TaxiGuide; guard let r = G0.route, r.ok else { saidX.removeAll(); return }
        for c in r.crossings {
            let d = c.sIn - G0.s, k = jsNumberString(r.length) + ":" + jsNumberString(c.sIn)
            if d < 120 && d > -5 && !saidX.contains(k) { saidX.insert(k); toast("활주로 " + c.runway + " 횡단 허가됨 — 좌우 확인 후 정지 없이 신속히 횡단", "g") }
        }
    }, 500)
}
