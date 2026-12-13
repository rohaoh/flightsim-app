// 09-loop-groundops-tablet.js (13/?): 저장/불러오기(sv/ld), 초기화 시퀀스, 메인 루프(loop), 메뉴(menuPage/menuOpen/menuStart)
import Foundation

func svBase() {
    // try{localStorage.setItem('sim_save', JSON.stringify({...}))}catch(e){}
    let f = FMK.map { v -> String in jsNumberString(Double(toFixed(v, 3)) ?? 0) }.joined(separator: ",")
    let c = "{\"dep\":" + String(CFG.dep) + ",\"dst\":" + String(CFG.dst) + ",\"free\":" + (CFG.free || CFG.fb != 0 ? "1" : "0") + ",\"ring\":" + String(CFG.ring) + ",\"st\":\"" + CFG.st + "\",\"gate\":" + jsNumberString(CFG.gate) + ",\"dgate\":" + jsNumberString(CFG.dgate) + "}"
    LS.set("sim_save", "{\"v\":1,\"m\":" + jsNumberString(MONEY) + ",\"t\":[" + TOT.map { jsNumberString($0) }.joined(separator: ",") + "],\"f\":[" + f + "],\"c\":" + c + "}")
    DOM("tbmo").textContent = (MONEY < 0 ? "−" : "") + "$" + toLocale(abs(MONEY))
    DOM("tbmo").style["color"] = MONEY < 0 ? "#f87171" : ""
    if MONEY < 0 && NEG == 0 { NEG = 1; toast("잔액 부족! 마이너스 $" + toLocale(abs(MONEY)), "w") } else if MONEY >= 0 { NEG = 0 }
}
var sv: () -> Void = { svBase() }

func ldBase() {
    if let raw = LS.get("sim_save"), let data = raw.data(using: .utf8), let any = try? JSONSerialization.jsonObject(with: data), let d = any as? [String: Any] {
        if let m = d["m"] as? Double, m.isFinite { MONEY = jsRound(m) } else { MONEY = 0 }
        if let t = d["t"] as? [Double], !t.isEmpty { TOT = t } else { TOT = [0, 0] }
        if let fl = d["f"] as? [Any], fl.count == FMK.count { for (i, v) in fl.enumerated() { let n = (v as? Double) ?? 0; FMK[i] = cl(n != 0 && !n.isNaN ? n : 1, 0.7, 1.45) } }
        if let c = d["c"] as? [String: Any] {
            if let v = c["dep"] as? Double { CFG.dep = Int(v) }; if let v = c["dst"] as? Double { CFG.dst = Int(v) }
            if let v = c["free"] as? Double { CFG.free = v != 0 }; if let v = c["ring"] as? Double { CFG.ring = Int(v) }
            if let v = c["st"] as? String { CFG.st = v }; if let v = c["gate"] as? Double { CFG.gate = v }; if let v = c["dgate"] as? Double { CFG.dgate = v }
        }
    } else { MONEY = 1000000; sv() }
    DOM("tbmo").textContent = "$" + toLocale(MONEY)
}
var ld: () -> Void = { ldBase() }

var last = performanceNow(), fr = 0, acc = 0.0
var inMenu = 1
var loading = 0
var acTick: ((Double) -> Void)? = nil
var taxiGuideFrame: (() -> Void)? = nil

func nowHours() -> Double {
    let c = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
    return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60 + Double(c.second ?? 0) / 3600
}

