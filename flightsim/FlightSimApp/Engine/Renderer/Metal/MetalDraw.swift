// three.js WebGLRenderer.render / projectObject / renderObjects / renderBufferDirect 대응
import Foundation
#if canImport(Metal)
import Metal
#endif

struct RenderItem {
    var id: Int
    var object: Object3D
    var geometry: BufferGeometry
    var material: Material
    var materialVariant: Int
    var groupOrder: Int
    var renderOrder: Int
    var z: Double
    var group: (start: Int, count: Int, materialIndex: Int)?
}

/// 한 번의 render() 호출 상태 (three 의 currentRenderList / currentRenderState)
final class RenderPassState {
    var opaque: [RenderItem] = [], transparent: [RenderItem] = []
    var lights: [Light] = [], shadowLights: [Light] = []
    let lightsState = LightsState()
    var sceneCache: [Int: (buf: MTLBuffer, off: Int)] = [:]
}

extension MetalRenderer {
    static let projScreen = Matrix4()

    // MARK: render()

    func doRender(_ scene: Object3D, _ camera: Camera) {
        renderDepth += 1; defer { renderDepth -= 1 }
        if fsRenderLogOn && frameIndex >= 200 && fsRenderLogN < 4000 { // TEMP-RENDERLOG
            fsRenderLogN += 1
            FileHandle.standardError.write(("RND f=" + String(frameIndex) + " d=" + String(renderDepth) + " tgt=" + (curTarget.isScreen ? "screen" : "rt") + " main=" + String(scene === S) + " cam=" + String(camera === C) + " kids=" + String(scene.children.count) + (scene === S ? (" CAM pos=" + String(format: "%.0f,%.0f,%.0f", camera.matrixWorld.elements[12], camera.matrixWorld.elements[13], camera.matrixWorld.elements[14]) + " fwd=" + String(format: "%.2f,%.2f,%.2f", -camera.matrixWorld.elements[8], -camera.matrixWorld.elements[9], -camera.matrixWorld.elements[10]) + " fov=" + String(format: "%.1f", (camera as? PerspectiveCamera)?.fov ?? -1) + " asp=" + String(format: "%.3f", (camera as? PerspectiveCamera)?.aspect ?? -1) + " near=" + String(format: "%.2f", camera.near) + " far=" + String(format: "%.0f", camera.far) + " p0=" + String(format: "%.3f", camera.projectionMatrix.elements[0]) + " p5=" + String(format: "%.3f", camera.projectionMatrix.elements[5])) : "") + "\n").data(using: .utf8)!)
        }
        if scene.matrixWorldAutoUpdate { scene.updateMatrixWorld() }
        if camera.parent == nil && camera.matrixWorldAutoUpdate { camera.updateMatrixWorld() }
        info.render.frame += 1
        let sc = scene as? Scene
        let c = DrawContext()
        stamp += 1; c.stamp = stamp
        c.renderer = self; c.camera = camera; c.scene = sc
        c.cameraWorld = Vector3().setFromMatrixPosition(camera.matrixWorld)
        c.globalPlanesSetup(clippingPlanes, camera)
        let proj = MetalRenderer.projScreen.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse)
        let frustum = Frustum().setFromProjectionMatrix(proj)
        let st = RenderPassState()
        projectObject(scene, camera, 0, frustum, proj, st)
        if sortObjects {
            st.opaque.sort { a, b in
                if a.groupOrder != b.groupOrder { return a.groupOrder < b.groupOrder }
                if a.renderOrder != b.renderOrder { return a.renderOrder < b.renderOrder }
                if a.material.uuid != b.material.uuid { let ia = materialId(a.material), ib = materialId(b.material); if ia != ib { return ia < ib } }
                if a.materialVariant != b.materialVariant { return a.materialVariant < b.materialVariant }
                if a.z != b.z { return a.z < b.z }
                return a.id < b.id
            }
            st.transparent.sort { a, b in
                if a.groupOrder != b.groupOrder { return a.groupOrder < b.groupOrder }
                if a.renderOrder != b.renderOrder { return a.renderOrder < b.renderOrder }
                if a.z != b.z { return a.z > b.z }
                return a.id < b.id
            }
        }
        if info.autoReset { info.reset() }
        c.shadowsEnabled = shadowMap.enabled && !st.shadowLights.isEmpty
        if compileOnly { st.lightsState.setup(st.lights); compilePass(st, scene, camera, c); return }
        let savedTarget = renderTarget
        renderShadowMaps(st.shadowLights, scene, camera, c)
        if renderTarget !== savedTarget { setRenderTarget(savedTarget) }
        st.lightsState.setup(st.lights)
        c.lights = st.lightsState
        // 배경 / 지우기
        if let col = sc?.background as? Color { glClear = (col.r, col.g, col.b, 1) } else { glClear = (clearColor.r, clearColor.g, clearColor.b, clearAlpha) }
        if autoClear { clear(autoClearColor, autoClearDepth, autoClearStencil) }
        updateEnvironment(sc)
        st.lightsState.setupView(camera)
        c.vpHeight = Double(curTarget.height > 0 ? curTarget.height : Int(Double(domElementHeight) * pixelRatio))
        prepareVpHeight(c)
        for item in st.opaque { drawItem(item, sc, camera, c, st) }
        for item in st.transparent { drawItem(item, sc, camera, c, st) }
    }

    func materialId(_ m: Material) -> Int {
        if let g = m.gpuHandle as? MaterialGPU { return g.id }
        let g = MaterialGPU(); nextMaterialId += 1; g.id = nextMaterialId; m.gpuHandle = g; return g.id
    }
    func materialGPU(_ m: Material) -> MaterialGPU {
        if let g = m.gpuHandle as? MaterialGPU { return g }
        let g = MaterialGPU(); nextMaterialId += 1; g.id = nextMaterialId; m.gpuHandle = g; return g
    }

    func prepareVpHeight(_ c: DrawContext) {
        if curTarget.isScreen { _ = prepareScreen(); c.vpHeight = Double(screen.height) }
        else { c.vpHeight = Double(curTarget.height) }
    }

    // MARK: projectObject

    func projectObject(_ object: Object3D, _ camera: Camera, _ groupOrderIn: Int, _ frustum: Frustum, _ proj: Matrix4, _ st: RenderPassState) {
        if !object.visible { return }
        var groupOrder = groupOrderIn
        if object.layers.test(camera.layers) {
            if object is Group { groupOrder = object.renderOrder }
            else if let l = object as? Light {
                st.lights.append(l)
                if l.castShadow { st.shadowLights.append(l) }
            } else if let sp = object as? Sprite {
                if !sp.frustumCulled || frustum.intersectsObject(sp) {
                    let v = Vector3().setFromMatrixPosition(sp.matrixWorld).applyMatrix4(proj)
                    if sp.material.visible { push(st, sp, Sprite.geometry, sp.material, groupOrder, v.z, nil) }
                }
            } else if object is Mesh || object is Line || object is Points {
                if !object.frustumCulled || frustum.intersectsObject(object) {
                    let geometry = (object as! GeometryHolder).geometryRef!
                    var z = 0.0
                    if sortObjects {
                        if let im = object as? InstancedMesh, let bs = { () -> Sphere? in if im.boundingSphere == nil { im.computeBoundingSphere() }; return im.boundingSphere }() {
                            z = Vector3().copy(bs.center).applyMatrix4(object.matrixWorld).applyMatrix4(proj).z
                        } else {
                            if geometry.boundingSphere == nil { geometry.computeBoundingSphere() }
                            z = Vector3().copy(geometry.boundingSphere?.center ?? Vector3()).applyMatrix4(object.matrixWorld).applyMatrix4(proj).z
                        }
                    }
                    if let mesh = object as? Mesh {
                        if mesh.isMaterialArray {
                            for g in geometry.groups { if g.materialIndex < mesh.materials.count { let gm = mesh.materials[g.materialIndex]; if gm.visible { push(st, object, geometry, gm, groupOrder, z, g) } } }
                        } else if mesh.material.visible { push(st, object, geometry, mesh.material, groupOrder, z, nil) }
                    } else if let l = object as? Line { if l.material.visible { push(st, object, geometry, l.material, groupOrder, z, nil) } }
                    else if let p = object as? Points { if p.material.visible { push(st, object, geometry, p.material, groupOrder, z, nil) } }
                }
            }
        }
        for ch in object.children { projectObject(ch, camera, groupOrder, frustum, proj, st) }
    }

    func push(_ st: RenderPassState, _ o: Object3D, _ g: BufferGeometry, _ m: Material, _ groupOrder: Int, _ z: Double, _ group: (start: Int, count: Int, materialIndex: Int)?) {
        let variant = (o is InstancedMesh ? 2 : 0) + (o is SkinnedMesh ? 1 : 0)
        let it = RenderItem(id: o.id, object: o, geometry: g, material: m, materialVariant: variant, groupOrder: groupOrder, renderOrder: o.renderOrder, z: z, group: group)
        if m.transparent { st.transparent.append(it) } else { st.opaque.append(it) }
    }

    // MARK: renderObject

    func drawItem(_ item: RenderItem, _ scene: Scene?, _ camera: Camera, _ c: DrawContext, _ st: RenderPassState) {
        var material = item.material
        if let ov = scene?.overrideMaterial { material = ov }
        let object = item.object
        if !object.layers.test(camera.layers) { return }
        let curStamp = c.stamp
        if let cb = object.onBeforeRender { cb(self, scene ?? Scene(), camera, item.geometry, material, object) }
        // 중첩 render 가 대상/인코더를 바꿨을 수 있으므로 상태를 복원한다
        _ = curStamp
        object.modelViewMatrix.multiplyMatrices(camera.matrixWorldInverse, object.matrixWorld)
        object.normalMatrix.getNormalMatrix(object.modelViewMatrix)
        if material.transparent && material.side == DoubleSide {
            material.side = BackSide; material.needsUpdate = true
            drawBuffer(camera, scene, item.geometry, material, object, item.group, c, st)
            material.side = FrontSide; material.needsUpdate = true
            drawBuffer(camera, scene, item.geometry, material, object, item.group, c, st)
            material.side = DoubleSide
        } else {
            drawBuffer(camera, scene, item.geometry, material, object, item.group, c, st)
        }
        object.onAfterRender?(self, scene ?? Scene(), camera, item.geometry, material, object)
    }

    // MARK: 프로그램 선택

    func programFor(_ material: Material, _ object: Object3D, _ geometry: BufferGeometry, _ c: DrawContext) -> (MetalProgram, [String: UniformValue])? {
        let mg = materialGPU(material)
        let kind = matKind(material)
        let gg = geometryGPU(geometry)
        var s = ProgState()
        let lit = kind == .standard
        s.instancing = object is InstancedMesh
        s.instancingColor = (object as? InstancedMesh)?.instanceColor != nil
        s.skinning = object is SkinnedMesh
        s.hasNormal = geometry.attributes["normal"] != nil
        s.colorItem = geometry.attributes["color"]?.itemSize ?? 0
        s.hasUv = geometry.attributes["uv"] != nil
        s.pointsObject = object is Points
        if lit {
            s.numDir = c.lights.directional.count; s.numPoint = c.lights.point.count; s.numSpot = c.lights.spot.count; s.numHemi = c.lights.hemi.count
            s.numDirShadows = c.lights.directionalShadow.count; s.shadowEnabled = c.shadowsEnabled; s.lightsVersion = c.lights.version
            s.env = c.scene?.environment != nil
        }
        s.fog = c.scene?.fog != nil || c.scene?.fogExp2 != nil
        s.fogExp2 = c.scene?.fogExp2 != nil && c.scene?.fog == nil
        s.toneMapping = renderTarget == nil ? (material.toneMapped ? toneMapping : NoToneMapping) : NoToneMapping
        s.outputSRGB = renderTarget == nil && outputColorSpace == SRGBColorSpace
        let clip = clipState(material, c)
        s.clipN = clip.n; s.clipI = clip.i
        c.clipFlat = clip.flat; c.clipLocal = clip.local
        // 빠른 키
        var h = UInt64(1469598103934665603)
        func mix(_ v: Int) { h = (h ^ UInt64(truncatingIfNeeded: v)) &* 1099511628211 }
        mix(material.version); mix(gg.id); mix(geometry.attributes.count); mix(s.instancing ? 1 : 0); mix(s.instancingColor ? 1 : 0); mix(s.skinning ? 1 : 0)
        mix(s.hasNormal ? 1 : 0); mix(s.colorItem); mix(s.hasUv ? 1 : 0); mix(s.pointsObject ? 1 : 0); mix(s.numDir); mix(s.numPoint); mix(s.numSpot); mix(s.numHemi); mix(s.numDirShadows)
        mix(s.shadowEnabled ? 1 : 0); mix(s.lightsVersion); mix(s.fog ? 1 : 0); mix(s.fogExp2 ? 1 : 0); mix(s.env ? 1 : 0); mix(s.clipN); mix(s.clipI); mix(s.toneMapping); mix(s.outputSRGB ? 1 : 0)
        mix(c.isShadowPass ? 1 : 0)
        if mg.version == material.version, mg.fastKey == h, let p = mg.current { return (p, mg.currentUniforms) }
        if mg.version != material.version { mg.features = computeFeatures(material); mg.version = material.version }
        let f = mg.features
        s.geoSig = geometrySignature(geometry); s.kind = String(describing: kind)
        var baseKey = progStateKey(s) + "|" + String(f.bits) + "|" + material.type + "|" + (material.customProgramCacheKey?() ?? "")
        if let sm = material as? ShaderMaterial { baseKey += "|" + String((sm.vertexShader + sm.fragmentShader + sm.pars + sm.varyings).hashValue) + String(sm.defines.sorted(by: { $0.key < $1.key }).description.hashValue) }
        if kind == .depth { baseKey += c.isShadowPass ? "|sh" : "" }
        if let e = mg.programs[baseKey] { mg.current = e.program; mg.currentUniforms = e.uniforms; mg.fastKey = h; return (e.program, e.uniforms) }
        // 새 프로그램: onBeforeCompile 패치 적용
        var patch: ShaderPatch? = nil
        if kind != .shader, let cb = material.onBeforeCompile {
            let p = ShaderPatch(); let t = templateName(kind)
            p.vertexShader = ShaderChunkLib[t + "_vert"] ?? ""; p.fragmentShader = ShaderChunkLib[t + "_frag"] ?? ""
            cb(p); patch = p
        }
        var req = makeRequest(material, f, s, geometry, kind, patch)
        let uni: [String: UniformValue] = (material as? ShaderMaterial)?.uniforms ?? patch?.uniforms ?? [:]
        addCustomUniforms(&req, uni)
        let full = baseKey + "|" + String((req.vertexSource + "\u{1}" + req.fragmentSource + req.vertexDefines.joined() + req.fragmentDefines.joined()).hashValue)
        let prog: MetalProgram
        if let p = programCache[full] { prog = p }
        else if failedPrograms.contains(full) { return nil }
        else if let p = buildProgram(req, full) { programCache[full] = p; prog = p }
        else { failedPrograms.insert(full); return nil }
        let uniforms = (material as? ShaderMaterial) != nil ? [:] : uni
        mg.programs[baseKey] = (prog, uniforms); mg.current = prog; mg.currentUniforms = uniforms; mg.fastKey = h
        return (prog, uniforms)
    }

    // MARK: 클리핑 (three WebGLClipping)

    func clipState(_ m: Material, _ c: DrawContext) -> (n: Int, i: Int, flat: [Float], local: Bool) {
        let local = m.clippingPlanes ?? []
        if !localClippingEnabled || local.isEmpty || (c.isShadowPass) {
            if c.isShadowPass { return (0, 0, [], false) }
            return (c.numGlobalPlanes, 0, c.globalFlat, false)
        }
        let nGlobal = c.numGlobalPlanes
        var flat = Array(c.globalFlat.prefix(nGlobal * 4))
        let vm = c.camera.matrixWorldInverse, nm = Matrix3().getNormalMatrix(vm)
        let pl = Plane()
        for p in local { pl.copy(p).applyMatrix4(vm, nm); flat += [Float(pl.normal.x), Float(pl.normal.y), Float(pl.normal.z), Float(pl.constant)] }
        return (local.count + nGlobal, m.clipIntersection ? local.count : 0, flat, true)
    }

    // MARK: 상태 변환

    func blendFactors(_ m: Material) -> (sRGB: MTLBlendFactor, dRGB: MTLBlendFactor, sA: MTLBlendFactor, dA: MTLBlendFactor)? {
        var b = m.blending
        if b == NormalBlending && !m.transparent { b = NoBlending }
        let pm = m.premultipliedAlpha
        switch b {
        case NormalBlending: return pm ? (.one, .oneMinusSourceAlpha, .one, .oneMinusSourceAlpha) : (.sourceAlpha, .oneMinusSourceAlpha, .one, .oneMinusSourceAlpha)
        case AdditiveBlending: return pm ? (.one, .one, .one, .one) : (.sourceAlpha, .one, .one, .one)
        case SubtractiveBlending: return pm ? (.zero, .oneMinusSourceColor, .zero, .oneMinusSourceColor) : (.zero, .oneMinusSourceColor, .zero, .one)
        case MultiplyBlending: return pm ? (.zero, .sourceColor, .zero, .sourceColor) : (.zero, .sourceColor, .zero, .sourceAlpha)
        default: return nil
        }
    }

    func depthState(_ test: Bool, _ write: Bool) -> MTLDepthStencilState {
        let key = (test ? 1 : 0) | (write ? 2 : 0)
        if let s = depthStateCache[key] { return s }
        let d = MTLDepthStencilDescriptor()
        d.depthCompareFunction = test ? .lessEqual : .always
        d.isDepthWriteEnabled = test && write
        let s = device.makeDepthStencilState(descriptor: d)!
        depthStateCache[key] = s
        return s
    }

    func pipeline(_ p: MetalProgram, _ m: Material, _ tg: TargetGPU, _ gg: GeometryGPU) -> MTLRenderPipelineState? {
        let bf = blendFactors(m)
        let key = tg.formatKey + "|" + (bf == nil ? "n" : "\(bf!.sRGB.rawValue).\(bf!.dRGB.rawValue).\(bf!.sA.rawValue).\(bf!.dA.rawValue)") + (m.colorWrite ? "w" : "x") + (m.alphaToCoverage && tg.samples > 1 ? "a" : "")
        if let s = p.pipelines[key] { return s }
        let d = MTLRenderPipelineDescriptor()
        d.label = p.key.prefix(40).description
        d.vertexFunction = p.vs; d.fragmentFunction = p.fs
        let vd = MTLVertexDescriptor()
        for (i, a) in p.build.attributes.enumerated() {
            let bi = 4 + i
            let fmt: MTLVertexFormat
            switch a.type { case "float": fmt = .float; case "float2": fmt = .float2; case "float3": fmt = .float3; default: fmt = .float4 }
            if a.type == "float4x4" {
                for k in 0..<4 { vd.attributes[a.index + k].format = .float4; vd.attributes[a.index + k].offset = k * 16; vd.attributes[a.index + k].bufferIndex = bi }
                vd.layouts[bi].stride = 64
            } else {
                let comps = a.type == "float" ? 1 : a.type == "float2" ? 2 : a.type == "float3" ? 3 : 4
                vd.attributes[a.index].format = fmt; vd.attributes[a.index].offset = 0; vd.attributes[a.index].bufferIndex = bi
                vd.layouts[bi].stride = comps * 4
            }
            if a.instanced { vd.layouts[bi].stepFunction = .perInstance; vd.layouts[bi].stepRate = 1 } else { vd.layouts[bi].stepFunction = .perVertex }
        }
        d.vertexDescriptor = vd
        if tg.color != nil || tg.isScreen {
            let ca = d.colorAttachments[0]!
            ca.pixelFormat = tg.colorFormat
            ca.writeMask = m.colorWrite ? .all : []
            if let b = bf {
                ca.isBlendingEnabled = true
                ca.sourceRGBBlendFactor = b.sRGB; ca.destinationRGBBlendFactor = b.dRGB; ca.sourceAlphaBlendFactor = b.sA; ca.destinationAlphaBlendFactor = b.dA
                ca.rgbBlendOperation = .add; ca.alphaBlendOperation = .add
            }
        }
        if tg.depth != nil { d.depthAttachmentPixelFormat = tg.depthFormat }
        d.rasterSampleCount = tg.samples
        d.isAlphaToCoverageEnabled = m.alphaToCoverage && tg.samples > 1
        do { let s = try device.makeRenderPipelineState(descriptor: d); p.pipelines[key] = s; return s }
        catch { print("[pipeline] 생성 실패: " + String(describing: error)); return nil }
    }

    // MARK: renderBufferDirect

    func drawBuffer(_ camera: Camera, _ scene: Scene?, _ geometry: BufferGeometry, _ material: Material, _ object: Object3D, _ group: (start: Int, count: Int, materialIndex: Int)?, _ c: DrawContext, _ st: RenderPassState) {
        guard let posAttr = geometry.attributes["position"] else { return }
        c.camera = camera; c.object = object; c.material = material; c.scene = scene
        c.modelViewMatrix = object.modelViewMatrix; c.normalMatrix = object.normalMatrix
        guard let (prog, patchUniforms) = programFor(material, object, geometry, c) else { return }
        if let s = material as? ShaderMaterial { c.customUniforms = s.uniforms } else { c.customUniforms = patchUniforms }
        let gg = geometryGPU(geometry)
        // 그릴 범위
        var primitive = MTLPrimitiveType.triangle
        var rangeFactor = 1
        if object is Points { primitive = .point } else if object is LineSegments { primitive = .line; rangeFactor = 2 } else if object is Line { primitive = .lineStrip }
        let idx = geometry.index
        let dataCount = idx?.count ?? posAttr.count
        var drawStart = Swift.max(0, geometry.drawRange.start * rangeFactor)
        var drawEnd = Swift.min(dataCount, geometry.drawRange.start &+ geometry.drawRange.count)
        if geometry.drawRange.count == Int.max { drawEnd = dataCount }
        if let g = group { drawStart = Swift.max(drawStart, g.start); drawEnd = Swift.min(drawEnd, g.start + g.count) }
        let drawCount = drawEnd - drawStart
        if drawCount <= 0 { return }
        var instances = 1
        if let im = object as? InstancedMesh { instances = im.count; if instances == 0 { return } }
        else if geometry is InstancedBufferGeometry, let n = geometry.instanceCount { instances = n }
        if compileOnly { return }
        guard let e = ensureEncoder() else { return }
        let tg = curTarget
        // 부분 갱신된 대상 크기에 맞춘 높이
        c.vpHeight = Double(tg.height)
        guard let pso = pipeline(prog, material, tg, gg) else { return }
        if bPipeline !== (pso as AnyObject) { e.setRenderPipelineState(pso); bPipeline = pso as AnyObject }
        // 깊이 / 컬링 / 오프셋
        let ds = depthState(material.depthTest, material.depthWrite && !(c.isShadowPass && false))
        if tg.depth != nil { if bDepth !== (ds as AnyObject) { e.setDepthStencilState(ds); bDepth = ds as AnyObject } }
        let frontFaceCW = (object is Mesh) && object.matrixWorld.determinant() < 0
        var flip = material.side == BackSide; if frontFaceCW { flip = !flip }
        let cull: MTLCullMode = material.side == DoubleSide ? .none : .back
        let cullKey = cull.rawValue == MTLCullMode.none.rawValue ? 0 : 1
        if bCull != cullKey || bFlip != flip {
            e.setCullMode(cull); e.setFrontFacing(flip ? .clockwise : .counterClockwise); bCull = cullKey; bFlip = flip
        }
        let bias = material.polygonOffset ? (material.polygonOffsetFactor, material.polygonOffsetUnits) : (0.0, 0.0)
        if bBias.f != bias.0 || bBias.u != bias.1 { e.setDepthBias(Float(bias.1), slopeScale: Float(bias.0), clamp: 0); bBias = (bias.0, bias.1) }
        let wire = material.wireframe && primitive == .triangle
        if bFill != wire { e.setTriangleFillMode(wire ? .lines : .fill); bFill = wire }
        // 유니폼
        writeUniforms(e, prog, material, c, st)
        // 스키닝 뼈대
        if prog.build.usesBones, let sk = object as? SkinnedMesh, let skel = sk.skeleton {
            skel.update()
            let a = arena.alloc(Swift.max(64, skel.boneMatrices.count * 4))
            skel.boneMatrices.withUnsafeBytes { _ = memcpy(a.ptr, $0.baseAddress!, $0.count) }
            e.setVertexBuffer(a.buffer, offset: a.offset, index: 3)
        } else {
            // vs_main 은 항상 bones [[buffer(3)]] 인자를 선언한다. 스키닝이 아니어도 비워 두면 Metal 검증이 abort 하므로 더미를 묶는다
            let a = arena.alloc(64)
            e.setVertexBuffer(a.buffer, offset: a.offset, index: 3)
        }
        // 텍스처
        bindTextures(e, prog, material, c)
        // 정점 버퍼
        for (i, a) in prog.build.attributes.enumerated() {
            var buf: MTLBuffer?
            if a.name == "instanceMatrix", let im = object as? InstancedMesh { buf = attributeBuffer(gg, "instanceMatrix" + String(object.id), im.instanceMatrix) }
            else if a.name == "instanceColor", let im = object as? InstancedMesh, let ic = im.instanceColor { buf = attributeBuffer(gg, "instanceColor" + String(object.id), ic) }
            else if let at = geometry.attributes[a.name] { buf = attributeBuffer(gg, a.name, at) }
            e.setVertexBuffer(buf, offset: 0, index: 4 + i)
        }
        if let ib = idx, let ibuf = indexBuffer(gg, ib) {
            let isz = gg.indexIs32 ? 4 : 2
            e.drawIndexedPrimitives(type: primitive, indexCount: drawCount, indexType: gg.indexIs32 ? .uint32 : .uint16, indexBuffer: ibuf, indexBufferOffset: drawStart * isz, instanceCount: instances)
        } else {
            e.drawPrimitives(type: primitive, vertexStart: drawStart, vertexCount: drawCount, instanceCount: instances)
        }
        encDraws += 1
        info.render.calls += 1
        switch primitive {
        case .triangle: info.render.triangles += (drawCount / 3) * instances
        case .point: info.render.points += drawCount * instances
        default: info.render.lines += (primitive == .line ? drawCount / 2 : Swift.max(0, drawCount - 1)) * instances
        }
    }

    // MARK: 유니폼 / 텍스처 바인딩

    func writeUniforms(_ e: MTLRenderCommandEncoder, _ p: MetalProgram, _ m: Material, _ c: DrawContext, _ st: RenderPassState) {
        // 장면
        if !c.clipLocal, let sc = st.sceneCache[p.id] {
            e.setVertexBuffer(sc.buf, offset: sc.off, index: 0); e.setFragmentBuffer(sc.buf, offset: sc.off, index: 0)
        } else {
            let a = arena.alloc(p.build.scene.size)
            UniformWriter.fill(p.build.scene, p.sceneKeys, c, a.ptr)
            e.setVertexBuffer(a.buffer, offset: a.offset, index: 0); e.setFragmentBuffer(a.buffer, offset: a.offset, index: 0)
            if !c.clipLocal { st.sceneCache[p.id] = (a.buffer, a.offset) }
        }
        // 재질
        let mg = materialGPU(m)
        let reuse = mg.umatProgram == p.id && mg.umatStamp == c.stamp && c.object.onBeforeRender == nil && !(m is ShaderMaterial) && mg.umatBuffer != nil
        if reuse, let b = mg.umatBuffer {
            e.setVertexBuffer(b, offset: mg.umatOffset, index: 1); e.setFragmentBuffer(b, offset: mg.umatOffset, index: 1)
        } else {
            let a = arena.alloc(p.build.material.size)
            UniformWriter.fill(p.build.material, p.matKeys, c, a.ptr)
            e.setVertexBuffer(a.buffer, offset: a.offset, index: 1); e.setFragmentBuffer(a.buffer, offset: a.offset, index: 1)
            mg.umatBuffer = a.buffer; mg.umatOffset = a.offset; mg.umatProgram = p.id; mg.umatStamp = c.stamp
        }
        // 오브젝트
        let a = arena.alloc(p.build.object.size)
        UniformWriter.fill(p.build.object, p.objKeys, c, a.ptr)
        e.setVertexBuffer(a.buffer, offset: a.offset, index: 2); e.setFragmentBuffer(a.buffer, offset: a.offset, index: 2)
    }

    func textureValue(_ key: TKey, _ name: String, _ m: Material, _ c: DrawContext) -> Texture? {
        switch key {
        case .map: return UniformWriter.mapOf(m)
        case .alphaMap: return m.alphaMapRef
        case .aoMap: return (m as? MeshStandardMaterial)?.aoMap ?? (m as? MeshBasicMaterial)?.aoMap
        case .lightMap: return (m as? MeshStandardMaterial)?.lightMap ?? (m as? MeshBasicMaterial)?.lightMap
        case .emissiveMap: return (m as? MeshStandardMaterial)?.emissiveMap
        case .bumpMap: return (m as? MeshStandardMaterial)?.bumpMap
        case .normalMap: return (m as? MeshStandardMaterial)?.normalMap
        case .roughnessMap: return (m as? MeshStandardMaterial)?.roughnessMap
        case .metalnessMap: return (m as? MeshStandardMaterial)?.metalnessMap
        case .custom:
            let v = c.customUniforms[name]?.value
            if let t = v as? Texture { return t }
            if let r = v as? RenderTarget { return r.texture }
            return nil
        default: return nil
        }
    }

    func bindTextures(_ e: MTLRenderCommandEncoder, _ p: MetalProgram, _ m: Material, _ c: DrawContext) {
        for (i, b) in p.build.textures.enumerated() {
            let key = p.texKeys[i]
            switch b.kind {
            case "depth":
                let n = Swift.max(1, b.count)
                for k in 0..<n {
                    var tx: MTLTexture? = whiteDepth
                    if k < c.lights.directionalShadowMap.count, let rt = c.lights.directionalShadowMap[k], let d = rt.depthTexture?.gpuHandle as? DepthGPU { tx = d.tex }
                    e.setFragmentTexture(tx, index: b.textureIndex + k)
                }
            case "cube":
                e.setFragmentTexture(key == .envMap ? (envCube ?? whiteCube) : whiteCube, index: b.textureIndex)
            default:
                if key == .dfgLUT { e.setFragmentTexture(dfgTex, index: b.textureIndex); continue }
                if b.count > 0 {
                    let arr = c.customUniforms[b.name]?.value as? [Texture] ?? []
                    for k in 0..<b.count {
                        let t: Texture? = k < arr.count ? arr[k] : nil
                        let tx = t.flatMap { gpuTexture($0, forSampling: true) } ?? whiteTex
                        e.setFragmentTexture(tx, index: b.textureIndex + k)
                        if b.samplerIndex >= 0 && k == 0 { e.setFragmentSamplerState(sampler(t, hasMips: (tx?.mipmapLevelCount ?? 1) > 1), index: b.samplerIndex) }
                    }
                    continue
                }
                let t = textureValue(key, b.name, m, c)
                let tx = t.flatMap { gpuTexture($0, forSampling: true) } ?? whiteTex
                if fsMapLogOn, key == .map, let tt = t, tt.canvas != nil, !fsMapSeen.contains(ObjectIdentifier(tt)) { // TEMP-MAPLOG
                    fsMapSeen.insert(ObjectIdentifier(tt))
                    if let g = tx, g.width >= 128 {
                        func texel(_ lv: Int) -> String {
                            let ww = Swift.max(1, g.width >> lv), hh = Swift.max(1, g.height >> lv); var px = [UInt8](repeating: 0, count: 4)
                            g.getBytes(&px, bytesPerRow: 4, from: MTLRegionMake2D(ww / 2, hh / 2, 1, 1), mipmapLevel: lv)
                            return "L\(lv)=(\(px[0]),\(px[1]),\(px[2]),\(px[3]))"
                        }
                        var o = "MAPLOG tex=\(g.width)x\(g.height) fmt=\(g.pixelFormat.rawValue) mips=\(g.mipmapLevelCount) ver=\(tt.version) ring=\(frameIndex % 3)"
                        o += " " + texel(0) + " " + texel(Swift.min(3, g.mipmapLevelCount - 1)) + " " + texel(g.mipmapLevelCount - 1) + " hasMips=\((g.mipmapLevelCount) > 1) minF=\(tt.minFilter) aniso=\(tt.anisotropy)\n"
                        FileHandle.standardError.write(o.data(using: .utf8)!)
                        let gg2 = g
                        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                            func texel2(_ lv: Int) -> String {
                                let ww = Swift.max(1, gg2.width >> lv), hh = Swift.max(1, gg2.height >> lv); var px = [UInt8](repeating: 0, count: 4)
                                gg2.getBytes(&px, bytesPerRow: 4, from: MTLRegionMake2D(ww / 2, hh / 2, 1, 1), mipmapLevel: lv)
                                return "L\(lv)=(\(px[0]),\(px[1]),\(px[2]),\(px[3]))"
                            }
                            let o2 = "MAPLOG2 later tex=\(gg2.width)x\(gg2.height) " + texel2(0) + " " + texel2(1) + " " + texel2(Swift.min(3, gg2.mipmapLevelCount - 1)) + " " + texel2(gg2.mipmapLevelCount - 1) + "\n"
                            FileHandle.standardError.write(o2.data(using: .utf8)!)
                        }
                    }
                }
                e.setFragmentTexture(tx, index: b.textureIndex)
                if b.samplerIndex >= 0 { e.setFragmentSamplerState(sampler(t, hasMips: (tx?.mipmapLevelCount ?? 1) > 1), index: b.samplerIndex) }
            }
        }
    }

    // MARK: compile

    func doCompile(_ scene: Object3D, _ camera: Camera) {
        compileOnly = true; defer { compileOnly = false }
        doRender(scene, camera)
    }

    func compilePass(_ st: RenderPassState, _ scene: Object3D, _ camera: Camera, _ c: DrawContext) {
        c.lights = st.lightsState
        c.shadowsEnabled = shadowMap.enabled && !st.shadowLights.isEmpty
        for item in st.opaque + st.transparent {
            var m = item.material; if let ov = (scene as? Scene)?.overrideMaterial { m = ov }
            c.camera = camera; c.object = item.object; c.material = m
            _ = programFor(m, item.object, item.geometry, c)
        }
    }
}

extension DrawContext {
    /// 전역 클리핑 평면을 시점 좌표로 바꿔 둔다 (WebGLClipping.setGlobalState)
    func globalPlanesSetup(_ planes: [Plane], _ camera: Camera) {
        numGlobalPlanes = planes.count
        globalFlat = []
        if planes.isEmpty { return }
        let vm = camera.matrixWorldInverse, nm = Matrix3().getNormalMatrix(vm), pl = Plane()
        for p in planes { pl.copy(p).applyMatrix4(vm, nm); globalFlat += [Float(pl.normal.x), Float(pl.normal.y), Float(pl.normal.z), Float(pl.constant)] }
    }
}

// TEMP-RENDERLOG
let fsRenderLogOn = ProcessInfo.processInfo.environment["FS_RENDERLOG"] != nil
var fsRenderLogN = 0

// TEMP-MAPLOG
let fsMapLogOn = ProcessInfo.processInfo.environment["FS_MAPLOG"] != nil
var fsMapSeen = Set<ObjectIdentifier>()
