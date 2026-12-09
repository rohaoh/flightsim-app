// 원본: js/core/02-render-terrain.js — 렌더러/씬, 하늘, 바다, 지형 청크, 나무, 공항 구성
import Foundation

/* ===================== 렌더러/씬 ===================== */
var R: Renderer!
var GLLOST = 0.0
var MAXA = 16.0
final class DPRT { var L: [[Double]] = [[Swift.min(devicePixelRatio, 3), 4096]]; var lv = 0; var ema = 16.7; var cd = 150.0; var up = 1500.0; var upN = 1.0; var sinceUp = 9999.0 }
let DPR = DPRT()
func DPRinit(_ mx: Double, _ bs: Double) { DPR.L = [[mx, bs]]; DPR.lv = 0; R.setPixelRatio(mx); R.setSize(Int(innerWidth), Int(innerHeight)) }
func DPRapply() {
    let q = DPR.L[DPR.lv], sz = q[1]
    R.setPixelRatio(q[0]); R.setSize(Int(innerWidth), Int(innerHeight))
    if sunL.shadow!.mapSize.x != sz {
        sunL.shadow!.mapSize.set(sz, sz)
        if let m = sunL.shadow!.map { m.dispose(); sunL.shadow!.map = nil }
    }
    DPR.ema = 16.7; DPR.cd = 150
}
func DPRtick() {}

var S: Scene!
var C: PerspectiveCamera!
let FOG = 0xc4e2f5
var hemi: HemisphereLight!
var sunL: DirectionalLight!
let SUND = Vector3(0.35, 0.84, 0.28).normalize()
var fl: PointLight!

func mat(_ c: Int, _ o: [String: Any] = [:]) -> MeshStandardMaterial {
    var p: [String: Any] = ["color": c, "roughness": 0.82, "metalness": 0.04]
    for (k, v) in o { p[k] = v }
    return MeshStandardMaterial(p)
}
func mat(_ c: Color, _ o: [String: Any] = [:]) -> MeshStandardMaterial {
    var p: [String: Any] = ["color": c, "roughness": 0.82, "metalness": 0.04]
    for (k, v) in o { p[k] = v }
    return MeshStandardMaterial(p)
}
func pm(_ c: Int, _ s: Double) -> MeshStandardMaterial {
    return MeshStandardMaterial(["color": c, "roughness": Swift.max(0.12, 1 - s / 125), "metalness": 0.28])
}
@discardableResult func mesh(_ g: BufferGeometry, _ m: Material, _ x: Double = 0, _ y: Double = 0, _ z: Double = 0) -> Mesh {
    let o = Mesh(g, m); o.position.set(x, y, z); return o
}

// 하늘 돔 (카메라를 따라다님)
var dome: Mesh!, ocean: Mesh!, clouds: Object3D!, radars: [Object3D] = [], shadow: Object3D!, cloudMats: [Material] = []
var domeU: [String: UniformValue] = [:]
let TOX = 500.0, TOZ = -5750.0
let TW = 28000 * MAPSZ, TH = 30000 * MAPSZ
let SEG: [Double] = matchMedia("(pointer:coarse)") ? [640, 690] : [900, 965]

