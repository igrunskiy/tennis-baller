import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

import 'ios_platform_bridge.dart';
import 'settings_store.dart';

/// Abstract BLE transport seam so MockBotTransport runs offline/in tests and
/// a native iOS CoreBluetooth / flutter_blue_plus adapter plugs in cleanly.
abstract class BotTransport {
  bool get isConnected;
  int? get negotiatedProtocolVersion;
  Stream<TelemPacket> get telemetryStream;

  Future<void> connect();
  Future<void> disconnect();

  /// Non-blocking 1-slot latest-wins command write (drops stale queued frames).
  void sendLatestCommand(Uint8List cmdBytes);
  void dispose();
}

/// Offline / bench mock transport that simulates ESP32 telemetry & reset_epoch ack.
class MockBotTransport implements BotTransport {
  final _telemCtrl = StreamController<TelemPacket>.broadcast();
  Timer? _telemTimer;
  bool _connected = false;
  int _seq = 0;
  int _ballCount = 0;
  bool _lastResetEpoch = false;
  bool _estopLatched = false;
  Uint8List? lastSentBytes;

  @override
  bool get isConnected => _connected;

  @override
  int? get negotiatedProtocolVersion =>
      _connected ? BleSpec.protocolVersion : null;

  @override
  Stream<TelemPacket> get telemetryStream => _telemCtrl.stream;

  @override
  Future<void> connect() async {
    _connected = true;
    _telemTimer?.cancel();
    _telemTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!_connected) return;
      var flags = 0;
      if (_estopLatched) flags |= BleSpec.statusEstopLatched;
      if (_lastResetEpoch) flags |= BleSpec.statusResetEpochAck;
      _telemCtrl.add(TelemPacket(
        vbatMv: 11850,
        switchMask: 0,
        ballCount: _ballCount,
        statusFlags: flags,
        seq: (_seq++) & 0xFF,
      ));
    });
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    _telemTimer?.cancel();
  }

  @override
  void sendLatestCommand(Uint8List cmdBytes) {
    if (!_connected) return;
    lastSentBytes = cmdBytes;
    final cmd = CmdPacket.decode(cmdBytes);
    if (cmd.isEstopLatched) _estopLatched = true;
    if (cmd.isEstopClear) _estopLatched = false;
    if (cmd.resetEpochBit != _lastResetEpoch) {
      _lastResetEpoch = cmd.resetEpochBit;
      _ballCount = 0;
    }
  }

  void injectBallCollected() => _ballCount++;

  @override
  void dispose() {
    _telemTimer?.cancel();
    _telemCtrl.close();
  }
}

/// Top-level app controller bridging BotTransport, IosVisionBridge, BallChaseFsm, and FlightRecorder.
class BotController extends ChangeNotifier {
  final BotTransport transport;
  final IosVisionBridge? visionBridge;
  final SettingsStore? settingsStore;
  BallChaseFsm fsm;
  final FlightRecorder recorder;
  final WheelOdometryFusion odometry;
  final NativeTennisBotBrain? nativeBrain;
  final VisionToBrainAdapter brainAdapter;
  final CourtMapTracker courtMap;
  final void Function(String phrase)? onSpeak;

  StreamSubscription<TelemPacket>? _telemSub;
  StreamSubscription<NativeVisionEvent>? _visionSub;
  Timer? _tickTimer;

  TelemPacket? _latestTelem;
  int? _latestTelemMs;
  VisionFrame? _latestVision;
  FsmTickOutput? _lastOutput;
  BrainBridgeOutput? _lastBrainOutput;
  BotState _prevSpokenState = BotState.idle;
  AppSettings _settings;

  int _manualLeft = 0;
  int _manualRight = 0;
  int _manualIntake = 0;
  int _thermalState = 0;
  int? _batteryPct;
  bool _thermalCritical = false;
  bool _visionRunning = false;
  bool _useUltraWide = true;
  String _activeDetector = 'optic_yellow';
  String _activeVisionHint = 'court_test';
  String _yellowPreset = 'normal';
  double _liveHfovDeg = 106.0;
  double _liveVfovDeg = 86.0;
  double _liveInferMs = 0.0;
  double _liveFps = 0.0;
  bool _voiceCoaching = false;
  int _lastCoachSpokenMs = 0;
  final List<String> _sunSoakSamples = <String>[];
  int _lastSunSoakSampleMs = 0;
  bool _sunSoakActive = false;

