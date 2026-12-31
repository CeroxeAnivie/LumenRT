#include "/lib/common.glsl"
#include "/lib/rays.glsl"
#include "/lib/sky.glsl"
in vec2 uv;
uniform sampler2D depthtex1,colortex1,colortex2,colortex3,colortex11,colortex10;
const bool colortex5Clear = false;
const bool colortex10Clear = false;
/* RENDERTARGETS: 5,10 */
layout(location=0) out vec4 indirect;
layout(location=1) out vec4 guide;
void main(){
 ivec2 full=textureSize(depthtex1,0);
 ivec2 at=clamp(ivec2(uv*vec2(full)),ivec2(0),full-1);
 vec2 st=(vec2(at)+.5)/vec2(full);
 float depth=texelFetch(depthtex1,at,0).r;
 guide=vec4(0.);
 if(depth>=.999999){
  vec4 cloud=cloudLayer(worldDir(viewAt(uv,1.)),uv);
  indirect=vec4(cloud.rgb,-1.-cloud.a);return;
 }
 vec3 p=worldAt(st,depth);float weight=gridWeight(p);
 float motion=texelFetch(colortex3,at,0).a;
 if(weight<=.001||motion>.95){indirect=vec4(0.);return;}
 vec3 n=unit(texelFetch(colortex1,at,0).xyz*2.-1.);
 guide=vec4(n,length(p-eyeOrigin()));
 float sky=texelFetch(colortex2,at,0).g;
 vec3 sum=vec3(0.);float blocked=0.;
 vec2 r=vec2(interleaved(gl_FragCoord.xy),hash12(gl_FragCoord.yx));
 if(HISTORY>.0)r=fract(r+vec2(.75487767,.56984029)*float(frameCounter%256));
 for(int i=0;i<GI_RAYS;i++){
  vec2 h=vec2((float(i)+r.x)/float(GI_RAYS),fract(r.y+float(i)*.618));
  vec3 dir=hemi(n,h);
  SurfaceHit hit=intersectScene(p+n*.052,dir,RAY_STEPS,float(RAY_STEPS),ivec3(-1));
  vec3 incoming;
  if(hit.bits!=0u){
   incoming=readRadiance(hit,false);
   blocked+=exp(-hit.t*.58);
  }else{
   incoming=skyRadiance(dir);
   #if LF_WORLD == 0
    incoming*=smoothstep(.045,.84,sky);
   #endif
  }
  // Direct emitter energy is not counted a second time when a diffuse path hits the lamp.
  vec3 li=incoming*hit.filterRGB;
  sum+=li/(1.+.23*lum(li));
 }
 indirect=vec4(sum,blocked)*weight/float(GI_RAYS);
// Reproject irradiance before applying albedo. Validate each tap separately: never interpolate
 // across a silhouette, the sky's negative tag, hands, an invalid target, or a dimension change.
 if(HISTORY<=0.||frameCounter<3||motion>.65||distance(cameraPosition,previousCameraPosition)>4.)return;
 vec2 old=previousUV(p);if(!inside(old))return;
 float dist=length(p+(cameraPosition-previousCameraPosition)-eyeOrigin());
 ivec2 size=textureSize(colortex10,0);
 vec2 q=old*vec2(size)-.5-(st-uv)*vec2(size);
 vec4 sumHist=vec4(0.);float total=0.;
 for(int i=0;i<4;i++){
  ivec2 k=ivec2(i&1,i>>1),ij=ivec2(floor(q))+k;
  if(any(lessThan(ij,ivec2(0)))||any(greaterThanEqual(ij,size)))continue;
  vec2 f=1.-abs(fract(q)-vec2(k));float w=f.x*f.y;if(w<.001)continue;
  vec4 g=texelFetch(colortex10,ij,0);
  if(!(dot(n,g.xyz)>.94&&abs(dist-g.w)<.056+.009*dist))continue;
  vec4 prev=texelFetch(colortex11,ij,0);
  if(!(prev.a>=0.&&prev.a<=1.&&all(lessThanEqual(abs(prev.rgb),vec3(16.)))))continue;
  sumHist+=prev*w;total+=w;
 }
 if(total>.015){
  vec4 hist=sumHist/total;
  float trust=min(.94,HISTORY*1.09)*(1.-motion)*smoothstep(0.,.55,total);
  trust*=1.-.42*smoothstep(.003,.055,length(old-st));
  indirect=mix(indirect,hist,trust);
 }
}
