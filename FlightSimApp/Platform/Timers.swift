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

/// requestAnimationFrame (디스플레이 링크 연결 전 임시: 다음 프레임 근사)
@discardableResult func requestAnimationFrame(_ f: @escaping () -> Void) -> TimerID { return setTimeout(f, 16) }
