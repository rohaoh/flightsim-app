// 렌더러 내부 보조 패스: copyFramebufferToTexture 의 뒤집어 복사
import Foundation
#if canImport(Metal)
import Metal
#endif

let COPYFLIP_MSL = """
#include <metal_stdlib>
using namespace metal;
struct CVOut { float4 pos [[position]]; };
vertex CVOut cf_vs(uint vid [[vertex_id]]) {
    float2 p = float2((vid << 1) & 2, vid & 2);
    CVOut o; o.pos = float4(p * 2.0 - 1.0, 0.0, 1.0); return o;
}
struct CParams { int x; int y; int srcH; };
fragment float4 cf_fs(CVOut in [[stage_in]], constant CParams& P [[buffer(0)]], texture2d<float, access::read> src [[texture(0)]]) {
    int i = int(in.pos.x), j = int(in.pos.y);
    int sy = P.srcH - 1 - P.y - j;
    int sx = P.x + i;
    if (sx < 0 || sy < 0 || sx >= int(src.get_width()) || sy >= int(src.get_height())) return float4(0.0);
    return src.read(uint2(sx, sy));
}
"""
struct CopyParams { var x: Int32; var y: Int32; var srcH: Int32 }

extension MetalRenderer {
    /// 원본(위쪽이 0행) 의 (x, y)(왼쪽 아래 기준) 에서 w x h 를 WebGL 방향(0행이 아래)으로 dst 에 복사한다
    func copyFlipped(_ src: MTLTexture, _ dst: MTLTexture, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        let key = "\(dst.pixelFormat.rawValue)"
        var pso = copyFlipPSO[key]
        if pso == nil {
            do {
                let lib = try device.makeLibrary(source: COPYFLIP_MSL, options: nil)
                let pd = MTLRenderPipelineDescriptor()
                pd.vertexFunction = lib.makeFunction(name: "cf_vs"); pd.fragmentFunction = lib.makeFunction(name: "cf_fs")
                pd.colorAttachments[0]!.pixelFormat = dst.pixelFormat
                pso = try device.makeRenderPipelineState(descriptor: pd)
                copyFlipPSO[key] = pso
            } catch { print("[copy] 파이프라인 실패: " + String(describing: error)); return }
        }
        guard let cb = ensureCmd() else { return }
        let pass = MTLRenderPassDescriptor()
        let ca = pass.colorAttachments[0]!
        ca.texture = dst; ca.loadAction = .dontCare; ca.storeAction = .store
        guard let e = cb.makeRenderCommandEncoder(descriptor: pass) else { return }
        e.setRenderPipelineState(pso!)
        e.setViewport(MTLViewport(originX: 0, originY: 0, width: Double(dst.width), height: Double(dst.height), znear: 0, zfar: 1))
        var p = CopyParams(x: Int32(x), y: Int32(y), srcH: Int32(src.height))
        e.setFragmentBytes(&p, length: MemoryLayout<CopyParams>.size, index: 0)
        e.setFragmentTexture(src, index: 0)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3, instanceCount: 1)
        e.endEncoding()
    }
}
