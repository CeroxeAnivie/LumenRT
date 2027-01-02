#include "/lib/common.glsl"
#include "/lib/material.glsl"
#include "/lib/hydro.glsl"
#ifdef LF_TERRAIN
flat out int surfaceFlags;
in vec4 mc_Entity;
in vec4 at_midBlock;
#ifdef LAB_PBR
in vec2 mc_midTexCoord;
flat out vec4 lfTile;
#endif
#endif
out vec2 texUV;
out vec2 lm;
out vec4 tint;
out vec3 worldNormal;
out vec3 worldPos;
flat out int family;
flat out float emission;
void main(){
 vec4 v=gl_ModelViewMatrix*gl_Vertex;
 worldPos=(gbufferModelViewInverse*v).xyz;
 worldNormal=unit(mat3(gbufferModelViewInverse)*gl_NormalMatrix*gl_Normal);
 texUV=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
 lm=clamp(((gl_TextureMatrix[1]*gl_MultiTexCoord1).xy-vec2(.03125))*1.066667,vec2(0.),vec2(1.));
 tint=gl_Color;
 family=0;emission=0.;
#ifdef LF_TERRAIN
 #ifdef LAB_PBR
 vec2 mid=(gl_TextureMatrix[0]*vec4(mc_midTexCoord,0.,1.)).xy;
 lfTile=vec4(mid,abs(texUV-mid));
 #endif
  int model=max(int(mc_Entity.x+.5),0);family=model&63;surfaceFlags=model>>8;
  int modelFamily=family;family=contentId(family,at_midBlock.y,worldNormal.y);
  emission=pot(modelFamily)&&family==0?0.:glowLevel(family,blockEmission(model,family,at_midBlock.w));
 vec3 offset=motionOffset(family,worldPos+cameraPosition,at_midBlock.xyz/64.);
 if(isWater(family)&&at_midBlock.y<-1.)offset.y+=waterLift(worldPos)*liftScale(family);
 v.xyz+=mat3(gbufferModelView)*offset;worldPos+=offset;
#endif
 gl_Position=gl_ProjectionMatrix*v;
 gl_Position.xy*=sceneScale;
}
