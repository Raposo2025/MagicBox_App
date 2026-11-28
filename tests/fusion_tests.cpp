#include "imu/fusion.hpp"
#include <cmath>
#include <cstdlib>
#include <iostream>
#include <limits>
namespace {
void check(bool ok,const char* message) {
    if (!ok) { std::cerr<<message<<"\n"; std::exit(1); }
}
double error(imu::Vec3 a,imu::Vec3 b) { return (a-b).norm(); }
}
int main() {
    using namespace imu;
    const double pi=std::acos(-1.0);
    check(error(Quaternion::fromRotationVector({0,0,pi/2}).rotate({1,0,0}),{0,1,0})<1e-9,"rotation");
    Fusion f;
    for(int i=0;i<1000;++i) check(f.update({{0,0,0},{0,0,9.80665},Vec3{1,0,0},0.01}),"stationary update");
    check(error(f.orientation().rotate({0,0,1}),{0,0,1})<1e-9,"stationary");
    check(!f.update({{0,0,0},{0,0,0},std::nullopt,0}),"reject zero dt");
    check(!f.update({{std::numeric_limits<double>::quiet_NaN(),0,0},{0,0,0},std::nullopt,0.01}),"reject NaN");
    Config c; c.accelGain=0; c.magneticGain=0; c.biasGain=0;
    Fusion gyro(c);
    for(int i=0;i<100;++i) check(gyro.update({{0,0,pi/2},{0,0,0},std::nullopt,0.01}),"gyro update");
    check(error(gyro.orientation().rotate({1,0,0}),{0,1,0})<1e-9,"gyro integration");
    f.reset();
    const auto tilted=Quaternion::fromRotationVector({0.4,0,0});
    for(int i=0;i<500;++i) check(f.update({{0,0,0},tilted.conjugate().rotate({0,0,9.80665}),std::nullopt,0.01}),"tilt update");
    check(error(f.orientation().conjugate().rotate({0,0,1}),tilted.conjugate().rotate({0,0,1}))<0.02,"tilt convergence");
    std::cout<<"All fusion tests passed\n";
}
