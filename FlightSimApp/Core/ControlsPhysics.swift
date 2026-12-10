// js/core/06-controls-physics.js 변환 (조작, 엔진 디테일 헬퍼, 와이퍼, 창문 셰이더, 기어 애니메이션, 링/경로, 물리)
import Foundation

/* ===================== 조작 ===================== */
var gearHook: () -> Void = { gearBase() }
func gear() { gearHook() }
func gearBase() {
    if st.dead || st.ej { return }
    if st.gt != 0 && !st.air { toast("지상에서는 기어를 올릴 수 없다", "w"); return }
    st.gt = Double(Int(st.gt) ^ 1); snd.gear(); toast(st.gt != 0 ? "기어 내림" : "기어 올림")
}

// ===== 엔진 디테일 헬퍼: 그을음 텍스처 / 비틀린 팬 블레이드 / 쉐브론 노즐 / 모션블러 원판 =====
final class SootTex { let alb: Texture, am: Texture, bl: Texture; init(_ a: Texture, _ b: Texture, _ c: Texture) { alb = a; am = b; bl = c } }
var SOOT: SootTex? = nil
func sootTex() -> SootTex {
    if let s = SOOT { return s }
    func mk(_ w: Int, _ h: Int, _ f: (Canvas2DContext, Double, Double) -> Void, _ srgb: Bool) -> Texture {
        let c = Canvas2D(w, h); f(c.getContext("2d"), Double(w), Double(h))
        let t = CanvasTexture(c); t.wrapS = RepeatWrapping; t.anisotropy = Int(MAXA); if srgb { t.encoding = sRGBEncoding }; return t
    }
    func R() -> Double { return random() }
    // y=0(위) 이 배기 후방. 후방일수록 검게, 끝단은 열변색(갈색)
    let alb = mk(256, 256, { g, w, h in
        g.fillStyle = "#3a3f45"; g.fillRect(0, 0, w, h)
        var gr = g.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, "rgba(8,8,9,.92)"); gr.addColorStop(0.45, "rgba(14,14,15,.42)"); gr.addColorStop(1, "rgba(14,14,15,0)"); g.fillStyle = gr; g.fillRect(0, 0, w, h)
        for _ in 0..<150 {
            let x = R() * w, lw = 1 + R() * 6, len = h * (0.25 + R() * 0.7), sg = g.createLinearGradient(0, 0, 0, len)
            sg.addColorStop(0, "rgba(0,0,0," + jsNumberString(0.25 + R() * 0.35) + ")"); sg.addColorStop(1, "rgba(0,0,0,0)"); g.fillStyle = sg; g.fillRect(x, 0, lw, len); g.fillRect(x - w, 0, lw, len)
        }
        gr = g.createLinearGradient(0, 0, 0, h * 0.16); gr.addColorStop(0, "rgba(120,78,42,.34)"); gr.addColorStop(1, "rgba(120,78,42,0)"); g.fillStyle = gr; g.fillRect(0, 0, w, h)
    }, true)
    // 나셀 후방 얼룩 데칼 (알파맵: 밝을수록 진한 그을음)
    let am = mk(256, 256, { g, w, h in
        g.fillStyle = "#000"; g.fillRect(0, 0, w, h)
        let gr = g.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, "#4a4a4a"); gr.addColorStop(0.55, "#000"); g.fillStyle = gr; g.fillRect(0, 0, w, h)
        for _ in 0..<170 {
            let x = R() * w, lw = 1 + R() * 9, len = h * (0.15 + R() * 0.8), v = Int(70 + R() * 150), sg = g.createLinearGradient(0, 0, 0, len)
            sg.addColorStop(0, "rgb(\(v),\(v),\(v))"); sg.addColorStop(1, "#000"); g.fillStyle = sg; g.fillRect(x, 0, lw, len); g.fillRect(x - w, 0, lw, len)
        }
    }, false)
    // 회전 모션블러 원판: 허브는 비우고 중간 반경이 가장 진한 방사형 줄무늬
    let bl = mk(256, 256, { g, w, h in
        g.clearRect(0, 0, w, h); let c = w / 2, gr = g.createRadialGradient(c, c, w * 0.1, c, c, c)
        gr.addColorStop(0, "rgba(150,160,170,0)"); gr.addColorStop(0.22, "rgba(130,140,150,.5)"); gr.addColorStop(0.7, "rgba(95,105,115,.62)"); gr.addColorStop(1, "rgba(80,90,100,.18)"); g.fillStyle = gr; g.fillRect(0, 0, w, h)
        g.translate(c, c)
        for _ in 0..<70 {
            g.rotate(R() * 6.283)
            let cc = R() < 0.5 ? "255,255,255" : "0,0,0"
            g.fillStyle = "rgba(" + cc + "," + jsNumberString(0.05 + R() * 0.12) + ")"
            let fy = -1 - R() * 2, fw = c * (0.5 + R() * 0.5), fh = 1 + R() * 3
            g.fillRect(w * 0.1, fy, fw, fh)
        }
    }, true)
    let r = SootTex(alb, am, bl); SOOT = r; return r
}
// 비틀린 팬 블레이드: 허브(스태거 큼)→팁(작음), 코드 폭 변화, 후퇴 스윕, 렌즈형 단면
func fanBladeGeo() -> BufferGeometry {
    let R0 = 0.14, R1 = 0.597, N = 8
    var pos = [Double](repeating: 0, count: 4 * N * 2 * 3), ix: [Int] = []
    for i in 0..<N {
        let u = Double(i) / Double(N - 1), r = R0 + (R1 - R0) * u, th = 1.05 - 0.68 * pow(u, 0.8), c = 0.08 + 0.075 * sin(u * Double.pi * 0.8), t = 0.016 * (1 - 0.55 * u), sx = 0.07 * u * u, dx = cos(th), dz = sin(th), nx = -dz, nz = dx
        let C: [[Double]] = [[sx - dx * c / 2, -dz * c / 2], [sx - dx * c * 0.15 + nx * t, -dz * c * 0.15 + nz * t], [sx + dx * c / 2, dz * c / 2], [sx - dx * c * 0.15 - nx * t, -dz * c * 0.15 - nz * t]]
        for sd in 0..<4 {
            let a = C[sd], b = C[(sd + 1) % 4], k = (sd * N + i) * 2
            pos[k * 3] = a[0]; pos[k * 3 + 1] = r; pos[k * 3 + 2] = a[1]; pos[k * 3 + 3] = b[0]; pos[k * 3 + 4] = r; pos[k * 3 + 5] = b[1]
        }
    }
    for sd in 0..<4 { for i in 0..<(N - 1) { let a = (sd * N + i) * 2, c = (sd * N + i + 1) * 2; ix.append(contentsOf: [a, a + 1, c, a + 1, c + 1, c]) } }
    let g = BufferGeometry(); g.setAttribute("position", Float32BufferAttribute(pos, 3)); g.setIndex(ix); g.computeVertexNormals(); return g
}
// 쉐브론(톱니) 노즐: 노즐 끝단에서 뒤로 뻗는 삼각 톱니, 안쪽으로 기울고 홀짝 교차
func chevRing(_ r: Double, _ z0: Double, _ n: Int, _ len: Double, _ sl: Double, _ tl: Double, _ m: Material) -> Mesh {
    var v: [Double] = [], uv: [Double] = []; let T = Double.pi * 2
    func P(_ a: Double, _ rr: Double, _ z: Double) -> [Double] { return [cos(a) * rr, sin(a) * rr, z] }
    for i in 0..<n {
        let a0 = Double(i) / Double(n) * T, a1 = Double(i + 1) / Double(n) * T, am = (a0 + a1) / 2, rt = r - len * sl - tl * (i % 2 != 0 ? 1 : 0.55)
        v.append(contentsOf: P(a0, r, z0)); v.append(contentsOf: P(a1, r, z0)); v.append(contentsOf: P(am, rt, z0 + len))
        uv.append(contentsOf: [a0 / T, 0.9, a1 / T, 0.9, am / T, 1])
    }
    let g = BufferGeometry(); g.setAttribute("position", Float32BufferAttribute(v, 3)); g.setAttribute("uv", Float32BufferAttribute(uv, 2)); g.computeVertexNormals(); return mesh(g, m)
}

// ===== 창문·도장·랜딩기어 디테일 헬퍼 =====
let GEAR_RATE = 0.11 // 기어 전개/수납 속도: 1/초 단위 (0.11 ≈ 9초, 실제 여객기 8~12초). 더 느리게=값↓
final class WiperT { var on = 0.0, ph = 0.0, a = 0.0 }
let WIPER = WiperT()
func wpSet(_ m: Int) {
    if m != 0 && !elec() { toast("전원 없음 — BAT 1·2를 켜세요", "w"); return }
    WPM = m; WIPER.on = m != 0 ? 1 : 0; toast("와이퍼 " + WPN[m], m != 0 ? "g" : "")
}
func wiperT() { wpSet(WPM != 0 ? 0 : 1) }
// 객실 창 야간 조명 편차: 창마다 aWl(0~1) 로 블라인드/TV 푸른빛/독서등/밝기·색 차이를 만든다 (야간 emissive 일 때만 적용)
let PXB = UniformValue(0.0), PXN = UniformValue(0.0), PXE = UniformValue(1.0)
func WINSH(_ sh: ShaderPatch) {
    sh.uniforms["uT"] = TU; sh.uniforms["uB"] = PXB; sh.uniforms["uBn"] = PXN; sh.uniforms["uPw"] = PXE
    sh.uniforms["uWO"] = WMAXU; if WEM.value == nil { WEM.value = Vector3(1, 1, 1) }; sh.uniforms["uWP"] = WOPU; sh.uniforms["uOpen"] = WOT; sh.uniforms["uEM"] = WEM
    // 규약: @attribute 는 지오메트리 속성을 이름으로 묶는 정점 입력, @varying 은 정점→프래그먼트 보간 값
    sh.vertexShader = "@attribute float aWl;\n@attribute float aWz;\n" + sh.vertexShader
        .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float vWl;\n@varying float vWz;")
        .replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\nvWl=aWl;vWz=aWz;")
    sh.fragmentShader = sh.fragmentShader
        .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float vWl;\n@varying float vWz;")
        .replacingOccurrences(of: "#include <map_fragment>", with: """
float wop=clamp((u.uWP*1.25-vWz)/.25,0.,1.);wop=wop*wop*(3.-2.*wop);
#ifdef USE_MAP
{float4 sd=(t_map.sample(s_map,vUv)),so=(t_uOpen.sample(s_uOpen,vUv));float4 wc=mix(sd,so,float4(wop));
float h1=fract(vWl*53.71),seat=u.uB*step(fract(vWl*29.17),u.uBn);
if(seat>0.){float per=3.+5.*h1,tt=u.uT/per+h1*17.,k=floor(tt),m=smoothstep(0.,1.1/per,fract(tt));
float a0=fract(sin((k-1.)*12.99+vWl*78.23)*43758.5),a1=fract(sin(k*12.99+vWl*78.23)*43758.5);
float sh0=a0<.45?0.:a0<.7?.42:.86,sh1=a1<.45?0.:a1<.7?.42:.86,hh=mix(sh0,sh1,m),y=1.-vUv.y;
float inW=step(length(max(abs(vUv-.5)-float2(.12),float2(0.))),.31);
float4 pc=so;if(y<hh&&inW>.5)pc.rgb=y>hh-.05?float3(.27,.24,.18):float3(.76,.71,.59)*(.88+.12*step(.25,fract(y*28.)));
wc=mix(wc,pc,float4(seat));}
diffuseColor*=wc;}
#endif
""")
        .replacingOccurrences(of: "#include <emissivemap_fragment>", with: """
{float4 ec=t_emissiveMap.sample(s_emissiveMap,vUv);ec.rgb=(ec).rgb;float3 eo=(t_uOpen.sample(s_uOpen,vUv)).rgb;totalEmissiveRadiance*=mix(ec.rgb,eo,float3(wop));}
{float night=step(.5,emissive.r),w=vWl,id=fract(w*97.13);float3 f;
 if(w<.16)f=float3(.07,.06,.05);
 else if(w<.27)f=float3(.38,.62,1.25)*(.65+.35*sin(u.uT*8.+w*500.)*sin(u.uT*2.7+w*130.));
 else if(w<.36)f=float3(.28,.24,.2)*(.8+.4*id);
 else f=mix(float3(.82,.72,.55),float3(1.2,1.05,.8),float3(id))*(.7+.6*fract(w*31.7));
 f=mix(f,float3(1.25,1.1,.86),float3(max(u.uWO,wop)));
 totalEmissiveRadiance*=mix(float3(1.),f,float3(night))*mix(float3(1.),u.uEM,float3(wop));
float h2=fract(vWl*41.3),seat2=u.uB*step(fract(vWl*29.17),u.uBn)*u.uPw;
if(seat2>0.){float per2=2.5+6.*h2,k2=floor(u.uT/per2+h2*31.),on=step(.5,fract(sin(k2*39.35+vWl*11.7)*24634.6));
if(night>.5)totalEmissiveRadiance=mix(totalEmissiveRadiance,emissive*(on>.5?float3(1.35,1.1,.72):float3(.08,.07,.07)),float3(seat2));
else totalEmissiveRadiance+=float3(.55,.4,.17)*on*seat2;}}
""")
}
// 원통형 표면에 밀착하는 데칼 메쉬 (z=축, a=위쪽에서 잰 각도, sd=좌우)
func wrapG(_ rf: (Double) -> Double, _ z0: Double, _ z1: Double, _ a0: Double, _ a1: Double, _ sd: Double, _ m: Material) -> Mesh {
    let NU = 10, NV = 8; var v: [Double] = [], uv: [Double] = [], ix: [Int] = []
    for i in 0...NU { for j in 0...NV {
        let z = z0 + (z1 - z0) * Double(i) / Double(NU), a = a0 + (a1 - a0) * Double(j) / Double(NV), r = rf(z)
        v.append(contentsOf: [sd * r * sin(a), r * cos(a), z]); uv.append(contentsOf: [sd > 0 ? (z1 - z) / (z1 - z0) : (z - z0) / (z1 - z0), (a1 - a) / (a1 - a0)])
    } }
    for i in 0..<NU { for j in 0..<NV { let a = i * (NV + 1) + j, b = a + NV + 1; ix.append(contentsOf: [a, b, a + 1, b, b + 1, a + 1]) } }
    let g = BufferGeometry(); g.setAttribute("position", Float32BufferAttribute(v, 3)); g.setAttribute("uv", Float32BufferAttribute(uv, 2)); g.setIndex(ix); g.computeVertexNormals(); return mesh(g, m)
}
func textTex(_ t: String, _ col: String, _ w: Int, _ h: Int, _ fs: Int) -> CanvasTexture {
    let c = Canvas2D(w, h); let g = c.getContext("2d")
    g.fillStyle = col; g.font = "bold \(fs)px Arial,sans-serif"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText(t, Double(w) / 2, Double(h) / 2 + Double(fs) * 0.04, Double(w - 16))
    let x = CanvasTexture(c); x.encoding = sRGBEncoding; x.anisotropy = Int(MAXA); return x
}
func emblemTex(_ n: String, _ col: String, _ acc: String) -> CanvasTexture {
    let c = Canvas2D(256, 256); let g = c.getContext("2d")
    g.lineWidth = 14; g.strokeStyle = col; g.beginPath(); g.arc(128, 128, 108, 0, 7); g.stroke()
    g.strokeStyle = acc; g.lineWidth = 12; g.beginPath(); g.arc(128, 128, 86, 2.6, 5.9); g.stroke()
    g.fillStyle = col; g.font = "italic 900 118px Arial,sans-serif"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText(n.isEmpty ? "S" : String(n.first!), 128, 134)
    g.fillStyle = acc; g.beginPath(); g.moveTo(40, 176); g.quadraticCurveTo(128, 128, 222, 92); g.quadraticCurveTo(140, 160, 70, 196); g.fill()
    let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA); return t
}
// 휠웰 내부: 아연크로메이트 도색 + 프레임 리브 + 유압 배관, 가장자리는 어두운 도어 틈
func wellTex() -> CanvasTexture {
    let c = Canvas2D(256, 256); let g = c.getContext("2d")
    g.fillStyle = "#0b0d0f"; g.fillRect(0, 0, 256, 256)
    let gr = g.createLinearGradient(0, 0, 0, 256); gr.addColorStop(0, "#a3ac55"); gr.addColorStop(1, "#7f8a3b"); g.fillStyle = gr; g.fillRect(12, 12, 232, 232)
    for i in 1..<6 {
        let x = 12 + Double(i) * 232 / 6
        g.strokeStyle = "rgba(30,36,12,.55)"; g.lineWidth = 4; g.beginPath(); g.moveTo(x, 12); g.lineTo(x, 244); g.stroke()
        g.strokeStyle = "rgba(200,208,120,.5)"; g.lineWidth = 2; g.beginPath(); g.moveTo(x + 2, 12); g.lineTo(x + 2, 244); g.stroke()
    }
    g.strokeStyle = "rgba(30,36,12,.45)"; g.lineWidth = 3
    for i in 1..<4 { g.beginPath(); g.moveTo(12, 12 + Double(i) * 58); g.lineTo(244, 12 + Double(i) * 58); g.stroke() }
    g.strokeStyle = "#c4c9ce"; g.lineWidth = 5; g.beginPath(); g.moveTo(40, 12); g.bezierCurveTo(60, 100, 150, 120, 190, 244); g.stroke()
    g.strokeStyle = "#15171a"; g.lineWidth = 7; g.beginPath(); g.moveTo(90, 12); g.bezierCurveTo(100, 90, 70, 170, 120, 244); g.stroke()
    let vg = g.createRadialGradient(128, 128, 40, 128, 128, 150); vg.addColorStop(0, "rgba(0,0,0,0)"); vg.addColorStop(1, "rgba(0,0,0,.6)"); g.fillStyle = vg; g.fillRect(0, 0, 256, 256)
    let t = CanvasTexture(c); t.encoding = sRGBEncoding; t.anisotropy = Int(MAXA); return t
}
// 타이어 연기: 메인 휠 접지점에서 방출
func tireSmoke(_ n: Int, _ sc: Double) {
    if gearG.userData["wh"] == nil && gearU.wh.isEmpty { return }
    guard let mdl = mdl else { return }
    let wh = gearU.wh, q = V3(), v = V3()
    for _ in 0..<n {
        let wi = 2 + Int(random() * 4); if wi >= wh.count { continue }
        let w = wh[wi]
        w.getWorldPosition(q); q.y -= 0.4 * mdl.scale.y
        v.copy(st.v).multiplyScalar(0.45).add(V3(rnd(-1.5, 1.5), rnd(0.3, 1.6), rnd(-1.5, 1.5))); em(q, v, rnd(1.4, 2.8), rnd(3, 6) * sc, 0)
    }
}

