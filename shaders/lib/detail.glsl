#ifndef LF_DETAIL
#define LF_DETAIL
// Each list belongs to one world cell. A cleared head is also an empty
// list, so an unloaded entity cannot leave a stale intersection next frame.
const ivec3 DETAIL_HALF=HALF_GRID;
// 12 x 8 x 12 drop-light masks in unused rows of the cleared counter plane.
ivec3 dropMaskCell(ivec3 tile){
 int i=tile.x+12*tile.y+96*tile.z;
 return ivec3(96,32+(i&31),8+(i>>5));
}
const uint CORE_CAP=196608u,DETAIL_CAP=262144u;
struct Patch { vec4 anchor;vec4 edgeU;vec4 edgeV;uvec4 info; };
layout(std430,binding=0) buffer DetailPool {uvec4 closeMasks[32768];Patch patches[];};
bool detailInside(ivec3 c){return all(greaterThanEqual(c,ivec3(0)))&&all(lessThan(c,2*DETAIL_HALF));}
#ifdef LF_INSERT
layout(r32ui) uniform uimage3D lfHeads;
void linkPatch(ivec3 cell,Patch patchData){
 if(!detailInside(cell))return;
 // Reserve the original allocation for the core, independent of draw order.
 bool outer=any(greaterThanEqual(abs(cell-DETAIL_HALF),ivec3(24,16,24)));
 uint index=imageAtomicAdd(lfHeads,ivec3(96,outer?1:0,0),1u);
 if(index>=(outer?DETAIL_CAP-CORE_CAP:CORE_CAP))return;
 if(outer)index+=CORE_CAP;
 patchData.info.x=imageAtomicExchange(lfHeads,cell,index+1u);
 patches[index]=patchData;
}
#else
uniform usampler3D lfDetail;
uint detailHead(ivec3 c){
 c+=DETAIL_HALF-HALF_GRID;
 return detailInside(c)?texelFetch(lfDetail,c,0).r:0u;
}
bool detailHit(uint head,vec3 p,vec3 d,float lo,inout float hi,out vec3 normal,out uint color,out bool replacesCube){
 bool found=false;replacesCube=false;
 for(int k=0;k<160&&head>0u&&head<=DETAIL_CAP;k++){
  Patch face=patches[head-1u];head=face.info.x;
   replacesCube=replacesCube||face.info.y==1u;
  vec3 u=face.edgeU.xyz,v=face.edgeV.xyz;
  vec3 h=cross(d,v);float det=dot(u,h);if(abs(det)<1e-8)continue;
   float invDet=1./det;
   vec3 s=p-face.anchor.xyz;float a=dot(s,h)*invDet;
  if(a<-.00001||a>1.00001)continue;
   vec3 r=cross(s,u);float b=dot(d,r)*invDet;
  if(b<-.00001||a+b>1.00001)continue;
   float t=dot(v,r)*invDet;if(t<max(.00045,lo-.0001)||t>hi)continue;
    if(face.info.y==1u||face.info.y==2u){
    vec2 st=unpackUnorm2x16(face.info.z)*(1.-a-b)+unpackUnorm2x16(face.info.w)*a+unpackUnorm2x16(floatBitsToUint(face.edgeU.w))*b;
    vec4 sprite=textureLod(lfAtlas,st,0.);if(sprite.a<.32)continue;
     color=encodeVoxel(18,0.,sprite.rgb*unpackUnorm4x8(floatBitsToUint(face.anchor.w)).rgb);
   }else{
     vec2 ab=vec2(a,b/max(.00001,1.-a));
     ivec2 bin=clamp(ivec2(16.*ab),ivec2(0),ivec2(15));
     if(face.info.y>=3u){
      uint row=uint(bin.y),word=closeMasks[2u*(face.info.y-3u)+(row>>3u)][(row>>1u)&3u];
      if((word&(1u<<uint((bin.y&1)*16+bin.x)))==0u)continue;
     }
     bin>>=1;
     if(face.info.y==0u&&(face.info[2+(bin.y>>2)]&(1u<<uint((bin.y&3)*8+bin.x)))==0u)continue;
     uint pair=floatBitsToUint(bin.x<2?face.anchor.w:(bin.x<4?face.edgeU.w:face.edgeV.w));
     pair=(pair&0x1fffffffu)|((pair>>2u)&0x20000000u);
     color=(5u<<29u)|(18u<<18u)|((pair>>uint(15*(bin.y>>2)))&32767u);
   }
  normal=unit(cross(u,v))*sign(det);hi=t;found=true;
 }
 return found;
}
#endif
#endif
