import 'dart:math' as math;

import 'protocol.dart';

/// Wheel encoder physical parameters synced to `protocol/hardware_v10_low.json` (v5.1 Rev Q).
class WheelOdometryConfig {
  final int ticksPerWheelRev;
  final double mmPerTick;
  final double trackWidthM;
  final double gyroHeadingWeight;
  final double arTranslationWeight;

  const WheelOdometryConfig({
    this.ticksPerWheelRev = 248,
    this.mmPerTick = 1.27,
    this.trackWidthM = 0.380,
    this.gyroHeadingWeight = 0.85,
    this.arTranslationWeight = 0.45,
  });

  double get metersPerTick => mmPerTick * 1e-3;
}

/// 2D local court-frame robot pose (+X forward at boot, +Y left, theta CCW rad).
class OdometryPose {
  final double xM;
  final double yM;
  final double thetaRad;

  const OdometryPose({
    this.xM = 0.0,
    this.yM = 0.0,
    this.thetaRad = 0.0,
  });

  @override
  String toString() =>
      'Pose(x=${xM.toStringAsFixed(3)}m, y=${yM.toStringAsFixed(3)}m, th=${(thetaRad * 180 / math.pi).toStringAsFixed(1)}deg)';
}

/// Single-step fused odometry increment produced from a 12-byte BLE TELEM packet.
class OdometryDelta {
  final double dxM;
  final double dyM;
  final double dThetaRad;
  final double linearDispM;
  final double speedMps;
  final bool valid;

  const OdometryDelta({
    this.dxM = 0.0,
    this.dyM = 0.0,
    this.dThetaRad = 0.0,
    this.linearDispM = 0.0,
    this.speedMps = 0.0,
    this.valid = false,
  });

  static const OdometryDelta zero = OdometryDelta();
}

/// Differential-drive Hall wheel odometry with optional CoreMotion gyro / Phase-2 ARKit VIO fusion.
///
/// - Day-1 MVP (+0.00 W phone heat): integrates 12-byte BLE TELEM `leftEncTicksDelta` &
///   `rightEncTicksDelta` with midpoint Runge-Kutta kinematics (and optional CoreMotion gyro yaw).
/// - Phase-2 (with 5015 blower): fuses optional ARKit VIO `(arDxM, arDyM, arDthRad)` to eliminate
///   Har-Tru clay wheel-slip drift while bounding AR spin jitter.
/// - Legacy V8/V9 (6/8-byte TELEM): degrades gracefully with `hasEncoderLock == false`.
class WheelOdometryFusion {
  final WheelOdometryConfig config;

  double _xM = 0.0;
  double _yM = 0.0;
  double _thetaRad = 0.0;
  double _totalDistanceM = 0.0;
  double _lastSpeedMps = 0.0;
  int _totalLeftTicks = 0;
  int _totalRightTicks = 0;
  bool _hasEncoderLock = false;

  WheelOdometryFusion({this.config = const WheelOdometryConfig()});

  OdometryPose get pose =>
      OdometryPose(xM: _xM, yM: _yM, thetaRad: _thetaRad);
  double get totalDistanceM => _totalDistanceM;
  double get lastSpeedMps => _lastSpeedMps;
  int get totalLeftTicks => _totalLeftTicks;
  int get totalRightTicks => _totalRightTicks;
  bool get hasEncoderLock => _hasEncoderLock;

  static double _wrapAngle(double rad) {
    if (!rad.isFinite) return 0.0;
    var a = rad.remainder(2.0 * math.pi);
    if (a > math.pi) a -= 2.0 * math.pi;
    if (a < -math.pi) a += 2.0 * math.pi;
    return a;
  }

  /// Integrates one telemetry packet (returns [OdometryDelta.zero] on legacy 6/8-byte packets).
  OdometryDelta integrateTelem(
    TelemPacket telem, {
    double? dtS,
    double? gyroDthRad,
    double? arDxM,
    double? arDyM,
    double? arDthRad,
  }) {
    if (!telem.hasEncoders) {
      return OdometryDelta.zero;
    }
    _hasEncoderLock = true;

    final lTicks = telem.leftEncTicksDelta!;
    final rTicks = telem.rightEncTicksDelta!;
    _totalLeftTicks += lTicks;
    _totalRightTicks += rTicks;

    final mPerTick = config.metersPerTick;
    final dlM = lTicks * mPerTick;
    final drM = rTicks * mPerTick;
    final dsWheel = 0.5 * (dlM + drM);
    final dthWheel = (drM - dlM) / config.trackWidthM;

    // Heading fusion: prefer ARKit VIO or CoreMotion gyro when available (zero clay-slip yaw drift)
    final extDth = arDthRad ?? gyroDthRad;
    final dth = extDth != null
        ? config.gyroHeadingWeight * extDth +
            (1.0 - config.gyroHeadingWeight) * dthWheel
        : dthWheel;

    // Midpoint RK2 world-frame translation from wheel encoders
    final thetaMid = _thetaRad + 0.5 * dth;
    final dxWheel = dsWheel * math.cos(thetaMid);
    final dyWheel = dsWheel * math.sin(thetaMid);

    // Optional Phase-2 ARKit VIO translation fusion (complementary blend)
    final double dx;
    final double dy;
    if (arDxM != null && arDyM != null) {
      final wAr = config.arTranslationWeight;
      dx = wAr * arDxM + (1.0 - wAr) * dxWheel;
      dy = wAr * arDyM + (1.0 - wAr) * dyWheel;
    } else {
      dx = dxWheel;
      dy = dyWheel;
    }

    _xM += dx;
    _yM += dy;
    _thetaRad = _wrapAngle(_thetaRad + dth);

    final stepDist = math.sqrt(dx * dx + dy * dy);
    _totalDistanceM += stepDist;
    final speedMps = (dtS != null && dtS > 1e-3 && dtS < 5.0)
        ? (dsWheel.abs() / dtS)
        : 0.0;
    _lastSpeedMps = speedMps;

    return OdometryDelta(
      dxM: dx,
      dyM: dy,
      dThetaRad: dth,
      linearDispM: dsWheel,
      speedMps: speedMps,
      valid: true,
    );
  }

  void reset() {
    _xM = 0.0;
    _yM = 0.0;
    _thetaRad = 0.0;
    _totalDistanceM = 0.0;
    _lastSpeedMps = 0.0;
    _totalLeftTicks = 0;
    _totalRightTicks = 0;
    _hasEncoderLock = false;
  }
}
