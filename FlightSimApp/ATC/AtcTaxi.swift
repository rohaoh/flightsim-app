// js/03-atc-taxi.js: 유도로 네트워크 / TaxiwayRouter / TaxiwayRenderer / TaxiGuide / ATC 연동 / UIX
import Foundation

let AP_ALPHA = 0

final class TNode {
    var id: String, ap: Int, x: Double, y: Double, z: Double, d: Double, lz: Double
    var type = "junction", taxiwayName: String? = nil, connectedNodes: [String] = [], holdShort = false, runwayEntry: String? = nil, turnDirection: String? = nil, gate: String? = nil, crossing: String? = nil
    init(_ id: String, _ ap: Int, _ x: Double, _ y: Double, _ z: Double, _ d: Double, _ lz: Double) { self.id = id; self.ap = ap; self.x = x; self.y = y; self.z = z; self.d = d; self.lz = lz }
}
final class TEdge {
    var id: String, ap: Int, from: String, to: String, taxiwayName: String?, direction: String, distance: Double, closed: Bool
    var aircraftRestriction: Double? = nil   // maxSpan
    var runwayEntry: String?, occupied = false, pts: [[Double]], crossing: String? = nil, crossPair: String? = nil
    init(_ id: String, _ ap: Int, _ from: String, _ to: String, _ name: String?, _ dir: String, _ dist: Double, _ closed: Bool, _ re: String?, _ pts: [[Double]]) {
        self.id = id; self.ap = ap; self.from = from; self.to = to; taxiwayName = name; direction = dir; distance = dist; self.closed = closed; runwayEntry = re; self.pts = pts
    }
}
struct NodeOpt { var type: String? = nil, holdShort: Bool? = nil, taxiwayName: String? = nil, runwayEntry: String? = nil, gate: String? = nil, crossing: String? = nil }
struct EdgeOpt { var pts: [[Double]]? = nil, direction: String? = nil, closed = false, why: String? = nil, runwayEntry: String? = nil, crossing: String? = nil }
struct EntryRec { var hold: String, conn: String, tora: Double, z: Double }
final class NetT {
    var ready = false, aps = Set<Int>(), entries: [String: [EntryRec]] = [:], closedWhy: [String: String] = [:], el: [Int: Double] = [:], why: [Int: String] = [:], whyS: [String: String] = [:], meta: [Int: String] = [:]
}
var TAXI_NODES: [TNode] = [], TAXI_EDGES: [TEdge] = [], NODE: [String: TNode] = [:], ADJ: [String: [TEdge]] = [:]
let NET = NetT()

struct TaxiB {
    var node: (Double, Double, NodeOpt?) -> TNode
    var edge: (TNode, TNode, String?, EdgeOpt?) -> TEdge
    var line: (String, Double, String, [Double]) -> Void
    var arc: (Double, Double, Double, Double, Double) -> [[Double]]
    var entry: (String, String, String, Double, Double) -> Void
}
// 공항 하나의 로컬 좌표(a,b) → 월드 좌표 변환을 받아 노드/간선 도우미를 만든다
func mkB(_ ap: Int, _ toW: @escaping (Double, Double) -> [Double], _ el: Double) -> TaxiB {
    let Y = el + 0.3; var KEYS: [String: TNode] = [:]
    func key(_ a: Double, _ b: Double) -> String { return jsNumberString(jsRound(a * 10)) + ":" + jsNumberString(jsRound(b * 10)) }
    func node(_ a: Double, _ b: Double, _ o: NodeOpt? = nil) -> TNode {
        let k = key(a, b); var n = KEYS[k]
        if n == nil {
            let w = toW(a, b); let nn = TNode("N" + String(TAXI_NODES.count), ap, w[0], Y, w[1], a, b)
            TAXI_NODES.append(nn); NODE[nn.id] = nn; KEYS[k] = nn; n = nn
        }
        let nd = n!
        if let o = o {
            if let t = o.type { nd.type = t }
            if let tn = o.taxiwayName {
                if let ex = nd.taxiwayName, !ex.isEmpty, !tn.isEmpty, ex != tn { nd.taxiwayName = ex + "/" + tn } else { nd.taxiwayName = tn }
            }
            if let h = o.holdShort { nd.holdShort = h }
            if let r = o.runwayEntry { nd.runwayEntry = r }
            if let g = o.gate { nd.gate = g }
            if let c = o.crossing { nd.crossing = c }
        }
        return nd
    }
    func edge(_ a: TNode, _ b: TNode, _ name: String?, _ o0: EdgeOpt? = nil) -> TEdge {
        let o = o0 ?? EdgeOpt(); let pts = o.pts ?? [[a.x, a.z], [b.x, b.z]]; var L = 0.0
        if pts.count > 1 { for i in 1..<pts.count { L += hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1], 0) } }
        let e = TEdge("E" + String(TAXI_EDGES.count), ap, a.id, b.id, name, o.direction ?? "both", L, o.closed, o.runwayEntry, pts)
        TAXI_EDGES.append(e); ADJ[a.id, default: []].append(e); ADJ[b.id, default: []].append(e)
        if !a.connectedNodes.contains(b.id) { a.connectedNodes.append(b.id) }; if !b.connectedNodes.contains(a.id) { b.connectedNodes.append(a.id) }
        e.crossing = o.crossing
        if o.closed { NET.closedWhy[e.id] = (o.why != nil && !o.why!.isEmpty) ? o.why! : "closed" }
        return e
    }
    func line(_ name: String, _ fixed: Double, _ axis: String, _ stops: [Double]) {
        var seen = Set<Double>(), s: [Double] = []
        for v in stops { let r = jsRound(v * 10) / 10; if !seen.contains(r) { seen.insert(r); s.append(r) } }
        s.sort()
        if s.count < 2 { return }
        for i in 0..<(s.count - 1) {
            let o = NodeOpt(taxiwayName: name)
            let a = axis == "z" ? node(fixed, s[i], o) : node(s[i], fixed, o), b = axis == "z" ? node(fixed, s[i + 1], o) : node(s[i + 1], fixed, o)
            _ = edge(a, b, name, nil)
        }
    }
    // 기존 ar(cu,cz,r,a0,a1)과 같은 방식의 원호 (로컬 좌표, 도 단위)
    func arc(_ cu: Double, _ cz: Double, _ r: Double, _ a0: Double, _ a1: Double) -> [[Double]] {
        var o: [[Double]] = []
        for i in 0...10 { let a = (a0 + (a1 - a0) * Double(i) / 10) * Double.pi / 180; o.append(toW(cu + r * cos(a), cz + r * sin(a))) }
        return o
    }
    func entry(_ rwName: String, _ holdId: String, _ conn: String, _ tora: Double, _ z: Double) {
        NET.entries[String(ap) + ":" + rwName, default: []].append(EntryRec(hold: holdId, conn: conn, tora: jsRound(tora), z: z))
    }
    return TaxiB(node: node, edge: edge, line: line, arc: arc, entry: entry)
}
// 활주로 이름 (Turn 1의 도색 규칙과 동일)
func RWY_NAME(_ r: Rwy) -> (n: String, s: String) {
    let main = r.p == nil, ts = main ? r.ts : r.p!.ts, L = main ? (ts > 0 ? "L" : "R") : (ts > 0 ? "R" : "L"), Rr = L == "L" ? "R" : "L"
    return ("36" + L, "18" + Rr)
}
func jsSign1(_ v: Double) -> Double { return jsSign(v) }

