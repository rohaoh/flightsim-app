// ext/91-flightphys.js 1:1 변환
/* ===== 비행 물리 현실화 · 수상 비상착륙(Ditching) · 구명정 =====
 1) 피치: 기존엔 조종간이 기수 회전 속도를 직접 정해서, 속도가 없어도 기수가 한 바퀴 돌았다(에너지 없는 루프).
    → 받음각(AoA) 명령 방식: 조종간 = 목표 받음각. 실제 기수 회전 = 비행경로 회전(양력·중력이 만든 가속 / 속도) + 받음각 수렴.
      속도·양력이 모자라면 경로가 꺾이지 않으므로 기수도 못 들고, 꼭대기에서 실속 → 중력에 끌려 기수가 떨어진다.
 2) 롤: 여객기 최대 롤 속도(약 15~25°/s)로 제한.
 3) 구조 하중: +2.5G / -1.0G 넘으면 경고, +3.75G / -1.5G(극한 하중) 넘으면 기체 파손.
 4) 물: 바다에 닿을 때 조건(기어 업, 하강률·속도·자세)이 맞으면 수상 비상착륙 → 기체가 떠서 물 저항으로 멈춤.
    조건이 나쁘면 '땅에 부딪히는' 폭발 대신 물보라 + 기체 파손 + 침몰.
 5) 착수 후 '구명정 전개' 버튼: 비상 슬라이드 래프트가 문마다 펼쳐지고 승객(구명조끼)이 옮겨 탄다.
 기존 step/crash/reset 은 감싸서 쓰고 지우지 않는다. ?nophys 로 끄기. */
import Foundation

/// st.ditch = {t:0,stop:0,spray:0,yaw:0}
final class DitchInfo { var t = 0.0, stop = 0.0, spray = 0.0, yaw = 0.0 }

private final class RaftItem {
    let sl: Object3D, r: Object3D, door: V3, out: V3, d: Double
    init(sl: Object3D, r: Object3D, door: V3, out: V3, d: Double) { self.sl = sl; self.r = r; self.door = door; self.out = out; self.d = d }
}
private final class RaftPerson {
    let w: PersonGroup, o: RaftItem; var s = 0.0; let seat: V3
    init(w: PersonGroup, o: RaftItem, seat: V3) { self.w = w; self.o = o; self.seat = seat }
}
private final class RaftState {
    var t = 0.0, list: [RaftItem] = [], ppl: [RaftPerson] = [], need = 0, nx: Double? = nil
}

private let ph_q0 = Quaternion(), ph_dq = Quaternion(), ph_Eu = Euler(), ph_EY = Euler()
private let ph_f = V3(), ph_u = V3(), ph_nv = V3(), ph_an = V3()
private var ph_RG: Group! = nil
private var ph_RS: RaftState? = nil
private var ph_sinkRAF: TimerID? = nil
private var ph_btn: El! = nil
private var ph_lt = 0.0

private func ph_fl() -> Double { let fi = floor(st.fp); let a = Int(fi); return 0.2 + FL[a] + (FL[Swift.min(3, a + 1)] - FL[a]) * (st.fp - fi) }
private func ICO(_ d: String, _ s: Double? = nil) -> String {
    let z = jsNumberString(s ?? 18)
    return "<svg viewBox=\"0 0 24 24\" width=\"" + z + "\" height=\"" + z + "\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\">" + d + "</svg>"
}

/// window.PH 대응 (PHYS 에 붙은 함수 내보내기)
enum PH {
    static func ditchStart() { ph_ditchStart() }
    static func waterCrash(_ why: String) { ph_waterCrash(why) }
    static func raftDeploy() { ph_raftDeploy() }
}

