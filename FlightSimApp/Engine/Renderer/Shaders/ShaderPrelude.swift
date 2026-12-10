// MSL 호환 정의: three.js(GLSL) 청크 문법을 거의 그대로 쓰기 위한 전처리기 정의 모음
// (vec3 -> float3 별칭, mod/atan 2인자, texture2D(이름, uv) -> t_이름.sample(s_이름, uv) 등)
import Foundation

let MSLPrelude: String = #"""
#include <metal_stdlib>
using namespace metal;
typedef float2 vec2; typedef float3 vec3; typedef float4 vec4;
typedef float2x2 mat2; typedef float3x3 mat3; typedef float4x4 mat4;
typedef int2 ivec2; typedef int3 ivec3; typedef int4 ivec4;
typedef bool2 bvec2; typedef bool3 bvec3; typedef bool4 bvec4;
#define highp
#define mediump
#define lowp
#define discard discard_fragment()
#define inversesqrt rsqrt
#define dFdx dfdx
#define dFdy dfdy
#define lessThan(a,b) ((a)<(b))
#define lessThanEqual(a,b) ((a)<=(b))
#define greaterThan(a,b) ((a)>(b))
#define greaterThanEqual(a,b) ((a)>=(b))
#define texture2D(tex,uv) t_##tex.sample(s_##tex,(uv))
#define textureCube(tex,uv) t_##tex.sample(s_##tex,(uv))
#define texture2DLodEXT(tex,uv,lod) t_##tex.sample(s_##tex,(uv),level(lod))
#define textureCubeLodEXT(tex,uv,lod) t_##tex.sample(s_##tex,(uv),level(lod))
inline float mod(float x, float y) { return x - y * floor(x / y); }
inline float2 mod(float2 x, float y) { return x - y * floor(x / y); }
inline float3 mod(float3 x, float y) { return x - y * floor(x / y); }
inline float4 mod(float4 x, float y) { return x - y * floor(x / y); }
inline float2 mod(float2 x, float2 y) { return x - y * floor(x / y); }
inline float3 mod(float3 x, float3 y) { return x - y * floor(x / y); }
inline float4 mod(float4 x, float4 y) { return x - y * floor(x / y); }
inline float atan(float y, float x) { return atan2(y, x); }
inline float3x3 mat3_of(float4x4 m) { return float3x3(m[0].xyz, m[1].xyz, m[2].xyz); }
inline float3x3 mat3_of(float3x3 m) { return m; }
"""#