func buildAlpha() -> Bool {
    let rw = RW[AP_ALPHA]; if rw.id != "ALPHA" { return false }
    let Cx = rw.x + rw.ts * 600, Z0 = rw.z, el = rw.el; NET.el[AP_ALPHA] = el
    func W(_ d: Double) -> Double { return Cx + d }
    func Zw(_ z: Double) -> Double { return Z0 + z }
    let B = mkB(AP_ALPHA, { d, z in [W(d), Zw(z)] }, el), node = B.node, edge = B.edge, line = B.line
    let EW: [Double] = [-1650, -1000, -575, 575, 1000, 1650], EWN: [Double: String] = [-1650: "K", -1000: "L", -575: "M", 575: "N", 1000: "P", 1650: "Q"], CON: [Double] = [-1650, -1000, -350, 350, 1000, 1650]
    // 게이트 (기존 GS, ALPHA만)
    let gates = GA.filter { $0.i == AP_ALPHA }; var gJoin: [Double: [Double]] = [150: [], -150: []]
    struct GI { var g: Gate; var dG: Double; var dL: Double; var dJ: Double; var zc: Double }
    var gInfo: [GI] = []
    for g in gates {
        let nx = g.x + g.ts * NG, dG = nx - Cx, dL = dG - g.ts * 58, dJ = jsSign(dL) * 150, zc = g.zl
        gJoin[dJ, default: []].append(contentsOf: [zc + 40, zc - 40]); gInfo.append(GI(g: g, dG: dG, dL: dL, dJ: dJ, zc: zc))
    }
    // 남북 유도로
    for sd in [1.0, -1.0] {
        var s1: [Double] = [-2050, 2050]; s1.append(contentsOf: EW); s1.append(contentsOf: CON)
        line(sd > 0 ? "A" : "B", sd * 490, "z", s1)
        line(sd > 0 ? "C" : "D", sd * 300, "z", [-1760, -560, -1650, -1000, -575]); line(sd > 0 ? "C" : "D", sd * 300, "z", [560, 1760, 575, 1000, 1650])
        var s2: [Double] = [-1760, 1760]; s2.append(contentsOf: EW); s2.append(contentsOf: gJoin[sd * 150] ?? [])
        line(sd > 0 ? "E" : "F", sd * 150, "z", s2)
    }
    // 동서 유도로
    for z in EW { line(EWN[z]!, z, "d", [-490, -300, -150, 150, 300, 490]) }
    // 활주로 연결로 + 정지선
    let RW2a = RWA.first { $0.p === rw }, nMain = RWY_NAME(rw), n2: (n: String, s: String)? = RW2a != nil ? RWY_NAME(RW2a!) : nil
    for (k, z) in CON.enumerated() {
        for sd in [1.0, -1.0] {
            let nm = (sd > 0 ? "R" : "S") + String(k + 1), onRw2 = sd < 0, rwy: Rwy? = onRw2 ? RW2a : rw, inRw = rwy != nil && abs(z) < rwy!.len / 2 - 20
            let a = node(sd * 490, z, nil), h = node(sd * 545, z, NodeOpt(type: "hold", holdShort: true, taxiwayName: nm)), r = node(sd * 600, z, NodeOpt(type: "runway", taxiwayName: "RWY"))
            let why: String? = inRw ? nil : "활주로 포장 없음 (활주로 2 길이 " + jsNumberString(rwy?.len ?? 0) + "m 밖)"
            _ = edge(a, h, nm, EdgeOpt(closed: why != nil, why: why))
            let rn = onRw2 ? n2 : nMain as (n: String, s: String)?, rs = rn != nil ? rn!.n + "/" + rn!.s : "RWY"
            _ = edge(h, r, nm, EdgeOpt(direction: "oneway", closed: why != nil, why: why, runwayEntry: rs))
            h.runwayEntry = rs; r.runwayEntry = rs
            if why == nil {
                let nm2 = onRw2 ? n2! : nMain  // 활주로 양 끝 중 진입 위치에서 남은 길이 (이륙 방향별)
                for north in [true, false] { B.entry(north ? nm2.n : nm2.s, h.id, nm, north ? (z + rwy!.len / 2) : (rwy!.len / 2 - z), z) }
            }
        }
    }
    // 게이트 진입로
    for q in gInfo {
        let nm = "GATE " + q.g.n, G = node(q.dG, q.zc, NodeOpt(type: "gate", taxiwayName: nm, gate: q.g.n)), L = node(q.dL, q.zc, NodeOpt(type: "lead", taxiwayName: nm))
        _ = edge(L, G, nm, EdgeOpt(direction: "oneway"))
        for e in [1.0, -1.0] {
            let J = node(q.dJ, q.zc + 40 * e, nil), s = jsSign(q.dJ - q.dL), cz = q.zc + 40 * e; var pts: [[Double]] = []
            for i in 0...10 { let t = Double(i) / 10 * Double.pi / 2; pts.append([W(q.dL + 40 * s * sin(t)), Zw(cz - 40 * e * cos(t))]) }
            _ = edge(L, J, nm, EdgeOpt(pts: pts))
        }
    }
    NET.aps.insert(AP_ALPHA); NET.meta[AP_ALPHA] = "ALPHA 전용 (바둑판 유도로망)"; return true
}
// TURN 4: BRAVO~ECHO 공통 레이아웃
func buildGeneric(_ ap: Int) -> Bool {
    let rw = RW[ap]; if rw.id == "ALPHA" { return false }
    if rw.tp == "incheon" || rw.g1 != nil { NET.why[ap] = "incheon형 터미널 배치는 미분석"; return false }
    let ts = rw.ts, el = rw.el
    func X(_ u: Double) -> Double { return rw.x + ts * u }
    func Z(_ z: Double) -> Double { return rw.z + z }
    NET.el[ap] = el
    let B = mkB(ap, { u, z in [X(u), Z(z)] }, el), node = B.node, edge = B.edge, line = B.line, arc = B.arc
    let GZ = rw.gz, Z0 = GZ[0] - 90, Z1 = GZ[GZ.count - 1] + 65, TZ = (rw.tz ?? 0) != 0 ? rw.tz! : 1700, TY = (rw.tz ?? 0) != 0 ? rw.tz! : 1400
    let C1: [Double] = [-1650, -1000, -350, 350, 1000, 1650], C2: [Double] = [-1300, -650, 650, 1300], LZ: [Double] = [Z0 - 10, Z1 + 30]
    let RW2a = RWA.first { $0.p === rw }, eu = RW2a != nil ? RW2a!.u : 640.0, nMain = RWY_NAME(rw), n2: (n: String, s: String)? = RW2a != nil ? RWY_NAME(RW2a!) : nil
    let gates = GA.filter { $0.i == ap }
    // 평행 유도로 A(u=110) · B(u=560)
    var stA: [Double] = [-TZ, TZ]; for z in C1 { stA.append(z - 40); stA.append(z + 40) }; for z in LZ { stA.append(z - 30); stA.append(z + 30) }
    line("A", 110, "z", stA)
    var stB: [Double] = [-TY, TY]; for z in C2 { stB.append(z - 30); stB.append(z + 30) }; for z in LZ { stB.append(z - 30); stB.append(z + 30) }
    line("B", 560, "z", stB)
    // 계류장 순환 유도로 K(북) · L(남) + 양 끝 곡선
    for (i, zc) in LZ.enumerated() {
        let nm = i != 0 ? "L" : "K"; line(nm, zc, "d", [140, 260, 320, 530])
        for d in [1.0, -1.0] {
            _ = edge(node(140, zc, nil), node(110, zc + 30 * d, nil), nm, EdgeOpt(pts: arc(140, zc + 30 * d, 30, -90 * d, -180 * d)))
            _ = edge(node(530, zc, nil), node(560, zc + 30 * d, nil), nm, EdgeOpt(pts: arc(530, zc + 30 * d, 30, -90 * d, 0)))
        }
    }
    // 중앙 유도로 M(u=290) + 양 끝 곡선, 게이트 합류점
    var stM: [Double] = [Z0 + 20, Z1]; for g in gates { stM.append(g.zl - 40); stM.append(g.zl + 40) }
    line("M", 290, "z", stM)
    for e in [1.0, -1.0] {
        _ = edge(node(290, Z0 + 20, nil), node(290 + 30 * e, Z0 - 10, nil), "M", EdgeOpt(pts: arc(290 + 30 * e, Z0 + 20, 30, e > 0 ? 180 : 0, e > 0 ? 270 : -90)))
        _ = edge(node(290, Z1, nil), node(290 + 30 * e, Z1 + 30, nil), "M", EdgeOpt(pts: arc(290 + 30 * e, Z1, 30, e > 0 ? 180 : 0, 90)))
    }
    // 활주로 1 연결로 R1~R6
    for (k, z) in C1.enumerated() {
        let nm = "R" + String(k + 1), rs = nMain.n + "/" + nMain.s
        let h = node(54, z, NodeOpt(type: "hold", holdShort: true, taxiwayName: nm, runwayEntry: rs)), r = node(0, z, NodeOpt(type: "runway", taxiwayName: "RWY", runwayEntry: rs)), j = node(70, z, NodeOpt(taxiwayName: nm))
        _ = edge(h, r, nm, EdgeOpt(direction: "oneway", runwayEntry: rs)); _ = edge(j, h, nm, nil)
        for d in [1.0, -1.0] { _ = edge(j, node(110, z + 40 * d, nil), nm, EdgeOpt(pts: arc(70, z + 40 * d, 40, -90 * d, 0))) }
        for north in [true, false] { B.entry(north ? nMain.n : nMain.s, h.id, nm, north ? (z + rw.len / 2) : (rw.len / 2 - z), z) }
    }
    // 활주로 2 연결로 S1~S4
    if let RW2a = RW2a {
        for (k, z) in C2.enumerated() {
            let nm = "S" + String(k + 1), rs = n2!.n + "/" + n2!.s, inRw = abs(z) < RW2a.len / 2 - 20, why: String? = inRw ? nil : "활주로 포장 없음"
            let h = node(596, z, NodeOpt(type: "hold", holdShort: true, taxiwayName: nm, runwayEntry: rs)), r = node(eu, z, NodeOpt(type: "runway", taxiwayName: "RWY", runwayEntry: rs)), j = node(590, z, NodeOpt(taxiwayName: nm))
            _ = edge(h, r, nm, EdgeOpt(direction: "oneway", closed: why != nil, why: why, runwayEntry: rs)); _ = edge(j, h, nm, EdgeOpt(closed: why != nil, why: why))
            for d in [1.0, -1.0] { _ = edge(j, node(560, z + 30 * d, nil), nm, EdgeOpt(pts: arc(590, z + 30 * d, 30, -90 * d, -180 * d))) }
            if why == nil { for north in [true, false] { B.entry(north ? n2!.n : n2!.s, h.id, nm, north ? (z + RW2a.len / 2) : (RW2a.len / 2 - z), z) } }
        }
    }
    // 게이트: 정지선(u=388) ← 직선(u=330, 단방향) ← 곡선 → M
    for g in gates {
        let nm = "GATE " + g.n, zc = g.zl, G = node(388, zc, NodeOpt(type: "gate", taxiwayName: nm, gate: g.n)), Ld = node(330, zc, NodeOpt(type: "lead", taxiwayName: nm))
        _ = edge(Ld, G, nm, EdgeOpt(direction: "oneway"))
        for d in [1.0, -1.0] { _ = edge(Ld, node(290, zc + 40 * d, nil), nm, EdgeOpt(pts: arc(330, zc + 40 * d, 40, d > 0 ? 270 : 90, 180))) }
    }
    NET.aps.insert(ap); NET.meta[ap] = "공통 레이아웃 (" + rw.tp + "형, 게이트 " + String(gates.count) + ")"; return true
}
func buildAll() -> Int {
    var n = 0; if buildAlpha() { n += 1 }
    for i in 0..<RW.count { if i != AP_ALPHA && buildGeneric(i) { n += 1 } }
    for k in Array(NET.entries.keys) { NET.entries[k]!.sort { $0.tora > $1.tora } }; NET.ready = n > 0
    return n
}