/* ---------- 4) 물: 착수 / 침몰 ---------- */
/// 조건이 맞으면 nil(원본 true), 아니면 사유 문자열
private func ph_ditchOK() -> String? {
    let a = att(), sink = -st.v.y, vh = hypot(st.v.x, st.v.z), bk = abs(a.bk * 57.3), pi = a.pi * 57.3
    if st.gd > 0.3 { return "기어를 내린 채 착수 — 바퀴가 물에 걸려 기체 전복" }
    if sink > 6.5 { return "착수 충격 과다 (하강률 " + jsNumberString(jsRound(sink * 196.85)) + "fpm, 한계 1280fpm)" }
    if vh > 92.6 { return "너무 빠른 속도로 착수 (" + jsNumberString(jsRound(vh * 1.944)) + "kt)" }
    if bk > 16 { return "날개가 기운 채 착수 — 날개 끝이 물에 박힘" }
    if pi < -5 { return "기수부터 물에 박힘" }
    if pi > 20 { return "꼬리부터 물에 박혀 동체 파손" }
    return nil
}
private func ph_ditchStart() {
    let p = P.position; st.ditch = DitchInfo(); st.air = false; st.roll = 0; ap.on = 0; ap.appr = 0; ap.navArm = 0; st.thr = 0; st.rev = 0
    st.sink = Swift.max(0, -st.v.y); st.v.y = 0; st.cut = [1, 1]; shake = Swift.max(shake, 0.6)
    splash(p, 1.6); snd.touch(0.9)
    toast("수상 비상착륙! 기체가 물 위에 떴다 — 멈추면 구명정을 펼쳐", "w")
}
private func ph_WL() -> Double { return HB * 0.42 }
private func ph_ditchStep(_ dt: Double) {
    let d = st.ditch!, p = P.position, v = st.v, vh = hypot(v.x, v.z); d.t += dt
    // 물 저항: 속도 제곱에 비례 + 점성, 처음 몇 초는 동체가 물을 파고들어 크게 감속
    let k = 0.18 + vh * 0.012 + (d.t < 3 ? 0.35 : 0), nvh = Swift.max(0, vh - (k * vh + 0.4) * dt)
    if vh > 0.01 { v.x *= nvh / vh; v.z *= nvh / vh }
    v.y = 0; if nvh < 0.05 { v.x = 0; v.z = 0 }
    p.x += v.x * dt; p.z += v.z * dt
    let tn = performanceNow() / 1000, y0 = ph_WL() + sin(tn * 0.9) * 0.18 + sin(tn * 1.7 + 1) * 0.07 - Swift.min(1.4, d.t / 600)
    p.y += (y0 - p.y) * Swift.min(1, dt * (d.t < 1 ? 12 : 3))
    ph_EY.setFromQuaternion(P.quaternion, .YXZ)
    ph_EY.x += ((nvh > 15 ? 0.06 : 0.015) + sin(tn * 0.7) * 0.012 - ph_EY.x) * Swift.min(1, dt * 1.5)
    ph_EY.z += (sin(tn * 0.55) * 0.025 - ph_EY.z) * Swift.min(1, dt * 1.5)
    P.quaternion.setFromEuler(ph_EY)
    if nvh > 4 { d.spray -= dt; if d.spray < 0 {
        d.spray = 0.07
        let r = V3(1, 0, 0).applyQuaternion(P.quaternion)
        for s in [-1.0, 1.0] {
            let q = p.clone().addScaledVector(r, s * 4); q.y = 0.4
            let vx = r.x * s * rnd(4, 10) + v.x * 0.3
            let vy = rnd(4, 9) * Swift.min(1, nvh / 30)
            let vz = r.z * s * rnd(4, 10) + v.z * 0.3
            let life = rnd(0.8, 1.5)
            let sz = rnd(2.5, 5) * Swift.min(1.4, nvh / 25)
            em(q, V3(vx, vy, vz), life, sz, 3, 24)
        }
    } }
    if d.stop == 0 && nvh < 0.5 {
        d.stop = 1; st.landed = nil
        msg("수상 비상착륙 성공", "기체가 물 위에 멈췄다. 화면 아래 [구명정 전개]로 비상 탈출 슬라이드 래프트를 펼쳐 승객을 대피시켜라.", "y")
    }
    ph_raftUI()
}
private func ph_waterCrash(_ why: String) {
    let p = P.position.clone(); st.dead = true; st.sinkW = 1; ap.on = 0; st.thr = 0; st.cut = [1, 1]
    P.updateMatrixWorld(true); _ = P.getWorldPosition(deathPos); wreck.copy(deathPos)
    let sev = cl((st.v.length() - 20) / 60, 0, 1); shake = Swift.max(shake, 1)
    splash(p, 2.4 + sev * 1.5); snd.touch(1)
    for (i, t) in [250.0, 600.0, 1100.0].enumerated() {
        setTimeout({ splash(P.position, 1.2 + sev * 0.8 - Double(i) * 0.25) }, t)
    }
    if sev > 0.45 {
        for i in 0...1 { if st.wing[i] != 0 {
            setTimeout({ detach(wingG[i], V3(i != 0 ? 10 : -10, 3, 2), 1) }, 200 + Double(i) * 250)
        } }
    }
    let v0 = st.v.clone(); v0.y = 0; let t0 = performanceNow(); var last = t0
    let E0 = Euler().setFromQuaternion(P.quaternion, .YXZ), nose = -(0.25 + 0.35 * sev)
    clearTimeout(ph_sinkRAF)
    func sk() {
        let now = performanceNow(), dt = Swift.min(0.05, (now - last) / 1000), t = (now - t0) / 1000; last = now; if st.sinkW == 0 { return }
        v0.multiplyScalar(exp(-dt * (t < 1 ? 3.5 : 1.2))); P.position.addScaledVector(v0, dt)
        P.position.y = ph_WL() - Swift.max(0, t - 2.5) * 0.55 * (1 + sev) + (t < 2.5 ? sin(t * 3) * 0.2 : 0)
        ph_EY.set(E0.x + (nose - E0.x) * Swift.min(1, t / 14), E0.y, E0.z + (0.35 * sev) * Swift.min(1, t / 10), .YXZ); P.quaternion.setFromEuler(ph_EY)
        let rq: Double = random()
        if t > 1.5 && rq < dt * 3 {
            let ox = rnd(-6, 6), oz = rnd(-6, 6)
            let pp = P.position.clone().add(V3(ox, 0, oz)).setY(0.3)
            let vx = rnd(-1, 1), vy = rnd(1, 3), vz = rnd(-1, 1)
            em(pp, V3(vx, vy, vz), 2, rnd(1.5, 3), 3, 24)
        }
        if P.position.y > -40 { ph_sinkRAF = requestAnimationFrame { sk() } } else { P.visible = false }
    }
    sk()
    DOM("cp").style["display"] = "none"
    setTimeout({ msg("추락 (수면 충돌)", "원인: " + why + " — 기체가 물에 가라앉았다.", "r") }, 1700)
    toast("수면 충돌: " + why, "w")
}

