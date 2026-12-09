// mapbox earcut 포팅 (three.js ShapeUtils.triangulateShape 가 사용)
import Foundation

enum Earcut {
    private final class Node {
        var i: Int; var x: Double; var y: Double
        var prev: Node!; var next: Node!
        var z: Int = 0
        var prevZ: Node?; var nextZ: Node?
        var steiner = false
        init(_ i: Int, _ x: Double, _ y: Double) { self.i = i; self.x = x; self.y = y }
    }

    static func earcut(_ data: [Double], _ holeIndices: [Int] = [], _ dim: Int = 2) -> [Int] {
        let hasHoles = !holeIndices.isEmpty
        let outerLen = hasHoles ? holeIndices[0] * dim : data.count
        var outerNode = linkedList(data, 0, outerLen, dim, true)
        var triangles: [Int] = []
        guard var on = outerNode, on.next !== on.prev else { return triangles }
        var minX = 0.0, minY = 0.0, invSize = 0.0
        if hasHoles { on = eliminateHoles(data, holeIndices, on, dim) }
        if data.count > 80 * dim {
            minX = data[0]; var maxX = minX; minY = data[1]; var maxY = minY
            var i = dim
            while i < outerLen {
                let x = data[i], y = data[i + 1]
                if x < minX { minX = x }; if y < minY { minY = y }
                if x > maxX { maxX = x }; if y > maxY { maxY = y }
                i += dim
            }
            invSize = Swift.max(maxX - minX, maxY - minY)
            invSize = invSize != 0 ? 32767 / invSize : 0
        }
        outerNode = on
        earcutLinked(on, &triangles, dim, minX, minY, invSize, 0)
        return triangles
    }

