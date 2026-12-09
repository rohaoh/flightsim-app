// three.js Curve / Path / Shape / CatmullRomCurve3 대응
import Foundation

class Curve2 {
    var arcLengthDivisions = 200
    var cacheArcLengths: [Double]?
    var closed = false
    func getPoint(_ t: Double) -> Vector2 { return Vector2() }
    func getPointAt(_ u: Double) -> Vector2 { return getPoint(getUtoTmapping(u)) }
    func getPoints(_ divisions: Int = 5) -> [Vector2] {
        var pts: [Vector2] = []
        for d in 0...divisions { pts.append(getPoint(Double(d) / Double(divisions))) }
        return pts
    }
    func getLengths(_ divisions: Int? = nil) -> [Double] {
        let div = divisions ?? arcLengthDivisions
        if let c = cacheArcLengths, c.count == div + 1 { return c }
        var cache: [Double] = [0]
        var last = getPoint(0), sum = 0.0
        if div >= 1 { for p in 1...div { let cur = getPoint(Double(p) / Double(div)); sum += cur.distanceTo(last); cache.append(sum); last = cur } }
        cacheArcLengths = cache
        return cache
    }
    func getLength() -> Double { let l = getLengths(); return l[l.count - 1] }
    func updateArcLengths() { cacheArcLengths = nil; _ = getLengths() }
    func getUtoTmapping(_ u: Double, _ distance: Double? = nil) -> Double {
        let arc = getLengths()
        let il = arc.count
        let target = distance ?? u * arc[il - 1]
        var low = 0, high = il - 1
        while low <= high {
            let i = Int(floor(Double(low) + Double(high - low) / 2))
            let c = arc[i] - target
            if c < 0 { low = i + 1 } else if c > 0 { high = i - 1 } else { high = i; break }
        }
        let i = high
        if arc[i] == target { return Double(i) / Double(il - 1) }
        let lb = arc[i], la = arc[i + 1], sl = la - lb
        let sf = (target - lb) / sl
        return (Double(i) + sf) / Double(il - 1)
    }
    func getSpacedPoints(_ divisions: Int = 5) -> [Vector2] {
        var pts: [Vector2] = []
        for d in 0...divisions { pts.append(getPointAt(Double(d) / Double(divisions))) }
        return pts
    }
    func getTangent(_ t: Double) -> Vector2 {
        let delta = 0.0001
        var t1 = t - delta, t2 = t + delta
        if t1 < 0 { t1 = 0 }; if t2 > 1 { t2 = 1 }
        let pt1 = getPoint(t1), pt2 = getPoint(t2)
        return pt2.clone().sub(pt1).normalize()
    }
}
final class LineCurve: Curve2 {
    var v1: Vector2, v2: Vector2
    init(_ a: Vector2, _ b: Vector2) { v1 = a; v2 = b }
    override func getPoint(_ t: Double) -> Vector2 {
        if t == 1 { return v2.clone() }
        return v2.clone().sub(v1).multiplyScalar(t).add(v1)
    }
    override func getPointAt(_ u: Double) -> Vector2 { return getPoint(u) }
    override func getUtoTmapping(_ u: Double, _ distance: Double? = nil) -> Double { return u }
}
final class QuadraticBezierCurve: Curve2 {
    var v0: Vector2, v1: Vector2, v2: Vector2
    init(_ a: Vector2, _ b: Vector2, _ c: Vector2) { v0 = a; v1 = b; v2 = c }
    override func getPoint(_ t: Double) -> Vector2 {
        func qb(_ t: Double, _ p0: Double, _ p1: Double, _ p2: Double) -> Double {
            let k = 1 - t; return k * k * p0 + 2 * (1 - t) * t * p1 + t * t * p2
        }
        return Vector2(qb(t, v0.x, v1.x, v2.x), qb(t, v0.y, v1.y, v2.y))
    }
}
final class CubicBezierCurve: Curve2 {
    var v0: Vector2, v1: Vector2, v2: Vector2, v3: Vector2
    init(_ a: Vector2, _ b: Vector2, _ c: Vector2, _ d: Vector2) { v0 = a; v1 = b; v2 = c; v3 = d }
    override func getPoint(_ t: Double) -> Vector2 {
        func cb(_ t: Double, _ p0: Double, _ p1: Double, _ p2: Double, _ p3: Double) -> Double {
            let k = 1 - t; return k * k * k * p0 + 3 * k * k * t * p1 + 3 * k * t * t * p2 + t * t * t * p3
        }
        return Vector2(cb(t, v0.x, v1.x, v2.x, v3.x), cb(t, v0.y, v1.y, v2.y, v3.y))
    }
}
final class SplineCurve: Curve2 {
    var points: [Vector2]
    init(_ p: [Vector2]) { points = p }
    override func getPoint(_ t: Double) -> Vector2 {
        let p = Double(points.count - 1) * t
        let intPoint = Int(floor(p)), weight = p - Double(intPoint)
        let p0 = points[intPoint == 0 ? intPoint : intPoint - 1], p1 = points[intPoint]
        let p2 = points[intPoint > points.count - 2 ? points.count - 1 : intPoint + 1]
        let p3 = points[intPoint > points.count - 3 ? points.count - 1 : intPoint + 2]
        func cr(_ t: Double, _ p0: Double, _ p1: Double, _ p2: Double, _ p3: Double) -> Double {
            let v0 = (p2 - p0) * 0.5, v1 = (p3 - p1) * 0.5, t2 = t * t, t3 = t * t2
            return (2 * p1 - 2 * p2 + v0 + v1) * t3 + (-3 * p1 + 3 * p2 - 2 * v0 - v1) * t2 + v0 * t + p1
        }
        return Vector2(cr(weight, p0.x, p1.x, p2.x, p3.x), cr(weight, p0.y, p1.y, p2.y, p3.y))
    }
}
final class EllipseCurve: Curve2 {
    var aX: Double, aY: Double, xRadius: Double, yRadius: Double, aStartAngle: Double, aEndAngle: Double, aClockwise: Bool, aRotation: Double
    init(_ aX: Double = 0, _ aY: Double = 0, _ xR: Double = 1, _ yR: Double = 1, _ s: Double = 0, _ e: Double = Double.pi * 2, _ cw: Bool = false, _ rot: Double = 0) {
        self.aX = aX; self.aY = aY; xRadius = xR; yRadius = yR; aStartAngle = s; aEndAngle = e; aClockwise = cw; aRotation = rot
    }
    override func getPoint(_ t: Double) -> Vector2 {
        let twoPi = Double.pi * 2
        var deltaAngle = aEndAngle - aStartAngle
        let samePoints = abs(deltaAngle) < Double.ulpOfOne
        while deltaAngle < 0 { deltaAngle += twoPi }
        while deltaAngle > twoPi { deltaAngle -= twoPi }
        if deltaAngle < Double.ulpOfOne { deltaAngle = samePoints ? 0 : twoPi }
        if aClockwise && !samePoints { if deltaAngle == twoPi { deltaAngle = -twoPi } else { deltaAngle = deltaAngle - twoPi } }
        let angle = aStartAngle + t * deltaAngle
        var x = aX + xRadius * cos(angle), y = aY + yRadius * sin(angle)
        if aRotation != 0 {
            let c = cos(aRotation), s = sin(aRotation)
            let tx = x - aX, ty = y - aY
            x = tx * c - ty * s + aX; y = tx * s + ty * c + aY
        }
        return Vector2(x, y)
    }
}

