// three.js examples/jsm/postprocessing 1:1 이식: Pass / FullScreenQuad / ShaderPass / RenderPass / UnrealBloomPass / OutputPass / FXAAPass / EffectComposer
// (SMAAPass 는 SMAAPass.swift)
import Foundation

class Pass {
    var enabled = true
    var needsSwap = true
    var clear = false
    var renderToScreen = false
    func setSize(_ w: Double, _ h: Double) {}
    func render(_ renderer: Renderer, _ writeBuffer: RenderTarget, _ readBuffer: RenderTarget, _ deltaTime: Double, _ maskActive: Bool) {}
    func dispose() {}
}

/// 전체 화면 삼각형 (three Pass.js FullscreenTriangleGeometry)
final class FullscreenTriangleGeometry: BufferGeometry {
    override init() {
        super.init()
        setAttribute("position", BufferAttribute([-1, 3, 0, -1, -1, 0, 3, -1, 0] as [Double], 3))
        setAttribute("uv", BufferAttribute([0, 2, 0, 0, 2, 0] as [Double], 2))
    }
}
let fsCamera = OrthographicCamera(-1, 1, 1, -1, 0, 1)
let fsGeometry = FullscreenTriangleGeometry()

final class FullScreenQuad {
    let mesh: Mesh
    init(_ m: Material?) { mesh = Mesh(fsGeometry, m ?? MeshBasicMaterial()) }
    func dispose() { }
    func render(_ renderer: Renderer) { renderer.render(mesh, fsCamera) }
    var material: Material { get { return mesh.material } set { mesh.materials = [newValue] } }
}

/// 후처리 공통 정점 셰이더: 합성기 대상 텍스처는 위쪽이 0 행이므로 uv 의 v 를 뒤집어 같은 화면 위치를 읽는다
let POST_VERT = "vUv=float2(uv.x,1.-uv.y);gl_Position=projectionMatrix*modelViewMatrix*float4(position,1.);"

final class ShaderPass: Pass {
    let textureID: String
    var uniforms: [String: UniformValue]
    let material: ShaderMaterial
    let fsQuad: FullScreenQuad
    init(_ m: ShaderMaterial, _ textureID: String = "tDiffuse") {
        self.textureID = textureID; material = m; uniforms = m.uniforms
        fsQuad = FullScreenQuad(m)
        super.init()
    }
    override func render(_ renderer: Renderer, _ writeBuffer: RenderTarget, _ readBuffer: RenderTarget, _ deltaTime: Double, _ maskActive: Bool) {
        if let u = uniforms[textureID] { u.value = readBuffer.texture }
        fsQuad.material = material
        if renderToScreen {
            renderer.setRenderTarget(nil)
            fsQuad.render(renderer)
        } else {
            renderer.setRenderTarget(writeBuffer)
            if clear { renderer.clear(renderer.autoClearColor, renderer.autoClearDepth, renderer.autoClearStencil) }
            fsQuad.render(renderer)
        }
    }
    override func dispose() { material.dispose(); fsQuad.dispose() }
}

final class RenderPass: Pass {
    var scene: Object3D, camera: Camera
    var overrideMaterial: Material? = nil
    var clearColor: Color? = nil
    var clearAlpha: Double? = nil
    var clearDepth = false
    private let oldClearColor = Color()
    init(_ s: Object3D, _ c: Camera) {
        scene = s; camera = c
        super.init()
        clear = true; needsSwap = false
    }
    override func render(_ renderer: Renderer, _ writeBuffer: RenderTarget, _ readBuffer: RenderTarget, _ deltaTime: Double, _ maskActive: Bool) {
        let oldAutoClear = renderer.autoClear
        renderer.autoClear = false
        var oldClearAlpha = 1.0
        var oldOverrideMaterial: Material? = nil
        if let om = overrideMaterial, let sc = scene as? Scene { oldOverrideMaterial = sc.overrideMaterial; sc.overrideMaterial = om }
        if let cc = clearColor { oldClearColor.copy(renderer.clearColor); renderer.setClearColor(cc, renderer.clearAlpha) }
        if let ca = clearAlpha { oldClearAlpha = renderer.clearAlpha; renderer.clearAlpha = ca }
        if clearDepth { renderer.clearDepth() }
        renderer.setRenderTarget(renderToScreen ? nil : readBuffer)
        if clear { renderer.clear(renderer.autoClearColor, renderer.autoClearDepth, renderer.autoClearStencil) }
        renderer.render(scene, camera)
        if clearColor != nil { renderer.setClearColor(oldClearColor) }
        if clearAlpha != nil { renderer.clearAlpha = oldClearAlpha }
        if overrideMaterial != nil, let sc = scene as? Scene { sc.overrideMaterial = oldOverrideMaterial }
        renderer.autoClear = oldAutoClear
    }
}

