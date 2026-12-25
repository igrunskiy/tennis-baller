import 'dart:math' as math;

const double _deg2Rad = math.pi / 180.0;
const double _rad2Deg = 180.0 / math.pi;

/// Physical camera mount parameters (sourced from protocol/tennisbot_spec.json).
class CameraPose {
  final double mountHeightM;
  final double nominalPitchDownDeg;
  final double pitchToleranceDeg;
  final double hfovDeg;
  final double vfovDeg;
  final double intakeForwardOffsetM;
  final double rampLipForwardOffsetM;
  final double intakeLateralOffsetM;
  final double funnelHalfWidthM;
  final double wallWiperHalfWidthM;

  /// Compact mount preset (`0.30 m` height / `21°` down-tilt, centered lens).
  /// For the canonical TennisBot V8.8 Zero-Blindspot CAD geometry
  /// (`0.439 m / 15° / +0.052 m`), use [CameraPose.v88].
  const CameraPose({
    this.mountHeightM = 0.30,
    this.nominalPitchDownDeg = 21.0,
    this.pitchToleranceDeg = 3.0,
    this.hfovDeg = 106.0,
    this.vfovDeg = 86.0,
    this.intakeForwardOffsetM = 0.178,
    this.rampLipForwardOffsetM = 0.055,
    this.intakeLateralOffsetM = 0.0,
    this.funnelHalfWidthM = 0.206,
    this.wallWiperHalfWidthM = 0.206,
  });

  /// Canonical TennisBot V8.8 Zero-Blindspot CAD camera pose (tools/check_cad_v88.py):
  /// LandscapeRight 0.5x lens at CAD (143.8, +52.0, 438.6) mm @ -15.0 deg (0.000 mm coaxial detent).
  /// Sign convention: CAD left-positive Y = +52.0 mm places the lens left of robot centerline,
  /// which corresponds to +0.052 m right-positive intake offset in the camera frame.
  /// Uniform-52 mm wide ski spans 412 mm (±0.206 m); ramp lip sits at X_cad = 199.2 mm (+0.055 m).
  const CameraPose.v88({
    this.mountHeightM = 0.439,
    this.nominalPitchDownDeg = 15.0,
    this.pitchToleranceDeg = 3.0,
    this.hfovDeg = 106.0,
    this.vfovDeg = 86.0,
    this.intakeForwardOffsetM = 0.178,
    this.rampLipForwardOffsetM = 0.055,
    this.intakeLateralOffsetM = 0.052,
    this.funnelHalfWidthM = 0.206,
    this.wallWiperHalfWidthM = 0.206,
  });

  /// Next-generation TennisBot V9-Compact-Peak (ExoRail-19, 59° intake, No-Lift) CAD camera pose
  /// (sourced from protocol/hardware_v9_apex_peak.json v2.2):
  /// Centered lens at CAD (144.1, 0.0, 451.7) mm @ -15.0 deg, ±0.198 m closed-loop HDPE bow,
  /// intake_forward_offset_m = 0.1175 m, ramp_lip_forward_offset_m = 0.0425 m, lateral = 0.000 m.
  const CameraPose.v9ApexPeak({
    this.mountHeightM = 0.4517,
    this.nominalPitchDownDeg = 15.0,
    this.pitchToleranceDeg = 3.0,
    this.hfovDeg = 106.0,
    this.vfovDeg = 86.0,
    this.intakeForwardOffsetM = 0.1175,
    this.rampLipForwardOffsetM = 0.0425,
    this.intakeLateralOffsetM = 0.0,
    this.funnelHalfWidthM = 0.198,
    this.wallWiperHalfWidthM = 0.198,
  });

