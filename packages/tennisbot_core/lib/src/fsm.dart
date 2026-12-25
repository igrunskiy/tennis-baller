import 'dart:math' as math;

import 'geometry.dart';
import 'odometry.dart';
import 'protocol.dart';
import 'tracker.dart';

enum BotState {
  idle,
  manual,
  pausedUser,
  pausedPerson,
  scan,
  chase,
  netStealth,
  blindCoast,
  avoidObstacle,
  returningHome,
  basketFull,
  fault,
}

enum FaultReason {
  none,
  bleDisconnected,
  telemStale,
  visionStale,
  lowBattery,
  chuteJam,
  thermalCritical,
  estopLatched,
}

/// Target corridor computed by [BallChaseFsm.selectSweepTarget] when 1+ balls fit
/// inside the intake scoop width.
class SweepTarget {
  final GroundPoint leadBall;
  final double aimForwardM;
  final double aimLateralM;
  final double aimBearingRad;
  final int clusterCount;

  const SweepTarget({
    required this.leadBall,
    required this.aimForwardM,
    required this.aimLateralM,
    required this.aimBearingRad,
    required this.clusterCount,
  });
}

class FsmConfig {
  final int visionFreshnessMs;
  final int telemStaleMs;
  final double personSlowDistM;
  final double personStopDistM;
  final double personManualResumeDistM;
  final double personAutoResumeClearSec;
  final double netAvoidDistM;
  final double netPreBrakeDistM;
  final int netPreBrakeMaxLinearPct;
  final int netPreBrakeMaxYawPct;
  final int netCrawlMaxLinearPct;
  final int netCrawlMaxYawPct;
  final double netStealthMinDistM;
  final double netDrawSec;
  final int netIntakeThrottlePct;
  final double netBallBlacklistSec;
  final double blindCoastTriggerM;
  final double blindCoastSec;
  final double avoidReverseMaxSec;
  final double edgeEscapeReverseSec;
  final double bumperFunnelDwellSec;
  final int bumperBowCreepPct;
  final double avoidTurnSec;
  final double cornerEscapeTurnSec;
  final double scanStepTurnSec;
  final double scanStepPauseSec;
  final int scanStepsPerFullRotation;
  final int scanFullRotationsBeforeEmpty;
  final int driveMaxSpeedPct;
  final int driveSlowSpeedPct;
  final int scanTurnPct;
  final double slewAccelPctPerSec;
  final double slewDecelPctPerSec;
  final double rollerSlewPctPerSec;
  final int basketCapacity;
  final double minBallConf;
  final double minPersonConf;
  final double minNetConf;

  const FsmConfig({
    this.visionFreshnessMs = 250,
    this.telemStaleMs = 1000,
    this.personSlowDistM = 2.2,
    this.personStopDistM = 1.35,
    this.personManualResumeDistM = 0.80,
    this.personAutoResumeClearSec = 2.0,
    this.netAvoidDistM = 0.85,
    this.netPreBrakeDistM = 1.38,
    this.netPreBrakeMaxLinearPct = 34,
    this.netPreBrakeMaxYawPct = 28,
    this.netCrawlMaxLinearPct = 18,
    this.netCrawlMaxYawPct = 17,
    this.netStealthMinDistM = 0.28,
    this.netDrawSec = 0.65,
    this.netIntakeThrottlePct = 50,
    this.netBallBlacklistSec = 8.0,
    this.blindCoastTriggerM = 0.45,
    this.blindCoastSec = 0.45,
    this.avoidReverseMaxSec = 0.35,
    this.edgeEscapeReverseSec = 0.65,
    this.bumperFunnelDwellSec = 0.60,
    this.bumperBowCreepPct = 25,
    this.avoidTurnSec = 0.65,
    this.cornerEscapeTurnSec = 1.10,
    this.scanStepTurnSec = 0.35,
    this.scanStepPauseSec = 0.20,
    this.scanStepsPerFullRotation = 12,
    this.scanFullRotationsBeforeEmpty = 2,
    this.driveMaxSpeedPct = 80,
    this.driveSlowSpeedPct = 30,
    this.scanTurnPct = 35,
    this.slewAccelPctPerSec = 220.0,
    this.slewDecelPctPerSec = 450.0,
    this.rollerSlewPctPerSec = 300.0,
    this.basketCapacity = 20,
    this.minBallConf = 0.35,
    this.minPersonConf = 0.35,
    this.minNetConf = 0.40,
  });
}

/// Asymmetric slew-rate limiter with instant 1-tick safety bypass (R10).
class MotionSmoother {
  double _left = 0;
  double _right = 0;
  double _intake = 0;

  final double accelPctPerSec;
  final double decelPctPerSec;
  final double rollerPctPerSec;

  MotionSmoother({
    this.accelPctPerSec = 220.0,
    this.decelPctPerSec = 450.0,
    this.rollerPctPerSec = 300.0,
  });

  CmdPacket step({
    required int targetLeft,
    required int targetRight,
    required int targetIntake,
    required double dtSec,
    required int flags,
    bool instantZeroBypass = false,
  }) {
    if (instantZeroBypass) {
      _left = 0;
      _right = 0;
      _intake = 0;
      return CmdPacket(leftPct: 0, rightPct: 0, intakePct: 0, flags: flags);
    }
    final dt = dtSec.clamp(0.001, 0.25);
    _left = _slew(_left, targetLeft.toDouble(), dt, isDrive: true);
    _right = _slew(_right, targetRight.toDouble(), dt, isDrive: true);
    _intake = _slew(_intake, targetIntake.toDouble(), dt, isDrive: false);
    return CmdPacket(
      leftPct: _left.round(),
      rightPct: _right.round(),
      intakePct: _intake.round(),
      flags: flags,
    );
  }

  void reset() {
    _left = 0;
    _right = 0;
    _intake = 0;
  }

  double _slew(double cur, double target, double dt, {required bool isDrive}) {
    final diff = target - cur;
    if (diff == 0) return cur;
    final slowingDown = target.abs() < cur.abs() || (target * cur < 0);
    final rate = isDrive
        ? (slowingDown ? decelPctPerSec : accelPctPerSec)
        : rollerPctPerSec;
    final maxDelta = rate * dt;
    if (diff.abs() <= maxDelta) return target;
    return cur + diff.sign * maxDelta;
  }
}

/// Snapshot of runtime inputs to one FSM tick.
class FsmTickInput {
  final int nowMs;
  final bool bleConnected;
  final TelemPacket? latestTelem;
  final int? latestTelemMs;
  final VisionFrame? latestVision;
  final bool thermalCritical;
  final OdometryPose? currentPose;

  /// True when the native C++17 V60Brain owns scan/chase drive (single-side wing
  /// skims are handled smoothly by V60Brain instead of bouncing into avoidObstacle).
  final bool nativeBrainActive;

