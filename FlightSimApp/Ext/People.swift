// js/ext/82-people.js : 지상 작업자 — 도형 인물 → CC0 3D 인체 모델
/* ===== 지상 작업자: 도형 인물 → CC0 3D 인체 모델(Quaternius Universal Base Characters) =====
 - 기존 mkPerson 이 만든 관절 그룹(body·tor·hd·팔·다리)과 pplTick 의 보행/팔 뻗기/앉기 동작은 그대로 두고,
   매 프레임 그 관절 회전을 새 모델의 뼈대(UE 표준 휴머노이드)에 옮긴다. 작업 흐름·충돌·지도 표시 등 기존 코드는 손대지 않음.
 - 옷은 텍스처 대신 뼈 가중치 영역(셔츠·조끼·바지·작업화)에 사람마다 기존 색(조끼/셔츠/바지)을 칠하고, 조끼에는 반사띠.
   안전모·귀마개·태블릿 같은 기존 장비 메시는 새 모델의 머리/팔뚝 뼈에 옮겨 붙인다. 나머지 도형 몸은 숨김.
 - 파일: assets/people 아래 {male,female}.glb(몸 약 4.6k 삼각형), {male,female}_{light,dark}.ktx2(피부 1024).
 - 모델을 못 불러오면 기존 도형 인물이 그대로 보인다. ?oldppl 로 끄기.
 출처: Quaternius "Universal Base Characters" Standard(무료판) — CC0 1.0 (quaternius.com) */
import Foundation

final class PeopleSrc { let g: GLTF, tex: [Texture]; var body = "", k = 1.0
    init(_ g: GLTF, _ tex: [Texture]) { self.g = g; self.tex = tex } }
final class PeopleT { var ready = false, n = 0, fail = 0; var male: PeopleSrc? = nil, female: PeopleSrc? = nil; var seen: Int? = nil
    var _sync: (PersonGroup) -> Void = { w in pplSync(w) }   // PE._sync=sync (디버그/시험용, 84-cabin 승무원도 사용)
}
let PEOPLE = PeopleT()

final class PplMap { let j: Group; var A = Quaternion(); init(_ j: Group) { self.j = j } }
final class PplOrd { let b: Bone, rest: Quaternion, m: PplMap?; init(_ b: Bone, _ r: Quaternion, _ m: PplMap?) { self.b = b; rest = r; self.m = m } }
final class PplState {
    let K: Group, sk: SkinnedMesh, order: [PplOrd], topP: Quaternion, top: Bone, u: PersonU
    var W: [ObjectIdentifier: Quaternion] = [:], dq: [String: Quaternion] = [:]
    init(_ K: Group, _ sk: SkinnedMesh, _ order: [PplOrd], _ topP: Quaternion, _ top: Bone, _ u: PersonU) { self.K = K; self.sk = sk; self.order = order; self.topP = topP; self.top = top; self.u = u }
}
private enum PplErr: Error { case missing }

private let PREG: [(String, Int)] = [("clavicle", 0), ("upperarm", 0), ("lowerarm", 0), ("spine", 1), ("pelvis", 2), ("thigh", 2), ("calf", 2), ("foot", 3), ("ball", 3)]
private let PBMAP: [(String, String)] = [("pelvis", "body"), ("spine_01", "tor"), ("Head", "hd")] // + 팔/다리는 좌우 판별 후
private let _q = Quaternion(), _q2 = Quaternion()

private func pplMatColor(_ m: Material) -> Color? {
    if let s = m as? MeshStandardMaterial { return s.color }; if let b = m as? MeshBasicMaterial { return b.color }; return nil
}
private func pplColOf(_ o: Object3D?) -> Color? {
    var c: Color? = nil
    o?.traverse { m in if c == nil, let me = m as? Mesh, let col = pplMatColor(me.material) { c = Color(col) } }
    return c
}

