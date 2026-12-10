// three.js Mesh / InstancedMesh / Points / Line / Sprite / Raycaster 대응
import Foundation

struct Intersection {
    var distance: Double
    var point: Vector3
    var object: Object3D
    var face: (a: Int, b: Int, c: Int, normal: Vector3)?
    var faceIndex: Int?
    var uv: Vector2?
    var instanceId: Int?
}

final class Raycaster {
    var ray = Ray()
    var near = 0.0, far = Double.infinity
    var camera: Camera?
    var layers = Layers()
    var params: (linePrecision: Double, pointsThreshold: Double) = (1, 1)
    init(_ origin: Vector3 = Vector3(), _ direction: Vector3 = Vector3(0, 0, -1), _ near: Double = 0, _ far: Double = Double.infinity) {
        ray = Ray(origin, direction); self.near = near; self.far = far
    }
    func set(_ origin: Vector3, _ direction: Vector3) { ray.set(origin, direction) }
    func setFromCamera(_ coords: Vector2, _ camera: Camera) {
        if camera is PerspectiveCamera {
            ray.origin.setFromMatrixPosition(camera.matrixWorld)
            ray.direction.set(coords.x, coords.y, 0.5).unproject(camera).sub(ray.origin).normalize()
            self.camera = camera
        } else if camera is OrthographicCamera {
            ray.origin.set(coords.x, coords.y, (camera.near + camera.far) / (camera.near - camera.far)).unproject(camera)
            ray.direction.set(0, 0, -1).transformDirection(camera.matrixWorld)
            self.camera = camera
        }
    }
    /// ext/99d-smooth: Raycaster.prototype.intersectObject(s) 감싸기 — 호출마다 레이어 31 을 켠다
    static var enable31 = false
    func intersectObject(_ object: Object3D, _ recursive: Bool = true, _ out: [Intersection] = []) -> [Intersection] {
        if Raycaster.enable31 { layers.enable(31) }
        var result = out
        intersect(object, &result, recursive)
        result.sort { $0.distance < $1.distance }
        return result
    }
    func intersectObjects(_ objects: [Object3D], _ recursive: Bool = true) -> [Intersection] {
        if Raycaster.enable31 { layers.enable(31) }
        var result: [Intersection] = []
        for o in objects { intersect(o, &result, recursive) }
        result.sort { $0.distance < $1.distance }
        return result
    }
    private func intersect(_ object: Object3D, _ list: inout [Intersection], _ recursive: Bool) {
        if object.layers.test(layers) && !object.raycastOff { object.raycast(self, &list) }
        if recursive { for c in object.children { intersect(c, &list, true) } }
    }
}

