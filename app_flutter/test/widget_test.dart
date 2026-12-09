import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_app/main.dart';
import 'package:tennisbot_app/services/bot_controller.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

void main() {
  testWidgets('Auto HUD connects, latches/clears ESTOP, and switches to Manual',
      (WidgetTester tester) async {
    final ctrl = BotController(transport: MockBotTransport());
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(TennisBotApp(controller: ctrl));
    expect(find.text('TennisBot'), findsOneWidget);
    expect(find.text('IDLE'), findsOneWidget);

    // Connect mock BLE
    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect(ctrl.isConnected, isTrue);

    // Trigger latched ESTOP
    await tester.tap(find.text('ESTOP'));
    await tester.pump();
    expect(ctrl.fsm.state, BotState.fault);
    expect(find.text('CLEAR ESTOP'), findsOneWidget);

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
}
