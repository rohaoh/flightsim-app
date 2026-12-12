// three.js WebGLProgram 대응: 청크 템플릿 + 정의 -> MSL 정점/프래그먼트 소스 + 유니폼 레이아웃 + 바인딩 정보
//
// 흐름: 접두 정의 + 템플릿(onBeforeCompile 치환 반영) -> #include 해석 -> NUM_* 치환 -> 반복 펼치기 -> 조건부 평탄화
//       -> 최상위 항목 분해(선언/구조체/함수) -> 단계별 `Ctx` 구조체(유니폼·varying·attribute 를 멤버로, 청크 함수를 멤버 함수로) 생성
//       -> 진입 함수(vs_main / fs_main) 생성.  `#pragma ctx_begin` 앞(common 뒤 패치 삽입 위치까지)은 전역, 뒤는 Ctx 멤버.
import Foundation

struct VertexAttributeBinding {
    var name: String
    var type: String          // float, float2, float3, float4, float4x4
    var index: Int            // [[attribute(index)]] 첫 번째
    var slots: Int            // float4x4 는 4
    var instanced: Bool
}
struct TextureBinding {
    var name: String
    var kind: String          // "2d", "cube", "depth"
    var count: Int            // 배열 길이(0 = 단일)
    var textureIndex: Int
    var samplerIndex: Int     // -1 = 고정 샘플러(셰이더 내부 constexpr)
}
struct ProgramRequest {
    var vertexSource = "", fragmentSource = ""
    var vertexDefines: [String] = [], fragmentDefines: [String] = []   // "NAME" 또는 "NAME value"
    var numbers: [(String, Int)] = []
    var geometryAttributes: [String: String] = [:]    // 이름 -> MSL 타입
    var instancedAttributes: Set<String> = []
    var extraUniforms: [(name: String, type: String, count: Int)] = []   // 패치/ShaderMaterial 유니폼 (GLSL/MSL 타입 이름)
    var lib: [String: String] = [:]
    var vertexExtra = "", fragmentExtra = ""          // 멤버 영역 끝에 붙이는 코드 (톤매핑 등)
    var isPoints = false
    var name = ""
}
final class ProgramBuild {
    var vertexMSL = "", fragmentMSL = ""
    var scene = UniformSection("UScn"), material = UniformSection("UMat"), object = UniformSection("UObj")
    var structs: [String: MSLStructDef] = [:]
    var textures: [TextureBinding] = []
    var attributes: [VertexAttributeBinding] = []
    var usesBones = false
    var error: String?
}

private let sceneUniformNames: Set<String> = [
    "viewMatrix", "projectionMatrix", "cameraPosition", "isOrthographic", "toneMappingExposure", "fogColor", "fogNear", "fogFar", "fogDensity",
    "ambientLightColor", "lightProbe", "sunLights", "directionalLights", "pointLights", "spotLights", "hemisphereLights", "rectAreaLights",
    "directionalLightShadows", "directionalShadowMatrix", "spotLightShadows", "spotLightMatrix", "pointLightShadows", "pointShadowMatrix",
    "sunLightShadows", "sunShadowMatrix", "sunShadowCascade", "clippingPlanes", "rtFlip",
]
private let objectUniformNames: Set<String> = ["modelMatrix", "modelViewMatrix", "normalMatrix", "bindMatrix", "bindMatrixInverse", "receiveShadow"]
/// 셰이더 안에 고정 샘플러(constexpr)를 쓰는 텍스처
let fixedSamplerTextures: Set<String> = ["dfgLUT", "envMap"]

private struct UDecl { var name: String; var type: String; var count: Int }
private struct VDecl { var name: String; var type: String; var count: Int }
private struct ADecl { var name: String; var type: String }
private struct StageParse {
    var globalText = ""
    var members: [String] = []
    var structs: [MSLStructDef] = []
    var uniforms: [UDecl] = []
    var varyings: [VDecl] = []
    var attributes: [ADecl] = []
    var defines = PPDefines()
}

enum ShaderAssembler {
    // MARK: 최상위 분해

    private enum ItemKind { case directive, decl, structDef, other }
    private struct Item { var kind: ItemKind; var text: String }

