// ext/82-net-sync.js 변환
/* ===== 함께 비행(P2P) 2.8/3: 사건 알림 · 일시정지 · 날씨 · 지상 차량 · 택싱 경로 동기화 =====
 방장이 보내고 참가자가 그대로 따른다.
 - 사건(E): 이륙·착륙·사고·비행 다시 시작·시작 화면으로 나감. 참가자 화면에 알림으로 뜬다.
 - 일시정지: 방장이 멈추면 참가자도 멈추고 '방장이 일시정지했어요'가 뜬다. 참가자는 풀 수 없다(63-pause 의 PAUSE.lock). 1초마다 상태를 다시 보내 놓치지 않게 한다.
 - 날씨(X): 바람 시간축(WX.t) 오프셋·모드, 강수(WXP) 모드/종류 + 벽시계 오프셋을 맞춘다. 5초마다.
 - 지상 차량(Hv): 연료차·급수차·캐터링·수하물·터그 등 VEH/TUGO 의 위치·방향·보임 여부를 0.1초마다 보내고, 참가자는 부드럽게 따라간다.
   (차량 안의 팔·호스 같은 세부 동작과 승객 계단·탑승교는 아직 같이 보이지 않는다.)
 - 택싱 경로(Tr/Tc): 허가 후 표시되는 경로를 그대로 띄우고, 방장이 지우면 같이 지운다.
 `?nonet` 로 끈다. */
import Foundation

private func nsG() -> Bool { return WNET.mode == "guest" && WNET.G.on }
private func nsH() -> Bool { return WNET.mode == "host" && WNET.open() }
private func nsT(_ m: String, _ k: String = "") { toast(m, k) }
private func nsMenu() -> Bool { return inMenu != 0 }
private func nsRd(_ x: Double, _ d: Int) -> Double { return Double(toFixed(x, d)) ?? x }
private func nsNum(_ a: Any?) -> Double? { if let n = a as? NSNumber, !(a is Bool) { return n.doubleValue }; return nil }

private var nsPa: Bool? = nil, nsPd: Bool? = nil, nsPp: Bool? = nil, nsPm: Bool? = nil
private var nsWOff = 0.0, nsDOff = 0.0, nsWApplied = false, nsWxpG = false
private var nsLastV = ""
private var nsVT: [Any] = [], nsVt0 = 0.0
private var nsRT: [(g: Object3D, sk: Bool)]? = nil, nsRL: [[Object3D]] = [], nsLastN: [[String]] = []
private var nsTrLast = ""

private func nsApplyPause(_ on: Bool, _ say: Bool) {
    let ch = PAUSE.on != on
    if ch { PAUSE.set(on) }
    if PAUSE.bd != nil { PAUSE.note(on ? "방장이 일시정지했어요" : "") }
    if ch && say { nsT(on ? "방장이 일시정지했어요" : "방장이 계속했어요") }
}
private func nsEv(_ k: String, _ x: [String: Any]? = nil) {
    if nsH() { var o: [String: Any] = ["k": k]; if let x = x { for (a, b) in x { o[a] = b } }; WNET.sendR("E", o) }
}
private func nsVehs() -> [Object3D] { var a = VEH; a.append(TUGO); return a }
private func nsSendX(_ to: Int? = nil) {
    guard let wx = WX else { return }
    var o: [String: Any] = ["wm": wx.mode, "wt": wx.t(), "dn": dateNow()]
    if let w = WXP { o["pm"] = w.mode; o["ps"] = w.sel }
    WNET.sendR("X", o, to)
}
private func nsRoots() -> [(g: Object3D, sk: Bool)] {
    var a: [(g: Object3D, sk: Bool)] = nsVehs().map { ($0, true) }
    for o in [BELT, CTL, GPL, LNZ, CHG, SCS, FHS, FNZ] as [Object3D] where !a.contains(where: { $0.g === o }) { a.append((o, false)) }
    return a
}
private func nsNodes() {
    let rs = nsRoots()
    if nsRT == nil || nsRT!.count != rs.count {
        nsRT = rs
        nsRL = rs.map { r in var l: [Object3D] = []; r.g.traverse { l.append($0) }; return l }
        nsLastN = rs.map { _ in [] }
    }
}
private func nsSendRoute(_ to: Int? = nil) {
    guard let r = TaxiGuide.route else { return }
    let o = routeJ(r)
    let s = jsonStringify(o)
    if s.utf8.count < 60000 { WNET.sendR("Tr", o, to) }
}

