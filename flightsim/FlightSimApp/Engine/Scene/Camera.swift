// three.js Camera / PerspectiveCamera / OrthographicCamera 대응
import Foundation

class Camera: Object3D {
    override var type: String { return "Camera" }
    var matrixWorldInverse = Matrix4()
    var projectionMatrix = Matrix4()
    var projectionMatrixInverse = Matrix4()
    var near = 0.1, far = 2000.0
    override func updateMatrixWorld(_ force: Bool = false) {
        super.updateMatrixWorld(force)
        matrixWorldInverse.copy(matrixWorld).invert()
    }
    override func updateWorldMatrix(_ updateParents: Bool, _ updateChildren: Bool) {
        super.updateWorldMatrix(updateParents, updateChildren)
        matrixWorldInverse.copy(matrixWorld).invert()
    }
    @discardableResult override func getWorldDirection(_ t: Vector3) -> Vector3 {
        updateWorldMatrix(true, false)
        let e = matrixWorld.elements
        return t.set(-e[8], -e[9], -e[10]).normalize()
    }
    func updateProjectionMatrix() {}
    override func copyBase(from s: Object3D, recursive: Bool) {
        super.copyBase(from: s, recursive: recursive)
        if let c = s as? Camera { matrixWorldInverse.copy(c.matrixWorldInverse); projectionMatrix.copy(c.projectionMatrix); projectionMatrixInverse.copy(c.projectionMatrixInverse) }
    }
}

final class PerspectiveCamera: Camera {
    override var type: String { return "PerspectiveCamera" }
    var fov: Double, aspect: Double
    var zoom = 1.0, focus = 10.0
    var filmGauge = 35.0, filmOffset = 0.0
    var view: (fullWidth: Double, fullHeight: Double, offsetX: Double, offsetY: Double, width: Double, height: Double)?
    init(_ fov: Double = 50, _ aspect: Double = 1, _ near: Double = 0.1, _ far: Double = 2000) {
        self.fov = fov; self.aspect = aspect
        super.init()
        self.near = near; self.far = far
        updateProjectionMatrix()
    }
    override func updateProjectionMatrix() {
        let n = near
        var top = n * tan(MathUtils.DEG2RAD * 0.5 * fov) / zoom
        var height = 2 * top
        var width = aspect * height
        var left = -0.5 * width
        if let v = view {
            left += v.offsetX * width / v.fullWidth
            top -= v.offsetY * height / v.fullHeight
            width *= v.width / v.fullWidth
            height *= v.height / v.fullHeight
        }
        projectionMatrix.makePerspective(left, left + width, top, top - height, n, far)
        projectionMatrixInverse.copy(projectionMatrix).invert()
    }
    func setViewOffset(_ fullWidth: Double, _ fullHeight: Double, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        view = (fullWidth, fullHeight, x, y, w, h); updateProjectionMatrix()
    }
    func clearViewOffset() { view = nil; updateProjectionMatrix() }
    func setFocalLength(_ fl: Double) {
        let vExtentSlope = 0.5 * filmGauge / fl
        fov = MathUtils.RAD2DEG * 2 * atan(vExtentSlope); updateProjectionMatrix()
    }
    override func makeInstance() -> Object3D { return PerspectiveCamera(fov, aspect, near, far) }
    override func copyBase(from s: Object3D, recursive: Bool) {
        super.copyBase(from: s, recursive: recursive)
        if let c = s as? PerspectiveCamera { fov = c.fov; zoom = c.zoom; near = c.near; far = c.far; aspect = c.aspect; updateProjectionMatrix() }
    }
}

final class OrthographicCamera: Camera {
    override var type: String { return "OrthographicCamera" }
    var left: Double, right: Double, top: Double, bottom: Double
    var zoom = 1.0
    init(_ l: Double = -1, _ r: Double = 1, _ t: Double = 1, _ b: Double = -1, _ n: Double = 0.1, _ f: Double = 2000) {
        left = l; right = r; top = t; bottom = b
        super.init()
        near = n; far = f
        updateProjectionMatrix()
    }
    override func updateProjectionMatrix() {
        let dx = (right - left) / (2 * zoom), dy = (top - bottom) / (2 * zoom)
        let cx = (right + left) / 2, cy = (top + bottom) / 2
        projectionMatrix.makeOrthographic(cx - dx, cx + dx, cy + dy, cy - dy, near, far)
        projectionMatrixInverse.copy(projectionMatrix).invert()
    }
    override func makeInstance() -> Object3D { return OrthographicCamera(left, right, top, bottom, near, far) }
}
