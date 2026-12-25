import 'dart:math' as math;

import 'geometry.dart';
import 'native_brain_stub.dart'
    if (dart.library.ffi) 'native_brain_ffi.dart';
import 'tracker.dart';

/// Convenience starting spots on a regulation ITF half-court for handheld testing.
/// Court coordinates match `core/include/tennisbot/ekf.hpp`:
/// - `X = 0.0 m` is the net, `X = 11.885 m` is the baseline, `X = 18.3 m` is the back fence.
/// - `Y = 0.0 m` is the center line, `+Y` is left (when facing baseline), `-Y` is right.
/// - `theta = 0` faces `+X` (toward baseline); `+theta` turns CCW (left).
enum CourtStartPreset {
  netBenchLeft,
  baselineCenter,
  serviceCenter;

  String get label => switch (this) {
        CourtStartPreset.netBenchLeft => 'Bench',
        CourtStartPreset.baselineCenter => 'Baseline',
        CourtStartPreset.serviceCenter => 'Center T',
      };

  CourtStartPreset get next => switch (this) {
        CourtStartPreset.netBenchLeft => CourtStartPreset.baselineCenter,
        CourtStartPreset.baselineCenter => CourtStartPreset.serviceCenter,
        CourtStartPreset.serviceCenter => CourtStartPreset.netBenchLeft,
      };

  ({double xM, double yM, double thetaRad}) get pose => switch (this) {
        // Parked by the bench near the net, facing diagonally across the half-court
        CourtStartPreset.netBenchLeft => (xM: 1.85, yM: 7.60, thetaRad: -0.55),
        // Standing at the middle of the baseline facing the net
        CourtStartPreset.baselineCenter => (xM: 12.10, yM: 0.0, thetaRad: math.pi),
        // Standing at the service-line T facing the baseline
        CourtStartPreset.serviceCenter => (xM: 6.40, yM: 0.0, thetaRad: 0.0),
      };
}

/// Persistent ball position tracked on the court map.
class MappedBall {
  final double xM;
  final double yM;
  final int hits;
  final bool seenNow;
  final int lastSeenMs;

  const MappedBall({
    required this.xM,
    required this.yM,
    required this.hits,
    required this.seenNow,
    required this.lastSeenMs,
  });
}

/// Live painted court line segment projected into court coordinates.
class MappedLine {
  final double x0;
  final double y0;
  final double x1;
  final double y1;
  final int cls;

  const MappedLine({
    required this.x0,
    required this.y0,
    required this.x1,
    required this.y1,
    this.cls = 0,
  });
}

/// Immutable snapshot of the seen court, live pose, walk trail, and persistent balls
/// ready for 60 fps rendering in the Flutter testing app.
class CourtMapSnapshot {
  final double xM;
  final double yM;
  final double thetaRad;
  final double fenceXmax;
  final double fenceYleft;
  final double fenceYright;
  final double hfovDeg;
  final List<({double xM, double yM})> trail;
  final List<MappedBall> balls;
  final ({double xM, double yM})? basket;
  final List<({double xM, double yM})> livePeople;
  final List<MappedLine> liveCourtLines;
  final List<MappedLine> mappedFences;
  final int gridCols;
  final int gridRows;
  final double cellSizeM;
  final List<int> seenCells;
  final double coveragePct;
  final bool ekfLocked;

  const CourtMapSnapshot({
    required this.xM,
    required this.yM,
    required this.thetaRad,
    required this.fenceXmax,
    required this.fenceYleft,
    required this.fenceYright,
    required this.hfovDeg,
    required this.trail,
    required this.balls,
    required this.basket,
    required this.livePeople,
    required this.liveCourtLines,
    this.mappedFences = const [],
    required this.gridCols,
    required this.gridRows,
    required this.cellSizeM,
    required this.seenCells,
    required this.coveragePct,
    required this.ekfLocked,
  });
}

class _BallTrackEntry {
  double xM;
  double yM;
  int hits;
  int lastSeenMs;
  int missedInView = 0;
  bool seenNow;

