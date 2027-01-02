#ifndef LF_GEOMETRY
#define LF_GEOMETRY
#include "/lib/material.glsl"
uniform usampler3D lfGrid;
#ifndef LF_LIGHTS_UNIFORM
#define LF_LIGHTS_UNIFORM
uniform usampler3D lfLights;
#endif
uniform sampler2D lfAtlas;
#include "/lib/detail.glsl"
#include "/lib/faces.glsl"
vec3 cellCenter(ivec3 c){return vec3(c-HALF_GRID)+.5-fract(cameraPosition);}
bool openVoxel(uint b){int id=voxelId(b);return b==0u||passing(id)||id==19||id==20;}
vec3 filterVoxel(uint b,float len){
 int id=voxelId(b);vec3 c=voxelTint(b);
 if(isWater(id))return exp(-waterExtinction(linearize(c))*len)*(bubbles(id)?.9:1.);
 if(clearSolid(id))return paneTransmission(id,c,len);
 return vec3(.48,.67,.31)*(.73+.27*c);
}
struct SurfaceHit { uint bits; ivec3 cell; vec3 normal; float t; vec3 filterRGB; };
// Measure the length inside contiguous transparent cells. Adjacent coloured
// panes can share an IOR without sharing their absorption spectrum.
float solidPath(vec3 p,vec3 d,int family,float limit,out vec3 transmission,out vec3 exitNormal){
 vec3 g=gridPoint(p);vec3 s=mix(vec3(-1.),vec3(1.),greaterThanEqual(d,vec3(0.)));
 vec3 dt=1./max(abs(d),vec3(1e-8));float t=0.;
 transmission=vec3(1.);exitNormal=vec3(0.);
 for(int i=0;i<24&&t<limit;i++){
  ivec3 c=ivec3(floor(g+d*(t+.0001)));if(!inGrid(c))break;
  uint b=texelFetch(lfGrid,c,0).r;if(voxelId(b)!=family)break;
  vec3 dist=(vec3(c)+max(s,vec3(0.))-g)*s*dt;
  dist=mix(dist,vec3(1e9),lessThan(abs(d),vec3(1e-8)));
  float endT=min(dist.x,min(dist.y,dist.z));
  float len=max(0.,min(limit,endT)-t);
  transmission*=paneTransmission(family,voxelTint(b),len);
  exitNormal=endT<limit?faceNormal(faceOf(s*vec3(lessThanEqual(dist,vec3(endT))))):vec3(0.);
  t=min(limit,max(endT,t+.0001));
 }
 return t;
}
#include "/lib/distant.glsl"
// A finite segment, not a ray of infinite length. A source cell is excluded only for a light query.
SurfaceHit intersectScene(vec3 p,vec3 d,int steps,float limit,ivec3 source){
 SurfaceHit hit=SurfaceHit(0u,ivec3(0),vec3(0.),limit,vec3(1.));
 vec3 origin=gridPoint(p);ivec3 c=ivec3(floor(origin));
 if(!inGrid(c)||limit<=0.)return hit;
 ivec3 dir=ivec3(mix(vec3(-1.),vec3(1.),greaterThanEqual(d,vec3(0.))));
 vec3 dt=1./max(abs(d),vec3(1e-7));
 vec3 edge=(.5+vec3(dir)*(.5-fract(origin)))*dt;
 edge=mix(edge,vec3(1e10),lessThan(abs(d),vec3(1e-7)));
 vec3 n=-d;float enter=0.;
 ivec3 group=ivec3(-1);uint occupied=255u;
 for(int i=0;i<steps;i++){
   bool endCell=all(equal(c,source));
  // Long paths: skip proven-empty chunks, never skip a filter, partial
  // block or light. Derive all crossings from the original DDA distances;
  // do not nudge the ray past a nearly coincident thin face.
  if(limit>5.5&&i>1&&limit-enter>1.75){
   ivec3 nextGroup=c>>2;
   if(any(notEqual(group,nextGroup))){group=nextGroup;occupied=texelFetch(lfLights,occupancyAt(group),0).r;}
   if((occupied&octantBit(c))==0u){
     int span=occupied==0u?4:2;
     if(occupied==0u&&limit-enter>5.){
      uint macroBits=texelFetch(lfLights,nearBrick(c),0).r;
      if(macroBits==0u)span=16;
      else if((macroBits&octantBit(c>>2))==0u)span=8;
     }
    ivec3 local=c&(span-1);
    ivec3 left=local+(ivec3(span-1)-2*local)*ivec3(greaterThan(dir,ivec3(0)));
    vec3 endEdge=edge+vec3(left)*dt;
    float exitT=min(endEdge.x,min(endEdge.y,endEdge.z));
     if(exitT>=limit)return hit;
    ivec3 jump=clamp(ivec3(floor((vec3(exitT)-edge)/dt))+1,ivec3(0),left);
    bvec3 exits=lessThanEqual(endEdge,vec3(exitT));
    jump+=(left+1-jump)*ivec3(exits);
    c+=dir*jump;edge+=dt*vec3(jump);enter=exitT;n=-vec3(dir)*vec3(exits);
    if(!inGrid(c))break;
    continue;
   }
  }
  float leave=min(limit,min(edge.x,min(edge.y,edge.z)));
  uint b=texelFetch(lfGrid,c,0).r;
  uint head=detailHead(c);
  if(head!=0u&&head<=DETAIL_CAP){
   float best=leave+.0001;vec3 N;uint tint;bool partial;
   if(detailHit(head,p,d,enter,best,N,tint,partial)){
    hit.bits=tint;hit.cell=c;hit.normal=N;hit.t=best;return hit;
   }
   if(partial)b=0u;
  }
   // Ignore only the emitter proxy, not an entity between it and the receiver.
   if(endCell)break;
   if(b!=0u&&leave>enter){
   int id=voxelId(b);
   if(passing(id))hit.filterRGB*=filterVoxel(b,leave-enter);
   else{
    bool solid=true;
    if(id==19||id==20){
     float y=origin.y-float(c.y);float a=y+d.y*enter,bb=y+d.y*leave;
     solid=id==19?min(a,bb)<.5:max(a,bb)>.5;
     if(solid&&((id==19&&a>.5)||(id==20&&a<.5))){enter=(.5-y)/d.y;n=vec3(0,id==19?1.:-1.,0);}
    }
    // Thin emitters are not full cubes. Clip against a centered proxy, including reflections.
    if((id==10||id==11||id==15)&&voxelPower(b)>0.){
     vec4 box=emitterBox(b);
     vec3 extent=box.xyz,rel=vec3(c)+.5+vec3(0.,box.w,0.)-origin;
     vec3 inv=dt*vec3(dir);vec3 a=rel*inv-extent*dt,z=rel*inv+extent*dt;
     float nearT=max(a.x,max(a.y,a.z));float farT=min(z.x,min(z.y,z.z));
     solid=nearT<min(farT,leave)&&farT>enter&&nearT>0.;
     if(solid){enter=max(enter,nearT);n=-vec3(dir)*vec3(greaterThanEqual(a,vec3(nearT)));}
    }
    if(solid&&(i>0||id==19||id==20||voxelPower(b)>.0)){
     hit.bits=b;hit.cell=c;hit.normal=faceNormal(faceOf(n));hit.t=enter;return hit;
    }
   }
  }
   if(leave>=limit)return hit;
  vec3 axes=vec3(lessThanEqual(edge,vec3(leave)));ivec3 crossStep=ivec3(axes)*dir;
  enter=leave;edge+=axes*dt;c+=crossStep;n=-vec3(crossStep);
  if(!inGrid(c))break;
 }
  // On exhaustion the next volume must resume at the last visited face,
  // not at the requested distance. The intervening cells are untested.
  hit.t=min(limit,enter);
  return hit;
}
vec3 segmentVisibility(vec3 a,vec3 b,ivec3 source){
 vec3 diff=b-a;float dist=length(diff);if(dist<.002)return vec3(1.);
 SurfaceHit h=intersectScene(a,diff/dist,28,dist-.001,source);
 return h.bits==0u?h.filterRGB:vec3(0.);
}
#endif
