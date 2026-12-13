// 재질 -> 셰이더 프로그램: three.js WebGLPrograms.getParameters + WebGLProgram 접두부(prefix) 대응.
// 프로그램은 (재질 종류, 정의 집합, 조명/그림자/안개/클리핑 상태, 지오메트리 속성, 패치된 소스) 가 같으면 공유한다.
import Foundation
#if canImport(Metal)
import Metal
#endif

/// 재질의 기능 목록: material.version 이 바뀔 때만 다시 계산한다 (three 의 programCache 와 같은 게으름)
struct MatFeatures {
    var map = false, alphaMap = false, aoMap = false, lightMap = false, bumpMap = false, normalMap = false
    var emissiveMap = false, metalnessMap = false, roughnessMap = false, clearcoat = false
    var alphaTest = false, dithering = false, premultipliedAlpha = false, vertexColors = false, flatShading = false, wireframe = false
    var opaque = false, alphaToCoverage = false, doubleSided = false, flipSided = false, useFog = false, toneMapped = true
    var sizeAttenuation = false
    var bits: Int {
        var b = 0, i = 0
        for f in [map, alphaMap, aoMap, lightMap, bumpMap, normalMap, emissiveMap, metalnessMap, roughnessMap, clearcoat, alphaTest, dithering, premultipliedAlpha,
                  vertexColors, flatShading, wireframe, opaque, alphaToCoverage, doubleSided, flipSided, useFog, toneMapped, sizeAttenuation] { if f { b |= 1 << i }; i += 1 }
        return b
    }
}

/// 컴파일된 프로그램 (정점/프래그먼트 함수 + 유니폼 배치)
final class MetalProgram {
    let id: Int
    let key: String
    let build: ProgramBuild
    let vs: MTLFunction, fs: MTLFunction
    var sceneKeys: [UKey] = [], matKeys: [UKey] = [], objKeys: [UKey] = []
    var texKeys: [TKey] = []
    var customUniformNames: [String] = []
    var pipelines: [String: MTLRenderPipelineState] = [:]
    var isPointsProgram = false
    init(id: Int, key: String, build: ProgramBuild, vs: MTLFunction, fs: MTLFunction) { self.id = id; self.key = key; self.build = build; self.vs = vs; self.fs = fs }
}

/// 텍스처 이름 -> 값의 출처
enum TKey { case map, alphaMap, aoMap, lightMap, emissiveMap, bumpMap, normalMap, roughnessMap, metalnessMap, envMap, dfgLUT, dirShadow, custom
    static func from(_ n: String) -> TKey {
        switch n {
        case "map": return .map
        case "alphaMap": return .alphaMap
        case "aoMap": return .aoMap
        case "lightMap": return .lightMap
        case "emissiveMap": return .emissiveMap
        case "bumpMap": return .bumpMap
        case "normalMap": return .normalMap
        case "roughnessMap": return .roughnessMap
        case "metalnessMap": return .metalnessMap
        case "envMap": return .envMap
        case "dfgLUT": return .dfgLUT
        case "directionalShadowMap": return .dirShadow
        default: return .custom
        }
    }
}

/// 재질마다 붙는 GPU 쪽 정보
final class MaterialGPU {
    var version = -1
    var features = MatFeatures()
    var programs: [String: (program: MetalProgram, uniforms: [String: UniformValue])] = [:]   // 기본 키 -> 프로그램
    var id = 0
    var fastKey: UInt64 = 0
    var current: MetalProgram?
    var currentUniforms: [String: UniformValue] = [:]
    // 같은 프레임/패스에서 같은 재질을 이어서 그릴 때 UMat 를 다시 쓰지 않기 위한 캐시
    var umatBuffer: MTLBuffer?, umatOffset = 0, umatProgram = -1, umatStamp = -1
}

