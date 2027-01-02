#define LF_OUTER_RANGE
#include "/lib/common.glsl"
#include "/lib/water.glsl"
#define LF_TRANSPARENT_QUERY
#include "/lib/reflection.glsl"
#include "/lib/optics.glsl"
#ifdef LAB_PBR
#include "/lib/labpbr.glsl"
#endif
uniform sampler2D gtexture;
in vec2 texUV;
in vec2 lm;
in vec4 tint;
in vec3 worldNormal;
in vec3 worldPos;
flat in int family;
flat in float emission;
/* RENDERTARGETS: 0,6 */
layout(location=0) out vec4 result;
layout(location=1) out vec4 reactive;
// Probe only the two closest boundaries, and only on nearby water. The cell
// above a neighbouring sheet must contain falling water, not a wall or bank.
float splashAt(vec3 p,float footprint){
 vec3 q=gridPoint(p);ivec3 cell=ivec3(floor(q))+ivec3(0,1,0);
 vec2 c=fract(q.xz)-.5;
 float impact=0.;
 for(int i=0;i<2;i++){
  float dist=.5-abs(c[i]);
  if(dist>=.44)continue;
  ivec3 nearCell=cell;nearCell[2*i]+=c[i]>0.?1:-1;
  if(!inGrid(nearCell))continue;
  int id=voxelId(texelFetch(lfGrid,nearCell,0).r);
  if(isWater(id)&&liquidLevel(id)>=8)impact=max(impact,1.-smoothstep(.0,.44,dist));
 }
 if(impact<=.0001)return 0.;
 return impact*(.11+.81*spindrift(p.xz+cameraPosition.xz,frameTimeCounter,footprint));
}
void main(){
 vec4 tex=texture(gtexture,texUV);
 vec2 screen=gl_FragCoord.xy*pixel();vec3 w=worldPos+cameraPosition;
 vec3 V=unit(eyeOrigin()-worldPos);vec3 n=unit(worldNormal);
 vec3 worldDx=dFdx(worldPos),worldDy=dFdy(worldPos);
 vec3 area=cross(worldDx,worldDy);
 vec3 geom=unit(area);
 float surfacePixel=sqrt(max(dot(worldDx,worldDx),dot(worldDy,worldDy)));
 if(dot(n,n)<.5)n=geom;
 if(dot(V,n)<0.)n=-n;
 if(DEBUG_VIEW==14){result=vec4(mediumKey(family),1.);reactive=vec4(1.,0.,0.,1.);return;}
 bool basin=potWater(family);bool water=isWater(family)||basin;float aeration=0.;
 float rough=water?.08:.16,code=water?.0204:.044,pore=0.,sss=0.,glow=emission,occlusion=1.;
 bool mapped=false;
 #ifdef LAB_PBR
 vec2 dx=dFdx(texUV),dy=dFdy(texUV);
 mat3 frame=cotangentFrame(n,worldDx,worldDy,dx,dy);
 vec4 nr=textureGrad(normals,texUV,dx,dy),sp=textureGrad(specular,texUV,dx,dy);
 mapped=any(greaterThanEqual(sp,vec4(.5/255.)));
 decodeSpec(sp,rough,code,pore,sss,glow);
 n=decodeNormal(frame,nr.rg);occlusion=nr.b;
 #endif
 if(water){
  if(basin){float edge;n=unit(mix(basinSurface(geom,w,edge),n,.08));}
  else n=currentNormal(n,worldPos,texUV,geom,lm.y,family,aeration);
  // Minimum roughness represents the part of the wave spectrum below a pixel.
  rough=clamp(rough+.022+.055*rainStrength+.045*smoothstep(.038,.33,surfacePixel),.046,.34);
 }
 if(!water&&tex.a<.01)discard;
 vec3 base=linearize(tint.rgb*tex.rgb);
 if(!water&&!clearSolid(family)&&!mapped){
  result=vec4(base*(.08+skyLight()*lm.y*occlusion+fluxAt(worldPos)+glow*3.),tex.a);
  reactive=vec4(1.,0.,0.,result.a);return;
 }
 float j=.5;
 float z=textureLod(depthtex1,screen,0.).r;
 // The opaque depth snapshot is final by the time translucency starts.
 // A discarded sprite can force late Z; reject buried water before tracing.
 if(gl_FragCoord.z>z+.000002)discard;
 float viewDistance=length(worldPos-eyeOrigin());
 float behind=max(0.,length(viewAt(screen,z))-viewDistance);
 bool submerged=water&&isEyeInWater==1;
 float eta=water?(submerged?1.333:.7502):(family==28?.677:(family==29?.735:(family==3||family==63?.763:.6667)));
 vec3 tr=refract(-V,n,eta);
 // Reproject a short segment along the refracted ray. Keep the shallow bottom attached
 // to the shore and ease back to the view ray where screen information runs out.
 float sheet=water?1.-smoothstep(.18,.72,abs(geom.y)):0.;
 float sheetLength=.58/max(.36,abs(dot(geom,V)));
 float travel=min(behind,water?mix(2.6,sheetLength,sheet):.42);
 if(water&&!submerged){
  float shallow=behind*max(.08,abs(V.y));
  travel=min(travel,shallow/max(.36,abs(tr.y))+.055);
 }
  float solidLength=0.;vec3 absorption=vec3(1.),exitNormal=vec3(0.);
  if(clearSolid(family)&&dot(tr,tr)>.5){
   // Measure the glass independently of the unrefracted background depth.
   // Otherwise a crossing torch silhouette toggles the exit face on/off.
   vec3 entry=worldPos-geom*.00075;
   solidLength=solidPath(entry,tr,family,12.,absorption,exitNormal);
   if(solidLength>behind){
    absorption=pow(max(absorption,vec3(.000001)),vec3(behind/solidLength));
    solidLength=behind;exitNormal=vec3(0.);
   }
   if(solidLength>.001)travel=solidLength;
  }
  vec3 targetPoint=worldPos+tr*travel;
  if(dot(exitNormal,exitNormal)>.5){
   vec3 outgoing=refract(tr,-exitNormal,1./eta);
   float remaining=max(0.,behind-travel);
   float parallelFace=smoothstep(.88,.995,abs(dot(geom,exitNormal)));
   // Where two exit faces meet, fade the outgoing offset over the pixel
   // footprint instead of alternating rays as the eye crosses the edge.
   vec3 local=fract(gridPoint(targetPoint));
   vec3 edgeDist=min(local,1.-local)+abs(exitNormal);
   float clearance=min(edgeDist.x,min(edgeDist.y,edgeDist.z));
   parallelFace*=smoothstep(.001,max(.012,min(.06,2.*surfacePixel)),clearance);
   // The depth buffer cannot represent a second internal bounce. Keep
   // the exit point for side faces instead of jumping to a reflected UV.
   targetPoint+=outgoing*remaining*parallelFace;
  }
  vec3 bent=projectPoint(targetPoint);
 vec2 margin=.5*sceneScale-abs(bent.xy-.5);
 vec2 st=mix(screen,bent.xy,smoothstep(.0,.05,min(margin.x,margin.y)));
  // Compress the refracted footprint monotonically toward the edge. A
  // fade driven by the *destination* UV reverses the bed as it leaves view.
  if(water&&!submerged&&sheet<.1&&!basin){
   vec2 offset=bent.xy-screen;
   vec2 room=max(mix(screen,1.-screen,step(vec2(0.),offset))-.5*(1.-sceneScale),pixel());
   vec2 ratio=abs(offset)/room;
   st=screen+offset*inversesqrt(1.+ratio*ratio*1.12);
  }
  float sampleZ=textureLod(depthtex1,st,0.).r;
 float gap=length(viewAt(st,sampleZ))-viewDistance;
 #if REFLECT_STEPS >= 18
  // Refine the water/bed intersection in world space. Reject a bank, a
  // foreground post and a sky hole instead of dragging them under water.
  if(water&&!submerged&&sheet<.1&&!basin&&gap>.08&&travel>.13&&-tr.y>.26){
   float bed=worldPos.y-worldAt(st,sampleZ).y;
   float target=clamp(bed/max(.26,-tr.y),0.,min(behind,3.8));
   vec2 candidate=projectPoint(worldPos+tr*target).xy;
   if(inScene(candidate)&&abs(target-travel)>.035){
    float newZ=textureLod(depthtex1,candidate,0.).r;
    vec3 floorHit=worldAt(candidate,newZ);
    float err=length(floorHit-(worldPos+tr*target));
    float coherence=(1.-smoothstep(.04,.38+.2*target,err))*smoothstep(.01,.06,min(min(candidate.x,candidate.y),min(1.-candidate.x,1.-candidate.y)));
    vec2 edgeRoom=min(screen,1.-screen);
    vec2 demand=abs(candidate-screen)/max(edgeRoom,pixel());
    coherence*=1.-smoothstep(.24,.65,max(demand.x,demand.y));
    if(newZ<.999999&&floorHit.y<worldPos.y-.02)st=mix(st,candidate,coherence);
   }
   if(bed<0.||sampleZ>=.999999)st=screen;
  }
 #endif
 float support=smoothstep(.01,.18,gap);
 if(water)st=mix(screen,st,support);
 vec3 scene=textureLod(colortex4,st,0.).rgb;
 if(!water){
  // Blend valid samples, not coordinates across unrelated foreground pixels.
  // Filter the refracted background only. Keep the glass texture and frame sharp.
  if(clearSolid(family)){
   vec2 dx=pixel()*vec2(.65,0.),dy=dx.yx;
   vec3 taps=textureLod(colortex4,st+dx,0.).rgb+textureLod(colortex4,st-dx,0.).rgb
            +textureLod(colortex4,st+dy,0.).rgb+textureLod(colortex4,st-dy,0.).rgb;
   scene=.5*scene+.125*taps;
  }
  scene=mix(textureLod(colortex4,screen,0.).rgb,scene,support*smoothstep(.0,.16,behind));
 }
 float cosI=sat(dot(V,n));
 vec3 fresnel=schlick(materialF0(base,code),submerged?sat(-dot(tr,n)):cosI);
 if(dot(tr,tr)<.01)fresnel=vec3(1.);
 vec3 R=reflect(-V,n);
 if(water&&!submerged){
  // Water is not a stack of dyed glass. Keep the biome in transmission; reflections
  // retain the sky and lamp colors. Blend to the exact dielectric curve at grazing angles.
  float ct=sqrt(max(.0,1.-.5628*(1.-cosI*cosI)));
  float rs=sq((cosI-1.333*ct)/max(.001,cosI+1.333*ct));
  float rp=sq((1.333*cosI-ct)/max(.001,1.333*cosI+ct));
  vec3 dielectric=vec3(.5*(rs+rp));
  // Keep lab-pack micro-roughness but limit how much an atlas F0 can
  // override the water/air boundary. No artistic boost on vertical sheets.
  fresnel=mix(dielectric,clamp(fresnel,dielectric*.65,dielectric*1.65),mapped?.37:0.);
  fresnel+=.036*(1.-fresnel)*pow(1.-cosI,2.3)*(1.-sheet);
 }
 float mirrorWeight=max(fresnel.r,max(fresnel.g,fresnel.b))*occlusion;
 vec3 reflected=reflectScene(worldPos+n*.006,R,rough,lm.y,j,mirrorWeight,water&&!submerged&&!basin&&sheet<.1);
 if(submerged){
  reflected=throughWater(reflected,6.,linearize(tint.rgb),lm.y);
  if(tr.y>.01&&textureLod(depthtex1,st,0.).r>.999999)scene=atmosphere(tr);
 }
 float alignment=sat(dot(R,lightDir()));
 float highlight=pow(alignment,mix(420.,8.,sqrt(rough)));
 if(water){
  // Anisotropic slope distribution creates a broken path to a low sun,
  // not a circular white decal. Unresolved ripples contribute to roughness.
  vec3 H=unit(V+lightDir());vec3 dir=unit(vec3(V.x,0.,V.z));
  vec3 tilt=H-n;float along=dot(tilt,dir),side=dot(tilt,cross(dir,vec3(0.,1.,0.)));
  float width=.0007+.022*rough*rough+.002*rainStrength;
  float path=1./sq(1.+(along*along*.36+side*side)/width);
  path*=smoothstep(.07,.68,n.y)*smoothstep(.01,.26,length(V.xz))*smoothstep(.65,.975,alignment);
  float sunDisc=pow(alignment,mix(2600.,560.,sat(rough*2.+rainStrength*.46)));
  highlight=sunDisc*1.34+highlight*.18+path*(.33+1.36*pow5(1.-cosI));
 }
 vec3 spec=vec3(0.);
 vec3 radiance=solarLight()*highlight*sat(dot(n,lightDir())*5.);
 #if LF_WORLD == 0
 if(water&&!submerged&&!basin&&sheet<.1){
  // The apparent solar disc remains bright even as horizontal irradiance
  // tends to zero. Integrate unresolved slopes about the reflected ray.
  vec3 sun=sunDir();float facing=dot(R,sun);
  if(facing>.73&&sun.y>-.034&&lm.y>.32){
   float footprint=smoothstep(.035,.29,surfacePixel);
   float spread=.030+.014*footprint+.021*rainStrength;
   float stretch=.095+.060*dusk()+.024*rainStrength;
   float across=dot(R.xz,vec2(-sun.z,sun.x))/max(.45,length(sun.xz));
   float v=(R.y-sun.y)/stretch;
   float r2=sq(across/spread)+v*v;
   float ridge=dot(n.xz,sun.xz);
   vec2 windUV=w.xz*vec2(5.3,3.4)+frameTimeCounter*vec2(-1.23,.46);
   float flake=lfNoise(windUV+19.*n.xz)-.5;
   float facet=smoothstep(-.024,.052,ridge+.155*flake);
   float core=mix(.035+10.2*facet*facet,3.4,footprint)/sq(1.+r2);
   float halo=.038/sq(1.+r2*.17);
   float openSky=smoothstep(.32,.92,lm.y)*smoothstep(-.034,.043,sun.y)*smoothstep(.73,.93,facing);
   float energy=(core+halo)*openSky*sq(1.-rainStrength)*(.36+.64*pow5(1.-cosI));
   vec3 disk=mix(vec3(68.,31.,7.8),vec3(98.,89.,71.),smoothstep(.015,.35,sun.y));
   // At noon use the actual angular distance instead of stretching the
   // low-sun path into a hot patch when looking steeply down.
   float noon=smoothstep(.28,.78,sun.y);
   float glint=1./sq(1.+max(0.,1.-facing)*1750.);
   radiance=mix(radiance+disk*energy*(1.-.4*footprint),solarLight()*(.12*highlight+1.24*glint),noon);
  }
 }
 #endif
 if(max(radiance.r,max(radiance.g,radiance.b))>.0002)spec=radiance*sunVisibility(worldPos,n,lm.y,j)*(1.-rough)*cloudShadow(worldPos);
 Incident lamps=Incident(vec3(0.),vec3(0.));
  if(gridWeight(worldPos)>.01){
   lamps=traceLights(worldPos+n*.003,n,V,materialF0(base,code),rough,.5,LOCAL_SOURCES,true,water);
  }
 vec3 reflectedLamp=lamps.specular*occlusion;
 if(water&&!submerged&&sheet<.5){
  // A shallow wind lobe under small highlights connects the broken reflected lamp path.
  reflectedLamp*=1.26;
  vec3 glint=reflected*max(.0,lum(reflected)-.26)/(1.+lum(reflected));
  reflected+=glint*.24;
 }
 if(water){
  if(!submerged){
   vec3 floorPos=worldAt(st,textureLod(depthtex1,st,0.).r);
   float thickness=min(behind,length(floorPos-worldPos));
    if(basin)thickness=min(thickness,(.3125+.1875*float(family-22))/max(.32,-tr.y));
    float drop=max(.0,worldPos.y-floorPos.y);
    float optical=drop/max(.35,-tr.y);
    thickness=mix(thickness,min(optical,thickness),.83*(1.-sheet)*smoothstep(.03,.32,drop));
   // Distant scenery behind falling water is not the floor of a lake.
   thickness=mix(thickness,min(thickness,sheetLength),sheet);
   #ifdef CAUSTICS
   if(day()>.01&&!basin){
    vec3 solarRay=refract(-lightDir(),n,.7502);
    vec3 focused=worldPos+solarRay*(clamp((worldPos.y-floorPos.y)/max(.3,-solarRay.y),0.,9.));
    float footprint=length(cross(dFdx(focused),dFdy(focused)));
    float original=length(area);
    float compression=clamp(original/max(original*.32,footprint+1e-8),.5,3.);
    float detail=caustic(floorPos+cameraPosition);
    float sparkle=(.46*(compression-1.)+1.18*detail-.10)*exp(-thickness*.22);
    float irradiance=day()*lm.y*(1.-rainStrength)*(1.-sheet)*smoothstep(.04,.31,drop);
    irradiance*=1.-smoothstep(.064,.28,surfacePixel);
    if(irradiance>.002){
     vec3 sunCoord=shadowCoord(floorPos+vec3(0.,.045,0.));
     scene*=1.+sparkle*irradiance*shadowSample(sunCoord);
    }
   }
   #endif
   // Let the bed keep its own colours in the shallows, then absorb red
   // earlier than green. Keep sheets and cauldrons optically thin.
   if(!basin){
    float pool=(1.-sheet)*smoothstep(.1,2.8,thickness);
    scene*=mix(vec3(1.),vec3(.49,.82,.79),pool);
    scene*=1.-.36*dusk()*smoothstep(.08,.68,thickness)*(1.-sheet);
   }
   scene=throughWater(scene,thickness,linearize(tint.rgb),lm.y);
   fresnel*=mix(.62,1.,smoothstep(.03,.57,thickness));
  }
  float foam=0.;
  float reach=min(18.,float(RAY_STEPS)*.72);
  if(FOAM_GAIN>0.&&!submerged&&!basin&&geom.y>.72&&dot(worldPos,worldPos)<reach*reach){
   foam=splashAt(worldPos,surfacePixel)*(1.-smoothstep(.64*reach,reach,length(worldPos)));
  }
  if(behind<.55&&FOAM_GAIN>0.&&!submerged&&!basin){
   float fringe=1.-smoothstep(.016,.43,behind);
   vec2 surf=w.xz*4.65+vec2(.17,-.29)*frameTimeCounter;
   float lace=lfNoise(surf)+.48*lfNoise(surf*2.75+frameTimeCounter*.47);
   foam=max(foam,fringe*smoothstep(.63,1.15,lace)*(.25+rainStrength*.39+.32*aeration));
  }
  vec3 waterColor=mix(scene,reflected*occlusion,fresnel)+spec*.74+reflectedLamp+lamps.diffuse*.018+base*glow*5.2*LAMP_GAIN;
  vec3 foamColor=(.04+skyLight()*.64+solarLight()*.105)*max(.08,lm.y)+fluxAt(worldPos)*.21;
  result=vec4(mix(waterColor,foamColor,sat((foam+aeration*(1.-.67*sheet))*FOAM_GAIN)),1.);
 }else{
  vec3 glass=mix(vec3(1.),max(vec3(.03),base),sat(tex.a*.82+.19));
  if(gel(family)||family==3||family==63||family==2){
    float thickness=solidLength>.001?solidLength:min(behind,1./max(.18,abs(dot(geom,V))));
    if(solidLength>.001)glass=family==2?mix(glass,absorption,.75):glass*absorption;
    else if(family!=2)glass*=paneTransmission(family,base,thickness);
   if(family==3||family==63){
    vec3 frost=skyLight()*lm.y*vec3(.14,.24,.33);
    scene=mix(scene,frost,1.-exp(-thickness*(family==3?.069:.14)));
   }
  }
   vec3 transmitted=scene*glass+base*(tex.a*.12+sss*sat(-dot(n,lightDir()))*solarLight()*.21);
  vec3 lit=mix(transmitted*(1.-metallic(code)),reflected*occlusion,fresnel)+spec*.35+reflectedLamp+base*glow*5.2*LAMP_GAIN;
  result=vec4(lit,sat(.46+tex.a));
 }
  reactive=vec4(water?.68:1.,!water&&clearSolid(family)?1.:0.,0.,result.a);
}
