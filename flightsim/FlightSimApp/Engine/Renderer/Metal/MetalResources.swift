// GPU 자원: 지오메트리 버퍼, 텍스처 올리기, 샘플러, 렌더 대상 생성
import Foundation
#if canImport(Metal)
import Metal
#endif

final class AttrBuf {
    var bufs: [MTLBuffer?]; var versions: [Int]; let dynamic: Bool
    init(dynamic: Bool) { self.dynamic = dynamic; bufs = dynamic ? [nil, nil, nil] : [nil]; versions = dynamic ? [-1, -1, -1] : [-1] }
}
final class GeometryGPU {
    /// 이 GPU 자원을 만든 지오메트리. 지오메트리가 dispose() 없이 해제되고 같은 주소에 새 지오메트리가 생기면 ObjectIdentifier 가 같아지므로, 소유자 일치로 확인한다
    weak var owner: BufferGeometry?
    var attrs: [String: AttrBuf] = [:]
    var index: MTLBuffer?, indexVersion = -1, indexCount = 0, indexIs32 = false
    var id = 0
}
/// 텍스처 한 개의 GPU 쪽 상태 (캔버스처럼 자주 바뀌는 것은 3장 순환)
final class TextureGPU {
    var slots: [MTLTexture?] = [nil], versions: [Int] = [-1]
    var ring = false
    var format = MTLPixelFormat.rgba8Unorm
    var levels = 1
}

