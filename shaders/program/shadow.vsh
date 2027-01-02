#include "/lib/common.glsl"
#include "/lib/material.glsl"
#include "/lib/faces.glsl"
#include "/lib/hydro.glsl"
#ifdef LF_TERRAIN
in vec4 mc_Entity;
in vec4 at_midBlock;
in vec2 mc_midTexCoord;
uniform sampler2D gtexture;
#ifdef LAB_PBR
uniform sampler2D specular;
#endif
layout(r32ui) uniform uimage3D lfCells,lfFaceData,lfFaceUV,lfOuter;
#else
uniform int entityId,currentRenderedItemId;
#endif
out vec2 vertexUV;
out vec4 vertexTint;
flat out int vertexFamily;
out vec3 vertexPos;
flat out ivec3 parentCell;
flat out int shapeFlags;
#define texUV vertexUV
#define tint vertexTint
#define family vertexFamily
void main(){
 vec4 v=gl_ModelViewMatrix*gl_Vertex;
 texUV=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
 tint=gl_Color;family=0;parentCell=ivec3(-1);shapeFlags=0;
#ifndef LF_TERRAIN
 int lamp=currentRenderedItemId&63;
 if(entityId==301&&currentRenderedItemId>0&&lamp>=10&&lamp<=17)shapeFlags=lamp;
#endif
#ifdef LF_TERRAIN
 vec3 p=(shadowModelViewInverse*v).xyz;
  int model=max(int(mc_Entity.x+.5),0);family=model&63;shapeFlags=model>>8;
 vec3 mid=at_midBlock.xyz/64.;
  ivec3 c=ivec3(floor(gridPoint(p+mid)));
 parentCell=c;
  vec3 N=unit(mat3(shadowModelViewInverse)*gl_NormalMatrix*gl_Normal);
  int modelFamily=family;family=contentId(family,at_midBlock.y,N.y);
   float sourceLevel=blockEmission(model,family,at_midBlock.w);
   float power=pot(modelFamily)&&family==0?0.:glowLevel(family,sourceLevel);
 ivec3 outer=ivec3(floor(outerPos(p+mid)));
 // A rectangular atlas quad has one extreme corner in the lower UV
 // quadrant. Identical atlas-centre writes from its other corners contend
 // on the same voxels. Retain both sides of rotated or degenerate UVs.
 vec2 tileDelta=texUV-mc_midTexCoord;
 bool opposite=all(greaterThan(abs(tileDelta),vec2(.0000001)))&&tileDelta.x>0.;
 if(!opposite&&outerInside(outer)&&family!=5&&family!=18){
  vec3 base=textureLod(gtexture,mc_midTexCoord,2.).rgb*tint.rgb;
  uint flags=0u;
  float code=family==7?1.:.04,rough=baseRough(family);
  #ifdef LAB_PBR
  // A single representative atlas sample for the coarse volume. Exact per-texel emission
  // stays on the visible surface; an RGB-only specular texture has a non-emissive 255 alpha.
  vec4 s=textureLod(specular,mc_midTexCoord,0.);
  if(any(greaterThanEqual(s,vec4(.5/255.)))){
   code=s.g;rough=1.-s.r;
   float a=round(s.a*255.);
   // The atlas centre can be a dark frame of a lantern. Do not erase the real block emitter.
   if(a>0.&&a<255.)power=a/254.;else power=0.;
   if(power>0.){flags=0x8000u;base=textureLod(gtexture,mc_midTexCoord,0.).rgb*tint.rgb;}
  }
  #endif
   // Lava atlas frames contain a moving emissive mask. A single hot pixel
   // must not alter source ranking, the face history tag or the whole room.
   bool molten=isMelt(family)||family==25;
   if(molten){
    base=vec3(.97,.435,.084);flags=0u;code=.04;rough=.46;
    power=family==25?.61:.705;
   }
   uint b=encodeVoxel(family,power,max(base,vec3(.05)))|flags;
    if(!molten&&flags==0u&&sourceLevel>.5/15.&&!pot(modelFamily))b=encodeVoxel(family,glowLevel(family,sourceLevel),max(base,vec3(.05)));
   b|=uint((model>>6)&3)<<16u;
   imageAtomicMax(lfOuter,outer,b);
   ivec3 group=outerTile(outer>>2);
   imageAtomicOr(lfOuter,group,octantBit(outer));
   if(voxelPower(b)>.01){
    ivec3 sub=outer&3;
    uint idx=uint(sub.x+4*sub.y+16*sub.z);
    imageAtomicMax(lfOuter,group+ivec3(0,0,4),(uint(round(voxelPower(b)*31.))<<6u)|idx);
   }
   if(inGrid(c)){
   imageAtomicMax(lfCells,c,b);
  int face=faceOf(N);
  float sky=sat(((gl_TextureMatrix[1]*gl_MultiTexCoord1).y-.03125)*1.066667);
  uint surface=0x80000000u|(uint(round(sky*15.))<<27u)|(uint(round(rough*15.))<<23u)|(uint(round(code*255.))<<15u)|(b&32767u);
  imageAtomicMax(lfFaceData,faceAt(c,face),surface);
  vec2 dims=vec2(textureSize(gtexture,0));vec2 halfSpan=abs(texUV-mc_midTexCoord)*dims;
  float stepLog=round(log2(max(1.,halfSpan.x)));
  if(stepLog>=2.&&stepLog<=9.&&all(lessThan(abs(halfSpan-exp2(stepLog)),vec2(.51)))){
   uvec2 center=uvec2(round(mc_midTexCoord*dims));
   if(all(lessThan(center,uvec2(16384))))imageAtomicMax(lfFaceUV,faceAt(c,face),0x80000000u|(uint(stepLog-2.)<<28u)|(center.x<<14u)|center.y);
  }
 }
 }
 vec3 offset=motionOffset(family,p+cameraPosition,mid);
 if(isWater(family)&&at_midBlock.y<-1.)offset.y+=waterLift(p)*liftScale(family);
 v.xyz+=mat3(shadowModelView)*offset;
#endif
 vertexPos=(shadowModelViewInverse*v).xyz;
 gl_Position=gl_ProjectionMatrix*v;
 gl_Position.xy=shadowLens(gl_Position.xy/gl_Position.w)*gl_Position.w;
}
