// ext/98-runway.js 변환
/* ===== 활주로 고해상도: 표시(마킹)·글자를 셰이더로 그려 어느 거리에서도 선명 =====
 - 기존 캔버스 텍스처(256px 폭)는 60m 폭에 픽셀이 4개뿐이라 글자·줄이 뭉개짐 →
   활주로 면 좌표로 ICAO 규격 표시를 직접 계산(가장자리 부드럽게 처리 = 계단 없음):
   가장자리선, 중심선(30m 칠/20m 간격), 임계값 피아노 건반(폭에 맞춘 개수), 지정번호(+L/R, 고해상 글자 아틀라스),
   조준점(400m), 접지구역(150~900m 3·3·2·2·1·1쌍), 양 끝 대칭.
 - 아스팔트: 월드 좌표 잡음(골재 결·보수 패치·이음선) + 접지구역 타이어 고무 자국 + 중앙 기름 얼룩.
 - 지정번호는 실제 활주로 방향(자북 무시, 진북 기준)에서 계산.
 - 기존 재질은 mesh.userData.oldMat 에 보관(?norwy 로 끄기). */
import Foundation

private let RWY_PARS = """
float rH(float2 p){return fract(sin(dot(p,float2(127.1,311.7)))*43758.5453);}
float rN(float2 p){float2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(rH(i),rH(i+float2(1.,0.)),f.x),mix(rH(i+float2(0.,1.)),rH(i+float2(1.,1.)),f.x),f.y);}
float gmod(float x,float y){return x-y*floor(x/y);}
float rwR(float2 p,float2 a,float2 b){float2 w=max(fwidth(p),float2(1e-4));float2 lo=smoothstep(a-w*.5,a+w*.5,p),hi=1.-smoothstep(b-w*.5,b+w*.5,p);return lo.x*lo.y*hi.x*hi.y;}
float rwG(texture2d<float> tx,sampler sm,float id,float2 p,float2 a,float2 b){if(id<0.)return 0.;float2 q=(p-a)/(b-a);if(q.x<0.||q.y<0.||q.x>1.||q.y>1.)return 0.;return smoothstep(.35,.65,tx.sample(sm,float2((id+q.x)/13.,q.y)).r);}
float rwEnd(texture2d<float> tx,sampler sm,float2 p,float rwW,float rwL,float g0,float g1,float gl){float w2=rwW*.5,m=0.;
 m=max(m,rwR(p,float2(-w2+1.2,0.),float2(-w2+2.1,rwL)));m=max(m,rwR(p,float2(w2-2.1,0.),float2(w2-1.2,rwL)));
 // 피아노 건반
 float sx=abs(p.x),n=floor((w2-3.)/3.6);if(p.y>6.&&p.y<36.&&sx>1.8&&sx<1.8+n*3.6){float k=gmod(sx-1.8,3.6);m=max(m,rwR(float2(k,p.y),float2(0.,6.),float2(1.8,36.)));}
 // 지정번호: 글자(L/R) 가까이, 숫자 그 너머 (진입 방향에서 읽힘)
 float gh=11.,gw=5.;float yL=48.,yN=gl>=0.?yL+gh+3.:yL;
 m=max(m,rwG(tx,sm,gl,p,float2(-gw*.5,yL),float2(gw*.5,yL+gh)));
 if(g0>=0.){m=max(m,rwG(tx,sm,g0,p,float2(-gw-.4,yN),float2(-.4,yN+gh)));m=max(m,rwG(tx,sm,g1,p,float2(.4,yN),float2(gw+.4,yN+gh)));}else m=max(m,rwG(tx,sm,g1,p,float2(-gw*.5,yN),float2(gw*.5,yN+gh)));
 // 조준점
 m=max(m,rwR(float2(sx,p.y),float2(9.,400.),float2(15.,445.)));
 // 접지구역
 for(int i=0;i<6;i++){float y0=150.+float(i)*150.;if(abs(y0-400.)<1.)continue;float np=i<2?3.:i<4?2.:1.;if(p.y>y0&&p.y<y0+22.5){float k=sx-4.5;if(k>0.&&k<np*3.4){float kk=gmod(k,3.4);m=max(m,rwR(float2(kk,p.y),float2(0.,y0),float2(1.8,y0+22.5)));}}}
 return m;}
"""
private let RWY_MAP = """
{
   float rwW=u.rwW,rwL=u.rwL,rwWet=u.rwWet;float3 rwA=u.rwA,rwB=u.rwB;
   float2 p=float2((vRU.x-.5)*rwW,vRU.y*rwL);float2 q=float2(-p.x,rwL-p.y);float2 wp=vRWP.xz;float dd=length(vRWP-cameraPosition);
   float n1=rN(wp*1.9),n2=rN(wp*.31+3.7),n3=rN(wp*.045+9.1);
   float3 asp=float3(.205,.212,.225)*(.86+.12*n2+.1*n3)*(1.+(n1-.5)*.16*(1.-smoothstep(30.,250.,dd)));
   // 보수 패치(조금 더 진한 사각형), 가로 이음선
   float pt=step(.86,rH(floor(float2(p.x/9.,p.y/14.))+3.));asp*=1.-pt*.12;
   float jt=1.-smoothstep(0.,.08,abs(fract(p.y/25.)-.5)*25.-12.4);asp*=1.-jt*.25*(1.-smoothstep(60.,400.,dd));
   // 타이어 고무 자국: 접지구역(양 끝 120~900m) 중앙 ±8m
   float rub=0.;for(int e=0;e<2;e++){float y=e==0?p.y:q.y;rub=max(rub,smoothstep(100.,260.,y)*(1.-smoothstep(650.,1000.,y)));}
   rub*=(1.-smoothstep(5.,11.,abs(p.x)))*(.55+.45*rN(float2(p.x*1.3,p.y*.05)));asp=mix(asp,float3(.05,.05,.055),rub*.75);
   float oil=(1.-smoothstep(.4,2.2,abs(p.x)))*.25*rN(float2(p.x,p.y*.3));asp*=1.-oil;
   float mk=max(rwEnd(t_rwAt,s_rwAt,p,rwW,rwL,rwA.x,rwA.y,rwA.z),rwEnd(t_rwAt,s_rwAt,q,rwW,rwL,rwB.x,rwB.y,rwB.z));
   if(p.y>90.&&p.y<rwL-90.){float c=gmod(p.y-90.,50.);mk=max(mk,rwR(float2(p.x,c),float2(-.45,0.),float2(.45,30.)));}
   float3 paint=float3(.86,.87,.86)*(.9+.1*n1)*(1.-rub*.55);
   diffuseColor.rgb*=mix(asp,paint,mk*.96)*(1.-rwWet*.38*(1.-mk*.5));}
"""
private let RWY_ROUGH = """
#include <roughnessmap_fragment>
roughnessFactor=clamp(roughnessFactor-.08,0.,1.);
{float rwWet=u.rwWet;float pd=smoothstep(.52,.68,rN(vRWP.xz*float2(.07,.16)+float2(5.3,1.7))*.65+rN(vRWP.xz*.6)*.35)*rwWet;roughnessFactor=mix(roughnessFactor,.07,pd*.7);roughnessFactor=mix(roughnessFactor,.2,rwWet*.5);}
"""

