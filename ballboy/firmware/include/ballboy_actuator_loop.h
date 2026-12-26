#pragma once
// BallBoy Mini (OP-COURT POCKET Rev 7.1) Arduino-free Actuator, Sled, Stall, Tilt & Pause Loop.
// Extracted from ballboy/firmware/src/main.cpp for 100% deterministic C++17 host unit testing.

#include <algorithm>
#include <cmath>
#include <cstdint>

#include "ballboy_launcher_safety.h"

namespace ballboy {

#ifdef BALLBOY_PILOT_CRANK_KICKER
// Pilot #1C updated DS3218 4-bar IK (R_horn=19.0 mm, L_link=69.0 mm -> full -10..+35 deg range!):
constexpr uint16_t kTiltPickupUs = 946;   // -8 deg barrel -> -149.9 deg servo
constexpr uint16_t kTiltParkUs = 1176;    //  0 deg barrel -> -129.2 deg servo
constexpr uint16_t kTiltLaunchUs = 1817;  // +26 deg barrel -> -71.5 deg servo
#else
// Exact Rev 6.3/7.1 bounded DS3218 4-bar IK (5.01x @ -8 deg):
constexpr uint16_t kTiltPickupUs = 843;   // -8 deg barrel -> -159.9 deg servo
constexpr uint16_t kTiltParkUs = 1186;    //  0 deg barrel -> -129.1 deg servo
constexpr uint16_t kTiltLaunchUs = 2158;  // +26 deg barrel -> -41.6 deg servo
#endif
constexpr int kTiltSettleTolUs = 40;

// Pilot #1C 2-Ball Internal DS3218 Crank-Slider Kicker (R=45 mm, L=95 mm, u=132..222 mm):
constexpr uint16_t kKickerRestUs  = 667;   //  15 deg -> cup @ u=132.8 mm (2-ball rear stop)
constexpr uint16_t kKickerShot1Us = 1333;  //  75 deg -> cup @ u=156 mm (feeds Ball #1 -> pinch!)
constexpr uint16_t kKickerShot2Us = 2389;  // 170 deg -> cup @ u=221 mm (feeds Ball #2 -> pinch!)
constexpr uint32_t kKickerStrokeMs = 520u;
constexpr uint32_t kKickerExitSyntheticMs = 460u;

constexpr uint32_t kStallGuardMs = 600u;
constexpr uint32_t kReversalCoastMs = 150u;
constexpr uint32_t kSledAdvanceTimeoutMs = 1900u;
constexpr uint32_t kSledBrakeMs = 20u;
constexpr uint32_t kSledBackoffMs = 75u;
constexpr uint32_t kSledHomingTimeoutMs = 1800u;

enum class FwBeacon : uint8_t {
  Ready = 0,
  TossWarn = 1,
  Intake = 2,
  Paused = 3,
  Jam = 4,
};

enum class SledState : uint8_t {
  Idle = 0,
  Advance = 1,
  Brake = 2,
  Backoff = 3,
  Homing = 4,
};

struct ActuatorInputs {
  uint32_t now_ms = 0;
  uint16_t vbat_mv = 11100;
  uint16_t rpm_est = 0;
  bool intake_ir_blocked = false;
  bool exit_ir_blocked = false;
  bool sled_homed = true;
  bool chassis_btn_pressed = false;  // Debounced short-press rising edge
};

struct ActuatorOutputs {
  tennisbot::MotorOut drive_out{};
  LaunchOut launch_out{};
  uint8_t launch_status = 0;
  int8_t pinch_pct = 0;
  uint16_t tilt_us = kTiltParkUs;
  uint16_t tilt_target_us = kTiltParkUs;
  bool tilt_settled = true;
  uint8_t sled_in1 = 0;
  uint8_t sled_in2 = 0;
  uint16_t kicker_us = kKickerRestUs;
  SledState sled_state = SledState::Idle;
  bool fan_on = false;
  FwBeacon beacon = FwBeacon::Ready;
  bool status_led_on = false;
  bool piezo_on = false;
  bool chassis_paused = false;
  bool stall_fault_triggered = false;
};

class BallBoyActuatorLoop {
 public:
  static uint16_t tilt_us_for_target(TiltTarget tgt) {
    switch (tgt) {
      case TiltTarget::Pickup:
        return kTiltPickupUs;
      case TiltTarget::Launch:
        return kTiltLaunchUs;
      case TiltTarget::Park:
      default:
        return kTiltParkUs;
    }
  }

