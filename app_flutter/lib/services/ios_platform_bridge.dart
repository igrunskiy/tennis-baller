import 'dart:async';

import 'package:flutter/services.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

import 'bot_controller.dart';

/// Native iOS CoreBluetooth implementation of [BotTransport] backed by
/// `TennisBotBleManager.swift` (`com.tennisbot/ble` + `com.tennisbot/ble/events`).
class IosBleTransport implements BotTransport {
  static const MethodChannel _method = MethodChannel('com.tennisbot/ble');
  static const EventChannel _events = EventChannel('com.tennisbot/ble/events');

  final _telemCtrl = StreamController<TelemPacket>.broadcast();
  final _launchTelemCtrl = StreamController<LaunchTelem>.broadcast();
  StreamSubscription<dynamic>? _eventSub;
  bool _connected = false;
  int? _protocolVersion;

  IosBleTransport() {
    _eventSub = _events.receiveBroadcastStream().listen(
      _onNativeEvent,
      onError: (_) => _connected = false,
    );
  }

  void _onNativeEvent(dynamic raw) {
    if (raw is! Map) return;
    final type = raw['type'] is String ? raw['type'] as String : null;
    switch (type) {
      case 'state':
        final conn = raw['connected'];
        _connected = conn is bool ? conn : false;
        final pv = raw['protocolVersion'];
        if (pv is num && pv.isFinite) {
          _protocolVersion = pv.toInt();
        }
      case 'proto':
        final pv = raw['protocolVersion'];
        if (pv is num && pv.isFinite) {
          _protocolVersion = pv.toInt();
        }
      case 'telem':
        final bytes = raw['bytes'];
        if (bytes is Uint8List && bytes.length >= 6) {
          _telemCtrl.add(TelemPacket.decode(bytes));
        }
      case 'launch_telem':
        final bytes = raw['bytes'];
        if (bytes is Uint8List && bytes.length >= 6) {
          final pkt = LaunchTelem.decode(
            bytes.length == 6 ? bytes : Uint8List.sublistView(bytes, 0, 6),
          );
          if (pkt != null) {
            _launchTelemCtrl.add(pkt);
          }
        }
    }
  }

  @override
  bool get isConnected => _connected;

  @override
  int? get negotiatedProtocolVersion => _protocolVersion;

  @override
  Stream<TelemPacket> get telemetryStream => _telemCtrl.stream;

  @override
  Stream<LaunchTelem> get launchTelemStream => _launchTelemCtrl.stream;

  @override
  Future<void> connect() async {
    final ok = await _method.invokeMethod<bool>('connect');
    _connected = ok ?? false;
  }

  @override
  Future<void> disconnect() async {
    await _method.invokeMethod<bool>('disconnect');
    _connected = false;
  }

  @override
  void sendLatestCommand(Uint8List cmdBytes) {
    if (!_connected) return;
    // Fire-and-forget; Swift side enforces 1-slot latest-wins conflation.
    _method.invokeMethod<void>('sendCmd', cmdBytes);
  }

  @override
  void sendLaunchCmd(Uint8List cmdBytes) {
    if (!_connected) return;
    // Fire-and-forget; Swift side enforces 1-slot latest-wins conflation.
    _method.invokeMethod<void>('sendLaunchCmd', cmdBytes);
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _telemCtrl.close();
    _launchTelemCtrl.close();
  }
}

/// Snapshot emitted by native iOS Vision/IMU pipeline on each processed frame.
class NativeVisionEvent {
  final VisionFrame frame;
  final String lens; // '0.5x' or '1x'
  final double hfovDeg;
  final double vfovDeg;
  final String detector; // 'coreml' or 'optic_yellow'
  final double inferMs;
  final double fps;
  final int thermalState; // 0=nominal, 1=fair, 2=serious, 3=critical
  final bool thermalCritical;
  final int? batteryPct;

  const NativeVisionEvent({
    required this.frame,
    this.lens = '0.5x',
    this.hfovDeg = 106.0,
    this.vfovDeg = 86.0,
    this.detector = 'optic_yellow',
    this.inferMs = 0.0,
    this.fps = 15.0,
    this.thermalState = 0,
    required this.thermalCritical,
    this.batteryPct,
  });

  static int? _asInt(dynamic v) => (v is num && v.isFinite) ? v.toInt() : null;
  static double? _asDouble(dynamic v) =>
      (v is num && v.isFinite) ? v.toDouble() : null;
  static String? _asString(dynamic v) => v is String ? v : null;
  static bool? _asBool(dynamic v) => v is bool ? v : null;

  static NativeVisionEvent? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final seq = _asInt(raw['seq']);
    final tsMs = _asInt(raw['tsMs']);
    if (seq == null || tsMs == null) return null;

