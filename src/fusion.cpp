#include "imu/fusion.hpp"
#include <algorithm>
#include <stdexcept>

namespace imu {
Vec3 Vec3::operator+(Vec3 b) const noexcept { return {x+b.x,y+b.y,z+b.z}; }
Vec3 Vec3::operator-(Vec3 b) const noexcept { return {x-b.x,y-b.y,z-b.z}; }
Vec3 Vec3::operator*(double k) const noexcept { return {x*k,y*k,z*k}; }
double Vec3::dot(Vec3 b) const noexcept { return x*b.x+y*b.y+z*b.z; }
Vec3 Vec3::cross(Vec3 b) const noexcept { return {y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x}; }
double Vec3::norm() const noexcept { return std::hypot(x,y,z); }
bool Vec3::finite() const noexcept { return std::isfinite(x)&&std::isfinite(y)&&std::isfinite(z); }
std::optional<Vec3> Vec3::unit() const noexcept {
    const auto n=norm();
    if (!std::isfinite(n)||n<1e-12) return std::nullopt;
    return *this*(1/n);
}
Quaternion Quaternion::operator*(Quaternion b) const noexcept {
    return {w*b.w-x*b.x-y*b.y-z*b.z,
        w*b.x+x*b.w+y*b.z-z*b.y,
        w*b.y-x*b.z+y*b.w+z*b.x,
        w*b.z+x*b.y-y*b.x+z*b.w};
}
Quaternion Quaternion::conjugate() const noexcept { return {w,-x,-y,-z}; }
Quaternion Quaternion::normalized() const noexcept {
    const double n=std::hypot(std::hypot(w,x),std::hypot(y,z));
    if (!std::isfinite(n)||n<1e-12) return {};
    return {w/n,x/n,y/n,z/n};
}
Vec3 Quaternion::rotate(Vec3 v) const noexcept {
    auto r=(*this)*Quaternion{0,v.x,v.y,v.z}*conjugate();
    return {r.x,r.y,r.z};
}
Quaternion Quaternion::fromRotationVector(Vec3 v) noexcept {
    const double theta=v.norm();
    if (theta<1e-8) return Quaternion{1,v.x/2,v.y/2,v.z/2}.normalized();
    const double s=std::sin(theta/2)/theta;
    return {std::cos(theta/2),v.x*s,v.y*s,v.z*s};
}
Fusion::Fusion(Config c):config_(c) {
    const double values[]={c.gravity,c.accelTolerance,c.accelGain,c.magneticGain,c.biasGain,c.maxBias};
    for (double v:values) if (!std::isfinite(v)||v<0) throw std::invalid_argument("invalid fusion configuration");
    if (c.gravity<=0) throw std::invalid_argument("gravity must be positive");
}
void Fusion::reset() noexcept { q_={}; bias_={}; }
bool Fusion::update(const Sample& s) noexcept {
    if (!s.gyro.finite()||!std::isfinite(s.dt)||s.dt<=0||s.dt>0.1||s.gyro.norm()>1000) return false;
    const Vec3 up=q_.conjugate().rotate({0,0,1});
    Vec3 correction{};
    if (s.accel.finite()&&std::abs(s.accel.norm()-config_.gravity)<=config_.gravity*config_.accelTolerance) {
        if (auto a=s.accel.unit()) correction=correction+a->cross(up)*config_.accelGain;
    }
    // Compare horizontal magnetic heading with world +X. Reject vertical-only observations.
    if (s.magnetic&&s.magnetic->finite()) {
        if (auto m=s.magnetic->unit()) {
            auto horizontal=(*m-up*m->dot(up)).unit();
            const Vec3 north=q_.conjugate().rotate({1,0,0});
            if (horizontal) correction=correction+up*(horizontal->cross(north).dot(up)*config_.magneticGain);
        }
    }
    const Vec3 proposed=bias_-correction*(config_.biasGain*s.dt);
    const double b=config_.maxBias;
    const Vec3 newBias{std::clamp(proposed.x,-b,b),std::clamp(proposed.y,-b,b),std::clamp(proposed.z,-b,b)};
    const Vec3 delta=(s.gyro-newBias+correction)*s.dt;
    if (!delta.finite()||!std::isfinite(delta.norm())) return false;
    q_=(q_*Quaternion::fromRotationVector(delta)).normalized();
    bias_=newBias;
    return true;
}
}
