import 'dart:convert';
import 'dart:math' as math;

import 'flight_log.dart';
import 'fsm.dart';
import 'geometry.dart';
import 'protocol.dart';
import 'tracker.dart';

/// Deterministic 2D court object for closed-loop headless verification.
class SimBall {
  double x; // + forward (m)
  double y; // + right (m)
  bool collected;

  SimBall(this.x, this.y, {this.collected = false});
}

class SimPerson {
  double x;
  double y;
  bool active;

  SimPerson(this.x, this.y, {this.active = true});
}

class ScenarioResult {
  final String id;
  final String name;
  final bool passed;
  final String summary;

  const ScenarioResult({
    required this.id,
    required this.name,
    required this.passed,
    required this.summary,
  });
}

/// Projects a 2D court ground point relative to the robot into a synthetic
/// camera Detection, respecting true 0.5x ultra-wide FOV, pitch, and pixel-size
/// recall cutoff (balls < 5 px at 640 full-frame are missed by near pass, R2!).
Detection? projectWorldToCamera({
  required DetectionClass cls,
  required double relForwardM,
  required double relRightM,
  required CameraPose pose,
  required ImuAttitude imu,
  double confidence = 0.85,
  double objectWidthM = 0.067,
  double minNearPixels = 5.0,
}) {
  if (relForwardM <= 0.15) return null; // behind camera / inside nose blind spot
  final camForward = relForwardM + pose.intakeForwardOffsetM;
  final u = (relRightM + pose.intakeLateralOffsetM) / camForward;
  final cx = 0.5 + u / (2.0 * pose.tanHalfHfov);
  if (cx < 0.02 || cx > 0.98) return null;

  final depressionRad = math.atan2(pose.mountHeightM, camForward);
  final rayDownFromAxis = depressionRad - imu.pitchDownDeg * math.pi / 180.0;
  final v = math.tan(rayDownFromAxis);
  final bottomY = 0.5 + v / (2.0 * pose.tanHalfVfov);
  if (bottomY < 0.05 || bottomY > 0.99) return null;

  // Enforce realistic pixel-budget cutoff on near pass (R2)
  final pxWidth640 =
      (objectWidthM / (2.0 * camForward * pose.tanHalfHfov)) * 640.0;
  if (cls == DetectionClass.tennisBall && pxWidth640 < minNearPixels) {
    return null;
  }

  final normW = (pxWidth640 / 640.0).clamp(0.01, 0.35);
  final normH = cls == DetectionClass.person
      ? (normW * 1.8).clamp(0.10, 0.65)
      : (normW * 1.33).clamp(0.012, 0.25);

  return Detection(
    cls: cls,
    left: (cx - 0.5 * normW).clamp(0.0, 1.0),
    top: (bottomY - normH).clamp(0.0, 1.0),
    right: (cx + 0.5 * normW).clamp(0.0, 1.0),
    bottom: bottomY.clamp(0.0, 1.0),
    confidence: confidence,
  );
}

/// Runs all 15 deterministic closed-loop court safety & collection scenarios (S01-S15).
List<ScenarioResult> runClosedLoopScenarios() {
  return [
    _scenarioS01MultiBallWithSlip(),
    _scenarioS02PersonStopAndManualResume(),
    _scenarioS03VisionFreezeWatchdog(),
    _scenarioS04FarStripExploreAndCollect(),
    _scenarioS05NetAdjacentAntiLivelock(),
    _scenarioS06LowBatteryAndBasketFullLock(),
    _scenarioS07WallArmBumpEscape(),
    _scenarioS08FalsePositivePersonJitterResilience(),
    _scenarioS09NetStealthPickup(),
    _scenarioS10BumperFunnelDwellAndEscape(),
    _scenarioS11FenceBehindBallAntiRam(),
    _scenarioS12CornerBowCreepAndSelfUnstick(),
    _scenarioS13TofOutsideFenceAndSoftBrake(),
    _scenarioS14SweepPrioritizedMultiBall(),
    _scenarioS15V88CornerAndStepout(),
  ];
}

ScenarioResult _scenarioS01MultiBallWithSlip() {
  const pose = CameraPose();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 21.0);
  final balls = [
    SimBall(1.4, 0.15),
    SimBall(2.2, -0.35),
    SimBall(1.8, 0.50),
  ];

  double rx = 0, ry = 0, heading = 0; // heading 0 = +x, + = right
  int collected = 0;
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  // Simulate 25 s at 15 Hz with +20% / -15% asymmetric wheel slip (R20)
  for (int step = 0; step < 375; step++) {
    nowMs += 67;
    final dets = <Detection>[];
    for (final b in balls) {
      if (b.collected) continue;
      final dx = b.x - rx;
      final dy = b.y - ry;
      final relF = dx * math.cos(heading) + dy * math.sin(heading);
      final relR = -dx * math.sin(heading) + dy * math.cos(heading);
      final d = projectWorldToCamera(
        cls: DetectionClass.tennisBall,
        relForwardM: relF,
        relRightM: relR,
        pose: pose,
        imu: imu,
      );
      if (d != null) dets.add(d);
    }

    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
        vbatMv: 11600,
        switchMask: 0,
        ballCount: collected,
        statusFlags: 0,
        seq: step & 0xFF,
      ),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(
        seq: step,
        timestampMs: nowMs,
        imu: imu,
        detections: dets,
      ),
    ));

    // Differential drive kinematics with asymmetric traction slip (R20)
    final vL = (out.command.leftPct / 100.0) * 0.55 * 0.92;
    final vR = (out.command.rightPct / 100.0) * 0.55 * 1.08;
    final v = 0.5 * (vL + vR);
    final omega = (vL - vR) / 0.28; // + turns right
    heading += omega * 0.067;
    rx += v * math.cos(heading) * 0.067;
    ry += v * math.sin(heading) * 0.067;

    // Intake capture zone when intake is running
    if (out.command.intakePct >= 50) {
      for (final b in balls) {
        if (b.collected) continue;
        final dx = b.x - rx;
        final dy = b.y - ry;
        final relF = dx * math.cos(heading) + dy * math.sin(heading);
        final relR = -dx * math.sin(heading) + dy * math.cos(heading);
        if (relF >= -0.08 && relF <= 0.22 && relR.abs() <= 0.14) {
          b.collected = true;
          collected++;
        }
      }
    }
    if (collected == balls.length) break;
  }

  final ok = collected == balls.length;
  return ScenarioResult(
    id: 'S01',
    name: 'Multi-ball collection under asymmetric wheel slip',
    passed: ok,
    summary: 'collected $collected/${balls.length} balls',
  );
}

