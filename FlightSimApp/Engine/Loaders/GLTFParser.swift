// glTF/GLB 파서 (Swift 구현 자리). 실제 파서는 Platform 단계에서 채운다.
import Foundation

final class GLTFParser {
    let data: Data, ktx2: KTX2Loader?
    init(_ d: Data, _ k: KTX2Loader?) { data = d; ktx2 = k }
    func parse() throws -> GLTF { throw LoaderError.unsupported("glTF 파서 미구현") }
}