let SKY_PARS = """
float h1(float3 p){return fract(sin(dot(p,float3(127.1,311.7,74.7)))*43758.5);}
float h2(float2 p){return fract(sin(dot(p,float2(127.1,311.7)))*43758.5453);}
float no(float2 p){float2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+float2(1.,0.)),f.x),mix(h2(i+float2(0.,1.)),h2(i+float2(1.,1.)),f.x),f.y);}
float fb(float2 p){float a=.5,s=0.;for(int i=0;i<5;i++){s+=a*no(p);p=p*2.03+float2(17.1,9.7);a*=.5;}return s;}
"""
let SKY_FRAG = """
 float3 d=normalize(vD);float h=d.y;float3 sn=normalize(u.sun);
 float3 c=mix(u.hor,u.mid,pow(smoothstep(0.,.5,h),.6));
 c=mix(c,u.top,smoothstep(.15,.9,h));
 c=mix(c,u.hor*.85,smoothstep(0.,.12,-h));
 float sd=max(dot(d,sn),0.);float ab=smoothstep(-.05,.08,h+.04);
 c+=u.sunCol*(pow(sd,6.)*.18+pow(sd,48.)*.35+pow(sd,400.)*.8)*ab;
 c+=u.sunCol*smoothstep(.9993,.9997,sd)*4.*ab;
 c=mix(c,u.hor,exp(-max(h,0.)*9.)*.35);
 float warm=1.-smoothstep(.08,.5,sn.y);
 c+=u.sunCol*pow(sd,3.)*exp(-max(h,0.)*7.)*.22*warm;
 if(h>.003){
  float hz=h+.1;float2 uv=d.xz/hz*3.0+float2(u.tm*1.4,u.tm*.6);
  float f1=fb(uv),f2=fb(uv+sn.xz/hz*.08);
  float th=.6-u.cov*.2;float den=smoothstep(th,th+.2,f1);
  float lit=clamp(.55+(f1-f2)*5.,0.,1.);float thick=smoothstep(th+.08,th+.4,f1);
  float3 litC=mix(float3(1.),u.sunCol,.28+.5*warm);float3 shC=mix(u.hor,u.top,.4)*.62+float3(.05);
  float3 cc=mix(shC,litC,lit*(.72+.28*(1.-thick)));
  cc+=u.sunCol*pow(sd,12.)*(1.-thick)*.5;
  cc=cc*(1.-u.night*.92)+float3(.012,.018,.04)*u.night;
  cc=mix(u.hor,cc,smoothstep(0.,.2,h));
  c=mix(c,cc,den*smoothstep(.003,.12,h)*.94);
  float2 u2=d.xz/(h+.24)*float2(.55,2.4)+float2(u.tm*.4,0.);
  float ci=smoothstep(.52,.95,fb(u2*1.7))*.36*smoothstep(.03,.3,h);
  float3 cirC=mix(float3(1.),u.sunCol,.35+.4*warm)*(1.-u.night*.85)+float3(.02,.03,.05)*u.night;
  c=mix(c,cirC,ci);
 }
 if(u.night>0.){float st=step(.9972,h1(floor(d*260.)))*u.night*smoothstep(.02,.25,h);c+=float3(st);}
 gl_FragColor=float4(c,1.);
"""
let OCEAN_PARS = """
float2 wv(float2 p,float2 d,float k,float sp,float sl,float dist,float t){d=normalize(d);float wl=6.2832/k;float f=1.-smoothstep(wl*9.,wl*38.,dist);return d*cos(dot(p,d)*k+t*sp)*sl*f;}
float h2(float2 p){return fract(sin(dot(p,float2(127.1,311.7)))*43758.5453);}
float vn(float2 p){float2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+float2(1.,0.)),f.x),mix(h2(i+float2(0.,1.)),h2(i+float2(1.,1.)),f.x),f.y);}
"""
let OCEAN_FRAG = """
 float t=u.t;float night=u.night;
 float3 Vv=cameraPosition-vW;float dist=length(Vv);float3 V=Vv/dist;float2 p=vW.xz;
 float2 uv=(p-u.bx.xy)/u.bx.zw;float dep=1.;
 if(uv.x>0.&&uv.x<1.&&uv.y>0.&&uv.y<1.)dep=t_dm.sample(s_dm,uv).r;
 float calm=mix(.35,1.,smoothstep(0.,.5,dep));
 float2 g=float2(0.);
 g+=wv(p,float2(1.,.35),.035,.9,.06,dist,t);g+=wv(p,float2(-.4,1.),.058,1.25,.05,dist,t);g+=wv(p,float2(.8,-.7),.11,1.6,.045,dist,t);
 g+=wv(p,float2(-.9,-.5),.19,2.1,.04,dist,t);g+=wv(p,float2(.3,.95),.33,2.7,.035,dist,t);g+=wv(p,float2(-.7,.6),.61,3.3,.03,dist,t);
 float lf=1.-smoothstep(60.,700.,dist);float2 q=p*.9+float2(t*.6,t*.4);g+=float2(vn(q)-.5,vn(q+31.7)-.5)*.12*lf;
 g*=calm*1.6;
 float3 N=normalize(float3(-g.x,1.,-g.y));float nv=max(dot(N,V),0.);float F=.02+.98*pow(1.-nv,5.);
 float3 R=reflect(-V,N);R.y=abs(R.y);float3 sn=normalize(u.sun);
 float3 sky=mix(u.hor,u.mid,pow(smoothstep(0.,.5,R.y),.6));sky=mix(sky,u.top,smoothstep(.15,.9,R.y));
 float3 wc=mix(float3(.09,.52,.56),float3(.015,.14,.26),smoothstep(0.,.75,dep));
 wc*=.55+.45*clamp(sn.y*1.4,0.,1.);wc+=float3(0.,.05,.04)*pow(1.-nv,2.)*clamp(sn.y,0.,1.);
 float3 col=mix(wc,sky,F);
 float sd=max(dot(R,sn),0.);float gl=pow(sd,1100.)*6.+pow(sd,180.)*.9+pow(sd,24.)*.12;
 col+=u.sunCol*gl*(1.-night*.92)*smoothstep(-.02,.1,sn.y);
 float sh=1.-smoothstep(.03,.2,dep);float fo=sh*(.55+.45*sin(dep*70.-t*2.4+vn(p*.05)*6.))*(.6+.4*vn(p*.4+t*.2));
 col=mix(col,float3(.92,.97,1.)*(1.-night*.8),clamp(fo*.8,0.,1.));
 col=mix(col,u.fogC,smoothstep(1800.,14000.,dist));
 gl_FragColor=float4(col,1.);
"""

