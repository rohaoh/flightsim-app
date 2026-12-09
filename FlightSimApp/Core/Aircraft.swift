// js/core/05-aircraft.js 변환
import Foundation

/* ===================== 기체 ===================== */
var WBEND = UniformValue(0.0)
var UL: () -> Void = {}
final class SurfRec { let h: Group, kind: String, side: Double; var ax: V3?, p: V3?
    init(_ h: Group, _ kind: String, _ side: Double, _ ax: V3? = nil, _ p: V3? = nil) { self.h = h; self.kind = kind; self.side = side; self.ax = ax; self.p = p } }
var surf: [SurfRec] = []
var mdl: Object3D!
var tailG: Object3D!
var stump: [String: Object3D] = [:]
var ap: AutoPilot!
var ctl: Ctl!
var cq = QT()
var pil: Pilot? = nil
var cm = 0.0, slow = 0.0, ff = 1.0
var HG = 4.4, HB = 2.7
var DB: [Debris] = []
let deathPos = V3(), wreck = V3()

final class LiveryRec { let n: String, r: String, a: Int, s: String, o: Int; init(_ n: String, _ r: String, _ a: Int, _ s: String, _ o: Int) { self.n = n; self.r = r; self.a = a; self.s = s; self.o = o } }
let ACL: [LiveryRec] = [LiveryRec("SKYLINE AIRLINES", "HL-SKY1", 0x0a2a52, "#0a2a52", 0xf26a1b), LiveryRec("AURORA AIR", "HL-AUR2", 0x0f5132, "#0f5132", 0x38bdf8), LiveryRec("PACIFIC WINGS", "HL-PAC3", 0x9b1c1c, "#9b1c1c", 0xfbbf24), LiveryRec("NORDIC JET", "HL-NOR4", 0x134e5e, "#134e5e", 0xfacc15)]

/// 엔진 배치 항목 (원본의 엔진 객체 리터럴)
final class EngSpec {
    var x = 0.0, y = 0.0, z = 0.0, sc = 1.0
    var kind = "fan", mount = "wing"
    var blades: Int? = nil
    var pr: Double? = nil
    var pl: Double? = nil
    var thr: Double? = nil
    var k: Double? = nil
    var dead = 0.0
    var bw: [Double] = [1, 0]
    var bank = 0
    init(x: Double, y: Double, z: Double, sc: Double, kind: String = "fan", mount: String = "wing", blades: Int? = nil, pl: Double? = nil, thr: Double? = nil) {
        self.x = x; self.y = y; self.z = z; self.sc = sc; self.kind = kind; self.mount = mount; self.blades = blades; self.pl = pl; self.thr = thr
    }
    func copy() -> EngSpec { let e = EngSpec(x: x, y: y, z: z, sc: sc, kind: kind, mount: mount, blades: blades, pl: pl, thr: thr); e.pr = pr; e.k = k; e.dead = dead; e.bw = bw; e.bank = bank; return e }
}

/// 기체 스펙 (SPD 기본값에 기종별 값을 덮어쓴 것)
final class Spec {
    var ws = 1.0, wc = 1.0, wtp = 1.0, wth = 1.0, wsw = 0.0, wd = 0.0, wy = 0.0, wz = 0.0, wl = 1.0, wlh = 1.0, hs = 1.0, hc = 1.0, hd = 0.0, fm = 0.0
    var fc: Double? = nil
    var vs = 1.0, vc = 1.0, tt = 0.0, fd = 1.0, fl = 1.0, gx = 2.45, fn = 1.0, tf = 1.0, fk = 1.0
    static let keys = ["ws", "wc", "wtp", "wth", "wsw", "wd", "wy", "wz", "wl", "wlh", "hs", "hc", "hd", "fm", "fc", "vs", "vc", "tt", "fd", "fl", "gx", "fn", "tf", "fk"]
    subscript(k: String) -> Double? {
        get {
            switch k {
            case "ws": return ws; case "wc": return wc; case "wtp": return wtp; case "wth": return wth; case "wsw": return wsw; case "wd": return wd; case "wy": return wy; case "wz": return wz
            case "wl": return wl; case "wlh": return wlh; case "hs": return hs; case "hc": return hc; case "hd": return hd; case "fm": return fm; case "fc": return fc
            case "vs": return vs; case "vc": return vc; case "tt": return tt; case "fd": return fd; case "fl": return fl; case "gx": return gx; case "fn": return fn; case "tf": return tf; case "fk": return fk
            default: return nil
            }
        }
        set {
            guard let v = newValue else { if k == "fc" { fc = nil }; return }
            switch k {
            case "ws": ws = v; case "wc": wc = v; case "wtp": wtp = v; case "wth": wth = v; case "wsw": wsw = v; case "wd": wd = v; case "wy": wy = v; case "wz": wz = v
            case "wl": wl = v; case "wlh": wlh = v; case "hs": hs = v; case "hc": hc = v; case "hd": hd = v; case "fm": fm = v; case "fc": fc = v
            case "vs": vs = v; case "vc": vc = v; case "tt": tt = v; case "fd": fd = v; case "fl": fl = v; case "gx": gx = v; case "fn": fn = v; case "tf": tf = v; case "fk": fk = v
            default: break
            }
        }
    }
    func toDict() -> [String: Double] { var d: [String: Double] = [:]; for k in Spec.keys { if let v = self[k] { d[k] = v } }; return d }
}