/// 그리기 한 번에 쓰이는 동적 상태 (program 키의 동적 부분)
struct ProgState {
    var instancing = false, instancingColor = false, skinning = false
    var hasNormal = true, colorItem = 0, hasUv = true
    var pointsObject = false      // Points 오브젝트로 그린다 (재질이 PointsMaterial 이 아니어도 gl_PointSize 를 내보내야 한다)
    var numDir = 0, numPoint = 0, numSpot = 0, numHemi = 0, numDirShadows = 0, shadowEnabled = false
    var fog = false, fogExp2 = false
    var env = false
    var clipN = 0, clipI = 0
    var toneMapping = NoToneMapping, outputSRGB = false
    var lightsVersion = 0
    var geoSig = ""
    var kind = ""
}

enum MatKind { case basic, standard, points, sprite, shader, depth }

extension MetalRenderer {
    func matKind(_ m: Material) -> MatKind {
        if m is MeshStandardMaterial { return .standard }
        if m is MeshBasicMaterial || m is LineBasicMaterial { return .basic }
        if m is PointsMaterial { return .points }
        if m is SpriteMaterial { return .sprite }
        if m is ShaderMaterial { return .shader }
        if m is MeshDepthMaterial { return .depth }
        return .basic
    }

    func computeFeatures(_ m: Material) -> MatFeatures {
        var f = MatFeatures()
        if let s = m as? MeshStandardMaterial {
            f.map = s.map != nil; f.alphaMap = s.alphaMap != nil; f.aoMap = s.aoMap != nil; f.lightMap = s.lightMap != nil
            f.bumpMap = s.bumpMap != nil && !m.wireframe; f.normalMap = s.normalMap != nil; f.emissiveMap = s.emissiveMap != nil
            f.metalnessMap = s.metalnessMap != nil; f.roughnessMap = s.roughnessMap != nil
            if let p = m as? MeshPhysicalMaterial { f.clearcoat = p.clearcoat > 0 }
        } else if let b = m as? MeshBasicMaterial {
            f.map = b.map != nil; f.alphaMap = b.alphaMap != nil; f.aoMap = b.aoMap != nil; f.lightMap = b.lightMap != nil
        } else if let p = m as? PointsMaterial {
            f.map = p.map != nil; f.alphaMap = p.alphaMap != nil; f.sizeAttenuation = p.sizeAttenuation
        } else if let s = m as? SpriteMaterial {
            f.map = s.map != nil; f.alphaMap = s.alphaMap != nil; f.sizeAttenuation = s.sizeAttenuation
        } else if let d = m as? MeshDepthMaterial {
            f.map = d.map != nil; f.alphaMap = d.alphaMap != nil
        }
        f.alphaTest = m.alphaTest > 0; f.dithering = m.dithering; f.premultipliedAlpha = m.premultipliedAlpha
        f.vertexColors = m.vertexColors; f.flatShading = !m.wireframe && m.flatShading; f.wireframe = m.wireframe
        f.opaque = !m.transparent && m.blending == NormalBlending && !m.alphaToCoverage
        f.alphaToCoverage = m.alphaToCoverage; f.doubleSided = m.side == DoubleSide; f.flipSided = m.side == BackSide
        f.useFog = m.fog; f.toneMapped = m.toneMapped
        return f
    }

    // MARK: 정의(prefix) 생성

    func templateName(_ k: MatKind) -> String {
        switch k {
        case .standard: return "meshphysical"
        case .basic: return "meshbasic"
        case .points: return "points"
        case .sprite: return "sprite"
        case .depth: return "depth"
        case .shader: return ""
        }
    }

