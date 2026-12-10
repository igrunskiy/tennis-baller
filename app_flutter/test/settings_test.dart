import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tennisbot_app/services/bot_controller.dart';
import 'package:tennisbot_app/services/settings_store.dart';

void main() {
  test('SettingsStore persists motor polarity and E1 camera mount presets', () {
    final tmpDir = Directory.systemTemp.createTempSync('tennisbot_settings_');
    addTearDown(() => tmpDir.deleteSync(recursive: true));
    final store = SettingsStore(File('${tmpDir.path}/settings.json'));

    final ctrl1 = BotController(
      transport: MockBotTransport(),
      settingsStore: store,
    );
    ctrl1.setPolarity(invertLeft: true, invertIntake: true);
    ctrl1.setMountPreset(heightM: 0.439, pitchDownDeg: 15.0);
    ctrl1.setDriveMaxSpeedPct(100);
    ctrl1.dispose();

    // New controller instance loads persisted settings from disk
    final ctrl2 = BotController(
      transport: MockBotTransport(),
      settingsStore: store,
    );
    addTearDown(ctrl2.dispose);
    expect(ctrl2.polarity.invertLeft, isTrue);
    expect(ctrl2.polarity.invertRight, isFalse);
    expect(ctrl2.polarity.invertIntake, isTrue);
    expect(ctrl2.fsm.geometry.pose.mountHeightM, 0.439);
    expect(ctrl2.fsm.geometry.pose.nominalPitchDownDeg, 15.0);
    expect(ctrl2.fsm.geometry.pose.funnelHalfWidthM, 0.206);
    expect(ctrl2.fsm.geometry.pose.wallWiperHalfWidthM, 0.206);
    expect(ctrl2.fsm.geometry.pose.rampLipForwardOffsetM, 0.055);
    expect(ctrl2.fsm.geometry.pose.intakeLateralOffsetM, 0.052);
    expect(ctrl2.driveMaxSpeedPct, 100);
    expect(ctrl2.fsm.driveMaxSpeedPct, 100);
  });
}