class CurvePath: Curve2 {
    var curves: [Curve2] = []
    var autoClose = false
    func add(_ c: Curve2) { curves.append(c) }
    func closePath() {
        guard let s = curves.first.map({ $0.getPoint(0) }), let e = curves.last.map({ $0.getPoint(1) }) else { return }
        if !s.equals(e) { curves.append(LineCurve(e, s)) }
    }
    override func getPoint(_ t: Double) -> Vector2 {
        let d = t * getLength()
        let cl = getCurveLengths()
        var i = 0
        while i < cl.count {
            if cl[i] >= d {
                let diff = cl[i] - d, curve = curves[i]
                let segLen = curve.getLength()
                let u = segLen == 0 ? 0 : 1 - diff / segLen
                return curve.getPointAt(u)
            }
            i += 1
        }
        return Vector2()
    }
    override func getLength() -> Double { let l = getCurveLengths(); return l.isEmpty ? 0 : l[l.count - 1] }
    func getCurveLengths() -> [Double] {
        var lens: [Double] = [], sums = 0.0
        for c in curves { sums += c.getLength(); lens.append(sums) }
        return lens
    }
    override func getPoints(_ divisions: Int = 12) -> [Vector2] {
        var points: [Vector2] = []
        var last: Vector2?
        for curve in curves {
            var resolution = divisions
            if curve is EllipseCurve { resolution = divisions * 2 }
            else if curve is LineCurve { resolution = 1 }
            else if let sp = curve as? SplineCurve { resolution = divisions * sp.points.count }
            let pts = curve.getPoints(resolution)
            for p in pts {
                if let l = last, l.equals(p) { continue }
                points.append(p); last = p
            }
        }
        if autoClose && points.count > 1, !points[points.count - 1].equals(points[0]) { points.append(points[0]) }
        return points
    }
}