    /// 정점/프래그먼트 공통 정의 목록 (three 의 prefixVertex / prefixFragment 순서를 따른다)
    func defineLines(_ m: Material, _ f: MatFeatures, _ s: ProgState, vertex: Bool) -> [String] {
        var a: [String] = []
        a.append("SHADER_TYPE " + m.type)
        if let sm = m as? ShaderMaterial { for (k, v) in sm.defines.sorted(by: { $0.key < $1.key }) { a.append(k + " " + v) } }
        if m is MeshPhysicalMaterial { a.append("STANDARD"); a.append("PHYSICAL") } else if m is MeshStandardMaterial { a.append("STANDARD") }
        if vertex {
            if s.instancing { a.append("USE_INSTANCING") }
            if s.instancingColor { a.append("USE_INSTANCING_COLOR") }
        }
        if f.useFog && s.fog { a.append("USE_FOG") }
        if f.useFog && s.fogExp2 { a.append("FOG_EXP2") }
        if !vertex && f.alphaToCoverage { a.append("ALPHA_TO_COVERAGE") }
        // three 의 WebGLProgram: uv 를 쓰는 맵이 하나라도 있으면 USE_UV 를 정의해 vUv varying 을 선언한다
        if s.hasUv && (f.map || f.alphaMap || f.lightMap || f.aoMap || f.bumpMap || f.normalMap || f.emissiveMap || f.metalnessMap || f.roughnessMap) { a.append("USE_UV") }
        if f.map { a.append("USE_MAP") }
        if s.env {
            a.append("USE_ENVMAP")
            if !vertex { a.append("ENVMAP_TYPE_PMREM") }
            a.append("ENVMAP_MODE_REFLECTION")
            if !vertex { a.append("ENVMAP_BLENDING_NONE"); a.append("ENVMAP_MAX_LOD " + String(MetalRenderer.envMaxLod) + ".0"); a.append("ENVMAP_SIZE " + String(MetalRenderer.envSize) + ".0") }
        }
        if f.lightMap { a.append("USE_LIGHTMAP") }
        if f.aoMap { a.append("USE_AOMAP") }
        if f.bumpMap { a.append("USE_BUMPMAP") }
        if f.normalMap { a.append("USE_NORMALMAP"); a.append("USE_NORMALMAP_TANGENTSPACE") }
        if f.emissiveMap { a.append("USE_EMISSIVEMAP") }
        if f.clearcoat { a.append("USE_CLEARCOAT") }
        if !vertex {
            if f.roughnessMap { a.append("USE_ROUGHNESSMAP") }
            if f.metalnessMap { a.append("USE_METALNESSMAP") }
            if f.alphaMap { a.append("USE_ALPHAMAP") }
            if f.alphaTest { a.append("USE_ALPHATEST") }
        } else {
            if f.roughnessMap { a.append("USE_ROUGHNESSMAP") }
            if f.metalnessMap { a.append("USE_METALNESSMAP") }
            if f.alphaMap { a.append("USE_ALPHAMAP") }
        }
        // 각 맵의 uv 채널 (모두 채널 0)
        if f.map { a.append("MAP_UV uv") }
        if f.alphaMap { a.append("ALPHAMAP_UV uv") }
        if f.lightMap { a.append("LIGHTMAP_UV uv") }
        if f.aoMap { a.append("AOMAP_UV uv") }
        if f.bumpMap { a.append("BUMPMAP_UV uv") }
        if f.normalMap { a.append("NORMALMAP_UV uv") }
        if f.emissiveMap { a.append("EMISSIVEMAP_UV uv") }
        if f.metalnessMap { a.append("METALNESSMAP_UV uv") }
        if f.roughnessMap { a.append("ROUGHNESSMAP_UV uv") }
        if s.hasNormal { a.append("HAS_NORMAL") }
        if f.vertexColors || (!vertex && s.instancingColor) { a.append("USE_COLOR") }
        if f.vertexColors && s.colorItem == 4 { a.append("USE_COLOR_ALPHA") }
        if m is PointsMaterial && s.hasUv && (f.map || f.alphaMap) { a.append("USE_POINTS_UV") }
        if f.flatShading { a.append("FLAT_SHADED") }
        if vertex && s.skinning { a.append("USE_SKINNING") }
        if f.doubleSided { a.append("DOUBLE_SIDED") }
        if f.flipSided { a.append("FLIP_SIDED") }
        if s.shadowEnabled { a.append("USE_SHADOWMAP"); a.append("SHADOWMAP_TYPE_PCF") }
        if vertex && f.sizeAttenuation { a.append("USE_SIZEATTENUATION") }
        if !vertex {
            if f.premultipliedAlpha { a.append("PREMULTIPLIED_ALPHA") }
            if s.toneMapping != NoToneMapping { a.append("TONE_MAPPING") }
            if f.dithering { a.append("DITHERING") }
            if f.opaque { a.append("OPAQUE") }
        }
        if m is MeshDepthMaterial { a.append("DEPTH_PACKING 3200") }
        return a
    }

