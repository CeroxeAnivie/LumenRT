#ifndef LF_WATER
#define LF_WATER
#include "/lib/media.glsl"
#include "/lib/hydro.glsl"
uniform sampler3D lfRippleA,lfRippleB;
float waveMemory(ivec3 i){
 vec4 value=(frameCounter&1)==0?texelFetch(lfRippleA,i,0):texelFetch(lfRippleB,i,0);
  return value.a==1.?value.x:0.;
}
vec2 rippleNormal(vec3 p){
 vec3 coord=(p+fract(cameraPosition)+vec3(12.,8.,12.)-vec3(0,.08,0))*vec3(8.,1.,8.);
 vec3 edge=min(coord,vec3(192.,16.,192.)-coord);
 if(min(edge.x,edge.z)<2.||edge.y<.1)return vec2(0.);
  coord.xz-=.5;vec2 f=fract(coord.xz);
  ivec3 i=ivec3(floor(coord));ivec3 dx=ivec3(1,0,0),dz=ivec3(0,0,1);
  float a=waveMemory(i),b=waveMemory(i+dx),c=waveMemory(i+dz),d=waveMemory(i+dz+dx);
  vec2 nearSlope=mix(vec2(waveMemory(i-dx)-b,waveMemory(i-dz)-c),
                     vec2(a-waveMemory(i+2*dx),waveMemory(i+dx-dz)-d),f.x);
  vec2 farSlope=mix(vec2(waveMemory(i+dz-dx)-d,a-waveMemory(i+2*dz)),
                    vec2(c-waveMemory(i+dz+2*dx),b-waveMemory(i+dx+2*dz)),f.x);
  return 4.*mix(nearSlope,farSlope,f.y)*smoothstep(2.,14.,min(edge.x,edge.z));
}
// Compact ring derivatives: a drop needs just one cell and no finite-difference reads.
vec2 rainRing(vec2 x,float t){
 vec2 g=x*1.91;vec2 block=floor(g);float seed=hash12(block);
 float life=fract(t*1.27+seed*7.);vec2 q=fract(g)-.5-.19*(vec2(seed,hash12(block+7.13))-.5);
 float r=length(q);float front=r-life*.36;
 float mask=exp2(-sq(front*12.))*(1.-smoothstep(.31,.407,r))*sq(1.-life);
 return q/max(.012,r)*cos(front*65.)*mask;
}
vec2 waveSlope(vec2 x,float t,float fine){
 // Match the two displacement components in waterLift, then add long travelling groups.
 vec2 k=vec2(.63,.31),l=vec2(-.27,1.26);
 float swell=dot(k,x)-t*.93,crossSea=dot(l,x)-t*1.34;
 vec2 slope=.016*(k*cos(swell)+.48*l*cos(crossSea))*(.80+rainStrength*.45+thunderStrength*.45);
 vec2 sea=mat2(.842,.539,-.539,.842)*x;
 float patchWind=lfNoise(sea*.39-vec2(.23,.074)*t);
 float wind=.42+.57*patchWind+.12*sin(swell+.77*crossSea);
 float warp=.51*sin(crossSea*.75)+.39*sin(swell*.56)+2.3*(patchWind-.5);
 slope+=vec2(.014,.005)*cos(dot(x,vec2(1.53,.58))-t*1.46+warp);
 slope+=wind*vec2(-.006,.015)*cos(dot(x,vec2(-1.1,2.73))-t*1.94-.72*warp);
 if(fine>.001){
  // Advected patches bend and break crests. A second, oblique field
  // prevents the entire capillary spectrum from sharing the same phase.
  vec2 travel=sea-vec2(.38,.31)*t;
  float curl=lfNoise(travel*vec2(1.89,1.11)+warp)-.5;
  float shear=lfNoise(mat2(2.31,-1.85,1.85,2.31)*travel+13.8)-.5;
  float drift=warp*1.65+curl*2.8+.41*sin(dot(x,vec2(1.13,1.47))-.97*t);
  vec2 axis=unit(vec3(1.,.35+curl+.48*shear,0.)).xy;
  vec2 ripples=.014*axis*cos(dot(x,vec2(5.48,2.15))-t*2.94+drift)
              +vec2(.004,-.006)*cos(dot(x,vec2(3.81,-9.63))-t*3.92+2.9*shear-warp)
              +.008*axis*cos(dot(x,vec2(14.6,8.35))-t*4.91-drift+3.1*shear);
  // Narrow wind streaks leave quiet gaps between the small ripples.
  float windBand=smoothstep(-.38,.42,curl+.52*shear);
  // Capillary crests align with the wind. Locally stretch their spacing
  // across the larger swell; still patches keep the reflected silhouette.
  float cap=dot(x,vec2(19.1,7.4))+drift*2.7-6.8*t;
  ripples+=vec2(.009,.0035)*sin(cap)*windBand;
  #if GI_RAYS >= 2
   float chop=dot(x,vec2(-6.89,15.23))+1.38*drift-5.36*t;
   ripples+=vec2(-.0038,.0084)*cos(chop)*(.38+.62*wind);
  #endif
  float gust=sin(dot(x,vec2(2.31,-1.58))+warp*2.1-t*1.12);
  ripples+=vec2(.010,-.006)*cos(dot(x,vec2(23.1,-12.4))+2.7*gust+drift-t*7.3)*windBand;
  slope+=(1.22+1.06*windBand+.44*rainStrength)*wind*fine*ripples;
 }
 return slope;
}
vec3 waterNormal(vec3 n,vec3 w,bool pool){
 vec2 x=w.xz;float t=frameTimeCounter;
 float dist=length(w-cameraPosition);float fine=1.-smoothstep(9.,41.,dist);
 vec2 slope=pool?vec2(0.):-waveSlope(x,t,fine)*sign(n.y)*(1.+rainStrength*.29);
 if(rainStrength>.025&&biome_precipitation==1&&fine>.01){
  vec2 drops=rainRing(x,t);
  #if GI_RAYS >= 3
   drops+=.68*rainRing(x*1.42+7.86,t*1.12);
  #endif
  slope+=rainStrength*fine*.132*drops;
 }
 return unit(n+vec3(slope.x,0.,slope.y)*WAVE_HEIGHT*(pool?.65:1.));
}
// The contact line climbs the iron, not the whole face of the cauldron.
vec3 basinSurface(vec3 geom,vec3 w,out float edge){
 vec2 c=fract(w.xz)-.5;
 vec2 film=smoothstep(vec2(.315),vec2(.378),abs(c));
 edge=max(film.x,film.y);
 vec2 tilt=film*sign(c)*.19;
 vec3 still=waterNormal(geom,w,true);
 return unit(still-vec3(tilt.x,0.,tilt.y));
}
// Break up froth in surface space. The envelope is low frequency; individual
// bubbles fade out before they are smaller than a pixel.
float spindrift(vec2 p,float time,float footprint){
 float clump=lfNoise(p*7.+vec2(.45,-.55)*time);
 float fleck=lfNoise(p*22.+clump*1.7+vec2(-.6,1.1)*time);
 float fine=1.-smoothstep(.016,.072,footprint);
 return smoothstep(.4,.84,clump*.58+mix(.5,fleck,fine)*.64);
}
// The fluid renderer rotates flowing UVs; the slope of the top face distinguishes flow from a still tile.
vec3 currentNormal(vec3 n,vec3 p,vec2 tex,vec3 geom,float sky,int family,out float aeration){
 vec3 w=p+cameraPosition;float t=frameTimeCounter;
 float wall=1.-smoothstep(.18,.72,abs(geom.y));
 vec3 qx=dFdx(p),qy=dFdy(p);vec2 tx=dFdx(tex),ty=dFdy(tex);
 float det=tx.x*ty.y-ty.x*tx.y;
 vec3 V=unit((qy*tx.x-qx*ty.x)*sign(det));
 vec2 downstream=V.xz/max(.0001,length(V.xz));
 int level=liquidLevel(family);
 float force=level>=8?.95:float(level)/8.;
 float flow=max(smoothstep(.045,.24,length(geom.xz)),force*.82)*(1.-wall);
 // Treat the animated 16x16 fluid normal as micro-detail rather than tilting the
 // whole reflection by a second independent wave. Preserve the actual face in flowing water.
 float footprint=max(length(qx),length(qy));
 vec3 carrier=unit(mix(geom,vec3(0.,sign(geom.y),0.),(1.-wall)*(1.-flow)*.9));
 vec3 micro=n-carrier*dot(n,carrier);
 float textureGain=mix(.065,.11,flow)*(1.-.91*wall)*(1.-smoothstep(.025,.135,footprint));
 n=unit(carrier+micro*textureGain*WAVE_HEIGHT);
 float fallNoise=0.;vec3 surface=waterNormal(n,w,false);
 if(bubbles(family)){
  float up=family==26?1.:-1.;float clock=t+6.28*hash12(floor(w.xz));
  vec2 c=fract(w.xz)-.5;float mask=1.-smoothstep(.24,.49,length(c));
  vec2 r=c-.055*sin(vec2(2.1,1.6)*clock+vec2(.3,1.));
  float grain=lfNoise(r*6.+vec2(.7,-.6)*clock);
  float radius=length(r);float pulse=sin(31.*radius-up*5.5*clock+grain*2.55);
  vec2 spin=vec2(-r.y,r.x);
  vec2 whirl=(r*(pulse*.15+up*.14)+spin*(up>0.?.09:.35))*mask;
  surface=unit(surface+vec3(whirl.x,0.,whirl.y)*WAVE_HEIGHT);
  float froth=spindrift(w.xz+spin*.23+r*(.18*pulse),clock,footprint);
  fallNoise=mask*froth*mix(.33,.94,grain)*(up>0.?1.:.45);
 }
 if(flow>.01){
  // Bounded phase, no growing offset along seams as elapsed time increases.
  vec2 across=vec2(-downstream.y,downstream.x);
  float phase=dot(w.xz,downstream)*7.3-t*5.6+.51*sin(dot(w.xz,across)*4.1-t);
  vec2 slope=(downstream*cos(phase)+.32*across*sin(phase*1.63))*flow*WAVE_HEIGHT;
  surface=unit(surface+vec3(slope.x,0.,slope.y)*.046);
 }
 if(wall>.01){
  // Do not project the absolute position onto a changing per-pixel normal:
  // the streaks would swim and break up with distance from world origin.
  float u=abs(geom.x)>abs(geom.z)?w.z:w.x;
  vec3 tangent=unit(cross(vec3(0,1,0),geom));
  vec2 q=vec2(u*2.1,w.y*1.45+t*3.6);
  float bend=lfNoise(q*.62+vec2(.11*t,0.))-.5;
  float fold=lfNoise(q+vec2(bend*.78,bend))-.5;
  float spray=lfNoise(q*vec2(3.6,2.4)+vec2(fold,bend)*1.6);
  fallNoise=wall*(.018+.065*smoothstep(.47,.93,spray+.32*fold));
  surface=unit(mix(surface,geom+WAVE_HEIGHT*(tangent*(.13*fold+.035*(spray-.5))+vec3(0.,.105*bend+.05*fold,0.)),wall));
 }
 vec2 wake=wakeField(p)*(1.-wall);
 #ifdef WAKE
 if(wall<.5){
  vec2 normalShift=rippleNormal(p)*WAVE_HEIGHT;
  surface=unit(surface+vec3(normalShift.x,0.,normalShift.y));
   float crest=smoothstep(.034,.17,length(normalShift));
   float froth=lfNoise(w.xz*9.7+vec2(.52,-.31)*t);
   fallNoise+=crest*(.09+.28*smoothstep(.35,.8,froth));
 }
 #endif
 if(abs(wake.x)>.00001||wake.y>.01){
  float dx=wakeField(p+vec3(.04,0,0)).x-wake.x;
  float dz=wakeField(p+vec3(0,0,.04)).x-wake.x;
  surface=unit(surface-vec3(dx,0.,dz)*13.);
 }
 aeration=sat(wake.y+fallNoise*.87+flow*.045*lfNoise(w.xz*6.-downstream*t*3.));
  float visibility=(1.-smoothstep(58.,158.,length(p)))*(1.-.68*smoothstep(.056,.42,footprint))*mix(.37,1.,smoothstep(.54,.97,sky));
 return unit(mix(n,surface,visibility));
}
float caustic(vec3 w){
 // Cross two refractive folds. Vary phase rather than translating a fixed stripe texture.
 float t=frameTimeCounter;vec2 p=w.xz+w.y*vec2(.35,.23);
 vec2 warp=sin(p.yx*2.17+vec2(.73,-.62)*t)+.37*sin(p*4.32-t*.84);
 vec2 q=mat2(3.62,1.95,-1.81,3.06)*p+warp+vec2(.62,-.73)*t;
 q+=.53*sin(q.yx*1.28+vec2(-.85,.51)*t+warp);
 float a=sin(q.x)+sin(q.y)+.56*sin(q.x-q.y+t*.55);
 float b=sin(1.57*q.x+.81*q.y)+sin(q.y*1.72-t*.51);
 float band=exp2(-30.*a*a);float edge=exp2(-49.*b*b);
 return band*(.61+.75*edge)+.43*edge;
}
vec3 throughWater(vec3 src,float thickness,vec3 tintWater,float sky){
 float green=smoothstep(.45,1.6,tintWater.g/max(.001,tintWater.b));
 float path=max(thickness,0.)/WATER_CLARITY;
 vec3 T=exp(-waterExtinction(tintWater)*max(thickness,0.));
 vec3 lagoon=mix(vec3(.037,.139,.165),vec3(.083,.147,.088),green);
 float tropical=smoothstep(.18,.5,tintWater.g)*(1.-green);
 float peat=smoothstep(.08,.155,tintWater.r)*green;
 lagoon=mix(lagoon,vec3(.037,.209,.184),tropical);
 lagoon=mix(lagoon,vec3(.126,.144,.054),peat);
 vec3 abyss=mix(vec3(.006,.037,.069),vec3(.014,.048,.035),green);
 float sunlit=day()*(1.-.48*rainStrength);
 vec3 medium=mix(abyss,lagoon,exp(-.145*path)*(.61+.39*sunlit));
 vec3 waterLight=vec3(.018)+sky*(vec3(.048,.078,.145)+sunlit*vec3(.89,1.07,1.12)+dusk()*vec3(.51,.22,.11));
 // Scattering and absorption have separate lengths; retain neutral contact at the waterline.
 return src*T+medium*waterLight*(1.-exp(-path*.158));
}
#endif
