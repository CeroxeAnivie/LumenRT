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
 vec4 mat=textureLod(colortex3,uv,0.);float motion=mat.a;float trans=textureLod(colortex6,uv,0.).r;
 int kind=int(round(mat.r*255.))&63;
 bool lava=(kind==12||kind==25||(kind>=47&&kind<=61))&&trans<.1&&motion<.25;
 vec2 old=previousUV(p);bool sky=z>=.999999;
 vec2 px=pixel();
 vec3 a=readCurrent(uv+vec2(px.x,0)),b=readCurrent(uv-vec2(px.x,0));
 vec3 c=readCurrent(uv+vec2(0,px.y)),d=readCurrent(uv-vec2(0,px.y));
 vec3 lo=min(cur,min(min(a,b),min(c,d))),hi=max(cur,max(max(a,b),max(c,d)));
 vec3 mean=(a+b+c+d)*.25;
 if(HISTORY>.0&&inside(old)&&frameCounter>2&&distance(cameraPosition,previousCameraPosition)<5.&&DEBUG_VIEW==0){
  vec4 h=textureLod(colortex7,old,0.);
  bool valid=abs(previousDistance-h.a)<.095+previousDistance*.018;
  if(sky)valid=h.a>6000.;
  if(valid&&!any(isnan(h))&&!any(isinf(h))){
   float speed=length((old-uv)/px);
   float reject=abs(lum(h.rgb)-lum(cur))/(.08+lum(cur));
   vec3 center=(mean*4.+cur)*.2;
   vec3 sigma=sqrt(max(vec3(0.),(a*a+b*b+c*c+d*d+cur*cur)*.2-center*center));
   vec3 width=sigma*mix(1.58,1.04,sat(speed*.075+trans*.57))+vec3(.002);
   lo=max(lo,min(cur,center-width));hi=min(hi,max(cur,center+width));
   float w=HISTORY*(1.-max(motion,trans*.89))*exp(-speed*.011)*exp(-reject*.95);
   if(sky)w=min(w,.58);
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
   cur=mix(cur,clipped,sat(w));
  }
 }
 // Directional edge blend; never smooth the whole pixel-art image.
 float contrast=lum(hi-lo);
 if(contrast>.10+lum(cur)*.18&&DEBUG_VIEW==0){
  float dx=abs(lum(a-b)),dy=abs(lum(c-d));
  vec3 edge=dx>dy?(c+d)*.5:(a+b)*.5;
  cur=mix(cur,mix(edge,mean,.22),.24);
 }
 history=vec4(min(cur,vec3(96.)),sky?12000.:min(dist,5999.));
}
