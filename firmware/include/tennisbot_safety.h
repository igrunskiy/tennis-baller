#pragma once

#include <cmath>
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

/// Non-blocking HLK-LD2410C 24 GHz mmWave UART2 normal-mode frame parser (Arduino-free, host-testable).
/// Frame format: F4 F3 F2 F1 <len_lo> <len_hi> 0x02 0xAA <state> <mov_cm:u16> <mov_e> <stat_cm:u16>
///               <stat_e> <det_cm:u16> 0x55 0x00 F8 F7 F6 F5  (23 bytes total).
class Ld2410Parser {
 public:
  static constexpr uint32_t kStaleTimeoutMs = 500;

  void feed(uint8_t byte, uint32_t now_ms) {
    if (pos_ < 4) {
      static constexpr uint8_t kHdr[4] = {0xF4, 0xF3, 0xF2, 0xF1};
      if (byte == kHdr[pos_]) {
        buf_[pos_++] = byte;
      } else {
        pos_ = (byte == kHdr[0]) ? 1 : 0;
        if (pos_ == 1) buf_[0] = byte;
      }
      return;
    }
    buf_[pos_++] = byte;
    if (pos_ == 6) {
      payload_len_ = static_cast<uint16_t>(buf_[4] | (static_cast<uint16_t>(buf_[5]) << 8));
      if (payload_len_ < 13 || payload_len_ > 32) {
        pos_ = 0;
        return;
      }
    }
    if (pos_ >= 6 && pos_ == static_cast<size_t>(6 + payload_len_ + 4)) {
      const size_t t0 = static_cast<size_t>(6 + payload_len_);
      const bool trailer_ok = (buf_[t0] == 0xF8 && buf_[t0 + 1] == 0xF7 &&
                               buf_[t0 + 2] == 0xF6 && buf_[t0 + 3] == 0xF5);
      if (trailer_ok && buf_[6] == 0x02 && buf_[7] == 0xAA) {
        const uint8_t state = buf_[8];
        const uint16_t mov_cm = static_cast<uint16_t>(buf_[9] | (static_cast<uint16_t>(buf_[10]) << 8));
        const uint16_t stat_cm = static_cast<uint16_t>(buf_[12] | (static_cast<uint16_t>(buf_[13]) << 8));
        const uint16_t det_cm = static_cast<uint16_t>(buf_[15] | (static_cast<uint16_t>(buf_[16]) << 8));
        uint16_t raw_cm = 0;
        if (state != 0) {
          if (det_cm > 0) raw_cm = det_cm;
          if ((state & 0x01) != 0 && mov_cm > 0 && (raw_cm == 0 || mov_cm < raw_cm)) raw_cm = mov_cm;
          if ((state & 0x02) != 0 && stat_cm > 0 && (raw_cm == 0 || stat_cm < raw_cm)) raw_cm = stat_cm;
        }
        has_frame_ = true;
        last_frame_ms_ = now_ms;
        if (raw_cm == 0) {
          filt_cm_ = 0;
          closing_ = false;
        } else if (filt_cm_ == 0) {
          filt_cm_ = raw_cm;
          closing_ = true;
        } else {
          const uint16_t prev = filt_cm_;
          filt_cm_ = static_cast<uint16_t>((static_cast<uint32_t>(filt_cm_) + raw_cm + 1u) / 2u);
          closing_ = (raw_cm + 1u < prev);
        }
      }
      pos_ = 0;
    } else if (pos_ >= sizeof(buf_)) {
      pos_ = 0;
    }
  }

  bool is_live(uint32_t now_ms) const {
    return has_frame_ && (now_ms - last_frame_ms_) <= kStaleTimeoutMs;
  }

  uint16_t distance_cm(uint32_t now_ms) const {
    return is_live(now_ms) ? filt_cm_ : 0;
  }

  bool is_closing(uint32_t now_ms) const {
    return is_live(now_ms) && closing_;
  }

 private:
  uint8_t buf_[48]{};
  size_t pos_ = 0;
  uint16_t payload_len_ = 0;
  bool has_frame_ = false;
  uint32_t last_frame_ms_ = 0;
  uint16_t filt_cm_ = 0;
  bool closing_ = false;
};

