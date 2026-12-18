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
    expect(ctrl1.settings.hardwareProfile, HardwareProfile.v10Low);
    expect(ctrl1.settings.basketCapacity, 30);
    ctrl1.setPolarity(invertLeft: true, invertIntake: true);
    ctrl1.setMountPreset(heightM: 0.454, pitchDownDeg: 27.0);
    ctrl1.setDriveMaxSpeedPct(100);
    ctrl1.setParallelNetHug(false);
    ctrl1.setHomeHere();
    expect(ctrl1.fsm.homePose, isNotNull);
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
    expect(ctrl2.fsm.geometry.pose.mountHeightM, 0.454);
    expect(ctrl2.fsm.geometry.pose.nominalPitchDownDeg, 27.0);
    expect(ctrl2.fsm.geometry.pose.funnelHalfWidthM, 0.203);
    expect(ctrl2.fsm.geometry.pose.wallWiperHalfWidthM, 0.213);
    expect(ctrl2.fsm.geometry.pose.rampLipForwardOffsetM, 0.005);
    expect(ctrl2.fsm.geometry.pose.intakeLateralOffsetM, 0.054);
    expect(ctrl2.settings.basketCapacity, 30);
    expect(ctrl2.driveMaxSpeedPct, 100);
    expect(ctrl2.fsm.driveMaxSpeedPct, 100);
    expect(ctrl2.useParallelNetHug, isFalse);
  });
}