    private static func splitItems(_ s: String) -> [Item] {
        var items: [Item] = []
        let c = Array(s.utf8)
        var i = 0
        let n = c.count
        func str(_ a: Int, _ b: Int) -> String { return String(decoding: c[a..<b], as: UTF8.self) }
        while i < n {
            // 공백 건너뛰기
            while i < n && (c[i] == 32 || c[i] == 9 || c[i] == 10 || c[i] == 13) { i += 1 }
            if i >= n { break }
            if c[i] == 47 && i + 1 < n && c[i + 1] == 47 { while i < n && c[i] != 10 { i += 1 }; continue }
            if c[i] == 47 && i + 1 < n && c[i + 1] == 42 { i += 2; while i + 1 < n && !(c[i] == 42 && c[i + 1] == 47) { i += 1 }; i += 2; continue }
            if c[i] == 35 {   // #
                var j = i
                while j < n && c[j] != 10 { j += 1 }
                items.append(Item(kind: .directive, text: str(i, j)))
                i = j; continue
            }
            // 일반 항목
            let start = i
            var brace = 0, paren = 0, bracket = 0
            var sawEq = false, sawBrace = false
            var end = i
            var fin = false
            while i < n && !fin {
                let ch = c[i]
                if ch == 47 && i + 1 < n && c[i + 1] == 47 { while i < n && c[i] != 10 { i += 1 }; continue }
                if ch == 47 && i + 1 < n && c[i + 1] == 42 { i += 2; while i + 1 < n && !(c[i] == 42 && c[i + 1] == 47) { i += 1 }; i += 2; continue }
                switch ch {
                case 40: paren += 1
                case 41: paren -= 1
                case 91: bracket += 1
                case 93: bracket -= 1
                case 61: if brace == 0 && paren == 0 && !(i + 1 < n && c[i + 1] == 61) && !(i > 0 && (c[i - 1] == 61 || c[i - 1] == 33 || c[i - 1] == 60 || c[i - 1] == 62)) { sawEq = true }
                case 123: brace += 1; sawBrace = true
                case 125:
                    brace -= 1
                    if brace == 0 && paren == 0 && !sawEq {
                        // 함수/구조체 끝. 뒤따르는 ; 한 개는 구조체 몫
                        var j = i + 1
                        while j < n && (c[j] == 32 || c[j] == 9) { j += 1 }
                        if j < n && c[j] == 59 { i = j }
                        end = i + 1; fin = true
                    }
                case 59:
                    if brace == 0 && paren == 0 && bracket == 0 { end = i + 1; fin = true }
                default: break
                }
                i += 1
            }
            _ = sawBrace
            if !fin { end = n }
            let text = str(start, end)
            let tt = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if tt.isEmpty { continue }
            if tt.hasPrefix("struct ") || tt.hasPrefix("struct\t") { items.append(Item(kind: .structDef, text: tt)) }
            else if tt.hasPrefix("uniform ") || tt.hasPrefix("varying ") || tt.hasPrefix("attribute ") || tt.hasPrefix("uniform\t") { items.append(Item(kind: .decl, text: tt)) }
            else { items.append(Item(kind: .other, text: tt)) }
        }
        return items
    }

    private static func parseDecl(_ t: String, _ d: PPDefines) -> (kind: String, type: String, name: String, count: Int)? {
        var s = t
        if s.hasSuffix(";") { s.removeLast() }
        var words = s.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" }).map(String.init)
        guard words.count >= 3 else { return nil }
        let kind = words.removeFirst()
        words.removeAll { $0 == "highp" || $0 == "mediump" || $0 == "lowp" || $0 == "flat" || $0 == "smooth" }
        guard words.count >= 2 else { return nil }
        let type = words.removeFirst()
        var rest = words.joined(separator: " ")
        var count = 0
        if let b = rest.firstIndex(of: "["), let e = rest.lastIndex(of: "]") {
            let expr = String(rest[rest.index(after: b)..<e])
            count = max(1, Int(ShaderPP.evalExpr(expr, d)))
            rest = String(rest[rest.startIndex..<b])
        }
        let name = rest.trimmingCharacters(in: .whitespaces)
        return (kind, type, name, count)
    }

