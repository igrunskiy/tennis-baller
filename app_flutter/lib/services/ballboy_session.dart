import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

import 'ios_platform_bridge.dart';

enum RobotProfile { picker, ballboy }

/// Hardware build profile for OP-COURT POCKET:
/// - [rev72ThreeBall]: Rev 7.2 3-ball motorized GT2 belt sled with Hall tach + Exit IR.
/// - [pilot1cTwoBall]: Early Pilot #1C 2-ball internal DS3218 crank-slider kicker (open-loop PWM, no Hall/Exit IR).
enum BallBoyBuildProfile { rev72ThreeBall, pilot1cTwoBall }

/// Semantic 2-button wrist-remote / smartwatch command grammar (zero double-taps).
enum BallBoyRemoteCmd { none, ball, clearOrCancel, freezeToggle }

/// Screen mode while the phone is bolted into the robot cradle.
/// Defaults to [coolDimmed] so the phone stays cool in direct summer sun while
/// the 3-LED top bar + piezo buzzer provide 12 m feedback.
enum BallBoyDockedScreenMode { coolDimmed, sunlightBeacon }

/// Manages OP-COURT POCKET Rev 7.2 / Pilot #1C (BallBoy) session state inside the unified Flutter app:
/// - Picker vs. BallBoy mode toggle & Rev 7.2 (3-ball) vs. Pilot #1C (2-ball) build profile
/// - Deterministic wrist-band / Apple Watch trigger grammar (BALL / CLEAR-or-Cancel / Hold FREEZE)
/// - Cool Dimmed (LED bar) vs. optional Sunlight Beacon docked screen mode
/// - Adaptive 3 Hz parked watch / 15 Hz active vision cadence
class BallBoySessionController extends ChangeNotifier {
  final void Function(LaunchCmd cmd)? onSendLaunchCmd;
  final VoidCallback? onResetBallCount;
  WatchBridgeClient? _watchBridge;
  StreamSubscription<WatchBridgeEvent>? _watchSub;

  BallBoySessionController({
    this.onSendLaunchCmd,
    this.onResetBallCount,
    WatchBridgeClient? watchBridge,
    BallBoyBuildProfile initialBuildProfile = BallBoyBuildProfile.rev72ThreeBall,
  }) : _buildProfile = initialBuildProfile {
    if (watchBridge != null) {
      attachWatchBridge(watchBridge);
    }
  }

  RobotProfile _robotProfile = RobotProfile.ballboy;
  BallBoyBuildProfile _buildProfile;
  BallBoyDockedScreenMode _dockedScreenMode =
      BallBoyDockedScreenMode.coolDimmed;
  int _ballCount = 0;
  int _lastActualRpm = 0;
  int _feedSeq = 0;
  int _requestedVisionHz = BallBoyProto.watchVisionHz;
  bool _limp11v1 = false;
  bool _jamLatched = false;
  bool _clickerPaired = true;
  bool _fanEnabled = true;
  bool _playerFacingRobot = true;
  bool _dartActive = false;
  bool _paused = false;
  bool _dockedLocked = false;
  double _targetReturnDistM = 12.5;
  double _tossTrimPct = 0.0;
  int _lastVbatMv = 0;
  int _hapticSeq = 0;
  String _lastHaptic = '';
  WatchLinkStatus _watchStatus = const WatchLinkStatus();
  LaunchCmd? _lastLaunchCmd;
  String _statusMessage = 'Parked by net • wrist band ready';

