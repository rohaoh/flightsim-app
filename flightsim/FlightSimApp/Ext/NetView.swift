// ext/82-net-view.js 변환
/* ===== 함께 비행(P2P) 2.5/3: 표시 이름 + 모두의 시점·위치 공유 =====
 - 표시 이름: localStorage fs_name (기본 방장 '기장' / 참가자 '승객N'). 연결되면 서로에게 보냄(참가자 것은 방장이 전달).
 - 내 시점(3인칭·조종석·궤도, 객실 좌석)이 바뀌면 보낸다. 같은 기체를 타므로 '위치'는 기체 안의 자리(조종석/객실)로 보여 줌.
 - 사람마다 '따라가기'를 켤 수 있다(V.followId). 켜면 그 사람이 시점을 바꿀 때마다 내 시점도 같은 시점으로 바꾼다.
 - V.peers: id → {name,cm,cab}. 내 id 는 NET.id(방장 0). 새로 들어온 사람에게는 방장이 지금까지의 모두를 다시 알려 준다.
 `?nonet` 로 끈다. */
import Foundation

struct NVPeer { var name: String; var cm: Int; var cab: Int }
struct NVListItem { var id: Int; var name: String; var cm: Int; var cab: Int }
struct NVChat { var from: Int; var name: String; var x: String; var t: Double }

/// window.NETV
final class NETVT {
    var name = ""
    var peers: [Int: NVPeer] = [:]
    var followId = -1
    var _l: [() -> Void] = []
    let ROLES = ["승객", "부기장", "승무원", "관제"]
    var roles: [Int: String] = [:]
    var chat: [NVChat] = []
    var chatL: [(NVChat) -> Void] = []

    func on(_ fn: @escaping () -> Void) { _l.append(fn) }
    func emit() { for f in _l { f() } }
    func def() -> String { return WNET.mode == "guest" ? "승객" + (WNET.id != 0 ? String(WNET.id) : "") : "기장" }
    func setName(_ n: String) { name = nvClean(n); LS.set("fs_name", name); nvSend(true) }
    func me() -> String { return name.isEmpty ? def() : name }
    let CMN = ["3인칭 외부", "조종석", "궤도"]
    func label(_ v: NVPeer?) -> String {
        guard let v = v else { return "" }
        if v.cab == 3 { return "객실(걷는 중)" }
        if v.cab == 2 { return "객실 통로석" }
        if v.cab == 1 { return "객실 창가석" }
        return v.cm >= 0 && v.cm < CMN.count ? CMN[v.cm] : CMN[0]
    }
    func `where`(_ v: NVPeer?) -> String { guard let v = v else { return "" }; return v.cab != 0 ? "객실" : v.cm == 1 ? "조종석" : "기체 밖에서 보는 중" }
    func list() -> [NVListItem] { return peers.map { NVListItem(id: $0.key, name: $0.value.name, cm: $0.value.cm, cab: $0.value.cab) }.sorted { $0.id < $1.id } }
    func follow() -> Int { return followId >= 0 && peers[followId] != nil ? followId : -1 }
    func roleOf(_ id: Int) -> String { return roles[id] ?? (id == 0 ? "기장" : "승객") }
    func setRole(_ id: Int, _ r: String) {
        if WNET.mode != "host" || !ROLES.contains(r) { return }
        roles[id] = r; nvBRoles(nil); emit()
    }
    func onChat(_ f: @escaping (NVChat) -> Void) { chatL.append(f) }
    @discardableResult func say(_ x0: String) -> Bool {
        let x = x0.trimmingCharacters(in: .whitespacesAndNewlines)
        if x.isEmpty || !WNET.open() { return false }
        _ = nvPushChat(WNET.id, me(), x)
        WNET.sendR("Ch", ["n": me(), "x": String(x.prefix(200))] as [String: Any]); return true
    }
    func setFollow(_ id: Int?) {
        followId = id ?? -1
        if let p = peers[followId] { nvApply(p) }
        emit()
    }
}
let NETV = NETVT()