/* ---------------- TaxiwayRouter ---------------- */
func V2d(_ a: [Double], _ b: [Double]) -> [Double] { let x = b[0] - a[0], z = b[1] - a[1], l0 = hypot(x, z, 0), l = l0 != 0 ? l0 : 1; return [x / l, z / l] }
func edgePts(_ e: TEdge, _ fromId: String) -> [[Double]] { return e.from == fromId ? e.pts : Array(e.pts.reversed()) }
func other(_ e: TEdge, _ id: String) -> String { return e.from == id ? e.to : e.from }

final class TurnRec { var s: Double, x: Double, z: Double, node: String, dir: String, ang: Double, onto: String?, out: [Double]? = nil
    init(_ s: Double, _ x: Double, _ z: Double, _ node: String, _ dir: String, _ ang: Double, _ onto: String?) { self.s = s; self.x = x; self.z = z; self.node = node; self.dir = dir; self.ang = ang; self.onto = onto } }
struct HoldRec { var s: Double, x: Double, z: Double, runway: String?, node: String }
struct RouteCross { var runway: String, sIn: Double, sOut: Double }
struct RouteEdge { var id: String, from: String, to: String, name: String? }
final class Route {
    var ok = false, code = "", message = ""
    var ap = 0, el = 0.0, points: [[Double]] = [], cum: [Double] = [], length = 0.0, edges: [RouteEdge] = [], via: [String] = [], turns: [TurnRec] = [], holds: [HoldRec] = []
    var end = "", endType = "", runway: String? = nil, gate: String? = nil, validated: String? = nil
    var kind = "", entry: EntryRec? = nil, snapDist = 0.0
    var crossings: [RouteCross] = []   // 06-wx-path: 활주로 횡단 구간
    init() {}
    static func fail(_ code: String, _ message: String) -> Route { let r = Route(); r.ok = false; r.code = code; r.message = message; return r }
}
struct RouteOpts { var x = 0.0, z = 0.0, heading: [Double]? = nil, goals: [String] = [], runway: String? = nil, ap: Int? = nil, maxSnap: Double? = nil, allowRunway = false, avoid: Set<String>? = nil }
struct SnapRes { var e: TEdge, d: Double, i: Int, t: Double, s: Double, px: Double, pz: Double, dir: [Double] }
struct EdgeUse { var e: TEdge, to: String, from: String }

