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

// V9-Compact-Peak legacy basket capacity (50 balls) vs V10-Low-Fixed v4.2 honest capacity (30 balls, 28 nominal)
constexpr uint8_t kV9BasketCapacity = 50;
constexpr uint8_t kV10BasketCapacity = 75;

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

// -----------------------------------------------------------------------------
// V10-Low-Fixed v5.1 Rev Q Option A Built-In Hall Wheel Encoders (GPIO 36/39)
// -----------------------------------------------------------------------------
// 2x JGB37-520 12V 200-220 RPM built-in rear AB Hall encoders wired in 2-pin
// single-phase PCNT mode (3.3V VCC, external 10 kOhm pull-ups on input-only VP/VN).
// Companion BNO085 9-DoF hardware-fusion IMU on Wire0 I2C 0x4A @ 100 Hz.
constexpr int kPinEncLeftA = 36;   // ESP32 VP (input-only, external 10 kOhm pull-up)
constexpr int kPinEncRightA = 39;  // ESP32 VN (input-only, external 10 kOhm pull-up)
constexpr uint16_t kV10EncTicksPerWheelRev = 90;
constexpr float kV10EncMmPerTick = 4.01f;      // pi * 115 mm / 90 Hall e-steps
constexpr float kV10TrackWidthM = 0.320f;
constexpr float kV10MaxLinearSpeedMps = 1.50f; // Rev Y3: ~250 RPM on Ø115 mm gearless BLDC hub wheels (throttle <=0.74 m/s near balls/net)
constexpr float kV10MaxTicksPerSec = (kV10MaxLinearSpeedMps * 1000.0f) / kV10EncMmPerTick;
constexpr uint8_t kV10ImuBno085Addr = 0x4A;    // BNO085 9-DoF IMU (Wire0 I2C, 100 Hz local yaw lock)
constexpr uint8_t kTelemLenV32 = 12;

// V10-Low-Fixed v5.1 Rev R: Continuous Wing-Flex Hinge Sensing (0-45 deg, Wire1 + PCA9546A)
// Bus topology: 2x VL53L1X (0x30/0x31) sit DIRECTLY on Wire1 (zero mux latency/boot trap);
// PCA9546A (0x70) on Wire1 isolates ONLY the 2x external AS5600 (0x36): CH0=Left, CH1=Right.
// Reset mux register to 0x00 at boot; Wire0 (GPIO 23/4) stays 100% internal (INA219 + BNO085).
constexpr uint8_t kV10WingMuxPca9546aAddr = 0x70;
constexpr uint8_t kV10WingMuxChLeft = 0x01;        // PCA9546A CH0 bitmask
constexpr uint8_t kV10WingMuxChRight = 0x02;       // PCA9546A CH1 bitmask
constexpr uint8_t kV10WingAs5600Addr = 0x36;       // 12-bit non-contact magnetic rotary encoder (0.088 deg native)
constexpr uint8_t kTelemLenRevR = 14;              // 12-byte v3.2 TELEM + uint8 wing_l_halfdeg + uint8 wing_r_halfdeg
constexpr uint8_t kWingAngleFaultSentinel = 0xFF;  // Absent / I2C timeout / out-of-range sentinel
constexpr uint8_t kWingAngleMaxHalfDeg = 120;      // 60.0 deg clamp in 0.5 deg steps

/// Convert raw 12-bit AS5600 count (0..4095) into signed deflection degrees with
/// boot zero-tare, 0/360-deg modular unwrapping, and L/R sign (+1 or -1).
inline float as5600_raw_to_tuck_deg(uint16_t raw12, uint16_t zero_raw12, int8_t sign) {
  int32_t delta = static_cast<int32_t>(raw12 & 0x0FFF) - static_cast<int32_t>(zero_raw12 & 0x0FFF);
  if (delta > 2048) delta -= 4096;
  if (delta < -2048) delta += 4096;
  const float deg = (static_cast<float>(delta) * (360.0f / 4096.0f)) * (sign >= 0 ? 1.0f : -1.0f);
  return deg < 0.0f ? 0.0f : deg;
}

/// Encode continuous wing deflection (degrees) to 1-byte BLE TELEM (0.5 deg/LSB; 0xFF = fault).
inline uint8_t wing_deg_to_halfdeg(float deg, bool valid) {
  if (!valid || !std::isfinite(deg)) return kWingAngleFaultSentinel;
  if (deg <= 0.0f) return 0;
  const int32_t steps = static_cast<int32_t>(std::lround(deg * 2.0f));
  if (steps <= 0) return 0;
  if (steps >= kWingAngleMaxHalfDeg) return kWingAngleMaxHalfDeg;
  return static_cast<uint8_t>(steps);
}