/* ---------- 원본 준비: 옷 영역(뼈 가중치) 속성 ---------- */
private func prepSrc(_ s: PeopleSrc) {
    let root = s.g.scene; var body: (o: SkinnedMesh, n: Double)? = nil
    root.traverse { o in
        if let sm = o as? SkinnedMesh { let n = sm.geometry.index != nil ? Double(sm.geometry.index!.count) / 3 : 0; if body == nil || n > body!.n { body = (sm, n) } }
    }
    s.body = body!.o.name
    root.traverse { o in
        guard let sm = o as? SkinnedMesh else { return }
        let g = sm.geometry
        let bn: [Int] = sm.skeleton.bones.map { b in for (k, v) in PREG { if b.name.hasPrefix(k) { return v } }; return -1 }
        guard let si = g.attributes["skinIndex"], let sw = g.attributes["skinWeight"] else { return }
        let N = si.array.count / si.itemSize; var r = [Float](repeating: 0, count: N * 4)
        for i in 0..<N { for c in 0..<4 { let w = sw.array[i * 4 + c], b = bn[Int(si.array[i * 4 + c])]; if w > 0 && b >= 0 { r[i * 4 + b] += w } } }
        g.setAttribute("aReg", BufferAttribute(r, 4))
    }
    // 모델 키(머리 꼭대기) — 기존 인물(도형) 키 1.78 에 맞춤
    let bb = Box3().setFromObject(root); s.k = 1.78 / (bb.max.y - bb.min.y)
}

/* ---------- 재질: 피부 텍스처 + 영역별 옷 색 + 조끼 반사띠 ---------- */
private func mkMat(_ tex: Texture, _ c: (shirt: Color, vest: Color, pants: Color)) -> MeshStandardMaterial {
    let m = MeshStandardMaterial(["map": tex, "roughness": 0.78, "metalness": 0])
    let uu: [String: UniformValue] = ["uShirt": UniformValue(c.shirt), "uVest": UniformValue(c.vest), "uPants": UniformValue(c.pants), "uBoot": UniformValue(Color(0x15171a)), "uRefl": UniformValue(Color(0xd9dde2))]
    m.userData["u"] = uu
    m.onBeforeCompile = { sh in
        for (k, v) in uu { sh.uniforms[k] = v }
        sh.vertexShader = ("@attribute float4 aReg;\n" + sh.vertexShader)
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float4 vReg;\n@varying float3 vBind;")
            .replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\nvReg=aReg;vBind=position;\n// 옷 두께: 몸에 딱 붙지 않게 영역별로 살짝 부풀림(셔츠·조끼·바지·작업화)\ntransformed+=normal*dot(clamp(aReg,float4(0.),float4(1.)),float4(.012,.03,.018,.016));")
        sh.fragmentShader = sh.fragmentShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float4 vReg;\n@varying float3 vBind;")
            .replacingOccurrences(of: "#include <map_fragment>", with: """
#include <map_fragment>
{float3 t=diffuseColor.rgb;float l=dot(t,float3(.3,.59,.11));float sh_=clamp(.82+.5*(l-.45),.7,1.05);
 float y=vBind.y,ax=abs(vBind.x);
 // 조끼 반사띠: 가슴·배 두 줄 + 앞면 세로 두 줄
 float band=step(abs(y-1.13),.022)+step(abs(y-1.23),.022)+step(abs(ax-.095),.016)*step(1.24,y)*step(y,1.44)*step(0.,vBind.z);
 float3 vest=mix(u.uVest,u.uRefl,float3(clamp(band,0.,1.)));
 float3 c=t;
 c=mix(c,u.uPants*sh_,float3(smoothstep(.4,.6,vReg.z)));
 c=mix(c,u.uShirt*sh_,float3(smoothstep(.4,.6,vReg.x)));
 c=mix(c,vest*sh_,float3(smoothstep(.4,.6,vReg.y)));
 c=mix(c,u.uBoot*sh_,float3(smoothstep(.4,.6,vReg.w)));
 diffuseColor.rgb=c;}
""")
    }
    m.customProgramCacheKey = { "pplCloth" }; return m
}

