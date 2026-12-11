// three.js Material 계열 대응
import Foundation

let FrontSide = 0, BackSide = 1, DoubleSide = 2
let NoBlending = 0, NormalBlending = 1, AdditiveBlending = 2, SubtractiveBlending = 3, MultiplyBlending = 4, CustomBlending = 5

func jsD(_ v: Any?) -> Double {
    switch v {
    case let d as Double: return d
    case let i as Int: return Double(i)
    case let f as Float: return Double(f)
    case let b as Bool: return b ? 1 : 0
    case let i as Int32: return Double(i)
    case let i as UInt32: return Double(i)
    default: return 0
    }
}
func jsB(_ v: Any?) -> Bool {
    switch v {
    case let b as Bool: return b
    case let d as Double: return d != 0 && !d.isNaN
    case let i as Int: return i != 0
    case .none: return false
    default: return true
    }
}
func jsColor(_ v: Any?) -> Color {
    switch v {
    case let c as Color: return c.clone()
    case let i as Int: return Color(i)
    case let d as Double: return Color(Int(d))
    case let s as String: return Color(s)
    default: return Color()
    }
}

/// three.js onBeforeCompile 의 shader 객체 대응.
/// 렌더러가 재질 종류별 MSL 템플릿(vertexShader/fragmentShader, `#include <청크>` 자리 포함)과 uniforms 를 채운 뒤 콜백을 부른다.
/// 콜백은 원본(GLSL)과 같은 방식으로 문자열 치환을 하되 조각은 MSL 로 쓴다.
final class ShaderPatch {
    var uniforms: [String: UniformValue] = [:]
    var vertexShader = ""
    var fragmentShader = ""
    var defines: [String: String] = [:]
}

/// 유니폼 값 (three.js { value: x })
final class UniformValue {
    var value: Any?
    init(_ v: Any? = nil) { value = v }
    var number: Double { get { return jsD(value) } set { value = newValue } }
    var color: Color? { return value as? Color }
    var vec2: Vector2? { return value as? Vector2 }
    var vec3: Vector3? { return value as? Vector3 }
    var vec4: Vector4? { return value as? Vector4 }
    var texture: Texture? { return value as? Texture }
    var matrix4: Matrix4? { return value as? Matrix4 }
}

class Material {
    var uuid = UUID().uuidString
    var name = ""
    var type: String { return "Material" }
    var side = FrontSide
    var opacity = 1.0
    var transparent = false
    var blending = NormalBlending
    var depthTest = true, depthWrite = true, colorWrite = true
    var alphaTest = 0.0
    var alphaToCoverage = false
    var polygonOffset = false, polygonOffsetFactor = 0.0, polygonOffsetUnits = 0.0
    var visible = true
    var fog = true
    var toneMapped = true
    var vertexColors = false
    var flatShading = false
    var wireframe = false
    var premultipliedAlpha = false
    var dithering = false
    var userData: [String: Any] = [:]
    var mkeyCache: String? = nil   // 10-drawbatch MK(WeakMap) 대응
    var version = 0
    var needsUpdate: Bool { get { return false } set { if newValue { version += 1 } } }
    /// three.js onBeforeCompile 대응: 렌더러가 프로그램을 만들기 직전 호출
    var onBeforeCompile: ((ShaderPatch) -> Void)?
    var customProgramCacheKey: (() -> String)?
    var clippingPlanes: [Plane]? = nil   // three: material.clippingPlanes (배열은 참조로 공유됨)
    var clipIntersection = false
    var gpuHandle: AnyObject?
    var onDispose: (() -> Void)?
    init() {}
    init(_ p: [String: Any]) { setValues(p) }
    func setValues(_ p: [String: Any]) {
        for (k, v) in p { setValue(k, v) }
    }
    func setValue(_ k: String, _ v: Any) {
        switch k {
        case "name": name = v as? String ?? ""
        case "side": side = Int(jsD(v))
        case "opacity": opacity = jsD(v)
        case "transparent": transparent = jsB(v)
        case "blending": blending = Int(jsD(v))
        case "depthTest": depthTest = jsB(v)
        case "depthWrite": depthWrite = jsB(v)
        case "colorWrite": colorWrite = jsB(v)
        case "alphaTest": alphaTest = jsD(v)
        case "alphaToCoverage": alphaToCoverage = jsB(v)
        case "polygonOffset": polygonOffset = jsB(v)
        case "polygonOffsetFactor": polygonOffsetFactor = jsD(v)
        case "polygonOffsetUnits": polygonOffsetUnits = jsD(v)
        case "visible": visible = jsB(v)
        case "fog": fog = jsB(v)
        case "toneMapped": toneMapped = jsB(v)
        case "vertexColors": vertexColors = jsB(v)
        case "flatShading": flatShading = jsB(v)
        case "wireframe": wireframe = jsB(v)
        case "premultipliedAlpha": premultipliedAlpha = jsB(v)
        case "dithering": dithering = jsB(v)
        default: break
        }
    }
    func clone() -> Material { let m = makeInstance(); m.copy(self); return m }
    func makeInstance() -> Material { return Material() }
    func copy(_ s: Material) {
        name = s.name; side = s.side; opacity = s.opacity; transparent = s.transparent; blending = s.blending
        depthTest = s.depthTest; depthWrite = s.depthWrite; colorWrite = s.colorWrite; alphaTest = s.alphaTest
        alphaToCoverage = s.alphaToCoverage; polygonOffset = s.polygonOffset; polygonOffsetFactor = s.polygonOffsetFactor
        polygonOffsetUnits = s.polygonOffsetUnits; visible = s.visible; fog = s.fog; toneMapped = s.toneMapped
        vertexColors = s.vertexColors; flatShading = s.flatShading; wireframe = s.wireframe
        userData = s.userData; onBeforeCompile = s.onBeforeCompile; customProgramCacheKey = s.customProgramCacheKey
        clippingPlanes = s.clippingPlanes; clipIntersection = s.clipIntersection
    }
    func dispose() { onDispose?() }
}

