// js/ext/84b-ifescreens.js 변환
/* ===== 좌석 등 화면(IFE) 2: 터치로 조작하는 기내 엔터테인먼트 =====
 객실 시점에서 좌석 화면을 누르면 실제 기내 화면처럼 동작한다(84-cabin 의 ifeBuild 가 IFE2.make 를 부른다).
 - 화면 흐름: 꺼짐 -> 환영 -> 홈(영화·TV·음악·게임·비행 지도·비행 정보) -> 각 앱. 모든 앱에 '홈/뒤로' 버튼.
 - 영화: 목록(5편) -> 재생(움직이는 장면, 이전/다음 편, 아래 진행 막대를 눌러 이동). 좌석마다 따로 재생 시작 시각을 가져 진행 막대가 제각각 간다. 끝나면 다음 편.
 - 음악: 목록(3곡) -> 재생(앨범 이미지, 음 막대 움직임, 이전/다음 곡, 진행 막대).
 - TV: 실시간 뉴스 화면(시계·자막이 흐름). 게임: 스카이 러너(왼쪽/오른쪽 누르기로 차선 이동, 구름·새 피하기, 점수·최고점, 끝나면 가운데를 눌러 다시).
 - 비행 지도: 실제 위치·방향·출발/도착·남은 거리·도착 예정 1초마다. 비행 정보: 고도·대기속도·마하·방향·상승/하강률·외기온도·남은 거리·도착까지·비행 단계.
 - 움직이는 화면은 객실 시점이고 그 화면을 보는 좌석이 있을 때만 다시 그린다(영상 12번/초, 지도·정보 1번/초). 화면 종류마다 InstancedMesh 한 개(좌석 수 0이면 숨김).
 - 진행 막대는 인스턴스 속성(aProg)과 셰이더로 그려 좌석마다 다른 값을 쓴다.
 `?noifescreens` 로 끄면 예전 화면(지도·메뉴·환영·꺼짐)으로 돌아간다. (셰이더 조각은 GLSL 대신 MSL 규약)
 변환 메모: JS 의 kind/bright 배열(호출자와 공유)은 참조 상자 `IfeBox` 로, seats[i] 는 인덱스로, CV.on/CV.ife.kinds 는 클로저로 받는다. */
import Foundation

final class IfeBox<T> { var a: [T]; init(_ a: [T]) { self.a = a } }
final class IfeTex { let c: Canvas2D; let g: Canvas2DContext; let t: CanvasTexture; init(_ c: Canvas2D, _ g: Canvas2DContext, _ t: CanvasTexture) { self.c = c; self.g = g; self.t = t } }
final class IFE2Inst {
    var scr: [String: InstancedMesh] = [:]
    var apply: () -> Void = {}
    var bright: IfeBox<Double>
    var tap: (Intersection) -> Bool = { _ in false }
    var tex: (String) -> IfeTex = { _ in fatalError() }
    var kind: IfeBox<String>
    var t0: () -> [Double] = { [] }
    var go: (Int, String) -> Void = { _, _ in }
    init(_ b: IfeBox<Double>, _ k: IfeBox<String>) { bright = b; kind = k }
}
final class IFE2T {
    /// IFE2.make(G, seats, kind, place, CV)
    var make: (_ G: Object3D, _ N: Int, _ kind: IfeBox<String>, _ place: @escaping (Int) -> Matrix4, _ isOn: @escaping () -> Bool, _ setKinds: @escaping ([String: Int]) -> Void) -> IFE2Inst
    init(_ m: @escaping (Object3D, Int, IfeBox<String>, @escaping (Int) -> Matrix4, @escaping () -> Bool, @escaping ([String: Int]) -> Void) -> IFE2Inst) { make = m }
}
var IFE2: IFE2T? = nil

private struct IfeMov { let t: String; let m: Double; let c: [String] }
private struct IfeMus { let t: String; let a: String; let m: Double; let c: [String] }
private struct IfeFD {
    var ok = false, px = 0.0, pz = 0.0, hd = 0.0
    var dep: Rwy? = nil, dst: Rwy? = nil
    var kmh = 0.0, kt = 0.0, ft = 0.0, vs = 0.0, mach = 0.0, oat = 15.0, dkm = 0.0, eta = "--:--", air = 0.0
}
private struct IfeSpec { var d: (Canvas2DContext, Double) -> Void; var dyn: Double = 0; var prog: Double = 0 }
private struct IfeStar { var a: Double, r: Double, z: Double }
private struct IfeTree { var x: Double, h: Double, w: Double }
private struct IfeObs { var l: Int; var y: Double; var t: Bool }