private func nvClean(_ s: String?) -> String {
    let t = (s ?? "").unicodeScalars.filter { $0.value > 0x1f && $0 != "<" && $0 != ">" && $0 != "&" && $0 != "\"" }
    var r = ""; r.unicodeScalars.append(contentsOf: t)
    return String(r.trimmingCharacters(in: .whitespacesAndNewlines).prefix(12))
}
private func nvCur() -> (cm: Int, cab: Int) {
    let cab = (CABV != nil && CABV!.on) ? CABV!.seat : 0
    return (Int(cm), cab)
}
private var nvLast = "", nvLt = 0.0
private func nvSend(_ force: Bool, _ to: Int? = nil) {
    if !WNET.open() { return }
    let c = nvCur(), k = String(c.cm) + "," + String(c.cab) + "," + NETV.me(), n = performanceNow()
    if !force && k == nvLast && n - nvLt < 3000 { return }
    nvLast = k; nvLt = n
    WNET.sendR("V", ["n": NETV.me(), "cm": c.cm, "cab": c.cab] as [String: Any], to)
}
private func nvBRoles(_ to: Int?) {
    if WNET.mode == "host" { WNET.sendR("Ro", ["r": NETV.roles.map { [$0.key, $0.value] as [Any] }] as [String: Any], to) }
}
private func nvApply(_ p: NVPeer) {
    let wantCab = p.cab == 3 ? 2 : p.cab
    if wantCab != 0 {
        if let cv = CABV, cv.seat != wantCab { CAB.setOn(wantCab) }
    } else {
        if let cv = CABV, cv.on { CAB.setOn(0) }
        if Int(cm) != p.cm && !(st != nil && st.dead) { cm = Double(p.cm) }
    }
}
@discardableResult private func nvPushChat(_ from: Int, _ name: String, _ x0: String) -> NVChat? {
    let xs = x0.unicodeScalars.map { $0.value <= 0x1f ? " " : String($0) }.joined()
    let m = NVChat(from: from, name: nvClean(name).isEmpty ? (from != 0 ? "승객" + String(from) : "기장") : nvClean(name), x: String(xs.prefix(200)), t: (Date().timeIntervalSince1970 * 1000).rounded(.down))
    if m.x.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return nil }
    NETV.chat.append(m); if NETV.chat.count > 60 { NETV.chat.removeFirst() }
    for f in NETV.chatL { f(m) }
    return m
}

func ext82v_initNetView() {
    if !WNET.ok { return }
    NETV.name = nvClean(LS.get("fs_name"))
    setInterval({ nvSend(false) }, 400)
    WNET.on("open") { a, _ in
        guard let id = a as? Int else { return }
        nvLast = ""; nvSend(true)
        if WNET.mode == "host" { for (pid, v) in NETV.peers where pid != id { WNET.sendR("V", ["n": v.name, "cm": v.cm, "cab": v.cab] as [String: Any], id, pid) } }
    }
    func drop(_ o: [String: Any]?) {
        if o == nil || o!["id"] == nil || (o!["id"] as? Int ?? 0) < 0 || WNET.mode == "guest" { NETV.peers.removeAll(); NETV.followId = -1 }
        else { let id = o!["id"] as! Int; NETV.peers[id] = nil; if NETV.followId == id { NETV.followId = -1 } }
        NETV.emit()
    }
    WNET.on("close") { a, _ in
        let o = a as? [String: Any]; drop(o)
        if WNET.mode == "host", let o = o, let id = o["id"] as? Int, id > 0 { WNET.sendR("Lv", ["id": id] as [String: Any]) }
    }
    WNET.on("m:Lv") { a, _ in
        if WNET.mode == "guest", let o = a as? [String: Any], let id = (o["id"] as? NSNumber)?.intValue {
            NETV.peers[id] = nil; if NETV.followId == id { NETV.followId = -1 }; NETV.emit()
        }
    }
    WNET.on("state") { s, _ in if (s as? String) == "idle" { NETV.peers.removeAll(); NETV.followId = -1; NETV.emit() } }
    WNET.on("m:V") { a, b in
        guard let o = a as? [String: Any], let from = b as? Int else { return }
        if from == WNET.id && WNET.mode == "guest" { return }
        let cmI = Int((o["cm"] as? NSNumber)?.doubleValue ?? 0), cabI = Int((o["cab"] as? NSNumber)?.doubleValue ?? 0)
        let nm = nvClean(o["n"] as? String)
        let p = NVPeer(name: nm.isEmpty ? (from != 0 ? "승객" + String(from) : "기장") : nm, cm: (cmI >= 0 && cmI <= 2) ? cmI : 0, cab: Swift.max(0, Swift.min(3, cabI)))
        let old = NETV.peers[from]
        let ch = old == nil || old!.cm != p.cm || old!.cab != p.cab
        NETV.peers[from] = p; NETV.emit()
        if NETV.followId == from && ch { nvApply(p) }
    }
    /* ---------- 역할(방장이 정함) ---------- */
    WNET.on("m:Ro") { a, _ in
        guard WNET.mode == "guest", let o = a as? [String: Any], let r = o["r"] as? [Any] else { return }
        var m: [Int: String] = [:]
        for x in r { if let e = x as? [Any], e.count >= 2, let k = (e[0] as? NSNumber)?.intValue, let v = e[1] as? String, NETV.ROLES.contains(v) { m[k] = v } }
        NETV.roles = m; NETV.emit()
    }
    WNET.on("open") { a, _ in
        guard let id = a as? Int else { return }
        if WNET.mode == "host" { setTimeout({ nvBRoles(id) }, 200) }
    }
    /* ---------- 채팅 ---------- */
    WNET.on("m:Ch") { a, b in
        guard let o = a as? [String: Any], let x = o["x"] as? String, let from = b as? Int else { return }
        if let m = nvPushChat(from, NETV.peers[from]?.name ?? (o["n"] as? String ?? ""), x) { toast(m.name + ": " + String(m.x.prefix(60)), "") }
    }
    WNET.on("state") { s, _ in if (s as? String) == "idle" { NETV.chat.removeAll() } }
}
