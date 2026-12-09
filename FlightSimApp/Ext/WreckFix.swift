import Foundation

/* 파손 때 끊김 완화 (화면 결과 동일)
   detach() 는 떨어져 나가는 날개/엔진을 통째로 복제하는데, 안에 든 항법등·스트로브 PointLight 도 같이 복제되어
   씬의 실제 조명 개수가 +2씩 늘어난다 → 모든 재질의 셰이더가 다시 컴파일(약 150개, 멈춤).
   복제된 조명 대신 원래 조명 객체를 잔해 쪽으로 옮겨 조명 개수를 그대로 유지한다
   (원래 날개/엔진은 숨겨지므로 어차피 그 조명은 꺼져 있었다. 기체는 reset() 때 새로 만들어진다). */
private func wfPair(_ a: Object3D, _ b: Object3D, _ out: inout [(Object3D, Object3D)]) {
    if a is Light && b is Light { out.append((a, b)) }
    let n = Swift.min(a.children.count, b.children.count)
    for i in 0..<n { wfPair(a.children[i], b.children[i], &out) }
}

func ext53_initWreckFix() {
    if rxT("[?&]nowreckfix", Query.search) { return }
    let d0 = detachHook
    detachHook = { o, imp, sec in
        let n = S.children.count, vis = o != nil && o!.visible
        d0(o, imp, sec)
        if vis && S.children.count > n {
            let c = S.children[S.children.count - 1]; var L: [(Object3D, Object3D)] = []; wfPair(o!, c, &L)
            for (a, b) in L {
                if !(a is PointLight || a is SpotLight) || (a as! Light).castShadow || b.parent == nil { continue }
                let par = b.parent!
                a.position.copy(b.position); a.quaternion.copy(b.quaternion); a.scale.copy(b.scale); a.removeFromParent(); par.add(a); par.remove(b)
            }
        }
    }
    /* 기어 숨김/표시 상태의 셰이더 조합(약 70개)도 비행 시작 직후 한 번 미리 컴파일한다.
       안 하면 이륙 후 기어 접힘·착륙 직전 기어 내림·추락 때 처음 한 번씩 멈춘다. 화면 영향 없음(같은 프레임에 곧바로 다시 그려 덮어쓴다). */
    var wP: Object3D? = nil, n = 0, busy = false
    R.wrapRender { r0 in { sc, cam in
        if sc === S && cam === C && !busy && P != nil {
            if P !== wP { wP = P; n = 0 }
            n += 1
            if n == 90 && !(st != nil && st.dead != 0) { busy = true; let g = gearG.visible; gearG.visible = !g; r0(sc, cam); gearG.visible = g; busy = false }
        }
        r0(sc, cam)
    } }
}
