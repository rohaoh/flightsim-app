// ext/99e-lightpool.js 변환: 공항 투광등: 실시간 스포트 조명 대신 바닥 빛 웅덩이
/* ===== 공항 투광등: 실시간 스포트 조명 대신 바닥 빛 웅덩이 =====
 - 투광등 10개(SPOTS)가 모든 재질의 셰이더에 매 픽셀 계산돼 GPU 를 많이 씀(M1 에서 약 7ms).
 - 조명 계산에서는 빼고, 각 투광등이 비추는 바닥(타깃 높이 평면)에 같은 공식으로 빛을 더하는 원판을 그림:
   스포트 원뿔 각도·반그림자(penumbra)·거리 감쇠(decay 2, cutoff)·밝기(intensity) 그대로, 바닥 반사율은 콘크리트 기준.
 - 위치·밝기는 기존 spotUpd 가 매 프레임 SPOTS 에 넣는 값을 그대로 따라감(가까운 마스트 10개, 낮/밤 밝기).
 - 바닥 외(주기된 비행기·건물 벽)에는 투광등 빛이 안 비침. ?livespots 로 예전 실시간 조명. */
import Foundation

final class LPoolRec { let l: SpotLight, o: Mesh, m: ShaderMaterial; init(l: SpotLight, o: Mesh, m: ShaderMaterial) { self.l = l; self.o = o; self.m = m } }
final class LPoolT { var pools: [LPoolRec] = []; var ALB = 0.35 }
var LPOOL: LPoolT? = nil

func ext99e_initLightpool() {
    if rxT("[?&]livespots", Query.search) { return }
    if SPOTS.isEmpty { return }
    let ALB = 0.35   // 에이프런 콘크리트 반사율(대략)
    let VS = "vW=(modelMatrix*float4(position,1.)).xyz;float4 mv=viewMatrix*float4(vW,1.);vD=-mv.z;gl_Position=projectionMatrix*mv;"
    let FS = """
    float3 L=u.uPos-vW;float d=length(L);float3 l=L/d;
     float nl=max(l.y,0.);float ac=dot(-l,u.uDir);float sp=smoothstep(u.uCone,u.uPen,ac);
     float att=1./max(d*d,.01);att*=pow(clamp(1.-p4(d/u.uDist),0.,1.),2.);
     float3 c=u.uCol*u.uI*att*sp*nl*u.uAlb*.31830988;
     float f=0.;if(u.uFogT>.5&&u.uFogT<1.5)f=smoothstep(u.uFogA,u.uFogB,vD);else if(u.uFogT>1.5)f=1.-exp(-u.uFogA*u.uFogA*vD*vD);
     c*=1.-f;if(max(c.r,max(c.g,c.b))<1e-5)discard_fragment();gl_FragColor=float4(c,1.);
    """
    let G = CircleGeometry(1, 48); G.rotateX(-Double.pi / 2)
    let LP = LPoolT(); LPOOL = LP
    var pools: [LPoolRec] = []
    for l in SPOTS {
        let uni: [String: UniformValue] = ["uPos": UniformValue(Vector3()), "uDir": UniformValue(Vector3(0, -1, 0)), "uCol": UniformValue(Color(0xffffff)), "uI": UniformValue(0.0), "uDist": UniformValue(170.0), "uCone": UniformValue(0.0), "uPen": UniformValue(0.0), "uAlb": UniformValue(ALB), "uFogA": UniformValue(0.0), "uFogB": UniformValue(1.0), "uFogT": UniformValue(0.0)]
        let m = ShaderMaterial(["varyings": "float3 vW;float vD;", "pars": "float p4(float x){float y=x*x;return y*y;}", "vertexShader": VS, "fragmentShader": FS, "transparent": true, "depthWrite": false, "blending": AdditiveBlending, "toneMapped": false, "fog": false,
                                "polygonOffset": true, "polygonOffsetFactor": -4, "polygonOffsetUnits": -4, "uniforms": uni])
        let o = Mesh(G, m); o.name = "lightPool"; o.visible = false; o.renderOrder = 1; o.frustumCulled = true; o.matrixAutoUpdate = false; S.add(o)
        // 실제 조명은 조명 계산에서 영구 제외(레이어 31, 조명 정리 모듈도 건너뜀)
        l.userData["lpad"] = 1; l.layers.mask = 0; l.layers.enable(31)
        pools.append(LPoolRec(l: l, o: o, m: m))
    }
    LP.pools = pools; LP.ALB = ALB
    // 조명 정리(99d)가 이 모듈보다 먼저 목록을 만들었으면(로딩 중 첫 렌더가 먼저 돈 경우) 투광등이 목록에 남아 레이어 0 을 다시 켠다 →
    // 실시간 스포트가 켜진 채 웅덩이도 그려지고, 나중에 목록을 다시 만들 때 스포트 개수가 바뀌어 셰이더 약 230개가 재컴파일됐다(측정). 목록에서 빼 둔다.
    if let pl = PERF_LIGHT { pl.list = pl.list.filter { $0.userData["lpad"] == nil } }
    let D = Vector3(), T = Vector3()
    func upd() {
        let fg = S.fog, fe = S.fogExp2; var ft = 0.0, fa = 0.0, fb = 1.0
        if let f = fe { ft = 2; fa = f.density } else if let f = fg { ft = 1; fa = f.near; fb = f.far }
        for p in pools {
            let l = p.l, u = p.m.uniforms
            if !(l.intensity > 0) { p.o.visible = false; continue }
            l.updateMatrixWorld(); l.target.updateMatrixWorld(); let uPos = u["uPos"]!.vec3!; _ = l.getWorldPosition(uPos); _ = l.target.getWorldPosition(T)
            D.copy(T).sub(uPos); let len = D.length(); if len < 1e-4 { p.o.visible = false; continue }; u["uDir"]!.vec3!.copy(D).multiplyScalar(1 / len)
            u["uCol"]!.color!.copy(l.color); u["uI"]!.number = l.intensity; u["uDist"]!.number = l.distance; u["uCone"]!.number = cos(l.angle); u["uPen"]!.number = cos(l.angle * (1 - l.penumbra))
            u["uFogT"]!.number = ft; u["uFogA"]!.number = fa; u["uFogB"]!.number = fb
            // 바닥 평면(타깃 높이)에서 빛이 닿는 범위만큼 원판
            let h = Swift.max(0, uPos.y - T.y), r = (Swift.max(1, l.distance * l.distance - h * h)).squareRoot()
            p.o.matrix.makeScale(r, 1, r); p.o.matrix.setPosition(uPos.x, T.y + 0.05, uPos.z); p.o.matrixWorldNeedsUpdate = true; p.o.visible = true
        }
    }
    var bz = false
    R.wrapRender { _r in { sc, cam in
        if !bz && sc === S { bz = true; upd(); bz = false }
        _r(sc, cam)
    } }
}