class MeshBasicMaterial: Material {
    override var type: String { return "MeshBasicMaterial" }
    var color = Color(0xffffff)
    var map: Texture?, lightMap: Texture?, aoMap: Texture?, alphaMap: Texture?, envMap: Texture?
    var combine = 0
    var reflectivity = 1.0
    override init() { super.init() }
    override init(_ p: [String: Any]) { super.init(); setValues(p) }
    override func setValue(_ k: String, _ v: Any) {
        switch k {
        case "color": color = jsColor(v)
        case "map": map = v as? Texture
        case "alphaMap": alphaMap = v as? Texture
        case "lightMap": lightMap = v as? Texture
        case "aoMap": aoMap = v as? Texture
        case "envMap": envMap = v as? Texture
        case "reflectivity": reflectivity = jsD(v)
        default: super.setValue(k, v)
        }
    }
    override func makeInstance() -> Material { return MeshBasicMaterial() }
    override func copy(_ s: Material) {
        super.copy(s)
        if let m = s as? MeshBasicMaterial { color.copy(m.color); map = m.map; alphaMap = m.alphaMap; envMap = m.envMap }
    }
}

class MeshStandardMaterial: Material {
    override var type: String { return "MeshStandardMaterial" }
    var color = Color(0xffffff)
    var roughness = 1.0, metalness = 0.0
    var emissive = Color(0x000000)
    var emissiveIntensity = 1.0
    var map: Texture?, emissiveMap: Texture?, normalMap: Texture?, bumpMap: Texture?, roughnessMap: Texture?, metalnessMap: Texture?, aoMap: Texture?, alphaMap: Texture?, envMap: Texture?, lightMap: Texture?
    var normalScale = Vector2(1, 1)
    var bumpScale = 1.0
    var envMapIntensity = 1.0
    var aoMapIntensity = 1.0
    override init() { super.init() }
    override init(_ p: [String: Any]) { super.init(); setValues(p) }
    override func setValue(_ k: String, _ v: Any) {
        switch k {
        case "color": color = jsColor(v)
        case "roughness": roughness = jsD(v)
        case "metalness": metalness = jsD(v)
        case "emissive": emissive = jsColor(v)
        case "emissiveIntensity": emissiveIntensity = jsD(v)
        case "map": map = v as? Texture
        case "emissiveMap": emissiveMap = v as? Texture
        case "normalMap": normalMap = v as? Texture
        case "bumpMap": bumpMap = v as? Texture
        case "roughnessMap": roughnessMap = v as? Texture
        case "metalnessMap": metalnessMap = v as? Texture
        case "aoMap": aoMap = v as? Texture
        case "alphaMap": alphaMap = v as? Texture
        case "envMap": envMap = v as? Texture
        case "lightMap": lightMap = v as? Texture
        case "bumpScale": bumpScale = jsD(v)
        case "envMapIntensity": envMapIntensity = jsD(v)
        case "aoMapIntensity": aoMapIntensity = jsD(v)
        case "normalScale": if let n = v as? Vector2 { normalScale.copy(n) }
        default: super.setValue(k, v)
        }
    }
    override func makeInstance() -> Material { return MeshStandardMaterial() }
    override func copy(_ s: Material) {
        super.copy(s)
        if let m = s as? MeshStandardMaterial {
            color.copy(m.color); roughness = m.roughness; metalness = m.metalness
            emissive.copy(m.emissive); emissiveIntensity = m.emissiveIntensity
            map = m.map; emissiveMap = m.emissiveMap; normalMap = m.normalMap; bumpMap = m.bumpMap
            roughnessMap = m.roughnessMap; metalnessMap = m.metalnessMap; aoMap = m.aoMap; alphaMap = m.alphaMap; envMap = m.envMap
            bumpScale = m.bumpScale; envMapIntensity = m.envMapIntensity; normalScale.copy(m.normalScale)
        }
    }
}

