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
  bool _arMode = true;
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
                        arMode: _arMode,
                      ),
                    ),
                    if (ctrl.arRecording)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xCCFF3B30),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.fiber_manual_record,
                                  size: 10, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'REC AR',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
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
          onTapCourt: (xM, yM) =>
              ctrl.updateOperatorDraftPose(xM: xM, yM: yM),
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
                        '${advice.detail} · ${ctrl.livePaintedLineCount} line(s) · ${ctrl.liveFenceCount} fence · ${ctrl.activeDetector} · ${ctrl.useUltraWide ? "0.5x" : "1x"} (${pose.hfovDeg.toStringAsFixed(0)}°)'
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
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      foregroundColor: ctrl.arRecording
                          ? const Color(0xFFFF3B30)
                          : const Color(0xFFE2E8F0),
                      side: BorderSide(
                        color: ctrl.arRecording
                            ? const Color(0xFFFF3B30)
                            : Colors.white24,
                      ),
                    ),
                    onPressed: () async {
                      final msg = await ctrl.toggleArRecording();
                      if (!context.mounted || msg == null) return;
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(msg)));
                    },
                    icon: Icon(
                      ctrl.arRecording
                          ? Icons.stop_circle
                          : Icons.fiber_manual_record,
                      size: 16,
                      color: const Color(0xFFFF3B30),
                    ),
                    label: Text(ctrl.arRecording ? 'Stop Rec' : 'Rec AR'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: () => setState(() => _arMode = !_arMode),
                    icon: const Icon(Icons.view_in_ar, size: 16),
                    label: Text(_arMode ? 'AR: Full' : 'AR: HUD'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: ctrl.toggleAutoCaptureHardExamples,
                    icon: Icon(
                      ctrl.autoCaptureHardExamples
                          ? Icons.auto_awesome
                          : Icons.auto_awesome_outlined,
                      size: 16,
                      color: ctrl.autoCaptureHardExamples
                          ? const Color(0xFF00E676)
                          : Colors.white54,
                    ),
                    label: Text(
                      ctrl.autoCaptureHardExamples
                          ? 'AutoLog: ${ctrl.hardExampleCount}'
                          : 'AutoLog: OFF',
                    ),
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
  final bool arMode;

  const CourtOverlayPainter({
    required this.frame,
    required this.pose,
    required this.advice,
    this.arMode = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 10 || size.height < 10) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    try {
      _paintClipped(canvas, size);
    } finally {
      canvas.restore();
    }
  }

  void _paintClipped(Canvas canvas, Size size) {
    final geom = CourtGeometry(pose);
    final imu = frame?.imu ?? ImuAttitude(pitchDownDeg: pose.nominalPitchDownDeg);

    // 1. AR Ground-Plane Perspective Grid & Distance Arcs (1m, 2m, 4m, 6m)
    if (arMode) {
      _drawArCourtFloorGrid(canvas, size, geom, imu);
    }

    // 2. Cyan IMU Horizon Line (tilted with live roll!)
    final hyL = geom.horizonY(imu, x: 0.0) * size.height;
    final hyR = geom.horizonY(imu, x: 1.0) * size.height;
    final horizonPaint = Paint()
      ..color = const Color(0xAA22D3EE)
      ..strokeWidth = 1.4;
    canvas.drawLine(Offset(0, hyL), Offset(size.width, hyR), horizonPaint);

    // 3. 3 Amber Far-Strip Tile Boxes along Horizon (subtle in AR mode)
    final tilePaint = Paint()
      ..color = arMode ? const Color(0x38F59E0B) : const Color(0x66F59E0B)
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

    // 4. Projected Intake Funnel Corridor (backup-camera guide for robot width)
    _drawFunnelCorridor(canvas, size, geom, imu);

    // 5. Detected Painted Court Lines (cls == 0) & 3D AR Fence Wall Curtains (cls == 1)
    final lines = frame?.courtLines ?? const [];
    for (final seg in lines) {
      if (!seg.x0.isFinite ||
          !seg.y0.isFinite ||
          !seg.x1.isFinite ||
          !seg.y1.isFinite) {
        continue;
      }
      final a = Offset(seg.x0 * size.width, seg.y0 * size.height);
      final b = Offset(seg.x1 * size.width, seg.y1 * size.height);
      if (seg.cls == 1) {
        _drawFenceCurtain(canvas, size, geom, imu, seg, a, b);
      } else {
        if (arMode) {
          canvas.drawLine(
            a,
            b,
            Paint()
              ..color = const Color(0x4438BDF8)
              ..strokeWidth = 7.0
              ..strokeCap = StrokeCap.round,
          );
        }
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = const Color(0xDD38BDF8)
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // 6. AR Curved Drive Path Ribbon on the court floor toward locked target ball
    if (arMode && advice.targetBall != null) {
      _drawArDriveRibbon(canvas, size, geom, imu, advice.targetBall!);
    }

    // 7. Detections: AR 3D Ground Rings, Safety Zones, Corner Reticles & Floating Pills
    final dets = frame?.detections ?? const [];
    for (final d in dets) {
      if (!d.left.isFinite ||
          !d.right.isFinite ||
          !d.top.isFinite ||
          !d.bottom.isFinite ||
          d.left > d.right ||
          d.top > d.bottom) {
        continue;
      }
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
                  ? const Color(0xFFF97316)
                  : (aboveHorizon
                      ? const Color(0x8894A3B8)
                      : (isTarget
                          ? const Color(0xFFCCFF00)
                          : const Color(0xFF22C55E)))));

      final gp = aboveHorizon ? null : geom.projectToGround(d.cx, d.bottom, imu);

      if (arMode && gp != null) {
        if (d.cls == DetectionClass.person) {
          // Red 1.35 m STOP halo + amber 2.20 m SLOW halo painted flat on the court floor!
          _drawGroundCircle(
            canvas,
            size,
            geom,
            imu,
            gp.lateralM,
            gp.forwardFromCameraM,
            2.20,
            fill: const Color(0x18F59E0B),
            stroke: const Color(0x88F59E0B),
            strokeWidth: 1.4,
          );
          _drawGroundCircle(
            canvas,
            size,
            geom,
            imu,
            gp.lateralM,
            gp.forwardFromCameraM,
            1.35,
            fill: const Color(0x30FF3B30),
            stroke: const Color(0xDDFF3B30),
            strokeWidth: 2.0,
          );
        } else if (d.cls == DetectionClass.ballBasket) {
          // 1.08 m standing-basket spill-ball keep-out zone on the court floor
          _drawGroundCircle(
            canvas,
            size,
            geom,
            imu,
            gp.lateralM,
            gp.forwardFromCameraM,
            1.08,
            fill: const Color(0x22F59E0B),
            stroke: const Color(0xCCF59E0B),
            strokeWidth: 1.8,
          );
        } else if (d.cls == DetectionClass.tennisNet) {
          // Translucent orange AR net caution strip along detected net box
          canvas.drawRect(
            rect,
            Paint()..color = const Color(0x28F97316),
          );
        } else if (d.cls == DetectionClass.tennisBall) {
          // Foreshortened AR target ring sitting flat under the ball on the court
          _drawGroundCircle(
            canvas,
            size,
            geom,
            imu,
            gp.lateralM,
            gp.forwardFromCameraM,
            isTarget ? 0.16 : 0.11,
            fill: isTarget ? const Color(0x30CCFF00) : const Color(0x1E22C55E),
            stroke: color,
            strokeWidth: isTarget ? 2.2 : 1.4,
          );
          if (isTarget) {
            _drawGroundCircle(
              canvas,
              size,
              geom,
              imu,
              gp.lateralM,
              gp.forwardFromCameraM,
              0.28,
              fill: null,
              stroke: const Color(0x77CCFF00),
              strokeWidth: 1.2,
            );
          }
        }
      }

      if (arMode) {
        _drawCornerReticle(canvas, rect, color, isTarget ? 2.8 : 1.8);
      } else {
        canvas.drawRect(
          rect,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = isTarget ? 3.0 : 1.8,
        );
      }

      final px640 = d.width * 640.0;
      final label = aboveHorizon
          ? 'SKY (ignored)'
          : (d.cls == DetectionClass.ballBasket
              ? (gp != null
                  ? 'BASKET ${gp.distanceFromIntakeM.toStringAsFixed(1)}m'
                  : 'BASKET')
              : (d.cls == DetectionClass.person
                  ? (gp != null
                      ? 'PERSON ${gp.distanceFromIntakeM.toStringAsFixed(1)}m'
                      : 'PERSON')
                  : (d.cls == DetectionClass.tennisNet
                      ? (gp != null
                          ? 'NET ${gp.distanceFromIntakeM.toStringAsFixed(1)}m'
                          : 'NET')
                      : (gp != null
                          ? (arMode
                              ? '${gp.distanceFromIntakeM.toStringAsFixed(1)}m'
                              : '${gp.distanceFromIntakeM.toStringAsFixed(1)}m (${px640.toStringAsFixed(0)}px)')
                          : d.cls.name))));
      _drawPill(
        canvas,
        size,
        label,
        Offset(rect.left, math.max(2.0, rect.top - 18.0)),
        color,
      );
    }

    // 8. Glowing Steering Vector Arrow (HUD mode or far-bearing explore hint)
    if (!arMode || advice.targetBall == null) {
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

        final angle =
            math.atan2(arrowTip.dy - origin.dy, arrowTip.dx - origin.dx);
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
  }

  void _drawArCourtFloorGrid(
    Canvas canvas,
    Size size,
    CourtGeometry geom,
    ImuAttitude imu,
  ) {
    final arcPaint = Paint()
      ..color = const Color(0x3A22D3EE)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    final lanePaint = Paint()
      ..color = const Color(0x2422D3EE)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    // Lateral floor perspective lanes (-1.5m, -0.75m, 0m, +0.75m, +1.5m)
    for (final lat in [-1.5, -0.75, 0.0, 0.75, 1.5]) {
      final path = Path();
      bool started = false;
      for (int i = 0; i <= 10; i++) {
        final fwd = 0.6 + 5.4 * (i / 10.0);
        final p = _projectGroundToImage(geom, imu, lat, fwd);
        if (p == null) continue;
        final px = Offset(p.dx * size.width, p.dy * size.height);
        if (!started) {
          path.moveTo(px.dx, px.dy);
          started = true;
        } else {
          path.lineTo(px.dx, px.dy);
        }
      }
      if (started) canvas.drawPath(path, lanePaint);
    }

    // Distance range arcs at 1m, 2m, 4m, 6m ahead of intake
    for (final distM in [1.0, 2.0, 4.0, 6.0]) {
      final path = Path();
      bool started = false;
      Offset? labelPos;
      for (int i = -10; i <= 10; i++) {
        final ang = (i / 10.0) * 0.72; // +/- ~41 deg sweep
        final lat = distM * math.sin(ang);
        final fwd = pose.intakeForwardOffsetM + distM * math.cos(ang);
        final p = _projectGroundToImage(geom, imu, lat, fwd);
        if (p == null) continue;
        final px = Offset(p.dx * size.width, p.dy * size.height);
        if (!started) {
          path.moveTo(px.dx, px.dy);
          started = true;
        } else {
          path.lineTo(px.dx, px.dy);
        }
        if (i == 6) labelPos = px;
      }
      if (started) {
        canvas.drawPath(path, arcPaint);
        if (labelPos != null && size.width >= 140) {
          final tp = TextPainter(
            text: TextSpan(
              text: '${distM.toStringAsFixed(0)}m',
              style: const TextStyle(
                color: Color(0x9967E8F9),
                fontSize: 9.5,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w600,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final lx = labelPos.dx
              .clamp(2.0, math.max(2.0, size.width - tp.width - 2.0))
              .toDouble();
          final ly = (labelPos.dy - tp.height - 1.0)
              .clamp(2.0, math.max(2.0, size.height - tp.height - 2.0))
              .toDouble();
          tp.paint(canvas, Offset(lx, ly));
        }
      }
    }
  }

  void _drawFunnelCorridor(
    Canvas canvas,
    Size size,
    CourtGeometry geom,
    ImuAttitude imu,
  ) {
    final halfFunnelM = pose.funnelHalfWidthM;
    final nearL = _projectGroundToImage(
        geom, imu, -halfFunnelM, pose.intakeForwardOffsetM + 0.15);
    final nearR = _projectGroundToImage(
        geom, imu, halfFunnelM, pose.intakeForwardOffsetM + 0.15);
    final farL = _projectGroundToImage(geom, imu, -halfFunnelM, 2.8);
    final farR = _projectGroundToImage(geom, imu, halfFunnelM, 2.8);

    if (arMode && nearL != null && nearR != null && farL != null && farR != null) {
      final poly = Path()
        ..moveTo(nearL.dx * size.width, nearL.dy * size.height)
        ..lineTo(farL.dx * size.width, farL.dy * size.height)
        ..lineTo(farR.dx * size.width, farR.dy * size.height)
        ..lineTo(nearR.dx * size.width, nearR.dy * size.height)
        ..close();
      canvas.drawPath(poly, Paint()..color = const Color(0x16CCFF00));
    }

    final corridorPaint = Paint()
      ..color = const Color(0x66CCFF00)
      ..strokeWidth = 1.6;
    if (nearL != null && farL != null) {
      canvas.drawLine(
        Offset(nearL.dx * size.width, nearL.dy * size.height),
        Offset(farL.dx * size.width, farL.dy * size.height),
        corridorPaint,
      );
    }
    if (nearR != null && farR != null) {
      canvas.drawLine(
        Offset(nearR.dx * size.width, nearR.dy * size.height),
        Offset(farR.dx * size.width, farR.dy * size.height),
        corridorPaint,
      );
    }
  }

  void _drawFenceCurtain(
    Canvas canvas,
    Size size,
    CourtGeometry geom,
    ImuAttitude imu,
    CourtLineImageSeg seg,
    Offset a,
    Offset b,
  ) {
    final midX = 0.5 * (seg.x0 + seg.x1);
    final midY = 0.5 * (seg.y0 + seg.y1);
    final midGp = geom.projectToGround(midX, midY, imu);
    final distM = midGp?.distanceFromIntakeM;

    if (arMode) {
      final wallH = distM != null && distM > 0.3
          ? (size.height * 0.20 / (distM / 3.5)).clamp(16.0, size.height * 0.30)
          : size.height * 0.14;
      final aTop = Offset(a.dx, math.max(0.0, a.dy - wallH));
      final bTop = Offset(b.dx, math.max(0.0, b.dy - wallH));

      final wallPath = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(bTop.dx, bTop.dy)
        ..lineTo(aTop.dx, aTop.dy)
        ..close();
      final bounds = wallPath.getBounds();
      if (bounds.height > 1.0) {
        canvas.drawPath(
          wallPath,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Color(0x66F97316), Color(0x0CF97316)],
            ).createShader(bounds),
        );
      }
      // Subtle vertical AR fence posts across the detected fence ribbon
      final postPaint = Paint()
        ..color = const Color(0x55FB923C)
        ..strokeWidth = 1.2;
      for (int i = 0; i <= 4; i++) {
        final t = i / 4.0;
        final bx = a.dx + (b.dx - a.dx) * t;
        final by = a.dy + (b.dy - a.dy) * t;
        final tx = aTop.dx + (bTop.dx - aTop.dx) * t;
        final ty = aTop.dy + (bTop.dy - aTop.dy) * t;
        canvas.drawLine(Offset(bx, by), Offset(tx, ty), postPaint);
      }
      canvas.drawLine(
        aTop,
        bTop,
        Paint()
          ..color = const Color(0x88FB923C)
          ..strokeWidth = 1.4,
      );
    }

    // Crisp glowing orange fence-base laser line
    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = const Color(0x55F97316)
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = const Color(0xFFFF7A1A)
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round,
    );

    final midPx = Offset(0.5 * (a.dx + b.dx), 0.5 * (a.dy + b.dy));
    final badge = distM != null
        ? 'FENCE ${distM.toStringAsFixed(1)}m'
        : 'FENCE';
    _drawPill(
      canvas,
      size,
      badge,
      Offset(midPx.dx - 32.0, math.max(2.0, midPx.dy - 22.0)),
      const Color(0xFFFB923C),
    );
  }

  void _drawArDriveRibbon(
    Canvas canvas,
    Size size,
    CourtGeometry geom,
    ImuAttitude imu,
    ProjectedBall target,
  ) {
    final endLat = target.ground.lateralM;
    final endFwd = target.ground.forwardFromCameraM;
    final startFwd = math.max(0.25, pose.intakeForwardOffsetM + 0.15);
    if (!endLat.isFinite || !endFwd.isFinite || endFwd <= startFwd + 0.08) {
      return;
    }

    // Smooth quadratic Bezier on the court plane: leaves intake straight ahead, curves to ball
    final ctrlLat = 0.20 * endLat;
    final ctrlFwd = startFwd + 0.55 * (endFwd - startFwd);

    final leftPts = <Offset>[];
    final rightPts = <Offset>[];
    final centerPts = <Offset>[];

    const steps = 16;
    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final omt = 1.0 - t;
      final lat = omt * omt * 0.0 + 2 * omt * t * ctrlLat + t * t * endLat;
      final fwd = omt * omt * startFwd + 2 * omt * t * ctrlFwd + t * t * endFwd;
      final dLat = 2 * omt * (ctrlLat - 0.0) + 2 * t * (endLat - ctrlLat);
      final dFwd = 2 * omt * (ctrlFwd - startFwd) + 2 * t * (endFwd - ctrlFwd);
      final norm = math.sqrt(dLat * dLat + dFwd * dFwd);
      if (norm < 1e-4) continue;
      // Right perpendicular on court plane
      final pLat = dFwd / norm;
      final pFwd = -dLat / norm;
      final halfW = (pose.funnelHalfWidthM * 0.85) * (1.0 - 0.45 * t);

      final cProj = _projectGroundToImage(geom, imu, lat, fwd);
      final lProj = _projectGroundToImage(
          geom, imu, lat - pLat * halfW, math.max(0.15, fwd - pFwd * halfW));
      final rProj = _projectGroundToImage(
          geom, imu, lat + pLat * halfW, math.max(0.15, fwd + pFwd * halfW));

      if (cProj != null) {
        centerPts.add(Offset(cProj.dx * size.width, cProj.dy * size.height));
      }
      if (lProj != null && rProj != null) {
        leftPts.add(Offset(lProj.dx * size.width, lProj.dy * size.height));
        rightPts.add(Offset(rProj.dx * size.width, rProj.dy * size.height));
      }
    }

    if (leftPts.length >= 2 && rightPts.length == leftPts.length) {
      final ribbon = Path()..moveTo(leftPts.first.dx, leftPts.first.dy);
      for (int i = 1; i < leftPts.length; i++) {
        ribbon.lineTo(leftPts[i].dx, leftPts[i].dy);
      }
      for (int i = rightPts.length - 1; i >= 0; i--) {
        ribbon.lineTo(rightPts[i].dx, rightPts[i].dy);
      }
      ribbon.close();
      canvas.drawPath(
        ribbon,
        Paint()..color = advice.accent.withValues(alpha: 0.22),
      );
      canvas.drawPath(
        ribbon,
        Paint()
          ..color = advice.accent.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );

      // Draw 3 crisp directional floor chevrons inside the AR path ribbon
      final chevPaint = Paint()
        ..color = advice.accent
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (final idx in [4, 8, 12]) {
        if (idx + 1 < leftPts.length && idx + 1 < centerPts.length) {
          final chev = Path()
            ..moveTo(
              0.7 * leftPts[idx].dx + 0.3 * centerPts[idx].dx,
              0.7 * leftPts[idx].dy + 0.3 * centerPts[idx].dy,
            )
            ..lineTo(centerPts[idx + 1].dx, centerPts[idx + 1].dy)
            ..lineTo(
              0.7 * rightPts[idx].dx + 0.3 * centerPts[idx].dx,
              0.7 * rightPts[idx].dy + 0.3 * centerPts[idx].dy,
            );
          canvas.drawPath(chev, chevPaint);
        }
      }
    }

    if (centerPts.length >= 2) {
      final cPath = Path()..moveTo(centerPts.first.dx, centerPts.first.dy);
      for (int i = 1; i < centerPts.length; i++) {
        cPath.lineTo(centerPts[i].dx, centerPts[i].dy);
      }
      canvas.drawPath(
        cPath,
        Paint()
          ..color = advice.accent
          ..strokeWidth = 2.6
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawGroundCircle(
    Canvas canvas,
    Size size,
    CourtGeometry geom,
    ImuAttitude imu,
    double centerLatM,
    double centerFwdM,
    double radiusM, {
    required Color? fill,
    required Color stroke,
    required double strokeWidth,
  }) {
    final pts = <Offset>[];
    const segs = 20;
    for (int i = 0; i < segs; i++) {
      final a = (2.0 * math.pi * i) / segs;
      final fwd = centerFwdM + radiusM * math.cos(a);
      if (fwd <= 0.15) continue;
      final lat = centerLatM + radiusM * math.sin(a);
      final p = _projectGroundToImage(geom, imu, lat, fwd);
      if (p != null) {
        pts.add(Offset(p.dx * size.width, p.dy * size.height));
      }
    }
    if (pts.length < 4) return;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    path.close();
    if (fill != null) {
      canvas.drawPath(path, Paint()..color = fill);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
  }

  void _drawCornerReticle(
    Canvas canvas,
    Rect rect,
    Color color,
    double strokeWidth,
  ) {
    final p = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final c = math.min(12.0, math.min(rect.width, rect.height) * 0.35);
    if (c < 2.0) {
      canvas.drawRect(rect, p);
      return;
    }
    // Top-left
    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(c, 0), p);
    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(0, c), p);
    // Top-right
    canvas.drawLine(rect.topRight, rect.topRight + Offset(-c, 0), p);
    canvas.drawLine(rect.topRight, rect.topRight + Offset(0, c), p);
    // Bottom-left
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + Offset(c, 0), p);
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + Offset(0, -c), p);
    // Bottom-right
    canvas.drawLine(rect.bottomRight, rect.bottomRight + Offset(-c, 0), p);
    canvas.drawLine(rect.bottomRight, rect.bottomRight + Offset(0, -c), p);
  }

  void _drawPill(
    Canvas canvas,
    Size size,
    String text,
    Offset pos,
    Color color,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pillW = tp.width + 8.0;
    final pillH = tp.height + 4.0;
    final maxX = math.max(0.0, size.width - pillW);
    final maxY = math.max(0.0, size.height - pillH);
    final x = pos.dx.clamp(0.0, maxX).toDouble();
    final y = pos.dy.clamp(0.0, maxY).toDouble();
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, pillW, pillH),
      const Radius.circular(4),
    );
    canvas.drawRRect(rrect, Paint()..color = const Color(0xBB0A0F1A));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    tp.paint(canvas, Offset(x + 4.0, y + 2.0));
  }

  static Offset? _projectGroundToImage(
    CourtGeometry geom,
    ImuAttitude imu,
    double lateralM,
    double forwardCamM,
  ) {
    if (!lateralM.isFinite || !forwardCamM.isFinite || forwardCamM <= 0.05) {
      return null;
    }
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
    if (!nx.isFinite || !ny.isFinite || ny < 0.0 || ny > 1.05) return null;
    return Offset(nx.clamp(0.0, 1.0), ny.clamp(0.0, 1.0));
  }

  @override
  bool shouldRepaint(covariant CourtOverlayPainter old) => true;
}