/// 기종 (ACT 항목)
final class ACTItem {
    var n: String, s: Double, l: Double, e: Double, t: Double, em: Double, w: Double, vr: Double, fb: Double, f: Double
    var px: [Double], al: [Int]
    var tmk: Double? = nil, crz: Double? = nil, er: Double? = nil
    var spec: [String: Double]? = nil
    var eng: [EngSpec]? = nil
    var cus = false
    var base = 0
    var cfg: CusCfg? = nil
    init(n: String, s: Double, l: Double, e: Double, t: Double, em: Double, w: Double, vr: Double, fb: Double, f: Double, px: [Double], al: [Int], tmk: Double? = nil, crz: Double? = nil) {
        self.n = n; self.s = s; self.l = l; self.e = e; self.t = t; self.em = em; self.w = w; self.vr = vr; self.fb = fb; self.f = f; self.px = px; self.al = al; self.tmk = tmk; self.crz = crz
    }
    func copy() -> ACTItem {
        let c = ACTItem(n: n, s: s, l: l, e: e, t: t, em: em, w: w, vr: vr, fb: fb, f: f, px: px, al: al, tmk: tmk, crz: crz)
        c.er = er; c.spec = spec; c.eng = eng; c.cus = cus; c.base = base; c.cfg = cfg; return c
    }
}
var ACT: [ACTItem] = [
    ACTItem(n: "SK-200 표준형", s: 1.8, l: 1, e: 1, t: 120000, em: 48000, w: 125, vr: 60, fb: 6, f: 19000, px: [110, 176], al: [0, 1]),
    ACTItem(n: "RJ-100 소형", s: 1.45, l: 0.92, e: 0.9, t: 70000, em: 30000, w: 80, vr: 56, fb: 4, f: 11000, px: [60, 100], al: [2, 0]),
    ACTItem(n: "SK-300 대형", s: 2.15, l: 1.1, e: 1.15, t: 190000, em: 72000, w: 195, vr: 64, fb: 9, f: 30000, px: [200, 280], al: [3, 2])]
// ---- 추가 기종: 날개 위 엔진 높이/앞뒤를 형상에서 계산하는 보조 함수 ----
func _wY(_ X: Double, _ s: Spec) -> Double { return -0.33 + s.wy - 0.33 * (s.fd - 1) + (0.08 + s.wd) * X }
func _wLE(_ X: Double, _ s: Spec) -> Double {
    let w = s.ws, x = abs(X) / w, le = x < 2.4 ? -1.45 + 0.78 * x / 2.4 : -0.67 + 2.09 * (x - 2.4) / 6.4
    return 0.5 + (le - 0.5) * s.wc + s.wsw * abs(X) + 0.1 + s.wz
}
func _eW(_ X: Double, _ s: Spec, _ sc: Double, _ o: ((EngSpec) -> Void)? = nil) -> EngSpec {
    let e = EngSpec(x: X, y: _wY(abs(X), s) - 1.12 * sc, z: _wLE(X, s) - 0.77 * sc, sc: sc, kind: "fan", mount: "wing"); o?(e); return e
}
func _both(_ X: Double, _ s: Spec, _ sc: Double, _ o: ((EngSpec) -> Void)? = nil) -> [EngSpec] { return [-1.0, 1.0].map { _eW($0 * X, s, sc, o) } }
func specFrom(_ d: [String: Double]) -> Spec { let s = Spec(); for (k, v) in d { s[k] = v }; return s }
func core05_initTypes() {
    func A(_ t: ACTItem, _ spec: [String: Double], _ eng: [EngSpec]) { t.spec = spec; t.eng = eng; ACT.append(t) }
    // 터보프롭 지역기: 고익, T형 꼬리, 가는 날개, 프롭 2발
    do {
        let spd: [String: Double] = ["ws": 1.1, "wc": 0.72, "wtp": 0.8, "wd": -0.05, "wy": 1.45, "fd": 0.88, "wl": 0, "hs": 0.85, "vs": 1.1, "tt": 1, "gx": 1.2], sp = specFrom(spd)
        A(ACTItem(n: "TP-70 터보프롭", s: 1.35, l: 0.9, e: 0.85, t: 36000, em: 16000, w: 85, vr: 48, fb: 2.2, f: 5200, px: [48, 72], al: [1, 3], tmk: 0.9, crz: 96), spd,
          [-1.0, 1.0].map { sd in EngSpec(x: sd * 3.9, y: _wY(3.9, sp) - 0.38, z: _wLE(3.9, sp) + 0.4, sc: 0.85, kind: "prop", mount: "wing", blades: 4) })
    }
    // 4발 초대형기
    do {
        let spd: [String: Double] = ["ws": 1.2, "wc": 1.08, "wsw": 0.08, "wlh": 1.2, "hs": 1.2, "vs": 1.25, "vc": 1.1, "fd": 1.18, "fl": 1.15], sp = specFrom(spd)
        A(ACTItem(n: "SK-900 초대형", s: 2.4, l: 1.15, e: 1.05, t: 150000, em: 92500, w: 262, vr: 72, fb: 7.5, f: 72000, px: [420, 520], al: [3, 0], crz: 140), spd,
          _both(3.5, sp, 1.05) + _both(7.3, sp, 1.05))
    }
    // 비즈니스 제트: 후방 동체 엔진, T형 꼬리
    do {
        let spd: [String: Double] = ["ws": 0.8, "wc": 0.68, "wtp": 0.55, "wsw": 0.28, "wlh": 0.7, "hs": 0.9, "hc": 0.8, "vs": 0.95, "vc": 0.85, "tt": 1, "fd": 0.82]
        A(ACTItem(n: "BJ-50 비즈니스", s: 1.15, l: 0.78, e: 0.55, t: 23000, em: 14000, w: 76, vr: 52, fb: 1.8, f: 4800, px: [6, 14], al: [0, 2], crz: 150), spd,
          [-1.0, 1.0].map { sd in EngSpec(x: sd * 2.05, y: 0.55, z: 5.2, sc: 0.55, kind: "fan", mount: "fuse", pl: 1.13) })
    }
    // 3발 중장거리기: 날개 2발 + 꼬리 중앙 1발
    do {
        let spd: [String: Double] = ["ws": 1.12, "wc": 1.05, "wlh": 1.1, "hs": 1.1, "vs": 1.1], sp = specFrom(spd)
        A(ACTItem(n: "TJ-400 3발", s: 2.2, l: 1.12, e: 1, t: 135000, em: 65700, w: 178, vr: 66, fb: 7.3, f: 34000, px: [220, 300], al: [2, 1], crz: 132), spd,
          _both(4.7, sp, 1) + [EngSpec(x: 0, y: 2.75, z: 4.8, sc: 1.05, kind: "fan", mount: "tail", pl: 0.9)])
    }
}
func loadACI() -> Int {
    let v = Double(LS.get("sim_ac") ?? "") ?? 0
    let n = v.isNaN || v == 0 ? 0 : v
    return Int(Swift.max(0, Swift.min(Double(ACT.count * 2 - 1), n)))
}
var ACI = 0
/* ===== 엔진 배치 · 뱅크 =====
 엔진은 ENGS 목록(위치·크기·종류·장착 위치)으로 만든다. 조종석·계기는 엔진 1/2 두 채널(뱅크)로 동작한다:
 뱅크 0 = 왼쪽, 뱅크 1 = 오른쪽, 가운데(|x|<.6) 엔진은 양쪽에 절반씩, 엔진이 1개면 뱅크 0 전부.
 EW[b] = 뱅크 b 의 추력 가중치(대칭 배치면 [1,1]) · EA[b] = 팔 길이(요 모멘트) · EHW[b] = 뱅크가 날개에 달려 있는가 */
