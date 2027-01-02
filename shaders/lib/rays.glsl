#ifndef LF_RAYS
#define LF_RAYS
#include "/lib/transport.glsl"
#include "/lib/flux.glsl"
#include "/lib/sun_sample.glsl"
uniform int heldItemId, heldItemId2, heldBlockLightValue, heldBlockLightValue2;
vec3 sunVisibility(vec3 p,vec3 n,float sky,float rnd){
#if LF_WORLD == -1
 return vec3(0.);
#else
 vec3 s=shadowCoord(p);
 #if RAY_STEPS <= 20 && LF_WORLD == 0
 // Outside the useful footprint the rim is below a pixel. Do not issue
 // eight more samples only to replace them with skylight at the border.
 float edgeDistance=max(abs(s.x-.5),abs(s.y-.5));
 if(edgeDistance>=.499)return vec3(smoothstep(.78,1.,sky));
 #if RAY_STEPS <= 14
 if(dot(p,p)>(RAY_STEPS==14?400.:100.)){
  s.z-=abs(shadowProjection[2].z)*(.012+.00048*length(p));
  return mix(shadowSample(s),vec3(smoothstep(.78,1.,sky)),smoothstep(.41,.499,edgeDistance));
 }
 #endif
 #endif
 vec2 size=vec2(textureSize(shadowtex0,0));
 vec2 grid=s.xy*size-.5,base=floor(grid);
 vec2 w=mix(fract(grid),smoothstep(vec2(.09),vec2(.91),fract(grid)),.38);
 vec2 axis=vec2(shadowProjection[0].x,shadowProjection[1].y);
 vec2 plane=shadowUnproject(s.xy);
 vec3 normal=mat3(shadowModelView)*n;
 vec2 gradient=-normal.xy*sign(normal.z)/max(.18,abs(normal.z));
 float scale=abs(shadowProjection[2].z)*.5;
 vec3 vis=vec3(0.);float gap=0.;
 // Compare at exact texel centres before interpolation. The receive plane
 // follows slopes, so contact edges need only a small depth offset.
 for(int i=0;i<4;i++){
  vec2 side=vec2(i&1,i>>1);
  vec2 uv=(base+side+.5)/size;
  vec2 delta=(shadowUnproject(uv)-plane)/axis;
  float bias=.0075+.34*length(delta)+.005*(1.-abs(normal.z));
  float z=s.z+.5*shadowProjection[2].z*dot(gradient,delta)-bias*scale;
  vec2 weights=mix(1.-w,w,side);
  vis+=shadowSample(vec3(uv,z))*weights.x*weights.y;
   #if RAY_STEPS > 20
   float blocker=textureLod(shadowtex1,uv,0.).r;
   gap=max(gap,max(0.,z-blocker)/max(.00001,scale));
   #endif
 }
 // The inner edge is always dominant. Only a thin outer rim receives
 // finite-disc light, even when a distant tree shadows a close receiver.
  #if RAY_STEPS > 20
  float radius=mix(.18,.72,smoothstep(.03,3.8,gap));
 vec3 rim=vec3(0.);
 for(int i=0;i<4;i++){
  vec2 offset=(vec2(i&1,i>>1)*2.-1.)*radius/size;
  vec2 delta=(shadowUnproject(s.xy+offset)-plane)/axis;
  float z=s.z+.5*shadowProjection[2].z*dot(gradient,delta)-scale*(.013+.64*length(delta));
  rim+=shadowSample(vec3(s.xy+offset,z));
 }
  vis=mix(vis,rim*.25,.18);
  #endif
 float border=smoothstep(.41,.499,max(abs(s.x-.5),abs(s.y-.5)));
 #if LF_WORLD == 1
  sky=1.;
 #endif
 return mix(vis,vec3(smoothstep(.78,1.,sky)),border);
#endif
}
struct RayResult{vec3 rgb;vec3 transmittance;float distanceHit;float valid;};
RayResult traceGrid(vec3 p,vec3 d,int limitSteps,float rangeLimit,vec3 miss){
 SurfaceHit h=intersectScene(p,d,limitSteps,rangeLimit,ivec3(-1));
 if(h.bits==0u)return RayResult(miss*h.filterRGB,h.filterRGB,rangeLimit,0.);
 vec3 color=readRadiance(h,false)+voxelEmission(h.bits)*5.2*LAMP_GAIN;
 return RayResult(h.filterRGB*color,vec3(0.),h.t,1.);
}
vec3 heldLight(vec3 p,vec3 n){
#ifdef HAND_LIGHT
 int power=max(heldBlockLightValue,heldBlockLightValue2);
 if(power<1)return vec3(0.);
 bool left=heldBlockLightValue2>heldBlockLightValue;
 int id=left?heldItemId2:heldItemId;
 // Anchor at the shoulder. Rotating the offset by pitch can put the flame
 // inside the player's arm, blocking the entire path to the ground.
 vec3 right=unit(vec3(gbufferModelViewInverse[0].x,0.,gbufferModelViewInverse[0].z));
 vec3 forward=cross(vec3(0.,1.,0.),right);
 vec3 source=eyeOrigin()+right*(left?-.36:.36)+forward*.52-vec3(0.,.32,0.);
 vec3 l=source-p;float d2=dot(l,l);
 if(d2>=169.)return vec3(0.);
 float falloff=sq(1.-d2/169.)/(.86+d2);
 vec3 origin=p+n*.006;
 // A small flame subtends a finite angle. The projected footprint closes
 // at contact. Use a fixed disk so stationary shadows never crawl.
 vec3 axis=unit(l),u=unit(cross(axis,abs(axis.y)>.94?vec3(1,0,0):vec3(0,1,0)));
 vec3 v=cross(axis,u),T=vec3(0.);
 const int samples=RAY_STEPS>=40?6:(RAY_STEPS>=28?4:(RAY_STEPS>=20?3:2));
 for(int i=0;i<samples;i++){
  float a=6.2831853*(float(i)+.09)/float(samples);
  vec3 offset=.033*(cos(a)*u+sin(a)*v);
  T+=segmentVisibility(origin,source+offset,ivec3(-1));
 }
 T/=float(samples);
 return T*lampColor(id)*sq(float(power)/15.)*max(.04,dot(n,unit(l)))*7.2*LAMP_GAIN*falloff;
#else
 return vec3(0.);
#endif
}
#endif
