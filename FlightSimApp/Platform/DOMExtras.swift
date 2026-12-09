// new Option(), select.add(), Element.animate() (Web Animations: 완료 콜백만 시간으로 흉내 내고, 시각 효과는 UI 계층이 키프레임을 읽어 처리)
import Foundation

func Option(_ text: String, _ value: Int) -> El { let o = El(tag: "option"); o.textContent = text; o.value = String(value); return o }
func Option(_ text: String, _ value: String) -> El { let o = El(tag: "option"); o.textContent = text; o.value = value; return o }

extension El {
    /// HTMLSelectElement.add(option): 첫 옵션은 자동 선택
    func add(_ o: El) {
        let first = kids.filter { $0.tag == "option" }.isEmpty
        appendChild(o)
        if tag == "select" && first { value = o.value; o.selected = true }
    }
    /// HTMLSelectElement.options
    var options: [El] { return kids.filter { $0.tag == "option" } }
}

final class WAnim {
    var keyframes: [[String: Any]], duration: Double, easing: String, fill: String
    var onfinish: (() -> Void)? = nil
    var tm: TimerID? = nil
    var finished = false
    init(_ kf: [[String: Any]], _ d: Double, _ e: String, _ f: String) { keyframes = kf; duration = d; easing = e; fill = f }
    func cancel() { clearTimeout(tm) }
}
extension El {
    @discardableResult func animate(_ kf: [[String: Any]], duration: Double, easing: String = "linear", fill: String = "none") -> WAnim {
        let a = WAnim(kf, duration, easing, fill)
        userData["anim"] = a
        a.tm = setTimeout({ a.finished = true; a.onfinish?() }, duration)
        return a
    }
}
