// 후처리 패스 셰이더 (three.js examples/jsm/shaders 의 GLSL 을 MSL 로 1:1 옮김)
// 규칙: 유니폼 u.이름, 텍스처 texture2D(이름, uv) -> t_이름.sample(s_이름, uv), varyings "float2 vUv;"
import Foundation

let COPY_FRAG = """
float4 texel = texture2D( tDiffuse, vUv );
gl_FragColor = u.opacity * texel;
"""

let HIGHPASS_FRAG = """
float4 texel = texture2D( tDiffuse, vUv );
float v = dot( float3( 0.2126, 0.7152, 0.0722 ), texel.xyz );
float4 outputColor = float4( u.defaultColor.rgb, u.defaultOpacity );
float alpha = smoothstep( u.luminosityThreshold, u.luminosityThreshold + u.smoothWidth, v );
gl_FragColor = mix( outputColor, texel, alpha );
"""

let BLUR_FRAG = """
float3 diffuseSum = texture2D( colorTexture, vUv ).rgb * u.centerWeight;
for ( int i = 0; i < KERNEL_PAIRS; i ++ ) {
    float2 uvOffset = u.direction * u.invSize * gaussianOffsets[ i ];
    float3 sample1 = texture2D( colorTexture, vUv + uvOffset ).rgb;
    float3 sample2 = texture2D( colorTexture, vUv - uvOffset ).rgb;
    diffuseSum += ( sample1 + sample2 ) * gaussianWeights[ i ];
}
gl_FragColor = float4( diffuseSum, 1.0 );
"""

let COMPOSITE_PARS = """
constant float bloomFactors[5] = { 1.0, 0.8, 0.6, 0.4, 0.2 };
float lerpBloomFactor( const float factor, const float bloomRadius ) {
    float mirrorFactor = 1.2 - factor;
    return mix( factor, mirrorFactor, bloomRadius );
}
"""
let COMPOSITE_FRAG = """
float3 bloom = 3.0 * u.bloomStrength * (
    lerpBloomFactor( bloomFactors[ 0 ], u.bloomRadius ) * u.bloomTint0 * texture2D( blurTexture1, vUv ).rgb +
    lerpBloomFactor( bloomFactors[ 1 ], u.bloomRadius ) * u.bloomTint1 * texture2D( blurTexture2, vUv ).rgb +
    lerpBloomFactor( bloomFactors[ 2 ], u.bloomRadius ) * u.bloomTint2 * texture2D( blurTexture3, vUv ).rgb +
    lerpBloomFactor( bloomFactors[ 3 ], u.bloomRadius ) * u.bloomTint3 * texture2D( blurTexture4, vUv ).rgb +
    lerpBloomFactor( bloomFactors[ 4 ], u.bloomRadius ) * u.bloomTint4 * texture2D( blurTexture5, vUv ).rgb
);
float bloomAlpha = max( bloom.r, max( bloom.g, bloom.b ) );
gl_FragColor = float4( bloom, bloomAlpha );
"""

let OUTPUT_PARS = """
#pragma ctx_begin
#include <tonemapping_pars_fragment>
#include <colorspace_pars_fragment>
"""
let OUTPUT_FRAG = """
gl_FragColor = texture2D( tDiffuse, vUv );
#ifdef LINEAR_TONE_MAPPING
    gl_FragColor.rgb = LinearToneMapping( gl_FragColor.rgb );
#elif defined( REINHARD_TONE_MAPPING )
    gl_FragColor.rgb = ReinhardToneMapping( gl_FragColor.rgb );
#elif defined( CINEON_TONE_MAPPING )
    gl_FragColor.rgb = CineonToneMapping( gl_FragColor.rgb );
#elif defined( ACES_FILMIC_TONE_MAPPING )
    gl_FragColor.rgb = ACESFilmicToneMapping( gl_FragColor.rgb );
#elif defined( AGX_TONE_MAPPING )
    gl_FragColor.rgb = AgXToneMapping( gl_FragColor.rgb );
#elif defined( NEUTRAL_TONE_MAPPING )
    gl_FragColor.rgb = NeutralToneMapping( gl_FragColor.rgb );
#endif
#ifdef SRGB_TRANSFER
    gl_FragColor = sRGBTransferOETF( gl_FragColor );
#endif
"""