// 날개 곡선 휨: 정점마다 (날개 좌표 x/8.8)^2 가중치와 변위 방향을 attribute 로 구워 두고, uWB(끝단 상승량) 하나로 구부린다
final class RidRec { let o: Object3D, y: Double, x: Double; init(_ o: Object3D, _ y: Double, _ x: Double) { self.o = o; self.y = y; self.x = x } }
func wingBend(_ w: Object3D) {
    w.updateMatrixWorld(true); var rid: [RidRec] = []; var skip = Set<ObjectIdentifier>(); let SPAN = 8.8
    for c in w.children {
        if c is Light || (c is Mesh && !c.children.isEmpty) || c is Sprite { rid.append(RidRec(c, c.position.y, abs(c.position.x))); c.traverse { skip.insert(ObjectIdentifier($0)) } }
    }
    w.traverse { m in
        guard m !== w, let me = m as? Mesh, !skip.contains(ObjectIdentifier(m)), me.geometry.attributes["position"] != nil else { return }
        let M = Matrix4(); var o: Object3D? = m
        while let oo = o, oo !== w { oo.updateMatrix(); M.premultiply(oo.matrix); o = oo.parent }
        let inv = Matrix3().setFromMatrix4(M).invert(), dir = V3(0, 1, 0).applyMatrix3(inv)
        let g = me.geometry.attributes["aBd"] != nil ? me.geometry.clone() : me.geometry; me.geometry = g
        let pa = g.attributes["position"]!, n = pa.count; var a = [Double](repeating: 0, count: n * 3); let v = V3()
        for i in 0..<n {
            v.fromBufferAttribute(pa, i).applyMatrix4(M); let t = pow(Swift.max(0, Swift.min(v.x / SPAN, 1.2)), 2)
            a[i * 3] = dir.x * t; a[i * 3 + 1] = dir.y * t; a[i * 3 + 2] = dir.z * t
        }
        g.setAttribute("aBd", BufferAttribute(a, 3))
        if let sm = me.material as? MeshStandardMaterial {
            let mt = sm.clone(); mt.onBeforeCompile = { sh in
                sh.uniforms["uWB"] = WBEND
                sh.vertexShader = "@attribute float3 aBd;\n" + sh.vertexShader.replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\ntransformed+=aBd*u.uWB;")
            }; me.material = mt
        }
    }
    w.userData["rid"] = rid
}
func gearAnim(_ dt: Double) {
    // 하중배수(양력/중량)만으로 구동: 저역필터 → 2차 스프링-댐퍼 → 끝단 상승량 A (곡선 휨)
    let h = Swift.min(dt, 0.05); st.gF = st.gF + ((st.dead ? 0 : st.gT) - st.gF) * Swift.min(1, dt * 2.5)
    let k = 90.0, c = 8.0; st.gv += ((st.gF - st.gl) * k - st.gv * c) * h; st.gl += st.gv * h; st.gl = cl(st.gl, -1.8, 4.5)
    let g = st.gl, gc = cl(g, 0, 1), droop = -(0.05 + 0.09 * cl(st.fuel / FMAX, 0, 1))
    // 끝단 상승량(반날개폭 8.8 기준): 1G 약 3%, 최대 하중(4G 전후)에서도 약 10% 정도만 휜다
    let A = droop + (0.26 - droop) * gc + 0.2 * cl(g - 1, 0, 3) + 0.06 * Swift.min(0, g)
    WBEND.value = A
    for w in wingG {
        w.rotation.z += (w.scale.x * 0.08 - w.rotation.z) * Swift.min(1, dt * 14)
        if let rd = w.userData["rid"] as? [RidRec] { for r in rd { let t = pow(Swift.min(r.x / 8.8, 1.2), 2); r.o.position.y = r.y + A * t } }
    }
    for e in engO { if e.g.parent === mdl, let by = e.by { e.g.position.y = by + A * pow(e.bx / 8.8, 2) } }
    do {
        let gu = gearU, rr = 1 - cl(st.gd, 0, 1)
        func sm(_ x0: Double) -> Double { let x = cl(x0, 0, 1); return x * x * (3 - 2 * x) }
        let op = sm(rr / 0.16) * (1 - sm((rr - 0.84) / 0.16)), spd = st.v.length(), wi = WIPER
        for d in gu.doors { d.g.rotation.z = d.sd * op * d.mx }
        if !st.air && !st.dead && st.brake != 0 && spd > 3 { st.bh = cl(st.bh + spd * dt * 0.004, 0, 1) }
        st.bh = cl(st.bh - st.bh * dt * 0.03, 0, 1)
        if let rot = gu.rot { rot.emissiveIntensity = st.bh * 1.8 }
        if !elec() && wi.on != 0 { wi.on = 0; WPM = 0; toast("전원 없음 — 와이퍼 정지", "w") }
        if elec() { wi.ph += dt * (wi.on != 0 ? (WPM == 2 ? 4.2 : 2.6) : 0); wi.a += ((wi.on != 0 ? 0.5 - 0.5 * cos(wi.ph) : 0) - wi.a) * Swift.min(1, dt * (wi.on != 0 ? 30 : 5)) }
        if let wp = fus.userData["wip"] as? [Object3D] { for q in wp { q.quaternion.setFromAxisAngle(q.userData["ax"] as! V3, (q.userData["sg"] as! Double) * wi.a * 1.15) } }
        if !st.air && !st.dead && st.brake != 0 && spd > 35 && random() < dt * 6 * cl((spd - 35) / 60, 0, 1) { tireSmoke(1, 0.5) }
    }
    let u = gearU, r = 1 - cl(st.gd, 0, 1)
    func sm0(_ x0: Double) -> Double { let x = cl(x0, 0, 1); return x * x * (3 - 2 * x) }
    let gp = sm0((r - 0.16) / 0.68)
    for q in u.rg { if q.main { q.g.rotation.z = -q.sx * 1.73 * gp; q.lg.position.x = q.x0 - q.sx * 0.3 * gp } else { q.g.rotation.x = -1.65 * gp } }
    u.rate = (!st.air && !st.dead) ? st.v.length() / (0.43 * mdl.scale.x) : u.rate * Swift.max(0, 1 - dt * (st.gd < 0.97 ? 3 : 0.35)); u.spin -= u.rate * dt
    for w in u.wh { w.rotation.x = u.spin }
}
/// ext/70-highspeed 가 감싸므로 호출은 flapHook 를 거친다 (원본의 window.flap 대응)
var flapHook: () -> Void = { flapBase() }
func flap() { flapHook() }
func flapBase() { if !st.dead { st.flap = Double((Int(st.flap) + 1) % 4) } }
let SPLN = ["수납", "1단 (1/3)", "2단 (2/3)", "3단 (전개)"]
var splStepHook: (Int) -> Void = { d in splStepBase(d) }
func splStep(_ d: Int) { splStepHook(d) }
func splStepBase(_ d: Int) {
    if st.dead { return }
    let n = Int(cl(Double(Int(st.spl) + d), 0, 3))
    if Double(n) == st.spl { toast("에어브레이크 " + SPLN[n] + (d > 0 ? " — 최대" : " — 이미 수납")); return }
    st.spl = Double(n); toast("에어브레이크 " + SPLN[n])
}
var splHook: () -> Void = { splBase() }
func spl() { splHook() }
func splBase() { if st.dead { return }; st.spl = Double((Int(st.spl) + 1) % 4); toast("에어브레이크 " + SPLN[Int(st.spl)]) }
var revHook: () -> Void = { revBase() }
func rev() { revHook() }
func revBase() { if st.air { toast("역추진은 지상에서만", "w"); return }; st.rev = Double(Int(st.rev) ^ 1); toast("역추진 " + (st.rev != 0 ? "ON (스로틀로 세기 조절)" : "OFF")) }
var trmHook: (Double) -> Void = { d in trmBase(d) }
func trm(_ d: Double) { trmHook(d) }
func trmBase(_ d: Double) { st.trim = cl(st.trim + d, -0.4, 0.4) }

protocol XZPos: AnyObject { var x: Double { get }; var z: Double { get } }
extension Gate: XZPos {}
extension Rwy: XZPos {}

/* 경로 링 (RR): 원본은 Mesh.userData.on / .d 를 쓰므로 같은 필드를 가진 기록 클래스로 감쌈 */
final class RRec { let m: Mesh; var d = V3(); var on = 0.0; init(_ m: Mesh) { self.m = m } }
var RR: [RRec] = []
var RRn = 0, RRd = -1.0
var NPL: [V3] = [], NPF: V3? = nil, RPt = 0.0, RPk = ""
final class DepT { var rw: Rwy? = nil, dz = -1.0, r: [Mesh] = [], u: Double? = nil, lk: Double? = nil, fr = 0.0 }
let DEP = DepT()
var RL: Line!
let CLR = 180.0
func core06_initRings() {
    for _ in 0..<30 {
        let m = Mesh(RingGeometry(38, 43, 36), MeshBasicMaterial(["color": 0x38bdf8, "transparent": true, "opacity": 0.4, "side": DoubleSide, "depthWrite": false, "fog": false]))
        m.visible = false; S.add(m); RR.append(RRec(m))
    }
    for _ in 0..<8 {
        let m = Mesh(RingGeometry(44, 48, 40), MeshBasicMaterial(["color": 0x38bdf8, "transparent": true, "opacity": 0.35, "side": DoubleSide, "depthWrite": false]))
        m.visible = false; m.frustumCulled = false; S.add(m); DEP.r.append(m)
    }
    let lg = BufferGeometry(); lg.setAttribute("position", BufferAttribute([Float](repeating: 0, count: 120), 3))
    RL = Line(lg, LineBasicMaterial(["color": 0x38bdf8, "transparent": true, "opacity": 0.55, "fog": false, "depthWrite": false])); RL.frustumCulled = false; RL.visible = false; S.add(RL)
}
func obsH(_ x: Double, _ z: Double) -> Double {
    var h = Swift.max(0, terrain(x, z)); if cityD(x, z) <= 0 { h = Swift.max(h, 320) }; return h
}
func planXZ(_ ax: Double, _ az: Double, _ bx: Double, _ bz: Double, _ a0: Double) -> [[Double]] {
    let X0 = -16000.0, Z0 = -24000.0, C = 500.0, NX = 66, NZ = 68, N = NX * NZ
    func gi(_ x: Double, _ z: Double) -> (Int, Int) { return (Int(cl(jsRound((x - X0) / C), 0, Double(NX - 1))), Int(cl(jsRound((z - Z0) / C), 0, Double(NZ - 1)))) }
    let (sx, sz) = gi(ax, az), (ex, ez) = gi(bx, bz), S0 = sz * NX + sx, E0 = ez * NX + ex
    var g = [Float](repeating: 1e9, count: N), par = [Int32](repeating: -1, count: N), dn = [UInt8](repeating: 0, count: N), H = [Float](repeating: -1, count: N)
    func hh(_ i: Int) -> Double {
        if H[i] < 0 {
            let x = X0 + Double(i % NX) * C, z = Z0 + Double(i / NX) * C
            H[i] = Float(Swift.max(obsH(x, z), obsH(x + 220, z + 220), obsH(x - 220, z - 220)))
        }
        return Double(H[i])
    }
    func cap(_ gd: Double) -> Double { return Swift.min(3000, a0 + 0.065 * gd + 250) }
    var hp: [(Double, Int)] = []
    func push(_ f: Double, _ i: Int) {
        hp.append((f, i)); var k = hp.count - 1
        while k > 0 { let q = (k - 1) >> 1; if hp[q].0 <= hp[k].0 { break }; hp.swapAt(q, k); k = q }
    }
    func pop() -> (Double, Int) {
        let t = hp[0], l = hp.removeLast()
        if !hp.isEmpty {
            hp[0] = l; var k = 0
            while true {
                let a = k * 2 + 1, b = a + 1; var m = k
                if a < hp.count && hp[a].0 < hp[m].0 { m = a }
                if b < hp.count && hp[b].0 < hp[m].0 { m = b }
                if m == k { break }
                hp.swapAt(m, k); k = m
            }
        }
        return t
    }
    g[S0] = 0; push(hypot(Double(sx - ex), Double(sz - ez), 0) * C, S0); var ok = false
    while !hp.isEmpty {
        let c = pop().1; if dn[c] != 0 { continue }; dn[c] = 1; if c == E0 { ok = true; break }
        let cx = c % NX, cz = c / NX
        for dx in -1...1 { for dz in -1...1 {
            if dx == 0 && dz == 0 { continue }
            let x = cx + dx, z = cz + dz; if x < 0 || z < 0 || x >= NX || z >= NZ { continue }
            let n = z * NX + x; if dn[n] != 0 { continue }
            let d = hypot(Double(dx), Double(dz), 0) * C, ng = Double(g[c]) + d, h = hh(n)
            if n != E0 && h + CLR + HG > cap(ng) { continue }
            let cost = Double(g[c]) + d * (1 + h / 500)
            if cost < Double(g[n]) { g[n] = Float(cost); par[n] = Int32(c); push(cost + hypot(Double(x - ex), Double(z - ez), 0) * C, n) }
        } }
    }
    if !ok { return [[ax, az], [bx, bz]] }
    var ids: [Int] = []; var c = E0; while c >= 0 { ids.append(c); c = Int(par[c]) }; ids.reverse()
    var pts: [[Double]] = ids.map { [X0 + Double($0 % NX) * C, Z0 + Double($0 / NX) * C] }; pts[0] = [ax, az]; pts[pts.count - 1] = [bx, bz]
    func clear(_ p: [Double], _ q: [Double], _ gd: Double) -> Bool {
        let L = hypot(q[0] - p[0], q[1] - p[1], 0), n = Int(ceil(L / 200))
        var k = 1
        while k < n { let u = Double(k) / Double(n), x = p[0] + (q[0] - p[0]) * u, z = p[1] + (q[1] - p[1]) * u; if obsH(x, z) + CLR + HG > cap(gd + L * u) { return false }; k += 1 }
        return true
    }
    var out: [[Double]] = [pts[0]]; var i = 0; var gd = 0.0
    while i < pts.count - 1 {
        var j = pts.count - 1; while j > i + 1 && !clear(pts[i], pts[j], gd) { j -= 1 }
        gd += hypot(pts[j][0] - pts[i][0], pts[j][1] - pts[i][1], 0); out.append(pts[j]); i = j
    }
    return out
}
/* 이륙 유도 링이 남아 있으면 그 끝점(+1칸)을 경로 시작점으로 → LNAV 경로가 링에서 이어짐 */
func depLead() -> (A: V3, y: Double)? {
    guard let rw = DEP.rw, DEP.fr != 0, DEP.u != nil else { return nil }
    let dz = DEP.dz, p = P.position; var m: Mesh? = nil
    for r in DEP.r { if r.visible { m = r } }
    guard let mm = m else { return nil }
    if abs(p.x - rw.x) > 2000 { return nil }
    let gs = hypot(st.v.x, st.v.z, 0); if gs > 20 && st.v.z * dz / gs < 0.5 { return nil }
    return (V3(rw.x, 0, mm.position.z + dz * 800), mm.position.y + 800 * 0.07)
}
final class ArcC { var sd: Double, C: [Double], th: Double, dl: Double, T: [Double], len: Double
    init(_ sd: Double, _ C: [Double], _ th: Double, _ dl: Double, _ T: [Double], _ len: Double) { self.sd = sd; self.C = C; self.th = th; self.dl = dl; self.T = T; self.len = len } }
