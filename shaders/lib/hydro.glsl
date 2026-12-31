#ifndef LF_HYDRO
#define LF_HYDRO
// Player/vehicle displacement measured in the same camera-relative space as Iris terrain.
// Return displacement, foam; a stationary swimmer only has a close breathing ring.
vec2 wakeField(vec3 p){
#ifdef WAKE
 bool boat=isRiding&&vehicleInWater;
 if((!boat&&!feetInWater&&!inSwimmingAnimation)||isSpectator)return vec2(0.);
 vec3 q=p+(boat?relativeVehiclePosition:relativeEyePosition);
 float radius=length(q.xz);
 if(radius>12.||abs(q.y)>(boat?.8:2.2))return vec2(0.);
 vec2 v=(cameraPosition-previousCameraPosition).xz/max(frameTime,.004);
 float speed=length(v);if(speed>32.)return vec2(0.);
 float energy=smoothstep(.17,boat?5.:2.7,speed);
 float t=frameTimeCounter;
 if(!boat){
  float ring=exp(-radius*1.44)*(.1+energy);
  return vec2(sin(radius*12.-t*6.)*ring*.045,ring*.32);
 }
 vec2 face=vehicleLookVector.xz/max(.001,length(vehicleLookVector.xz));
 vec2 dir=mix(face,v/max(speed,.001),.29);
 float tail=-dot(q.xz,dir);float side=abs(dot(q.xz,vec2(dir.y,-dir.x)));
 float axis=side-.57-.31*tail;
 float env=energy*smoothstep(-.75,.8,tail)*exp(-max(0.,tail)*.28)*exp(-sq(axis)*3.);
 return env*vec2(.062*sin(11.*axis-t*3.7),.69);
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
