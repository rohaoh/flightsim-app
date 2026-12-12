// three.js MathUtils + Box3 / Sphere / Plane / Frustum / Ray / Line3 대응
import Foundation

enum MathUtils {
    static let DEG2RAD = Double.pi / 180, RAD2DEG = 180 / Double.pi
    static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { return Swift.max(lo, Swift.min(hi, v)) }
    static func euclideanModulo(_ n: Double, _ m: Double) -> Double { return ((n.truncatingRemainder(dividingBy: m)) + m).truncatingRemainder(dividingBy: m) }
    static func mapLinear(_ x: Double, _ a1: Double, _ a2: Double, _ b1: Double, _ b2: Double) -> Double { return b1 + (x - a1) * (b2 - b1) / (a2 - a1) }
    static func inverseLerp(_ x: Double, _ y: Double, _ v: Double) -> Double { return x != y ? (v - x) / (y - x) : 0 }
    static func lerp(_ x: Double, _ y: Double, _ t: Double) -> Double { return (1 - t) * x + t * y }
    static func damp(_ x: Double, _ y: Double, _ lambda: Double, _ dt: Double) -> Double { return lerp(x, y, 1 - exp(-lambda * dt)) }
    static func smoothstep(_ x: Double, _ mn: Double, _ mx: Double) -> Double {
        if x <= mn { return 0 }; if x >= mx { return 1 }
        let t = (x - mn) / (mx - mn); return t * t * (3 - 2 * t)
    }
    static func degToRad(_ d: Double) -> Double { return d * DEG2RAD }
    static func radToDeg(_ r: Double) -> Double { return r * RAD2DEG }
    static func isPowerOfTwo(_ v: Int) -> Bool { return (v & (v - 1)) == 0 && v != 0 }
    static func ceilPowerOfTwo(_ v: Double) -> Double { return pow(2, ceil(log(v) / M_LN2)) }
    static func floorPowerOfTwo(_ v: Double) -> Double { return pow(2, floor(log(v) / M_LN2)) }
    static func randFloat(_ lo: Double, _ hi: Double) -> Double { return lo + rnd01() * (hi - lo) }
    static func randFloatSpread(_ r: Double) -> Double { return r * (0.5 - rnd01()) }
}