func loopCore(_ t: Double) {
    requestAnimationFrame { loop(performanceNow()) }
    var q0 = (t - last) / 1000; if q0.isNaN || q0 == 0 { q0 = 0.016 }
    let raw = Swift.min(0.05, q0); last = t
    DPRtick()
    let dt = slow != 0 ? raw * 0.25 : raw * ff
    tPump(inMenu != 0 || loading != 0 ? 14 : raw > 0.028 ? 1 : 3.5)
    acTick?(t)
    if (fr & 3) == 0 { treeVis() }
    if inMenu == 0 && loading == 0 && (fr % 90) == 45 { tFocus(P.position.x, P.position.z) }
    if inMenu != 0 {
        let rw = RW[0], a = t * 0.00004
        camProj(55, 1)
        if SKT.real != 0 && performanceNow() - SKT.t > 8000 { SKT.t = performanceNow(); skyTime(nowHours()) }
        GLM.uniforms["uA"]!.value = NI
        GLM.uniforms["uS"]!.value = Double(R.domElementHeight) / (2 * tan(C.fov * Double.pi / 360))
        GLO.visible = NI > 0.02; GLD.visible = NI < 0.55
        GLMD.uniforms["uA"]!.value = Swift.max(0, 0.65 - NI); GLMD.uniforms["uS"]!.value = GLM.uniforms["uS"]!.value
        C.up.set(0, 1, 0); C.position.set(rw.x + sin(a) * 620, rw.el + 230, rw.z + 500 + cos(a) * 620); C.lookAt(rw.x, rw.el, rw.z + 350)
        dome.position.copy(C.position); ocean.position.set(rw.x, -0.04, rw.z)
        sunL.target.position.set(rw.x, rw.el, rw.z + 500); sunL.position.copy(sunL.target.position).addScaledVector(SUND, 1700); sunL.target.updateMatrixWorld()
        let tv = t * 0.001; (ocean.material as! ShaderMaterial).uniforms["t"]!.value = tv; TU.value = tv
        carsTick(t * 0.001)
        if acOn == 0 { R.render(S, C) }
        return
    }
    if ap.on != 0 { THT = nil }
    if let th = THT, !st.dead {
        let d = th - st.thr, r = 0.25 * dt; st.td = [0, 0]
        if abs(d) <= r { st.thr = th; THT = nil } else { st.thr += jsSign(d) * r }
    }
    acc += dt
    while acc >= 1.0 / 120 { if !st.dead { step(1.0 / 120) }; acc -= 1.0 / 120 }
    for q in surf {
        let el = -cl(ctl.p + st.trim, -1, 1) * 0.65
        let a: Double = q.kind == "flap" ? st.fp * 0.23 : q.kind == "spoil" ? -st.sp * 0.85 - Swift.max(0, q.side * ctl.r) * 0.45 : q.kind == "ail" ? -q.side * ctl.r * 0.45 : q.kind == "rud" ? -cl(ctl.y + (st.air ? 0 : ctl.r * 0.7), -1, 1) * 0.7 : el
        if let ax = q.ax {
            q.h.quaternion.setFromAxisAngle(ax, a)
            if q.kind == "flap" { q.h.position.set(q.p!.x, q.p!.y - st.fp * 0.035, q.p!.z + st.fp * 0.13) }
        } else { q.h.rotation.x = a }
    }
    ltUpd(t)
    st.gd += jsSign(st.gt - st.gd) * Swift.min(abs(st.gt - st.gd), dt * GEAR_RATE); gearAnim(dt); gearG.visible = st.gd > 0.03 && !st.dead
    if let g0 = gearG.children.first { g0.rotation.y = (!st.air && !st.dead) ? -cl(ctl.y + ctl.r * 0.9, -1, 1) * 0.6 : 0 }
    do {
        let on = !st.air && !st.dead, br = on && st.brake != 0 && st.v.length() > 3 ? 0.06 : 0.0, tr = on ? cl(st.wy * st.v.length() * 0.012, -0.08, 0.08) : 0.0
        for (i, w) in st.sus.enumerated() {
            let goal = on ? 0.12 + (i == 0 ? br : -br / 2) + (i == 1 ? tr : i == 2 ? -tr : 0) : -0.08
            w.v += ((goal - w.x) * 70 - w.v * 11) * dt; w.x = cl(w.x + w.v * dt, -0.12, 0.38)
            if on && st.v.length() < 0.35 { w.v = 0; w.x += (goal - w.x) * Swift.min(1, dt * 12) }
            gearG.children[i].position.y = -0.95 + w.x
        }
        let sm = st.sus.map { on ? $0.x - 0.12 : 0.0 }, n = sm[0], l = sm[1], r = sm[2]
        mdl.position.y = -(n + l + r) * 0.6; mdl.rotation.set(-n * 0.06 + (l + r) * 0.03, 0, (r - l) * 0.09)
    }
    fx(dt); ffTick(dt); mis(dt); gateTick(dt); taxiGuideFrame?(); fuelOps(dt); svcOps(dt); camU(raw)
    if !st.dead {
        for e in engO {
            if e.dead != 0 { continue }
            let i = e.bank, run = st.cut[i] == 0 && ew(i) != 0, th = Swift.max(0, (st.n1[i] - 0.2) / 0.8)
            e.fan.rotation.z += st.n1[i] * 40 * dt
            do {
                let ag = st.n1[i] * 40 * dt, bl = cl((ag - 0.05) / 0.2, 0, 1)
                e.fm.opacity = 1 - 0.82 * bl; e.blur.visible = bl > 0.01; e.blur.material.opacity = bl * 0.8; e.blur.rotation.z -= ag * 0.35
            }
            e.flame.visible = run && th > 0.12
            if e.flame.visible { e.flame.scale.set(0.7 + th * 0.5, 0.7 + th * 0.5, 0.5 + th * 1.3 + rnd01() * 0.15) }
        }
    }
    for r in radars { r.rotation.y += dt * 1.4 }
    (dome.userData["U"] as! [String: UniformValue])["tm"]!.value = t * 0.00001
    dome.position.copy(C.position); ocean.position.set(P.position.x, -0.04, P.position.z)
    let tv = performanceNow() * 0.001; (ocean.material as! ShaderMaterial).uniforms["t"]!.value = tv; TU.value = tv
    GLM.uniforms["uA"]!.value = NI
    GLM.uniforms["uS"]!.value = Double(R.domElementHeight) / (2 * tan(C.fov * Double.pi / 360))
    GLO.visible = NI > 0.02; GLD.visible = NI < 0.55
    GLMD.uniforms["uA"]!.value = Swift.max(0, 0.65 - NI); GLMD.uniforms["uS"]!.value = GLM.uniforms["uS"]!.value
    if SKT.real != 0 && performanceNow() - SKT.t > 8000 { SKT.t = performanceNow(); skyTime(nowHours()) }
    do {
        let gh = Swift.max(0, terrain(P.position.x, P.position.z)), a = Swift.max(0, P.position.y - gh), sy = Swift.max(0.22, SUND.y)
        let len = Swift.min(a / sy, 2200), hz = cl(280 + len * 0.5, 280, 1100)
        T1.copy(P.position).addScaledVector(SUND, -len * 0.5); sunL.target.position.copy(T1); sunL.position.copy(T1).addScaledVector(SUND, 1700); sunL.target.updateMatrixWorld()
        let sc = sunL.shadow!.camera as! OrthographicCamera
        if abs(sc.right - hz) > 10 { sc.left = -hz; sc.right = hz; sc.top = hz; sc.bottom = -hz; sc.updateProjectionMatrix() }
        let sx = P.position.x - SUND.x / sy * a, sz = P.position.z - SUND.z / sy * a, g2 = Swift.max(0, terrain(sx, sz))
        shadow.position.set(sx, g2 + 0.15, sz); shadow.rotation.y = E.y; shadow.scale.setScalar(36 + a * 0.03)
        (shadow as! Mesh).material.opacity = st.dead ? 0 : cl(1 - a / 450, 0, 1) * (a < 120 ? 0.3 + 0.7 * a / 120 : 1) * 0.5
    }
    fr += 1
    if fr % 2 == 0 { hud() }; if fr % 12 == 0 { ui() }; if fr % 3 == 0 { papiTick() }
    ckUpdate(raw, fr); carsTick(t * 0.001); ckRender(); hudDraw()
}
var loop: (Double) -> Void = { t in loopCore(t) }

