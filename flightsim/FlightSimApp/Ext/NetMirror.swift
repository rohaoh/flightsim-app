// ext/81-net-mirror.js 변환
/* ===== 함께 비행(P2P) 2/3: 상태 거울 =====
 방장(기장)이 비행 물리·시스템·정산을 전부 돌리고, 참가자(승객)는 방장이 보내 준 기체 위치와 상태를 그대로 반영해 본다.
 - 방장: 66ms 마다 스냅샷(위치·회전·속도·st 핵심 값·조종 입력·AP·조명)을 빠른 채널로 보낸다. 연결되면 hello(지형 시드·맵·기종·출발 설정)를 보낸다.
 - 참가자: step()(물리)·mis()(승객/정산)·gateTick()·svcOps()·fuelOps()를 건너뛰고, 130ms 늦춰 보간한 위치로 기체를 놓는다.
   기어·플랩·AP 같은 조종 함수와 배속/슬로모션은 참가자 쪽에서 막는다(방장에게 전달하는 기능은 다음 단계).
 - 연결이 끊기면 참가자는 그 자리에서 자기 기기의 물리로 비행을 이어 간다(혼자 비행).
 지금 단계에서 참가자 쪽에는 지상 차량(연료차·케이터링)과 날씨가 방장과 같게 보이지 않는다.
 `?nonet` 로 끈다. */
import Foundation

struct GBuf { var rt: Double; var p: [Double]; var q: [Double]; var v: [Double] }

/// NET.G = {on:0,buf:[],last:null,delay:130,hello:null,hs:new Set(),sent:0}
final class NetGT {
    var on = false
    var buf: [GBuf] = []
    var last: [String: Any]? = nil
    var delay = 130.0
    var hello: [String: Any]? = nil
    var hs = Set<Int>()
    var sent = 0
    var keepCfg: [String: Any]? = nil
}

private let NUMK = ["fuel", "fp", "sp", "trim", "thr", "flap", "spl", "rev", "gt", "brake", "gT", "pax", "bd", "bn", "tgt", "dep", "ias", "gl", "sink"]
private let FLGK = ["air", "dead", "ej", "tail", "fsys", "hasTO", "stall"]
private let ARRK = ["n1", "fire", "cut", "edead", "wing", "td", "bot"]
private let APKK = ["on", "appr", "altT", "hdgT", "spdT", "vs"]
private let LSK = ["auto", "nav", "bcn", "stb", "lnd", "txi", "tof", "logo"]

private func stNum(_ k: String) -> Double? {
    switch k {
    case "fuel": return st.fuel; case "fp": return st.fp; case "sp": return st.sp; case "trim": return st.trim; case "thr": return st.thr
    case "flap": return st.flap; case "spl": return st.spl; case "rev": return st.rev; case "gt": return st.gt; case "brake": return st.brake
    case "gT": return st.gT; case "pax": return st.pax; case "bd": return st.bd; case "bn": return st.bn; case "tgt": return Double(st.tgt)
    case "dep": return st.dep.map { Double($0) }; case "ias": return st.ias; case "gl": return st.gl; case "sink": return st.sink
    default: return nil
    }
}
private func stSetNum(_ k: String, _ v: Double) {
    switch k {
    case "fuel": st.fuel = v; case "fp": st.fp = v; case "sp": st.sp = v; case "trim": st.trim = v; case "thr": st.thr = v
    case "flap": st.flap = v; case "spl": st.spl = v; case "rev": st.rev = v; case "gt": st.gt = v; case "brake": st.brake = v
    case "gT": st.gT = v; case "pax": st.pax = v; case "bd": st.bd = v; case "bn": st.bn = v; case "tgt": st.tgt = Int(v)
    case "dep": st.dep = Int(v); case "ias": st.ias = v; case "gl": st.gl = v; case "sink": st.sink = v
    default: break
    }
}
private func stFlag(_ k: String) -> Bool {
    switch k {
    case "air": return st.air; case "dead": return st.dead; case "ej": return st.ej; case "tail": return st.tail != 0
    case "fsys": return st.fsys; case "hasTO": return st.hasTO != 0; case "stall": return st.stall; default: return false
    }
}
private func stSetFlag(_ k: String, _ v: Bool) {
    switch k {
    case "air": st.air = v; case "dead": st.dead = v; case "ej": st.ej = v; case "tail": st.tail = v ? 1 : 0
    case "fsys": st.fsys = v; case "hasTO": st.hasTO = v ? 1 : 0; case "stall": st.stall = v; default: break
    }
}
private func stArr(_ k: String) -> [Double] {
    switch k {
    case "n1": return st.n1; case "fire": return st.fire; case "cut": return st.cut; case "edead": return st.edead
    case "wing": return st.wing; case "td": return st.td; case "bot": return st.bot; default: return []
    }
}
private func stSetArr(_ k: String, _ i: Int, _ v: Double) {
    switch k {
    case "n1": st.n1[i] = v; case "fire": st.fire[i] = v; case "cut": st.cut[i] = v; case "edead": st.edead[i] = v
    case "wing": st.wing[i] = v; case "td": st.td[i] = v; case "bot": st.bot[i] = v; default: break
    }
}
private func apGet(_ k: String) -> Double {
    switch k { case "on": return ap.on; case "appr": return ap.appr; case "altT": return ap.altT; case "hdgT": return ap.hdgT; case "spdT": return ap.spdT; case "vs": return ap.vs; default: return 0 }
}
private func apSet(_ k: String, _ v: Double) {
    switch k { case "on": ap.on = v; case "appr": ap.appr = v; case "altT": ap.altT = v; case "hdgT": ap.hdgT = v; case "spdT": ap.spdT = v; case "vs": ap.vs = v; default: break }
}

