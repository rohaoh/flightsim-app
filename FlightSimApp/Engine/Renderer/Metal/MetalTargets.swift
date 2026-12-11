// 렌더 대상(화면 / RenderTarget) 의 GPU 객체와 균일 버퍼 아레나
import Foundation
#if canImport(Metal)
import Metal
#endif

/// 렌더 대상 하나의 GPU 쪽 상태
final class TargetGPU {
    var color: MTLTexture?          // 샘플링할 수 있는(해석된) 색 텍스처
    var msaa: MTLTexture?           // 다중 샘플 색 (samples > 1)
    var depth: MTLTexture?          // 깊이
    var width = 0, height = 0, samples = 1
    var colorFormat = MTLPixelFormat.rgba8Unorm
    var depthFormat = MTLPixelFormat.depth32Float
    var hasColorContent = false, hasDepthContent = false   // 이번 수명 동안 이미 그려졌는가 (아니면 첫 사용 때 지운다)
    var isScreen = false
    var pendingClearColor = false, pendingClearDepth = false
    var clearR = 0.0, clearG = 0.0, clearB = 0.0, clearA = 1.0
    var depthSampleable = false
    /// 이 대상에 쓰는 파이프라인 키 조각
    var formatKey: String { return "\(colorFormat.rawValue).\(color == nil && !isScreen ? 0 : 1).\(depth != nil ? depthFormat.rawValue : 0).\(samples)" }
}

/// 깊이 텍스처 객체(DepthTexture.gpuHandle)
final class DepthGPU { let tex: MTLTexture; init(_ t: MTLTexture) { tex = t } }

/// 균일 데이터 아레나: 한 프레임 동안 쓰는 큰 버퍼 조각들 (프레임 3개 분)
final class UniformArena {
    struct Page { let buffer: MTLBuffer; var used: Int }
    private var pages: [[Page]] = [[], [], []]
    private var slot = 0
    let device: MTLDevice
    static let pageSize = 8 << 20
    init(_ d: MTLDevice) { device = d }
    /// 새 프레임 시작: 해당 슬롯의 페이지를 비운다 (GPU 가 끝난 뒤에만 호출해야 한다)
    func begin(_ frame: Int) {
        slot = frame % 3
        for i in pages[slot].indices { pages[slot][i].used = 0 }
    }
    func alloc(_ size: Int) -> (buffer: MTLBuffer, offset: Int, ptr: UnsafeMutableRawPointer) {
        let n = alignUp(Swift.max(size, 16), 256)
        for i in pages[slot].indices where pages[slot][i].used + n <= pages[slot][i].buffer.length {
            let off = pages[slot][i].used
            pages[slot][i].used += n
            return (pages[slot][i].buffer, off, pages[slot][i].buffer.contents().advanced(by: off))
        }
        let len = Swift.max(UniformArena.pageSize, n)
        let b = device.makeBuffer(length: len, options: [.storageModeShared, .cpuCacheModeWriteCombined])!
        pages[slot].append(Page(buffer: b, used: n))
        return (b, 0, b.contents())
    }
}
