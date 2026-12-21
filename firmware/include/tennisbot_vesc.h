#pragma once

#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstring>

#include "tennisbot_v9_hw.h"

namespace tennisbot {

// =============================================================================
// TennisBot v5.1 Rev Z11 — Quiet Gearless BLDC Hub-Motor Dual Mini VESC Driver
// =============================================================================
// Hardware contract (protocol/hardware_v10_low.json Rev Y3/Z11):
//   - 2x 4.5" (Ø115 mm) 15-pole-pair gearless Hall-sensored BLDC hub wheels
//     (90 Hall e-steps / wheel rev, 4.01 mm/tick, ~250 RPM @ 12.8V -> 1.50 m/s)
//   - Dual Mini VESC (FSESC 4.12 Mini / Makerbase DualFOC, sinusoidal FOC <45 dB)
//   - Single UART2 link (GPIO 16 RX / GPIO 17 TX @ 115200 baud):
//       Left hub  = Local UART VESC (direct)
//       Right hub = CAN-forwarded slave VESC (COMM_FORWARD_CAN, can_id = 1)
//   - Pure C++17 header: zero heap allocation, 100% host-testable in test_safety.cpp.
// =============================================================================

constexpr uint32_t kVescBaud = 115200;
constexpr int kPinVescRx = 16;          // ESP32 UART2 RX <- VESC TX
constexpr int kPinVescTx = 17;          // ESP32 UART2 TX -> VESC RX
constexpr int kPinRadarRxVescMode = 25; // ESP32 UART1 RX <- LD2410C TX (freed from Cytron MDD3A)
constexpr int kPinRadarTxVescMode = 26; // ESP32 UART1 TX -> LD2410C RX (freed from Cytron MDD3A)
constexpr uint8_t kVescRightCanId = 1;

// Hub motor electrical constants (Ø115 mm 15-pole-pair 4.5" BLDC hub motor)
constexpr uint8_t kVescPolePairs = 15;             // 6 * 15 = 90 Hall e-steps / wheel rev
constexpr float kVescWheelDiameterM = 0.115f;
constexpr float kVescWheelCircumferenceM = 3.14159265f * kVescWheelDiameterM;  // 0.36128 m
// 1.50 m/s / 0.36128 m/rev * 60 s/min * 15 pole_pairs = ~3736.7 ERPM
constexpr float kVescMaxErpm =
    (kV10MaxLinearSpeedMps / kVescWheelCircumferenceM) * 60.0f * static_cast<float>(kVescPolePairs);

constexpr float kVescNormalBrakeCurrentA = 4.0f;
constexpr float kVescEmergencyBrakeCurrentA = 8.0f;
constexpr int32_t kVescStopErpmThresh = 30;
constexpr uint32_t kVescParkReleaseMs = 1200;
constexpr uint32_t kVescPollTimeoutMs = 40;
constexpr uint32_t kVescOfflineTimeoutMs = 500;
constexpr int32_t kVescMaxPlausibleTachDelta = 2000;  // Guards against VESC power-cycle tach reset

// Standard VESC COMM_PACKET_ID values (VESC firmware 5.x / 6.x)
enum VescCommId : uint8_t {
  kVescCommGetValues = 4,
  kVescCommSetDuty = 5,
  kVescCommSetCurrent = 6,
  kVescCommSetCurrentBrake = 7,
  kVescCommSetRpm = 8,
  kVescCommAlive = 30,
  kVescCommForwardCan = 34,
};

/// Standard VESC CRC-16/XMODEM (poly 0x1021, init 0x0000).
inline uint16_t vesc_crc16(const uint8_t* data, size_t len) {
  uint16_t crc = 0;
  for (size_t i = 0; i < len; ++i) {
    crc ^= static_cast<uint16_t>(data[i]) << 8;
    for (int b = 0; b < 8; ++b) {
      if (crc & 0x8000u) {
        crc = static_cast<uint16_t>((crc << 1) ^ 0x1021u);
      } else {
        crc = static_cast<uint16_t>(crc << 1);
      }
    }
  }
  return crc;
}

inline void vesc_put_be32(uint8_t* dst, int32_t v) {
  const uint32_t u = static_cast<uint32_t>(v);
  dst[0] = static_cast<uint8_t>((u >> 24) & 0xFFu);
  dst[1] = static_cast<uint8_t>((u >> 16) & 0xFFu);
  dst[2] = static_cast<uint8_t>((u >> 8) & 0xFFu);
  dst[3] = static_cast<uint8_t>(u & 0xFFu);
}

inline int16_t vesc_get_be16(const uint8_t* src) {
  const uint16_t u = (static_cast<uint16_t>(src[0]) << 8) | static_cast<uint16_t>(src[1]);
  return static_cast<int16_t>(u);
}

inline int32_t vesc_get_be32(const uint8_t* src) {
  const uint32_t u = (static_cast<uint32_t>(src[0]) << 24) |
                     (static_cast<uint32_t>(src[1]) << 16) |
                     (static_cast<uint32_t>(src[2]) << 8) |
                     static_cast<uint32_t>(src[3]);
  return static_cast<int32_t>(u);
}

/// Frames a VESC binary UART packet (short 0x02 frame for <= 255 bytes).
/// Returns total framed byte length, or 0 on buffer overflow / invalid length.
inline size_t vesc_pack_frame(const uint8_t* payload, size_t payload_len,
                              uint8_t* out, size_t out_cap) {
  if (!payload || !out || payload_len == 0 || payload_len > 255) return 0;
  const size_t total = payload_len + 5;  // 0x02 + len + payload + crc(2) + 0x03
  if (total > out_cap) return 0;
  out[0] = 0x02;
  out[1] = static_cast<uint8_t>(payload_len);
  std::memcpy(&out[2], payload, payload_len);
  const uint16_t crc = vesc_crc16(payload, payload_len);
  out[2 + payload_len] = static_cast<uint8_t>((crc >> 8) & 0xFFu);
  out[3 + payload_len] = static_cast<uint8_t>(crc & 0xFFu);
  out[4 + payload_len] = 0x03;
  return total;
}

inline size_t vesc_pack_maybe_can(const uint8_t* inner, size_t inner_len,
                                  bool forward_can, uint8_t can_id,
                                  uint8_t* out, size_t out_cap) {
  if (!forward_can) {
    return vesc_pack_frame(inner, inner_len, out, out_cap);
  }
  if (inner_len + 2 > 32) return 0;
  uint8_t payload[32];
  payload[0] = kVescCommForwardCan;
  payload[1] = can_id;
  std::memcpy(&payload[2], inner, inner_len);
  return vesc_pack_frame(payload, inner_len + 2, out, out_cap);
}

inline size_t vesc_build_set_rpm(int32_t erpm, bool forward_can, uint8_t can_id,
                                 uint8_t* out, size_t out_cap) {
  uint8_t inner[5];
  inner[0] = kVescCommSetRpm;
  vesc_put_be32(&inner[1], erpm);
  return vesc_pack_maybe_can(inner, sizeof(inner), forward_can, can_id, out, out_cap);
}

inline size_t vesc_build_set_duty(float duty, bool forward_can, uint8_t can_id,
                                  uint8_t* out, size_t out_cap) {
  if (duty > 0.95f) duty = 0.95f;
  if (duty < -0.95f) duty = -0.95f;
  uint8_t inner[5];
  inner[0] = kVescCommSetDuty;
  vesc_put_be32(&inner[1], static_cast<int32_t>(std::lround(duty * 100000.0f)));
  return vesc_pack_maybe_can(inner, sizeof(inner), forward_can, can_id, out, out_cap);
}

inline size_t vesc_build_set_current_brake(float brake_amps, bool forward_can, uint8_t can_id,
                                           uint8_t* out, size_t out_cap) {
  if (brake_amps < 0.0f) brake_amps = 0.0f;
  if (brake_amps > 25.0f) brake_amps = 25.0f;
  uint8_t inner[5];
  inner[0] = kVescCommSetCurrentBrake;
  vesc_put_be32(&inner[1], static_cast<int32_t>(std::lround(brake_amps * 1000.0f)));
  return vesc_pack_maybe_can(inner, sizeof(inner), forward_can, can_id, out, out_cap);
}

inline size_t vesc_build_get_values(bool forward_can, uint8_t can_id,
                                    uint8_t* out, size_t out_cap) {
  const uint8_t inner[1] = {kVescCommGetValues};
  return vesc_pack_maybe_can(inner, sizeof(inner), forward_can, can_id, out, out_cap);
}

/// Decoded subset of VESC COMM_GET_VALUES telemetry.
struct VescValues {
  float temp_fet_c = 0.0f;
  float temp_motor_c = 0.0f;
  float avg_motor_current_a = 0.0f;
  float avg_input_current_a = 0.0f;
  float duty_now = 0.0f;
  int32_t erpm = 0;          // Signed electrical RPM
  uint16_t v_in_mv = 0;      // Pack voltage in mV
  int32_t tachometer = 0;    // Signed cumulative Hall e-steps (true 2-direction!)
  int32_t tachometer_abs = 0;
  uint8_t fault_code = 0;
  bool valid = false;
};

/// Decodes a validated VESC COMM_GET_VALUES payload (minimum 54 bytes).
inline bool vesc_decode_get_values(const uint8_t* payload, size_t len, VescValues& out) {
  if (!payload || len < 54 || payload[0] != kVescCommGetValues) return false;
  out.temp_fet_c = static_cast<float>(vesc_get_be16(&payload[1])) * 0.1f;
  out.temp_motor_c = static_cast<float>(vesc_get_be16(&payload[3])) * 0.1f;
  out.avg_motor_current_a = static_cast<float>(vesc_get_be32(&payload[5])) * 0.01f;
  out.avg_input_current_a = static_cast<float>(vesc_get_be32(&payload[9])) * 0.01f;
  // bytes 13..20: avg_id, avg_iq
  out.duty_now = static_cast<float>(vesc_get_be16(&payload[21])) * 0.001f;
  out.erpm = vesc_get_be32(&payload[23]);
  const int16_t v_in_x10 = vesc_get_be16(&payload[27]);
  out.v_in_mv = (v_in_x10 > 0) ? static_cast<uint16_t>(v_in_x10 * 100) : 0;
  // bytes 29..44: amp_hours, amp_hours_charged, watt_hours, watt_hours_charged
  out.tachometer = vesc_get_be32(&payload[45]);
  out.tachometer_abs = vesc_get_be32(&payload[49]);
  out.fault_code = payload[53];
  out.valid = true;
  return true;
}

/// Zero-allocation streaming VESC UART binary frame parser (short 0x02 & long 0x03).
class VescPacketParser {
 public:
  static constexpr size_t kMaxPayload = 128;

