// three.js Object3D / Group / Scene / Layers 대응
import Foundation

protocol GeometryHolder: AnyObject { var geometryRef: BufferGeometry? { get } }

final class Layers {
    var mask: UInt32 = 1
    func set(_ c: Int) { mask = (1 << UInt32(c)) }
    func enable(_ c: Int) { mask |= (1 << UInt32(c)) }
    func disable(_ c: Int) { mask &= ~(1 << UInt32(c)) }
    func toggle(_ c: Int) { mask ^= (1 << UInt32(c)) }
    func test(_ l: Layers) -> Bool { return (mask & l.mask) != 0 }
    func isEnabled(_ c: Int) -> Bool { return (mask & (1 << UInt32(c))) != 0 }
}

private var _objectIdCounter = 0

class Object3D {
    let id: Int
    var uuid: String = UUID().uuidString
    var name: String = ""
    var type: String { return "Object3D" }
    weak var parent: Object3D?
    var children: [Object3D] = []
    var up = Vector3(0, 1, 0)
    let position = Vector3()
    let rotation = Euler()
    let quaternion = Quaternion()
    let scale = Vector3(1, 1, 1)
    let modelViewMatrix = Matrix4()
    let normalMatrix = Matrix3()
    var matrix = Matrix4()
    var matrixWorld = Matrix4()
    var matrixAutoUpdate = true
    var matrixWorldAutoUpdate = true
    var matrixWorldNeedsUpdate = false
    let layers = Layers()
    var visible = true { didSet { if oldValue != visible { trapFn?("visible") } } }
    /// 확장 모듈이 visible/material/geometry 변경을 감시하는 훅 (원본: Object.defineProperty 트랩)
    var trapFn: ((String) -> Void)? = nil
    static var addHook: ((Object3D) -> Void)? = nil        // Object3D.prototype.add 가로채기
    static var removeHook: ((Object3D) -> Void)? = nil     // Object3D.prototype.remove 가로채기
    static var traverseExtra: ((Object3D) -> [Object3D])? = nil  // Object3D.prototype.traverse 가로채기
    var castShadow = false
    var raycastOff = false   // o.raycast=()=>{} 대응
    var receiveShadow = false
    var frustumCulled = true
    var renderOrder = 0
    var userData: [String: Any] = [:]
    var onBeforeRender: ((Renderer, Scene, Camera, BufferGeometry?, Material?, Object3D) -> Void)?
    var onAfterRender: ((Renderer, Scene, Camera, BufferGeometry?, Material?, Object3D) -> Void)?
    var isObject3D: Bool { return true }

    init() {
        _objectIdCounter += 1
        id = _objectIdCounter
        rotation.onChange = { [unowned self] in self.quaternion.setFromEuler(self.rotation, false) }
        quaternion.onChange = { [unowned self] in self.rotation.setFromQuaternion(self.quaternion, nil, false) }
    }

