import Foundation
#if canImport(CoreMotion)
import CoreMotion
#endif
#if canImport(UIKit) && !os(macOS)
import UIKit
#endif

/// window 'deviceorientation' 대응. beta/gamma(도)를 콜백으로 전달 (alpha 는 원본에서 쓰지 않음).
/// 중력 벡터로부터 W3C 정의의 beta/gamma 를 계산한다: ax=-cos(b)sin(g), ay=sin(b), az=cos(b)cos(g).
enum Motion {
    #if canImport(CoreMotion) && !os(macOS)
    static let mgr = CMMotionManager()
    static var available: Bool { return mgr.isDeviceMotionAvailable }
    /// screen.orientation.angle 대응
    static var angle: Double {
        switch UIDevice.current.orientation {
        case .landscapeLeft: return 90
        case .landscapeRight: return 270
        case .portraitUpsideDown: return 180
        default: return 0
        }
    }
    static func start(_ cb: @escaping (Double?, Double?) -> Void) {
        if !mgr.isDeviceMotionAvailable { return }
        mgr.deviceMotionUpdateInterval = 1.0 / 60.0
        mgr.startDeviceMotionUpdates(to: OperationQueue.main) { m, _ in
            guard let g = m?.gravity else { return }
            let ax = -g.x, ay = -g.y, az = -g.z
            let beta = asin(max(-1, min(1, ay))) * 180 / Double.pi
            let gamma = atan2(-ax, az) * 180 / Double.pi
            cb(beta, gamma)
        }
    }
    static func stop() { mgr.stopDeviceMotionUpdates() }
    #else
    static var available = false
    static var angle = 0.0
    static func start(_ cb: @escaping (Double?, Double?) -> Void) {}
    static func stop() {}
    #endif
}
