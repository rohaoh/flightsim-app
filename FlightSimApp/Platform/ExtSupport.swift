// ext 모듈 공용 도우미: JS Map(삽입 순서) / Material.toJSON 대응 키 / 색 접근
import Foundation

/// 삽입 순서를 유지하는 Map (JS Map 대응)
struct OMap<K: Hashable, V> {
    private(set) var keys: [K] = []
    private var dict: [K: V] = [:]
    var count: Int { return keys.count }
    var isEmpty: Bool { return keys.isEmpty }
    func has(_ k: K) -> Bool { return dict[k] != nil }
    subscript(_ k: K) -> V? {
        get { return dict[k] }
        set {
            if let n = newValue { if dict[k] == nil { keys.append(k) }; dict[k] = n }
            else if dict[k] != nil { dict[k] = nil; keys.removeAll { $0 == k } }
        }
    }
    var values: [V] { return keys.map { dict[$0]! } }
    var entries: [(K, V)] { return keys.map { ($0, dict[$0]!) } }
    mutating func removeAll() { keys = []; dict = [:] }
}

protocol HasColor: AnyObject { var color: Color { get set } }
extension MeshBasicMaterial: HasColor {}
extension MeshStandardMaterial: HasColor {}
extension SpriteMaterial: HasColor {}
extension LineBasicMaterial: HasColor {}
extension PointsMaterial: HasColor {}

/// Material.toJSON() 에서 uuid/name/color/metadata/textures/images 를 뺀 값에 대응하는 키 (같은 값이면 같은 문자열)
func materialJsonKey(_ m: Material) -> String {
    var out = m.type
    var skip: Set<String> = ["uuid", "name", "color", "gpuHandle", "onDispose", "mkeyCache", "version", "onBeforeCompile", "customProgramCacheKey", "userData"]
    skip.insert("_color")
    var mir: Mirror? = Mirror(reflecting: m)
    var parts: [String] = []
    while let mm = mir {
        for c in mm.children {
            guard let l = c.label, !skip.contains(l) else { continue }
            if let t = c.value as? Texture { parts.append(l + "=" + t.uuid); continue }
            if let o = c.value as? AnyObject, !(c.value is String) , !(c.value is NSNumber) { _ = o; parts.append(l + "=" + String(describing: type(of: c.value)) + describeObj(c.value)); continue }
            parts.append(l + "=" + String(describing: c.value))
        }
        mir = mm.superclassMirror
    }
    out += "{" + parts.sorted().joined(separator: ",") + "}"
    return out
}
private func describeObj(_ v: Any) -> String {
    if let c = v as? Color { return "(" + jsNumberString(c.r) + "," + jsNumberString(c.g) + "," + jsNumberString(c.b) + ")" }
    if let c = v as? Vector2 { return "(" + jsNumberString(c.x) + "," + jsNumberString(c.y) + ")" }
    if let c = v as? Vector3 { return "(" + jsNumberString(c.x) + "," + jsNumberString(c.y) + "," + jsNumberString(c.z) + ")" }
    return ""
}