extension MetalRenderer {
    func setupDefaults() {
        whiteTex = makeTexture2D(1, 1, .rgba8Unorm, samples: 1, renderTarget: false, sampled: true)
        var px: [UInt8] = [0, 0, 0, 255]
        whiteTex?.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &px, bytesPerRow: 4)
        let cd = MTLTextureDescriptor.textureCubeDescriptor(pixelFormat: .rgba8Unorm, size: 1, mipmapped: false)
        whiteCube = device.makeTexture(descriptor: cd)
        for f in 0..<6 { whiteCube?.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, slice: f, withBytes: &px, bytesPerRow: 4, bytesPerImage: 4) }
        whiteDepth = makeTexture2D(1, 1, .depth32Float, samples: 1, renderTarget: true, sampled: true)
        dfgTex = makeDFGTexture()
    }

    func makeTexture2D(_ w: Int, _ h: Int, _ f: MTLPixelFormat, samples: Int, renderTarget: Bool, sampled: Bool, mipmapped: Bool = false) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: Swift.max(1, w), height: Swift.max(1, h), mipmapped: mipmapped)
        if samples > 1 { d.textureType = .type2DMultisample; d.sampleCount = samples }
        var u: MTLTextureUsage = []
        if renderTarget { u.insert(.renderTarget) }
        if sampled { u.insert(.shaderRead) }
        d.usage = u
        d.storageMode = (renderTarget && !sampled) || renderTarget ? .private : .shared
        if !renderTarget { d.storageMode = .shared }
        return device.makeTexture(descriptor: d)
    }

    // MARK: 렌더 대상

    func colorFormat(_ t: Texture) -> MTLPixelFormat {
        switch (t.type, t.format) {
        case (HalfFloatType, RedFormat): return .r16Float
        case (HalfFloatType, RGFormat): return .rg16Float
        case (HalfFloatType, _): return .rgba16Float
        case (FloatType, RedFormat): return .r32Float
        case (FloatType, RGFormat): return .rg32Float
        case (FloatType, _): return .rgba32Float
        case (_, RedFormat): return .r8Unorm
        case (_, RGFormat): return .rg8Unorm
        default: return .rgba8Unorm
        }
    }

    func target(for rt: RenderTarget) -> TargetGPU {
        if let g = rt.gpuHandle as? TargetGPU, g.width == rt.width, g.height == rt.height { if rt.texture.gpuHandle !== g { rt.texture.gpuHandle = g }; return g }
        let g = TargetGPU()
        g.width = Swift.max(1, rt.width); g.height = Swift.max(1, rt.height)
        g.colorFormat = colorFormat(rt.texture)
        var s = rt.samples
        if s > 1 { s = device.supportsTextureSampleCount(4) && s >= 4 ? 4 : (device.supportsTextureSampleCount(2) ? 2 : 1) } else { s = 1 }
        g.samples = s
        let depthOnly = rt.texture.userData["depthOnly"] as? Bool ?? false
        if !depthOnly { g.color = makeTexture2D(g.width, g.height, g.colorFormat, samples: 1, renderTarget: true, sampled: true) }
        if s > 1 && !depthOnly { g.msaa = makeTexture2D(g.width, g.height, g.colorFormat, samples: s, renderTarget: true, sampled: false) }
        if rt.depthBuffer || rt.depthTexture != nil {
            let sampled = rt.depthTexture != nil && s == 1
            g.depth = makeTexture2D(g.width, g.height, .depth32Float, samples: s, renderTarget: true, sampled: sampled)
            g.depthFormat = .depth32Float; g.depthSampleable = sampled
            if let dt = rt.depthTexture, let d = g.depth { dt.gpuHandle = DepthGPU(d) }
        }
        rt.gpuHandle = g; rt.texture.gpuHandle = g
        info.memory.textures += 1
        return g
    }

    // MARK: 지오메트리

    func geometryGPU(_ g: BufferGeometry) -> GeometryGPU {
        let id = ObjectIdentifier(g)
        if let x = geoGPU[id] {
            if x.owner === g { return x }
            // 주소 재사용: 옛 지오메트리의 버퍼/버전을 물려받으면 엉뚱한 도형이 그려진다. 버리고 새로 만든다
            geoGPU.removeValue(forKey: id); info.memory.geometries -= 1
        }
        let x = GeometryGPU(); x.owner = g; nextGeoId += 1; x.id = nextGeoId
        geoGPU[id] = x; info.memory.geometries += 1
        g.onDispose = { [weak self] gg in
            guard let self = self, let cur = self.geoGPU[ObjectIdentifier(gg)], cur.owner === gg else { return }
            self.geoGPU.removeValue(forKey: ObjectIdentifier(gg)); self.info.memory.geometries -= 1
        }
        return x
    }

    func attributeBuffer(_ gg: GeometryGPU, _ name: String, _ a: BufferAttribute) -> MTLBuffer? {
        let ab: AttrBuf
        if let x = gg.attrs[name] { ab = x } else { ab = AttrBuf(dynamic: a.usage != .static || a is InstancedBufferAttribute && a.usage != .static); gg.attrs[name] = ab }
        let slot = ab.dynamic ? frameIndex % 3 : 0
        let bytes = a.array.count * 4
        if bytes == 0 { return nil }
        if ab.bufs[slot] != nil && ab.versions[slot] == a.version { return ab.bufs[slot] }
        if ab.dynamic, let b = ab.bufs[slot], b.length >= bytes {
            a.array.withUnsafeBytes { _ = memcpy(b.contents(), $0.baseAddress!, bytes) }
        } else {
            ab.bufs[slot] = a.array.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: bytes, options: .storageModeShared) }
        }
        ab.versions[slot] = a.version
        return ab.bufs[slot]
    }

    func indexBuffer(_ gg: GeometryGPU, _ ib: IndexBuffer) -> MTLBuffer? {
        if gg.index != nil && gg.indexVersion == ib.version && gg.indexCount == ib.array.count { return gg.index }
        let n = ib.array.count
        if n == 0 { return nil }
        let is32 = (ib.array.max() ?? 0) > 65535
        gg.indexIs32 = is32; gg.indexCount = n; gg.indexVersion = ib.version
        if is32 { gg.index = ib.array.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: n * 4, options: .storageModeShared) } }
        else { let a16 = ib.array.map { UInt16($0) }; gg.index = a16.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: n * 2, options: .storageModeShared) } }
        return gg.index
    }

    // MARK: 텍스처

    func mipCount(_ w: Int, _ h: Int) -> Int { var n = 1, m = Swift.max(w, h); while m > 1 { m /= 2; n += 1 }; return n }
    func isMipFilter(_ f: Int) -> Bool { return f == NearestMipmapNearestFilter || f == NearestMipmapLinearFilter || f == LinearMipmapNearestFilter || f == LinearMipmapLinearFilter }

    /// 샘플링할 MTLTexture 를 돌려준다 (필요하면 올린다)
    func gpuTexture(_ t: Texture, forSampling: Bool, asRenderTarget: Bool = false) -> MTLTexture? {
        if let tg = t.gpuHandle as? TargetGPU { return tg.color }
        let g: TextureGPU
        if let x = t.gpuHandle as? TextureGPU { g = x } else { g = TextureGPU(); t.gpuHandle = g; info.memory.textures += 1 }
        let ring = t.canvas != nil
        if ring != g.ring || (ring && g.slots.count != 3) { g.ring = ring; g.slots = ring ? [nil, nil, nil] : [nil]; g.versions = ring ? [-1, -1, -1] : [-1] }
        let slot = ring ? frameIndex % 3 : 0
        if g.slots[slot] != nil && g.versions[slot] == t.version && !asRenderTarget { return g.slots[slot] }
        if g.slots[slot] != nil && g.versions[slot] == t.version { return g.slots[slot] }
        upload(t, g, slot, asRenderTarget)
        return g.slots[slot]
    }

    private func upload(_ t: Texture, _ g: TextureGPU, _ slot: Int, _ asRT: Bool) {
        var w = t.width, h = t.height
        if w <= 0 || h <= 0 { g.slots[slot] = whiteTex; g.versions[slot] = t.version; return }
        let srgb = t.colorSpace == SRGBColorSpace
        // 원본 바이트 준비 (RGBA8 / 부동소수)
        var levels: [(w: Int, h: Int, data: Data)] = []
        var pf = MTLPixelFormat.rgba8Unorm
        var bpp = 4
        func flipRows(_ d: [UInt8], _ w: Int, _ h: Int, _ bytes: Int) -> [UInt8] {
            if !t.flipY { return d }
            var o = [UInt8](repeating: 0, count: d.count); let rb = w * bytes
            for y in 0..<h { let s = (h - 1 - y) * rb; for x in 0..<rb { o[y * rb + x] = d[s + x] } }
            return o
        }
        if let c = t.compressed {
            pf = c.srgb ? .rgba8Unorm_srgb : .rgba8Unorm
            var lw = c.width, lh = c.height
            for lv in c.levels { levels.append((lw, lh, t.flipY ? Data(flipRows([UInt8](lv), lw, lh, 4)) : lv)); lw = Swift.max(1, lw / 2); lh = Swift.max(1, lh / 2) }
        } else if let cv = t.canvas {
            let px = cv.backend.readPixels()
            pf = srgb ? .rgba8Unorm_srgb : .rgba8Unorm
            levels.append((cv.width, cv.height, Data(flipRows(px, cv.width, cv.height, 4)))); w = cv.width; h = cv.height
        } else if let d = t as? DataTexture {
            let comps: Int
            switch t.format { case RedFormat: comps = 1; case RGFormat: comps = 2; case RGBFormat: comps = 3; default: comps = 4 }
            if let f = d.rawFloat {
                pf = comps == 1 ? .r32Float : comps == 2 ? .rg32Float : .rgba32Float
                var a = f
                if comps == 3 { a = []; a.reserveCapacity(w * h * 4); for i in 0..<(w * h) { a += [f[i * 3], f[i * 3 + 1], f[i * 3 + 2], 1] } }
                levels.append((w, h, a.withUnsafeBytes { Data($0) }))
            } else if let hf = d.rawHalf {
                pf = comps == 1 ? .r16Float : comps == 2 ? .rg16Float : .rgba16Float
                var a = hf
                if comps == 3 { a = []; for i in 0..<(w * h) { a += [hf[i * 3], hf[i * 3 + 1], hf[i * 3 + 2], 0x3C00] } }
                levels.append((w, h, a.withUnsafeBytes { Data($0) }))
            } else if let by = d.rawBytes {
                pf = comps == 1 ? .r8Unorm : comps == 2 ? .rg8Unorm : (srgb ? .rgba8Unorm_srgb : .rgba8Unorm)
                var a = by
                if comps == 3 { a = []; a.reserveCapacity(w * h * 4); for i in 0..<(w * h) { a += [by[i * 3], by[i * 3 + 1], by[i * 3 + 2], 255] } }
                bpp = comps == 1 ? 1 : comps == 2 ? 2 : 4
                levels.append((w, h, Data(flipRows(a, w, h, bpp))))
            }
        } else if let im = t.image {
            pf = srgb ? .rgba8Unorm_srgb : .rgba8Unorm
            levels.append((im.width, im.height, Data(flipRows(im.data, im.width, im.height, 4))))
            for m in t.mipmaps { levels.append((m.width, m.height, Data(flipRows(m.data, m.width, m.height, 4)))) }
        }
        if levels.isEmpty { g.slots[slot] = whiteTex; g.versions[slot] = t.version; return }
        let wantMips = t.generateMipmaps && isMipFilter(t.minFilter) && levels.count == 1 && !asRT && ProcessInfo.processInfo.environment["FS_NOMIPS"] == nil // TEMP-NOMIPS
        let nMips = levels.count > 1 ? levels.count : (wantMips ? mipCount(levels[0].w, levels[0].h) : 1)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: pf, width: levels[0].w, height: levels[0].h, mipmapped: false)
        d.mipmapLevelCount = nMips
        d.usage = asRT ? [.shaderRead, .renderTarget] : [.shaderRead]
        d.storageMode = .shared
        guard let tex = device.makeTexture(descriptor: d) else { g.slots[slot] = whiteTex; return }
        let isF32 = pf == .rgba32Float, isHalf = pf == .rgba16Float
        let rowBytes: (Int) -> Int = { w in
            switch pf { case .rgba32Float: return w * 16; case .rg32Float: return w * 8; case .r32Float: return w * 4; case .rgba16Float: return w * 8; case .rg16Float: return w * 4; case .r16Float: return w * 2; case .r8Unorm: return w; case .rg8Unorm: return w * 2; default: return w * 4 } }
        _ = isF32; _ = isHalf
        for (i, lv) in levels.enumerated() {
            lv.data.withUnsafeBytes { p in tex.replace(region: MTLRegionMake2D(0, 0, lv.w, lv.h), mipmapLevel: i, slice: 0, withBytes: p.baseAddress!, bytesPerRow: rowBytes(lv.w), bytesPerImage: 0) }
        }
        if wantMips { pendingMips.append(tex) }
        g.slots[slot] = tex; g.versions[slot] = t.version; g.format = pf; g.levels = nMips
    }

    // MARK: 샘플러

    func sampler(_ t: Texture?, hasMips: Bool) -> MTLSamplerState {
        let wS = t?.wrapS ?? ClampToEdgeWrapping, wT = t?.wrapT ?? ClampToEdgeWrapping
        let mag = t?.magFilter ?? LinearFilter, min = t?.minFilter ?? LinearFilter, an = Swift.max(1, Swift.min(16, t?.anisotropy ?? 1))
        let key = (wS - 1000) | ((wT - 1000) << 2) | ((mag - 1003) << 4) | ((min - 1003) << 8) | (an << 12) | (hasMips ? 1 << 20 : 0)
        if let s = samplerCache[key] { return s }
        let d = MTLSamplerDescriptor()
        func mode(_ w: Int) -> MTLSamplerAddressMode { return w == RepeatWrapping ? .repeat : (w == MirroredRepeatWrapping ? .mirrorRepeat : .clampToEdge) }
        d.sAddressMode = mode(wS); d.tAddressMode = mode(wT)
        d.magFilter = mag == NearestFilter ? .nearest : .linear
        d.minFilter = (min == NearestFilter || min == NearestMipmapNearestFilter || min == NearestMipmapLinearFilter) ? .nearest : .linear
        if hasMips && isMipFilter(min) { d.mipFilter = (min == NearestMipmapNearestFilter || min == LinearMipmapNearestFilter) ? .nearest : .linear } else { d.mipFilter = .notMipmapped }
        d.maxAnisotropy = an
        let s = device.makeSamplerState(descriptor: d)!
        samplerCache[key] = s
        return s
    }
}