  /// TennisBot V10-Low-Fixed v5.1 (Rev O, Dual Pro PASS — 27.0 deg stepped T-tongue neck arm,
  /// decoupled dual-rod net glide arch, 35 mm deep-shade retention-hardened cradle, 220 mm 30-ball bin)
  /// CAD camera pose (sourced from protocol/hardware_v10_low.json v5.1):
  /// Landscape rear 0.5x lens at CAD (179.8, +54.0, 454.4) mm @ -27.0 deg (86 deg VFOV),
  /// intake_forward_offset_m = 0.010 m, ramp_lip_forward_offset_m = 0.005 m,
  /// intake_lateral_offset_m = +0.054 m (CAD left-positive +54 mm -> +0.054 m right-positive in camera frame).
  const CameraPose.v10Low({
    this.mountHeightM = 0.476,
    this.nominalPitchDownDeg = 27.0,
    this.pitchToleranceDeg = 3.0,
    this.hfovDeg = 106.0,
    this.vfovDeg = 86.0,
    this.intakeForwardOffsetM = 0.010,
    this.rampLipForwardOffsetM = 0.005,
    this.intakeLateralOffsetM = 0.054,
    this.funnelHalfWidthM = 0.203,
    this.wallWiperHalfWidthM = 0.213,
  });

  /// Legacy TennisBot V8.7-W CAD camera pose (kept for backward compatibility):
  /// LandscapeRight 0.5x lens at CAD (143.8, +52.0, 437.3) mm @ -15.0 deg, ±0.202 m ski.
  const CameraPose.v87w({
    this.mountHeightM = 0.437,
    this.nominalPitchDownDeg = 15.0,
    this.pitchToleranceDeg = 3.0,
    this.hfovDeg = 106.0,
    this.vfovDeg = 86.0,
    this.intakeForwardOffsetM = 0.178,
    this.rampLipForwardOffsetM = 0.062,
    this.intakeLateralOffsetM = 0.052,
    this.funnelHalfWidthM = 0.202,
    this.wallWiperHalfWidthM = 0.202,
  });

  double get tanHalfHfov => math.tan(0.5 * hfovDeg * _deg2Rad);
  double get tanHalfVfov => math.tan(0.5 * vfovDeg * _deg2Rad);
}

/// Per-frame phone attitude from CoreMotion / Android IMU.
/// [pitchDownDeg] is positive when camera tilts downward toward the court.
/// [rollDeg] is positive when right side of landscape phone tilts downward.
class ImuAttitude {
  final double pitchDownDeg;
  final double rollDeg;

  const ImuAttitude({required this.pitchDownDeg, this.rollDeg = 0.0});

  bool isWithinTolerance(CameraPose pose) {
    return (pitchDownDeg - pose.nominalPitchDownDeg).abs() <=
            pose.pitchToleranceDeg &&
        rollDeg.abs() <= 5.0;
  }
}

/// Ground-plane projection relative to the robot's intake mouth (in metres).
class GroundPoint {
  /// Forward distance ahead of the intake mouth (m). Can be negative if behind nose.
  final double forwardFromIntakeM;

  /// Forward distance ahead of the camera foot (m).
  final double forwardFromCameraM;

  /// Lateral offset (+ right, - left) in metres.
  final double lateralM;

  /// Horizontal bearing angle in radians (+ right, - left).
  final double bearingRad;

  const GroundPoint({
    required this.forwardFromIntakeM,
    required this.forwardFromCameraM,
    required this.lateralM,
    required this.bearingRad,
  });

  double get distanceFromIntakeM => math.sqrt(
      forwardFromIntakeM * forwardFromIntakeM + lateralM * lateralM);
}

/// Normalized rectangle (0..1) for horizon-strip far-field tiling.
class NormRect {
  final double left;
  final double top;
  final double width;
  final double height;

  const NormRect(this.left, this.top, this.width, this.height);
}

/// Pinhole + IMU geometry helpers (R1, R2).
class CourtGeometry {
  final CameraPose pose;

  const CourtGeometry(this.pose);

