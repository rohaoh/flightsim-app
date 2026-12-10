// ext/94-ground.js 변환
/* ===== 지면 질감 업그레이드: 숲 바닥 · 원거리 변화 =====
 1) 숲 바닥: 나무 배치와 같은 숲 분포(nz 잡음)를 지도 크기 텍스처로 구워, 숲 아래 땅을
    낙엽·솔잎 갈색 + 이끼 녹색 얼룩 + 그늘로 바꿈. 멀리서는 숲 지붕처럼 짙은 녹색 덩어리로 보여 숲이 빽빽해 보임.
 2) 원거리 변화: 기존 디테일 텍스처가 1.5km 밖에서 사라지면 단색 초록 판처럼 보이던 문제 →
    300m·1.2km·5km 세 배율 잡음으로 풀색(누런 풀/짙은 풀/흙)을 섞어 어느 거리에서나 얼룩이 남게.
 3) 근거리: 숲 바닥 잔무늬(낙엽 조각)와 풀밭의 작은 꽃·마른풀 점.
 기존 지형 셰이더(TERRAIN_SHADER + 90-terrain 디테일)에 이어 붙임. ?noground 로 끄기. */
import Foundation

private let GROUND_PARS = """
float gH(float2 p){return fract(sin(dot(p,float2(127.1,311.7)))*43758.5453);}
float gN(float2 p){float2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(gH(i),gH(i+float2(1.,0.)),f.x),mix(gH(i+float2(0.,1.)),gH(i+float2(1.,1.)),f.x),f.y);}
"""
private let GROUND_FRAG = """
{
  float3 c=diffuseColor.rgb;float lum=dot(c,float3(.3,.59,.11))+1e-4;
  float gW=clamp((c.g-max(c.r,c.b))/lum*3.,0.,1.);
  float2 p=vTWP.xz;float dd=length(vTWP-cameraPosition);
  // 원거리 풀색 변화
  float m1=gN(p/310.),m2=gN(p/1250.+7.3),m3=gN(p/5200.+3.1);
  float3 dry=float3(1.18,1.08,.72),lush=float3(.78,.95,.74),soil=float3(1.05,.88,.7);
  float3 tint=mix(float3(1.),mix(lush,dry,smoothstep(.35,.75,m2)),.55);tint=mix(tint,soil,smoothstep(.72,.9,m1)*.35);tint*=.86+.28*m3;
  diffuseColor.rgb=mix(c,c*tint,gW*.85);
  // 숲 바닥 / 숲 지붕
  float2 fu=(p-u.uFB.xy)/u.uFB.zw;
  if(fu.x>0.&&fu.x<1.&&fu.y>0.&&fu.y<1.){float4 fm=t_uFor.sample(s_uFor,fu);float fo=max(fm.r,fm.g*.8)*gW;
   if(fo>.01){float n1=gN(p/1.7),n2=gN(p/6.3+4.1),n3=gN(p/23.+1.7);
    float3 litter=mix(float3(.26,.20,.12),float3(.38,.30,.17),n1);float3 moss=float3(.17,.26,.10)*(.85+.3*n2);
    float3 floorC=mix(litter,moss,smoothstep(.4,.7,n3))*(.72+.28*n2);
    float3 canopy=mix(float3(.10,.20,.08),float3(.16,.27,.11),n3);
    float far_=smoothstep(350.,1600.,dd);
    float3 fc=mix(floorC,canopy,far_);
    diffuseColor.rgb=mix(diffuseColor.rgb,fc,fo*mix(.88,.75,far_));}}
  // 근거리 풀밭 점(마른풀·작은 꽃)
  float nw=(1.-smoothstep(25.,140.,dd))*gW;
  if(nw>.01){float s=gH(floor(p*2.2));float fl=step(.985,s);float3 fcol=mix(float3(1.,.95,.5),float3(.95,.95,1.),gH(floor(p*2.2)+3.));
   diffuseColor.rgb=mix(diffuseColor.rgb,fcol,fl*nw*.7);diffuseColor.rgb*=1.-.12*nw*step(.8,gH(floor(p*5.)));}}
 #include <emissivemap_fragment>
"""

func ext94_initGround() {
    if rxT("[?&]noground", Query.search) || tMat == nil { return }
    let MOB = matchMedia("(pointer:coarse)"), N = MOB ? 512 : 1024
    // 숲 마스크(나무 배치 조건과 같은 잡음): R=침엽수림, G=활엽수림(낮은 평지)
    var d = [UInt8](repeating: 0, count: N * N * 4)
    for j in 0..<N {
        for i in 0..<N {
            let x = TOX - TW / 2 + (Double(i) + 0.5) / Double(N) * TW, z = TOZ - TH / 2 + (Double(j) + 0.5) / Double(N) * TH, k = (j * N + i) * 4
            let a = nz(x * 0.0013 + 11, z * 0.0013 + 5), b = nz(x * 0.0042 + 31, z * 0.0042 + 17)
            d[k] = UInt8(jsRound(Swift.max(0, Swift.min(1, (a - 0.5) / 0.1)) * 255)); d[k + 1] = UInt8(jsRound(Swift.max(0, Swift.min(1, (b - 0.56) / 0.08)) * 255)); d[k + 3] = 255
        }
    }
    let FT = DataTexture(d, N, N, RGBAFormat); FT.minFilter = LinearMipmapLinearFilter; FT.magFilter = LinearFilter; FT.generateMipmaps = true; FT.needsUpdate = true
    let prev = tMat.onBeforeCompile
    tMat.onBeforeCompile = { sh in
        prev?(sh)
        sh.uniforms["uFor"] = UniformValue(FT); sh.uniforms["uFB"] = UniformValue(Vector4(TOX - TW / 2, TOZ - TH / 2, TW, TH))
        sh.fragmentShader = sh.fragmentShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n" + GROUND_PARS)
            .replacingOccurrences(of: "#include <emissivemap_fragment>", with: GROUND_FRAG)
    }
    let _ck = tMat.customProgramCacheKey; tMat.customProgramCacheKey = { (_ck?() ?? "") + "|ground2" }; tMat.needsUpdate = true
    print("[ground] 숲 바닥·원거리 변화 " + String(N) + "²")
}
