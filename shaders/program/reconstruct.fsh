#include "/lib/common.glsl"
in vec2 uv;
uniform sampler2D colortex5,colortex10;
const bool colortex11Clear = false;
/* RENDERTARGETS: 11,12,13 */
layout(location=0) out vec4 estimate;
// Irradiance only. Never filter color, material detail or direct shadows. A second, sparse
// ring reduces low-frequency chroma blotches; guide weights reject other surfaces.
#include "/lib/rays.glsl"
uniform sampler2D colortex0,colortex1,colortex2,colortex3,depthtex1;
layout(location=1) out vec4 localD;
layout(location=2) out vec4 localS;
uniform sampler2D colortex12,colortex13;
const bool colortex12Clear=false;
const bool colortex13Clear=false;
uint sceneKey(ivec3 c){
 ivec3 lo=max(ivec3(0),c-12)>>4,hi=min(GRID-1,c+12)>>4;
 uint key=0u;
 for(int z=lo.z;z<=hi.z;z++)for(int y=lo.y;y<=hi.y;y++)for(int x=lo.x;x<=hi.x;x++)
  key^=texelFetch(lfLights,signatureAt(ivec3(x,y,z)),0).r;
 return key;
}
void shadeField(){
 localD=vec4(0.);localS=vec4(0.);
 ivec2 size=textureSize(depthtex1,0),at=min(ivec2(uv*vec2(size)),size-1);
 vec2 st=(vec2(at)+.5)/vec2(size);
 float z=texelFetch(depthtex1,at,0).r;
 vec3 p=worldAt(st,z),plane=cross(dFdx(p),dFdy(p));
 if(z>=.999999)return;
 vec4 nr=texelFetch(colortex1,at,0),lm=texelFetch(colortex2,at,0),mat=texelFetch(colortex3,at,0);
 vec3 n=unit(nr.xyz*2.-1.),v=unit(eyeOrigin()-p);
 vec3 F0=materialF0(texelFetch(colortex0,at,0).rgb,mat.g);
 plane=dot(plane,plane)>1e-18?normalize(plane):n;
 if(dot(plane,n)<0.)plane=-plane;
 if(dot(plane,n)<.48)plane=n;
 float rough=nr.a,bias=clamp(.0008+dot(p,p)*.000002,.0008,.009),coverage=gridWeight(p),phase=.5;
 int id=int(round(mat.r*255.))&63;
 Incident lights=Incident(vec3(0.),vec3(0.));
  vec3 receiver=p+plane*bias;
  ivec3 cell=ivec3(floor(gridPoint(receiver)));
  if(isMelt(id)&&lm.a>.15){
   // The hot liquid supplies its own light. Its moving normal must not
   // invalidate solid receivers or recursively relight the same emitter.
   lights.diffuse=.035*fluxAt(receiver);
  }else if(coverage>.001&&inGrid(cell)&&texelFetch(lfLights,slotAt(lightTile(cell),0),0).r!=0u){
   // Reproject only identical surface samples. Angular response and scene
   // visibility have separate dependencies. Refresh a rotating tile each frame.
   ivec2 ij=ivec2(gl_FragCoord.xy);
   uint key=sceneKey(cell)^packUnorm4x8(nr)^packUnorm4x8(vec4(F0,mat.r))*37u;
   key^=floatBitsToUint(z)*0x9e3779b9u;
   key^=key>>11u;
   vec2 tag=vec2(key&1023u,(key>>10u)&1023u)+1.;
   vec2 movement=abs(previousUV(p)-st)*vec2(viewWidth,viewHeight);
   bool reuse=HISTORY>0.&&frameCounter>2&&mat.a<.5&&max(movement.x,movement.y)<.125&&
    all(lessThan(abs(cameraPosition-previousCameraPosition),vec3(.0001)))&&((ij.x/32+5*(ij.y/32)+frameCounter)&127)!=0;
   if(reuse){
    localD=texelFetch(colortex12,ij,0);localS=texelFetch(colortex13,ij,0);
    reuse=all(equal(vec2(localD.a,localS.a),tag));
   }
   if(reuse)lights=Incident(localD.rgb,localS.rgb);
   else{
    lights=pointLights(receiver,n,v,F0,rough,phase,LOCAL_SOURCES,true);
    localD=vec4(lights.diffuse,tag.x);localS=vec4(lights.specular,tag.y);
   }
  }
}
void main(){
 shadeField();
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
