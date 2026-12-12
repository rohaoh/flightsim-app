// window.PHYS 대응: 69/70 이 먼저 만들고(bS/bM), 91-flightphys 가 나중에 새 객체로 교체한다 (원본 순서 그대로)
import Foundation

final class PHYST {
    var on: Double? = nil, nz: Double? = nil, rollK: Double? = nil, warnT: Double? = nil, ovT: Double? = nil
    var bS: Double? = nil, bM: Double? = nil
}
var PHYS: PHYST? = nil
/// window.PHYS || (window.PHYS = {})
func phGet() -> PHYST { if PHYS == nil { PHYS = PHYST() }; return PHYS! }
