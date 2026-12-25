import 'geometry.dart';

enum DetectionClass { tennisBall, person, tennisNet, ballBasket }

/// Normalized image-space line segment (0..1, origin top-left) detected below
/// the horizon by the native camera pipeline for EKF court-line localization.
class CourtLineImageSeg {
  final double x0;
  final double y0;
  final double x1;
  final double y1;

  /// 0 = painted court line, 1 = fence base, 2 = net base.
  final int cls;

  const CourtLineImageSeg({
    required this.x0,
    required this.y0,
    required this.x1,
    required this.y1,
    this.cls = 0,
  });
}

/// Single normalized detection (0..1 in full-frame coordinates).
class Detection {
  final DetectionClass cls;
  final double left;
  final double top;
  final double right;
  final double bottom;
  final double confidence;

  /// True when produced by the far-field horizon-strip pass (heading hint only).
  final bool fromFarStrip;

  /// True when produced by classical YCbCr color-blob fallback (non-neural; must not spawn persistent tracks).
  final bool isColorOnly;

  const Detection({
    required this.cls,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.confidence,
    this.fromFarStrip = false,
    this.isColorOnly = false,
  });

  double get cx => 0.5 * (left + right);
  double get cy => 0.5 * (top + bottom);
  double get width => (right - left).clamp(0.0, 1.0);
  double get height => (bottom - top).clamp(0.0, 1.0);
}

/// Complete vision output delivered synchronously to the FSM on each frame.
class VisionFrame {
  final int seq;
  final int timestampMs;
  final ImuAttitude imu;
  final List<Detection> detections;

  /// Detected court/fence/net ground line segments in normalized image coordinates.
  final List<CourtLineImageSeg> courtLines;

  /// Optional heading hint (radians, + right) from the latest far-strip pass.
  final double? farBallBearingRad;

  /// Optional gyro-integrated horizontal heading (radians, + left / CCW) from CoreMotion.
  final double? yawRad;

  /// Optional handheld walking displacement (meters) since the previous frame.
  final double stepDeltaM;

  const VisionFrame({
    required this.seq,
    required this.timestampMs,
    required this.imu,
    required this.detections,
    this.courtLines = const [],
    this.farBallBearingRad,
    this.yawRad,
    this.stepDeltaM = 0.0,
  });
}

/// Ball detection projected onto the court ground plane.
class ProjectedBall {
  final Detection detection;
  final GroundPoint ground;

  const ProjectedBall({required this.detection, required this.ground});
}

/// Rolling 2-of-3 person confirmation & closest-distance guard (R3).
/// Prevents single-frame false positives from causing ~9 stops/min while
/// slowing immediately on the first hit.
class PersonGuard {
  final int confirmHits;
  final int windowSize;
  final List<bool> _recentStopHits = <bool>[];

  PersonGuard({this.confirmHits = 2, this.windowSize = 3});

  PersonGuardStatus update({
    required double? closestPersonDistM,
    required double slowDistM,
    required double stopDistM,
  }) {
    final inStopZone =
        closestPersonDistM != null && closestPersonDistM <= stopDistM;
    final inSlowZone =
        closestPersonDistM != null && closestPersonDistM <= slowDistM;

    _recentStopHits.add(inStopZone);
    if (_recentStopHits.length > windowSize) {
      _recentStopHits.removeAt(0);
    }

    final hits = _recentStopHits.where((h) => h).length;
    return PersonGuardStatus(
      shouldStop: hits >= confirmHits,
      shouldSlow: inStopZone || inSlowZone,
      closestDistM: closestPersonDistM,
    );
  }

  void reset() => _recentStopHits.clear();
}

class PersonGuardStatus {
  final bool shouldStop;
  final bool shouldSlow;
  final double? closestDistM;

  const PersonGuardStatus({
    required this.shouldStop,
    required this.shouldSlow,
    required this.closestDistM,
  });
}

/// Tracks net-adjacent ground locations blacklisted for [blacklistSec] to kill
/// CHASE <-> AVOID_NET livelocks (R10).
class NetBlacklist {
  final double blacklistSec;
  final double radiusM;
  final List<_BlacklistEntry> _entries = <_BlacklistEntry>[];

  NetBlacklist({this.blacklistSec = 8.0, this.radiusM = 0.55});

  void add(GroundPoint pt, int nowMs) {
    _prune(nowMs);
    _entries.add(_BlacklistEntry(
      forwardM: pt.forwardFromCameraM,
      lateralM: pt.lateralM,
      expiresAtMs: nowMs + (blacklistSec * 1000).round(),
    ));
  }

  bool isBlocked(GroundPoint pt, int nowMs) {
    _prune(nowMs);
    for (final e in _entries) {
      final df = pt.forwardFromCameraM - e.forwardM;
      final dl = pt.lateralM - e.lateralM;
      if (df * df + dl * dl <= radiusM * radiusM) return true;
    }
    return false;
  }

  void clear() => _entries.clear();

  void _prune(int nowMs) {
    _entries.removeWhere((e) => e.expiresAtMs <= nowMs);
  }
}

class _BlacklistEntry {
  final double forwardM;
  final double lateralM;
  final int expiresAtMs;

  const _BlacklistEntry({
    required this.forwardM,
    required this.lateralM,
    required this.expiresAtMs,
  });
}

/// Checks whether a ball lies beyond (or tangled inside) a detected net line (R10).
/// Uses tight 0.005 (~3 cm) mesh-thickness pad so balls resting on OUR side of the
/// net remain collectable by BotState.netStealth.
bool isBallBeyondOrInsideNet(
  Detection ball,
  List<Detection> nets, {
  double verticalPad = 0.005,
}) {
  for (final net in nets) {
    final horizOverlap = ball.cx >= net.left && ball.cx <= net.right;
    if (horizOverlap && ball.bottom <= net.bottom + verticalPad) {
      return true;
    }
  }
  return false;
}