// 기체 스펙 기본값(= 기존 모델). 값이 전부 기본이면 모델이 바이트 단위로 같게 만들어진다.
// ws 날개 길이배율, wc 코드 배율, wtp 날개끝 코드 배율, wth 두께 배율, wsw 후퇴(좌표/좌표), wd 상반각 추가(좌표/좌표), wy 날개 상하, wz 날개 앞뒤,
// wl 윙렛(0 없음/1 있음), wlh 윙렛 높이 배율, hs 수평꼬리 길이, hc 수평꼬리 코드, hd 수평꼬리 상반각, vs 수직꼬리 높이, vc 수직꼬리 코드, tt T형 꼬리(0..1),
// fd 동체 지름 배율, fl 동체 길이 배율(추가)
let SPD: [String: Double] = ["ws": 1, "wc": 1, "wtp": 1, "wth": 1, "wsw": 0, "wd": 0, "wy": 0, "wz": 0, "wl": 1, "wlh": 1, "hs": 1, "hc": 1, "hd": 0, "fm": 0, "vs": 1, "vc": 1, "tt": 0, "fd": 1, "fl": 1, "gx": 2.45, "fn": 1, "tf": 1, "fk": 1]
// 동체 재질 프리셋: 0 도장(기본), 1 복합재(무광), 2 연마 알루미늄, 3 광택 도장, 4 티타늄
let FMAT: [[String: Any]] = [[:], ["metalness": 0, "roughness": 0.5, "clearcoat": 0.25, "clearcoatRoughness": 0.4], ["color": 0xdfe3e8, "metalness": 0.95, "roughness": 0.14, "clearcoat": 0], ["metalness": 0.1, "roughness": 0.12, "clearcoat": 1, "clearcoatRoughness": 0.02], ["color": 0xb9b2a6, "metalness": 0.85, "roughness": 0.3, "clearcoat": 0]]
// 동체 선반 테이블 [z, 반경]: fn 기수 둥글기(>1 뭉툭), tf 꼬리 둥글기(>1 뭉툭). 기본값이면 원래 값 그대로.
let FPR0: [[Double]] = [[-10.6, 0.035], [-10.25, 0.18], [-9.65, 0.48], [-8.8, 0.88], [-7.7, 1.18], [-6.2, 1.38], [-3.8, 1.48], [0, 1.5], [4.8, 1.46], [7.3, 1.3], [9.1, 0.98], [10.2, 0.58], [10.8, 0.12]]
func fusPR(_ SP: Spec) -> [[Double]] {
    if SP.fn == 1 && SP.tf == 1 { return FPR0.map { $0 } }
    return FPR0.map { p in
        let z = p[0]; var r = p[1]
        if z < -6.2 && SP.fn != 1 { r = 1.38 * pow(r / 1.38, 1 / SP.fn) } else if z > 4.8 && SP.tf != 1 { r = 1.46 * pow(r / 1.46, 1 / SP.tf) }
        return [z, r]
    }
}
func specOf(_ TY: ACTItem) -> Spec { let s = specFrom(SPD); if let d = TY.spec { for (k, v) in d { s[k] = v } }; return s }
func specOf(spec: [String: Double]) -> Spec { let s = specFrom(SPD); for (k, v) in spec { s[k] = v }; return s }
var CD0 = 0.025, CDI = 0.045, TMK = 0.45
var ENGS: [EngSpec] = [], EW = [1.0, 1.0], EA = [1.0, 1.0], EHW = [1.0, 1.0], ENBK = [1.0, 1.0]
func ew(_ i: Int) -> Double { return EW[i] > 0 && (EHW[i] == 0 || st.wing[i] != 0) ? 1 : 0 } // 뱅크 i 의 엔진이 (날개 포함) 살아 있는가
func engLayout(_ TY: ACTItem) -> [EngSpec] {
    var a: [EngSpec]
    let sc = TY.e, sc0 = TY.e, y0 = -1.12 + 1.215 * (1 - sc)
    if let ea = TY.eng { a = ea.map { $0.copy() } } else { a = [-1.0, 1.0].map { sd in EngSpec(x: sd * 4.35, y: y0, z: -0.7, sc: sc) } }
    let n = a.count
    for e in a { if e.k == nil { e.k = e.thr != nil ? e.thr! : pow(e.sc / sc0, 2) } }
    let ks = a.reduce(0.0) { $0 + $1.k! }
    for e in a { e.k = e.k! / ks; e.dead = 0; e.bw = n == 1 ? [1, 0] : (e.x < -0.6 ? [1, 0] : (e.x > 0.6 ? [0, 1] : [0.5, 0.5])); e.bank = e.bw[0] >= e.bw[1] ? 0 : 1 }
    return a
}
func engRecalc() {
    EW = [0, 0]; EA = [0, 0]; EHW = [0, 0]; var ar = [0.0, 0.0]
    for e in ENGS {
        if e.dead != 0 { continue }
        let w = e.bw
        for b in 0..<2 where w[b] > 0 { EW[b] += 2 * e.k! * w[b]; ar[b] += 2 * e.k! * w[b] * abs(e.x) / 4.35; if e.mount == "wing" { EHW[b] = 1 } }
    }
    EA = [0, 1].map { b in EW[b] > 0 ? ar[b] / EW[b] : 0 }
}
func engBanks() { engRecalc(); ENBK = [0, 1].map { b in ENGS.contains { $0.bw[b] > 0 } ? 1.0 : 0.0 } }
struct AeroRes { var WA: Double, AR: Double, span: Double, CDI: Double, CD0: Double, TT: Double, thrust: Double, FB: Double, EM: Double }
func aeroOf(_ TY: ACTItem, _ SP: Spec, _ engs: [EngSpec]) -> AeroRes {
    func wa(_ ws: Double, _ wc: Double, _ tp: Double) -> Double {
        var a = 0.0; let N = 44
        for i in 0..<N { let x = (Double(i) + 0.5) / Double(N) * 8.8, c = x < 2.4 ? 3.95 + (3.22 - 3.95) * x / 2.4 : 3.22 + (1.03 - 3.22) * (x - 2.4) / 6.4; a += c * (1 + (tp - 1) * x / 8.8) }
        return a * 8.8 / Double(N) * ws * wc
    }
    let r = wa(SP.ws, SP.wc, SP.wtp) / wa(1, 1, 1), W = TY.w * r
    let b = 17.6 * TY.s * SP.ws, b0 = 17.6 * TY.s, AR = b * b / W, AR0 = b0 * b0 / TY.w, wf = 1 - 0.07 * (SP.wl != 0 ? Swift.min(SP.wlh, 1.6) : 0), wf0 = 1 - 0.07
    let sc0 = TY.e, esz = TY.er ?? TY.e, esum = engs.reduce(0.0) { $0 + pow($1.sc / esz, 2) }, tail = (SP.hs * SP.hc + SP.vs * SP.vc) / 2
    let th = engs.reduce(0.0) { $0 + TY.t * ($1.thr != nil ? $1.thr! : pow($1.sc / sc0, 2)) }
    let cdi = 0.045 * (AR0 / AR) * (wf / wf0) * (1 + 0.15 * abs(SP.wsw))
    let cd0a = 0.025 * (0.4 * SP.fd * SP.fl * SP.fk + 0.3 * r + 0.12 * tail + 0.18 * esum / 2) / r.squareRoot()
    let cd0 = cd0a * (1 + 0.05 * abs(SP.hd)) * (1 + 0.1 * abs(SP.wsw))
    let em = TY.em * (0.38 * SP.fd * SP.fd * SP.fl + 0.3 * r * SP.ws.squareRoot() + 0.07 * tail + 0.25 * esum / 2)
    return AeroRes(WA: W, AR: AR, span: b, CDI: cdi, CD0: cd0, TT: th / 2, thrust: th, FB: TY.fb * esum / 2, EM: em)
}
// 형상(스펙)에서 면적·항력·질량·추력을 계산한다. 기본 스펙이면 TY 값 그대로.
func deriveAero(_ TY: ACTItem, _ SP: Spec) { let a = aeroOf(TY, SP, ENGS); WA = a.WA; CDI = a.CDI; CD0 = a.CD0; TT = a.TT; FB = a.FB; EM = a.EM }
// 에디터/목록용: 빌드 없이 기종 통계를 계산
// 비행 모델(06-controls-physics)과 같은 식으로 수평비행 최고속도 등을 계산
struct PerfRes { var m: Double, vmax0: Double, vmax10: Double, vsFull: Double, vsClean: Double, LDmax: Double, CD0: Double, CDI: Double, WA: Double, AR: Double, span: Double, thrust: Double, TW: Double }
func perfOf(_ TY: ACTItem) -> PerfRes {
    let SP = specOf(TY), a = aeroOf(TY, SP, engLayout(TY)), tk = TY.tmk != nil && TY.tmk != 0 ? TY.tmk! : 0.45, m = a.EM + 0.5 * TY.f + 0.8 * TY.px[1] * 95, G9 = 9.81
    func vmax(_ h: Double) -> Double {
        let rho = 1.225 * exp(-h / 8500), sa = 340.3 - 0.0045 * Swift.min(h, 11000); var best = 0.0
        var v = 40.0
        while v < 420 {
            let M = v / sa, q = 0.5 * rho * v * v, CL = Swift.min(2.3, m * G9 / (q * a.WA)), CD = a.CD0 + a.CDI * CL * CL + pow(Swift.max(0, M - 0.8) / 0.1, 2) * 0.05, T = a.thrust * pow(rho / 1.225, 0.75) * (1 - tk * Swift.min(M, 0.85))
            if T >= q * a.WA * CD && m * G9 / (q * a.WA) <= 2.3 { best = v }
            v += 1
        }
        return best
    }
    func vs(_ rho: Double, _ cl: Double) -> Double { return (2 * m * G9 / (rho * a.WA * cl)).squareRoot() }
    return PerfRes(m: m, vmax0: vmax(0), vmax10: vmax(10000), vsFull: vs(1.225, 2.3), vsClean: vs(1.225, 1.7), LDmax: 1 / (2 * (a.CD0 * a.CDI).squareRoot()), CD0: a.CD0, CDI: a.CDI, WA: a.WA, AR: a.AR, span: a.span, thrust: a.thrust, TW: a.thrust / (m * G9))
}
struct AcStats { var a: AeroRes, mtow: Double, n: Int, LD: Double }
func acStats(_ TY: ACTItem) -> AcStats {
    let SP = specOf(TY), a = aeroOf(TY, SP, engLayout(TY))
    return AcStats(a: a, mtow: a.EM + TY.f, n: TY.eng != nil ? TY.eng!.count : 2, LD: (Double.pi * 0.8 * a.AR / (4 * a.CD0)).squareRoot())
}
// ---- 커스텀 기체: 편집기 설정(c)에서 엔진 배치와 기종(ACT 항목)을 만든다 ----
// c = {name, base, livery, spec:{...SPD 일부}, eng:{n:1..4, kind:'fan'|'prop', mount:'wing'|'fuse', sc, tm}}
final class CusEng { var n: Int? = nil, kind: String? = nil, mount: String? = nil, sc: Double? = nil, tm: Double? = nil
    init() {}
    init(json d: [String: Any]) { if let v = d["n"] as? Double { n = Int(v) }; kind = d["kind"] as? String; mount = d["mount"] as? String; sc = d["sc"] as? Double; tm = d["tm"] as? Double }
    func toJSON() -> [String: Any] { var d: [String: Any] = [:]; if let v = n { d["n"] = v }; if let v = kind { d["kind"] = v }; if let v = mount { d["mount"] = v }; if let v = sc { d["sc"] = v }; if let v = tm { d["tm"] = v }; return d }
}
final class CusCfg {
    var name: String? = nil, base = 0, livery = 0
    var spec: [String: Double] = [:]
    var eng = CusEng()
    var seats: Double? = nil
    init() {}
    init?(json d: [String: Any]) {
        guard let e = d["eng"] as? [String: Any], let sp = d["spec"] as? [String: Any] else { return nil }
        name = d["name"] as? String; base = Int((d["base"] as? Double) ?? 0); livery = Int((d["livery"] as? Double) ?? 0)
        for (k, v) in sp { if let x = v as? Double { spec[k] = x } }
        eng = CusEng(json: e); seats = d["seats"] as? Double
    }
    func toJSON() -> [String: Any] {
        var d: [String: Any] = ["base": base, "livery": livery, "spec": spec, "eng": eng.toJSON()]
        if let n = name { d["name"] = n }; if let s = seats { d["seats"] = s }; return d
    }
}
func makeEng(_ c: CusEng, _ SP: Spec) -> [EngSpec] {
    let nn = c.n ?? 0, n = Swift.max(1, Swift.min(4, nn != 0 ? nn : 2)), kind = c.kind ?? "fan", sc = c.sc != nil && c.sc != 0 ? c.sc! : 1, R: Double = kind == "prop" ? 2 * sc : 1.1 * sc, minX = 1.5 * SP.fd + R + 0.35
    if c.mount == "fuse" && n == 2 && kind == "fan" {
        let x = 1.44 * SP.fd + 0.45 + 0.8 * sc, gap = x - 1.44 * SP.fd
        return [-1.0, 1.0].map { sd in EngSpec(x: sd * x, y: 0.55, z: 5.2, sc: sc, kind: kind, mount: "fuse", pl: Swift.max(0.3, gap / sc - 0.45)) }
    }
    func wing(_ X: Double) -> EngSpec {
        return kind == "prop" ? EngSpec(x: X, y: _wY(abs(X), SP) - 0.38, z: _wLE(X, SP) + 0.4, sc: sc, kind: kind, mount: "wing", blades: 4) : _eW(X, SP, sc)
    }
    var out: [EngSpec] = []
    var xs: [Double] = n >= 4 ? [Swift.max(minX, 0.36 * 8.8 * SP.ws)] : (n >= 2 ? [Swift.max(minX, 0.5 * 8.8 * SP.ws)] : [])
    if n >= 4 { xs.append(Swift.max(0.78 * 8.8 * SP.ws, xs[0] + 2 * R + 0.3)) }
    for x in xs { for sd in [-1.0, 1.0] { out.append(wing(sd * x)) } }
    if n % 2 != 0 { out.append(kind == "prop" ? EngSpec(x: 0, y: 0, z: -10.9 + 2.05 * sc, sc: sc, kind: kind, mount: "nose", blades: 4) : EngSpec(x: 0, y: 1.46 * SP.fd - 0.1 + 1.4 * sc, z: 4.8, sc: sc, kind: kind, mount: "tail", pl: 0.9)) }
    return out
}
let CUSMAX = 6
var CUS: [CusCfg] = []
func loadCUS() {
    CUS = []
    if let s = LS.get("sim_custom"), let data = s.data(using: .utf8), let arr = (try? JSONSerialization.jsonObject(with: data)) as? [Any] {
        CUS = arr.compactMap { ($0 as? [String: Any]).flatMap { CusCfg(json: $0) } }
    }
}
func customType(_ c: CusCfg) -> ACTItem {
    let B = c.base >= 0 && c.base < ACT.count ? ACT[c.base] : ACT[0], SP = specOf(spec: c.spec), eng = makeEng(c.eng, SP), n = eng.count, nb = B.eng != nil ? B.eng!.count : 2, tm = c.eng.tm != nil && c.eng.tm != 0 ? c.eng.tm! : 1
    let t = B.copy()
    t.n = c.name != nil && c.name != "" ? c.name! : "커스텀"; t.e = c.eng.sc != nil && c.eng.sc != 0 ? c.eng.sc! : 1; t.er = B.e
    t.t = B.t * Double(nb) * tm / Double(n); t.fb = B.fb * Double(nb) * tm / Double(n); t.spec = SP.toDict(); t.eng = eng
    t.al = [c.livery % ACL.count, (c.livery + 1) % ACL.count]
    if let s = c.seats, s != 0 { t.px = [Swift.max(1, jsRound(s * 0.62)), s] }
    t.cus = true; t.base = c.base; t.cfg = c; t.tmk = c.eng.kind == "prop" ? 0.9 : 0.45
    t.crz = c.eng.kind == "prop" ? 96 : (B.crz != nil ? B.crz! : ([125.0, 116, 136].indices.contains(c.base) ? [125.0, 116, 136][c.base] : 125))
    return t
}
func seatCap(_ c: CusCfg) -> Double {
    let B = c.base >= 0 && c.base < ACT.count ? ACT[c.base] : ACT[0], b = specOf(B), s = specOf(spec: c.spec)
    return Swift.max(4, jsRound(B.px[1] * (s.fl * B.l / (b.fl * B.l)) * (s.fd / b.fd) * 1.2))
}
func cusRebuild() { // ACT 의 커스텀 구간(기본 기종 뒤)을 저장 목록에 맞게 다시 채운다
    if let nb = ACT.firstIndex(where: { $0.cus }) { ACT.removeSubrange(nb...) }
    for c in CUS { ACT.append(customType(c)) }
}
func cusSave() {
    let arr = CUS.map { $0.toJSON() }
    if let d = try? JSONSerialization.data(withJSONObject: arr), let s = String(data: d, encoding: .utf8) { LS.set("sim_custom", s) }
}
func core05_initCustom() {
    loadCUS(); cusRebuild(); ACI = loadACI()
}