    // 변환
    func applyMatrix4(_ m: Matrix4) {
        if matrixAutoUpdate { updateMatrix() }
        matrix.premultiply(m)
        matrix.decompose(position, quaternion, scale)
    }
    @discardableResult func applyQuaternion(_ q: Quaternion) -> Object3D { quaternion.premultiply(q); return self }
    func setRotationFromAxisAngle(_ a: Vector3, _ angle: Double) { quaternion.setFromAxisAngle(a, angle) }
    func setRotationFromEuler(_ e: Euler) { quaternion.setFromEuler(e, true) }
    func setRotationFromMatrix(_ m: Matrix4) { quaternion.setFromRotationMatrix(m) }
    func setRotationFromQuaternion(_ q: Quaternion) { quaternion.copy(q) }
    @discardableResult func rotateOnAxis(_ axis: Vector3, _ angle: Double) -> Object3D {
        let q = Quaternion().setFromAxisAngle(axis, angle); quaternion.multiply(q); return self
    }
    @discardableResult func rotateOnWorldAxis(_ axis: Vector3, _ angle: Double) -> Object3D {
        let q = Quaternion().setFromAxisAngle(axis, angle); quaternion.premultiply(q); return self
    }
    @discardableResult func rotateX(_ a: Double) -> Object3D { return rotateOnAxis(Vector3(1, 0, 0), a) }
    @discardableResult func rotateY(_ a: Double) -> Object3D { return rotateOnAxis(Vector3(0, 1, 0), a) }
    @discardableResult func rotateZ(_ a: Double) -> Object3D { return rotateOnAxis(Vector3(0, 0, 1), a) }
    @discardableResult func translateOnAxis(_ axis: Vector3, _ d: Double) -> Object3D {
        let v = axis.clone().applyQuaternion(quaternion); position.add(v.multiplyScalar(d)); return self
    }
    @discardableResult func translateX(_ d: Double) -> Object3D { return translateOnAxis(Vector3(1, 0, 0), d) }
    @discardableResult func translateY(_ d: Double) -> Object3D { return translateOnAxis(Vector3(0, 1, 0), d) }
    @discardableResult func translateZ(_ d: Double) -> Object3D { return translateOnAxis(Vector3(0, 0, 1), d) }
    @discardableResult func localToWorld(_ v: Vector3) -> Vector3 { updateWorldMatrix(true, false); return v.applyMatrix4(matrixWorld) }
    @discardableResult func worldToLocal(_ v: Vector3) -> Vector3 { updateWorldMatrix(true, false); return v.applyMatrix4(matrixWorld.clone().invert()) }
    func lookAt(_ x: Double, _ y: Double, _ z: Double) { lookAt(Vector3(x, y, z)) }
    func lookAt(_ target: Vector3) {
        updateWorldMatrix(true, false)
        let pos = Vector3().setFromMatrixPosition(matrixWorld)
        let m = Matrix4()
        if self is Camera || self is Light { m.lookAt(pos, target, up) } else { m.lookAt(target, pos, up) }
        quaternion.setFromRotationMatrix(m)
        if let p = parent {
            let pm = Matrix4().extractRotation(p.matrixWorld)
            let pq = Quaternion().setFromRotationMatrix(pm)
            quaternion.premultiply(pq.invert())
        }
    }

