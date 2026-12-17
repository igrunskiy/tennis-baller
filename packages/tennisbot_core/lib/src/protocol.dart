import 'dart:typed_data';

/// Canonical BLE GATT UUIDs and bitmasks (mirrors protocol/tennisbot_spec.json).
abstract final class BleSpec {
  static const int protocolVersion = 1;
  static const String deviceName = 'TennisBot';
  static const String serviceUuid = '4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01';
  static const String cmdUuid = '4f540002-9c2d-4a12-8b3e-1f6c7d8e9a01';
  static const String telemUuid = '4f540003-9c2d-4a12-8b3e-1f6c7d8e9a01';
  static const String protoVerUuid = '4f540004-9c2d-4a12-8b3e-1f6c7d8e9a01';
  static const int esp32WatchdogMs = 250;

  // CMD flags (byte 3)
  static const int cmdFlagEstopLatch = 1 << 0;
  static const int cmdFlagResetEpoch = 1 << 1;
  static const int cmdFlagAutoUnjamEn = 1 << 2;
  static const int cmdFlagEstopClear = 1 << 3;

  // TELEM switch_mask (byte 2)
  static const int swLeftArm = 1 << 0;
  static const int swRightArm = 1 << 1;
  static const int swThroatIr = 1 << 2;
  static const int swBasketOrStandOpen = 1 << 3;
  static const int swRadarClose = 1 << 4;
  static const int swCurrentBump = 1 << 5;

  // TELEM status_flags (byte 4)
  static const int statusEstopLatched = 1 << 0;
  static const int statusWatchdogStop = 1 << 1;
  static const int statusLowBattLatched = 1 << 2;
  static const int statusChuteJam = 1 << 3;
  static const int statusBasketFull = 1 << 4;
  static const int statusResetEpochAck = 1 << 5;
  static const int statusIrFouled = 1 << 6;
  static const int statusSwQuarantined = 1 << 7;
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

/// 6-byte, 8-byte (2× VL53L1X ToF), 12-byte (V10 v3.2 + 2× Hall wheel encoders),
/// or 14-byte (V10 v5.1 Rev R + 2× AS5600 wing-flex angles) telemetry packet ESP32 -> phone.
/// Bytes 6-7 (optional): [tofLeftCm, tofRightCm] in cm (1..250 valid; 0 or 255 = absent/out-of-range).
/// Bytes 8-11 (optional): [int16_le leftEncTicksDelta, int16_le rightEncTicksDelta] signed wheel ticks.
/// Bytes 12-13 (optional): [uint8 wingLeftHalfDeg, uint8 wingRightHalfDeg] (0.5 deg/LSB, 0..120 valid; 0xFF = fault/absent).
class TelemPacket {
  static const int wingFaultSentinel = 0xFF;
  static const int wingMaxHalfDeg = 120;

  final int vbatMv; // uint16le
  final int switchMask; // uint8
  final int ballCount; // uint8
  final int statusFlags; // uint8
  final int seq; // uint8
  final int? tofLeftCm; // optional uint8 (1..250 cm)
  final int? tofRightCm; // optional uint8 (1..250 cm)
  final int? leftEncTicksDelta; // optional int16le (V10 v3.2 Option A GPIO 36)
  final int? rightEncTicksDelta; // optional int16le (V10 v3.2 Option A GPIO 39)
  final int? wingLeftHalfDeg; // optional uint8 (0..120 -> 0..60.0 deg; null on 0xFF fault/absent)
  final int? wingRightHalfDeg; // optional uint8 (0..120 -> 0..60.0 deg; null on 0xFF fault/absent)

  const TelemPacket({
    required this.vbatMv,
    required this.switchMask,
    required this.ballCount,
    required this.statusFlags,
    required this.seq,
    this.tofLeftCm,
    this.tofRightCm,
    this.leftEncTicksDelta,
    this.rightEncTicksDelta,
    this.wingLeftHalfDeg,
    this.wingRightHalfDeg,
  });

  bool get leftArmHit => (switchMask & BleSpec.swLeftArm) != 0;
  bool get rightArmHit => (switchMask & BleSpec.swRightArm) != 0;
  bool get anyArmHit => leftArmHit || rightArmHit;
  bool get throatIrBlocked => (switchMask & BleSpec.swThroatIr) != 0;
  bool get basketOrStandOpen => (switchMask & BleSpec.swBasketOrStandOpen) != 0;
  bool get radarClose => (switchMask & BleSpec.swRadarClose) != 0;
  bool get currentBump => (switchMask & BleSpec.swCurrentBump) != 0;