    final pitch = _asDouble(raw['pitchDownDeg']) ?? 27.0;
    final roll = _asDouble(raw['rollDeg']) ?? 0.0;
    final yawRad = _asDouble(raw['yawRad']);
    final stepDeltaM = _asDouble(raw['stepDeltaM']) ?? 0.0;
    final lens = _asString(raw['lens']) ?? '0.5x';
    final hfov = _asDouble(raw['hfovDeg']) ?? 106.0;
    final vfov = _asDouble(raw['vfovDeg']) ?? 86.0;
    final detector = _asString(raw['detector']) ?? 'optic_yellow';
    final inferMs = _asDouble(raw['inferMs']) ?? 0.0;
    final fps = _asDouble(raw['fps']) ?? 15.0;
    final thermalState = _asInt(raw['thermalState']) ?? 0;
    final thermal = _asBool(raw['thermalCritical']) ?? (thermalState >= 3);
    final batteryPct = _asInt(raw['batteryPct']);
    final farBearing = _asDouble(raw['farBallBearingRad']);

    final dets = <Detection>[];
    final rawDets = raw['detections'];
    if (rawDets is List) {
      for (final item in rawDets) {
        if (item is! Map) continue;
        final cls = _parseClass(_asString(item['cls']));
        if (cls == null) continue;
        final l = _asDouble(item['l']);
        final t = _asDouble(item['t']);
        final r = _asDouble(item['r']);
        final b = _asDouble(item['b']);
        final conf = _asDouble(item['conf']);
        if (l == null || t == null || r == null || b == null || conf == null) {
          continue;
        }
        if (l > r || t > b) continue;
        dets.add(Detection(
          cls: cls,
          left: l.clamp(0.0, 1.0),
          top: t.clamp(0.0, 1.0),
          right: r.clamp(0.0, 1.0),
          bottom: b.clamp(0.0, 1.0),
          confidence: conf.clamp(0.0, 1.0),
          fromFarStrip: _asBool(item['far']) ?? false,
          isColorOnly: (_asBool(item['colorOnly']) ?? false) ||
              (item['source'] == 'ycbcr'),
        ));
      }
    }

    final lines = <CourtLineImageSeg>[];
    final rawLines = raw['courtLines'];
    if (rawLines is List) {
      for (final item in rawLines) {
        if (item is! Map) continue;
        final x0 = _asDouble(item['x0']);
        final y0 = _asDouble(item['y0']);
        final x1 = _asDouble(item['x1']);
        final y1 = _asDouble(item['y1']);
        if (x0 == null || y0 == null || x1 == null || y1 == null) continue;
        lines.add(CourtLineImageSeg(
          x0: x0.clamp(0.0, 1.0),
          y0: y0.clamp(0.0, 1.0),
          x1: x1.clamp(0.0, 1.0),
          y1: y1.clamp(0.0, 1.0),
          cls: _asInt(item['cls']) ?? 0,
        ));
      }
    }

    return NativeVisionEvent(
      frame: VisionFrame(
        seq: seq,
        timestampMs: tsMs,
        imu: ImuAttitude(pitchDownDeg: pitch, rollDeg: roll),
        detections: dets,
        courtLines: lines,
        farBallBearingRad: farBearing,
        yawRad: yawRad,
        stepDeltaM: stepDeltaM,
      ),
      lens: lens,
      hfovDeg: hfov,
      vfovDeg: vfov,
      detector: detector,
      inferMs: inferMs,
      fps: fps,
      thermalState: thermalState,
      thermalCritical: thermal,
      batteryPct: batteryPct,
    );
  }

  static DetectionClass? _parseClass(String? s) {
    switch (s) {
      case 'tennisBall':
        return DetectionClass.tennisBall;
      case 'person':
        return DetectionClass.person;
      case 'tennisNet':
        return DetectionClass.tennisNet;
      case 'ballBasket':
        return DetectionClass.ballBasket;
      default:
        return null;
    }
  }
}

/// Dart client for `TennisBotVisionManager.swift` (`com.tennisbot/vision`).
class IosVisionBridge {
  static const MethodChannel _method = MethodChannel('com.tennisbot/vision');
  static const EventChannel _events =
      EventChannel('com.tennisbot/vision/frames');

  Future<bool> start() async => (await _method.invokeMethod<bool>('start')) ?? false;
  Future<bool> stop() async => (await _method.invokeMethod<bool>('stop')) ?? false;
  Future<bool> setLens({required bool ultraWide}) async =>
      (await _method.invokeMethod<bool>('setLens', ultraWide)) ?? false;
  Future<bool> setDetectorMode(String mode) async =>
      (await _method.invokeMethod<bool>('setDetectorMode', mode)) ?? false;
  Future<bool> setVisionHint(String hint) async =>
      (await _method.invokeMethod<bool>('setVisionHint', hint)) ?? false;
  Future<bool> setYellowPreset(String preset) async =>
      (await _method.invokeMethod<bool>('setYellowPreset', preset)) ?? false;
  Future<void> speak(String phrase) async {
    await _method.invokeMethod<bool>('speak', phrase);
  }

