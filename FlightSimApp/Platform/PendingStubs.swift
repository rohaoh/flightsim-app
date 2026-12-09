func makeMetalRenderer() -> Renderer { return Renderer() }
enum AppLifecycle { static func reload() {} }

// ---- 05/06/09 변환 전 임시 선언 (해당 파일 변환 시 제거) ----
final class ACTItem { var s = 1.8, l = 1.0, n = ""; var fl: Double? = nil; var al: [Int] = [0, 0]; var e = 1.0 }
var ACT: [ACTItem] = [ACTItem()]
var ACI = 0
var fus: Object3D = Group()
var gearG: Object3D = Group()
var P: Object3D! = Group()
final class FlightState {
    var dead = false, air = false
    var pb: PBState? = nil
    var gate: Gate? = nil
    var bd = 0.0, pax = 0.0, thr = 0.0, pa = 0.0
    var dep: Int? = nil
    var v = V3()
    var ngd: Double? = nil
    var tg: Gate? = nil
    var tgt = 0
    var fuel = 0.0, fsys = true, ej = false, fcA = 0.0
}
var st: FlightState? = nil
final class CFGT { var free = false; var dst = 0; var dgate = 0.0; var dep = 0 }
var CFG = CFGT()
final class SvcQ { var ph = 0; var u = 0.0; var re = false }
final class SVXT { var cat = SvcQ(), bag = SvcQ() }
var SVX: SVXT? = nil
func toast(_ t: String, _ k: String? = nil) {}
var MONEY = 0.0
final class LEDT { var svc = 0.0, fuel = 0.0 }
var LED = LEDT()
func sv() {}
final class ApD { var big = false }
func apD(_ i: Int) -> ApD { return ApD() }
func chRemoving() -> Bool { return false }
struct LiveryStub { var a = 0x1f3a6f }
var ACL: [LiveryStub] = [LiveryStub()]
var wingG: [Object3D] = []
final class EngObj { var g: Object3D? = nil }
var engO: [EngObj] = []

var FMAX = 19000.0
func stnNear(_ ty: String, _ p: V3) -> StnPt? { return nil }
func GL(_ c: Int, _ o: Double) -> Sprite { return Sprite() }
func fuelP(_ i: Int) -> Double { return 0 }
func disAll() {}

func drvT(_ s0: V3, _ sp: V3) -> Double { return Swift.max(7, hypot(s0.x - sp.x, s0.z - sp.z, 0) / 9) }
var fsUi: (() -> Void)? = nil
final class SndStub { func boom(_ sc: Double) {} }
let snd = SndStub()
