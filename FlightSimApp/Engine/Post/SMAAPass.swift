// three.js examples/jsm/postprocessing/SMAAPass.js + shaders/SMAAShader.js 이식
// SMAA 셰이더는 GL 좌표(v 위쪽)로 쓰여 있으므로, 렌더 대상 텍스처를 읽을 때만 v 를 뒤집어 같은 화면 위치를 읽는다(rtS).
import Foundation

final class SMAAPass: Pass {
    let edgesRT: RenderTarget, weightsRT: RenderTarget
    let areaTexture = Texture(), searchTexture = Texture()
    let materialEdges: ShaderMaterial, materialWeights: ShaderMaterial, materialBlend: ShaderMaterial
    let fsQuad = FullScreenQuad(nil)

    override init() {
        var o = RenderTargetOptions(); o.depthBuffer = false; o.type = HalfFloatType
        edgesRT = RenderTarget(1, 1, o)
        weightsRT = RenderTarget(1, 1, o)
        areaTexture.image = smaaAreaImage()
        areaTexture.minFilter = LinearFilter; areaTexture.generateMipmaps = false; areaTexture.flipY = false; areaTexture.needsUpdate = true
        searchTexture.image = smaaSearchImage()
        searchTexture.magFilter = NearestFilter; searchTexture.minFilter = NearestFilter; searchTexture.generateMipmaps = false; searchTexture.flipY = false; searchTexture.needsUpdate = true
        let res = { UniformValue(Vector2(1.0 / 1024, 1.0 / 512)) }
        materialEdges = ShaderMaterial(["defines": ["SMAA_THRESHOLD": "0.1"],
                                        "uniforms": ["tDiffuse": UniformValue(nil), "resolution": res()] as [String: UniformValue],
                                        "varyings": "float2 vUv;\nfloat4 vOffset[3];", "pars": SMAA_COMMON_PARS + SMAA_EDGES_PARS,
                                        "vertexShader": SMAA_EDGES_VERT, "fragmentShader": SMAA_EDGES_FRAG])
        materialWeights = ShaderMaterial(["defines": ["SMAA_MAX_SEARCH_STEPS": "8", "SMAA_AREATEX_MAX_DISTANCE": "16",
                                                      "SMAA_AREATEX_PIXEL_SIZE": "( 1.0 / float2( 160.0, 560.0 ) )", "SMAA_AREATEX_SUBTEX_SIZE": "( 1.0 / 7.0 )"],
                                          "uniforms": ["tDiffuse": UniformValue(edgesRT.texture), "tArea": UniformValue(areaTexture), "tSearch": UniformValue(searchTexture), "resolution": res()] as [String: UniformValue],
                                          "varyings": "float2 vUv;\nfloat4 vOffset[3];\nfloat2 vPixcoord;", "pars": SMAA_COMMON_PARS + SMAA_WEIGHTS_PARS,
                                          "vertexShader": SMAA_WEIGHTS_VERT, "fragmentShader": SMAA_WEIGHTS_FRAG])
        materialBlend = ShaderMaterial(["uniforms": ["tDiffuse": UniformValue(weightsRT.texture), "tColor": UniformValue(nil), "resolution": res()] as [String: UniformValue],
                                        "varyings": "float2 vUv;\nfloat4 vOffset[2];", "pars": SMAA_COMMON_PARS + SMAA_BLEND_PARS,
                                        "vertexShader": SMAA_BLEND_VERT, "fragmentShader": SMAA_BLEND_FRAG])
        super.init()
    }

    override func render(_ renderer: Renderer, _ writeBuffer: RenderTarget, _ readBuffer: RenderTarget, _ deltaTime: Double, _ maskActive: Bool) {
        // 1 패스
        materialEdges.uniforms["tDiffuse"]!.value = readBuffer.texture
        fsQuad.material = materialEdges
        renderer.setRenderTarget(edgesRT)
        if clear { renderer.clear() }
        fsQuad.render(renderer)
        // 2 패스
        fsQuad.material = materialWeights
        renderer.setRenderTarget(weightsRT)
        if clear { renderer.clear() }
        fsQuad.render(renderer)
        // 3 패스
        materialBlend.uniforms["tColor"]!.value = readBuffer.texture
        fsQuad.material = materialBlend
        if renderToScreen { renderer.setRenderTarget(nil); fsQuad.render(renderer) }
        else { renderer.setRenderTarget(writeBuffer); if clear { renderer.clear() }; fsQuad.render(renderer) }
    }

    override func setSize(_ width: Double, _ height: Double) {
        edgesRT.setSize(Int(width), Int(height)); weightsRT.setSize(Int(width), Int(height))
        materialEdges.uniforms["resolution"]!.vec2!.set(1 / width, 1 / height)
        materialWeights.uniforms["resolution"]!.vec2!.set(1 / width, 1 / height)
        materialBlend.uniforms["resolution"]!.vec2!.set(1 / width, 1 / height)
    }

    override func dispose() {
        edgesRT.dispose(); weightsRT.dispose(); areaTexture.dispose(); searchTexture.dispose()
        materialEdges.dispose(); materialWeights.dispose(); materialBlend.dispose(); fsQuad.dispose()
    }
}

