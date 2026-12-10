// three.js examples/jsm/postprocessing 대응: EffectComposer + RenderPass/UnrealBloomPass/OutputPass/FXAAPass/SMAAPass
// 여기서는 구성(설정값)만 갖는다. 실제 Metal 패스 실행은 렌더러가 `EffectComposer.impl` 에 구현을 꽂아 수행한다.
import Foundation

class Pass { var enabled = true }
final class RenderPass: Pass { var scene: Object3D, camera: Camera; init(_ s: Object3D, _ c: Camera) { scene = s; camera = c } }
final class UnrealBloomPass: Pass {
    var resolution: Vector2, strength: Double, radius: Double, threshold: Double
    /// ext/95-post lite(): 빛 번짐을 절반 해상도에서 계산(setSize 가 w/2,h/2 로 감)
    var halfRes = false
    var kernelSizes = [3, 5, 7, 9, 11]
    init(_ res: Vector2, _ strength: Double, _ radius: Double, _ threshold: Double) { resolution = res; self.strength = strength; self.radius = radius; self.threshold = threshold }
    func setSize(_ w: Double, _ h: Double) { resolution.set(halfRes ? Swift.max(2, jsRound(w / 2)) : w, halfRes ? Swift.max(2, jsRound(h / 2)) : h) }
}
final class OutputPass: Pass {}
final class FXAAPass: Pass {}
final class SMAAPass: Pass {}
final class EffectComposer {
    let renderer: Renderer
    var target: RenderTarget
    var passes: [Pass] = []
    var width = 0.0, height = 0.0, pixelRatio = 1.0
    static var impl: ((EffectComposer) -> Void)? = nil
    static var disposeImpl: ((EffectComposer) -> Void)? = nil
    init(_ r: Renderer, _ rt: RenderTarget) { renderer = r; target = rt; width = Double(rt.width); height = Double(rt.height) }
    func addPass(_ p: Pass) { passes.append(p) }
    func setPixelRatio(_ r: Double) { pixelRatio = r }
    func setSize(_ w: Double, _ h: Double) {
        width = w; height = h
        target.setSize(Int(w * pixelRatio), Int(h * pixelRatio))
        for p in passes { if let b = p as? UnrealBloomPass { b.setSize(w, h) } }
    }
    func render() { EffectComposer.impl?(self) }
    func dispose() { EffectComposer.disposeImpl?(self) }
}
