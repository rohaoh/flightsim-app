// KTX2 컨테이너 디코더: UASTC(+Zstd) / ETC1S(BasisLZ) -> RGBA8 밉맵 체인.
// three.js 의 KTX2Loader 가 쓰던 basis_transcoder.wasm 을 대신한다. 아래 UASTC / ETC1S 디코딩은
// Basis Universal (Apache-2.0, Copyright Binomial LLC) basisu_transcoder.cpp 를 Swift 로 옮긴 것이다.
import Foundation

enum KTX2Decoder {
    static func decode(_ d: Data) throws -> Texture {
        let k = try KTX2File(d)
        let levels = try k.transcodeRGBA()
        let t = Texture()
        t.compressed = CompressedImage(k.width, k.height, "rgba8", levels, srgb: k.srgb)
        t.format = RGBAFormat; t.type = UnsignedByteType
        t.colorSpace = k.srgb ? SRGBColorSpace : NoColorSpace
        t.flipY = false; t.generateMipmaps = false
        t.minFilter = levels.count > 1 ? LinearMipmapLinearFilter : LinearFilter
        t.magFilter = LinearFilter
        t.needsUpdate = true
        return t
    }
}

// MARK: - 컨테이너
final class KTX2File {
    let bytes: [UInt8]
    var width = 0, height = 0, levelCount = 1, scheme = 0
    var colorModel = 0, transfer = 0
    var srgb: Bool { return transfer == 2 }
    struct Level { var off: Int, len: Int, ulen: Int }
    var levels: [Level] = []
    var sgdOff = 0, sgdLen = 0

    private func u32(_ p: Int) -> Int { return Int(bytes[p]) | Int(bytes[p + 1]) << 8 | Int(bytes[p + 2]) << 16 | Int(bytes[p + 3]) << 24 }
    private func u64(_ p: Int) -> Int { return u32(p) | (u32(p + 4) << 32) }
    private func u16(_ p: Int) -> Int { return Int(bytes[p]) | Int(bytes[p + 1]) << 8 }

    init(_ d: Data) throws {
        bytes = [UInt8](d)
        let id: [UInt8] = [0xAB, 0x4B, 0x54, 0x58, 0x20, 0x32, 0x30, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A]
        if bytes.count < 80 || Array(bytes[0..<12]) != id { throw LoaderError.badFormat("KTX2 헤더") }
        let vkFormat = u32(12)
        width = u32(20); height = u32(24)
        let depth = u32(28), layers = u32(32), faces = u32(36)
        levelCount = Swift.max(1, u32(40)); scheme = u32(44)
        if vkFormat != 0 || depth > 1 || layers > 1 || faces != 1 { throw LoaderError.unsupported("KTX2 형식") }
        let dfdOff = u32(48)
        sgdOff = u64(64); sgdLen = u64(72)
        if dfdOff + 16 <= bytes.count { colorModel = Int(bytes[dfdOff + 12]); transfer = Int(bytes[dfdOff + 14]) }
        for i in 0..<levelCount {
            let p = 80 + i * 24
            if p + 24 > bytes.count { throw LoaderError.badFormat("KTX2 레벨 표") }
            levels.append(Level(off: u64(p), len: u64(p + 8), ulen: u64(p + 16)))
        }
    }

    func transcodeRGBA() throws -> [Data] {
        if colorModel == 166 { return try uastcLevels() }
        if colorModel == 163 { return try etc1sLevels() }
        throw LoaderError.unsupported("KTX2 colorModel " + String(colorModel))
    }

    private func levelDims(_ i: Int) -> (Int, Int) { return (Swift.max(1, width >> i), Swift.max(1, height >> i)) }

