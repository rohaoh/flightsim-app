// ext/99-a320.js 변환 (3/3: 베젤·유리·패널 질감, 조종석에 장착, 루프)
import Foundation

private func cvT(_ w: Int, _ h: Int, _ f: (Canvas2DContext, Double, Double) -> Void) -> CanvasTexture {
    let c = Canvas2D(w, h); f(c.getContext("2d"), Double(w), Double(h)); let t = CanvasTexture(c); t.colorSpace = SRGBColorSpace; t.anisotropy = Int(MAXA); return t
}
private func noiseA(_ g: Canvas2DContext, _ w: Int, _ h: Int, _ a: Double) {
    let im = g.getImageData(0, 0, w, h); var i = 0
    while i < im.data.count {
        let r: Double = random(), n = (r - 0.5) * a
        for k in 0..<3 { im.data[i + k] = UInt8(Swift.max(0, Swift.min(255, jsRound(Double(im.data[i + k]) + n)))) }
        i += 4
    }
    g.putImageData(im, 0, 0)
}
private func bezelTex() -> CanvasTexture {
    return cvT(512, 512) { g, w, _ in
        let gr = g.createLinearGradient(0, 0, 0, w); gr.addColorStop(0, "#3a4148"); gr.addColorStop(1, "#272c31"); g.fillStyle = gr; g.fillRect(0, 0, w, w); noiseA(g, 512, 512, 10)
        let m = w * 0.069; g.fillStyle = "#000"; g.beginPath(); g.roundRect(m - 6, m - 6, w - 2 * m + 12, w - 2 * m + 12, 10); g.fill()
        g.strokeStyle = "rgba(255,255,255,.10)"; g.lineWidth = 3; g.strokeRect(3, 3, w - 6, w - 6); g.strokeStyle = "rgba(0,0,0,.5)"; g.strokeRect(m - 8, m - 8, w - 2 * m + 16, w - 2 * m + 16)
        for (x, y) in [(16.0, 16.0), (w - 16, 16.0), (16.0, w - 16), (w - 16, w - 16)] {
            let r = g.createRadialGradient(x - 2, y - 2, 1, x, y, 8); r.addColorStop(0, "#9aa3aa"); r.addColorStop(1, "#3a4046"); g.fillStyle = r; g.beginPath(); g.arc(x, y, 8, 0, 7); g.fill()
            g.strokeStyle = "#22272b"; g.lineWidth = 2; g.beginPath(); g.moveTo(x - 5, y + 3); g.lineTo(x + 5, y - 3); g.stroke()
        }
        let kx = w - 17, ky = w * 0.5; let r = g.createRadialGradient(kx - 3, ky - 3, 1, kx, ky, 11); r.addColorStop(0, "#5c646b"); r.addColorStop(1, "#15191c"); g.fillStyle = r; g.beginPath(); g.arc(kx, ky, 10, 0, 7); g.fill()
        g.strokeStyle = "#e9edf0"; g.lineWidth = 2; g.beginPath(); g.moveTo(kx, ky); g.lineTo(kx + 5, ky - 8); g.stroke()
        g.fillStyle = "rgba(235,238,240,.75)"; g.font = "600 11px Arial"; g.textAlign = "center"; g.save(); g.translate(w - 6, ky + 28); g.rotate(-Double.pi / 2); g.fillText("BRT", 0, 0); g.restore()
    }
}
private func glassTex() -> CanvasTexture {
    return cvT(256, 256) { g, w, _ in
        let gr = g.createLinearGradient(0, 0, w, w); gr.addColorStop(0, "rgba(255,255,255,.16)"); gr.addColorStop(0.35, "rgba(255,255,255,.03)"); gr.addColorStop(0.55, "rgba(255,255,255,0)"); gr.addColorStop(1, "rgba(255,255,255,.04)"); g.fillStyle = gr; g.fillRect(0, 0, w, w)
        let v = g.createRadialGradient(w / 2, w / 2, w * 0.3, w / 2, w / 2, w * 0.75); v.addColorStop(0, "rgba(0,0,0,0)"); v.addColorStop(1, "rgba(40,60,80,.10)"); g.fillStyle = v; g.fillRect(0, 0, w, w)
    }
}
private func panelTex() -> CanvasTexture {
    return cvT(2048, 256) { g, w, h in
        g.fillStyle = "#4f5a62"; g.fillRect(0, 0, w, h); noiseA(g, 2048, 256, 9); let gr = g.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, "rgba(255,255,255,.06)"); gr.addColorStop(1, "rgba(0,0,0,.18)"); g.fillStyle = gr; g.fillRect(0, 0, w, h)
        g.strokeStyle = "rgba(0,0,0,.45)"; g.lineWidth = 3; g.strokeRect(2, 2, w - 4, h - 4); g.strokeStyle = "rgba(255,255,255,.08)"; g.lineWidth = 1.5; g.strokeRect(6, 6, w - 12, h - 12)
        for x in [w * 0.17, w * 0.33, w * 0.5, w * 0.67, w * 0.83] { g.strokeStyle = "rgba(0,0,0,.3)"; g.lineWidth = 2; g.beginPath(); g.moveTo(x, 6); g.lineTo(x, h - 6); g.stroke() }
    }
}
private func mapOf(_ m: Material) -> Texture? { if let b = m as? MeshBasicMaterial { return b.map }; if let s = m as? MeshStandardMaterial { return s.map }; return nil }

