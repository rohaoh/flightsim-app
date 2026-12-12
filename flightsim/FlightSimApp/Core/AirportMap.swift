// 09-loop-groundops-tablet.js (12/?): Flight Pad 앱 - 공항 지도 (내 위치 · 지상조업 차량 · 요원 · 건물 · 게이트)
import Foundation

var MZ = 500.0
let VN: [(String, String)] = [("연료차", "#fb923c"), ("GPU 전원차", "#facc15"), ("청소 차량", "#38bdf8"), ("오수 차량", "#2dd4bf"), ("계단차", "#a3e635"), ("케이터링", "#60a5fa"), ("벨트로더", "#f59e0b"), ("수하물 트랙터", "#f59e0b")]

final class SatT { var c = Canvas2D(128, 128), x = 1e9, z = 1e9, R = 0.0, N = 128, t = 0.0 }
let SAT = SatT()
func clm(_ v: Double, _ a: Double, _ b: Double) -> Double { return Swift.max(a, Swift.min(b, v)) }
func u8c(_ v: Double) -> UInt8 { let r = v.isNaN ? 0 : v.rounded(.toNearestOrEven); return UInt8(Swift.max(0, Swift.min(255, r))) }

func satBG(_ px: Double, _ pz: Double, _ R: Double) {
    let N = SAT.N, M = N + 2, g = SAT.c.getContext("2d"), im = g.createImageData(N, N), s = 2 * R / Double(N)
    var d = im.data, H = [Float](repeating: 0, count: M * M)
    for j in 0..<M { for i in 0..<M { H[j * M + i] = Float(terrain(px - R + (Double(i) - 0.5) * s, pz - R + (Double(j) - 0.5) * s)) } }
    for j in 0..<N { for i in 0..<N {
        let h = Double(H[(j + 1) * M + i + 1]), dx = Double(H[(j + 1) * M + i + 2] - H[(j + 1) * M + i]) / (2 * s), dz = Double(H[(j + 2) * M + i + 1] - H[j * M + i + 1]) / (2 * s)
        let nz = (fmod(sin(Double(i) * 12.9898 + Double(j) * 78.233) * 43758.5453, 1) + 1).truncatingRemainder(dividingBy: 1) - 0.5
        var r = 0.0, gg = 0.0, b = 0.0, sh = clm(1 - (dx + dz) * 1.1, 0.6, 1.4)
        let x = px - R + (Double(i) + 0.5) * s, z = pz - R + (Double(j) + 0.5) * s
        if h <= 0.05 { let dp = clm(-h / 8, 0, 1); r = 30 - 18 * dp; gg = 95 - 45 * dp; b = 140 - 45 * dp; sh = 1 }
        else if h < 1.2 { r = 214; gg = 200; b = 150 }
        else if cityD(x, z) <= 0 { r = 125 + nz * 30; gg = 123 + nz * 30; b = 118 + nz * 30; if ((i >> 1) + (j >> 1)) & 1 != 0 { r -= 10; gg -= 10; b -= 10 } }
        else if h < 40 { r = 70 + nz * 22; gg = 104 + nz * 22; b = 52 + nz * 14 }
        else if h < 180 { r = 46 + nz * 16; gg = 80 + nz * 16; b = 44 + nz * 10 }
        else if h < 380 { r = 100 + nz * 16; gg = 95 + nz * 16; b = 72 + nz * 12 }
        else { r = 132 + nz * 14; gg = 126 + nz * 14; b = 116 + nz * 14 }
        let o = (j * N + i) * 4; d[o] = u8c(clm(r * sh, 0, 255)); d[o + 1] = u8c(clm(gg * sh, 0, 255)); d[o + 2] = u8c(clm(b * sh, 0, 255)); d[o + 3] = 255
    } }
    im.data = d
    g.putImageData(im, 0, 0); SAT.x = px; SAT.z = pz; SAT.R = R; SAT.t = performanceNow()
}

