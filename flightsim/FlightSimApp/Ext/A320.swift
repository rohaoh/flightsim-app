// ext/99-a320.js 변환 (1/3: 데이터·공통 그리기·PFD·ND)
/* ===== A320 계기판: 정사각 표시기 6개(DU) + A320 기호 체계 =====
 배치(조종석 정면 패널, 왼쪽→오른쪽): PFD1 · ND1 · ISIS(통합 대기계기) · E/WD(엔진·경고) · SD(시스템) · ND2 · PFD2
  (실제 A320 은 SD 가 E/WD 바로 아래(페데스탈 앞)지만 이 패널 아래쪽은 조작 버튼 줄이라 E/WD 옆에 나란히 둠)
 - PFD: 상단 FMA 5칸(추력/수직/수평/접근/AP·FD·A/THR), 속도 테이프(VLS 호박띠·VMAX 빨간 줄무늬·속도 추세 화살표·목표 속도 자홍/청록 삼각형),
        자세(하늘 파랑/땅 갈색, 롤 눈금·슬립 사다리꼴, 피치 사다리 2.5°마다, 노란 기체 기호), 고도 테이프(목표 고도 청록, 노란 고도창 롤링),
        V/S 바늘 눈금(녹색 수치), 헤딩 테이프(노란 기준선, 선택 헤딩 청록 삼각형), ILS 편차 표시(LS), 하단 QNH/STD, 마하.
 - ND: ARC 모드(전방 90°), 나침반 호(흰 눈금·숫자), 노란 기체 기호, 녹색 트랙 다이아몬드, 청록 선택 헤딩, 거리 링,
        목적지까지 자홍 경로선·공항(흰 원+이름), 다른 공항, 좌상단 GS/TAS·바람(화살표), 우상단 목적지 거리/ETA, 범위.
 - E/WD: N1 원호 게이지 2개(녹색 바늘·숫자, 호박/빨강 구역, 추력 레버 위치 청록 원), EGT 게이지, N2·FF 숫자, FOB, 플랩/슬랫 표시(S/F, CONF),
        아래 메모(T.O/LDG MEMO, 경고는 빨강/호박).
 - SD: 비행 중 CRUISE 페이지(엔진 F.USED·OIL·VIB, 객실 압력·온도), 지상 WHEEL 페이지(브레이크 온도·기어), 하단 영구 데이터(TAT/SAT/UTC/GW/CG).
 - ISIS: 작은 자세·속도·고도.
 기존 표시기(넓은 PFD 등)는 숨김만 함(삭제 아님). ?noa320 로 끄기. */
import Foundation

let A3_GRN = "#3cf03c", A3_AMB = "#ffb21a", A3_CYN = "#3ad6ff", A3_MAG = "#ff5cff", A3_WHT = "#f2f4f5", A3_RED = "#ff3a2a", A3_YEL = "#ffe23a", A3_SKY = "#2a7fd4", A3_GND = "#8a5a2b"
let A3_D2R = Double.pi / 180, A3_N = 512
final class A3DU { let c: Canvas2D, g: Canvas2DContext, t: CanvasTexture
    init() { let n = A3_N; c = Canvas2D(n * 2, n * 2); g = c.getContext("2d"); t = CanvasTexture(c); t.colorSpace = SRGBColorSpace; t.anisotropy = Int(MAXA); t.minFilter = LinearMipmapLinearFilter } }
