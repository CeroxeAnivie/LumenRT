#include "/lib/common.glsl"
#include "/lib/water.glsl"
#include "/lib/sky.glsl"
#include "/lib/rays.glsl"
#include "/lib/spark.glsl"
#if PARTICLE_LIGHTS > 0
uniform sampler3D lfSparkLight,lfOldSparkLight;
uniform sampler2D colortex1;
#endif
in vec2 uv;
uniform sampler2D colortex15;
uniform sampler2D depthtex0,colortex0,colortex3,colortex6;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 scene;
float fogPhase(){
 // Silhouette fallback must not introduce a new random phase every frame.
 return .5+.76*(interleaved(gl_FragCoord.xy)-.5);
}
vec3 air(vec3 c,vec3 p,vec3 d,float dist,bool isSky){
 if(isEyeInWater==1){
  float lightLevel=sat(float(eyeBrightnessSmooth.y)/240.);
  vec3 hue=mix(vec3(.012,.17,.32),linearize(fogColor),.54);
  vec3 water=throughWater(c,min(80.,dist),hue,lightLevel);
 #if FOG_STEPS > 0 && LF_WORLD == 0
  float dt=min(33.,dist)/float(FOG_STEPS);
  float offset=fogPhase();
  vec3 sun=solarLight()*vec3(.044,.087,.106)*(.09+.91*pow(sat(dot(d,lightDir())),5.));
  vec3 scatter=vec3(0.);
  for(int k=0;k<FOG_STEPS;k++){
   float t=(float(k)+offset)*dt;vec3 q=eyeOrigin()+d*t;
   vec3 s=shadowCoord(q);s.z-=.00018;
   vec3 source=shadowSample(s)*sun*lightLevel+fluxAt(q)*.22;
   scatter+=source*dt*.052*exp(-t*.145/WATER_CLARITY);
  }
  water+=scatter;
 #endif
  return water;
 }
 if(isEyeInWater==2)return mix(c,vec3(1.2,.155,.013),1.-exp(-dist*1.83));
 if(isEyeInWater==3)return mix(c,vec3(.48,.59,.73),1.-exp(-dist*1.24));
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
  float weatherFront=rainStrength>0.?fbm((cameraPosition.xz+d.xz*min(95.,dist*.54)-frameTimeCounter*vec2(1.25,.53))*.009):0.;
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
  // Retain the far valley layer, not a uniform veil across lit receivers.
  float clearAir=(1.-rainStrength)*STYLE_MIX;
  distFog*=mix(1.,.115+.57*smoothstep(9.,125.,dist),clearAir);
 horizon*=mix(vec3(.70,.83,.98),vec3(1.),max(endFog,rainStrength));
#endif
 float fog=max(1.-exp(-distFog*densityAir),endFog);
 vec3 scatter=vec3(0.);
#if FOG_STEPS > 0
 ivec2 size=textureSize(colortex15,0);vec2 tc=uv*vec2(size)-.5;float norm=0.;
 for(int i=0;i<4;i++){
  ivec2 off=ivec2(i&1,i>>1),at=clamp(ivec2(floor(tc))+off,ivec2(0),size-1);
  vec4 tap=texelFetch(colortex15,at,0);vec2 w=1.-abs(fract(tc)-vec2(off));
  float k=w.x*w.y*exp2(-abs(dist-tap.a)/(.32+.085*dist));
  scatter+=tap.rgb*k;norm+=k;
 }
 #if FOG_STEPS <= 6
 // Keep the depth rejection, but use the nearest field sample rather than
 // launching a full integration on each silhouette lane in fast profiles.
 if(norm>.01)scatter/=norm;
 else scatter=textureLod(colortex15,uv,0.).rgb*min(1.,dist*.12);
 #else
 if(norm>.01)scatter/=norm;
 else{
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
 }
 #endif
#endif
 #if LF_WORLD == 0
  scatter*=mix(1.,.39+.38*smoothstep(15.,120.,dist),clearAir);
 #endif
 if(isSky)return c+scatter*.33;
  return mix(c,horizon,fog)+scatter;
}
void main(){
 float z=textureLod(depthtex0,uv,0.).r;vec3 p=worldAt(uv,z);
 vec3 d=unit(p-eyeOrigin());float dist=min(length(p-eyeOrigin()),max(32.,far));
 bool sky=z>=.999999;
 vec3 c=textureLod(colortex0,uv,0.).rgb;
 vec3 particleLight=vec3(0.);
#if PARTICLE_LIGHTS > 0
 if(!sky&&dist<32.&&PARTICLE_GLOW>0.){
  vec3 normal=textureLod(colortex1,uv,0.).xyz*2.-1.;
  float front=textureLod(colortex6,uv,0.).r;
  vec3 q=sparkCoord(p+mix(normal,-d,front)*.46);
  vec3 border=min(q,vec3(SPARK_SIZE)-q);
  float fade=smoothstep(.25,2.,min(border.x,min(border.y,border.z)));
  if(fade>.0){
    vec3 at=q/vec3(SPARK_SIZE);
    bool even=(frameCounter&1)==0;
    particleLight=(even?textureLod(lfSparkLight,at,0.):textureLod(lfOldSparkLight,at,0.)).rgb*fade*PARTICLE_GLOW;
   if(lum(particleLight)>.0004){
     ivec3 cell=ivec3(floor(q));int tag=int(even?texelFetch(lfSparkLight,cell,0).a:texelFetch(lfOldSparkLight,cell,0).a)-1;
    if(tag>=0){
     ivec3 src=cell+ivec3(tag%5,(tag/5)%5,tag/25)-2+HALF_GRID-SPARK_SIZE/2;
     vec3 delta=cellCenter(src)-p;
     vec3 N=unit(mix(normal,-d,front));
      // A diffused field has no single point direction. Only its direct
      // component should rotate when a different spark becomes dominant.
      vec3 visibility=segmentVisibility(p+N*.052,cellCenter(src),src);
      particleLight*=visibility*(.45+.55*sat(dot(N,unit(delta))));
    }else particleLight*=.15;
     c+=particleLight*(.078+.41*sqrt(clamp(c,vec3(0.),vec3(1.))));
   }
  }
 }
#endif
 if(DEBUG_VIEW==7)c=particleLight;
 if(DEBUG_VIEW==0){
  if(textureLod(colortex3,uv,0.).a>.97&&!sky&&textureLod(colortex6,uv,0.).r<.1)dist=.57;
  c=air(c,p,d,dist,sky);
  c*=1.-smoothstep(1.,5.5,dist)*blindness;
  c*=1.-darknessFactor*(.34+.64*smoothstep(2.,15.,dist));
 }
 scene=vec4(max(vec3(0.),c),1.);
}
