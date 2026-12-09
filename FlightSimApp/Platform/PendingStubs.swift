func makeMetalRenderer() -> Renderer { return Renderer() }
enum AppLifecycle { static func reload() {} }

// ---- 05/06/09 변환 전 임시 선언 (해당 파일 변환 시 제거) ----
var fus: Object3D = Group()
var gearG: Object3D = Group()
var P: Object3D! = Group()
final class SvcQ { var ph = 0; var u = 0.0; var re = false }
final class SVXT { var cat = SvcQ(), bag = SvcQ() }
var SVX: SVXT? = nil
func toast(_ t: String, _ k: String? = nil) {}
func sv() {}
func chRemoving() -> Bool { return false }
var wingG: [Object3D] = []
final class EngObj { var g: Object3D? = nil }
var engO: [EngObj] = []

func stnNear(_ ty: String, _ p: V3) -> StnPt? { return nil }
func disAll() {}

func drvT(_ s0: V3, _ sp: V3) -> Double { return Swift.max(7, hypot(s0.x - sp.x, s0.z - sp.z, 0) / 9) }
var fsUi: (() -> Void)? = nil
final class SndStub { func boom(_ sc: Double) {} }
let snd = SndStub()

// 05 에서 06 으로 넘어간 전방 참조
var tod = 0
func elec() -> Bool { return true }
var WINSH: (ShaderPatch) -> Void = { _ in }
var acOn = 0.0
final class LandedInfo { var shown = false }
final class DitchInfo { var t = 0.0; var stop = false }
final class DivertInfo { }
final class AsInfo { var ph = "" }
var WA = 125.0, VR = 60.0
var TT = 120000.0, FB = 6.0, EM = 48000.0
final class AutoPilot { }
final class Ctl { }
final class Pilot { var o: Object3D = Group() }
final class Debris { var o: Object3D = Group() }
