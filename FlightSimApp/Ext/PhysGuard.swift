import Foundation

/* ===== 물리 안전장치 =====
 - 한 번이라도 NaN/Infinity 가 위치·속도·자세에 들어가면 이후 모든 계산이 NaN 이 되어 화면이 사라지고 복구가 안 된다.
 - step() 를 감싸 직전 정상 상태를 보관(숫자 9개 복사, 120Hz 에서도 거의 공짜)하고, 비정상 값이 나오면 그 상태로 되돌린 뒤
   st 안의 비정상 숫자 필드는 0 으로 바꾼다. 짧은 시간에 반복되면 '비행 모델 오류'로 처리해 멈춘 화면 대신 추락 화면을 보여 준다.
 - 정상일 때는 동작이 달라지지 않는다. `?nophysguard` 로 끈다. */
extension FlightState {
    /// 원본: for(const k in st) if typeof number && !ok → 0  (스칼라 숫자 필드만. 배열/객체/불리언은 제외)
    func sanitizeNumbers(_ ok: (Double) -> Bool) {
        let ks: [ReferenceWritableKeyPath<FlightState, Double>] = [\.roll, \.fuel, \.pax, \.bd, \.bn, \.fp, \.spl, \.sp, \.rev, \.trim, \.ias, \.thr, \.flap, \.gt, \.gd, \.brake,
            \.gT, \.gl, \.gv, \.tail, \.assist, \.ejArm, \.sa, \.wp, \.wr, \.wy, \.hasTO, \.maxAlt, \.sink, \.paxH, \.wd, \.paxW, \.bw, \.bok, \.bh, \.sinkW, \.gF, \.ts, \.flapBad, \.trT, \.puT, \.hitF, \._lAuto, \.turb, \.pa, \.fcA]
        for k in ks where !ok(self[keyPath: k]) { self[keyPath: k] = 0 }
        let ko: [ReferenceWritableKeyPath<FlightState, Double?>] = [\.ps, \.asT, \.hitC, \.ngd]
        for k in ko { if let x = self[keyPath: k], !ok(x) { self[keyPath: k] = 0 } }
    }
}
private func pgOk(_ n: Double) -> Bool { return n == n && n - n == 0 }
func ext62_initPhysGuard() {
    if rxT("[?&]nophysguard", Query.search) || P == nil { return }
    let s0 = step
    var pp = [0.0, 0.0, 0.0], pv = [0.0, 0.0, 0.0], pq = [0.0, 0.0, 0.0, 0.0]; var hits = 0, t0 = 0.0, have = false; var pst: AnyObject? = nil
    step = { dt in
        if st == nil || P == nil || st.dead { s0(dt); return }
        let p = P.position, v = st.v, q = P.quaternion
        if pst !== st { pst = st; have = false }
        s0(dt)
        if pgOk(p.x + p.y + p.z + v.x + v.y + v.z + q.x + q.y + q.z + q.w) { pp = [p.x, p.y, p.z]; pv = [v.x, v.y, v.z]; pq = [q.x, q.y, q.z, q.w]; have = true; return }
        let now = performanceNow(); if now - t0 > 2000 { hits = 0 }; t0 = now; hits += 1
        reportConsoleError(["[physguard] 비정상 값 감지 → 직전 상태로 복구 (" + String(hits) + ")"])
        if have { p.set(pp[0], pp[1], pp[2]); v.set(pv[0], pv[1], pv[2]); q.set(pq[0], pq[1], pq[2], pq[3]) }
        else { p.set(pgOk(p.x) ? p.x : 0, pgOk(p.y) ? p.y : 300, pgOk(p.z) ? p.z : 0); v.set(0, 0, 0); q.set(0, 0, 0, 1) }
        st.sanitizeNumbers(pgOk)
        for kp in [\Ctl.p, \Ctl.r, \Ctl.y] where !pgOk(ctl[keyPath: kp]) { ctl[keyPath: kp] = 0 }
        P.updateMatrixWorld(true)
        if hits >= 4 { hits = 0; crash("비행 모델 오류") }
    }
}