/// Decode 1-byte BLE TELEM wing angle (0.5 deg/LSB) back to degrees (-1.0f on 0xFF fault).
inline float halfdeg_to_wing_deg(uint8_t encoded) {
  if (encoded == kWingAngleFaultSentinel || encoded > kWingAngleMaxHalfDeg) return -1.0f;
  return static_cast<float>(encoded) * 0.5f;
}

// Wheel-stall virtual bumper thresholds (active ONLY once encoder feedback is confirmed)
constexpr int8_t kEncStallMinCmdPct = 40;
constexpr uint32_t kEncStallDwellMs = 350;
constexpr uint32_t kEncCoastSignWindowMs = 250;

inline int16_t clamp_i16(int32_t v) {
  if (v < -32768) return -32768;
  if (v > 32767) return 32767;
  return static_cast<int16_t>(v);
}

/// Pure, host-testable single-phase Hall wheel encoder tracker for V10-Low-Fixed v3.2.
/// - Attributes signed direction from commanded motor polarity (preserving coasting sign for 250 ms)
/// - Accumulates signed int16_le deltas for 12-byte BLE TELEM
/// - Detects wheel stalls (|cmd| >= 40% with 0 ticks for >= 350 ms) ONLY when encoders are confirmed live
/// - Degrades gracefully (zero false trips, open-loop passthrough) if encoders are unpopulated.
class WheelEncoderTracker {
 public:
  void update(uint32_t now_ms, uint16_t raw_left_ticks, uint16_t raw_right_ticks,
              int8_t applied_left_pct, int8_t applied_right_pct) {
    if (raw_left_ticks > 0) {
      total_raw_left_ += raw_left_ticks;
    }
    if (raw_right_ticks > 0) {
      total_raw_right_ += raw_right_ticks;
    }

    const int8_t sign_l = resolve_sign(applied_left_pct, now_ms, last_sign_l_, last_nonzero_l_ms_);
    const int8_t sign_r = resolve_sign(applied_right_pct, now_ms, last_sign_r_, last_nonzero_r_ms_);

    last_signed_l_ = static_cast<int32_t>(raw_left_ticks) * sign_l;
    last_signed_r_ = static_cast<int32_t>(raw_right_ticks) * sign_r;
    telem_acc_l_ += last_signed_l_;
    telem_acc_r_ += last_signed_r_;

    // Stall detection per wheel (gated on confirmed encoder presence >= 3 raw ticks)
    const bool enc_live = has_encoder_feedback();
    stall_l_ = update_wheel_stall(enc_live, now_ms, raw_left_ticks, applied_left_pct,
                                  stall_l_active_, stall_l_start_ms_);
    stall_r_ = update_wheel_stall(enc_live, now_ms, raw_right_ticks, applied_right_pct,
                                  stall_r_active_, stall_r_start_ms_);
  }

  /// True once at least 3 pulses have been observed on either wheel (proves encoders are wired).
  bool has_encoder_feedback() const {
    return (total_raw_left_ >= 3) || (total_raw_right_ >= 3);
  }

  bool wheel_stalled() const { return stall_l_ || stall_r_; }
  int32_t last_signed_left() const { return last_signed_l_; }
  int32_t last_signed_right() const { return last_signed_r_; }
  uint32_t total_raw_left() const { return total_raw_left_; }
  uint32_t total_raw_right() const { return total_raw_right_; }

  /// Drains accumulated signed ticks into clamped int16_t deltas for 12-byte BLE TELEM.
  void consume_telem_deltas(int16_t& out_left, int16_t& out_right) {
    out_left = clamp_i16(telem_acc_l_);
    out_right = clamp_i16(telem_acc_r_);
    telem_acc_l_ = 0;
    telem_acc_r_ = 0;
  }

  void reset() {
    total_raw_left_ = 0;
    total_raw_right_ = 0;
    telem_acc_l_ = 0;
    telem_acc_r_ = 0;
    last_signed_l_ = 0;
    last_signed_r_ = 0;
    last_sign_l_ = 1;
    last_sign_r_ = 1;
    last_nonzero_l_ms_ = 0;
    last_nonzero_r_ms_ = 0;
    stall_l_active_ = false;
    stall_r_active_ = false;
    stall_l_ = false;
    stall_r_ = false;
  }

 private:
  static int8_t resolve_sign(int8_t applied_pct, uint32_t now_ms,
                             int8_t& last_sign, uint32_t& last_nonzero_ms) {
    if (applied_pct > 0) {
      last_sign = 1;
      last_nonzero_ms = now_ms;
      return 1;
    }
    if (applied_pct < 0) {
      last_sign = -1;
      last_nonzero_ms = now_ms;
      return -1;
    }
    // Coasting shortly after stop retains last commanded polarity
    if (last_nonzero_ms > 0 && (now_ms - last_nonzero_ms) <= kEncCoastSignWindowMs) {
      return last_sign;
    }
    return 1;
  }

