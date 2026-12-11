// SMAAPass 셰이더 (three.js examples/jsm/shaders/SMAAShader.js 의 GLSL 을 MSL 로 이식)
import Foundation

let SMAA_COMMON_PARS = """
float4 rtS( texture2d<float> t, sampler smp, float2 uv ) {
    return t.sample( smp, float2( uv.x, 1.0 - uv.y ), level( 0.0 ) );
}

"""

let SMAA_EDGES_VERT = """
vUv = uv;
vOffset[ 0 ] = vUv.xyxy + u.resolution.xyxy * float4( -1.0, 0.0, 0.0,  1.0 );
vOffset[ 1 ] = vUv.xyxy + u.resolution.xyxy * float4(  1.0, 0.0, 0.0, -1.0 );
vOffset[ 2 ] = vUv.xyxy + u.resolution.xyxy * float4( -2.0, 0.0, 0.0,  2.0 );
gl_Position = projectionMatrix * modelViewMatrix * float4( position, 1.0 );
"""

let SMAA_EDGES_PARS = """
float4 SMAAColorEdgeDetectionPS( float2 texcoord, float4 offset0, float4 offset1, float4 offset2, texture2d<float> colorTex, sampler smp ) {
    float2 threshold = float2( SMAA_THRESHOLD, SMAA_THRESHOLD );
    float4 delta;
    float3 C = rtS( colorTex, smp, texcoord ).rgb;
    float3 Cleft = rtS( colorTex, smp, offset0.xy ).rgb;
    float3 t = abs( C - Cleft );
    delta.x = max( max( t.r, t.g ), t.b );
    float3 Ctop = rtS( colorTex, smp, offset0.zw ).rgb;
    t = abs( C - Ctop );
    delta.y = max( max( t.r, t.g ), t.b );
    float2 edges = step( threshold, delta.xy );
    if ( dot( edges, float2( 1.0, 1.0 ) ) == 0.0 )
        discard_fragment();
    float3 Cright = rtS( colorTex, smp, offset1.xy ).rgb;
    t = abs( C - Cright );
    delta.z = max( max( t.r, t.g ), t.b );
    float3 Cbottom  = rtS( colorTex, smp, offset1.zw ).rgb;
    t = abs( C - Cbottom );
    delta.w = max( max( t.r, t.g ), t.b );
    float maxDelta = max( max( max( delta.x, delta.y ), delta.z ), delta.w );
    float3 Cleftleft  = rtS( colorTex, smp, offset2.xy ).rgb;
    t = abs( C - Cleftleft );
    delta.z = max( max( t.r, t.g ), t.b );
    float3 Ctoptop = rtS( colorTex, smp, offset2.zw ).rgb;
    t = abs( C - Ctoptop );
    delta.w = max( max( t.r, t.g ), t.b );
    maxDelta = max( max( maxDelta, delta.z ), delta.w );
    edges.xy *= step( 0.5 * maxDelta, delta.xy );
    return float4( edges, 0.0, 0.0 );
}
"""
let SMAA_EDGES_FRAG = """
gl_FragColor = SMAAColorEdgeDetectionPS( vUv, vOffset[ 0 ], vOffset[ 1 ], vOffset[ 2 ], t_tDiffuse, s_tDiffuse );
"""

let SMAA_WEIGHTS_VERT = """
vUv = uv;
vPixcoord = vUv / u.resolution;
vOffset[ 0 ] = vUv.xyxy + u.resolution.xyxy * float4( -0.25, 0.125, 1.25, 0.125 );
vOffset[ 1 ] = vUv.xyxy + u.resolution.xyxy * float4( -0.125, 0.25, -0.125, -1.25 );
vOffset[ 2 ] = float4( vOffset[ 0 ].xz, vOffset[ 1 ].yw ) + float4( -2.0, 2.0, -2.0, 2.0 ) * u.resolution.xxyy * float( SMAA_MAX_SEARCH_STEPS );
gl_Position = projectionMatrix * modelViewMatrix * float4( position, 1.0 );
"""

