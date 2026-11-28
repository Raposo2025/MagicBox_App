#include "imu/parallax.hpp"
#include <cmath>
#include <stdexcept>

namespace imu::parallax {
namespace {
bool valid(Display d) noexcept {
    return std::isfinite(d.width) && d.width>0 &&
           std::isfinite(d.height) && d.height>0 &&
           std::isfinite(d.nearPlane) && d.nearPlane>0 &&
           std::isfinite(d.farPlane) && d.farPlane>d.nearPlane;
}
bool valid(Quaternion q) noexcept {
    const auto n=std::hypot(std::hypot(q.w,q.x),std::hypot(q.y,q.z));
    return std::isfinite(n)&&n>1e-12;
}
}
std::array<double,16> Frustum::projection() const noexcept {
    const double dx=right-left, dy=top-bottom, dz=farPlane-nearPlane;
    return {2*nearPlane/dx,0,0,0,
            0,2*nearPlane/dy,0,0,
            (right+left)/dx,(top+bottom)/dy,-(farPlane+nearPlane)/dz,-1,
            0,0,-2*farPlane*nearPlane/dz,0};
}
std::optional<Frustum> Camera::frustum() const noexcept {
    if (!valid(display)||!eye.finite()||eye.z<=display.nearPlane)
        return std::nullopt;
    const double k=display.nearPlane/eye.z;
    return Frustum{(-display.width/2-eye.x)*k,(display.width/2-eye.x)*k,
                   (-display.height/2-eye.y)*k,(display.height/2-eye.y)*k,
                   display.nearPlane,display.farPlane};
}
std::optional<Point2> Camera::project(Vec3 p) const noexcept {
    if (!frustum()||!p.finite()) return std::nullopt;
    const double depth=eye.z-p.z;
    if (depth<display.nearPlane||depth>display.farPlane) return std::nullopt;
    const double t=eye.z/depth;
    const Point2 projected{2*(eye.x+(p.x-eye.x)*t)/display.width,
                           2*(eye.y+(p.y-eye.y)*t)/display.height};
    if (!std::isfinite(projected.x)||!std::isfinite(projected.y))
        return std::nullopt;
    return projected;
}
std::array<double,16> Camera::view() const noexcept {
    return {1,0,0,0, 0,1,0,0, 0,0,1,0, -eye.x,-eye.y,-eye.z,1};
}
EyeTracker::EyeTracker(double distance,double timeConstant)
    :distance_(distance),tau_(timeConstant),eye_{0,0,distance} {
    if (!std::isfinite(distance)||distance<=0||
        !std::isfinite(timeConstant)||timeConstant<0)
        throw std::invalid_argument("invalid eye tracker configuration");
}
void EyeTracker::recenter(Quaternion orientation) {
    if (!valid(orientation)) throw std::invalid_argument("invalid orientation");
    reference_=orientation.normalized();
    eye_={0,0,distance_};
    ready_=true;
}
bool EyeTracker::update(Quaternion orientation,double dt) noexcept {
    if (!valid(orientation)||!std::isfinite(dt)||dt<=0||dt>0.1)
        return false;
    orientation=orientation.normalized();
    if (!ready_) { reference_=orientation; ready_=true; return true; }
    const auto relative=orientation.conjugate()*reference_;
    const Vec3 target=relative.rotate({0,0,distance_});
    if (!target.finite()||target.z<=distance_*0.1) return false;
    const double alpha=tau_==0?1:-std::expm1(-dt/tau_);
    eye_=eye_+(target-eye_)*alpha;
    return true;
}
std::array<Segment,12> box(Display d,double depth) {
    if (!valid(d)||!std::isfinite(depth)||depth<=0)
        throw std::invalid_argument("invalid box dimensions");
    const double x=d.width/2,y=d.height/2;
    const std::array<Vec3,8> v{{{-x,-y,0},{x,-y,0},{x,y,0},{-x,y,0},
                              {-x,-y,-depth},{x,-y,-depth},{x,y,-depth},{-x,y,-depth}}};
    std::array<Segment,12> edges{};
    for (std::size_t i=0;i<4;++i) {
        const auto j=(i+1)%4;
        edges[i]={v[i],v[j]};
        edges[i+4]={v[i+4],v[j+4]};
        edges[i+8]={v[i],v[i+4]};
    }
    return edges;
}
}
