import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_app/main.dart';
import 'package:tennisbot_app/services/ballboy_session.dart';
import 'package:tennisbot_app/services/bot_controller.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

void main() {
  testWidgets('BallBoy tab toggles Match/Practice, manages 3-ball magazine, and sends toss/roll/dart',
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

    // Switch to Practice-Auto
    await tester.tap(find.byKey(const Key('ballboy_mode_practice')));
    await tester.pump();
    expect(session.playMode, BallBoyPlayMode.practiceAuto);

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
}
