// Zstandard 디코더 (RFC 8878). KTX2 의 supercompressionScheme 2(Zstd) 레벨 데이터를 푼다.
// three.js 의 basis_transcoder.wasm 안에 들어 있던 zstd 디코딩을 Swift 로 옮긴 것.
import Foundation

enum ZstdError: Error { case bad(String) }

private struct FSEEntry { var sym: UInt8 = 0; var nb: UInt8 = 0; var base: UInt16 = 0 }

private struct FSETable {
    var accLog = 0
    var t: [FSEEntry] = []
}

/// 뒤에서 앞으로 읽는 비트 스트림 (마지막 바이트의 가장 높은 1 비트가 종료 표시)
private struct BackBits {
    let b: UnsafeBufferPointer<UInt8>
    let start: Int
    var pos: Int     // 남은 비트 수
    init?(_ b: UnsafeBufferPointer<UInt8>, _ start: Int, _ end: Int) {
        self.b = b; self.start = start
        if end <= start { return nil }
        let last = Int(b[end - 1])
        if last == 0 { return nil }
        var hb = 7; while (last >> hb) & 1 == 0 { hb -= 1 }
        pos = (end - 1 - start) * 8 + hb
        base = start
    }
    private let base: Int
    /// pos-n ..< pos 비트 (범위 밖은 0)
    @inline(__always) func extract(_ lo: Int, _ n: Int) -> UInt64 {
        if n == 0 { return 0 }
        var v: UInt64 = 0
        var got = 0
        var bit = lo
        // 바이트 단위로 모은다
        while got < n {
            if bit < 0 { let skip = Swift.min(-bit, n - got); got += skip; bit += skip; continue }
            let bi = base + (bit >> 3)
            let off = bit & 7
            let take = Swift.min(8 - off, n - got)
            let byteV = bi < b.count ? UInt64(b[bi]) : 0
            let part = (byteV >> UInt64(off)) & ((1 << UInt64(take)) - 1)
            v |= part << UInt64(got)
            got += take; bit += take
        }
        return v
    }
    mutating func read(_ n: Int) -> Int {
        pos -= n
        return Int(extract(pos, n))
    }
    func peek(_ n: Int) -> Int { return Int(extract(pos - n, n)) }
    var overflow: Bool { return pos < 0 }
}

/// 앞에서 뒤로(LSB 먼저) 읽는 비트 스트림 (FSE 표 설명용)
private struct FwdBits {
    let b: UnsafeBufferPointer<UInt8>
    var p: Int      // 비트 위치
    let end: Int
    mutating func read(_ n: Int) -> Int {
        var v = 0, got = 0
        while got < n {
            let bi = p >> 3, off = p & 7
            let byteV = bi < end ? Int(b[bi]) : 0
            let take = Swift.min(8 - off, n - got)
            v |= ((byteV >> off) & ((1 << take) - 1)) << got
            got += take; p += take
        }
        return v
    }
    func peek(_ n: Int) -> Int { var c = self; return c.read(n) }
}

private func highBit(_ v: Int) -> Int { var r = 0, x = v; while x > 1 { x >>= 1; r += 1 }; return r }

private func fseReadNorm(_ fb: inout FwdBits, maxSym: Int, maxLog: Int) throws -> ([Int], Int) {
    let accLog = fb.read(4) + 5
    if accLog > maxLog { throw ZstdError.bad("fse accLog") }
    var remaining = (1 << accLog) + 1
    var threshold = 1 << accLog
    var nbBits = accLog + 1
    var norm = [Int](repeating: 0, count: maxSym + 1)
    var s = 0
    var prevZero = false
    while remaining > 1 && s <= maxSym {
        if prevZero {
            // 0 확률 뒤의 반복 플래그
            while true { let r = fb.read(2); s += r; if r != 3 { break } }
            if s > maxSym { s = maxSym + 1; break }
            prevZero = false
        }
        let mx = (2 * threshold - 1) - remaining
        var count: Int
        let lowMask = threshold - 1
        let v = fb.peek(nbBits)
        if (v & lowMask) < mx { count = v & lowMask; fb.p += nbBits - 1 }
        else {
            count = v & (2 * threshold - 1)
            if count >= threshold { count -= mx }
            fb.p += nbBits
        }
        count -= 1
        remaining -= count < 0 ? -count : count
        if s > maxSym { throw ZstdError.bad("fse sym") }
        norm[s] = count; s += 1
        if count == 0 { prevZero = true }
        while remaining < threshold { nbBits -= 1; threshold >>= 1 }
    }
    if remaining != 1 { throw ZstdError.bad("fse remaining") }
    return (Array(norm[0..<s]), accLog)
}