    // MARK: UASTC
    private func uastcLevels() throws -> [Data] {
        var res: [Data] = []
        for i in 0..<levelCount {
            let L = levels[i]
            if L.off + L.len > bytes.count { throw LoaderError.badFormat("KTX2 레벨 범위") }
            var raw: [UInt8]
            if scheme == 2 {
                raw = try bytes.withUnsafeBufferPointer { bp in
                    try ZstdDecoder.decompress(UnsafeBufferPointer(rebasing: bp[L.off..<(L.off + L.len)]), expected: L.ulen)
                }
            } else if scheme == 0 { raw = Array(bytes[L.off..<(L.off + L.len)]) }
            else { throw LoaderError.unsupported("KTX2 supercompression " + String(scheme)) }
            let (w, h) = levelDims(i)
            let bx = (w + 3) / 4, by = (h + 3) / 4
            if raw.count < bx * by * 16 { throw LoaderError.badFormat("UASTC 데이터 부족") }
            var out = [UInt8](repeating: 0, count: w * h * 4)
            var px = [UInt8](repeating: 0, count: 64)
            for y in 0..<by {
                for x in 0..<bx {
                    let o = (y * bx + x) * 16
                    if !uastcUnpack(raw, o, &px) { throw LoaderError.badFormat("UASTC 블록") }
                    for yy in 0..<Swift.min(4, h - y * 4) {
                        for xx in 0..<Swift.min(4, w - x * 4) {
                            let d = ((y * 4 + yy) * w + x * 4 + xx) * 4, s = (yy * 4 + xx) * 4
                            out[d] = px[s]; out[d + 1] = px[s + 1]; out[d + 2] = px[s + 2]; out[d + 3] = px[s + 3]
                        }
                    }
                }
            }
            res.append(Data(out))
        }
        return res
    }

    // MARK: ETC1S (BasisLZ)
    private func etc1sLevels() throws -> [Data] {
        if scheme != 1 { throw LoaderError.unsupported("ETC1S 는 BasisLZ 만 지원") }
        let g = sgdOff
        if sgdLen < 20 || g + sgdLen > bytes.count { throw LoaderError.badFormat("BasisLZ 전역 데이터") }
        let nEnd = u16(g), nSel = u16(g + 2)
        let endLen = u32(g + 4), selLen = u32(g + 8), tabLen = u32(g + 12)
        var p = g + 20
        var descs: [(rgbOff: Int, rgbLen: Int, aOff: Int, aLen: Int)] = []
        for _ in 0..<levelCount {
            descs.append((u32(p + 4), u32(p + 8), u32(p + 12), u32(p + 16))); p += 20
        }
        let endData = Array(bytes[p..<(p + endLen)]); p += endLen
        let selData = Array(bytes[p..<(p + selLen)]); p += selLen
        let tabData = Array(bytes[p..<(p + tabLen)])
        let cb = try ETC1SCodebook(nEnd, endData, nSel, selData, tabData)
        var res: [Data] = []
        for i in 0..<levelCount {
            let L = levels[i], dsc = descs[i]
            let (w, h) = levelDims(i)
            let bx = (w + 3) / 4, by = (h + 3) / 4
            var out = [UInt8](repeating: 255, count: w * h * 4)
            let a = L.off + dsc.rgbOff
            if a + dsc.rgbLen > bytes.count { throw LoaderError.badFormat("ETC1S 슬라이스") }
            try cb.decodeSlice(Array(bytes[a..<(a + dsc.rgbLen)]), bx, by, w, h, &out, alpha: false)
            if dsc.aLen > 0 {
                let b = L.off + dsc.aOff
                if b + dsc.aLen > bytes.count { throw LoaderError.badFormat("ETC1S 알파 슬라이스") }
                try cb.decodeSlice(Array(bytes[b..<(b + dsc.aLen)]), bx, by, w, h, &out, alpha: true)
            }
            res.append(Data(out))
        }
        return res
    }
}

// MARK: - Huffman / 비트 읽기 (basist::bitwise_decoder, huffman_decoding_table)
private struct HuffDec {
    var sizes: [UInt8] = []
    var first = [Int](repeating: 0, count: 33)     // 길이별 첫 코드
    var cnt = [Int](repeating: 0, count: 33)
    var offs = [Int](repeating: 0, count: 33)
    var syms: [Int] = []
    var isValid: Bool { return sizes.count > 0 }
    init() {}
    init?(_ codeSizes: [UInt8]) {
        sizes = codeSizes
        if codeSizes.isEmpty { return }
        var used = 0
        for s in codeSizes { if s > 31 { return nil }; if s > 0 { cnt[Int(s)] += 1; used += 1 } }
        var nextCode = [Int](repeating: 0, count: 33)
        var total = 0
        if used == 0 { return nil }
        for i in 1..<31 { total = (total + cnt[i]) << 1; nextCode[i + 1] = total }
        if (1 << 31) != total && used != 1 { return nil }
        // 길이별 시작 인덱스
        var o = 0
        for l in 1...31 { offs[l] = o; o += cnt[l]; first[l] = nextCode[l] }
        syms = [Int](repeating: 0, count: o)
        var fill = [Int](repeating: 0, count: 33)
        for (s, cs) in codeSizes.enumerated() where cs > 0 {
            let l = Int(cs); syms[offs[l] + fill[l]] = s; fill[l] += 1
        }
    }
}

