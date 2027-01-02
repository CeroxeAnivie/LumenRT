#ifndef LF_MATERIAL
#define LF_MATERIAL
#include "/lib/media.glsl"
vec3 lampColor(int id){
 if(id==11)return vec3(.085,.64,1.);
 if(isMelt(id)||id==25)return vec3(1.,.174,.018);
 if(id==21)return vec3(1.,.085,.009);
 if(id==13)return vec3(.64,.91,1.);
 if(id==14)return vec3(1.,.67,.29);
 if(id==15)return vec3(1.,.028,.008);
 if(id==16)return vec3(.54,.075,1.);
 if(id==17)return vec3(.33,1.,.51);
 return vec3(1.,.39,.098);
}
// Iris 1.6 submits only the three signed midpoint bytes. The default
// fourth component of a vec4 vertex attribute is 1, not emission.
float blockEmission(int model,int id,float vertexLevel){
 #if defined(IRIS_FEATURE_BLOCK_EMISSION_ATTRIBUTE) || !defined(MC_VERSION)
  return sat(vertexLevel/15.);
 #else
  if(isMelt(id)||id==25)return 1.;
  if(id==10)return model==138?14./15.:1.;
  if(id==11)return 10./15.;
  if(id==13)return model==77?6./15.:1.;
  if(id==14)return model==78?13./15.:1.;
  if(id==15)return 7./15.;
  if(id==16)return .68;
  if(id==17)return .8;
  if(id==21)return .2;
  return 0.;
 #endif
}
float glowLevel(int id,float e){
 if(id==16)return max(e,.38);
 if(id==15&&e<.01)return .0;
 return e;
}
float baseRough(int id){
 if(isWater(id)||potWater(id))return .06;if(id==2)return .08;if(id==3)return .22;
 if(id==63)return .34;if(id==28)return .145;if(id==29)return .26;
 if(id==30)return .4;if(id==31)return .19;if(id==62)return .96;
 if(id==4||id==5)return .62;if(id==7)return .265;if(id==8)return .48;
 if(id==9)return .345;if(isMelt(id)||id==25)return .46;return .83;
}
vec3 motionOffset(int id,vec3 w,vec3 mid){
 if((id!=4&&id!=5)||WIND<.01)return vec3(0.);
 // Subpixel motion through a cutout turns into alternating sky and leaf
 // samples. Use the same fade in the colour and shadow vertex passes.
 vec3 delta=w-cameraPosition;
 float windWeight=1.-smoothstep(16.*16.,56.*56.,dot(delta,delta));
 if(windWeight<=0.)return vec3(0.);
 float t=frameTimeCounter*(1.+.52*rainStrength);
 float p=dot(w.xz,vec2(.38,.19))+.21*w.y;
  float strength=(id==5?.104*sat(.5-mid.y):.034)*WIND*(1.+rainStrength)*windWeight;
 float gust=.62+.32*sin(p*.32+t*.75);
 return strength*gust*vec3(sin(t*2.17+p)+.53*sin(t*3.5+p*1.85),.14*sin(p+t),.65*cos(t*1.82+p));
}
// One word per cell. Priority, emission, family, tint. Highest priority wins without a data race.
uint encodeVoxel(int id,float e,vec3 tint){
 uint rank=e>.0?7u:(isWater(id)?1u:(clearSolid(id)?2u:(id==4?3u:5u)));
 uvec3 rgb=uvec3(round(sat(tint)*31.));
 return (rank<<29u)|(uint(round(e*31.))<<24u)|(uint(id&63)<<18u)|(rgb.r<<10u)|(rgb.g<<5u)|rgb.b;
}
int voxelId(uint data){return int((data>>18u)&63u);}
// Shared by visibility, incoming radiance and specular source projection.
// xyz is half size, w is displacement from the cell centre along Y.
vec4 emitterBox(uint data){
 int id=voxelId(data);uint shape=(data>>16u)&3u;
 if(id==10||id==11){
  if(shape==2u)return vec4(.071,.132,.071,.122);
  if(shape==3u)return vec4(.398,.218,.398,-.134);
  return vec4(.194,.224,.194,shape==1u?.152:-.203);
 }
 if(id==15)return vec4(.083,.137,.083,.125);
 if(isMelt(id)||id==25)return vec4(.448,.072,.448,.319);
 if(id==16)return vec4(.31,.45,.31,.0);
 return vec4(.426,.426,.426,0.);
}
float voxelPower(uint data){return float((data>>24u)&31u)/31.;}
vec3 voxelTint(uint data){return vec3((data>>10u)&31u,(data>>5u)&31u,data&31u)/31.;}
vec3 voxelEmission(uint bits){
 float e=voxelPower(bits);
 if((bits&0x8000u)!=0u)return linearize(voxelTint(bits))*e;
 return lampColor(voxelId(bits))*e*e;
}
#endif
