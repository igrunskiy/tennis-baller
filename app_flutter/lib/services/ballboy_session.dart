import 'package:flutter/foundation.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

enum RobotProfile { picker, ballboy }

enum BallBoyPlayMode { matchSafe, practiceAuto }

/// Manages OP-COURT POCKET Rev 5 (BallBoy) session state inside the unified Flutter app:
/// - Picker vs. BallBoy mode toggle
/// - Match-Safe (clicker-only dart) vs. Practice-Auto (acoustic silence auto-dart)
/// - Adaptive 3 Hz parked watch / 15 Hz active vision cadence
/// - Baseline-facing doubles safety gate, close-roll fallback, and 4010 cooling fan flag
class BallBoySessionController extends ChangeNotifier {
  final void Function(LaunchCmd cmd)? onSendLaunchCmd;

  BallBoySessionController({this.onSendLaunchCmd});

  RobotProfile _robotProfile = RobotProfile.ballboy;
  BallBoyPlayMode _playMode = BallBoyPlayMode.matchSafe;
  int _ballCount = 0;
  int _feedSeq = 0;
  int _requestedVisionHz = BallBoyProto.watchVisionHz;
  bool _limp11v1 = false;
  bool _jamLatched = false;
  bool _clickerPaired = true;
  bool _fanEnabled = true;
  bool _playerFacingRobot = true;
  bool _dartActive = false;
  double _targetReturnDistM = 12.5;
  LaunchCmd? _lastLaunchCmd;
  String _statusMessage = 'Parked by net • waiting for clicker';

  RobotProfile get robotProfile => _robotProfile;
  BallBoyPlayMode get playMode => _playMode;
  int get ballCount => _ballCount;
  int get feedSeq => _feedSeq;
  int get requestedVisionHz => _requestedVisionHz;
  bool get limp11v1 => _limp11v1;
  bool get jamLatched => _jamLatched;
  bool get clickerPaired => _clickerPaired;
  bool get fanEnabled => _fanEnabled;
  bool get playerFacingRobot => _playerFacingRobot;
  bool get dartActive => _dartActive;
  double get targetReturnDistM => _targetReturnDistM;
  LaunchCmd? get lastLaunchCmd => _lastLaunchCmd;
  String get statusMessage => _statusMessage;

  void setRobotProfile(RobotProfile profile) {
    _robotProfile = profile;
    notifyListeners();
  }

  void setPlayMode(BallBoyPlayMode mode) {
    _playMode = mode;
    _statusMessage = mode == BallBoyPlayMode.matchSafe
        ? 'Match-Safe: waits for pocket clicker'
        : 'Practice-Auto: scoops after 4.5 s silence';
    notifyListeners();
  }

  void setBallCount(int count) {
    _ballCount = count.clamp(0, BallBoyProto.magazineCapacity);
    notifyListeners();
  }

  void setClickerPaired(bool paired) {
    _clickerPaired = paired;
    _statusMessage = paired
        ? 'Pocket clicker ready'
        : 'Pocket clicker disconnected';
    notifyListeners();
  }

  void setFanEnabled(bool enabled) {
    _fanEnabled = enabled;
    notifyListeners();
  }

  void setPlayerFacingRobot(bool facing) {
    _playerFacingRobot = facing;
    notifyListeners();
  }

  void setTargetReturnDistM(double distM) {
    _targetReturnDistM = distM.clamp(2.5, 14.0);
    notifyListeners();
  }

  void setParkedWatch() {
    _dartActive = false;
    _requestedVisionHz = BallBoyProto.watchVisionHz;
    _statusMessage = 'Parked by net • low-power 3 Hz watch';
    notifyListeners();
  }

  void clearJam() {
    _jamLatched = false;
    _statusMessage = 'Jam cleared • ready';
    notifyListeners();
  }

  void emergencyStop() {
    _dartActive = false;
    _requestedVisionHz = BallBoyProto.watchVisionHz;
    final stopCmd = LaunchCmd(targetRpm: 0, feedSeq: _feedSeq, modeFlags: 0);
    _lastLaunchCmd = stopCmd;
    onSendLaunchCmd?.call(stopCmd);
    _statusMessage = 'STOPPED • launcher disarmed';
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

  LaunchCmd? requestIntakeDart({bool? fanOn}) {
    if (_jamLatched) {
      _statusMessage = 'Blocked: clear jam first';
      notifyListeners();
      return null;
    }
    if (_ballCount >= BallBoyProto.magazineCapacity) {
      _statusMessage = 'Magazine full (3/3) — return balls first';
      notifyListeners();
      return null;
    }
    _dartActive = true;
    _requestedVisionHz = BallBoyProto.activeVisionHz;
    int flags = BallBoyProto.launchFlagIntakePull;
    if (fanOn ?? _fanEnabled) flags |= BallBoyProto.launchFlagFanOn;
    final cmd = LaunchCmd(
      targetRpm: BallBoyProto.flywheelIntakeRpm,
      feedSeq: _feedSeq,
      modeFlags: flags,
    );
    _lastLaunchCmd = cmd;
    onSendLaunchCmd?.call(cmd);
    _statusMessage = 'Darting to net • intake spinning (${cmd.targetRpm} RPM)';
    notifyListeners();
    return cmd;
  }

  LaunchCmd? requestToss({
    required double playerDistM,
    required bool playerFacingRobot,
    bool? fanOn,
  }) {
    if (_jamLatched) {
      _statusMessage = 'Blocked: jam latched';
      notifyListeners();
      return null;
    }
    if (_ballCount <= 0) {
      _statusMessage = 'Magazine empty (0/3)';
      notifyListeners();
      return null;
    }
    if (!playerFacingRobot) {
      _statusMessage = 'Safety block: player turned away';
      notifyListeners();
      return null;
    }
    if (_limp11v1) {
      _statusMessage = 'Blocked: low battery (< 11.1 V limp mode)';
      notifyListeners();
      return null;
    }
    _dartActive = false;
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
    if (fanOn ?? _fanEnabled) flags |= BallBoyProto.launchFlagFanOn;

    final cmd = LaunchCmd(targetRpm: rpm, feedSeq: _feedSeq, modeFlags: flags);
    _lastLaunchCmd = cmd;
    onSendLaunchCmd?.call(cmd);
    _statusMessage = roll
        ? 'Shot #$_feedSeq • gentle 0° roll ($rpm RPM)'
        : 'Shot #$_feedSeq • +26° 1-bounce toss ($rpm RPM)';
    notifyListeners();
    return cmd;
  }

  void onLaunchTelem(LaunchTelem telem) {
    _ballCount = telem.ballCount.clamp(0, BallBoyProto.magazineCapacity);
    _limp11v1 = telem.limp11v1;
    _jamLatched = telem.jam;
    if (telem.jam) {
      _dartActive = false;
      _statusMessage = 'Jam detected — tap Clear Jam after inspecting';
    } else if (telem.limp11v1) {
      _statusMessage = 'Low battery (< 11.1 V) — toss paused, drive home';
    }
    notifyListeners();
  }
}
