#pragma once
#include <cmath>
#include <optional>

namespace imu {
struct Vec3 {
    double x{}, y{}, z{};
    Vec3 operator+(Vec3 b) const noexcept;
    Vec3 operator-(Vec3 b) const noexcept;
    Vec3 operator*(double k) const noexcept;
    double dot(Vec3 b) const noexcept;
    Vec3 cross(Vec3 b) const noexcept;
    double norm() const noexcept;
    bool finite() const noexcept;
    std::optional<Vec3> unit() const noexcept;
};
struct Quaternion {
    double w{1}, x{}, y{}, z{};
    Quaternion operator*(Quaternion b) const noexcept;
    Quaternion conjugate() const noexcept;
    Quaternion normalized() const noexcept;
    Vec3 rotate(Vec3 v) const noexcept;
    static Quaternion fromRotationVector(Vec3 radians) noexcept;
};
struct Sample {
    Vec3 gyro; // rad/s, body frame
    Vec3 accel; // m/s^2, specific force; +Z when level
    std::optional<Vec3> magnetic; // body frame, arbitrary units
    double dt; // seconds
};
struct Config {
    double gravity{9.80665};
    double accelTolerance{0.20}; // fractional magnitude deviation
    double accelGain{2.0};
    double magneticGain{0.8};
    double biasGain{0.03};
    double maxBias{0.3}; // rad/s per axis
};
class Fusion {
public:
    explicit Fusion(Config config = {});
    bool update(const Sample& sample) noexcept;
    void reset() noexcept;
    Quaternion orientation() const noexcept { return q_; } // body to world
    Vec3 gyroBias() const noexcept { return bias_; }
private:
    Config config_;
    Quaternion q_{};
    Vec3 bias_{};
};
}
