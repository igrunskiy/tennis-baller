import 'dart:convert';
import 'dart:math' as math;

import 'geometry.dart';
import 'native_brain_stub.dart'
    if (dart.library.ffi) 'native_brain_ffi.dart';
import 'protocol.dart';
import 'tracker.dart';

/// Reason why a live court frame was automatically saved for AI model retraining.
enum HardExampleReason {
  missedPickup('missed_pickup'),
  selfLocalizeFailed('self_localize_failed'),
  lowConfBall('low_conf_ball'),
  chuteJam('chute_jam');

  final String tag;
  const HardExampleReason(this.tag);
}

/// Structured hard-example capture event with YOLO-ready metadata JSON.
class HardExampleTrigger {
  final HardExampleReason reason;
  final int timestampMs;
  final String metadataJson;

  const HardExampleTrigger({
    required this.reason,
    required this.timestampMs,
    required this.metadataJson,
  });
}

/// Thermal-safe, rate-limited monitor that automatically flags high-value real-court
/// failure or uncertainty frames (missed pickups, failed self-localization, borderline
/// ball detections, and chute jams) so real sessions continuously improve the AI model.
///
/// Field protections:
///   - Automatically pauses when iOS thermalState >= 2 (.serious / .critical)
///   - Global cooldown (default 4 s) and per-reason cooldown (default 10 s)
///   - Hard per-session capture cap (default 60 frames) so phone storage never fills
class HardExampleMonitor {
  final int globalCooldownMs;
  final int perReasonCooldownMs;
  final int maxCapturesPerSession;
  final int missedPickupWindowMs;
  final double closeApproachDistM;
  final double lowConfMin;
  final double lowConfMax;

  bool enabled;

  int _captureCount = 0;
  int _lastCaptureMs = -1000000;
  final Map<HardExampleReason, int> _lastByReasonMs = {};

  // Missed-pickup tracking: remembers when a chased ball entered <= closeApproachDistM
  // and checks whether telem.ballCount incremented within missedPickupWindowMs.
  int? _armedBallCount;
  int? _armedAtMs;
  double? _armedDistM;

  // Rising-edge guards so sustained faults only capture once per occurrence
  bool _prevNeedsOperatorPose = false;
  bool _prevChuteJam = false;

  HardExampleMonitor({
    this.enabled = true,
    this.globalCooldownMs = 4000,
    this.perReasonCooldownMs = 10000,
    this.maxCapturesPerSession = 60,
    this.missedPickupWindowMs = 1800,
    this.closeApproachDistM = 0.65,
    this.lowConfMin = 0.22,
    this.lowConfMax = 0.42,
  });

  int get captureCount => _captureCount;

  void reset() {
    _captureCount = 0;
    _lastCaptureMs = -1000000;
    _lastByReasonMs.clear();
    _armedBallCount = null;
    _armedAtMs = null;
    _armedDistM = null;
    _prevNeedsOperatorPose = false;
    _prevChuteJam = false;
  }

