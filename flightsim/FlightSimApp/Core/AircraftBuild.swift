// js/core/05-aircraft.js 의 build() 변환: 기체 모델 생성 (동체, 날개, 꼬리, 엔진, 기어 ...)
import Foundation

/// 동체 패널 라인/리벳: three 의 onBeforeCompile 문자열 치환을 MSL 조각으로 옮긴 것
/// 규약: `#include <common>` 뒤에 @varying 선언, `#include <begin_vertex>`/`#include <color_fragment>`/`#include <normal_fragment_maps>`/
/// `#include <clearcoat_normal_fragment_begin>` 자리 마커를 쓰고, 프래그먼트 main 의 첫 줄은 `#include <clipping_planes_fragment>` 이다.
struct PanelOpts { var N = 18.0, zs = 1.45, sp = 0.085, bump = 1.0, dark = 0.2 }
func panelize(_ m: Material, _ o: PanelOpts = PanelOpts()) -> Material {
    m.onBeforeCompile = { sh in
        func D(_ v: Double) -> String { return toFixed(v, 4) }
        sh.vertexShader = sh.vertexShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float3 vOP;")
            .replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\nvOP=position;")
        sh.fragmentShader = sh.fragmentShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float3 vOP;")
            .replacingOccurrences(of: "#include <color_fragment>", with: """
#include <color_fragment>
float skH=0.,skC=0.,skR=0.;
{
 const float N=\(D(o.N)),SKT=6.2831853,DA=SKT/N,ZS=\(D(o.zs)),SP=\(D(o.sp)),GW=.0065,RW=.0105,RO=.032;
 float pw=max(length(float3(fwidth(vOP.x),fwidth(vOP.y),fwidth(vOP.z))),1e-5);
 float r=length(vOP.xy)+1e-4;
 float th=atan2(vOP.x,vOP.y)+3.14159265;
 float t=th/DA+.5;float cell=fmod(floor(t),N);float f=fract(t);
 float dL=min(f,1.-f)*DA*r;
 float off=fract(sin(cell*12.9898+1.7)*43758.5453)*ZS;
 float c=(vOP.z+off)/ZS;float dC=min(fract(c),1.-fract(c))*ZS;
 float fa=smoothstep(.07,.2,DA*r);
 float aL=max(GW,pw*1.2),aC=max(GW,pw*1.2);
 float gL=(1.-smoothstep(0.,aL,dL))*min(1.,GW/aL)*fa;
 float gC=(1.-smoothstep(0.,aC,dC))*min(1.,GW/aC);
 float ar=max(RW,pw*1.2),rf=1.-smoothstep(SP*.2,SP*.5,pw);
 float zl=(fract(vOP.z/SP)-.5)*SP;
 float al=(fract(th*r/SP)-.5)*SP;
 float rL=(1.-smoothstep(0.,ar,length(float2(zl,dL-RO))))*min(1.,RW*RW/(ar*ar))*rf*fa;
 float rC=(1.-smoothstep(0.,ar,length(float2(al,dC-RO))))*min(1.,RW*RW/(ar*ar))*rf;
 skR=max(rL,rC);skC=max(gL,gC);
 skH=-(skC*.0042)+skR*.0016;
 diffuseColor.rgb*=1.-\(D(o.dark))*skC-.08*skR;
}
""")
            .replacingOccurrences(of: "#include <normal_fragment_maps>", with: """
#include <normal_fragment_maps>
{
 float3 dpx=dfdx(-vViewPosition),dpy=dfdy(-vViewPosition);
 float3 R1=cross(dpy,normal),R2=cross(normal,dpx);
 float det=dot(dpx,R1);
 float3 gr=sign(det)*(dfdx(skH)*R1+dfdy(skH)*R2);
 normal=normalize(abs(det)*normal-gr*\(D(o.bump * 1.8)));
}
""")
            .replacingOccurrences(of: "#include <clearcoat_normal_fragment_begin>", with: "#include <clearcoat_normal_fragment_begin>\n#ifdef USE_CLEARCOAT\nclearcoatNormal=normal;\n#endif")
    }
    return m
}
// 휠웰 개구부 [zc, 반길이, 안쪽각, 바깥각(바닥에서 잰 라디안), 웰 천장 y] — 동체 외피·남색 도장에서 이 영역을 파내고(discard) 안쪽에 웰 내부를 만든다
let WELLS: [[Double]] = [[-6.5, 0.95, 0.06, 0.5, -0.35, 0, 1.25], [1.55, 1.0, 0.28, 1.1, -0.45, 1, -2.0]]
@discardableResult func holeCut(_ m: Material, _ key: String) -> Material {
    let old = m.onBeforeCompile
    func F(_ v: Double) -> String { return "(" + toFixed(v, 4) + ")" }
    var cs = ""
    for w in WELLS { cs += "if(abs(vHQ.z-" + F(w[0]) + ")<" + F(w[1]) + "&&vHQ.y<0.){float ha=atan2(abs(vHQ.x),-vHQ.y);if(ha>" + F(w[2]) + "&&ha<" + F(w[3]) + ")discard_fragment();}\n" }
    m.onBeforeCompile = { sh in
        if let o = old { o(sh) }
        sh.vertexShader = sh.vertexShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float3 vHQ;")
            .replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\nvHQ=position;")
        sh.fragmentShader = sh.fragmentShader
            .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float3 vHQ;")
            .replacingOccurrences(of: "#include <clipping_planes_fragment>", with: "#include <clipping_planes_fragment>\n" + cs)
    }
    m.customProgramCacheKey = { "holecut-" + key }
    return m
}

func merge(_ a: [String: Any], _ b: [String: Any]) -> [String: Any] { var r = a; for (k, v) in b { r[k] = v }; return r }

final class ACBuild {
    let TY: ACTItem, LV: LiveryRec, SP: Spec
    var sk: Canvas2D!
    var W: MeshStandardMaterial!, Wf: MeshStandardMaterial!, B: MeshPhysicalMaterial!, Ac: MeshStandardMaterial!, D: MeshStandardMaterial!, Mt: MeshStandardMaterial!, Ch: MeshStandardMaterial!
    var glass: MeshPhysicalMaterial!, cabinGlass: MeshPhysicalMaterial!
    var PRT: [[Double]] = []
    let fusG = Group()
    var cabins: [MeshStandardMaterial] = []
    var wn = 0
    init() {
        TY = (ACI >> 1) >= 0 && (ACI >> 1) < ACT.count ? ACT[ACI >> 1] : ACT[0]
        LV = ACL[TY.al[ACI & 1]]
        SP = specOf(TY)
    }
    func rad(_ z: Double) -> Double {
        let PR = PRT; var i = 1
        while i < PR.count - 1 && z > PR[i][0] { i += 1 }
        let a = PR[i - 1], b = PR[i]
        return a[1] + (b[1] - a[1]) * cl((z - a[0]) / (b[0] - a[0]), 0, 1)
    }
    func skin(_ r: Double) -> MeshStandardMaterial {
        let t = CanvasTexture(sk); t.wrapS = RepeatWrapping; t.wrapT = RepeatWrapping; t.repeat_.set(r, r); t.anisotropy = Int(MAXA); t.encoding = sRGBEncoding
        return MeshStandardMaterial(["color": 0xc6cacd, "map": t, "bumpMap": t, "bumpScale": 0.012, "metalness": 0.9, "roughness": 0.43])
    }
    func lathe(_ profile: [[Double]], _ material: Material, _ rot: Bool = true) -> Mesh {
        let g = LatheGeometry(profile.map { Vector2($0[0], $0[1]) }, 64); if rot { g.rotateX(Double.pi / 2) }
        return mesh(g, material)
    }
    func extruded(_ pts: [[Double]], _ depth: Double, _ material: Material) -> Mesh {
        let sh = Shape(); sh.moveTo(pts[0][0], pts[0][1]); for i in 1..<pts.count { sh.lineTo(pts[i][0], pts[i][1]) }; sh.closePath()
        var o = ExtrudeOptions(); o.depth = depth; o.bevelEnabled = true; o.bevelSegments = 3; o.steps = 1; o.bevelSize = 0.055; o.bevelThickness = 0.045; o.curveSegments = 8
        let g = ExtrudeGeometry(sh, o); g.rotateX(Double.pi / 2); g.computeVertexNormals()
        return mesh(g, material === W ? Wf : material)
    }
    @discardableResult func surfG(_ fn: (Double, Double) -> (Double, Double), _ nu: Int, _ nv: Int, _ m: Material, _ off: Double, _ uvf: ((Double, Double) -> [Double])? = nil) -> Mesh {
        var v: [Double] = [], ix: [Int] = [], uv: [Double] = []
        for i in 0...nu { for j in 0...nv {
            let (z, a) = fn(Double(i) / Double(nu), Double(j) / Double(nv)), r = rad(z) + off
            v.append(contentsOf: [r * sin(a), r * cos(a), z]); if let f = uvf { uv.append(contentsOf: f(z, a)) }
        } }
        for i in 0..<nu { for j in 0..<nv { let p = i * (nv + 1) + j, q = p + nv + 1; ix.append(contentsOf: [p, q, p + 1, q, q + 1, p + 1]) } }
        let g = BufferGeometry(); g.setAttribute("position", Float32BufferAttribute(v, 3)); g.setIndex(ix); if uvf != nil { g.setAttribute("uv", Float32BufferAttribute(uv, 2)) }
        g.computeVertexNormals(); let mm = mesh(g, m); fusG.add(mm); return mm
    }
    func cabin(_ k: Int) -> MeshStandardMaterial {
        let c = Canvas2D(256, 256); let g = c.getContext("2d")
        func rr(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) { g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath() }
        g.fillStyle = "#1d2024"; g.fillRect(0, 0, 256, 256)
        g.save(); rr(14, 14, 228, 228, 84); g.clip()
        let sky = g.createLinearGradient(0, 0, 0, 256); sky.addColorStop(0, "#3c5f8a"); sky.addColorStop(0.55, "#86a8c8"); sky.addColorStop(1, "#c7d6e2"); g.fillStyle = sky; g.fillRect(0, 0, 256, 256)
        g.fillStyle = "rgba(255,255,255,.22)"; for q in [[60.0, 150, 70, 16], [150, 120, 60, 12], [110, 185, 90, 14]] { g.beginPath(); g.ellipse(q[0], q[1], q[2], q[3], 0, 0, 7); g.fill() }
        g.fillStyle = "rgba(14,24,36,.34)"; g.fillRect(0, 0, 256, 256)
        if k != 0 {
            let sh: Double = k == 1 ? 96 : 206, gr = g.createLinearGradient(0, 0, 0, sh); gr.addColorStop(0, "#ece6d6"); gr.addColorStop(1, "#cfc7b3"); g.fillStyle = gr; g.fillRect(0, 0, 256, sh)
            g.strokeStyle = "rgba(90,80,60,.28)"; g.lineWidth = 2; var y = 10.0; while y < sh { g.beginPath(); g.moveTo(0, y); g.lineTo(256, y); g.stroke(); y += 9 }
            g.fillStyle = "#b9b09a"; g.fillRect(0, sh - 6, 256, 6); g.fillStyle = "#8f8672"; rr(104, sh - 15, 48, 12, 5); g.fill()
            let sd = g.createLinearGradient(0, sh, 0, sh + 26); sd.addColorStop(0, "rgba(0,0,0,.35)"); sd.addColorStop(1, "rgba(0,0,0,0)"); g.fillStyle = sd; g.fillRect(0, sh, 256, 26)
        }
        let vg = g.createRadialGradient(128, 128, 70, 128, 128, 150); vg.addColorStop(0, "rgba(0,0,0,0)"); vg.addColorStop(1, "rgba(0,0,0,.55)"); g.fillStyle = vg; g.fillRect(0, 0, 256, 256)
        let rf = g.createLinearGradient(30, 0, 226, 256); rf.addColorStop(0.18, "rgba(255,255,255,0)"); rf.addColorStop(0.3, "rgba(255,255,255,.2)"); rf.addColorStop(0.42, "rgba(255,255,255,0)"); rf.addColorStop(0.58, "rgba(255,255,255,.08)"); rf.addColorStop(0.66, "rgba(255,255,255,0)"); g.fillStyle = rf; g.fillRect(0, 0, 256, 256)
        do { let s2 = g.createLinearGradient(0, 0, 0, 74); s2.addColorStop(0, "rgba(0,0,0,.55)"); s2.addColorStop(1, "rgba(0,0,0,0)"); g.fillStyle = s2; g.fillRect(0, 0, 256, 74); let s3 = g.createLinearGradient(0, 0, 54, 0); s3.addColorStop(0, "rgba(0,0,0,.3)"); s3.addColorStop(1, "rgba(0,0,0,0)"); g.fillStyle = s3; g.fillRect(0, 0, 54, 256) }
        g.restore()
        g.strokeStyle = "#0c0e10"; g.lineWidth = 12; rr(14, 14, 228, 228, 84); g.stroke(); g.strokeStyle = "rgba(150,158,166,.55)"; g.lineWidth = 2; rr(21, 21, 214, 214, 78); g.stroke()
        let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = 4
        let wmat = MeshStandardMaterial(["name": "win", "map": t, "emissiveMap": t, "emissive": 0x333333, "roughness": 0.08, "metalness": 0.15, "side": DoubleSide])
        wmat.onBeforeCompile = { sh in WINSH(sh) }; return wmat
    }
    func paint(_ c: Int) -> MeshPhysicalMaterial { return MeshPhysicalMaterial(["color": c, "metalness": 0.3, "roughness": 0.3, "clearcoat": 1, "clearcoatRoughness": 0.08, "side": DoubleSide]) }