    private static func linkedList(_ data: [Double], _ start: Int, _ end: Int, _ dim: Int, _ clockwise: Bool) -> Node? {
        var last: Node? = nil
        if clockwise == (signedArea(data, start, end, dim) > 0) {
            var i = start
            while i < end { last = insertNode(i, data[i], data[i + 1], last); i += dim }
        } else {
            var i = end - dim
            while i >= start { last = insertNode(i, data[i], data[i + 1], last); i -= dim }
        }
        if let l = last, equals(l, l.next) { removeNode(l); last = l.next }
        return last
    }
    private static func filterPoints(_ start: Node?, _ endIn: Node? = nil) -> Node? {
        guard let start = start else { return nil }
        var end = endIn ?? start
        var p = start
        var again: Bool
        repeat {
            again = false
            if !p.steiner && (equals(p, p.next) || area(p.prev, p, p.next) == 0) {
                removeNode(p)
                p = p.prev; end = p.prev
                if p === p.next { break }
                again = true
            } else { p = p.next }
        } while again || p !== end
        return end
    }
    private static func earcutLinked(_ earIn: Node?, _ triangles: inout [Int], _ dim: Int, _ minX: Double, _ minY: Double, _ invSize: Double, _ pass: Int) {
        guard var ear = earIn else { return }
        if pass == 0 && invSize != 0 { indexCurve(ear, minX, minY, invSize) }
        var stop = ear
        while ear.prev !== ear.next {
            let prev = ear.prev!, next = ear.next!
            if invSize != 0 ? isEarHashed(ear, minX, minY, invSize) : isEar(ear) {
                triangles.append(prev.i / dim); triangles.append(ear.i / dim); triangles.append(next.i / dim)
                removeNode(ear)
                ear = next.next; stop = next.next
                continue
            }
            ear = next
            if ear === stop {
                if pass == 0 { earcutLinked(filterPoints(ear), &triangles, dim, minX, minY, invSize, 1) }
                else if pass == 1 {
                    if let e = cureLocalIntersections(filterPoints(ear)!, &triangles, dim) { earcutLinked(e, &triangles, dim, minX, minY, invSize, 2) }
                } else if pass == 2 { splitEarcut(ear, &triangles, dim, minX, minY, invSize) }
                break
            }
        }
    }
    private static func isEar(_ ear: Node) -> Bool {
        let a = ear.prev!, b = ear, c = ear.next!
        if area(a, b, c) >= 0 { return false }
        let ax = a.x, bx = b.x, cx = c.x, ay = a.y, by = b.y, cy = c.y
        let x0 = Swift.min(ax, bx, cx), y0 = Swift.min(ay, by, cy), x1 = Swift.max(ax, bx, cx), y1 = Swift.max(ay, by, cy)
        var p = c.next!
        while p !== a {
            if p.x >= x0 && p.x <= x1 && p.y >= y0 && p.y <= y1 && pointInTriangle(ax, ay, bx, by, cx, cy, p.x, p.y) && area(p.prev, p, p.next) >= 0 { return false }
            p = p.next
        }
        return true
    }
    private static func isEarHashed(_ ear: Node, _ minX: Double, _ minY: Double, _ invSize: Double) -> Bool {
        let a = ear.prev!, b = ear, c = ear.next!
        if area(a, b, c) >= 0 { return false }
        let ax = a.x, bx = b.x, cx = c.x, ay = a.y, by = b.y, cy = c.y
        let x0 = Swift.min(ax, bx, cx), y0 = Swift.min(ay, by, cy), x1 = Swift.max(ax, bx, cx), y1 = Swift.max(ay, by, cy)
        let minZ = zOrder(x0, y0, minX, minY, invSize), maxZ = zOrder(x1, y1, minX, minY, invSize)
        var p = ear.prevZ, n = ear.nextZ
        while let pp = p, let nn = n, pp.z >= minZ, nn.z <= maxZ {
            if pp.x >= x0 && pp.x <= x1 && pp.y >= y0 && pp.y <= y1 && pp !== a && pp !== c && pointInTriangle(ax, ay, bx, by, cx, cy, pp.x, pp.y) && area(pp.prev, pp, pp.next) >= 0 { return false }
            p = pp.prevZ
            if nn.x >= x0 && nn.x <= x1 && nn.y >= y0 && nn.y <= y1 && nn !== a && nn !== c && pointInTriangle(ax, ay, bx, by, cx, cy, nn.x, nn.y) && area(nn.prev, nn, nn.next) >= 0 { return false }
            n = nn.nextZ
        }
        while let pp = p, pp.z >= minZ {
            if pp.x >= x0 && pp.x <= x1 && pp.y >= y0 && pp.y <= y1 && pp !== a && pp !== c && pointInTriangle(ax, ay, bx, by, cx, cy, pp.x, pp.y) && area(pp.prev, pp, pp.next) >= 0 { return false }
            p = pp.prevZ
        }
        while let nn = n, nn.z <= maxZ {
            if nn.x >= x0 && nn.x <= x1 && nn.y >= y0 && nn.y <= y1 && nn !== a && nn !== c && pointInTriangle(ax, ay, bx, by, cx, cy, nn.x, nn.y) && area(nn.prev, nn, nn.next) >= 0 { return false }
            n = nn.nextZ
        }
        return true
    }
    private static func cureLocalIntersections(_ startIn: Node, _ triangles: inout [Int], _ dim: Int) -> Node? {
        var start = startIn
        var p = start
        repeat {
            let a = p.prev!, b = p.next.next!
            if !equals(a, b) && intersects(a, p, p.next, b) && locallyInside(a, b) && locallyInside(b, a) {
                triangles.append(a.i / dim); triangles.append(p.i / dim); triangles.append(b.i / dim)
                removeNode(p); removeNode(p.next)
                p = b; start = b
            }
            p = p.next
        } while p !== start
        return filterPoints(p)
    }
    private static func splitEarcut(_ start: Node, _ triangles: inout [Int], _ dim: Int, _ minX: Double, _ minY: Double, _ invSize: Double) {
        var a = start
        repeat {
            var b = a.next.next!
            while b !== a.prev {
                if a.i != b.i && isValidDiagonal(a, b) {
                    var c: Node? = splitPolygon(a, b)
                    a = filterPoints(a, a.next)!
                    c = filterPoints(c, c!.next)
                    earcutLinked(a, &triangles, dim, minX, minY, invSize, 0)
                    earcutLinked(c, &triangles, dim, minX, minY, invSize, 0)
                    return
                }
                b = b.next
            }
            a = a.next
        } while a !== start
    }
    private static func eliminateHoles(_ data: [Double], _ holeIndices: [Int], _ outerNodeIn: Node, _ dim: Int) -> Node {
        var outerNode = outerNodeIn
        var queue: [Node] = []
        let len = holeIndices.count
        for i in 0..<len {
            let start = holeIndices[i] * dim
            let end = i < len - 1 ? holeIndices[i + 1] * dim : data.count
            if let list = linkedList(data, start, end, dim, false) {
                if list === list.next { list.steiner = true }
                queue.append(getLeftmost(list))
            }
        }
        queue.sort { $0.x < $1.x }
        for q in queue { outerNode = eliminateHole(q, outerNode) }
        return outerNode
    }
    private static func eliminateHole(_ hole: Node, _ outerNode: Node) -> Node {
        if let bridge = findHoleBridge(hole, outerNode) {
            let bridgeReverse = splitPolygon(bridge, hole)
            _ = filterPoints(bridgeReverse, bridgeReverse.next)
            return filterPoints(bridge, bridge.next) ?? bridge
        }
        return outerNode
    }
    private static func findHoleBridge(_ hole: Node, _ outerNode: Node) -> Node? {
        var p = outerNode
        let hx = hole.x, hy = hole.y
        var qx = -Double.infinity
        var m: Node? = nil
        repeat {
            if hy <= p.y && hy >= p.next.y && p.next.y != p.y {
                let x = p.x + (hy - p.y) * (p.next.x - p.x) / (p.next.y - p.y)
                if x <= hx && x > qx {
                    qx = x
                    m = p.x < p.next.x ? p : p.next
                    if x == hx { return m }
                }
            }
            p = p.next
        } while p !== outerNode
        guard var mm = m else { return nil }
        let stop = mm
        let mx = mm.x, my = mm.y
        var tanMin = Double.infinity
        p = mm
        repeat {
            if hx >= p.x && p.x >= mx && hx != p.x && pointInTriangle(hy < my ? hx : qx, hy, mx, my, hy < my ? qx : hx, hy, p.x, p.y) {
                let tan = abs(hy - p.y) / (hx - p.x)
                if locallyInside(p, hole) && (tan < tanMin || (tan == tanMin && (p.x > mm.x || (p.x == mm.x && sectorContainsSector(mm, p))))) {
                    mm = p; tanMin = tan
                }
            }
            p = p.next
        } while p !== stop
        return mm
    }
    private static func sectorContainsSector(_ m: Node, _ p: Node) -> Bool { return area(m.prev, m, p.prev) < 0 && area(p.next, m, m.next) < 0 }
    private static func indexCurve(_ start: Node, _ minX: Double, _ minY: Double, _ invSize: Double) {
        var p = start
        repeat {
            if p.z == 0 { p.z = zOrder(p.x, p.y, minX, minY, invSize) }
            p.prevZ = p.prev; p.nextZ = p.next
            p = p.next
        } while p !== start
        p.prevZ!.nextZ = nil; p.prevZ = nil
        sortLinked(p)
    }
    private static func sortLinked(_ listIn: Node) {
        var list: Node? = listIn
        var numMerges: Int
        var inSize = 1
        repeat {
            var p = list; list = nil
            var tail: Node? = nil
            numMerges = 0
            while p != nil {
                numMerges += 1
                var q = p
                var pSize = 0
                for _ in 0..<inSize { pSize += 1; q = q!.nextZ; if q == nil { break } }
                var qSize = inSize
                while pSize > 0 || (qSize > 0 && q != nil) {
                    var e: Node
                    if pSize != 0 && (qSize == 0 || q == nil || p!.z <= q!.z) { e = p!; p = p!.nextZ; pSize -= 1 }
                    else { e = q!; q = q!.nextZ; qSize -= 1 }
                    if tail != nil { tail!.nextZ = e } else { list = e }
                    e.prevZ = tail; tail = e
                }
                p = q
            }
            tail!.nextZ = nil
            inSize *= 2
        } while numMerges > 1
    }
    private static func zOrder(_ x: Double, _ y: Double, _ minX: Double, _ minY: Double, _ invSize: Double) -> Int {
        var xx = Int((x - minX) * invSize), yy = Int((y - minY) * invSize)
        xx = (xx | (xx << 8)) & 0x00FF00FF; xx = (xx | (xx << 4)) & 0x0F0F0F0F; xx = (xx | (xx << 2)) & 0x33333333; xx = (xx | (xx << 1)) & 0x55555555
        yy = (yy | (yy << 8)) & 0x00FF00FF; yy = (yy | (yy << 4)) & 0x0F0F0F0F; yy = (yy | (yy << 2)) & 0x33333333; yy = (yy | (yy << 1)) & 0x55555555
        return xx | (yy << 1)
    }
    private static func getLeftmost(_ start: Node) -> Node {
        var p = start, leftmost = start
        repeat { if p.x < leftmost.x || (p.x == leftmost.x && p.y < leftmost.y) { leftmost = p }; p = p.next } while p !== start
        return leftmost
    }
    private static func pointInTriangle(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double, _ cx: Double, _ cy: Double, _ px: Double, _ py: Double) -> Bool {
        return (cx - px) * (ay - py) >= (ax - px) * (cy - py) && (ax - px) * (by - py) >= (bx - px) * (ay - py) && (bx - px) * (cy - py) >= (cx - px) * (by - py)
    }
    private static func isValidDiagonal(_ a: Node, _ b: Node) -> Bool {
        return a.next.i != b.i && a.prev.i != b.i && !intersectsPolygon(a, b) &&
            (locallyInside(a, b) && locallyInside(b, a) && middleInside(a, b) && (area(a.prev, a, b.prev) != 0 || area(a, b.prev, b) != 0) ||
             equals(a, b) && area(a.prev, a, a.next) > 0 && area(b.prev, b, b.next) > 0)
    }
    private static func area(_ p: Node, _ q: Node, _ r: Node) -> Double { return (q.y - p.y) * (r.x - q.x) - (q.x - p.x) * (r.y - q.y) }
    private static func equals(_ p1: Node, _ p2: Node) -> Bool { return p1.x == p2.x && p1.y == p2.y }
    private static func intersects(_ p1: Node, _ q1: Node, _ p2: Node, _ q2: Node) -> Bool {
        let o1 = sign(area(p1, q1, p2)), o2 = sign(area(p1, q1, q2)), o3 = sign(area(p2, q2, p1)), o4 = sign(area(p2, q2, q1))
        if o1 != o2 && o3 != o4 { return true }
        if o1 == 0 && onSegment(p1, p2, q1) { return true }
        if o2 == 0 && onSegment(p1, q2, q1) { return true }
        if o3 == 0 && onSegment(p2, p1, q2) { return true }
        if o4 == 0 && onSegment(p2, q1, q2) { return true }
        return false
    }
    private static func onSegment(_ p: Node, _ q: Node, _ r: Node) -> Bool { return q.x <= Swift.max(p.x, r.x) && q.x >= Swift.min(p.x, r.x) && q.y <= Swift.max(p.y, r.y) && q.y >= Swift.min(p.y, r.y) }
    private static func sign(_ n: Double) -> Int { return n > 0 ? 1 : (n < 0 ? -1 : 0) }
    private static func intersectsPolygon(_ a: Node, _ b: Node) -> Bool {
        var p = a
        repeat {
            if p.i != a.i && p.next.i != a.i && p.i != b.i && p.next.i != b.i && intersects(p, p.next, a, b) { return true }
            p = p.next
        } while p !== a
        return false
    }
    private static func locallyInside(_ a: Node, _ b: Node) -> Bool {
        return area(a.prev, a, a.next) < 0 ? area(a, b, a.next) >= 0 && area(a, a.prev, b) >= 0 : area(a, b, a.prev) < 0 || area(a, a.next, b) < 0
    }
    private static func middleInside(_ a: Node, _ b: Node) -> Bool {
        var p = a
        var inside = false
        let px = (a.x + b.x) / 2, py = (a.y + b.y) / 2
        repeat {
            if ((p.y > py) != (p.next.y > py)) && p.next.y != p.y && (px < (p.next.x - p.x) * (py - p.y) / (p.next.y - p.y) + p.x) { inside = !inside }
            p = p.next
        } while p !== a
        return inside
    }
    private static func splitPolygon(_ a: Node, _ b: Node) -> Node {
        let a2 = Node(a.i, a.x, a.y), b2 = Node(b.i, b.x, b.y)
        let an = a.next!, bp = b.prev!
        a.next = b; b.prev = a
        a2.next = an; an.prev = a2
        b2.next = a2; a2.prev = b2
        bp.next = b2; b2.prev = bp
        return b2
    }
    private static func insertNode(_ i: Int, _ x: Double, _ y: Double, _ last: Node?) -> Node {
        let p = Node(i, x, y)
        if let l = last { p.next = l.next; p.prev = l; l.next.prev = p; l.next = p }
        else { p.prev = p; p.next = p }
        return p
    }
    private static func removeNode(_ p: Node) {
        p.next.prev = p.prev; p.prev.next = p.next
        if let pz = p.prevZ { pz.nextZ = p.nextZ }
        if let nz = p.nextZ { nz.prevZ = p.prevZ }
    }
    private static func signedArea(_ data: [Double], _ start: Int, _ end: Int, _ dim: Int) -> Double {
        var sum = 0.0
        var j = end - dim
        var i = start
        while i < end { sum += (data[j] - data[i]) * (data[i + 1] + data[j + 1]); j = i; i += dim }
        return sum
    }
}

