#include "MotionFilter.h"
#include <algorithm>
#include <cmath>

namespace {
constexpr double kTimeConstant = 0.045;
double wrap(double angle) noexcept {
    const double value = std::fmod(angle, 360.0);
    return value > 180.0 ? value - 360.0 :
           value < -180.0 ? value + 360.0 : value;
}
double interpolate(double previous, double next, double alpha) noexcept {
    return wrap(previous + alpha * wrap(next - previous));
}
}

extern "C" MBTilt MBSmoothTilt(MBTilt previous, MBTilt next, double elapsed) {
    const double alpha = -std::expm1(-std::max(0.0, elapsed) / kTimeConstant);
    return {interpolate(previous.gamma, next.gamma, alpha),
            interpolate(previous.beta, next.beta, alpha)};
}
