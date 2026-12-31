#ifndef LF_GEOMETRY
#define LF_GEOMETRY
#include "/lib/material.glsl"
uniform usampler3D lfGrid,lfLights;
// Face numbers: +X -X +Y -Y +Z -Z. The normal at a grazing corner is the first crossed axis.
int faceOf(vec3 n){
 vec3 a=abs(n);int axis=a.x>=max(a.y,a.z)?0:(a.y>=a.z?1:2);
 return 2*axis+(n[axis]<0.?1:0);
}
vec3 faceNormal(int face){
 vec3 axis=face<2?vec3(1,0,0):(face<4?vec3(0,1,0):vec3(0,0,1));
 return (face&1)==0?axis:-axis;
}
ivec3 faceAt(ivec3 cell,int face){return cell+ivec3(0,0,GRID.z*face);}
vec3 cellCenter(ivec3 c){return vec3(c-HALF_GRID)+.5-fract(cameraPosition);}
bool openVoxel(uint b){int id=voxelId(b);return b==0u||passing(id)||id==19||id==20;}
vec3 filterVoxel(uint b,float len){
 int id=voxelId(b);vec3 c=voxelTint(b);
 if(isWater(id))return exp(-waterExtinction(linearize(c))*len)*(bubbles(id)?.9:1.);
 if(clearSolid(id))return paneTransmission(id,c,len);
 return vec3(.48,.67,.31)*(.73+.27*c);
}
struct SurfaceHit { uint bits; ivec3 cell; vec3 normal; float t; vec3 filterRGB; };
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
  if(all(equal(c,source)))break;
  // Long paths: skip proven-empty chunks, never skip a filter, partial
  // block or light. Derive all crossings from the original DDA distances;
  // do not nudge the ray past a nearly coincident thin face.
  if(limit>5.5&&i>1&&limit-enter>1.75){
   ivec3 nextGroup=c>>2;
   if(any(notEqual(group,nextGroup))){group=nextGroup;occupied=texelFetch(lfLights,occupancyAt(group),0).r;}
   if((occupied&octantBit(c))==0u){
    int span=occupied==0u?4:2;
    ivec3 local=c&(span-1);
    ivec3 left=local+(ivec3(span-1)-2*local)*ivec3(greaterThan(dir,ivec3(0)));
    vec3 endEdge=edge+vec3(left)*dt;
    float exitT=min(endEdge.x,min(endEdge.y,endEdge.z));
    if(exitT>=limit)break;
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
  if(leave>=limit)break;
  vec3 axes=vec3(lessThanEqual(edge,vec3(leave)));ivec3 crossStep=ivec3(axes)*dir;
  enter=leave;edge+=axes*dt;c+=crossStep;n=-vec3(crossStep);
  if(!inGrid(c))break;
 }
 return hit;
}
vec3 segmentVisibility(vec3 a,vec3 b,ivec3 source){
 vec3 diff=b-a;float dist=length(diff);if(dist<.002)return vec3(1.);
 SurfaceHit h=intersectScene(a,diff/dist,28,dist-.001,source);
 return h.bits==0u?h.filterRGB:vec3(0.);
}
#endif
