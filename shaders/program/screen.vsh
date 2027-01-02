#include "/lib/settings.glsl"
out vec2 uv;
void main(){
 uv=gl_MultiTexCoord0.xy;
 gl_Position=gl_ModelViewProjectionMatrix*gl_Vertex;
 #if SCENE_SCALE < 100 && !defined(LF_OUTPUT)
 // Leave a border for neighbourhood and bloom taps. Avoid changing the
 // shadow projection, world-space caches or the swapchain dimensions.
 float extent=min(1.,sceneScale+.035);
 gl_Position.xy*=extent;
 uv=(uv-.5)*extent+.5;
 #endif
}
