// PNG / JPEG / WebP 디코더 (ImageIO). glb 안의 이미지와 텍스처 로딩이 쓴다.
import Foundation
#if canImport(ImageIO) && canImport(CoreGraphics)
import ImageIO
import CoreGraphics

enum ImageDecode {
    /// RGBA 8비트 (premultiplied 해제, 위에서 아래 행 순서)
    static func decode(_ d: Data, _ mime: String) -> ImageData? {
        guard let src = CGImageSourceCreateWithData(d as CFData, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let w = img.width, h = img.height
        guard w > 0, h > 0 else { return nil }
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ok = buf.withUnsafeMutableBytes { p -> Bool in
            guard let ctx = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        if !ok { return nil }
        // premultiplied -> straight
        var i = 0
        while i < buf.count { let a = Int(buf[i + 3]); if a > 0 && a < 255 { buf[i] = UInt8(min(255, Int(buf[i]) * 255 / a)); buf[i + 1] = UInt8(min(255, Int(buf[i + 1]) * 255 / a)); buf[i + 2] = UInt8(min(255, Int(buf[i + 2]) * 255 / a)) }; i += 4 }
        return ImageData(w, h, buf)
    }
    static func install() { GLTFParser.imageDecoder = { d, m in decode(d, m) } }
}
#else
enum ImageDecode { static func install() {} }
#endif
