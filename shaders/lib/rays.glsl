#ifndef LF_RAYS
#define LF_RAYS
#include "/lib/transport.glsl"
uniform sampler3D lfLightA, lfLightB;
#include "/lib/transmission.glsl"
uniform int heldItemId, heldItemId2, heldBlockLightValue, heldBlockLightValue2;
vec3 fluxAt(vec3 p){
 vec3 uv=gridPoint(p)/vec3(GRID);
 return (frameCounter%2==0?textureLod(lfLightA,uv,0.):textureLod(lfLightB,uv,0.)).rgb*gridWeight(p)*LAMP_GAIN;
}
vec3 shadowSample(vec3 s){
 if(!inside(s.xy)||s.z<0.||s.z>1.)return vec3(1.);
 return transmittedSun(s);
}
vec3 sunVisibility(vec3 p,vec3 n,float sky,float rnd){
#if LF_WORLD == -1
 return vec3(0.);
#else
 float facing=abs(dot(n,lightDir()));
 vec3 s=shadowCoord(p+n*(.025+.072*(1.-facing)));
 s.z-=.00017;
 vec3 vis=vec3(0.);
 float angle=6.28318*rnd;
 float penumbra=clamp((s.z-textureLod(shadowtex1,s.xy,0.).r)*41.,0.,1.72);
 // Preserve the filter radius in every budget. Only the disc quadrature changes.
 const int taps=GI_RAYS==1?3:(GI_RAYS==2?5:(GI_RAYS==3?8:12));
 for(int i=0;i<taps;i++){
  vec2 off=vec2(cos(angle),sin(angle))*sqrt(float(i)/float(taps-1))*(.94+penumbra)/float(shadowMapResolution);
  vis+=shadowSample(s+vec3(off,0.));angle+=2.39996;
 }
 float border=smoothstep(.41,.499,max(abs(s.x-.5),abs(s.y-.5)));
 #if LF_WORLD == 1
  sky=1.;
 #endif
 return mix(vis/float(taps),vec3(smoothstep(.78,1.,sky)),border);
#endif
}
struct RayResult{vec3 rgb;vec3 transmittance;float distanceHit;float valid;};
RayResult traceGrid(vec3 p,vec3 d,int limitSteps,float rangeLimit,vec3 miss){
 SurfaceHit h=intersectScene(p,d,limitSteps,rangeLimit,ivec3(-1));
 if(h.bits==0u)return RayResult(miss*h.filterRGB,h.filterRGB,rangeLimit,0.);
 vec3 color=readRadiance(h,false)+voxelEmission(h.bits)*5.2*LAMP_GAIN;
 return RayResult(h.filterRGB*color,vec3(0.),h.t,1.);
}
vec3 heldLight(vec3 p,vec3 n){
#ifdef HAND_LIGHT
 int power=max(heldBlockLightValue,heldBlockLightValue2);
 if(power<1||dot(p,p)>170.)return vec3(0.);
 bool left=heldBlockLightValue2>heldBlockLightValue;
 int id=left?heldItemId2:heldItemId;
 vec3 l=eyeOrigin()+mat3(gbufferModelViewInverse)*vec3(left?-.36:.36,-.29,-.44)-p;
 float dist=length(l);vec3 d=unit(l);vec3 T=vec3(1.);
 if(dist>1.25&&gridWeight(p)>.1)T=segmentVisibility(p+n*.045,p+l,ivec3(-1));
 return T*lampColor(id)*sq(float(power)/15.)*max(.04,dot(n,d))*7.2*LAMP_GAIN/(.86+dist*dist);
#else
 return vec3(0.);
#endif
}
#endif
