// js/ext/78-texktx.js : 텍스처 KTX2(Basis) 압축
/* ===== 텍스처 KTX2(Basis) 압축 =====
 이 시뮬레이터의 텍스처는 전부 실행 중 캔버스로 그려진다(파일 없음). 그대로면 RGBA 8비트(픽셀당 4바이트)로 GPU 에 올라간다.
 - 미리 구운 KTX2(assets/tex 아래 ktx2 파일)가 있으면 같은 텍스처 객체를 그 자리에서 압축 텍스처로 바꾼다(GPU 가 지원하는 BC7/ASTC/ETC2 로 변환, 대략 픽셀당 1바이트).
   재질 참조는 그대로라 기존 코드 수정 없음. 만든 위치(파일:줄:열#순번)+크기+내용 지문(16x16)이 모두 맞을 때만 바꾼다.
 - 게임 코드가 나중에 그 캔버스를 다시 그려 needsUpdate 하면 즉시 원래 캔버스 텍스처로 되돌린다(계기판처럼 바뀌는 텍스처는 애초에 굽지 않음).
 - 굽기(개발용): 로컬에서 TEXKTX.bake() → 바뀌지 않는 텍스처를 PNG 로 보내고, tools 의 texenc 로 KTX2 생성.
 ?notexktx 로 끄기.
 (만든 위치 키는 Swift 소스의 파일:줄:열 이다 — 네이티브용 manifest 는 bake 로 새로 만든다) */
import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

final class TexKtxT { var swapped = 0, reverted = 0, skipped = 0, miss = 0, bytesRaw = 0, ready = false }
let TEXKTX = TexKtxT()

private final class TexKeep {
    let canvas: Canvas2D?, image: ImageData?, flipY: Bool, generateMipmaps: Bool, format: Int, type: Int, premultiplyAlpha: Bool, minFilter: Int
    init(_ t: Texture) { canvas = t.canvas; image = t.image; flipY = t.flipY; generateMipmaps = t.generateMipmaps; format = t.format; type = t.type; premultiplyAlpha = t.premultiplyAlpha; minFilter = t.minFilter }
}
private struct TexManEntry { var f: String, w: Int, h: Int, fp: [Int]?, srgb: Int, flipY: Int }

private func texFp(_ img: Canvas2D) -> [Int]? {
    let c = Canvas2D(16, 16); let g = c.getContext("2d"); g.drawImage(img, 0, 0, 16, 16)
    return g.getImageData(0, 0, 16, 16).data.map { Int($0) }
}
private func texFpOK(_ a: [Int]?, _ b: [Int]?) -> Bool {
    guard let a = a, let b = b, a.count == b.count else { return false }
    var s = 0, m = 0
    for i in 0..<a.count { let d = abs(a[i] - b[i]); s += d; if d > m { m = d } }
    return Double(s) / Double(a.count) <= 3 && m <= 28
}
private func texIsCanvas(_ t: Texture) -> Bool { return t.canvas != nil && t.compressed == nil }

/* ---------- 런타임 교체 ---------- */
private func texSwap(_ t: Texture, _ ct: Texture) { // ct: KTX2Loader 결과 CompressedTexture
    let keep = TexKeep(t)
    t.dispose() // 같은 GPU 텍스처에 다른 형식을 올릴 수 없으므로 먼저 해제
    guard let comp = ct.compressed else { return }
    t.compressed = comp; t.mipmaps = ct.mipmaps; t.format = ct.format; t.type = ct.type; t.flipY = false; t.generateMipmaps = false; t.premultiplyAlpha = false
    if comp.levels.count < 2 && (t.minFilter == LinearMipmapLinearFilter || t.minFilter == LinearMipmapNearestFilter) { t.minFilter = LinearFilter }
    t.canvas = nil; t.image = nil; t.userData["ktxKeep"] = keep
    // needsUpdate 가로채기: 게임이 캔버스를 다시 그리면 원상 복구
    t.needsUpdateTrap = { [unowned t] v in if !v { return }; texRevert(t); t.version += 1 }
    t.version += 1; TEXKTX.swapped += 1; TEXKTX.bytesRaw += (keep.canvas?.width ?? 0) * (keep.canvas?.height ?? 0) * 4
}
private func texRevert(_ t: Texture) {
    guard let k = t.userData["ktxKeep"] as? TexKeep else { return }
    t.needsUpdateTrap = nil; t.dispose(); t.compressed = nil; t.mipmaps = []
    t.canvas = k.canvas; t.image = k.image; t.flipY = k.flipY; t.generateMipmaps = k.generateMipmaps; t.format = k.format; t.type = k.type; t.premultiplyAlpha = k.premultiplyAlpha; t.minFilter = k.minFilter
    t.userData["ktxKeep"] = nil; TEXKTX.reverted += 1
}

