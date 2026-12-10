// ext/80-net-link.js 변환: 함께 비행(P2P) 1/3 연결 계층
/* ===== 함께 비행(P2P) 1/3: 연결 계층 (방장 허브 · 다중 참가자 + 음성 대화) =====
 서버 없이 기기끼리 직접 연결한다. 원본은 WebRTC DataChannel, 네이티브는 Network.framework TCP(Platform/NetTransport.swift).
 같은 공유기(LAN)에서는 외부 서버 없이도 연결된다.
 구조: 방장이 허브. 참가자마다 방장과 따로 연결한다(최대 NET.max 명). 참가자끼리는 직접 잇지 않고 방장이 중계한다.
 연결 순서(참가자 한 명당): 방장 NET.addPeer() → 연결 코드 → 참가자 NET.joinRoom(code) → 응답 코드 → 방장 NET.acceptAnswer(code).
  (NET.createRoom(meta) 는 방을 만들고 첫 참가자 코드를 돌려준다.) 코드는 연결에 꼭 필요한 값만 담은 짧은 문자열(FS2o./FS2a.).
 - 재연결: 끊긴 참가자 자리를 NET.reoffer(id) 로 다시 열고 새 코드를 주고받는다(같은 방 토큰이면 참가자는 비행을 이어 간다).
 - 빠른 채널(순서·재전송 없음): 상태 스냅샷 / 신뢰 채널: hello·이벤트·채팅. 받은 메시지는 JSON 으로만 받고 64KB 를 넘으면 버린다.
 - 보내기: 방장 sendR/sendF(t,d,to?) = 모든 참가자(또는 to 한 명), 참가자는 방장에게. NET.RELAY 에 든 종류는 방장이 다른 참가자에게 전달한다(보낸 사람 id 를 같이).
 - 받기: NET.on('m:종류',(데이터,보낸이id)).
 - 음성: 방장이 믹서. 참가자 목소리와 방장 마이크를 섞어 각 참가자에게 (그 사람 목소리는 빼고) 보낸다. 마이크는 켤 때만 열린다(재협상 없음).
 - 연결이 안 될 때: 후보 주소를 비교해 원인을 짐작해 알려 준다(NET.diag). 인터넷 경유(STUN)는 NET.setStun(true).
 `?nonet` 로 끈다. */
// 주의: 원본 window.NET(P2P)은 코어의 전역 const NET(택시 망, ATC/AtcTaxi.swift 의 NET)과 이름이 같다.
// 코어의 NET 은 그대로 NET, P2P 쪽은 WNET(window.NET) 으로 둔다.
import Foundation

struct NetErr: Error { var message: String; init(_ m: String) { message = m } }

/// 참가자 자리(원본 mkPeer 의 p 객체)
final class NPeer {
    var id: Int, mesh: Bool
    var conn: NetConn? = nil, listener: NetListener? = nil
    var open = false, state = "offer", lc: [NetCand] = [], rc: [NetCand] = [], code = "", dead = false
    var wd: TimerID? = nil
    var diag = "", why: String? = nil
    init(id: Int, mesh: Bool) { self.id = id; self.mesh = mesh }
}

/// JS Map 처럼 넣은 순서를 지키는 자리 목록 (WNET.peers / WNET.mesh)
final class PeerMap {
    private(set) var keys: [Int] = []
    private var d: [Int: NPeer] = [:]
    subscript(_ id: Int) -> NPeer? { return d[id] }
    func get(_ id: Int) -> NPeer? { return d[id] }
    func has(_ id: Int) -> Bool { return d[id] != nil }
    func set(_ id: Int, _ p: NPeer) { if d[id] == nil { keys.append(id) }; d[id] = p }
    func delete(_ id: Int) { if d[id] != nil { d[id] = nil; keys.removeAll { $0 == id } } }
    func clear() { keys = []; d = [:] }
    var values: [NPeer] { return keys.compactMap { d[$0] } }
    var count: Int { return keys.count }
    var size: Int { return keys.count }
}

typealias NetH = (Any?, Any?) -> Void

