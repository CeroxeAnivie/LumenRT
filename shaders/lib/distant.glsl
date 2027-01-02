#ifndef LF_DISTANT
#define LF_DISTANT
uniform usampler3D lfDistant;
// The outer field retains one material per block. The 4-block index skips
// empty space only; a single opaque wall still intersects at its actual face.
#if defined(LF_OUTER_RANGE) || defined(LF_SHADOW_DIRECTIVES)
#include "/lib/sun_sample.glsl"
float outerWeight(vec3 p){
 vec3 edge=vec3(OUTER_HALF)-abs(outerPos(p)-vec3(OUTER_HALF));
 return smoothstep(1.,10.,min(edge.x,min(edge.y,edge.z)))*(1.-smoothstep(shadowDistance*.84,shadowDistance,length(p.xz)));
}
SurfaceHit outerRay(vec3 p,vec3 d,float start,float limit,ivec3 source){
 SurfaceHit hit=SurfaceHit(0u,ivec3(0),vec3(0.),limit,vec3(1.));
 vec3 initial=outerPos(p),sg=mix(vec3(-1.),vec3(1.),greaterThanEqual(d,vec3(0.)));
 vec3 inv=sg/max(abs(d),vec3(1e-8));float t=start;
  vec3 normal=-d;
  float ceiling=float(texelFetch(lfLights,OUTER_TOP,0).r);
  if(ceiling>0.&&d.y>=0.&&initial.y+d.y*start>=ceiling)return hit;
  if(ceiling>0.&&d.y>.00001)limit=min(limit,(ceiling-initial.y)/d.y);
  if(start>0.){
   vec3 entry=(floor(initial+d*(start+.0001))+max(-sg,vec3(0.))-initial)*inv;
   entry=mix(entry,vec3(-1e9),lessThan(abs(d),vec3(1e-8)));
   normal=faceNormal(faceOf(-sg*vec3(greaterThanEqual(entry,vec3(max(entry.x,max(entry.y,entry.z)))))));
  }
  // No contribution can survive a sufficiently deep stack of filters.
  for(int i=0;i<96&&t<limit;i++){
  ivec3 c=ivec3(floor(initial+d*(t+.0001)));
  if(!outerInside(c)||all(equal(c,source)))break;
  int span=1;
  if(ceiling>0.){
   uint coarse=texelFetch(lfLights,farBrick(c),0).r;
   if(coarse==0u)span=32;
   else if((coarse&octantBit(c>>3))==0u)span=16;
  }
  if(span==1){
   uint mask=texelFetch(lfDistant,outerTile(c>>2),0).r;
   span=mask==0u?4:((mask&octantBit(c))==0u?2:1);
  }
  vec3 stop=vec3(c&(~(span-1)))+max(sg,vec3(0.))*float(span);
  vec3 crossing=mix((stop-initial)*inv,vec3(1e9),lessThan(abs(d),vec3(1e-8)));
  float nextT=min(limit,min(crossing.x,min(crossing.y,crossing.z)));
   if(span==1&&(i>0||start>0.)){
   uint b=texelFetch(lfDistant,c,0).r;
   if(b!=0u){
    int id=voxelId(b);
    if(passing(id)){
     hit.filterRGB*=filterVoxel(b,max(.0,nextT-t));
     if(max(hit.filterRGB.r,max(hit.filterRGB.g,hit.filterRGB.b))<.001)return hit;
    }
    else{
     float y0=initial.y+d.y*t-float(c.y),y1=initial.y+d.y*nextT-float(c.y);
     if((id!=19||min(y0,y1)<.5)&&(id!=20||max(y0,y1)>.5)){
       if((id==19&&y0>.5)||(id==20&&y0<.5)){
        t=(float(c.y)+.5-initial.y)/d.y;normal=vec3(0.,id==19?1.:-1.,0.);
       }
       hit.cell=c;hit.bits=b;hit.t=t;hit.normal=unit(normal);return hit;
     }
    }
   }
  }
  normal=-sg*vec3(lessThanEqual(crossing,vec3(nextT)));
  t=max(t+.0001,nextT);
 }
 return hit;
}
vec3 outerLamps(vec3 p,vec3 n){
 vec3 at=outerPos(p);ivec3 tile=ivec3(floor(at))>>2;
 if(outerInside(tile*4)&&texelFetch(lfLights,outerLampGroup(tile>>2),0).r==0u)return vec3(0.);
 vec3 total=vec3(0.);
 for(int z=-2;z<=2;z++)for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++){
  ivec3 g=tile+ivec3(x,y,z);if(!outerInside(g*4))continue;
  uint key=texelFetch(lfDistant,outerTile(g)+ivec3(0,0,4),0).r;if(key==0u)continue;
  ivec3 src=g*4+ivec3(key&3u,(key>>2u)&3u,(key>>4u)&3u);
  uint b=texelFetch(lfDistant,src,0).r;
  vec3 delta=vec3(src)+.5-at;delta.y+=emitterBox(b).w;
  float dist=length(delta);if(dist<.02||dist>=8.)continue;
  vec3 L=delta/dist;float nl=dot(n,L);if(nl<=0.)continue;
  SurfaceHit h=outerRay(p,L,0.,dist,src);
  if(h.bits==0u)total+=h.filterRGB*voxelEmission(b)*nl*sq(1.-dist*dist/64.)*8.8/(.63+dist*dist);
 }
 return total*LAMP_GAIN;
}
vec3 distantBounce(vec3 p,vec3 d,float start,vec3 fallback,float sky,out float hitRange){
  SurfaceHit h=outerRay(p,d,start,128.,ivec3(-1));
  hitRange=h.bits==0u?0.:h.t;
 if(h.bits==0u)return fallback*h.filterRGB;
 vec3 q=p+d*h.t;
 vec3 light=skyLight()*(.18+.35*sat(h.normal.y))*sky;
  float nl=sat(dot(h.normal,lightDir()));
  vec3 outside=q+h.normal*.003;
  if(nl>.001&&sky>.01){
   // Reuse the light-view projection for secondary hits inside its valid
   // footprint. Beyond it we still need the outer visibility traversal.
   vec3 sc=shadowCoord(outside+h.normal*.05);
   if(max(abs(sc.x-.5),abs(sc.y-.5))<.47&&sc.z>.0&&sc.z<1.){
    sc.z-=.00016;
    light+=solarLight()*shadowSample(sc)*(.18*nl*sky*sky);
   }else{
    SurfaceHit shadow=outerRay(outside,lightDir(),0.,96.,ivec3(-1));
    if(shadow.bits==0u)light+=solarLight()*shadow.filterRGB*(.18*nl*sky*sky);
   }
  }
  if(voxelPower(h.bits)<.001)light+=outerLamps(outside,h.normal)*.72;
 vec3 result=linearize(voxelTint(h.bits))*light+voxelEmission(h.bits)*LAMP_GAIN*4.8;
  return h.filterRGB*mix(fallback,result,outerWeight(q));
}
vec3 distantBounce(vec3 p,vec3 d,float start,vec3 fallback,float sky){
 float unused;return distantBounce(p,d,start,fallback,sky,unused);
}
#endif

#endif