final class MeshPhysicalMaterial: MeshStandardMaterial {
    override var type: String { return "MeshPhysicalMaterial" }
    var clearcoat = 0.0, clearcoatRoughness = 0.0
    var transmission = 0.0, thickness = 0.0
    private var syncing = false
    /// three: reflectivity 는 ior 에서 파생(서로 연동)
    var ior = 1.5 { didSet { if !syncing { syncing = true; reflectivity = Swift.min(1, Swift.max(0, 2.5 * (ior - 1) / (ior + 1))); syncing = false } } }
    var reflectivity = 0.5 { didSet { if !syncing { syncing = true; ior = (1 + 0.4 * reflectivity) / (1 - 0.4 * reflectivity); syncing = false } } }
    var sheen = 0.0, sheenRoughness = 1.0
    var sheenColor = Color(0x000000)
    var iridescence = 0.0
    var specularIntensity = 1.0
    var specularColor = Color(0xffffff)
    var specularIntensityMap: Texture?, specularColorMap: Texture?
    override init() { super.init() }
    override init(_ p: [String: Any]) { super.init(); setValues(p) }
    override func setValue(_ k: String, _ v: Any) {
        switch k {
        case "clearcoat": clearcoat = jsD(v)
        case "clearcoatRoughness": clearcoatRoughness = jsD(v)
        case "transmission": transmission = jsD(v)
        case "ior": ior = jsD(v)
        case "thickness": thickness = jsD(v)
        case "sheen": sheen = jsD(v)
        case "sheenRoughness": sheenRoughness = jsD(v)
        case "sheenColor": sheenColor = jsColor(v)
        case "iridescence": iridescence = jsD(v)
        case "reflectivity": reflectivity = jsD(v)
        case "specularIntensity": specularIntensity = jsD(v)
        case "specularColor": specularColor = jsColor(v)
        case "specularIntensityMap": specularIntensityMap = v as? Texture
        case "specularColorMap": specularColorMap = v as? Texture
        default: super.setValue(k, v)
        }
    }
    override func makeInstance() -> Material { return MeshPhysicalMaterial() }
    override func copy(_ s: Material) {
        super.copy(s)
        if let m = s as? MeshPhysicalMaterial {
            clearcoat = m.clearcoat; clearcoatRoughness = m.clearcoatRoughness; transmission = m.transmission
            ior = m.ior; thickness = m.thickness; sheen = m.sheen; sheenRoughness = m.sheenRoughness
            sheenColor.copy(m.sheenColor); iridescence = m.iridescence; reflectivity = m.reflectivity
            specularIntensity = m.specularIntensity; specularColor.copy(m.specularColor)
            specularIntensityMap = m.specularIntensityMap; specularColorMap = m.specularColorMap
        }
    }
}

/// 그림자 깊이 패스용 재질 (three.js MeshDepthMaterial). 렌더러 내부에서만 쓴다.
final class MeshDepthMaterial: Material {
    override var type: String { return "MeshDepthMaterial" }
    var map: Texture?, alphaMap: Texture?
    var depthPacking = 3200
    override init() { super.init() }
    override func makeInstance() -> Material { return MeshDepthMaterial() }
}

