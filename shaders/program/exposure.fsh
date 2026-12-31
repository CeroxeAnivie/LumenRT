#include "/lib/common.glsl"
uniform sampler2D colortex7,colortex9;
in vec2 uv;
const bool colortex9Clear = false;
/* RENDERTARGETS: 9 */
layout(location=0) out vec4 meter;
void main(){
 float value=1.;
#ifdef ADAPT_EYE
 float sum=0.;float count=0.;float bright=0.;
 for(int y=0;y<10;y++)for(int x=0;x<16;x++){
  vec2 q=(vec2(x,y)+.5)/vec2(16.,10.);
  vec4 s=textureLod(colortex7,q,0.);
  float w=(s.a>6000.?.24:1.)*max(.1,1.-dot(q-.5,q-.5)*2.);
  float Y=lum(s.rgb);
  sum+=w*log2(clamp(Y,.007,2.4));count+=w;
  bright+=w*smoothstep(.75,3.,Y);
 }
 float avg=exp2(sum/max(count,.01));
 #if LF_WORLD == -1
  value=clamp(.33*pow(avg,-.43),.58,2.68);
 #elif LF_WORLD == 1
  value=clamp(.32*pow(avg,-.40),.58,2.12);
 #else
  value=clamp(.38*pow(avg,-.445),.58,mix(2.68,3.36,day()));
 #endif
 // Protect large sunlit areas, but don't let one lantern pump exposure.
 value=max(.55,value*(1.-.145*smoothstep(.034,.29,bright/max(.01,count))));
 float last=texelFetch(colortex9,ivec2(0),0).r;
 if(frameCounter>2&&last>=.55&&last<=3.7)value=mix(last,value,1.-exp(-min(frameTime,.15)*(value>last?1.42:3.25)));
#endif
 meter=vec4(value,0.,0.,1.);
}