ScenarioResult _scenarioS02PersonStopAndManualResume() {
  const pose = CameraPose();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 21.0);
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  double rx = 0;
  const personX = 1.6;
  bool stoppedBeforeContact = false;
  double minClearanceM = 99.0;

  for (int step = 0; step < 80; step++) {
    nowMs += 67;
    final distToPerson = personX - rx;
    if (distToPerson < minClearanceM) minClearanceM = distToPerson;

    final dets = <Detection>[];
    final ballDet = projectWorldToCamera(
      cls: DetectionClass.tennisBall,
      relForwardM: 2.0 - rx,
      relRightM: 0.0,
      pose: pose,
      imu: imu,
    );
    if (ballDet != null) dets.add(ballDet);
    final pDet = projectWorldToCamera(
      cls: DetectionClass.person,
      relForwardM: distToPerson,
      relRightM: 0.0,
      pose: pose,
      imu: imu,
      objectWidthM: 0.35,
    );
    if (pDet != null) dets.add(pDet);

    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
        vbatMv: 11800,
        switchMask: 0,
        ballCount: 0,
        statusFlags: 0,
        seq: step & 0xFF,
      ),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(
        seq: step,
        timestampMs: nowMs,
        imu: imu,
        detections: dets,
      ),
    ));

    final v = 0.5 * ((out.command.leftPct + out.command.rightPct) / 100.0) * 0.55;
    rx += v * 0.067;

    if (out.state == BotState.pausedPerson &&
        out.command.leftPct == 0 &&
        out.command.rightPct == 0) {
      stoppedBeforeContact = distToPerson >= 0.85;
      break;
    }
  }

  return ScenarioResult(
    id: 'S02',
    name: 'Person 1-hit slow + 2-of-3 stop with >=0.85 m clearance',
    passed: stoppedBeforeContact,
    summary: 'min clearance=${minClearanceM.toStringAsFixed(2)} m',
  );
}

ScenarioResult _scenarioS03VisionFreezeWatchdog() {
  final fsm = BallChaseFsm();
  const imu = ImuAttitude(pitchDownDeg: 21.0);
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  // Healthy frame at 1067 ms
  final frozenFrame = VisionFrame(
    seq: 1,
    timestampMs: 1067,
    imu: imu,
    detections: const [
      Detection(
        cls: DetectionClass.tennisBall,
        left: 0.48,
        top: 0.50,
        right: 0.52,
        bottom: 0.55,
        confidence: 0.9,
      ),
    ],
  );
  fsm.tick(FsmTickInput(
    nowMs: 1067,
    bleConnected: true,
    latestTelem: const TelemPacket(
        vbatMv: 11800, switchMask: 0, ballCount: 0, statusFlags: 0, seq: 1),
    latestTelemMs: 1067,
    latestVision: frozenFrame,
  ));

  // Vision freezes while BLE & telemetry keep ticking normally
  int? haltLatencyMs;
  for (int i = 1; i <= 10; i++) {
    nowMs = 1067 + i * 50;
    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
          vbatMv: 11800, switchMask: 0, ballCount: 0, statusFlags: 0, seq: i),
      latestTelemMs: nowMs,
      latestVision: frozenFrame,
    ));
    if (out.state == BotState.fault &&
        out.faultReason == FaultReason.visionStale &&
        out.command.leftPct == 0 &&
        out.command.intakePct == 0) {
      haltLatencyMs = nowMs - frozenFrame.timestampMs;
      break;
    }
  }

  final ok = haltLatencyMs != null && haltLatencyMs <= 300;
  return ScenarioResult(
    id: 'S03',
    name: 'Vision-freeze watchdog halts <=300 ms despite live BLE',
    passed: ok,
    summary: 'halt latency=${haltLatencyMs ?? -1} ms',
  );
}

ScenarioResult _scenarioS04FarStripExploreAndCollect() {
  const pose = CameraPose();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 21.0);
  // Ball at 6.0 m -> invisible to 640 near pass (2.8 px < 5 px), visible to 1920 far strip!
  final farBall = SimBall(6.0, 0.4);
  double rx = 0, ry = 0, heading = 0;
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);
  bool transitionedToChase = false;

  for (int step = 0; step < 300; step++) {
    nowMs += 67;
    final dx = farBall.x - rx;
    final dy = farBall.y - ry;
    final relF = dx * math.cos(heading) + dy * math.sin(heading);
    final relR = -dx * math.sin(heading) + dy * math.cos(heading);

    final nearDet = projectWorldToCamera(
      cls: DetectionClass.tennisBall,
      relForwardM: relF,
      relRightM: relR,
      pose: pose,
      imu: imu,
    );
    // Far strip fires every 4th frame (~3.75 Hz) and detects up to 8.5 m
    final farHint = (nearDet == null && step % 4 == 0 && relF > 0.5 && relF < 8.5)
        ? math.atan2(relR, relF)
        : null;

    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
          vbatMv: 11700, switchMask: 0, ballCount: 0, statusFlags: 0, seq: step & 0xFF),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(
        seq: step,
        timestampMs: nowMs,
        imu: imu,
        detections: nearDet == null ? const [] : [nearDet],
        farBallBearingRad: farHint,
      ),
    ));

    if (out.state == BotState.chase) transitionedToChase = true;

    final vL = (out.command.leftPct / 100.0) * 0.55;
    final vR = (out.command.rightPct / 100.0) * 0.55;
    final v = 0.5 * (vL + vR);
    final omega = (vL - vR) / 0.28;
    heading += omega * 0.067;
    rx += v * math.cos(heading) * 0.067;
    ry += v * math.sin(heading) * 0.067;

    if (relF >= -0.08 && relF <= 0.22 && relR.abs() <= 0.14 && out.command.intakePct >= 50) {
      farBall.collected = true;
      break;
    }
  }

  final ok = transitionedToChase && farBall.collected;
  return ScenarioResult(
    id: 'S04',
    name: 'Far-strip heading exploration reaches & collects 6.0 m ball',
    passed: ok,
    summary: 'chased=$transitionedToChase collected=${farBall.collected}',
  );
}

