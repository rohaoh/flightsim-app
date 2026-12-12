// PMREM 대응: 등장방형 환경 텍스처 -> 거칠기별 미리 흐려 둔 큐브맵(밉맵)
import Foundation
#if canImport(Metal)
import Metal
#endif

let ENV_PREFILTER_MSL = """
#include <metal_stdlib>
using namespace metal;
struct EVOut { float4 pos [[position]]; float2 uv; };
vertex EVOut env_vs(uint vid [[vertex_id]]) {
    float2 p = float2((vid << 1) & 2, vid & 2);
    EVOut o; o.pos = float4(p * 2.0 - 1.0, 0.0, 1.0); o.uv = float2(p.x * 2.0 - 1.0, 1.0 - p.y * 2.0 - 0.0) ; o.uv = float2(p.x * 2.0 - 1.0, -(p.y * 2.0 - 1.0)); return o;
}
struct EParams { int face; float roughness; int samples; float srcW; float srcLods; };
constant float PI_ = 3.14159265358979;
float3 faceDir(int face, float2 uv) {
    float u = uv.x, v = uv.y; // v: 아래쪽이 +
    float3 d;
    if (face == 0) d = float3(1.0, -v, -u);
    else if (face == 1) d = float3(-1.0, -v, u);
    else if (face == 2) d = float3(u, 1.0, v);
    else if (face == 3) d = float3(u, -1.0, -v);
    else if (face == 4) d = float3(u, -v, 1.0);
    else d = float3(-u, -v, -1.0);
    return normalize(d);
}
float2 equirectUV(float3 dir) {
    float u = atan2(dir.z, dir.x) * (0.5 / PI_) + 0.5;
    float v = asin(clamp(dir.y, -1.0, 1.0)) * (1.0 / PI_) + 0.5;
    return float2(u, v);
}
float radicalInverse(uint bits) {
    bits = (bits << 16u) | (bits >> 16u);
    bits = ((bits & 0x55555555u) << 1u) | ((bits & 0xAAAAAAAAu) >> 1u);
    bits = ((bits & 0x33333333u) << 2u) | ((bits & 0xCCCCCCCCu) >> 2u);
    bits = ((bits & 0x0F0F0F0Fu) << 4u) | ((bits & 0xF0F0F0F0u) >> 4u);
    bits = ((bits & 0x00FF00FFu) << 8u) | ((bits & 0xFF00FF00u) >> 8u);
    return float(bits) * 2.3283064365386963e-10;
}
fragment float4 env_fs(EVOut in [[stage_in]], constant EParams& P [[buffer(0)]], texture2d<float> src [[texture(0)]], sampler smp [[sampler(0)]]) {
    float3 N = faceDir(P.face, in.uv);
    if (P.roughness <= 0.0) {
        float4 c = src.sample(smp, equirectUV(N), level(0));
        return float4(c.rgb, 1.0);
    }
    float3 up = abs(N.z) < 0.999 ? float3(0, 0, 1) : float3(1, 0, 0);
    float3 T = normalize(cross(up, N)), B = cross(N, T);
    float a = P.roughness * P.roughness;
    float3 sum = float3(0.0); float wsum = 0.0;
    for (int i = 0; i < P.samples; i++) {
        float2 xi = float2(float(i) / float(P.samples), radicalInverse(uint(i)));
        float phi = 2.0 * PI_ * xi.x;
        float cosT = sqrt((1.0 - xi.y) / (1.0 + (a * a - 1.0) * xi.y));
        float sinT = sqrt(max(0.0, 1.0 - cosT * cosT));
        float3 H = T * (sinT * cos(phi)) + B * (sinT * sin(phi)) + N * cosT;
        float3 L = normalize(2.0 * dot(N, H) * H - N);
        float NdL = dot(N, L);
        if (NdL > 0.0) {
            float NdH = clamp(dot(N, H), 0.0, 1.0);
            float d = (a * a - 1.0) * NdH * NdH + 1.0;
            float D = (a * a) / (PI_ * d * d);
            float pdf = D * 0.25 + 0.0001;
            float saTexel = 4.0 * PI_ / (6.0 * P.srcW * P.srcW);
            float saSample = 1.0 / (float(P.samples) * pdf + 0.0001);
            float lod = clamp(0.5 * log2(saSample / saTexel) + 1.0, 0.0, P.srcLods);
            sum += src.sample(smp, equirectUV(L), level(lod)).rgb * NdL;
            wsum += NdL;
        }
    }
    return float4(sum / max(wsum, 0.0001), 1.0);
}
"""