/// Pure, Arduino-free ESP32 motor & safety controller (testable on Linux host).
/// Implements all red-team electrical, mechanical & protocol safety fixes:
/// - 250 ms BLE command watchdog (kWatchdogMs)
/// - 150 ms full-scale brake / 200 ms full-scale accel slew ramp (instant bypass on hard safety stops)
/// - Latched ESTOP (never auto-clears on bit0 == 0; requires explicit kCmdFlagEstopClear)
/// - Idempotent 1-bit toggling reset_epoch for ball_count reset
/// - 1000 ms sustained sag dwell < 9.9 V + latch until >= 10.5 V (NO vbat<3V bypass!)
/// - Leaf-on-IR non-brick: chute_jam cuts ONLY intake_pct=0 (drive stays live!); with INA219
///   intake_ma in (0, 1200) after 3x unjams -> sets kStatusIrFouled & keeps drive+intake running;
///   real stall (intake_ma >= 1800 for >= 400 ms) -> unjam/chute_jam (intake=0 only)
/// - Net reel-in protection: aborts/forbids reverse unjam whenever non-quarantined KW11 or radar is active
/// - Stuck-KW11 quarantine (>= 3000 ms closed -> masked out & kStatusSwQuarantined, auto-clears after >= 1000 ms open)
/// - Basket/kickstand interlock (kSwBasketOrStandOpen -> hard MotorOut{0,0,0})
/// - 24 GHz radar close veto (kSwRadarClose -> forward drive <= 0 instant cut, intake = 0, reverse allowed)
class SafetyController {
 public:
  explicit SafetyController(bool usb_bench_mode = false,
                            uint8_t basket_capacity = kDefaultBasketCapacity)
      : usb_bench_mode_(usb_bench_mode), basket_capacity_(basket_capacity) {}

  /// Boot-time universal pack auto-detection (18V tool pack, 4S 12.8V LiFePO4, or 3S LiPo).
  /// Call once at boot with an averaged VBAT reading:
  ///   > 15.20 V -> 5S 18V tool pack LVC (15.5 V / 16.5 V)
  ///   > 12.75 V (or prefer_lifepo4_12v == true) -> 4S 12.8V LiFePO4 LVC (10.8 V / 11.4 V;
  ///       safe across full 14.6 V down to mid-session 20% SoC restarts at ~12.2-12.7 V!)
  ///   <=12.75 V (when prefer_lifepo4_12v == false) -> 3S LiPo LVC (9.9 V / 10.5 V)
  void configure_battery_pack(uint16_t boot_vbat_mv, bool prefer_lifepo4_12v = false) {
    if (boot_vbat_mv > 15200) {
      batt_cutoff_mv_ = 15500;
      batt_recover_mv_ = 16500;
      is_18v_pack_ = true;
      is_lifepo4_pack_ = false;
    } else if (prefer_lifepo4_12v || boot_vbat_mv > 12750) {
      batt_cutoff_mv_ = 10800;
      batt_recover_mv_ = 11400;
      is_18v_pack_ = false;
      is_lifepo4_pack_ = true;
    } else {
      batt_cutoff_mv_ = kBatteryCutoffMv;
      batt_recover_mv_ = kBatteryRecoverMv;
      is_18v_pack_ = false;
      is_lifepo4_pack_ = false;
    }
  }

  uint16_t batt_cutoff_mv() const { return batt_cutoff_mv_; }
  uint16_t batt_recover_mv() const { return batt_recover_mv_; }
  bool is_18v_pack() const { return is_18v_pack_; }
  bool is_lifepo4_pack() const { return is_lifepo4_pack_; }

  /// Decrements ball count (e.g. after BallBoy confirms a launched ball exit)
  /// and recomputes basket_full_ cleanly.
  void decrement_ball_count() {
    if (ball_count_ > 0) {
      ball_count_--;
    }
    basket_full_ = (ball_count_ >= basket_capacity_);
  }

