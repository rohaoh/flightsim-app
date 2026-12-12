// ext/87-net-migrate.js 변환
/* ===== 함께 비행(P2P) 4: 방장 이전 =====
 방장은 일(연결 허브 + 물리/상태 권한)을 둘 다 하므로, 참가자끼리 미리 직접 연결(메쉬)해 두었다가 방장 자리를 통째로 넘긴다.
 - 메쉬: 방장이 참가자 명단('Mr')을 알리면 참가자끼리 방장 중계('Sg')로 연결 정보를 주고받아 자동 연결한다(QR 필요 없음). 번호가 낮은 쪽이 먼저 제안.
 - A(우선) 방장 넘기기: 방장이 현재 상태 전체(st·AP·조종·돈 등)를 새 방장에게 보내고('Mh') 모두에게 알린다('Ms').
   새 방장은 id 0 이 되고, 옛 방장은 새 방장의 옛 번호를 받아 참가자가 된다. 연결은 그대로, 이름표만 바꾼다.
 - B(비상) 방장이 갑자기 끊기면 번호가 가장 낮고 메쉬가 살아 있는 참가자가 이어받는다('Mf'). 마지막으로 받은 스냅샷에서 이어 가며,
   스냅샷에 없는 값(돈·정비·서비스 진행 등)은 잃을 수 있다.
 - 방장이 내보내기('Kk') 한 참가자는 비상 승계를 하지 않는다. `?nomigrate` 로 끈다. */
import Foundation

/// window.NETM
final class NETMT {
    var roster: [Int] = [], status: [Int: [Int]] = [:], fo = false, bad = Set<Int>(), kicked = false, last = ""
    var busy = false, qt = 0.0, lost = "", had = false, via = -1
    var bk: [String: Any]? = nil
    var blob: [String: Any]? = nil
    var pend: [Int: Double] = [:]

    func nameOf(_ id: Int) -> String { if let v = NETV.peers[id], !v.name.isEmpty { return v.name }; return id != 0 ? "승객" + String(id) : "기장" }
    /// 승계 후보: 번호가 가장 낮은 참가자
    func deputy() -> Int {
        let ids = WNET.mode == "host" ? WNET.openIds() : roster.filter { $0 != 0 }
        return ids.min() ?? -1
    }
    func ready(_ k: Int) -> (ok: Bool, why: String) {
        if WNET.mode != "host" { return (false, "방장만 할 수 있어요") }
        let g = WNET.openIds(); if !g.contains(k) { return (false, "연결된 참가자가 아니에요") }
        for j in g {
            if j == k { continue }
            let a = status[j] ?? [], b = status[k] ?? []
            if !a.contains(k) || !b.contains(j) { return (false, nameOf(j) + "님과 " + nameOf(k) + "님 사이 연결을 준비하는 중이에요. 잠시 뒤 다시 눌러 주세요") }
        }
        return (true, "")
    }
    func note() -> String {
        let d = deputy()
        if WNET.mode == "host" && !lost.isEmpty && WNET.openIds().count < WNET.max {
            return "<p style=\"margin:6px 0;font-size:12px;color:#ffd34d\">끊긴 이전 방장 <b>" + lost + "</b>님이 돌아오면 '참가자 추가'로 코드를 만들어 보내 주세요</p>" + note2(d)
        }
        if WNET.mode == "host" && had && !WNET.open() {
            return "<p style=\"margin:6px 0;font-size:12px;color:#ffd34d\">참가자가 모두 끊겼어요. 다른 참가자가 방장을 이어받았다면 '참가하기'로 새 방장의 코드를 받아 들어가세요</p>"
        }
        return note2(d)
    }
    func note2(_ d: Int) -> String {
        if d < 0 { return "" }
        if WNET.mode == "host" {
            let bad = WNET.openIds().contains { !ready($0).ok }
            var s = "<p style=\"margin:6px 0;font-size:12px;color:#9fb4c4\">방장 이전: " + (bad ? "참가자끼리 연결을 준비하는 중…" : "준비됨") + " · 방장이 갑자기 끊기면 <b>" + nameOf(d) + "</b>님이 이어받아요</p>"
            s += "<p style=\"margin:6px 0;font-size:12px;color:#9fb4c4\">권장 인원은 방장 포함 4명이에요. 방장 기기가 아주 고사양이 아니면 4명을 넘기지 마세요. 부기장 역할은 기어·플랩·스포일러·트림·브레이크를 직접 조작할 수 있어요</p>"
            return s
        }
        let who = d == WNET.id ? "<b>내가</b>" : "<b>" + nameOf(d) + "</b>님이"
        return "<p style=\"margin:6px 0;font-size:12px;color:#9fb4c4\">방장이 끊기면 " + who + " 이어받아요 (참가자 간 연결 " + String(WNET.meshIds().count) + "/" + String(Swift.max(0, roster.filter { $0 != WNET.id }.count)) + ")</p>"
    }
    func canFail() -> Bool { return WNET.mode == "guest" && roster.filter { $0 != WNET.id && $0 != 0 }.count > 0 && !kicked }
    func quiet() -> Bool { return performanceNow() < qt }
    /* ---------- A: 방장 넘기기 ---------- */
    @discardableResult func handover(_ k: Int) -> Bool {
        if busy { return false }
        let r = ready(k); if !r.ok { toast(r.why, "w"); return false }
        if inMenu != 0 { toast("비행을 시작한 뒤에 방장을 넘길 수 있어요", "w"); return false }
        let b = mgCapture()
        if !WNET.sendR("Mh", ["b": b] as [String: Any], k) { toast("상대에게 상태를 보내지 못했어요. 잠시 뒤 다시 시도해 주세요", "w"); return false }
        busy = true; setTimeout({ self.busy = false }, 4000)
        for j in WNET.openIds() where j != k { WNET.sendR("Ms", ["k": k] as [String: Any], j) }
        WNET.sendR("Ms", ["k": k] as [String: Any], k)
        let name = nameOf(k); WNET.swapHub(k, false); toast(name + "님에게 방장을 넘겼어요", ""); return true
    }
}
var NETM: NETMT? = nil