var mBusy = 0
func menuPage(_ n: String, _ anim: Bool = false) {
    let all = document.querySelectorAll("#menu [data-pg]"), cur = all.first { !$0.hidden }, next = all.first { $0.dataset["pg"] == n }
    func swap() {
        all.forEach { $0.hidden = $0 !== next }
        DOM("logo").hidden = n != "home"
    }
    guard anim, let cur = cur else { swap(); return }
    if mBusy != 0 || cur === next { return }
    mBusy = 1; let d = n == "home" ? -1.0 : 1.0
    func x(_ v: Double) -> String { return "translateX(" + jsNumberString(v * d) + "px)" }
    let out = cur.animate([["opacity": 1.0, "transform": x(0)], ["opacity": 0.0, "transform": x(-90)]], duration: 200, easing: "ease-in", fill: "forwards")
    out.onfinish = {
        swap(); out.cancel()
        let a2 = next!.animate([["opacity": 0.0, "transform": x(90)], ["opacity": 1.0, "transform": x(0)]], duration: 350, easing: "cubic-bezier(.2,.8,.2,1)")
        a2.onfinish = { mBusy = 0 }
    }
}
func menuOpenBase() {
    ckGlareHide(); inMenu = 1; document.body.classList.add("inmenu"); DOM("menu").hidden = false; DOM("msg").style["display"] = "none"; menuPage("home")
    speechSynthesis.cancel(); snd.setMute(true)
}
var menuOpen: () -> Void = { menuOpenBase() }
func menuStartBase(_ free: Bool) {
    CFG.dep = Int(Double(DOM(free ? "mFree" : "mDep").value) ?? 0); CFG.st = DOM(free ? "mSt" : "pSt").value
    let g0 = Double(DOM(free ? "mG" : "pG").value) ?? 0; CFG.gate = g0.isNaN ? 0 : g0
    if !free { let g1 = Double(DOM("pG2").value) ?? 0; CFG.dgate = g1.isNaN ? 0 : g1 }
    CFG.free = free; CFG.fb = 0
    if !free { CFG.dst = Int(Double(DOM("mDst").value) ?? 0); CFG.ring = Int(Double(DOM("mRing").value) ?? 0) } else { CFG.dst = (CFG.dep + 1) % RW.count }
    inMenu = 0; document.body.classList.remove("inmenu"); DOM("menu").hidden = true; snd.initAudio(); snd.setMute(DOM("tbm").dataset["ic"] == "mute")
    acc = 0; gyro.ready = false; reset(CFG.st == "air"); bkInit(free)
    if free && CFG.st == "rwy" { toast("자유 비행 — B 브레이크 해제 → R 스로틀", "g") }
}
var menuStart: (Bool) -> Void = { menuStartBase($0) }

