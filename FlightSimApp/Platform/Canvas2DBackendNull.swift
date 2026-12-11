// 캔버스 백엔드: Apple 플랫폼에서는 CoreGraphics(Canvas2DCG.swift), 그 밖(Linux 문법 검사)에서는 기록 전용
import Foundation

#if !(canImport(CoreGraphics) && canImport(CoreText))
final class NullCanvasBackend: Canvas2DBackend {
    var w: Int, h: Int
    var rev = 0
    var pixels: [UInt8]
    init(_ w: Int, _ h: Int) { self.w = w; self.h = h; pixels = [UInt8](repeating: 0, count: w * h * 4) }
    func resize(_ w: Int, _ h: Int) { self.w = w; self.h = h; pixels = [UInt8](repeating: 0, count: w * h * 4) }
    func execute(_ op: CanvasOp) { rev &+= 1 }
    func measureText(_ text: String, _ font: String) -> Double { return Double(text.count) * 6 }
    func readPixels() -> [UInt8] { return pixels }
    func putPixels(_ rgba: [UInt8], _ w: Int, _ h: Int, _ dx: Int, _ dy: Int) {}
}
func makeCanvasBackend(_ w: Int, _ h: Int) -> Canvas2DBackend { return NullCanvasBackend(w, h) }
#endif
