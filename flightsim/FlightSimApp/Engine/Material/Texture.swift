// three.js Texture / CanvasTexture / DataTexture / RenderTarget 대응 (GPU 객체는 렌더러가 gpuHandle 에 보관)
import Foundation

let RepeatWrapping = 1000, ClampToEdgeWrapping = 1001, MirroredRepeatWrapping = 1002
let NearestFilter = 1003, NearestMipmapNearestFilter = 1004, NearestMipmapLinearFilter = 1005
let LinearFilter = 1006, LinearMipmapNearestFilter = 1007, LinearMipmapLinearFilter = 1008
let UnsignedByteType = 1009, FloatType = 1015, HalfFloatType = 1016
let RGBAFormat = 1023, RGBFormat = 1022, RedFormat = 1028, RGFormat = 1030
let NoColorSpace = "", SRGBColorSpace = "srgb", LinearSRGBColorSpace = "srgb-linear"
let sRGBEncoding = 3001, LinearEncoding = 3000
let UVMapping = 300, EquirectangularReflectionMapping = 303
let DynamicDrawUsage = 1, StaticDrawUsage = 0, StreamDrawUsage = 2

/// 이미지 원본 (RGBA8)
final class ImageData {
    var width: Int, height: Int
    var data: [UInt8]   // RGBA
    init(_ w: Int, _ h: Int, _ d: [UInt8]? = nil) { width = w; height = h; data = d ?? [UInt8](repeating: 0, count: w * h * 4) }
}

class Texture {
    var uuid = UUID().uuidString
    var name = ""
    var image: ImageData?
    var mipmaps: [ImageData] = []
    var canvas: Canvas2D?              // CanvasTexture 원천
    var compressed: CompressedImage?   // KTX2 로 읽은 압축 텍스처
    var mapping = UVMapping
    var wrapS = ClampToEdgeWrapping, wrapT = ClampToEdgeWrapping
    var magFilter = LinearFilter, minFilter = LinearMipmapLinearFilter
    var anisotropy = 1
    var format = RGBAFormat, type = UnsignedByteType
    var colorSpace = NoColorSpace
    var encoding: Int {
        get { return colorSpace == SRGBColorSpace ? sRGBEncoding : LinearEncoding }
        set { colorSpace = newValue == sRGBEncoding ? SRGBColorSpace : NoColorSpace }
    }
    var flipY = true
    var premultiplyAlpha = false
    var generateMipmaps = true
    let offset = Vector2(0, 0), repeatV = Vector2(1, 1), center = Vector2(0, 0)
    var rotation = 0.0
    var matrix = Matrix3()
    var matrixAutoUpdate = true
    var version = 0
    var userData: [String: Any] = [:]
    var gpuHandle: AnyObject?
    var gpuVersion = -1
    var isRenderTargetTexture = false
    /// Object.defineProperty(t,'needsUpdate',{set}) 대응 (ext/78-texktx 가 설정): 있으면 이 훅이 setter 를 대신한다
    var needsUpdateTrap: ((Bool) -> Void)?
    var needsUpdate: Bool { get { return false } set { if let h = needsUpdateTrap { h(newValue); return }; if newValue { version += 1 } } }
    var onUpdate: (() -> Void)?
    init() {}
    init(canvas: Canvas2D) { self.canvas = canvas }
    var width: Int { return canvas?.width ?? image?.width ?? compressed?.width ?? 0 }
    var height: Int { return canvas?.height ?? image?.height ?? compressed?.height ?? 0 }
    var repeat_: Vector2 { return repeatV }
    func updateMatrix() { matrix.setUvTransform(offset.x, offset.y, repeatV.x, repeatV.y, rotation, center.x, center.y) }
    func clone() -> Texture {
        let t = Texture()
        t.canvas = canvas; t.image = image; t.compressed = compressed; t.mipmaps = mipmaps
        t.mapping = mapping; t.wrapS = wrapS; t.wrapT = wrapT; t.magFilter = magFilter; t.minFilter = minFilter
        t.anisotropy = anisotropy; t.format = format; t.type = type; t.colorSpace = colorSpace
        t.offset.copy(offset); t.repeatV.copy(repeatV); t.center.copy(center); t.rotation = rotation
        t.flipY = flipY; t.generateMipmaps = generateMipmaps; t.premultiplyAlpha = premultiplyAlpha
        t.version += 1
        return t
    }
    func dispose() { gpuHandle = nil }
}

