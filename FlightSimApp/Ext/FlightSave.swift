// ext/89-flightsave.js 변환
/* ===== 비행 이어하기 =====
 비행 중 5초마다(그리고 탭을 닫거나 숨길 때) 지금 비행(맵 시드·크기·기종·출발 설정·기체 상태·위치·돈)을 저장해 두고,
 시작 화면에 '저장한 비행 이어하기'를 보여 준다. 누르면 같은 시드로 다시 열어 같은 설정으로 시작한 뒤 저장한 위치·상태를 되돌린다.
 사고(기체 파손)나 멀티 참가자 상태에서는 저장하지 않고, 파손되면 저장을 지운다. 기록(돈 등)은 기존 저장을 그대로 쓴다. `?nosave` 로 끈다. */
import Foundation

private let FSV_KEY = "fs_flight"
private func fsvNum(_ a: Any?) -> Double? { if let n = a as? NSNumber { return n.doubleValue }; return nil }
private func fsvFlying() -> Bool { return inMenu == 0 && st != nil && P != nil && !(WNET.mode == "guest") && loading == 0 }
private func fsvSave() {
    if !fsvFlying() { return }
    if st.dead { LS.remove(FSV_KEY); return }
    let c = CFG
    let d: [String: Any] = ["v": 1, "t": dateNow(), "seed": SEED, "map": MAPKEY, "aci": ACI,
        "cfg": ["dep": c.dep, "dst": c.dst, "free": (c.free || c.fb != 0) ? 1 : 0, "ring": c.ring, "st": c.st, "gate": c.gate, "dgate": c.dgate] as [String: Any],
        "s": migDumpFS(st), "a": migDumpAP(ap),
        "p": [P.position.x, P.position.y, P.position.z], "q": [P.quaternion.x, P.quaternion.y, P.quaternion.z, P.quaternion.w],
        "m": MONEY]
    LS.set(FSV_KEY, jsonStringify(d))
}
private func fsvLoad() -> [String: Any]? {
    guard let s = LS.get(FSV_KEY), let d = jsonParse(s) as? [String: Any], fsvNum(d["v"]) == 1, let t = fsvNum(d["t"]), dateNow() - t < 14 * 864e5,
          let p = d["p"] as? [Any], p.count > 0, p.allSatisfy({ (fsvNum($0) ?? .nan).isFinite }) else { return nil }
    return d
}
private func fsvAgo(_ t: Double) -> String {
    let m = Swift.max(1, jsRound((dateNow() - t) / 6e4))
    return m < 60 ? jsNumberString(m) + "분 전" : m < 1440 ? jsNumberString(jsRound(m / 60)) + "시간 전" : jsNumberString(jsRound(m / 1440)) + "일 전"
}
private func fsvBtn() {
    guard let home = document.querySelector("#menu [data-pg=\"home\"]"), document.getElementById("mResume") == nil, let d = fsvLoad() else { return }
    let b = document.createElement("button"); b.id = "mResume"; b.textContent = "저장한 비행 이어하기 · " + fsvAgo(fsvNum(d["t"]) ?? 0)
    b.onclick = { _ in
        LS.set("sim_ac", jsNumberString(fsvNum(d["aci"]) ?? 0)); LS.set("sim_map", (d["map"] as? String) ?? "")
        SS.set("sim_resume", "1"); SS.set("sim_nav", "?seed=" + jsNumberString(fsvNum(d["seed"]) ?? 0) + "&size=" + ((d["map"] as? String) ?? ""))
        AppLifecycle.reload()
    }
    home.insertBefore(b, home.querySelector("[data-go]"))
}

func ext89s_initFlightSave() {
    if rxT("[?&]nosave", Query.search) || st == nil || P == nil { return }
    setInterval({ fsvSave() }, 5000); addEventListener("pagehide") { _ in fsvSave() }
    document.addEventListener("visibilitychange") { _ in if document.visibilityHidden { fsvSave() } }
    fsvBtn(); setInterval({ fsvBtn() }, 1500)
    /* ---------- 다시 열린 뒤 자동 시작 + 상태 복원 ---------- */
    let want = SS.get("sim_resume") == "1"; SS.remove("sim_resume")
    if want, let d = fsvLoad() {
        let c = (d["cfg"] as? [String: Any]) ?? [:]
        func set(_ id: String, _ v: Any?) { if let e = document.getElementById(id), let v = v { e.value = (v as? String) ?? jsNumberString(fsvNum(v) ?? 0) } }
        func go() {
            let free = (fsvNum(c["free"]) ?? 0) != 0
            set("mFree", c["dep"]); set("mDep", c["dep"]); set("mSt", c["st"]); set("pSt", c["st"]); set("mG", c["gate"]); set("pG", c["gate"]); set("pG2", c["dgate"]); set("mDst", c["dst"]); set("mRing", c["ring"])
            loadStart(free)
            var n = 0; var tid: TimerID? = nil
            tid = setInterval({
                n += 1; if n > 4000 { clearInterval(tid!); return }
                if !fsvFlying() { return }
                clearInterval(tid!); print("[save] 시작 감지, 복원 대기")
                setTimeout({
                    migPutFS(st, (d["s"] as? [String: Any]) ?? [:]); migPutAP(ap, (d["a"] as? [String: Any]) ?? [:])
                    if let p = d["p"] as? [Any], p.count >= 3 { P.position.set(fsvNum(p[0]) ?? 0, fsvNum(p[1]) ?? 0, fsvNum(p[2]) ?? 0) }
                    if let q = d["q"] as? [Any], q.count >= 4, q.allSatisfy({ (fsvNum($0) ?? .nan).isFinite }) { P.quaternion.set(fsvNum(q[0])!, fsvNum(q[1])!, fsvNum(q[2])!, fsvNum(q[3])!) }
                    if let m = fsvNum(d["m"]) { MONEY = m }
                    print("[save] 복원 적용 fuel=" + jsNumberString(st.fuel) + " x=" + jsNumberString(P.position.x)); toast("저장한 비행을 이어서 시작했어요", "")
                }, 1500)
            }, 300)
        }
        addEventListener("sim-ready") { _ in setTimeout({ go() }, 800) }
    }
    print("[save] 비행 이어하기")
}