struct PtS { var x: Double, z: Double, s: Double }
var routeSet: () -> Void = { routeSetBase() }   // 06-wx-path 가 감싼다
func routeSetBase() {
    if P == nil || st == nil { return }
    let d0 = RW[st.dep == nil ? CFG.dep : st.dep!]; let tOpt: Rwy? = st.tgt >= 0 && st.tgt < RW.count ? RW[st.tgt] : nil; RPt = performanceNow()
    if tOpt == nil || d0 === tOpt! || CFG.free { RR.forEach { $0.on = 0 }; RRn = 99; NPL = []; NPF = nil; return }
    let t = tOpt!
    let p = P.position, at = att(), gs = hypot(st.v.x, st.v.z, 0); var A: V3, a0: Double; var dv: V3? = nil
    if st.air {
        let dir = gs > 20 ? V3(st.v.x, 0, st.v.z).normalize() : V3(sin(at.hd / 57.2958), 0, -cos(at.hd / 57.2958)); A = p.clone().addScaledVector(dir, 1500); a0 = p.y; RPk = "A"; dv = dir.clone()
        if let dl = depLead() { A = dl.A; a0 = dl.y; dv = V3(0, 0, DEP.dz) }
    } else {
        let nth = at.hd < 90 || at.hd > 270, dz = nth ? -1.0 : 1.0; dv = V3(0, 0, dz); RPk = nth ? "N" : "S"
        /* 이륙 링 맨 끝(+800)에서 순항 링이 시작되도록 */
        let uP = (p.z - d0.z) * dz, same = DEP.rw != nil && DEP.rw!.x == d0.x && DEP.rw!.z == d0.z && DEP.u != nil, uE = (same ? DEP.u! : uP + minTO(d0, gs)) + 5600 + 800
        A = V3(d0.x, 0, d0.z + dz * uE); a0 = d0.el + HG + 22 + 5600 * 0.07 + 56
    }
    let fz = t.z + t.len / 2 - 300 + 8000, F = V3(t.x, t.el + HG + 8000 * 0.0524 + 30, fz), I = [t.x, fz + 5000]
    /* 최종 접근 정렬: 접선 진입 + 선회 호(필요하면 한 바퀴) — 불가능한 턴 제거 */
    let vr = cl(gs, 80, 130), Rt = Swift.min(3600, vr * vr / 4.5 * 1.15), Aa: [Double] = dv != nil ? [A.x + dv!.x * 2500, A.z + dv!.z * 2500] : [A.x, A.z]
    func cand(_ sd: Double) -> ArcC? {
        let C = [t.x + sd * Rt, I[1]], dx = Aa[0] - C[0], dz = Aa[1] - C[1], d = hypot(dx, dz, 0); if d <= Rt * 1.3 { return nil }
        let a1 = atan2(dz, dx), be = acos(Rt / d); var best: ArcC? = nil
        for sg in [-1.0, 1.0] {
            let th = a1 + sg * be, Tx = C[0] + Rt * cos(th), Tz = C[1] + Rt * sin(th), vx = -sd * sin(th), vz = sd * cos(th)
            let side1: Double = (Tx - Aa[0]) * vx
            let side2: Double = (Tz - Aa[1]) * vz
            if side1 + side2 > 0 {
                let thI = sd > 0 ? Double.pi : 0.0; var dl = ((thI - th) * sd).truncatingRemainder(dividingBy: 2 * Double.pi); if dl < 0 { dl += 2 * Double.pi }
                best = ArcC(sd, C, th, dl, [Tx, Tz], hypot(Tx - Aa[0], Tz - Aa[1], 0) + Rt * dl)
            }
        }
        return best
    }
    let c1 = cand(1), c2 = cand(-1); var arc: ArcC? = nil
    if let a = c1, let b = c2 { arc = b.len < a.len ? b : a } else { arc = c1 ?? c2 }
    var path: [[Double]] = [[A.x, A.z]]
    if dv != nil { path.append(contentsOf: planXZ(Aa[0], Aa[1], arc != nil ? arc!.T[0] : I[0], arc != nil ? arc!.T[1] : I[1], a0)) }
    else { path.append(contentsOf: planXZ(A.x, A.z, arc != nil ? arc!.T[0] : I[0], arc != nil ? arc!.T[1] : I[1], a0)) }
    if let arc = arc {
        let n = Swift.max(2, Int(ceil(arc.dl / 0.1)))
        for k in 1...n { let th = arc.th + arc.sd * arc.dl * Double(k) / Double(n); path.append([arc.C[0] + Rt * cos(th), arc.C[1] + Rt * sin(th)]) }
    } else { path[path.count - 1] = [I[0], I[1]] }
    path.append([F.x, F.z])
    var L = 0.0; var seg: [Double] = []
    for i in 1..<path.count { let d = hypot(path[i][0] - path[i - 1][0], path[i][1] - path[i - 1][1], 0); seg.append(d); L += d }
    let tail = hypot(F.x - I[0], F.z - I[1], 0), Larc = arc != nil ? arc!.dl * Rt : 0.0, L1 = L - tail - Larc, sp = Swift.max(3200, L1 / 9); var pts: [PtS] = []
    func at2(_ s: Double) -> [Double] {
        var a = s
        for i in 0..<seg.count {
            if a <= seg[i] || i == seg.count - 1 { let u = seg[i] != 0 ? Swift.min(1, a / seg[i]) : 0.0; return [path[i][0] + (path[i + 1][0] - path[i][0]) * u, path[i][1] + (path[i + 1][1] - path[i][1]) * u] }
            a -= seg[i]
        }
        return [path[path.count - 1][0], path[path.count - 1][1]]
    }
    /* 링 간격을 이어서: 이륙 링(800m) -> 1600 -> 2400 -> 순항 간격, 착륙 쪽은 순항 간격 -> 점점 좁혀 접근 링(800m)으로 */
    var ss: [Double] = []
    do { let GU = [1600.0, 2400.0]; var s0 = 0.0, k = 0; while s0 < L1 - sp * 0.5 { ss.append(s0); s0 += k < GU.count ? Swift.min(GU[k], sp) : sp; k += 1 } }
    if let arc = arc { _ = arc; let n = Swift.max(1, Int(jsRound(Larc / (Rt * 0.8)))); for j in 0..<n { ss.append(L1 + Larc * Double(j) / Double(n)) } }
    ss.append(contentsOf: [L1 + Larc, L1 + Larc + tail * 0.36, L1 + Larc + tail * 0.68, L1 + Larc + tail * 0.88, L])
    for s0 in ss { let q = at2(s0); pts.append(PtS(x: q[0], z: q[1], s: s0)) }
    let n = Swift.min(pts.count, RR.count), H0 = Swift.min(900, L * 0.1)
    if n < pts.count { let last = pts[pts.count - 1]; pts.replaceSubrange((n - 1)..<(n - 1 + pts.count - n), with: [last]) }
    var dn: [(s: Double, r: Double)] = []
    var s0 = 0.0
    while s0 <= L + 250 {
        let sc = Swift.min(L, s0), q = at2(sc), q2 = at2(Swift.min(L, sc + 60)), dx = q2[0] - q[0], dz = q2[1] - q[1], l0 = hypot(dx, dz, 0), l = l0 != 0 ? l0 : 1, nx = -dz / l, nzz = dx / l; var m = 0.0
        for o in [-350.0, -175, 0, 175, 350] { m = Swift.max(m, obsH(q[0] + nx * o, q[1] + nzz * o)) }
        dn.append((s: sc, r: m + CLR + HG)); s0 += 250
    }
    let req: [Double] = pts.map { q in var m = 0.0; for d in dn { if abs(d.s - q.s) <= sp * 0.6 && d.r > m { m = d.r } }; return m }
    var al: [Double] = []
    for (i, q) in pts.enumerated() {
        let u = q.s / L
        let b1: Double = a0 * (1 - u) + F.y * u
        let b2: Double = H0 * 4 * u * (1 - u)
        al.append(Swift.min(3500, Swift.max(req[i], b1 + b2)))
    }
    al[al.count - 1] = F.y
    var i = al.count - 2
    while i >= 0 { let ds = pts[i + 1].s - pts[i].s; al[i] = Swift.max(req[i], Swift.min(al[i], al[i + 1] + 0.045 * ds)); al[i] = Swift.max(al[i], al[i + 1] - 0.06 * ds); i -= 1 }
    al[0] = Swift.max(al[0], a0)
    NPL = pts.enumerated().map { (i, q) in V3(q.x, al[i], q.z) }; NPF = F
    for (i, m) in RR.enumerated() {
        if i < NPL.count {
            let p0 = NPL[i], a = NPL[Swift.max(0, i - 1)], b = NPL[Swift.min(NPL.count - 1, i + 1)], dir = b.clone().sub(a).normalize()
            m.m.position.copy(p0); m.m.lookAt(p0.clone().add(dir)); m.d.copy(dir); m.on = 1
        } else { m.on = 0 }
    }
    RRn = 0
}
func rpChk() {
    if st == nil || st.dead || CFG.free || P == nil || NPL.isEmpty || (ap != nil && ap.taOn != 0) { return }
    let n = performanceNow(); if n - RPt < 4000 { return }
    if !st.air { let h = att().hd, k = h < 90 || h > 270 ? "N" : "S"; if RPk != "" && RPk != k { routeSet() }; return }
    if RPk != "A" { routeSet(); return }
    if RRn >= NPL.count { return }
    let p = P.position; var b = 1e9
    var i = Swift.max(0, RRn - 1); while i < NPL.count { let q = NPL[i]; b = Swift.min(b, hypot(p.x - q.x, p.z - q.z, 0)); i += 1 }
    if b > 5000 { routeSet() }
}
var RRk = -1, RRb = 1e9, RRt = 0.0
func ringAdv(_ p: V3) {
    let gs = hypot(st.v.x, st.v.z, 0), n = performanceNow()
    while RRn < RR.count && RR[RRn].on != 0 {
        let m = RR[RRn], rel = p.clone().sub(m.m.position), dist = rel.length(), pass = rel.dot(m.d); var why = 0
        if pass > 0 { why = dist < 4500 ? 1 : 2 }
        else if st.air && gs > 25 {
            let hx = st.v.x / gs, hz = st.v.z / gs, beh = (m.m.position.x - p.x) * hx + (m.m.position.z - p.z) * hz < 0, Rt = gs * gs / 4.5
            if beh && dist < 2 * Rt + 800 { why = 3 }
            else { if RRk != RRn { RRk = RRn; RRb = dist; RRt = n } else if dist < RRb - 100 { RRb = dist; RRt = n } else if n - RRt > 15000 { why = 4 } }
        }
        if why == 0 { break }
        if why > 1 && RRn + 1 < NPL.count { toast("링을 놓칠 것 같아 → 다음 링으로 경로 변경", "w") }
        RRn += 1; RRk = -1
    }
}
/* 최소 이륙거리: 현재 속도에서 이륙 속도(양력=중량)까지 최대추력 가속 거리 + 회전·상승(약 4초) */
func minTO(_ rw: Rwy, _ v0: Double) -> Double {
    let m = EM + st.fuel + Double(Int(st.pax)) * 95, rho = 1.225 * exp(-Swift.max(rw.el, 0) / 8500), sr = rho / 1.225, fe = st.flap > 0 ? st.flap : 2.0, c0 = 0.2 + FL[Swift.min(3, Int(fe))], CLr = c0 + 5 * 0.15, vLO = Swift.max(VR, sqrt(2 * m * G / (rho * WA * CLr))), CD = CD0 + CDI * c0 * c0 * 0.69 + fe * 0.012 + 0.02
    var v = Swift.max(0, v0), x = 0.0
    var i = 0
    while i < 600 && v < vLO {
        let dt = 0.25, qd = 0.5 * rho * v * v, T = 2 * TT * pow(sr, 0.75) * (1 - TMK * Swift.min(v / 340.3, 0.85)), a = (T - qd * WA * CD) / m - 0.025 * G
        if a < 0.05 { break }
        v = Swift.min(vLO, v + a * dt); x += v * dt; i += 1
    }
    return Swift.max(150, x + vLO * 4)
}
var ringU: () -> Void = { ringUBase() }   // 06-wx-path 가 감싼다
func ringUBase() {
    rpChk(); let p = P.position, show = !CFG.free && (CFG.ring > 0 || (ap != nil && ap.nav != 0)) && !st.dead, rt = CFG.ring == 2 || (ap != nil && ap.nav != 0)
    do {
        let q = ils(), hl = !rt || RRn >= NPL.count || ap.appr != 0; var nx = true
        for (i, a) in APR.enumerated() { for m in a {
            let on = show && i == st.tgt && (m.userData["d"] as! Double) < q.d - 60 && q.d < 16000; m.visible = on
            if on { let f = nx && hl; if f { nx = false }; let mm = m.material as! MeshBasicMaterial; mm.color.setHex(f ? 0xfacc15 : 0x38bdf8); mm.opacity = f ? 0.85 : 0.35; m.scale.setScalar(1) }
        } }
    }
    do {
        let at = att(), gs0 = hypot(st.v.x, st.v.z, 0)
        if show && !st.air && st.landed == nil {
            let rw = rwAt(p.x, p.z, 200), dz0 = (at.hd < 90 || at.hd > 270) ? -1.0 : 1.0
            if rw !== DEP.rw || dz0 != DEP.dz || rw == nil { DEP.lk = nil }
            DEP.rw = rw; DEP.dz = dz0; DEP.fr = 0
            if let rw = rw {
                let uP = (p.z - rw.z) * dz0
                if DEP.lk == nil || gs0 < 2.5 { DEP.lk = uP + minTO(rw, gs0) }   /* 정지 중엔 계속 재계산, 구르기 시작하면 고정 */
                DEP.u = Swift.max(DEP.lk!, uP + 350 + gs0 * 2)                      /* 이륙 전 지점을 지나쳐도 항상 기체 앞에 링 */
            }
        }
        else if !show || DEP.rw == nil || !st.air || p.y - DEP.rw!.el > 900 || abs(p.x - DEP.rw!.x) > 3000 || abs(p.z - DEP.rw!.z) > DEP.rw!.len / 2 + 9000 { DEP.rw = nil; DEP.lk = nil; DEP.u = nil }
        else { DEP.fr = 1 }                                                     /* 이륙함 → 링 고정, DEP.u 갱신 중단 */
        let rw = DEP.rw, dz = DEP.dz; var nx = true
        for (i, m) in DEP.r.enumerated() {
            var vis = false
            if let rw = rw, let du = DEP.u { let s = Double(i) * 800; m.position.set(rw.x, rw.el + HG + 22 + s * 0.07, rw.z + dz * (du + s)); vis = (m.position.z - p.z) * dz > 60 }
            m.visible = vis
            if vis { let f = nx; nx = false; let mm = m.material as! MeshBasicMaterial; mm.color.setHex(f ? 0xfacc15 : 0x38bdf8); mm.opacity = f ? 0.85 : 0.35; m.scale.setScalar(1) }
        }
    }
    ringAdv(p)
    let depVis = DEP.r.contains { $0.visible }
    RRd = RRn < RR.count && RR[RRn].on != 0 ? p.distanceTo(RR[RRn].m.position) : -1
    for (i, m) in RR.enumerated() {
        let on = show && rt && m.on != 0 && i >= RRn; m.m.visible = on
        if on { let nx = i == RRn && !depVis; let mm = m.m.material as! MeshBasicMaterial; mm.color.setHex(nx ? 0xfacc15 : 0x38bdf8); mm.opacity = nx ? 0.85 : 0.32; m.m.scale.setScalar(1) }
    }
    do {
        let o2 = show && rt && RRn < NPL.count; RL.visible = o2
        if o2 {
            let pa = RL.geometry.attributes["position"]!; var k = 0
            pa.array[k] = Float(p.x); k += 1; pa.array[k] = Float(p.y); k += 1; pa.array[k] = Float(p.z); k += 1
            var i = RRn
            while i < NPL.count && k < 117 { pa.array[k] = Float(NPL[i].x); k += 1; pa.array[k] = Float(NPL[i].y); k += 1; pa.array[k] = Float(NPL[i].z); k += 1; i += 1 }
            RL.geometry.setDrawRange(0, k / 3); pa.needsUpdate = true
        }
    }
}
func cycDep() {
    let n = RW.count; CFG.dep = (CFG.dep + 1) % n; if !CFG.free && CFG.dst == CFG.dep { CFG.dst = (CFG.dst + 1) % n }
    toast("출발 공항 " + RW[CFG.dep].sn + " — 아래 시작 버튼으로 적용")
}
func cycDst() {
    let n = RW.count; CFG.fb = 0
    if CFG.free { CFG.free = false; CFG.dst = (CFG.dep + 1) % n } else { var d = CFG.dst + 1; if d == CFG.dep { d += 1 }; if d >= n { CFG.free = true } else { CFG.dst = d } }
    if !st.air && st.pax == 0 && st.hasTO == 0 { if !CFG.free { st.tgt = CFG.dst }; routeSet() }
    toast(CFG.free ? "자유 비행 — 링·목적지 없음" : "도착 공항 " + RW[CFG.dst].sn)
}
func freeT() {
    CFG.fb = 0; CFG.free = !CFG.free
    if CFG.free { toast("자유 비행 — 링·임무 없이 마음껏 날아", "g") }
    else { if CFG.dst == CFG.dep { CFG.dst = (CFG.dep + 1) % RW.count }; if st.pax == 0 { st.tgt = CFG.dst }; toast("도착 공항 " + RW[CFG.dst].sn + " — 링·임무 켜짐", "g") }
    routeSet()
}
func cycRing() { CFG.ring = (CFG.ring + 2) % 3; toast(["링 끔", "진입 링만", "경로 + 진입 링"][CFG.ring]) }
func cfgU() {
    BT.sd.textContent = "출발 공항: " + RW[CFG.dep].sn; BT.sa.textContent = "도착: " + (CFG.free ? "자유 비행" : RW[CFG.dst].sn); BT.sr.textContent = "링: " + ["끔", "진입만", "경로+진입"][CFG.ring]
    BT.ss.textContent = "시간 연동 " + (SKT.real != 0 ? "ON" : "OFF"); BT.ss.toggle("on", SKT.real != 0); BT.sf.textContent = "자유 비행 " + (CFG.free ? "ON" : "OFF"); BT.sf.toggle("on", CFG.free)
}

