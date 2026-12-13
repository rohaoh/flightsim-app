// window / screen / matchMedia / document 상태 대응
import Foundation

enum Display {
    static var innerWidth = 1280.0
    static var innerHeight = 800.0
    static var devicePixelRatio = 2.0
    /// matchMedia('(pointer:coarse)')
    static var pointerCoarse: Bool = {
        #if os(iOS) || os(tvOS) || os(visionOS)
        return true
        #else
        return false
        #endif
    }()
    static var documentHidden = false
    static var isPhoneIdiom = false
    /// env(safe-area-inset-*) 대응 (iOS 노치/홈 표시줄)
    static var safeTop = 0.0, safeBottom = 0.0, safeLeft = 0.0, safeRight = 0.0
}
func matchMedia(_ q: String) -> Bool {
    if q.contains("pointer:coarse") { return Display.pointerCoarse }
    if q.contains("pointer:fine") { return !Display.pointerCoarse }
    return false
}
var innerWidth: Double { return Display.innerWidth }
var innerHeight: Double { return Display.innerHeight }
var devicePixelRatio: Double { return Display.devicePixelRatio }

/// JS 제너레이터(function*) 대응. 본문을 별도 스레드에서 실행하며 next()/yield 가 엄격히 번갈아 진행된다.
final class Gen {
    private let toGen = DispatchSemaphore(value: 0)
    private let toMain = DispatchSemaphore(value: 0)
    private var thread: Thread?
    private(set) var done = false
    private var started = false
    private let body: (Gen) -> Void
    init(_ body: @escaping (Gen) -> Void) { self.body = body }
    /// 제너레이터 본문에서 호출
    func yield() { toMain.signal(); toGen.wait() }
    /// 한 단계 진행. 끝났으면 true (JS 의 .next().done)
    @discardableResult func next() -> Bool {
        if done { return true }
        if !started {
            started = true
            let t = Thread { [unowned self] in
                self.toGen.wait()
                self.body(self)
                self.done = true
                self.toMain.signal()
            }
            t.stackSize = 4 << 20
            t.qualityOfService = .userInteractive   // 메인(user-interactive)이 세마포어로 기다리므로 우선순위 역전을 막는다
            thread = t
            t.start()
        }
        toGen.signal()
        toMain.wait()
        return done
    }
}
