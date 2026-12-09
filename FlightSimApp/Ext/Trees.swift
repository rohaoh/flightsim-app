// js/ext/80-trees.js : 나무 LOD
/* ===== 나무 LOD (CC0: Poly Haven "Fir Tree 01" 침엽수 / "Tree Small 02" 활엽수) =====
 거리 단계
  ~150m      : 실제 GLB 모델(LOD0: 단순화한 줄기 + 잎 군집 카드), 인스턴싱, 셰이더 바람 흔들림
  150m~1.5km : 고해상 팔면체(반구) 임포스터 2048 — 12x12 시점, 3시점 보간, 구운 법선으로 조명, 나무 윤곽에 맞춘 팔각 카드
  1.5km~     : 저해상 임포스터 512 — 한 시점만, 법선 조회 없음
  단계 사이는 화면 디더링으로 교차 전환(같은 잡음값을 서로 보완해 구멍·겹침 없이).
 - 기존 나무 배치(buildTreeChunk 의 위치·회전·크기·색조)는 그대로 쓰고, 만든 InstancedMesh 를 임포스터로 바꿔 끼운다.
 - 자산 로드에 실패하면 기존 절차 나무가 그대로 남는다(대체 경로). ?oldtrees 로 끌 수 있음.
 (셰이더 조각은 GLSL 대신 MSL 규약: 유니폼은 u.<이름>, 텍스처는 t_<이름>/s_<이름>, 헬퍼 함수는 uniform 을 인자로 받는다.
  GLSL 의 flat varying 은 인스턴스당 상수라 일반 varying 으로 옮긴다) */
import Foundation

final class TreeEnt { let sp: String, x: Double, y: Double, z: Double, r: Double, s: Double, c: [Float]
    init(_ sp: String, _ x: Double, _ y: Double, _ z: Double, _ r: Double, _ s: Double, _ c: [Float]) { self.sp = sp; self.x = x; self.y = y; self.z = z; self.r = r; self.s = s; self.c = c } }
final class TreeImp { var N = 12.0, rad = 0.5, ctr = [0.0, 0.5, 0.0], oct: [[Double]] = [], H = 0.0 }
final class TreeSp { let I: TreeImp, mat: MeshStandardMaterial, geo: BufferGeometry, parts: [InstancedMesh]
    init(_ I: TreeImp, _ mat: MeshStandardMaterial, _ geo: BufferGeometry, _ parts: [InstancedMesh]) { self.I = I; self.mat = mat; self.geo = geo; self.parts = parts } }
final class TreesT {
    var ready = false; var sp: [String: TreeSp] = [:]; var grid: [String: [TreeEnt]] = [:]
    var conv = 0, inst = 0, near = 0
    var force: () -> Void = {}
}
let TREES = TreesT()

private let tMOB = matchMedia("(pointer:coarse)")
private let tNEAR: Double = tMOB ? 110 : 150, tFADE = 12.0, tFAR = 1500.0, tFARF = 100.0, tNEARMAX: Int = tMOB ? 260 : 900
private let tSPN = ["fir", "broad"]

// MSL 헬퍼 (GLSL 의 DITH / WIND 와 같은 식)
private let T_DITH = "float tDith(float2 p){return fract(52.9829189*fract(dot(p,float2(.06711056,.00583715))));}\n"
private let T_WIND = "float3 tWind(float uT,float3 c,float hh,float s){float sw=hh*hh*.015*s;return float3(sin(uT*1.4+c.x*.07+c.z*.05)*sw,0.,cos(uT*1.15+c.z*.06+c.x*.03)*sw*.8);}\n"

