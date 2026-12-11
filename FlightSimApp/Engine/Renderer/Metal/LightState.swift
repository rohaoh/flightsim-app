// three.js WebGLLights (setup / setupView) 대응: 렌더 호출마다 모은 조명을 셰이더 유니폼용 값으로 정리한다.
import Foundation

final class DirLightU { let direction = Vector3(), color = Vector3() }
final class PointLightU { let position = Vector3(), color = Vector3(); var distance = 0.0, decay = 0.0 }
final class SpotLightU { let position = Vector3(), direction = Vector3(), color = Vector3(); var distance = 0.0, decay = 0.0, coneCos = 0.0, penumbraCos = 0.0 }
final class HemiLightU { let direction = Vector3(), skyColor = Vector3(), groundColor = Vector3() }
final class ShadowU { var shadowIntensity = 1.0, shadowBias = 0.0, shadowNormalBias = 0.0, shadowRadius = 1.0; let shadowMapSize = Vector2() }

/// 조명 상태 (WebGLRenderState 의 lights.state)
final class LightsState {
    var version = 0
    var ambient = [0.0, 0.0, 0.0]
    var directional: [DirLightU] = []
    var directionalShadow: [ShadowU] = []
    var directionalShadowMap: [RenderTarget?] = []
    var directionalShadowMatrix: [Matrix4] = []
    var point: [PointLightU] = []
    var spot: [SpotLightU] = []
    var hemi: [HemiLightU] = []
    var numDirShadows: Int { return directionalShadow.count }

    // 해시(개수가 바뀌면 version 증가)
    private var hDir = -1, hPoint = -1, hSpot = -1, hHemi = -1, hDirShadows = -1
    private static var nextVersion = 0
    private var cacheDir: [ObjectIdentifier: DirLightU] = [:]
    private var cachePoint: [ObjectIdentifier: PointLightU] = [:]
    private var cacheSpot: [ObjectIdentifier: SpotLightU] = [:]
    private var cacheHemi: [ObjectIdentifier: HemiLightU] = [:]
    private var cacheShadow: [ObjectIdentifier: ShadowU] = [:]

    /// shadowCastingAndTexturingLightsFirst: (b.castShadow ? 2 : 0) + (b.map ? 1 : 0) - ((a.castShadow ? 2 : 0) + (a.map ? 1 : 0))
    /// JS 의 정렬은 안정 정렬이므로 인덱스로 안정성을 보장한다.
    static func sorted(_ lights: [Light]) -> [Light] {
        let idx = Array(lights.indices)
        let order = idx.sorted { (i: Int, j: Int) -> Bool in
            let a = lights[i], b = lights[j]
            let ka = (a.castShadow ? 2 : 0), kb = (b.castShadow ? 2 : 0)
            if ka != kb { return ka > kb }
            return i < j
        }
        return order.map { lights[$0] }
    }

