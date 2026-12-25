// AUTO-GENERATED from ballboy/protocol/ballboy_spec.json by ballboy/tools/sync_ballboy_spec.py — DO NOT EDIT BY HAND.

class BallBoyProto {
  static const String deviceName = 'TennisBot-BallBoy';
  static const String serviceUuid = '4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01';
  static const String launchCmdUuid = '4f540005-9c2d-4a12-8b3e-1f6c7d8e9a01';
  static const String launchTelemUuid = '4f540006-9c2d-4a12-8b3e-1f6c7d8e9a01';

  static const int watchdogMs = 250;
  static const int launchCmdChecksumXor = 0xA5;

  static const int launchFlagArm = 1;
  static const int launchFlagTiltUp = 2;
  static const int launchFlagRollMode = 4;
  static const int launchFlagFanOn = 8;
  static const int launchFlagIntakePull = 16;

  static const int launchStatusArmed = 1;
  static const int launchStatusTiltedUp = 2;
  static const int launchStatusExitOk = 4;
  static const int launchStatusJam = 8;
  static const int launchStatusLimp11v1 = 16;
  static const int launchStatusDriveMutex = 32;

  static const int magazineCapacity = 3;
  static const double launchTiltDeg = 26.0;
  static const double cameraLensXM = 0.0917;
  static const double cameraLensYM = 0.0540;
  static const double cameraLensZM = 0.2891;
  static const double cameraPitchDownDeg = 12.0;
  static const int flywheelMaxRpm = 7800;
  static const int flywheelIntakeRpm = 1150;
  static const int flywheelRollRpm = 1800;
  static const int flywheelServiceRpm = 4000;
  static const int flywheelBaselineRpm = 6500;
  static const int rpmWireScale = 50;
  static const int minArmMs = 700;
  static const int shotCooldownMs = 1200;
  static const int warmHoldMs = 5000;
  static const int tossLimpMv = 10200;
  static const int driveCutoffMv = 9900;
  static const int driveRecoverMv = 10500;

  static const int watchVisionHz = 3;
  static const int activeVisionHz = 15;
  static const double racketSilenceMinSec = 4.50;
  static const double tossMinDistM = 5.00;
}
