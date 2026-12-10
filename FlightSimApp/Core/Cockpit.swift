// 08-cockpit.js (1/5): 3D 조종석 전역, 그래픽 옵션, 가상 보드, 캔버스 헬퍼, 비네트/눈부심, 조종석 버튼 표
import Foundation

/* ===================== 3D 조종석 (실제 여객기 콕핏) ===================== */
/// 캔버스 텍스처 한 장 ({c, g, t})
final class CkTex {
    let c: Canvas2D, g: Canvas2DContext, t: CanvasTexture
    var sig = ""
    init(_ c: Canvas2D, _ t: CanvasTexture) { self.c = c; self.g = c.getContext("2d"); self.t = t }
}
/// ckTextures() 가 돌려주는 묶음 (원본의 K 객체)
final class CkTexKit {
    var pfd: CkTex!, eic: CkTex!, nd: CkTex!, mcp: CkTex!, pan: CkTex!, ovh: CkTex!, shn: CkTex!, pfd2: CkTex!, nd2: CkTex!, lcd: CkTex!, mim: CkTex!
    var ovhB: Canvas2D!, ovhG: Canvas2D!, panG: Canvas2D!
}
var CKT: CkTexKit? = nil
var CKBR = 1.0, CKBI = 0, MCDR: CkTex? = nil, CKQ = -1, CKQU = 0.0, CKQS = 0.0, CKQW = 0.0, CKQB: Any? = nil, CKEX = 1.0, CKEF = 0, FLE: El? = nil, FLG = 0, WPPH = 0.0
let CKQN = ["낮음", "보통", "높음"]
func ckErr(_ e: Any) {
    print(e)
    let msg: String = (e as? String) ?? String(describing: e)
    let n = CKEF; CKEF += 1
    if n < 3 { showErr("콕핏: " + msg + " | ") }
}
/// ext/99d-smooth(?dynres)가 감싸므로 훅을 거친다 (원본의 window.ckRender 대응)
var ckRenderHook: () -> Void = { ckRenderBase() }
func ckRender() { ckRenderHook() }
func ckRenderBase() {
    if GLLOST != 0 { return }
    let e0 = R.toneMappingExposure; R.toneMappingExposure = e0 * CKEX
    R.render(S, C)
    R.toneMappingExposure = e0
}
let GFXN = ["low": "낮음", "mid": "보통", "high": "높음"]; var GFXB: El? = nil
func gfxQ(_ v: String) -> Int { return ["low": 0, "mid": 1, "high": 2][v] ?? 0 }
/* 전체 그래픽 옵션: 높음 = 기존 최고 품질(자동 하향 없음) · 낮음 = 반사/광택/후광 단순화 + 렌더 해상도·그림자 해상도 축소 */
func gfxApply() {
    CKQ = gfxQ(GFX); uiMode(UIM, false); sunL.castShadow = GFX != "low"
    if P != nil {
        P.traverse { o in
            if let m = o as? Mesh { for mat in m.materials { if let sm = mat as? MeshStandardMaterial, sm.envMapIntensity != 2 { sm.envMapIntensity = [1.15, 0.7, 0.18][tod] * envK() } } }
        }
    }
    if let b = GFXB { b.textContent = "그래픽: " + (GFXN[GFX] ?? ""); b.toggle("on", GFX == "high") }
}
func gfxSet(_ v0: String, _ user: Bool) {
    let v = (v0 == "low" || v0 == "mid") ? v0 : "high"; if v == GFX { return }
    GFX = v
    switch v {
    case "low": GQ = GQT(dm: 0.5, cs: [32, 24], tr: 0.3, pr: 1, sh: 1024)
    case "mid": GQ = GQT(dm: 0.75, cs: [48, 32], tr: 0.6, pr: 1.5, sh: 2048)
    default: GQ = GQT(dm: 1, cs: [64, 40], tr: 1, pr: 2, sh: 4096)
    }
    LS.set("sim_gfx", v); CKQ = gfxQ(v); gfxApply()
    if let sl = _elRegistry["mGfx"] { sl.value = v }
    if user { toast("그래픽 " + (GFXN[v] ?? "") + " 적용 · 지형/나무 밀도는 다음 실행부터", "g") }
}
func gfxInit() {
    if GFXB != nil { return }
    let b = document.createElement("button"); b.id = "tbg"; b.title = "그래픽 단계 (낮음 → 보통 → 높음, 맵 해상도 포함)"; b.dataset["ic"] = "gauge"
    b.onclick = { _ in gfxSet(GFX == "low" ? "mid" : GFX == "mid" ? "high" : "low", true) }
    if let a = _elRegistry["tbv"] { a.before(b) } else { DOM("tb").appendChild(b) }
    GFXB = b; gfxApply()
    if let sl = _elRegistry["mGfx"] { sl.value = GFX; sl.onchange = { _ in gfxSet(sl.value, true) } }
}
func ckQual(_ on: Bool) { if CKQ < 0 { CKQ = gfxQ(GFX) } }
var CKQN_ = 0
/* 외부 시점 간이 가상 보드 (#ckb) 켜기/끄기 */
func vbInit() {
    let b = document.createElement("button"); b.id = "tbvb"; b.textContent = "가상 보드"; b.title = "외부 시점 간이 가상 보드 켜기/끄기"; b.dataset["ic"] = "gauge"; b.toggle("on", VB != 0)
    b.onclick = { _ in VB ^= 1; LS.set("sim_vb", VB != 0 ? "1" : "0"); b.toggle("on", VB != 0); toast("가상 보드 " + (VB != 0 ? "ON" : "OFF")) }
    if let a = _elRegistry["tbp"] { a.after(b) } else { DOM("tb").appendChild(b) }
    let ck = DOM("cockpit"), sp = _elRegistry["vbSpl"]
    _ = setInterval({
        if st == nil || ap == nil { return }
        let bd = document.body.style, r = ck.getBoundingClientRect(), vis = ck.style["display"] != "none" && r.height > 0
        if vis { bd.setProperty("--bh", jsNumberString(jsRound(innerHeight - r.top + 6)) + "px") } else { bd.removeProperty("--bh") }
        let S: [String: Bool] = ["wiper": WPM > 0, "ap": ap.on != 0, "lnav": ap.nav != 0, "e0": st.cut[0] == 0, "e1": st.cut[1] == 0, "fuel": st.fsys, "mute": snd.mute, "gear": st.gt != 0, "flap": st.flap > 0, "spl": st.spl > 0, "splm": st.spl > 0]
        for x in document.querySelectorAll("#ckb button") { x.toggle("on", S[x.dataset["f"] ?? ""] ?? false) }
        if let sp = sp { sp.textContent = "에어브레이크 " + String(Int(st.spl)) + "/3" }
    }, 250)
}
/// 원본은 첫 줄이 `return;` 이라 아무 것도 하지 않는다 (필름 그레인 오버레이 — 비활성).
func ckFilm(_ on: Bool) { return }
func rr(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) {
    g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath()
}
func pbtn(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ col: String, _ glow: Bool) {
    let r = Swift.min(w, h) * 0.2
    g.fillStyle = "#050607"; rr(g, x - 3, y - 3, w + 6, h + 6, r + 2); g.fill()
    g.save(); if glow { g.shadowColor = col; g.shadowBlur = 10 }; g.fillStyle = col; rr(g, x, y, w, h, r); g.fill(); g.restore()
    let gr = g.createLinearGradient(0, y, 0, y + h); gr.addColorStop(0, "rgba(255,255,255,.4)"); gr.addColorStop(0.45, "rgba(255,255,255,.04)"); gr.addColorStop(1, "rgba(0,0,0,.45)"); g.fillStyle = gr; rr(g, x, y, w, h, r); g.fill()
    g.strokeStyle = "rgba(255,255,255,.28)"; g.lineWidth = 1; rr(g, x + 1, y + 1, w - 2, h - 2, r); g.stroke()
    g.fillStyle = "rgba(255,255,255,.38)"; g.fillRect(x + w * 0.18, y + 2, w * 0.64, 1.5)
}
func tog(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ up: Bool, _ col: String) {
    g.fillStyle = "#0a0d0f"; rr(g, x - 2, y - 2, 24, 42, 4); g.fill()
    g.save(); g.shadowColor = col; g.shadowBlur = 6; g.fillStyle = col; rr(g, x + 2, y + 2, 16, 9, 2); g.fill(); g.restore()
    g.fillStyle = "rgba(255,255,255,.3)"; g.fillRect(x + 3, y + 3, 14, 2)
    let cy = y + 23; g.fillStyle = "#1b2024"; g.beginPath(); g.arc(x + 10, cy, 7, 0, 7); g.fill(); g.strokeStyle = "#5d676e"; g.lineWidth = 1.5; g.stroke()
    let ty = up ? y + 14 : y + 32, gr = g.createLinearGradient(x + 6, 0, x + 14, 0); gr.addColorStop(0, "#8c969d"); gr.addColorStop(0.45, "#f1f5f7"); gr.addColorStop(1, "#59636a")
    g.fillStyle = "rgba(0,0,0,.45)"; g.fillRect(x + 8, Swift.min(ty, cy) + 2, 6, abs(cy - ty))
    g.fillStyle = gr; g.fillRect(x + 7, Swift.min(ty, cy), 6, abs(cy - ty))
    g.beginPath(); g.arc(x + 10, ty, 4.2, 0, 7); g.fillStyle = gr; g.fill(); g.fillStyle = "rgba(255,255,255,.6)"; g.beginPath(); g.arc(x + 9, ty - 1, 1.4, 0, 7); g.fill()
}
var GLE: El? = nil; let GV = Vector3(), GP = Vector3()
var VGE: El? = nil
func ckVig(_ on: Bool) {
    if VGE == nil {
        let e = document.createElement("div"); e.style.cssText = "position:fixed;inset:0;pointer-events:none;z-index:3;display:none;background:radial-gradient(ellipse at 50% 46%,rgba(0,0,0,0) 50%,rgba(0,0,0,.55) 100%)"; document.body.appendChild(e); VGE = e
    }
    let v = on && cm == 1 && !st.dead && GFX != "low"; VGE!.style["display"] = v ? "block" : "none"; if v { VGE!.style["opacity"] = jsNumberString([0.75, 0.85, 1][tod]) }
}
func ckGlareHide() { if let g = GLE { g.style["display"] = "none" } }
func ckGlare(_ on: Bool) {
    if GLE == nil {
        let e = document.createElement("div"); e.style.cssText = "position:fixed;left:0;top:0;width:90vmin;height:90vmin;margin:-45vmin 0 0 -45vmin;border-radius:50%;pointer-events:none;z-index:4;mix-blend-mode:screen;display:none;background:radial-gradient(circle,rgba(255,250,225,.95) 0,rgba(255,236,190,.55) 9%,rgba(255,220,160,.2) 26%,rgba(255,210,140,0) 62%)"; document.body.appendChild(e); GLE = e
    }
    let g = GLE!
    if !on || cm != 1 || st.dead || GFX == "low" { g.style["display"] = "none"; return }
    _ = C.getWorldDirection(GV); let d = SUND.dot(GV), k = Swift.max(0, (d - 0.35) / 0.65); let inten = pow(k, 1.4) * [1, 0.6, 0.12][tod]
    if inten < 0.01 { g.style["display"] = "none"; return }
    GP.copy(C.position).addScaledVector(SUND, 1000).project(C); g.style["left"] = jsNumberString((GP.x * 0.5 + 0.5) * innerWidth) + "px"; g.style["top"] = jsNumberString((-GP.y * 0.5 + 0.5) * innerHeight) + "px"; g.style["opacity"] = toFixed(Swift.min(0.9, inten), 3); g.style["display"] = "block"
}
var fcu1k = 0.0
let CKB: [(Double, Double, String, String)] = [(-0.658, -0.136, "A/P", "ap"), (-0.592, -0.136, "DCT", "nav"), (-0.526, -0.136, "ALT▲", "aU"), (-0.46, -0.136, "ALT▼", "aD"), (-0.658, -0.206, "HDG-", "hL"), (-0.592, -0.206, "HDG+", "hR"), (-0.526, -0.206, "SPD▲", "sU"), (-0.46, -0.206, "SPD▼", "sD"), (-1.12, -0.136, "ENG1", "e0"), (-1.054, -0.136, "ENG2", "e1"), (-0.988, -0.136, "FUEL", "fuel"), (-0.922, -0.136, "LIGHT", "lt"), (-1.12, -0.206, "MUTE", "mt"), (-1.054, -0.206, "VIEW", "vw"), (-0.988, -0.206, "DIM", "dim"), (0.27, -0.136, "GEAR", "gr"), (0.336, -0.136, "FLAP", "fl"), (0.402, -0.136, "BRAKE", "sb"), (0.27, -0.206, "ABRK", "ab"), (0.336, -0.206, "REV", "rv"), (0.402, -0.206, "ASST", "as"), (0.27, -0.276, "TRM▲", "tU"), (0.336, -0.276, "TRM▼", "tD"), (-0.856, -0.276, "AUTO", "la"), (-0.79, -0.276, "NAV", "nl"), (-0.724, -0.276, "BCN", "bc"), (-0.658, -0.276, "STRB", "st2"), (-0.592, -0.276, "LAND", "ln"), (-0.526, -0.276, "TAXI", "tx"), (-0.724, -0.136, "LNAV", "ln2"), (0.402, -0.276, "WIPER", "wp")]
func LT(_ k: String, _ n: String) -> () -> Void { return { LSW.auto = 0; LSW[k] = Double(Int(LSW[k]) ^ 1); toast(n + (LSW[k] != 0 ? " ON" : " OFF")) } }
/// CKA[id] = [동작, 상태(켜짐 여부, 없으면 nil)]
let CKA: [String: (() -> Void, (() -> Bool)?)] = [
    "ub1": ({ APU.b1 ^= 1; toast("BAT 1 " + (APU.b1 != 0 ? "ON" : "OFF")) }, { APU.b1 != 0 }),
    "ub2": ({ APU.b2 ^= 1; toast("BAT 2 " + (APU.b2 != 0 ? "ON" : "OFF")) }, { APU.b2 != 0 }),
    "uam": ({ if !bat() { toast("BAT 1·2를 먼저 켜세요", "w"); return }; APU.am ^= 1; toast("APU MASTER " + (APU.am != 0 ? "ON" : "OFF")) }, { APU.am != 0 }),
    "ust": ({
        if APU.am == 0 { toast("APU MASTER를 먼저 켜세요", "w"); return }; if !bat() { toast("BAT를 먼저 켜세요", "w"); return }; if st.fuel <= 0 { toast("연료 없음", "w"); return }
        if APU.n >= 1 { toast("APU는 이미 가동 중"); return }; APU.as = 1; toast("APU 시동 중… 약 9초 뒤 AVAIL", "g")
    }, { APU.as != 0 || APU.n >= 1 }),
    "ubl": ({ if APU.am == 0 { toast("APU가 꺼져 있어요", "w"); return }; APU.bl ^= 1; toast("APU BLEED " + (APU.bl != 0 ? "ON" : "OFF") + (APU.bl != 0 && APU.n < 1 ? " (AVAIL 후 공급)" : "")) }, { APU.bl != 0 }),
    "ugn": ({ APU.ag ^= 1; toast("APU GEN " + (APU.ag != 0 ? "ON" : "OFF")) }, { APU.ag != 0 }),
    "uav": ({ toast(apuOk() ? "APU 가동 중 (AVAIL)" : "APU AVAIL 아님") }, { apuOk() }),
    "fh0": ({ handle(0) }, { st.cut[0] != 0 }), "fh1": ({ handle(1) }, { st.cut[1] != 0 }), "ag0": ({ bottle(0) }, { st.bot[0] < 2 }), "ag1": ({ bottle(1) }, { st.bot[1] < 2 }),
    "la": ({ LSW.auto = Double(Int(LSW.auto) ^ 1); toast("기체등 " + (LSW.auto != 0 ? "자동" : "수동")) }, { LSW.auto != 0 }),
    "nl": (LT("nav", "NAV 등"), { LSW.auto == 0 && LSW.nav != 0 }), "bc": (LT("bcn", "BEACON"), { LSW.auto == 0 && LSW.bcn != 0 }), "st2": (LT("stb", "STROBE"), { LSW.auto == 0 && LSW.stb != 0 }), "ln": (LT("lnd", "LANDING"), { LSW.auto == 0 && LSW.lnd != 0 }), "tx": (LT("txi", "TAXI"), { LSW.auto == 0 && LSW.txi != 0 }),
    "ab": ({ brk(); toast("오토브레이크 " + (st.brake != 0 ? "ON" : "OFF")) }, { st.brake != 0 }),
    "rv": ({ rev() }, { st.rev != 0 }), "as": ({ asst() }, { st.assist != 0 }), "tU": ({ trm(0.04) }, nil), "tD": ({ trm(-0.04) }, nil),
    "ap": ({ apT() }, { ap.on != 0 }), "nav": ({ apTo() }, { false }), "ln2": ({ apNavT() }, { ap.nav != 0 }), "wp": ({ wpCycle() }, { WPM > 0 }),
    "aU": ({ apAdj("a", 500) }, nil), "aD": ({ apAdj("a", -500) }, nil), "hL": ({ apAdj("h", -10) }, nil), "hR": ({ apAdj("h", 10) }, nil), "sU": ({ apAdj("s", 10) }, nil), "sD": ({ apAdj("s", -10) }, nil),
    "e0": ({ engT(0) }, { st.cut[0] == 0 }), "e1": ({ engT(1) }, { st.cut[1] == 0 }), "fuel": ({ fuelT() }, { st.fsys }),
    "lt": ({ sky() }, { tod > 0 }), "mt": ({ muteT() }, { snd.mute }), "vw": ({ LK.y = 0; LK.p = 0 }, nil),
    "gr": ({ gear() }, { st.gt != 0 }), "fl": ({ flap() }, { st.flap > 0 }), "sb": ({ spl() }, { st.spl != 0 }),
    "dim": ({ CKBI = (CKBI + 1) % 3; CKBR = [1, 0.6, 1.4][CKBI] }, { CKBR != 1 }),
]