final class TaxiwayRouterT {
    func supported(_ ap: Int) -> Bool { return NET.ready && NET.aps.contains(ap) }
    func span() -> Double { let T = ACI >> 1 < ACT.count ? ACT[ACI >> 1] : ACT[0]; let ws = T.spec?["ws"] ?? 0; return 18 * T.s * (ws != 0 ? ws : 1) }
    @discardableResult func setOccupied(_ edgeId: String, _ on: Bool) -> Bool { if let e = TAXI_EDGES.first(where: { $0.id == edgeId }) { e.occupied = on; return true }; return false }
    @discardableResult func setClosed(_ edgeId: String, _ on: Bool, _ why: String? = nil) -> Bool {
        guard let e = TAXI_EDGES.first(where: { $0.id == edgeId }) else { return false }
        e.closed = on; if on { NET.closedWhy[e.id] = (why != nil && !why!.isEmpty) ? why! : "closed" } else { NET.closedWhy[e.id] = nil }; return true
    }
    func usable(_ e: TEdge, _ fromId: String, _ allowRunway: Bool) -> Bool {
        if e.closed || e.occupied { return false }; if e.direction == "oneway" && e.from != fromId { return false }
        if e.runwayEntry != nil && !allowRunway { return false }
        if let r = e.aircraftRestriction, r != 0, span() > r { return false }; return true
    }
    // 현재 위치를 가장 가까운 유도로 구간에 투영
    func snap(_ x: Double, _ z: Double, _ maxD: Double, _ ap: Int?) -> SnapRes? {
        var best: SnapRes? = nil
        for e in TAXI_EDGES {
            if e.closed || e.runwayEntry != nil || (ap != nil && e.ap != ap!) { continue }
            let p = e.pts; var acc = 0.0
            if p.count < 2 { continue }
            for i in 0..<(p.count - 1) {
                let a = p[i], b = p[i + 1], dx = b[0] - a[0], dz = b[1] - a[1], L20 = dx * dx + dz * dz, L2 = L20 != 0 ? L20 : 1
                let t = Swift.max(0, Swift.min(1, ((x - a[0]) * dx + (z - a[1]) * dz) / L2)), px = a[0] + dx * t, pz = a[1] + dz * t, d = hypot(x - px, z - pz, 0), L = sqrt(L2)
                if d < (best != nil ? best!.d : maxD) { best = SnapRes(e: e, d: d, i: i, t: t, s: acc + L * t, px: px, pz: pz, dir: [dx / L, dz / L]) }
                acc += L
            }
        }
        return best
    }
    // Dijkstra (상태 = 노드 + 진입 방향)
    lazy var route: (RouteOpts) -> Route = { [unowned self] o in self.routeBase(o) }   // 06-wx-path 가 감싼다
    func routeBase(_ o: RouteOpts) -> Route {
        if !NET.ready { return Route.fail("NO_NETWORK", "유도로 네트워크 없음") }
        let goal = Set(o.goals); if goal.isEmpty { return Route.fail("NO_TARGET", "목적지 없음") }
        guard let sn = snap(o.x, o.z, o.maxSnap ?? 45, o.ap) else { return Route.fail("OFF_NETWORK", "항공기가 유도로 위에 있지 않음 (45m 이내 유도로 없음)") }
        let e0 = sn.e, hd = o.heading; var D: [String: Double] = [:], PREV: [String: String?] = [:], heap: [(Double, String)] = []
        func push(_ k: String, _ c: Double) {
            heap.append((c, k)); var i = heap.count - 1
            while i > 0 { let p = (i - 1) >> 1; if heap[p].0 <= heap[i].0 { break }; heap.swapAt(p, i); i = p }
        }
        func pop() -> (Double, String) {
            let t = heap[0], l = heap.removeLast()
            if !heap.isEmpty {
                heap[0] = l; var i = 0
                while true { let a = 2 * i + 1, b = a + 1; var m = i; if a < heap.count && heap[a].0 < heap[m].0 { m = a }; if b < heap.count && heap[b].0 < heap[m].0 { m = b }; if m == i { break }; heap.swapAt(m, i); i = m }
            }
            return t
        }
        // 시작: 투영점에서 구간 양 끝으로
        let total = e0.distance
        for (toId, cost, dirSign) in [(e0.to, total - sn.s, 1.0), (e0.from, sn.s, -1.0)] {
            if e0.direction == "oneway" && dirSign < 0 { continue }
            let dv = [sn.dir[0] * dirSign, sn.dir[1] * dirSign]
            if let hd = hd, dv[0] * hd[0] + dv[1] * hd[1] < -0.35 { continue }
            let k = toId + "|" + e0.id; D[k] = cost; PREV[k] = .some(nil); push(k, cost)
        }
        var found: String? = nil
        while !heap.isEmpty {
            let (c, k) = pop(); if c > (D[k] ?? 1e18) { continue }
            let parts = k.split(separator: "|").map(String.init), nid = parts[0], eid = parts[1]
            if goal.contains(nid) { found = k; break }
            let ein = TAXI_EDGES[Int(eid.dropFirst())!], pin = edgePts(ein, other(ein, nid)), din = V2d(pin[pin.count - 2], pin[pin.count - 1])
            for e in ADJ[nid] ?? [] {
                if e === ein { continue }
                if !usable(e, nid, goal.contains(other(e, nid)) && o.allowRunway) { continue }
                let p = edgePts(e, nid), dout = V2d(p[0], p[1]), cs = din[0] * dout[0] + din[1] * dout[1]
                if cs < -0.5 { continue } // 120° 이상 꺾기 금지
                let nk = other(e, nid) + "|" + e.id, nc = c + e.distance + (cs < 0.7 ? 25 : 0) + (o.avoid != nil && o.avoid!.contains(e.id) ? 400 : 0)
                if nc < (D[nk] ?? 1e18) { D[nk] = nc; PREV[nk] = .some(k); push(nk, nc) }
            }
        }
        guard let fnd = found else { return Route.fail("NO_ROUTE", "연결된 유도로 경로 없음 (폐쇄·일방통행·점유·제한 조건)") }
        // 경로 복원
        var chain: [String] = []; var kk: String? = fnd
        while let k = kk { chain.insert(k, at: 0); kk = PREV[k] ?? nil }
        let edges: [EdgeUse] = chain.map { k in let parts = k.split(separator: "|").map(String.init), nid = parts[0], eid = parts[1]; let e = TAXI_EDGES[Int(eid.dropFirst())!]; return EdgeUse(e: e, to: nid, from: other(e, nid)) }
        var pts: [[Double]] = [[o.x, o.z], [sn.px, sn.pz]]; let first = edges[0]
        do { let p = first.e.pts, fwd = first.to == first.e.to
            if fwd { var i = sn.i + 1; while i < p.count { pts.append(p[i]); i += 1 } } else { var i = sn.i; while i >= 0 { pts.append(p[i]); i -= 1 } } }
        var marks: [(node: String, idx: Int)] = []
        if edges.count > 1 { for j in 1..<edges.count { let q = edges[j], p = edgePts(q.e, q.from); marks.append((q.from, pts.count - 1)); if p.count > 1 { for i in 1..<p.count { pts.append(p[i]) } } } }
        let R = finish(pts, edges, marks, o); R.snapDist = sn.d; return R
    }
    func finish(_ pts: [[Double]], _ edges: [EdgeUse], _ marks: [(node: String, idx: Int)], _ o: RouteOpts) -> Route {
        // 누적 거리
        var cs: [Double] = [0]; if pts.count > 1 { for i in 1..<pts.count { cs.append(cs[i - 1] + hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1], 0)) } }
        // 회전 지점 + 경유 유도로
        var via: [String] = [], turns: [TurnRec] = []; func nm(_ e: TEdge) -> String? { return e.taxiwayName }; var cur: String? = nil
        for q in edges {
            let n = nm(q.e)
            if let n = n, !n.isEmpty, n != cur, !n.hasPrefix("GATE") { via.append(n); cur = n } else if let n = n, !n.isEmpty, n.hasPrefix("GATE"), n != cur { cur = n }
        }
        if edges.count > 1 {
            for j in 1..<edges.count {
                let a = edges[j - 1], b = edges[j], pa = edgePts(a.e, a.from), pb = edgePts(b.e, b.from), d1 = V2d(pa[pa.count - 2], pa[pa.count - 1]), d2 = V2d(pb[0], pb[1])
                let cross = d1[0] * d2[1] - d1[1] * d2[0], dot = d1[0] * d2[0] + d1[1] * d2[1], ang = atan2(cross, dot) * 57.3, mk = marks[j - 1]
                if nm(a.e) != nm(b.e) || abs(ang) > 35 {
                    if abs(ang) < 12 && nm(a.e) == nm(b.e) { continue }
                    turns.append(TurnRec(cs[mk.idx], pts[mk.idx][0], pts[mk.idx][1], b.from, abs(ang) < 12 ? "STRAIGHT" : ang > 0 ? "RIGHT" : "LEFT", jsRound(ang), nm(b.e)))
                }
            }
        }
        let last = edges[edges.count - 1], endN = NODE[last.to]!
        var holds: [HoldRec] = []; if endN.holdShort { holds.append(HoldRec(s: cs[cs.count - 1], x: endN.x, z: endN.z, runway: o.runway ?? endN.runwayEntry, node: endN.id)) }
        let R = Route(); R.ok = true; R.ap = endN.ap; R.el = NET.el[endN.ap] ?? 0; R.points = pts; R.cum = cs; R.length = cs[cs.count - 1]
        R.edges = edges.map { RouteEdge(id: $0.e.id, from: $0.from, to: $0.to, name: $0.e.taxiwayName) }; R.via = via; R.turns = turns; R.holds = holds
        R.end = endN.id; R.endType = endN.type; R.runway = o.runway; R.gate = endN.gate; R.validated = validate(edges)
        return R
    }
    // 경로 유효성 재검사 (nil = true)
    func validate(_ edges: [EdgeUse]) -> String? {
        for j in 0..<edges.count {
            let q = edges[j]
            if q.e.closed { return "closed " + q.e.id }; if q.e.occupied { return "occupied " + q.e.id }
            if q.e.direction == "oneway" && q.e.from != q.from { return "oneway " + q.e.id }; if q.e.runwayEntry != nil { return "runway entry " + q.e.id }
            if j != 0 && edges[j - 1].to != q.from { return "disconnected " + q.e.id }
        }
        return nil
    }
    // 이륙 활주로 → 정지선 노드
    func holdFor(_ rwyName: String, _ ap: Int?) -> [EntryRec]? { let L = NET.entries[String(ap ?? AP_ALPHA) + ":" + rwyName]; return L != nil && !L!.isEmpty ? L : nil }
    func gateNode(_ gn: String, _ ap: Int?) -> TNode? { return TAXI_NODES.first { $0.type == "gate" && $0.gate == gn && (ap == nil || $0.ap == ap!) } }
}
let TaxiwayRouter = TaxiwayRouterT()

