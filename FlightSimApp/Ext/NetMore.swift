// ext/88-net-more.js 변환
/* ===== 함께 비행(P2P) 5: 핑(지점 표시) + 연결 상태 경고 =====
 - 핑: 화면 가운데가 가리키는 땅(없으면 정면 3km)에 12초 동안 빛기둥+이름표를 모두에게 보여 준다('Pg', 방장이 중계).
 - 연결 경고: 가장 느린 연결의 왕복 지연이 250ms 를 넘는 상태가 이어지면 화면 위쪽에 알린다.
 `?nonet` / `?nomore` 로 끈다. */
import Foundation

private final class NMPing { let g: Group, m: MeshBasicMaterial, t: Double, sp: Sprite
    init(_ g: Group, _ m: MeshBasicMaterial, _ t: Double, _ sp: Sprite) { self.g = g; self.m = m; self.t = t; self.sp = sp } }
private var nmPings: [NMPing] = []
private let NM_COL = [0xffd34d, 0x5dd6ff, 0xff7aa8, 0x7dff8a, 0xc59cff, 0xff9b5d, 0x5dffd0, 0xe6e6e6]
private var nmBtn: El! = nil, nmQb: El! = nil
private var nmBad = 0

private func nmRd(_ x: Double) -> Double { return Double(toFixed(x, 1)) ?? x }
private func nmAim() -> V3 {
    let d = V3(); C.getWorldDirection(d); let o = C.getWorldPosition(V3())
    var t = 50.0
    while t <= 20000 {
        let x = o.x + d.x * t, y = o.y + d.y * t, z = o.z + d.z * t
        let h = Swift.max(0, terrain(x, z))
        if y <= h { return V3(x, h, z) }
        t += t < 2000 ? 50 : 200
    }
    return V3(o.x + d.x * 3000, Swift.max(0, o.y + d.y * 3000), o.z + d.z * 3000)
}
private func nmLabel(_ name: String, _ col: Int) -> Sprite {
    let c = document.createElement("canvas"); c.width = 256; c.height = 64
    let x = c.getContext("2d")
    x.fillStyle = "rgba(8,14,22,.8)"; x.fillRect(0, 8, 256, 48)
    x.strokeStyle = "#" + padStart(String(col, radix: 16), 6, "0"); x.lineWidth = 3; x.strokeRect(1, 9, 254, 46)
    x.fillStyle = "#fff"; x.font = "bold 28px system-ui,sans-serif"; x.textAlign = "center"; x.textBaseline = "middle"; x.fillText(name, 128, 33)
    let sp = Sprite(SpriteMaterial(["map": CanvasTexture(c.canvas()), "depthTest": false, "transparent": true])); sp.renderOrder = 999
    return sp
}
private func nmAdd(_ o: [String: Any], _ from: Int) {
    guard let ox = (o["x"] as? NSNumber)?.doubleValue, let oy = (o["y"] as? NSNumber)?.doubleValue, let oz = (o["z"] as? NSNumber)?.doubleValue, ox.isFinite, oy.isFinite, oz.isFinite else { return }
    let col = NM_COL[(from % NM_COL.count + NM_COL.count) % NM_COL.count], g = Group()
    g.position.set(ox, oy, oz)
    let m = MeshBasicMaterial(["color": col, "transparent": true, "opacity": 0.45, "depthWrite": false, "blending": AdditiveBlending])
    let cy = Mesh(CylinderGeometry(6, 6, 1200, 16, 1, true), m); cy.position.y = 600; cy.frustumCulled = false; g.add(cy)
    let nm = NETV.peers[from]?.name ?? (from != 0 ? "승객" + String(from) : "방장"), sp = nmLabel(nm, col)
    sp.position.y = 1250; sp.scale.set(520, 130, 1); g.add(sp)
    S.add(g); nmPings.append(NMPing(g, m, performanceNow(), sp))
    if nmPings.count > 6 { let q = nmPings.removeFirst(); S.remove(q.g) }
    toast(nm + "님이 핑을 찍었어요", "")
}

func ext88m_initNetMore() {
    if !WNET.ok || rxT("[?&]nomore", Query.search) { return }
    WNET.RELAY.insert("Pg")
    let css = document.createElement("style")
    css.textContent = """
#netPing{position:fixed;left:calc(var(--sl,0px) + 8px);top:calc(var(--sa,0px) + 38px);z-index:9;padding:3px 10px;border-radius:999px;background:rgba(8,14,22,.85);border:1px solid #ffffff30;color:#d8ecf7;font:12px system-ui,sans-serif;display:none;cursor:pointer}
#netQ{position:fixed;left:50%;transform:translateX(-50%);top:calc(var(--sa,0px) + 8px);z-index:9;padding:3px 12px;border-radius:999px;background:rgba(60,40,0,.9);border:1px solid #ffd34d;color:#ffe9a8;font:12px system-ui,sans-serif;display:none;pointer-events:none}
body.inmenu #netPing,body.inmenu #netQ{display:none!important}
"""
    document.head.appendChild(css)
    let btn = document.createElement("div"); btn.id = "netPing"; btn.textContent = "핑 찍기"; document.body.appendChild(btn); nmBtn = btn
    let qb = document.createElement("div"); qb.id = "netQ"; document.body.appendChild(qb); nmQb = qb
    WNET.on("m:Pg") { a, b in if let o = a as? [String: Any], let from = b as? Int { nmAdd(o, from) } }
    btn.onclick = { _ in
        if !WNET.open() { return }
        let a = nmAim(), o: [String: Any] = ["x": nmRd(a.x), "y": nmRd(a.y), "z": nmRd(a.z)]
        nmAdd(o, WNET.id); WNET.sendR("Pg", o)
    }
    func loop() {
        requestAnimationFrame { loop() }
        let n = performanceNow()
        var i = nmPings.count - 1
        while i >= 0 {
            let p = nmPings[i], a = (n - p.t) / 12000
            if a >= 1 { S.remove(p.g); p.m.dispose(); nmPings.remove(at: i); i -= 1; continue }
            p.m.opacity = 0.45 * (a < 0.8 ? 1 : (1 - a) / 0.2) * (0.75 + 0.25 * sin(n / 160)); p.sp.material.opacity = a < 0.8 ? 1 : (1 - a) / 0.2
            i -= 1
        }
    }
    loop()
    setInterval({
        let on = WNET.open() && inMenu == 0
        btn.style["display"] = on ? "block" : "none"; if !on { qb.style["display"] = "none" }
    }, 700)
    WNET.on("stats") { _, _ in
        let v = WNET.rtt.values.map { Double($0) }, m = v.isEmpty ? 0 : v.max()!
        if m > 250 { nmBad += 1 } else if m < 180 { nmBad = 0 }
        if nmBad >= 2 && WNET.open() {
            qb.textContent = "연결 지연 " + jsNumberString(m) + "ms — 와이파이 상태를 확인하세요"; qb.style["display"] = btn.style["display"] == "block" ? "block" : "none"
        } else { qb.style["display"] = "none" }
    }
}
