#pragma once
#ifdef __cplusplus
extern "C" {
#endif
typedef struct MBTilt {
    double gamma;
    double beta;
} MBTilt;

// Angles are in degrees; elapsed time is in seconds.
MBTilt MBSmoothTilt(MBTilt previous, MBTilt next, double elapsed);
#ifdef __cplusplus
}
#endif