class Mesh: Object3D, GeometryHolder {
    override var type: String { return "Mesh" }
    var geometry: BufferGeometry { didSet { if oldValue !== geometry { trapFn?("geometry") } } }
    var material: Material { get { return materials[0] } set { let o = materials[0]; materials = [newValue]; if o !== newValue { trapFn?("material") } } }
    var materials: [Material]
    var isMaterialArray: Bool { return materials.count > 1 }
    var geometryRef: BufferGeometry? { return geometry }
    var morphTargetInfluences: [Double]?
    init(_ g: BufferGeometry = BufferGeometry(), _ m: Material = MeshBasicMaterial()) { geometry = g; materials = [m]; super.init() }
    init(_ g: BufferGeometry, materials: [Material]) { geometry = g; self.materials = materials.isEmpty ? [MeshBasicMaterial()] : materials; super.init() }
    override func makeInstance() -> Object3D { return Mesh(geometry, materials: materials) }
    override func copyBase(from s: Object3D, recursive: Bool) {
        super.copyBase(from: s, recursive: recursive)
        if let m = s as? Mesh { geometry = m.geometry; materials = m.materials }
    }
    override func raycast(_ rc: Raycaster, _ out: inout [Intersection]) {
        if geometry.boundingSphere == nil { geometry.computeBoundingSphere() }
        let sphere = geometry.boundingSphere!.clone().applyMatrix4(matrixWorld)
        if rc.ray.intersectSphere(sphere, Vector3()) == nil { return }
        let inv = matrixWorld.clone().invert()
        let localRay = Ray(rc.ray.origin.clone(), rc.ray.direction.clone()).applyMatrix4(inv)
        if let bb = geometry.boundingBox ?? { geometry.computeBoundingBox(); return geometry.boundingBox }() {
            if localRay.intersectBox(bb, Vector3()) == nil { return }
        }
        guard let pos = geometry.attributes["position"] else { return }
        let a = Vector3(), b = Vector3(), c = Vector3(), tmp = Vector3()
        func tri(_ ia: Int, _ ib: Int, _ ic: Int, _ faceIndex: Int, _ matIndex: Int) {
            let mat = isMaterialArray ? materials[Swift.min(matIndex, materials.count - 1)] : materials[0]
            a.fromBufferAttribute(pos, ia); b.fromBufferAttribute(pos, ib); c.fromBufferAttribute(pos, ic)
            let backCull = mat.side == FrontSide
            guard let p = localRay.intersectTriangle(a, b, c, backCull, tmp) else { return }
            let world = p.clone().applyMatrix4(matrixWorld)
            let dist = rc.ray.origin.distanceTo(world)
            if dist < rc.near || dist > rc.far { return }
            let n = Vector3().crossVectors(Vector3().subVectors(c, b), Vector3().subVectors(a, b)).normalize()
            var uv: Vector2? = nil
            if let uva = geometry.attributes["uv"] {
                // 중심좌표로 uv 보간
                let v0 = Vector3().subVectors(b, a), v1 = Vector3().subVectors(c, a), v2 = Vector3().subVectors(p, a)
                let d00 = v0.dot(v0), d01 = v0.dot(v1), d11 = v1.dot(v1), d20 = v2.dot(v0), d21 = v2.dot(v1)
                let den = d00 * d11 - d01 * d01
                if den != 0 {
                    let bv = (d11 * d20 - d01 * d21) / den, bw = (d00 * d21 - d01 * d20) / den, bu = 1 - bv - bw
                    uv = Vector2(uva.getX(ia) * bu + uva.getX(ib) * bv + uva.getX(ic) * bw, uva.getY(ia) * bu + uva.getY(ib) * bv + uva.getY(ic) * bw)
                }
            }
            out.append(Intersection(distance: dist, point: world, object: self, face: (ia, ib, ic, n), faceIndex: faceIndex, uv: uv, instanceId: nil))
        }
        if let idx = geometry.index {
            var i = 0
            while i + 2 < idx.count {
                var matIndex = 0
                if isMaterialArray { for g in geometry.groups where i >= g.start && i < g.start + g.count { matIndex = g.materialIndex } }
                tri(Int(idx.array[i]), Int(idx.array[i + 1]), Int(idx.array[i + 2]), i / 3, matIndex)
                i += 3
            }
        } else {
            var i = 0
            while i + 2 < pos.count { tri(i, i + 1, i + 2, i / 3, 0); i += 3 }
        }
    }
}