  BotController({
    BotTransport? transport,
    IosVisionBridge? visionBridge,
    SettingsStore? settingsStore,
    BallChaseFsm? fsm,
    FlightRecorder? recorder,
    WheelOdometryFusion? odometry,
    NativeTennisBotBrain? nativeBrain,
    VisionToBrainAdapter? brainAdapter,
    CourtMapTracker? courtMap,
    this.onSpeak,
  })  : transport = transport ??
            (!kIsWeb && Platform.isIOS ? IosBleTransport() : MockBotTransport()),
        visionBridge = visionBridge ??
            (!kIsWeb && Platform.isIOS ? IosVisionBridge() : null),
        settingsStore = settingsStore,
        _settings = settingsStore?.loadSync() ?? const AppSettings(),
        fsm = fsm ??
            BallChaseFsm(
              pose: (settingsStore?.loadSync() ?? const AppSettings())
                  .toCameraPose(),
              config: FsmConfig(
                basketCapacity:
                    (settingsStore?.loadSync() ?? const AppSettings())
                        .basketCapacity,
                driveMaxSpeedPct:
                    (settingsStore?.loadSync() ?? const AppSettings())
                        .driveMaxSpeedPct,
              ),
            ),
        recorder = recorder ?? FlightRecorder(),
        odometry = odometry ?? WheelOdometryFusion(),
        nativeBrain = nativeBrain ?? NativeTennisBotBrain.tryOpen(),
        brainAdapter = brainAdapter ?? VisionToBrainAdapter(),
        courtMap = courtMap ?? CourtMapTracker() {
    this.nativeBrain?.reset(
          basketCapacity: _settings.basketCapacity,
          parallelNetHug: _settings.useParallelNetHug,
        );
    _telemSub = this.transport.telemetryStream.listen((t) {
      final now = _nowMs();
      final dtS = _latestTelemMs != null ? (now - _latestTelemMs!) / 1000.0 : null;
      _latestTelem = t;
      _latestTelemMs = now;
      final delta = this.odometry.integrateTelem(t, dtS: dtS);
      this.brainAdapter.accumulateOdometry(delta);
      notifyListeners();
    });
    _visionSub = this.visionBridge?.frames().listen((ev) {
      _thermalState = ev.thermalState;
      _batteryPct = ev.batteryPct;
      _thermalCritical = ev.thermalCritical;
      _useUltraWide = (ev.lens == '0.5x');
      _activeDetector = ev.detector;
      _liveHfovDeg = ev.hfovDeg;
      _liveVfovDeg = ev.vfovDeg;
      _liveInferMs = ev.inferMs;
      _liveFps = ev.fps;
      if (_sunSoakActive && (ev.frame.timestampMs - _lastSunSoakSampleMs) >= 60000) {
        _lastSunSoakSampleMs = ev.frame.timestampMs;
        _sunSoakSamples.add(
          '{"t":${ev.frame.timestampMs},"thermal":$_thermalState,"batt":${_batteryPct ?? -1},"pitch":${ev.frame.imu.pitchDownDeg.toStringAsFixed(1)}}',
        );
      }
      // Synchronous FSM tick on every VisionFrame (eliminates 66.7 ms timer lag, R5)
      tickNow(visionOverride: ev.frame);
    });
  }

