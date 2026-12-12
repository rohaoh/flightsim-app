// ext/82-net-atc.js 변환
/* ===== 함께 비행(P2P) 2.7/3: ATC 상태 동기화 =====
 방장의 관제(켜짐 여부·관제소·주파수·상태·허가·복창 대기·이관)와 교신 기록을 참가자에게 그대로 보여 준다.
 - 방장: ATCData.push(교신 한 줄)를 가로채 보내고, 상태는 1초마다 바뀐 때만 보낸다. 연결 직후에는 최근 기록 40줄을 먼저 보낸다.
 - 참가자: 자기 쪽 관제 엔진(tick·자동 관제·요청·켜기/끄기)은 멈추고 받은 내용만 반영한다. 관제사 교신은 음성으로도 읽어 준다.
   연결이 끊기면 이 기기에서 관제를 다시 시작한다(상태 재동기화).
 `?nonet` 로 끈다. */
import Foundation

private func nnum(_ a: Any?) -> Double? { return (a as? NSNumber).map { $0.doubleValue } }
func routeJ(_ r: Route?) -> Any {
    guard let r = r else { return NSNull() }
    var o: [String: Any] = ["ok": r.ok, "code": r.code, "message": r.message, "ap": r.ap, "el": r.el, "points": r.points, "cum": r.cum, "length": r.length,
        "via": r.via, "end": r.end, "endType": r.endType, "kind": r.kind, "snapDist": r.snapDist]
    o["edges"] = r.edges.map { ["id": $0.id, "from": $0.from, "to": $0.to, "name": $0.name ?? NSNull()] as [String: Any] }
    o["turns"] = r.turns.map { ["s": $0.s, "x": $0.x, "z": $0.z, "node": $0.node, "dir": $0.dir, "ang": $0.ang, "onto": $0.onto ?? NSNull(), "out": $0.out ?? NSNull()] as [String: Any] }
    o["holds"] = r.holds.map { ["s": $0.s, "x": $0.x, "z": $0.z, "runway": $0.runway ?? NSNull(), "node": $0.node] as [String: Any] }
    o["crossings"] = r.crossings.map { ["runway": $0.runway, "sIn": $0.sIn, "sOut": $0.sOut] as [String: Any] }
    if let x = r.runway { o["runway"] = x }; if let x = r.gate { o["gate"] = x }; if let x = r.validated { o["validated"] = x }
    if let e = r.entry { o["entry"] = ["hold": e.hold, "conn": e.conn, "tora": e.tora, "z": e.z] as [String: Any] }
    return o
}
func routeFrom(_ a: Any?) -> Route? {
    guard let o = a as? [String: Any] else { return nil }
    let r = Route()
    r.ok = (o["ok"] as? Bool) ?? false; r.code = (o["code"] as? String) ?? ""; r.message = (o["message"] as? String) ?? ""
    r.ap = Int(nnum(o["ap"]) ?? 0); r.el = nnum(o["el"]) ?? 0
    r.points = (o["points"] as? [[Double]]) ?? []; r.cum = (o["cum"] as? [Double]) ?? []; r.length = nnum(o["length"]) ?? 0
    r.via = (o["via"] as? [String]) ?? []; r.end = (o["end"] as? String) ?? ""; r.endType = (o["endType"] as? String) ?? ""
    r.kind = (o["kind"] as? String) ?? ""; r.snapDist = nnum(o["snapDist"]) ?? 0
    r.runway = o["runway"] as? String; r.gate = o["gate"] as? String; r.validated = o["validated"] as? String
    for e in (o["edges"] as? [[String: Any]]) ?? [] { r.edges.append(RouteEdge(id: (e["id"] as? String) ?? "", from: (e["from"] as? String) ?? "", to: (e["to"] as? String) ?? "", name: e["name"] as? String)) }
    for t in (o["turns"] as? [[String: Any]]) ?? [] {
        let tr = TurnRec(nnum(t["s"]) ?? 0, nnum(t["x"]) ?? 0, nnum(t["z"]) ?? 0, (t["node"] as? String) ?? "", (t["dir"] as? String) ?? "", nnum(t["ang"]) ?? 0, t["onto"] as? String)
        tr.out = t["out"] as? [Double]; r.turns.append(tr)
    }
    for h in (o["holds"] as? [[String: Any]]) ?? [] { r.holds.append(HoldRec(s: nnum(h["s"]) ?? 0, x: nnum(h["x"]) ?? 0, z: nnum(h["z"]) ?? 0, runway: h["runway"] as? String, node: (h["node"] as? String) ?? "")) }
    for c in (o["crossings"] as? [[String: Any]]) ?? [] { r.crossings.append(RouteCross(runway: (c["runway"] as? String) ?? "", sIn: nnum(c["sIn"]) ?? 0, sOut: nnum(c["sOut"]) ?? 0)) }
    if let e = o["entry"] as? [String: Any] { r.entry = EntryRec(hold: (e["hold"] as? String) ?? "", conn: (e["conn"] as? String) ?? "", tora: nnum(e["tora"]) ?? 0, z: nnum(e["z"]) ?? 0) }
    return r
}
private func clearJ(_ c: ATCClear?) -> Any {
    guard let c = c else { return NSNull() }
    var o: [String: Any] = ["type": c.type, "text": c.text]
    if let x = c.runway { o["runway"] = x }; if let x = c.gate { o["gate"] = x }; if let x = c.alt { o["alt"] = x }; if let x = c.t { o["t"] = x }
    if c.route != nil { o["route"] = routeJ(c.route) }
    return o
}
private func clearFrom(_ a: Any?) -> ATCClear? {
    guard let o = a as? [String: Any] else { return nil }
    let c = ATCClear((o["type"] as? String) ?? "", (o["text"] as? String) ?? "")
    c.runway = o["runway"] as? String; c.gate = o["gate"] as? String; c.alt = nnum(o["alt"]); c.t = nnum(o["t"]); c.route = routeFrom(o["route"])
    return c
}
private func pendJ(_ p: ATCPending?) -> Any {
    guard let p = p else { return NSNull() }
    var o: [String: Any] = ["type": p.type, "text": p.text, "rb": p.rb, "station": p.station, "t": p.t, "auto": p.auto]
    if let x = p.next { o["next"] = x }; if let x = p.gate { o["gate"] = x }; if let x = p.runway { o["runway"] = x }; if let x = p.alt { o["alt"] = x }
    if let x = p.to { o["to"] = x }; if let x = p.ap { o["ap"] = x }; if let x = p.freq { o["freq"] = x }; if let x = p.hdg { o["hdg"] = x }
    if p.route != nil { o["route"] = routeJ(p.route) }
    return o
}
private func pendFrom(_ a: Any?) -> ATCPending? {
    guard let o = a as? [String: Any] else { return nil }
    let p = ATCPending((o["type"] as? String) ?? "")
    p.next = o["next"] as? String; p.gate = o["gate"] as? String; p.runway = o["runway"] as? String; p.text = (o["text"] as? String) ?? ""; p.rb = (o["rb"] as? String) ?? ""
    p.alt = nnum(o["alt"]); p.to = o["to"] as? String; p.ap = nnum(o["ap"]).map { Int($0) }; p.freq = nnum(o["freq"]); p.station = (o["station"] as? String) ?? ""
    p.t = nnum(o["t"]) ?? 0; p.route = routeFrom(o["route"]); p.hdg = nnum(o["hdg"]); p.auto = (o["auto"] as? Bool) ?? false
    return p
}