// 지도 앱용 실제 탑뷰 렌더: 직교 카메라로 씬을 위에서 찍어 2D 위성사진처럼 사용
final class RmT {
    var rt: RenderTarget? = nil, c = Canvas2D(640, 640), x = 1e9, z = 1e9, E = 0.0, t = 0.0, N = 640
    var cam: OrthographicCamera! = nil, img: ImageData! = nil, fail = 0
}
let RM = RmT()
func realMap(_ p: V3, _ range: Double) -> Canvas2D? {
    let E = range * 1.15, now = performanceNow()
    if abs(RM.E - E) < E * 0.03 && hypot(p.x - RM.x, p.z - RM.z, 0) < E * 0.1 && now - RM.t < 400 { return RM.c }
    let N = RM.N, fog = S.fog, bg = S.background, oc = clouds != nil && clouds.visible, od = dome != nil && dome.visible, old = R.getRenderTarget(), sh = R.shadowMap.autoUpdate
    defer { S.fog = fog; S.background = bg; if clouds != nil { clouds.visible = oc }; if dome != nil { dome.visible = od }; R.shadowMap.autoUpdate = sh; R.setRenderTarget(old) }
    if RM.rt == nil { RM.rt = RenderTarget(N, N); RM.rt!.texture.encoding = sRGBEncoding; RM.cam = OrthographicCamera(-1, 1, 1, -1, 1, 2600); RM.img = RM.c.getContext("2d").createImageData(N, N) }
    let cam = RM.cam!; cam.left = -E; cam.right = E; cam.top = E; cam.bottom = -E; cam.up.set(0, 0, -1); cam.position.set(p.x, 1000, p.z); cam.lookAt(p.x, 0, p.z); cam.updateProjectionMatrix(); cam.updateMatrixWorld(true)
    S.fog = nil; S.background = Color(0x0e2a44); if clouds != nil { clouds.visible = false }; if dome != nil { dome.visible = false }; R.shadowMap.autoUpdate = false
    R.setRenderTarget(RM.rt); R.clear(); R.render(S, cam)
    let buf = R.readRenderTargetPixels(RM.rt!, 0, 0, N, N)
    if buf.count < N * N * 4 { RM.fail += 1; return nil }
    var d = RM.img.data
    for y in 0..<N { let s0 = y * N * 4, d0 = (N - 1 - y) * N * 4; for k in 0..<(N * 4) { d[d0 + k] = buf[s0 + k] } }
    RM.img.data = d; RM.c.getContext("2d").putImageData(RM.img, 0, 0)
    RM.E = E; RM.x = p.x; RM.z = p.z; RM.t = now; return RM.c
}

