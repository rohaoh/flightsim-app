// 확장 모듈(js/ext)이 window.* 로 노출하는 훅의 타입 있는 전역 (원본에서 `if(window.X)` 로 검사하던 것).
import Foundation

final class VMOT { var kt = 340.0, mach = 0.82, prop = 0.0 }
var VMO: VMOT? = nil
var fspT: (() -> Void)? = nil
var ltqT: (() -> Void)? = nil
