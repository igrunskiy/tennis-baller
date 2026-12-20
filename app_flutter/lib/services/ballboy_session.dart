import 'package:flutter/foundation.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

enum RobotProfile { picker, ballboy }

enum BallBoyPlayMode { matchSafe, practiceAuto }

/// Manages OP-COURT POCKET (BallBoy Mini) session state inside the unified Flutter app:
/// - Picker vs. BallBoy mode toggle
/// - Match-Safe (clicker-only dart) vs. Practice-Auto (acoustic silence auto-dart)
/// - Adaptive 3 Hz parked watch / 15 Hz active vision cadence
/// - Baseline-facing doubles safety gate & close-roll fallback
class BallBoySessionController extends ChangeNotifier {
  RobotProfile _robotProfile = RobotProfile.ballboy;
  BallBoyPlayMode _playMode = BallBoyPlayMode.matchSafe;
  int _ballCount = 0;
  int _feedSeq = 0;
  int _requestedVisionHz = BallBoyProto.watchVisionHz;
  bool _limp11v1 = false;
  bool _jamLatched = false;

  RobotProfile get robotProfile => _robotProfile;
  BallBoyPlayMode get playMode => _playMode;
  int get ballCount => _ballCount;
  int get feedSeq => _feedSeq;
  int get requestedVisionHz => _requestedVisionHz;
  bool get limp11v1 => _limp11v1;
  bool get jamLatched => _jamLatched;

  void setRobotProfile(RobotProfile profile) {
    _robotProfile = profile;
    notifyListeners();
  }

  void setPlayMode(BallBoyPlayMode mode) {
    _playMode = mode;
    notifyListeners();
  }

  void setBallCount(int count) {
    _ballCount = count.clamp(0, BallBoyProto.magazineCapacity);
    notifyListeners();
  }

  void setParkedWatch() {
    _requestedVisionHz = BallBoyProto.watchVisionHz;
    notifyListeners();
  }

  bool canAutoDart({
    required double secsSinceRacketHit,
    required bool netBallSettled,
    bool personNearNet = false,
  }) {
    if (_playMode != BallBoyPlayMode.practiceAuto) return false;
    if (_limp11v1 || _ballCount >= BallBoyProto.magazineCapacity) return false;
    return netBallSettled &&
        !personNearNet &&
        secsSinceRacketHit >= BallBoyProto.racketSilenceMinSec;
  }

  LaunchCmd? requestToss({
    required double playerDistM,
    required bool playerFacingRobot,
    bool fanOn = false,
  }) {
    if (!playerFacingRobot || _ballCount <= 0 || _limp11v1 || _jamLatched) {
      return null;
    }
    _requestedVisionHz = BallBoyProto.activeVisionHz;
    _feedSeq = (_feedSeq + 1) & 0xFF;

    final bool roll = playerDistM < BallBoyProto.tossMinDistM;
    int rpm;
    if (roll) {
      rpm = BallBoyProto.flywheelRollRpm;
    } else if (playerDistM <= 6.5) {
      rpm = BallBoyProto.flywheelServiceRpm;
    } else if (playerDistM >= 12.5) {
      rpm = BallBoyProto.flywheelBaselineRpm;
    } else {
      final u = (playerDistM - 6.5) / (12.5 - 6.5);
      rpm = (BallBoyProto.flywheelServiceRpm +
              u * (BallBoyProto.flywheelBaselineRpm - BallBoyProto.flywheelServiceRpm))
          .round();
    }

    int flags = BallBoyProto.launchFlagArm |
        (roll ? BallBoyProto.launchFlagRollMode : BallBoyProto.launchFlagTiltUp);
    if (fanOn) flags |= BallBoyProto.launchFlagFanOn;

    notifyListeners();
    return LaunchCmd(targetRpm: rpm, feedSeq: _feedSeq, modeFlags: flags);
  }

  void onLaunchTelem(LaunchTelem telem) {
    _ballCount = telem.ballCount.clamp(0, BallBoyProto.magazineCapacity);
    _limp11v1 = telem.limp11v1;
    _jamLatched = telem.jam;
    notifyListeners();
  }
}