func drawSat(_ cv: Canvas2D, _ range: Double, _ mini: Bool) -> [(String, Double, String)]? {
    if st == nil { return nil }
    obsScan()
    let g = cv.getContext("2d"), W = Double(cv.width), p = P.position, k = W / 2 / range
    func X(_ x: Double) -> Double { return W / 2 + (x - p.x) * k }
    func Y(_ z: Double) -> Double { return W / 2 + (z - p.z) * k }
    let R = range * 1.6, rm: Canvas2D? = (!mini && range <= 3500 && !(RM.fail > 2)) ? realMap(p, range) : nil
    if (rm == nil && abs(SAT.R - R) > R * 0.02) || abs(p.x - SAT.x) > R * 0.18 || abs(p.z - SAT.z) > R * 0.18 || performanceNow() - SAT.t > 8000 { satBG(p.x, p.z, R) }
    g.save(); g.clearRect(0, 0, W, W); if mini { g.beginPath(); g.arc(W / 2, W / 2, W / 2 - 2, 0, 7); g.clip() }
    g.imageSmoothingEnabled = true
    if let rm = rm { g.drawImage(rm, X(RM.x - RM.E), Y(RM.z - RM.E), 2 * RM.E * k, 2 * RM.E * k) } else { g.drawImage(SAT.c, X(SAT.x - SAT.R), Y(SAT.z - SAT.R), 2 * SAT.R * k, 2 * SAT.R * k) }
    if rm == nil {
        if range < 4500 {
            g.strokeStyle = "#5b5f66"; g.lineCap = "round"
            for r in ROADS {
                g.lineWidth = Swift.max(1, (r.w != 0 ? r.w : 8) * k); g.beginPath(); var mv = true
                for q in r.p { let x = X(q[0]), y = Y(q[1]); if x < -50 || y < -50 || x > W + 50 || y > W + 50 { mv = true; continue }; if mv { g.moveTo(x, y); mv = false } else { g.lineTo(x, y) } }
                g.stroke()
            }
        }
        g.fillStyle = "rgba(150,152,156,.88)"
        for rw in RW { let u0 = -60.0, u1 = 860 + rw.xr, xa = rw.x + rw.ts * u0, xb = rw.x + rw.ts * u1; g.fillRect(X(Swift.min(xa, xb)), Y(rw.z - rw.len / 2 - 60), abs(xb - xa) * k, (rw.len + 120) * k) }
        g.fillStyle = "#34373c"
        for rw in RWA {
            g.fillRect(X(rw.x - rw.w / 2), Y(rw.z - rw.len / 2), rw.w * k, rw.len * k)
            if k * rw.len > 40 { g.strokeStyle = "#e5e7eb"; g.lineWidth = Swift.max(1, 1.2 * k); g.setLineDash([Swift.max(3, 18 * k), Swift.max(3, 18 * k)]); g.beginPath(); g.moveTo(X(rw.x), Y(rw.z - rw.len / 2)); g.lineTo(X(rw.x), Y(rw.z + rw.len / 2)); g.stroke(); g.setLineDash([]) }
        }
        for a in ARW { g.save(); g.translate(X(a.x), Y(a.z)); g.rotate(-atan2(a.sh, a.ch)); g.fillStyle = "#34373c"; g.fillRect(-a.w / 2 * k, -a.len / 2 * k, a.w * k, a.len * k); g.restore() }
        for o in OBS {
            let x = X(o.x - o.hx), y = Y(o.z - o.hz), w = o.hx * 2 * k, h = o.hz * 2 * k
            if x > W || y > W || x + w < 0 || y + h < 0 { continue }
            g.fillStyle = "rgba(0,0,0,.35)"; g.fillRect(x + 2, y + 2, w, h); g.fillStyle = "#b9bec4"; g.fillRect(x, y, w, h); g.strokeStyle = "#7d838a"; g.lineWidth = 1; g.strokeRect(x, y, w, h)
        }
    }
    if range < 1500 {
        g.fillStyle = "#38bdf8"
        for q in GA { let x = X(q.x), y = Y(q.z); if x < 0 || y < 0 || x > W || y > W { continue }; g.beginPath(); g.arc(x, y, 3, 0, 7); g.fill() }
        g.strokeStyle = "#fb923c"; g.lineWidth = 2
        for q in FZ { g.beginPath(); g.arc(X(q.x), Y(q.z), Swift.max(4, q.r * k), 0, 7); g.stroke() }
    }
    var L: [(String, Double, String)] = []
    func dot(_ o: Object3D, _ c: String, _ n: String, _ sz: Double) {
        let x = X(o.position.x), y = Y(o.position.z); g.save(); g.translate(x, y); g.rotate(-o.rotation.y); g.fillStyle = c; g.fillRect(-sz / 2, -sz, sz, sz * 2); g.restore()
        if !mini && !n.isEmpty { g.fillStyle = c; g.font = "bold 18px sans-serif"; g.textAlign = "center"; g.fillText(n, x, y - sz - 3) }
        L.append((n, hypot(o.position.x - p.x, o.position.z - p.z, 0), c))
    }
    for (i, v) in VEH.enumerated() { if v.visible && i < VN.count { dot(v, VN[i].1, VN[i].0, 5) } }
    if TUGO.visible { dot(TUGO, "#f87171", "터그", 5) }
    for k2 in CRTS { if k2.g.visible { dot(k2.g, "#fbbf24", "", 3) } }
    for v in FFT { if v.visible { dot(v, "#ef4444", "소방차", 6) } }
    g.fillStyle = "#fde68a"
    for w in PPL { if w.visible { g.beginPath(); g.arc(X(w.position.x), Y(w.position.z), 2, 0, 7); g.fill() } }
    if WF.i > 0 && st.dead { g.fillStyle = "rgba(255,90,20,.9)"; g.beginPath(); g.arc(X(deathPos.x), Y(deathPos.z), 6, 0, 7); g.fill() }
    let F = V3(0, 0, -1).applyQuaternion(P.quaternion), a = atan2(F.x, -F.z)
    g.save(); g.translate(W / 2, W / 2); g.rotate(a); g.fillStyle = "#ef4444"; g.strokeStyle = "#fff"; g.lineWidth = 2; g.beginPath(); g.moveTo(0, -13); g.lineTo(9, 10); g.lineTo(0, 5); g.lineTo(-9, 10); g.closePath(); g.fill(); g.stroke(); g.restore()
    g.fillStyle = "#fff"; g.font = "bold " + (mini ? "14" : "20") + "px sans-serif"; g.textAlign = "center"; g.fillText("N", W / 2, mini ? 16 : 24); g.restore()
    if mini { g.strokeStyle = "#e2e8f0"; g.lineWidth = 3; g.beginPath(); g.arc(W / 2, W / 2, W / 2 - 2, 0, 7); g.stroke() }
    return L
}

