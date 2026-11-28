#pragma once
#include "imu/fusion.hpp"
#include <array>
#include <optional>

namespace imu::parallax {
// All distances are in metres. Screen is XY at Z=0, viewer at Z>0.
// Virtual objects behind the display have negative Z.
struct Display {
    double width{0.070}, height{0.150};
    double nearPlane{0.01}, farPlane{10.0};
};
struct Point2 { double x{}, y{}; };
struct Frustum {
    double left{}, right{}, bottom{}, top{}, nearPlane{}, farPlane{};
    // Column-major OpenGL-style projection matrix.
    std::array<double,16> projection() const noexcept;
};
struct Camera {
    Display display{};
    Vec3 eye{0,0,0.35};
    std::optional<Frustum> frustum() const noexcept;
    // NDC coordinates: visible screen lies in [-1,1] on each axis.
    std::optional<Point2> project(Vec3 point) const noexcept;
    std::array<double,16> view() const noexcept;
};
// Estimate eye position relative to a phone rotating about its centre.
// Assumes the viewer stays fixed in world space; not actual head tracking.
class EyeTracker {
public:
    explicit EyeTracker(double distance=0.35, double timeConstant=0.045);
    void recenter(Quaternion orientation);
    bool update(Quaternion orientation, double dt) noexcept;
    Vec3 eye() const noexcept { return eye_; }
private:
    double distance_, tau_;
    Quaternion reference_{};
    Vec3 eye_{};
    bool ready_{false};
};
// Generate a wireframe box behind the screen, with front face on the display.
struct Segment { Vec3 a,b; };
std::array<Segment,12> box(Display display, double depth);
}