final class OutputPass: Pass {
    let material: ShaderMaterial
    let fsQuad: FullScreenQuad
    private var outputColorSpace: String? = nil
    private var toneMapping: Int? = nil
    override init() {
        // toneMappingExposure 는 장면 유니폼(renderer.toneMappingExposure)으로 공급되므로 별도 유니폼이 필요 없다
        let u: [String: UniformValue] = ["tDiffuse": UniformValue(nil)]
        material = ShaderMaterial(["uniforms": u, "varyings": "float2 vUv;", "pars": OUTPUT_PARS, "vertexShader": POST_VERT, "fragmentShader": OUTPUT_FRAG])
        fsQuad = FullScreenQuad(material)
        super.init()
    }
    override func render(_ renderer: Renderer, _ writeBuffer: RenderTarget, _ readBuffer: RenderTarget, _ deltaTime: Double, _ maskActive: Bool) {
        material.uniforms["tDiffuse"]!.value = readBuffer.texture
        if outputColorSpace != renderer.outputColorSpace || toneMapping != renderer.toneMapping {
            outputColorSpace = renderer.outputColorSpace; toneMapping = renderer.toneMapping
            material.defines = [:]
            if renderer.outputColorSpace == SRGBColorSpace { material.defines["SRGB_TRANSFER"] = "" }
            switch renderer.toneMapping {
            case LinearToneMapping: material.defines["LINEAR_TONE_MAPPING"] = ""
            case ReinhardToneMapping: material.defines["REINHARD_TONE_MAPPING"] = ""
            case CineonToneMapping: material.defines["CINEON_TONE_MAPPING"] = ""
            case ACESFilmicToneMapping: material.defines["ACES_FILMIC_TONE_MAPPING"] = ""
            case AgXToneMapping: material.defines["AGX_TONE_MAPPING"] = ""
            case NeutralToneMapping: material.defines["NEUTRAL_TONE_MAPPING"] = ""
            default: break
            }
            material.needsUpdate = true
        }
        if renderToScreen {
            renderer.setRenderTarget(nil)
            fsQuad.render(renderer)
        } else {
            renderer.setRenderTarget(writeBuffer)
            if clear { renderer.clear(renderer.autoClearColor, renderer.autoClearDepth, renderer.autoClearStencil) }
            fsQuad.render(renderer)
        }
    }
    override func dispose() { material.dispose(); fsQuad.dispose() }
}

final class FXAAPass: Pass {
    let sp: ShaderPass
    override init() {
        let u: [String: UniformValue] = ["tDiffuse": UniformValue(nil), "resolution": UniformValue(Vector2(1.0 / 1024, 1.0 / 512))]
        let m = ShaderMaterial(["uniforms": u, "varyings": "float2 vUv;", "pars": FXAA_PARS, "vertexShader": POST_VERT, "fragmentShader": FXAA_FRAG])
        sp = ShaderPass(m)
        super.init()
    }
    override func setSize(_ w: Double, _ h: Double) { sp.material.uniforms["resolution"]!.vec2!.set(1 / w, 1 / h) }
    override func render(_ renderer: Renderer, _ writeBuffer: RenderTarget, _ readBuffer: RenderTarget, _ deltaTime: Double, _ maskActive: Bool) {
        sp.renderToScreen = renderToScreen; sp.clear = clear
        sp.render(renderer, writeBuffer, readBuffer, deltaTime, maskActive)
    }
    override func dispose() { sp.dispose() }
}

