#include "/lib/common.glsl"
uniform sampler2D colortex7,colortex9;
in vec2 uv;
const bool colortex9Clear = false;
/* RENDERTARGETS: 9 */
layout(location=0) out vec4 meter;
void main(){
 float value=1.;
#ifdef ADAPT_EYE
  float sum=0.;float count=0.;float bright=0.;float shoulderArea=0.;
 for(int y=0;y<10;y++)for(int x=0;x<16;x++){
  vec2 q=(vec2(x,y)+.5)/vec2(16.,10.);
  vec4 s=textureLod(colortex7,sceneUV(q),0.);
  float w=(s.a>6000.?.24:1.)*max(.1,1.-dot(q-.5,q-.5)*2.);
  float Y=lum(s.rgb);
  #if METER_MODE == 0
   w=1.;
  #elif METER_MODE == 2
   w=.45+2.65*smoothstep(.28,2.,Y);
  #elif METER_MODE == 3
   w=exp2(-72.*dot(q-.5,q-.5));
  #endif
  sum+=w*log2(clamp(Y,.007,2.4));count+=w;
   bright+=w*smoothstep(.75,3.,Y);
   shoulderArea+=w*smoothstep(1.6,5.,max(s.r,max(s.g,s.b)));
 }
 float avg=exp2(sum/max(count,.01));
  #if LF_WORLD == -1
   float ceiling=2.68;
   value=.33*pow(avg,-.43);
  #elif LF_WORLD == 1
   float ceiling=2.12;
   value=.32*pow(avg,-.40);
  #else
   float ceiling=mix(2.68,3.36,day());
   value=.38*pow(avg,-.445);
  #endif
  if(EYE_MAX>0.)ceiling=EYE_MAX;
  value=clamp(value,min(EYE_MIN+.03,ceiling),ceiling);
 // Protect large sunlit areas, but don't let one lantern pump exposure.
   float fraction=shoulderArea/max(.01,count);
   float protect=HIGHLIGHT_RECOVERY*.21*smoothstep(.045,.32,fraction);
   value=max(EYE_MIN,value*(1.-.145*smoothstep(.034,.29,bright/max(.01,count)))*(1.-protect));
 float last=texelFetch(colortex9,ivec2(0),0).r;
  if(frameCounter>2&&last>=EYE_MIN-.001&&last<=ceiling+.01)
   value=mix(last,value,1.-exp(-min(frameTime,.15)*(value>last?EYE_LIFT_RATE:EYE_DROP_RATE)));
  value=clamp(value,EYE_MIN,ceiling);
#endif
 meter=vec4(value,0.,0.,1.);
}
