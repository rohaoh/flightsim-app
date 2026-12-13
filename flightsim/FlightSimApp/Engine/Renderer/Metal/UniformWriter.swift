// 유니폼 값 기록기: three.js WebGLUniforms + WebGLMaterials(refreshUniforms*) 대응.
// 프로그램마다 UScn/UMat/UObj 구조체 배치(UniformSection)가 다르므로, 필드 이름에서 UKey 를 한 번만 결정해 두고
// 그릴 때 UKey 로 값을 꺼내 바이트 버퍼에 쓴다.
import Foundation

/// 필드 이름에 대응하는 값의 종류
enum UKey {
    // 장면(UScn)
    case projectionMatrix, viewMatrix, cameraPosition, isOrthographic
    case fogColor, fogNear, fogFar, fogDensity, toneMappingExposure, clippingPlanes, vpHeight
    case ambientLightColor, directionalLights, directionalLightShadows, directionalShadowMatrix, pointLights, spotLights, hemisphereLights
    // 오브젝트(UObj)
    case modelMatrix, modelViewMatrix, normalMatrix, bindMatrix, bindMatrixInverse, receiveShadow
    // 재질(UMat)
    case diffuse, opacity, emissive, roughness, metalness, ior, specularIntensity, specularColor
    case clearcoat, clearcoatRoughness, alphaTest, aoMapIntensity, lightMapIntensity, envMapIntensity, envMapRotation, reflectivity
    case bumpScale, normalScale, size, scale, uvTransform, rotation, center
    case mapTransform, alphaMapTransform, aoMapTransform, lightMapTransform, bumpMapTransform, normalMapTransform, emissiveMapTransform, metalnessMapTransform, roughnessMapTransform
    case custom   // 패치/ShaderMaterial 가 선언한 유니폼
    case unknown

    static func from(_ n: String) -> UKey {
        switch n {
        case "projectionMatrix": return .projectionMatrix
        case "viewMatrix": return .viewMatrix
        case "cameraPosition": return .cameraPosition
        case "isOrthographic": return .isOrthographic
        case "fogColor": return .fogColor
        case "fogNear": return .fogNear
        case "fogFar": return .fogFar
        case "fogDensity": return .fogDensity
        case "toneMappingExposure": return .toneMappingExposure
        case "clippingPlanes": return .clippingPlanes
        case "vpHeight": return .vpHeight
        case "ambientLightColor": return .ambientLightColor
        case "directionalLights": return .directionalLights
        case "directionalLightShadows": return .directionalLightShadows
        case "directionalShadowMatrix": return .directionalShadowMatrix
        case "pointLights": return .pointLights
        case "spotLights": return .spotLights
        case "hemisphereLights": return .hemisphereLights
        case "modelMatrix": return .modelMatrix
        case "modelViewMatrix": return .modelViewMatrix
        case "normalMatrix": return .normalMatrix
        case "bindMatrix": return .bindMatrix
        case "bindMatrixInverse": return .bindMatrixInverse
        case "receiveShadow": return .receiveShadow
        case "diffuse": return .diffuse
        case "opacity": return .opacity
        case "emissive": return .emissive
        case "roughness": return .roughness
        case "metalness": return .metalness
        case "ior": return .ior
        case "specularIntensity": return .specularIntensity
        case "specularColor": return .specularColor
        case "clearcoat": return .clearcoat
        case "clearcoatRoughness": return .clearcoatRoughness
        case "alphaTest": return .alphaTest
        case "aoMapIntensity": return .aoMapIntensity
        case "lightMapIntensity": return .lightMapIntensity
        case "envMapIntensity": return .envMapIntensity
        case "envMapRotation": return .envMapRotation
        case "reflectivity": return .reflectivity
        case "bumpScale": return .bumpScale
        case "normalScale": return .normalScale
        case "size": return .size
        case "scale": return .scale
        case "uvTransform": return .uvTransform
        case "rotation": return .rotation
        case "center": return .center
        case "mapTransform": return .mapTransform
        case "alphaMapTransform": return .alphaMapTransform
        case "aoMapTransform": return .aoMapTransform
        case "lightMapTransform": return .lightMapTransform
        case "bumpMapTransform": return .bumpMapTransform
        case "normalMapTransform": return .normalMapTransform
        case "emissiveMapTransform": return .emissiveMapTransform
        case "metalnessMapTransform": return .metalnessMapTransform
        case "roughnessMapTransform": return .roughnessMapTransform
        default: return .custom
        }
    }
}