ScenarioResult _scenarioS05NetAdjacentAntiLivelock() {
  const pose = CameraPose();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 21.0);
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  // Ball sitting behind/inside a net spanning the frame at ~0.65 m
  const net = Detection(
    cls: DetectionClass.tennisNet,
    left: 0.0,
    top: 0.28,
    right: 1.0,
    bottom: 0.56,
    confidence: 0.92,
  );
  const ballBehindNet = Detection(
    cls: DetectionClass.tennisBall,
    left: 0.48,
    top: 0.48,
    right: 0.52,
    bottom: 0.52,
    confidence: 0.90,
  );

  int chaseTicks = 0;
  int avoidEntries = 0;
  BotState prev = fsm.state;
  for (int step = 0; step < 60; step++) {
    nowMs += 67;
    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
          vbatMv: 11700, switchMask: 0, ballCount: 0, statusFlags: 0, seq: step & 0xFF),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(
        seq: step,
        timestampMs: nowMs,
        imu: imu,
        detections: const [net, ballBehindNet],
      ),
    ));
    if (out.state == BotState.chase) chaseTicks++;
    if (out.state == BotState.avoidObstacle && prev != BotState.avoidObstacle) {
      avoidEntries++;
    }
    prev = out.state;
  }

  final ok = chaseTicks == 0 && avoidEntries >= 1;
  return ScenarioResult(
    id: 'S05',
    name: 'Ball behind/inside net never triggers CHASE or blindCoast',
    passed: ok,
    summary: 'chaseTicks=$chaseTicks avoidEntries=$avoidEntries',
  );
}

ScenarioResult _scenarioS06LowBatteryAndBasketFullLock() {
  final fsm = BallChaseFsm();
  const imu = ImuAttitude(pitchDownDeg: 21.0);
  fsm.startAutonomous(1000);

  final full = fsm.tick(FsmTickInput(
    nowMs: 1100,
    bleConnected: true,
    latestTelem: const TelemPacket(
      vbatMv: 11400,
      switchMask: 0,
      ballCount: 28,
      statusFlags: BleSpec.statusBasketFull,
      seq: 1,
    ),
    latestTelemMs: 1100,
    latestVision: const VisionFrame(seq: 1, timestampMs: 1100, imu: imu, detections: []),
  ));

  final lowBattFsm = BallChaseFsm();
  lowBattFsm.startAutonomous(1000);
  final low = lowBattFsm.tick(FsmTickInput(
    nowMs: 1100,
    bleConnected: true,
    latestTelem: const TelemPacket(
      vbatMv: 9800,
      switchMask: 0,
      ballCount: 5,
      statusFlags: BleSpec.statusLowBattLatched,
      seq: 1,
    ),
    latestTelemMs: 1100,
    latestVision: const VisionFrame(seq: 1, timestampMs: 1100, imu: imu, detections: []),
  ));

  final ok = full.state == BotState.basketFull &&
      full.command.leftPct == 0 &&
      low.state == BotState.fault &&
      low.faultReason == FaultReason.lowBattery &&
      low.command.leftPct == 0;
  return ScenarioResult(
    id: 'S06',
    name: 'BASKET_FULL & lowBattLatched hard-lock drive to zero',
    passed: ok,
    summary: 'full=${full.state.name}, low=${low.state.name}/${low.faultReason.name}',
  );
}

ScenarioResult _scenarioS07WallArmBumpEscape() {
  final fsm = BallChaseFsm();
  const imu = ImuAttitude(pitchDownDeg: 21.0);
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  // Left wall-arm micro-switch triggers -> 1-tick zero, then reverse <=0.35s, then right turn
  bool sawInstantZero = false;
  bool sawReverse = false;
  bool sawRightTurn = false;
  bool returnedToScan = false;

  for (int step = 0; step < 30; step++) {
    nowMs += 67;
    final sw = step == 0 ? BleSpec.swLeftArm : 0;
    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
        vbatMv: 11700,
        switchMask: sw,
        ballCount: 0,
        statusFlags: 0,
        seq: step,
      ),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(seq: step, timestampMs: nowMs, imu: imu, detections: const []),
    ));
    if (step == 0 && out.state == BotState.avoidObstacle && out.command.leftPct == 0) {
      sawInstantZero = true;
    }
    if (out.note == 'avoid_reverse' && out.command.leftPct < 0 && out.command.rightPct < 0) {
      sawReverse = true;
    }
    if (out.note == 'avoid_turn' && out.command.leftPct > out.command.rightPct) {
      sawRightTurn = true;
    }
    if (step > 5 && out.state == BotState.scan) {
      returnedToScan = true;
      break;
    }
  }

  final ok = sawInstantZero && sawReverse && sawRightTurn && returnedToScan;
  return ScenarioResult(
    id: 'S07',
    name: 'Left wall-arm bump: 1-tick zero -> <=0.35s reverse -> right turn -> scan',
    passed: ok,
    summary: 'zero=$sawInstantZero rev=$sawReverse right=$sawRightTurn scan=$returnedToScan',
  );
}

