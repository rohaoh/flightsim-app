// three.js Vector3 대응
import Foundation

final class Vector3 {
    var x: Double, y: Double, z: Double
    init(_ x: Double = 0, _ y: Double = 0, _ z: Double = 0) { self.x = x; self.y = y; self.z = z }
    convenience init(_ x: Int, _ y: Int, _ z: Int) { self.init(Double(x), Double(y), Double(z)) }

    @discardableResult func set(_ x: Double, _ y: Double, _ z: Double) -> Vector3 { self.x = x; self.y = y; self.z = z; return self }
    @discardableResult func setScalar(_ s: Double) -> Vector3 { x = s; y = s; z = s; return self }
    @discardableResult func setX(_ v: Double) -> Vector3 { x = v; return self }
    @discardableResult func setY(_ v: Double) -> Vector3 { y = v; return self }
    @discardableResult func setZ(_ v: Double) -> Vector3 { z = v; return self }
    func clone() -> Vector3 { return Vector3(x, y, z) }
    @discardableResult func copy(_ v: Vector3) -> Vector3 { x = v.x; y = v.y; z = v.z; return self }
    @discardableResult func add(_ v: Vector3) -> Vector3 { x += v.x; y += v.y; z += v.z; return self }
    @discardableResult func addScalar(_ s: Double) -> Vector3 { x += s; y += s; z += s; return self }
    @discardableResult func addVectors(_ a: Vector3, _ b: Vector3) -> Vector3 { x = a.x + b.x; y = a.y + b.y; z = a.z + b.z; return self }
    @discardableResult func addScaledVector(_ v: Vector3, _ s: Double) -> Vector3 { x += v.x * s; y += v.y * s; z += v.z * s; return self }
    @discardableResult func sub(_ v: Vector3) -> Vector3 { x -= v.x; y -= v.y; z -= v.z; return self }
    @discardableResult func subScalar(_ s: Double) -> Vector3 { x -= s; y -= s; z -= s; return self }
    @discardableResult func subVectors(_ a: Vector3, _ b: Vector3) -> Vector3 { x = a.x - b.x; y = a.y - b.y; z = a.z - b.z; return self }
    @discardableResult func multiply(_ v: Vector3) -> Vector3 { x *= v.x; y *= v.y; z *= v.z; return self }
    @discardableResult func multiplyScalar(_ s: Double) -> Vector3 { x *= s; y *= s; z *= s; return self }
    @discardableResult func multiplyVectors(_ a: Vector3, _ b: Vector3) -> Vector3 { x = a.x * b.x; y = a.y * b.y; z = a.z * b.z; return self }
    @discardableResult func divide(_ v: Vector3) -> Vector3 { x /= v.x; y /= v.y; z /= v.z; return self }
    @discardableResult func divideScalar(_ s: Double) -> Vector3 { return multiplyScalar(1 / s) }
    @discardableResult func applyEuler(_ e: Euler) -> Vector3 { return applyQuaternion(Quaternion().setFromEuler(e)) }
    @discardableResult func applyAxisAngle(_ axis: Vector3, _ angle: Double) -> Vector3 { return applyQuaternion(Quaternion().setFromAxisAngle(axis, angle)) }
    @discardableResult func applyMatrix3(_ m: Matrix3) -> Vector3 {
        let e = m.elements
        let nx = e[0] * x + e[3] * y + e[6] * z
        let ny = e[1] * x + e[4] * y + e[7] * z
        let nz = e[2] * x + e[5] * y + e[8] * z
        x = nx; y = ny; z = nz; return self
    }
    @discardableResult func applyNormalMatrix(_ m: Matrix3) -> Vector3 { return applyMatrix3(m).normalize() }
    @discardableResult func applyMatrix4(_ m: Matrix4) -> Vector3 {
        let e = m.elements
        let w = 1 / (e[3] * x + e[7] * y + e[11] * z + e[15])
        let nx = (e[0] * x + e[4] * y + e[8] * z + e[12]) * w
        let ny = (e[1] * x + e[5] * y + e[9] * z + e[13]) * w
        let nz = (e[2] * x + e[6] * y + e[10] * z + e[14]) * w
        x = nx; y = ny; z = nz; return self
    }
    @discardableResult func applyQuaternion(_ q: Quaternion) -> Vector3 {
        let vx = x, vy = y, vz = z
        let qx = q.x, qy = q.y, qz = q.z, qw = q.w
        let tx = 2 * (qy * vz - qz * vy)
        let ty = 2 * (qz * vx - qx * vz)
        let tz = 2 * (qx * vy - qy * vx)
        x = vx + qw * tx + qy * tz - qz * ty
        y = vy + qw * ty + qz * tx - qx * tz
        z = vz + qw * tz + qx * ty - qy * tx
        return self
    }
    @discardableResult func project(_ camera: Camera) -> Vector3 {
        return applyMatrix4(camera.matrixWorldInverse).applyMatrix4(camera.projectionMatrix)
    }
    @discardableResult func unproject(_ camera: Camera) -> Vector3 {
        return applyMatrix4(camera.projectionMatrixInverse).applyMatrix4(camera.matrixWorld)
    }
    @discardableResult func transformDirection(_ m: Matrix4) -> Vector3 {
        let e = m.elements
        let nx = e[0] * x + e[4] * y + e[8] * z
        let ny = e[1] * x + e[5] * y + e[9] * z
        let nz = e[2] * x + e[6] * y + e[10] * z
        x = nx; y = ny; z = nz
        return normalize()
    }
    @discardableResult func min(_ v: Vector3) -> Vector3 { x = Swift.min(x, v.x); y = Swift.min(y, v.y); z = Swift.min(z, v.z); return self }
    @discardableResult func max(_ v: Vector3) -> Vector3 { x = Swift.max(x, v.x); y = Swift.max(y, v.y); z = Swift.max(z, v.z); return self }
    @discardableResult func clamp(_ lo: Vector3, _ hi: Vector3) -> Vector3 {
        x = Swift.max(lo.x, Swift.min(hi.x, x)); y = Swift.max(lo.y, Swift.min(hi.y, y)); z = Swift.max(lo.z, Swift.min(hi.z, z)); return self
    }
    @discardableResult func clampScalar(_ lo: Double, _ hi: Double) -> Vector3 {
        x = Swift.max(lo, Swift.min(hi, x)); y = Swift.max(lo, Swift.min(hi, y)); z = Swift.max(lo, Swift.min(hi, z)); return self
    }
    @discardableResult func clampLength(_ lo: Double, _ hi: Double) -> Vector3 {
        let l = length()
        return divideScalar(l == 0 ? 1 : l).multiplyScalar(Swift.max(lo, Swift.min(hi, l)))
    }
    @discardableResult func floor() -> Vector3 { x = Foundation.floor(x); y = Foundation.floor(y); z = Foundation.floor(z); return self }
    @discardableResult func ceil() -> Vector3 { x = Foundation.ceil(x); y = Foundation.ceil(y); z = Foundation.ceil(z); return self }
    @discardableResult func round() -> Vector3 { x = jsRound(x); y = jsRound(y); z = jsRound(z); return self }
    @discardableResult func negate() -> Vector3 { x = -x; y = -y; z = -z; return self }
    func dot(_ v: Vector3) -> Double { return x * v.x + y * v.y + z * v.z }
    func lengthSq() -> Double { return x * x + y * y + z * z }
    func length() -> Double { return (x * x + y * y + z * z).squareRoot() }
    func manhattanLength() -> Double { return abs(x) + abs(y) + abs(z) }
    @discardableResult func normalize() -> Vector3 { let l = length(); return divideScalar(l == 0 ? 1 : l) }
    @discardableResult func setLength(_ l: Double) -> Vector3 { return normalize().multiplyScalar(l) }
    @discardableResult func lerp(_ v: Vector3, _ a: Double) -> Vector3 { x += (v.x - x) * a; y += (v.y - y) * a; z += (v.z - z) * a; return self }
    @discardableResult func lerpVectors(_ a: Vector3, _ b: Vector3, _ t: Double) -> Vector3 { return subVectors(b, a).multiplyScalar(t).add(a) }
    @discardableResult func cross(_ v: Vector3) -> Vector3 { return crossVectors(self, v) }
    @discardableResult func crossVectors(_ a: Vector3, _ b: Vector3) -> Vector3 {
        let ax = a.x, ay = a.y, az = a.z, bx = b.x, by = b.y, bz = b.z
        x = ay * bz - az * by; y = az * bx - ax * bz; z = ax * by - ay * bx; return self
    }
    @discardableResult func projectOnVector(_ v: Vector3) -> Vector3 {
        let d = v.lengthSq(); if d == 0 { return set(0, 0, 0) }
        let s = v.dot(self) / d; return copy(v).multiplyScalar(s)
    }
    @discardableResult func projectOnPlane(_ n: Vector3) -> Vector3 {
        let t = Vector3().copy(self).projectOnVector(n); return sub(t)
    }
    @discardableResult func reflect(_ n: Vector3) -> Vector3 {
        let t = Vector3().copy(n).multiplyScalar(2 * dot(n)); return sub(t)
    }
    func angleTo(_ v: Vector3) -> Double {
        let d = (lengthSq() * v.lengthSq()).squareRoot()
        if d == 0 { return Double.pi / 2 }
        let t = dot(v) / d
        return acos(Swift.max(-1, Swift.min(1, t)))
    }
    func distanceTo(_ v: Vector3) -> Double { return distanceToSquared(v).squareRoot() }
    func distanceToSquared(_ v: Vector3) -> Double { let dx = x - v.x, dy = y - v.y, dz = z - v.z; return dx * dx + dy * dy + dz * dz }
    func manhattanDistanceTo(_ v: Vector3) -> Double { return abs(x - v.x) + abs(y - v.y) + abs(z - v.z) }
    @discardableResult func setFromSpherical(_ s: Spherical) -> Vector3 { return setFromSphericalCoords(s.radius, s.phi, s.theta) }
    @discardableResult func setFromSphericalCoords(_ r: Double, _ phi: Double, _ theta: Double) -> Vector3 {
        let sp = sin(phi)
        x = r * sp * sin(theta); y = r * cos(phi); z = r * sp * cos(theta); return self
    }
    @discardableResult func setFromMatrixPosition(_ m: Matrix4) -> Vector3 { let e = m.elements; x = e[12]; y = e[13]; z = e[14]; return self }
    @discardableResult func setFromMatrixScale(_ m: Matrix4) -> Vector3 {
        let sx = setFromMatrixColumn(m, 0).length(), sy = setFromMatrixColumn(m, 1).length(), sz = setFromMatrixColumn(m, 2).length()
        x = sx; y = sy; z = sz; return self
    }
    @discardableResult func setFromMatrixColumn(_ m: Matrix4, _ i: Int) -> Vector3 { return fromArray(m.elements, i * 4) }
    @discardableResult func setFromEuler(_ e: Euler) -> Vector3 { x = e.x; y = e.y; z = e.z; return self }
    func equals(_ v: Vector3) -> Bool { return v.x == x && v.y == y && v.z == z }
    @discardableResult func fromArray(_ a: [Double], _ o: Int = 0) -> Vector3 { x = a[o]; y = a[o + 1]; z = a[o + 2]; return self }
    @discardableResult func fromArray(_ a: [Float], _ o: Int = 0) -> Vector3 { x = Double(a[o]); y = Double(a[o + 1]); z = Double(a[o + 2]); return self }
    func toArray() -> [Double] { return [x, y, z] }
    @discardableResult func fromBufferAttribute(_ a: BufferAttribute, _ i: Int) -> Vector3 { x = a.getX(i); y = a.getY(i); z = a.getZ(i); return self }
    @discardableResult func randomDirection() -> Vector3 {
        let u = (random() - 0.5) * 2, t = random() * Double.pi * 2, f = (1 - u * u).squareRoot()
        x = f * cos(t); y = u; z = f * sin(t); return self
    }
}
func + (a: Vector3, b: Vector3) -> Vector3 { return Vector3(a.x + b.x, a.y + b.y, a.z + b.z) }
func - (a: Vector3, b: Vector3) -> Vector3 { return Vector3(a.x - b.x, a.y - b.y, a.z - b.z) }
typealias V3 = Vector3

final class Spherical {
    var radius: Double, phi: Double, theta: Double
    init(_ r: Double = 1, _ p: Double = 0, _ t: Double = 0) { radius = r; phi = p; theta = t }
    @discardableResult func setFromVector3(_ v: Vector3) -> Spherical { return setFromCartesianCoords(v.x, v.y, v.z) }
    @discardableResult func setFromCartesianCoords(_ x: Double, _ y: Double, _ z: Double) -> Spherical {
        radius = (x * x + y * y + z * z).squareRoot()
        if radius == 0 { theta = 0; phi = 0 } else {
            theta = atan2(x, z); phi = acos(Swift.max(-1, Swift.min(1, y / radius)))
        }
        return self
    }
}