/* ---------- 인물 하나 바꾸기 ---------- */
private func keepGear(_ w: PersonGroup, _ u: PersonU) -> [(Object3D, String, Double)] {
    var keep: [(Object3D, String, Double)] = []
    u.hd.traverse { o in
        guard let me = o as? Mesh else { return }
        let p = me.geometry.parameters, t = me.geometry.type
        if (t == "SphereGeometry" && abs((p["radius"] ?? 0) - 0.135) < 1e-4) || (t == "CylinderGeometry" && (abs((p["radiusTop"] ?? 0) - 0.148) < 1e-4 || abs((p["radiusTop"] ?? 0) - 0.055) < 1e-4)) || (t == "TorusGeometry" && abs((p["radius"] ?? 0) - 0.128) < 1e-4) { keep.append((o, "Head", 0)) }
    }
    if u.pad { for o in u.arms[0].el.children { if let me = o as? Mesh, me.geometry.type == "BoxGeometry", abs((me.geometry.parameters["width"] ?? 0) - 0.22) < 1e-4 { keep.append((o, "lowerarm", u.arms[0].s)) } } }
    return keep
}
private func pplIsIn(_ o: Object3D, _ K: Object3D) -> Bool { var p: Object3D? = o; while let x = p { if x === K { return true }; p = x.parent }; return false }

