// three.js addons 로더 대응 (KTX2Loader / GLTFLoader / SkeletonUtils).
// 파일 읽기는 Assets 경로(원본의 'assets/...' 문자열)로 하고, 결과는 비동기 콜백으로 주 큐에 돌려 준다.
import Foundation

enum LoaderError: Error { case notFound(String), badFormat(String), unsupported(String) }

/// KTX2Loader: .ktx2 → 압축 텍스처 (Texture.compressed)
final class KTX2Loader {
    @discardableResult func setTranscoderPath(_ p: String) -> KTX2Loader { return self }
    @discardableResult func detectSupport(_ r: Renderer) -> KTX2Loader { return self }
    /// loader.load(url, onLoad, undefined, onError)
    func load(_ url: String, _ ok: @escaping (Texture) -> Void, _ err: ((Error) -> Void)? = nil) {
        loadAsync(url) { r in switch r { case .success(let t): ok(t); case .failure(let e): err?(e) } }
    }
    /// loader.loadAsync(url)
    func loadAsync(_ url: String, _ done: @escaping (Result<Texture, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let r: Result<Texture, Error>
            if let d = Assets.data(url) { do { r = .success(try KTX2Decoder.decode(d)) } catch { r = .failure(error) } } else { r = .failure(LoaderError.notFound(url)) }
            DispatchQueue.main.async { done(r) }
        }
    }
}
private var _ktx: KTX2Loader? = nil
/// three-boot 의 window.getKTX2
func getKTX2() -> KTX2Loader { if let k = _ktx { return k }; let k = KTX2Loader().setTranscoderPath("js/vendor/three/addons/libs/basis/").detectSupport(R); _ktx = k; return k }

/// GLTFLoader 결과 (scene / scenes / animations)
final class GLTF { var scene = Group(); var scenes: [Group] = []; var animations: [Any] = [] }

final class GLTFLoader {
    var ktx2: KTX2Loader? = nil
    @discardableResult func setKTX2Loader(_ k: KTX2Loader) -> GLTFLoader { ktx2 = k; return self }
    func loadAsync(_ url: String, _ done: @escaping (Result<GLTF, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let r: Result<Data, Error> = Assets.data(url).map { .success($0) } ?? .failure(LoaderError.notFound(url))
            DispatchQueue.main.async {
                switch r {
                case .failure(let e): done(.failure(e))
                case .success(let d): do { done(.success(try GLTFParser(d, self.ktx2).parse())) } catch { done(.failure(error)) }
                }
            }
        }
    }
    func load(_ url: String, _ ok: @escaping (GLTF) -> Void, _ err: ((Error) -> Void)? = nil) {
        loadAsync(url) { r in switch r { case .success(let g): ok(g); case .failure(let e): err?(e) } }
    }
}

/// Promise.all 대응: n 개 비동기 작업이 모두 끝나면(또는 하나라도 실패하면 즉시 한 번) 알린다
final class PromiseAll {
    private var left: Int, failed = false; private let done: (Error?) -> Void
    init(_ n: Int, _ done: @escaping (Error?) -> Void) { left = n; self.done = done; if n == 0 { done(nil) } }
    func ok() { if failed { return }; left -= 1; if left == 0 { done(nil) } }
    func fail(_ e: Error) { if failed { return }; failed = true; done(e) }
}

/// three/addons/utils/SkeletonUtils.js 의 clone: 스키닝 메시가 복제된 뼈대를 쓰도록 다시 묶는다
enum SkeletonUtils {
    static func clone(_ source: Object3D) -> Object3D {
        var sourceLookup: [ObjectIdentifier: Object3D] = [:], cloneLookup: [ObjectIdentifier: Object3D] = [:]
        let cl = source.clone()
        func parallel(_ a: Object3D, _ b: Object3D) {
            sourceLookup[ObjectIdentifier(b)] = a; cloneLookup[ObjectIdentifier(a)] = b
            for i in 0..<Swift.min(a.children.count, b.children.count) { parallel(a.children[i], b.children[i]) }
        }
        parallel(source, cl)
        cl.traverse { node in
            guard let cm = node as? SkinnedMesh, let sm = sourceLookup[ObjectIdentifier(node)] as? SkinnedMesh, let sk = sm.skeleton else { return }
            let nsk = sk.clone(); cm.skeleton = nsk; cm.bindMatrix.copy(sm.bindMatrix)
            nsk.bones = sk.bones.map { (cloneLookup[ObjectIdentifier($0)] as? Bone) ?? $0 }
            cm.bind(nsk, cm.bindMatrix)
        }
        return cl
    }
}
