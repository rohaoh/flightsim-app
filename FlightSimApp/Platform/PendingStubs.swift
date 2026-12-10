func makeMetalRenderer() -> Renderer { return Renderer() }
enum AppLifecycle { static func reload() {}; static func setSearch(_ q: String) {} }

// ---- 05/06/09 변환 전 임시 선언 (해당 파일 변환 시 제거) ----
var fus: Object3D = Group()
var gearG: Group = Group()
var P: Object3D! = Group()



// 05 에서 06 으로 넘어간 전방 참조
var acOn = 0.0
var TT = 120000.0, FB = 6.0, EM = 48000.0
final class AutoPilot { var appr = 0.0, vs = 0.0, on = 0.0, altT = 1300.0, hdgT = 0.0, spdT = 125.0, i = 0.0
    var nav = 0.0, taOn = 0.0, taH: Double? = nil, gy = 0.0, xi = 0.0, gi = 0.0, vsOn = 0.0, exp = 0.0, ch = 0.0, vsSel = 0.0, navArm = 0.0, noAt = 0.0, cap: Double? = nil, vc: Double? = nil, gaN = 0.0, hr = 0.0, taHT: Double? = nil, split = 0.0, ky = 0.0, hp: Double? = nil, vct = 0.0, rt = 0.0, lt = 0.0, hpt = 0.0 }
final class Ctl { var p = 0.0, r = 0.0, y = 0.0 }
final class Debris { var o: Object3D, v: V3, w: V3, t = 0.0, burn = 0.0, sec = 0.0, hit = 0.0, keep = 0.0
    init(o: Object3D, v: V3, w: V3, burn: Double, sec: Double) { self.o = o; self.v = v; self.w = w; self.burn = burn; self.sec = sec } }
enum Motion { static var available = true; static var angle = 0.0
    static func start(_ cb: @escaping (Double?, Double?) -> Void) {}; static func stop() {} }





// ---- ext 모듈 간 전방 참조 (해당 모듈 변환 시 제거) ----
protocol MCDUXProto: AnyObject { func open() }
var MCDUX: MCDUXProto? = nil

// ---- 84-cabin 이 쓰는 후속 모듈 전방 참조 (87-groundwalk / 83~88 net 변환 시 제거) ----
/// window.NET && NET.mode==='guest' && NET.G && NET.G.on  (net 모듈 변환 시 설정)
var NETGuestOn: () -> Bool = { false }

// ---- 81-net-mirror 가 쓰는 후속 net 모듈 전방 참조 (85-net-ctl / 87-net-migrate 변환 시 제거) ----
/// NET.HO && NET.HO.me  (85-net-ctl)
var NETHOme: () -> Bool = { false }
/// window.NETM 의 quiet()/canFail()/note()  (87-net-migrate)
var NETMquiet: () -> Bool = { false }
var NETMcanFail: () -> Bool = { false }
var NETMnote: () -> String = { "" }
