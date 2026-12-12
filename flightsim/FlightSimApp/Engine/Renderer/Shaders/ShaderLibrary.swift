// 청크 라이브러리를 쓰는 보조: 톤매핑/색공간 함수 접미부 (three WebGLProgram 의 prefixFragment 일부)
import Foundation

enum ShaderLibrary {
    /// three: getToneMappingFunction + tonemapping_pars_fragment + colorspace_pars_fragment + linearToOutputTexel
    /// 멤버 영역 끝에 붙는다(순서 무관).
    static func fragmentExtra(toneMapping: Int, outputSRGB: Bool) -> String {
        var s = ""
        if toneMapping != NoToneMapping {
            s += ShaderChunkLib["tonemapping_pars_fragment"] ?? ""
            let fn: String
            switch toneMapping {
            case LinearToneMapping: fn = "LinearToneMapping"
            case ReinhardToneMapping: fn = "ReinhardToneMapping"
            case CineonToneMapping: fn = "CineonToneMapping"
            default: fn = "ACESFilmicToneMapping"
            }
            s += "\nvec3 toneMapping( vec3 color ) { return " + fn + "( color ); }\n"
        }
        s += ShaderChunkLib["colorspace_pars_fragment"] ?? ""
        s += "\nvec4 linearToOutputTexel( vec4 value ) { return " + (outputSRGB ? "sRGBTransferOETF" : "LinearTransferOETF") + "( value ); }\n"
        s += "float luminance( const vec3 rgb ) { const vec3 weights = vec3( 0.2126729, 0.7151522, 0.0721750 ); return dot( weights, rgb ); }\n"
        return s
    }
}
