#ifndef LF_FACES
#define LF_FACES
// Face numbers: +X -X +Y -Y +Z -Z. The normal at a grazing corner is the first crossed axis.
int faceOf(vec3 n){
 vec3 a=abs(n);int axis=a.x>=max(a.y,a.z)?0:(a.y>=a.z?1:2);
 return 2*axis+(n[axis]<0.?1:0);
}
vec3 faceNormal(int face){
 vec3 axis=face<2?vec3(1,0,0):(face<4?vec3(0,1,0):vec3(0,0,1));
 return (face&1)==0?axis:-axis;
}
ivec3 faceAt(ivec3 cell,int face){return cell+ivec3(0,0,GRID.z*face);}
#endif