  /// Sets virtual bumper motor-current threshold (default 5500 mA for legacy MDD3A/INA219;
  /// 12000 mA for Rev Z11/Z15 Dual Mini VESC motor phase-current sum).
  void set_drive_bump_ma(uint16_t ma) { drive_bump_ma_ = ma; }
  uint16_t drive_bump_ma() const { return drive_bump_ma_; }

  /// True only when an active hard safety fault/interlock demands emergency braking (not normal idle pause).
  bool is_hard_safety_stop() const {
    return estop_latched_ || watchdog_stop_ || low_batt_latched_ ||
           ((last_switch_mask_ & kSwBasketOrStandOpen) != 0);
  }

  /// Sets ball count explicitly (e.g. manual load/sync in BallBoy mode).
  void set_ball_count(uint8_t count) {
    ball_count_ = count;
    basket_full_ = (ball_count_ >= basket_capacity_);
  }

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
      ir_fouled_ = false;
      ir_clear_active_ = false;
      unjam_attempts_ = 0;
      unjam_reversing_ = false;
      stall_active_ = false;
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
  /// `intake_ma = 0` indicates no INA219 intake sensor present.
  /// `total_ma >= drive_bump_ma_` sustained for >= 250 ms or `enc_stall_bump` (V10 Hall encoders)
  /// sets virtual bumper `kSwCurrentBump` (bit 5).
  /// When `radar_uart_live` is true, `radar_dist_cm` (from HLK-LD2410C UART) + `tof_l_cm`/`tof_r_cm`
  /// distinguish see-through tennis nets (<=38 cm with no ToF echo) from solid fences so wall sweeps
  /// run at full speed while nets still get zero-latency stealth-clamp / hard-cut.
  MotorOut step(uint32_t now_ms, uint16_t vbat_mv, uint8_t switch_mask,
                uint16_t intake_ma = 0, uint16_t total_ma = 0,
                bool enc_stall_bump = false,
                uint16_t radar_dist_cm = 0, uint8_t tof_l_cm = 0,
                uint8_t tof_r_cm = 0, bool radar_uart_live = false,
                bool radar_closing = true) {
    last_vbat_mv_ = vbat_mv;

    // Compute step dt for drive slew ramp
    uint32_t dt_ms = 0;
    if (!has_stepped_) {
      dt_ms = (has_received_cmd_ && now_ms >= last_cmd_ms_) ? (now_ms - last_cmd_ms_) : 0;
      has_stepped_ = true;
    } else if (now_ms >= last_step_ms_) {
      dt_ms = now_ms - last_step_ms_;
    }
    last_step_ms_ = now_ms;

    // 0. Stuck-KW11 quarantine (>= 3000 ms closed -> mask out; >= 1000 ms open -> auto-clear)
    const bool raw_left = (switch_mask & kSwLeftArm) != 0;
    const bool raw_right = (switch_mask & kSwRightArm) != 0;
    const bool eff_left = left_arm_.update(raw_left, now_ms);
    const bool eff_right = right_arm_.update(raw_right, now_ms);

    // 0b. Virtual drive bump: motor current (>= drive_bump_ma_ for >= 250 ms) OR Hall wheel stall -> kSwCurrentBump
    if (total_ma >= drive_bump_ma_) {
      if (!drive_bump_active_) {
        drive_bump_active_ = true;
        drive_bump_start_ms_ = now_ms;
      }
    } else {
      drive_bump_active_ = false;
    }
    const bool virtual_bump =
        enc_stall_bump || (drive_bump_active_ && ((now_ms - drive_bump_start_ms_) >= 250));

    uint8_t eff_switch_mask = switch_mask;
    if (left_arm_.quarantined) eff_switch_mask = static_cast<uint8_t>(eff_switch_mask & ~kSwLeftArm);
    if (right_arm_.quarantined) eff_switch_mask = static_cast<uint8_t>(eff_switch_mask & ~kSwRightArm);
    if (virtual_bump) eff_switch_mask = static_cast<uint8_t>(eff_switch_mask | kSwCurrentBump);
    last_switch_mask_ = eff_switch_mask;

    const bool any_eff_arm = eff_left || eff_right;
    const bool basket_or_stand_open = (eff_switch_mask & kSwBasketOrStandOpen) != 0;
    const bool radar_close = (eff_switch_mask & kSwRadarClose) != 0;

    // 1. Battery sag dwell (1000 ms) + hysteresis latch + Rev Z16 anti-chatter recovery hold (5 s on VESC/LiFePO4)
    if (!usb_bench_mode_) {
      if (!low_batt_latched_) {
        if (vbat_mv < batt_cutoff_mv_) {
          if (!sag_active_) {
            sag_active_ = true;
            sag_start_ms_ = now_ms;
          } else if ((now_ms - sag_start_ms_) >= kBatterySagDwellMs) {
            low_batt_latched_ = true;
            lvc_latched_at_ms_ = now_ms;
          }
        } else {
          sag_active_ = false;
        }
      } else if (vbat_mv >= batt_recover_mv_ &&
                 (lvc_recover_hold_ms_ == 0 || (now_ms - lvc_latched_at_ms_) >= lvc_recover_hold_ms_)) {
        low_batt_latched_ = false;
        sag_active_ = false;
      }
    }

    // 2. Throat IR ball counting (180 ms debounce), leaf-on-IR detection, INA219 stall & net-safe unjam
    const bool ir_blocked = (eff_switch_mask & kSwThroatIr) != 0;
    if (ir_fouled_) {
      // Auto-clear ir_fouled_ if IR reads open cleanly for >= 1000 ms
      if (!ir_blocked) {
        if (!ir_clear_active_) {
          ir_clear_active_ = true;
          ir_clear_start_ms_ = now_ms;
        } else if ((now_ms - ir_clear_start_ms_) >= 1000) {
          ir_fouled_ = false;
          ir_clear_active_ = false;
          unjam_attempts_ = 0;
        }
      } else {
        ir_clear_active_ = false;
      }
      prev_ir_blocked_ = ir_blocked;
      ir_block_active_ = false;
    } else {
      if (ir_blocked && !prev_ir_blocked_) {
        ir_block_active_ = true;
        ir_block_start_ms_ = now_ms;
        if (!has_counted_ball_ || (now_ms - last_ball_count_ms_) >= 180) {
          has_counted_ball_ = true;
          last_ball_count_ms_ = now_ms;
          if (ball_count_ < 255) ball_count_++;
          if (ball_count_ >= basket_capacity_) basket_full_ = true;
        }
      } else if (!ir_blocked) {
        ir_block_active_ = false;
        ir_block_start_ms_ = 0;
      }
      prev_ir_blocked_ = ir_blocked;
    }

    // 2b. V10-Low v5.0 INA219 intake current-spike ball counter (works with throat IR dropped;
    //     shares last_ball_count_ms_ debounce so v4.3 bots with throat IR never double-count).
    const bool intake_cmd_fwd = (last_cmd_.intake_pct >= 40) && !unjam_reversing_ && !chute_jam_latched_;
    if (intake_cmd_fwd) {
      if (!intake_running_) {
        intake_running_ = true;
        intake_run_start_ms_ = now_ms;
      }
      const bool past_inrush = (now_ms - intake_run_start_ms_) >= 350;
      const uint16_t spike_thresh =
          static_cast<uint16_t>((intake_baseline_ma_ + 300u > 750u) ? (intake_baseline_ma_ + 300u) : 750u);
      const bool in_spike = past_inrush && intake_ma >= spike_thresh && intake_ma < 1800;
      if (in_spike) {
        if (!ina_spike_active_) {
          ina_spike_active_ = true;
          ina_spike_start_ms_ = now_ms;
        }
      } else {
        if (ina_spike_active_) {
          const uint32_t dur_ms = now_ms - ina_spike_start_ms_;
          // Valid ball ramp transit (0.16 s nominal -> 40..360 ms pulse, strictly below 1800 mA stall)
          if (intake_ma < 1800 && dur_ms >= 40 && dur_ms <= 360) {
            if (!has_counted_ball_ || (now_ms - last_ball_count_ms_) >= 220) {
              has_counted_ball_ = true;
              last_ball_count_ms_ = now_ms;
              if (ball_count_ < 255) ball_count_++;
              if (ball_count_ >= basket_capacity_) basket_full_ = true;
            }
          }
          ina_spike_active_ = false;
        }
        // Track free-spinning roller baseline (100..620 mA) outside spikes & inrush
        if (past_inrush && intake_ma >= 100 && intake_ma <= 620) {
          intake_baseline_ma_ = static_cast<uint16_t>((7u * intake_baseline_ma_ + intake_ma) / 8u);
        }
      }
    } else {
      intake_running_ = false;
      ina_spike_active_ = false;
    }

    const bool auto_unjam = (last_cmd_.flags & kCmdFlagAutoUnjamEn) != 0;

    // Real motor stall detection via INA219 (intake_ma >= 1800 mA for >= 400 ms)
    if (intake_ma >= 1800) {
      if (!stall_active_) {
        stall_active_ = true;
        stall_start_ms_ = now_ms;
      }
    } else {
      stall_active_ = false;
    }
    const bool motor_stalled = stall_active_ && ((now_ms - stall_start_ms_) >= 400);

    // Net reel-in protection: immediately abort active reverse unjam on any active KW11 or radar close
    if (unjam_reversing_ && (any_eff_arm || radar_close)) {
      unjam_reversing_ = false;
    }

    if (motor_stalled && !unjam_reversing_ && !chute_jam_latched_) {
      if (auto_unjam && unjam_attempts_ < 3 && !any_eff_arm && !radar_close) {
        unjam_reversing_ = true;
        unjam_start_ms_ = now_ms;
        unjam_attempts_++;
        stall_active_ = false;
      } else if (!auto_unjam || unjam_attempts_ >= 3) {
        chute_jam_latched_ = true;
      }
    }

    if (!ir_fouled_ && ir_blocked && ir_block_active_ && (now_ms - ir_block_start_ms_) >= 2000) {
      // Near-full basket piling up at throat -> report BASKET_FULL, not CHUTE_JAM (R11)
      if (ball_count_ >= (basket_capacity_ * 8) / 10) {
        basket_full_ = true;
      } else if (auto_unjam && !unjam_reversing_ && !chute_jam_latched_) {
        if (unjam_attempts_ < 3) {
          // Forbid reverse unjam when any non-quarantined KW11 or radar close is active (net reel-in safety)
          if (!any_eff_arm && !radar_close) {
            unjam_reversing_ = true;
            unjam_start_ms_ = now_ms;
            unjam_attempts_++;
          }
        } else {
          // After 3x unjams, disambiguate leaf-on-IR vs real jam using INA219 when available:
          // intake_ma in (0, 1200) proves belt is spinning freely -> leaf fouling IR!
          if (intake_ma > 0 && intake_ma < 1200) {
            ir_fouled_ = true;
            ir_clear_active_ = false;
            unjam_attempts_ = 0;
          } else {
            chute_jam_latched_ = true;
          }
        }
      }
    }

    if (unjam_reversing_ && (now_ms - unjam_start_ms_) >= 550) {
      unjam_reversing_ = false;
      ir_block_active_ = ir_blocked;
      ir_block_start_ms_ = ir_blocked ? now_ms : 0;
    }

    // 3. Watchdog check (250 ms)
    watchdog_stop_ = !has_received_cmd_ || ((now_ms - last_cmd_ms_) > kWatchdogMs);

    // 4. Track urgent state change (effective switch hit, ball count, fault flags) for instant notify
    const uint8_t cur_sf = compute_status_flags();
    if (eff_switch_mask != last_notified_sw_ || ball_count_ != last_notified_balls_ ||
        cur_sf != last_notified_sf_) {
      urgent_telem_pending_ = true;
    }

    // 5. Instant hard safety cutoffs (bypass slew ramp completely!)
    // NOTE: chute_jam_latched_ is NOT here — it cuts ONLY intake_pct = 0 so drive stays live!
    if (estop_latched_ || watchdog_stop_ || low_batt_latched_ || basket_or_stand_open) {
      out_left_ = 0.0f;
      out_right_ = 0.0f;
      return MotorOut{0, 0, 0};
    }

    // 6. Compute motor targets
    int8_t target_l = last_cmd_.left_pct;
    int8_t target_r = last_cmd_.right_pct;
    int8_t target_i = chute_jam_latched_ ? 0 : last_cmd_.intake_pct;

    if (unjam_reversing_) {
      target_l = 0;
      target_r = 0;
      target_i = -80;
    } else if (!chute_jam_latched_ && (any_eff_arm || radar_close) &&
               (motor_stalled ||
                (!ir_fouled_ && ir_blocked && ir_block_active_ &&
                 (now_ms - ir_block_start_ms_) >= 2000 &&
                 ball_count_ < (basket_capacity_ * 8) / 10))) {
      // Blocked or motor-stalled near net/wall where reverse unjam is forbidden -> hold intake at 0
      target_i = 0;
    }

    // 7. 24 GHz radar close veto:
    //    - When UART2 LD2410C distance is live (`radar_uart_live == true`):
    //      * If VL53L1X ToF sees a solid fence (<120 cm), let the robot sweep along fences at full speed
    //        (only emergency-stopping on imminent <=18 cm radar collision or KW11 bumper hit).
    //      * If ToF sees open space (see-through tennis net!) and radar <= 38 cm (plus 450 ms hold to
    //        bridge LD2410C <15 cm min-range dropout): allow phone stealth-creep (clamped <=22% drive
    //        = 0.16 m/s, <=50% intake), or instant hard-cut (<=0, intake=0) if phone commands fast/100%!
    //    - Fallback when UART2 is absent/stale (`radar_uart_live == false`): binary GPIO-13 `radar_close`
    //      (<= 60 cm) stealth-creep (<=30% / <=50%) or hard-cut (0 / 0).
    const bool tof_sees_solid =
        tof_installed_ && ((tof_l_cm > 0 && tof_l_cm < 120) || (tof_r_cm > 0 && tof_r_cm < 120));
    bool apply_radar_veto = false;
    bool soft_net_clamp_only = false;
    int8_t stealth_drive_cap = 30;
    if (radar_uart_live) {
      const bool net_approach =
          tof_installed_ && (radar_dist_cm > 0) &&
          ((radar_dist_cm <= 34 && radar_closing) || radar_dist_cm <= 26);
      if (!tof_sees_solid && net_approach) {
        net_close_hold_until_ms_ = now_ms + 450u;
      }
      const bool net_hold_active =
          tof_installed_ && (net_close_hold_until_ms_ > 0) &&
          (static_cast<int32_t>(net_close_hold_until_ms_ - now_ms) >= 0);
      if (!tof_sees_solid && radar_dist_cm > 0 && radar_dist_cm <= 18) {
        // Imminent <=18 cm radar collision: ALWAYS enforce full veto (stealth <=22% or hard-cut 0%)!
        apply_radar_veto = true;
        stealth_drive_cap = 22;
      } else if (!tof_sees_solid && (net_approach || net_hold_active)) {
        // See-through net zone (when ToF is installed): instant net-safe stealth clamp (<=22%)
        apply_radar_veto = true;
        soft_net_clamp_only = true;
        stealth_drive_cap = 22;
      }
    } else if (radar_close) {
      apply_radar_veto = true;
      stealth_drive_cap = 30;
    }

    if (apply_radar_veto) {
      const bool stealth_creep =
          soft_net_clamp_only ||
          (target_l <= 45 && target_r <= 45 && target_i >= 0 && target_i <= 55 && !unjam_reversing_);
      if (stealth_creep) {
        if (target_l > stealth_drive_cap) target_l = stealth_drive_cap;
        if (target_r > stealth_drive_cap) target_r = stealth_drive_cap;
        if (target_i > 50) target_i = 50;
        if (out_left_ > static_cast<float>(stealth_drive_cap)) out_left_ = static_cast<float>(stealth_drive_cap);
        if (out_right_ > static_cast<float>(stealth_drive_cap)) out_right_ = static_cast<float>(stealth_drive_cap);
      } else {
        if (target_l > 0) target_l = 0;
        if (target_r > 0) target_r = 0;
        target_i = 0;
        if (out_left_ > 0.0f) out_left_ = 0.0f;
        if (out_right_ > 0.0f) out_right_ = 0.0f;
      }
    }

    // 8. Drive slew ramp: 150 ms full-scale brake/decel, 200 ms full-scale accel
    out_left_ = slew_channel(out_left_, target_l, dt_ms);
    out_right_ = slew_channel(out_right_, target_r, dt_ms);

    return MotorOut{
        clamp_pct(static_cast<int>(std::lround(out_left_))),
        clamp_pct(static_cast<int>(std::lround(out_right_))),
        target_i,
    };
  }

