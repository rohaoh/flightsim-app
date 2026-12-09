// three.js BufferAttribute / BufferGeometry 대응
import Foundation

class BufferAttribute {
    var array: [Float]
    var itemSize: Int
    var normalized = false
    var usage: Usage = .static
    var version = 0
    var name = ""
    var updateRanges: [(start: Int, count: Int)] = []
    enum Usage { case `static`, dynamic, stream }
    var needsUpdate: Bool { get { return false } set { if newValue { version += 1 } } }
    init(_ array: [Float], _ itemSize: Int, _ normalized: Bool = false) { self.array = array; self.itemSize = itemSize; self.normalized = normalized }
    init(_ array: [Double], _ itemSize: Int, _ normalized: Bool = false) { self.array = array.map { Float($0) }; self.itemSize = itemSize; self.normalized = normalized }
    init(_ array: [Int], _ itemSize: Int, _ normalized: Bool = false) { self.array = array.map { Float($0) }; self.itemSize = itemSize; self.normalized = normalized }
    var count: Int { return itemSize == 0 ? 0 : array.count / itemSize }
    @discardableResult func setUsage(_ u: Usage) -> BufferAttribute { usage = u; return self }
    func getX(_ i: Int) -> Double { return Double(array[i * itemSize]) }
    func getY(_ i: Int) -> Double { return Double(array[i * itemSize + 1]) }
    func getZ(_ i: Int) -> Double { return Double(array[i * itemSize + 2]) }
    func getW(_ i: Int) -> Double { return Double(array[i * itemSize + 3]) }
    func getComponent(_ i: Int, _ c: Int) -> Double { return Double(array[i * itemSize + c]) }
    @discardableResult func setX(_ i: Int, _ v: Double) -> BufferAttribute { array[i * itemSize] = Float(v); return self }
    @discardableResult func setY(_ i: Int, _ v: Double) -> BufferAttribute { array[i * itemSize + 1] = Float(v); return self }
    @discardableResult func setZ(_ i: Int, _ v: Double) -> BufferAttribute { array[i * itemSize + 2] = Float(v); return self }
    @discardableResult func setW(_ i: Int, _ v: Double) -> BufferAttribute { array[i * itemSize + 3] = Float(v); return self }
    @discardableResult func setXY(_ i: Int, _ x: Double, _ y: Double) -> BufferAttribute { let k = i * itemSize; array[k] = Float(x); array[k + 1] = Float(y); return self }
    @discardableResult func setXYZ(_ i: Int, _ x: Double, _ y: Double, _ z: Double) -> BufferAttribute { let k = i * itemSize; array[k] = Float(x); array[k + 1] = Float(y); array[k + 2] = Float(z); return self }
    @discardableResult func setXYZW(_ i: Int, _ x: Double, _ y: Double, _ z: Double, _ w: Double) -> BufferAttribute { let k = i * itemSize; array[k] = Float(x); array[k + 1] = Float(y); array[k + 2] = Float(z); array[k + 3] = Float(w); return self }
    @discardableResult func set(_ a: [Float], _ offset: Int = 0) -> BufferAttribute {
        for i in 0..<a.count { array[offset + i] = a[i] }; return self
    }
    func clone() -> BufferAttribute { let b = BufferAttribute(array, itemSize, normalized); b.usage = usage; return b }
    @discardableResult func applyMatrix4(_ m: Matrix4) -> BufferAttribute {
        let v = Vector3()
        for i in 0..<count { v.fromBufferAttribute(self, i); v.applyMatrix4(m); setXYZ(i, v.x, v.y, v.z) }
        return self
    }
    @discardableResult func applyNormalMatrix(_ m: Matrix3) -> BufferAttribute {
        let v = Vector3()
        for i in 0..<count { v.fromBufferAttribute(self, i); v.applyNormalMatrix(m); setXYZ(i, v.x, v.y, v.z) }
        return self
    }
    @discardableResult func transformDirection(_ m: Matrix4) -> BufferAttribute {
        let v = Vector3()
        for i in 0..<count { v.fromBufferAttribute(self, i); v.transformDirection(m); setXYZ(i, v.x, v.y, v.z) }
        return self
    }
}
typealias Float32BufferAttribute = BufferAttribute
final class InstancedBufferAttribute: BufferAttribute {
    var meshPerAttribute: Int
    init(_ array: [Float], _ itemSize: Int, _ normalized: Bool = false, _ meshPerAttribute: Int = 1) {
        self.meshPerAttribute = meshPerAttribute
        super.init(array, itemSize, normalized)
    }
}

/// 인덱스 버퍼 (Uint16/Uint32 배열)
final class IndexBuffer {
    var array: [UInt32]
    var version = 0
    init(_ a: [UInt32]) { array = a }
    init(_ a: [Int]) { array = a.map { UInt32($0) } }
    var count: Int { return array.count }
    var needsUpdate: Bool { get { return false } set { if newValue { version += 1 } } }
    func clone() -> IndexBuffer { return IndexBuffer(array) }
}

