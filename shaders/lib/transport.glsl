#ifndef LF_TRANSPORT
#define LF_TRANSPORT
#include "/lib/geometry.glsl"
#include "/lib/emitters.glsl"
#include "/lib/optics.glsl"
uniform usampler3D lfFacets;
uniform sampler3D lfRadianceA,lfRadianceB;
vec3 hemi(vec3 n,vec2 u){
 vec3 x=unit(cross(n,abs(n.y)<.94?vec3(0,1,0):vec3(1,0,0)));vec3 y=cross(n,x);
 return n*sqrt(1.-u.x)+sqrt(u.x)*(x*cos(6.283185*u.y)+y*sin(6.283185*u.y));
}
vec3 skyRadiance(vec3 d){
 #if LF_WORLD == -1
 return skyLight()*.55;
 #elif LF_WORLD == 1
 return skyLight()*(.42+.52*sat(d.y));
 #else
 return skyLight()*mix(vec3(.66,.68,.7),vec3(1.12,1.08,1.03),sat(d.y))*smoothstep(-.17,.21,d.y);
 #endif
}
vec3 facetColor(uint data,uint bits){return data==0u?voxelTint(bits):voxelTint(data);}
float facetTag(uint b,uint f){return float(1u+((b^(f*37u)^(f>>11u)^(b>>18u))%2017u));}
vec4 cachedFace(ivec3 c,int face,bool previous){
 if(previous)c+=ivec3(floor(cameraPosition)-floor(previousCameraPosition));
 if(!inGrid(c))return vec4(0.);
 ivec3 at=faceAt(c,face);
 bool useA=(frameCounter%2==0)!=previous;
 return useA?texelFetch(lfRadianceA,at,0):texelFetch(lfRadianceB,at,0);
}
vec3 readRadiance(SurfaceHit hit,bool previous){
 if(voxelId(hit.bits)==18)return linearize(voxelTint(hit.bits))*skyLight()*.35;
 int face=faceOf(hit.normal);vec4 r=cachedFace(hit.cell,face,previous);
 uint f=texelFetch(lfFacets,faceAt(hit.cell,face),0).r;
 if(r.a!=facetTag(hit.bits,f)||any(isnan(r.rgb))||any(isinf(r.rgb)))return vec3(0.);
 return max(r.rgb,vec3(0.));
}
// For an axis-aligned blocker the ray interval overlaps whenever near_i/D_i
// <= far_j/D_j on all three pairs of axes. Project those six edge planes
// onto the finite source. This gives a continuous penumbra even when just
// two visibility rays straddle a pedestal. No screen-space shadow blur.
vec3 edgePlane(vec3 a,vec3 b,vec3 d,vec3 e){
 return (a*d.yzx-b.yzx*d)/max(vec3(1e-6),abs(a)*e.yzx+abs(b.yzx)*e);
}
float uncovered(vec3 p,vec3 delta,vec3 extent,SurfaceHit blocker){
 vec3 c=cellCenter(blocker.cell)-p;vec3 halfBox=vec3(.5);
 int id=voxelId(blocker.bits);
 if(id==19||id==20){halfBox.y=.25;c.y+=id==19?-.25:.25;}
 if((id==10||id==11||id==15)&&voxelPower(blocker.bits)>0.){
  vec4 shape=emitterBox(blocker.bits);c.y+=shape.w;halfBox=shape.xyz;
 }
 c*=mix(vec3(-1.),vec3(1.),greaterThanEqual(delta,vec3(0.)));
 vec3 a=c-halfBox,b=c+halfBox,d=abs(delta);
 vec3 dist=max(edgePlane(a,b,d,extent),edgePlane(a.xzy,b.xzy,d.xzy,extent.xzy).xzy);
 return smoothstep(-1.,1.,max(dist.x,max(dist.y,dist.z)));
}
vec3 areaVisibility(vec3 p,vec3 delta,vec3 extent,ivec3 src,vec3 L,float d2){
 // Trace the centre once. For solid voxels the projected edge planes
 // identify the penumbra; reserve additional rays for uncertain silhouettes.
 vec3 signs=mix(vec3(-1.),vec3(1.),greaterThanEqual(delta,vec3(0.)));
 vec3 offset=signs*extent*vec3(-.84,.89,.76);
 if(abs(delta.z)>abs(delta.x))offset=signs*extent*vec3(.76,.89,-.84);
 vec3 core=vec3(0.);bool clearAxis=false;
 vec3 rim=vec3(0.);int visible=0;float w=0.;bool thin=false;
 int taps=2;
 for(int i=-1;i<taps;i++){
  vec3 ray=i<0?delta:delta+((i&1)==0?offset:-offset);
  SurfaceHit h=intersectScene(p,unit(ray),28,length(ray)-.001,src);
  if(i<0){
   clearAxis=h.bits==0u;thin=voxelId(h.bits)==18;
   if(clearAxis)core=h.filterRGB;
   else if(!thin&&uncovered(p,delta,extent,h)<=0.)return vec3(0.);
   if(d2<=1.)return core;
   continue;
  }
  if(h.bits==0u){rim+=h.filterRGB;visible++;}
  else{thin=thin||voxelId(h.bits)==18;w=uncovered(p,delta,extent,h);}
  if(i==1){
   if(visible==2&&clearAxis)return .6*core+.2*rim;
   if(visible==0&&!clearAxis)return vec3(0.);
   if(visible==1&&!thin)return rim*w;
   offset=extent*unit(cross(L,unit(offset)));taps=4;
  }
 }
 return .56*core+.11*rim;
}
// Diffuse and specular use the same visibility. Each ray terminates in its own source cell.
struct Incident {vec3 diffuse;vec3 specular;};
Incident traceLights(vec3 p,vec3 n,vec3 v,vec3 f0,float rough,float phase,int count,bool glossy,bool waterLobe){
 Incident light=Incident(vec3(0.),vec3(0.));
 ivec3 c=ivec3(floor(gridPoint(p)));if(!inGrid(c))return light;
 ivec3 tile=lightTile(c);
 // Cheap range/hemisphere rejections don't spend a visibility ray. A lamp
 // behind the receiver can no longer evict the only visible secondary light.
  int traced=0;
  bool specular=glossy&&rough<.82;
  vec3 R=specular?reflect(-v,n):vec3(0.);
  float nv=max(.05,dot(n,v));
  float k=sq(1.+rough)*.125;
  // Open spill pages only if the ranked cache fails to fill the visible budget.
  uint cutoff=0u,groups=0u,mask=0u,cells=0u;
  int page=0,halfID=2;ivec3 group=ivec3(0);
  for(int i=0;traced<count;i++){
   ivec3 src;uint bits;
   if(i<SOURCE_SLOTS){
    uint word=texelFetch(lfLights,slotAt(tile,i),0).r;if(word==0u)break;
    cutoff=word;src=fromIndex(word);bits=texelFetch(lfGrid,src,0).r;
   }else{
    if(i==SOURCE_SLOTS)groups=texelFetch(lfLights,spillAt(tile),0).r;
    if(cells==0u){
     if(halfID==2){
      if(mask==0u){
       if(groups==0u)break;
       page=findLSB(groups);groups&=groups-1u;
       mask=texelFetch(lfLights,clusterAt(tile,page),0).r;
       if(mask==0u)continue;
      }
      int index=page*32+findLSB(mask);mask&=mask-1u;
      group=tile+ivec3(index%7,(index/7)%7,index/49)-3;
      vec3 gap=max(abs(cellCenter(group*4-tileShift())+1.5-p)-2.,vec3(0.));
      if(dot(gap,gap)>sq(SOURCE_RANGE))continue;
      halfID=0;
     }
     cells=texelFetch(lfLights,membersAt(group,halfID),0).r;halfID++;
     if(cells==0u)continue;
    }
    int m=(halfID-1)*32+findLSB(cells);cells&=cells-1u;
    src=group*4-tileShift()+ivec3(m&3,(m>>2)&3,m>>4);
    vec3 offset=cellCenter(src)-p;
    if(dot(n,offset)<-.95||dot(offset,offset)>sq(SOURCE_RANGE+.55))continue;
    vec3 anchor=vec3(tile*4-tileShift()-src)+1.5;
    float tileD2=dot(anchor,anchor);if(tileD2>185.)continue;
    bits=texelFetch(lfGrid,src,0).r;vec3 power=voxelEmission(bits);
    float peak=max(power.r,max(power.g,power.b));if(isMelt(voxelId(bits)))peak*=.65;
    uint rank=uint(clamp(round(peak*4095./(1.+.08*tileD2)),1.,4095.));
    if(((rank<<20u)|sourceIndex(src))>=cutoff)continue;
   }
   vec3 center=cellCenter(src);
  vec4 box=emitterBox(bits);center.y+=box.w;
  vec3 delta=center-p;float d2=dot(delta,delta);
  if(d2>=SOURCE_RANGE*SOURCE_RANGE||d2<.005)continue;
  // Integrate a clipped linear cosine across the extent of the source.
  float reach=dot(abs(n),box.xyz),height=dot(n,delta);
  if(height<=-reach)continue;
  float invDist=inversesqrt(d2);vec3 L=delta*invDist;
  float nl=sat((height>=reach?height:sq(height+reach)/max(.001,4.*reach))*invDist);
  if(nl<.0001)continue;
   vec3 T,lobe=vec3(0.);
   vec3 outputLight=voxelEmission(bits);if(isMelt(voxelId(bits)))outputLight*=1.45;
   if(specular){
   // Move the specular representative towards the part of the finite emitter
   // actually reached by the reflected ray. The diffuse centroid stays fixed.
    vec3 miss=R*max(.0,dot(R,delta))-delta;
   vec3 specDir=unit(delta+clamp(miss,-box.xyz,box.xyz)*(.92-.6*rough));
    vec3 h=unit(specDir+v);float nh=sat(dot(n,h));
   float proj=dot(abs(L),box.yzx*box.zxy);
   float a2=max(.0009,sq(sq(rough))+.24*proj/(d2+.1));
   float D=a2/max(.000001,sq(1.+nh*nh*(a2-1.)));
   float g=1./(4.*mix(nl,1.,k)*mix(nv,1.,k));
   lobe=schlick(f0,dot(v,h))*D*g;
   if(waterLobe&&n.y>.6){
    // Integrate the unresolved slopes along the reflected path, using the same shadow query.
    vec2 axis=v.xz*inversesqrt(max(.0001,dot(v.xz,v.xz)));
    vec2 offset=h.xz-n.xz;
    float q=dot(axis,offset);float side=dot(vec2(axis.y,-axis.x),offset);
    float variance=.004+.012*rainStrength+.018*rough;
    float tail=1./sq(1.+(q*q+4.8*side*side)/variance);
    lobe=.84*lobe+vec3(1.64*tail*(1.-nv));
   }
   lobe=min(vec3(4.),lobe);
  }
  vec3 unshadowed=outputLight*(lightFalloff(d2)*LAMP_GAIN*nl);
  #ifdef LF_TRANSPARENT_QUERY
  if(glossy){
   vec3 bound=unshadowed*(lobe*(waterLobe?1.26:1.)+(waterLobe?.018:0.));
   if(max(bound.r,max(bound.g,bound.b))<.00045)continue;
  }
  if(glossy)T=segmentVisibility(p,center,src);
  #else
  if(glossy){
   // Resolve the emitter centre for every lamp, retaining a sub-pixel
   // transition at grazing edges. Its specular footprint stays full size.
    T=areaVisibility(p,delta,min(box.xyz*.16,vec3(.023)),src,L,d2);
   }
  #endif
   else if(!glossy&&HISTORY>.0&&d2>1.&&traced<2){
   float turn=fract(phase+.382*float(i));
   vec3 disc=box.xyz*(fract(vec3(1.,3.,7.)*turn+vec3(.0,.17,.09)*float(i))*2.-1.);
   T=segmentVisibility(p,center+disc,src);
  }else T=segmentVisibility(p,center,src);
   if(!any(greaterThan(T,vec3(.0001))))continue;
   traced++;
   vec3 e=T*unshadowed;
   light.diffuse+=e;
   if(specular)light.specular+=e*lobe;
 }
  return light;
}
Incident pointLights(vec3 p,vec3 n,vec3 v,vec3 f0,float rough,float phase,int count,bool glossy){
 return traceLights(p,n,v,f0,rough,phase,count,glossy,false);
}
#endif