/// window.NET (P2P)
final class WNETT {
    var ok = false
    var mode: String? = nil, state = "idle"
    let peers = PeerMap(), mesh = PeerMap()
    var id = 0, room = ""
    var meta: [String: Any]? = nil
    var h: [String: [NetH]] = [:]
    var max = 7, vol = 1.0
    var mic = false, micState = "off"
    var t0 = 0.0
    var diag: (id: Int, text: String)? = nil
    var RELAY: Set<String> = ["V", "W", "Ch", "Sg"]
    var speaking = Set<Int>()
    var rtt: [Int: Int] = [:]
    var _u = false
    /// 81-net-mirror: NET.G (참가자 상태 거울)
    let G = NetGT()
    /// NET.error (81-net-mirror 가 설정, 83-net-room 이 표시)
    var error: String? = nil
    /// NET.HO (85-net-ctl)
    var HO: NetHOT? = nil

    func emitHO() { emit("peers") }
    func on(_ n: String, _ f: @escaping NetH) { h[n, default: []].append(f) }
    func emit(_ n: String, _ a: Any? = nil, _ b: Any? = nil) { for f in h[n] ?? [] { f(a, b) } }
}
let WNET = WNETT()

// ---------- 코드 만들기/읽기 ----------
private func nb64(_ u: Data) -> String {
    return u.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
}
private func nunb64(_ t0: String) -> Data? {
    var t = t0.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    while t.count % 4 != 0 { t += "=" }
    return Data(base64Encoded: t)
}
private func nrid() -> String { var u = Data(); for _ in 0..<6 { let q: Double = random(); u.append(UInt8(Swift.min(255, floor(q * 256)))) }; return nb64(u) }
private func nint(_ a: Any?) -> Int { if let n = a as? NSNumber { return n.intValue }; if let i = a as? Int { return i }; if let d = a as? Double { return Int(d) }; return 0 }

private func priv(_ a: String) -> Bool {
    return rxT("^(10\\.|192\\.168\\.|169\\.254\\.)", a) || rxT("^172\\.(1[6-9]|2\\d|3[01])\\.", a) || rxT("^100\\.(6[4-9]|[7-9]\\d|1[01]\\d|12[0-7])\\.", a)
}
private func v4(_ a: String) -> Bool { return rxT("^\\d+\\.\\d+\\.\\d+\\.\\d+$", a) }
private func net24(_ a: String) -> String { return a.split(separator: ".", omittingEmptySubsequences: false).prefix(3).joined(separator: ".") }

/// 후보 목록 -> pack 이 쓰는 모양
private func localCands(_ port: Int) -> [NetCand] {
    var c: [NetCand] = []
    for (i, ip) in netLocalIPv4().enumerated() { c.append([2130706431 - i * 256, ip, port, 0]) }
    return c
}
private func netPack(_ token: String, _ port: Int, _ cands: [NetCand], _ m: [String: Any]?, _ i: Int?, _ r: String?) throws -> [String: Any] {
    if cands.isEmpty { throw NetErr("이 네트워크에서 연결 주소를 찾지 못했어요 (VPN·방화벽·브라우저의 로컬 네트워크 권한을 확인하세요)") }
    var o: [String: Any] = ["u": token, "p": String(port), "f": nb64(Data([1])), "s": 1, "c": cands]
    if let m = m { o["m"] = m }
    if let i = i { o["i"] = i }
    if let r = r, !r.isEmpty { o["r"] = r }
    return o
}
private func netUnpackCands(_ o: [String: Any]) throws -> [(String, Int)] {
    guard let u = o["u"] as? String, !u.isEmpty, let p = o["p"], o["f"] != nil, let c = o["c"] as? [Any] else { throw NetErr("코드 내용이 올바르지 않아요") }
    _ = p
    var out: [(String, Int)] = []
    for x in c {
        guard let a = x as? [Any], a.count >= 3 else { continue }
        let ip = String(describing: a[1]).replacingOccurrences(of: "[^\\w.:\\-]", with: "", options: .regularExpression)
        out.append((ip, nint(a[2])))
    }
    return out
}
private func enc2(_ k: String, _ o: [String: Any]) -> String { return "FS2" + k + "." + nb64(Data(jsonStringify(o).utf8)) }