/// window.A320
final class A320T {
    let DU: [String: A3DU] = ["pfd1": A3DU(), "nd1": A3DU(), "ewd": A3DU(), "sd": A3DU(), "nd2": A3DU(), "pfd2": A3DU(), "isis": A3DU()]
    var on = true, built: Group? = nil, fuel0: Double? = nil, bt = Double.nan, blank = false, err = false
    var ndRange: A3NDR? = nil, TG: A3TG? = nil
}
let A320 = A320T()
final class A3NDR { let r: [Double] = [10, 20, 40, 80, 160]; var i = 2; var terr = true }
let A3_NDR = A3NDR()
struct A3Data { var a: AttState, pi: Double, bk: Double, hd: Double, kt: Double, mach: Double, alt: Double, vs: Double, trk: Double, gs: Double, tas: Double, ra: Double, vls: Double, vmax: Double, m: Double, air: Bool, gpa: Double }
/* ---------- 데이터 ---------- */
func a3_data() -> A3Data {
    let a = att(), p = P.position, v = st.v, spd = Swift.max(v.length(), 0.01), alt = p.y * 3.281, rho = 1.225 * exp(-Swift.max(p.y, 0) / 8500), a0 = 340.3 - 0.0045 * Swift.min(Swift.max(p.y, 0), 11000)
    let m = EM + st.fuel + Double(Int(st.pax)) * 95, fi = Int(floor(st.fp)), fic = Swift.min(3, Swift.max(0, fi))
    let c0 = 0.2 + FL[fic] + (FL[Swift.min(3, fic + 1)] - FL[fic]) * (st.fp - Double(fi))
    let vs1g = (2 * m * 9.81 / (rho * WA * (c0 + 1.5))).squareRoot() * (rho / 1.225).squareRoot()
    let trk = jsMod(atan2(v.x, -v.z) / A3_D2R + 360, 360), gs = hypot(v.x, v.z, 0), gh = Swift.max(0, terrain(p.x, p.z)), ra = (p.y - gh - (st.gd > 0.8 ? HG : HB) + 1.5) * 3.281
    let vmaxA: [Double] = [350, 230, 200, 185, 177]; let vi = Swift.min(4, Int(jsRound(st.fp * 4 / 3))); let vmax = vmaxA[Swift.max(0, vi)] != 0 ? vmaxA[Swift.max(0, vi)] : 350
    return A3Data(a: a, pi: a.pi / A3_D2R, bk: a.bk / A3_D2R, hd: a.hd, kt: Swift.max(0, st.ias * 1.944), mach: spd / a0, alt: alt, vs: v.y * 196.85, trk: trk, gs: gs * 1.944, tas: spd * 1.944, ra: ra, vls: vs1g * 1.23 * 1.944, vmax: vmax, m: m, air: st.air, gpa: atan2(v.y, Swift.max(gs, 1)) / A3_D2R)
}
var a3_spdPrev = 0.0, a3_trend = 0.0
/* ---------- 공통 그리기: 항공 표시기 서체 + LCD 발광 ---------- */
let A3_FONT = "\"Arial Narrow\",\"Helvetica Neue\",Helvetica,Arial,sans-serif"
func a3_fnt(_ f: String) -> String {
    var s = f
    if let r = s.range(of: "\"Courier New\",monospace") ?? s.range(of: "monospace") { s.replaceSubrange(r, with: A3_FONT) }
    else if s.hasSuffix("m") { s.removeLast(); s += A3_FONT }
    if s.hasPrefix("bold ") { s = "600 " + s.dropFirst(5) }
    return s
}
func a3_T(_ g: Canvas2DContext, _ s: String?, _ x: Double, _ y: Double, _ c: String, _ f: String = "bold 22px m", _ al: String = "center") {
    guard let s = s, !s.isEmpty else { return }
    g.fillStyle = c; g.font = a3_fnt(f); g.textAlign = al; g.shadowColor = c; g.shadowBlur = 3; g.fillText(s, x, y); g.shadowBlur = 0
}
func a3_L(_ g: Canvas2DContext, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ c: String, _ w: Double = 2) {
    g.strokeStyle = c; g.lineWidth = w; g.lineCap = "round"; g.shadowColor = c; g.shadowBlur = 2.5; g.beginPath(); g.moveTo(x1, y1); g.lineTo(x2, y2); g.stroke(); g.shadowBlur = 0
}
func a3_bezel(_ g: Canvas2DContext) { g.setTransform(2, 0, 0, 2, 0, 0); g.shadowBlur = 0; g.fillStyle = "#030507"; g.fillRect(0, 0, Double(A3_N), Double(A3_N)) }
func a3_box(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: String, _ lw: Double = 2) { g.strokeStyle = c; g.lineWidth = lw; g.shadowColor = c; g.shadowBlur = 2.5; g.strokeRect(x, y, w, h); g.shadowBlur = 0 }
func a3_tri(_ g: Canvas2DContext, _ pts: [Double], _ c: String) {
    g.fillStyle = c; g.shadowColor = c; g.shadowBlur = 2; g.beginPath(); g.moveTo(pts[0], pts[1])
    var i = 2; while i < pts.count { g.lineTo(pts[i], pts[i + 1]); i += 2 }
    g.closePath(); g.fill(); g.shadowBlur = 0
}
func a3_tape(_ g: Canvas2DContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
    let gr = g.createLinearGradient(x, 0, x + w, 0); gr.addColorStop(0, "#4f565d"); gr.addColorStop(0.5, "#5d646b"); gr.addColorStop(1, "#4f565d"); g.fillStyle = gr; g.fillRect(x, y, w, h)
}
private func s0(_ x: Double) -> String { return jsNumberString(x) }
private func p3(_ x: Double) -> String { return padStart(jsNumberString(x), 3, "0") }
/* ---------- PFD ---------- */
func a3_fma(_ g: Canvas2DContext, _ d: A3Data) {
    let cols: [Double] = [0, 100, 200, 304, 408, 512]; for i in 1..<5 { a3_L(g, cols[i], 8, cols[i], 62, "#9aa1a7", 1.6) }
    let apOn = ap.on != 0, noAt = ap.noAt != 0, appr = ap.appr != 0, vsOn = ap.vsOn != 0, nav = ap.nav != 0
    let thr = (!apOn || noAt) ? (st.thr > 0.95 ? "MAN TOGA" : "") : (d.air ? "SPEED" : "")
    let ver = apOn ? (appr ? "G/S" : vsOn ? "V/S" : abs(ap.altT * 3.281 - d.alt) < 120 ? "ALT" : (ap.altT * 3.281 > d.alt ? "OP CLB" : "OP DES")) : ""
    let lat = apOn ? (appr ? "LOC" : nav ? "NAV" : "HDG") : ""
    if !thr.isEmpty { a3_T(g, thr, 50, 30, thr == "MAN TOGA" ? A3_WHT : A3_GRN, "bold 19px m"); if thr == "MAN TOGA" { a3_box(g, 6, 12, 88, 26, A3_WHT, 1.5) } }
    a3_T(g, ver, 150, 30, A3_GRN, "bold 19px m"); if apOn && vsOn && !appr { a3_T(g, (ap.vsSel > 0 ? "+" : "") + jsNumberString(jsRound(ap.vsSel * 196.85 / 100) * 100), 150, 54, A3_CYN, "bold 17px m") }
    if apOn && !appr && !vsOn && abs(ap.altT * 3.281 - d.alt) >= 120 { a3_T(g, "ALT", 150, 54, A3_CYN, "bold 17px m") }
    a3_T(g, lat, 252, 30, A3_GRN, "bold 19px m"); if apOn && !nav && !appr { a3_T(g, "NAV", 252, 54, A3_CYN, "bold 17px m") }
    if appr { a3_T(g, "CAT 3", 356, 28, A3_WHT, "bold 17px m"); a3_T(g, "DUAL", 356, 50, A3_WHT, "bold 17px m") }
    a3_T(g, apOn ? "AP1" : "", 460, 24, A3_WHT, "bold 18px m"); a3_T(g, "1 FD 2", 460, 44, A3_WHT, "bold 16px m"); a3_T(g, apOn && !noAt ? "A/THR" : "", 460, 63, A3_WHT, "bold 16px m")
}
func a3_attClip(_ g: Canvas2DContext) {
    let x0 = 104.0, x1 = 372.0, y0 = 94.0, y1 = 392.0
    g.beginPath(); g.moveTo(x0, y0 + 26); g.quadraticCurveTo((x0 + x1) / 2, y0 - 26, x1, y0 + 26); g.lineTo(x1, y1 - 26); g.quadraticCurveTo((x0 + x1) / 2, y1 + 26, x0, y1 - 26); g.closePath()
}
func a3_pfd(_ g: Canvas2DContext, _ d: A3Data) {
    a3_bezel(g); a3_fma(g, d)
    let apOn = ap.on != 0, appr = ap.appr != 0, nav = ap.nav != 0
    let cx = 238.0, cy = 243.0, ppd = 5.6, R = 150.0
    // 자세 구(球)
    g.save(); a3_attClip(g); g.clip(); g.translate(cx, cy); g.rotate(-d.bk * A3_D2R); let off = d.pi * ppd
    var gr = g.createLinearGradient(0, -500 + off, 0, off); gr.addColorStop(0, "#0b4fa8"); gr.addColorStop(1, "#2f8ce6"); g.fillStyle = gr; g.fillRect(-500, -900 + off, 1000, 900)
    gr = g.createLinearGradient(0, off, 0, off + 420); gr.addColorStop(0, "#8a5427"); gr.addColorStop(1, "#5a3414"); g.fillStyle = gr; g.fillRect(-500, off, 1000, 900)
    a3_L(g, -500, off, 500, off, A3_WHT, 2.4)
    // 수평선 위 헤딩 눈금
    var hh = -30.0; while hh <= 30 { let x = hh * 5.6; a3_L(g, x, off, x, off + 7, A3_WHT, 1.6); hh += 10 }
    // 피치 사다리(가운데 창 안만)
    g.save(); g.beginPath(); g.arc(0, 0, 118, 0, 7); g.clip()
    var k = -40.0
    while k <= 40 {
        defer { k += 2.5 }
        if k == 0 { continue }; let y = off - k * ppd; if abs(y) > 140 { continue }
        let w = jsMod(k, 10) == 0 ? 72.0 : jsMod(k, 5) == 0 ? 40.0 : 18.0; a3_L(g, -w / 2, y, w / 2, y, A3_WHT, 2)
        if jsMod(k, 10) == 0 { a3_T(g, s0(abs(k)), -w / 2 - 17, y + 7, A3_WHT, "bold 17px m"); a3_T(g, s0(abs(k)), w / 2 + 17, y + 7, A3_WHT, "bold 17px m") }
    }
    g.restore(); g.restore()
    // 롤 눈금(고정)
    g.save(); g.translate(cx, cy); let RR = 128.0
    for r in [-45.0, -30, -20, -10, 10, 20, 30, 45] { let q = (r - 90) * A3_D2R, r1 = RR + (abs(r) >= 30 ? 18 : 11); a3_L(g, cos(q) * RR, sin(q) * RR, cos(q) * r1, sin(q) * r1, A3_WHT, 2.4) }
    a3_tri(g, [0, -RR - 1, -9, -RR - 15, 9, -RR - 15], A3_YEL)
    for s in [-1.0, 1.0] { let q = (s * 67 - 90) * A3_D2R; for o in [-3.0, 3.0] { let qq = q + o * 0.005; a3_L(g, cos(qq) * (RR + 3), sin(qq) * (RR + 3), cos(qq) * (RR + 13), sin(qq) * (RR + 13), A3_GRN, 2) } }
    // 롤 지시 + 슬립
    g.rotate(-d.bk * A3_D2R); a3_tri(g, [0, -RR + 2, -10, -RR + 16, 10, -RR + 16], A3_YEL); let sl = cl(st.wy * 90, -16, 16); g.fillStyle = A3_YEL; g.fillRect(-11 + sl, -RR + 19, 22, 6)
    g.restore()
    // FD 바(녹색) - AP 사용 중
    if apOn {
        let fv = cl(((ap.altT * 3.281 - d.alt) / 400) * -12, -40, 40), fh = cl((jsMod((ap.hdgT - d.hd) + 540, 360) - 180) * 1.6, -40, 40)
        a3_L(g, cx - 60, cy + fv, cx + 60, cy + fv, A3_GRN, 3); a3_L(g, cx + fh, cy - 60, cx + fh, cy + 60, A3_GRN, 3)
    }
    // 기체 기호
    g.lineJoin = "miter"
    for s in [-1.0, 1.0] {
        let xa = s > 0 ? cx + 48 : cx - 108; g.fillStyle = "#000"; g.fillRect(xa, cy - 5, 60, 10); g.fillRect(s > 0 ? cx + 48 : cx - 56, cy - 5, 8, 24)
        g.strokeStyle = A3_YEL; g.lineWidth = 2.6; g.shadowColor = A3_YEL; g.shadowBlur = 2; g.strokeRect(xa, cy - 5, 60, 10); g.strokeRect(s > 0 ? cx + 48 : cx - 56, cy + 5, 8, 14); g.shadowBlur = 0
    }
    g.fillStyle = "#000"; g.fillRect(cx - 5, cy - 5, 10, 10); g.strokeStyle = A3_YEL; g.lineWidth = 2.6; g.strokeRect(cx - 5, cy - 5, 10, 10)
    // ILS 편차
    if appr && st.tgt >= 0 && st.tgt < RW.count {
        let q = ils()
        if q.d > 0 && q.d < 25000 {
            let lo = cl(-q.x / (q.rw.w * 0.9), -1.2, 1.2), gs = cl((q.h - q.gs) / 50, -1.2, 1.2)
            for k in [-2.0, -1, 1, 2] { g.strokeStyle = A3_WHT; g.lineWidth = 2; g.beginPath(); g.arc(cx + k * 42, cy + 136, 4, 0, 7); g.stroke(); g.beginPath(); g.arc(cx + 146, cy + k * 42, 4, 0, 7); g.stroke() }
            a3_tri(g, [cx + lo * 84, cy + 128, cx + lo * 84 + 8, cy + 136, cx + lo * 84, cy + 144, cx + lo * 84 - 8, cy + 136], A3_MAG); a3_tri(g, [cx + 146, cy + gs * 84 - 8, cx + 154, cy + gs * 84, cx + 146, cy + gs * 84 + 8, cx + 138, cy + gs * 84], A3_MAG)
            a3_T(g, "ILS", 22, 440, A3_MAG, "bold 16px m", "left"); a3_T(g, q.rw.sn, 22, 460, A3_MAG, "bold 16px m", "left"); a3_T(g, toFixed(q.d / 1852, 1) + "NM", 22, 480, A3_MAG, "bold 16px m", "left")
        }
    }
    // 전파고도
    if d.air && d.ra < 2500 { a3_T(g, s0(d.ra < 50 ? jsRound(d.ra) : jsRound(d.ra / 10) * 10), cx, cy + 118, d.ra < 400 ? A3_AMB : A3_GRN, "bold 26px m") }
    // ===== 속도 테이프 =====
    let sx = 22.0, sw = 70.0, sy0 = 96.0, sh = 294.0, kpp = 4.4; a3_tape(g, sx, sy0, sw, sh)
    g.save(); g.beginPath(); g.rect(sx, sy0, sw + 20, sh); g.clip()
    var s = floor((d.kt - 40) / 5) * 5
    while s <= d.kt + 40 {
        defer { s += 5 }
        if s < 30 { continue }; let y = cy - (s - d.kt) * kpp; a3_L(g, sx + sw - (jsMod(s, 10) != 0 ? 7 : 13), y, sx + sw, y, A3_WHT, 2)
        if jsMod(s, 20) == 0 { a3_T(g, padStart(s0(s), 3, "0"), sx + sw - 18, y + 7, A3_WHT, "bold 20px m", "right") }
    }
    if d.air {
        let yv = cy - (d.vls - d.kt) * kpp; g.fillStyle = A3_AMB; g.fillRect(sx + sw - 3, yv, 3, sy0 + sh - yv)
        let ym = cy - (d.vmax - d.kt) * kpp; var y = ym
        while y > sy0 - 12 { g.fillStyle = A3_RED; g.fillRect(sx + sw - 7, y - 7, 7, 7); g.fillStyle = "#000"; g.fillRect(sx + sw - 7, y - 14, 7, 7); y -= 14 }
    }
    if apOn { let tgs = ap.spdT * 1.944; if tgs != 0 { let y = cl(cy - (tgs - d.kt) * kpp, sy0 + 4, sy0 + sh - 4); a3_tri(g, [sx + sw + 2, y, sx + sw + 16, y - 9, sx + sw + 16, y + 9], A3_MAG) } }
    g.restore()
    a3_trend += ((d.kt - a3_spdPrev) * 30 * 10 - a3_trend) * 0.08; a3_spdPrev = d.kt
    if abs(a3_trend) > 2 {
        let y2 = cy - cl(a3_trend, -70, 70) * kpp; a3_L(g, sx + sw + 8, cy, sx + sw + 8, y2, A3_YEL, 2.6); let sg = jsSign(a3_trend)
        a3_tri(g, [sx + sw + 8, y2 - sg * 2, sx + sw + 2, y2 + sg * 10, sx + sw + 14, y2 + sg * 10], A3_YEL)
    }
    a3_L(g, sx - 8, cy, sx + sw + 8, cy, A3_YEL, 3.6); a3_tri(g, [sx + sw + 4, cy, sx + sw + 18, cy - 8, sx + sw + 18, cy + 8], A3_YEL)
    if d.air && d.mach > 0.45 { a3_T(g, "." + String(padStart(s0(jsRound(d.mach * 1000)), 3, "0").prefix(2)), sx + sw / 2, sy0 + sh + 30, A3_GRN, "bold 22px m") }
    // ===== 고도 테이프 =====
    let ax = 388.0, aw = 60.0, fpp = 0.46; a3_tape(g, ax, sy0, aw, sh)
    g.save(); g.beginPath(); g.rect(ax - 16, sy0, aw + 20, sh); g.clip()
    var h = floor((d.alt - 400) / 100) * 100
    while h <= d.alt + 400 {
        defer { h += 100 }
        let y = cy - (h - d.alt) * fpp; a3_L(g, ax, y, ax + (jsMod(h, 500) != 0 ? 8 : 14), y, A3_WHT, 2)
        if jsMod(h, 500) == 0 { a3_T(g, padStart(s0(jsRound(h / 100)), 3, "0"), ax + aw - 4, y + 7, A3_WHT, "bold 20px m", "right") }
    }
    if d.air { let gy = cy + d.ra * fpp; if gy < sy0 + sh { g.fillStyle = "rgba(255,58,42,.85)"; g.fillRect(ax + aw - 8, gy, 8, sy0 + sh - gy) } }
    var atV: Double? = nil
    if apOn { let at = ap.altT * 3.281; atV = at; let y = cl(cy - (at - d.alt) * fpp, sy0 + 14, sy0 + sh - 14); a3_box(g, ax + 2, y - 14, 22, 28, A3_CYN, 2.4) }
    g.restore(); if let at = atV { a3_T(g, s0(jsRound(at / 100) * 100), ax + aw / 2, sy0 - 6, A3_CYN, "bold 20px m") }
    // 고도창 + 굴러가는 끝 두 자리
    let ah = Swift.max(0, d.alt); g.fillStyle = "#000"; g.fillRect(ax - 6, cy - 22, aw + 4, 44); g.fillRect(ax + aw - 4, cy - 38, 34, 76)
    a3_T(g, padStart(s0(floor(ah / 100)), 3, "0"), ax + aw - 6, cy + 10, A3_GRN, "bold 28px m", "right")
    g.save(); g.beginPath(); g.rect(ax + aw - 4, cy - 38, 34, 76); g.clip(); let f20 = jsMod(ah, 100) / 20, base = floor(f20)
    for k in -2...2 { let v = jsMod((base + Double(k)) * 20 + 100, 100), y = cy + 8 - (Double(k) - (f20 - base)) * 26; a3_T(g, padStart(s0(v), 2, "0"), ax + aw + 13, y, A3_GRN, "bold 22px m") }
    g.restore()
    a3_box(g, ax - 6, cy - 22, aw + 4, 44, A3_YEL, 2.6); a3_box(g, ax + aw - 4, cy - 38, 34, 76, A3_YEL, 2.6)
    // ===== V/S =====
    let vx = 481.0; g.fillStyle = "#4f565d"; g.beginPath(); g.moveTo(vx, sy0 + 30); g.lineTo(vx + 30, sy0 + 70); g.lineTo(vx + 30, sy0 + sh - 70); g.lineTo(vx, sy0 + sh - 30); g.closePath(); g.fill()
    func vsy(_ v: Double) -> Double { return cy - jsSign(v) * Swift.min(118, (1 - exp(-abs(v) / 1600)) * 150) }
    for k in [-6.0, -2, -1, 1, 2, 6] { let y = vsy(k * 1000); a3_L(g, vx, y, vx + (abs(k) == 1 ? 8 : 12), y, A3_WHT, 2); a3_T(g, s0(abs(k)), vx + 20, y + 6, A3_WHT, "bold 15px m") }
    a3_L(g, vx, cy, vx + 14, cy, A3_YEL, 3)
    let vy = vsy(d.vs); a3_L(g, vx + 60, cy, vx + 4, vy, abs(d.vs) > 6000 ? A3_AMB : A3_GRN, 3.4)
    if abs(d.vs) > 200 { g.fillStyle = "#000"; let by = vy + (d.vs > 0 ? -30 : 8); g.fillRect(vx + 4, by, 30, 22); a3_T(g, padStart(s0(jsRound(abs(d.vs) / 100)), 2, "0"), vx + 19, by + 18, A3_GRN, "bold 18px m") }
    // ===== 헤딩 테이프 =====
    let hy = 402.0, hw = 250.0; a3_tape(g, cx - hw / 2, hy, hw, 40); g.save(); g.beginPath(); g.rect(cx - hw / 2, hy, hw, 40); g.clip()
    var hv = floor(d.hd / 5) * 5 - 30
    while hv <= d.hd + 30 {
        defer { hv += 5 }
        let x = cx + (hv - d.hd) * 5.6, h2 = jsMod(jsMod(hv, 360) + 360, 360); a3_L(g, x, hy, x, hy + (jsMod(hv, 10) == 0 ? 12 : 7), A3_WHT, 2)
        if jsMod(h2, 10) == 0 { a3_T(g, s0(h2 / 10), x, hy + 33, A3_WHT, (jsMod(h2, 30) == 0 ? "bold 22px" : "bold 17px") + " m") }
    }
    if apOn && !nav { let x = cx + (jsMod((ap.hdgT - d.hd) + 540, 360) - 180) * 5.6; a3_tri(g, [x, hy, x - 9, hy - 1 + 14, x + 9, hy - 1 + 14], A3_CYN) }
    do {
        let x = cx + (jsMod((d.trk - d.hd) + 540, 360) - 180) * 5.6
        if d.gs > 30 && abs(x - cx) < hw / 2 - 5 { g.strokeStyle = A3_GRN; g.lineWidth = 2.4; g.beginPath(); g.moveTo(x, hy + 2); g.lineTo(x + 7, hy + 11); g.lineTo(x, hy + 20); g.lineTo(x - 7, hy + 11); g.closePath(); g.stroke() }
    }
    g.restore(); a3_L(g, cx, hy - 16, cx, hy + 18, A3_YEL, 3.6)
    // 기압
    g.fillStyle = "#000"; g.fillRect(ax - 2, sy0 + sh + 14, 64, 26); a3_box(g, ax - 2, sy0 + sh + 14, 64, 26, A3_YEL, 2); a3_T(g, "STD", ax + 30, sy0 + sh + 34, A3_CYN, "bold 20px m")
    if st.stall { a3_T(g, "STALL", cx, cy + 70, A3_RED, "bold 28px m") }
}
/* ---------- ND ---------- */
// EGPWS 지형 표시(TERR ON ND): 기체 기준 격자를 좌우로 훑으며(실기처럼 스윕) 높이를 표본 → 점 밀도/색으로
final class A3TG { let nx = 104, ny = 52; var h: [Float]; var col = 0, dir = 1; var key = ""; let c: Canvas2D; let g: Canvas2DContext; var mx = -1e4, mn = 1e4, peak = false
    init() { h = [Float](repeating: -1e4, count: 104 * 52); c = Canvas2D(1320, 660); g = c.getContext("2d") } }
