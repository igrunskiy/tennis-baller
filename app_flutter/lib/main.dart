import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

import 'screens/ballboy_control_tab.dart';
import 'screens/court_vision_test_tab.dart';
import 'services/ballboy_session.dart';
import 'services/bot_controller.dart';
import 'services/ios_platform_bridge.dart';
import 'services/settings_store.dart';
import 'widgets/court_map_view.dart';

void main() {
  runApp(const TennisBotApp());
}

class TennisBotApp extends StatefulWidget {
  final BotController? controller;
  final BallBoySessionController? ballBoySession;
  final WatchBridgeClient? watchBridge;
  final int initialTabIndex;

  const TennisBotApp({
    super.key,
    this.controller,
    this.ballBoySession,
    this.watchBridge,
    this.initialTabIndex = 0,
  });

  @override
  State<TennisBotApp> createState() => _TennisBotAppState();
}

class _TennisBotAppState extends State<TennisBotApp> {
  late final BotController _ctrl;
  late final bool _ownsController;
  late final BallBoySessionController _ballBoySession;
  late final bool _ownsBallBoySession;
  StreamSubscription<LaunchTelem>? _launchTelemSub;
  late int _tabIndex;
  bool? _lastBallBoyDriving;

  void _syncBatteryToBallBoy() {
    final mv = _ctrl.latestTelem?.vbatMv;
    if (mv != null && mv > 0) {
      _ballBoySession.updateBatteryMv(mv);
    }
  }