var LDt = 0.0
func mapBusy(_ cv: Canvas2D, _ txt: String, _ pr: Double?, _ full: Bool) {
    let g = cv.getContext("2d"), W = Double(cv.width), h = full ? W : 110, y = full ? 0 : W - h, cy = full ? W / 2 : y + h / 2, a = performanceNow() * 0.006
    g.save(); g.fillStyle = full ? "#0b1118" : "rgba(8,14,22,.82)"; g.fillRect(0, y, W, h)
    let sx = full ? W / 2 : 60, sy = full ? cy - 50 : cy
    g.lineWidth = 7; g.lineCap = "round"; g.strokeStyle = "#ffffff22"; g.beginPath(); g.arc(sx, sy, 24, 0, 7); g.stroke(); g.strokeStyle = "#38bdf8"; g.beginPath(); g.arc(sx, sy, 24, a, a + 1.8); g.stroke()
    g.fillStyle = "#fff"; g.font = "bold 28px sans-serif"; g.textBaseline = "middle"; g.textAlign = full ? "center" : "left"
    g.fillText(txt + (pr == nil ? "" : " " + jsNumberString(pr!) + "%"), full ? W / 2 : 108, full ? cy + 18 : cy - (pr == nil ? 0 : 12))
    if let pr = pr { let bx = full ? W * 0.2 : 108, bw = full ? W * 0.6 : W - 140, by = full ? cy + 52 : cy + 20; g.fillStyle = "#ffffff25"; g.fillRect(bx, by, bw, 9); g.fillStyle = "#38bdf8"; g.fillRect(bx, by, bw * pr / 100, 9) }
    g.restore()
}
func mapLeft() -> Int {
    let R = Swift.min(MZ, 3500) * 1.3 + CH; var n = 0
    func near(_ q: TQItem) -> Bool { let dx = X0 + (Double(q.i) + 0.5) * CH - P.position.x, dz = Z0 + (Double(q.j) + 0.5) * CH - P.position.z; return dx * dx + dz * dz < R * R }
    for q in TQ { if near(q) { n += 1 } }
    if let c = TQc, near(c) { n += 1 }
    return n
}
func drawMap() {
    guard let cv = document.getElementById("gmap"), st != nil else { return }
    if cv.dataset["r"] == nil {
        if cv.dataset["w"] == nil {
            cv.dataset["w"] = "1"; LDt = 0
            setTimeout({ cv.dataset["r"] = "1"; drawMap() }, 350)
            func spin() { if cv.dataset["r"] != nil || !cv.isConnected { return }; mapBusy(cv.canvas(), "지도 로딩중…", nil, true); requestAnimationFrame { spin() } }
            spin()
        }
        return
    }
    let L = drawSat(cv.canvas(), MZ, false) ?? []
    let left = MZ <= 3500 ? mapLeft() : 0
    if left != 0 { LDt = Swift.max(LDt, Double(left)); mapBusy(cv.canvas(), "지형 로딩중…", Swift.min(99, jsRound((1 - Double(left) / LDt) * 100)), false) } else { LDt = 0 }
    let rw = RW[apIx(P.position.x, P.position.z)]
    DOM("gmz").textContent = "±" + jsNumberString(jsRound(MZ)) + " m"
    if let e = document.getElementById("gml") {
        var rows = ""
        if !L.isEmpty { rows = L.map { r in "<span style=\"color:" + r.2 + "\">■</span> " + (r.0.isEmpty ? "카트" : r.0) + " — " + jsNumberString(jsRound(r.1)) + " m" }.joined(separator: "<br>") } else { rows = "호출된 지상조업 차량이 없어요" }
        e.innerHTML = "<small>내 위치</small><b>" + rw.sn + " 공항 · " + (st.gate != nil ? "게이트 " + st.gate!.n : "게이트 밖") + "</b><div class=\"ds\">" + rows + "</div>"
    }
}

