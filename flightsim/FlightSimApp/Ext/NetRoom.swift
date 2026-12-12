// ext/83-net-room.js 변환
/* ===== 함께 비행(P2P) 3/3: 방 화면 =====
 연결되면 마이크 켜기(음성 대화)·상대 음량도 이 화면에서 조절한다.
 시작 메뉴의 '함께 비행' 버튼, 또는 툴바 더보기의 '함께 비행' 버튼으로 연다.
 방장: 방 만들기 → 연결 코드를 참가자에게 보냄 → 참가자의 응답 코드를 붙여 넣고 연결.
 참가자: 연결 코드를 붙여 넣기 → 응답 코드를 방장에게 보냄. 방장과 맵·기종이 다르면 같은 설정으로 다시 열고 자동으로 이어 간다.
 `?nonet` 로 끈다. */
import Foundation

private let NETROOM_CSS = """
#netPn{position:fixed;left:50%;top:50%;transform:translate(-50%,-50%);z-index:10001;width:min(420px,calc(100vw - 20px));max-height:calc(100vh - 24px);overflow:auto;padding:14px;background:rgba(8,14,22,.96);border:1px solid #ffffff38;border-radius:14px;box-shadow:0 14px 40px #000b;color:#e6f1f8;font:13px/1.45 system-ui,"Noto Sans KR",sans-serif;display:none}
#netPn.open{display:block}
#netPn.full{left:0;top:0;transform:none;width:100vw;max-width:none;height:100vh;max-height:none;border-radius:0;padding:22px 16px;box-sizing:border-box;background:#070d14;text-align:center}
#netPn.open.full{display:flex;flex-direction:column;align-items:center;justify-content:safe center}
#netPn.full>*{width:min(460px,100%);box-sizing:border-box}
#netPn input.nm{width:100%;box-sizing:border-box;min-height:40px;background:#0b141d;color:#d8ecf7;border:1px solid #ffffff30;border-radius:8px;padding:6px 10px;font:14px system-ui,sans-serif}
#netPn label{display:block;margin:8px 0 4px;color:#b8cad6}
#netPn h3{margin:0 0 6px;font-size:16px}#netPn p{margin:6px 0;color:#b8cad6}
#netPn textarea{width:100%;height:84px;resize:none;background:#0b141d;color:#d8ecf7;border:1px solid #ffffff30;border-radius:8px;padding:8px;font:11px/1.3 ui-monospace,monospace;user-select:text;-webkit-user-select:text}
#netPn .row{display:flex;gap:8px;margin:8px 0;flex-wrap:wrap}#netPn .row button{flex:1;min-width:110px;min-height:40px}
#netPn .msg{min-height:18px;color:#ffd34d}#netPn .ok{color:#5dff8a}
#netPn .qr{display:flex;justify-content:center;margin:8px 0}#netPn .qr svg{width:min(360px,100%);height:auto;background:#fff;border-radius:8px}
#netChip{position:fixed;left:calc(var(--sl,0px) + 8px);top:calc(var(--sa,0px) + 8px);z-index:9;padding:3px 10px;border-radius:999px;background:rgba(8,14,22,.85);border:1px solid #ffffff30;color:#d8ecf7;font:12px system-ui,sans-serif;display:none;cursor:pointer}
body.inmenu #netChip{display:none!important}
"""

/// window.NETUI = {open, close}
enum NETUI {
    static func open() { NR.open() }
    static func close() { NR.close() }
    /// 공유 링크(#fsc=연결코드)로 열린 경우(옛 방식): 전체 화면 참가 화면으로 바로 들어가 자동 참가한다
    static func joinFromLink(_ code: String) { NR.pn.classList.add("full"); NR.view = "join"; NR.open(); NR.joinWith(code) }
}

