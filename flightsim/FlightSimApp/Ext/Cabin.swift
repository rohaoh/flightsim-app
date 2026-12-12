// js/ext/84-cabin.js 변환 (1/4): 상태·재질·텍스처·기하 보조·좌석 기하·승객 굽기
/* ===== 여객 객실(실내) + 객실 시점 =====
 - 동체(fus) 안에 객실을 만든다: 바닥 카펫·통로, 곡면 측벽(창 구멍), 창 리빌(터널)·안쪽 유리·창 가리개, 머리 위 짐칸, 승객 서비스 패널(독서등),
   천장·간접 조명 띠, 앞/뒤 칸막이(화장실·갤리 문), 좌석(비즈니스+이코노미, 인스턴싱), 좌석 등 화면, 승객(앉은 자세로 구운 3D 사람, 인스턴싱).
 - 동체 반경(acRad)과 창 위치(z −6~6.5, 높이 .43)는 기존 기체 코드와 같은 식을 써서 맞춘다. 기체 크기(TY.s)에 따라 좌석 배치(2-4-2 / 3-3 …)를 고른다.
 - 승객 수: 탑승 완료 st.pax, 탑승 중이면 예약 인원 × 진행률. 자유 비행(승객 없음)이면 빈 객실.
 - 객실 시점(툴바 '객실' 버튼): 창가석 → 통로(앞에서 뒤로) → 끔. 끌어서 둘러보기. 이 시점에서만 객실을 그리고, 바깥 창 그림(가짜 실내 텍스처)은 숨겨 실제 바깥이 보이게.
 - 기존 코드는 수정하지 않는다(build·camU 를 감싸기만). ?nocabin 으로 끄기.
 변환 메모: 모듈 전역(IIFE 지역 변수)은 `enum CAB` 의 static 멤버, CV(window.CABV)는 `CABV: CABVT`. 파일은 Cabin / CabinIfe / CabinMake / CabinView 4개로 나눔.
 셰이더 조각은 GLSL 대신 MSL 규약(@attribute/@varying, u.이름, float2/float3/float4). */
import Foundation

final class CabSeat { var x: Double, z: Double, sc: [Double], b: Bool; init(_ x: Double, _ z: Double, _ sc: [Double], _ b: Bool) { self.x = x; self.z = z; self.sc = sc; self.b = b } }
final class CabArm { var x: Double, z: Double, sc: [Double]; init(_ x: Double, _ z: Double, _ sc: [Double]) { self.x = x; self.z = z; self.sc = sc } }
final class CabRow { var z: Double, b: Bool; init(_ z: Double, _ b: Bool) { self.z = z; self.b = b } }
struct CabLay { var x: [Double]; var blk: [[Double]]; var aisles: [Double] }
final class CabIfeT {
    var n = 0; var kinds: [String: Int] = [:]; var scr: [String: InstancedMesh] = [:]; var faceIM: InstancedMesh? = nil
    var kind: IfeBox<String>; var bright: IfeBox<Double>; var apply: () -> Void = {}; var s2: IFE2Inst? = nil
    init(_ kind: IfeBox<String>, _ bright: IfeBox<Double>) { self.kind = kind; self.bright = bright }
}
final class CabLav { var door: Mesh, fold: Group, ind: Mesh; var occ = false, t: Double
    init(_ door: Mesh, _ fold: Group, _ ind: Mesh, _ t: Double) { self.door = door; self.fold = fold; self.ind = ind; self.t = t } }
final class CabFac { var lav: [CabLav] = []; var signs: [Mesh] = [] }
final class CabPlan { var rows: [CabRow] = [], fd = 0.0, ad = 0.0, pitch = 0.0, need = 0.0; var seats: [CabSeat] = [], arms: [CabArm] = []; var bus = 0 }
final class CabBinDoor { var pv: Group, face: Double, owner: String, zc: Double; var cur = 1.0, tgt = 1.0, dl = 0.0
    init(_ pv: Group, _ face: Double, _ owner: String, _ zc: Double) { self.pv = pv; self.face = face; self.owner = owner; self.zc = zc } }
final class CabBins { var doors: [CabBinDoor] = []; var bags: InstancedMesh? = nil; var N = 0 }
final class CabCrew {
    var w: PersonGroup, ex: Double, bx: Double, z: Double, z1: Double, own: [String], zbx: Double
    var reach = 0.0, wait = 0.0, rt = 0.0, r = 0.0, armS = 0.0; var door: CabBinDoor? = nil
    init(_ w: PersonGroup, _ ex: Double, _ bx: Double, _ z: Double, _ z1: Double, _ own: [String], _ zbx: Double) { self.w = w; self.ex = ex; self.bx = bx; self.z = z; self.z1 = z1; self.own = own; self.zbx = zbx }
}
final class CabBinC { var xl = 0.0, xr = 0.0, yb = 0.0, yt = 0.0 }