/// 필드에 써 넣을 값 (참조 객체는 복사 없이 넘긴다)
enum UVal {
    case none
    case f(Double)
    case i(Int)
    case v2(Double, Double)
    case v3(Double, Double, Double)
    case v4(Double, Double, Double, Double)
    case m3(Matrix3)
    case m4(Matrix4)
    case m3rot(Matrix4)   // envMapRotation: 4x4 의 회전부 3x3 를 쓴다
    case farr([Float])    // 평탄화된 배열(clippingPlanes 등)
}

/// 바이트 쓰기 도우미
@inline(__always) func putF(_ p: UnsafeMutableRawPointer, _ off: Int, _ v: Double) { p.advanced(by: off).assumingMemoryBound(to: Float.self).pointee = Float(v) }
@inline(__always) func putI(_ p: UnsafeMutableRawPointer, _ off: Int, _ v: Int) { p.advanced(by: off).assumingMemoryBound(to: Int32.self).pointee = Int32(truncatingIfNeeded: v) }
func putM4(_ p: UnsafeMutableRawPointer, _ off: Int, _ m: Matrix4) {
    let q = p.advanced(by: off).assumingMemoryBound(to: Float.self)
    let e = m.elements
    for i in 0..<16 { q[i] = Float(e[i]) }
}
/// float3x3: 열마다 float3(16바이트 정렬)
func putM3(_ p: UnsafeMutableRawPointer, _ off: Int, _ e: [Double]) {
    let q = p.advanced(by: off).assumingMemoryBound(to: Float.self)
    for c in 0..<3 { q[c * 4] = Float(e[c * 3]); q[c * 4 + 1] = Float(e[c * 3 + 1]); q[c * 4 + 2] = Float(e[c * 3 + 2]); q[c * 4 + 3] = 0 }
}
func putM3rot(_ p: UnsafeMutableRawPointer, _ off: Int, _ m: Matrix4) {
    let e = m.elements
    putM3(p, off, [e[0], e[1], e[2], e[4], e[5], e[6], e[8], e[9], e[10]])
}

/// 한 번의 그리기에서 값 조회에 쓰이는 문맥
final class DrawContext {
    var camera: Camera!
    var scene: Scene?
    var lights = LightsState()
    var object: Object3D!
    var material: Material!
    var renderer: MetalRenderer!
    var modelViewMatrix = Matrix4()
    var normalMatrix = Matrix3()
    var cameraWorld = Vector3()
    var clipFlat: [Float] = []
    var customUniforms: [String: UniformValue] = [:]    // 패치 + ShaderMaterial
    var fogOn = false, fogExp2 = false
    var globalClipPlanes: [Plane] = []
    var isShadowPass = false
    var vpHeight = 1.0
    var stamp = 0
    var clipLocal = false
    var globalFlat: [Float] = []
    var numGlobalPlanes = 0
    var shadowsEnabled = false
}