  /// Manual drive targets (only used when state == BotState.manual).
  final int manualLeftPct;
  final int manualRightPct;
  final int manualIntakePct;

  const FsmTickInput({
    required this.nowMs,
    required this.bleConnected,
    this.latestTelem,
    this.latestTelemMs,
    this.latestVision,
    this.thermalCritical = false,
    this.currentPose,
    this.nativeBrainActive = false,
    this.manualLeftPct = 0,
    this.manualRightPct = 0,
    this.manualIntakePct = 0,
  });
}

class FsmTickOutput {
  final BotState state;
  final FaultReason faultReason;
  final CmdPacket command;
  final bool manualResumeRequired;
  final String? note;

  const FsmTickOutput({
    required this.state,
    required this.faultReason,
    required this.command,
    required this.manualResumeRequired,
    this.note,
  });
}

/// Lean, mode-scoped autonomous ball-collection FSM (v1.1).
///
/// Key red-team guarantees:
/// - R1/R2: All thresholds in ground metres via IMU horizon; stop-and-look scan
///   with far-strip heading explore and >=2 rotations before empty-court pause.
/// - R3: 1-hit slow-down, 2-of-3 stop, manual-only resume if person < 0.8 m.
/// - R5: Vision-freshness watchdog (<= 250 ms) halts even if BLE stays alive.
/// - R9: Mode-scoped safety: MANUAL only enforces link/ESTOP/battery;
///   IDLE/PAUSED_USER/BASKET_FULL/FAULT hard-lock (0,0,0) with no auto-resume.
/// - R10: BLIND_COAST is an interruptible FSM state suppressed near nets;
///   1-tick zero bypass on safety stops; 8 s net-ball blacklist kills livelock.
class BallChaseFsm {
  final FsmConfig config;
  final CourtGeometry geometry;
  final MotionSmoother smoother;
  final PersonGuard personGuard;
  final NetBlacklist netBlacklist;
  final ResetEpochController resetEpoch;

  BotState _state = BotState.idle;
  FaultReason _faultReason = FaultReason.none;
  bool _estopLatched = false;
  bool _estopClearPending = false;
  bool _manualResumeRequired = false;

  int? _lastTickMs;
  int _stateEnteredMs = 0;
  int _lastNetSeenMs = -999999;
  int? _personClearSinceMs;

  // Blind-coast, EdgeFSM (netStealth + compliant-bow corner dwell + fence anti-ram) & avoid tracking
  GroundPoint? _lastChasedBall;
  int _avoidDirSign = 1; // +1 turn right, -1 turn left
  double _avoidDwellSec = 0.0;
  double _avoidReverseSec = 0.35;
  double _avoidTurnSec = 0.65;
  int _avoidReversePct = 35;
  int _avoidTurnRetries = 0;
  bool _avoidStepoutEnabled = false;
  int? _avoidEnterBallCount;
  GroundPoint? _avoidTargetBall;
  GroundPoint? _lastFailedFenceBall;
  int _lastFailedFenceMs = -999999;
  int? _netDrawStartedMs;
  double? _lastClosestNetM;

  int _driveMaxSpeedPct;
  int _scanStepCount = 0;
  bool _scanPausing = false;
  int _scanPhaseStartMs = 0;
  double? _pendingFarBearingRad;
  int _farHintExpiresMs = 0;
  OdometryPose? _homePose;
  int? _returnHomeStartedMs;
  int? _radarCloseSinceMs;
  int _lastBallCount = 0;

  BallChaseFsm({
    FsmConfig? config,
    CameraPose? pose,
  })  : config = config ?? const FsmConfig(),
        _driveMaxSpeedPct = (config ?? const FsmConfig()).driveMaxSpeedPct.clamp(30, 100),
        geometry = CourtGeometry(pose ?? const CameraPose()),
        smoother = MotionSmoother(
          accelPctPerSec: (config ?? const FsmConfig()).slewAccelPctPerSec,
          decelPctPerSec: (config ?? const FsmConfig()).slewDecelPctPerSec,
          rollerPctPerSec: (config ?? const FsmConfig()).rollerSlewPctPerSec,
        ),
        personGuard = PersonGuard(),
        netBlacklist = NetBlacklist(
          blacklistSec: (config ?? const FsmConfig()).netBallBlacklistSec,
        ),
        resetEpoch = ResetEpochController();

  BotState get state => _state;
  int get driveMaxSpeedPct => _driveMaxSpeedPct;
  OdometryPose? get homePose => _homePose;

  /// Records the user's baseline/hopper pose so the robot returns home on basket full.
  void setHomePose(OdometryPose pose) {
    _homePose = pose;
  }

  /// Clears the saved home pose (robot will stop in place when basket is full).
  void clearHomePose() {
    _homePose = null;
    _returnHomeStartedMs = null;
  }

  /// Adjusts runtime autonomous drive speed cap (30..100%).
  /// Never overrides PersonGuard 30% slow-zone or 0% stop safety limits.
  void setDriveMaxSpeedPct(int pct) {
    _driveMaxSpeedPct = pct.clamp(30, 100);
  }
  FaultReason get faultReason => _faultReason;
  bool get manualResumeRequired => _manualResumeRequired;

  // --- User commands ---

  void startAutonomous(int nowMs) {
    if (_estopLatched || _state == BotState.fault) return;
    if (resetEpoch.isPending) return; // Block resume until ballCount == 0 acked (R14)
    _manualResumeRequired = false;
    _returnHomeStartedMs = null;
    _radarCloseSinceMs = null;
    personGuard.reset();
    _enterState(BotState.scan, nowMs);
  }

  void enterManual(int nowMs) {
    if (_estopLatched) return;
    _faultReason = FaultReason.none;
    _manualResumeRequired = false;
    _returnHomeStartedMs = null;
    _radarCloseSinceMs = null;
    _enterState(BotState.manual, nowMs);
  }

  void pauseUser(int nowMs) {
    _enterState(BotState.pausedUser, nowMs);
  }

  void stopToIdle(int nowMs) {
    _returnHomeStartedMs = null;
    _radarCloseSinceMs = null;
    _enterState(BotState.idle, nowMs);
  }

  /// Latches software ESTOP (never auto-clears on bit0 == 0; requires clearEstop).
  void triggerEstop(int nowMs) {
    _estopLatched = true;
    _estopClearPending = false;
    _faultReason = FaultReason.estopLatched;
    _enterState(BotState.fault, nowMs);
  }

  /// Explicitly clears latched ESTOP and returns to pausedUser (requires user start).
  void clearEstop(int nowMs) {
    _estopLatched = false;
    _estopClearPending = true;
    _faultReason = FaultReason.none;
    _enterState(BotState.pausedUser, nowMs);
  }

  /// Requests an idempotent ball-count reset (e.g. after pouring basket).
  void requestBallCountReset() {
    resetEpoch.requestReset();
  }

  // --- Main tick (call synchronously on each VisionFrame or safety timer) ---

