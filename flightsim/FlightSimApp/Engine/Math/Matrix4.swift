// three.js Matrix3 / Matrix4 대응 (열 우선 elements)
import Foundation

final class Matrix3 {
    var elements: [Double] = [1, 0, 0, 0, 1, 0, 0, 0, 1]
    init() {}
    @discardableResult func set(_ n11: Double, _ n12: Double, _ n13: Double, _ n21: Double, _ n22: Double, _ n23: Double, _ n31: Double, _ n32: Double, _ n33: Double) -> Matrix3 {
        elements = [n11, n21, n31, n12, n22, n32, n13, n23, n33]; return self
    }
    @discardableResult func identity() -> Matrix3 { elements = [1, 0, 0, 0, 1, 0, 0, 0, 1]; return self }
    func clone() -> Matrix3 { let m = Matrix3(); m.elements = elements; return m }
    @discardableResult func copy(_ m: Matrix3) -> Matrix3 { elements = m.elements; return self }
    @discardableResult func setFromMatrix4(_ m: Matrix4) -> Matrix3 {
        let me = m.elements
        elements = [me[0], me[1], me[2], me[4], me[5], me[6], me[8], me[9], me[10]]; return self
    }
    @discardableResult func multiplyScalar(_ s: Double) -> Matrix3 { for i in 0..<9 { elements[i] *= s }; return self }
    func determinant() -> Double {
        let e = elements
        let a = e[0], b = e[1], c = e[2], d = e[3], ee = e[4], f = e[5], g = e[6], h = e[7], i = e[8]
        return a * ee * i - a * f * h - b * d * i + b * f * g + c * d * h - c * ee * g
    }
    @discardableResult func invert() -> Matrix3 {
        let e = elements
        let n11 = e[0], n21 = e[1], n31 = e[2], n12 = e[3], n22 = e[4], n32 = e[5], n13 = e[6], n23 = e[7], n33 = e[8]
        let t11 = n33 * n22 - n32 * n23, t12 = n32 * n13 - n33 * n12, t13 = n23 * n12 - n22 * n13
        let det = n11 * t11 + n21 * t12 + n31 * t13
        if det == 0 { return set(0, 0, 0, 0, 0, 0, 0, 0, 0) }
        let di = 1 / det
        elements[0] = t11 * di
        elements[1] = (n31 * n23 - n33 * n21) * di
        elements[2] = (n32 * n21 - n31 * n22) * di
        elements[3] = t12 * di
        elements[4] = (n33 * n11 - n31 * n13) * di
        elements[5] = (n31 * n12 - n32 * n11) * di
        elements[6] = t13 * di
        elements[7] = (n21 * n13 - n23 * n11) * di
        elements[8] = (n22 * n11 - n21 * n12) * di
        return self
    }
    @discardableResult func transpose() -> Matrix3 {
        var t: Double
        t = elements[1]; elements[1] = elements[3]; elements[3] = t
        t = elements[2]; elements[2] = elements[6]; elements[6] = t
        t = elements[5]; elements[5] = elements[7]; elements[7] = t
        return self
    }
    @discardableResult func getNormalMatrix(_ m4: Matrix4) -> Matrix3 { return setFromMatrix4(m4).invert().transpose() }
    @discardableResult func multiply(_ m: Matrix3) -> Matrix3 { return multiplyMatrices(self, m) }
    @discardableResult func multiplyMatrices(_ a: Matrix3, _ b: Matrix3) -> Matrix3 {
        let ae = a.elements, be = b.elements
        let a11 = ae[0], a12 = ae[3], a13 = ae[6], a21 = ae[1], a22 = ae[4], a23 = ae[7], a31 = ae[2], a32 = ae[5], a33 = ae[8]
        let b11 = be[0], b12 = be[3], b13 = be[6], b21 = be[1], b22 = be[4], b23 = be[7], b31 = be[2], b32 = be[5], b33 = be[8]
        elements[0] = a11 * b11 + a12 * b21 + a13 * b31
        elements[3] = a11 * b12 + a12 * b22 + a13 * b32
        elements[6] = a11 * b13 + a12 * b23 + a13 * b33
        elements[1] = a21 * b11 + a22 * b21 + a23 * b31
        elements[4] = a21 * b12 + a22 * b22 + a23 * b32
        elements[7] = a21 * b13 + a22 * b23 + a23 * b33
        elements[2] = a31 * b11 + a32 * b21 + a33 * b31
        elements[5] = a31 * b12 + a32 * b22 + a33 * b32
        elements[8] = a31 * b13 + a32 * b23 + a33 * b33
        return self
    }
    @discardableResult func setUvTransform(_ tx: Double, _ ty: Double, _ sx: Double, _ sy: Double, _ rotation: Double, _ cx: Double, _ cy: Double) -> Matrix3 {
        let c = cos(rotation), s = sin(rotation)
        return set(sx * c, sx * s, -sx * (c * cx + s * cy) + cx + tx,
                   -sy * s, sy * c, -sy * (-s * cx + c * cy) + cy + ty,
                   0, 0, 1)
    }
}

