import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_app/main.dart';
import 'package:tennisbot_app/services/ballboy_session.dart';
import 'package:tennisbot_app/services/bot_controller.dart';
import 'package:tennisbot_app/services/ios_platform_bridge.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

class _TestWatchBridge implements WatchBridgeClient {
  final ctrl = StreamController<WatchBridgeEvent>.broadcast();
  final pushed = <Map<String, dynamic>>[];

  @override
  Stream<WatchBridgeEvent> events() => ctrl.stream;

  @override
  Future<WatchLinkStatus> getStatus() async => const WatchLinkStatus(
        supported: true,
        paired: true,
        watchAppInstalled: true,
        reachable: true,
      );

  @override
  Future<bool> pushState(Map<String, dynamic> state) async {
    pushed.add(Map<String, dynamic>.from(state));
    return true;
  }

  void dispose() => ctrl.close();
}

void main() {
  testWidgets('BallBoy tab manages 3-ball magazine, trim, safety gates, and sends toss/roll/dart',
      (WidgetTester tester) async {
    final sent = <LaunchCmd>[];
    final ctrl = BotController(transport: MockBotTransport());
    final session = BallBoySessionController(onSendLaunchCmd: sent.add);
    addTearDown(ctrl.dispose);
    addTearDown(session.dispose);

    await tester.pumpWidget(TennisBotApp(
      controller: ctrl,
      ballBoySession: session,
      initialTabIndex: 3,
    ));

    expect(find.text('OP-COURT POCKET'), findsOneWidget);
    expect(find.text('0 / 3 BALLS'), findsOneWidget);
    expect(find.text('WATCH 3 Hz'), findsOneWidget);

    // Trigger Intake Dart -> 1150 RPM intakePull, switches to 15 Hz active
    final dartBtn = find.byKey(const Key('ballboy_btn_dart'));
    await tester.ensureVisible(dartBtn);
    await tester.tap(dartBtn);
    await tester.pump();
    expect(sent, hasLength(1));
    expect(sent.last.targetRpm, BallBoyProto.flywheelIntakeRpm);
    expect(sent.last.intakePull, isTrue);
    expect(sent.last.fanOn, isTrue);
    expect(find.text('ACTIVE 15 Hz'), findsOneWidget);

    // Add 2 balls to magazine and send Baseline Toss (11m -> 6500 RPM, +26 deg)
    final incBtn = find.byKey(const Key('ballboy_inc_ball'));
    await tester.ensureVisible(incBtn);
    await tester.tap(incBtn);
    await tester.tap(incBtn);
    await tester.pump();
    expect(find.text('2 / 3 BALLS'), findsOneWidget);

    final tossBtn = find.byKey(const Key('ballboy_btn_toss'));
    await tester.ensureVisible(tossBtn);
    await tester.tap(tossBtn);
    await tester.pump();
    expect(sent, hasLength(2));
    expect(sent.last.targetRpm, BallBoyProto.flywheelBaselineRpm);
    expect(sent.last.tiltUp, isTrue);
    expect(sent.last.rollMode, isFalse);

    // Adjust Wind/Damp Toss Trim to +10% -> scales sent RPM cleanly (clamped to max!)
    session.setTossTrimPct(10.0);
    await tester.pump();
    expect(find.text('+10%'), findsOneWidget);
    await tester.ensureVisible(tossBtn);
    await tester.tap(tossBtn);
    await tester.pump();
    expect(sent.last.targetRpm,
        (BallBoyProto.flywheelBaselineRpm * 1.10).round());
    session.setTossTrimPct(0.0);
    await tester.pump();

    // Select Close Roll (3.5m) -> button switches to ROLL 1 BALL and sends 1800 RPM 0 deg
    final closeChip = find.text('Close Roll (3.5m)');
    await tester.ensureVisible(closeChip);
    await tester.tap(closeChip);
    await tester.pump();
    expect(find.text('ROLL 1 BALL'), findsOneWidget);

    await tester.ensureVisible(tossBtn);
    await tester.tap(tossBtn);
    await tester.pump();
    expect(sent, hasLength(4));
    expect(sent.last.targetRpm, BallBoyProto.flywheelRollRpm);
    expect(sent.last.rollMode, isTrue);
    expect(sent.last.tiltUp, isFalse);

    // Turn off Player Facing safety gate -> toss blocked!
    final facingSwitch = find.byKey(const Key('ballboy_facing_switch'));
    await tester.ensureVisible(facingSwitch);
    await tester.tap(facingSwitch);
    await tester.pump();
    await tester.ensureVisible(tossBtn);
    await tester.tap(tossBtn);
    await tester.pump();
    expect(sent, hasLength(4));
    expect(find.textContaining('Safety block'), findsOneWidget);
  });

  testWidgets('BallBoy tab shows limp-home & jam banners, clears jam, and STOP triggers E-STOP',
      (WidgetTester tester) async {
    final sent = <LaunchCmd>[];
    final ctrl = BotController(transport: MockBotTransport());
    final session = BallBoySessionController(onSendLaunchCmd: sent.add);
    addTearDown(ctrl.dispose);
    addTearDown(session.dispose);

    await tester.pumpWidget(TennisBotApp(
      controller: ctrl,
      ballBoySession: session,
      initialTabIndex: 3,
    ));

    // Inject telemetry with both limp_11v1 and jam flags set
    session.onLaunchTelem(const LaunchTelem(
      actualRpm: 0,
      ballCount: 2,
      statusFlags: BallBoyProto.launchStatusLimp11v1 |
          BallBoyProto.launchStatusJam,
      lastFeedSeqAck: 0,
      seq: 7,
    ));
    await tester.pump();

    expect(find.text('2 / 3 BALLS'), findsOneWidget);
    expect(find.textContaining('LOW BATTERY LIMP MODE'), findsOneWidget);
    expect(find.textContaining('JAM LATCHED'), findsOneWidget);

    // Tap Clear Jam
    await tester.tap(find.text('CLEAR JAM'));
    await tester.pump();
    expect(session.jamLatched, isFalse);
    expect(find.textContaining('JAM LATCHED'), findsNothing);

    // Tap STOP -> disarms launcher (0 RPM) and latches BotController E-STOP
    final stopBtn = find.byKey(const Key('ballboy_btn_stop'));
    await tester.ensureVisible(stopBtn);
    await tester.tap(stopBtn);
    await tester.pump();
    expect(sent.last.targetRpm, 0);
    expect(sent.last.armed, isFalse);
    expect(ctrl.fsm.state, BotState.fault);
  });

  testWidgets('BallBoy tab has zero overflow across compact portrait and landscape viewports',
      (WidgetTester tester) async {
    final ctrl = BotController(transport: MockBotTransport());
    final session = BallBoySessionController();
    addTearDown(ctrl.dispose);
    addTearDown(session.dispose);

    for (final size in const [Size(360, 640), Size(640, 360)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(TennisBotApp(
        controller: ctrl,
        ballBoySession: session,
        initialTabIndex: 3,
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('BallBoy tab locks into Cool Dimmed and Sunlight Beacon docked modes cleanly',
      (WidgetTester tester) async {
    final sent = <LaunchCmd>[];
    final ctrl = BotController(transport: MockBotTransport());
    final session = BallBoySessionController(onSendLaunchCmd: sent.add)
      ..setBallCount(2);
    addTearDown(ctrl.dispose);
    addTearDown(session.dispose);

    await tester.pumpWidget(TennisBotApp(
      controller: ctrl,
      ballBoySession: session,
      initialTabIndex: 3,
    ));

    // Lock into default Cool Dimmed docked view
    final lockBtn = find.byKey(const Key('ballboy_lock_docked'));
    await tester.ensureVisible(lockBtn);
    await tester.tap(lockBtn);
    await tester.pump();
    expect(find.byKey(const Key('ballboy_docked_view')), findsOneWidget);
    expect(find.textContaining('COOL DIMMED'), findsOneWidget);

    // Unlock and switch to optional Sunlight Beacon
    await tester.tap(find.byKey(const Key('ballboy_unlock_docked')));
    await tester.pump();
    final beaconChip = find.byKey(const Key('ballboy_screen_beacon'));
    await tester.ensureVisible(beaconChip);
    await tester.tap(beaconChip);
    await tester.pump();
    await tester.ensureVisible(lockBtn);
    await tester.tap(lockBtn);
    await tester.pump();
    expect(find.text('SUNLIGHT BEACON'), findsOneWidget);
    expect(find.text('READY'), findsOneWidget);
  });

  testWidgets(
      'End-to-end TennisBotApp Tab 4 & Watch transmit real 4-byte XOR LAUNCH_CMD and consume 6-byte LAUNCH_TELEM without fake mocks',
      (WidgetTester tester) async {
    final transport = MockBotTransport();
    final ctrl = BotController(transport: transport);
    final watch = _TestWatchBridge();
    addTearDown(ctrl.dispose);
    addTearDown(watch.dispose);

    // Intentionally omit ballBoySession so TennisBotApp wires its real production
    // BallBoySessionController -> BotController.sendLaunchCmd + launchTelemStream!
    await tester.pumpWidget(TennisBotApp(
      controller: ctrl,
      watchBridge: watch,
      initialTabIndex: 3,
    ));
    await tester.pump();

    // Connect BLE via real AppBar button
    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect(ctrl.isConnected, isTrue);

    // 1. Tap DART & SCOOP -> real 4-byte XOR-checksummed intakePull packet hits BLE transport
    final dartBtn = find.byKey(const Key('ballboy_btn_dart'));
    await tester.ensureVisible(dartBtn);
    await tester.tap(dartBtn);
    await tester.pump();

    expect(transport.sentLaunchCmdBytes, isNotEmpty);
    final dartWire = transport.sentLaunchCmdBytes.last;
    expect(dartWire.length, 4);
    expect(dartWire[0], 23); // 1150 / 50 = 23
    expect(dartWire[1], 0); // feed_seq = 0
    expect(
      dartWire[2],
      BallBoyProto.launchFlagIntakePull | BallBoyProto.launchFlagFanOn,
    );
    expect(
      dartWire[3],
      (dartWire[0] ^ dartWire[1] ^ dartWire[2] ^ BallBoyProto.launchCmdChecksumXor) & 0xFF,
    );
    final decodedDart = LaunchCmd.decode(dartWire);
    expect(decodedDart, isNotNull);
    expect(decodedDart!.targetRpm, BallBoyProto.flywheelIntakeRpm);
    expect(decodedDart.intakePull, isTrue);
    expect(decodedDart.fanOn, isTrue);

    // 2. Inject raw 6-byte LAUNCH_TELEM (2 balls caught) -> updates Tab 4 AND Watch
    final telemCaught2 = Uint8List.fromList([
      1150 & 0xFF,
      (1150 >> 8) & 0xFF,
      2, // ball_count
      0, // last_feed_seq_ack
      0, // status_flags
      1, // seq
    ]);
    transport.injectLaunchTelemBytes(telemCaught2);
    await tester.pump();
    expect(find.text('2 / 3 BALLS'), findsOneWidget);
    expect(watch.pushed.last['ballCount'], 2);
    expect(watch.pushed.last['haptic'], 'catch');

    // 3. Tap BALL -> real 4-byte XOR-checksummed armed 6500 RPM toss packet hits transport
    final ballBtn = find.byKey(const Key('ballboy_remote_ball'));
    await tester.ensureVisible(ballBtn);
    await tester.tap(ballBtn);
    await tester.pump();

    final tossWire = transport.sentLaunchCmdBytes.last;
    expect(tossWire.length, 4);
    expect(tossWire[0], 130); // 6500 / 50 = 130
    expect(tossWire[1], 1); // feed_seq = 1
    expect(
      tossWire[2],
      BallBoyProto.launchFlagArm |
          BallBoyProto.launchFlagTiltUp |
          BallBoyProto.launchFlagFanOn,
    );
    expect(
      tossWire[3],
      (tossWire[0] ^ tossWire[1] ^ tossWire[2] ^ BallBoyProto.launchCmdChecksumXor) & 0xFF,
    );
    final decodedToss = LaunchCmd.decode(tossWire);
    expect(decodedToss, isNotNull);
    expect(decodedToss!.armed, isTrue);
    expect(decodedToss.tiltUp, isTrue);
    expect(decodedToss.targetRpm, BallBoyProto.flywheelBaselineRpm);

    // 4. Advance 250 ms -> 15 Hz keepalive keeps resending armed packet across watchdog window
    final countBeforeKeepalive = transport.sentLaunchCmdBytes.length;
    await tester.pump(const Duration(milliseconds: 250));
    expect(transport.sentLaunchCmdBytes.length, greaterThan(countBeforeKeepalive));
    expect(transport.sentLaunchCmdBytes.last, equals(tossWire));

    // 5. Inject raw 6-byte LAUNCH_TELEM with exit_ok + last_feed_seq_ack=1 + ball_count=1
    //    -> Tab 4 + Watch update to 1/3 AND keepalive stops resending cleanly!
    final telemExitOk = Uint8List.fromList([
      6500 & 0xFF,
      (6500 >> 8) & 0xFF,
      1, // ball_count
      1, // last_feed_seq_ack
      BallBoyProto.launchStatusExitOk, // status_flags
      2, // seq
    ]);
    transport.injectLaunchTelemBytes(telemExitOk);
    await tester.pump();
    expect(find.text('1 / 3 BALLS'), findsOneWidget);
    expect(watch.pushed.last['ballCount'], 1);

    final countAfterExitOk = transport.sentLaunchCmdBytes.length;
    await tester.pump(const Duration(milliseconds: 250));
    expect(transport.sentLaunchCmdBytes.length, countAfterExitOk);

    // 6. Paired Apple Watch BALL tap -> real 4-byte XOR armed LAUNCH_CMD (feed_seq=2) hits BLE!
    watch.ctrl.add(
      WatchBridgeEvent.tryParse({'type': 'cmd', 'cmd': 'ball', 'tsMs': 900})!,
    );
    await tester.pump();
    final watchTossWire = transport.sentLaunchCmdBytes.last;
    expect(watchTossWire[0], 130);
    expect(watchTossWire[1], 2);
    expect(
      watchTossWire[3],
      (watchTossWire[0] ^
              watchTossWire[1] ^
              watchTossWire[2] ^
              BallBoyProto.launchCmdChecksumXor) &
          0xFF,
    );

    // 7. Tap STOP -> real 4-byte 0 RPM disarm packet hits transport, ESTOP latches, keepalive halts
    final stopBtn = find.byKey(const Key('ballboy_btn_stop'));
    await tester.ensureVisible(stopBtn);
    await tester.tap(stopBtn);
    await tester.pump();

    final stopWire = transport.sentLaunchCmdBytes.last;
    expect(stopWire.length, 4);
    expect(stopWire[0], 0);
    expect(stopWire[1], 2);
    expect(stopWire[2], 0);
    expect(stopWire[3], (0 ^ 2 ^ 0 ^ BallBoyProto.launchCmdChecksumXor) & 0xFF);
    expect(LaunchCmd.decode(stopWire)!.armed, isFalse);
    expect(ctrl.fsm.state, BotState.fault);

    final countAfterStop = transport.sentLaunchCmdBytes.length;
    await tester.pump(const Duration(milliseconds: 250));
    expect(transport.sentLaunchCmdBytes.length, countAfterStop);
  });

  testWidgets(
      'Pilot #1C 2-ball profile syncs Watch capacity, ±25% open-loop trim, 2-ball intake cutoff, and BLE Reset 0',
      (WidgetTester tester) async {
    final transport = MockBotTransport();
    final ctrl = BotController(transport: transport);
    final watch = _TestWatchBridge();
    addTearDown(ctrl.dispose);
    addTearDown(watch.dispose);

    await tester.pumpWidget(TennisBotApp(
      controller: ctrl,
      watchBridge: watch,
      initialTabIndex: 3,
    ));
    await tester.pump();

    // Connect BLE
    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect(ctrl.isConnected, isTrue);

    // 1. Switch to Pilot #1C (2-Ball) build profile -> updates Magazine, Watch, BotController & trim range!
    final pilotChip = find.byKey(const Key('ballboy_profile_pilot1c'));
    await tester.ensureVisible(pilotChip);
    await tester.tap(pilotChip);
    await tester.pump();

    expect(find.text('0 / 2 BALLS'), findsOneWidget);
    expect(find.text('Open-Loop Speed Trim'), findsOneWidget);
    expect(ctrl.ballBoyMagazineCapacity, 2);
    expect(watch.pushed.last['magazineCapacity'], 2);

    // Verify Slider allows ±25% open-loop tuning (e.g. -20% for court tuning)
    final Slider trimSlider =
        tester.widget(find.byKey(const Key('ballboy_toss_trim_slider')));
    expect(trimSlider.min, -25.0);
    expect(trimSlider.max, 25.0);

    // 2. Start Intake Dart, then inject 2 balls caught -> BotController intake keepalive stops at 2 (not 3)!
    final dartBtn = find.byKey(const Key('ballboy_btn_dart'));
    await tester.ensureVisible(dartBtn);
    await tester.tap(dartBtn);
    await tester.pump();
    expect(transport.sentLaunchCmdBytes, isNotEmpty);

    transport.injectLaunchTelemBytes(Uint8List.fromList([
      2090 & 0xFF,
      (2090 >> 8) & 0xFF,
      2, // ball_count = 2 (full for Pilot #1C!)
      0,
      0,
      1,
    ]));
    await tester.pump();
    expect(find.text('2 / 2 BALLS'), findsOneWidget);
    expect(find.text('2090 RPM (OL)'), findsOneWidget);

    final launchCountAtFull2 = transport.sentLaunchCmdBytes.length;
    await tester.pump(const Duration(milliseconds: 250));
    expect(transport.sentLaunchCmdBytes.length, launchCountAtFull2);

    // 3. Tap RESET 0 -> resets local UI & Watch to 0/2 AND transmits real BLE reset_epoch bit!
    final resetBtn = find.byKey(const Key('ballboy_reset_balls'));
    await tester.ensureVisible(resetBtn);
    await tester.tap(resetBtn);
    await tester.pump();

    expect(find.text('0 / 2 BALLS'), findsOneWidget);
    expect(watch.pushed.last['ballCount'], 0);
    expect(watch.pushed.last['magazineCapacity'], 2);
    final lastDriveWire = transport.lastSentBytes;
    expect(lastDriveWire, isNotNull);
    expect(lastDriveWire!.length, 4);
    expect(lastDriveWire[3] & BleSpec.cmdFlagResetEpoch, isNonZero);
  });
}