    func materials() {
        // 두랄루민: 은회색, 반광, 패널 얼룩·이음선·리벳
        sk = Canvas2D(256, 256); let k = sk.getContext("2d")
        for a in 0..<4 { for b in 0..<4 {
            let v = Int(rnd(215, 245)); k.fillStyle = "rgb(" + String(v) + "," + String(v + 1) + "," + String(v + 3) + ")"; k.fillRect(Double(a * 64), Double(b * 64), 64, 64)
            k.strokeStyle = "#8b9095"; k.lineWidth = 1; k.strokeRect(Double(a * 64) + 0.5, Double(b * 64) + 0.5, 64, 64); k.fillStyle = "#9a9fa4"
            var q = 4.0; while q < 64 { k.fillRect(Double(a * 64) + q, Double(b * 64) + 3, 2, 2); k.fillRect(Double(a * 64) + 3, Double(b * 64) + q, 2, 2); q += 8 }
        } }
        for n in 0..<700 { k.fillStyle = n % 2 != 0 ? "rgba(255,255,255,.12)" : "rgba(70,75,80,.08)"; let x = rnd(0, 256), y = rnd(0, 256), w = rnd(8, 40); k.fillRect(x, y, w, 1) }
        W = skin(5); Wf = skin(0.55)
        B = MeshPhysicalMaterial(["color": 0x0b4f7d, "metalness": 0.85, "roughness": 0.24, "clearcoat": 1, "clearcoatRoughness": 0.06])
        Ac = MeshStandardMaterial(["color": 0xf97316, "metalness": 0.28, "roughness": 0.36])
        D = MeshStandardMaterial(["color": 0x111827, "metalness": 0.62, "roughness": 0.3])
        Mt = MeshStandardMaterial(["color": 0xb8bfc7, "metalness": 1, "roughness": 0.22])
        Ch = MeshStandardMaterial(["color": 0x171717, "metalness": 0.12, "roughness": 0.76])
        glass = MeshPhysicalMaterial(["color": 0x173b54, "metalness": 0.22, "roughness": 0.09, "clearcoat": 1, "clearcoatRoughness": 0.04, "transparent": true, "opacity": 0.94])
        cabinGlass = MeshPhysicalMaterial(["color": 0x071d31, "metalness": 0.28, "roughness": 0.12, "clearcoat": 1])
    }