private func nrEsc(_ s: String) -> String {
    var r = ""
    for c in s { switch c { case "&": r += "&amp;"; case "<": r += "&lt;"; case ">": r += "&gt;"; case "\"": r += "&quot;"; default: r.append(c) } }
    return r
}
private func nrNormCode(_ t: String) -> String {
    if let m = rxExec("FS[12][a-z]\\.[\\w\\-]+", t), let s = m[0] { return s }
    return t.components(separatedBy: .whitespacesAndNewlines).joined()
}
private func nrMeta() -> [String: Any] { return ["v": 1, "seed": SEED, "size": MAPKEY, "aci": ACI] }
private func nrPname(_ id: Int) -> String { if let v = NETV.peers[id] { return v.name }; return id != 0 ? "승객" + String(id) : "기장" }
private func nrNameRow() -> String {
    return "<label for=\"nName\">내 표시 이름</label><input id=\"nName\" class=\"nm\" maxlength=\"12\" placeholder=\"" + nrEsc(NETV.def()) + "\" value=\"" + nrEsc(NETV.name) + "\">"
}

enum NR {
    static var pn: El! = nil, chip: El! = nil
    static var view = "home", acode = "", msg = "", ok = "", busy = false
    static var inv: (id: Int, code: String) = (0, "")
    static var pend: (m: [String: Any], code: String) = ([:], "")

    static func gid(_ id: String) -> El? { return document.getElementById(id) }
    static func inMenuNow() -> Bool { return inMenu != 0 }
    static func open() { pn.classList.add("open"); pn.style.setProperty("visibility", "visible", "important"); render() }
    static func close() { pn.classList.remove("open", "full") }
    static func copy(_ t: String) -> Bool { return clipboardWriteText(t) }

