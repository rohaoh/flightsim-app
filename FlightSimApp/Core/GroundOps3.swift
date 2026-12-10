// 09-loop-groundops-tablet.js (5/?): 자동 점검(autoSys), svcOps, 외부 점검(점검원 2명)
import Foundation

final class AsInfo { var ph = "", done: [String: Bool] = [:], t = 1.0, air = 0.0 }

// 조종석이 아닌 시점: 비행 단계별 시스템 점검을 한 항목씩 자동 수행. 한 번 한 항목은 다시 건드리지 않아 수동 조작이 유지된다
func autoSys(_ dt: Double) {
    if st == nil || st.dead || st.ej { return }
    if st.as == nil { st.as = AsInfo() }; let A = st.as!
    let kt = st.ias * 1.944, vy = st.v.y, agl = P.position.y - Swift.max(0, terrain(P.position.x, P.position.z))
    var ph = A.ph
    if st.air {
        A.air = 1
        if vy > 3 && st.thr > 0.6 && agl > 30 { ph = "climb" } else if vy < -2 && agl < 500 && kt < 260 { ph = "appr" } else if ph != "climb" && ph != "appr" { ph = "cruise" }
    } else {
        if A.air != 0 && (st.pb != nil || (st.v.length() < 4 && st.thr > 0.3 && st.rev == 0)) { A.air = 0 }
        ph = A.air != 0 ? "post" : "pre"
    }
    if ph != A.ph { A.ph = ph; A.done = [:]; A.t = 1 }
    if ASYS == 0 || cm == 1 { return }; A.t -= dt; if A.t > 0 { return }
    let eng = (ENBK[0] == 0 || st.cut[0] == 0) && (ENBK[1] == 0 || st.cut[1] == 0)
    var L: [(String, Bool, () -> Void, String)] = []
    func add(_ k: String, _ need: Bool, _ fn: @escaping () -> Void, _ msg: String) { if A.done[k] != true { L.append((k, need, fn, msg)) } }
    func flapTo(_ n: Double, _ up: Bool) { let k = "f" + jsNumberString(n); add(k, up ? st.flap < n : st.flap > n, { st.flap = n }, "플랩 " + (n != 0 ? jsNumberString(n) : "수납")) }
    func spl() { add("spl", st.spl > 0, { st.spl = 0 }, "에어브레이크 수납") }
    if ph == "pre" {
        add("bat", !(APU.b1 != 0 && APU.b2 != 0), { APU.b1 = 1; APU.b2 = 1 }, "BAT 1·2 ON"); add("lt", LSW.auto == 0, { LSW.auto = 1 }, "기체 조명 AUTO")
        add("trim", abs(st.trim) > 0.01, { st.trim = 0 }, "트림 중립"); spl(); add("rev", st.rev != 0, { st.rev = 0 }, "역추진 OFF")
        if eng { add("apu", APU.am != 0 || APU.bl != 0 || APU.ag != 0, { APU.am = 0; APU.as = 0; APU.bl = 0; APU.ag = 0 }, "APU OFF (엔진 전원 사용)"); if st.v.length() < 20 && st.flap == 0 { flapTo(1, true) } }
    } else if ph == "climb" {
        add("gear", st.gt != 0, { gear() }, "기어 올림"); spl(); if ap.appr == 0 { if kt > 180 { flapTo(1, false) }; if kt > 200 && agl > 150 { flapTo(0, false) } }
    } else if ph == "appr" && ap.appr == 0 {
        if kt < 230 { flapTo(1, true) }; if kt < 200 { flapTo(2, true) }; if kt < 170 && agl < 300 { flapTo(3, true); add("gear", st.gt == 0, { gear() }, "기어 내림") }
    } else if ph == "post" && kt < 40 {
        spl(); add("rev", st.rev != 0, { st.rev = 0 }, "역추진 OFF"); flapTo(0, false)
    }
    for (k, need, fn, msg) in L {
        if !need { if k.first! != "f" && k != "apu" { A.done[k] = true }; continue }
        A.done[k] = true; fn(); if k != "gear" { toast("자동 점검 · " + msg, "g") }; A.t = 1.2; return
    }
    if ph == "pre" && eng && A.done["ok"] != true { A.done["ok"] = true; toast("자동 점검 완료 — 이륙 준비 상태", "g") }; A.t = 0.5
}
func core09_initAsysButton() {
    if let tb = document.getElementById("tb") {
        let b = document.createElement("button")
        let u: () -> Void = { b.textContent = "자동점검 " + (ASYS != 0 ? "ON" : "OFF"); _ = b.classList.toggle("on", ASYS != 0) }
        b.title = "조종석이 아닌 시점에서 시스템 점검 자동 수행"; b.onclick = { _ in ASYS ^= 1; LS.set("sim_asys", String(ASYS)); u(); toast("자동 점검 " + (ASYS != 0 ? "ON" : "OFF"), ASYS != 0 ? "g" : "") }; u(); tb.appendChild(b)
    }
}
var svxTick: ((Double) -> Void)? = nil
var svcOpsHook: (Double) -> Void = { dt in svcOpsBase(dt) }
func svcOps(_ dt: Double) { svcOpsHook(dt) }
func svcOpsBase(_ dt: Double) {
    if st == nil { return }
    autoSys(dt); paxWin(dt)
    WOPU.value = CABIN.max != 0 ? Swift.min(1, jsD(WOPU.value) + dt / 10) : 0.0; obsScan(); acDoorTick(dt); crtTick(dt); pplTick(dt); vehReset()
    if st.dead || st.air || st.ej { inspOff?() } else { inspTick(dt) }
    VK.blink(); VK.roll(GVG); VK.roll(CVG); VK.roll(LVG); VK.roll(FVG)
    if st.dead || st.air || st.ej { if CHS.on != 0 || GPS.ph >= 0 || CLN.ph >= 0 || (SVX != nil && (SVX!.cat.ph >= 0 || SVX!.bag.ph >= 0)) { svcClear() }; return }
    WMAXU.value = CABIN.max; chTick(dt); gpuTick(dt); autoStart(dt); extStart(dt); clTick(dt); svxTick?(dt)
}

