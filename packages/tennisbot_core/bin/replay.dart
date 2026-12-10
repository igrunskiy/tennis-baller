import 'dart:io';

import '../lib/tennisbot_core.dart';

void main(List<String> args) {
  if (args.contains('--jsonl')) {
    final idx = args.indexOf('--jsonl');
    if (idx + 1 >= args.length) {
      stderr.writeln('Usage: dart run bin/replay.dart --jsonl <detections.jsonl> [--out <flight.jsonl>]');
      exit(2);
    }
    final content = File(args[idx + 1]).readAsStringSync();
    final summary = replayDetectionJsonl(content, pose: const CameraPose.v88());
    stdout.writeln('Video Replay Summary:');
    stdout.writeln('  frames:      ${summary.framesProcessed}');
    stdout.writeln('  chase:       ${summary.chaseFrames}');
    stdout.writeln('  personStop:  ${summary.personStopFrames}');
    stdout.writeln('  avoid:       ${summary.avoidFrames}');
    stdout.writeln('  fault:       ${summary.faultFrames}');
    final outIdx = args.indexOf('--out');
    if (outIdx != -1 && outIdx + 1 < args.length) {
      File(args[outIdx + 1]).writeAsStringSync('${summary.flightLogJsonl}\n');
      stdout.writeln('  wrote flight log -> ${args[outIdx + 1]}');
    }
    return;
  }

  stdout.writeln('Running TennisBot closed-loop scenarios (S01-S15)...');
  final results = runClosedLoopScenarios();
  var failures = 0;
  for (final r in results) {
    final tag = r.passed ? 'PASS' : 'FAIL';
    stdout.writeln('  [$tag] ${r.id} ${r.name} (${r.summary})');
    if (!r.passed) failures++;
  }
  stdout.writeln('\nScenarios: ${results.length - failures}/${results.length} passed.');
  if (failures > 0) exit(1);
}