private struct RwyDesig { var num: Int; var suf: String? }

func ext98_initRunway() {
    if rxT("[?&]norwy", Query.search) { return }
    if ProcessInfo.processInfo.environment["FS_NORWY"] != nil { return } // TEMP-NORWY
    // 글자 아틀라스: 0-9 L R C (13칸)
    let CHs = Array("0123456789LRC"); let GW = 128, GH = 192
    let AT: CanvasTexture = {
        let c = Canvas2D(GW * 13, GH); let g = c.getContext("2d"); g.fillStyle = "#000"; g.fillRect(0, 0, Double(c.width), Double(c.height))
        g.fillStyle = "#fff"; g.textAlign = "center"; g.textBaseline = "middle"; g.font = "bold 196px \"Arial Narrow\",Arial,Helvetica,sans-serif"
        for i in 0..<13 { g.save(); g.translate(Double(i * GW + GW / 2), Double(GH / 2 + 8)); g.scale(0.82, 1); g.fillText(String(CHs[i]), 0, 0); g.restore() }
        let t = CanvasTexture(c); t.colorSpace = NoColorSpace; t.anisotropy = Int(MAXA); t.generateMipmaps = true; t.minFilter = LinearMipmapLinearFilter; return t
    }()
    func GI(_ ch: Character?) -> Double { guard let ch = ch, let i = CHs.firstIndex(of: ch) else { return -1 }; return Double(i) }
    let V = Vector3()
    func desig(_ m: Object3D) -> (Int, Int) {
        m.updateMatrixWorld(true); V.set(0, 0, -1).transformDirection(m.matrixWorld); let hd = jsMod(atan2(V.x, -V.z) * 180 / Double.pi + 360, 360)
        var a = Int(jsRound(hd / 10)) % 36; if a == 0 { a = 36 }; var b = (a + 18) % 36; if b == 0 { b = 36 }; return (a, b)
    }
    func mkMat(_ old: MeshStandardMaterial, _ w: Double, _ len: Double, _ A: RwyDesig, _ B: RwyDesig) -> MeshStandardMaterial {
        let m = MeshStandardMaterial(["color": 0xffffff, "roughness": 0.72, "metalness": 0, "envMapIntensity": 0.5, "polygonOffset": true,
                                      "polygonOffsetFactor": old.polygonOffsetFactor != 0 ? old.polygonOffsetFactor : -4, "polygonOffsetUnits": old.polygonOffsetUnits != 0 ? old.polygonOffsetUnits : -4])
        let a = padStart(String(A.num), 2, "0"), b = padStart(String(B.num), 2, "0")
        let ac = Array(a), bc = Array(b)
        let u: [String: UniformValue] = ["rwWet": RWWET.u, "rwAt": UniformValue(AT), "rwW": UniformValue(w), "rwL": UniformValue(len),
            "rwA": UniformValue(Vector3(GI(ac.count > 0 ? ac[0] : nil), GI(ac.count > 1 ? ac[1] : nil), GI(A.suf?.first))),
            "rwB": UniformValue(Vector3(GI(bc.count > 0 ? bc[0] : nil), GI(bc.count > 1 ? bc[1] : nil), GI(B.suf?.first)))]
        m.onBeforeCompile = { sh in
            for (k, v) in u { sh.uniforms[k] = v }
            sh.vertexShader = sh.vertexShader
                .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float2 vRU;\n@varying float3 vRWP;")
                .replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\nvRU=uv;vRWP=(modelMatrix*float4(transformed,1.)).xyz;")
            sh.fragmentShader = sh.fragmentShader
                .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float2 vRU;\n@varying float3 vRWP;\n" + RWY_PARS)
                .replacingOccurrences(of: "#include <map_fragment>", with: rwyDbg(RWY_MAP))
                .replacingOccurrences(of: "#include <roughnessmap_fragment>", with: RWY_ROUGH)
        }
        m.customProgramCacheKey = { "rwy3" }; return m
    }
    func run() -> Int {
        var n = 0
        S.traverse { o in
            guard let me = o as? Mesh, !jsB(me.userData["rwy2"]), let m = me.material as? MeshStandardMaterial, let map = m.map else { return }
            let g = me.geometry
            if map.width != 256 || !(map.height >= 2048) { return }
            if g.type != "PlaneGeometry" || (g.parameters["height"] ?? 0) < 800 { return }
            let w = g.parameters["width"] ?? 0, len = g.parameters["height"] ?? 0; let (a, b) = desig(me)
            // L/R: 같은 공항의 나란한 활주로 중 위치로 판단(서쪽 = L, 진입 방향 기준)
            me.updateMatrixWorld(true); let wp = Vector3().setFromMatrixPosition(me.matrixWorld); var suf: String? = nil
            do {
                var host = RW[0]; for r in RW { if hypot(r.x - wp.x, r.z - wp.z, 0) < hypot(host.x - wp.x, host.z - wp.z, 0) { host = r } }
                let par = RWA.filter { $0 === host || $0.p === host }
                if par.count > 1 && abs(me.rotation.y) < 0.01 {
                    let xs = par.map { $0.x }.sorted(), i = xs.firstIndex { abs($0 - wp.x) < 5 }
                    if let i = i { suf = par.count == 2 ? (i == 0 ? "L" : "R") : (i == 0 ? "L" : i == xs.count - 1 ? "R" : "C") }
                }
            }
            let inv = ["L": "R", "R": "L", "C": "C"]
            let A = RwyDesig(num: a, suf: suf), B = RwyDesig(num: b, suf: suf != nil ? inv[suf!] : nil)
            me.userData["oldMat"] = m; me.material = mkMat(m, w, len, A, B); me.userData["rwy2"] = 1; n += 1
        }
        return n
    }
    var tries = 0; var iv: TimerID? = nil
    iv = setInterval({
        let n = run(); if n != 0 { print("[runway] 셰이더 활주로 " + String(n) + "개") }
        tries += 1; if tries > 20 { clearInterval(iv!) }
    }, 1500)
    RWY2_run = run
}
var RWY2_run: () -> Int = { 0 }

// TEMP-RWDBG: 활주로 셰이더 디버그 변형 (FS_RWDBG = uv | uni | asp | mk | wp)
private func rwyDbg(_ src: String) -> String {
    let v = ProcessInfo.processInfo.environment["FS_RWDBG"] ?? ""
    if v.isEmpty { return src }
    var e = ""
    switch v {
    case "uv": e = "diffuseColor.rgb=float3(vRU,0.);"
    case "uni": e = "diffuseColor.rgb=float3(rwW/100.,rwL/4000.,rwWet+rwA.x*.05);"
    case "asp": e = "diffuseColor.rgb=asp*4.;"
    case "mk": e = "diffuseColor.rgb=float3(mk);"
    default: e = "diffuseColor.rgb=float3(fract(vRWP.xz*.01),0.);"
    }
    // 원래 마지막 줄(diffuseColor.rgb*=...)을 디버그 출력으로 바꾼다
    guard let r = src.range(of: "diffuseColor.rgb*=") else { return src }
    return String(src[src.startIndex..<r.lowerBound]) + e + "}"
}