final class Box3 {
    var min: Vector3, max: Vector3
    init(_ mn: Vector3 = Vector3(Double.infinity, Double.infinity, Double.infinity), _ mx: Vector3 = Vector3(-Double.infinity, -Double.infinity, -Double.infinity)) { min = mn; max = mx }
    @discardableResult func set(_ mn: Vector3, _ mx: Vector3) -> Box3 { min.copy(mn); max.copy(mx); return self }
    @discardableResult func setFromPoints(_ pts: [Vector3]) -> Box3 { makeEmpty(); for p in pts { expandByPoint(p) }; return self }
    @discardableResult func setFromCenterAndSize(_ c: Vector3, _ s: Vector3) -> Box3 {
        let h = s.clone().multiplyScalar(0.5); min.copy(c).sub(h); max.copy(c).add(h); return self
    }
    @discardableResult func setFromBufferAttribute(_ a: BufferAttribute) -> Box3 {
        var mnx = Double.infinity, mny = Double.infinity, mnz = Double.infinity, mxx = -Double.infinity, mxy = -Double.infinity, mxz = -Double.infinity
        for i in 0..<a.count {
            let x = a.getX(i), y = a.getY(i), z = a.getZ(i)
            if x < mnx { mnx = x }; if y < mny { mny = y }; if z < mnz { mnz = z }
            if x > mxx { mxx = x }; if y > mxy { mxy = y }; if z > mxz { mxz = z }
        }
        min.set(mnx, mny, mnz); max.set(mxx, mxy, mxz); return self
    }
    @discardableResult func setFromObject(_ o: Object3D, _ precise: Bool = false) -> Box3 { makeEmpty(); return expandByObject(o, precise) }
    func clone() -> Box3 { return Box3().copy(self) }
    @discardableResult func copy(_ b: Box3) -> Box3 { min.copy(b.min); max.copy(b.max); return self }
    @discardableResult func makeEmpty() -> Box3 { min.set(Double.infinity, Double.infinity, Double.infinity); max.set(-Double.infinity, -Double.infinity, -Double.infinity); return self }
    func isEmpty() -> Bool { return max.x < min.x || max.y < min.y || max.z < min.z }
    @discardableResult func getCenter(_ t: Vector3) -> Vector3 { return isEmpty() ? t.set(0, 0, 0) : t.addVectors(min, max).multiplyScalar(0.5) }
    func getSize(_ t: Vector3) -> Vector3 { return isEmpty() ? t.set(0, 0, 0) : t.subVectors(max, min) }
    @discardableResult func expandByPoint(_ p: Vector3) -> Box3 { min.min(p); max.max(p); return self }
    @discardableResult func expandByVector(_ v: Vector3) -> Box3 { min.sub(v); max.add(v); return self }
    @discardableResult func expandByScalar(_ s: Double) -> Box3 { min.addScalar(-s); max.addScalar(s); return self }
    @discardableResult func expandByObject(_ object: Object3D, _ precise: Bool = false) -> Box3 {
        object.updateWorldMatrix(false, false)
        if let g = (object as? GeometryHolder)?.geometryRef {
            if g.boundingBox == nil { g.computeBoundingBox() }
            let b = g.boundingBox!.clone().applyMatrix4(object.matrixWorld)
            _ = union(b)
        }
        for c in object.children { _ = expandByObject(c, precise) }
        return self
    }
    func containsPoint(_ p: Vector3) -> Bool { return !(p.x < min.x || p.x > max.x || p.y < min.y || p.y > max.y || p.z < min.z || p.z > max.z) }
    func containsBox(_ b: Box3) -> Bool { return min.x <= b.min.x && b.max.x <= max.x && min.y <= b.min.y && b.max.y <= max.y && min.z <= b.min.z && b.max.z <= max.z }
    func intersectsBox(_ b: Box3) -> Bool { return !(b.max.x < min.x || b.min.x > max.x || b.max.y < min.y || b.min.y > max.y || b.max.z < min.z || b.min.z > max.z) }
    func intersectsSphere(_ s: Sphere) -> Bool { let c = clampPoint(s.center, Vector3()); return c.distanceToSquared(s.center) <= s.radius * s.radius }
    func clampPoint(_ p: Vector3, _ t: Vector3) -> Vector3 { return t.copy(p).clamp(min, max) }
    func distanceToPoint(_ p: Vector3) -> Double { return clampPoint(p, Vector3()).distanceTo(p) }
    func getBoundingSphere(_ t: Sphere) -> Sphere {
        if isEmpty() { t.makeEmpty() } else { _ = getCenter(t.center); t.radius = getSize(Vector3()).length() * 0.5 }
        return t
    }
    @discardableResult func intersect(_ b: Box3) -> Box3 { min.max(b.min); max.min(b.max); if isEmpty() { makeEmpty() }; return self }
    @discardableResult func union(_ b: Box3) -> Box3 { min.min(b.min); max.max(b.max); return self }
    @discardableResult func applyMatrix4(_ m: Matrix4) -> Box3 {
        if isEmpty() { return self }
        let pts = [Vector3(min.x, min.y, min.z), Vector3(min.x, min.y, max.z), Vector3(min.x, max.y, min.z), Vector3(min.x, max.y, max.z),
                   Vector3(max.x, min.y, min.z), Vector3(max.x, min.y, max.z), Vector3(max.x, max.y, min.z), Vector3(max.x, max.y, max.z)]
        makeEmpty()
        for p in pts { expandByPoint(p.applyMatrix4(m)) }
        return self
    }
    @discardableResult func translate(_ o: Vector3) -> Box3 { min.add(o); max.add(o); return self }
    func equals(_ b: Box3) -> Bool { return b.min.equals(min) && b.max.equals(max) }
}

