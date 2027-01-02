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
 vec3 s=sunDir();float mu=clamp(dot(s,d),-1.,1.);
 float h=sat(d.y),D=smoothstep(-.145,.24,s.y);
 float altitude=exp(-max(0.,cameraPosition.y-63.)*.0035);
 float mass=atmosphereMass(h)*altitude;
 float sun=max(0.,mu),moon=max(0.,-mu);
 // Optical depths are in linear RGB. Long sightlines lose blue first.
 vec3 optical=vec3(.052,.116,.255)*mass;
 vec3 path=1.-exp(-optical);
 float dayBeam=smoothstep(-.11,.14,s.y);
 vec3 trans=solarTransmittance(s.y);
 vec3 zenith=mix(vec3(.036,.155,.44),linearize(sat(skyColor)),.12);
 vec3 sky=mix(zenith,vec3(.65,.79,.98),1.-exp(-.21*max(0.,mass-1.)));
 vec3 rayleigh=path*vec3(.75,1.,1.26)*(.70+.38*mu*mu);
 vec3 c=mix(vec3(.0015,.0034,.011)+vec3(.009,.017,.031)*exp(-h*5.),mix(sky,rayleigh,.30),D);
 float phase=.048*inversesqrt(max(.003,1.014-mu));
 // Limit the high-sun forward scatter itself, never darken the sky behind it.
 float scatter=phase+1.15*pow(sun,85.)+.62*pow(sun,540.);
 scatter/=1.+.85*smoothstep(.10,.52,s.y)*scatter;
 c+=dayBeam*trans*scatter*(.27+.73*sat(mass*.34));
 // A cold wedge on the antisolar horizon lies below a narrow rose belt.
 float twilight=smoothstep(-.20,-.035,s.y)*(1.-smoothstep(.045,.39,s.y));
 float facing=.5+.5*mu;
 float shadowH=clamp(-s.y*.86,.008,.18);
 float shadow=1.-smoothstep(shadowH-.045,shadowH+.052,h);
 c*=1.-twilight*(1.-facing)*shadow*vec3(.64,.47,.27);
 c+=twilight*vec3(.26,.076,.095)*exp2(-sq((h-shadowH-.065)*8.))*(1.-facing);
 c+=twilight*sq(facing)*(vec3(.62,.18,.037)*exp(-h*6.)+vec3(1.26,.51,.063)*pow(sun,31.));
 float opening=pow(sun,42.);
 vec3 vault=mix(vec3(.31,.47,.75),vec3(.82,.49,.27),twilight*exp(-h*6.));
 c*=mix(vec3(1.),vault,STYLE_MIX*sat(D+.55*twilight)*(1.-.88*opening));
 c+=dayBeam*vec3(3.6,2.17,.66)*pow(sun,152.)*(1.-.65*rainStrength)*(1.-.94*smoothstep(.12,.55,s.y));
 c+=vec3(.36,.56,.96)*(1.-D)*moonFraction()*(.075*pow(moon,22.)+.26*pow(moon,420.));
 vec3 storm=mix(vec3(.12,.17,.25),vec3(.45,.52,.60),exp(-h*2.8));
 c=mix(c,storm*(.034+.83*D)*(1.-.53*thunderStrength)+twilight*vec3(.11,.051,.038)*facing,rainStrength*.94);
 return c;
