#pragma once
// AUTO-GENERATED from ballboy/protocol/ballboy_spec.json by ballboy/tools/sync_ballboy_spec.py — DO NOT EDIT BY HAND.

#include <stdint.h>

namespace ballboy {
namespace proto {

constexpr const char* kDeviceName = "TennisBot-BallBoy";
constexpr const char* kServiceUuid = "4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01";
constexpr const char* kCmdUuid = "4f540002-9c2d-4a12-8b3e-1f6c7d8e9a01";
constexpr const char* kTelemUuid = "4f540003-9c2d-4a12-8b3e-1f6c7d8e9a01";
constexpr const char* kProtoVerUuid = "4f540004-9c2d-4a12-8b3e-1f6c7d8e9a01";
constexpr const char* kLaunchCmdUuid = "4f540005-9c2d-4a12-8b3e-1f6c7d8e9a01";
constexpr const char* kLaunchTelemUuid = "4f540006-9c2d-4a12-8b3e-1f6c7d8e9a01";

constexpr uint32_t kWatchdogMs = 250;
constexpr uint8_t kLaunchCmdChecksumXor = 0xA5;

// LAUNCH_CMD mode_flags (byte 2)
constexpr uint8_t kLaunchFlagArm = 1;
constexpr uint8_t kLaunchFlagTiltUp = 2;
constexpr uint8_t kLaunchFlagRollMode = 4;
constexpr uint8_t kLaunchFlagFanOn = 8;
constexpr uint8_t kLaunchFlagIntakePull = 16;

// LAUNCH_TELEM status_flags (byte 4)
constexpr uint8_t kLaunchStatusArmed = 1;
constexpr uint8_t kLaunchStatusTiltedUp = 2;
constexpr uint8_t kLaunchStatusExitOk = 4;
constexpr uint8_t kLaunchStatusJam = 8;
constexpr uint8_t kLaunchStatusLimp11v1 = 16;
constexpr uint8_t kLaunchStatusDriveMutex = 32;

// Hardware & launcher invariants
constexpr uint8_t kMagazineCapacity = 3;
constexpr float kLaunchTiltDeg = 26.0f;
constexpr uint16_t kTrackWidthMm = 211;
constexpr uint16_t kMastHeightMm = 222;
constexpr float kCameraLensXMm = 91.7f;
constexpr float kCameraLensYMm = 54.0f;
constexpr float kCameraLensZMm = 289.1f;
constexpr float kCameraPitchDownDeg = 12.0f;

constexpr uint16_t kFlywheelMaxRpm = 7800;
constexpr uint16_t kFlywheelIntakeRpm = 1150;
constexpr uint16_t kFlywheelRollRpm = 1800;
constexpr uint16_t kFlywheelServiceRpm = 4000;
constexpr uint16_t kFlywheelBaselineRpm = 6500;
constexpr uint16_t kRpmWireScale = 50;

constexpr uint32_t kMinArmMs = 700;
constexpr uint32_t kShotCooldownMs = 1200;
constexpr uint32_t kExitConfirmWindowMs = 1900;
constexpr uint32_t kWarmHoldMs = 5000;
constexpr int8_t kDriveMutexPct = 10;

constexpr uint16_t kTossLimpMv = 10200;
constexpr uint16_t kDriveCutoffMv = 9900;
constexpr uint16_t kDriveRecoverMv = 10500;
constexpr uint32_t kSagDwellMs = 1000;

// Vision & rally safety
constexpr uint8_t kWatchVisionHz = 3;
constexpr uint8_t kActiveVisionHz = 15;
constexpr float kNetZoneMaxXM = 2.50f;
constexpr float kBallSettledSpeedMps = 0.35f;
constexpr float kBallSettledDwellSec = 1.50f;
constexpr float kRallyFastBallMps = 2.50f;
constexpr float kRacketSilenceMinSec = 4.50f;
constexpr float kPersonNetClearM = 2.50f;
constexpr float kPersonDartAbortM = 2.00f;
constexpr float kTossMinDistM = 5.00f;
constexpr float kAimToleranceDeg = 1.50f;

} // namespace proto
} // namespace ballboy