// --- 외부 점검 (형광 조끼 점검원 2명이 비행기 한 바퀴) ---
final class InspPt { var x: Double, f: Double, n: String?, fn: (() -> (String, String))?, look: [Double]
    init(_ x: Double, _ f: Double, _ n: String?, _ fn: (() -> (String, String))?, _ look: [Double]) { self.x = x; self.f = f; self.n = n; self.fn = fn; self.look = look } }
final class InspT { var ph = -1.0, t = 0.0, i = 0, R = V3(), F = V3(), res: [(String, String, String)] = [], path: [InspPt] = [], pos: [V3] = [], trail: [V3] = [], st = 0.0 }
let INSP = InspT()
var inspWho: [PersonGroup]? = nil
func inspCrew() -> [PersonGroup] { if let w = inspWho { return w }; inspWho = [mkPerson(["vest": 0xccff00, "helmet": 0xffffff, "pad": 1]), mkPerson(["vest": 0xccff00, "helmet": 0x2563eb])]; return inspWho! }
func inspOffFn() { INSP.ph = -1; if let w = inspWho { w.forEach { $0.visible = false } } }
func inspP2(_ x: Double, _ f: Double) -> V3 { return V3(P.position.x + INSP.R.x * x + INSP.F.x * f, gnd(), P.position.z + INSP.R.z * x + INSP.F.z * f) }
func inspEng(_ i: Int) -> (String, String) { return st.edead[i] != 0 ? ("bad", "파손") : st.fire[i] > 0 ? ("bad", "화재 흔적") : st.cut[i] == 0 ? ("warn", "작동 중 — 흡입구 접근 없이 원거리 확인") : ("ok", "팬 블레이드·카울 이상 없음") }
func inspWing(_ i: Int) -> (String, String) { return st.wing[i] != 0 ? ("ok", "앞전·조종면·항법등 이상 없음") : ("bad", "날개 파손") }
func inspCall() {
    if st == nil || st.dead || st.air || st.ej { return }; let IN = INSP
    if IN.ph >= 0 { toast("외부 점검이 이미 진행 중이에요", "w"); return }; if st.pb != nil || st.v.length() > 1 { toast("정지한 상태에서 점검할 수 있어요", "w"); return }
    let R = V3(1, 0, 0).applyQuaternion(P.quaternion), F = V3(0, 0, -1).applyQuaternion(P.quaternion); R.y = 0; F.y = 0; R.normalize(); F.normalize()
    let g = gp0(), k = ts(), L = g.ng / 13; P.updateMatrixWorld(true); var W = 0.0
    do { let t = Box3().setFromObject(wingG.count > 1 ? wingG[1] : wingG[0]); for x in [t.min.x, t.max.x] { for z in [t.min.z, t.max.z] { W = Swift.max(W, abs((x - P.position.x) * R.x + (z - P.position.z) * R.z)) } } }
    W = cl(W + 1, 12 * k, 30 * k)
    IN.ph = 0; IN.t = 0; IN.i = 0; IN.R = R; IN.F = F; IN.res = []
    func pt(_ x: Double, _ f: Double, _ n: String?, _ fn: (() -> (String, String))?, _ look: [Double]) -> InspPt { return InspPt(x * k, f * L, n, fn, look) }
    IN.path = [pt(5, 21, nil, nil, [0, 0]), pt(2.6, 15.5, "앞바퀴·노즈 기어", { st.gt != 0 ? ("ok", "타이어 마모·스트럿 정상, 고임목 확인") : ("bad", "기어 수납 상태") }, [0, 13]),
        pt(0, 24, "레이돔·피토관", { ("ok", "손상 · 막힘 없음") }, [0, 18]), pt(-5, 21, nil, nil, [0, 0]), pt(-10, 11, "1번 엔진", { inspEng(0) }, [-8, 2]),
        InspPt(-W, 1 * L, "좌측 날개", { inspWing(0) }, [-8 * k, -1]), InspPt(-W, -12 * L, "좌측 주 기어·브레이크", { st.gt != 0 ? ("ok", "타이어·브레이크 마모 한도 이내") : ("bad", "기어 이상") }, [-4 * k, -3 * L]),
        pt(-9, -26, nil, nil, [0, 0]), pt(0, -27, "꼬리 날개·APU 배기구", { st.tail != 0 ? ("ok", "수평·수직 안정판 정상") : ("bad", "꼬리 파손") }, [0, -17]),
        pt(8, -24, "객실문·화물칸·서비스 패널", {
            let o: [String] = [ACD.cargo != 0 ? "화물칸" : "", ACD.cater != 0 ? "후방 문(좌)" : "", ACD.clean != 0 ? "후방 문(우)" : "", ACD.waste != 0 ? "오수 패널" : "", ACD.gpu != 0 ? "외부전원 패널" : "", ACD.fuel != 0 ? "연료 패널" : ""].filter { !$0.isEmpty }
            return !o.isEmpty ? ("warn", "열림: " + o.joined(separator: ", ") + " (작업 중)") : ("ok", "모두 닫힘·잠김")
        }, [0, -10]),
        InspPt(W, -12 * L, "우측 주 기어·브레이크", { st.gt != 0 ? ("ok", "타이어·브레이크 정상, 유압 누설 없음") : ("bad", "기어 이상") }, [4 * k, -3 * L]), InspPt(W, 1 * L, "우측 날개", { inspWing(1) }, [8 * k, -1]),
        pt(12, 14, "2번 엔진 (거리 유지)", { inspEng(1) }, [8, 2]), pt(5, 19, nil, nil, [0, 0])]
    let s = IN.path[0]; IN.pos = [inspP2(s.x, s.f), inspP2(s.x + 1.1, s.f + 0.6)]; IN.trail = [IN.pos[0].clone()]; inspCrew().enumerated().forEach { (i, w) in w.position.copy(IN.pos[i]); w.visible = true }; toast("점검원 2명이 외부 점검을 시작해요", "g")
}
// 차량을 만나면 바깥으로 비켜 걷는다
@discardableResult func inspDodge(_ p: V3) -> V3 {
    for g in VEH {
        if !g.visible { continue }; let o = obb(g), dx = p.x - o.x, dz = p.z - o.z, a = dx * o.ax[0] + dz * o.ax[1], b = dx * o.az[0] + dz * o.az[1], ex = o.hx + 0.7, ez = o.hz + 0.7
        if abs(a) < ex && abs(b) < ez {
            if ex - abs(a) < ez - abs(b) { let d = (jsSign(a) != 0 ? jsSign(a) : 1) * ex - a; p.x += o.ax[0] * d; p.z += o.ax[1] * d }
            else { let d = (jsSign(b) != 0 ? jsSign(b) : 1) * ez - b; p.x += o.az[0] * d; p.z += o.az[1] * d }
        }
    }
    return p
}
func inspReport() {
    let IN = INSP
    let bad = IN.res.filter { $0.1 == "bad" }.count, wn = IN.res.filter { $0.1 == "warn" }.count, extra: [(String, String, String)] = [("연료", st.fsys && st.fuel < FMAX * 0.2 ? "warn" : "ok", st.fsys ? jsNumberString(jsRound(st.fuel / FMAX * 100)) + "%" : "무한"), ("오물통", TK.w > 0.7 ? "warn" : "ok", jsNumberString(jsRound(TK.w * 100)) + "%")]
    if let old = document.getElementById("insR") { old.remove() }; let d = document.createElement("div"); d.id = "insR"; d.style.cssText = "position:fixed;left:50%;top:50%;transform:translate(-50%,-50%);z-index:60;width:min(92vw,440px);max-height:78vh;overflow:auto;background:#10171df2;color:#fff;border:1px solid #ffffff35;border-radius:14px;padding:14px;font-size:13px;line-height:1.45"
    let h = document.createElement("b"); h.style["fontSize"] = "16px"; h.textContent = "외부 점검 결과 — " + (bad != 0 ? "결함 " + String(bad) + "건 (운항 불가)" : wn != 0 ? "주의 " + String(wn) + "건" : "이상 없음 (운항 가능)"); d.appendChild(h)
    for (n, c, t) in IN.res + extra { let r = document.createElement("div"); r.style.cssText = "padding:5px 0;border-bottom:1px solid #ffffff18"; r.textContent = (c == "ok" ? "✅ " : c == "warn" ? "⚠️ " : "❌ ") + n + " — " + t; d.appendChild(r) }
    let b = document.createElement("button"); b.textContent = "닫기"; b.style.cssText = "margin-top:10px;width:100%;justify-content:center"; b.onclick = { _ in d.remove() }; d.appendChild(b); document.body.appendChild(d)
}
func inspTick(_ dt: Double) {
    let IN = INSP; if IN.ph < 0 { return }
    if st.pb != nil || st.v.length() > 2 { inspOffFn(); toast("기체가 움직여서 점검을 중단했어요", "w"); return }
    let W2 = inspCrew()
    if IN.ph == 0 {
        let c = IN.path[IN.i], T = inspP2(c.x, c.f), p = IN.pos[0]
        if IN.t > 0 {
            IN.t -= dt; let l = inspP2(c.look[0], c.look[1]); W2.enumerated().forEach { (i, w) in face(w, l.x - w.position.x, l.z - w.position.z); w.p.reach = i != 0 && IN.t < 1.7 && IN.t > 0.7 ? 0.55 : 0 }
            if IN.t <= 0 { W2.forEach { $0.p.reach = 0 }; IN.i += 1 }
        } else {
            let dx = T.x - p.x, dz = T.z - p.z, d = hypot(dx, dz, 0), m = Swift.min(d, 2.7 * dt); if d > 0.01 { p.x += dx / d * m; p.z += dz / d * m }; IN.st = IN.st + dt
            if d < 0.6 || IN.st > 25 { IN.st = 0; if let n = c.n { let r = c.fn!(); IN.res.append((n, r.0, r.1)); toast("점검 " + n + ": " + r.1, r.0 == "ok" ? "g" : "w"); IN.t = 2.4 } else { IN.i += 1 } }
        }
        if IN.i >= IN.path.count { IN.ph = 1; IN.t = 0; inspReport() }
        let v = inspDodge(p.clone()), last = IN.trail[IN.trail.count - 1]
        if last.distanceTo(v) > 0.15 { IN.trail.append(v.clone()); if IN.trail.count > 12 { IN.trail.removeFirst() } }
        let a = W2[0], b = W2[1]
        func mv(_ w: PersonGroup, _ to: V3) {
            let dx = to.x - w.position.x, dz = to.z - w.position.z, d = hypot(dx, dz, 0)
            if d > 0.03 { let m = Swift.min(d, 3.4 * dt); w.position.x += dx / d * m; w.position.z += dz / d * m; if IN.t <= 0 { face(w, dx, dz) } }; w.position.y = gnd()
        }
        mv(a, v); mv(b, inspDodge(IN.trail[0].clone().addScaledVector(IN.R, 0.5)))
    } else { IN.t += dt; if IN.t > 4 { inspOffFn() } }
}
func core09_initInspect() {
    inspOff = inspOffFn
    let q = document.getElementById("fsp"), tb = DOM("tb")
    for par in [q, tb] { if let par = par { let b = document.createElement("button"); b.textContent = par === q ? "외부 점검 (점검원 2명)" : "점검"; b.title = "외부 점검"; b.onclick = { _ in snd.initAudio(); inspCall() }; par.appendChild(b) } }
}