  _BallTrackEntry({
    required this.xM,
    required this.yM,
    required this.hits,
    required this.lastSeenMs,
    this.seenNow = true,
  });
}

/// Live top-down half-court & ball mapper for both handheld iPhone walk-testing
/// (CoreMotion gyro + visual ball-landmark odometry + footstep fallback) and
/// full robot autonomous runs (authoritative V7.3b EKF pose + learned fences).
class CourtMapTracker {
  static const int kGridCols = 38; // X: 0.0 .. 19.0 m @ 0.5 m/cell
  static const int kGridRows = 38; // Y: -9.5 .. +9.5 m @ 0.5 m/cell
  static const double kCellSizeM = 0.50;
  static const double kMinY = -9.50;
  static const double kMaxSightRangeM = 8.50;
  static const int kMaxTrailPts = 220;
  static const int kMaxMappedFences = 24;

  CourtStartPreset _preset;
  double _xM = 1.85;
  double _yM = 7.60;
  double _thetaRad = -0.55;
  double _fenceXmax = 18.30;
  double _fenceYleft = 9.00;
  double _fenceYright = -9.00;
  double _hfovDeg = 106.0;
  bool _ekfLocked = false;

  double? _lastYawRad;
  List<RobotLocalPoint> _prevLocalBalls = const [];

  final List<({double xM, double yM})> _trail = <({double xM, double yM})>[];
  final List<_BallTrackEntry> _balls = <_BallTrackEntry>[];
  final List<int> _seenCells = List<int>.filled(kGridCols * kGridRows, 0);
  ({double xM, double yM})? _basket;
  List<({double xM, double yM})> _livePeople = const [];
  List<MappedLine> _liveCourtLines = const [];
  final List<MappedLine> _mappedFences = <MappedLine>[];

  CourtMapTracker({CourtStartPreset preset = CourtStartPreset.netBenchLeft})
      : _preset = preset {
    reset(preset: preset);
  }

  CourtStartPreset get preset => _preset;

  void reset({CourtStartPreset? preset}) {
    if (preset != null) _preset = preset;
    final p = _preset.pose;
    _xM = p.xM;
    _yM = p.yM;
    _thetaRad = p.thetaRad;
    _fenceXmax = 18.30;
    _fenceYleft = 9.00;
    _fenceYright = -9.00;
    _ekfLocked = false;
    _lastYawRad = null;
    _prevLocalBalls = const [];
    _trail
      ..clear()
      ..add((xM: _xM, yM: _yM));
    _balls.clear();
    _seenCells.fillRange(0, _seenCells.length, 0);
    _basket = null;
    _livePeople = const [];
    _liveCourtLines = const [];
    _mappedFences.clear();
  }

  /// Moves the map's pose to an operator-confirmed or self-localized court coordinate.
  void setPose({
    required double xM,
    required double yM,
    required double thetaRad,
    bool clearTrail = true,
  }) {
    if (!xM.isFinite || !yM.isFinite || !thetaRad.isFinite) return;
    _xM = xM.clamp(0.25, _fenceXmax - 0.25);
    _yM = yM.clamp(_fenceYright + 0.25, _fenceYleft - 0.25);
    _thetaRad = _wrapAngle(thetaRad);
    _prevLocalBalls = const [];
    if (clearTrail) {
      _trail
        ..clear()
        ..add((xM: _xM, yM: _yM));
    }
  }

  static double _wrapAngle(double a) {
    if (!a.isFinite) return 0.0;
    var r = a.remainder(2.0 * math.pi);
    if (r > math.pi) r -= 2.0 * math.pi;
    if (r < -math.pi) r += 2.0 * math.pi;
    return r;
  }

  static double _median(List<double> sorted) {
    final n = sorted.length;
    final mid = n ~/ 2;
    return n.isOdd ? sorted[mid] : 0.5 * (sorted[mid - 1] + sorted[mid]);
  }

  ({double xM, double yM}) _toCourt(double lx, double ly) {
    final c = math.cos(_thetaRad);
    final s = math.sin(_thetaRad);
    return (
      xM: _xM + c * lx - s * ly,
      yM: _yM + s * lx + c * ly,
    );
  }