var CKP = -1; let CKN = ["이륙 전", "이륙", "상승", "순항", "하강", "착륙·접근", "착륙 후"]
func ckU() {
    let kt = st.ias * 1.944, alt = P.position.y, vy = st.v.y, th = st.thr, al = !DOM("al").textContent.isEmpty, e2 = (EW[0] > 0 && st.cut[0] == 0) || (EW[1] > 0 && st.cut[1] == 0), fl = !st.fsys || st.fuel > 2500, t0 = abs(st.trim) < 0.06, fo = st.flap == 1 || st.flap == 2
    let apOn = ap.on != 0
    let ph: Int
    if !st.air { ph = st.hasTO != 0 ? 6 : (th > 0.6 || kt > 40 ? 1 : 0) }
    else { ph = (ap.appr != 0 || (alt < 450 && st.hasTO != 0)) ? 5 : (alt > 900 && abs(vy) < 3.5 ? 3 : (vy < -3.5 ? 4 : 2)) }
    let v = CKP < 0 ? ph : CKP
    let all: [[(String, Bool)]] = [
        [("엔진 2기 가동", e2), ("연료 충분", fl), ("플랩 1~2", fo), ("트림 중립", t0), ("스포일러 수납", st.spl == 0), ("승객 탑승", st.pax > 0), ("브레이크 해제", st.brake == 0)],
        [("이륙 추력", th > 0.85), ("브레이크 해제", st.brake == 0), ("플랩 1~2", fo), ("140kt 이상 (로테이션)", kt >= 140), ("상승률 양(+)", st.air && vy > 1.5), ("기어 올림", st.air && st.gt == 0)],
        [("기어 올림", st.gt == 0), ("플랩 수납", st.flap == 0), ("스포일러 수납", st.spl == 0), ("상승 속도 200~290kt", kt >= 200 && kt <= 290), ("오토파일럿 사용", apOn)],
        [("순항 고도 유지", alt > 900 && abs(vy) < 3.5), ("순항 속도 220~300kt", kt >= 220 && kt <= 300), ("기어·플랩·스포일러 수납", st.gt == 0 && st.flap == 0 && st.spl == 0), ("오토파일럿 ON", apOn), ("엔진 2기 정상", e2), ("연료 확인", fl), ("경고 없음", !al), ("트림 중립", t0)],
        [("하강률 적정 (3~14 m/s)", vy < -3 && vy > -14), ("속도 260kt 이하", kt <= 260), ("오토파일럿 ON", apOn), ("스포일러 수납", st.spl == 0), ("플랩 0~1", st.flap <= 1)],
        [("기어 내림", st.gt != 0), ("플랩 2 이상", st.flap >= 2), ("속도 160kt 이하", kt <= 160), ("스포일러 수납", st.spl == 0), ("엔진 2기 정상", e2)],
        [("스포일러 수납", st.spl == 0), ("플랩 수납", st.flap == 0), ("저속 (25kt 이하)", kt <= 25), ("승객 하차 완료", st.pax == 0)]]
    let C = all[v]
    var html = "<b>" + CKN[v] + " 체크리스트</b> <small style=\"color:#9bb8c9\">" + String(C.filter { $0.1 }.count) + "/" + String(C.count) + " · " + (CKP < 0 ? "자동" : "수동") + " (탭: 단계 변경)</small>"
    html += C.map { "<div style=\"color:" + ($0.1 ? "#3ddc84" : "#ffb020") + "\">" + ($0.1 ? "[x] " : "[ ] ") + $0.0 + "</div>" }.joined()
    DOM("ck").innerHTML = html
}

final class APUT { var b1 = 0, b2 = 0, am = 0, `as` = 0, n = 0.0, bl = 0, ag = 0 }
let APU = APUT()
// 활주로 시작: 전원·부팅·엔진 2기·이륙 설정까지 끝난 상태 (브레이크만 걸려 있음)
func readyRwy() {
    APU.b1 = 1; APU.b2 = 1; APU.am = 0; APU.as = 0; APU.bl = 0; APU.ag = 0; APU.n = 0; st.cut = [0, 0]; st.n1 = [0.2, 0.2]; st.thr = 0; st.flap = 1; st.fp = 1; st.trim = 0; st.spl = 0; st.sp = 0; st.rev = 0; st.gt = 1; st.gd = 1; st.brake = 1; LSW.auto = 1
    PWR.on = 1; PWR.t = 10; PWR.ok = 1; PWR.bt = -1
}
func apuReset(_ air: Bool) { APU.b1 = air ? 1 : 0; APU.b2 = air ? 1 : 0; APU.am = 0; APU.as = 0; APU.bl = 0; APU.ag = 0; APU.n = 0 }
func apuOk() -> Bool { return APU.am != 0 && APU.n >= 1 }
func bat() -> Bool { return APU.b1 != 0 || APU.b2 != 0 }
func gpuOk() -> Bool { return GPS.ph == 2 }
func elec() -> Bool { return bat() || gpuOk() } // 기체 전원: 배터리 1·2 중 하나라도 켜져 있어야 객실등·외부등·와이퍼 작동
func apuTick(_ dt: Double) {
    if st == nil || st.fuel.isNaN { return }
    if APU.am != 0 && st.fuel > 0 { if APU.as != 0 { APU.n = Swift.min(1, APU.n + dt / 9); if APU.n >= 1 { APU.as = 0; toast("APU AVAIL — 이제 APU BLEED를 켜세요", "g") } } }
    else { APU.as = 0; APU.n = Swift.max(0, APU.n - dt / 7) }
    if APU.am == 0 && APU.n <= 0 { APU.bl = 0; APU.ag = 0 }
}
var engSetHook: (Int, Bool) -> Void = { i, on in engSetBase(i, on) }
func engSet(_ i: Int, _ on: Bool) { engSetHook(i, on) }
func engSetBase(_ i: Int, _ on: Bool) {
    if ENBK[i] == 0 { return }
    if ew(i) == 0 || st.edead[i] != 0 { toast("엔진" + String(i + 1) + " 파손 — 사용 불가", "w"); return }
    if st.man == nil { st.man = [0, 0] }; st.man![i] = on ? 0 : 1; if on && st.hnd != nil { st.hnd![i] = 0 }
    if on {
        let ckv = cm == 1 && !st.dead
        if !ckv && !st.air && !bat() { APU.b1 = 1; APU.b2 = 1 }
        if !st.air && ckv && !(st.cut[1 - i] == 0 || (apuOk() && APU.bl != 0)) { toast("엔진 시동엔 블리드 공기가 필요해요 — APU 시동 → APU BLEED (상단 가이드 버튼)", "w"); return }
        if st.fire[i] > 0 { toast("엔진" + String(i + 1) + " 화재 중 — 시동 불가", "w"); return }
        if st.fsys && st.fuel <= 0 { toast("연료 없음 — 시동 불가", "w"); return }
        st.cut[i] = 0; toast("엔진" + String(i + 1) + " 시동", "g")
    } else { st.cut[i] = 1; toast("엔진" + String(i + 1) + " 정지") }
}
var engTHook: (Int) -> Void = { i in engTBase(i) }
func engT(_ i: Int) { engTHook(i) }
func engTBase(_ i: Int) {
    if st.dead || st.ej { return }
    if i < 2 { engSet(i, st.cut[i] != 0) } else { let on = st.cut[0] != 0 && st.cut[1] != 0; engSet(0, on); engSet(1, on) }
}
var fuelTHook: () -> Void = { fuelTBase() }
func fuelT() { fuelTHook() }
func fuelTBase() {
    if st.dead { return }
    st.fsys = !st.fsys; FS = st.fsys ? 1 : 0; toast(st.fsys ? "연료 시스템 ON — 연료 소모 · 연료 구역(주황 기둥)에서 충전" : "연료 시스템 OFF — 연료 무한", st.fsys ? "g" : "w")
}
/// ext/76-paxdiversion 이 감싸므로 호출은 misHook 를 거친다 (원본의 window.mis 대응)
var misHook: (Double) -> Void = { misBase($0) }
func mis(_ dt: Double) { misHook(dt) }
func misBase(_ dt: Double) {
    apuTick(dt); if st.dead || st.ej { return }
    let p = P.position, sp = st.v.length(), gnd = !st.air && sp < 3
    if let b = BK, b.on != 0, st.pax == 0 { _ = b; BK = nil }
    if CFG.fb != 0 && BK == nil && st.pax == 0 { CFG.fb = 0; CFG.free = true; routeSet(); toast("자유 비행으로 돌아왔어요", "g") }
    st.bw = 0
    if st.pax == 0 {
        let g: Gate? = gnd && !CFG.free ? GA.first(where: { bkOK($0) && hypot(p.x - $0.x, p.z - $0.z, 0) < $0.r }) : nil
        if let g = g {
            if st.bd == 0 { st.bn = jsRound(rnd(PXL, PXH)) }
            let rdy = g.cur >= 0.98
            if rdy && st.bok == 0 && st.bd == 0 && st.pb == nil && (CLN.ph < 0 || CLN.ph == 5) { st.bw = 1 }
            if rdy && st.bok != 0 { st.bd = Swift.min(1, st.bd + dt / pxT(st.bn)) } else { st.bd = 0 }
            if st.bd >= 1 {
                st.pax = st.bn; st.bd = 0; st.bok = 0; let k = BK!.tg; st.dep = g.i; st.tgt = k; st.tg = BK!.tgg; BK!.on = 1; routeSet()
                toast("승객 " + jsNumberString(st.pax) + "명 탑승 완료! 목적지 " + RW[k].sn, "g")
            }
        } else { st.bok = 0; st.bd = Swift.max(0, st.bd - dt * 0.5) }
    }
    else if gnd && !CFG.free {
        let tg = tgGate()
        if let tg = tg, st.gate === tg, st.pb == nil, tg.cur >= 0.98 {
            st.bd = Swift.min(1, st.bd + dt / pxT(st.pax))
            if st.bd >= 1 {
                let di = st.dep ?? CFG.dep
                let fare = jsRound(st.pax * (40 + hypot(RW[di].x - RW[st.tgt].x, RW[di].z - RW[st.tgt].z, 0) / 1000 * 6) * (apD(di).fm + apD(st.tgt).fm) / 2)
                let gf = jsRound(apD(st.tgt).fee * 0.45), sf = jsRound(st.pax * 7 + (apD(st.tgt).big ? 450 : 180))
                MONEY -= gf + sf; LED.gate += gf; LED.svc += sf; MONEY += fare; TOT[0] += 1; TOT[1] += st.pax
                let rw = RW[st.tgt]
                let m = "승객 " + jsNumberString(st.pax) + "명이 " + rw.sn + " 게이트 " + tg.n + "에 안전하게 도착! 하차 완료 +$" + toLocale(fare) + " · 게이트료 -$" + toLocale(gf) + " · 서비스료 -$" + toLocale(sf) + " (잔액 $" + toLocale(MONEY) + " · 누적 " + jsNumberString(TOT[0]) + "회 · " + jsNumberString(TOT[1]) + "명)"
                sv(); if let l = st.landed, !l.shown { l.d += " " + m }
                toast("" + m, "g"); settle(di, st.tgt, st.pax, fare)
                let pn = st.pax, ti = st.tgt; st.pax = 0; st.bd = 0; BK = nil; svcStart?(pn, ti)
            }
        } else if st.bd > 0 { st.bd = Swift.max(0, st.bd - dt * 0.5) }
    }
}
var settle: (Int, Int, Double, Double) -> Void = { a, b, pax, fare in settleBase(a, b, pax, fare) }   // ext 가 감싼다
func settleBase(_ a: Int, _ b: Int, _ pax: Double, _ fare: Double) {
    let f = LED.fuel, l = LED.fee, g = LED.gate, v = LED.svc, n = fare - f - l - g - v
    func F(_ v: Double) -> String { return "$" + toLocale(abs(v)) }
    var h = "<h3>" + RW[a].sn + " → " + RW[b].sn + " 정산</h3>"
    h += "<div class=\"r\"><span>운임 수입 (" + jsNumberString(pax) + "명)</span><b class=\"p\">+" + F(fare) + "</b></div>"
    h += "<div class=\"r\"><span>연료비</span><b class=\"m\">−" + F(f) + "</b></div>"
    h += "<div class=\"r\"><span>착륙료</span><b class=\"m\">−" + F(l) + "</b></div>"
    h += "<div class=\"r\"><span>게이트료</span><b class=\"m\">−" + F(g) + "</b></div>"
    h += "<div class=\"r\"><span>서비스료 (지상조업·푸시백)</span><b class=\"m\">−" + F(v) + "</b></div>"
    h += "<div class=\"r t\"><span>순이익</span><b class=\"" + (n < 0 ? "m" : "p") + "\">" + (n < 0 ? "−" : "+") + F(n) + "</b></div>"
    h += "<div class=\"r\"><span>잔액</span><b class=\"" + (MONEY < 0 ? "m" : "") + "\">" + (MONEY < 0 ? "−" : "") + F(MONEY) + "</b></div>" + (MONEY < 0 ? "<div class=\"w\">잔액이 마이너스예요</div>" : "")
    DOM("stb").innerHTML = h
    LED.fuel = 0; LED.fee = 0; LED.gate = 0; LED.svc = 0; DOM("stl").style["display"] = "flex"
}
func mi() {
    if CFG.free { DOM("mi").style["display"] = "none"; return }
    DOM("mi").style["display"] = ""; let p = P.position
    func D(_ d: Double) -> String { return d >= 1000 ? toFixed(d / 1000, 1) + "km" : jsNumberString(jsRound(d)) + "m" }
    func nr<T>(_ L: [T], _ pos: (T) -> (Double, Double)) -> (T?, Double) {
        var b: T? = nil; var bd = 1e9
        for q in L { let c = pos(q); let d = hypot(p.x - c.0, p.z - c.1, 0); if d < bd { bd = d; b = q } }
        return (b, bd)
    }
    var s = ""
    if st.pax != 0 {
        let b = brgTo()
        s = "<b>승객 " + jsNumberString(st.pax) + "명 → " + RW[st.tgt].sn + "</b> " + D(b.d)
        if let tg = tgGate() {
            s += "<small>도착 게이트 " + tg.n + " — 유도로로 이동해 정지선에 접현하면 하차</small>" + (st.bd > 0 ? "<div class=\"bar\"><i style=\"width:" + jsNumberString(jsRound(st.bd * 100)) + "%\"></i></div>" : "")
        } else { s += "<small>목적지 공항에 착륙</small>" }
    }
    else if st.bw != 0 { s = "<b>탑승교 접속 완료</b><small>아래 버튼을 누르면 승객이 탑승해요</small>" }
    else if st.bd > 0 { s = "<b>탑승 중 " + jsNumberString(jsRound(st.bd * st.bn)) + " / " + jsNumberString(st.bn) + "명</b><div class=\"bar\"><i style=\"width:" + jsNumberString(jsRound(st.bd * 100)) + "%\"></i></div><small>정지 상태를 유지해</small>" }
    else if BK == nil { s = "<b>예약 없음</b><small>패드(예약)에서 항공편을 예약해야 탑승할 수 있어요</small>" }
    else {
        let bk = BK!, g = bkTarget()!, d = hypot(p.x - g.x, p.z - g.z, 0), bg = jsMod(atan2(g.x - p.x, -(g.z - p.z)) * 57.2958 + 360, 360)
        let nG = nr(GS, { ($0.x, $0.z) }), here = nG.0 != nil && nG.0!.i == bk.dep && nG.1 < 2500
        var num = String(Int(jsMod(jsRound(bg), 360))); while num.count < 3 { num = "0" + num }
        s = "<b>예약 " + bk.no + " · " + RW[bk.dep].sn + (bk.gt != nil ? " 게이트 " + bk.gt!.n : "") + "</b> " + D(d) + " · " + num + "°<small>" + (here ? (bk.gt != nil ? "게이트 " + bk.gt!.n + " 청록 기둥 안에서 멈추면 탑승" : "청록 기둥 안에서 멈추면 탑승") : "예약한 출발 공항까지 직접 이동하세요 (순간이동 없음)") + "</small>"
    }
    if st.pax == 0 && st.gate != nil && st.gate!.cur < 0.98 && st.pb == nil { s = "<b>탑승교 접속 중 " + jsNumberString(jsRound(st.gate!.cur * 100)) + "%</b><small>접속이 끝나면 탑승 승인 버튼이 나와요</small>" }
    if RRd > 0 && !CFG.free && (CFG.ring == 2 || ap.nav != 0) { s += "<small style=\"color:#facc15\">◎ 다음 링 " + D(RRd) + "</small>" }
    if st.fsys {
        if let fo = FO { s += "<small style=\"color:#fb923c\">연료 보급 " + (fo.ph == 2 ? "중 " : "준비 ") + jsNumberString(jsRound(st.fuel / FMAX * 100)) + "% / 한도 " + jsNumberString(FLIM) + "%</small>" }
        else if false { let fpd = 0.0; s += "<small style=\"color:#fb923c\">충전 중 " + jsNumberString(jsRound(st.fuel / FMAX * 100)) + "% · $" + toFixed(fpd, 2) + "/kg</small>" }
        else if st.fuel < FMAX * 0.45 {
            let (f, d) = nr(FZ, { ($0.x, $0.z) })
            if let f = f { s += "<small style=\"color:#fb923c\">연료 구역 " + RW[f.i].sn + " " + D(d) + " · $" + toFixed(fuelP(f.i), 2) + "/kg</small>" }
        }
    }
    if let pb = st.pb { s += "<small>푸시백 중 " + jsNumberString(Swift.max(0, jsRound(pb.d))) + " / " + jsNumberString(jsRound(pb.g.pbL)) + "m</small>" }
    else if st.gate != nil { s += "<small>터그 트럭 대기 — T 키 / 푸시백 버튼 · 연료 버튼에서 연료차 호출</small>" }
    if TOT[0] != 0 { s += "<small>누적 " + jsNumberString(TOT[0]) + "회 · " + jsNumberString(TOT[1]) + "명</small>" }
    DOM("miT").innerHTML = s; DOM("miBd").style["display"] = st.bw != 0 && st.pax == 0 ? "" : "none"
}
func core06_initMi() {
    let b = DOM("miBd"); b.onclick = { _ in if st != nil && st.bw != 0 { st.bok = 1; st.bw = 0; toast("탑승 승인 — 승객이 탑승 중", "g") } }
}

