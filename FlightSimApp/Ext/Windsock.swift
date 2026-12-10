// ext/96b-windsock.js 변환
/* ===== 바람자루 (공항마다 활주로 양끝 옆에 하나씩) =====
 주황·흰 줄무늬 천 자루가 실제 바람(WX.at: 바람 벡터)을 따라 돌고, 바람이 세면 수평으로 펴지고 약하면 늘어진다(15노트 이상이면 수평). 돌풍에 따라 가볍게 펄럭인다.
 - 기둥(정지)과 자루(움직임) 한 쌍이 공항 활주로 양 끝 옆 150m 안쪽에 선다. 카메라에서 6km 밖이면 숨겨 그리기 호출을 쓰지 않는다. 자루는 움직이므로 정적 배칭에서 제외.
 - 기존 활주로·건물은 건드리지 않는다. `?nowindsock` 로 끈다. */
import Foundation

private final class SockT { let root: Group, hub: Group, sock: Mesh, ring: Mesh; let x: Double, z: Double, y: Double; var ph: Double, yaw = 0.0, dr = 1.2
    init(_ root: Group, _ hub: Group, _ sock: Mesh, _ ring: Mesh, _ x: Double, _ z: Double, _ y: Double, _ ph: Double) { self.root = root; self.hub = hub; self.sock = sock; self.ring = ring; self.x = x; self.z = z; self.y = y; self.ph = ph } }

func ext96b_initWindsock() {
    if rxT("[?&]nowindsock", Query.search) { return }
    let NS = 6, L = 3.6
    let g = CylinderGeometry(0.22, 0.48, L, 14, NS, true)
    do {
        var c: [Float] = []; let p = g.attributes["position"]!, o = Color(1, 0.42, 0.05), w = Color(0.96, 0.96, 0.94)
        for i in 0..<p.count {
            let t = (p.getY(i) + L / 2) / L, band = Swift.min(NS - 1, Int(floor((1 - t) * Double(NS) + 1e-4))); let k = band % 2 != 0 ? w : o
            c.append(Float(k.r)); c.append(Float(k.g)); c.append(Float(k.b))
        }
        g.setAttribute("color", BufferAttribute(c, 3))
    }
    g.rotateX(Double.pi / 2); g.translate(0, 0, L / 2) // 넓은 입구가 기둥 쪽, 좁은 끝이 바람 아래쪽(+z)
    let sockM = MeshStandardMaterial(["vertexColors": true, "roughness": 0.85, "metalness": 0, "side": DoubleSide])
    let poleG = CylinderGeometry(0.07, 0.11, 9, 8), poleM = MeshStandardMaterial(["color": 0xe8e8e8, "roughness": 0.6, "metalness": 0.1])
    let ringG = TorusGeometry(0.5, 0.035, 6, 16), ringM = MeshStandardMaterial(["color": 0x9aa0a6, "roughness": 0.5, "metalness": 0.6])
    var socks: [SockT] = []
    for r in RW {
        for sz in [-1.0, 1.0] {
            let x = r.x + (r.w != 0 ? r.w : 60) / 2 + 38, z = r.z + sz * ((r.len != 0 ? r.len : 3000) / 2 - 150), y = Swift.max(terrain(x, z), r.el)
            let root = Group(); root.position.set(x, y, z)
            let pole = Mesh(poleG, poleM); pole.position.y = 4.5; pole.castShadow = true; root.add(pole)
            let hub = Group(); hub.position.y = 9; root.add(hub)
            let ring = Mesh(ringG, ringM); ring.userData["noBatch"] = 1
            let sock = Mesh(g, sockM); sock.userData["noBatch"] = 1; sock.castShadow = true; sock.add(ring); hub.add(sock)
            root.visible = false; S.add(root); let q: Double = random(); socks.append(SockT(root, hub, sock, ring, x, z, y, q * 6.28))
        }
    }
    let s0 = step
    step = { dt in
        s0(dt)
        if inMenu != 0 { return }
        let cp = C.position, n = performanceNow() / 1000
        for s in socks {
            let dx = cp.x - s.x, dz = cp.z - s.z, near = dx * dx + dz * dz < 36e6
            if s.root.visible != near { s.root.visible = near }
            if !near { continue }
            var wx = 0.0, wz = 0.0, gust = 0.0
            if let wxm = WX { let w = wxm.at(s.x, s.y + 9, s.z); wx = w.x; wz = w.z; gust = w.gust }
            let sp = hypot(wx, wz, 0), kt = sp * 1.944
            let fl = sin(n * 5 + s.ph) * (0.04 + Swift.min(0.12, kt / 150)) + sin(n * 11.3 + s.ph * 2) * 0.02 * (1 + gust / 10)
            if sp > 0.4 { var da = atan2(wx, wz) - s.yaw; da = atan2(sin(da), cos(da)); s.yaw += da * Swift.min(1, dt * 2.5) }
            let tg = (1 - Swift.min(1, kt / 14)) * 1.25; s.dr += (tg - s.dr) * Swift.min(1, dt * 2)
            s.hub.rotation.y = s.yaw + fl * 0.6; s.sock.rotation.x = Swift.max(0, s.dr + fl * 0.7)
        }
    }
}