private let MG_SNAP: Set<String> = ["fuel", "fp", "sp", "trim", "thr", "flap", "spl", "rev", "gt", "brake", "gT", "pax", "bd", "bn", "tgt", "dep", "ias", "gl", "sink", "air", "dead", "ej", "tail", "fsys", "hasTO", "stall", "n1", "fire", "cut", "edead", "wing", "td", "bot", "v", "gate"]
private let MG_APS: Set<String> = ["on", "appr", "altT", "hdgT", "spdT", "vs"]
private func mgNum(_ a: Any?) -> Double? { if let n = a as? NSNumber { return n.doubleValue }; return nil }

/* ---------- 상태 덤프/적용(A 에서 새 방장에게 통째로) ---------- */
func mgCapture() -> [String: Any] {
    var b: [String: Any] = [:]
    b["st"] = migDumpFS(st); b["ap"] = migDumpAP(ap); b["ctl"] = migDumpCT(ctl)
    b["p"] = [P.position.x, P.position.y, P.position.z]; b["q"] = [P.quaternion.x, P.quaternion.y, P.quaternion.z, P.quaternion.w]
    b["m"] = MONEY; b["led"] = migDumpLD(LED); b["tot"] = Array(TOT.prefix(4))
    b["gi"] = st.gate != nil ? (GS.firstIndex { $0 === st.gate! } ?? -1) : -1
    return b
}
/// partial: 비상 승계용 백업 — 스냅샷(81-net-mirror)이 이미 더 최신으로 채워 둔 값(위치·속도·st 핵심값·조종 입력)은 건드리지 않는다
func mgApply(_ b: [String: Any]?, _ partial: Bool = false) {
    guard let b = b else { return }
    let sd = (b["st"] as? [String: Any]) ?? [:], ad = (b["ap"] as? [String: Any]) ?? [:]
    if partial {
        migPutFS(st, sd.filter { !MG_SNAP.contains($0.key) }); migPutAP(ap, ad.filter { !MG_APS.contains($0.key) })
    } else {
        migPutFS(st, sd); migPutAP(ap, ad); migPutCT(ctl, (b["ctl"] as? [String: Any]) ?? [:])
        if let p = b["p"] as? [Any], p.count >= 3, let x = mgNum(p[0]), let y = mgNum(p[1]), let z = mgNum(p[2]), x.isFinite, y.isFinite, z.isFinite { P.position.set(x, y, z) }
        if let q = b["q"] as? [Any], q.count >= 4, let x = mgNum(q[0]), let y = mgNum(q[1]), let z = mgNum(q[2]), let w = mgNum(q[3]), x.isFinite, y.isFinite, z.isFinite, w.isFinite { P.quaternion.set(x, y, z, w) }
    }
    if let m = mgNum(b["m"]) { MONEY = m }
    if let l = b["led"] as? [String: Any] { migPutLD(LED, l) }
    if let t = b["tot"] as? [Any] { var i = 0; while i < TOT.count && i < t.count { if let x = mgNum(t[i]) { TOT[i] = x }; i += 1 } }
    if let gi = mgNum(b["gi"]) { let i = Int(gi); if i >= 0 && i < GS.count { st.gate = GS[i] } }
}

