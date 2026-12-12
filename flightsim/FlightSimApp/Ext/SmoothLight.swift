// ext/99d-smooth.js 변환 (4/4): 10) 조명 계산 줄이기 + 셰이더 미리 컴파일
/* ===== 10) 조명 계산 줄이기 + 셰이더 미리 컴파일 =====
 - 화면에 영향을 줄 수 없는 점·스포트 조명(밝기 0, 또는 빛이 닿는 범위가 카메라 시야·수면 반사 시야에 안 걸림)은 계산에서 뺌. 기여 0 → 화면 동일.
   스포트 조명은 실제 원뿔(각도·거리)을 감싸는 구로 판정, 점 조명은 거리 구로 판정.
 - 켜진 조명 개수를 몇 단계(점 0/4/8/전체, 스포트 0/4/전체)로 올림해 맞춤(모자란 만큼은 기여 0 인 조명으로 채움) → 조명 조합 수가 적어
   로딩 뒤 백그라운드에서 그 조합 전부 + 숨은 물체(조종석 등) 셰이더를 병렬 컴파일해 둠 → 처음 켜지거나 시점 바꿀 때 멈칫 없음.
 - .visible 은 건드리지 않고 레이어(31)로만 뺌. 매 프레임 그리기 직전에 판단. ?nolightcull 로 끄기, ?noprecompile 로 미리 컴파일 끔. */
import Foundation

struct LtEnt { var l: Light, n: Bool }
final class PerfLightT {
    var list: [Light] = [], off = 0, combos = Set<String>(), done = Set<String>(), busy = false
    var fp = 0, fs = 0, hiT = 0.0, key: String? = nil, pc = 0, dual = false, duals = 0, tot = [0, 0]
    var tick: (Camera) -> Void = { _ in }
    var collect: (() -> Void)? = nil
    var warm: ((Int, Int) async -> Void)? = nil
    var warmAll: ((Bool) async -> Bool)? = nil
}
var PERF_LIGHT: PerfLightT? = nil

private func ltDistance(_ l: Light) -> Double { return (l as? PointLight)?.distance ?? (l as? SpotLight)?.distance ?? 0 }