#endif
}
// Wrap across tick zero so the cloud profile stays continuous at sunrise.
float morningCloud(){
 float t=float(worldTime);if(t>12000.)t-=24000.;
 return smoothstep(-1450.,-300.,t)*(1.-smoothstep(1650.,4300.,t))*(1.-rainStrength);
}
// The same advected footprint drives cloud shadows and reflected sky.
float cloudBody(vec2 p){
 vec2 q=mat2(.0051,.0023,-.0023,.0051)*p;
 float drift=lfNoise(q*.74+19.);
 q+=vec2(drift,-drift)*.39;
 return fbm(q)+.083*(drift-.5)-.028+.215*rainStrength;
}
float cloudDepth();
float density(vec3 w);
float integrateCloudShadow(vec3 p){
#if LF_WORLD == 0 && CLOUD_STEPS > 0
 vec3 l=lightDir();vec3 w=cameraPosition+p;
  float base=max(173.,w.y),span=173.+cloudDepth()-base;
  if(span<=0.||l.y<=0.)return 1.;
  float tau=0.;
  const int samples=CLOUD_STEPS>=14?5:3;
  for(int i=0;i<samples;i++){
   float height=base+span*(float(i)+.5)/float(samples);
   tau+=density(w+l*((height-w.y)/max(.025,l.y)));
  }
  tau*=.056*span/(float(samples)*max(.19,l.y));
  return mix(1.,.29+.71*exp(-tau),smoothstep(.01,.13,l.y));
#else
 return 1.;
#endif
}
ivec3 cloudSlot(ivec2 q){return ivec3(580+q.x,q.y&15,q.y>>4);}
#ifndef LF_BUILD_SHADOW_FIELD
#ifndef LF_LIGHTS_UNIFORM
#define LF_LIGHTS_UNIFORM
uniform usampler3D lfLights;
#endif
float cloudShadow(vec3 p){
 #if LF_WORLD == 0 && CLOUD_STEPS > 0
  vec3 l=lightDir();if(l.y<=.01)return 1.;
  // Below cloud base all points along a sunlight ray share one integral.
  vec2 xy=(p.xz-p.y*l.xz/max(.025,l.y))*.5+96.;
  if(cameraPosition.y+max(0.,p.y)>173.||any(greaterThanEqual(abs(xy-95.5),vec2(95.5))))return integrateCloudShadow(p);
  ivec2 q=ivec2(xy);vec2 f=fract(xy);
  float a=uintBitsToFloat(texelFetch(lfLights,cloudSlot(q),0).r);
  float b=uintBitsToFloat(texelFetch(lfLights,cloudSlot(q+ivec2(1,0)),0).r);
  float c=uintBitsToFloat(texelFetch(lfLights,cloudSlot(q+ivec2(0,1)),0).r);
  float e=uintBitsToFloat(texelFetch(lfLights,cloudSlot(q+1),0).r);
  return mix(mix(a,b,f.x),mix(c,e,f.x),f.y);
 #else
  return 1.;
 #endif
}
#endif
float cloudDepth(){return 52.+14.*rainStrength+34.*thunderStrength;}
float airCell(vec3 p){
 float z=floor(p.z),f=fract(p.z);f=f*f*(3.-2.*f);
 vec2 q=p.xy+z*vec2(17.,59.);
 return mix(lfNoise(q),lfNoise(q+vec2(17.,59.)),f);
}
float density(vec3 w){
 float y=(w.y-173.)/cloudDepth();
 if(y<=0.||y>=1.)return 0.;
 vec2 uv=w.xz-frameTimeCounter*vec2(1.25,.53);
 float body=cloudBody(uv);
 if(body+.17*thunderStrength<.375)return 0.;
 float tower=0.;
 if(thunderStrength>0.){
  tower=smoothstep(.53,.79,fbm(uv*.0021+17.))*thunderStrength;
  body+=tower*.17*smoothstep(.24,.78,y);
 }
 if(body<.375)return 0.;
 // Shear the crowns and erode thin portions faster than the core.
 vec3 q=vec3(uv*.042+vec2(.54,-.23)*y,2.1*y);
 float puff=airCell(q+body*.87);
 vec3 turn=vec3(q.x*.80-q.y*.60,q.z,q.x*.60+q.y*.80);
 float detail=airCell(turn*2.38+puff*.96);
 float curl=lfNoise(q.xy*6.7+vec2(detail,-puff)*2.45+q.z*1.9);
 float billow=.55*puff+.30*detail+.15*curl;
 float base=.035+.055*puff+.032*detail;
 float crown=smoothstep(.415,.73,body+.32*(billow-.5));
 float top=(.21+.78*crown)*mix(1.,.60+.40*tower,thunderStrength);
 float mass=body-.526+.022*rainStrength+(billow-.5)*.49-.078*sq(y-.32);
 float cap=min(y-base,(top-y)*.70);
 return smoothstep(-.021,.104,min(mass,cap))*smoothstep(.375,.435,body);
}
// Keep the coarse ray grid aligned with the horizon during view bob.
vec2 cloudGridShift(vec2 dims){
 vec3 up=gbufferModelView[1].xyz;
 float horizon=up.z*gbufferProjection[1].y*.5*sceneScale/max(.15,up.y);
 return vec2(0.,fract(horizon*dims.y+.5)-.5)/dims;
}
vec4 cumulus(vec3 d,vec2 uv){
 #if LF_WORLD == 0 && CLOUD_STEPS > 0
 {
  // Finite ray segments keep an observer inside a cloud from seeing a gap at the horizon.
  float slope=abs(d.y)<.0001?.0001:d.y;
  float a=(173.-cameraPosition.y)/slope,b=(173.+cloudDepth()-cameraPosition.y)/slope;
  float start=max(0.,min(a,b)),stop=min(min(1850.,max(a,b)),start+240.);
  if(stop>start){
   float dt=(stop-start)/float(CLOUD_STEPS);float T=1.;vec3 scatter=vec3(0.);
   // A continuous angular phase follows a ray across the half-res grid.
   float jitter=.5+.14*sin(dot(d,vec3(73.,113.,-89.)));
   vec3 l=lightDir();float mu=sat(dot(l,d));float forward=pow(mu,10.);
   vec3 direct=solarLight();vec3 ambient=skyLight();float twilight=dusk()*(1.-rainStrength);
    float rim=pow(mu,44.);
    float dawn=morningCloud();vec3 sun=sunDir();
    float grazing=max(dawn,dusk()*.83*(1.-rainStrength))*(1.-smoothstep(.08,.56,abs(sun.y)));
    float facing=sat(dot(sun,d));
    vec3 sunrise=mix(vec3(1.,.32,.12),vec3(1.,.79,.55),smoothstep(-.04,.29,sun.y));
   for(int i=0;i<CLOUD_STEPS;i++){
    float phase=jitter+.26*(fract(.5+.618034*float(i))-.5);
    vec3 w=cameraPosition+d*(start+(float(i)+phase)*dt);
    float rho=density(w);if(rho<.003)continue;
    float tr=exp(-rho*dt*.096);
    float optical=2.38*density(w+l*7.5)+rho*.52;
    #if CLOUD_STEPS >= 14
     if(optical<2.65&&l.y<.82)optical+=.86*density(w+l*27.);
    #endif
    float visibility=exp(-optical);
    float altitude=sat((w.y-173.)/cloudDepth());
    // Low-order multiple scattering: a wider, less directional lobe
    // recycles light in the thick core. Use the same optical-depth sample.
    float recycled=(1.-visibility)*(.097*exp(-.44*optical)+.046*exp(-.17*optical))*(1.+.34*forward);
    vec3 sc=ambient*mix(vec3(.20,.27,.42),vec3(1.08,1.13,1.23),altitude)*(.67+.33*visibility);
    sc+=direct*((.19+.32*forward+rim*.84*(1.-rho))*visibility+recycled)*mix(.55,1.,day());
    sc+=twilight*(1.-grazing)*mix(vec3(.15,.041,.055),vec3(.98,.295,.065),forward)*(.18+.82*visibility);
    if(grazing>0.){
     // Sunlit crowns break through first. Keep the shadowed base cool;
     // only the optically thin edge gets strong forward scattering.
     float lit=smoothstep(-.095,.04,sun.y+.046*altitude);
     float edgeLight=visibility*(1.-rho);
     float wrap=.12+.88*sq(facing);
     sc*=mix(vec3(1.),vec3(.75,.86,1.04),grazing*(1.-altitude)*(1.-visibility));
     sc+=sunrise*grazing*lit*wrap*(.09+.65*visibility+.68*edgeLight*pow(facing,16.));
    }
    if(lightningBoltPosition.w!=0.){
     float flash=lightningBoltPosition.w*exp(-.014*length(w.xz-cameraPosition.xz-lightningBoltPosition.xz));
     sc+=vec3(1.62,1.86,2.45)*flash*(.35+.65*rho);
    }
    sc+=ambient*(.095+.052*forward)*(1.-visibility)*exp(-.35*optical);
    sc*=.76+.49*visibility;
    sc+=sunrise*day()*pow(facing,24.)*visibility*(1.-rho)*2.25;
    scatter+=T*sc*(1.-tr);T*=tr;if(T<.014)break;
   }
   float fade=smoothstep(365.,1060.,start);
   if(start>95.)scatter=mix(scatter,atmosphere(d)*(1.-T),(.26+.47*rainStrength)*smoothstep(95.,760.,start));
   return vec4(scatter*(1.-fade),mix(T,1.,fade));
  }
 }
 #endif
 return vec4(0.,0.,0.,1.);
}
vec4 cloudLayer(vec3 d,vec2 uv){
 vec4 low=cumulus(d,uv);
#if LF_WORLD == 0 && CLOUD_STEPS > 0
 // High, wind-stretched ice filaments, composed behind the lower layer.
 if(d.y>.035&&low.a>.02&&cameraPosition.y<510.&&rainStrength<.97){
  vec2 q=(cameraPosition.xz+d.xz*((510.-cameraPosition.y)/d.y)-vec2(3.1,.87)*frameTimeCounter)*.00135;
  q=mat2(.82,.57,-.57,.82)*q;
  float warp=lfNoise(q*.78);
   float ice=fbm(vec2(q.x*2.7,q.y*5.4+warp*3.7+lfNoise(q*3.2)*1.32));
   float veil=.135*smoothstep(.48,.76,ice)*smoothstep(.29,.71,warp)*smoothstep(.035,.22,d.y)*(1.-rainStrength);
  vec3 sun=sunDir();float facing=sat(dot(sun,d));
  vec3 tint=skyLight()*.88+solarLight()*(.12+.13*sq(facing));
  tint+=vec3(.94,.39,.21)*dusk()*smoothstep(-.16,-.035,sun.y)*(.28+.72*facing);
  low.rgb+=low.a*veil*tint;low.a*=1.-veil;
 }
#endif
 return low;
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
   // Only the emitter is square; its angular width is independent of the halo.
   c+=disc*(1.-smoothstep(.0365,.0395,square))*clearSky;
 }
 else {
  vec2 m=(floor(disk/.004)+.5)*.125;float phase=float(moonPhase)*.785398;
  float lit=smoothstep(-.05,.05,cos(phase)*sqrt(max(.04,1.-dot(m,m)))+m.x*sin(phase));
  float mare=.77+.23*step(.37,hash12(floor(m*4.)));
  c+=vec3(.86,1.16,1.54)*(.035+.965*lit)*mare*(1.-smoothstep(.031,.033,square))*clearSky;
 }
 if(D<.96){
  vec2 stars=d.xz/(1.+abs(d.y));
   // World-locked stars with a pixel-sized reconstruction footprint. The
   // stereographic map scales solid angles by 1/(1+y) in either axis.
   vec2 grid=stars*104.;vec2 cell=floor(grid);
   float seed=hash12(cell);
   vec2 offset=vec2(hash12(cell+91.),hash12(cell-43.))*.32+.34;
   vec2 delta=fract(grid)-offset;
   float star=0.;
   if(seed>.917){
    float px=208.*abs((gbufferModelView*vec4(d,0.)).z)/(viewHeight*sceneScale*abs(gbufferProjection[1].y)*(1.+abs(d.y)));
    float width2=.00052+.56*px*px;
    star=exp2(-dot(delta,delta)/width2)*(.055+.37*hash12(cell+17.));
   }
   float band=exp(-abs(dot(d,unit(vec3(.54,.26,-.79))))*13.);
   vec3 starlight=vec3(.009,.012,.019)*band*sq(fbm(stars*17.))+star*mix(vec3(.66,.79,1.),vec3(1.,.86,.68),hash12(cell+9.));
   c+=starlight*clearSky*smoothstep(.02,.32,d.y)*(1.-smoothstep(-.26,-.06,s.y))*(1.-.38*moonFraction());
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
   c+=glow*veil*(.12+.35*folds)*night*activity*lat*clearSky*smoothstep(.05,.82,-bearing.y);
  }
 #endif
 }
 c=cloud.rgb+c*cloud.a;
 c+=vec3(.7,.81,1.)*lightningBoltPosition.w*rainStrength*.55;
#endif
 return c;
}
#endif
