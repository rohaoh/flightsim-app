// ext/85-net-ctl.js 변환
/* ===== 함께 비행(P2P) 3/3: 조종권 넘기기 =====
 방장이 한 참가자에게 조종권을 넘기면(방 화면의 '조종권 넘기기'), 그 참가자의 조종 입력(스틱·페달·스로틀)과 조종 버튼(기어·플랩·스포일러·브레이크·오토파일럿 등)이 방장 기체에 적용된다.
 - 물리는 계속 방장 기기에서 돈다. 참가자는 입력만 보낸다(30Hz, 'Ci'), 버튼은 'Cx' 로 방장이 대신 실행한다(허용 목록만).
 - 조종권이 넘어간 동안 방장의 스틱·스로틀 입력은 무시된다(방장도 버튼은 쓸 수 있고, '조종권 회수'로 언제든 되찾는다).
 - 조종권을 가진 참가자가 끊기거나 0.8초 넘게 입력이 안 오면 방장 입력으로 돌아온다. 입력→방장 물리→상태 전송이라 반응이 0.2~0.3초 늦는다(오토파일럿 병용 권장).
 NET.HO={to:조종 중인 id(-1=방장), me:내가 조종권을 가졌는가}. 알림 'Co'(방장→모두), 반납 요청 'Cr'. `?nonet` 로 끈다. */
import Foundation

/// NET.HO
final class NetHOT {
    var to = -1, me = false, mode = "full"
    var I: (p: Double, r: Double, y: Double)? = nil
    var thr: Double? = nil
    var t = 0.0

    private func isH() -> Bool { return WNET.mode == "host" }
    private func nm(_ id: Int) -> String { return NETV.peers[id]?.name ?? (id != 0 ? "승객" + String(id) : "기장") }
    private func emitHO() { WNET.emitHO() }
    /// 방장: 넘기기
    @discardableResult func give(_ id: Int, _ m: String) -> Bool {
        if !isH() || WNET.peers.get(id) == nil || !WNET.peers.get(id)!.open { return false }
        to = id; mode = m == "eng" ? "eng" : "full"; I = nil; t = 0
        WNET.sendR("Co", ["to": id, "m": mode] as [String: Any])
        toast(nm(id) + "님에게 " + (mode == "eng" ? "스로틀·버튼" : "조종권") + "을 넘겼어요", "")
        emitHO(); return true
    }
    /// 방장: 회수
    func take() {
        if !isH() { return }
        let was = to; to = -1; I = nil; thr = nil; mode = "full"
        WNET.sendR("Co", ["to": -1] as [String: Any])
        if was >= 0 { toast("조종권을 되찾았어요", "") }
        emitHO()
    }
    func giveBack() { if WNET.mode == "guest" && me { WNET.sendR("Cr", [String: Any]()) } }
}

/// NET.PERM : 역할별 허용 버튼 (방장이 조종권을 안 넘겨도 쓸 수 있는 것)
var NETPERM: [String: [String]] = ["부기장": ["gear", "flap", "spl", "splStep", "trm", "rev", "brk"]]
private let NC_ALLOW = ["gear", "flap", "spl", "splStep", "brk", "rev", "trm", "apT", "apOff", "apAdj", "apTo", "goAround", "engT", "engSet", "appr"]
private func ncRolePerm(_ id: Int, _ n: String) -> Bool { return NETPERM[NETV.roleOf(id)]?.contains(n) ?? false }
private func ncIsG() -> Bool { return WNET.mode == "guest" && WNET.G.on }
private func ncClamp(_ v: Any?) -> Double { let d = (v as? NSNumber)?.doubleValue ?? 0; return Swift.max(-1, Swift.min(1, d.isNaN ? 0 : d)) }
private func ncRd(_ x: Double, _ d: Int) -> Double { return Double(toFixed(x, d)) ?? x }