  /// Normalized vertical coordinate `y` (0 = top, 1 = bottom) of the court
  /// horizon at horizontal normalized position `x` (0..1), accounting for
  /// per-frame IMU pitch and roll.
  double horizonY(ImuAttitude imu, {double x = 0.5}) {
    if (!imu.pitchDownDeg.isFinite || !imu.rollDeg.isFinite || !x.isFinite) {
      return 0.5;
    }
    final pitchRad = imu.pitchDownDeg * _deg2Rad;
    final rollRad = imu.rollDeg * _deg2Rad;
    // Centerline horizon: ray at +pitchRad above optical axis.
    final centerY = 0.5 - (math.tan(pitchRad) / (2.0 * pose.tanHalfVfov));
    // Roll tilts the horizon line across the frame.
    final aspect = pose.tanHalfHfov / pose.tanHalfVfov;
    final dx = (x - 0.5) * aspect;
    final rolledY = centerY + dx * math.tan(rollRad);
    if (!rolledY.isFinite) return 0.5;
    return rolledY.clamp(0.0, 1.0);
  }

  /// True if a detection's bottom point sits above the horizon (e.g., adjacent court
  /// through fence or sky), with a small angular margin in normalized Y.
  bool isAboveHorizon(double cx, double bottomY, ImuAttitude imu,
      {double marginNorm = 0.015}) {
    if (!cx.isFinite || !bottomY.isFinite) return true;
    return bottomY < horizonY(imu, x: cx) + marginNorm;
  }

  /// Projects a ground-contact pixel (`cx`, `bottomY` in 0..1) onto the flat
  /// court plane (z = 0). Returns null if the ray points at or above the horizon.
  GroundPoint? projectToGround(double cx, double bottomY, ImuAttitude imu) {
    if (!cx.isFinite ||
        !bottomY.isFinite ||
        !imu.pitchDownDeg.isFinite ||
        !imu.rollDeg.isFinite) {
      return null;
    }
    final u = (cx - 0.5) * 2.0 * pose.tanHalfHfov;
    final v = (bottomY - 0.5) * 2.0 * pose.tanHalfVfov; // +v is downward in image

    // Undo roll around optical axis.
    final rollRad = imu.rollDeg * _deg2Rad;
    final cosR = math.cos(rollRad);
    final sinR = math.sin(rollRad);
    final uUnrolled = u * cosR + v * sinR;
    final vUnrolled = -u * sinR + v * cosR;

    // Angle below optical axis, plus camera pitch-down.
    final rayDownFromAxis = math.atan(vUnrolled);
    final depressionRad = imu.pitchDownDeg * _deg2Rad + rayDownFromAxis;
    if (!depressionRad.isFinite || depressionRad <= 0.015) {
      // ~0.86 deg below horizon -> effectively at infinity / above horizon.
      return null;
    }

    final forwardCam = pose.mountHeightM / math.tan(depressionRad);
    if (!forwardCam.isFinite || forwardCam <= 0.0) return null;
    final forwardIntake = forwardCam - pose.intakeForwardOffsetM;
    final lateral = forwardCam * uUnrolled - pose.intakeLateralOffsetM;
    if (!lateral.isFinite) return null;
    final bearing = math.atan2(lateral, math.max(0.05, forwardCam));

    return GroundPoint(
      forwardFromIntakeM: forwardIntake,
      forwardFromCameraM: forwardCam,
      lateralM: lateral,
      bearingRad: bearing,
    );
  }

  /// Computes [tileCount] horizontal strip tiles centered just below the IMU
  /// horizon to give full-res (~10 px @ 5 m) far-ball detection (ADR-0006).
  List<NormRect> computeFarStripTiles(
    ImuAttitude imu, {
    int tileCount = 3,
    double stripHeightNorm = 192.0 / 1440.0,
    double overlapNorm = 0.04,
  }) {
    final hY = horizonY(imu, x: 0.5);
    // Start slightly above horizon so 1-2 deg bounce never clips far balls.
    final top = (hY - 0.02).clamp(0.0, 1.0 - stripHeightNorm);
    final step = (1.0 - overlapNorm) / tileCount;
    final tileW = (step + overlapNorm).clamp(0.0, 1.0);
    return List.generate(tileCount, (i) {
      final left = (i * step).clamp(0.0, 1.0 - tileW);
      return NormRect(left, top, tileW, stripHeightNorm);
    });
  }