final class SusRec { var x = 0.0, v = 0.0; init(_ x: Double = 0, _ v: Double = 0) { self.x = x; self.v = v } }
/// 비행 상태 (원본의 st 객체 리터럴 + 이후 코드가 덧붙이는 필드)
final class FlightState {
    var td = [0.0, 0.0], roll = 0.0
    var sus: [SusRec] = [SusRec(), SusRec(), SusRec()]
    var fuel = 0.0, fsys = true, pax = 0.0, bd = 0.0, bn = 0.0, fp = 0.0, spl = 0.0, sp = 0.0, rev = 0.0, trim = 0.0, ias = 0.0
    var v = V3(), thr = 0.0, flap = 0.0, gt = 0.0, gd = 0.0, brake = 0.0
    var n1 = [0.0, 0.0], fire = [0.0, 0.0], cut = [0.0, 0.0], edead = [0.0, 0.0], bot = [2.0, 2.0], ft = [0.0, 0.0], wing = [1.0, 1.0]
    var gT = 0.0, gl = 0.0, gv = 0.0, tail = 1.0, dead = false, ej = false, air = false, assist = 1.0, ejArm = 0.0
    var ps: Double? = nil, sa = 0.0, stall = 0.0, wp = 0.0, wr = 0.0, wy = 0.0, hasTO = 0.0
    var landed: LandedInfo? = nil
    var maxAlt = 0.0, sink = 0.0, tgt = 0
    var dep: Int? = nil
    // 이후 코드가 덧붙이는 필드
    var hnd: [Double]? = nil, man: [Double]? = nil
    var asT: Double? = nil, wd = 0.0, paxW = 0.0, bw = 0.0, bok = 0.0, bh = 0.0, sinkW = 0.0
    var divert: DivertInfo? = nil
    var hitC: Double? = nil, gF = 0.0, ts = 0.0, flapBad = 0.0, trT = 0.0, puT = 0.0
    var ditch: DitchInfo? = nil
    var hitF = 0.0
    var `as`: AsInfo? = nil
    var _lAuto = 0.0, turb = 0.0
    var ngd: Double? = nil
    var tg: Gate? = nil
    var pa = 0.0
    var pb: PBState? = nil
    var gate: Gate? = nil
    var fcA = 0.0
}
var st: FlightState! = nil