final class SkyK { let top: [Double], mid: [Double], hor: [Double], sc: [Double], sun: [Double], n: Double, lp: [Double]
    init(_ top: [Double], _ mid: [Double], _ hor: [Double], _ sc: [Double], _ sun: [Double], _ n: Double, _ lp: [Double]) { self.top = top; self.mid = mid; self.hor = hor; self.sc = sc; self.sun = sun; self.n = n; self.lp = lp }
    func arr(_ f: String) -> [Double] { switch f { case "top": return top; case "mid": return mid; case "hor": return hor; default: return sc } } }
let SKY: [SkyK] = [
    SkyK([0.1, 0.33, 0.66], [0.34, 0.6, 0.88], [0.77, 0.89, 0.96], [1, 0.93, 0.78], [0.35, 0.84, 0.28], 0, [500, 1200, 400]),
    SkyK([0.1, 0.17, 0.38], [0.52, 0.42, 0.55], [0.91, 0.64, 0.48], [1, 0.5, 0.22], [0.72, 0.17, 0.45], 0.3, [1500, 260, 900]),
    SkyK([0.005, 0.01, 0.04], [0.02, 0.04, 0.1], [0.043, 0.082, 0.15], [0.35, 0.4, 0.6], [-0.4, 0.55, 0.3], 1, [-300, 600, 200])]
func domeV(_ k: String) -> Vector3 { return domeU[k]!.vec3! }
var setSkyHook: (Int) -> Void = { setSkyBase($0) }
func setSky(_ t: Int) { setSkyHook(t) }
func setSkyBase(_ t: Int) {
    let k = SKY[t]
    domeV("top").set(k.top[0], k.top[1], k.top[2]); domeV("mid").set(k.mid[0], k.mid[1], k.mid[2]); domeV("hor").set(k.hor[0], k.hor[1], k.hor[2]); domeV("sunCol").set(k.sc[0], k.sc[1], k.sc[2]); domeV("sun").set(k.sun[0], k.sun[1], k.sun[2]); domeU["night"]!.value = k.n
    SUND.set(k.sun[0], k.sun[1], k.sun[2]).normalize(); sunL.position.copy(SUND).multiplyScalar(1800)
}
var tod = 0
var NI = 0.0
final class SktT { var real = 1, h = 12.0, k = 0, t = -99999.0, i = 0 }
let SKT = SktT()
func planeEnv(_ k: Int) {
    P.traverse { o in
        if let me = o as? Mesh, let m = me.material as? MeshStandardMaterial {
            m.envMapIntensity = [1.15, 0.7, 0.18][k] * envK(); if m.name == "win" { m.emissive.setHex(k == 2 ? 0xd0b070 : 0x333333) }
        }
    }
}
var skyHook: () -> Void = { skyBase() }
func sky() { skyHook() }
func skyBase() {
    tod = (tod + 1) % 3; SKT.real = 0; NI = [0, 0.4, 1][tod]
    for m in cityM { (m as! MeshStandardMaterial).emissiveIntensity = [0, 0.35, 1][tod] }
    planeEnv(tod)
    let f = [0xc4e2f5, 0xe8a47a, 0x0b1526][tod]; S.fog!.color.setHex(f); (S.background as! Color).setHex(f); setSky(tod); cloudTint(tod)
    sunL.intensity = [2.15, 1.3, 0.12][tod]; hemi.intensity = [0.7, 0.45, 0.12][tod]; R.toneMappingExposure = [1.12, 1, 0.8][tod]; sunL.color.setHex([0xfff3dc, 0xff9a55, 0x8fa8ff][tod])
}
var skyTimeHook: (Double) -> Void = { skyTimeBase($0) }
func skyTime(_ h0: Double) { skyTimeHook(h0) }
func skyTimeBase(_ h0: Double) {
    let h = jsMod(jsMod(h0, 24) + 24, 24); SKT.h = h; let a = Double.pi * (h - 6) / 12, e = sin(a); var w: [Double]
    if e > 0.35 { w = [1, 0, 0] } else if e > 0 { w = [e / 0.35, 1 - e / 0.35, 0] } else if e > -0.2 { w = [0, 1 + e / 0.2, -e / 0.2] } else { w = [0, 0, 1] }
    func mx(_ f: String) -> [Double] { return [0, 1, 2].map { j in SKY[0].arr(f)[j] * w[0] + SKY[1].arr(f)[j] * w[1] + SKY[2].arr(f)[j] * w[2] } }
    func dt(_ q: [Double]) -> Double { return q[0] * w[0] + q[1] * w[1] + q[2] * w[2] }
    let top = mx("top"), mid = mx("mid"), hor = mx("hor"), sc = mx("sc")
    domeV("top").set(top[0], top[1], top[2]); domeV("mid").set(mid[0], mid[1], mid[2]); domeV("hor").set(hor[0], hor[1], hor[2]); domeV("sunCol").set(sc[0], sc[1], sc[2]); domeU["night"]!.value = dt([0, 0.3, 1])
    let sv = [cos(a) * 0.9, Swift.max(sin(a) * 0.85, 0) + 0.05, 0.28], ns = SKY[2].sun, sn = [0, 1, 2].map { j in sv[j] * (1 - w[2]) + ns[j] * w[2]}
    domeV("sun").set(sn[0], sn[1], sn[2]); SUND.set(sn[0], sn[1], sn[2]).normalize(); sunL.position.copy(SUND).multiplyScalar(1800)
    for m in cityM { (m as! MeshStandardMaterial).emissiveIntensity = dt([0, 0.35, 1]) }; NI = dt([0, 0.4, 1])
    func cm3(_ x: Int, _ y: Int, _ z: Int) -> Color { return Color(x).multiplyScalar(w[0]).add(Color(y).multiplyScalar(w[1])).add(Color(z).multiplyScalar(w[2])) }
    let fc = cm3(0xc4e2f5, 0xe8a47a, 0x0b1526); S.fog!.color.copy(fc); (S.background as! Color).copy(fc)
    sunL.intensity = dt([2.15, 1.3, 0.12]); hemi.intensity = dt([0.7, 0.45, 0.12]); R.toneMappingExposure = dt([1.12, 1, 0.8]); sunL.color.copy(cm3(0xfff3dc, 0xff9a55, 0x8fa8ff))
    let k = w[0] >= w[1] && w[0] >= w[2] ? 0 : (w[1] >= w[2] ? 1 : 2)
    if k != SKT.k || SKT.i == 0 { SKT.i = 1; SKT.k = k; tod = k; planeEnv(k); cloudTint(k) }
}
func skySyncT() { SKT.real ^= 1; SKT.t = 0; toast(SKT.real != 0 ? "실제 시각에 맞춰 하늘이 바뀌어" : "시간 연동 OFF", SKT.real != 0 ? "g" : "") }
func skyHr(_ d: Double) {
    SKT.real = 0; skyTime(SKT.h + d); var n = String(Int(floor(SKT.h))); while n.count < 2 { n = "0" + n }; toast("하늘 시각 " + n + ":00")
}
/// ext/74b-autobrake 가 감싸므로 호출은 brkHook 를 거친다 (원본의 window.brk 대응)
var brkHook: () -> Void = { brkBase() }
func brk() { brkHook() }
func brkBase() { st.brake = Double(Int(st.brake) ^ 1) }
var asstHook: () -> Void = { asstBase() }
func asst() { asstHook() }
func asstBase() { st.assist = Double(Int(st.assist) ^ 1); toast("안정화 보조 " + (st.assist != 0 ? "ON" : "OFF")) }
func camN() {
    if fc != 0 { fcT(); return }
    cm = Double((Int(cm) + 1) % 3); toast(["3인칭 추적", "조종석", "궤도 (자이로=기체 조종, 드래그=시점 회전)"][Int(cm)])
}
var apOffHook: (String) -> Void = { m in apOffBase(m) }
func apOff(_ m: String) { apOffHook(m) }
func apOffBase(_ m: String) { ap.on = 0; ap.appr = 0; ap.nav = 0; ap.gy = 0; gyro.ready = false; toast(m, "w") }
var apTHook: () -> Void = { apTBase() }
func apT() { apTHook() }
func apTBase() {
    if st.dead || st.ej { return }
    if ap.on == 0 && !st.air { toast("오토파일럿은 이륙 후에만 켤 수 있다", "w"); return }
    ap.on = Double(Int(ap.on) ^ 1); ap.appr = 0; ap.nav = 0; ap.gy = 0; st.ps = nil; st.sa = 0; if ap.on == 0 { gyro.ready = false }
    if ap.on != 0 {
        let a = att(); ap.hdgT = jsMod(jsRound(a.hd / 5) * 5, 360); ap.altT = jsRound(P.position.y * 3.281 / 100) * 100 / 3.281; ap.spdT = Swift.max(60, jsRound(st.ias * 1.944 / 5) * 5 / 1.944); ap.i = 0; ap.vsOn = 0; ap.exp = 0; ap.ch = 1
        toast("AP ON — 고도/방향/속도 유지", "g")
    } else { toast("AP OFF") }
}
var apAdjHook: (String, Double) -> Void = { k, d in apAdjBase(k, d) }
func apAdj(_ k: String, _ d: Double) { apAdjHook(k, d) }
func apAdjBase(_ k: String, _ d: Double) {
    if ap.appr != 0 { toast("APPR 중에는 목표값 변경 불가 — 접근 모드를 먼저 해제해", "w"); return }
    if k == "a" { ap.altT = Swift.max(0, ap.altT + d / 3.281) }
    else if k == "h" { ap.hdgT = jsMod(ap.hdgT + d + 360, 360); if ap.nav != 0 { ap.nav = 0; toast("LNAV 해제 — 수동 방향") } }
    else if k == "v" { ap.vsOn = 1; ap.vsSel = cl(ap.vsSel + d / 196.85, -12, 12) }
    else { ap.spdT = Swift.max(60, ap.spdT + d / 1.944) }
    if ap.on == 0 { toast("목표값 변경 (AP 켤 때 현재 값으로 다시 맞춰짐)") }
}
/* PAPI: 활주로 쪽 등부터 3.5° / 3.17° / 2.83° / 2.5° 기준. 기준보다 높으면 흰색, 낮으면 빨간색 → 흰2+빨강2 = 정상(3°) */
let PAPI_TH = [3.5, 3.17, 2.83, 2.5]
func papiTick() {
    if st.dead { return }
    let p = P.position
    for u in PAPI {
        let q = u.m.position, dz = p.z - q.z, hd = hypot(p.x - q.x, dz, 0); var w = u.i < 2, sc = 1.0
        if dz > 20 && hd < 16000 && st.air { w = atan2(p.y - q.y, hd) * 57.2958 > PAPI_TH[u.i]; sc = cl(hd / 700, 1, 8) }
        if w != u.w { u.w = w; (u.m.material as! MeshBasicMaterial).color.setHex(w ? 0xffffff : 0xff2222) }
        if abs(sc - u.s) > 0.05 { u.s = sc; u.m.scale.setScalar(sc) }
    }
}
struct IlsR { var rw: Rwy, d: Double, x: Double, h: Double, gs: Double }
func ils() -> IlsR {
    let rw = RW[st.tgt], d = P.position.z - (rw.z + rw.len / 2 - 300), x = P.position.x - rw.x, h = P.position.y - rw.el - HG
    return IlsR(rw: rw, d: d, x: x, h: h, gs: Swift.max(0, d) * 0.0524)
}
func icpNeed(_ x: Double, _ hd: Double) -> Double {
    let a = abs(x), k = a > 1000 ? 5370 + (a - 1000) * 1.73 : 1910 * log(Swift.max(a, 60) / 60)
    return k * 1.15 + abs(hd) * 20
}