func ext85c_initNetCtl() {
    if !WNET.ok { return }
    let HO = NetHOT(); WNET.HO = HO
    func isH() -> Bool { return WNET.mode == "host" }
    /* ---------- 방장: 넘기기/회수 ---------- */
    WNET.on("close") { a, _ in if isH(), let o = a as? [String: Any], (o["id"] as? Int) == HO.to { HO.take() } }
    WNET.on("open") { a, _ in if isH() && HO.to >= 0, let id = a as? Int { WNET.sendR("Co", ["to": HO.to, "m": HO.mode] as [String: Any], id) } }
    WNET.on("m:Cr") { _, b in if isH(), let from = b as? Int, from == HO.to { HO.take() } }
    WNET.on("m:Co") { a, _ in
        guard WNET.mode == "guest", let o = a as? [String: Any], let to = (o["to"] as? NSNumber)?.intValue else { return }
        let me = to == WNET.id; HO.to = to; HO.mode = (o["m"] as? String) == "eng" ? "eng" : "full"
        if me && !HO.me { toast(HO.mode == "eng" ? "스로틀과 조종 버튼을 받았어요 (R/F 스로틀) — 스틱은 방장이 잡아요" : "조종권을 받았어요 — 이제 이 기기로 조종해요 (R/F 스로틀, 스틱·터치 조종)", "") }
        if !me && HO.me { toast("방장이 조종권을 되찾았어요", "") }
        HO.me = me; if me { HO.thr = st != nil ? st.thr : 0 }
        WNET.emitHO()
    }
    WNET.on("state") { s, _ in
        if let s = s as? String, s == "idle" || s == "closed" { HO.me = false; if WNET.mode != "host" { HO.to = -1 } }
    }
    /* ---------- 방장: 입력 적용 ---------- */
    WNET.on("m:Ci") { a, b in
        guard isH(), let from = b as? Int, from == HO.to, let o = a as? [String: Any] else { return }
        HO.I = (ncClamp(o["p"]), ncClamp(o["r"]), ncClamp(o["y"]))
        if let t = (o["t"] as? NSNumber)?.doubleValue { HO.thr = Swift.max(0, Swift.min(1, t)) }
        HO.t = performanceNow()
    }
    func live() -> Bool { return isH() && HO.to >= 0 && HO.I != nil && performanceNow() - HO.t < 800 }
    func liveI() -> Bool { return live() && HO.mode != "eng" }
    let i0 = inpHook
    inpHook = { if liveI(), let i = HO.I { return InpState(p: i.p, r: i.r, y: i.y) }; return i0() }
    func argv(_ a: Any?) -> [Any] {
        guard let arr = a as? [Any] else { return [] }
        return arr.prefix(3).map { x -> Any in
            if let n = x as? NSNumber { return n }
            if let s = x as? String { return String(s.prefix(24)) }
            return 0
        }
    }
    WNET.on("m:Cx") { a, b in
        guard isH(), let from = b as? Int, let o = a as? [String: Any], let f = o["f"] as? String, NC_ALLOW.contains(f), from == HO.to || ncRolePerm(from, f) else { return }
        let ar = argv(o["a"])
        func num(_ i: Int) -> Double { return i < ar.count ? ((ar[i] as? NSNumber)?.doubleValue ?? 0) : 0 }
        func str(_ i: Int) -> String { return i < ar.count ? ((ar[i] as? String) ?? "") : "" }
        switch f {
        case "gear": gear()
        case "flap": flap()
        case "spl": spl()
        case "splStep": splStep(Int(num(0)))
        case "brk": brk()
        case "rev": rev()
        case "trm": trm(num(0))
        case "apT": apT()
        case "apOff": apOff(str(0))
        case "apAdj": apAdj(str(0), num(1))
        case "apTo": apTo()
        case "goAround": goAround(str(0))
        case "engT": engT(Int(num(0)))
        case "engSet": engSet(Int(num(0)), num(1) != 0)
        case "appr": appr()
        default: break
        }
    }
    /* ---------- 참가자: 입력 보내기 ---------- */
    setInterval({
        if !ncIsG() || !HO.me { return }
        let r = inp()
        WNET.sendF("Ci", ["p": ncRd(r.p, 3), "r": ncRd(r.r, 3), "y": ncRd(r.y, 3), "t": ncRd(HO.thr ?? 0, 3)] as [String: Any])
    }, 33)
    /* ---------- step 앞뒤: 스로틀 적용(방장) / 레버 키(참가자) ---------- */
    let s0 = step
    step = { dt in
        if live() && !(ap.on != 0) && HO.thr != nil && st != nil && !st.dead { st.thr = HO.thr! }
        if ncIsG() && HO.me && st != nil {
            let d = dt.isNaN ? 0 : dt; var t = st.thr
            if K["KeyR"] == true || K["ShiftLeft"] == true || K["ShiftRight"] == true { t = Swift.min(1, t + d * 0.35) }
            if K["KeyF"] == true || K["ControlLeft"] == true || K["ControlRight"] == true { t = Swift.max(0, t - d * 0.35) }
            if let tht = THT { let dd = tht - t, rr = 0.25 * d; t = abs(dd) <= rr ? tht : t + jsSign(dd) * rr }
            st.thr = t; HO.thr = t
        }
        s0(dt)
    }
    /* ---------- 참가자: 버튼은 방장에게 대신 시키기 ---------- */
    func send(_ n: String, _ a: [Any]) { WNET.sendR("Cx", ["f": n, "a": a] as [String: Any]) }
    func red0(_ n: String, _ f: @escaping () -> Void) -> () -> Void { return { if ncIsG() && (HO.me || ncRolePerm(WNET.id, n)) { send(n, []); return }; f() } }
    func red1<T>(_ n: String, _ f: @escaping (T) -> Void) -> (T) -> Void { return { x in if ncIsG() && (HO.me || ncRolePerm(WNET.id, n)) { send(n, [x]); return }; f(x) } }
    func red2<T, U>(_ n: String, _ f: @escaping (T, U) -> Void) -> (T, U) -> Void { return { x, y in if ncIsG() && (HO.me || ncRolePerm(WNET.id, n)) { send(n, [x, y]); return }; f(x, y) } }
    gearHook = red0("gear", gearHook); flapHook = red0("flap", flapHook); splHook = red0("spl", splHook); splStepHook = red1("splStep", splStepHook)
    brkHook = red0("brk", brkHook); revHook = red0("rev", revHook); trmHook = red1("trm", trmHook); apTHook = red0("apT", apTHook)
    apOffHook = red1("apOff", apOffHook); apAdjHook = red2("apAdj", apAdjHook); apToHook = red0("apTo", apToHook); goAroundHook = red1("goAround", goAroundHook)
    engTHook = red1("engT", engTHook); engSetHook = red2("engSet", engSetHook); apprHook = red0("appr", apprHook)
}