  FsmTickOutput tick(FsmTickInput input) {
    final nowMs = input.nowMs;
    final dtSec = _lastTickMs == null
        ? 0.067
        : ((nowMs - _lastTickMs!) / 1000.0).clamp(0.001, 0.5);
    _lastTickMs = nowMs;

    if (input.latestTelem != null) {
      resetEpoch.onTelemetry(input.latestTelem!);
    }

    int buildFlags() {
      var f = BleSpec.cmdFlagAutoUnjamEn;
      if (_estopLatched) f |= BleSpec.cmdFlagEstopLatch;
      if (_estopClearPending) {
        f |= BleSpec.cmdFlagEstopClear;
        _estopClearPending = false;
      }
      if (resetEpoch.currentBit) f |= BleSpec.cmdFlagResetEpoch;
      return f;
    }

    FsmTickOutput zeroOutput({String? note, bool instant = true}) {
      final cmd = smoother.step(
        targetLeft: 0,
        targetRight: 0,
        targetIntake: 0,
        dtSec: dtSec,
        flags: buildFlags(),
        instantZeroBypass: instant,
      );
      return FsmTickOutput(
        state: _state,
        faultReason: _faultReason,
        command: cmd,
        manualResumeRequired: _manualResumeRequired,
        note: note,
      );
    }

    // 1. Universal Tier-1 safety: latched ESTOP or BLE disconnect
    if (_estopLatched || (input.latestTelem?.estopLatched ?? false)) {
      _estopLatched = true;
      _faultReason = FaultReason.estopLatched;
      _enterState(BotState.fault, nowMs);
      return zeroOutput(note: 'estop_latched');
    }

    if (!input.bleConnected) {
      if (_isAutonomous(_state) || _state == BotState.manual) {
        _faultReason = FaultReason.bleDisconnected;
        _enterState(BotState.fault, nowMs);
      }
      return zeroOutput(note: 'ble_disconnected');
    }

    // 2. Universal Tier-2 safety: low battery or stale telemetry (when active)
    final telem = input.latestTelem;
    if (telem != null && telem.lowBattLatched) {
      _faultReason = FaultReason.lowBattery;
      _enterState(BotState.fault, nowMs);
      return zeroOutput(note: 'low_batt_latched');
    }

    final telemStale = input.latestTelemMs == null ||
        (nowMs - input.latestTelemMs!) > config.telemStaleMs;
    if (telemStale && (_isAutonomous(_state) || _state == BotState.manual)) {
      _faultReason = FaultReason.telemStale;
      _enterState(BotState.fault, nowMs);
      return zeroOutput(note: 'telem_stale');
    }

    // 3. Mode-scoped hard-locked states (R9): NEVER auto-resume or trigger person hijack!
    if (_state == BotState.idle ||
        _state == BotState.pausedUser ||
        _state == BotState.basketFull ||
        _state == BotState.fault) {
      return zeroOutput(note: _state.name);
    }

    // 4. MANUAL mode (R9): ignores person/net/vision-stale so bench testing works!
    if (_state == BotState.manual) {
      final isFullStop = input.manualLeftPct == 0 &&
          input.manualRightPct == 0 &&
          input.manualIntakePct == 0;
      final cmd = smoother.step(
        targetLeft: input.manualLeftPct,
        targetRight: input.manualRightPct,
        targetIntake: input.manualIntakePct,
        dtSec: dtSec,
        flags: buildFlags(),
        instantZeroBypass: isFullStop,
      );
      return FsmTickOutput(
        state: _state,
        faultReason: _faultReason,
        command: cmd,
        manualResumeRequired: false,
      );
    }

    // --- Autonomous mode only below this line ---

    // 5. Thermal critical & hardware chute jam / basket full
    if (input.thermalCritical) {
      _faultReason = FaultReason.thermalCritical;
      _enterState(BotState.fault, nowMs);
      return zeroOutput(note: 'thermal_critical');
    }

    if (telem != null && telem.chuteJam) {
      _faultReason = FaultReason.chuteJam;
      _enterState(BotState.fault, nowMs);
      return zeroOutput(note: 'chute_jam');
    }

    if (telem != null &&
        (telem.basketFull || telem.ballCount >= config.basketCapacity)) {
      final poseNow = input.currentPose;
      if (_homePose != null && poseNow != null) {
        final distHome = math.sqrt(
          math.pow(_homePose!.xM - poseNow.xM, 2) +
              math.pow(_homePose!.yM - poseNow.yM, 2),
        );
        if (distHome > 0.60) {
          _returnHomeStartedMs ??= nowMs;
          if ((nowMs - _returnHomeStartedMs!) >= 35000) {
            _returnHomeStartedMs = null;
            _enterState(BotState.basketFull, nowMs);
            return zeroOutput(note: 'basket_full_home_timeout');
          }
          if (_state != BotState.returningHome &&
              _state != BotState.avoidObstacle &&
              _state != BotState.pausedPerson) {
            _enterState(BotState.returningHome, nowMs);
          }
        } else {
          _returnHomeStartedMs = null;
          _enterState(BotState.basketFull, nowMs);
          return zeroOutput(note: 'basket_full_home');
        }
      } else {
        _returnHomeStartedMs = null;
        _enterState(BotState.basketFull, nowMs);
        return zeroOutput(note: 'basket_full');
      }
    }

    // 6. Vision-freshness watchdog (R5): frozen camera/NPU halts immediately
    final vf = input.latestVision;
    final visionAgeMs = vf == null ? 999999 : (nowMs - vf.timestampMs);
    if (vf == null || visionAgeMs > config.visionFreshnessMs) {
      _faultReason = FaultReason.visionStale;
      _enterState(BotState.fault, nowMs);
      return zeroOutput(note: 'vision_stale_${visionAgeMs}ms');
    }

    // Parse & project detections using per-frame IMU attitude (R1)
    final nets = <Detection>[];
    double? closestNetM;
    double? closestPersonM;
    final balls = <ProjectedBall>[];

    for (final d in vf.detections) {
      if (d.cls == DetectionClass.tennisNet && d.confidence >= config.minNetConf) {
        nets.add(d);
        final gp = geometry.projectToGround(d.cx, d.bottom, vf.imu);
        if (gp != null &&
            (closestNetM == null || gp.forwardFromIntakeM < closestNetM)) {
          closestNetM = gp.forwardFromIntakeM;
        }
      } else if (d.cls == DetectionClass.person &&
          d.confidence >= config.minPersonConf) {
        final gp = geometry.projectToGround(d.cx, d.bottom, vf.imu);
        if (gp != null) {
          final dist = gp.distanceFromIntakeM;
          if (closestPersonM == null || dist < closestPersonM) {
            closestPersonM = dist;
          }
        }
      }
    }

    _lastClosestNetM = closestNetM;
    if (closestNetM != null && closestNetM <= config.netAvoidDistM * 1.5) {
      _lastNetSeenMs = nowMs;
    }

    final tofLCm = telem?.tofLeftCm;
    final tofRCm = telem?.tofRightCm;
    final tofBothMaxM = telem?.tofBothMaxM;
    // Close-range flat-fence ToF symmetry (V10-Low v4.3 2× VL53L1X @ X_cad=208, Y=±52, Z=120 mm, ±2° yaw):
    // |tofL - tofR| <= 7 cm and 14 <= max <= 48 cm distinguishes a continuous flat fence from a
    // 90° corner apex or distant wall so deep corner balls are NEVER falsely rejected.
    final flatFenceTof = tofBothMaxM != null &&
        tofLCm != null &&
        tofRCm != null &&
        (tofLCm - tofRCm).abs() <= 7 &&
        math.max(tofLCm, tofRCm) >= 14 &&
        math.max(tofLCm, tofRCm) <= 48;
    for (final d in vf.detections) {
      if (d.cls != DetectionClass.tennisBall ||
          d.confidence < config.minBallConf ||
          d.fromFarStrip) {
        continue;
      }
      if (geometry.isAboveHorizon(d.cx, d.bottom, vf.imu)) continue;
      if (isBallBeyondOrInsideNet(d, nets)) continue;
      final gp = geometry.projectToGround(d.cx, d.bottom, vf.imu);
      if (gp == null || gp.forwardFromIntakeM < -0.10) continue;
      // Optional 2× VL53L1X zero-bump outside-fence rejection:
      // Only reject if BOTH ±6° beams satisfy close-range flat-fence symmetry AND
      // the ball projects >= 18 cm beyond the farther beam.
      if (flatFenceTof &&
          gp.lateralM.abs() <= 0.18 &&
          gp.forwardFromIntakeM > (tofBothMaxM + 0.18)) {
        continue;
      }
      if (netBlacklist.isBlocked(gp, nowMs)) continue;
      balls.add(ProjectedBall(detection: d, ground: gp));
    }

    // 7. Person safety guard (R3): 1-hit slow, 2-of-3 stop, manual resume if < 0.8 m
    final personStatus = personGuard.update(
      closestPersonDistM: closestPersonM,
      slowDistM: config.personSlowDistM,
      stopDistM: config.personStopDistM,
    );

    if (personStatus.shouldStop) {
      _personClearSinceMs = null;
      if (closestPersonM != null &&
          closestPersonM <= config.personManualResumeDistM) {
        _manualResumeRequired = true;
      }
      _enterState(BotState.pausedPerson, nowMs);
      return zeroOutput(note: 'person_stop');
    }

    if (_state == BotState.pausedPerson) {
      if (_manualResumeRequired) {
        return zeroOutput(note: 'person_manual_resume_required');
      }
      if (closestPersonM == null || closestPersonM > config.personStopDistM) {
        _personClearSinceMs ??= nowMs;
        if ((nowMs - _personClearSinceMs!) >=
            (config.personAutoResumeClearSec * 1000).round()) {
          _personClearSinceMs = null;
          _enterState(BotState.scan, nowMs);
        } else {
          return zeroOutput(note: 'person_clearing');
        }
      } else {
        _personClearSinceMs = null;
        return zeroOutput(note: 'person_still_close');
      }
    }

    // 8. Net or physical arm-switch obstacle avoidance (R10 + V8.8 EdgeFSM)
    final netInAvoidBand =
        closestNetM != null && closestNetM <= config.netAvoidDistM;
    final netEmergencyClose =
        closestNetM != null && closestNetM <= config.netStealthMinDistM;
    final leftHitRaw = telem?.leftArmHit ?? false;
    final rightHitRaw = telem?.rightArmHit ?? false;
    final bothHitRaw = leftHitRaw && rightHitRaw;
    // When native V60Brain drives scan/chase, a single-side wing bumper skim is normal
    // wall-hugging handled smoothly inside V60Brain; only dual-arm head-on triggers avoidObstacle.
    final armHit = input.nativeBrainActive ? bothHitRaw : (leftHitRaw || rightHitRaw);

    // Can we safely run Net-Stealth for a valid ball on OUR side of the net?
    // When native V60Brain is active, it owns its own analytic Net CBF + Mode A/B net control.
    final canEnterNetStealth = !input.nativeBrainActive &&
        netInAvoidBand &&
        !netEmergencyClose &&
        !armHit &&
        balls.isNotEmpty &&
        _state != BotState.avoidObstacle &&
        _state != BotState.netStealth &&
        _state != BotState.returningHome;
    final radarCloseAny = telem?.radarClose ?? false;
    final dwellIntakePct = radarCloseAny ? config.netIntakeThrottlePct : 100;

    if (canEnterNetStealth) {
      _netDrawStartedMs = null;
      _enterState(BotState.netStealth, nowMs);
    } else if (armHit && _state != BotState.avoidObstacle) {
      final leftHit = leftHitRaw;
      final rightHit = rightHitRaw;
      final bothHit = bothHitRaw;
      final singleArmHit = leftHit != rightHit;
      _avoidDirSign = leftHit ? 1 : -1;
      _avoidTurnRetries = 0;
      _avoidEnterBallCount = telem?.ballCount;
      _avoidTargetBall = _lastChasedBall;
      // Grazing-wall / 90° corner bumper dwell: if a ball is already in the funnel (<=0.40 m),
      // stop drive on entry (1-tick zero!), then gently creep (+25%) to flex V8.8's soft TPU
      // uniform-52 mm wide skis ~70 mm so corner balls slide under P1 before extended reverse & 120° escape.
      final ballInFunnel = _state == BotState.chase &&
          _lastChasedBall != null &&
          _lastChasedBall!.forwardFromIntakeM <= 0.40;
      // Premature side-wall / shallow-corner scrape (V8.8 physics sim verified):
      // A single bumper (L or R) fires while the chased ball is still > 0.45 m ahead ->
      // reverse, turn away from the wall, then step out perpendicular (`avoid_stepout_fwd`)
      // into open court so the next pass squares up instead of repeat-bumping!
      final prematureSideScrape = _state == BotState.chase &&
          singleArmHit &&
          _lastChasedBall != null &&
          _lastChasedBall!.forwardFromIntakeM > 0.45;
      _avoidDwellSec = ballInFunnel ? config.bumperFunnelDwellSec : 0.0;
      _avoidStepoutEnabled = ballInFunnel || prematureSideScrape;
      _avoidReverseSec = (ballInFunnel || bothHit)
          ? config.edgeEscapeReverseSec
          : config.avoidReverseMaxSec;
      _avoidTurnSec = bothHit ? config.cornerEscapeTurnSec : config.avoidTurnSec;
      _avoidReversePct = (ballInFunnel || bothHit) ? 50 : 35;
      _enterState(BotState.avoidObstacle, nowMs);
      if (ballInFunnel) {
        return _drive(0, 0, dwellIntakePct, dtSec, buildFlags(),
            note: 'bumper_funnel_dwell');
      }
      return zeroOutput(note: bothHit ? 'avoid_corner_enter' : 'avoid_wall_enter');
    } else if (!input.nativeBrainActive &&
        ((netInAvoidBand && (balls.isEmpty || _state == BotState.returningHome) && _state != BotState.netStealth) ||
            (netEmergencyClose && _state != BotState.netStealth)) &&
        _state != BotState.avoidObstacle) {
      if (_lastChasedBall != null) {
        netBlacklist.add(_lastChasedBall!, nowMs);
      }
      _avoidDirSign = -1;
      _avoidDwellSec = 0.0;
      _avoidStepoutEnabled = false;
      _avoidReverseSec = config.avoidReverseMaxSec;
      _avoidTurnSec = config.avoidTurnSec;
      _avoidReversePct = 35;
      _avoidTurnRetries = 0;
      _avoidEnterBallCount = null;
      _avoidTargetBall = null;
      _enterState(BotState.avoidObstacle, nowMs);
      // 1-tick instant zero on entry to kill forward momentum immediately (R10)
      return zeroOutput(note: 'avoid_net_enter');
    }

    // 9. State execution
    final speedCap = personStatus.shouldSlow
        ? config.driveSlowSpeedPct
        : _driveMaxSpeedPct;
    final approachSpd = math.min((_driveMaxSpeedPct * 0.72).round(), speedCap);

    switch (_state) {
      case BotState.avoidObstacle:
        final elapsedSec = (nowMs - _stateEnteredMs) / 1000.0;
        if (elapsedSec < _avoidDwellSec) {
          // Middle window (0.08..0.45 s): gentle compliant-bow creep (+25%) compresses soft TPU bow
          // in 90° corners so P1 hooks the ball; entry & final 0.15 s hold drive=0%, intake throttled under radarClose.
          if (elapsedSec >= 0.08 && elapsedSec < (_avoidDwellSec - 0.15)) {
            final creep = math.min(config.bumperBowCreepPct, speedCap);
            return _drive(creep, creep, dwellIntakePct, dtSec, buildFlags(),
                note: 'bumper_bow_creep');
          }
          return _drive(0, 0, dwellIntakePct, dtSec, buildFlags(),
              note: 'bumper_funnel_dwell');
        }
        final revElapsed = elapsedSec - _avoidDwellSec;
        if (revElapsed < _avoidReverseSec) {
          return _drive(-_avoidReversePct, -_avoidReversePct, 0, dtSec,
              buildFlags(),
              note: 'avoid_reverse');
        } else if (revElapsed < _avoidReverseSec + _avoidTurnSec) {
          // Self-unsticking corner reflex: if either bumper hits mid-turn (15-25° shallow corner),
          // abort jam-turn, add 0.40 s straight reverse, and flip turn direction!
          if (armHit && _avoidTurnRetries < 2) {
            _avoidTurnRetries++;
            _avoidDirSign = -_avoidDirSign;
            _avoidReverseSec = revElapsed + 0.40;
            _avoidTurnSec = config.cornerEscapeTurnSec;
            return _drive(-50, -50, 0, dtSec, buildFlags(),
                note: 'avoid_unstick_reverse');
          }
          final turn = 45 * _avoidDirSign;
          return _drive(turn, -turn, 0, dtSec, buildFlags(), note: 'avoid_turn');
        } else if (_avoidStepoutEnabled &&
            _avoidEnterBallCount != null &&
            telem != null &&
            telem.ballCount <= _avoidEnterBallCount! &&
            !armHit &&
            (telem.tofMinM == null || telem.tofMinM! >= 0.35) &&
            revElapsed < _avoidReverseSec + _avoidTurnSec + 0.50) {
          // Open-court step-out (V8.8 physics sim verified): after a zero-gain angled
          // fence pass or premature single-bumper wall scrape, drive ~0.35 m into open
          // court so the next pass squares up perpendicular instead of repeat-bumping!
          final stepSpd = math.min(55, speedCap);
          return _drive(stepSpd, stepSpd, 0, dtSec, buildFlags(),
              note: 'avoid_stepout_fwd');
        } else {
          // 2-strike fence/corner unreachable-ball blacklist:
          // If chasing a ball visible THROUGH a chain-link fence (or wedged behind a corner post)
          // triggers two bumper hits within 12 s with zero ballCount gain, blacklist that spot!
          if (_avoidTargetBall != null &&
              _avoidEnterBallCount != null &&
              telem != null &&
              telem.ballCount <= _avoidEnterBallCount!) {
            final prevFail = _lastFailedFenceBall;
            final recentFail = (nowMs - _lastFailedFenceMs) <= 12000;
            if (prevFail != null && recentFail) {
              netBlacklist.add(_avoidTargetBall!, nowMs);
              _lastFailedFenceBall = null;
            } else {
              _lastFailedFenceBall = _avoidTargetBall;
              _lastFailedFenceMs = nowMs;
            }
          } else if (_avoidEnterBallCount != null &&
              telem != null &&
              telem.ballCount > _avoidEnterBallCount!) {
            _lastFailedFenceBall = null;
          }
          _avoidStepoutEnabled = false;
          _avoidTargetBall = null;
          _avoidEnterBallCount = null;
          _enterState(BotState.scan, nowMs);
          return zeroOutput(note: 'avoid_done');
        }

      case BotState.netStealth:
        // Phase B: Belt-ON stationary/tiny-reverse draw off flexible net!
        // V10-Low-Fixed: throttle intake_pct = 50 (~180 RPM) to cut billowing-net snag KE by -75%.
        if (_netDrawStartedMs != null) {
          final drawSec = (nowMs - _netDrawStartedMs!) / 1000.0;
          if (drawSec < config.netDrawSec) {
            return _drive(-5, -5, config.netIntakeThrottlePct, dtSec, buildFlags(),
                note: 'net_stealth_draw');
          }
          // Done drawing ball off net -> extended straight reverse away from net!
          _netDrawStartedMs = null;
          _lastChasedBall = null;
          _avoidDirSign = -1;
          _avoidDwellSec = 0.0;
          _avoidStepoutEnabled = false;
          _avoidReverseSec = config.edgeEscapeReverseSec;
          _avoidReversePct = 50;
          _enterState(BotState.avoidObstacle, nowMs);
          return zeroOutput(note: 'net_stealth_escape');
        }
        // Phase A: Slow belt-OFF creep until P1 sits OVER ball (prevents kicking ball under yielding net!)
        if (balls.isEmpty) {
          if (_lastChasedBall != null &&
              _lastChasedBall!.forwardFromIntakeM <= 0.28) {
            _netDrawStartedMs = nowMs;
            return _drive(-5, -5, config.netIntakeThrottlePct, dtSec, buildFlags(),
                note: 'net_stealth_draw');
          }
          _avoidDirSign = -1;
          _avoidDwellSec = 0.0;
          _avoidStepoutEnabled = false;
          _avoidReverseSec = config.edgeEscapeReverseSec;
          _avoidReversePct = 50;
          _enterState(BotState.avoidObstacle, nowMs);
          return zeroOutput(note: 'net_stealth_lost_escape');
        }
        balls.sort((a, b) => a.ground.distanceFromIntakeM
            .compareTo(b.ground.distanceFromIntakeM));
        final netBall = balls.first;
        _lastChasedBall = netBall.ground;
        if (netBall.ground.forwardFromIntakeM <= 0.18 ||
            (closestNetM != null && closestNetM <= config.netStealthMinDistM + 0.04)) {
          _netDrawStartedMs = nowMs;
          return _drive(-5, -5, config.netIntakeThrottlePct, dtSec, buildFlags(),
              note: 'net_stealth_draw');
        }
        final nCap = math.min(config.driveSlowSpeedPct, speedCap);
        final nSteer = (netBall.ground.bearingRad * 55.0).clamp(-22.0, 22.0);
        return _drive(
          (nCap + nSteer).round().clamp(-nCap, nCap),
          (nCap - nSteer).round().clamp(-nCap, nCap),
          0, // BELT OFF during final creep to flexible net!
          dtSec,
          buildFlags(),
          note: 'net_stealth_creep',
        );

      case BotState.returningHome:
        final home = _homePose;
        final poseNow = input.currentPose;
        if (home == null || poseNow == null) {
          _returnHomeStartedMs = null;
          _enterState(BotState.basketFull, nowMs);
          return zeroOutput(note: 'basket_full');
        }
        _returnHomeStartedMs ??= nowMs;
        final totalReturnSec = (nowMs - _returnHomeStartedMs!) / 1000.0;
        final dx = home.xM - poseNow.xM;
        final dy = home.yM - poseNow.yM;
        final distHome = math.sqrt(dx * dx + dy * dy);
        if (distHome <= 0.55 || totalReturnSec >= 35.0) {
          _returnHomeStartedMs = null;
          _radarCloseSinceMs = null;
          _enterState(BotState.basketFull, nowMs);
          return zeroOutput(
            note: distHome <= 0.55 ? 'basket_full_home' : 'basket_full_home_timeout',
          );
        }
        if (radarCloseAny) {
          _radarCloseSinceMs ??= nowMs;
          if ((nowMs - _radarCloseSinceMs!) >= 2500) {
            _radarCloseSinceMs = null;
            _avoidDwellSec = 0.0;
            _avoidReverseSec = config.avoidReverseMaxSec;
            _avoidTurnSec = config.avoidTurnSec;
            _avoidReversePct = 35;
            _avoidDirSign = -_avoidDirSign;
            _enterState(BotState.avoidObstacle, nowMs);
            return _drive(-35, -35, 0, dtSec, buildFlags(),
                note: 'return_home_radar_backout');
          }
        } else {
          _radarCloseSinceMs = null;
        }
        final targetYaw = math.atan2(dy, dx);
        var err = targetYaw - poseNow.thetaRad;
        while (err > math.pi) err -= 2 * math.pi;
        while (err < -math.pi) err += 2 * math.pi;
        final homeCap = math.min(60, speedCap);
        final rCap = radarCloseAny ? math.min(30, homeCap) : homeCap;
        // Turn in place if facing >60 deg away from home, else arc smoothly home with intake OFF
        if (err.abs() > 1.05) {
          final turn = (err.sign * math.min(35, rCap)).round();
          return _drive(-turn, turn, 0, dtSec, buildFlags(), note: 'return_home_turn');
        }
        final steer = (-err * 55.0).clamp(-35.0, 35.0);
        final fwd = (rCap * math.max(0.35, math.cos(err))).round();
        return _drive(
          (fwd + steer).round().clamp(-rCap, rCap),
          (fwd - steer).round().clamp(-rCap, rCap),
          0,
          dtSec,
          buildFlags(),
          note: 'return_home',
        );

      case BotState.blindCoast:
        final elapsedSec = (nowMs - _stateEnteredMs) / 1000.0;
        if (elapsedSec >= config.blindCoastSec) {
          _enterState(BotState.scan, nowMs);
          return zeroOutput(note: 'blind_coast_done');
        }
        final bcRadar = telem?.radarClose ?? false;
        final bcSpd = bcRadar ? math.min(30, approachSpd) : approachSpd;
        final bcIntake = bcRadar ? config.netIntakeThrottlePct : 100;
        return _drive(bcSpd, bcSpd, bcIntake, dtSec, buildFlags(),
            note: bcRadar ? 'blind_coast_radar_stealth' : 'blind_coast');

      case BotState.chase:
        final radarCloseNow = telem?.radarClose ?? false;
        final curBalls = telem?.ballCount ?? _lastBallCount;
        if (curBalls != _lastBallCount) {
          if (curBalls > _lastBallCount) {
            _radarCloseSinceMs = null;
          }
          _lastBallCount = curBalls;
        }
        if (radarCloseNow) {
          _radarCloseSinceMs ??= nowMs;
          if ((nowMs - _radarCloseSinceMs!) >= 2500) {
            _radarCloseSinceMs = null;
            _avoidDwellSec = 0.0;
            _avoidReverseSec = config.avoidReverseMaxSec;
            _avoidTurnSec = config.avoidTurnSec;
            _avoidReversePct = 35;
            _avoidDirSign = -_avoidDirSign;
            _enterState(BotState.avoidObstacle, nowMs);
            return _drive(-35, -35, 0, dtSec, buildFlags(),
                note: 'radar_stall_backout');
          }
        } else {
          _radarCloseSinceMs = null;
        }
        if (balls.isEmpty) {
          // Enter interruptible BLIND_COAST only if ball was close AND no recent net (R10)
          final netRecent = (nowMs - _lastNetSeenMs) < 2000;
          if (_lastChasedBall != null &&
              _lastChasedBall!.forwardFromIntakeM <= config.blindCoastTriggerM &&
              !netRecent) {
            _enterState(BotState.blindCoast, nowMs);
            final bcSpd = radarCloseNow ? math.min(30, approachSpd) : approachSpd;
            final bcIntake = radarCloseNow ? config.netIntakeThrottlePct : 100;
            return _drive(bcSpd, bcSpd, bcIntake, dtSec, buildFlags(),
                note: 'blind_coast_start');
          }
          _lastChasedBall = null;
          _enterState(BotState.scan, nowMs);
          return zeroOutput(note: 'ball_lost');
        }
        return _chaseBestBall(
          balls,
          speedCap,
          approachSpd,
          dtSec,
          buildFlags(),
          tofMinM: telem?.tofMinM,
          closestNetM: closestNetM,
          radarClose: radarCloseNow,
          allowSweepMidpoint: _lastFailedFenceBall == null ||
              (nowMs - _lastFailedFenceMs) >= 8000,
        );

      case BotState.scan:
        if (balls.isNotEmpty) {
          _pendingFarBearingRad = null;
          _enterState(BotState.chase, nowMs);
          return _chaseBestBall(
            balls,
            speedCap,
            approachSpd,
            dtSec,
            buildFlags(),
            tofMinM: telem?.tofMinM,
            closestNetM: closestNetM,
            radarClose: telem?.radarClose ?? false,
            allowSweepMidpoint: _lastFailedFenceBall == null ||
                (nowMs - _lastFailedFenceMs) >= 8000,
          );
        }
        if (vf.farBallBearingRad != null) {
          _pendingFarBearingRad = vf.farBallBearingRad;
          _farHintExpiresMs = nowMs + 900;
        } else if (nowMs > _farHintExpiresMs) {
          _pendingFarBearingRad = null;
        }
        if (input.nativeBrainActive) {
          return _drive(0, 0, 0, dtSec, buildFlags(),
              note: 'native_brain_scan');
        }
        return _runStopAndLookScan(nowMs, speedCap, dtSec, buildFlags());

      default:
        return zeroOutput();
    }
  }

