// location.reload() / location.search = ... 대응: 같은 주소 뒤 값으로 앱을 다시 시작한다.
// 전역 상태가 모듈 수준이라 프로세스를 새로 띄운다 (macOS: 같은 앱을 다시 열기, iOS: 종료 후 사용자가 다시 열면 적용).
import Foundation
#if canImport(AppKit)
import AppKit
#endif

enum AppLifecycle {
    /// 현재 주소 뒤 값(Query.search)으로 다시 시작
    static func reload() { setSearch(Query.search) }
    /// 새 주소 뒤 값(예: "?seed=123&size=m")으로 다시 시작
    static func setSearch(_ q: String) {
        UserDefaults.standard.set(q, forKey: "fs_search_next")
        UserDefaults.standard.synchronize()
        onRestart?()
        relaunchProcess()
    }
    /// UI 가 종료 전에 할 일(저장 등)
    static var onRestart: (() -> Void)? = nil
    private static func relaunchProcess() {
        #if os(macOS)
        let path = Bundle.main.bundlePath
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        p.arguments = ["-n", path]
        try? p.run()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { NSApplication.shared.terminate(nil) }
        #else
        // iOS/iPadOS: 앱을 직접 다시 실행할 수 없으므로 저장한 값을 남기고 종료 (다음 실행에 적용)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { exit(0) }
        #endif
    }
}
