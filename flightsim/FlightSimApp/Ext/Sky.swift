// ext/93-sky.js 변환
/* ===== 하늘 · 입체 구름 · 날씨 연동 조명 =====
 1) 구름: 예전 납작한 스프라이트(카메라 쪽으로 도는 판) 대신 덩어리마다 수십 개의 부드러운 퍼프로 만든 입체 적운.
    퍼프마다 덩어리 중심 기준 노멀로 햇빛 음영(윗면 밝고 밑면 어두움, 해를 등지면 은빛 테두리), 거리 안개 적용.
    카메라 주변에서 끝없이 이어짐(타일 반복). 옛 구름 그룹은 숨김(삭제 아님).
 2) 구름 통과: 구름 속에 들어가면 시야가 하얗게 막히고(계기 비행) 가벼운 난기류. 빠져나오면 걷힘.
 3) 날씨(WXP) 연동: 맑음 = 드문 적운, 흐림 = 넓은 층운, 비/폭우 = 낮고 어두운 구름 밑면, 뇌우 = 거대한 적란운 탑, 눈 = 회색 층운.
    흐릴수록 햇빛·하늘색이 회색으로 가라앉고, 강수 시정만큼 안개가 짙어짐.
 4) 하늘 돔: 디더링으로 색 띠(판이 이어진 듯한 경계) 제거, 돔 분할 증가. 태양 광륜(지형에 가려지면 숨김).
 ?nosky 로 끄기. */
import Foundation

final class SkyCur { var cov: Double, base: Double, th: Double, w: Double, dark: Double, ov: Double, st: Double
    init(_ cov: Double, _ base: Double, _ th: Double, _ w: Double, _ dark: Double, _ ov: Double, _ st: Double) { self.cov = cov; self.base = base; self.th = th; self.w = w; self.dark = dark; self.ov = ov; self.st = st }
    func get(_ n: String) -> Double { switch n { case "cov": return cov; case "base": return base; case "th": return th; case "w": return w; case "dark": return dark; case "ov": return ov; default: return st } }
    func set(_ n: String, _ v: Double) { switch n { case "cov": cov = v; case "base": base = v; case "th": th = v; case "w": w = v; case "dark": dark = v; case "ov": ov = v; default: st = v } }
}
/// window.SKYC
final class SkyCT {
    var mesh: Mesh; var cur: SkyCur; var inside = 0.0; var force: [String: Double]? = nil; var err = false
    init(_ m: Mesh, _ c: SkyCur) { mesh = m; cur = c }
}
var SKYC: SkyCT? = nil

private let SKY_CLOUD_VS = """
float2 c=u.uCam.xz+mod2(iC.xy-u.uCam.xz+u.uTile*.5,u.uTile)-u.uTile*.5;
 float vis=smoothstep(iC.z-.06,iC.z+.02,u.uCov);
 float th=u.uTh*iC.w*mix(1.,.35,u.uSt),w=u.uW*mix(1.,1.9,u.uSt);
 float3 lc=float3(iL.x*w,iL.y*th,iL.z*w);
 float3 ctr=float3(c.x,u.uBase+iC.w*80.,c.y)+lc;
 float sz=iL.w*mix(w,max(w*.55,th*.9),.5)*vis*(1.+.04*sin(u.uT*.2+iL.x*9.));
 float3 rgt=float3(viewMatrix[0][0],viewMatrix[1][0],viewMatrix[2][0]),up=float3(viewMatrix[0][1],viewMatrix[1][1],viewMatrix[2][1]);
 float an=fract(iL.x*37.+iL.z*11.)*6.283;float2 q=float2x2(float2(cos(an),-sin(an)),float2(sin(an),cos(an)))*position.xy;
 float3 wp=ctr+(rgt*q.x+up*q.y)*sz;vW=wp;vUv=uv;
 vN=normalize(float3(iL.x,(iL.y-.38)*.9,iL.z)+float3(0.,.12,0.));vH=iL.y;
 float d=distance(wp,cameraPosition);vA=vis*smoothstep(sz*.25+8.,sz*.9+40.,d);
 gl_Position=projectionMatrix*viewMatrix*float4(wp,1.);
"""
private let SKY_CLOUD_FS = """
float a=t_tex.sample(s_tex,vUv).a*vA;if(a<.004)discard_fragment();
 float3 sn=normalize(u.sun);float3 V=normalize(vW-cameraPosition);
 float ndl=dot(normalize(vN),sn)*.5+.5;float day=clamp(sn.y*2.5+.15,0.,1.);
 float3 lit=mix(float3(1.),u.sunCol,.25)*1.08;float3 shd=mix(u.hor,u.top,.35)*.55+float3(.07);
 float k=clamp(ndl*.75+vH*.35,0.,1.);float3 col=mix(shd,lit,k);
 col*=mix(.55,1.,smoothstep(0.,.45,vH));
 float fw=pow(max(dot(V,sn),0.),10.);col+=u.sunCol*fw*(1.-a)*1.4*day;
 col=mix(col,col*float3(.42,.45,.5),u.uDark*(1.-vH*.5));
 col=col*mix(1.,.06,u.night)+float3(.01,.015,.03)*u.night;
 float d=distance(vW,cameraPosition);col=mix(col,u.fogC,smoothstep(u.fogN,u.fogF,d)*.9);
 a*=1.-smoothstep(u.fogF*.85,u.fogF*1.05,d);
 gl_FragColor=float4(col,a*.95);
"""