  static bool status_led_state(uint32_t now_ms, FwBeacon st) {
    switch (st) {
      case FwBeacon::Jam:
        return ((now_ms / 120u) % 2u) == 0u;  // Fast strobe
      case FwBeacon::TossWarn:
        return ((now_ms / 180u) % 2u) == 0u;  // Pre-toss blink
      case FwBeacon::Paused:
        return ((now_ms / 500u) % 2u) == 0u;  // Slow heartbeat
      case FwBeacon::Intake:
        return ((now_ms / 300u) % 2u) == 0u;
      case FwBeacon::Ready:
      default:
        return true;
    }
  }

  void trigger_chirp(uint32_t now_ms, uint16_t dur_ms) {
    chirp_active_ = (dur_ms > 0);
    chirp_start_ms_ = now_ms;
    chirp_dur_ms_ = dur_ms;
  }

  bool is_chirp_active(uint32_t now_ms) {
    if (!chirp_active_) return false;
    if ((now_ms - chirp_start_ms_) < static_cast<uint32_t>(chirp_dur_ms_)) {
      return true;
    }
    chirp_active_ = false;
    return false;
  }

  bool chassis_paused() const { return chassis_paused_; }
  SledState sled_state() const { return sled_st_; }
  uint16_t tilt_us_now() const { return tilt_us_now_; }
  float slew_pct() const { return slew_pct_; }