final class UnrealBloomPass: Pass {
    var resolution: Vector2, strength: Double, radius: Double, threshold: Double
    var clearColor = Color(0, 0, 0)
    var nMips = 5
    var renderTargetsHorizontal: [RenderTarget] = [], renderTargetsVertical: [RenderTarget] = []
    var renderTargetBright: RenderTarget
    var bloomTintColors = [Vector3(1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 1)]
    let highPass: ShaderMaterial
    var separableBlurMaterials: [ShaderMaterial] = []
    let compositeMaterial: ShaderMaterial
    let blendMaterial: ShaderMaterial
    let basic = MeshBasicMaterial()
    let fsQuad = FullScreenQuad(nil)
    static let BlurDirectionX = Vector2(1, 0), BlurDirectionY = Vector2(0, 1)
    /// ext/95-post lite(): 빛 번짐을 절반 해상도에서 계산(setSize 가 w/2,h/2 로 감)
    var halfRes = false
    /// 가우시안 커널 반경(기본 [6,10,14,18,22]; lite 에서 [3,5,7,9,11]). 바꾸면 블러 재질을 다시 만든다.
    var kernelSizes = [6, 10, 14, 18, 22] { didSet { rebuildBlur() } }
    private var curRes: [(Int, Int)] = []

    init(_ res: Vector2, _ strength: Double, _ radius: Double, _ threshold: Double) {
        resolution = Vector2(res.x, res.y); self.strength = strength; self.radius = radius; self.threshold = threshold
        var resx = Int(jsRound(resolution.x / 2)), resy = Int(jsRound(resolution.y / 2))
        var o = RenderTargetOptions(); o.type = HalfFloatType; o.depthBuffer = false; o.generateMipmaps = false
        renderTargetBright = RenderTarget(resx, resy, o)
        renderTargetBright.texture.userData["name"] = "UnrealBloomPass.bright"
        for _ in 0..<5 {
            renderTargetsHorizontal.append(RenderTarget(resx, resy, o))
            renderTargetsVertical.append(RenderTarget(resx, resy, o))
            resx = Int(jsRound(Double(resx) / 2)); resy = Int(jsRound(Double(resy) / 2))
        }
        highPass = ShaderMaterial(["uniforms": ["tDiffuse": UniformValue(nil), "luminosityThreshold": UniformValue(threshold), "smoothWidth": UniformValue(0.01),
                                                "defaultColor": UniformValue(Color(0x000000)), "defaultOpacity": UniformValue(0.0)] as [String: UniformValue],
                                   "varyings": "float2 vUv;", "vertexShader": POST_VERT, "fragmentShader": HIGHPASS_FRAG])
        compositeMaterial = ShaderMaterial(["uniforms": ["blurTexture1": UniformValue(nil), "blurTexture2": UniformValue(nil), "blurTexture3": UniformValue(nil),
                                                         "blurTexture4": UniformValue(nil), "blurTexture5": UniformValue(nil), "bloomStrength": UniformValue(1.0),
                                                         "bloomRadius": UniformValue(0.0),
                                                         "bloomTint0": UniformValue(Vector3(1, 1, 1)), "bloomTint1": UniformValue(Vector3(1, 1, 1)), "bloomTint2": UniformValue(Vector3(1, 1, 1)),
                                                         "bloomTint3": UniformValue(Vector3(1, 1, 1)), "bloomTint4": UniformValue(Vector3(1, 1, 1))] as [String: UniformValue],
                                            "varyings": "float2 vUv;", "pars": COMPOSITE_PARS, "vertexShader": POST_VERT, "fragmentShader": COMPOSITE_FRAG])
        blendMaterial = ShaderMaterial(["uniforms": ["tDiffuse": UniformValue(nil), "opacity": UniformValue(1.0)] as [String: UniformValue],
                                        "varyings": "float2 vUv;", "vertexShader": POST_VERT, "fragmentShader": COPY_FRAG,
                                        "premultipliedAlpha": true, "blending": AdditiveBlending, "depthTest": false, "depthWrite": false, "transparent": true])
        super.init()
        needsSwap = false
        compositeMaterial.uniforms["blurTexture1"]!.value = renderTargetsVertical[0].texture
        compositeMaterial.uniforms["blurTexture2"]!.value = renderTargetsVertical[1].texture
        compositeMaterial.uniforms["blurTexture3"]!.value = renderTargetsVertical[2].texture
        compositeMaterial.uniforms["blurTexture4"]!.value = renderTargetsVertical[3].texture
        compositeMaterial.uniforms["blurTexture5"]!.value = renderTargetsVertical[4].texture
        compositeMaterial.uniforms["bloomStrength"]!.value = strength
        compositeMaterial.uniforms["bloomRadius"]!.value = 0.1
        rebuildBlur()
    }