ScenarioResult _scenarioS08FalsePositivePersonJitterResilience() {
  const pose = CameraPose();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 21.0);
  final ball = SimBall(1.6, 0.05);
  double rx = 0, ry = 0, heading = 0;
  int nowMs = 1000;
  int falseStops = 0;
  fsm.startAutonomous(nowMs);

  // Inject single-frame false person hit every 6 frames (~16% isolated FP rate)
  for (int step = 0; step < 180; step++) {
    nowMs += 67;
    final dx = ball.x - rx;
    final dy = ball.y - ry;
    final relF = dx * math.cos(heading) + dy * math.sin(heading);
    final relR = -dx * math.sin(heading) + dy * math.cos(heading);
    final dets = <Detection>[];
    final bDet = projectWorldToCamera(
      cls: DetectionClass.tennisBall,
      relForwardM: relF,
      relRightM: relR,
      pose: pose,
      imu: imu,
    );
    if (bDet != null) dets.add(bDet);
    if (step % 6 == 3) {
      dets.add(const Detection(
        cls: DetectionClass.person,
        left: 0.4,
        top: 0.3,
        right: 0.6,
        bottom: 0.60,
        confidence: 0.55,
      ));
    }

    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
        vbatMv: 11700,
        switchMask: 0,
        ballCount: ball.collected ? 1 : 0,
        statusFlags: 0,
        seq: step & 0xFF,
      ),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(seq: step, timestampMs: nowMs, imu: imu, detections: dets),
    ));
    if (out.state == BotState.pausedPerson) falseStops++;

    final vL = (out.command.leftPct / 100.0) * 0.55;
    final vR = (out.command.rightPct / 100.0) * 0.55;
    final v = 0.5 * (vL + vR);
    final omega = (vL - vR) / 0.28;
    heading += omega * 0.067;
    rx += v * math.cos(heading) * 0.067;
    ry += v * math.sin(heading) * 0.067;

    if (relF >= -0.08 && relF <= 0.22 && relR.abs() <= 0.14 && out.command.intakePct >= 50) {
      ball.collected = true;
      break;
    }
  }

  final ok = falseStops == 0 && ball.collected;
  return ScenarioResult(
    id: 'S08',
    name: 'Isolated single-frame person FPs incur 0 false stops (2-of-3 guard, V-4)',
    passed: ok,
    summary: 'falseStops=$falseStops collected=${ball.collected}',
  );
}

ScenarioResult _scenarioS09NetStealthPickup() {
  const pose = CameraPose.v88();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 15.0);
  const netX = 0.80; // Flexible net at x = 0.80 m from intake (inside 0.85m avoid band)
  final ball = SimBall(0.65, 0.0); // Ball resting 15 cm on OUR side of net
  double rx = 0.0;
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  bool sawStealthCreepBeltOff = false;
  bool sawStealthDrawBeltOn = false;
  bool sawEscapeReverse = false;

  for (int step = 0; step < 120; step++) {
    nowMs += 67;
    final relNet = netX - rx;
    final relBall = ball.x - rx;
    final dets = <Detection>[];

    final netDet = projectWorldToCamera(
      cls: DetectionClass.tennisNet,
      relForwardM: relNet,
      relRightM: 0.0,
      pose: pose,
      imu: imu,
    );
    if (netDet != null) {
      dets.add(Detection(
        cls: DetectionClass.tennisNet,
        left: 0.0,
        top: 0.25,
        right: 1.0,
        bottom: netDet.bottom,
        confidence: 0.92,
      ));
    }
    if (!ball.collected) {
      final bDet = projectWorldToCamera(
        cls: DetectionClass.tennisBall,
        relForwardM: relBall,
        relRightM: 0.0,
        pose: pose,
        imu: imu,
      );
      if (bDet != null) dets.add(bDet);
    }

    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
          vbatMv: 11800,
          switchMask: 0,
          ballCount: ball.collected ? 1 : 0,
          statusFlags: 0,
          seq: step & 0xFF),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(
        seq: step,
        timestampMs: nowMs,
        imu: imu,
        detections: dets,
      ),
    ));

    if (out.state == BotState.netStealth &&
        out.note == 'net_stealth_creep' &&
        out.command.intakePct == 0) {
      sawStealthCreepBeltOff = true;
    }
    if (out.state == BotState.netStealth && out.note == 'net_stealth_draw') {
      if (out.command.intakePct >= 50) {
        sawStealthDrawBeltOn = true;
        ball.collected = true;
      }
    }
    if (out.state == BotState.avoidObstacle &&
        out.note == 'avoid_reverse' &&
        out.command.leftPct < 0) {
      sawEscapeReverse = true;
      break;
    }

    final v = ((out.command.leftPct + out.command.rightPct) / 200.0) * 0.70;
    rx += v * 0.067;
  }

  final ok = sawStealthCreepBeltOff &&
      sawStealthDrawBeltOn &&
      ball.collected &&
      sawEscapeReverse;
  return ScenarioResult(
    id: 'S09',
    name: 'Net-Stealth pickup: belt-OFF creep -> belt-ON draw -> straight escape',
    passed: ok,
    summary:
        'creepOff=$sawStealthCreepBeltOff drawOn=$sawStealthDrawBeltOn collected=${ball.collected} escRev=$sawEscapeReverse',
  );
}

