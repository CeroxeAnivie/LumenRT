#ifndef LF_CONFIG
#define LF_CONFIG
#define RAY_STEPS 20 // [10 14 20 28 40]
#define LOCAL_SOURCES 2 // [1 2 3 4]
#define GI_RAYS 2 // [1 2 3 4]
#define REFLECT_STEPS 18 // [0 10 18 28 40]
#define GI_GAIN 1.00 // [0.50 0.75 1.00 1.25 1.50]
#define LAMP_GAIN 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define CLOUD_STEPS 10 // [0 6 10 14 20]
#define FOG_STEPS 6 // [0 3 4 6 10 14]
#define WAVE_HEIGHT 1.00 // [0.00 0.50 0.75 1.00 1.25 1.50]
#define WATER_CLARITY 1.00 // [0.55 0.75 1.00 1.25 1.50 2.00]
#define FOAM_GAIN 0.85 // [0.00 0.50 0.85 1.00 1.25 1.50]
#define WAKE
#define WATER_GEOMETRY
#define RAIN_FILM 1.00 // [0.00 0.50 1.00 1.50]
#define WIND 1.00 // [0.00 0.50 1.00 1.50]
#define BLOOM 0.14 // [0.00 0.06 0.10 0.14 0.20 0.30]
#define EXPOSURE 1.00 // [0.50 0.65 0.80 1.00 1.20 1.40 1.75 2.00]
#define COLOR_STYLE 0 // [0 1 2 3]
#define SHARPEN 0.20 // [0.00 0.10 0.20 0.35 0.50]
#define HISTORY 0.84 // [0.00 0.60 0.75 0.84 0.90 0.94]
#define LENS_BLUR 0.00 // [0.00 0.25 0.50 1.00 1.50]
#define MOTION_BLUR 0.00 // [0.00 0.15 0.30 0.45]
#define PARTICLE_LIGHTS 1 // [0 1 2]
#define PARTICLE_GLOW 1.00 // [0.00 0.50 0.75 1.00 1.25 1.50]
#define DEBUG_VIEW 0 // [0 1 2 3 4 5 6 7 8 9 10 11 12 13 14]
#define LAB_PBR
#define RELIEF_STEPS 8 // [0 4 8 12 16 24]
#define HAND_LIGHT
#define CAUSTICS
#define AURORA
#define ADAPT_EYE
#define CONTACT_SHADOWS
const int shadowMapResolution = 2048; // [1024 1536 2048 3072 4096]
const float shadowDistance = 112.0; // [64.0 80.0 112.0 144.0 192.0]
const float shadowDistanceRenderMul = 1.0;
const float voxelDistance = 50.0;
const float shadowIntervalSize = 2.0;
const float sunPathRotation = -32.0;
const float wetnessHalflife = 24.0;
const float drynessHalflife = 90.0;
const float centerDepthHalflife = 0.45;
#endif
