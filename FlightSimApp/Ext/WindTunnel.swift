import Foundation

// ext/88-windtunnel.js: 풍동 — 격자 볼츠만(LBM, D2Q9) 2D 전산유체해석 + 시각화
/* 풍동: 격자 볼츠만(LBM, D2Q9) 2D 전산유체해석 + 시각화.
   - 측면/평면: 기체 미리보기 모델을 직교 투영해 얻은 실루엣(acHook.sil)을 장애물로 흐름을 푼다.
   - 날개 단면: 편집한 날개 형상(코드·두께·테이퍼)에서 익형(NACA 0012 계열)을 만들어 받음각별 양력/항력을 푼다.
   - 동체 형상 항력 보정: 기수/꼬리 모양만 분리한 동체 측면 프로파일을 현재/기준으로 풀어 Cd 비로 fk 를 만든다.
   해석은 낮은 레이놀즈수(수백~천 단위)의 2D라 절대값은 실기체와 다르다 → 형상 비교용. 솔버는 워커에서 돌린다(없으면 메인 스레드).
   window.WT 로 노출: init(stage) / setView / setOpt / refresh / fuseFk / on(cb) / show */

struct WTFrame { var step: Int, fx: Double, fy: Double, ux: [Float], uy: [Float], rho: [Float] }

/// makeLBM(): 솔버 본체 (원본은 워커 소스 문자열로도 쓰이므로 독립 클래스로 둔다)
final class WTLBM {
    static let E: [[Int]] = [[0, 0], [1, 0], [0, 1], [-1, 0], [0, -1], [1, 1], [-1, 1], [-1, -1], [1, -1]]
    static let Wt: [Double] = [4.0 / 9, 1.0 / 9, 1.0 / 9, 1.0 / 9, 1.0 / 9, 1.0 / 36, 1.0 / 36, 1.0 / 36, 1.0 / 36]
    static let OP: [Int] = [0, 3, 4, 1, 2, 7, 8, 5, 6]
    var nx = 0, ny = 0, N = 0
    var f: UnsafeMutablePointer<Float>? = nil, g: UnsafeMutablePointer<Float>? = nil
    var ux: UnsafeMutablePointer<Float>? = nil, uy: UnsafeMutablePointer<Float>? = nil, rho: UnsafeMutablePointer<Float>? = nil
    var solid: [UInt8] = []
    var u0 = 0.12, om = 1 / 0.56, step = 0, fxA = 0.0, fyA = 0.0
    var off: [Int] = []
    deinit { free() }
    private func free() {
        f?.deallocate(); g?.deallocate(); ux?.deallocate(); uy?.deallocate(); rho?.deallocate(); f = nil; g = nil; ux = nil; uy = nil; rho = nil
    }
    func eq(_ i: Int, _ r: Double, _ u: Double, _ v: Double) -> Double {
        let E = WTLBM.E, eu = Double(E[i][0]) * u + Double(E[i][1]) * v
        return WTLBM.Wt[i] * r * (1 + 3 * eu + 4.5 * eu * eu - 1.5 * (u * u + v * v))
    }
    func initialize(_ nx: Int, _ ny: Int, _ mask: [UInt8], _ u0: Double, _ tau: Double) {
        free()
        self.nx = nx; self.ny = ny; N = nx * ny; solid = mask; self.u0 = u0; om = 1 / tau
        f = UnsafeMutablePointer<Float>.allocate(capacity: 9 * N); g = UnsafeMutablePointer<Float>.allocate(capacity: 9 * N)
        ux = UnsafeMutablePointer<Float>.allocate(capacity: N); uy = UnsafeMutablePointer<Float>.allocate(capacity: N); rho = UnsafeMutablePointer<Float>.allocate(capacity: N)
        f!.initialize(repeating: 0, count: 9 * N); g!.initialize(repeating: 0, count: 9 * N); ux!.initialize(repeating: 0, count: N); uy!.initialize(repeating: 0, count: N); rho!.initialize(repeating: 0, count: N)
        off = WTLBM.E.map { $0[1] * nx + $0[0] }; step = 0; fxA = 0; fyA = 0
        for k in 0..<N { for i in 0..<9 { f![i * N + k] = Float(solid[k] != 0 ? WTLBM.Wt[i] : eq(i, 1, u0, 0)) } }
        for k in 0..<N { ux![k] = Float(u0); rho![k] = 1 }
    }
    func stepOnce() {
        guard let f0 = f, let g0 = g, let ux = ux, let uy = uy, let rho = rho else { return }
        let E = WTLBM.E, Wt = WTLBM.Wt, OP = WTLBM.OP, N = self.N, nx = self.nx, ny = self.ny
        for k in 0..<N {
            if solid[k] != 0 { continue }
            var r = 0.0, u = 0.0, v = 0.0
            for i in 0..<9 { let q = Double(f0[i * N + k]); r += q; u += q * Double(E[i][0]); v += q * Double(E[i][1]) }
            u /= r; v /= r; rho[k] = Float(r); ux[k] = Float(u); uy[k] = Float(v); let uu = 1.5 * (u * u + v * v)
            for i in 0..<9 {
                let eu = Double(E[i][0]) * u + Double(E[i][1]) * v, q = i * N + k
                f0[q] = Float(Double(f0[q]) + om * (Wt[i] * r * (1 + 3 * eu + 4.5 * eu * eu - uu) - Double(f0[q])))
            }
        }
        var Fx = 0.0, Fy = 0.0
        for y in 1..<(ny - 1) {
            for x in 1..<(nx - 1) {
                let k = y * nx + x; if solid[k] != 0 { continue }
                for i in 0..<9 {
                    let sk = k - off[i]
                    if solid[sk] != 0 { let j = OP[i], q = Double(f0[j * N + k]); g0[i * N + k] = Float(q); Fx -= 2 * Double(E[i][0]) * q; Fy -= 2 * Double(E[i][1]) * q }
                    else { g0[i * N + k] = f0[i * N + sk] }
                }
            }
        }
        for y in 0..<ny { let a = y * nx, b = a + nx - 1, c = b - 1; for i in 0..<9 { g0[i * N + a] = Float(eq(i, 1, u0, 0)); g0[i * N + b] = g0[i * N + c] } }
        for x in 0..<nx {
            let a = x, b = (ny - 1) * nx + x
            for i in 0..<9 { if solid[a] == 0 { g0[i * N + a] = Float(eq(i, 1, u0, 0)) }; if solid[b] == 0 { g0[i * N + b] = Float(eq(i, 1, u0, 0)) } }
        }
        let t = f; f = g; g = t; step += 1; let al = step < 50 ? 1 / Double(step) : 1 / 250.0; fxA += (Fx - fxA) * al; fyA += (Fy - fyA) * al
    }
    func out() -> WTFrame {
        return WTFrame(step: step, fx: fxA, fy: fyA, ux: Array(UnsafeBufferPointer(start: ux, count: N)), uy: Array(UnsafeBufferPointer(start: uy, count: N)), rho: Array(UnsafeBufferPointer(start: rho, count: N)))
    }
}