/* ---------------- TaxiwayRenderer ---------------- */
final class TaxiwayRendererT {
    var grp: Group? = nil, mats: [String: MeshBasicMaterial] = [:], parts: [Object3D] = [], geoA: BufferGeometry? = nil, geoB: BufferGeometry? = nil, nQ = 0, step = 3.0
    var turnM: Mesh! = nil, turnA: Mesh! = nil, acM: Mesh! = nil, el = 0.0, samp: [[Double]] = [], sL = 0.0
    func initR() {
        if grp != nil { return }
        func M(_ c: Int, _ op: Double) -> MeshBasicMaterial { return MeshBasicMaterial(["color": c, "transparent": true, "opacity": op, "depthWrite": false, "polygonOffset": true, "polygonOffsetFactor": -8.0, "polygonOffsetUnits": -8.0, "side": DoubleSide]) }
        mats = ["go": M(0x22e06b, 0.92), "past": M(0x7b8794, 0.32), "turn": M(0xffd400, 0.95), "stop": M(0xff3030, 0.95), "ac": M(0x22d3ee, 0.9)]
        let g = Group(); g.name = "ATC_TAXI_ROUTE"; g.renderOrder = 3; S.add(g); grp = g
        // 재사용 오브젝트: 다음 회전 지점(노랑) · 항공기 위치(청록)
        let rg = RingGeometry(5.5, 8, 32); rg.rotateX(-Double.pi / 2); turnM = Mesh(rg, mats["turn"]!); turnM.visible = false
        let ch = Shape(); ch.moveTo(0, -4); ch.lineTo(3.2, 1.6); ch.lineTo(1.6, 1.6); ch.lineTo(0, -1.2); ch.lineTo(-1.6, 1.6); ch.lineTo(-3.2, 1.6); ch.closePath()
        let sg = ShapeGeometry(ch); sg.rotateX(-Double.pi / 2); turnA = Mesh(sg, mats["turn"]!); turnA.visible = false
        let ag = RingGeometry(3.2, 4.4, 28); ag.rotateX(-Double.pi / 2); acM = Mesh(ag, mats["ac"]!); acM.visible = false
        g.add(turnM, turnA, acM)
    }
    func clear() {
        guard let grp = grp else { return }
        for o in parts { grp.remove(o); if let m = o as? Mesh, o.userData["shared"] == nil { m.geometry.dispose() } }
        parts = []; geoA = nil; geoB = nil; nQ = 0
        turnM.visible = false; turnA.visible = false; acM.visible = false
    }
    // 경로를 3m 간격으로 재표본화 → 리본 2개(남은/지난 경로).
    func show(_ route: Route) {
        initR(); clear(); el = route.el; let y = el + 0.32, W = 1.6, P = route.points, cs = route.cum, L = route.length, n = Swift.max(2, Int(ceil(L / step)) + 1)
        func at(_ s: Double) -> [Double] {
            var i = 1; while i < cs.count - 1 && cs[i] < s { i += 1 }
            let a = P[i - 1], b = P[i], dd = cs[i] - cs[i - 1], t = (s - cs[i - 1]) / (dd != 0 ? dd : 1)
            return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]
        }
        var S2: [[Double]] = []; for k in 0..<n { S2.append(at(Swift.min(L, Double(k) * L / Double(n - 1)))) }; samp = S2; sL = L
        var v = [Float](repeating: 0, count: (n - 1) * 18)
        for k in 0..<(n - 1) {
            let a = S2[k], b = S2[k + 1], d = V2d(a, b), nx = -d[1] * W, nz = d[0] * W
            let q = [[a[0] + nx, a[1] + nz], [a[0] - nx, a[1] - nz], [b[0] + nx, b[1] + nz], [b[0] - nx, b[1] - nz]]; var o = k * 18
            for j in [0, 1, 2, 1, 3, 2] { v[o] = Float(q[j][0]); o += 1; v[o] = Float(y); o += 1; v[o] = Float(q[j][1]); o += 1 }
        }
        func mk(_ m: Material) -> BufferGeometry {
            let g = BufferGeometry(); g.setAttribute("position", BufferAttribute(v, 3)); g.computeBoundingSphere()
            let o = Mesh(g, m); o.frustumCulled = true; o.renderOrder = 3; grp!.add(o); parts.append(o); return g
        }
        geoA = mk(mats["go"]!); geoB = mk(mats["past"]!); nQ = n - 1
        // 정지선(빨강)
        for h in route.holds {
            let i = Swift.max(0, P.count - 2), d = V2d(P[i], P[i + 1])
            let barG = PlaneGeometry(26, 2.4); barG.rotateX(-Double.pi / 2); let bar = Mesh(barG, mats["stop"]!); bar.position.set(h.x, y + 0.02, h.z); bar.rotation.y = atan2(d[0], d[1]); grp!.add(bar); parts.append(bar)
            let nrG = RingGeometry(6, 7.6, 32); nrG.rotateX(-Double.pi / 2); let nr = Mesh(nrG, mats["stop"]!)
            let xbG = PlaneGeometry(12, 1.6); xbG.rotateX(-Double.pi / 2); let xb = Mesh(xbG, mats["stop"]!), xb2 = Mesh(xbG, mats["stop"]!); xb2.userData["shared"] = 1.0
            let fx = h.x + d[0] * 22, fz = h.z + d[1] * 22
            for o in [nr, xb, xb2] { o.position.set(fx, y + 0.02, fz); grp!.add(o); parts.append(o) }
            xb.rotation.y = Double.pi / 4; xb2.rotation.y = -Double.pi / 4
        }
        progress(0)
    }
    func progress(_ s: Double) {
        guard let gA = geoA, let gB = geoB else { return }
        let k = Int(Swift.max(0, Swift.min(Double(nQ), floor(s / (sL / Double(nQ))))))
        gB.setDrawRange(0, k * 6); gA.setDrawRange(k * 6, (nQ - k) * 6)
    }
    func turn(_ t: TurnRec?) {
        if grp == nil { return }
        guard let t = t else { turnM.visible = false; turnA.visible = false; return }
        let y = el + 0.36; turnM.position.set(t.x, y, t.z); turnM.visible = true
        turnA.position.set(t.x, y + 0.01, t.z); turnA.rotation.y = atan2(t.out?[0] ?? 0, t.out?[1] ?? 0); turnA.visible = true
    }
    func ac(_ x: Double, _ z: Double, _ on: Bool) { if acM == nil { return }; acM.visible = on; if on { acM.position.set(x, el + 0.38, z) } }
    func dispose() {
        clear(); guard let g = grp else { return }; S.remove(g)
        for o in [turnM!, turnA!, acM!] { o.geometry.dispose() }; for (_, m) in mats { m.dispose() }; grp = nil
    }
}
let TaxiwayRenderer = TaxiwayRendererT()