var LTS: LightSet? = nil
final class LightSw {
    var auto = 1.0, nav = 0.0, bcn = 0.0, stb = 0.0, lnd = 0.0, txi = 0.0, tof = 0.0, logo = 0.0
    subscript(k: String) -> Double {
        get { switch k { case "auto": return auto; case "nav": return nav; case "bcn": return bcn; case "stb": return stb; case "lnd": return lnd; case "txi": return txi; case "tof": return tof; case "logo": return logo; default: return 0 } }
        set { switch k { case "auto": auto = newValue; case "nav": nav = newValue; case "bcn": bcn = newValue; case "stb": stb = newValue; case "lnd": lnd = newValue; case "txi": txi = newValue; case "tof": tof = newValue; case "logo": logo = newValue; default: break } }
    }
}
/// 원본의 LS (조명 스위치). 저장소 래퍼 LS 와 이름이 겹쳐 LSW 로 바꿈
let LSW = LightSw()
var FMAX = 19000.0, PXL = 110.0, PXH = 176.0, WPT = 0.5
final class ApD { var big: Bool; var fuel: Double; var fee: Double; var fm: Double; init(_ big: Bool, _ fuel: Double, _ fee: Double, _ fm: Double) { self.big = big; self.fuel = fuel; self.fee = fee; self.fm = fm } }
func _at(_ a: [Double], _ i: Int) -> Double { return i >= 0 && i < a.count ? a[i] : Double.nan }
var APD: [ApD] = []
func core05_initApd() {
    APD = RW.enumerated().map { (i, r) in
        let big = CITY.contains { hypot($0[0] - r.x, $0[1] - r.z, 0) < 3500 }
        return big ? ApD(true, _at([0.74, 0.7, 0.72, 0.71, 0.73], i), _at([1200, 1100, 1150, 1150, 1180], i), _at([1.4, 1.3, 1.35, 1.35, 1.38], i))
                   : ApD(false, _at([0.6, 0.58, 0.6, 0.56, 0.64], i), _at([400, 380, 400, 350, 450], i), _at([0.8, 0.78, 0.8, 0.75, 0.85], i))
    }
}
func apD(_ i: Int) -> ApD { return i >= 0 && i < APD.count ? APD[i] : APD[2] }
var FMK: [Double] = [1, 1, 1, 1, 1]
func fuelP(_ i: Int) -> Double { let k = i >= 0 && i < FMK.count && FMK[i] != 0 ? FMK[i] : 1; return apD(i).fuel * k }
func apIx(_ x: Double, _ z: Double) -> Int {
    var b = 0; var m = 1e12
    for (i, r) in RW.enumerated() { let d = hypot(r.x - x, r.z - z, 0); if d < m { m = d; b = i } }
    return b
}
final class CFGT { var dep = 0, dst = 1; var free = false; var ring = 2; var st = "gate"; var gate = 0.0, dgate = 0.0 }
var CFG = CFGT()
var FS = 1.0, TOT: [Double] = [0, 0], MONEY = 0.0, NEG = 0.0
final class LEDT { var fuel = 0.0, fee = 0.0, gate = 0.0, svc = 0.0 }
var LED = LEDT()

