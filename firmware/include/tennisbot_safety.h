#pragma once

#include <stdint.h>
#include "tennisbot_protocol.h"

namespace tennisbot {

struct RawCmd {
  int8_t left_pct = 0;
  int8_t right_pct = 0;
  int8_t intake_pct = 0;
  uint8_t flags = 0;
};

struct MotorOut {
  int8_t left_pct = 0;
  int8_t right_pct = 0;
  int8_t intake_pct = 0;
};

struct TelemState {
  uint16_t vbat_mv = 0;
  uint8_t switch_mask = 0;
  uint8_t ball_count = 0;
  uint8_t status_flags = 0;
  uint8_t seq = 0;
};

inline int8_t clamp_pct(int v) {
  if (v < -100) return -100;
  if (v > 100) return 100;
  return static_cast<int8_t>(v);
}

/// Pure, Arduino-free ESP32 motor & safety controller (testable on Linux host).
/// Implements all red-team electrical & protocol fixes:
/// - 450 ms BLE command watchdog
/// - Latched ESTOP (never auto-clears on bit0 == 0; requires explicit kCmdFlagEstopClear)
/// - Idempotent 1-bit toggling reset_epoch for ball_count reset
/// - 1000 ms sustained sag dwell < 9.9 V + latch until >= 10.5 V (NO vbat<3V bypass!)
/// - Throat IR ball counting, BASKET_FULL separation (never false CHUTE_JAM),
///   and 2 s jam -> 550 ms reverse unjam (max 3 retries -> latched CHUTE_JAM)
class SafetyController {
 public:
  explicit SafetyController(bool usb_bench_mode = false,
                            uint8_t basket_capacity = kDefaultBasketCapacity)
      : usb_bench_mode_(usb_bench_mode), basket_capacity_(basket_capacity) {}

  void on_ble_cmd(const uint8_t bytes[4], uint32_t now_ms) {
    last_cmd_.left_pct = clamp_pct(static_cast<int8_t>(bytes[0]));
    last_cmd_.right_pct = clamp_pct(static_cast<int8_t>(bytes[1]));
    last_cmd_.intake_pct = clamp_pct(static_cast<int8_t>(bytes[2]));
    last_cmd_.flags = bytes[3];
    last_cmd_ms_ = now_ms;
    has_received_cmd_ = true;

    // Latched ESTOP: latch on bit0, clear ONLY on explicit bit3 when bit0 is 0
    if (last_cmd_.flags & kCmdFlagEstopLatch) {
      estop_latched_ = true;
    } else if (last_cmd_.flags & kCmdFlagEstopClear) {
      estop_latched_ = false;
      chute_jam_latched_ = false;
      unjam_attempts_ = 0;
    }

    // Idempotent toggling reset_epoch (R14)
    const bool req_epoch = (last_cmd_.flags & kCmdFlagResetEpoch) != 0;
    if (req_epoch != reset_epoch_ack_) {
      reset_epoch_ack_ = req_epoch;
      ball_count_ = 0;
      basket_full_ = false;
    }
  }

  void on_ble_disconnect() {
    has_received_cmd_ = false;
    last_cmd_ = RawCmd{};
  }

