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
bool playerDisplacesWater(){
 #if defined(MC_VERSION) && MC_VERSION < 12111
  // These releases do not report vehicle or foot contact. Do not infer a
  // boat from camera movement; the entity contact field remains available.
  return isEyeInWater==1;
 #else
  return feetInWater||inSwimmingAnimation||vehicleInWater;
 #endif
}
const float PI = 3.14159265;
const ivec3 GRID = ivec3(96,64,96);
const ivec3 HALF_GRID = ivec3(48,32,48);
const ivec3 OUTER_HALF=ivec3(128,64,128);
vec3 outerPos(vec3 p){return p+mod(cameraPosition,4.)+vec3(OUTER_HALF);}
bool outerInside(ivec3 c){return all(greaterThanEqual(c,ivec3(0)))&&all(lessThan(c,2*OUTER_HALF));}
ivec3 outerTile(ivec3 g){return ivec3(g.x+64*(g.z&3),g.y+32*((g.z>>2)&3),256+(g.z>>4));}
// Region 0..5 of the signature slab belongs to near lighting. The unused
// planes beyond it hold eight 16-block occupancy bits per 32-block brick.
ivec3 farBrick(ivec3 c){ivec3 b=c>>5;return ivec3(574+(b.x>>1),b.y+4*(b.x&1),6+b.z);}
const ivec3 OUTER_TOP=ivec3(574,0,14);
// 16 x 8 x 16 receiver groups, behind the cloud cache in the source image.
ivec3 outerLampGroup(ivec3 g){return ivec3(580+g.x+16*(g.z&1),g.y,12+(g.z>>1));}
ivec3 nearBrick(ivec3 c){return ivec3(574,8,6)+(c>>4);}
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
vec3 viewAt(vec2 uv,float depth){vec4 q=gbufferProjectionInverse*vec4((uv*2.-1.)/sceneScale,depth*2.-1.,1.);return q.xyz/max(q.w,1e-6);}
vec3 worldAt(vec2 uv,float depth){return (gbufferModelViewInverse*vec4(viewAt(uv,depth),1.)).xyz;}
vec3 eyeOrigin(){return gbufferModelViewInverse[3].xyz;}
vec3 projectPoint(vec3 p){vec4 q=gbufferProjection*gbufferModelView*vec4(p,1.);q.xy*=sceneScale;return q.xyz/max(.00001,q.w)*.5+.5;}
vec2 previousUV(vec3 w){vec4 p=gbufferPreviousProjection*gbufferPreviousModelView*vec4(w+(cameraPosition-previousCameraPosition),1.);return p.w>0.?p.xy/p.w*(.5*sceneScale)+.5:vec2(-1.);}
bool inScene(vec2 q){return all(lessThan(abs(q-.5),vec2(sceneScale*.499)));}
bool inside(vec2 uv){return all(greaterThan(uv,vec2(.001)))&&all(lessThan(uv,vec2(.999)));}
vec3 gridPoint(vec3 relative){return relative+fract(cameraPosition)+vec3(HALF_GRID);}
bool inGrid(ivec3 p){return all(greaterThanEqual(p,ivec3(0)))&&all(lessThan(p,GRID));}
ivec3 occupancyAt(ivec3 group){return group+ivec3(200,0,0);}
uint octantBit(ivec3 cell){ivec3 o=(cell>>1)&ivec3(1);return 1u<<uint(o.x+2*o.y+4*o.z);}
float gridWeight(vec3 p){vec3 b=vec3(HALF_GRID)-abs(p+fract(cameraPosition));return smoothstep(1.,9.,min(b.x,min(b.y,b.z)));}
// Separable logarithmic projection: keep the corners of the square map,
// but spend more texels near the camera. Z remains orthographic.
const float SHADOW_FOCUS=20.;
const float SHADOW_LOG=3.68950387;
vec2 shadowLens(vec2 q){return asinh(q*SHADOW_FOCUS)/SHADOW_LOG;}
vec2 shadowUnproject(vec2 uv){return sinh((uv*2.-1.)*SHADOW_LOG)/SHADOW_FOCUS;}
vec3 shadowCoord(vec3 pos){
 vec4 s=shadowProjection*shadowModelView*vec4(pos,1.);
 return vec3(shadowLens(s.xy/s.w),s.z/s.w)*.5+.5;
}
float moonFraction(){return .5+.5*cos(float(moonPhase)*PI*.25);}
float atmosphereMass(float h){return 1./sqrt(.0036+sq(max(0.,h)));}
vec3 solarTransmittance(float h){
 float mass=max(.0,atmosphereMass(h)-1.);
 float altitude=exp(-max(.0,cameraPosition.y-64.)*.0028);
 return exp(-vec3(.032,.077,.164)*mass*altitude);
}
vec3 skyLight(){
#if LF_WORLD == -1
 return .16*linearize(fogColor)+vec3(.053,.017,.015);
#elif LF_WORLD == 1
 return vec3(.15,.145,.265);
#else
 vec3 nightSky=vec3(.015,.026,.060)*mix(.36,1.,moonFraction());
 vec3 diffuseSky=mix(vec3(.30,.47,.78),vec3(.41,.45,.48),rainStrength);
 vec3 twilight=vec3(.074,.106,.197)*dusk()*(1.-.6*rainStrength);
 return mix(nightSky,diffuseSky,day())+twilight+vec3(.35,.42,.54)*lightningBoltPosition.w;
#endif
}
vec3 solarLight(){
#if LF_WORLD == -1
 return vec3(0.);
#elif LF_WORLD == 1
 return vec3(.38,.30,.62);
#else
 vec3 warm=mix(vec3(4.2,1.36,.43),vec3(4.3,3.93,3.40),smoothstep(.02,.54,sunDir().y));
 warm=mix(warm,vec3(4.45,4.08,3.82)*solarTransmittance(sunDir().y),.56);
 return mix(vec3(.09,.15,.29)*mix(.11,1.,moonFraction()),warm,day())*(1.-.89*rainStrength)*smoothstep(.015,.15,abs(sunDir().y));
#endif
}
#endif
