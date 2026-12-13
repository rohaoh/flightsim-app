// ext/92-ocean.js 변환
/* ===== 바다 고품질화: 실시간 평면 반사 · 수심(해안 거리 기반 해저 경사) · 날씨 따라 파고/흰파도 =====
 - 기존 ocean 메시(카메라 따라다니는 큰 평면)는 그대로 두고 재질만 새 셰이더로 교체(옛 재질은 ocean.userData.oldMat 에 보관).
 - 반사: 수면(y=0) 기준 거울 카메라로 장면(지형·구름·하늘·기체·건물)을 저해상도로 그려 파도 노멀로 일렁이게 섞음.
   모바일은 2프레임마다, 그래픽 '낮음'은 반사 끔(하늘 근사 반사만).
 - 수심: 육지 마스크 → 거리 변환 → 해안에서 멀어질수록 깊어지는 해저(대륙붕 경사 ~3%, 최대 250m).
   얕은 곳은 모래 바닥·물결 무늬(코스틱), 깊어질수록 청록 → 남색. 해안선 흰 거품.
 ?nowater 로 끄기. */
import Foundation

/// window.WATER
final class WaterT {
    var depthAt: (Double, Double) -> Double = { _, _ in 250 }
    var refl = true
    var DMAX = 250.0
    var mat: ShaderMaterial? = nil
    var U: [String: UniformValue] = [:]
    var fast = false
    var set: (Bool) -> Void = { _ in }
}
var WATER: WaterT? = nil

let OCEAN2_PARS = """
float h2(float2 p){return fract(sin(dot(p,float2(127.1,311.7)))*43758.5453);}
float vn(float2 p){float2 i=floor(p),f=fract(p);float2 u=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+float2(1.,0.)),u.x),mix(h2(i+float2(0.,1.)),h2(i+float2(1.,1.)),u.x),u.y);}
float2 vg(float2 p){float e=.07;return float2(vn(p+float2(e,0.))-vn(p-float2(e,0.)),vn(p+float2(0.,e))-vn(p-float2(0.,e)))/(2.*e);}
float2 wv(float2 p,float2 d,float k,float sp,float a,float dist,float t){d=normalize(d);float f=1.-smoothstep(6.2832/k*10.,6.2832/k*45.,dist);float ph=dot(p,d)*k+t*sp;return d*(cos(ph)+.35*cos(2.*ph+1.3))*a*f;}
float ifb(float2 p){float s=0.,a=.5;for(int i=0;i<3;i++){s+=a*abs(vn(p)*2.-1.);p=p*2.1+float2(3.1,7.7);a*=.5;}return s;}
"""