class Path: CurvePath {
    var currentPoint = Vector2()
    override init() { super.init() }
    init(_ points: [Vector2]) { super.init(); _ = setFromPoints(points) }
    @discardableResult func setFromPoints(_ pts: [Vector2]) -> Path {
        _ = moveTo(pts[0].x, pts[0].y)
        for i in 1..<pts.count { _ = lineTo(pts[i].x, pts[i].y) }
        return self
    }
    @discardableResult func moveTo(_ x: Double, _ y: Double) -> Path { currentPoint.set(x, y); return self }
    @discardableResult func lineTo(_ x: Double, _ y: Double) -> Path {
        add(LineCurve(currentPoint.clone(), Vector2(x, y))); currentPoint.set(x, y); return self
    }
    @discardableResult func quadraticCurveTo(_ cx: Double, _ cy: Double, _ x: Double, _ y: Double) -> Path {
        add(QuadraticBezierCurve(currentPoint.clone(), Vector2(cx, cy), Vector2(x, y))); currentPoint.set(x, y); return self
    }
    @discardableResult func bezierCurveTo(_ c1x: Double, _ c1y: Double, _ c2x: Double, _ c2y: Double, _ x: Double, _ y: Double) -> Path {
        add(CubicBezierCurve(currentPoint.clone(), Vector2(c1x, c1y), Vector2(c2x, c2y), Vector2(x, y))); currentPoint.set(x, y); return self
    }
    @discardableResult func splineThru(_ pts: [Vector2]) -> Path {
        add(SplineCurve([currentPoint.clone()] + pts)); currentPoint.copy(pts[pts.count - 1]); return self
    }
    @discardableResult func arc(_ aX: Double, _ aY: Double, _ r: Double, _ s: Double, _ e: Double, _ cw: Bool = false) -> Path {
        return absarc(aX + currentPoint.x, aY + currentPoint.y, r, s, e, cw)
    }
    @discardableResult func absarc(_ aX: Double, _ aY: Double, _ r: Double, _ s: Double, _ e: Double, _ cw: Bool = false) -> Path {
        return absellipse(aX, aY, r, r, s, e, cw, 0)
    }
    @discardableResult func ellipse(_ aX: Double, _ aY: Double, _ xR: Double, _ yR: Double, _ s: Double, _ e: Double, _ cw: Bool = false, _ rot: Double = 0) -> Path {
        return absellipse(aX + currentPoint.x, aY + currentPoint.y, xR, yR, s, e, cw, rot)
    }
    @discardableResult func absellipse(_ aX: Double, _ aY: Double, _ xR: Double, _ yR: Double, _ s: Double, _ e: Double, _ cw: Bool = false, _ rot: Double = 0) -> Path {
        let curve = EllipseCurve(aX, aY, xR, yR, s, e, cw, rot)
        if !curves.isEmpty {
            let fp = curve.getPoint(0)
            if !fp.equals(currentPoint) { _ = lineTo(fp.x, fp.y) }
        }
        add(curve)
        currentPoint.copy(curve.getPoint(1))
        return self
    }
}