func core02_initScene() {
    R = makeMetalRenderer()
    R.onContextLost = {
        GLLOST = 1
        let d = DOM("gllost"); d.hidden = false
        d.textContent = "그래픽이 잠시 끊겼어요 · 복구 중… (계속 안 되면 눌러서 새로고침)"
        d.onclick = { relaunchApp() }
    }
    R.onContextRestored = { GLLOST = 0; DOM("gllost").hidden = true }
    R.setPixelRatio(Swift.min(devicePixelRatio, 3)); R.setSize(Int(innerWidth), Int(innerHeight))
    MAXA = Double(R.capabilities.maxAnisotropy)
    R.outputEncoding = sRGBEncoding; R.toneMapping = ACESFilmicToneMapping; R.toneMappingExposure = 1.12
    R.shadowMap.enabled = true; R.shadowMap.type = PCFSoftShadowMap; R.physicallyCorrectLights = true
    S = Scene(); C = PerspectiveCamera(62, innerWidth / innerHeight, 1, 20000)
    S.background = Color(FOG); S.fog = Fog(FOG, 1800, 14000)
    hemi = HemisphereLight(0xdbeafe, 0x4b5a3b, 0.7); S.add(hemi)
    sunL = DirectionalLight(0xfff3dc, 2.15); sunL.position.set(500, 1200, 400); sunL.castShadow = true
    sunL.shadow!.mapSize.set(3072, 3072)
    let sc = sunL.shadow!.camera as! OrthographicCamera
    sc.left = -400; sc.right = 400; sc.top = 400; sc.bottom = -400; sc.near = 600; sc.far = 3300
    sunL.shadow!.bias = -0.0004; sunL.shadow!.normalBias = 0.06; sunL.shadow!.radius = 2.5
    S.add(sunL); S.add(sunL.target)
    fl = PointLight(0xff9a40, 0, 900); S.add(fl)

    // 하늘 돔 (원본에 있는 사용되지 않는 그라디언트 캔버스 c 는 결과에 영향이 없어 생략)
    let SU: [String: UniformValue] = ["sun": UniformValue(Vector3(0.35, 0.84, 0.28)), "top": UniformValue(Vector3()), "mid": UniformValue(Vector3()), "hor": UniformValue(Vector3()),
        "sunCol": UniformValue(Vector3()), "night": UniformValue(0.0), "tm": UniformValue(0.0), "cov": UniformValue(0.5)]
    let dm = ShaderMaterial(["uniforms": SU, "side": BackSide, "depthWrite": false, "fog": false,
        "varyings": "float3 vD;",
        "pars": SKY_PARS,
        "vertexShader": "vD=position;gl_Position=projectionMatrix*modelViewMatrix*float4(position,1.);",
        "fragmentShader": SKY_FRAG])
    dome = mesh(SphereGeometry(14000, 48, 32), dm); dome.renderOrder = -10; dome.userData["U"] = SU
    domeU = SU
    do {
        let ec = Canvas2D(512, 256); let x = ec.getContext("2d"); let eg = x.createLinearGradient(0, 0, 0, 256)
        for q in [(0.0, "#1c4f96"), (0.4, "#8fc4ee"), (0.495, "#ffffff"), (0.52, "#59664a"), (1.0, "#20241c")] { eg.addColorStop(q.0, q.1) }
        x.fillStyle = eg; x.fillRect(0, 0, 512, 256)
        for _ in 0..<40 {
            x.fillStyle = "rgba(255,255,255,.35)"; x.beginPath(); x.ellipse(rnd(0, 512), rnd(40, 115), rnd(10, 40), rnd(3, 9), 0, 0, 7); x.fill()
        }
        x.fillStyle = "#fff"; x.beginPath(); x.arc(150, 45, 14, 0, 7); x.fill()
        let et = CanvasTexture(ec); et.mapping = EquirectangularReflectionMapping; et.encoding = sRGBEncoding
        S.environment = PMREMGenerator(R).fromEquirectangular(et).texture
        dome.frustumCulled = false; S.add(dome)
    }
    // 바다/호수: 파도 노멀 + 프레넬 반사 + 태양 반사 + 수심색 + 해안 거품
    do {
        let U0 = SU
        let DW = Int(jsRound(500 * MAPSZ.squareRoot() * GQ.dm)), DH = Int(jsRound(536 * MAPSZ.squareRoot() * GQ.dm))
        var dd = [UInt8](repeating: 0, count: DW * DH * 4)
        for j in 0..<DH {
            for i in 0..<DW {
                let h = terrain(TOX - TW / 2 + (Double(i) + 0.5) / Double(DW) * TW, TOZ - TH / 2 + (Double(j) + 0.5) / Double(DH) * TH), k = (j * DW + i) * 4
                dd[k] = UInt8(jsRound(cl(-h / 6, 0, 1) * 255)); dd[k + 3] = 255
            }
        }
        let dt = DataTexture(dd, DW, DH, RGBAFormat)
        dt.minFilter = LinearFilter; dt.magFilter = LinearFilter; dt.wrapS = ClampToEdgeWrapping; dt.wrapT = ClampToEdgeWrapping; dt.needsUpdate = true
        let og = PlaneGeometry(40000, 40000); og.rotateX(-Double.pi / 2)
        let om = ShaderMaterial(["polygonOffset": true, "polygonOffsetFactor": 1, "polygonOffsetUnits": 8,
            "uniforms": ["t": UniformValue(0.0), "sun": U0["sun"]!, "top": U0["top"]!, "mid": U0["mid"]!, "hor": U0["hor"]!, "sunCol": U0["sunCol"]!, "night": U0["night"]!,
                         "fogC": UniformValue(S.fog!.color), "dm": UniformValue(dt), "bx": UniformValue(Vector4(TOX - TW / 2, TOZ - TH / 2, TW, TH))] as [String: UniformValue],
            "varyings": "float3 vW;",
            "pars": OCEAN_PARS,
            "vertexShader": "float4 w=modelMatrix*float4(position,1.);vW=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;",
            "fragmentShader": OCEAN_FRAG])
        ocean = mesh(og, om)
        S.add(ocean)
    }
}
func relaunchApp() { AppLifecycle.reload() }

// 섬/산맥 지형
let FARM = Color(0xa3ad4c)
let FLD: [Color] = [0xc2b866, 0x93a647, 0x6f8f38, 0xcbb976, 0x8a6a45, 0xa8ba52].map { Color($0) }
let MOWC = Color(0x6aa14c)
let TU = UniformValue(0.0)
let GLPX = 0.0