private struct BitDec {
    let b: [UInt8]
    var pos = 0     // 비트 위치 (LSB 먼저)
    init(_ b: [UInt8]) { self.b = b }
    mutating func bits(_ n: Int) -> Int {
        if n == 0 { return 0 }
        var v = 0, got = 0
        while got < n {
            let bi = pos >> 3, off = pos & 7
            let byteV = bi < b.count ? Int(b[bi]) : 0
            let take = Swift.min(8 - off, n - got)
            v |= ((byteV >> off) & ((1 << take) - 1)) << got
            got += take; pos += take
        }
        return v
    }
    mutating func huff(_ t: HuffDec) -> Int {
        var code = 0
        var l = 1
        // 32비트 창을 한 번에 가져온다 (코드는 LSB 쪽부터 읽는다)
        var w = 0
        do {
            var tmp = self; w = tmp.bits(32)
        }
        while l <= 31 {
            code = (code << 1) | ((w >> (l - 1)) & 1)
            let c = t.cnt[l]
            if c > 0 {
                let d = code - t.first[l]
                if d >= 0 && d < c { pos += l; return t.syms[t.offs[l] + d] }
            }
            l += 1
        }
        pos += 31
        return 0
    }
    mutating func vlc(_ chunkBits: Int) -> Int {
        let chunkSize = 1 << chunkBits, mask = chunkSize - 1
        var v = 0, ofs = 0
        while true {
            let s = bits(chunkBits + 1)
            v |= (s & mask) << ofs
            ofs += chunkBits
            if s & chunkSize == 0 { break }
            if ofs >= 32 { break }
        }
        return v
    }
    mutating func readTable() -> HuffDec? {
        let total = bits(14)
        if total == 0 { return HuffDec() }
        if total > (1 << 14) { return nil }
        let order = [17, 18, 19, 20, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15, 16]
        var cl = [UInt8](repeating: 0, count: 21)
        let n = bits(5)
        if n < 1 || n > 21 { return nil }
        for i in 0..<n { cl[order[i]] = UInt8(bits(3)) }
        guard let clt = HuffDec(cl) else { return nil }
        var sizes = [UInt8](repeating: 0, count: total)
        var cur = 0
        while cur < total {
            let c = huff(clt)
            if c <= 16 { sizes[cur] = UInt8(c); cur += 1 }
            else if c == 17 { cur += bits(3) + 3 }
            else if c == 18 { cur += bits(7) + 11 }
            else {
                if cur == 0 { return nil }
                var l: Int
                if c == 19 { l = bits(2) + 3 } else { l = bits(7) + 7 }
                let prev = sizes[cur - 1]
                if prev == 0 { return nil }
                repeat {
                    if cur >= total { return nil }
                    sizes[cur] = prev; cur += 1; l -= 1
                } while l > 0
            }
        }
        if cur != total { return nil }
        return HuffDec(sizes)
    }
}

// MARK: - ETC1S
private let etc1Inten: [[Int]] = [
    [-8, -2, 2, 8], [-17, -5, 5, 17], [-29, -9, 9, 29], [-42, -13, 13, 42],
    [-60, -18, 18, 60], [-80, -24, 24, 80], [-106, -33, 33, 106], [-183, -47, 47, 183]]

private final class ETC1SCodebook {
    struct Ep { var c5: (Int, Int, Int); var inten: Int }
    var eps: [Ep] = []
    var sels: [[UInt8]] = []
    var predModel = HuffDec(), deltaModel = HuffDec(), selModel = HuffDec(), histRleModel = HuffDec()
    var histSize = 0

