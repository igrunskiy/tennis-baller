import 'dart:io';
import 'dart:typed_data';

import '../lib/tennisbot_core.dart';

void _assert(bool cond, String msg) {
  if (!cond) {
    stderr.writeln('FAIL: $msg');
    exit(1);
  }
}

void main() {
  // 1. LaunchCmd encode/decode round-trip + XOR checksum parity with C++ + RPM clamp to 7800
  final cmd = LaunchCmd(
    targetRpm: 12000,
    feedSeq: 4,
    modeFlags: BallBoyProto.launchFlagArm | BallBoyProto.launchFlagTiltUp,
  );
  final raw = cmd.encode();
  _assert(raw.length == 4, 'LAUNCH_CMD must be 4 bytes');
  final expectedXor =
      (raw[0] ^ raw[1] ^ raw[2] ^ BallBoyProto.launchCmdChecksumXor) & 0xFF;
  _assert(raw[3] == expectedXor, 'checksum matches C++ XOR 0xA5');
  final decoded = LaunchCmd.decode(raw);
  _assert(decoded != null, 'valid packet decodes');
  _assert(decoded!.targetRpm <= BallBoyProto.flywheelMaxRpm,
      'RPM clamped <= 7800');
  _assert(decoded.feedSeq == 4, 'feedSeq preserved');
  _assert(decoded.tiltUp && decoded.armed, 'mode flags preserved');

  // 2. Corrupted checksum returns null
  final bad = Uint8List.fromList([raw[0], raw[1], raw[2], raw[3] ^ 0x01]);
  _assert(LaunchCmd.decode(bad) == null, 'bad checksum rejected');

  // 3. LaunchTelem 6-byte decode (little-endian RPM + flags)
  final telemBytes = Uint8List.fromList([
    6500 & 0xFF,
    (6500 >> 8) & 0xFF,
    2,
    4,
    BallBoyProto.launchStatusArmed |
        BallBoyProto.launchStatusExitOk |
        BallBoyProto.launchStatusLimp11v1,
    9,
  ]);
  final telem = LaunchTelem.decode(telemBytes);
  _assert(telem != null, 'valid 6-byte telem decodes');
  _assert(telem!.actualRpm == 6500, 'little-endian RPM');
  _assert(telem.ballCount == 2, 'ball count');
  _assert(telem.lastFeedSeqAck == 4, 'feed seq ack');
  _assert(telem.armed && telem.exitOk && telem.limp11v1 && !telem.jam,
      'status flags decoded');

  stdout.writeln('PASS: ballboy_protocol_test (all assertions passed)');
}
