import 'dart:io';
import 'dart:math' as math;

import '../lib/tennisbot_core.dart';

int _passed = 0;
int _failed = 0;

void expect(bool cond, String msg) {
  if (!cond) {
    stderr.writeln('  FAIL: $msg');
    _failed++;
  }
}

void test(String name, void Function() body) {
  final before = _failed;
  try {
    body();
  } catch (e, st) {
    stderr.writeln('  ERROR in "$name": $e\n$st');
    _failed++;
  }
  if (_failed == before) {
    stdout.writeln('  PASS: $name');
    _passed++;
  }
}

TelemPacket _okTelem({
  int ballCount = 0,
  int statusFlags = 0,
  int switchMask = 0,
}) =>
    TelemPacket(
      vbatMv: 11800,
      switchMask: switchMask,
      ballCount: ballCount,
      statusFlags: statusFlags,
      seq: 1,
    );

VisionFrame _frame(
  int tsMs, {
  List<Detection> dets = const [],
  double pitch = 21.0,
  double roll = 0.0,
  double? farBearing,
}) =>
    VisionFrame(
      seq: tsMs ~/ 67,
      timestampMs: tsMs,
      imu: ImuAttitude(pitchDownDeg: pitch, rollDeg: roll),
      detections: dets,
      farBallBearingRad: farBearing,
    );