    init(_ nEnd: Int, _ endData: [UInt8], _ nSel: Int, _ selData: [UInt8], _ tables: [UInt8]) throws {
        // decode_palettes
        var sc = BitDec(endData)
        guard let m0 = sc.readTable(), let m1 = sc.readTable(), let m2 = sc.readTable(), let mi = sc.readTable(),
              m0.isValid, m1.isValid, m2.isValid, mi.isValid else { throw LoaderError.badFormat("ETC1S 팔레트 표") }
        let gray = sc.bits(1) != 0
        var prev = [16, 16, 16]
        var prevInten = 0
        for _ in 0..<nEnd {
            let id = sc.huff(mi)
            let inten = (id + prevInten) & 7
            prevInten = inten
            var col = [0, 0, 0]
            for c in 0..<(gray ? 1 : 3) {
                var delta: Int
                if prev[c] <= 9 { delta = sc.huff(m0) } else if prev[c] <= 21 { delta = sc.huff(m1) } else { delta = sc.huff(m2) }
                let v = (prev[c] + delta) & 31
                col[c] = v; prev[c] = v
            }
            if gray { col[1] = col[0]; col[2] = col[0] }
            eps.append(Ep(c5: (col[0], col[1], col[2]), inten: inten))
        }
        var ss = BitDec(selData)
        if ss.bits(1) == 1 { throw LoaderError.unsupported("전역 셀렉터 코드북") }
        if ss.bits(1) == 1 { throw LoaderError.unsupported("하이브리드 셀렉터 코드북") }
        let raw = ss.bits(1) == 1
        if raw {
            for _ in 0..<nSel { var r = [UInt8](repeating: 0, count: 4); for j in 0..<4 { r[j] = UInt8(ss.bits(8)) }; sels.append(r) }
        } else {
            guard let dm = ss.readTable() else { throw LoaderError.badFormat("ETC1S 셀렉터 표") }
            if nSel > 1 && !dm.isValid { throw LoaderError.badFormat("ETC1S 셀렉터 표") }
            var prevB = [UInt8](repeating: 0, count: 4)
            for i in 0..<nSel {
                var r = [UInt8](repeating: 0, count: 4)
                if i == 0 { for j in 0..<4 { let cb = UInt8(ss.bits(8)); prevB[j] = cb; r[j] = cb } }
                else { for j in 0..<4 { let db = ss.huff(dm); let cb = UInt8(truncatingIfNeeded: db) ^ prevB[j]; prevB[j] = cb; r[j] = cb } }
                sels.append(r)
            }
        }
        // decode_tables
        var tc = BitDec(tables)
        guard let a = tc.readTable(), a.isValid, let b = tc.readTable(), b.isValid,
              let c = tc.readTable(), c.isValid, let d = tc.readTable(), d.isValid else { throw LoaderError.badFormat("ETC1S 표") }
        predModel = a; deltaModel = b; selModel = c; histRleModel = d
        histSize = tc.bits(13)
        if histSize == 0 { throw LoaderError.badFormat("ETC1S 히스토리") }
    }