final class Sphere {
    var center: Vector3, radius: Double
    init(_ c: Vector3 = Vector3(), _ r: Double = -1) { center = c; radius = r }
    @discardableResult func set(_ c: Vector3, _ r: Double) -> Sphere { center.copy(c); radius = r; return self }
    func clone() -> Sphere { return Sphere(center.clone(), radius) }
    @discardableResult func copy(_ s: Sphere) -> Sphere { center.copy(s.center); radius = s.radius; return self }
    @discardableResult func makeEmpty() -> Sphere { center.set(0, 0, 0); radius = -1; return self }
    func isEmpty() -> Bool { return radius < 0 }
    @discardableResult func setFromPoints(_ pts: [Vector3], _ c: Vector3? = nil) -> Sphere {
        if let c = c { center.copy(c) } else { _ = Box3().setFromPoints(pts).getCenter(center) }
        var mr = 0.0
        for p in pts { mr = Swift.max(mr, center.distanceToSquared(p)) }
        radius = mr.squareRoot(); return self
    }
    func containsPoint(_ p: Vector3) -> Bool { return p.distanceToSquared(center) <= radius * radius }
    func distanceToPoint(_ p: Vector3) -> Double { return p.distanceTo(center) - radius }
    func intersectsSphere(_ s: Sphere) -> Bool { let r = radius + s.radius; return s.center.distanceToSquared(center) <= r * r }
    func intersectsBox(_ b: Box3) -> Bool { return b.intersectsSphere(self) }
    func intersectsPlane(_ p: Plane) -> Bool { return abs(p.distanceToPoint(center)) <= radius }
    @discardableResult func applyMatrix4(_ m: Matrix4) -> Sphere { center.applyMatrix4(m); radius *= m.getMaxScaleOnAxis(); return self }
    @discardableResult func translate(_ o: Vector3) -> Sphere { center.add(o); return self }
    @discardableResult func expandByPoint(_ p: Vector3) -> Sphere {
        if isEmpty() { center.copy(p); radius = 0; return self }
        let d = Vector3().subVectors(p, center), l2 = d.lengthSq()
        if l2 > radius * radius {
            let l = l2.squareRoot(), delta = (l - radius) * 0.5
            center.addScaledVector(d, delta / l); radius += delta
        }
        return self
    }
}

final class Plane {
    var normal: Vector3, constant: Double
    init(_ n: Vector3 = Vector3(1, 0, 0), _ c: Double = 0) { normal = n; constant = c }
    @discardableResult func set(_ n: Vector3, _ c: Double) -> Plane { normal.copy(n); constant = c; return self }
    @discardableResult func setComponents(_ x: Double, _ y: Double, _ z: Double, _ w: Double) -> Plane { normal.set(x, y, z); constant = w; return self }
    @discardableResult func setFromNormalAndCoplanarPoint(_ n: Vector3, _ p: Vector3) -> Plane { normal.copy(n); constant = -p.dot(normal); return self }
    @discardableResult func setFromCoplanarPoints(_ a: Vector3, _ b: Vector3, _ c: Vector3) -> Plane {
        let n = Vector3().subVectors(c, b).cross(Vector3().subVectors(a, b)).normalize()
        return setFromNormalAndCoplanarPoint(n, a)
    }
    func clone() -> Plane { return Plane(normal.clone(), constant) }
    @discardableResult func copy(_ p: Plane) -> Plane { normal.copy(p.normal); constant = p.constant; return self }
    @discardableResult func normalize() -> Plane { let il = 1.0 / normal.length(); normal.multiplyScalar(il); constant *= il; return self }
    @discardableResult func negate() -> Plane { constant *= -1; normal.negate(); return self }
    func distanceToPoint(_ p: Vector3) -> Double { return normal.dot(p) + constant }
    func distanceToSphere(_ s: Sphere) -> Double { return distanceToPoint(s.center) - s.radius }
    func projectPoint(_ p: Vector3, _ t: Vector3) -> Vector3 { return t.copy(p).addScaledVector(normal, -distanceToPoint(p)) }
    func coplanarPoint(_ t: Vector3) -> Vector3 { return t.copy(normal).multiplyScalar(-constant) }
    func intersectLine(_ a: Vector3, _ b: Vector3, _ t: Vector3) -> Vector3? {
        let dir = Vector3().subVectors(b, a)
        let denom = normal.dot(dir)
        if denom == 0 { if distanceToPoint(a) == 0 { return t.copy(a) }; return nil }
        let u = -(a.dot(normal) + constant) / denom
        if u < 0 || u > 1 { return nil }
        return t.copy(a).addScaledVector(dir, u)
    }
    @discardableResult func applyMatrix4(_ m: Matrix4, _ nm: Matrix3? = nil) -> Plane {
        let normalMatrix = nm ?? Matrix3().getNormalMatrix(m)
        let ref = coplanarPoint(Vector3()).applyMatrix4(m)
        normal.applyMatrix3(normalMatrix).normalize()
        constant = -ref.dot(normal); return self
    }
}