/// KTX2 등 압축 텍스처 (렌더러가 해당 MTLPixelFormat 으로 올림)
final class CompressedImage {
    var width: Int, height: Int
    var pixelFormatName: String   // "astc4x4", "bc7", "rgba8", ...
    var levels: [Data]
    var srgb: Bool
    init(_ w: Int, _ h: Int, _ f: String, _ levels: [Data], srgb: Bool) { width = w; height = h; pixelFormatName = f; self.levels = levels; self.srgb = srgb }
}

final class CanvasTexture: Texture {
    init(_ canvas: Canvas2D, file: String = #fileID, line: Int = #line, col: Int = #column) {
        super.init(canvas: canvas)
        needsUpdate = true
        // three-boot: 만든 위치(파일:줄:열#순번)로 식별되는 등록부 (js/ext/78-texktx 가 사용)
        let s = file + ":" + String(line) + ":" + String(col); let n = _texSite[s] ?? 0; _texSite[s] = n + 1
        userData["tk"] = s + "#" + String(n); TEXREG.append(self)
    }
}
var TEXREG: [Texture] = []
private var _texSite: [String: Int] = [:]

final class DataTexture: Texture {
    var rawFloat: [Float]?
    var rawHalf: [UInt16]?
    var rawBytes: [UInt8]?
    var dataWidth: Int, dataHeight: Int
    init(_ data: [UInt8], _ w: Int, _ h: Int, _ format: Int = RGBAFormat, _ type: Int = UnsignedByteType) {
        dataWidth = w; dataHeight = h; rawBytes = data
        super.init()
        self.format = format; self.type = type
        magFilter = NearestFilter; minFilter = NearestFilter; generateMipmaps = false; flipY = false
        needsUpdate = true
    }
    init(_ data: [Float], _ w: Int, _ h: Int, _ format: Int = RGBAFormat) {
        dataWidth = w; dataHeight = h; rawFloat = data
        super.init()
        self.format = format; self.type = FloatType
        magFilter = NearestFilter; minFilter = NearestFilter; generateMipmaps = false; flipY = false
        needsUpdate = true
    }
    override var width: Int { return dataWidth }
    override var height: Int { return dataHeight }
}

final class DepthTexture: Texture {
    var w: Int, h: Int
    init(_ w: Int, _ h: Int) { self.w = w; self.h = h; super.init() }
    override var width: Int { return w }
    override var height: Int { return h }
}

struct RenderTargetOptions {
    var minFilter = LinearFilter, magFilter = LinearFilter
    var type = UnsignedByteType, format = RGBAFormat
    var depthBuffer = true, stencilBuffer = false
    var samples = 0
    var generateMipmaps = false
    var colorSpace = NoColorSpace
    var depthTexture: DepthTexture?
    init() {}
}

final class RenderTarget {
    var width: Int, height: Int
    var texture = Texture()
    var depthTexture: DepthTexture?
    var depthBuffer: Bool, stencilBuffer: Bool
    var samples: Int
    var scissorTest = false
    var viewport = Vector4(0, 0, 1, 1)
    var gpuHandle: AnyObject?
    init(_ w: Int, _ h: Int, _ o: RenderTargetOptions = RenderTargetOptions()) {
        width = w; height = h
        texture.minFilter = o.minFilter; texture.magFilter = o.magFilter
        texture.type = o.type; texture.format = o.format; texture.generateMipmaps = o.generateMipmaps
        texture.colorSpace = o.colorSpace; texture.isRenderTargetTexture = true; texture.flipY = false
        texture.userData["renderTarget"] = true
        depthBuffer = o.depthBuffer; stencilBuffer = o.stencilBuffer; samples = o.samples; depthTexture = o.depthTexture
        viewport.set(0, 0, Double(w), Double(h))
    }
    func setSize(_ w: Int, _ h: Int) {
        if width != w || height != h { width = w; height = h; gpuHandle = nil }
        viewport.set(0, 0, Double(w), Double(h))
    }
    /// three.js RenderTarget.clone: 크기, 텍스처 설정, 깊이/스텐실, 샘플 수를 복사한다
    func clone() -> RenderTarget {
        var o = RenderTargetOptions()
        o.minFilter = texture.minFilter; o.magFilter = texture.magFilter; o.type = texture.type; o.format = texture.format
        o.generateMipmaps = texture.generateMipmaps; o.colorSpace = texture.colorSpace
        o.depthBuffer = depthBuffer; o.stencilBuffer = stencilBuffer; o.samples = samples
        let r = RenderTarget(width, height, o)
        r.viewport.copy(viewport); r.scissorTest = scissorTest
        return r
    }
    func dispose() { gpuHandle = nil }
}
typealias WebGLRenderTarget = RenderTarget
