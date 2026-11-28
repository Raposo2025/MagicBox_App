#include "imu/parallax.hpp"
#include <cmath>
#include <iostream>
#include <stdexcept>
using namespace imu;
using namespace imu::parallax;
void check(bool condition,const char* message) {
    if (!condition) throw std::runtime_error(message);
}
bool close(double a,double b) { return std::abs(a-b)<1e-9; }
int main() {
    try {
        Camera c;
        c.eye={0.03,-0.02,0.35};
        auto corner=c.project({c.display.width/2,c.display.height/2,0});
        check(corner&&close(corner->x,1)&&close(corner->y,1),"screen anchor");
        auto center=c.project({0,0,0});
        check(center&&close(center->x,0)&&close(center->y,0),"screen centre");
        auto shallow=c.project({0,0,-0.05});
        auto deep=c.project({0,0,-0.20});
        check(shallow&&deep&&deep->x>shallow->x&&shallow->x>0,"depth parallax");
        auto f=c.frustum();
        check(f&&f->left<0&&f->right>0,"asymmetric frustum");
        auto m=f->projection();
        double x=-c.eye.x, y=-c.eye.y,z=-0.20-c.eye.z;
        check(close((m[0]*x+m[8]*z)/(-z),deep->x),"matrix X agreement");
        check(close((m[5]*y+m[9]*z)/(-z),deep->y),"matrix Y agreement");
        check(!c.project(c.eye),"reject point at eye");
        check(!c.project({0,0,-100}),"far clipping");
        EyeTracker tracker(0.35,0);
        tracker.recenter({});
        check(tracker.update(Quaternion::fromRotationVector({0,0.2,0}),0.01),"rotation");
        check(tracker.eye().x<0&&close(tracker.eye().norm(),0.35),"relative eye");
        auto before=tracker.eye();
        check(!tracker.update({},-1)&&close(before.x,tracker.eye().x),"invalid time");
        tracker.recenter({});
        check(close(tracker.eye().x,0),"recenter");
        EyeTracker a(0.35,0.045),b(0.35,0.045);
        a.recenter({}); b.recenter({});
        auto q=Quaternion::fromRotationVector({0,0.2,0});
        for(int i=0;i<10;++i) a.update(q,0.01);
        for(int i=0;i<5;++i) b.update(q,0.02);
        check(close(a.eye().x,b.eye().x),"sample-rate independence");
        auto edges=box(c.display,0.2);
        check(close(edges[4].a.z,-0.2)&&close(edges[8].a.z,0),"box geometry");
        c.eye.z=0;
        check(!c.frustum(),"invalid eye");
    } catch(const std::exception& e) {
        std::cerr<<e.what()<<'\n'; return 1;
    }
    return 0;
}
