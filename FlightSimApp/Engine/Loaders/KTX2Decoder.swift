// KTX2 컨테이너 디코더 (Swift 구현 자리). 실제 변환기는 Platform 단계에서 채운다.
import Foundation

enum KTX2Decoder {
    static func decode(_ d: Data) throws -> Texture { throw LoaderError.unsupported("KTX2 디코더 미구현") }
}