final class SpriteMaterial: Material {
    override var type: String { return "SpriteMaterial" }
    var color = Color(0xffffff)
    var map: Texture?, alphaMap: Texture?
    var rotation = 0.0
    var sizeAttenuation = true
    override init() { super.init(); transparent = true }
    override init(_ p: [String: Any]) { super.init(); transparent = true; setValues(p) }
    override func setValue(_ k: String, _ v: Any) {
        switch k {
        case "color": color = jsColor(v)
        case "map": map = v as? Texture
        case "alphaMap": alphaMap = v as? Texture
        case "rotation": rotation = jsD(v)
        case "sizeAttenuation": sizeAttenuation = jsB(v)
        default: super.setValue(k, v)
        }
    }
    override func makeInstance() -> Material { return SpriteMaterial() }
    override func copy(_ s: Material) { super.copy(s); if let m = s as? SpriteMaterial { color.copy(m.color); map = m.map; rotation = m.rotation } }
}

final class LineBasicMaterial: Material {
    override var type: String { return "LineBasicMaterial" }
    var color = Color(0xffffff)
    var linewidth = 1.0
    override init() { super.init() }
    override init(_ p: [String: Any]) { super.init(); setValues(p) }
    override func setValue(_ k: String, _ v: Any) {
        switch k {
        case "color": color = jsColor(v)
        case "linewidth": linewidth = jsD(v)
        default: super.setValue(k, v)
        }
    }
    override func makeInstance() -> Material { return LineBasicMaterial() }
}

final class PointsMaterial: Material {
    override var type: String { return "PointsMaterial" }
    var color = Color(0xffffff)
    var map: Texture?, alphaMap: Texture?
    var size = 1.0
    var sizeAttenuation = true
    override init() { super.init() }
    override init(_ p: [String: Any]) { super.init(); setValues(p) }
    override func setValue(_ k: String, _ v: Any) {
        switch k {
        case "color": color = jsColor(v)
        case "map": map = v as? Texture
        case "alphaMap": alphaMap = v as? Texture
        case "size": size = jsD(v)
        case "sizeAttenuation": sizeAttenuation = jsB(v)
        default: super.setValue(k, v)
        }
    }
    override func makeInstance() -> Material { return PointsMaterial() }
}

/// 사용자 정의 셰이더 (원본의 GLSL 대신 MSL 문자열을 담는다)
/// MSL 규약 (Engine/Renderer/ShaderConvention.swift 참고): 원본 GLSL 과 같은 이름을 그대로 쓰는 MSL
///  - varyings: 단계 간 전달 변수 선언 (예: "float3 vW;"). 양쪽 단계에서 지역 변수처럼 맨이름으로 접근
///  - pars: 전역 보조 함수/상수 (MSL)
///  - vertexShader: vertex 본문. 지역 변수 position, normal, uv, color(정점색 있을 때), instanceMatrix(인스턴싱), modelMatrix, viewMatrix, projectionMatrix, modelViewMatrix, cameraPosition 사용 가능. gl_Position 에 대입
///  - fragmentShader: fragment 본문. 위 행렬/cameraPosition + 모든 varyings. 유니폼은 u.<이름>, 텍스처는 t_<이름>/s_<이름>(샘플러). gl_FragColor 에 대입, discard_fragment() 가능
final class ShaderMaterial: Material {
    override var type: String { return "ShaderMaterial" }
    var uniforms: [String: UniformValue] = [:]
    var varyings = "", pars = ""
    var vertexShader = "", fragmentShader = ""
    var lights = false
    var extensions: [String: Bool] = [:]
    var defines: [String: String] = [:]
    var glslVersion: String?
    override init() { super.init() }
    override init(_ p: [String: Any]) { super.init(); setValues(p) }
    override func setValue(_ k: String, _ v: Any) {
        switch k {
        case "uniforms": if let u = v as? [String: UniformValue] { uniforms = u }
        case "varyings": varyings = v as? String ?? ""
        case "pars": pars = v as? String ?? ""
        case "vertexShader": vertexShader = v as? String ?? ""
        case "fragmentShader": fragmentShader = v as? String ?? ""
        case "lights": lights = jsB(v)
        case "defines": if let d = v as? [String: String] { defines = d }
        default: super.setValue(k, v)
        }
    }
    override func makeInstance() -> Material { let m = ShaderMaterial(); m.vertexShader = vertexShader; m.fragmentShader = fragmentShader; m.uniforms = uniforms; return m }
}