    func fuselage() {
        fusSet(fusG); let fus = fusG
        // 압력동체: 앞은 뾰족하고 중앙은 넓으며 꼬리로 갈수록 가늘어지는 여객기 동체
        PRT = fusPR(SP)
        var bd: [String: Any] = ["color": 0xf3f5f7, "metalness": 0.18, "roughness": 0.28, "clearcoat": 1, "clearcoatRoughness": 0.05]
        let fi = Int(SP.fm); if fi >= 0 && fi < FMAT.count { bd = merge(bd, FMAT[fi]) }
        if let fc = SP.fc { bd["color"] = fc }
        let body = lathe(PRT.map { [$0[1], $0[0]] }, holeCut(panelize(MeshPhysicalMaterial(bd)), "body")); fus.add(body)
        // APU 배기구: 꼬리 끝 절단면의 타원형 배기관 + 그을음 + 내부 터빈, 상부 후방 APU 흡입구 도어
        do {
            let ds = DoubleSide
            let tit = MeshStandardMaterial(["color": 0x4a4f55, "metalness": 0.9, "roughness": 0.4, "side": ds]), soot = MeshStandardMaterial(["color": 0x2a2622, "metalness": 0.2, "roughness": 0.9, "side": ds])
            let dark = MeshBasicMaterial(["color": 0x050506, "side": ds]), hot = MeshStandardMaterial(["color": 0x6a5a48, "metalness": 0.6, "roughness": 0.5, "side": ds])
            let pipe = mesh(CylinderGeometry(0.16, 0.2, 0.46, 32, 1, true).rotateX(Double.pi / 2), tit, 0, 0.02, 10.66); fus.add(pipe)
            fus.add(mesh(TorusGeometry(0.18, 0.022, 8, 32), hot, 0, 0.02, 10.89))
            fus.add(mesh(CylinderGeometry(0.205, 0.205, 0.2, 32, 1, true).rotateX(Double.pi / 2), soot, 0, 0.02, 10.5))
            fus.add(mesh(CircleGeometry(0.17, 32), dark, 0, 0.02, 10.56))
            fus.add(mesh(ConeGeometry(0.07, 0.16, 16).rotateX(Double.pi / 2), tit, 0, 0.02, 10.64))
            for i in 0..<8 { let b = mesh(BoxGeometry(0.02, 0.09, 0.01), tit, 0, 0, 0); let di = Double(i); b.position.set(sin(di * 0.785) * 0.1, 0.02 + cos(di * 0.785) * 0.1, 10.7); b.rotation.z = -di * 0.785; fus.add(b) }
            let fr = mesh(SphereGeometry(1, 24, 10), tit, 0, 1.03, 8.75); fr.scale.set(0.2, 0.03, 0.46); fr.rotation.x = 0.18; fus.add(fr)
            let dr = mesh(SphereGeometry(1, 24, 10), dark, 0, 1.045, 8.75); dr.scale.set(0.15, 0.02, 0.38); dr.rotation.x = 0.18; fus.add(dr)
            for i in -3...3 { let sl = mesh(BoxGeometry(0.2, 0.008, 0.014), tit, 0, 1.062 - abs(Double(i)) * 0.001, 8.75 + Double(i) * 0.1); sl.rotation.x = 0.18; fus.add(sl) }
        }
        // 동체 반경 테이블/함수 (창문·도장·기어 도어에서 공용)
        if acOn == 0 { ACPR = [0, 5, 6, 7, 8, 9, 10, 11, 12].map { PRT[$0] } }
        // 창문: 동체 곡면을 따라 붙는 형태
        cabins = [cabin(0), cabin(1), cabin(2), cabin(1)]; wn = 0
        fus.userData["wopen"] = cabins[0].map; WOT.value = cabins[0].map
        glass.side = DoubleSide; cabinGlass.side = DoubleSide; glass.opacity = 1; cabinGlass.name = "win"
        let frame = MeshStandardMaterial(["color": 0x9aa1a8, "metalness": 0.8, "roughness": 0.4, "side": DoubleSide]), seal = MeshStandardMaterial(["color": 0x1b1e22, "roughness": 0.85, "side": DoubleSide])
        func quad(_ c: [[Double]], _ m: Material, _ off: Double, _ grow: Double) {
            let mz = (c[0][0] + c[2][0]) / 2, ma = (c[0][1] + c[2][1]) / 2, k = c.map { [mz + ($0[0] - mz) * grow, ma + ($0[1] - ma) * grow] }
            surfG({ u, v in
                let a = (k[0][0] * (1 - u) + k[1][0] * u) * (1 - v) + (k[3][0] * (1 - u) + k[2][0] * u) * v
                let b = (k[0][1] * (1 - u) + k[1][1] * u) * (1 - v) + (k[3][1] * (1 - u) + k[2][1] * u) * v
                return (a, b) }, 10, 10, m, off)
        }
        // 창 둘레 링: 안쪽(gA, 높이 oA) → 바깥(gB, 높이 oB) 로 이어지는 띠 (벽·베젤용)
        func ringG(_ c: [[Double]], _ m: Material, _ gA: Double, _ oA: Double, _ gB: Double, _ oB: Double) {
            let mz = (c[0][0] + c[2][0]) / 2, ma = (c[0][1] + c[2][1]) / 2
            func K(_ g: Double) -> [[Double]] { return c.map { [mz + ($0[0] - mz) * g, ma + ($0[1] - ma) * g] } }
            let KA = K(gA), KB = K(gB); var v: [Double] = [], ix: [Int] = []; let N = 8
            for e in 0..<4 {
                let b = v.count / 3
                for i in 0...N { for j in 0...1 {
                    let s = Double(i) / Double(N), Q = j != 0 ? KB : KA, o = j != 0 ? oB : oA
                    let p = [0, 1].map { n in Q[e][n] * (1 - s) + Q[(e + 1) % 4][n] * s }, r = rad(p[0]) + o
                    v.append(contentsOf: [r * sin(p[1]), r * cos(p[1]), p[0]])
                } }
                for i in 0..<N { let a = b + i * 2; ix.append(contentsOf: [a, a + 1, a + 2, a + 1, a + 3, a + 2]) }
            }
            let g = BufferGeometry(); g.setAttribute("position", Float32BufferAttribute(v, 3)); g.setIndex(ix); g.computeVertexNormals(); fus.add(mesh(g, m))
        }
        for sd in [-1.0, 1.0] {
            for c in [[[-9.12, 0.03], [-8.98, 0.5], [-8.3, 0.46], [-8.38, 0.03]], [[-8.94, 0.55], [-8.6, 0.98], [-8.0, 0.9], [-8.27, 0.51]], [[-8.52, 1.03], [-8.2, 1.3], [-7.75, 1.2], [-7.94, 0.95]]] {
                // 조종석 창: 유리(.024)를 동체 쪽으로 들이고, 안쪽 벽(.024→.034) + 돌출 베젤(.034) 로 실제 오목한 리빌을 만든다
                let k = c.map { [$0[0], $0[1] * sd] }; quad(k, seal, 0.018, 1.12); quad(k, glass, 0.024, 1)
                ringG(k, seal, 1.0, 0.024, 1.025, 0.034); ringG(k, frame, 1.025, 0.034, 1.13, 0.034); ringG(k, frame, 1.13, 0.034, 1.15, 0.019)
            }
            // 객실 창: 둥근 사각형
            var z = -6.0
            while z <= 6.6 {
                let a = acos(cl(0.43 / rad(z), -1, 1))
                let cm1 = cabins[((wn * 7) % 11) % 4]; wn += 1
                @discardableResult func oval(_ m: Material, _ off: Double, _ g: Double, _ uvf: ((Double, Double) -> [Double])? = nil, _ g0: Double = 0) -> Mesh {
                    return surfG({ u, v in
                        let q = g * (g0 + (1 - g0) * u), t = v * 6.2832, c = cos(t), n = sin(t)
                        return (z + jsSign(c) * pow(abs(c), 0.6) * 0.11 * q, sd * (a + jsSign(n) * pow(abs(n), 0.6) * 0.12 * q)) }, 2, 20, m, off, uvf)
                }
                oval(seal, 0.010, 1.44); oval(frame, 0.016, 1.3)
                do {
                    let wm = oval(cm1, 0.022, 1, { zz, aa in [(zz - z) / 0.22 + 0.5, (a - abs(aa)) / 0.24 + 0.5] }), n = wm.geometry.attributes["position"]!.count
                    wm.geometry.setAttribute("aWl", BufferAttribute([Float](repeating: Float(rnd(0, 1)), count: n), 1))
                    wm.geometry.setAttribute("aWz", BufferAttribute([Float](repeating: Float(cl((z + 6) / 12.6, 0, 1)), count: n), 1))
                }
                // 오목한 리빌: 유리(.022) < 안쪽 실링 턱(.027) < 돌출 베젤(.036) 의 3단 계단
                oval(seal, 0.027, 1.07, nil, 0.94); oval(frame, 0.036, 1.34, nil, 0.8)
                z += WPT
            }
        }
        // 도색: 하부 남색, 주황·흰색 띠, 레이돔, 출입문 윤곽
        let navy = holeCut(paint(LV.a), "navy"), orange = paint(LV.o), white = paint(0xf4f6f8), radome = paint(0x7d858d)
        func sweep(_ u: Double) -> Double { return pow(cl((u - 0.68) / 0.32, 0, 1), 2) * 1.05 } // 꼬리 쪽에서 띠가 위로 올라감
        func band(_ a0: Double, _ a1: Double, _ m: Material, _ sd: Double) { surfG({ u, v in (-9.4 + 19.4 * u, sd * (a0 + (a1 - a0) * v - sweep(u))) }, 90, 3, m, 0.008) }
        for sd in [-1.0, 1.0] {
            band(1.58, 1.61, navy, sd); band(1.66, 1.76, orange, sd); band(1.76, 1.82, white, sd); band(1.82, 1.98, navy, sd)
            for z in [-6.7, 7.0] {
                let a = acos(cl(0.2 / rad(z), -1, 1))
                func line(_ z0: Double, _ z1: Double, _ a0: Double, _ a1: Double) { surfG({ u, v in (z0 + (z1 - z0) * u, sd * (a0 + (a1 - a0) * v)) }, 4, 8, radome, 0.014) }
                for dz in [-0.24, 0.22] { line(z + dz, z + dz + 0.025, a - 0.48, a + 0.34) }
                for da in [-0.48, 0.325] { line(z - 0.24, z + 0.245, a + da, a + da + 0.015) }
            }
        }
        surfG({ u, v in (-9.4 + 19.4 * u, 1.98 - sweep(u) + (2 * Double.pi - 3.96 + 2 * sweep(u)) * v) }, 90, 36, navy, 0.008)
        surfG({ u, v in (-10.6 + 1.15 * u, v * 2 * Double.pi) }, 8, 40, radome, 0.01)

        // 글자: 곡면에 밀착
        func label(_ text: String, _ col: String, _ z0: Double, _ z1: Double, _ a0: Double, _ a1: Double, _ w: Double) {
            let c = Canvas2D(Int(w), 96); let g = c.getContext("2d"); g.fillStyle = col; g.font = "italic bold 74px Arial,sans-serif"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText(text, w / 2, 50, w - 12)
            let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA)
            let m = MeshStandardMaterial(["map": t, "transparent": true, "depthWrite": false, "roughness": 0.3, "side": DoubleSide])
            for sd in [-1.0, 1.0] {
                surfG({ u, v in (z0 + (z1 - z0) * u, sd * (a0 + (a1 - a0) * v)) }, 48, 8, m, 0.02, { z, a in [sd > 0 ? (z1 - z) / (z1 - z0) : (z - z0) / (z1 - z0), (a1 - abs(a)) / (a1 - a0)] })
            }
        }
        label(LV.n, LV.s, -5.9, 2.1, 0.66, 1.1, 1024); label(LV.r, LV.s, 4.4, 6.5, 0.82, 1.06, 384)
        label(String(TY.n.split(separator: " ", omittingEmptySubsequences: false).first ?? ""), "#5b636b", -8.35, -7.45, 0.98, 1.2, 340)
        do {
            var hex = String(LV.o, radix: 16); while hex.count < 6 { hex = "0" + hex }
            let emM = MeshStandardMaterial(["map": emblemTex(LV.n, LV.s, "#" + hex), "transparent": true, "depthWrite": false, "roughness": 0.3, "polygonOffset": true, "polygonOffsetFactor": -3, "polygonOffsetUnits": -3])
            for sd in [-1.0, 1.0] { fus.add(wrapG({ [unowned self] z in self.rad(z) + 0.021 }, -6.55, -6.0, 0.62, 1.08, sd, emM)) }
        }
        do {
            func sq(_ t: Double, _ p: Double) -> Double { return jsSign(t) * pow(abs(t), p) }
            func rr(_ zc: Double, _ ac: Double, _ hw: Double, _ hh: Double, _ m: Material, _ off: Double) {
                surfG({ u, v in let t = v * 6.2832; return (zc + sq(cos(t), 0.45) * hw * u, -(ac + sq(sin(t), 0.45) * hh * u)) }, 2, 28, m, off)
            }
            rr(-6.95, 1.5708, 0.36, 0.56, paint(0x4b535a), 0.014); rr(-6.95, 1.5708, 0.31, 0.51, paint(0xe4e8ec), 0.022); rr(-6.93, 1.2, 0.1, 0.15, glass, 0.03)
        }
        for (y, z) in [(1.62, -3.2), (1.62, 1.6)] { fus.add(mesh(BoxGeometry(0.05, 0.34, 0.42), white, 0, y, z)) }
        for by in [[1.55, -0.6], [-1.55, 0.8]] {
            let bc = mesh(SphereGeometry(0.09, 10, 8), MeshBasicMaterial(["color": 0xff2a1a]), 0, by[0], by[1]); bc.add(GL(0xff2a1a, 1.4)); fus.add(bc); LTS!.bcn.append(bc)
            do { let pl = PointLight(0xff2a1a, 0, 14, 2); pl.position.set(0, by[0], by[1]); fus.add(pl); LTS!.pl.append(PtLight("bcn", pl, 260)) }
        }
        // 외형 디테일: 세로 이음매, 피토/정압구, 안테나, 와이퍼, 벨리 페어링
        do {
            let sm = holeCut(MeshStandardMaterial(["color": 0x7d848b, "metalness": 0.5, "roughness": 0.5, "polygonOffset": true, "polygonOffsetFactor": -3, "polygonOffsetUnits": -3]), "sm")
            let dk = MeshStandardMaterial(["color": 0x14171a, "roughness": 0.7]), sv = MeshStandardMaterial(["color": 0xc9ced3, "metalness": 0.9, "roughness": 0.25])
            func rd(_ A: V3, _ Bv: V3, _ r: Double, _ m: Material) -> Mesh {
                let d = Bv.clone().sub(A), l = d.length(), o = mesh(CylinderGeometry(r, r, l, 8), m)
                o.position.copy(A).addScaledVector(d, 0.5); o.quaternion.setFromUnitVectors(V3(0, 1, 0), d.normalize()); return o
            }
            for sd in [-1.0, 1.0] {
                for a in [0.5, 2.1, 2.6] { surfG({ u, v in (-6.2 + 13.4 * u, sd * (a + 0.005 * v)) }, 60, 1, sm, 0.0105) }
                func PP(_ z: Double, _ a: Double, _ o: Double) -> V3 { return V3(sd * (rad(z) + o) * sin(a), (rad(z) + o) * cos(a), z) }
                for a in [1.72, 2.0] {
                    let p = PP(-8.55, a, 0.02), t = mesh(CylinderGeometry(0.016, 0.022, 0.34, 8).rotateX(Double.pi / 2), sv, p.x, p.y, p.z - 0.17)
                    fus.add(t, mesh(BoxGeometry(0.04, 0.04, 0.1), sv, p.x, p.y, p.z))
                }
                for (z, a) in [(-8.0, 1.75), (-7.6, 1.9), (3.4, 1.45)] { let p = PP(z, a, 0.0), s = mesh(SphereGeometry(1, 8, 6), dk, p.x, p.y, p.z); s.scale.setScalar(0.035); fus.add(s) }
                do {
                    let A = PP(-8.36, 0.46, 0.05), Bv = PP(-8.44, 0.04, 0.05), wg = Group(), ra = rd(A, Bv, 0.008, sv), rb = rd(PP(-8.41, 0.45, 0.055), PP(-8.49, 0.06, 0.055), 0.014, dk)
                    let dz = (rad(-8.3) - rad(-8.5)) / 0.2, nm = V3(sd * sin(0.25), cos(0.25), -dz).normalize()
                    wg.position.copy(A); ra.position.sub(A); rb.position.sub(A); wg.add(ra, rb)
                    wg.userData = ["ax": nm, "sg": V3().crossVectors(nm, Bv.clone().sub(A)).z < 0 ? 1.0 : -1.0]; fus.add(wg)
                    var wip = (fus.userData["wip"] as? [Object3D]) ?? []; wip.append(wg); fus.userData["wip"] = wip
                }
            }
            for z in [-4.4, 3.6] { let b = mesh(BoxGeometry(0.025, 0.3, 0.14), white, 0, rad(z) + 0.12, z); b.rotation.x = -0.35; fus.add(b) }
            for z in [-5.6, 2.6] { let b = mesh(BoxGeometry(0.025, 0.26, 0.12), white, 0, -rad(z) - 0.1, z); b.rotation.x = 0.3; fus.add(b) }
            let dm = mesh(SphereGeometry(1, 20, 10), white, 0, rad(3.0) + 0.02, 3.0); dm.scale.set(0.3, 0.13, 0.5); fus.add(dm)
            for sd in [-1.0, 1.0] { let bf = mesh(SphereGeometry(1, 28, 14), white, sd * 1.58, -0.72, 0.6); bf.scale.set(0.26, 0.34, 2.2); fus.add(bf) }
        }
        // 동체 패널 이음선과 꼬리 안테나
        let panelMat = MeshStandardMaterial(["color": 0xcbd5e1, "metalness": 0.72, "roughness": 0.38])
        var z = -5.4
        while z <= 7.4 {
            let inW = WELLS.contains { abs(z - $0[0]) < $0[1] + 0.05 }
            let ring = mesh(inW ? TorusGeometry(1.475, 0.012, 5, 48, Double.pi * 2 - 2.3) : TorusGeometry(1.475, 0.012, 5, 48), panelMat, 0, 0, z)
            if inW { ring.rotation.z = -Double.pi / 2 + 1.15 }
            ring.scale.y = 0.96; fus.add(ring); z += 2.2
        }
        fus.add(mesh(CylinderGeometry(0.035, 0.055, 0.42, 8), D, 0, 1.49, 5.6))
        if SP.fd != 1 { fus.scale.set(SP.fd, SP.fd, 1) }
        mdl.add(fus)
    }
}
func fusSet(_ g: Group) { fus = g }