struct MgPart { var g: BufferGeometry; var s: [Double]; var p: [Double]; var c: [Double]; var dk: Bool = false }
func mg(_ parts: [MgPart]) -> BufferGeometry {
    var pos: [Float] = [], nor: [Float] = [], col: [Float] = []
    var idx: [UInt32] = []
    let c = Color()
    var off = 0
    for q in parts {
        let g = q.g.clone(); g.scale(q.s[0], q.s[1], q.s[2]); g.translate(q.p[0], q.p[1], q.p[2]); g.computeBoundingBox()
        let bb = g.boundingBox!, P2 = g.attributes["position"]!, N2 = g.attributes["normal"]!
        let j = 0.9 + random() * 0.2
        c.setRGB(q.c[0], q.c[1], q.c[2]).offsetHSL(HUE, 0, 0)
        for i in 0..<P2.count {
            let y = P2.getY(i)
            let k = (q.dk ? 0.55 + 0.45 * Swift.min(1, Swift.max(0, (y - bb.min.y) / (((bb.max.y - bb.min.y) != 0 ? (bb.max.y - bb.min.y) : 1)))) : 1) * j
            pos.append(Float(P2.getX(i))); pos.append(Float(y)); pos.append(Float(P2.getZ(i)))
            nor.append(Float(N2.getX(i))); nor.append(Float(N2.getY(i))); nor.append(Float(N2.getZ(i)))
            col.append(Float(c.r * k)); col.append(Float(c.g * k)); col.append(Float(c.b * k))
        }
        if let ix = g.index { for i in 0..<ix.count { idx.append(ix.array[i] + UInt32(off)) } }
        else { for i in 0..<P2.count { idx.append(UInt32(i + off)) } }
        off += P2.count
    }
    let r = BufferGeometry()
    r.setAttribute("position", BufferAttribute(pos, 3)); r.setAttribute("normal", BufferAttribute(nor, 3)); r.setAttribute("color", BufferAttribute(col, 3)); r.setIndex(idx)
    return r
}
func IC(_ d: Int) -> BufferGeometry { return IcosahedronGeometry(1, d) }
func CN(_ r: Double, _ h: Double) -> BufferGeometry { return ConeGeometry(r, h, 6) }
var LEAF: Texture!
func makeLEAF() -> Texture {
    let c = Canvas2D(256, 256); let g = c.getContext("2d")
    for _ in 0..<750 {
        let a = random() * 6.283, d = random().squareRoot() * 108, v = Int(toInt32(165 + random() * 90))
        g.fillStyle = "rgb(\(v),\(v),\(v))"; g.beginPath(); g.ellipse(128 + cos(a) * d, 128 + sin(a) * d, 11, 5, random() * 3.14, 0, 6.283); g.fill()
    }
    g.fillStyle = "#fff"; g.fillRect(0, 0, 16, 16)
    let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA)
    return t
}
func treeGeo(_ pine: Bool) -> BufferGeometry {
    var pos: [Float] = [], nor: [Float] = [], col: [Float] = [], uv: [Float] = []
    var idx: [UInt32] = []
    let c = Color()
    func vert(_ p: Vector3, _ n: Vector3, _ k: Color, _ u: Double, _ v: Double) {
        pos.append(Float(p.x)); pos.append(Float(p.y)); pos.append(Float(p.z))
        nor.append(Float(n.x)); nor.append(Float(n.y)); nor.append(Float(n.z))
        col.append(Float(k.r)); col.append(Float(k.g)); col.append(Float(k.b))
        uv.append(Float(u)); uv.append(Float(v))
    }
    func quad(_ pts: [Vector3], _ ns: [Vector3], _ k: Color, _ uvs: [[Double]]) {
        let o = UInt32(pos.count / 3)
        for (i, p) in pts.enumerated() { vert(p, ns[i], k, uvs[i][0], uvs[i][1]) }
        idx.append(contentsOf: [o, o + 1, o + 2, o, o + 2, o + 3, o, o + 2, o + 1, o, o + 3, o + 2])
    }
    func limb(_ A: Vector3, _ B: Vector3, _ r0: Double, _ r1: Double) {
        let d = B.clone().sub(A).normalize(), x = Vector3(1, 0, 0).cross(d).normalize(), z = d.clone().cross(x)
        let k = Color(0.23, 0.16, 0.1).offsetHSL(0, 0, rnd(-0.02, 0.02))
        for i in 0..<5 {
            let n = [Double(i), Double(i + 1)].map { j in x.clone().multiplyScalar(cos(j * 1.2566)).addScaledVector(z, sin(j * 1.2566)) }
            let w = [0.02, 0.98]
            quad([A.clone().addScaledVector(n[0], r0), A.clone().addScaledVector(n[1], r0), B.clone().addScaledVector(n[1], r1), B.clone().addScaledVector(n[0], r1)], [n[0], n[1], n[1], n[0]], k, [w, w, w, w])
        }
    }
    func card(_ m: Vector3, _ ax: Vector3, _ ay: Vector3, _ center: Vector3, _ k: Color) {
        let pts = [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]].map { ij in m.clone().addScaledVector(ax, ij[0]).addScaledVector(ay, ij[1]) }
        quad(pts, pts.map { p in p.clone().sub(center).normalize().add(Vector3(0, 0.5, 0)).normalize() }, k, [[0, 0], [1, 0], [1, 1], [0, 1]])
    }
    if pine {
        limb(Vector3(0, 0, 0), Vector3(0, 0.95, 0), 0.1, 0.015)
        for t in 0..<7 {
            let td = Double(t)
            let y = 0.24 + td * 0.115, r = 0.95 * (1 - td / 8.2)
            for i in 0..<5 {
                let a = Double(i) * 1.2566 + td * 0.7 + rnd(-0.2, 0.2)
                let out = Vector3(cos(a), 0, sin(a)), side = Vector3(-out.z, 0, out.x)
                c.setRGB(0.1, 0.27, 0.14).offsetHSL(HUE, 0, td * 0.008 + rnd(-0.025, 0.025))
                card(out.clone().multiplyScalar(r * 0.5).setY(y), out.clone().multiplyScalar(r * 0.62).setY(-0.07), side.multiplyScalar(r * 0.48), Vector3(0, y - 0.2, 0), c)
            }
        }
        card(Vector3(0, 0.98, 0), Vector3(0.14, 0, 0), Vector3(0, 0.11, 0), Vector3(0, 0.8, 0), c)
    } else {
        let top = Vector3(0.02, 0.5, 0), mid = Vector3(0, 0.74, 0)
        limb(Vector3(0, 0, 0), top, 0.13, 0.07)
        for i in 0..<5 {
            let a = Double(i) * 1.2566 + rnd(-0.3, 0.3)
            limb(Vector3(0, rnd(0.32, 0.48), 0), Vector3(cos(a) * 0.62, rnd(0.62, 0.88), sin(a) * 0.62), 0.055, 0.015)
        }
        for i in 0..<34 {
            let y = 1 - 2 * (Double(i) + 0.5) / 34, a = Double(i) * 2.4, q = (1 - y * y).squareRoot(), d = rnd(0.55, 1)
            let m = Vector3(cos(a) * q * 0.95 * d, 0.74 + y * 0.4 * d, sin(a) * q * 0.95 * d)
            let ax = Vector3(rnd(-1, 1), rnd(-0.5, 0.5), rnd(-1, 1)).normalize()
            let ay = Vector3(rnd(-1, 1), rnd(0.2, 1), rnd(-1, 1)).cross(ax).normalize()
            let sz = rnd(0.3, 0.45)
            c.setRGB(0.18, 0.38, 0.12).offsetHSL(HUE + rnd(-0.025, 0.025), 0, y * 0.06 + rnd(-0.025, 0.025))
            card(m, ax.multiplyScalar(sz), ay.multiplyScalar(sz * 0.75), mid, c)
        }
    }
    let r = BufferGeometry()
    r.setAttribute("position", BufferAttribute(pos, 3)); r.setAttribute("normal", BufferAttribute(nor, 3)); r.setAttribute("color", BufferAttribute(col, 3)); r.setAttribute("uv", BufferAttribute(uv, 2))
    r.setIndex(idx)
    return r
}
var TG: (pine: BufferGeometry, oak: BufferGeometry)!
var TM: MeshStandardMaterial!

