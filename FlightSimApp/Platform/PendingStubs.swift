func makeMetalRenderer() -> Renderer { return Renderer() }
enum AppLifecycle { static func reload() {} }

// ---- 05/06/09 변환 전 임시 선언 (해당 파일 변환 시 제거) ----
var fus: Object3D = Group()
var gearG: Group = Group()
var P: Object3D! = Group()
final class SvcQ { var ph = 0; var u = 0.0; var re = false }
final class SVXT { var cat = SvcQ(), bag = SvcQ() }
var SVX: SVXT? = nil
func toast(_ t: String, _ k: String? = nil) {}
func sv() {}
func chRemoving() -> Bool { return false }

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