/* ---------- 임포스터 재질 ---------- */
private func impMat(_ I: TreeImp, _ tc: Texture, _ tn: Texture, _ tl: Texture) -> MeshStandardMaterial {
    let m = MeshStandardMaterial(["color": 0xffffff, "roughness": 0.9, "metalness": 0, "alphaTest": 0.5, "alphaToCoverage": true, "side": DoubleSide])
    m.onBeforeCompile = { sh in
        sh.uniforms["uT"] = TU; sh.uniforms["uC"] = UniformValue(tc); sh.uniforms["uNm"] = UniformValue(tn); sh.uniforms["uL"] = UniformValue(tl); sh.uniforms["uN"] = UniformValue(I.N)
        sh.uniforms["uCtr"] = UniformValue(Vector3(I.ctr[0], I.ctr[1], I.ctr[2])); sh.uniforms["uRad"] = UniformValue(I.rad); sh.uniforms["uNear"] = UniformValue(tNEAR); sh.uniforms["uFar"] = UniformValue(tFAR)
        let vary = "@varying float2 vF0;\n@varying float2 vF1;\n@varying float2 vF2;\n@varying float2 vL0;\n@varying float2 vL1;\n@varying float2 vL2;\n@varying float3 vW;\n@varying float3 vAx;\n@varying float3 vAz;\n@varying float vD;\n"
        let vhelp = T_WIND + """
float3 oDec(float2 g,float uN){float2 p=g/(uN-1.)*2.-1.;float3 d=float3((p.x+p.y)*.5,0.,(p.x-p.y)*.5);d.y=max(1.-abs(d.x)-abs(d.z),0.);return normalize(d);}
float2 fLoc(float3 rel,float3 d,float uRad){float3 x=cross(float3(0.,1.,0.),d);x=length(x)<1e-5?float3(1.,0.,0.):normalize(x);float3 y=cross(d,x);return float2(dot(rel,x),dot(rel,y))/uRad;}

"""
        let bv = """
#include <begin_vertex>
float4x4 IM=instanceMatrix;float s=length(IM[0].xyz);float3 ax=IM[0].xyz/s,az=IM[2].xyz/s;float3 Cw=IM[3].xyz+(ax*u.uCtr.x+float3(0.,u.uCtr.y,0.)+az*u.uCtr.z)*s;
float3 V=normalize(cameraPosition-Cw);vD=length(cameraPosition-(IM[3].xyz+float3(0.,.5*s,0.)));
float3 dO=float3(dot(V,ax),max(V.y,0.),dot(V,az));dO=normalize(dO+float3(0.,1e-4,0.));
float3 dd=dO/(abs(dO.x)+abs(dO.y)+abs(dO.z));float2 g=clamp(float2(dd.x+dd.z,dd.x-dd.z)*.5+.5,float2(0.),float2(1.))*(u.uN-1.);
float2 gf=min(floor(g),float2(u.uN-2.)),f=g-gf;float2 a,b,c;
if(f.x+f.y<1.){a=gf;b=gf+float2(1.,0.);c=gf+float2(0.,1.);vW=float3(1.-f.x-f.y,f.x,f.y);}else{a=gf+float2(1.);b=gf+float2(0.,1.);c=gf+float2(1.,0.);vW=float3(f.x+f.y-1.,1.-f.x,1.-f.y);}
float3 rg=cross(float3(0.,1.,0.),V);rg=length(rg)<1e-4?ax:normalize(rg);float3 up=cross(V,rg);
float3 Pw=Cw+(rg*position.x+up*position.y)*u.uRad*s;
float hh=clamp((Pw.y-IM[3].y)/s,0.,1.);Pw+=tWind(u.uT,IM[3].xyz,hh,s);
float3 rl=(Pw-Cw)/s;float3 ro=float3(dot(rl,ax),rl.y,dot(rl,az));
vF0=a;vF1=b;vF2=c;vL0=fLoc(ro,oDec(a,u.uN),u.uRad);vL1=fLoc(ro,oDec(b,u.uN),u.uRad);vL2=fLoc(ro,oDec(c,u.uN),u.uRad);vAx=ax;vAz=az;
float3 rel=Pw-IM[3].xyz;float3 transformed=float3(dot(rel,ax),rel.y,dot(rel,az))/s;
"""
        sh.vertexShader = sh.vertexShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n" + vary + vhelp)
            .replacingOccurrences(of: "#include <begin_vertex>", with: bv)
        let fhelp = T_DITH + """
float2 tUV(float2 fr,float2 l,float uN){l=clamp(l,float2(-.985),float2(.985));return (fr+float2(l.x*.5+.5,.5-l.y*.5))/uN;}
float tIn(float2 l){return step(abs(l.x),1.)*step(abs(l.y),1.);}

"""
        let mf = """
float dn=tDith(gl_FragCoord.xy);if(dn>smoothstep(u.uNear-12.,u.uNear+12.,vD))discard_fragment();
bool lo=dn<smoothstep(u.uFar-100.,u.uFar+100.,vD);float4 tc;float3 tN;
if(lo){float2 fr=vW.x>=vW.y&&vW.x>=vW.z?vF0:(vW.y>=vW.z?vF1:vF2);float2 l=vW.x>=vW.y&&vW.x>=vW.z?vL0:(vW.y>=vW.z?vL1:vL2);tc=t_uL.sample(s_uL,tUV(fr,l,u.uN));tc.a*=tIn(l);tN=float3(0.,1.,0.);}
else{float4 c0=t_uC.sample(s_uC,tUV(vF0,vL0,u.uN)),c1=t_uC.sample(s_uC,tUV(vF1,vL1,u.uN)),c2=t_uC.sample(s_uC,tUV(vF2,vL2,u.uN));
 float3 w=vW*float3(c0.a*tIn(vL0),c1.a*tIn(vL1),c2.a*tIn(vL2));float ws=w.x+w.y+w.z;
 tc=float4((c0.rgb*w.x+c1.rgb*w.y+c2.rgb*w.z)/max(ws,1e-4),ws/max(dot(vW,float3(tIn(vL0),tIn(vL1),tIn(vL2))),1e-4));
 tN=(t_uNm.sample(s_uNm,tUV(vF0,vL0,u.uN)).rgb*w.x+t_uNm.sample(s_uNm,tUV(vF1,vL1,u.uN)).rgb*w.y+t_uNm.sample(s_uNm,tUV(vF2,vL2,u.uN)).rgb*w.z)/max(ws,1e-4)*2.-1.;}
diffuseColor*=tc;
"""
        let nm = "{float3 nW=normalize(vAx*tN.x+float3(0.,tN.y,0.)+vAz*tN.z);normal=normalize((viewMatrix*float4(nW,0.)).xyz);}"
        sh.fragmentShader = sh.fragmentShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n" + vary + fhelp)
            .replacingOccurrences(of: "#include <map_fragment>", with: mf)
            .replacingOccurrences(of: "#include <normal_fragment_maps>", with: nm)
    }
    m.customProgramCacheKey = { "tree-imp" }; return m
}
// 나무 윤곽 팔각형(바깥 둘레 순) → 삼각형 부채
private func octGeo(_ oct: [[Double]]) -> BufferGeometry {
    var p: [Float] = [0, 0, 0]; for v in oct { p.append(Float(v[0])); p.append(Float(v[1])); p.append(0) }
    var ix: [Int] = []; for i in 0..<8 { ix.append(0); ix.append(1 + i); ix.append(1 + (i + 1) % 8) }
    let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(p, 3))
    g.setAttribute("normal", BufferAttribute((0..<27).map { $0 % 3 == 2 ? Float(1) : Float(0) }, 3)); g.setIndex(ix); return g
}