  /// Steps safety logic and returns safe motor outputs.
  MotorOut step(uint32_t now_ms, uint16_t vbat_mv, uint8_t switch_mask) {
    last_vbat_mv_ = vbat_mv;
    last_switch_mask_ = switch_mask;

    // 1. Battery sag dwell (1000 ms) + 10.5 V hysteresis latch (R11)
    if (!usb_bench_mode_) {
      if (!low_batt_latched_) {
        if (vbat_mv < kBatteryCutoffMv) {
          if (!sag_active_) {
            sag_active_ = true;
            sag_start_ms_ = now_ms;
          } else if ((now_ms - sag_start_ms_) >= kBatterySagDwellMs) {
            low_batt_latched_ = true;
          }
        } else {
          sag_active_ = false;
        }
      } else if (vbat_mv >= kBatteryRecoverMv) {
        low_batt_latched_ = false;
        sag_active_ = false;
      }
    }

    // 2. Throat IR ball counting (180 ms debounce against flap/ball bounce) & jam/full check (R11)
    const bool ir_blocked = (switch_mask & kSwThroatIr) != 0;
    if (ir_blocked && !prev_ir_blocked_) {
      ir_block_start_ms_ = now_ms;
      if (!has_counted_ball_ || (now_ms - last_ball_count_ms_) >= 180) {
        has_counted_ball_ = true;
        last_ball_count_ms_ = now_ms;
        if (ball_count_ < 255) ball_count_++;
        if (ball_count_ >= basket_capacity_) basket_full_ = true;
      }
    } else if (!ir_blocked) {
      ir_block_start_ms_ = 0;
    }
    prev_ir_blocked_ = ir_blocked;

    const bool auto_unjam = (last_cmd_.flags & kCmdFlagAutoUnjamEn) != 0;
    if (ir_blocked && ir_block_start_ms_ > 0 && (now_ms - ir_block_start_ms_) >= 2000) {
      // Near-full basket piling up at throat -> report BASKET_FULL, not CHUTE_JAM (R11)
      if (ball_count_ >= (basket_capacity_ * 8) / 10) {
        basket_full_ = true;
      } else if (auto_unjam && !unjam_reversing_ && !chute_jam_latched_) {
        if (unjam_attempts_ < 3) {
          unjam_reversing_ = true;
          unjam_start_ms_ = now_ms;
          unjam_attempts_++;
        } else {
          chute_jam_latched_ = true;
        }
      }
    }

    if (unjam_reversing_ && (now_ms - unjam_start_ms_) >= 550) {
      unjam_reversing_ = false;
      ir_block_start_ms_ = ir_blocked ? now_ms : 0;
    }

    // 3. Watchdog check (450 ms)
    watchdog_stop_ = !has_received_cmd_ || ((now_ms - last_cmd_ms_) > kWatchdogMs);

    // 4. Track urgent state change (arm switch hit, ball count, fault flags) for instant notify
    const uint8_t cur_sf = compute_status_flags();
    if (switch_mask != last_notified_sw_ || ball_count_ != last_notified_balls_ ||
        cur_sf != last_notified_sf_) {
      urgent_telem_pending_ = true;
    }

    // 5. Hard safety cutoffs
    if (estop_latched_ || watchdog_stop_ || low_batt_latched_ || chute_jam_latched_) {
      return MotorOut{0, 0, 0};
    }

    if (unjam_reversing_) {
      return MotorOut{0, 0, -80};
    }

    return MotorOut{last_cmd_.left_pct, last_cmd_.right_pct, last_cmd_.intake_pct};
  }

  bool has_urgent_telem() const { return urgent_telem_pending_; }

  TelemState build_telemetry() {
    const uint8_t sf = compute_status_flags();
    last_notified_sw_ = last_switch_mask_;
    last_notified_balls_ = ball_count_;
    last_notified_sf_ = sf;
    urgent_telem_pending_ = false;
    return TelemState{
        last_vbat_mv_,
        last_switch_mask_,
        ball_count_,
        sf,
        seq_++,
    };
  }

  static void encode_telemetry(const TelemState& t, uint8_t out[6]) {
    out[0] = static_cast<uint8_t>(t.vbat_mv & 0xFF);
    out[1] = static_cast<uint8_t>((t.vbat_mv >> 8) & 0xFF);
    out[2] = t.switch_mask;
    out[3] = t.ball_count;
    out[4] = t.status_flags;
    out[5] = t.seq;
  }

 private:
  uint8_t compute_status_flags() const {
    uint8_t sf = 0;
    if (estop_latched_) sf |= kStatusEstopLatched;
    if (watchdog_stop_) sf |= kStatusWatchdogStop;
    if (low_batt_latched_) sf |= kStatusLowBattLatched;
    if (chute_jam_latched_) sf |= kStatusChuteJam;
    if (basket_full_) sf |= kStatusBasketFull;
    if (reset_epoch_ack_) sf |= kStatusResetEpochAck;
    return sf;
  }

  bool usb_bench_mode_;
  uint8_t basket_capacity_;

  RawCmd last_cmd_{};
  uint32_t last_cmd_ms_ = 0;
  bool has_received_cmd_ = false;

  bool estop_latched_ = false;
  bool watchdog_stop_ = true;
  bool low_batt_latched_ = false;
  bool sag_active_ = false;
  uint32_t sag_start_ms_ = 0;

  bool prev_ir_blocked_ = false;
  uint32_t ir_block_start_ms_ = 0;
  bool has_counted_ball_ = false;
  uint32_t last_ball_count_ms_ = 0;
  bool unjam_reversing_ = false;
  uint32_t unjam_start_ms_ = 0;
  uint8_t unjam_attempts_ = 0;
  bool chute_jam_latched_ = false;

  uint8_t ball_count_ = 0;
  bool basket_full_ = false;
  bool reset_epoch_ack_ = false;

  uint16_t last_vbat_mv_ = 0;
  uint8_t last_switch_mask_ = 0;
  uint8_t last_notified_sw_ = 0;
  uint8_t last_notified_balls_ = 0;
  uint8_t last_notified_sf_ = 0;
  bool urgent_telem_pending_ = false;
  uint8_t seq_ = 0;
};

}  // namespace tennisbot
