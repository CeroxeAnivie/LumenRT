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
   float cover=smoothstep(.46,.70,cloudBody(xz));
   float facing=sat(dot(sunDir(),R));
   vec3 cloud=skyLight()*vec3(.60,.64,.72)+solarLight()*(.086+.09*sq(facing));
   cloud+=vec3(.61,.233,.097)*dusk()*(1.-rainStrength)*(.17+.83*sq(facing));
   environment=mix(environment,cloud*sky,cover*.87*(1.-smoothstep(365.,1060.,plane)));
  }
 }
#endif
 return environment;
}
uniform usampler3D lfUvGrid;
// The composite pass adds the eye-to-surface segment. Reconstruct only the
// missing part of the optical path, including the nonlinear near-field fade.
vec3 mirrorAir(vec3 color,vec3 p,vec3 ray,float range,float sky,bool lake){
 #if LF_WORLD == 0
 if(lake&&range>1.&&sky>.12){
  float nearD=length(p-eyeOrigin()),total=nearD+range;
  float clear=(1.-rainStrength)*STYLE_MIX;
  float a=nearD*mix(1.,.115+.57*smoothstep(9.,125.,nearD),clear);
  float b=total*mix(1.,.115+.57*smoothstep(9.,125.,total),clear);
  float height=cameraPosition.y+p.y+.36*ray.y*range;
  float valley=sq(sat(1.-abs(height-64.)/27.));
  float air=(.00125+.0029*dusk()+.0058*rainStrength)*(.31+.69*exp(-.021*max(-18.,height-63.)));
  air+=valley*sky*(.0011+.006*dusk()+.0038*rainStrength)*.88;
  float veil=1.-exp(-max(0.,b-a)*air*1.17);
  veil=max(veil,smoothstep(.65*far,.965*far,length(p.xz+ray.xz*range)));
  vec3 horizon=atmosphere(unit(vec3(ray.x,max(.066,ray.y),ray.z)))*mix(vec3(.70,.83,.98),vec3(1.),rainStrength);
  color=mix(color,horizon,veil*sky);
 }
 #endif
 return color;
}
#if REFLECT_STEPS > 10
vec3 worldReflection(vec3 p,vec3 R,float rough,int budget,vec3 environment,float sky,float weight,bool lake){
 SurfaceHit hit=intersectScene(p,R,budget,48.,ivec3(-1));
 if(hit.bits==0u){
    float range;vec3 outside=distantBounce(p,R,hit.t,environment,sky,range);
    return mirrorAir(outside,p,R,range,sky,lake)*hit.filterRGB;
 }
 if(voxelId(hit.bits)==18){
   vec3 pos=p+R*hit.t+hit.normal*.002;
   vec3 incoming=skyLight()*.38*sky+fluxAt(pos)*.12;
   float nl=sat(dot(hit.normal,lightDir()));
   if(nl>.001)incoming+=solarLight()*nl*shadowSample(shadowCoord(pos))*cloudShadow(pos)/PI;
   #if REFLECT_STEPS >= 40
   if(weight>.06)incoming+=pointLights(pos,hit.normal,-R,vec3(.04),.8,.5,LOCAL_SOURCES,false).diffuse;
   else incoming+=fluxAt(pos)*.28;
   #else
   incoming+=fluxAt(pos)*.28;
   #endif
  return hit.filterRGB*mirrorAir(linearize(voxelTint(hit.bits))*incoming,p,R,hit.t,sky,lake);
 }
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
  if(facet!=0u&&rough<.34&&gloss>.56&&code>.015){
   vec3 throughput=schlick(materialF0(albedo,code),-dot(R,hit.normal))*sq(gloss);
   color*=1.-throughput;
   vec3 pos=q,normal=hit.normal,dir=R;
   float sky=float((facet>>27u)&15u)/15.;
   const int depth=REFLECT_STEPS>=40?8:(REFLECT_STEPS>=18?4:2);
   float energyFloor=max(mix(.004,.019,smoothstep(.04,.34,rough)),.001/max(.001,weight));
   for(int i=0;i<depth;i++){
    if(max(throughput.r,max(throughput.g,throughput.b))<energyFloor)break;
    dir=reflect(dir,normal);pos+=normal*.002;
    float remaining=max(throughput.r,max(throughput.g,throughput.b));
    int steps=max(6,int(float(budget)*mix(.48,1.,smoothstep(.02,.26,remaining))));
    SurfaceHit h=intersectScene(pos,dir,steps,48.,ivec3(-1));
    throughput*=h.filterRGB;
    if(h.bits==0u){
     color+=throughput*distantBounce(pos,dir,h.t,reflectedSky(pos,dir,sky),sky);break;
    }
    pos+=dir*h.t;normal=h.normal;
    vec3 diffuse=readRadiance(h,false);
    uint f=0u;
    if(i+1<depth&&voxelId(h.bits)!=18)f=texelFetch(lfFacets,faceAt(h.cell,faceOf(normal)),0).r;
    vec3 next=vec3(0.);
    if(f!=0u){
     sky=float((f>>27u)&15u)/15.;
     float shine=1.-float((f>>23u)&15u)/15.;
     vec3 F=materialF0(linearize(facetColor(f,h.bits)),float((f>>15u)&255u)/255.);
     next=schlick(F,-dot(dir,normal))*sq(shine);
    }
    color+=throughput*(diffuse*(1.-next)+voxelEmission(h.bits)*5.2*LAMP_GAIN);
    throughput*=next;
   }
  }
  vec3 outgoing=color+selfLight;
  #if LF_WORLD == 0
   // Reduce the hard switch between the last reflected cell and distant haze.
   float aerial=1.-exp2(-hit.t*(.002+.003*dusk()+.007*rainStrength));
   outgoing=mix(outgoing,environment,aerial*float((facet>>27u)&15u)/15.);
  #endif
  return mirrorAir(outgoing,p,R,hit.t,sky,lake)*hit.filterRGB;
}
#endif
// Project origin and direction once. Only fetch a reconstructed depth on a possible crossing.
vec3 rayUV(vec4 start,vec4 slope,float t){
 vec4 c=start+t*slope;c.xy*=sceneScale;return c.xyz/max(c.w,.00001)*.5+.5;
}
vec3 reflectScene(vec3 p,vec3 R,float rough,float sky,float jitter,float weight,bool lake){
 vec3 screen=vec3(0.);float confidence=0.;
#if REFLECT_STEPS > 0
 float distanceEye=length(p-eyeOrigin());
 vec4 startV=gbufferModelView*vec4(p,1.),dirV=gbufferModelView*vec4(R,0.);
 vec4 start=gbufferProjection*startV,slope=gbufferProjection*dirV;
 float stepSize=.12+distanceEye*.013;float t=stepSize*(.76+.24*jitter);float prev=0.;
 for(int i=0;i<REFLECT_STEPS;i++){
  vec3 q=rayUV(start,slope,t);
  if(!inScene(q.xy)||q.z<0.||q.z>1.)break;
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
    vec2 at=rayUV(start,slope,hi).xy;vec2 border=.5*sceneScale-abs(at-.5);
    // Reject false crossings before using the screen-space sample at a foreground edge.
    float hitZ=viewAt(at,textureLod(depthtex1,at,0.).r).z;
    float gap=abs(hitZ-(startV.z+hi*dirV.z));
    float allowance=.045+.004*abs(hitZ)+stepSize*.084;
    if(gap>allowance*2.)break;
    float spread=min(5.,sq(rough)*viewHeight*.054*hi/max(-hitZ,.2));
    if(lake)spread=max(spread,min(2.6,viewHeight*.00165)*smoothstep(18.,82.,hi));
    // Fade the full rough footprint before any tap crosses the screen edge.
    vec2 margin=border-spread*pixel();
    confidence=smoothstep(.006,.081,min(margin.x,margin.y))*smoothstep(.025,.21,hi)*(1.-smoothstep(allowance,allowance*2.,gap));
    if(confidence<=0.)break;
    screen=textureLod(colortex4,at,0.).rgb;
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
    screen=mirrorAir(screen,p,R,hi,sky,lake);
    break;
   }
  }
  prev=t;t+=stepSize;stepSize*=1.18;
 }
 if((1.-confidence)*weight<.0008&&confidence>.85)return screen;