final class Shape: Path {
    var holes: [Path] = []
    override init() { super.init() }
    override init(_ points: [Vector2]) { super.init(points) }
    func extractPoints(_ divisions: Int) -> (shape: [Vector2], holes: [[Vector2]]) {
        return (getPoints(divisions), holes.map { $0.getPoints(divisions) })
    }
}

// ---- 3D 곡선 ----
class Curve3 {
    var arcLengthDivisions = 200
    var cacheArcLengths: [Double]?
    var closed = false
    func getPoint(_ t: Double) -> Vector3 { return Vector3() }
    func getPointAt(_ u: Double) -> Vector3 { return getPoint(getUtoTmapping(u)) }
    func getPoints(_ divisions: Int = 5) -> [Vector3] {
        var pts: [Vector3] = []
        for d in 0...divisions { pts.append(getPoint(Double(d) / Double(divisions))) }
        return pts
    }
    func getLengths(_ divisions: Int? = nil) -> [Double] {
        let div = divisions ?? arcLengthDivisions
        if let c = cacheArcLengths, c.count == div + 1 { return c }
        var cache: [Double] = [0]
        var last = getPoint(0), sum = 0.0
        if div >= 1 { for p in 1...div { let cur = getPoint(Double(p) / Double(div)); sum += cur.distanceTo(last); cache.append(sum); last = cur } }
        cacheArcLengths = cache
        return cache
    }
    func getLength() -> Double { let l = getLengths(); return l[l.count - 1] }
    func getUtoTmapping(_ u: Double, _ distance: Double? = nil) -> Double {
        let arc = getLengths()
        let il = arc.count
        let target = distance ?? u * arc[il - 1]
        var low = 0, high = il - 1
        while low <= high {
            let i = Int(floor(Double(low) + Double(high - low) / 2))
            let c = arc[i] - target
            if c < 0 { low = i + 1 } else if c > 0 { high = i - 1 } else { high = i; break }
        }
        let i = high
        if arc[i] == target { return Double(i) / Double(il - 1) }
        let lb = arc[i], la = arc[i + 1], sl = la - lb
        let sf = (target - lb) / sl
        return (Double(i) + sf) / Double(il - 1)
    }
    func getSpacedPoints(_ divisions: Int = 5) -> [Vector3] {
        var pts: [Vector3] = []
        for d in 0...divisions { pts.append(getPointAt(Double(d) / Double(divisions))) }
        return pts
    }
    func getTangent(_ t: Double) -> Vector3 {
        let delta = 0.0001
        var t1 = t - delta, t2 = t + delta
        if t1 < 0 { t1 = 0 }; if t2 > 1 { t2 = 1 }
        return getPoint(t2).clone().sub(getPoint(t1)).normalize()
    }
    func getTangentAt(_ u: Double) -> Vector3 { return getTangent(getUtoTmapping(u)) }
    func computeFrenetFrames(_ segments: Int, _ closed: Bool) -> (tangents: [Vector3], normals: [Vector3], binormals: [Vector3]) {
        let normal = Vector3()
        var tangents: [Vector3] = [], normals: [Vector3] = [], binormals: [Vector3] = []
        let vec = Vector3(), mat = Matrix4()
        for i in 0...segments { tangents.append(getTangentAt(Double(i) / Double(segments)).clone().normalize()) }
        normals = (0...segments).map { _ in Vector3() }; binormals = normals.map { _ in Vector3() }
        var mn = Double.greatestFiniteMagnitude
        let tx = abs(tangents[0].x), ty = abs(tangents[0].y), tz = abs(tangents[0].z)
        if tx <= mn { mn = tx; normal.set(1, 0, 0) }
        if ty <= mn { mn = ty; normal.set(0, 1, 0) }
        if tz <= mn { normal.set(0, 0, 1) }
        vec.crossVectors(tangents[0], normal).normalize()
        normals[0].crossVectors(tangents[0], vec)
        binormals[0].crossVectors(tangents[0], normals[0])
        if segments >= 1 {
            for i in 1...segments {
                normals[i] = normals[i - 1].clone()
                binormals[i] = binormals[i - 1].clone()
                vec.crossVectors(tangents[i - 1], tangents[i])
                if vec.length() > Double.ulpOfOne {
                    vec.normalize()
                    let theta = acos(MathUtils.clamp(tangents[i - 1].dot(tangents[i]), -1, 1))
                    normals[i].applyMatrix4(mat.makeRotationAxis(vec, theta))
                }
                binormals[i].crossVectors(tangents[i], normals[i])
            }
        }
        if closed {
            var theta = acos(MathUtils.clamp(normals[0].dot(normals[segments]), -1, 1))
            theta /= Double(segments)
            if tangents[0].dot(vec.crossVectors(normals[0], normals[segments])) > 0 { theta = -theta }
            if segments >= 1 {
                for i in 1...segments {
                    normals[i].applyMatrix4(mat.makeRotationAxis(tangents[i], theta * Double(i)))
                    binormals[i].crossVectors(tangents[i], normals[i])
                }
            }
        }
        return (tangents, normals, binormals)
    }
}
final class LineCurve3: Curve3 {
    var v1: Vector3, v2: Vector3
    init(_ a: Vector3, _ b: Vector3) { v1 = a; v2 = b }
    override func getPoint(_ t: Double) -> Vector3 {
        if t == 1 { return v2.clone() }
        return v2.clone().sub(v1).multiplyScalar(t).add(v1)
    }
    override func getPointAt(_ u: Double) -> Vector3 { return getPoint(u) }
}
final class QuadraticBezierCurve3: Curve3 {
    var v0: Vector3, v1: Vector3, v2: Vector3
    init(_ a: Vector3, _ b: Vector3, _ c: Vector3) { v0 = a; v1 = b; v2 = c }
    override func getPoint(_ t: Double) -> Vector3 {
        func qb(_ t: Double, _ p0: Double, _ p1: Double, _ p2: Double) -> Double { let k = 1 - t; return k * k * p0 + 2 * (1 - t) * t * p1 + t * t * p2 }
        return Vector3(qb(t, v0.x, v1.x, v2.x), qb(t, v0.y, v1.y, v2.y), qb(t, v0.z, v1.z, v2.z))
    }
}
final class CubicBezierCurve3: Curve3 {
    var v0: Vector3, v1: Vector3, v2: Vector3, v3: Vector3
    init(_ a: Vector3, _ b: Vector3, _ c: Vector3, _ d: Vector3) { v0 = a; v1 = b; v2 = c; v3 = d }
    override func getPoint(_ t: Double) -> Vector3 {
        func cb(_ t: Double, _ p0: Double, _ p1: Double, _ p2: Double, _ p3: Double) -> Double { let k = 1 - t; return k * k * k * p0 + 3 * k * k * t * p1 + 3 * k * t * t * p2 + t * t * t * p3 }
        return Vector3(cb(t, v0.x, v1.x, v2.x, v3.x), cb(t, v0.y, v1.y, v2.y, v3.y), cb(t, v0.z, v1.z, v2.z, v3.z))
    }
}

