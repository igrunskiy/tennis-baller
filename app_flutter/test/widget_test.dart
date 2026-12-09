import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_app/main.dart';
import 'package:tennisbot_app/services/bot_controller.dart';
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
}