#endif
 vec3 environment=reflectedSky(p,R,sky);
#if REFLECT_STEPS > 10
 float trust=gridWeight(p);
  vec3 skyOnly=environment;
  #if REFLECT_STEPS == 14
   // Spend off-screen work on close reflectors. Distant water retains
   // the screen trace, sky and atmospheric reflection.
   weight*=1.-smoothstep(16.,24.,distanceEye);
   if(distanceEye>24.)return mix(environment,screen,confidence);
  #endif
   const float residualFloor=REFLECT_STEPS>=40?.006:(REFLECT_STEPS>=28?.027:.055);
   // The screen trace already covers visible geometry. For a far lake,
   // shift the offscreen continuation to the outer field once its ray
   // footprint is larger than fine geometry, avoiding two traversals.
   if(lake)trust*=1.-smoothstep(REFLECT_STEPS>=40?28.:17.,REFLECT_STEPS>=40?45.:30.,distanceEye);
   if(trust<.999&&outerWeight(p)>.01&&weight*(1.-confidence)>residualFloor){
   float range;vec3 outside=distantBounce(p,R,0.,skyOnly,sky,range);
   environment=mix(environment,mirrorAir(outside,p,R,range,sky,lake),outerWeight(p));
  }
   if(trust>.01&&weight*(1.-confidence)>residualFloor){
  int budget=int(mix(float(RAY_STEPS)*1.45,min(15.,float(RAY_STEPS)),smoothstep(.32,.58,rough)));
   float wing=0.;vec3 cone=vec3(0.);
   #if REFLECT_STEPS >= 28
    wing=.48*smoothstep(.22,.4,rough)*(1.-smoothstep(.55,.72,rough))*(1.-smoothstep(.7,.95,confidence));
    if(wing*weight*(1.-confidence)<.008)wing=0.;
    if(wing>0.)cone=unit(cross(R,abs(R.y)<.95?vec3(0,1,0):vec3(1,0,0)))*(.24*sq(rough));
   #endif
   vec3 hit=vec3(0.);
   for(int tap=0;tap<(wing>0.?3:1);tap++){
    vec3 ray=tap==0?R:unit(R+(tap==1?cone:-cone));
    float w=tap==0?1.-wing:.5*wing;
    hit+=worldReflection(p,ray,rough,budget,skyOnly,sky,weight*w*(1.-confidence),lake)*w;
   }
  environment=mix(environment,hit,trust);
 }
#endif
 return mix(environment,screen,confidence);
}
vec3 reflectScene(vec3 p,vec3 R,float rough,float sky,float jitter,float weight){
 return reflectScene(p,R,rough,sky,jitter,weight,false);
}
#endif
