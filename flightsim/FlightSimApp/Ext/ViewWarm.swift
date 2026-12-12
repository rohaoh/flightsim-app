// ext/89-viewwarm.js 변환
/* ===== 시점 전환 끊김 방지: 비행 시작 직후 한 번 미리 컴파일 =====
 조종석(cm 1)·바깥 시점(cm 2)·객실 시점은 처음 들어갈 때 셰이더 약 80~170개가 한꺼번에 컴파일되어 화면이 멈춘다(측정: 조종석 +169, 시점2 +79, 객실 +134).
 비행이 막 시작된 뒤 로딩 화면을 덮은 채로 각 시점을 몇 프레임씩 돌려 미리 컴파일해 두고 원래 시점으로 돌아온다. 화면·그래픽은 그대로, 멈춤 시점만 앞당긴다.
 `?nowarmview` 로 끈다. */
import Foundation

var VIEWWARM_done = false

@MainActor private func vwFrames(_ n0: Int) async {
    await withCheckedContinuation { (k: CheckedContinuation<Void, Never>) in
        var n = n0
        @MainActor func f() { n -= 1; if n <= 0 { k.resume() } else { requestAnimationFrame { f() } } }
        requestAnimationFrame { f() }
    }
}

func ext89w_initViewWarm() {
    if rxT("[?&]nowarmview", Query.search) { return }
    var done = false; var ready = 0
    @MainActor func warm() async {
        done = true
        let ov = document.getElementById("load"), tip = document.getElementById("loadTip"), c0 = cm, hid = ov?.hidden ?? false, t0 = tip?.textContent
        if let ov = ov { ov.hidden = false; if let tip = tip { tip.textContent = "화면 준비 중…" } }
        await vwFrames(2)
        /* 조명 목록은 120프레임 뒤에야 다시 만들어져서, 기체 조명이 목록에 없다가 한참 뒤 갑자기 들어오며 조명 개수가 바뀌고 셰이더 약 200개가 재컴파일됨(측정 +216) → 로딩 화면 뒤에서 미리 한 번 다시 만든다 */
        if let L = PERF_LIGHT, let col = L.collect { col(); await vwFrames(3) }
        for v in [1.0, 2.0] { cm = v; await vwFrames(4) }
        cm = c0; await vwFrames(2)
        if let cv = CABV, !cv.on { CAB.setOn(1); await vwFrames(5); CAB.setOn(0); await vwFrames(3) }
        /* 비행 중 항법등·착륙등이 켜질 때 조명 개수 조합이 바뀌어 세계 셰이더 100~230개가 다시 컴파일됨(측정 +168, +107) → 쓰일 조합을 미리 컴파일 */
        if let L = PERF_LIGHT, let w = L.warm, !rxT("[?&]noprecompile", Query.search) {
            for (a, b) in [(4, 3), (7, 3), (7, 0)] { let k = String(a) + "/" + String(b); if !(L.done.contains(k) || L.combos.contains(k)) { await w(a, b) } }
        }
        cm = c0
        if let cv = CABV, cv.on { CAB.setOn(0) }
        if let ov = ov { ov.hidden = hid; if let tip = tip, let t0 = t0 { tip.textContent = t0 } }
        VIEWWARM_done = true
    }
    setInterval({
        if done { return }
        let fly = inMenu == 0 && loading == 0 && st != nil && !st.dead
        if !fly { ready = 0; return }
        ready += 1; if ready >= 6 { Task { @MainActor in await warm() } }
    }, 400)
}