let OCEAN2_FRAG = """
 float t=u.t,night=u.night,useR=u.useR,wind=u.wind,rain=u.rain;
 float3 Vv=cameraPosition-vW;float dist=length(Vv);float3 V=Vv/dist;float2 p=vW.xz;
 float2 uv=(p-u.bx.xy)/u.bx.zw;float dep=1.,sd0=1.;
 if(uv.x>0.&&uv.x<1.&&uv.y>0.&&uv.y<1.){float4 q=t_dm2.sample(s_dm2,uv);dep=q.r;sd0=q.g;}else if(u.bx3.z>0.){float2 u3=(p-u.bx3.xy)/u.bx3.zw;if(u3.x>0.&&u3.x<1.&&u3.y>0.&&u3.y<1.){float4 q=t_dm3.sample(s_dm3,u3);dep=q.r;sd0=q.g;}}
 float dm=dep*dep*250.;
 float calm=mix(.3,1.,smoothstep(0.,6.,dm));float A=(.55+wind*1.1)*calm;
 float2 g=float2(0.);
 g+=wv(p,float2(1.,.35),.021,.62,.07,dist,t);g+=wv(p,float2(-.4,1.),.037,.85,.06,dist,t);g+=wv(p,float2(.8,-.7),.07,1.2,.05,dist,t);
 g+=wv(p,float2(-.9,-.5),.13,1.7,.042,dist,t);g+=wv(p,float2(.3,.95),.24,2.3,.035,dist,t);g+=wv(p,float2(-.7,.6),.47,3.1,.028,dist,t);g+=wv(p,float2(.95,.2),.9,4.3,.02,dist,t);
 float lf=1.-smoothstep(40.,900.,dist),mf=1.-smoothstep(300.,4000.,dist);
 g+=vg(p*.045+float2(t*.05,t*.03))*.09*mf;g+=vg(p*.22+float2(-t*.13,t*.09))*.07*lf;g+=vg(p*.9+float2(t*.4,-t*.3))*.05*(1.-smoothstep(20.,250.,dist));
 if(rain>0.){float2 rc=p*2.3;float2 ci=floor(rc);float rr=h2(ci+floor(t*2.));float ph=fract(t*2.+rr);float2 o=fract(rc)-.5-(float2(h2(ci+7.),h2(ci+3.))-.5)*.5;float rd=length(o);g+=o/max(rd,.01)*sin(rd*40.-ph*20.)*(1.-ph)*.06*rain*(1.-smoothstep(10.,120.,dist))*step(.4,rr);}
 g*=A;
 float3 N=normalize(float3(-g.x,1.,-g.y));
 // 먼 곳은 노멀 평탄화(반짝임 노이즈 방지), 대신 거칠기 증가
 float far_=smoothstep(800.,9000.,dist);N=normalize(mix(N,float3(0.,1.,0.),far_*.6));
 float nv=max(dot(N,V),0.);float F=.02+.98*pow(1.-nv,5.);F=mix(F,F*.75,far_);
 float3 R=reflect(-V,N);R.y=abs(R.y);float3 sn=normalize(u.sun);
 float3 sky=mix(u.hor,u.mid,pow(smoothstep(0.,.5,R.y),.6));sky=mix(sky,u.top,smoothstep(.15,.9,R.y));
 float3 refl=sky;
 if(useR>.5){float4 c=u.tm*float4(vW,1.);float2 ru=c.xy/c.w;ru+=N.xz*.045*(1.-far_*.7)/(1.+dist*.0006);ru=clamp(ru,.001,.999);float3 rc=t_tRefl.sample(s_tRefl,ru).rgb;refl=mix(sky,rc,.92);}
 // 물 몸체 색: 얕은 청록 → 깊은 남색, 얕은 곳은 모래 바닥 + 코스틱
 float3 shal=float3(.10,.55,.55),midc=float3(.03,.30,.40),deep=float3(.006,.06,.14);
 float3 wc=mix(shal,midc,smoothstep(1.5,18.,dm));wc=mix(wc,deep,smoothstep(14.,120.,dm));
 float caus=pow(ifb(p*.35+float2(t*.15,t*.1)),2.)*(1.-smoothstep(.5,7.,dm))*(1.-smoothstep(30.,300.,dist));
 float3 sand=float3(.78,.72,.55)*(.8+.2*vn(p*.08));wc=mix(sand*.9,wc,smoothstep(.2,4.5,dm));wc+=caus*.35*float3(.8,1.,.9)*clamp(sn.y,0.,1.);
 float day=.35+.65*clamp(sn.y*1.6,0.,1.);wc*=day*(1.-night*.85);
 // 파도 마루 산란(투과광)
 float crest=clamp((g.x+g.y)*2.5,0.,1.);wc+=float3(.02,.12,.10)*crest*pow(max(dot(-V,sn),0.)*.5+.5,3.)*day;
 float3 col=mix(wc,refl,F);
 // 태양 반사: GGX 근사, 거리 멀수록 거칠게(반짝이는 길)
 float3 H=normalize(sn+V);float nh=max(dot(N,H),0.);float rough=mix(.05,.24,far_)+wind*.06;float a2=rough*rough;float dn=nh*nh*(a2-1.)+1.;float D=a2/(3.1416*dn*dn);
 col+=u.sunCol*D*F*.9*(1.-night*.95)*smoothstep(-.02,.08,sn.y)*min(1.,dot(N,sn)*4.+.2);
 // 해안 거품 + 바람 흰파도
 float sh=1.-smoothstep(.0,.06,sd0);float fo=sh*(.5+.5*sin(sd0*160.-t*1.8+vn(p*.04)*6.))*(.55+.45*vn(p*.35+t*.25));
 float wcap=smoothstep(.62,.9,vn(p*.012+t*.02)*.6+vn(p*.07-t*.05)*.4)*smoothstep(.45,1.,wind)*(1.-far_);
 col=mix(col,float3(.93,.97,1.)*day,clamp(fo*.85+wcap*.6,0.,1.)*(1.-night*.7));
 col=mix(col,u.fogC,smoothstep(1800.,14000.,dist));
 gl_FragColor=float4(col,1.);
"""

