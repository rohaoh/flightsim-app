// js/ext/79-citylife.js : 도시의 밤 — 구역별 정전·불빛 변화 + 높은 건물 항공장애등
/* ===== 도시의 밤: 구역별 정전·불빛 변화 + 높은 건물 항공장애등 =====
 1) 구역별 전력: 도시를 약 240m 구역으로 나눠 구역마다 켜짐 정도(0 = 완전히 꺼짐 ~ 1 = 전부 켜짐)를 갖는다.
    처음엔 구역의 약 12%가 정전, 약 15%는 어둑하고, 도시 전체가 정전인 도시도 가끔 있다(약 6%).
    비행 중에도 몇 초~수십 초마다 무작위 구역이 꺼지거나 다시 켜진다(2~4초에 걸쳐 서서히). 건물 창문 빛(셰이더 인스턴스 속성 aLit)과 먼 곳 빛 번짐(점)이 같이 바뀐다.
 2) 항공장애등: 지붕 높이 75m 이상 건물 옥상에 빨간 등이 밤·해질녘에 켜지고 천천히 깜빡인다(약 30회/분, 도시 안의 건물은 같은 박자로 깜빡). 정전 구역에서도 비상전원이라 켜져 있다. 점 한 묶음(그리기 호출 1번)이고 12km 밖에서는 안 보인다.
 `?nocitylife` 로 끈다. (셰이더 조각은 GLSL 대신 MSL 규약) */
import Foundation

private final class CLDistrict {
    var cur: Double, tg: Double; var ix: [(InstancedBufferAttribute, Int)] = []; var px: [Int] = []; let ci: Int
    init(_ v: Double, _ ci: Int) { cur = v; tg = v; self.ci = ci }
}

