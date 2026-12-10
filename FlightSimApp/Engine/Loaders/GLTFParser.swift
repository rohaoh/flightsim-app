// glTF/GLB 파서: three/addons/loaders/GLTFLoader.js 의 GLTFParser 를 Swift 로 옮긴 것.
// 지원: 메시(삼각형/스트립/팬/선/점), 스킨(뼈대·역바인드 행렬), 재질(metallic-roughness, 알파 모드, 법선·AO·발광 맵),
//       KHR_texture_basisu(KTX2), KHR_texture_transform, KHR_materials_ior, KHR_materials_specular.
// 정규화 정수 속성(JOINTS/WEIGHTS/COLOR 등)은 0..1 실수로 풀어 normalized=false 로 담는다(three 의 getComponent 와 같은 값).
import Foundation

final class GLTFParser {
    /// PNG/JPEG 같은 일반 이미지 디코더 훅 (Platform 의 ImageIO 구현이 채운다). nil 이면 해당 텍스처는 건너뛴다.
    static var imageDecoder: ((Data, String) -> ImageData?)? = nil

    let data: Data, ktx2: KTX2Loader?
    init(_ d: Data, _ k: KTX2Loader?) { data = d; ktx2 = k }

    private var json: [String: Any] = [:]
    private var bin: Data? = nil
    private var buffers: [Data?] = []
    private var nodeNamesUsed: [String: Int] = [:]
    private var meshRefs: [Int: Int] = [:], meshUses: [Int: Int] = [:]
    private var textureCache: [String: Texture?] = [:]
    private var sourceCache: [Int: Texture] = [:]
    private var materialCache: [Int: Material] = [:]
    private var finalMaterialCache: [String: Material] = [:]
    private var primitiveCache: [String: BufferGeometry] = [:]
    private var nodeCache: [Int: Object3D] = [:]
    private var skinCache: [Int: Skeleton] = [:]
    private var defaultMaterial: MeshStandardMaterial? = nil
    private var hasTextureTransform = false

    // MARK: JSON 헬퍼
    private func arr(_ k: String) -> [[String: Any]] { return (json[k] as? [[String: Any]]) ?? [] }
    private func num(_ v: Any?) -> Double? { if let n = v as? NSNumber { return n.doubleValue }; return v as? Double }
    private func int(_ v: Any?) -> Int? { if let n = v as? NSNumber { return n.intValue }; return v as? Int }
    private func dbls(_ v: Any?) -> [Double]? { return (v as? [Any])?.compactMap { num($0) } }

    // MARK: 진입
    func parse() throws -> GLTF {
        try readContainer()
        guard let asset = json["asset"] as? [String: Any], let ver = asset["version"] as? String, (Double(ver) ?? 0) >= 2 else { throw LoaderError.unsupported("glTF 2.0 이상만 지원") }
        if let req = json["extensionsRequired"] as? [String] {
            for e in req where !["KHR_texture_basisu", "KHR_texture_transform", "KHR_materials_ior", "KHR_materials_specular"].contains(e) {
                throw LoaderError.unsupported("glTF 확장 " + e)
            }
        }
        hasTextureTransform = ((json["extensionsUsed"] as? [String]) ?? []).contains("KHR_texture_transform")
        markDefs()
        let scenes = arr("scenes")
        var out: [Group] = []
        for i in 0..<scenes.count { out.append(try loadScene(i)) }
        let g = GLTF()
        let idx = int(json["scene"]) ?? 0
        g.scenes = out
        g.scene = out.isEmpty ? Group() : out[Swift.min(idx, out.count - 1)]
        g.animations = []
        return g
    }

