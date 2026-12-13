// three.js WebGLRenderer 대응 Metal 구현: 프레임/인코더/렌더 대상 관리와 공개 API.
// 그리기 본체는 MetalDraw.swift, 자원은 MetalResources.swift, 그림자는 MetalShadow.swift.
import Foundation
import ImageIO
#if canImport(Metal)
import Metal
#endif

final class MetalRenderer: Renderer {
    static var envMaxLod = 8, envSize = 256, dumpFailedShaders = false
    let device: MTLDevice
    let queue: MTLCommandQueue
    /// 플랫폼(MTKView)이 현재 그릴 수 있는 화면 텍스처를 넘겨 준다
    var drawableProvider: (() -> (texture: MTLTexture, drawable: MTLDrawable)?)?
    /// 그리기 버퍼 크기가 바뀌어야 할 때 플랫폼에 알린다
    var drawableSizeChanged: ((Int, Int) -> Void)?

    // 프레임 / 인코더
    var cmd: MTLCommandBuffer?
    var enc: MTLRenderCommandEncoder?
    var encTarget: TargetGPU?
    var encDraws = 0
    let screen = TargetGPU()
    var curTarget: TargetGPU
    var frameIndex = 0
    var dumpCount = 0 // TEMP-DUMP
    var frameActive = false
    let inflight = DispatchSemaphore(value: 3)
    var drawable: MTLDrawable?
    let arena: UniformArena
    var pendingMips: [MTLTexture] = []
    var screenSamples = 4

    // 캐시
    var nextProgramId = 0
    var libraryCache: [String: MTLLibrary] = [:]
    var programCache: [String: MetalProgram] = [:]
    var failedPrograms = Set<String>()   // 컴파일/조립에 실패한 프로그램 키: 매 프레임 다시 컴파일하지 않는다 (메인 스레드가 컴파일러 서비스를 기다리느라 멈춘다)
    var samplerCache: [Int: MTLSamplerState] = [:]
    var depthStateCache: [Int: MTLDepthStencilState] = [:]
    var geoGPU: [ObjectIdentifier: GeometryGPU] = [:]
    var whiteTex: MTLTexture?, whiteCube: MTLTexture?, whiteDepth: MTLTexture?, dfgTex: MTLTexture?
    var nextGeoId = 0
    var copyFlipPSO: [String: MTLRenderPipelineState] = [:]
    var envPrefilterPSO: MTLRenderPipelineState?
    let shadowDepthCache = ShadowDepthCache()
    var nextMaterialId = 0

    // 상태
    var glClear = (r: 0.0, g: 0.0, b: 0.0, a: 1.0)
    var curViewport: (x: Double, y: Double, w: Double, h: Double)?
    var renderDepth = 0
    var stamp = 0           // 패스마다 증가: UMat 캐시 무효화
    var ctx = DrawContext()
    var envCube: MTLTexture?, envSource: Texture?, envSourceVersion = -1
    var compileOnly = false
    // 인코더에 이미 묶은 상태 (인코더가 새로 만들어지면 초기화)
    var bPipeline: AnyObject?, bDepth: AnyObject?, bCull = -1, bFlip = false, bBias = (f: 0.0, u: 0.0), bFill = false
    var lastSceneBuf: (prog: Int, stamp: Int, buf: MTLBuffer, off: Int)?

    init?(device d: MTLDevice) {
        guard let q = d.makeCommandQueue() else { return nil }
        device = d; queue = q; arena = UniformArena(d)
        curTarget = screen
        super.init()
        screen.isScreen = true
        screen.colorFormat = .bgra8Unorm
        if !d.supportsTextureSampleCount(4) { screenSamples = 1 }
        outputColorSpace = SRGBColorSpace
        setupDefaults()
    }

    // MARK: 프레임

