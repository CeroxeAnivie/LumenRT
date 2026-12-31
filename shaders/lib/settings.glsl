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
#define STYLE_MIX 1.00 // [0.00 0.10 0.20 0.30 0.40 0.50 0.60 0.70 0.80 0.90 1.00]
#define WARMTH 0.00 // [-1.00 -0.90 -0.80 -0.70 -0.60 -0.50 -0.40 -0.30 -0.20 -0.10 0.00 0.10 0.20 0.30 0.40 0.50 0.60 0.70 0.80 0.90 1.00]
#define TINT_SHIFT 0.00 // [-1.00 -0.80 -0.60 -0.40 -0.20 0.00 0.20 0.40 0.60 0.80 1.00]
#define COLOR_SATURATION 1.00 // [0.00 0.25 0.50 0.60 0.70 0.80 0.85 0.90 0.95 1.00 1.05 1.10 1.15 1.20 1.30 1.40 1.50 1.75 2.00]
#define TONE_CONTRAST 1.00 // [0.60 0.70 0.80 0.85 0.90 0.95 1.00 1.05 1.10 1.15 1.20 1.30 1.40 1.50]
#define DISPLAY_GAMMA 2.20 // [1.60 1.70 1.80 1.90 2.00 2.10 2.20 2.30 2.40 2.50 2.60 2.70 2.80]
#define DARK_GAIN 1.00 // [0.25 0.40 0.50 0.60 0.70 0.80 0.90 1.00 1.10 1.20 1.30 1.40 1.50 1.75 2.00 2.50 3.00]
#define LIGHT_GAIN 1.00 // [0.25 0.40 0.50 0.60 0.70 0.80 0.90 1.00 1.10 1.20 1.30 1.40 1.50 1.75 2.00]
#define DARK_WARMTH 0.00 // [-1.00 -0.80 -0.60 -0.40 -0.20 0.00 0.20 0.40 0.60 0.80 1.00]
#define LIGHT_WARMTH 0.00 // [-1.00 -0.80 -0.60 -0.40 -0.20 0.00 0.20 0.40 0.60 0.80 1.00]
#define DARK_RED 1.00 // [0.50 0.60 0.70 0.80 0.85 0.90 0.95 1.00 1.05 1.10 1.15 1.20 1.30 1.40 1.50]
#define DARK_GREEN 1.00 // [0.50 0.60 0.70 0.80 0.85 0.90 0.95 1.00 1.05 1.10 1.15 1.20 1.30 1.40 1.50]
#define DARK_BLUE 1.00 // [0.50 0.60 0.70 0.80 0.85 0.90 0.95 1.00 1.05 1.10 1.15 1.20 1.30 1.40 1.50]
#define LIGHT_RED 1.00 // [0.50 0.60 0.70 0.80 0.85 0.90 0.95 1.00 1.05 1.10 1.15 1.20 1.30 1.40 1.50]
#define LIGHT_GREEN 1.00 // [0.50 0.60 0.70 0.80 0.85 0.90 0.95 1.00 1.05 1.10 1.15 1.20 1.30 1.40 1.50]
#define LIGHT_BLUE 1.00 // [0.50 0.60 0.70 0.80 0.85 0.90 0.95 1.00 1.05 1.10 1.15 1.20 1.30 1.40 1.50]
#define OUTPUT_BLACK 0.00 // [0.00 0.01 0.02 0.03 0.04 0.05 0.06 0.07 0.08 0.09 0.10 0.12 0.15 0.18 0.20 0.25]
#define OUTPUT_WHITE 1.00 // [0.50 0.55 0.60 0.65 0.70 0.75 0.80 0.85 0.90 0.92 0.94 0.96 0.98 1.00]
#define EYE_MIN 0.55 // [0.10 0.20 0.30 0.40 0.45 0.50 0.55 0.60 0.65 0.70 0.75 0.80 0.90 1.00]
#define EYE_MAX 0.00 // [0.00 1.00 1.25 1.50 1.75 2.00 2.12 2.50 2.68 3.00 3.36 3.50 4.00 4.50 5.00 6.00]
#define EYE_LIFT_RATE 1.42 // [0.25 0.50 0.75 1.00 1.25 1.42 1.75 2.00 2.50 3.00 4.00 6.00 8.00]
#define EYE_DROP_RATE 3.25 // [0.25 0.50 0.75 1.00 1.50 2.00 2.50 3.00 3.25 3.50 4.00 5.00 6.00 8.00]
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