    static func people() -> String {
        var h = ""; let fol = NETV.follow()
        func row(_ id: Int, _ name: String, _ v: NVPeer?, _ extra: String?) -> String {
            var s = "<div class=\"row\" style=\"align-items:center;margin:4px 0\"><div style=\"flex:1;min-width:0;text-align:left\">"
            if WNET.speaking.contains(id) { s += "<span style=\"color:#5dff8a\">● </span>" }
            s += "<b>" + nrEsc(name) + "</b> <span style=\"color:#9fb4c4\">[" + nrEsc(NETV.roleOf(id)) + "]</span>"
            if let r = WNET.rtt[id] { s += " <span style=\"color:" + (r > 150 ? "#ffd34d" : "#7f93a3") + "\">" + String(r) + "ms</span>" }
            if let v = v { s += " · " + nrEsc(NETV.where(v)) + " · " + nrEsc(NETV.label(v)) }
            s += extra ?? ""
            s += "</div>"
            if v != nil { s += "<button data-fol=\"" + String(id) + "\" style=\"flex:0 0 auto;min-width:96px;min-height:34px\">" + (fol == id ? "따라가는 중" : "시점 따라가기") + "</button>" }
            return s + "</div>"
        }
        let HO = WNET.HO
        if WNET.mode == "host" {
            if WNET.max >= 1 { for i in 1...WNET.max {
                guard let p = WNET.peers.get(i) else { continue }
                let st_: String = p.state == "open" ? (HO != nil && HO!.to == i ? " <span style=\"color:#5dff8a\">조종 중</span>" : "") : p.state == "closed" ? " <span style=\"color:#ff9b9b\">끊김</span>" : " <span style=\"color:#ffd34d\">연결 중…</span>"
                h += row(i, nrPname(i), p.state == "open" ? NETV.peers[i] : nil, st_)
                let ni = String(i)
                if p.state == "closed" {
                    h += "<div class=\"row\"><button data-re=\"" + ni + "\">" + nrEsc(nrPname(i)) + " 다시 연결</button><button data-kick=\"" + ni + "\">자리 비우기</button></div>"
                } else if p.state == "open" {
                    var s = "<div class=\"row\" style=\"margin:0 0 6px;align-items:center\"><select data-role=\"" + ni + "\" style=\"flex:0 0 auto;min-height:30px;min-width:84px\">"
                    for r in NETV.ROLES { s += "<option" + (NETV.roleOf(i) == r ? " selected" : "") + ">" + r + "</option>" }
                    s += "</select>"
                    if HO != nil && HO!.to == i { s += "<button data-ho=\"" + ni + "\" style=\"min-height:30px\">조종권 회수" + (HO!.mode == "eng" ? " (스로틀·버튼)" : "") + "</button>" }
                    else { s += "<button data-ho=\"" + ni + "\" style=\"min-height:30px\">조종권 넘기기</button><button data-hoe=\"" + ni + "\" style=\"min-height:30px\">스로틀·버튼만</button>" }
                    s += "<button data-hub=\"" + ni + "\" style=\"min-height:30px\">방장 넘기기</button><button data-kick=\"" + ni + "\" style=\"min-height:30px\">내보내기</button></div>"
                    h += s
                }
            } }
        } else {
            for v in NETV.list() { h += row(v.id, v.name, NVPeer(name: v.name, cm: v.cm, cab: v.cab), HO != nil && HO!.to == v.id ? " <span style=\"color:#5dff8a\">조종 중</span>" : "") }
            if let ho = HO, ho.me { h += "<div class=\"row\"><button id=\"nGive\">조종권 반납</button></div>" }
        }
        return h + (NETM?.note() ?? "")
    }
    static func inviteBox() -> String {
        if inv.code.isEmpty { return "" }
        var s = "<p>새 참가자: 앱의 '참가하기'에서 '카메라로 QR 스캔'으로 이 QR을 찍게 하세요. 코드 글자를 직접 보내도 돼요.</p><div class=\"qr\">" + qrSvg(inv.code) + "</div><textarea id=\"nCode\" readonly>" + nrEsc(inv.code) + "</textarea><div class=\"row\"><button id=\"nCopy\">코드 복사</button><button id=\"nShare\">공유</button></div>"
        s += "<p>참가자가 보여 주는 응답 QR을 스캔하거나 코드를 붙여 넣으세요.</p><textarea id=\"nAns\" placeholder=\"응답 코드\"></textarea><div class=\"row\"><button id=\"nScan\">카메라로 QR 스캔</button><button id=\"nPasteA\">붙여넣고 연결</button></div><div class=\"row\"><button id=\"nGo\">연결</button></div>"
        return s
    }
    static func diagBox() -> String {
        var t = WNET.diag?.text ?? ""
        if t.isEmpty { t = WNET.peers.values.map { $0.diag }.first { !$0.isEmpty } ?? "" }
        if t.isEmpty { return "" }
        return "<p style=\"color:#ffd34d\">연결이 안 되는 것 같아요. " + nrEsc(t) + "</p>" + (NETK.useStun() ? "<div class=\"row\"><button id=\"nStun\">인터넷 경유(STUN) 끄기 (켜짐)</button></div>" : "<div class=\"row\"><button id=\"nStun\">인터넷 경유(STUN) 켜기</button></div>")
    }
    static func chatHtml() -> String { return NETV.chat.suffix(30).map { "<div><b>" + nrEsc($0.name) + "</b> " + nrEsc($0.x) + "</div>" }.joined() }
    static func chatPaint() { if let l = gid("nChatLog") { l.innerHTML = chatHtml(); l.scrollTop = l.scrollHeight } }
    static func chatBox() -> String {
        return "<div id=\"nChatLog\" style=\"max-height:110px;overflow:auto;text-align:left;font-size:12px;background:#0b141d;border-radius:8px;padding:6px 8px;margin:6px 0\"></div><div class=\"row\"><input id=\"nChatIn\" class=\"nm\" style=\"flex:1;min-width:0\" maxlength=\"200\" placeholder=\"메시지 (Enter로 보내기)\"><button id=\"nChatGo\" style=\"flex:0 0 72px;min-width:72px\">보내기</button></div>"
    }
    static func voiceBox() -> String {
        return "<div class=\"row\"><button id=\"nMic\">" + (WNET.micState == "on" ? "마이크 끄기 (켜짐)" : "마이크 켜기") + "</button></div><div class=\"row\" style=\"align-items:center\"><span>상대 음량</span><input id=\"nVol\" type=\"range\" min=\"0\" max=\"100\" value=\"" + String(Int(jsRound(WNET.vol * 100))) + "\" style=\"flex:1\"></div><p>마이크를 켜면 모두에게 들려요(방장이 섞어서 전달). 같은 방에 있으면 헤드폰을 쓰세요.</p>"
    }
    static func render() {
        var h = "<h3>함께 비행</h3>"; let s = WNET.state
        if WNET.mode == "host" {
            let n = WNET.count()
            h += "<p class=\"" + (n != 0 ? "ok" : "") + "\">" + (n != 0 ? "참가자 " + String(n) + "명 연결됨" + (inMenuNow() ? " — 비행을 시작하면 모두 같은 설정으로 시작해요" : "") : "참가자를 기다리는 중") + " (최대 " + String(WNET.max) + "명)</p>"
            h += people(); h += inviteBox(); h += diagBox()
            h += "<div class=\"row\"><button id=\"nAdd\">참가자 추가</button></div>"
            if n != 0 { h += chatBox(); h += voiceBox() }
            h += nrNameRow(); h += "<div class=\"row\"><button id=\"nDis\">방 닫기</button><button id=\"nX\">닫기</button></div>"
        } else if WNET.mode == "guest" && s == "open" {
            h += "<p class=\"ok\">" + (inMenuNow() ? "연결됨 — 방장이 비행을 시작하기를 기다리는 중" : "연결됨 — 방장의 비행을 함께 보고 있어요") + "</p>"
            h += people(); h += chatBox(); h += voiceBox(); h += nrNameRow()
            h += "<p>방장이 기장이고 참가자는 객실에서 같은 기체를 타요.</p><div class=\"row\"><button id=\"nDis\">연결 끊기</button><button id=\"nX\">닫기</button></div>"
        } else if WNET.mode == "guest" && s == "closed" {
            h += "<p style=\"color:#ff9b9b\">연결이 끊겼어요.</p>" + diagBox()
            h += "<p>방장 화면의 '다시 연결'로 새 QR을 만들게 하고 스캔하면 비행이 이어져요. 그동안 이 기기에서 계속 비행해도 돼요.</p>"
            h += "<div class=\"row\"><button id=\"nScan\">카메라로 QR 스캔</button><button id=\"nPasteI\">붙여넣기</button></div><textarea id=\"nIn\" placeholder=\"연결 코드\"></textarea>"
            h += "<div class=\"row\"><button id=\"nJoinGo\">다시 연결</button><button id=\"nDis\">나가기</button></div><div class=\"row\"><button id=\"nX\">이 기기에서 계속 비행</button></div>"
        } else if WNET.mode == "guest" && (view == "ans" || s == "wait" || s == "offer") {
            h += "<p>방장에게 아래 응답 코드를 보여 주세요. 방장이 카메라로 QR을 찍으면 코드가 텍스트로 나와요. 복사해서 방장 화면에 붙여 넣으면 연결돼요.</p>"
            if !acode.isEmpty { h += "<div class=\"qr\">" + qrSvg(acode) + "</div>" }
            h += "<textarea id=\"nCode\" readonly>" + nrEsc(acode.isEmpty ? "만드는 중…" : acode) + "</textarea><div class=\"row\"><button id=\"nCopy\">코드 복사</button><button id=\"nShare\">공유</button></div>"
            h += diagBox() + nrNameRow() + "<div class=\"row\"><button id=\"nBack\">처음으로</button></div>"
        } else if view == "join" {
            h += "<p>방장 화면의 QR을 카메라로 스캔하거나, 받은 연결 코드를 붙여 넣으세요.</p>" + nrNameRow()
            h += "<textarea id=\"nIn\" placeholder=\"연결 코드\"></textarea><div class=\"row\"><button id=\"nScan\">카메라로 QR 스캔</button></div><div class=\"row\"><button id=\"nPasteI\">붙여넣기</button><button id=\"nJoinGo\">참가</button></div><div class=\"row\"><button id=\"nBack\">뒤로</button></div>"
        } else if view == "match" {
            h += "<p>방장과 맵 또는 기종이 달라요. 같은 설정으로 다시 열고 자동으로 이어 갈게요.</p><div class=\"row\"><button id=\"nReopen\">맞춰서 다시 열기</button><button id=\"nBack\">뒤로</button></div>"
        } else {
            h += "<p>서버 없이 같은 Wi-Fi의 기기끼리 한 기체를 함께 타요(방장 1명 + 참가자 최대 " + String(WNET.max) + "명, 권장은 방장 포함 4명). 기종·제조사는 상관없어요. QR을 한 번씩 주고받아 연결해요. 시작 화면에서도 방을 만들 수 있어요.</p>" + nrNameRow()
            h += "<div class=\"row\"><button id=\"nHost\">방 만들기 (기장)</button><button id=\"nJoin\">참가하기 (승객)</button></div><div class=\"row\"><button id=\"nX\">닫기</button></div>"
        }
        h += "<div class=\"msg" + (!ok.isEmpty ? " ok" : "") + "\" id=\"nMsg\">" + nrEsc(!msg.isEmpty ? msg : ok) + "</div>"
        pn.innerHTML = h; bind()
    }
    static func invite(_ id: Int) {
        msg = ""; ok = ""; inv = (0, ""); render()
        Task { @MainActor in
            do {
                inv.code = id != 0 ? try await WNET.reoffer(id) : try await WNET.addPeer()
                inv.id = id != 0 ? id : (WNET.peers.values.filter { $0.code == inv.code }.map { $0.id }.first ?? 0)
            } catch { msg = (error as? NetErr)?.message ?? "" }
            render()
        }
    }
    static func answerWith(_ t: String) {
        msg = ""; ok = ""
        Task { @MainActor in
            do { try await WNET.acceptAnswer(t); ok = "연결 중…" } catch { msg = (error as? NetErr)?.message ?? "" }
            render()
        }
    }
    static func joinWith(_ t: String) {
        msg = ""; ok = ""; acode = ""; if busy { return }; busy = true
        Task { @MainActor in
            do {
                let m = try await WNET.peek(t)
                if (m["seed"] as? NSNumber)?.doubleValue != SEED || (m["size"] as? String) != MAPKEY || (m["aci"] as? NSNumber)?.intValue != ACI {
                    pend = (m, t.components(separatedBy: .whitespacesAndNewlines).joined()); view = "match"; busy = false; render(); return
                }
                acode = try await WNET.joinRoom(t); view = "ans"
            } catch { msg = "참가하지 못했어요: " + ((error as? NetErr)?.message ?? "") }
            busy = false; render()
        }
    }
    static func bind() {
        func on(_ id: String, _ f: @escaping () -> Void) { if let b = gid(id) { b.onclick = { _ in f() } } }
        on("nX") { close() }
        on("nBack") { WNET.close(); view = "home"; acode = ""; inv = (0, ""); msg = ""; ok = ""; render() }
        on("nDis") { WNET.close(); view = "home"; acode = ""; inv = (0, ""); msg = ""; ok = ""; render() }
        on("nHost") {
            view = "home"; msg = ""; ok = ""; inv = (0, ""); render()
            Task { @MainActor in
                do { inv.code = try await WNET.createRoom(nrMeta()); inv.id = 1 } catch { msg = "방을 만들지 못했어요: " + ((error as? NetErr)?.message ?? "") }
                render()
            }
        }
        on("nAdd") {
            let n = WNET.peers.values.filter { $0.state == "open" || $0.state == "wait" }.count
            if n >= 3 && !confirm("방장 포함 4명을 넘기면 방장 기기에 부담이 커져요. 방장 기기가 아주 고사양이 아니면 4명까지를 권장해요. 계속할까요?") { return }
            invite(0)
        }
        on("nJoin") { view = "join"; msg = ""; ok = ""; render() }
        on("nCopy") {
            let c = WNET.mode == "host" ? inv.code : acode
            ok = copy(c) ? "복사했어요" : ""; msg = !ok.isEmpty ? "" : "길게 눌러 직접 복사해 주세요"; render()
        }
        on("nShare") {
            let c = WNET.mode == "host" ? inv.code : acode
            if let sh = shareTextHook { sh(c) } else { msg = "이 브라우저는 공유를 지원하지 않아요 — 복사를 눌러 주세요"; render() }
        }
        on("nMic") {
            msg = ""; ok = ""
            Task { @MainActor in
                do { _ = try await WNET.setMic(WNET.micState != "on") } catch { msg = (error as? NetErr)?.message ?? "" }
                render()
            }
        }
        if let v = gid("nVol") { v.oninput = { _ in WNET.setVolume((Double(v.value) ?? 0) / 100) } }
        on("nGo") { answerWith(nrNormCode(gid("nAns")?.value ?? "")) }
        on("nPasteA") {
            Task { @MainActor in
                let t = nrNormCode(clipboardReadText())
                if rxT("^FS[12][ra]", t) { if let a = gid("nAns") { a.value = t }; answerWith(t) } else { msg = "붙여넣지 못했어요 — 칸을 길게 눌러 붙여 넣어 주세요"; render() }
            }
        }
        on("nPasteI") {
            Task { @MainActor in
                let t = nrNormCode(clipboardReadText())
                if rxT("^FS[12][zo]", t), let a = gid("nIn") { a.value = t; joinWith(t) } else { msg = "붙여넣지 못했어요 — 칸을 길게 눌러 붙여 넣어 주세요"; render() }
            }
        }
        on("nJoinGo") { joinWith(nrNormCode(gid("nIn")?.value ?? "")) }
        on("nScan") {
            msg = ""; ok = ""
            Task { @MainActor in
                var t = ""
                do { t = nrNormCode(try await scanQR()) } catch { msg = (error as? NetErr)?.message ?? ""; render(); return }
                if rxT("^FS[12][ra]", t) && WNET.mode == "host" { answerWith(t) }
                else if rxT("^FS[12][zo]", t) && WNET.mode != "host" { joinWith(t) }
                else { msg = "이 화면에서 쓸 수 없는 QR이에요"; render() }
            }
        }
        on("nStun") {
            NETK.setStun(!NETK.useStun())
            ok = NETK.useStun() ? "인터넷 경유를 켰어요 — 코드를 새로 만들어 다시 주고받으세요" : "인터넷 경유를 껐어요 — 코드를 새로 만들어 다시 주고받으세요"; render()
        }
        for b in pn.querySelectorAll("[data-fol]") { b.onclick = { _ in let id = Int(b.dataset["fol"] ?? "") ?? 0; NETV.setFollow(NETV.follow() == id ? -1 : id); render() } }
        on("nGive") { WNET.HO?.giveBack(); render() }
        for b in pn.querySelectorAll("[data-ho]") { b.onclick = { _ in
            let id = Int(b.dataset["ho"] ?? "") ?? 0
            if WNET.HO?.to == id { WNET.HO?.take() } else { WNET.HO?.give(id, "full"); if NETV.roleOf(id) == "승객" { NETV.setRole(id, "부기장") } }
            render()
        } }
        for b in pn.querySelectorAll("[data-hub]") { b.onclick = { _ in
            let id = Int(b.dataset["hub"] ?? "") ?? 0
            if confirm(nrPname(id) + "님에게 방장을 넘길까요? 비행 상태가 그대로 넘어가고 나는 참가자가 돼요.") { NETM?.handover(id); render() }
        } }
        for b in pn.querySelectorAll("[data-hoe]") { b.onclick = { _ in
            let id = Int(b.dataset["hoe"] ?? "") ?? 0
            WNET.HO?.give(id, "eng"); if NETV.roleOf(id) == "승객" { NETV.setRole(id, "부기장") }; render()
        } }
        for b in pn.querySelectorAll("[data-role]") { b.onchange = { _ in NETV.setRole(Int(b.dataset["role"] ?? "") ?? 0, b.value); render() } }
        do {
            let ci = gid("nChatIn")
            let go: () -> Void = { if let c = ci, NETV.say(c.value) { c.value = "" }; chatPaint() }
            if let c = ci { c.onkeydown = { e in if e.key == "Enter" { e.preventDefault(); go() } } }
            on("nChatGo", go); chatPaint()
        }
        for b in pn.querySelectorAll("[data-re]") { b.onclick = { _ in invite(Int(b.dataset["re"] ?? "") ?? 0) } }
        for b in pn.querySelectorAll("[data-kick]") { b.onclick = { _ in WNET.drop(Int(b.dataset["kick"] ?? "") ?? 0); render() } }
        if let nm = gid("nName") { nm.oninput = { _ in NETV.setName(nm.value) } }
        on("nReopen") {
            let m = pend.m
            SS.set("fs_join", pend.code); LS.set("sim_ac", jsNumberString((m["aci"] as? NSNumber)?.doubleValue ?? 0)); LS.set("sim_map", (m["size"] as? String) ?? "")
            AppLifecycle.setSearch("?seed=" + jsNumberString((m["seed"] as? NSNumber)?.doubleValue ?? 0) + "&size=" + ((m["size"] as? String) ?? ""))
        }
    }
    static func updateChip() {
        let s = WNET.state
        if WNET.mode != nil && (s == "open" || (WNET.mode == "host" && WNET.peers.count > 0)) {
            let n = WNET.count()
            let names = NETV.list().filter { WNET.mode == "guest" || (WNET.peers.get($0.id) != nil && WNET.peers.get($0.id)!.state == "open") }.map { $0.name }.prefix(3).joined(separator: ", ")
            chip.textContent = "함께 비행 · " + NETV.me() + (!names.isEmpty ? " + " + names : "") + (WNET.mode == "host" && n == 0 ? " (대기)" : "") + (WNET.micState == "on" ? " · 마이크 켜짐" : "")
            chip.style["display"] = "block"
        } else if WNET.mode == "guest" && s == "closed" { chip.textContent = "함께 비행 · 연결 끊김 (눌러서 다시 연결)"; chip.style["display"] = "block" }
        else if s == "wait" || s == "offer" { chip.textContent = "함께 비행 · 연결 대기"; chip.style["display"] = "block" }
        else { chip.style["display"] = "none" }
    }
    static func R_() {
        updateChip()
        if pn.classList.contains("open") {
            if let a = document.activeElement, a.matches("#netPn input,#netPn textarea") { return }
            render()
        }
    }
}

