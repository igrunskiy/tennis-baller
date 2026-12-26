import 'package:flutter/material.dart';
import 'package:tennisbot_core/tennisbot_core.dart';

import '../services/ballboy_session.dart';
import '../services/bot_controller.dart';

/// OP-COURT POCKET Rev 5 (BallBoy) sunlight-readable court control screen.
/// Wires directly into [BallBoySessionController] and [BotController] without
/// altering main TennisBot Picker tabs.
class BallBoyControlTab extends StatelessWidget {
  final BotController ctrl;
  final BallBoySessionController session;

  const BallBoyControlTab({
    super.key,
    required this.ctrl,
    required this.session,
  });

  static const _opticYellow = Color(0xFFCCFF00);
  static const _safetyOrange = Color(0xFFFF6B1A);
  static const _cardBg = Color(0xFF121418);
  static const _cardBorder = Color(0xFF262B34);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ctrl, session]),
      builder: (context, _) {
        final telem = ctrl.latestTelem;
        final vbatStr = telem == null
            ? '--.- V'
            : '${(telem.vbatMv / 1000.0).toStringAsFixed(2)} V';
        final bool isCloseRoll =
            session.targetReturnDistM < BallBoyProto.tossMinDistM;

        if (session.dockedLocked) {
          return _DockedCourtView(
            session: session,
            vbatStr: vbatStr,
            onUnlock: () => session.setDockedLocked(false),
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top telemetry & safety pills
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Pill(
                      icon: Icons.visibility_outlined,
                      label: session.requestedVisionHz ==
                              BallBoyProto.watchVisionHz
                          ? 'WATCH ${session.requestedVisionHz} Hz'
                          : 'ACTIVE ${session.requestedVisionHz} Hz',
                      color: session.requestedVisionHz ==
                              BallBoyProto.watchVisionHz
                          ? Colors.white70
                          : _opticYellow,
                    ),
                    _Pill(
                      icon: Icons.battery_charging_full,
                      label: vbatStr,
                      color: session.limp11v1 ? _safetyOrange : _opticYellow,
                    ),
                    InkWell(
                      onTap: () =>
                          session.setClickerPaired(!session.clickerPaired),
                      borderRadius: BorderRadius.circular(20),
                      child: _Pill(
                        icon: session.clickerPaired
                            ? Icons.watch_outlined
                            : Icons.watch_off_outlined,
                        label: session.clickerPaired
                            ? 'WRIST BAND READY'
                            : 'WRIST BAND OFF',
                        color: session.clickerPaired
                            ? _opticYellow
                            : Colors.white54,
                      ),
                    ),
                    _Pill(
                      icon: Icons.watch,
                      label: session.watchReachable
                          ? 'APPLE WATCH OK'
                          : (session.watchPaired
                              ? 'WATCH PAIRED'
                              : 'WATCH STANDBY'),
                      color: session.watchReachable
                          ? _opticYellow
                          : Colors.white54,
                    ),
                    if (session.lastActualRpm > 0 || session.isPilot1c)
                      _Pill(
                        icon: Icons.speed,
                        label: session.isPilot1c
                            ? '${session.lastActualRpm} RPM (OL)'
                            : '${session.lastActualRpm} RPM',
                        color: session.lastActualRpm > 0
                            ? _opticYellow
                            : Colors.white60,
                      ),
                  ],
                ),

                // Warning banners (limp-home battery or jam latched)
                if (session.limp11v1) ...[
                  const SizedBox(height: 12),
                  const _AlertBanner(
                    color: _safetyOrange,
                    icon: Icons.battery_alert,
                    title: 'LOW BATTERY LIMP MODE (< 10.2 V)',
                    subtitle: 'Tossing paused to protect battery. Drive home to recharge.',
                  ),
                ],
                if (session.jamLatched) ...[
                  const SizedBox(height: 12),
                  _AlertBanner(
                    color: const Color(0xFFFF3B30),
                    icon: Icons.warning_amber_rounded,
                    title: 'INTAKE / LAUNCHER JAM LATCHED',
                    subtitle: session.isPilot1c
                        ? 'Check barrel mouth, then tap Clear Jam.'
                        : 'Check barrel mouth, then press rear chassis button or Clear Jam.',
                    trailing: TextButton(
                      onPressed: session.clearJam,
                      child: const Text(
                        'CLEAR JAM',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 14),

                // Dynamic 2-Ball (Pilot #1C) / 3-Ball (Rev 7.2) Magazine Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'MAGAZINE',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              color: Colors.white60,
                            ),
                          ),
                          Text(
                            '${session.ballCount} / ${session.magazineCapacity} BALLS',
                            key: const Key('ballboy_magazine_count'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _opticYellow,
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const Key('ballboy_reset_balls'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white70,
                              side: const BorderSide(color: Colors.white24),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 30),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: session.resetBallCount,
                            icon: const Icon(Icons.refresh, size: 14),
                            label: const Text(
                              'RESET 0',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          ChoiceChip(
                            key: const Key('ballboy_profile_rev72'),
                            label: const Text('Rev 7.2 (3-Ball)'),
                            selected: !session.isPilot1c,
                            onSelected: (_) => session.setBuildProfile(
                              BallBoyBuildProfile.rev72ThreeBall,
                            ),
                          ),
                          ChoiceChip(
                            key: const Key('ballboy_profile_pilot1c'),
                            label: const Text('Pilot #1C (2-Ball)'),
                            selected: session.isPilot1c,
                            onSelected: (_) => session.setBuildProfile(
                              BallBoyBuildProfile.pilot1cTwoBall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            key: const Key('ballboy_dec_ball'),
                            tooltip: 'Remove 1 ball',
                            onPressed: session.ballCount > 0
                                ? () =>
                                    session.setBallCount(session.ballCount - 1)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          const SizedBox(width: 8),
                          for (int i = 0; i < session.magazineCapacity; i++)
                            Container(
                              width: 44,
                              height: 44,
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i < session.ballCount
                                    ? _opticYellow
                                    : const Color(0xFF1F242D),
                                border: Border.all(
                                  color: i < session.ballCount
                                      ? Colors.white
                                      : Colors.white24,
                                  width: 2,
                                ),
                              ),
                              child: i < session.ballCount
                                  ? const Icon(
                                      Icons.sports_tennis,
                                      color: Colors.black,
                                      size: 24,
                                    )
                                  : null,
                            ),
                          const SizedBox(width: 8),
                          IconButton(
                            key: const Key('ballboy_inc_ball'),
                            tooltip: 'Add 1 ball',
                            onPressed: session.ballCount <
                                    session.magazineCapacity
                                ? () =>
                                    session.setBallCount(session.ballCount + 1)
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        session.statusMessage,
                        key: const Key('ballboy_status_message'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 2-Button Wrist Band & Docked Screen Mode Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'WRIST BAND & DOCKED MODE',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: Colors.white60,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('ballboy_remote_ball'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _opticYellow,
                                side: BorderSide(
                                  color: _opticYellow.withValues(alpha: 0.6),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: () => session
                                  .handleRemoteCmd(BallBoyRemoteCmd.ball),
                              icon: const Icon(Icons.circle, size: 12),
                              label: const Text('BALL (Tap)'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('ballboy_remote_clear'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _safetyOrange,
                                side: BorderSide(
                                  color: _safetyOrange.withValues(alpha: 0.6),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: () => session.handleRemoteCmd(
                                BallBoyRemoteCmd.clearOrCancel,
                              ),
                              onLongPress: () => session.handleRemoteCmd(
                                BallBoyRemoteCmd.freezeToggle,
                              ),
                              icon: const Icon(Icons.horizontal_rule, size: 16),
                              label: const Text('CLEAR (Hold=Stop)'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            key: const Key('ballboy_screen_cool'),
                            label: const Text('Cool Dimmed (LED Bar)'),
                            selected: session.dockedScreenMode ==
                                BallBoyDockedScreenMode.coolDimmed,
                            onSelected: (_) => session.setDockedScreenMode(
                              BallBoyDockedScreenMode.coolDimmed,
                            ),
                          ),
                          ChoiceChip(
                            key: const Key('ballboy_screen_beacon'),
                            label: const Text('Sunlight Beacon'),
                            selected: session.dockedScreenMode ==
                                BallBoyDockedScreenMode.sunlightBeacon,
                            onSelected: (_) => session.setDockedScreenMode(
                              BallBoyDockedScreenMode.sunlightBeacon,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        key: const Key('ballboy_lock_docked'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1F2937),
                          foregroundColor: _opticYellow,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () => session.setDockedLocked(true),
                        icon: const Icon(Icons.lock_outline, size: 18),
                        label: const Text(
                          'LOCK INTO DOCKED MODE',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Return Distance & Safety Switches
                Material(
                  color: _cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: _cardBorder),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'RETURN DISTANCE & SAFETY',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: Colors.white60,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('Baseline Toss (11m)'),
                              selected: session.targetReturnDistM >= 11.0,
                              onSelected: (_) =>
                                  session.setTargetReturnDistM(12.5),
                            ),
                            ChoiceChip(
                              label: const Text('Service Toss (5m)'),
                              selected: session.targetReturnDistM >= 5.0 &&
                                  session.targetReturnDistM < 11.0,
                              onSelected: (_) =>
                                  session.setTargetReturnDistM(6.0),
                            ),
                            ChoiceChip(
                              label: const Text('Close Roll (3.5m)'),
                              selected: isCloseRoll,
                              onSelected: (_) =>
                                  session.setTargetReturnDistM(3.5),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                session.isPilot1c
                                    ? 'Open-Loop Speed Trim'
                                    : 'Wind / Damp Trim',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${session.previewCommandRpm} RPM',
                              key: const Key('ballboy_target_rpm_preview'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white60,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${session.tossTrimPct >= 0 ? '+' : ''}${session.tossTrimPct.round()}%',
                              key: const Key('ballboy_toss_trim_label'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _opticYellow,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          key: const Key('ballboy_toss_trim_slider'),
                          value: session.tossTrimPct.clamp(
                            -session.maxTossTrimPct,
                            session.maxTossTrimPct,
                          ),
                          min: -session.maxTossTrimPct,
                          max: session.maxTossTrimPct,
                          divisions: (session.maxTossTrimPct * 2).round(),
                          activeColor: _opticYellow,
                          onChanged: session.setTossTrimPct,
                        ),
                        const SizedBox(height: 4),
                        SwitchListTile.adaptive(
                          key: const Key('ballboy_facing_switch'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text('Player Facing Robot (Safety Gate)'),
                          subtitle: Text(
                            session.playerFacingRobot
                                ? 'Clear to toss or roll'
                                : 'Turned away — tossing blocked',
                            style: TextStyle(
                              color: session.playerFacingRobot
                                  ? Colors.white60
                                  : _safetyOrange,
                            ),
                          ),
                          value: session.playerFacingRobot,
                          activeThumbColor: _opticYellow,
                          onChanged: session.setPlayerFacingRobot,
                        ),
                        SwitchListTile.adaptive(
                          key: const Key('ballboy_fan_switch'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text('Phone Cooling Fan (4010)'),
                          subtitle: Text(
                            session.fanEnabled
                                ? 'Running for direct-sun thermal safety'
                                : 'Off',
                            style: const TextStyle(color: Colors.white60),
                          ),
                          value: session.fanEnabled,
                          activeThumbColor: _opticYellow,
                          onChanged: session.setFanEnabled,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Primary Court Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        key: const Key('ballboy_btn_dart'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1F2937),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: session.requestIntakeDart,
                        icon: const Icon(Icons.directions_run),
                        label: const Text(
                          'DART & SCOOP',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        key: const Key('ballboy_btn_toss'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _opticYellow,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => session.requestToss(
                          playerDistM: session.targetReturnDistM,
                          playerFacingRobot: session.playerFacingRobot,
                        ),
                        icon: Icon(
                          isCloseRoll
                              ? Icons.arrow_forward
                              : Icons.sports_tennis,
                        ),
                        label: Text(
                          isCloseRoll ? 'ROLL 1 BALL' : 'TOSS 1 BALL',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // Park Watch + Big Red STOP
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('ballboy_btn_park'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: const BorderSide(color: Colors.white30),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: session.setParkedWatch,
                        icon: const Icon(Icons.local_parking),
                        label: const Text('PARK (3 Hz)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        key: const Key('ballboy_btn_stop'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF3B30),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          session.emergencyStop();
                          ctrl.triggerEstop();
                        },
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text(
                          'STOP',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _Pill({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF14181F),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;

  const _AlertBanner({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _DockedCourtView extends StatelessWidget {
  final BallBoySessionController session;
  final String vbatStr;
  final VoidCallback onUnlock;

  const _DockedCourtView({
    required this.session,
    required this.vbatStr,
    required this.onUnlock,
  });

  @override
  Widget build(BuildContext context) {
    final bool isBeacon =
        session.dockedScreenMode == BallBoyDockedScreenMode.sunlightBeacon;

    Color bg;
    Color fg;
    String headline;
    if (session.jamLatched) {
      bg = isBeacon ? const Color(0xFFFF3B30) : const Color(0xFF0A0202);
      fg = isBeacon ? Colors.white : const Color(0xFFFF6B6B);
      headline = session.isPilot1c ? 'JAM — CLEAR IN APP' : 'JAM — PRESS REAR BTN';
    } else if (session.isPaused) {
      bg = isBeacon ? const Color(0xFFFF3B30) : const Color(0xFF080202);
      fg = isBeacon ? Colors.white : const Color(0xFFFF6B6B);
      headline = 'FROZEN';
    } else if (session.dartActive) {
      bg = isBeacon ? const Color(0xFF0EA5E9) : const Color(0xFF02060A);
      fg = isBeacon ? Colors.white : const Color(0xFF7DD3FC);
      headline = 'SCOOPING';
    } else if (session.limp11v1) {
      bg = isBeacon ? const Color(0xFFFF6B1A) : const Color(0xFF0A0502);
      fg = isBeacon ? Colors.black : const Color(0xFFFF9F43);
      headline = 'LOW BATTERY';
    } else {
      bg = isBeacon ? const Color(0xFFCCFF00) : const Color(0xFF030406);
      fg = isBeacon ? Colors.black : Colors.white54;
      headline = session.ballCount > 0 ? 'READY' : 'EMPTY';
    }

    return Container(
      key: const Key('ballboy_docked_view'),
      color: bg,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isBeacon
                      ? 'SUNLIGHT BEACON'
                      : 'COOL DIMMED • LED BAR + CHIRP ACTIVE',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: fg.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  headline,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (int i = 0; i < session.magazineCapacity; i++)
                      Container(
                        width: isBeacon ? 56 : 36,
                        height: isBeacon ? 56 : 36,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < session.ballCount
                              ? (isBeacon
                                  ? Colors.black
                                  : const Color(0xFF5A6E00))
                              : Colors.transparent,
                          border: Border.all(
                            color: fg.withValues(alpha: 0.55),
                            width: 2.5,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  '${session.ballCount} / ${session.magazineCapacity} BALLS • $vbatStr',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: fg.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  key: const Key('ballboy_unlock_docked'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: fg,
                    side: BorderSide(color: fg.withValues(alpha: 0.6)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  onPressed: onUnlock,
                  icon: const Icon(Icons.lock_open_outlined, size: 18),
                  label: const Text('UNLOCK SETUP'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