    private static func parseStruct(_ t: String) -> MSLStructDef? {
        guard let b = t.firstIndex(of: "{"), let e = t.lastIndex(of: "}") else { return nil }
        let head = t[t.startIndex..<b].split(separator: " ").map(String.init)
        guard head.count >= 2 else { return nil }
        let def = MSLStructDef(head[1])
        let body = t[t.index(after: b)..<e]
        for stmt in body.split(separator: ";") {
            var words = stmt.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" }).map(String.init)
            words.removeAll { $0 == "highp" || $0 == "mediump" || $0 == "lowp" }
            if words.count < 2 { continue }
            let type = words[0]
            var nm = words[1...].joined()
            var count = 0
            if let bi = nm.firstIndex(of: "["), let ei = nm.lastIndex(of: "]") {
                count = Int(nm[nm.index(after: bi)..<ei]) ?? 1
                nm = String(nm[nm.startIndex..<bi])
            }
            def.fields.append((nm, type == "bool" ? "bool" : mslTypeName(type), count))
        }
        return def
    }

    // MARK: 한 단계 처리

    private static func process(_ source: String, _ prefix: [String], _ extra: String, _ req: ProgramRequest, extraUniformDecls: Bool) -> StageParse {
        var text = prefix.map { l -> String in
            if l.hasPrefix("#") || l.hasPrefix("uniform ") || l.hasPrefix("attribute ") || l.hasPrefix("varying ") || l.hasPrefix("//") { return l }
            return "#define " + l
        }.joined(separator: "\n") + "\n"
        text += source.replacingOccurrences(of: "@varying ", with: "varying ").replacingOccurrences(of: "@attribute ", with: "attribute ")
        text += "\n" + extra
        text = ShaderPP.resolveIncludes(text, req.lib)
        text = ShaderPP.replaceNums(text, req.numbers)
        text = ShaderPP.unrollLoops(text)
        var sp = StageParse()
        let flat = ShaderPP.flatten(text, sp.defines)
        let items = splitItems(flat)
        var inCtx = false
        var globalLines: [String] = []
        for it in items {
            switch it.kind {
            case .directive:
                if it.text.hasPrefix("#pragma ctx_begin") { inCtx = true } else { globalLines.append(it.text) }
            case .decl:
                if let d = parseDecl(it.text, sp.defines) {
                    switch d.kind {
                    case "uniform": sp.uniforms.append(UDecl(name: d.name, type: d.type, count: d.count))
                    case "varying": sp.varyings.append(VDecl(name: d.name, type: mslTypeName(d.type), count: d.count))
                    default: sp.attributes.append(ADecl(name: d.name, type: mslTypeName(d.type)))
                    }
                }
            case .structDef:
                if let sd = parseStruct(it.text) { sp.structs.append(sd) }
                if !inCtx { /* 전역에도 필요: 구조체는 공용 머리말에서 한 번만 낸다 */ }
            case .other:
                if inCtx { sp.members.append(it.text) } else { globalLines.append(it.text) }
            }
        }
        sp.globalText = globalLines.joined(separator: "\n")
        return sp
    }

    private static func attrTypeFor(_ name: String, _ vdefs: PPDefines) -> String? {
        switch name {
        case "position", "normal": return "float3"
        case "uv", "uv1", "uv2", "uv3": return "float2"
        case "tangent", "skinIndex", "skinWeight": return "float4"
        default: return nil
        }
    }

    // MARK: 전체 조립