let SMAA_WEIGHTS_PARS = """
float SMAASearchLength( texture2d<float> searchTex, sampler ssmp, float2 e, float bias, float scale ) {
    e.r = bias + e.r * scale;
    return 255.0 * searchTex.sample( ssmp, e, level( 0.0 ) ).r;
}
float SMAASearchXLeft( texture2d<float> edgesTex, sampler esmp, texture2d<float> searchTex, sampler ssmp, float2 texcoord, float end, float2 resolution ) {
    float2 e = float2( 0.0, 1.0 );
    for ( int i = 0; i < SMAA_MAX_SEARCH_STEPS; i ++ ) {
        e = rtS( edgesTex, esmp, texcoord ).rg;
        texcoord -= float2( 2.0, 0.0 ) * resolution;
        if ( ! ( texcoord.x > end && e.g > 0.8281 && e.r == 0.0 ) ) break;
    }
    texcoord.x += 0.25 * resolution.x;
    texcoord.x += resolution.x;
    texcoord.x += 2.0 * resolution.x;
    texcoord.x -= resolution.x * SMAASearchLength( searchTex, ssmp, e, 0.0, 0.5 );
    return texcoord.x;
}
float SMAASearchXRight( texture2d<float> edgesTex, sampler esmp, texture2d<float> searchTex, sampler ssmp, float2 texcoord, float end, float2 resolution ) {
    float2 e = float2( 0.0, 1.0 );
    for ( int i = 0; i < SMAA_MAX_SEARCH_STEPS; i ++ ) {
        e = rtS( edgesTex, esmp, texcoord ).rg;
        texcoord += float2( 2.0, 0.0 ) * resolution;
        if ( ! ( texcoord.x < end && e.g > 0.8281 && e.r == 0.0 ) ) break;
    }
    texcoord.x -= 0.25 * resolution.x;
    texcoord.x -= resolution.x;
    texcoord.x -= 2.0 * resolution.x;
    texcoord.x += resolution.x * SMAASearchLength( searchTex, ssmp, e, 0.5, 0.5 );
    return texcoord.x;
}
float SMAASearchYUp( texture2d<float> edgesTex, sampler esmp, texture2d<float> searchTex, sampler ssmp, float2 texcoord, float end, float2 resolution ) {
    float2 e = float2( 1.0, 0.0 );
    for ( int i = 0; i < SMAA_MAX_SEARCH_STEPS; i ++ ) {
        e = rtS( edgesTex, esmp, texcoord ).rg;
        texcoord += float2( 0.0, 2.0 ) * resolution;
        if ( ! ( texcoord.y > end && e.r > 0.8281 && e.g == 0.0 ) ) break;
    }
    texcoord.y -= 0.25 * resolution.y;
    texcoord.y -= resolution.y;
    texcoord.y -= 2.0 * resolution.y;
    texcoord.y += resolution.y * SMAASearchLength( searchTex, ssmp, e.gr, 0.0, 0.5 );
    return texcoord.y;
}
float SMAASearchYDown( texture2d<float> edgesTex, sampler esmp, texture2d<float> searchTex, sampler ssmp, float2 texcoord, float end, float2 resolution ) {
    float2 e = float2( 1.0, 0.0 );
    for ( int i = 0; i < SMAA_MAX_SEARCH_STEPS; i ++ ) {
        e = rtS( edgesTex, esmp, texcoord ).rg;
        texcoord -= float2( 0.0, 2.0 ) * resolution;
        if ( ! ( texcoord.y < end && e.r > 0.8281 && e.g == 0.0 ) ) break;
    }
    texcoord.y += 0.25 * resolution.y;
    texcoord.y += resolution.y;
    texcoord.y += 2.0 * resolution.y;
    texcoord.y -= resolution.y * SMAASearchLength( searchTex, ssmp, e.gr, 0.5, 0.5 );
    return texcoord.y;
}
float2 SMAAArea( texture2d<float> areaTex, sampler asmp, float2 dist, float e1, float e2, float offset ) {
    float2 texcoord = float( SMAA_AREATEX_MAX_DISTANCE ) * round( 4.0 * float2( e1, e2 ) ) + dist;
    texcoord = SMAA_AREATEX_PIXEL_SIZE * texcoord + ( 0.5 * SMAA_AREATEX_PIXEL_SIZE );
    texcoord.y += SMAA_AREATEX_SUBTEX_SIZE * offset;
    return areaTex.sample( asmp, texcoord, level( 0.0 ) ).rg;
}
float4 SMAABlendingWeightCalculationPS( float2 texcoord, float2 pixcoord, float4 offset0, float4 offset1, float4 offset2,
        texture2d<float> edgesTex, sampler esmp, texture2d<float> areaTex, sampler asmp, texture2d<float> searchTex, sampler ssmp, int4 subsampleIndices, float2 resolution ) {
    float4 weights = float4( 0.0, 0.0, 0.0, 0.0 );
    float2 e = rtS( edgesTex, esmp, texcoord ).rg;
    if ( e.g > 0.0 ) {
        float2 d;
        float2 coords;
        coords.x = SMAASearchXLeft( edgesTex, esmp, searchTex, ssmp, offset0.xy, offset2.x, resolution );
        coords.y = offset1.y;
        d.x = coords.x;
        float e1 = rtS( edgesTex, esmp, coords ).r;
        coords.x = SMAASearchXRight( edgesTex, esmp, searchTex, ssmp, offset0.zw, offset2.y, resolution );
        d.y = coords.x;
        d = d / resolution.x - pixcoord.x;
        float2 sqrt_d = sqrt( abs( d ) );
        coords.y -= 1.0 * resolution.y;
        float e2 = rtS( edgesTex, esmp, coords + 1.0 * resolution ).r;
        weights.rg = SMAAArea( areaTex, asmp, sqrt_d, e1, e2, float( subsampleIndices.y ) );
    }
    if ( e.r > 0.0 ) {
        float2 d;
        float2 coords;
        coords.y = SMAASearchYUp( edgesTex, esmp, searchTex, ssmp, offset1.xy, offset2.z, resolution );
        coords.x = offset0.x;
        d.x = coords.y;
        float e1 = rtS( edgesTex, esmp, coords ).g;
        coords.y = SMAASearchYDown( edgesTex, esmp, searchTex, ssmp, offset1.zw, offset2.w, resolution );
        d.y = coords.y;
        d = d / resolution.y - pixcoord.y;
        float2 sqrt_d = sqrt( abs( d ) );
        coords.y -= 1.0 * resolution.y;
        float e2 = rtS( edgesTex, esmp, coords + 0.0 * resolution ).g;
        weights.ba = SMAAArea( areaTex, asmp, sqrt_d, e1, e2, float( subsampleIndices.x ) );
    }
    return weights;
}
"""
let SMAA_WEIGHTS_FRAG = """
gl_FragColor = SMAABlendingWeightCalculationPS( vUv, vPixcoord, vOffset[ 0 ], vOffset[ 1 ], vOffset[ 2 ], t_tDiffuse, s_tDiffuse, t_tArea, s_tArea, t_tSearch, s_tSearch, int4( 0 ), u.resolution );
"""