extension ACBuild {
    func wings() {
        let LV = self.LV, SP = self.SP
        wingG = []; engO = []; surf = []
        for side in [-1.0, 1.0] {
            let w = Group(); w.position.set(0, -0.25 + SP.wy - 0.33 * (SP.fd - 1), 0.1 + SP.wz); w.scale.x = side; w.rotation.z = side * 0.08
            // 에어포일 단면 날개: [x, 앞전 z, 뒷전 z, 최대두께]
            var WS: [[Double]] = [[0, -1.45, 2.5, 0.5], [2.4, -0.67, 2.55, 0.32], [8.8, 1.42, 2.45, 0.09]]
            if SP.wtp != 1 || SP.wth != 1 { for i in 0..<WS.count { let f = 1 + (SP.wtp - 1) * WS[i][0] / 8.8; WS[i][1] = WS[i][2] - (WS[i][2] - WS[i][1]) * f; WS[i][3] *= SP.wth } }
            func at_(_ x: Double) -> [Double] { let k = x < 2.4 ? 0 : 1, a = WS[k], b = WS[k + 1], t = (x - a[0]) / (b[0] - a[0]); return [1, 2, 3].map { n in a[n] + (b[n] - a[n]) * t } }
            func pt(_ x: Double, _ c: Double, _ up: Bool, _ off: Double = 0) -> [Double] {
                let r = at_(x), le = r[0], te = r[1], th = r[2], y = 5 * th * (0.2969 * c.squareRoot() - 0.126 * c - 0.3516 * c * c + 0.2843 * c * c * c - 0.1036 * c * c * c * c)
                return [x, -0.08 + (up ? y + off : -y * 0.7 - off), le + (te - le) * c]
            }
            func loft(_ x0: Double, _ x1: Double, _ c0: Double, _ c1: Double, _ m: Material, off: Double? = nil, top: Bool = false) -> Mesh {
                let xs: [Double] = [x0] + (x0 < 2.4 && x1 > 2.4 ? [2.4] : []) + [x1], N = 14, R2 = 2 * N + 2
                var v: [Double] = [], uv: [Double] = [], ix: [Int] = []
                for x in xs { for n in 0..<R2 {
                    let up = n <= N, k: Double = up ? Double(n) / Double(N) : Double(R2 - 1 - n) / Double(N), c = c0 + (c1 - c0) * (c0 != 0 ? k : k * k)
                    var p = pt(x, c, up, off ?? 0)
                    if top && !up { p[1] = pt(x, c, true, off ?? 0)[1] - 0.012 }
                    v.append(contentsOf: p); uv.append(contentsOf: [p[0], p[2]])
                } }
                for i in 0..<(xs.count - 1) { for n in 0..<R2 { let a = i * R2 + n, b = i * R2 + (n + 1) % R2; ix.append(contentsOf: [a, b, a + R2, b, b + R2, a + R2]) } }
                for i in [0, xs.count - 1] { for n in 0..<N { let b = i * R2; ix.append(contentsOf: [b + n, b + n + 1, b + R2 - 1 - n, b + n + 1, b + R2 - 2 - n, b + R2 - 1 - n]) } }
                let g = BufferGeometry(); g.setAttribute("position", Float32BufferAttribute(v, 3)); g.setAttribute("uv", Float32BufferAttribute(uv, 2)); g.setIndex(ix)
                let flat = g.toNonIndexed(); flat.computeVertexNormals(); m.side = DoubleSide; return mesh(flat, m)
            }
            func paintW(_ c: Int, _ mt: Double, _ r: Double) -> MeshStandardMaterial { return MeshStandardMaterial(["color": c, "metalness": mt, "roughness": r]) }
            let grey = paintW(0xaeb6bd, 0.55, 0.38), lead = paintW(0xe6eaee, 1, 0.18), line = paintW(0x30363c, 0.3, 0.6), tipC = paintW(LV.a, 0.35, 0.3), org = paintW(LV.o, 0.35, 0.3)
            // 조종면: 경첩선(후퇴각)을 축으로 회전
            func ctlS(_ o: Object3D, _ x0: Double, _ x1: Double, _ c: Double, _ kind: String) {
                let pa = pt(x0, c, true), pb = pt(x1, c, true), a = V3(pa[0], pa[1], pa[2]), b = V3(pb[0], pb[1], pb[2]); a.y = -0.08; b.y = -0.08
                let h = Group(); h.position.copy(a); o.position.sub(a); h.add(o); w.add(h); surf.append(SurfRec(h, kind, side, b.sub(a).normalize(), a.clone()))
            }
            w.add(loft(0, 8.8, 0, 0.72, W), loft(0.35, 8.7, 0.15, 0.6, grey, off: 0.004, top: true), loft(0.1, 8.8, 0, 0.07, lead, off: 0.006))
            for (a, b) in [(0.0, 0.9), (5.9, 6.0), (8.3, 8.8)] { w.add(loft(a, b, 0.72, 1, W)) }
            for (a, b) in [(0.92, 2.38), (2.42, 5.88)] { ctlS(loft(a, b, 0.727, 1, grey), a, b, 0.72, "flap") }
            ctlS(loft(6.02, 8.28, 0.727, 1, tipC), 6.02, 8.28, 0.72, "ail")
            for (a, b) in [(2.5, 3.55), (3.6, 4.65), (4.7, 5.75)] { ctlS(loft(a, b, 0.56, 0.71, lead, off: 0.012, top: true), a, b, 0.56, "spoil") }
            // 비상구 보행선, 플랩 트랙 페어링
            for c in [0.2, 0.55] { w.add(loft(0.9, 2.9, c, c + 0.012, line, off: 0.009, top: true)) }
            let steelW = paintW(0x8d949a, 0.9, 0.32)
            // 플랩 트랙 페어링: 물방울형 + 고정 브래킷 + 상단 힌지 라인 + 후단 슬릿
            do {
                let fg = LatheGeometry([[0.001, -0.35], [0.04, -0.28], [0.08, -0.1], [0.1, 0.15], [0.1, 0.5], [0.08, 0.85], [0.045, 1.15], [0.012, 1.38], [0.001, 1.42]].map { Vector2($0[0], $0[1]) }, 20); fg.rotateX(Double.pi / 2)
                for x in [1.7, 3.4, 5.1] {
                    let p = pt(x, 0.78, false), q = mesh(fg, grey, x, p[1] - 0.075, p[2] - 0.12); q.scale.set(1, 1.15, 0.85); w.add(q)
                    w.add(mesh(BoxGeometry(0.035, 0.14, 0.34), steelW, x, p[1] + 0.01, p[2] - 0.1), mesh(BoxGeometry(0.012, 0.012, 0.9), line, x, p[1] + 0.043, p[2] + 0.35), mesh(BoxGeometry(0.02, 0.02, 0.1), line, x, p[1] - 0.075, p[2] + 0.98))
                }
            }
            // 슬랫 틈새: 슬랫 사이 세로 틈(윗면·아랫면 감싸기) + 슬랫 뒷전 슬롯 라인
            for x in [1.0, 2.25, 3.5, 5.2, 6.4, 7.5] { w.add(loft(x, x + 0.028, 0, 0.125, line, off: 0.011)) }
            w.add(loft(1.0, 8.55, 0.112, 0.12, line, off: 0.011, top: true))
            // 날개 윗면 주유구 패널(캡+나사), 연료 배출 노즐, 서지탱크 NACA 벤트
            do {
                let pM = paintW(0xdfe3e7, 0.55, 0.34), cap = paintW(0xd13a2a, 0.4, 0.4)
                w.add(loft(6.96, 7.64, 0.235, 0.435, line, off: 0.011, top: true), loft(7.0, 7.6, 0.25, 0.42, pM, off: 0.0145, top: true))
                let c1 = pt(7.3, 0.335, true, 0.021); w.add(mesh(CylinderGeometry(0.062, 0.062, 0.01, 24), cap, c1[0], c1[1], c1[2]), mesh(CylinderGeometry(0.075, 0.075, 0.008, 24), line, c1[0], c1[1] - 0.002, c1[2]))
                for (dx, dz) in [(-0.28, -0.07), (0.28, -0.07), (-0.28, 0.07), (0.28, 0.07)] { let sp = pt(7.3 + dx, 0.335 + dz * 0.4, true, 0.0185); w.add(mesh(CylinderGeometry(0.01, 0.01, 0.006, 8), steelW, sp[0], sp[1], sp[2])) }
                let fd = pt(8.15, 0.98, false); w.add(mesh(CylinderGeometry(0.012, 0.018, 0.3, 10).rotateX(Double.pi / 2), steelW, fd[0], fd[1] - 0.03, fd[2] + 0.1), mesh(BoxGeometry(0.028, 0.06, 0.16), steelW, fd[0], fd[1] - 0.01, fd[2] - 0.02))
                let nv = pt(8.3, 0.45, false); w.add(mesh(BoxGeometry(0.2, 0.012, 0.12), line, nv[0], nv[1] - 0.006, nv[2]))
            }
            do {
                let fp = pt(3.15, 0.5, false); w.userData["fp"] = V3(fp[0], fp[1] - 0.01, fp[2])
                w.add(mesh(CylinderGeometry(0.055, 0.055, 0.03, 14), steelW, fp[0], fp[1] - 0.012, fp[2]), mesh(CylinderGeometry(0.08, 0.08, 0.012, 16), paintW(0xfbbf24, 0.3, 0.5), fp[0], fp[1] - 0.004, fp[2]))
            }
            // 기체 번호: 좌측 날개 아랫면
            if side < 0 {
                let rgt = mesh(PlaneGeometry(2.1, 0.62).rotateX(Double.pi / 2), MeshStandardMaterial(["map": textTex(LV.r, "#1a1d21", 512, 150, 110), "transparent": true, "depthWrite": false, "roughness": 0.5, "side": DoubleSide, "polygonOffset": true, "polygonOffsetFactor": -2, "polygonOffsetUnits": -2])), q = pt(6.45, 0.42, false)
                rgt.position.set(6.45, q[1] - 0.014, q[2]); rgt.scale.x = side; w.add(rgt)
            }
            func wl(_ pts: [[Double]], _ th: Double, _ m: Material) {
                let sh = Shape(); sh.moveTo(pts[0][0], pts[0][1]); for q in pts.dropFirst() { sh.lineTo(q[0], q[1]) }; sh.closePath()
                var eo = ExtrudeOptions(); eo.depth = th; eo.bevelEnabled = true; eo.bevelSize = 0.025; eo.bevelThickness = 0.02; eo.bevelSegments = 2
                let g = ExtrudeGeometry(sh, eo); g.rotateY(-Double.pi / 2); let o = mesh(g, m, 8.8 + th / 2, -0.08, 0); w.add(o)
            }
            if SP.wl != 0 {
                let hh = SP.wlh; func H2(_ p: [[Double]]) -> [[Double]] { return p.map { [$0[0], $0[1] * hh] } }
                wl(H2([[1.45, 0], [2.35, 1.35], [2.75, 1.35], [2.45, 0]]), 0.07, tipC); wl(H2([[1.9, 0.35], [2.45, 1.17], [2.65, 1.17], [2.2, 0.35]]), 0.1, org)
            }
            do {
                let wk = MeshStandardMaterial(["color": 0x2a2d30, "roughness": 0.6])
                for x in [6.4, 6.9, 7.4, 7.9] { let p = pt(x, 1, true); w.add(mesh(CylinderGeometry(0.005, 0.01, 0.28, 5).rotateX(Double.pi / 2), wk, p[0], -0.08, p[2] + 0.14)) }
            }
            let st1 = mesh(SphereGeometry(0.08, 8, 8), MeshBasicMaterial(["color": 0xffffff]), 8.85, -0.06, 2.46); st1.add(GL(0xffffff, 1.1)); w.add(st1); LTS!.stb.append(st1)
            do { let nc = side < 0 ? 0xff3030 : 0x22dd88; let nl = mesh(SphereGeometry(0.1, 12, 10), MeshBasicMaterial(["color": nc]), 8.86, -0.06, 1.5); nl.add(GL(nc, 0.9)); w.add(nl); LTS!.nav.append(nl) }
            do { let pl = PointLight(side < 0 ? 0xff3030 : 0x22dd88, 0, 22, 2); pl.position.set(8.86, -0.06, 1.5); w.add(pl); LTS!.pl.append(PtLight("nav", pl, 70)) }
            do { let pl = PointLight(0xffffff, 0, 20, 2); pl.position.set(8.85, -0.06, 2.46); w.add(pl); LTS!.pl.append(PtLight("stb", pl, 420)) }
            mdl.add(w); wingG.append(w); wingBend(w)
            if SP.ws != 1 || SP.wc != 1 || SP.wsw != 0 || SP.wd != 0 {
                let wi = Group(), z0 = 0.5, A = Matrix4().set(SP.ws, 0, 0, 0, SP.wd * SP.ws, 1, 0, 0, SP.wsw * SP.ws, 0, SP.wc, z0 * (1 - SP.wc), 0, 0, 0, 1)
                for c in w.children { wi.add(c) }
                wi.matrixAutoUpdate = false; wi.matrix.copy(A); w.add(wi); if let fp = w.userData["fp"] as? V3 { fp.applyMatrix4(A) }
            }
        }
    }
}