    static func build(_ req: ProgramRequest) -> ProgramBuild {
        let out = ProgramBuild()
        var vp = process(req.vertexSource, req.vertexDefines, req.vertexExtra, req, extraUniformDecls: true)
        var fp = process(req.fragmentSource, req.fragmentDefines, req.fragmentExtra, req, extraUniformDecls: true)
        // 패치/ShaderMaterial 유니폼은 양쪽 단계의 멤버(u.이름)와 텍스처 바인딩으로 노출한다
        do { let ex = req.extraUniforms.map { UDecl(name: $0.name, type: $0.type, count: $0.count) }; vp.uniforms += ex; fp.uniforms += ex }
        // 구조체 합치기 (이름 중복 제거)
        var structOrder: [String] = []
        for s in vp.structs + fp.structs where out.structs[s.name] == nil { out.structs[s.name] = s; structOrder.append(s.name) }
        for n in structOrder { computeStructLayout(out.structs[n]!, out.structs) }
        // 전역 텍스트에서 구조체는 이미 분리됨(items 로). 유니폼 합집합
        var unames: [String] = []
        var utypes: [String: UDecl] = [:]
        for u in vp.uniforms + fp.uniforms + req.extraUniforms.map({ UDecl(name: $0.name, type: $0.type, count: $0.count) }) {
            if utypes[u.name] == nil { unames.append(u.name); utypes[u.name] = u }
        }
        var sceneDecls: [(name: String, type: String, count: Int)] = [], matDecls: [(name: String, type: String, count: Int)] = [], objDecls: [(name: String, type: String, count: Int)] = []
        var texDecls: [UDecl] = []
        for n in unames {
            let u = utypes[n]!
            if isSamplerType(u.type) { texDecls.append(u); continue }
            let e = (name: u.name, type: u.type, count: u.count)
            if sceneUniformNames.contains(n) { sceneDecls.append(e) } else if objectUniformNames.contains(n) { objDecls.append(e) } else { matDecls.append(e) }
        }
        // gl_FragCoord 를 GL 규약(원점이 왼쪽 아래)으로 돌려 주기 위한 대상 높이
        sceneDecls.append((name: "vpHeight", type: "float", count: 0))
        layoutSection(out.scene, sceneDecls, out.structs)
        layoutSection(out.material, matDecls, out.structs)
        layoutSection(out.object, objDecls, out.structs)
        // 텍스처 바인딩 (프래그먼트 단계에서 쓰는 것만)
        var tIdx = 0, sIdx = 0
        let fragTex = fp.uniforms.filter { isSamplerType($0.type) }
        var seenTex = Set<String>()
        for u in fragTex where !seenTex.contains(u.name) {
            seenTex.insert(u.name)
            let kind = u.type == "samplerCube" ? "cube" : (u.type == "sampler2DShadow" ? "depth" : "2d")
            let fixed = fixedSamplerTextures.contains(u.name)
            out.textures.append(TextureBinding(name: u.name, kind: kind, count: u.count, textureIndex: tIdx, samplerIndex: (fixed || kind == "depth") ? -1 : sIdx))
            tIdx += max(1, u.count)
            if !(fixed || kind == "depth") { sIdx += 1 }
        }
        // 정점 attribute
        var attrIdx = 0
        var declaredAttrs: [ADecl] = []
        var seenA = Set<String>()
        for a in vp.attributes where !seenA.contains(a.name) { seenA.insert(a.name); declaredAttrs.append(a) }
        var vinFields: [String] = []
        var attrDefaultInit: [String] = []
        var attrCopy: [String] = []
        for a in declaredAttrs {
            if a.type == "float4x4" {
                if req.geometryAttributes[a.name] != nil {
                    out.attributes.append(VertexAttributeBinding(name: a.name, type: "float4x4", index: attrIdx, slots: 4, instanced: req.instancedAttributes.contains(a.name)))
                    for k in 0..<4 { vinFields.append("float4 " + a.name + "_" + String(k) + " [[attribute(" + String(attrIdx + k) + ")]];") }
                    attrCopy.append("c." + a.name + " = float4x4(in." + a.name + "_0, in." + a.name + "_1, in." + a.name + "_2, in." + a.name + "_3);")
                    attrIdx += 4
                } else { attrDefaultInit.append("c." + a.name + " = float4x4(1.0);") }
                continue
            }
            if let gt = req.geometryAttributes[a.name] {
                out.attributes.append(VertexAttributeBinding(name: a.name, type: gt, index: attrIdx, slots: 1, instanced: req.instancedAttributes.contains(a.name)))
                vinFields.append(gt + " " + a.name + "_in [[attribute(" + String(attrIdx) + ")]];")
                // 선언 타입과 geometry 타입이 다르면 성분 맞추기
                attrCopy.append("c." + a.name + " = " + convertVec(gt, a.type, "in." + a.name + "_in") + ";")
                attrIdx += 1
            } else {
                attrDefaultInit.append("c." + a.name + " = " + zeroValue(a.type, a.name) + ";")
            }
        }
        out.usesBones = vp.members.contains { $0.contains("boneMatrices") }
        let header = sharedHeader(out, structOrder)
        out.vertexMSL = buildVertex(out, vp, header, vinFields, attrCopy, attrDefaultInit, req, structOrder, declaredAttrs)
        out.fragmentMSL = buildFragment(out, fp, header, vp, req, structOrder)
        vp.globalText = ""; fp.globalText = ""
        return out
    }