let SMAA_BLEND_VERT = """
vUv = uv;
vOffset[ 0 ] = vUv.xyxy + u.resolution.xyxy * float4( -1.0, 0.0, 0.0, 1.0 );
vOffset[ 1 ] = vUv.xyxy + u.resolution.xyxy * float4( 1.0, 0.0, 0.0, -1.0 );
gl_Position = projectionMatrix * modelViewMatrix * float4( position, 1.0 );
"""
let SMAA_BLEND_PARS = """
float4 SMAANeighborhoodBlendingPS( float2 texcoord, float4 offset0, float4 offset1, texture2d<float> colorTex, sampler csmp, texture2d<float> blendTex, sampler bsmp, float2 resolution ) {
    float4 a;
    a.xz = rtS( blendTex, bsmp, texcoord ).xz;
    a.y = rtS( blendTex, bsmp, offset1.zw ).g;
    a.w = rtS( blendTex, bsmp, offset1.xy ).a;
    if ( dot( a, float4( 1.0, 1.0, 1.0, 1.0 ) ) < 1e-5 ) {
        return rtS( colorTex, csmp, texcoord );
    } else {
        float2 offset;
        offset.x = a.a > a.b ? a.a : -a.b;
        offset.y = a.g > a.r ? -a.g : a.r;
        if ( abs( offset.x ) > abs( offset.y ) ) {
            offset.y = 0.0;
        } else {
            offset.x = 0.0;
        }
        float4 C = rtS( colorTex, csmp, texcoord );
        texcoord += sign( offset ) * resolution;
        float4 Cop = rtS( colorTex, csmp, texcoord );
        float s = abs( offset.x ) > abs( offset.y ) ? abs( offset.x ) : abs( offset.y );
        C.xyz = pow( C.xyz, float3( 2.2 ) );
        Cop.xyz = pow( Cop.xyz, float3( 2.2 ) );
        float4 mixed = mix( C, Cop, s );
        mixed.xyz = pow( mixed.xyz, float3( 1.0 / 2.2 ) );
        return mixed;
    }
}
"""
let SMAA_BLEND_FRAG = """
gl_FragColor = SMAANeighborhoodBlendingPS( vUv, vOffset[ 0 ], vOffset[ 1 ], t_tColor, s_tColor, t_tDiffuse, s_tDiffuse, u.resolution );
"""
