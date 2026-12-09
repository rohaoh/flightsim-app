// three.js ExtrudeGeometry / ShapeGeometry / TubeGeometry 대응 (베벨 포함, 정점 순서 동일)
import Foundation

struct ExtrudeOptions {
    var curveSegments = 12
    var steps = 1
    var depth = 1.0
    var bevelEnabled = true
    var bevelThickness = 0.2
    var bevelSize = 0.1
    var bevelOffset = 0.0
    var bevelSegments = 3
    var extrudePath: Curve3?
    init(curveSegments: Int = 12, steps: Int = 1, depth: Double = 1, bevelEnabled: Bool = true, bevelThickness: Double = 0.2, bevelSize: Double? = nil, bevelOffset: Double = 0, bevelSegments: Int = 3) {
        self.curveSegments = curveSegments; self.steps = steps; self.depth = depth; self.bevelEnabled = bevelEnabled
        self.bevelThickness = bevelThickness; self.bevelSize = bevelSize ?? (bevelThickness - 0.1); self.bevelOffset = bevelOffset; self.bevelSegments = bevelSegments
    }
}

private func removeDupEndPts(_ pts: inout [Vector2]) {
    if pts.count > 1, pts[pts.count - 1].equals(pts[0]) { pts.removeLast() }
}

private final class ExtrudeBuilder {
    var verticesArray: [Float] = []
    var uvArray: [Float] = []
    var groups: [(Int, Int, Int)] = []
    let options: ExtrudeOptions
    init(_ o: ExtrudeOptions) { options = o }