  /// Evaluates sweepable multi-ball corridors fitting inside the robot's intake width
  /// (default ±180 mm safely inside V8.8's ±206 mm / 412 mm wide uniform-52 mm skis).
  /// Aims at the lateral midpoint of the highest-yield cluster so forward movement
  /// funnels 2-4 balls simultaneously in one continuous pass instead of chasing one at a time.
  static SweepTarget selectSweepTarget(
    List<ProjectedBall> balls, {
    double scoopHalfWidthM = 0.180,
    double intakeForwardOffsetM = 0.178,
  }) {
    final sorted = List<ProjectedBall>.from(balls)
      ..sort((a, b) =>
          a.ground.distanceFromIntakeM.compareTo(b.ground.distanceFromIntakeM));
    final nearest = sorted.first;
    final maxWidth = scoopHalfWidthM * 2.0;

    List<ProjectedBall> bestCluster = [nearest];
    double bestScore = -1e9;
    double bestMinLat = nearest.ground.lateralM;
    double bestMaxLat = nearest.ground.lateralM;
    double bestMinFwd = nearest.ground.forwardFromIntakeM;
    double bestMaxFwd = nearest.ground.forwardFromIntakeM;

    for (final anchor in sorted) {
      // Only prefer a slightly farther cluster if its front ball is reasonably near the closest ball
      if (anchor.ground.distanceFromIntakeM >
          nearest.ground.distanceFromIntakeM + 0.85) {
        continue;
      }
      final band = sorted
          .where((b) =>
              b.ground.forwardFromIntakeM >=
                  anchor.ground.forwardFromIntakeM - 0.15 &&
              b.ground.forwardFromIntakeM <=
                  anchor.ground.forwardFromIntakeM + 1.15)
          .toList()
        ..sort((a, b) => a.ground.lateralM.compareTo(b.ground.lateralM));

      // Sliding lateral window of width 2 * scoopHalfWidthM finds exact max-count cluster
      for (int i = 0; i < band.length; i++) {
        final leftEdge = band[i].ground.lateralM;
        final rightLimit = leftEdge + maxWidth;
        final cluster = <ProjectedBall>[];
        double minFwd = 99.0;
        double maxFwd = -99.0;
        for (int j = i; j < band.length; j++) {
          if (band[j].ground.lateralM <= rightLimit + 1e-6) {
            cluster.add(band[j]);
            if (band[j].ground.forwardFromIntakeM < minFwd) {
              minFwd = band[j].ground.forwardFromIntakeM;
            }
            if (band[j].ground.forwardFromIntakeM > maxFwd) {
              maxFwd = band[j].ground.forwardFromIntakeM;
            }
          }
        }
        final spanLat = cluster.last.ground.lateralM - cluster.first.ground.lateralM;
        // Prioritize ball count strongly, with tie-break for closer front ball & tighter centering
        final score = cluster.length * 1.45 - minFwd * 0.65 - spanLat * 0.15;
        if (score > bestScore) {
          bestScore = score;
          bestCluster = cluster;
          bestMinLat = cluster.first.ground.lateralM;
          bestMaxLat = cluster.last.ground.lateralM;
          bestMinFwd = minFwd;
          bestMaxFwd = maxFwd;
        }
      }
    }

    final aimLat = 0.5 * (bestMinLat + bestMaxLat);
    // Weight slightly down-range when balls form a longitudinal row so robot aligns down the line!
    final aimFwd = bestCluster.length >= 2
        ? (0.65 * bestMinFwd + 0.35 * bestMaxFwd)
        : bestMinFwd;
    final aimBearing =
        math.atan2(aimLat, math.max(0.18, aimFwd + intakeForwardOffsetM));

    // Lead ball for blind-coast / funnel-dwell distance tracking
    final leadBall = bestCluster.reduce((a, b) =>
        a.ground.forwardFromIntakeM <= b.ground.forwardFromIntakeM ? a : b);

    return SweepTarget(
      leadBall: leadBall.ground,
      aimForwardM: aimFwd,
      aimLateralM: aimLat,
      aimBearingRad: aimBearing,
      clusterCount: bestCluster.length,
    );
  }