  static bool update_wheel_stall(bool enc_live, uint32_t now_ms, uint16_t raw_ticks,
                                 int8_t applied_pct, bool& active, uint32_t& start_ms) {
    const int abs_pct = (applied_pct < 0) ? -static_cast<int>(applied_pct)
                                          : static_cast<int>(applied_pct);
    if (!enc_live || abs_pct < kEncStallMinCmdPct || raw_ticks > 0) {
      active = false;
      return false;
    }
    if (!active) {
      active = true;
      start_ms = now_ms;
      return false;
    }
    return (now_ms - start_ms) >= kEncStallDwellMs;
  }

  uint32_t total_raw_left_ = 0;
  uint32_t total_raw_right_ = 0;
  int32_t telem_acc_l_ = 0;
  int32_t telem_acc_r_ = 0;
  int32_t last_signed_l_ = 0;
  int32_t last_signed_r_ = 0;
  int8_t last_sign_l_ = 1;
  int8_t last_sign_r_ = 1;
  uint32_t last_nonzero_l_ms_ = 0;
  uint32_t last_nonzero_r_ms_ = 0;
  bool stall_l_active_ = false;
  uint32_t stall_l_start_ms_ = 0;
  bool stall_r_active_ = false;
  uint32_t stall_r_start_ms_ = 0;
  bool stall_l_ = false;
  bool stall_r_ = false;
};

/// Pure, host-testable closed-loop wheel velocity PI compensator (V10-Low-Fixed v3.2).
/// Keeps linear speed & straight-line heading locked from 3.05 kg dry -> 5.95 kg full (50 balls).
/// Safety guarantees:
/// - Passes through cmd_pct untouched when encoders are unpopulated (graceful Day-1/bench fallback)
/// - Never overrides a 0% safety stop and never flips the sign of cmd_pct
/// - Freezes integrator on wheel stall to prevent windup against walls/nets.
class WheelVelocityPI {
 public:
  static constexpr float kKp = 0.045f;          // % PWM per (ticks/s) error
  static constexpr float kKi = 0.120f;          // % PWM per tick integrated error
  static constexpr float kMaxTrimPct = 25.0f;   // bounded authority (+/-25% PWM)
  static constexpr float kMaxIntegPct = 20.0f;  // anti-windup clamp
  static constexpr float kVelFilterAlpha = 0.25f;

  int8_t step_channel(int8_t cmd_pct, int32_t signed_ticks, uint32_t dt_ms,
                      bool encoders_live, bool stalled, bool is_left) {
    float& filt_tps = is_left ? filt_tps_l_ : filt_tps_r_;
    float& integ = is_left ? integ_l_ : integ_r_;
    bool& primed = is_left ? primed_l_ : primed_r_;

    if (cmd_pct == 0) {
      filt_tps = 0.0f;
      integ = 0.0f;
      primed = false;
      return 0;
    }
    if (!encoders_live || dt_ms == 0) {
      return cmd_pct;
    }

    const float dt_s = static_cast<float>(dt_ms) * 0.001f;
    const float raw_tps = static_cast<float>(signed_ticks) / dt_s;
    if (!primed) {
      filt_tps = raw_tps;
      primed = true;
    } else {
      filt_tps = filt_tps + kVelFilterAlpha * (raw_tps - filt_tps);
    }

    const float target_tps = (static_cast<float>(cmd_pct) / 100.0f) * kV10MaxTicksPerSec;
    const float err_tps = target_tps - filt_tps;

    if (!stalled) {
      integ += kKi * err_tps * dt_s;
      if (integ > kMaxIntegPct) integ = kMaxIntegPct;
      if (integ < -kMaxIntegPct) integ = -kMaxIntegPct;
    }

    float trim = kKp * err_tps + integ;
    if (trim > kMaxTrimPct) trim = kMaxTrimPct;
    if (trim < -kMaxTrimPct) trim = -kMaxTrimPct;

    int out = static_cast<int>(std::lround(static_cast<float>(cmd_pct) + trim));
    // Never reverse sign or stop a nonzero commanded channel via PI trim alone
    if (cmd_pct > 0) {
      if (out < 1) out = 1;
      if (out > 100) out = 100;
    } else {
      if (out > -1) out = -1;
      if (out < -100) out = -100;
    }
    return static_cast<int8_t>(out);
  }

  void reset() {
    filt_tps_l_ = 0.0f;
    filt_tps_r_ = 0.0f;
    integ_l_ = 0.0f;
    integ_r_ = 0.0f;
    primed_l_ = false;
    primed_r_ = false;
  }

