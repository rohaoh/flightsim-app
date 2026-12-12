// 계산된 속성(PropMap)을 레이아웃/그리기가 쓰는 타입 있는 Style 로 바꾼다. 기본(UA) 스타일시트 포함.
import Foundation

let UA_CSS = """
html{display:block}
body{display:block;margin:8px}
div,section,nav,p,h1,h2,h3,h4,h5,h6,ul,ol,li,details,summary,pre,form,header,footer,main,article,aside,figure,blockquote,table,tbody,thead,tfoot,caption{display:block}
head,style,script,link,meta,title,template,option,datalist,audio,source{display:none}
li{display:list-item}
tr{display:flex;flex-direction:row}
td,th{display:block;flex:1 1 0;padding:1px}
p{margin:1em 0}
h1{font-size:2em;margin:.67em 0;font-weight:bold}
h2{font-size:1.5em;margin:.83em 0;font-weight:bold}
h3{font-size:1.17em;margin:1em 0;font-weight:bold}
h4{font-size:1em;margin:1.33em 0;font-weight:bold}
h5{font-size:.83em;margin:1.67em 0;font-weight:bold}
h6{font-size:.67em;margin:2.33em 0;font-weight:bold}
ul,ol{margin:1em 0;padding-left:40px}
b,strong,th{font-weight:bold}
i,em{font-style:italic}
small{font-size:.8333em}
u,ins{text-decoration:underline}
code,pre,kbd,samp{font-family:monospace}
pre{white-space:pre;margin:1em 0}
a{color:#0000ee;text-decoration:underline}
hr{display:block;margin:.5em 0;border:1px inset #9a9a9a}
button,input,select,textarea{display:inline-block;font-size:13.3333px;font-family:system-ui,sans-serif;color:#000;text-align:center;padding:1px 6px;border:2px outset #767676;background-color:#efefef;box-sizing:border-box}
input,textarea{text-align:left;background-color:#fff;padding:1px 2px;border:2px inset #767676}
select{text-align:left}
input[type=range]{padding:0;border:0;background-color:transparent;height:16px;width:129px}
input[type=checkbox],input[type=radio]{padding:0;border:0;background-color:transparent;width:13px;height:13px;margin:3px 3px 3px 4px}
textarea{white-space:pre-wrap;width:180px;height:40px}
canvas,img,svg,video{display:inline-block}
details>summary{display:block}
br{display:inline}
"""

/// 길이 값 (auto / px / % / % 가 섞인 calc)
enum Len: Equatable {
    case auto
    case px(Double)
    case pct(Double)
    case calc(String)
    var isAuto: Bool { if case .auto = self { return true }; return false }
    func resolve(_ base: Double?, _ ctx: LenCtx) -> Double? {
        switch self {
        case .auto: return nil
        case .px(let v): return v
        case .pct(let p): if let b = base { return p / 100 * b }; return nil
        case .calc(let s): var c = ctx; c.percentBase = base; return CSSLen.parse(s, c)
        }
    }
    var hasPct: Bool { switch self { case .pct, .calc: return true; default: return false } }
}

enum CSSDisplay { case none, block, inline, inlineBlock, flex, inlineFlex, grid, inlineGrid, listItem, contents }
enum CSSPosition { case staticP, relative, absolute, fixed, sticky }

struct Edge { var t = 0.0, r = 0.0, b = 0.0, l = 0.0 }
struct BorderSide { var w = 0.0; var style = "none"; var color = CSSColor.black }

struct BGLayer {
    var image: String            // none / url(...) / gradient 원문
    var pos: String, size: String, repeat_: String
}

