// Metal API 선언(Apple 플랫폼이 아닌 곳에서 타입 검사만 하기 위한 껍데기). Apple 플랫폼에서는 이 파일 전체가 빠지고 실제 Metal 이 쓰인다.
import Foundation
#if canImport(Metal)
import Metal
#else

enum MTLPixelFormat: UInt { case invalid = 0, r8Unorm, rg8Unorm, rgba8Unorm, rgba8Unorm_srgb, bgra8Unorm, bgra8Unorm_srgb, r16Float, rg16Float, rgba16Float, r32Float, rg32Float, rgba32Float, depth32Float, depth32Float_stencil8 }
enum MTLLoadAction: UInt { case dontCare = 0, load, clear }
enum MTLStoreAction: UInt { case dontCare = 0, store, multisampleResolve, storeAndMultisampleResolve }
enum MTLPrimitiveType: UInt { case point = 0, line, lineStrip, triangle, triangleStrip }
enum MTLIndexType: UInt { case uint16 = 0, uint32 }
enum MTLCullMode: UInt { case none = 0, front, back }
enum MTLWinding: UInt { case clockwise = 0, counterClockwise }
enum MTLTriangleFillMode: UInt { case fill = 0, lines }
enum MTLCompareFunction: UInt { case never = 0, less, equal, lessEqual, greater, notEqual, greaterEqual, always }
enum MTLBlendFactor: UInt { case zero = 0, one, sourceColor, oneMinusSourceColor, sourceAlpha, oneMinusSourceAlpha, destinationColor, oneMinusDestinationColor, destinationAlpha, oneMinusDestinationAlpha, sourceAlphaSaturated }
enum MTLBlendOperation: UInt { case add = 0, subtract, reverseSubtract, min, max }
enum MTLVertexFormat: UInt { case invalid = 0, float, float2, float3, float4, uchar4Normalized }
enum MTLVertexStepFunction: UInt { case constant = 0, perVertex, perInstance }
enum MTLTextureType: UInt { case type2D = 2, typeCube = 5, type2DMultisample = 4 }
enum MTLStorageMode: UInt { case shared = 0, managed, `private`, memoryless }
enum MTLSamplerMinMagFilter: UInt { case nearest = 0, linear }
enum MTLSamplerMipFilter: UInt { case notMipmapped = 0, nearest, linear }
enum MTLSamplerAddressMode: UInt { case clampToEdge = 0, mirrorRepeat, `repeat`, clampToZero }
struct MTLTextureUsage: OptionSet { let rawValue: UInt; static let shaderRead = MTLTextureUsage(rawValue: 1); static let shaderWrite = MTLTextureUsage(rawValue: 2); static let renderTarget = MTLTextureUsage(rawValue: 4); static let pixelFormatView = MTLTextureUsage(rawValue: 16) }
struct MTLResourceOptions: OptionSet { let rawValue: UInt; static let storageModeShared = MTLResourceOptions(rawValue: 0); static let storageModeManaged = MTLResourceOptions(rawValue: 16); static let storageModePrivate = MTLResourceOptions(rawValue: 32); static let cpuCacheModeWriteCombined = MTLResourceOptions(rawValue: 1) }
struct MTLColorWriteMask: OptionSet { let rawValue: UInt; static let red = MTLColorWriteMask(rawValue: 8); static let green = MTLColorWriteMask(rawValue: 4); static let blue = MTLColorWriteMask(rawValue: 2); static let alpha = MTLColorWriteMask(rawValue: 1); static let all = MTLColorWriteMask(rawValue: 15) }