  template <typename LockFn, typename UnlockFn>
  ActuatorOutputs step_locked(LauncherSafetyController& ctrl, const ActuatorInputs& in,
                              LockFn&& lock, UnlockFn&& unlock) {
    ActuatorOutputs out{};

    // 1. Bidirectional stall guard (wraparound-safe):
    //    >= 600 ms with |slew_pct_| > 40% (intake OR forward toss/roll) and rpm < 200 -> latch JAM!
    bool intake_stall_fault = false;
#ifndef BALLBOY_PILOT_CRANK_KICKER
    if (std::fabs(slew_pct_) > 40.0f && in.rpm_est < 200u) {
      if (!stall_active_) {
        stall_active_ = true;
        stall_start_ms_ = in.now_ms;
      } else if ((in.now_ms - stall_start_ms_) >= kStallGuardMs) {
        intake_stall_fault = true;
        stall_active_ = false;
      }
    } else {
      stall_active_ = false;
    }
#endif
    out.stall_fault_triggered = intake_stall_fault;

    // Pilot #1C: synthesize open-loop RPM estimate & synthetic exit edge when Hall/Exit-IR are omitted!
#ifdef BALLBOY_PILOT_CRANK_KICKER
    const float vbat_eff_mv_rpm = static_cast<float>(in.vbat_mv < 9500u ? 9500u : in.vbat_mv);
    const uint16_t eff_rpm =
        (in.rpm_est > 0u)
            ? in.rpm_est
            : static_cast<uint16_t>(std::min<float>(
                  12000.0f, std::fabs(slew_pct_) * 95.0f * (vbat_eff_mv_rpm / 12000.0f)));
    const bool eff_exit_ir =
        in.exit_ir_blocked ||
        (kicker_active_ && ((in.now_ms - kicker_t0_ms_) >= kKickerExitSyntheticMs));
#else
    const uint16_t eff_rpm = in.rpm_est;
    const bool eff_exit_ir = in.exit_ir_blocked;
#endif

    // 2. Physical chassis button + pre-step tilt target + SafetyController step under lock.
    bool btn_chirp = false;
    uint16_t btn_chirp_ms = 0;
    uint16_t tilt_tgt_pre = kTiltParkUs;
    bool tilt_settled_in = true;

    lock();
    if (in.chassis_btn_pressed) {
      const bool jam_now =
          (ctrl.build_launch_telem().status_flags & proto::kLaunchStatusJam) != 0;
      if (jam_now) {
        // Clear ONLY BallBoy launcher jam latch — NEVER spoof on_drive_cmd / kCmdFlagEstopClear!
        ctrl.clear_jam();
        chassis_paused_ = false;
        btn_chirp = true;
        btn_chirp_ms = 80;
      } else {
        chassis_paused_ = !chassis_paused_;
        btn_chirp = true;
        btn_chirp_ms = 140;
      }
    }

    // Bug (a) fix: update tilt_tgt for the CURRENT tick BEFORE computing tilt_settled_in!
    tilt_tgt_pre = tilt_us_for_target(ctrl.desired_tilt_target(in.now_ms, chassis_paused_));
    last_tilt_tgt_ = tilt_tgt_pre;
    const int tilt_err = static_cast<int>(tilt_us_now_) - static_cast<int>(tilt_tgt_pre);
    tilt_settled_in = (tilt_err >= -kTiltSettleTolUs && tilt_err <= kTiltSettleTolUs);

    // Bugs (b) & (c) fix: pass chassis_paused_ and in.sled_homed directly into step()!
    const uint8_t bc_before_step = ctrl.safety().ball_count();
    ctrl.step(in.now_ms, in.vbat_mv, 0, eff_rpm, eff_exit_ir, &out.drive_out,
              &out.launch_out, intake_stall_fault, in.intake_ir_blocked, tilt_settled_in,
              chassis_paused_, in.sled_homed);
    out.launch_status = ctrl.build_launch_telem().status_flags;
    unlock();

    if (btn_chirp) {
      trigger_chirp(in.now_ms, btn_chirp_ms);
    }

    out.chassis_paused = chassis_paused_;
    out.tilt_settled = tilt_settled_in;

    // 3. Local 12 m LED beacon & wraparound-safe piezo chirp feedback
    FwBeacon beacon = FwBeacon::Ready;
    if ((out.launch_status & proto::kLaunchStatusJam) != 0) {
      beacon = FwBeacon::Jam;
    } else if (chassis_paused_) {
      beacon = FwBeacon::Paused;
    } else if (out.launch_out.tilt_up_cmd ||
               out.launch_out.flywheel_rpm_cmd > proto::kFlywheelIntakeRpm) {
      beacon = FwBeacon::TossWarn;
    } else if (out.launch_out.intake_pull_cmd) {
      beacon = FwBeacon::Intake;
    }
    if (beacon != prev_beacon_) {
      if (beacon == FwBeacon::Jam) trigger_chirp(in.now_ms, 220);
      else if (beacon == FwBeacon::TossWarn) trigger_chirp(in.now_ms, 90);
      else if (beacon == FwBeacon::Intake) trigger_chirp(in.now_ms, 60);
      prev_beacon_ = beacon;
    }
    out.beacon = beacon;
    out.status_led_on = status_led_state(in.now_ms, beacon);
    out.piezo_on = is_chirp_active(in.now_ms);

    // 4. Wraparound-safe dt_ms for slew & PI loop
    const uint32_t dt_ms = has_stepped_ ? (in.now_ms - last_step_ms_) : 10u;
    has_stepped_ = true;
    last_step_ms_ = in.now_ms;

    // 5. Twin RS-390 pinch/toss PI (or open-loop FF on Pilot #1C) + 450 ms slew + 150 ms coast dead-time
    const float vbat_scale = 12000.0f / static_cast<float>(in.vbat_mv < 9500u ? 9500u : in.vbat_mv);
    int8_t req_dir = 0;
    float target_pct = 0.0f;
    auto clampf = [](float v, float lo, float hi) -> float {
      return v < lo ? lo : (v > hi ? hi : v);
    };
    if (out.launch_out.intake_pull_cmd && in.sled_homed) {
      req_dir = -1;
#ifdef BALLBOY_PILOT_CRANK_KICKER
      target_pct = -clampf(22.0f * vbat_scale, 15.0f, 35.0f);
#else
      const float err =
          static_cast<float>(proto::kFlywheelIntakeRpm) - static_cast<float>(in.rpm_est);
      const float pre_cmd = 18.0f * vbat_scale + err * 0.045f + pi_int_;
      if (std::fabs(slew_pct_ - (-pre_cmd)) <= 2.0f && pre_cmd > 12.0f && pre_cmd < 85.0f) {
        pi_int_ = clampf(pi_int_ + err * (static_cast<float>(dt_ms) * 0.001f) * 0.06f,
                         -15.0f, 30.0f);
      }
      target_pct = -clampf(18.0f * vbat_scale + err * 0.045f + pi_int_, 12.0f, 85.0f);
#endif
    } else if (out.launch_out.flywheel_rpm_cmd > 0 && !out.launch_out.intake_pull_cmd) {
      req_dir = +1;
      const float ff =
          ((static_cast<float>(out.launch_out.flywheel_rpm_cmd) * 100.0f) / 9500.0f) * vbat_scale;
#ifdef BALLBOY_PILOT_CRANK_KICKER
      target_pct = clampf(ff, 12.0f, 100.0f);
#else
      const float err =
          static_cast<float>(out.launch_out.flywheel_rpm_cmd) - static_cast<float>(in.rpm_est);
      const float pre_cmd = ff + err * 0.012f + pi_int_;
      const bool not_slewing = (std::fabs(slew_pct_ - pre_cmd) <= 2.0f);
      if (not_slewing && pre_cmd > 12.0f && pre_cmd < 99.0f) {
        pi_int_ = clampf(pi_int_ + err * (static_cast<float>(dt_ms) * 0.001f) * 0.025f,
                         -10.0f, 20.0f);
      }
      target_pct = clampf(ff + err * 0.012f + pi_int_, 12.0f, 100.0f);
#endif
    } else {
      pi_int_ = 0.0f;
    }

    // Wraparound-safe 150 ms XY-160D coast dead-time on direction reversal
    if (req_dir != 0 && last_spin_dir_ != 0 && req_dir != last_spin_dir_) {
      coast_active_ = true;
      coast_start_ms_ = in.now_ms;
      slew_pct_ = 0.0f;
      pi_int_ = 0.0f;
      last_spin_dir_ = 0;
    }
    if (coast_active_ && (in.now_ms - coast_start_ms_) >= kReversalCoastMs) {
      coast_active_ = false;
    }
    if (target_pct == 0.0f || coast_active_) {
      slew_pct_ = 0.0f;
      if (last_spin_dir_ != 0 && (in.now_ms - last_spin_active_ms_) >= kReversalCoastMs &&
          eff_rpm < 100u) {
        last_spin_dir_ = 0;
      }
    } else {
      const float max_step = static_cast<float>(dt_ms) * (100.0f / 450.0f);
      if (target_pct > slew_pct_ + max_step) slew_pct_ += max_step;
      else if (target_pct < slew_pct_ - max_step) slew_pct_ -= max_step;
      else slew_pct_ = target_pct;
      last_spin_dir_ = req_dir;
      last_spin_active_ms_ = in.now_ms;
    }
    int8_t pinch_pct = static_cast<int8_t>(slew_pct_);
    if (out.launch_out.intake_pull_cmd && !in.sled_homed) {
      pinch_pct = 0;
    }
    out.pinch_pct = pinch_pct;

    // 6. Smooth DS3218 20kg 4-bar tilt slew (450 ms, zero boot jump)
    uint16_t tilt_tgt = kTiltParkUs;
    if (out.launch_out.intake_pull_cmd) tilt_tgt = kTiltPickupUs;
    else if (out.launch_out.tilt_up_cmd) tilt_tgt = kTiltLaunchUs;
    last_tilt_tgt_ = tilt_tgt;
    out.tilt_target_us = tilt_tgt;

    const uint32_t step_u32 = std::min<uint32_t>(2000u, (dt_ms * 1315u) / 450u);
    const uint16_t max_us_step = static_cast<uint16_t>(step_u32);
    if (tilt_tgt > tilt_us_now_ && (tilt_tgt - tilt_us_now_) > max_us_step) {
      tilt_us_now_ = static_cast<uint16_t>(tilt_us_now_ + max_us_step);
    } else if (tilt_us_now_ > tilt_tgt && (tilt_us_now_ - tilt_tgt) > max_us_step) {
      tilt_us_now_ = static_cast<uint16_t>(tilt_us_now_ - max_us_step);
    } else {
      tilt_us_now_ = tilt_tgt;
    }
    out.tilt_us = tilt_us_now_;

    // 7. Pusher Feed: Pilot #1C Internal Crank-Slider DS3218 OR Rev 7.1 Motorized GT2 Sled
    if (out.launch_out.gate_fire_pulse) {
      kicker_active_ = true;
      kicker_t0_ms_ = in.now_ms;
      kicker_tgt_us_ = (bc_before_step >= 2u) ? kKickerShot1Us : kKickerShot2Us;
    } else if (chassis_paused_ || out.launch_out.flywheel_rpm_cmd == 0u ||
               out.launch_out.intake_pull_cmd) {
      kicker_active_ = false;
      kicker_tgt_us_ = kKickerRestUs;
    }
    if (kicker_active_) {
      if ((in.now_ms - kicker_t0_ms_) >= kKickerStrokeMs) {
        kicker_active_ = false;
        kicker_tgt_us_ = kKickerRestUs;
      }
    } else {
      kicker_tgt_us_ = kKickerRestUs;
    }
    out.kicker_us = kicker_tgt_us_;

    const bool exit_rising = has_exit_sample_ && eff_exit_ir && !prev_exit_blocked_;
    prev_exit_blocked_ = eff_exit_ir;
    has_exit_sample_ = true;

    const bool sled_permitted =
        (out.launch_out.flywheel_rpm_cmd > 0) || out.launch_out.gate_open_for_pickup;
    if (!sled_permitted) {
      sled_st_ = SledState::Idle;
    } else if (out.launch_out.gate_fire_pulse && sled_st_ == SledState::Idle) {
      sled_st_ = SledState::Advance;
      sled_t0_ms_ = in.now_ms;
    } else if (out.launch_out.gate_open_for_pickup && !in.sled_homed &&
               sled_st_ == SledState::Idle) {
      sled_st_ = SledState::Homing;
      sled_t0_ms_ = in.now_ms;
    }

    // Advance state transitions and compute DRV8871 IN1/IN2 PWM outputs
    if (sled_st_ == SledState::Advance) {
      if (exit_rising) {
        sled_st_ = SledState::Brake;
        sled_t0_ms_ = in.now_ms;
      } else if ((in.now_ms - sled_t0_ms_) >= kSledAdvanceTimeoutMs) {
        sled_st_ = SledState::Idle;
      }
    } else if (sled_st_ == SledState::Brake) {
      if ((in.now_ms - sled_t0_ms_) >= kSledBrakeMs) {
        sled_st_ = in.sled_homed ? SledState::Idle : SledState::Backoff;
        sled_t0_ms_ = in.now_ms;
      }
    } else if (sled_st_ == SledState::Backoff) {
      if (in.sled_homed || (in.now_ms - sled_t0_ms_) >= kSledBackoffMs) {
        sled_st_ = SledState::Idle;
      }
    } else if (sled_st_ == SledState::Homing) {
      if (in.sled_homed || (in.now_ms - sled_t0_ms_) >= kSledHomingTimeoutMs) {
        sled_st_ = SledState::Idle;
      }
    }

    uint8_t in1 = 0;
    uint8_t in2 = 0;
    switch (sled_st_) {
      case SledState::Advance:
        in1 = 204;  // 80% fwd (~0.160 m/s on 20T GT2 pulley)
        in2 = 0;
        break;
      case SledState::Brake:
        in1 = 255;  // Active dynamic brake (20 ms)
        in2 = 255;
        break;
      case SledState::Backoff:
        in1 = 0;
        in2 = 102;  // 40% reverse (~75 ms = 6 mm anti-rattle backoff)
        break;
      case SledState::Homing:
        in1 = 0;
        in2 = 160;
        break;
      case SledState::Idle:
      default:
        in1 = 0;
        in2 = 0;
        break;
    }

    out.sled_in1 = in1;
    out.sled_in2 = in2;
    out.sled_state = sled_st_;
    out.fan_on = out.launch_out.fan_on;
    return out;
  }