class BufferGeometry {
    var uuid = UUID().uuidString
    var name = ""
    var type: String { return "BufferGeometry" }
    var index: IndexBuffer?
    var attributes: [String: BufferAttribute] = [:]
    var attributeOrder: [String] = []
    var groups: [(start: Int, count: Int, materialIndex: Int)] = []
    var gkeyCache: String? = nil   // 10-drawbatch GK(WeakMap) 대응
    var boundingBox: Box3?
    var boundingSphere: Sphere?
    var drawRange: (start: Int, count: Int) = (0, Int.max)
    var userData: [String: Any] = [:]
    var parameters: [String: Double] = [:]
    var instanceCount: Int?    // InstancedBufferGeometry
    var morphAttributes: [String: [BufferAttribute]] = [:]
    var gpuID = 0   // 렌더러 캐시 키
    var version = 0
    init() {}

    @discardableResult func setIndex(_ a: [UInt32]) -> BufferGeometry { index = IndexBuffer(a); return self }
    @discardableResult func setIndex(_ a: [Int]) -> BufferGeometry { index = IndexBuffer(a); return self }
    @discardableResult func setIndex(_ ib: IndexBuffer) -> BufferGeometry { index = ib; return self }
    func getIndex() -> IndexBuffer? { return index }
    @discardableResult func setAttribute(_ name: String, _ a: BufferAttribute) -> BufferGeometry {
        if attributes[name] == nil { attributeOrder.append(name) }
        attributes[name] = a; return self
    }
    func getAttribute(_ name: String) -> BufferAttribute? { return attributes[name] }
    func hasAttribute(_ name: String) -> Bool { return attributes[name] != nil }
    @discardableResult func deleteAttribute(_ name: String) -> BufferGeometry {
        attributes[name] = nil; attributeOrder.removeAll { $0 == name }; return self
    }
    func addGroup(_ start: Int, _ count: Int, _ materialIndex: Int = 0) { groups.append((start, count, materialIndex)) }
    func clearGroups() { groups = [] }
    func setDrawRange(_ start: Int, _ count: Int) { drawRange = (start, count) }
    @discardableResult func applyMatrix4(_ m: Matrix4) -> BufferGeometry {
        if let p = attributes["position"] { p.applyMatrix4(m); p.needsUpdate = true }
        if let n = attributes["normal"] { n.applyNormalMatrix(Matrix3().getNormalMatrix(m)); n.needsUpdate = true }
        if boundingBox != nil { computeBoundingBox() }
        if boundingSphere != nil { computeBoundingSphere() }
        return self
    }
    @discardableResult func applyQuaternion(_ q: Quaternion) -> BufferGeometry { return applyMatrix4(Matrix4().makeRotationFromQuaternion(q)) }
    @discardableResult func rotateX(_ a: Double) -> BufferGeometry { return applyMatrix4(Matrix4().makeRotationX(a)) }
    @discardableResult func rotateY(_ a: Double) -> BufferGeometry { return applyMatrix4(Matrix4().makeRotationY(a)) }
    @discardableResult func rotateZ(_ a: Double) -> BufferGeometry { return applyMatrix4(Matrix4().makeRotationZ(a)) }
    @discardableResult func translate(_ x: Double, _ y: Double, _ z: Double) -> BufferGeometry { return applyMatrix4(Matrix4().makeTranslation(x, y, z)) }
    @discardableResult func scale(_ x: Double, _ y: Double, _ z: Double) -> BufferGeometry { return applyMatrix4(Matrix4().makeScale(x, y, z)) }
    @discardableResult func lookAt(_ v: Vector3) -> BufferGeometry {
        let o = Object3D(); o.lookAt(v); o.updateMatrix(); return applyMatrix4(o.matrix)
    }
    @discardableResult func center() -> BufferGeometry {
        computeBoundingBox()
        let o = boundingBox!.getCenter(Vector3()).negate()
        return translate(o.x, o.y, o.z)
    }
    @discardableResult func setFromPoints(_ pts: [Vector3]) -> BufferGeometry {
        var a: [Float] = []
        for p in pts { a.append(Float(p.x)); a.append(Float(p.y)); a.append(Float(p.z)) }
        return setAttribute("position", BufferAttribute(a, 3))
    }
    func computeBoundingBox() {
        if boundingBox == nil { boundingBox = Box3() }
        if let p = attributes["position"] { boundingBox!.setFromBufferAttribute(p) } else { boundingBox!.makeEmpty() }
    }
    func computeBoundingSphere() {
        if boundingSphere == nil { boundingSphere = Sphere() }
        guard let p = attributes["position"] else { boundingSphere!.radius = 0; return }
        let box = Box3().setFromBufferAttribute(p)
        let c = box.getCenter(Vector3())
        boundingSphere!.center.copy(c)
        var mr = 0.0
        let v = Vector3()
        for i in 0..<p.count { v.fromBufferAttribute(p, i); mr = Swift.max(mr, c.distanceToSquared(v)) }
        boundingSphere!.radius = mr.squareRoot()
    }
    func computeVertexNormals() {
        guard let pos = attributes["position"] else { return }
        var nrm = attributes["normal"]
        if nrm == nil || nrm!.count != pos.count {
            nrm = BufferAttribute([Float](repeating: 0, count: pos.count * 3), 3); setAttribute("normal", nrm!)
        } else { for i in 0..<nrm!.array.count { nrm!.array[i] = 0 } }
        let n = nrm!
        let pA = Vector3(), pB = Vector3(), pC = Vector3(), cb = Vector3(), ab = Vector3()
        func tri(_ vA: Int, _ vB: Int, _ vC: Int) {
            pA.fromBufferAttribute(pos, vA); pB.fromBufferAttribute(pos, vB); pC.fromBufferAttribute(pos, vC)
            cb.subVectors(pC, pB); ab.subVectors(pA, pB); cb.cross(ab)
            for v in [vA, vB, vC] {
                n.setXYZ(v, n.getX(v) + cb.x, n.getY(v) + cb.y, n.getZ(v) + cb.z)
            }
        }
        if let idx = index {
            var i = 0
            while i + 2 < idx.count { tri(Int(idx.array[i]), Int(idx.array[i + 1]), Int(idx.array[i + 2])); i += 3 }
        } else {
            var i = 0
            while i + 2 < pos.count { tri(i, i + 1, i + 2); i += 3 }
        }
        normalizeNormals()
        n.needsUpdate = true
    }
    func normalizeNormals() {
        guard let n = attributes["normal"] else { return }
        let v = Vector3()
        for i in 0..<n.count { v.fromBufferAttribute(n, i); v.normalize(); n.setXYZ(i, v.x, v.y, v.z) }
    }
    func toNonIndexed() -> BufferGeometry {
        guard let idx = index else { return self }
        let g = BufferGeometry()
        for name in attributeOrder {
            let a = attributes[name]!
            var out: [Float] = []; out.reserveCapacity(idx.count * a.itemSize)
            for i in idx.array { let o = Int(i) * a.itemSize; out.append(contentsOf: a.array[o..<(o + a.itemSize)]) }
            g.setAttribute(name, BufferAttribute(out, a.itemSize, a.normalized))
        }
        for gr in groups { g.addGroup(gr.start, gr.count, gr.materialIndex) }
        return g
    }
    func clone() -> BufferGeometry {
        let g = makeInstance()
        g.index = index?.clone()
        for n in attributeOrder { g.setAttribute(n, attributes[n]!.clone()) }
        g.groups = groups; g.drawRange = drawRange; g.name = name; g.userData = userData
        g.instanceCount = instanceCount
        if let b = boundingBox { g.boundingBox = b.clone() }
        if let s = boundingSphere { g.boundingSphere = s.clone() }
        return g
    }
    func makeInstance() -> BufferGeometry { return BufferGeometry() }
    func copy(_ s: BufferGeometry) -> BufferGeometry {
        index = s.index?.clone(); attributes = [:]; attributeOrder = []
        for n in s.attributeOrder { setAttribute(n, s.attributes[n]!.clone()) }
        groups = s.groups; drawRange = s.drawRange
        return self
    }
    func dispose() { onDispose?(self) }
    var onDispose: ((BufferGeometry) -> Void)?
}
final class InstancedBufferGeometry: BufferGeometry {
    override var type: String { return "InstancedBufferGeometry" }
    override func makeInstance() -> BufferGeometry { return InstancedBufferGeometry() }
}

