#include "imu/fusion.hpp"
#include <iostream>
#include <iomanip>
#include <random>
int main() {
    imu::Fusion filter;
    std::mt19937 rng(42);
    std::normal_distribution<double> noise(0,0.003);
    imu::Quaternion truth;
    constexpr double dt=0.005;
    constexpr double rate=0.4;
    for(int i=0;i<2000;++i) {
        const auto inv=truth.conjugate();
        if (!filter.update({{noise(rng),noise(rng),rate+0.02+noise(rng)},
            inv.rotate({0,0,9.80665}),inv.rotate({1,0,0}),dt})) return 1;
        truth=(truth*imu::Quaternion::fromRotationVector({0,0,rate*dt})).normalized();
        if ((i+1)%200==0) {
            auto q=filter.orientation();
            std::cout<<std::fixed<<std::setprecision(4)<<(i+1)*dt
                <<" s: q=("<<q.w<<","<<q.x<<","<<q.y<<","<<q.z<<")\n";
        }
    }
}