let identityM3 = Matrix3()
enum UniformWriter {
    /// 필드 하나의 값 (스칼라 / 구조체 아닌 배열은 .farr)
    static func value(_ key: UKey, _ name: String, _ c: DrawContext) -> UVal {
        let cam = c.camera!, mat = c.material!
        switch key {
        case .projectionMatrix: return .m4(cam.projectionMatrix)
        case .viewMatrix: return .m4(cam.matrixWorldInverse)
        case .cameraPosition: return .v3(c.cameraWorld.x, c.cameraWorld.y, c.cameraWorld.z)
        case .isOrthographic: return .i(cam is OrthographicCamera ? 1 : 0)
        case .fogColor: if let f = c.scene?.fog { return .v3(f.color.r, f.color.g, f.color.b) } else if let f = c.scene?.fogExp2 { return .v3(f.color.r, f.color.g, f.color.b) }; return .none
        case .fogNear: if let f = c.scene?.fog { return .f(f.near) }; return .none
        case .fogFar: if let f = c.scene?.fog { return .f(f.far) }; return .none
        case .fogDensity: if let f = c.scene?.fogExp2 { return .f(f.density) }; return .none
        case .toneMappingExposure: return .f(c.renderer.toneMappingExposure)
        case .clippingPlanes: return .farr(c.clipFlat)
        case .vpHeight: return .f(c.vpHeight)
        case .ambientLightColor: return .v3(c.lights.ambient[0], c.lights.ambient[1], c.lights.ambient[2])
        case .modelMatrix: return .m4(c.object.matrixWorld)
        case .modelViewMatrix: return .m4(c.modelViewMatrix)
        case .normalMatrix: return .m3(c.normalMatrix)
        case .bindMatrix: if let s = c.object as? SkinnedMesh { return .m4(s.bindMatrix) }; return .none
        case .bindMatrixInverse: if let s = c.object as? SkinnedMesh { return .m4(s.bindMatrixInverse) }; return .none
        case .receiveShadow: return .i(c.object.receiveShadow ? 1 : 0)
        case .diffuse:
            if let m = mat as? MeshBasicMaterial { return .v3(m.color.r, m.color.g, m.color.b) }
            if let m = mat as? MeshStandardMaterial { return .v3(m.color.r, m.color.g, m.color.b) }
            if let m = mat as? PointsMaterial { return .v3(m.color.r, m.color.g, m.color.b) }
            if let m = mat as? SpriteMaterial { return .v3(m.color.r, m.color.g, m.color.b) }
            if let m = mat as? LineBasicMaterial { return .v3(m.color.r, m.color.g, m.color.b) }
            return .none
        case .opacity: return .f(mat.opacity)
        case .emissive: if let m = mat as? MeshStandardMaterial { return .v3(m.emissive.r * m.emissiveIntensity, m.emissive.g * m.emissiveIntensity, m.emissive.b * m.emissiveIntensity) }; return .none
        case .roughness: if let m = mat as? MeshStandardMaterial { return .f(m.roughness) }; return .none
        case .metalness: if let m = mat as? MeshStandardMaterial { return .f(m.metalness) }; return .none
        case .ior: if let m = mat as? MeshPhysicalMaterial { return .f(m.ior) }; return .f(1.5)
        case .specularIntensity: if let m = mat as? MeshPhysicalMaterial { return .f(m.specularIntensity) }; return .f(1)
        case .specularColor: if let m = mat as? MeshPhysicalMaterial { return .v3(m.specularColor.r, m.specularColor.g, m.specularColor.b) }; return .v3(1, 1, 1)
        case .clearcoat: if let m = mat as? MeshPhysicalMaterial { return .f(m.clearcoat) }; return .f(0)
        case .clearcoatRoughness: if let m = mat as? MeshPhysicalMaterial { return .f(m.clearcoatRoughness) }; return .f(0)
        case .alphaTest: return .f(mat.alphaTest)
        case .aoMapIntensity: if let m = mat as? MeshStandardMaterial { return .f(m.aoMapIntensity) }; return .f(1)
        case .lightMapIntensity: return .f(1)
        case .envMapIntensity: if let m = mat as? MeshStandardMaterial { return .f(m.envMapIntensity) }; return .f(1)
        case .envMapRotation: return .m3(identityM3)
        case .reflectivity: if let m = mat as? MeshBasicMaterial { return .f(m.reflectivity) }; return .f(1)
        case .bumpScale: if let m = mat as? MeshStandardMaterial { return .f(m.bumpScale) }; return .f(1)
        case .normalScale: if let m = mat as? MeshStandardMaterial { return .v2(m.normalScale.x, m.normalScale.y) }; return .v2(1, 1)
        case .size:
            if let m = mat as? PointsMaterial { return .f(m.size * c.renderer.pixelRatio) }
            return .none
        case .scale: return .f(Double(c.renderer.domElementHeight) * 0.5)
        case .rotation: if let m = mat as? SpriteMaterial { return .f(m.rotation) }; return .none
        case .center: if let s = c.object as? Sprite { return .v2(s.center.x, s.center.y) }; return .none
        case .uvTransform:
            if let m = mat as? PointsMaterial, let t = m.map ?? m.alphaMap { return .m3(uvMatrix(t)) }
            return .none
        case .mapTransform: return texMatrix(mapOf(mat))
        case .alphaMapTransform: return texMatrix(mat.alphaMapRef)
        case .aoMapTransform: return texMatrix((mat as? MeshStandardMaterial)?.aoMap ?? (mat as? MeshBasicMaterial)?.aoMap)
        case .lightMapTransform: return texMatrix((mat as? MeshStandardMaterial)?.lightMap ?? (mat as? MeshBasicMaterial)?.lightMap)
        case .bumpMapTransform: return texMatrix((mat as? MeshStandardMaterial)?.bumpMap)
        case .normalMapTransform: return texMatrix((mat as? MeshStandardMaterial)?.normalMap)
        case .emissiveMapTransform: return texMatrix((mat as? MeshStandardMaterial)?.emissiveMap)
        case .metalnessMapTransform: return texMatrix((mat as? MeshStandardMaterial)?.metalnessMap)
        case .roughnessMapTransform: return texMatrix((mat as? MeshStandardMaterial)?.roughnessMap)
        case .custom:
            guard let u = c.customUniforms[name] else { return .none }
            return customValue(u.value)
        case .directionalLights, .directionalLightShadows, .directionalShadowMatrix, .pointLights, .spotLights, .hemisphereLights, .unknown:
            return .none
        }
    }