extension ACBuild {
    // ===== 엔진: 배치(ENGS)대로 종류별로 만든다 =====
    func engines() {
        let LV = self.LV, TY = self.TY, SP = self.SP
        ENGS = engLayout(TY)
        func mkFan(_ es: EngSpec) {
            // 터보팬 엔진 나셀: 둥근 흡입구, 팬 블레이드, 배기 노즐
            let e = Group(); e.position.set(es.x, es.y, es.z); e.scale.setScalar(es.sc)
            func npaint(_ c: Int, _ o: [String: Any] = [:]) -> MeshPhysicalMaterial { return MeshPhysicalMaterial(merge(["color": c, "metalness": 0.3, "roughness": 0.3, "clearcoat": 1, "clearcoatRoughness": 0.08, "side": DoubleSide], o)) }
            let nWh = npaint(0xf4f6f8), nNv = npaint(LV.a), nOr = npaint(LV.o), nGy = npaint(0x2b3138, ["metalness": 0.7, "roughness": 0.35])
            let SK = sootTex(), sootM = nGy.clone() as! MeshPhysicalMaterial; sootM.map = SK.alb; sootM.color.setHex(0xffffff); sootM.roughness = 0.62; sootM.metalness = 0.45
            let decalM = MeshStandardMaterial(["color": 0x0b0b0c, "roughness": 0.92, "metalness": 0, "transparent": true, "opacity": 0.85, "alphaMap": SK.am, "depthWrite": false, "side": DoubleSide, "polygonOffset": true, "polygonOffsetFactor": -2, "polygonOffsetUnits": -2])
            let lipM = npaint(LV.a, ["metalness": 0.55, "roughness": 0.16])
            lipM.onBeforeCompile = { sh in
                sh.fragmentShader = sh.fragmentShader.replacingOccurrences(of: "#include <emissivemap_fragment>", with: "#include <emissivemap_fragment>\n{float fr=pow(1.-abs(dot(normalize(normal),normalize(vViewPosition))),3.);totalEmissiveRadiance+=float3(.82,.9,1.)*fr*.34;}")
            }
            let chromeM = MeshStandardMaterial(["color": 0xf2f5f8, "metalness": 1, "roughness": 0.07, "envMapIntensity": 1.7])
            let fanM = Mt.clone() as! MeshStandardMaterial; fanM.side = DoubleSide; fanM.transparent = true; fanM.metalness = 0.92; fanM.roughness = 0.26
            let nac = lathe([[0.67, -1.72], [0.76, -1.35], [0.77, -0.4], [0.71, 0.6], [0.56, 1.4]], nWh); e.add(nac); e.add(lathe([[0.75, 0.2], [0.714, 0.6], [0.564, 1.4]], decalM))
            do {
                let nm = MeshStandardMaterial(["map": textTex(String(TY.n.split(separator: " ", omittingEmptySubsequences: false).first ?? ""), "#5b636b", 512, 230, 120), "transparent": true, "depthWrite": false, "roughness": 0.4, "polygonOffset": true, "polygonOffsetFactor": -3, "polygonOffsetUnits": -3])
                for sd in [-1.0, 1.0] { e.add(wrapG({ z in 0.77 - 0.06 * Swift.max(0, z + 0.4) + 0.006 }, -0.62, -0.05, Double.pi / 2 - 0.17, Double.pi / 2 + 0.17, sd, nm)) }
            }
            e.add(lathe([[0.565, 1.38], [0.5, 1.7], [0.41, 2.0], [0.3, 2.2]], sootM)); e.add(chevRing(0.3, 2.2, 14, 0.24, 0.55, 0.045, sootM))
            e.add(mesh(CylinderGeometry(0.725, 0.725, 0.3, 48, 1, true).rotateX(Double.pi / 2), nNv, 0, 0, 0.35))
            e.add(mesh(TorusGeometry(0.67, 0.085, 24, 64), lipM, 0, 0, -1.72)); e.add(mesh(TorusGeometry(0.67, 0.013, 8, 96), chromeM, 0, 0, -1.803))
            for (z, len, c) in [(-1.05, 0.45, LV.a), (-0.76, 0.09, LV.o)] { e.add(mesh(CylinderGeometry(0.782, 0.782, len, 48, 1, true).rotateX(Double.pi / 2), MeshStandardMaterial(["color": c, "roughness": 0.3, "metalness": 0.35]), 0, 0, z)) }
            let duct = D.clone() as! MeshStandardMaterial; duct.side = DoubleSide
            e.add(mesh(CylinderGeometry(0.61, 0.61, 0.7, 40, 1, true).rotateX(Double.pi / 2), duct, 0, 0, -1.37))
            e.add(mesh(CircleGeometry(0.62, 40).rotateY(Double.pi), D, 0, 0, -1.1))
            let fan = Group(); fan.position.z = -1.45
            let bg = fanBladeGeo()
            for j in 0..<22 { let blade = mesh(bg, fanM); blade.rotation.z = Double(j) / 22 * Double.pi * 2; fan.add(blade) }
            fan.add(mesh(ConeGeometry(0.18, 0.42, 24).rotateX(-Double.pi / 2), nOr, 0, 0, -0.12)); e.add(fan)
            e.add(mesh(RingGeometry(0.38, 0.57, 40), D, 0, 0, 1.39))
            e.add(mesh(CylinderGeometry(0.28, 0.41, 0.65, 32, 1, true).rotateX(Double.pi / 2), nGy, 0, 0, 1.68))
            e.add(mesh(ConeGeometry(0.2, 0.7, 24).rotateX(Double.pi / 2), nGy, 0, 0, 2.05))
            if es.mount == "fuse" {
                let len = es.pl != nil && es.pl != 0 ? es.pl! : 1.3, sgn = jsSign(es.x), sg: Double = sgn != 0 ? -sgn : 1
                e.add(mesh(BoxGeometry(len, 0.3, 1.7), nWh, sg * (0.55 + len / 2), 0.02, 0.5))
            } else if es.mount == "tail" {
                let h = es.pl != nil && es.pl != 0 ? es.pl! : 1.2; e.add(mesh(BoxGeometry(0.16, h, 1.7), nWh, 0, -(0.5 + h / 2), 0.5))
            } else {
                e.add(mesh(BoxGeometry(0.14, 0.55, 1.9), nWh, 0, 0.94, 0.55))
                e.add(mesh(BoxGeometry(0.15, 0.08, 1.9), nNv, 0, 0.68, 0.55))
            }
            let fm: Group = {
                let gx = Canvas2D(4, 64); let gg = gx.getContext("2d"), gr = gg.createLinearGradient(0, 0, 0, 64)
                gr.addColorStop(0, "#000"); gr.addColorStop(0.4, "#555"); gr.addColorStop(1, "#fff"); gg.fillStyle = gr; gg.fillRect(0, 0, 4, 64)
                let at = CanvasTexture(gx), gp = Group(); gp.position.z = 2.3
                for (r, l, c, o) in [(0.3, 2.6, 0xff8a3a, 0.09), (0.21, 1.9, 0xffc27a, 0.12), (0.11, 1.1, 0xd8ecff, 0.16)] {
                    let m = Mesh(ConeGeometry(r, l, 18, 1, true).rotateX(Double.pi / 2), MeshBasicMaterial(["color": c, "transparent": true, "opacity": o, "alphaMap": at, "blending": AdditiveBlending, "depthWrite": false, "toneMapped": false, "side": DoubleSide]))
                    m.position.z = l / 2; gp.add(m)
                }
                return gp
            }()
            fm.visible = false; e.add(fm)
            let blur = Mesh(CircleGeometry(0.6, 48), MeshBasicMaterial(["map": SK.bl, "transparent": true, "opacity": 0, "depthWrite": false, "side": DoubleSide])); blur.position.z = -1.5; blur.visible = false; e.add(blur)
            mdl.add(e); engO.append(EngObj(g: e, fan: fan, fm: fanM, blur: blur, flame: fm, by: es.mount == "wing" ? e.position.y : nil, bx: abs(e.position.x), es: es, bank: es.bank))
        }
        // 터보프롭: 가늘고 긴 엔진실 + 4~6엽 프로펠러(회전 속도에 따라 블레이드가 원판으로 흐려짐)
        func mkProp(_ es: EngSpec) {
            let e = Group(); e.position.set(es.x, es.y, es.z); e.scale.setScalar(es.sc)
            func pm(_ c: Int, _ o: [String: Any] = [:]) -> MeshPhysicalMaterial { return MeshPhysicalMaterial(merge(["color": c, "metalness": 0.3, "roughness": 0.32, "clearcoat": 0.8, "clearcoatRoughness": 0.1, "side": DoubleSide], o)) }
            let wh = pm(0xf4f6f8), nv = pm(LV.a), or = pm(LV.o), gy = pm(0x2b3138, ["metalness": 0.7, "roughness": 0.35])
            e.add(lathe([[0.14, -2.05], [0.4, -1.9], [0.55, -1.45], [0.62, -0.7], [0.62, 0.7], [0.52, 1.9], [0.3, 3.0], [0.07, 3.55]], wh))
            e.add(mesh(CylinderGeometry(0.635, 0.635, 0.34, 40, 1, true).rotateX(Double.pi / 2), nv, 0, 0, -0.95))
            e.add(mesh(CylinderGeometry(0.64, 0.64, 0.07, 40, 1, true).rotateX(Double.pi / 2), or, 0, 0, -0.66))
            // 흡입구(스피너 아래)와 배기 스택
            let dk = MeshStandardMaterial(["color": 0x07090b, "roughness": 0.9, "metalness": 0.2, "side": DoubleSide])
            do { let sc = mesh(SphereGeometry(0.34, 24, 14), dk, 0, -0.34, -1.55); sc.scale.set(1.05, 0.62, 1.2); e.add(sc); let rg = mesh(TorusGeometry(0.3, 0.035, 8, 28), gy, 0, -0.34, -1.78); rg.scale.set(1.05, 0.62, 1); e.add(rg) }
            for sx in [-1.0, 1.0] { e.add(mesh(CylinderGeometry(0.075, 0.1, 0.55, 12).rotateZ(sx * 1.2), gy, sx * 0.42, 0.27, 0.55)) }
            // 프로펠러: 스피너 + 블레이드 N 개 (회전축 z)
            let NB = es.blades != nil && es.blades != 0 ? es.blades! : 4, RB = es.pr != nil && es.pr != 0 ? es.pr! : 2.0, bm = pm(0x15181c, ["metalness": 0.55, "roughness": 0.45, "transparent": true, "opacity": 1])
            let prop = Group(); prop.position.z = -2.05
            do {
                let sh = Shape(); sh.moveTo(-0.095, 0.2); sh.lineTo(0.095, 0.2); sh.lineTo(0.12, RB * 0.45); sh.lineTo(0.07, RB * 0.93); sh.quadraticCurveTo(0, RB * 1.01, -0.07, RB * 0.93); sh.lineTo(-0.12, RB * 0.45); sh.closePath()
                var eo = ExtrudeOptions(); eo.depth = 0.035; eo.bevelEnabled = true; eo.bevelSize = 0.01; eo.bevelThickness = 0.01; eo.bevelSegments = 1; eo.curveSegments = 6
                let bg = ExtrudeGeometry(sh, eo); bg.translate(0, 0, -0.017); bg.rotateY(0.0)
                let tipM = pm(0xf5c518, ["metalness": 0.2, "roughness": 0.4])
                for j in 0..<NB {
                    let g = Group(); g.rotation.z = Double(j) / Double(NB) * Double.pi * 2; let bl = mesh(bg, bm); bl.rotation.y = 0.42; g.add(bl)
                    let tp = mesh(BoxGeometry(0.13, 0.2, 0.04), tipM, 0, RB * 0.9, 0); tp.rotation.y = 0.42; g.add(tp); prop.add(g)
                }
            }
            prop.add(mesh(ConeGeometry(0.22, 0.62, 28).rotateX(-Double.pi / 2), or, 0, 0, -0.2), mesh(CylinderGeometry(0.26, 0.26, 0.16, 28).rotateX(Double.pi / 2), gy, 0, 0, 0.12))
            e.add(prop)
            let bt: CanvasTexture = {
                let c = Canvas2D(128, 128); let g = c.getContext("2d"), gr = g.createRadialGradient(64, 64, 6, 64, 64, 63)
                gr.addColorStop(0, "rgba(210,216,222,0)"); gr.addColorStop(0.22, "rgba(210,216,222,.18)"); gr.addColorStop(0.7, "rgba(220,226,232,.38)"); gr.addColorStop(0.93, "rgba(230,235,240,.22)"); gr.addColorStop(1, "rgba(230,235,240,0)")
                g.fillStyle = gr; g.fillRect(0, 0, 128, 128); return CanvasTexture(c)
            }()
            let blur = Mesh(CircleGeometry(RB * 1.02, 48), MeshBasicMaterial(["map": bt, "transparent": true, "opacity": 0, "depthWrite": false, "side": DoubleSide])); blur.position.z = -2.02; blur.visible = false; e.add(blur)
            let fm = Group(); fm.visible = false; e.add(fm)
            mdl.add(e); engO.append(EngObj(g: e, fan: prop, fm: bm, blur: blur, flame: fm, by: es.mount == "wing" ? e.position.y : nil, bx: abs(e.position.x), es: es, bank: es.bank, dead: 0, prop: true))
        }
        for es in ENGS { if es.kind == "prop" { mkProp(es) } else { mkFan(es) } }
        deriveAero(TY, SP)
        engBanks()
    }
}