  void reset() {
    state_ = kWaitStart;
    expected_len_ = 0;
    pos_ = 0;
    crc_hi_ = 0;
    crc_lo_ = 0;
  }

  /// Feeds one UART byte. Returns true when a CRC-verified payload is ready via payload()/payload_len().
  bool feed(uint8_t byte) {
    switch (state_) {
      case kWaitStart:
        if (byte == 0x02) {
          state_ = kLenShort;
        } else if (byte == 0x03) {
          state_ = kLenLongHi;
        }
        return false;

      case kLenShort:
        if (byte == 0 || byte > kMaxPayload) {
          state_ = kWaitStart;
          return false;
        }
        expected_len_ = byte;
        pos_ = 0;
        state_ = kPayload;
        return false;

      case kLenLongHi:
        expected_len_ = static_cast<uint16_t>(byte) << 8;
        state_ = kLenLongLo;
        return false;

      case kLenLongLo:
        expected_len_ |= byte;
        if (expected_len_ == 0 || expected_len_ > kMaxPayload) {
          state_ = kWaitStart;
          return false;
        }
        pos_ = 0;
        state_ = kPayload;
        return false;

      case kPayload:
        buf_[pos_++] = byte;
        if (pos_ >= expected_len_) {
          state_ = kCrcHi;
        }
        return false;

      case kCrcHi:
        crc_hi_ = byte;
        state_ = kCrcLo;
        return false;

      case kCrcLo:
        crc_lo_ = byte;
        state_ = kEndByte;
        return false;

      case kEndByte: {
        state_ = kWaitStart;
        if (byte != 0x03) return false;
        const uint16_t rx_crc = (static_cast<uint16_t>(crc_hi_) << 8) | crc_lo_;
        const uint16_t calc_crc = vesc_crc16(buf_, expected_len_);
        return rx_crc == calc_crc;
      }
    }
    state_ = kWaitStart;
    return false;
  }

