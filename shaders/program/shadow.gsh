#include "/lib/common.glsl"
#include "/lib/material.glsl"
#define LF_INSERT
#include "/lib/detail.glsl"
layout(triangles) in;
layout(triangle_strip,max_vertices=3) out;
in vec2 vertexUV[];
in vec4 vertexTint[];
in vec3 vertexPos[];
flat in int vertexFamily[];
flat in ivec3 parentCell[];
flat in int shapeFlags[];
out vec2 texUV;
out vec4 tint;
flat out int family;
uniform sampler2D gtexture;
layout(r32ui) uniform uimage3D lfTouch;
void capture(){
 vec3 a=vertexPos[0],b=vertexPos[1],c=vertexPos[2];
 vec3 mn=min(a,min(b,c)),mx=max(a,max(b,c));
 if(any(greaterThan(mn,vec3(DETAIL_HALF)))||any(lessThan(mx,-vec3(DETAIL_HALF))))return;
  int id=vertexFamily[0];
  bool distant=any(greaterThan(abs((mn+mx)*.5),vec3(24.,16.,24.)));
 ivec3 low,high;uint replace=0u;
#ifdef LF_TERRAIN
 if((passing(id)&&id!=4)||isMelt(id)||id==10||id==11||id==15||id==19||id==20)return;
  ivec3 owner=parentCell[0]-HALF_GRID+DETAIL_HALF;
  if(id==4||id==5){
   // Outside the near material band the existing leaf volume supplies
   // transmission. Do not link a wind-displaced mesh for every ray there.
   const float radius=RAY_STEPS>=40?22.:(RAY_STEPS>=28?15.:(RAY_STEPS>=20?10.:7.));
   vec3 centreOfPatch=(mn+mx)*.5;
   if(distant||dot(centreOfPatch,centreOfPatch)>radius*radius)return;
  }
  vec3 centre=vec3(owner-DETAIL_HALF)+.5-fract(cameraPosition);
 vec3 size=mx-mn;
  // Reject only full exterior faces, never a full-width internal panel
  // or sloped face. Tagged stairs also need their complete back and base.
  vec3 mid=abs((mn+mx)*.5-centre);
  bool exterior=any(lessThan(abs(mid-.5)+size,vec3(.001)));
  if((shapeFlags[0]&1)==0&&id!=4&&id!=5&&id!=18&&exterior&&dot(size,size)>1.999&&all(lessThan(mid,vec3(.501))))return;
  // Wind and overhanging model parts can extend outside their owning cell.
  // A neighbouring triangle must never erase a solid wall in that cell.
  if(any(greaterThan(size,vec3(4.))))return;
  low=min(owner,ivec3(floor(mn+fract(cameraPosition)+.0002))+DETAIL_HALF);
  high=max(owner,ivec3(floor(mx+fract(cameraPosition)-.0002))+DETAIL_HALF);
  if(any(greaterThan(high-low,ivec3(5))))return;
  replace=1u;
 #else
  if(any(greaterThan(mx-mn,vec3(4.))))return;
  // The reserved x=96 plane is cleared with the shadow grid every frame.
  // Sum triangle centres so rotating items do not create a light per face.
  int lamp=shapeFlags[0];
  if(lamp>=10&&lamp<=17){
   vec3 pos=(a+b+c)/3.;
   ivec3 tile=ivec3(floor((pos+cameraPosition)*.5));
   uvec3 tag=uvec3(tile)&63u;
   uint identity=(tag.x<<6u)|(tag.y<<12u)|(tag.z<<18u)|uint(lamp);
   int key=(tile.x*13+tile.z*7+tile.y*3+lamp*11)&31;
   for(int probe=0;probe<6;probe++,key=(key+1)&31){
   ivec3 slot=ivec3(96,32+key,0);
   uint owner=imageAtomicCompSwap(lfHeads,slot+ivec3(0,0,4),0u,identity);
   if(owner!=0u&&owner!=identity)continue;
   uvec3 fixedPos=uvec3(round((pos+64.)*256.));
   imageAtomicAdd(lfHeads,slot,fixedPos.x);
   imageAtomicAdd(lfHeads,slot+ivec3(0,0,1),fixedPos.y);
   imageAtomicAdd(lfHeads,slot+ivec3(0,0,2),fixedPos.z);
   imageAtomicAdd(lfHeads,slot+ivec3(0,0,3),1u);
   if(owner==0u){
    vec3 center=gridPoint(vec3(tile)*2.+1.-cameraPosition);
    ivec3 lo=max(ivec3(0),ivec3(floor((center-11.)/8.)));
    ivec3 hi=min(ivec3(11,7,11),ivec3(floor((center+11.)/8.)));
    for(int z=lo.z;z<=hi.z;z++)for(int y=lo.y;y<=hi.y;y++)for(int x=lo.x;x<=hi.x;x++)
     imageAtomicOr(lfHeads,dropMaskCell(ivec3(x,y,z)),1u<<uint(key));
   }
   break;
   }
  }
 low=ivec3(floor(mn+fract(cameraPosition)-.001))+DETAIL_HALF;
 high=ivec3(floor(mx+fract(cameraPosition)+.001))+DETAIL_HALF;
#endif
 Patch data;
  data.anchor=vec4(a,uintBitsToFloat(packUnorm4x8(vec4(vertexTint[0].rgb,0.25))));
 data.edgeU=vec4(b-a,uintBitsToFloat(packUnorm2x16(vertexUV[2])));
  data.edgeV=vec4(c-a,0.);
 data.info=uvec4(0u,replace,packUnorm2x16(vertexUV[0]),packUnorm2x16(vertexUV[1]));
 #ifndef LF_TERRAIN
  // Entity textures are bound only during submission. Store coverage in the
   // two unused UV words. Map the square into barycentric coordinates so
  // the same 64-bit mask also works for asymmetric, mirrored triangles.
   uvec2 mask=uvec2(0u);
   // Reuse three spare words for six RGB555 regions without extending the
   // geometry pool. All colours come from the existing coverage samples.
   vec4 region[6];for(int i=0;i<6;i++)region[i]=vec4(0.);
   bool flatTint=all(equal(vertexTint[0],vertexTint[1]))&&all(equal(vertexTint[0],vertexTint[2]));
   if(flatTint&&vertexTint[0].a<.32)return;
   for(int row=0;row<8;row++){
    float v=(float(row)+.5)*.125;
    uint rowMask=0u;
    for(int col=0;col<8;col++){
     float u=(float(col)+.5)*.125;
     float b2=v*(1.-u),b0=1.-u-b2;
     vec2 st=vertexUV[0]*b0+vertexUV[1]*u+vertexUV[2]*b2;
     vec4 dye=flatTint?vertexTint[0]:vertexTint[0]*b0+vertexTint[1]*u+vertexTint[2]*b2;
     vec4 texel=textureLod(gtexture,st,0.)*dye;
     if(texel.a<.32)continue;
     rowMask|=1u<<uint(col);
     int cell=(row>>2)*3+int(col>=2)+int(col>=4);
     region[cell]+=vec4(texel.rgb,1.)*(1.-u);
    }
    mask[row>>2]|=rowMask<<uint((row&3)*8);
   }
   bool partialAlpha=(mask.x&mask.y)!=0xffffffffu;
   if(partialAlpha&&dot(a,a)<100.&&all(greaterThanEqual(textureSize(gtexture,0),ivec2(16)))){
    // A single mask belongs to the triangle, shared by all its spatial links.
    uint index=imageAtomicAdd(lfHeads,ivec3(96,2,0),1u);
    if(index<16384u){
     bool visible=false;
     for(int page=0;page<2;page++){
      uvec4 words=uvec4(0u);
      for(int r=0;r<8;r++)for(int x=0;x<16;x++){
       float u=(float(x)+.5)/16.,v=(float(page*8+r)+.5)*(1.-u)/16.;
       vec2 st=vertexUV[0]*(1.-u-v)+vertexUV[1]*u+vertexUV[2]*v;
       float alpha=vertexTint[0].a*(1.-u-v)+vertexTint[1].a*u+vertexTint[2].a*v;
       vec4 sampleRGBA=textureLod(gtexture,st,0.);
       if(sampleRGBA.a*alpha>=.32){
        words[r>>1]|=1u<<uint((r&1)*16+x);
        int zone=page*3+int(x>=4)+int(x>=8);
        region[zone]+=vec4(sampleRGBA.rgb*(vertexTint[0].rgb*(1.-u-v)+vertexTint[1].rgb*u+vertexTint[2].rgb*v),1.)*(1.-u);
       }
      }
      closeMasks[2u*index+uint(page)]=words;visible=visible||any(notEqual(words,uvec4(0u)));
     }
     if(!visible)return;
     data.info.y=index+3u;
    }
   }
   if(data.info.y==0u&&(mask.x|mask.y)==0u)return;
   data.info.zw=mask;
   uvec3 colors=uvec3(0u);
   for(int i=0;i<6;i++){
    vec3 rgb=region[i].rgb/max(.0001,region[i].a);
    colors[i%3]|=(encodeVoxel(18,0.,rgb)&32767u)<<uint(15*(i/3));
   }
   // Exponent bits 01 prevent denormals and NaNs during SSBO transfer.
   colors=(colors&0x1fffffffu)|((colors&0x20000000u)<<2u)|0x20000000u;
   data.anchor.w=uintBitsToFloat(colors.x);data.edgeU.w=uintBitsToFloat(colors.y);data.edgeV.w=uintBitsToFloat(colors.z);
 // A separate contact mask keeps moving bodies out of the persistent wave state.
  #ifdef WAKE
  vec3 triangleCentre=(a+b+c)/3.+fract(cameraPosition);
  ivec3 contactCell=ivec3(floor(triangleCentre))+ivec3(24,16,24);
 ivec2 sub=ivec2(fract(triangleCentre.xz)*4.);
  if(all(greaterThanEqual(contactCell,ivec3(0)))&&all(lessThan(contactCell,ivec3(48,32,48))))imageAtomicOr(lfTouch,contactCell,1u<<uint(sub.x+4*sub.y));
  #endif
#endif
  // Changes inside an occupied cell matter too. Reserve one word per
  // 16-block region on the counter plane for a draw-order independent sum.
  ivec3 sector=clamp((low+high)/2,ivec3(0),GRID-1)>>4;
  uvec3 quant=uvec3(ivec3(round((a*3.+b*5.+c*7.)*128.)));
  uint signature=quant.x*0x92657e31u^quant.y*0x9e3779b9u^quant.z*0x85ebca6bu;
  imageAtomicAdd(lfHeads,ivec3(96,4+sector.x+6*sector.y,sector.z),signature^(signature>>11u));
  for(int z=low.z;z<=high.z;z++)for(int y=low.y;y<=high.y;y++)for(int x=low.x;x<=high.x;x++){
   ivec3 cell=ivec3(x,y,z);
   #ifdef LF_TERRAIN
    data.info.y=all(equal(cell,owner))?1u:2u;
   #endif
   linkPatch(cell,data);
  }
}
void main(){
 capture();
 for(int i=0;i<3;i++){
  gl_Position=gl_in[i].gl_Position;texUV=vertexUV[i];tint=vertexTint[i];family=vertexFamily[i];EmitVertex();
 }
 EndPrimitive();
}
