// three.js 기본 도형 지오메트리 (정점 순서·UV·법선까지 동일하게 생성)
import Foundation

private func fa(_ a: [Float], _ n: Int) -> BufferAttribute { return BufferAttribute(a, n) }

final class BoxGeometry: BufferGeometry {
    override var type: String { return "BoxGeometry" }
    init(_ width: Double = 1, _ height: Double = 1, _ depth: Double = 1, _ widthSegments: Int = 1, _ heightSegments: Int = 1, _ depthSegments: Int = 1) {
        super.init()
        parameters = ["width": width, "height": height, "depth": depth, "widthSegments": Double(widthSegments), "heightSegments": Double(heightSegments), "depthSegments": Double(depthSegments)]
        let ws = Int(floor(Double(widthSegments))), hs = Int(floor(Double(heightSegments))), ds = Int(floor(Double(depthSegments)))
        var indices: [UInt32] = [], vertices: [Float] = [], normals: [Float] = [], uvs: [Float] = []
        var numberOfVertices = 0, groupStart = 0
        func build(_ u: Int, _ v: Int, _ w: Int, _ udir: Double, _ vdir: Double, _ width: Double, _ height: Double, _ depth: Double, _ gridX: Int, _ gridY: Int, _ materialIndex: Int) {
            let segmentWidth = width / Double(gridX), segmentHeight = height / Double(gridY)
            let widthHalf = width / 2, heightHalf = height / 2, depthHalf = depth / 2
            let gridX1 = gridX + 1, gridY1 = gridY + 1
            var vertexCounter = 0, groupCount = 0
            for iy in 0..<gridY1 {
                let y = Double(iy) * segmentHeight - heightHalf
                for ix in 0..<gridX1 {
                    let x = Double(ix) * segmentWidth - widthHalf
                    var vec = [0.0, 0.0, 0.0]
                    vec[u] = x * udir; vec[v] = y * vdir; vec[w] = depthHalf
                    vertices.append(Float(vec[0])); vertices.append(Float(vec[1])); vertices.append(Float(vec[2]))
                    vec[u] = 0; vec[v] = 0; vec[w] = depth > 0 ? 1 : -1
                    normals.append(Float(vec[0])); normals.append(Float(vec[1])); normals.append(Float(vec[2]))
                    uvs.append(Float(Double(ix) / Double(gridX))); uvs.append(Float(1 - Double(iy) / Double(gridY)))
                    vertexCounter += 1
                }
            }
            for iy in 0..<gridY {
                for ix in 0..<gridX {
                    let a = numberOfVertices + ix + gridX1 * iy, b = numberOfVertices + ix + gridX1 * (iy + 1)
                    let c = numberOfVertices + (ix + 1) + gridX1 * (iy + 1), d = numberOfVertices + (ix + 1) + gridX1 * iy
                    indices.append(contentsOf: [UInt32(a), UInt32(b), UInt32(d), UInt32(b), UInt32(c), UInt32(d)])
                    groupCount += 6
                }
            }
            addGroup(groupStart, groupCount, materialIndex)
            groupStart += groupCount
            numberOfVertices += vertexCounter
        }
        build(2, 1, 0, -1, -1, depth, height, width, ds, hs, 0)
        build(2, 1, 0, 1, -1, depth, height, -width, ds, hs, 1)
        build(0, 2, 1, 1, 1, width, depth, height, ws, ds, 2)
        build(0, 2, 1, 1, -1, width, depth, -height, ws, ds, 3)
        build(0, 1, 2, 1, -1, width, height, depth, ws, hs, 4)
        build(0, 1, 2, -1, -1, width, height, -depth, ws, hs, 5)
        setIndex(indices)
        setAttribute("position", fa(vertices, 3)); setAttribute("normal", fa(normals, 3)); setAttribute("uv", fa(uvs, 2))
    }
    override func makeInstance() -> BufferGeometry { return BufferGeometry() }
}