/* ---------------- TaxiGuide ---------------- */
let A = ATCManager
func AC_OK() -> Bool { return st != nil && P != nil && inMenu == 0 }
final class TaxiGuideT {
    var route: Route? = nil, s = 0.0, lat = 0.0, idx = 0, off = false, offT = 0.0, next: TurnRec? = nil, said = Set<String>(), lastT = 0.0, stopped = false, passed = false
    func noseXZ() -> (x: Double, z: Double, h: [Double]) {
        let p = P.position, f = V3(0, 0, -1).applyQuaternion(P.quaternion); f.y = 0; f.normalize(); let ng = gpf().ng, k = ng != 0 ? ng : 13
        return (p.x + f.x * k, p.z + f.z * k, [f.x, f.z])
    }
    // ATC 연동: 택싱 허가 전에 경로 계산
    func plan(_ kind: String, _ runwayName: String?, _ gateName: String?) -> Route {
        if !TaxiwayRouter.supported(T.airport) { return Route.fail("UNSUPPORTED", (T.airport >= 0 && T.airport < RW.count ? RW[T.airport].sn : "undefined") + " 공항은 유도로 데이터 미지원" + (NET.why[T.airport] != nil ? " (" + NET.why[T.airport]! + ")" : "")) }
        let n = noseXZ(); var goals: [String] = [], holdInfo: EntryRec? = nil
        let ap = T.airport
        if kind == "DEP" {
            guard let L = TaxiwayRouter.holdFor(runwayName ?? "", ap) else { return Route.fail("NO_RUNWAY", "활주로 " + (runwayName ?? "") + " 진입 정지선 없음") }
            holdInfo = L[0]; goals = [L[0].hold]
        } else {
            guard let gn = gateName, !gn.isEmpty, let g = TaxiwayRouter.gateNode(gn, ap) else { return Route.fail("NO_GATE", "게이트 " + (gateName ?? "") + " 데이터 없음") }
            goals = [g.id]
        }
        var r = TaxiwayRouter.route(RouteOpts(x: n.x, z: n.z, heading: n.h, goals: goals, runway: runwayName, ap: ap))
        // 전체 길이 연결로가 막혔으면 다른 연결로(교차 이륙) 시도
        if !r.ok && kind == "DEP" {
            for alt in TaxiwayRouter.holdFor(runwayName ?? "", ap)!.dropFirst() {
                let r2 = TaxiwayRouter.route(RouteOpts(x: n.x, z: n.z, heading: n.h, goals: [alt.hold], runway: runwayName, ap: ap))
                if r2.ok { r = r2; holdInfo = alt; break }
            }
        }
        if r.ok { if r.validated != nil { return Route.fail("INVALID", "경로 검증 실패: " + r.validated!) }; r.kind = kind; r.entry = holdInfo }
        return r
    }
    lazy var phrase: (Route?) -> String = { [unowned self] r in self.phraseBase(r) }   // 06-wx-path 가 감싼다
    func phraseBase(_ r: Route?) -> String {
        guard let r = r, r.ok else { return "" }
        let ec = r.entry?.conn, via = r.via.filter { $0 != "RWY" && $0 != ec }
        return !via.isEmpty ? " via " + via.joined(separator: ", ") : ""
    }
    // 허가(복창) 후에만 호출 → 3D 표시
    func activate(_ r: Route) {
        route = r; s = 0; idx = 0; off = false; offT = 0; said.removeAll(); stopped = false; passed = false; lastT = 0
        TaxiwayRenderer.show(r); update(true); A.emit("taxiRoute", ["route": r])
    }
    /// 82-net-sync 가 감싼다 (원본: g.clear=function)
    lazy var clearHook: (String?) -> Void = { [unowned self] w in self.clearBase(w) }
    func clear(_ why: String? = nil) { clearHook(why) }
    func clearBase(_ why: String? = nil) {
        if route == nil && TaxiwayRenderer.geoA == nil { return }
        route = nil; next = nil; TaxiwayRenderer.clear(); UIX.render(); if let w = why, !w.isEmpty { A.sys("택싱 경로 표시 해제 — " + w) }
    }
    func frame() {
        if route == nil { return }; if !AC_OK() { return }
        let n = noseXZ(); TaxiwayRenderer.ac(n.x, n.z, true); let t = performanceNow()
        if t - lastT > 100 { lastT = t; update(false) }
    }
    func update(_ force: Bool) {
        guard let r = route else { return }
        if st.air || st.dead { clear(st.air ? "이륙" : "비행 종료"); return }
        let n = noseXZ(), P2 = r.points, cs = r.cum; var best = 1e9, bi = idx, bs = s
        let i0 = Swift.max(0, idx - 6), i1 = Swift.min(P2.count - 2, idx + 40)
        func probe(_ i: Int, strict: Bool) {
            let a = P2[i], b = P2[i + 1], dx = b[0] - a[0], dz = b[1] - a[1], L20 = dx * dx + dz * dz, L2 = L20 != 0 ? L20 : 1
            let t = Swift.max(0, Swift.min(1, ((n.x - a[0]) * dx + (n.z - a[1]) * dz) / L2)), d = hypot(n.x - a[0] - dx * t, n.z - a[1] - dz * t, 0)
            if d < (strict ? best - 0.01 : best) { best = d; bi = i; bs = cs[i] + sqrt(L2) * t }
        }
        if i0 <= i1 { for i in i0...i1 { probe(i, strict: true) } }
        if best > 60 { for i in 0..<(P2.count - 1) { probe(i, strict: false) } }
        if bi == P2.count - 2 {
            let a = P2[bi], b = P2[bi + 1], d = V2d(a, b), ex = (n.x - b[0]) * d[0] + (n.z - b[1]) * d[1]
            if ex > 0 { bs = cs[cs.count - 1] + ex; best = abs((n.x - b[0]) * -d[1] + (n.z - b[1]) * d[0]) }
        } // 경로 끝(정지선) 너머 진행
        idx = bi; lat = best; if bs > s || best < 20 { s = Swift.max(s, bs) }
        TaxiwayRenderer.progress(s)
        let gs = hypot(st.v.x, st.v.z, 0)
        // 경로 이탈 (유도로 폭 24m + 여유): 1.5초 이상 지속 시 경고
        if best > 22 && st.pb == nil {
            if offT == 0 { offT = performanceNow() }
            if !off && performanceNow() - offT > 1500 { off = true; A.warn("택싱 경로 이탈 (" + jsNumberString(jsRound(best)) + "m) — 경로 재지정 요청 필요"); A.emit("taxiOffRoute", ["lat": best]) }
        } else { offT = 0; if off && best < 12 { off = false; A.sys("경로 복귀") } }
        // 다음 회전 지점
        let nx = r.turns.first { $0.s > s + 4 }
        if nx !== next {
            next = nx
            if let nx = nx { let i = r.points.firstIndex { $0[0] == nx.x && $0[1] == nx.z }; nx.out = (i != nil && i! < r.points.count - 1) ? V2d(r.points[i!], r.points[i! + 1]) : [0, 1] }
            TaxiwayRenderer.turn(nx)
        }
        if let nx = nx {
            let d = nx.s - s
            if d < 160 && !said.contains("t" + jsNumberString(nx.s)) {
                said.insert("t" + jsNumberString(nx.s))
                let tx = (nx.dir == "LEFT" ? "좌회전" : nx.dir == "RIGHT" ? "우회전" : "직진") + " → " + (nx.onto ?? "")
                toast("택싱: " + jsNumberString(jsRound(d)) + "m 앞 " + tx, "g"); A.emit("taxiTurn", ["turn": nx, "dist": d])
            }
        }
        // 정지선
        if let h = r.holds.first {
            let d = h.s - s
            if d < 120 && !said.contains("h1") { said.insert("h1"); toast("정지선 접근 — 활주로 " + (h.runway ?? "") + " 앞에서 정지 (HOLD SHORT)", "w") }
            if d < 6 && d > -3 && gs < 0.6 && !stopped { stopped = true; A.sys("정지선 정지 확인 — HOLD SHORT RWY " + (h.runway ?? "")); A.emit("taxiHoldShort", [:]) }
            if d < -6 && !passed && !(T.state == "TAKEOFF_CLEARED") { passed = true; A.warn("정지선 통과! 허가 없이 활주로 " + (h.runway ?? "") + " 접근 — 즉시 정지") }
        } else if r.endType == "gate" && r.length - s < 8 && !said.contains("g") { said.insert("g"); A.sys("게이트 " + (r.gate ?? "") + " 진입로 도착") }
        UIX.render()
    }
}
let TaxiGuide = TaxiGuideT()