// ---- 솔버 실행기: 워커(백그라운드 스레드)에서 돌리고 결과는 메인 큐로 ----
final class WTSim {
    private let cb: (WTFrame) -> Void
    private var alive = true, gen = 0
    private let lock = NSLock()
    private let q = DispatchQueue(label: "wt.sim")
    init(_ cb: @escaping (WTFrame) -> Void) { self.cb = cb }
    private func curGen() -> Int { lock.lock(); defer { lock.unlock() }; return gen }
    private func isAlive() -> Bool { lock.lock(); defer { lock.unlock() }; return alive }
    func initSim(_ nx: Int, _ ny: Int, _ mask: [UInt8], _ u0: Double, _ tau: Double) {
        stop(); let g = curGen()
        q.async { [weak self] in
            let S = WTLBM(); S.initialize(nx, ny, mask, u0, tau)
            while let me = self, me.curGen() == g, me.isAlive() {
                let t0 = performanceNow(); var n = 0
                while performanceNow() - t0 < 12 && n < 40 { S.stepOnce(); n += 1 }
                let o = S.out()
                DispatchQueue.main.async { if me.isAlive() && me.curGen() == g { me.cb(o) } }
                Thread.sleep(forTimeInterval: 0.001)
            }
        }
    }
    func stop() { lock.lock(); gen += 1; lock.unlock() }
    func kill() { lock.lock(); alive = false; lock.unlock(); stop() }
}