struct NetDecoded { var t: String; var sdp: String; var m: [String: Any]; var i: Int?; var r: String; var c: [NetCand]; var o: [String: Any] }
private func netDecode(_ code0: String) throws -> NetDecoded {
    let code = code0.components(separatedBy: .whitespacesAndNewlines).joined()
    guard let m2 = rxExec("^FS2([oa])\\.([A-Za-z0-9_-]+)$", code) else {
        if rxT("^FS1([zr])\\.([A-Za-z0-9_-]+)$", code) { throw NetErr("이 형식의 코드는 지원하지 않아요(예전 웹 버전 코드)") }
        throw NetErr("코드 형식이 올바르지 않아요")
    }
    guard let m2s2 = m2[2], let raw = nunb64(m2s2), let o = jsonParse(String(data: raw, encoding: .utf8)) as? [String: Any] else { throw NetErr("코드 형식이 올바르지 않아요") }
    _ = try netUnpackCands(o)
        let c = (o["c"] as? [Any] ?? []).compactMap { $0 as? [Any] }
    return NetDecoded(t: m2[1] ?? "", sdp: jsonStringify(o), m: (o["m"] as? [String: Any]) ?? [:], i: o["i"] == nil ? nil : nint(o["i"]), r: (o["r"] as? String) ?? "", c: c, o: o)
}

// ---------- 음성 믹서 상태 ----------
private let VXmixer = VoiceMixer()
private var VXmixTimer: TimerID? = nil, VXspeakTimer: TimerID? = nil, VXstatTimer: TimerID? = nil
private var VXhostMic: [Data] = []
private var VXhold: [Int: Double] = [:]

enum NETK {
    static func setState(_ s: String) { if WNET.state != s { WNET.state = s; WNET.emit("state", s) } }

    static func mkPeer(_ id: Int, _ mesh: Bool) -> NPeer {
        let M = mesh ? WNET.mesh : WNET.peers
        if let old = M.get(id) { killPeer(old, true) }
        let p = NPeer(id: id, mesh: mesh); M.set(id, p); return p
    }
    static func killPeer(_ p: NPeer, _ quiet: Bool = false) {
        p.dead = true; clearTimeout(p.wd)
        if let c = p.conn { c.onClose = nil; c.onOpen = nil; c.close() }
        p.listener?.close(); p.listener = nil; p.conn = nil
        VXmixer.drop(p.id)
        p.open = false
        if !quiet { hubMix() }
    }
    static func aggState() {
        var s = "idle"
        if WNET.mode == "host" {
            var any = false, w = false
            for p in WNET.peers.values { if p.state == "open" { any = true } else if p.state == "offer" || p.state == "wait" { w = true } }
            s = any ? "open" : w ? "wait" : WNET.peers.count > 0 ? "closed" : "idle"
        } else if WNET.mode == "guest" {
            if let p = WNET.peers.get(0) { s = p.state } else { s = "idle" }
        }
        setState(s)
    }
    static func lose(_ p: NPeer, _ why: String) {
        if p.mesh {
            if p.dead { return }
            killPeer(p); p.state = "closed"
            if WNET.mesh.get(p.id) === p { WNET.mesh.delete(p.id) }
            WNET.emit("mclose", ["id": p.id, "why": why] as [String: Any]); return
        }
        if p.dead && p.state == "closed" { return }
        let was = p.open || p.state == "wait"; killPeer(p); if !was { return }
        p.state = "closed"
        if why == "failed" || !p.open { p.diag = diagnose(p) }
        p.why = why; aggState()
        WNET.emit("close", ["id": p.id, "why": why, "diag": p.diag] as [String: Any]); WNET.emit("peers")
    }
    static func watch(_ p: NPeer, _ ms: Double) {
        clearTimeout(p.wd)
        p.wd = setTimeout({
            if !p.dead && !p.open && p.state == "wait" {
                p.diag = diagnose(p); WNET.diag = (id: p.id, text: p.diag); WNET.emit("diag", ["id": p.id, "text": p.diag] as [String: Any])
            }
        }, ms)
    }