  bool get estopLatched => (statusFlags & BleSpec.statusEstopLatched) != 0;
  bool get watchdogStop => (statusFlags & BleSpec.statusWatchdogStop) != 0;
  bool get lowBattLatched => (statusFlags & BleSpec.statusLowBattLatched) != 0;
  bool get chuteJam => (statusFlags & BleSpec.statusChuteJam) != 0;
  bool get basketFull => (statusFlags & BleSpec.statusBasketFull) != 0;
  bool get resetEpochAck => (statusFlags & BleSpec.statusResetEpochAck) != 0;
  bool get irFouled => (statusFlags & BleSpec.statusIrFouled) != 0;
  bool get switchQuarantined => (statusFlags & BleSpec.statusSwQuarantined) != 0;

  bool get hasEncoders =>
      leftEncTicksDelta != null && rightEncTicksDelta != null;

  bool get hasWingFlex =>
      wingLeftHalfDeg != null || wingRightHalfDeg != null;

  double? get wingLeftDeg =>
      (wingLeftHalfDeg != null && wingLeftHalfDeg! >= 0 && wingLeftHalfDeg! <= wingMaxHalfDeg)
          ? wingLeftHalfDeg! * 0.5
          : null;

  double? get wingRightDeg =>
      (wingRightHalfDeg != null && wingRightHalfDeg! >= 0 && wingRightHalfDeg! <= wingMaxHalfDeg)
          ? wingRightHalfDeg! * 0.5
          : null;

  double? get tofLeftM =>
      (tofLeftCm != null && tofLeftCm! >= 1 && tofLeftCm! <= 250)
          ? tofLeftCm! / 100.0
          : null;
  double? get tofRightM =>
      (tofRightCm != null && tofRightCm! >= 1 && tofRightCm! <= 250)
          ? tofRightCm! / 100.0
          : null;
  double? get tofMinM {
    final l = tofLeftM;
    final r = tofRightM;
    if (l != null && r != null) return l < r ? l : r;
    return l ?? r;
  }

  /// Non-null ONLY when BOTH forward VL53L1X beams agree an obstacle is ahead (max of the two).
  /// Prevents side walls during parallel sweeps or grazing corners from falsely rejecting valid balls.
  double? get tofBothMaxM {
    final l = tofLeftM;
    final r = tofRightM;
    if (l == null || r == null) return null;
    return l > r ? l : r;
  }

  static int _clampInt16(int v) =>
      v < -32768 ? -32768 : (v > 32767 ? 32767 : v);

  Uint8List encode() {
    final hasWing = wingLeftHalfDeg != null || wingRightHalfDeg != null;
    final hasEnc = leftEncTicksDelta != null || rightEncTicksDelta != null;
    final hasTof = tofLeftCm != null || tofRightCm != null;
    final len = hasWing ? 14 : (hasEnc ? 12 : (hasTof ? 8 : 6));
    final bd = ByteData(len);
    bd.setUint16(0, vbatMv & 0xFFFF, Endian.little);
    bd.setUint8(2, switchMask & 0xFF);
    bd.setUint8(3, ballCount & 0xFF);
    bd.setUint8(4, statusFlags & 0xFF);
    bd.setUint8(5, seq & 0xFF);
    if (len >= 8) {
      bd.setUint8(6, (tofLeftCm ?? 0) & 0xFF);
      bd.setUint8(7, (tofRightCm ?? 0) & 0xFF);
    }
    if (len >= 12) {
      bd.setInt16(8, _clampInt16(leftEncTicksDelta ?? 0), Endian.little);
      bd.setInt16(10, _clampInt16(rightEncTicksDelta ?? 0), Endian.little);
    }
    if (len >= 14) {
      bd.setUint8(12, (wingLeftHalfDeg ?? wingFaultSentinel) & 0xFF);
      bd.setUint8(13, (wingRightHalfDeg ?? wingFaultSentinel) & 0xFF);
    }
    return bd.buffer.asUint8List();
  }

  static TelemPacket decode(Uint8List bytes) {
    if (bytes.length < 6) {
      throw FormatException('TelemPacket requires >= 6 bytes, got ${bytes.length}');
    }
    final bd = ByteData.sublistView(bytes);
    int? parseTof(int raw) => (raw >= 1 && raw <= 250) ? raw : null;
    int? parseWing(int raw) => (raw <= wingMaxHalfDeg) ? raw : null;
    return TelemPacket(
      vbatMv: bd.getUint16(0, Endian.little),
      switchMask: bd.getUint8(2),
      ballCount: bd.getUint8(3),
      statusFlags: bd.getUint8(4),
      seq: bd.getUint8(5),
      tofLeftCm: bytes.length >= 8 ? parseTof(bd.getUint8(6)) : null,
      tofRightCm: bytes.length >= 8 ? parseTof(bd.getUint8(7)) : null,
      leftEncTicksDelta: bytes.length >= 12 ? bd.getInt16(8, Endian.little) : null,
      rightEncTicksDelta: bytes.length >= 12 ? bd.getInt16(10, Endian.little) : null,
      wingLeftHalfDeg: bytes.length >= 14 ? parseWing(bd.getUint8(12)) : null,
      wingRightHalfDeg: bytes.length >= 14 ? parseWing(bd.getUint8(13)) : null,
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