/// 마스크(장애물) + 부가 정보
struct WTMask {
    var mask: [UInt8], hi: [UInt8]? = nil, nx: Int, ny: Int, href: Double
    var chord: Double? = nil, tc: Double? = nil, eta: Double? = nil, span: Double? = nil, scale: Double = 1, mode = "", len: Double? = nil, wid: Double? = nil
    var path: ((Canvas2DContext) -> Void)? = nil
}
/// WT.res
struct WTRes { var view = "", step = 0, cd = 0.0, cl = 0.0, ready = 0.0; var href: Double? = nil, chord: Double? = nil, tc: Double? = nil, len: Double? = nil, wid: Double? = nil, re: Double? = nil }

/// window.WT
final class WTT {
    var on: ((WTRes?) -> Void)? = nil
    var view = "side", field = "speed", streams = true, aoa = 6.0, eta = 0.35, vis = false
    var res: WTRes? = nil, run = 0
    var type: (() -> ACTItem?)? = nil
    func initStage(_ st: El) { WTK.initStage(st) }   // WT.init(stage)
    func show(_ on: Bool) { WTK.show(on) }
    func setView(_ v: String) { view = v; refresh() }
    func setOpt(aoa a: Double? = nil, eta e: Double? = nil, field fl: String? = nil, streams sm: Bool? = nil) {
        let rs = (a != nil && a! != aoa) || (e != nil && e! != eta)
        if let a = a { aoa = a }; if let e = e { eta = e }; if let fl = fl { field = fl }; if let sm = sm { streams = sm }
        if rs && view == "wing" { refresh() }
    }
    func refresh() { WTK.refresh() }
    func fuseFk(_ spec: Spec, _ cb: @escaping (Double, Double?, Double?) -> Void, _ prog: ((Double) -> Void)? = nil) { WTK.fuseFk(spec, cb, prog) }
}
var WT: WTT? = nil

