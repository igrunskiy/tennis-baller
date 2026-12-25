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
    // Rev Z11 quiet BLDC hub wheels: 90 ticks/rev * 4.01 mm/tick = 0.3609 m per rev
    transport.emit(const TelemPacket(
      vbatMv: 12850,
      switchMask: 0,
      ballCount: 0,
      statusFlags: 0,
      seq: 1,
      leftEncTicksDelta: 90,
      rightEncTicksDelta: 90,
      wingLeftHalfDeg: 18, // 9.0 deg
      wingRightHalfDeg: 0,
    ));
    await Future<void>.delayed(Duration.zero);

    expect(ctrl.hasWheelEncoders, isTrue);
    expect(ctrl.odometryDistanceM, closeTo(0.3609, 1e-4));
    expect(ctrl.hasWingFlex, isTrue);
    expect(ctrl.wingLeftDeg, 9.0);
    expect(ctrl.wingRightDeg, 0.0);
  });

  test('NativeVisionEvent.tryParse survives null, wrong types, NaN/Inf, missing keys & inverted boxes', () {
    expect(NativeVisionEvent.tryParse(null), isNull);
    expect(NativeVisionEvent.tryParse('not-a-map'), isNull);
    expect(NativeVisionEvent.tryParse({'seq': 'bad', 'tsMs': 100}), isNull);
    expect(NativeVisionEvent.tryParse({'seq': double.nan, 'tsMs': 100}), isNull);

    final ev = NativeVisionEvent.tryParse({
      'seq': 7,
      'tsMs': 1700000001000,
      'pitchDownDeg': double.nan,
      'rollDeg': 'bad',
      'yawRad': 1.25,
      'stepDeltaM': 0.65,
      'lens': '1x',
      'hfovDeg': 68.0,
      'vfovDeg': 54.0,
      'thermalState': 3, // derives thermalCritical = true
      'batteryPct': 72,
      'detections': [
        'not-a-map',
        {'cls': 123, 'l': 0.1, 't': 0.1, 'r': 0.2, 'b': 0.2, 'conf': 0.9},
        {'cls': 'tennisBall', 'l': 0.1, 't': 0.1, 'r': 0.2}, // missing b, conf
        {'cls': 'tennisBall', 'l': 0.8, 't': 0.1, 'r': 0.2, 'b': 0.4, 'conf': 0.9}, // inverted l > r
        {'cls': 'tennisBall', 'l': double.nan, 't': 0.1, 'r': 0.2, 'b': 0.4, 'conf': 0.9},
        {'cls': 'tennisNet', 'l': 0.0, 't': 0.3, 'r': 1.0, 'b': 0.45, 'conf': 0.85},
      ],
      'courtLines': [
        'bad-line',
        {'x0': double.infinity, 'y0': 0.5, 'x1': 0.8, 'y1': 0.6},
        {'x0': 0.1, 'y0': 0.6, 'x1': 0.9, 'y1': 0.6, 'cls': 0},
      ],
    });

    expect(ev, isNotNull);
    expect(ev!.frame.imu.pitchDownDeg, 27.0); // fallback on NaN
    expect(ev.frame.imu.rollDeg, 0.0); // fallback on wrong type
    expect(ev.frame.yawRad, 1.25);
    expect(ev.frame.stepDeltaM, 0.65);
    expect(ev.lens, '1x');
    expect(ev.hfovDeg, 68.0);
    expect(ev.thermalCritical, isTrue);
    expect(ev.batteryPct, 72);
    expect(ev.frame.detections.length, 1);
    expect(ev.frame.detections.first.cls, DetectionClass.tennisNet);
    expect(ev.frame.courtLines.length, 1);
  });

  test('IosBleTransport ignores sendLatestCommand when disconnected & survives bad EventChannel payloads', () async {
    final calls = <MethodCall>[];
    const bleChannel = MethodChannel('com.tennisbot/ble');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(bleChannel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(bleChannel, null);
    });

    final transport = IosBleTransport();
    addTearDown(transport.dispose);

    // Must not call sendCmd when disconnected
    transport.sendLatestCommand(CmdPacket(leftPct: 50, rightPct: 50, intakePct: 0).encode());
    expect(calls, isEmpty);

    // Inject malformed & valid EventChannel events directly via binary messenger
    const codec = StandardMethodCodec();
    final received = <TelemPacket>[];
    final sub = transport.telemetryStream.listen(received.add);
    addTearDown(sub.cancel);

    Future<void> pushEvent(dynamic ev) async {
      final data = codec.encodeSuccessEnvelope(ev);
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage('com.tennisbot/ble/events', data, (_) {});
    }

    await pushEvent('malformed-string');
    await pushEvent({'type': 123, 'connected': 'yes'});
    await pushEvent({'type': 'state', 'connected': true, 'protocolVersion': 2});
    expect(transport.isConnected, isTrue);
    expect(transport.negotiatedProtocolVersion, 2);

    // Short (<6 byte) telemetry ignored; valid 14-byte Rev R decoded cleanly
    await pushEvent({'type': 'telem', 'bytes': Uint8List.fromList([1, 2, 3])});
    final pkt14 = const TelemPacket(
      vbatMv: 12900,
      switchMask: 0,
      ballCount: 5,
      statusFlags: 0,
      seq: 3,
      wingLeftHalfDeg: 14,
      wingRightHalfDeg: 6,
    );
    await pushEvent({'type': 'telem', 'bytes': pkt14.encode()});
    await Future<void>.delayed(Duration.zero);

    expect(received.length, 1);
    expect(received.first.ballCount, 5);
    expect(received.first.wingLeftDeg, 7.0);
    expect(received.first.wingRightDeg, 3.0);

    // BallBoy LAUNCH_CMD write & LAUNCH_TELEM EventChannel stream
    final launchBytes = LaunchCmd(
      targetRpm: BallBoyProto.flywheelBaselineRpm,
      feedSeq: 4,
      modeFlags: BallBoyProto.launchFlagArm |
          BallBoyProto.launchFlagTiltUp |
          BallBoyProto.launchFlagFanOn,
    ).encode();
    transport.sendLaunchCmd(launchBytes);
    expect(calls.last.method, 'sendLaunchCmd');
    expect(calls.last.arguments, equals(launchBytes));

    final launchReceived = <LaunchTelem>[];
    final launchSub = transport.launchTelemStream.listen(launchReceived.add);
    addTearDown(launchSub.cancel);

    // Short (<6 byte) launch_telem ignored; valid 6-byte packet decoded cleanly
    await pushEvent({'type': 'launch_telem', 'bytes': Uint8List.fromList([1, 2, 3])});
    await pushEvent({
      'type': 'launch_telem',
      'bytes': Uint8List.fromList([
        6500 & 0xFF,
        (6500 >> 8) & 0xFF,
        2, // ball_count
        4, // last_feed_seq_ack
        BallBoyProto.launchStatusArmed | BallBoyProto.launchStatusExitOk,
        9, // seq
      ]),
    });
    await Future<void>.delayed(Duration.zero);

    expect(launchReceived.length, 1);
    expect(launchReceived.first.actualRpm, 6500);
    expect(launchReceived.first.ballCount, 2);
    expect(launchReceived.first.lastFeedSeqAck, 4);
    expect(launchReceived.first.armed, isTrue);
    expect(launchReceived.first.exitOk, isTrue);
    expect(launchReceived.first.seq, 9);

    // Disconnected transport must drop sendLaunchCmd
    await pushEvent({'type': 'state', 'connected': false});
    final callsBeforeDrop = calls.length;
    transport.sendLaunchCmd(launchBytes);
    expect(calls.length, callsBeforeDrop);
  });

  test('NativeVisionEvent parses cls=1 fence segments & IosVisionBridge handles AR clip recording', () async {
    final ev = NativeVisionEvent.tryParse({
      'seq': 99,
      'tsMs': 1700000099000,
      'pitchDownDeg': 27.0,
      'rollDeg': 0.0,
      'detections': const [],
      'courtLines': [
        {'x0': 0.15, 'y0': 0.55, 'x1': 0.85, 'y1': 0.55, 'cls': 0},
        {'x0': 0.10, 'y0': 0.34, 'x1': 0.90, 'y1': 0.35, 'cls': 1},
      ],
    });
    expect(ev, isNotNull);
    expect(ev!.frame.courtLines.where((l) => l.cls == 0).length, 1);
    expect(ev.frame.courtLines.where((l) => l.cls == 1).length, 1);

    final calls = <String>[];
    const visionChannel = MethodChannel('com.tennisbot/vision');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(visionChannel, (call) async {
      calls.add(call.method);
      if (call.method == 'startArRecording') return true;
      if (call.method == 'stopArRecording') {
        return {'file': '123_tennisbot_ar.mp4', 'savedToPhotos': true};
      }
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(visionChannel, null);
    });

    final bridge = IosVisionBridge();
    final ctrl = BotController(transport: MockBotTransport(), visionBridge: bridge);
    addTearDown(ctrl.dispose);

    final startMsg = await ctrl.toggleArRecording();
    expect(startMsg, isNull);
    expect(ctrl.arRecording, isTrue);

    final stopMsg = await ctrl.toggleArRecording();
    expect(ctrl.arRecording, isFalse);
    expect(stopMsg, contains('Photos'));
    expect(calls, ['startArRecording', 'stopArRecording']);
  });

  test('BotController auto-captures low-conf hard examples over IosVisionBridge and honors toggle', () async {
    const visionChannel = MethodChannel('com.tennisbot/vision');
    final savedArgs = <Map<dynamic, dynamic>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(visionChannel, (call) async {
      if (call.method == 'saveHardExample') {
        savedArgs.add(call.arguments as Map<dynamic, dynamic>);
        return true;
      }
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(visionChannel, null);
    });

    final bridge = IosVisionBridge();
    final ctrl = BotController(transport: MockBotTransport(), visionBridge: bridge);
    addTearDown(ctrl.dispose);

    expect(ctrl.autoCaptureHardExamples, isTrue);
    expect(ctrl.hardExampleCount, 0);

    final now = DateTime.now().millisecondsSinceEpoch;
    ctrl.tickNow(
      visionOverride: VisionFrame(
        seq: 1,
        timestampMs: now,
        imu: const ImuAttitude(pitchDownDeg: 27.0, rollDeg: 0.0),
        detections: const [
          Detection(
            cls: DetectionClass.tennisBall,
            left: 0.45,
            top: 0.65,
            right: 0.51,
            bottom: 0.72,
            confidence: 0.31,
          ),
        ],
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(ctrl.hardExampleCount, 1);
    expect(ctrl.lastHardExampleReason, 'low_conf_ball');
    expect(savedArgs.length, 1);
    expect(savedArgs.first['reason'], 'low_conf_ball');
    expect((savedArgs.first['metaJson'] as String), contains('"low_conf_ball"'));

    ctrl.toggleAutoCaptureHardExamples();
    expect(ctrl.autoCaptureHardExamples, isFalse);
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