  bool get isConnected => transport.isConnected;
  int? get negotiatedProtocolVersion => transport.negotiatedProtocolVersion;
  bool get protocolMismatch =>
      negotiatedProtocolVersion != null &&
      negotiatedProtocolVersion != BleSpec.protocolVersion;
  TelemPacket? get latestTelem => _latestTelem;
  bool get hasWheelEncoders => odometry.hasEncoderLock;
  bool get hasWingFlex => _latestTelem?.hasWingFlex ?? false;
  double? get wingLeftDeg => _latestTelem?.wingLeftDeg;
  double? get wingRightDeg => _latestTelem?.wingRightDeg;
  bool get nativeBrainAvailable => nativeBrain != null;
  bool get useParallelNetHug => _settings.useParallelNetHug;
  BrainBridgeOutput? get lastBrainOutput => _lastBrainOutput;
  CourtMapSnapshot get courtMapSnapshot => courtMap.snapshot;
  CourtStartPreset get courtStartPreset => courtMap.preset;
  int get liveCourtLineCount =>
      _lastBrainOutput?.projectedLinesCount ??
      (_latestVision?.courtLines.length ?? 0);
  bool get basketSeenByBrain =>
      brainAdapter.basketKnown || courtMap.snapshot.basket != null;
  double get odometryDistanceM => odometry.totalDistanceM;
  double get odometrySpeedMps => odometry.lastSpeedMps;
  VisionFrame? get latestVision => _latestVision;
  FsmTickOutput? get lastOutput => _lastOutput;
  AppSettings get settings => _settings;
  MotorPolarity get polarity => _settings.polarity;
  int get driveMaxSpeedPct => _settings.driveMaxSpeedPct;
  int get manualIntake => _manualIntake;
  int get thermalState => _thermalState;
  int? get batteryPct => _batteryPct;
  bool get visionRunning => _visionRunning;
  bool get useUltraWide => _useUltraWide;
  String get activeDetector => _activeDetector;
  String get activeVisionHint => _activeVisionHint;
  String get yellowPreset => _yellowPreset;
  double get liveHfovDeg => _liveHfovDeg;
  double get liveVfovDeg => _liveVfovDeg;
  double get liveInferMs => _liveInferMs;
  double get liveFps => _liveFps;
  bool get voiceCoaching => _voiceCoaching;
  bool get sunSoakActive => _sunSoakActive;
  int get sunSoakSampleCount => _sunSoakSamples.length;
  String exportSunSoakJsonl() => _sunSoakSamples.join('\n');

  CameraPose get activeCameraPose => _settings.toCameraPose(
        hfovDeg: _liveHfovDeg,
        vfovDeg: _liveVfovDeg,
      );

  void cycleHardwareProfile() {
    final next = _settings.hardwareProfile.next;
    _settings = _settings.copyWith(
      hardwareProfile: next,
      mountHeightM: next.defaultMountHeightM,
      basketCapacity: next.defaultBasketCapacity,
    );
    fsm = BallChaseFsm(
      pose: _settings.toCameraPose(),
      config: FsmConfig(
        basketCapacity: _settings.basketCapacity,
        driveMaxSpeedPct: _settings.driveMaxSpeedPct,
      ),
    );
    settingsStore?.saveSync(_settings);
    notifyListeners();
  }

  Future<void> toggleStandaloneVision() async {
    if (_visionRunning) {
      await visionBridge?.stop();
      _visionRunning = false;
    } else {
      await visionBridge?.start();
      _visionRunning = true;
      _pushVisionHint('court_test');
    }
    notifyListeners();
  }

  Future<void> toggleLens() async {
    _useUltraWide = !_useUltraWide;
    _liveHfovDeg = _useUltraWide ? 106.0 : 68.0;
    _liveVfovDeg = _useUltraWide ? 86.0 : 54.0;
    await visionBridge?.setLens(ultraWide: _useUltraWide);
    notifyListeners();
  }

  Future<void> cycleYellowPreset() async {
    const order = ['normal', 'sun', 'shade'];
    _yellowPreset = order[(order.indexOf(_yellowPreset) + 1) % order.length];
    await visionBridge?.setYellowPreset(_yellowPreset);
    notifyListeners();
  }

  void toggleVoiceCoaching() {
    _voiceCoaching = !_voiceCoaching;
    notifyListeners();
  }

  /// Speaks hands-free directional coaching when holding phone at V8.8 (0.439 m) robot height.
  void maybeSpeakCoaching(String cue) {
    if (!_voiceCoaching) return;
    final now = _nowMs();
    if (now - _lastCoachSpokenMs < 1600) return;
    _lastCoachSpokenMs = now;
    onSpeak?.call(cue);
    visionBridge?.speak(cue);
  }