struct Style {
    var p: PropMap = [:]
    var display = CSSDisplay.inline
    var position = CSSPosition.staticP
    var fontSize = 16.0
    var fontFamily = "system-ui", fontWeight = 400.0, fontItalic = false
    var color = CSSColor.black
    var lineHeight: Double? = nil           // px (nil = normal)
    var letterSpacing = 0.0
    var textAlign = "start"
    var whiteSpace = "normal"
    var opacity = 1.0
    var visibility = true
    var overflowX = "visible", overflowY = "visible"
    var zIndex: Int? = nil
    var boxSizingBorder = false
    var margin = Edge(), padding = Edge()
    var marginAuto = (t: false, r: false, b: false, l: false)
    var border = (t: BorderSide(), r: BorderSide(), b: BorderSide(), l: BorderSide())
    var radius = (tl: 0.0, tr: 0.0, br: 0.0, bl: 0.0)
    var bg = CSSColor.transparent
    var bgLayers: [BGLayer] = []
    var bgClipText = false       // background-clip:text (배경을 글자 모양으로만 칠한다)
    var width = Len.auto, height = Len.auto, minW = Len.auto, minH = Len.auto, maxW = Len.auto, maxH = Len.auto
    var top = Len.auto, right = Len.auto, bottom = Len.auto, left = Len.auto
    var shadows: [CSSShadow] = []
    var textShadows: [CSSShadow] = []
    var pointerEvents = true
    var cursor = "auto"
    var ctx = LenCtx()

    // 변환
    var tx = Len.px(0), ty = Len.px(0), sx = 1.0, sy = 1.0, rot = 0.0   // translate(len), scale, rotate(deg 라디안 아님)
    var hasTransform = false
    var originX = 0.5, originY = 0.5

    // flex
    var flexDir = "row", flexWrap = "nowrap", justify = "flex-start", alignItems = "stretch", alignContent = "stretch", alignSelf = "auto"
    var grow = 0.0, shrink = 1.0, basis = Len.auto
    var rowGap = 0.0, colGap = 0.0
    var order = 0
    var aspect: Double? = nil
    // grid
    var gridCols = "", gridRows = "", gridFlow = "row", gridAutoCols = "auto", gridAutoRows = "auto"
    var gcStart = "auto", gcEnd = "auto", grStart = "auto", grEnd = "auto"
    var justifyItems = "stretch", justifySelf = "auto"

    var outline = BorderSide(), outlineOffset = 0.0
    var textDecoUnderline = false
    var textOverflowEllipsis = false
    var textTransform = "none"
    var filterStr = "", backdropStr = "", floatSide = "none"
    var wordBreakAll = false
    var verticalAlign = "baseline"
    var objectFit = "fill"
    var listStyleNone = false
    var fill = "", stroke = "", strokeWidth = 1.0
    var animation = "", transition = ""
    var contentStr: String? = nil
    var maskStr = ""

    // 헬퍼
    func len(_ s: String?, base: Double?) -> Double? { guard let s = s else { return nil }; var c = ctx; c.percentBase = base; return CSSLen.parse(s, c) }
}

enum StyleBuilder {
    static func parseLen(_ v: String?) -> Len {
        guard let v0 = v?.trimmingCharacters(in: .whitespaces), !v0.isEmpty, v0 != "auto", v0 != "none", v0 != "normal" else { return .auto }
        if v0.hasSuffix("%"), Double(v0.dropLast()) != nil { return .pct(Double(v0.dropLast())!) }
        if v0.contains("%") { return .calc(v0) }
        return .calc(v0)   // 단위 해석은 resolve 에서 (em/vw 등)
    }
    static func fontSizeKeyword(_ v: String, parent: Double, _ c: LenCtx) -> Double? {
        switch v {
        case "xx-small": return 9; case "x-small": return 10; case "small": return 13; case "medium": return 16; case "large": return 18; case "x-large": return 24; case "xx-large": return 32
        case "smaller": return parent / 1.2; case "larger": return parent * 1.2
        default:
            var cc = c; cc.em = parent; cc.percentBase = parent
            return CSSLen.parse(v, cc)
        }
    }
    static func weight(_ v: String) -> Double { switch v { case "normal": return 400; case "bold": return 700; case "bolder": return 800; case "lighter": return 300; default: return Double(v) ?? 400 } }