  bool has_urgent_telem() const { return urgent_telem_pending_; }
  uint8_t ball_count() const { return ball_count_; }
  uint8_t status_flags() const { return compute_status_flags(); }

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

  /// Backwards-compatible 8-byte telemetry packet appending optional 2x VL53L1X distances
  /// in cm (1..250 valid; 0 or 255 = absent/OOR), matching packages/tennisbot_core/lib/src/protocol.dart.
  static void encode_telemetry_with_tof(const TelemState& t, uint8_t tof_left_cm,
                                        uint8_t tof_right_cm, uint8_t out[8]) {
    encode_telemetry(t, out);
    out[6] = tof_left_cm;
    out[7] = tof_right_cm;
  }

  /// Backwards-compatible 12-byte V10-Low-Fixed v3.2 telemetry packet appending signed
  /// int16_le wheel encoder tick deltas (bytes 8..11) after the 8-byte header+ToF payload.
  /// When VL53L1X ToF sensors are unpopulated (Day-1 MVP), pass 0 for tof_left_cm/tof_right_cm.
  static void encode_telemetry_with_tof_and_enc(const TelemState& t, uint8_t tof_left_cm,
                                                uint8_t tof_right_cm,
                                                int16_t left_enc_delta,
                                                int16_t right_enc_delta,
                                                uint8_t out[12]) {
    encode_telemetry_with_tof(t, tof_left_cm, tof_right_cm, out);
    const uint16_t l_u16 = static_cast<uint16_t>(left_enc_delta);
    const uint16_t r_u16 = static_cast<uint16_t>(right_enc_delta);
    out[8] = static_cast<uint8_t>(l_u16 & 0xFF);
    out[9] = static_cast<uint8_t>((l_u16 >> 8) & 0xFF);
    out[10] = static_cast<uint8_t>(r_u16 & 0xFF);
    out[11] = static_cast<uint8_t>((r_u16 >> 8) & 0xFF);
  }