    /* ---- 연결 실패 원인 짐작 ---- */
    static func useStun() -> Bool { return rxT("[?&]stun", Query.search) || LS.get("fs_stun") == "1" }
    static func setStun(_ v: Bool) { LS.set("fs_stun", v ? "1" : "0") }
    static func diagnose(_ p: NPeer) -> String {
        let L = p.lc.map { String(describing: $0[1]) }, R = p.rc.map { String(describing: $0[1]) }
        func ml(_ a: String) -> Bool { return rxT("\\.local$", a) }
        var out: [String] = []
        if L.isEmpty || R.isEmpty { return "상대 기기의 연결 주소를 알 수 없어요. 코드를 다시 만들어 주고받아 보세요." }
        let lv = L.filter(v4), rv = R.filter(v4)
        if !lv.isEmpty && !rv.isEmpty {
            let same = lv.contains { a in rv.contains { b in net24(a) == net24(b) } }
            if !same && lv.allSatisfy(priv) && rv.allSatisfy(priv) { out.append("두 기기가 서로 다른 네트워크에 있는 것 같아요 (내 주소 " + lv[0] + " / 상대 " + rv[0] + "). 같은 와이파이에 연결해 주세요. 한쪽이 LTE·5G(셀룰러)면 같은 망이 아니라 연결할 수 없어요.") }
            else if !same { out.append("두 기기의 공인/사설 주소가 달라요. 같은 와이파이에 있는지 확인하세요. 서로 다른 망이면 아래 '인터넷 경유'를 켜고 코드를 다시 만들어 보세요.") }
            else { out.append("같은 와이파이인데도 연결이 안 돼요. 공용·게스트 와이파이의 '기기 간 통신 차단(AP 격리)'이 켜져 있을 수 있어요. 집 공유기의 일반 와이파이나 휴대폰 핫스팟으로 해 보세요.") }
        } else if L.contains(where: ml) || R.contains(where: ml) { out.append("기기 주소가 숨겨져(mDNS) 있어서 같은 네트워크인지 확인할 수 없어요. 같은 와이파이인지 확인하고, 공용 와이파이의 기기 간 통신 차단이 꺼져 있는지 보세요.") }
        else { out.append("연결 경로를 찾지 못했어요. 같은 와이파이인지, VPN이 꺼져 있는지 확인하세요.") }
        if !useStun() { out.append("인터넷 경유(STUN)를 켜면 다른 망끼리도 연결될 때가 있어요(일부 공유기에선 안 돼요). 켠 뒤 코드를 다시 만들어 주세요.") }
        return out.joined(separator: " ")
    }

    /* ---- 연결 연결선 ---- */
    static func wire(_ p: NPeer, _ c: NetConn) {
        p.conn = c
        c.onClose = { if p.open { lose(p, "channel") } else if !p.dead { lose(p, "failed") } }
        let onMsg: (String) -> Void = { d in
            if d.utf8.count > 65536 { return }
            guard let o = jsonParse(d) as? [String: Any], let t = o["t"] as? String else { return }
            if WNET.mode == "host" && !p.mesh && WNET.RELAY.contains(t) {
                let s = jsonStringify(["t": t, "d": o["d"] ?? NSNull(), "f": p.id] as [String: Any])
                for q in WNET.peers.values where q !== p && q.open { _ = q.conn?.sendRel(s) }
            }
            let from: Int = (WNET.mode == "host" || p.mesh) ? p.id : (o["f"] is NSNumber ? nint(o["f"]) : 0)
            WNET.emit("msg", o, from); WNET.emit("m:" + t, o["d"], from)
        }
        c.onFast = onMsg; c.onRel = onMsg
        c.onAudio = { d in
            if p.mesh || !p.open { return }
            if WNET.mode == "host" { VXmixer.ingest(p.id, d) } else if WNET.mode == "guest" { VoiceEngine.shared.play(d) }
        }
        c.onOpen = { opened(p) }
        if c.isOpen { opened(p) }
    }
    static func opened(_ p: NPeer) {
        if p.dead || p.open { return }
        p.open = true; p.state = "open"
        if p.mesh { clearTimeout(p.wd); WNET.emit("mopen", p.id); return }
        p.diag = ""; WNET.diag = nil; clearTimeout(p.wd); WNET.t0 = performanceNow(); aggState()
        if WNET.mode == "host" { hubPeerOpen(p) }
        WNET.emit("open", p.id); WNET.emit("peers")
    }
    /// 방장이 이 자리를 위해 접속을 받는다. 포트를 돌려준다(실패하면 nil).
    @MainActor static func listenFor(_ p: NPeer, _ token: String) async -> Int? {
        return await withCheckedContinuation { (k: CheckedContinuation<Int?, Never>) in
            p.listener = NetListener(token: token, ready: { port in k.resume(returning: port) }, onConn: { c in wire(p, c) })
        }
    }
    static func connectTo(_ p: NPeer, _ o: [String: Any]) throws {
        let cands = try netUnpackCands(o)
        let c = NetConn.connect(cands: cands, token: (o["u"] as? String) ?? "")
        wire(p, c)
    }
}