/// window.CABV (CV)
final class CABVT {
    var on = false, seat = 0
    var G: Group? = nil, fus: Object3D? = nil
    var ly = 0.0, lp = 0.0, pax = -1.0
    var n: [String: Any] = [:]
    var s = 1.0, yF = 0.0, Z0 = 0.0, Z1 = 0.0, ZF: Double? = nil, ZA: Double? = nil
    var seats: [CabSeat] = [], rows: [CabRow] = []
    var E1 = CabLay(x: [], blk: [], aisles: []), B1 = CabLay(x: [], blk: [], aisles: [])
    var hw: (Double, Double) -> Double = { _, _ in 0 }
    var plan: [String: Any] = [:]
    var fac: CabFac? = nil, bins: CabBins? = nil
    var ife: CabIfeT? = nil
    var ifeTap: (Intersection) -> Bool = { _ in false }
    var force: Double? = nil
    var paxSeed: Int? = nil, paxIM: [InstancedMesh]? = nil, camSeats: Set<Int>? = nil
    var wx = 0.0, wz = 0.0, wt = 0.0, wv = 0.0, wy = 0.0, abd = 1.0
    var binC: CabBinC? = nil
    var binSideG: [Double: BufferGeometry] = [:]
}
var CABV: CABVT? = nil

/// 지도(비행 화면) 등 단순 색 문자열용
private func jn(_ x: Double) -> String { return jsNumberString(x) }