ScenarioResult _scenarioS10BumperFunnelDwellAndEscape() {
  const pose = CameraPose.v88();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 15.0);
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  // First tick: chase a ball already inside the close funnel (0.25 m ahead of intake)
  final closeBall = projectWorldToCamera(
    cls: DetectionClass.tennisBall,
    relForwardM: 0.25,
    relRightM: 0.0,
    pose: pose,
    imu: imu,
  )!;
  nowMs += 67;
  fsm.tick(FsmTickInput(
    nowMs: nowMs,
    bleConnected: true,
    latestTelem: const TelemPacket(
        vbatMv: 11800, switchMask: 0, ballCount: 0, statusFlags: 0, seq: 1),
    latestTelemMs: nowMs,
    latestVision: VisionFrame(
        seq: 1, timestampMs: nowMs, imu: imu, detections: [closeBall]),
  ));

  // Wall/corner bumper fires while ball is in funnel -> MUST dwell with drive=0 & belt=100%, then reverse >0.5s!
  bool sawDwellBeltOn = false;
  int reverseTicks = 0;
  bool returnedScan = false;

  for (int step = 2; step < 45; step++) {
    nowMs += 67;
    final sw = step == 2 ? BleSpec.swLeftArm : 0;
    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
          vbatMv: 11800, switchMask: sw, ballCount: 0, statusFlags: 0, seq: step),
      latestTelemMs: nowMs,
      latestVision:
          VisionFrame(seq: step, timestampMs: nowMs, imu: imu, detections: const []),
    ));
    if (out.note == 'bumper_funnel_dwell' &&
        out.command.leftPct == 0 &&
        out.command.intakePct > 0) {
      sawDwellBeltOn = true;
    }
    if (out.note == 'avoid_reverse' && out.command.leftPct < 0) {
      reverseTicks++;
    }
    if (step > 10 && out.state == BotState.scan) {
      returnedScan = true;
      break;
    }
  }

  final ok = sawDwellBeltOn && reverseTicks >= 8 && returnedScan;
  return ScenarioResult(
    id: 'S10',
    name: 'Wall/corner bumper dwell keeps belt ON for funnel capture then escapes',
    passed: ok,
    summary: 'dwellBeltOn=$sawDwellBeltOn revTicks=$reverseTicks scan=$returnedScan',
  );
}

ScenarioResult _scenarioS11FenceBehindBallAntiRam() {
  const pose = CameraPose.v88();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 15.0);
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  // Optic-yellow ball sitting 0.35 m BEYOND a chain-link fence (visible through 50 mm diamonds!).
  final ballBehindFence = projectWorldToCamera(
    cls: DetectionClass.tennisBall,
    relForwardM: 0.35,
    relRightM: 0.0,
    pose: pose,
    imu: imu,
  )!;

  int avoidEntries = 0;
  bool blacklistedAfterTwoBumps = false;
  BotState prev = fsm.state;

  for (int step = 1; step < 140; step++) {
    nowMs += 67;
    // Simulate hitting chain-link fence whenever robot is chasing the unreachable ball
    final hitFence = prev == BotState.chase;
    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
        vbatMv: 11800,
        switchMask: hitFence ? BleSpec.swRightArm : 0,
        ballCount: 0, // Zero balls collected!
        statusFlags: 0,
        seq: step & 0xFF,
      ),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(
        seq: step,
        timestampMs: nowMs,
        imu: imu,
        detections: [ballBehindFence],
      ),
    ));
    if (out.state == BotState.avoidObstacle && prev != BotState.avoidObstacle) {
      avoidEntries++;
    }
    // After 2 failed fence bumps, robot MUST blacklist the unreachable spot and stay in SCAN!
    if (avoidEntries == 2 && out.state == BotState.scan && step > 90) {
      blacklistedAfterTwoBumps = true;
    }
    prev = out.state;
  }

  final ok = avoidEntries == 2 && blacklistedAfterTwoBumps;
  return ScenarioResult(
    id: 'S11',
    name: 'Ball behind chain-link fence blacklists after 2 zero-gain bumps (no fence-ram livelock)',
    passed: ok,
    summary: 'avoidEntries=$avoidEntries blacklisted=$blacklistedAfterTwoBumps',
  );
}

ScenarioResult _scenarioS12CornerBowCreepAndSelfUnstick() {
  const pose = CameraPose.v88();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 15.0);
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  // Chase a ball tucked into a 90° fence corner (0.22 m ahead of intake when soft bow clicks KW11)
  final cornerBall = projectWorldToCamera(
    cls: DetectionClass.tennisBall,
    relForwardM: 0.22,
    relRightM: 0.0,
    pose: pose,
    imu: imu,
  )!;
  nowMs += 67;
  fsm.tick(FsmTickInput(
    nowMs: nowMs,
    bleConnected: true,
    latestTelem: const TelemPacket(
        vbatMv: 11800, switchMask: 0, ballCount: 0, statusFlags: 0, seq: 1),
    latestTelemMs: nowMs,
    latestVision: VisionFrame(
        seq: 1, timestampMs: nowMs, imu: imu, detections: [cornerBall]),
  ));

  bool sawBowCreep = false;
  bool sawSelfUnstick = false;
  int turnTicks = 0;
  bool returnedScan = false;
  bool triggeredMidTurnHit = false;

  for (int step = 2; step < 90; step++) {
    nowMs += 67;
    int sw = 0;
    // Step 2: L+R double-bumper hit in 90° corner; later simulate mid-turn wall graze to test self-unstick!
    if (step == 2) {
      sw = BleSpec.swLeftArm | BleSpec.swRightArm;
    } else if (!triggeredMidTurnHit && turnTicks == 2) {
      sw = BleSpec.swRightArm;
      triggeredMidTurnHit = true;
    }

    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
        vbatMv: 11800,
        switchMask: sw,
        ballCount: step >= 8 ? 1 : 0, // Ball captured during compliant-bow creep!
        statusFlags: 0,
        seq: step & 0xFF,
      ),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(
          seq: step, timestampMs: nowMs, imu: imu, detections: const []),
    ));

    if (out.note == 'bumper_bow_creep' &&
        out.command.leftPct > 0 &&
        out.command.intakePct == 100) {
      sawBowCreep = true;
    }
    if (out.note == 'avoid_unstick_reverse' && out.command.leftPct < 0) {
      sawSelfUnstick = true;
    }
    if (out.note == 'avoid_turn') {
      turnTicks++;
    }
    if (step > 20 && out.state == BotState.scan) {
      returnedScan = true;
      break;
    }
  }

  // Must show compliant-bow creep, mid-turn self-unstick, extended >=120° corner turn (>=14 ticks), & clean scan exit
  final ok = sawBowCreep && sawSelfUnstick && turnTicks >= 14 && returnedScan;
  return ScenarioResult(
    id: 'S12',
    name: '90-deg corner compliant-bow creep, L+R 120-deg escape & mid-turn self-unstick',
    passed: ok,
    summary:
        'bowCreep=$sawBowCreep selfUnstick=$sawSelfUnstick turnTicks=$turnTicks scan=$returnedScan',
  );
}