/* ---------- 가까운 GLB 재질(바람 + 디더) ---------- */
@discardableResult private func nearPatch(_ m: MeshStandardMaterial, _ leafN: Texture?) -> MeshStandardMaterial {
    m.alphaToCoverage = leafN != nil
    if leafN != nil { m.alphaTest = 0.45; m.normalMap = nil; m.side = DoubleSide }
    m.onBeforeCompile = { sh in
        sh.uniforms["uT"] = TU; sh.uniforms["uNear"] = UniformValue(tNEAR); if let ln = leafN { sh.uniforms["uLN"] = UniformValue(ln) }
        let vary = "@varying float vD;\n@varying float3 vON;\n@varying float3 vAx;\n@varying float3 vAz;\n"
        let bv = """
#include <begin_vertex>
{float4x4 IM=instanceMatrix;float s=length(IM[0].xyz);vAx=IM[0].xyz/s;vAz=IM[2].xyz/s;vD=length(cameraPosition-(IM[3].xyz+float3(0.,.5*s,0.)));vON=normal;
 float3 w=tWind(u.uT,IM[3].xyz,clamp(position.y,0.,1.),s)/s;transformed+=float3(dot(w,vAx),0.,dot(w,vAz));}
"""
        sh.vertexShader = sh.vertexShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n" + vary + T_WIND)
            .replacingOccurrences(of: "#include <begin_vertex>", with: bv)
        sh.fragmentShader = sh.fragmentShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n" + vary + T_DITH)
            .replacingOccurrences(of: "#include <clipping_planes_fragment>", with: "#include <clipping_planes_fragment>\nif(tDith(gl_FragCoord.xy)<=smoothstep(u.uNear-12.,u.uNear+12.,vD))discard_fragment();")
        if leafN != nil {
            sh.fragmentShader = sh.fragmentShader.replacingOccurrences(of: "#include <normal_fragment_maps>", with: """
{float3 n=t_uLN.sample(s_uLN,vUv).rgb*2.-1.;float3 cn=normalize(vON);if(!gl_FrontFacing)n-=2.*dot(n,cn)*cn;
 float3 nW=normalize(vAx*n.x+float3(0.,n.y,0.)+vAz*n.z);normal=normalize((viewMatrix*float4(nW,0.)).xyz);}
""")
        }
    }
    m.customProgramCacheKey = { "tree-near" + (leafN != nil ? "L" : "W") }; m.needsUpdate = true; return m
}

