#define LF_OUTER_RANGE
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
  vec2 rayUV=uv+cloudGridShift(vec2(textureSize(colortex11,0)));
  vec4 cloud=cloudLayer(worldDir(viewAt(rayUV,1.)),rayUV);
  indirect=vec4(cloud.rgb,-1.-cloud.a);return;
 }
 vec3 p=worldAt(st,depth);float weight=gridWeight(p);
 float motion=texelFetch(colortex3,at,0).a;
 vec3 n=unit(texelFetch(colortex1,at,0).xyz*2.-1.);
 guide=vec4(n,length(p-eyeOrigin()));
 if(weight<=.001||motion>.95){indirect=vec4(0.);return;}
 // Rotate coherent groups of diffuse paths over time only after a
 // positive history match. New geometry and moving views trace immediately.
 ivec2 tile=ivec2(gl_FragCoord.xy)/16;
 if(HISTORY>.0&&frameCounter>3&&motion<.1&&((tile.x+tile.y*3+frameCounter)&7)!=0&&
    all(lessThan(abs(cameraPosition-previousCameraPosition),vec3(.0001)))&&
    all(lessThan(abs(previousUV(p)-st)*vec2(full),vec2(.15)))){
  ivec2 here=ivec2(gl_FragCoord.xy);
  vec4 last=texelFetch(colortex10,here,0),prior=texelFetch(colortex11,here,0);
  if(dot(last.xyz,n)>.999&&abs(guide.w-last.w)<.002+.0006*guide.w&&prior.a>=0.&&prior.a<=1.&&all(lessThanEqual(abs(prior.rgb),vec3(16.)))){
   indirect=prior;return;
  }
 }
 float sky=texelFetch(colortex2,at,0).g;
 vec3 sum=vec3(0.);float blocked=0.;
 vec2 r=vec2(interleaved(gl_FragCoord.xy),hash12(gl_FragCoord.yx));
 if(HISTORY>.0)r=fract(r+vec2(.75487767,.56984029)*float(frameCounter%256));
  // Dynamic models lack previous bone transforms. A fixed hemisphere in
  // world space keeps their irradiance coherent without dragging history.
  bool model=motion>.65&&motion<.95;
  if(model)r=vec2(.47,.129);
  vec3 startPoint=p+n*.009;
   // Reuse the previous hemisphere only on a corroborated receiver. Rotate
   // sample strata across frames; disocclusions retain the full ray budget.
   int rays=GI_RAYS;
   #if GI_RAYS > 1
   if(HISTORY>0.&&frameCounter>3&&motion<=.32&&distance(cameraPosition,previousCameraPosition)<1.){
    vec2 historyUV=previousUV(p);
    if(inside(historyUV)){
     ivec2 dims=textureSize(colortex10,0);
     vec4 prevGuide=texelFetch(colortex10,min(ivec2(historyUV*vec2(dims)),dims-1),0);
     float oldDistance=length(p+(cameraPosition-previousCameraPosition)-eyeOrigin());
     if(dot(prevGuide.xyz,n)>.94&&abs(prevGuide.w-oldDistance)<.05+.009*oldDistance)rays=1;
    }
   }
   #endif
   for(int i=0;i<rays;i++){
   vec2 h=vec2((float(i)+r.x)/float(rays),fract(r.y+float(i)*.618));
  vec3 dir=hemi(n,h);
   SurfaceHit hit=intersectScene(startPoint,dir,RAY_STEPS,48.,ivec3(-1));
  vec3 incoming;
  if(hit.bits!=0u){
    incoming=readRadiance(hit,false);
    if(voxelId(hit.bits)==18&&hit.t<12.){
     vec3 surface=startPoint+dir*hit.t+hit.normal*.002;
     vec3 tint=linearize(voxelTint(hit.bits));
     vec3 key=fluxAt(surface)*.31;
     float nl=sat(dot(hit.normal,lightDir()));
     #if LF_WORLD == 0
      if(nl>.001&&sky>.04)key+=solarLight()*nl*shadowSample(shadowCoord(surface))*sky/PI;
     #endif
     incoming=tint*(skyLight()*.35*sky+key);
    }
   blocked+=exp(-hit.t*.58);
  }else{
   incoming=skyRadiance(dir);
   #if LF_WORLD == 0
    incoming*=smoothstep(.045,.84,sky);
    if(!model&&(i==0||hit.t<47.99))
     incoming=distantBounce(startPoint,dir,hit.t,incoming,sky);
   #endif
  }
  // Direct emitter energy is not counted a second time when a diffuse path hits the lamp.
  vec3 li=incoming*hit.filterRGB;
  sum+=li/(1.+.23*lum(li));
 }
  indirect=vec4(sum,blocked)*weight/float(rays);
  if(model){
   vec3 fill=skyLight()*mix(vec3(.32,.34,.36),vec3(.86,.89,.95),sat(.5+.5*n.y));
   #if LF_WORLD == 0
    fill*=pow(sat(sky),2.3);
   #endif
   fill+=fluxAt(p+n*.22)*.10;
   indirect.rgb=mix(fill*weight,indirect.rgb,.24);
   indirect.a*=.52;
   return;
  }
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
   float delta=length(hist.rgb-indirect.rgb)/(.085+length(hist.rgb)+length(indirect.rgb));
   trust*=1.-.68*smoothstep(.68,.98,delta)*smoothstep(.1,.55,length(hist.rgb));
  indirect=mix(indirect,hist,trust);
 }
}