    /// 표준 유니폼/속성 선언 (three 접두부의 uniform / attribute 줄)
    func declLines(_ s: ProgState, _ f: MatFeatures, vertex: Bool, geometry: BufferGeometry?, kind: MatKind) -> [String] {
        var a: [String] = []
        if vertex {
            a += ["uniform mat4 modelMatrix;", "uniform mat4 modelViewMatrix;", "uniform mat4 projectionMatrix;", "uniform mat4 viewMatrix;", "uniform mat3 normalMatrix;", "uniform vec3 cameraPosition;", "uniform bool isOrthographic;"]
            if s.instancing { a.append("attribute mat4 instanceMatrix;") }
            if s.instancingColor { a.append("attribute vec3 instanceColor;") }
            a += ["attribute vec3 position;", "attribute vec3 normal;", "attribute vec2 uv;"]
            if f.vertexColors { a.append(s.colorItem == 4 ? "attribute vec4 color;" : "attribute vec3 color;") }
            if s.skinning { a += ["attribute vec4 skinIndex;", "attribute vec4 skinWeight;"] }
            if kind == .shader, let g = geometry {
                // ShaderMaterial: 지오메트리의 나머지 속성도 이름 그대로 쓸 수 있게 선언한다
                let std: Set<String> = ["position", "normal", "uv", "color", "skinIndex", "skinWeight", "instanceMatrix", "instanceColor"]
                for n in g.attributeOrder where !std.contains(n) { if let at = g.attributes[n] { a.append("attribute " + glslVecName(at.itemSize) + " " + n + ";") } }
            }
        } else {
            a += ["uniform mat4 viewMatrix;", "uniform vec3 cameraPosition;", "uniform bool isOrthographic;"]
        }
        return a
    }
    func glslVecName(_ n: Int) -> String { switch n { case 1: return "float"; case 2: return "vec2"; case 3: return "vec3"; default: return "vec4" } }
    func mslVecName(_ n: Int) -> String { switch n { case 1: return "float"; case 2: return "float2"; case 3: return "float3"; default: return "float4" } }

    // MARK: 상태 -> 키

    func progStateKey(_ s: ProgState) -> String {
        var k = s.kind + "|" + (s.instancing ? "I" : "") + (s.instancingColor ? "C" : "") + (s.skinning ? "S" : "") + (s.hasNormal ? "N" : "") + String(s.colorItem) + (s.hasUv ? "U" : "") + (s.pointsObject ? "P" : "")
        k += "|" + (s.fog ? (s.fogExp2 ? "F2" : "F1") : "F0") + (s.env ? "E" : "") + "|" + String(s.clipN) + "." + String(s.clipI) + "|" + String(s.toneMapping) + (s.outputSRGB ? "s" : "l")
        if s.kind == "standard" { k += "|L" + String(s.numDir) + "." + String(s.numPoint) + "." + String(s.numSpot) + "." + String(s.numHemi) + "." + String(s.numDirShadows) + (s.shadowEnabled ? "S" : "") }
        k += "|" + s.geoSig
        return k
    }

    /// 지오메트리 속성 서명: 이름:itemSize[:i]
    func geometrySignature(_ g: BufferGeometry) -> String {
        var parts: [String] = []
        for n in g.attributeOrder { if let a = g.attributes[n] { parts.append(n + ":" + String(a.itemSize) + (a is InstancedBufferAttribute ? "i" : "")) } }
        return parts.joined(separator: ",")
    }

    // MARK: 프로그램 요청 생성