/// TEMP-OCEAN: 디버그용 오션 셰이더 변형 (FS_OCEAN=clamp|nospec|flat)
func fsOceanVariant(_ src: String) -> String {
    switch ProcessInfo.processInfo.environment["FS_OCEAN"] ?? "" {
    case "clamp": return src.replacingOccurrences(of: "gl_FragColor=float4(col,1.);", with: "gl_FragColor=float4(min(col,float3(2.)),1.);")
    case "nospec": return src.replacingOccurrences(of: "col+=u.sunCol*D*F*.9", with: "col+=u.sunCol*0.*D*F*.9")
    case "flat": return src.replacingOccurrences(of: "gl_FragColor=float4(col,1.);", with: "gl_FragColor=float4(u.fogC,1.);")
    case "viz_dep": return src.replacingOccurrences(of: "gl_FragColor=float4(col,1.);", with: "gl_FragColor=float4(float3(dep),1.);")
    case "viz_sd": return src.replacingOccurrences(of: "gl_FragColor=float4(col,1.);", with: "gl_FragColor=float4(float3(sd0),1.);")
    case "viz_n": return src.replacingOccurrences(of: "gl_FragColor=float4(col,1.);", with: "gl_FragColor=float4(N*.5+.5,1.);")
    case "viz_f": return src.replacingOccurrences(of: "gl_FragColor=float4(col,1.);", with: "gl_FragColor=float4(float3(F),1.);")
    case "viz_wc": return src.replacingOccurrences(of: "gl_FragColor=float4(col,1.);", with: "gl_FragColor=float4(wc,1.);")
    case "notex": return src.replacingOccurrences(of: "float4 q=t_dm2.sample(s_dm2,uv);dep=q.r;sd0=q.g;", with: "dep=1.;sd0=1.;")
    case "nowave": return src.replacingOccurrences(of: " g*=A;", with: " g=float2(0.);")
    case "nofoam": return src.replacingOccurrences(of: "col=mix(col,float3(.93,.97,1.)*day,clamp(fo*.85+wcap*.6,0.,1.)*(1.-night*.7));", with: "")
    default: return src
    }
}