final class PlaneGeometry: BufferGeometry {
    override var type: String { return "PlaneGeometry" }
    init(_ width: Double = 1, _ height: Double = 1, _ widthSegments: Int = 1, _ heightSegments: Int = 1) {
        super.init()
        parameters = ["width": width, "height": height, "widthSegments": Double(widthSegments), "heightSegments": Double(heightSegments)]
        let wh = width / 2, hh = height / 2
        let gridX = widthSegments, gridY = heightSegments
        let gridX1 = gridX + 1, gridY1 = gridY + 1
        let sw = width / Double(gridX), sh = height / Double(gridY)
        var indices: [UInt32] = [], vertices: [Float] = [], normals: [Float] = [], uvs: [Float] = []
        for iy in 0..<gridY1 {
            let y = Double(iy) * sh - hh
            for ix in 0..<gridX1 {
                let x = Double(ix) * sw - wh
                vertices.append(Float(x)); vertices.append(Float(-y)); vertices.append(0)
                normals.append(0); normals.append(0); normals.append(1)
                uvs.append(Float(Double(ix) / Double(gridX))); uvs.append(Float(1 - Double(iy) / Double(gridY)))
            }
        }
        for iy in 0..<gridY {
            for ix in 0..<gridX {
                let a = ix + gridX1 * iy, b = ix + gridX1 * (iy + 1), c = (ix + 1) + gridX1 * (iy + 1), d = (ix + 1) + gridX1 * iy
                indices.append(contentsOf: [UInt32(a), UInt32(b), UInt32(d), UInt32(b), UInt32(c), UInt32(d)])
            }
        }
        setIndex(indices)
        setAttribute("position", fa(vertices, 3)); setAttribute("normal", fa(normals, 3)); setAttribute("uv", fa(uvs, 2))
    }
}

final class CircleGeometry: BufferGeometry {
    override var type: String { return "CircleGeometry" }
    init(_ radius: Double = 1, _ segments: Int = 32, _ thetaStart: Double = 0, _ thetaLength: Double = Double.pi * 2) {
        super.init()
        parameters = ["radius": radius, "segments": Double(segments), "thetaStart": thetaStart, "thetaLength": thetaLength]
        let seg = Swift.max(3, segments)
        var indices: [UInt32] = [], vertices: [Float] = [0, 0, 0], normals: [Float] = [0, 0, 1], uvs: [Float] = [0.5, 0.5]
        var i = 0
        for s in 0...seg {
            let segment = thetaStart + Double(s) / Double(seg) * thetaLength
            let vx = radius * cos(segment), vy = radius * sin(segment)
            vertices.append(Float(vx)); vertices.append(Float(vy)); vertices.append(0)
            normals.append(0); normals.append(0); normals.append(1)
            uvs.append(Float((cos(segment) + 1) / 2)); uvs.append(Float((sin(segment) + 1) / 2))
            i += 3
        }
        for k in 1...seg { indices.append(contentsOf: [UInt32(k), UInt32(k + 1), 0]) }
        setIndex(indices)
        setAttribute("position", fa(vertices, 3)); setAttribute("normal", fa(normals, 3)); setAttribute("uv", fa(uvs, 2))
    }
}

final class RingGeometry: BufferGeometry {
    override var type: String { return "RingGeometry" }
    init(_ innerRadius: Double = 0.5, _ outerRadius: Double = 1, _ thetaSegments: Int = 32, _ phiSegments: Int = 1, _ thetaStart: Double = 0, _ thetaLength: Double = Double.pi * 2) {
        super.init()
        let ts = Swift.max(3, thetaSegments), ps = Swift.max(1, phiSegments)
        var indices: [UInt32] = [], vertices: [Float] = [], normals: [Float] = [], uvs: [Float] = []
        var radius = innerRadius
        let radiusStep = (outerRadius - innerRadius) / Double(ps)
        for _ in 0...ps {
            for i in 0...ts {
                let segment = thetaStart + Double(i) / Double(ts) * thetaLength
                let x = radius * cos(segment), y = radius * sin(segment)
                vertices.append(Float(x)); vertices.append(Float(y)); vertices.append(0)
                normals.append(0); normals.append(0); normals.append(1)
                uvs.append(Float((x / outerRadius + 1) / 2)); uvs.append(Float((y / outerRadius + 1) / 2))
            }
            radius += radiusStep
        }
        for j in 0..<ps {
            let thetaSegmentLevel = j * (ts + 1)
            for i in 0..<ts {
                let segment = i + thetaSegmentLevel
                let a = segment, b = segment + ts + 1, c = segment + ts + 2, d = segment + 1
                indices.append(contentsOf: [UInt32(a), UInt32(b), UInt32(d), UInt32(b), UInt32(c), UInt32(d)])
            }
        }
        setIndex(indices)
        setAttribute("position", fa(vertices, 3)); setAttribute("normal", fa(normals, 3)); setAttribute("uv", fa(uvs, 2))
    }
}

