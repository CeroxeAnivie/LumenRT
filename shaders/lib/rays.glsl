#ifndef LF_RAYS
#define LF_RAYS
#include "/lib/transport.glsl"
#include "/lib/flux.glsl"
#include "/lib/sun_sample.glsl"
uniform int heldItemId, heldItemId2, heldBlockLightValue, heldBlockLightValue2;
// A depth texel describes the receiver at its centre, not at the fragment.
// Project the receiver to each tap before applying exponential attenuation.
vec3 sunTransmission(vec3 p,vec3 plane,float scatter){
 vec3 s=shadowCoord(p);
 if(!inside(s.xy)||s.z<0.||s.z>1.)return vec3(0.);
 vec2 size=vec2(textureSize(shadowtex1,0)),grid=s.xy*size-.5;
 vec2 origin=shadowUnproject(s.xy),w=fract(grid);
 vec3 normal=mat3(shadowModelView)*plane;
 vec2 gradient=-normal.xy*sign(normal.z)/max(.001,abs(normal.z));
 vec3 extinction=mix(vec3(5.),vec3(.95,1.38,1.61),scatter),result=vec3(0.);
 float scale=.5*shadowProjection[2].z;
 for(int i=0;i<4;i++){
  vec2 side=vec2(i&1,i>>1),uv=(floor(grid)+side+.5)/size;
  vec2 delta=(shadowUnproject(uv)-origin)/vec2(shadowProjection[0].x,shadowProjection[1].y);
  float z=s.z+scale*dot(gradient,delta);
  float thickness=max(0.,z-textureLod(shadowtex1,uv,0.).r-.00017)/max(.00005,abs(scale));
  vec2 wt=mix(1.-w,w,side);
  result+=exp(-thickness*extinction)*wt.x*wt.y;
 }
 return result;
}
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
  if(dot(p,p)>(RAY_STEPS==14?400.:100.)&&abs(dot(n,lightDir()))>.35){
  s.z-=abs(shadowProjection[2].z)*(.012+.00048*length(p));
  return mix(shadowSample(s),vec3(smoothstep(.78,1.,sky)),smoothstep(.41,.499,edgeDistance));
 }
 #endif
 #endif
 vec2 size=vec2(textureSize(shadowtex0,0));
 vec2 grid=s.xy*size-.5,base=floor(grid);
 vec2 w=fract(grid);
 vec2 axis=vec2(shadowProjection[0].x,shadowProjection[1].y);
  vec2 plane=shadowUnproject(s.xy);
 vec3 normal=mat3(shadowModelView)*n;
  vec2 gradient=-normal.xy*sign(normal.z)/max(.025,abs(normal.z));
 float scale=abs(shadowProjection[2].z)*.5;
 vec3 vis=vec3(0.);float gap=0.,low=1.,high=0.;
 vec3 taps[4];
 // Compare at exact texel centres before interpolation. The receive plane
 // follows slopes, so contact edges need only a small depth offset.
 for(int i=0;i<4;i++){
  vec2 side=vec2(i&1,i>>1);
  vec2 uv=(base+side+.5)/size;
   vec2 delta=(shadowUnproject(uv)-plane)/axis;
  float bias=.0075+.34*length(delta)+.005*(1.-abs(normal.z));
  float z=s.z+.5*shadowProjection[2].z*dot(gradient,delta)-bias*scale;
  vec2 weights=mix(1.-w,w,side);
  float depth=0.;vec3 tap=vec3(1.);
  if(inside(uv)&&z>=0.&&z<=1.)tap=transmittedSun(vec3(uv,z),depth);
  taps[i]=tap;vis+=tap*weights.x*weights.y;
  float value=dot(tap,vec3(.25,.5,.25));
  low=min(low,value);high=max(high,value);gap=max(gap,depth);
 }
 // Fixed shadow-space lattice: no screen noise or frame-dependent rotation.
 // Extend the inner four only on mixed coverage, fading out at cell boundaries.
 float reach=RAY_STEPS<=10?10.:(RAY_STEPS<=14?20.:(RAY_STEPS<=20?36.:56.));
 float blend=(1.-smoothstep(.25,1.,dot(p,p)/(reach*reach)))
             *smoothstep(.025,.55,gap/max(.00001,scale))*smoothstep(.015,.22,high-low);
 // Reconstruct the opaque silhouette from parallel cross sections.
 // Integrate along its tangent, then restore the narrow normal transition.
 // Gather at fixed texel boundaries; leave transmission and grazing light alone.
 if(blend>.001&&low<.001&&high>.999&&abs(normal.z)>.35&&dot(p,p)<100.){
  vec2 slope=.5*shadowProjection[2].z*gradient/axis;
  vec2 origin=(base+1.)/size;
  vec2 stepUV=shadowUnproject(origin+1./size)-shadowUnproject(origin);
  vec2 dz=slope*stepUV;
  float z0=s.z-dot(w,dz)-scale*(.0075+.005*(1.-abs(normal.z))+.34*length(stepUV/axis));
  vec2 g=vec2(0.);float area=0.;
  const int blocks=RAY_STEPS<=14?2:3;
  for(int j=0;j<blocks*blocks;j++){
   vec2 offset=vec2(j%blocks,j/blocks)*2.-float(blocks-1);
   vec4 depths=textureGather(shadowtex1,origin+offset/size,0).wzxy;
   vec4 lit=step(vec4(z0+dot(offset,dz))+vec4(0.,dz.x,dz.y,dz.x+dz.y),depths);
   area+=dot(lit,vec4(1.));
   g.x+=dot(lit,offset.x+vec4(-.5,.5,-.5,.5));
   g.y+=dot(lit,offset.y+vec4(-.5,-.5,.5,.5));
  }
  float strength=max(abs(g.x),abs(g.y));
  float radius=float(blocks);
  vec2 normal2=clamp(g/max(.001,radius*(4.*radius*radius-1.)/6.),-1.,1.);
  if(abs(g.x)>abs(g.y))normal2.x=sign(g.x);else normal2.y=sign(g.y);
  float signedDist=dot(normal2,w-.5)+area/(2.*radius)-radius;
  float fitted=smoothstep(-.52,.52,signedDist);
  float trust=smoothstep(.4,.66,strength/(radius*radius*radius))*(1.-smoothstep(36.,100.,dot(p,p)));
  vis=mix(vis,vec3(fitted),blend*trust);
 }else if(blend>.001){
  vec3 sum=vec3(0.);float total=0.;
  const int count=RAY_STEPS<=14?8:12;
  for(int i=0;i<count;i++){
   vec2 side=vec2(i&1,(i>>1)&1);
   if(i>=4){
    bool horizontal=i<8;
    if(count==8){horizontal=i<6;side=vec2(i&1);}
    if(horizontal)side.x=count==8?(w.x<.5?-1.:2.):3.*side.x-1.;
    else side.y=count==8?(w.y<.5?-1.:2.):3.*side.y-1.;
   }
   vec2 d=side-w;
   float weight=max(0.,1.-dot(d,d)/(count==8?2.25:3.24));weight*=weight;
   vec3 sampleVis;
   if(i<4)sampleVis=taps[i];
   else{
    vec2 uv=(base+side+.5)/size,delta=(shadowUnproject(uv)-plane)/axis;
    float z=s.z+.5*shadowProjection[2].z*dot(gradient,delta)-scale*(.0075+.34*length(delta)+.005*(1.-abs(normal.z)));
    sampleVis=shadowSample(vec3(uv,z));
   }
   sum+=sampleVis*weight;total+=weight;
  }
  // Keep the bilinear endpoints intact when the adjacent cell is uniform.
  float coverage=clamp((dot(vis,vec3(.25,.5,.25))-low)/max(.001,high-low),0.,1.);
  float edge=4.*coverage*(1.-coverage);
  vis=mix(vis,sum/total,.78*blend*edge);
 }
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