func ext83_initNetRoom() {
    if !WNET.ok { return }
    let css = document.createElement("style"); css.textContent = NETROOM_CSS; document.head.appendChild(css)
    NR.pn = document.createElement("div"); NR.pn.id = "netPn"; document.body.appendChild(NR.pn)
    NR.chip = document.createElement("div"); NR.chip.id = "netChip"; document.body.appendChild(NR.chip)
    for ev in ["mic", "state", "peers", "diag", "speak", "stats"] { WNET.on(ev) { _, _ in NR.R_() } }
    NETV.onChat { _ in NR.chatPaint() }
    WNET.on("open") { a, _ in
        NR.ok = ""
        if WNET.mode == "host", let id = a as? Int, NR.inv.id == id { NR.inv = (0, "") }
        NR.updateChip()
        if NR.pn.classList.contains("open") {
            NR.render()
            let w = WNET.mode == "guest" && NR.inMenuNow()
            if !w && !NR.inMenuNow() {
                setTimeout({
                    if WNET.mode == "guest" || WNET.peers.count == 0 || !WNET.peers.values.contains(where: { $0.state == "wait" }) { NR.close() }
                }, 1500)
            }
        }
    }
    WNET.on("m:hello") { _, _ in
        setTimeout({ if NR.pn.classList.contains("open") && WNET.state == "open" && WNET.mode == "guest" { NR.close() } }, 600)
    }
    NETV.on { NR.R_() }
    WNET.on("close") { a, _ in
        let o = a as? [String: Any]
        NR.updateChip()
        NR.msg = WNET.mode == "guest" ? "" : ((o != nil && ((o!["id"] as? Int) ?? 0) > 0) ? nrPname(o!["id"] as! Int) + " 연결이 끊겼어요" : "")
        if WNET.mode == "guest", let o = o, (o["why"] as? String) != "local" { NR.pn.classList.remove("full"); NR.open() }
        else if NR.pn.classList.contains("open") { NR.render() }
    }
    NR.chip.onclick = { _ in NR.open() }
    /* 진입점: 시작 메뉴 버튼 + 툴바 버튼 */
    if let home = document.querySelector("#menu [data-pg=\"home\"]") {
        let b = document.createElement("button"); b.id = "netMenuBtn"; b.textContent = "함께 비행 (멀티)"; b.onclick = { _ in NR.open() }; home.appendChild(b)
    }
    if let tb = document.getElementById("tb") {
        let b = document.createElement("button"); b.id = "tbnet"; b.textContent = "함께 비행"; b.title = "같은 Wi-Fi의 기기와 한 기체를 함께 (서버 없음)"; b.onclick = { _ in NR.open() }; tb.appendChild(b)
    }
    /* 다시 열린 뒤 자동 참가 */
    if let j = SS.get("fs_join") {
        SS.remove("fs_join"); NR.view = "join"; NR.pn.classList.add("full"); NR.open(); NR.joinWith(j)
    }
}