class CylinderGeometry: BufferGeometry {
    override var type: String { return "CylinderGeometry" }
    init(_ radiusTop: Double = 1, _ radiusBottom: Double = 1, _ height: Double = 1, _ radialSegments: Int = 8, _ heightSegments: Int = 1, _ openEnded: Bool = false, _ thetaStart: Double = 0, _ thetaLength: Double = Double.pi * 2) {
        super.init()
        parameters = ["radiusTop": radiusTop, "radiusBottom": radiusBottom, "height": height, "radialSegments": Double(radialSegments), "heightSegments": Double(heightSegments)]
        let rs = Int(floor(Double(radialSegments))), hs = Int(floor(Double(heightSegments)))
        var indices: [UInt32] = [], vertices: [Float] = [], normals: [Float] = [], uvs: [Float] = []
        var index = 0
        var indexArray: [[Int]] = []
        let halfHeight = height / 2
        var groupStart = 0
        func generateTorso() {
            let normal = Vector3()
            var groupCount = 0
            let slope = (radiusBottom - radiusTop) / height
            for y in 0...hs {
                var indexRow: [Int] = []
                let v = Double(y) / Double(hs)
                let radius = v * (radiusBottom - radiusTop) + radiusTop
                for x in 0...rs {
                    let u = Double(x) / Double(rs)
                    let theta = u * thetaLength + thetaStart
                    let sinTheta = sin(theta), cosTheta = cos(theta)
                    vertices.append(Float(radius * sinTheta)); vertices.append(Float(-v * height + halfHeight)); vertices.append(Float(radius * cosTheta))
                    normal.set(sinTheta, slope, cosTheta).normalize()
                    normals.append(Float(normal.x)); normals.append(Float(normal.y)); normals.append(Float(normal.z))
                    uvs.append(Float(u)); uvs.append(Float(1 - v))
                    indexRow.append(index); index += 1
                }
                indexArray.append(indexRow)
            }
            for x in 0..<rs {
                for y in 0..<hs {
                    let a = indexArray[y][x], b = indexArray[y + 1][x], c = indexArray[y + 1][x + 1], d = indexArray[y][x + 1]
                    if radiusTop > 0 || y != 0 { indices.append(contentsOf: [UInt32(a), UInt32(b), UInt32(d)]); groupCount += 3 }
                    if radiusBottom > 0 || y != hs - 1 { indices.append(contentsOf: [UInt32(b), UInt32(c), UInt32(d)]); groupCount += 3 }
                }
            }
            addGroup(groupStart, groupCount, 0); groupStart += groupCount
        }
        func generateCap(_ top: Bool) {
            let centerIndexStart = index
            var groupCount = 0
            let radius = top ? radiusTop : radiusBottom
            let sign: Double = top ? 1 : -1
            for _ in 1...rs {
                vertices.append(0); vertices.append(Float(halfHeight * sign)); vertices.append(0)
                normals.append(0); normals.append(Float(sign)); normals.append(0)
                uvs.append(0.5); uvs.append(0.5); index += 1
            }
            let centerIndexEnd = index
            for x in 0...rs {
                let u = Double(x) / Double(rs)
                let theta = u * thetaLength + thetaStart
                let cosTheta = cos(theta), sinTheta = sin(theta)
                vertices.append(Float(radius * sinTheta)); vertices.append(Float(halfHeight * sign)); vertices.append(Float(radius * cosTheta))
                normals.append(0); normals.append(Float(sign)); normals.append(0)
                uvs.append(Float(cosTheta * 0.5 + 0.5)); uvs.append(Float(sinTheta * 0.5 * sign + 0.5)); index += 1
            }
            for x in 0..<rs {
                let c = centerIndexStart + x, i = centerIndexEnd + x
                if top { indices.append(contentsOf: [UInt32(i), UInt32(i + 1), UInt32(c)]) }
                else { indices.append(contentsOf: [UInt32(i + 1), UInt32(i), UInt32(c)]) }
                groupCount += 3
            }
            addGroup(groupStart, groupCount, top ? 1 : 2); groupStart += groupCount
        }
        generateTorso()
        if !openEnded { if radiusTop > 0 { generateCap(true) }; if radiusBottom > 0 { generateCap(false) } }
        setIndex(indices)
        setAttribute("position", fa(vertices, 3)); setAttribute("normal", fa(normals, 3)); setAttribute("uv", fa(uvs, 2))
    }
}
final class ConeGeometry: CylinderGeometry {
    override var type: String { return "ConeGeometry" }
    init(_ radius: Double = 1, _ height: Double = 1, _ radialSegments: Int = 8, _ heightSegments: Int = 1, _ openEnded: Bool = false, _ thetaStart: Double = 0, _ thetaLength: Double = Double.pi * 2) {
        super.init(0, radius, height, radialSegments, heightSegments, openEnded, thetaStart, thetaLength)
    }
}

