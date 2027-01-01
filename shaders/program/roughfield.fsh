#define LF_OUTER_RANGE
#include "/lib/common.glsl"
#include "/lib/reflection.glsl"
in vec2 uv;
uniform sampler2D colortex0,colortex1,colortex2,colortex3;
/* RENDERTARGETS: 14 */
layout(location=0) out vec4 field;
void main(){
 field=vec4(0.);
 ivec2 size=textureSize(depthtex1,0),ij=min(ivec2(uv*vec2(size)),size-1);
 vec4 nr=texelFetch(colortex1,ij,0);
 float z=texelFetch(depthtex1,ij,0).r;
 if(z>=.999999||nr.a>=.58||DEBUG_VIEW!=0)return;
 vec3 p=worldAt((vec2(ij)+.5)/vec2(size),z),n=unit(nr.xyz*2.-1.);
 vec3 v=unit(eyeOrigin()-p);
 vec4 lm=texelFetch(colortex2,ij,0);
 vec3 f0=materialF0(texelFetch(colortex0,ij,0).rgb,texelFetch(colortex3,ij,0).g);
 vec3 f=schlick(f0,dot(n,v));
 float weight=max(f.r,max(f.g,f.b))*(1.-smoothstep(.25,.58,nr.a))*(1.-.61*nr.a)*mix(.3,1.,lm.b);
 if(weight<=.0015+.005*min(lum(texelFetch(colortex4,ij,0).rgb),2.)||(nr.a<.16&&weight>=.085))return;
 vec3 ray=reflect(-v,n);
 field=vec4(reflectScene(p+n*.059,ray,nr.a,lm.g,.5,weight),length(p-eyeOrigin()));
}
