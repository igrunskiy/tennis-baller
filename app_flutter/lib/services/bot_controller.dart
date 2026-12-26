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
  Stream<LaunchTelem> get launchTelemStream => const Stream<LaunchTelem>.empty();

  Future<void> connect();
  Future<void> disconnect();

  /// Non-blocking 1-slot latest-wins command write (drops stale queued frames).
  void sendLatestCommand(Uint8List cmdBytes);

  /// Non-blocking 1-slot latest-wins BallBoy LAUNCH_CMD write (4-byte XOR-checksummed).
  void sendLaunchCmd(Uint8List cmdBytes) {}

  void dispose();
}

/// Offline / bench mock transport that simulates ESP32 telemetry & reset_epoch ack.
class MockBotTransport implements BotTransport {
  final _telemCtrl = StreamController<TelemPacket>.broadcast();
  final _launchTelemCtrl = StreamController<LaunchTelem>.broadcast();
  Timer? _telemTimer;
  bool _connected = false;
  int _seq = 0;
  int _ballCount = 0;
  bool _lastResetEpoch = false;
  bool _estopLatched = false;
  Uint8List? lastSentBytes;
  Uint8List? lastSentLaunchBytes;
  final List<Uint8List> sentLaunchCmdBytes = <Uint8List>[];

  @override
  bool get isConnected => _connected;

  @override
  int? get negotiatedProtocolVersion =>
      _connected ? BleSpec.protocolVersion : null;

  @override
  Stream<TelemPacket> get telemetryStream => _telemCtrl.stream;

  @override
  Stream<LaunchTelem> get launchTelemStream => _launchTelemCtrl.stream;

  void _emitTelem() {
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
  }

