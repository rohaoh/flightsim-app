// three.js Quaternion / Euler 대응
import Foundation

enum EulerOrder { case XYZ, YZX, ZXY, XZY, YXZ, ZYX }

final class Euler {
    var _x: Double, _y: Double, _z: Double, _order: EulerOrder
    var onChange: (() -> Void)?
    init(_ x: Double = 0, _ y: Double = 0, _ z: Double = 0, _ order: EulerOrder = .XYZ) { _x = x; _y = y; _z = z; _order = order }
    var x: Double { get { return _x } set { _x = newValue; onChange?() } }
    var y: Double { get { return _y } set { _y = newValue; onChange?() } }
    var z: Double { get { return _z } set { _z = newValue; onChange?() } }
    var order: EulerOrder { get { return _order } set { _order = newValue; onChange?() } }
    @discardableResult func set(_ x: Double, _ y: Double, _ z: Double, _ order: EulerOrder? = nil) -> Euler {
        _x = x; _y = y; _z = z; _order = order ?? _order; onChange?(); return self
    }
    func clone() -> Euler { return Euler(_x, _y, _z, _order) }
    @discardableResult func copy(_ e: Euler) -> Euler { _x = e._x; _y = e._y; _z = e._z; _order = e._order; onChange?(); return self }
    @discardableResult func setFromRotationMatrix(_ m: Matrix4, _ order: EulerOrder? = nil, _ update: Bool = true) -> Euler {
        let te = m.elements
        let m11 = te[0], m12 = te[4], m13 = te[8], m21 = te[1], m22 = te[5], m23 = te[9], m31 = te[2], m32 = te[6], m33 = te[10]
        let o = order ?? _order
        _order = o
        func cl(_ v: Double) -> Double { return Swift.max(-1, Swift.min(1, v)) }
        switch o {
        case .XYZ:
            _y = asin(cl(m13))
            if abs(m13) < 0.9999999 { _x = atan2(-m23, m33); _z = atan2(-m12, m11) } else { _x = atan2(m32, m22); _z = 0 }
        case .YXZ:
            _x = asin(-cl(m23))
            if abs(m23) < 0.9999999 { _y = atan2(m13, m33); _z = atan2(m21, m22) } else { _y = atan2(-m31, m11); _z = 0 }
        case .ZXY:
            _x = asin(cl(m32))
            if abs(m32) < 0.9999999 { _y = atan2(-m31, m33); _z = atan2(-m12, m22) } else { _y = 0; _z = atan2(m21, m11) }
        case .ZYX:
            _y = asin(-cl(m31))
            if abs(m31) < 0.9999999 { _x = atan2(m32, m33); _z = atan2(m21, m11) } else { _x = 0; _z = atan2(-m12, m22) }
        case .YZX:
            _z = asin(cl(m21))
            if abs(m21) < 0.9999999 { _x = atan2(-m23, m22); _y = atan2(-m31, m11) } else { _x = 0; _y = atan2(m13, m33) }
        case .XZY:
            _z = asin(-cl(m12))
            if abs(m12) < 0.9999999 { _x = atan2(m32, m22); _y = atan2(m13, m11) } else { _x = atan2(-m23, m33); _y = 0 }
        }
        if update { onChange?() }
        return self
    }
    @discardableResult func setFromQuaternion(_ q: Quaternion, _ order: EulerOrder? = nil, _ update: Bool = true) -> Euler {
        let m = Matrix4().makeRotationFromQuaternion(q)
        return setFromRotationMatrix(m, order, update)
    }
    @discardableResult func setFromVector3(_ v: Vector3, _ order: EulerOrder? = nil) -> Euler { return set(v.x, v.y, v.z, order ?? _order) }
    func equals(_ e: Euler) -> Bool { return e._x == _x && e._y == _y && e._z == _z && e._order == _order }
}

