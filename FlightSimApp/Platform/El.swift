// DOM 요소 대응 (임시 최소형: UI 단계에서 SwiftUI 뷰가 읽는 상태 모델로 확장)
import Foundation

final class El {
    var id: String
    var textContent = ""
    var innerHTML = ""
    var hidden = false
    var style: [String: String] = [:]
    var classes: Set<String> = []
    var dataset: [String: String] = [:]
    var onclick: (() -> Void)?
    init(_ id: String) { self.id = id }
}
var _elRegistry: [String: El] = [:]
/// document.getElementById
func DOM(_ id: String) -> El {
    if let e = _elRegistry[id] { return e }
    let e = El(id); _elRegistry[id] = e; return e
}

extension El {
    /// classList.toggle(name, force)
    func toggle(_ c: String, _ force: Bool) { if force { classes.insert(c) } else { classes.remove(c) } }
}