  const uint8_t* payload() const { return buf_; }
  size_t payload_len() const { return expected_len_; }

 private:
  enum State : uint8_t {
    kWaitStart = 0,
    kLenShort,
    kLenLongHi,
    kLenLongLo,
    kPayload,
    kCrcHi,
    kCrcLo,
    kEndByte,
  };
  State state_ = kWaitStart;
  uint16_t expected_len_ = 0;
  uint16_t pos_ = 0;
  uint8_t crc_hi_ = 0;
  uint8_t crc_lo_ = 0;
  uint8_t buf_[kMaxPayload] = {};
};

/// Pure host-testable Dual Mini VESC hub-motor controller + true 2-direction Hall tachometer odometry.
/// Handles:
///   - Left hub (direct UART) + Right hub (CAN-forwarded slave via COMM_FORWARD_CAN)
///   - Mirrored differential hub polarity (default invert_right = true)
///   - Closed-loop sinusoidal FOC ERPM drive + quiet active brake + zero-draw park release
///   - True signed 2-direction tachometer deltas (rollback on slopes counts NEGATIVE ticks!)
///   - Stall detection (gracefully inactive when no VESC is attached on USB bench)
class VescDualDriver {
 public:
  enum WheelSide : uint8_t {
    kSideNone = 0,
    kSideLeft = 1,
    kSideRight = 2,
  };

