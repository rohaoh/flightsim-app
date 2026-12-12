// ext/87-net-migrate.js 의 dump()/put() 대응: 자바스크립트의 객체 반사(Object.keys / o[k]=v) 대신 필드별로 풀어 쓴 접근자.
// (Tools 로 FlightState / AutoPilot / Ctl / LEDT 의 var 선언에서 생성. 해당 클래스에 필드가 바뀌면 다시 생성할 것)
import Foundation

private func mgD(_ v: Any?) -> Double? { if let n = v as? NSNumber { return n.doubleValue }; return nil }

func migDumpFS(_ o: FlightState) -> [String: Any] {
    var r: [String: Any] = [:]
    if o.td.count < 80 && o.td.allSatisfy({ $0.isFinite }) { r["td"] = o.td }
    if o.roll.isFinite { r["roll"] = o.roll }
    if o.fuel.isFinite { r["fuel"] = o.fuel }
    r["fsys"] = o.fsys
    if o.pax.isFinite { r["pax"] = o.pax }
    if o.bd.isFinite { r["bd"] = o.bd }
    if o.bn.isFinite { r["bn"] = o.bn }
    if o.fp.isFinite { r["fp"] = o.fp }
    if o.spl.isFinite { r["spl"] = o.spl }
    if o.sp.isFinite { r["sp"] = o.sp }
    if o.rev.isFinite { r["rev"] = o.rev }
    if o.trim.isFinite { r["trim"] = o.trim }
    if o.ias.isFinite { r["ias"] = o.ias }
    if o.v.x.isFinite && o.v.y.isFinite && o.v.z.isFinite { r["v"] = ["_v": 1, "x": o.v.x, "y": o.v.y, "z": o.v.z] as [String: Any] }
    if o.thr.isFinite { r["thr"] = o.thr }
    if o.flap.isFinite { r["flap"] = o.flap }
    if o.gt.isFinite { r["gt"] = o.gt }
    if o.gd.isFinite { r["gd"] = o.gd }
    if o.brake.isFinite { r["brake"] = o.brake }
    if o.n1.count < 80 && o.n1.allSatisfy({ $0.isFinite }) { r["n1"] = o.n1 }
    if o.fire.count < 80 && o.fire.allSatisfy({ $0.isFinite }) { r["fire"] = o.fire }
    if o.cut.count < 80 && o.cut.allSatisfy({ $0.isFinite }) { r["cut"] = o.cut }
    if o.edead.count < 80 && o.edead.allSatisfy({ $0.isFinite }) { r["edead"] = o.edead }
    if o.bot.count < 80 && o.bot.allSatisfy({ $0.isFinite }) { r["bot"] = o.bot }
    if o.ft.count < 80 && o.ft.allSatisfy({ $0.isFinite }) { r["ft"] = o.ft }
    if o.wing.count < 80 && o.wing.allSatisfy({ $0.isFinite }) { r["wing"] = o.wing }
    if o.gT.isFinite { r["gT"] = o.gT }
    if o.gl.isFinite { r["gl"] = o.gl }
    if o.gv.isFinite { r["gv"] = o.gv }
    if o.tail.isFinite { r["tail"] = o.tail }
    r["dead"] = o.dead
    r["ej"] = o.ej
    r["air"] = o.air
    if o.assist.isFinite { r["assist"] = o.assist }
    if o.ejArm.isFinite { r["ejArm"] = o.ejArm }
    if let v = o.ps { if v.isFinite { r["ps"] = v } }
    if o.sa.isFinite { r["sa"] = o.sa }
    r["stall"] = o.stall
    if o.wp.isFinite { r["wp"] = o.wp }
    if o.wr.isFinite { r["wr"] = o.wr }
    if o.wy.isFinite { r["wy"] = o.wy }
    if o.hasTO.isFinite { r["hasTO"] = o.hasTO }
    if o.maxAlt.isFinite { r["maxAlt"] = o.maxAlt }
    if o.sink.isFinite { r["sink"] = o.sink }
    if Double(o.tgt).isFinite { r["tgt"] = Double(o.tgt) }
    if let v = o.dep { if Double(v).isFinite { r["dep"] = Double(v) } }
    if let v = o.hnd { if v.count < 80 && v.allSatisfy({ $0.isFinite }) { r["hnd"] = v } }
    if let v = o.man { if v.count < 80 && v.allSatisfy({ $0.isFinite }) { r["man"] = v } }
    if let v = o.asT { if v.isFinite { r["asT"] = v } }
    if o.paxH.isFinite { r["paxH"] = o.paxH }
    if o.wd.isFinite { r["wd"] = o.wd }
    if o.paxW.isFinite { r["paxW"] = o.paxW }
    if o.bw.isFinite { r["bw"] = o.bw }
    if o.bok.isFinite { r["bok"] = o.bok }
    if o.bh.isFinite { r["bh"] = o.bh }
    if o.sinkW.isFinite { r["sinkW"] = o.sinkW }
    if let v = o.hitC { if v.isFinite { r["hitC"] = v } }
    if o.gF.isFinite { r["gF"] = o.gF }
    if o.ts.isFinite { r["ts"] = o.ts }
    if o.flapBad.isFinite { r["flapBad"] = o.flapBad }
    if o.trT.isFinite { r["trT"] = o.trT }
    if o.puT.isFinite { r["puT"] = o.puT }
    if o.hitF.isFinite { r["hitF"] = o.hitF }
    if o._lAuto.isFinite { r["_lAuto"] = o._lAuto }
    if o.turb.isFinite { r["turb"] = o.turb }
    if let v = o.ngd { if v.isFinite { r["ngd"] = v } }
    if o.pa.isFinite { r["pa"] = o.pa }
    if o.fcA.isFinite { r["fcA"] = o.fcA }
    return r
}
func migPutFS(_ o: FlightState, _ d: [String: Any]) {
    if let a = d["td"] as? [Any] { var i = 0; while i < o.td.count && i < a.count { if let x = mgD(a[i]) { o.td[i] = x }; i += 1 } }
    if let x = mgD(d["roll"]) { o.roll = x }
    if let x = mgD(d["fuel"]) { o.fuel = x }
    if let x = d["fsys"] as? Bool { o.fsys = x }
    if let x = mgD(d["pax"]) { o.pax = x }
    if let x = mgD(d["bd"]) { o.bd = x }
    if let x = mgD(d["bn"]) { o.bn = x }
    if let x = mgD(d["fp"]) { o.fp = x }
    if let x = mgD(d["spl"]) { o.spl = x }
    if let x = mgD(d["sp"]) { o.sp = x }
    if let x = mgD(d["rev"]) { o.rev = x }
    if let x = mgD(d["trim"]) { o.trim = x }
    if let x = mgD(d["ias"]) { o.ias = x }
    if let m = d["v"] as? [String: Any], m["_v"] != nil, let x = mgD(m["x"]), let y = mgD(m["y"]), let z = mgD(m["z"]) { o.v.set(x, y, z) }
    if let x = mgD(d["thr"]) { o.thr = x }
    if let x = mgD(d["flap"]) { o.flap = x }
    if let x = mgD(d["gt"]) { o.gt = x }
    if let x = mgD(d["gd"]) { o.gd = x }
    if let x = mgD(d["brake"]) { o.brake = x }
    if let a = d["n1"] as? [Any] { var i = 0; while i < o.n1.count && i < a.count { if let x = mgD(a[i]) { o.n1[i] = x }; i += 1 } }
    if let a = d["fire"] as? [Any] { var i = 0; while i < o.fire.count && i < a.count { if let x = mgD(a[i]) { o.fire[i] = x }; i += 1 } }
    if let a = d["cut"] as? [Any] { var i = 0; while i < o.cut.count && i < a.count { if let x = mgD(a[i]) { o.cut[i] = x }; i += 1 } }
    if let a = d["edead"] as? [Any] { var i = 0; while i < o.edead.count && i < a.count { if let x = mgD(a[i]) { o.edead[i] = x }; i += 1 } }
    if let a = d["bot"] as? [Any] { var i = 0; while i < o.bot.count && i < a.count { if let x = mgD(a[i]) { o.bot[i] = x }; i += 1 } }
    if let a = d["ft"] as? [Any] { var i = 0; while i < o.ft.count && i < a.count { if let x = mgD(a[i]) { o.ft[i] = x }; i += 1 } }
    if let a = d["wing"] as? [Any] { var i = 0; while i < o.wing.count && i < a.count { if let x = mgD(a[i]) { o.wing[i] = x }; i += 1 } }
    if let x = mgD(d["gT"]) { o.gT = x }
    if let x = mgD(d["gl"]) { o.gl = x }
    if let x = mgD(d["gv"]) { o.gv = x }
    if let x = mgD(d["tail"]) { o.tail = x }
    if let x = d["dead"] as? Bool { o.dead = x }
    if let x = d["ej"] as? Bool { o.ej = x }
    if let x = d["air"] as? Bool { o.air = x }
    if let x = mgD(d["assist"]) { o.assist = x }
    if let x = mgD(d["ejArm"]) { o.ejArm = x }
    if o.ps != nil, let x = mgD(d["ps"]) { o.ps = x }
    if let x = mgD(d["sa"]) { o.sa = x }
    if let x = d["stall"] as? Bool { o.stall = x }
    if let x = mgD(d["wp"]) { o.wp = x }
    if let x = mgD(d["wr"]) { o.wr = x }
    if let x = mgD(d["wy"]) { o.wy = x }
    if let x = mgD(d["hasTO"]) { o.hasTO = x }
    if let x = mgD(d["maxAlt"]) { o.maxAlt = x }
    if let x = mgD(d["sink"]) { o.sink = x }
    if let x = mgD(d["tgt"]) { o.tgt = Int(x) }
    if o.dep != nil, let x = mgD(d["dep"]) { o.dep = Int(x) }
    if o.hnd != nil, let a = d["hnd"] as? [Any] { var i = 0; while i < o.hnd!.count && i < a.count { if let x = mgD(a[i]) { o.hnd![i] = x }; i += 1 } }
    if o.man != nil, let a = d["man"] as? [Any] { var i = 0; while i < o.man!.count && i < a.count { if let x = mgD(a[i]) { o.man![i] = x }; i += 1 } }
    if o.asT != nil, let x = mgD(d["asT"]) { o.asT = x }
    if let x = mgD(d["paxH"]) { o.paxH = x }
    if let x = mgD(d["wd"]) { o.wd = x }
    if let x = mgD(d["paxW"]) { o.paxW = x }
    if let x = mgD(d["bw"]) { o.bw = x }
    if let x = mgD(d["bok"]) { o.bok = x }
    if let x = mgD(d["bh"]) { o.bh = x }
    if let x = mgD(d["sinkW"]) { o.sinkW = x }
    if o.hitC != nil, let x = mgD(d["hitC"]) { o.hitC = x }
    if let x = mgD(d["gF"]) { o.gF = x }
    if let x = mgD(d["ts"]) { o.ts = x }
    if let x = mgD(d["flapBad"]) { o.flapBad = x }
    if let x = mgD(d["trT"]) { o.trT = x }
    if let x = mgD(d["puT"]) { o.puT = x }
    if let x = mgD(d["hitF"]) { o.hitF = x }
    if let x = mgD(d["_lAuto"]) { o._lAuto = x }
    if let x = mgD(d["turb"]) { o.turb = x }
    if o.ngd != nil, let x = mgD(d["ngd"]) { o.ngd = x }
    if let x = mgD(d["pa"]) { o.pa = x }
    if let x = mgD(d["fcA"]) { o.fcA = x }
}

