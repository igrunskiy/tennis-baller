import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_app/main.dart';
import 'package:tennisbot_app/screens/court_vision_test_tab.dart';
import 'package:tennisbot_app/services/bot_controller.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

void main() {
  test('computeSteeringAdvice outputs LEFT, STRAIGHT, RIGHT, and PERSON STOP', () {
    const pose = CameraPose();
    const imu = ImuAttitude(pitchDownDeg: 21.0);

    // Ball on left -> TURN LEFT
    final leftAdv = computeSteeringAdvice(
      pose: pose,
      frame: const VisionFrame(
        seq: 1,
        timestampMs: 1000,
        imu: imu,
        detections: [
          Detection(
            cls: DetectionClass.tennisBall,
            left: 0.18,
            top: 0.52,
            right: 0.24,
            bottom: 0.58,
            confidence: 0.9,
          ),
        ],
      ),
    );
    expect(leftAdv.headline, contains('TURN LEFT'));
    expect(leftAdv.leftPct, lessThan(leftAdv.rightPct));

    // Ball centered -> MOVE STRAIGHT
    final centerAdv = computeSteeringAdvice(
      pose: pose,
      frame: const VisionFrame(
        seq: 2,
        timestampMs: 1067,
        imu: imu,
        detections: [
          Detection(
            cls: DetectionClass.tennisBall,
            left: 0.47,
            top: 0.52,
            right: 0.53,
            bottom: 0.58,
            confidence: 0.9,
          ),
        ],
      ),
    );
    expect(centerAdv.headline, contains('MOVE STRAIGHT'));

    // Ball on right -> TURN RIGHT
    final rightAdv = computeSteeringAdvice(
      pose: pose,
      frame: const VisionFrame(
        seq: 3,
        timestampMs: 1134,
        imu: imu,
        detections: [
          Detection(
            cls: DetectionClass.tennisBall,
            left: 0.76,
            top: 0.52,
            right: 0.82,
            bottom: 0.58,
            confidence: 0.9,
          ),
        ],
      ),
    );
    expect(rightAdv.headline, contains('TURN RIGHT'));
    expect(rightAdv.leftPct, greaterThan(rightAdv.rightPct));

    // Close person -> PERSON STOP overrides ball
    final stopAdv = computeSteeringAdvice(
      pose: pose,
      frame: const VisionFrame(
        seq: 4,
        timestampMs: 1200,
        imu: imu,
        detections: [
          Detection(
            cls: DetectionClass.person,
            left: 0.40,
            top: 0.25,
            right: 0.60,
            bottom: 0.60,
            confidence: 0.9,
          ),
        ],
      ),
    );
    expect(stopAdv.headline, contains('PERSON STOP'));
    // Ball above horizon -> ignored (returns SCAN)
    final skyAdv = computeSteeringAdvice(
      pose: pose,
      frame: const VisionFrame(
        seq: 5,
        timestampMs: 1267,
        imu: imu,
        detections: [
          Detection(
            cls: DetectionClass.tennisBall,
            left: 0.47,
            top: 0.05,
            right: 0.53,
            bottom: 0.12,
            confidence: 0.95,
          ),
        ],
      ),
    );
    expect(skyAdv.headline, contains('SCAN'));
    expect(skyAdv.targetBall, isNull);
  });

  testWidgets(
      'Vision Test tab opens by default, switches 0.5x/1x & Light presets, and speaks vector cues',
      (WidgetTester tester) async {
    final spoken = <String>[];
    final ctrl = BotController(
      transport: MockBotTransport(),
      onSpeak: spoken.add,
    );
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(TennisBotApp(controller: ctrl));
    expect(ctrl.activeCameraPose.mountHeightM, 0.454);
    expect(ctrl.activeCameraPose.nominalPitchDownDeg, 27.0);
    expect(ctrl.activeCameraPose.funnelHalfWidthM, 0.203);
    expect(find.text('TAP START CAMERA'), findsOneWidget);
    expect(find.text('Lens: 0.5x'), findsOneWidget);
    expect(find.text('Light: normal'), findsOneWidget);
    expect(find.text('Det: Yellow'), findsOneWidget);

    await tester.tap(find.text('Lens: 0.5x'));
    await tester.pump();
    expect(find.text('Lens: 1x'), findsOneWidget);

    await tester.tap(find.text('Light: normal'));
    await tester.pump();
    expect(find.text('Light: sun'), findsOneWidget);

    await tester.tap(find.text('Det: Yellow'));
    await tester.pump();
    expect(find.text('Det: Auto'), findsOneWidget);

    await tester.ensureVisible(find.text('Spd: 80%'));
    await tester.tap(find.text('Spd: 80%'));
    await tester.pump();
    expect(find.text('Spd: 100%'), findsOneWidget);

    await tester.ensureVisible(find.text('Voice'));
    await tester.tap(find.text('Voice'));
    await tester.pump();
    expect(find.text('Voice ON'), findsOneWidget);

    // Inject a ball on the right -> steering banner updates, speaks "Right", and maps ball on live Court Map
    ctrl.injectTestVisionFrame(const VisionFrame(
      seq: 1,
      timestampMs: 1000,
      imu: ImuAttitude(pitchDownDeg: 27.0),
      detections: [
        Detection(
          cls: DetectionClass.tennisBall,
          left: 0.75,
          top: 0.55,
          right: 0.81,
          bottom: 0.61,
          confidence: 0.92,
        ),
      ],
    ));
    await tester.pump();
    expect(find.textContaining('TURN RIGHT'), findsOneWidget);
    expect(spoken, contains('Right'));
    expect(find.textContaining('COURT MAP · Seen'), findsOneWidget);
    expect(ctrl.courtMapSnapshot.balls.length, 1);
    expect(ctrl.courtMapSnapshot.coveragePct, greaterThan(0.0));

    // Cycle start preset (Bench -> Baseline) clears mapped balls & resets seen court
    expect(find.text('Start: Bench'), findsOneWidget);
    await tester.tap(find.text('Start: Bench'));
    await tester.pump();
    expect(find.text('Start: Baseline'), findsOneWidget);
    expect(ctrl.courtMapSnapshot.balls, isEmpty);
    expect(find.text('COURT MAP · Seen 0% · 0 balls'), findsOneWidget);

    // Toggle Map layout mode: Split -> Full -> Off
    await tester.ensureVisible(find.text('Map: Split'));
    await tester.tap(find.text('Map: Split'));
    await tester.pump();
    expect(find.text('Map: Full'), findsOneWidget);
    await tester.tap(find.text('Map: Full'));
    await tester.pump();
    expect(find.text('Map: Off'), findsOneWidget);
  });
}