  /// Updates the live court map from one processed [VisionFrame].
  /// When [brainSnap] is supplied (robot connected / native EKF active), uses the
  /// authoritative EKF pose and learned fence bounds directly. Otherwise fuses
  /// CoreMotion gyro yaw, visual ball-landmark displacement, and footstep deltas.
  CourtMapSnapshot updateFromVision({
    required VisionFrame frame,
    required CameraPose pose,
    BrainStateSnapshot? brainSnap,
    double cameraForwardFromAxleM = 0.330,
    double minBallConf = 0.35,
    double minNetConf = 0.40,
    double minBasketConf = 0.40,
    double minPersonConf = 0.35,
  }) {
    _hfovDeg = pose.hfovDeg.isFinite ? pose.hfovDeg.clamp(30.0, 140.0) : 106.0;
    final geom = CourtGeometry(pose);
    final imu = frame.imu;

    // 1. Project detections into right-handed robot/phone local frame (+lx fwd, +ly left)
    final nets = <Detection>[];
    final localBalls = <RobotLocalPoint>[];
    final localPeople = <RobotLocalPoint>[];
    RobotLocalPoint? localBasket;
    double bestBasketConf = -1.0;

    for (final d in frame.detections) {
      if (!d.left.isFinite ||
          !d.right.isFinite ||
          !d.top.isFinite ||
          !d.bottom.isFinite ||
          !d.confidence.isFinite ||
          d.left > d.right ||
          d.top > d.bottom) {
        continue;
      }
      if (d.cls == DetectionClass.tennisNet && d.confidence >= minNetConf) {
        nets.add(d);
      } else if (d.cls == DetectionClass.ballBasket &&
          d.confidence >= minBasketConf &&
          d.confidence > bestBasketConf) {
        if (!geom.isAboveHorizon(d.cx, d.bottom, imu, marginNorm: 0.01)) {
          final pt = geom.projectToRobotLocal(
            d.cx,
            d.bottom,
            imu,
            cameraForwardFromAxleM: cameraForwardFromAxleM,
          );
          if (pt != null &&
              pt.lxM.isFinite &&
              pt.lyM.isFinite &&
              pt.lxM >= 0.35 &&
              pt.lxM <= 9.50 &&
              pt.lyM.abs() <= 8.0) {
            localBasket = pt;
            bestBasketConf = d.confidence;
          }
        }
      } else if (d.cls == DetectionClass.person &&
          d.confidence >= minPersonConf) {
        if (!geom.isAboveHorizon(d.cx, d.bottom, imu, marginNorm: 0.005)) {
          final pt = geom.projectToRobotLocal(
            d.cx,
            d.bottom,
            imu,
            cameraForwardFromAxleM: cameraForwardFromAxleM,
          );
          if (pt != null &&
              pt.lxM.isFinite &&
              pt.lyM.isFinite &&
              pt.lxM >= 0.20 &&
              pt.lxM <= 10.0) {
            localPeople.add(pt);
          }
        }
      }
    }

    for (final d in frame.detections) {
      if (d.cls != DetectionClass.tennisBall ||
          !d.confidence.isFinite ||
          d.confidence < minBallConf ||
          !d.left.isFinite ||
          !d.right.isFinite ||
          !d.top.isFinite ||
          !d.bottom.isFinite ||
          d.left > d.right ||
          d.top > d.bottom) {
        continue;
      }
      if (geom.isAboveHorizon(d.cx, d.bottom, imu)) continue;
      if (isBallBeyondOrInsideNet(d, nets)) continue;
      final pt = geom.projectToRobotLocal(
        d.cx,
        d.bottom,
        imu,
        cameraForwardFromAxleM: cameraForwardFromAxleM,
      );
      if (pt == null || !pt.lxM.isFinite || !pt.lyM.isFinite) continue;
      if (pt.lxM < 0.20 || pt.lxM > 10.0 || pt.lyM.abs() > 8.5) continue;
      localBalls.add(pt);
    }

    // 2. Update live pose
    final validBrain = brainSnap != null &&
        brainSnap.ekfX.isFinite &&
        brainSnap.ekfY.isFinite &&
        brainSnap.ekfTh.isFinite;
    if (validBrain) {
      _xM = brainSnap.ekfX;
      _yM = brainSnap.ekfY;
      _thetaRad = _wrapAngle(brainSnap.ekfTh);
      if (brainSnap.learnedXmax.isFinite) {
        _fenceXmax = brainSnap.learnedXmax.clamp(14.0, 21.0);
      }
      if (brainSnap.learnedYleft.isFinite) {
        _fenceYleft = brainSnap.learnedYleft.clamp(6.5, 11.0);
      }
      if (brainSnap.learnedYright.isFinite) {
        _fenceYright = brainSnap.learnedYright.clamp(-11.0, -6.5);
      }
      _ekfLocked = true;
      // Keep _lastYawRad synchronized while EKF owns pose so handoff back to handheld never jumps
      if (frame.yawRad != null && frame.yawRad!.isFinite) {
        _lastYawRad = frame.yawRad;
      }
      if (brainSnap.basketKnown &&
          brainSnap.basketWx.isFinite &&
          brainSnap.basketWy.isFinite) {
        _basket = (xM: brainSnap.basketWx, yM: brainSnap.basketWy);
      }
    } else {
      _ekfLocked = false;
      var dth = 0.0;
      if (frame.yawRad != null && frame.yawRad!.isFinite) {
        if (_lastYawRad != null) {
          dth = _wrapAngle(frame.yawRad! - _lastYawRad!);
        }
        _lastYawRad = frame.yawRad;
      }

      // Estimate handheld translation from >=2 uniquely matched static ground balls
      // (prevents 1 rolling ball from dragging the court), falling back to footsteps.
      double dv = 0.0;
      double dlat = 0.0;
      bool usedVisualOdom = false;

      if (_prevLocalBalls.length >= 2 && localBalls.length >= 2) {
        final cosNeg = math.cos(-dth);
        final sinNeg = math.sin(-dth);
        final dvs = <double>[];
        final dlats = <double>[];
        final usedCur = <int>{};

        for (final prev in _prevLocalBalls) {
          if (prev.lxM > 6.0) continue; // trust near/mid-field balls most
          final predLx = cosNeg * prev.lxM - sinNeg * prev.lyM;
          final predLy = sinNeg * prev.lxM + cosNeg * prev.lyM;
          int bestIdx = -1;
          var bestDist = 0.55;
          for (int ci = 0; ci < localBalls.length; ci++) {
            if (usedCur.contains(ci)) continue;
            final cur = localBalls[ci];
            final dist = math.sqrt(
              (cur.lxM - predLx) * (cur.lxM - predLx) +
                  (cur.lyM - predLy) * (cur.lyM - predLy),
            );
            if (dist < bestDist) {
              bestDist = dist;
              bestIdx = ci;
            }
          }
          if (bestIdx >= 0) {
            usedCur.add(bestIdx);
            final m = localBalls[bestIdx];
            dvs.add(predLx - m.lxM);
            dlats.add(predLy - m.lyM);
          }
        }

        if (dvs.length >= 2) {
          dvs.sort();
          dlats.sort();
          final medDv = _median(dvs).clamp(-0.35, 0.35);
          final medDlat = _median(dlats).clamp(-0.25, 0.25);
          // Only claim visual odom when displacement exceeds pinhole jitter floor
          if (medDv.abs() >= 0.015 || medDlat.abs() >= 0.015) {
            dv = medDv.abs() >= 0.015 ? medDv : 0.0;
            dlat = medDlat.abs() >= 0.015 ? medDlat : 0.0;
            usedVisualOdom = true;
          }
        }
      }

      final safeStep =
          frame.stepDeltaM.isFinite ? frame.stepDeltaM.clamp(-0.85, 0.85) : 0.0;
      if (!usedVisualOdom && safeStep.abs() > 1e-4) {
        dv = safeStep;
      }

      final thMid = _thetaRad + 0.5 * dth;
      final cm = math.cos(thMid);
      final sm = math.sin(thMid);
      _xM = (_xM + dv * cm - dlat * sm).clamp(0.25, _fenceXmax - 0.25);
      _yM = (_yM + dv * sm + dlat * cm)
          .clamp(_fenceYright + 0.25, _fenceYleft - 0.25);
      _thetaRad = _wrapAngle(_thetaRad + dth);
    }

    _prevLocalBalls = localBalls;

    // 3. Record breadcrumb trail whenever moved >= 0.20 m
    if (_trail.isEmpty) {
      _trail.add((xM: _xM, yM: _yM));
    } else {
      final last = _trail.last;
      final moved = math.sqrt(
        (_xM - last.xM) * (_xM - last.xM) + (_yM - last.yM) * (_yM - last.yM),
      );
      if (moved >= 0.20) {
        _trail.add((xM: _xM, yM: _yM));
        if (_trail.length > kMaxTrailPts) {
          _trail.removeAt(0);
        }
      }
    }

    // 4. Mark seen-court coverage wedge in the camera's live FOV
    _markSeenFovWedge();

    // 5. Fuse standing basket (when not already owned by native brain snapshot)
    if (localBasket != null && !validBrain) {
      final bCourt = _toCourt(localBasket.lxM, localBasket.lyM);
      if (_basket == null) {
        _basket = bCourt;
      } else {
        final dist = math.sqrt(
          (bCourt.xM - _basket!.xM) * (bCourt.xM - _basket!.xM) +
              (bCourt.yM - _basket!.yM) * (bCourt.yM - _basket!.yM),
        );
        if (dist < 1.8) {
          _basket = (
            xM: 0.72 * _basket!.xM + 0.28 * bCourt.xM,
            yM: 0.72 * _basket!.yM + 0.28 * bCourt.yM,
          );
        } else {
          _basket = bCourt;
        }
      }
    }

    // 6. Fuse persistent court-frame balls (1-to-1 per frame so close pairs stay distinct!)
    for (final b in _balls) {
      b.seenNow = false;
    }

    for (final lb in localBalls) {
      final wc = _toCourt(lb.lxM, lb.lyM);
      if (wc.xM < 0.05 ||
          wc.xM > _fenceXmax ||
          wc.yM < _fenceYright ||
          wc.yM > _fenceYleft) {
        continue;
      }
      // Match nearest UNCLAIMED existing track within 0.45 m
      _BallTrackEntry? match;
      var bestDist = 0.45;
      for (final existing in _balls) {
        if (existing.seenNow) continue;
        final d = math.sqrt(
          (existing.xM - wc.xM) * (existing.xM - wc.xM) +
              (existing.yM - wc.yM) * (existing.yM - wc.yM),
        );
        if (d < bestDist) {
          bestDist = d;
          match = existing;
        }
      }
      if (match != null) {
        final alpha = lb.lxM < 3.0 ? 0.38 : 0.22;
        match.xM = (1.0 - alpha) * match.xM + alpha * wc.xM;
        match.yM = (1.0 - alpha) * match.yM + alpha * wc.yM;
        match.hits += 1;
        match.lastSeenMs = frame.timestampMs;
        match.missedInView = 0;
        match.seenNow = true;
      } else {
        if (_balls.length >= 96) {
          // Evict oldest not-currently-seen track so new balls are never blocked
          var evictIdx = -1;
          var oldestMs = frame.timestampMs + 1;
          for (int i = 0; i < _balls.length; i++) {
            if (!_balls[i].seenNow && _balls[i].lastSeenMs < oldestMs) {
              oldestMs = _balls[i].lastSeenMs;
              evictIdx = i;
            }
          }
          if (evictIdx >= 0) _balls.removeAt(evictIdx);
        }
        if (_balls.length < 96) {
          _balls.add(_BallTrackEntry(
            xM: wc.xM,
            yM: wc.yM,
            hits: 1,
            lastSeenMs: frame.timestampMs,
            seenNow: true,
          ));
        }
      }
    }

    // Decay balls that are squarely inside close/mid clear view yet no longer detected
    final cosT = math.cos(_thetaRad);
    final sinT = math.sin(_thetaRad);
    final halfFovRad = 0.45 * _hfovDeg * math.pi / 180.0;
    for (final b in _balls) {
      if (b.seenNow) continue;
      final dx = b.xM - _xM;
      final dy = b.yM - _yM;
      final lx = cosT * dx + sinT * dy;
      final ly = -sinT * dx + cosT * dy;
      if (lx >= 0.55 && lx <= 5.0) {
        final ang = math.atan2(ly, lx).abs();
        if (ang <= halfFovRad * 0.72) {
          b.missedInView += 1;
        }
      }
    }
    _balls.removeWhere((b) => b.missedInView >= 12);

    // 7. Project live people & below-horizon painted court lines into court frame
    _livePeople = [
      for (final p in localPeople) _toCourt(p.lxM, p.lyM),
    ];

    final courtLines = <MappedLine>[];
    for (final seg in frame.courtLines) {
      if (!seg.x0.isFinite ||
          !seg.y0.isFinite ||
          !seg.x1.isFinite ||
          !seg.y1.isFinite) {
        continue;
      }
      if (geom.isAboveHorizon(seg.x0, seg.y0, imu, marginNorm: 0.005) ||
          geom.isAboveHorizon(seg.x1, seg.y1, imu, marginNorm: 0.005)) {
        continue;
      }
      final p0 = geom.projectToRobotLocal(
        seg.x0,
        seg.y0,
        imu,
        cameraForwardFromAxleM: cameraForwardFromAxleM,
      );
      final p1 = geom.projectToRobotLocal(
        seg.x1,
        seg.y1,
        imu,
        cameraForwardFromAxleM: cameraForwardFromAxleM,
      );
      if (p0 == null || p1 == null) continue;
      final r0 = math.sqrt(p0.lxM * p0.lxM + p0.lyM * p0.lyM);
      final r1 = math.sqrt(p1.lxM * p1.lxM + p1.lyM * p1.lyM);
      if (r0 > 12.0 || r1 > 12.0) continue;
      final w0 = _toCourt(p0.lxM, p0.lyM);
      final w1 = _toCourt(p1.lxM, p1.lyM);
      final mapped = MappedLine(
        x0: w0.xM,
        y0: w0.yM,
        x1: w1.xM,
        y1: w1.yM,
        cls: seg.cls,
      );
      courtLines.add(mapped);
      if (seg.cls == 1) {
        _fuseFenceSegment(mapped);
      }
    }
    _liveCourtLines = courtLines;

    return snapshot;
  }