    func addShape(_ shape: Shape) {
        var placeholder: [Float] = []
        let curveSegments = options.curveSegments, steps = options.steps, depth = options.depth
        let bevelEnabled = options.bevelEnabled
        var bevelThickness = options.bevelThickness, bevelSize = options.bevelSize, bevelOffset = options.bevelOffset
        var bevelSegments = options.bevelSegments
        if !bevelEnabled { bevelSegments = 0; bevelThickness = 0; bevelSize = 0; bevelOffset = 0 }
        let sp = shape.extractPoints(curveSegments)
        var vertices = sp.shape
        var holes = sp.holes
        removeDupEndPts(&vertices)
        for i in 0..<holes.count { removeDupEndPts(&holes[i]) }
        let reverse = !ShapeUtils.isClockWise(vertices)
        if reverse {
            vertices.reverse()
            for h in 0..<holes.count { if ShapeUtils.isClockWise(holes[h]) { holes[h].reverse() } }
        }
        let faces = ShapeUtils.triangulateShape(vertices, holes)
        let contour = vertices
        for h in holes { vertices.append(contentsOf: h) }
        func scalePt2(_ pt: Vector2, _ vec: Vector2, _ size: Double) -> Vector2 { return vec.clone().multiplyScalar(size).add(pt) }
        let vlen = vertices.count, flen = faces.count
        func getBevelVec(_ inPt: Vector2, _ inPrev: Vector2, _ inNext: Vector2) -> Vector2 {
            var vTransX: Double, vTransY: Double, shrinkBy: Double
            let vPrevX = inPt.x - inPrev.x, vPrevY = inPt.y - inPrev.y
            let vNextX = inNext.x - inPt.x, vNextY = inNext.y - inPt.y
            let vPrevLensq = vPrevX * vPrevX + vPrevY * vPrevY
            let collinear0 = vPrevX * vNextY - vPrevY * vNextX
            if abs(collinear0) > Double.ulpOfOne {
                let vPrevLen = vPrevLensq.squareRoot()
                let vNextLen = (vNextX * vNextX + vNextY * vNextY).squareRoot()
                let ptPrevShiftX = inPrev.x - vPrevY / vPrevLen, ptPrevShiftY = inPrev.y + vPrevX / vPrevLen
                let ptNextShiftX = inNext.x - vNextY / vNextLen, ptNextShiftY = inNext.y + vNextX / vNextLen
                let sf = ((ptNextShiftX - ptPrevShiftX) * vNextY - (ptNextShiftY - ptPrevShiftY) * vNextX) / (vPrevX * vNextY - vPrevY * vNextX)
                vTransX = ptPrevShiftX + vPrevX * sf - inPt.x
                vTransY = ptPrevShiftY + vPrevY * sf - inPt.y
                let vTransLensq = vTransX * vTransX + vTransY * vTransY
                if vTransLensq <= 2 { return Vector2(vTransX, vTransY) }
                shrinkBy = (vTransLensq / 2).squareRoot()
            } else {
                var directionEq = false
                if vPrevX > Double.ulpOfOne { if vNextX > Double.ulpOfOne { directionEq = true } }
                else {
                    if vPrevX < -Double.ulpOfOne { if vNextX < -Double.ulpOfOne { directionEq = true } }
                    else if jsSign(vPrevY) == jsSign(vNextY) { directionEq = true }
                }
                if directionEq { vTransX = -vPrevY; vTransY = vPrevX; shrinkBy = vPrevLensq.squareRoot() }
                else { vTransX = vPrevX; vTransY = vPrevY; shrinkBy = (vPrevLensq / 2).squareRoot() }
            }
            return Vector2(vTransX / shrinkBy, vTransY / shrinkBy)
        }
        var contourMovements: [Vector2] = []
        do {
            let il = contour.count
            var i = 0, j = il - 1, k = i + 1
            while i < il {
                if j == il { j = 0 }
                if k == il { k = 0 }
                contourMovements.append(getBevelVec(contour[i], contour[j], contour[k]))
                i += 1; j += 1; k += 1
            }
        }
        var holesMovements: [[Vector2]] = []
        var verticesMovements = contourMovements
        for ahole in holes {
            var one: [Vector2] = []
            let il = ahole.count
            var i = 0, j = il - 1, k = i + 1
            while i < il {
                if j == il { j = 0 }
                if k == il { k = 0 }
                one.append(getBevelVec(ahole[i], ahole[j], ahole[k]))
                i += 1; j += 1; k += 1
            }
            holesMovements.append(one)
            verticesMovements.append(contentsOf: one)
        }
        func v(_ x: Double, _ y: Double, _ z: Double) { placeholder.append(Float(x)); placeholder.append(Float(y)); placeholder.append(Float(z)) }
        for b in 0..<bevelSegments {
            let t = Double(b) / Double(bevelSegments)
            let z = bevelThickness * cos(t * Double.pi / 2)
            let bs = bevelSize * sin(t * Double.pi / 2) + bevelOffset
            for i in 0..<contour.count { let vert = scalePt2(contour[i], contourMovements[i], bs); v(vert.x, vert.y, -z) }
            for (h, ahole) in holes.enumerated() {
                let one = holesMovements[h]
                for i in 0..<ahole.count { let vert = scalePt2(ahole[i], one[i], bs); v(vert.x, vert.y, -z) }
            }
        }
        let bs = bevelSize + bevelOffset
        for i in 0..<vlen {
            let vert = bevelEnabled ? scalePt2(vertices[i], verticesMovements[i], bs) : vertices[i]
            v(vert.x, vert.y, 0)
        }
        if steps >= 1 {
            for s in 1...steps {
                for i in 0..<vlen {
                    let vert = bevelEnabled ? scalePt2(vertices[i], verticesMovements[i], bs) : vertices[i]
                    v(vert.x, vert.y, depth / Double(steps) * Double(s))
                }
            }
        }
        var b = bevelSegments - 1
        while b >= 0 {
            let t = Double(b) / Double(bevelSegments)
            let z = bevelThickness * cos(t * Double.pi / 2)
            let bs2 = bevelSize * sin(t * Double.pi / 2) + bevelOffset
            for i in 0..<contour.count { let vert = scalePt2(contour[i], contourMovements[i], bs2); v(vert.x, vert.y, depth + z) }
            for (h, ahole) in holes.enumerated() {
                let one = holesMovements[h]
                for i in 0..<ahole.count { let vert = scalePt2(ahole[i], one[i], bs2); v(vert.x, vert.y, depth + z) }
            }
            b -= 1
        }
        func addVertex(_ index: Int) {
            verticesArray.append(placeholder[index * 3]); verticesArray.append(placeholder[index * 3 + 1]); verticesArray.append(placeholder[index * 3 + 2])
        }
        func f3(_ a: Int, _ b: Int, _ c: Int) {
            addVertex(a); addVertex(b); addVertex(c)
            let n = verticesArray.count / 3
            let uvs = WorldUVGenerator.generateTopUV(verticesArray, n - 3, n - 2, n - 1)
            for u in uvs { uvArray.append(Float(u.x)); uvArray.append(Float(u.y)) }
        }
        func f4(_ a: Int, _ b: Int, _ c: Int, _ d: Int) {
            addVertex(a); addVertex(b); addVertex(d)
            addVertex(b); addVertex(c); addVertex(d)
            let n = verticesArray.count / 3
            let uvs = WorldUVGenerator.generateSideWallUV(verticesArray, n - 6, n - 3, n - 2, n - 1)
            for u in [uvs[0], uvs[1], uvs[3], uvs[1], uvs[2], uvs[3]] { uvArray.append(Float(u.x)); uvArray.append(Float(u.y)) }
        }
        // 뚜껑
        do {
            let start = verticesArray.count / 3
            if bevelEnabled {
                var layer = 0
                var offset = vlen * layer
                for i in 0..<flen { let face = faces[i]; f3(face[2] + offset, face[1] + offset, face[0] + offset) }
                layer = steps + bevelSegments * 2
                offset = vlen * layer
                for i in 0..<flen { let face = faces[i]; f3(face[0] + offset, face[1] + offset, face[2] + offset) }
            } else {
                for i in 0..<flen { let face = faces[i]; f3(face[2], face[1], face[0]) }
                for i in 0..<flen { let face = faces[i]; f3(face[0] + vlen * steps, face[1] + vlen * steps, face[2] + vlen * steps) }
            }
            groups.append((start, verticesArray.count / 3 - start, 0))
        }
        // 옆면
        func sidewalls(_ contour: [Vector2], _ layeroffset: Int) {
            var i = contour.count
            i -= 1
            while i >= 0 {
                let j = i
                var k = i - 1
                if k < 0 { k = contour.count - 1 }
                let sl = steps + bevelSegments * 2
                for s in 0..<sl {
                    let slen1 = vlen * s, slen2 = vlen * (s + 1)
                    let a = layeroffset + j + slen1, b = layeroffset + k + slen1, c = layeroffset + k + slen2, d = layeroffset + j + slen2
                    f4(a, b, c, d)
                }
                i -= 1
            }
        }
        do {
            let start = verticesArray.count / 3
            var layeroffset = 0
            sidewalls(contour, layeroffset)
            layeroffset += contour.count
            for ahole in holes { sidewalls(ahole, layeroffset); layeroffset += ahole.count }
            groups.append((start, verticesArray.count / 3 - start, 1))
        }
    }
}