  /// Backwards-compatible 14-byte V10-Low-Fixed v5.1 Rev R telemetry packet appending
  /// 2x AS5600 wing-flex deflections (bytes 12..13, 0.5 deg/LSB, 0..120 = 0..60 deg, 0xFF = fault/absent).
  static void encode_telemetry_rev_r(const TelemState& t, uint8_t tof_left_cm,
                                     uint8_t tof_right_cm,
                                     int16_t left_enc_delta,
                                     int16_t right_enc_delta,
                                     uint8_t wing_l_halfdeg,
                                     uint8_t wing_r_halfdeg,
                                     uint8_t out[14]) {
    encode_telemetry_with_tof_and_enc(
        t, tof_left_cm, tof_right_cm, left_enc_delta, right_enc_delta, out);
    out[12] = wing_l_halfdeg;
    out[13] = wing_r_halfdeg;
  }

 private:
  struct ArmSwitchGuard {
    bool closed_active = false;
    uint32_t closed_start_ms = 0;
    bool open_active = false;
    uint32_t open_start_ms = 0;
    bool quarantined = false;

    bool update(bool raw_closed, uint32_t now_ms) {
      if (!quarantined) {
        if (raw_closed) {
          if (!closed_active) {
            closed_active = true;
            closed_start_ms = now_ms;
          } else if ((now_ms - closed_start_ms) >= 3000) {
            quarantined = true;
            closed_active = false;
            open_active = false;
          }
        } else {
          closed_active = false;
        }
      } else {
        if (!raw_closed) {
          if (!open_active) {
            open_active = true;
            open_start_ms = now_ms;
          } else if ((now_ms - open_start_ms) >= 1000) {
            quarantined = false;
            open_active = false;
            closed_active = false;
          }
        } else {
          open_active = false;
        }
      }
      return quarantined ? false : raw_closed;
    }
  };