  void _fuseFenceSegment(MappedLine seg) {
    final segLen = math.sqrt(
      (seg.x1 - seg.x0) * (seg.x1 - seg.x0) +
          (seg.y1 - seg.y0) * (seg.y1 - seg.y0),
    );
    if (!segLen.isFinite || segLen < 0.35 || segLen > 14.0) return;
    final mx = 0.5 * (seg.x0 + seg.x1);
    final my = 0.5 * (seg.y0 + seg.y1);
    final ux = (seg.x1 - seg.x0) / segLen;
    final uy = (seg.y1 - seg.y0) / segLen;

    for (int i = 0; i < _mappedFences.length; i++) {
      final ex = _mappedFences[i];
      final exLen = math.sqrt(
        (ex.x1 - ex.x0) * (ex.x1 - ex.x0) +
            (ex.y1 - ex.y0) * (ex.y1 - ex.y0),
      );
      if (exLen < 1e-4) continue;
      final emx = 0.5 * (ex.x0 + ex.x1);
      final emy = 0.5 * (ex.y0 + ex.y1);
      final dist = math.sqrt((mx - emx) * (mx - emx) + (my - emy) * (my - emy));
      final dot = ((ex.x1 - ex.x0) / exLen) * ux + ((ex.y1 - ex.y0) / exLen) * uy;
      if (dist <= 0.85 && dot.abs() >= 0.92) {
        // Align endpoints in the same direction before blending
        final flip = dot < 0;
        final sx0 = flip ? seg.x1 : seg.x0;
        final sy0 = flip ? seg.y1 : seg.y0;
        final sx1 = flip ? seg.x0 : seg.x1;
        final sy1 = flip ? seg.y0 : seg.y1;
        _mappedFences[i] = MappedLine(
          x0: 0.70 * ex.x0 + 0.30 * sx0,
          y0: 0.70 * ex.y0 + 0.30 * sy0,
          x1: 0.70 * ex.x1 + 0.30 * sx1,
          y1: 0.70 * ex.y1 + 0.30 * sy1,
          cls: 1,
        );
        return;
      }
    }
    if (_mappedFences.length >= kMaxMappedFences) {
      _mappedFences.removeAt(0);
    }
    _mappedFences.add(seg);
  }