  explicit VescDualDriver(uint8_t right_can_id = kVescRightCanId,
                          bool invert_left = false,
                          bool invert_right = true)
      : right_can_id_(right_can_id),
        invert_left_(invert_left),
        invert_right_(invert_right) {}

  static int32_t pct_to_erpm(int8_t pct) {
    if (pct > 100) pct = 100;
    if (pct < -100) pct = -100;
    return static_cast<int32_t>(std::lround((static_cast<float>(pct) / 100.0f) * kVescMaxErpm));
  }

  /// Builds the UART drive command frames for both Left (direct) and Right (CAN-forwarded) hubs.
  /// Returns total bytes written into out_buf (concatenation of 2 complete VESC frames).
  size_t build_drive_frames(int8_t left_pct, int8_t right_pct, bool safety_cut,
                            uint32_t now_ms, uint8_t* out_buf, size_t out_cap) {
    last_cmd_left_pct_ = safety_cut ? 0 : left_pct;
    last_cmd_right_pct_ = safety_cut ? 0 : right_pct;

    const size_t n_l = build_wheel_cmd(
        last_cmd_left_pct_, safety_cut, /*forward_can=*/false, invert_left_,
        left_val_, left_stop_since_ms_, now_ms, out_buf, out_cap);
    if (n_l == 0) return 0;
    const size_t n_r = build_wheel_cmd(
        last_cmd_right_pct_, safety_cut, /*forward_can=*/true, invert_right_,
        right_val_, right_stop_since_ms_, now_ms, out_buf + n_l, out_cap - n_l);
    if (n_r == 0) return 0;
    return n_l + n_r;
  }