    func setup(_ lightsIn: [Light]) {
        var r = 0.0, g = 0.0, b = 0.0
        var dirLen = 0, pointLen = 0, spotLen = 0, hemiLen = 0, numDirShadows = 0
        let lights = LightsState.sorted(lightsIn)
        directional = []; directionalShadow = []; directionalShadowMap = []; directionalShadowMatrix = []
        point = []; spot = []; hemi = []
        for light in lights {
            let color = light.color, intensity = light.intensity
            if light is AmbientLight {
                r += color.r * intensity; g += color.g * intensity; b += color.b * intensity
            } else if let l = light as? DirectionalLight {
                let id = ObjectIdentifier(l)
                let u = cacheDir[id] ?? { let n = DirLightU(); cacheDir[id] = n; return n }()
                u.color.set(l.color.r * l.intensity, l.color.g * l.intensity, l.color.b * l.intensity)
                if l.castShadow, let shadow = l.shadow {
                    let su = cacheShadow[id] ?? { let n = ShadowU(); cacheShadow[id] = n; return n }()
                    su.shadowIntensity = shadow.intensity; su.shadowBias = shadow.bias; su.shadowNormalBias = shadow.normalBias; su.shadowRadius = shadow.radius
                    su.shadowMapSize.copy(shadow.mapSize)
                    directionalShadow.append(su)
                    directionalShadowMap.append(shadow.map)
                    directionalShadowMatrix.append(shadow.matrix)
                    numDirShadows += 1
                }
                directional.append(u); dirLen += 1
            } else if let l = light as? SpotLight {
                let id = ObjectIdentifier(l)
                let u = cacheSpot[id] ?? { let n = SpotLightU(); cacheSpot[id] = n; return n }()
                u.position.setFromMatrixPosition(l.matrixWorld)
                u.color.set(color.r * intensity, color.g * intensity, color.b * intensity)
                u.distance = l.distance
                u.coneCos = cos(l.angle)
                u.penumbraCos = cos(l.angle * (1 - l.penumbra))
                u.decay = l.decay
                spot.append(u); spotLen += 1
            } else if let l = light as? PointLight {
                let id = ObjectIdentifier(l)
                let u = cachePoint[id] ?? { let n = PointLightU(); cachePoint[id] = n; return n }()
                u.color.set(l.color.r * l.intensity, l.color.g * l.intensity, l.color.b * l.intensity)
                u.distance = l.distance; u.decay = l.decay
                point.append(u); pointLen += 1
            } else if let l = light as? HemisphereLight {
                let id = ObjectIdentifier(l)
                let u = cacheHemi[id] ?? { let n = HemiLightU(); cacheHemi[id] = n; return n }()
                u.skyColor.set(color.r * intensity, color.g * intensity, color.b * intensity)
                u.groundColor.set(l.groundColor.r * intensity, l.groundColor.g * intensity, l.groundColor.b * intensity)
                hemi.append(u); hemiLen += 1
            }
        }
        ambient = [r, g, b]
        if hDir != dirLen || hPoint != pointLen || hSpot != spotLen || hHemi != hemiLen || hDirShadows != numDirShadows {
            hDir = dirLen; hPoint = pointLen; hSpot = spotLen; hHemi = hemiLen; hDirShadows = numDirShadows
            LightsState.nextVersion += 1; version = LightsState.nextVersion
        }
        sortedLights = lights
    }
    private(set) var sortedLights: [Light] = []

    /// 카메라 시점 좌표로 변환 (setupView)
    func setupView(_ camera: Camera) {
        let viewMatrix = camera.matrixWorldInverse
        let v3 = Vector3()
        var dirI = 0, pointI = 0, spotI = 0, hemiI = 0
        for light in sortedLights {
            if let l = light as? DirectionalLight {
                let u = directional[dirI]
                u.direction.setFromMatrixPosition(l.matrixWorld)
                v3.setFromMatrixPosition(l.target.matrixWorld)
                u.direction.sub(v3)
                u.direction.transformDirection(viewMatrix)
                dirI += 1
            } else if let l = light as? SpotLight {
                let u = spot[spotI]
                u.position.setFromMatrixPosition(l.matrixWorld)
                u.position.applyMatrix4(viewMatrix)
                u.direction.setFromMatrixPosition(l.matrixWorld)
                v3.setFromMatrixPosition(l.target.matrixWorld)
                u.direction.sub(v3)
                u.direction.transformDirection(viewMatrix)
                spotI += 1
            } else if let l = light as? PointLight {
                let u = point[pointI]
                u.position.setFromMatrixPosition(l.matrixWorld)
                u.position.applyMatrix4(viewMatrix)
                pointI += 1
            } else if light is HemisphereLight {
                let u = hemi[hemiI]
                u.direction.setFromMatrixPosition(light.matrixWorld)
                u.direction.transformDirection(viewMatrix)
                hemiI += 1
            }
        }
    }
}