    static func build(_ p: PropMap, parent: Style?, vw: Double, vh: Double, rem: Double, sa: Double, sb: Double, sl: Double, sr: Double) -> Style {
        var s = Style(); s.p = p
        var c = LenCtx(); c.vw = vw; c.vh = vh; c.rem = rem; c.sa = sa; c.sb = sb; c.sl = sl; c.sr = sr
        let pfs = parent?.fontSize ?? 16
        c.em = pfs
        // 글꼴 크기
        if let fs = p["font-size"] { s.fontSize = fontSizeKeyword(fs.trimmingCharacters(in: .whitespaces), parent: pfs, c) ?? pfs } else { s.fontSize = pfs }
        c.em = s.fontSize
        s.ctx = c
        s.fontFamily = p["font-family"] ?? "system-ui"
        s.fontWeight = weight(p["font-weight"] ?? "400")
        s.fontItalic = (p["font-style"] ?? "normal") != "normal"
        s.color = resolveColor(p["color"], current: parent?.color ?? .black) ?? (parent?.color ?? .black)
        if let lh = p["line-height"], lh != "normal" {
            if let n = Double(lh) { s.lineHeight = n * s.fontSize }
            else if lh.hasSuffix("%"), let n = Double(lh.dropLast()) { s.lineHeight = n / 100 * s.fontSize }
            else { var cc = c; cc.percentBase = s.fontSize; s.lineHeight = CSSLen.parse(lh, cc) }
        }
        if let ls = p["letter-spacing"], ls != "normal" { s.letterSpacing = CSSLen.parse(ls, c) ?? 0 }
        s.textAlign = p["text-align"] ?? "start"
        s.whiteSpace = p["white-space"] ?? "normal"
        s.opacity = Double(p["opacity"] ?? "1") ?? 1
        s.visibility = (p["visibility"] ?? "visible") != "hidden"
        s.overflowX = p["overflow-x"] ?? "visible"; s.overflowY = p["overflow-y"] ?? "visible"
        if let z = p["z-index"], let zi = Int(z) { s.zIndex = zi }
        s.boxSizingBorder = (p["box-sizing"] ?? "content-box") == "border-box"
        s.pointerEvents = (p["pointer-events"] ?? "auto") != "none"
        s.cursor = p["cursor"] ?? "auto"
        s.verticalAlign = p["vertical-align"] ?? "baseline"
        // display
        let d = (p["display"] ?? "inline").trimmingCharacters(in: .whitespaces)
        switch d {
        case "none": s.display = .none; case "block": s.display = .block; case "inline": s.display = .inline
        case "inline-block": s.display = .inlineBlock; case "flex": s.display = .flex; case "inline-flex": s.display = .inlineFlex
        case "grid": s.display = .grid; case "inline-grid": s.display = .inlineGrid; case "list-item": s.display = .listItem; case "contents": s.display = .contents
        default: s.display = .inline
        }
        switch p["position"] ?? "static" { case "relative": s.position = .relative; case "absolute": s.position = .absolute; case "fixed": s.position = .fixed; case "sticky": s.position = .sticky; default: s.position = .staticP }
        // 박스
        func lenPx(_ k: String) -> Double { return s.len(p[k], base: nil) ?? 0 }
        func edgeLen(_ k: String) -> (Double, Bool) { if let v = p[k] { if v.trimmingCharacters(in: .whitespaces) == "auto" { return (0, true) } ; return (s.len(v, base: nil) ?? 0, false) }; return (0, false) }
        // 퍼센트 여백/패딩은 레이아웃에서 쓰기엔 복잡하므로 px 로만 처리 (calc 안 % 는 0)
        (s.margin.t, s.marginAuto.t) = edgeLen("margin-top"); (s.margin.r, s.marginAuto.r) = edgeLen("margin-right")
        (s.margin.b, s.marginAuto.b) = edgeLen("margin-bottom"); (s.margin.l, s.marginAuto.l) = edgeLen("margin-left")
        s.padding = Edge(t: lenPx("padding-top"), r: lenPx("padding-right"), b: lenPx("padding-bottom"), l: lenPx("padding-left"))
        func side(_ n: String) -> BorderSide {
            var b = BorderSide(); b.style = p["border-\(n)-style"] ?? "none"
            if b.style == "none" || b.style == "hidden" { b.w = 0; return b }
            if let w = p["border-\(n)-width"] { switch w { case "thin": b.w = 1; case "medium": b.w = 3; case "thick": b.w = 5; default: b.w = s.len(w, base: nil) ?? 0 } } else { b.w = 3 }
            b.color = resolveColor(p["border-\(n)-color"], current: s.color) ?? s.color
            return b
        }
        s.border = (side("top"), side("right"), side("bottom"), side("left"))
        s.outline = { var b = BorderSide(); b.style = p["outline-style"] ?? "none"; if b.style != "none" { if let w = p["outline-width"] { b.w = (w == "medium" ? 3 : (s.len(w, base: nil) ?? 0)) } else { b.w = 3 }; b.color = resolveColor(p["outline-color"], current: s.color) ?? s.color } else { b.w = 0 }; return b }()
        s.outlineOffset = lenPx("outline-offset")
        func rad(_ n: String) -> Double { return s.len(p["border-\(n)-radius"]?.components(separatedBy: " ").first, base: nil) ?? 0 }
        s.radius = (rad("top-left"), rad("top-right"), rad("bottom-right"), rad("bottom-left"))
        s.bg = resolveColor(p["background-color"], current: s.color) ?? .transparent
        s.bgClipText = p["background-clip"] == "text"
        let imgs = cssSplit(p["background-image"] ?? "none", ","), poss = cssSplit(p["background-position"] ?? "", ","), sizes = cssSplit(p["background-size"] ?? "", ","), reps = cssSplit(p["background-repeat"] ?? "", ",")
        for (i, im) in imgs.enumerated() where im != "none" && !im.isEmpty {
            s.bgLayers.append(BGLayer(image: im, pos: i < poss.count ? poss[i] : "0% 0%", size: i < sizes.count ? sizes[i] : "auto", repeat_: i < reps.count ? reps[i] : "repeat"))
        }
        s.width = parseLen(p["width"]); s.height = parseLen(p["height"]); s.minW = parseLen(p["min-width"]); s.minH = parseLen(p["min-height"])
        s.maxW = parseLen(p["max-width"]); s.maxH = parseLen(p["max-height"])
        s.top = parseLen(p["top"]); s.right = parseLen(p["right"]); s.bottom = parseLen(p["bottom"]); s.left = parseLen(p["left"])
        s.shadows = parseShadows(p["box-shadow"], s)
        s.textShadows = parseShadows(p["text-shadow"], s)
        // 변환
        if let t = p["transform"], t != "none" { parseTransform(t, &s) }
        if let o = p["transform-origin"] { let q = cssSplit(o, " "); func f(_ t: String, _ horiz: Bool) -> Double { switch t { case "left", "top": return 0; case "right", "bottom": return 1; case "center": return 0.5; default: if t.hasSuffix("%") { return (Double(t.dropLast()) ?? 50) / 100 }; return 0.5 } }; s.originX = q.count > 0 ? f(q[0], true) : 0.5; s.originY = q.count > 1 ? f(q[1], false) : 0.5 }
        // flex
        s.flexDir = p["flex-direction"] ?? "row"; s.flexWrap = p["flex-wrap"] ?? "nowrap"; s.justify = p["justify-content"] ?? "flex-start"
        s.alignItems = p["align-items"] ?? "stretch"; s.alignContent = p["align-content"] ?? "stretch"; s.alignSelf = p["align-self"] ?? "auto"
        s.grow = Double(p["flex-grow"] ?? "0") ?? 0; s.shrink = Double(p["flex-shrink"] ?? "1") ?? 1; s.basis = parseLen(p["flex-basis"])
        s.rowGap = lenPx("row-gap"); s.colGap = lenPx("column-gap")
        s.order = Int(p["order"] ?? "0") ?? 0
        if let ar = p["aspect-ratio"] { let q = ar.components(separatedBy: "/").map { Double($0.trimmingCharacters(in: .whitespaces)) }; if q.count == 2, let a = q[0], let b = q[1], b != 0 { s.aspect = a / b } else if let a = q[0] { s.aspect = a } }
        s.gridCols = p["grid-template-columns"] ?? ""; s.gridRows = p["grid-template-rows"] ?? ""; s.gridFlow = p["grid-auto-flow"] ?? "row"
        s.gridAutoCols = p["grid-auto-columns"] ?? "auto"; s.gridAutoRows = p["grid-auto-rows"] ?? "auto"
        s.gcStart = p["grid-column-start"] ?? "auto"; s.gcEnd = p["grid-column-end"] ?? "auto"; s.grStart = p["grid-row-start"] ?? "auto"; s.grEnd = p["grid-row-end"] ?? "auto"
        s.justifyItems = p["justify-items"] ?? "stretch"; s.justifySelf = p["justify-self"] ?? "auto"
        s.textDecoUnderline = (p["text-decoration"] ?? p["text-decoration-line"] ?? "").contains("underline")
        s.textOverflowEllipsis = (p["text-overflow"] ?? "") == "ellipsis"
        s.textTransform = p["text-transform"] ?? "none"
        s.floatSide = (p["float"] ?? "none").trimmingCharacters(in: .whitespaces); s.filterStr = p["filter"] ?? ""; s.backdropStr = p["backdrop-filter"] ?? ""
        s.wordBreakAll = (p["word-break"] ?? "") == "break-all"
        s.objectFit = p["object-fit"] ?? "fill"
        s.listStyleNone = (p["list-style"] ?? "").hasPrefix("none")
        s.fill = p["fill"] ?? ""; s.stroke = p["stroke"] ?? ""; s.strokeWidth = Double(p["stroke-width"] ?? "1") ?? 1
        s.animation = p["animation"] ?? ""; s.transition = p["transition"] ?? ""
        if let ct = p["content"], ct != "none", ct != "normal" { s.contentStr = unquote(ct) }
        s.maskStr = p["mask"] ?? ""
        return s
    }
    static func unquote(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespaces)
        if t.count >= 2, (t.first == "\"" && t.last == "\"") || (t.first == "'" && t.last == "'") { t = String(t.dropFirst().dropLast()) }
        return t.replacingOccurrences(of: "\\A", with: "\n").replacingOccurrences(of: "\\\\", with: "\\")
    }
    static func resolveColor(_ v: String?, current: CSSColor) -> CSSColor? {
        guard let v = v?.trimmingCharacters(in: .whitespaces), !v.isEmpty else { return nil }
        if v.lowercased() == "currentcolor" { return current }
        return CSSColor.parse(v)
    }
    static func parseShadows(_ v: String?, _ s: Style) -> [CSSShadow] {
        guard let v = v, v != "none" else { return [] }
        var out: [CSSShadow] = []
        for part in cssSplit(v, ",") {
            var sh = CSSShadow(); var nums: [Double] = []; var col: CSSColor? = nil
            for t in cssSplit(part, " ") {
                if t == "inset" { sh.inset = true }
                else if let c = CSSColor.parse(t) { col = c }
                else if t.lowercased() == "currentcolor" { col = s.color }
                else if let n = CSSLen.parse(t, s.ctx) { nums.append(n) }
            }
            if nums.count >= 2 { sh.x = nums[0]; sh.y = nums[1] }
            if nums.count >= 3 { sh.blur = nums[2] }
            if nums.count >= 4 { sh.spread = nums[3] }
            sh.color = col ?? s.color
            out.append(sh)
        }
        return out
    }
    static func parseTransform(_ t: String, _ s: inout Style) {
        s.hasTransform = true
        var i = t.startIndex
        while i < t.endIndex {
            guard let open = t[i...].firstIndex(of: "("), let close = t[open...].firstIndex(of: ")") else { break }
            let name = t[i..<open].trimmingCharacters(in: .whitespaces)
            let args = cssSplit(String(t[t.index(after: open)..<close]), ",")
            func num(_ k: Int) -> Double? { return k < args.count ? Double(args[k].trimmingCharacters(in: .whitespaces)) : nil }
            switch name {
            case "translateX": s.tx = parseLen(args.first)
            case "translateY": s.ty = parseLen(args.first)
            case "translate": s.tx = parseLen(args.first); if args.count > 1 { s.ty = parseLen(args[1]) }
            case "scale": let a = num(0) ?? 1; s.sx *= a; s.sy *= num(1) ?? a
            case "scaleX": s.sx *= num(0) ?? 1
            case "scaleY": s.sy *= num(0) ?? 1
            case "rotate": if let a = args.first { let d = a.trimmingCharacters(in: .whitespaces); if d.hasSuffix("deg") { s.rot += Double(d.dropLast(3)) ?? 0 } else if d.hasSuffix("rad") { s.rot += (Double(d.dropLast(3)) ?? 0) * 180 / Double.pi } else if d.hasSuffix("turn") { s.rot += (Double(d.dropLast(4)) ?? 0) * 360 } }
            default: break
            }
            i = t.index(after: close)
        }
    }
}