struct MTLOrigin { var x: Int, y: Int, z: Int; init(x: Int, y: Int, z: Int) { self.x = x; self.y = y; self.z = z } }
struct MTLSize { var width: Int, height: Int, depth: Int; init(width: Int, height: Int, depth: Int) { self.width = width; self.height = height; self.depth = depth } }
struct MTLRegion { var origin: MTLOrigin, size: MTLSize
    init(origin: MTLOrigin, size: MTLSize) { self.origin = origin; self.size = size }
    static func Region2D(x: Int, y: Int, width: Int, height: Int) -> MTLRegion { return MTLRegion(origin: MTLOrigin(x: x, y: y, z: 0), size: MTLSize(width: width, height: height, depth: 1)) }
}
func MTLRegionMake2D(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> MTLRegion { return MTLRegion(origin: MTLOrigin(x: x, y: y, z: 0), size: MTLSize(width: w, height: h, depth: 1)) }
func MTLOriginMake(_ x: Int, _ y: Int, _ z: Int) -> MTLOrigin { return MTLOrigin(x: x, y: y, z: z) }
func MTLSizeMake(_ w: Int, _ h: Int, _ d: Int) -> MTLSize { return MTLSize(width: w, height: h, depth: d) }
struct MTLClearColor { var red: Double, green: Double, blue: Double, alpha: Double; init(red: Double, green: Double, blue: Double, alpha: Double) { self.red = red; self.green = green; self.blue = blue; self.alpha = alpha } }
func MTLClearColorMake(_ r: Double, _ g: Double, _ b: Double, _ a: Double) -> MTLClearColor { return MTLClearColor(red: r, green: g, blue: b, alpha: a) }
struct MTLViewport { var originX: Double, originY: Double, width: Double, height: Double, znear: Double, zfar: Double
    init(originX: Double, originY: Double, width: Double, height: Double, znear: Double, zfar: Double) { self.originX = originX; self.originY = originY; self.width = width; self.height = height; self.znear = znear; self.zfar = zfar } }
struct MTLScissorRect { var x: Int, y: Int, width: Int, height: Int; init(x: Int, y: Int, width: Int, height: Int) { self.x = x; self.y = y; self.width = width; self.height = height } }

protocol MTLResource: AnyObject {}
protocol MTLBuffer: MTLResource { var length: Int { get }; func contents() -> UnsafeMutableRawPointer }
protocol MTLTexture: MTLResource {
    var width: Int { get }; var height: Int { get }; var pixelFormat: MTLPixelFormat { get }; var sampleCount: Int { get }; var mipmapLevelCount: Int { get }; var textureType: MTLTextureType { get }
    func replace(region: MTLRegion, mipmapLevel: Int, slice: Int, withBytes: UnsafeRawPointer, bytesPerRow: Int, bytesPerImage: Int)
    func replace(region: MTLRegion, mipmapLevel: Int, withBytes: UnsafeRawPointer, bytesPerRow: Int)
    func getBytes(_ pixelBytes: UnsafeMutableRawPointer, bytesPerRow: Int, from region: MTLRegion, mipmapLevel: Int)
}
protocol MTLSamplerState: AnyObject {}
protocol MTLDepthStencilState: AnyObject {}
protocol MTLRenderPipelineState: AnyObject {}
protocol MTLFunction: AnyObject {}
protocol MTLLibrary: AnyObject { func makeFunction(name: String) -> MTLFunction? }
protocol MTLRenderCommandEncoder: AnyObject {
    func setRenderPipelineState(_ s: MTLRenderPipelineState)
    func setDepthStencilState(_ s: MTLDepthStencilState?)
    func setVertexBuffer(_ b: MTLBuffer?, offset: Int, index: Int)
    func setFragmentBuffer(_ b: MTLBuffer?, offset: Int, index: Int)
    func setVertexBytes(_ p: UnsafeRawPointer, length: Int, index: Int)
    func setFragmentBytes(_ p: UnsafeRawPointer, length: Int, index: Int)
    func setVertexTexture(_ t: MTLTexture?, index: Int)
    func setFragmentTexture(_ t: MTLTexture?, index: Int)
    func setVertexSamplerState(_ s: MTLSamplerState?, index: Int)
    func setFragmentSamplerState(_ s: MTLSamplerState?, index: Int)
    func setViewport(_ v: MTLViewport)
    func setScissorRect(_ r: MTLScissorRect)
    func setCullMode(_ m: MTLCullMode)
    func setFrontFacing(_ w: MTLWinding)
    func setTriangleFillMode(_ m: MTLTriangleFillMode)
    func setDepthBias(_ bias: Float, slopeScale: Float, clamp: Float)
    func setBlendColor(red: Float, green: Float, blue: Float, alpha: Float)
    func drawPrimitives(type: MTLPrimitiveType, vertexStart: Int, vertexCount: Int, instanceCount: Int)
    func drawIndexedPrimitives(type: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: MTLBuffer, indexBufferOffset: Int, instanceCount: Int)
    func endEncoding()
}
protocol MTLBlitCommandEncoder: AnyObject {
    func copy(from: MTLTexture, sourceSlice: Int, sourceLevel: Int, sourceOrigin: MTLOrigin, sourceSize: MTLSize, to: MTLTexture, destinationSlice: Int, destinationLevel: Int, destinationOrigin: MTLOrigin)
    func copy(from: MTLTexture, sourceSlice: Int, sourceLevel: Int, sourceOrigin: MTLOrigin, sourceSize: MTLSize, to: MTLBuffer, destinationOffset: Int, destinationBytesPerRow: Int, destinationBytesPerImage: Int)
    func generateMipmaps(for t: MTLTexture)
    func endEncoding()
}
protocol MTLCommandBuffer: AnyObject {
    func makeRenderCommandEncoder(descriptor: MTLRenderPassDescriptor) -> MTLRenderCommandEncoder?
    func makeBlitCommandEncoder() -> MTLBlitCommandEncoder?
    func present(_ d: MTLDrawable)
    func addCompletedHandler(_ h: @escaping (MTLCommandBuffer) -> Void)
    func commit()
    func waitUntilCompleted()
}
protocol MTLCommandQueue: AnyObject { func makeCommandBuffer() -> MTLCommandBuffer? }
protocol MTLDrawable: AnyObject {}
protocol MTLDevice: AnyObject {
    var name: String { get }
    func makeCommandQueue() -> MTLCommandQueue?
    func makeLibrary(source: String, options: MTLCompileOptions?) throws -> MTLLibrary
    func makeBuffer(length: Int, options: MTLResourceOptions) -> MTLBuffer?
    func makeBuffer(bytes: UnsafeRawPointer, length: Int, options: MTLResourceOptions) -> MTLBuffer?
    func makeTexture(descriptor: MTLTextureDescriptor) -> MTLTexture?
    func makeSamplerState(descriptor: MTLSamplerDescriptor) -> MTLSamplerState?
    func makeDepthStencilState(descriptor: MTLDepthStencilDescriptor) -> MTLDepthStencilState?
    func makeRenderPipelineState(descriptor: MTLRenderPipelineDescriptor) throws -> MTLRenderPipelineState
    func supportsTextureSampleCount(_ n: Int) -> Bool
}
func MTLCreateSystemDefaultDevice() -> MTLDevice? { return nil }

final class MTLCompileOptions { var fastMathEnabled = true; init() {} }
final class MTLTextureDescriptor {
    var textureType = MTLTextureType.type2D, pixelFormat = MTLPixelFormat.rgba8Unorm, width = 1, height = 1, mipmapLevelCount = 1, sampleCount = 1
    var usage: MTLTextureUsage = [.shaderRead], storageMode = MTLStorageMode.shared
    init() {}
    static func texture2DDescriptor(pixelFormat: MTLPixelFormat, width: Int, height: Int, mipmapped: Bool) -> MTLTextureDescriptor {
        let d = MTLTextureDescriptor(); d.pixelFormat = pixelFormat; d.width = width; d.height = height
        if mipmapped { var n = 1, m = max(width, height); while m > 1 { m /= 2; n += 1 }; d.mipmapLevelCount = n }
        return d
    }
    static func textureCubeDescriptor(pixelFormat: MTLPixelFormat, size: Int, mipmapped: Bool) -> MTLTextureDescriptor {
        let d = texture2DDescriptor(pixelFormat: pixelFormat, width: size, height: size, mipmapped: mipmapped); d.textureType = .typeCube; return d
    }
}
final class MTLSamplerDescriptor {
    var minFilter = MTLSamplerMinMagFilter.nearest, magFilter = MTLSamplerMinMagFilter.nearest, mipFilter = MTLSamplerMipFilter.notMipmapped
    var sAddressMode = MTLSamplerAddressMode.clampToEdge, tAddressMode = MTLSamplerAddressMode.clampToEdge
    var maxAnisotropy = 1, compareFunction = MTLCompareFunction.never, lodMinClamp: Float = 0, lodMaxClamp: Float = Float.greatestFiniteMagnitude
    var supportArgumentBuffers = false
    init() {}
}
final class MTLDepthStencilDescriptor { var depthCompareFunction = MTLCompareFunction.always; var isDepthWriteEnabled = false; init() {} }
final class MTLVertexAttributeDescriptor { var format = MTLVertexFormat.invalid, offset = 0, bufferIndex = 0; init() {} }
final class MTLVertexBufferLayoutDescriptor { var stride = 0, stepRate = 1, stepFunction = MTLVertexStepFunction.perVertex; init() {} }
final class MTLVertexAttributeDescriptorArray { var items: [Int: MTLVertexAttributeDescriptor] = [:]
    subscript(i: Int) -> MTLVertexAttributeDescriptor! { get { if items[i] == nil { items[i] = MTLVertexAttributeDescriptor() }; return items[i] } set { items[i] = newValue } } }
final class MTLVertexBufferLayoutDescriptorArray { var items: [Int: MTLVertexBufferLayoutDescriptor] = [:]
    subscript(i: Int) -> MTLVertexBufferLayoutDescriptor! { get { if items[i] == nil { items[i] = MTLVertexBufferLayoutDescriptor() }; return items[i] } set { items[i] = newValue } } }
final class MTLVertexDescriptor { var attributes = MTLVertexAttributeDescriptorArray(), layouts = MTLVertexBufferLayoutDescriptorArray(); init() {} }
final class MTLRenderPipelineColorAttachmentDescriptor {
    var pixelFormat = MTLPixelFormat.invalid, isBlendingEnabled = false
    var sourceRGBBlendFactor = MTLBlendFactor.one, destinationRGBBlendFactor = MTLBlendFactor.zero, rgbBlendOperation = MTLBlendOperation.add
    var sourceAlphaBlendFactor = MTLBlendFactor.one, destinationAlphaBlendFactor = MTLBlendFactor.zero, alphaBlendOperation = MTLBlendOperation.add
    var writeMask = MTLColorWriteMask.all
    init() {}
}
final class MTLRenderPipelineColorAttachmentDescriptorArray { var items: [Int: MTLRenderPipelineColorAttachmentDescriptor] = [:]
    subscript(i: Int) -> MTLRenderPipelineColorAttachmentDescriptor! { get { if items[i] == nil { items[i] = MTLRenderPipelineColorAttachmentDescriptor() }; return items[i] } set { items[i] = newValue } } }
final class MTLRenderPipelineDescriptor {
    var label: String?
    var vertexFunction: MTLFunction?, fragmentFunction: MTLFunction?
    var vertexDescriptor: MTLVertexDescriptor?
    var colorAttachments = MTLRenderPipelineColorAttachmentDescriptorArray()
    var depthAttachmentPixelFormat = MTLPixelFormat.invalid
    var rasterSampleCount = 1, isAlphaToCoverageEnabled = false
    init() {}
}
final class MTLRenderPassAttachmentDescriptor {
    var texture: MTLTexture?, resolveTexture: MTLTexture?, level = 0, slice = 0
    var loadAction = MTLLoadAction.dontCare, storeAction = MTLStoreAction.store
    init() {}
}
final class MTLRenderPassColorAttachmentDescriptor { var texture: MTLTexture?, resolveTexture: MTLTexture?, level = 0, slice = 0, resolveLevel = 0, resolveSlice = 0
    var loadAction = MTLLoadAction.dontCare, storeAction = MTLStoreAction.store, clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1); init() {} }
final class MTLRenderPassDepthAttachmentDescriptor { var texture: MTLTexture?, resolveTexture: MTLTexture?, level = 0, slice = 0
    var loadAction = MTLLoadAction.dontCare, storeAction = MTLStoreAction.store, clearDepth = 1.0; init() {} }
final class MTLRenderPassColorAttachmentDescriptorArray { var items: [Int: MTLRenderPassColorAttachmentDescriptor] = [:]
    subscript(i: Int) -> MTLRenderPassColorAttachmentDescriptor! { get { if items[i] == nil { items[i] = MTLRenderPassColorAttachmentDescriptor() }; return items[i] } set { items[i] = newValue } } }
final class MTLRenderPassDescriptor {
    var colorAttachments = MTLRenderPassColorAttachmentDescriptorArray()
    var depthAttachment: MTLRenderPassDepthAttachmentDescriptor! = MTLRenderPassDepthAttachmentDescriptor()
    init() {}
}

#endif