func apprOK() -> String {
    let q = ils(), hd = jsMod(att().hd + 180, 360) - 180
    if !st.air || q.d < 1500 || q.d > 14000 || abs(hd) > 80 { return "ILS 포착 불가: 활주로 남쪽 1.5~14km, 활주로 방향으로 접근해" }
    if q.d - 1800 < icpNeed(q.x, hd) { return "ILS 포착 불가: 중심선에서 너무 멀어 — 정렬 후 다시 (LNAV 경로를 따르면 자동으로 맞춰줘)" }
    var d = 1500.0
    while d <= Swift.min(q.d, 14000) { if obsH(q.rw.x, q.rw.z + q.rw.len / 2 - 300 + d) + 60 + HG > q.rw.el + HG + d * 0.0524 { return "ILS 불가: 진입 경로에 지형·장애물" }; d += 500 }
    return ""
}
var apprHook: () -> Void = { apprBase() }
func appr() { apprHook() }
func apprBase() {
    if st.dead || st.ej { return }
    if ap.appr != 0 { ap.appr = 0; ap.on = 0; gyro.ready = false; toast("접근 모드 해제"); return }
    let w = apprOK(); if !w.isEmpty { toast(w, "w"); return }
    ap.on = 1; ap.appr = 1; ap.nav = 0; ap.taOn = 0; ap.taH = nil; ap.i = 0; ap.gy = 0; ap.xi = 0; ap.gi = 0; st.ps = nil; st.sa = 0; st.trim = 0; st.spl = 0; st.gt = 1; st.flap = 3
    toast("APPR: ILS 자동착륙 — 중앙선 자동 포착", "g")
}
var goAroundHook: (String) -> Void = { why in goAroundBase(why) }
func goAround(_ why: String) { goAroundHook(why) }
func goAroundBase(_ why: String) {
    st.gt = 0; st.flap = Swift.min(st.flap, 1); st.thr = 1; ap.spdT = 100; ap.i = 0; ap.taOn = 0; ap.taH = nil; ap.gaN = ap.gaN + 1
    if !CFG.free && ap.gaN < 2 { ap.nav = 1; routeSet(); toast(why + " — 경로를 다시 잡고 한 번 더 진입해요", "w") }
    else { ap.nav = 0; ap.navArm = 0; toast(why + (CFG.free ? "" : " · 두 번째라 자동 재접근을 멈춰요. 고도 유지 중 — LNAV를 다시 켜거나 수동 착륙하세요"), "w") }
}
func autoLand() {
    if st == nil || st.dead || st.ej { return }
    if !st.air { toast("자동 착륙은 이륙한 뒤에 쓸 수 있어요", "w"); return }
    if ap.appr != 0 { toast("이미 자동 착륙 중이에요"); return }
    let old = st.tgt, keep = st.pax > 0 && !CFG.free, hd = att().hd, p = P.position; var now = -1; var nd = 1e9; var best = old; var bc = 1e12
    for i in 0..<RW.count {
        if keep && i != old { continue }
        let w = RW[i]; st.tgt = i
        if apprOK().isEmpty { let d = ils().d; if d < nd { nd = d; now = i } }
        let dx = w.x - p.x, dz = w.z + w.len / 2 - 300 + 8000 - p.z, d = hypot(dx, dz, 0), b = atan2(dx, -dz) * 57.2958
        let c1: Double = abs(jsMod(b - hd + 540, 360) - 180) * 60
        let c2: Double = abs(jsMod(hd + 180, 360) - 180) * 30
        let c = d + c1 + c2
        if c < bc { bc = c; best = i }
    }
    let i = now >= 0 ? now : best; st.tgt = i; ap.gaN = 0
    if CFG.free || i != old { CFG.free = false; CFG.fb = 0; CFG.dst = i; st.tg = nil }
    if st.dep == i || (st.dep == nil && CFG.dep == i) { st.dep = (i + 1) % RW.count }
    if ap.on == 0 { apT() }; if ap.on == 0 { return }
    if now >= 0 { appr(); if ap.appr != 0 { toast("자동 착륙 — " + RW[i].sn + " 활주로가 정면이라 바로 접근해요", "g"); return } }
    ap.appr = 0; ap.nav = 1; ap.taOn = 0; ap.taH = nil; routeSet(); toast("자동 착륙 — " + RW[i].sn + " 활주로로 경로를 잡고 정렬한 뒤 착륙해요", "g")
}
/* AP 수직 명령 보정: (1) 바로 직전 값에서 초당 3 m/s 씩만 바뀌게(승객 승차감, 고도 포착 때 피치가 확 꺾이지 않게) (2) 실속 여유 보호: 속도가 현재 형상 실속속도의 1.2배 아래면 상승 금지, 추력이 모자라 목표 속도보다 8m/s 이상 느리면 상승률 감소. 지형회피·ILS(urgent)는 보정 없음 */
func apVs(_ v0: Double, _ urgent: Bool, _ dt: Double, _ vy: Double) -> Double {
    var v = v0
    if ap.on == 0 || ap.vc == nil || !(ap.vct > performanceNow() - 500) { ap.vc = urgent ? v : vy }
    ap.vct = performanceNow()
    if !urgent {
        let fi = Swift.min(3, Int(floor(st.fp))), vsl = sqrt(2 * (EM + st.fuel + Double(Int(st.pax)) * 95) * G / (1.225 * WA * Swift.min(2.3, 0.2 + FL[fi] + 1.5)))
        if v > 0 {
            if st.ias < vsl * 1.2 { v = Swift.min(v, 0) }
            else if st.thr > 0.9 && st.ias < ap.spdT - 8 { v *= cl(1 - (ap.spdT - 8 - st.ias) / 12, 0, 1) }
        }
        ap.vc = ap.vc! + cl(v - ap.vc!, -3 * dt, 3 * dt)
    } else { ap.vc = v }
    return ap.vc!
}
func apNavT() {
    if st.dead || st.ej { return }
    if st.air && ap.nav == 0 { ap.gaN = 0 }
    if CFG.free { toast("자유 비행에는 경로가 없어", "w"); return }
    if !st.air {
        ap.navArm = Double(Int(ap.navArm) ^ 1); if ap.navArm != 0 && (NPL.isEmpty || RPk == "A") { routeSet() }
        toast(ap.navArm != 0 ? "LNAV 대기 — 이륙 링을 따라 이륙하면 자동 연결 (링 → 순항 → 착륙 링까지 LNAV가 담당)" : "LNAV 대기 해제", ap.navArm != 0 ? "g" : "w"); return
    }
    ap.navArm = 0
    if ap.nav != 0 { ap.nav = 0; toast("LNAV 해제"); return }
    if ap.on == 0 { apT() }; if ap.on == 0 { return }
    ap.nav = 1; ap.appr = 0; if NPL.isEmpty || RPk != "A" { routeSet() }
    toast("LNAV ON — 경로 자동 추적 · 지형 회피 우선", "g")
}
var lnav: (V3, AttState) -> Void = { p, at in lnavBase(p, at) }   // 06-wx-path 가 감싼다
func lnavBase(_ p: V3, _ at: AttState) {
    if !st.air || CFG.free || NPL.isEmpty { return }
    let n = NPL.count, j = RRn
    if j < 1 && DEP.rw != nil && DEP.fr != 0 {
        var m: Mesh? = nil, lst: Mesh? = nil
        for r in DEP.r { if r.visible { lst = r; if m == nil && (r.position.z - p.z) * DEP.dz > 700 { m = r } } }
        m = m ?? lst
        if let m = m { ap.hdgT = jsMod(atan2(m.position.x - p.x, -(m.position.z - p.z)) * 57.2958 + 360, 360); ap.altT = m.position.y; return }
    }
    if j >= n {
        let q = ils(), t = performanceNow(), hd = jsMod(at.hd + 180, 360) - 180; ap.spdT = Swift.min(ap.spdT, 85)
        ap.hdgT = jsMod(cl(-q.x * 0.05, -30, 30) + 360, 360); ap.altT = q.rw.el + HG + cl(q.d, 0, 14000) * 0.0524 + 30
        if !(ap.lt > t) {
            ap.lt = t + 500
            if q.d < 3500 || q.d > 16000 || (q.d < 8500 && abs(q.x) > 700) { if !(ap.rt > t) { ap.rt = t + 8000; toast("ILS 정렬 실패 → 경로 재설정", "w"); routeSet() } }
            else if q.d >= 3500 && q.d <= 14000 && abs(q.x) < 200 && abs(hd) < 10 && abs(q.h - q.gs) < 150 && apprOK().isEmpty { appr() }
        }
        return
    }
    if j >= n - 3 { ap.spdT = Swift.min(ap.spdT, 95) }
    let T = NPL[j]
    if j == 0 { ap.hdgT = jsMod(atan2(T.x - p.x, -(T.z - p.z)) * 57.2958 + 360, 360); ap.altT = T.y; return }
    let a = NPL[j - 1], abx = T.x - a.x, abz = T.z - a.z, L0 = hypot(abx, abz, 0), L = L0 != 0 ? L0 : 1, u = cl(((p.x - a.x) * abx + (p.z - a.z) * abz) / (L * L), 0, 1), gs = hypot(st.v.x, st.v.z, 0), LA = cl(gs * 8, 700, 1400)
    let sd = u * L + LA; var tx: Double, tz: Double, ty: Double
    if sd <= L || j + 1 >= n { let w = Swift.min(1, sd / L); tx = a.x + abx * w; tz = a.z + abz * w; ty = a.y + (T.y - a.y) * w }
    else {
        let b = NPL[j + 1], bx = b.x - T.x, bz = b.z - T.z, L20 = hypot(bx, bz, 0), L2 = L20 != 0 ? L20 : 1, w = Swift.min(1, (sd - L) / L2)
        tx = T.x + bx * w; tz = T.z + bz * w; ty = T.y + (b.y - T.y) * w
    }
    ap.hdgT = jsMod(atan2(tx - p.x, -(tz - p.z)) * 57.2958 + 360, 360); ap.altT = ty
}
struct TAR { var ex: Double, vs: Double, h: Double? }
func apTA(_ p: V3, _ v: V3, _ at: AttState) -> TAR? {
    let gs = hypot(v.x, v.z, 0); if gs < 25 || !st.air { ap.taOn = 0; return nil }
    let rq: IlsR? = ap.appr != 0 ? ils() : nil, base = ap.appr != 0 ? 40.0 : CLR, clr = base + (ap.taOn != 0 ? 60.0 : 0.0)
    let dmax = ap.appr != 0 ? Swift.min(Swift.max(0, rq!.d - 200), gs * 12) : gs * 40
    func ex(_ dx: Double, _ dz: Double) -> Double {
        var m = 0.0; var d = 300.0
        while d <= dmax {
            for lo in [-250.0, 0, 250] {
                let x = p.x + dx * d - dz * lo, z = p.z + dz * d + dx * lo
                if (ap.appr != 0 || st.gt != 0) && (rwAt(x, z, 600) != nil || platAt(x, z, 400)) { continue }
                let h = obsH(x, z); if ap.appr != 0 && h < rq!.rw.el + 25 { continue }
                var yp = p.y + v.y / gs * d
                if let rq = rq { if rq.h - rq.gs > -60 { yp = Swift.max(yp, rq.rw.el + HG + Swift.max(0, rq.d - d) * 0.0524) } }
                else if v.y < 0 { yp = Swift.max(yp, Swift.min(p.y, ap.altT)) }
                let e = (h + clr + HG - yp) / d; if e > m { m = e }
            }
            d += 300
        }
        return m
    }
    if let rq = rq, abs(rq.x) < 250 && rq.h - rq.gs > -60 { ap.taOn = 0; ap.taH = nil; return nil }
    let e = ex(v.x / gs, v.z / gs), now = performanceNow()
    if e <= 0 { ap.taOn = 0; return ap.taH != nil && ap.taHT != nil && now < ap.taHT! ? TAR(ex: 0, vs: 0, h: ap.taH) : nil }
    if ap.taOn == 0 { toast("지형·장애물 회피 — AP 상승/우회", "w") }
    ap.taOn = 1; var h: Double? = nil
    if e > 0.06 && ap.appr == 0 {
        var bo = 0.0; var be = e
        for o in [30.0, -30, 60, -60, 90, -90, 135, -135] {
            let r = (atan2(v.x, -v.z) * 57.2958 + o) * Double.pi / 180, e2 = ex(sin(r), -cos(r))
            if e2 < be * 0.6 && e2 < be { be = e2; bo = o; if e2 < 0.03 { break } }
        }
        if bo != 0 { h = jsMod(jsMod(atan2(v.x, -v.z) * 57.2958 + bo, 360) + 360, 360); ap.taH = h; ap.taHT = now + 5000 }
    }
    if h == nil && ap.taH != nil && ap.taHT != nil && now < ap.taHT! { h = ap.taH }
    return TAR(ex: e, vs: cl(v.y + e * gs * 1.25 + 1.5, 2, 13), h: h)
}
func apprStart() {
    reset(true); let rw = RW[st.tgt], z = rw.z + rw.len / 2 + 4000
    P.position.set(rw.x + 60, rw.el + HG + 4300 * 0.0524, z); P.quaternion.set(0, 0, 0, 1); cq.copy(P.quaternion); st.v.set(0, -3.7, -72); st.ias = 70; st.gt = 1; st.gd = 1; gearG.visible = true; st.flap = 3; st.fp = 3; st.thr = 0.4; routeSet(); appr()
}
/* 음성 안내: 영어 음성 자동 선택 + 표준 항공 콜아웃, 없으면 한국어 폴백 */
final class VOT {
    var v: SpeechVoice? = nil, ko = false, ready = false, last = 0.0
    func pick() {
        let L = speechSynthesis.getVoices(); if L.isEmpty { return }
        func sc(_ v: SpeechVoice) -> Double {
            let n = (v.name + " " + v.voiceURI).lowercased(); var s = 0.0
            if rxTest("^en[-_]us", v.lang, ci: true) { s += 30 } else if rxTest("^en", v.lang, ci: true) { s += 18 } else { return -1 }
            if rxTest("natural|neural|online", n) { s += 60 }; if rxTest("google us english|google uk english male", n) { s += 45 }; if rxTest("samantha|alex|daniel|aaron|nicky|evan|zira|david|mark|guy|aria|jenny", n) { s += 28 }
            if rxTest("enhanced|premium", n) { s += 25 }; if rxTest("espeak|festival|robot|compact|novelty|bad news|bubbles|whisper|zarvox|trinoids|cellos|boing|organ|bells|good news|jester|hysterical|albert|fred|junior|kathy|ralph|superstar", n) { s -= 80 }; if v.localService { s += 4 }; return s
        }
        var best: SpeechVoice? = nil; var bs = -1.0
        for v in L { let x = sc(v); if x > bs { bs = x; best = v } }
        if best != nil && bs >= 0 { self.v = best; ko = false }
        else { let k = L.first(where: { rxTest("^ko", $0.lang, ci: true) }); self.v = k; ko = k != nil }
        ready = true
    }
}
let VO = VOT()
func core06_initVO() { VO.pick(); speechSynthesis.onvoiceschanged = { VO.pick() } }
let KO: [String: String] = ["Stall, stall": "실속, 실속", "Pull up": "기수를 올려", "Terrain": "지형 주의", "Too low, gear": "고도 낮음, 기어", "Rotate": "로테이트", "Minimums": "최저 고도", "Sink rate": "침강률 과다", "Bank angle": "뱅크 각도", "Glideslope": "글라이드슬로프", "Retard": "스로틀 감소", "Overspeed": "과속"]
let WORDS: [String: String] = ["1000": "One thousand", "500": "Five hundred", "100": "One hundred", "50": "Fifty", "40": "Forty", "30": "Thirty", "20": "Twenty", "10": "Ten"]
var said: [String: Double] = [:]
struct SayOpts { var voice: SpeechVoice? = nil, rate: Double? = nil, pitch: Double? = nil, onend: (() -> Void)? = nil }
/// ext/60-tts 가 감싸므로 호출은 sayHook 를 거친다 (원본의 window.say 대응)
var sayHook: (String, Double, Int, SayOpts?) -> Bool? = { t, g, p, o in sayBase(t, g, p, o) }
@discardableResult func say(_ t: String, _ gap: Double = 4000, _ pr: Int = 1, _ o: SayOpts? = nil) -> Bool? { return sayHook(t, gap, pr, o) }
func sayBase(_ t: String, _ gap: Double, _ pr: Int, _ o: SayOpts?) -> Bool? {
    let n = performanceNow()
    if snd.mute || !snd.ok || n - (said[t] ?? -1e9) < gap { return nil }
    if !VO.ready { VO.pick() }
    let ss = speechSynthesis
    if ss.speaking || ss.pending { if pr < 2 { return nil }; ss.cancel() }
    said[t] = n
    var x = t
    if !t.isEmpty && t.allSatisfy({ $0.isASCII && $0.isNumber }) { x = WORDS[t] ?? t }
    if VO.ko, let k = KO[x] { x = k }
    let u = SpeechUtterance(x)
    if let v = VO.v { u.voice = v; u.lang = v.lang } else { u.lang = "en-US" }
    u.rate = VO.ko ? 1.05 : 0.92; u.pitch = 0.85; u.volume = 1
    if let o = o { // 선택 인자 o: ATC 관제소별 음성 (기존 호출은 영향 없음)
        if let v = o.voice { u.voice = v; u.lang = v.lang }; if let r = o.rate, r != 0 { u.rate = r }; if let p = o.pitch, p != 0 { u.pitch = p }
        if let e = o.onend { u.onend = e; u.onerror = e }
    }
    ss.speak(u); return true
}
func brgTo() -> (d: Double, b: Double) {
    let rw = RW[st.tgt]
    var tg: XZPos? = nil
    if CFG.free { tg = nil } else if st.pax != 0 { tg = !st.air ? tgGate() : nil } else { tg = (BK != nil && BK!.on == 0) ? bkTarget() : nil }
    let tx: Double = tg != nil ? tg!.x : rw.x, tz: Double = tg != nil ? tg!.z : rw.z
    let dx = tx - P.position.x, dz = tz - P.position.z
    return (hypot(dx, dz, 0), jsMod(atan2(dx, -dz) * 57.2958 + 360, 360))
}

var apToHook: () -> Void = { apToBase() }
func apTo() { apToHook() }
func apToBase() { ap.hdgT = jsMod(jsRound(brgTo().b / 5) * 5, 360); toast(ap.on != 0 ? "AP 방향 → " + RW[st.tgt].sn : "방향 목표만 설정 (AP 켜면 현재 방향으로 재설정)", ap.on != 0 ? "g" : "") }
var ffTHook: () -> Void = { ffTBase() }
func ffT() { ffTHook() }
func ffTBase() {
    ff = ff == 1 ? 2 : ff == 2 ? 4 : 1
    if ff > 1 && slow != 0 { slowT() }
    DOM("tbff").toggle("on", ff > 1); DOM("tbff").textContent = ff > 1 ? jsNumberString(ff) + "x" : ""
    toast(ff > 1 ? "빨리감기 " + jsNumberString(ff) + "x" : "정상 속도")
}
var slowTHook: () -> Void = { slowTBase() }
func slowT() { slowTHook() }
func slowTBase() {
    if slow == 0 && ff > 1 { ff = 1; DOM("tbff").classes.remove("on"); DOM("tbff").textContent = "" }
    slow = Double(Int(slow) ^ 1); DOM("sm").style["display"] = slow != 0 ? "block" : "none"; DOM("tbs").toggle("on", slow != 0)
    toast(slow != 0 ? "슬로모션 0.25x" : "정상 속도")
}
func muteT() {
    snd.initAudio(); snd.setMute(!snd.mute); DOM("tbm").textContent = ""; DOM("tbm").dataset["ic"] = snd.mute ? "mute" : "snd"; DOM("tbm").toggle("mt", snd.mute)
}
func ejectBtn() {
    if st.dead || st.ej { return }
    let n = performanceNow()
    if n - st.ejArm > 2200 { st.ejArm = n; toast("비상탈출 — 2초 안에 한 번 더 누르면 사출", "w"); return }
    st.ej = true; ap.on = 0; st.assist = 0; let o = makePilot()
    P.updateMatrixWorld(true); o.position.copy(P.localToWorld(V3(0, 2.1, -13))); o.quaternion.copy(P.quaternion); S.add(o); let up = V3(0, 1, 0).applyQuaternion(P.quaternion)
    pil = Pilot(o: o, v: st.v.clone().multiplyScalar(0.6).addScaledVector(up, 32), t: 0, ch: 0); cm = 3; toast("사출! 좌석 로켓 점화", "w")
}
func destroyPart(_ k: String) {
    snd.initAudio()
    if k == "e0" { killEng(0) } else if k == "e1" { killEng(1) } else if k == "w0" { killWing(0) } else if k == "w1" { killWing(1) } else if k == "t" { killTail() } else if k == "f" { crash("기체 폭발") }
}