extension WNETT {
    /* ---- 방장: 방 만들기 / 참가자 자리 열기 ---- */
    @MainActor func createRoom(_ meta: [String: Any]?) async throws -> String {
        close(true); mode = "host"; id = 0; self.meta = meta ?? [:]; room = nrid(); return try await addPeer()
    }
    @MainActor private func offerFor(_ id: Int) async throws -> String {
        let p = NETK.mkPeer(id, false)
        NETK.setState("offer")
        let token = nrid()
        guard let port = await NETK.listenFor(p, token) else { throw NetErr("이 네트워크에서 연결 주소를 찾지 못했어요 (VPN·방화벽·브라우저의 로컬 네트워크 권한을 확인하세요)") }
        let o = try netPack(token, port, localCands(port), meta, id, room)
        p.lc = (o["c"] as? [NetCand]) ?? []; p.state = "wait"; NETK.aggState(); p.code = enc2("o", o); emit("peers"); return p.code
    }
    @MainActor func addPeer() async throws -> String {
        if mode != "host" { throw NetErr("먼저 방을 만들어 주세요") }
        var id = 0
        if max >= 1 { for i in 1...max { let q = peers.get(i); if q == nil || q!.state == "closed" { id = i; break } } }
        if id == 0 { throw NetErr("방이 가득 찼어요 (참가자 최대 " + String(max) + "명)") }
        return try await offerFor(id)
    }
    @MainActor func reoffer(_ id: Int) async throws -> String {
        if mode != "host" || !peers.has(id) { throw NetErr("다시 열 자리가 없어요") }
        return try await offerFor(id)
    }
    @MainActor func acceptAnswer(_ code: String) async throws {
        if mode != "host" { throw NetErr("먼저 방을 만들어 주세요") }
        let o = try netDecode(code)
        var pid: Int? = o.i
        if pid == nil { pid = peers.keys.first { peers.get($0)!.state == "wait" } }
        guard let k = pid, let p = peers.get(k), !p.dead else { throw NetErr("이 응답 코드에 맞는 참가자 자리가 없어요. 코드를 새로 만들어 주세요") }
        if !o.r.isEmpty && o.r != room { throw NetErr("다른 방의 응답 코드예요") }
        p.rc = o.c; NETK.watch(p, 18000)
    }
    lazy var dropHook: (Int) -> Void = { [unowned self] id in self.dropBase(id) }
    func drop(_ id: Int) { dropHook(id) }
    func dropBase(_ id: Int) {
        guard let p = peers.get(id) else { return }
        NETK.killPeer(p); peers.delete(id); NETK.aggState(); emit("close", ["id": id, "why": "kick"] as [String: Any]); emit("peers")
    }
    /* ---- 참가자: 들어가기 ---- */
    @MainActor func joinRoom(_ code: String) async throws -> String {
        let o = try netDecode(code); close(true); mode = "guest"; meta = o.m; id = o.i ?? 1; room = o.r
        let p = NETK.mkPeer(0, false); p.rc = o.c
        NETK.setState("offer")
        let a = try netPack((o.o["u"] as? String) ?? "", 0, localCands(0), nil, id, room)
        try NETK.connectTo(p, o.o)
        p.lc = (a["c"] as? [NetCand]) ?? []; p.state = "wait"; NETK.aggState(); NETK.watch(p, 25000); emit("peers"); return enc2("a", a)
    }
    func peek(_ code: String) async throws -> [String: Any] {
        let o = try netDecode(code); var r = o.m; r["_i"] = o.i ?? NSNull(); r["_r"] = o.r; return r
    }

