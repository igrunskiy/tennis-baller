import 'dart:typed_data';

/// Canonical BLE GATT UUIDs and bitmasks (mirrors protocol/tennisbot_spec.json).
abstract final class BleSpec {
  static const int protocolVersion = 1;
  static const String deviceName = 'TennisBot';
  static const String serviceUuid = '4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01';
  static const String cmdUuid = '4f540002-9c2d-4a12-8b3e-1f6c7d8e9a01';
  static const String telemUuid = '4f540003-9c2d-4a12-8b3e-1f6c7d8e9a01';
  static const String protoVerUuid = '4f540004-9c2d-4a12-8b3e-1f6c7d8e9a01';

  // CMD flags (byte 3)
  static const int cmdFlagEstopLatch = 1 << 0;
  static const int cmdFlagResetEpoch = 1 << 1;
  static const int cmdFlagAutoUnjamEn = 1 << 2;
  static const int cmdFlagEstopClear = 1 << 3;

  // TELEM switch_mask (byte 2)
  static const int swLeftArm = 1 << 0;
  static const int swRightArm = 1 << 1;
  static const int swThroatIr = 1 << 2;

  // TELEM status_flags (byte 4)
  static const int statusEstopLatched = 1 << 0;
  static const int statusWatchdogStop = 1 << 1;
  static const int statusLowBattLatched = 1 << 2;
  static const int statusChuteJam = 1 << 3;
  static const int statusBasketFull = 1 << 4;
  static const int statusResetEpochAck = 1 << 5;
}

int _clampInt8(int v) => v < -100 ? -100 : (v > 100 ? 100 : v);

/// 4-byte command packet sent from phone -> ESP32 at ~15 Hz (WRITE_NR).
class CmdPacket {
  final int leftPct; // -100..100
  final int rightPct; // -100..100
  final int intakePct; // -100..100
  final int flags; // uint8

  CmdPacket({
    required int leftPct,
    required int rightPct,
    required int intakePct,
    this.flags = BleSpec.cmdFlagAutoUnjamEn,
  })  : leftPct = _clampInt8(leftPct),
        rightPct = _clampInt8(rightPct),
        intakePct = _clampInt8(intakePct);

  factory CmdPacket.stop({
    bool estopLatch = false,
    bool estopClear = false,
    bool resetEpochBit = false,
    bool autoUnjamEn = true,
  }) {
    var f = 0;
    if (estopLatch) f |= BleSpec.cmdFlagEstopLatch;
    if (resetEpochBit) f |= BleSpec.cmdFlagResetEpoch;
    if (autoUnjamEn) f |= BleSpec.cmdFlagAutoUnjamEn;
    if (estopClear) f |= BleSpec.cmdFlagEstopClear;
    return CmdPacket(leftPct: 0, rightPct: 0, intakePct: 0, flags: f);
  }

  bool get isEstopLatched => (flags & BleSpec.cmdFlagEstopLatch) != 0;
  bool get isEstopClear => (flags & BleSpec.cmdFlagEstopClear) != 0;
  bool get resetEpochBit => (flags & BleSpec.cmdFlagResetEpoch) != 0;
  bool get autoUnjamEn => (flags & BleSpec.cmdFlagAutoUnjamEn) != 0;

  Uint8List encode() {
    final bd = ByteData(4);
    bd.setInt8(0, leftPct);
    bd.setInt8(1, rightPct);
    bd.setInt8(2, intakePct);
    bd.setUint8(3, flags & 0xFF);
    return bd.buffer.asUint8List();
  }

  static CmdPacket decode(Uint8List bytes) {
    if (bytes.length < 4) {
      throw FormatException('CmdPacket requires 4 bytes, got ${bytes.length}');
    }
    final bd = ByteData.sublistView(bytes);
    return CmdPacket(
      leftPct: bd.getInt8(0),
      rightPct: bd.getInt8(1),
      intakePct: bd.getInt8(2),
      flags: bd.getUint8(3),
    );
  }

  @override
  String toString() =>
      'Cmd(L=$leftPct, R=$rightPct, I=$intakePct, flags=0x${flags.toRadixString(16)})';
}

/// 6-byte telemetry packet notified from ESP32 -> phone at 4 Hz.
class TelemPacket {
  final int vbatMv; // uint16le
  final int switchMask; // uint8
  final int ballCount; // uint8
  final int statusFlags; // uint8
  final int seq; // uint8

  const TelemPacket({
    required this.vbatMv,
    required this.switchMask,
    required this.ballCount,
    required this.statusFlags,
    required this.seq,
  });

  bool get leftArmHit => (switchMask & BleSpec.swLeftArm) != 0;
  bool get rightArmHit => (switchMask & BleSpec.swRightArm) != 0;
  bool get anyArmHit => leftArmHit || rightArmHit;
  bool get throatIrBlocked => (switchMask & BleSpec.swThroatIr) != 0;

  bool get estopLatched => (statusFlags & BleSpec.statusEstopLatched) != 0;
  bool get watchdogStop => (statusFlags & BleSpec.statusWatchdogStop) != 0;
  bool get lowBattLatched => (statusFlags & BleSpec.statusLowBattLatched) != 0;
  bool get chuteJam => (statusFlags & BleSpec.statusChuteJam) != 0;
  bool get basketFull => (statusFlags & BleSpec.statusBasketFull) != 0;
  bool get resetEpochAck => (statusFlags & BleSpec.statusResetEpochAck) != 0;

  Uint8List encode() {
    final bd = ByteData(6);
    bd.setUint16(0, vbatMv & 0xFFFF, Endian.little);
    bd.setUint8(2, switchMask & 0xFF);
    bd.setUint8(3, ballCount & 0xFF);
    bd.setUint8(4, statusFlags & 0xFF);
    bd.setUint8(5, seq & 0xFF);
    return bd.buffer.asUint8List();
  }

  static TelemPacket decode(Uint8List bytes) {
    if (bytes.length < 6) {
      throw FormatException('TelemPacket requires 6 bytes, got ${bytes.length}');
    }
    final bd = ByteData.sublistView(bytes);
    return TelemPacket(
      vbatMv: bd.getUint16(0, Endian.little),
      switchMask: bd.getUint8(2),
      ballCount: bd.getUint8(3),
      statusFlags: bd.getUint8(4),
      seq: bd.getUint8(5),
    );
  }
}

/// Idempotent ball-count reset helper using a 1-bit toggling epoch (R14).
/// Avoids rising-edge races over unacknowledged BLE WRITE_NR.
class ResetEpochController {
  bool _targetEpoch = false;
  bool _pending = false;

  bool get currentBit => _targetEpoch;
  bool get isPending => _pending;

  /// Request a ball-count reset. Safe to call multiple times while pending.
  void requestReset() {
    if (!_pending) {
      _targetEpoch = !_targetEpoch;
      _pending = true;
    }
  }

  /// Sync against incoming telemetry; clears pending once ESP32 echoes epoch
  /// and confirms ballCount == 0.
  void onTelemetry(TelemPacket telem) {
    if (_pending && telem.resetEpochAck == _targetEpoch && telem.ballCount == 0) {
      _pending = false;
    }
  }
}
