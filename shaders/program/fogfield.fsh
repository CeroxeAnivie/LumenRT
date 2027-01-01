#include "/lib/common.glsl"
#include "/lib/water.glsl"
#include "/lib/sky.glsl"
#include "/lib/flux.glsl"
#include "/lib/sun_sample.glsl"
in vec2 uv;
uniform sampler2D depthtex0;
/* RENDERTARGETS: 15 */
layout(location=0) out vec4 fogField;
float fogPhase(){
 // Scramble the stratum within blocks of pixels, then decorrelate frames when accumulation is on.
 float seed=hash12(gl_FragCoord.xy);
 return HISTORY>0.?fract(seed+float(frameCounter%64)*.618034):seed;
}
vec3 air(vec3 c,vec3 p,vec3 d,float dist,bool isSky){
 if(isEyeInWater!=0)return vec3(0.);
 float endFog=smoothstep(far*.65,max(1.,far*.965),length(p.xz));
 vec3 horizon;
 float sky=sat(float(eyeBrightnessSmooth.y)/240.);
 float distFog=dist;
#if LF_WORLD == -1
 float densityAir=.0125+.006*lfNoise((cameraPosition.xz+p.xz*.4)*.04+frameTimeCounter*.036);
 horizon=atmosphere(d);sky=1.;
#elif LF_WORLD == 1
 float densityAir=.0029;horizon=atmosphere(d);sky=1.;
#else
 // Analytic integral of an exponential height profile. Camera and distant
 // terrain need not share an elevation; retain a thin veil above the valley.
 float elevation=max(-18.,cameraPosition.y-63.);
 float dy=clamp(max(-18.,cameraPosition.y-63.+d.y*dist)-elevation,-260.,260.)*.021;
 float integral=abs(dy)<.01?1.-.5*dy:(1.-exp(-dy))/dy;
 float heightFalloff=.31+.69*exp(-elevation*.021)*integral;
 float twilight=dusk();
  float densityAir=(.00125+.0029*twilight+.0058*rainStrength)*heightFalloff;
  float evaporating=max(0.,wetness-rainStrength);
  float weatherFront=fbm((cameraPosition.xz+d.xz*min(95.,dist*.54)-frameTimeCounter*vec2(1.25,.53))*.009);
  float shower=rainStrength*smoothstep(.29,.74,weatherFront);
  densityAir+=sky*(shower*(.003+.006*thunderStrength)*heightFalloff+.004*evaporating*exp(-.078*abs(elevation)));
 // A shallow layer close to sea level; no blanket fog in caves or above
 // the clouds. The integrated profile is stable through horizontal views.
 float valley=sq(sat(1.-abs(cameraPosition.y-64.+.36*d.y*dist)/27.));
 float mist=valley*sky*(.0011+.006*twilight+.0038*rainStrength);
 if(mist>.0001){
  vec2 wind=vec2(.37,.16)*frameTimeCounter;
  vec2 center=cameraPosition.xz+d.xz*min(38.,dist*.43);
  densityAir+=mist*(.36+.84*lfNoise((center-wind)*.022));
 }
 vec3 hazeDir=unit(vec3(d.x,max(d.y,.066),d.z));
 horizon=atmosphere(hazeDir)*mix(.067,1.,sky);
 horizon*=mix(vec3(.70,.83,.98),vec3(1.),max(endFog,rainStrength));
#endif
 float fog=max(1.-exp(-distFog*densityAir),endFog);
 vec3 scatter=vec3(0.);
#if FOG_STEPS > 0
 float tmax=min(dist,76.);float dt=tmax/float(FOG_STEPS);
 float j=fogPhase();
 vec3 l=lightDir();float mu=sat(dot(l,d));
 vec3 beam=solarLight()*(.137+.71*pow(mu,5.)+1.17*pow(mu,28.));
 #if LF_WORLD == 0
  float nearCloud=cloudShadow(eyeOrigin()+d*(.16*tmax));
  float farCloud=nearCloud;
  #if FOG_STEPS >= 6
   if(tmax>20.)farCloud=cloudShadow(eyeOrigin()+d*(.84*tmax));
  #endif
 #endif
 for(int i=0;i<FOG_STEPS;i++){
  float u=(float(i)+j)/float(FOG_STEPS);
  float t=tmax*u*(.45+.55*u);vec3 q=eyeOrigin()+d*t;
  vec3 vis=vec3(0.);
  #if LF_WORLD != -1
   vec3 s=shadowCoord(q);s.z-=.00013;
    vis=inside(s.xy)?shadowSample(s):vec3(sky);
    #if LF_WORLD == 0
     vis*=mix(nearCloud,farCloud,smoothstep(.16,.84,u*(.45+.55*u)));
    #endif
  #endif
  vec3 local=gridWeight(q)>.0?fluxAt(q):vec3(0.);
  local/=1.+lum(local)*.68;
  // Integrate the exact transmittance of each nonuniform interval. The
  // jitter chooses a point inside it, not the amount of air in the ray.
  float u0=float(i)/float(FOG_STEPS),u1=float(i+1)/float(FOG_STEPS);
  float t0=tmax*u0*(.45+.55*u0),t1=tmax*u1*(.45+.55*u1);
  float optical=exp(-densityAir*t0)-exp(-densityAir*t1);
  scatter+=(vis*beam+local*(.48+.64*rainStrength))*optical;
 }
#endif
 if(isSky)return c+scatter*.33;
 return scatter;
}
void main(){
 float z=textureLod(depthtex0,uv,0.).r;vec3 p=worldAt(uv,z),d=unit(p-eyeOrigin());
 float dist=min(length(p-eyeOrigin()),max(32.,far));
 fogField=vec4(air(vec3(0.),p,d,dist,z>=.999999),dist);
}
