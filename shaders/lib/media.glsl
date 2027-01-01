#ifndef LF_MEDIA
#define LF_MEDIA
// 6-bit material ABI. Water/lava level 0 is the source, levels 8..15 are falling.
bool isWater(int id){return id==1||id==26||id==27||(id>=32&&id<=46);}
bool isMelt(int id){return id==12||(id>=47&&id<=61);}
bool bubbles(int id){return id==26||id==27;}
bool potWater(int id){return id>=22&&id<=24;}
bool pot(int id){return potWater(id)||id==25||id==62;}
bool gel(int id){return id==28||id==29;}
bool clearSolid(int id){return id==2||id==3||id==63||gel(id);}
bool passing(int id){return isWater(id)||clearSolid(id)||id==4;}
int liquidLevel(int id){return id>=32&&id<=46?id-31:(id>=47&&id<=61?id-46:0);}
float liftScale(int id){return bubbles(id)?1.12:(liquidLevel(id)>=8?.14:(id==1?1.:.4));}
// Keep the iron rim, legs and bottom out of the content material. midY is measured in 1/64 blocks.
int contentId(int id,float midY,float up){
 if(!pot(id))return id;
 if(up<.92)return 0;
 float y=32.-midY;
 if(id==62)return min(abs(y-36.),min(abs(y-48.),abs(y-60.)))<1.1?62:0;
 float height=id==22?36.:(id==23?48.:60.);
 return abs(y-height)<1.1?id:0;
}
// Linear RGB extinction. The same coefficients are used by the eye, shadow and reflection rays.
vec3 waterExtinction(vec3 tintWater){
 float green=smoothstep(.45,1.6,tintWater.g/max(.001,tintWater.b));
 float warm=smoothstep(.21,.49,tintWater.g)*(1.-green);
 float peat=smoothstep(.085,.21,tintWater.r)*smoothstep(.6,1.15,tintWater.g/max(.001,tintWater.b));
 // Mild red absorption within wading depth. Do not pre-dye the riverbed
 // cyan before the sun and the camera have both traversed the water.
 vec3 k=mix(vec3(.192,.089,.068),vec3(.231,.099,.168),green);
 k=mix(k,vec3(.182,.071,.083),warm);
 return mix(k,vec3(.29,.225,.38),peat)/WATER_CLARITY;
}
vec3 paneTransmission(int id,vec3 c,float len){
 if(id==28)return exp(-vec3(.13,.65,2.1)*len);
 if(id==29)return exp(-vec3(.93,.18,1.14)*len);
 if(id==3||id==63)return exp(-vec3(.51,.27,.086)*len*(id==63?1.5:1.));
 float chroma=max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));
  vec3 perBlock=mix(vec3(.982),max(.04*vec3(1.),linearize(c)),mix(.09,.94,smoothstep(.05,.5,chroma)));
  return pow(perBlock,vec3(max(0.,len)));
}
vec3 mediumKey(int id){
 if(id==26)return vec3(.01,1.,.42);
 if(id==27)return vec3(.8,.01,.52);
 if(isWater(id))return vec3(.01,.18+.042*float(liquidLevel(id)),1.);
 if(isMelt(id))return vec3(1.,.026+.04*float(liquidLevel(id)),.01);
 if(potWater(id))return vec3(.012,.29*float(id-21),.52);
 if(id==25)return vec3(1.,.68,.01);
 if(id==62)return vec3(.96,.97,1.);
 if(id==21)return vec3(.37,.01,.004);
 if(id==28)return vec3(.85,.36,.014);
 if(id==29)return vec3(.21,.75,.044);
 if(id==3||id==63||id==30||id==31)return vec3(.36, .58,1.)*(id==63?.42:(id==3?.67:(id==30?.84:1.)));
 return vec3(.024);
}
#endif
