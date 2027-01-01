#ifndef LF_SUN_SAMPLE
#define LF_SUN_SAMPLE
#include "/lib/transmission.glsl"
vec3 shadowSample(vec3 s){
 if(!inside(s.xy)||s.z<0.||s.z>1.)return vec3(1.);
 return transmittedSun(s);
}
#endif