final class Quaternion {
    var _x: Double, _y: Double, _z: Double, _w: Double
    var onChange: (() -> Void)?
    init(_ x: Double = 0, _ y: Double = 0, _ z: Double = 0, _ w: Double = 1) { _x = x; _y = y; _z = z; _w = w }
    var x: Double { get { return _x } set { _x = newValue; onChange?() } }
    var y: Double { get { return _y } set { _y = newValue; onChange?() } }
    var z: Double { get { return _z } set { _z = newValue; onChange?() } }
    var w: Double { get { return _w } set { _w = newValue; onChange?() } }
    @discardableResult func set(_ x: Double, _ y: Double, _ z: Double, _ w: Double) -> Quaternion { _x = x; _y = y; _z = z; _w = w; onChange?(); return self }
    func clone() -> Quaternion { return Quaternion(_x, _y, _z, _w) }
    @discardableResult func copy(_ q: Quaternion) -> Quaternion { _x = q.x; _y = q.y; _z = q.z; _w = q.w; onChange?(); return self }
    @discardableResult func setFromEuler(_ euler: Euler, _ update: Bool = true) -> Quaternion {
        let x = euler.x, y = euler.y, z = euler.z
        let c1 = cos(x / 2), c2 = cos(y / 2), c3 = cos(z / 2)
        let s1 = sin(x / 2), s2 = sin(y / 2), s3 = sin(z / 2)
        switch euler.order {
        case .XYZ:
            _x = s1 * c2 * c3 + c1 * s2 * s3; _y = c1 * s2 * c3 - s1 * c2 * s3
            _z = c1 * c2 * s3 + s1 * s2 * c3; _w = c1 * c2 * c3 - s1 * s2 * s3
        case .YXZ:
            _x = s1 * c2 * c3 + c1 * s2 * s3; _y = c1 * s2 * c3 - s1 * c2 * s3
            _z = c1 * c2 * s3 - s1 * s2 * c3; _w = c1 * c2 * c3 + s1 * s2 * s3
        case .ZXY:
            _x = s1 * c2 * c3 - c1 * s2 * s3; _y = c1 * s2 * c3 + s1 * c2 * s3
            _z = c1 * c2 * s3 + s1 * s2 * c3; _w = c1 * c2 * c3 - s1 * s2 * s3
        case .ZYX:
            _x = s1 * c2 * c3 - c1 * s2 * s3; _y = c1 * s2 * c3 + s1 * c2 * s3
            _z = c1 * c2 * s3 - s1 * s2 * c3; _w = c1 * c2 * c3 + s1 * s2 * s3
        case .YZX:
            _x = s1 * c2 * c3 + c1 * s2 * s3; _y = c1 * s2 * c3 + s1 * c2 * s3
            _z = c1 * c2 * s3 - s1 * s2 * c3; _w = c1 * c2 * c3 - s1 * s2 * s3
        case .XZY:
            _x = s1 * c2 * c3 - c1 * s2 * s3; _y = c1 * s2 * c3 - s1 * c2 * s3
            _z = c1 * c2 * s3 + s1 * s2 * c3; _w = c1 * c2 * c3 + s1 * s2 * s3
        }
        if update { onChange?() }
        return self
    }
    @discardableResult func setFromAxisAngle(_ axis: Vector3, _ angle: Double) -> Quaternion {
        let h = angle / 2, s = sin(h)
        _x = axis.x * s; _y = axis.y * s; _z = axis.z * s; _w = cos(h)
        onChange?(); return self
    }
    @discardableResult func setFromRotationMatrix(_ m: Matrix4) -> Quaternion {
        let te = m.elements
        let m11 = te[0], m12 = te[4], m13 = te[8], m21 = te[1], m22 = te[5], m23 = te[9], m31 = te[2], m32 = te[6], m33 = te[10]
        let trace = m11 + m22 + m33
        if trace > 0 {
            let s = 0.5 / (trace + 1.0).squareRoot()
            _w = 0.25 / s; _x = (m32 - m23) * s; _y = (m13 - m31) * s; _z = (m21 - m12) * s
        } else if m11 > m22 && m11 > m33 {
            let s = 2.0 * (1.0 + m11 - m22 - m33).squareRoot()
            _w = (m32 - m23) / s; _x = 0.25 * s; _y = (m12 + m21) / s; _z = (m13 + m31) / s
        } else if m22 > m33 {
            let s = 2.0 * (1.0 + m22 - m11 - m33).squareRoot()
            _w = (m13 - m31) / s; _x = (m12 + m21) / s; _y = 0.25 * s; _z = (m23 + m32) / s
        } else {
            let s = 2.0 * (1.0 + m33 - m11 - m22).squareRoot()
            _w = (m21 - m12) / s; _x = (m13 + m31) / s; _y = (m23 + m32) / s; _z = 0.25 * s
        }
        onChange?(); return self
    }
    @discardableResult func setFromUnitVectors(_ vFrom: Vector3, _ vTo: Vector3) -> Quaternion {
        let eps = 0.000001
        var r = vFrom.dot(vTo) + 1
        if r < eps {
            r = 0
            if abs(vFrom.x) > abs(vFrom.z) { _x = -vFrom.y; _y = vFrom.x; _z = 0; _w = r }
            else { _x = 0; _y = -vFrom.z; _z = vFrom.y; _w = r }
        } else {
            _x = vFrom.y * vTo.z - vFrom.z * vTo.y
            _y = vFrom.z * vTo.x - vFrom.x * vTo.z
            _z = vFrom.x * vTo.y - vFrom.y * vTo.x
            _w = r
        }
        return normalize()
    }
    func angleTo(_ q: Quaternion) -> Double { return 2 * acos(abs(Swift.max(-1, Swift.min(1, dot(q))))) }
    @discardableResult func rotateTowards(_ q: Quaternion, _ step: Double) -> Quaternion {
        let a = angleTo(q); if a == 0 { return self }
        let t = Swift.min(1, step / a); return slerp(q, t)
    }
    @discardableResult func identity() -> Quaternion { return set(0, 0, 0, 1) }
    @discardableResult func invert() -> Quaternion { return conjugate() }
    @discardableResult func conjugate() -> Quaternion { _x *= -1; _y *= -1; _z *= -1; onChange?(); return self }
    func dot(_ v: Quaternion) -> Double { return _x * v._x + _y * v._y + _z * v._z + _w * v._w }
    func lengthSq() -> Double { return _x * _x + _y * _y + _z * _z + _w * _w }
    func length() -> Double { return lengthSq().squareRoot() }
    @discardableResult func normalize() -> Quaternion {
        var l = length()
        if l == 0 { _x = 0; _y = 0; _z = 0; _w = 1 } else {
            l = 1 / l; _x *= l; _y *= l; _z *= l; _w *= l
        }
        onChange?(); return self
    }
    @discardableResult func multiply(_ q: Quaternion) -> Quaternion { return multiplyQuaternions(self, q) }
    @discardableResult func premultiply(_ q: Quaternion) -> Quaternion { return multiplyQuaternions(q, self) }
    @discardableResult func multiplyQuaternions(_ a: Quaternion, _ b: Quaternion) -> Quaternion {
        let qax = a._x, qay = a._y, qaz = a._z, qaw = a._w
        let qbx = b._x, qby = b._y, qbz = b._z, qbw = b._w
        _x = qax * qbw + qaw * qbx + qay * qbz - qaz * qby
        _y = qay * qbw + qaw * qby + qaz * qbx - qax * qbz
        _z = qaz * qbw + qaw * qbz + qax * qby - qay * qbx
        _w = qaw * qbw - qax * qbx - qay * qby - qaz * qbz
        onChange?(); return self
    }
    @discardableResult func slerp(_ qb: Quaternion, _ t: Double) -> Quaternion {
        if t == 0 { return self }
        if t == 1 { return copy(qb) }
        let x = _x, y = _y, z = _z, w = _w
        var cosHalfTheta = w * qb._w + x * qb._x + y * qb._y + z * qb._z
        if cosHalfTheta < 0 {
            _w = -qb._w; _x = -qb._x; _y = -qb._y; _z = -qb._z
            cosHalfTheta = -cosHalfTheta
        } else { _ = copy(qb) }
        if cosHalfTheta >= 1.0 { _w = w; _x = x; _y = y; _z = z; return self }
        let sqrSinHalfTheta = 1.0 - cosHalfTheta * cosHalfTheta
        if sqrSinHalfTheta <= Double.ulpOfOne {
            let s = 1 - t
            _w = s * w + t * _w; _x = s * x + t * _x; _y = s * y + t * _y; _z = s * z + t * _z
            _ = normalize(); return self
        }
        let sinHalfTheta = sqrSinHalfTheta.squareRoot()
        let halfTheta = atan2(sinHalfTheta, cosHalfTheta)
        let ratioA = sin((1 - t) * halfTheta) / sinHalfTheta, ratioB = sin(t * halfTheta) / sinHalfTheta
        _w = w * ratioA + _w * ratioB; _x = x * ratioA + _x * ratioB; _y = y * ratioA + _y * ratioB; _z = z * ratioA + _z * ratioB
        onChange?(); return self
    }
    @discardableResult func slerpQuaternions(_ a: Quaternion, _ b: Quaternion, _ t: Double) -> Quaternion { return copy(a).slerp(b, t) }
    func equals(_ q: Quaternion) -> Bool { return q._x == _x && q._y == _y && q._z == _z && q._w == _w }
    @discardableResult func fromArray(_ a: [Double], _ o: Int = 0) -> Quaternion { _x = a[o]; _y = a[o + 1]; _z = a[o + 2]; _w = a[o + 3]; onChange?(); return self }
    @discardableResult func fromArray(_ a: [Float], _ o: Int = 0) -> Quaternion { _x = Double(a[o]); _y = Double(a[o + 1]); _z = Double(a[o + 2]); _w = Double(a[o + 3]); onChange?(); return self }
    func toArray() -> [Double] { return [_x, _y, _z, _w] }
}
typealias QT = Quaternion