    /// 블러 재질을 (kernelSizes, 현재 해상도) 로 다시 만든다 (three: setSize / 생성자의 invSize 계산 포함)
    private func rebuildBlur() {
        var resx = Int(jsRound(resolution.x / 2)), resy = Int(jsRound(resolution.y / 2))
        if renderTargetsHorizontal.count == 5, let l = lastSize { resx = l.0; resy = l.1 }
        separableBlurMaterials = []
        for i in 0..<nMips {
            let m = UnrealBloomPass.blurMaterial(kernelSizes[i])
            m.uniforms["invSize"]!.value = Vector2(1.0 / Double(resx), 1.0 / Double(resy))
            separableBlurMaterials.append(m)
            resx = Int(jsRound(Double(resx) / 2)); resy = Int(jsRound(Double(resy) / 2))
        }
    }
    private var lastSize: (Int, Int)? = nil

    override func dispose() {
        for r in renderTargetsHorizontal { r.dispose() }
        for r in renderTargetsVertical { r.dispose() }
        renderTargetBright.dispose()
        for m in separableBlurMaterials { m.dispose() }
        compositeMaterial.dispose(); blendMaterial.dispose(); fsQuad.dispose()
    }

    /// 합성기가 (w*pr, h*pr) 로 부른다. lite(halfRes) 면 한 번 더 절반(max(2, round(w/2))).
    override func setSize(_ widthIn: Double, _ heightIn: Double) {
        var width = widthIn, height = heightIn
        if halfRes { width = Swift.max(2, jsRound(width / 2)); height = Swift.max(2, jsRound(height / 2)) }
        var resx = Int(jsRound(width / 2)), resy = Int(jsRound(height / 2))
        lastSize = (resx, resy)
        renderTargetBright.setSize(resx, resy)
        for i in 0..<nMips {
            renderTargetsHorizontal[i].setSize(resx, resy)
            renderTargetsVertical[i].setSize(resx, resy)
            separableBlurMaterials[i].uniforms["invSize"]!.value = Vector2(1.0 / Double(resx), 1.0 / Double(resy))
            resx = Int(jsRound(Double(resx) / 2)); resy = Int(jsRound(Double(resy) / 2))
        }
    }

