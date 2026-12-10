// ext/97-vaportrail.js 변환
/* ===== 비행운 (높은 고도에서 엔진 뒤로 생기는 흰 구름 띠) =====
 고도 7500m 이상에서 엔진을 켠 채 날면 엔진마다 뒤로 부드러운 흰 띠가 남고, 시간이 지나면서 퍼지며 옅어져 사라진다(약 40초).
 - 기존 장면은 건드리지 않음: 자체 인스턴스 사각형(빌보드) 한 묶음, 그리기 호출 1번. 해상도와 무관(월드 크기 기준).
 - 색은 해의 색·밝기(sunL)를 따라가 밤에는 어둡고 노을에는 붉게 물든다.
 - 새 비행 시작·순간이동(2km 이상 점프)이면 띠를 지움. `?novaportrail` 로 끈다. */
import Foundation

func ext97_initVaporTrail() {
    if rxT("[?&]novaportrail", Query.search) || sunL == nil { return }
    let N = 4096, ALT0 = 7500.0, GAP = 10.0, LIFE = 40.0
    let g = InstancedBufferGeometry(), q = PlaneGeometry(2, 2)
    g.index = q.index; g.setAttribute("position", q.getAttribute("position")!)
    let iPos = InstancedBufferAttribute([Float](repeating: 0, count: N * 3), 3), iM = InstancedBufferAttribute([Float](repeating: 0, count: N * 2), 2)
    for i in 0..<N { iM.array[i * 2] = -1e6 }
    iPos.setUsage(.dynamic); iM.setUsage(.dynamic)
    g.setAttribute("iPos", iPos); g.setAttribute("iM", iM); g.instanceCount = N
    let uTime = UniformValue(0.0), uCol = UniformValue(Color(1, 1, 1))
    let L = toFixed(LIFE, 1)
    let mat = ShaderMaterial(["uniforms": ["uTime": uTime, "uCol": uCol] as [String: UniformValue], "transparent": true, "depthWrite": false, "fog": false,
        "varyings": "float2 vUv;float vA;",
        "vertexShader": "float age=u.uTime-iM.x;float k=clamp(age/" + L + ",0.,1.);float fade=smoothstep(0.,2.5,age)*(1.-k)*(1.-k);vA=(age<0.||age>" + L + ")?0.:fade*iM.y*.26;float size=4.5+age*.9;float4 mv=modelViewMatrix*float4(iPos,1.);mv.xy+=position.xy*size;gl_Position=projectionMatrix*mv;vUv=position.xy;",
        "fragmentShader": "float a=vA*smoothstep(1.,.05,length(vUv));if(a<.002)discard_fragment();gl_FragColor=float4(u.uCol,a);"])
    let mesh = Mesh(g, mat); mesh.frustumCulled = false; mesh.renderOrder = 4; mesh.visible = false; S.add(mesh)
    var head = 0; var pst: FlightState? = nil; var lastP: [Int: Vector3] = [:]; let pPos = Vector3(), tmp = Vector3(); var any = false; var lastClean = 0.0
    func clear() { for i in 0..<N { iM.array[i * 2] = -1e6 }; iM.needsUpdate = true; lastP = [:]; head = 0; any = false; mesh.visible = false }
    func put(_ x: Double, _ y: Double, _ z: Double, _ t: Double, _ a: Double) {
        let i = head % N; head += 1
        let r1: Double = random(), r2: Double = random(), r3: Double = random()
        iPos.array[i * 3] = Float(x + (r1 - 0.5) * 0.6); iPos.array[i * 3 + 1] = Float(y + (r2 - 0.5) * 0.6); iPos.array[i * 3 + 2] = Float(z + (r3 - 0.5) * 0.6)
        iM.array[i * 2] = Float(t); iM.array[i * 2 + 1] = Float(a)
    }
    let s0 = step
    step = { dt in
        s0(dt)
        if st == nil || st.dead { if any { clear() }; return }
        if pst !== st { pst = st; clear() }
        let p = P.position, now = performanceNow() / 1000
        if pPos.distanceToSquared(p) > 4e6 { clear() }; pPos.copy(p)
        uTime.value = now
        var ch = false
        if st.air && p.y >= ALT0 && !engO.isEmpty {
            let a = Swift.min(1, (p.y - ALT0) / 1500)
            for (k, e) in engO.enumerated() {
                if e.dead != 0 || e.prop || k > 3 { continue }
                let b = e.bank; if st.cut[b] != 0 || st.n1[b] < 0.35 { continue }
                tmp.set(0, 0, 2.6 * (e.es.sc != 0 ? e.es.sc : 1)); _ = e.g.localToWorld(tmp)
                guard let lp = lastP[k] else { lastP[k] = tmp.clone(); continue }
                let d = lp.distanceTo(tmp); if d < GAP { continue }
                let n = Swift.min(6, Int(floor(d / GAP)))
                for j in 1...n { let u = Double(j) / Double(n); put(lp.x + (tmp.x - lp.x) * u, lp.y + (tmp.y - lp.y) * u, lp.z + (tmp.z - lp.z) * u, now - (1 - u) * dt, a) }
                lp.copy(tmp); ch = true; any = true
            }
        } else { lastP = [:] }
        if ch { iPos.needsUpdate = true; iM.needsUpdate = true }
        if any {
            mesh.visible = true
            let b = Swift.max(0.08, Swift.min(1, sunL.intensity / 2.15)); uCol.color!.copy(sunL.color).lerp(Color(1, 1, 1), 0.5).multiplyScalar(b)
            if now - lastClean > 5 { lastClean = now; var live = 0; for i in 0..<N { if now - Double(iM.array[i * 2]) < LIFE { live += 1 } }; if live == 0 { clear() } }
        }
    }
}