func migDumpAP(_ o: AutoPilot) -> [String: Any] {
    var r: [String: Any] = [:]
    if o.appr.isFinite { r["appr"] = o.appr }
    if o.vs.isFinite { r["vs"] = o.vs }
    if o.on.isFinite { r["on"] = o.on }
    if o.altT.isFinite { r["altT"] = o.altT }
    if o.hdgT.isFinite { r["hdgT"] = o.hdgT }
    if o.spdT.isFinite { r["spdT"] = o.spdT }
    if o.i.isFinite { r["i"] = o.i }
    if o.nav.isFinite { r["nav"] = o.nav }
    if o.taOn.isFinite { r["taOn"] = o.taOn }
    if let v = o.taH { if v.isFinite { r["taH"] = v } }
    if o.gy.isFinite { r["gy"] = o.gy }
    if o.xi.isFinite { r["xi"] = o.xi }
    if o.gi.isFinite { r["gi"] = o.gi }
    if o.vsOn.isFinite { r["vsOn"] = o.vsOn }
    if o.exp.isFinite { r["exp"] = o.exp }
    if o.ch.isFinite { r["ch"] = o.ch }
    if o.vsSel.isFinite { r["vsSel"] = o.vsSel }
    if o.navArm.isFinite { r["navArm"] = o.navArm }
    if o.noAt.isFinite { r["noAt"] = o.noAt }
    if let v = o.cap { if v.isFinite { r["cap"] = v } }
    if let v = o.vc { if v.isFinite { r["vc"] = v } }
    if o.gaN.isFinite { r["gaN"] = o.gaN }
    if o.hr.isFinite { r["hr"] = o.hr }
    if let v = o.taHT { if v.isFinite { r["taHT"] = v } }
    if o.split.isFinite { r["split"] = o.split }
    if o.ky.isFinite { r["ky"] = o.ky }
    if let v = o.hp { if v.isFinite { r["hp"] = v } }
    if o.vct.isFinite { r["vct"] = o.vct }
    if o.rt.isFinite { r["rt"] = o.rt }
    if o.lt.isFinite { r["lt"] = o.lt }
    if o.hpt.isFinite { r["hpt"] = o.hpt }
    return r
}
func migPutAP(_ o: AutoPilot, _ d: [String: Any]) {
    if let x = mgD(d["appr"]) { o.appr = x }
    if let x = mgD(d["vs"]) { o.vs = x }
    if let x = mgD(d["on"]) { o.on = x }
    if let x = mgD(d["altT"]) { o.altT = x }
    if let x = mgD(d["hdgT"]) { o.hdgT = x }
    if let x = mgD(d["spdT"]) { o.spdT = x }
    if let x = mgD(d["i"]) { o.i = x }
    if let x = mgD(d["nav"]) { o.nav = x }
    if let x = mgD(d["taOn"]) { o.taOn = x }
    if o.taH != nil, let x = mgD(d["taH"]) { o.taH = x }
    if let x = mgD(d["gy"]) { o.gy = x }
    if let x = mgD(d["xi"]) { o.xi = x }
    if let x = mgD(d["gi"]) { o.gi = x }
    if let x = mgD(d["vsOn"]) { o.vsOn = x }
    if let x = mgD(d["exp"]) { o.exp = x }
    if let x = mgD(d["ch"]) { o.ch = x }
    if let x = mgD(d["vsSel"]) { o.vsSel = x }
    if let x = mgD(d["navArm"]) { o.navArm = x }
    if let x = mgD(d["noAt"]) { o.noAt = x }
    if o.cap != nil, let x = mgD(d["cap"]) { o.cap = x }
    if o.vc != nil, let x = mgD(d["vc"]) { o.vc = x }
    if let x = mgD(d["gaN"]) { o.gaN = x }
    if let x = mgD(d["hr"]) { o.hr = x }
    if o.taHT != nil, let x = mgD(d["taHT"]) { o.taHT = x }
    if let x = mgD(d["split"]) { o.split = x }
    if let x = mgD(d["ky"]) { o.ky = x }
    if o.hp != nil, let x = mgD(d["hp"]) { o.hp = x }
    if let x = mgD(d["vct"]) { o.vct = x }
    if let x = mgD(d["rt"]) { o.rt = x }
    if let x = mgD(d["lt"]) { o.lt = x }
    if let x = mgD(d["hpt"]) { o.hpt = x }
}

