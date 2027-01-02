#include "/lib/common.glsl"
#include "/lib/material.glsl"
#include "/lib/water.glsl"
#include "/lib/molten.glsl"
in vec2 texUV;
in vec2 lm;
in vec4 tint;
in vec3 worldNormal;
in vec3 worldPos;
flat in int family;
flat in float emission;
uniform sampler2D gtexture;
#ifdef LF_TERRAIN
flat in int surfaceFlags;
#endif
uniform float alphaTestRef;
#ifdef LF_TERRAIN
uniform usampler3D lfGrid;
float rainExposure(vec3 p){
 ivec3 c=ivec3(floor(gridPoint(p)));
 for(int k=0;k<10;k++,c.y++){
  if(!inGrid(c))break;
  uint voxel=texelFetch(lfGrid,c,0).r;
  if(voxel!=0u&&voxelId(voxel)!=5&&voxelId(voxel)!=18)return 0.;
 }
 return 1.;
}
#endif
#ifdef LF_ENTITY
uniform vec4 entityColor;
#endif
#ifdef LAB_PBR
#include "/lib/labpbr.glsl"
#endif
/* RENDERTARGETS: 0,1,2,3 */
layout(location=0) out vec4 baseOut;
layout(location=1) out vec4 normalOut;
layout(location=2) out vec4 lightOut;
layout(location=3) out vec4 materialOut;
void main(){
 vec2 st=texUV;vec2 dx=dFdx(st),dy=dFdy(st);
 vec3 n=unit(worldNormal);float ao=1.;float motion=0.;
 vec3 worldDx=dFdx(worldPos),worldDy=dFdy(worldPos);
 vec3 geom=unit(cross(worldDx,worldDy));
 if(dot(n,n)<.5)n=geom;
 if(dot(n,worldPos-eyeOrigin())>0.)n=-n;
 float rough=baseRough(family),e=emission;
 float f0=family==7?1.:(family==8?.23:.04);
 float pore=family==7?0.:.24;
 float sss=family==4?.72:(family==5?.95:(family==6?.18:0.));
 bool mapped=false;float microShadow=1.;
 float canopy=0.;
 bool thin=false;
 #ifdef LF_TERRAIN
  if(family==4){
   vec3 viewDelta=worldPos-eyeOrigin();
   canopy=smoothstep(14.*14.,46.*46.,dot(viewDelta,viewDelta));
   // Prefilter coverage and material together before the binary alpha test.
   // A single leaf hole should not switch an entire distant pixel to sky.
   float footprint=1.+.72*canopy;
   dx*=footprint;dy*=footprint;
  }
  // Crossed cards and fine meshes cannot support an extruded height field.
  thin=(surfaceFlags&4)!=0||family==18||(family==0&&abs(geom.y)<.02&&min(abs(geom.x),abs(geom.z))>.18);
 #endif
 #ifdef LAB_PBR
 #if defined(LF_TERRAIN) && RAY_STEPS <= 20
 // Once leaves are smaller than their normal-map detail, use the quad
 // normal and retain alpha, biome tint, material emission and sky occlusion.
 if(DEBUG_VIEW==0&&wetness<=0.&&(family==4||family==5)&&dot(worldPos,worldPos)>(RAY_STEPS<=14?100.:576.)){
  vec4 leaf=textureGrad(gtexture,st,dx,dy);
  if(leaf.a<max(.1,alphaTestRef))discard;
  vec4 spec=textureGrad(specular,st,dx,dy);
  mapped=any(greaterThanEqual(spec,vec4(.5/255.)));
  decodeSpec(spec,rough,f0,pore,sss,e);
  baseOut=vec4(linearize(leaf.rgb*tint.rgb),1.);
  normalOut=vec4(n*.5+.5,max(.60,rough));
  lightOut=vec4(lm,tint.a,e);materialOut=vec4(float(family+(mapped?64:0)+(thin?128:0))/255.,f0,sss,.32);return;
 }
 #endif
 mat3 frame=cotangentFrame(n,worldDx,worldDy,dx,dy);
 vec4 nr=textureGrad(normals,st,dx,dy);
 #ifdef LF_TERRAIN
  if(!thin&&RELIEF_STEPS>0&&nr.a<.998&&family!=4&&family!=5){
  vec3 view=eyeOrigin()-worldPos;
  vec2 hit=reliefUV(st,dx,dy,unit(view)*frame,nr.a,length(view));
  if(any(notEqual(hit,st))){st=hit;nr=textureGrad(normals,st,dx,dy);}
  if(lm.y>.42)microShadow=reliefVisibility(st,dx,dy,nr.a,lightDir()*frame,length(view));
 }
 #endif
  vec3 mappedNormal=decodeNormal(frame,nr.rg);
  n=canopy>0.?unit(mix(mappedNormal,n,.62*canopy)):mappedNormal;
 vec4 sp=textureGrad(specular,st,dx,dy);
 mapped=any(greaterThanEqual(sp,vec4(.5/255.)));
  decodeSpec(sp,rough,f0,pore,sss,e);
  // The normal distribution below a pixel broadens a polished lobe. A flat
  // mirror keeps its authored roughness. Limit variance at texture seams.
  vec3 dnX=dFdx(n),dnY=dFdy(n);
  float variance=min(.055,.13*(dot(dnX,dnX)+dot(dnY,dnY)));
  rough=sqrt(min(1.,rough*rough+variance));
 #endif
 vec4 tex=textureGrad(gtexture,st,dx,dy);
 vec3 rgb=tex.rgb*tint.rgb;
 float alpha=tex.a;
#ifdef LF_TERRAIN
 ao=tint.a;
 if(family==4||family==5)motion=.32;
#else
 alpha*=tint.a;motion=.74;
#endif
#ifdef LF_ENTITY
 rgb=mix(rgb,entityColor.rgb,entityColor.a);
#endif
#ifdef LF_HAND
 motion=1.;
#endif
 vec3 base=linearize(rgb);
#ifdef LAB_PBR
 ao*=nr.b;
#endif
 if(alpha<max(.1,alphaTestRef))discard;
 #ifdef LF_TERRAIN
 if(!mapped){
  float tone=lum(base);
  if(family==6||family==62){
   float ice=hash12(floor((worldPos+cameraPosition).xz*16.));
   rough=mix(.83,.57,smoothstep(.88,.99,ice));sss=max(sss,.38);
   f0=.023;
  }else if(family==4||family==5){
   rough=.69-.18*sat(tone);pore=.04;f0=.032;
  }else if(family==7){
   rough=clamp(.32-.135*tone,.17,.32);
  }else if((surfaceFlags&2)!=0){
   float grain=smoothstep(.035,.48,tone);
   pore=mix(.46,.24,grain);f0=.034;
   rough=mix(.78,.57,grain);
  }else if(family==0){
   float grain=sat(.5+2.*(base.r-base.b));
   pore=clamp(.29+.14*grain-.22*tone,.11,.53);
   rough=.89-.16*sat(tone*1.7);
  }
 }
 if(isMelt(family)||family==25){
  meltSurface(family,worldPos+cameraPosition,geom,mapped,base,n,rough,e);
   motion=.14;
 }else if(potWater(family)){
  vec3 w=worldPos+cameraPosition;float edge;
  vec3 pool=basinSurface(geom,w,edge);
  n=unit(mix(pool,n,.08));
  float depth=.3125+float(family-22)*.1875;
  // A recessed model has no second depth layer. Trace the refracted sightline
  // to the interior (3/8 block half width) rather than tinting a flat quad.
  vec3 ray=refract(unit(worldPos-eyeOrigin()),pool,.7502);
  vec2 c=fract(w.xz)-.5;
  vec2 wall=(.375-sign(ray.xz)*c)/max(vec2(.0001),abs(ray.xz));
  float floorT=depth/max(.12,-ray.y),sideT=max(0.,min(wall.x,wall.y));
  float travel=min(floorT,sideT);
  vec3 bed=vec3(.15,.18,.205)*mix(.46,1.,smoothstep(-.045,.045,sideT-floorT));
  bed*=1.-.23*edge;
  #ifdef CAUSTICS
   bed*=1.+caustic(w+ray*travel)*.31*day()*lm.y;
  #endif
  base=throughWater(bed,travel,linearize(tint.rgb),lm.y);
  if(!mapped){rough=.065;f0=.0204;}
 }else if(family==21&&!mapped){
  e*=smoothstep(.21,.82,rgb.r);rough=mix(.91,.53,sat(e));
 }else if(!mapped&&(family==30||family==31||family==62)){
  sss=family==62?.63:(family==30?.35:.18);f0=family==62?.035:.021;
 }
 #endif
 float film=0.;
#if LF_WORLD == 0 && defined(LF_TERRAIN)
 if(RAIN_FILM>0.&&wetness>.001&&!pot(family)&&!isMelt(family)&&biome_precipitation==1&&family!=4&&family!=5&&family!=6&&e<.01&&n.y>.05&&lm.y>.79&&geom.y>-.15){
  vec3 w=worldPos+cameraPosition;
   float relief=fbm(w.xz*.48+floor(w.y)*.131);
   float puddle=smoothstep(.525,.68,relief)*smoothstep(.87,1.,geom.y);
   // Depressions retain water after the exposed ridges have dried.
   float drying=sat(wetness-rainStrength);
   float retention=mix(1.,.48+1.26*puddle+.42*pore,drying);
   float wet=smoothstep(.79,.99,lm.y)*sat(wetness*retention)*sat(geom.y+.15)*RAIN_FILM*rainExposure(worldPos+vec3(0,.07,0));
  film=sat(wet*(.25+puddle)*(1.-pore));
   float coat=sat(wet*(.5+puddle)*(1.-pore));
   rough=mix(rough,min(rough,.075),coat);
   if(f0<229.5/255.){
    f0=mix(f0,.0204,film);
    base*=1.-sat(wet)*(.08+.39*pore);
   }
   if(film>.15)n=unit(mix(n,waterNormal(n,w,true),smoothstep(.15,.68,film)));
 }
#endif
 if(!mapped&&(family==10||family==11||family==15))e*=smoothstep(.16,.82,max(rgb.r,max(rgb.b,rgb.g)));
 if(canopy>0.)rough=max(rough,.58*canopy);
 if(thin){
  n=unit(mix(geom,n,.43));
  rough=max(rough,.49);
 }
 baseOut=vec4(base,microShadow);normalOut=vec4(n*.5+.5,rough);
 if(DEBUG_VIEW==9)baseOut.rgb=vec3(pore,sss,e);
 if(DEBUG_VIEW==10){
  #ifdef LAB_PBR
   baseOut.rgb=vec3(nr.b,1.-nr.a,sat(length((st-texUV)*vec2(textureSize(normals,0)))*.33));
  #else
   baseOut.rgb=vec3(1.,0.,0.);
  #endif
 }
 lightOut=vec4(lm,ao,e);materialOut=vec4(float(family+(mapped?64:0)+(thin?128:0))/255.,f0,sss,motion);
}