func ext79_initCityLife() {
    if rxT("[?&]nocitylife", Query.search) { return }
    let DS = 240.0
    func dk(_ x: Double, _ z: Double) -> String { return String(Int(floor(x / DS))) + "," + String(Int(floor(z / DS))) }
    func hash(_ a: Double, _ b: Double) -> Double { let n = sin(a * 127.1 + b * 311.7 + SEED * 0.0291) * 43758.5453; return n - floor(n) }
    func cityOf(_ x: Double, _ z: Double) -> Int {
        for i in 0..<CITY.count { let c = CITY[i]; if abs(x - c[0]) <= c[2] + 60 && abs(z - c[1]) <= c[3] + 60 { return i } }
        return -1
    }
    var dist: [String: CLDistrict] = [:]; var distKeys: [String] = []   // Map 의 삽입 순서 유지
    func district(_ x: Double, _ z: Double) -> CLDistrict {
        let k = dk(x, z)
        if let d = dist[k] { return d }
        let ci = cityOf(x, z), r: Double = random(), cityOut = ci >= 0 && hash(Double(ci), 7.7) < 0.06
        var v = 1.0
        if cityOut { v = 0 } else if r < 0.12 { v = 0 } else if r < 0.27 { let q: Double = random(); v = 0.18 + q * 0.3 }
        let d = CLDistrict(v, ci); dist[k] = d; distKeys.append(k); return d
    }
    // ----- 건물 창문: 인스턴스마다 aLit -----
    var meshes: [InstancedMesh] = []
    S.traverse { o in
        if let im = o as? InstancedMesh, im.materials.count > 1, cityM.contains(where: { $0 === im.materials[0] }) { meshes.append(im) }
    }
    var sides: [Material] = []
    for m in meshes { let s = m.materials[0]; if !sides.contains(where: { $0 === s }) { sides.append(s) } }
    for m in sides {
        let prev = m.onBeforeCompile
        m.onBeforeCompile = { sh in
            prev?(sh)
            sh.vertexShader = ("@attribute float aLit;\n" + sh.vertexShader)
                .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float vLit;")
                .replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\nvLit=aLit;")
            sh.fragmentShader = sh.fragmentShader
                .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float vLit;")
                .replacingOccurrences(of: "#include <emissivemap_fragment>", with: "#include <emissivemap_fragment>\ntotalEmissiveRadiance*=vLit;")
        }
        let key = m.customProgramCacheKey?() ?? ""; m.customProgramCacheKey = { key + "|citylife" }; m.needsUpdate = true
    }
    for im in meshes {
        let n = im.count, g = im.geometry.clone()
        let at = InstancedBufferAttribute([Float](repeating: 1, count: n), 1); at.usage = .dynamic; g.setAttribute("aLit", at); im.geometry = g
        for i in 0..<n {
            let d = district(Double(im.instanceMatrix.array[i * 16 + 12]), Double(im.instanceMatrix.array[i * 16 + 14]))
            d.ix.append((at, i)); at.array[i] = Float(d.cur)
        }
        at.needsUpdate = true
    }
    // ----- 먼 곳 빛 번짐(점): 도시 안 점의 색을 구역 값으로 곱함 -----
    var glowC: BufferAttribute? = nil, glowBase: [Float] = []
    if GLO != nil, let C = GLO.geometry.attributes["cl"], let GP = GLO.geometry.attributes["position"]?.array {
        let base = C.array, n = GP.count / 3
        for i in 0..<n { let x = Double(GP[i * 3]), z = Double(GP[i * 3 + 2]); if cityOf(x, z) < 0 { continue }; let d = district(x, z); d.px.append(i) }
        glowC = C; glowBase = base
    }
    // 현재 값 적용
    func apply(_ d: CLDistrict) {
        for (at, i) in d.ix { at.array[i] = Float(d.cur) }
        if let C = glowC { for i in d.px { for k in 0..<3 { C.array[i * 3 + k] = Float(Double(glowBase[i * 3 + k]) * d.cur) } } }
    }
    for k in distKeys { let d = dist[k]!; if !d.ix.isEmpty || !d.px.isEmpty { apply(d) } }
    for im in meshes { im.geometry.attributes["aLit"]!.needsUpdate = true }; if let C = glowC { C.needsUpdate = true }
    var nextEv = performanceNow() / 1000 + 8, lastT = performanceNow() / 1000
    _ = setInterval({
        let t = performanceNow() / 1000, dt = Swift.min(1, t - lastT); lastT = t
        if inMenu != 0 { return }
        // 무작위 사건: 구역 하나(가끔 둘)가 꺼지거나 켜짐
        if t > nextEv {
            let q0: Double = random(); nextEv = t + 4 + q0 * 30
            let keys = distKeys.filter { dist[$0]!.ix.count > 4 }; let q1: Double = random(); let n = q1 < 0.25 ? 2 : 1
            var q = 0
            while q < n && !keys.isEmpty {
                let q2: Double = random(); let d = dist[keys[Int(q2 * Double(keys.count))]]!; let r: Double = random()
                d.tg = d.cur < 0.5 ? (r < 0.7 ? 1 : 0.3) : (r < 0.45 ? 0 : r < 0.65 ? 0.25 : 1)
                q += 1
            }
        }
        var dirty = false
        for k in distKeys {
            let d = dist[k]!; if d.cur == d.tg { continue }
            let s = dt * 0.3; d.cur = abs(d.tg - d.cur) <= s ? d.tg : d.cur + jsSign(d.tg - d.cur) * s; apply(d); dirty = true
        }
        if dirty { for im in meshes { im.geometry.attributes["aLit"]!.needsUpdate = true }; if let C = glowC { C.needsUpdate = true } }
    }, 250)
    // ----- 항공장애등 -----
    var pos: [Float] = [], ph: [Float] = [], tall: [Float] = []
    blds.forEach { a, _ in
        for b in a {
            let gh = Swift.max(0, terrain(b[0], b[2])), h = b[1] - gh
            if h >= 75 && b[3] >= 7 { pos.append(Float(b[0])); pos.append(Float(b[1] + 2.2)); pos.append(Float(b[2])); ph.append(Float(Double(cityOf(b[0], b[2])) * 0.37 + (h > 120 ? 0 : 0.5))); tall.append(Float(h)) }
        }
    }
    if !pos.isEmpty {
        let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(pos, 3)); g.setAttribute("aPh", BufferAttribute(ph, 1)); g.setAttribute("aH", BufferAttribute(tall, 1))
        let uT = UniformValue(0.0), uN = UniformValue(0.0), uS = UniformValue(innerHeight)
        let m = ShaderMaterial(["uniforms": ["uT": uT, "uN": uN, "uS": uS] as [String: UniformValue], "transparent": true, "depthWrite": false, "blending": AdditiveBlending, "fog": false,
            "varyings": "float vA;",
            "vertexShader": "float4 mv=modelViewMatrix*float4(position,1.);float d=-mv.z;float f=fract(u.uT*.5+aPh);float fl=smoothstep(0.,.12,f)*(1.-smoothstep(.34,.5,f));float steady=step(120.,aH)*.45;vA=u.uN*clamp(fl+steady,0.,1.)*(1.-smoothstep(6000.,12000.,d));gl_PointSize=clamp(projectionMatrix[1][1]*u.uS*.5*2.2/max(d,1.),2.5,20.);gl_Position=projectionMatrix*mv;",
            "fragmentShader": "float2 p=gl_PointCoord-.5;float r=length(p)*2.;float a=smoothstep(1.,.0,r);a*=a;if(vA*a<.004)discard_fragment();gl_FragColor=float4(float3(1.,.07,.04)*3.2,a*vA);"])
        let pts = Points(g, m); pts.frustumCulled = false; pts.renderOrder = 6; pts.visible = false; S.add(pts)
        addEventListener("resize") { _ in uS.number = innerHeight }
        func tick() {
            requestAnimationFrame { tick() }
            uT.number = performanceNow() / 1000
            uN.number = Swift.min(1, Swift.max(0, (NI - 0.1) / 0.3)); pts.visible = uN.number > 0.01 && inMenu == 0
        }
        requestAnimationFrame { tick() }
    }
}