    override func render(_ renderer: Renderer, _ writeBuffer: RenderTarget, _ readBuffer: RenderTarget, _ deltaTime: Double, _ maskActive: Bool) {
        let oldClearColor = Color().copy(renderer.clearColor)
        let oldClearAlpha = renderer.clearAlpha
        let oldAutoClear = renderer.autoClear
        renderer.autoClear = false
        renderer.setClearColor(clearColor, 0)
        // 입력을 화면에 그림
        if renderToScreen {
            fsQuad.material = basic
            basic.map = readBuffer.texture; basic.needsUpdate = true
            renderer.setRenderTarget(nil)
            renderer.clear()
            fsQuad.render(renderer)
        }
        // 1. 밝은 영역 추출
        highPass.uniforms["tDiffuse"]!.value = readBuffer.texture
        highPass.uniforms["luminosityThreshold"]!.value = threshold
        fsQuad.material = highPass
        renderer.setRenderTarget(renderTargetBright)
        renderer.clear()
        fsQuad.render(renderer)
        // 2. 밉마다 차례로 블러
        var input = renderTargetBright
        for i in 0..<nMips {
            fsQuad.material = separableBlurMaterials[i]
            separableBlurMaterials[i].uniforms["colorTexture"]!.value = input.texture
            separableBlurMaterials[i].uniforms["direction"]!.value = UnrealBloomPass.BlurDirectionX
            renderer.setRenderTarget(renderTargetsHorizontal[i])
            renderer.clear()
            fsQuad.render(renderer)
            separableBlurMaterials[i].uniforms["colorTexture"]!.value = renderTargetsHorizontal[i].texture
            separableBlurMaterials[i].uniforms["direction"]!.value = UnrealBloomPass.BlurDirectionY
            renderer.setRenderTarget(renderTargetsVertical[i])
            renderer.clear()
            fsQuad.render(renderer)
            input = renderTargetsVertical[i]
        }
        // 3. 합성
        fsQuad.material = compositeMaterial
        compositeMaterial.uniforms["bloomStrength"]!.value = strength
        compositeMaterial.uniforms["bloomRadius"]!.value = radius
        for i in 0..<5 { compositeMaterial.uniforms["bloomTint" + String(i)]!.value = bloomTintColors[i] }
        renderer.setRenderTarget(renderTargetsHorizontal[0])
        renderer.clear()
        fsQuad.render(renderer)
        // 입력 위에 더하기
        fsQuad.material = blendMaterial
        blendMaterial.uniforms["tDiffuse"]!.value = renderTargetsHorizontal[0].texture
        if renderToScreen { renderer.setRenderTarget(nil); fsQuad.render(renderer) }
        else { renderer.setRenderTarget(readBuffer); fsQuad.render(renderer) }
        renderer.setClearColor(oldClearColor, oldClearAlpha)
        renderer.autoClear = oldAutoClear
    }

    static func blurMaterial(_ kernelRadius: Int) -> ShaderMaterial {
        var coefficients: [Double] = []
        let sigma = Double(kernelRadius) / 3
        for i in 0..<kernelRadius { coefficients.append(0.39894 * exp(-0.5 * Double(i * i) / (sigma * sigma)) / sigma) }
        var offsets: [Double] = [], weights: [Double] = []
        var i = 1
        while i < kernelRadius {
            let wa = coefficients[i]
            let wb = (i + 1 < kernelRadius) ? coefficients[i + 1] : 0
            let w = wa + wb
            offsets.append((Double(i) * wa + Double(i + 1) * wb) / w)
            weights.append(w)
            i += 2
        }
        func lit(_ a: [Double]) -> String { return a.map { String(format: "%.17g", $0).contains(".") || String(format: "%.17g", $0).contains("e") ? String(format: "%.17g", $0) : String(format: "%.17g", $0) + ".0" }.joined(separator: ", ") }
        let pars = "#define KERNEL_PAIRS \(offsets.count)\nconstant float gaussianOffsets[KERNEL_PAIRS] = { \(lit(offsets)) };\nconstant float gaussianWeights[KERNEL_PAIRS] = { \(lit(weights)) };\n"
        return ShaderMaterial(["uniforms": ["colorTexture": UniformValue(nil), "invSize": UniformValue(Vector2(0.5, 0.5)), "direction": UniformValue(Vector2(0.5, 0.5)),
                                            "centerWeight": UniformValue(coefficients[0])] as [String: UniformValue],
                               "varyings": "float2 vUv;", "pars": pars, "vertexShader": POST_VERT, "fragmentShader": BLUR_FRAG])
    }
}

final class EffectComposer {
    let renderer: Renderer
    var renderTarget1: RenderTarget, renderTarget2: RenderTarget
    var writeBuffer: RenderTarget, readBuffer: RenderTarget
    var renderToScreen = true
    var passes: [Pass] = []
    var pixelRatioV = 1.0
    var width = 0.0, height = 0.0
    var copyPass: ShaderPass
    var target: RenderTarget { return renderTarget1 }

