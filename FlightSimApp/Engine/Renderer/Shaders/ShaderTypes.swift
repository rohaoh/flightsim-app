// 셰이더 유니폼 레이아웃(MSL 구조체 배치 규칙) 계산
import Foundation

/// MSL 타입 이름으로 정규화 (GLSL 이름도 받는다)
func mslTypeName(_ t: String) -> String {
    switch t {
    case "vec2": return "float2"
    case "vec3": return "float3"
    case "vec4": return "float4"
    case "mat2": return "float2x2"
    case "mat3": return "float3x3"
    case "mat4": return "float4x4"
    case "ivec2": return "int2"
    case "ivec3": return "int3"
    case "ivec4": return "int4"
    case "bool": return "int"          // 유니폼 버퍼에서는 bool 을 int 로 둔다
    case "sampler2D": return "texture2d<float>"
    case "samplerCube": return "texturecube<float>"
    case "sampler2DShadow": return "depth2d<float>"
    default: return t
    }
}
func isSamplerType(_ t: String) -> Bool { return t == "sampler2D" || t == "samplerCube" || t == "sampler2DShadow" || t == "texture2d<float>" || t == "texturecube<float>" || t == "depth2d<float>" }

struct MSLLayoutInfo { var size: Int; var align: Int }
func scalarLayout(_ t: String) -> MSLLayoutInfo? {
    switch mslTypeName(t) {
    case "float", "int", "uint": return MSLLayoutInfo(size: 4, align: 4)
    case "float2", "int2", "uint2": return MSLLayoutInfo(size: 8, align: 8)
    case "float3", "int3", "uint3", "float4", "int4", "uint4": return MSLLayoutInfo(size: 16, align: 16)
    case "float2x2": return MSLLayoutInfo(size: 16, align: 8)
    case "float3x3": return MSLLayoutInfo(size: 48, align: 16)
    case "float4x4": return MSLLayoutInfo(size: 64, align: 16)
    default: return nil
    }
}
func alignUp(_ v: Int, _ a: Int) -> Int { return (v + a - 1) / a * a }

/// 구조체 정의 (hoist 된 `struct Name { type field; ... };`)
final class MSLStructDef {
    let name: String
    var fields: [(name: String, type: String, count: Int)] = []   // count 0 = 스칼라
    var offsets: [Int] = []
    var size = 0, align = 1
    init(_ n: String) { name = n }
}

/// 유니폼 필드 (구조체 안의 위치 포함)
struct UniformField {
    var name: String
    var type: String        // MSL 타입 이름 또는 구조체 이름
    var count: Int          // 0 = 스칼라, N = 배열 길이
    var offset: Int
    var stride: Int         // 배열 원소 간격(스칼라면 size)
    var structDef: MSLStructDef?
    var isBool: Bool
}

/// 한 개 유니폼 섹션(UScn / UMat / UObj)의 배치
final class UniformSection {
    let structName: String
    var fields: [UniformField] = []
    var size = 0
    var byName: [String: Int] = [:]
    init(_ n: String) { structName = n }
    func field(_ n: String) -> UniformField? { if let i = byName[n] { return fields[i] }; return nil }
}

func computeStructLayout(_ s: MSLStructDef, _ structs: [String: MSLStructDef]) {
    var off = 0, al = 1
    s.offsets = []
    for f in s.fields {
        let (sz, a) = typeSizeAlign(f.type, structs)
        let stride = alignUp(sz, a)
        off = alignUp(off, a)
        s.offsets.append(off)
        off += f.count > 0 ? stride * f.count : sz
        al = max(al, a)
    }
    s.align = al
    s.size = alignUp(off, al)
}
func typeSizeAlign(_ t: String, _ structs: [String: MSLStructDef]) -> (Int, Int) {
    if let l = scalarLayout(t) { return (l.size, l.align) }
    if let s = structs[t] { return (s.size, s.align) }
    return (4, 4)
}

func layoutSection(_ sec: UniformSection, _ decls: [(name: String, type: String, count: Int)], _ structs: [String: MSLStructDef]) {
    var off = 0
    for d in decls {
        let t = mslTypeName(d.type)
        let (sz, a) = typeSizeAlign(t, structs)
        let stride = alignUp(sz, a)
        off = alignUp(off, a)
        let f = UniformField(name: d.name, type: t, count: d.count, offset: off, stride: stride, structDef: structs[t], isBool: d.type == "bool")
        sec.byName[d.name] = sec.fields.count
        sec.fields.append(f)
        off += d.count > 0 ? stride * d.count : sz
    }
    sec.size = alignUp(max(off, 16), 16)
}
