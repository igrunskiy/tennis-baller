import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

import '../services/bot_controller.dart';
import '../widgets/court_map_view.dart';

/// Pure steering-vector calculation for standalone handheld court testing
/// (mirrors BallChaseFsm steering math without requiring a live BLE robot).
class SteeringAdvice {
  final String headline; // e.g. '← TURN LEFT 18°', '↑ STRAIGHT 1.4m'
  final String detail;
  final Color accent;
  final ProjectedBall? targetBall;
  final double? bearingRad;
  final int leftPct;
  final int rightPct;
  final int intakePct;
  final List<ProjectedBall> allValidBalls;

  const SteeringAdvice({
    required this.headline,
    required this.detail,
    required this.accent,
    this.targetBall,
    this.bearingRad,
    required this.leftPct,
    required this.rightPct,
    required this.intakePct,
    required this.allValidBalls,
  });
}

SteeringAdvice computeSteeringAdvice({
  required VisionFrame? frame,
  required CameraPose pose,
  int maxSpeedPct = 85,
}) {
  final geom = CourtGeometry(pose);
  if (frame == null) {
    return const SteeringAdvice(
      headline: 'TAP START CAMERA',
      detail: 'Point at court to detect balls & steering vector',
      accent: Color(0xFF94A3B8),
      leftPct: 0,
      rightPct: 0,
      intakePct: 0,
      allValidBalls: [],
    );
  }

  final nets = frame.detections
      .where((d) => d.cls == DetectionClass.tennisNet && d.confidence >= 0.4)
      .toList();

  double? closestPersonM;
  for (final d in frame.detections) {
    if (d.cls == DetectionClass.person && d.confidence >= 0.35) {
      final gp = geom.projectToGround(d.cx, d.bottom, frame.imu);
      if (gp != null) {
        final dist = gp.distanceFromIntakeM;
        if (closestPersonM == null || dist < closestPersonM) {
          closestPersonM = dist;
        }
      }
    }
  }

  final balls = <ProjectedBall>[];
  for (final d in frame.detections) {
    if (d.cls != DetectionClass.tennisBall || d.confidence < 0.35) continue;
    if (geom.isAboveHorizon(d.cx, d.bottom, frame.imu)) continue;
    if (isBallBeyondOrInsideNet(d, nets)) continue;
    final gp = geom.projectToGround(d.cx, d.bottom, frame.imu);
    if (gp == null || gp.forwardFromIntakeM < -0.1) continue;
    balls.add(ProjectedBall(detection: d, ground: gp));
  }
  balls.sort((a, b) =>
      a.ground.distanceFromIntakeM.compareTo(b.ground.distanceFromIntakeM));

  if (closestPersonM != null && closestPersonM <= 1.35) {
    return SteeringAdvice(
      headline: '⚠ PERSON STOP (${closestPersonM.toStringAsFixed(1)} m)',
      detail: 'L: 0%  R: 0%  Belt: OFF',
      accent: const Color(0xFFFF3B30),
      leftPct: 0,
      rightPct: 0,
      intakePct: 0,
      allValidBalls: balls,
    );
  }

  final clampedMax = maxSpeedPct.clamp(30, 100);
  final personSlow =
      closestPersonM != null && closestPersonM <= 2.20;
  final effectiveMax = personSlow ? math.min(clampedMax, 30) : clampedMax;

  if (balls.isEmpty) {
    if (frame.farBallBearingRad != null && frame.farBallBearingRad!.isFinite) {
      final b = frame.farBallBearingRad!;
      final deg = CourtGeometry.radToDeg(b);
      final steer = (b * 55.0).clamp(-35.0, 35.0);
      final fwd = (effectiveMax * 0.85).round();
      final l = (fwd + steer).round().clamp(-effectiveMax, effectiveMax);
      final r = (fwd - steer).round().clamp(-effectiveMax, effectiveMax);
      final dir = deg.abs() < 6
          ? '↑ FAR BALL AHEAD'
          : (deg < 0
              ? '← FAR LEFT ${deg.abs().toStringAsFixed(0)}°'
              : '→ FAR RIGHT ${deg.toStringAsFixed(0)}°');
      return SteeringAdvice(
        headline: dir,
        detail:
            '${personSlow ? "PERSON SLOW · " : ""}Far-strip explore · L:$l% R:$r% Belt:OFF',
        accent: const Color(0xFFF59E0B),
        bearingRad: b,
        leftPct: l,
        rightPct: r,
        intakePct: 0,
        allValidBalls: const [],
      );
    }
    final scanTurn = math.max(35, (clampedMax * 0.48).round());
    return SteeringAdvice(
      headline: '↻ SCAN (NO BALL)',
      detail: 'L:+$scanTurn%  R:-$scanTurn%  Belt:OFF',
      accent: const Color(0xFF38BDF8),
      leftPct: scanTurn,
      rightPct: -scanTurn,
      intakePct: 0,
      allValidBalls: const [],
    );
  }

  final best = balls.first;
  final bearing = best.ground.bearingRad;
  final deg = CourtGeometry.radToDeg(bearing);
  final distM = best.ground.distanceFromIntakeM;
  final speedCap = (closestPersonM != null && closestPersonM <= 2.2) ? 30 : clampedMax;
  final steer = (bearing * 65.0).clamp(-45.0, 45.0);
  final approachSpd = math.min((clampedMax * 0.72).round(), speedCap);
  final base =
      best.ground.forwardFromIntakeM < 0.70 ? approachSpd : speedCap;
  final l = (base + steer).round().clamp(-speedCap, speedCap);
  final r = (base - steer).round().clamp(-speedCap, speedCap);
  final intake = best.ground.forwardFromIntakeM < 1.2 ? 100 : 0;

  final String dirLabel;
  if (deg.abs() < 6.0) {
    dirLabel = '↑ MOVE STRAIGHT · ${distM.toStringAsFixed(1)} m';
  } else if (deg < 0) {
    dirLabel = '← TURN LEFT ${deg.abs().toStringAsFixed(0)}° · ${distM.toStringAsFixed(1)} m';
  } else {
    dirLabel = '→ TURN RIGHT ${deg.toStringAsFixed(0)}° · ${distM.toStringAsFixed(1)} m';
  }

  return SteeringAdvice(
    headline: dirLabel,
    detail: 'L:$l%  R:$r%  Belt:${intake > 0 ? "ON" : "OFF"} · ${balls.length} ball(s)',
    accent: const Color(0xFFCCFF00),
    targetBall: best,
    bearingRad: bearing,
    leftPct: l,
    rightPct: r,
    intakePct: intake,
    allValidBalls: balls,
  );
}