  static float slew_channel(float cur, int8_t target, uint32_t dt_ms) {
    const float tgt = static_cast<float>(target);
    const float diff = tgt - cur;
    if (diff == 0.0f || dt_ms == 0) return cur;
    const bool braking = (std::fabs(tgt) < std::fabs(cur)) || ((tgt * cur) < 0.0f);
    const float rate_pct_per_ms = braking ? (100.0f / 150.0f) : (100.0f / 200.0f);
    const float max_delta = rate_pct_per_ms * static_cast<float>(dt_ms);
    if (std::fabs(diff) <= max_delta) return tgt;
    return cur + (diff > 0.0f ? max_delta : -max_delta);
  }

  uint8_t compute_status_flags() const {
    uint8_t sf = 0;
    if (estop_latched_) sf |= kStatusEstopLatched;
    if (watchdog_stop_) sf |= kStatusWatchdogStop;
    if (low_batt_latched_) sf |= kStatusLowBattLatched;
    if (chute_jam_latched_) sf |= kStatusChuteJam;
    if (basket_full_) sf |= kStatusBasketFull;
    if (reset_epoch_ack_) sf |= kStatusResetEpochAck;
    if (ir_fouled_) sf |= kStatusIrFouled;
    if (left_arm_.quarantined || right_arm_.quarantined) sf |= kStatusSwQuarantined;
    return sf;
  }

