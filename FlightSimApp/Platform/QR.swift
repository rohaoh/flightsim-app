#if canImport(CoreImage) && canImport(CoreGraphics)
import CoreImage
import CoreGraphics
#endif
// QR 생성/스캔 (원본: vendor/qrgen.js, vendor/qrscan.js(jsQR) + BarcodeDetector) 네이티브 대체
//  - 생성: CoreImage CIQRCodeGenerator 의 모듈 행렬을 읽어 qrcode-generator 의 createSvgTag 와 같은 모양의 SVG 문자열로 만든다.
//  - 스캔: 카메라 화면은 앱 UI(SwiftUI + AVFoundation AVCaptureMetadataOutput)가 qrScanHook 에 채운다.
import Foundation

/// QR 모듈 행렬 (true = 검은 칸). 만들 수 없으면 nil.
func qrMatrix(_ text: String) -> [[Bool]]? {
    #if canImport(CoreImage) && canImport(CoreGraphics)
    guard let f = CIFilter(name: "CIQRCodeGenerator") else { return nil }
    f.setValue(Data(text.utf8), forKey: "inputMessage")
    f.setValue("L", forKey: "inputCorrectionLevel")
    guard let img = f.outputImage else { return nil }
    let w = Int(img.extent.width), h = Int(img.extent.height)
    if w <= 0 || h <= 0 { return nil }
    let ctx = CIContext(options: [.useSoftwareRenderer: true])
    guard let cg = ctx.createCGImage(img, from: img.extent) else { return nil }
    var px = [UInt8](repeating: 0, count: w * h)
    guard let space = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2),
          let gc = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: space, bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
    gc.interpolationQuality = .none
    gc.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    var m: [[Bool]] = []
    for y in 0..<h { var row: [Bool] = []; for x in 0..<w { row.append(px[y * w + x] < 128) }; m.append(row) }
    return m
    #else
    return nil
    #endif
}

/// qrcode(0,'L') + addData + make + createSvgTag({cellSize:4,margin:3,scalable:true}) 대응. 실패하면 "".
func qrSvg(_ t: String) -> String {
    guard let m = qrMatrix(t), !m.isEmpty else { return "" }
    let n = m.count, cell = 4, margin = 3, size = n * cell + margin * 2 * cell
    var d = ""
    for r in 0..<n { for c in 0..<n where m[r][c] {
        let x = c * cell + margin * cell, y = r * cell + margin * cell
        d += "M" + String(x) + "," + String(y) + "l" + String(cell) + ",0 0," + String(cell) + " -" + String(cell) + ",0 0,-" + String(cell) + "z "
    } }
    return "<svg viewBox=\"0 0 " + String(size) + " " + String(size) + "\" preserveAspectRatio=\"xMinYMin meet\"><rect width=\"100%\" height=\"100%\" fill=\"white\" cx=\"0\" cy=\"0\"/><path d=\"" + d + "\" stroke=\"transparent\" fill=\"black\"/></svg>"
}

/// 앱 안 카메라로 QR 스캔: 화면을 띄우는 쪽(앱 UI)이 채운다. 완료 콜백은 (읽은 글자, 오류 문구) 중 하나만 채운다.
var qrScanHook: ((@escaping (String?, String?) -> Void) -> Void)? = nil

/// 원본 scanQR() : 읽은 글자(링크든 코드든)를 돌려준다.
@MainActor func scanQR() async throws -> String {
    guard let h = qrScanHook else { throw NetErr("이 브라우저는 카메라를 지원하지 않아요(HTTPS 필요)") }
    return try await withCheckedThrowingContinuation { (k: CheckedContinuation<String, Error>) in
        h { text, err in
            if let t = text { k.resume(returning: t) } else { k.resume(throwing: NetErr(err ?? "스캔을 취소했어요")) }
        }
    }
}