final class Frustum {
    var planes: [Plane] = [Plane(), Plane(), Plane(), Plane(), Plane(), Plane()]
    init() {}
    @discardableResult func setFromProjectionMatrix(_ m: Matrix4) -> Frustum {
        let me = m.elements
        let m0 = me[0], m1 = me[1], m2 = me[2], m3 = me[3], m4 = me[4], m5 = me[5], m6 = me[6], m7 = me[7]
        let m8 = me[8], m9 = me[9], m10 = me[10], m11 = me[11], m12 = me[12], m13 = me[13], m14 = me[14], m15 = me[15]
        planes[0].setComponents(m3 - m0, m7 - m4, m11 - m8, m15 - m12).normalize()
        planes[1].setComponents(m3 + m0, m7 + m4, m11 + m8, m15 + m12).normalize()
        planes[2].setComponents(m3 + m1, m7 + m5, m11 + m9, m15 + m13).normalize()
        planes[3].setComponents(m3 - m1, m7 - m5, m11 - m9, m15 - m13).normalize()
        planes[4].setComponents(m3 - m2, m7 - m6, m11 - m10, m15 - m14).normalize()
        planes[5].setComponents(m3 + m2, m7 + m6, m11 + m10, m15 + m14).normalize()
        return self
    }
    func intersectsSphere(_ s: Sphere) -> Bool {
        let c = s.center, nr = -s.radius
        for p in planes { if p.distanceToPoint(c) < nr { return false } }
        return true
    }
    func intersectsObject(_ o: Object3D) -> Bool {
        guard let g = (o as? GeometryHolder)?.geometryRef else { return false }
        if g.boundingSphere == nil { g.computeBoundingSphere() }
        let s = g.boundingSphere!.clone().applyMatrix4(o.matrixWorld)
        return intersectsSphere(s)
    }
    func containsPoint(_ p: Vector3) -> Bool {
        for pl in planes { if pl.distanceToPoint(p) < 0 { return false } }
        return true
    }
    func intersectsBox(_ box: Box3) -> Bool {
        let p = Vector3()
        for pl in planes {
            p.x = pl.normal.x > 0 ? box.max.x : box.min.x
            p.y = pl.normal.y > 0 ? box.max.y : box.min.y
            p.z = pl.normal.z > 0 ? box.max.z : box.min.z
            if pl.distanceToPoint(p) < 0 { return false }
        }
        return true
    }
}