private final class CubicPoly {
    var c0 = 0.0, c1 = 0.0, c2 = 0.0, c3 = 0.0
    func initCatmullRom(_ x0: Double, _ x1: Double, _ x2: Double, _ x3: Double, _ tension: Double) {
        c0 = x1; c1 = tension * (x2 - x0)
        c2 = -3 * x1 + 3 * x2 - 2 * c1 - tension * (x3 - x1)
        c3 = 2 * x1 - 2 * x2 + c1 + tension * (x3 - x1)
    }
    func initNonuniformCatmullRom(_ x0: Double, _ x1: Double, _ x2: Double, _ x3: Double, _ dt0: Double, _ dt1: Double, _ dt2: Double) {
        var t1 = (x1 - x0) / dt0 - (x2 - x0) / (dt0 + dt1) + (x2 - x1) / dt1
        var t2 = (x2 - x1) / dt1 - (x3 - x1) / (dt1 + dt2) + (x3 - x2) / dt2
        t1 *= dt1; t2 *= dt1
        c0 = x1; c1 = t1; c2 = -3 * x1 + 3 * x2 - 2 * t1 - t2; c3 = 2 * x1 - 2 * x2 + t1 + t2
    }
    func calc(_ t: Double) -> Double { let t2 = t * t, t3 = t2 * t; return c0 + c1 * t + c2 * t2 + c3 * t3 }
}