private func fseBuild(_ norm: [Int], _ accLog: Int) throws -> FSETable {
    let size = 1 << accLog
    var tab = [FSEEntry](repeating: FSEEntry(), count: size)
    var next = [Int](repeating: 0, count: norm.count)
    var high = size - 1
    for (s, c) in norm.enumerated() where c == -1 { tab[high].sym = UInt8(s); high -= 1; next[s] = 1 }
    var pos = 0
    let step = (size >> 1) + (size >> 3) + 3
    let mask = size - 1
    for (s, c) in norm.enumerated() where c > 0 {
        next[s] = c
        for _ in 0..<c {
            tab[pos].sym = UInt8(s)
            pos = (pos + step) & mask
            while pos > high { pos = (pos + step) & mask }
        }
    }
    if pos != 0 { throw ZstdError.bad("fse spread") }
    for i in 0..<size {
        let s = Int(tab[i].sym)
        let ns = next[s]; next[s] += 1
        let nb = accLog - highBit(ns)
        tab[i].nb = UInt8(nb)
        tab[i].base = UInt16((ns << nb) - size)
    }
    return FSETable(accLog: accLog, t: tab)
}

private func fseRLE(_ sym: Int) -> FSETable {
    return FSETable(accLog: 0, t: [FSEEntry(sym: UInt8(sym), nb: 0, base: 0)])
}

private let LL_norm = [4, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 1, 1, 1, 1, 1, -1, -1, -1, -1]
private let ML_norm = [1, 4, 3, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, -1, -1]
private let OF_norm = [1, 1, 1, 1, 1, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1]
private let LL_base: [Int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 28, 32, 40, 48, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536]
private let LL_bits: [Int] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 4, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]
private let ML_base: [Int] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 37, 39, 41, 43, 47, 51, 59, 67, 83, 99, 131, 259, 515, 1027, 2051, 4099, 8195, 16387, 32771, 65539]
private let ML_bits: [Int] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 4, 4, 5, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]

private struct HufTable {
    var maxBits = 0
    var sym: [UInt8] = []
    var nb: [UInt8] = []
}

final class ZstdDecoder {
    private var out: [UInt8] = []
    private var huf: HufTable? = nil
    private var tLL = FSETable(), tOF = FSETable(), tML = FSETable()
    private var haveSeqTables = false
    private var rep = [1, 4, 8]

    /// 프레임(들)을 풀어 낸다. expected 가 주어지면 용량을 미리 잡는다.
    static func decompress(_ data: UnsafeBufferPointer<UInt8>, expected: Int = 0) throws -> [UInt8] {
        let z = ZstdDecoder()
        z.out.reserveCapacity(expected)
        var p = 0
        while p < data.count {
            p = try z.frame(data, p)
        }
        return z.out
    }

    private func le(_ b: UnsafeBufferPointer<UInt8>, _ p: Int, _ n: Int) -> Int {
        var v = 0; for i in 0..<n { v |= Int(b[p + i]) << (8 * i) }; return v
    }