private enum IF2 {
    static let W = 512.0, H = 358.0
    static let T0 = performanceNow() / 1000
    static func tnow() -> Double { return performanceNow() / 1000 }
    static let MOV: [IfeMov] = [IfeMov(t: "해변의 일몰", m: 112, c: ["#ff9a4d", "#6b2d5c"]), IfeMov(t: "도시의 밤", m: 96, c: ["#1c2b5a", "#e0a24a"]), IfeMov(t: "산을 넘어서", m: 104, c: ["#4f8fd6", "#e8f1fa"]), IfeMov(t: "별의 노래", m: 88, c: ["#0b0b2a", "#7a4cc2"]), IfeMov(t: "숲속의 아침", m: 127, c: ["#2d5d3a", "#e6e0a0"])]
    static let MUS: [IfeMus] = [IfeMus(t: "Blue Horizon", a: "Aria Lane", m: 4.0, c: ["#1d3b6b", "#4fa3e0"]), IfeMus(t: "Midnight Runway", a: "The Glidepath", m: 3.5, c: ["#3d1b4d", "#c255a8"]), IfeMus(t: "Cloud Nine", a: "Nova Sky", m: 3.8, c: ["#14412f", "#5cc48a"])]
    static let PAGES = ["off", "wel", "home", "movies", "tv", "music", "games", "game", "map", "info", "p0", "p1", "p2", "p3", "p4", "m0", "m1", "m2"]
    static func inR(_ r: [Double], _ x: Double, _ y: Double) -> Bool { return x >= r[0] && x <= r[0] + r[2] && y >= r[1] && y <= r[1] + r[3] }
    static func rr(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r0: Double) {
        let r = Swift.min(r0, w / 2, h / 2); g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath()
    }
    static func TX(_ g: Canvas2DContext, _ s: String, _ x: Double, _ y: Double, _ sz: Double, _ col: String = "#fff", _ al: String = "left", _ wt: String = "bold") {
        g.font = wt + " " + jsNumberString(sz) + "px sans-serif"; g.textAlign = al; g.textBaseline = "alphabetic"; g.fillStyle = col; g.fillText(s, x, y)
    }
    static func tri(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ s: Double, _ dir: Double, _ col: String = "#fff") {
        g.fillStyle = col; g.beginPath()
        if dir < 0 { g.moveTo(x + s, y - s); g.lineTo(x - s * 0.8, y); g.lineTo(x + s, y + s) } else { g.moveTo(x - s, y - s); g.lineTo(x + s * 0.8, y); g.lineTo(x - s, y + s) }
        g.closePath(); g.fill()
    }
    static func plane(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ s: Double, _ rot: Double, _ col: String = "#fff") {
        g.save(); g.translate(x, y); g.rotate(rot); g.scale(s, s); g.fillStyle = col; g.beginPath()
        g.moveTo(0, -20); g.quadraticCurveTo(3, -18, 3, -10); g.lineTo(3, -4); g.lineTo(20, 6); g.lineTo(20, 10); g.lineTo(3, 5); g.lineTo(2.5, 14); g.lineTo(8, 19); g.lineTo(8, 22); g.lineTo(0, 19.5)
        g.lineTo(-8, 22); g.lineTo(-8, 19); g.lineTo(-2.5, 14); g.lineTo(-3, 5); g.lineTo(-20, 10); g.lineTo(-20, 6); g.lineTo(-3, -4); g.lineTo(-3, -10); g.quadraticCurveTo(-3, -18, 0, -20); g.fill(); g.restore()
    }
    static func gloss(_ g: Canvas2DContext) {
        let gr = g.createLinearGradient(0, 0, W * 0.7, H); gr.addColorStop(0, "rgba(255,255,255,.10)"); gr.addColorStop(0.45, "rgba(255,255,255,.03)"); gr.addColorStop(0.46, "rgba(255,255,255,0)"); g.fillStyle = gr; g.fillRect(0, 0, W, H)
    }
    static func logo(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ sz: Double, _ a: Double? = nil) {
        g.save(); g.globalAlpha = a ?? 1; plane(g, x, y, sz / 40, -0.5, "#7fc4ff"); TX(g, "FLIGHTSIM AIR", x + sz * 0.6, y + sz * 0.2, sz * 0.55, "#e8f3ff"); g.restore()
    }
    static let BK: [Double] = [8, 6, 76, 36]
    static func backBtn(_ g: Canvas2DContext, _ label: String = "홈") {
        g.fillStyle = "rgba(0,0,0,.45)"; rr(g, BK[0], BK[1], BK[2], BK[3], 18); g.fill(); tri(g, BK[0] + 20, BK[1] + 18, 7, -1, "#fff"); TX(g, label, BK[0] + 32, BK[1] + 24, 15)
    }
    static func clk() -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return padStart(String(c.hour ?? 0), 2, "0") + ":" + padStart(String(c.minute ?? 0), 2, "0")
    }
    static func bar(_ g: Canvas2DContext, _ title: String) {
        g.fillStyle = "rgba(0,0,0,.45)"; g.fillRect(0, 0, W, 48); TX(g, title, W / 2, 31, 18, "#fff", "center"); TX(g, clk(), W - 14, 31, 15, "#9fb6d0", "right")
    }
    // ----- 비행 데이터 -----
    static func fd() -> IfeFD {
        var o = IfeFD()
        let ok = st != nil
        o.ok = ok
        if !ok { return o }
        o.px = P.position.x; o.pz = P.position.z
        let f = V3(0, 0, -1).applyQuaternion(P.quaternion); o.hd = atan2(f.x, -f.z); o.dep = RW[CFG.dep]; o.dst = CFG.free ? nil : RW[CFG.dst]
        let sp = st.v.length(), y = Swift.max(0, P.position.y)
        o.kmh = jsRound(sp * 3.6); o.kt = jsRound(sp * 1.944); o.ft = Swift.max(0, jsRound(y * 3.281 / 10) * 10); o.vs = jsRound(st.v.y * 196.85 / 50) * 50
        o.mach = sp / (340.3 - 0.0045 * Swift.min(y, 11000)); o.oat = Swift.max(-56.5, 15 - 6.5 * y / 1000); o.air = st.air ? 1 : 0
        if let dst = o.dst {
            let d = hypot(dst.x - o.px, dst.z - o.pz, 0); o.dkm = d / 1000; let s = d / Swift.max(60, sp)
            o.eta = jsNumberString(floor(s / 3600)) + ":" + padStart(jsNumberString(jsMod(floor(s / 60), 60)), 2, "0")
        }
        return o
    }
    // ----- 화면 그리기 -----
    static var rs = 7.0
    static func rnd() -> Double { rs = jsMod(rs * 16807, 2147483647); return rs / 2147483647 }
    static var city: [[[Double]]] = []
    static var ridge: [[Double]] = []
    static var stars: [IfeStar] = []
    static var trees: [[IfeTree]] = []
    static func initSK() { // 영상용 고정 난수 자료
        city = []; for l in 0..<3 { var a: [[Double]] = []; var x = -20.0; while x < W + 240 { let w = 22 + rnd() * 34; let h = 40 + rnd() * Double(60 + l * 30); a.append([x, w, h]); x += w + rnd() * 6 }; city.append(a) }
        ridge = []; for l in 0..<3 { var a: [Double] = []; let ld = Double(l); for i in 0...40 { let id = Double(i); a.append(sin(id * 0.7 + ld * 2) * 28 + sin(id * 1.9 + ld) * 14 + sin(id * 0.23 + ld * 5) * 34) }; ridge.append(a) }
        stars = []; for _ in 0..<120 { let a = rnd() * 6.283; let r = rnd() * 260; let z = rnd(); stars.append(IfeStar(a: a, r: r, z: z)) }
        trees = []; for l in 0..<2 { var a: [IfeTree] = []; for i in 0..<14 { let x = Double(i) * (W / 12) + rnd() * 30; let h = 80 + rnd() * 60 + Double(l) * 30; let w = 10 + rnd() * 8; a.append(IfeTree(x: x, h: h, w: w)) }; trees.append(a) }
    }
    static func videoScene(_ g: Canvas2DContext, _ i: Int, _ t: Double) {
        let m = MOV[i]
        if i == 0 {
            let sg = g.createLinearGradient(0, 0, 0, 210); sg.addColorStop(0, "#1d2650"); sg.addColorStop(0.55, m.c[1]); sg.addColorStop(1, m.c[0]); g.fillStyle = sg; g.fillRect(0, 0, W, H)
            let sy = 150 + sin(t * 0.15) * 14, sx = 300.0; let gl = g.createRadialGradient(sx, sy, 6, sx, sy, 120); gl.addColorStop(0, "rgba(255,230,160,.95)"); gl.addColorStop(0.25, "rgba(255,170,90,.5)"); gl.addColorStop(1, "rgba(255,120,60,0)"); g.fillStyle = gl; g.fillRect(0, 0, W, 260)
            g.fillStyle = "#ffe9b0"; g.beginPath(); g.arc(sx, sy, 22, 0, 7); g.fill()
            let sea = g.createLinearGradient(0, 210, 0, H); sea.addColorStop(0, "#c8683c"); sea.addColorStop(1, "#1c2447"); g.fillStyle = sea; g.fillRect(0, 210, W, H - 210)
            for k in 0..<16 { let kd = Double(k); let y = 214 + kd * kd * 0.55, w = 60 + kd * 14 + sin(t * 1.5 + kd) * 12; g.fillStyle = "rgba(255,226,170," + jsNumberString(0.55 - kd * 0.03) + ")"; g.fillRect(sx - w / 2 + sin(t + kd * 1.7) * 6, y, w, 2) }
            for k in 0..<3 { let kd = Double(k); let bx = jsMod(t * 22 + kd * 170, W + 60) - 30, by = 70 + kd * 22 + sin(t * 3 + kd) * 4; g.strokeStyle = "#2a1d33"; g.lineWidth = 2; g.beginPath(); g.moveTo(bx - 8, by); g.quadraticCurveTo(bx - 4, by - 6 + sin(t * 9 + kd) * 3, bx, by); g.quadraticCurveTo(bx + 4, by - 6 + sin(t * 9 + kd) * 3, bx + 8, by); g.stroke() }
        } else if i == 1 {
            let sg = g.createLinearGradient(0, 0, 0, H); sg.addColorStop(0, "#070a1c"); sg.addColorStop(1, m.c[0]); g.fillStyle = sg; g.fillRect(0, 0, W, H)
            g.fillStyle = "rgba(255,255,255,.7)"; for k in 0..<40 { g.fillRect(Double((k * 53) % 512), Double((k * 37) % 120), 1.5, 1.5) }
            for l in 0..<3 {
                let ld = Double(l); let off = jsMod(t * (4 + ld * 5), W), col = ["#0c1230", "#10183c", "#162049"][l]; g.fillStyle = col
                for c in city[l] {
                    let x = c[0], w = c[1], h = c[2]; let xx = jsMod(jsMod(x - off, W + 240) + W + 240, W + 240) - 40; g.fillRect(xx, H - 70 - h, w, h + 70)
                    if l > 0 {
                        var wy = H - 66 - h
                        while wy < H - 80 {
                            var wx = xx + 4
                            while wx < xx + w - 4 {
                                let hh = sin(wx * 12.9 + wy * 78.2 + floor(t * (0.4 + ld * 0.2)) * 3.1) * 43758
                                if hh - floor(hh) > 0.62 { g.fillStyle = m.c[1]; g.fillRect(wx, wy, 4, 5); g.fillStyle = col }
                                wx += 8
                            }
                            wy += 9
                        }
                    }
                }
            }
            g.fillStyle = "#05070f"; g.fillRect(0, H - 46, W, 46)
            for k in 0..<8 { let kd = Double(k); let x = jsMod(t * (90 + kd * 7) + kd * 83, W + 60) - 30; g.fillStyle = k % 2 != 0 ? "#ff4d4d" : "#fff2c2"; g.fillRect(k % 2 != 0 ? W - x : x, H - 30 + Double(k % 3) * 8, 9, 3) }
        } else if i == 2 {
            let sg = g.createLinearGradient(0, 0, 0, H); sg.addColorStop(0, m.c[0]); sg.addColorStop(1, "#dfeafa"); g.fillStyle = sg; g.fillRect(0, 0, W, H)
            g.fillStyle = "rgba(255,255,255,.85)"
            for k in 0..<5 { let kd = Double(k); let cx = jsMod(t * (6 + kd * 2) + kd * 130, W + 160) - 80, cy = 50 + kd * 26; g.beginPath(); g.ellipse(cx, cy, 50 + kd * 6, 14, 0, 0, 7); g.fill(); g.beginPath(); g.ellipse(cx + 24, cy - 8, 28, 12, 0, 0, 7); g.fill() }
            let px = jsMod(t * 28, W + 80) - 40; plane(g, px, 70, 0.45, Double.pi / 2, "#fff")
            for l in 0..<3 {
                let ld = Double(l); let sc = [0.35, 0.6, 1.0][l], col = ["#9db6d6", "#6f8fb8", "#3d5a86"][l], r = ridge[l], sh = jsMod(t * (3 + ld * 6), W / 40 * 2)
                g.fillStyle = col; g.beginPath(); g.moveTo(0, H)
                for k in 0...40 { let x = Double(k) * (W / 20) - sh; g.lineTo(x, 150 + ld * 55 + r[k] * sc) }
                g.lineTo(W * 2, H); g.closePath(); g.fill()
            }
        } else if i == 3 {
            g.fillStyle = "#04041a"; g.fillRect(0, 0, W, H)
            for (x, y, r, c) in [(140.0, 110.0, 200.0, "rgba(140,80,220,.35)"), (380.0, 240.0, 220.0, "rgba(60,110,230,.28)")] { let gr = g.createRadialGradient(x, y, 10, x, y, r); gr.addColorStop(0, c); gr.addColorStop(1, "rgba(0,0,0,0)"); g.fillStyle = gr; g.fillRect(0, 0, W, H) }
            for s in stars { let z = jsMod(s.z + t * 0.06, 1), rad = z * z * 330, x = W / 2 + cos(s.a) * rad, y = H / 2 + sin(s.a) * rad * 0.7; g.fillStyle = "rgba(255,255,255," + jsNumberString(Swift.min(1, z * 1.3)) + ")"; g.fillRect(x, y, 1 + z * 1.6, 1 + z * 1.6) }
            let pg = g.createRadialGradient(400, 90, 4, 404, 94, 46); pg.addColorStop(0, "#f2c88a"); pg.addColorStop(1, "#5b2f6e"); g.fillStyle = pg; g.beginPath(); g.arc(400, 90, 40, 0, 7); g.fill()
        } else {
            let sg = g.createLinearGradient(0, 0, 0, H); sg.addColorStop(0, "#f7e9b8"); sg.addColorStop(0.5, m.c[1]); sg.addColorStop(1, m.c[0]); g.fillStyle = sg; g.fillRect(0, 0, W, H)
            g.strokeStyle = "rgba(255,246,200,.22)"; g.lineWidth = 14
            for k in 0..<6 { let kd = Double(k); g.beginPath(); g.moveTo(420 + kd * 14, -10); g.lineTo(150 - kd * 48 + sin(t * 0.4 + kd) * 14, H); g.stroke() }
            for l in 0..<2 {
                let off = jsMod(t * (8 + Double(l) * 14), W), col = l != 0 ? "#1b3b26" : "#2f6a3e"
                for tr in trees[l] {
                    let x = jsMod(jsMod(tr.x - off, W + 40) + W + 40, W + 40) - 20; g.fillStyle = col; g.fillRect(x - tr.w / 2, H - 60 - tr.h * 0.4, tr.w, tr.h * 0.4 + 60)
                    g.beginPath(); g.moveTo(x - tr.w * 2.2, H - 60 - tr.h * 0.35); g.lineTo(x, H - 60 - tr.h); g.lineTo(x + tr.w * 2.2, H - 60 - tr.h * 0.35); g.fill()
                }
            }
            g.fillStyle = "rgba(255,255,255,.22)"; g.fillRect(0, H - 110 + sin(t * 0.5) * 6, W, 34)
        }
        g.fillStyle = "#000"; g.fillRect(0, 0, W, 22); g.fillRect(0, H - 26, W, 26)
    }
    static func videoUI(_ g: Canvas2DContext, _ i: Int) {
        let m = MOV[i], gr = g.createLinearGradient(0, H - 80, 0, H); gr.addColorStop(0, "rgba(0,0,0,0)"); gr.addColorStop(1, "rgba(0,0,0,.7)"); g.fillStyle = gr; g.fillRect(0, H - 80, W, 80)
        backBtn(g, "목록"); TX(g, m.t, W / 2, H - 46, 19, "#fff", "center")
        TX(g, "상영 시간 " + jsNumberString(floor(m.m / 60)) + "시간 " + jsNumberString(jsMod(m.m, 60)) + "분", W / 2, H - 26, 12, "#cfe0f2", "center", "normal")
        tri(g, W / 2 - 96, H - 40, 10, -1); tri(g, W / 2 + 96, H - 40, 10, 1)
    }
    static func musicTile(_ g: Canvas2DContext, _ i: Int, _ t: Double) {
        let m = MUS[i], bg = g.createLinearGradient(0, 0, 0, H); bg.addColorStop(0, "#10141f"); bg.addColorStop(1, "#1b2235"); g.fillStyle = bg; g.fillRect(0, 0, W, H)
        let ag = g.createLinearGradient(40, 70, 200, 230); ag.addColorStop(0, m.c[0]); ag.addColorStop(1, m.c[1]); g.fillStyle = ag; rr(g, 40, 70, 170, 170, 14); g.fill()
        g.fillStyle = "rgba(255,255,255,.22)"; g.beginPath(); g.arc(125, 155, 48 + sin(t * 2) * 3, 0, 7); g.fill(); g.beginPath(); g.arc(125, 155, 14, 0, 7); g.fillStyle = "#10141f"; g.fill()
        TX(g, m.t, 236, 110, 24, "#fff"); TX(g, m.a, 236, 138, 15, "#9fb6d0", "left", "normal")
        for k in 0..<22 { let kd = Double(k); let h = 10 + abs(sin(t * 3.1 + kd * 0.7) * sin(t * 1.7 + kd * 1.9)) * 60; g.fillStyle = k % 2 != 0 ? m.c[1] : "#ffffff"; g.globalAlpha = 0.85; g.fillRect(236 + kd * 11, 230 - h, 7, h); g.globalAlpha = 1 }
        g.fillStyle = "rgba(0,0,0,.4)"; g.fillRect(0, 0, W, 48); backBtn(g, "목록"); TX(g, "지금 재생 중", W / 2, 31, 16, "#fff", "center")
        tri(g, W / 2 - 60, H - 44, 10, -1); tri(g, W / 2 + 60, H - 44, 10, 1); g.fillStyle = "#fff"; g.fillRect(W / 2 - 6, H - 54, 4, 20); g.fillRect(W / 2 + 2, H - 54, 4, 20)
    }
    static let NEWS = ["관제: 이륙 후 상승 중인 항공편은 주파수 121.9 로 전환하세요", "오늘의 날씨: 전 지역 대체로 맑음, 오후 한때 바람이 강하게 불겠습니다", "교통: 공항 연결 철도 정상 운행, 터미널 주차장 혼잡", "과학: 새 위성 12기, 오늘 밤 궤도 투입 예정", "스포츠: 어제 열린 결승전, 연장 끝에 2대1 승리"]
    static func tvTile(_ g: Canvas2DContext, _ t: Double) {
        let bg = g.createLinearGradient(0, 0, 0, H); bg.addColorStop(0, "#0f2a5c"); bg.addColorStop(1, "#071530"); g.fillStyle = bg; g.fillRect(0, 0, W, H)
        for k in 0..<7 { let kd = Double(k); g.fillStyle = "rgba(255,255,255," + jsNumberString(0.04 + 0.02 * sin(t * 0.8 + kd)) + ")"; g.beginPath(); g.arc(W * 0.7 + cos(t * 0.3 + kd) * 60, H * 0.4 + sin(t * 0.4 + kd) * 40, 90 - kd * 10, 0, 7); g.fill() }
        g.fillStyle = "#16315f"; rr(g, 44, 82, 200, 150, 10); g.fill(); g.fillStyle = "#d9a37c"; g.beginPath(); g.arc(144, 140, 30, 0, 7); g.fill(); g.fillStyle = "#233a66"; rr(g, 98, 172, 92, 60, 14); g.fill()
        TX(g, "뉴스 24", 270, 110, 28, "#fff"); TX(g, "LIVE", 272, 138, 16, "#ff5555"); g.fillStyle = "#ff5555"; g.beginPath(); g.arc(262, 133, 4 + sin(t * 5) * 1.4, 0, 7); g.fill(); TX(g, clk(), 270, 168, 32, "#9fd0ff")
        g.fillStyle = "rgba(0,0,0,.55)"; g.fillRect(0, H - 70, W, 34)
        let tx = -jsMod(t * 50, 1100), s = NEWS.joined(separator: "     |     ")
        g.save(); g.beginPath(); g.rect(0, H - 70, W, 34); g.clip(); TX(g, s + "     |     " + s, tx + 10, H - 47, 17, "#fff", "left", "normal"); g.restore()
        g.fillStyle = "#d92d2d"; g.fillRect(0, H - 70, 76, 34); TX(g, "속보", 38, H - 47, 17, "#fff", "center")
        g.fillStyle = "rgba(0,0,0,.4)"; g.fillRect(0, 0, W, 48); backBtn(g, "홈"); TX(g, "TV", W / 2, 31, 18, "#fff", "center")
    }
    static let HOME: [[String]] = [["영화", "movies", "#c8553d"], ["TV", "tv", "#3b7fd6"], ["음악", "music", "#8e55c8"], ["게임", "games", "#2f9e63"], ["비행 지도", "map", "#2a8fb0"], ["비행 정보", "info", "#d68a2f"]]
    static func hcell(_ i: Int) -> [Double] { return [26 + Double(i % 3) * 160, 66 + Double(i / 3) * 122, 148, 108] }
    static let ICO: [(Canvas2DContext, Double, Double) -> Void] = [
        { g, x, y in g.fillStyle = "#fff"; rr(g, x - 20, y - 14, 40, 28, 4); g.fill(); g.fillStyle = "rgba(0,0,0,.45)"; for k in 0..<4 { let kd = Double(k); g.fillRect(x - 17 + kd * 9, y - 11, 5, 4); g.fillRect(x - 17 + kd * 9, y + 7, 5, 4) }; tri(g, x + 1, y, 7, 1, "rgba(0,0,0,.55)") },
        { g, x, y in g.fillStyle = "#fff"; rr(g, x - 20, y - 14, 40, 26, 4); g.fill(); g.fillStyle = "rgba(0,0,0,.45)"; g.fillRect(x - 17, y - 11, 34, 20); g.fillStyle = "#fff"; g.fillRect(x - 8, y + 13, 16, 3) },
        { g, x, y in g.fillStyle = "#fff"; g.beginPath(); g.arc(x - 8, y + 10, 8, 0, 7); g.fill(); g.fillRect(x - 1, y - 16, 4, 26); g.fillRect(x - 1, y - 16, 18, 5) },
        { g, x, y in g.fillStyle = "#fff"; rr(g, x - 22, y - 10, 44, 24, 10); g.fill(); g.fillStyle = "rgba(0,0,0,.5)"; g.fillRect(x - 14, y - 1, 10, 3); g.fillRect(x - 11, y - 4, 3, 9); g.beginPath(); g.arc(x + 10, y + 2, 3, 0, 7); g.arc(x + 16, y - 2, 3, 0, 7); g.fill() },
        { g, x, y in g.strokeStyle = "#fff"; g.lineWidth = 3; g.beginPath(); g.arc(x, y, 18, 0, 7); g.stroke(); plane(g, x, y, 0.45, 0.8, "#fff") },
        { g, x, y in g.strokeStyle = "#fff"; g.lineWidth = 4; g.beginPath(); g.arc(x, y + 6, 18, Double.pi, 0); g.stroke(); g.beginPath(); g.moveTo(x, y + 6); g.lineTo(x + 10, y - 8); g.stroke() }]
    static func homeTile(_ g: Canvas2DContext) {
        let bg = g.createLinearGradient(0, 0, W, H); bg.addColorStop(0, "#0b1a35"); bg.addColorStop(1, "#16294f"); g.fillStyle = bg; g.fillRect(0, 0, W, H)
        g.fillStyle = "rgba(0,0,0,.35)"; g.fillRect(0, 0, W, 48); logo(g, 16, 24, 20); TX(g, clk(), W - 14, 31, 15, "#9fb6d0", "right")
        for (i, h) in HOME.enumerated() {
            let c = hcell(i), gr = g.createLinearGradient(c[0], c[1], c[0] + c[2], c[1] + c[3]); gr.addColorStop(0, h[2]); gr.addColorStop(1, "#0e1a33"); g.fillStyle = gr; rr(g, c[0], c[1], c[2], c[3], 14); g.fill()
            ICO[i](g, c[0] + c[2] / 2, c[1] + 44); TX(g, h[0], c[0] + c[2] / 2, c[1] + c[3] - 20, 18, "#fff", "center")
        }
        g.fillStyle = "rgba(255,255,255,.12)"; rr(g, 26, H - 48, W - 52, 32, 16); g.fill(); TX(g, "화면 끄기", W / 2, H - 26, 15, "#cfe0f2", "center")
    }
    static let OFFB: [Double] = [26, H - 48, W - 52, 32]
    static func listTile(_ g: Canvas2DContext, _ title: String, _ rowfn: (Canvas2DContext) -> Void) {
        let bg = g.createLinearGradient(0, 0, 0, H); bg.addColorStop(0, "#10141f"); bg.addColorStop(1, "#1b2235"); g.fillStyle = bg; g.fillRect(0, 0, W, H); bar(g, title); backBtn(g, "홈"); rowfn(g)
    }
    static func mrect(_ i: Int) -> [Double] { return [16 + Double(i) * 98, 70, 90, 190] }
    static func moviesTile(_ g: Canvas2DContext) {
        listTile(g, "영화") { g in
            for (i, m) in MOV.enumerated() {
                let r = mrect(i), gr = g.createLinearGradient(r[0], r[1], r[0] + r[2], r[1] + r[3]); gr.addColorStop(0, m.c[0]); gr.addColorStop(1, m.c[1]); g.fillStyle = gr; rr(g, r[0], r[1], r[2], r[3], 8); g.fill()
                g.fillStyle = "rgba(255,255,255,.22)"; g.beginPath(); g.arc(r[0] + r[2] * 0.6, r[1] + r[3] * 0.4, 22, 0, 7); g.fill(); g.fillStyle = "rgba(0,0,0,.6)"; g.fillRect(r[0], r[1] + r[3] - 34, r[2], 34)
                TX(g, m.t, r[0] + r[2] / 2, r[1] + r[3] - 18, 11, "#fff", "center"); TX(g, jsNumberString(floor(m.m / 60)) + "시간 " + jsNumberString(jsMod(m.m, 60)) + "분", r[0] + r[2] / 2, r[1] + r[3] - 6, 10, "#cfe0f2", "center", "normal")
            }
            TX(g, "영화를 눌러 재생하세요", W / 2, H - 24, 14, "#8fa3c0", "center", "normal")
        }
    }
    static func mur(_ i: Int) -> [Double] { return [24, 64 + Double(i) * 76, W - 48, 66] }
    static func musicList(_ g: Canvas2DContext) {
        listTile(g, "음악") { g in
            for (i, m) in MUS.enumerated() {
                let r: [Double] = [24, 64 + Double(i) * 76, W - 48, 66], gr = g.createLinearGradient(r[0], 0, r[0] + r[2], 0); gr.addColorStop(0, "rgba(255,255,255,.10)"); gr.addColorStop(1, "rgba(255,255,255,.03)"); g.fillStyle = gr; rr(g, r[0], r[1], r[2], r[3], 12); g.fill()
                let ag = g.createLinearGradient(r[0] + 8, r[1] + 8, r[0] + 58, r[1] + 58); ag.addColorStop(0, m.c[0]); ag.addColorStop(1, m.c[1]); g.fillStyle = ag; rr(g, r[0] + 8, r[1] + 8, 50, 50, 8); g.fill()
                TX(g, m.t, r[0] + 72, r[1] + 30, 18, "#fff")
                TX(g, m.a + "  ·  " + jsNumberString(floor(m.m)) + ":" + padStart(jsNumberString(jsRound(jsMod(m.m, 1) * 60)), 2, "0"), r[0] + 72, r[1] + 52, 13, "#9fb6d0", "left", "normal"); tri(g, r[0] + r[2] - 34, r[1] + 33, 9, 1, "#fff")
            }
        }
    }
    static let GR: [Double] = [24, 70, W - 48, 120]
    static func gamesTile(_ g: Canvas2DContext) {
        listTile(g, "게임") { g in
            let r: [Double] = [24, 70, W - 48, 120], gr = g.createLinearGradient(r[0], r[1], r[0] + r[2], r[1] + r[3]); gr.addColorStop(0, "#1c5d9c"); gr.addColorStop(1, "#59b6e8"); g.fillStyle = gr; rr(g, r[0], r[1], r[2], r[3], 14); g.fill()
            plane(g, r[0] + r[2] - 90, r[1] + 60, 1.5, 0, "#fff"); TX(g, "스카이 러너", r[0] + 22, r[1] + 54, 30, "#fff"); TX(g, "구름과 새를 피해 최대한 멀리", r[0] + 22, r[1] + 84, 14, "rgba(255,255,255,.85)", "left", "normal")
            g.fillStyle = "#fff"; rr(g, r[0] + 22, r[1] + 94, 76, 20, 10); g.fill(); TX(g, "시작", r[0] + 60, r[1] + 109, 13, "#12365e", "center")
        }
    }
    static var GMlane = 1, GMobs: [IfeObs] = [], GMscore = 0.0, GMbest = 0.0, GMover = true, GMspawn = 0.0, GMspeed = 130.0, GMlast = 0.0, GMt = 0.0
    static func gameStep(_ dt: Double) {
        if GMover { return }
        GMspeed = 130 + GMscore * 0.02 * 3; GMscore += dt * GMspeed * 0.1; GMspawn -= dt
        if GMspawn <= 0 {
            let r0: Double = random(), r1: Double = random(), r2: Double = random()
            GMspawn = Swift.max(0.35, 1.1 - GMscore * 0.0012) * (0.7 + r0 * 0.7); GMobs.append(IfeObs(l: Int(floor(r1 * 3)), y: -30, t: r2 < 0.5))
        }
        for i in 0..<GMobs.count { GMobs[i].y += GMspeed * dt }
        GMobs = GMobs.filter { $0.y < H + 30 }
        for o in GMobs where o.l == GMlane && o.y > H - 110 && o.y < H - 52 { GMover = true; GMbest = Swift.max(GMbest, jsRound(GMscore)) }
    }
    static func gameTile(_ g: Canvas2DContext, _ t: Double) {
        let bg = g.createLinearGradient(0, 0, 0, H); bg.addColorStop(0, "#2a79c8"); bg.addColorStop(1, "#a6d8f5"); g.fillStyle = bg; g.fillRect(0, 0, W, H)
        func lx(_ l: Int) -> Double { return W / 2 + Double(l - 1) * 110 }
        g.strokeStyle = "rgba(255,255,255,.28)"; g.lineWidth = 2; g.setLineDash([10, 12]); for x in [W / 2 - 55, W / 2 + 55] { g.beginPath(); g.moveTo(x, 0); g.lineTo(x, H); g.stroke() }; g.setLineDash([])
        g.fillStyle = "rgba(255,255,255,.6)"; for k in 0..<6 { let kd = Double(k); let y = jsMod(t * 60 * (1 + kd * 0.2) + kd * 77, H + 40) - 20; g.beginPath(); g.ellipse(40 + kd * 88, y, 26, 9, 0, 0, 7); g.fill() }
        for o in GMobs {
            if o.t {
                g.fillStyle = "#fff"; g.beginPath(); g.ellipse(lx(o.l), o.y, 34, 20, 0, 0, 7); g.ellipse(lx(o.l) - 20, o.y + 4, 20, 13, 0, 0, 7); g.fill(); g.fillStyle = "#bcd4ea"; g.beginPath(); g.ellipse(lx(o.l), o.y + 8, 28, 9, 0, 0, 7); g.fill()
            } else {
                g.fillStyle = "#1d2433"; g.beginPath(); g.moveTo(lx(o.l) - 14, o.y); g.quadraticCurveTo(lx(o.l) - 7, o.y - 8 + sin(t * 14) * 5, lx(o.l), o.y); g.quadraticCurveTo(lx(o.l) + 7, o.y - 8 + sin(t * 14) * 5, lx(o.l) + 14, o.y); g.lineTo(lx(o.l), o.y + 9); g.closePath(); g.fill()
            }
        }
        plane(g, lx(GMlane), H - 80, 1.15, 0, GMover ? "#9aa7b5" : "#ffffff")
        g.fillStyle = "rgba(0,0,0,.35)"; g.fillRect(0, 0, W, 48); backBtn(g, "목록"); TX(g, "점수 " + jsNumberString(jsRound(GMscore)), W / 2, 31, 18, "#fff", "center"); TX(g, "최고 " + jsNumberString(GMbest), W - 14, 31, 14, "#ffe28a", "right")
        if GMover {
            g.fillStyle = "rgba(0,0,0,.5)"; g.fillRect(0, 100, W, 140); TX(g, GMscore > 0 ? "게임 오버" : "스카이 러너", W / 2, 160, 34, "#fff", "center"); TX(g, "가운데를 눌러 " + (GMscore > 0 ? "다시 시작" : "시작"), W / 2, 196, 16, "#cfe0f2", "center", "normal"); TX(g, "왼쪽 / 오른쪽을 눌러 차선 이동", W / 2, 222, 13, "#9fb6d0", "center", "normal")
        } else {
            TX(g, "‹ 왼쪽", 60, H - 20, 13, "rgba(255,255,255,.7)", "center", "normal"); TX(g, "오른쪽 ›", W - 60, H - 20, 13, "rgba(255,255,255,.7)", "center", "normal")
        }
    }
    static func mapTile(_ g: Canvas2DContext) {
        let f = fd(), sea = g.createLinearGradient(0, 0, 0, H); sea.addColorStop(0, "#0a2d4d"); sea.addColorStop(1, "#0f4870"); g.fillStyle = sea; g.fillRect(0, 0, W, H)
        let mh = H - 70
        var pts: [[Double]] = f.ok ? RW.map { [$0.x, $0.z] } + [[f.px, f.pz]] : [[0, 0]]
        var x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9
        for p in pts { x0 = Swift.min(x0, p[0]); x1 = Swift.max(x1, p[0]); z0 = Swift.min(z0, p[1]); z1 = Swift.max(z1, p[1]) }
        pts = []
        let span = Swift.max(Swift.max(x1 - x0, (z1 - z0) * W / mh), 2000) * 1.25, cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, k = W / span
        func M(_ x: Double, _ z: Double) -> [Double] { return [W / 2 + (x - cx) * k, mh / 2 + (z - cz) * k] }
        if f.ok { for r in RW { let ab = M(r.x, r.z), a = ab[0], b = ab[1], gr = g.createRadialGradient(a, b, 4, a, b, 70); gr.addColorStop(0, "rgba(88,128,86,.95)"); gr.addColorStop(0.6, "rgba(70,110,72,.75)"); gr.addColorStop(1, "rgba(60,100,70,0)"); g.fillStyle = gr; g.beginPath(); g.arc(a, b, 70, 0, 7); g.fill() } }
        g.strokeStyle = "rgba(160,200,235,.12)"; g.lineWidth = 1
        for i in 1..<8 { g.beginPath(); g.moveTo(Double(i) * W / 8, 0); g.lineTo(Double(i) * W / 8, mh); g.stroke() }
        for i in 1..<5 { g.beginPath(); g.moveTo(0, Double(i) * mh / 5); g.lineTo(W, Double(i) * mh / 5); g.stroke() }
        let pp = M(f.px, f.pz)
        if let dep = f.dep, let dst = f.dst {
            let a = M(dep.x, dep.z), b = M(dst.x, dst.z); g.setLineDash([8, 7]); g.strokeStyle = "rgba(255,255,255,.75)"; g.lineWidth = 2.5; g.beginPath(); g.moveTo(pp[0], pp[1]); g.lineTo(b[0], b[1]); g.stroke(); g.setLineDash([])
            g.strokeStyle = "#ffd34d"; g.lineWidth = 3.5; g.beginPath(); g.moveTo(a[0], a[1]); g.lineTo(pp[0], pp[1]); g.stroke()
        }
        if f.ok {
            for r in RW {
                let ab = M(r.x, r.z), a = ab[0], b = ab[1], hot = r === f.dep || r === f.dst
                g.fillStyle = hot ? "#fff" : "rgba(220,235,250,.7)"; g.beginPath(); g.arc(a, b, hot ? 5 : 3.5, 0, 7); g.fill(); TX(g, r.sn, a, b - 11, 15, hot ? "#fff" : "rgba(220,235,250,.75)", "center")
            }
        }
        plane(g, pp[0], pp[1], 0.95, f.hd, "#fff")
        g.fillStyle = "rgba(4,14,26,.88)"; g.fillRect(0, mh, W, H - mh); g.fillStyle = "#2f86d6"; g.fillRect(0, mh, W, 3)
        let col: [[String]] = [["목적지", f.dst != nil ? f.dst!.sn : "자유 비행"], ["남은 거리", f.dst != nil ? toFixed(f.dkm, f.dkm < 10 ? 1 : 0) + " km" : "—"], ["도착까지", f.dst != nil ? f.eta : "—"], ["고도", toLocale(f.ft) + " ft"], ["속도", jsNumberString(f.kmh) + " km/h"]]
        for (i, c) in col.enumerated() { let x = 12 + Double(i) * (W - 24) / 5; TX(g, c[0], x, mh + 24, 13, "#8fb8dc", "left", "normal"); TX(g, c[1], x, mh + 50, 19, "#fff") }
        backBtn(g, "홈")
    }
    static func infoTile(_ g: Canvas2DContext) {
        let f = fd(), bg = g.createLinearGradient(0, 0, 0, H); bg.addColorStop(0, "#0a1830"); bg.addColorStop(1, "#12264a"); g.fillStyle = bg; g.fillRect(0, 0, W, H); bar(g, "비행 정보"); backBtn(g, "홈")
        let ph = f.air == 0 ? "지상" : f.vs > 400 ? "상승 중" : f.vs < -400 ? "강하 중" : f.ft > 20000 ? "순항" : "수평 비행"
        let hdg = jsMod(f.hd * 57.2958 + 360, 360)
        let cells: [[String]] = [["고도", toLocale(f.ft), "ft"], ["대기속도", jsNumberString(f.kt), "kt"], ["마하", toFixed(f.mach, 2), ""], ["방향", padStart(jsNumberString(jsRound(hdg)), 3, "0"), "°"], ["상승/하강률", (f.vs > 0 ? "+" : "") + jsNumberString(f.vs), "ft/분"], ["외기 온도", jsNumberString(jsRound(f.oat)), "°C"]]
        for (i, c) in cells.enumerated() {
            let x = 22 + Double(i % 3) * 160, y = 64 + Double(i / 3) * 92; g.fillStyle = "rgba(255,255,255,.07)"; rr(g, x, y, 148, 80, 10); g.fill()
            TX(g, c[0], x + 12, y + 22, 13, "#8fb8dc", "left", "normal"); TX(g, c[1], x + 12, y + 56, 28, "#fff"); TX(g, c[2], x + 16 + Double(c[1].count * 17), y + 56, 13, "#8fb8dc", "left", "normal")
        }
        g.fillStyle = "rgba(255,255,255,.07)"; rr(g, 22, 252, 468, 84, 10); g.fill()
        TX(g, "비행 단계", 36, 274, 13, "#8fb8dc", "left", "normal"); TX(g, ph, 36, 306, 24, "#ffd34d")
        TX(g, "목적지", 200, 274, 13, "#8fb8dc", "left", "normal"); TX(g, f.dst != nil ? f.dst!.sn : "자유 비행", 200, 306, 24, "#fff")
        TX(g, "남은 거리 / 도착까지", 320, 274, 13, "#8fb8dc", "left", "normal"); TX(g, f.dst != nil ? toFixed(f.dkm, f.dkm < 10 ? 1 : 0) + " km / " + f.eta : "—", 320, 306, 20, "#fff")
    }
    static func welTile(_ g: Canvas2DContext) {
        let bg = g.createRadialGradient(W * 0.7, H * 0.3, 20, W * 0.6, H * 0.5, W * 0.8); bg.addColorStop(0, "#2a6fb0"); bg.addColorStop(1, "#0a1d38"); g.fillStyle = bg; g.fillRect(0, 0, W, H)
        g.strokeStyle = "rgba(255,255,255,.08)"; g.lineWidth = 40; g.beginPath(); g.arc(W * 0.85, H * 1.1, H * 0.9, Double.pi, 1.5 * Double.pi); g.stroke(); plane(g, W * 0.74, H * 0.36, 2.6, 0.9, "rgba(255,255,255,.9)"); logo(g, 24, 30, 24)
        TX(g, "환영합니다", 28, H * 0.58, 40, "#fff"); TX(g, "Welcome aboard", 30, H * 0.58 + 32, 20, "#cfe6ff", "left", "normal"); g.fillStyle = "rgba(255,255,255,.14)"; g.fillRect(28, H - 58, W - 56, 34)
        TX(g, "화면을 눌러 시작하세요  ·  좌석벨트를 매 주세요", 42, H - 36, 14, "#fff", "left", "normal"); gloss(g)
    }
    static func offTile(_ g: Canvas2DContext) {
        g.fillStyle = "#050608"; g.fillRect(0, 0, W, H); let gr = g.createLinearGradient(0, 0, W, H); gr.addColorStop(0, "rgba(255,255,255,.07)"); gr.addColorStop(0.5, "rgba(255,255,255,.015)"); gr.addColorStop(0.51, "rgba(255,255,255,0)"); g.fillStyle = gr; g.fillRect(0, 0, W, H); logo(g, W / 2 - 90, H / 2, 22, 0.12)
    }
    static var SPEC: [String: IfeSpec] = [:]
    static func initSpec() {
        SPEC = [:]
        SPEC["off"] = IfeSpec(d: { g, _ in offTile(g) }); SPEC["wel"] = IfeSpec(d: { g, _ in welTile(g) }); SPEC["home"] = IfeSpec(d: { g, _ in homeTile(g) })
        SPEC["movies"] = IfeSpec(d: { g, _ in moviesTile(g) }); SPEC["music"] = IfeSpec(d: { g, _ in musicList(g) }); SPEC["games"] = IfeSpec(d: { g, _ in gamesTile(g) })
        SPEC["tv"] = IfeSpec(d: { g, t in tvTile(g, t) }, dyn: 0.12); SPEC["game"] = IfeSpec(d: { g, t in gameTile(g, t) }, dyn: 0.08)
        SPEC["map"] = IfeSpec(d: { g, _ in mapTile(g) }, dyn: 1); SPEC["info"] = IfeSpec(d: { g, _ in infoTile(g) }, dyn: 1)
        for (i, m) in MOV.enumerated() { SPEC["p" + String(i)] = IfeSpec(d: { g, t in videoScene(g, i, t); videoUI(g, i); gloss(g) }, dyn: 0.083, prog: m.m * 60) }
        for (i, m) in MUS.enumerated() { SPEC["m" + String(i)] = IfeSpec(d: { g, t in musicTile(g, i, t) }, dyn: 0.083, prog: m.m * 60) }
    }
    // ----- 만들기 -----
    static let FRAG_BAR = "\nif(vProg>=0.&&vSU.y<.03){float3 bc=vSU.x<vProg?float3(.3,.65,1.):float3(.22,.24,.28);gl_FragColor=float4(bc,1.);}\n"
    static func make(_ G: Object3D, _ N: Int, _ kind: IfeBox<String>, _ place: @escaping (Int) -> Matrix4, _ isOn: @escaping () -> Bool, _ setKinds: @escaping ([String: Int]) -> Void) -> IFE2Inst {
        func h1(_ i: Double) -> Double { let x = sin(i * 91.17 + 12.3) * 43758.5453; return x - floor(x) }
        var t0 = [Double](repeating: 0, count: N); let bright = IfeBox<Double>([Double](repeating: 1, count: N)); let cc = Color()
        func pick(_ i: Int) -> String {
            let id = Double(i); let r = h1(id * 3.7 + 1.1)
            return r < 0.30 ? "home" : r < 0.44 ? "map" : r < 0.54 ? "movies" : r < 0.68 ? "p" + String(Int(floor(h1(id + 9) * 5))) : r < 0.76 ? "m" + String(Int(floor(h1(id + 4) * 3))) : r < 0.82 ? "tv" : r < 0.88 ? "info" : r < 0.94 ? "off" : "wel"
        }
        let tn = tnow()
        for i in 0..<N { if kind.a[i] != "map" { kind.a[i] = pick(i) }; let sp = SPEC[kind.a[i]]; t0[i] = tn - (sp != nil && sp!.prog != 0 ? h1(Double(i + 30)) * sp!.prog * 0.8 : 0) }
        let gS = PlaneGeometry(0.2, 0.14); gS.translate(0, 0, 0.0012); gS.rotateX(0.2)
        var scr: [String: InstancedMesh] = [:], mats: [String: MeshBasicMaterial] = [:], idxOf: [String: [Int]] = [:]
        var TXS: [String: IfeTex] = [:], last: [String: Double] = [:]
        func mkTex(_ k: String) -> IfeTex {
            if let t = TXS[k] { return t }
            let c = Canvas2D(Int(W), Int(H)); let g = c.getContext("2d"), t = CanvasTexture(c); t.colorSpace = SRGBColorSpace; t.wrapS = ClampToEdgeWrapping; t.wrapT = ClampToEdgeWrapping; t.anisotropy = 4
            let T = IfeTex(c, g, t); TXS[k] = T; SPEC[k]!.d(g, tnow() - T0); t.needsUpdate = true; return T
        }
        for k in PAGES {
            let geo = gS.clone(); geo.setAttribute("aProg", InstancedBufferAttribute([Float](repeating: -1, count: N), 1))
            let mat = MeshBasicMaterial(); mat.map = nil; mat.toneMapped = true; mat.fog = false
            mat.onBeforeCompile = { sh in
                sh.vertexShader = ("@attribute float aProg;\n" + sh.vertexShader)
                    .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float vProg;@varying float2 vSU;")
                    .replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\nvProg=aProg;vSU=uv;")
                sh.fragmentShader = sh.fragmentShader
                    .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float vProg;@varying float2 vSU;")
                    .replacingOccurrences(of: "#include <dithering_fragment>", with: FRAG_BAR + "#include <dithering_fragment>")
            }
            mat.customProgramCacheKey = { "ife2" }
            let im = InstancedMesh(geo, mat, N); im.frustumCulled = false; im.count = 0; im.visible = false; G.add(im); scr[k] = im; mats[k] = mat
        }
        func progOf(_ i: Int, _ k: String) -> Double { guard let sp = SPEC[k], sp.prog != 0 else { return -1 }; return Swift.min(1, Swift.max(0, (tnow() - t0[i]) / sp.prog)) }
        func apply() {
            for k in PAGES {
                let im = scr[k]!; var idx: [Int] = []
                for i in 0..<N where kind.a[i] == k { idx.append(i) }
                im.count = idx.count; im.visible = idx.count > 0
                if !idx.isEmpty {
                    if mats[k]!.map == nil { let T = mkTex(k); mats[k]!.map = T.t; mats[k]!.needsUpdate = true }
                    let pa = im.geometry.attributes["aProg"]!
                    for (j, si) in idx.enumerated() { im.setMatrixAt(j, place(si)); im.setColorAt(j, cc.setScalar(bright.a[si])); pa.array[j] = Float(progOf(si, k)) }
                    im.instanceMatrix.needsUpdate = true; im.instanceColor?.needsUpdate = true; pa.needsUpdate = true
                }
                idxOf[k] = idx; im.boundingSphere = nil
            }
            var kinds: [String: Int] = [:]; for k in kind.a { kinds[k] = (kinds[k] ?? 0) + 1 }; setKinds(kinds)
        }
        func go(_ si: Int, _ k: String) { kind.a[si] = k; if let sp = SPEC[k], sp.prog != 0 { t0[si] = tnow() }; apply() }
        func seek(_ si: Int, _ k: String, _ f: Double) { t0[si] = tnow() - f * SPEC[k]!.prog; apply() }
        // 화면 누르기: (px,py)는 화면 그림 좌표(512x358, 위가 0)
        func tap(_ hit: Intersection) -> Bool {
            let o = hit.object; var kk: String? = nil
            for q in PAGES where scr[q] === o { kk = q; break }
            guard let k = kk else { return false }
            guard let iid = hit.instanceId, let ix = idxOf[k], iid < ix.count, let uv = hit.uv else { return false }
            let si = ix[iid]; let x = uv.x * W, y = (1 - uv.y) * H
            let back = inR(BK, x, y)
            if k == "off" { go(si, "wel"); return true }
            if k == "wel" { go(si, "home"); return true }
            if k == "home" { for (i, h) in HOME.enumerated() { if inR(hcell(i), x, y) { go(si, h[1]) } }; if inR(OFFB, x, y) { go(si, "off") }; return true }
            if k == "movies" { if back { go(si, "home"); return true }; for i in 0..<5 { if inR(mrect(i), x, y) { go(si, "p" + String(i)) } }; return true }
            if k == "music" { if back { go(si, "home"); return true }; for i in 0..<3 { if inR(mur(i), x, y) { go(si, "m" + String(i)) } }; return true }
            if k == "games" { if back { go(si, "home"); return true }; if inR(GR, x, y) { GMlast = tnow(); go(si, "game") }; return true }
            if k == "game" {
                if back { go(si, "games"); return true }
                GMlast = tnow()
                if GMover { GMover = false; GMscore = 0; GMobs = []; GMlane = 1; GMspawn = 0.5 } else if x < W / 2 - 60 { GMlane = Swift.max(0, GMlane - 1) } else if x > W / 2 + 60 { GMlane = Swift.min(2, GMlane + 1) }
                return true
            }
            if k == "tv" || k == "map" || k == "info" { if back { go(si, "home") }; return true }
            let k0 = String(k.prefix(1))
            if k0 == "p" || k0 == "m" {
                let i = Int(String(k.dropFirst().prefix(1))) ?? 0, n = k0 == "p" ? 5 : 3, pre = k0
                if back { go(si, pre == "p" ? "movies" : "music"); return true }
                if y > H - 22 { seek(si, k, Swift.min(0.99, Swift.max(0, x / W))); return true }
                if y > H - 70 && x > W / 2 - 130 && x < W / 2 - 60 { go(si, pre + String((i + n - 1) % n)); return true }
                if y > H - 70 && x > W / 2 + 60 && x < W / 2 + 130 { go(si, pre + String((i + 1) % n)); return true }
                return true
            }
            return false
        }
        // 움직이는 화면 다시 그리기 + 진행 막대(객실 시점에서만)
        var ptick = 0.0
        setInterval({
            if !isOn() { return }
            let t = tnow(), ts = t - T0
            if !GMover && t - GMlast > 0 { gameStep(Swift.min(0.2, t - (GMt != 0 ? GMt : t))) }
            GMt = t
            for k in PAGES {
                guard let sp = SPEC[k], let im = scr[k] else { continue }
                if sp.dyn == 0 || im.count == 0 { continue }
                if t - (last[k] ?? 0) < sp.dyn { continue }
                last[k] = t; guard let T = TXS[k] else { continue }; sp.d(T.g, ts); T.t.needsUpdate = true
            }
            if t - ptick > 1 {
                ptick = t; var ch = false
                for k in PAGES {
                    guard let sp = SPEC[k], let im = scr[k] else { continue }
                    if sp.prog == 0 || im.count == 0 { continue }
                    let idx = idxOf[k] ?? [], pa = im.geometry.attributes["aProg"]!
                    for (j, si) in idx.enumerated() {
                        let p = progOf(si, k)
                        if p >= 0.999 { let n = k.hasPrefix("p") ? 5 : 3; t0[si] = t; let d = Int(String(k.dropFirst().prefix(1))) ?? 0; kind.a[si] = String(k.prefix(1)) + String((d + 1) % n); ch = true }
                        pa.array[j] = Float(p)
                    }
                    pa.needsUpdate = true
                }
                if ch { apply() }
            }
        }, 80)
        let inst = IFE2Inst(bright, kind)
        inst.scr = scr; inst.apply = apply; inst.tap = tap; inst.tex = mkTex; inst.go = go; inst.t0 = { t0 }
        return inst
    }
}

func ext84b_initIfeScreens() {
    if rxT("[?&]noifescreens", Query.search) { return }
    IF2.initSK(); IF2.initSpec()
    IFE2 = IFE2T { G, N, kind, place, isOn, setKinds in IF2.make(G, N, kind, place, isOn, setKinds) }
}
