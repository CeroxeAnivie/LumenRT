#include "/lib/common.glsl"
#include "/lib/material.glsl"
#include "/lib/emitters.glsl"
#define LF_BUILD_SHADOW_FIELD
#include "/lib/sky.glsl"
layout(r32ui) uniform readonly uimage3D lfCells;
layout(r32ui) uniform uimage3D lfSources;
uniform usampler3D lfDetail,lfDistant;
void offer(ivec3 tile,uint rank){
 for(int i=0;i<SOURCE_SLOTS;i++){
  uint old=imageAtomicMax(lfSources,slotAt(tile,i),rank);
  if(old==0u||old==rank)return;
  rank=min(old,rank);
 }
 // Only evictions allocate a spill bit. Multiple evicted lamps in one
 // cluster share the bit; the member mask recovers their exact coordinates.
 ivec3 d=lightTile(fromIndex(rank))-tile+3;
 int index=d.x+7*d.y+49*d.z;
 uint prev=imageAtomicOr(lfSources,clusterAt(tile,index>>5),1u<<uint(index&31));
 if(prev==0u)imageAtomicOr(lfSources,spillAt(tile),1u<<uint(index>>5));
}
void distribute(ivec3 cell,uint bits,vec3 e){
 float power=max(e.r,max(e.g,e.b));if(power<.012)return;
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
 ivec3 within=(cell+tileShift())&3;
 int member=within.x+4*within.y+16*within.z;
 imageAtomicOr(lfSources,membersAt(center,member>>5),1u<<uint(member&31));
 ivec3 lo=max(center-3,ivec3(0)),hi=min(center+3,TILES-1);
 vec3 origin=vec3(-tileShift()-cell)+1.5;
 for(int z=lo.z;z<=hi.z;z++)for(int y=lo.y;y<=hi.y;y++){
  float yz=sq(float(z*4)+origin.z)+sq(float(y*4)+origin.y);
  if(yz>185.)continue;
  for(int x=lo.x;x<=hi.x;x++){
  ivec3 t=ivec3(x,y,z);
  float d2=yz+sq(float(x*4)+origin.x);if(d2>185.)continue;
  uint score=uint(clamp(round(power*4095./(1.+.08*d2)),1.,4095.));
  offer(t,(score<<20u)|sourceIndex(cell));
  }
 }
}
layout(local_size_x=4,local_size_y=4,local_size_z=4) in;
const ivec3 workGroups = ivec3(24,16,24);
layout(rgba16f) uniform image3D lfFluxA;
layout(rgba16f) uniform image3D lfFluxB;
shared uint occupancy,signature;
vec3 readFlux(ivec3 p){
 if(!inGrid(p))return vec3(0.);
 vec3 x=(frameCounter%2==0?imageLoad(lfFluxB,p):imageLoad(lfFluxA,p)).rgb;
 return any(isnan(x))||any(isinf(x))?vec3(0.):clamp(x,vec3(0.),vec3(6.));
}
void main(){
 ivec3 cell=ivec3(gl_GlobalInvocationID);
 #if LF_WORLD == 0 && CLOUD_STEPS > 0
 if(cell.y<4&&cameraPosition.y<=173.){
  ivec2 tile=cell.xz+96*ivec2(cell.y&1,cell.y>>1);
  float transmission=integrateCloudShadow(vec3(tile.x-96,0,tile.y-96)*2.);
  imageStore(lfSources,cloudSlot(tile),uvec4(floatBitsToUint(transmission)));
 }
 #endif
 // One thread per 4-block far tile. Build the upper index after all
 // geometry writes; no additional terrain atomics or volume clears.
 if(all(lessThan(cell,ivec3(64,32,64)))){
  uint mask=texelFetch(lfDistant,outerTile(cell),0).r;
  if(mask!=0u){
   imageAtomicOr(lfSources,farBrick(cell*4),octantBit(cell>>1));
   imageAtomicMax(lfSources,OUTER_TOP,uint((cell.y+1)*4));
   // Mark every group whose 5x5x5 tile search can reach this emitter.
   if(texelFetch(lfDistant,outerTile(cell)+ivec3(0,0,4),0).r!=0u){
    ivec3 first=max(cell-2,ivec3(0))>>2,last=min(cell+2,ivec3(63,31,63))>>2;
    for(int z=first.z;z<=last.z;z++)for(int y=first.y;y<=last.y;y++)for(int x=first.x;x<=last.x;x++)
     imageAtomicOr(lfSources,outerLampGroup(ivec3(x,y,z)),1u);
   }
  }
 }
 if(gl_LocalInvocationIndex==0u){occupancy=0u;signature=0u;}
 barrier();
 uint bits=imageLoad(lfCells,cell).r;
 bool detail=texelFetch(lfDetail,cell,0).r!=0u;
 if(bits!=0u||detail){
  atomicOr(occupancy,octantBit(cell));
  uint key=(bits&0xffff8000u)^sourceIndex(cell)*0x9e3779b9u;
  if(passing(voxelId(bits))||voxelPower(bits)>0.)key^=bits&0x739cu;
  if(detail)key^=0x75a3d2fbu;
  key=(key^(key>>16u))*0x85ebca6bu;atomicXor(signature,key^(key>>13u));
 }
 barrier();
 if(gl_LocalInvocationIndex==0u)imageStore(lfSources,occupancyAt(ivec3(gl_WorkGroupID)),uvec4(occupancy));
 if(gl_LocalInvocationIndex==0u){
  if(occupancy!=0u)imageAtomicOr(lfSources,nearBrick(cell),octantBit(cell>>2));
  ivec3 sector=cell>>4;
  uint digest=signature;
  if(all(equal(cell&15,ivec3(0))))digest^=texelFetch(lfDetail,ivec3(96,4+sector.x+6*sector.y,sector.z),0).r;
  if(digest!=0u)imageAtomicXor(lfSources,signatureAt(sector),digest);
 }
 int id=voxelId(bits);
 vec3 emission=voxelEmission(bits);
 vec3 light=emission*5.6;
 if(voxelPower(bits)>0.)distribute(cell,bits,emission);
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
