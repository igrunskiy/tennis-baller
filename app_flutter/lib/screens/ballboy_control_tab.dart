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
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        label: session.clickerPaired
                            ? 'CLICKER READY'
                            : 'CLICKER OFF',
                        color: session.clickerPaired
                            ? _opticYellow
                            : Colors.white54,
                      ),
                    ),
                  ],
                ),

                // Warning banners (limp-home battery or jam latched)
                if (session.limp11v1) ...[
                  const SizedBox(height: 12),
                  const _AlertBanner(
                    color: _safetyOrange,
                    icon: Icons.battery_alert,
                    title: 'LOW BATTERY LIMP MODE (< 11.1 V)',
                    subtitle: 'Tossing paused to protect battery. Drive home to recharge.',
                  ),
                ],
                if (session.jamLatched) ...[
                  const SizedBox(height: 12),
                  _AlertBanner(
                    color: const Color(0xFFFF3B30),
                    icon: Icons.warning_amber_rounded,
                    title: 'INTAKE / LAUNCHER JAM LATCHED',
                    subtitle: 'Check barrel mouth, then tap Clear Jam to resume.',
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

                // 3-Ball Magazine Card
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                            '${session.ballCount} / ${BallBoyProto.magazineCapacity} BALLS',
                            key: const Key('ballboy_magazine_count'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _opticYellow,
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
                          for (int i = 0;
                              i < BallBoyProto.magazineCapacity;
                              i++)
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
                                    BallBoyProto.magazineCapacity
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

                // Play Mode Toggle (Match-Safe vs Practice-Auto)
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
                        'PLAY MODE',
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
                            child: _ModeButton(
                              key: const Key('ballboy_mode_match'),
                              title: 'MATCH-SAFE',
                              subtitle: 'Clicker only',
                              selected:
                                  session.playMode == BallBoyPlayMode.matchSafe,
                              onTap: () =>
                                  session.setPlayMode(BallBoyPlayMode.matchSafe),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ModeButton(
                              key: const Key('ballboy_mode_practice'),
                              title: 'PRACTICE-AUTO',
                              subtitle: 'Auto after 4.5s',
                              selected: session.playMode ==
                                  BallBoyPlayMode.practiceAuto,
                              onTap: () => session
                                  .setPlayMode(BallBoyPlayMode.practiceAuto),
                            ),
                          ),
                        ],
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
                        const SizedBox(height: 8),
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

class _ModeButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _ModeButton({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0x26CCFF00) : const Color(0xFF0A0C10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? const Color(0xFFCCFF00) : const Color(0xFF2B313C),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: selected ? const Color(0xFFCCFF00) : Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: Colors.white60),
            ),
          ],
        ),
      ),
    );
  }
}
