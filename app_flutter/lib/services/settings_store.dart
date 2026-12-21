import 'dart:convert';
import 'dart:io';

import 'package:tennisbot_core/tennisbot_core.dart';

/// Supported TennisBot physical chassis / camera-pose profiles.
enum HardwareProfile {
  v10Low,
  v9ApexPeak,
  v88;

  String get label => switch (this) {
        HardwareProfile.v10Low => 'V10 Low',
        HardwareProfile.v9ApexPeak => 'V9 Peak',
        HardwareProfile.v88 => 'V8.8',
      };

  double get defaultMountHeightM => switch (this) {
        HardwareProfile.v10Low => 0.476,
        HardwareProfile.v9ApexPeak => 0.4517,
        HardwareProfile.v88 => 0.439,
      };

  double get defaultPitchDownDeg => switch (this) {
        HardwareProfile.v10Low => 27.0,
        HardwareProfile.v9ApexPeak => 15.0,
        HardwareProfile.v88 => 15.0,
      };

  int get defaultBasketCapacity => switch (this) {
        HardwareProfile.v10Low => 75,
        HardwareProfile.v9ApexPeak => 50,
        HardwareProfile.v88 => 20,
      };

  HardwareProfile get next => switch (this) {
        HardwareProfile.v10Low => HardwareProfile.v9ApexPeak,
        HardwareProfile.v9ApexPeak => HardwareProfile.v88,
        HardwareProfile.v88 => HardwareProfile.v10Low,
      };

  static HardwareProfile fromName(String? name) => switch (name) {
        'v10Low' => HardwareProfile.v10Low,
        'v9ApexPeak' => HardwareProfile.v9ApexPeak,
        'v88' => HardwareProfile.v88,
        _ => HardwareProfile.v10Low,
      };
}

/// Persisted user & DIY hardware calibration settings (zero external plugins).
class AppSettings {
  final HardwareProfile hardwareProfile;
  final MotorPolarity polarity;
  final double mountHeightM;
  final double nominalPitchDownDeg;
  final int basketCapacity;
  final int driveMaxSpeedPct;
  final bool useParallelNetHug;

  const AppSettings({
    this.hardwareProfile = HardwareProfile.v10Low,
    this.polarity = const MotorPolarity(),
    this.mountHeightM = 0.476,
    this.nominalPitchDownDeg = 27.0,
    this.basketCapacity = 75,
    this.driveMaxSpeedPct = 80,
    this.useParallelNetHug = true,
  });

  CameraPose toCameraPose({
    double hfovDeg = 106.0,
    double vfovDeg = 86.0,
  }) =>
      switch (hardwareProfile) {
        HardwareProfile.v10Low => CameraPose.v10Low(
            mountHeightM: mountHeightM,
            nominalPitchDownDeg: nominalPitchDownDeg,
            hfovDeg: hfovDeg,
            vfovDeg: vfovDeg,
          ),
        HardwareProfile.v9ApexPeak => CameraPose.v9ApexPeak(
            mountHeightM: mountHeightM,
            nominalPitchDownDeg: nominalPitchDownDeg,
            hfovDeg: hfovDeg,
            vfovDeg: vfovDeg,
          ),
        HardwareProfile.v88 => CameraPose.v88(
            mountHeightM: mountHeightM,
            nominalPitchDownDeg: nominalPitchDownDeg,
            hfovDeg: hfovDeg,
            vfovDeg: vfovDeg,
          ),
      };

  AppSettings copyWith({
    HardwareProfile? hardwareProfile,
    MotorPolarity? polarity,
    double? mountHeightM,
    double? nominalPitchDownDeg,
    int? basketCapacity,
    int? driveMaxSpeedPct,
    bool? useParallelNetHug,
  }) =>
      AppSettings(
        hardwareProfile: hardwareProfile ?? this.hardwareProfile,
        polarity: polarity ?? this.polarity,
        mountHeightM: mountHeightM ?? this.mountHeightM,
        nominalPitchDownDeg: nominalPitchDownDeg ?? this.nominalPitchDownDeg,
        basketCapacity: basketCapacity ?? this.basketCapacity,
        driveMaxSpeedPct:
            (driveMaxSpeedPct ?? this.driveMaxSpeedPct).clamp(30, 100),
        useParallelNetHug: useParallelNetHug ?? this.useParallelNetHug,
      );

  Map<String, Object?> toJson() => {
        'hardwareProfile': hardwareProfile.name,
        'invertLeft': polarity.invertLeft,
        'invertRight': polarity.invertRight,
        'invertIntake': polarity.invertIntake,
        'mountHeightM': mountHeightM,
        'nominalPitchDownDeg': nominalPitchDownDeg,
        'basketCapacity': basketCapacity,
        'driveMaxSpeedPct': driveMaxSpeedPct,
        'useParallelNetHug': useParallelNetHug,
      };

  static AppSettings fromJson(Map<String, dynamic> m) {
    final prof = HardwareProfile.fromName(m['hardwareProfile'] as String?);
    return AppSettings(
      hardwareProfile: prof,
      polarity: MotorPolarity(
        invertLeft: (m['invertLeft'] as bool?) ?? false,
        invertRight: (m['invertRight'] as bool?) ?? false,
        invertIntake: (m['invertIntake'] as bool?) ?? false,
      ),
      mountHeightM:
          (m['mountHeightM'] as num?)?.toDouble() ?? prof.defaultMountHeightM,
      nominalPitchDownDeg:
          (m['nominalPitchDownDeg'] as num?)?.toDouble() ??
              prof.defaultPitchDownDeg,
      basketCapacity:
          (m['basketCapacity'] as num?)?.toInt() ?? prof.defaultBasketCapacity,
      driveMaxSpeedPct:
          ((m['driveMaxSpeedPct'] as num?)?.toInt() ?? 80).clamp(30, 100),
      useParallelNetHug: (m['useParallelNetHug'] as bool?) ?? true,
    );
  }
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
