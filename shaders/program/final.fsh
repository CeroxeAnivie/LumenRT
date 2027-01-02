#define LF_SHADOW_DIRECTIVES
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
const int colortex12Format = RGBA16F;
const int colortex13Format = RGBA16F;
const int colortex14Format = RGBA16F;
const int colortex15Format = RGBA16F;
*/
const vec4 colortex3ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex6ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
// These targets are unconditionally replaced by full-screen passes.
const bool colortex4Clear = false;
const bool colortex8Clear = false;
const bool colortex14Clear = false;
const bool colortex15Clear = false;
uniform sampler2D colortex7,colortex8,colortex9,depthtex0,colortex3;
uniform float centerDepthSmooth;
uniform sampler2D lfPalette;
in vec2 uv;
layout(location=0) out vec4 displayColor;
vec3 lens(vec2 st){
 vec4 center=textureLod(colortex7,st,0.);vec3 c=center.rgb;vec2 px=pixel();
 if(SHARPEN>0.){
  vec3 low=(textureLod(colortex7,st+vec2(px.x,0.),0.).rgb+textureLod(colortex7,st-vec2(px.x,0.),0.).rgb+textureLod(colortex7,st+vec2(0.,px.y),0.).rgb+textureLod(colortex7,st-vec2(0.,px.y),0.).rgb)*.25;
  float delta=abs(lum(c-low))/(.024+lum(c));
  float nearDetail=(1.-smoothstep(8.,62.,center.a))*smoothstep(.012,.105,delta);
  c+=clamp(c-low,-c*.28,c*.44)*SHARPEN*(1.+.68*nearDetail*STYLE_MIX)*(1.-smoothstep(.32,.94,delta));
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
  c+=glow*BLOOM*.10*mix(1.,.48+.32*smoothstep(.18,1.3,lum(c)),STYLE_MIX);
 }
 return c;
}
vec3 paletteTexel(ivec3 q){return texelFetch(lfPalette,ivec2(q.x+16*q.z,q.y),0).rgb;}
vec3 lookupFilm(vec3 c){
 vec3 v=sat(c)*15.;ivec3 lo=min(ivec3(v),ivec3(14));vec3 f=v-vec3(lo);
 vec3 color=vec3(0.);
 for(int i=0;i<8;i++){
  ivec3 off=ivec3(i&1,(i>>1)&1,i>>2);vec3 w=mix(1.-f,f,vec3(off));
  color+=paletteTexel(lo+off)*(w.x*w.y*w.z);
 }
 return color;
}
vec3 daylightWhite(float kelvin){
 // Planckian locus in CIE xy, transformed to linear sRGB.
 float u=1000./kelvin;
 float x=kelvin<=4000.?((-.2661239*u-.2343589)*u+.8776956)*u+.17991:
                         ((-3.0258469*u+2.1070379)*u+.2226347)*u+.24039;
 float y=kelvin<=4000.?((-0.9549476*x-1.37418593)*x+2.09137015)*x-.16748867:
                        ((3.081758*x-5.8733867)*x+3.75112997)*x-.37001483;
 vec3 xyz=vec3(x,y,1.-x-y)/y;
 return max(vec3(.05),vec3(dot(xyz,vec3(3.2406,-1.5372,-.4986)),dot(xyz,vec3(-.9689,1.8758,.0415)),dot(xyz,vec3(.0557,-.204,1.057))));
}
vec3 grade(vec3 x){
 x=max(vec3(0.),x);
 float l=lum(x);vec3 shadows=vec3(.992,1.,1.015),highs=vec3(1.008,1.,.985);float saturation=.98;
#if COLOR_STYLE == 1
  shadows=vec3(1.075,.998,.875);highs=vec3(1.39,1.045,.61);saturation=1.03;
#elif COLOR_STYLE == 2
 shadows=vec3(.695,.995,1.39);highs=vec3(.76,1.026,1.31);saturation=.89;
#endif
 float lightWeight=smoothstep(.018,.86,l);
  vec3 palette=mix(shadows,highs,smoothstep(.008,.42,l));
  #if COLOR_STYLE == 1
   // Warm diffuse midtones without turning white skies or blue lights yellow.
   float cool=smoothstep(.02,.52,(x.b-x.r)/(.035+l));
   palette=mix(palette,vec3(1.),max(.50*cool,.84*smoothstep(1.35,6.,l)));
   saturation=mix(saturation,1.,smoothstep(.86,3.,l));
  #endif
 x*=mix(vec3(1.),palette,STYLE_MIX);
 saturation=mix(1.,saturation,STYLE_MIX);
 float warm=WARMTH+mix(DARK_WARMTH,LIGHT_WARMTH,lightWeight);
 #if LF_WORLD == -1
  warm+=NETHER_WARMTH;
 #elif LF_WORLD == 1
  warm+=END_WARMTH;
 #endif
 vec3 balance=exp2(vec3(.32*warm+.08*TINT_SHIFT,-.16*TINT_SHIFT,-.32*warm+.08*TINT_SHIFT));
  #if WHITE_KELVIN != 6500
   balance*=daylightWhite(6500.)/daylightWhite(float(WHITE_KELVIN));
  #endif
 vec3 dark=vec3(DARK_RED,DARK_GREEN,DARK_BLUE)*DARK_GAIN;
 vec3 light=vec3(LIGHT_RED,LIGHT_GREEN,LIGHT_BLUE)*LIGHT_GAIN;
 x*=balance*mix(dark,light,lightWeight);
 // Smooth highlight roll-off: preserve the tint of flames, warm metal and cold emissives.
 float peak=max(x.r,max(x.g,x.b));
 x*=1.+SHADOW_RECOVERY*.82*exp(-13.*lum(x));
 float excess=max(peak-.62,0.);
 x/=1.+HIGHLIGHT_RECOVERY*.45*excess/(1.+.15*excess);
 x=mix(x,x/(1.+.085*max(vec3(0.),x-.9)),SHOULDER);
 x=mix(x,vec3(lum(x)),.044*smoothstep(1.65,7.,peak));
 vec3 film=(x*(2.25*x+.15))/(x*(2.17*x+.70)+.18);
  // Blend in a luminance-preserving shoulder. Per-channel compression alone
  // turns fire, soul lanterns and the sunset into the same near-white light.
  float key=lum(x);
  float curve=(key*(2.25*key+.15))/(key*(2.17*key+.70)+.18);
  vec3 chroma=x*(curve/max(.00001,key));
   film=mix(film,chroma,STYLE_MIX*.38*smoothstep(.045,.57,peak)*(1.-.72*smoothstep(1.4,4.,peak)));
  saturation=mix(saturation,1.,smoothstep(.78,2.45,peak));
  // Preserve a small amount of headroom for the brightest clouds and lamp
  // cores. The knee joins the film curve with matching value and slope.
  float top=max(film.r,max(film.g,film.b));
  if(top>.90&&SHOULDER>0.){
   float tail=top-.90;
   float rolled=.90+tail/(1.+10.*tail);
   film*=mix(1.,rolled/top,SHOULDER);
  }
   float gray=lum(film);
 float chromaRange=max(film.r,max(film.g,film.b))-min(film.r,min(film.g,film.b));
 saturation*=1.+VIBRANCE*sq(1.-sat(chromaRange/max(.02,gray)));
  float limit=(1.-gray)/max(.0001,max(film.r,max(film.g,film.b))-gray);
  limit=min(limit,gray/max(.00001,gray-min(film.r,min(film.g,film.b))));
  film=mix(vec3(gray),film,clamp(limit,0.,saturation*COLOR_SATURATION));
  vec3 encoded=pow(sat(film),vec3(1./DISPLAY_GAMMA));
 // Luminance-only print curve: open toe, firm mids, smooth white endpoint.
 // Scale toward black or white to avoid clipping individual colour channels.
 // Split the print around a neutral middle stock. Retain coloured lamps,
 // saturated foliage and white cores rather than tinting the entire frame.
 #if COLOR_STYLE != 0
  float mid=lum(encoded);
  float ink=4.*mid*(1.-mid)*STYLE_MIX*(1.-.7*sat(chromaRange));
  #if COLOR_STYLE == 1
   encoded+=ink*vec3(.043,.006,-.045)*encoded*(1.-encoded)*3.5;
  #else
   encoded+=ink*vec3(-.055,.008,.066)*encoded*(1.-encoded)*3.5;
  #endif
 #endif
 float y=sat(lum(encoded));
 float toe=.026*(1.-smoothstep(.035,.25,y));
 float shift=STYLE_MIX*(toe+y*(1.-y)*(1.68*(y-.645)) * smoothstep(.045,.34,y));
 encoded+=shift<0.?encoded*(shift/max(.001,y)):(1.-encoded)*(shift/max(.001,1.-y));
 float t=lum(encoded),u=1.-t;
 float offset=4.*t*u*(LOW_CURVE*u*u+1.5*MID_CURVE*t*u+HIGH_CURVE*t*t);
 encoded+=offset;
  if(TONE_CONTRAST!=1.)encoded=(encoded-.5)*TONE_CONTRAST+.5;
 if(LUT_MIX>0.)encoded=mix(encoded,lookupFilm(encoded),LUT_MIX);
  return sat(encoded);
}
void main(){
 #if DEBUG_VIEW == 0
 vec3 c=lens(sceneUV(uv));float exposure=texelFetch(colortex9,ivec2(0),0).r;
 #if LF_WORLD == -1
  exposure*=NETHER_LEVEL;
 #elif LF_WORLD == 1
  exposure*=END_LEVEL;
 #else
  exposure*=mix(CAVE_LEVEL,mix(NIGHT_LEVEL,DAY_LEVEL,day()),smoothstep(.02,.72,float(eyeBrightnessSmooth.y)/240.));
 #endif
 c=grade(c*exposure*EXPOSURE);
 #else
 vec3 c=pow(sat(textureLod(colortex7,sceneUV(uv),0.).rgb),vec3(.45454545));
 #endif
 c+=(hash12(gl_FragCoord.xy)-.5)/255.;
  c=sat(c);
  if(DEBUG_VIEW==0)c=mix(vec3(OUTPUT_BLACK),vec3(OUTPUT_WHITE),c);
  displayColor=vec4(c,1.);
}