func ext82s_initNetSync() {
    if !WNET.ok { return }
    /* ---------- 일시정지 ---------- */
    PAUSE.lock = { nsG() }; PAUSE.lockMsg = "일시정지는 방장만 바꿀 수 있어요"
    /* ---------- 사건 (방장) ---------- */
    setInterval({
        if WNET.mode != "host" { return }
        let m = nsMenu()
        if m != nsPm { if nsPm == false && m { nsEv("menu") }; nsPm = m; nsPa = nil; nsPd = nil }
        if m || st == nil { return }
        if nsPa != nil && st.air != nsPa! { nsEv(st.air ? "takeoff" : "land") }; nsPa = st.air
        if st.dead && nsPd != true { nsEv("crash") }; nsPd = st.dead
        let z = PAUSE.on; if nsPp != nil && z != nsPp! { nsEv("pause", ["on": z]) }; nsPp = z
    }, 200)
    setInterval({ if nsH() { nsEv("pz", ["on": PAUSE.on]) } }, 1000)
    let r0 = resetHook
    resetHook = { a in r0(a); if nsH() { nsEv("reset") } }
    WNET.on("m:E") { a, _ in
        guard nsG(), let o = a as? [String: Any], let k = o["k"] as? String else { return }
        let on = (o["on"] as? NSNumber)?.boolValue ?? false
        if k == "pause" { nsApplyPause(on, true); return }
        if k == "pz" { nsApplyPause(on, false); return }
        let M = ["takeoff": "이륙했어요", "land": "착륙했어요", "crash": "사고가 났어요", "reset": "방장이 비행을 다시 시작했어요", "menu": "방장이 시작 화면으로 나갔어요"]
        if let m = M[k] { nsT(m, k == "crash" ? "w" : "") }
    }
    WNET.on("close") { _, _ in
        if WNET.mode == "guest" && PAUSE.on { PAUSE.set(false); if PAUSE.bd != nil { PAUSE.note("") } }
    }
    /* ---------- 날씨 ---------- */
    setInterval({ if nsH() { nsSendX() } }, 5000)
    WNET.on("open") { a, _ in if WNET.mode == "host", let id = a as? Int { setTimeout({ nsSendX(id) }, 300) } }
    WNET.on("m:X") { a, _ in
        guard nsG(), let o = a as? [String: Any], let wx = WX else { return }
        if !nsWApplied { nsWApplied = true; wx.tHook = { performanceNow() / 1000 + nsWOff } }
        if let wt = nsNum(o["wt"]) { nsWOff = wt - performanceNow() / 1000 }
        if let dn = nsNum(o["dn"]) { nsDOff = dn - dateNow() }
        if let wm = o["wm"] as? String, wm != wx.mode { wx.mode = wm; wx._c = [:] }
        if let w = WXP, let pm = o["pm"] as? String {
            w.mode = pm == "manual" ? "manual" : "auto"
            if let ps = o["ps"] as? String, w.TYPES[ps] != nil { w.sel = ps }
            if !nsWxpG {
                nsWxpG = true
                let g0 = w.atHook
                w.atHook = { ap in
                    if !nsG() { return g0(ap) }
                    if w.mode == "manual" { return w.sel }
                    let per = ((dateNow() + nsDOff) / w.PERIOD).rounded(.down), r = wxHash(jsNumberString(SEED) + ":wxp:" + String(ap) + ":" + jsNumberString(per))
                    return r < 0.34 ? "CLR" : r < 0.58 ? "CLD" : r < 0.76 ? "RA" : r < 0.83 ? "HRA" : r < 0.94 ? "SN" : "TS"
                }
            }
        }
    }
    WNET.on("close") { _, _ in if WNET.mode == "guest" && nsWApplied { nsWOff = 0; nsDOff = 0 } }
    /* ---------- 지상 차량 ---------- */
    setInterval({
        if !nsH() || nsMenu() { return }
        let a = nsVehs(); if a.isEmpty { return }
        let o: [Any] = a.map { g in g.visible ? ([1, nsRd(g.position.x, 1), nsRd(g.position.y, 2), nsRd(g.position.z, 1), nsRd(g.rotation.y, 3), nsRd(g.scale.x, 2)] as [Any]) : (0 as Any) }
        let j = jsonStringify(o)
        if j == nsLastV { return }; nsLastV = j; WNET.sendF("Hv", o)
    }, 100)
    WNET.on("open") { _, _ in nsLastV = "" }
    WNET.on("m:Hv") { a, _ in if nsG(), let o = a as? [Any] { nsVT = o } }
    func vloop() {
        requestAnimationFrame { vloop() }
        if !nsG() || nsVT.isEmpty { return }
        let t = performanceNow()
        var dt = (t - nsVt0) / 1000; if dt == 0 || dt.isNaN { dt = 0.016 }; dt = Swift.min(0.1, dt); nsVt0 = t
        let a = nsVehs(), k = 1 - exp(-dt * 12)
        var i = 0
        while i < a.count && i < nsVT.count {
            defer { i += 1 }
            let g = a[i]
            guard let v = nsVT[i] as? [Any], v.count >= 6 else { if g.visible { g.visible = false }; continue }
            let vx = nsNum(v[1]) ?? 0, vy = nsNum(v[2]) ?? 0, vz = nsNum(v[3]) ?? 0, vr = nsNum(v[4]) ?? 0, vs = nsNum(v[5]) ?? 0
            let far = !g.visible || hypot(g.position.x - vx, g.position.z - vz) > 25
            if !g.visible { g.visible = true }
            if far { g.position.set(vx, vy, vz); g.rotation.y = vr }
            else {
                g.position.x += (vx - g.position.x) * k; g.position.y += (vy - g.position.y) * k; g.position.z += (vz - g.position.z) * k
                var d = vr - g.rotation.y; d = atan2(sin(d), cos(d)); g.rotation.y += d * k
            }
            if vs != 0 && g.scale.x != vs { g.scale.setScalar(vs) }
        }
    }
    vloop()
    /* ---------- 차량 세부 동작(팔·호스·리프트·탑승교 등): 바뀐 마디만 보낸다 ---------- */
    setInterval({
        if !nsH() || nsMenu() { return }
        nsNodes()
        var out: [[Any]] = []
        let RT = nsRT!
        for ri in 0..<RT.count {
            let L = nsRL[ri]
            var ni = RT[ri].sk ? 1 : 0
            while ni < L.count {
                let o = L[ni], e = o.rotation
                let k: [Double] = [o.visible ? 1 : 0, nsRd(o.position.x, 2), nsRd(o.position.y, 2), nsRd(o.position.z, 2), nsRd(e.x, 3), nsRd(e.y, 3), nsRd(e.z, 3), nsRd(o.scale.x, 2), nsRd(o.scale.y, 2), nsRd(o.scale.z, 2)]
                let j = k.map { jsNumberString($0) }.joined(separator: ",")
                if ni >= nsLastN[ri].count { nsLastN[ri] += [String](repeating: "", count: ni + 1 - nsLastN[ri].count) }
                if nsLastN[ri][ni] != j { nsLastN[ri][ni] = j; out.append([ri, ni] + k.map { $0 as Any }) }
                ni += 1
            }
        }
        var i = 0
        while i < out.count { WNET.sendR("Hn", Array(out[i..<Swift.min(i + 200, out.count)])); i += 200 }
    }, 150)
    WNET.on("open") { _, _ in nsRT = nil }
    WNET.on("m:Hn") { a, _ in
        guard nsG(), let arr = a as? [Any] else { return }
        nsNodes()
        for x in arr {
            guard let r = x as? [Any], r.count >= 12, let ri = nsNum(r[0]), let ni = nsNum(r[1]), Int(ri) >= 0, Int(ri) < nsRL.count else { continue }
            let L = nsRL[Int(ri)]; if Int(ni) < 0 || Int(ni) >= L.count { continue }
            let o = L[Int(ni)]; let n = r.map { nsNum($0) ?? 0 }
            o.visible = n[2] != 0; o.position.set(n[3], n[4], n[5]); o.rotation.set(n[6], n[7], n[8]); o.scale.set(n[9], n[10], n[11])
        }
    }
    /* ---------- 빨리감기·슬로모션 ---------- */
    setInterval({ if nsH() { WNET.sendR("Ff", ["f": ff, "s": slow] as [String: Any]) } }, 1500)
    WNET.on("m:Ff") { a, _ in
        guard nsG(), let o = a as? [String: Any], !PAUSE.on else { return }
        if let f = nsNum(o["f"]), f > 0.01, f <= 64, ff != f { ff = f }
        if let s = nsNum(o["s"]), slow != s { slow = s }
    }
    /* ---------- 택싱 경로 ---------- */
    ATCManager.on("taxiRoute") { _ in if nsH() { nsSendRoute() } }
    let c0 = TaxiGuide.clearHook
    TaxiGuide.clearHook = { why in
        let had = TaxiGuide.route != nil
        c0(why)
        if had && nsH() { WNET.sendR("Tc", [String: Any]()) }
    }
    WNET.on("open") { a, _ in if WNET.mode == "host", let id = a as? Int { setTimeout({ nsSendRoute(id) }, 500) } }
    WNET.on("m:Tr") { a, _ in
        guard nsG(), let o = a as? [String: Any], o["points"] is [Any], let r = routeFrom(o) else { return }
        TaxiGuide.activate(r)
    }
    WNET.on("m:Tc") { _, _ in if nsG() && TaxiGuide.route != nil { TaxiGuide.clear("") } }
}