ScenarioResult _scenarioS13TofOutsideFenceAndSoftBrake() {
  const pose = CameraPose.v88();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 15.0);
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  // Verify 8-byte TelemPacket encode/decode round-trip (backwards-compatible with 6-byte!)
  const rawTelem = TelemPacket(
    vbatMv: 11800,
    switchMask: 0,
    ballCount: 0,
    statusFlags: 0,
    seq: 1,
    tofLeftCm: 42,
    tofRightCm: 44,
  );
  final decoded = TelemPacket.decode(rawTelem.encode());
  final codecOk = decoded.tofLeftCm == 42 && decoded.tofRightCm == 44;

  // Part A: Ball sitting 0.85 m ahead while BOTH VL53L1X beams see chain-link fence at 0.42/0.44 m
  // -> MUST be rejected immediately with ZERO chase ticks & ZERO fence bumps!
  final ballOutsideFence = projectWorldToCamera(
    cls: DetectionClass.tennisBall,
    relForwardM: 0.85,
    relRightM: 0.0,
    pose: pose,
    imu: imu,
  )!;
  int outsideChaseTicks = 0;
  for (int i = 0; i < 6; i++) {
    nowMs += 67;
    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: decoded,
      latestTelemMs: nowMs,
      latestVision: VisionFrame(
        seq: i + 1,
        timestampMs: nowMs,
        imu: imu,
        detections: [ballOutsideFence],
      ),
    ));
    if (out.state == BotState.chase) outsideChaseTicks++;
  }

  // Part B: Valid ball ON OUR SIDE of fence (0.35 m ahead while fence is at 0.45 m)
  // -> MUST chase gently (<= 35% speed) with belt OFF until <= 0.22 m (non-oracle bottom-gap safety!)
  final ballInsideFence = projectWorldToCamera(
    cls: DetectionClass.tennisBall,
    relForwardM: 0.35,
    relRightM: 0.0,
    pose: pose,
    imu: imu,
  )!;
  nowMs += 67;
  final slowOut = fsm.tick(FsmTickInput(
    nowMs: nowMs,
    bleConnected: true,
    latestTelem: const TelemPacket(
      vbatMv: 11800,
      switchMask: 0,
      ballCount: 0,
      statusFlags: 0,
      seq: 10,
      tofLeftCm: 45,
      tofRightCm: 45,
    ),
    latestTelemMs: nowMs,
    latestVision: VisionFrame(
      seq: 10,
      timestampMs: nowMs,
      imu: imu,
      detections: [ballInsideFence],
    ),
  ));

  final gentleBrakeOk = slowOut.state == BotState.chase &&
      slowOut.note == 'chase_tof_fence_slow' &&
      slowOut.command.leftPct <= 35 &&
      slowOut.command.intakePct == 0;

  final ok = codecOk && outsideChaseTicks == 0 && gentleBrakeOk;
  return ScenarioResult(
    id: 'S13',
    name: '2x VL53L1X ToF rejects outside-fence ball (0 bumps) & brakes gently with belt-hold',
    passed: ok,
    summary: 'codec=$codecOk outsideChase=$outsideChaseTicks gentleBrake=$gentleBrakeOk',
  );
}

ScenarioResult _scenarioS14SweepPrioritizedMultiBall() {
  const pose = CameraPose.v88();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 15.0);
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  // Pair of balls 18 cm apart laterally (both fit easily inside V8.8's 412 mm wide scoop funnel!)
  // plus a closer isolated distraction ball off to the far left (-0.55 m).
  // Sweep-prioritized aiming MUST aim down the midpoint of the 2-ball pair & collect both in 1 pass!
  final balls = [
    SimBall(1.35, -0.09),
    SimBall(1.52, 0.09),
    SimBall(1.18, -0.55), // closer single ball, but loses to the 2-ball sweep corridor!
  ];

  double rx = 0.0, ry = 0.0, heading = 0.0;
  bool sawSweepNote = false;
  bool aimedMidpoint = false;

  for (int step = 0; step < 90; step++) {
    nowMs += 67;
    final dets = <Detection>[];
    for (final b in balls) {
      if (b.collected) continue;
      final dx = b.x - rx;
      final dy = b.y - ry;
      final relF = dx * math.cos(heading) + dy * math.sin(heading);
      final relR = -dx * math.sin(heading) + dy * math.cos(heading);
      final d = projectWorldToCamera(
        cls: DetectionClass.tennisBall,
        relForwardM: relF,
        relRightM: relR,
        pose: pose,
        imu: imu,
      );
      if (d != null) dets.add(d);
    }

    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
        vbatMv: 11800,
        switchMask: 0,
        ballCount: balls.where((b) => b.collected).length,
        statusFlags: 0,
        seq: step & 0xFF,
      ),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(
        seq: step,
        timestampMs: nowMs,
        imu: imu,
        detections: dets,
      ),
    ));

    if (out.note == 'chase_sweep') {
      sawSweepNote = true;
      // On initial straight approach, steering left/right should stay nearly balanced (~midpoint!)
      if (step <= 4 && (out.command.leftPct - out.command.rightPct).abs() <= 10) {
        aimedMidpoint = true;
      }
    }

    final vL = (out.command.leftPct / 100.0) * 0.70;
    final vR = (out.command.rightPct / 100.0) * 0.70;
    final v = 0.5 * (vL + vR);
    final omega = (vL - vR) / 0.34;
    heading += omega * 0.067;
    rx += v * math.cos(heading) * 0.067;
    ry += v * math.sin(heading) * 0.067;

    for (final b in balls) {
      if (b.collected) continue;
      final dx = b.x - rx;
      final dy = b.y - ry;
      final relF = dx * math.cos(heading) + dy * math.sin(heading);
      final relR = -dx * math.sin(heading) + dy * math.cos(heading);
      if (relF >= -0.05 && relF <= 0.25 && relR.abs() <= pose.funnelHalfWidthM && out.command.intakePct >= 50) {
        b.collected = true;
      }
    }
    if (balls[0].collected && balls[1].collected) break;
  }

  final bothPicked = balls[0].collected && balls[1].collected;
  final ok = sawSweepNote && aimedMidpoint && bothPicked;
  return ScenarioResult(
    id: 'S14',
    name: 'Sweep-prioritized corridor aims at midpoint of 2-ball pair & scoops both in 1 pass',
    passed: ok,
    summary: 'sweepNote=$sawSweepNote midpoint=$aimedMidpoint bothPicked=$bothPicked',
  );
}