private final class SkyPuff { var lx = 0.0, ly = 0.0, lz = 0.0, s = 0.0, seed = 0.0 }
private final class SkyCl { var x = 0.0, z = 0.0, rank = 0.0, hv = 0.0, wv = 0.0, el = 0.0, p: [SkyPuff] = [] }

/// TEMP-CLOUD: 디버그용 구름 셰이더 변형 (FS_CLOUD=alpha|dark)
func fsCloudVariant(_ src: String) -> String {
    switch ProcessInfo.processInfo.environment["FS_CLOUD"] ?? "" {
    case "alpha": return src.replacingOccurrences(of: "gl_FragColor=float4(col,a*.95);", with: "gl_FragColor=float4(col,a*.1);")
    case "dark": return src.replacingOccurrences(of: "gl_FragColor=float4(col,a*.95);", with: "gl_FragColor=float4(col*.1,a*.95);")
    default: return src
    }
}

func ext93_initSky() {
    if rxT("[?&]nosky", Query.search) || dome == nil { return }
    let MOB = matchMedia("(pointer:coarse)")
    let U = domeU
    /* ---- 하늘 돔: 디더링 + 고분할 ---- */
    if let m = dome.material as? ShaderMaterial {
        let tail = "gl_FragColor=float4(c,1.);"
        if let r = m.fragmentShader.range(of: tail, options: .backwards) {
            // 원본은 fract(sin(dot(gl_FragCoord.xy,...))*43758.5453) 였다. gl_FragCoord 가 크면(최대 약 10만) Metal fast-math sin 이 NaN 을 내
            // HDR 버퍼와 블룸으로 번져 화면이 하얗게 번쩍인다. sin 을 쓰지 않는 같은 용도의 해시(Interleaved Gradient Noise)로 대체한다
            m.fragmentShader.replaceSubrange(r, with: "c+=(fract(52.9829189*fract(dot(gl_FragCoord.xy,float2(.06711056,.00583715))))-.5)/160.;" + tail); m.needsUpdate = true
        }
        dome.geometry.dispose(); dome.geometry = SphereGeometry(14000, 128, 72)
    }
    /* ---- 날씨 프리셋 ---- */
    func P7(_ cov: Double, _ base: Double, _ th: Double, _ w: Double, _ dark: Double, _ ov: Double, _ st: Double) -> SkyCur { return SkyCur(cov, base, th, w, dark, ov, st) }
    let WP: [String: SkyCur] = ["CLR": P7(0.32, 1050, 420, 900, 0, 0, 0), "CLD": P7(0.9, 1250, 650, 1500, 0.18, 0.55, 1),
        "RA": P7(0.95, 750, 1100, 1500, 0.45, 0.75, 1), "HRA": P7(1, 520, 1500, 1700, 0.62, 0.9, 1),
        "SN": P7(0.95, 700, 900, 1600, 0.32, 0.8, 1), "TS": P7(0.82, 620, 4200, 1500, 0.7, 0.85, 0)]
    let cur = P7(0.32, 1050, 420, 900, 0, 0, 0)

    /* ---- 퍼프 텍스처(fbm 둥근 덩어리) ---- */
    let PT: CanvasTexture = {
        let n = 128, c = Canvas2D(n, n); let g = c.getContext("2d"), im = g.createImageData(n, n)
        func hs(_ x: Double, _ y: Double) -> Double { let s = sin(x * 127.1 + y * 311.7) * 43758.5453; return s - floor(s) }
        func vn(_ x: Double, _ y: Double) -> Double {
            let i = floor(x), j = floor(y), f = x - i, h = y - j, u = f * f * (3 - 2 * f), v = h * h * (3 - 2 * h)
            return (hs(i, j) * (1 - u) + hs(i + 1, j) * u) * (1 - v) + (hs(i, j + 1) * (1 - u) + hs(i + 1, j + 1) * u) * v
        }
        for y in 0..<n {
            for x in 0..<n {
                let dx = (Double(x) + 0.5) / Double(n) * 2 - 1, dy = (Double(y) + 0.5) / Double(n) * 2 - 1, r = (dx * dx + dy * dy).squareRoot()
                var f = 0.0, a = 0.5, fx = Double(x) / Double(n) * 5, fy = Double(y) / Double(n) * 5
                for _ in 0..<5 { f += a * vn(fx, fy); fx *= 2.03; fy *= 2.03; a *= 0.5 }
                let al = Swift.max(0, Swift.min(1, (1 - r * r) * 1.15 - (1 - f) * 0.75)); let k = (y * n + x) * 4
                im.data[k] = 255; im.data[k + 1] = 255; im.data[k + 2] = 255; im.data[k + 3] = UInt8(jsRound(pow(al, 1.35) * 255))
            }
        }
        g.putImageData(im, 0, 0); let t = CanvasTexture(c); t.colorSpace = NoColorSpace; return t
    }()

    /* ---- 구름 덩어리 생성 ---- */
    let TS = 30000.0, NC = MOB ? 110 : 170, NPmin = MOB ? 10 : 14, NPmax = MOB ? 20 : 30
    var CL: [SkyCl] = []; var rs = jsMod(SEED * 9301, 233280)
    func R0() -> Double { rs = jsMod(rs * 9301 + 49297, 233280); return rs / 233280 }
    for _ in 0..<NC {
        let c = SkyCl(); c.x = R0() * TS; c.z = R0() * TS; c.rank = R0(); c.hv = 0.55 + R0() * 0.45; c.wv = 0.6 + R0() * 0.7; c.el = 0.8 + R0() * 0.5
        let np = NPmin + Int(floor(R0() * Double(NPmax - NPmin)))
        for _ in 0..<np {
            let a = R0() * 6.283, rr = pow(R0(), 0.6), ly = pow(R0(), 1.4) * (1 - rr * 0.6); let p = SkyPuff()
            p.lx = cos(a) * rr * 0.5 * c.el; p.ly = ly; p.lz = sin(a) * rr * 0.5; p.s = 0.28 + R0() * 0.22 + (1 - ly) * 0.12; p.seed = R0(); c.p.append(p)
        }
        CL.append(c)
    }
    let NP = CL.reduce(0) { $0 + $1.p.count }
    let base = PlaneGeometry(1, 1), geo = InstancedBufferGeometry(); geo.index = base.index; geo.setAttribute("position", base.attributes["position"]!); geo.setAttribute("uv", base.attributes["uv"]!)
    // iC: 덩어리 중심 xz(타일 좌표), rank, hv | iL: lx, ly, lz, size
    let iC = InstancedBufferAttribute([Float](repeating: 0, count: NP * 4), 4), iL = InstancedBufferAttribute([Float](repeating: 0, count: NP * 4), 4)
    iC.setUsage(.dynamic); iL.setUsage(.dynamic)
    geo.setAttribute("iC", iC); geo.setAttribute("iL", iL); geo.instanceCount = NP
    let CU: [String: UniformValue] = ["tex": UniformValue(PT), "uCam": UniformValue(Vector3()), "uTile": UniformValue(TS), "uCov": UniformValue(cur.cov), "uBase": UniformValue(cur.base), "uTh": UniformValue(cur.th), "uW": UniformValue(cur.w),
        "uDark": UniformValue(0.0), "uSt": UniformValue(0.0), "sun": U["sun"]!, "sunCol": U["sunCol"]!, "top": U["top"]!, "hor": U["hor"]!, "night": U["night"]!, "fogC": UniformValue(S.fog!.color), "fogN": UniformValue(1800.0), "fogF": UniformValue(14000.0), "uT": UniformValue(0.0)]
    let cmat = ShaderMaterial(["uniforms": CU, "transparent": true, "depthWrite": false, "fog": false,
        "varyings": "float2 vUv;float3 vN;float3 vW;float vA;float vH;",
        "pars": "float2 mod2(float2 x,float y){return x-y*floor(x/y);}",
        "vertexShader": SKY_CLOUD_VS, "fragmentShader": fsCloudVariant(SKY_CLOUD_FS)])
    let CM = Mesh(geo, cmat); CM.frustumCulled = false; CM.renderOrder = 2; S.add(CM)
    let SK = SkyCT(CM, cur); SKYC = SK
    if clouds != nil { clouds.visible = false; clouds.userData["replaced"] = 1 }

    /* ---- 정렬(뒤 → 앞) ---- */
    var ord = Array(0..<NC); var cd = [Float](repeating: 0, count: NC)
    func wrapC(_ c: SkyCl, _ cam: Vector3) -> (Double, Double) {
        let h = TS * 0.5
        let x = cam.x + jsMod(jsMod(c.x - cam.x + h, TS) + TS, TS) - h, z = cam.z + jsMod(jsMod(c.z - cam.z + h, TS) + TS, TS) - h
        return (x, z)
    }
    func sortFill(_ cam: Vector3) {
        for i in 0..<NC { let (x, z) = wrapC(CL[i], cam), y = cur.base + CL[i].hv * 80 + cur.th * 0.4; let dx = x - cam.x, dy = y - cam.y, dz = z - cam.z; cd[i] = Float(dx * dx + dy * dy + dz * dz) }
        ord.sort { a, b in cd[a] != cd[b] ? cd[b] < cd[a] : a < b }
        var o = 0
        for i in ord {
            let c = CL[i]
            for p in c.p {
                iC.array[o * 4] = Float(c.x); iC.array[o * 4 + 1] = Float(c.z); iC.array[o * 4 + 2] = Float(c.rank); iC.array[o * 4 + 3] = Float(c.hv)
                iL.array[o * 4] = Float(p.lx * c.wv); iL.array[o * 4 + 1] = Float(p.ly); iL.array[o * 4 + 2] = Float(p.lz * c.wv); iL.array[o * 4 + 3] = Float(p.s); o += 1
            }
        }
        iC.needsUpdate = true; iL.needsUpdate = true
    }

    /* ---- 구름 속 판정 ---- */
    let WO = document.createElement("div")
    WO.style.cssText = "position:fixed;inset:0;pointer-events:none;z-index:4;opacity:0;background:radial-gradient(ellipse at center,rgba(236,240,245,.82),rgba(214,220,228,.97))"; document.body.appendChild(WO)
    func insideD(_ cam: Vector3) -> Double {
        var best = 0.0; let st2 = cur.st, w = cur.w * (st2 != 0 ? 1.9 : 1)
        for i in 0..<NC {
            let c = CL[i]; if c.rank > cur.cov { continue }
            let (x, z) = wrapC(c, cam), th = cur.th * c.hv * (st2 != 0 ? 0.35 : 1), y0 = cur.base + c.hv * 80
            let dx = (cam.x - x) / (w * c.wv * 0.5 * c.el), dz = (cam.z - z) / (w * c.wv * 0.5), dy = (cam.y - (y0 + th * 0.42)) / (th * 0.55)
            let d = dx * dx + dy * dy + dz * dz; if d < 1 { best = Swift.max(best, 1 - d) }
        }
        return Swift.min(1, best * 1.6)
    }

    /* ---- 날씨 → 하늘 톤 ---- */
    let BSt = Vector3(), BSm = Vector3(), BSh = Vector3(), BSs = Vector3(), BSf = Color(0xffffff); var BSsi = 1.0, BShi = 0.7, BSok = false
    func grab() {
        BSt.copy(U["top"]!.vec3!); BSm.copy(U["mid"]!.vec3!); BSh.copy(U["hor"]!.vec3!); BSs.copy(U["sunCol"]!.vec3!); BSsi = sunL.intensity; BShi = hemi != nil ? hemi.intensity : 0.7; BSf.copy(S.fog!.color); BSok = true
    }
    do { let s0 = skyTimeHook; skyTimeHook = { h in s0(h); grab() } }
    do { let s0 = setSkyHook; setSkyHook = { t in s0(t); grab() } }
    do { let s0 = skyHook; skyHook = { s0(); grab() } }
    let GR = Vector3(), fogBase = (n: S.fog!.near, f: S.fog!.far)
    func tone(_ ov: Double, _ dark: Double, _ visKm: Double) -> Double {
        if !BSok { grab() }
        let lum = (BSh.x + BSh.y + BSh.z) / 3; GR.set(lum, lum * 1.01, lum * 1.04)
        U["top"]!.vec3!.copy(BSt).lerp(GR.clone().multiplyScalar(0.85 - dark * 0.3), ov); U["mid"]!.vec3!.copy(BSm).lerp(GR.clone().multiplyScalar(0.92 - dark * 0.3), ov); U["hor"]!.vec3!.copy(BSh).lerp(GR.clone().multiplyScalar(1 - dark * 0.35), ov * 0.9)
        U["sunCol"]!.vec3!.copy(BSs).multiplyScalar(1 - ov * 0.55); sunL.intensity = BSsi * (1 - ov * 0.62); if hemi != nil { hemi.intensity = BShi * (1 + ov * 0.15) }
        let hv = U["hor"]!.vec3!; let fc = Color(hv.x, hv.y, hv.z); S.fog!.color.copy(BSf).lerp(fc, ov * 0.8); if let bg = S.background as? Color { bg.copy(S.fog!.color) }
        return Swift.min(fogBase.f, Swift.max(600, visKm * 1000 * 1.35))
    }

    /* ---- 태양 광륜 ---- */
    let GT: CanvasTexture = {
        let c = Canvas2D(128, 128); let g = c.getContext("2d"), gr = g.createRadialGradient(64, 64, 0, 64, 64, 64)
        gr.addColorStop(0, "rgba(255,255,255,1)"); gr.addColorStop(0.08, "rgba(255,250,235,.85)"); gr.addColorStop(0.25, "rgba(255,235,200,.22)"); gr.addColorStop(1, "rgba(255,220,180,0)"); g.fillStyle = gr; g.fillRect(0, 0, 128, 128); return CanvasTexture(c)
    }()
    if ProcessInfo.processInfo.environment["FS_RWLOG"] != nil, let cv = GT.canvas { // TEMP-ALPHA: 광륜 캔버스 알파 확인
        let px = cv.backend.readPixels(); let w = cv.width
        func at(_ x: Int, _ y: Int) -> String { let o = (y * w + x) * 4; return "(\(px[o]),\(px[o + 1]),\(px[o + 2]),\(px[o + 3]))" }
        FileHandle.standardError.write(("GTALPHA corner=" + at(0, 0) + " edge=" + at(w / 2, 1) + " mid=" + at(w / 2, w / 4) + " center=" + at(w / 2, w / 2) + " size=" + String(w) + "x" + String(cv.height) + " bytes=" + String(px.count) + "\n").data(using: .utf8)!)
    }
    let GLm = SpriteMaterial(["map": GT, "blending": AdditiveBlending, "depthWrite": false, "depthTest": true, "fog": false, "transparent": true, "toneMapped": false])
    let GL = Sprite(GLm); GL.renderOrder = -5; S.add(GL)

    /* ---- 매 프레임 ---- */
    var fr = 0; var last = performanceNow(); var dens = 0.0, turb = 0.0
    func lerpP(_ k: SkyCur, _ dt: Double) { for n in ["cov", "base", "th", "w", "dark", "ov", "st"] { cur.set(n, cur.get(n) + (k.get(n) - cur.get(n)) * Swift.min(1, dt * 0.25)) } }
    func tick() {
        requestAnimationFrame { tick() }
        let now = performanceNow(), dt = Swift.min(0.1, (now - last) / 1000); last = now
        if C == nil { return }
        var key = "CLR"; var int = 0.0, visKm = 10.0
        if let wxp = WXP { let h = wxp.here(); key = h.k; int = h.int; visKm = h.T.vis != 0 ? Double(h.T.vis) : 10 }
        lerpP(WP[key] ?? WP["CLR"]!, dt); if let f = SK.force { for (k, v) in f { cur.set(k, v) } }
        CU["uCam"]!.vec3!.copy(C.position); CU["uCov"]!.value = cur.cov; CU["uBase"]!.value = cur.base; CU["uTh"]!.value = cur.th; CU["uW"]!.value = cur.w; CU["uDark"]!.value = cur.dark; CU["uSt"]!.value = cur.st; CU["uT"]!.value = now / 1000
        U["cov"]!.value = 0.35 + cur.cov * 0.6
        let f0 = fr; fr += 1; if f0 % (MOB ? 14 : 8) == 0 { sortFill(C.position) }
        let inMenu0 = inMenu != 0
        // 구름 속
        let d0 = inMenu0 ? 0 : insideD(C.position); dens += (d0 - dens) * Swift.min(1, dt * (d0 > dens ? 2.2 : 1.4)); SK.inside = dens
        WO.style["opacity"] = toFixed(dens * 0.92, 3)
        let fogF = tone(cur.ov, cur.dark, int > 0.02 ? visKm / Swift.max(0.35, int) : 10)
        S.fog!.near = Swift.min(fogBase.n, fogF * 0.12) * (1 - dens * 0.95); S.fog!.far = fogF * (1 - dens * 0.96) + 10; CU["fogN"]!.value = S.fog!.near; CU["fogF"]!.value = Swift.max(S.fog!.far, 3000)
        // 난기류(구름 속·뇌우)
        if !inMenu0 && st != nil && st.air && !st.dead && st.ditch == nil {
            let tb = dens * 0.9 + (key == "TS" ? int * 1.2 : 0) + (key == "HRA" ? int * 0.4 : 0)
            if tb > 0.02 { turb += dt; st.v.y += (sin(turb * 2.7) * 0.6 + sin(turb * 6.1 + 1) * 0.4) * tb * dt * 2.2; shake = Swift.max(shake, tb * 0.05) }
        }
        // 태양 광륜
        let sd = SUND; GL.position.copy(C.position).addScaledVector(sd, 12500)
        let sv = Swift.max(0, Swift.min(1, (sd.y + 0.04) * 8)) * (1 - cur.ov * 0.9) * (1 - dens); GL.material.opacity = sv * (1 - (U["night"]!.number))
        GL.visible = GL.material.opacity > 0.01 && ProcessInfo.processInfo.environment["FS_NOGLARE"] == nil // TEMP-NOGLARE
        let sc = U["sunCol"]!.vec3!; GL.material.color.setRGB(Swift.min(1, sc.x * 1.2 + 0.2), Swift.min(1, sc.y * 1.2 + 0.2), Swift.min(1, sc.z * 1.2 + 0.2)); GL.scale.setScalar(2600 + 900 * (1 - sd.y))
    }
    requestAnimationFrame { tick() }
    sortFill(Vector3(0, 1000, 0))
    print("[sky] 입체 구름 " + String(NC) + "덩어리 / " + String(NP) + "퍼프")
}
