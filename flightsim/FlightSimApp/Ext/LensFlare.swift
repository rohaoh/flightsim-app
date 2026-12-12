// ext/97c-lensflare.js 변환
/* ===== 렌즈 플레어 (태양을 향할 때 렌즈 안에서 생기는 반사광) =====
 태양이 화면 안(또는 가장자리 근처)에 있으면 태양-화면 중심 축을 따라 육각 조리개 반사·고리·옅은 색 반점이 생기고, 가로로 길게 뻗는 줄무늬와 따뜻한 빛 번짐이 겹친다.
 - 3D 장면과 별개인 반해상도 2D 캔버스를 화면 위에 'screen' 혼합으로 얹는다(장면 그리기 호출·셰이더 변화 없음). 태양을 안 보면 캔버스를 그리지 않는다.
 - 지형이 태양을 가리면(능선 뒤) 서서히 꺼지고, 흐림·비·눈·뇌우에서는 약해진다. 밤에는 태양 세기(sunL)를 따라 사라진다.
 - 조종석 시점의 기존 눈부심(GLE)은 그대로 두고 그 위에 플레어만 더한다.
 `?noflare` 로 끈다. */
import Foundation

func ext97c_initLensFlare() {
    if rxT("[?&]noflare", Query.search) || C == nil || P == nil || sunL == nil { return }
    let cv = document.createElement("canvas"), x = cv.getContext("2d")
    cv.style.cssText = "position:fixed;left:0;top:0;width:100vw;height:100vh;pointer-events:none;z-index:4;mix-blend-mode:screen;display:none"
    document.body.appendChild(cv)
    let D = Vector3(), SC = Vector3()
    var vis = 0.0, occ = 1.0, oT = 1.0, fr = 0, shown = false
    let GH: [(Double, Double, [Int], Double, Int)] = [(-0.55, 0.10, [255, 200, 150], 0.10, 6), (-0.25, 0.05, [150, 200, 255], 0.14, 6), (0.30, 0.07, [255, 170, 120], 0.09, 0), (0.55, 0.13, [170, 255, 190], 0.07, 6),
        (0.95, 0.06, [190, 170, 255], 0.12, 6), (1.5, 0.16, [255, 215, 160], 0.06, 0), (1.9, 0.09, [160, 210, 255], 0.08, 6)]
    func terrOcc() -> Double {
        let p = C.position; var o = 1.0
        for t in [1500.0, 4000, 9000, 20000] { let y = p.y + SUND.y * t; if terrain(p.x + SUND.x * t, p.z + SUND.z * t) > y { o = 0 } }
        return o
    }
    func wxK() -> Double { if let w = WXP { let k = w.here().k; return k == "CLR" ? 1 : k == "CLD" ? 0.3 : 0.12 }; return 1 }
    func ghost(_ cx: Double, _ cy: Double, _ r: Double, _ col: [Int], _ a: Double, _ sides: Int) {
        x.fillStyle = "rgba(" + String(col[0]) + "," + String(col[1]) + "," + String(col[2]) + "," + jsNumberString(a) + ")"; x.beginPath()
        if sides != 0 {
            for i in 0..<sides { let t = Double(i) / Double(sides) * 6.2832 + 0.5; if i != 0 { x.lineTo(cx + cos(t) * r, cy + sin(t) * r) } else { x.moveTo(cx + cos(t) * r, cy + sin(t) * r) } }
            x.closePath()
        } else { x.arc(cx, cy, r, 0, 6.2832) }
        x.fill()
    }
    func hide() { if shown { cv.style["display"] = "none"; shown = false } }
    func loop() {
        requestAnimationFrame { loop() }
        let m = inMenu != 0
        if m || st == nil || st.dead { hide(); return }
        fr += 1
        if fr % 8 == 0 { oT = terrOcc() * wxK() }; occ += (oT - occ) * 0.08
        _ = C.getWorldDirection(D); let d = SUND.dot(D)
        let day = Swift.min(1, sunL.intensity / 1.6), tgt = d > 0.4 && SUND.y > 0.015 ? Swift.min(1, (d - 0.4) / 0.35) * day * occ : 0
        vis += (tgt - vis) * 0.18
        if vis < 0.015 { hide(); return }
        SC.copy(C.position).addScaledVector(SUND, 1000).project(C)
        if SC.z > 1 { return }
        let W = Swift.max(2, Int(innerWidth) >> 1), H = Swift.max(2, Int(innerHeight) >> 1)
        if Int(cv.width) != W || Int(cv.height) != H { cv.width = Double(W); cv.height = Double(H) }
        let Wd = Double(W), Hd = Double(H)
        let sx = (SC.x * 0.5 + 0.5) * Wd, sy = (-SC.y * 0.5 + 0.5) * Hd, cx = Wd / 2, cy = Hd / 2, ed = Swift.max(abs(SC.x), abs(SC.y)), edge = Swift.max(0, Swift.min(1, (1.35 - ed) / 0.35))
        let a = vis * edge
        if a < 0.012 { hide(); return }
        if !shown { cv.style["display"] = "block"; shown = true }
        x.globalCompositeOperation = "source-over"; x.clearRect(0, 0, Wd, Hd); x.globalCompositeOperation = "lighter"
        let R0 = Swift.min(Wd, Hd), warm = Swift.max(0.35, 1 - SUND.y * 1.6) // 낮은 해일수록 붉게
        let col = [255, Int(jsRound(240 - 70 * warm)), Int(jsRound(215 - 120 * warm))]
        // 태양 둘레 빛 번짐(조종석은 기존 눈부심이 있어 약하게)
        let gk = cm == 1 ? 0.45 : 1.0, g = x.createRadialGradient(sx, sy, 0, sx, sy, R0 * 0.55)
        let cs = String(col[0]) + "," + String(col[1]) + "," + String(col[2])
        g.addColorStop(0, "rgba(" + cs + "," + jsNumberString(0.55 * a * gk) + ")"); g.addColorStop(0.18, "rgba(" + cs + "," + jsNumberString(0.22 * a * gk) + ")"); g.addColorStop(1, "rgba(" + cs + ",0)")
        x.fillStyle = g; x.fillRect(0, 0, Wd, Hd)
        // 가로 줄무늬(아나모픽)
        let sg = x.createLinearGradient(sx - R0 * 0.9, 0, sx + R0 * 0.9, 0); sg.addColorStop(0, "rgba(120,170,255,0)"); sg.addColorStop(0.5, "rgba(150,190,255," + jsNumberString(0.30 * a) + ")"); sg.addColorStop(1, "rgba(120,170,255,0)")
        x.fillStyle = sg; x.fillRect(sx - R0 * 0.9, sy - 1.2, R0 * 1.8, 2.4)
        // 축을 따라가는 반사(태양이 중심에서 멀수록 선명)
        let ax = cx - sx, ay = cy - sy
        for q in GH { let gx = sx + ax * (1 + q.0), gy = sy + ay * (1 + q.0); ghost(gx, gy, q.1 * R0, q.2, q.3 * a, q.4) }
        // 고리
        x.lineWidth = Swift.max(1, R0 * 0.012); x.strokeStyle = "rgba(255,190,140," + jsNumberString(0.10 * a) + ")"; x.beginPath(); x.arc(sx + ax * 1.0, sy + ay * 1.0, R0 * 0.30, 0, 6.2832); x.stroke()
        x.globalCompositeOperation = "source-over"
    }
    requestAnimationFrame { loop() }
}