    private static func zeroValue(_ t: String, _ name: String) -> String {
        switch t {
        case "float": return "0.0"
        case "float2": return "float2(0.0)"
        case "float3": return "float3(0.0)"
        case "float4": return "float4(0.0, 0.0, 0.0, 1.0)"   // WebGL 의 attribute 기본값 (0,0,0,1)
        default: return t + "(0.0)"
        }
    }
    private static func convertVec(_ from: String, _ to: String, _ e: String) -> String {
        if from == to { return e }
        let order = ["float": 1, "float2": 2, "float3": 3, "float4": 4]
        guard let a = order[from], let b = order[to] else { return e }
        if a > b { return e + [".x", ".xy", ".xyz"][b - 1] }
        // 부족한 성분은 (0,0,0,1) 로 채운다 (WebGL 기본 attribute 값)
        let pad = ["0.0", "0.0", "0.0", "1.0"]
        var parts = [e]
        for k in a..<b { parts.append(pad[k]) }
        return to + "(" + parts.joined(separator: ", ") + ")"
    }

    // MARK: 공용 머리말 (두 라이브러리에 동일하게 들어간다)

    private static func sharedHeader(_ b: ProgramBuild, _ structOrder: [String]) -> String {
        var s = MSLPrelude + "\n"
        s += "#define dfdy(x) (-(metal::dfdy(x)))\n"
        s += "constexpr sampler shadowSampler(coord::normalized, filter::linear, address::clamp_to_edge, compare_func::less_equal);\n"
        for n in structOrder {
            let d = b.structs[n]!
            s += "struct " + d.name + " {\n"
            for f in d.fields { s += "    " + f.type + " " + f.name + (f.count > 0 ? "[" + String(f.count) + "]" : "") + ";\n" }
            s += "};\n"
        }
        for sec in [b.scene, b.material, b.object] {
            s += "struct " + sec.structName + " {\n"
            for f in sec.fields { s += "    " + f.type + " " + f.name + (f.count > 0 ? "[" + String(f.count) + "]" : "") + ";\n" }
            if sec.fields.isEmpty { s += "    float _pad;\n" }
            s += "};\n"
        }
        return s
    }

    private static func sectionOf(_ b: ProgramBuild, _ name: String) -> (UniformSection, String)? {
        if b.scene.byName[name] != nil { return (b.scene, "S") }
        if b.material.byName[name] != nil { return (b.material, "M") }
        if b.object.byName[name] != nil { return (b.object, "O") }
        return nil
    }

    private static func uniformMembers(_ b: ProgramBuild, _ sp: StageParse) -> (members: String, load: String) {
        var m = "", l = ""
        var seen = Set<String>()
        for u in sp.uniforms where !isSamplerType(u.type) && !seen.contains(u.name) {
            seen.insert(u.name)
            guard let (sec, v) = sectionOf(b, u.name), let f = sec.field(u.name) else { continue }
            let ct = u.type == "bool" ? "bool" : mslTypeName(u.type)
            m += "    " + ct + " " + u.name + (u.count > 0 ? "[" + String(u.count) + "]" : "") + ";\n"
            if u.count > 0 {
                l += "        for (int i = 0; i < " + String(u.count) + "; i++) " + u.name + "[i] = " + v + "." + u.name + "[i];\n"
            } else if f.isBool || u.type == "bool" {
                l += "        " + u.name + " = " + v + "." + u.name + " != 0;\n"
            } else {
                l += "        " + u.name + " = " + v + "." + u.name + ";\n"
            }
        }
        return (m, l)
    }

