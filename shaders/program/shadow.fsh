#include "/lib/common.glsl"
#include "/lib/media.glsl"
uniform sampler2D gtexture;
in vec2 texUV;
in vec4 tint;
flat in int family;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 shadowTint;
void main(){
 vec4 c=texture(gtexture,texUV);
  if(isWater(family)||potWater(family)){
   vec3 k=waterExtinction(linearize(tint.rgb));
   if(potWater(family))shadowTint=vec4(.975*exp(-k*(.3125+.1875*float(family-22))),1.);
   else shadowTint=vec4(exp(-k),.5);
   return;
  }
 if(gel(family)){shadowTint=vec4(paneTransmission(family,c.rgb,1.),1.);return;}
 // Resolve cutout coverage from the sprite rather than its averaged mip.
 if(c.a<.999&&textureLod(gtexture,texUV,0.).a<.32)discard;
 vec3 filterColor=mix(vec3(1.),linearize(c.rgb*tint.rgb),sat(.28+c.a));
 if(family==4)filterColor=vec3(.11,.235,.052);
 shadowTint=vec4(filterColor,1.);
}
