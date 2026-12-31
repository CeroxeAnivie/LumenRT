#ifndef LF_OPTICS
#define LF_OPTICS
// LabPBR 1.3: preserve the green byte verbatim through the G-buffer.
// Normal-incidence Fresnel computed from the n,k values at
// https://shaderlabs.org/wiki/LabPBR_Material_Standard . 238..254 are reserved.
vec3 materialF0(vec3 albedo,float code){
 int m=int(round(code*255.));
 if(m<230)return vec3(code);
 if(m>237)return sat(albedo);
 const vec3 eta[8]=vec3[8](vec3(2.9114,2.9497,2.5845),vec3(.18299,.42108,1.3734),vec3(1.3456,.96521,.61722),vec3(3.1071,3.1812,2.323),vec3(.27105,.67693,1.3164),vec3(1.91,1.83,1.44),vec3(2.3757,2.0847,1.8453),vec3(.15943,.14512,.13547));
 const vec3 ext[8]=vec3[8](vec3(3.0893,2.9318,2.767),vec3(3.4242,2.3459,1.7704),vec3(7.4746,6.3995,5.3031),vec3(3.3314,3.3291,3.135),vec3(3.6092,2.6248,2.2921),vec3(3.51,3.4,3.18),vec3(4.2655,3.7153,3.1365),vec3(3.9291,3.19,2.3808));
 vec3 n=eta[m-230],k=ext[m-230];
 return sat(albedo)*(1.-4.*n/((n+1.)*(n+1.)+k*k));
}
float metallic(float code){return step(229.5/255.,code);}
vec3 schlick(vec3 f0,float cosine){return f0+(1.-f0)*pow5(1.-sat(cosine));}
#endif