  RobotProfile get robotProfile => _robotProfile;
  BallBoyBuildProfile get buildProfile => _buildProfile;
  bool get isPilot1c => _buildProfile == BallBoyBuildProfile.pilot1cTwoBall;
  int get magazineCapacity => isPilot1c ? 2 : BallBoyProto.magazineCapacity;
  double get maxTossTrimPct => isPilot1c ? 25.0 : 12.0;
  BallBoyDockedScreenMode get dockedScreenMode => _dockedScreenMode;
  int get ballCount => _ballCount;
  int get lastActualRpm => _lastActualRpm;
  int get feedSeq => _feedSeq;
  int get requestedVisionHz => _requestedVisionHz;
  bool get limp11v1 => _limp11v1;
  bool get jamLatched => _jamLatched;
  bool get clickerPaired => _clickerPaired;
  bool get fanEnabled => _fanEnabled;
  bool get playerFacingRobot => _playerFacingRobot;
  bool get dartActive => _dartActive;
  bool get isPaused => _paused;
  bool get dockedLocked => _dockedLocked;
  double get targetReturnDistM => _targetReturnDistM;
  double get tossTrimPct => _tossTrimPct;
  int get previewCommandRpm => _computeCommandRpm(_targetReturnDistM);
  WatchLinkStatus get watchStatus => _watchStatus;
  bool get watchReachable => _watchStatus.reachable;
  bool get watchPaired => _watchStatus.paired;
  LaunchCmd? get lastLaunchCmd => _lastLaunchCmd;
  String get statusMessage => _statusMessage;

  int _computeCommandRpm(double playerDistM) {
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
    return (rpm * (1.0 + _tossTrimPct / 100.0))
        .round()
        .clamp(0, BallBoyProto.flywheelMaxRpm);
  }

  /// Attaches an Apple Watch WatchConnectivity bridge to receive commands and push state.
  void attachWatchBridge(WatchBridgeClient bridge) {
    _watchSub?.cancel();
    _watchBridge = bridge;
    _watchSub = bridge.events().listen(
      _onWatchEvent,
      onError: (_) {},
    );
    bridge.getStatus().then((status) {
      _watchStatus = status;
      _pushWatchState();
      notifyListeners();
    }).catchError((_) {});
  }

  void updateBatteryMv(int vbatMv) {
    if (vbatMv == _lastVbatMv) return;
    _lastVbatMv = vbatMv;
    _pushWatchState();
  }

  void _onWatchEvent(WatchBridgeEvent event) {
    if (event.type == 'status' && event.status != null) {
      _watchStatus = event.status!;
      if (_watchStatus.reachable) {
        _pushWatchState();
      }
      notifyListeners();
      return;
    }
    if (event.type == 'cmd') {
      switch (event.cmd) {
        case 'ball':
          handleRemoteCmd(BallBoyRemoteCmd.ball);
        case 'clear_or_cancel':
          handleRemoteCmd(BallBoyRemoteCmd.clearOrCancel);
        case 'freeze_toggle':
          handleRemoteCmd(BallBoyRemoteCmd.freezeToggle);
      }
    }
  }

  void _pushWatchState({String? haptic}) {
    final bridge = _watchBridge;
    if (bridge == null) return;
    if (haptic != null && haptic.isNotEmpty) {
      _hapticSeq += 1;
      _lastHaptic = haptic;
    }
    String label;
    if (_jamLatched) {
      label = 'JAM';
    } else if (_paused) {
      label = 'FROZEN';
    } else if (_dartActive) {
      label = 'SCOOPING';
    } else if (_limp11v1) {
      label = 'LOW BATT';
    } else {
      label = _ballCount > 0 ? 'READY' : 'EMPTY';
    }
    bridge.pushState({
      'ballCount': _ballCount,
      'magazineCapacity': magazineCapacity,
      'dartActive': _dartActive,
      'paused': _paused,
      'jamLatched': _jamLatched,
      'limp11v1': _limp11v1,
      'statusLabel': label,
      'vbatMv': _lastVbatMv,
      'haptic': _lastHaptic,
      'hapticSeq': _hapticSeq,
    });
  }

  @override
  void dispose() {
    _watchSub?.cancel();
    super.dispose();
  }

  void setRobotProfile(RobotProfile profile) {
    _robotProfile = profile;
    notifyListeners();
  }

  void setBuildProfile(BallBoyBuildProfile profile) {
    if (_buildProfile == profile) return;
    _buildProfile = profile;
    _ballCount = _ballCount.clamp(0, magazineCapacity);
    _tossTrimPct = _tossTrimPct.clamp(-maxTossTrimPct, maxTossTrimPct);
    _statusMessage = isPilot1c
        ? 'Pilot #1C (2-ball crank-kicker) • open-loop trim ±25%'
        : 'Rev 7.2 (3-ball GT2 sled) • closed-loop RPM';
    _pushWatchState();
    notifyListeners();
  }

