import 'dart:math' as math;

import 'geometry.dart';
import 'native_brain_stub.dart'
    if (dart.library.ffi) 'native_brain_ffi.dart';
import 'odometry.dart';
import 'protocol.dart';
import 'tracker.dart';

/// Output from one closed-loop step of [VisionToBrainAdapter] into `libtennisbot`.
class BrainBridgeOutput {
  final BrainStepResult step;
  final BrainStateSnapshot snapshot;
  final CmdPacket command;
  final int projectedBallsCount;
  final int projectedLinesCount;
  final bool basketSeenThisFrame;
  final double? netLxM;

  const BrainBridgeOutput({
    required this.step,
    required this.snapshot,
    required this.command,
    required this.projectedBallsCount,
    required this.projectedLinesCount,
    required this.basketSeenThisFrame,
    required this.netLxM,
  });
}

/// Bridges the iPhone camera (`VisionFrame` with balls, net, standing basket, and
/// painted court lines), fused wheel odometry (`OdometryDelta`), and 14-byte Rev R
/// ESP32 telemetry (`TelemPacket`) into the frozen C++17 V7.3b [NativeTennisBotBrain].
///
/// All ground projections convert from Dart's `+ right` camera frame into the
/// right-handed robot axle frame (`+lx` forward, `+ly` LEFT) expected by `core/`.
class VisionToBrainAdapter {
  double _accumDvM = 0.0;
  double _accumDthRad = 0.0;
  int? _missionStartMs;
  int? _lastStepMs;
  BrainStateSnapshot? _lastSnapshot;
  int _lastProjectedLines = 0;

  BrainStateSnapshot? get lastSnapshot => _lastSnapshot;
  int get lastProjectedLines => _lastProjectedLines;
  bool get basketKnown => _lastSnapshot?.basketKnown ?? false;

  /// Accumulates wheel-encoder / gyro odometry increments arriving at BLE telemetry rate
  /// between vision-driven brain steps.
  void accumulateOdometry(OdometryDelta delta) {
    if (!delta.valid) return;
    _accumDvM += delta.linearDispM;
    _accumDthRad += delta.dThetaRad;
  }

  /// Resets accumulated odometry and mission clock (call on startAuto / setHome / reset).
  void reset({int? nowMs}) {
    _accumDvM = 0.0;
    _accumDthRad = 0.0;
    _missionStartMs = nowMs;
    _lastStepMs = nowMs;
    _lastSnapshot = null;
    _lastProjectedLines = 0;
  }

  /// Projects a live [VisionFrame] + [TelemPacket] into the native C++17 brain and
  /// returns the ready-to-transmit 4-byte ESP32 [CmdPacket].
  BrainBridgeOutput step({
    required NativeTennisBotBrain brain,
    required int nowMs,
    required CameraPose pose,
    VisionFrame? vision,
    TelemPacket? telem,
    int driveMaxSpeedPct = 100,
    int maxIntakePct = 100,
    bool autoUnjamEn = true,
    bool resetEpochBit = false,
    double cameraForwardFromAxleM = 0.330,
    double minBallConf = 0.35,
    double minNetConf = 0.40,
    double minBasketConf = 0.40,
  }) {
    _missionStartMs ??= nowMs;
    final dtSec = _lastStepMs == null
        ? (1.0 / 15.0)
        : ((nowMs - _lastStepMs!) / 1000.0).clamp(0.02, 0.25);
    _lastStepMs = nowMs;
    final tSec = math.max(0.0, (nowMs - _missionStartMs!) / 1000.0);

    // Consume accumulated wheel/gyro odometry (clamped against BLE burst glitches)
    final dv = _accumDvM.isFinite ? _accumDvM.clamp(-0.60, 0.60) : 0.0;
    final dth = _accumDthRad.isFinite ? _accumDthRad.clamp(-1.20, 1.20) : 0.0;
    _accumDvM = 0.0;
    _accumDthRad = 0.0;

    final geom = CourtGeometry(pose);
    final balls = <BrainBallObs>[];
    final lines = <BrainLineObs>[];
    double? netLxM;
    double? basketLxM;
    double? basketLyM;

    if (vision != null) {
      final imu = vision.imu;
      final nets = <Detection>[];
      Detection? bestBasket;

      for (final d in vision.detections) {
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
          // Forward-ray distance to the net along the robot's heading axis.
          final rayX = 0.5.clamp(d.left, d.right);
          if ((rayX - 0.5).abs() <= 0.35) {
            final pt = geom.projectToRobotLocal(
              rayX,
              d.bottom,
              imu,
              cameraForwardFromAxleM: cameraForwardFromAxleM,
            );
            if (pt != null && pt.lxM >= 0.20 && pt.lxM <= 9.50) {
              if (netLxM == null || pt.lxM < netLxM) {
                netLxM = pt.lxM;
              }
            }
          }
        } else if (d.cls == DetectionClass.ballBasket &&
            d.confidence >= minBasketConf) {
          if (!geom.isAboveHorizon(d.cx, d.bottom, imu, marginNorm: 0.01)) {
            if (bestBasket == null || d.confidence > bestBasket.confidence) {
              bestBasket = d;
            }
          }
        }
      }

      if (bestBasket != null) {
        final bpt = geom.projectToRobotLocal(
          bestBasket.cx,
          bestBasket.bottom,
          imu,
          cameraForwardFromAxleM: cameraForwardFromAxleM,
        );
        if (bpt != null &&
            bpt.lxM >= 0.35 &&
            bpt.lxM <= 9.50 &&
            bpt.lyM.abs() <= 8.0) {
          basketLxM = bpt.lxM;
          basketLyM = bpt.lyM;
        }
      }

      for (final d in vision.detections) {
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
        if (pt == null) continue;
        if (pt.lxM < 0.15 || pt.lxM > 11.0 || pt.lyM.abs() > 9.0) continue;
        balls.add(BrainBallObs(
          pt.lxM,
          pt.lyM,
          isFar: d.fromFarStrip ? 2 : (d.isColorOnly ? 1 : 0),
        ));
      }

      for (final seg in vision.courtLines) {
        final ln = geom.projectLineToRobotFrame(
          seg.x0,
          seg.y0,
          seg.x1,
          seg.y1,
          imu,
          cls: seg.cls,
          cameraForwardFromAxleM: cameraForwardFromAxleM,
        );
        if (ln != null) {
          lines.add(BrainLineObs(ln.rhoM, ln.alphaRad, ln.cls));
        }
      }
    }

    _lastProjectedLines = lines.length;

    final stepRes = brain.step(
      tSec: tSec,
      dtSec: dtSec,
      estDvM: dv,
      estDthRad: dth,
      telem: telem,
      netLxM: netLxM,
      basketLxM: basketLxM,
      basketLyM: basketLyM,
      balls: balls,
      lines: lines,
    );
    final snap = brain.snapshot(tSec);
    _lastSnapshot = snap;

    var flags = 0;
    if (autoUnjamEn) flags |= BleSpec.cmdFlagAutoUnjamEn;
    if (resetEpochBit) flags |= BleSpec.cmdFlagResetEpoch;

    final cmd = stepRes.toCmdPacket(
      driveMaxSpeedPct: driveMaxSpeedPct,
      maxIntakePct: maxIntakePct,
      flags: flags,
    );

    return BrainBridgeOutput(
      step: stepRes,
      snapshot: snap,
      command: cmd,
      projectedBallsCount: balls.length,
      projectedLinesCount: lines.length,
      basketSeenThisFrame: basketLxM != null,
      netLxM: netLxM,
    );
  }
}
