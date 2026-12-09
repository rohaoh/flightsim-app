// js/ext/84-cabin.js 변환 (3/4): 객실 만들기(make), 조명 단계, 승객 배치
import Foundation

private func jn(_ x: Double) -> String { return jsNumberString(x) }

extension CAB {
    static func se(_ t: Double, _ p: Double) -> Double { return jsSign(t) * pow(abs(t), p) }
    private static func fitLay(_ opts: [[Double]], _ sw: Double, _ ai: Double, _ W: Double) -> [Double] {
        for o in opts { let w = o.reduce(0, +) * sw + Double(o.count - 1) * ai; if w <= W { return o } }
        return opts[opts.count - 1]
    }
    private static func xsLay(_ lay: [Double], _ sw: Double, _ ai: Double) -> CabLay {
        let w = lay.reduce(0, +) * sw + Double(lay.count - 1) * ai; var x = -w / 2; var out: [Double] = [], blk: [[Double]] = []
        for k in 0..<lay.count { var b: [Double] = []; for _ in 0..<Int(lay[k]) { out.append(x + sw / 2); b.append(x + sw / 2); x += sw }; blk.append(b); x += ai }
        var aisles: [Double] = []; for k in 0..<(blk.count - 1) { aisles.append((blk[k][blk[k].count - 1] + blk[k + 1][0]) / 2) }
        return CabLay(x: out, blk: blk, aisles: aisles)
    }
    static func make() -> Group {
        let s = mdl.scale.x, T = texs(); let G = Group(); G.name = "cabinInterior"; G.scale.setScalar(1 / s); G.visible = false
        let fusN = fus
        func Rm(_ zm: Double) -> Double { return acRad(zm / s) * s }   // 동체 반경(미터)
        let yWin = 0.43 * s, yF = yWin - 1.0
        func Ri(_ zm: Double) -> Double { return Rm(zm) - 0.07 }
        let Z0 = -6.35 * s, Z1 = 7.0 * s   // 앞/뒤 칸막이
        func hw(_ zm: Double, _ y: Double) -> Double { return sqrt(Swift.max(0, pow(Ri(zm), 2) - y * y)) }   // 높이 y 에서 측벽까지 반폭
        let seatW = 0.49, aisle = 0.5
        let Wa = 2 * (hw(0, yF + 0.65) - 0.12)
        let ECO = fitLay([[2, 4, 2], [3, 3], [2, 3], [2, 2]], seatW, aisle, Wa), BUS = fitLay([[2, 2, 2], [2, 2], [1, 2, 1], [1, 1]], 0.64, 0.55, Wa)
        let E1 = xsLay(ECO, seatW, aisle), B1 = xsLay(BUS, 0.64, 0.55)
        // 편의시설 구역(앞 fd·뒤 ad m)과 이코노미 좌석 간격: 이 기종 최대 탑승 인원(+시점용 2석)을 앉힐 수 있는 것 중 시설이 가장 많은 배치
        func plan(_ fd: Double, _ ad: Double, _ pitch: Double, _ nb: Int? = nil, _ rv: [CabRow]? = nil) -> CabPlan {
            var rows: [CabRow] = []
            if let rv = rv { rows.append(contentsOf: rv) } else {
                var z = Z0 + (fd != 0 ? fd + 0.6 : 1.0)
                for _ in 0..<(nb ?? 3) { rows.append(CabRow(z, true)); z += 1.05 }
                z += 0.25
                while z < Z1 - (ad != 0 ? ad + 0.45 : 0.75) { rows.append(CabRow(z, false)); z += pitch }
            }
            let P = CabPlan(); var seats: [CabSeat] = [], arms: [CabArm] = []
            for rw in rows {
                let L_ = rw.b ? B1 : E1, sc: [Double] = rw.b ? [1.3, 1.06, 1.2] : [1, 1, 1], hwz = hw(rw.z, yF + 0.65) - 0.08
                for b in L_.blk {
                    let ok = b.filter { abs($0) + (rw.b ? 0.32 : 0.245) < hwz }; if ok.isEmpty { continue }
                    for x in ok { seats.append(CabSeat(x, rw.z, sc, rw.b)) }
                    let sw = rw.b ? 0.64 : seatW
                    for i in 0...ok.count { arms.append(CabArm(ok[0] - sw / 2 + Double(i) * sw, rw.z, sc)) }
                }
            }
            P.rows = rows; P.seats = seats; P.arms = arms; P.fd = fd; P.ad = ad; P.pitch = pitch; return P
        }
        let need = PXH + 2; var PL: CabPlan? = nil
        /* 소형 비즈니스 제트(최대 24명 이하): 여객기식 빽빽한 일반석 대신 넓은 간격의 비즈니스 좌석만, 정원에 맞는 줄 수를 객실 길이에 고르게 배치 */
        if PXH <= 24 {
            let z0 = Z0 + 1.95 + 0.6, zE = Z1 - (2.3 + 0.45)
            func one(_ z: Double) -> Int { let h = hw(z, yF + 0.65) - 0.08; var n = 0; for bk in B1.blk { n += bk.filter { abs($0) + 0.32 < h }.count }; return n }
            let per = Swift.max(1, one(z0 + 2)), rn = Swift.max(2, Int(ceil(need / Double(per)))), pit = Swift.max(1.05, Swift.min(2.4, (zE - z0) / Double(rn)))
            var rv: [CabRow] = []; for i in 0..<rn { rv.append(CabRow(z0 + Double(i) * pit, true)) }
            let p = plan(1.95, 2.3, pit, 0, rv); if Double(p.seats.count) >= need { PL = p }
        }
        if PL == nil {
            for o in [[1.95, 2.3, 0.79, 3], [1.95, 2.3, 0.77, 3], [1.95, 2.3, 0.79, 2], [1.95, 2.3, 0.77, 2], [1.95, 2.3, 0.75, 2], [1.8, 2.2, 0.76, 2], [1.8, 2.2, 0.74, 2], [0, 2.3, 0.78, 3], [0, 2.3, 0.75, 3], [0, 0, 0.8, 3]] {
                let p = plan(o[0], o[1], o[2], Int(o[3])); if Double(p.seats.count) >= need { PL = p; break }
            }
        }
        if PL == nil { PL = plan(0, 0, 0.8) }
        let PLn = PL!; let rows = PLn.rows, seats = PLn.seats, arms = PLn.arms, fd = PLn.fd, ad = PLn.ad, ZF = Z0 + fd, ZA = Z1 - ad
        let yC = Swift.min(yF + 2.32, Rm(0) * 0.8), yBb = yF + 1.8, yBt = Swift.min(yF + 2.16, yC - 0.04)
        let NZ = Int(ceil((Z1 - Z0) / 0.4))
        // 1) 바닥
        let floorM = cabMat(["map": T.carpet!, "roughness": 0.95]); T.carpet.repeatV.set(1, 1)
        do {
            let g = sweep(Z0, Z1, NZ, { z in let w = hw(z, yF); return [[w, yF], [-w, yF]] }, 1)
            let uvA = g.attributes["uv"]!; for i in 0..<uvA.array.count { uvA.array[i] = Float(Double(uvA.array[i]) * 0.8) }
            G.add(Mesh(g, floorM))
            let fb = sweep(Z0, Z1, NZ, { z in let w = hw(z, yF); return [[-w, yF - 0.02], [w, yF - 0.02]] }); G.add(Mesh(fb, cabMat(["color": 0x30363d])))
        }
        // 2) 측벽(창 구멍은 셰이더로)
        let WPTv = WPT
        let linM = cabMat(["map": T.lining!, "roughness": 0.7, "side": DoubleSide]) { sh in
            sh.uniforms["uS"] = UniformValue(s); sh.uniforms["uWp"] = UniformValue(WPTv)
            sh.vertexShader = sh.vertexShader.replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float3 vLP;").replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\nvLP=position;")
            sh.fragmentShader = sh.fragmentShader.replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float3 vLP;\nfloat hullR(float z){const float zs[13]={-10.6,-10.25,-9.65,-8.8,-7.7,-6.2,-3.8,0.,4.8,7.3,9.1,10.2,10.8};const float rs[13]={.035,.18,.48,.88,1.18,1.38,1.48,1.5,1.46,1.3,.98,.58,.12};\n for(int i=1;i<13;i++){if(z<=zs[i]||i==12)return mix(rs[i-1],rs[i],clamp((z-zs[i-1])/(zs[i]-zs[i-1]),0.,1.));}return rs[12];}")
                .replacingOccurrences(of: "#include <clipping_planes_fragment>", with: "#include <clipping_planes_fragment>\n  {float zf=vLP.z/u.uS;float zc=clamp(floor((zf+6.)/u.uWp+.5)*u.uWp-6.,-6.,6.5);float ac=acos(clamp(.43/hullR(zc),-1.,1.));float a=atan2(abs(vLP.x),vLP.y);\n   float q=1.22;if(pow(abs(zf-zc)/(.11*q),1.667)+pow(abs(a-ac)/(.12*q),1.667)<1.)discard_fragment();}")
        }
        linM.userData["k"] = "lin"
        linM.customProgramCacheKey = { "cabLin" }
        for sd in [-1.0, 1.0] {
            let g = sweep(Z0, Z1, NZ * 2, { z in
                let r = Ri(z), a0 = acos(Swift.max(-1, yF / r)), a1 = acos(Swift.min(1, yBt / r)); var pts: [[Double]] = []
                for j in 0...22 { let a = a0 + (a1 - a0) * Double(j) / 22; pts.append([sd * r * sin(a), r * cos(a)]) }
                return sd > 0 ? pts : pts.reversed()
            }, 0.6)
            G.add(Mesh(g, linM))
            // 바닥 쪽 공조 그릴 띠
            G.add(Mesh(sweep(Z0, Z1, NZ, { z in let w = hw(z, yF + 0.1); return sd > 0 ? [[w - 0.005, yF + 0.06], [w - 0.03, yF + 0.14]] : [[-w + 0.03, yF + 0.14], [-w + 0.005, yF + 0.06]] }), cabMat(["color": 0x9ea6ab, "roughness": 0.6])))
        }
        // 3) 창 리빌(터널)·안쪽 유리·가리개
        do {
            let revM = cabMat(["color": 0xe6e8e5, "roughness": 0.6, "side": DoubleSide]), paneM = MeshPhysicalMaterial(["fog": false, "color": 0x9fb8c8, "transparent": true, "opacity": 0.12, "roughness": 0.05, "depthWrite": false, "side": DoubleSide]),
                shM = cabMat(["color": 0xd8dcda, "roughness": 0.55, "side": DoubleSide])
            var RV: [Float] = [], PN: [Float] = [], SHD: [Float] = []
            func pushV(_ a: inout [Float], _ v: [Double]) { a.append(Float(v[0])); a.append(Float(v[1])); a.append(Float(v[2])) }
            for sd in [-1.0, 1.0] {
                var zf = -6.0
                while zf <= 6.6 {
                    let ac = acos(Swift.min(1, 0.43 / acRad(zf)))
                    func Pp(_ zz: Double, _ aa: Double, _ r: Double) -> [Double] { return [sd * r * sin(aa), r * cos(aa), zz] }
                    func ring(_ q: Double, _ r: Double?) -> [[Double]] {
                        var o: [[Double]] = []
                        for i in 0...24 {
                            let t = Double(i) / 24 * 6.2832, c = cos(t), n = sin(t), z2 = zf + se(c, 0.6) * 0.11 * q, a2 = ac + se(n, 0.6) * 0.12 * q
                            o.append(Pp(z2 * s, a2, r == nil ? acRad(z2) * s + 0.02 * s : Ri(z2 * s)))
                        }
                        return o
                    }
                    let A = ring(1.22, 0), B = ring(1.0, nil)   // 안쪽(측벽) → 바깥(유리)
                    for i in 0..<24 { pushV(&RV, A[i]); pushV(&RV, B[i]); pushV(&RV, A[i + 1]); pushV(&RV, A[i + 1]); pushV(&RV, B[i]); pushV(&RV, B[i + 1]) }
                    // 안쪽 유리(바깥 유리보다 약간 안쪽)
                    let C0: [[Double]] = ring(1.0, nil).map { p in let k = 1 - 0.035 / hypot(p[0], p[1], 0); return [p[0] * k, p[1] * k, p[2]] }
                    var cc = [0.0, 0.0, 0.0]; for p in C0 { cc[0] += p[0] / 25; cc[1] += p[1] / 25; cc[2] += p[2] / 25 }
                    for i in 0..<24 { pushV(&PN, cc); pushV(&PN, C0[i]); pushV(&PN, C0[i + 1]) }
                    // 가리개: 위에서 f 만큼 내려옴(창마다 다름)
                    let q0: Double = random(); var f = 0.0
                    if q0 < 0.35 && abs(zf) > 1.2 { f = rnd(0.2, 1) }
                    if f > 0 {
                        let C1: [[Double]] = C0.map { p in let k = 1 - 0.012 / hypot(p[0], p[1], 0); return [p[0] * k, p[1] * k, p[2]] }
                        let ys = C1.map { $0[1] }, y1 = ys.max()!, y0 = ys.min()!, cut = y1 - (y1 - y0) * f
                        func cl_(_ p: [Double]) -> [Double] { return [p[0], Swift.max(p[1], cut), p[2]] }
                        let c2: [Double] = [cc[0], Swift.max(cut, (y1 + cut) / 2), cc[2]]
                        for i in 0..<24 { pushV(&SHD, c2); pushV(&SHD, cl_(C1[i])); pushV(&SHD, cl_(C1[i + 1])) }
                    }
                    zf += WPTv
                }
            }
            @discardableResult func tri(_ a: [Float], _ m: Material) -> Mesh { let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(a, 3)); g.computeVertexNormals(); let o = Mesh(g, m); G.add(o); return o }
            tri(RV, revM); tri(PN, paneM).renderOrder = 2; if !SHD.isEmpty { tri(SHD, shM) }
        }
        // 4) 짐칸(좌우) + 승객 서비스 패널
        let binM = cabMat(["map": T.bin!, "roughness": 0.5]); T.bin.repeatV.set(1, 1)
        let binD = 0.58
        for sd in [-1.0, 1.0] {
            func prof(_ z: Double) -> [[Double]] {
                let xo = hw(z, yBb + 0.03) - 0.01, xt = hw(z, yBt) - 0.01, xi = xo - binD
                let p: [[Double]] = [[xt, yBt], [xi + 0.12, yBt + 0.01], [xi + 0.02, yBt - 0.06], [xi - 0.03, yBb + 0.18], [xi, yBb + 0.02], [xi + 0.05, yBb], [xo, yBb]]
                return sd > 0 ? p : p.map { [-$0[0], $0[1]] }.reversed()
            }
            let g = sweep(ZF + 0.05, ZA - 0.05, NZ * 2, prof); let uv = g.attributes["uv"]!, ps = g.attributes["position"]!
            for i in 0..<(uv.array.count / 2) { uv.array[i * 2] = Float(Double(uv.array[i * 2]) / 1.1); uv.array[i * 2 + 1] = Float(Double(ps.array[i * 3 + 2]) / 1.55) }
            // 문 면 텍스처: u=단면 거리 → 앞면 영역만 그림이 오도록(대략)
            for i in 0..<(uv.array.count / 2) { let t = uv.array[i * 2 + 1]; uv.array[i * 2 + 1] = Float(Double(uv.array[i * 2]) * 1.0); uv.array[i * 2] = t }
            CV.binSideG[sd] = g   // (문 열리는 짐칸으로 대체: binsBuild)
            // PSU 띠(짐칸 아래)
            let pg = sweep(ZF + 0.05, ZA - 0.05, NZ, { z in let xo = hw(z, yBb) - 0.01, xi = xo - binD + 0.08; return sd > 0 ? [[xi, yBb - 0.005], [xo - 0.12, yBb - 0.005]] : [[-xo + 0.12, yBb - 0.005], [-xi, yBb - 0.005]] })
            do { let u = pg.attributes["uv"]!, p = pg.attributes["position"]!; for i in 0..<(u.array.count / 2) { u.array[i * 2] = Float(Double(p.array[i * 3 + 2]) / 0.8); u.array[i * 2 + 1] = Float(Double(u.array[i * 2 + 1]) / (binD - 0.2)) } }
            G.add(Mesh(pg, cabMat(["map": T.psu!, "roughness": 0.6, "side": DoubleSide])))
        }
        // 5) 천장 + 간접조명 띠
        do {
            let ceilM = cabMat(["map": T.lining!, "roughness": 0.7, "side": DoubleSide])
            let g = sweep(Z0, Z1, NZ, { z in
                let xi = hw(z, yBb + 0.03) - 0.01 - binD + 0.12; var p: [[Double]] = []
                for j in 0...12 { let x = -xi + 2 * xi * Double(j) / 12; p.append([x, yC + 0.1 * (1 - pow(x / xi, 2))]) }
                return p
            }); G.add(Mesh(g, ceilM))
            for sd in [-1.0, 1.0] {
                let lg = sweep(Z0, Z1, NZ, { z in let xi = hw(z, yBb + 0.03) - 0.01 - binD + 0.12; return sd > 0 ? [[xi - 0.02, yC - 0.005], [xi + 0.08, yBt + 0.02]] : [[-xi - 0.08, yBt + 0.02], [-xi + 0.02, yC - 0.005]] })
                let sm = MeshBasicMaterial(["color": 0xe8f0ff, "side": DoubleSide, "fog": false]); STRIPM.append(sm); G.add(Mesh(lg, sm))
            }
            // 짐칸~천장 사이 막음 + 통로 천장 조명 줄
            for sd in [-1.0, 1.0] {
                G.add(Mesh(sweep(Z0, Z1, NZ, { z in let xi = hw(z, yBb + 0.03) - 0.01 - binD + 0.12, xt = hw(z, yBt) - 0.01; return sd > 0 ? [[xi + 0.08, yBt + 0.02], [xt, yBt]] : [[-xt, yBt], [-xi - 0.08, yBt + 0.02]] }), ceilM))
            }
        }
        // 6) 앞/뒤 칸막이
        do {
            let wallT = T.wall!
            for (z, face) in [(Z0, 1.0), (Z1, -1.0)] {
                let sh = Shape(), r = Ri(z), a0 = acos(Swift.max(-1, yF / r)), a1 = acos(Swift.min(1, (yC + 0.1) / r))
                sh.moveTo(-r * sin(a0), yF)
                for j in 0...16 { let a = a0 + (a1 - a0) * Double(j) / 16; sh.lineTo(-r * sin(a), r * cos(a)) }
                for j in stride(from: 16, through: 0, by: -1) { let a = a0 + (a1 - a0) * Double(j) / 16; sh.lineTo(r * sin(a), r * cos(a)) }
                sh.closePath()
                let g = ShapeGeometry(sh, 8), p = g.attributes["position"]!, u = g.attributes["uv"]!, W = hw(z, yF)
                for i in 0..<p.count { u.setXY(i, (p.getX(i) * face / (2 * Swift.min(W, 2.4)) + 0.5), (p.getY(i) - yF) / 2.2) }
                let m = Mesh(g, cabMat(["map": wallT, "roughness": 0.6])); m.position.z = z; if face < 0 { m.rotation.y = Double.pi }; G.add(m)
            }
        }
        // 7) 좌석
        let fab = cabMat(["map": T.fabric!, "vertexColors": true, "color": 0x2f4f86, "roughness": 0.85]), fabB = cabMat(["map": T.fabric!, "vertexColors": true, "color": 0x5a2d3a, "roughness": 0.7])
        let SG = seatGeo2()
        @discardableResult func mk(_ g: BufferGeometry, _ m: Material, _ list: [(Double, Double, [Double])]) -> InstancedMesh {
            let im = InstancedMesh(g, m, Swift.max(1, list.count)); let o = Object3D()
            for (i, q) in list.enumerated() { o.position.set(q.0, yF, q.1); o.rotation.set(0, 0, 0); o.scale.set(q.2[0], q.2[1], q.2[2]); o.updateMatrix(); im.setMatrixAt(i, o.matrix) }
            im.count = list.count; im.frustumCulled = false; G.add(im); return im
        }
        let seatL: [(Double, Double, [Double])] = seats.map { ($0.x, $0.z, $0.sc) }
        mk(SG.f, fabB, seats.filter { $0.b }.map { ($0.x, $0.z, $0.sc) }); mk(SG.f, fab, seats.filter { !$0.b }.map { ($0.x, $0.z, $0.sc) })
        mk(SG.h, cabMat(["vertexColors": true, "roughness": 0.45]), seatL); mk(SG.c, cabMat(["map": T.fabric!, "color": 0xf3f1ea, "roughness": 0.9]), seatL)
        mk(armGeo2(), cabMat(["vertexColors": true, "roughness": 0.5]), arms.map { ($0.x, $0.z, $0.sc) })
        // 다리 틀(좌석 묶음마다 2개) + 바닥 좌석 레일
        do {
            var legs: [(Double, Double, [Double])] = []; var railKeys: [String] = []; var rails: [String: (x: Double, z0: Double, z1: Double)] = [:]
            for rw in rows {
                let L_ = rw.b ? B1 : E1, sw = rw.b ? 0.64 : seatW, sc: [Double] = rw.b ? [1.3, 1.06, 1.2] : [1, 1, 1], hwz = hw(rw.z, yF + 0.65) - 0.08
                for b in L_.blk {
                    let ok = b.filter { abs($0) + (rw.b ? 0.32 : 0.245) < hwz }; if ok.isEmpty { continue }
                    let x0 = ok[0] - sw / 2, x1 = ok[ok.count - 1] + sw / 2, cx = (x0 + x1) / 2, bw = x1 - x0
                    for lx in (ok.count == 1 ? [cx - 0.18 * sc[0], cx + 0.18 * sc[0]] : [cx - bw * 0.3, cx + bw * 0.3]) {
                        legs.append((lx, rw.z, [1, sc[1], sc[2]]))
                        let k = (rw.b ? "b" : "e") + toFixed(lx, 2); var r = rails[k] ?? (x: lx, z0: 1e9, z1: -1e9)
                        r.z0 = Swift.min(r.z0, rw.z - 0.35); r.z1 = Swift.max(r.z1, rw.z + 0.35); if rails[k] == nil { railKeys.append(k) }; rails[k] = r
                    }
                }
            }
            mk(legGeo(), cabMat(["vertexColors": true, "roughness": 0.4, "metalness": 0.3]), legs)
            let rM = cabMat(["color": 0x8a9298, "roughness": 0.35, "metalness": 0.5])
            for k in railKeys { let r = rails[k]!; let m = Mesh(BoxGeometry(0.03, 0.008, r.z1 - r.z0), rM); m.position.set(r.x, yF + 0.004, (r.z0 + r.z1) / 2); G.add(m) }
        }
        // 통로 카펫 + 바닥 비상 유도등(통로 양쪽 띠)
        do {
            let bR = rows.filter { $0.b }, eR = rows.filter { !$0.b }, runM = cabMat(["map": T.runner!, "roughness": 0.95]), emM = MeshBasicMaterial(["color": 0xcfe6b6, "fog": false]), emD = cabMat(["color": 0x6c7378, "roughness": 0.5])
            func seg(_ axs: [Double], _ za: Double, _ zb: Double) {
                if zb <= za { return }
                for ax in axs {
                    let L = zb - za, g = PlaneGeometry(0.5, L); g.rotateX(-Double.pi / 2); let u = g.attributes["uv"]!; for i in 0..<u.count { u.setY(i, u.getY(i) * L / 1.6) }
                    let m = Mesh(g, runM); m.position.set(ax, yF + 0.003, (za + zb) / 2); G.add(m)
                    for s2 in [-1.0, 1.0] {
                        let d = Mesh(BoxGeometry(0.03, 0.006, L), emD); d.position.set(ax + s2 * 0.26, yF + 0.003, (za + zb) / 2); G.add(d)
                        let e = Mesh(BoxGeometry(0.014, 0.004, L - 0.02), emM); e.position.set(ax + s2 * 0.26, yF + 0.0065, (za + zb) / 2); G.add(e)
                    }
                }
            }
            let zb = !bR.isEmpty ? bR[bR.count - 1].z + 0.65 : Z0 + 0.4
            if !bR.isEmpty { seg(B1.aisles, Swift.max(Z0 + 0.25, ZF - 0.6), zb) }; if !eR.isEmpty { seg(E1.aisles, zb, Swift.min(Z1 - 0.25, ZA + 0.6)) }
        }
        // 벽 아래 공기 흡입 그릴(측벽 하단 띠)
        do {
            let gM = cabMat(["map": T.grille!, "roughness": 0.6, "side": DoubleSide])
            for sd in [-1.0, 1.0] {
                let g = sweep(ZF + 0.05, ZA - 0.05, NZ, { z in let a = hw(z, yF) - 0.005, b = hw(z, yF + 0.2) - 0.005; return sd > 0 ? [[a, yF], [b, yF + 0.2]] : [[-b, yF + 0.2], [-a, yF]] })
                let u = g.attributes["uv"]!, p = g.attributes["position"]!
                for i in 0..<(u.array.count / 2) { u.array[i * 2] = Float(Double(p.array[i * 3 + 2]) / 0.5); u.array[i * 2 + 1] = Float((Double(p.array[i * 3 + 1]) - yF) / 0.2) }
                G.add(Mesh(g, gM))
            }
        }
        // 가운데 짐칸(통로가 둘인 배치)
        if E1.blk.count >= 3 {
            let mb = E1.blk[1], xl = mb[0] - 0.16, xr = mb[mb.count - 1] + 0.16, yb = yF + 1.86, yt = yC + 0.06
            let za = Swift.max(Z0 + 0.6, ZF + 0.1), zb2 = Swift.min(Z1 - 0.4, ZA - 0.1)
            do {   // (원본: 만들기만 하고 장면에는 넣지 않음 — binsBuild 가 대체)
                let g = sweep(za, zb2, NZ, { _ in [[xl, yt], [xl, yb + 0.16], [xl + 0.03, yb + 0.03], [xl + 0.1, yb], [xr - 0.1, yb], [xr - 0.03, yb + 0.03], [xr, yb + 0.16], [xr, yt]] })
                let u = g.attributes["uv"]!, ps = g.attributes["position"]!
                for i in 0..<(u.array.count / 2) { let t = Double(ps.array[i * 3 + 2]) / 1.55; u.array[i * 2 + 1] = Float(Swift.min(1, Double(u.array[i * 2]) / 0.5)); u.array[i * 2] = Float(t) }
            }
            let bc = CabBinC(); bc.xl = xl; bc.xr = xr; bc.yb = yb; bc.yt = yt; CV.binC = bc
            let pg = sweep(za, zb2, NZ, { _ in [[xl + 0.12, yb - 0.004], [xr - 0.12, yb - 0.004]] })
            do { let u = pg.attributes["uv"]!, ps = pg.attributes["position"]!; for i in 0..<(u.array.count / 2) { u.array[i * 2 + 1] = Float(Double(u.array[i * 2]) / (xr - xl - 0.24)); u.array[i * 2] = Float(Double(ps.array[i * 3 + 2]) / 0.8) } }
            G.add(Mesh(pg, cabMat(["map": T.psu!, "roughness": 0.6, "side": DoubleSide])))
        }
        // 편의시설(화장실·갤리)
        CV.fac = facilities(FacArgs(G: G, hw: hw, Ri: Ri, yF: yF, yC: yC, Z0: Z0, Z1: Z1, ZF: ZF, ZA: ZA, fd: fd, ad: ad, E1: E1, B1: B1))
        CV.bins = binsBuild(BinArgs(G: G, hw: hw, yF: yF, yC: yC, yBb: yBb, yBt: yBt, binD: binD, Z0: Z0, Z1: Z1, ZF: ZF, ZA: ZA, E1: E1, B1: B1, binM: binM, C: E1.blk.count >= 3 ? CV.binC : nil))
        CV.ZF = ZF; CV.ZA = ZA; CV.plan = ["fd": fd, "ad": ad, "pitch": PLn.pitch, "need": need, "bus": rows.filter { $0.b }.count]
        // 좌석 등 화면(IFE)
        ifeBuild(G, seats, rows, yF)
        // 비상구 표시(앞뒤 칸막이 위)
        do {
            let ex = tex(256, 64, { g, w, h in g.fillStyle = "#0d6b2f"; g.fillRect(0, 0, w, h); g.fillStyle = "#fff"; g.font = "bold 40px sans-serif"; g.textAlign = "center"; g.fillText("EXIT", w / 2, 46) })
            for (zz, ry) in [(Z0 + 0.02, 0.0), (Z1 - 0.02, Double.pi)] { for sd in [-1.0, 1.0] { let m = Mesh(PlaneGeometry(0.3, 0.075), MeshBasicMaterial(["map": ex, "fog": false])); m.position.set(sd * 0.9, yC - 0.12, zz); m.rotation.y = ry; G.add(m) } }
        }
        fusN.add(G)
        do {
            let eco = rows.filter { !$0.b }; var zr = rows[0]; if !eco.isEmpty { zr = eco[0]; for b in eco.dropFirst() { if abs(b.z) < abs(zr.z) { zr = b } } }; let zM = zr.z
            var row: [(CabSeat, Int)] = []; for (i, q) in seats.enumerated() where !q.b && abs(q.z - zM) < 0.01 { row.append((q, i)) }
            row = row.enumerated().sorted { a, b in a.element.0.x != b.element.0.x ? a.element.0.x < b.element.0.x : a.offset < b.offset }.map { $0.element }
            CV.camSeats = Set(row.prefix(2).map { $0.1 })
        }
        CV.G = G; CV.fus = fusN; CV.s = s; CV.yF = yF; CV.Z0 = Z0; CV.Z1 = Z1; CV.seats = seats; CV.E1 = E1; CV.B1 = B1; CV.hw = hw; CV.rows = rows; CV.pax = -1; CV.paxIM = nil
        CV.n = ["seats": seats.count, "rows": rows.count, "eco": ECO.map { jn($0) }.joined(separator: "-"), "bus": BUS.map { jn($0) }.joined(separator: "-")]
        return G
    }
    /* ---------- 객실 조명 단계 + 승객 애니메이션 시간 ----------
     탑승·하차: 밝게 / 이착륙(고도 낮음): 어둡게 / 순항: 낮엔 보통, 밤엔 어둡고 따뜻한 색. */
    static let LC = Color()
    static func cabLight(_ dt: Double) {
        PT.number += dt
        let tu = Swift.min(1, (abs(0.0) + abs(st.turb)) * 0.5); PTU.number += (tu - PTU.number) * Swift.min(1, dt * 2)
        var ul = 0.3, ud = 0.38, warm = 0.0
        let night = NI
        if st.bd > 0 || !st.air && P.position.y < 60 && CV.pax <= 0 { ul = 0.34; ud = 0.42 }
        else if st.air && P.position.y < 900 { ul = 0.11; ud = 0.2; warm = 0.6 }
        else if st.air { ul = 0.3 - 0.17 * night; ud = 0.38 - 0.16 * night; warm = night * 0.8 }
        let k = Swift.min(1, dt * 1.5); UL.number += (ul - UL.number) * k; UD.number += (ud - UD.number) * k
        for m in STRIPM { m.color.setRGB(0.91, 0.94, 1).lerp(LC.setRGB(1, 0.82, 0.55), warm).multiplyScalar(0.45 + UL.number * 1.9) }
    }
    /* ---------- 승객 배치 ---------- */
    static var PAXGv: (m: [BufferGeometry], f: [BufferGeometry])? = nil, PAXfail = false
    static var HAIR: [String: Object3D] = [:], HAIRtried = false, HAIRok = false
    static let HAIRF = ["simpleparted", "buzzed", "beard", "long", "buns"]
    static func loadHair() {
        if HAIRtried { return }; HAIRtried = true; HAIR = [:]; let gl = GLTFLoader(); var left = HAIRF.count
        for k in HAIRF {
            gl.load("assets/people/hair_" + k + ".glb", { g in HAIR[k] = g.scene; left -= 1; if left == 0 { HAIRok = true } }, { _ in left -= 1; if left == 0 { HAIRok = true } })
        }
    }
    // 머리 모양 조합: 남(가르마/짧은 머리/수염 조합), 여(긴 머리/올림머리)
    static let VARm: [[String]] = [["simpleparted"], ["buzzed"], ["simpleparted", "beard"], ["buzzed", "beard"], ["simpleparted"]], VARf: [[String]] = [["long"], ["buns"], ["long"]]
    static func paxGeo() -> (m: [BufferGeometry], f: [BufferGeometry])? {
        if PAXGv != nil || PAXfail { return PAXGv }
        let pe = PEOPLE; if !pe.ready || pe.male == nil { return nil }; loadHair(); if !HAIRok { return nil }
        var hm: [String: Object3D] = [:], hf: [String: Object3D] = [:]
        for k in ["simpleparted", "buzzed", "beard"] { if let h = HAIR[k] { hm[k] = h } }
        for k in ["long", "buns"] { if let h = HAIR[k] { hf[k] = h } }
        let bm = bakeSeated(pe.male!, hm), bf = bakeSeated(pe.female!, hf)
        PAXGv = (VARm.map { bm($0) }, VARf.map { bf($0) }); return PAXGv
    }
    static let SHIRTS = [0x2b4a7a, 0xb03a2e, 0x2f6b45, 0xe8e4da, 0x333840, 0x7a4a8c, 0xc8a24a, 0x4a7fa8, 0x8a8f96, 0x1f2a3a, 0xf2efe8, 0x5c3a2e], PANTS = [0x1f2a3a, 0x2b2f36, 0x3e4a5c, 0x5a4a3a, 0x22262b, 0x6b6f75],
        HAIRC = [0x0e0b0a, 0x16110e, 0x1e1611, 0x2b1d14, 0x3e2a1c, 0x5a3f28, 0x8a6a45, 0x6e6e70]
    /* 승객 배치: 실제 탑승 인원만큼, 비행마다 다른 무작위 좌석.
     - 좌석 순서·외모는 비행마다 바뀌는 시드(탑승 인원 st.bn + 누적 운항 횟수)로 섞음 → 같은 비행 안에서는 시점을 다시 열어도 그대로.
     - 시드마다 한 번만 모두 만들고, 인원이 바뀌면 그룹별 표시 개수(count)만 바꿈(탑승·하차 중에도 매 프레임 다시 만들지 않음). */
    static func paxSeed() -> Int {
        if CV.force != nil { return 7 }
        return ((Int(st.bn) * 7919 + Int(TOT[0]) * 104729) % 1000003) + 11
    }
    static func rng(_ seed: Int) -> () -> Double {
        var a = Int32(truncatingIfNeeded: seed)
        return {
            a = a &+ 0x6D2B79F5
            var t = (a ^ Int32(bitPattern: UInt32(bitPattern: a) >> 15)) &* (1 | a)
            t = (t &+ ((t ^ Int32(bitPattern: UInt32(bitPattern: t) >> 7)) &* (61 | t))) ^ t
            return Double(UInt32(bitPattern: t ^ Int32(bitPattern: UInt32(bitPattern: t) >> 14))) / 4294967296
        }
    }
    static func paxBuild(_ seed: Int) {
        let G = CV.G!, pg = paxGeo()!
        if let old = CV.paxIM { for m in old { G.remove(m); m.geometry.dispose(); m.dispose() } }
        CV.paxIM = []; CV.paxSeed = seed
        let R_ = rng(seed); var idx: [Int] = []
        for i in 0..<CV.seats.count where !(CV.camSeats?.contains(i) ?? false) { idx.append(i) }
        var i = idx.count - 1
        while i > 0 { let j = Int(floor(R_() * Double(i + 1))); idx.swapAt(i, j); i -= 1 }   // 무작위 탑승 순서
        var A: [[Double]] = []
        for _ in 0..<CV.seats.count { var a: [Double] = []; for _ in 0..<8 { a.append(R_()) }; A.append(a) }   // 좌석별 외모 난수
        let pe = PEOPLE; var groups: [String: [(Int, Int)]] = [:]; var gkeys: [String] = []
        for (rk, i) in idx.enumerated() {
            let a = A[i], fem = a[0] < 0.45, dark = a[1] < 0.25, vi = Int(floor(a[2] * Double(fem ? VARf.count : VARm.count))), k = (fem ? "f" : "m") + (dark ? "d" : "l") + String(vi)
            if groups[k] == nil { groups[k] = []; gkeys.append(k) }; groups[k]!.append((i, rk))
        }
        let o = Object3D()
        for k in gkeys {
            let list = groups[k]!, fem = k.hasPrefix("f"), src = fem ? pe.female! : pe.male!; let kc = Array(k)
            let map = src.tex[kc[1] == "d" ? 1 : 0], g = (fem ? pg.f : pg.m)[Int(String(k.dropFirst(2)))!].clone()
            var sh = [Float](repeating: 0, count: list.count * 3), pa = sh, hc = sh; let c = Color()
            for (j, it) in list.enumerated() {
                let a = A[it.0]
                c.setHex(SHIRTS[Int(floor(a[3] * Double(SHIRTS.count)))]); sh[j * 3] = Float(c.r); sh[j * 3 + 1] = Float(c.g); sh[j * 3 + 2] = Float(c.b)
                c.setHex(PANTS[Int(floor(a[4] * Double(PANTS.count)))]); pa[j * 3] = Float(c.r); pa[j * 3 + 1] = Float(c.g); pa[j * 3 + 2] = Float(c.b)
                let hr = a[5]; c.setHex(HAIRC[hr < 0.86 ? Int(floor(hr / 0.86 * 4)) : 4 + Int(floor((hr - 0.86) / 0.14 * 4))]); hc[j * 3] = Float(c.r); hc[j * 3 + 1] = Float(c.g); hc[j * 3 + 2] = Float(c.b)
            }
            g.setAttribute("aShirt", InstancedBufferAttribute(sh, 3)); g.setAttribute("aPants", InstancedBufferAttribute(pa, 3)); g.setAttribute("aHairC", InstancedBufferAttribute(hc, 3))
            let im = InstancedMesh(g, paxMat(map), list.count)
            for (j, it) in list.enumerated() {
                let q = CV.seats[it.0], a = A[it.0]
                o.position.set(q.x, CV.yF + (q.b ? 0.03 : 0), q.z + (q.b ? 0.06 : 0)); o.rotation.set(0, (a[6] - 0.5) * 0.12, 0); o.scale.setScalar(0.97 + a[7] * 0.05); o.updateMatrix(); im.setMatrixAt(j, o.matrix)
            }
            im.userData["rk"] = list.map { $0.1 }; im.count = 0; im.frustumCulled = false; G.add(im); CV.paxIM!.append(im)
        }
    }
    static func setPax(_ n0: Double) {
        guard CV.G != nil else { return }
        guard let _ = paxGeo() else { return }
        let n = Swift.max(0, Swift.min(Int(n0), CV.seats.count - (CV.camSeats?.count ?? 0)))
        if n > 0 { let sd = paxSeed(); if sd != CV.paxSeed || CV.paxIM == nil || CV.paxIM!.isEmpty { paxBuild(sd); CV.pax = -1 } }
        if Double(n) == CV.pax { return }
        CV.pax = Double(n)
        if let ims = CV.paxIM { for im in ims { let r = im.userData["rk"] as! [Int]; var c = 0; while c < r.count && r[c] < n { c += 1 }; im.count = c } }
        CV.n["pax"] = n
    }
    // 지금 기내 인원: 탑승 중(진행률×인원) / 탑승 완료(st.pax) / 하차 중(남은 비율) / 자유 비행 0
    static func paxNow() -> Double {
        if let f = CV.force { return f }
        if st == nil || CFG.free { return 0 }
        if st.pax > 0 { return st.bd > 0 ? jsRound(st.pax * (1 - st.bd)) : st.pax }
        if st.bd > 0 && st.bn != 0 { return jsRound(st.bn * st.bd) }
        return 0
    }
}