  void _markSeenFovWedge() {
    final cosT = math.cos(_thetaRad);
    final sinT = math.sin(_thetaRad);
    final halfFovRad = 0.5 * _hfovDeg * math.pi / 180.0;
    const minRange = 0.45;
    const maxRange = kMaxSightRangeM;

    final minCol = math.max(0, ((_xM - maxRange) / kCellSizeM).floor());
    final maxCol =
        math.min(kGridCols - 1, ((_xM + maxRange) / kCellSizeM).ceil());
    final minRow =
        math.max(0, ((_yM - maxRange - kMinY) / kCellSizeM).floor());
    final maxRow =
        math.min(kGridRows - 1, ((_yM + maxRange - kMinY) / kCellSizeM).ceil());

    for (int col = minCol; col <= maxCol; col++) {
      final cx = (col + 0.5) * kCellSizeM;
      if (cx > _fenceXmax) continue;
      for (int row = minRow; row <= maxRow; row++) {
        final cy = kMinY + (row + 0.5) * kCellSizeM;
        if (cy < _fenceYright || cy > _fenceYleft) continue;
        final dx = cx - _xM;
        final dy = cy - _yM;
        final lx = cosT * dx + sinT * dy;
        if (lx < minRange || lx > maxRange) continue;
        final ly = -sinT * dx + cosT * dy;
        final r2 = lx * lx + ly * ly;
        if (r2 > maxRange * maxRange) continue;
        final ang = math.atan2(ly, lx).abs();
        if (ang <= halfFovRad) {
          final idx = col * kGridRows + row;
          final next = _seenCells[idx] + 45;
          _seenCells[idx] = next > 255 ? 255 : next;
        }
      }
    }
  }