    private func frame(_ b: UnsafeBufferPointer<UInt8>, _ p0: Int) throws -> Int {
        var p = p0
        if p + 4 > b.count { throw ZstdError.bad("short") }
        let magic = le(b, p, 4); p += 4
        if magic & 0xFFFFFFF0 == 0x184D2A50 { let sz = le(b, p, 4); return p + 4 + sz }
        if magic != 0xFD2FB528 { throw ZstdError.bad("magic") }
        let fhd = Int(b[p]); p += 1
        let fcsFlag = fhd >> 6, single = (fhd >> 5) & 1, checksum = (fhd >> 2) & 1, dictFlag = fhd & 3
        if single == 0 { p += 1 }
        p += [0, 1, 2, 4][dictFlag]
        if fcsFlag == 0 { if single == 1 { p += 1 } } else { p += [0, 2, 4, 8][fcsFlag] }
        huf = nil; haveSeqTables = false; rep = [1, 4, 8]
        while true {
            if p + 3 > b.count { throw ZstdError.bad("block header") }
            let h = le(b, p, 3); p += 3
            let last = h & 1, type = (h >> 1) & 3, size = h >> 3
            switch type {
            case 0:
                if p + size > b.count { throw ZstdError.bad("raw") }
                out.append(contentsOf: UnsafeBufferPointer(rebasing: b[p..<(p + size)])); p += size
            case 1:
                if p + 1 > b.count { throw ZstdError.bad("rle") }
                out.append(contentsOf: [UInt8](repeating: b[p], count: size)); p += 1
            case 2:
                if p + size > b.count { throw ZstdError.bad("block") }
                try compressedBlock(b, p, p + size); p += size
            default: throw ZstdError.bad("block type")
            }
            if last == 1 { break }
        }
        if checksum == 1 { p += 4 }
        return p
    }

