// three.js Vector2 / Vector4 대응
import Foundation

final class Vector2 {
    var x: Double, y: Double
    init(_ x: Double = 0, _ y: Double = 0) { self.x = x; self.y = y }
    @discardableResult func set(_ x: Double, _ y: Double) -> Vector2 { self.x = x; self.y = y; return self }
    @discardableResult func setScalar(_ s: Double) -> Vector2 { x = s; y = s; return self }
    func clone() -> Vector2 { return Vector2(x, y) }
    @discardableResult func copy(_ v: Vector2) -> Vector2 { x = v.x; y = v.y; return self }
    @discardableResult func add(_ v: Vector2) -> Vector2 { x += v.x; y += v.y; return self }
    @discardableResult func addScalar(_ s: Double) -> Vector2 { x += s; y += s; return self }
    @discardableResult func addVectors(_ a: Vector2, _ b: Vector2) -> Vector2 { x = a.x + b.x; y = a.y + b.y; return self }
    @discardableResult func addScaledVector(_ v: Vector2, _ s: Double) -> Vector2 { x += v.x * s; y += v.y * s; return self }
    @discardableResult func sub(_ v: Vector2) -> Vector2 { x -= v.x; y -= v.y; return self }
    @discardableResult func subScalar(_ s: Double) -> Vector2 { x -= s; y -= s; return self }
    @discardableResult func subVectors(_ a: Vector2, _ b: Vector2) -> Vector2 { x = a.x - b.x; y = a.y - b.y; return self }
    @discardableResult func multiply(_ v: Vector2) -> Vector2 { x *= v.x; y *= v.y; return self }
    @discardableResult func multiplyScalar(_ s: Double) -> Vector2 { x *= s; y *= s; return self }
    @discardableResult func divide(_ v: Vector2) -> Vector2 { x /= v.x; y /= v.y; return self }
    @discardableResult func divideScalar(_ s: Double) -> Vector2 { return multiplyScalar(1 / s) }
    @discardableResult func min(_ v: Vector2) -> Vector2 { x = Swift.min(x, v.x); y = Swift.min(y, v.y); return self }
    @discardableResult func max(_ v: Vector2) -> Vector2 { x = Swift.max(x, v.x); y = Swift.max(y, v.y); return self }
    @discardableResult func clamp(_ lo: Vector2, _ hi: Vector2) -> Vector2 { x = Swift.max(lo.x, Swift.min(hi.x, x)); y = Swift.max(lo.y, Swift.min(hi.y, y)); return self }
    @discardableResult func floor() -> Vector2 { x = Foundation.floor(x); y = Foundation.floor(y); return self }
    @discardableResult func ceil() -> Vector2 { x = Foundation.ceil(x); y = Foundation.ceil(y); return self }
    @discardableResult func round() -> Vector2 { x = jsRound(x); y = jsRound(y); return self }
    @discardableResult func negate() -> Vector2 { x = -x; y = -y; return self }
    func dot(_ v: Vector2) -> Double { return x * v.x + y * v.y }
    func cross(_ v: Vector2) -> Double { return x * v.y - y * v.x }
    func lengthSq() -> Double { return x * x + y * y }
    func length() -> Double { return (x * x + y * y).squareRoot() }
    @discardableResult func normalize() -> Vector2 { let l = length(); return divideScalar(l == 0 ? 1 : l) }
    func angle() -> Double { let a = atan2(-y, -x) + Double.pi; return a }
    func distanceTo(_ v: Vector2) -> Double { return distanceToSquared(v).squareRoot() }
    func distanceToSquared(_ v: Vector2) -> Double { let dx = x - v.x, dy = y - v.y; return dx * dx + dy * dy }
    @discardableResult func setLength(_ l: Double) -> Vector2 { return normalize().multiplyScalar(l) }
    @discardableResult func lerp(_ v: Vector2, _ a: Double) -> Vector2 { x += (v.x - x) * a; y += (v.y - y) * a; return self }
    func equals(_ v: Vector2) -> Bool { return v.x == x && v.y == y }
    @discardableResult func rotateAround(_ c: Vector2, _ a: Double) -> Vector2 {
        let co = cos(a), si = sin(a), dx = x - c.x, dy = y - c.y
        x = dx * co - dy * si + c.x; y = dx * si + dy * co + c.y; return self
    }
    func toArray() -> [Double] { return [x, y] }
}
typealias V2 = Vector2

final class Vector4 {
    var x: Double, y: Double, z: Double, w: Double
    init(_ x: Double = 0, _ y: Double = 0, _ z: Double = 0, _ w: Double = 1) { self.x = x; self.y = y; self.z = z; self.w = w }
    @discardableResult func set(_ x: Double, _ y: Double, _ z: Double, _ w: Double) -> Vector4 { self.x = x; self.y = y; self.z = z; self.w = w; return self }
    func clone() -> Vector4 { return Vector4(x, y, z, w) }
    @discardableResult func copy(_ v: Vector4) -> Vector4 { x = v.x; y = v.y; z = v.z; w = v.w; return self }
    @discardableResult func multiplyScalar(_ s: Double) -> Vector4 { x *= s; y *= s; z *= s; w *= s; return self }
    @discardableResult func applyMatrix4(_ m: Matrix4) -> Vector4 {
        let e = m.elements
        let nx = e[0] * x + e[4] * y + e[8] * z + e[12] * w
        let ny = e[1] * x + e[5] * y + e[9] * z + e[13] * w
        let nz = e[2] * x + e[6] * y + e[10] * z + e[14] * w
        let nw = e[3] * x + e[7] * y + e[11] * z + e[15] * w
        x = nx; y = ny; z = nz; w = nw; return self
    }
    func dot(_ v: Vector4) -> Double { return x * v.x + y * v.y + z * v.z + w * v.w }
    func toArray() -> [Double] { return [x, y, z, w] }
}