  bool usb_bench_mode_;
  uint8_t basket_capacity_;
  uint16_t batt_cutoff_mv_ = kBatteryCutoffMv;
  uint16_t batt_recover_mv_ = kBatteryRecoverMv;
  bool is_18v_pack_ = false;
  bool is_lifepo4_pack_ = false;

  RawCmd last_cmd_{};
  uint32_t last_cmd_ms_ = 0;
  bool has_received_cmd_ = false;

  bool has_stepped_ = false;
  uint32_t last_step_ms_ = 0;
  float out_left_ = 0.0f;
  float out_right_ = 0.0f;

  ArmSwitchGuard left_arm_{};
  ArmSwitchGuard right_arm_{};
  uint16_t drive_bump_ma_ = 5500;
  bool drive_bump_active_ = false;
  uint32_t drive_bump_start_ms_ = 0;
  bool tof_installed_ = true;

  bool estop_latched_ = false;
  bool watchdog_stop_ = true;
  bool low_batt_latched_ = false;
  bool sag_active_ = false;
  uint32_t sag_start_ms_ = 0;
  uint32_t lvc_latched_at_ms_ = 0;
  uint32_t lvc_recover_hold_ms_ = 0;

  bool prev_ir_blocked_ = false;
  bool ir_block_active_ = false;
  uint32_t ir_block_start_ms_ = 0;
  bool has_counted_ball_ = false;
  uint32_t last_ball_count_ms_ = 0;
  bool ir_fouled_ = false;
  bool ir_clear_active_ = false;
  uint32_t ir_clear_start_ms_ = 0;

  bool stall_active_ = false;
  uint32_t stall_start_ms_ = 0;

  bool intake_running_ = false;
  uint32_t intake_run_start_ms_ = 0;
  uint16_t intake_baseline_ma_ = 350;
  bool ina_spike_active_ = false;
  uint32_t ina_spike_start_ms_ = 0;
  uint32_t net_close_hold_until_ms_ = 0;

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

 public:
  void set_lvc_recover_hold_ms(uint32_t ms) { lvc_recover_hold_ms_ = ms; }
  void set_tof_installed(bool installed) { tof_installed_ = installed; }
};

}  // namespace tennisbot