 private:
  float filt_tps_l_ = 0.0f;
  float filt_tps_r_ = 0.0f;
  float integ_l_ = 0.0f;
  float integ_r_ = 0.0f;
  bool primed_l_ = false;
  bool primed_r_ = false;
};

/// Pure, host-testable Rev R wing-flex tracker for 2x AS5600 on Wire1 PCA9546A (CH0=L, CH1=R).
/// Boot zero-tares both hinges, unwraps 0/360-deg wraparound, and emits 0xFF on sensor absence/fault.
class RevRWingFlexTracker {
 public:
  // Default sign: left wing tucks clockwise (+1), right wing mirrored (-1); configurable per mount.
  explicit RevRWingFlexTracker(int8_t left_sign = 1, int8_t right_sign = -1)
      : sign_l_(left_sign), sign_r_(right_sign) {}

  void tare_left(uint16_t raw12, bool ok) {
    ok_l_ = ok;
    zero_l_ = raw12 & 0x0FFF;
    last_l_halfdeg_ = ok ? 0 : kWingAngleFaultSentinel;
  }

  void tare_right(uint16_t raw12, bool ok) {
    ok_r_ = ok;
    zero_r_ = raw12 & 0x0FFF;
    last_r_halfdeg_ = ok ? 0 : kWingAngleFaultSentinel;
  }

  void update_left(uint16_t raw12, bool ok) {
    if (!ok || !ok_l_) {
      last_l_halfdeg_ = kWingAngleFaultSentinel;
      return;
    }
    const float deg = as5600_raw_to_tuck_deg(raw12, zero_l_, sign_l_);
    last_l_halfdeg_ = wing_deg_to_halfdeg(deg, true);
  }

  void update_right(uint16_t raw12, bool ok) {
    if (!ok || !ok_r_) {
      last_r_halfdeg_ = kWingAngleFaultSentinel;
      return;
    }
    const float deg = as5600_raw_to_tuck_deg(raw12, zero_r_, sign_r_);
    last_r_halfdeg_ = wing_deg_to_halfdeg(deg, true);
  }

  bool any_present() const { return ok_l_ || ok_r_; }
  uint8_t left_halfdeg() const { return last_l_halfdeg_; }
  uint8_t right_halfdeg() const { return last_r_halfdeg_; }

 private:
  int8_t sign_l_ = 1;
  int8_t sign_r_ = -1;
  bool ok_l_ = false;
  bool ok_r_ = false;
  uint16_t zero_l_ = 0;
  uint16_t zero_r_ = 0;
  uint8_t last_l_halfdeg_ = kWingAngleFaultSentinel;
  uint8_t last_r_halfdeg_ = kWingAngleFaultSentinel;
};

/// Pure, host-testable Rev Q 200 ms drive PWM slew limiter (protects Cytron MDD3A < 5 A peak).
/// Passes instant 0% immediately when emergency_stop is true.
class DriveSlewLimiter {
 public:
  static constexpr float kFullScaleRampMs = 200.0f;       // 0 -> 100% accel in 200 ms (0.5 %/ms)
  static constexpr float kFullScaleBrakeRampMs = 50.0f;   // Fast decel toward 0% (avoids triple-slew lag)

  void step(int8_t target_l, int8_t target_r, uint32_t dt_ms, bool emergency_stop,
            int8_t& out_l, int8_t& out_r) {
    if (emergency_stop) {
      cur_l_ = 0.0f;
      cur_r_ = 0.0f;
      out_l = 0;
      out_r = 0;
      return;
    }
    const float dt = (dt_ms > 0 ? static_cast<float>(dt_ms) : 10.0f);
    cur_l_ = ramp_channel(cur_l_, static_cast<float>(target_l), dt);
    cur_r_ = ramp_channel(cur_r_, static_cast<float>(target_r), dt);
    out_l = static_cast<int8_t>(std::lround(cur_l_));
    out_r = static_cast<int8_t>(std::lround(cur_r_));
  }

  void reset() {
    cur_l_ = 0.0f;
    cur_r_ = 0.0f;
  }

 private:
  static float ramp_channel(float cur, float tgt, float dt_ms) {
    // Same-sign deceleration toward 0 uses fast brake ramp; accel or sign reversal uses 200 ms inrush ramp.
    const bool braking_to_zero =
        (cur * tgt >= 0.0f) && (std::fabs(tgt) < std::fabs(cur));
    const float ramp_ms = braking_to_zero ? kFullScaleBrakeRampMs : kFullScaleRampMs;
    const float step = dt_ms * (100.0f / ramp_ms);
    const float d = tgt - cur;
    if (d > step) return cur + step;
    if (d < -step) return cur - step;
    return tgt;
  }
  float cur_l_ = 0.0f;
  float cur_r_ = 0.0f;
};

}  // namespace tennisbot

