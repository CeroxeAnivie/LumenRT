#include "/lib/common.glsl"
#include "/lib/rays.glsl"
#if defined(LF_ENTITY) && defined(LAB_PBR)
#include "/lib/labpbr.glsl"
#include "/lib/optics.glsl"
#endif
uniform sampler2D gtexture;
uniform vec4 entityColor;
in vec2 texUV;
in vec2 lm;
in vec4 tint;
in vec3 worldNormal;
in vec3 worldPos;
flat in int family;
flat in float emission;
/* RENDERTARGETS: 0,6 */
layout(location=0) out vec4 result;
layout(location=1) out vec4 reactive;
void main(){
 vec4 c=tint;
#ifndef LF_UNTEXTURED
 c*=texture(gtexture,texUV);
#endif
 if(c.a<.004)discard;
 vec3 l=linearize(c.rgb);
#ifdef LF_ENTITY
 l=mix(l,linearize(entityColor.rgb),entityColor.a);
#endif
#ifdef LF_GLOW
 // Eyes and translucent emissive overlays are additive in Iris. Preserve
 // their own opacity animation without amplifying the white core into bloom.
 float peak=max(l.r,max(l.g,l.b));
 l*=2.54/(1.+.52*peak);
#elif defined LF_WEATHER
 float snow=biome_precipitation==2?1.:0.;
 l=mix(l,vec3(lum(l)),.72)*mix(vec3(.26,.32,.42),vec3(.84,.90,1.),day())+l*fluxAt(worldPos)*.21;
 c.a*=mix(.34,.71,snow)*smoothstep(.1,1.35,length(worldPos-eyeOrigin()));
#elif !defined LF_UNTEXTURED
 vec3 n=unit(worldNormal);
 vec3 key=skyLight()*(.15+.85*lm.y)+vec3(.91,.51,.23)*pow(lm.x,3.)+fluxAt(worldPos)*.42;
 #if defined(LF_ENTITY) && defined(LAB_PBR)
 vec4 nr=texture(normals,texUV),sp=texture(specular,texUV);
 mat3 frame=cotangentFrame(n,dFdx(worldPos),dFdy(worldPos),dFdx(texUV),dFdy(texUV));
 n=decodeNormal(frame,nr.rg);
 float rough=.83,f0=.04,pore=0.,sss=0.,glow=0.;
 decodeSpec(sp,rough,f0,pore,sss,glow);
 vec3 v=unit(eyeOrigin()-worldPos);float nl=dot(n,lightDir());
 vec3 fresnel=schlick(materialF0(l,f0),dot(n,v));
 vec3 sun=solarLight()*lm.y;
 float specLobe=pow(sat(dot(reflect(-v,n),lightDir())),min(1024.,2./max(.001,sq(sq(rough)))));
 vec3 diffuse=l*(1.-metallic(f0))*(1.-fresnel);
 l=diffuse*((key+.16)*nr.b+sun*(sat(nl)*.18+sss*sat(-nl)*.26))+fresnel*(key*.47*nr.b+sun*specLobe)+l*glow*5.2*LAMP_GAIN;
 #else
 l*=key+vec3(.16)+solarLight()*sat(dot(n,lightDir()))*.18*lm.y;
 #endif
#endif
 result=vec4(l,c.a);reactive=vec4(.88,0.,0.,c.a);
}