extension ACBuild {
    // 수평꼬리날개와 대형 수직꼬리날개
    func tail() {
        let LV = self.LV, SP = self.SP
        var hsG: [Group] = []; tailG = Group(); tailG.position.set(0, 0.15, 8.9)
        // 꼬리: 에어포일 단면. st=[[위치,앞전z,뒷전z,두께],뿌리 → 끝]
        do {
            func lerpT(_ st: [[Double]], _ q: Double) -> [Double] {
                let dq: Double = q - st[0][0], dd: Double = st[1][0] - st[0][0]
                var o: [Double] = []
                for n in 1...3 { let a: Double = st[0][n], b: Double = st[1][n]; let num: Double = (b - a) * dq; o.append(a + num / dd) }
                return o
            }
            func P3(_ st: [[Double]], _ vert: Bool, _ q: Double, _ c: Double, _ side: Double, _ off: Double) -> [Double] {
                let r = lerpT(st, q), le = r[0], te = r[1], th = r[2]
                let c2 = c * c, c3 = c2 * c, c4 = c3 * c
                let af: Double = 0.2969 * c.squareRoot() - 0.126 * c - 0.3516 * c2 + 0.2843 * c3 - 0.1036 * c4
                let y: Double = side * (5 * th * af + off), z: Double = le + (te - le) * c
                return vert ? [y, q, z] : [q, y, z]
            }
            func surf3(_ st: [[Double]], _ vert: Bool, _ q0: Double, _ q1: Double, _ c0: @escaping (Double) -> Double, _ c1: @escaping (Double) -> Double, _ m: Material, _ side: Double, _ off: Double = 0) -> Mesh {
                let NQ = 12, NC = 14; var v: [Double] = [], uv: [Double] = [], ix: [Int] = []
                for i in 0...NQ {
                    let u = Double(i) / Double(NQ), q = q0 + (q1 - q0) * u
                    for j in 0...NC {
                        let k = Double(j) / Double(NC), c = c0(u) + (c1(u) - c0(u)) * (c0(u) != 0 ? k : k * k), p = P3(st, vert, q, c, side, off)
                        v.append(contentsOf: p); uv.append(contentsOf: [p[2], q])
                    }
                }
                for i in 0..<NQ { for j in 0..<NC { let a = i * (NC + 1) + j, b = a + NC + 1; ix.append(contentsOf: [a, b, a + 1, b, b + 1, a + 1]) } }
                let g = BufferGeometry(); g.setAttribute("position", Float32BufferAttribute(v, 3)); g.setAttribute("uv", Float32BufferAttribute(uv, 2)); g.setIndex(ix); g.computeVertexNormals(); m.side = DoubleSide; return mesh(g, m)
            }
            func surf3(_ st: [[Double]], _ vert: Bool, _ q0: Double, _ q1: Double, _ c0: Double, _ c1: Double, _ m: Material, _ side: Double, _ off: Double = 0) -> Mesh {
                return surf3(st, vert, q0, q1, { _ in c0 }, { _ in c1 }, m, side, off)
            }
            func solid(_ st: [[Double]], _ vert: Bool, _ q0: Double, _ q1: Double, _ c0: Double, _ c1: Double, _ m: Material) -> Group {
                let g = Group(); for sd in [-1.0, 1.0] { g.add(surf3(st, vert, q0, q1, c0, c1, m, sd)) }; return g
            }
            func ctlT(_ par: Object3D, _ o: Object3D, _ st: [[Double]], _ vert: Bool, _ q0: Double, _ q1: Double, _ c: Double, _ kind: String) {
                let pa = P3(st, vert, q0, c, 0, 0), pb = P3(st, vert, q1, c, 0, 0), a = V3(pa[0], pa[1], pa[2]), b = V3(pb[0], pb[1], pb[2]), h = Group()
                h.position.copy(a); o.position.sub(a); h.add(o); par.add(h); surf.append(SurfRec(h, kind, 1, b.sub(a).normalize(), a.clone()))
            }
            func pnt(_ c: Int, _ mt: Double, _ r: Double) -> MeshStandardMaterial { return MeshStandardMaterial(["color": c, "metalness": mt, "roughness": r]) }
            let nv = pnt(LV.a, 0.35, 0.28), og = pnt(LV.o, 0.35, 0.3), wh = pnt(0xf4f6f8, 0.2, 0.3), ld = pnt(0xe6eaee, 1, 0.18), gr = pnt(0xaeb6bd, 0.55, 0.38); LTS!.logoM = [nv, og, wh]
            let HS: [[Double]] = [[0, -0.9, 1.35, 0.26], [4.6, 1.55, 2.45, 0.07]], VS: [[Double]] = [[0.5, -2.5, 1.9, 0.28], [4.9, 1.05, 2.65, 0.1]]
            for sd in [-1.0, 1.0] {
                let h = Group(); h.scale.set(sd * SP.hs, 1, SP.hc); h.rotation.z = sd * (0.1 + SP.hd); h.position.set(0, 0.1 + SP.tt * 4.9 * SP.vs, SP.tt * 1.6 * SP.vc); hsG.append(h)
                h.add(solid(HS, false, 0, 4.6, 0, 0.68, gr), solid(HS, false, 0, 0.35, 0.68, 1, gr), solid(HS, false, 4.35, 4.6, 0.68, 1, gr))
                for f in [-1.0, 1.0] { h.add(surf3(HS, false, 0.2, 4.55, 0, 0.08, ld, f, 0.006)) }
                ctlT(h, solid(HS, false, 0.37, 4.33, 0.69, 1, wh), HS, false, 0.37, 4.33, 0.68, "elev"); tailG.add(h)
            }
            tailG.add(solid(VS, true, 0.5, 4.9, 0, 0.68, nv), solid(VS, true, 0.5, 0.9, 0.68, 1, nv), solid(VS, true, 4.65, 4.9, 0.68, 1, nv))
            ctlT(tailG, solid(VS, true, 0.92, 4.63, 0.69, 1, nv), VS, true, 0.92, 4.63, 0.68, "rud")
            for sd in [-1.0, 1.0] {
                tailG.add(surf3(VS, true, 0.6, 4.88, 0, 0.06, ld, sd, 0.008),
                    surf3(VS, true, 0.95, 4.88, { u in 0.08 + 0.34 * u * u }, { u in 0.3 + 0.36 * u * u }, og, sd, 0.007), surf3(VS, true, 0.95, 4.88, { u in 0.34 + 0.32 * u * u }, { u in 0.4 + 0.27 * u * u }, wh, sd, 0.008))
            }
            do {
                var hex = String(LV.o, radix: 16); while hex.count < 6 { hex = "0" + hex }
                let et = emblemTex(LV.n, "#ffffff", "#" + hex)
                let em2 = MeshStandardMaterial(["map": et, "transparent": true, "depthWrite": false, "roughness": 0.35, "polygonOffset": true, "polygonOffsetFactor": -3, "polygonOffsetUnits": -3])
                for sd in [-1.0, 1.0] {
                    let lg = surf3(VS, true, 2.15, 3.6, 0.38, 0.88, em2, sd, 0.013), uv = lg.geometry.attributes["uv"]!
                    for i in 0...12 { for j in 0...14 { _ = uv.setXY(i * 15 + j, sd > 0 ? 1 - Double(j) / 14 : Double(j) / 14, Double(i) / 12) } }
                    uv.needsUpdate = true; tailG.add(lg)
                }
            }
            // 도살 핀(수직꼬리 앞 연결부)
            let sh = Shape(); sh.moveTo(-3.9, 0.75); sh.lineTo(-1.95, 1.2); sh.lineTo(-1.3, 0.7); sh.closePath()
            var eo = ExtrudeOptions(); eo.depth = 0.09; eo.bevelEnabled = false
            let dg = ExtrudeGeometry(sh, eo); dg.rotateY(-Double.pi / 2); tailG.add(mesh(dg, nv, 0.045, 0, 0))
            do {
                let tl = mesh(SphereGeometry(0.08, 8, 8), MeshBasicMaterial(["color": 0xffffff]), 0, 4.93, 2.55); tl.add(GL(0xffffff, 0.8)); tailG.add(tl); LTS!.nav.append(tl)
                let ts = mesh(SphereGeometry(0.08, 8, 8), MeshBasicMaterial(["color": 0xffffff]), 0, 4.93, 2.72); ts.add(GL(0xffffff, 1.3)); tailG.add(ts); LTS!.stb.append(ts)
            }
        }
        if SP.vs != 1 || SP.vc != 1 {
            let fin = Group()
            for c in tailG.children where !hsG.contains(where: { $0 === c }) { fin.add(c) }
            tailG.add(fin); fin.scale.set(1, SP.vs, SP.vc); fin.position.z = -0.3 * (1 - SP.vc)
        }
        mdl.add(tailG)
    }
}