/* ===================== 물리 ===================== */
/* 지상 속도 제한(실제 운항 관행): 유도로 30kt · 계류장 15kt · 스탠드 접근 5kt */
func txLim(_ p: V3) -> Double {
    var d = 1e9
    for g in GS { let q = hypot(p.x - g.x, p.z - g.z, 0); if q < d { d = q } }
    return d < 45 ? 2.6 : d < 130 ? 7.7 : 15.4
}
var step: (Double) -> Void = { dt in stepBase(dt) }   // ext 가 감싼다
func stepBase(_ dt: Double) {
    if st.dead { return }
    let p = P.position, v = st.v, at = att()
    let gh = Swift.max(0, terrain(p.x, p.z)), down = st.gd > 0.8, H = down ? HG : HB, agl = p.y - gh - H
    let tn = performanceNow() / 1000, wk = cl((agl - 10) / 150, 0, 1)
    let wnd: V3
    if let wx = WX { wnd = wx.vec(T3, p, tn, agl, wk) }
    else { wnd = T3.set(5 + sin(tn * 0.7) * 1.5 + sin(tn * 2.3), sin(tn * 1.9) * 0.8, sin(tn * 1.1)).multiplyScalar(wk) }
    let va = v.clone().sub(wnd), spd = Swift.max(va.length(), 0.1), m = EM + st.fuel + Double(Int(st.pax)) * 95
    st.fp += cl(st.flap - st.fp, -dt * 0.25, dt * 0.25); st.sp += cl(st.spl / 3 - st.sp, -dt * 2, dt * 2); if agl > 3 { st.rev = 0 }
    let f = Vf.set(0, 0, -1).applyQuaternion(P.quaternion), u = Vu.set(0, 1, 0).applyQuaternion(P.quaternion), r = Vr.set(1, 0, 0).applyQuaternion(P.quaternion)
    let I = inp()
    if ap.on != 0 {
        let gp = gyro.enabled ? gyro.p : 0, gr = gyro.enabled ? gyro.r : 0
        let key = ["KeyW", "KeyS", "KeyA", "KeyD", "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight"].contains(where: { kd($0) }) || (dr.on != 0 && cm != 2 && Swift.max(abs(dr.x), abs(dr.y)) > 0.15)
        ap.gy = Swift.max(abs(gp), abs(gr)) > 0.45 ? ap.gy + dt : 0
        ap.ky = key ? ap.ky + dt : 0
        if ap.ky > 0.5 || ap.gy > 0.5 { apOff("AP 해제 — 수동 조종") } else if st.stall { apOff("AP 해제 — 실속! 직접 회복해") }
    }
    var tg = InpState(p: 0, r: 0, y: 0); var ta: TAR? = nil
    if ap.navArm != 0 && st.air && agl > 25 { ap.navArm = 0; apNavT() }
    if ap.on != 0 && ap.appr == 0 && ap.nav != 0 { lnav(p, at) }
    if ap.on != 0 {
        ta = apTA(p, v, at)
        if let t = ta, ap.appr != 0, t.ex > 0 { ap.appr = 0; ap.vs = 0; ap.altT = p.y + 250; ap.hdgT = t.h != nil ? t.h! : at.hd; goAround("지형·장애물 — 접근 중단, 복행") }
    }
    if ap.on != 0 && ap.appr != 0 {
        let q = ils(), gsp = Swift.max(30, hypot(v.x, v.z, 0)), trk = atan2(v.x, -v.z) * 57.2958, drift = jsMod(trk - at.hd + 540, 360) - 180, ax = abs(q.x)
        ap.xi = 0
        /* 접근 속도: 기종·현재 무게의 착륙 형상 실속속도 x1.3 (먼 거리에서는 +5m/s 에서 서서히 줄임). 고정 70 m/s 가 아님 */
        let vs0 = sqrt(2 * (EM + st.fuel + Double(Int(st.pax)) * 95) * G / (1.225 * WA * 2.3)), vrf = cl(vs0 * 1.3, 48, 85), eg = q.h - q.gs
        /* 중심선: 단거리에서는 가로 이동 명령 각도를 제한(짧은 최종에서 급선회 방지) */
        let lim = cl(q.d / 250, 6, 30), want = cl(-q.x * 0.05, -lim, lim); ap.hdgT = jsMod(want - cl(drift, -15, 15) + 360, 360)
        ap.spdT = q.h < 15 ? vrf - 3 : vrf + cl((q.h - 30) / 60, 0, 1) * 5
        /* 글라이드슬로프: 비례 + 적분(맞바람·뒷바람으로 계속 쌓이는 오차 제거), 15m 이하는 부드러운 플레어 */
        ap.gi = q.h < 40 ? ap.gi : cl(ap.gi + (-eg) * 0.004 * dt, -1.5, 1.5)
        ap.vs = q.h < 15 ? -(0.7 + q.h * 0.16) : cl(-gsp * 0.0524 - eg * 0.12 + ap.gi, -7, 2)
        /* 불안정 접근: 낮은 고도에서 활공각 이탈이 크면 복행 */
        if q.h < 70 && q.h > 20 && abs(eg) > 50 { ap.appr = 0; ap.altT = p.y + 300; ap.hdgT = 0; ap.vs = 0; goAround("불안정 접근 — 복행") }
        if q.h < 60 && q.h > 15 && ax > q.rw.w * 0.45 { ap.appr = 0; ap.altT = p.y + 300; ap.hdgT = 0; ap.vs = 0; goAround("ILS 이탈 — 복행") }
    }
    if ap.on != 0 && ap.vsOn != 0 && ap.appr == 0 && ((ap.vsSel > 0.3 && p.y >= ap.altT - 15) || (ap.vsSel < -0.3 && p.y <= ap.altT + 15)) { ap.vsOn = 0 }
    if ap.on != 0 {
        let gam = asin(cl(v.y / spd, -1, 1))
        let taUrgent = ta != nil && ta!.ex > 0
        let vsIn: Double = taUrgent ? ta!.vs : ap.appr != 0 ? ap.vs : ap.vsOn != 0 ? ap.vsSel : cl((ap.altT - p.y) * 0.1, ap.exp != 0 ? -12 : -7, ap.exp != 0 ? 14 : 9)
        let vsT = apVs(vsIn, taUrgent || ap.appr != 0, dt, v.y), gtt = asin(cl(vsT / spd, -0.3, 0.3))
        ap.i = cl(ap.i + (gtt - gam) * 0.3 * dt, -0.3, 0.3)
        tg.p = cl(2 * (gtt - gam) + ap.i + 0.8 * (1 / Swift.max(0.5, cos(at.bk)) - 1), -1, 1) /* 선회 중 양력 손실 보상(경사 25도 약 +.08) */
        do {
            let nw = performanceNow(), dh: Double = (ap.hp == nil || nw - ap.hpt > 300) ? 0 : jsMod(at.hd - ap.hp! + 540, 360) - 180
            ap.hr = ap.hr + ((dh / Swift.max(dt, 0.001)) - ap.hr) * Swift.min(1, dt * 3); ap.hp = at.hd; ap.hpt = nw
        } /* 방향 변화율(도/초, 완화) — 목표 방향 직전 경사를 미리 줄임 */
        let taH: Double? = ta != nil ? ta!.h : nil
        let hTgt: Double = taH != nil ? taH! : ap.hdgT + (FlightPath != nil ? FlightPath!.wcaAppr() : 0)
        let he = jsMod(hTgt - at.hd + 540, 360) - 180
        let ffb: Double = (taH != nil || FlightPath == nil) ? 0 : FlightPath!.ff()
        let bt = cl(he * 0.8 + ffb - (ffb != 0 ? 0 : 2.5 * ap.hr), -(ffb != 0 ? 25 : 28), ffb != 0 ? 25 : 28); tg.r = cl((bt - at.bk * 57.3) * 0.06, -1, 1)
        if st.ps == nil { st.ps = spd }
        let ac = (spd - st.ps!) / Swift.max(dt, 0.001); st.ps = spd; st.sa += (ac - st.sa) * Swift.min(1, dt * 2)
        if ap.noAt == 0 {
            let capOn = ap.nav != 0 && ap.cap != nil && ap.cap! != 0
            let sT: Double = capOn ? Swift.min(ap.spdT, ap.cap!) : ap.spdT
            let tgt: Double = cl(0.2 + 0.05 * (sT - st.ias) - 0.25 * st.sa + (ap.appr != 0 ? 0 : vsT * 0.012), 0, 1)
            st.thr += (tgt - st.thr) * dt
        }
        if ap.appr != 0 && agl < 8 { st.thr = Swift.max(0, st.thr - dt) }
        if taUrgent { st.thr += (1 - st.thr) * Swift.min(1, dt * 2) }
    }
    else if !st.ej {
        tg = I
        if kd("KeyR") || kd("ShiftLeft") || kd("ShiftRight") { st.thr = Swift.min(1, st.thr + dt * 0.35) }
        if kd("KeyF") || kd("ControlLeft") || kd("ControlRight") { st.thr = Swift.max(0, st.thr - dt * 0.35) }
    }
    if st.roll != 0 {
        let q = ils(), hd = jsMod(at.hd + 180, 360) - 180
        tg.y = cl((cl(-q.x * 0.5, -6, 6) - hd) * 0.12 - v.x * 0.01, -1, 1)
        if spd < 30 { st.rev = 0; st.thr = 0 }
        if spd < 2 || I.y != 0 || st.air { st.roll = 0 }
    }
    let k6 = Swift.min(1, dt * 6); ctl.p += (tg.p - ctl.p) * k6; ctl.r += (tg.r - ctl.r) * k6
    ctl.y += ((st.ej ? 0 : st.roll != 0 ? tg.y : I.y) - ctl.y) * k6
    // 엔진
    var th = [0.0, 0.0]
    for i in 0..<2 {
        if EW[i] <= 0 { st.cut[i] = 1 }
        let dead = st.cut[i] != 0 || ew(i) == 0
        let t2: Double = dead ? 0 : (0.2 + 0.8 * cl(st.thr + st.td[i], 0, 1)) * (st.fire[i] > 0.6 ? 0.5 : 1)
        st.n1[i] += (t2 - st.n1[i]) * Swift.min(1, dt * (t2 > st.n1[i] ? 0.16 : 0.28)); th[i] = Swift.max(0, (st.n1[i] - 0.2) / 0.8)
    }
    for i in 0..<2 {
        if st.fire[i] > 0 {
            if st.cut[i] == 0 { st.fire[i] = Swift.min(1, st.fire[i] + dt * 0.045) } else { st.fire[i] = Swift.max(0.001, st.fire[i] - dt * 0.008) }
            if st.fire[i] >= 1 { st.ft[i] += dt; if st.ft[i] > 9 { toast("화재로 날개 구조 파손!", "w"); killWing(i) } } else { st.ft[i] = 0 }
        }
    }
    if st.fsys {
        let c0f: Double = st.cut[0] != 0 ? 0 : EW[0] * (0.05 + 1.1 * th[0]), c1f: Double = st.cut[1] != 0 ? 0 : EW[1] * (0.05 + 1.1 * th[1])
        st.fuel = Swift.max(0, st.fuel - FB * (c0f + c1f) * dt)
        if st.fuel == 0 && !(st.cut[0] != 0 && st.cut[1] != 0) { st.cut = [1, 1]; toast("연료 고갈 — 엔진 정지!", "w") }
    }
    // 공력
    let rho = 1.225 * exp(-Swift.max(p.y, 0) / 8500), qd = 0.5 * rho * spd * spd, vf = va.dot(f), vu = va.dot(u), vr = va.dot(r), al = atan2(-vu, Swift.max(vf, 1)), be = atan2(vr, Swift.max(vf, 1)), fi = Int(floor(st.fp))
    let c0 = 0.2 + FL[fi] + (FL[Swift.min(3, fi + 1)] - FL[fi]) * (st.fp - Double(fi)), lw = (st.wing[0] != 0 ? 0.5 : 0.1) + (st.wing[1] != 0 ? 0.5 : 0.1)
    var CL = c0 + 5 * al; if al > 0.3 { CL = c0 + 1.5 - 7 * (al - 0.3) }; if al < -0.25 { CL = c0 - 1.25 + 2.5 * (al + 0.25) }
    let gndNow = p.y < gh + H + 0.6; CL = cl(CL, -0.9, 2.3) * lw * (1 - (gndNow ? 0.85 : 0.35) * st.sp); st.ias = spd * sqrt(rho / 1.225)
    let ge = pow(16 * Swift.max(agl + 3, 3) / 32, 2), gk = ge / (1 + ge); st.stall = al > 0.3 && spd > 25 && agl > 8
    var CD: Double = CD0 + CDI * CL * CL * gk
    CD += st.sp * 0.15; CD += st.gd * 0.02; CD += st.fp * 0.012
    CD += pow(Swift.max(0, spd / (340.3 - 0.0045 * Swift.min(p.y, 11000)) - 0.8) / 0.1, 2) * 0.05
    CD += (2 - st.wing[0] - st.wing[1]) * 0.03; CD += (st.tail != 0 ? 0 : 0.02)
    let mach = spd / (340.3 - 0.0045 * Swift.min(Swift.max(p.y, 0), 11000)), Tt = (th[0] * EW[0] + th[1] * EW[1]) * TT * pow(rho / 1.225, 0.75) * (1 - TMK * Swift.min(mach, 0.85))
    st.gT = cl(qd * WA * CL / m / G, -1.5, 4)
    AC.set(0, -G, 0).addScaledVector(Ld.copy(u).addScaledVector(va, -u.dot(va) / (spd * spd)).normalize(), qd * WA * CL / m).addScaledVector(f, Tt * (st.rev != 0 ? -0.4 : 1) / m).addScaledVector(va, -qd * WA * CD / m / spd).addScaledVector(r, -qd * WA * 0.9 * be / m)
    if gndNow && st.ias < VR && AC.y > 0 { AC.y = 0 }; v.addScaledVector(AC, dt); if gndNow && st.ias < VR && v.y > 0 { v.y = 0 }; p.addScaledVector(v, dt)
    // 회전
    let eff = cl(st.ias / 85, 0, 1.3), ef = st.tail != 0 ? 1.0 : 0.12, gnd = p.y < gh + H + 0.6, sf = gnd ? 0 : Swift.min(1, spd / 60) * st.tail, atr = cl((m * G / Swift.max(qd * WA, 1) - c0) / 5, -0.1, 0.25)
    var pt: Double = cl(ctl.p + st.trim, -1, 1) * 0.5 * eff * ef - (al - atr) * 1.3 * sf
    pt += (st.tail != 0 ? 0 : -0.22 + sin(performanceNow() / 700) * 0.15)
    if gnd && st.ias < VR && pt > 0 { pt = 0 }
    if st.stall { shake = Swift.max(shake, 0.1); st.wd = st.wd + (sin(performanceNow() / 340) * 0.3 - st.wd) * dt * 2 } else { st.wd = st.wd * exp(-dt * 2) }
    let onG = gnd && !st.air
    var rl: Double = 0
    if !onG {
        rl = -ctl.r * 0.7 * Swift.max(eff, 0.3)
        rl += (st.stall ? st.wd * 0.35 : 0)
        rl += be * 0.7 * sf
        rl += ((st.assist != 0 && ap.on == 0 && tg.r == 0 && !st.ej && !gnd && abs(at.bk) < 0.6) ? at.bk * 0.5 : 0)
        rl += (st.wing[0] != 0 ? 0 : 1.1); rl -= (st.wing[1] != 0 ? 0 : 1.1)
    }
    var yw: Double = -ctl.y * 0.25 * eff * ef + ctl.r * 0.04 * eff * sf
    yw -= be * 1.5 * sf
    yw -= (th[0] * EW[0] * EA[0] - th[1] * EW[1] * EA[1]) * 0.1
    let yg: Double
    if onG { yg = cl(ctl.y + ctl.r * 0.9, -1, 1) * 0.5 * Swift.min(1, spd / 5) * (spd > 45 ? Swift.max(0.25, 1 - (spd - 45) / 70) : 1) }
    else { yg = gnd ? (ctl.y + ctl.r * 0.7) * 0.45 * Swift.min(1, spd / 12) : 0 }
    yw -= yg
    st.wp += (pt - st.wp) * Swift.min(1, dt * 2); st.wr += (rl - st.wr) * Swift.min(1, dt * 2.4); st.wy += (yw - st.wy) * Swift.min(1, dt * 3)
    P.quaternion.multiply(QT().setFromEuler(Euler(st.wp * dt, st.wy * dt, st.wr * dt))).normalize()
    if p.y > st.maxAlt { st.maxAlt = p.y }
    if hitCity(p) { crash("건물에 충돌했다"); return }
    // 지면
    let gy = gh + H
    if !st.air && (agl > 4 || (agl > 0.3 && v.y > 0.1 && st.ias >= VR * 0.8)) { st.air = true; st.landed = nil; routeSet(); if st.hasTO == 0 { st.hasTO = 1; toast("이륙 성공! G로 기어를 올릴 수 있다", "g") } }
    if p.y <= gy {
        var bnc = 0.0; let sink = -v.y, a1 = att(), bk = abs(a1.bk * 57.3), rwy = rwAt(p.x, p.z, LAND.rwMargin), onRw = rwy != nil
        if terrain(p.x, p.z) <= 0.05 { p.y = gy; splash(p, 2.2); crash("바다에 추락했다"); return }
        if st.air {
            let sMax = down ? LAND.sinkDown : LAND.sinkBelly, oS = down ? LAND.offSink : LAND.offSinkBelly, oV = down ? LAND.offSpd : LAND.offSpdBelly
            if sink > sMax || bk > LAND.bank || a1.pi < LAND.nose || (!onRw && (sink > oS || spd > oV)) {
                crash(sink > sMax ? "착지 충격 과다 (하강률 " + jsNumberString(jsRound(sink * 196.85)) + "fpm)" : bk > LAND.bank ? "기울어진 채 착지" : a1.pi < LAND.nose ? "기수부터 접지" : spd > oV + 10 ? "지형(산)에 고속 충돌" : "비상착륙 실패 (충격 과다)"); return
            }
            if ap.on != 0 && ap.appr != 0 { st.roll = 1; st.brake = 1; st.rev = 1; st.spl = 3; st.thr = 0.5 }
            for w in st.sus { w.v += sink * 0.8 }; st.gv -= sink * 4; tireSmoke(8 + Int(sink * 3), Swift.min(2.2, 0.7 + sink * 0.18))
            st.air = false; bnc = sink > 1.8 && st.spl == 0 ? Swift.min(sink * 0.2, 1.1) : 0; ap.on = 0; ap.appr = 0; ap.navArm = 0; st.sink = sink; snd.touch(sink / 10); em(V3(p.x, gy - H + 0.6, p.z), rv(6).add(V3(0, 4, 0)), 1.5, rnd(8, 14), 0)
            let emg = st.cut[0] != 0 || st.cut[1] != 0 || st.tail == 0 || st.wing[0] == 0 || st.wing[1] == 0, perfect = sink <= 3.2 && bk <= 6 && onRw && abs(p.x - rwy!.x) < rwy!.w * 0.3
            let ti = onRw ? (emg ? (perfect ? "기적의 비상 착륙 성공!" : "착륙 성공") : perfect ? "완벽한 착륙!" : sink > 3.5 ? "거친 착륙" : "착륙 성공") : "비상착륙 성공"
            let lf = apD(apIx(p.x, p.z)).fee; if onRw && !CFG.free && st.pax != 0 { MONEY -= lf; LED.fee += lf; sv() }
            var ld = onRw ? rwy!.name + "에 접지했다. " + (!CFG.free && st.pax != 0 ? "착륙료 -$" + toLocale(lf) + ". " : "") : "활주로 밖에 비상착륙했다. "
            ld += (emg ? "손상된 기체를 끝까지 제어해 냈다. " : ""); ld += (down ? "" : "(동체 착륙) ")
            st.landed = LandedInfo(t: ti, d: ld, tone: perfect ? "g" : "y", shown: false)
            toast(ti + " · 하강률 " + jsNumberString(jsRound(sink * 196.85)) + "fpm — B로 브레이크", perfect ? "g" : "w")
        }
        p.y = gy; if v.y < 0 { v.y = bnc }
        let fh = Vh.set(f.x, 0, f.z).normalize(), vF = v.x * fh.x + v.z * fh.z, txl: Double = (!onRw && pvAt(p.x, p.z)) ? txLim(p) : 0, sx = v.x - fh.x * vF, sz = v.z - fh.z * vF, vh0 = hypot(v.x, v.z, 0)
        let idleT = (th[0] + th[1]) < 0.06, rest = idleT && vh0 < 2.5, stl = idleT && vh0 < 0.35, kk = exp(-dt * (rest ? 20 : down ? 8 : 1.5))
        var dec0: Double = 0.025 * G + ((txl != 0 && vF > txl) ? (vF - txl) * 1.2 + 0.5 : 0)
        dec0 += (st.brake != 0 ? 0.45 * G : 0); dec0 += (down ? 0 : 0.5 * G); dec0 += (onRw || pvAt(p.x, p.z) ? 0 : 0.08 * G); dec0 += (rest ? 0.3 * G : 0)
        let dec = dec0 * dt, nf = vF > 0 ? Swift.max(0, vF - dec) : Swift.min(0, vF + dec)
        v.set(fh.x * nf + sx * kk, 0, fh.z * nf + sz * kk); E.setFromQuaternion(P.quaternion, .YXZ); E.z *= exp(-dt * 4); if E.x < 0 || spd < 55 { E.x *= exp(-dt * 3) }
        if E.x > 0.19 && st.ts == 0 { st.ts = 1; toast("꼬리 접촉 위험! 기수를 너무 높이 들었다", "w") }
        if E.x < 0.12 { st.ts = 0 }; E.x = Swift.min(E.x, 0.2)
        if stl { E.x *= exp(-dt * 10); E.z *= exp(-dt * 10); if abs(E.x) < 2e-4 { E.x = 0 }; if abs(E.z) < 2e-4 { E.z = 0 } }
        P.quaternion.setFromEuler(E); if stl && !st.ej { v.set(0, 0, 0); st.wp = 0; st.wr = 0; st.wy = 0 }
        if !down && spd > 8 { for _ in 0..<2 { em(P.position.clone().add(V3(rnd(-2, 2), -H + 0.4, rnd(-3, 6))), rv(6).add(V3(0, 4, 0)), 0.4, rnd(1, 2.5), 1) } }
        if !onRw && !pvAt(p.x, p.z) && spd > (down ? LAND.rollOff : LAND.rollOffBelly) { crash("활주로를 이탈해 고속으로 충돌했다"); return }
        if let l = st.landed, !l.shown, spd < 1.5 { l.shown = true; msg(l.t, l.d, l.tone) }
    }
}

