#ifndef LF_MOLTEN
#define LF_MOLTEN
#include "/lib/media.glsl"
// Shader-space rough crust and incandescent seams follow the texture's own hot values.
// No UV translation: the resource pack retains its animated atlas frames and emissive mask.
void meltSurface(int id,vec3 w,vec3 face,bool mapped,inout vec3 color,inout vec3 n,inout float rough,inout float power){
 bool basin=id==25;float wall=1.-smoothstep(.28,.88,abs(face.y));
 int level=liquidLevel(id);
 float t=frameTimeCounter*(basin?.18:(level>=8?.86:(level>0?.46:.24)));
 float along=abs(face.x)>abs(face.z)?w.z:w.x;
 vec2 p=mix(w.xz,vec2(along,w.y*.69+t*1.17),wall);
 vec2 drift=vec2(.25,-.36)*t;
 float plate=lfNoise(p*1.33+drift);
 float crust=lfNoise(p*3.14-.37*drift+plate*.62);
 float heat=smoothstep(.018,.53,color.g+.09*color.r+.07*(plate-.5)+.05*(crust-.5));
 // Separate the moving colour texture from thermal power. Preserve authored
 // zero-emission texels, but compress abrupt hot-frame changes in the mask.
 float thermal=smoothstep(.18,.81,.66*plate+.34*crust);
 heat=mix(thermal,heat,.53);
 if(mapped&&power>.0)power=mix(.336+.084*thermal,power,.27)*smoothstep(.0,.075,power);
 if(!mapped)color=mix(vec3(.89,.228,.026),color,.67);
 // Broad cooling plates are weakest in a fast falling sheet. Use texture
 // heat to keep bright animated cracks alive even when a plate crosses them.
 float boundary=plate+.29*crust-.645;
 float seam=exp2(-sq(boundary*19.));
 float skin=smoothstep(.035,.265,abs(boundary))*(1.-.72*heat);
 skin*=basin?.36:mix(.97,.51,wall);
 if(!mapped){
  power=max(.03,power)*mix(.39,.81,heat)*(1.-.52*skin);
  rough=mix(.79,.36,heat)+.12*skin;
 }
 color*=mix(vec3(.68,.31,.21),vec3(1.12,1.16,1.21),heat);
 color*=1.-vec3(.75,.91,.90)*skin;
 color+=vec3(.16,.078,.014)*seam*(.27+.73*heat);
 vec3 slope=vec3(plate-.5,crust-.5,plate-crust);
 n=unit(n+(slope-dot(slope,n)*n)*(basin?.026:(.06+.06*wall)));
}
#endif