final class SphereGeometry: BufferGeometry {
    override var type: String { return "SphereGeometry" }
    init(_ radius: Double = 1, _ widthSegments: Int = 32, _ heightSegments: Int = 16, _ phiStart: Double = 0, _ phiLength: Double = Double.pi * 2, _ thetaStart: Double = 0, _ thetaLength: Double = Double.pi) {
        super.init()
        let ws = Swift.max(3, Int(floor(Double(widthSegments)))), hs = Swift.max(2, Int(floor(Double(heightSegments))))
        let thetaEnd = Swift.min(thetaStart + thetaLength, Double.pi)
        var index = 0
        var grid: [[Int]] = []
        var indices: [UInt32] = [], vertices: [Float] = [], normals: [Float] = [], uvs: [Float] = []
        let normal = Vector3()
        for iy in 0...hs {
            var verticesRow: [Int] = []
            let v = Double(iy) / Double(hs)
            var uOffset = 0.0
            if iy == 0 && thetaStart == 0 { uOffset = 0.5 / Double(ws) }
            else if iy == hs && thetaEnd == Double.pi { uOffset = -0.5 / Double(ws) }
            for ix in 0...ws {
                let u = Double(ix) / Double(ws)
                let vx = -radius * cos(phiStart + u * phiLength) * sin(thetaStart + v * thetaLength)
                let vy = radius * cos(thetaStart + v * thetaLength)
                let vz = radius * sin(phiStart + u * phiLength) * sin(thetaStart + v * thetaLength)
                vertices.append(Float(vx)); vertices.append(Float(vy)); vertices.append(Float(vz))
                normal.set(vx, vy, vz).normalize()
                normals.append(Float(normal.x)); normals.append(Float(normal.y)); normals.append(Float(normal.z))
                uvs.append(Float(u + uOffset)); uvs.append(Float(1 - v))
                verticesRow.append(index); index += 1
            }
            grid.append(verticesRow)
        }
        for iy in 0..<hs {
            for ix in 0..<ws {
                let a = grid[iy][ix + 1], b = grid[iy][ix], c = grid[iy + 1][ix], d = grid[iy + 1][ix + 1]
                if iy != 0 || thetaStart > 0 { indices.append(contentsOf: [UInt32(a), UInt32(b), UInt32(d)]) }
                if iy != hs - 1 || thetaEnd < Double.pi { indices.append(contentsOf: [UInt32(b), UInt32(c), UInt32(d)]) }
            }
        }
        setIndex(indices)
        setAttribute("position", fa(vertices, 3)); setAttribute("normal", fa(normals, 3)); setAttribute("uv", fa(uvs, 2))
    }
}

