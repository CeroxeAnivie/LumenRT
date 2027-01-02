#ifndef LF_LABPBR
#define LF_LABPBR
uniform sampler2D normals,specular;
#ifdef LF_TERRAIN
flat in vec4 lfTile;
#endif
// Construct a UV-oriented frame even for mirrored faces. V increases down the atlas (DirectX normals).
mat3 cotangentFrame(vec3 normal,vec3 dx,vec3 dy,vec2 a,vec2 b){
 float det=a.x*b.y-a.y*b.x;
 vec3 t=(dx*b.y-dy*a.y)*sign(det),v=(dy*a.x-dx*b.x)*sign(det);
 t-=normal*dot(t,normal);v-=normal*dot(v,normal);
 return mat3(unit(t*1e6),unit(v*1e6),normal);
}
vec3 decodeNormal(mat3 frame,vec2 rg){
 vec2 xy=rg*2.-1.;
 if(dot(xy,xy)<.00004)return frame[2];
 vec3 normal=frame*vec3(xy,sqrt(max(0.,1.-dot(xy,xy))));
 return dot(normal,normal)>.0001?unit(normal):frame[2];
}
// Use explicit derivatives: the intersection loop isn't uniform across pixels. Clamp to this quad,
// not the atlas, so masonry relief can never sample the adjacent sprite, even on partial blocks.
#ifdef LF_TERRAIN
vec2 reliefUV(vec2 st,vec2 dx,vec2 dy,vec3 viewTS,float elevation,float dist){
 if(RELIEF_STEPS==0||elevation>.998||dist>=18.||viewTS.z<.12)return st;
 vec2 radius=lfTile.zw;
 vec2 pad=.55/vec2(textureSize(normals,0))+.5*(abs(dx)+abs(dy));
 if(any(lessThanEqual(radius,pad*2.))||any(greaterThan(abs(st-lfTile.xy),radius)))return st;
 float fade=(1.-smoothstep(8.,18.,dist))*smoothstep(.12,.36,viewTS.z);
 vec2 ray=-viewTS.xy*(.5*radius)*fade/max(.32,viewTS.z);
 float extent=max(abs(ray.x)/radius.x,abs(ray.y)/radius.y);
 if(extent<.002)return st;
 // Constrain each component at the actual hit, never shorten the entire
 // ray because the other axis approaches a horizontal/vertical seam.
 vec2 safeRadius=max(radius-pad,abs(st-lfTile.xy));
 vec2 lower=lfTile.xy-safeRadius,upper=lfTile.xy+safeRadius;
 // Allocate the full budget only when the projected height ray spans a
 // significant number of pixels. Head-on views still refine the last hit.
 vec2 pixelFootprint=max(abs(dx)+abs(dy),1./vec2(textureSize(normals,0)));
 float travel=length(ray/pixelFootprint);
 int layers=min(RELIEF_STEPS,max(4,int(ceil(1.6*travel))));
 float inv=1./float(max(layers,1));float prev=1.-elevation;
 for(int i=1;i<=layers;i++){
  float t=float(i)*inv;vec2 at=clamp(st+ray*t,lower,upper);
  float diff=1.-textureGrad(normals,at,dx,dy).a-t;
  if(diff<=0.){
   // Refine only the final bracket. With shallow 128x mortar even the first layer
   // can cross the whole feature. Keep the first confirmed hit on a height step.
   float lo=t-inv,hi=t;
   if(RELIEF_STEPS>=8){
    for(int j=0;j<2;j++){
     float mid=(lo+hi)*.5;
     float f=1.-textureGrad(normals,clamp(st+ray*mid,lower,upper),dx,dy).a-mid;
     if(f>0.){lo=mid;prev=f;}else{hi=mid;diff=f;}
    }
   }
   // Interpolation across a discontinuity can resample the empty side.
   // On a constant plateau the sampled depth is the exact intersection.
   float depth=hi+diff;
   return clamp(st+ray*(abs((lo+prev)-depth)<1e-6?clamp(depth,lo,hi):hi),lower,upper);
  }
  prev=diff;
 }
 return st;
}
float reliefVisibility(vec2 at,vec2 dx,vec2 dy,float height,vec3 incoming,float dist){
 float depth=1.-height;
 if(RELIEF_STEPS<8||depth<.015||incoming.z<.04||dist>=13.)return 1.;
 vec2 radius=lfTile.zw;
 vec2 pad=.55/vec2(textureSize(normals,0))+.5*(abs(dx)+abs(dy));
 vec2 ray=incoming.xy*(.5*radius)*depth/max(.12,incoming.z);
 float occ=0.;const int steps=min(8,max(3,RELIEF_STEPS/3));
 for(int i=1;i<=steps;i++){
  float t=float(i)/float(steps+1);vec2 q=at+ray*t;
  if(any(greaterThanEqual(abs(q-lfTile.xy),radius-pad)))break;
  float blockHeight=textureGrad(normals,q,dx,dy).a;
  occ=max(occ,(1.-.33*t)*smoothstep(.008,.042,blockHeight-height-t*depth));
 }
 return 1.-occ*(1.-smoothstep(6.,13.,dist));
}
#endif
void decodeSpec(vec4 s,inout float smoothInv,inout float f0,inout float pore,inout float scatterPower,inout float glow){
 // Iris supplies transparent black for missing _s sprites. Opaque black is an intentional F0 of zero.
 ivec4 bytes=ivec4(round(s*255.));
 if(all(equal(bytes,ivec4(0))))return;
 smoothInv=1.-s.r; // The GGX alpha is squared once in the lighting stage.
 f0=s.g;
 pore=bytes.b<=64?float(bytes.b)/64.:0.;
 scatterPower=max(0.,float(bytes.b-65)/190.);
 glow=bytes.a==255?0.:float(bytes.a)/254.;
}
#endif