  FsmTickOutput _chaseBestBall(
    List<ProjectedBall> balls,
    int speedCap,
    int approachSpd,
    double dtSec,
    int flags, {
    double? tofMinM,
    double? closestNetM,
    bool radarClose = false,
    bool allowSweepMidpoint = true,
  }) {
    // After a zero-gain bump (e.g. a Ø73 mm steel corner post sitting between 2 balls),
    // disambiguate to single-ball targeting instead of aiming at the post midpoint!
    final sweep = selectSweepTarget(
      balls,
      scoopHalfWidthM: allowSweepMidpoint
          ? math.max(0.12, geometry.pose.funnelHalfWidthM - 0.026)
          : 0.0,
      intakeForwardOffsetM: geometry.pose.intakeForwardOffsetM,
    );
    _lastChasedBall = sweep.leadBall;

    // Optional VL53L1X pre-contact fence/corner braking & non-oracle bottom-gap safety:
    // When ToF sees a fence/wall <= 0.55 m ahead, cap drive to <=35% (soft 0.30 m/s arrival)
    // and hold belt OFF until ball enters the close hook zone (<= 0.22 m) so spinning flaps
    // never rear-slap balls under loose 40 mm bottom-gap chain-link fences!
    // When 24 GHz radar_close is active, engage ESP32-compatible stealth creep (<=30% drive, <=50% intake).
    final tofFenceNear = tofMinM != null && tofMinM <= 0.55;
    var effCap = tofFenceNear ? math.min(35, speedCap) : speedCap;
    if (radarClose) {
      effCap = math.min(30, effCap);
    }
    final steer = (sweep.aimBearingRad * 65.0).clamp(-45.0, 45.0);

    // Smooth proximity slowdown profile matched to belt flap speed (~0.26-0.30 m/s):
    // Far (>=0.75 m): full speed cap; Mid (0.35..0.75 m): linear ramp;
    // Close scoop zone (<=0.35 m): gentle <=42% so balls funnel smoothly instead of bouncing!
    final fwdM = sweep.leadBall.forwardFromIntakeM;
    final scoopSpd = math.min(42, approachSpd);
    final int base;
    if (tofFenceNear || radarClose) {
      base = effCap;
    } else if (fwdM <= 0.35) {
      base = scoopSpd;
    } else if (fwdM < 0.75) {
      final frac = ((fwdM - 0.35) / 0.40).clamp(0.0, 1.0);
      base = (scoopSpd + frac * (effCap - scoopSpd)).round();
    } else {
      base = effCap;
    }

    final left = (base + steer).round().clamp(-effCap, effCap);
    final right = (base - steer).round().clamp(-effCap, effCap);
    // V10-Low-Fixed: within 0.85 m of a detected net (or ToF < 0.50 m near net, or radarClose),
    // throttle roller to 50% (~180 RPM) for -75% billowing-net snag kinetic energy & ESP32 stealth-creep parity.
    final nearNetThrottle = radarClose ||
        (closestNetM != null &&
            (closestNetM <= config.netAvoidDistM ||
                (tofMinM != null && tofMinM < 0.50)));
    final maxIntake = nearNetThrottle ? config.netIntakeThrottlePct : 100;
    final intake = tofFenceNear
        ? (fwdM <= 0.22 ? maxIntake : 0)
        : (fwdM < 1.2 ? maxIntake : 0);

    final note = radarClose
        ? 'chase_radar_stealth'
        : (tofFenceNear
            ? 'chase_tof_fence_slow'
            : (sweep.clusterCount >= 2 ? 'chase_sweep' : 'chase'));
    return _drive(left, right, intake, dtSec, flags, note: note);
  }