let TIPS = ["B로 브레이크를 풀고 R로 스로틀을 올리면 출발해요", "약 145kt에서 S(↓)로 기수를 들면 이륙해요", "이륙한 뒤에는 G로 기어를 올려요", "착륙 전에는 G로 기어, V로 플랩을 내려요", "P를 누르면 오토파일럿이 고도·방향·속도를 유지해요", "C로 시점을 바꿀 수 있어요", "자이로 버튼을 탭하면 켜고 끌 수 있고, 길게 누르면 중립 자세를 다시 잡아요", "H를 누르면 조작 안내가 열려요"]

/// 원본 09 의 최상위 실행부 (함수 선언 사이에 있던 문장들) - 순서 유지
func core09_initLoop() {
    setInterval({
        for i in 0..<FMK.count {
            let r: Double = rnd01(), f: Double = FMK[i]
            let a: Double = f * (1 + (r - 0.5) * 0.16)
            FMK[i] = cl(a + (1 - f) * 0.05, 0.7, 1.45)
        }
    }, 30000)
    for i in 0..<FMK.count { FMK[i] = 0.85 + rnd01() * 0.4 }
    uiInit(); setSky(0); last = performanceNow(); fr = 0; acc = 0; ld(); reset(false)
    DOM("tbmo").onclick = { _ in sv(); toast("진행 상황 저장됨 · 잔액 $" + toLocale(MONEY), "g") }
    setInterval({ sv() }, 4000)
    addEventListener("pagehide") { _ in sv() }
    document.addEventListener("visibilitychange") { _ in if document.visibilityHidden { sv() } }
    inMenu = 1; R.domElement.classList.add("gl")
    for id in ["mFree", "mDep", "mDst"] { for (i, r) in RW.enumerated() { DOM(id).add(Option(r.name, i)) } }
    DOM("mDst").value = "1"
    DOM("mDep").onchange = { _ in if DOM("mDep").value == DOM("mDst").value { DOM("mDst").value = String((Int(Double(DOM("mDep").value) ?? 0) + 1) % RW.count) } }
    DOM("mDst").onchange = { _ in if DOM("mDep").value == DOM("mDst").value { DOM("mDep").value = String((Int(Double(DOM("mDst").value) ?? 0) + 1) % RW.count) } }
    for b in document.querySelectorAll("#menu [data-go]") { b.onclick = { _ in menuPage(b.dataset["go"] ?? "", true) } }
}

