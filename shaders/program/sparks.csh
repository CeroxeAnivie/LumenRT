#include "/lib/common.glsl"
#include "/lib/spark.glsl"
#include "/lib/material.glsl"
layout(local_size_x=4,local_size_y=4,local_size_z=4) in;
const ivec3 workGroups = ivec3(12,8,12);
#if PARTICLE_LIGHTS > 0
layout(r32ui) uniform readonly uimage3D lfSparks;
layout(rgba16f) uniform image3D lfSparkField,lfSparkHistory;
layout(r32ui) uniform readonly uimage3D lfCells;
vec3 sampleSpark(ivec3 c){return sparkInside(c)?sparkValue(imageLoad(lfSparks,c).r):vec3(0.);}
vec3 medium(ivec3 c){
 uint b=imageLoad(lfCells,c+HALF_GRID-SPARK_SIZE/2).r;
 if(b==0u)return vec3(1.);int id=voxelId(b);
 if(isWater(id))return exp(-waterExtinction(linearize(voxelTint(b))));
 if(clearSolid(id))return paneTransmission(id,voxelTint(b),1.);
 if(id==4)return vec3(.36,.58,.29);
 return vec3(0.);
}
void gather(ivec3 c,ivec3 o,float w,inout vec3 sum,inout float score,inout ivec3 best){
 vec3 e=sampleSpark(c+o)*w;if(max(e.r,max(e.g,e.b))<.001)return;
 if(dot(vec3(o),vec3(o))>1.){
  if(any(greaterThan(abs(o),ivec3(1))))e*=medium(c+o/2);
  else{
   ivec3 a=o.x!=0?ivec3(o.x,0,0):ivec3(0,o.y,0);
   e*=.5*(medium(c+a)+medium(c+o-a));
  }
 }
 sum+=e;float v=max(e.r,max(e.g,e.b));if(v>score){score=v;best=o;}
}
#endif
void main(){
#if PARTICLE_LIGHTS > 0
 ivec3 c=ivec3(gl_GlobalInvocationID);vec3 sum=sampleSpark(c);
 float score=max(sum.r,max(sum.g,sum.b));ivec3 best=ivec3(0);
 vec3 T=medium(c);
 if(any(greaterThan(T,vec3(.0)))){
  for(int i=0;i<3;i++){
   ivec3 a=ivec3(0);a[i]=1;
   gather(c,a,.33,sum,score,best);gather(c,-a,.33,sum,score,best);
  #if PARTICLE_LIGHTS>=2
   ivec3 b=ivec3(0);b[(i+1)%3]=1;
   gather(c,2*a,.105,sum,score,best);gather(c,-2*a,.105,sum,score,best);
   gather(c,a+b,.16,sum,score,best);gather(c,a-b,.16,sum,score,best);
   gather(c,-a+b,.16,sum,score,best);gather(c,-a-b,.16,sum,score,best);
  #endif
  }
  sum*=T;
 }
 // The strongest contributing cell guides a short receiver-to-emitter visibility ray.
 float tag=score>.0?float(63+best.x+5*best.y+25*best.z):0.;
 // Smooth the secondary illumination, never the sprite itself. World-cell
 // reprojection avoids screen trails; do not retain light inside a new wall.
 vec3 outLight=sum/(1.+.64*max(sum.r,max(sum.g,sum.b)));
 bool even=(frameCounter&1)==0;
 ivec3 prev=c+ivec3(floor(cameraPosition)-floor(previousCameraPosition));
 if(HISTORY>.0&&frameCounter>2&&sparkInside(prev)&&distance(cameraPosition,previousCameraPosition)<3.&&any(greaterThan(T,vec3(.0)))){
  vec4 prior=even?imageLoad(lfSparkHistory,prev):imageLoad(lfSparkField,prev);
  if(prior.a>=0.&&prior.a<=125.&&all(lessThanEqual(abs(prior.rgb),vec3(2.2)))){
   float dt=clamp(frameTime,.001,.1);
   float rate=lum(outLight)>lum(prior.rgb)?10.:6.;
   outLight=mix(prior.rgb,outLight,1.-exp(-rate*dt));
   if(tag==0.)tag=prior.a;
   if(max(outLight.r,max(outLight.g,outLight.b))<.004){outLight=vec3(0.);tag=0.;}
  }
 }
 if(even)imageStore(lfSparkField,c,vec4(outLight,tag));
 else imageStore(lfSparkHistory,c,vec4(outLight,tag));
#endif
}