func core09_initAirportMap() {
    mapHtml = { #"<div class="mp" style="display:flex;gap:8px;height:calc(min(450px,100vh - 24px - var(--sa) - var(--sb)) - 118px);overflow:hidden"><canvas id="gmap" width="640" height="640" style="height:100%;aspect-ratio:1;flex:none;border-radius:10px;background:#0b1118;touch-action:none"></canvas><div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:6px;overflow:hidden"><div class="cd" style="margin:0;padding:6px 8px"><div class="sr" style="margin:0;justify-content:space-between"><button data-m="z-">−</button><b id="gmz"></b><button data-m="z+">＋</button></div></div><div class="cd" id="gml" style="margin:0;padding:8px;flex:1;min-height:0;overflow:auto;font-size:12px"></div></div></div>"# }
    DOM("tab").addEventListener("click") { e in
        guard let b = e.target?.closest("[data-m]") else { return }
        MZ = clm(b.dataset["m"] == "z+" ? MZ * 1.6 : MZ / 1.6, 80, 8000); drawMap()
    }
    var PTR: [(Int, Ev)] = []; var pd = 0.0
    // (원본: { passive:false } — preventDefault 로 스크롤 차단)
    DOM("tab").addEventListener("wheel") { e in
        if e.target?.id != "gmap" { return }; e.preventDefault(); MZ = clm(MZ * (e.deltaY > 0 ? 1.2 : 1 / 1.2), 80, 8000); drawMap()
    }
    DOM("tab").addEventListener("pointerdown") { e in
        if e.target?.id == "gmap" { if e.isPrimary { PTR.removeAll() }; if let i = PTR.firstIndex(where: { $0.0 == e.pointerId }) { PTR[i] = (e.pointerId, e) } else { PTR.append((e.pointerId, e)) }; pd = 0 }
    }
    DOM("tab").addEventListener("pointermove") { e in
        guard let i = PTR.firstIndex(where: { $0.0 == e.pointerId }) else { return }
        PTR[i] = (e.pointerId, e)
        if PTR.count == 2 { let a = PTR[0].1, b = PTR[1].1, d = hypot(a.clientX - b.clientX, a.clientY - b.clientY, 0); if pd > 0 { MZ = clm(MZ * pd / d, 80, 8000); drawMap() }; pd = d }
    }
    let pe: (Ev) -> Void = { e in PTR.removeAll { $0.0 == e.pointerId }; pd = 0 }
    DOM("tab").addEventListener("pointerup", pe); DOM("tab").addEventListener("pointercancel", pe)
    setInterval({ if TAB.open != 0 && TAB.pg == "map" { drawMap() } }, 200)
}