/* ---------- 자산 불러오기 ---------- */
private func loadSp(_ sp: String, _ done: @escaping (Error?) -> Void) {
    let b = "assets/trees/" + sp + "/"
    var I: TreeImp? = nil; var tc: Texture? = nil, tn: Texture? = nil, tl: Texture? = nil; var g: GLTF? = nil
    let all = PromiseAll(5) { err in
        if let e = err { done(e); return }
        guard let I = I, let tc = tc, let tn = tn, let tl = tl, let g = g else { done(LoaderError.badFormat(sp)); return }
        tn.colorSpace = NoColorSpace
        for t in [tc, tn, tl] { t.anisotropy = Swift.min(4, R.capabilities.maxAnisotropy); t.needsUpdate = true }
        let mat = impMat(I, tc, tn, tl), geo = octGeo(I.oct), TINT = sp == "fir" ? Color(0.78, 0.95, 0.74) : Color(0.93, 1, 0.9); mat.color.copy(TINT) // 원본 알베도가 갈색 기운이 있어 지형 색감에 맞게 살짝 보정
        // LOD0 → 재질별 InstancedMesh(가까운 나무 공용)
        var parts: [InstancedMesh] = []; g.scene.updateMatrixWorld(true)
        g.scene.traverse { o in
            guard let me = o as? Mesh else { return }
            let leaf = me.material.name == "leaf_cards"
            guard let m = me.material.clone() as? MeshStandardMaterial else { return }
            let ln: Texture? = leaf ? (me.material as? MeshStandardMaterial)?.normalMap : nil; if let l = ln { l.colorSpace = NoColorSpace }
            nearPatch(m, ln); if leaf { m.color.copy(TINT) }
            let im = InstancedMesh(me.geometry, m, tNEARMAX); im.count = 0; im.frustumCulled = false; im.castShadow = !leaf && !tMOB; im.receiveShadow = false
            im.instanceMatrix.setUsage(.dynamic); im.setColorAt(0, Color(1, 1, 1)); im.instanceColor!.setUsage(.dynamic); im.name = "treeNear_" + sp; S.add(im); parts.append(im)
        }
        TREES.sp[sp] = TreeSp(I, mat, geo, parts); done(nil)
    }
    if let j = Assets.json(b + "imp.json") as? [String: Any] {
        let r = TreeImp(); r.N = jsD(j["N"]); r.rad = jsD(j["rad"]); r.H = jsD(j["H"])
        if let c = j["ctr"] as? [Any] { r.ctr = c.map { jsD($0) } }
        if let o = j["oct"] as? [[Any]] { r.oct = o.map { $0.map { jsD($0) } } }
        I = r; all.ok()
    } else { all.fail(LoaderError.notFound(b + "imp.json")) }
    let kt = getKTX2()
    kt.load(b + "imp_col.ktx2", { tc = $0; all.ok() }, { all.fail($0) })
    kt.load(b + "imp_nrm.ktx2", { tn = $0; all.ok() }, { all.fail($0) })
    kt.load(b + "imp_lo.ktx2", { tl = $0; all.ok() }, { all.fail($0) })
    TREES_GLTF.loadAsync(b + "lod0.glb") { r in switch r { case .success(let x): g = x; all.ok(); case .failure(let e): all.fail(e) } }
}
private let TREES_GLTF = GLTFLoader().setKTX2Loader(getKTX2())

