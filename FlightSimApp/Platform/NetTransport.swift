// WebRTC(RTCPeerConnection + DataChannel) 대체 전송 계층: Network.framework TCP
//
// 원본(ext/80-net-link)은 SDP 문자열을 사람이 주고받아(FS2o./FS2a. 코드) 기기끼리 직접 연결한다.
// 네이티브에서는 같은 "코드 주고받기" 구조를 유지하되, 코드 안의 후보 주소(ip, port)와 토큰으로 TCP 연결을 만든다.
//  - 방장(offer 쪽)이 자리마다 NWListener 를 열고 후보 주소(이 기기의 IPv4 목록 + 포트)와 토큰을 코드에 담는다.
//  - 참가자(answer 쪽)는 코드의 후보 주소로 동시에 접속을 시도하고 토큰으로 인증한다.
//  - 한 연결에 논리 채널 3개를 프레임으로 싣는다: 'f' 빠른 채널(밀리면 버림, 순서·재전송 없는 DataChannel 대응),
//    'r' 신뢰 채널(순서·재전송 보장), 'a' 음성(PCM 조각).
// 프레임: [태그 1바이트][길이 4바이트 빅엔디언][본문]
import Foundation
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

/// 후보 주소: [우선순위, ip, 포트, 종류(0=host, 1=srflx)] — 원본 pack() 의 c 배열과 같은 모양
typealias NetCand = [Any]

/// 이 기기의 IPv4 주소 목록 (루프백 제외)
func netLocalIPv4() -> [String] {
    var out: [String] = []
    var ifa: UnsafeMutablePointer<ifaddrs>? = nil
    if getifaddrs(&ifa) != 0 { return out }
    var p = ifa
    while let cur = p {
        let a = cur.pointee
        if let sa = a.ifa_addr, sa.pointee.sa_family == sa_family_t(AF_INET) {
            let flags = Int32(a.ifa_flags)
            if (flags & Int32(IFF_UP)) != 0 && (flags & Int32(IFF_LOOPBACK)) == 0 {
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                let r = getnameinfo(sa, socklen_t(sa.pointee.sa_len_compat), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST)
                if r == 0 {
                    let s = String(cString: host)
                    if !s.isEmpty && !out.contains(s) { out.append(s) }
                }
            }
        }
        p = a.ifa_next
    }
    freeifaddrs(ifa)
    return out
}

private extension sockaddr {
    /// sa_len 은 Darwin 에만 있다. 다른 플랫폼에서는 IPv4 크기로 대신한다.
    var sa_len_compat: UInt8 {
        #if canImport(Darwin)
        return sa_len
        #else
        return UInt8(MemoryLayout<sockaddr_in>.size)
        #endif
    }
}

#if canImport(Network)
import Network

final class NetConn {
    var onOpen: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil
    var onFast: ((String) -> Void)? = nil
    var onRel: ((String) -> Void)? = nil
    var onAudio: ((Data) -> Void)? = nil
    private(set) var isOpen = false
    private(set) var closed = false
    /// 마지막 왕복 지연(ms), 아직 모르면 nil
    var rtt: Int? = nil

    fileprivate var conn: NWConnection?
    private var buf = Data()
    private var pending = 0
    private var lastRx = performanceNow()
    private var timer: TimerID? = nil
    fileprivate var token = ""
    fileprivate var server = false
    fileprivate weak var listener: NetListener?

    fileprivate init(_ c: NWConnection?, server: Bool, token: String) {
        conn = c; self.server = server; self.token = token
    }