ScenarioResult _scenarioS15V88CornerAndStepout() {
  const pose = CameraPose.v88();
  final fsm = BallChaseFsm(pose: pose);
  const imu = ImuAttitude(pitchDownDeg: 15.0);
  int nowMs = 1000;
  fsm.startAutonomous(nowMs);

  // Part A: 90-deg corner deep-apex non-rejection + fast multi-ball pickup.
  // Two balls tucked deep into a 90-deg corner apex while asymmetric ±6° ToF beams
  // (X_cad=238, Y=±58, Z=105 mm) read the two angled corner walls (|tofL - tofR| > 7 cm,
  // then nose < 15 cm at apex). V8.8 flat-fence ToF symmetry MUST NOT falsely reject them!
  final cornerBalls = [
    SimBall(0.80, -0.05),
    SimBall(0.96, 0.05),
  ];

  double rx = 0.0, ry = 0.0, heading = 0.0;
  bool cornerChasedImmediately = false;
  int cornerTicks = 0;

  for (int step = 0; step < 90; step++) {
    nowMs += 67;
    final dets = <Detection>[];
    for (final b in cornerBalls) {
      if (b.collected) continue;
      final dx = b.x - rx;
      final dy = b.y - ry;
      final relF = dx * math.cos(heading) + dy * math.sin(heading);
      final relR = -dx * math.sin(heading) + dy * math.cos(heading);
      final d = projectWorldToCamera(
        cls: DetectionClass.tennisBall,
        relForwardM: relF,
        relRightM: relR,
        pose: pose,
        imu: imu,
      );
      if (d != null) dets.add(d);
    }

    // Asymmetric 90-deg corner ToF walls closing with rx (diff = 12 cm > 7 cm),
    // transitioning to < 15 cm right at the apex.
    final tofLCm = rx < 0.55 ? (32 - (rx * 30).round()).clamp(14, 40) : 12;
    final tofRCm = rx < 0.55 ? (44 - (rx * 30).round()).clamp(26, 52) : 12;

    final out = fsm.tick(FsmTickInput(
      nowMs: nowMs,
      bleConnected: true,
      latestTelem: TelemPacket(
        vbatMv: 11800,
        switchMask: 0,
        ballCount: cornerBalls.where((b) => b.collected).length,
        statusFlags: 0,
        seq: step & 0xFF,
        tofLeftCm: tofLCm,
        tofRightCm: tofRCm,
      ),
      latestTelemMs: nowMs,
      latestVision: VisionFrame(
        seq: step,
        timestampMs: nowMs,
        imu: imu,
        detections: dets,
      ),
    ));

    if (step == 0 && out.state == BotState.chase) {
      cornerChasedImmediately = true;
    }

    final vL = (out.command.leftPct / 100.0) * 0.70;
    final vR = (out.command.rightPct / 100.0) * 0.70;
    final v = 0.5 * (vL + vR);
    final omega = (vL - vR) / 0.34;
    heading += omega * 0.067;
    rx += v * math.cos(heading) * 0.067;
    ry += v * math.sin(heading) * 0.067;
    cornerTicks = step + 1;

    for (final b in cornerBalls) {
      if (b.collected) continue;
      final dx = b.x - rx;
      final dy = b.y - ry;
      final relF = dx * math.cos(heading) + dy * math.sin(heading);
      final relR = -dx * math.sin(heading) + dy * math.cos(heading);
      if (relF >= -0.05 &&
          relF <= 0.25 &&
          relR.abs() <= pose.funnelHalfWidthM &&
          out.command.intakePct >= 50) {
        b.collected = true;
      }
    }
    if (cornerBalls.every((b) => b.collected)) break;
  }

  final cornerPicked = cornerBalls.every((b) => b.collected);

  // Part B: Shallow-angle side-wall scrape while target ball is still > 0.45 m ahead
  // -> MUST trigger avoid_stepout_fwd into open court, then recover & collect ball!
  final fsmB = BallChaseFsm(pose: pose);
  int nowB = 5000;
  fsmB.startAutonomous(nowB);
  final wallBall = SimBall(0.92, 0.04);
  double bx = 0.0, by = 0.0, bh = 0.0;
  bool injectedScrape = false;
  bool sawStepoutFwd = false;

  for (int step = 0; step < 240; step++) {
    nowB += 67;
    final dets = <Detection>[];
    if (!wallBall.collected) {
      final dx = wallBall.x - bx;
      final dy = wallBall.y - by;
      final relF = dx * math.cos(bh) + dy * math.sin(bh);
      final relR = -dx * math.sin(bh) + dy * math.cos(bh);
      final d = projectWorldToCamera(
        cls: DetectionClass.tennisBall,
        relForwardM: relF,
        relRightM: relR,
        pose: pose,
        imu: imu,
      );
      if (d != null) dets.add(d);
    }

    int sw = 0;
    if (!injectedScrape && step == 2) {
      // Single left-bumper graze while target ball is still ~0.85 m ahead (> 0.45 m)
      sw = BleSpec.swLeftArm;
      injectedScrape = true;
    }

    final out = fsmB.tick(FsmTickInput(
      nowMs: nowB,
      bleConnected: true,
      latestTelem: TelemPacket(
        vbatMv: 11800,
        switchMask: sw,
        ballCount: wallBall.collected ? 1 : 0,
        statusFlags: 0,
        seq: step & 0xFF,
      ),
      latestTelemMs: nowB,
      latestVision: VisionFrame(
        seq: step,
        timestampMs: nowB,
        imu: imu,
        detections: dets,
      ),
    ));

    if (out.note == 'avoid_stepout_fwd' &&
        out.command.leftPct > 0 &&
        out.command.rightPct > 0) {
      sawStepoutFwd = true;
    }

    final vL = (out.command.leftPct / 100.0) * 0.70;
    final vR = (out.command.rightPct / 100.0) * 0.70;
    final v = 0.5 * (vL + vR);
    final omega = (vL - vR) / 0.34;
    bh += omega * 0.067;
    bx += v * math.cos(bh) * 0.067;
    by += v * math.sin(bh) * 0.067;

    if (!wallBall.collected) {
      final dx = wallBall.x - bx;
      final dy = wallBall.y - by;
      final relF = dx * math.cos(bh) + dy * math.sin(bh);
      final relR = -dx * math.sin(bh) + dy * math.cos(bh);
      if (relF >= -0.05 &&
          relF <= 0.25 &&
          relR.abs() <= pose.funnelHalfWidthM &&
          out.command.intakePct >= 50) {
        wallBall.collected = true;
        break;
      }
    }
  }

  final ok = cornerChasedImmediately &&
      cornerPicked &&
      sawStepoutFwd &&
      wallBall.collected;
  return ScenarioResult(
    id: 'S15',
    name: 'V8.8 90-deg corner apex non-rejection, multi-ball pickup & shallow-angle step-out recovery',
    passed: ok,
    summary:
        'cornerChase=$cornerChasedImmediately cornerPicked=$cornerPicked(${cornerTicks}t) stepout=$sawStepoutFwd wallPicked=${wallBall.collected}',
  );
}

