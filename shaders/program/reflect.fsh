#define LF_OUTER_RANGE
#include "/lib/common.glsl"
#include "/lib/reflection.glsl"
#include "/lib/optics.glsl"
in vec2 uv;
uniform sampler2D colortex0,colortex1,colortex2,colortex3,colortex14;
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
  float contribution=max(F.r,max(F.g,F.b))*(1.-.61*rough)*mix(.3,1.,lm.b);
  if(contribution>.0015+.005*min(lum(c),2.)){
   vec3 ray=vec3(0.);float total=0.;
   if(rough>=.16||contribution<.085){
    ivec2 size=textureSize(colortex14,0);vec2 q=uv*vec2(size)-.5;
    ivec2 full=textureSize(colortex1,0);vec2 scale=vec2(full)/vec2(size);
    float dist=length(p-eyeOrigin());
    for(int k=0;k<4;k++){
     ivec2 off=ivec2(k&1,k>>1),at=clamp(ivec2(floor(q))+off,ivec2(0),size-1);
     vec4 f=texelFetch(colortex14,at,0);
     if(f.a<=0.||abs(dist-f.a)>.025+.007*dist)continue;
     vec4 ref=texelFetch(colortex1,min(ivec2((vec2(at)+.5)*scale),full-1),0);
     vec2 weight=1.-abs(fract(q)-vec2(off));
     float w=weight.x*weight.y*sat(1.-length(ref-nr)*5.);
     ray+=f.rgb*w;total+=w;
    }
   }
   if(total<.01&&contribution>=.085)ray=reflectScene(p+n*.059,reflect(-V,n),rough,lm.g,.5,contribution);
   else if(total<.01)ray=reflectedSky(p,reflect(-V,n),lm.g);
   else ray/=total;
   c+=ray*F*(1.-.61*rough)*mix(.3,1.,lm.b);
  }
 }
 result=vec4(c,1.);
}