    // MARK: 압축 블록
    private func compressedBlock(_ b: UnsafeBufferPointer<UInt8>, _ s: Int, _ e: Int) throws {
        var p = s
        // 리터럴 섹션
        if p >= e { throw ZstdError.bad("lit hdr") }
        let b0 = Int(b[p])
        let ltype = b0 & 3, lfmt = (b0 >> 2) & 3
        var regen = 0, comp = 0, streams = 1, hdr = 0
        if ltype <= 1 {
            switch lfmt {
            case 0, 2: regen = b0 >> 3; hdr = 1
            case 1: regen = le(b, p, 2) >> 4; hdr = 2
            default: regen = le(b, p, 3) >> 4; hdr = 3
            }
            p += hdr
        } else {
            switch lfmt {
            case 0: let v = le(b, p, 3); regen = (v >> 4) & 0x3FF; comp = (v >> 14) & 0x3FF; hdr = 3; streams = 1
            case 1: let v = le(b, p, 3); regen = (v >> 4) & 0x3FF; comp = (v >> 14) & 0x3FF; hdr = 3; streams = 4
            case 2: let v = le(b, p, 4); regen = (v >> 4) & 0x3FFF; comp = (v >> 18) & 0x3FFF; hdr = 4; streams = 4
            default: let v = le(b, p, 5); regen = (v >> 4) & 0x3FFFF; comp = (v >> 22) & 0x3FFFF; hdr = 5; streams = 4
            }
            p += hdr
        }
        var lits = [UInt8]()
        switch ltype {
        case 0:
            if p + regen > e { throw ZstdError.bad("raw lit") }
            lits = Array(UnsafeBufferPointer(rebasing: b[p..<(p + regen)])); p += regen
        case 1:
            if p + 1 > e { throw ZstdError.bad("rle lit") }
            lits = [UInt8](repeating: b[p], count: regen); p += 1
        default:
            let end = p + comp
            if end > e { throw ZstdError.bad("comp lit") }
            var q = p
            if ltype == 2 { q = try readHuffman(b, p, end) }
            guard let ht = huf else { throw ZstdError.bad("no huf") }
            lits = try huffDecode(b, q, end, streams, regen, ht)
            p = end
        }
        // 시퀀스 섹션
        if p >= e { out.append(contentsOf: lits); return }
        var nseq = Int(b[p]); p += 1
        if nseq == 0 { out.append(contentsOf: lits); return }
        if nseq >= 128 {
            if nseq < 255 { nseq = ((nseq - 128) << 8) + Int(b[p]); p += 1 }
            else { nseq = Int(b[p]) + (Int(b[p + 1]) << 8) + 0x7F00; p += 2 }
        }
        let modes = Int(b[p]); p += 1
        let mLL = (modes >> 6) & 3, mOF = (modes >> 4) & 3, mML = (modes >> 2) & 3
        func table(_ mode: Int, _ cur: inout FSETable, _ defNorm: [Int], _ defLog: Int, _ maxSym: Int, _ maxLog: Int) throws {
            switch mode {
            case 0: cur = try fseBuild(defNorm, defLog)
            case 1: if p >= e { throw ZstdError.bad("rle tab") }; cur = fseRLE(Int(b[p])); p += 1
            case 2:
                var fb = FwdBits(b: b, p: p * 8, end: e)
                let (norm, al) = try fseReadNorm(&fb, maxSym: maxSym, maxLog: maxLog)
                cur = try fseBuild(norm, al)
                p = (fb.p + 7) >> 3
            default: if !haveSeqTables { throw ZstdError.bad("repeat tab") }
            }
        }
        try table(mLL, &tLL, LL_norm, 6, 35, 9)
        try table(mOF, &tOF, OF_norm, 5, 31, 8)
        try table(mML, &tML, ML_norm, 6, 52, 9)
        haveSeqTables = true
        guard var bb = BackBits(b, p, e) else { throw ZstdError.bad("seq stream") }
        var sLL = bb.read(tLL.accLog), sOF = bb.read(tOF.accLog), sML = bb.read(tML.accLog)
        var lp = 0
        for i in 0..<nseq {
            let ofCode = Int(tOF.t[sOF].sym), mlCode = Int(tML.t[sML].sym), llCode = Int(tLL.t[sLL].sym)
            if mlCode > 52 || llCode > 35 || ofCode > 31 { throw ZstdError.bad("seq code") }
            let ofVal = (1 << ofCode) + bb.read(ofCode)
            let ml = ML_base[mlCode] + bb.read(ML_bits[mlCode])
            let ll = LL_base[llCode] + bb.read(LL_bits[llCode])
            if i + 1 < nseq {
                let eL = tLL.t[sLL]; sLL = Int(eL.base) + bb.read(Int(eL.nb))
                let eM = tML.t[sML]; sML = Int(eM.base) + bb.read(Int(eM.nb))
                let eO = tOF.t[sOF]; sOF = Int(eO.base) + bb.read(Int(eO.nb))
            }
            var offset: Int
            if ofVal > 3 { offset = ofVal - 3; rep[2] = rep[1]; rep[1] = rep[0]; rep[0] = offset }
            else {
                let idx = ofVal - 1 + (ll == 0 ? 1 : 0)
                if idx == 0 { offset = rep[0] }
                else {
                    var t = idx == 3 ? rep[0] - 1 : rep[idx]
                    if t == 0 { t = 1 }
                    if idx != 1 { rep[2] = rep[1] }
                    rep[1] = rep[0]; rep[0] = t; offset = t
                }
            }
            if lp + ll > lits.count { throw ZstdError.bad("lit overrun") }
            out.append(contentsOf: lits[lp..<(lp + ll)]); lp += ll
            if offset > out.count || offset <= 0 { throw ZstdError.bad("offset") }
            var from = out.count - offset
            for _ in 0..<ml { out.append(out[from]); from += 1 }
        }
        if lp < lits.count { out.append(contentsOf: lits[lp...]) }
    }