/* ===================== 효과/잔해 ===================== */
var fx: (Double) -> Void = { dt in fxBase(dt) }   // ext 가 감싼다
func fxBase(_ dt: Double) {
    if fl.intensity > 0.01 { fl.intensity *= exp(-dt * 2.5) }; if shake > 0.005 { shake = Swift.max(0, shake - dt * 2.4) }
    if !st.dead {
        P.updateMatrixWorld(true)
        if APU.n > 0.02 && GFX != "low" && !(cm == 1 && !st.dead) && R.canCopyFramebuffer {
            if HZ == nil { hazeInit() }
            if let hz = HZ, !hz.bad {
                let u = hz.mat.uniforms, m = hz.m
                fus.localToWorld(hz.p.set(0, 0.1, 10.95)); hz.d.set(0, 0, 1).transformDirection(fus.matrixWorld); m.position.copy(hz.p).addScaledVector(hz.d, 1.3); m.position.y += 0.35; m.quaternion.copy(C.quaternion); m.scale.set(2.4, 2.4, 1)
                let dist = m.position.distanceTo(C.position), pxm = Double(R.domElementHeight) / (2 * Swift.max(1, dist) * tan(C.fov * Double.pi / 360)); m.visible = dist < 300
                u["uPx"]?.value = cl(0.05 * pxm, 1, 16); u["uFade"]?.value = cl(APU.n, 0, 1); u["uTime"]?.value = performanceNow() / 1000
            }
        } else if let hz = HZ { hz.m.visible = false }
        for i in 0..<2 {
            let f = st.fire[i]; let ek = f > 0 && ew(i) != 0 ? engPick(i) : -1
            if ek >= 0 {
                engO[ek].g.getWorldPosition(T1)
                for _ in 0..<Int(ceil(f * 3)) { em(T1.clone().add(rv(0.8)), st.v.clone().multiplyScalar(0.08).add(V3(rnd(-2, 2), rnd(0, 3), rnd(-2, 2))), rnd(0.5, 1), rnd(2, 4) * (0.6 + f), 1) }
                em(T1, st.v.clone().multiplyScalar(0.05).add(V3(0, 2, 0)), rnd(2, 3.5), rnd(4, 8), 0)
            }
        }
        for k in ["w0", "w1", "t"] {
            if stump[k]!.visible && random() < 0.7 {
                stump[k]!.getWorldPosition(T2); em(T2, st.v.clone().multiplyScalar(0.05).add(V3(0, 3, 0)), rnd(0.4, 0.8), rnd(3, 6), 1); em(T2, st.v.clone().multiplyScalar(0.05).add(V3(0, 3, 0)), rnd(2, 3.5), rnd(6, 12), 0)
            }
        }
    }
    for q in PT {
        if q.life <= 0 { continue }
        q.life -= dt; if q.life <= 0 { q.s.visible = false; continue }
        let a = q.life / q.max
        q.v.y -= q.g * dt; q.v.multiplyScalar(Swift.max(0, 1 - dt * q.d)); q.s.position.addScaledVector(q.v, dt)
        partLook(q, a, dt)
    }
    var i = SWV.count - 1
    while i >= 0 {
        let s = SWV[i]; s.life -= dt
        if s.life <= 0 { S.remove(s.m); s.m.material.dispose(); SWV.remove(at: i); i -= 1; continue }
        s.m.scale.addScalar(s.sp * dt); if !s.flat { s.m.lookAt(C.position) }; (s.m.material as! MeshBasicMaterial).opacity = s.life / s.max * 0.8
        i -= 1
    }
    var ax = 0.0, ay = 0.0, az = 0.0, n = 0.0
    i = DB.count - 1
    while i >= 0 {
        let d = DB[i]; d.t += dt; let o = d.o
        if d.t > 45 && d.keep == 0 { S.remove(o); DB.remove(at: i); resFree([o]); i -= 1; continue }
        let ht = terrain(o.position.x, o.position.z), gh2 = Swift.max(0, ht), gnd = o.position.y <= gh2 + 0.8 && d.v.y <= 0
        if n < 6 { ax += o.position.x; ay += o.position.y; az += o.position.z; n += 1 }
        if !gnd {
            d.v.y -= 9.81 * dt; d.v.multiplyScalar(1 - dt * 0.08); o.position.addScaledVector(d.v, dt); o.rotation.x += d.w.x * dt; o.rotation.y += d.w.y * dt; o.rotation.z += d.w.z * dt
            if o.position.y <= gh2 + 0.8 {
                o.position.y = gh2 + 0.8
                if d.hit == 0 && -d.v.y > 10 { d.hit = 1; if ht <= 0.05 { splash(o.position, d.sec * 1.1); d.burn = 0 } else { boom(o.position, d.sec, ZERO) } }
                d.v.y = abs(d.v.y) * 0.15; d.v.x *= 0.5; d.v.z *= 0.5; d.w.multiplyScalar(0.3)
            }
        } else { d.v.multiplyScalar(exp(-dt * 2)); o.position.addScaledVector(d.v, dt); o.position.y = gh2 + 0.8 }
        if d.burn != 0 && (d.keep != 0 ? WF.i > 0.02 : d.t < 30) && random() < (d.keep != 0 ? 0.4 * Swift.min(1, WF.i + 0.2) : 0.4) {
            em(o.position.clone().add(rv(1.5)), V3(rnd(-1, 1), rnd(1, 4), rnd(-1, 1)), rnd(0.5, 1), rnd(3, 6), 1)
            if random() < 0.6 { em(o.position, V3(0, 3, 0), rnd(2, 4), rnd(6, 12), 0) }
        }
        i -= 1
    }
    if st.dead && n != 0 { wreck.lerp(T1.set(ax / n, ay / n, az / n), Swift.min(1, dt * 4)) }
    if let pl = pil {
        pl.t += dt; let o = pl.o, pg = Swift.max(0, terrain(o.position.x, o.position.z))
        if pl.ch == 0 {
            pl.v.y -= G * dt
            if pl.t < 0.7 { for _ in 0..<3 { em(o.position, V3(rnd(-2, 2), -12, rnd(-2, 2)), 0.5, rnd(2, 4), 1) } }
            if pl.t > 2.2 && pl.d == 0 {
                pl.d = 1
                if o.position.y - pg > 25 { pl.ch = 1; let c = makeChute(); c.scale.setScalar(0.1); o.add(c); pl.c = c; pilotPose(o, 1); toast("낙하산 전개!", "g") }
                else { toast("고도 부족 — 낙하산이 펴지지 않았다", "w") }
            }
        } else {
            pl.v.y += (-5.5 - pl.v.y) * Swift.min(1, dt * 1.5); pl.v.x *= exp(-dt * 0.5); pl.v.z *= exp(-dt * 0.5); pl.c!.scale.setScalar(Swift.min(1, pl.c!.scale.x + dt)); o.quaternion.slerp(UPQ, Swift.min(1, dt * 1.2))
        }
        o.position.addScaledVector(pl.v, dt)
        if o.position.y <= pg && pl.end == 0 {
            pl.end = 1; o.position.y = pg; pl.v.set(0, 0, 0); let w = terrain(o.position.x, o.position.z) <= 0.05
            if pl.ch != 0 { msg("탈출 성공", w ? "바다에 착수했다. 구조를 기다리자." : "낙하산으로 무사히 착지했다.", "g") } else { msg("탈출 실패", "고도가 부족했다.", "r") }
        }
    }
}

/* ===================== 카메라 ===================== */
func camProj(_ f: Double, _ n0: Double) {
    var n = n0; if n >= 1 { n = Swift.max(1, Swift.min(14, (C.position.y - 3) * 0.02)) }
    if abs(C.fov - f) > 0.01 || C.near != n { C.fov = f; C.near = n; C.updateProjectionMatrix() }
}
func fcT() {
    fc = Double(Int(fc) ^ 1); DOM("tbf").toggle("on", fc != 0); DOM("fcp").style["display"] = fc != 0 ? "grid" : "none"
    if fc != 0 {
        let d = C.getWorldDirection(V3()); fcP.copy(C.position); fcY = atan2(-d.x, -d.z); fcPt = asin(cl(d.y, -1, 1)); toast("프리캠 — 드래그=시점, 버튼=이동, ＋/－·핀치=속도 (기체는 계속 비행)", "g")
    } else { fcM.f = 0; fcM.r = 0; fcM.u = 0; toast("프리캠 해제") }
}
func fcU(_ dt: Double) {
    DOM("cp").style["display"] = "none"; if !st.dead { fus.visible = true }; if let ck = CK { ck.G.visible = false }; camProj(62, 1); P.updateMatrixWorld(true)
    let cp = cos(fcPt), v = fcS * dt, f = fcM.f * v, r = fcM.r * v
    fcP.x += -sin(fcY) * cp * f + cos(fcY) * r; fcP.z += -cos(fcY) * cp * f - sin(fcY) * r; fcP.y += sin(fcPt) * f + fcM.u * v
    let gy = Swift.max(0, terrain(fcP.x, fcP.z)) + 2; if fcP.y < gy { fcP.y = gy }
    C.position.copy(fcP); C.quaternion.copy(HQ.setFromEuler(HE.set(fcPt, fcY, 0, .YXZ))); C.up.set(0, 1, 0)
}
/// ext/84-cabin, 87-groundwalk, 99c-views 가 감싸므로 호출은 camUHook 를 거친다 (원본의 window.camU 대응)
var camUHook: (Double) -> Void = { camUBase($0) }
func camU(_ dt: Double) { camUHook(dt) }
func camUBase(_ dt: Double) {
    if fc != 0 { fcU(dt); return }
    if let pl = pil, cm == 3 {
        if let ck = CK { ck.G.visible = false }; camProj(62, 1); C.position.copy(pl.o.position).add(T1.set(0, 3.2, 11).multiplyScalar(ZM.e)); T2.copy(pl.o.position); T2.y += pl.ch != 0 ? 3.2 : 1.3; C.lookAt(T2); return
    }
    if cm == 3 { cm = 0 }
    let mode = st.dead ? 2.0 : cm
    if mode == 1 && ckF != 1 { DOM("tb").classes.insert("fold"); DOM("tbc").textContent = "▼" }
    ckF = mode; DOM("cp").style["display"] = mode == 1 && !matchMedia("(pointer:fine)") ? "block" : "none"; if !st.dead { fus.visible = mode != 1 }; if let ck = CK { ck.G.visible = mode == 1 }
    P.updateMatrixWorld(true); let foc = st.dead ? wreck : P.position
    if mode == 1 {
        let asp = innerWidth / innerHeight; var fv = 72.0; if asp < 1.25 { fv = Swift.min(98, 2 * atan(tan(33 * Double.pi / 180) * 1.25 / asp) * 57.2958) }
        fv = 2 * atan(tan(fv * Double.pi / 360) / ZM.f) * 57.2958; camProj(fv, 0.2)
        C.position.copy(P.localToWorld(T1.set(0, 2.6, -13.25))); C.quaternion.copy(P.quaternion).multiply(HQ.setFromEuler(HE.set(LK.p - 0.12, LK.y, 0, .YXZ)))
        do {
            let tt = performanceNow() * 0.001, sp = Swift.min(1, st.v.length() / 160), vb = (st.air ? 0.0012 : 0.0009) * sp
            C.position.add(T1.set(sin(tt * 23) * vb + sin(tt * 9.1) * vb * 0.8, sin(tt * 31) * vb * 1.3, 0).applyQuaternion(C.quaternion)); C.rotateZ(sin(tt * 0.35) * 0.004 * sp)
        }
    } else {
        camProj(62, 1)
        if mode == 0 { cq.slerp(P.quaternion, 1 - exp(-dt * 6)); C.position.copy(T1.set(0, 5.5, 32).multiplyScalar(ZM.c).applyQuaternion(cq).add(P.position)); C.up.set(0, 1, 0) }
        else { let d = st.dead ? Swift.max(orb.d, 70) : orb.d; C.position.set(sin(orb.y) * cos(orb.p), sin(orb.p), cos(orb.y) * cos(orb.p)).multiplyScalar(d).add(foc) }
        let gy = Swift.max(0, terrain(C.position.x, C.position.z)) + 2; if C.position.y < gy { C.position.y = gy }
        if mode == 0 { C.lookAt(T2.set(0, 1.5, -40).applyQuaternion(cq).add(P.position)) } else { C.lookAt(foc) }
    }
    if shake > 0.01 { C.position.x += (random() - 0.5) * shake * 1.6; C.position.y += (random() - 0.5) * shake * 1.6; C.position.z += (random() - 0.5) * shake * 1.6 }
}

/// 원본 06 의 최상위 실행 코드 (링 메시, 경로선, 탑승 버튼, 음성 선택) — Boot 에서 순서대로 호출
func core06_init() { core06_initRings(); core06_initMi(); core06_initVO() }
