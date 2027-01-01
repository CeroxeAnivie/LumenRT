#ifndef LF_FLUX
#define LF_FLUX
uniform sampler3D lfLightA, lfLightB;
vec3 fluxAt(vec3 p){
 vec3 uv=gridPoint(p)/vec3(GRID);
 return (frameCounter%2==0?textureLod(lfLightA,uv,0.):textureLod(lfLightB,uv,0.)).rgb*gridWeight(p)*LAMP_GAIN;
}
#endif