func ext78_initTexKtx() {
    if rxT("[?&]notexktx", Query.search) { return }
    let K = TEXKTX
    var MAN: [String: TexManEntry]? = nil; var done = Set<ObjectIdentifier>()
    func apply(_ finished: @escaping () -> Void) {
        guard let man = MAN else { finished(); return }
        let L = getKTX2(); var jobs: [() -> Void] = []
        var pending = 0; var launched = false
        func oneDone() { pending -= 1; if launched && pending == 0 { finished() } }
        for t in TEXREG {
            if done.contains(ObjectIdentifier(t)) { continue }
            guard let k = t.userData["tk"] as? String, let e = man[k] else { continue }
            guard texIsCanvas(t), let cv = t.canvas, cv.width == e.w, cv.height == e.h else { done.insert(ObjectIdentifier(t)); K.skipped += 1; continue }
            // 아직 그리는 중일 수 있어 1.5초 이상 안 바뀐 것만
            let v = t.version, now = performanceNow()
            if let kv = t.userData["kv"] as? [Double], Int(kv[0]) == v { if now - kv[1] < 1500 { continue } } else { t.userData["kv"] = [Double(v), now]; continue }
            done.insert(ObjectIdentifier(t))
            if !texFpOK(texFp(cv), e.fp) { K.skipped += 1; continue }
            pending += 1
            jobs.append { L.loadAsync("assets/tex/" + e.f) { r in
                switch r { case .success(let ct): if t.version == v { texSwap(t, ct) }; case .failure: K.miss += 1 }
                oneDone() } }
        }
        for j in jobs { j() }
        launched = true; if pending == 0 { finished() }
    }
    if let m = Assets.json("assets/tex/manifest.json") as? [String: Any], let tt = m["t"] as? [String: Any] {
        var man: [String: TexManEntry] = [:]
        for (k, v) in tt {
            guard let o = v as? [String: Any], let f = o["f"] as? String, let w = (o["w"] as? NSNumber)?.intValue, let h = (o["h"] as? NSNumber)?.intValue else { continue }
            man[k] = TexManEntry(f: f, w: w, h: h, fp: (o["fp"] as? [NSNumber])?.map { $0.intValue }, srgb: (o["srgb"] as? NSNumber)?.intValue ?? 0, flipY: (o["flipY"] as? NSNumber)?.intValue ?? 0)
        }
        MAN = man; K.ready = true
        var busy = false
        _ = setInterval({ if busy { return }; busy = true; apply { busy = false } }, 2000)
    }
}

/* ---------- 굽기(개발용, 로컬 bake 서버 필요) ---------- */
/// TEXKTX.bake(url, wait): 원시 RGBA 로 보냄(PNG 인코딩은 느림) → tools/texenc.mjs 가 manifest_rgba.json 을 읽어 KTX2 생성
func texktxBake(_ url: String = "http://127.0.0.1:8799/save?f=texsrc/", _ wait: Double = 6000, _ done: @escaping (_ files: Int, _ entries: Int) -> Void) {
    #if canImport(CryptoKit) && !os(Linux)
    let v0 = Dictionary(uniqueKeysWithValues: TEXREG.map { (ObjectIdentifier($0), $0.version) })
    _ = setTimeout({
        var man: [String: Any] = [:]; var seen = Set<String>()
        func post(_ u: String, _ body: Data) { if let uu = URL(string: u) { var rq = URLRequest(url: uu); rq.httpMethod = "POST"; rq.httpBody = body; URLSession.shared.dataTask(with: rq).resume() } }
        for t in TEXREG {
            if t.userData["ktxKeep"] != nil || !texIsCanvas(t) || t.version != v0[ObjectIdentifier(t)] { continue }
            guard let c = t.canvas, c.width >= 4, c.height >= 4, let k = t.userData["tk"] as? String else { continue }
            let cc = Canvas2D(c.width, c.height); let g = cc.getContext("2d"); g.drawImage(c, 0, 0)
            let d = Data(g.getImageData(0, 0, c.width, c.height).data)
            let h = Insecure.SHA1.hash(data: d).prefix(8).map { String(format: "%02x", $0) }.joined()
            if !seen.contains(h) { seen.insert(h); post(url + h + "_" + String(c.width) + "x" + String(c.height) + ".rgba", d) }
            man[k] = ["f": h + ".ktx2", "w": c.width, "h": c.height, "fp": texFp(c) ?? [], "srgb": t.colorSpace == SRGBColorSpace ? 1 : 0, "flipY": t.flipY ? 1 : 0]
        }
        if let b = try? JSONSerialization.data(withJSONObject: ["v": 1, "t": man]) { post(url + "manifest_rgba.json", b) }
        done(seen.count, man.count)
    }, wait)
    #else
    done(0, 0)
    #endif
}
