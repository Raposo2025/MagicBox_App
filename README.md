# IMU Fusion Engine

A portable C++17 reference implementation of quaternion-based attitude estimation, with a deterministic simulated IMU and no third-party dependencies. AI-assisted prototype; review and validate before production use.

## Build and run

```sh
cmake -S . -B build
cmake --build build
ctest --test-dir build --output-on-failure
./build/imu_demo
```

The filter integrates body-frame angular velocity and corrects orientation using gravity and horizontal magnetic heading. Accelerometer correction is gated by measured magnitude; gyroscope bias is estimated with bounded integral feedback. The quaternion maps body coordinates to world coordinates (+Z up, +X magnetic north). Gyroscope inputs use rad/s and sample intervals use seconds. No magnetometer means yaw is unobservable and can drift. Magnetic distortion, linear acceleration, and sensor calibration require additional handling for real hardware.

The original iOS application, including its separate motion filter and Xcode project, is preserved in `iPhone/`. Open `iPhone/MagicBox.xcodeproj` to build it separately. The portable library does not depend on iOS.

## Layout

- `include/imu/`: public vector, quaternion and fusion API
- `src/`: implementation
- `examples/`: seeded sensor simulation
- `tests/`: deterministic numerical checks
- `iPhone/`: original iOS application

This is an educational complementary-filter implementation, not an EKF or a production-certified navigation system.