enum WTK {
    // ---- 마스크 만들기 ----
    static let NX = 240, NY = 140, U0 = 0.12, TAU = 0.56, HR = 4
    static func NACA(_ c: Double) -> Double { return 5 * (0.2969 * c.squareRoot() - 0.126 * c - 0.3516 * c * c + 0.2843 * c * c * c - 0.1036 * c * c * c * c) }
    static func toI(_ x: Double) -> Int { return x.isFinite && abs(x) < 2e9 ? Int(x) : 0 }
    static func wingSec(_ spec: Spec, _ eta: Double, _ aoa: Double) -> WTMask {   // 익형 단면: 코드/두께/받음각 → 마스크
        var WS: [[Double]] = [[0, -1.45, 2.5, 0.5], [2.4, -0.67, 2.55, 0.32], [8.8, 1.42, 2.45, 0.09]]
        if spec.wtp != 1 || spec.wth != 1 { for i in 0..<WS.count { let f = 1 + (spec.wtp - 1) * WS[i][0] / 8.8; WS[i][1] = WS[i][2] - (WS[i][2] - WS[i][1]) * f; WS[i][3] *= spec.wth } }
        let x = eta * 8.8, k = x < 2.4 ? 0 : 1, a = WS[k], b = WS[k + 1], t = (x - a[0]) / (b[0] - a[0])
        let le = a[1] + (b[1] - a[1]) * t, te = a[2] + (b[2] - a[2]) * t, th = a[3] + (b[3] - a[3]) * t, ch = te - le, tc = th / ch
        let C = 96.0, cx0 = Double(NX) * 0.3, cy0 = Double(NY) / 2, ca = cos(aoa), sa = -sin(aoa)
        var m = [UInt8](repeating: 0, count: NX * NY)
        for j in 0..<NY {
            for i in 0..<NX {
                let dx = Double(i) + 0.5 - cx0, dy = Double(j) + 0.5 - cy0, xl = (dx * ca + dy * sa) / C + 0.25, yl = (-dx * sa + dy * ca) / C   // 4분의 1 코드 기준 회전(앞전이 위로)
                if xl <= 0 || xl >= 1 { continue }
                if abs(yl) <= NACA(xl) * tc { m[j * NX + i] = 1 }
            }
        }
        let path: (Canvas2DContext) -> Void = { ctx in
            let ca2 = cos(aoa), sa2 = sin(aoa); var pts: [(Double, Double)] = []
            for q in 0...60 { let c = Double(q) / 60, xr = (c - 0.25) * C, yr = NACA(c) * tc * C; pts.append((xr, yr)) }
            for q in stride(from: 60, through: 0, by: -1) { let c = Double(q) / 60, xr = (c - 0.25) * C, yr = -NACA(c) * tc * C; pts.append((xr, yr)) }
            ctx.beginPath()
            for (i, p) in pts.enumerated() {
                let xr = p.0, yr = p.1, gx = cx0 + xr * ca2 + yr * sa2, gy = cy0 - xr * sa2 + yr * ca2, X = gx * Double(HR), Y = (Double(NY) - gy) * Double(HR)
                if i != 0 { ctx.lineTo(X, Y) } else { ctx.moveTo(X, Y) }
            }
            ctx.closePath(); ctx.fillStyle = "#cdd6de"; ctx.fill()
        }
        return WTMask(mask: m, nx: NX, ny: NY, href: C, chord: ch, tc: tc, eta: eta, span: x, scale: C / ch, mode: "wing", path: path)
    }
    static func fuseProf(_ fn: Double, _ tf: Double, _ nx: Int, _ ny: Int) -> WTMask {
        let sp = Spec(); sp.fn = fn; sp.tf = tf; let P = fusPR(sp), L = Double(nx) * 0.72, s = L / 21.4; var m = [UInt8](repeating: 0, count: nx * ny); let x0 = Double(nx) * 0.12
        for j in 0..<ny {
            for i in 0..<nx {
                let z = (Double(i) + 0.5 - x0) / s - 10.6; if z < -10.6 || z > 10.8 { continue }
                var q = 1; while q < P.count - 1 && z > P[q][0] { q += 1 }
                let A = P[q - 1], B = P[q], r = A[1] + (B[1] - A[1]) * Swift.max(0, Swift.min(1, (z - A[0]) / (B[0] - A[0])))
                if abs(Double(j) + 0.5 - Double(ny) / 2) <= r * s { m[j * nx + i] = 1 }
            }
        }
        return WTMask(mask: m, nx: nx, ny: ny, href: 3 * s)
    }
    // ---- 색 지도 ----
    static func lut(_ st: [[Double]]) -> [UInt8] {
        var L = [UInt8](repeating: 0, count: 256 * 3)
        for i in 0..<256 {
            let v = Double(i) / 255; var q = 1; while q < st.count - 1 && v > st[q][0] { q += 1 }
            let a = st[q - 1], b = st[q], t = Swift.max(0, Swift.min(1, (v - a[0]) / (b[0] - a[0])))
            for c in 0..<3 { L[i * 3 + c] = UInt8(truncatingIfNeeded: toI(a[1 + c] + (b[1 + c] - a[1 + c]) * t)) }
        }
        return L
    }
    static let LUT_SP = lut([[0, 8, 20, 70], [0.25, 25, 90, 190], [0.5, 90, 190, 225], [0.62, 235, 242, 248], [0.72, 250, 215, 100], [0.86, 238, 110, 45], [1, 150, 18, 40]])
    static let LUT_DV = lut([[0, 40, 110, 255], [0.35, 20, 60, 140], [0.5, 10, 22, 34], [0.65, 150, 50, 50], [1, 255, 120, 60]])

    final class Part { var x = 0.0, y = 0.0, a = 0.0, px = 0.0, py = 0.0 }
    static var stage: El? = nil, cv: El? = nil, cx: Canvas2DContext! = nil
    static var fc: Canvas2D! = nil, fx_: Canvas2DContext! = nil, fimg: ImageData! = nil
    static var mc: Canvas2D! = nil, mx: Canvas2DContext! = nil, trail: Canvas2D! = nil, tx: Canvas2DContext! = nil
    static var sim: WTSim? = nil, cur: WTMask? = nil, frame: WTFrame? = nil, parts: [Part]? = nil, raf: TimerID? = nil
    static var fkSim: [WTSim?] = [nil, nil], fkCache: [String: Double] = [:]

