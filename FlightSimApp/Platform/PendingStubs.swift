func makeMetalRenderer() -> Renderer { return Renderer() }
enum AppLifecycle { static func reload() {} }

// ---- 05/06/09 변환 전 임시 선언 (해당 파일 변환 시 제거) ----
var fus: Object3D = Group()
var gearG: Group = Group()
var P: Object3D! = Group()
final class SvcQ { var ph = 0; var u = 0.0; var re = false }
final class SVXT { var cat = SvcQ(), bag = SvcQ() }
var SVX: SVXT? = nil
func sv() {}
func chRemoving() -> Bool { return false }

func stnNear(_ ty: String, _ p: V3) -> StnPt? { return nil }
func disAll() {}

func drvT(_ s0: V3, _ sp: V3) -> Double { return Swift.max(7, hypot(s0.x - sp.x, s0.z - sp.z, 0) / 9) }
var fsUi: (() -> Void)? = nil
final class SndStub { func boom(_ sc: Double) {}; func alarm(_ k: String) {}; func gear() {}; var mute = false, ok = true; func initAudio() {}; func setMute(_ m: Bool) { mute = m }; func touch(_ k: Double) {}; func eng(_ thr: Double, _ k: Double, _ kt: Double, _ dead: Bool) {} }
let snd = SndStub()

// 05 에서 06 으로 넘어간 전방 참조
var acOn = 0.0
final class DitchInfo { var t = 0.0; var stop = false }
final class DivertInfo { }
final class AsInfo { var ph = "" }
var TT = 120000.0, FB = 6.0, EM = 48000.0
final class AutoPilot { var appr = 0.0, vs = 0.0, on = 0.0, altT = 1300.0, hdgT = 0.0, spdT = 125.0, i = 0.0
    var nav = 0.0, taOn = 0.0, taH: Double? = nil, gy = 0.0, xi = 0.0, gi = 0.0, vsOn = 0.0, exp = 0.0, ch = 0.0, vsSel = 0.0, navArm = 0.0, noAt = 0.0, cap: Double? = nil, vc: Double? = nil, gaN = 0.0, hr = 0.0, taHT: Double? = nil, split = 0.0, ky = 0.0, hp: Double? = nil, vct = 0.0, rt = 0.0, lt = 0.0, hpt = 0.0 }
final class Ctl { var p = 0.0, r = 0.0, y = 0.0 }
final class Debris { var o: Object3D, v: V3, w: V3, t = 0.0, burn = 0.0, sec = 0.0, hit = 0.0, keep = 0.0
    init(o: Object3D, v: V3, w: V3, burn: Double, sec: Double) { self.o = o; self.v = v; self.w = w; self.burn = burn; self.sec = sec } }
final class CockpitKit { var G: Object3D = Group() }
var CK: CockpitKit? = nil
func buildCockpit() -> CockpitKit { return CockpitKit() }
func ckErr(_ e: Any) {}
enum Motion { static var available = true; static var angle = 0.0
    static func start(_ cb: @escaping (Double?, Double?) -> Void) {}; static func stop() {} }

var WPM = 0
let WPN = ["OFF", "SLOW", "FAST"]

final class Booking { var on = 0.0, tg = 0, tgg: Gate? = nil, dep = 0, no = "", gt: Gate? = nil, fc = "std" }
var BK: Booking? = nil
func bkOK(_ q: Gate) -> Bool { return BK != nil && BK!.on == 0 && q.i == BK!.dep && (BK!.gt == nil || q === BK!.gt) }
func bkTarget() -> XZPos? { return nil }
var svcStart: ((Double, Int) -> Void)? = nil
var svcReset: (() -> Void)? = nil
final class BTT { let sd = DOM("bt_sd"), sa = DOM("bt_sa"), sr = DOM("bt_sr"), ss = DOM("bt_ss"), sf = DOM("bt_sf") }
let BT = BTT()
final class PWRT { var on = 0.0, t = 0.0, ok = 0.0, bt = -1.0 }
let PWR = PWRT()


// 07/08 대기: 카메라 줌/시점, 헤이즈
final class ZMT { var c = 1.0, f = 1.0, e = 1.0 }
let ZM = ZMT()
final class LKT { var y = 0.0, p = 0.0, t = 0.0, on = 0.0 }
let LK = LKT()
let UPQ = QT(), HQ = QT(), HE = Euler()
final class HazeT { var bad = false; var m = Mesh(); var p = V3(); var d = V3(); var mat = ShaderMaterial() }
var HZ: HazeT? = nil
func hazeInit() {}
func makePilot() -> Object3D { return Group() }
func makeChute() -> Object3D { return Group() }
func pilotPose(_ g: Object3D, _ hang: Double) {}
protocol WXProto { func sockYaw(_ q: (g: Group, ph: Double)) -> Double; func vec(_ out: V3, _ p: V3, _ tn: Double, _ agl: Double, _ wk: Double) -> V3 }
var WX: WXProto? = nil
protocol FlightPathProto { func wcaAppr() -> Double; func ff() -> Double }
var FlightPath: FlightPathProto? = nil