    func decodeSlice(_ data: [UInt8], _ bx: Int, _ by: Int, _ w: Int, _ h: Int, _ out: inout [UInt8], alpha: Bool) throws {
        var sc = BitDec(data)
        let total = bx * by
        // approx_move_to_front
        var hist = [Int](repeating: 0, count: histSize)
        var rover = histSize / 2
        var rleCount = 0
        var predIdx = [[Int]](repeating: [Int](repeating: 0, count: bx), count: 2)
        var predBits = [[Int]](repeating: [Int](repeating: 0, count: bx), count: 2)
        var curPred = 0, prevSym = 0, repeatCount = 0, prevEp = 0
        let nSel = sels.count, nEp = eps.count
        let histFirst = nSel
        let rleSym = histSize + histFirst
        for y in 0..<by {
            let cur = y & 1
            for x in 0..<bx {
                if x & 1 == 0 {
                    if y & 1 == 0 {
                        if repeatCount > 0 { repeatCount -= 1; curPred = prevSym }
                        else {
                            curPred = sc.huff(predModel)
                            if curPred == 256 {
                                repeatCount = sc.vlc(4) + 3 - 1
                                curPred = prevSym
                            } else { prevSym = curPred }
                        }
                        predBits[cur ^ 1][x] = curPred >> 4
                    } else { curPred = predBits[cur][x] }
                }
                var epIdx: Int, selIdx = 0
                let pred = curPred & 3
                curPred >>= 2
                if pred == 0 {
                    if x == 0 { throw LoaderError.badFormat("ETC1S 스트림(0)") }
                    epIdx = prevEp
                } else if pred == 1 {
                    if y == 0 { throw LoaderError.badFormat("ETC1S 스트림(1)") }
                    epIdx = predIdx[cur ^ 1][x]
                } else if pred == 2 {
                    if x == 0 || y == 0 { throw LoaderError.badFormat("ETC1S 스트림(2)") }
                    epIdx = predIdx[cur ^ 1][x - 1]
                } else {
                    let ds = sc.huff(deltaModel)
                    epIdx = ds + prevEp
                    if epIdx >= nEp { epIdx -= nEp }
                }
                predIdx[cur][x] = epIdx
                prevEp = epIdx
                var selSym: Int
                if rleCount > 0 { rleCount -= 1; selSym = nSel }
                else {
                    selSym = sc.huff(selModel)
                    if selSym == rleSym {
                        let run = sc.huff(histRleModel)
                        if run == 63 { rleCount = sc.vlc(7) + 3 } else { rleCount = run + 3 }
                        if rleCount > total { throw LoaderError.badFormat("ETC1S 스트림(3)") }
                        selSym = nSel
                        rleCount -= 1
                    }
                }
                if selSym >= nSel {
                    let hi = selSym - nSel
                    if hi >= histSize { throw LoaderError.badFormat("ETC1S 스트림(4)") }
                    selIdx = hist[hi]
                    if hi != 0 { let xv = hist[hi / 2], yv = hist[hi]; hist[hi / 2] = yv; hist[hi] = xv }
                } else {
                    selIdx = selSym
                    hist[rover] = selIdx; rover += 1
                    if rover == histSize { rover = histSize / 2 }
                }
                if epIdx >= nEp || selIdx >= nSel { throw LoaderError.badFormat("ETC1S 스트림(5)") }
                let ep = eps[epIdx]
                let sel = sels[selIdx]
                let br = (ep.c5.0 << 3) | (ep.c5.0 >> 2), bg = (ep.c5.1 << 3) | (ep.c5.1 >> 2), bb = (ep.c5.2 << 3) | (ep.c5.2 >> 2)
                let tab = etc1Inten[ep.inten]
                for yy in 0..<Swift.min(4, h - y * 4) {
                    let s = Int(sel[yy])
                    for xx in 0..<Swift.min(4, w - x * 4) {
                        let m = tab[(s >> (xx * 2)) & 3]
                        let d = ((y * 4 + yy) * w + x * 4 + xx) * 4
                        if alpha { out[d + 3] = UInt8(Swift.min(255, Swift.max(0, bg + m))) }
                        else {
                            out[d] = UInt8(Swift.min(255, Swift.max(0, br + m)))
                            out[d + 1] = UInt8(Swift.min(255, Swift.max(0, bg + m)))
                            out[d + 2] = UInt8(Swift.min(255, Swift.max(0, bb + m)))
                        }
                    }
                }
            }
        }
    }
}