private func fin(_ x: Double) -> Bool { return x.isFinite }
private func fin(_ x: Any?) -> Double? { if let n = x as? NSNumber, !(x is Bool) { let d = n.doubleValue; return d.isFinite ? d : nil }; return nil }
private func r3(_ x: Double) -> Double { return jsRound(x * 1000) / 1000 }
private func numArr(_ a: Any?, _ n: Int) -> [Double]? {
    guard let arr = a as? [Any], arr.count >= n else { return nil }
    var out: [Double] = []
    for x in arr { guard let d = fin(x) else { return nil }; out.append(d) }
    return out
}

enum NETMIR {
    static var dT = 0.0
    static let qa = Quaternion(), qb = Quaternion()

    /* ---------- 방장: 스냅샷 ---------- */
    static func snap() -> [String: Any] {
        let p = P.position, q = P.quaternion, v = st.v
        var s: [String: Any] = [:]
        for k in NUMK { if let x = stNum(k), fin(x) { s[k] = r3(x) } }
        for k in FLGK { s[k] = stFlag(k) ? 1 : 0 }
        for k in ARRK { s[k] = stArr(k).map { fin($0) ? r3($0) : 0 } }
        if let g = st.gate { s["gi"] = GS.firstIndex { $0 === g } ?? -1 } else { s["gi"] = -1 }
        var a: [String: Any] = [:]
        for k in APKK { let x = apGet(k); if fin(x) { a[k] = x != 0 ? x : 0 } }
        var o: [String: Any] = ["p": [r3(p.x), r3(p.y), r3(p.z)], "q": [r3(q.x), r3(q.y), r3(q.z), r3(q.w)], "v": [r3(v.x), r3(v.y), r3(v.z)], "s": s, "a": a, "c": [r3(ctl.p), r3(ctl.r), r3(ctl.y)]]
        var ls: [String: Any] = [:]; for k in LSK { ls[k] = LSW[k] }; o["ls"] = ls
        WNET.G.sent += 1
        if WNET.G.sent % 15 == 1 { o["sk"] = [SKT.real != 0 ? 1 : 0, r3(SKT.h)] }
        return o
    }
    static func sendHello() {
        if inMenu != 0 || st == nil || P == nil { return }
        let G = WNET.G
        for id in WNET.openIds() {
            if G.hs.contains(id) { continue }; G.hs.insert(id)
            let cfg: [String: Any] = G.keepCfg ?? ["dep": CFG.dep, "dst": CFG.dst, "free": CFG.free ? 1 : 0, "gate": Int(CFG.gate), "dgate": Int(CFG.dgate), "ring": CFG.ring]
            WNET.sendR("hello", ["v": 1, "seed": SEED, "size": MAPKEY, "aci": ACI, "cfg": cfg, "air": st.air ? 1 : 0] as [String: Any], id)
        }
    }

