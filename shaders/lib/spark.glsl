#ifndef LF_SPARK
#define LF_SPARK
const ivec3 SPARK_SIZE=ivec3(48,32,48);
vec3 sparkCoord(vec3 p){return p+fract(cameraPosition)+vec3(SPARK_SIZE/2);}
bool sparkInside(ivec3 c){return all(greaterThanEqual(c,ivec3(0)))&&all(lessThan(c,SPARK_SIZE));}
// Eight-bit priority plus hue. Max, not sum: one giant billboard cannot inject energy per pixel.
uint sparkWord(vec3 color,float power){
 vec3 hue=color/max(.0001,max(color.r,max(color.g,color.b)));
 uvec3 u=uvec3(round(sat(hue)*255.));
 return (uint(round(sat(power)*255.))<<24u)|(u.r<<16u)|(u.g<<8u)|u.b;
}
vec3 sparkValue(uint w){
 return vec3((w>>16u)&255u,(w>>8u)&255u,w&255u)*(float(w>>24u)/65025.);
}
#endif
