#ifndef LF_HYDRO
#define LF_HYDRO
// Player/vehicle displacement measured in the same camera-relative space as Iris terrain.
// Return displacement, foam; a stationary swimmer only has a close breathing ring.
vec2 wakeField(vec3 p){
#ifdef WAKE
 bool boat=isRiding&&vehicleInWater;
 if(!playerDisplacesWater()||isSpectator)return vec2(0.);
 vec3 q=p+(boat?relativeVehiclePosition:relativeEyePosition);
 float r2=dot(q.xz,q.xz);
 if(r2>(boat?144.:16.)||abs(q.y)>(boat?.8:2.2))return vec2(0.);
 vec2 v=(cameraPosition-previousCameraPosition).xz/max(frameTime,.004);
 float speed=length(v);if(speed>32.)return vec2(0.);
 float energy=smoothstep(.17,boat?5.:2.7,speed);
 float t=frameTimeCounter;
 if(!boat){
  float radius=sqrt(r2);
  float ring=exp(-radius*1.44)*(1.-smoothstep(3.,4.,radius));
  float crest=sin(radius*12.-t*6.);
  return vec2(crest*ring*(.1+energy)*.045,ring*energy*.42*smoothstep(.25,.92,crest));
 }
 if(energy<=0.)return vec2(0.);
 // Travel, not the bow, defines the downstream side when reversing or drifting.
 vec2 dir=v/speed;
 float tail=-dot(q.xz,dir);float side=abs(dot(q.xz,vec2(dir.y,-dir.x)));
 float axis=side-.57-.31*tail;
 if(tail<=-.75||abs(axis)>2.)return vec2(0.);
 float env=energy*smoothstep(-.75,.8,tail)*(1.-smoothstep(110.,144.,r2))*exp(-max(0.,tail)*.28-sq(axis)*3.);
 float crest=sin(11.*axis-t*3.7);
 return env*vec2(.062*crest,.69*smoothstep(-.18,.75,crest));
#endif
 return vec2(0.);
}
float waterLift(vec3 p){
#ifdef WATER_GEOMETRY
 vec2 w=(p+cameraPosition).xz;
 float t=frameTimeCounter;
 float a=sin(dot(w,vec2(.63,.31))-t*.93)+.48*sin(dot(w,vec2(-.27,1.26))-t*1.34);
 float lift=.016*a*(.80+rainStrength*.45+thunderStrength*.45);
 // Flatten the surface near the eye when crossing the water line. The game owns medium transitions.
 float safe=smoothstep(.07,.32,abs(p.y)+length(p.xz)*.19);
 return clamp((lift+wakeField(p).x)*WAVE_HEIGHT*safe,-.058,.058);
#else
 return 0.;
#endif
}
#endif