    static func mapOf(_ m: Material) -> Texture? {
        if let b = m as? MeshBasicMaterial { return b.map }
        if let s = m as? MeshStandardMaterial { return s.map }
        if let p = m as? PointsMaterial { return p.map }
        if let s = m as? SpriteMaterial { return s.map }
        if let d = m as? MeshDepthMaterial { return d.map }
        return nil
    }
    static func uvMatrix(_ t: Texture) -> Matrix3 { if t.matrixAutoUpdate { t.updateMatrix() }; return t.matrix }
    static func texMatrix(_ t: Texture?) -> UVal { if let t = t { return .m3(uvMatrix(t)) }; return .m3(Matrix3()) }

    /// ShaderMaterial / 패치 유니폼 값 -> UVal
    static func customValue(_ v: Any?) -> UVal {
        switch v {
        case let d as Double: return .f(d)
        case let i as Int: return .f(Double(i))
        case let f as Float: return .f(Double(f))
        case let b as Bool: return .i(b ? 1 : 0)
        case let c as Color: return .v3(c.r, c.g, c.b)
        case let v as Vector2: return .v2(v.x, v.y)
        case let v as Vector3: return .v3(v.x, v.y, v.z)
        case let v as Vector4: return .v4(v.x, v.y, v.z, v.w)
        case let m as Matrix4: return .m4(m)
        case let m as Matrix3: return .m3(m)
        case let a as [Double]: return .farr(a.map { Float($0) })
        case let a as [Float]: return .farr(a)
        default: return .none
        }
    }

    /// 단일 필드 쓰기 (타입은 MSL 타입 이름)
    static func write(_ v: UVal, _ f: UniformField, _ p: UnsafeMutableRawPointer, _ base: Int = 0) {
        let off = base + f.offset
        switch f.type {
        case "float":
            switch v { case .f(let d): putF(p, off, d); case .i(let i): putF(p, off, Double(i)); default: break }
        case "int", "uint":
            switch v { case .i(let i): putI(p, off, i); case .f(let d): putI(p, off, Int(d)); default: break }
        case "float2":
            if case .v2(let x, let y) = v { putF(p, off, x); putF(p, off + 4, y) }
        case "float3":
            switch v {
            case .v3(let x, let y, let z): putF(p, off, x); putF(p, off + 4, y); putF(p, off + 8, z)
            default: break
            }
        case "float4":
            switch v {
            case .v4(let x, let y, let z, let w): putF(p, off, x); putF(p, off + 4, y); putF(p, off + 8, z); putF(p, off + 12, w)
            case .v3(let x, let y, let z): putF(p, off, x); putF(p, off + 4, y); putF(p, off + 8, z); putF(p, off + 12, 1)
            default: break
            }
        case "float4x4":
            if case .m4(let m) = v { putM4(p, off, m) }
        case "float3x3":
            switch v { case .m3(let m): putM3(p, off, m.elements); case .m3rot(let m): putM3rot(p, off, m); default: break }
        default: break
        }
    }

    /// 배열 필드(스칼라 원소) 쓰기: 평탄화된 Float 배열 -> 원소 stride 간격
    static func writeFlatArray(_ a: [Float], _ f: UniformField, _ p: UnsafeMutableRawPointer, _ base: Int = 0) {
        let comps: Int
        switch f.type { case "float": comps = 1; case "float2": comps = 2; case "float3": comps = 3; case "float4": comps = 4; default: return }
        let n = Swift.min(f.count, a.count / comps)
        for i in 0..<n {
            let o = base + f.offset + i * f.stride
            for k in 0..<comps { p.advanced(by: o + k * 4).assumingMemoryBound(to: Float.self).pointee = a[i * comps + k] }
        }
    }