  void setDockedScreenMode(BallBoyDockedScreenMode mode) {
    _dockedScreenMode = mode;
    notifyListeners();
  }

  void setDockedLocked(bool locked) {
    _dockedLocked = locked;
    _statusMessage = locked
        ? (_dockedScreenMode == BallBoyDockedScreenMode.coolDimmed
            ? 'Docked • screen dimmed (LED bar + chirp active)'
            : 'Docked • Sunlight Beacon active')
        : 'Unlocked • setup mode';
    _pushWatchState();
    notifyListeners();
  }

  void setBallCount(int count) {
    _ballCount = count.clamp(0, magazineCapacity);
    _pushWatchState();
    notifyListeners();
  }

  /// Resets the magazine counter to 0 locally AND transmits BLE reset_epoch to the ESP32
  /// so an open-loop Pilot #1C misfire (without Exit IR) never leaves firmware desynced.
  void resetBallCount() {
    _ballCount = 0;
    onResetBallCount?.call();
    _statusMessage = 'Ball count reset to 0 / $magazineCapacity (BLE synced)';
    _pushWatchState(haptic: 'success');
    notifyListeners();
  }

  void setClickerPaired(bool paired) {
    _clickerPaired = paired;
    _statusMessage = paired
        ? 'Wrist band ready'
        : 'Wrist band disconnected';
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

  /// Speed trim (-12%..+12% on Rev 7.2; -25%..+25% on Pilot #1C open-loop),
  /// clamped to flywheelMaxRpm on launch.
  void setTossTrimPct(double pct) {
    _tossTrimPct = pct.clamp(-maxTossTrimPct, maxTossTrimPct);
    notifyListeners();
  }

  void setParkedWatch() {
    _dartActive = false;
    _paused = false;
    _requestedVisionHz = BallBoyProto.watchVisionHz;
    _statusMessage = 'Parked by net • low-power 3 Hz watch';
    _pushWatchState();
    notifyListeners();
  }

  void clearJam() {
    _jamLatched = false;
    _paused = false;
    _statusMessage = 'Jam cleared • ready';
    _pushWatchState(haptic: 'success');
    notifyListeners();
  }

  void emergencyStop() {
    _dartActive = false;
    _paused = true;
    _requestedVisionHz = BallBoyProto.watchVisionHz;
    final stopCmd = LaunchCmd(targetRpm: 0, feedSeq: _feedSeq, modeFlags: 0);
    _lastLaunchCmd = stopCmd;
    onSendLaunchCmd?.call(stopCmd);
    _statusMessage = 'STOPPED • launcher disarmed';
    _pushWatchState(haptic: 'stop');
    notifyListeners();
  }

  /// Processes a semantic 2-button wrist-remote / smartwatch event.
  LaunchCmd? handleRemoteCmd(
    BallBoyRemoteCmd cmd, {
    bool netBallVisible = true,
  }) {
    if (cmd == BallBoyRemoteCmd.none) return null;
    if (cmd == BallBoyRemoteCmd.freezeToggle) {
      if (_paused) {
        setParkedWatch();
        _pushWatchState(haptic: 'success');
        return null;
      }
      emergencyStop();
      _statusMessage = 'FROZEN (Wrist E-STOP) • hold CLEAR to resume';
      _pushWatchState(haptic: 'stop');
      notifyListeners();
      return _lastLaunchCmd;
    }
    if (_paused) {
      _statusMessage = 'Paused • hold CLEAR to resume';
      _pushWatchState(haptic: 'blocked');
      notifyListeners();
      return null;
    }
    if (cmd == BallBoyRemoteCmd.ball) {
      if (_ballCount > 0) {
        return requestToss(
          playerDistM: _targetReturnDistM,
          playerFacingRobot: _playerFacingRobot,
        );
      }
      if (netBallVisible) {
        return requestIntakeDart();
      }
      _statusMessage = 'Empty (0/$magazineCapacity) • no net ball visible';
      _pushWatchState(haptic: 'blocked');
      notifyListeners();
      return null;
    }
    if (cmd == BallBoyRemoteCmd.clearOrCancel) {
      if (_dartActive) {
        _dartActive = false;
        _requestedVisionHz = BallBoyProto.watchVisionHz;
        final cancelCmd =
            LaunchCmd(targetRpm: 0, feedSeq: _feedSeq, modeFlags: 0);
        _lastLaunchCmd = cancelCmd;
        onSendLaunchCmd?.call(cancelCmd);
        _statusMessage = 'Cancelled • returning to park';
        _pushWatchState(haptic: 'stop');
        notifyListeners();
        return cancelCmd;
      }
      return requestIntakeDart();
    }
    return null;
  }

  LaunchCmd? requestIntakeDart({bool? fanOn}) {
    if (_jamLatched) {
      _statusMessage = 'Blocked: clear jam first';
      _pushWatchState(haptic: 'blocked');
      notifyListeners();
      return null;
    }
    if (_ballCount >= magazineCapacity) {
      _statusMessage =
          'Magazine full ($magazineCapacity/$magazineCapacity) — return balls first';
      _pushWatchState(haptic: 'blocked');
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
    _pushWatchState(haptic: 'scoop');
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
      _pushWatchState(haptic: 'blocked');
      notifyListeners();
      return null;
    }
    if (_ballCount <= 0) {
      _statusMessage = 'Magazine empty (0/$magazineCapacity)';
      _pushWatchState(haptic: 'blocked');
      notifyListeners();
      return null;
    }
    if (!playerFacingRobot) {
      _statusMessage = 'Safety block: player turned away';
      _pushWatchState(haptic: 'blocked');
      notifyListeners();
      return null;
    }
    if (_limp11v1) {
      final limpV = (BallBoyProto.tossLimpMv / 1000.0).toStringAsFixed(1);
      _statusMessage = 'Blocked: low battery (< $limpV V limp mode)';
      _pushWatchState(haptic: 'blocked');
      notifyListeners();
      return null;
    }
    _dartActive = false;
    _requestedVisionHz = BallBoyProto.activeVisionHz;
    _feedSeq = (_feedSeq + 1) & 0xFF;

    final bool roll = playerDistM < BallBoyProto.tossMinDistM;
    final int rpm = _computeCommandRpm(playerDistM);

    int flags = BallBoyProto.launchFlagArm |
        (roll ? BallBoyProto.launchFlagRollMode : BallBoyProto.launchFlagTiltUp);
    if (fanOn ?? _fanEnabled) flags |= BallBoyProto.launchFlagFanOn;

    final cmd = LaunchCmd(targetRpm: rpm, feedSeq: _feedSeq, modeFlags: flags);
    _lastLaunchCmd = cmd;
    onSendLaunchCmd?.call(cmd);
    _statusMessage = roll
        ? 'Shot #$_feedSeq • gentle 0° roll ($rpm RPM)'
        : 'Shot #$_feedSeq • +26° 1-bounce toss ($rpm RPM)';
    _pushWatchState(haptic: 'toss');
    notifyListeners();
    return cmd;
  }

  void onLaunchTelem(LaunchTelem telem) {
    final prevCount = _ballCount;
    _lastActualRpm = telem.actualRpm;
    _ballCount = telem.ballCount.clamp(0, magazineCapacity);
    _limp11v1 = telem.limp11v1;
    _jamLatched = telem.jam;
    String? haptic;
    if (telem.jam) {
      _dartActive = false;
      _statusMessage = isPilot1c
          ? 'Jam detected — tap Clear Jam'
          : 'Jam detected — press rear button or Clear Jam';
      haptic = 'jam';
    } else if (telem.limp11v1) {
      final limpV = (BallBoyProto.tossLimpMv / 1000.0).toStringAsFixed(1);
      _statusMessage = 'Low battery (< $limpV V) — toss paused, drive home';
    } else if (_ballCount > prevCount) {
      haptic = 'catch';
    }
    _pushWatchState(haptic: haptic);
    notifyListeners();
  }
}
