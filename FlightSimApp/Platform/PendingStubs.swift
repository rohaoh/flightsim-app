func makeMetalRenderer() -> Renderer { return Renderer() }
enum AppLifecycle { static func reload() {}; static func setSearch(_ q: String) {} }

// ---- 05/06/09 변환 전 임시 선언 (해당 파일 변환 시 제거) ----
var fus: Object3D = Group()
var gearG: Group = Group()
var P: Object3D! = Group()


final class SndStub { func boom(_ sc: Double) {}; func alarm(_ k: String) {}; func gear() {}; var mute = false, ok = true; func initAudio() {}; func setMute(_ m: Bool) { mute = m }; func touch(_ k: Double) {}; func click() {}; func eng(_ thr: Double, _ k: Double, _ kt: Double, _ dead: Bool) {} }
let snd = SndStub()

// 05 에서 06 으로 넘어간 전방 참조
var acOn = 0.0
final class DitchInfo { var t = 0.0; var stop = false }
final class DivertInfo { }
var TT = 120000.0, FB = 6.0, EM = 48000.0
final class AutoPilot { var appr = 0.0, vs = 0.0, on = 0.0, altT = 1300.0, hdgT = 0.0, spdT = 125.0, i = 0.0
    var nav = 0.0, taOn = 0.0, taH: Double? = nil, gy = 0.0, xi = 0.0, gi = 0.0, vsOn = 0.0, exp = 0.0, ch = 0.0, vsSel = 0.0, navArm = 0.0, noAt = 0.0, cap: Double? = nil, vc: Double? = nil, gaN = 0.0, hr = 0.0, taHT: Double? = nil, split = 0.0, ky = 0.0, hp: Double? = nil, vct = 0.0, rt = 0.0, lt = 0.0, hpt = 0.0 }
final class Ctl { var p = 0.0, r = 0.0, y = 0.0 }
final class Debris { var o: Object3D, v: V3, w: V3, t = 0.0, burn = 0.0, sec = 0.0, hit = 0.0, keep = 0.0
    init(o: Object3D, v: V3, w: V3, burn: Double, sec: Double) { self.o = o; self.v = v; self.w = w; self.burn = burn; self.sec = sec } }
enum Motion { static var available = true; static var angle = 0.0
    static func start(_ cb: @escaping (Double?, Double?) -> Void) {}; static func stop() {} }





// ---- ext 모듈 간 전방 참조 (해당 모듈 변환 시 제거) ----
protocol WXPProto: AnyObject { func at(_ i: Int) -> String; func icon(_ k: String, _ sz: Double) -> String; func typeKo(_ k: String) -> String; func panel(_ on: Bool); func typeEn(_ k: String) -> String; func hereKind() -> String }
var WXP: WXPProto? = nil
protocol MCDUXProto: AnyObject { func open() }
var MCDUX: MCDUXProto? = nil
final class AICET { var eng = false, wing = false, ice: Double? = nil; func tog(_ k: String) {} }
var AICE: AICET? = nil