/* ---------- 조종석에 장착 ---------- */
func a3_mount() -> Bool {
    guard let CKk = CK, let KT = CKT else { return false }
    var PG: Group? = CKk.PG
    if PG == nil && P != nil { P.traverse { o in if PG == nil, let me = o as? Mesh, mapOf(me.material) === KT.pan.t { PG = me.parent as? Group } } }
    guard let pg = PG else { return false }
    if jsB(pg.userData["a320"]) { A320.built = pg; return true }
    var old = Set<ObjectIdentifier>([ObjectIdentifier(KT.pfd.t), ObjectIdentifier(KT.nd.t), ObjectIdentifier(KT.eic.t), ObjectIdentifier(KT.nd2.t), ObjectIdentifier(KT.pfd2.t), ObjectIdentifier(KT.lcd.t)]); if let sb = STBY { old.insert(ObjectIdentifier(sb.t)) }
    for o in pg.children {
        guard let me = o as? Mesh else { continue }; let m = me.material; let mp = mapOf(m)
        if let mp = mp, old.contains(ObjectIdentifier(mp)) { me.visible = false }
        else if let shn = KT.shn, let mp = mp, mp === shn.t, let gh = me.geometry.parameters["height"], abs(gh - 0.2) < 0.001, abs(me.position.y - 0.025) < 0.01 { me.visible = false }
    }
    // 표시기 띠(배경) + 베젤
    let bandM = MeshStandardMaterial(["map": panelTex(), "roughness": 0.78, "metalness": 0.05]), bzM = MeshStandardMaterial(["color": 0x15191c, "roughness": 0.6, "metalness": 0.2]), bzF = MeshStandardMaterial(["map": bezelTex(), "roughness": 0.55, "metalness": 0.15]), glT = glassTex()
    let band = Mesh(PlaneGeometry(2.26, 0.26), bandM); band.position.set(0, 0.025, 0.0025); pg.add(band)
    let S2 = 0.19; let list: [(String, Double, Double?)] = [("pfd1", -0.95, nil), ("nd1", -0.72, nil), ("isis", -0.535, 0.11), ("ewd", -0.118, nil), ("sd", 0.118, nil), ("nd2", 0.72, nil), ("pfd2", 0.95, nil)]
    // SD 를 E/WD 오른쪽, ND2 앞 빈칸은 시계 자리
    for (k, x, sz) in list {
        let s = sz ?? S2; let yy = k == "isis" ? 0.06 : 0.025
        let bz = Mesh(BoxGeometry(s * 1.16, s * 1.16, 0.008), bzM); bz.position.set(x, yy, 0.003); pg.add(bz)
        let bf = Mesh(PlaneGeometry(s * 1.16, s * 1.16), bzF); bf.position.set(x, yy, 0.0072); pg.add(bf)
        let pl = Mesh(PlaneGeometry(s, s), MeshBasicMaterial(["map": A320.DU[k]!.t, "toneMapped": false])); pl.position.set(x, k == "isis" ? 0.06 : 0.025, 0.0078); pl.renderOrder = 5; pg.add(pl)
        let gl = Mesh(PlaneGeometry(s, s), MeshBasicMaterial(["map": glT, "transparent": true, "opacity": 0.55, "blending": AdditiveBlending, "depthWrite": false, "toneMapped": false])); gl.position.set(x, k == "isis" ? 0.06 : 0.025, 0.0085); gl.renderOrder = 6; pg.add(gl)
    }
    // ND 범위 클릭(ND 화면을 누르면 범위 순환)
    pg.userData["a320"] = 1; A320.built = pg; return true
}
func ext99_initA320() {
    if rxT("[?&]noa320", Query.search) { return }
    A320.ndRange = A3_NDR; A320.TG = A3_TG
    var fr = 0
    func loop() {
        requestAnimationFrame { loop() }
        let A = A320
        if !A.on || cm != 1 || st == nil { return }
        if (A.built == nil || (CK != nil && CK!.PG != nil && A.built !== CK!.PG)) && !a3_mount() { return }
        if A.fuel0 == nil || (!st.air && st.hasTO == 0) { A.fuel0 = st.fuel }
        let bt0 = (A.bt.isNaN || A.bt == 0) ? 20 : A.bt
        A.bt = bt0 + ((st.brake != 0 && !st.air && st.v.length() > 5) ? st.v.length() * 2 : -(A.bt - 20) * 0.01) * 0.016
        if PWR.ok == 0 {
            if !A.blank { for (_, u) in A.DU { u.g.setTransform(1, 0, 0, 1, 0, 0); u.g.fillStyle = "#020304"; u.g.fillRect(0, 0, Double(A3_N * 2), Double(A3_N * 2)); u.t.needsUpdate = true }; A.blank = true }
            return
        }
        A.blank = false
        let d = a3_data(); fr += 1; if A3_NDR.terr { a3_terrSweep(d) }
        if fr % 2 == 0 { a3_pfd(A.DU["pfd1"]!.g, d); A.DU["pfd1"]!.t.needsUpdate = true; A.DU["pfd2"]!.g.setTransform(1, 0, 0, 1, 0, 0); A.DU["pfd2"]!.g.drawImage(A.DU["pfd1"]!.c, 0, 0); A.DU["pfd2"]!.t.needsUpdate = true }
        if fr % 6 == 1 { a3_nd(A.DU["nd1"]!.g, d); A.DU["nd1"]!.t.needsUpdate = true; A.DU["nd2"]!.g.setTransform(1, 0, 0, 1, 0, 0); A.DU["nd2"]!.g.drawImage(A.DU["nd1"]!.c, 0, 0); A.DU["nd2"]!.t.needsUpdate = true }
        if fr % 8 == 3 { a3_ewd(A.DU["ewd"]!.g, d); A.DU["ewd"]!.t.needsUpdate = true }
        if fr % 20 == 5 { a3_sd(A.DU["sd"]!.g, d); A.DU["sd"]!.t.needsUpdate = true }
        if fr % 4 == 2 { a3_isis(A.DU["isis"]!.g, d); A.DU["isis"]!.t.needsUpdate = true }
    }
    requestAnimationFrame { loop() }
    // ND 범위: [ / ] 키
    addEventListener("keydown") { e in
        let NDR = A3_NDR
        if e.code == "BracketLeft" { NDR.i = Swift.max(0, NDR.i - 1) }; if e.code == "BracketRight" { NDR.i = Swift.min(NDR.r.count - 1, NDR.i + 1) }; if e.code == "Backslash" { NDR.terr = !NDR.terr }
    }
}
