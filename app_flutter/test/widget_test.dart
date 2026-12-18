import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_app/main.dart';
import 'package:tennisbot_app/services/bot_controller.dart';
import 'package:tennisbot_app/services/settings_store.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

class _MismatchTransport extends MockBotTransport {
  @override
  int? get negotiatedProtocolVersion => isConnected ? 99 : null;
}

void main() {
  testWidgets('Auto HUD connects, speaks ESTOP, clears, and switches to Manual',
      (WidgetTester tester) async {
    final spoken = <String>[];
    final ctrl = BotController(
      transport: MockBotTransport(),
      onSpeak: spoken.add,
    );
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(TennisBotApp(controller: ctrl, initialTabIndex: 1));
    expect(find.text('TennisBot'), findsOneWidget);
    expect(find.text('IDLE'), findsOneWidget);

    // Connect mock BLE
    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect(ctrl.isConnected, isTrue);

    // Trigger latched ESTOP -> speaks "Emergency stop"
    await tester.tap(find.text('ESTOP'));
    await tester.pump();
    expect(ctrl.fsm.state, BotState.fault);
    expect(find.text('CLEAR ESTOP'), findsOneWidget);
    expect(spoken, contains('Emergency stop'));

    // Clear ESTOP -> pausedUser
    await tester.tap(find.text('CLEAR ESTOP'));
    await tester.pump();
    expect(ctrl.fsm.state, BotState.pausedUser);

    // Switch to Manual / Bench tab and verify polarity controls
    await tester.tap(find.text('Manual / Bench'));
    await tester.pumpAndSettle();
    expect(find.text('DIY Motor Polarity (R17)'), findsOneWidget);

    // Flight log recorded ticks as valid JSONL
    final entries = FlightRecorder.parseJsonl(ctrl.exportFlightLogJsonl());
    expect(entries, isNotEmpty);
  });

  testWidgets('Protocol mismatch shows warning and blocks START AUTO',
      (WidgetTester tester) async {
    final ctrl = BotController(transport: _MismatchTransport());
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(TennisBotApp(controller: ctrl, initialTabIndex: 1));
    await tester.tap(find.text('Connect'));
    await tester.pump();

    expect(ctrl.protocolMismatch, isTrue);
    expect(find.textContaining('FIRMWARE MISMATCH: bot v99'), findsOneWidget);

    ctrl.startAuto();
    expect(ctrl.fsm.state, BotState.idle);
  });

  testWidgets('Auto HUD Net-Hug toggle, speed buttons, START/PAUSE, and SET HOME work & persist',
      (WidgetTester tester) async {
    final tmpDir = Directory.systemTemp.createTempSync('tennisbot_hud_');
    addTearDown(() => tmpDir.deleteSync(recursive: true));
    final store = SettingsStore(File('${tmpDir.path}/settings.json'));
    final ctrl = BotController(
      transport: MockBotTransport(),
      settingsStore: store,
    );
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(TennisBotApp(controller: ctrl, initialTabIndex: 1));
    await tester.tap(find.text('Connect'));
    await tester.pump();

    // 1-tap Net Pickup toggle: Smooth Hug -> Straight -> persisted to disk
    expect(find.text('NET: SMOOTH HUG'), findsOneWidget);
    await tester.tap(find.text('NET: SMOOTH HUG'));
    await tester.pump();
    expect(find.text('NET: STRAIGHT'), findsOneWidget);
    expect(store.loadSync().useParallelNetHug, isFalse);

    // Set Home Baseline
    await tester.tap(find.text('SET HOME BASELINE'));
    await tester.pump();
    expect(find.text('HOME SET (UPDATE)'), findsOneWidget);

    // Speed buttons 50% -> 100%
    await tester.tap(find.text('50%'));
    await tester.pump();
    expect(ctrl.driveMaxSpeedPct, 50);
    await tester.tap(find.text('100%'));
    await tester.pump();
    expect(ctrl.driveMaxSpeedPct, 100);

    // START AUTO -> PAUSE
    await tester.tap(find.text('START AUTO'));
    await tester.pump();
    expect(find.text('PAUSE'), findsOneWidget);
    await tester.tap(find.text('PAUSE'));
    await tester.pump();
    expect(find.text('START AUTO'), findsOneWidget);
    expect(ctrl.fsm.state, BotState.pausedUser);
  });

  testWidgets('Manual / Bench tab drive, polarity flip, intake STOP, and EMERGENCY STOP',
      (WidgetTester tester) async {
    final transport = MockBotTransport();
    final ctrl = BotController(transport: transport);
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(TennisBotApp(controller: ctrl, initialTabIndex: 2));
    await tester.tap(find.text('Connect'));
    await tester.pump();

    // FWD ramps smoothly (+L == +R > 0)
    await tester.tap(find.text('FWD (80%)'));
    await tester.pump();
    final fwdCmd = CmdPacket.decode(transport.lastSentBytes!);
    expect(fwdCmd.leftPct, greaterThan(0));
    expect(fwdCmd.rightPct, fwdCmd.leftPct);

    // Flip Left polarity -> FWD now sends opposite signs (-L == +R)
    ctrl.setPolarity(invertLeft: true);
    await tester.tap(find.text('FWD (80%)'));
    await tester.pump();
    final invCmd = CmdPacket.decode(transport.lastSentBytes!);
    expect(invCmd.leftPct, lessThan(0));
    expect(invCmd.rightPct, greaterThan(0));
    expect(invCmd.leftPct, -invCmd.rightPct);

    // Spin intake roller -> red STOP must zero BOTH drive AND intake!
    ctrl.setManualIntake(100);
    await tester.pump();
    expect(CmdPacket.decode(transport.lastSentBytes!).intakePct, greaterThan(0));

    await tester.tap(find.text('STOP'));
    await tester.pump();
    final afterStop = CmdPacket.decode(transport.lastSentBytes!);
    expect(afterStop.leftPct, 0);
    expect(afterStop.rightPct, 0);
    expect(afterStop.intakePct, 0);

    // Emergency Stop button directly on Manual tab latches ESTOP
    await tester.tap(find.text('EMERGENCY STOP'));
    await tester.pump();
    expect(ctrl.fsm.faultReason, FaultReason.estopLatched);
    expect(find.text('CLEAR ESTOP'), findsOneWidget);
  });

  testWidgets('Zero RenderFlex overflow across portrait & landscape phone sizes on all 3 tabs',
      (WidgetTester tester) async {
    final sizes = <Size>[
      const Size(320, 568), // iPhone SE 1st gen portrait
      const Size(390, 844), // iPhone 14 portrait
      const Size(844, 390), // iPhone 14 landscape (mounted court orientation!)
      const Size(667, 375), // iPhone SE landscape
    ];

    final overflowMsgs = <String>[];
    String activeCtx = '';
    final prevHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      final msg = details.exceptionAsString();
      if (msg.contains('overflowed')) {
        overflowMsgs.add('[$activeCtx] ${details.toStringShort()} :: $details');
      } else {
        prevHandler?.call(details);
      }
    };

    try {
      for (final sz in sizes) {
        tester.view.physicalSize = sz;
        tester.view.devicePixelRatio = 1.0;

        for (int tab = 0; tab < 3; tab++) {
          activeCtx = '${sz.width.toInt()}x${sz.height.toInt()} tab=$tab';
          final ctrl = BotController(transport: MockBotTransport());
          await tester.pumpWidget(TennisBotApp(controller: ctrl, initialTabIndex: tab));
          await tester.pump();
          ctrl.dispose();
        }
      }
    } finally {
      FlutterError.onError = prevHandler;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
    expect(overflowMsgs, isEmpty,
        reason: 'Unexpected layout overflows: ${overflowMsgs.join("\n")}');
  });

  testWidgets('Auto HUD shows interactive Operator Start-Position Picker when self-localization fails',
      (WidgetTester tester) async {
    final libPath = '${Directory.current.path}/../core/build/libtennisbot.so';
    if (!File(libPath).existsSync()) return;
    final brain = NativeTennisBotBrain.tryOpen(libraryPath: libPath);
    if (brain == null) return;

    final transport = MockBotTransport();
    final ctrl = BotController(transport: transport, nativeBrain: brain);
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(TennisBotApp(controller: ctrl, initialTabIndex: 1));
    await tester.tap(find.text('Connect'));
    await tester.pump();

    final now = DateTime.now().millisecondsSinceEpoch;
    ctrl.injectTestVisionFrame(VisionFrame(
      seq: 1,
      timestampMs: now,
      imu: const ImuAttitude(pitchDownDeg: 27.0),
      detections: const [],
    ));
    ctrl.startAuto();
    await tester.pump();
    expect(find.textContaining('LOOKING AROUND'), findsOneWidget);

    // Exhaust 360-deg scan with zero court lines via wheel rotation ticks
    for (int k = 0; k < 155 && !ctrl.needsOperatorPose; k++) {
      ctrl.odometry.integrateTelem(TelemPacket(
        vbatMv: 12800,
        switchMask: 0,
        ballCount: 0,
        statusFlags: 0,
        seq: k + 2,
        leftEncTicksDelta: -10,
        rightEncTicksDelta: 10,
      ));
      ctrl.brainAdapter.accumulateOdometry(const OdometryDelta(
        linearDispM: 0.0,
        dThetaRad: 0.065,
        speedMps: 0.0,
        valid: true,
      ));
      ctrl.tickNow(
        visionOverride: VisionFrame(
          seq: k + 2,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
          imu: const ImuAttitude(pitchDownDeg: 27.0),
          detections: const [],
        ),
      );
    }
    await tester.pump();

    expect(ctrl.needsOperatorPose, isTrue);
    expect(find.text('COULD NOT IDENTIFY COURT POSITION — PAUSED'), findsOneWidget);
    expect(find.text('CONFIRM START'), findsOneWidget);

    // Pick facing direction and confirm start -> clears halt card!
    await tester.ensureVisible(find.text('Face Net'));
    await tester.tap(find.text('Face Net'));
    await tester.pump();
    await tester.ensureVisible(find.text('CONFIRM START'));
    await tester.tap(find.text('CONFIRM START'));
    await tester.pump();

    expect(ctrl.needsOperatorPose, isFalse);
    expect(find.text('COULD NOT IDENTIFY COURT POSITION — PAUSED'), findsNothing);
  });
}