enum WorldUVGenerator {
    static func generateTopUV(_ v: [Float], _ a: Int, _ b: Int, _ c: Int) -> [Vector2] {
        return [Vector2(Double(v[a * 3]), Double(v[a * 3 + 1])), Vector2(Double(v[b * 3]), Double(v[b * 3 + 1])), Vector2(Double(v[c * 3]), Double(v[c * 3 + 1]))]
    }
    static func generateSideWallUV(_ v: [Float], _ a: Int, _ b: Int, _ c: Int, _ d: Int) -> [Vector2] {
        let ax = Double(v[a * 3]), ay = Double(v[a * 3 + 1]), az = Double(v[a * 3 + 2])
        let bx = Double(v[b * 3]), by = Double(v[b * 3 + 1]), bz = Double(v[b * 3 + 2])
        let cx = Double(v[c * 3]), cy = Double(v[c * 3 + 1]), cz = Double(v[c * 3 + 2])
        let dx = Double(v[d * 3]), dy = Double(v[d * 3 + 1]), dz = Double(v[d * 3 + 2])
        if abs(ay - by) < abs(ax - bx) {
            return [Vector2(ax, 1 - az), Vector2(bx, 1 - bz), Vector2(cx, 1 - cz), Vector2(dx, 1 - dz)]
        }
        return [Vector2(ay, 1 - az), Vector2(by, 1 - bz), Vector2(cy, 1 - cz), Vector2(dy, 1 - dz)]
    }
}

final class ExtrudeGeometry: BufferGeometry {
    override var type: String { return "ExtrudeGeometry" }
    convenience init(_ shape: Shape, _ options: ExtrudeOptions = ExtrudeOptions()) { self.init([shape], options) }
    init(_ shapes: [Shape], _ options: ExtrudeOptions = ExtrudeOptions()) {
        super.init()
        let b = ExtrudeBuilder(options)
        for s in shapes { b.addShape(s) }
        for g in b.groups { addGroup(g.0, g.1, g.2) }
        setAttribute("position", BufferAttribute(b.verticesArray, 3))
        setAttribute("uv", BufferAttribute(b.uvArray, 2))
        computeVertexNormals()
    }
}