// ===== 지형 질감: 4단계 디테일(5m·32m·300m·2.5km) + 바이옴 색 변화 + 경사 암석 =====
let DRYG = Color(0x7f8c3c), DKG = Color(0x244f20), WETS = Color(0x8d8264), ROCK = Color(0x6e675c)
func vnz(_ P: Int) -> (Double, Double) -> Double {
    var L: [Double] = []
    for _ in 0..<(P * P) { L.append(random()) }
    return { x, y in
        let fx = x / 256 * Double(P), fy = y / 256 * Double(P), ix = Int(floor(fx)), iy = Int(floor(fy)), u = fx - Double(ix), v = fy - Double(iy)
        let sx = u * u * (3 - 2 * u), sy = v * v * (3 - 2 * v)
        let a = L[(iy % P) * P + ix % P], b = L[(iy % P) * P + (ix + 1) % P], c = L[((iy + 1) % P) * P + ix % P], d = L[((iy + 1) % P) * P + (ix + 1) % P]
        return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy
    }
}
func mkGT(_ fn: (Double, Double) -> Double) -> CanvasTexture {
    let c = Canvas2D(256, 256); let g = c.getContext("2d"); let im = g.createImageData(256, 256)
    for y in 0..<256 {
        for x in 0..<256 {
            let v = UInt8(Swift.max(0, Swift.min(255, Int(toInt32(fn(Double(x), Double(y)))))))
            let k = (y * 256 + x) * 4
            im.data[k] = v; im.data[k + 1] = v; im.data[k + 2] = v; im.data[k + 3] = 255
        }
    }
    g.putImageData(im, 0, 0)
    let tx = CanvasTexture(c); tx.wrapS = RepeatWrapping; tx.wrapT = RepeatWrapping; tx.anisotropy = Int(MAXA)
    return tx
}
var TXF: Texture!, MACT: Texture!
func nzp(_ x: Double, _ z: Double) -> Double { return Swift.max(0, Swift.min(1, nz(x, z))) }
let TMB0: Bool = matchMedia("(pointer:coarse)")