    /// 한 섹션을 채운다. keys[i] 는 section.fields[i] 의 UKey.
    static func fill(_ section: UniformSection, _ keys: [UKey], _ c: DrawContext, _ p: UnsafeMutableRawPointer) {
        memset(p, 0, section.size)
        for (i, f) in section.fields.enumerated() {
            let key = keys[i]
            if key == .directionalLights || key == .directionalLightShadows || key == .directionalShadowMatrix || key == .pointLights || key == .spotLights || key == .hemisphereLights {
                writeLights(key, f, c, p); continue
            }
            let v = value(key, f.name, c)
            if f.count > 0 {
                switch v {
                case .farr(let a): writeFlatArray(a, f, p)
                default: break
                }
                continue
            }
            if ProcessInfo.processInfo.environment["FS_UNILOG"] != nil, f.name.hasPrefix("rw") { // TEMP-UNILOG
                FileHandle.standardError.write(("UNILOG \(f.name) key=\(key) v=\(v) off=\(f.offset) type=\(f.type) cu=\(c.customUniforms.keys.sorted().joined(separator: ","))\n").data(using: .utf8)!)
            }
            if case .none = v { continue }
            write(v, f, p)
        }
    }

    /// 조명 배열(구조체 배열) 쓰기. 구조체 필드 이름이 three.js 의 유니폼 이름과 같다.
    static func writeLights(_ key: UKey, _ f: UniformField, _ c: DrawContext, _ p: UnsafeMutableRawPointer) {
        let L = c.lights
        func sv(_ def: MSLStructDef, _ base: Int, _ name: String) -> (off: Int, type: String)? {
            guard let k = def.fields.firstIndex(where: { $0.name == name }) else { return nil }
            return (base + def.offsets[k], def.fields[k].type)
        }
        func put3(_ def: MSLStructDef, _ base: Int, _ name: String, _ v: Vector3) { if let s = sv(def, base, name) { putF(p, s.off, v.x); putF(p, s.off + 4, v.y); putF(p, s.off + 8, v.z) } }
        func put1(_ def: MSLStructDef, _ base: Int, _ name: String, _ v: Double) { if let s = sv(def, base, name) { putF(p, s.off, v) } }
        guard let def = f.structDef ?? nil, key != .directionalShadowMatrix else {
            if key == .directionalShadowMatrix {
                for (i, m) in L.directionalShadowMatrix.enumerated() where i < f.count { putM4(p, f.offset + i * f.stride, m) }
            }
            return
        }
        switch key {
        case .directionalLights:
            for (i, u) in L.directional.enumerated() where i < f.count { let b = f.offset + i * f.stride; put3(def, b, "direction", u.direction); put3(def, b, "color", u.color) }
        case .directionalLightShadows:
            for (i, u) in L.directionalShadow.enumerated() where i < f.count {
                let b = f.offset + i * f.stride
                put1(def, b, "shadowIntensity", u.shadowIntensity); put1(def, b, "shadowBias", u.shadowBias); put1(def, b, "shadowNormalBias", u.shadowNormalBias); put1(def, b, "shadowRadius", u.shadowRadius)
                if let s = sv(def, b, "shadowMapSize") { putF(p, s.off, u.shadowMapSize.x); putF(p, s.off + 4, u.shadowMapSize.y) }
            }
        case .pointLights:
            for (i, u) in L.point.enumerated() where i < f.count { let b = f.offset + i * f.stride; put3(def, b, "position", u.position); put3(def, b, "color", u.color); put1(def, b, "distance", u.distance); put1(def, b, "decay", u.decay) }
        case .spotLights:
            for (i, u) in L.spot.enumerated() where i < f.count {
                let b = f.offset + i * f.stride
                put3(def, b, "position", u.position); put3(def, b, "direction", u.direction); put3(def, b, "color", u.color)
                put1(def, b, "distance", u.distance); put1(def, b, "decay", u.decay); put1(def, b, "coneCos", u.coneCos); put1(def, b, "penumbraCos", u.penumbraCos)
            }
        case .hemisphereLights:
            for (i, u) in L.hemi.enumerated() where i < f.count { let b = f.offset + i * f.stride; put3(def, b, "direction", u.direction); put3(def, b, "skyColor", u.skyColor); put3(def, b, "groundColor", u.groundColor) }
        default: break
        }
    }
}

extension Material {
    /// alphaMap 접근 (재질 종류별)
    var alphaMapRef: Texture? {
        if let b = self as? MeshBasicMaterial { return b.alphaMap }
        if let s = self as? MeshStandardMaterial { return s.alphaMap }
        if let p = self as? PointsMaterial { return p.alphaMap }
        if let s = self as? SpriteMaterial { return s.alphaMap }
        if let d = self as? MeshDepthMaterial { return d.alphaMap }
        return nil
    }
}