final class ShapeGeometry: BufferGeometry {
    override var type: String { return "ShapeGeometry" }
    convenience init(_ shape: Shape, _ curveSegments: Int = 12) { self.init([shape], curveSegments) }
    init(_ shapes: [Shape], _ curveSegments: Int = 12) {
        super.init()
        var indices: [UInt32] = [], vertices: [Float] = [], normals: [Float] = [], uvs: [Float] = []
        var groupStart = 0
        for (groupIndex, shape) in shapes.enumerated() {
            let sp = shape.extractPoints(curveSegments)
            var shapeVertices = sp.shape
            var shapeHoles = sp.holes
            removeDupEndPts(&shapeVertices)
            for i in 0..<shapeHoles.count { removeDupEndPts(&shapeHoles[i]) }
            if !ShapeUtils.isClockWise(shapeVertices) { shapeVertices.reverse() }
            for i in 0..<shapeHoles.count { if ShapeUtils.isClockWise(shapeHoles[i]) { shapeHoles[i].reverse() } }
            let faces = ShapeUtils.triangulateShape(shapeVertices, shapeHoles)
            for h in shapeHoles { shapeVertices.append(contentsOf: h) }
            let indexOffset = vertices.count / 3
            for vert in shapeVertices {
                vertices.append(Float(vert.x)); vertices.append(Float(vert.y)); vertices.append(0)
                normals.append(0); normals.append(0); normals.append(1)
                uvs.append(Float(vert.x)); uvs.append(Float(vert.y))
            }
            for f in faces { indices.append(UInt32(f[0] + indexOffset)); indices.append(UInt32(f[1] + indexOffset)); indices.append(UInt32(f[2] + indexOffset)) }
            let groupCount = faces.count * 3
            addGroup(groupStart, groupCount, groupIndex)
            groupStart += groupCount
        }
        setIndex(indices)
        setAttribute("position", BufferAttribute(vertices, 3)); setAttribute("normal", BufferAttribute(normals, 3)); setAttribute("uv", BufferAttribute(uvs, 2))
    }
}

final class TubeGeometry: BufferGeometry {
    override var type: String { return "TubeGeometry" }
    init(_ path: Curve3, _ tubularSegments: Int = 64, _ radius: Double = 1, _ radialSegments: Int = 8, _ closed: Bool = false) {
        super.init()
        let frames = path.computeFrenetFrames(tubularSegments, closed)
        var vertices: [Float] = [], normals: [Float] = [], uvs: [Float] = [], indices: [UInt32] = []
        let vertex = Vector3(), normal = Vector3()
        func generateSegment(_ i: Int) {
            let P = path.getPointAt(Double(i) / Double(tubularSegments))
            let N = frames.normals[i], B = frames.binormals[i]
            for j in 0...radialSegments {
                let v = Double(j) / Double(radialSegments) * Double.pi * 2
                let sin_ = sin(v), cos_ = -cos(v)
                normal.x = cos_ * N.x + sin_ * B.x; normal.y = cos_ * N.y + sin_ * B.y; normal.z = cos_ * N.z + sin_ * B.z
                normal.normalize()
                normals.append(Float(normal.x)); normals.append(Float(normal.y)); normals.append(Float(normal.z))
                vertex.x = P.x + radius * normal.x; vertex.y = P.y + radius * normal.y; vertex.z = P.z + radius * normal.z
                vertices.append(Float(vertex.x)); vertices.append(Float(vertex.y)); vertices.append(Float(vertex.z))
            }
        }
        for i in 0..<tubularSegments { generateSegment(i) }
        generateSegment(closed ? 0 : tubularSegments)
        for i in 0...tubularSegments { for j in 0...radialSegments { uvs.append(Float(Double(i) / Double(tubularSegments))); uvs.append(Float(Double(j) / Double(radialSegments))) } }
        if tubularSegments >= 1 {
            for j in 1...tubularSegments {
                for i in 1...radialSegments {
                    let a = (radialSegments + 1) * (j - 1) + (i - 1), b = (radialSegments + 1) * j + (i - 1)
                    let c = (radialSegments + 1) * j + i, d = (radialSegments + 1) * (j - 1) + i
                    indices.append(contentsOf: [UInt32(a), UInt32(b), UInt32(d), UInt32(b), UInt32(c), UInt32(d)])
                }
            }
        }
        setIndex(indices)
        setAttribute("position", BufferAttribute(vertices, 3)); setAttribute("normal", BufferAttribute(normals, 3)); setAttribute("uv", BufferAttribute(uvs, 2))
    }
}