func ext92_initOcean() {
    if rxT("[?&]nowater", Query.search) || ocean == nil { return }
    guard let om0 = ocean.material as? ShaderMaterial, !om0.uniforms.isEmpty else { return }
    let MOB = matchMedia("(pointer:coarse)"), LOW = GFX == "low"
    let U0 = om0.uniforms, BX = (U0["bx"]!.value as! Vector4).clone()
    /* ---- 수심 텍스처: 해안 거리 변환 ---- */
    let DW = MOB ? 384 : 640, DH = Int(jsRound(Double(DW) * BX.w / BX.z)), N = DW * DH
    var land = [UInt8](repeating: 0, count: N), dist = [Float](repeating: 0, count: N)
    let cx = BX.z / Double(DW), cz = BX.w / Double(DH)
    for j in 0..<DH { for i in 0..<DW { let h = terrain(BX.x + (Double(i) + 0.5) * cx, BX.y + (Double(j) + 0.5) * cz); land[j * DW + i] = h > -0.3 ? 1 : 0 } }
    let INF = 1e9
    for k in 0..<N { dist[k] = land[k] != 0 ? 0 : Float(INF) }
    let a1 = abs(cx) != 0 ? abs(cx) : cx, b1 = cz, d1 = hypot(cx, cz, 0)
    for j in 0..<DH {
        for i in 0..<DW {
            let k = j * DW + i; var d = Double(dist[k]); if d == 0 { continue }
            if i > 0 { d = Swift.min(d, Double(dist[k - 1]) + a1) }
            if j > 0 {
                d = Swift.min(d, Double(dist[k - DW]) + b1)
                if i > 0 { d = Swift.min(d, Double(dist[k - DW - 1]) + d1) }
                if i < DW - 1 { d = Swift.min(d, Double(dist[k - DW + 1]) + d1) }
            }
            dist[k] = Float(d)
        }
    }
    for j in stride(from: DH - 1, through: 0, by: -1) {
        for i in stride(from: DW - 1, through: 0, by: -1) {
            let k = j * DW + i; var d = Double(dist[k]); if d == 0 { continue }
            if i < DW - 1 { d = Swift.min(d, Double(dist[k + 1]) + a1) }
            if j < DH - 1 {
                d = Swift.min(d, Double(dist[k + DW]) + b1)
                if i < DW - 1 { d = Swift.min(d, Double(dist[k + DW + 1]) + d1) }
                if i > 0 { d = Swift.min(d, Double(dist[k + DW - 1]) + d1) }
            }
            dist[k] = Float(d)
        }
    }
    var dd = [UInt8](repeating: 0, count: N * 4); let DMAX = 250.0
    for k in 0..<N {
        let d = Double(dist[k]) >= INF ? 4e4 : Double(dist[k])
        let dep = land[k] != 0 ? 0 : Swift.min(DMAX, 1.2 + d * 0.028 + pow(Swift.max(0, d - 2500) * 0.004, 1.6))
        let v = (dep / DMAX).squareRoot()
        dd[k * 4] = UInt8(jsRound(v * 255)); dd[k * 4 + 1] = UInt8(jsRound(Swift.min(1, d / 600) * 255)); dd[k * 4 + 3] = 255
    }
    let DT = DataTexture(dd, DW, DH, RGBAFormat); DT.minFilter = LinearFilter; DT.magFilter = LinearFilter; DT.needsUpdate = true
    let W = WaterT(); WATER = W
    let ddf = dd
    W.depthAt = { x, z in
        let i = Int(((x - BX.x) / cx).rounded(.down)), j = Int(((z - BX.y) / cz).rounded(.down))
        if i < 0 || j < 0 || i >= DW || j >= DH { return DMAX }
        let v = Double(ddf[(j * DW + i) * 4]) / 255; return v * v * DMAX
    }
    W.refl = !LOW; W.DMAX = DMAX

    /* ---- 반사 렌더 타깃 ---- */
    var rto = RenderTargetOptions(); rto.type = HalfFloatType; rto.colorSpace = LinearSRGBColorSpace
    let rt = RenderTarget(16, 16, rto); rt.texture.generateMipmaps = false
    let mc = PerspectiveCamera(), TM = Matrix4(), clipP = [Plane(Vector3(0, 1, 0), 0.35)], v1 = Vector3(), v2 = Vector3(), sz = Vector2()
    let UN: [String: UniformValue] = ["tRefl": UniformValue(rt.texture), "tm": UniformValue(TM), "useR": UniformValue(0.0), "dm2": UniformValue(DT), "wind": UniformValue(0.35), "rain": UniformValue(0.0),
        "cam": UniformValue(C.position), "dm3": UniformValue(DT), "bx3": UniformValue(Vector4(0, 0, 0, 0))]
    var uni = U0; for (k, v) in UN { uni[k] = v }
    let mat = ShaderMaterial(["polygonOffset": true, "polygonOffsetFactor": 1, "polygonOffsetUnits": 8, "uniforms": uni,
        "varyings": "float3 vW;", "pars": OCEAN2_PARS,
        "vertexShader": "float4 w=modelMatrix*float4(position,1.);vW=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;",
        "fragmentShader": fsOceanVariant(OCEAN2_FRAG)])
    ocean.userData["oldMat"] = ocean.material; ocean.material = mat; W.mat = mat; W.U = UN
    // 바다 평면을 넓혀 수평선 끝이 끊기지 않게(기존 40km → 120km)
    ocean.scale.set(3, 1, 3)

    /* ---- 반사 렌더 (ocean.onBeforeRender) ---- */
    var busy = false; var fr = 0; let FULLR = rxT("[?&]fullrefl", Query.search)
    ocean.onBeforeRender = { r, scene, cam, _, _, _ in
        if !W.refl || busy || cam !== C { return }
        if cam.position.y < 0.5 { UN["useR"]!.value = 0.0; return }
        do { let sp = (st != nil) ? st.v.length() : 0; W.fast = sp > (W.fast ? 75 : 90) }
        if (MOB || !FULLR) && !W.fast { let f0 = fr; fr += 1; if (f0 & 1) != 0 { return } } // 반사는 2프레임에 1번 갱신(직전 반사 텍스처와 그때의 변환행렬을 그대로 써서 어긋남 없음). ?fullrefl 이면 매 프레임
        busy = true; defer { busy = false }
        _ = r.getDrawingBufferSize(sz); let k = MOB ? 0.33 : (W.fast ? 0.44 : 0.5), w = Swift.max(64, Int(sz.x * k)), h = Swift.max(64, Int(sz.y * k))
        if rt.width != w || rt.height != h { rt.setSize(w, h) }
        cam.updateMatrixWorld(); mc.copy(cam)
        // 거울 카메라 (y=0 평면 기준)
        v1.setFromMatrixPosition(cam.matrixWorld); mc.position.set(v1.x, -v1.y, v1.z)
        v2.set(0, 0, -1).transformDirection(cam.matrixWorld).add(v1); mc.up.set(0, 1, 0).transformDirection(cam.matrixWorld); mc.up.y *= -1
        mc.lookAt(v2.x, -v2.y, v2.z); mc.updateMatrixWorld(); mc.projectionMatrix.copy(cam.projectionMatrix)
        TM.set(0.5, 0, 0, 0.5, 0, 0.5, 0, 0.5, 0, 0, 0.5, 0.5, 0, 0, 0, 1); TM.multiply(mc.projectionMatrix).multiply(mc.matrixWorldInverse)
        let ov = ocean.visible, old = r.getRenderTarget(), oc = r.clippingPlanes, sh = r.shadowMap.autoUpdate, xr = r.xr.enabled, fog = scene.fog
        ocean.visible = false; r.clippingPlanes = clipP; r.shadowMap.autoUpdate = false; r.xr.enabled = false
        if dome != nil { dome.position.copy(mc.position) }
        r.setRenderTarget(rt) /* r.state.buffers.depth.setMask(true): Metal 에는 GL 상태 없음 */; if r.autoClear == false { r.clear() }
        r.render(scene, mc)
        r.setRenderTarget(old); r.clippingPlanes = oc; r.shadowMap.autoUpdate = sh; r.xr.enabled = xr; ocean.visible = ov; scene.fog = fog
        if dome != nil { dome.position.copy(cam.position) }
        UN["useR"]!.value = 1.0
    }
    // 날씨 → 바람/파고/빗방울
    setInterval({
        var w = 0.35, rn = 0.0
        if let wxp = WXP { let h = wxp.here(); w = 0.3 + h.T.p * 0.55 * Swift.min(1, h.int + 0.2) + (h.k == "TS" ? 0.25 : 0); rn = h.T.rain ? Swift.min(1, h.int) : 0 }
        if let wx = WX, P != nil { let Wv = Vector3(); _ = wx.vec(Wv, P.position, 0, 50, 1); w = Swift.max(w, Swift.min(1, Wv.length() / 16)) }
        let uw = UN["wind"]!; uw.number += (Swift.min(1, w) - uw.number) * 0.2; UN["rain"]!.value = rn
    }, 500)
    W.set = { v in W.refl = v; UN["useR"]!.value = 0.0 }
    print("[ocean] 반사 " + (W.refl ? "ON" : "OFF") + " · 수심 " + String(DW) + "x" + String(DH))
}
