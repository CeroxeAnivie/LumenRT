#include "/lib/common.glsl"
#include "/lib/reflection.glsl"
#include "/lib/optics.glsl"
in vec2 uv;
uniform sampler2D colortex0,colortex1,colortex2,colortex3;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 result;
void main(){
 vec3 c=textureLod(colortex4,uv,0.).rgb;
 vec4 nr=textureLod(colortex1,uv,0.);float rough=nr.a;
 float z=textureLod(depthtex1,uv,0.).r;
 if(z<.999999&&rough<.58&&DEBUG_VIEW==0){
  vec3 n=unit(nr.xyz*2.-1.),p=worldAt(uv,z),V=unit(eyeOrigin()-p);
  vec4 lm=textureLod(colortex2,uv,0.);
  
  vec3 f0=materialF0(textureLod(colortex0,uv,0.).rgb,textureLod(colortex3,uv,0.).g);
  vec3 F=schlick(f0,dot(n,V))*(1.-smoothstep(.25,.58,rough));
  if(max(F.r,max(F.g,F.b))>.001){
   vec3 ray=reflectScene(p+n*.059,reflect(-V,n),rough,lm.g,.5);
   c+=ray*F*(1.-.61*rough)*mix(.3,1.,lm.b);
  }
 }
 result=vec4(c,1.);
}