    init(_ r: Renderer, _ rt: RenderTarget) {
        renderer = r
        pixelRatioV = r.pixelRatio
        width = Double(rt.width); height = Double(rt.height)
        renderTarget1 = rt
        renderTarget2 = rt.clone()
        writeBuffer = renderTarget1
        readBuffer = renderTarget2
        copyPass = ShaderPass(ShaderMaterial(["uniforms": ["tDiffuse": UniformValue(nil), "opacity": UniformValue(1.0)] as [String: UniformValue],
                                              "varyings": "float2 vUv;", "vertexShader": POST_VERT, "fragmentShader": COPY_FRAG, "blending": NoBlending]))
    }
    func swapBuffers() { let t = readBuffer; readBuffer = writeBuffer; writeBuffer = t }
    func addPass(_ p: Pass) { passes.append(p); p.setSize(width * pixelRatioV, height * pixelRatioV) }
    func insertPass(_ p: Pass, _ index: Int) { passes.insert(p, at: index); p.setSize(width * pixelRatioV, height * pixelRatioV) }
    func removePass(_ p: Pass) { if let i = passes.firstIndex(where: { $0 === p }) { passes.remove(at: i) } }
    func isLastEnabledPass(_ i: Int) -> Bool {
        var j = i + 1
        while j < passes.count { if passes[j].enabled { return false }; j += 1 }
        return true
    }
    func render(_ deltaTime: Double = 0) {
        fsPassFrame += 1 // TEMP-PASSLOG
        let current = renderer.getRenderTarget()
        let maskActive = false
        for i in 0..<passes.count {
            let pass = passes[i]
            if !pass.enabled { continue }
            pass.renderToScreen = renderToScreen && isLastEnabledPass(i)
            pass.render(renderer, writeBuffer, readBuffer, deltaTime, maskActive)
            if fsPassLogOn && !pass.renderToScreen && fsPassFrame >= 150 && fsPassFrame < 200 && (pass is RenderPass || pass is UnrealBloomPass) { // TEMP-PASSLOG
                func stat(_ rt: RenderTarget) -> String {
                    let px = renderer.readRenderTargetPixels(rt, rt.width / 2 - 128, rt.height / 2 - 128, 256, 256)
                    var sum = 0.0, sat = 0, n = 0
                    var i = 0; while i + 3 < px.count { let l = 0.299 * Double(px[i]) + 0.587 * Double(px[i + 1]) + 0.114 * Double(px[i + 2]); sum += l; if px[i] == 255 && px[i + 1] == 255 && px[i + 2] == 255 { sat += 1 }; n += 1; i += 4 }
                    return String(format: "mean=%.0f sat=%.0f%%", n > 0 ? sum / Double(n) : -1, n > 0 ? 100.0 * Double(sat) / Double(n) : 0)
                }
                if pass is RenderPass, let m = renderer as? MetalRenderer { FileHandle.standardError.write(("HDR f=" + String(fsPassFrame) + " " + m.debugHDRStats(readBuffer) + "\n").data(using: .utf8)!) }
                FileHandle.standardError.write(("PASS f=" + String(fsPassFrame) + " " + String(describing: type(of: pass)) + " swap=" + String(pass.needsSwap) + " write[" + stat(writeBuffer) + "] read[" + stat(readBuffer) + "]\n").data(using: .utf8)!)
            }
            if pass.needsSwap { swapBuffers() }
        }
        renderer.setRenderTarget(current)
    }
    func reset(_ rt: RenderTarget? = nil) {
        var t = rt
        if t == nil {
            pixelRatioV = renderer.pixelRatio
            width = Double(renderer.domElementWidth); height = Double(renderer.domElementHeight)
            t = renderTarget1.clone(); t!.setSize(Int(width * pixelRatioV), Int(height * pixelRatioV))
        }
        renderTarget1.dispose(); renderTarget2.dispose()
        renderTarget1 = t!; renderTarget2 = t!.clone()
        writeBuffer = renderTarget1; readBuffer = renderTarget2
    }
    func setSize(_ w: Double, _ h: Double) {
        width = w; height = h
        let ew = width * pixelRatioV, eh = height * pixelRatioV
        renderTarget1.setSize(Int(ew), Int(eh)); renderTarget2.setSize(Int(ew), Int(eh))
        for p in passes { p.setSize(ew, eh) }
    }
    func setPixelRatio(_ r: Double) { pixelRatioV = r; setSize(width, height) }
    func dispose() { renderTarget1.dispose(); renderTarget2.dispose(); copyPass.dispose() }
}

// TEMP-PASSLOG
let fsPassLogOn = ProcessInfo.processInfo.environment["FS_PASSLOG"] != nil
var fsPassFrame = 0