private func pplConvert(_ w: PersonGroup) throws {
    guard let u = w.p, w.userData["ppl"] == nil else { return }
    let PE = PEOPLE
    let rr: Double = random(); let fem = rr < 0.3; let S_ = (fem ? PE.female : PE.male)!
    let skin = pplColOf(u.hd) ?? Color(0xd09a72), dark = (skin.r * 0.3 + skin.g * 0.59 + skin.b * 0.11) < 0.3
    let c = (vest: pplColOf(u.tor) ?? Color(0xf97316), shirt: pplColOf(u.arms[0].sh) ?? Color(0x334155), pants: pplColOf(u.legs[0].hip) ?? Color(0x1f2a3a))
    let K = Group(); K.name = "pplModel"; K.rotation.y = Double.pi; K.scale.setScalar(S_.k)
    let M = SkeletonUtils.clone(S_.g.scene); K.add(M)
    let mat = mkMat(S_.tex[dark ? 1 : 0], c), dkm = MeshStandardMaterial(["color": 0x1a1410, "roughness": 0.6])
    var sk: SkinnedMesh? = nil
    M.traverse { o in
        if let sm = o as? SkinnedMesh { sm.frustumCulled = false; sm.castShadow = true; sm.receiveShadow = true; if sm.name == S_.body { sm.material = mat; sk = sm } else { sm.material = dkm } }
    }
    guard let sk = sk else { return }
    // 원래 관절을 잠시 쉬는 자세로
    var J: [Group] = [u.body, u.tor, u.hd]
    for a in u.arms { J.append(a.sh); J.append(a.el) }
    for l in u.legs { J.append(l.hip); J.append(l.kn); J.append(l.ft) }
    let sv = J.map { $0.quaternion.clone() }, by = u.body.position.y
    J.forEach { _ = $0.quaternion.identity() }; u.body.position.y = 0
    w.add(K); w.updateMatrixWorld(true)
    // 뼈 ↔ 관절 짝: 좌우는 실제 위치(w 공간 x)로
    let bones = sk.skeleton.bones; var byN: [String: Bone] = [:]; for b in bones { byN[b.name] = b }
    let wInv = _q2.copy(w.getWorldQuaternion(_q)).invert().clone()
    func wq(_ o: Object3D) -> Quaternion { return wInv.clone().multiply(o.getWorldQuaternion(Quaternion())) } // w 공간 회전
    func wx(_ o: Object3D) -> Double { return w.worldToLocal(o.getWorldPosition(Vector3())).x }
    func side(_ nm: String) throws -> [(Bone, Double)] {
        guard let L = byN[nm + "_l"], let R = byN[nm + "_r"] else { throw PplErr.missing }
        return [(L, jsSign(wx(L))), (R, jsSign(wx(R)))]
    }
    var map: [ObjectIdentifier: PplMap] = [:]; var mapOrder: [Bone] = [] // bone → {j:관절, A:정렬된 쉬는 자세(w 공간)}
    func mset(_ b: Bone, _ e: PplMap) { if map[ObjectIdentifier(b)] == nil { mapOrder.append(b) }; map[ObjectIdentifier(b)] = e }
    for (bn, jn) in PBMAP { if let b = byN[bn] { mset(b, PplMap(jn == "body" ? u.body : jn == "tor" ? u.tor : u.hd)) } }
    for nm in ["thigh", "calf", "foot"] {
        for (b, s) in try side(nm) { if let L = u.legs.first(where: { $0.s == s }) { mset(b, PplMap(nm == "thigh" ? L.hip : nm == "calf" ? L.kn : L.ft)) } }
    }
    var arm: [Double: [String: Bone]] = [:]
    for nm in ["upperarm", "lowerarm"] {
        for (b, s) in try side(nm) { if let R = u.arms.first(where: { $0.s == s }) { mset(b, PplMap(nm == "upperarm" ? R.sh : R.el)); arm[s, default: [:]][nm] = b } }
    }
    for b in mapOrder { map[ObjectIdentifier(b)]!.A = wq(b) }
    // T자세 팔 → 아래로 내린 자세(살짝 바깥·뒤로)
    for s in [-1.0, 1.0] {
        guard let a = arm[s], let up = a["upperarm"] else { continue }
        guard let hand = byN[up.name.replacingOccurrences(of: "upperarm", with: "hand")] else { throw PplErr.missing }
        let p0 = w.worldToLocal(up.getWorldPosition(Vector3())), p1 = w.worldToLocal(hand.getWorldPosition(Vector3()))
        let qa = Quaternion().setFromUnitVectors(p1.sub(p0).normalize(), Vector3(s * 0.16, -1, 0.04).normalize())
        for b in [a["upperarm"], a["lowerarm"]] { if let b = b, let e = map[ObjectIdentifier(b)] { e.A.premultiply(qa) } }
    }
    // 뼈 순서(부모 먼저)와 비대상 뼈의 쉬는 회전
    var order: [PplOrd] = []; sk.skeleton.bones[0].parent?.updateMatrixWorld(true)
    guard let top = bones.first(where: { !($0.parent is Bone) }), let topParent = top.parent else { throw PplErr.missing }
    let topP = wq(topParent)
    top.traverse { b in if let bb = b as? Bone { order.append(PplOrd(bb, bb.quaternion.clone(), map[ObjectIdentifier(bb)])) } }
    let st = PplState(K, sk, order, topP, top, u)
    w.userData["ppl"] = st; if !pplSync(w) { throw PplErr.missing }; K.updateMatrixWorld(true)
    // 장비(안전모·귀마개·태블릿)를 새 뼈에 옮겨 붙임
    for (o, bn, s) in keepGear(w, u) {
        var b: Bone? = byN[bn]; if bn == "lowerarm" { b = arm[s]?["lowerarm"] }
        if let b = b { if bn == "Head" { o.position.y -= 0.022 } /* 새 머리 모양에 맞춰 살짝 내림 */; _ = b.attach(o); o.userData["pplGear"] = 1 }
    }
    // 도형 몸 숨김
    w.traverse { o in if o is Mesh && !(o is SkinnedMesh) && o.userData["pplGear"] == nil && !pplIsIn(o, K) { o.visible = false } }
    for (i, j) in J.enumerated() { j.quaternion.copy(sv[i]) }; u.body.position.y = by
    PE.n += 1
}

