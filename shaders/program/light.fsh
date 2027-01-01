#define LF_OUTER_RANGE
#include "/lib/common.glsl"
#include "/lib/rays.glsl"
#include "/lib/sky.glsl"
#include "/lib/water.glsl"
#include "/lib/optics.glsl"
in vec2 uv;
uniform sampler2D colortex0,colortex1,colortex2,colortex3,colortex11,colortex10;
uniform sampler2D depthtex1;
/* RENDERTARGETS: 4 */
layout(location=0) out vec4 lit;
uniform sampler2D colortex12,colortex13;
vec4 upsampleGI(vec3 p,vec3 n){
 if(gridWeight(p)<.001)return vec4(0.);
 ivec2 size=textureSize(colortex11,0);vec2 q=uv*vec2(size)-.5;
 vec4 sum=vec4(0.);float count=0.;float dist=length(p-eyeOrigin());
 for(int i=0;i<4;i++){
  ivec2 off=ivec2(i&1,i>>1),at=clamp(ivec2(floor(q))+off,ivec2(0),size-1);
  vec4 g=texelFetch(colortex10,at,0);
  vec2 k=1.-abs(fract(q)-vec2(off));
  float w=(.085+k.x*k.y)*sq(sq(sat(dot(g.xyz,n))))*exp2(-abs(dist-g.a)/(.052+dist*.012));
  vec4 tap=texelFetch(colortex11,at,0);
  if(tap.a>=0.){sum+=tap*w;count+=w;}
 }
 return sum/max(.0001,count);
}
float contact(vec3 p,vec3 L,float jitter){
#ifdef CONTACT_SHADOWS
 if(dot(p,p)>1600.)return 1.;
 for(int i=0;i<5;i++){
  vec3 a=p+L*(.045+.032*sq(float(i)+jitter));vec3 q=projectPoint(a);
  if(!inside(q.xy))break;
  float front=viewAt(q.xy,textureLod(depthtex1,q.xy,0.).r).z;
  float diff=front-(gbufferModelView*vec4(a,1.)).z;
  if(diff>.015&&diff<.125)return .28;
 }
#endif
 return 1.;
}
void main(){

 float z=textureLod(depthtex1,uv,0.).r;
 if(z>=.999999){
  vec3 d=worldDir(viewAt(uv,1.));vec4 cloud=vec4(0.,0.,0.,1.);
 #if LF_WORLD == 0 && CLOUD_STEPS > 0
  vec4 tags=textureGather(colortex11,uv,3);
  if(all(lessThan(tags,vec4(-.5)))){
   cloud=textureLod(colortex11,uv,0.);cloud.a=sat(-cloud.a-1.);
  }else cloud=cloudLayer(d,uv); // restore fine silhouettes at branches and roof edges
 #endif
  lit=vec4(fullSky(d,cloud),1.);return;
 }
 vec4 base=textureLod(colortex0,uv,0.);
 vec4 nr=textureLod(colortex1,uv,0.);vec3 n=unit(nr.xyz*2.-1.);
 vec4 lm=textureLod(colortex2,uv,0.),mat=textureLod(colortex3,uv,0.);
 vec3 p=worldAt(uv,z),v=unit(eyeOrigin()-p),L=lightDir();
  // Offset along the receiver plane normal, not the normal-map relief.
  // At low light angles a fixed 0.047 block offset detaches the shadow foot.
  vec3 plane=cross(dFdx(p),dFdy(p));
  plane=dot(plane,plane)>1e-18?normalize(plane):n;
  if(dot(plane,n)<0.)plane=-plane;
  if(dot(plane,n)<.48)plane=n;
  float bias=clamp(.0008+dot(p,p)*.000002,.0008,.009);
  int code=int(round(mat.r*255.));int id=code&63;float rough=nr.a;float metal=metallic(mat.g);
 float nl=dot(n,L);float nv=max(.05,dot(n,v));float sky=lm.g;
 float jitter=interleaved(gl_FragCoord.xy);
 vec3 vis=vec3(0.);
 if(nl>0.||mat.b>.0||DEBUG_VIEW==5)vis=sunVisibility(p,nl<0.?-n:n,sky,jitter)*cloudShadow(p);
 if(mat.a>.95){vis=vec3(smoothstep(.48,.98,sky));p=eyeOrigin()-v*.66;}
 else if(nl>.0&&lum(vis)>.001)vis*=contact(p+n*.036,L,jitter);
 vec3 sun=solarLight()*vis*base.a;
 vec3 h=unit(L+v);float nh=sat(dot(h,n));float vh=sat(dot(h,v));
 float a=max(.0025,sq(rough));float k=sq(rough+1.)*.125;
 float D=sq(a)/max(1e-9,PI*sq(nh*nh*(sq(a)-1.)+1.));
 float G=1./max(.01,4.*mix(nv,1.,k)*mix(sat(nl),1.,k));
 vec3 F0=materialF0(base.rgb,mat.g);vec3 F=schlick(F0,vh);
 vec3 gloss=min(vec3(9.),D*G*F)*sun*sat(nl);
 vec3 direct=sun*(sat(nl)/PI);
 #if LF_WORLD != -1
 if(mat.b>.0&&nl<.26){
  // Recover approximate thickness from the light-facing surface, with a short range so
  // a translucent leaf or a wax texture cannot light up through a mountain.
  vec3 sc=shadowCoord(p);float thickness=0.;
  if(inside(sc.xy))thickness=max(0.,sc.z-textureLod(shadowtex1,sc.xy,0.).r-.00017)*2./max(.0001,abs(shadowProjection[2].z));
  float wrap=sat((.26-nl)/1.26)*(.19+.69*pow(sat(dot(-v,L)),5.));
  vec3 transmit=exp(-thickness*mix(vec3(5.),vec3(.95,1.38,1.61),mat.b));
  direct+=solarLight()*max(vis,transmit*smoothstep(.2,.9,sky)*.65)*wrap*mat.b;
 }
 #endif
 vec4 gi=mat.a>.95?vec4(0.):upsampleGI(p,n);
 float ao=lm.b*(1.-.5*gi.a);
 vec3 hemiLight=skyLight()*(.44+.56*sat(n.y*.5+.5));
#if LF_WORLD == 0
 hemiLight*=pow(sky,2.3);
#else
 hemiLight*=.83;
#endif
 float coverage=gridWeight(p);
 vec3 vanilla=vec3(1.,.51,.21)*pow(lm.r,3.6)*1.37*LAMP_GAIN;
 Incident lights=Incident(vec3(0.),vec3(0.));
  vec3 receiver=p+plane*bias;
  ivec3 cell=ivec3(floor(gridPoint(receiver)));
  if(isMelt(id)&&lm.a>.15){
   // The hot liquid supplies its own light. Its moving normal must not
   // invalidate solid receivers or recursively relight the same emitter.
   lights.diffuse=.035*fluxAt(receiver);
  }else if(coverage>.001&&inGrid(cell)&&texelFetch(lfLights,slotAt(lightTile(cell),0),0).r!=0u){
  ivec2 dims=textureSize(colortex12,0);vec2 q=uv*vec2(dims)-.5;
  float dist=length(p-eyeOrigin()),total=0.,lo=1e6,hi=0.,best=0.;
  vec3 closest=vec3(0.);
  for(int i=0;i<4;i++){
   ivec2 off=ivec2(i&1,i>>1),at=clamp(ivec2(floor(q))+off,ivec2(0),dims-1);
   vec4 g=texelFetch(colortex10,at,0);
   float normalMatch=smoothstep(.72,.99,dot(n,g.xyz));
   float planeMatch=1.-smoothstep(.012+.003*dist,.03+.011*dist,abs(dist-g.a));
   vec2 weights=1.-abs(fract(q)-vec2(off));float w=weights.x*weights.y*normalMatch*planeMatch;
   if(w<.001)continue;
   vec4 D=texelFetch(colortex12,at,0),S=texelFetch(colortex13,at,0);
   float level=lum(D.rgb);lo=min(lo,level);hi=max(hi,level);
   if(w>best){best=w;closest=D.rgb;}
   lights.diffuse+=D.rgb*w;lights.specular+=S.rgb*w;total+=w;
  }
  if(total>.001){
   float edge=smoothstep(.018+.24*hi,.06+.72*hi,hi-lo);
   lights.diffuse=mix(lights.diffuse/total,closest,.36*edge);
   lights.specular/=total;
  }else{
   // Subpixel silhouettes have no valid neighbouring receiver. Sample the
   // incident volume on their own side rather than borrowing a wall colour.
   lights.diffuse=fluxAt(receiver+n*.18)*.25;
  }
 }
 vec3 flux=lights.diffuse;
 vec3 distant=vanilla;
 if(coverage<.999&&outerWeight(p)>.001&&lm.r>.045){
  vec3 lamps=outerLamps(p+n*.038,n);
  distant=mix(vanilla,lamps+.09*vanilla,outerWeight(p));
 }
 vec3 local=mix(distant,flux+vanilla*.018,coverage)+heldLight(p,n);
 gloss+=coverage*lights.specular;
 float giTrust=coverage*(mat.a>.95?0.:1.);
 vec3 skyFill=hemiLight*mix(1.,.12,giTrust);
 vec3 ambient=skyFill+gi.rgb*GI_GAIN+vec3(.002,.0026,.004)+nightVision*vec3(.26,.31,.29);
// Rough conductors reflect a broad lobe of the local field, never a diffuse albedo lobe.
 vec3 diffuse=base.rgb*(1.-metal)*(1.-F0);
 vec3 roughLight=F0*(local*.40+ambient*.73)*mix(.14,1.,smoothstep(.16,.72,rough))*ao;
 vec3 surface=diffuse*(direct+local*mix(.36,1.,ao)+ambient*ao)+gloss+roughLight;
 vec3 emissive=mix(base.rgb,lampColor(id)*max(.1,lum(base.rgb)),code<64&&id>=10&&id<=17?.57:0.);
 surface+=emissive*lm.a*5.2*LAMP_GAIN;
 surface+=base.rgb*lightningBoltPosition.w*sky*1.85;
#ifdef CAUSTICS
 if(isEyeInWater==1)surface+=base.rgb*direct*caustic(p+cameraPosition);
#endif
 if(DEBUG_VIEW==1)surface=base.rgb;
 if(DEBUG_VIEW==2)surface=nr.rgb;
 if(DEBUG_VIEW==3)surface=gi.rgb;
 if(DEBUG_VIEW==4)surface=fluxAt(p+n*.54);
 if(DEBUG_VIEW==5)surface=vis;
 if(DEBUG_VIEW==6)surface=vec3(gridWeight(p),rough,metal);
 if(DEBUG_VIEW==11)surface=flux;
 if(DEBUG_VIEW==12)surface=gi.rgb*GI_GAIN;
 if(DEBUG_VIEW==13)surface=vec3(base.a);
 if(DEBUG_VIEW==14)surface=mediumKey(id);
 if(DEBUG_VIEW==8)surface=F0;
 if(DEBUG_VIEW==9||DEBUG_VIEW==10)surface=base.rgb;
 lit=vec4(max(surface,vec3(0.)),1.);
}
