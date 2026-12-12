// 번들 자산 경로 (원본의 'assets/...' 상대 경로 문자열을 그대로 쓴다). 자산 파일(glb/ktx2/json)은 저장소에 넣지 않고 번들 경로만 참조한다.
import Foundation

enum Assets {
    /// 'assets/' 폴더를 담은 루트. 환경변수 FS_ASSETS 가 있으면 그 폴더(= 원본 저장소 루트처럼 assets/ 를 하위에 가진 곳),
    /// 없으면 앱 번들의 리소스 폴더, 그것도 없으면 현재 폴더.
    static var root: URL = {
        if let e = ProcessInfo.processInfo.environment["FS_ASSETS"], !e.isEmpty { return URL(fileURLWithPath: e) }
        if let r = Bundle.main.resourceURL, FileManager.default.fileExists(atPath: r.appendingPathComponent("assets").path) { return r }
        return URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    }()
    static func url(_ rel: String) -> URL { return root.appendingPathComponent(rel) }
    /// fetch(rel) 대응 (동기 읽기). 없으면 nil
    static func data(_ rel: String) -> Data? { return try? Data(contentsOf: url(rel)) }
    /// fetch(rel).then(r => r.ok ? r.json() : null)
    static func json(_ rel: String) -> Any? {
        guard let d = data(rel) else { return nil }
        return try? JSONSerialization.jsonObject(with: d, options: [.fragmentsAllowed])
    }
}