/* ---------- 5) 구명정(슬라이드 래프트) ---------- */
private var ph_raftM: MeshStandardMaterial! = nil, ph_raftD: MeshStandardMaterial! = nil, ph_floorM: MeshStandardMaterial! = nil, ph_slideM: MeshStandardMaterial! = nil

private func ph_mkRaft() -> Group {
    let g = Group()
    let tube = Mesh(TorusGeometry(2.3, 0.38, 12, 40), ph_raftM); tube.rotation.x = Double.pi / 2; tube.scale.set(1.35, 1, 1); tube.position.y = 0.38; g.add(tube)
    let t2 = tube.clone(); t2.scale.set(1.35 * 0.98, 0.98, 0.98); t2.position.y = 1.0; g.add(t2)
    let fl0 = Mesh(CircleGeometry(2.3, 32), ph_floorM); fl0.rotation.x = -Double.pi / 2; fl0.scale.set(1.35, 1, 1); fl0.position.y = 0.12; g.add(fl0)
    // 캐노피 아치
    let arch = Mesh(TorusGeometry(1.9, 0.09, 8, 24, Double.pi), ph_raftD); arch.position.y = 1.1; g.add(arch)
    return g
}
private func ph_mkSlide(_ len: Double) -> Group {
    let g = Group(); let geo = BoxGeometry(1.8, 0.35, len); geo.translate(0, 0, len / 2); let m = Mesh(geo, ph_slideM); g.add(m)
    for s in [-1.0, 1.0] {
        let t = Mesh(CylinderGeometry(0.22, 0.22, len, 10), ph_raftM); t.rotation.x = Double.pi / 2; t.position.set(s * 0.95, 0.25, len / 2); g.add(t)
    }
    return g
}
private func ph_raftDeploy() {
    if st.ditch == nil || ph_RS != nil { return }
    P.updateMatrixWorld(true)
    let bb = Box3(); bb.setFromObject(fus)
    let inv = P.matrixWorld.clone().invert(); var c: [V3] = []
    for x in [bb.min.x, bb.max.x] { for y in [bb.min.y, bb.max.y] { for z in [bb.min.z, bb.max.z] { c.append(V3(x, y, z).applyMatrix4(inv)) } } }
    var hw = 0.0, z0 = 1e9, z1 = -1e9
    for q in c { hw = Swift.max(hw, abs(q.x)); z0 = Swift.min(z0, q.z); z1 = Swift.max(z1, q.z) }
    hw = Swift.min(hw, 3.2); if hw == 0 { hw = 2 }
    let L = z1 - z0, doors = [z0 + L * 0.14, z0 + L * 0.86]
    let rs = RaftState()
    let paxN = st.pax != 0 ? st.pax : 60
    rs.need = Int(Swift.max(8, Swift.min(48, jsRound(paxN / 6))))
    ph_RS = rs
    for dz in doors { for s in [-1.0, 1.0] {
        let door = V3(s * hw, 0.6, dz).applyMatrix4(P.matrixWorld), out = V3(s * (hw + 7), 0, dz).applyMatrix4(P.matrixWorld); out.y = 0
        let sl = ph_mkSlide(door.distanceTo(out) * 1.02); sl.position.copy(door); sl.lookAt(out); sl.scale.set(1, 1, 0.01); ph_RG.add(sl)
        let r = ph_mkRaft(); r.position.copy(out); r.rotation.y = atan2(out.x - door.x, out.z - door.z); r.scale.setScalar(0.01); ph_RG.add(r)
        let dd: Double = random() * 0.6
        rs.list.append(RaftItem(sl: sl, r: r, door: door, out: out, d: dd))
    } }
    ph_RG.visible = true; toast("구명정 전개! 승객들이 슬라이드로 대피 중", "g"); snd.click(); ph_raftUI()
}
private func ph_raftTick(_ dt: Double) {
    guard let RS = ph_RS else { return }
    RS.t += dt; let t = RS.t, tn = performanceNow() / 1000
    for (i, o) in RS.list.enumerated() {
        let k = cl((t - o.d) / 2.2, 0, 1), e = 1 - pow(1 - k, 3)
        o.sl.scale.set(1, 1, Swift.max(0.01, e)); o.r.scale.setScalar(Swift.max(0.01, cl((t - o.d - 0.5) / 2.2, 0, 1)))
        o.r.position.y = sin(tn * 1.1 + Double(i)) * 0.12 - 0.2; o.r.rotation.z = sin(tn * 0.8 + Double(i) * 2) * 0.03
    }
    // 승객 대피: 문 → 슬라이드 → 래프트
    var spawn = false
    if t > 3 && RS.ppl.count < RS.need { RS.nx = (RS.nx ?? 0) - dt; if RS.nx! < 0 { spawn = true } }
    if spawn {
        RS.nx = 0.45; let o = RS.list[RS.ppl.count % RS.list.count]
        let w = mkPerson(["vest": 0xffd21f]); S.add(w); w.position.copy(o.door)
        let sx = rnd(-1.6, 1.6), sz = rnd(-1.2, 1.2)
        RS.ppl.append(RaftPerson(w: w, o: o, seat: V3(sx, 0, sz))); PEOPLE.seen = -1
    }
    for h in RS.ppl {
        h.s = Swift.min(1, h.s + dt * 0.55); let a = h.o.door, b = h.o.out
        let tg = h.s < 1 ? a.clone().lerp(b, h.s) : b.clone().add(h.seat.clone().applyAxisAngle(V3(0, 1, 0), h.o.r.rotation.y))
        tg.y = h.s < 1 ? a.y + (b.y - a.y) * h.s : h.o.r.position.y + 0.15; h.w.position.copy(tg); h.w.rotation.y = h.o.r.rotation.y + Double.pi
    }
}
private func ph_raftClear() {
    guard let RS = ph_RS else { return }
    for h in RS.ppl { h.w.parent?.remove(h.w); h.w.visible = false }
    ph_RS = nil
    while ph_RG.children.count > 0 { ph_RG.remove(ph_RG.children[0]) }
    ph_RG.visible = false; PEOPLE.seen = -1
}
private func ph_raftUI() {
    let on = st.ditch != nil && st.ditch!.stop != 0 && ph_RS == nil && inMenu == 0
    ph_btn.style["display"] = on ? "flex" : "none"
}

