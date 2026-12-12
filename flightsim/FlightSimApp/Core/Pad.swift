// 09-loop-groundops-tablet.js (8/?): 콕핏 팔걸이 패드 스탠드 (누르면 눈앞으로 빠져나옴)
import Foundation

final class PadT { var side = 0, s = 0, t = 0.0 }
let PAD = PadT()
final class PadUD { var sc: Double, rp: V3, rq: Quaternion, cv: Canvas2D, g: Canvas2DContext, tx: CanvasTexture, dr = false
    init(sc: Double, rp: V3, rq: Quaternion, cv: Canvas2D, g: Canvas2DContext, tx: CanvasTexture) { self.sc = sc; self.rp = rp; self.rq = rq; self.cv = cv; self.g = g; self.tx = tx } }

func padBuild(_ G: Group, _ bx: (Double, Double, Double, Material, Double, Double, Double, Object3D?) -> Mesh, _ dk2: Material, _ mtl: Material, _ M: (Int, Double?, Double?) -> MeshStandardMaterial) -> [PadDeck] {
    var out: [PadDeck] = []; let bz = M(0x0b0d0f, 0.25, 0.5)
    for s in [-1.0, 1.0] {
        let cap = s < 0, pk = cap ? 0.72 : 1.0, // 기장(왼쪽)=제자리 유지하되 스탠드째 축소 · 부기장(오른쪽)=오른쪽 벽 쪽 사이드 콘솔 위
            X0 = cap ? -0.26 : 1, Y0 = cap ? -0.372 : -0.748, Z0 = cap ? -0.03 : -0.2, YW = cap ? 0 : -0.8
        let bs = Group(); bs.position.set(X0, Y0, Z0); bs.rotation.y = YW; bs.scale.setScalar(pk); G.add(bs)
        _ = bx(0.13, 0.014, 0.2, dk2, 0, 0, 0, bs); _ = bx(0.02, 0.05, 0.2, mtl, s * 0.055, 0.02, 0, bs)
        let post = Mesh(CylinderGeometry(0.011, 0.014, 0.11, 10), mtl); post.position.set(0, 0.065, 0.02); bs.add(post)
        let hg = Mesh(SphereGeometry(0.02, 12, 8), dk2); hg.position.set(0, 0.125, 0.02); bs.add(hg)
        let cr = Group(); cr.position.set(0, 0.155, 0); cr.rotation.x = -0.95; bs.add(cr)
        _ = bx(0.245, 0.175, 0.008, dk2, 0, 0, -0.011, cr); _ = bx(0.245, 0.012, 0.03, mtl, 0, -0.09, 0, cr)
        let pd = Group(); pd.position.set(X0, Y0 + 0.155 * pk, Z0); pd.rotation.set(-0.95, YW, 0, .YXZ); G.add(pd); pd.scale.setScalar(pk)
        _ = bx(0.23, 0.16, 0.014, bz, 0, 0, 0, pd)
        let cv = Canvas2D(256, 176); let tx = CanvasTexture(cv); tx.encoding = sRGBEncoding
        let sc = Mesh(PlaneGeometry(0.214, 0.147), MeshBasicMaterial(["map": tx, "toneMapped": false])); sc.position.z = 0.0075; pd.add(sc)
        let ud = PadUD(sc: pk, rp: pd.position.clone(), rq: pd.quaternion.clone(), cv: cv, g: cv.getContext("2d"), tx: tx)
        out.append(PadDeck(pd, ud))
    }
    return out
}
func padDraw(_ p: PadDeck) {
    let u = p.ud, g = u.g, gr = g.createLinearGradient(0, 0, 256, 176); gr.addColorStop(0, "#0f2a44"); gr.addColorStop(1, "#1b2f66"); g.fillStyle = gr; g.fillRect(0, 0, 256, 176)
    g.textAlign = "left"; g.fillStyle = "#9fd4ff"; g.font = "bold 12px system-ui,sans-serif"; g.fillText("FlightSim Pad", 10, 18)
    var a = ["", ""], b = "", c = ""
    if CFG.free && BK == nil { a = ["자유 비행", ""]; b = "탭하여 승객 예약" }
    else if BK == nil { a = ["예약 없음", ""]; b = "탭하여 비행 예약" }
    else { let BK = BK!; a = [BK.no, RW[BK.dep].sn + "  ✈  " + RW[BK.tg].sn]; b = BK.on != 0 ? "비행 중" : "탑승 대기"; c = BK.on != 0 ? "도착 게이트 " + (BK.tgg != nil ? BK.tgg!.n : "-") : "출발 게이트 " + (BK.gt != nil ? BK.gt!.n : "아무 게이트") }
    g.fillStyle = "#fff"; g.font = "bold 22px system-ui,sans-serif"; g.fillText(a[0], 10, 62); g.font = "bold 20px system-ui,sans-serif"; g.fillText(a[1], 10, 92)
    g.fillStyle = "#ffd166"; g.font = "bold 15px system-ui,sans-serif"; g.fillText(b, 10, 124); g.fillStyle = "#cfe3ee"; g.font = "13px system-ui,sans-serif"; g.fillText(c, 10, 146)
    g.fillStyle = "#ffffff99"; g.fillRect(83, 166, 90, 4); u.tx.needsUpdate = true
}
func padOut(_ k: Int) { if PAD.s != 0 || TAB.open != 0 || cm != 1 { return }; PAD.side = k; PAD.s = 1; PAD.t = 0 }
func padSync(_ on: Bool) {
    if on { if PAD.s == 0 && cm == 1 && CK != nil && !CK!.PDK.isEmpty { PAD.s = 2; PAD.t = 1 } } else if PAD.s == 1 || PAD.s == 2 { PAD.s = 3 }
}
func padTick(_ dt: Double, _ fr: Int) {
    guard let c = CK, !c.PDK.isEmpty else { return }; let A = PAD
    if A.s == 1 { A.t = Swift.min(1, A.t + dt / 0.6); if A.t >= 1 { A.s = 2; tabToggle(true) } } else if A.s == 3 { A.t = Swift.max(0, A.t - dt / 0.5); if A.t <= 0 { A.s = 0 } }
    if fr % 30 == 0 || !c.PDK[0].ud.dr { c.PDK.forEach(padDraw); c.PDK[0].ud.dr = true }
    c.PDK.enumerated().forEach { (k, pk) in
        let p = pk.o, u = pk.ud
        if A.s != 0 && k == A.side {
            p.visible = A.s != 2; let e = A.t * A.t * (3 - 2 * A.t), G = c.G, gq = Quaternion(), wr = Vector3(), wo = Vector3(), qr = Quaternion()
            G.updateMatrixWorld(true); C.updateMatrixWorld(true); G.getWorldQuaternion(gq); wr.copy(u.rp); G.localToWorld(wr); qr.copy(gq).multiply(u.rq)
            wo.set(0, -0.012, -0.34); C.localToWorld(wo); wr.lerp(wo, e); qr.slerp(C.quaternion, e); G.worldToLocal(wr); gq.conjugate()
            p.position.copy(wr); p.quaternion.copy(gq.multiply(qr)); p.scale.setScalar(u.sc + (1.4 - u.sc) * e)
        } else { p.position.copy(u.rp); p.quaternion.copy(u.rq); p.scale.setScalar(u.sc); p.visible = true }
    }
}
