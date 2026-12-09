import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_app/services/ios_platform_bridge.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('NativeVisionEvent parses IMU attitude, thermal flag, and detections', () {
    final ev = NativeVisionEvent.tryParse({
      'seq': 42,
      'tsMs': 1700000000000,
      'pitchDownDeg': 20.5,
      'rollDeg': -1.2,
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
    });

    expect(ev, isNotNull);
    expect(ev!.frame.seq, 42);
    expect(ev.frame.imu.pitchDownDeg, 20.5);
    expect(ev.frame.imu.rollDeg, -1.2);
    expect(ev.frame.farBallBearingRad, 0.18);
    expect(ev.frame.detections.length, 2);
    expect(ev.frame.detections.first.cls, DetectionClass.tennisBall);
    expect(ev.frame.detections.last.cls, DetectionClass.person);
    expect(ev.thermalCritical, isFalse);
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
}