  /// Projects a ground-contact pixel (`cx`, `bottomY` in 0..1) into the standard
  /// right-handed robot axle frame expected by `core/libtennisbot` (`+lx` forward,
  /// `+ly` LEFT). Note that [GroundPoint.lateralM] is `+ right`, so `ly = -lateralM`.
  RobotLocalPoint? projectToRobotLocal(
    double cx,
    double bottomY,
    ImuAttitude imu, {
    double cameraForwardFromAxleM = 0.330,
  }) {
    final gp = projectToGround(cx, bottomY, imu);
    if (gp == null) return null;
    return RobotLocalPoint(
      lxM: gp.forwardFromCameraM + cameraForwardFromAxleM,
      lyM: -gp.lateralM,
    );
  }

  /// Projects a normalized image-space court-line segment `(x0, y0) -> (x1, y1)`
  /// onto the flat court plane and converts it to Hesse normal form `(rho >= 0, alpha)`
  /// in the robot axle frame (`+lx` forward, `+ly` LEFT, `alpha` CCW from `+lx`),
  /// matching `tb::CourtEkf::update_line` in `core/include/tennisbot/ekf.hpp`.
  RobotLocalLine? projectLineToRobotFrame(
    double x0,
    double y0,
    double x1,
    double y1,
    ImuAttitude imu, {
    int cls = 0,
    double cameraForwardFromAxleM = 0.330,
    double minLengthM = 0.75,
    double minRhoM = 0.10,
    double maxRhoM = 8.50,
    double maxEndpointRangeM = 12.0,
  }) {
    final p0 = projectToRobotLocal(
      x0,
      y0,
      imu,
      cameraForwardFromAxleM: cameraForwardFromAxleM,
    );
    final p1 = projectToRobotLocal(
      x1,
      y1,
      imu,
      cameraForwardFromAxleM: cameraForwardFromAxleM,
    );
    if (p0 == null || p1 == null) return null;
    final r0 = math.sqrt(p0.lxM * p0.lxM + p0.lyM * p0.lyM);
    final r1 = math.sqrt(p1.lxM * p1.lxM + p1.lyM * p1.lyM);
    if (r0 > maxEndpointRangeM || r1 > maxEndpointRangeM) return null;

    final dx = p1.lxM - p0.lxM;
    final dy = p1.lyM - p0.lyM;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < minLengthM) return null;

    var nx = -dy / len;
    var ny = dx / len;
    var d = nx * p0.lxM + ny * p0.lyM;
    if (d < 0.0) {
      d = -d;
      nx = -nx;
      ny = -ny;
    }
    if (d < minRhoM || d > maxRhoM) return null;

    final alpha = math.atan2(ny, nx);
    return RobotLocalLine(
      rhoM: d,
      alphaRad: alpha,
      cls: cls,
      lengthM: len,
    );
  }

  /// Estimates ball pixel width at [distanceM] for a given horizontal input width.
  double estimatedBallPixels(double distanceM, {int inputWidthPx = 640}) {
    const ballDiameterM = 0.067;
    if (distanceM <= 0.05) return inputWidthPx.toDouble();
    final halfWidthAtDist = distanceM * pose.tanHalfHfov;
    return (ballDiameterM / (2.0 * halfWidthAtDist)) * inputWidthPx;
  }

  static double radToDeg(double r) => r * _rad2Deg;
}

/// Right-handed robot axle ground point (`+lxM` forward, `+lyM` left).
class RobotLocalPoint {
  final double lxM;
  final double lyM;

  const RobotLocalPoint({required this.lxM, required this.lyM});
}

/// Right-handed robot axle Hesse normal line (`nx*lx + ny*ly = rhoM`, `rhoM >= 0`).
class RobotLocalLine {
  final double rhoM;
  final double alphaRad;
  final int cls;
  final double lengthM;

  const RobotLocalLine({
    required this.rhoM,
    required this.alphaRad,
    required this.cls,
    required this.lengthM,
  });
}