    /* ---------- 참가자: 받기 ---------- */
    static func applyState(_ o: [String: Any]) {
        let s = (o["s"] as? [String: Any]) ?? [:]
        for k in NUMK { if let x = fin(s[k]), !(k == "thr" && (WNET.HO?.me ?? false)) { stSetNum(k, x) } }
        for k in FLGK { if let v = s[k] { stSetFlag(k, (v as? NSNumber)?.doubleValue != 0 && !(v is NSNull)) } }
        for k in ARRK {
            if let a = s[k] as? [Any] {
                let cur = stArr(k)
                var i = 0
                while i < cur.count && i < a.count { if let x = fin(a[i]) { stSetArr(k, i, x) }; i += 1 }
            }
        }
        if let gi = s["gi"] as? NSNumber { let i = gi.intValue; st.gate = (i >= 0 && i < GS.count) ? GS[i] : nil }
        if let a = o["a"] as? [String: Any] { for k in APKK { if let v = a[k] as? NSNumber { apSet(k, v.doubleValue) } } }
        if let c = o["c"] as? [Any], c.count >= 3 { ctl.p = fin(c[0]) ?? 0; ctl.r = fin(c[1]) ?? 0; ctl.y = fin(c[2]) ?? 0 }
        if let ls = o["ls"] as? [String: Any] { for k in LSK { if let v = ls[k] as? NSNumber { LSW[k] = v.doubleValue } } }
        if let sk = o["sk"] as? [Any], sk.count >= 2 { SKT.real = (fin(sk[0]) ?? 0) != 0 ? 1 : 0; if SKT.real == 0 { skyTime(fin(sk[1]) ?? 0) } }
    }
    static func guestStep(_ dt: Double) {
        let b = WNET.G.buf; if b.isEmpty || P == nil || st == nil { return }
        let now = performanceNow() - WNET.G.delay
        var a: GBuf? = nil, n: GBuf? = nil
        var i = b.count - 1
        while i >= 0 { if b[i].rt <= now { a = b[i]; n = i + 1 < b.count ? b[i + 1] : nil; break }; i -= 1 }
        if a == nil { a = b[0]; n = nil }
        let A = a!
        var px: Double, py: Double, pz: Double, vx: Double, vy: Double, vz: Double
        if let N = n {
            let f = Swift.max(0, Swift.min(1, (now - A.rt) / Swift.max(1, N.rt - A.rt)))
            px = A.p[0] + (N.p[0] - A.p[0]) * f; py = A.p[1] + (N.p[1] - A.p[1]) * f; pz = A.p[2] + (N.p[2] - A.p[2]) * f
            vx = A.v[0] + (N.v[0] - A.v[0]) * f; vy = A.v[1] + (N.v[1] - A.v[1]) * f; vz = A.v[2] + (N.v[2] - A.v[2]) * f
            qa.set(A.q[0], A.q[1], A.q[2], A.q[3]); qb.set(N.q[0], N.q[1], N.q[2], N.q[3]); qa.slerp(qb, f)
        } else {
            let d = Swift.min(0.25, Swift.max(0, (now - A.rt) / 1000))
            px = A.p[0] + A.v[0] * d; py = A.p[1] + A.v[1] * d; pz = A.p[2] + A.v[2] * d; vx = A.v[0]; vy = A.v[1]; vz = A.v[2]
            qa.set(A.q[0], A.q[1], A.q[2], A.q[3])
        }
        P.position.set(px, py, pz); P.quaternion.copy(qa).normalize(); st.v.set(vx, vy, vz)
    }
    /* ---------- 참가자: 시작 ---------- */
    static func startGuest(_ h: [String: Any]) {
        let c = (h["cfg"] as? [String: Any]) ?? [:], air = (h["air"] as? NSNumber)?.doubleValue != 0 && h["air"] != nil ? "air" : "rwy"
        func set(_ id: String, _ v: Any?) {
            guard let e = document.getElementById(id), let v = v, !(v is NSNull) else { return }
            if let n = v as? NSNumber { e.value = jsNumberString(n.doubleValue) } else { e.value = String(describing: v) }
        }
        set("mFree", c["dep"]); set("mDep", c["dep"]); set("mSt", air); set("pSt", air); set("mG", c["gate"]); set("pG", c["gate"]); set("pG2", c["dgate"]); set("mDst", c["dst"]); set("mRing", c["ring"])
        if inMenu != 0 {
            let fr = (c["free"] as? NSNumber)?.doubleValue ?? 0
            loadStart(fr != 0)
        }
        setTimeout({
            if let cv = CABV, !cv.on { if let b = document.getElementById("tbcab") { b.click() } }
        }, 4500)
    }
    static func isG() -> Bool { return WNET.mode == "guest" && WNET.G.on }
    static func deny() {
        let n = performanceNow()
        if n - dT > 2000 { dT = n; toast("승객은 조종할 수 없어요 (방장이 조종 중)", "w") }
    }
}

