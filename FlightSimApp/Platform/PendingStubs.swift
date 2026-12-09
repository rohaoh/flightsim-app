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
final class SndStub { func boom(_ sc: Double) {}; func alarm(_ k: String) {} }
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
final class AutoPilot { var appr = 0.0, vs = 0.0, on = 0.0, altT = 1300.0, hdgT = 0.0, spdT = 125.0, i = 0.0 }
final class Ctl { var p = 0.0, r = 0.0, y = 0.0 }
final class Pilot { var o: Object3D = Group() }
final class Debris { var o: Object3D, v: V3, w: V3, t = 0.0, burn = 0.0, sec = 0.0, hit = 0.0, keep = 0.0
    init(o: Object3D, v: V3, w: V3, burn: Double, sec: Double) { self.o = o; self.v = v; self.w = w; self.burn = burn; self.sec = sec } }
func wrapG(_ rf: @escaping (Double) -> Double, _ z0: Double, _ z1: Double, _ a0: Double, _ a1: Double, _ sd: Double, _ m: Material) -> Mesh { return Mesh() }
func emblemTex(_ n: String, _ col: String, _ acc: String) -> CanvasTexture { return CanvasTexture(Canvas2D(256, 256)) }
func textTex(_ t: String, _ col: String, _ w: Int, _ h: Int, _ fs: Int) -> CanvasTexture { return CanvasTexture(Canvas2D(w, h)) }
func wingBend(_ w: Object3D) {}
final class SootTex { let alb: Texture, am: Texture, bl: Texture; init() { let t = CanvasTexture(Canvas2D(4, 4)); alb = t; am = t; bl = t } }
func sootTex() -> SootTex { return SootTex() }
func fanBladeGeo() -> BufferGeometry { return BufferGeometry() }
func chevRing(_ r: Double, _ z0: Double, _ n: Int, _ len: Double, _ sl: Double, _ tl: Double, _ m: Material) -> Mesh { return Mesh() }
func wellTex() -> CanvasTexture { return CanvasTexture(Canvas2D(4, 4)) }
final class CockpitKit { }
var CK: CockpitKit? = nil
func buildCockpit() -> CockpitKit { return CockpitKit() }
func ckErr(_ e: Any) {}
func apuReset(_ air: Bool) {}
var svcReset: (() -> Void)? = nil
func routeSet() {}
func readyRwy() {}
enum Motion { static var available = true; static var angle = 0.0
    static func start(_ cb: @escaping (Double?, Double?) -> Void) {}; static func stop() {} }
