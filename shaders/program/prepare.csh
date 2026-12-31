#include "/lib/common.glsl"
#include "/lib/material.glsl"
#include "/lib/emitters.glsl"
layout(r32ui) uniform readonly uimage3D lfCells;
layout(r32ui) uniform uimage3D lfSources;
void offer(ivec3 tile,uint rank){
 for(int i=0;i<4;i++){
  uint old=imageAtomicMax(lfSources,slotAt(tile,i),rank);
  if(old==0u||old==rank)return;
  rank=min(old,rank);
 }
}
void distribute(ivec3 cell,uint bits){
 vec3 e=voxelEmission(bits);float power=max(e.r,max(e.g,e.b));if(power<.012)return;
 ivec3 center=lightTile(cell);
 // Dense pools of lava use one representative per 2x2 surface patch, not a forest of point lights.
 if(isMelt(voxelId(bits))){
   // Choose the first available surface cell in each world-anchored 2x2.
   // A lone source/stream must not go dark just because it is on an odd tile.
   if(cell.y<GRID.y-1&&isMelt(voxelId(imageLoad(lfCells,cell+ivec3(0,1,0)).r)))return;
   ivec2 m=(cell.xz+tileShift().xz)&1;
   for(int k=0;k<m.x+2*m.y;k++){
    ivec3 q=cell+ivec3((k&1)-m.x,0,(k>>1)-m.y);
    if(!inGrid(q)||!isMelt(voxelId(imageLoad(lfCells,q).r)))continue;
    if(q.y==GRID.y-1||!isMelt(voxelId(imageLoad(lfCells,q+ivec3(0,1,0)).r)))return;
   }
  power*=.65;
 }
 ivec3 lo=max(center-3,ivec3(0)),hi=min(center+3,TILES-1);
 for(int z=lo.z;z<=hi.z;z++)for(int y=lo.y;y<=hi.y;y++)for(int x=lo.x;x<=hi.x;x++){
  ivec3 t=ivec3(x,y,z);vec3 delta=vec3(t*4-tileShift()-cell)+1.5;
  float d2=dot(delta,delta);if(d2>185.)continue;
  uint score=uint(clamp(round(power*4095./(1.+.08*d2)),1.,4095.));
  offer(t,(score<<20u)|sourceIndex(cell));
 }
}
layout(local_size_x=4,local_size_y=4,local_size_z=4) in;
const ivec3 workGroups = ivec3(24,16,24);
layout(rgba16f) uniform image3D lfFluxA;
layout(rgba16f) uniform image3D lfFluxB;
shared uint occupancy;
vec3 readFlux(ivec3 p){
 if(!inGrid(p))return vec3(0.);
 vec3 x=(frameCounter%2==0?imageLoad(lfFluxB,p):imageLoad(lfFluxA,p)).rgb;
 return any(isnan(x))||any(isinf(x))?vec3(0.):clamp(x,vec3(0.),vec3(6.));
}
void main(){
 ivec3 cell=ivec3(gl_GlobalInvocationID);
 if(gl_LocalInvocationIndex==0u)occupancy=0u;
 barrier();
 uint bits=imageLoad(lfCells,cell).r;
 if(bits!=0u)atomicOr(occupancy,octantBit(cell));
 barrier();
 if(gl_LocalInvocationIndex==0u)imageStore(lfSources,occupancyAt(ivec3(gl_WorkGroupID)),uvec4(occupancy));
 int id=voxelId(bits);
 vec3 light=voxelEmission(bits)*5.6;
 if(voxelPower(bits)>0.)distribute(cell,bits);
 bool openCell=bits==0u||passing(id)||id==19||id==20;
 if(openCell&&frameCounter>1){
  ivec3 p=cell+ivec3(floor(cameraPosition)-floor(previousCameraPosition));
  vec3 a=readFlux(p+ivec3(1,0,0)),b=readFlux(p-ivec3(1,0,0));
  vec3 c=readFlux(p+ivec3(0,1,0)),d=readFlux(p-ivec3(0,1,0));
  vec3 f=readFlux(p+ivec3(0,0,1)),g=readFlux(p-ivec3(0,0,1));
  vec3 strongest=max(max(max(a,b),max(c,d)),max(f,g));
  vec3 flux=mix(strongest,(a+b+c+d+f+g)/6.,.29)*.793;
  if(isWater(id))flux*=exp(-waterExtinction(linearize(voxelTint(bits))));
  if(clearSolid(id))flux*=paneTransmission(id,voxelTint(bits),1.);
  if(id==4||id==19||id==20)flux*=.46;
  light+=flux;
 }
 if(frameCounter%2==0)imageStore(lfFluxA,cell,vec4(light,1.));
 else imageStore(lfFluxB,cell,vec4(light,1.));
}