    func makeRequest(_ m: Material, _ f: MatFeatures, _ s: ProgState, _ geometry: BufferGeometry, _ kind: MatKind, _ patch: ShaderPatch?) -> ProgramRequest {
        var req = ProgramRequest()
        req.lib = ShaderChunkLib
        req.name = m.name.isEmpty ? m.type : m.name
        req.numbers = [("NUM_DIR_LIGHTS", s.numDir), ("NUM_POINT_LIGHTS", s.numPoint), ("NUM_SPOT_LIGHTS", s.numSpot), ("NUM_HEMI_LIGHTS", s.numHemi),
                       ("NUM_DIR_LIGHT_SHADOWS", s.numDirShadows), ("NUM_RECT_AREA_LIGHTS", 0), ("NUM_SPOT_LIGHT_SHADOWS", 0), ("NUM_SPOT_LIGHT_MAPS", 0),
                       ("NUM_SPOT_LIGHT_COORDS", 0), ("NUM_SPOT_LIGHT_SHADOWS_WITH_MAPS", 0), ("NUM_POINT_LIGHT_SHADOWS", 0), ("NUM_SUN_LIGHTS", 0),
                       ("NUM_SUN_LIGHT_SHADOWS", 0), ("NUM_LIGHT_PROBE_GRIDS", 0), ("NUM_CLIPPING_PLANES", s.clipN), ("UNION_CLIPPING_PLANES", s.clipN - s.clipI)]
        // 지오메트리 속성 타입
        for n in geometry.attributeOrder { if let at = geometry.attributes[n] { req.geometryAttributes[n] = mslVecName(at.itemSize); if at is InstancedBufferAttribute { req.instancedAttributes.insert(n) } } }
        if s.instancing { req.geometryAttributes["instanceMatrix"] = "float4x4"; req.instancedAttributes.insert("instanceMatrix") }
        if s.instancingColor { req.geometryAttributes["instanceColor"] = "float3"; req.instancedAttributes.insert("instanceColor") }
        var vdef = defineLines(m, f, s, vertex: true), fdef = defineLines(m, f, s, vertex: false)
        if let p = patch { for (k, v) in p.defines.sorted(by: { $0.key < $1.key }) { vdef.append(k + " " + v); fdef.append(k + " " + v) } }
        req.vertexDefines = vdef + declLines(s, f, vertex: true, geometry: geometry, kind: kind)
        req.fragmentDefines = fdef + declLines(s, f, vertex: false, geometry: nil, kind: kind)
        req.fragmentExtra = ShaderLibrary.fragmentExtra(toneMapping: s.toneMapping, outputSRGB: s.outputSRGB)
        req.isPoints = m is PointsMaterial || s.pointsObject
        switch kind {
        case .shader:
            let sm = m as! ShaderMaterial
            // three 의 RawShaderMaterial 처럼: 톤매핑/색공간 청크를 직접 #include 하는 셰이더(출력 패스)에는 접두부를 또 붙이지 않는다 (중복 정의로 컴파일 실패)
            if sm.pars.contains("tonemapping_pars_fragment") || sm.pars.contains("colorspace_pars_fragment") { req.fragmentExtra = "" }
            let vary = sm.varyings.split(separator: ";").map { "@varying " + $0.trimmingCharacters(in: .whitespacesAndNewlines) + ";" }.joined(separator: "\n")
            let head = "#include <common>\n" + sm.pars + "\n#pragma ctx_begin\n" + vary + "\n"
            req.vertexSource = head + "void main() {\n" + sm.vertexShader + "\n}\n"
            req.fragmentSource = head + "void main() {\n" + sm.fragmentShader + "\n}\n"
        default:
            let t = templateName(kind)
            req.vertexSource = ShaderChunkLib[t + "_vert"] ?? ""
            req.fragmentSource = ShaderChunkLib[t + "_frag"] ?? ""
            if let p = patch { req.vertexSource = p.vertexShader; req.fragmentSource = p.fragmentShader }
        }
        return req
    }

