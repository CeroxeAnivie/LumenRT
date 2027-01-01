#include "/lib/common.glsl"
#include "/lib/media.glsl"
layout(local_size_x=8,local_size_y=1,local_size_z=8) in;
const ivec3 workGroups=ivec3(24,16,24);
layout(rgba16f) uniform image3D lfWaveA,lfWaveB;
uniform usampler3D lfWaterContact,lfGrid;
vec4 prior(ivec3 i){
 if(frameCounter<3||any(lessThan(i,ivec3(0)))||any(greaterThanEqual(i,ivec3(192,16,192))))return vec4(0.);
 vec4 v=(frameCounter&1)==0?imageLoad(lfWaveB,i):imageLoad(lfWaveA,i);
 if(v.a!=1.||any(isnan(v))||any(isinf(v)))return vec4(0.);
 return v;
}
bool liquid(ivec3 p){return isWater(int((texelFetch(lfGrid,p,0).r>>18u)&63u));}
// One workgroup covers a single block. Cache the 8x8 field plus its halo.
shared vec4 waveTile[100];
shared uint contactTile[9];
shared uint wetTile;
float shore(int i,float center){
 vec4 neighbor=waveTile[i];
 // No normal flow at a bank. A dry neighbour mirrors the wet sample.
 return neighbor.a>.5?neighbor.x:center;
}
float bodyPressure(ivec2 local){
 // Only the current block and the three blocks facing this quadrant can contribute.
 ivec2 stepToEdge=ivec2(local.x<4?-1:1,local.y<4?-3:3);
 if((contactTile[4]|contactTile[4+stepToEdge.x]|contactTile[4+stepToEdge.y]|contactTile[4+stepToEdge.x+stepToEdge.y])==0u)return 0.;
 vec2 x=(vec2(local)+.5)*.5;
 float force=0.;
 for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
  ivec2 q=ivec2(floor(x))+ivec2(i,j);
  ivec2 offset=q>>2;
  uint bits=contactTile[4+offset.x+3*offset.y];
  if((bits&(1u<<uint((q.x&3)+4*(q.y&3))))==0u)continue;
  vec2 r=x-vec2(q)-.5;
  force+=exp(-1.38*dot(r,r));
 }
 return 1.-exp(-force*1.35);
}
void main(){
 ivec3 at=ivec3(gl_GlobalInvocationID);
 ivec3 c=ivec3(gl_WorkGroupID)+HALF_GRID-ivec3(12,8,12);
 vec4 result=vec4(0.);
#ifdef WAKE
 int lane=int(gl_LocalInvocationIndex);
 if(lane==0)wetTile=uint(liquid(c)&&!liquid(c+ivec3(0,1,0)));
 barrier();
 if(wetTile!=0u){
  ivec3 oldBase=(ivec3(gl_WorkGroupID)+ivec3(floor(cameraPosition)-floor(previousCameraPosition)))*ivec3(8,1,8);
  for(int k=lane;k<100;k+=64)waveTile[k]=prior(oldBase+ivec3(k%10-1,0,k/10-1));
  if(lane<9){
   ivec3 key=c-HALF_GRID+ivec3(24,16,24);
   contactTile[lane]=texelFetch(lfWaterContact,key+ivec3(lane%3-1,0,lane/3-1),0).r;
  }
 }
 barrier();
 if(wetTile!=0u){
   int k=11+(at.x&7)+10*(at.z&7);
   vec4 state=waveTile[k];
   float axial=shore(k+1,state.x)+shore(k-1,state.x)+shore(k+10,state.x)+shore(k-10,state.x);
   float diagonal=shore(k+11,state.x)+shore(k+9,state.x)+shore(k-9,state.x)+shore(k-11,state.x);
   float lap=(4.*axial+diagonal-20.*state.x)/6.;
   float push=bodyPressure(at.xz&7);
  vec3 p=(vec3(at)+.5)/vec3(8.,1.,8.)-vec3(12.,8.,12.)-fract(cameraPosition);
  if(!isSpectator&&playerDisplacesWater()){
    bool boat=isRiding&&vehicleInWater;
    vec3 delta=p+(boat?relativeVehiclePosition:relativeEyePosition);
    float d2=dot(delta.xz,delta.xz);
    if(abs(delta.y)<(boat?1.:2.)&&d2<(boat?1.44:.16)){
     if(boat){
      vec2 face=vehicleLookVector.xz;
      float along=dot(delta.xz,face);
      // Elliptical hull, with a bounded fallback if the horizontal heading vanishes.
      d2=max(0.,d2-.75*along*along/max(dot(face,face),.0001));
     }
     push=max(push,1.-smoothstep(.0144,boat?.36:.1444,d2));
    }
  }
  float dt=clamp(frameTime*9.,.01,.58);
    float pressure=push-state.z;
    // Inject motion into the world-anchored field, so the old wake remains
    // on its original heading after a turn. Static hulls add no new energy.
    float impulse=.023;
    if(abs(pressure)>.001&&isRiding&&vehicleInWater&&!isSpectator){
     vec2 hull=p.xz+relativeVehiclePosition.xz;
     if(dot(hull,hull)<2.25){
      float speed=length((cameraPosition-previousCameraPosition).xz)/max(.004,frameTime);
      impulse+=.016*smoothstep(.35,5.,speed)*(1.-smoothstep(14.,28.,speed));
     }
    }
    float velocity=state.y*exp(-dt*.19)+dt*(lap-.006*state.x)-pressure*impulse;
  float h=clamp(state.x+dt*velocity,-.08,.08);
  result=vec4(h,clamp(velocity,-.12,.12),push,1.);
 }
#endif
 if((frameCounter&1)==0)imageStore(lfWaveA,at,result);else imageStore(lfWaveB,at,result);
}