final class TorusGeometry: BufferGeometry {
    override var type: String { return "TorusGeometry" }
    init(_ radius: Double = 1, _ tube: Double = 0.4, _ radialSegments: Int = 12, _ tubularSegments: Int = 48, _ arc: Double = Double.pi * 2) {
        super.init()
        var indices: [UInt32] = [], vertices: [Float] = [], normals: [Float] = [], uvs: [Float] = []
        let center = Vector3(), vertex = Vector3(), normal = Vector3()
        for j in 0...radialSegments {
            for i in 0...tubularSegments {
                let u = Double(i) / Double(tubularSegments) * arc, v = Double(j) / Double(radialSegments) * Double.pi * 2
                vertex.x = (radius + tube * cos(v)) * cos(u); vertex.y = (radius + tube * cos(v)) * sin(u); vertex.z = tube * sin(v)
                vertices.append(Float(vertex.x)); vertices.append(Float(vertex.y)); vertices.append(Float(vertex.z))
                center.x = radius * cos(u); center.y = radius * sin(u)
                normal.subVectors(vertex, center).normalize()
                normals.append(Float(normal.x)); normals.append(Float(normal.y)); normals.append(Float(normal.z))
                uvs.append(Float(Double(i) / Double(tubularSegments))); uvs.append(Float(Double(j) / Double(radialSegments)))
            }
        }
        for j in 1...radialSegments {
            for i in 1...tubularSegments {
                let a = (tubularSegments + 1) * j + i - 1, b = (tubularSegments + 1) * (j - 1) + i - 1
                let c = (tubularSegments + 1) * (j - 1) + i, d = (tubularSegments + 1) * j + i
                indices.append(contentsOf: [UInt32(a), UInt32(b), UInt32(d), UInt32(b), UInt32(c), UInt32(d)])
            }
        }
        setIndex(indices)
        setAttribute("position", fa(vertices, 3)); setAttribute("normal", fa(normals, 3)); setAttribute("uv", fa(uvs, 2))
    }
}

final class LatheGeometry: BufferGeometry {
    override var type: String { return "LatheGeometry" }
    init(_ points: [Vector2], _ segments: Int = 12, _ phiStart: Double = 0, _ phiLength: Double = Double.pi * 2) {
        super.init()
        let phiL = MathUtils.clamp(phiLength, 0, Double.pi * 2)
        var indices: [UInt32] = [], vertices: [Float] = [], uvs: [Float] = [], initNormals: [Float] = [], normals: [Float] = []
        let inverseSegments = 1.0 / Double(segments)
        let vertex = Vector3(), normal = Vector3(), curNormal = Vector3(), prevNormal = Vector3()
        var dx = 0.0, dy = 0.0
        for j in 0...(points.count - 1) {
            switch j {
            case 0:
                dx = points[j + 1].x - points[j].x; dy = points[j + 1].y - points[j].y
                normal.x = dy * 1.0; normal.y = -dx; normal.z = dy * 0.0
                prevNormal.copy(normal)
                normal.normalize()
                initNormals.append(Float(normal.x)); initNormals.append(Float(normal.y)); initNormals.append(Float(normal.z))
            case points.count - 1:
                initNormals.append(Float(prevNormal.x)); initNormals.append(Float(prevNormal.y)); initNormals.append(Float(prevNormal.z))
            default:
                dx = points[j + 1].x - points[j].x; dy = points[j + 1].y - points[j].y
                normal.x = dy * 1.0; normal.y = -dx; normal.z = dy * 0.0
                curNormal.copy(normal)
                normal.x += prevNormal.x; normal.y += prevNormal.y; normal.z += prevNormal.z
                normal.normalize()
                initNormals.append(Float(normal.x)); initNormals.append(Float(normal.y)); initNormals.append(Float(normal.z))
                prevNormal.copy(curNormal)
            }
        }
        for i in 0...segments {
            let phi = phiStart + Double(i) * inverseSegments * phiL
            let sinPhi = sin(phi), cosPhi = cos(phi)
            for j in 0...(points.count - 1) {
                vertex.x = points[j].x * sinPhi; vertex.y = points[j].y; vertex.z = points[j].x * cosPhi
                vertices.append(Float(vertex.x)); vertices.append(Float(vertex.y)); vertices.append(Float(vertex.z))
                uvs.append(Float(Double(i) / Double(segments))); uvs.append(Float(Double(j) / Double(points.count - 1)))
                normal.x = Double(initNormals[3 * j]) * sinPhi; normal.y = Double(initNormals[3 * j + 1]); normal.z = Double(initNormals[3 * j]) * cosPhi
                normals.append(Float(normal.x)); normals.append(Float(normal.y)); normals.append(Float(normal.z))
            }
        }
        for i in 0..<segments {
            for j in 0..<(points.count - 1) {
                let base = j + i * points.count
                let a = base, b = base + points.count, c = base + points.count + 1, d = base + 1
                indices.append(contentsOf: [UInt32(a), UInt32(b), UInt32(d), UInt32(c), UInt32(d), UInt32(b)])
            }
        }
        setIndex(indices)
        setAttribute("position", fa(vertices, 3)); setAttribute("uv", fa(uvs, 2)); setAttribute("normal", fa(normals, 3))
    }
}

