// ext/85-net-cabin.js 변환
/* ===== 함께 비행(P2P) 3.5/3: 객실 안 서로의 모습(걷기 포함) =====
 객실 시점(창가·통로·걷기)에 있는 사람의 객실 안 위치를 10Hz 로 서로 보낸다('W', 방장이 중계).
 내가 객실 시점일 때, 같은 객실에 있는 다른 사람을 사람 모형 + 이름표로 보여 준다(걸을 때 걸음걸이는 생략, 위치·방향만).
 조종석에 있는 사람(기장)은 객실에 안 보인다. 참가자는 비행 중에도 객실을 걸어 다닐 수 있다(84-cabin 의 walkAllowed).
 `?nonet` 로 끈다. */
import Foundation

private final class NCRec {
    var g: Group? = nil
    var x = 0.0, z = 0.0, y = 0.0, s = 0, t = 0.0, initd = false
    var tx = 0.0, tz = 0.0, ty = 0.0
    var role = "", name = "", body: PersonGroup? = nil, tag: Sprite? = nil
}
private var ncR: [Int: NCRec] = [:]
private var ncLastS = "", ncLt = 0.0
private var ncFoTag: Sprite? = nil, ncFoName = ""

private func ncRd(_ x: Double, _ d: Int) -> Double { return Double(toFixed(x, d)) ?? x }
private func ncRole(_ id: Int) -> String { return NETV.roleOf(id) }

private func ncTag(_ name: String) -> Sprite {
    let c = document.createElement("canvas"); c.width = 256; c.height = 64
    let x = c.getContext("2d")
    x.fillStyle = "rgba(8,14,22,.78)"; x.fillRect(0, 8, 256, 48); x.strokeStyle = "#7dd3fc"; x.lineWidth = 2; x.strokeRect(1, 9, 254, 46)
    x.fillStyle = "#e6f6ff"; x.font = "bold 28px system-ui,sans-serif"; x.textAlign = "center"; x.textBaseline = "middle"; x.fillText(name, 128, 33)
    let t = CanvasTexture(c.canvas())
    let sp = Sprite(SpriteMaterial(["map": t, "depthTest": false, "transparent": true]))
    sp.scale.set(0.62, 0.155, 1); sp.position.y = 2.0; sp.renderOrder = 999
    return sp
}
private func ncWalk(_ body: PersonGroup?, _ d: Double, _ dt: Double) {
    guard let u = body?.p, !u.legs.isEmpty else { return }
    let v = d / Swift.max(dt, 0.001), mv: Double = (v > 0.12 && d < 2) ? 1 : 0
    u.a += (mv - u.a) * Swift.min(1, dt * 7); if mv != 0 { u.ph += d * 4.1 }
    let s = sin(u.ph), c = cos(u.ph), a = u.a
    for (i, l) in u.legs.enumerated() {
        let q: Double = i != 0 ? -1 : 1, sw = s * q
        l.hip.rotation.x = sw * 0.55 * a; l.kn.rotation.x = -(0.08 + Swift.max(0, c * q) * 0.95) * a; l.ft.rotation.x = (Swift.max(0, c * q) * 0.95 - sw * 0.55 + 0.08) * a * 0.8
    }
    for (i, m) in u.arms.enumerated() {
        let q: Double = i != 0 ? -1 : 1
        m.sh.rotation.x = -s * q * 0.45 * a; m.el.rotation.x = -0.12 - Swift.max(0, -s * q) * 0.35 * a
    }
}
/* 역할별 제복: 기장·부기장=흰 셔츠+남색 견장(조끼), 승무원=남색 제복+붉은 스카프(조끼), 승객=사복 */
private let NC_UNI: [String: (shirt: Int, vest: Int)] = ["기장": (0xf1f5f9, 0x1e2a4a), "부기장": (0xf1f5f9, 0x1e2a4a), "승무원": (0x1e3a8a, 0xb91c1c)]
private func ncMake(_ id: Int, _ r: NCRec) -> Group {
    let g = Group(); let u = NC_UNI[ncRole(id)]
    r.role = ncRole(id)
    let body: PersonGroup
    if let u = u { body = mkPerson(["shirt": u.shirt, "vest": u.vest]) }
    else { body = mkPerson(["shirt": [0x2563eb, 0x16a34a, 0xdb2777, 0xca8a04][id % 4], "vest": 0x2563eb]) }
    body.rotation.y = Double.pi; g.add(body); r.body = body
    if let p = body.p { p.a = 0; p.ph = 0 }
    let n = NETV.peers[id]?.name ?? (id != 0 ? "승객" + String(id) : "기장")
    r.name = n; let sp = ncTag(n); g.add(sp); r.tag = sp
    return g
}
private func ncGone(_ id: Int) {
    if let r = ncR[id], let g = r.g { g.parent?.remove(g); r.g = nil }
    ncR[id] = nil
}