func migDumpCT(_ o: Ctl) -> [String: Any] {
    var r: [String: Any] = [:]
    if o.p.isFinite { r["p"] = o.p }
    if o.r.isFinite { r["r"] = o.r }
    if o.y.isFinite { r["y"] = o.y }
    return r
}
func migPutCT(_ o: Ctl, _ d: [String: Any]) {
    if let x = mgD(d["p"]) { o.p = x }
    if let x = mgD(d["r"]) { o.r = x }
    if let x = mgD(d["y"]) { o.y = x }
}

func migDumpLD(_ o: LEDT) -> [String: Any] {
    var r: [String: Any] = [:]
    if o.fuel.isFinite { r["fuel"] = o.fuel }
    if o.fee.isFinite { r["fee"] = o.fee }
    if o.gate.isFinite { r["gate"] = o.gate }
    if o.svc.isFinite { r["svc"] = o.svc }
    if o.ops.isFinite { r["ops"] = o.ops }
    if o.bonus.isFinite { r["bonus"] = o.bonus }
    return r
}
func migPutLD(_ o: LEDT, _ d: [String: Any]) {
    if let x = mgD(d["fuel"]) { o.fuel = x }
    if let x = mgD(d["fee"]) { o.fee = x }
    if let x = mgD(d["gate"]) { o.gate = x }
    if let x = mgD(d["svc"]) { o.svc = x }
    if let x = mgD(d["ops"]) { o.ops = x }
    if let x = mgD(d["bonus"]) { o.bonus = x }
}