/* ---------- 기존 InstancedMesh → 임포스터 ---------- */
private let _m = Matrix4(), _p = Vector3(), _q = Quaternion(), _s = Vector3(), _e = Euler()
private func treeConvert(_ im: InstancedMesh) -> InstancedMesh {
    let T = TREES
    if !T.ready || im.userData["tImp"] != nil || !(im.geometry === TG.pine || im.geometry === TG.oak) { return im }
    let sp = im.geometry === TG.pine ? "fir" : "broad", D = T.sp[sp]!, n = im.count, out = InstancedMesh(D.geo, D.mat, n)
    for k in 0..<n {
        im.getMatrixAt(k, _m); _m.decompose(_p, _q, _s); _e.setFromQuaternion(_q, .YXZ)
        let s = sp == "fir" ? _s.y * 1.02 : _s.y * 1.08; _q.setFromAxisAngle(V3(0, 1, 0), _e.y); _m.compose(_p, _q, _s.set(s, s, s)); out.setMatrixAt(k, _m)
        var c: [Float] = [1, 1, 1]; if let ic = im.instanceColor { c = [ic.array[k * 3], ic.array[k * 3 + 1], ic.array[k * 3 + 2]] }
        if out.instanceColor == nil { out.setColorAt(0, Color()) }
        for i in 0..<3 { out.instanceColor!.array[k * 3 + i] = c[i] }
        let e = TreeEnt(sp, _p.x, _p.y, _p.z, _e.y, s, c), key = String(Int(floor(_p.x / 400))) + "," + String(Int(floor(_p.z / 400)))
        T.grid[key, default: []].append(e)
    }
    out.instanceMatrix.needsUpdate = true; out.instanceColor!.needsUpdate = true
    out.castShadow = false; out.frustumCulled = false; out.userData = im.userData; out.userData["tImp"] = 1; out.visible = im.visible; out.name = "treeImp_" + sp
    S.remove(im); im.dispose(); S.add(out); T.conv += 1; T.inst += n; _tvN = -1; return out
}
private func treeConvertAll() { for i in 0..<TREEM.count { TREEM[i] = treeConvert(TREEM[i]) } }

func ext80_initTrees() {
    if rxT("[?&]oldtrees", Query.search) { return }
    let T = TREES
    // 이후 만들어지는 덩어리도 변환
    let bt = buildTreeChunkHook
    buildTreeChunkHook = { ci, cj in
        return Gen { gen in
            let n0 = TREEM.count; let inner = bt(ci, cj)
            while !inner.next() { gen.yield() }
            if T.ready { for i in n0..<TREEM.count { TREEM[i] = treeConvert(TREEM[i]) } }
        }
    }
    /* ---------- 가까운 나무 목록 갱신 ---------- */
    var lx = 1e9, lz = 1e9, lt = 0.0
    func nearTick() {
        if !T.ready { return }; let cp = C.position, now = performanceNow()
        if abs(cp.x - lx) + abs(cp.z - lz) < 4 && now - lt < 600 { return }; lx = cp.x; lz = cp.z; lt = now
        let r = tNEAR + tFADE + 4, r2 = r * r; var cnt: [String: Int] = ["fir": 0, "broad": 0]
        var gx = Int(floor((cp.x - r) / 400))
        while gx <= Int(floor((cp.x + r) / 400)) {
            var gz = Int(floor((cp.z - r) / 400))
            while gz <= Int(floor((cp.z + r) / 400)) {
                if let cell = T.grid[String(gx) + "," + String(gz)] {
                    for e in cell {
                        let dx = e.x - cp.x, dy = e.y + e.s * 0.5 - cp.y, dz = e.z - cp.z; if dx * dx + dy * dy + dz * dz > r2 { continue }
                        let k = cnt[e.sp]!; if k >= tNEARMAX { continue }; cnt[e.sp] = k + 1
                        _q.setFromAxisAngle(V3(0, 1, 0), e.r); _m.compose(_p.set(e.x, e.y, e.z), _q, _s.set(e.s, e.s, e.s))
                        for im in T.sp[e.sp]!.parts { im.setMatrixAt(k, _m); for i in 0..<3 { im.instanceColor!.array[k * 3 + i] = e.c[i] } }
                    }
                }
                gz += 1
            }
            gx += 1
        }
        for sp in tSPN {
            guard let D = T.sp[sp] else { continue }
            for im in D.parts { im.count = cnt[sp]!; im.visible = cnt[sp]! > 0; im.instanceMatrix.needsUpdate = true; im.instanceColor!.needsUpdate = true }
        }
        T.near = cnt["fir"]! + cnt["broad"]!
    }
    T.force = { lx = 1e9; nearTick() }
    func loop() { nearTick(); requestAnimationFrame { loop() } }
    loop()
    let all = PromiseAll(tSPN.count) { err in
        if err != nil { return } // 자산 로드 실패 → 기존 절차 나무 유지
        T.ready = true; treeConvertAll()
    }
    for sp in tSPN { loadSp(sp) { e in if let e = e { all.fail(e) } else { all.ok() } } }
}