func RWY_DEP() -> String {
    let a = RW[T.airport], b: Rwy? = st.tgt >= 0 && st.tgt < RW.count ? RW[st.tgt] : nil
    if WX != nil { return RWY.departure(T.airport, st.tgt).name }
    let north = b == nil || b === a ? true : (b!.z < a.z); let n = RWY_NAME(a); return north ? n.n : n.s
}

/* ---------------- 패널 표시 ---------------- */
final class UIXT {
    var el: El? = nil, _k = ""
    func initU() {
        guard let nt = document.getElementById("atcNt") else { return }
        let d = document.createElement("div"); d.id = "atcTx"; nt.parent?.insertBefore(d, nt); el = d
    }
    func render() {
        guard let el = el else { return }; let r = TaxiGuide.route
        let sup = TaxiwayRouter.supported(T.airport)
        var k = "x" + (sup ? "true" : "false") + (T.on ? "true" : "false") + String(T.airport)
        if let r = r { k = [jsNumberString(jsRound(TaxiGuide.s / 5)), TaxiGuide.off ? "true" : "false", TaxiGuide.next != nil ? jsNumberString(TaxiGuide.next!.s) : "", TaxiGuide.stopped ? "true" : "false"].joined(separator: ","); _ = r }
        if k == _k { return }; _k = k
        if !T.on { el.className = ""; return }
        guard let r = r else {
            if !sup && !AC_OK() { el.className = ""; return }
            el.className = sup ? "" : "show"
            el.innerHTML = sup ? "" : "<span class=\"tw\">유도로 안내: " + (T.airport >= 0 && T.airport < RW.count ? RW[T.airport].sn : "") + " 미지원" + (NET.why[T.airport] != nil ? " — " + NET.why[T.airport]! : "") + "</span>"
            return
        }
        let left = Swift.max(0, r.length - TaxiGuide.s), nx = TaxiGuide.next, h = r.holds.first
        var s = "<b>TAXI</b> " + (r.via.isEmpty ? "—" : r.via.joined(separator: " → "))
        s += h != nil ? " · <span class=\"tr\">HOLD SHORT " + (h!.runway ?? "") + "</span>" : (r.gate != nil && !r.gate!.isEmpty ? " · GATE " + r.gate! : "")
        s += "<br>"
        if let nx = nx {
            let dirS = nx.dir == "LEFT" ? ATCIcon("left") + " 좌회전" : nx.dir == "RIGHT" ? ATCIcon("right") + " 우회전" : ATCIcon("straight") + " 직진"
            s += "<span class=\"ty\">다음: " + dirS + " → " + (nx.onto ?? "") + " · " + jsNumberString(Swift.max(0, jsRound(nx.s - TaxiGuide.s))) + "m</span>"
        } else if h != nil { s += "<span class=\"tr\">정지선까지 " + jsNumberString(jsRound(left)) + "m</span>" } else { s += "목적지까지 " + jsNumberString(jsRound(left)) + "m" }
        s += " · 남은 " + (left >= 1000 ? toFixed(left / 1000, 2) + "km" : jsNumberString(jsRound(left)) + "m")
        if TaxiGuide.off { s += "<br><span class=\"tw\">" + ATCIcon("warn") + " 경로 이탈 " + jsNumberString(jsRound(TaxiGuide.lat)) + "m — Request taxi route revision</span>" }
        if TaxiGuide.stopped { s += "<br><span class=\"tr\">" + ATCIcon("stop") + " HOLD SHORT — TOWER 교신 대기</span>" }
        el.className = "show"; el.innerHTML = s
    }
}
let UIX = UIXT()