    private func readContainer() throws {
        let b = [UInt8](data)
        if b.count >= 12 && b[0] == 0x67 && b[1] == 0x6C && b[2] == 0x54 && b[3] == 0x46 {   // "glTF"
            func u32(_ p: Int) -> Int { return Int(b[p]) | Int(b[p + 1]) << 8 | Int(b[p + 2]) << 16 | Int(b[p + 3]) << 24 }
            let total = Swift.min(u32(8), b.count)
            var p = 12
            var jsonData: Data? = nil
            while p + 8 <= total {
                let len = u32(p), type = u32(p + 4)
                p += 8
                if p + len > b.count { throw LoaderError.badFormat("GLB 청크") }
                if type == 0x4E4F534A { jsonData = Data(b[p..<(p + len)]) }
                else if type == 0x004E4942 { bin = Data(b[p..<(p + len)]) }
                p += len + ((4 - len % 4) % 4)
            }
            guard let jd = jsonData, let j = try? JSONSerialization.jsonObject(with: jd) as? [String: Any] else { throw LoaderError.badFormat("GLB JSON") }
            json = j
        } else {
            guard let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw LoaderError.badFormat("glTF JSON") }
            json = j
        }
        for (i, bd) in arr("buffers").enumerated() {
            if let uri = bd["uri"] as? String { buffers.append(Self.dataURI(uri)) }
            else { buffers.append(i == 0 ? bin : nil) }
        }
    }

    private static func dataURI(_ u: String) -> Data? {
        guard u.hasPrefix("data:"), let r = u.range(of: ",") else { return nil }
        let head = u[u.startIndex..<r.lowerBound], body = String(u[r.upperBound...])
        if head.hasSuffix(";base64") { return Data(base64Encoded: body) }
        return body.removingPercentEncoding.flatMap { $0.data(using: .utf8) }
    }

    private func markDefs() {
        var nodes = arr("nodes")
        var meshes = arr("meshes")
        for s in arr("skins") { for j in (s["joints"] as? [Any]) ?? [] { if let i = int(j), i < nodes.count { nodes[i]["isBone"] = true } } }
        for n in nodes {
            if let m = int(n["mesh"]) {
                meshRefs[m, default: 0] += 1; if meshUses[m] == nil { meshUses[m] = 0 }
                if int(n["skin"]) != nil, m < meshes.count { meshes[m]["isSkinnedMesh"] = true }
            }
        }
        json["nodes"] = nodes; json["meshes"] = meshes
    }

    // MARK: 버퍼 / 접근자
    private func bufferView(_ i: Int) throws -> (Data, Int, Int, Int?) {   // (buffer, offset, length, stride)
        let bvs = arr("bufferViews")
        guard i < bvs.count else { throw LoaderError.badFormat("bufferView") }
        let bv = bvs[i]
        guard let bi = int(bv["buffer"]), bi < buffers.count, let buf = buffers[bi] else { throw LoaderError.badFormat("buffer") }
        let off = int(bv["byteOffset"]) ?? 0, len = int(bv["byteLength"]) ?? 0
        if off + len > buf.count { throw LoaderError.badFormat("bufferView 범위") }
        return (buf, off, len, int(bv["byteStride"]))
    }

    private func compInfo(_ t: Int) -> (Int, Bool)? {   // (바이트, 부호 없음)
        switch t { case 5120: return (1, false); case 5121: return (1, true); case 5122: return (2, false); case 5123: return (2, true)
        case 5125: return (4, true); case 5126: return (4, false); default: return nil }
    }
    private func typeSize(_ s: String) -> Int {
        switch s { case "SCALAR": return 1; case "VEC2": return 2; case "VEC3": return 3; case "VEC4": return 4
        case "MAT2": return 4; case "MAT3": return 9; case "MAT4": return 16; default: return 1 }
    }

    /// 접근자를 실수 배열로 읽는다 (정규화 정수는 0..1 / -1..1 로 환산)
    private func readAccessor(_ ai: Int) throws -> (array: [Float], itemSize: Int, count: Int, normalized: Bool) {
        let accs = arr("accessors")
        guard ai < accs.count else { throw LoaderError.badFormat("accessor") }
        let a = accs[ai]
        let itemSize = typeSize(a["type"] as? String ?? "SCALAR")
        let count = int(a["count"]) ?? 0
        guard let ct = int(a["componentType"]), let (eb, unsigned) = compInfo(ct) else { throw LoaderError.badFormat("componentType") }
        let normalized = (a["normalized"] as? Bool) == true
        var out = [Float](repeating: 0, count: count * itemSize)
        func conv(_ raw: Double) -> Float {
            if !normalized || ct == 5126 { return Float(raw) }
            switch ct {
            case 5121: return Float(raw / 255); case 5123: return Float(raw / 65535)
            case 5120: return Float(Swift.max(raw / 127, -1)); case 5122: return Float(Swift.max(raw / 32767, -1))
            default: return Float(raw)
            }
        }
        func read(_ buf: Data, _ p: Int) -> Double {
            switch ct {
            case 5120: return Double(Int8(bitPattern: buf[buf.startIndex + p]))
            case 5121: return Double(buf[buf.startIndex + p])
            case 5122: return Double(Int16(bitPattern: UInt16(buf[buf.startIndex + p]) | UInt16(buf[buf.startIndex + p + 1]) << 8))
            case 5123: return Double(UInt16(buf[buf.startIndex + p]) | UInt16(buf[buf.startIndex + p + 1]) << 8)
            case 5125:
                let v = UInt32(buf[buf.startIndex + p]) | UInt32(buf[buf.startIndex + p + 1]) << 8 | UInt32(buf[buf.startIndex + p + 2]) << 16 | UInt32(buf[buf.startIndex + p + 3]) << 24
                return Double(v)
            default:
                let v = UInt32(buf[buf.startIndex + p]) | UInt32(buf[buf.startIndex + p + 1]) << 8 | UInt32(buf[buf.startIndex + p + 2]) << 16 | UInt32(buf[buf.startIndex + p + 3]) << 24
                return Double(Float(bitPattern: v))
            }
        }
        _ = unsigned
        if let bvi = int(a["bufferView"]) {
            let (buf, off0, len, strideOpt) = try bufferView(bvi)
            let stride = strideOpt ?? 0
            let itemBytes = eb * itemSize
            let step = (stride != 0 && stride != itemBytes) ? stride : itemBytes
            let base = off0 + (int(a["byteOffset"]) ?? 0)
            if count > 0 && base + (count - 1) * step + itemBytes > off0 + len + (0) && base + (count - 1) * step + itemBytes > buf.count { throw LoaderError.badFormat("accessor 범위") }
            for i in 0..<count { for c in 0..<itemSize { out[i * itemSize + c] = conv(read(buf, base + i * step + c * eb)) } }
        }
        if let sp = a["sparse"] as? [String: Any], let si = sp["indices"] as? [String: Any], let sv = sp["values"] as? [String: Any] {
            let scount = int(sp["count"]) ?? 0
            let (ib, io, _, _) = try bufferView(int(si["bufferView"]) ?? 0)
            let (vb, vo, _, _) = try bufferView(int(sv["bufferView"]) ?? 0)
            let ict = int(si["componentType"]) ?? 5123
            let ieb = ict == 5125 ? 4 : (ict == 5121 ? 1 : 2)
            for k in 0..<scount {
                let p = io + (int(si["byteOffset"]) ?? 0) + k * ieb
                var idx = 0
                for b in 0..<ieb { idx |= Int(ib[ib.startIndex + p + b]) << (8 * b) }
                for c in 0..<itemSize { out[idx * itemSize + c] = Float(read(vb, vo + (int(sv["byteOffset"]) ?? 0) + (k * itemSize + c) * eb)) }
            }
        }
        return (out, itemSize, count, normalized)
    }

    private func accessorAttr(_ ai: Int) throws -> BufferAttribute {
        let r = try readAccessor(ai)
        return BufferAttribute(r.array, r.itemSize, false)
    }

    // MARK: 텍스처
    private func loadTexture(_ ti: Int) -> Texture? {
        let texs = arr("textures")
        guard ti < texs.count else { return nil }
        let td = texs[ti]
        var source = int(td["source"])
        if let ext = (td["extensions"] as? [String: Any])?["KHR_texture_basisu"] as? [String: Any], let s = int(ext["source"]) { source = s }
        guard let si = source else { return nil }
        let images = arr("images")
        guard si < images.count else { return nil }
        let sd = images[si]
        let cacheKey = (sd["uri"] as? String ?? String(int(sd["bufferView"]) ?? -1)) + ":" + String(int(td["sampler"]) ?? -1)
        if let c = textureCache[cacheKey] { return c }
        var base: Texture? = nil
        if let cached = sourceCache[si] { base = cached.clone() }
        else {
            var imgData: Data? = nil
            if let bv = int(sd["bufferView"]), let (b, o, l, _) = try? bufferView(bv) { imgData = b.subdata(in: (b.startIndex + o)..<(b.startIndex + o + l)) }
            else if let uri = sd["uri"] as? String { imgData = Self.dataURI(uri) }
            let mime = (sd["mimeType"] as? String) ?? ""
            if let d = imgData {
                if mime == "image/ktx2" || (d.count > 12 && d[d.startIndex + 1] == 0x4B && d[d.startIndex + 2] == 0x54 && d[d.startIndex + 3] == 0x58) {
                    if ktx2 != nil, let t = try? KTX2Decoder.decode(d) { base = t }
                } else if let dec = Self.imageDecoder, let img = dec(d, mime) {
                    let t = Texture(); t.image = img; t.format = RGBAFormat; t.needsUpdate = true; base = t
                }
            }
            if let b = base { sourceCache[si] = b; base = b.clone() }
        }
        guard let texture = base else { textureCache[cacheKey] = .some(nil); return nil }
        texture.flipY = false
        texture.name = (td["name"] as? String) ?? (sd["name"] as? String) ?? ""
        if texture.name == "", let u = sd["uri"] as? String, !u.hasPrefix("data:image/") { texture.name = u }
        let samplers = arr("samplers")
        let sampler: [String: Any] = { if let k = int(td["sampler"]), k < samplers.count { return samplers[k] }; return [:] }()
        let filters: [Int: Int] = [9728: NearestFilter, 9729: LinearFilter, 9984: NearestMipmapNearestFilter, 9985: LinearMipmapNearestFilter, 9986: NearestMipmapLinearFilter, 9987: LinearMipmapLinearFilter]
        let wraps: [Int: Int] = [33071: ClampToEdgeWrapping, 33648: MirroredRepeatWrapping, 10497: RepeatWrapping]
        texture.magFilter = filters[int(sampler["magFilter"]) ?? 0] ?? LinearFilter
        texture.minFilter = filters[int(sampler["minFilter"]) ?? 0] ?? LinearMipmapLinearFilter
        texture.wrapS = wraps[int(sampler["wrapS"]) ?? 0] ?? RepeatWrapping
        texture.wrapT = wraps[int(sampler["wrapT"]) ?? 0] ?? RepeatWrapping
        texture.generateMipmaps = texture.compressed == nil && texture.minFilter != NearestFilter && texture.minFilter != LinearFilter
        textureCache[cacheKey] = .some(texture)
        return texture
    }

    /// assignTexture: 텍스처를 읽고 KHR_texture_transform / colorSpace 를 적용한다
    private func assignTexture(_ mapDef: [String: Any], _ colorSpace: String?) -> Texture? {
        guard let ti = int(mapDef["index"]), var texture = loadTexture(ti) else { return nil }
        if let tc = int(mapDef["texCoord"]), tc > 0 { texture = texture.clone(); texture.userData["channel"] = tc }
        if hasTextureTransform, let tr = (mapDef["extensions"] as? [String: Any])?["KHR_texture_transform"] as? [String: Any] {
            let off = dbls(tr["offset"]), rot = num(tr["rotation"]), scl = dbls(tr["scale"]), tcc = int(tr["texCoord"])
            if !(tcc == nil && off == nil && rot == nil && scl == nil) {
                texture = texture.clone()
                if let c = tcc { texture.userData["channel"] = c }
                if let o = off, o.count >= 2 { texture.offset.set(o[0], o[1]) }
                if let r = rot { texture.rotation = r }
                if let s = scl, s.count >= 2 { texture.repeatV.set(s[0], s[1]) }
                if let r = rot {
                    // glTF 는 T*R*S, three 는 T*S*R 이므로 행렬을 직접 덮어쓴다
                    let c = cos(r), s = sin(r)
                    texture.matrix.set(texture.repeatV.x * c, texture.repeatV.y * s, texture.offset.x,
                                       -texture.repeatV.x * s, texture.repeatV.y * c, texture.offset.y, 0, 0, 1)
                    texture.matrixAutoUpdate = false
                }
                texture.needsUpdate = true
            }
        }
        if let cs = colorSpace { texture.colorSpace = cs }
        return texture
    }

    // MARK: 재질
    private func loadMaterial(_ mi: Int) -> Material {
        if let m = materialCache[mi] { return m }
        let md = arr("materials")[mi]
        let exts = (md["extensions"] as? [String: Any]) ?? [:]
        let ior = exts["KHR_materials_ior"] as? [String: Any]
        let spec = exts["KHR_materials_specular"] as? [String: Any]
        let physical = ior != nil || spec != nil
        let mat: MeshStandardMaterial = physical ? MeshPhysicalMaterial() : MeshStandardMaterial()
        let pbr = (md["pbrMetallicRoughness"] as? [String: Any]) ?? [:]
        mat.color = Color(1, 1, 1); mat.opacity = 1
        if let f = dbls(pbr["baseColorFactor"]), f.count >= 4 { mat.color.setRGB(f[0], f[1], f[2]); mat.opacity = f[3] }
        if let bt = pbr["baseColorTexture"] as? [String: Any] { mat.map = assignTexture(bt, SRGBColorSpace) }
        mat.metalness = num(pbr["metallicFactor"]) ?? 1
        mat.roughness = num(pbr["roughnessFactor"]) ?? 1
        if let mr = pbr["metallicRoughnessTexture"] as? [String: Any] {
            mat.metalnessMap = assignTexture(mr, nil)
            mat.roughnessMap = assignTexture(mr, nil)
        }
        if let p = mat as? MeshPhysicalMaterial {
            if let io = ior { var v = num(io["ior"]) ?? 1.5; if v == 0 { v = 1000 }; p.ior = v }
            if let sp = spec {
                p.specularIntensity = num(sp["specularFactor"]) ?? 1
                if let st = sp["specularTexture"] as? [String: Any] { p.specularIntensityMap = assignTexture(st, nil) }
                let ca = dbls(sp["specularColorFactor"]) ?? [1, 1, 1]
                p.specularColor = Color().setRGB(ca[0], ca[1], ca[2])
                if let sct = sp["specularColorTexture"] as? [String: Any] { p.specularColorMap = assignTexture(sct, SRGBColorSpace) }
            }
        }
        if (md["doubleSided"] as? Bool) == true { mat.side = DoubleSide }
        let alphaMode = (md["alphaMode"] as? String) ?? "OPAQUE"
        if alphaMode == "BLEND" { mat.transparent = true; mat.depthWrite = false }
        else {
            mat.transparent = false
            if alphaMode == "MASK" { mat.alphaTest = num(md["alphaCutoff"]) ?? 0.5 }
        }
        if let nt = md["normalTexture"] as? [String: Any] {
            mat.normalMap = assignTexture(nt, nil)
            mat.normalScale.set(1, 1)
            if let s = num(nt["scale"]) { mat.normalScale.set(s, s) }
        }
        if let ot = md["occlusionTexture"] as? [String: Any] {
            mat.aoMap = assignTexture(ot, nil)
            if let s = num(ot["strength"]) { mat.aoMapIntensity = s }
        }
        if let ef = dbls(md["emissiveFactor"]), ef.count >= 3 { mat.emissive = Color().setRGB(ef[0], ef[1], ef[2]) }
        if let et = md["emissiveTexture"] as? [String: Any] { mat.emissiveMap = assignTexture(et, SRGBColorSpace) }
        if let n = md["name"] as? String, n != "" { mat.name = n }
        if let ex = md["extras"] as? [String: Any] { for (k, v) in ex { mat.userData[k] = v } }
        // 알려지지 않은 확장은 userData.gltfExtensions 로 보관 (addUnknownExtensionsToUserData)
        let known: Set<String> = ["KHR_materials_ior", "KHR_materials_specular", "KHR_texture_transform", "KHR_texture_basisu"]
        for (k, v) in exts where !known.contains(k) {
            var ge = (mat.userData["gltfExtensions"] as? [String: Any]) ?? [:]; ge[k] = v; mat.userData["gltfExtensions"] = ge
        }
        materialCache[mi] = mat
        return mat
    }

    private func defaultMat() -> MeshStandardMaterial {
        if let d = defaultMaterial { return d }
        let m = MeshStandardMaterial()
        m.color = Color(0xffffff); m.emissive = Color(0x000000); m.metalness = 1; m.roughness = 1
        m.transparent = false; m.depthTest = true; m.side = FrontSide
        defaultMaterial = m
        return m
    }

    /// assignFinalMaterial: 정점 색/평면 음영/접선 없음(법선맵 y 뒤집기)에 따라 재질을 복제해 캐시
    private func finalMaterial(_ mat: Material, _ geometry: BufferGeometry) -> Material {
        let useDerivativeTangents = geometry.attributes["tangent"] == nil
        let useVertexColors = geometry.attributes["color"] != nil
        let useFlatShading = geometry.attributes["normal"] == nil
        if useDerivativeTangents || useVertexColors || useFlatShading {
            var key = "ClonedMaterial:" + mat.uuid + ":"
            if useDerivativeTangents { key += "derivative-tangents:" }
            if useVertexColors { key += "vertex-colors:" }
            if useFlatShading { key += "flat-shading:" }
            if let c = finalMaterialCache[key] { return c }
            let c = mat.clone()
            if useVertexColors { c.vertexColors = true }
            if useFlatShading { c.flatShading = true }
            if useDerivativeTangents, let s = c as? MeshStandardMaterial { s.normalScale.y *= -1 }
            finalMaterialCache[key] = c
            return c
        }
        return mat
    }

    // MARK: 지오메트리
    private func primitiveKey(_ p: [String: Any]) -> String {
        var k = ""
        if let i = int(p["indices"]) { k += "indices:" + String(i) + "|" }
        let a = (p["attributes"] as? [String: Any]) ?? [:]
        for n in a.keys.sorted() { k += n + ":" + String(int(a[n]) ?? -1) + "|" }
        k += "mode:" + String(int(p["mode"]) ?? 4)
        return k
    }

    private func loadGeometry(_ p: [String: Any]) throws -> BufferGeometry {
        let key = primitiveKey(p)
        if let g = primitiveCache[key] { return g }
        let g = BufferGeometry()
        let names: [String: String] = ["POSITION": "position", "NORMAL": "normal", "TANGENT": "tangent", "TEXCOORD_0": "uv", "TEXCOORD_1": "uv1",
                                       "TEXCOORD_2": "uv2", "TEXCOORD_3": "uv3", "COLOR_0": "color", "WEIGHTS_0": "skinWeight", "JOINTS_0": "skinIndex"]
        let attrs = (p["attributes"] as? [String: Any]) ?? [:]
        for gn in attrs.keys.sorted() {
            guard let ai = int(attrs[gn]) else { continue }
            g.setAttribute(names[gn] ?? gn.lowercased(), try accessorAttr(ai))
        }
        if let ii = int(p["indices"]) { let r = try readAccessor(ii); g.setIndex(r.array.map { UInt32($0) }) }
        if let ext = p["extras"] as? [String: Any] { for (k, v) in ext { g.userData[k] = v } }
        // computeBounds
        if let pa = int(attrs["POSITION"]) {
            let acc = arr("accessors")[pa]
            if let mn = dbls(acc["min"]), let mx = dbls(acc["max"]), mn.count >= 3, mx.count >= 3 {
                let box = Box3(); box.set(Vector3(mn[0], mn[1], mn[2]), Vector3(mx[0], mx[1], mx[2]))
                g.boundingBox = box
                let sph = Sphere(); box.getCenter(sph.center); sph.radius = box.min.distanceTo(box.max) / 2
                g.boundingSphere = sph
            }
        }
        // 스트립/팬 -> 삼각형
        let mode = int(p["mode"]) ?? 4
        if mode == 5 || mode == 6 {
            var idx: [UInt32]
            if let ix = g.index { idx = ix.array } else { let n = g.attributes["position"]?.count ?? 0; idx = (0..<n).map { UInt32($0) } }
            var out: [UInt32] = []
            if idx.count >= 3 {
                for i in 0..<(idx.count - 2) {
                    if mode == 5 { if i % 2 == 0 { out += [idx[i], idx[i + 1], idx[i + 2]] } else { out += [idx[i + 2], idx[i + 1], idx[i]] } }
                    else { out += [idx[i + 1], idx[i + 2], idx[0]] }
                }
            }
            g.setIndex(out)
        }
        primitiveCache[key] = g
        return g
    }

    private func normalizeSkinWeights(_ g: BufferGeometry) {
        guard let sw = g.attributes["skinWeight"] else { return }
        for i in 0..<sw.count {
            let x = sw.getX(i), y = sw.getY(i), z = sw.getZ(i), w = sw.getW(i)
            let sum = Swift.abs(x) + Swift.abs(y) + Swift.abs(z) + Swift.abs(w)
            if sum != 0 { let s = 1 / sum; sw.setXYZW(i, x * s, y * s, z * s, w * s) }
            else { sw.setXYZW(i, 1, 0, 0, 0) }
        }
    }

    private func sanitize(_ n: String) -> String {
        var r = ""
        for ch in n { if ch.isWhitespace { r.append("_") } else if "[].:/".contains(ch) { continue } else { r.append(ch) } }
        return r
    }
    private func uniqueName(_ original: String) -> String {
        let s = sanitize(original)
        if let c = nodeNamesUsed[s] { nodeNamesUsed[s] = c + 1; return s + "_" + String(c + 1) }
        nodeNamesUsed[s] = 0
        return s
    }

    private func assignExtras(_ o: Object3D, _ d: [String: Any]) { if let ex = d["extras"] as? [String: Any] { for (k, v) in ex { o.userData[k] = v } } }

    // MARK: 메시
    private func loadMesh(_ mi: Int) throws -> Object3D {
        let md = arr("meshes")[mi]
        let prims = (md["primitives"] as? [[String: Any]]) ?? []
        var meshes: [Object3D] = []
        for p in prims {
            let geometry = try loadGeometry(p)
            let material: Material = { if let m = int(p["material"]) { return loadMaterial(m) }; return defaultMat() }()
            let mode = int(p["mode"]) ?? 4
            var mesh: Object3D
            if mode == 4 || mode == 5 || mode == 6 {
                let needsSkinning = (md["isSkinnedMesh"] as? Bool) == true
                let hasSkin = geometry.attributes["skinIndex"] != nil && geometry.attributes["skinWeight"] != nil
                if needsSkinning && hasSkin { mesh = SkinnedMesh(geometry, material) } else { mesh = Mesh(geometry, material) }
                if mesh is SkinnedMesh { normalizeSkinWeights(geometry) }
            } else if mode == 1 { mesh = LineSegments(geometry, LineBasicMaterial()) }
            else if mode == 3 { mesh = Line(geometry, LineBasicMaterial()) }
            else if mode == 2 { mesh = LineLoop(geometry, LineBasicMaterial()) }
            else if mode == 0 { mesh = Points(geometry, PointsMaterial()) }
            else { throw LoaderError.unsupported("primitive mode " + String(mode)) }
            mesh.name = uniqueName((md["name"] as? String) ?? ("mesh_" + String(mi)))
            assignExtras(mesh, md)
            if let m = mesh as? Mesh { m.material = finalMaterial(material, geometry) }
            meshes.append(mesh)
        }
        if meshes.count == 1 { return meshes[0] }
        let group = Group()
        for m in meshes { group.add(m) }
        return group
    }

    private func nodeRef(_ mi: Int, _ obj: Object3D) -> Object3D {
        if (meshRefs[mi] ?? 0) <= 1 { return obj }
        let ref = obj.clone()
        let u = meshUses[mi] ?? 0; meshUses[mi] = u + 1
        ref.name += "_instance_" + String(u)
        return ref
    }

    // MARK: 스킨 / 노드 / 씬
    private func loadSkin(_ si: Int) throws -> Skeleton {
        if let s = skinCache[si] { return s }
        let sd = arr("skins")[si]
        let joints = ((sd["joints"] as? [Any]) ?? []).compactMap { int($0) }
        var inv: [Float]? = nil
        if let ib = int(sd["inverseBindMatrices"]) { inv = try readAccessor(ib).array }
        var bones: [Bone] = [], binv: [Matrix4] = []
        for (i, j) in joints.enumerated() {
            let n = loadNodeShallow(j)
            guard let b = n as? Bone else { continue }
            bones.append(b)
            let m = Matrix4()
            if let iv = inv { m.fromArray(iv, i * 16) }
            binv.append(m)
        }
        let sk = Skeleton(bones, binv)
        skinCache[si] = sk
        return sk
    }

    private func loadNodeShallow(_ ni: Int) -> Object3D {
        if let n = nodeCache[ni] { return n }
        let nd = arr("nodes")[ni]
        let nodeName = (nd["name"] as? String).flatMap { $0.isEmpty ? nil : uniqueName($0) } ?? ""
        var objects: [Object3D] = []
        if let mi = int(nd["mesh"]), let mesh = try? loadMesh(mi) { objects.append(nodeRef(mi, mesh)) }
        var node: Object3D
        if (nd["isBone"] as? Bool) == true { node = Bone() }
        else if objects.count > 1 { node = Group() }
        else if objects.count == 1 { node = objects[0] }
        else { node = Object3D() }
        if objects.count != 1 || !(node === objects[0]) { for o in objects { node.add(o) } }
        if let n = nd["name"] as? String, !n.isEmpty { node.userData["name"] = n; node.name = nodeName }
        assignExtras(node, nd)
        if let m = dbls(nd["matrix"]), m.count >= 16 { node.applyMatrix4(Matrix4().fromArray(m)) }
        else {
            if let t = dbls(nd["translation"]), t.count >= 3 { node.position.fromArray(t) }
            if let r = dbls(nd["rotation"]), r.count >= 4 { node.quaternion.fromArray(r) }
            if let s = dbls(nd["scale"]), s.count >= 3 { node.scale.fromArray(s) }
        }
        nodeCache[ni] = node
        return node
    }

    private var nodeDone: [Int: Object3D] = [:]
    private func loadNode(_ ni: Int) throws -> Object3D {
        if let n = nodeDone[ni] { return n }
        let nd = arr("nodes")[ni]
        let node = loadNodeShallow(ni)
        var children: [Object3D] = []
        for c in ((nd["children"] as? [Any]) ?? []).compactMap({ int($0) }) { children.append(try loadNode(c)) }
        if let si = int(nd["skin"]) {
            let sk = try loadSkin(si)
            node.traverse { m in if let sm = m as? SkinnedMesh { sm.bind(sk, Matrix4()) } }
        }
        for c in children { node.add(c) }
        nodeDone[ni] = node
        return node
    }

    private func loadScene(_ si: Int) throws -> Group {
        let sd = arr("scenes")[si]
        let scene = Group()
        if let n = sd["name"] as? String, !n.isEmpty { scene.name = uniqueName(n) }
        assignExtras(scene, sd)
        for ni in ((sd["nodes"] as? [Any]) ?? []).compactMap({ int($0) }) {
            let node = try loadNode(ni)
            if node.parent != nil { scene.add(node.clone()) } else { scene.add(node) }
        }
        return scene
    }
}