  Future<void> setDetectorMode(String mode) async {
    _activeDetector = mode == 'optic_yellow' ? 'optic_yellow' : 'auto';
    await visionBridge?.setDetectorMode(mode);
    notifyListeners();
  }

  /// Injects a test VisionFrame (for offline/desktop interactive Court Vision testing).
  void injectTestVisionFrame(VisionFrame frame) {
    _latestVision = frame;
    courtMap.updateFromVision(
      frame: frame,
      pose: activeCameraPose,
    );
    notifyListeners();
  }

  /// Clears seen-court cells, walk trail, and mapped balls, snapping pose to [preset].
  void resetCourtMap({CourtStartPreset? preset}) {
    courtMap.reset(preset: preset);
    notifyListeners();
  }

  /// Cycles handheld starting spot (Bench -> Baseline -> Center T) and resets map.
  void cycleCourtStartPreset() {
    courtMap.reset(preset: courtMap.preset.next);
    notifyListeners();
  }

  void toggleSunSoakLog() {
    _sunSoakActive = !_sunSoakActive;
    if (_sunSoakActive) {
      _lastSunSoakSampleMs = 0; // record immediately on next frame
    }
    notifyListeners();
  }

  Future<String?> captureFullResSnapshot({String tag = 'e1_court'}) async {
    return visionBridge?.captureSnapshot(tag);
  }

  ImuAttitude get currentImu =>
      _latestVision?.imu ??
      ImuAttitude(pitchDownDeg: _settings.nominalPitchDownDeg);
  bool get tiltWithinTolerance => currentImu.isWithinTolerance(activeCameraPose);

  int _nowMs() => DateTime.now().millisecondsSinceEpoch;

  Future<void> toggleConnection() async {
    if (transport.isConnected) {
      _tickTimer?.cancel();
      if (!_visionRunning) await visionBridge?.stop();
      await transport.disconnect();
    } else {
      await transport.connect();
      await visionBridge?.start();
      _visionRunning = true;
      _startLoop();
    }
    notifyListeners();
  }