final class Matrix4 {
    var elements: [Double] = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
    init() {}
    @discardableResult func set(_ n11: Double, _ n12: Double, _ n13: Double, _ n14: Double,
                                _ n21: Double, _ n22: Double, _ n23: Double, _ n24: Double,
                                _ n31: Double, _ n32: Double, _ n33: Double, _ n34: Double,
                                _ n41: Double, _ n42: Double, _ n43: Double, _ n44: Double) -> Matrix4 {
        elements = [n11, n21, n31, n41, n12, n22, n32, n42, n13, n23, n33, n43, n14, n24, n34, n44]; return self
    }
    @discardableResult func identity() -> Matrix4 { elements = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]; return self }
    func clone() -> Matrix4 { let m = Matrix4(); m.elements = elements; return m }
    @discardableResult func copy(_ m: Matrix4) -> Matrix4 { elements = m.elements; return self }
    @discardableResult func copyPosition(_ m: Matrix4) -> Matrix4 { elements[12] = m.elements[12]; elements[13] = m.elements[13]; elements[14] = m.elements[14]; return self }
    @discardableResult func extractBasis(_ x: Vector3, _ y: Vector3, _ z: Vector3) -> Matrix4 {
        _ = x.setFromMatrixColumn(self, 0); _ = y.setFromMatrixColumn(self, 1); _ = z.setFromMatrixColumn(self, 2); return self
    }
    @discardableResult func makeBasis(_ x: Vector3, _ y: Vector3, _ z: Vector3) -> Matrix4 {
        return set(x.x, y.x, z.x, 0, x.y, y.y, z.y, 0, x.z, y.z, z.z, 0, 0, 0, 0, 1)
    }
    @discardableResult func extractRotation(_ m: Matrix4) -> Matrix4 {
        let me = m.elements
        let sx = 1 / Vector3(me[0], me[1], me[2]).length()
        let sy = 1 / Vector3(me[4], me[5], me[6]).length()
        let sz = 1 / Vector3(me[8], me[9], me[10]).length()
        elements[0] = me[0] * sx; elements[1] = me[1] * sx; elements[2] = me[2] * sx; elements[3] = 0
        elements[4] = me[4] * sy; elements[5] = me[5] * sy; elements[6] = me[6] * sy; elements[7] = 0
        elements[8] = me[8] * sz; elements[9] = me[9] * sz; elements[10] = me[10] * sz; elements[11] = 0
        elements[12] = 0; elements[13] = 0; elements[14] = 0; elements[15] = 1
        return self
    }
    @discardableResult func makeRotationFromEuler(_ euler: Euler) -> Matrix4 {
        let x = euler.x, y = euler.y, z = euler.z
        let a = cos(x), b = sin(x), c = cos(y), d = sin(y), e = cos(z), f = sin(z)
        switch euler.order {
        case .XYZ:
            let ae = a * e, af = a * f, be = b * e, bf = b * f
            elements[0] = c * e; elements[4] = -c * f; elements[8] = d
            elements[1] = af + be * d; elements[5] = ae - bf * d; elements[9] = -b * c
            elements[2] = bf - ae * d; elements[6] = be + af * d; elements[10] = a * c
        case .YXZ:
            let ce = c * e, cf = c * f, de = d * e, df = d * f
            elements[0] = ce + df * b; elements[4] = de * b - cf; elements[8] = a * d
            elements[1] = a * f; elements[5] = a * e; elements[9] = -b
            elements[2] = cf * b - de; elements[6] = df + ce * b; elements[10] = a * c
        case .ZXY:
            let ce = c * e, cf = c * f, de = d * e, df = d * f
            elements[0] = ce - df * b; elements[4] = -a * f; elements[8] = de + cf * b
            elements[1] = cf + de * b; elements[5] = a * e; elements[9] = df - ce * b
            elements[2] = -a * d; elements[6] = b; elements[10] = a * c
        case .ZYX:
            let ae = a * e, af = a * f, be = b * e, bf = b * f
            elements[0] = c * e; elements[4] = be * d - af; elements[8] = ae * d + bf
            elements[1] = c * f; elements[5] = bf * d + ae; elements[9] = af * d - be
            elements[2] = -d; elements[6] = b * c; elements[10] = a * c
        case .YZX:
            let ac = a * c, ad = a * d, bc = b * c, bd = b * d
            elements[0] = c * e; elements[4] = bd - ac * f; elements[8] = bc * f + ad
            elements[1] = f; elements[5] = a * e; elements[9] = -b * e
            elements[2] = -d * e; elements[6] = ad * f + bc; elements[10] = ac - bd * f
        case .XZY:
            let ac = a * c, ad = a * d, bc = b * c, bd = b * d
            elements[0] = c * e; elements[4] = -f; elements[8] = d * e
            elements[1] = ac * f + bd; elements[5] = a * e; elements[9] = ad * f - bc
            elements[2] = bc * f - ad; elements[6] = b * e; elements[10] = bd * f + ac
        }
        elements[3] = 0; elements[7] = 0; elements[11] = 0
        elements[12] = 0; elements[13] = 0; elements[14] = 0; elements[15] = 1
        return self
    }
    @discardableResult func makeRotationFromQuaternion(_ q: Quaternion) -> Matrix4 {
        return compose(Vector3(0, 0, 0), q, Vector3(1, 1, 1))
    }
    @discardableResult func lookAt(_ eye: Vector3, _ target: Vector3, _ up: Vector3) -> Matrix4 {
        let z = Vector3().subVectors(eye, target)
        if z.lengthSq() == 0 { z.z = 1 }
        z.normalize()
        let x = Vector3().crossVectors(up, z)
        if x.lengthSq() == 0 {
            if abs(up.z) == 1 { z.x += 0.0001 } else { z.z += 0.0001 }
            z.normalize()
            x.crossVectors(up, z)
        }
        x.normalize()
        let y = Vector3().crossVectors(z, x)
        elements[0] = x.x; elements[4] = y.x; elements[8] = z.x
        elements[1] = x.y; elements[5] = y.y; elements[9] = z.y
        elements[2] = x.z; elements[6] = y.z; elements[10] = z.z
        return self
    }
    @discardableResult func multiply(_ m: Matrix4) -> Matrix4 { return multiplyMatrices(self, m) }
    @discardableResult func premultiply(_ m: Matrix4) -> Matrix4 { return multiplyMatrices(m, self) }
    @discardableResult func multiplyMatrices(_ a: Matrix4, _ b: Matrix4) -> Matrix4 {
        let ae = a.elements, be = b.elements
        let a11 = ae[0], a12 = ae[4], a13 = ae[8], a14 = ae[12]
        let a21 = ae[1], a22 = ae[5], a23 = ae[9], a24 = ae[13]
        let a31 = ae[2], a32 = ae[6], a33 = ae[10], a34 = ae[14]
        let a41 = ae[3], a42 = ae[7], a43 = ae[11], a44 = ae[15]
        let b11 = be[0], b12 = be[4], b13 = be[8], b14 = be[12]
        let b21 = be[1], b22 = be[5], b23 = be[9], b24 = be[13]
        let b31 = be[2], b32 = be[6], b33 = be[10], b34 = be[14]
        let b41 = be[3], b42 = be[7], b43 = be[11], b44 = be[15]
        elements[0] = a11 * b11 + a12 * b21 + a13 * b31 + a14 * b41
        elements[4] = a11 * b12 + a12 * b22 + a13 * b32 + a14 * b42
        elements[8] = a11 * b13 + a12 * b23 + a13 * b33 + a14 * b43
        elements[12] = a11 * b14 + a12 * b24 + a13 * b34 + a14 * b44
        elements[1] = a21 * b11 + a22 * b21 + a23 * b31 + a24 * b41
        elements[5] = a21 * b12 + a22 * b22 + a23 * b32 + a24 * b42
        elements[9] = a21 * b13 + a22 * b23 + a23 * b33 + a24 * b43
        elements[13] = a21 * b14 + a22 * b24 + a23 * b34 + a24 * b44
        elements[2] = a31 * b11 + a32 * b21 + a33 * b31 + a34 * b41
        elements[6] = a31 * b12 + a32 * b22 + a33 * b32 + a34 * b42
        elements[10] = a31 * b13 + a32 * b23 + a33 * b33 + a34 * b43
        elements[14] = a31 * b14 + a32 * b24 + a33 * b34 + a34 * b44
        elements[3] = a41 * b11 + a42 * b21 + a43 * b31 + a44 * b41
        elements[7] = a41 * b12 + a42 * b22 + a43 * b32 + a44 * b42
        elements[11] = a41 * b13 + a42 * b23 + a43 * b33 + a44 * b43
        elements[15] = a41 * b14 + a42 * b24 + a43 * b34 + a44 * b44
        return self
    }
    @discardableResult func multiplyScalar(_ s: Double) -> Matrix4 { for i in 0..<16 { elements[i] *= s }; return self }
    func determinant() -> Double {
        let te = elements
        let n11 = te[0], n12 = te[4], n13 = te[8], n14 = te[12]
        let n21 = te[1], n22 = te[5], n23 = te[9], n24 = te[13]
        let n31 = te[2], n32 = te[6], n33 = te[10], n34 = te[14]
        let n41 = te[3], n42 = te[7], n43 = te[11], n44 = te[15]
        return n41 * (n14 * n23 * n32 - n13 * n24 * n32 - n14 * n22 * n33 + n12 * n24 * n33 + n13 * n22 * n34 - n12 * n23 * n34)
            + n42 * (n11 * n23 * n34 - n11 * n24 * n33 + n14 * n21 * n33 - n13 * n21 * n34 + n13 * n24 * n31 - n14 * n23 * n31)
            + n43 * (n11 * n24 * n32 - n11 * n22 * n34 - n14 * n21 * n32 + n12 * n21 * n34 + n14 * n22 * n31 - n12 * n24 * n31)
            + n44 * (-n13 * n22 * n31 - n11 * n23 * n32 + n11 * n22 * n33 + n13 * n21 * n32 - n12 * n21 * n33 + n12 * n23 * n31)
    }
    @discardableResult func transpose() -> Matrix4 {
        var t: Double
        t = elements[1]; elements[1] = elements[4]; elements[4] = t
        t = elements[2]; elements[2] = elements[8]; elements[8] = t
        t = elements[6]; elements[6] = elements[9]; elements[9] = t
        t = elements[3]; elements[3] = elements[12]; elements[12] = t
        t = elements[7]; elements[7] = elements[13]; elements[13] = t
        t = elements[11]; elements[11] = elements[14]; elements[14] = t
        return self
    }
    @discardableResult func setPosition(_ x: Double, _ y: Double, _ z: Double) -> Matrix4 { elements[12] = x; elements[13] = y; elements[14] = z; return self }
    @discardableResult func setPosition(_ v: Vector3) -> Matrix4 { return setPosition(v.x, v.y, v.z) }
    @discardableResult func invert() -> Matrix4 {
        let te = elements
        let n11 = te[0], n21 = te[1], n31 = te[2], n41 = te[3]
        let n12 = te[4], n22 = te[5], n32 = te[6], n42 = te[7]
        let n13 = te[8], n23 = te[9], n33 = te[10], n43 = te[11]
        let n14 = te[12], n24 = te[13], n34 = te[14], n44 = te[15]
        let t11 = n23 * n34 * n42 - n24 * n33 * n42 + n24 * n32 * n43 - n22 * n34 * n43 - n23 * n32 * n44 + n22 * n33 * n44
        let t12 = n14 * n33 * n42 - n13 * n34 * n42 - n14 * n32 * n43 + n12 * n34 * n43 + n13 * n32 * n44 - n12 * n33 * n44
        let t13 = n13 * n24 * n42 - n14 * n23 * n42 + n14 * n22 * n43 - n12 * n24 * n43 - n13 * n22 * n44 + n12 * n23 * n44
        let t14 = n14 * n23 * n32 - n13 * n24 * n32 - n14 * n22 * n33 + n12 * n24 * n33 + n13 * n22 * n34 - n12 * n23 * n34
        let det = n11 * t11 + n21 * t12 + n31 * t13 + n41 * t14
        if det == 0 { return set(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) }
        let di = 1 / det
        elements[0] = t11 * di
        elements[1] = (n24 * n33 * n41 - n23 * n34 * n41 - n24 * n31 * n43 + n21 * n34 * n43 + n23 * n31 * n44 - n21 * n33 * n44) * di
        elements[2] = (n22 * n34 * n41 - n24 * n32 * n41 + n24 * n31 * n42 - n21 * n34 * n42 - n22 * n31 * n44 + n21 * n32 * n44) * di
        elements[3] = (n23 * n32 * n41 - n22 * n33 * n41 - n23 * n31 * n42 + n21 * n33 * n42 + n22 * n31 * n43 - n21 * n32 * n43) * di
        elements[4] = t12 * di
        elements[5] = (n13 * n34 * n41 - n14 * n33 * n41 + n14 * n31 * n43 - n11 * n34 * n43 - n13 * n31 * n44 + n11 * n33 * n44) * di
        elements[6] = (n14 * n32 * n41 - n12 * n34 * n41 - n14 * n31 * n42 + n11 * n34 * n42 + n12 * n31 * n44 - n11 * n32 * n44) * di
        elements[7] = (n12 * n33 * n41 - n13 * n32 * n41 + n13 * n31 * n42 - n11 * n33 * n42 - n12 * n31 * n43 + n11 * n32 * n43) * di
        elements[8] = t13 * di
        elements[9] = (n14 * n23 * n41 - n13 * n24 * n41 - n14 * n21 * n43 + n11 * n24 * n43 + n13 * n21 * n44 - n11 * n23 * n44) * di
        elements[10] = (n12 * n24 * n41 - n14 * n22 * n41 + n14 * n21 * n42 - n11 * n24 * n42 - n12 * n21 * n44 + n11 * n22 * n44) * di
        elements[11] = (n13 * n22 * n41 - n12 * n23 * n41 - n13 * n21 * n42 + n11 * n23 * n42 + n12 * n21 * n43 - n11 * n22 * n43) * di
        elements[12] = t14 * di
        elements[13] = (n13 * n24 * n31 - n14 * n23 * n31 + n14 * n21 * n33 - n11 * n24 * n33 - n13 * n21 * n34 + n11 * n23 * n34) * di
        elements[14] = (n14 * n22 * n31 - n12 * n24 * n31 - n14 * n21 * n32 + n11 * n24 * n32 + n12 * n21 * n34 - n11 * n22 * n34) * di
        elements[15] = (n12 * n23 * n31 - n13 * n22 * n31 + n13 * n21 * n32 - n11 * n23 * n32 - n12 * n21 * n33 + n11 * n22 * n33) * di
        return self
    }
    @discardableResult func scale(_ v: Vector3) -> Matrix4 {
        let x = v.x, y = v.y, z = v.z
        elements[0] *= x; elements[4] *= y; elements[8] *= z
        elements[1] *= x; elements[5] *= y; elements[9] *= z
        elements[2] *= x; elements[6] *= y; elements[10] *= z
        elements[3] *= x; elements[7] *= y; elements[11] *= z
        return self
    }
    func getMaxScaleOnAxis() -> Double {
        let te = elements
        let sx = te[0] * te[0] + te[1] * te[1] + te[2] * te[2]
        let sy = te[4] * te[4] + te[5] * te[5] + te[6] * te[6]
        let sz = te[8] * te[8] + te[9] * te[9] + te[10] * te[10]
        return Swift.max(sx, sy, sz).squareRoot()
    }
    @discardableResult func makeTranslation(_ x: Double, _ y: Double, _ z: Double) -> Matrix4 { return set(1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z, 0, 0, 0, 1) }
    @discardableResult func makeTranslation(_ v: Vector3) -> Matrix4 { return makeTranslation(v.x, v.y, v.z) }
    @discardableResult func makeRotationX(_ t: Double) -> Matrix4 { let c = cos(t), s = sin(t); return set(1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0, 0, 0, 0, 1) }
    @discardableResult func makeRotationY(_ t: Double) -> Matrix4 { let c = cos(t), s = sin(t); return set(c, 0, s, 0, 0, 1, 0, 0, -s, 0, c, 0, 0, 0, 0, 1) }
    @discardableResult func makeRotationZ(_ t: Double) -> Matrix4 { let c = cos(t), s = sin(t); return set(c, -s, 0, 0, s, c, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
    @discardableResult func makeRotationAxis(_ axis: Vector3, _ angle: Double) -> Matrix4 {
        let c = cos(angle), s = sin(angle), t = 1 - c, x = axis.x, y = axis.y, z = axis.z
        let tx = t * x, ty = t * y
        return set(tx * x + c, tx * y - s * z, tx * z + s * y, 0,
                   tx * y + s * z, ty * y + c, ty * z - s * x, 0,
                   tx * z - s * y, ty * z + s * x, t * z * z + c, 0,
                   0, 0, 0, 1)
    }
    @discardableResult func makeScale(_ x: Double, _ y: Double, _ z: Double) -> Matrix4 { return set(x, 0, 0, 0, 0, y, 0, 0, 0, 0, z, 0, 0, 0, 0, 1) }
    @discardableResult func makeShear(_ xy: Double, _ xz: Double, _ yx: Double, _ yz: Double, _ zx: Double, _ zy: Double) -> Matrix4 {
        return set(1, yx, zx, 0, xy, 1, zy, 0, xz, yz, 1, 0, 0, 0, 0, 1)
    }
    @discardableResult func compose(_ position: Vector3, _ q: Quaternion, _ scale: Vector3) -> Matrix4 {
        let x = q.x, y = q.y, z = q.z, w = q.w
        let x2 = x + x, y2 = y + y, z2 = z + z
        let xx = x * x2, xy = x * y2, xz = x * z2
        let yy = y * y2, yz = y * z2, zz = z * z2
        let wx = w * x2, wy = w * y2, wz = w * z2
        let sx = scale.x, sy = scale.y, sz = scale.z
        elements[0] = (1 - (yy + zz)) * sx; elements[1] = (xy + wz) * sx; elements[2] = (xz - wy) * sx; elements[3] = 0
        elements[4] = (xy - wz) * sy; elements[5] = (1 - (xx + zz)) * sy; elements[6] = (yz + wx) * sy; elements[7] = 0
        elements[8] = (xz + wy) * sz; elements[9] = (yz - wx) * sz; elements[10] = (1 - (xx + yy)) * sz; elements[11] = 0
        elements[12] = position.x; elements[13] = position.y; elements[14] = position.z; elements[15] = 1
        return self
    }
    func decompose(_ position: Vector3, _ quaternion: Quaternion, _ scale: Vector3) {
        let te = elements
        var sx = Vector3(te[0], te[1], te[2]).length()
        let sy = Vector3(te[4], te[5], te[6]).length()
        let sz = Vector3(te[8], te[9], te[10]).length()
        if determinant() < 0 { sx = -sx }
        position.x = te[12]; position.y = te[13]; position.z = te[14]
        let isx = 1 / sx, isy = 1 / sy, isz = 1 / sz
        var m = elements
        m[0] *= isx; m[1] *= isx; m[2] *= isx
        m[4] *= isy; m[5] *= isy; m[6] *= isy
        m[8] *= isz; m[9] *= isz; m[10] *= isz
        let tmp = Matrix4(); tmp.elements = m
        quaternion.setFromRotationMatrix(tmp)
        scale.x = sx; scale.y = sy; scale.z = sz
    }
    @discardableResult func makePerspective(_ left: Double, _ right: Double, _ top: Double, _ bottom: Double, _ near: Double, _ far: Double) -> Matrix4 {
        let x = 2 * near / (right - left), y = 2 * near / (top - bottom)
        let a = (right + left) / (right - left), b = (top + bottom) / (top - bottom)
        let c = -(far + near) / (far - near), d = -2 * far * near / (far - near)
        return set(x, 0, a, 0, 0, y, b, 0, 0, 0, c, d, 0, 0, -1, 0)
    }
    @discardableResult func makeOrthographic(_ left: Double, _ right: Double, _ top: Double, _ bottom: Double, _ near: Double, _ far: Double) -> Matrix4 {
        let w = 1.0 / (right - left), h = 1.0 / (top - bottom), p = 1.0 / (far - near)
        let x = (right + left) * w, y = (top + bottom) * h, z = (far + near) * p
        return set(2 * w, 0, 0, -x, 0, 2 * h, 0, -y, 0, 0, -2 * p, -z, 0, 0, 0, 1)
    }
    func equals(_ m: Matrix4) -> Bool { return elements == m.elements }
    @discardableResult func fromArray(_ a: [Double], _ o: Int = 0) -> Matrix4 { for i in 0..<16 { elements[i] = a[i + o] }; return self }
    @discardableResult func fromArray(_ a: [Float], _ o: Int = 0) -> Matrix4 { for i in 0..<16 { elements[i] = Double(a[i + o]) }; return self }
    func toArray() -> [Double] { return elements }
    func toFloatArray() -> [Float] { return elements.map { Float($0) } }
}