  @override
  Future<void> connect() async {
    _connected = true;
    _emitTelem();
    _telemTimer?.cancel();
    _telemTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      _emitTelem();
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

  @override
  void sendLaunchCmd(Uint8List cmdBytes) {
    if (!_connected) return;
    final copy = Uint8List.fromList(cmdBytes);
    lastSentLaunchBytes = copy;
    sentLaunchCmdBytes.add(copy);
  }

  /// Injects raw 6-byte `LAUNCH_TELEM` wire bytes as received over BLE notify.
  void injectLaunchTelemBytes(Uint8List bytes) {
    final parsed = LaunchTelem.decode(bytes);
    if (parsed != null) {
      _launchTelemCtrl.add(parsed);
    }
  }

  /// Injects a decoded [LaunchTelem] directly onto [launchTelemStream].
  void injectLaunchTelem(LaunchTelem telem) {
    _launchTelemCtrl.add(telem);
  }

  void injectBallCollected() => _ballCount++;

  @override
  void dispose() {
    _telemTimer?.cancel();
    _telemCtrl.close();
    _launchTelemCtrl.close();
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
  final HardExampleMonitor hardExamples;
  final void Function(String phrase)? onSpeak;

  StreamSubscription<TelemPacket>? _telemSub;
  StreamSubscription<LaunchTelem>? _launchTelemSub;
  StreamSubscription<NativeVisionEvent>? _visionSub;
  Timer? _tickTimer;

  Uint8List? _activeLaunchCmdBytes;
  int? _activeLaunchFeedSeq;
  bool _activeLaunchIsArmed = false;
  bool _activeLaunchIsIntake = false;
  int _activeLaunchExpiresMs = 0;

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
  String _yellowPreset = 'auto';
  double _liveHfovDeg = 106.0;
  double _liveVfovDeg = 86.0;
  double _liveInferMs = 0.0;
  double _liveFps = 0.0;
  bool _voiceCoaching = false;
  int _lastCoachSpokenMs = 0;
  bool _arRecording = false;
  bool _spokeNeedOperatorPose = false;
  ({double xM, double yM, double thetaRad})? _operatorDraftPose;
  String? _lastHardExampleReason;
  double? _lastVisionGyroYawRad;
  double _pendingGyroDthRad = 0.0;
  bool _hasPendingGyroDth = false;
  final List<String> _sunSoakSamples = <String>[];
  int _lastSunSoakSampleMs = 0;
  bool _sunSoakActive = false;

  static double _wrapAngleRad(double rad) {
    if (!rad.isFinite) return 0.0;
    const twoPi = 2.0 * 3.1415926535897932;
    var a = rad.remainder(twoPi);
    if (a > 3.1415926535897932) a -= twoPi;
    if (a < -3.1415926535897932) a += twoPi;
    return a;
  }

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
    HardExampleMonitor? hardExamples,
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
        courtMap = courtMap ?? CourtMapTracker(),
        hardExamples = hardExamples ?? HardExampleMonitor() {
    this.nativeBrain?.reset(
          basketCapacity: _settings.basketCapacity,
          parallelNetHug: _settings.useParallelNetHug,
        );
    _telemSub = this.transport.telemetryStream.listen((t) {
      final now = _nowMs();
      final dtS = _latestTelemMs != null ? (now - _latestTelemMs!) / 1000.0 : null;
      _latestTelem = t;
      _latestTelemMs = now;
      final double? gyroDth = _hasPendingGyroDth ? _pendingGyroDthRad : null;
      _pendingGyroDthRad = 0.0;
      _hasPendingGyroDth = false;
      final delta =
          this.odometry.integrateTelem(t, dtS: dtS, gyroDthRad: gyroDth);
      this.brainAdapter.accumulateOdometry(delta);
      notifyListeners();
    });
    _launchTelemSub = this.transport.launchTelemStream.listen((lt) {
      if (lt.jam || lt.limp11v1) {
        _clearActiveLaunchCmd();
      } else if (_activeLaunchIsArmed &&
          lt.exitOk &&
          lt.lastFeedSeqAck == _activeLaunchFeedSeq) {
        _clearActiveLaunchCmd();
      } else if (_activeLaunchIsIntake &&
          lt.ballCount >= _ballBoyMagazineCapacity) {
        _clearActiveLaunchCmd();
      }
    });
    _visionSub = this.visionBridge?.frames().listen(
      (ev) {
        _thermalState = ev.thermalState;
        _batteryPct = ev.batteryPct;
        _thermalCritical = ev.thermalCritical;
        _useUltraWide = (ev.lens == '0.5x');
        _activeDetector = ev.detector;
        _liveHfovDeg = ev.hfovDeg;
        _liveVfovDeg = ev.vfovDeg;
        _liveInferMs = ev.inferMs;
        _liveFps = ev.fps;
        final yaw = ev.frame.yawRad;
        if (yaw != null && yaw.isFinite) {
          if (_lastVisionGyroYawRad != null) {
            _pendingGyroDthRad += _wrapAngleRad(yaw - _lastVisionGyroYawRad!);
            _hasPendingGyroDth = true;
          }
          _lastVisionGyroYawRad = yaw;
        }
        if (_sunSoakActive &&
            (ev.frame.timestampMs - _lastSunSoakSampleMs) >= 60000) {
          _lastSunSoakSampleMs = ev.frame.timestampMs;
          _sunSoakSamples.add(
            '{"t":${ev.frame.timestampMs},"thermal":$_thermalState,"batt":${_batteryPct ?? -1},"pitch":${ev.frame.imu.pitchDownDeg.toStringAsFixed(1)}}',
          );
        }
        // Synchronous FSM tick on every VisionFrame (eliminates 66.7 ms timer lag, R5)
        tickNow(visionOverride: ev.frame);
      },
      onError: (_) {
        // Keep subscription resilient; stale vision watchdog handles dropped frames safely.
      },
    );
  }

  int _ballBoyMagazineCapacity = BallBoyProto.magazineCapacity;

  bool get isConnected => transport.isConnected;
  int? get negotiatedProtocolVersion => transport.negotiatedProtocolVersion;
  bool get protocolMismatch =>
      negotiatedProtocolVersion != null &&
      negotiatedProtocolVersion != BleSpec.protocolVersion;
  TelemPacket? get latestTelem => _latestTelem;
  Stream<LaunchTelem> get launchTelemStream => transport.launchTelemStream;
  int get ballBoyMagazineCapacity => _ballBoyMagazineCapacity;

  void setBallBoyMagazineCapacity(int capacity) {
    final clamped = capacity.clamp(1, BallBoyProto.magazineCapacity);
    if (_ballBoyMagazineCapacity == clamped) return;
    _ballBoyMagazineCapacity = clamped;
    notifyListeners();
  }

  void _clearActiveLaunchCmd() {
    _activeLaunchCmdBytes = null;
    _activeLaunchFeedSeq = null;
    _activeLaunchIsArmed = false;
    _activeLaunchIsIntake = false;
    _activeLaunchExpiresMs = 0;
  }

  /// Sends a 4-byte XOR-checksummed BallBoy `LAUNCH_CMD` over BLE and refreshes
  /// active armed/intake commands at 15 Hz on the controller tick loop so the
  /// ESP32 250 ms launcher watchdog stays satisfied through the 700 ms arm dwell.
  void sendLaunchCmd(Uint8List cmdBytes) {
    final parsed = LaunchCmd.decode(cmdBytes);
    if (parsed == null || (!parsed.armed && !parsed.intakePull)) {
      _clearActiveLaunchCmd();
    } else {
      final now = _nowMs();
      _activeLaunchCmdBytes = Uint8List.fromList(cmdBytes);
      _activeLaunchFeedSeq = parsed.feedSeq;
      _activeLaunchIsArmed = parsed.armed;
      _activeLaunchIsIntake = parsed.intakePull && !parsed.armed;
      _activeLaunchExpiresMs = now + (parsed.armed ? 2800 : 12000);
    }
    transport.sendLaunchCmd(cmdBytes);
  }
  bool get hasWheelEncoders => odometry.hasEncoderLock;
  bool get hasWingFlex => _latestTelem?.hasWingFlex ?? false;
  double? get wingLeftDeg => _latestTelem?.wingLeftDeg;
  bool get autoCaptureHardExamples => hardExamples.enabled;
  int get hardExampleCount => hardExamples.captureCount;
  String? get lastHardExampleReason => _lastHardExampleReason;

  void toggleAutoCaptureHardExamples() {
    hardExamples.enabled = !hardExamples.enabled;
    notifyListeners();
  }

  void resetHardExampleCount() {
    hardExamples.reset();
    _lastHardExampleReason = null;
    notifyListeners();
  }
  double? get wingRightDeg => _latestTelem?.wingRightDeg;
  bool get nativeBrainAvailable => nativeBrain != null;
  bool get useParallelNetHug => _settings.useParallelNetHug;
  BrainBridgeOutput? get lastBrainOutput => _lastBrainOutput;
  bool get isSelfLocalizing => _lastBrainOutput?.step.isLocalizing ?? false;
  bool get needsOperatorPose =>
      _lastBrainOutput?.step.needsOperatorPose ?? false;
  ({double xM, double yM, double thetaRad}) get operatorDraftPose {
    final snap = courtMap.snapshot;
    return _operatorDraftPose ??
        (xM: snap.xM, yM: snap.yM, thetaRad: snap.thetaRad);
  }
  CourtMapSnapshot get courtMapSnapshot => courtMap.snapshot;
  CourtStartPreset get courtStartPreset => courtMap.preset;
  int get liveCourtLineCount =>
      _lastBrainOutput?.projectedLinesCount ??
      (_latestVision?.courtLines.length ?? 0);
  int get livePaintedLineCount =>
      _latestVision?.courtLines.where((l) => l.cls == 0).length ?? 0;
  int get liveFenceCount =>
      _latestVision?.courtLines.where((l) => l.cls == 1).length ?? 0;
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
  bool get arRecording => _arRecording;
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

  void _rebuildFsmPreservingSafety() {
    final wasEstop = fsm.faultReason == FaultReason.estopLatched;
    final savedHome = fsm.homePose;
    final nextFsm = BallChaseFsm(
      pose: activeCameraPose,
      config: FsmConfig(
        basketCapacity: _settings.basketCapacity,
        driveMaxSpeedPct: _settings.driveMaxSpeedPct,
      ),
    );
    if (savedHome != null) nextFsm.setHomePose(savedHome);
    if (wasEstop) nextFsm.triggerEstop(_nowMs());
    fsm = nextFsm;
    nativeBrain?.reset(
      basketCapacity: _settings.basketCapacity,
      parallelNetHug: _settings.useParallelNetHug,
    );
  }

  void cycleHardwareProfile() {
    final next = _settings.hardwareProfile.next;
    _settings = _settings.copyWith(
      hardwareProfile: next,
      mountHeightM: next.defaultMountHeightM,
      nominalPitchDownDeg: next.defaultPitchDownDeg,
      basketCapacity: next.defaultBasketCapacity,
    );
    _rebuildFsmPreservingSafety();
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

  /// Starts or stops ReplayKit AR clip recording (video + live AR overlays + court map).
  /// Returns a human-readable status message on stop or error, or null when recording starts.
  Future<String?> toggleArRecording() async {
    final bridge = visionBridge;
    if (bridge == null) {
      return 'AR video recording requires live iPhone';
    }
    try {
      if (!_arRecording) {
        final ok = await bridge.startArRecording();
        _arRecording = ok;
        notifyListeners();
        return ok ? null : 'Could not start AR recording';
      } else {
        final res = await bridge.stopArRecording();
        _arRecording = false;
        notifyListeners();
        if (res.file == null) return 'AR recording stopped';
        return res.savedToPhotos
            ? 'Saved AR clip to Photos & Files (${res.file})'
            : 'Saved AR clip to Files/recordings/${res.file}';
      }
    } catch (_) {
      _arRecording = false;
      notifyListeners();
      return 'AR recording unavailable or canceled';
    }
  }

  Future<void> setLens({required bool ultraWide}) async {
    _useUltraWide = ultraWide;
    _liveHfovDeg = _useUltraWide ? 106.0 : 70.0;
    _liveVfovDeg = _useUltraWide ? 89.7 : 55.4;
    await visionBridge?.setLens(ultraWide: _useUltraWide);
    notifyListeners();
  }

  Future<void> toggleLens() => setLens(ultraWide: !_useUltraWide);

  Future<void> setYellowPreset(String preset) async {
    _yellowPreset = preset;
    await visionBridge?.setYellowPreset(_yellowPreset);
    notifyListeners();
  }

  Future<void> cycleYellowPreset() async {
    const order = ['auto', 'normal', 'sun', 'shade'];
    final idx = order.indexOf(_yellowPreset);
    final next = order[(idx < 0 ? 0 : idx + 1) % order.length];
    await setYellowPreset(next);
  }

  /// Applies canonical OP-COURT POCKET Rev 7.2 horizontal 12° Dual-Wide camera profile:
  /// - Mount height = 0.2891 m, pitch down = 12.0°, court-adaptive 'auto' yellow preset
  /// - State-coupled lens: 1x wide while parked/aiming, 0.5x ultra-wide while driving/scooping
  /// - Cadence: 3 Hz parked_watch vs 15 Hz chase
  Future<void> applyBallBoyCameraProfile({required bool driving}) async {
    setMountPreset(
      heightM: BallBoyProto.cameraLensZM,
      pitchDownDeg: BallBoyProto.cameraPitchDownDeg,
    );
    await setYellowPreset('auto');
    await setLens(ultraWide: driving);
    final hint = driving ? 'chase' : 'parked_watch';
    _activeVisionHint = hint;
    await visionBridge?.setVisionHint(hint);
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
      _clearActiveLaunchCmd();
      await transport.disconnect();
      tickNow(); // immediately transitions FSM to bleConnected: false
      if (_visionRunning) {
        await visionBridge?.stop();
        _visionRunning = false;
      }
    } else {
      await transport.connect();
      if (transport.isConnected) {
        await visionBridge?.start();
        _visionRunning = true;
        _startLoop();
      }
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
      nativeBrainActive: nativeBrain != null,
      manualLeftPct: _manualLeft,
      manualRightPct: _manualRight,
      manualIntakePct: _manualIntake,
    );

    final out = fsm.tick(input);

    // Safety-first handoff: BallChaseFsm always owns E-Stop, BLE watchdog, battery,
    // thermal critical, manual mode, basket-full, avoidObstacle/netStealth emergency
    // maneuvers, and PersonGuard stop/slow gates.
    // Only step the C++17 V7.3b native brain during active scan/chase collection.
    CmdPacket activeCmd = out.command;
    final brain = nativeBrain;
    final brainOwnsDrive = brain != null &&
        (out.state == BotState.scan || out.state == BotState.chase);
    if (brainOwnsDrive) {
      var speedCapPct = _settings.driveMaxSpeedPct;
      var personSlow = false;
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
              personSlow = true;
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
        maxIntakePct: personSlow ? 40 : 100,
        autoUnjamEn: true,
        resetEpochBit: out.command.resetEpochBit,
      );
      _lastBrainOutput = brainOut;
      if (brainOut.step.needsOperatorPose) {
        // Hard belt-and-suspenders halt: never move until human operator sets starting pose!
        activeCmd = CmdPacket.stop(
          autoUnjamEn: true,
          resetEpochBit: out.command.resetEpochBit,
        );
        if (!_spokeNeedOperatorPose) {
          _spokeNeedOperatorPose = true;
          const msg =
              'Cannot find court position. Please set starting spot on the map.';
          onSpeak?.call(msg);
          visionBridge?.speak(msg);
        }
      } else {
        _spokeNeedOperatorPose = false;
        activeCmd = brainOut.command;
      }
    }

    // Record & expose the ACTUAL command sent to motors (never a discarded FSM command)
    final effectiveOut = FsmTickOutput(
      state: out.state,
      faultReason: out.faultReason,
      command: activeCmd,
      manualResumeRequired: out.manualResumeRequired,
      note: out.note,
    );
    _lastOutput = effectiveOut;
    recorder.record(input, effectiveOut);
    _announceIfNeeded(effectiveOut);
    _syncVisionHint(effectiveOut);

    // Update live top-down seen-court & persistent ball map on every fresh vision frame
    if (visionOverride != null) {
      final useEkfSnap = brainOwnsDrive &&
          _lastBrainOutput != null &&
          !_lastBrainOutput!.step.isLocalizing &&
          !_lastBrainOutput!.step.needsOperatorPose;
      courtMap.updateFromVision(
        frame: visionOverride,
        pose: activeCameraPose,
        brainSnap: useEkfSnap ? _lastBrainOutput?.snapshot : null,
      );
    }

    // Thermal-safe, rate-limited auto-capture of hard court examples (missed pickups,
    // failed self-localization, low-conf balls, chute jams) -> Documents/hard_examples/
    final hardTrig = hardExamples.evaluate(
      nowMs: now,
      pose: activeCameraPose,
      vision: _latestVision,
      telem: _latestTelem,
      brainSnap: _lastBrainOutput?.snapshot,
      activeDetector: _activeDetector,
      thermalState: _thermalState,
      isAutonomous: out.state == BotState.scan || out.state == BotState.chase,
      interruptedBySafety:
          out.state == BotState.pausedPerson || out.state == BotState.fault,
    );
    if (hardTrig != null) {
      _lastHardExampleReason = hardTrig.reason.tag;
      visionBridge?.saveHardExample(
        reason: hardTrig.reason.tag,
        metadataJson: hardTrig.metadataJson,
      );
    }

    final calibrated = _settings.polarity.apply(activeCmd);
    transport.sendLatestCommand(calibrated.encode());
    final launchBytes = _activeLaunchCmdBytes;
    if (launchBytes != null && transport.isConnected) {
      if (out.state == BotState.fault || now >= _activeLaunchExpiresMs) {
        final seq = _activeLaunchFeedSeq ?? 0;
        _clearActiveLaunchCmd();
        transport.sendLaunchCmd(
          LaunchCmd(targetRpm: 0, feedSeq: seq, modeFlags: 0).encode(),
        );
      } else {
        transport.sendLaunchCmd(launchBytes);
      }
    }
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

  /// Starts autonomous mode. By default (`requireSelfLocalize: true`), the robot ALWAYS
  /// spins in place 360 deg first to identify its own court position instead of assuming
  /// a fixed starting spot — halting to ask the human operator if it cannot tell where it is.
  void startAuto({bool requireSelfLocalize = true}) {
    if (protocolMismatch) return;
    final now = _nowMs();
    if (fsm.homePose == null) {
      fsm.setHomePose(odometry.pose);
    }
    _spokeNeedOperatorPose = false;
    final startPose = operatorDraftPose;
    brainAdapter.reset(nowMs: now);
    nativeBrain?.reset(
      priorX: startPose.xM,
      priorY: startPose.yM,
      priorTh: startPose.thetaRad,
      basketCapacity: _settings.basketCapacity,
      parallelNetHug: _settings.useParallelNetHug,
      requireSelfLocalize: requireSelfLocalize,
    );
    fsm.startAutonomous(now);
    tickNow();
  }

  /// Starts Fast Clear reactive collection immediately without requiring ITF painted court lines
  /// (ideal for public hard courts with overlaid pickleball lines or faded paint).
  void startFastClear() => startAuto(requireSelfLocalize: false);

  /// Moves the draft robot starting position/heading when the human taps the court map.
  void updateOperatorDraftPose({
    double? xM,
    double? yM,
    double? thetaRad,
  }) {
    final cur = operatorDraftPose;
    final next = (
      xM: (xM ?? cur.xM).clamp(0.30, courtMap.snapshot.fenceXmax - 0.30),
      yM: (yM ?? cur.yM).clamp(
          courtMap.snapshot.fenceYright + 0.30, courtMap.snapshot.fenceYleft - 0.30),
      thetaRad: thetaRad ?? cur.thetaRad,
    );
    _operatorDraftPose = next;
    courtMap.setPose(
      xM: next.xM,
      yM: next.yM,
      thetaRad: next.thetaRad,
    );
    notifyListeners();
  }

  /// Confirms the human-selected starting position on the court map and unlocks the robot.
  void confirmOperatorStartPose({
    double? xM,
    double? yM,
    double? thetaRad,
  }) {
    updateOperatorDraftPose(xM: xM, yM: yM, thetaRad: thetaRad);
    final p = operatorDraftPose;
    _spokeNeedOperatorPose = false;
    nativeBrain?.setOperatorPose(
      xM: p.xM,
      yM: p.yM,
      thetaRad: p.thetaRad,
    );
    onSpeak?.call('Starting position confirmed');
    visionBridge?.speak('Starting position confirmed');
    if (fsm.state == BotState.scan || fsm.state == BotState.chase) {
      tickNow();
    } else {
      notifyListeners();
    }
  }

  /// Restarts the 360-deg look-around self-localization scan.
  void retrySelfLocalize() {
    startAuto(requireSelfLocalize: true);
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

  /// Stops both drive wheels AND the intake roller immediately in Manual / Bench mode.
  void stopManualAll() {
    _manualLeft = 0;
    _manualRight = 0;
    _manualIntake = 0;
    if (fsm.state != BotState.manual) fsm.enterManual(_nowMs());
    tickNow();
  }

  void setManualIntake(int pct) {
    _manualIntake = pct.clamp(-100, 100);
    if (fsm.state != BotState.manual && transport.isConnected) {
      fsm.enterManual(_nowMs());
    }
    if (transport.isConnected) {
      tickNow();
    } else {
      notifyListeners();
    }
  }

  void triggerEstop() {
    _manualLeft = 0;
    _manualRight = 0;
    _manualIntake = 0;
    _clearActiveLaunchCmd();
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

  /// Switches E1 camera mount preset while preserving latched ESTOP, homePose & live FOV.
  void setMountPreset({required double heightM, required double pitchDownDeg}) {
    _settings = _settings.copyWith(
      mountHeightM: heightM,
      nominalPitchDownDeg: pitchDownDeg,
    );
    _rebuildFsmPreservingSafety();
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
    _clearActiveLaunchCmd();
    _telemSub?.cancel();
    _launchTelemSub?.cancel();
    _visionSub?.cancel();
    nativeBrain?.dispose();
    transport.dispose();
    super.dispose();
  }
}