let A3_TG = A3TG()
func a3_terrSweep(_ d: A3Data) {
    let TG = A3_TG, NDR = A3_NDR
    let cx = 330.0, cy = 330.0, R = 330.0, rng = NDR.r[NDR.i] * 1852, pxm = R / rng, h = d.hd * A3_D2R, p = P.position, key = String(NDR.i)
    if key != TG.key { TG.key = key; for i in 0..<TG.h.count { TG.h[i] = -1e4 }; TG.col = 0; TG.dir = 1; TG.g.clearRect(0, 0, 1320, 660) }
    let fx = sin(h), fz = -cos(h), rx = cos(h), rz = sin(h), cw = 660 / Double(TG.nx), ch = 330 / Double(TG.ny), alt = d.alt, gd = st.gd > 0.5
    for _ in 0..<2 {
        let i = TG.col; var mx = -1e4, mn = 1e4
        for j in 0..<TG.ny {
            let sx = (Double(i) + 0.5) * cw, sy = (Double(j) + 0.5) * ch, r = (sx - cx) / pxm, f = (cy - sy) / pxm
            if (sx - cx) * (sx - cx) + (sy - cy) * (sy - cy) > R * R { TG.h[j * TG.nx + i] = -1e4; continue }
            let e = terrain(p.x + r * rx + f * fx, p.z + r * rz + f * fz) * 3.281; TG.h[j * TG.nx + i] = Float(e); if e > mx { mx = e }; if e < mn { mn = e }
        }
        // 이 열을 다시 칠함
        let g = TG.g; g.setTransform(2, 0, 0, 2, 0, 0); g.clearRect(Double(i) * cw, 0, cw + 0.5, 330)
        for j in 0..<TG.ny {
            let e = Double(TG.h[j * TG.nx + i]); if e <= 0 { continue }; let rel = e - alt; var c: String? = nil; var dn = 0.0
            if rel > 2000 { c = "#ff2a1a"; dn = 0.5 } else if rel > 1000 { c = "#ffd21a"; dn = 0.5 } else if rel > (gd ? -250 : -500) { c = "#ffd21a"; dn = 0.25 } else if rel > -1000 { c = "#2fd22f"; dn = 0.5 } else if rel > -2000 { c = "#2fd22f"; dn = 0.16 }
            else if TG.peak && TG.mx > 0 { let k = e / TG.mx; if k > 0.75 { c = "#2fd22f"; dn = 0.55 } else if k > 0.4 { c = "#2fd22f"; dn = 0.3 } else if k > 0.12 { c = "#2fd22f"; dn = 0.12 } }
            guard let cc = c else { continue }; g.fillStyle = cc
            for a in 0..<3 { for b in 0..<3 {
                let hs = jsMod(abs(sin((Double(i) * 7.3 + Double(a) * 3.1) * 12.9898 + (Double(j) * 5.7 + Double(b) * 2.3) * 78.233) * 43758.5), 1)
                if hs < dn * 1.25 { g.fillRect(Double(i) * cw + (Double(a) + 0.5) * cw / 3 - 1.1, Double(j) * ch + (Double(b) + 0.5) * ch / 3 - 1.1, 2.2, 2.2) }
            } }
        }
        TG.col += TG.dir
        if TG.col >= TG.nx || TG.col < 0 {
            TG.dir *= -1; TG.col += TG.dir
            // 스윕 끝: 최고/최저 갱신, 위험 지형이 없으면 PEAKS 모드
            var M = -1e4, m = 1e4, hz = false
            for ef in TG.h { let e = Double(ef); if e <= -1e4 { continue }; if e > M { M = e }; if e < m { m = e }; if e - alt > -2000 { hz = true } }
            TG.mx = M; TG.mn = m; TG.peak = !hz
        }
    }
}
func a3_utcHM(_ ms: Double) -> (Int, Int) {
    var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
    let c = cal.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: ms / 1000)); return (c.hour ?? 0, c.minute ?? 0)
}
func a3_nd(_ g: Canvas2DContext, _ d: A3Data) {
    a3_bezel(g); let TG = A3_TG, NDR = A3_NDR; let N = Double(A3_N)
    let apOn = ap.on != 0, nav = ap.nav != 0
    let cx = 256.0, cy = 420.0, R = 330.0, rng = NDR.r[NDR.i] * 1852, pxm = R / rng, hd = d.hd, p = P.position
    func fwd(_ x: Double, _ z: Double) -> (Double, Double) {
        let dx = x - p.x, dz = z - p.z, h = hd * A3_D2R, fx = sin(h), fz = -cos(h), rx = cos(h), rz = sin(h)
        return (cx + (dx * rx + dz * rz) * pxm, cy - (dx * fx + dz * fz) * pxm)
    }
    g.save(); g.beginPath(); g.arc(cx, cy, R, Double.pi, 2 * Double.pi); g.lineTo(cx + R, N); g.lineTo(cx - R, N); g.closePath(); g.clip()
    // 지형
    if NDR.terr { g.drawImage(TG.c, 0, 0, 1320, 660, cx - R, cy - R, R * 2, R) }
    // 거리 링 1/4·1/2·3/4 (흰 점선)
    g.setLineDash([3, 7]); for k in [0.25, 0.5, 0.75] { g.strokeStyle = "rgba(242,244,245,.85)"; g.lineWidth = 1.6; g.beginPath(); g.arc(cx, cy, R * k, Double.pi * 1.08, Double.pi * 1.92); g.stroke() }; g.setLineDash([])
    // 다른 공항(자홍 별) + 활주로
    for i in 0..<RW.count {
        let r = RW[i]; let (x, y) = fwd(r.x, r.z); if x < -60 || x > N + 60 || y < -60 || y > N + 60 { continue }; let dst = i == st.tgt
        let (x1, y1) = fwd(r.x, r.z - r.len / 2), (x2, y2) = fwd(r.x, r.z + r.len / 2)
        if dst || hypot(x2 - x1, y2 - y1, 0) > 14 {
            let nx = -(y2 - y1), ny = x2 - x1, l = hypot(nx, ny, 0) != 0 ? hypot(nx, ny, 0) : 1, o = Swift.max(2.2, (r.w != 0 ? r.w : 60) * pxm * 0.5)
            g.strokeStyle = A3_WHT; g.lineWidth = 1.8; g.shadowColor = A3_WHT; g.shadowBlur = 2; g.beginPath(); g.moveTo(x1 + nx / l * o, y1 + ny / l * o); g.lineTo(x2 + nx / l * o, y2 + ny / l * o); g.lineTo(x2 - nx / l * o, y2 - ny / l * o); g.lineTo(x1 - nx / l * o, y1 - ny / l * o); g.closePath(); g.stroke(); g.shadowBlur = 0
        } else {
            g.strokeStyle = A3_MAG; g.lineWidth = 2.2
            for k in 0..<4 { let q = Double(k) * Double.pi / 4; a3_L(g, x - cos(q) * 8, y - sin(q) * 8, x + cos(q) * 8, y + sin(q) * 8, A3_MAG, 2.2) }
        }
        a3_T(g, r.sn, x + 14, y - 10, dst ? A3_WHT : A3_MAG, "bold 15px m", "left")
    }
    // 비행 계획: 기체 → 목적지 활주로 진입점(녹색 실선), 목적지(흰 글자)
    if st.tgt >= 0 && st.tgt < RW.count {
        let r = RW[st.tgt]; let ez = r.z + r.len / 2 * (p.z > r.z ? 1 : -1), fz = ez + (p.z > r.z ? 1.0 : -1.0) * 9000; let (a1, b1) = fwd(r.x, fz), (a2, b2) = fwd(r.x, ez)
        a3_L(g, cx, cy, a1, b1, A3_GRN, 2.6); a3_L(g, a1, b1, a2, b2, A3_GRN, 2.6); g.strokeStyle = A3_GRN; g.lineWidth = 2; g.beginPath(); g.moveTo(a1, b1 - 7); g.lineTo(a1 + 7, b1); g.lineTo(a1, b1 + 7); g.lineTo(a1 - 7, b1); g.closePath(); g.stroke(); a3_T(g, "FF" + String(r.sn.prefix(3)), a1 + 12, b1 + 5, A3_WHT, "bold 15px m", "left")
    }
    g.restore()
    a3_T(g, s0(NDR.r[NDR.i] / 2), cx - R * 0.5 * 0.83 - 12, cy - R * 0.5 * 0.55, A3_CYN, "bold 15px m"); a3_T(g, s0(NDR.r[NDR.i] * 3 / 4), cx - R * 0.75 * 0.83 - 12, cy - R * 0.75 * 0.55, A3_CYN, "bold 15px m")
    // 나침반 호
    g.strokeStyle = A3_WHT; g.lineWidth = 2.5; g.shadowColor = A3_WHT; g.shadowBlur = 2; g.beginPath(); g.arc(cx, cy, R, Double.pi * 1.2, Double.pi * 1.8); g.stroke(); g.shadowBlur = 0
    var h = ceil((hd - 55) / 5) * 5
    while h <= hd + 55 {
        defer { h += 5 }
        let q = (h - hd - 90) * A3_D2R, l = jsMod(h, 10) == 0 ? 16.0 : 9.0; if abs(h - hd) > 54 { continue }
        a3_L(g, cx + cos(q) * R, cy + sin(q) * R, cx + cos(q) * (R - l), cy + sin(q) * (R - l), A3_WHT, 2)
        let hh = jsMod(jsMod(h, 360) + 360, 360)
        if jsMod(hh, 10) == 0 { g.save(); g.translate(cx + cos(q) * (R - 30), cy + sin(q) * (R - 30)); g.rotate(q + Double.pi / 2); a3_T(g, s0(hh / 10), 0, 8, A3_WHT, jsMod(hh, 30) == 0 ? "bold 22px m" : "bold 16px m"); g.restore() }
    }
    // 기준선/트랙/선택 헤딩
    a3_L(g, cx, cy - R - 22, cx, cy - R + 2, A3_YEL, 4)
    do {
        let q = (d.trk - hd - 90) * A3_D2R
        if d.gs > 30 { g.save(); g.translate(cx + cos(q) * (R - 2), cy + sin(q) * (R - 2)); g.rotate(q + Double.pi / 2); g.strokeStyle = A3_GRN; g.lineWidth = 2.5; g.shadowColor = A3_GRN; g.shadowBlur = 2; g.beginPath(); g.moveTo(0, -9); g.lineTo(6, 0); g.lineTo(0, 9); g.lineTo(-6, 0); g.closePath(); g.stroke(); g.restore() }
    }
    if apOn && !nav { let q = (jsMod((ap.hdgT - hd) + 540, 360) - 180 - 90) * A3_D2R; g.save(); g.translate(cx + cos(q) * (R + 4), cy + sin(q) * (R + 4)); g.rotate(q + Double.pi / 2); a3_tri(g, [0, 0, -9, -14, 9, -14], A3_CYN); g.restore() }
    // 기체 기호(노랑)
    a3_L(g, cx, cy - 28, cx, cy + 22, A3_YEL, 4.4); a3_L(g, cx - 26, cy - 9, cx + 26, cy - 9, A3_YEL, 4.4); a3_L(g, cx - 10, cy + 16, cx + 10, cy + 16, A3_YEL, 4)
    // 좌상단 GS/TAS/바람
    a3_T(g, "GS", 8, 26, A3_WHT, "bold 15px m", "left"); a3_T(g, s0(jsRound(d.gs)), 36, 26, A3_GRN, "bold 20px m", "left"); a3_T(g, "TAS", 84, 26, A3_WHT, "bold 15px m", "left"); a3_T(g, s0(jsRound(d.tas)), 118, 26, A3_GRN, "bold 20px m", "left")
    if let wx = WX {
        let W = Vector3(); _ = wx.vec(W, p, performanceNow() / 1000, 500, 1); let ws = hypot(W.x, W.z, 0) * 1.944, wf = jsMod(atan2(-W.x, W.z) / A3_D2R + 360, 360)
        a3_T(g, padStart(s0(jsRound(wf)), 3, "0") + "/" + s0(jsRound(ws)), 8, 50, A3_GRN, "bold 18px m", "left")
        if ws > 2 { let q = (wf + 180 - hd) * A3_D2R; g.save(); g.translate(24, 84); g.rotate(q); a3_L(g, 0, -16, 0, 16, A3_GRN, 3); a3_tri(g, [0, 18, -6, 7, 6, 7], A3_GRN); g.restore() }
    }
    // 우상단 TO 지점
    if st.tgt >= 0 && st.tgt < RW.count {
        let r = RW[st.tgt], dn = hypot(r.x - p.x, r.z - p.z, 0) / 1852, br = jsMod((atan2(r.x - p.x, -(r.z - p.z)) / A3_D2R) + 360, 360)
        a3_T(g, r.sn, N - 96, 26, A3_WHT, "bold 18px m", "right"); a3_T(g, padStart(s0(jsRound(br)), 3, "0") + "°", N - 8, 26, A3_GRN, "bold 18px m", "right"); a3_T(g, toFixed(dn, dn < 10 ? 1 : 0), N - 34, 50, A3_GRN, "bold 20px m", "right"); a3_T(g, "NM", N - 8, 50, A3_CYN, "bold 14px m", "right")
        if d.gs > 40 { let mn = dn / d.gs * 60; let (hh, mm) = a3_utcHM(dateNow() + mn * 60000); a3_T(g, padStart(String(hh), 2, "0") + ":" + padStart(String(mm), 2, "0"), N - 8, 74, A3_GRN, "bold 18px m", "right") }
    }
    // 하단: 지형 표시 상태(청록 TERR), PEAKS 최고/최저 고도
    if NDR.terr {
        a3_T(g, "TERR", N - 8, N - 44, A3_CYN, "bold 16px m", "right")
        if TG.peak && TG.mx > 0 { a3_T(g, padStart(s0(jsRound(TG.mx / 100)), 3, "0"), N - 8, N - 24, A3_GRN, "bold 16px m", "right"); a3_T(g, padStart(s0(Swift.max(0, jsRound(TG.mn / 100))), 3, "0"), N - 8, N - 6, A3_GRN, "bold 16px m", "right") }
    }
    a3_T(g, "VOR1", 8, N - 30, A3_WHT, "bold 15px m", "left"); a3_T(g, "---", 8, N - 10, A3_GRN, "bold 15px m", "left")
}