final class Ray {
    var origin: Vector3, direction: Vector3
    init(_ o: Vector3 = Vector3(), _ d: Vector3 = Vector3(0, 0, -1)) { origin = o; direction = d }
    @discardableResult func set(_ o: Vector3, _ d: Vector3) -> Ray { origin.copy(o); direction.copy(d); return self }
    func at(_ t: Double, _ target: Vector3) -> Vector3 { return target.copy(origin).addScaledVector(direction, t) }
    @discardableResult func applyMatrix4(_ m: Matrix4) -> Ray { origin.applyMatrix4(m); direction.transformDirection(m); return self }
    func distanceToPlane(_ p: Plane) -> Double? {
        let denom = p.normal.dot(direction)
        if denom == 0 { return p.distanceToPoint(origin) == 0 ? 0 : nil }
        let t = -(origin.dot(p.normal) + p.constant) / denom
        return t >= 0 ? t : nil
    }
    func intersectPlane(_ p: Plane, _ target: Vector3) -> Vector3? {
        guard let t = distanceToPlane(p) else { return nil }
        return at(t, target)
    }
    func intersectSphere(_ s: Sphere, _ target: Vector3) -> Vector3? {
        let v1 = Vector3().subVectors(s.center, origin)
        let tca = v1.dot(direction), d2 = v1.dot(v1) - tca * tca, r2 = s.radius * s.radius
        if d2 > r2 { return nil }
        let thc = (r2 - d2).squareRoot(), t0 = tca - thc, t1 = tca + thc
        if t1 < 0 { return nil }
        if t0 < 0 { return at(t1, target) }
        return at(t0, target)
    }
    func intersectBox(_ box: Box3, _ target: Vector3) -> Vector3? {
        var tmin: Double, tmax: Double, tymin: Double, tymax: Double, tzmin: Double, tzmax: Double
        let invdirx = 1 / direction.x, invdiry = 1 / direction.y, invdirz = 1 / direction.z
        if invdirx >= 0 { tmin = (box.min.x - origin.x) * invdirx; tmax = (box.max.x - origin.x) * invdirx }
        else { tmin = (box.max.x - origin.x) * invdirx; tmax = (box.min.x - origin.x) * invdirx }
        if invdiry >= 0 { tymin = (box.min.y - origin.y) * invdiry; tymax = (box.max.y - origin.y) * invdiry }
        else { tymin = (box.max.y - origin.y) * invdiry; tymax = (box.min.y - origin.y) * invdiry }
        if tmin > tymax || tymin > tmax { return nil }
        if tymin > tmin || tmin.isNaN { tmin = tymin }
        if tymax < tmax || tmax.isNaN { tmax = tymax }
        if invdirz >= 0 { tzmin = (box.min.z - origin.z) * invdirz; tzmax = (box.max.z - origin.z) * invdirz }
        else { tzmin = (box.max.z - origin.z) * invdirz; tzmax = (box.min.z - origin.z) * invdirz }
        if tmin > tzmax || tzmin > tmax { return nil }
        if tzmin > tmin || tmin != tmin { tmin = tzmin }
        if tzmax < tmax || tmax != tmax { tmax = tzmax }
        if tmax < 0 { return nil }
        return at(tmin >= 0 ? tmin : tmax, target)
    }
    func intersectsBox(_ b: Box3) -> Bool { return intersectBox(b, Vector3()) != nil }
    func intersectTriangle(_ a: Vector3, _ b: Vector3, _ c: Vector3, _ backfaceCulling: Bool, _ target: Vector3) -> Vector3? {
        let edge1 = Vector3().subVectors(b, a), edge2 = Vector3().subVectors(c, a)
        let normal = Vector3().crossVectors(edge1, edge2)
        var DdN = direction.dot(normal)
        var sign: Double
        if DdN > 0 { if backfaceCulling { return nil }; sign = 1 }
        else if DdN < 0 { sign = -1; DdN = -DdN }
        else { return nil }
        let diff = Vector3().subVectors(origin, a)
        let DdQxE2 = sign * direction.dot(Vector3().crossVectors(diff, edge2))
        if DdQxE2 < 0 { return nil }
        let DdE1xQ = sign * direction.dot(edge1.cross(diff))
        if DdE1xQ < 0 { return nil }
        if DdQxE2 + DdE1xQ > DdN { return nil }
        let QdN = -sign * diff.dot(normal)
        if QdN < 0 { return nil }
        return at(QdN / DdN, target)
    }
}

final class Line3 {
    var start: Vector3, end: Vector3
    init(_ s: Vector3 = Vector3(), _ e: Vector3 = Vector3()) { start = s; end = e }
    @discardableResult func getCenter(_ t: Vector3) -> Vector3 { return t.addVectors(start, end).multiplyScalar(0.5) }
    func delta(_ t: Vector3) -> Vector3 { return t.subVectors(end, start) }
    func distanceSq() -> Double { return start.distanceToSquared(end) }
    func distance() -> Double { return start.distanceTo(end) }
    func at(_ t: Double, _ target: Vector3) -> Vector3 { return delta(target).multiplyScalar(t).add(start) }
    func closestPointToPointParameter(_ p: Vector3, _ clampToLine: Bool) -> Double {
        let sp = Vector3().subVectors(p, start), se = Vector3().subVectors(end, start)
        let l2 = se.dot(se)
        var t = l2 == 0 ? 0 : se.dot(sp) / l2
        if clampToLine { t = MathUtils.clamp(t, 0, 1) }
        return t
    }
    func closestPointToPoint(_ p: Vector3, _ clampToLine: Bool, _ target: Vector3) -> Vector3 {
        return delta(target).multiplyScalar(closestPointToPointParameter(p, clampToLine)).add(start)
    }
}
