#pragma once

#include <cmath>
#include <stddef.h>
#include <stdint.h>

namespace tennisbot {

// -----------------------------------------------------------------------------
// V9-Compact-Peak (JSON v2.2) Hardware Constants & Pure Host-Testable Helpers
// -----------------------------------------------------------------------------

// VBAT resistor dividers into GPIO 34 (ADC1_CH6, 11 dB attenuation -> ~0..2.6 V linear band)
// V9: 82 kOhm / 10 kOhm -> 21.0 V (5S 18V/20V tool pack) maps to 2.28 V; 12.6 V (3S) maps to 1.37 V.
// V8: 47 kOhm / 10 kOhm -> 12.6 V (3S LiPo) maps to 2.21 V.
constexpr float kV9DividerRatio = (82.0f + 10.0f) / 10.0f;
constexpr float kV8DividerRatio = (47.0f + 10.0f) / 10.0f;

// I2C addresses & bus timeout (10 ms prevents loose external ToF cable from stalling 100 Hz safety loop)
constexpr uint8_t kIna219Addr = 0x40;
constexpr uint8_t kTofLeftAddr = 0x30;
constexpr uint8_t kTofRightAddr = 0x31;
constexpr uint16_t kI2cTimeoutMs = 10;

// V9-Compact-Peak basket capacity (50 balls nominal vs 20 balls on V8.8)
constexpr uint8_t kV9BasketCapacity = 50;

// HLK-LD2410C 24 GHz mmWave Radar (UART2 256000 baud, binary command protocol)
// Frame format: FD FC FB FA | uint16_le len | uint16_le cmd | payload... | 04 03 02 01
constexpr uint32_t kLd2410Baud = 256000;

// 1) Enable configuration mode (cmd 0x00FF, value 0x0001)
constexpr uint8_t kLd2410CmdEnableConfig[14] = {
    0xFD, 0xFC, 0xFB, 0xFA,
    0x04, 0x00,
    0xFF, 0x00, 0x01, 0x00,
    0x04, 0x03, 0x02, 0x01,
};

// 2) Set distance gate resolution to 0.20 m fine-gate mode (cmd 0x00AA, value 0x0001 = 0.20 m)
constexpr uint8_t kLd2410CmdSetFineGate020m[14] = {
    0xFD, 0xFC, 0xFB, 0xFA,
    0x04, 0x00,
    0xAA, 0x00, 0x01, 0x00,
    0x04, 0x03, 0x02, 0x01,
};

// 3) Set max moving gate = 3 (0.60 m), max static gate = 3 (0.60 m), unmanned timeout = 1 s (cmd 0x0060)
//    Aligns GPIO 13 hardware OUT digital veto with hardware_v9_apex_peak.json hw_veto_range_m = 0.60 m.
constexpr uint8_t kLd2410CmdSetVeto060m[30] = {
    0xFD, 0xFC, 0xFB, 0xFA,
    0x14, 0x00,
    0x60, 0x00,
    0x00, 0x00, 0x03, 0x00, 0x00, 0x00,  // Max moving gate = 3 (3 * 0.20 m = 0.60 m)
    0x01, 0x00, 0x03, 0x00, 0x00, 0x00,  // Max static gate = 3 (3 * 0.20 m = 0.60 m)
    0x02, 0x00, 0x01, 0x00, 0x00, 0x00,  // Unmanned duration = 1 s
    0x04, 0x03, 0x02, 0x01,
};

// 4) End configuration mode (cmd 0x00FE)
constexpr uint8_t kLd2410CmdEndConfig[12] = {
    0xFD, 0xFC, 0xFB, 0xFA,
    0x02, 0x00,
    0xFE, 0x00,
    0x04, 0x03, 0x02, 0x01,
};

/// Convert averaged ESP32 ADC pin millivolts to pack millivolts.
inline uint16_t adc_mv_to_vbat_mv(float pin_mv, float divider_ratio) {
  if (pin_mv <= 0.0f || divider_ratio <= 0.0f) return 0;
  const float mv = pin_mv * divider_ratio;
  if (mv >= 65535.0f) return 65535;
  return static_cast<uint16_t>(std::lround(mv));
}

/// Convert VL53L1X millimeter measurement to 8-byte BLE TELEM centimeter byte.
/// Protocol contract (protocol.dart): 1..250 cm valid; 0 = absent / timeout / out-of-range.
inline uint8_t tof_mm_to_telem_cm(uint16_t dist_mm, bool valid) {
  if (!valid || dist_mm < 40 || dist_mm > 2500) return 0;
  const uint16_t cm = static_cast<uint16_t>((dist_mm + 5) / 10);
  if (cm < 1) return 1;
  if (cm > 250) return 250;
  return static_cast<uint8_t>(cm);
}

}  // namespace tennisbot