    /* ---- 참가자끼리 직접 연결(메쉬): 방장 이전을 위해 미리 열어 둔다. 신호(연결 정보)는 방장 중계('Sg')로 주고받는다 ---- */
    @MainActor private func meshNew(_ id: Int) -> NPeer {
        let p = NETK.mkPeer(id, true); p.state = "wait"
        p.wd = setTimeout({ if !p.dead && !p.open { NETK.lose(p, "timeout") } }, 25000)
        return p
    }
    @MainActor func meshOffer(_ id: Int) async throws -> String {
        let p = meshNew(id); let token = nrid()
        guard let port = await NETK.listenFor(p, token) else { throw NetErr("연결 주소를 만들지 못했어요") }
        return jsonStringify(try netPack(token, port, localCands(port), nil, nil, nil))
    }
    @MainActor func meshAnswer(_ id: Int, _ sdp: String) async throws -> String {
        let p = meshNew(id)
        guard let o = jsonParse(sdp) as? [String: Any] else { throw NetErr("코드 내용이 올바르지 않아요") }
        try NETK.connectTo(p, o)
        return jsonStringify(try netPack((o["u"] as? String) ?? "", 0, localCands(0), nil, nil, nil))
    }
    @MainActor func meshAccept(_ id: Int, _ sdp: String) async throws {
        guard let p = mesh.get(id), !p.dead, !p.open else { return }
        if let o = jsonParse(sdp) as? [String: Any] { p.rc = (o["c"] as? [Any] ?? []).compactMap { $0 as? [Any] } }
    }
    /* ---- 구조 연결: 방장과 끊긴 참가자가 다른 참가자를 통해 방장에게 새 연결 신호를 보낸다 ---- */
    @MainActor func rescueOffer() async throws -> String {
        if mode != "guest" { throw NetErr("참가자만 쓸 수 있어요") }
        let p = NETK.mkPeer(0, false); let token = nrid()
        p.state = "wait"; NETK.aggState()
        guard let port = await NETK.listenFor(p, token) else { throw NetErr("연결 주소를 만들지 못했어요") }
        NETK.watch(p, 15000)
        return jsonStringify(try netPack(token, port, localCands(port), nil, nil, nil))
    }
    @MainActor func rescueAccept(_ sdp: String) async throws {
        guard let p = peers.get(0), !p.dead, !p.open else { return }
        if let o = jsonParse(sdp) as? [String: Any] { p.rc = (o["c"] as? [Any] ?? []).compactMap { $0 as? [Any] } }
    }
    @MainActor func rescueAnswer(_ id: Int, _ sdp: String) async throws -> String {
        if mode != "host" { throw NetErr("방장만 쓸 수 있어요") }
        let p = NETK.mkPeer(id, false); p.state = "wait"
        guard let o = jsonParse(sdp) as? [String: Any] else { throw NetErr("코드 내용이 올바르지 않아요") }
        try NETK.connectTo(p, o)
        NETK.aggState(); NETK.watch(p, 20000)
        return jsonStringify(try netPack((o["u"] as? String) ?? "", 0, localCands(0), nil, nil, nil))
    }
    /// 네이티브는 연결마다 한 소켓이라 트랙 교체가 없다 (마이크 조각은 역할에 따라 바로 보낸다)
    func attachMic() {}
    func meshIds() -> [Int] { return mesh.values.filter { $0.open }.map { $0.id } }
    func sendM(_ id: Int, _ t: String, _ d: Any?) -> Bool {
        guard let p = mesh.get(id), p.open else { return false }
        return p.conn?.sendRel(jsonStringify(["t": t, "d": d ?? NSNull()] as [String: Any])) ?? false
    }
    /* ---- 방장 교체: 방장(id 0)과 k 번 참가자가 자리를 맞바꾼다(dead 면 방장은 이미 없고 k 가 0 이 된다). 연결은 그대로 두고 이름표·역할만 바꾼다 ---- */
    func swapHub(_ k: Int, _ dead: Bool = false) {
        let me = id, all = peers.values + mesh.values, was = mode
        func ren(_ r: Int) -> Int { return dead ? (r == k ? 0 : r) : (r == 0 ? k : r == k ? 0 : r) }
        let nid = dead ? (me == k ? 0 : me) : (me == 0 ? k : me == k ? 0 : me)
        VXmixer.clear(); VXhostMic = []
        peers.clear(); mesh.clear()
        for p in all {
            if dead && p.id == 0 { NETK.killPeer(p, true); continue }
            if p.dead { continue }
            p.id = ren(p.id); p.mesh = (nid != 0 && p.id != 0)
            (p.mesh ? mesh : peers).set(p.id, p)
        }
        id = nid; mode = nid == 0 ? "host" : "guest"; speaking = Set(); rtt = [:]
        NETK.voiceRole()
        NETK.aggState(); emit("swap", ["k": k, "dead": dead, "was": was ?? NSNull(), "me": id] as [String: Any]); emit("peers")
        if mode == "host" { for p in peers.values where p.open { emit("open", p.id) } }
        else if let p0 = peers.get(0), p0.open { emit("open", 0) }
    }
    /* ---- 닫기 ---- */
    func close(_ quiet: Bool = false) {
        if mic { VoiceEngine.shared.stopMic(); mic = false; micState = "off" }
        VXhostMic = []
        let was = state == "open"
        for p in peers.values { NETK.killPeer(p, true) }; peers.clear()
        for p in mesh.values { NETK.killPeer(p, true) }; mesh.clear()
        VXmixer.clear()
        if !quiet { mode = nil; diag = nil; NETK.setState("idle"); if was { emit("close", ["id": -1, "why": "local"] as [String: Any]) } } else { state = "idle" }
        NETK.voiceRole()
        emit("peers")
    }
    /* ---- 보내기 ---- */
    private func bcast(_ rel: Bool, _ t: String, _ d: Any?, _ to: Int?, _ f: Int?) -> Bool {
        var o: [String: Any] = ["t": t, "d": d ?? NSNull()]
        if let f = f { o["f"] = f }
        let s = jsonStringify(o); var n = 0
        func snd(_ p: NPeer) -> Bool { guard let c = p.conn, p.open else { return false }; return rel ? c.sendRel(s) : c.sendFast(s) }
        if mode == "host" {
            for p in peers.values { if !p.open || (to != nil && p.id != to!) { continue }; if snd(p) { n += 1 } }
        } else if let p = peers.get(0), p.open, snd(p) { n += 1 }
        return n > 0
    }
    @discardableResult func sendR(_ t: String, _ d: Any? = nil, _ to: Int? = nil, _ f: Int? = nil) -> Bool { return bcast(true, t, d, to, f) }
    @discardableResult func sendF(_ t: String, _ d: Any? = nil, _ to: Int? = nil, _ f: Int? = nil) -> Bool { return bcast(false, t, d, to, f) }
    func open() -> Bool { for p in peers.values where p.open { return true }; return false }
    func count() -> Int { var n = 0; for p in peers.values where p.open { n += 1 }; return n }
    func openIds() -> [Int] { return peers.values.filter { $0.open }.map { $0.id } }