  CourtMapSnapshot get snapshot {
    int totalInBounds = 0;
    int seenCount = 0;
    for (int col = 0; col < kGridCols; col++) {
      final cx = (col + 0.5) * kCellSizeM;
      if (cx > _fenceXmax) continue;
      for (int row = 0; row < kGridRows; row++) {
        final cy = kMinY + (row + 0.5) * kCellSizeM;
        if (cy < _fenceYright || cy > _fenceYleft) continue;
        totalInBounds++;
        if (_seenCells[col * kGridRows + row] > 0) seenCount++;
      }
    }
    final covPct = totalInBounds > 0 ? (100.0 * seenCount / totalInBounds) : 0.0;

    return CourtMapSnapshot(
      xM: _xM,
      yM: _yM,
      thetaRad: _thetaRad,
      fenceXmax: _fenceXmax,
      fenceYleft: _fenceYleft,
      fenceYright: _fenceYright,
      hfovDeg: _hfovDeg,
      trail: List<({double xM, double yM})>.unmodifiable(_trail),
      balls: List<MappedBall>.unmodifiable(
        _balls.map(
          (b) => MappedBall(
            xM: b.xM,
            yM: b.yM,
            hits: b.hits,
            seenNow: b.seenNow,
            lastSeenMs: b.lastSeenMs,
          ),
        ),
      ),
      basket: _basket,
      livePeople: List<({double xM, double yM})>.unmodifiable(_livePeople),
      liveCourtLines: List<MappedLine>.unmodifiable(_liveCourtLines),
      mappedFences: List<MappedLine>.unmodifiable(_mappedFences),
      gridCols: kGridCols,
      gridRows: kGridRows,
      cellSizeM: kCellSizeM,
      seenCells: List<int>.unmodifiable(_seenCells),
      coveragePct: covPct,
      ekfLocked: _ekfLocked,
    );
  }
}