/* ===== 항공기 조명 시스템 ===== */
var _GT: CanvasTexture? = nil
func glowTex() -> CanvasTexture {
    if let t = _GT { return t }
    let c = Canvas2D(64, 64); let g = c.getContext("2d"), r = g.createRadialGradient(32, 32, 0, 32, 32, 32)
    r.addColorStop(0, "rgba(255,255,255,1)"); r.addColorStop(0.12, "rgba(255,255,255,.7)"); r.addColorStop(0.35, "rgba(255,255,255,.22)"); r.addColorStop(0.7, "rgba(255,255,255,.05)"); r.addColorStop(1, "rgba(255,255,255,0)")
    g.fillStyle = r; g.fillRect(0, 0, 64, 64); let t = CanvasTexture(c); _GT = t; return t
}
func GL(_ c: Int, _ sz: Double) -> Sprite {
    let m = Sprite(SpriteMaterial(["map": glowTex(), "color": c, "transparent": true, "blending": AdditiveBlending, "depthWrite": false, "toneMapped": false]))
    m.scale.set(sz * 2.4, sz * 2.4, 1); return m
}
func beam() -> Group { return Group() }
final class PtLight { let k: String; let o: PointLight; let i: Double; init(_ k: String, _ o: PointLight, _ i: Double) { self.k = k; self.o = o; self.i = i } }
final class LightSet {
    var nav: [Object3D] = [], bcn: [Object3D] = [], stb: [Object3D] = [], lnd: [Object3D] = [], txi: [Object3D] = [], tof: [Object3D] = []
    var logoM: [MeshStandardMaterial] = []
    var spot: SpotLight? = nil
    var pl: [PtLight] = []
    var sp2: [SpotLight] = []
    var lm: [String: [Mesh]] = ["lnd": [], "txi": [], "tof": []]
    var ebv = 0.0, esv = 0.0
    func list(_ k: String) -> [Object3D] { switch k { case "lnd": return lnd; case "txi": return txi; case "tof": return tof; default: return [] } }
}
func buildLights(_ lg: Object3D) {
    let L = LTS!
    @discardableResult func lens(_ par: Object3D, _ x: Double, _ y: Double, _ z: Double, _ k: String?) -> Mesh {
        let m = Mesh(SphereGeometry(0.085, 10, 8), MeshBasicMaterial(["color": 0xcfd6dc, "toneMapped": false])); m.position.set(x, y, z); par.add(m); if let k = k { L.lm[k]!.append(m) }; return m
    }
    @discardableResult func at(_ o: Object3D, _ par: Object3D, _ x: Double, _ y: Double, _ z: Double, _ rx: Double = 0, _ ry: Double = 0) -> Object3D {
        o.position.set(x, y, z); o.rotation.set(rx, ry, 0, .YXZ); par.add(o); return o
    }
    // 노즈기어: 택싱등 + 스포트라이트(지면 조명)
    lens(lg, 0, -0.36, -0.16, "txi")
    do { let g = GL(0xfff4dc, 3); g.userData["gl"] = 1.0; g.position.set(0, -0.36, -0.2); lg.add(g); L.txi.append(g); let b = at(beam(), lg, 0, -0.36, -0.2, -0.2); L.txi.append(b) }
    let sp = SpotLight(0xfff1d6, 0, 300, 0.38, 1, 1); sp.position.set(0, -0.4, -0.3); let tg = sp.target; tg.position.set(0, -6, -40); lg.add(sp); lg.add(tg); L.spot = sp
    for sd in [-1.0, 1.0] {
        do { let sp2 = SpotLight(0xfff4e0, 0, 600, 0.17, 0.55, 1); sp2.position.set(sd * 2.6, -0.2, -0.7); let t2 = sp2.target; t2.position.set(sd * 2.6, -9, -70); mdl.add(sp2); mdl.add(t2); L.sp2.append(sp2) }
        // 착륙등(날개 뿌리 앞전)
        lens(mdl, sd * 2.6, -0.2, -0.66, "lnd")
        do { let g = GL(0xffffff, 3.4); g.userData["gl"] = 1.0; g.position.set(sd * 2.6, -0.2, -0.7); mdl.add(g); L.lnd.append(g); L.lnd.append(at(beam(), mdl, sd * 2.6, -0.2, -0.7, -0.07)) }
        // 활주로 이탈등(동체 옆면)
        lens(mdl, sd * 1.36, -0.62, -2.0, "tof")
        do { let g = GL(0xffffff, 1.3); g.userData["gl"] = 1.0; g.position.set(sd * 1.38, -0.62, -2.02); mdl.add(g); L.tof.append(g); L.tof.append(at(beam(), mdl, sd * 1.38, -0.62, -2.02, -0.1, -sd * (Double.pi / 2 - 0.5))) }
    }
}
struct LightE {
    var nav = false, bcn = false, stb = false, lnd = false, txi = false, tof = false, logo = false
    init() {}
    init(_ s: LightSw) { nav = s.nav != 0; bcn = s.bcn != 0; stb = s.stb != 0; lnd = s.lnd != 0; txi = s.txi != 0; tof = s.tof != 0; logo = s.logo != 0 }
    subscript(k: String) -> Bool { switch k { case "nav": return nav; case "bcn": return bcn; case "stb": return stb; case "lnd": return lnd; case "txi": return txi; case "tof": return tof; case "logo": return logo; default: return false } }
}
let LOFF = LightE()
func ltEff() -> LightE { if !elec() { return LOFF }; return ltEff0() }
func ltEff0() -> LightE {
    if LSW.auto == 0 { return LightE(LSW) }
    let p = P.position, alt = p.y * 3.281, spd = st.ias * 1.944
    let eng = [0, 1].contains { i in st.cut[i] == 0 && ew(i) != 0 && st.edead[i] == 0 }, gdn = st.gd > 0.5
    let rw = !st.air && rwAt(p.x, p.z, 2) != nil, low = alt < 10000
    let lnd = !st.dead && (st.air ? low && gdn : rw && eng)
    if st.dead { return LightE() }
    // 실제 운용 절차: 비콘=엔진 가동, 항법등=전원, 스트로브=활주로 진입~비행, 택싱등=지상 이동 중(정지·활주로 제외), 착륙등=이륙 대기/이륙/착륙(10,000ft 미만 기어 다운)
    let mv = !st.air && spd > 2 && spd < 45, tx = mv && eng && !rw
    var e = LightE()
    e.nav = eng || st.air; e.bcn = eng; e.stb = st.air || (rw && eng); e.lnd = lnd; e.txi = tx; e.tof = lnd || (mv && eng && rw); e.logo = eng && low && NI > 0.2
    return e
}
let LTI: (wing: Double, noseL: Double, noseT: Double) = (1400, 600, 1000) // 앞 조명 세기 (밝기 조절은 여기)
func objMaterial(_ o: Object3D) -> Material? {
    if let s = o as? Sprite { return s.material }
    if let m = o as? Mesh { return m.material }
    if let p = o as? Points { return p.material }
    if let l = o as? Line { return l.material }
    return nil
}
func ltApply(_ L: LightSet?, _ E: LightE, _ t: Double, _ n: Double) {
    guard let L = L else { return }
    for o in L.nav { o.visible = E.nav }
    do {
        func pu(_ x: Double, _ w: Double) -> Double { return x >= 0 && x < w ? sin(x / w * Double.pi) : 0 }
        let eb = pu(jsMod(t, 1100), 260), es = Swift.max(pu(jsMod(t, 1200), 130), pu(jsMod(t, 1200) - 190, 130))
        func fl(_ o: Object3D, _ on: Bool, _ e: Double) {
            o.visible = on && e > 0.02
            if let g = o.children.first, let m = objMaterial(g) { m.opacity = 0.4 * e; o.scale.setScalar(0.7 + 0.3 * e) }
        }
        for o in L.bcn { fl(o, E.bcn, eb) }
        for o in L.stb { fl(o, E.stb, es) }
        L.ebv = eb; L.esv = es
    }
    for k in ["lnd", "txi", "tof"] {
        for o in L.list(k) {
            o.visible = E[k]
            if let op = o.userData["op"] as? Double, o.userData["bm"] != nil, let sm = (o as? Mesh)?.material as? ShaderMaterial { sm.uniforms["uOp"]!.value = op * (0.15 + 0.85 * n) }
        }
    }
    do {
        let bo = 0.35 + 0.65 * n, fb = L.ebv * 0.6, fs = L.esv * 0.5
        for q in L.pl { let on = E[q.k]; q.o.intensity = on ? q.i * bo * (q.k == "bcn" ? fb : (q.k == "stb" ? fs : 1)) : 0 }
        for o in L.sp2 { o.intensity = E.lnd ? LTI.wing * n * n : 0 }
        for k in ["lnd", "txi", "tof"] { for m in L.lm[k]! { if E[k] { (m.material as! MeshBasicMaterial).color.setRGB(3, 2.9, 2.6) } else { (m.material as! MeshBasicMaterial).color.setHex(0xcfd6dc) } } }
    }
    if let sp = L.spot { let k = n * n; sp.intensity = ((E.lnd ? LTI.noseL : 0) + (E.txi ? LTI.noseT : 0)) * k; sp.angle = E.lnd ? 0.17 : 0.36 }
    for (i, m) in L.logoM.enumerated() { m.emissive.copy(m.color).multiplyScalar(E.logo ? (i == 2 ? 0.04 + 0.12 * n : 0.1 + 0.45 * n) : 0) }
}
let LGp = V3(), LGv = V3(), LGf = V3()
// 객실 창 조명: 야간에만 emissive 로 켜지며, 배터리가 꺼지면 어두워진다 (낮/밤 전환 sky() 후에도 다음 프레임에 다시 맞춘다)
var WINM: [MeshStandardMaterial] = []
var winPowP: Object3D? = nil
var winPowK: String? = nil
func winPow() {
    guard let P = P else { return }
    if winPowP !== P {
        winPowP = P; WINM = []
        P.traverse { o in if let m = o as? Mesh, let sm = m.material as? MeshStandardMaterial, sm.name == "win", !WINM.contains(where: { $0 === sm }) { WINM.append(sm) } }
        winPowK = nil
    }
    let pw = elec() ? 1 : 0, key = String(pw) + "/" + String(tod)
    if winPowK == key { return }
    winPowK = key
    let b: Int = tod == 2 ? (pw != 0 ? 0xd0b070 : 0x040404) : 0x333333
    let t: Int = tod == 2 ? (pw != 0 ? 0xfff4d0 : 0x040404) : (pw != 0 ? 0x777777 : 0x333333)
    func ch(_ h: Int, _ n: Int) -> Double { return Double((h >> n) & 255) }
    if WEM.value == nil { WEM.value = Vector3(1, 1, 1) }
    (WEM.value as! Vector3).set(ch(t, 16) / ch(b, 16), ch(t, 8) / ch(b, 8), ch(t, 0) / ch(b, 0))
    for m in WINM { m.emissive.setHex(b) }
}
func ltUpd(_ t: Double) {
    winPow()
    ltApply(LTS, ltEff(), t, NI)
    guard let L = LTS, let P = P else { return }
    _ = P.getWorldQuaternion(QD); LGf.set(0, -0.12, -1).applyQuaternion(QD)
    for k in ["lnd", "txi", "tof"] {
        for o in L.list(k) {
            if o.userData["gl"] == nil || !o.visible { continue }
            _ = o.getWorldPosition(LGp); LGv.copy(C.position).sub(LGp).normalize()
            let f = Swift.max(0, LGv.dot(LGf)); let dd = LGp.distanceTo(C.position)
            if let m = objMaterial(o) { m.opacity = (0.06 + 0.94 * pow(f, 4)) * Swift.min(1, Swift.max(0, (dd - 6) / 20)) }
        }
    }
}