    static func emit() { if let on = WT!.on { on(WT!.res) } }
    static func initStage(_ st: El) {
        if cv != nil { return }
        stage = st; let c = document.createElement("canvas"); cv = c; c.id = "awt"; cx = c.getContext("2d")
        c.style.cssText = "position:absolute;inset:0;width:100%;height:100%;display:none;border-radius:8px;background:#06101a"; st.appendChild(c)
        fc = Canvas2D(NX, NY); fx_ = fc.getContext("2d"); fimg = fx_.createImageData(NX, NY)
        mc = Canvas2D(NX * HR, NY * HR); mx = mc.getContext("2d")
        trail = Canvas2D(300, 150); tx = trail.getContext("2d")
    }
    static func show(_ on: Bool) {
        let W = WT!; W.vis = on; guard let c = cv else { return }
        c.style["display"] = on ? "block" : "none"
        if on { if raf == nil { raf = requestAnimationFrame { loop() } }; if sim == nil || cur == nil { W.refresh() } }
        else { if let s = sim { s.stop() }; clearTimeout(raf); raf = nil }
    }
    static func mkMask() -> WTMask? {
        let W = WT!
        if W.view == "wing" { guard let tp = W.type, let t = tp() else { return nil }; return wingSec(specOf(t), W.eta, W.aoa * Double.pi / 180) }
        guard let r = acHook.sil(W.view == "top" ? "top" : "side", NX * HR, NY * HR) else { return nil }
        let W2 = NX * HR; var m = [UInt8](repeating: 0, count: NX * NY)
        for j in 0..<NY { for i in 0..<NX {
            var n = 0; for b in 0..<HR { for a in 0..<HR { n += Int(r.mask[(j * HR + b) * W2 + i * HR + a]) } }
            m[j * NX + i] = n > HR * HR / 2 ? 1 : 0
        } }
        return WTMask(mask: m, hi: r.mask, nx: NX, ny: NY, href: r.vh * r.s / Double(HR), scale: r.s / Double(HR), mode: W.view, len: r.hh, wid: r.vh)
    }
    static func refresh() {
        let W = WT!; guard let c = cv, W.vis else { return }
        guard let m = mkMask() else { return }
        cur = m; frame = nil; W.res = WTRes(view: W.view, step: 0, cd: 0, cl: 0, ready: 0)
        if sim == nil {
            sim = WTSim { d in
                frame = d; guard let m = cur else { return }
                let q = 0.5 * U0 * U0 * m.href
                var r = WTRes(view: m.mode, step: d.step, cd: d.fx / q, cl: d.fy / q, ready: Swift.min(1, Double(d.step) / 3500))
                r.href = m.href; r.chord = m.chord; r.tc = m.tc; r.len = m.len; r.wid = m.wid; r.re = U0 * m.href / ((TAU - 0.5) / 3)
                WT!.res = r; emit()
            }
        }
        sim!.initSim(m.nx, m.ny, m.mask, U0, TAU)
        parts = nil; let tw = c.clientWidth * 2, th = c.clientHeight * 2
        trail.width = tw != 0 ? toI(tw) : 800; trail.height = th != 0 ? toI(th) : 400
        // 마스크 캔버스(기체 그림, 고해상도)
        mx.clearRect(0, 0, Double(mc.width), Double(mc.height))
        if let hm = m.hi {
            let W2 = NX * HR, H2 = NY * HR, im = mx.createImageData(W2, H2); var d = im.data
            for j in 0..<H2 {
                let o = (H2 - 1 - j) * W2 * 4, q = j * W2
                for i in 0..<W2 where hm[q + i] != 0 { let p = o + i * 4; d[p] = 205; d[p + 1] = 214; d[p + 2] = 222; d[p + 3] = 255 }
            }
            im.data = d; mx.putImageData(im, 0, 0)
        } else if let path = m.path { path(mx) }
    }
    static func spawn(_ p: Part) { let a: Double = random(), b: Double = random(); p.x = a * 3; p.y = 1 + b * Double(NY - 2); p.a = 0; p.px = p.x; p.py = p.y }
    static func loop() {
        raf = requestAnimationFrame { loop() }
        let Wt = WT!
        guard Wt.vis, let cvE = cv, let curM = cur, let d = frame else { return }
        let W = cvE.clientWidth, H = cvE.clientHeight, dpr = Swift.min(devicePixelRatio, 2); if W < 8 || H < 8 { return }
        if cvE.width != jsRound(W * dpr) || cvE.height != jsRound(H * dpr) { cvE.width = jsRound(W * dpr); cvE.height = jsRound(H * dpr); trail.width = Int(cvE.width); trail.height = Int(cvE.height) }
        let cw = cvE.width, ch = cvE.height
        let sc = Swift.min(cw / Double(NX), ch / Double(NY)), ox = (cw - Double(NX) * sc) / 2, oy = (ch - Double(NY) * sc) / 2
        let ux = d.ux, uy = d.uy, rho = d.rho, m = curM.mask, fld = Wt.field
        // 필드 색칠
        var px = fimg.data
        for j in 0..<NY {
            for i in 0..<NX {
                let k = j * NX + i, p = ((NY - 1 - j) * NX + i) * 4; var r: UInt8, g: UInt8, b: UInt8
                if m[k] != 0 { px[p] = 14; px[p + 1] = 24; px[p + 2] = 34; px[p + 3] = 255; continue }
                if fld == "speed" {
                    let v = hypot(Double(ux[k]), Double(uy[k]), 0) / U0, q = Swift.max(0, Swift.min(255, toI(v / 1.7 * 255))) * 3; r = LUT_SP[q]; g = LUT_SP[q + 1]; b = LUT_SP[q + 2]
                } else if fld == "vort" {
                    var w = 0.0; if i > 0 && i < NX - 1 && j > 0 && j < NY - 1 { w = Double(uy[k + 1]) - Double(uy[k - 1]) - (Double(ux[k + NX]) - Double(ux[k - NX])) }
                    let q = Swift.max(0, Swift.min(255, toI(128 + w / U0 * 210))) * 3; r = LUT_DV[q]; g = LUT_DV[q + 1]; b = LUT_DV[q + 2]
                } else {
                    let pr = (Double(rho[k]) - 1) * 3 / (U0 * U0), q = Swift.max(0, Swift.min(255, toI(128 + pr * 55))) * 3; r = LUT_DV[q]; g = LUT_DV[q + 1]; b = LUT_DV[q + 2]
                }
                px[p] = r; px[p + 1] = g; px[p + 2] = b; px[p + 3] = 255
            }
        }
        fimg.data = px; fx_.putImageData(fimg, 0, 0)
        cx.fillStyle = "#06101a"; cx.fillRect(0, 0, cw, ch); cx.imageSmoothingEnabled = true; cx.imageSmoothingQuality = "high"
        cx.drawImage(fc, ox, oy, Double(NX) * sc, Double(NY) * sc)
        // 유선(입자 궤적)
        if Wt.streams {
            if parts == nil {
                var ps: [Part] = []
                for _ in 0..<900 { let p = Part(); spawn(p); let q: Double = random(); p.x = q * Double(NX); ps.append(p) }
                parts = ps
            }
            tx.globalCompositeOperation = "destination-out"; tx.fillStyle = "rgba(0,0,0,.13)"; tx.fillRect(0, 0, Double(trail.width), Double(trail.height)); tx.globalCompositeOperation = "source-over"
            tx.strokeStyle = "rgba(255,255,255,.55)"; tx.lineWidth = Swift.max(1, sc * 0.35); tx.beginPath()
            let dt = 9.0
            for p in parts! {
                let i = toI(p.x), j = toI(p.y)
                if i < 0 || i >= NX - 1 || j < 0 || j >= NY - 1 || m[j * NX + i] != 0 || p.a > 260 { spawn(p); continue }
                let fxp = p.x - Double(i), fyp = p.y - Double(j), k = j * NX + i
                let u = (Double(ux[k]) * (1 - fxp) + Double(ux[k + 1]) * fxp) * (1 - fyp) + (Double(ux[k + NX]) * (1 - fxp) + Double(ux[k + NX + 1]) * fxp) * fyp
                let v = (Double(uy[k]) * (1 - fxp) + Double(uy[k + 1]) * fxp) * (1 - fyp) + (Double(uy[k + NX]) * (1 - fxp) + Double(uy[k + NX + 1]) * fxp) * fyp
                let nx_ = p.x + u * dt, ny_ = p.y + v * dt
                tx.moveTo(ox + p.x * sc, oy + (Double(NY) - p.y) * sc); tx.lineTo(ox + nx_ * sc, oy + (Double(NY) - ny_) * sc); p.x = nx_; p.y = ny_; p.a += 1
            }
            tx.stroke(); cx.drawImage(trail, 0, 0)
        }
        // 기체 실루엣
        cx.drawImage(mc, ox, oy, Double(NX) * sc, Double(NY) * sc)
        cx.fillStyle = "rgba(255,255,255,.75)"; cx.font = "600 " + jsNumberString(Double(jsRound(11 * dpr))) + "px system-ui,sans-serif"
        cx.fillText("→ 바람 (" + (fld == "speed" ? "색: 속도" : fld == "vort" ? "색: 와도" : "색: 압력") + ")", ox + 8 * dpr, oy + 16 * dpr)
        // 범례
        let lg = LUT_SP, bw = (fld == "speed" ? 120.0 : 200.0) * dpr, bh = 8 * dpr, bx = ox + Double(NX) * sc - bw - 10 * dpr, by = oy + Double(NY) * sc - bh - 22 * dpr
        if fld == "speed" {
            var i = 0.0; while i < bw { let q = toI(i / bw * 255) * 3; cx.fillStyle = "rgb(" + String(lg[q]) + "," + String(lg[q + 1]) + "," + String(lg[q + 2]) + ")"; cx.fillRect(bx + i, by, 1, bh); i += 1 }
            cx.fillStyle = "#cfe6f5"; cx.fillText("0", bx, by + bh + 12 * dpr); cx.fillText("1.7 U", bx + bw - 26 * dpr, by + bh + 12 * dpr)
        } else {
            let ld = LUT_DV
            var i = 0.0; while i < bw { let q = toI(i / bw * 255) * 3; cx.fillStyle = "rgb(" + String(ld[q]) + "," + String(ld[q + 1]) + "," + String(ld[q + 2]) + ")"; cx.fillRect(bx + i, by, 1, bh); i += 1 }
            cx.fillStyle = "#cfe6f5"
            let lo = fld == "vort" ? "시계 회전" : "저압", hi = fld == "vort" ? "반시계 회전" : "고압"; cx.fillText(lo, bx, by + bh + 12 * dpr); let tw = cx.measureText(hi).width; cx.fillText(hi, bx + bw - tw, by + bh + 12 * dpr)
        }
    }
    // ---- 동체 형상 항력 보정(fk) ----
    static let FK_STEPS = 4200.0
    static func fuseRun(_ fn: Double, _ tf: Double, _ done: @escaping (Double) -> Void, _ prog: ((Double) -> Void)?) -> WTSim? {
        let key = toFixed(fn, 3) + "/" + toFixed(tf, 3)
        if let c = fkCache[key] { done(c); return nil }
        let nx = 224, ny = 80, pr = fuseProf(fn, tf, nx, ny)
        var s: WTSim! = nil
        s = WTSim { d in
            let q = 0.5 * U0 * U0 * pr.href; if let p = prog { p(Swift.min(1, Double(d.step) / FK_STEPS)) }
            if Double(d.step) >= FK_STEPS { s.kill(); fkCache[key] = d.fx / q; done(fkCache[key]!) }
        }
        s.initSim(nx, ny, pr.mask, U0, TAU); return s
    }
    static func fuseFk(_ spec: Spec, _ cb: @escaping (Double, Double?, Double?) -> Void, _ prog: ((Double) -> Void)?) {   // cb(fk, cdCur, cdRef)
        for s in fkSim { s?.kill() }; fkSim = [nil, nil]
        var a: Double? = nil, b: Double? = nil, pa = 0.0, pb = 0.0
        func fin() { guard let a = a, let b = b else { return }; let fk = Swift.max(0.75, Swift.min(1.4, a / b)); cb(fk, a, b) }
        func pp() { if let p = prog { p((pa + pb) / 2) } }
        if spec.fn == 1 && spec.tf == 1 { cb(1, nil, nil); return }
        fkSim[0] = fuseRun(spec.fn, spec.tf, { v in a = v; fin() }, { p in pa = p; pp() }); if a != nil { pa = 1 }
        fkSim[1] = fuseRun(1, 1, { v in b = v; fin() }, { p in pb = p; pp() }); if b != nil { pb = 1 }
    }
}

func ext88wt_initWindTunnel() { WT = WTT() }
