// ext/95-post.js 변환: 화면 후처리: HDR 렌더 → 빛 번짐(Bloom) → 톤 매핑(ACES, 기존 노출값 그대로) → 안티에일리어싱(데스크톱 SMAA / 모바일 FXAA)
/* ===== 화면 후처리 =====
 - 장면(S)을 화면에 그리는 R.render 호출만 가로채 합성기로 보낸다. 레이더·지도처럼 렌더 타깃에 그리는 호출은 그대로.
 - 데스크톱은 합성 버퍼에도 MSAA 4x 를 써서 기존 안티에일리어싱·나무 알파 커버리지를 유지하고, SMAA 로 셰이더 계단을 한 번 더 정리.
 - Bloom 문턱값은 낮/밤에 따라 바뀜(낮엔 햇빛 반사·강한 하이라이트만, 밤엔 조명등).
 - ?nopost 또는 POST.set(false) 로 끄면 예전 경로(직접 렌더)로 돌아감. 설정은 UserDefaults sim_post. */
import Foundation

final class PostT {
    var on: Bool, hi: Bool, bloom: UnrealBloomPass? = nil, aa: Pass? = nil, comp: EffectComposer? = nil, fail = 0
    var rp: RenderPass? = nil, w = 0.0, h = 0.0
    init(on: Bool, hi: Bool) { self.on = on; self.hi = hi }
    func set(_ v: Bool) { on = v; LS.set("sim_post", v ? "1" : "0") }
    func setHi(_ v: Bool) { hi = v; LS.set("sim_hipost", v ? "1" : "0"); if let c = comp { c.dispose(); comp = nil } }
}
var POST: PostT? = nil

func ext95_initPost() {
    let MOB = matchMedia("(pointer:coarse)")
    var on = !rxT("[?&]nopost", Query.search); if LS.get("sim_post") == "0" { on = false }
    var hi = LS.get("sim_hipost") == "1"; if rxT("[?&]hipost", Query.search) { hi = true }
    let P = PostT(on: on, hi: hi); POST = P
    // 기본(가벼움): 빛 번짐을 절반 해상도에서 계산(흐림 반경은 화면 기준 그대로 맞춤), 데스크톱 SMAA 생략(MSAA 4x 는 유지).
    // 고사양 모드: 예전 그대로(빛 번짐 원래 해상도 + SMAA).
    func lite(_ b: UnrealBloomPass) { b.kernelSizes = [3, 5, 7, 9, 11]; b.halfRes = true }
    let sz = Vector2()
    func make() {
        _ = R.getDrawingBufferSize(sz)
        var o = RenderTargetOptions(); o.type = HalfFloatType; o.samples = MOB ? 0 : 4; o.colorSpace = LinearSRGBColorSpace
        let rt = RenderTarget(Int(sz.x), Int(sz.y), o)
        let c = EffectComposer(R, rt); c.setPixelRatio(1); c.setSize(sz.x, sz.y)
        let rp = RenderPass(S, C); c.addPass(rp)
        let b = UnrealBloomPass(Vector2(sz.x / 2, sz.y / 2), 0.32, 0.45, 1.6); if !P.hi { lite(b) }; c.addPass(b)
        c.addPass(OutputPass())
        let aa: Pass? = MOB ? FXAAPass() : P.hi ? SMAAPass() : nil; if let aa = aa { c.addPass(aa) }
        c.setSize(sz.x, sz.y)
        P.comp = c; P.rp = rp; P.bloom = b; P.aa = aa; P.w = sz.x; P.h = sz.y
    }
    var busy = false
    R.wrapRender { _render in { scene, cam in
        if !P.on || busy || scene !== S || R.getRenderTarget() != nil || R.xr.enabled { _render(scene, cam); return }
        busy = true; defer { busy = false }
        if P.comp == nil { make() }
        _ = R.getDrawingBufferSize(sz)
        if sz.x != P.w || sz.y != P.h { P.comp!.setSize(sz.x, sz.y); P.bloom!.resolution.set(sz.x / 2, sz.y / 2); P.w = sz.x; P.h = sz.y }
        P.rp!.camera = cam; P.rp!.scene = scene
        let ni = NI; P.bloom!.threshold = 2.6 + (0.95 - 2.6) * ni; P.bloom!.strength = 0.12 + 0.26 * ni
        if ProcessInfo.processInfo.environment["FS_NOBLOOM"] != nil { P.bloom!.strength = 0 } // TEMP-NOBLOOM
        P.comp!.render()
    } }
    // 시작 메뉴: 그래픽 설정 아래에 '고사양 모드'
    func ui() -> Bool {
        guard let g = document.getElementById("mGfx") else { return false }
        guard let lb = g.closest("label"), document.getElementById("mHi") == nil else { return true }
        let L = document.createElement("label")
        L.innerHTML = "고사양 모드 (빛 번짐·계단 정리 최고 품질)<select id=\"mHi\"><option value=\"0\">끄기</option><option value=\"1\">켜기</option></select><small id=\"mHiN\" style=\"display:block;opacity:.7;font-size:11px;font-weight:400;margin-top:3px;line-height:1.35\"></small>"
        lb.after(L); let sl = L.querySelector("select")!, n = L.querySelector("small")!; sl.value = P.hi ? "1" : "0"
        func note() { n.textContent = sl.value == "1" ? "최소: Apple M4(iPad 포함) / RTX 3050급 · 권장: 각 기기의 Pro·Max 칩 (M4 Pro·Max 등) / RTX 4070급 이상" : "최소 사양: Apple M1·A15 / 인텔 Iris Xe·라데온 680M 이상 (그래픽 낮음, 30fps 기준)" }
        note()
        sl.onchange = { _ in P.setHi(sl.value == "1"); note() }
        return true
    }
    if !ui() { addEventListener("load", once: true) { _ in _ = ui() } }
    // 컨텍스트 손실 후 복구 시 버퍼 다시 만들기
    let r0 = R.onContextRestored
    R.onContextRestored = { r0?(); if let c = P.comp { c.dispose(); P.comp = nil } }
    print("[post] " + (P.on ? "ON" : "OFF") + (MOB ? " (FXAA)" : " (MSAA4+SMAA)"))
}