  ActuatorOutputs step(LauncherSafetyController& ctrl, const ActuatorInputs& in) {
    return step_locked(ctrl, in, []() {}, []() {});
  }

 private:
  bool chassis_paused_ = false;
  bool has_stepped_ = false;
  uint32_t last_step_ms_ = 0;

  bool stall_active_ = false;
  uint32_t stall_start_ms_ = 0;

  bool coast_active_ = false;
  uint32_t coast_start_ms_ = 0;
  uint32_t last_spin_active_ms_ = 0;
  int8_t last_spin_dir_ = 0;
  float slew_pct_ = 0.0f;
  float pi_int_ = 0.0f;

  uint16_t tilt_us_now_ = kTiltParkUs;
  uint16_t last_tilt_tgt_ = kTiltParkUs;

  bool kicker_active_ = false;
  uint32_t kicker_t0_ms_ = 0;
  uint16_t kicker_tgt_us_ = kKickerRestUs;

  SledState sled_st_ = SledState::Idle;
  uint32_t sled_t0_ms_ = 0;
  bool has_exit_sample_ = false;
  bool prev_exit_blocked_ = false;

  FwBeacon prev_beacon_ = FwBeacon::Ready;
  bool chirp_active_ = false;
  uint32_t chirp_start_ms_ = 0;
  uint16_t chirp_dur_ms_ = 0;
};

}  // namespace ballboy