private var natRemote = false, natLastS = "", natDeny = 0.0
private func natIsG() -> Bool { return WNET.mode == "guest" && WNET.G.on }
private func natIsH() -> Bool { return WNET.mode == "host" && WNET.open() }
private func natWarn() {
    let n = performanceNow()
    if n - natDeny > 2000 { natDeny = n; toast("관제는 방장이 조종사예요 — 교신은 방장 쪽에서 해요", "w") }
}
private func natSpeakPri(_ t: String) -> Int {
    return rxT("negative|hold position|unable|incursion|stop", t, ci: true) ? 3 : rxT("cleared|taxi to|contact|climb|heading|hold short", t, ci: true) ? 2 : 1
}

func ext82a_initNetAtc() {
    if !WNET.ok { return }
    let T = ATCData, A = ATCManager
    /* ---- 방장: 교신 기록 보내기 ---- */
    let _push = T.pushHook
    T.pushHook = { from, text, stn in
        if natIsG() && !natRemote { return ATCLogE(dateNow(), from, stn ?? T.station, 0, "") }
        let e = _push(from, text, stn)
        if natIsH() { WNET.sendR("Al", ["f": from, "x": String(text.prefix(400)), "s": e.stn] as [String: Any]) }
        return e
    }
    /* ---- 방장: 상태 보내기 ---- */
    func snapA() -> [String: Any] {
        var o: [String: Any] = ["on": T.on, "station": T.station, "airport": T.airport, "state": T.state, "busy": T.busy]
        o["expected"] = T.expected ?? NSNull()
        o["clearance"] = clearJ(T.clearance); o["pending"] = pendJ(T.pending)
        o["handoff"] = T.handoff != nil ? ["to": T.handoff!.to] as [String: Any] : NSNull()
        return o
    }
    setInterval({
        if !natIsH() { return }
        let o = snapA(), j = jsonStringify(o)
        if j != natLastS { natLastS = j; WNET.sendR("As", o) }
    }, 1000)
    WNET.on("open") { a, _ in
        natLastS = ""; if WNET.mode != "host" { return }
        guard let id = a as? Int else { return }
        let arr: [[String: Any]] = T.log.suffix(40).map { ["f": $0.from, "x": String($0.text.prefix(400)), "s": $0.stn] }
        WNET.sendR("Ah", arr, id)
    }
    /* ---- 참가자: 받기 ---- */
    func add(_ m: [String: Any], _ speak: Bool) {
        guard let x = m["x"] as? String, let f = m["f"] as? String else { return }
        natRemote = true
        let e = _push(f, x, m["s"] as? String)
        if speak && f == "ATC" { ATCComm.speech.enqueue(x, e.stn == "" ? (m["s"] as? String ?? "") : (m["s"] as? String ?? e.stn), natSpeakPri(x)) }
        natRemote = false
        A.emit("msg", [:])
    }
    WNET.on("m:Al") { a, _ in if natIsG(), let m = a as? [String: Any] { add(m, true) } }
    WNET.on("m:Ah") { a, _ in
        guard natIsG(), let arr = a as? [Any] else { return }
        natRemote = true
        for x in arr { if let m = x as? [String: Any], let t = m["x"] as? String { _ = _push((m["f"] as? String) ?? "", t, m["s"] as? String) } }
        natRemote = false
        A.emit("msg", [:])
    }
    WNET.on("m:As") { a, _ in
        guard natIsG(), let o = a as? [String: Any] else { return }
        let was = T.on, ps = T.state
        if let v = o["on"] as? Bool { T.on = v }
        if let v = o["station"] as? String { T.station = v }
        if let v = nnum(o["airport"]) { T.airport = Int(v) }
        if let v = o["state"] as? String { T.state = v }
        if let v = o["busy"] as? Bool { T.busy = v }
        if o["expected"] != nil { T.expected = o["expected"] as? String }
        T.clearance = clearFrom(o["clearance"]); T.pending = pendFrom(o["pending"])
        if let h = o["handoff"] as? [String: Any], let to = h["to"] as? String { T.handoff = ATCHandoff(to: to) } else { T.handoff = nil }
        if was != T.on { A.emit("power", ["on": T.on]) }
        if ps != T.state { A.emit("state", ["state": T.state, "why": "net"]) }
        A.emit("msg", [:])
    }
    /* ---- 참가자: 자기 관제 엔진 멈춤 ---- */
    let tk = A.tick
    A.tick = {
        if !natIsG() { tk(); return }
        A._st = st
        let o = ATCAC.okHook; ATCAC.okHook = { false }
        tk()
        ATCAC.okHook = o
    }
    let r0 = A.request
    A.request = { t, o in if natIsG() { natWarn(); return ATCCheck(ok: false, reason: "guest") }; return r0(t, o) }
    let s0 = A.setOn
    A.setOn = { v in if natIsG() { natWarn(); return }; s0(v) }
    let cs0 = ATCComm.send
    ATCComm.send = { t in if natIsG() { natWarn(); return SendRes(ok: false) }; return cs0(t) }
    var au: Bool? = nil
    setInterval({
        if natIsG() { if au == nil { au = ATCAuto.enabled; ATCAuto.enabled = false } }
        else if let v = au { ATCAuto.enabled = v; au = nil }
    }, 500)
    /* ---- 연결이 끊기면 이 기기에서 관제 재개 ---- */
    WNET.on("close") { _, _ in
        if WNET.mode == "guest" { setTimeout({ A.sync(true) }, 300) }
    }
}
