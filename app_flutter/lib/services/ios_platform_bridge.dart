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
    final type = raw['type'] as String?;
    switch (type) {
      case 'state':
        _connected = (raw['connected'] as bool?) ?? false;
        if (raw['protocolVersion'] is num) {
          _protocolVersion = (raw['protocolVersion'] as num).toInt();
        }
      case 'proto':
        if (raw['protocolVersion'] is num) {
          _protocolVersion = (raw['protocolVersion'] as num).toInt();
        }
      case 'telem':
        final bytes = raw['bytes'];
        if (bytes is Uint8List && bytes.length >= 6) {
          _telemCtrl.add(TelemPacket.decode(bytes));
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
  void dispose() {
    _eventSub?.cancel();
    _telemCtrl.close();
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

  static NativeVisionEvent? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final seq = (raw['seq'] as num?)?.toInt();
    final tsMs = (raw['tsMs'] as num?)?.toInt();
    if (seq == null || tsMs == null) return null;

    final pitch = (raw['pitchDownDeg'] as num?)?.toDouble() ?? 27.0;
    final roll = (raw['rollDeg'] as num?)?.toDouble() ?? 0.0;
    final yawRad = (raw['yawRad'] as num?)?.toDouble();
    final stepDeltaM = (raw['stepDeltaM'] as num?)?.toDouble() ?? 0.0;
    final lens = (raw['lens'] as String?) ?? '0.5x';
    final hfov = (raw['hfovDeg'] as num?)?.toDouble() ?? 106.0;
    final vfov = (raw['vfovDeg'] as num?)?.toDouble() ?? 86.0;
    final detector = (raw['detector'] as String?) ?? 'optic_yellow';
    final inferMs = (raw['inferMs'] as num?)?.toDouble() ?? 0.0;
    final fps = (raw['fps'] as num?)?.toDouble() ?? 15.0;
    final thermalState = (raw['thermalState'] as num?)?.toInt() ?? 0;
    final thermal = (raw['thermalCritical'] as bool?) ?? (thermalState >= 3);
    final batteryPct = (raw['batteryPct'] as num?)?.toInt();
    final farBearing = (raw['farBallBearingRad'] as num?)?.toDouble();

    final dets = <Detection>[];
    final rawDets = raw['detections'];
    if (rawDets is List) {
      for (final item in rawDets) {
        if (item is! Map) continue;
        final cls = _parseClass(item['cls'] as String?);
        if (cls == null) continue;
        dets.add(Detection(
          cls: cls,
          left: (item['l'] as num).toDouble(),
          top: (item['t'] as num).toDouble(),
          right: (item['r'] as num).toDouble(),
          bottom: (item['b'] as num).toDouble(),
          confidence: (item['conf'] as num).toDouble(),
          fromFarStrip: (item['far'] as bool?) ?? false,
        ));
      }
    }

    final lines = <CourtLineImageSeg>[];
    final rawLines = raw['courtLines'];
    if (rawLines is List) {
      for (final item in rawLines) {
        if (item is! Map) continue;
        final x0 = (item['x0'] as num?)?.toDouble();
        final y0 = (item['y0'] as num?)?.toDouble();
        final x1 = (item['x1'] as num?)?.toDouble();
        final y1 = (item['y1'] as num?)?.toDouble();
        if (x0 == null || y0 == null || x1 == null || y1 == null) continue;
        lines.add(CourtLineImageSeg(
          x0: x0,
          y0: y0,
          x1: x1,
          y1: y1,
          cls: (item['cls'] as num?)?.toInt() ?? 0,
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