/* ---------- 매 프레임: 관절 회전 → 뼈 ---------- */
@discardableResult func pplSync(_ w: PersonGroup) -> Bool {
    guard let st = w.userData["ppl"] as? PplState else { return false }
    let u = st.u
    func D(_ k: String) -> Quaternion { if let q = st.dq[k] { return q }; let q = Quaternion(); st.dq[k] = q; return q }
    // 관절의 w 공간 회전(지역 회전 누적)
    let b = D("body"); b.copy(u.body.quaternion)
    let t = D("tor"); t.copy(b).multiply(u.tor.quaternion)
    let h = D("hd"); h.copy(t).multiply(u.hd.quaternion)
    var jq: [ObjectIdentifier: Quaternion] = [ObjectIdentifier(u.body): b, ObjectIdentifier(u.tor): t, ObjectIdentifier(u.hd): h]
    for (i, a) in u.arms.enumerated() { let s = D("s" + String(i)), e = D("e" + String(i)); s.copy(t).multiply(a.sh.quaternion); e.copy(s).multiply(a.el.quaternion); jq[ObjectIdentifier(a.sh)] = s; jq[ObjectIdentifier(a.el)] = e }
    for (i, l) in u.legs.enumerated() {
        let p = D("h" + String(i)), k = D("k" + String(i)), f = D("f" + String(i))
        p.copy(b).multiply(l.hip.quaternion); k.copy(p).multiply(l.kn.quaternion); f.copy(k).multiply(l.ft.quaternion)
        jq[ObjectIdentifier(l.hip)] = p; jq[ObjectIdentifier(l.kn)] = k; jq[ObjectIdentifier(l.ft)] = f
    }
    for o in st.order {
        var pW: Quaternion
        if o.b === st.top { pW = st.topP } else { guard let par = o.b.parent, let q = st.W[ObjectIdentifier(par)] else { return false }; pW = q }
        let cur = st.W[ObjectIdentifier(o.b)] ?? Quaternion()
        if let m = o.m {
            guard let jj = jq[ObjectIdentifier(m.j)] else { return false }
            cur.copy(jj).multiply(m.A); o.b.quaternion.copy(_q.copy(pW).invert().multiply(cur))
        } else { o.b.quaternion.copy(o.rest); cur.copy(pW).multiply(o.rest) }
        st.W[ObjectIdentifier(o.b)] = cur
    }
    st.K.position.y = u.body.position.y
    return true
}

func ext82_initPeople() {
    if rxT("[?&]oldppl", Query.search) { return }
    let PE = PEOPLE; let BASE = "assets/people/"
    /* ---------- 자료 불러오기 ---------- */
    let gl = GLTFLoader().setKTX2Loader(getKTX2())
    func ktx(_ f: String, _ ok: @escaping (Texture) -> Void, _ err: @escaping (Error) -> Void) {
        getKTX2().loadAsync(BASE + f) { r in
            switch r { case .success(let t): t.colorSpace = SRGBColorSpace; t.flipY = false; t.anisotropy = 4; ok(t); case .failure(let e): err(e) }
        }
    }
    var gm: GLTF? = nil, gf: GLTF? = nil, ml: Texture? = nil, md: Texture? = nil, fl: Texture? = nil, fd: Texture? = nil
    let all = PromiseAll(6) { err in
        if err != nil { PE.fail += 1; return } // 모델 불러오기 실패 → 기존 도형 인물 유지
        guard let gm = gm, let gf = gf, let ml = ml, let md = md, let fl = fl, let fd = fd else { PE.fail += 1; return }
        PE.male = PeopleSrc(gm, [ml, md]); PE.female = PeopleSrc(gf, [fl, fd]); prepSrc(PE.male!); prepSrc(PE.female!); PE.ready = true; scan()
    }
    func scan() {
        if !PE.ready { return }
        for w in PPL where w.userData["ppl"] == nil { do { try pplConvert(w) } catch { PE.fail += 1; w.userData["ppl"] = 0 } }
    }
    gl.loadAsync(BASE + "male.glb") { r in switch r { case .success(let g): gm = g; all.ok(); case .failure(let e): all.fail(e) } }
    gl.loadAsync(BASE + "female.glb") { r in switch r { case .success(let g): gf = g; all.ok(); case .failure(let e): all.fail(e) } }
    ktx("male_light.ktx2", { ml = $0; all.ok() }, { all.fail($0) }); ktx("male_dark.ktx2", { md = $0; all.ok() }, { all.fail($0) })
    ktx("female_light.ktx2", { fl = $0; all.ok() }, { all.fail($0) }); ktx("female_dark.ktx2", { fd = $0; all.ok() }, { all.fail($0) })
    /* ---------- 연결: 새로 생기는 인물도 바꾸고, pplTick 뒤에 뼈 맞춤 ---------- */
    let tick = pplTickHook
    pplTickHook = { dt in
        tick(dt); if !PE.ready { return }
        if PPL.count != PE.seen { PE.seen = PPL.count; scan() }
        for w in PPL { if w.userData["ppl"] is PplState && w.visible { pplSync(w) } }
    }
}