void main() {
  stdout.writeln('Running tennisbot_core unit & safety tests...');

  test('BLE CMD & TELEM codec round-trip + clamping', () {
    final cmd = CmdPacket(leftPct: 140, rightPct: -120, intakePct: 80, flags: 5);
    final decoded = CmdPacket.decode(cmd.encode());
    expect(decoded.leftPct == 100, 'left clamped to 100');
    expect(decoded.rightPct == -100, 'right clamped to -100');
    expect(decoded.intakePct == 80, 'intake round-trips');
    expect(decoded.flags == 5, 'flags round-trip');

    final telem = _okTelem(
      ballCount: 28,
      statusFlags: BleSpec.statusBasketFull | BleSpec.statusResetEpochAck,
      switchMask: BleSpec.swLeftArm | BleSpec.swThroatIr,
    );
    final td = TelemPacket.decode(telem.encode());
    expect(td.vbatMv == 11800, 'vbat little-endian');
    expect(td.ballCount == 28, 'ballCount');
    expect(td.basketFull && td.resetEpochAck, 'status flags');
    expect(td.leftArmHit && td.throatIrBlocked && !td.rightArmHit, 'switches');
  });

  test('ResetEpochController is idempotent and blocks resume until acked (R14)', () {
    final fsm = BallChaseFsm();
    fsm.requestBallCountReset();
    final bit1 = fsm.resetEpoch.currentBit;
    fsm.requestBallCountReset(); // duplicate tap while pending
    expect(fsm.resetEpoch.currentBit == bit1, 'epoch does not double-flip');

    fsm.startAutonomous(100);
    expect(fsm.state == BotState.idle, 'resume blocked while reset pending');

    // Acked with ballCount == 0
    fsm.tick(FsmTickInput(
      nowMs: 200,
      bleConnected: true,
      latestTelem: _okTelem(
        ballCount: 0,
        statusFlags: bit1 ? BleSpec.statusResetEpochAck : 0,
      ),
      latestTelemMs: 200,
    ));
    expect(!fsm.resetEpoch.isPending, 'reset cleared after ack');
    fsm.startAutonomous(250);
    expect(fsm.state == BotState.scan, 'resume allowed after reset ack');
  });

  test('IMU horizon & ground projection match pinhole math (R1, R2)', () {
    final geom = CourtGeometry(const CameraPose(
      mountHeightM: 0.30,
      nominalPitchDownDeg: 21.0,
      hfovDeg: 106.0,
      vfovDeg: 86.0,
      intakeForwardOffsetM: 0.16,
    ));
    final imu = const ImuAttitude(pitchDownDeg: 21.0, rollDeg: 0.0);
    final hY = geom.horizonY(imu);
    // Red-team verified horizon ~0.29-0.32 for 21 deg down-tilt at 4:3
    expect(hY > 0.27 && hY < 0.34, 'horizonY=$hY expected ~0.30');

    // Above horizon -> filtered out
    expect(geom.isAboveHorizon(0.5, 0.20, imu), 'y=0.20 is above horizon');
    expect(!geom.isAboveHorizon(0.5, 0.55, imu), 'y=0.55 is on court');

    // Ball pixel budget: 640 full-frame vs 1920 strip at 5 m
    final px640 = geom.estimatedBallPixels(5.0, inputWidthPx: 640);
    final px1920 = geom.estimatedBallPixels(5.0, inputWidthPx: 1920);
    expect(px640 < 4.5, '640 full-frame at 5m is tiny ($px640 px)');
    expect(px1920 > 9.0, '1920 strip at 5m gives >=9 px ($px1920 px)');

    final tiles = geom.computeFarStripTiles(imu);
    expect(tiles.length == 3, '3 far-strip tiles');
    expect(tiles.first.top < hY, 'strip starts slightly above horizon');
  });

  test('Vision-freshness watchdog halts even while BLE stays alive (R5)', () {
    final fsm = BallChaseFsm();
    fsm.startAutonomous(1000);
    final ok = fsm.tick(FsmTickInput(
      nowMs: 1100,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 1100,
      latestVision: _frame(1050),
    ));
    expect(ok.state == BotState.scan, 'running while vision fresh');

    // BLE & telemetry stay fresh at 1400ms, but vision froze at 1050ms (350ms > 250ms)
    final stale = fsm.tick(FsmTickInput(
      nowMs: 1400,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 1400,
      latestVision: _frame(1050),
    ));
    expect(stale.state == BotState.fault, 'faults on stale vision');
    expect(stale.faultReason == FaultReason.visionStale, 'reason is visionStale');
    expect(stale.command.leftPct == 0 && stale.command.rightPct == 0 && stale.command.intakePct == 0,
        'instant zero output on stale vision');
  });

  test('Mode-scoped safety: MANUAL & BASKET_FULL ignore person hijack (R9)', () {
    final fsm = BallChaseFsm();
    fsm.enterManual(100);
    final closePerson = const Detection(
      cls: DetectionClass.person,
      left: 0.4,
      top: 0.3,
      right: 0.6,
      bottom: 0.70,
      confidence: 0.9,
    );
    // Even with a person right in front of the workbench, MANUAL obeys joystick
    final out = fsm.tick(FsmTickInput(
      nowMs: 200,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 200,
      latestVision: _frame(200, dets: [closePerson]),
      manualLeftPct: 40,
      manualRightPct: 40,
    ));
    expect(out.state == BotState.manual, 'remains in MANUAL');
    expect(out.command.leftPct > 0, 'drive responds in MANUAL');

    // BASKET_FULL hard-locks (0,0,0) and never transitions to pausedPerson or auto-resumes
    fsm.startAutonomous(300);
    final fullOut = fsm.tick(FsmTickInput(
      nowMs: 350,
      bleConnected: true,
      latestTelem: _okTelem(ballCount: 28, statusFlags: BleSpec.statusBasketFull),
      latestTelemMs: 350,
      latestVision: _frame(350, dets: [closePerson]),
    ));
    expect(fullOut.state == BotState.basketFull, 'enters basketFull');
    final afterPersonLeaves = fsm.tick(FsmTickInput(
      nowMs: 4000,
      bleConnected: true,
      latestTelem: _okTelem(ballCount: 28, statusFlags: BleSpec.statusBasketFull),
      latestTelemMs: 4000,
      latestVision: _frame(4000),
    ));
    expect(afterPersonLeaves.state == BotState.basketFull, 'stays locked at basketFull');
    expect(afterPersonLeaves.command.leftPct == 0, 'drive stays zero');
  });

  test('Person guard: 1-hit slow, 2-of-3 stop, manual resume if < 0.8m (R3)', () {
    final fsm = BallChaseFsm();
    fsm.startAutonomous(1000);
    final ball = const Detection(
      cls: DetectionClass.tennisBall,
      left: 0.48,
      top: 0.48,
      right: 0.52,
      bottom: 0.52,
      confidence: 0.85,
    );
    // bottom=0.65 -> ~0.35m from intake (< 0.8m manual-resume zone)
    final closeLeg = const Detection(
      cls: DetectionClass.person,
      left: 0.45,
      top: 0.30,
      right: 0.55,
      bottom: 0.65,
      confidence: 0.80,
    );

    // Hit 1: slows to <=30%, does NOT stop yet
    final t1 = fsm.tick(FsmTickInput(
      nowMs: 1067,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 1067,
      latestVision: _frame(1067, dets: [ball, closeLeg]),
    ));
    expect(t1.state == BotState.chase, '1st hit does not false-stop');
    expect(t1.command.leftPct <= 30 && t1.command.rightPct <= 30, '1st hit caps speed <=30%');

    // Hit 2: confirmed -> pausedPerson + manualResumeRequired
    final t2 = fsm.tick(FsmTickInput(
      nowMs: 1134,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 1134,
      latestVision: _frame(1134, dets: [ball, closeLeg]),
    ));
    expect(t2.state == BotState.pausedPerson, '2nd hit stops immediately');
    expect(t2.manualResumeRequired, 'close person requires manual resume');
    expect(t2.command.leftPct == 0 && t2.command.intakePct == 0, 'instant zero');

    // Even 5 s later with clear court, does NOT auto-resume
    final t3 = fsm.tick(FsmTickInput(
      nowMs: 6200,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 6200,
      latestVision: _frame(6200, dets: [ball]),
    ));
    expect(t3.state == BotState.pausedPerson, 'no auto-resume after <0.8m person');
  });

  test('Net safety: blind-coast suppressed near net + net-ball blacklist kills livelock (R10)', () {
    final fsm = BallChaseFsm();
    fsm.startAutonomous(1000);
    // Close ball near intake (bottom=0.68) AND net nearby (bottom=0.58)
    final ball = const Detection(
      cls: DetectionClass.tennisBall,
      left: 0.48,
      top: 0.64,
      right: 0.52,
      bottom: 0.68,
      confidence: 0.9,
    );
    final netFar = const Detection(
      cls: DetectionClass.tennisNet,
      left: 0.0,
      top: 0.30,
      right: 1.0,
      bottom: 0.43, // ~1.07m from intake -> sets _lastNetSeenMs without triggering 0.85m avoid
      confidence: 0.9,
    );

    // Chase ball while net is visible in background
    final c1 = fsm.tick(FsmTickInput(
      nowMs: 1100,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 1100,
      latestVision: _frame(1100, dets: [ball, netFar]),
    ));
    expect(c1.state == BotState.chase, 'chasing ball in front of net');

    // Ball disappears next frame: blindCoast MUST be suppressed because net was seen <2s ago
    final c2 = fsm.tick(FsmTickInput(
      nowMs: 1167,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 1167,
      latestVision: _frame(1167, dets: [netFar]),
    ));
    expect(c2.state == BotState.scan, 'blindCoast suppressed near net (got ${c2.state})');

    // Close net triggers avoidObstacle with 1-tick instant zero
    final netClose = const Detection(
      cls: DetectionClass.tennisNet,
      left: 0.0,
      top: 0.30,
      right: 1.0,
      bottom: 0.62,
      confidence: 0.9,
    );
    final av = fsm.tick(FsmTickInput(
      nowMs: 1234,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 1234,
      latestVision: _frame(1234, dets: [ball, netClose]),
    ));
    expect(av.state == BotState.avoidObstacle, 'enters avoidObstacle on close net');
    expect(av.command.leftPct == 0 && av.command.intakePct == 0, '1-tick instant zero');
  });

  test('ESTOP latches and never auto-clears without explicit clearEstop', () {
    final fsm = BallChaseFsm();
    fsm.startAutonomous(100);
    fsm.triggerEstop(150);
    final t1 = fsm.tick(FsmTickInput(
      nowMs: 200,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 200,
      latestVision: _frame(200),
    ));
    expect(t1.state == BotState.fault && t1.command.isEstopLatched, 'ESTOP stays latched');

    fsm.clearEstop(250);
    final t2 = fsm.tick(FsmTickInput(
      nowMs: 300,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 300,
      latestVision: _frame(300),
    ));
    expect(t2.state == BotState.pausedUser, 'clearEstop lands in pausedUser');
    expect(t2.command.isEstopClear, 'sends explicit estopClear flag');
  });

  test('FlightRecorder ring-buffer JSONL round-trip & MotorPolarity (R17)', () {
    final rec = FlightRecorder(maxEntries: 2);
    final fsm = BallChaseFsm();
    fsm.enterManual(100);
    for (var i = 0; i < 3; i++) {
      final inp = FsmTickInput(
        nowMs: 200 + i * 67,
        bleConnected: true,
        latestTelem: _okTelem(ballCount: i),
        latestTelemMs: 200 + i * 67,
        manualLeftPct: 50,
        manualRightPct: 50,
        manualIntakePct: 80,
      );
      rec.record(inp, fsm.tick(inp));
    }
    expect(rec.length == 2, 'ring buffer capped at maxEntries=2');
    final parsed = FlightRecorder.parseJsonl(rec.toJsonl());
    expect(parsed.length == 2 && parsed.first.ballCount == 1 && parsed.last.ballCount == 2,
        'JSONL round-trips oldest dropped, newest kept');

    const pol = MotorPolarity(invertLeft: true, invertIntake: true);
    final flipped = pol.apply(CmdPacket(leftPct: 60, rightPct: 40, intakePct: 100));
    expect(flipped.leftPct == -60 && flipped.rightPct == 40 && flipped.intakePct == -100,
        'MotorPolarity flips only configured channels');
  });

  test('MotionSmoother asymmetric accel (220) vs decel (450) & 1-tick bypass (R10)', () {
    final sm = MotionSmoother(accelPctPerSec: 220, decelPctPerSec: 450);
    // 0.1 s accel from 0 -> +100 caps at +22
    final a = sm.step(targetLeft: 100, targetRight: 100, targetIntake: 0, dtSec: 0.1, flags: 0);
    expect(a.leftPct == 22, 'accel capped at +22 (got ${a.leftPct})');
    // Accelerate to ~88 over 0.3 s
    sm.step(targetLeft: 100, targetRight: 100, targetIntake: 0, dtSec: 0.25, flags: 0);
    // 0.1 s decel toward 0 drops by 45 (faster than accel)
    final d = sm.step(targetLeft: 0, targetRight: 0, targetIntake: 0, dtSec: 0.1, flags: 0);
    expect(d.leftPct < 40, 'decel faster than accel (got ${d.leftPct})');
    // Instant safety bypass zeros in 1 tick
    final z = sm.step(
        targetLeft: 80, targetRight: 80, targetIntake: 100, dtSec: 0.05, flags: 1, instantZeroBypass: true);
    expect(z.leftPct == 0 && z.rightPct == 0 && z.intakePct == 0, '1-tick bypass zeroes immediately');
  });

  test('Roll-compensated horizon rejects tilted adjacent-court balls (R1)', () {
    final geom = CourtGeometry(const CameraPose());
    final rolled = const ImuAttitude(pitchDownDeg: 21.0, rollDeg: 4.0);
    final hLeft = geom.horizonY(rolled, x: 0.1);
    final hRight = geom.horizonY(rolled, x: 0.9);
    expect(hRight > hLeft + 0.04, 'positive roll tilts horizon downward on right ($hLeft vs $hRight)');
  });

  test('Telemetry stale >1000 ms faults both autonomous and manual modes', () {
    final fsm = BallChaseFsm();
    fsm.enterManual(1000);
    final out = fsm.tick(FsmTickInput(
      nowMs: 2500,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 1000, // 1500 ms stale
      manualLeftPct: 50,
      manualRightPct: 50,
    ));
    expect(out.state == BotState.fault && out.faultReason == FaultReason.telemStale, 'faults on stale telem');
    expect(out.command.leftPct == 0, 'zero drive on stale telem');
  });

  test('Person at 1.1m auto-resumes after 2.0s clear (outside <0.8m manual zone, R3)', () {
    final fsm = BallChaseFsm();
    fsm.startAutonomous(1000);
    // bottom=0.45 -> ~0.95m from intake (inside 1.35m stop, outside 0.80m manual-only)
    const midPerson = Detection(
      cls: DetectionClass.person,
      left: 0.4,
      top: 0.25,
      right: 0.6,
      bottom: 0.45,
      confidence: 0.9,
    );
    fsm.tick(FsmTickInput(
      nowMs: 1067,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 1067,
      latestVision: _frame(1067, dets: [midPerson]),
    ));
    final stop = fsm.tick(FsmTickInput(
      nowMs: 1134,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 1134,
      latestVision: _frame(1134, dets: [midPerson]),
    ));
    expect(stop.state == BotState.pausedPerson && !stop.manualResumeRequired, 'stops without manual lock');

    // Two clear frames exit the 2-of-3 PersonGuard window, then 2.0 s clear auto-resumes
    for (final t in [1200, 1267]) {
      fsm.tick(FsmTickInput(
        nowMs: t,
        bleConnected: true,
        latestTelem: _okTelem(),
        latestTelemMs: t,
        latestVision: _frame(t),
      ));
    }
    final resumed = fsm.tick(FsmTickInput(
      nowMs: 3350,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: 3350,
      latestVision: _frame(3350),
    ));
    expect(resumed.state == BotState.scan, 'auto-resumes after 2.0s clear (got ${resumed.state})');
  });

  test('Stop-and-look scan pauses only after >=2 full rotations (never 15s premature quit, R2)', () {
    final fsm = BallChaseFsm(
      config: const FsmConfig(scanStepsPerFullRotation: 4, scanFullRotationsBeforeEmpty: 2),
    );
    int now = 1000;
    fsm.startAutonomous(now);
    BotState last = fsm.state;
    // Run 8 full turn+pause cycles (~4.4 s total with 4 steps/rot)
    for (int i = 0; i < 120; i++) {
      now += 67;
      final out = fsm.tick(FsmTickInput(
        nowMs: now,
        bleConnected: true,
        latestTelem: _okTelem(),
        latestTelemMs: now,
        latestVision: _frame(now),
      ));
      last = out.state;
      if (last == BotState.pausedUser) break;
    }
    expect(last == BotState.pausedUser, 'pauses cleanly after completing 2 full rotations');
  });

  test('Runtime speed control scales CHASE up to 100% while preserving PersonGuard 30% slow cap', () {
    final fsm = BallChaseFsm();
    fsm.setDriveMaxSpeedPct(100);
    expect(fsm.driveMaxSpeedPct == 100, 'speed cap updated to 100');
    fsm.startAutonomous(1000);

    const farBall = Detection(
      cls: DetectionClass.tennisBall,
      left: 0.48,
      top: 0.42,
      right: 0.52,
      bottom: 0.46,
      confidence: 0.92,
    );
    FsmTickOutput? lastOut;
    for (int i = 1; i <= 15; i++) {
      final t = 1000 + i * 67;
      lastOut = fsm.tick(FsmTickInput(
        nowMs: t,
        bleConnected: true,
        latestTelem: _okTelem(),
        latestTelemMs: t,
        latestVision: _frame(t, dets: [farBall]),
      ));
    }
    expect(lastOut!.command.leftPct >= 95 && lastOut.command.rightPct >= 95,
        'reaches ~100% chase speed (got L=${lastOut.command.leftPct})');

    // Person enters slow zone (~1.8 m, bottom=0.40) -> MUST still cap to <= 30%!
    const slowPerson = Detection(
      cls: DetectionClass.person,
      left: 0.42,
      top: 0.18,
      right: 0.58,
      bottom: 0.40,
      confidence: 0.9,
    );
    for (int i = 16; i <= 25; i++) {
      final t = 1000 + i * 67;
      lastOut = fsm.tick(FsmTickInput(
        nowMs: t,
        bleConnected: true,
        latestTelem: _okTelem(),
        latestTelemMs: t,
        latestVision: _frame(t, dets: [farBall, slowPerson]),
      ));
    }
    expect(lastOut!.command.leftPct <= 30 && lastOut.command.rightPct <= 30,
        'PersonGuard slow zone overrides 100% cap to <=30% (got L=${lastOut.command.leftPct})');
  });

  test('V8.8 CameraPose.v88 compensates LandscapeRight +52mm lens offset, 412mm ski & 20-ball bin', () {
    const pose = CameraPose.v88();
    expect((pose.mountHeightM - 0.439).abs() < 1e-6, 'V8.8 mountHeightM == 0.439');
    expect((pose.nominalPitchDownDeg - 15.0).abs() < 1e-6, 'V8.8 nominalPitchDownDeg == 15.0');
    expect((pose.intakeForwardOffsetM - 0.178).abs() < 1e-6, 'V8.8 intakeForwardOffsetM == 0.178');
    expect((pose.rampLipForwardOffsetM - 0.055).abs() < 1e-6, 'V8.8 rampLipForwardOffsetM == 0.055');
    expect((pose.funnelHalfWidthM - 0.206).abs() < 1e-6, 'V8.8 funnelHalfWidthM == 0.206');
    expect((pose.wallWiperHalfWidthM - 0.206).abs() < 1e-6, 'V8.8 wallWiperHalfWidthM == 0.206');
    expect((pose.intakeLateralOffsetM - 0.052).abs() < 1e-6, 'V8.8 intakeLateralOffsetM == +0.052');
    expect(const FsmConfig().basketCapacity == 20, 'V8.8 default basketCapacity == 20');

    // Next-gen V9-Compact-Peak (No-Lift) preset synced to protocol/hardware_v9_apex_peak.json v2.2
    const v9 = CameraPose.v9ApexPeak();
    expect((v9.mountHeightM - 0.4517).abs() < 1e-6, 'V9 Compact-Peak mountHeightM == 0.4517');
    expect((v9.intakeForwardOffsetM - 0.1175).abs() < 1e-6, 'V9 Compact-Peak intakeForward == 0.1175');
    expect((v9.rampLipForwardOffsetM - 0.0425).abs() < 1e-6, 'V9 Compact-Peak rampLip == 0.0425');
    expect((v9.funnelHalfWidthM - 0.198).abs() < 1e-6, 'V9 Compact-Peak funnelHalfWidthM == 0.198');
    expect((v9.wallWiperHalfWidthM - 0.198).abs() < 1e-6, 'V9 Compact-Peak wallWiperHalfWidthM == 0.198');
    expect(v9.intakeLateralOffsetM.abs() < 1e-6, 'V9 Compact-Peak centered lens lateralOffset == 0.0');

    const legacy = CameraPose.v87w();
    expect((legacy.mountHeightM - 0.437).abs() < 1e-6, 'legacy v87w mountHeightM == 0.437');
    expect((legacy.funnelHalfWidthM - 0.202).abs() < 1e-6, 'legacy v87w funnelHalfWidthM == 0.202');

    // Backwards-compatible 6-byte TELEM safety bits & 250 ms watchdog
    expect(BleSpec.esp32WatchdogMs == 250, 'esp32WatchdogMs == 250');
    const safetyTelem = TelemPacket(
      vbatMv: 11800,
      switchMask: BleSpec.swBasketOrStandOpen | BleSpec.swRadarClose | BleSpec.swCurrentBump,
      ballCount: 3,
      statusFlags: BleSpec.statusIrFouled | BleSpec.statusSwQuarantined,
      seq: 9,
    );
    final decodedSafety = TelemPacket.decode(safetyTelem.encode());
    expect(decodedSafety.basketOrStandOpen && decodedSafety.radarClose && decodedSafety.currentBump,
        '6-byte TELEM decodes basket/radar/current switch bits');
    expect(decodedSafety.irFouled && decodedSafety.switchQuarantined,
        '6-byte TELEM decodes irFouled/switchQuarantined status bits');

    final geo = CourtGeometry(pose);
    const imu = ImuAttitude(pitchDownDeg: 15.0);
    // A ball at camera optical center (cx=0.5) sits 52 mm LEFT of robot centerline (-0.052 m)
    final pCenterCam = geo.projectToGround(0.5, 0.72, imu)!;
    expect((pCenterCam.lateralM - (-0.052)).abs() < 1e-3,
        'camera optical center projects to -0.052 m (left of intake), got ${pCenterCam.lateralM}');
    // A ball physically centered on intake (+0.052 m right of lens) projects to lateralM ~ 0.0
    final uIntake = 0.052 / pCenterCam.forwardFromCameraM;
    final cxIntake = 0.5 + uIntake / (2.0 * pose.tanHalfHfov);
    final pCenterIntake = geo.projectToGround(cxIntake, 0.72, imu)!;
    expect(pCenterIntake.lateralM.abs() < 1e-3,
        'intake-centered ball projects to lateralM == 0.0, got ${pCenterIntake.lateralM}');
  });

  test('V8.8 corner ToF symmetry, premature side-wall step-out & projection consistency', () {
    const pose = CameraPose.v88();
    const imu = ImuAttitude(pitchDownDeg: 15.0);
    final geo = CourtGeometry(pose);

    // 1. CameraPose.v88() projection round-trip consistency across 412 mm funnel width
    for (final sample in [
      (0.65, 0.0),
      (0.95, -0.18),
      (1.40, 0.18),
    ]) {
      final det = projectWorldToCamera(
        cls: DetectionClass.tennisBall,
        relForwardM: sample.$1,
        relRightM: sample.$2,
        pose: pose,
        imu: imu,
      )!;
      final gp = geo.projectToGround(det.cx, det.bottom, imu)!;
      expect((gp.forwardFromIntakeM - sample.$1).abs() < 0.02,
          'v88 forward round-trip ${sample.$1}m -> ${gp.forwardFromIntakeM}');
      expect((gp.lateralM - sample.$2).abs() < 0.02,
          'v88 lateral round-trip ${sample.$2}m -> ${gp.lateralM}');
    }

    // 2. ToF outside-fence rejection requires close-range flat-fence symmetry:
    //    |tofL - tofR| <= 7 cm AND 15 <= max(tofL, tofR) <= 44 cm.
    FsmTickOutput probeTof({
      required double ballFwdM,
      required int tofLCm,
      required int tofRCm,
    }) {
      final fsm = BallChaseFsm(pose: pose);
      fsm.startAutonomous(1000);
      final det = projectWorldToCamera(
        cls: DetectionClass.tennisBall,
        relForwardM: ballFwdM,
        relRightM: 0.0,
        pose: pose,
        imu: imu,
      )!;
      return fsm.tick(FsmTickInput(
        nowMs: 1067,
        bleConnected: true,
        latestTelem: TelemPacket(
          vbatMv: 11800,
          switchMask: 0,
          ballCount: 0,
          statusFlags: 0,
          seq: 1,
          tofLeftCm: tofLCm,
          tofRightCm: tofRCm,
        ),
        latestTelemMs: 1067,
        latestVision: VisionFrame(
          seq: 1,
          timestampMs: 1067,
          imu: imu,
          detections: [det],
        ),
      ));
    }

    // Asymmetric 90-deg corner beams (|28 - 42| = 14 cm > 7 cm) MUST NOT reject deep apex ball
    final asymCorner = probeTof(ballFwdM: 0.65, tofLCm: 28, tofRCm: 42);
    expect(asymCorner.state == BotState.chase,
        'asymmetric corner ToF (28/42cm) must NOT reject deep apex ball (got ${asymCorner.state})');

    // Mid-range symmetric beams (max 52 cm > 44 cm) MUST NOT reject deep corner apex ball
    final midCorner = probeTof(ballFwdM: 0.74, tofLCm: 52, tofRCm: 52);
    expect(midCorner.state == BotState.chase,
        'mid-range ToF (52/52cm > 44cm) must NOT reject deep apex ball (got ${midCorner.state})');

    // Ultra-close nose-in-corner beams (max 12 cm < 15 cm) MUST NOT reject ball at mouth
    final noseCorner = probeTof(ballFwdM: 0.35, tofLCm: 12, tofRCm: 12);
    expect(noseCorner.state == BotState.chase,
        'ultra-close ToF (12/12cm < 15cm) must NOT reject close ball (got ${noseCorner.state})');

    // Close-range flat-fence symmetric beams (|38 - 42| = 4 cm <= 7 cm, max 42 cm in 15..44 cm)
    // MUST reject outside-fence ball at 0.75 m (> 0.42 + 0.18 = 0.60 m) with 0 chase ticks!
    final flatOutside = probeTof(ballFwdM: 0.75, tofLCm: 38, tofRCm: 42);
    expect(flatOutside.state == BotState.scan,
        'flat symmetric fence ToF (38/42cm) MUST reject outside-fence ball (got ${flatOutside.state})');

    // 3. Premature single-bumper side-wall scrape while ball > 0.45 m triggers avoid_stepout_fwd
    final fsm = BallChaseFsm(pose: pose);
    int now = 1000;
    fsm.startAutonomous(now);
    final farWallBall = projectWorldToCamera(
      cls: DetectionClass.tennisBall,
      relForwardM: 0.80,
      relRightM: 0.0,
      pose: pose,
      imu: imu,
    )!;
    now += 67;
    final chaseOut = fsm.tick(FsmTickInput(
      nowMs: now,
      bleConnected: true,
      latestTelem: _okTelem(),
      latestTelemMs: now,
      latestVision: VisionFrame(
        seq: 1,
        timestampMs: now,
        imu: imu,
        detections: [farWallBall],
      ),
    ));
    expect(chaseOut.state == BotState.chase, 'starts chasing 0.80m ball');

    bool sawInstantZero = false;
    bool sawReverse = false;
    bool sawTurnLeft = false;
    bool sawStepoutFwd = false;
    bool returnedScan = false;
    for (int step = 2; step < 50; step++) {
      now += 67;
      final sw = step == 2 ? BleSpec.swRightArm : 0;
      final out = fsm.tick(FsmTickInput(
        nowMs: now,
        bleConnected: true,
        latestTelem: _okTelem(switchMask: sw),
        latestTelemMs: now,
        latestVision: VisionFrame(
          seq: step,
          timestampMs: now,
          imu: imu,
          detections: const [],
        ),
      ));
      if (step == 2 &&
          out.state == BotState.avoidObstacle &&
          out.command.leftPct == 0 &&
          out.command.rightPct == 0) {
        sawInstantZero = true;
      }
      if (out.note == 'avoid_reverse' && out.command.leftPct < 0) sawReverse = true;
      if (out.note == 'avoid_turn' && out.command.leftPct < out.command.rightPct) {
        sawTurnLeft = true;
      }
      if (out.note == 'avoid_stepout_fwd' &&
          out.command.leftPct > 0 &&
          out.command.rightPct > 0 &&
          out.command.intakePct == 0) {
        sawStepoutFwd = true;
      }
      if (step > 10 && out.state == BotState.scan) {
        returnedScan = true;
        break;
      }
    }
    expect(sawInstantZero, 'premature scrape halts in 1 tick');
    expect(sawReverse, 'premature scrape reverses');
    expect(sawTurnLeft, 'right bumper scrape turns left into open court');
    expect(sawStepoutFwd, 'premature single-bumper scrape executes avoid_stepout_fwd');
    expect(returnedScan, 'returns cleanly to scan after step-out');
  });

  test('CameraPose.v10Low matches protocol/hardware_v10_low.json v5.1', () {
    const pose = CameraPose.v10Low();
    expect((pose.mountHeightM - 0.476).abs() < 1e-6, 'v10Low mountHeightM');
    expect((pose.nominalPitchDownDeg - 27.0).abs() < 1e-6, 'v10Low pitchDownDeg');
    expect((pose.intakeForwardOffsetM - 0.010).abs() < 1e-6, 'v10Low intakeForwardOffsetM');
    expect((pose.rampLipForwardOffsetM - 0.005).abs() < 1e-6, 'v10Low rampLipForwardOffsetM');
    expect((pose.intakeLateralOffsetM - 0.054).abs() < 1e-6, 'v10Low +54mm left lens offset');
    expect((pose.funnelHalfWidthM - 0.203).abs() < 1e-6, 'v10Low funnelHalfWidthM');
    expect((pose.wallWiperHalfWidthM - 0.213).abs() < 1e-6, 'v10Low rear-fender outer half-width');
    final geom = CourtGeometry(pose);
    final pt = geom.projectToGround(0.5, 0.70, const ImuAttitude(pitchDownDeg: 27.0));
    expect(pt != null && (pt.lateralM + 0.054).abs() < 1e-6 && pt.forwardFromIntakeM > 0.3,
        'v10Low +54mm left-lens lateral compensation valid');
  });

  test('V10-Low-Fixed throttles intake_pct to 50% within 0.85 m of net (R9)', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0);
    final fsm = BallChaseFsm(pose: pose);
    fsm.startAutonomous(0);
    // Open-court ball at ~0.70 m (no net): intake ramps to 100%
    var openMaxIntake = 0;
    for (int i = 1; i <= 12; i++) {
      final out = fsm.tick(FsmTickInput(
        nowMs: i * 67,
        bleConnected: true,
        latestTelem: _okTelem(),
        latestTelemMs: i * 67,
        latestVision: VisionFrame(
          seq: i,
          timestampMs: i * 67,
          imu: imu,
          detections: const [
            Detection(
              cls: DetectionClass.tennisBall,
              left: 0.47,
              top: 0.65,
              right: 0.53,
              bottom: 0.71,
              confidence: 0.9,
            ),
          ],
        ),
      ));
      if (out.command.intakePct > openMaxIntake) openMaxIntake = out.command.intakePct;
    }
    expect(openMaxIntake == 100, 'open-court intake reaches 100% (got $openMaxIntake)');

    // Ball in front of net with net at ~0.75 m (<= 0.85 m): intake throttled to 50%
    final fsmNet = BallChaseFsm(pose: pose);
    fsmNet.startAutonomous(0);
    var netDrawOrChaseIntake = 0;
    for (int i = 1; i <= 12; i++) {
      final out = fsmNet.tick(FsmTickInput(
        nowMs: i * 67,
        bleConnected: true,
        latestTelem: _okTelem(),
        latestTelemMs: i * 67,
        latestVision: VisionFrame(
          seq: i,
          timestampMs: i * 67,
          imu: imu,
          detections: const [
            Detection(
              cls: DetectionClass.tennisBall,
              left: 0.46,
              top: 0.90,
              right: 0.54,
              bottom: 0.98,
              confidence: 0.9,
            ),
            Detection(
              cls: DetectionClass.tennisNet,
              left: 0.05,
              top: 0.58,
              right: 0.95,
              bottom: 0.72,
              confidence: 0.9,
            ),
          ],
        ),
      ));
      if (out.command.intakePct > netDrawOrChaseIntake) {
        netDrawOrChaseIntake = out.command.intakePct;
      }
    }
    expect(netDrawOrChaseIntake == 50,
        'near-net intake throttled to 50% (got $netDrawOrChaseIntake)');
  });

  test('V10-Low-Fixed v3.2 12-byte BLE TELEM & WheelOdometryFusion (R11)', () {
    // 1. 6-byte and 8-byte legacy fallback leave encoder deltas null
    const legacy6 = TelemPacket(
      vbatMv: 11900,
      switchMask: 0,
      ballCount: 2,
      statusFlags: 0,
      seq: 1,
    );
    final b6 = legacy6.encode();
    expect(b6.length == 6, 'legacy 6B TELEM length == 6');
    final d6 = TelemPacket.decode(b6);
    expect(!d6.hasEncoders && d6.leftEncTicksDelta == null && d6.rightEncTicksDelta == null,
        'legacy 6B TELEM has null encoder deltas');

    const legacy8 = TelemPacket(
      vbatMv: 12800,
      switchMask: 0,
      ballCount: 4,
      statusFlags: 0,
      seq: 2,
      tofLeftCm: 45,
      tofRightCm: 47,
    );
    final b8 = legacy8.encode();
    expect(b8.length == 8, 'legacy 8B TELEM length == 8');
    final d8 = TelemPacket.decode(b8);
    expect(!d8.hasEncoders && d8.tofLeftCm == 45 && d8.tofRightCm == 47,
        'legacy 8B TELEM preserves ToF with null encoder deltas');

    // 2. 12-byte Day-1 MVP packet (no ToF, signed negative + positive int16_le ticks)
    const mvp12 = TelemPacket(
      vbatMv: 19350,
      switchMask: BleSpec.swRadarClose,
      ballCount: 0,
      statusFlags: BleSpec.statusResetEpochAck,
      seq: 7,
      leftEncTicksDelta: -145,
      rightEncTicksDelta: 210,
    );
    final b12 = mvp12.encode();
    expect(b12.length == 12, 'V10 v3.2 TELEM length == 12');
    final d12 = TelemPacket.decode(b12);
    expect(d12.vbatMv == 19350 && d12.radarClose, '12B header round-trips');
    expect(d12.tofLeftCm == null && d12.tofRightCm == null,
        'Day-1 MVP absent ToF decodes as null');
    expect(d12.hasEncoders && d12.leftEncTicksDelta == -145 && d12.rightEncTicksDelta == 210,
        '12B signed int16_le encoder deltas round-trip');

    // 3. WheelOdometryFusion: graceful legacy fallback, straight drive, in-place pivot, and AR/gyro fusion
    final odo = WheelOdometryFusion();
    final legacyDelta = odo.integrateTelem(d6, dtS: 0.25);
    expect(!legacyDelta.valid && !odo.hasEncoderLock && odo.totalDistanceM == 0.0,
        'legacy 6B TELEM leaves WheelOdometryFusion inactive');

    // Straight forward 1 full Rev Z11 hub-wheel rev (90 ticks * 4.01 mm = 0.3609 m) in 0.50 s
    final fwdDelta = odo.integrateTelem(
      const TelemPacket(
        vbatMv: 12800,
        switchMask: 0,
        ballCount: 0,
        statusFlags: 0,
        seq: 8,
        leftEncTicksDelta: 90,
        rightEncTicksDelta: 90,
      ),
      dtS: 0.50,
    );
    expect(fwdDelta.valid && odo.hasEncoderLock, '12B TELEM locks encoder odometry');
    expect((odo.pose.xM - 0.3609).abs() < 1e-4 && odo.pose.yM.abs() < 1e-6,
        'straight 1-rev odometry x=${odo.pose.xM}');
    expect((fwdDelta.speedMps - 0.7218).abs() < 1e-3,
        'speedMps=${fwdDelta.speedMps} matches 0.722 m/s');

    // Pure CCW pivot: left -30 ticks, right +30 ticks -> ds == 0, dth = 60*0.00401/0.320 = +0.7519 rad
    final pivDelta = odo.integrateTelem(
      const TelemPacket(
        vbatMv: 12800,
        switchMask: 0,
        ballCount: 0,
        statusFlags: 0,
        seq: 9,
        leftEncTicksDelta: -30,
        rightEncTicksDelta: 30,
      ),
      dtS: 0.25,
    );
    expect(pivDelta.linearDispM.abs() < 1e-9, 'pure pivot has zero linear disp');
    expect((pivDelta.dThetaRad - (60 * 0.00401 / 0.320)).abs() < 1e-4,
        'pure pivot yaw=${pivDelta.dThetaRad}');

    // Gyro/ARKit yaw fusion overrides clay wheel-slip heading drift
    final odoFused = WheelOdometryFusion();
    final slipStep = odoFused.integrateTelem(
      const TelemPacket(
        vbatMv: 12800,
        switchMask: 0,
        ballCount: 0,
        statusFlags: 0,
        seq: 10,
        leftEncTicksDelta: 20,
        rightEncTicksDelta: 30, // ~40 mm clay slip suggests +0.1253 rad turn at 4.01 mm/tick
      ),
      dtS: 0.25,
      gyroDthRad: 0.0, // gyro proves robot drove straight
    );
    expect(slipStep.dThetaRad.abs() < 0.02,
        'gyro heading fusion suppresses clay wheel-slip yaw (got ${slipStep.dThetaRad})');
  });

  test('V10-Low radarClose engages ESP32-safe stealth creep (<=30% / 50%) & backs out after 2.5s stall', () {
    final fsm = BallChaseFsm(
      pose: const CameraPose.v10Low(),
      config: const FsmConfig(basketCapacity: 30),
    );
    fsm.startAutonomous(0);
    const ballDet = Detection(
      cls: DetectionClass.tennisBall,
      confidence: 0.90,
      left: 0.48,
      top: 0.70,
      right: 0.52,
      bottom: 0.74,
    );
    const radarTelem = TelemPacket(
      vbatMv: 12800,
      switchMask: BleSpec.swRadarClose,
      ballCount: 5,
      statusFlags: 0,
      seq: 1,
    );

    // First chase tick under radarClose: must engage stealth creep <=30% drive & <=50% intake!
    FsmTickOutput out = fsm.tick(FsmTickInput(
      nowMs: 100,
      bleConnected: true,
      latestTelem: radarTelem,
      latestTelemMs: 100,
      latestVision: VisionFrame(
        seq: 1,
        timestampMs: 100,
        imu: const ImuAttitude(pitchDownDeg: 27.0),
        detections: const [ballDet],
      ),
    ));
    expect(out.state == BotState.chase, 'enters chase under radarClose');
    expect(out.command.leftPct <= 30 && out.command.rightPct <= 30,
        'radarClose drive capped <=30% (got L=${out.command.leftPct}, R=${out.command.rightPct})');
    expect(out.command.intakePct <= 50,
        'radarClose intake capped <=50% (got ${out.command.intakePct})');

    // Sustained 2.6s radarClose stall without ball pickup must trigger clean avoidObstacle backout!
    for (int t = 200; t <= 2800; t += 100) {
      out = fsm.tick(FsmTickInput(
        nowMs: t,
        bleConnected: true,
        latestTelem: radarTelem,
        latestTelemMs: t,
        latestVision: VisionFrame(
          seq: t ~/ 100,
          timestampMs: t,
          imu: const ImuAttitude(pitchDownDeg: 27.0),
          detections: const [ballDet],
        ),
      ));
      if (out.state == BotState.avoidObstacle) break;
    }
    expect(out.state == BotState.avoidObstacle,
        '2.5s radarClose stall triggers avoidObstacle backout (got ${out.state})');
    expect(out.note == 'radar_stall_backout', 'note=${out.note}');
  });

  test('V10-Low Return-to-Home drives back to baseline on 30-ball basket full and stops at home', () {
    final fsm = BallChaseFsm(
      pose: const CameraPose.v10Low(),
      config: const FsmConfig(basketCapacity: 30),
    );
    fsm.setHomePose(const OdometryPose(xM: 0.0, yM: 0.0, thetaRad: 0.0));
    fsm.startAutonomous(0);

    const fullTelem = TelemPacket(
      vbatMv: 12800,
      switchMask: 0,
      ballCount: 30,
      statusFlags: 0,
      seq: 2,
    );
    final emptyVision = VisionFrame(
      seq: 2,
      timestampMs: 100,
      imu: const ImuAttitude(pitchDownDeg: 27.0),
      detections: const [],
    );

    // At (4.0, 0.0) facing +30 deg right of home (theta = pi - 0.52): target is CCW left (+err), so right > left!
    fsm.tick(FsmTickInput(
      nowMs: 100,
      bleConnected: true,
      latestTelem: fullTelem,
      latestTelemMs: 100,
      latestVision: emptyVision,
      currentPose: const OdometryPose(xM: 4.0, yM: 0.0, thetaRad: 2.62),
    ));
    final outSteer = fsm.tick(FsmTickInput(
      nowMs: 250,
      bleConnected: true,
      latestTelem: fullTelem,
      latestTelemMs: 250,
      latestVision: VisionFrame(
        seq: 3,
        timestampMs: 250,
        imu: const ImuAttitude(pitchDownDeg: 27.0),
        detections: const [],
      ),
      currentPose: const OdometryPose(xM: 4.0, yM: 0.0, thetaRad: 2.62),
    ));
    expect(outSteer.state == BotState.returningHome,
        'enters returningHome when 4m away (got ${outSteer.state})');
    expect(outSteer.command.intakePct == 0, 'intake OFF while returning home');
    expect(outSteer.command.rightPct > outSteer.command.leftPct,
        'CCW left turn toward home requires R > L (L=${outSteer.command.leftPct}, R=${outSteer.command.rightPct})');

    // Arriving within 0.55 m of home: must transition to basketFull and stop (0,0,0)!
    final outArrived = fsm.tick(FsmTickInput(
      nowMs: 350,
      bleConnected: true,
      latestTelem: fullTelem,
      latestTelemMs: 350,
      latestVision: VisionFrame(
        seq: 4,
        timestampMs: 350,
        imu: const ImuAttitude(pitchDownDeg: 27.0),
        detections: const [],
      ),
      currentPose: const OdometryPose(xM: 0.40, yM: 0.10, thetaRad: 3.14159265),
    ));
    expect(outArrived.state == BotState.basketFull,
        'transitions to basketFull upon arriving home (got ${outArrived.state})');
    expect(outArrived.note == 'basket_full_home', 'note=${outArrived.note}');
    expect(outArrived.command.leftPct == 0 && outArrived.command.rightPct == 0,
        'hard stops at home');
  });

  test('V5.3b two-stage net braking guard clamps linear, yaw & intake near net', () {
    final fsm = BallChaseFsm(pose: CameraPose.v10Low());
    fsm.startAutonomous(0);
    const imu = ImuAttitude(pitchDownDeg: 15.0);

    // Stage 1: net around ~1.15m (within netPreBrakeDistM=1.38m, outside netAvoidDistM=0.85m)
    // Run 25 ticks (1.6s) so smoother settles onto the clamped target
    FsmTickOutput? lastOut;
    for (int i = 1; i <= 25; i++) {
      lastOut = fsm.tick(FsmTickInput(
        nowMs: i * 67,
        bleConnected: true,
        latestTelem: _okTelem(),
        latestTelemMs: i * 67,
        latestVision: VisionFrame(
          seq: i,
          timestampMs: i * 67,
          imu: imu,
          detections: const [
            Detection(
              cls: DetectionClass.tennisBall,
              left: 0.72,
              top: 0.78,
              right: 0.80,
              bottom: 0.86,
              confidence: 0.9,
            ),
            Detection(
              cls: DetectionClass.tennisNet,
              left: 0.05,
              top: 0.62,
              right: 0.95,
              bottom: 0.78,
              confidence: 0.9,
            ),
          ],
        ),
      ));
    }
    final cmd1 = lastOut!.command;
    final lin1 = (cmd1.leftPct + cmd1.rightPct) * 0.5;
    final yaw1 = ((cmd1.leftPct - cmd1.rightPct) * 0.5).abs();
    expect(lin1 <= 34.5, 'Stage-1 pre-brake linear <= 34% (got $lin1)');
    expect(yaw1 <= 28.5, 'Stage-1 pre-brake yaw <= 28% (got $yaw1)');
    expect(cmd1.intakePct <= 50,
        'Stage-1 pre-brake intake <= 50% (got ${cmd1.intakePct})');

    // Stage 2: net within netAvoidDistM (0.85m) -> strict crawl + zero-swipe yaw cap
    for (int i = 26; i <= 50; i++) {
      lastOut = fsm.tick(FsmTickInput(
        nowMs: i * 67,
        bleConnected: true,
        latestTelem: _okTelem(),
        latestTelemMs: i * 67,
        latestVision: VisionFrame(
          seq: i,
          timestampMs: i * 67,
          imu: imu,
          detections: const [
            Detection(
              cls: DetectionClass.tennisBall,
              left: 0.46,
              top: 0.91,
              right: 0.54,
              bottom: 0.99,
              confidence: 0.9,
            ),
            Detection(
              cls: DetectionClass.tennisNet,
              left: 0.05,
              top: 0.78,
              right: 0.95,
              bottom: 0.93,
              confidence: 0.9,
            ),
          ],
        ),
      ));
    }
    final cmd2 = lastOut!.command;
    final lin2 = (cmd2.leftPct + cmd2.rightPct) * 0.5;
    final yaw2 = ((cmd2.leftPct - cmd2.rightPct) * 0.5).abs();
    expect(lin2 <= 18.5, 'Stage-2 crawl linear <= 18% (got $lin2)');
    expect(yaw2 <= 17.5, 'Stage-2 crawl yaw <= 17% (got $yaw2)');
    expect(cmd2.intakePct <= 50,
        'Stage-2 crawl intake <= 50% (got ${cmd2.intakePct})');
  });

  test('Rev R 14-byte BLE TELEM codec round-trips AS5600 wing flex + 0xFF fault sentinel', () {
    final t14 = const TelemPacket(
      vbatMv: 12850,
      switchMask: BleSpec.swLeftArm,
      ballCount: 14,
      statusFlags: 0,
      seq: 9,
      tofLeftCm: 45,
      tofRightCm: 0,
      leftEncTicksDelta: -18,
      rightEncTicksDelta: 24,
      wingLeftHalfDeg: 21, // 10.5 deg
      wingRightHalfDeg: TelemPacket.wingFaultSentinel, // fault -> null
    );
    final raw = t14.encode();
    expect(raw.length == 14, 'Rev R TELEM encodes to 14 bytes (got ${raw.length})');
    final dec = TelemPacket.decode(raw);
    expect(dec.hasEncoders && dec.leftEncTicksDelta == -18 && dec.rightEncTicksDelta == 24,
        'encoder deltas round-trip');
    expect(dec.hasWingFlex, 'hasWingFlex true when left sensor live');
    expect(dec.wingLeftDeg == 10.5, 'left wing 21 * 0.5 == 10.5 deg (got ${dec.wingLeftDeg})');
    expect(dec.wingRightDeg == null, '0xFF sentinel decodes to null fault');
  });

  test('Live Dart FFI -> C++17 V7.3b libtennisbot.so end-to-end bench-start & BLE CmdPacket bridge', () {
    const libPath = 'core/build/libtennisbot.so';
    if (!File(libPath).existsSync()) {
      stdout.writeln('    (skipped: $libPath not built)');
      return;
    }
    final brain = NativeTennisBotBrain.tryOpen(libraryPath: libPath);
    expect(brain != null, 'libtennisbot.so loads cleanly via dart:ffi');
    if (brain == null) return;
    try {
      brain.reset(
        priorX: 1.85,
        priorY: 7.85,
        priorTh: 0.0,
        basketCapacity: 30,
        parallelNetHug: true,
        requireSelfLocalize: false,
      );
      final snap0 = brain.snapshot(0.0);
      expect((snap0.ekfX - 1.85).abs() < 1e-3 && (snap0.ekfY - 7.85).abs() < 1e-3,
          'bench-start prior initialized (${snap0.ekfX}, ${snap0.ekfY})');

      // Step brain with 14-byte Rev R telemetry (left wing flexing 9.5 deg)
      final telem = const TelemPacket(
        vbatMv: 12900,
        switchMask: 0,
        ballCount: 2,
        statusFlags: 0,
        seq: 1,
        tofLeftCm: 120,
        tofRightCm: 120,
        leftEncTicksDelta: 12,
        rightEncTicksDelta: 12,
        wingLeftHalfDeg: 19, // 9.5 deg
        wingRightHalfDeg: 0,
      );
      final out = brain.step(
        tSec: 0.067,
        dtSec: 0.067,
        estDvM: 0.015,
        telem: telem,
        balls: const [BrainBallObs(1.4, -0.2)],
      );
      final cmd = out.toCmdPacket();
      expect(cmd.encode().length == 4, 'BLE CmdPacket encodes to 4 bytes');
      expect(out.vCmdMps.abs() <= 1.11, 'v_cmd within Rev Q hardware ceiling');

      // Basket full (30/30 verified pickups) cleanly enters kPhaseDone (3) with 0/0/0 command
      final fullTelem = const TelemPacket(
        vbatMv: 12600,
        switchMask: 0,
        ballCount: 30,
        statusFlags: BleSpec.statusBasketFull,
        seq: 2,
        tofLeftCm: 0,
        tofRightCm: 0,
        leftEncTicksDelta: 0,
        rightEncTicksDelta: 0,
        wingLeftHalfDeg: 0,
        wingRightHalfDeg: 0,
      );
      final doneOut = brain.step(tSec: 1.0, dtSec: 0.067, telem: fullTelem);
      expect(doneOut.phase == 3, 'kPhaseDone reached at 30/30 (got ${doneOut.phase})');
      expect(doneOut.vCmdMps.abs() < 1e-4 && doneOut.rollerPwm == 0,
          'robot halts cleanly when basket full');
    } finally {
      brain.dispose();
    }
  });

  test('CourtGeometry.projectLineToRobotFrame produces exact right-handed Hesse (rho, alpha)', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0);
    const geom = CourtGeometry(pose);
    const camAxleOffset = 0.330;

    // Exact inverse pinhole helper: right-handed robot axle (+lx forward, +ly LEFT) -> normalized pixel
    ({double x, double y}) toPx(double lx, double ly) {
      final forwardCam = lx - camAxleOffset;
      final lateralRight = -ly; // CourtGeometry lateralM is +right, -left
      final u = (lateralRight + pose.intakeLateralOffsetM) / forwardCam;
      final cx = 0.5 + u / (2.0 * pose.tanHalfHfov);
      final dep = math.atan(pose.mountHeightM / forwardCam);
      final rayDown = dep - imu.pitchDownDeg * math.pi / 180.0;
      final bottomY = 0.5 + math.tan(rayDown) / (2.0 * pose.tanHalfVfov);
      return (x: cx, y: bottomY);
    }

    // 1. Baseline ahead at lx = 3.0 m (spanning ly = -1.2 .. +1.2 m) -> rho = 3.0, alpha = 0
    final b0 = toPx(3.0, -1.2);
    final b1 = toPx(3.0, 1.2);
    final baseLine = geom.projectLineToRobotFrame(b0.x, b0.y, b1.x, b1.y, imu,
        cameraForwardFromAxleM: camAxleOffset);
    expect(baseLine != null, 'baseline ahead projects cleanly');
    expect((baseLine!.rhoM - 3.0).abs() < 0.01,
        'baseline rho == 3.0 m (got ${baseLine.rhoM})');
    expect(baseLine.alphaRad.abs() < 0.01,
        'baseline alpha == 0 rad (got ${baseLine.alphaRad})');

    // 2. Left sideline at ly = +2.0 m (spanning lx = 1.2 .. 4.0 m) -> rho = 2.0, alpha = +pi/2
    final l0 = toPx(1.2, 2.0);
    final l1 = toPx(4.0, 2.0);
    final leftLine = geom.projectLineToRobotFrame(l0.x, l0.y, l1.x, l1.y, imu,
        cameraForwardFromAxleM: camAxleOffset);
    expect(leftLine != null, 'left sideline projects cleanly');
    expect((leftLine!.rhoM - 2.0).abs() < 0.01,
        'left sideline rho == 2.0 m (got ${leftLine.rhoM})');
    expect((leftLine.alphaRad - math.pi / 2.0).abs() < 0.01,
        'left sideline alpha == +pi/2 (got ${leftLine.alphaRad})');

    // 3. Right sideline at ly = -2.0 m (spanning lx = 1.2 .. 4.0 m) -> rho = 2.0, alpha = -pi/2
    final r0 = toPx(1.2, -2.0);
    final r1 = toPx(4.0, -2.0);
    final rightLine = geom.projectLineToRobotFrame(r0.x, r0.y, r1.x, r1.y, imu,
        cameraForwardFromAxleM: camAxleOffset);
    expect(rightLine != null, 'right sideline projects cleanly');
    expect((rightLine!.rhoM - 2.0).abs() < 0.01,
        'right sideline rho == 2.0 m (got ${rightLine.rhoM})');
    expect((rightLine.alphaRad + math.pi / 2.0).abs() < 0.01,
        'right sideline alpha == -pi/2 (got ${rightLine.alphaRad})');

    // 4. Short 0.25 m smudge rejected by minLengthM filter
    final s0 = toPx(2.0, -0.10);
    final s1 = toPx(2.0, 0.15);
    final shortSeg = geom.projectLineToRobotFrame(s0.x, s0.y, s1.x, s1.y, imu,
        cameraForwardFromAxleM: camAxleOffset);
    expect(shortSeg == null, 'short 0.25 m smudge rejected');
  });

  test('Closed-loop VisionFrame (courtLines + ballBasket + balls) -> VisionToBrainAdapter -> C++17 EKF & BLE CmdPacket', () {
    const libPath = 'core/build/libtennisbot.so';
    if (!File(libPath).existsSync()) {
      stdout.writeln('    (skipped: $libPath not built)');
      return;
    }
    final brain = NativeTennisBotBrain.tryOpen(libraryPath: libPath);
    expect(brain != null, 'libtennisbot.so loads cleanly');
    if (brain == null) return;

    try {
      const pose = CameraPose.v10Low();
      const imu = ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0);
      const camAxleOffset = 0.330;

      // True robot pose facing diagonally into court; EKF starts with 0.36 m / 4 deg error!
      const trueX = 3.20;
      const trueY = 7.40;
      const trueTh = -0.35;
      brain.reset(
        priorX: 2.90,
        priorY: 7.60,
        priorTh: -0.28,
        basketCapacity: 30,
        parallelNetHug: true,
        requireSelfLocalize: false,
      );

      // Helper: project true court (wx, wy) -> robot axle local -> normalized iPhone pixel
      ({double x, double y}) courtToPx(double wx, double wy) {
        final dx = wx - trueX;
        final dy = wy - trueY;
        final c = math.cos(trueTh);
        final s = math.sin(trueTh);
        final lx = c * dx + s * dy;
        final ly = -s * dx + c * dy;
        final forwardCam = lx - camAxleOffset;
        final lateralRight = -ly;
        final u = (lateralRight + pose.intakeLateralOffsetM) / forwardCam;
        final cx = 0.5 + u / (2.0 * pose.tanHalfHfov);
        final dep = math.atan(pose.mountHeightM / forwardCam);
        final rayDown = dep - imu.pitchDownDeg * math.pi / 180.0;
        final bottomY = 0.5 + math.tan(rayDown) / (2.0 * pose.tanHalfVfov);
        return (x: cx, y: bottomY);
      }

      // Real ITF painted lines visible in camera view:
      // 1) Service line X = 6.400 (from Y = 4.2 to 5.4)
      final srv0 = courtToPx(6.400, 4.2);
      final srv1 = courtToPx(6.400, 5.4);
      // 2) Doubles sideline Y = +5.485 (from X = 4.6 to 8.2)
      final dbl0 = courtToPx(4.6, 5.485);
      final dbl1 = courtToPx(8.2, 5.485);
      // 3) Standing ball basket resting at court (5.60, 6.60)
      final bskPx = courtToPx(5.60, 6.60);
      // 4) Spill ball 0.94 m from standing basket (should be ignored by 1.08 m basket skip ring!)
      final spillBallPx = courtToPx(5.10, 5.80);
      // 5) Collectable open-court ball 1.75 m from standing basket (must be tracked!)
      final openBallPx = courtToPx(6.00, 4.90);

      final adapter = VisionToBrainAdapter();
      final odom = WheelOdometryFusion();
      adapter.reset(nowMs: 1000);

      late BrainBridgeOutput lastOut;
      for (int i = 0; i < 6; i++) {
        final nowMs = 1000 + (i + 1) * 67;
        final telem = TelemPacket(
          vbatMv: 12800,
          switchMask: 0,
          ballCount: 0,
          statusFlags: 0,
          seq: i + 1,
          tofLeftCm: 150,
          tofRightCm: 150,
          leftEncTicksDelta: 0,
          rightEncTicksDelta: 0,
          wingLeftHalfDeg: 0,
          wingRightHalfDeg: 0,
        );
        adapter.accumulateOdometry(odom.integrateTelem(telem, dtS: 0.067));
        final frame = VisionFrame(
          seq: i + 1,
          timestampMs: nowMs,
          imu: imu,
          detections: [
            Detection(
              cls: DetectionClass.ballBasket,
              left: bskPx.x - 0.04,
              top: bskPx.y - 0.16,
              right: bskPx.x + 0.04,
              bottom: bskPx.y,
              confidence: 0.88,
            ),
            Detection(
              cls: DetectionClass.tennisBall,
              left: spillBallPx.x - 0.012,
              top: spillBallPx.y - 0.016,
              right: spillBallPx.x + 0.012,
              bottom: spillBallPx.y,
              confidence: 0.91,
            ),
            Detection(
              cls: DetectionClass.tennisBall,
              left: openBallPx.x - 0.012,
              top: openBallPx.y - 0.016,
              right: openBallPx.x + 0.012,
              bottom: openBallPx.y,
              confidence: 0.92,
            ),
          ],
          courtLines: [
            CourtLineImageSeg(x0: srv0.x, y0: srv0.y, x1: srv1.x, y1: srv1.y, cls: 0),
            CourtLineImageSeg(x0: dbl0.x, y0: dbl0.y, x1: dbl1.x, y1: dbl1.y, cls: 0),
          ],
        );
        lastOut = adapter.step(
          brain: brain,
          nowMs: nowMs,
          pose: pose,
          vision: frame,
          telem: telem,
          driveMaxSpeedPct: 90,
          resetEpochBit: true,
        );
      }

      final posErr = math.sqrt(
        math.pow(lastOut.snapshot.ekfX - trueX, 2) +
            math.pow(lastOut.snapshot.ekfY - trueY, 2),
      );
      expect(lastOut.projectedLinesCount == 2,
          'both painted court lines projected (got ${lastOut.projectedLinesCount})');
      expect(posErr < 0.10,
          'EKF converged from 0.36 m error to < 0.10 m using iPhone court lines (got ${posErr.toStringAsFixed(3)} m)');
      expect(lastOut.snapshot.basketKnown,
          'brain learned standing basket position from VisionFrame');
      final bskErr = math.sqrt(
        math.pow(lastOut.snapshot.basketWx - 5.60, 2) +
            math.pow(lastOut.snapshot.basketWy - 6.60, 2),
      );
      expect(bskErr < 0.15,
          'learned basket court coordinates within 15 cm (got ${bskErr.toStringAsFixed(3)} m)');
      expect(lastOut.snapshot.nTrackedBalls == 1,
          'open-court ball tracked while 0.94 m basket-spill ball suppressed (got ${lastOut.snapshot.nTrackedBalls})');
      expect(lastOut.command.encode().length == 4 && lastOut.command.resetEpochBit,
          'BLE CmdPacket encodes cleanly and preserves resetEpochBit');
    } finally {
      brain.dispose();
    }
  });

  test('CourtMapTracker tracks handheld yaw, walking steps, seen coverage, persistent balls, and basket', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0);
    final tracker = CourtMapTracker(preset: CourtStartPreset.serviceCenter);
    // Start at (6.40, 0.0, theta=0) facing baseline (+X)
    expect((tracker.snapshot.xM - 6.40).abs() < 1e-3, 'starts at service T');

    // Helper: robot-local (+lx fwd, +ly left) -> pixel
    ({double x, double y}) toPx(double lx, double ly) {
      final forwardCam = lx - 0.330;
      final lateralRight = -ly;
      final u = (lateralRight + pose.intakeLateralOffsetM) / forwardCam;
      final cx = 0.5 + u / (2.0 * pose.tanHalfHfov);
      final dep = math.atan(pose.mountHeightM / forwardCam);
      final rayDown = dep - imu.pitchDownDeg * math.pi / 180.0;
      final bottomY = 0.5 + math.tan(rayDown) / (2.0 * pose.tanHalfVfov);
      return (x: cx, y: bottomY);
    }

    // Frame 1: see ball 2.5 m ahead at court (8.90, 0.40) and standing basket at (9.40, -1.50)
    final ball1 = toPx(2.50, 0.40);
    final bsk1 = toPx(3.00, -1.50);
    final s1 = tracker.updateFromVision(
      pose: pose,
      frame: VisionFrame(
        seq: 1,
        timestampMs: 1000,
        imu: imu,
        yawRad: 0.0,
        detections: [
          Detection(
            cls: DetectionClass.tennisBall,
            left: ball1.x - 0.015,
            top: ball1.y - 0.02,
            right: ball1.x + 0.015,
            bottom: ball1.y,
            confidence: 0.90,
          ),
          Detection(
            cls: DetectionClass.ballBasket,
            left: bsk1.x - 0.04,
            top: bsk1.y - 0.16,
            right: bsk1.x + 0.04,
            bottom: bsk1.y,
            confidence: 0.70,
          ),
        ],
      ),
    );
    expect(s1.coveragePct > 3.0, 'camera FOV paints seen-court cells (got ${s1.coveragePct})');
    expect(s1.balls.length == 1, '1 persistent ball mapped');
    expect((s1.balls.first.xM - 8.90).abs() < 0.05 && (s1.balls.first.yM - 0.40).abs() < 0.05,
        'mapped ball sits at court (8.90, 0.40)');
    expect(s1.basket != null && (s1.basket!.xM - 9.40).abs() < 0.05,
        'mapped basket sits at court X=9.40');

    // Frame 2: turn 90 deg LEFT (+pi/2) and take 1 walking step (+0.65 m) with empty view
    final s2 = tracker.updateFromVision(
      pose: pose,
      frame: VisionFrame(
        seq: 2,
        timestampMs: 1500,
        imu: imu,
        yawRad: math.pi / 2.0,
        stepDeltaM: 0.65,
        detections: const [],
      ),
    );
    expect((s2.thetaRad - math.pi / 2.0).abs() < 1e-4,
        'heading turns exact +pi/2 CCW with CoreMotion yaw (got ${s2.thetaRad})');
    expect(s2.trail.length >= 2, 'walk breadcrumb trail advances');
    expect(s2.balls.length == 1 && !s2.balls.first.seenNow,
        'ball stays pinned on map even after looking away');
    expect(s2.coveragePct > s1.coveragePct,
        'turning expands seen-court coverage');

    tracker.reset(preset: CourtStartPreset.baselineCenter);
    expect(tracker.snapshot.balls.isEmpty && tracker.snapshot.coveragePct == 0.0,
        'reset clears map cleanly');
  });

  test('CourtMapTracker handles +/-pi yaw wraparound (CCW & CW) and fast turns without lost rotation', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0);
    final tracker = CourtMapTracker(preset: CourtStartPreset.serviceCenter);

    // Seed at yaw = +3.0 rad
    tracker.updateFromVision(
      pose: pose,
      frame: const VisionFrame(seq: 1, timestampMs: 100, imu: imu, yawRad: 3.0, detections: []),
    );
    // Cross +pi -> -3.0 rad (+0.2832 rad CCW turn)
    final sCCW = tracker.updateFromVision(
      pose: pose,
      frame: const VisionFrame(seq: 2, timestampMs: 167, imu: imu, yawRad: -3.0, detections: []),
    );
    final expectedCCW = (2.0 * math.pi - 6.0); // ~+0.283185
    expect((sCCW.thetaRad - expectedCCW).abs() < 1e-3,
        'CCW wrap +3.0 -> -3.0 yields +0.283 rad (got ${sCCW.thetaRad})');

    // Cross back -3.0 -> +3.0 rad (-0.2832 rad CW turn) -> returns to 0.0
    final sCW = tracker.updateFromVision(
      pose: pose,
      frame: const VisionFrame(seq: 3, timestampMs: 234, imu: imu, yawRad: 3.0, detections: []),
    );
    expect(sCW.thetaRad.abs() < 1e-3,
        'CW wrap -3.0 -> +3.0 returns cleanly to 0 rad (got ${sCW.thetaRad})');

    // Fast 180-deg turn in 2 steps (+1.57, +1.57) must NOT drop angle
    tracker.updateFromVision(
      pose: pose,
      frame: const VisionFrame(seq: 4, timestampMs: 300, imu: imu, yawRad: 3.0 + math.pi / 2, detections: []),
    );
    final s180 = tracker.updateFromVision(
      pose: pose,
      frame: const VisionFrame(seq: 5, timestampMs: 367, imu: imu, yawRad: 3.0 + math.pi, detections: []),
    );
    expect((s180.thetaRad.abs() - math.pi).abs() < 1e-3,
        'fast 180-deg turn preserves full pi rad rotation (got ${s180.thetaRad})');
  });

  test('CourtMapTracker visual odom ignores 1 rolling ball, tracks 2+ static balls, and preserves footsteps', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0);

    ({double x, double y}) toPx(double lx, double ly) {
      final forwardCam = lx - 0.330;
      final lateralRight = -ly;
      final u = (lateralRight + pose.intakeLateralOffsetM) / forwardCam;
      final cx = 0.5 + u / (2.0 * pose.tanHalfHfov);
      final dep = math.atan(pose.mountHeightM / forwardCam);
      final rayDown = dep - imu.pitchDownDeg * math.pi / 180.0;
      final bottomY = 0.5 + math.tan(rayDown) / (2.0 * pose.tanHalfVfov);
      return (x: cx, y: bottomY);
    }

    Detection detAt(double lx, double ly) {
      final p = toPx(lx, ly);
      return Detection(
        cls: DetectionClass.tennisBall,
        left: p.x - 0.015,
        top: p.y - 0.02,
        right: p.x + 0.015,
        bottom: p.y,
        confidence: 0.90,
      );
    }

    // 1. Standing still while 1 ball rolls 0.30 m closer must NOT move phone pose
    final t1 = CourtMapTracker(preset: CourtStartPreset.serviceCenter);
    t1.updateFromVision(
      pose: pose,
      frame: VisionFrame(seq: 1, timestampMs: 100, imu: imu, yawRad: 0.0, detections: [detAt(3.0, 0.0)]),
    );
    final afterRoll = t1.updateFromVision(
      pose: pose,
      frame: VisionFrame(seq: 2, timestampMs: 167, imu: imu, yawRad: 0.0, detections: [detAt(2.7, 0.0)]),
    );
    expect((afterRoll.xM - 6.40).abs() < 1e-4,
        'single rolling ball cannot drag phone pose (got x=${afterRoll.xM})');

    // 2. Walking forward 0.20 m past 2 static balls -> visual odom advances xM by +0.20 m
    final t2 = CourtMapTracker(preset: CourtStartPreset.serviceCenter);
    t2.updateFromVision(
      pose: pose,
      frame: VisionFrame(
        seq: 1,
        timestampMs: 100,
        imu: imu,
        yawRad: 0.0,
        detections: [detAt(3.0, -0.6), detAt(3.6, 0.7)],
      ),
    );
    final afterWalk = t2.updateFromVision(
      pose: pose,
      frame: VisionFrame(
        seq: 2,
        timestampMs: 167,
        imu: imu,
        yawRad: 0.0,
        detections: [detAt(2.8, -0.6), detAt(3.4, 0.7)],
      ),
    );
    expect((afterWalk.xM - 6.60).abs() < 0.03,
        '2 static balls yield accurate +0.20 m walk displacement (got x=${afterWalk.xM})');

    // 3. Static balls (0 visual delta) with footstep pulse still applies stepDeltaM!
    final afterStep = t2.updateFromVision(
      pose: pose,
      frame: VisionFrame(
        seq: 3,
        timestampMs: 500,
        imu: imu,
        yawRad: 0.0,
        stepDeltaM: 0.65,
        detections: [detAt(2.8, -0.6), detAt(3.4, 0.7)],
      ),
    );
    expect((afterStep.xM - (afterWalk.xM + 0.65)).abs() < 0.03,
        'deadzone visual odom does not suppress footstep stepDeltaM');
  });

  test('CourtMapTracker preserves same-frame close balls, prunes picked-up balls, and rejects net/sky detections', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0);

    ({double x, double y}) toPx(double lx, double ly) {
      final forwardCam = lx - 0.330;
      final lateralRight = -ly;
      final u = (lateralRight + pose.intakeLateralOffsetM) / forwardCam;
      final cx = 0.5 + u / (2.0 * pose.tanHalfHfov);
      final dep = math.atan(pose.mountHeightM / forwardCam);
      final rayDown = dep - imu.pitchDownDeg * math.pi / 180.0;
      final bottomY = 0.5 + math.tan(rayDown) / (2.0 * pose.tanHalfVfov);
      return (x: cx, y: bottomY);
    }

    // Two distinct balls only 0.32 m apart (within 0.45 m track match radius) + 1 sky ball + 1 beyond-net ball
    final pA = toPx(1.80, -0.16);
    final pB = toPx(1.80, 0.16);
    final pFar = toPx(4.50, 0.0);
    final pNet = toPx(3.00, 0.0);
    final tracker = CourtMapTracker(preset: CourtStartPreset.serviceCenter);

    final s1 = tracker.updateFromVision(
      pose: pose,
      frame: VisionFrame(
        seq: 1,
        timestampMs: 1000,
        imu: imu,
        yawRad: 0.0,
        detections: [
          Detection(cls: DetectionClass.tennisBall, left: pA.x - 0.01, top: pA.y - 0.02, right: pA.x + 0.01, bottom: pA.y, confidence: 0.9),
          Detection(cls: DetectionClass.tennisBall, left: pB.x - 0.01, top: pB.y - 0.02, right: pB.x + 0.01, bottom: pB.y, confidence: 0.9),
          // Sky ball above horizon -> rejected
          const Detection(cls: DetectionClass.tennisBall, left: 0.48, top: 0.05, right: 0.52, bottom: 0.10, confidence: 0.95),
          // Net at 3.0 m + ball beyond net at 4.5 m -> rejected
          Detection(cls: DetectionClass.tennisNet, left: 0.1, top: 0.30, right: 0.9, bottom: pNet.y, confidence: 0.9),
          Detection(cls: DetectionClass.tennisBall, left: pFar.x - 0.01, top: pFar.y - 0.02, right: pFar.x + 0.01, bottom: pFar.y, confidence: 0.9),
          // Sky person -> rejected; Ground person at 2.5 m -> accepted
          const Detection(cls: DetectionClass.person, left: 0.1, top: 0.02, right: 0.2, bottom: 0.08, confidence: 0.9),
          Detection(cls: DetectionClass.person, left: 0.45, top: 0.25, right: 0.55, bottom: toPx(2.5, 0.0).y, confidence: 0.9),
        ],
      ),
    );
    expect(s1.balls.length == 2,
        '2 close balls in same frame stay distinct while sky & beyond-net balls rejected (got ${s1.balls.length})');
    expect(s1.livePeople.length == 1, 'only ground person mapped (got ${s1.livePeople.length})');

    // Now pick up both balls -> 12 empty frames staring straight at them prunes them cleanly
    late CourtMapSnapshot sPruned;
    for (int k = 0; k < 12; k++) {
      sPruned = tracker.updateFromVision(
        pose: pose,
        frame: VisionFrame(seq: 2 + k, timestampMs: 1100 + k * 67, imu: imu, yawRad: 0.0, detections: const []),
      );
    }
    expect(sPruned.balls.isEmpty, 'picked-up balls pruned after 12 clear frames (got ${sPruned.balls.length})');
  });

  test('CourtMapTracker brainSnap authority, clean EKF->handheld yaw handoff, and complete reset()', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0);
    final tracker = CourtMapTracker(preset: CourtStartPreset.netBenchLeft);

    const snap = BrainStateSnapshot(
      ekfX: 5.5,
      ekfY: 2.2,
      ekfTh: 0.40,
      ekfSigXy: 0.05,
      learnedXmax: 19.1,
      learnedYleft: 9.4,
      learnedYright: -8.8,
      coveragePct: 20.0,
      nTrackedBalls: 2,
      planEpoch: 1,
      phase: 1,
      basketKnown: true,
      basketWx: 7.0,
      basketWy: 6.5,
    );

    // While EKF owns pose, phone yaw advances to 1.25 rad
    final sEkf = tracker.updateFromVision(
      pose: pose,
      brainSnap: snap,
      frame: const VisionFrame(seq: 1, timestampMs: 1000, imu: imu, yawRad: 1.25, detections: []),
    );
    expect(sEkf.ekfLocked && (sEkf.xM - 5.5).abs() < 1e-4 && (sEkf.fenceXmax - 19.1).abs() < 1e-4,
        'brainSnap takes full pose & fence authority');
    expect(sEkf.basket != null && (sEkf.basket!.xM - 7.0).abs() < 1e-4, 'brainSnap basket adopted');

    // Handoff back to handheld with same yawRad=1.25 -> dth MUST be 0.0 (no sudden jump!)
    final sHand = tracker.updateFromVision(
      pose: pose,
      brainSnap: null,
      frame: const VisionFrame(seq: 2, timestampMs: 1067, imu: imu, yawRad: 1.25, detections: []),
    );
    expect(!sHand.ekfLocked && (sHand.thetaRad - 0.40).abs() < 1e-4,
        'EKF->handheld handoff preserves exact heading with zero yaw jump (got ${sHand.thetaRad})');

    // Reset clears _lastYawRad so next frame at arbitrary yawRad=2.5 produces zero jump
    tracker.reset(preset: CourtStartPreset.serviceCenter);
    final sAfterReset = tracker.updateFromVision(
      pose: pose,
      frame: const VisionFrame(seq: 3, timestampMs: 1134, imu: imu, yawRad: 2.50, detections: []),
    );
    expect(sAfterReset.thetaRad.abs() < 1e-4,
        'reset() clears _lastYawRad so first post-reset frame has dth == 0 (got ${sAfterReset.thetaRad})');
  });

  test('NaN, +/-Infinity, and inverted boxes never throw or hang across geometry, odometry, and CourtMapTracker', () {
    const pose = CameraPose.v10Low();
    const geom = CourtGeometry(pose);
    const badImu = ImuAttitude(pitchDownDeg: double.nan, rollDeg: double.infinity);

    expect(geom.horizonY(badImu).isFinite, 'horizonY finite on NaN/Inf IMU');
    expect(geom.projectToGround(double.nan, 0.5, const ImuAttitude(pitchDownDeg: 27.0)) == null,
        'projectToGround returns null on NaN');
    expect(geom.projectLineToRobotFrame(double.nan, 0.5, 0.6, 0.7, const ImuAttitude(pitchDownDeg: 27.0)) == null,
        'projectLineToRobotFrame returns null on NaN');

    final odom = WheelOdometryFusion();
    final d = odom.integrateTelem(
      const TelemPacket(
        vbatMv: 12800,
        switchMask: 0,
        ballCount: 0,
        statusFlags: 0,
        seq: 1,
        leftEncTicksDelta: 10,
        rightEncTicksDelta: 10,
      ),
      gyroDthRad: double.infinity,
    );
    expect(d.valid && odom.pose.thetaRad.isFinite, 'odometry _wrapAngle does not hang on Infinity');

    final tracker = CourtMapTracker();
    final sBad = tracker.updateFromVision(
      pose: pose,
      frame: const VisionFrame(
        seq: 1,
        timestampMs: 1000,
        imu: badImu,
        yawRad: double.infinity,
        stepDeltaM: double.nan,
        detections: [
          Detection(cls: DetectionClass.tennisBall, left: 0.8, top: 0.7, right: 0.2, bottom: 0.3, confidence: double.nan),
        ],
        courtLines: [
          CourtLineImageSeg(x0: double.nan, y0: double.infinity, x1: 0.5, y1: 0.8),
        ],
      ),
    );
    expect(sBad.xM.isFinite && sBad.yM.isFinite && sBad.thetaRad.isFinite,
        'CourtMapTracker stays finite & never throws on NaN/Infinity/inverted boxes');
  });

  test('BrainStepResult.toCmdPacket hard-clamps combined v+w speed to driveMaxSpeedPct and caps intakePct', () {
    const res = BrainStepResult(
      vCmdMps: 1.05,
      wCmdRadps: 2.50, // vr = 1.05 + 2.5*0.19 = 1.525 m/s (> 1.10 max!)
      rollerPwm: 100,
      planEpoch: 1,
      phase: 1,
      chkEvent: 0,
      chkMatched: 0,
    );
    final slowCmd = res.toCmdPacket(driveMaxSpeedPct: 30, maxIntakePct: 40);
    expect(slowCmd.leftPct.abs() <= 30 && slowCmd.rightPct.abs() <= 30,
        'combined v+w hard-clamped to PersonGuard 30% cap (got L:${slowCmd.leftPct} R:${slowCmd.rightPct})');
    expect(slowCmd.intakePct == 40, 'intake capped to 40% (got ${slowCmd.intakePct})');
  });

  test('CourtMapTracker persists, merges, and clears visual fence-base segments (cls == 1)', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0);
    final tracker = CourtMapTracker(preset: CourtStartPreset.serviceCenter);

    // Below-horizon fence-base line (~3.5 m ahead) + above-horizon sky line (must be ignored)
    final s1 = tracker.updateFromVision(
      pose: pose,
      frame: const VisionFrame(
        seq: 1,
        timestampMs: 1000,
        imu: imu,
        detections: [],
        courtLines: [
          CourtLineImageSeg(x0: 0.20, y0: 0.36, x1: 0.80, y1: 0.36, cls: 1),
          CourtLineImageSeg(x0: 0.10, y0: 0.05, x1: 0.90, y1: 0.05, cls: 1), // above horizon!
          CourtLineImageSeg(x0: 0.25, y0: 0.52, x1: 0.75, y1: 0.52, cls: 0), // painted court line
        ],
      ),
    );
    expect(s1.mappedFences.length == 1,
        'exactly 1 below-horizon fence segment mapped (got ${s1.mappedFences.length})');
    expect(s1.liveCourtLines.where((l) => l.cls == 0).length == 1,
        'painted court line stays cls=0');
    expect(s1.liveCourtLines.where((l) => l.cls == 1).length == 1,
        'fence base stays cls=1');

    // Second nearly identical fence observation merges smoothly instead of duplicating
    final s2 = tracker.updateFromVision(
      pose: pose,
      frame: const VisionFrame(
        seq: 2,
        timestampMs: 1067,
        imu: imu,
        detections: [],
        courtLines: [
          CourtLineImageSeg(x0: 0.21, y0: 0.365, x1: 0.79, y1: 0.365, cls: 1),
        ],
      ),
    );
    expect(s2.mappedFences.length == 1,
        'collinear fence observation merges into existing mapped fence (got ${s2.mappedFences.length})');

    // Looking away keeps fence pinned on map; reset() clears it cleanly
    final s3 = tracker.updateFromVision(
      pose: pose,
      frame: const VisionFrame(seq: 3, timestampMs: 1134, imu: imu, detections: []),
    );
    expect(s3.mappedFences.length == 1, 'mapped fence persists when camera looks away');
    tracker.reset();
    expect(tracker.snapshot.mappedFences.isEmpty, 'reset clears mappedFences');
  });

  test('Live FFI defaults to 360-deg self-localization, halts if unknown, and unlocks on setOperatorPose', () {
    final libPath = '${Directory.current.path}/core/build/libtennisbot.so';
    if (!File(libPath).existsSync()) {
      stdout.writeln('    (skipped: build core/build/libtennisbot.so first)');
      return;
    }
    final brain = NativeTennisBotBrain.tryOpen(libraryPath: libPath);
    expect(brain != null, 'libtennisbot.so opens cleanly');
    if (brain == null) return;
    try {
      // Default reset requires 360-deg look-around first (never assumes fixed bench!)
      brain.reset();
      final s0 = brain.snapshot(0.0);
      expect(s0.isLocalizing, 'brain starts in kPhaseLocalize (phase 4) by default');

      // Spin 360 deg with zero court lines visible -> MUST refuse to start & halt!
      BrainStepResult? lastStep;
      for (int k = 0; k < 160; k++) {
        lastStep = brain.step(
          tSec: k / 15.0,
          dtSec: 1.0 / 15.0,
          estDthRad: 0.95 / 15.0,
        );
        if (lastStep.isLocalizing) {
          expect(lastStep.vCmdMps.abs() < 1e-4 && lastStep.rollerPwm == 0,
              'in-place look-around only with roller off');
        }
        if (lastStep.needsOperatorPose) break;
      }
      expect(lastStep != null && lastStep.needsOperatorPose,
          'failed self-localization enters kPhaseNeedOperatorPose (phase 5)');
      expect(lastStep!.vCmdMps == 0.0 && lastStep.wCmdRadps == 0.0 && lastStep.rollerPwm == 0,
          'robot stays completely halted when asking operator for starting pose');

      // Human operator confirms starting pose -> unlocks cleanly!
      brain.setOperatorPose(xM: 12.2, yM: -3.4, thetaRad: math.pi);
      final sUnlocked = brain.snapshot(12.0);
      expect(!sUnlocked.needsOperatorPose && !sUnlocked.isLocalizing,
          'setOperatorPose clears halt and unlocks collection');
      expect((sUnlocked.ekfX - 12.2).abs() < 1e-3 && (sUnlocked.ekfY - (-3.4)).abs() < 1e-3,
          'EKF snapped to exact operator-confirmed court pose');

      // CourtMapTracker.setPose moves map pose & resets trail cleanly
      final map = CourtMapTracker();
      map.setPose(xM: 12.2, yM: -3.4, thetaRad: math.pi);
      expect((map.snapshot.xM - 12.2).abs() < 1e-3 && (map.snapshot.yM - (-3.4)).abs() < 1e-3,
          'CourtMapTracker.setPose updates map coordinates');
    } finally {
      brain.dispose();
    }
  });

  test('nativeBrainActive allows single-arm wall-hug skims while still enforcing dual-arm head-on escape', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0);
    final fsm = BallChaseFsm(pose: pose);
    fsm.startAutonomous(900);

    // Single left-arm graze with nativeBrainActive=true -> stays in scan (no hijack!)
    final outSingle = fsm.tick(FsmTickInput(
      nowMs: 1000,
      bleConnected: true,
      nativeBrainActive: true,
      latestTelemMs: 1000,
      latestTelem: const TelemPacket(
        vbatMv: 13200,
        switchMask: BleSpec.swLeftArm,
        ballCount: 0,
        statusFlags: 0,
        seq: 1,
      ),
      latestVision: const VisionFrame(
        seq: 1,
        timestampMs: 1000,
        imu: imu,
        detections: [],
      ),
    ));
    expect(outSingle.state == BotState.scan,
        'single-arm wall skim with nativeBrainActive=true stays in scan (got ${outSingle.state})');

    // Dual-arm head-on contact -> MUST still enter avoidObstacle!
    final outDual = fsm.tick(FsmTickInput(
      nowMs: 1067,
      bleConnected: true,
      nativeBrainActive: true,
      latestTelemMs: 1067,
      latestTelem: const TelemPacket(
        vbatMv: 13200,
        switchMask: BleSpec.swLeftArm | BleSpec.swRightArm,
        ballCount: 0,
        statusFlags: 0,
        seq: 2,
      ),
      latestVision: const VisionFrame(
        seq: 2,
        timestampMs: 1067,
        imu: imu,
        detections: [],
      ),
    ));
    expect(outDual.state == BotState.avoidObstacle,
        'dual-arm head-on contact MUST still trigger avoidObstacle (got ${outDual.state})');
  });

  test('HardExampleMonitor captures missed pickups, chute jams & low-conf balls with thermal/cooldown/cap guards', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0);
    final mon = HardExampleMonitor(maxCapturesPerSession: 3);

    VisionFrame closeBallFrame(int seq, int tsMs, {double conf = 0.85}) => VisionFrame(
          seq: seq,
          timestampMs: tsMs,
          imu: imu,
          detections: [
            Detection(
              cls: DetectionClass.tennisBall,
              left: 0.46,
              top: 0.82,
              right: 0.54,
              bottom: 0.90,
              confidence: conf,
            ),
          ],
        );

    VisionFrame emptyFrame(int seq, int tsMs) => VisionFrame(
          seq: seq,
          timestampMs: tsMs,
          imu: imu,
          detections: const [],
        );

    TelemPacket telemWith(int count, {int statusFlags = 0}) => TelemPacket(
          vbatMv: 13200,
          switchMask: 0,
          ballCount: count,
          statusFlags: statusFlags,
          seq: 1,
        );

    // 1. Successful pickup (ballCount increments 0 -> 1) MUST NOT trigger missed_pickup!
    expect(
      mon.evaluate(
        nowMs: 1000,
        pose: pose,
        vision: closeBallFrame(1, 1000),
        telem: telemWith(0),
        brainSnap: null,
        activeDetector: 'coreml',
        thermalState: 0,
        isAutonomous: true,
      ) == null,
      'close approach arms without immediate trigger',
    );
    expect(
      mon.evaluate(
        nowMs: 1800,
        pose: pose,
        vision: emptyFrame(2, 1800),
        telem: telemWith(1),
        brainSnap: null,
        activeDetector: 'coreml',
        thermalState: 0,
        isAutonomous: true,
      ) == null,
      'ballCount++ disarms cleanly',
    );
    expect(mon.captureCount == 0, 'zero false captures on clean pickup');

    // 2. Missed pickup (close ball disappears >= 1.8 s with no ballCount++) -> triggers missed_pickup!
    mon.evaluate(
      nowMs: 3000,
      pose: pose,
      vision: closeBallFrame(3, 3000),
      telem: telemWith(1),
      brainSnap: null,
      activeDetector: 'coreml',
      thermalState: 0,
      isAutonomous: true,
    );
    final missed = mon.evaluate(
      nowMs: 5000,
      pose: pose,
      vision: emptyFrame(4, 5000),
      telem: telemWith(1),
      brainSnap: null,
      activeDetector: 'coreml',
      thermalState: 0,
      isAutonomous: true,
    );
    expect(missed != null && missed.reason == HardExampleReason.missedPickup,
        'missed pickup triggers capture');
    expect(missed!.metadataJson.contains('"missed_pickup"'), 'metadata JSON tags reason');

    // 3. Global 4s cooldown blocks immediate low_conf_ball at t=6000
    expect(
      mon.evaluate(
        nowMs: 6000,
        pose: pose,
        vision: closeBallFrame(5, 6000, conf: 0.30),
        telem: telemWith(1),
        brainSnap: null,
        activeDetector: 'coreml',
        thermalState: 0,
        isAutonomous: true,
      ) == null,
      'global cooldown suppresses burst capture',
    );

    // 4. Thermal >= 2 (.serious/.critical) suppresses capture even after cooldown
    expect(
      mon.evaluate(
        nowMs: 12000,
        pose: pose,
        vision: closeBallFrame(6, 12000, conf: 0.30),
        telem: telemWith(1),
        brainSnap: null,
        activeDetector: 'coreml',
        thermalState: 2,
        isAutonomous: true,
      ) == null,
      'serious thermal state pauses hard-example capture',
    );

    // 5. After cooldown + cool thermal -> low_conf_ball fires (capture #2)
    final lowConf = mon.evaluate(
      nowMs: 12500,
      pose: pose,
      vision: closeBallFrame(7, 12500, conf: 0.30),
      telem: telemWith(1),
      brainSnap: null,
      activeDetector: 'coreml',
      thermalState: 0,
      isAutonomous: true,
    );
    expect(lowConf != null && lowConf.reason == HardExampleReason.lowConfBall,
        'low-confidence ball triggers capture');

    // 6. Chute jam rising edge fires (capture #3 -> hits session cap 3)
    final jam = mon.evaluate(
      nowMs: 18000,
      pose: pose,
      vision: emptyFrame(8, 18000),
      telem: telemWith(1, statusFlags: BleSpec.statusChuteJam),
      brainSnap: null,
      activeDetector: 'coreml',
      thermalState: 0,
      isAutonomous: true,
    );
    expect(jam != null && jam.reason == HardExampleReason.chuteJam,
        'chute jam triggers capture');
    expect(mon.captureCount == 3, 'captureCount reaches maxCapturesPerSession=3');

    // 7. Session cap prevents any 4th capture
    expect(
      mon.evaluate(
        nowMs: 40000,
        pose: pose,
        vision: closeBallFrame(9, 40000, conf: 0.28),
        telem: telemWith(1),
        brainSnap: null,
        activeDetector: 'coreml',
        thermalState: 0,
        isAutonomous: true,
      ) == null,
      'session cap blocks captures past maxCapturesPerSession',
    );
  });

  test('Rev Z15 P0 fixes: nativeBrainActive prevents 13.2s scan kill & net hijack + 1.50 m/s FFI defaults', () {
    final fsm = BallChaseFsm(pose: const CameraPose.v10Low());
    fsm.startAutonomous(0);
    const telem = TelemPacket(
      vbatMv: 13100,
      switchMask: 0,
      ballCount: 0,
      statusFlags: 0,
      seq: 1,
    );
    // 1. Run 25 seconds (well past legacy 13.2 s 24-step scan timeout) with zero balls visible
    FsmTickOutput? last;
    for (int t = 100; t <= 25000; t += 200) {
      last = fsm.tick(FsmTickInput(
        nowMs: t,
        bleConnected: true,
        latestTelem: telem,
        latestTelemMs: t,
        latestVision: VisionFrame(
          seq: t ~/ 200,
          timestampMs: t,
          imu: const ImuAttitude(pitchDownDeg: 27.0),
          detections: const [],
        ),
        nativeBrainActive: true,
      ));
    }
    expect(last!.state == BotState.scan,
        'nativeBrainActive stays in BotState.scan past 25 s (got ${last.state}, note=${last.note})');
    expect(last.note == 'native_brain_scan',
        'nativeBrainActive reports native_brain_scan (got ${last.note})');

    // 2. Tennis net inside 0.65 m MUST NOT hijack V60Brain into netStealth or avoidObstacle
    final netOut = fsm.tick(FsmTickInput(
      nowMs: 25200,
      bleConnected: true,
      latestTelem: telem,
      latestTelemMs: 25200,
      latestVision: VisionFrame(
        seq: 999,
        timestampMs: 25200,
        imu: const ImuAttitude(pitchDownDeg: 27.0),
        detections: const [
          Detection(
            cls: DetectionClass.tennisNet,
            left: 0.1,
            top: 0.45,
            right: 0.9,
            bottom: 0.88,
            confidence: 0.90,
          ),
        ],
      ),
      nativeBrainActive: true,
    ));
    expect(netOut.state == BotState.scan,
        'nativeBrainActive owns net control without FSM netStealth/avoidObstacle hijack (got ${netOut.state})');

    // 3. Rev Z15 FFI toCmdPacket defaults (1.50 m/s max, 0.320 m track)
    const step = BrainStepResult(
      vCmdMps: 0.75,
      wCmdRadps: 0.0,
      rollerPwm: 80,
      planEpoch: 1,
      phase: BrainStepResult.phaseCollect,
      chkEvent: 0,
      chkMatched: 0,
    );
    final cmd = step.toCmdPacket();
    expect(cmd.leftPct == 50 && cmd.rightPct == 50,
        '0.75 m/s at 1.50 m/s Rev Z15 max maps to 50% drive (got L=${cmd.leftPct}, R=${cmd.rightPct})');
  });

  stdout.writeln('\nSummary: $_passed passed, $_failed failed.');
  if (_failed > 0) exit(1);
}
