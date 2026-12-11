// 게임 코드가 부르는 렌더러 생성 진입점 (three.js: new THREE.WebGLRenderer)
import Foundation
#if canImport(Metal)
import Metal
#endif

func makeMetalRenderer() -> Renderer {
    if let d = MTLCreateSystemDefaultDevice(), let r = MetalRenderer(device: d) { return r }
    return Renderer()
}