enum ShapeUtils {
    static func area(_ c: [Vector2]) -> Double {
        let n = c.count
        var a = 0.0
        var p = n - 1, q = 0
        while q < n { a += c[p].x * c[q].y - c[q].x * c[p].y; p = q; q += 1 }
        return a * 0.5
    }
    static func isClockWise(_ pts: [Vector2]) -> Bool { return area(pts) < 0 }
    static func triangulateShape(_ contour: [Vector2], _ holes: [[Vector2]]) -> [[Int]] {
        return triangulateImpl(contour, holes)
    }
    private static func triangulateImpl(_ contourIn: [Vector2], _ holesIn: [[Vector2]]) -> [[Int]] {
        var contour = contourIn
        var holes = holesIn
        // three: 처음과 끝이 같은 점이면 끝 제거
        func removeDup(_ pts: inout [Vector2]) {
            if let f = pts.first, let l = pts.last, pts.count > 1, f.equals(l) { pts.removeLast() }
        }
        removeDup(&contour)
        for i in 0..<holes.count { removeDup(&holes[i]) }
        var vertices: [Double] = [], holeIndices: [Int] = []
        for p in contour { vertices.append(p.x); vertices.append(p.y) }
        var holeIndex = contour.count
        for h in holes { holeIndices.append(holeIndex); holeIndex += h.count; for p in h { vertices.append(p.x); vertices.append(p.y) } }
        let tris = Earcut.earcut(vertices, holeIndices)
        var faces: [[Int]] = []
        var i = 0
        while i < tris.count { faces.append([tris[i], tris[i + 1], tris[i + 2]]); i += 3 }
        return faces
    }
}