    func beginFrame() {
        if frameActive { return }
        inflight.wait()
        frameActive = true
        frameIndex += 1
        arena.begin(frameIndex)
        screen.hasColorContent = false; screen.hasDepthContent = false
        screen.color = nil; drawable = nil
        stamp += 1
        info.render.frame += 0
    }

    /// 프레임 끝: 열린 패스를 닫고 화면에 표시한다
    func endFrame() {
        if !frameActive { return }
        endEncoder()
        flushMips()
        let cb = cmd ?? queue.makeCommandBuffer()
        if let cb = cb {
            // TEMP-DUMP: FS_DUMP 환경변수가 있으면 최종 화면을 PNG 로 저장해 직접 확인한다
            if ProcessInfo.processInfo.environment["FS_DUMP"] != nil, frameIndex >= 150, dumpCount < 8, let tex = screen.color, tex.pixelFormat == .bgra8Unorm,
               let be = cb.makeBlitCommandEncoder(), let buf = device.makeBuffer(length: tex.width * tex.height * 4, options: .storageModeShared) {
                let w = tex.width, h = tex.height, n = dumpCount; dumpCount += 1
                be.copy(from: tex, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0), sourceSize: MTLSize(width: w, height: h, depth: 1), to: buf, destinationOffset: 0, destinationBytesPerRow: w * 4, destinationBytesPerImage: w * h * 4)
                be.endEncoding()
                cb.addCompletedHandler { _ in
                    let data = Data(bytes: buf.contents(), count: w * h * 4)
                    let out = NSMutableData()
                    if let prov = CGDataProvider(data: data as CFData), let img = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: prov, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
                       let dest = CGImageDestinationCreateWithData(out, "public.png" as CFString, 1, nil) {
                        CGImageDestinationAddImage(dest, img, nil)
                        if CGImageDestinationFinalize(dest) { FileHandle.standardError.write(("DUMP" + String(n) + " " + (out as Data).base64EncodedString() + "\n").data(using: .utf8)!) }
                    }
                }
            }
            // TEMP-LUM: FS_LUM 이 있으면 프레임마다 최종 화면의 평균 밝기를 로그로 남긴다
            if ProcessInfo.processInfo.environment["FS_LUM"] != nil, frameIndex >= 100, frameIndex < 700, let tex = screen.color, tex.pixelFormat == .bgra8Unorm,
               let be = cb.makeBlitCommandEncoder(), let buf = device.makeBuffer(length: tex.width * tex.height * 4, options: .storageModeShared) {
                let w = tex.width, h = tex.height, fi = frameIndex, calls = info.render.calls
                be.copy(from: tex, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0), sourceSize: MTLSize(width: w, height: h, depth: 1), to: buf, destinationOffset: 0, destinationBytesPerRow: w * 4, destinationBytesPerImage: w * h * 4)
                be.endEncoding()
                cb.addCompletedHandler { _ in
                    let p = buf.contents().assumingMemoryBound(to: UInt8.self); var sum = 0.0, n = 0.0
                    var y = 0; while y < h { var x = 0; while x < w { let o = (y * w + x) * 4; sum += 0.114 * Double(p[o]) + 0.587 * Double(p[o + 1]) + 0.299 * Double(p[o + 2]); n += 1; x += 41 }; y += 37 }
                    FileHandle.standardError.write(("LUM f=" + String(fi) + " mean=" + String(Int(sum / n)) + " calls=" + String(calls) + "\n").data(using: .utf8)!)
                }
            }
            if let d = drawable { cb.present(d) }
            let sem = inflight
            cb.addCompletedHandler { _ in sem.signal() }
            cb.commit()
        } else { inflight.signal() }
        cmd = nil; drawable = nil; frameActive = false
    }

    func ensureCmd() -> MTLCommandBuffer? {
        if !frameActive { beginFrame() }
        if cmd == nil { cmd = queue.makeCommandBuffer() }
        return cmd
    }

    /// 지금까지의 작업을 GPU 로 보낸다 (읽기 등 동기가 필요할 때)
    func commitMain() {
        endEncoder()
        flushMips()
        cmd?.commit(); cmd = nil
    }

    func flushMips() {
        if pendingMips.isEmpty { return }
        if let cb = queue.makeCommandBuffer(), let b = cb.makeBlitCommandEncoder() {
            for t in pendingMips { b.generateMipmaps(for: t) }
            b.endEncoding(); cb.commit()
        }
        pendingMips.removeAll()
    }

    // MARK: 인코더

    func endEncoder() {
        if let e = enc { e.endEncoding() }
        enc = nil; encTarget = nil; encDraws = 0
        bPipeline = nil; bDepth = nil; bCull = -1; bFlip = false; bBias = (0, 0); bFill = false
        lastSceneBuf = nil
    }

    /// 화면 대상 준비 (그릴 때마다 현재 화면 텍스처를 얻는다)
    func prepareScreen() -> Bool {
        if screen.color != nil { return true }
        guard let p = drawableProvider?() else { return false }
        drawable = p.drawable
        let t = p.texture
        screen.color = t
        if screen.width != t.width || screen.height != t.height || screen.depth == nil {
            screen.width = t.width; screen.height = t.height
            screen.samples = screenSamples
            screen.colorFormat = t.pixelFormat
            screen.depth = makeTexture2D(t.width, t.height, .depth32Float, samples: screenSamples, renderTarget: true, sampled: false)
            screen.depthFormat = .depth32Float
            screen.msaa = screenSamples > 1 ? makeTexture2D(t.width, t.height, t.pixelFormat, samples: screenSamples, renderTarget: true, sampled: false) : nil
        }
        return true
    }

    @discardableResult
    func ensureEncoder() -> MTLRenderCommandEncoder? {
        let tg = curTarget
        if let e = enc, encTarget === tg { return e }
        endEncoder()
        if tg.isScreen { if !prepareScreen() { return nil } }
        guard let cb = ensureCmd() else { return nil }
        let d = MTLRenderPassDescriptor()
        if let c = tg.color {
            let ca = d.colorAttachments[0]!
            if let m = tg.msaa { ca.texture = m; ca.resolveTexture = c; ca.storeAction = .storeAndMultisampleResolve }
            else { ca.texture = c; ca.storeAction = .store }
            if tg.pendingClearColor { ca.loadAction = .clear; ca.clearColor = MTLClearColor(red: tg.clearR, green: tg.clearG, blue: tg.clearB, alpha: tg.clearA); tg.pendingClearColor = false }
            else if tg.hasColorContent { ca.loadAction = .load }
            else { ca.loadAction = .clear; ca.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0) }
            tg.hasColorContent = true
        }
        if let dp = tg.depth {
            let da = d.depthAttachment!
            da.texture = dp; da.storeAction = .store
            if tg.pendingClearDepth { da.loadAction = .clear; da.clearDepth = 1; tg.pendingClearDepth = false }
            else if tg.hasDepthContent { da.loadAction = .load } else { da.loadAction = .clear; da.clearDepth = 1 }
            tg.hasDepthContent = true
        } else { tg.pendingClearDepth = false }
        guard let e = cb.makeRenderCommandEncoder(descriptor: d) else { return nil }
        enc = e; encTarget = tg; encDraws = 0
        // 뷰포트: three 의 viewport 는 왼쪽 아래 기준이므로 위쪽 기준으로 바꾼다
        let W = Double(tg.width), H = Double(tg.height)
        if let v = curViewport { e.setViewport(MTLViewport(originX: v.x, originY: H - v.y - v.h, width: v.w, height: v.h, znear: 0, zfar: 1)) }
        else { e.setViewport(MTLViewport(originX: 0, originY: 0, width: W, height: H, znear: 0, zfar: 1)) }
        e.setFrontFacing(.counterClockwise)
        return e
    }

    // MARK: Renderer 공개 API

    override func setSize(_ w: Int, _ h: Int, _ updateStyle: Bool = true) {
        super.setSize(w, h, updateStyle)
        notifyDrawableSize()
    }
    override func setPixelRatioBase(_ r: Double) { super.setPixelRatioBase(r); notifyDrawableSize() }
    func notifyDrawableSize() {
        drawableSizeChanged?(Swift.max(1, Int((Double(domElementWidth) * pixelRatio).rounded())), Swift.max(1, Int((Double(domElementHeight) * pixelRatio).rounded())))
    }

    override func setClearColor(_ c: Int, _ a: Double = 1) { super.setClearColor(c, a); glClear = (clearColor.r, clearColor.g, clearColor.b, a) }
    override func setClearColor(_ c: Color, _ a: Double = 1) { super.setClearColor(c, a); glClear = (clearColor.r, clearColor.g, clearColor.b, a) }

    override func setRenderTarget(_ rt: RenderTarget?) {
        let nt = rt == nil ? screen : target(for: rt!)
        if nt !== curTarget {
            let prev = curTarget
            if prev.pendingClearColor || prev.pendingClearDepth { ensureEncoder(); endEncoder() }
        }
        renderTarget = rt
        curTarget = nt
    }

    override func clear(_ color: Bool = true, _ depth: Bool = true, _ stencil: Bool = true) {
        let tg = curTarget
        if color { tg.pendingClearColor = true; tg.clearR = glClear.r; tg.clearG = glClear.g; tg.clearB = glClear.b; tg.clearA = glClear.a }
        if depth { tg.pendingClearDepth = true }
        if enc != nil && encTarget === tg { endEncoder() }
    }
    override func clearDepth() { clear(false, true, false) }

    override func renderBase(_ scene: Object3D, _ camera: Camera) { doRender(scene, camera) }
    override func compile(_ scene: Object3D, _ camera: Camera) { doCompile(scene, camera) }
    override func resetState() { endEncoder() }
    override func dispose() { endEncoder(); cmd = nil }

    /// TEMP-HDR: rgba16Float 렌더 타깃의 원시 HDR 통계 (평균, 최댓값, 1/10/100/1000 초과 픽셀 수, NaN/Inf 수)
    func debugHDRStats(_ rt: RenderTarget) -> String {
        let tg = target(for: rt)
        guard let tex = tg.color, tex.pixelFormat == .rgba16Float else { return "n/a" }
        commitMain()
        let w = tex.width, h = tex.height
        guard let buf = device.makeBuffer(length: w * h * 8, options: .storageModeShared), let cb = queue.makeCommandBuffer(), let b = cb.makeBlitCommandEncoder() else { return "err" }
        b.copy(from: tex, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0), sourceSize: MTLSize(width: w, height: h, depth: 1), to: buf, destinationOffset: 0, destinationBytesPerRow: w * 8, destinationBytesPerImage: w * h * 8)
        b.endEncoding(); cb.commit(); cb.waitUntilCompleted()
        let p = buf.contents().assumingMemoryBound(to: UInt16.self)
        var sum = 0.0, mx = 0.0, n1 = 0, n10 = 0, n100 = 0, n1000 = 0, bad = 0, n = 0
        var y = 0
        while y < h { var x = 0
            while x < w {
                let o = (y * w + x) * 4
                for k in 0..<3 {
                    let v = Double(Float(Float16(bitPattern: p[o + k])))
                    if v.isNaN || v.isInfinite { bad += 1; continue }
                    sum += v; if v > mx { mx = v }
                    if v > 1 { n1 += 1 }; if v > 10 { n10 += 1 }; if v > 100 { n100 += 1 }; if v > 1000 { n1000 += 1 }
                }
                n += 3; x += 7 }
            y += 7 }
        return String(format: "mean=%.2f max=%.0f >1:%d >10:%d >100:%d >1000:%d nan/inf:%d (of %d)", sum / Double(Swift.max(1, n)), mx, n1, n10, n100, n1000, bad, n)
    }

    /// R.readRenderTargetPixels: WebGL 규약(아래 줄부터)으로 돌려 준다
    override func readRenderTargetPixels(_ rt: RenderTarget, _ x: Int, _ y: Int, _ w: Int, _ h: Int) -> [UInt8] {
        let tg = target(for: rt)
        guard let tex = tg.color, w > 0, h > 0 else { return [] }
        commitMain()
        let bpp = bytesPerPixel(tex.pixelFormat)
        let my = Swift.max(0, tex.height - (y + h))
        guard let buf = device.makeBuffer(length: w * h * bpp, options: .storageModeShared), let cb = queue.makeCommandBuffer(), let b = cb.makeBlitCommandEncoder() else { return [] }
        b.copy(from: tex, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: x, y: my, z: 0), sourceSize: MTLSize(width: w, height: h, depth: 1), to: buf, destinationOffset: 0, destinationBytesPerRow: w * bpp, destinationBytesPerImage: w * h * bpp)
        b.endEncoding(); cb.commit(); cb.waitUntilCompleted()
        let raw = buf.contents()
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for row in 0..<h {
            let src = raw.advanced(by: (h - 1 - row) * w * bpp)   // 아래 줄이 먼저 오도록 뒤집는다
            for col in 0..<w { convertPixel(src.advanced(by: col * bpp), tex.pixelFormat, &out, (row * w + col) * 4) }
        }
        return out
    }

    func bytesPerPixel(_ f: MTLPixelFormat) -> Int {
        switch f { case .rgba16Float: return 8; case .rgba32Float: return 16; case .r8Unorm: return 1; case .rg8Unorm, .r16Float: return 2; case .rg16Float, .r32Float: return 4; default: return 4 }
    }
    func convertPixel(_ p: UnsafeRawPointer, _ f: MTLPixelFormat, _ out: inout [UInt8], _ o: Int) {
        func c8(_ v: Float) -> UInt8 { return UInt8(Swift.max(0, Swift.min(255, (v * 255).rounded()))) }
        switch f {
        case .bgra8Unorm, .bgra8Unorm_srgb:
            let q = p.assumingMemoryBound(to: UInt8.self); out[o] = q[2]; out[o + 1] = q[1]; out[o + 2] = q[0]; out[o + 3] = q[3]
        case .rgba16Float:
            let q = p.assumingMemoryBound(to: UInt16.self)
            for k in 0..<4 { out[o + k] = c8(Float(Float16(bitPattern: q[k]))) }
        case .rgba32Float:
            let q = p.assumingMemoryBound(to: Float.self); for k in 0..<4 { out[o + k] = c8(q[k]) }
        default:
            let q = p.assumingMemoryBound(to: UInt8.self); out[o] = q[0]; out[o + 1] = bytesPerPixel(f) > 1 ? q[1] : 0; out[o + 2] = bytesPerPixel(f) > 2 ? q[2] : 0; out[o + 3] = bytesPerPixel(f) > 3 ? q[3] : 255
        }
    }

    override func initTexture(_ t: Texture) { _ = gpuTexture(t, forSampling: true) }

    /// R.copyFramebufferToTexture(tex, origin): 현재 대상의 (origin) 에서 텍스처 크기만큼을 WebGL 방향으로 복사한다
    override func copyFramebufferToTexture(_ tex: Texture, _ origin: Vector2) {
        let tg = curTarget
        guard let src = tg.color ?? (tg.isScreen && prepareScreen() ? screen.color : nil) else { return }
        endEncoder()
        guard let dst = gpuTexture(tex, forSampling: false, asRenderTarget: true) else { return }
        copyFlipped(src, dst, Int(origin.x), Int(origin.y), dst.width, dst.height)
    }
}
