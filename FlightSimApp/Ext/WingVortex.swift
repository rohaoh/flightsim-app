// ext/97b-wingvortex.js 변환
/* ===== 날개 끝 와류 (고하중·저속 플랩 상태에서 날개 끝에 생기는 가는 흰 응결 띠) =====
 하중계수 1.6G 이상이거나, 플랩을 내린 저속(220kt 이하) 접근·이륙·선회 중에 날개 끝에서 가늘고 짧은 응결 띠가 뒤로 남는다. 약 6초에 걸쳐 퍼지며 사라진다.
 - 비행운(97-vaportrail)과 같은 방식의 인스턴스 사각형 한 묶음(그리기 호출 1번). 날개 끝 위치는 날개 그룹의 경계 상자에서 한 번 구해 기체 좌표로 저장한다.
 - 날개가 파괴되면 해당 쪽은 나오지 않는다. 새 비행 시작·순간이동이면 지운다. `?nowingvortex` 로 끈다. */
import Foundation

func ext97b_initWingVortex() {
    if rxT("[?&]nowingvortex", Query.search) || sunL == nil { return }
    let N = 1536, GAP = 3.0, LIFE = 6.0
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
        "vertexShader": "float age=u.uTime-iM.x;float k=clamp(age/" + L + ",0.,1.);float fade=smoothstep(0.,2.5,age)*(1.-k)*(1.-k);vA=(age<0.||age>" + L + ")?0.:fade*iM.y*.34;float size=.35+age*.55;float4 mv=modelViewMatrix*float4(iPos,1.);mv.xy+=position.xy*size;gl_Position=projectionMatrix*mv;vUv=position.xy;",
        "fragmentShader": "float a=vA*smoothstep(1.,.05,length(vUv));if(a<.002)discard_fragment();gl_FragColor=float4(u.uCol,a);"])
    let mesh = Mesh(g, mat); mesh.frustumCulled = false; mesh.renderOrder = 4; mesh.visible = false; S.add(mesh)
    var tips: [Vector3?]? = nil; var tipsFor: Object3D? = nil; var head = 0; var pst: FlightState? = nil; var lastP: [Int: Vector3] = [:]; let pPos = Vector3(), tmp = Vector3(); var any = false; var lastClean = 0.0
    func clear() { for i in 0..<N { iM.array[i * 2] = -1e6 }; iM.needsUpdate = true; lastP = [:]; head = 0; any = false; mesh.visible = false }
    func put(_ x: Double, _ y: Double, _ z: Double, _ t: Double, _ a: Double) {
        let i = head % N; head += 1
        let r1: Double = random(), r2: Double = random(), r3: Double = random()
        iPos.array[i * 3] = Float(x + (r1 - 0.5) * 0.15); iPos.array[i * 3 + 1] = Float(y + (r2 - 0.5) * 0.15); iPos.array[i * 3 + 2] = Float(z + (r3 - 0.5) * 0.15)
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
        if st.air && wingG.count == 2 {
            if tips == nil || tipsFor !== wingG[0] {
                tips = nil; tipsFor = wingG[0]; P.updateMatrixWorld(true)
                tips = [0, 1].map { i -> Vector3? in
                    let bx = Box3().setFromObject(wingG[i]); if bx.isEmpty() { return nil }
                    let c = bx.getCenter(Vector3()); c.x = i != 0 ? bx.max.x : bx.min.x; return P.worldToLocal(c)
                }
            }
            let kt = st.ias * 1.944, nzv = (PHYS?.nz ?? 0) != 0 ? PHYS!.nz! : 1, fl = st.fp > 0.5 && kt < 220 && kt > 90
            let a = Swift.min(1, Swift.max(0, (nzv - 1.4) / 1.2, fl ? 0.55 * Swift.min(1, (220 - kt) / 60) : 0))
            if a > 0.05, let tp = tips {
                for i in 0..<2 {
                    if tp[i] == nil || st.wing[i] == 0 { lastP[i] = nil; continue }
                    tmp.copy(tp[i]!); _ = P.localToWorld(tmp)
                    guard let lp = lastP[i] else { lastP[i] = tmp.clone(); continue }
                    let d = lp.distanceTo(tmp); if d < GAP { continue }
                    let n = Swift.min(8, Int(floor(d / GAP)))
                    for j in 1...n { let u = Double(j) / Double(n); put(lp.x + (tmp.x - lp.x) * u, lp.y + (tmp.y - lp.y) * u, lp.z + (tmp.z - lp.z) * u, now - (1 - u) * dt, a) }
                    lp.copy(tmp); ch = true; any = true
                }
            } else { lastP = [:] }
        } else { lastP = [:] }
        if ch { iPos.needsUpdate = true; iM.needsUpdate = true }
        if any {
            mesh.visible = true
            let b = Swift.max(0.08, Swift.min(1, sunL.intensity / 2.15)); uCol.color!.copy(sunL.color).lerp(Color(1, 1, 1), 0.6).multiplyScalar(b)
            if now - lastClean > 3 { lastClean = now; var live = 0; for i in 0..<N { if now - Double(iM.array[i * 2]) < LIFE { live += 1 } }; if live == 0 { clear() } }
        }
    }
}