// FXAA (NVIDIA 백서, Jasper Flick C#, Dave Hoskins GLSL)
let FXAA_PARS = """
#define EDGE_STEP_COUNT 6
#define EDGE_GUESS 8.0
constant float edgeSteps[EDGE_STEP_COUNT] = { 1.0, 1.5, 2.0, 2.0, 2.0, 4.0 };
constant float _ContrastThreshold = 0.0312;
constant float _RelativeThreshold = 0.063;
constant float _SubpixelBlending = 1.0;

float4 Sample( texture2d<float> tex2D, sampler smp, float2 uv ) {
    return tex2D.sample( smp, uv, level( 0.0 ) );
}
float SampleLuminance( texture2d<float> tex2D, sampler smp, float2 uv ) {
    return dot( Sample( tex2D, smp, uv ).rgb, float3( 0.3, 0.59, 0.11 ) );
}
float SampleLuminance( texture2d<float> tex2D, sampler smp, float2 texSize, float2 uv, float uOffset, float vOffset ) {
    uv += texSize * float2( uOffset, vOffset );
    return SampleLuminance( tex2D, smp, uv );
}
struct LuminanceData {
    float m, n, e, s, w;
    float ne, nw, se, sw;
    float highest, lowest, contrast;
};
LuminanceData SampleLuminanceNeighborhood( texture2d<float> tex2D, sampler smp, float2 texSize, float2 uv ) {
    LuminanceData l;
    l.m = SampleLuminance( tex2D, smp, uv );
    l.n = SampleLuminance( tex2D, smp, texSize, uv,  0.0,  1.0 );
    l.e = SampleLuminance( tex2D, smp, texSize, uv,  1.0,  0.0 );
    l.s = SampleLuminance( tex2D, smp, texSize, uv,  0.0, -1.0 );
    l.w = SampleLuminance( tex2D, smp, texSize, uv, -1.0,  0.0 );
    l.ne = SampleLuminance( tex2D, smp, texSize, uv,  1.0,  1.0 );
    l.nw = SampleLuminance( tex2D, smp, texSize, uv, -1.0,  1.0 );
    l.se = SampleLuminance( tex2D, smp, texSize, uv,  1.0, -1.0 );
    l.sw = SampleLuminance( tex2D, smp, texSize, uv, -1.0, -1.0 );
    l.highest = max( max( max( max( l.n, l.e ), l.s ), l.w ), l.m );
    l.lowest = min( min( min( min( l.n, l.e ), l.s ), l.w ), l.m );
    l.contrast = l.highest - l.lowest;
    return l;
}
bool ShouldSkipPixel( LuminanceData l ) {
    float threshold = max( _ContrastThreshold, _RelativeThreshold * l.highest );
    return l.contrast < threshold;
}
float DeterminePixelBlendFactor( LuminanceData l ) {
    float f = 2.0 * ( l.n + l.e + l.s + l.w );
    f += l.ne + l.nw + l.se + l.sw;
    f *= 1.0 / 12.0;
    f = abs( f - l.m );
    f = clamp( f / l.contrast, 0.0, 1.0 );
    float blendFactor = smoothstep( 0.0, 1.0, f );
    return blendFactor * blendFactor * _SubpixelBlending;
}
struct EdgeData {
    bool isHorizontal;
    float pixelStep;
    float oppositeLuminance, gradient;
};
EdgeData DetermineEdge( float2 texSize, LuminanceData l ) {
    EdgeData e;
    float horizontal =
        abs( l.n + l.s - 2.0 * l.m ) * 2.0 +
        abs( l.ne + l.se - 2.0 * l.e ) +
        abs( l.nw + l.sw - 2.0 * l.w );
    float vertical =
        abs( l.e + l.w - 2.0 * l.m ) * 2.0 +
        abs( l.ne + l.nw - 2.0 * l.n ) +
        abs( l.se + l.sw - 2.0 * l.s );
    e.isHorizontal = horizontal >= vertical;
    float pLuminance = e.isHorizontal ? l.n : l.e;
    float nLuminance = e.isHorizontal ? l.s : l.w;
    float pGradient = abs( pLuminance - l.m );
    float nGradient = abs( nLuminance - l.m );
    e.pixelStep = e.isHorizontal ? texSize.y : texSize.x;
    if (pGradient < nGradient) {
        e.pixelStep = -e.pixelStep;
        e.oppositeLuminance = nLuminance;
        e.gradient = nGradient;
    } else {
        e.oppositeLuminance = pLuminance;
        e.gradient = pGradient;
    }
    return e;
}
float DetermineEdgeBlendFactor( texture2d<float> tex2D, sampler smp, float2 texSize, LuminanceData l, EdgeData e, float2 uv ) {
    float2 uvEdge = uv;
    float2 edgeStep;
    if (e.isHorizontal) {
        uvEdge.y += e.pixelStep * 0.5;
        edgeStep = float2( texSize.x, 0.0 );
    } else {
        uvEdge.x += e.pixelStep * 0.5;
        edgeStep = float2( 0.0, texSize.y );
    }
    float edgeLuminance = ( l.m + e.oppositeLuminance ) * 0.5;
    float gradientThreshold = e.gradient * 0.25;
    float2 puv = uvEdge + edgeStep * edgeSteps[0];
    float pLuminanceDelta = SampleLuminance( tex2D, smp, puv ) - edgeLuminance;
    bool pAtEnd = abs( pLuminanceDelta ) >= gradientThreshold;
    for ( int i = 1; i < EDGE_STEP_COUNT && !pAtEnd; i++ ) {
        puv += edgeStep * edgeSteps[i];
        pLuminanceDelta = SampleLuminance( tex2D, smp, puv ) - edgeLuminance;
        pAtEnd = abs( pLuminanceDelta ) >= gradientThreshold;
    }
    if ( !pAtEnd ) {
        puv += edgeStep * EDGE_GUESS;
    }
    float2 nuv = uvEdge - edgeStep * edgeSteps[0];
    float nLuminanceDelta = SampleLuminance( tex2D, smp, nuv ) - edgeLuminance;
    bool nAtEnd = abs( nLuminanceDelta ) >= gradientThreshold;
    for ( int i = 1; i < EDGE_STEP_COUNT && !nAtEnd; i++ ) {
        nuv -= edgeStep * edgeSteps[i];
        nLuminanceDelta = SampleLuminance( tex2D, smp, nuv ) - edgeLuminance;
        nAtEnd = abs( nLuminanceDelta ) >= gradientThreshold;
    }
    if ( !nAtEnd ) {
        nuv -= edgeStep * EDGE_GUESS;
    }
    float pDistance, nDistance;
    if ( e.isHorizontal ) {
        pDistance = puv.x - uv.x;
        nDistance = uv.x - nuv.x;
    } else {
        pDistance = puv.y - uv.y;
        nDistance = uv.y - nuv.y;
    }
    float shortestDistance;
    bool deltaSign;
    if ( pDistance <= nDistance ) {
        shortestDistance = pDistance;
        deltaSign = pLuminanceDelta >= 0.0;
    } else {
        shortestDistance = nDistance;
        deltaSign = nLuminanceDelta >= 0.0;
    }
    if ( deltaSign == ( l.m - edgeLuminance >= 0.0 ) ) {
        return 0.0;
    }
    return 0.5 - shortestDistance / ( pDistance + nDistance );
}
float4 ApplyFXAA( texture2d<float> tex2D, sampler smp, float2 texSize, float2 uv ) {
    LuminanceData luminance = SampleLuminanceNeighborhood( tex2D, smp, texSize, uv );
    if ( ShouldSkipPixel( luminance ) ) {
        return Sample( tex2D, smp, uv );
    }
    float pixelBlend = DeterminePixelBlendFactor( luminance );
    EdgeData edge = DetermineEdge( texSize, luminance );
    float edgeBlend = DetermineEdgeBlendFactor( tex2D, smp, texSize, luminance, edge, uv );
    float finalBlend = max( pixelBlend, edgeBlend );
    if (edge.isHorizontal) {
        uv.y += edge.pixelStep * finalBlend;
    } else {
        uv.x += edge.pixelStep * finalBlend;
    }
    return Sample( tex2D, smp, uv );
}
"""
let FXAA_FRAG = """
gl_FragColor = ApplyFXAA( t_tDiffuse, s_tDiffuse, u.resolution.xy, vUv );
"""