    /* ---- 음성 ---- */
    func unlockAudio() { VoiceEngine.shared.startPlayback() }
    func setVolume(_ v: Double) { vol = Swift.max(0, Swift.min(1, v)); VoiceEngine.shared.volume = vol }
    @MainActor func setMic(_ on: Bool) async throws -> String {
        if !on {
            micState = mic ? "muted" : "off"; emit("mic", micState); return micState
        }
        if !open() && peers.count == 0 { throw NetErr("연결되어 있지 않아요") }
        if !mic {
            let ok: Bool = await withCheckedContinuation { (k: CheckedContinuation<Bool, Never>) in VoiceEngine.shared.startMic { k.resume(returning: $0) } }
            if !ok { micState = "denied"; emit("mic", micState); throw NetErr("마이크 사용이 허용되지 않았어요") }
            mic = true
            VoiceEngine.shared.onMicFrame = { f in
                if WNET.micState != "on" { return }
                if WNET.mode == "host" { VXhostMic.append(f); if VXhostMic.count > 8 { VXhostMic.removeFirst(VXhostMic.count - 8) } }
                else if let p = WNET.peers.get(0), p.open { _ = p.conn?.sendAudio(f) }
            }
            NETK.voiceRole()
        }
        micState = "on"; emit("mic", micState); unlockAudio(); return micState
    }
}