  /// Stop-and-look scan (R13): turn briefly, pause 200 ms for blur-free frame,
  /// or steer toward far-strip heading while its 900 ms TTL is active (R2).
  FsmTickOutput _runStopAndLookScan(
    int nowMs,
    int speedCap,
    double dtSec,
    int flags,
  ) {
    // If far-strip spotted a distant ball, steer toward it steadily to explore (R2)
    if (_pendingFarBearingRad != null && nowMs <= _farHintExpiresMs) {
      final bearing = _pendingFarBearingRad!;
      final steer = (bearing * 55.0).clamp(-35.0, 35.0);
      final fwd = math.min((_driveMaxSpeedPct * 0.85).round(), speedCap);
      return _drive(
        (fwd + steer).round().clamp(-speedCap, speedCap),
        (fwd - steer).round().clamp(-speedCap, speedCap),
        0,
        dtSec,
        flags,
        note: 'explore_far_hint',
      );
    }

    final phaseElapsed = (nowMs - _scanPhaseStartMs) / 1000.0;
    if (_scanPausing) {
      if (phaseElapsed >= config.scanStepPauseSec) {
        _scanPausing = false;
        _scanPhaseStartMs = nowMs;
        _scanStepCount++;
        final maxSteps =
            config.scanStepsPerFullRotation * config.scanFullRotationsBeforeEmpty;
        if (_scanStepCount >= maxSteps) {
          _enterState(BotState.pausedUser, nowMs);
          return _drive(0, 0, 0, dtSec, flags,
              note: 'court_clear_after_full_scans');
        }
      }
      return _drive(0, 0, 0, dtSec, flags, note: 'scan_pause_look');
    } else {
      if (phaseElapsed >= config.scanStepTurnSec) {
        _scanPausing = true;
        _scanPhaseStartMs = nowMs;
        return _drive(0, 0, 0, dtSec, flags, note: 'scan_pause_look');
      }
      final turn = math.min(
          math.max(config.scanTurnPct, (_driveMaxSpeedPct * 0.48).round()),
          speedCap);
      return _drive(turn, -turn, 0, dtSec, flags, note: 'scan_step_turn');
    }
  }