class PolyhedronGeometry: BufferGeometry {
    override var type: String { return "PolyhedronGeometry" }
    init(_ vertices: [Double], _ indices: [Int], _ radius: Double = 1, _ detail: Int = 0) {
        super.init()
        var vertexBuffer: [Float] = [], uvBuffer: [Float] = []
        func pushVertex(_ v: Vector3) { vertexBuffer.append(Float(v.x)); vertexBuffer.append(Float(v.y)); vertexBuffer.append(Float(v.z)) }
        func getVertexByIndex(_ i: Int, _ v: Vector3) { v.set(vertices[i * 3], vertices[i * 3 + 1], vertices[i * 3 + 2]) }
        func subdivideFace(_ a: Vector3, _ b: Vector3, _ c: Vector3, _ detail: Int) {
            let cols = detail + 1
            var v: [[Vector3]] = []
            for i in 0...cols {
                var row: [Vector3] = []
                let aj = a.clone().lerp(c, Double(i) / Double(cols)), bj = b.clone().lerp(c, Double(i) / Double(cols))
                let rows = cols - i
                for j in 0...rows {
                    if j == 0 && i == cols { row.append(aj) } else { row.append(aj.clone().lerp(bj, Double(j) / Double(rows))) }
                }
                v.append(row)
            }
            for i in 0..<cols {
                for j in 0..<(2 * (cols - i) - 1) {
                    let k = j / 2
                    if j % 2 == 0 { pushVertex(v[i][k + 1]); pushVertex(v[i + 1][k]); pushVertex(v[i][k]) }
                    else { pushVertex(v[i][k + 1]); pushVertex(v[i + 1][k + 1]); pushVertex(v[i + 1][k]) }
                }
            }
        }
        func subdivide(_ detail: Int) {
            let a = Vector3(), b = Vector3(), c = Vector3()
            var i = 0
            while i < indices.count {
                getVertexByIndex(indices[i], a); getVertexByIndex(indices[i + 1], b); getVertexByIndex(indices[i + 2], c)
                subdivideFace(a, b, c, detail)
                i += 3
            }
        }
        func applyRadius(_ radius: Double) {
            let v = Vector3()
            var i = 0
            while i < vertexBuffer.count {
                v.set(Double(vertexBuffer[i]), Double(vertexBuffer[i + 1]), Double(vertexBuffer[i + 2])).normalize().multiplyScalar(radius)
                vertexBuffer[i] = Float(v.x); vertexBuffer[i + 1] = Float(v.y); vertexBuffer[i + 2] = Float(v.z)
                i += 3
            }
        }
        func azimuth(_ v: Vector3) -> Double { return atan2(v.z, -v.x) }
        func inclination(_ v: Vector3) -> Double { return atan2(-v.y, (v.x * v.x + v.z * v.z).squareRoot()) }
        func generateUVs() {
            let vertex = Vector3()
            var i = 0
            while i < vertexBuffer.count {
                vertex.x = Double(vertexBuffer[i]); vertex.y = Double(vertexBuffer[i + 1]); vertex.z = Double(vertexBuffer[i + 2])
                let u = azimuth(vertex) / 2 / Double.pi + 0.5
                let v = inclination(vertex) / Double.pi + 0.5
                uvBuffer.append(Float(u)); uvBuffer.append(Float(1 - v))
                i += 3
            }
            correctUVs()
            correctSeam()
        }
        func correctSeam() {
            var i = 0
            while i < uvBuffer.count {
                let x0 = uvBuffer[i], x1 = uvBuffer[i + 2], x2 = uvBuffer[i + 4]
                let mx = Swift.max(x0, x1, x2), mn = Swift.min(x0, x1, x2)
                if mx > 0.9 && mn < 0.1 {
                    if x0 < 0.2 { uvBuffer[i] += 1 }
                    if x1 < 0.2 { uvBuffer[i + 2] += 1 }
                    if x2 < 0.2 { uvBuffer[i + 4] += 1 }
                }
                i += 6
            }
        }
        func correctUV(_ uvx: Double, _ stride: Int, _ vector: Vector3, _ azimuth: Double) {
            if azimuth < 0 && uvx == 1 { uvBuffer[stride] = Float(uvx - 1) }
            if vector.x == 0 && vector.z == 0 { uvBuffer[stride] = Float(azimuth / 2 / Double.pi + 0.5) }
        }
        func correctUVs() {
            let a = Vector3(), b = Vector3(), c = Vector3(), centroid = Vector3()
            var i = 0, j = 0
            while i < vertexBuffer.count {
                a.set(Double(vertexBuffer[i]), Double(vertexBuffer[i + 1]), Double(vertexBuffer[i + 2]))
                b.set(Double(vertexBuffer[i + 3]), Double(vertexBuffer[i + 4]), Double(vertexBuffer[i + 5]))
                c.set(Double(vertexBuffer[i + 6]), Double(vertexBuffer[i + 7]), Double(vertexBuffer[i + 8]))
                let ux = Double(uvBuffer[j]), vx = Double(uvBuffer[j + 2]), wx = Double(uvBuffer[j + 4])
                centroid.copy(a).add(b).add(c).divideScalar(3)
                let azi = azimuth(centroid)
                correctUV(ux, j, a, azi); correctUV(vx, j + 2, b, azi); correctUV(wx, j + 4, c, azi)
                i += 9; j += 6
            }
        }
        subdivide(detail)
        applyRadius(radius)
        generateUVs()
        setAttribute("position", fa(vertexBuffer, 3))
        setAttribute("normal", fa(vertexBuffer, 3))
        setAttribute("uv", fa(uvBuffer, 2))
        if detail == 0 { computeVertexNormals() } else { normalizeNormals() }
    }
}
final class IcosahedronGeometry: PolyhedronGeometry {
    override var type: String { return "IcosahedronGeometry" }
    init(_ radius: Double = 1, _ detail: Int = 0) {
        let t = (1 + 5.0.squareRoot()) / 2
        let vertices: [Double] = [-1, t, 0, 1, t, 0, -1, -t, 0, 1, -t, 0, 0, -1, t, 0, 1, t, 0, -1, -t, 0, 1, -t, t, 0, -1, t, 0, 1, -t, 0, -1, -t, 0, 1]
        let indices: [Int] = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
        super.init(vertices, indices, radius, detail)
    }
}

final class CapsuleGeometry: BufferGeometry {
    override var type: String { return "CapsuleGeometry" }
    init(_ radius: Double = 1, _ length: Double = 1, _ capSegments: Int = 4, _ radialSegments: Int = 8) {
        super.init()
        // three r16x: 위/아래 반구 + 몸통을 LatheGeometry 로 구성
        let path = Path()
        path.absarc(0, -length / 2, radius, Double.pi * 1.5, 0, false)
        path.absarc(0, length / 2, radius, 0, Double.pi * 0.5, false)
        let pts = path.getPoints(capSegments)
        let lathe = LatheGeometry(pts, radialSegments)
        _ = copy(lathe)
    }
}