extension NETK {
    /// 방장이면 믹서를 돌리고, 아니면 멈춘다 (원본: hubMix / hubPeerOpen)
    static func voiceRole() {
        if WNET.mode == "host" {
            if VXmixTimer == nil { VXmixTimer = setInterval({ voiceTick() }, 20) }
            VoiceEngine.shared.startPlayback()
        } else {
            clearInterval(VXmixTimer); VXmixTimer = nil; VXmixer.clear()
        }
    }
    static func hubPeerOpen(_ p: NPeer) { voiceRole() }
    static func hubMix() { }
    static func voiceTick() {
        if WNET.mode != "host" { return }
        let ids = WNET.peers.values.filter { $0.open }.map { $0.id }
        var hm: [Int16]? = nil
        if WNET.micState == "on", !VXhostMic.isEmpty { hm = pcmToSamples(VXhostMic.removeFirst()) }
        if ids.isEmpty && hm == nil { return }
        let out = VXmixer.tick(ids: ids, hostMic: hm)
        let now = performanceNow()
        for (id, lv) in out.level where lv > 0.04 { if id != 0 || WNET.micState == "on" { VXhold[id] = now + 500 } }
        for (d, data) in out.perDest { _ = WNET.peers.get(d)?.conn?.sendAudio(data) }
        if !ids.isEmpty { VoiceEngine.shared.play(out.hostOut) }
    }
}

func ext80_initNetLink() {
    if rxT("[?&]nonet", Query.search) { WNET.ok = false; return }
    WNET.ok = true
    /* ---- 말하는 중 표시(방장이 소리 크기를 재서 모두에게 알림) + 연결 지연 ---- */
    VXspeakTimer = setInterval({
        if WNET.mode != "host" { return }
        let now = performanceNow(); var on = Set<Int>()
        func chk(_ id: Int, _ enabled: Bool) { if (VXhold[id] ?? 0) > now { on.insert(id) } }
        chk(0, WNET.micState == "on"); for p in WNET.peers.values where p.open { chk(p.id, true) }
        let a = on.sorted().map { String($0) }.joined(separator: ","), b = WNET.speaking.sorted().map { String($0) }.joined(separator: ",")
        if a != b { WNET.speaking = on; WNET.sendR("Sp", on.sorted()); WNET.emit("speak") }
    }, 70)
    WNET.on("m:Sp") { a, _ in
        if WNET.mode != "guest" { return }
        guard let arr = a as? [Any] else { return }
        WNET.speaking = Set(arr.compactMap { ($0 as? NSNumber).map { Int(truncating: $0) } }); WNET.emit("speak")
    }
    WNET.on("state") { s, _ in
        if let s = s as? String, s == "idle" || s == "closed" { WNET.speaking = Set(); WNET.rtt = [:]; WNET.emit("speak") }
    }
    VXstatTimer = setInterval({
        var ch = false
        for p in WNET.peers.values {
            if !p.open || p.dead { continue }
            if let rt = p.conn?.rtt, WNET.rtt[p.id] != rt { WNET.rtt[p.id] = rt; ch = true }
        }
        if ch { WNET.emit("stats") }
    }, 2500)
}