  void _syncBallBoyCamera() {
    _ctrl.setBallBoyMagazineCapacity(_ballBoySession.magazineCapacity);
    if (_tabIndex != 3) return;
    final driving = _ballBoySession.dartActive;
    if (_lastBallBoyDriving == driving) return;
    _lastBallBoyDriving = driving;
    unawaited(_ctrl.applyBallBoyCameraProfile(driving: driving));
  }

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTabIndex;
    _ownsController = widget.controller == null;
    _ctrl = widget.controller ??
        BotController(settingsStore: SettingsStore.defaultSandbox());
    _ownsBallBoySession = widget.ballBoySession == null;
    _ballBoySession = widget.ballBoySession ??
        BallBoySessionController(
          onSendLaunchCmd: (cmd) => _ctrl.sendLaunchCmd(cmd.encode()),
          onResetBallCount: _ctrl.requestBallCountReset,
          watchBridge: widget.watchBridge ??
              (defaultTargetPlatform == TargetPlatform.iOS && !kIsWeb
                  ? IosWatchBridge()
                  : null),
        );
    _ctrl.setBallBoyMagazineCapacity(_ballBoySession.magazineCapacity);
    _launchTelemSub =
        _ctrl.launchTelemStream.listen(_ballBoySession.onLaunchTelem);
    _ctrl.addListener(_syncBatteryToBallBoy);
    _ballBoySession.addListener(_syncBallBoyCamera);
    if (_tabIndex == 3) {
      _syncBallBoyCamera();
    }
  }

  @override
  void dispose() {
    _launchTelemSub?.cancel();
    _ctrl.removeListener(_syncBatteryToBallBoy);
    _ballBoySession.removeListener(_syncBallBoyCamera);
    if (_ownsController) _ctrl.dispose();
    if (_ownsBallBoySession) _ballBoySession.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TennisBot',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF000000),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFCCFF00), // Optic yellow
          surface: Color(0xFF0A0A0A),
          error: Color(0xFFFF3B30),
        ),
      ),
      home: ListenableBuilder(
        listenable: _ctrl,
        builder: (context, _) {
          return Scaffold(
            backgroundColor: const Color(0xFF000000),
            appBar: AppBar(
              backgroundColor: const Color(0xFF000000),
              title: Text(_tabIndex == 3 ? 'OP-COURT POCKET' : 'TennisBot'),
              actions: [
                TextButton.icon(
                  onPressed: _ctrl.toggleConnection,
                  icon: Icon(
                    _ctrl.isConnected
                        ? Icons.bluetooth_connected
                        : Icons.bluetooth_disabled,
                    color: _ctrl.isConnected
                        ? const Color(0xFFCCFF00)
                        : Colors.grey,
                  ),
                  label: Text(
                    _ctrl.isConnected ? 'BLE OK' : 'Connect',
                    style: TextStyle(
                      color: _ctrl.isConnected
                          ? const Color(0xFFCCFF00)
                          : Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
            body: _tabIndex == 0
                ? CourtVisionTestTab(ctrl: _ctrl)
                : (_tabIndex == 1
                    ? _AutoHudTab(ctrl: _ctrl)
                    : (_tabIndex == 2
                        ? _ManualBenchTab(ctrl: _ctrl)
                        : BallBoyControlTab(
                            ctrl: _ctrl,
                            session: _ballBoySession,
                          ))),
            bottomNavigationBar: NavigationBar(
              backgroundColor: const Color(0xFF0A0A0A),
              selectedIndex: _tabIndex,
              onDestinationSelected: (i) {
                setState(() => _tabIndex = i);
                if (i == 2 && _ctrl.isConnected) _ctrl.enterManual();
                if (i == 3) {
                  _lastBallBoyDriving = null;
                  _syncBallBoyCamera();
                }
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.center_focus_strong),
                  label: 'Vision Test',
                ),
                NavigationDestination(
                  icon: Icon(Icons.sports_tennis),
                  label: 'Auto HUD',
                ),
                NavigationDestination(
                  icon: Icon(Icons.build_circle_outlined),
                  label: 'Manual / Bench',
                ),
                NavigationDestination(
                  icon: Icon(Icons.smart_toy_outlined),
                  label: 'BallBoy',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AutoHudTab extends StatelessWidget {
  final BotController ctrl;

  const _AutoHudTab({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final state = ctrl.fsm.state;
    final telem = ctrl.latestTelem;
    final isRunning = state == BotState.scan ||
        state == BotState.chase ||
        state == BotState.netStealth ||
        state == BotState.blindCoast ||
        state == BotState.avoidObstacle ||
        state == BotState.returningHome;
    final vbatStr =
        telem == null ? '--.- V' : '${(telem.vbatMv / 1000.0).toStringAsFixed(2)} V';

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 32).clamp(0.0, 2000.0),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _StatusPill(
                        label:
                            'TILT ${ctrl.currentImu.pitchDownDeg.toStringAsFixed(0)}°',
                        ok: ctrl.tiltWithinTolerance,
                      ),
                      _StatusPill(
                          label: vbatStr,
                          ok: !(telem?.lowBattLatched ?? false)),
                      _StatusPill(
                        label: 'LOG ${ctrl.recorder.length}',
                        ok: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Column(
                    children: [
                      Text(
                        '${telem?.ballCount ?? 0}',
                        style: const TextStyle(
                          fontSize: 56,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFCCFF00),
                        ),
                      ),
                      Text(
                        state.name.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 22,
                          letterSpacing: 1.5,
                          color: Colors.white,
                        ),
                      ),
                      if (ctrl.hasWheelEncoders)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'ODO ${ctrl.odometryDistanceM.toStringAsFixed(1)} m • ${ctrl.odometrySpeedMps.toStringAsFixed(2)} m/s',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            OutlinedButton.icon(
                              onPressed: ctrl.setHomeHere,
                              icon: Icon(
                                ctrl.fsm.homePose != null
                                    ? Icons.home
                                    : Icons.home_outlined,
                                size: 16,
                              ),
                              label: Text(
                                ctrl.fsm.homePose != null
                                    ? 'HOME SET (UPDATE)'
                                    : 'SET HOME BASELINE',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: ctrl.toggleNetMode,
                              icon: const Icon(Icons.linear_scale, size: 16),
                              label: Text(
                                ctrl.useParallelNetHug
                                    ? 'NET: SMOOTH HUG'
                                    : 'NET: STRAIGHT',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (ctrl.isSelfLocalizing)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A1D2E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF38BDF8)),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.explore,
                                  size: 18, color: Color(0xFF38BDF8)),
                              SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'LOOKING AROUND — FINDING COURT POSITION...',
                                  style: TextStyle(
                                    color: Color(0xFF38BDF8),
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (ctrl.needsOperatorPose)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1F120A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: const Color(0xFFFF9500), width: 1.4),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'COULD NOT IDENTIFY COURT POSITION — PAUSED',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xFFFF9500),
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Tap where the robot is on the map, pick facing direction, then confirm:',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 11.5),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 185,
                                child: CourtMapView(
                                  snapshot: ctrl.courtMapSnapshot,
                                  startPreset: ctrl.courtStartPreset,
                                  onCycleStartPreset: ctrl.cycleCourtStartPreset,
                                  onResetMap: ctrl.resetCourtMap,
                                  showHeader: false,
                                  onTapCourt: (xM, yM) =>
                                      ctrl.updateOperatorDraftPose(
                                          xM: xM, yM: yM),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  for (final dir in [
                                    ('Face Net', math.pi),
                                    ('Face Back', 0.0),
                                    ('Face Left', math.pi / 2),
                                    ('Face Right', -math.pi / 2),
                                  ])
                                    OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        minimumSize: const Size(0, 30),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () =>
                                          ctrl.updateOperatorDraftPose(
                                              thetaRad: dir.$2),
                                      child: Text(dir.$1,
                                          style: const TextStyle(fontSize: 11)),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFFCCFF00),
                                      foregroundColor: Colors.black,
                                    ),
                                    onPressed: () =>
                                        ctrl.confirmOperatorStartPose(),
                                    icon: const Icon(Icons.check, size: 18),
                                    label: const Text('CONFIRM START'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: ctrl.retrySelfLocalize,
                                    icon: const Icon(Icons.refresh, size: 16),
                                    label: const Text('SCAN AGAIN'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      if (ctrl.fsm.faultReason != FaultReason.none)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'FAULT: ${ctrl.fsm.faultReason.name}',
                            style: const TextStyle(
                                color: Color(0xFFFF3B30), fontSize: 16),
                          ),
                        ),
                      if (ctrl.protocolMismatch)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'FIRMWARE MISMATCH: bot v${ctrl.negotiatedProtocolVersion} != app v${BleSpec.protocolVersion}',
                            style: const TextStyle(
                                color: Color(0xFFFF3B30), fontSize: 14),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            'SPEED ${ctrl.driveMaxSpeedPct}%',
                            style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFCCFF00)),
                          ),
                          Expanded(
                            child: Slider(
                              value: ctrl.driveMaxSpeedPct.toDouble(),
                              min: 30,
                              max: 100,
                              divisions: 14,
                              activeColor: const Color(0xFFCCFF00),
                              onChanged: (v) =>
                                  ctrl.setDriveMaxSpeedPct(v.round()),
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 6,
                        children: [
                          for (final spd in [50, 85, 100])
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                minimumSize: const Size(44, 28),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                side: BorderSide(
                                  color: ctrl.driveMaxSpeedPct == spd
                                      ? const Color(0xFFCCFF00)
                                      : Colors.white24,
                                ),
                              ),
                              onPressed: () => ctrl.setDriveMaxSpeedPct(spd),
                              child: Text('$spd%',
                                  style: const TextStyle(fontSize: 11)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 54,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: isRunning
                                ? const Color(0xFFFF9500)
                                : const Color(0xFFCCFF00),
                            foregroundColor: Colors.black,
                          ),
                          onPressed: ctrl.isConnected && !ctrl.protocolMismatch
                              ? (isRunning ? ctrl.pauseAuto : ctrl.startAuto)
                              : null,
                          child: Text(
                            isRunning ? 'PAUSE' : 'START AUTO',
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFFF3B30),
                                side:
                                    const BorderSide(color: Color(0xFFFF3B30)),
                                minimumSize: const Size.fromHeight(48),
                              ),
                              onPressed: ctrl.fsm.state == BotState.fault &&
                                      ctrl.fsm.faultReason ==
                                          FaultReason.estopLatched
                                  ? ctrl.clearEstop
                                  : ctrl.triggerEstop,
                              child: Text(
                                ctrl.fsm.faultReason ==
                                        FaultReason.estopLatched
                                    ? 'CLEAR ESTOP'
                                    : 'ESTOP',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                              onPressed: ctrl.isConnected
                                  ? ctrl.requestBallCountReset
                                  : null,
                              child: const Text('RESET COUNT'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.outlined(
                            tooltip: 'Copy JSONL flight log',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(
                                  text: ctrl.exportFlightLogJsonl()));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Copied ${ctrl.recorder.length} JSONL log entries'),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy_all),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ManualBenchTab extends StatelessWidget {
  final BotController ctrl;

  const _ManualBenchTab({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final telem = ctrl.latestTelem;
    final cmd = ctrl.lastOutput?.command;
    final pol = ctrl.polarity;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: const Color(0xFF111111),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TELEM: vbat=${telem?.vbatMv ?? 0} mV | balls=${telem?.ballCount ?? 0} | '
                  'sw=0x${(telem?.switchMask ?? 0).toRadixString(16)} | '
                  'sf=0x${(telem?.statusFlags ?? 0).toRadixString(16)}',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  'CMD: ${cmd ?? "none"}',
                  style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Color(0xFFCCFF00)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFFF3B30),
            side: const BorderSide(color: Color(0xFFFF3B30)),
            minimumSize: const Size.fromHeight(44),
          ),
          onPressed: ctrl.fsm.state == BotState.fault &&
                  ctrl.fsm.faultReason == FaultReason.estopLatched
              ? ctrl.clearEstop
              : ctrl.triggerEstop,
          child: Text(
            ctrl.fsm.faultReason == FaultReason.estopLatched
                ? 'CLEAR ESTOP'
                : 'EMERGENCY STOP',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text('Drive Speed: ${ctrl.driveMaxSpeedPct}%',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Expanded(
              child: Slider(
                value: ctrl.driveMaxSpeedPct.toDouble(),
                min: 30,
                max: 100,
                divisions: 14,
                onChanged: (v) => ctrl.setDriveMaxSpeedPct(v.round()),
              ),
            ),
          ],
        ),
        Center(
          child: Builder(builder: (_) {
            final fwd = ctrl.driveMaxSpeedPct;
            final turn = (fwd * 0.75).round();
            final rev = (fwd * 0.85).round();
            return Column(
              children: [
                ElevatedButton(
                  onPressed: () => ctrl.setManualDrive(fwd, fwd),
                  child: Text('FWD ($fwd%)'),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ElevatedButton(
                      onPressed: () => ctrl.setManualDrive(-turn, turn),
                      child: const Text('LEFT'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFF3B30)),
                      onPressed: ctrl.stopManualAll,
                      child: const Text('STOP'),
                    ),
                    ElevatedButton(
                      onPressed: () => ctrl.setManualDrive(turn, -turn),
                      child: const Text('RIGHT'),
                    ),
                  ],
                ),
                ElevatedButton(
                  onPressed: () => ctrl.setManualDrive(-rev, -rev),
                  child: const Text('REV'),
                ),
              ],
            );
          }),
        ),
        const SizedBox(height: 12),
        Text('Intake: ${ctrl.manualIntake}%'),
        Slider(
          value: ctrl.manualIntake.toDouble(),
          min: -100,
          max: 100,
          divisions: 20,
          onChanged: (v) => ctrl.setManualIntake(v.round()),
        ),
        const Divider(),
        const Text('DIY Motor Polarity (R17)',
            style: TextStyle(fontWeight: FontWeight.bold)),
        SwitchListTile(
          title: const Text('Invert Left Drive'),
          value: pol.invertLeft,
          onChanged: (v) => ctrl.setPolarity(invertLeft: v),
        ),
        SwitchListTile(
          title: const Text('Invert Right Drive'),
          value: pol.invertRight,
          onChanged: (v) => ctrl.setPolarity(invertRight: v),
        ),
        SwitchListTile(
          title: const Text('Invert Intake'),
          value: pol.invertIntake,
          onChanged: (v) => ctrl.setPolarity(invertIntake: v),
        ),
        const Divider(),
        const Text('Gate 0a Field Tools (E1 Full-Res & E5 Sun Soak)',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('V8.8 Upright 0.439m / 15°'),
              selected: ctrl.settings.mountHeightM >= 0.36,
              onSelected: (_) =>
                  ctrl.setMountPreset(heightM: 0.439, pitchDownDeg: 15.0),
            ),
            ChoiceChip(
              label: const Text('Compact 0.30m / 21°'),
              selected: ctrl.settings.mountHeightM < 0.36,
              onSelected: (_) =>
                  ctrl.setMountPreset(heightM: 0.30, pitchDownDeg: 21.0),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('Snap 1920×1440'),
              onPressed: () async {
                final file = await ctrl.captureFullResSnapshot();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(file != null
                        ? 'Saved Documents/captures/$file'
                        : 'Requires live iOS camera session'),
                  ),
                );
              },
            ),
            OutlinedButton.icon(
              icon: Icon(ctrl.sunSoakActive ? Icons.stop : Icons.wb_sunny_outlined),
              label: Text(ctrl.sunSoakActive
                  ? 'Stop E5 Log (${ctrl.sunSoakSampleCount})'
                  : 'Start E5 Sun Soak'),
              onPressed: ctrl.toggleSunSoakLog,
            ),
            OutlinedButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: ctrl.exportSunSoakJsonl()));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(
                          'Copied ${ctrl.sunSoakSampleCount} E5 thermal samples')),
                );
              },
              child: const Text('Copy E5 Log'),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final bool ok;

  const _StatusPill({required this.label, required this.ok});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: ok ? const Color(0xFFCCFF00) : const Color(0xFFFF3B30)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: ok ? const Color(0xFFCCFF00) : const Color(0xFFFF3B30),
        ),
      ),
    );
  }
}