private func mgSleep(_ ms: Double) async { try? await Task.sleep(nanoseconds: UInt64(ms * 1_000_000)) }

func ext87_initNetMigrate() {
    if !WNET.ok || rxT("[?&]nomigrate", Query.search) { return }
    let M = NETMT(); NETM = M
    func hostGone() -> Bool { return WNET.mode == "guest" && !(WNET.peers.get(0) != nil && WNET.peers.get(0)!.open) }
    /* ---------- 명단·메쉬 ---------- */
    func bRoster() {
        if WNET.mode != "host" { return }
        let ids = WNET.openIds().sorted(); M.roster = ids; WNET.sendR("Mr", ["ids": ids] as [String: Any])
    }
    WNET.on("open") { _, _ in if WNET.mode == "host" { setTimeout({ bRoster() }, 300) } }
    WNET.on("close") { a, _ in
        if WNET.mode == "host" { if let o = a as? [String: Any], let id = o["id"] as? Int, id > 0 { M.status[id] = nil }; setTimeout({ bRoster() }, 100) }
    }
    setInterval({ if WNET.mode == "host" { bRoster() } }, 3000)
    WNET.on("m:Mr") { a, _ in
        guard WNET.mode == "guest", let o = a as? [String: Any], let ids = o["ids"] as? [Any] else { return }
        M.roster = ids.compactMap { ($0 as? NSNumber).map { Int(truncating: $0) } }
    }
    WNET.on("m:Mm") { a, b in
        guard WNET.mode == "host", let o = a as? [String: Any], let arr = o["o"] as? [Any], let from = b as? Int else { return }
        M.status[from] = arr.compactMap { ($0 as? NSNumber).map { Int(truncating: $0) } }
    }
    setInterval({ if WNET.mode == "guest" && WNET.open() { WNET.sendR("Mm", ["o": WNET.meshIds()] as [String: Any]) } }, 2000)
    func connect(_ j: Int) {
        M.pend[j] = performanceNow()
        Task { @MainActor in
            do { let sdp = try await WNET.meshOffer(j); WNET.sendR("Sg", ["to": j, "k": "o", "s": sdp] as [String: Any]) }
            catch { print("[migrate] offer", error) }
        }
    }
    setInterval({
        if WNET.mode != "guest" || !WNET.open() { return }
        let now = performanceNow()
        for j in M.roster {
            if j == WNET.id || j == 0 { continue }
            if let p = WNET.mesh.get(j), !p.dead { continue }
            if WNET.id < j && now - (M.pend[j] ?? 0) > 8000 { connect(j) }
        }
        for p in WNET.mesh.values where !M.roster.contains(p.id) && p.state != "open" { NETK.killPeer(p, true); WNET.mesh.delete(p.id) }
    }, 1500)
    WNET.on("m:Sg") { a, b in
        guard let o = a as? [String: Any], let from = b as? Int, (o["to"] as? NSNumber)?.intValue == WNET.id, WNET.mode == "guest", let s = o["s"] as? String, s.utf8.count <= 30000, s.hasPrefix("{"), from != 0 else { return }
        let k = o["k"] as? String
        Task { @MainActor in
            do {
                if k == "o" { let sdp = try await WNET.meshAnswer(from, s); WNET.sendR("Sg", ["to": from, "k": "a", "s": sdp] as [String: Any]) }
                else if k == "a" { try await WNET.meshAccept(from, s) }
                else if k == "ra" { try await WNET.rescueAccept(s) }
            } catch { print("[migrate] sig", error) }
        }
    }
    /* ---------- 비상 승계 대비 백업: 스냅샷에 없는 값(돈·서비스 진행 등)을 방장이 4초마다 모두에게 맡겨 둔다 ---------- */
    setInterval({
        if WNET.mode != "host" || !WNET.open() || inMenu != 0 || st == nil { return }
        M.had = true; let b = mgCapture()
        if jsonStringify(b).utf8.count < 48000 { WNET.sendR("Bk", ["b": b] as [String: Any]) }
    }, 4000)
    WNET.on("m:Bk") { a, b in
        if WNET.mode == "guest", (b as? Int) == 0, let o = a as? [String: Any], let bb = o["b"] as? [String: Any] { M.bk = bb }
    }
    /* ---------- A: 방장 넘기기 ---------- */
    WNET.on("m:Mh") { a, b in
        if WNET.mode == "guest", (b as? Int) == 0, let o = a as? [String: Any], let bb = o["b"] as? [String: Any] { M.blob = bb }
    }
    WNET.on("m:Ms") { a, b in
        guard WNET.mode == "guest", (b as? Int) == 0, let o = a as? [String: Any], let k = (o["k"] as? NSNumber)?.intValue, k >= 1 else { return }
        if k != WNET.id && !WNET.mesh.has(k) { return }
        WNET.swapHub(k, false)
    }
    /* ---------- B: 비상 승계 ---------- */
    WNET.on("m:Kk") { _, b in if (b as? Int) == 0 { M.kicked = true } }
    let d0 = WNET.dropHook
    WNET.dropHook = { id in
        if let p = WNET.peers.get(id), p.open { WNET.sendR("Kk", [String: Any](), id); setTimeout({ d0(id) }, 250) } else { d0(id) }
    }
    WNET.on("close") { a, _ in
        guard let o = a as? [String: Any], (o["id"] as? Int) == 0, WNET.mode == "guest", (o["why"] as? String) != "local", (o["why"] as? String) != "kick" else { return }
        if M.kicked { M.kicked = false; return }
        if M.roster.filter({ $0 != WNET.id && $0 != 0 }).count > 0 { Task { @MainActor in await failover() } }
    }
    WNET.on("m:Mf") { a, b in
        guard let o = a as? [String: Any], let from = b as? Int, (o["k"] as? NSNumber)?.intValue == from, hostGone(), WNET.mesh.has(from) else { return }
        WNET.swapHub(from, true)
    }
    /* ---------- 구조: 방장은 멀쩡한데 나만 끊긴 경우, 다른 참가자를 통해 방장에게 새 연결 신호를 보낸다 ---------- */
    WNET.on("m:Hq") { _, b in if WNET.mode == "guest", let from = b as? Int { _ = WNET.sendM(from, "Ha", ["ok": !hostGone()] as [String: Any]) } }
    WNET.on("m:Ha") { a, b in if let o = a as? [String: Any], (o["ok"] as? NSNumber)?.boolValue == true, let from = b as? Int { M.via = from } }
    WNET.on("m:Sr") { a, b in
        if WNET.mode == "guest" && !hostGone(), let o = a as? [String: Any], let s = o["s"] as? String, s.utf8.count < 30000, let from = b as? Int {
            WNET.sendR("Sq", ["k": "ro", "s": s, "r": from] as [String: Any])
        }
    }
    WNET.on("m:Sq") { a, b in
        guard let o = a as? [String: Any], let s = o["s"] as? String, s.utf8.count < 30000, let r = (o["r"] as? NSNumber)?.intValue, let from = b as? Int else { return }
        let k = o["k"] as? String
        Task { @MainActor in
            do {
                if WNET.mode == "host" && k == "ro" && r >= 1 && r <= WNET.max {
                    let sdp = try await WNET.rescueAnswer(r, s); WNET.sendR("Sq", ["k": "rfa", "s": sdp, "r": r] as [String: Any], from)
                } else if WNET.mode == "guest" && from == 0 && k == "rfa" {
                    _ = WNET.sendM(r, "Sg", ["to": r, "k": "ra", "s": s] as [String: Any])
                }
            } catch { print("[migrate] rescue", error) }
        }
    }
    WNET.on("open") { a, _ in if WNET.mode == "guest", (a as? Int) == 0 { setTimeout({ WNET.attachMic() }, 300) } }
    @MainActor func rescue(_ via: Int) async -> Bool {
        do { let sdp = try await WNET.rescueOffer(); _ = WNET.sendM(via, "Sr", ["s": sdp] as [String: Any]) } catch { return false }
        let t = performanceNow()
        while performanceNow() - t < 16000 {
            if let p = WNET.peers.get(0), p.open { toast("방장과 다시 연결됐어요", ""); return true }
            await mgSleep(250)
        }
        return false
    }
    @MainActor func failover() async {
        if M.fo { return }; M.fo = true; M.bad.removeAll(); M.via = -1
        defer { M.fo = false }
        await mgSleep(600)
        if !WNET.meshIds().isEmpty {
            for j in WNET.meshIds() { _ = WNET.sendM(j, "Hq", [String: Any]()) }
            await mgSleep(1200)
            if M.via >= 0 && WNET.mesh.has(M.via) { if await rescue(M.via) { return } }
        }
        await mgSleep(300); let t0 = performanceNow()
        while hostGone() && performanceNow() - t0 < 12000 {
            let c = ([WNET.id] + WNET.meshIds()).filter { !M.bad.contains($0) }.sorted().first
            guard let cc = c else { break }
            if cc == WNET.id {
                for j in WNET.meshIds() { _ = WNET.sendM(j, "Mf", ["k": WNET.id] as [String: Any]) }
                WNET.swapHub(WNET.id, true); break
            }
            let t1 = performanceNow()
            while hostGone() && performanceNow() - t1 < 3500 { await mgSleep(150) }
            if hostGone() { M.bad.insert(cc) }
        }
    }
    /* ---------- 방장 교체 뒤 모듈 상태 정리 ---------- */
    WNET.on("swap") { a, _ in
        guard let o = a as? [String: Any], let k = o["k"] as? Int else { return }
        let dead = (o["dead"] as? Bool) ?? false
        let nh = M.nameOf(k), oh = M.nameOf(0)
        func ren(_ r: Int) -> Int { return dead ? (r == k ? 0 : r) : (r == 0 ? k : r == k ? 0 : r) }
        M.qt = performanceNow() + 4000; M.roster = []; M.status = [:]; M.pend = [:]; M.bad.removeAll()
        var nr: [Int: String] = [:]
        for (id, r) in NETV.roles { nr[ren(id)] = r }
        NETV.roles = nr; NETV.roles[0] = nil
        if !dead && (o["was"] as? String) == "host" { NETV.roles[k] = "부기장" }
        NETV.peers.removeAll(); NETV.setFollow(-1)
        if let ho = WNET.HO { ho.to = -1; ho.me = false; ho.mode = "full" }
        let G = WNET.G
        if WNET.mode == "host" && !dead { NETV.roles[k] = "부기장" }
        if WNET.mode == "host" {
            G.on = false; G.hs.removeAll(); G.keepCfg = G.hello?["cfg"] as? [String: Any]
            if let b = M.blob, !dead { mgApply(b) } else if dead, let bk = M.bk { mgApply(bk, true) }
            M.blob = nil; M.bk = nil
            setTimeout({
                bRoster()
                if let i = NETV.roles.keys.sorted().first { NETV.setRole(i, NETV.roleOf(i)) }
            }, 400)
            M.lost = dead ? oh : ""
            toast(dead ? "방장이 끊겨서 내가 새 방장이 됐어요 — 마지막 스냅샷에서 이어 갑니다. " + oh + "님이 돌아오면 '참가자 추가'로 코드를 보내 주세요" : "내가 새 방장이 됐어요", "w")
        } else {
            let cfg: [String: Any] = ["dep": CFG.dep, "dst": CFG.dst, "free": CFG.free ? 1 : 0, "gate": Int(CFG.gate), "dgate": Int(CFG.dgate), "ring": CFG.ring]
            if G.hello == nil { G.hello = ["v": 1, "seed": SEED, "size": MAPKEY, "aci": ACI, "cfg": cfg, "air": (st != nil && st.air) ? 1 : 0] as [String: Any] }
            G.on = true; G.buf.removeAll(); G.last = nil
            toast(dead ? "새 방장: " + nh + "님 (자동 승계)" : "새 방장: " + nh + "님", dead ? "w" : "")
        }
    }
    print("[migrate] 방장 이전 모듈")
}