final class CatmullRomCurve3: Curve3 {
    var points: [Vector3]
    var curveType: String
    var tension: Double
    init(_ points: [Vector3] = [], _ closed: Bool = false, _ curveType: String = "centripetal", _ tension: Double = 0.5) {
        self.points = points; self.curveType = curveType; self.tension = tension
        super.init(); self.closed = closed
    }
    override func getPoint(_ t: Double) -> Vector3 {
        let l = points.count
        let p = Double(l - (closed ? 0 : 1)) * t
        var intPoint = Int(floor(p))
        var weight = p - Double(intPoint)
        if closed { intPoint += intPoint > 0 ? 0 : (Int(floor(abs(Double(intPoint)) / Double(l))) + 1) * l }
        else if weight == 0 && intPoint == l - 1 { intPoint = l - 2; weight = 1 }
        var p0: Vector3, p3: Vector3
        if closed || intPoint > 0 { p0 = points[(intPoint - 1) % l] }
        else { p0 = points[0].clone().sub(points[1]).add(points[0]) }
        let p1 = points[intPoint % l], p2 = points[(intPoint + 1) % l]
        if closed || intPoint + 2 < l { p3 = points[(intPoint + 2) % l] }
        else { p3 = points[l - 1].clone().sub(points[l - 2]).add(points[l - 1]) }
        let px = CubicPoly(), py = CubicPoly(), pz = CubicPoly()
        if curveType == "centripetal" || curveType == "chordal" {
            let pw: Double = curveType == "chordal" ? 0.5 : 0.25
            var dt0 = pow(p0.distanceToSquared(p1), pw), dt1 = pow(p1.distanceToSquared(p2), pw), dt2 = pow(p2.distanceToSquared(p3), pw)
            if dt1 < 1e-4 { dt1 = 1.0 }
            if dt0 < 1e-4 { dt0 = dt1 }
            if dt2 < 1e-4 { dt2 = dt1 }
            px.initNonuniformCatmullRom(p0.x, p1.x, p2.x, p3.x, dt0, dt1, dt2)
            py.initNonuniformCatmullRom(p0.y, p1.y, p2.y, p3.y, dt0, dt1, dt2)
            pz.initNonuniformCatmullRom(p0.z, p1.z, p2.z, p3.z, dt0, dt1, dt2)
        } else {
            px.initCatmullRom(p0.x, p1.x, p2.x, p3.x, tension)
            py.initCatmullRom(p0.y, p1.y, p2.y, p3.y, tension)
            pz.initCatmullRom(p0.z, p1.z, p2.z, p3.z, tension)
        }
        return Vector3(px.calc(weight), py.calc(weight), pz.calc(weight))
    }
}
