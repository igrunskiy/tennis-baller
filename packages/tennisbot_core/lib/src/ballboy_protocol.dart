import 'dart:typed_data';

import 'ballboy_protocol_consts.dart';

class LaunchCmd {
  final int targetRpm;
  final int feedSeq;
  final int modeFlags;

  LaunchCmd({
    required int targetRpm,
    required int feedSeq,
    required int modeFlags,
  })  : targetRpm = targetRpm.clamp(0, BallBoyProto.flywheelMaxRpm),
        feedSeq = feedSeq & 0xFF,
        modeFlags = modeFlags & 0xFF;

  bool get armed => (modeFlags & BallBoyProto.launchFlagArm) != 0;
  bool get tiltUp => (modeFlags & BallBoyProto.launchFlagTiltUp) != 0;
  bool get rollMode => (modeFlags & BallBoyProto.launchFlagRollMode) != 0;
  bool get fanOn => (modeFlags & BallBoyProto.launchFlagFanOn) != 0;
  bool get intakePull => (modeFlags & BallBoyProto.launchFlagIntakePull) != 0;

  Uint8List encode() {
    final scaled =
        ((targetRpm + (BallBoyProto.rpmWireScale ~/ 2)) ~/ BallBoyProto.rpmWireScale)
            .clamp(0, 255);
    final b0 = scaled & 0xFF;
    final b1 = feedSeq & 0xFF;
    final b2 = modeFlags & 0xFF;
    final chk = (b0 ^ b1 ^ b2 ^ BallBoyProto.launchCmdChecksumXor) & 0xFF;
    return Uint8List.fromList([b0, b1, b2, chk]);
  }

  static LaunchCmd? decode(Uint8List bytes) {
    if (bytes.length != 4) return null;
    final expected =
        (bytes[0] ^ bytes[1] ^ bytes[2] ^ BallBoyProto.launchCmdChecksumXor) & 0xFF;
    if (bytes[3] != expected) return null;
    final rpm = (bytes[0] * BallBoyProto.rpmWireScale)
        .clamp(0, BallBoyProto.flywheelMaxRpm);
    return LaunchCmd(targetRpm: rpm, feedSeq: bytes[1], modeFlags: bytes[2]);
  }
}

class LaunchTelem {
  final int actualRpm;
  final int ballCount;
  final int lastFeedSeqAck;
  final int statusFlags;
  final int seq;

  const LaunchTelem({
    required this.actualRpm,
    required this.ballCount,
    required this.lastFeedSeqAck,
    required this.statusFlags,
    required this.seq,
  });

  bool get armed => (statusFlags & BallBoyProto.launchStatusArmed) != 0;
  bool get tiltedUp => (statusFlags & BallBoyProto.launchStatusTiltedUp) != 0;
  bool get exitOk => (statusFlags & BallBoyProto.launchStatusExitOk) != 0;
  bool get jam => (statusFlags & BallBoyProto.launchStatusJam) != 0;
  bool get limp11v1 => (statusFlags & BallBoyProto.launchStatusLimp11v1) != 0;
  bool get driveMutex => (statusFlags & BallBoyProto.launchStatusDriveMutex) != 0;

  static LaunchTelem? decode(Uint8List bytes) {
    if (bytes.length != 6) return null;
    final rpm = bytes[0] | (bytes[1] << 8);
    return LaunchTelem(
      actualRpm: rpm,
      ballCount: bytes[2],
      lastFeedSeqAck: bytes[3],
      statusFlags: bytes[4],
      seq: bytes[5],
    );
  }
}
