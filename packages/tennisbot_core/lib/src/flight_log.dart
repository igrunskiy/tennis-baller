import 'dart:convert';

import 'fsm.dart';
import 'protocol.dart';

/// Single compact telemetry/FSM/command record for post-run court debugging (R17).
class FlightLogEntry {
  final int tsMs;
  final String state;
  final String fault;
  final int leftPct;
  final int rightPct;
  final int intakePct;
  final int cmdFlags;
  final int? vbatMv;
  final int? ballCount;
  final int? switchMask;
  final int? statusFlags;
  final String? note;

  const FlightLogEntry({
    required this.tsMs,
    required this.state,
    required this.fault,
    required this.leftPct,
    required this.rightPct,
    required this.intakePct,
    required this.cmdFlags,
    this.vbatMv,
    this.ballCount,
    this.switchMask,
    this.statusFlags,
    this.note,
  });

  factory FlightLogEntry.fromTick(
    FsmTickInput input,
    FsmTickOutput output,
  ) {
    final t = input.latestTelem;
    return FlightLogEntry(
      tsMs: input.nowMs,
      state: output.state.name,
      fault: output.faultReason.name,
      leftPct: output.command.leftPct,
      rightPct: output.command.rightPct,
      intakePct: output.command.intakePct,
      cmdFlags: output.command.flags,
      vbatMv: t?.vbatMv,
      ballCount: t?.ballCount,
      switchMask: t?.switchMask,
      statusFlags: t?.statusFlags,
      note: output.note,
    );
  }

  Map<String, Object?> toJson() => {
        't': tsMs,
        's': state,
        'f': fault,
        'l': leftPct,
        'r': rightPct,
        'i': intakePct,
        'cf': cmdFlags,
        if (vbatMv != null) 'vb': vbatMv,
        if (ballCount != null) 'bc': ballCount,
        if (switchMask != null) 'sw': switchMask,
        if (statusFlags != null) 'sf': statusFlags,
        if (note != null) 'n': note,
      };

  static FlightLogEntry fromJson(Map<String, dynamic> m) => FlightLogEntry(
        tsMs: (m['t'] as num).toInt(),
        state: m['s'] as String,
        fault: m['f'] as String,
        leftPct: (m['l'] as num).toInt(),
        rightPct: (m['r'] as num).toInt(),
        intakePct: (m['i'] as num).toInt(),
        cmdFlags: (m['cf'] as num).toInt(),
        vbatMv: (m['vb'] as num?)?.toInt(),
        ballCount: (m['bc'] as num?)?.toInt(),
        switchMask: (m['sw'] as num?)?.toInt(),
        statusFlags: (m['sf'] as num?)?.toInt(),
        note: m['n'] as String?,
      );
}

/// Fixed-capacity ring-buffer JSONL logger (~15 Hz * 120 s = 1800 entries default).
class FlightRecorder {
  final int maxEntries;
  final List<FlightLogEntry> _entries = <FlightLogEntry>[];

  FlightRecorder({this.maxEntries = 1800});

  int get length => _entries.length;
  List<FlightLogEntry> get entries => List.unmodifiable(_entries);

  void record(FsmTickInput input, FsmTickOutput output) {
    if (_entries.length >= maxEntries) {
      _entries.removeAt(0);
    }
    _entries.add(FlightLogEntry.fromTick(input, output));
  }

  void clear() => _entries.clear();

  String toJsonl() => _entries.map((e) => jsonEncode(e.toJson())).join('\n');

  static List<FlightLogEntry> parseJsonl(String jsonl) {
    final out = <FlightLogEntry>[];
    for (final line in jsonl.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      out.add(FlightLogEntry.fromJson(
          jsonDecode(trimmed) as Map<String, dynamic>));
    }
    return out;
  }
}

/// Motor polarity calibration config for DIY builders (R17).
class MotorPolarity {
  final bool invertLeft;
  final bool invertRight;
  final bool invertIntake;

  const MotorPolarity({
    this.invertLeft = false,
    this.invertRight = false,
    this.invertIntake = false,
  });

  CmdPacket apply(CmdPacket cmd) => CmdPacket(
        leftPct: invertLeft ? -cmd.leftPct : cmd.leftPct,
        rightPct: invertRight ? -cmd.rightPct : cmd.rightPct,
        intakePct: invertIntake ? -cmd.intakePct : cmd.intakePct,
        flags: cmd.flags,
      );
}