  /// Evaluates the current tick and returns a [HardExampleTrigger] when a high-value
  /// training frame should be saved asynchronously on a background queue, or null otherwise.
  HardExampleTrigger? evaluate({
    required int nowMs,
    required CameraPose pose,
    required VisionFrame? vision,
    required TelemPacket? telem,
    required BrainStateSnapshot? brainSnap,
    required String activeDetector,
    required int thermalState,
    required bool isAutonomous,
    bool interruptedBySafety = false,
  }) {
    if (!enabled) return null;
    if (vision == null) return null;
    if (_captureCount >= maxCapturesPerSession) return null;
    // Never add JPEG/disk thermal load when iPhone is .serious (2) or .critical (3)
    if (thermalState >= 2) return null;

    // 1. Track rising-edge states even during cooldown so stale edges don't fire later
    final needsOp = brainSnap?.needsOperatorPose ?? false;
    final needsOpRising = needsOp && !_prevNeedsOperatorPose;
    _prevNeedsOperatorPose = needsOp;

    final chuteJam = telem?.chuteJam ?? false;
    final chuteJamRising = chuteJam && !_prevChuteJam;
    _prevChuteJam = chuteJam;

    // 2. Track close ball approach -> missed pickup detection
    var missedPickupTriggered = false;
    if (!isAutonomous || interruptedBySafety || chuteJam || telem == null) {
      _armedBallCount = null;
      _armedAtMs = null;
      _armedDistM = null;
    } else {
      final geom = CourtGeometry(pose);
      double? closestBallM;
      for (final d in vision.detections) {
        if (d.cls != DetectionClass.tennisBall || d.fromFarStrip) continue;
        final gp = geom.projectToGround(d.cx, d.bottom, vision.imu);
        if (gp != null &&
            gp.forwardFromIntakeM > 0.0 &&
            gp.forwardFromIntakeM <= closeApproachDistM) {
          if (closestBallM == null || gp.forwardFromIntakeM < closestBallM) {
            closestBallM = gp.forwardFromIntakeM;
          }
        }
      }

      if (_armedAtMs != null && _armedBallCount != null) {
        if (telem.ballCount > _armedBallCount!) {
          // Verified successful pickup -> disarm cleanly!
          _armedBallCount = null;
          _armedAtMs = null;
          _armedDistM = null;
        } else if (closestBallM != null) {
          // Still actively approaching same close ball -> keep tracking closest point
          _armedDistM = math.min(_armedDistM ?? closestBallM, closestBallM);
        } else if ((nowMs - _armedAtMs!) >= missedPickupWindowMs) {
          // Ball disappeared after close approach and ballCount NEVER incremented -> missed pickup!
          missedPickupTriggered = true;
          _armedBallCount = null;
          _armedAtMs = null;
          _armedDistM = null;
        }
      } else if (closestBallM != null) {
        _armedBallCount = telem.ballCount;
        _armedAtMs = nowMs;
        _armedDistM = closestBallM;
      }
    }

    // 3. Check for borderline low-confidence ball detections
    var hasLowConfBall = false;
    for (final d in vision.detections) {
      if (d.cls == DetectionClass.tennisBall &&
          d.confidence.isFinite &&
          d.confidence >= lowConfMin &&
          d.confidence < lowConfMax) {
        hasLowConfBall = true;
        break;
      }
    }

    // 4. Priority selection (highest training value first)
    HardExampleReason? reason;
    if (chuteJamRising) {
      reason = HardExampleReason.chuteJam;
    } else if (missedPickupTriggered) {
      reason = HardExampleReason.missedPickup;
    } else if (needsOpRising) {
      reason = HardExampleReason.selfLocalizeFailed;
    } else if (hasLowConfBall) {
      reason = HardExampleReason.lowConfBall;
    }

    if (reason == null) return null;
    if ((nowMs - _lastCaptureMs) < globalCooldownMs) return null;
    final lastSame = _lastByReasonMs[reason];
    if (lastSame != null && (nowMs - lastSame) < perReasonCooldownMs) {
      return null;
    }

    _captureCount += 1;
    _lastCaptureMs = nowMs;
    _lastByReasonMs[reason] = nowMs;

    final meta = <String, dynamic>{
      'reason': reason.tag,
      'tsMs': nowMs,
      'seq': vision.seq,
      'detector': activeDetector,
      'thermalState': thermalState,
      'pitchDownDeg': double.parse(vision.imu.pitchDownDeg.toStringAsFixed(2)),
      'rollDeg': double.parse(vision.imu.rollDeg.toStringAsFixed(2)),
      'ballCount': telem?.ballCount ?? -1,
      'ekfX': brainSnap != null
          ? double.parse(brainSnap.ekfX.toStringAsFixed(3))
          : null,
      'ekfY': brainSnap != null
          ? double.parse(brainSnap.ekfY.toStringAsFixed(3))
          : null,
      'ekfTh': brainSnap != null
          ? double.parse(brainSnap.ekfTh.toStringAsFixed(3))
          : null,
      'detections': vision.detections
          .map((d) => {
                'cls': d.cls.name,
                'l': double.parse(d.left.toStringAsFixed(4)),
                't': double.parse(d.top.toStringAsFixed(4)),
                'r': double.parse(d.right.toStringAsFixed(4)),
                'b': double.parse(d.bottom.toStringAsFixed(4)),
                'conf': double.parse(d.confidence.toStringAsFixed(3)),
                'far': d.fromFarStrip,
              })
          .toList(),
      'courtLines': vision.courtLines
          .map((s) => {
                'x0': double.parse(s.x0.toStringAsFixed(4)),
                'y0': double.parse(s.y0.toStringAsFixed(4)),
                'x1': double.parse(s.x1.toStringAsFixed(4)),
                'y1': double.parse(s.y1.toStringAsFixed(4)),
                'cls': s.cls,
              })
          .toList(),
    };

    return HardExampleTrigger(
      reason: reason,
      timestampMs: nowMs,
      metadataJson: jsonEncode(meta),
    );
  }
}
