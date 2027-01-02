#ifndef LF_TRANSMISSION
#define LF_TRANSMISSION
uniform sampler2D shadowtex0,shadowtex1,shadowcolor0;
// Both the surface and the radiance cache must see the same light through
// water. Alpha 1/2 marks unit transmittance, not coverage. Glass remains a
// surface filter. Shadow depth is orthographic; no camera near/far needed.
vec3 transmittedSun(vec3 s,out float blockedDepth){
 float front=textureLod(shadowtex0,s.xy,0.).r;
 blockedDepth=max(0.,s.z-front);
 if(s.z<=front)return vec3(1.);
 if(s.z>textureLod(shadowtex1,s.xy,0.).r)return vec3(0.);
 vec4 medium=textureLod(shadowcolor0,s.xy,0.);
 if(abs(medium.a-.5)>.08)return medium.rgb;
 float path=(s.z-front)*2./max(.00001,abs(shadowProjection[2].z));
 return .975*pow(max(medium.rgb,vec3(.001)),vec3(clamp(path,.035,40.)));
}
vec3 transmittedSun(vec3 s){float unused;return transmittedSun(s,unused);}
#endif