func smLightInit() {
    if rxT("[?&]nolightcull", Query.search) { return }
    let LT = PerfLightT(); PERF_LIGHT = LT
    let FR = Frustum(), M4 = Matrix4(), SP = Sphere(), WP = Vector3(), TP = Vector3(); var fr = 0
    // 조명 개수 단계(고정값). 실제 조명이 모자라면 밝기 0 인 '빈 조명'으로 채워 항상 이 개수 → 셰이더 조합이 몇 개로 고정되어 비행 중 재컴파일 없음
    let BP = [4, 12, 24], BS = [0, 8, 16, 32], LOW = [4, 0]
    var PADp: [Light] = [], PADs: [Light] = []
    func pad(_ kind: String, _ n: Int) -> [Light] {
        var a = kind == "p" ? PADp : PADs
        while a.count < n {
            let l: Light = kind == "p" ? PointLight(0xffffff, 0, 1, 2) : SpotLight(0xffffff, 0, 1, 0.1, 0, 2)
            l.position.set(0, -1e6, 0); l.castShadow = false; l.userData["lpad"] = 1; l.name = "lpad"; l.layers.mask = 0; l.layers.enable(31)
            if let sp = l as? SpotLight { sp.target.position.set(0, -1e6 - 1, 0); S.add(sp.target) }
            S.add(l); a.append(l)
        }
        if kind == "p" { PADp = a } else { PADs = a }
        return a
    }
    func isCand(_ o: Object3D) -> Light? { if let l = o as? PointLight, !l.castShadow, l.userData["lpad"] == nil { return l }; if let l = o as? SpotLight, !l.castShadow, l.userData["lpad"] == nil { return l }; return nil }
    func collect() { LT.list = []; S.traverse { o in if let l = isCand(o) { LT.list.append(l) } } }
    func chainVis(_ o: Object3D) -> Bool { var q: Object3D? = o; while let x = q { if !x.visible { return false }; q = x.parent }; return true }
    func on(_ l: Light) { if (l.layers.mask & 1) == 0 { l.layers.set(0) } }
    func off(_ l: Light) { if (l.layers.mask & 1) != 0 { l.layers.mask = 0; l.layers.enable(31) } }
    func bucket(_ n: Int, _ B: [Int]) -> Int { for b in B { if n <= b { return b } }; return n }
    func reach(_ l: Light) {
        _ = l.getWorldPosition(WP); let d = ltDistance(l)
        if let sp = l as? SpotLight {
            _ = sp.target.getWorldPosition(TP); TP.sub(WP); let len = TP.length()
            if len > 1e-6 {
                TP.multiplyScalar(1 / len); let a = Swift.min(sp.angle, Double.pi / 2), r = (d * d / 4 + pow(d * sin(a), 2)).squareRoot()
                if r < d { SP.center.copy(WP).addScaledVector(TP, d / 2); SP.radius = r; return }
            }
        }
        SP.center.copy(WP); SP.radius = d
    }
    func need(_ l: Light) -> Bool {
        if !(l.intensity > 0) { return false }; if !(ltDistance(l) > 0) { return true }
        reach(l); if FR.intersectsSphere(SP) { return true }
        SP.center.y = -SP.center.y; return FR.intersectsSphere(SP)
    }
    // 목표 개수(점 bp, 스포트 bs)로 레이어 적용: 필요한 것 먼저, 모자라면 기여 0 인 실제 조명 → 그래도 모자라면 빈 조명
    @discardableResult func applyCounts(_ P0: [LtEnt], _ S0: [LtEnt], _ bp: Int, _ bs: Int) -> String {
        for (L, b, kind) in [(P0, bp, "p"), (S0, bs, "s")] {
            var c = 0
            for x in L { if x.n { on(x.l); c += 1 } }
            for x in L { if !x.n { if c < b { on(x.l); c += 1 } else { off(x.l) } } }
            let pd = pad(kind, Swift.max(0, b - c))
            for i in 0..<pd.count { if c < b { on(pd[i]); c += 1 } else { off(pd[i]) } }
        }
        return String(bp) + "/" + String(bs)
    }
    var cur: (P0: [LtEnt], S0: [LtEnt])? = nil
    var CG: [Object3D]? = nil, CGi = 0, CL: [Light] = []
    func cstep() {
        if CG == nil { var st: [Object3D] = [S], out: [Object3D] = []; while let o = st.popLast() { out.append(o); for c in o.children { st.append(c) } }; CG = out; CGi = 0; CL = [] }
        for _ in 0..<1500 {
            if CGi >= CG!.count { LT.list = CL; CG = nil; return }
            let o = CG![CGi]; CGi += 1; if let l = isCand(o) { CL.append(l) }
        }
    }
    func ready(_ k: String) -> Bool { return LT.done.contains(k) || LT.combos.contains(k) }
    LT.tick = { cam in
        if LT.list.isEmpty { collect() } else if CG != nil { cstep() } else { fr += 1; if fr % 120 == 0 { cstep() } }
        cam.updateMatrixWorld(); M4.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse); FR.setFromProjectionMatrix(M4)
        var P0: [LtEnt] = [], S0: [LtEnt] = []; var np = 0, ns = 0, nOff = 0
        for l in LT.list {
            if !chainVis(l) { continue }; let n = need(l)
            if l is SpotLight { S0.append(LtEnt(l: l, n: n)) } else { P0.append(LtEnt(l: l, n: n)) }
            if n { if l is SpotLight { ns += 1 } else { np += 1 } } else { nOff += 1 }
        }
        // 셰이더 조합은 딱 두 개만 씀: LOW(점4/스포트0, 보통 비행) · HIGH(지금까지 켜진 조명 최대 개수, 공항 조명이 보일 때).
        // 두 조합 모두 항상 컴파일해 둠(새 셰이더가 생기면 그 순간 다른 조합도 같이 컴파일) → 전환은 즉시, 비행 중 긴 멈춤 없음.
        var lp = 0, ls = 0; for x in P0 { if x.l.intensity > 0 { lp += 1 } }; for x in S0 { if x.l.intensity > 0 { ls += 1 } }
        LT.fp = Swift.max(LT.fp, bucket(lp, [4, 7])); LT.fs = Swift.max(LT.fs, bucket(ls, [0, 3]))   /* 단계로 올림: 항법등·착륙등이 하나씩 켜질 때마다 새 조합이 생기던 것을 4/7, 0/3 으로 묶음(89-viewwarm 이 미리 컴파일) */
        cur = (P0, S0)
        let now = performanceNow(), fitsLow = np <= LOW[0] && ns <= LOW[1]; if !fitsLow { LT.hiT = now }
        let useLow = rxT("[?&]lightlow", Query.search) && fitsLow && now - LT.hiT > 4000
        let bp = useLow ? LOW[0] : LT.fp, bs = useLow ? LOW[1] : LT.fs
        // 새 셰이더가 생겼으면 반대쪽 조합도 지금 같이 컴파일(어차피 멈추는 순간에 몰아서)
        let pc = R.info.programs.count
        if LT.key != nil && LT.pc != pc && !LT.dual {
            LT.dual = true; let ob = useLow ? LT.fp : LOW[0], os = useLow ? LT.fs : LOW[1]
            applyCounts(P0, S0, ob, os); R.compile(S, cam)
            LT.dual = false; LT.pc = R.info.programs.count; LT.duals += 1
        }
        let k = applyCounts(P0, S0, bp, bs); LT.combos.insert(k); LT.off = nOff; LT.key = k; LT.tot = [P0.count, S0.count]
    }
    /* ---- 미리 컴파일: 로딩 화면·메뉴에서만(비행 중 백그라운드 컴파일은 그 자체로 멈칫을 만들어서 안 함) ---- */
    func waitMs(_ ms: Double) async { try? await Task.sleep(nanoseconds: UInt64(ms * 1_000_000)) }
    func inFlight() -> Bool {
        let ld = document.getElementById("load"), mn = document.getElementById("menu")
        let lv = ld != nil && !ld!.hidden && ld!.style["display"] != "none", mv = mn != nil && !mn!.hidden && mn!.style["display"] != "none"
        return !(lv || mv)
    }
    func warm(_ bp: Int, _ bs: Int) async {
        guard let c = cur else { return }; let k = String(bp) + "/" + String(bs)
        let saveL = LT.list.map { $0.layers.mask }, saveP = (PADp + PADs).map { $0.layers.mask }
        applyCounts(c.P0.map { LtEnt(l: $0.l, n: false) }, c.S0.map { LtEnt(l: $0.l, n: false) }, bp, bs)
        R.compileAsync(S, C) {}
        for (i, l) in LT.list.enumerated() { l.layers.mask = saveL[i] }
        for (i, l) in (PADp + PADs).enumerated() { if i < saveP.count { l.layers.mask = saveP[i] } else { l.layers.mask = 0; l.layers.enable(31) } }
        LT.done.insert(k)
    }
    LT.warm = { bp, bs in await warm(bp, bs) }; LT.collect = { collect() }
    if rxT("[?&]noprecompile", Query.search) { return }
    LT.warmAll = { force in
        var todo: [(Int, Int)] = []
        for p in BP.prefix(2) { for q in BS.prefix(3) { let k = String(p) + "/" + String(q); if !ready(k) { todo.append((p, q)) } } }
        for (p, q) in todo { if !force && inFlight() { return false }; await warm(p, q); await waitMs(50) }
        return true
    }
    if !rxT("[?&]precompile", Query.search) { return }
    LT.busy = true
    var tm: TimerID? = nil; var running = false
    tm = setInterval({
        if running { return }
        if P != nil && cur != nil && !inFlight() {
            running = true
            Task { @MainActor in if let w = LT.warmAll, await w(false) { clearInterval(tm); LT.busy = false }; running = false }
        }
    }, 1000)
}
