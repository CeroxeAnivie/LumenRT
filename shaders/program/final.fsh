#include "/lib/common.glsl"
/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA8;
const int colortex2Format = RGBA8;
const int colortex3Format = RGBA8;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA16F;
const int colortex6Format = RGBA8;
const int colortex7Format = RGBA16F;
const int colortex8Format = RGBA16F;
const int colortex9Format = R16F;
const int colortex10Format = RGBA16F;
const int colortex11Format = RGBA16F;
*/
const vec4 colortex3ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex6ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
uniform sampler2D colortex7,colortex8,colortex9,depthtex0,colortex3;
uniform float centerDepthSmooth;
in vec2 uv;
layout(location=0) out vec4 displayColor;
vec3 lens(vec2 st){
 vec4 center=textureLod(colortex7,st,0.);vec3 c=center.rgb;vec2 px=pixel();
 if(SHARPEN>0.){
  vec3 low=(textureLod(colortex7,st+vec2(px.x,0.),0.).rgb+textureLod(colortex7,st-vec2(px.x,0.),0.).rgb+textureLod(colortex7,st+vec2(0.,px.y),0.).rgb+textureLod(colortex7,st-vec2(0.,px.y),0.).rgb)*.25;
  float delta=abs(lum(c-low))/(.024+lum(c));
  c+=clamp(c-low,-c*.28,c*.44)*SHARPEN*(1.-smoothstep(.32,.94,delta));
 }
 if((MOTION_BLUR>0.||LENS_BLUR>0.)&&textureLod(colortex3,st,0.).a<.92){
  vec3 p=worldAt(st,textureLod(depthtex0,st,0.).r);
  vec2 v=clamp(previousUV(p)-st,vec2(-.062),vec2(.062))*MOTION_BLUR;
  float focus=-viewAt(vec2(.5),centerDepthSmooth).z;
  float coc=sat(abs(focus-center.a)/max(1.,center.a))*.009*LENS_BLUR;
  float count=1.;
  for(int i=0;i<12;i++){
   float a=float(i)*2.399963;float t=(float(i)+.5)/12.;
   vec2 sampleUV=st+v*(t-.5)+coc*sqrt(t)*vec2(cos(a)*viewHeight/viewWidth,sin(a));
   vec4 s=textureLod(colortex7,sampleUV,0.);
   float w=smoothstep(-.65,-.04,(s.a-center.a)/max(.1,center.a));
   c+=s.rgb*w;count+=w;
  }
  c/=count;
 }
 if(BLOOM>.0){
  vec3 glow=textureLod(colortex8,st,0.).rgb*2.;
  for(int i=0;i<8;i++){
   float a=float(i)*2.399963;glow+=textureLod(colortex8,st+vec2(cos(a),sin(a))*px*(3.+float(i)*1.28),0.).rgb;
  }
  c+=glow*BLOOM*.10;
 }
 return c;
}
vec3 grade(vec3 x){
 x=max(vec3(0.),x);
 float l=lum(x);vec3 shadows=vec3(.953,1.008,1.06),highs=vec3(1.042,1.006,.957);float saturation=1.048;
#if COLOR_STYLE == 1
 shadows=vec3(.96,.97,1.06);highs=vec3(1.16,1.02,.82);saturation=1.07;
#elif COLOR_STYLE == 2
 shadows=vec3(.84,.965,1.16);highs=vec3(.98,1.02,1.07);saturation=.82;
#elif COLOR_STYLE == 3
 shadows=vec3(1.);highs=vec3(1.);saturation=1.;
#endif
 float lightWeight=smoothstep(.018,.86,l);
 vec3 palette=mix(shadows,highs,lightWeight);
 x*=mix(vec3(1.),palette,STYLE_MIX);
 saturation=mix(1.,saturation,STYLE_MIX);
 float warm=WARMTH+mix(DARK_WARMTH,LIGHT_WARMTH,lightWeight);
 vec3 balance=exp2(vec3(.32*warm+.08*TINT_SHIFT,-.16*TINT_SHIFT,-.32*warm+.08*TINT_SHIFT));
 vec3 dark=vec3(DARK_RED,DARK_GREEN,DARK_BLUE)*DARK_GAIN;
 vec3 light=vec3(LIGHT_RED,LIGHT_GREEN,LIGHT_BLUE)*LIGHT_GAIN;
 x*=balance*mix(dark,light,lightWeight);
 // Smooth highlight roll-off: preserve the tint of flames, warm metal and cold emissives.
 float peak=max(x.r,max(x.g,x.b));
 x=mix(x,vec3(lum(x)),.044*smoothstep(1.65,7.,peak));
 vec3 film=(x*(2.25*x+.15))/(x*(2.17*x+.70)+.18);
 #if COLOR_STYLE == 0
  // Blend in a luminance-preserving shoulder. Per-channel compression alone
  // turns fire, soul lanterns and the sunset into the same near-white light.
  float key=lum(x);
  float curve=(key*(2.25*key+.15))/(key*(2.17*key+.70)+.18);
  vec3 chroma=x*(curve/max(.00001,key));
   film=mix(film,chroma,STYLE_MIX*.24*smoothstep(.045,.57,peak)*(1.-.68*smoothstep(1.4,4.,peak)));
  // Lift detail just above black without turning unlit caves grey. Preserve
  // local contrast through midtones and ease saturation near the shoulder.
   film*=1.+STYLE_MIX*.105*(1.-smoothstep(.012,.095,key))-STYLE_MIX*.046*smoothstep(.048,.22,key)*(1.-smoothstep(.22,.8,key));
  saturation=mix(saturation,1.,smoothstep(.78,2.45,peak));
 #endif
 float gray=lum(film);
 float limit=(1.-gray)/max(.0001,max(film.r,max(film.g,film.b))-gray);
  film=mix(vec3(gray),film,clamp(limit,0.,saturation*COLOR_SATURATION));
  vec3 encoded=pow(sat(film),vec3(1./DISPLAY_GAMMA));
  if(TONE_CONTRAST!=1.)encoded=(encoded-.5)*TONE_CONTRAST+.5;
  return sat(encoded);
}
void main(){
 vec3 c=lens(uv);float exposure=texelFetch(colortex9,ivec2(0),0).r;
 c=grade(c*exposure*EXPOSURE);
 if(DEBUG_VIEW!=0)c=pow(sat(textureLod(colortex7,uv,0.).rgb),vec3(.45454545));
 c+=(hash12(gl_FragCoord.xy)-.5)/255.;
  c=sat(c);
  if(DEBUG_VIEW==0)c=mix(vec3(OUTPUT_BLACK),vec3(OUTPUT_WHITE),c);
  displayColor=vec4(c,1.);
}