    private static func stripU(_ s: String) -> String {
        guard let rx = try? NSRegularExpression(pattern: #"\bu\.(?=[A-Za-z_])"#) else { return s }
        return rx.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length), withTemplate: "")
    }

    private static func memberCode(_ sp: StageParse, extraParam: String) -> String {
        var s = ""
        for m in sp.members {
            if m.hasPrefix("void main") {
                var t = m
                if let r = t.range(of: "void main") { t.replaceSubrange(r, with: "void main_") }
                s += "    " + stripU(t) + "\n"
            } else {
                s += "    " + stripU(m) + "\n"
            }
        }
        return s
    }

    // MARK: 정점 단계

    private static func buildVertex(_ b: ProgramBuild, _ sp: StageParse, _ header: String, _ vinFields: [String], _ attrCopy: [String], _ attrDefault: [String],
                                    _ req: ProgramRequest, _ structOrder: [String], _ attrs: [ADecl]) -> String {
        var s = header
        // 전역 (구조체는 공용 머리말에 있으므로 제외: splitItems 에서 구조체는 별도 항목)
        s += sp.globalText + "\n"
        let (um, ul) = uniformMembers(b, sp)
        // varyings
        var vout = "struct VOut {\n    float4 gl_Position [[position]];\n"
        if req.isPoints { vout += "    float gl_PointSize [[point_size]];\n" }
        var copyOut = ""
        var vseen = Set<String>()
        var vm = ""
        for v in sp.varyings where !vseen.contains(v.name) {
            vseen.insert(v.name)
            vm += "    " + v.type + " " + v.name + (v.count > 0 ? "[" + String(v.count) + "]" : "") + ";\n"
            if v.count > 0 {
                for i in 0..<v.count {
                    vout += "    " + v.type + " " + v.name + "_" + String(i) + " [[user(" + v.name + "_" + String(i) + ")]];\n"
                    copyOut += "        o." + v.name + "_" + String(i) + " = c." + v.name + "[" + String(i) + "];\n"
                }
            } else {
                vout += "    " + v.type + " " + v.name + " [[user(" + v.name + ")]];\n"
                copyOut += "        o." + v.name + " = c." + v.name + ";\n"
            }
        }
        vout += "};\n"
        s += vout
        if vinFields.isEmpty { s += "struct VIn { float _unused [[attribute(15)]]; };\n" } else {
            s += "struct VIn {\n" + vinFields.map { "    " + $0 }.joined(separator: "\n") + "\n};\n"
        }
        var am = ""
        for a in attrs { am += "    " + a.type + " " + a.name + ";\n" }
        s += "struct VCtx {\n"
        s += "    float4 gl_Position; float gl_PointSize;\n"
        s += "    constant float4x4* boneMatrices;\n"
        s += um + am + vm
        s += memberCode(sp, extraParam: "")
        s += "    void load(constant UScn& S, constant UMat& M, constant UObj& O) {\n" + ul + "    }\n"
        s += "};\n"
        s += "vertex VOut vs_main(VIn in [[stage_in]], constant UScn& S [[buffer(0)]], constant UMat& M [[buffer(1)]], constant UObj& O [[buffer(2)]], constant float4x4* bones [[buffer(3)]]) {\n"
        s += "    VCtx c; c.load(S, M, O); c.boneMatrices = bones; c.gl_Position = float4(0.0); c.gl_PointSize = 1.0;\n"
        for l in attrDefault { s += "    " + l + "\n" }
        for l in attrCopy { s += "    " + l + "\n" }
        s += "    c.main_();\n"
        s += "    VOut o;\n    o.gl_Position = c.gl_Position;\n    o.gl_Position.z = (o.gl_Position.z + o.gl_Position.w) * 0.5;\n"
        if req.isPoints { s += "    o.gl_PointSize = c.gl_PointSize;\n" }
        s += copyOut
        s += "    return o;\n}\n"
        return s
    }

    // MARK: 프래그먼트 단계

    private static func buildFragment(_ b: ProgramBuild, _ sp: StageParse, _ header: String, _ vsp: StageParse, _ req: ProgramRequest, _ structOrder: [String]) -> String {
        var s = header
        s += sp.globalText + "\n"
        let (um, ul) = uniformMembers(b, sp)
        var fin = "struct FIn {\n    float4 gl_Position [[position]];\n"
        var vm = "", copyIn = ""
        var vseen = Set<String>()
        for v in sp.varyings where !vseen.contains(v.name) {
            vseen.insert(v.name)
            vm += "    " + v.type + " " + v.name + (v.count > 0 ? "[" + String(v.count) + "]" : "") + ";\n"
            if v.count > 0 {
                for i in 0..<v.count {
                    fin += "    " + v.type + " " + v.name + "_" + String(i) + " [[user(" + v.name + "_" + String(i) + ")]];\n"
                    copyIn += "    c." + v.name + "[" + String(i) + "] = in." + v.name + "_" + String(i) + ";\n"
                }
            } else {
                fin += "    " + v.type + " " + v.name + " [[user(" + v.name + ")]];\n"
                copyIn += "    c." + v.name + " = in." + v.name + ";\n"
            }
        }
        fin += "};\n"
        s += fin
        var tm = "", params = "", tcopy = ""
        for t in b.textures {
            switch t.kind {
            case "cube":
                tm += "    texturecube<float> t_" + t.name + "; sampler s_" + t.name + ";\n"
                params += ", texturecube<float> t_" + t.name + " [[texture(" + String(t.textureIndex) + ")]]"
                tcopy += "    c.t_" + t.name + " = t_" + t.name + ";\n"
            case "depth":
                let ty = t.count > 0 ? "array<depth2d<float>, " + String(t.count) + ">" : "depth2d<float>"
                tm += "    " + ty + " " + t.name + ";\n"
                params += ", " + ty + " " + t.name + " [[texture(" + String(t.textureIndex) + ")]]"
                tcopy += "    c." + t.name + " = " + t.name + ";\n"
            default:
                tm += "    texture2d<float> t_" + t.name + "; sampler s_" + t.name + ";\n"
                params += ", texture2d<float> t_" + t.name + " [[texture(" + String(t.textureIndex) + ")]]"
                tcopy += "    c.t_" + t.name + " = t_" + t.name + ";\n"
            }
            if t.kind != "depth" {
                if t.samplerIndex >= 0 {
                    params += ", sampler s_" + t.name + " [[sampler(" + String(t.samplerIndex) + ")]]"
                    tcopy += "    c.s_" + t.name + " = s_" + t.name + ";\n"
                } else {
                    tcopy += "    { constexpr sampler fs(coord::normalized, filter::linear, mip_filter::linear, address::clamp_to_edge); c.s_" + t.name + " = fs; }\n"
                }
            }
        }
        s += "struct FCtx {\n"
        s += "    float4 gl_FragCoord; bool gl_FrontFacing; float2 gl_PointCoord; float4 gl_FragColor;\n"
        s += um + tm + vm
        s += memberCode(sp, extraParam: "")
        s += "    void load(constant UScn& S, constant UMat& M, constant UObj& O) {\n" + ul + "    }\n"
        s += "};\n"
        s += "fragment float4 fs_main(FIn in [[stage_in]], bool front [[front_facing]], float2 pcoord [[point_coord]], constant UScn& S [[buffer(0)]], constant UMat& M [[buffer(1)]], constant UObj& O [[buffer(2)]]" + params + ") {\n"
        s += "    FCtx c; c.load(S, M, O);\n"
        s += "    c.gl_FragCoord = float4(in.gl_Position.x, S.vpHeight - in.gl_Position.y, in.gl_Position.z, in.gl_Position.w); c.gl_FrontFacing = front; c.gl_PointCoord = pcoord; c.gl_FragColor = float4(0.0);\n"
        s += copyIn + tcopy
        s += "    c.main_();\n    return c.gl_FragColor;\n}\n"
        return s
    }
}
