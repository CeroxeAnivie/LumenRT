#ifndef LF_COMMON
#define LF_COMMON
#include "/lib/settings.glsl"
uniform mat4 gbufferModelView, gbufferModelViewInverse, gbufferProjection, gbufferProjectionInverse;
uniform mat4 gbufferPreviousProjection, gbufferPreviousModelView;
uniform mat4 shadowProjection, shadowModelView, shadowModelViewInverse;
uniform vec3 cameraPosition, previousCameraPosition, sunPosition, shadowLightPosition, skyColor, fogColor;
uniform float viewWidth, viewHeight, frameTimeCounter, frameTime, far, rainStrength, wetness, nightVision, blindness, darknessFactor;
uniform int frameCounter, worldTime, isEyeInWater, moonPhase, biome_precipitation;
uniform bool feetInWater, inSwimmingAnimation, vehicleInWater, isRiding, isSpectator;
uniform vec3 relativeEyePosition, relativeVehiclePosition, vehicleLookVector;
uniform float thunderStrength, temperature, endFlashIntensity;
uniform ivec2 eyeBrightnessSmooth;
uniform vec4 lightningBoltPosition;
const float PI = 3.14159265;
const ivec3 GRID = ivec3(96,64,96);
const ivec3 HALF_GRID = ivec3(48,32,48);
float sat(float v){return clamp(v,0.,1.);}
vec3 sat(vec3 v){return clamp(v,0.,1.);}
float sq(float x){return x*x;}
float pow5(float x){return sq(sq(x))*x;}
vec3 linearize(vec3 x){return pow(max(x,vec3(0.)),vec3(2.2));}
float lum(vec3 c){return dot(c,vec3(.2126,.7152,.0722));}
vec3 unit(vec3 x){return x*inversesqrt(max(dot(x,x),1e-12));}
vec2 pixel(){return 1./vec2(viewWidth,viewHeight);}
float hash12(vec2 p){vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float lfNoise(vec2 p){vec2 f=fract(p),i=floor(p);f=f*f*(3.-2.*f);return mix(mix(hash12(i),hash12(i+vec2(1,0)),f.x),mix(hash12(i+vec2(0,1)),hash12(i+1.),f.x),f.y);}
float fbm(vec2 p){mat2 m=mat2(1.65,1.21,-1.21,1.65);float a=lfNoise(p);p=m*p+13.4;a+=.5*lfNoise(p);p=m*p+3.7;return (a+.25*lfNoise(p))*.57143;}
float interleaved(vec2 pos){return fract(52.982*fract(dot(pos,vec2(.06711056,.00583715))));}
vec3 worldDir(vec3 v){return unit(mat3(gbufferModelViewInverse)*v);}
vec3 sunDir(){return worldDir(sunPosition);}
vec3 lightDir(){return worldDir(shadowLightPosition);}
float day(){return smoothstep(-.12,.23,sunDir().y);}
float dusk(){return 1.-smoothstep(.0,.38,abs(sunDir().y));}
vec3 viewAt(vec2 uv,float depth){vec4 q=gbufferProjectionInverse*vec4(uv*2.-1.,depth*2.-1.,1.);return q.xyz/max(q.w,1e-6);}
vec3 worldAt(vec2 uv,float depth){return (gbufferModelViewInverse*vec4(viewAt(uv,depth),1.)).xyz;}
vec3 eyeOrigin(){return gbufferModelViewInverse[3].xyz;}
vec3 projectPoint(vec3 p){vec4 q=gbufferProjection*gbufferModelView*vec4(p,1.);return q.xyz/max(.00001,q.w)*.5+.5;}
vec2 previousUV(vec3 w){vec4 p=gbufferPreviousProjection*gbufferPreviousModelView*vec4(w+(cameraPosition-previousCameraPosition),1.);return p.w>0.?p.xy/p.w*.5+.5:vec2(-1.);}
bool inside(vec2 uv){return all(greaterThan(uv,vec2(.001)))&&all(lessThan(uv,vec2(.999)));}
vec3 gridPoint(vec3 relative){return relative+fract(cameraPosition)+vec3(HALF_GRID);}
bool inGrid(ivec3 p){return all(greaterThanEqual(p,ivec3(0)))&&all(lessThan(p,GRID));}
ivec3 occupancyAt(ivec3 group){return group+ivec3(100,0,0);}
uint octantBit(ivec3 cell){ivec3 o=(cell>>1)&ivec3(1);return 1u<<uint(o.x+2*o.y+4*o.z);}
float gridWeight(vec3 p){vec3 b=vec3(HALF_GRID)-abs(p+fract(cameraPosition));return smoothstep(1.,9.,min(b.x,min(b.y,b.z)));}
vec3 shadowCoord(vec3 pos){vec4 s=shadowProjection*shadowModelView*vec4(pos,1.);return s.xyz/s.w*.5+.5;}
vec3 skyLight(){
#if LF_WORLD == -1
 return .16*linearize(fogColor)+vec3(.053,.017,.015);
#elif LF_WORLD == 1
 return vec3(.15,.145,.265);
#else
 return mix(vec3(.015,.026,.060),mix(vec3(.30,.47,.78),vec3(.41,.45,.48),rainStrength),day()) + vec3(.22,.085,.042)*dusk();
#endif
}
vec3 solarLight(){
#if LF_WORLD == -1
 return vec3(0.);
#elif LF_WORLD == 1
 return vec3(.38,.30,.62);
#else
 vec3 warm=mix(vec3(4.2,1.36,.43),vec3(4.3,3.93,3.40),smoothstep(.02,.54,sunDir().y));
 return mix(vec3(.09,.15,.29)*(1.-.13*float(min(moonPhase,8-moonPhase))),warm,day())*(1.-.89*rainStrength)*smoothstep(.015,.15,abs(sunDir().y));
#endif
}
#endif