/* ---------------- ATC 연동 ---------------- */
func atc03_init() {
    if !ATCManager.controllers.isEmpty { /* window.ATCManager 존재 */ }
    let ok = buildAll()
    // 1) TAXI/TAXI_IN 응답 시 경로 계산
    let _respond = A.respond
    A.respond = { type, prev, r in
        if (type == "TAXI" || type == "TAXI_IN" || type == "TAXI_REVISE") && TaxiwayRouter.supported(T.airport) {
            let again = ATCLogic.check(type == "TAXI_REVISE" ? "TAXI_REVISE" : type, prev)
            if !again.ok && again.reason != "standby" { if T.state.hasSuffix("_REQUESTED") { ATCLogic.forceState(prev) }; A.atc(again.atc ?? "Unable.", nil); return }
            var rw: String? = nil, gate: String? = nil; var res: Route
            if type == "TAXI_IN" {
                let g = tgGate(); gate = g != nil && g!.i == T.airport ? g!.n : nil
                if gate == nil { let free = TAXI_NODES.filter { $0.type == "gate" && $0.ap == T.airport }; gate = !free.isEmpty ? free[0].gate : nil }
                res = TaxiGuide.plan("ARR", nil, gate)
            } else {
                rw = type == "TAXI_REVISE" && T.clearance?.runway != nil && !T.clearance!.runway!.isEmpty ? T.clearance!.runway! : RWY_DEP()
                res = TaxiGuide.plan("DEP", rw, nil)
            }
            if !res.ok {
                if type == "TAXI" { ATCLogic.forceState(prev) }
                A.atc("unable taxi clearance, " + (res.code == "OFF_NETWORK" ? "say position, you are not on a taxiway." : "no valid taxi route."), nil); A.sys("경로 계산 실패: " + res.code + " — " + res.message); return
            }
            let via = TaxiGuide.phrase(res), ent = res.entry; let p: ATCPending
            if type == "TAXI_IN" {
                p = ATCPending(type); p.next = "GROUND"; p.gate = gate; p.route = res; p.text = "taxi to gate " + (gate ?? "undefined") + via + "."; p.rb = "Taxi to gate " + (gate ?? "undefined") + via
            } else {
                p = ATCPending(type == "TAXI_REVISE" ? "TAXI_REVISE" : "TAXI"); p.next = type == "TAXI" ? "TAXI_CLEARED" : nil; p.runway = rw; p.route = res
                p.text = (type == "TAXI_REVISE" ? "new route, " : "") + "taxi to holding point " + (ent?.conn ?? "") + " runway " + (rw ?? "") + via + ". Hold short of runway " + (rw ?? "") + "."
                p.rb = "Taxi to holding point " + (ent?.conn ?? "") + " runway " + (rw ?? "") + via + ", hold short runway " + (rw ?? "")
            }
            p.station = T.station; p.t = dateNow(); T.pending = p; A.atc(p.text, nil); A.emit("clearance", ["pending": p]); return
        }
        if type == "TAXI_REVISE" { A.atc("unable route revision, taxiway data not available at this airport.", nil); return }
        _respond(type, prev, r)
    }
    // 2) 복창 후에만 경로 표시
    let _readback = A.readback
    A.readback = { tx in
        let c = T.pending; let res = _readback(tx)
        if res.ok, let c = c, let route = c.route {
            TaxiGuide.activate(route); if let cl = T.clearance { cl.route = route }
            if c.type == "TAXI_REVISE" { A.sys("택싱 경로 교체 완료") }
            A.sys("경로 표시: " + (route.via.isEmpty ? "—" : route.via.joined(separator: " → ")) + " · " + jsNumberString(jsRound(route.length)) + "m")
        }
        return res
    }
    // 3) 경로 재지정 요청 (택싱 중) — GROUND 담당
    ATCController.HANDLES["GROUND"]!.append("TAXI_REVISE"); A.controllers["GROUND"]!.handles = ATCController.HANDLES["GROUND"]!
    let _check = ATCLogic.check
    ATCLogic.check = { type, sOv in
        if type != "TAXI_REVISE" { return _check(type, sOv) }
        _ = _check("FREQ_CHANGE", nil)
        if !T.on || !AC_OK() { return ATCCheck(ok: false, reason: "off") }
        if ATCLogic.connection() != "OK" { return ATCCheck(ok: false, reason: "no response", silent: true) }
        if T.busy { return ATCCheck(ok: false, reason: "standby", atc: "Station calling, standby.") }
        if T.station != "GROUND" { return ATCCheck(ok: false, atc: "Contact ground for taxi instructions.") }
        let s = sOv ?? T.state; if !["TAXI_CLEARED", "TAXIING"].contains(s) { return ATCCheck(ok: false, atc: "Unable route revision in current phase.") }
        if st.air { return ATCCheck(ok: false, atc: "Unable.") }; return ATCCheck(ok: true)
    }
    let _acts = ATCLogic.actions
    ATCLogic.actions = {
        var L = _acts()
        if T.on && T.station == "GROUND" && ["TAXI_CLEARED", "TAXIING"].contains(T.state) && AC_OK() && !st.air { L.insert(ATCAction(type: "TAXI_REVISE", label: "Request taxi route revision", why: nil, rb: TaxiGuide.off), at: T.pending != nil ? 1 : 0) }
        return L
    }
    let _req = A.request
    A.request = { type, opt in
        if type == "TAXI_REVISE" && (opt?["text"] as? String ?? "").isEmpty && T.on && ATCLogic.connection() == "OK" && !T.busy { A.pilot("Request taxi route revision") }
        return _req(type, opt)
    }
    // 4) 관제/비행 상태 변화에 맞춰 경로 정리
    A.on("state") { d in
        let s = d["state"] as? String ?? ""
        if ["AIRBORNE", "PARKED", "TAKEOFF_CLEARED"].contains(s) && TaxiGuide.route != nil && s != "TAKEOFF_CLEARED" { TaxiGuide.clear(s == "PARKED" ? "주기" : "이륙") }
    }
    A.on("power") { d in if (d["on"] as? Bool) != true { TaxiGuide.clear("ATC OFF") } }
    let _sync = A.sync
    A.sync = { f in let was = A._st; _sync(f); if A._st !== was { TaxiGuide.clear() } }
    UIX.initU(); A.on("state") { _ in UIX.render() }
    taxiGuideFrame = { TaxiGuide.frame() }
    var msg = "FAILED"
    if ok > 0 {
        let names: String = NET.aps.sorted().map { (i: Int) -> String in RW[i].sn }.joined(separator: ",")
        msg = names + " · " + String(TAXI_NODES.count) + " nodes / " + String(TAXI_EDGES.count) + " edges"
    }
    print("[TAXI] networks", msg)
}
