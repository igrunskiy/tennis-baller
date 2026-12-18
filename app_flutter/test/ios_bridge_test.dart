import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_app/services/bot_controller.dart';
import 'package:tennisbot_app/services/ios_platform_bridge.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('NativeVisionEvent parses IMU attitude, thermal flag, detections, ballBasket, and courtLines', () {
    final ev = NativeVisionEvent.tryParse({
      'seq': 42,
      'tsMs': 1700000000000,
      'pitchDownDeg': 27.0,
      'rollDeg': -1.2,
      'detector': 'hybrid_ycbcr',
      'thermalCritical': false,
      'farBallBearingRad': 0.18,
      'detections': [
        {
          'cls': 'tennisBall',
          'l': 0.45,
          't': 0.50,
          'r': 0.50,
          'b': 0.56,
          'conf': 0.88,
          'far': false,
        },
        {
          'cls': 'ballBasket',
          'l': 0.62,
          't': 0.42,
          'r': 0.74,
          'b': 0.76,
          'conf': 0.65,
          'far': false,
        },
        {
          'cls': 'person',
          'l': 0.10,
          't': 0.25,
          'r': 0.30,
          'b': 0.65,
          'conf': 0.91,
          'far': false,
        },
        {
          'cls': 'unknown_class',
          'l': 0.0,
          't': 0.0,
          'r': 0.1,
          'b': 0.1,
          'conf': 0.99,
        },
      ],
      'courtLines': [
        {'x0': 0.15, 'y0': 0.62, 'x1': 0.85, 'y1': 0.62, 'cls': 0},
      ],
    });

    expect(ev, isNotNull);
    expect(ev!.frame.seq, 42);
    expect(ev.detector, 'hybrid_ycbcr');
    expect(ev.frame.imu.pitchDownDeg, 27.0);
    expect(ev.frame.imu.rollDeg, -1.2);
    expect(ev.frame.farBallBearingRad, 0.18);
    expect(ev.frame.detections.length, 3);
    expect(ev.frame.detections[0].cls, DetectionClass.tennisBall);
    expect(ev.frame.detections[1].cls, DetectionClass.ballBasket);
    expect(ev.frame.detections[2].cls, DetectionClass.person);
    expect(ev.frame.courtLines.length, 1);
    expect(ev.frame.courtLines.first.cls, 0);
    expect(ev.thermalCritical, isFalse);
  });

  test('BotController.visionHintFor maps FSM states & sub-phases to optimal iOS hints', () {
    FsmTickOutput mk(BotState s, {String? note}) => FsmTickOutput(
          state: s,
          faultReason: FaultReason.none,
          command: CmdPacket(leftPct: 0, rightPct: 0, intakePct: 0),
          manualResumeRequired: false,
          note: note,
        );

    expect(BotController.visionHintFor(mk(BotState.chase), bleConnected: true), 'chase');
    expect(
      BotController.visionHintFor(mk(BotState.scan, note: 'scan_step_turn'), bleConnected: true),
      'scan_turn',
    );
    expect(
      BotController.visionHintFor(mk(BotState.scan, note: 'scan_pause_look'), bleConnected: true),
      'scan_pause',
    );
    expect(
      BotController.visionHintFor(mk(BotState.scan, note: 'explore_far_hint'), bleConnected: true),
      'chase',
    );
    expect(BotController.visionHintFor(mk(BotState.pausedPerson), bleConnected: true), 'person_alert');
    expect(BotController.visionHintFor(mk(BotState.netStealth), bleConnected: true), 'avoid');
    expect(BotController.visionHintFor(mk(BotState.avoidObstacle), bleConnected: true), 'avoid');
    expect(BotController.visionHintFor(mk(BotState.idle), bleConnected: true), 'idle');
    expect(BotController.visionHintFor(mk(BotState.idle), bleConnected: false), 'court_test');
  });

  test('IosVisionBridge.setVisionHint forwards hint over com.tennisbot/vision', () async {
    final calls = <MethodCall>[];
    const visionChannel = MethodChannel('com.tennisbot/vision');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(visionChannel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(visionChannel, null);
    });

    final bridge = IosVisionBridge();
    expect(await bridge.setVisionHint('scan_pause'), isTrue);
    expect(calls.length, 1);
    expect(calls.first.method, 'setVisionHint');
    expect(calls.first.arguments, 'scan_pause');
  });

  test('IosBleTransport calls native connect/sendCmd/disconnect channels', () async {
    final calls = <MethodCall>[];
    const bleChannel = MethodChannel('com.tennisbot/ble');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(bleChannel, (call) async {
      calls.add(call);
      if (call.method == 'connect' || call.method == 'disconnect') return true;
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(bleChannel, null);
    });

    final transport = IosBleTransport();
    addTearDown(transport.dispose);

    await transport.connect();
    expect(transport.isConnected, isTrue);

    final bytes = CmdPacket(leftPct: 50, rightPct: 50, intakePct: 100).encode();
    transport.sendLatestCommand(bytes);
    await transport.disconnect();
    expect(transport.isConnected, isFalse);

    expect(calls.map((c) => c.method).toList(), ['connect', 'sendCmd', 'disconnect']);
  });

  test('BotController integrates 14-byte V10 v5.1 Rev R TELEM into WheelOdometryFusion & wing flex', () async {
    final transport = _EncMockTransport();
    final ctrl = BotController(transport: transport);
    addTearDown(ctrl.dispose);

    expect(ctrl.hasWheelEncoders, isFalse);
    expect(ctrl.hasWingFlex, isFalse);
    // Rev Q/R 200-220 RPM encoders: 248 ticks/rev * 1.27 mm/tick = 0.31496 m per rev
    transport.emit(const TelemPacket(
      vbatMv: 12850,
      switchMask: 0,
      ballCount: 0,
      statusFlags: 0,
      seq: 1,
      leftEncTicksDelta: 248,
      rightEncTicksDelta: 248,
      wingLeftHalfDeg: 18, // 9.0 deg
      wingRightHalfDeg: 0,
    ));
    await Future<void>.delayed(Duration.zero);

    expect(ctrl.hasWheelEncoders, isTrue);
    expect(ctrl.odometryDistanceM, closeTo(0.31496, 1e-4));
    expect(ctrl.hasWingFlex, isTrue);
    expect(ctrl.wingLeftDeg, 9.0);
    expect(ctrl.wingRightDeg, 0.0);
  });
}

class _EncMockTransport extends MockBotTransport {
  final _ctrl = StreamController<TelemPacket>.broadcast();

  @override
  Stream<TelemPacket> get telemetryStream => _ctrl.stream;

  void emit(TelemPacket pkt) => _ctrl.add(pkt);

  @override
  void dispose() {
    _ctrl.close();
    super.dispose();
  }
}
