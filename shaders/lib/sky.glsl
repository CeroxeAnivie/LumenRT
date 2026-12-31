#ifndef LF_SKY
#define LF_SKY
vec3 spaceField(vec3 dir,float t){
 vec2 uv=dir.xz/(.45+abs(dir.y));
 float band=exp(-abs(dir.x+dir.y*.47+dir.z*.18)*7.);
 vec3 nebula=mix(vec3(.11,.052,.25),vec3(.38,.27,.64),fbm(uv*4.+t*.004));
 vec2 tiles=uv*380.;vec2 a=floor(tiles);
 float stars=step(.994,hash12(a))*pow(max(0.,1.-length(fract(tiles)-.5)*2.),4.);
 return nebula*band*sq(fbm(uv*8.+.001*t))*.72+stars*vec3(.6,.72,1.2);
}
vec3 atmosphere(vec3 d){
#if LF_WORLD == -1
 float murk=fbm(d.xz*3.+frameTimeCounter*.006);
 return max(linearize(fogColor)*(.64+murk*.6),vec3(.023,.006,.009))+vec3(.13,.025,.004)*pow(sat(-d.y),2.);
#elif LF_WORLD == 1
 float t=frameTimeCounter;
 float wave=fbm(d.xz*4.6+d.y*3.+vec2(t*.007,0.));
 vec3 field=mix(vec3(.008,.006,.025),vec3(.068,.033,.132),wave*wave)+spaceField(d,t)+vec3(.052,.027,.105)*exp(-abs(d.y)*6.);
 return field+vec3(.21,.16,.37)*endFlashIntensity*(.12+wave*wave);
#else
 vec3 s=sunDir();float sun=sat(dot(s,d));float moon=sat(dot(-s,d));
 float h=sat(d.y),D=day(),tw=dusk();
 // Keep a biome's own blue. The warm belt faces the setting sun, the
 // opposite horizon gets a narrow rose band above a cooler earth shadow.
 vec3 vanillaSky=linearize(sat(skyColor));
 vec3 top=mix(vec3(.0024,.0058,.021),mix(vec3(.034,.162,.57),vanillaSky,.21),D);
 vec3 edge=mix(vec3(.017,.034,.078),vec3(.43,.65,.95),D);
 float facing=sat(.5+.5*dot(s,d));
 float belt=exp2(-sq((h-.085)*6.4));
 vec3 c=mix(edge,top,pow(h,.46));
 c=mix(c,c*vec3(.61,.67,.87),tw*(1.-facing)*exp2(-h*18.));
 c+=tw*vec3(.47,.115,.138)*belt*(.26+.74*sq(1.-facing));
 c+=vec3(1.19,.30,.044)*tw*sq(facing)*exp2(-h*6.6);
 c+=vec3(.91,.36,.093)*tw*pow(sun,12.)*.92;
 c+=mix(vec3(1.,.35,.12),vec3(1.,.86,.65),smoothstep(.02,.55,s.y))*D*(.34*pow(sun,20.)+1.6*pow(sun,270.));
 c+=vec3(.37,.58,1.)*(1.-D)*(.14*pow(moon,32.)+.29*pow(moon,430.));
 float overcast=rainStrength*.91;
 vec3 storm=mix(vec3(.16,.23,.36),vec3(.43,.56,.66),sq(1.-h));
 c=mix(c,storm*(.032+.79*D)*(1.-.47*thunderStrength)+tw*vec3(.116,.052,.035)*facing,overcast);
 return c;
#endif
}
// One shared, softly terraced footprint for sky, reflected sky and sunlight.
// Lattice steps are smoothed so that the boundary survives slow camera motion.
float cloudBody(vec2 p){
 vec2 cells=p/10.;vec2 f=fract(cells);
 vec2 snapped=floor(cells)+smoothstep(vec2(.22),vec2(.78),f);
 vec2 shape=mix(p,10.*snapped,.57);
 return fbm(shape*.0043)+rainStrength*.18;
}
float cloudShadow(vec3 p){
#if LF_WORLD == 0 && CLOUD_STEPS > 0
 vec3 l=lightDir();vec3 w=cameraPosition+p;
 vec2 q=w.xz+l.xz*max(0.,184.-w.y)/max(.13,l.y)-frameTimeCounter*vec2(1.25,.53);
 return 1.-.48*smoothstep(.44,.72,cloudBody(q))*(1.-smoothstep(168.,218.,w.y));
#else
 return 1.;
#endif
}
float density(vec3 w){
 float y=(w.y-173.)/38.;
 vec2 uv=w.xz-frameTimeCounter*vec2(1.25,.53);
 float body=cloudBody(uv);
 if(body<.375||y<=.0||y>=1.)return 0.;
 float billow=lfNoise(uv*.033+w.y*.037);
 // Flat lifted bases and uneven, stepped crowns. The thinner skirts
 // disappear before the core, rather than fading a uniform slab.
 float top=.48+.51*smoothstep(.4,.76,body+.13*(billow-.5));
 float form=smoothstep(.012,.145,y)*(1.-smoothstep(top-.29,top,y));
 return sat((body-.49+(billow-.5)*.20)*5.2)*form;
}
vec4 cloudLayer(vec3 d,vec2 uv){
 #if LF_WORLD == 0 && CLOUD_STEPS > 0
 {
  // Finite ray segments keep an observer inside a cloud from seeing a gap at the horizon.
  float slope=abs(d.y)<.0001?.0001:d.y;
  float a=(173.-cameraPosition.y)/slope,b=(211.-cameraPosition.y)/slope;
  float start=max(0.,min(a,b)),stop=min(min(1850.,max(a,b)),start+240.);
  if(stop>start){
   float dt=(stop-start)/float(CLOUD_STEPS);float T=1.;vec3 scatter=vec3(0.);
   float jitter=.5+(hash12(floor(uv*vec2(viewWidth,viewHeight)*.5))-.5)*.38;
   vec3 l=lightDir();float mu=sat(dot(l,d));float forward=pow(mu,10.);
   vec3 direct=solarLight();vec3 ambient=skyLight();float twilight=dusk()*(1.-rainStrength);
   float rim=pow(mu,44.);
   for(int i=0;i<CLOUD_STEPS;i++){
    vec3 w=cameraPosition+d*(start+(float(i)+jitter)*dt);
    float rho=density(w);if(rho<.003)continue;
    float tr=exp(-rho*dt*.096);
    float optical=2.65*density(w+l*12.)+rho*.54;
    #if CLOUD_STEPS >= 14
     if(optical<2.65&&l.y<.82)optical+=.86*density(w+l*27.);
    #endif
    float visibility=exp(-optical);
    float altitude=sat((w.y-173.)/38.);
    // Low-order multiple scattering: a wider, less directional lobe
    // recycles light in the thick core. Use the same optical-depth sample.
    float recycled=(1.-visibility)*sqrt(visibility)*(.104+.04*forward);
    vec3 sc=ambient*mix(vec3(.30,.34,.45),vec3(1.18,1.09,1.02),altitude);
    sc+=direct*((.17+.45*forward+rim*1.06*(1.-rho))*visibility+recycled);
    sc+=twilight*mix(vec3(.15,.041,.055),vec3(.98,.295,.065),forward)*(.18+.82*visibility);
    scatter+=T*sc*(1.-tr);T*=tr;if(T<.014)break;
   }
   float fade=smoothstep(365.,1060.,start);
   return vec4(scatter*(1.-fade),mix(T,1.,fade));
  }
 }
 #endif
 return vec4(0.,0.,0.,1.);
}
vec3 fullSky(vec3 d,vec4 cloud){
 vec3 c=atmosphere(d);
#if LF_WORLD == 0
 vec3 s=sunDir();float t=frameTimeCounter;float D=day();
 float clearSky=(1.-rainStrength)*smoothstep(-.025,.055,d.y);
 vec3 axis=unit(cross(s,vec3(0.,0.,1.)));vec2 disk=vec2(dot(d,axis),dot(d,cross(s,axis)));
 float square=max(abs(disk.x),abs(disk.y));
 // Direct light is attenuated close to the horizon, not the apparent disc.
 if(dot(s,d)>0.){
  vec3 disc=mix(vec3(3.75,.96,.18),vec3(14.8,11.4,7.1),smoothstep(.0,.27,s.y));
  c+=disc*(1.-smoothstep(.037,.039,square))*clearSky;
 }
 else {
  vec2 m=(floor(disk/.004)+.5)*.125;float phase=float(moonPhase)*.785398;
  float lit=smoothstep(-.05,.05,cos(phase)*sqrt(max(.04,1.-dot(m,m)))+m.x*sin(phase));
  float mare=.77+.23*step(.37,hash12(floor(m*4.)));
  c+=vec3(.86,1.16,1.54)*(.035+.965*lit)*mare*(1.-smoothstep(.031,.033,square))*clearSky;
 }
 if(D<.96){
  c+=spaceField(d,t)*(.82-.8*D)*clearSky;
 #ifdef AURORA
  // Do not put a luminous curtain through twilight. Sampling noise in
  // d.x / elevation used to stretch the noise lattice into parallel lines
  // when looking east or west. Parameterize the arc by horizontal bearing.
  float night=1.-smoothstep(-.51,-.24,s.y);
  float lat=smoothstep(.09,.26,d.y)*(1.-smoothstep(.48,.86,d.y));
  if(night*lat*clearSky>.0001){
   vec2 bearing=d.xz*inversesqrt(max(.001,dot(d.xz,d.xz)));
   float activity=smoothstep(.44,.75,lfNoise(vec2(.0012*cameraPosition.x,.014*t)));
   float bend=lfNoise(bearing*3.6+vec2(.024,-.019)*t);
   float base=.24+.16*bend+.064*sin(4.6*bearing.x+.053*t);
   float altitude=d.y-base;
   float veil=smoothstep(-.095,.017,altitude)*exp2(-sq(max(0.,altitude)*5.7));
   float folds=lfNoise(bearing*8.2+vec2(1.3,-.74)*bend+vec2(.047*t,-1.6*altitude));
   vec3 glow=mix(vec3(.026,.22,.145),vec3(.105,.062,.25),smoothstep(.02,.24,altitude));
   c+=glow*veil*(.3+.7*folds)*night*activity*lat*clearSky*smoothstep(.05,.82,-bearing.y);
  }
 #endif
 }
 c=cloud.rgb+c*cloud.a;
 c+=vec3(.7,.81,1.)*lightningBoltPosition.w*rainStrength*.55;
#endif
 return c;
}
#endif