struct EnvParams { var face: Int32; var roughness: Float; var samples: Int32; var srcW: Float; var srcLods: Float }

extension MetalRenderer {
    /// scene.environment 가 PMREMGenerator 가 만든 텍스처이면 큐브맵으로 굽는다
    func updateEnvironment(_ scene: Scene?) {
        guard let env = scene?.environment else { envCube = nil; envSource = nil; return }
        guard let src = env.userData["equirect"] as? Texture else { return }
        if envSource === src && envSourceVersion == src.version && envCube != nil { return }
        envSource = src; envSourceVersion = src.version
        envCube = bakeEnvironment(src)
    }

    func bakeEnvironment(_ src: Texture) -> MTLTexture? {
        guard let st = gpuTexture(src, forSampling: true) else { return nil }
        let size = MetalRenderer.envSize
        let levels = MetalRenderer.envMaxLod + 1
        let d = MTLTextureDescriptor.textureCubeDescriptor(pixelFormat: .rgba16Float, size: size, mipmapped: true)
        d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
        guard let cube = device.makeTexture(descriptor: d) else { return nil }
        if envPrefilterPSO == nil {
            do {
                let lib = try device.makeLibrary(source: ENV_PREFILTER_MSL, options: nil)
                let pd = MTLRenderPipelineDescriptor()
                pd.vertexFunction = lib.makeFunction(name: "env_vs"); pd.fragmentFunction = lib.makeFunction(name: "env_fs")
                pd.colorAttachments[0]!.pixelFormat = .rgba16Float
                envPrefilterPSO = try device.makeRenderPipelineState(descriptor: pd)
            } catch { print("[env] 파이프라인 실패: " + String(describing: error)); return nil }
        }
        let sd = MTLSamplerDescriptor()
        sd.minFilter = .linear; sd.magFilter = .linear; sd.mipFilter = .linear
        sd.sAddressMode = .repeat; sd.tAddressMode = .clampToEdge
        let smp = device.makeSamplerState(descriptor: sd)
        guard let cb = queue.makeCommandBuffer() else { return nil }
        if st.mipmapLevelCount <= 1 && (st.width > 1) {
            // 흐린 샘플링을 위해 밉맵이 필요하다(원본 텍스처에 없으면 생략하고 0 단계만 쓴다)
        }
        let srcLods = Float(Swift.max(0, st.mipmapLevelCount - 1))
        for lv in 0..<levels {
            let rough = Float(lv) / Float(Swift.max(1, levels - 1))
            // PMREM 의 거칠기-밉 대응(roughnessToMip 의 역): mip = MAX_LOD * r * (2 - r)
            var r: Float = 0
            if lv > 0 { let t = Float(lv) / Float(MetalRenderer.envMaxLod); r = 1 - (1 - t).squareRoot() }
            _ = rough
            for face in 0..<6 {
                let pass = MTLRenderPassDescriptor()
                let ca = pass.colorAttachments[0]!
                ca.texture = cube; ca.level = lv; ca.slice = face; ca.loadAction = .dontCare; ca.storeAction = .store
                guard let e = cb.makeRenderCommandEncoder(descriptor: pass) else { continue }
                e.setRenderPipelineState(envPrefilterPSO!)
                var p = EnvParams(face: Int32(face), roughness: r, samples: Int32(lv == 0 ? 1 : (lv < 3 ? 64 : 96)), srcW: Float(st.width), srcLods: srcLods)
                e.setFragmentBytes(&p, length: MemoryLayout<EnvParams>.size, index: 0)
                e.setFragmentTexture(st, index: 0)
                e.setFragmentSamplerState(smp, index: 0)
                e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3, instanceCount: 1)
                e.endEncoding()
            }
        }
        cb.commit()
        return cube
    }
}