// MARK: - UASTC
private let uastcModeCodeLen: [Int] = [4, 6, 5, 5, 5, 5, 5, 5, 5, 5, 3, 2, 3, 5, 5, 7, 6, 6, 4, 7]
private let uWeightBits: [Int] = [4, 2, 3, 2, 2, 3, 2, 2, 0, 2, 4, 2, 3, 1, 2, 4, 2, 2, 5]
private let uEndpointRange: [Int] = [19, 20, 8, 7, 12, 20, 18, 12, 0, 8, 13, 13, 19, 20, 20, 20, 20, 20, 11]
private let uSubsets: [Int] = [1, 1, 2, 3, 2, 1, 1, 2, 0, 2, 1, 1, 1, 1, 1, 1, 2, 1, 1]
private let uPlanes: [Int] = [1, 1, 1, 1, 1, 1, 2, 1, 0, 1, 1, 2, 1, 2, 1, 1, 1, 2, 1]
private let uComps: [Int] = [3, 3, 3, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 4, 4, 2, 2, 2, 3]
private let uTotalHintBits: [Int] = [15, 15, 15, 15, 15, 15, 15, 15, 0, 23, 17, 17, 17, 23, 23, 23, 23, 23, 15]
private let biseTable: [(Int, Int, Int)] = [(1, 0, 0), (0, 1, 0), (2, 0, 0), (0, 0, 1), (1, 1, 0), (3, 0, 0), (1, 0, 1), (2, 1, 0), (4, 0, 0), (2, 0, 1), (3, 1, 0), (5, 0, 0), (3, 0, 1), (4, 1, 0), (6, 0, 0), (4, 0, 1), (5, 1, 0), (7, 0, 0), (5, 0, 1), (6, 1, 0), (8, 0, 0)]
private let unquantParams: [Int: (String, Int)] = [
    4: ("000000000", 204), 6: ("000000000", 113), 7: ("b000b0bb0", 93), 9: ("b0000bb00", 54), 10: ("cb000cbcb", 44),
    12: ("cb0000cbc", 26), 13: ("dcb000dcb", 22), 15: ("dcb0000dc", 13), 16: ("edcb000ed", 11), 18: ("edcb0000e", 6), 19: ("fedcb000f", 5)]
private let bc7W1 = [0, 64], bc7W2 = [0, 21, 43, 64], bc7W3 = [0, 9, 18, 27, 37, 46, 55, 64]
private let astcW4 = [0, 4, 8, 12, 17, 21, 25, 29, 35, 39, 43, 47, 52, 56, 60, 64]
private let astcW5 = [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30, 34, 36, 38, 40, 42, 44, 46, 48, 50, 52, 54, 56, 58, 60, 62, 64]
private let weightTables: [[Int]] = [[], bc7W1, bc7W2, bc7W3, astcW4, astcW5]

private func unquantEndpoint(_ packedBits: Int, _ packedTrits: Int, _ packedQuints: Int, _ range: Int) -> Int {
    let (bits, trits, quints) = biseTable[range]
    if trits == 0 && quints == 0 {
        var val = 0, left = 8
        while left > 0 {
            var v = packedBits
            let n = Swift.min(left, bits)
            if n < bits { v >>= (bits - n) }
            val |= v << (left - n)
            left -= n
        }
        return val
    }
    let A = (packedBits & 1) != 0 ? 511 : 0
    guard let (str, C) = unquantParams[range] else { return 0 }
    let D = trits != 0 ? packedTrits : packedQuints
    var B = 0
    for ch in str.utf8 {
        B <<= 1
        if ch != 48 { let c = Int(ch) - 97; B |= (packedBits >> c) & 1 }
    }
    var val = D * C + B
    val ^= A
    return (A & 0x80) | (val >> 2)
}

private let unquantTable: [[UInt8]] = {
    var t = [[UInt8]](repeating: [UInt8](repeating: 0, count: 256), count: 21)
    for r in 0..<21 {
        let (bits, trits, quints) = biseTable[r]
        if trits != 0 || quints != 0 { if unquantParams[r] == nil { continue } }
        let levels = (1 + 2 * trits + 4 * quints) << bits
        for i in 0..<levels {
            let v: Int
            if trits == 0 && quints == 0 { v = unquantEndpoint(i, 0, 0, r) }
            else if trits != 0 { v = unquantEndpoint(i & ((1 << bits) - 1), i >> bits, 0, r) }
            else { v = unquantEndpoint(i & ((1 << bits) - 1), 0, i >> bits, r) }
            t[r][i] = UInt8(v & 255)
        }
    }
    return t
}()

@inline(__always) private func astcInterp(_ l0: Int, _ h0: Int, _ w: Int) -> Int {
    let l = (l0 << 8) | l0, h = (h0 << 8) | h0
    let k = (l * (64 - w) + h * w + 32) >> 6
    return k >> 8
}