  void _startLoop() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 67), (_) {
      tickNow();
    });
  }

  /// Runs one FSM tick and transmits latest-wins CMD over BLE.
  void tickNow({VisionFrame? visionOverride}) {
    final now = _nowMs();
    if (visionOverride != null) {
      _latestVision = visionOverride;
    } else if (fsm.state == BotState.scan || fsm.state == BotState.chase) {
      // Until native Core ML vision plugin is connected (Gate 2), supply an
      // empty heartbeat frame only in mock mode so bench UI stays interactive.
      if (transport is MockBotTransport) {
        _latestVision = VisionFrame(
          seq: now ~/ 67,
          timestampMs: now,
          imu: currentImu,
          detections: const [],
        );
      }
    }

    final input = FsmTickInput(
      nowMs: now,
      bleConnected: transport.isConnected,
      latestTelem: _latestTelem,
      latestTelemMs: _latestTelemMs,
      latestVision: _latestVision,
      thermalCritical: _thermalCritical,
      currentPose: odometry.hasEncoderLock ? odometry.pose : null,
      manualLeftPct: _manualLeft,
      manualRightPct: _manualRight,
      manualIntakePct: _manualIntake,
    );

    final out = fsm.tick(input);
    _lastOutput = out;
    recorder.record(input, out);
    _announceIfNeeded(out);
    _syncVisionHint(out);

    // Safety-first handoff: BallChaseFsm always owns E-Stop, BLE watchdog, battery,
    // thermal critical, manual mode, basket-full, and PersonGuard stop/slow gates.
    // When actively collecting with zero safety faults, step the C++17 V7.3b native brain.
    CmdPacket activeCmd = out.command;
    final brain = nativeBrain;
    final isAutoCollecting = out.state == BotState.scan ||
        out.state == BotState.chase ||
        out.state == BotState.netStealth ||
        out.state == BotState.blindCoast ||
        out.state == BotState.avoidObstacle;
    if (brain != null && isAutoCollecting) {
      var speedCapPct = _settings.driveMaxSpeedPct;
      // Honor PersonGuard slow-zone cap if any person is within slow distance
      final vision = _latestVision;
      if (vision != null) {
        final geom = CourtGeometry(activeCameraPose);
        for (final d in vision.detections) {
          if (d.cls == DetectionClass.person &&
              d.confidence >= fsm.config.minPersonConf) {
            final gp = geom.projectToGround(d.cx, d.bottom, vision.imu);
            if (gp != null &&
                gp.distanceFromIntakeM <= fsm.config.personSlowDistM) {
              if (fsm.config.driveSlowSpeedPct < speedCapPct) {
                speedCapPct = fsm.config.driveSlowSpeedPct;
              }
            }
          }
        }
      }
      final brainOut = brainAdapter.step(
        brain: brain,
        nowMs: now,
        pose: activeCameraPose,
        vision: _latestVision,
        telem: _latestTelem,
        driveMaxSpeedPct: speedCapPct,
        autoUnjamEn: true,
        resetEpochBit: out.command.resetEpochBit,
      );
      _lastBrainOutput = brainOut;
      activeCmd = brainOut.command;
    }

    // Update live top-down seen-court & persistent ball map on every fresh vision frame
    if (visionOverride != null) {
      courtMap.updateFromVision(
        frame: visionOverride,
        pose: activeCameraPose,
        brainSnap: isAutoCollecting ? _lastBrainOutput?.snapshot : null,
      );
    }

    final calibrated = _settings.polarity.apply(activeCmd);
    transport.sendLatestCommand(calibrated.encode());
    notifyListeners();
  }

  /// Maps current FSM state + sub-phase note to the native iOS inference scheduler hint.
  /// Only calls the platform channel when the hint actually changes (zero channel spam).
  static String visionHintFor(
    FsmTickOutput out, {
    required bool bleConnected,
  }) {
    switch (out.state) {
      case BotState.chase:
      case BotState.returningHome:
        return 'chase';
      case BotState.scan:
        if (out.note == 'scan_pause_look') return 'scan_pause';
        if (out.note == 'explore_far_hint') return 'chase';
        return 'scan_turn';
      case BotState.pausedPerson:
        return 'person_alert';
      case BotState.netStealth:
      case BotState.blindCoast:
      case BotState.avoidObstacle:
        return 'avoid';
      case BotState.idle:
      case BotState.pausedUser:
      case BotState.basketFull:
      case BotState.fault:
      case BotState.manual:
        return bleConnected ? 'idle' : 'court_test';
    }
  }

  void _syncVisionHint(FsmTickOutput out) {
    _pushVisionHint(visionHintFor(out, bleConnected: transport.isConnected));
  }

  void _pushVisionHint(String hint) {
    if (_activeVisionHint == hint) return;
    _activeVisionHint = hint;
    visionBridge?.setVisionHint(hint);
  }

  void _announceIfNeeded(FsmTickOutput out) {
    if (out.state == _prevSpokenState) return;
    _prevSpokenState = out.state;
    String? phrase;
    switch (out.state) {
      case BotState.returningHome:
        phrase = 'Basket full, returning home';
      case BotState.basketFull:
        phrase = out.note == 'basket_full_home'
            ? 'Basket full, returned home'
            : 'Basket full';
      case BotState.pausedPerson:
        phrase = 'Person detected';
      case BotState.fault:
        switch (out.faultReason) {
          case FaultReason.lowBattery:
            phrase = 'Battery low';
          case FaultReason.visionStale:
            phrase = 'Camera stalled';
          case FaultReason.thermalCritical:
            phrase = 'Phone too hot';
          case FaultReason.estopLatched:
            phrase = 'Emergency stop';
          default:
            phrase = 'Robot fault';
        }
      default:
        break;
    }
    if (phrase != null) {
      onSpeak?.call(phrase);
      visionBridge?.speak(phrase);
    }
  }

  /// 1-tap Set Home: saves current odometry pose as the baseline/hopper return point.
  void setHomeHere() {
    fsm.setHomePose(odometry.pose);
    final now = _nowMs();
    brainAdapter.reset(nowMs: now);
    nativeBrain?.reset(
      basketCapacity: _settings.basketCapacity,
      parallelNetHug: _settings.useParallelNetHug,
    );
    onSpeak?.call('Home baseline set');
    visionBridge?.speak('Home baseline set');
    notifyListeners();
  }

  void startAuto() {
    if (protocolMismatch) return;
    final now = _nowMs();
    if (fsm.homePose == null) {
      fsm.setHomePose(odometry.pose);
    }
    brainAdapter.reset(nowMs: now);
    nativeBrain?.reset(
      basketCapacity: _settings.basketCapacity,
      parallelNetHug: _settings.useParallelNetHug,
    );
    fsm.startAutonomous(now);
    tickNow();
  }

  void pauseAuto() {
    fsm.pauseUser(_nowMs());
    tickNow();
  }

  void enterManual() {
    fsm.enterManual(_nowMs());
    tickNow();
  }

  void setManualDrive(int left, int right) {
    _manualLeft = left;
    _manualRight = right;
    if (fsm.state != BotState.manual) fsm.enterManual(_nowMs());
    tickNow();
  }

  void setManualIntake(int pct) {
    _manualIntake = pct;
    notifyListeners();
  }

  void triggerEstop() {
    _manualLeft = 0;
    _manualRight = 0;
    _manualIntake = 0;
    fsm.triggerEstop(_nowMs());
    tickNow();
  }

  void clearEstop() {
    fsm.clearEstop(_nowMs());
    tickNow();
  }

  void requestBallCountReset() {
    fsm.requestBallCountReset();
    tickNow();
  }

  void setPolarity({bool? invertLeft, bool? invertRight, bool? invertIntake}) {
    _settings = _settings.copyWith(
      polarity: MotorPolarity(
        invertLeft: invertLeft ?? _settings.polarity.invertLeft,
        invertRight: invertRight ?? _settings.polarity.invertRight,
        invertIntake: invertIntake ?? _settings.polarity.invertIntake,
      ),
    );
    settingsStore?.saveSync(_settings);
    notifyListeners();
  }

  /// Adjusts runtime drive speed cap (30..100%), persisted across restarts.
  void setDriveMaxSpeedPct(int pct) {
    final clamped = pct.clamp(30, 100);
    _settings = _settings.copyWith(driveMaxSpeedPct: clamped);
    fsm.setDriveMaxSpeedPct(clamped);
    settingsStore?.saveSync(_settings);
    notifyListeners();
  }

  void cycleDriveSpeed() {
    final cur = _settings.driveMaxSpeedPct;
    final next = cur < 75 ? 80 : (cur < 95 ? 100 : 50);
    setDriveMaxSpeedPct(next);
  }

  /// Switches E1 camera mount preset (e.g. V8.8 Upright 0.439m/15deg vs Compact 0.30m/21deg).
  void setMountPreset({required double heightM, required double pitchDownDeg}) {
    _settings = _settings.copyWith(
      mountHeightM: heightM,
      nominalPitchDownDeg: pitchDownDeg,
    );
    fsm = BallChaseFsm(
      pose: _settings.toCameraPose(),
      config: FsmConfig(
        basketCapacity: _settings.basketCapacity,
        driveMaxSpeedPct: _settings.driveMaxSpeedPct,
      ),
    );
    settingsStore?.saveSync(_settings);
    notifyListeners();
  }

  /// Toggles between Mode B (smooth parallel net hug) and Mode A (straight-in/out stabs).
  void setParallelNetHug(bool enabled) {
    _settings = _settings.copyWith(useParallelNetHug: enabled);
    brainAdapter.reset(nowMs: _nowMs());
    nativeBrain?.reset(
      basketCapacity: _settings.basketCapacity,
      parallelNetHug: enabled,
    );
    settingsStore?.saveSync(_settings);
    notifyListeners();
  }

  void toggleNetMode() => setParallelNetHug(!_settings.useParallelNetHug);

  String exportFlightLogJsonl() => recorder.toJsonl();

  @override
  void dispose() {
    _tickTimer?.cancel();
    _telemSub?.cancel();
    _visionSub?.cancel();
    nativeBrain?.dispose();
    transport.dispose();
    super.dispose();
  }
}
