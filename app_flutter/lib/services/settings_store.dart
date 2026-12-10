import 'dart:convert';
import 'dart:io';

import 'package:tennisbot_core/tennisbot_core.dart';

/// Persisted user & DIY hardware calibration settings (zero external plugins).
class AppSettings {
  final MotorPolarity polarity;
  final double mountHeightM;
  final double nominalPitchDownDeg;
  final int basketCapacity;
  final int driveMaxSpeedPct;

  const AppSettings({
    this.polarity = const MotorPolarity(),
    this.mountHeightM = 0.439,
    this.nominalPitchDownDeg = 15.0,
    this.basketCapacity = 20,
    this.driveMaxSpeedPct = 80,
  });

  CameraPose toCameraPose() => CameraPose.v88(
        mountHeightM: mountHeightM,
        nominalPitchDownDeg: nominalPitchDownDeg,
      );

  AppSettings copyWith({
    MotorPolarity? polarity,
    double? mountHeightM,
    double? nominalPitchDownDeg,
    int? basketCapacity,
    int? driveMaxSpeedPct,
  }) =>
      AppSettings(
        polarity: polarity ?? this.polarity,
        mountHeightM: mountHeightM ?? this.mountHeightM,
        nominalPitchDownDeg: nominalPitchDownDeg ?? this.nominalPitchDownDeg,
        basketCapacity: basketCapacity ?? this.basketCapacity,
        driveMaxSpeedPct:
            (driveMaxSpeedPct ?? this.driveMaxSpeedPct).clamp(30, 100),
      );

  Map<String, Object?> toJson() => {
        'invertLeft': polarity.invertLeft,
        'invertRight': polarity.invertRight,
        'invertIntake': polarity.invertIntake,
        'mountHeightM': mountHeightM,
        'nominalPitchDownDeg': nominalPitchDownDeg,
        'basketCapacity': basketCapacity,
        'driveMaxSpeedPct': driveMaxSpeedPct,
      };

  static AppSettings fromJson(Map<String, dynamic> m) => AppSettings(
        polarity: MotorPolarity(
          invertLeft: (m['invertLeft'] as bool?) ?? false,
          invertRight: (m['invertRight'] as bool?) ?? false,
          invertIntake: (m['invertIntake'] as bool?) ?? false,
        ),
        mountHeightM: (m['mountHeightM'] as num?)?.toDouble() ?? 0.439,
        nominalPitchDownDeg:
            (m['nominalPitchDownDeg'] as num?)?.toDouble() ?? 15.0,
        basketCapacity: (m['basketCapacity'] as num?)?.toInt() ?? 20,
        driveMaxSpeedPct:
            ((m['driveMaxSpeedPct'] as num?)?.toInt() ?? 80).clamp(30, 100),
      );
}

/// Zero-dependency JSON file store (uses iOS sandbox `$HOME/Documents/`).
class SettingsStore {
  final File file;

  SettingsStore(this.file);

  factory SettingsStore.defaultSandbox() {
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      final docs = Directory('$home/Documents');
      if (docs.existsSync()) {
        return SettingsStore(File('${docs.path}/tennisbot_settings.json'));
      }
    }
    return SettingsStore(
        File('${Directory.systemTemp.path}/tennisbot_settings.json'));
  }

  AppSettings loadSync() {
    try {
      if (!file.existsSync()) return const AppSettings();
      final raw = jsonDecode(file.readAsStringSync());
      if (raw is Map<String, dynamic>) {
        return AppSettings.fromJson(raw);
      }
    } catch (_) {}
    return const AppSettings();
  }

  void saveSync(AppSettings settings) {
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(jsonEncode(settings.toJson()));
    } catch (_) {}
  }
}
