import Foundation

// ext/90-terrain.js: 지형 — 거리 LOD + 근거리 디테일 텍스처 혼합
/* ===== 지형: 거리 LOD + 근거리 디테일 텍스처 혼합 =====
 1) 거리 LOD: 지형 덩어리(2km)마다 같은 정점 격자를 쓰는 인덱스 3단계(1·2·4칸 간격)를 두고, 카메라와의 거리로 바꿔 끼운다.
    단계가 다른 이웃 사이 틈은 덩어리 안쪽 경계에 '치마(skirt)'를 내려 가린다(지도 바깥 가장자리는 제외).
    정점·색·법선은 그대로라 색/조명은 변하지 않고 먼 곳의 삼각형 수만 줄어든다. 충돌·고도는 terrain() 함수라 영향 없음.
 2) 디테일: 풀(결이 있는 잔무늬)·흙/모래(물결)·미세 요철(범프) 텍스처를 월드 좌표로 두 배율 혼합,
    정점색(풀/모래/기타)에 따라 섞고 1.5km 밖에서는 서서히 사라짐. 기존 4단계 질감·암벽 처리는 그대로 둔다.
 ?noterrlod 로 LOD 끄기. */

/// window.TERR_LOD
final class TerrLodT {
    var off = false
    var list: [Mesh] = [], seen: Set<ObjectIdentifier> = [], lv: [Int] = [0, 0, 0]
    var d1 = 0.0, d2 = 0.0, d3 = 0.0, skirt = 40.0
    var collect: () -> Void = {}
    var fr: () -> Int = { 0 }
}
var TERR_LOD: TerrLodT? = nil
/// window.TERR_DT
var TERR_DT: CanvasTexture? = nil

private let TERR_BUMP = "float3 tPerturb(float3 sp,float3 sn,float2 dH,float fd){float3 sx=normalize(dfdx(sp)),sy=normalize(dfdy(sp));float3 r1=cross(sy,sn),r2=cross(sn,sx);float det=dot(sx,r1)*fd;return normalize(abs(det)*sn-sign(det)*(dH.x*r1+dH.y*r2));}\n"

private func terrToI(_ x: Double) -> Int { return x.isFinite && abs(x) < 2e9 ? Int(x) : 0 }

