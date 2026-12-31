#ifndef LF_REFLECTION
#define LF_REFLECTION
#include "/lib/sky.glsl"
#include "/lib/rays.glsl"
uniform sampler2D colortex4;
uniform sampler2D depthtex1;
vec3 reflectedSky(vec3 p,vec3 R,float sky){
 vec3 environment=atmosphere(R)*mix(.06,1.,sky*sky)*(.34+.66*smoothstep(-.33,.08,R.y));
#if LF_WORLD == 0 && CLOUD_STEPS > 0
 if(R.y>.025&&sky>.45){
  float plane=(186.-cameraPosition.y-p.y)/R.y;
  if(plane>0.&&plane<2400.){
   vec2 xz=p.xz+cameraPosition.xz+R.xz*plane-frameTimeCounter*vec2(1.25,.53);
   float cover=smoothstep(.455,.72,cloudBody(xz));
   vec3 cloud=skyLight()*.67+solarLight()*.092+vec3(.23,.072,.042)*dusk()*(1.-rainStrength);
   environment=mix(environment,cloud*sky,cover*.87*(1.-smoothstep(900.,2400.,plane)));
  }
 }
#endif
 return environment;
}
uniform sampler2D lfAtlas;
uniform usampler3D lfUvGrid;
vec3 worldReflection(vec3 p,vec3 R,float rough,int budget,vec3 environment){
 SurfaceHit hit=intersectScene(p,R,budget,36.,ivec3(-1));
 if(hit.bits==0u)return environment*hit.filterRGB;
 vec3 q=p+R*hit.t;int face=faceOf(hit.normal);ivec3 at=faceAt(hit.cell,face);
 uint facet=texelFetch(lfFacets,at,0).r;
 vec3 color=readRadiance(hit,false);vec3 albedo=linearize(facetColor(facet,hit.bits));
 uint address=texelFetch(lfUvGrid,at,0).r;
 if(address!=0u&&rough<.46){
  vec2 center=vec2((address>>14u)&16383u,address&16383u);
  float halfSize=exp2(2.+float((address>>28u)&7u));
  vec3 m=q-cellCenter(hit.cell);
  vec2 uvFace=face<2?vec2(-m.z*hit.normal.x,-m.y):(face<4?vec2(m.x,m.z*hit.normal.y):vec2(m.x*hit.normal.z,-m.y));
  vec2 extent=vec2(textureSize(lfAtlas,0));
  float lod=clamp(log2(max(1.,halfSize*(rough*rough*.42+.0025*hit.t))),0.,log2(halfSize)-1.);
  vec2 limit=vec2(halfSize-.52*exp2(ceil(lod)));
  vec2 uvTile=(center+clamp(uvFace*2.*halfSize,-limit,limit))/extent;
  vec3 detail=linearize(textureLod(lfAtlas,uvTile,lod).rgb);
  vec3 ratio=clamp((detail+.022)/(albedo+.022),vec3(.22),vec3(3.));
  color*=mix(vec3(1.),ratio,.78*(1.-smoothstep(.16,.46,rough)));
 }
 vec3 selfLight=voxelEmission(hit.bits)*5.2*LAMP_GAIN;
 float code=float((facet>>15u)&255u)/255.;float gloss=1.-float((facet>>23u)&15u)/15.;
 if(facet!=0u&&rough<.28&&gloss>.56&&hit.t<15.&&code>.015){
  vec3 secondary=reflect(R,hit.normal);
   vec3 farSky=reflectedSky(q,secondary,float((facet>>27u)&15u)/15.);
  RayResult nextRay=traceGrid(q+hit.normal*.046,secondary,min(budget,18),13.,farSky);
  color+=nextRay.rgb*schlick(materialF0(albedo,code),-dot(R,hit.normal))*gloss*gloss;
 }
  vec3 outgoing=color+selfLight;
  #if LF_WORLD == 0
   // Reduce the hard switch between the last reflected cell and distant haze.
   float aerial=1.-exp2(-hit.t*(.002+.003*dusk()+.007*rainStrength));
   outgoing=mix(outgoing,environment,aerial*float((facet>>27u)&15u)/15.);
  #endif
  return outgoing*hit.filterRGB;
}
// Project origin and direction once. Only fetch a reconstructed depth on a possible crossing.
vec3 rayUV(vec4 start,vec4 slope,float t){
 vec4 c=start+t*slope;return c.xyz/max(c.w,.00001)*.5+.5;
}
vec3 reflectScene(vec3 p,vec3 R,float rough,float sky,float jitter){
 vec3 screen=vec3(0.);float confidence=0.;
#if REFLECT_STEPS > 0
 float distanceEye=length(p-eyeOrigin());
 vec4 startV=gbufferModelView*vec4(p,1.),dirV=gbufferModelView*vec4(R,0.);
 vec4 start=gbufferProjection*startV,slope=gbufferProjection*dirV;
 float stepSize=.12+distanceEye*.013;float t=stepSize*(.76+.24*jitter);float prev=0.;
 for(int i=0;i<REFLECT_STEPS;i++){
  vec3 q=rayUV(start,slope,t);
  if(!inside(q.xy)||q.z<0.||q.z>1.)break;
  float z=textureLod(depthtex1,q.xy,0.).r;
  if(z<q.z){
   float diff=viewAt(q.xy,z).z-(startV.z+t*dirV.z);
   if(diff>0.&&diff<.12+stepSize*1.4){
    float lo=prev,hi=t;
     const int refinements=REFLECT_STEPS<=10?3:(REFLECT_STEPS<28?4:6);
     for(int k=0;k<refinements;k++){
     float mid=(lo+hi)*.5;vec3 m=rayUV(start,slope,mid);
     if(textureLod(depthtex1,m.xy,0.).r<m.z)hi=mid;else lo=mid;
    }
    vec2 at=rayUV(start,slope,hi).xy;vec2 border=min(at,1.-at);
    // Reject false crossings before using the screen-space sample at a foreground edge.
    float hitZ=viewAt(at,textureLod(depthtex1,at,0.).r).z;
    float gap=abs(hitZ-(startV.z+hi*dirV.z));
    float allowance=.045+.004*abs(hitZ)+stepSize*.084;
    if(gap>allowance*2.)break;
    confidence=smoothstep(.006,.081,min(border.x,border.y))*smoothstep(.025,.21,hi)*(1.-smoothstep(allowance,allowance*2.,gap));
    screen=textureLod(colortex4,at,0.).rgb;
    // Prefilter only resolvable rough lobes. A mirror still needs just one color fetch.
    float spread=min(5.,sq(rough)*viewHeight*.054*hi/max(-hitZ,.2));
    if(spread>.55){
      // Reject unrelated silhouettes in the rough lobe. Reuse the hit's
      // depth and keep a sharp centre, even at a partially visible edge.
      vec2 r=pixel()*spread;
      vec3 total=screen;float weight=1.;
      const int taps=REFLECT_STEPS<18?2:(REFLECT_STEPS<40?4:6);
      for(int k=0;k<taps;k++){
       float phi=float(k)*6.283185/float(taps)+.68;
       vec2 st=at+r*vec2(cos(phi),sin(phi));
       if(!inside(st))continue;
       float delta=abs(viewAt(st,textureLod(depthtex1,st,0.).r).z-hitZ);
       float w=1.-smoothstep(.06,.16+spread*abs(hitZ)*.009,delta);
       if(w>.005){total+=textureLod(colortex4,st,0.).rgb*w;weight+=w;}
      }
      screen=mix(screen,total/weight,.86*smoothstep(.55,1.95,spread));
    }
    break;
   }
  }
  prev=t;t+=stepSize;stepSize*=1.18;
 }
 if(confidence>.995)return screen;
#endif
 vec3 environment=reflectedSky(p,R,sky);
#if REFLECT_STEPS > 0
 float trust=gridWeight(p);
 if(confidence<.995&&trust>.01){
  int budget=int(mix(float(RAY_STEPS)*1.45,min(15.,float(RAY_STEPS)),smoothstep(.32,.58,rough)));
   vec3 hit=worldReflection(p,R,rough,budget,environment);
  environment=mix(environment,hit,trust);
 }
#endif
 return mix(environment,screen,confidence);
}
#endif
