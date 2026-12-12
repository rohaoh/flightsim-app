// three.js WebGLShadowMap 대응: 방향광 그림자 깊이 패스
import Foundation
#if canImport(Metal)
import Metal
#endif

final class ShadowDepthCache {
    var mats: [String: MeshDepthMaterial] = [:]
}

extension MetalRenderer {
    /// three.js getDepthMaterial 대응 (customDepthMaterial 없음)
    func shadowDepthMaterial(_ m: Material) -> MeshDepthMaterial {
        let map = UniformWriter.mapOf(m), alphaMap = m.alphaMapRef
        var side = m.side
        if side == FrontSide { side = BackSide } else if side == BackSide { side = FrontSide }
        let key = "\(m.alphaTest > 0 ? 1 : 0)|\(map.map { ObjectIdentifier($0).hashValue } ?? 0)|\(alphaMap.map { ObjectIdentifier($0).hashValue } ?? 0)|\(side)|\(m.alphaTest)"
        if let d = shadowDepthCache.mats[key] { return d }
        let d = MeshDepthMaterial()
        d.side = side; d.map = map; d.alphaMap = alphaMap; d.alphaTest = m.alphaTest
        d.depthTest = true; d.depthWrite = true; d.colorWrite = true
        shadowDepthCache.mats[key] = d
        return d
    }

    func renderShadowMaps(_ lights: [Light], _ scene: Object3D, _ camera: Camera, _ c: DrawContext) {
        if !shadowMap.enabled { return }
        if !shadowMap.autoUpdate && !shadowMap.needsUpdate { return }
        if lights.isEmpty { return }
        for light in lights {
            guard let l = light as? DirectionalLight, let shadow = l.shadow else { continue }
            if !shadow.autoUpdate && !shadow.needsUpdate { continue }
            let w = Int(shadow.mapSize.x), h = Int(shadow.mapSize.y)
            if shadow.map == nil || shadow.map!.width != w || shadow.map!.height != h {
                var o = RenderTargetOptions(); o.depthBuffer = true; o.generateMipmaps = false
                let rt = RenderTarget(w, h, o)
                rt.texture.userData["depthOnly"] = true
                let dt = DepthTexture(w, h); dt.userData["shadow"] = true
                rt.depthTexture = dt
                shadow.map = rt
            }
            shadow.updateMatrices(l, l.target)
            let rt = shadow.map!
            setRenderTarget(rt)
            // 깊이만 지운다
            let tg = curTarget
            tg.pendingClearDepth = true
            if enc != nil && encTarget === tg { endEncoder() }
            let saved = (c.camera, c.isShadowPass, c.lights)
            c.camera = shadow.camera; c.isShadowPass = true
            c.lights = LightsState()
            c.vpHeight = Double(tg.height)
            let shadowFrustum = shadow.frustum
            let st = RenderPassState()
            shadowProject(scene, shadow.camera, shadowFrustum, st)
            for item in st.opaque + st.transparent {
                let obj = item.object
                let dm = shadowDepthMaterial(item.material)
                c.object = obj; c.material = dm
                obj.modelViewMatrix.multiplyMatrices(shadow.camera.matrixWorldInverse, obj.matrixWorld)
                obj.normalMatrix.getNormalMatrix(obj.modelViewMatrix)
                drawBuffer(shadow.camera, nil, item.geometry, dm, obj, item.group, c, st)
            }
            (c.camera, c.isShadowPass, c.lights) = saved
            shadow.needsUpdate = false
            endEncoder()
        }
        shadowMap.needsUpdate = false
    }

    /// three.js renderObject (shadow) : castShadow 이고 시야(광원) 안의 메쉬만 모은다
    func shadowProject(_ object: Object3D, _ cam: Camera, _ frustum: Frustum, _ st: RenderPassState) {
        if !object.visible { return }
        if object.layers.test(cam.layers) || true {
            if (object is Mesh || object is Line || object is Points), object.castShadow || false {
                if !(object is Points) || true {
                    if !object.frustumCulled || frustum.intersectsObject(object) {
                        let geometry = (object as! GeometryHolder).geometryRef!
                        if let mesh = object as? Mesh, mesh.isMaterialArray {
                            for g in geometry.groups where g.materialIndex < mesh.materials.count {
                                let gm = mesh.materials[g.materialIndex]
                                if gm.visible { st.opaque.append(RenderItem(id: object.id, object: object, geometry: geometry, material: gm, materialVariant: 0, groupOrder: 0, renderOrder: 0, z: 0, group: g)) }
                            }
                        } else if let mesh = object as? Mesh, mesh.material.visible {
                            st.opaque.append(RenderItem(id: object.id, object: object, geometry: geometry, material: mesh.material, materialVariant: 0, groupOrder: 0, renderOrder: 0, z: 0, group: nil))
                        }
                    }
                }
            }
        }
        for ch in object.children { shadowProject(ch, cam, frustum, st) }
    }
}