enum CAB {
    static let L = Vector3(), Q = Quaternion(), E = Euler()
    static let UL = UniformValue(0.3), UD = UniformValue(0.38), PT = UniformValue(0.0), PTU = UniformValue(0.0)   // PT: 승객 애니메이션 시간, PTU: 난기류 세기
    static var STRIPM: [MeshBasicMaterial] = []   // 객실 조명(자체 발광 비율)
    static var CV: CABVT { return CABV! }
    /* ---------- 재질 ---------- */
    static func cabMat(_ o: [String: Any], _ extra: ((ShaderPatch) -> Void)? = nil) -> MeshStandardMaterial {
        var p: [String: Any] = ["roughness": 0.8, "metalness": 0, "fog": false]
        for (k, v) in o { p[k] = v }
        let m = MeshStandardMaterial(p)
        m.onBeforeCompile = { sh in
            sh.uniforms["uCabL"] = UL; sh.uniforms["uCabD"] = UD
            sh.fragmentShader = sh.fragmentShader
                .replacingOccurrences(of: "#include <emissivemap_fragment>", with: "#include <emissivemap_fragment>\ntotalEmissiveRadiance+=diffuseColor.rgb*u.uCabL;")
                // 바깥 해·하늘빛은 동체에 가려 일부만 들어옴(객실 안은 객실 조명 위주)
                .replacingOccurrences(of: "#include <aomap_fragment>", with: "reflectedLight.directDiffuse*=u.uCabD;reflectedLight.indirectDiffuse*=u.uCabD;reflectedLight.directSpecular*=u.uCabD;reflectedLight.indirectSpecular*=u.uCabD;\n#include <aomap_fragment>")
            extra?(sh)
        }
        let key = "cab" + (extra != nil ? "x" : "")
        m.customProgramCacheKey = { key }
        return m
    }
    static func tex(_ w: Int, _ h: Int, _ fn: @MainActor (Canvas2DContext, Double, Double) -> Void, _ rx: Double? = nil, _ ry: Double? = nil) -> CanvasTexture {
        let c = Canvas2D(w, h); let g = c.getContext("2d"); fn(g, Double(w), Double(h))
        let t = CanvasTexture(c); t.colorSpace = SRGBColorSpace; t.wrapS = RepeatWrapping; t.wrapT = RepeatWrapping; t.anisotropy = 8
        if let rx = rx, rx != 0 { t.repeatV.set(rx, ry ?? 1) }
        return t
    }
    static func rnd(_ a: Double, _ b: Double) -> Double { let q: Double = rnd01(); return a + q * (b - a) }
    static func noise(_ g: Canvas2DContext, _ w: Double, _ h: Double, _ n: Int, _ a: Double) {
        for _ in 0..<n {
            let q: Double = rnd01()
            g.fillStyle = q < 0.5 ? "rgba(255,255,255," + jn(rnd(0.01, a)) + ")" : "rgba(0,0,0," + jn(rnd(0.01, a * 1.5)) + ")"
            let x = rnd(0, w), y = rnd(0, h), ww = rnd(1, 2.5), hh = rnd(1, 2.5)
            g.fillRect(x, y, ww, hh)
        }
    }
    final class Texs {
        var carpet: CanvasTexture!, runner: CanvasTexture!, grille: CanvasTexture!, fabric: CanvasTexture!, lining: CanvasTexture!
        var bin: CanvasTexture!, psu: CanvasTexture!, wall: CanvasTexture!
    }
    static var TXv: Texs? = nil
    static func texs() -> Texs {
        if let t = TXv { return t }
        let T = Texs()
        T.carpet = tex(512, 512, { g, w, h in
            g.fillStyle = "#34405a"; g.fillRect(0, 0, w, h)   // 섞인 털(헤더) + 항공사 카펫 무늬(작은 마름모 + 점 줄)
            for _ in 0..<60000 { let l = rnd(-30, 30); g.fillStyle = "rgba(" + jn(70 + l) + "," + jn(88 + l) + "," + jn(120 + l) + ",.35)"; let x = rnd(0, w), y = rnd(0, h), ww = rnd(1, 2.5), hh = rnd(1, 2.5); g.fillRect(x, y, ww, hh) }
            for j in 0..<8 { for i in 0..<8 {
                let x = Double(i * 64 + (j % 2 != 0 ? 32 : 0)), y = Double(j * 64 + 32)
                g.strokeStyle = "rgba(170,190,225,.22)"; g.lineWidth = 2.5; g.beginPath(); g.moveTo(x - 9, y); g.lineTo(x, y - 9); g.lineTo(x + 9, y); g.lineTo(x, y + 9); g.closePath(); g.stroke()
                g.fillStyle = "rgba(205,175,110,.35)"; g.beginPath(); g.arc(x, y, 2.2, 0, 7); g.fill()
            } }
            for _ in 0..<1500 { g.fillStyle = "rgba(0,0,0,.12)"; let x = rnd(0, w), y = rnd(0, h), ww = rnd(1, 3), hh = rnd(1, 3); g.fillRect(x, y, ww, hh) }
        }, 1, 1)
        T.runner = tex(128, 512, { g, w, h in
            g.fillStyle = "#283247"; g.fillRect(0, 0, w, h)
            for _ in 0..<16000 { let l = rnd(-25, 25); g.fillStyle = "rgba(" + jn(60 + l) + "," + jn(74 + l) + "," + jn(104 + l) + ",.35)"; let x = rnd(0, w), y = rnd(0, h), ww = rnd(1, 2.5), hh = rnd(1, 2.5); g.fillRect(x, y, ww, hh) }
            g.fillStyle = "rgba(205,175,110,.45)"; g.fillRect(10, 0, 3, h); g.fillRect(w - 13, 0, 3, h); g.strokeStyle = "rgba(170,190,225,.18)"; g.lineWidth = 2
            var y = 32.0; while y < h { g.beginPath(); g.moveTo(w / 2 - 14, y); g.lineTo(w / 2, y - 14); g.lineTo(w / 2 + 14, y); g.lineTo(w / 2, y + 14); g.closePath(); g.stroke(); y += 64 }
        })
        T.grille = tex(256, 64, { g, w, h in
            g.fillStyle = "#b9bec2"; g.fillRect(0, 0, w, h); noise(g, w, h, 800, 0.04); g.fillStyle = "#3a3f44"
            var x = 8.0; while x < w - 8 { g.fillRect(x, 18, 4, 30); x += 8 }
            g.fillStyle = "rgba(0,0,0,.25)"; g.fillRect(0, 0, w, 2)
        })
        T.fabric = tex(256, 256, { g, w, h in
            g.fillStyle = "#f4f4f4"; g.fillRect(0, 0, w, h)   // 능직(사선 결) + 섞인 실 + 작은 무늬
            for y in 0..<Int(h) { var x = 0; while x < Int(w) { let t = ((x >> 1) + y) % 4 < 2 ? 0 : 1; g.fillStyle = t != 0 ? "rgba(0,0,0,.07)" : "rgba(255,255,255,.06)"; g.fillRect(Double(x), Double(y), 2, 1); x += 2 } }
            for _ in 0..<2600 { let q: Double = rnd01(); g.fillStyle = q < 0.5 ? "rgba(0,0,0,.10)" : "rgba(255,255,255,.12)"; let x = rnd(0, w), y = rnd(0, h), ww = rnd(2, 6); g.fillRect(x, y, ww, 1) }
            g.fillStyle = "rgba(0,0,0,.09)"
            for j in 0..<4 { for i in 0..<4 { let x = Double(i * 64 + (j % 2 != 0 ? 32 : 0) + 16), y = Double(j * 64 + 32); g.fillRect(x - 5, y - 1, 10, 2); g.fillRect(x - 1, y - 5, 2, 10) } }
        }, 4, 4)
        T.lining = tex(256, 256, { g, w, h in
            g.fillStyle = "#eef0ee"; g.fillRect(0, 0, w, h); noise(g, w, h, 3500, 0.03)
            g.fillStyle = "rgba(0,0,0,.016)"; var i = -h; while i < w { g.fillRect(i, 0, 1, h); i += 4 }
            g.strokeStyle = "rgba(0,0,0,.13)"; g.lineWidth = 2; g.beginPath(); g.moveTo(0, 1); g.lineTo(w, 1); g.moveTo(1, 0); g.lineTo(1, h); g.stroke()
            g.strokeStyle = "rgba(255,255,255,.5)"; g.lineWidth = 1; g.beginPath(); g.moveTo(0, 3.5); g.lineTo(w, 3.5); g.moveTo(3.5, 0); g.lineTo(3.5, h); g.stroke()
        }, 1, 1)
        T.bin = tex(512, 128, { g, w, h in
            let gr = g.createLinearGradient(0, 0, 0, h); gr.addColorStop(0, "#f4f5f3"); gr.addColorStop(1, "#dfe2e0"); g.fillStyle = gr; g.fillRect(0, 0, w, h); noise(g, w, h, 2500, 0.03)
            g.fillStyle = "rgba(0,0,0,.28)"; g.fillRect(0, 0, 3, h); g.fillRect(w - 3, 0, 3, h); g.fillStyle = "#b9bfc3"; g.fillRect(w / 2 - 40, h - 26, 80, 12); g.fillStyle = "#8a9399"; g.fillRect(w / 2 - 34, h - 23, 68, 6)
            g.fillStyle = "rgba(0,0,0,.07)"; g.fillRect(0, h - 6, w, 6)
        })
        T.psu = tex(256, 64, { g, w, h in
            g.fillStyle = "#e3e6e4"; g.fillRect(0, 0, w, h); g.fillStyle = "rgba(0,0,0,.2)"; g.fillRect(0, 0, w, 2); g.fillRect(0, h - 2, w, 2)
            for x in [38.0, 88.0, 138.0] { g.fillStyle = "#c9cfd2"; g.beginPath(); g.arc(x, 22, 11, 0, 7); g.fill(); g.fillStyle = "#9ba3a8"; g.beginPath(); g.arc(x, 22, 5, 0, 7); g.fill(); g.fillStyle = "#fff8e2"; g.beginPath(); g.arc(x, 46, 6, 0, 7); g.fill() }
            g.fillStyle = "#2b2f33"; g.fillRect(180, 12, 56, 40); g.fillStyle = "#f4f4f4"; g.font = "bold 9px sans-serif"; g.textAlign = "center"; g.fillText("NO SMOKING", 208, 28); g.fillText("FASTEN", 208, 40); g.fillText("SEAT BELT", 208, 49)
        })
        T.wall = tex(512, 256, { g, w, h in
            g.fillStyle = "#e9ebe8"; g.fillRect(0, 0, w, h); noise(g, w, h, 6000, 0.03)
            // 화장실 문 2개 + 갤리 커튼 + 안내 화면 (원본의 door() 보조 함수는 정의만 있고 호출되지 않음)
            g.fillStyle = "#38465a"; g.fillRect(170, 30, 172, 226)
            var x = 170.0; while x < 342 { g.fillStyle = jsMod(x, 20) != 0 ? "rgba(255,255,255,.06)" : "rgba(0,0,0,.12)"; g.fillRect(x, 30, 5, 226); x += 10 }
            g.fillStyle = "#0b0e12"; g.fillRect(196, 52, 120, 70); g.fillStyle = "#14375a"; g.fillRect(200, 56, 112, 62); g.strokeStyle = "#4fb3ff"; g.lineWidth = 2; g.beginPath(); g.moveTo(208, 106); g.quadraticCurveTo(250, 62, 302, 72); g.stroke(); g.fillStyle = "#fff"; g.font = "bold 10px sans-serif"; g.fillText("MOVING MAP", 256, 114)
        })
        TXv = T; return T
    }
    /* ---------- 기하 보조 ---------- */
    // 단면(profile) 을 z 방향으로 쓸어 만든 면. prof(z) → [[x,y],...] (미터)
    static func sweep(_ z0: Double, _ z1: Double, _ nz: Int, _ prof: (Double) -> [[Double]], _ vScale: Double = 1) -> BufferGeometry {
        var pos: [Float] = [], uv: [Float] = [], ix: [UInt32] = []; var np = 0
        for i in 0...nz {
            let z = z0 + (z1 - z0) * Double(i) / Double(nz), pr = prof(z); np = pr.count; var s = 0.0
            for j in 0..<np {
                if j != 0 { s += hypot(pr[j][0] - pr[j - 1][0], pr[j][1] - pr[j - 1][1], 0) }
                pos.append(Float(pr[j][0])); pos.append(Float(pr[j][1])); pos.append(Float(z)); uv.append(Float(s)); uv.append(Float(z * vScale))
            }
        }
        for i in 0..<nz { for j in 0..<(np - 1) { let a = UInt32(i * np + j), b = a + UInt32(np); ix.append(contentsOf: [a, a + 1, b, b, a + 1, b + 1]) } }
        let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(pos, 3)); g.setAttribute("uv", BufferAttribute(uv, 2)); g.setIndex(ix); g.computeVertexNormals(); return g
    }
    static func rb(_ w: Double, _ h: Double, _ d: Double, _ r0: Double) -> BufferGeometry {
        let r = Swift.min(r0, w / 2 - 0.001, h / 2 - 0.001); let s = Shape(), a = w / 2 - r, b = h / 2 - r
        s.moveTo(-a, -h / 2); s.lineTo(a, -h / 2); s.quadraticCurveTo(w / 2, -h / 2, w / 2, -b); s.lineTo(w / 2, b); s.quadraticCurveTo(w / 2, h / 2, a, h / 2); s.lineTo(-a, h / 2); s.quadraticCurveTo(-w / 2, h / 2, -w / 2, b); s.lineTo(-w / 2, -b); s.quadraticCurveTo(-w / 2, -h / 2, -a, -h / 2)
        let bv = Swift.min(r * 0.7, d / 2 - 0.001), dp = Swift.max(0.001, d - 2 * bv)
        let g = ExtrudeGeometry(s, ExtrudeOptions(curveSegments: 4, depth: dp, bevelEnabled: true, bevelThickness: bv, bevelSize: bv * 0.8, bevelSegments: 3)); g.translate(0, 0, -dp / 2); return g
    }
    // 여러 조각을 정점색과 함께 하나로
    static func merge(_ parts: [(BufferGeometry, Color, Matrix4?)]) -> BufferGeometry {
        var P: [Float] = [], N: [Float] = [], U: [Float] = [], Cc: [Float] = []
        for (g0, col, m) in parts {
            let g = g0.index != nil ? g0.toNonIndexed() : g0.clone(); if let m = m { g.applyMatrix4(m) }; if g.attributes["normal"] == nil { g.computeVertexNormals() }
            let p = g.attributes["position"]!, n = g.attributes["normal"]!, u = g.attributes["uv"]
            for i in 0..<p.count {
                P.append(Float(p.getX(i))); P.append(Float(p.getY(i))); P.append(Float(p.getZ(i))); N.append(Float(n.getX(i))); N.append(Float(n.getY(i))); N.append(Float(n.getZ(i)))
                U.append(u != nil ? Float(u!.getX(i)) : 0); U.append(u != nil ? Float(u!.getY(i)) : 0); Cc.append(Float(col.r)); Cc.append(Float(col.g)); Cc.append(Float(col.b))
            }
        }
        let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(P, 3)); g.setAttribute("normal", BufferAttribute(N, 3)); g.setAttribute("uv", BufferAttribute(U, 2)); g.setAttribute("color", BufferAttribute(Cc, 3)); return g
    }
    static func M4(_ x: Double, _ y: Double, _ z: Double, _ rx: Double = 0, _ ry: Double = 0, _ rz: Double = 0, _ sx: Double = 1, _ sy: Double = 1, _ sz: Double = 1) -> Matrix4 {
        return Matrix4().compose(Vector3(x, y, z), Quaternion().setFromEuler(Euler(rx, ry, rz)), Vector3(sx, sy, sz))
    }
    static func col(_ h: Int) -> Color { return Color(h) }
    /* 좌석 하나(원점: 좌석 중앙 바닥, 승객은 −z 를 봄) */
    static func seatGeo() -> BufferGeometry {
        let F = col(0xffffff), SH = col(0x9aa3aa), MT = col(0x5c646b), HR = col(0xf2f2ee)   // F: 직물(재질 색이 곱해짐)
        return merge([
            (BoxGeometry(0.035, 0.36, 0.035), MT, M4(-0.15, 0.2, -0.16)), (BoxGeometry(0.035, 0.36, 0.035), MT, M4(0.15, 0.2, -0.16)),
            (BoxGeometry(0.035, 0.36, 0.035), MT, M4(-0.15, 0.2, 0.16)), (BoxGeometry(0.035, 0.36, 0.035), MT, M4(0.15, 0.2, 0.16)),
            (BoxGeometry(0.36, 0.03, 0.36), MT, M4(0, 0.36, 0)),
            (rb(0.45, 0.12, 0.48, 0.045), F, M4(0, 0.44, -0.02)),
            (rb(0.44, 0.74, 0.1, 0.05), F, M4(0, 0.86, 0.26, 0.2, 0, 0)),
            (rb(0.45, 0.72, 0.035, 0.03), SH, M4(0, 0.85, 0.325, 0.2, 0, 0)),
            (rb(0.32, 0.17, 0.02, 0.02), HR, M4(0, 1.11, 0.25, 0.2, 0, 0)),
            (BoxGeometry(0.3, 0.02, 0.2), SH, M4(0, 0.86, 0.34, 0.2 + Double.pi / 2 * 0, 0, 0))])
    }
    static func armGeo() -> BufferGeometry {
        return merge([(rb(0.05, 0.05, 0.42, 0.02), col(0x6d757c), M4(0, 0.64, 0.0)), (BoxGeometry(0.03, 0.26, 0.03), col(0x5c646b), M4(0, 0.5, 0.16))])
    }
    /* 좌석 v2(실제 이코노미 좌석처럼): 직물(방석·등판·머리받침) / 딱딱한 부분(등 덮개·트레이·주머니·프레임) / 머리받침 흰 커버 — 3개로 나눠 재질을 따로 */
    static func seatGeo2() -> (f: BufferGeometry, h: BufferGeometry, c: BufferGeometry) {
        let SH = col(0xd5d9dc), SD = col(0xaab1b7), MT = col(0x8f979d), DK = col(0x24282c), PK = col(0x3c4247), F = col(0xffffff)
        let SM = M4(0, 0.86, 0.30, 0.2)
        func at(_ x: Double, _ y: Double, _ z: Double, _ rx: Double = 0, _ ry: Double = 0, _ rz: Double = 0) -> Matrix4 { return SM.clone().multiply(M4(x, y, z, rx, ry, rz)) }
        func cy(_ r: Double, _ l: Double, _ s: Int = 10) -> BufferGeometry { return CylinderGeometry(r, r, l, s) }
        let f = merge([
            (rb(0.44, 0.09, 0.44, 0.04), F, M4(0, 0.455, 0)),                      // 방석
            (cy(0.048, 0.43, 14), F, M4(0, 0.452, -0.2, 0, 0, Double.pi / 2)),     // 앞쪽 둥근 모서리(무릎 받침)
            (rb(0.42, 0.3, 0.09, 0.04), F, at(0, -0.19, -0.065)),                  // 허리 받침(두꺼움)
            (rb(0.42, 0.36, 0.07, 0.033), F, at(0, 0.1, -0.05)),                   // 등판 위
            (rb(0.34, 0.17, 0.08, 0.04), F, at(0, 0.27, -0.055)),                  // 머리받침
            (rb(0.06, 0.17, 0.09, 0.025), F, at(-0.19, 0.27, -0.065, 0, 0.35, 0)), (rb(0.06, 0.17, 0.09, 0.025), F, at(0.19, 0.27, -0.065, 0, -0.35, 0))])   // 머리받침 날개
        let h = merge([
            (rb(0.45, 0.68, 0.03, 0.03), SH, at(0, 0, 0.006)),                     // 등 덮개(플라스틱)
            (rb(0.36, 0.22, 0.016, 0.012), SD, at(0, -0.14, 0.029)),               // 트레이 테이블(접힌 상태)
            (BoxGeometry(0.3, 0.004, 0.004), DK, at(0, -0.25, 0.038)),             // 트레이 아래 틈
            (rb(0.045, 0.016, 0.014, 0.006), DK, at(0, -0.017, 0.035)),            // 트레이 걸쇠
            (rb(0.04, 0.03, 0.02, 0.008), SD, at(0.16, 0.25, 0.028)),              // 옷걸이 고리
            (rb(0.42, 0.15, 0.035, 0.012), PK, M4(0, 0.43, 0.27)),                 // 좌석 주머니
            (BoxGeometry(0.4, 0.012, 0.006), DK, M4(0, 0.502, 0.29)),              // 주머니 고무줄
            (rb(0.44, 0.045, 0.42, 0.015), SD, M4(0, 0.39, 0)),                    // 방석 아래 덮개
            (BoxGeometry(0.22, 0.035, 0.12), col(0x5a6066), M4(0, 0.35, -0.06)),   // 구명조끼 주머니
            (cy(0.021, 0.49), MT, M4(0, 0.34, -0.13, 0, 0, Double.pi / 2)), (cy(0.021, 0.49), MT, M4(0, 0.34, 0.13, 0, 0, Double.pi / 2)),   // 가로 빔(옆 좌석과 이어짐)
            (cy(0.009, 0.46, 8), MT, M4(0, 0.1, -0.21, 0, 0, Double.pi / 2))])     // 짐 막이 봉
        let c = merge([(rb(0.28, 0.13, 0.01, 0.005), col(0xffffff), at(0, 0.29, -0.1))])   // 머리받침 커버
        return (f, h, c)
    }
    /* 다리 틀(좌석 묶음마다 2개): 앞다리 + 비스듬한 뒷다리 + 바닥판 + 레일 고정쇠 */
    static func legGeo() -> BufferGeometry {
        let MT = col(0x8f979d), DK = col(0x4a5056)
        return merge([
            (rb(0.03, 0.34, 0.035, 0.01), MT, M4(0, 0.18, -0.13)),
            (rb(0.03, 0.42, 0.035, 0.01), MT, M4(0, 0.19, 0.1, -0.55, 0, 0)),
            (rb(0.035, 0.04, 0.48, 0.012), MT, M4(0, 0.03, -0.01)),
            (rb(0.05, 0.012, 0.06, 0.004), DK, M4(0, 0.006, -0.22)), (rb(0.05, 0.012, 0.06, 0.004), DK, M4(0, 0.006, 0.2))])
    }
    static func armGeo2() -> BufferGeometry {
        return merge([(rb(0.055, 0.045, 0.4, 0.02), col(0x2e3338), M4(0, 0.64, 0)), (rb(0.03, 0.22, 0.14, 0.012), col(0xc9ced2), M4(0, 0.52, 0.12)), (rb(0.06, 0.055, 0.045, 0.018), col(0xc9ced2), M4(0, 0.635, -0.205)),
            (CylinderGeometry(0.007, 0.007, 0.01, 10), col(0x9aa2a8), M4(0, 0.665, -0.15))])
    }
    /* ---------- 승객: 앉은 자세로 구운 인체(인스턴싱) ---------- */
    static let REG: [(String, Int)] = [("clavicle", 0), ("upperarm", 0), ("lowerarm", 0), ("spine", 1), ("pelvis", 2), ("thigh", 2), ("calf", 2), ("foot", 3), ("ball", 3)]
    static func bakeSeated(_ src: PeopleSrc, _ hairs: [String: Object3D]) -> ([String]) -> BufferGeometry {
        let K = Group(); K.rotation.y = Double.pi; let M = SkeletonUtils.clone(src.g.scene); K.add(M)
        let bb = Box3().setFromObject(M); K.scale.setScalar(1.78 / (bb.max.y - bb.min.y)); K.updateMatrixWorld(true)
        var body: SkinnedMesh? = nil
        M.traverse { o in if let sm = o as? SkinnedMesh, body == nil || (sm.geometry.index?.count ?? 0) > (body!.geometry.index?.count ?? 0) { body = sm } }
        let bone = body!
        let bones = bone.skeleton.bones; var byN: [String: Bone] = [:]; for b in bones { byN[b.name] = b }
        func wq(_ o: Object3D) -> Quaternion { return o.getWorldQuaternion(Quaternion()) }
        func wp(_ o: Object3D) -> Vector3 { return o.getWorldPosition(Vector3()) }
        var R: [ObjectIdentifier: Quaternion] = [:]; for b in bones { R[ObjectIdentifier(b)] = wq(b) }; let headRest = byN["Head"]!.matrixWorld.clone()
        func Rx(_ a: Double) -> Quaternion { return Quaternion().setFromAxisAngle(Vector3(1, 0, 0), a) }
        func Ry(_ a: Double) -> Quaternion { return Quaternion().setFromAxisAngle(Vector3(0, 1, 0), a) }
        func Rz(_ a: Double) -> Quaternion { return Quaternion().setFromAxisAngle(Vector3(0, 0, 1), a) }
        // 팔 내림 정렬(T자세 → 아래)
        var al: [String: Quaternion] = [:]
        for sd in ["l", "r"] { let u = byN["upperarm_" + sd]!, h = byN["hand_" + sd]!, s = jsSign(wp(u).x); al[sd] = Quaternion().setFromUnitVectors(wp(h).sub(wp(u)).normalize(), Vector3(s * 0.05, -1, 0.02).normalize()) }
        // 목표 자세(w 공간 회전): 몸통 약간 뒤로, 허벅지 앞으로, 정강이 수직, 팔뚝은 허벅지 위로
        var D: [ObjectIdentifier: Quaternion] = [:]; let tor = Rx(0.14)
        func set(_ n: String, _ q: Quaternion, _ pre: Quaternion? = nil) {
            if let b = byN[n] { let r = R[ObjectIdentifier(b)]!; D[ObjectIdentifier(b)] = q.clone().multiply(pre != nil ? pre!.clone().multiply(r) : r) }
        }
        set("spine_01", tor); set("Head", tor.clone().multiply(Rx(-0.18)))
        for sd in ["l", "r"] {
            set("thigh_" + sd, Rx(1.5)); set("calf_" + sd, Rx(0.08)); set("foot_" + sd, Rx(0))
            let sx = jsSign(wp(byN["upperarm_" + sd]!).x); let sg = sx != 0 ? sx : 1
            // 팔: 위팔은 몸통에 붙여(약간 안쪽) 내리고, 팔뚝은 앞으로 + 무릎 가운데 쪽으로 모아 손이 허벅지 위에 놓이게
            set("upperarm_" + sd, tor.clone().multiply(Rz(-sg * 0.1)).multiply(Rx(0.18)), al[sd]); set("lowerarm_" + sd, tor.clone().multiply(Ry(sg * 0.62)).multiply(Rx(1.2)), al[sd]); set("hand_" + sd, tor.clone().multiply(Ry(sg * 0.7)).multiply(Rx(1.35)), al[sd])
            // 손바닥이 아래(허벅지)를 향하게: 모델마다 손 휴식 비틀림이 달라 엄지 방향으로 손목 비틀림을 맞춤
            let hb = byN["hand_" + sd], mid = byN["middle_01_" + sd] ?? byN["index_01_" + sd], th = byN["thumb_01_" + sd] ?? byN["thumb_02_" + sd]
            if let hb = hb, let mid = mid, let th = th, let dh = D[ObjectIdentifier(hb)] {
                let Mh = dh.clone().multiply(R[ObjectIdentifier(hb)]!.clone().invert()), h0 = wp(hb), f = wp(mid).sub(h0).applyQuaternion(Mh).normalize(), t = wp(th).sub(h0).applyQuaternion(Mh)
                let want = Vector3(-sg, 0.5, 0)
                func pj(_ v: Vector3) { v.sub(f.clone().multiplyScalar(v.dot(f))).normalize() }
                pj(t); pj(want)
                if t.lengthSq() > 0.5 && want.lengthSq() > 0.5 { let tw = Quaternion().setFromUnitVectors(t, want); D[ObjectIdentifier(hb)] = tw.multiply(D[ObjectIdentifier(hb)]!) }
            }
        }
        let top = bones.first(where: { b in !(b.parent is Bone) })!; var W: [ObjectIdentifier: Quaternion] = [:]; let topP = wq(top.parent!)
        top.traverse { o in
            guard let b = o as? Bone else { return }
            let pW = b === top ? topP : W[ObjectIdentifier(b.parent!)]!; var cur: Quaternion
            if let d = D[ObjectIdentifier(b)] { cur = d; b.quaternion.copy(pW.clone().invert().multiply(cur)) } else { cur = pW.clone().multiply(b.quaternion) }
            W[ObjectIdentifier(b)] = cur
        }
        K.updateMatrixWorld(true)
        // 골반을 좌석 위(0,.5,.10)로
        let pv = wp(byN["pelvis"]!), off = Vector3(-pv.x, 0.5 - pv.y, 0.1 - pv.z)
        var BP: [Float] = [], BN: [Float] = [], BU: [Float] = [], BRG: [Float] = [], BHR: [Float] = []
        let v = Vector3(), n = Vector3(), nm = Matrix3()
        M.traverse { o in
            guard let sk = o as? SkinnedMesh else { return }
            let g = sk.geometry, p = g.attributes["position"]!, nr = g.attributes["normal"]!, uv = g.attributes["uv"], si = g.attributes["skinIndex"]!, sw = g.attributes["skinWeight"]!, idx = g.index!
            let isBody = sk === bone
            let bn: [Int] = sk.skeleton.bones.map { b in var r = -1; for (k, val) in REG { if b.name.hasPrefix(k) { r = val; break } }; return r }
            var PV: [Vector3] = [], NV: [Vector3] = []
            for i in 0..<p.count {
                v.fromBufferAttribute(p, i); sk.applyBoneTransform(i, v); v.applyMatrix4(sk.matrixWorld).add(off); PV.append(v.clone())
                // 법선: 가장 큰 가중 뼈의 회전으로 근사
                var bw = -1.0, bi = 0
                for c in 0..<4 { let w = sw.getComponent(i, c); if w > bw { bw = w; bi = Int(si.getComponent(i, c)) } }
                let bo = sk.skeleton.bones[bi]; let bm = Matrix4().multiplyMatrices(bo.matrixWorld, sk.skeleton.boneInverses[bi]); nm.getNormalMatrix(Matrix4().multiplyMatrices(bm, sk.bindMatrix)); n.fromBufferAttribute(nr, i).applyMatrix3(nm).normalize(); NV.append(n.clone())
            }
            func reg(_ i: Int) -> [Double] {
                var r = [0.0, 0.0, 0.0, 0.0]
                for c in 0..<4 { let w = sw.getComponent(i, c), b = bn[Int(si.getComponent(i, c))]; if w > 0 && b >= 0 { r[b] += w } }
                return r
            }
            for t in 0..<idx.count {
                let i = Int(idx.array[t])
                BP.append(Float(PV[i].x)); BP.append(Float(PV[i].y)); BP.append(Float(PV[i].z)); BN.append(Float(NV[i].x)); BN.append(Float(NV[i].y)); BN.append(Float(NV[i].z))
                BU.append(uv != nil ? Float(uv!.getX(i)) : 0); BU.append(uv != nil ? Float(uv!.getY(i)) : 0)
                let r = isBody ? reg(i) : [0.0, 0.0, 0.0, 0.0]; for k in 0..<4 { BRG.append(Float(r[k])) }; BHR.append(isBody ? 0 : 1)
            }
        }
        // 머리카락(정지 메시, 캐릭터 공간): 머리 뼈가 움직인 만큼 같이 옮김
        let HD = Matrix4().multiplyMatrices(byN["Head"]!.matrixWorld, headRest.clone().invert()); var H: [String: (P: [Float], N: [Float])] = [:]
        for (k, hairObj) in hairs {
            let sc = hairObj.clone(); M.add(sc); sc.updateMatrixWorld(true); var hP: [Float] = [], hN: [Float] = []
            sc.traverse { o in
                guard let me = o as? Mesh else { return }
                let g = me.geometry, p = g.attributes["position"]!, nr = g.attributes["normal"]!, idx = g.index, mw = Matrix4().multiplyMatrices(HD, me.matrixWorld), nmm = Matrix3().getNormalMatrix(mw)
                let cnt = idx != nil ? idx!.count : p.count
                for t in 0..<cnt {
                    let i = idx != nil ? Int(idx!.array[t]) : t
                    v.fromBufferAttribute(p, i).applyMatrix4(mw).add(off); n.fromBufferAttribute(nr, i).applyMatrix3(nmm).normalize()
                    hP.append(Float(v.x)); hP.append(Float(v.y)); hP.append(Float(v.z)); hN.append(Float(n.x)); hN.append(Float(n.y)); hN.append(Float(n.z))
                }
            }
            M.remove(sc); H[k] = (hP, hN)
        }
        // 변형(머리 모양 조합) → 기하
        return { list in
            var P = BP, N = BN, U = BU, RG = BRG, HR = BHR
            for k in list {
                guard let h = H[k] else { continue }
                P.append(contentsOf: h.P); N.append(contentsOf: h.N)
                let c = h.P.count / 3
                for _ in 0..<c { U.append(0); U.append(0); RG.append(contentsOf: [0, 0, 0, 0]); HR.append(1) }
            }
            let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(P, 3)); g.setAttribute("normal", BufferAttribute(N, 3)); g.setAttribute("uv", BufferAttribute(U, 2))
            g.setAttribute("aReg", BufferAttribute(RG, 4)); g.setAttribute("aHair", BufferAttribute(HR, 1)); return g
        }
    }
    static func paxMat(_ map: Texture?) -> MeshStandardMaterial {
        let m = cabMat(["map": map as Any, "roughness": 0.75]) { sh in
            sh.uniforms["uPT"] = PT; sh.uniforms["uPTu"] = PTU
            sh.vertexShader = ("@attribute float4 aReg;\n@attribute float aHair;\n@attribute float3 aShirt;\n@attribute float3 aPants;\n@attribute float3 aHairC;\n" + sh.vertexShader)
                .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float4 vReg;\n@varying float vHair;\n@varying float3 vShirt;\n@varying float3 vPants;\n@varying float3 vHairC;")
                .replacingOccurrences(of: "#include <begin_vertex>", with: "#include <begin_vertex>\nvReg=aReg;vHair=aHair;vShirt=aShirt;vPants=aPants;vHairC=aHairC;transformed+=normal*dot(clamp(aReg,float4(0.),float4(1.)),float4(.012,.02,.018,.014));{float ph=instanceMatrix[3].x*12.9898+instanceMatrix[3].z*7.233;float ph2=fract(sin(ph)*43758.5)*6.2832;float t=u.uPT;float hd=smoothstep(1.06,1.14,position.y);float ch=smoothstep(.6,.85,position.y)*(1.-hd);float br=sin(t*1.5+ph2);transformed+=normal*ch*br*.0045;transformed.z+=ch*br*.0025;float yaw=(sin(t*.31+ph2)*sin(t*.17+ph2*1.7)*.38)+sin(t*7.+ph2)*u.uPTu*.05;float nod=sin(t*.23+ph2*2.1)*sin(t*.11+ph2)*.09+sin(t*5.3+ph2*.5)*u.uPTu*.04;float3 pv=float3(0.,1.08,.0);float3 d=transformed-pv;float cy=cos(yaw*hd),sy=sin(yaw*hd);d.xz=float2x2(float2(cy,-sy),float2(sy,cy))*d.xz;float cn=cos(nod*hd),sn=sin(nod*hd);d.yz=float2x2(float2(cn,-sn),float2(sn,cn))*d.yz;transformed=pv+d;transformed.x+=(ch+hd)*sin(t*3.1+ph2)*u.uPTu*.012;}")
            sh.fragmentShader = sh.fragmentShader
                .replacingOccurrences(of: "#include <common>", with: "#include <common>\n@varying float4 vReg;\n@varying float vHair;\n@varying float3 vShirt;\n@varying float3 vPants;\n@varying float3 vHairC;")
                .replacingOccurrences(of: "#include <map_fragment>", with: "#include <map_fragment>\n   {float3 t=diffuseColor.rgb;float l=dot(t,float3(.3,.59,.11));float s=clamp(.82+.5*(l-.45),.7,1.05);float3 c=t;\n    c=mix(c,vPants*s,float3(smoothstep(.4,.6,vReg.z)));c=mix(c,vShirt*s,float3(smoothstep(.4,.6,vReg.x+vReg.y)));c=mix(c,float3(.06,.06,.07)*s,float3(smoothstep(.4,.6,vReg.w)));\n    c=mix(c,vHairC,float3(vHair));diffuseColor.rgb=c;}")
        }
        m.userData["k"] = "pax"; return m
    }
}