    // 계층
    @discardableResult func add(_ objects: Object3D...) -> Object3D {
        for o in objects {
            Object3D.addHook?(o)
            if o === self { continue }
            o.removeFromParent()
            o.parent = self
            children.append(o)
        }
        return self
    }
    func add(_ o: Object3D?) { if let o = o { _ = add(o as Object3D) } }
    func addAll(_ list: [Object3D]) { for o in list { _ = add(o as Object3D) } }
    @discardableResult func remove(_ objects: Object3D...) -> Object3D {
        for o in objects { Object3D.removeHook?(o) }
        for o in objects { removeRaw(o) }
        return self
    }
    /// 훅을 거치지 않는 원래 remove (원본: 저장해 둔 Object3D.prototype.remove)
    func removeRaw(_ o: Object3D) { if let i = children.firstIndex(where: { $0 === o }) { o.parent = nil; children.remove(at: i) } }
    @discardableResult func removeFromParent() -> Object3D {
        if let p = parent { _ = p.remove(self) }
        return self
    }
    @discardableResult func clear() -> Object3D { for c in children { c.parent = nil }; children.removeAll(); return self }
    @discardableResult func attach(_ o: Object3D) -> Object3D {
        updateWorldMatrix(true, false)
        let m = matrixWorld.clone().invert()
        if let p = o.parent { p.updateWorldMatrix(true, false); m.multiply(p.matrixWorld) }
        o.applyMatrix4(m)
        o.removeFromParent(); o.parent = self; children.append(o)
        o.updateWorldMatrix(false, true)
        return self
    }
    func getObjectById(_ id: Int) -> Object3D? {
        if self.id == id { return self }
        for c in children { if let o = c.getObjectById(id) { return o } }
        return nil
    }
    func getObjectByName(_ n: String) -> Object3D? {
        if name == n { return self }
        for c in children { if let o = c.getObjectByName(n) { return o } }
        return nil
    }
    func traverse(_ cb: (Object3D) -> Void) {
        cb(self)
        for c in children { c.traverse(cb) }
        if let ex = Object3D.traverseExtra { for o in ex(self) { cb(o) } }
    }
    func traverseVisible(_ cb: (Object3D) -> Void) {
        if !visible { return }
        cb(self)
        for c in children { c.traverseVisible(cb) }
    }
    func traverseAncestors(_ cb: (Object3D) -> Void) {
        if let p = parent { cb(p); p.traverseAncestors(cb) }
    }
    @discardableResult func getWorldPosition(_ t: Vector3) -> Vector3 { updateWorldMatrix(true, false); return t.setFromMatrixPosition(matrixWorld) }
    @discardableResult func getWorldQuaternion(_ t: Quaternion) -> Quaternion {
        updateWorldMatrix(true, false)
        matrixWorld.decompose(Vector3(), t, Vector3()); return t
    }
    @discardableResult func getWorldScale(_ t: Vector3) -> Vector3 {
        updateWorldMatrix(true, false)
        matrixWorld.decompose(Vector3(), Quaternion(), t); return t
    }
    @discardableResult func getWorldDirection(_ t: Vector3) -> Vector3 {
        updateWorldMatrix(true, false)
        let e = matrixWorld.elements
        return t.set(e[8], e[9], e[10]).normalize()
    }
    func updateMatrix() {
        matrix.compose(position, quaternion, scale)
        matrixWorldNeedsUpdate = true
    }
    func updateMatrixWorld(_ force: Bool = false) {
        var f = force
        if matrixAutoUpdate { updateMatrix() }
        if matrixWorldNeedsUpdate || f {
            if let p = parent { matrixWorld.multiplyMatrices(p.matrixWorld, matrix) } else { matrixWorld.copy(matrix) }
            matrixWorldNeedsUpdate = false
            f = true
        }
        for c in children { if c.matrixWorldAutoUpdate || f { c.updateMatrixWorld(f) } }
    }
    func updateWorldMatrix(_ updateParents: Bool, _ updateChildren: Bool) {
        if updateParents, let p = parent { p.updateWorldMatrix(true, false) }
        if matrixAutoUpdate { updateMatrix() }
        if let p = parent { matrixWorld.multiplyMatrices(p.matrixWorld, matrix) } else { matrixWorld.copy(matrix) }
        if updateChildren { for c in children { if c.matrixWorldAutoUpdate { c.updateWorldMatrix(false, true) } } }
    }
    func raycast(_ raycaster: Raycaster, _ intersects: inout [Intersection]) {}
    /// three.js Object3D.copy
    @discardableResult func copy(_ s: Object3D, _ recursive: Bool = true) -> Object3D { copyBase(from: s, recursive: recursive); return self }
    /// 하위 클래스가 복제 시 호출하는 공용 복사
    func copyBase(from s: Object3D, recursive: Bool) {
        name = s.name; up.copy(s.up)
        position.copy(s.position); quaternion.copy(s.quaternion); scale.copy(s.scale)
        matrix.copy(s.matrix); matrixWorld.copy(s.matrixWorld)
        matrixAutoUpdate = s.matrixAutoUpdate; matrixWorldNeedsUpdate = s.matrixWorldNeedsUpdate
        layers.mask = s.layers.mask; visible = s.visible; castShadow = s.castShadow; receiveShadow = s.receiveShadow
        frustumCulled = s.frustumCulled; renderOrder = s.renderOrder; userData = s.userData
        if recursive { for c in s.children { _ = add(c.clone(true)) } }
    }
    func makeInstance() -> Object3D { return Object3D() }
    func clone(_ recursive: Bool = true) -> Object3D {
        let o = makeInstance(); o.copyBase(from: self, recursive: recursive); return o
    }
    func dispose() {}
}

class Group: Object3D { override var type: String { return "Group" }; override func makeInstance() -> Object3D { return Group() } }

final class Fog {
    var color: Color, near: Double, far: Double
    init(_ c: Int, _ n: Double = 1, _ f: Double = 1000) { color = Color(c); near = n; far = f }
    init(_ c: Color, _ n: Double = 1, _ f: Double = 1000) { color = c.clone(); near = n; far = f }
}
final class FogExp2 {
    var color: Color, density: Double
    init(_ c: Int, _ d: Double = 0.00025) { color = Color(c); density = d }
}

final class Scene: Object3D {
    override var type: String { return "Scene" }
    var background: Any?   // Color / Texture
    var environment: Texture?
    var fog: Fog?
    var fogExp2: FogExp2?
    var overrideMaterial: Material?
    var backgroundIntensity = 1.0
    var backgroundBlurriness = 0.0
    override func makeInstance() -> Object3D { return Scene() }
}