extension ACBuild {
    // 접이식 메인 랜딩기어와 노즈기어
    func gear() {
        let LV = self.LV, SP = self.SP, fus = self.fusG
        gearG = Group(); gearU = GearUD()
        if SP.gx != 2.45 {
            let bm = MeshStandardMaterial(["color": 0xf0f2f4, "roughness": 0.35, "metalness": 0.2])
            for sd in [-1.0, 1.0] { let b = Mesh(SphereGeometry(1, 24, 14), bm); b.position.set(sd * SP.gx * 0.8, -0.58 * SP.fd, 1.55); b.scale.set(0.46, 0.42, 2.0); mdl.add(b) }
        }
        do {
            func mk(_ c: Int, _ m: Double, _ r: Double) -> MeshStandardMaterial { return MeshStandardMaterial(["color": c, "metalness": m, "roughness": r]) }
            let strutM = mk(0xd5d9dd, 0.55, 0.35), steel = mk(0x3a4046, 0.8, 0.4), hoseM = mk(0x0c0d0e, 0, 0.6), rimM = mk(0xaab0b6, 0.9, 0.28), swM = mk(0x101010, 0, 0.98)
            let tyM: MeshStandardMaterial = {
                let c = Canvas2D(16, 64); let g = c.getContext("2d"); g.fillStyle = "#c8c8c8"; g.fillRect(0, 0, 16, 64); g.fillStyle = "#303030"
                for y in [10.0, 22, 34, 46] { g.fillRect(0, y, 16, 4) }
                g.fillStyle = "#eee"; g.fillRect(0, 0, 16, 3); g.fillRect(0, 61, 16, 3)
                let t = CanvasTexture(c); t.anisotropy = Int(MAXA); return MeshStandardMaterial(["color": 0x161616, "roughness": 0.96, "bumpMap": t, "bumpScale": 2.5])
            }()
            func rod(_ a: [Double], _ b: [Double], _ r: Double, _ m: Material) -> Mesh {
                let A = V3(a[0], a[1], a[2]), Bv = V3(b[0], b[1], b[2]), d = Bv.clone().sub(A), l = d.length(), o = mesh(CylinderGeometry(r, r, l, 10), m)
                o.position.copy(A).addScaledVector(d, 0.5); o.quaternion.setFromUnitVectors(V3(0, 1, 0), d.normalize()); return o
            }
            let rotM = MeshStandardMaterial(["color": 0x2a2c2f, "metalness": 0.8, "roughness": 0.5, "emissive": 0xff5a14, "emissiveIntensity": 0]), calM = MeshStandardMaterial(["color": 0xc0392b, "metalness": 0.4, "roughness": 0.45])
            func wheel() -> Group {
                let w = Group(), tr = mesh(CylinderGeometry(0.43, 0.43, 0.24, 32, 1, true).rotateZ(Double.pi / 2), tyM); w.add(tr)
                for s in [-1.0, 1.0] {
                    let d = mesh(RingGeometry(0.27, 0.43, 32).rotateY(s * Double.pi / 2), swM, s * 0.1205, 0, 0), rm = mesh(RingGeometry(0.2, 0.27, 28).rotateY(s * Double.pi / 2), rimM, s * 0.13, 0, 0)
                    let hb = mesh(CylinderGeometry(0.09, 0.09, 0.03, 16).rotateZ(Double.pi / 2), steel, s * 0.14, 0, 0), fl = mesh(CylinderGeometry(0.125, 0.125, 0.016, 20).rotateZ(Double.pi / 2), steel, s * 0.125, 0, 0); w.add(d, rm, hb, fl)
                    for k in 0..<5 { let a = Double(k) * Double.pi * 2 / 5, sp = mesh(BoxGeometry(0.018, 0.16, 0.045), rimM, s * 0.13, cos(a) * 0.14, sin(a) * 0.14); sp.rotation.x = a; w.add(sp) }
                    for k in 0..<8 { let a = Double(k) * Double.pi / 4, n = mesh(CylinderGeometry(0.012, 0.012, 0.02, 6).rotateZ(Double.pi / 2), Mt, s * 0.145, sin(a) * 0.075, cos(a) * 0.075); w.add(n) }
                }
                // 브레이크 로터 스택 + 토크 튜브 (림 스포크 사이로 보임)
                for k in 0..<4 { w.add(mesh(CylinderGeometry(0.19, 0.19, 0.012, 28).rotateZ(Double.pi / 2), rotM, (Double(k) - 1.5) * 0.024, 0, 0)) }
                w.add(mesh(CylinderGeometry(0.12, 0.12, 0.2, 20).rotateZ(Double.pi / 2), steel, 0, 0, 0))
                w.add(mesh(CylinderGeometry(0.26, 0.26, 0.23, 28, 1, true).rotateZ(Double.pi / 2), rimM)); return w
            }
            gearU.rot = rotM
            for (x, z) in [(0.0, -7.2), (-SP.gx, 1.55), (SP.gx, 1.55)] {
                let main = z > 0, sx = jsSign(x), lg = Group(); lg.position.set(x, -0.95, z); let rg = Group(); lg.add(rg); gearU.rg.append(GearLeg(g: rg, main: main, sx: sx, lg: lg, x0: x))
                rg.add(mesh(SphereGeometry(0.14, 14, 10), steel, 0, -0.02, 0), mesh(CylinderGeometry(0.1, 0.115, 0.58, 16), strutM, 0, -0.29, 0), mesh(CylinderGeometry(0.128, 0.128, 0.07, 16), steel, 0, -0.58, 0), mesh(CylinderGeometry(0.055, 0.055, 0.74, 12), Mt, 0, -0.93, 0), mesh(BoxGeometry(0.18, 0.14, 0.2), steel, 0, -1.22, 0))
                rg.add(rod([0, -0.6, 0.1], [0, -0.78, 0.24], 0.02, steel), rod([0, -0.78, 0.24], [0, -0.96, 0.1], 0.02, steel), mesh(SphereGeometry(0.035, 8, 6), Mt, 0, -0.78, 0.24))
                rg.add(main ? rod([0, -0.45, 0.08], [-sx * 0.55, -0.02, 0.36], 0.036, strutM) : rod([0, -0.42, 0.08], [0, -0.04, 0.62], 0.036, strutM))
                rg.add(Mesh(TubeGeometry(CatmullRomCurve3([V3(0.1, -0.32, 0), V3(0.15, -0.6, 0.09), V3(0.11, -0.95, 0.1), V3(0.06, -1.2, 0.05)]), 14, 0.012, 6), hoseM))
                if main { rg.add(mesh(BoxGeometry(0.025, 0.55, 0.3), strutM, sx * 0.17, -0.32, 0)) }
                else { for d in [-1.0, 1.0] { let o = mesh(BoxGeometry(0.025, 0.5, 0.3), strutM, d * 0.2, -0.3, 0); o.rotation.z = d * 0.3; rg.add(o) } }
                let count = 2; rg.add(mesh(CylinderGeometry(0.05, 0.05, Double(count) * 0.3 + 0.1, 12).rotateZ(Double.pi / 2), Mt, 0, -1.25, 0))
                for j in 0..<count {
                    let wg = wheel(); wg.position.set((Double(j) - Double(count - 1) / 2) * 0.3, -1.25, 0); if main && j == 0 && sx != 0 { wg.scale.x = 1 }; rg.add(wg); gearU.wh.append(wg)
                }
                if main { for j in 0..<count { let cx = (Double(j) - Double(count - 1) / 2) * 0.3, cb = mesh(BoxGeometry(0.1, 0.11, 0.15), calM, cx, -1.37, 0.13); cb.rotation.x = -0.7; rg.add(cb, rod([cx, -1.33, 0.15], [0, -1.0, 0.1], 0.012, hoseM)) } }
                if !main { lg.add(mesh(BoxGeometry(0.3, 0.62, 0.3), steel, 0, 0.31, 0)) }
                gearG.add(lg)
            }
            // 동체 배 쪽 기어 도어(좌우 쌍) + 휠웰 내부 (도어를 열면 아연크로메이트 도색 내부가 보인다)
            do {
                _ = MeshStandardMaterial(["color": 0xe3e7ea, "metalness": 0.3, "roughness": 0.38, "polygonOffset": true, "polygonOffsetFactor": -4, "polygonOffsetUnits": -4])
                _ = MeshStandardMaterial(["color": 0x8d9a45, "roughness": 0.85, "side": BackSide])
                let wellM = MeshStandardMaterial(["map": wellTex(), "roughness": 0.9, "metalness": 0, "emissive": 0x232908, "emissiveIntensity": 0.6, "side": DoubleSide]); gearU.doors = []
                // 휠웰 내부: 개구부 둘레를 따라 천장·벽을 세운 실제 공간 (바퀴가 이 안으로 들어간다)
                func tubG(_ w: [Double], _ sd: Double) -> Mesh {
                    let zc = w[0], hl = w[1], a0 = w[2], a1 = w[3], yf = w[4], z0 = zc - hl, z1 = zc + hl, NZ = 10, NA = 8
                    var v: [Double] = [], uv: [Double] = [], ix: [Int] = []
                    func strip(_ Bs: [[Double]], _ T: [[Double]]) {
                        let b = v.count / 3, n = Bs.count
                        for i in 0..<n { v.append(contentsOf: Bs[i]); v.append(contentsOf: T[i]); uv.append(contentsOf: [Double(i) / Double(n - 1), 0, Double(i) / Double(n - 1), 1]) }
                        for i in 0..<(n - 1) { let a = b + i * 2; ix.append(contentsOf: [a, a + 1, a + 2, a + 1, a + 3, a + 2]) }
                    }
                    func sk(_ z: Double, _ a: Double) -> [Double] { let r = self.rad(z); return [sd * r * sin(a), -r * cos(a), z] }
                    func up(_ q: [Double]) -> [Double] { return [q[0], yf, q[2]] }
                    let Zs = (0...NZ).map { z0 + (z1 - z0) * Double($0) / Double(NZ) }, As = (0...NA).map { a0 + (a1 - a0) * Double($0) / Double(NA) }
                    strip(Zs.map { up(sk($0, a0)) }, Zs.map { up(sk($0, a1)) })
                    strip(Zs.map { sk($0, a0) }, Zs.map { up(sk($0, a0)) })
                    strip(Zs.map { sk($0, a1) }, Zs.map { up(sk($0, a1)) })
                    for z in [z0, z1] { strip(As.map { sk(z, $0) }, As.map { up(sk(z, $0)) }) }
                    let g = BufferGeometry(); g.setAttribute("position", Float32BufferAttribute(v, 3)); g.setAttribute("uv", Float32BufferAttribute(uv, 2)); g.setIndex(ix); g.computeVertexNormals(); return mesh(g, wellM)
                }
                // 도어: 외면은 동체 배 도장(남색)과 같은 도료, 내면은 웰 도색. 곡면 외피를 z 방향으로 촘촘히 따라가서 틈 없이 덮는다
                let dOut = MeshPhysicalMaterial(["color": LV.a, "metalness": 0.3, "roughness": 0.3, "clearcoat": 1, "clearcoatRoughness": 0.08, "side": DoubleSide, "polygonOffset": true, "polygonOffsetFactor": -4, "polygonOffsetUnits": -4])
                let dIn = MeshStandardMaterial(["color": 0x8d9a45, "roughness": 0.85, "metalness": 0, "emissive": 0x232908, "emissiveIntensity": 0.5, "side": DoubleSide])
                func doorG(_ zc: Double, _ hh: Double, _ b0: Double, _ b1: Double, _ sd: Double, _ off: Double, _ hp: V3) -> BufferGeometry {
                    let NZ = 10, NA = 10; var v: [Double] = [], ix: [Int] = []
                    for i in 0...NZ {
                        let z = zc - hh + 2 * hh * Double(i) / Double(NZ), r = self.rad(z) + off
                        for j in 0...NA { let a = b0 + (b1 - b0) * Double(j) / Double(NA); v.append(contentsOf: [sd * r * sin(a) - hp.x, -r * cos(a) - hp.y, z - zc]) }
                    }
                    for i in 0..<NZ { for j in 0..<NA { let a = i * (NA + 1) + j, b = a + NA + 1; ix.append(contentsOf: [a, b, a + 1, b, b + 1, a + 1]) } }
                    let g = BufferGeometry(); g.setAttribute("position", Float32BufferAttribute(v, 3)); g.setIndex(ix); g.computeVertexNormals(); return g
                }
                for w in WELLS {
                    let zc = w[0], hl = w[1], a0 = w[2], a1 = w[3], inner = w[5], mx = w[6]
                    for sd in [-1.0, 1.0] {
                        fus.add(tubG(w, sd))
                        let b0 = a0 - 0.03, b1 = a1 + 0.03, hh = hl + 0.03, ta = inner != 0 ? b0 : b1, rm = self.rad(zc) + 0.014, hp = V3(sd * rm * sin(ta), -rm * cos(ta), zc), dg = Group()
                        dg.position.copy(hp); dg.add(mesh(doorG(zc, hh, b0, b1, sd, 0.014, hp), dOut), mesh(doorG(zc, hh, b0, b1, sd, 0.002, hp), dIn)); fus.add(dg); gearU.doors.append(GearDoor(g: dg, sd: sd, mx: mx))
                    }
                }
            }
        }
        buildLights(gearG.children[0]); mdl.add(gearG)
        let sl = mesh(BoxGeometry(0.9, 0.45, 2.2), Ch, -1.6, -0.25, 0.9); sl.visible = false; let sr = mesh(BoxGeometry(0.9, 0.45, 2.2), Ch, 1.6, -0.25, 0.9); sr.visible = false
        let stl = mesh(CylinderGeometry(0.65, 0.72, 0.8, 10).rotateX(Double.pi / 2), Ch, 0, 0.1, 8.8); stl.visible = false; mdl.add(sl, sr, stl); stump = ["w0": sl, "w1": sr, "t": stl]
        P.traverse { o in
            if let m = o as? Mesh {
                let bm = m.userData["bm"] != nil
                m.castShadow = !bm; m.receiveShadow = !bm
                let ek = [1.15, 0.7, 0.18][tod] * envK()
                for mt in m.materials { if let sm = mt as? MeshStandardMaterial { sm.envMapIntensity = ek } }
                if m.material.name == "win", let sm = m.material as? MeshStandardMaterial { sm.emissive.setHex(tod == 2 ? 0xd0b070 : 0x333333) }
            }
        }
        CK = buildCockpit(); S.add(P)
    }
}
var build: () -> Void = { buildBase() }   // ext 가 감싼다
func buildBase() {
    let b = ACBuild()
    let TY = b.TY, SP = b.SP
    LTS = LightSet()
    HG = 4.4 * TY.s / 1.8; HB = 2.7 * TY.s / 1.8; FMAX = TY.f; FB = TY.fb; TT = TY.t; TMK = TY.tmk != nil && TY.tmk != 0 ? TY.tmk! : 0.45; EM = TY.em; WA = TY.w; VR = TY.vr; PXL = TY.px[0]; PXH = TY.px[1]; WPT = PXH <= 24 ? 1.1 : 0.5
    P = Group(); mdl = Group(); mdl.scale.set(TY.s, TY.s, TY.s * TY.l * SP.fl); P.add(mdl)
    b.materials(); b.fuselage(); b.wings(); b.engines(); b.tail(); b.gear()
}
