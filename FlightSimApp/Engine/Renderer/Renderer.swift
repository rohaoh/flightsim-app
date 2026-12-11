// three.js WebGLRenderer 공개 인터페이스 대응. 실제 Metal 구현은 MetalRenderer.swift
import Foundation

let NoToneMapping = 0, LinearToneMapping = 1, ReinhardToneMapping = 2, CineonToneMapping = 3, ACESFilmicToneMapping = 4, CustomToneMapping = 5, AgXToneMapping = 6, NeutralToneMapping = 7
let BasicShadowMap = 0, PCFShadowMap = 1, PCFSoftShadowMap = 2, VSMShadowMap = 3

/// WebGLRenderer.info 대응
final class RendererInfo {
    struct Render { var calls = 0, triangles = 0, points = 0, lines = 0, frame = 0 }
    struct Memory { var geometries = 0, textures = 0 }
    var render = Render()
    var memory = Memory()
    var programs: [Int] = []   // 컴파일된 셰이더 프로그램 목록(개수만 의미 있음)
    var autoReset = true
    func reset() { render.calls = 0; render.triangles = 0; render.points = 0; render.lines = 0 }
}

final class ShadowMapSettings {
    var enabled = false
    var autoUpdate = true
    var needsUpdate = false
    var type = PCFSoftShadowMap
}

/// 렌더러 공통 인터페이스. 게임 코드(R)는 이 클래스를 통해 접근한다.
class Renderer {
    var domElementWidth = 1, domElementHeight = 1
    /// 캔버스 요소 (포인터/휠 이벤트가 여기로 들어온다)
    let domElement = El(tag: "canvas")
    var info = RendererInfo()
    var shadowMap = ShadowMapSettings()
    var toneMapping = NoToneMapping
    var toneMappingExposure = 1.0
    var outputColorSpace = SRGBColorSpace
    var outputEncoding: Int {
        get { return outputColorSpace == SRGBColorSpace ? sRGBEncoding : LinearEncoding }
        set { outputColorSpace = newValue == sRGBEncoding ? SRGBColorSpace : LinearSRGBColorSpace }
    }
    var physicallyCorrectLights = true
    var autoClear = true, autoClearColor = true, autoClearDepth = true, autoClearStencil = true
    var sortObjects = true
    var localClippingEnabled = false
    var clippingPlanes: [Plane] = []
    var pixelRatio = 1.0
    var clearColor = Color(0x000000)
    var clearAlpha = 1.0
    var renderTarget: RenderTarget?
    var capabilities = (maxTextureSize: 8192, maxAnisotropy: 16, isWebGL2: true)
    var xr = (enabled: false, dummy: 0)

    /// ext/99d-smooth 가 감싸는 R.setPixelRatio (원본의 R.setPixelRatio = function... 대응)
    var setPixelRatioHook: (Double) -> Void = { _ in }
    var setPixelRatioInit = false
    func setPixelRatio(_ r: Double) { if setPixelRatioInit { setPixelRatioHook(r) } else { setPixelRatioBase(r) } }
    func setPixelRatioBase(_ r: Double) { pixelRatio = r }
    func wrapSetPixelRatio(_ f: @escaping (@escaping (Double) -> Void) -> (Double) -> Void) {
        let cur: (Double) -> Void = setPixelRatioInit ? setPixelRatioHook : { [unowned self] v in self.setPixelRatioBase(v) }
        setPixelRatioHook = f(cur); setPixelRatioInit = true
    }
    /// ckRender 같은 (R.compileAsync 대응) — Metal 에서는 파이프라인을 동기로 만든 뒤 완료 콜백을 부른다
    func compileAsync(_ scene: Object3D, _ camera: Camera, _ done: @escaping () -> Void) { compile(scene, camera); done() }
    func getPixelRatio() -> Double { return pixelRatio }
    func setSize(_ w: Int, _ h: Int, _ updateStyle: Bool = true) { domElementWidth = w; domElementHeight = h }
    func getSize(_ target: Vector2) -> Vector2 { return target.set(Double(domElementWidth), Double(domElementHeight)) }
    func getDrawingBufferSize(_ target: Vector2) -> Vector2 { return target.set(Double(domElementWidth) * pixelRatio, Double(domElementHeight) * pixelRatio) }
    func setClearColor(_ c: Int, _ a: Double = 1) { clearColor.setHex(c); clearAlpha = a }
    func setClearColor(_ c: Color, _ a: Double = 1) { clearColor.copy(c); clearAlpha = a }
    func setRenderTarget(_ rt: RenderTarget?) { renderTarget = rt }
    func getRenderTarget() -> RenderTarget? { return renderTarget }
    func render(_ scene: Object3D, _ camera: Camera) { if let w = renderWrap { w(scene, camera) } else { renderBase(scene, camera) } }
    /// 실제 그리기 구현은 하위 클래스가 renderBase 를 재정의한다.
    func renderBase(_ scene: Object3D, _ camera: Camera) {}
    /// ext 모듈의 `R.render = function(){...}` 감싸기 (먼저 감싼 것이 안쪽). 이전 render 를 받아 새 render 를 돌려준다.
    var renderWrap: ((Object3D, Camera) -> Void)? = nil
    func wrapRender(_ f: (@escaping (Object3D, Camera) -> Void) -> (Object3D, Camera) -> Void) {
        let cur: (Object3D, Camera) -> Void = renderWrap ?? { [unowned self] s, c in self.renderBase(s, c) }
        renderWrap = f(cur)
    }
    func compile(_ scene: Object3D, _ camera: Camera) {}
    func clear(_ color: Bool = true, _ depth: Bool = true, _ stencil: Bool = true) {}
    func clearDepth() {}
    func readRenderTargetPixels(_ rt: RenderTarget, _ x: Int, _ y: Int, _ w: Int, _ h: Int) -> [UInt8] { return [] }
    func initTexture(_ t: Texture) {}
    func copyTextureToTexture(_ src: Texture, _ dst: Texture) {}
    func resetState() {}
    func dispose() {}
    func copyFramebufferToTexture(_ tex: Texture, _ origin: Vector2) {}   // r.copyFramebufferToTexture(tex, origin)
    func glError() -> Bool { return false }   // gl.getError() != 0 대응 (Metal 에는 없음)
    var canCopyFramebuffer = true   // typeof R.copyFramebufferToTexture=='function' 대응
    var onContextLost: (() -> Void)?
    var onContextRestored: (() -> Void)?
}

/// PMREMGenerator 대응: 등장방형 환경 텍스처 -> 환경광 소스
final class PMREMGenerator {
    let renderer: Renderer
    init(_ r: Renderer) { renderer = r }
    func fromEquirectangular(_ t: Texture) -> RenderTarget {
        let rt = RenderTarget(1, 1)
        rt.texture.userData["equirect"] = t
        return rt
    }
    func dispose() {}
}