    // ---- 접속(참가자 쪽): 후보 주소 전체에 동시에 접속, 먼저 인증되는 연결을 쓴다 ----
    static func connect(cands: [(String, Int)], token: String, timeoutMs: Double = 30000) -> NetConn {
        let first = NetConn(nil, server: false, token: token)
        first.startClient(cands, timeoutMs)
        return first
    }
    private var tries: [NWConnection] = []
    private func startClient(_ cands: [(String, Int)], _ timeoutMs: Double) {
        var failed = 0
        let total = cands.count
        if total == 0 { DispatchQueue.main.async { self.fail() }; return }
        for (ip, port) in cands {
            guard let pt = NWEndpoint.Port(rawValue: UInt16(truncatingIfNeeded: port)) else { failed += 1; continue }
            let c = NWConnection(host: NWEndpoint.Host(ip), port: pt, using: .tcp)
            tries.append(c)
            c.stateUpdateHandler = { [weak self, weak c] st in
                guard let self = self, let c = c else { return }
                switch st {
                case .ready:
                    if self.closed || self.isOpen { c.cancel(); return }
                    // 인증 프레임을 보내고, 방장의 'K' 응답이 오면 이 연결을 채택한다
                    self.conn = c; self.tries.removeAll { $0 === c }
                    for o in self.tries { o.cancel() }; self.tries = []
                    self.sendFrame("H", Data(self.token.utf8))
                    self.receiveLoop()
                case .failed, .cancelled:
                    if self.conn === c { return }
                    failed += 1
                    if failed >= total && !self.isOpen { self.fail() }
                default: break
                }
            }
            c.start(queue: .main)
        }
        timer = setTimeout({ [weak self] in
            if let s = self, !s.isOpen, !s.closed { s.fail() }
        }, timeoutMs)
    }
    private func fail() { if closed { return }; close(); onClose?() }

    // ---- 받기 ----
    fileprivate func receiveLoop() {
        conn?.receive(minimumIncompleteLength: 1, maximumLength: 131072) { [weak self] data, _, complete, err in
            guard let self = self, !self.closed else { return }
            if let d = data, !d.isEmpty { self.lastRx = performanceNow(); self.buf.append(d); self.parse() }
            if err != nil || complete { self.dropped(); return }
            self.receiveLoop()
        }
    }
    private func parse() {
        while buf.count >= 5 {
            let tag = Character(UnicodeScalar(buf[buf.startIndex]))
            let n = Int(buf[buf.startIndex + 1]) << 24 | Int(buf[buf.startIndex + 2]) << 16 | Int(buf[buf.startIndex + 3]) << 8 | Int(buf[buf.startIndex + 4])
            if n > 4_000_000 { close(); onClose?(); return }
            if buf.count < 5 + n { return }
            let body = buf.subdata(in: (buf.startIndex + 5)..<(buf.startIndex + 5 + n))
            buf = buf.subdata(in: (buf.startIndex + 5 + n)..<buf.endIndex)
            handle(tag, body)
            if closed { return }
        }
    }
    private func handle(_ tag: Character, _ body: Data) {
        switch tag {
        case "H":   // 방장: 토큰 확인 후 인증 응답
            guard server, !isOpen, String(data: body, encoding: .utf8) == token else { close(); return }
            sendFrame("K", Data())
            markOpen()
            listener?.accepted(self)
        case "K":   // 참가자: 방장이 인증을 받아 줌
            if !server && !isOpen { markOpen() }
        case "f": if isOpen, let s = String(data: body, encoding: .utf8) { onFast?(s) }
        case "r": if isOpen, let s = String(data: body, encoding: .utf8) { onRel?(s) }
        case "a": if isOpen { onAudio?(body) }
        case "P": sendFrame("Q", body)
        case "Q":
            if let s = String(data: body, encoding: .utf8), let t0 = Double(s) { rtt = Int(jsRound(performanceNow() - t0)) }
        default: break
        }
    }
    private func markOpen() {
        isOpen = true; clearTimeout(timer); lastRx = performanceNow()
        // 생존 확인: 2.5초마다 ping, 8초 동안 아무것도 안 오면 끊김으로 본다 (원본 disconnected 유예 8초)
        timer = setInterval({ [weak self] in
            guard let self = self, !self.closed else { return }
            if performanceNow() - self.lastRx > 8000 { self.dropped(); return }
            self.sendFrame("P", Data(String(performanceNow()).utf8))
        }, 2500)
        onOpen?()
    }
    private func dropped() {
        if closed { return }
        close()
        onClose?()
    }