    /// 유니폼 값에서 MSL 타입 추론
    func inferUniform(_ name: String, _ v: Any?, _ fragSrc: String) -> (type: String, count: Int) {
        func one(_ x: Any?) -> String? {
            switch x {
            case is Double, is Int, is Float: return "float"
            case is Bool: return "bool"
            case is Color, is Vector3: return "vec3"
            case is Vector2: return "vec2"
            case is Vector4: return "vec4"
            case is Matrix4: return "mat4"
            case is Matrix3: return "mat3"
            case is Texture: return "sampler2D"
            case is RenderTarget: return "sampler2D"
            default: return nil
            }
        }
        if let t = one(v) { return (t, 0) }
        switch v {
        case let a as [Double]: return ("float", a.count)
        case let a as [Float]: return ("float", a.count)
        case let a as [Vector3]: return ("vec3", a.count)
        case let a as [Color]: return ("vec3", a.count)
        case let a as [Vector2]: return ("vec2", a.count)
        case let a as [Vector4]: return ("vec4", a.count)
        case let a as [Matrix4]: return ("mat4", a.count)
        case let a as [Texture]: return ("sampler2D", a.count)
        default: break
        }
        let esc = NSRegularExpression.escapedPattern(for: name)
        if fragSrc.range(of: "\\bt_" + esc + "\\b", options: .regularExpression) != nil
            || fragSrc.range(of: "texture2D\\(\\s*" + esc + "\\s*,", options: .regularExpression) != nil { return ("sampler2D", 0) }
        return ("float", 0)
    }

    /// ProgramRequest 에 패치/ShaderMaterial 유니폼 선언 추가 (표준 유니폼과 이름이 겹치지 않는 것만)
    func addCustomUniforms(_ req: inout ProgramRequest, _ uniforms: [String: UniformValue]) {
        let srcAll = req.fragmentSource + req.vertexSource
        for n in uniforms.keys.sorted() {
            guard let u = uniforms[n] else { continue }
            let t = inferUniform(n, u.value, srcAll)
            req.extraUniforms.append((name: n, type: t.type, count: t.count))
        }
    }

    // MARK: 프로그램 만들기/캐시

    func buildProgram(_ req: ProgramRequest, _ key: String) -> MetalProgram? {
        let b = ShaderAssembler.build(req)
        if let e = b.error { print("[shader] 조립 실패 " + req.name + ": " + e); return nil }
        guard let vlib = compileLibrary(b.vertexMSL, req.name + ".vs"), let flib = compileLibrary(b.fragmentMSL, req.name + ".fs"),
              let vf = vlib.makeFunction(name: "vs_main"), let ff = flib.makeFunction(name: "fs_main") else { return nil }
        nextProgramId += 1
        let p = MetalProgram(id: nextProgramId, key: key, build: b, vs: vf, fs: ff)
        p.sceneKeys = b.scene.fields.map { UKey.from($0.name) }
        p.matKeys = b.material.fields.map { UKey.from($0.name) }
        p.objKeys = b.object.fields.map { UKey.from($0.name) }
        p.texKeys = b.textures.map { TKey.from($0.name) }
        p.isPointsProgram = req.isPoints
        info.programs.append(p.id)
        return p
    }

    func compileLibrary(_ src: String, _ label: String) -> MTLLibrary? {
        if let l = libraryCache[src] { return l }
        if ProcessInfo.processInfo.environment["FS_SRCDUMP"] != nil, (src.contains("sampledDiffuseColor") && src.contains("reflectedLight")) || src.contains("rwEnd(") { // TEMP-SRCDUMP
            FileHandle.standardError.write(("SRCBEGIN " + label + "\n" + src + "\nSRCEND\n").data(using: .utf8)!)
        }
        do {
            let opts = MTLCompileOptions()
            // fast-math 를 끈다. 원본(GLSL)의 fract(sin(dot(p, ...)) * 43758.5) 해시는 월드 좌표(최대 약 12만)에 큰 상수를 곱한 인자를 sin 에 넣는데,
            // fast-math 에서는 이런 큰 인자와 NaN/Inf 가 보장되지 않아 HDR 버퍼에 NaN 이 섞이고 톤매핑/블룸이 순색 블록과 화면 전체의 하얀 번쩍임으로 번지게 한다
            opts.fastMathEnabled = false
            let l = try device.makeLibrary(source: src, options: opts)
            libraryCache[src] = l
            return l
        } catch {
            FileHandle.standardError.write(("[shader] MSL 컴파일 실패 " + label + ": " + String(describing: error) + "\n").data(using: .utf8)!) // TEMP-STDERR
            if MetalRenderer.dumpFailedShaders { print(src) }
            return nil
        }
    }
}