  /// Builds the next alternating COMM_GET_VALUES poll frame (Left direct / Right CAN) if ready.
  /// Returns 0 if a previous poll is still awaiting reply (< kVescPollTimeoutMs).
  size_t build_next_poll_frame(uint32_t now_ms, uint8_t* out_buf, size_t out_cap) {
    if (pending_poll_ != kSideNone) {
      if ((now_ms - pending_poll_ms_) < kVescPollTimeoutMs) {
        return 0;  // Wait for in-flight VESC reply so L/R never cross-contaminate
      }
      // Timed out -> clear pending and advance to the other wheel so an offline slave never starves master
      pending_poll_ = kSideNone;
    }
    const WheelSide side = poll_left_next_ ? kSideLeft : kSideRight;
    poll_left_next_ = !poll_left_next_;
    const bool fwd = (side == kSideRight);
    const size_t n = vesc_build_get_values(fwd, right_can_id_, out_buf, out_cap);
    if (n > 0) {
      pending_poll_ = side;
      pending_poll_ms_ = now_ms;
    }
    return n;
  }

  /// Feeds one UART RX byte from VESC. Updates Left or Right telemetry & signed tach odometry on valid frame.
  bool feed_rx_byte(uint8_t byte, uint32_t now_ms) {
    if (!parser_.feed(byte)) return false;
    VescValues v{};
    if (!vesc_decode_get_values(parser_.payload(), parser_.payload_len(), v)) return false;

    const WheelSide side = (pending_poll_ != kSideNone) ? pending_poll_ : kSideLeft;
    pending_poll_ = kSideNone;

    if (side == kSideLeft) {
      apply_wheel_values(v, invert_left_, now_ms, left_val_, has_left_tach_, prev_tach_l_,
                         telem_accum_l_, last_rx_left_ms_, last_cmd_left_pct_, stall_l_ms_);
    } else {
      apply_wheel_values(v, invert_right_, now_ms, right_val_, has_right_tach_, prev_tach_r_,
                         telem_accum_r_, last_rx_right_ms_, last_cmd_right_pct_, stall_r_ms_);
    }
    return true;
  }

  /// Consumes accumulated signed Hall e-step deltas since the last BLE TELEM packet (clamped int16_t).
  void consume_telem_deltas(int16_t& out_left, int16_t& out_right) {
    out_left = clamp_i16(telem_accum_l_);
    out_right = clamp_i16(telem_accum_r_);
    telem_accum_l_ = 0;
    telem_accum_r_ = 0;
  }

  bool has_feedback() const { return has_left_tach_ || has_right_tach_; }

  bool is_online(uint32_t now_ms) const {
    const bool l_ok = has_left_tach_ && ((now_ms - last_rx_left_ms_) <= kVescOfflineTimeoutMs);
    const bool r_ok = has_right_tach_ && ((now_ms - last_rx_right_ms_) <= kVescOfflineTimeoutMs);
    return l_ok || r_ok;
  }

  bool wheel_stalled() const {
    return has_feedback() && (stall_l_ms_ >= 400 || stall_r_ms_ >= 400);
  }

  uint16_t total_motor_current_ma() const {
    const float amps = std::fabs(left_val_.avg_motor_current_a) +
                       std::fabs(right_val_.avg_motor_current_a);
    const float ma = amps * 1000.0f;
    if (ma <= 0.0f) return 0;
    if (ma >= 65535.0f) return 65535;
    return static_cast<uint16_t>(std::lround(ma));
  }

  uint16_t v_in_mv() const {
    if (left_val_.valid && left_val_.v_in_mv > 0) return left_val_.v_in_mv;
    if (right_val_.valid && right_val_.v_in_mv > 0) return right_val_.v_in_mv;
    return 0;
  }

  const VescValues& left_values() const { return left_val_; }
  const VescValues& right_values() const { return right_val_; }
  bool any_vesc_fault() const {
    return (left_val_.valid && left_val_.fault_code != 0) ||
           (right_val_.valid && right_val_.fault_code != 0);
  }

