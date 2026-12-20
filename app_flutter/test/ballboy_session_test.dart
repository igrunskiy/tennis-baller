import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_core/tennisbot_core.dart';
import 'package:tennisbot_app/services/ballboy_session.dart';

void main() {
  test('BallBoySessionController defaults to Match mode and 3 Hz parked watch', () {
    final s = BallBoySessionController();
    expect(s.playMode, BallBoyPlayMode.matchSafe);
    expect(s.requestedVisionHz, BallBoyProto.watchVisionHz);
    expect(s.canAutoDart(secsSinceRacketHit: 10.0, netBallSettled: true), isFalse);
  });

  test('Practice mode requires >= 4.5 s silence before auto-dart', () {
    final s = BallBoySessionController()..setPlayMode(BallBoyPlayMode.practiceAuto);
    expect(s.canAutoDart(secsSinceRacketHit: 2.0, netBallSettled: true), isFalse);
    expect(s.canAutoDart(secsSinceRacketHit: 4.6, netBallSettled: true), isTrue);
  });

  test('Clicker single toss increments feedSeq, activates 15 Hz, and respects close roll', () {
    final s = BallBoySessionController()..setBallCount(3);
    final cmdFar = s.requestToss(playerDistM: 12.8, playerFacingRobot: true);
    expect(cmdFar, isNotNull);
    expect(cmdFar!.feedSeq, 1);
    expect(cmdFar.targetRpm, BallBoyProto.flywheelBaselineRpm);
    expect(cmdFar.tiltUp, isTrue);
    expect(cmdFar.rollMode, isFalse);
    expect(s.requestedVisionHz, BallBoyProto.activeVisionHz);

    // Back-turned doubles partner -> refused!
    final refused = s.requestToss(playerDistM: 3.0, playerFacingRobot: false);
    expect(refused, isNull);

    // Close facing player (< 5 m) -> flat 0 deg gentle roll!
    final cmdClose = s.requestToss(playerDistM: 4.1, playerFacingRobot: true);
    expect(cmdClose, isNotNull);
    expect(cmdClose!.feedSeq, 2);
    expect(cmdClose.rollMode, isTrue);
    expect(cmdClose.tiltUp, isFalse);
    expect(cmdClose.targetRpm, BallBoyProto.flywheelRollRpm);
  });
}