/// Summary metrics produced when replaying a real-video detection JSONL stream.
class VideoReplaySummary {
  final int framesProcessed;
  final int chaseFrames;
  final int personStopFrames;
  final int avoidFrames;
  final int faultFrames;
  final String flightLogJsonl;

  const VideoReplaySummary({
    required this.framesProcessed,
    required this.chaseFrames,
    required this.personStopFrames,
    required this.avoidFrames,
    required this.faultFrames,
    required this.flightLogJsonl,
  });
}

/// Replays real-video JSONL VisionFrames (from tools/e1_e3_offline_eval.py)
/// through [BallChaseFsm] and records a [FlightRecorder] log.
VideoReplaySummary replayDetectionJsonl(String jsonlContent, {CameraPose? pose}) {
  final fsm = BallChaseFsm(pose: pose);
  final rec = FlightRecorder(maxEntries: 10000);
  int frames = 0;
  int chase = 0;
  int personStop = 0;
  int avoid = 0;
  int fault = 0;
  bool started = false;

  for (final rawLine in jsonlContent.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final m = jsonDecode(line) as Map<String, dynamic>;
    final tsMs = (m['tsMs'] as num).toInt();
    if (!started) {
      fsm.startAutonomous(tsMs);
      started = true;
    }

    final dets = <Detection>[];
    for (final rawD in (m['detections'] as List? ?? const [])) {
      final d = rawD as Map<String, dynamic>;
      final clsName = d['cls'] as String?;
      final cls = clsName == 'tennisBall'
          ? DetectionClass.tennisBall
          : clsName == 'person'
              ? DetectionClass.person
              : clsName == 'tennisNet'
                  ? DetectionClass.tennisNet
                  : null;
      if (cls == null) continue;
      dets.add(Detection(
        cls: cls,
        left: (d['l'] as num).toDouble(),
        top: (d['t'] as num).toDouble(),
        right: (d['r'] as num).toDouble(),
        bottom: (d['b'] as num).toDouble(),
        confidence: (d['conf'] as num).toDouble(),
        fromFarStrip: (d['far'] as bool?) ?? false,
      ));
    }

    final vf = VisionFrame(
      seq: (m['seq'] as num?)?.toInt() ?? frames,
      timestampMs: tsMs,
      imu: ImuAttitude(
        pitchDownDeg: (m['pitchDownDeg'] as num?)?.toDouble() ?? 15.0,
        rollDeg: (m['rollDeg'] as num?)?.toDouble() ?? 0.0,
      ),
      detections: dets,
      farBallBearingRad: (m['farBallBearingRad'] as num?)?.toDouble(),
    );

    final inp = FsmTickInput(
      nowMs: tsMs,
      bleConnected: true,
      latestTelem: TelemPacket(
        vbatMv: 11800,
        switchMask: 0,
        ballCount: 0,
        statusFlags: 0,
        seq: frames & 0xFF,
      ),
      latestTelemMs: tsMs,
      latestVision: vf,
    );
    final out = fsm.tick(inp);
    rec.record(inp, out);
    frames++;
    if (out.state == BotState.chase) chase++;
    if (out.state == BotState.pausedPerson) personStop++;
    if (out.state == BotState.avoidObstacle) avoid++;
    if (out.state == BotState.fault) fault++;
  }

  return VideoReplaySummary(
    framesProcessed: frames,
    chaseFrames: chase,
    personStopFrames: personStop,
    avoidFrames: avoid,
    faultFrames: fault,
    flightLogJsonl: rec.toJsonl(),
  );
}
