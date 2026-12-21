import 'package:flutter/material.dart';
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
    expect(ctrl.activeCameraPose.mountHeightM, 0.476);
    expect(ctrl.activeCameraPose.nominalPitchDownDeg, 27.0);
    expect(ctrl.activeCameraPose.funnelHalfWidthM, 0.203);
    expect(find.text('TAP START CAMERA'), findsOneWidget);
    expect(find.text('Lens: 0.5x'), findsOneWidget);
    expect(find.text('Light: normal'), findsOneWidget);
    expect(find.text('Det: Yellow'), findsOneWidget);

    await tester.ensureVisible(find.text('Lens: 0.5x'));
    await tester.tap(find.text('Lens: 0.5x'));
    await tester.pump();
    expect(find.text('Lens: 1x'), findsOneWidget);

    await tester.ensureVisible(find.text('Light: normal'));
    await tester.tap(find.text('Light: normal'));
    await tester.pump();
    expect(find.text('Light: sun'), findsOneWidget);

    await tester.ensureVisible(find.text('Det: Yellow'));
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

    // Mount toggle: V10-Low Rev Z11 (0.48m/27deg) -> Compact (0.30m/21deg) -> restores V10-Low 27deg!
    await tester.ensureVisible(find.text('Mount: 0.48m/27°'));
    await tester.tap(find.text('Mount: 0.48m/27°'));
    await tester.pump();
    expect(ctrl.settings.nominalPitchDownDeg, 21.0);
    await tester.tap(find.text('Mount: 0.30m/21°'));
    await tester.pump();
    expect(ctrl.settings.nominalPitchDownDeg, 27.0);
  });

  test('computeSteeringAdvice caps far-strip explore speed to <=30% when person is in slow zone', () {
    const pose = CameraPose.v10Low();
    const imu = ImuAttitude(pitchDownDeg: 27.0);
    final adv = computeSteeringAdvice(
      pose: pose,
      maxSpeedPct: 100,
      frame: const VisionFrame(
        seq: 10,
        timestampMs: 2000,
        imu: imu,
        farBallBearingRad: 0.35,
        detections: [
          // Person ~1.77 m ahead at 27 deg pitch (inside slow zone 2.2 m, outside stop zone 1.35 m)
          Detection(
            cls: DetectionClass.person,
            left: 0.40,
            top: 0.12,
            right: 0.60,
            bottom: 0.38,
            confidence: 0.90,
          ),
        ],
      ),
    );
    expect(adv.leftPct.abs(), lessThanOrEqualTo(30));
    expect(adv.rightPct.abs(), lessThanOrEqualTo(30));
    expect(adv.detail, contains('PERSON SLOW'));
  });

  testWidgets('Vision Test shows HOLD LANDSCAPE on >20deg roll, Reset button clears map, and narrow painters never throw',
      (WidgetTester tester) async {
    final ctrl = BotController(transport: MockBotTransport());
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(TennisBotApp(controller: ctrl));
    ctrl.injectTestVisionFrame(const VisionFrame(
      seq: 1,
      timestampMs: 1000,
      imu: ImuAttitude(pitchDownDeg: 27.0, rollDeg: 25.0),
      detections: [
        Detection(
          cls: DetectionClass.tennisBall,
          left: 0.45,
          top: 0.55,
          right: 0.55,
          bottom: 0.65,
          confidence: 0.90,
        ),
      ],
    ));
    await tester.pump();
    expect(find.text('HOLD LANDSCAPE'), findsOneWidget);
    expect(ctrl.courtMapSnapshot.balls.length, 1);

    // Tap Reset on CourtMapView header
    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(ctrl.courtMapSnapshot.balls, isEmpty);
    expect(ctrl.courtMapSnapshot.coveragePct, 0.0);

    // Narrow & degenerate CustomPainter sizes never throw ArgumentError
    for (final sz in [const Size(0, 0), const Size(15, 15), const Size(60, 45)]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: sz.width,
              height: sz.height,
              child: CustomPaint(
                painter: CourtOverlayPainter(
                  frame: ctrl.latestVision,
                  pose: ctrl.activeCameraPose,
                  advice: computeSteeringAdvice(
                    frame: ctrl.latestVision,
                    pose: ctrl.activeCameraPose,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
  });

  testWidgets('Vision Test renders full AR overlay (fences, drive ribbon, safety halos) & toggles AR/Rec buttons',
      (WidgetTester tester) async {
    final ctrl = BotController(transport: MockBotTransport());
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(TennisBotApp(controller: ctrl));
    expect(find.text('AR: Full'), findsOneWidget);
    expect(find.text('Rec AR'), findsOneWidget);

    // Inject rich scene with target ball, 2nd ball, person, standing basket, net, painted line, AND fence base!
    ctrl.injectTestVisionFrame(const VisionFrame(
      seq: 5,
      timestampMs: 5000,
      imu: ImuAttitude(pitchDownDeg: 27.0, rollDeg: 2.0),
      detections: [
        Detection(
          cls: DetectionClass.tennisBall,
          left: 0.52,
          top: 0.58,
          right: 0.56,
          bottom: 0.62,
          confidence: 0.94,
        ),
        Detection(
          cls: DetectionClass.tennisBall,
          left: 0.28,
          top: 0.48,
          right: 0.31,
          bottom: 0.51,
          confidence: 0.88,
        ),
        Detection(
          cls: DetectionClass.person,
          left: 0.72,
          top: 0.14,
          right: 0.84,
          bottom: 0.38,
          confidence: 0.91,
        ),
        Detection(
          cls: DetectionClass.ballBasket,
          left: 0.10,
          top: 0.25,
          right: 0.20,
          bottom: 0.44,
          confidence: 0.85,
        ),
        Detection(
          cls: DetectionClass.tennisNet,
          left: 0.0,
          top: 0.28,
          right: 1.0,
          bottom: 0.35,
          confidence: 0.86,
        ),
      ],
      courtLines: [
        CourtLineImageSeg(x0: 0.15, y0: 0.68, x1: 0.85, y1: 0.68, cls: 0),
        CourtLineImageSeg(x0: 0.12, y0: 0.36, x1: 0.88, y1: 0.37, cls: 1),
      ],
    ));
    await tester.pump();

    expect(ctrl.livePaintedLineCount, 1);
    expect(ctrl.liveFenceCount, 1);
    expect(ctrl.courtMapSnapshot.mappedFences.length, 1);
    expect(find.textContaining('1 line(s) · 1 fence'), findsOneWidget);
    expect(find.textContaining('1 fence'), findsWidgets);

    // Toggle AR: Full -> AR: HUD -> AR: Full cleanly
    await tester.ensureVisible(find.text('AR: Full'));
    await tester.tap(find.text('AR: Full'));
    await tester.pump();
    expect(find.text('AR: HUD'), findsOneWidget);
    await tester.tap(find.text('AR: HUD'));
    await tester.pump();
    expect(find.text('AR: Full'), findsOneWidget);

    // Tapping Rec AR offline shows graceful snackbar instead of crashing
    await tester.ensureVisible(find.text('Rec AR'));
    await tester.tap(find.text('Rec AR'));
    await tester.pump();
    expect(find.text('AR video recording requires live iPhone'), findsOneWidget);
  });
}