func TERRAIN_SHADER(_ m: Material) {
    m.onBeforeCompile = { sh in
        sh.uniforms["uMac"] = UniformValue(MACT)
        sh.vertexShader = sh.vertexShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float3 vTWP;\n@varying float3 vTWN;")
            .replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\nvTWP = ( modelMatrix * float4( transformed, 1.0 ) ).xyz;\nvTWN = normalize( mat3_of( modelMatrix ) * objectNormal );")
        sh.fragmentShader = sh.fragmentShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float3 vTWP;\n@varying float3 vTWN;")
            .replacingOccurrences(of: "#include <map_fragment>", with: """

#ifdef USE_MAP
 float tdA = t_map.sample( s_map, vUv * 7.3 ).r;
 float tdB = t_map.sample( s_map, vUv ).r;
 float tdC = t_uMac.sample( s_uMac, vUv * 0.11 + float2( 0.31, 0.77 ) ).r;
 float tdD = t_uMac.sample( s_uMac, vUv * 0.0127 ).r;
 float2x2 tdR = float2x2( float2( 0.8, -0.6 ), float2( 0.6, 0.8 ) );
 tdA = ( tdA + t_map.sample( s_map, tdR * vUv * 7.3 + 0.37 ).r - 0.5 ) * 1.0;
 tdB = ( tdB + t_map.sample( s_map, tdR * vUv * 0.93 + 0.61 ).r - 0.5 ) * 1.0;
 float tdFar = 1.0 - 0.5 * smoothstep( 500.0, 3500.0, length( vTWP - cameraPosition ) );
 float tdN = ( 1.0 + ( tdA - 0.5 ) * 0.55 ) * ( 1.0 + ( tdB - 0.5 ) * 0.7 ) * ( 1.0 + ( tdC - 0.5 ) * 0.9 * tdFar ) * ( 1.0 + ( tdD - 0.5 ) * 0.7 * tdFar );
 #if \(TMB0 ? 0 : 1)
 float tdDist = length( vTWP - cameraPosition );
 float tdNear = 1.0 - smoothstep( 25.0, 450.0, tdDist );
 float tdFine = ( t_map.sample( s_map, vUv * 61.0 ).r - 0.5 ) * 0.55 + ( t_map.sample( s_map, tdR * vUv * 157.0 + 0.2 ).r - 0.5 ) * 0.5;
 tdN *= 1.0 + tdFine * tdNear * 0.9;
 #endif
 float tdT = t_uMac.sample( s_uMac, vUv * 0.037 + float2( 0.6, 0.2 ) ).r - 0.5;
 diffuseColor.rgb *= float3( 1.0 + tdT * 0.26 * tdFar, 1.0 + tdT * 0.08 * tdFar, 1.0 - tdT * 0.24 * tdFar );
 diffuseColor.rgb *= clamp( tdN, 0.3, 1.9 ) * 0.9;
#endif
""")
            .replacingOccurrences(of: "#include <color_fragment>", with: """
#include <color_fragment>
 {
  float3 cnW = normalize( vTWN );
  float cliffK = 1.0 - smoothstep( 0.78, 0.93, cnW.y );
  if ( cliffK > 0.001 ) {
   float3 bw = pow( abs( cnW ), float3( 4.0 ) );
   bw = bw / ( bw.x + bw.y + bw.z );
   float3 pp = vTWP;
   float rF = t_map.sample( s_map, pp.zy * 0.35 ).r * bw.x + t_map.sample( s_map, pp.xz * 0.35 ).r * bw.y + t_map.sample( s_map, pp.xy * 0.35 ).r * bw.z;
   float rM = t_map.sample( s_map, pp.zy * 0.06 ).r * bw.x + t_map.sample( s_map, pp.xz * 0.06 ).r * bw.y + t_map.sample( s_map, pp.xy * 0.06 ).r * bw.z;
   float mA = t_uMac.sample( s_uMac, pp.zy * 0.011 ).r * bw.x + t_uMac.sample( s_uMac, pp.xz * 0.011 ).r * bw.y + t_uMac.sample( s_uMac, pp.xy * 0.011 ).r * bw.z;
   float strata = 0.5 + 0.5 * sin( pp.y * 0.5 + mA * 8.0 + rM * 1.5 );
   strata = mix( strata, 0.55, smoothstep( 250.0, 2200.0, length( vTWP - cameraPosition ) ) * 0.85 );
   float3 rockDark = float3( 0.30, 0.26, 0.22 );
   float3 rockLight = float3( 0.58, 0.52, 0.44 );
   float3 rock = mix( rockDark, rockLight, clamp( strata * 0.65 + mA * 0.6 - 0.1, 0.0, 1.0 ) );
   rock *= 0.55 + 0.9 * rM * ( 0.7 + 0.6 * rF );
   rock = mix( rock, float3( 0.20, 0.30, 0.15 ), smoothstep( 0.55, 0.9, rF ) * 0.18 * ( 1.0 - cliffK * 0.4 ) );
   diffuseColor.rgb = mix( diffuseColor.rgb, rock, cliffK * 0.94 );
  }
 }
""")
    }
}

// ===== 청크 지형/나무: 가까운 곳부터 조금씩 만들어 붙임 (점진 로딩) =====
let CH = 2000.0
let CS: Double = TMB0 ? GQ.cs[1] : GQ.cs[0]
let CSP: Double = CH / CS
let CNX = Int(ceil(TW / CH)), CNZ = Int(ceil(TH / CH))
let X0 = TOX - TW / 2, Z0 = TOZ - TH / 2
var tMat: MeshStandardMaterial!
var tIdx: IndexBuffer!
var TREEM: [InstancedMesh] = []