enum _VisionLayoutMode { split, mapFull, camFull }

/// Handheld court-testing tab: live camera preview + bounding boxes + IMU horizon
/// + glowing steering vector arrow + live top-down seen-court & ball map.
class CourtVisionTestTab extends StatefulWidget {
  final BotController ctrl;

  const CourtVisionTestTab({super.key, required this.ctrl});

  @override
  State<CourtVisionTestTab> createState() => _CourtVisionTestTabState();
}

class _CourtVisionTestTabState extends State<CourtVisionTestTab> {
  _VisionLayoutMode _layoutMode = _VisionLayoutMode.split;
  int? _lastSpokenSeq;

  String get _mapButtonLabel => switch (_layoutMode) {
        _VisionLayoutMode.split => 'Map: Split',
        _VisionLayoutMode.mapFull => 'Map: Full',
        _VisionLayoutMode.camFull => 'Map: Off',
      };

  void _cycleLayoutMode() {
    setState(() {
      _layoutMode = switch (_layoutMode) {
        _VisionLayoutMode.split => _VisionLayoutMode.mapFull,
        _VisionLayoutMode.mapFull => _VisionLayoutMode.camFull,
        _VisionLayoutMode.camFull => _VisionLayoutMode.split,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final pose = ctrl.activeCameraPose;
    final frame = ctrl.latestVision;
    final advice = computeSteeringAdvice(
      frame: frame,
      pose: pose,
      maxSpeedPct: ctrl.driveMaxSpeedPct,
    );
    final isIosDevice = !kIsWeb && Platform.isIOS;

    if (ctrl.voiceCoaching && frame != null && frame.seq != _lastSpokenSeq) {
      _lastSpokenSeq = frame.seq;
      final cue = advice.headline.contains('PERSON')
          ? 'Stop'
          : (advice.headline.contains('LEFT')
              ? 'Left'
              : (advice.headline.contains('RIGHT')
                  ? 'Right'
                  : (advice.headline.contains('STRAIGHT')
                      ? 'Straight'
                      : 'No ball')));
      ctrl.maybeSpeakCoaching(cue);
    }

    Widget buildCameraPanel() {
      return Center(
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                // On desktop/tests (no iOS camera), tap anywhere to place a test ball!
                onTapDown: isIosDevice
                    ? null
                    : (details) {
                        final nx = (details.localPosition.dx /
                                constraints.maxWidth)
                            .clamp(0.05, 0.95);
                        final ny = (details.localPosition.dy /
                                constraints.maxHeight)
                            .clamp(0.05, 0.95);
                        ctrl.injectTestVisionFrame(VisionFrame(
                          seq: (ctrl.latestVision?.seq ?? 0) + 1,
                          timestampMs: DateTime.now().millisecondsSinceEpoch,
                          imu: ImuAttitude(
                              pitchDownDeg: pose.nominalPitchDownDeg),
                          detections: [
                            Detection(
                              cls: DetectionClass.tennisBall,
                              left: nx - 0.03,
                              top: ny - 0.04,
                              right: nx + 0.03,
                              bottom: ny + 0.04,
                              confidence: 0.90,
                            ),
                          ],
                        ));
                      },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (isIosDevice)
                      const UiKitView(
                          viewType: 'com.tennisbot/camera_preview')
                    else
                      Container(
                        color: const Color(0xFF0F2942),
                        child: const Center(
                          child: Text(
                            'Offline Preview — Tap anywhere to place test ball',
                            style:
                                TextStyle(color: Colors.white38, fontSize: 12),
                          ),
                        ),
                      ),
                    CustomPaint(
                      painter: CourtOverlayPainter(
                        frame: frame,
                        pose: pose,
                        advice: advice,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    }

    Widget buildMapPanel() {
      return Padding(
        padding: const EdgeInsets.all(4),
        child: CourtMapView(
          snapshot: ctrl.courtMapSnapshot,
          startPreset: ctrl.courtStartPreset,
          onCycleStartPreset: ctrl.cycleCourtStartPreset,
          onResetMap: ctrl.resetCourtMap,
        ),
      );
    }

    return SafeArea(
      child: Column(
        children: [
          // Top steering banner (readable outdoors)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: const Color(0xFF0A0A0A),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        advice.headline,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: advice.accent,
                        ),
                      ),
                      Text(
                        '${advice.detail} · ${ctrl.liveCourtLineCount} line(s) · ${ctrl.activeDetector} · ${ctrl.useUltraWide ? "0.5x" : "1x"} (${pose.hfovDeg.toStringAsFixed(0)}°)'
                        '${ctrl.liveFps > 0 ? " · ${ctrl.liveFps.toStringAsFixed(0)}fps/${ctrl.liveInferMs.toStringAsFixed(1)}ms" : ""}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'IMU ${ctrl.currentImu.pitchDownDeg.toStringAsFixed(0)}°',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: ctrl.tiltWithinTolerance
                            ? const Color(0xFFCCFF00)
                            : const Color(0xFFF59E0B),
                      ),
                    ),
                    if (ctrl.currentImu.rollDeg.abs() > 20)
                      const Text(
                        'HOLD LANDSCAPE',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFFF3B30)),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Live Camera + Live Top-Down Seen Court Map (responsive side-by-side in landscape!)
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (_layoutMode == _VisionLayoutMode.mapFull) {
                  return buildMapPanel();
                }
                if (_layoutMode == _VisionLayoutMode.camFull) {
                  return buildCameraPanel();
                }
                final isLandscape =
                    constraints.maxWidth > constraints.maxHeight &&
                        constraints.maxWidth >= 520;
                if (isLandscape) {
                  return Row(
                    children: [
                      Expanded(flex: 58, child: buildCameraPanel()),
                      Expanded(flex: 42, child: buildMapPanel()),
                    ],
                  );
                }
                return Column(
                  children: [
                    Expanded(flex: 52, child: buildCameraPanel()),
                    Expanded(flex: 48, child: buildMapPanel()),
                  ],
                );
              },
            ),
          ),

          // Bottom Compact Test Toolbar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            color: const Color(0xFF0A0A0A),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ctrl.visionRunning
                          ? const Color(0xFFFF9500)
                          : const Color(0xFFCCFF00),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                    ),
                    onPressed: ctrl.toggleStandaloneVision,
                    icon: Icon(
                        ctrl.visionRunning ? Icons.stop : Icons.videocam,
                        size: 16),
                    label:
                        Text(ctrl.visionRunning ? 'Stop Cam' : 'Start Cam'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: _cycleLayoutMode,
                    icon: const Icon(Icons.map_outlined, size: 16),
                    label: Text(_mapButtonLabel),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: ctrl.toggleLens,
                    child: Text('Lens: ${ctrl.useUltraWide ? "0.5x" : "1x"}'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: ctrl.cycleYellowPreset,
                    child: Text('Light: ${ctrl.yellowPreset}'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: () {
                      final next = ctrl.activeDetector == 'optic_yellow'
                          ? 'auto'
                          : 'optic_yellow';
                      ctrl.setDetectorMode(next);
                    },
                    child: Text(
                        'Det: ${ctrl.activeDetector == "optic_yellow" ? "Yellow" : "Auto"}'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: ctrl.cycleDriveSpeed,
                    child: Text('Spd: ${ctrl.driveMaxSpeedPct}%'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    icon: Icon(
                        ctrl.voiceCoaching ? Icons.volume_up : Icons.volume_off,
                        size: 16),
                    label: Text(ctrl.voiceCoaching ? 'Voice ON' : 'Voice'),
                    onPressed: ctrl.toggleVoiceCoaching,
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: ctrl.cycleHardwareProfile,
                    child: Text('Bot: ${ctrl.settings.hardwareProfile.label}'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: () {
                      final isTall = ctrl.settings.mountHeightM >= 0.36;
                      final prof = ctrl.settings.hardwareProfile;
                      ctrl.setMountPreset(
                        heightM: isTall ? 0.30 : prof.defaultMountHeightM,
                        pitchDownDeg:
                            isTall ? 21.0 : prof.defaultPitchDownDeg,
                      );
                    },
                    child: Text(
                      'Mount: ${ctrl.settings.mountHeightM.toStringAsFixed(2)}m/${ctrl.settings.nominalPitchDownDeg.toStringAsFixed(0)}°',
                    ),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    icon: const Icon(Icons.camera_alt_outlined, size: 16),
                    label: const Text('Snap 1920'),
                    onPressed: () async {
                      final file = await ctrl.captureFullResSnapshot(
                          tag: ctrl.useUltraWide ? 'court_05x' : 'court_1x');
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(file != null
                              ? 'Saved captures/$file'
                              : 'Start camera on iPhone to snap'),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CourtOverlayPainter extends CustomPainter {
  final VisionFrame? frame;
  final CameraPose pose;
  final SteeringAdvice advice;

  const CourtOverlayPainter({
    required this.frame,
    required this.pose,
    required this.advice,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 10 || size.height < 10) return;
    final geom = CourtGeometry(pose);
    final imu = frame?.imu ?? ImuAttitude(pitchDownDeg: pose.nominalPitchDownDeg);

    // 1. Cyan IMU Horizon Line (tilted with live roll!)
    final hyL = geom.horizonY(imu, x: 0.0) * size.height;
    final hyR = geom.horizonY(imu, x: 1.0) * size.height;
    final horizonPaint = Paint()
      ..color = const Color(0xFF22D3EE)
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(0, hyL), Offset(size.width, hyR), horizonPaint);

    // 2. 3 Amber Far-Strip Tile Boxes along Horizon
    final tilePaint = Paint()
      ..color = const Color(0x66F59E0B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (final t in geom.computeFarStripTiles(imu)) {
      canvas.drawRect(
        Rect.fromLTWH(
          t.left * size.width,
          t.top * size.height,
          t.width * size.width,
          t.height * size.height,
        ),
        tilePaint,
      );
    }

    // 2b. Projected Intake Funnel Corridor (backup-camera guide for 412mm V8.8 funnel)
    final corridorPaint = Paint()
      ..color = const Color(0x55CCFF00)
      ..strokeWidth = 1.6;
    final halfFunnelM = pose.funnelHalfWidthM;
    for (final side in [-1.0, 1.0]) {
      final near = _projectGroundToImage(
          geom, imu, side * halfFunnelM, pose.intakeForwardOffsetM + 0.15);
      final far = _projectGroundToImage(geom, imu, side * halfFunnelM, 3.0);
      if (near != null && far != null) {
        canvas.drawLine(
          Offset(near.dx * size.width, near.dy * size.height),
          Offset(far.dx * size.width, far.dy * size.height),
          corridorPaint,
        );
      }
    }

    // 2.5. Draw Detected Painted Court Lines (EKF landmarks)
    final lines = frame?.courtLines ?? const [];
    if (lines.isNotEmpty) {
      final linePaint = Paint()
        ..color = const Color(0xCC38BDF8)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      for (final seg in lines) {
        canvas.drawLine(
          Offset(seg.x0 * size.width, seg.y0 * size.height),
          Offset(seg.x1 * size.width, seg.y1 * size.height),
          linePaint,
        );
      }
    }

    // 3. Draw Bounding Boxes on All Detections
    final dets = frame?.detections ?? const [];
    for (final d in dets) {
      final isTarget = identical(d, advice.targetBall?.detection);
      final aboveHorizon = d.cls == DetectionClass.tennisBall &&
          geom.isAboveHorizon(d.cx, d.bottom, imu);
      final rect = Rect.fromLTRB(
        d.left * size.width,
        d.top * size.height,
        d.right * size.width,
        d.bottom * size.height,
      );
      final color = d.cls == DetectionClass.person
          ? const Color(0xFFFF3B30)
          : (d.cls == DetectionClass.ballBasket
              ? const Color(0xFFF59E0B)
              : (d.cls == DetectionClass.tennisNet
                  ? const Color(0xFF94A3B8)
                  : (aboveHorizon
                      ? const Color(0x8894A3B8)
                      : (isTarget
                          ? const Color(0xFFCCFF00)
                          : const Color(0xFF22C55E)))));
      canvas.drawRect(
        rect,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = isTarget ? 3.0 : 1.8,
      );

      final gp = aboveHorizon ? null : geom.projectToGround(d.cx, d.bottom, imu);
      final px640 = d.width * 640.0;
      final label = aboveHorizon
          ? 'SKY (ignored)'
          : (d.cls == DetectionClass.ballBasket
              ? (gp != null
                  ? 'BASKET ${gp.distanceFromIntakeM.toStringAsFixed(1)}m'
                  : 'BASKET')
              : (gp != null
                  ? '${gp.distanceFromIntakeM.toStringAsFixed(1)}m (${px640.toStringAsFixed(0)}px)'
                  : d.cls.name));
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            backgroundColor: const Color(0xAA000000),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final maxLabelX = math.max(0.0, size.width - tp.width);
      tp.paint(
        canvas,
        Offset(rect.left.clamp(0.0, maxLabelX),
            math.max(2.0, rect.top - tp.height - 2.0)),
      );
    }

    // 4. Glowing Steering Vector Arrow from bottom-center intake to target ball (or bearing)
    final origin = Offset(size.width * 0.5, size.height * 0.94);
    Offset? arrowTip;
    if (advice.targetBall != null) {
      final d = advice.targetBall!.detection;
      arrowTip = Offset(d.cx * size.width, d.cy * size.height);
    } else if (advice.bearingRad != null) {
      final b = advice.bearingRad!.clamp(-0.9, 0.9);
      final len = size.height * 0.42;
      arrowTip = Offset(
        origin.dx + math.sin(b) * len,
        origin.dy - math.cos(b) * len,
      );
    }

    if (arrowTip != null) {
      final vecPaint = Paint()
        ..color = advice.accent
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(origin, arrowTip, vecPaint);

      // Arrowhead
      final angle = math.atan2(arrowTip.dy - origin.dy, arrowTip.dx - origin.dx);
      const headLen = 16.0;
      final p1 = Offset(
        arrowTip.dx - headLen * math.cos(angle - 0.45),
        arrowTip.dy - headLen * math.sin(angle - 0.45),
      );
      final p2 = Offset(
        arrowTip.dx - headLen * math.cos(angle + 0.45),
        arrowTip.dy - headLen * math.sin(angle + 0.45),
      );
      canvas.drawLine(arrowTip, p1, vecPaint);
      canvas.drawLine(arrowTip, p2, vecPaint);
    }
  }

  static Offset? _projectGroundToImage(
    CourtGeometry geom,
    ImuAttitude imu,
    double lateralM,
    double forwardCamM,
  ) {
    if (forwardCamM <= 0.05) return null;
    final pose = geom.pose;
    final depressionRad = math.atan2(pose.mountHeightM, forwardCamM);
    final rayDown = depressionRad - imu.pitchDownDeg * math.pi / 180.0;
    if (rayDown.abs() >= math.pi * 0.45) return null;
    final vUnrolled = math.tan(rayDown);
    final uUnrolled = (lateralM + pose.intakeLateralOffsetM) / forwardCamM;
    final rollRad = imu.rollDeg * math.pi / 180.0;
    final cosR = math.cos(rollRad);
    final sinR = math.sin(rollRad);
    final u = uUnrolled * cosR - vUnrolled * sinR;
    final v = uUnrolled * sinR + vUnrolled * cosR;
    final nx = 0.5 + u / (2.0 * pose.tanHalfHfov);
    final ny = 0.5 + v / (2.0 * pose.tanHalfVfov);
    if (nx.isNaN || ny.isNaN || ny < 0.0 || ny > 1.05) return null;
    return Offset(nx.clamp(0.0, 1.0), ny.clamp(0.0, 1.0));
  }

  @override
  bool shouldRepaint(covariant CourtOverlayPainter old) => true;
}
