// setTimeout / setInterval / clearTimeout 대응 (메인 큐)
import Foundation

final class TimerID {
    var cancelled = false
    var repeating = false
}
@discardableResult func setTimeout(_ f: @escaping () -> Void, _ ms: Double) -> TimerID {
    let t = TimerID()
    DispatchQueue.main.asyncAfter(deadline: .now() + Swift.max(0, ms) / 1000) { if !t.cancelled { f() } }
    return t
}
func clearTimeout(_ t: TimerID?) { t?.cancelled = true }
@discardableResult func setInterval(_ f: @escaping () -> Void, _ ms: Double) -> TimerID {
    let t = TimerID(); t.repeating = true
    func tick() {
        DispatchQueue.main.asyncAfter(deadline: .now() + Swift.max(1, ms) / 1000) { if !t.cancelled { f(); if !t.cancelled { tick() } } }
    }
    tick(); return t
}
func clearInterval(_ t: TimerID?) { t?.cancelled = true }

/// requestAnimationFrame. 디스플레이 링크(MTKView)가 연결되면 `RAF.pump(now)` 가 프레임마다 대기열을 비운다.
/// 연결 전(테스트/리눅스)에는 약 16ms 타이머로 근사한다.
enum RAF {
    static var driven = false
    static var queue: [(id: Int, fn: () -> Void, t: TimerID)] = []
    static var nextId = 1
    /// 한 프레임: 이 시점까지 등록된 콜백만 실행 (콜백 안에서 다시 등록한 것은 다음 프레임)
    static func pump() {
        let q = queue; queue.removeAll()
        for c in q where !c.t.cancelled { c.fn() }
    }
}
@discardableResult func requestAnimationFrame(_ f: @escaping () -> Void) -> TimerID {
    if RAF.driven { let t = TimerID(); RAF.queue.append((id: 0, fn: f, t: t)); return t }
    return setTimeout(f, 16)
}
func cancelAnimationFrame(_ t: TimerID?) { t?.cancelled = true }
