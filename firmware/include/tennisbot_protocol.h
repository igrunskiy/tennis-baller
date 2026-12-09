#pragma once
// AUTO-GENERATED from protocol/tennisbot_spec.json by tools/sync_spec.py — DO NOT EDIT BY HAND.

#include <stdint.h>

namespace tennisbot {

constexpr uint8_t kProtocolVersion = 1;
constexpr const char* kDeviceName = "TennisBot";

constexpr const char* kServiceUuid = "4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01";
constexpr const char* kCmdUuid = "4f540002-9c2d-4a12-8b3e-1f6c7d8e9a01";
constexpr const char* kTelemUuid = "4f540003-9c2d-4a12-8b3e-1f6c7d8e9a01";
constexpr const char* kProtoVerUuid = "4f540004-9c2d-4a12-8b3e-1f6c7d8e9a01";

constexpr uint32_t kWatchdogMs = 450;
constexpr uint16_t kTelemPeriodMs = 250;
constexpr uint16_t kConnIntervalMinUnits = 6; // 7.5 ms
constexpr uint16_t kConnIntervalMaxUnits = 12; // 15.0 ms

// CMD flags (byte 3)
constexpr uint8_t kCmdFlagEstopLatch = 1;
constexpr uint8_t kCmdFlagResetEpoch = 2;
constexpr uint8_t kCmdFlagAutoUnjamEn = 4;
constexpr uint8_t kCmdFlagEstopClear = 8;

// TELEM switch_mask (byte 2)
constexpr uint8_t kSwLeftArm = 1;
constexpr uint8_t kSwRightArm = 2;
constexpr uint8_t kSwThroatIr = 4;

// TELEM status_flags (byte 4)
constexpr uint8_t kStatusEstopLatched = 1;
constexpr uint8_t kStatusWatchdogStop = 2;
constexpr uint8_t kStatusLowBattLatched = 4;
constexpr uint8_t kStatusChuteJam = 8;
constexpr uint8_t kStatusBasketFull = 16;
constexpr uint8_t kStatusResetEpochAck = 32;

// Battery & basket defaults (47k/10k divider -> linear ADC1 band, 1000 ms sag dwell)
constexpr uint16_t kBatteryCutoffMv = 9900;
constexpr uint16_t kBatteryRecoverMv = 10500;
constexpr uint32_t kBatterySagDwellMs = 1000;
constexpr uint8_t kDefaultBasketCapacity = 28;

} // namespace tennisbot
