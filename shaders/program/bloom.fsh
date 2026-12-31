#include "/lib/common.glsl"
in vec2 uv;
uniform sampler2D colortex7;
/* RENDERTARGETS: 8 */
layout(location=0) out vec4 glow;
void main(){
 vec3 sum=vec3(0.);float count=0.;
 if(BLOOM>.0){
  const int taps=GI_RAYS==1?9:(GI_RAYS==2?13:(GI_RAYS==3?17:21));
  for(int i=0;i<taps;i++){
   float a=float(i)*2.399963;float r=sq(float(i)/float(taps-1));
   vec2 st=uv+vec2(cos(a),sin(a))*pixel()*(1.+r*.035*viewHeight);
   vec3 col=textureLod(colortex7,st,0.).rgb;
   float w=1./(1.+r*3.);
   float energy=.66*lum(col)+.34*max(col.r,max(col.g,col.b));
   sum+=col*(smoothstep(.58,1.84,energy)*.92+.017)*w;count+=w;
  }
 }
 glow=vec4(sum/max(.01,count),1.);
}