    // MARK: Huffman
    private func readHuffman(_ b: UnsafeBufferPointer<UInt8>, _ s: Int, _ e: Int) throws -> Int {
        var p = s
        let hb = Int(b[p]); p += 1
        var weights = [Int]()
        if hb >= 128 {
            let n = hb - 127
            let bytes = (n + 1) / 2
            if p + bytes > e { throw ZstdError.bad("huf direct") }
            for i in 0..<n {
                let v = Int(b[p + i / 2])
                weights.append(i & 1 == 0 ? v >> 4 : v & 15)
            }
            p += bytes
        } else {
            let end = p + hb
            if end > e { throw ZstdError.bad("huf fse") }
            var fb = FwdBits(b: b, p: p * 8, end: end)
            let (norm, al) = try fseReadNorm(&fb, maxSym: 255, maxLog: 6)
            let tab = try fseBuild(norm, al)
            let q = (fb.p + 7) >> 3
            guard var bb = BackBits(b, q, end) else { throw ZstdError.bad("huf stream") }
            var s1 = bb.read(al), s2 = bb.read(al)
            while true {
                weights.append(Int(tab.t[s1].sym))
                let e1 = tab.t[s1]; s1 = Int(e1.base) + bb.read(Int(e1.nb))
                if bb.overflow { weights.append(Int(tab.t[s2].sym)); break }
                weights.append(Int(tab.t[s2].sym))
                let e2 = tab.t[s2]; s2 = Int(e2.base) + bb.read(Int(e2.nb))
                if bb.overflow { weights.append(Int(tab.t[s1].sym)); break }
                if weights.count > 255 { throw ZstdError.bad("huf weights") }
            }
            p = end
        }
        var sum = 0
        for w in weights where w > 0 { if w > 11 { throw ZstdError.bad("weight") }; sum += 1 << (w - 1) }
        if sum == 0 { throw ZstdError.bad("huf sum") }
        let maxBits = highBit(sum) + 1
        let total = 1 << maxBits
        let rest = total - sum
        if rest <= 0 || (rest & (rest - 1)) != 0 { throw ZstdError.bad("huf rest") }
        weights.append(highBit(rest) + 1)
        if maxBits > 11 { throw ZstdError.bad("huf maxbits") }
        var t = HufTable(maxBits: maxBits, sym: [UInt8](repeating: 0, count: total), nb: [UInt8](repeating: 0, count: total))
        var pos = 0
        for w in 1...maxBits {
            let run = 1 << (w - 1)
            for (s, ww) in weights.enumerated() where ww == w {
                for k in 0..<run { t.sym[pos + k] = UInt8(s); t.nb[pos + k] = UInt8(maxBits + 1 - w) }
                pos += run
            }
        }
        huf = t
        return p
    }

    private func huffDecode(_ b: UnsafeBufferPointer<UInt8>, _ s: Int, _ e: Int, _ streams: Int, _ regen: Int, _ t: HufTable) throws -> [UInt8] {
        var res = [UInt8](repeating: 0, count: regen)
        func one(_ from: Int, _ to: Int, _ outStart: Int, _ count: Int) throws {
            if count == 0 { return }
            guard var bb = BackBits(b, from, to) else { throw ZstdError.bad("huf lit stream") }
            for i in 0..<count {
                let idx = bb.peek(t.maxBits)
                res[outStart + i] = t.sym[idx]
                bb.pos -= Int(t.nb[idx])
            }
            if bb.pos < 0 { throw ZstdError.bad("huf overrun") }
        }
        if streams == 1 { try one(s, e, 0, regen); return res }
        if s + 6 > e { throw ZstdError.bad("jump") }
        let s1 = le(b, s, 2), s2 = le(b, s + 2, 2), s3 = le(b, s + 4, 2)
        let base = s + 6
        let seg = (regen + 3) / 4
        let r4 = regen - 3 * seg
        if r4 < 0 { throw ZstdError.bad("huf seg") }
        let e1 = base + s1, e2 = e1 + s2, e3 = e2 + s3
        if e3 > e { throw ZstdError.bad("huf sizes") }
        try one(base, e1, 0, seg)
        try one(e1, e2, seg, seg)
        try one(e2, e3, 2 * seg, seg)
        try one(e3, e, 3 * seg, r4)
        return res
    }
}