  Future<String?> captureSnapshot(String tag) async =>
      _method.invokeMethod<String>('captureSnapshot', tag);

  Future<bool> saveHardExample({
    required String reason,
    required String metadataJson,
  }) async =>
      (await _method.invokeMethod<bool>('saveHardExample', {
        'reason': reason,
        'metaJson': metadataJson,
      })) ??
      false;

  Future<bool> startArRecording() async =>
      (await _method.invokeMethod<bool>('startArRecording')) ?? false;

  Future<({String? file, bool savedToPhotos})> stopArRecording() async {
    final res =
        await _method.invokeMethod<Map<dynamic, dynamic>>('stopArRecording');
    if (res == null) return (file: null, savedToPhotos: false);
    final rawFile = res['file'];
    final file = (rawFile is String && rawFile.isNotEmpty) ? rawFile : null;
    final saved = res['savedToPhotos'] == true;
    return (file: file, savedToPhotos: saved);
  }

  Future<Map<String, dynamic>> getIntrinsics() async {
    final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getIntrinsics');
    return res == null
        ? const {}
        : res.map((k, v) => MapEntry(k.toString(), v));
  }

  Stream<NativeVisionEvent> frames() => _events
      .receiveBroadcastStream()
      .map(NativeVisionEvent.tryParse)
      .where((e) => e != null)
      .cast<NativeVisionEvent>();
}

/// Reachability & installation status of a paired Apple Watch.
class WatchLinkStatus {
  final bool supported;
  final bool paired;
  final bool watchAppInstalled;
  final bool reachable;

  const WatchLinkStatus({
    this.supported = false,
    this.paired = false,
    this.watchAppInstalled = false,
    this.reachable = false,
  });

  static WatchLinkStatus tryParse(dynamic raw) {
    if (raw is! Map) return const WatchLinkStatus();
    return WatchLinkStatus(
      supported: raw['supported'] == true,
      paired: raw['paired'] == true,
      watchAppInstalled: raw['watchAppInstalled'] == true,
      reachable: raw['reachable'] == true,
    );
  }
}

/// Inbound event emitted by `TennisBotWatchManager.swift` (`com.tennisbot/watch/events`).
class WatchBridgeEvent {
  final String type; // 'cmd' or 'status'
  final String? cmd; // 'ball' | 'clear_or_cancel' | 'freeze_toggle'
  final int? tsMs;
  final WatchLinkStatus? status;

  const WatchBridgeEvent({
    required this.type,
    this.cmd,
    this.tsMs,
    this.status,
  });

  static WatchBridgeEvent? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final type = raw['type'] is String ? raw['type'] as String : null;
    if (type == 'cmd') {
      final cmd = raw['cmd'] is String ? raw['cmd'] as String : null;
      if (cmd == null) return null;
      final ts = raw['tsMs'] is num ? (raw['tsMs'] as num).toInt() : null;
      return WatchBridgeEvent(type: 'cmd', cmd: cmd, tsMs: ts);
    }
    if (type == 'status') {
      return WatchBridgeEvent(
        type: 'status',
        status: WatchLinkStatus.tryParse(raw),
      );
    }
    return null;
  }
}

/// Abstract WatchConnectivity bridge interface (injectable for unit tests).
abstract class WatchBridgeClient {
  Stream<WatchBridgeEvent> events();
  Future<WatchLinkStatus> getStatus();
  Future<bool> pushState(Map<String, dynamic> state);
}

/// Native iOS WatchConnectivity client backed by `TennisBotWatchManager.swift`.
class IosWatchBridge implements WatchBridgeClient {
  static const MethodChannel _method = MethodChannel('com.tennisbot/watch');
  static const EventChannel _events =
      EventChannel('com.tennisbot/watch/events');

  @override
  Stream<WatchBridgeEvent> events() => _events
      .receiveBroadcastStream()
      .map(WatchBridgeEvent.tryParse)
      .where((e) => e != null)
      .cast<WatchBridgeEvent>();

  @override
  Future<WatchLinkStatus> getStatus() async {
    try {
      final raw = await _method.invokeMethod<Map<dynamic, dynamic>>('getStatus');
      return WatchLinkStatus.tryParse(raw);
    } on MissingPluginException {
      return const WatchLinkStatus();
    }
  }

  @override
  Future<bool> pushState(Map<String, dynamic> state) async {
    try {
      return (await _method.invokeMethod<bool>('pushState', state)) ?? false;
    } on MissingPluginException {
      return false;
    }
  }
}