final class SkinnedMesh: Mesh {
    override var type: String { return "SkinnedMesh" }
    var skeleton: Skeleton!
    var bindMatrix = Matrix4(), bindMatrixInverse = Matrix4()
    var bindMode = "attached"
    override func makeInstance() -> Object3D { return SkinnedMesh(geometry, materials: materials) }
    override func copyBase(from s: Object3D, recursive: Bool) {
        super.copyBase(from: s, recursive: recursive)
        if let o = s as? SkinnedMesh { bindMode = o.bindMode; bindMatrix.copy(o.bindMatrix); bindMatrixInverse.copy(o.bindMatrixInverse); skeleton = o.skeleton }
    }
    /// three: SkinnedMesh.applyBoneTransform(index, vector) -- 현재 뼈 자세로 변형된 정점 위치(메시 로컬)
    @discardableResult func applyBoneTransform(_ index: Int, _ target: Vector3) -> Vector3 {
        let si = geometry.attributes["skinIndex"]!, sw = geometry.attributes["skinWeight"]!
        let base = Vector3().copy(target).applyMatrix4(bindMatrix); target.set(0, 0, 0)
        let m4 = Matrix4(), v3 = Vector3()
        for i in 0..<4 {
            let weight = sw.getComponent(index, i)
            if weight != 0 {
                let bi = Int(si.getComponent(index, i))
                m4.multiplyMatrices(skeleton.bones[bi].matrixWorld, skeleton.boneInverses[bi])
                target.addScaledVector(v3.copy(base).applyMatrix4(m4), weight)
            }
        }
        return target.applyMatrix4(bindMatrixInverse)
    }
    func bind(_ sk: Skeleton, _ bm: Matrix4? = nil) {
        skeleton = sk
        var m = bm
        if m == nil { updateMatrixWorld(true); skeleton.calculateInverses(); m = matrixWorld }
        bindMatrix.copy(m!); bindMatrixInverse.copy(m!).invert()
    }
}
final class Bone: Object3D { override var type: String { return "Bone" }; override func makeInstance() -> Object3D { return Bone() } }
final class Skeleton {
    var bones: [Bone]
    var boneInverses: [Matrix4]
    var boneMatrices: [Float]
    init(_ bones: [Bone], _ inv: [Matrix4]? = nil) {
        self.bones = bones
        boneInverses = inv ?? bones.map { _ in Matrix4() }
        boneMatrices = [Float](repeating: 0, count: bones.count * 16)
    }
    func clone() -> Skeleton { return Skeleton(bones, boneInverses) }
    func calculateInverses() {
        boneInverses = bones.map { $0.matrixWorld.clone().invert() }
    }
    func update() {
        for (i, b) in bones.enumerated() {
            let m = Matrix4().multiplyMatrices(b.matrixWorld, boneInverses[i])
            for k in 0..<16 { boneMatrices[i * 16 + k] = Float(m.elements[k]) }
        }
    }
    func pose() {
        for (i, b) in bones.enumerated() { b.matrixWorld.copy(boneInverses[i]).invert() }
        for b in bones {
            if let p = b.parent as? Bone { b.matrix.copy(p.matrixWorld.clone().invert()); b.matrix.multiply(b.matrixWorld) }
            else { b.matrix.copy(b.matrixWorld) }
            b.matrix.decompose(b.position, b.quaternion, b.scale)
        }
    }
}