func ext81_initNetMirror() {
    if !WNET.ok { return }
    let G = WNET.G
    /* 방장: 스냅샷 주기 */
    setInterval({
        if WNET.mode != "host" || !WNET.open() { return }
        if inMenu != 0 { G.hs.removeAll(); G.keepCfg = nil; return }
        NETMIR.sendHello(); if inMenu != 0 || st == nil { return }
        WNET.sendF("S", NETMIR.snap())
    }, 66)
    WNET.on("open") { a, _ in
        guard let id = a as? Int else { return }
        if WNET.mode == "host" { G.hs.remove(id) } else { G.sent = 0; G.buf.removeAll(); G.last = nil }
    }
    WNET.on("close") { a, _ in
        if let o = a as? [String: Any], WNET.mode == "host", let id = o["id"] as? Int { G.hs.remove(id) }
    }
    /* 참가자: 받기 */
    WNET.on("m:hello") { a, _ in
        if WNET.mode != "guest" { return }
        guard let h = a as? [String: Any], (h["v"] as? NSNumber)?.intValue == 1 else { return }
        let hs = (h["seed"] as? NSNumber)?.doubleValue, hz = h["size"] as? String, ha = (h["aci"] as? NSNumber)?.intValue
        if hs != SEED || hz != MAPKEY || ha != ACI {
            WNET.error = "방장과 맵이나 기종이 달라요. 방장과 같은 설정으로 다시 열어 주세요."; WNET.close(); return
        }
        let fly = inMenu == 0 && G.hello != nil && (G.hello!["seed"] as? NSNumber)?.doubleValue == hs
        let same = fly && jsonStringify(G.hello!["cfg"] ?? NSNull()) == jsonStringify(h["cfg"] ?? NSNull())
        G.hello = h; G.on = true
        if !fly { NETMIR.startGuest(h) }
        else if same { if !(NETM?.quiet() ?? false) { toast("다시 연결됐어요", "") } }
        else {
            toast("방장이 새 비행을 시작했어요 — 같은 설정으로 이어 갑니다", ""); menuOpen()
            setTimeout({ NETMIR.startGuest(h) }, 400)
        }
    }
    WNET.on("m:S") { a, _ in
        if WNET.mode != "guest" { return }
        guard let o = a as? [String: Any], let p = numArr(o["p"], 3), let q = numArr(o["q"], 4), let v = numArr(o["v"], 3) else { return }
        G.buf.append(GBuf(rt: performanceNow(), p: p, q: q, v: v)); if G.buf.count > 40 { G.buf.removeFirst(G.buf.count - 40) }; G.last = o
        if st != nil && G.on && inMenu == 0 { NETMIR.applyState(o) }
    }
    WNET.on("close") { _, _ in
        if WNET.mode == "guest" && G.on {
            G.on = false; if NETM?.canFail() ?? false { return }
            toast("연결이 끊겼어요 — 다시 연결하거나 이 기기에서 계속 비행해요", "w")
        }
    }
    WNET.on("state") { s, _ in if (s as? String) == "idle" { G.on = false; G.hs.removeAll() } }
    /* 참가자 쪽에서 건너뛰는 것 */
    let s0 = step
    step = { dt in if NETMIR.isG() { NETMIR.guestStep(dt) } else { s0(dt) } }
    let m0 = misHook; misHook = { dt in if NETMIR.isG() { return }; m0(dt) }
    let g0 = gateTickHook; gateTickHook = { dt in if NETMIR.isG() { return }; g0(dt) }
    let sv0 = svcOpsHook; svcOpsHook = { dt in if NETMIR.isG() { return }; sv0(dt) }
    let f0 = fuelOpsHook; fuelOpsHook = { dt in if NETMIR.isG() { return }; f0(dt) }
    func deny0(_ f: @escaping () -> Void) -> () -> Void { return { if NETMIR.isG() { NETMIR.deny(); return }; f() } }
    func deny1<T>(_ f: @escaping (T) -> Void) -> (T) -> Void { return { x in if NETMIR.isG() { NETMIR.deny(); return }; f(x) } }
    func deny2<T, U>(_ f: @escaping (T, U) -> Void) -> (T, U) -> Void { return { x, y in if NETMIR.isG() { NETMIR.deny(); return }; f(x, y) } }
    gearHook = deny0(gearHook); flapHook = deny0(flapHook); splHook = deny0(splHook); apTHook = deny0(apTHook)
    apOffHook = deny1(apOffHook); apAdjHook = deny2(apAdjHook); apToHook = deny0(apToHook); engTHook = deny1(engTHook); engSetHook = deny2(engSetHook)
    fuelTHook = deny0(fuelTHook); asstHook = deny0(asstHook); pbReqHook = deny0(pbReqHook); handleHook = deny1(handleHook); bottleHook = deny1(bottleHook)
    fireHook = deny1(fireHook); killEngHook = deny1(killEngHook); killWingHook = deny1(killWingHook); killTailHook = deny0(killTailHook)
    ffTHook = deny0(ffTHook); slowTHook = deny0(slowTHook); goAroundHook = deny1(goAroundHook)
}
