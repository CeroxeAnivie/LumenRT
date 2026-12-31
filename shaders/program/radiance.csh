#include "/lib/common.glsl"
#include "/lib/sky.glsl"
#include "/lib/transport.glsl"
#include "/lib/spark.glsl"
#if PARTICLE_LIGHTS > 0
uniform sampler3D lfSparkLight,lfOldSparkLight;
#endif
// One invocation per block, no work for empty cells or enclosed faces. Do not read the
// current parity while writing it. Each update transports one more diffuse bounce.
layout(local_size_x=4,local_size_y=4,local_size_z=4) in;
const ivec3 workGroups = ivec3(24,16,24);
layout(rgba16f) uniform writeonly image3D lfCacheA,lfCacheB;
#include "/lib/transmission.glsl"
vec3 incidentSun(vec3 p,vec3 n){
 #if LF_WORLD == -1
 return vec3(0.);
 #else
 vec3 L=lightDir();float nl=dot(n,L);if(nl<=.0)return vec3(0.);
 vec3 sc=shadowCoord(p);sc.z-=.00017;
 if(!inside(sc.xy)||sc.z>1.||sc.z<0.)return vec3(0.);
  vec3 filterRGB=transmittedSun(sc);
 return solarLight()*filterRGB*(nl/PI)*cloudShadow(p);
 #endif
}
void main(){
 ivec3 c=ivec3(gl_GlobalInvocationID);uint b=texelFetch(lfGrid,c,0).r;
 if(b==0u)return;
 int id=voxelId(b);if(passing(id))return;
 bool reuse=frameCounter>2&&distance(cameraPosition,previousCameraPosition)<4.;
 vec3 center=cellCenter(c);ivec3 worldCell=ivec3(floor(center+cameraPosition));
 float seed=hash12(vec2(worldCell.xz)+float(worldCell.y)*vec2(.67,3.47));
 float seq=HISTORY>0.?float(frameCounter%256):0.;
 for(int face=0;face<6;face++){
  ivec3 at=faceAt(c,face);uint f=texelFetch(lfFacets,at,0).r;
  if(f==0u)continue;
  vec3 n=faceNormal(face);vec3 p=center+n*.557;
  if((id==19&&face==2)||(id==20&&face==3))p=center+n*.055;
  vec3 color=linearize(facetColor(f,b));float code=float((f>>15u)&255u)/255.;
  float rough=float((f>>23u)&15u)/15.;float sky=float((f>>27u)&15u)/15.;
  vec3 albedo=color*(1.-metallic(code))*(1.-materialF0(color,code));
  albedo+=metallic(code)*materialF0(color,code)*(.05+.32*rough);
  vec2 h=fract(vec2(seed,seed*3.1)+vec2(.75487767,.56984029)*seq+float(face)*vec2(.19,.71));
   // A near-field antithetic pair on the two upper budgets, one rotating
   // sample elsewhere. The cache propagates energy; it never adds emission
   // twice. Sky radiance is sampled in the actual direction of escape.
   vec3 bounce=vec3(0.);
   int paths=GI_RAYS>=3&&dot(center,center)<(GI_RAYS==4?576.:144.)?2:1;
   for(int sampleIndex=0;sampleIndex<paths;sampleIndex++){
    vec2 u=sampleIndex==0?h:vec2(1.-h.x,fract(h.y+.5));
    vec3 wi=hemi(n,u);
    SurfaceHit other=intersectScene(p,wi,min(20,RAY_STEPS),16.,ivec3(-1));
    vec3 indirect=vec3(0.);
    if(other.bits!=0u){
     if(reuse)indirect=readRadiance(other,true);
    }else{
    #if LF_WORLD == 0
     indirect=skyRadiance(wi)*smoothstep(.02,.78,sky);
    #else
     indirect=skyRadiance(wi);
    #endif
    }
    bounce+=indirect*other.filterRGB;
   }
   bounce/=float(paths);
  vec3 direct=incidentSun(p,n)+pointLights(p,n,n,vec3(0.),1.,h.y,min(LOCAL_SOURCES,3),false).diffuse;
  #if PARTICLE_LIGHTS > 0
  // Particle quads are submitted later in the frame. Reproject the previous sparse light field.
  ivec3 oldSpark=c+ivec3(n)-HALF_GRID+SPARK_SIZE/2+ivec3(floor(cameraPosition)-floor(previousCameraPosition));
  if(reuse&&sparkInside(oldSpark)){
    vec4 s=(frameCounter&1)==0?texelFetch(lfOldSparkLight,oldSpark,0):texelFetch(lfSparkLight,oldSpark,0);
    if(s.a>=1.&&s.a<=125.&&all(lessThanEqual(abs(s.rgb),vec3(2.2))))direct+=s.rgb*.26*PARTICLE_GLOW;
  }
  #endif
  // The cache excludes self emission. Point-light visibility accounts for it exactly once.
   // Bound loop gain independently of the display gain. A white chamber
   // must not generate energy when the user increases GI_GAIN to 1.5.
   vec3 value=min(albedo,vec3(.92))*(direct+.87*min(bounce,vec3(4.)));
  float tag=facetTag(b,f);
  if(reuse&&HISTORY>0.){
   vec4 prior=cachedFace(c,face,true);
   if(prior.a==tag&&all(lessThanEqual(abs(prior.rgb),vec3(16.)))){
     vec3 key=direct*albedo;
     float change=abs(lum(value)-lum(prior.rgb))/(.12+lum(value)+lum(prior.rgb));
     float trust=min(HISTORY,.85)*(1.-.55*smoothstep(.56,.92,change));
     vec3 ceiling=key+vec3(.49+min(.9,lum(bounce)));
    value=mix(value,clamp(prior.rgb,vec3(0.),ceiling),trust);
   }
  }
  vec4 packet=vec4(clamp(value,vec3(0.),vec3(15.)),tag);
  if(frameCounter%2==0)imageStore(lfCacheA,at,packet);else imageStore(lfCacheB,at,packet);
 }
}