/// 엔진 오브젝트 (원본의 engO 항목)
final class EngObj {
    let g: Group, fan: Object3D, fm: Material, blur: Mesh, flame: Object3D
    var by: Double?, bx: Double
    let es: EngSpec
    var bank: Int, dead: Double, prop: Bool
    init(g: Group, fan: Object3D, fm: Material, blur: Mesh, flame: Object3D, by: Double?, bx: Double, es: EngSpec, bank: Int, dead: Double = 0, prop: Bool = false) {
        self.g = g; self.fan = fan; self.fm = fm; self.blur = blur; self.flame = flame; self.by = by; self.bx = bx; self.es = es; self.bank = bank; self.dead = dead; self.prop = prop
    }
}
var engO: [EngObj] = []
var wingG: [Object3D] = []

/// gearG.userData 에 들어 있던 구조 (rg, wh, rate, spin, rot, doors)
final class GearLeg { let g: Group, main: Bool, sx: Double, lg: Group, x0: Double
    init(g: Group, main: Bool, sx: Double, lg: Group, x0: Double) { self.g = g; self.main = main; self.sx = sx; self.lg = lg; self.x0 = x0 } }
final class GearDoor { let g: Group, sd: Double, mx: Double; init(g: Group, sd: Double, mx: Double) { self.g = g; self.sd = sd; self.mx = mx } }
final class GearUD { var rg: [GearLeg] = [], wh: [Object3D] = [], rate = 0.0, spin = 0.0, rot: MeshStandardMaterial? = nil, doors: [GearDoor] = [] }
var gearU = GearUD()