func ext91_initFlightPhys() {
    if rxT("[?&]nophys", Query.search) { return }
    let PHn = PHYST(); PHn.on = 1; PHn.nz = 1; PHn.rollK = 0.42; PHn.warnT = 0; PHn.ovT = 0
    PHYS = PHn
    func PHv() -> PHYST { return PHYS! }

    /* ---------- 1~3) 비행 물리 ---------- */
    let _step = step
    step = { dt in
        if st.ditch != nil { ph_ditchStep(dt); return }
        if st.sinkW != 0 { return }
        let air0 = st.air && !st.dead && !st.ej; ph_q0.copy(P.quaternion)
        _step(dt)
        let PH = PHv()
        if (PH.on ?? 0) == 0 || !air0 || st.dead || !st.air || st.ditch != nil { return }
        let p = P.position, gh = Swift.max(0, terrain(p.x, p.z)), agl = p.y - gh - (st.gd > 0.8 ? HG : HB)
        let v = st.v, spd = Swift.max(v.length(), 0.1), m = EM + st.fuel + Double(Int(st.pax)) * 95
        // 하중계수(조종사가 느끼는 G): 중력 뺀 가속의 기체 위쪽 성분
        ph_u.set(0, 1, 0).applyQuaternion(ph_q0); ph_an.copy(AC); ph_an.y += G
        let nz = ph_an.dot(ph_u) / G; PH.nz = (PH.nz ?? 0) + (nz - (PH.nz ?? 0)) * Swift.min(1, dt * 8)
        if agl < 1.2 { return }   // 접지 직전·직후만 기존 지상 처리(예전 4m: 플레어 도중 피치 모델이 바뀌어 기수가 튀었다)
        // 기존 회전량에서 요·롤만 가져오고 피치는 새 모델로
        ph_dq.copy(ph_q0).invert().multiply(P.quaternion); ph_Eu.setFromQuaternion(ph_dq, .XYZ)
        ph_f.set(0, 0, -1).applyQuaternion(ph_q0)
        let vf = v.dot(ph_f), vu = v.dot(ph_u), al = atan2(-vu, Swift.max(vf, 1))
        ph_nv.copy(ph_u).addScaledVector(v, -ph_u.dot(v) / (spd * spd)); let nl = ph_nv.length()
        let pathQ = nl > 1e-4 ? AC.dot(ph_nv) / nl / spd : 0
        let rho = 1.225 * exp(-Swift.max(p.y, 0) / 8500), qd = 0.5 * rho * spd * spd, c0 = ph_fl(), bk = atan2(-(V3(1, 0, 0).applyQuaternion(ph_q0)).y, ph_u.y)
        let a1g = cl((m * G * cos(cl(bk, -1.2, 1.2)) / Swift.max(qd * WA, 1) - c0) / 5, -0.08, 0.24)
        let cp = cl(ctl.p + st.trim, -1, 1), aT = cp >= 0 ? a1g + cp * (0.335 - a1g) : a1g + cp * (a1g + 0.14)
        let kA = 2.4 * cl(st.ias / 75, 0.12, 1) * (st.tail != 0 ? 1 : 0.25)
        var q = pathQ + (aT - al) * kA + (PH.bS ?? 0) + (PH.bM ?? 0); q = cl(q, -0.32, 0.32)
        if st.tail == 0 { q += -0.05 + sin(performanceNow() / 700) * 0.04 }
        let rs = ap.on != 0 ? 0.75 : (PH.rollK ?? 0)
        P.quaternion.copy(ph_q0).multiply(ph_dq.setFromEuler(ph_EY.set(q * dt, ph_Eu.y, ph_Eu.z * rs, .XYZ))).normalize()
        st.wp = q
        // 구조 하중
        let nowT = performanceNow(), nzv = PH.nz ?? 0
        if nzv > 2.5 || nzv < -1 { if nowT - (PH.warnT ?? 0) > 2500 { PH.warnT = nowT; toast("과부하 경고 " + toFixed(nzv, 1) + "G — 조종간을 풀어!", "w") } }
        if nzv > 3.75 || nzv < -1.5 {
            PH.ovT = (PH.ovT ?? 0) + dt
            if (PH.ovT ?? 0) > 0.25 { PH.ovT = 0; if st.wing[0] != 0 { killWing(0) }; crash("구조 하중 한계 초과(" + toFixed(nzv, 1) + "G) — 날개 파손"); return }
        } else { PH.ovT = Swift.max(0, (PH.ovT ?? 0) - dt) }
    }

    /* ---------- 4) 물: 착수 / 침몰 ---------- */
    let _crash = crashHook
    crashHook = { why in
        if st.dead || st.ditch != nil { return }
        if why.contains("바다에 추락") { if let r = ph_ditchOK() { ph_waterCrash(r); return }; ph_ditchStart(); return }
        _crash(why)
    }

    /* ---------- 5) 구명정(슬라이드 래프트) ---------- */
    let RG = Group(); RG.visible = false; S.add(RG); ph_RG = RG
    ph_raftM = MeshStandardMaterial(["color": 0xf26b1d, "roughness": 0.55]); ph_raftD = MeshStandardMaterial(["color": 0xffb04a, "roughness": 0.7])
    ph_floorM = MeshStandardMaterial(["color": 0x2b2f36, "roughness": 0.9]); ph_slideM = MeshStandardMaterial(["color": 0xffc14d, "roughness": 0.5, "side": DoubleSide])
    let btn = document.createElement("button"); btn.id = "raftBtn"
    btn.innerHTML = ICO("<path d=\"M3 15c3 2.5 15 2.5 18 0\"/><path d=\"M4 15l1.5-5h13L20 15\"/><path d=\"M12 10V4M12 4l4 3\"/><path d=\"M2 19c2 1.2 4 1.2 6 0s4-1.2 6 0 4 1.2 6 0\"/>", 20) + "<span>구명정 전개</span>"
    btn.style.cssText = "position:fixed;left:50%;bottom:120px;transform:translateX(-50%);z-index:30;display:none;align-items:center;gap:8px;padding:12px 20px;border-radius:14px;border:1px solid rgba(255,190,90,.6);background:rgba(120,40,0,.82);color:#fff;font:600 15px system-ui,sans-serif;box-shadow:0 6px 24px rgba(0,0,0,.4);cursor:pointer"
    btn.onclick = { e in e.stopPropagation(); ph_raftDeploy() }; document.body.appendChild(btn); ph_btn = btn
    ph_lt = performanceNow()
    func lp() {
        let n = performanceNow(), dt = Swift.min(0.1, (n - ph_lt) / 1000); ph_lt = n
        ph_raftTick(dt); if st != nil && st.ditch == nil { ph_btn.style["display"] = "none" }
        requestAnimationFrame { lp() }
    }
    lp()

    /* ---------- 리셋 ---------- */
    let _reset = resetHook
    resetHook = { a in
        if st != nil { st.ditch = nil; st.sinkW = 0 }; clearTimeout(ph_sinkRAF); P.visible = true; ph_raftClear(); ph_btn.style["display"] = "none"
        let PH = PHv(); PH.nz = 1; PH.ovT = 0
        _reset(a)
    }
}
