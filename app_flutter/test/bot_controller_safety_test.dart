import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_app/services/bot_controller.dart';
import 'package:tennisbot_app/services/settings_store.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

class _RecordingTransport implements BotTransport {
  final _ctrl = StreamController<TelemPacket>.broadcast();
  bool _connected = false;
  bool failNextConnect = false;
  final List<CmdPacket> sent = <CmdPacket>[];

  @override
  bool get isConnected => _connected;

  @override
  int? get negotiatedProtocolVersion =>
      _connected ? BleSpec.protocolVersion : null;

  @override
  Stream<TelemPacket> get telemetryStream => _ctrl.stream;

  @override
  Stream<LaunchTelem> get launchTelemStream => const Stream<LaunchTelem>.empty();

  @override
  Future<void> connect() async {
    _connected = !failNextConnect;
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
  }

  void emitTelem(TelemPacket pkt) => _ctrl.add(pkt);

  @override
  void sendLatestCommand(Uint8List cmdBytes) {
    if (!_connected) return;
    sent.add(CmdPacket.decode(cmdBytes));
  }

  @override
  void sendLaunchCmd(Uint8List cmdBytes) {}

  @override
  void dispose() {
    _ctrl.close();
  }
}

void main() {
  const libPath = '../core/build/libtennisbot.so';
  final hasNativeLib = File(libPath).existsSync();

  NativeTennisBotBrain? openNative() =>
      hasNativeLib ? NativeTennisBotBrain.tryOpen(libraryPath: libPath) : null;

  VisionFrame ballFrame(int seq, int tsMs, {List<Detection> extra = const []}) {
    return VisionFrame(
      seq: seq,
      timestampMs: tsMs,
      imu: const ImuAttitude(pitchDownDeg: 27.0),
      detections: [
        const Detection(
          cls: DetectionClass.tennisBall,
          left: 0.48,
          top: 0.54,
          right: 0.52,
          bottom: 0.60,
          confidence: 0.92,
        ),
        ...extra,
      ],
    );
  }

  TelemPacket okTelem(
    int seq, {
    int vbatMv = 12850,
    int switchMask = 0,
    int ballCount = 0,
    int statusFlags = 0,
  }) =>
      TelemPacket(
        vbatMv: vbatMv,
        switchMask: switchMask,
        ballCount: ballCount,
        statusFlags: statusFlags,
        seq: seq,
        tofLeftCm: 150,
        tofRightCm: 150,
        leftEncTicksDelta: 0,
        rightEncTicksDelta: 0,
        wingLeftHalfDeg: 0,
        wingRightHalfDeg: 0,
      );

  test('ESTOP overrides live nativeBrain immediately and clearEstop does not auto-resume', () async {
    final transport = _RecordingTransport();
    final brain = openNative();
    final ctrl = BotController(transport: transport, nativeBrain: brain);
    addTearDown(ctrl.dispose);

    await transport.connect();
    transport.emitTelem(okTelem(1));
    await Future<void>.delayed(Duration.zero);

    final now = DateTime.now().millisecondsSinceEpoch;
    ctrl.injectTestVisionFrame(ballFrame(0, now));
    ctrl.startAuto();
    ctrl.tickNow(visionOverride: ballFrame(1, now));
    expect(ctrl.fsm.state == BotState.chase || ctrl.fsm.state == BotState.scan, isTrue);

    transport.sent.clear();
    ctrl.triggerEstop();
    expect(ctrl.fsm.state, BotState.fault);
    expect(ctrl.fsm.faultReason, FaultReason.estopLatched);
    expect(transport.sent, isNotEmpty);
    final estopCmd = transport.sent.last;
    expect(estopCmd.leftPct, 0);
    expect(estopCmd.rightPct, 0);
    expect(estopCmd.intakePct, 0);
    expect(estopCmd.isEstopLatched, isTrue);

    // Clear ESTOP moves to pausedUser (0,0,0), NEVER auto-resumes driving
    ctrl.clearEstop();
    expect(ctrl.fsm.state, BotState.pausedUser);
    expect(transport.sent.last.leftPct, 0);
    expect(transport.sent.last.rightPct, 0);
    expect(transport.sent.last.intakePct, 0);
  });

  test('PersonGuard STOP (2-of-3 <= 1.35 m) overrides nativeBrain and locks manual resume at < 0.8 m', () async {
    final transport = _RecordingTransport();
    final brain = openNative();
    final ctrl = BotController(transport: transport, nativeBrain: brain);
    addTearDown(ctrl.dispose);

    await transport.connect();
    transport.emitTelem(okTelem(1));
    await Future<void>.delayed(Duration.zero);

    final now = DateTime.now().millisecondsSinceEpoch;
    ctrl.injectTestVisionFrame(ballFrame(0, now));
    ctrl.startAuto();
    ctrl.tickNow(visionOverride: ballFrame(1, now));

    // Close person at bottom=0.92 (~0.25 m ahead, inside both stopDistM and manualResume < 0.8 m)
    const closePerson = Detection(
      cls: DetectionClass.person,
      left: 0.35,
      top: 0.25,
      right: 0.65,
      bottom: 0.92,
      confidence: 0.94,
    );
    ctrl.tickNow(visionOverride: ballFrame(2, now + 67, extra: [closePerson]));
    ctrl.tickNow(visionOverride: ballFrame(3, now + 134, extra: [closePerson]));

    expect(ctrl.fsm.state, BotState.pausedPerson);
    expect(ctrl.lastOutput?.manualResumeRequired, isTrue);
    final cmd = transport.sent.last;
    expect(cmd.leftPct, 0);
    expect(cmd.rightPct, 0);
    expect(cmd.intakePct, 0);
  });

  test('PersonGuard SLOW (1-hit <= 2.2 m) hard-caps nativeBrain drive <= 30% and intake <= 40%', () async {
    final transport = _RecordingTransport();
    final brain = openNative();
    final ctrl = BotController(transport: transport, nativeBrain: brain);
    addTearDown(ctrl.dispose);

    await transport.connect();
    transport.emitTelem(okTelem(1));
    await Future<void>.delayed(Duration.zero);
    ctrl.setDriveMaxSpeedPct(100);

    final now = DateTime.now().millisecondsSinceEpoch;
    ctrl.injectTestVisionFrame(ballFrame(0, now));
    ctrl.startAuto();
    // Person at bottom=0.38 (~1.77 m ahead at 27 deg pitch: inside slow 2.2 m, outside stop 1.35 m)
    const slowPerson = Detection(
      cls: DetectionClass.person,
      left: 0.40,
      top: 0.12,
      right: 0.60,
      bottom: 0.38,
      confidence: 0.90,
    );
    transport.sent.clear();
    ctrl.tickNow(visionOverride: ballFrame(1, now, extra: [slowPerson]));

    expect(ctrl.fsm.state, isNot(BotState.fault));
    expect(ctrl.fsm.state, isNot(BotState.pausedPerson));
    expect(transport.sent, isNotEmpty);
    final cmd = transport.sent.last;
    expect(cmd.leftPct.abs(), lessThanOrEqualTo(30));
    expect(cmd.rightPct.abs(), lessThanOrEqualTo(30));
    expect(cmd.intakePct.abs(), lessThanOrEqualTo(40));
  });

  test('Low battery, basket full, hard bumper avoidObstacle, and Manual mode override nativeBrain', () async {
    final transport = _RecordingTransport();
    final brain = openNative();
    final ctrl = BotController(transport: transport, nativeBrain: brain);
    addTearDown(ctrl.dispose);

    await transport.connect();
    transport.emitTelem(okTelem(1));
    await Future<void>.delayed(Duration.zero);

    final now = DateTime.now().millisecondsSinceEpoch;
    ctrl.injectTestVisionFrame(ballFrame(0, now));
    ctrl.startAuto();
    ctrl.tickNow(visionOverride: ballFrame(1, now));

    // 1a. Single-side bumper skim stays in chase so V60Brain can smoothly hug the fence!
    transport.emitTelem(okTelem(2, switchMask: BleSpec.swLeftArm));
    await Future<void>.delayed(Duration.zero);
    ctrl.tickNow(visionOverride: ballFrame(2, now + 67));
    expect(ctrl.fsm.state, BotState.chase);

    // 1b. Hard dual-arm head-on bumper hit -> enters avoidObstacle -> 1-tick zero (NOT clobbered by nativeBrain!)
    transport.emitTelem(
        okTelem(3, switchMask: BleSpec.swLeftArm | BleSpec.swRightArm));
    await Future<void>.delayed(Duration.zero);
    ctrl.tickNow(visionOverride: ballFrame(3, now + 134));
    expect(ctrl.fsm.state, BotState.avoidObstacle);
    expect(transport.sent.last.leftPct, 0);
    expect(transport.sent.last.rightPct, 0);

    // 2. Manual mode overrides nativeBrain and transmits exact manual + polarity command (with ramp)
    ctrl.setPolarity(invertLeft: true);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    ctrl.setManualDrive(60, 60);
    expect(ctrl.fsm.state, BotState.manual);
    expect(transport.sent.last.leftPct, lessThan(0));
    expect(transport.sent.last.rightPct, greaterThan(0));
    expect(transport.sent.last.leftPct, -transport.sent.last.rightPct);

    // 3. setManualIntake ticks live (with ramp) and stopManualAll zeros BOTH drive and intake
    await Future<void>.delayed(const Duration(milliseconds: 80));
    ctrl.setManualIntake(80);
    expect(transport.sent.last.intakePct, greaterThan(0));
    ctrl.stopManualAll();
    expect(ctrl.manualIntake, 0);
    expect(transport.sent.last.leftPct, 0);
    expect(transport.sent.last.rightPct, 0);
    expect(transport.sent.last.intakePct, 0);

    // 4. Low battery fault halts robot
    transport.emitTelem(okTelem(3, vbatMv: 9500, statusFlags: BleSpec.statusLowBattLatched));
    await Future<void>.delayed(Duration.zero);
    ctrl.tickNow(visionOverride: ballFrame(3, now + 134));
    expect(ctrl.fsm.state, BotState.fault);
    expect(ctrl.fsm.faultReason, FaultReason.lowBattery);
    expect(transport.sent.last.leftPct, 0);
    expect(transport.sent.last.rightPct, 0);
    expect(transport.sent.last.intakePct, 0);
  });

  test('FlightRecorder logs actual transmitted command when nativeBrain drives', () async {
    if (!hasNativeLib) return;
    final transport = _RecordingTransport();
    final brain = openNative();
    expect(brain, isNotNull);
    final ctrl = BotController(transport: transport, nativeBrain: brain);
    addTearDown(ctrl.dispose);

    await transport.connect();
    transport.emitTelem(okTelem(1));
    await Future<void>.delayed(Duration.zero);

    final now = DateTime.now().millisecondsSinceEpoch;
    ctrl.injectTestVisionFrame(ballFrame(0, now));
    ctrl.startAuto();
    ctrl.tickNow(visionOverride: ballFrame(1, now));
    expect(ctrl.lastBrainOutput, isNotNull);
    final actualCmd = ctrl.lastBrainOutput!.command;
    expect(ctrl.lastOutput!.command.leftPct, actualCmd.leftPct);
    expect(ctrl.lastOutput!.command.rightPct, actualCmd.rightPct);
    expect(ctrl.recorder.entries.last.leftPct, actualCmd.leftPct);
    expect(ctrl.recorder.entries.last.rightPct, actualCmd.rightPct);
  });

  test('cycleHardwareProfile & setMountPreset preserve ESTOP, homePose, live FOV & correct pitch', () async {
    final transport = _RecordingTransport();
    final ctrl = BotController(transport: transport);
    addTearDown(ctrl.dispose);

    await transport.connect();
    ctrl.setHomeHere();
    await ctrl.toggleLens(); // switch to 1x (70.0/55.4 deg 4:3)
    ctrl.triggerEstop();
    expect(ctrl.fsm.faultReason, FaultReason.estopLatched);
    expect(ctrl.fsm.homePose, isNotNull);

    // V10-Low (27 deg) -> V9 Peak (15 deg) -> V8.8 (15 deg) -> V10-Low (27 deg)
    ctrl.cycleHardwareProfile();
    expect(ctrl.settings.hardwareProfile, HardwareProfile.v9ApexPeak);
    expect(ctrl.settings.nominalPitchDownDeg, 15.0);
    expect(ctrl.fsm.faultReason, FaultReason.estopLatched);
    expect(ctrl.fsm.homePose, isNotNull);
    expect(ctrl.fsm.geometry.pose.hfovDeg, 70.0);

    ctrl.cycleHardwareProfile();
    expect(ctrl.settings.hardwareProfile, HardwareProfile.v88);
    expect(ctrl.settings.nominalPitchDownDeg, 15.0);

    ctrl.cycleHardwareProfile();
    expect(ctrl.settings.hardwareProfile, HardwareProfile.v10Low);
    expect(ctrl.settings.nominalPitchDownDeg, 27.0);
    expect(ctrl.fsm.faultReason, FaultReason.estopLatched);

    ctrl.setMountPreset(heightM: 0.30, pitchDownDeg: 21.0);
    expect(ctrl.fsm.faultReason, FaultReason.estopLatched);
    expect(ctrl.fsm.homePose, isNotNull);
  });

  test('toggleConnection handles failed connect and ticks FSM cleanly on disconnect', () async {
    final transport = _RecordingTransport()..failNextConnect = true;
    final ctrl = BotController(transport: transport);
    addTearDown(ctrl.dispose);

    await ctrl.toggleConnection();
    expect(ctrl.isConnected, isFalse);
    expect(ctrl.visionRunning, isFalse);

    transport.failNextConnect = false;
    await ctrl.toggleConnection();
    expect(ctrl.isConnected, isTrue);
    expect(ctrl.visionRunning, isTrue);

    final now = DateTime.now().millisecondsSinceEpoch;
    transport.emitTelem(okTelem(1));
    await Future<void>.delayed(Duration.zero);
    ctrl.injectTestVisionFrame(ballFrame(0, now));
    ctrl.startAuto();
    expect(ctrl.fsm.state == BotState.scan || ctrl.fsm.state == BotState.chase, isTrue);

    await ctrl.toggleConnection();
    expect(ctrl.isConnected, isFalse);
    expect(ctrl.visionRunning, isFalse);
    expect(ctrl.fsm.state, BotState.fault);
    expect(ctrl.fsm.faultReason, FaultReason.bleDisconnected);
  });

  test('startAuto spins to self-localize first, halts & prompts operator on failure, and unlocks on confirm', () async {
    if (!hasNativeLib) return;
    final transport = _RecordingTransport();
    final brain = openNative();
    expect(brain, isNotNull);
    final spoken = <String>[];
    final ctrl = BotController(
      transport: transport,
      nativeBrain: brain,
      onSpeak: spoken.add,
    );
    addTearDown(ctrl.dispose);

    await transport.connect();
    transport.emitTelem(okTelem(1));
    await Future<void>.delayed(Duration.zero);

    final baseMs = DateTime.now().millisecondsSinceEpoch;
    ctrl.injectTestVisionFrame(ballFrame(0, baseMs));
    ctrl.startAuto(); // defaults to requireSelfLocalize: true!
    expect(ctrl.isSelfLocalizing, isTrue);
    expect(ctrl.needsOperatorPose, isFalse);
    expect(transport.sent.last.intakePct, 0); // roller OFF during look-around!

    // Spin 360 deg with zero court lines visible (e.g. indoor room) via synthetic encoder rotation
    var seq = 2;
    for (int k = 0; k < 155; k++) {
      // Simulate pure in-place CCW wheel spin (L = -10 ticks, R = +10 ticks => ~+0.067 rad/tick)
      transport.emitTelem(TelemPacket(
        vbatMv: 12800,
        switchMask: 0,
        ballCount: 0,
        statusFlags: 0,
        seq: seq++,
        leftEncTicksDelta: -10,
        rightEncTicksDelta: 10,
      ));
      await Future<void>.delayed(Duration.zero);
      ctrl.tickNow(visionOverride: ballFrame(seq, DateTime.now().millisecondsSinceEpoch));
      if (ctrl.needsOperatorPose) break;
    }

    expect(ctrl.needsOperatorPose, isTrue);
    expect(ctrl.isSelfLocalizing, isFalse);
    expect(transport.sent.last.leftPct, 0);
    expect(transport.sent.last.rightPct, 0);
    expect(transport.sent.last.intakePct, 0);
    expect(spoken.any((s) => s.contains('starting spot')), isTrue);

    // Human confirms starting spot on map -> unlocks cleanly!
    ctrl.confirmOperatorStartPose(xM: 12.0, yM: -3.5, thetaRad: 3.14159);
    expect(ctrl.needsOperatorPose, isFalse);
    expect(ctrl.isSelfLocalizing, isFalse);
    expect(ctrl.courtMapSnapshot.xM, closeTo(12.0, 1e-2));
    expect(ctrl.courtMapSnapshot.yM, closeTo(-3.5, 1e-2));
    expect(spoken.any((s) => s.contains('confirmed')), isTrue);
  });
}