  FsmTickOutput _drive(
    int left,
    int right,
    int intake,
    double dtSec,
    int flags, {
    String? note,
  }) {
    var effLeft = left;
    var effRight = right;
    var effIntake = intake;
    // V5.3b Two-Stage Net Braking Guard (0/20 snags across 20 unseen courts):
    // Stage 1 (<=1.38m) pre-brakes linear+yaw; Stage 2 (<=0.85m) enforces slow crawl + zero-swipe yaw cap.
    final netM = _lastClosestNetM;
    if (_isAutonomous(_state) && netM != null && netM <= config.netPreBrakeDistM) {
      final inCrawl = netM <= config.netAvoidDistM;
      final maxLin = inCrawl
          ? config.netCrawlMaxLinearPct.toDouble()
          : config.netPreBrakeMaxLinearPct.toDouble();
      final maxYaw = inCrawl
          ? config.netCrawlMaxYawPct.toDouble()
          : config.netPreBrakeMaxYawPct.toDouble();
      var lin = (effLeft + effRight) * 0.5;
      var yaw = (effLeft - effRight) * 0.5;
      if (lin > maxLin) lin = maxLin;
      if (yaw > maxYaw) yaw = maxYaw;
      if (yaw < -maxYaw) yaw = -maxYaw;
      effLeft = (lin + yaw).round().clamp(-100, 100);
      effRight = (lin - yaw).round().clamp(-100, 100);
      if (effIntake > config.netIntakeThrottlePct) {
        effIntake = config.netIntakeThrottlePct;
      }
      if (netM < 0.55 && yaw.abs() > 14.0) {
        effIntake = 0;
      }
    }
    final cmd = smoother.step(
      targetLeft: effLeft,
      targetRight: effRight,
      targetIntake: effIntake,
      dtSec: dtSec,
      flags: flags,
    );
    return FsmTickOutput(
      state: _state,
      faultReason: _faultReason,
      command: cmd,
      manualResumeRequired: _manualResumeRequired,
      note: note,
    );
  }

  void _enterState(BotState next, int nowMs) {
    if (_state != next) {
      _state = next;
      _stateEnteredMs = nowMs;
      if (next == BotState.scan) {
        _scanStepCount = 0;
        _scanPausing = false;
        _scanPhaseStartMs = nowMs;
      }
    }
  }

  static bool _isAutonomous(BotState s) =>
      s == BotState.scan ||
      s == BotState.chase ||
      s == BotState.netStealth ||
      s == BotState.blindCoast ||
      s == BotState.avoidObstacle ||
      s == BotState.returningHome ||
      s == BotState.pausedPerson;
}