func ext85b_initNetCabin() {
    if !WNET.ok { return }
    func mine() -> [String: Any]? {
        guard let c = CABV, c.on, let k = CAB.seatCam() else { return nil }
        return ["x": ncRd(k.pos.x, 2), "z": ncRd(k.pos.z, 2), "y": ncRd(k.yaw, 2), "s": c.seat]
    }
    setInterval({
        if !WNET.open() { return }
        let now = performanceNow()
        guard let m = mine() else {
            if ncLastS != "0" { ncLastS = "0"; WNET.sendR("W", ["s": 0] as [String: Any]) }
            return
        }
        let k = jsNumberString(m["x"] as! Double) + "," + jsNumberString(m["z"] as! Double) + "," + jsNumberString(m["y"] as! Double) + "," + String(m["s"] as! Int)
        if k == ncLastS && now - ncLt < 2000 { return }
        ncLastS = k; ncLt = now; WNET.sendF("W", m)
    }, 100)
    WNET.on("m:W") { a, b in
        guard let o = a as? [String: Any], let s = (o["s"] as? NSNumber)?.doubleValue, let from = b as? Int else { return }
        let r: NCRec
        if let e = ncR[from] { r = e } else { r = NCRec(); ncR[from] = r }
        r.s = Int(s); r.t = performanceNow()
        if r.s > 0, let x = (o["x"] as? NSNumber)?.doubleValue, let z = (o["z"] as? NSNumber)?.doubleValue, x.isFinite, z.isFinite {
            let yy = (o["y"] as? NSNumber)?.doubleValue ?? 0
            if !r.initd { r.x = x; r.z = z; r.y = yy; r.initd = true }
            r.tx = x; r.tz = z; r.ty = yy
        }
    }
    WNET.on("close") { a, _ in
        let o = a as? [String: Any]
        if let id = o?["id"] as? Int, id >= 0 { ncGone(id) } else { for id in Array(ncR.keys) { ncGone(id) } }
    }
    WNET.on("swap") { _, _ in for id in Array(ncR.keys) { ncGone(id) } }
    WNET.on("m:Lv") { a, _ in if let o = a as? [String: Any], let id = (o["id"] as? NSNumber)?.intValue { ncGone(id) } }
    func loop() {
        requestAnimationFrame { loop() }
        let c = CABV, G = c?.G, show = G != nil && c!.on && G!.visible && WNET.open()
        for (id, r) in ncR {
            let want = show && r.s > 0 && performanceNow() - r.t < 3000 && r.initd
            if !want { r.g?.visible = false; continue }
            if let g = r.g, r.role != ncRole(id) { g.parent?.remove(g); r.g = nil }
            if r.g == nil { r.g = ncMake(id, r) }
            let g = r.g!
            if g.parent !== G! { G!.add(g) }
            g.visible = true
            if let nm = NETV.peers[id]?.name, r.name != nm, let old = r.tag {
                g.remove(old); r.name = nm; r.tag = ncTag(nm); g.add(r.tag!)
            }
            let ox = r.x, oz = r.z
            r.x += (r.tx - r.x) * 0.25; r.z += (r.tz - r.z) * 0.25
            ncWalk(r.body, hypot(r.x - ox, r.z - oz), 0.016)
            var d = r.ty - r.y; d = atan2(sin(d), cos(d)); r.y += d * 0.25
            g.position.set(r.x, c!.yF + (r.s == 3 ? 0 : -0.35), r.z); g.rotation.y = r.y
        }
    }
    loop()
    /* 조종석: 부기장 자리 모형에 이름표(부기장 역할 사람, 없으면 조종석 시점인 다른 참가자) */
    setInterval({
        guard let F = CKPLUS?.fo else { return }
        var nm = ""
        if WNET.open() {
            let ids = NETV.peers.filter { $0.key != WNET.id }.sorted { $0.key < $1.key }
            let f = ids.first { NETV.roleOf($0.key) == "부기장" } ?? ids.first { $0.value.cm == 1 && $0.key != 0 && !(WNET.HO != nil && WNET.HO!.to == $0.key) }
            if let f = f { nm = f.value.name }
        }
        if nm == ncFoName && (ncFoTag != nil || nm.isEmpty) { return }
        ncFoName = nm
        if let t = ncFoTag { F.remove(t); ncFoTag = nil }
        if !nm.isEmpty { let t = ncTag(nm); t.position.set(0, 0.95, 0); F.add(t); ncFoTag = t }
    }, 700)
}