final class InstancedMesh: Mesh {
    override var type: String { return "InstancedMesh" }
    var instanceMatrix: InstancedBufferAttribute
    var instanceColor: InstancedBufferAttribute?
    var count: Int
    var boundingBox: Box3?, boundingSphere: Sphere?
    init(_ g: BufferGeometry, _ m: Material, _ count: Int) {
        var arr = [Float](repeating: 0, count: count * 16)
        // 단위 행렬로 초기화하지 않음 (three 도 0 으로 시작하지만 사용 전 setMatrixAt)
        arr = [Float](repeating: 0, count: count * 16)
        instanceMatrix = InstancedBufferAttribute(arr, 16)
        instanceMatrix.usage = .static
        self.count = count
        super.init(g, m)
        frustumCulled = false
    }
    override func makeInstance() -> Object3D { return InstancedMesh(geometry, material, count) }
    func setMatrixAt(_ i: Int, _ m: Matrix4) {
        let o = i * 16
        for k in 0..<16 { instanceMatrix.array[o + k] = Float(m.elements[k]) }
    }
    func getMatrixAt(_ i: Int, _ m: Matrix4) {
        let o = i * 16
        for k in 0..<16 { m.elements[k] = Double(instanceMatrix.array[o + k]) }
    }
    func setColorAt(_ i: Int, _ c: Color) {
        if instanceColor == nil { instanceColor = InstancedBufferAttribute([Float](repeating: 0, count: instanceMatrix.array.count / 16 * 3), 3) }  // three: instanceMatrix.count(용량) * 3, 0 으로 채움
        instanceColor!.array[i * 3] = Float(c.r); instanceColor!.array[i * 3 + 1] = Float(c.g); instanceColor!.array[i * 3 + 2] = Float(c.b)
    }
    func getColorAt(_ i: Int, _ c: Color) {
        guard let ic = instanceColor else { return }
        c.r = Double(ic.array[i * 3]); c.g = Double(ic.array[i * 3 + 1]); c.b = Double(ic.array[i * 3 + 2])
    }
    func computeBoundingBox() {
        if geometry.boundingBox == nil { geometry.computeBoundingBox() }
        let box = Box3(); let tmp = Box3(); let m = Matrix4()
        for i in 0..<count { getMatrixAt(i, m); tmp.copy(geometry.boundingBox!).applyMatrix4(m); box.union(tmp) }
        boundingBox = box
    }
    func computeBoundingSphere() {
        if boundingBox == nil { computeBoundingBox() }
        boundingSphere = boundingBox!.getBoundingSphere(Sphere())
    }
    override func raycast(_ rc: Raycaster, _ out: inout [Intersection]) {
        let m = Matrix4(), mw = Matrix4()
        let saved = matrixWorld.clone()
        for i in 0..<count {
            getMatrixAt(i, m)
            mw.multiplyMatrices(saved, m)
            matrixWorld.copy(mw)
            var tmp: [Intersection] = []
            super.raycast(rc, &tmp)
            for var t in tmp { t.instanceId = i; t.object = self; out.append(t) }
        }
        matrixWorld.copy(saved)
    }
}

final class Points: Object3D, GeometryHolder {
    override var type: String { return "Points" }
    var geometry: BufferGeometry
    var material: Material
    var geometryRef: BufferGeometry? { return geometry }
    init(_ g: BufferGeometry = BufferGeometry(), _ m: Material = PointsMaterial()) { geometry = g; material = m; super.init() }
    override func makeInstance() -> Object3D { return Points(geometry, material) }
}

class Line: Object3D, GeometryHolder {
    override var type: String { return "Line" }
    var geometry: BufferGeometry
    var material: Material
    var geometryRef: BufferGeometry? { return geometry }
    init(_ g: BufferGeometry = BufferGeometry(), _ m: Material = LineBasicMaterial()) { geometry = g; material = m; super.init() }
    override func makeInstance() -> Object3D { return Line(geometry, material) }
}
final class LineSegments: Line {
    override var type: String { return "LineSegments" }
    override func makeInstance() -> Object3D { return LineSegments(geometry, material) }
}
final class LineLoop: Line { override var type: String { return "LineLoop" } }

final class Sprite: Object3D, GeometryHolder {
    override var type: String { return "Sprite" }
    var material: SpriteMaterial
    let center = Vector2(0.5, 0.5)
    static let geometry: BufferGeometry = {
        let g = BufferGeometry()
        g.setIndex([0, 1, 2, 0, 2, 3])
        g.setAttribute("position", BufferAttribute([-0.5, -0.5, 0, 0.5, -0.5, 0, 0.5, 0.5, 0, -0.5, 0.5, 0], 3))
        g.setAttribute("uv", BufferAttribute([0, 0, 1, 0, 1, 1, 0, 1], 2))
        return g
    }()
    var geometryRef: BufferGeometry? { return Sprite.geometry }
    init(_ m: SpriteMaterial = SpriteMaterial()) { material = m; super.init() }
    override func makeInstance() -> Object3D { return Sprite(material) }
}