 private:
  static int16_t clamp_i16(int32_t v) {
    if (v > 32767) return 32767;
    if (v < -32768) return -32768;
    return static_cast<int16_t>(v);
  }

  size_t build_wheel_cmd(int8_t pct, bool safety_cut, bool forward_can, bool invert,
                         const VescValues& val, uint32_t& stop_since_ms, uint32_t now_ms,
                         uint8_t* out, size_t cap) {
    if (safety_cut || (pct >= -1 && pct <= 1)) {
      if (stop_since_ms == 0) stop_since_ms = now_ms;
      const bool stopped = (!val.valid) ? ((now_ms - stop_since_ms) >= kVescParkReleaseMs)
                                        : (std::abs(val.erpm) < kVescStopErpmThresh &&
                                           (now_ms - stop_since_ms) >= 150);
      if (stopped || (now_ms - stop_since_ms) >= kVescParkReleaseMs) {
        return vesc_build_set_duty(0.0f, forward_can, right_can_id_, out, cap);
      }
      const float brake_a = safety_cut ? kVescEmergencyBrakeCurrentA : kVescNormalBrakeCurrentA;
      return vesc_build_set_current_brake(brake_a, forward_can, right_can_id_, out, cap);
    }
    stop_since_ms = 0;
    const int32_t signed_erpm = pct_to_erpm(pct) * (invert ? -1 : 1);
    return vesc_build_set_rpm(signed_erpm, forward_can, right_can_id_, out, cap);
  }

  static void apply_wheel_values(VescValues v, bool invert, uint32_t now_ms,
                                 VescValues& dst, bool& has_tach, int32_t& prev_tach,
                                 int32_t& accum, uint32_t& last_rx_ms,
                                 int8_t cmd_pct, uint32_t& stall_ms) {
    const int32_t sign = invert ? -1 : 1;
    v.erpm *= sign;
    v.tachometer *= sign;
    v.duty_now *= static_cast<float>(sign);

    const uint32_t dt_ms = (has_tach && now_ms >= last_rx_ms) ? (now_ms - last_rx_ms) : 0;
    int32_t d_tach = 0;
    if (!has_tach) {
      has_tach = true;
      prev_tach = v.tachometer;
    } else {
      d_tach = v.tachometer - prev_tach;
      prev_tach = v.tachometer;
      // Guard against VESC reboot/power-cycle resetting tachometer back to 0
      if (d_tach > kVescMaxPlausibleTachDelta || d_tach < -kVescMaxPlausibleTachDelta) {
        d_tach = 0;
      } else {
        accum += d_tach;
      }
    }

    if ((cmd_pct >= 25 || cmd_pct <= -25) && d_tach == 0 && std::abs(v.erpm) < kVescStopErpmThresh) {
      stall_ms += (dt_ms > 0 && dt_ms < 250) ? dt_ms : 20;
      if (stall_ms > 5000) stall_ms = 5000;
    } else {
      stall_ms = 0;
    }

    dst = v;
    last_rx_ms = now_ms;
  }

  uint8_t right_can_id_;
  bool invert_left_;
  bool invert_right_;

  VescPacketParser parser_;
  WheelSide pending_poll_ = kSideNone;
  uint32_t pending_poll_ms_ = 0;
  bool poll_left_next_ = true;

  VescValues left_val_;
  VescValues right_val_;
  bool has_left_tach_ = false;
  bool has_right_tach_ = false;
  int32_t prev_tach_l_ = 0;
  int32_t prev_tach_r_ = 0;
  int32_t telem_accum_l_ = 0;
  int32_t telem_accum_r_ = 0;
  uint32_t last_rx_left_ms_ = 0;
  uint32_t last_rx_right_ms_ = 0;
  uint32_t left_stop_since_ms_ = 0;
  uint32_t right_stop_since_ms_ = 0;
  int8_t last_cmd_left_pct_ = 0;
  int8_t last_cmd_right_pct_ = 0;
  uint32_t stall_l_ms_ = 0;
  uint32_t stall_r_ms_ = 0;
};

}  // namespace tennisbot
