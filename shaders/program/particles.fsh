#include "/lib/common.glsl"
#include "/lib/spark.glsl"
uniform sampler2D gtexture;
in vec2 texUV;
in vec2 lm;
in vec4 tint;
in vec3 worldPos;
#ifdef LF_PARTICLE_SOLID
/* RENDERTARGETS: 0,1,2,3 */
layout(location=1) out vec4 normalOut;
layout(location=2) out vec4 lightOut;
layout(location=3) out vec4 materialOut;
#else
/* RENDERTARGETS: 0,6 */
#include "/lib/rays.glsl"
uniform sampler2D depthtex1;
layout(location=1) out vec4 reactive;
#endif
layout(location=0) out vec4 result;
#if PARTICLE_LIGHTS > 0
layout(r32ui) uniform uimage3D lfSparks;
#endif
void main(){
 vec4 sprite=texture(gtexture,texUV);vec4 c=sprite*tint;
 if(c.a<.075)discard;
 vec3 color=linearize(c.rgb);
 float hi=max(c.r,max(c.g,c.b)),lo=min(c.r,min(c.g,c.b));
 float chroma=smoothstep(.13,.57,hi-lo);
 float lit=smoothstep(.78,.995,lm.x);
 float dye=smoothstep(.15,.63,max(tint.r,max(tint.g,tint.b))-min(tint.r,min(tint.g,tint.b)));
 // The quad path has no particle type ID. Preserve dyed magic, but keep neutral dust unlit.
 float power=smoothstep(.30,.94,hi)*max(lit*(.23+.77*chroma),dye*chroma*.56);
 #ifdef LF_PARTICLE_SOLID
  // 26.2 SuspendedParticle.UnderwaterProvider: a single white atlas texel
  // multiplied by (0.4,0.4,0.7). It is opaque, so keep a small round core
  // instead of attempting to alpha-blend into the deferred material buffers.
  bool sediment=all(lessThan(abs(tint.rgb-vec3(.4,.4,.7)),vec3(.004)))&&all(greaterThan(sprite.rgb,vec3(.996)));
  if(sediment){
   vec2 dotUV=fract(texUV*vec2(textureSize(gtexture,0)))-.5;
   float distanceEye=length(worldPos-eyeOrigin());
   float radius=mix(.06,.34,smoothstep(.35,3.,distanceEye));
   if(distanceEye<.40||dot(dotUV,dotUV)>radius*radius)discard;
   color=vec3(.19,.26,.29);power=0.;
  }
  // Vanilla's opaque splash palette otherwise writes large cobalt squares over reflections.
 // Keep custom sprites and dyed particles; subpixel impact rings are already on the water.
 if(abs(sprite.b-.8)<.003&&all(greaterThan(tint.rgb,vec3(.984)))){
  vec2 rg=round(sprite.rg*255.);
  bool splash=all(equal(rg,vec2(0,54)))||all(equal(rg,vec2(24,72)))||all(equal(rg,vec2(71,106)));
  if(splash){
   if(rainStrength>.03&&biome_precipitation==1)discard;
   color=vec3(.41,.65,.78);power=0.;
  }
 }
 power*=lit;
 vec3 n=unit(eyeOrigin()-worldPos);
 normalOut=vec4(n*.5+.5,1.);lightOut=vec4(lm,1.,power*PARTICLE_GLOW*.67);
 materialOut=vec4(0.,0.,0.,.92);result=vec4(color,1.);
#else
 float front=-viewAt(gl_FragCoord.xy*pixel(),textureLod(depthtex1,gl_FragCoord.xy*pixel(),0.).r).z;
 float distanceToFace=front+(gbufferModelView*vec4(worldPos,1.)).z;
 c.a*=mix(.26,1.,smoothstep(0.,.14,distanceToFace));
 if(c.a<.02)discard;
 vec3 diffuse=vec3(.065)+skyLight()*lm.y+solarLight()*lm.y*.105+fluxAt(worldPos)*.37;
 diffuse=max(diffuse,vec3(.91,.61,.35)*sq(lm.x));
 result=vec4(color*(diffuse+power*PARTICLE_GLOW*3.1),c.a);
 reactive=vec4(1.,0.,0.,c.a);
#endif
#if PARTICLE_LIGHTS > 0
 ivec3 cell=ivec3(floor(sparkCoord(worldPos)));
 if(power*c.a>.085&&sparkInside(cell)){
  // Thin out large quads without dropping isolated single-pixel sparks.
  if(power>.52||c.a>.65||((int(gl_FragCoord.x)+int(gl_FragCoord.y))&1)==0)
   imageAtomicMax(lfSparks,cell,sparkWord(color,power*c.a));
 }
#endif
}
