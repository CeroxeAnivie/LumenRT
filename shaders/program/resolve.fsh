#include "/lib/common.glsl"
in vec2 uv;
uniform sampler2D colortex0,colortex3,colortex6,colortex7;
uniform sampler2D depthtex0;
const bool colortex7Clear = false;
/* RENDERTARGETS: 7 */
layout(location=0) out vec4 history;
vec3 readCurrent(vec2 p){return textureLod(colortex0,p,0.).rgb;}
void main(){
 float z=textureLod(depthtex0,uv,0.).r;
 vec3 p=worldAt(uv,z);float dist=length(p-eyeOrigin());
 vec3 cur=readCurrent(uv);float previousDistance=length(p+(cameraPosition-previousCameraPosition)-eyeOrigin());
 vec4 mat=textureLod(colortex3,uv,0.);float motion=mat.a;vec2 surface=textureLod(colortex6,uv,0.).rg;float trans=surface.r;
 int kind=int(round(mat.r*255.))&63;
 bool fineMesh=mat.r>.5&&trans<.1;
 bool lava=(kind==12||kind==25||(kind>=47&&kind<=61))&&trans<.1&&motion<.25;
 bool cutout=kind==4||kind==5;
 bool sky=z>=.999999;
 vec2 old;
 if(sky){
  // Match the direction used by fullSky; walking and camera bob translate
  // nearby geometry, not the sky. Retain rotation, roll and projection changes.
  vec4 prev=gbufferPreviousProjection*gbufferPreviousModelView*vec4(p-eyeOrigin(),0.);
  old=prev.w>0.?prev.xy/prev.w*(.5*sceneScale)+.5:vec2(-1.);
 }else old=previousUV(p);
 vec2 px=pixel();
 vec3 a=readCurrent(uv+vec2(px.x,0)),b=readCurrent(uv-vec2(px.x,0));
 vec3 c=readCurrent(uv+vec2(0,px.y)),d=readCurrent(uv-vec2(0,px.y));
 vec3 lo=min(cur,min(min(a,b),min(c,d))),hi=max(cur,max(max(a,b),max(c,d)));
 vec3 mean=(a+b+c+d)*.25;
 // Integrate subpixel coverage inside a canopy, never across its outline.
 // Reuse the existing colour taps; only distant leaves fetch material IDs.
 if(kind==4&&dist>13.&&trans<.1&&!sky&&DEBUG_VIEW==0){
  ivec2 ij=ivec2(gl_FragCoord.xy),end=textureSize(colortex3,0)-1;
  ivec4 ids=ivec4(round(255.*vec4(
   texelFetch(colortex3,min(ij+ivec2(1,0),end),0).r,
   texelFetch(colortex3,max(ij-ivec2(1,0),ivec2(0)),0).r,
   texelFetch(colortex3,min(ij+ivec2(0,1),end),0).r,
   texelFetch(colortex3,max(ij-ivec2(0,1),ivec2(0)),0).r)));
  vec4 leaf=vec4(equal(ids&63,ivec4(4)));
  float count=dot(leaf,vec4(1.));
  vec3 nearby=(a*leaf.x+b*leaf.y+c*leaf.z+d*leaf.w)/max(count,1.);
  float blend=smoothstep(13.,40.,dist)*min(count*.22,.67);
  cur=mix(cur,nearby,blend);
 }
 float range=lum(hi-lo)/(.025+lum(hi));
 float boundary=smoothstep(.18,.58,range);
   if(HISTORY>.0&&inScene(old)&&frameCounter>2&&distance(cameraPosition,previousCameraPosition)<5.&&DEBUG_VIEW==0&&(sky||motion<1.||lava)){
  // Reject individual bilinear taps before interpolation: averaged depths
  // can look valid even when both samples belong to different objects.
  ivec2 dims=textureSize(colortex7,0);
  vec2 q=old*vec2(dims)-.5;
  vec4 h=vec4(0.);float support=0.;
  float tol=.018+previousDistance*mix(.009,.0025,boundary);
  for(int i=0;i<4;i++){
   ivec2 k=ivec2(i&1,i>>1),ij=ivec2(floor(q))+k;
   if(any(lessThan(ij,ivec2(0)))||any(greaterThanEqual(ij,dims)))continue;
   vec2 f=1.-abs(fract(q)-vec2(k));float coeff=f.x*f.y;
   if(coeff<=0.)continue;
   vec4 tap=texelFetch(colortex7,ij,0);
   if(sky?tap.a<=6000.:abs(previousDistance-tap.a)>tol)continue;
   h+=tap*coeff;support+=coeff;
  }
  bool valid=support>.08;
  h/=max(support,.001);
  if(valid&&!any(isnan(h))&&!any(isinf(h))){
   float speed=length((old-uv)/px);
   float reject=abs(lum(h.rgb)-lum(cur))/(.08+lum(cur));
   vec3 center=(mean*4.+cur)*.2;
   vec3 sigma=sqrt(max(vec3(0.),(a*a+b*b+c*c+d*d+cur*cur)*.2-center*center));
   vec3 width=sigma*mix(1.58,1.04,sat(speed*.075+trans*.57))+vec3(.002);
   lo=max(lo,min(cur,center-width));hi=min(hi,max(cur,center+width));
   float w=HISTORY*(1.-max(motion,trans*.89))*exp(-speed*.011)*exp(-reject*.95);
   if(sky)w=min(HISTORY,.52)*(1.-smoothstep(.025,.22,reject))*(1.-.55*boundary);
   else w*=1.-boundary*mix(.58,.96,max(smoothstep(.03,.6,reject),smoothstep(.05,1.5,speed)));
    if(cutout&&!sky){
     // Slow dolly motion still has valid reprojected leaves. Never blend
     // through a newly revealed sky/branch: depth taps and hue reject remain.
     float stable=smoothstep(15.,43.,dist)*(1.-smoothstep(.65,4.5,speed));
     float hold=min(HISTORY,.80)*(1.-.4*smoothstep(.15,.95,reject));
     w=mix(min(w,.12),max(w,hold),stable*(1.-sat(trans)));
    }
    if(fineMesh&&!sky){
     float match=1.-smoothstep(.002,.014+.0015*dist,abs(h.a-previousDistance));
     w=max(w,min(HISTORY,.72)*match*(1.-smoothstep(.65,4.,speed)));
    }
   vec3 extent=(hi-lo)*.08+vec3(.003);
   // Scale the entire colour vector into the local envelope, rather than
   // clipping each channel and introducing coloured trails at silhouettes.
   vec3 mid=.5*(hi+lo);vec3 delta=h.rgb-mid;
   vec3 outside=abs(delta)/(.5*(hi-lo)+extent);
   vec3 clipped=mid+delta/max(1.,max(outside.x,max(outside.y,outside.z)));
   if(lava&&!sky){
    // Only retain very short, reprojected history on the same depth plane.
    // Never smear the glow across a shoreline or drag it behind a moving camera.
    float hold=(1.-smoothstep(.35,2.8,speed))*(1.-smoothstep(.012,.068,abs(previousDistance-h.a)));
    float peak=max(cur.r,max(cur.g,cur.b));
    vec3 prev=clamp(h.rgb,cur*.42,cur*1.68+vec3(.08,.038,.009)*peak);
    clipped=mix(clipped,prev,hold);
    w=mix(w,min(.77,HISTORY),hold);
   }
   // The front glass surface reprojects independently of the refracted scene.
   // Retain clipped history only for a matching plane and small movements.
   if(surface.g>.35&&!sky){
    float stable=(1.-smoothstep(.004,.024,abs(previousDistance-h.a)))*(1.-smoothstep(1.5,6.,speed));
    w=max(w,min(.64,HISTORY)*stable*(1.-.55*boundary));
   }
   float hueChange=length(h.rgb-cur)/(.055+length(cur)+length(h.rgb));
   w*=smoothstep(.08,.68,support)*(1.-smoothstep(.27,.69,hueChange));
   cur=mix(cur,clipped,sat(w));
  }
 }
 // Directional edge blend; never smooth the whole pixel-art image.
 float contrast=lum(hi-lo);
 if(!cutout&&contrast>.10+lum(cur)*.18&&DEBUG_VIEW==0){
  float dx=abs(lum(a-b)),dy=abs(lum(c-d));
  vec3 edge=dx>dy?(c+d)*.5:(a+b)*.5;
  float agreement=1.-smoothstep(.015,.14,abs(lum(edge-cur))/(.03+lum(cur)));
  cur=mix(cur,edge,.12*agreement);
 }
 history=vec4(min(cur,vec3(96.)),sky?12000.:min(dist,5999.));
}