private func uastcUnpack(_ raw: [UInt8], _ o: Int, _ px: inout [UInt8]) -> Bool {
    var bitOfs = 0
    func rb(_ n: Int) -> Int {
        if n == 0 { return 0 }
        var v = 0, got = 0
        while got < n {
            let bi = bitOfs >> 3, off = bitOfs & 7
            let byteV = bi < 16 ? Int(raw[o + bi]) : 0
            let take = Swift.min(8 - off, n - got)
            v |= ((byteV >> off) & ((1 << take) - 1)) << got
            got += take; bitOfs += take
        }
        return v
    }
    let mode = Int(uastcHuffModes[Int(raw[o]) & 127])
    if mode >= 19 { return false }
    bitOfs = uastcModeCodeLen[mode]
    if mode == 8 {
        let r = rb(8), g = rb(8), b = rb(8), a = rb(8)
        for i in 0..<16 { px[i * 4] = UInt8(r); px[i * 4 + 1] = UInt8(g); px[i * 4 + 2] = UInt8(b); px[i * 4 + 3] = UInt8(a) }
        return true
    }
    bitOfs += uTotalHintBits[mode]
    var subsets = 1, common = 0
    switch mode {
    case 2, 4, 7, 9, 16: common = rb(5); subsets = 2
    case 3: common = rb(4); subsets = 3
    default: break
    }
    switch mode {
    case 2, 4, 9, 16: if common >= 30 { return false }
    case 3: if common >= 11 { return false }
    case 7: if common >= 19 { return false }
    default: break
    }
    var planes = 1, ccs = 0
    switch mode {
    case 6, 11, 13: ccs = rb(2); planes = 2
    case 17: ccs = 3; planes = 2
    default: break
    }
    let totalComps = uComps[mode]
    let weightBits = uWeightBits[mode]
    let totalValues = totalComps * 2 * subsets
    let epRange = uEndpointRange[mode]
    let (epBits, epTrits, epQuints) = biseTable[epRange]
    var totalTq = 0, bundle = 0, mul = 0
    if epTrits != 0 { totalTq = (totalValues + 4) / 5; bundle = 5; mul = 3 }
    else if epQuints != 0 { totalTq = (totalValues + 2) / 3; bundle = 3; mul = 5 }
    var tq = [Int](repeating: 0, count: 8)
    for i in 0..<totalTq {
        var nb = epTrits != 0 ? 8 : 7
        if i == totalTq - 1 {
            let rem = totalValues - (totalTq - 1) * bundle
            if epTrits != 0 { switch rem { case 1: nb = 2; case 2: nb = 4; case 3: nb = 5; case 4: nb = 7; default: break } }
            else if epQuints != 0 { switch rem { case 1: nb = 3; case 2: nb = 5; default: break } }
        }
        tq[i] = rb(nb)
    }
    var eps = [Int](repeating: 0, count: 18)
    var accum = 0, accRem = 0, nextTq = 0
    for i in 0..<totalValues {
        var value = rb(epBits)
        if totalTq > 0 {
            if accRem == 0 { accum = tq[nextTq]; nextTq += 1; accRem = bundle }
            let v = accum % mul
            accum /= mul
            accRem -= 1
            value |= v << epBits
        }
        eps[i] = value
    }
    // 파티션 패턴/앵커
    var pattern = [UInt8](repeating: 0, count: 16)
    var a0 = 0, a1 = 0, a2 = 0
    if subsets >= 2 {
        if subsets == 3 {
            for i in 0..<16 { pattern[i] = uastcPatterns3[common * 16 + i] }
            a0 = Int(uastcAnchors3[common * 3]); a1 = Int(uastcAnchors3[common * 3 + 1]); a2 = Int(uastcAnchors3[common * 3 + 2])
        } else if mode == 7 {
            for i in 0..<16 { pattern[i] = uastc3Astc2Patterns2[common * 16 + i] }
            a0 = Int(uastc3Astc2Anchors2[common * 3]); a1 = Int(uastc3Astc2Anchors2[common * 3 + 1]); a2 = Int(uastc3Astc2Anchors2[common * 3 + 2])
        } else {
            for i in 0..<16 { pattern[i] = uastcPatterns2[common * 16 + i] }
            a0 = Int(uastcAnchors2[common * 3]); a1 = Int(uastcAnchors2[common * 3 + 1]); a2 = Int(uastcAnchors2[common * 3 + 2])
        }
    }
    var weights = [Int](repeating: 0, count: 32)
    if mode == 18 {
        for i in 0..<16 { weights[i] = rb(i != 0 ? weightBits : weightBits - 1) }
    } else {
        // 블록의 남은 비트를 64비트로 읽는다
        var lo: UInt64 = 0, hi: UInt64 = 0
        for i in 0..<8 { lo |= UInt64(raw[o + i]) << UInt64(8 * i); hi |= UInt64(raw[o + 8 + i]) << UInt64(8 * i) }
        var bits: UInt64
        if bitOfs >= 64 { bits = hi >> UInt64(bitOfs - 64) }
        else if bitOfs == 0 { bits = lo }
        else { bits = (lo >> UInt64(bitOfs)) | (hi << UInt64(64 - bitOfs)) }
        var bo = 0
        let mask = (1 << weightBits) - 1, amask = (1 << (weightBits - 1)) - 1
        if planes == 2 {
            weights[0] = Int((bits >> UInt64(bo)) & UInt64(amask)); bo += weightBits - 1
            weights[1] = Int((bits >> UInt64(bo)) & UInt64(amask)); bo += weightBits - 1
            for i in 2..<32 { weights[i] = Int((bits >> UInt64(bo)) & UInt64(mask)); bo += weightBits }
        } else if subsets == 1 {
            weights[0] = Int((bits >> UInt64(bo)) & UInt64(amask)); bo += weightBits - 1
            for i in 1..<16 { weights[i] = Int((bits >> UInt64(bo)) & UInt64(mask)); bo += weightBits }
        } else {
            for i in 0..<16 {
                if i == a0 || i == a1 || i == a2 { weights[i] = Int((bits >> UInt64(bo)) & UInt64(amask)); bo += weightBits - 1 }
                else { weights[i] = Int((bits >> UInt64(bo)) & UInt64(mask)); bo += weightBits }
            }
        }
    }
    // 끝점 -> 색 (unpack_uastc)
    let uq = unquantTable[epRange]
    let comps = Swift.min(4, totalComps)
    var ends = [[[Int]]](repeating: [[Int]](repeating: [255, 255, 255, 255], count: 2), count: 3)
    for s in 0..<subsets {
        if comps == 2 {
            let ll = Int(uq[eps[s * comps * 2 + 0]]), lh = Int(uq[eps[s * comps * 2 + 1]])
            let al = Int(uq[eps[s * comps * 2 + 2]]), ah = Int(uq[eps[s * comps * 2 + 3]])
            ends[s][0] = [ll, ll, ll, al]; ends[s][1] = [lh, lh, lh, ah]
        } else {
            for c in 0..<comps {
                ends[s][0][c] = Int(uq[eps[s * comps * 2 + c * 2]])
                ends[s][1][c] = Int(uq[eps[s * comps * 2 + c * 2 + 1]])
            }
        }
    }
    let wt = weightTables[weightBits]
    let levels = 1 << weightBits
    var colors = [[[Int]]](repeating: [[Int]](repeating: [0, 0, 0, 0], count: 32), count: 3)
    for s in 0..<subsets {
        for l in 0..<levels {
            if comps == 2 {
                let lc = astcInterp(ends[s][0][0], ends[s][1][0], wt[l])
                let ac = astcInterp(ends[s][0][3], ends[s][1][3], wt[l])
                colors[s][l] = [lc, lc, lc, ac]
            } else {
                var c4 = [255, 255, 255, 255]
                for c in 0..<comps { c4[c] = astcInterp(ends[s][0][c], ends[s][1][c], wt[l]) }
                colors[s][l] = c4
            }
        }
    }
    if planes == 1 {
        for i in 0..<16 {
            let c = colors[Int(pattern[i])][weights[i]]
            px[i * 4] = UInt8(c[0]); px[i * 4 + 1] = UInt8(c[1]); px[i * 4 + 2] = UInt8(c[2]); px[i * 4 + 3] = UInt8(c[3])
        }
    } else {
        for i in 0..<16 {
            let w0 = weights[i * 2], w1 = weights[i * 2 + 1]
            for comp in 0..<4 {
                px[i * 4 + comp] = UInt8(comp == ccs ? colors[0][w1][comp] : colors[0][w0][comp])
            }
        }
    }
    return true
}