func ext90t_initTerrain() {
    if tMat == nil { return }
    let MOB = TMB0, LOD = !rxT("[?&]noterrlod", Query.search)
    /* ---------- 디테일 텍스처(512, 타일링) ---------- */
    let DT: CanvasTexture = {
        let N = 512, c = Canvas2D(N, N), g = c.getContext("2d"), im = g.createImageData(N, N); var d = im.data
        let n4 = vnz(4), n16 = vnz(16), n32 = vnz(32), n64 = vnz(64), n128 = vnz(128), s16 = vnz(16), s64 = vnz(64)
        func W(_ f: (Double, Double) -> Double, _ x: Double, _ y: Double) -> Double { return f(jsMod(x / 2, 256), jsMod(y / 2, 256)) }
        let Nd = Double(N)
        for y in 0..<N {
            for x in 0..<N {
                let k = (y * N + x) * 4, xd = Double(x), yd = Double(y)
                // R: 풀 — 세로로 늘어난 잔무늬(풀잎 결) + 덩어리
                let bl = W(n128, xd, jsMod(yd * 0.25, Nd)), gr = 0.45 * bl + 0.3 * W(n64, xd, yd) + 0.25 * W(n16, xd, yd)
                // G: 흙/모래 — 물결 + 자갈
                let rp = 0.5 + 0.5 * sin((xd + W(s16, xd, yd) * 60) / Nd * 2 * Double.pi * 18), sd = 0.55 * rp + 0.3 * W(n32, xd, yd) + 0.15 * W(n128, xd, yd)
                // B: 높이(범프) — 여러 배율 합
                let h = 0.4 * W(n128, xd, yd) + 0.3 * W(n64, xd, yd) + 0.2 * W(n32, xd, yd) + 0.1 * W(n4, xd, yd)
                // A: 작은 돌/얼룩
                let pb = W(s64, xd, yd)
                d[k] = UInt8(Swift.max(0, Swift.min(255, terrToI(gr * 255)))); d[k + 1] = UInt8(Swift.max(0, Swift.min(255, terrToI(sd * 255))))
                d[k + 2] = UInt8(Swift.max(0, Swift.min(255, terrToI(h * 255)))); d[k + 3] = UInt8(Swift.max(0, Swift.min(255, terrToI(pb * 255))))
            }
        }
        im.data = d; g.putImageData(im, 0, 0)
        let t = CanvasTexture(c); t.wrapS = RepeatWrapping; t.wrapT = RepeatWrapping; t.anisotropy = Int(MAXA); t.premultiplyAlpha = false; t.name = "terrainDetail"; return t
    }()
    TERR_DT = DT
    let prev = tMat.onBeforeCompile
    tMat.onBeforeCompile = { sh in
        prev?(sh); sh.uniforms["uDet"] = UniformValue(DT); sh.uniforms["uDetK"] = UniformValue(MOB ? 0.7 : 1.0)
        sh.fragmentShader = sh.fragmentShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n" + TERR_BUMP)
            .replacingOccurrences(of: "#include <emissivemap_fragment>", with: """
{
  float dd=length(vTWP-cameraPosition),dw=(1.-smoothstep(250.,1500.,dd))*u.uDetK;
  if(dw>.001){float2x2 rr=float2x2(float2(.8,-.6),float2(.6,.8));float2 p=vTWP.xz;
   float4 a=t_uDet.sample(s_uDet,p*(1./9.)),b=t_uDet.sample(s_uDet,rr*p*(1./41.)+.37);
   float3 c=diffuseColor.rgb;float lum=dot(c,float3(.3,.59,.11))+1e-4;
   float gW=clamp((c.g-max(c.r,c.b))/lum*3.,0.,1.),sW=clamp((c.r-c.b)/lum*2.5-.35,0.,1.)*(1.-gW);
   float grass=(a.r*.6+b.r*.4),sand=(a.g*.6+b.g*.4),spot=a.a;
   float3 gT=mix(float3(.80,.86,.70),float3(1.12,1.10,.86),float3(grass))*(.86+.28*b.r);
   float3 sT=float3(.88+.24*sand)*mix(float3(1.),float3(.93,.9,.86),float3(smoothstep(.62,.8,spot)));
   float3 oT=float3(.9+.2*(a.b*.5+b.b*.5));
   float3 f=gT*gW+sT*sW+oT*(1.-gW-sW);
   diffuseColor.rgb=mix(c,c*f,float3(dw));}
 }
 #include <emissivemap_fragment>
""")
            .replacingOccurrences(of: "#include <normal_fragment_maps>", with: """
#include <normal_fragment_maps>
 {float dd=length(vTWP-cameraPosition),bw=(1.-smoothstep(40.,350.,dd))*u.uDetK;
  if(bw>.001){float2x2 rr=float2x2(float2(.8,-.6),float2(.6,.8));float2 p=vTWP.xz;float h=t_uDet.sample(s_uDet,p*(1./23.)).b*.35+t_uDet.sample(s_uDet,rr*p*(1./61.)+.37).b*.9;
   normal=tPerturb(-vViewPosition,normal,float2(dfdx(h),dfdy(h))*bw*.6,faceDirection);}}
""")
    }
    let _ck = tMat.customProgramCacheKey; tMat.customProgramCacheKey = { (_ck?() ?? "") + "|terrDet" }; tMat.needsUpdate = true

    /* ---------- 거리 LOD ---------- */
    if !LOD { let t = TerrLodT(); t.off = true; TERR_LOD = t; return }
    let n = Int(CS)
    func mkIdx(_ k: Int) -> IndexBuffer {
        var a: [UInt32] = []
        var j = 0
        while j < n { var i = 0; while i < n { let A = j * (n + 1) + i, B = A + k, C2 = A + k * (n + 1), D = C2 + k; a.append(contentsOf: [UInt32(A), UInt32(C2), UInt32(B), UInt32(B), UInt32(C2), UInt32(D)]); i += k }; j += k }
        return IndexBuffer(a)
    }
    let IDX: [IndexBuffer] = [tIdx, mkIdx(2), mkIdx(4)]
    let TL = TerrLodT(); TL.d1 = MOB ? 3500 : 4500; TL.d2 = MOB ? 7500 : 9500; TL.skirt = 40; TERR_LOD = TL
    func skirt(_ m: Mesh) {   // 안쪽 경계 4변에 아래로 내린 띠
        let g = m.geometry, P = g.attributes["position"]!.array, Nn = g.attributes["normal"]!.array, Cc = g.attributes["color"]!.array, U = g.attributes["uv"]!.array
        let x0 = m.position.x, z0 = m.position.z, ci = Int(jsRound((x0 - X0) / CH)), cj = Int(jsRound((z0 - Z0) / CH))
        var pos: [Float] = [], nor: [Float] = [], col: [Float] = [], uv: [Float] = [], ix: [UInt32] = []
        func edge(_ ids: [Int]) {
            let o = pos.count / 3
            for v in ids {
                for dy in [0.0, -TL.skirt] {
                    pos.append(P[v * 3]); pos.append(Float(Double(P[v * 3 + 1]) + dy)); pos.append(P[v * 3 + 2])
                    nor.append(Nn[v * 3]); nor.append(Nn[v * 3 + 1]); nor.append(Nn[v * 3 + 2])
                    col.append(Cc[v * 3]); col.append(Cc[v * 3 + 1]); col.append(Cc[v * 3 + 2])
                    uv.append(U[v * 2]); uv.append(U[v * 2 + 1])
                }
            }
            for i in 0..<(ids.count - 1) { let a = o + i * 2, b = a + 2; ix.append(contentsOf: [UInt32(a), UInt32(a + 1), UInt32(b), UInt32(b), UInt32(a + 1), UInt32(b + 1)]) }
        }
        func row(_ j: Int) -> [Int] { return (0...n).map { j * (n + 1) + $0 } }
        func colI(_ i: Int) -> [Int] { return (0...n).map { $0 * (n + 1) + i } }
        if cj > 0 { edge(row(0)) }; if cj < CNZ - 1 { edge(row(n)) }; if ci > 0 { edge(colI(0)) }; if ci < CNX - 1 { edge(colI(n)) }
        if ix.isEmpty { return }
        let sg = BufferGeometry(); sg.setAttribute("position", BufferAttribute(pos, 3)); sg.setAttribute("normal", BufferAttribute(nor, 3)); sg.setAttribute("color", BufferAttribute(col, 3)); sg.setAttribute("uv", BufferAttribute(uv, 2))
        let sm = Mesh(sg, tMat); sm.matrixAutoUpdate = false; sm.receiveShadow = true; sm.name = "terrSkirt"
        // 양면 대신 두 방향 삼각형을 모두 넣지 않고, 재질은 그대로(FrontSide) — 띠는 앞뒤 모두 보이도록 인덱스 복제
        var both = [UInt32](repeating: 0, count: ix.count * 2)
        for i in 0..<ix.count { both[i] = ix[i] }
        var i = 0; while i < ix.count { both[ix.count + i] = ix[i]; both[ix.count + i + 1] = ix[i + 2]; both[ix.count + i + 2] = ix[i + 1]; i += 3 }
        sg.setIndex(both)
        m.add(sm); m.userData["skirt"] = sm
    }
    func collect() {
        for o in S.children {
            if let m = o as? Mesh, m.material === tMat, m.geometry.index === tIdx, !TL.seen.contains(ObjectIdentifier(o)) { TL.seen.insert(ObjectIdentifier(o)); skirt(m); m.userData["lv"] = 0; TL.list.append(m) }
        }
    }
    var fr = 0, lc = 0.0
    func tick() {
        fr += 1; let now = performanceNow(); if now - lc > 1000 { lc = now; collect() }
        if fr & 3 != 0 { return }
        let cp = C.position; TL.lv = [0, 0, 0]
        for m in TL.list {
            let x0 = m.position.x, z0 = m.position.z, dx = Swift.max(x0 - cp.x, 0, cp.x - (x0 + CH)), dz = Swift.max(z0 - cp.z, 0, cp.z - (z0 + CH)), d = hypot(dx, dz, Swift.max(0, cp.y - 600) * 0.5)
            let want = d < TL.d1 ? 0 : d < TL.d2 ? 1 : 2; let lv = (m.userData["lv"] as? Int) ?? 0
            // 경계 근처 깜빡임 방지(히스테리시스)
            if want > lv && d < (want == 1 ? TL.d1 : TL.d2) + 250 { TL.lv[lv] += 1 }
            else { if want != lv { m.geometry.setIndex(IDX[want]); m.userData["lv"] = want }; TL.lv[want] += 1 }
        }
    }
    TL.collect = collect; TL.fr = { fr }
    func loop() { tick(); requestAnimationFrame { loop() } }
    loop()
}