func buildTerrainChunk(_ ci: Int, _ cj: Int) -> Gen {
    return Gen { gen in
        let n = Int(CS), s = CSP, x0 = X0 + Double(ci) * CH, z0 = Z0 + Double(cj) * CH, G = n + 3
        var H = [Float](repeating: 0, count: G * G)
        for j in -1...(n + 1) {
            for i in -1...(n + 1) { H[(j + 1) * G + i + 1] = Float(terrain(x0 + Double(i) * s, z0 + Double(j) * s)) }
            if (j & 3) == 3 { gen.yield() }
        }
        let V = (n + 1) * (n + 1)
        var pos = [Float](repeating: 0, count: V * 3), nor = [Float](repeating: 0, count: V * 3), col = [Float](repeating: 0, count: V * 3), uv = [Float](repeating: 0, count: V * 2)
        let cc = Color()
        for j in 0...n {
            if (j & 7) == 7 { gen.yield() }
            for i in 0...n {
                let k = j * (n + 1) + i, g = (j + 1) * G + i + 1, y = Double(H[g]), wx = x0 + Double(i) * s, wz = z0 + Double(j) * s, cd = cityD(wx, wz)
                pos[k * 3] = Float(Double(i) * s); pos[k * 3 + 1] = Float(y); pos[k * 3 + 2] = Float(Double(j) * s)
                let dx = Double(H[g + 1] - H[g - 1]) / (2 * s), dz = Double(H[g + G] - H[g - G]) / (2 * s), il = 1 / (dx * dx + 1 + dz * dz).squareRoot()
                nor[k * 3] = Float(-dx * il); nor[k * 3 + 1] = Float(il); nor[k * 3 + 2] = Float(-dz * il)
                uv[k * 2] = Float((wx - X0) / TW); uv[k * 2 + 1] = Float(1 - (wz - Z0) / TH)
                cc.setHex(y > 0.2 && y < 12 && cd < 20 ? 0x6f7468 : y < 0.2 ? 0x164e63 : y < 2.4 ? 0xd6c79c : y < 90 ? 0x3f7d32 : y < 260 ? 0x2f6327 : y < 520 ? 0x6b7280 : 0xe5e7eb)
                if y >= 2.4 && y < 7 && cd > 25 { cc.lerp(FARM, nz(wx * 0.011, wz * 0.011) * 0.75) }
                if y >= 2.4 && y < 150 && cd > 25 {
                    cc.lerp(DRYG, nzp(wx * 0.0045 + 9, wz * 0.0045) * 0.4)
                    if y > 4 { cc.lerp(DKG, nzp(wx * 0.02, wz * 0.02) * 0.3) }
                } else if y > 0.2 && y < 0.9 { cc.lerp(WETS, 0.5) }
                if y >= 2.4 && y < 7 && cd > 25 && abs(dx) < 0.12 && abs(dz) < 0.12 {
                    let r = hs(floor((wx * 0.866 + wz * 0.5) / 240), floor((-wx * 0.5 + wz * 0.866) / 320))
                    if r < 0.82 { cc.lerp(FLD[Int(toInt32(r / 0.82 * Double(FLD.count)))], 0.6) }
                }
                for rw in RW {
                    let ax = axf(rw, wx), az = abs(wz - rw.z)
                    if ax < rw.w * 1.9 + 40 && az < rw.len * 0.58 + 40 { cc.setHex(0x4e8a3a).lerp(MOWC, (0.5 + 0.5 * sin(wz * 0.0524)) * 0.4); break }
                }
                cc.offsetHSL(HUE, 0, (sin(wx * 0.07) + cos(wz * 0.07)) * 0.025)
                if y >= 2.4 {
                    let sl = Swift.max(abs(dx), abs(dz))
                    if sl > 0.2 { let a = Swift.min(0.85, (sl - 0.2) * 1.6); cc.r += (ROCK.r - cc.r) * a; cc.g += (ROCK.g - cc.g) * a; cc.b += (ROCK.b - cc.b) * a }
                }
                col[k * 3] = Float(cc.r); col[k * 3 + 1] = Float(cc.g); col[k * 3 + 2] = Float(cc.b)
            }
        }
        gen.yield()
        let g = BufferGeometry()
        g.setAttribute("position", BufferAttribute(pos, 3)); g.setAttribute("normal", BufferAttribute(nor, 3)); g.setAttribute("color", BufferAttribute(col, 3)); g.setAttribute("uv", BufferAttribute(uv, 2)); g.setIndex(tIdx)
        let t = Mesh(g, tMat); t.position.set(x0, 0, z0); t.receiveShadow = true; t.matrixAutoUpdate = false; t.updateMatrix(); S.add(t)
    }
}
var TPL = 0, TOK = 0
func buildTreeChunk(_ ci: Int, _ cj: Int) -> Gen {
    return Gen { gen in
        let x0 = X0 + Double(ci) * CH, z0 = Z0 + Double(cj) * CH
        let sd32 = toInt32(SEED) ^ Int32(truncatingIfNeeded: imul(ci + 7, 73856093)) ^ Int32(truncatingIfNeeded: imul(cj + 13, 19349663))
        var a = UInt32(bitPattern: sd32); if a == 0 { a = 1 }
        func lr() -> Double {
            a = a &+ 0x6D2B79F5
            var t = imul(a ^ (a >> 15), 1 | a)
            t = (t &+ imul(t ^ (t >> 7), 61 | t)) ^ t
            return Double(t ^ (t >> 14)) / 4294967296
        }
        let o = Object3D()
        var PM: [Matrix4] = [], PC: [Double] = [], BM: [Matrix4] = [], BC: [Double] = []
        func vn(_ x: Double, _ z: Double) -> Bool {
            for i in 0..<VIL.count { let v = VIL[i], dx = v[0] - x, dz = v[1] - z; if dx * dx + dz * dz < 44100 { return true } }
            return false
        }
        var tr = 0
        while tr < 26000 && (PM.count < TPL || BM.count < TOK) {
            defer { tr += 1 }
            if (tr & 127) == 127 { gen.yield() }
            let x = x0 + lr() * CH, z = z0 + lr() * CH
            let fa = nz(x * 0.0013 + 11, z * 0.0013 + 5) >= 0.55 || lr() <= 0.08
            let fb = nz(x * 0.0042 + 31, z * 0.0042 + 17) >= 0.6 || lr() <= 0.03
            if !fa && !fb { continue }
            let y = terrain(x, z), pl = y < 4.2
            if pl ? (!fb || nz(x * 0.0016 + 3, z * 0.0016 + 8) >= 0.52 || vn(x, z)) : !fa { continue }
            if y < 2.6 || y > 300 || cityD(x, z) < 120 || (rwAt(x, z, 200) != nil || platAt(x, z, 60)) || onRoad(x, z, 14) { continue }
            if y > 150 && lr() < (y - 150) / 200 { continue }
            let br = y < 110 && (pl || lr() < 0.55)
            if br ? BM.count >= TOK : PM.count >= TPL { continue }
            let h = (br ? 8 : 10) + lr() * 12 * (1 - y / 500)
            o.position.set(x, y - 0.4, z); o.rotation.y = lr() * 6.28
            if br { let w = h * (0.24 + lr() * 0.06); o.scale.set(w, h * 0.72, w) }
            else { let w = h * (0.24 + lr() * 0.1); o.scale.set(w, h, w) }
            o.updateMatrix()
            let m = o.matrix.clone()
            let c0 = 0.85 + lr() * 0.3, c1 = 0.85 + lr() * 0.3, c2 = 0.85 + lr() * 0.3
            if br { BM.append(m); BC.append(contentsOf: [c0, c1, c2]) } else { PM.append(m); PC.append(contentsOf: [c0, c1, c2]) }
        }
        let col = Color()
        gen.yield()
        for (M, Cc, geo) in [(PM, PC, TG.pine), (BM, BC, TG.oak)] {
            if M.isEmpty { continue }
            gen.yield()
            let im = InstancedMesh(geo, TM, M.count)
            for (k, m) in M.enumerated() { im.setMatrixAt(k, m); col.setRGB(Cc[k * 3], Cc[k * 3 + 1], Cc[k * 3 + 2]); im.setColorAt(k, col) }
            im.castShadow = false; im.frustumCulled = false; im.userData["c"] = [x0 + CH / 2, z0 + CH / 2]; S.add(im); TREEM.append(im)
        }
    }
}
// 작업 큐: 포커스(시작 공항/플레이어)에서 가까운 순. 지형 먼저, 나무는 뒤로 밀림
final class TQItem { var k = 0, i = 0, j = 0; var d = 0.0; var g: Gen? }
var _tpE: El? = nil
var _tpT = ""
var TQ: [TQItem] = []
var TQn = 0.0, TFX = 0.0, TFZ = 0.0, TQt = 0.0
var TQc: TQItem? = nil
func tFocus(_ x: Double, _ z: Double) {
    TFX = x; TFZ = z
    if TQ.isEmpty { return }
    for q in TQ { let dx = X0 + (Double(q.i) + 0.5) * CH - x, dz = Z0 + (Double(q.j) + 0.5) * CH - z; q.d = (dx * dx + dz * dz).squareRoot() + (q.k != 0 ? 2500 : 0) }
    TQ.jsSort { $0.d - $1.d }
}
func tReady(_ x: Double, _ z: Double, _ r: Double) -> Bool {
    return TQc == nil && !TQ.contains(where: { q in let dx = X0 + (Double(q.i) + 0.5) * CH - x, dz = Z0 + (Double(q.j) + 0.5) * CH - z; return dx * dx + dz * dz < r * r })
}
func tPump(_ ms: Double) {
    if TQc == nil && TQ.isEmpty { return }
    let t0 = performanceNow()
    while (TQc != nil || !TQ.isEmpty) && performanceNow() - t0 < ms {
        if TQc == nil {
            let q = TQ.removeFirst()
            q.g = q.k != 0 ? buildTreeChunk(q.i, q.j) : buildTerrainChunk(q.i, q.j)
            TQc = q
        }
        if TQc!.g!.next() { TQc = nil }
    }
    let el = _tpE ?? { _tpE = DOM("tp"); return _tpE! }()
    let left = TQ.count + (TQc != nil ? 1 : 0)
    if left != 0 {
        let tx = "지형 로딩 " + String(Int(jsRound((1 - Double(left) / TQt) * 100))) + "%"
        if tx != _tpT { if _tpT.isEmpty { el.style["display"] = "block" }; _tpT = tx; el.textContent = tx }
    } else if !_tpT.isEmpty { _tpT = ""; el.style["display"] = "none" }
}
let _fr = Frustum(), _pm = Matrix4(), _sp = Sphere(Vector3(), 1500)
var _tvM = [Double](repeating: 0, count: 18)
var _tvN = -1
func treeVis() {
    C.updateMatrixWorld()
    do {
        let e = C.matrixWorld.elements, q = C.projectionMatrix.elements
        var same = _tvN == TREEM.count && _tvM[16] == q[0] && _tvM[17] == q[5]
        if same { for i in 0..<16 { if _tvM[i] != e[i] { same = false; break } } }
        if same { return }
        for i in 0..<16 { _tvM[i] = e[i] }
        _tvM[16] = q[0]; _tvM[17] = q[5]; _tvN = TREEM.count
    }
    _pm.multiplyMatrices(C.projectionMatrix, C.matrixWorldInverse); _fr.setFromProjectionMatrix(_pm)
    let cp = C.position
    for m in TREEM {
        let c = m.userData["c"] as! [Double]
        _sp.center.set(c[0], 150, c[1])
        let dx = c[0] - cp.x, dz = c[1] - cp.z
        m.visible = dx * dx + dz * dz < 169e6 && _fr.intersectsSphere(_sp)
    }
}