    // ---- 보내기 ----
    private func sendFrame(_ tag: String, _ body: Data) {
        var d = Data(); d.append(tag.utf8.first!)
        let n = body.count
        d.append(UInt8((n >> 24) & 255)); d.append(UInt8((n >> 16) & 255)); d.append(UInt8((n >> 8) & 255)); d.append(UInt8(n & 255))
        d.append(body)
        pending += 1
        conn?.send(content: d, completion: .contentProcessed({ [weak self] _ in self?.pending -= 1 }))
    }
    @discardableResult func sendRel(_ s: String) -> Bool {
        if !isOpen || closed { return false }
        sendFrame("r", Data(s.utf8)); return true
    }
    /// 밀려 있으면(보내는 중인 것이 많으면) 버린다: 순서·재전송 없는 빠른 채널
    @discardableResult func sendFast(_ s: String) -> Bool {
        if !isOpen || closed { return false }
        if pending > 24 { return true }
        sendFrame("f", Data(s.utf8)); return true
    }
    @discardableResult func sendAudio(_ d: Data) -> Bool {
        if !isOpen || closed { return false }
        if pending > 24 { return true }
        sendFrame("a", d); return true
    }
    func close() {
        if closed { return }
        closed = true; isOpen = false
        clearTimeout(timer); timer = nil
        for o in tries { o.cancel() }; tries = []
        conn?.cancel()
    }
}

final class NetListener {
    private(set) var port = 0
    let token: String
    private var l: NWListener? = nil
    private var onConn: ((NetConn) -> Void)? = nil
    private var claimed = false
    private var live: [NetConn] = []

    /// 포트가 정해지면 ready(포트) 호출, 실패하면 ready(nil)
    init(token: String, ready: @escaping (Int?) -> Void, onConn: @escaping (NetConn) -> Void) {
        self.token = token; self.onConn = onConn
        do {
            let lis = try NWListener(using: .tcp)
            l = lis
            lis.newConnectionHandler = { [weak self] c in
                guard let self = self else { c.cancel(); return }
                let nc = NetConn(c, server: true, token: self.token)
                nc.listener = self
                self.live.append(nc)
                c.stateUpdateHandler = { [weak nc] st in
                    if case .ready = st { nc?.receiveLoop() }
                }
                c.start(queue: .main)
            }
            var told = false
            lis.stateUpdateHandler = { [weak self, weak lis] st in
                switch st {
                case .ready:
                    if told { return }; told = true
                    self?.port = Int(lis?.port?.rawValue ?? 0); ready(self?.port)
                case .failed:
                    if told { return }; told = true; ready(nil)
                default: break
                }
            }
            lis.start(queue: .main)
        } catch { DispatchQueue.main.async { ready(nil) } }
    }
    fileprivate func accepted(_ c: NetConn) {
        // 한 자리에는 한 연결만 (중복 접속은 닫는다)
        if claimed { c.close(); return }
        claimed = true
        live.removeAll { $0 === c }
        for o in live { o.close() }; live = []
        onConn?(c)
    }
    func close() {
        l?.cancel(); l = nil
        for o in live { o.close() }; live = []
    }
}

#else

// Network.framework 가 없는 환경(리눅스 검사용): 접속이 항상 실패하는 자리표시자
final class NetConn {
    var onOpen: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil
    var onFast: ((String) -> Void)? = nil
    var onRel: ((String) -> Void)? = nil
    var onAudio: ((Data) -> Void)? = nil
    private(set) var isOpen = false
    private(set) var closed = false
    var rtt: Int? = nil
    static func connect(cands: [(String, Int)], token: String, timeoutMs: Double = 30000) -> NetConn {
        let c = NetConn(); DispatchQueue.main.async { c.closed = true; c.onClose?() }; return c
    }
    @discardableResult func sendRel(_ s: String) -> Bool { return false }
    @discardableResult func sendFast(_ s: String) -> Bool { return false }
    @discardableResult func sendAudio(_ d: Data) -> Bool { return false }
    func close() { closed = true }
}
final class NetListener {
    private(set) var port = 0
    let token: String
    init(token: String, ready: @escaping (Int?) -> Void, onConn: @escaping (NetConn) -> Void) {
        self.token = token; DispatchQueue.main.async { ready(nil) }
    }
    func close() {}
}

#endif
