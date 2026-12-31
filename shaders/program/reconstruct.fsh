#include "/lib/common.glsl"
in vec2 uv;
uniform sampler2D colortex5,colortex10;
const bool colortex11Clear = false;
/* RENDERTARGETS: 11 */
layout(location=0) out vec4 estimate;
// Irradiance only. Never filter color, material detail or direct shadows. A second, sparse
// ring reduces low-frequency chroma blotches; guide weights reject other surfaces.
void main(){
 ivec2 size=textureSize(colortex5,0);ivec2 c=ivec2(uv*vec2(size));
 vec4 g=texelFetch(colortex10,c,0);vec4 src=texelFetch(colortex5,c,0);
 estimate=src;if(g.w<=.0||src.a<.0)return;
 vec4 acc=src;float total=1.;
 float Y=lum(src.rgb);
 float spread=.044+.014*g.w;
 const ivec2 offsets[12]=ivec2[12](ivec2(1,0),ivec2(-1,0),ivec2(0,1),ivec2(0,-1),ivec2(1,1),ivec2(-1,1),ivec2(-1,-1),ivec2(1,-1),ivec2(2,0),ivec2(-2,0),ivec2(0,2),ivec2(0,-2));
 const int taps=GI_RAYS==1?4:(GI_RAYS==2?8:12);
 for(int i=0;i<taps;i++){
  ivec2 at=clamp(c+offsets[i],ivec2(0),size-1);vec4 t=texelFetch(colortex10,at,0);
  float similarity=smoothstep(.62,.975,dot(t.xyz,g.xyz));
  float w=similarity*exp2(-abs(t.w-g.w)/spread)*(i<4?.88:(i<8?.63:.4));
  if(w<.012)continue;
  vec4 li=texelFetch(colortex5,at,0);
  if(li.a>=0.){
   // Variance tolerance grows in bright regions. Denoise short-range
   // occlusion as well as RGB, without moving a hard wall across a seam.
   float error=abs(lum(li.rgb)-Y)/(.075+.46*Y);
   w/=(1.+.36*error*error+1.6*abs(li.a-src.a));
   acc+=w*li;total+=w;
  }
 }
 estimate=acc/total;
}