/// BufferGeometryUtils 일부
enum BufferGeometryUtils {
    static func mergeGeometries(_ geos: [BufferGeometry], _ useGroups: Bool = false) -> BufferGeometry? {
        if geos.isEmpty { return nil }
        let isIdx = geos[0].index != nil
        let names = geos[0].attributeOrder
        let out = BufferGeometry()
        var arrays: [String: [Float]] = [:]
        var items: [String: Int] = [:]
        var indices: [UInt32] = []
        var vertexOffset = 0, groupStart = 0
        for (gi, g) in geos.enumerated() {
            if (g.index != nil) != isIdx { return nil }
            if g.attributeOrder.count != names.count { return nil }
            var attrCount = 0
            for n in names {
                guard let a = g.attributes[n] else { return nil }
                arrays[n, default: []].append(contentsOf: a.array); items[n] = a.itemSize
                attrCount = a.count
            }
            if isIdx {
                let base = UInt32(vertexOffset)
                for i in g.index!.array { indices.append(i + base) }
            }
            if useGroups {
                let cnt = isIdx ? g.index!.count : attrCount
                out.addGroup(groupStart, cnt, gi); groupStart += cnt
            }
            vertexOffset += attrCount
        }
        for n in names { out.setAttribute(n, BufferAttribute(arrays[n]!, items[n]!)) }
        if isIdx { out.setIndex(indices) }
        return out
    }
    static func mergeVertices(_ g: BufferGeometry, _ tol: Double = 1e-4) -> BufferGeometry { return g }
    static func toCreasedNormals(_ g: BufferGeometry, _ angle: Double = Double.pi / 3) -> BufferGeometry { return g }
}
