#pragma once
// BallBoy Mini (OP-COURT POCKET) Arduino-free Launcher & Tilt Safety Controller.
// Composes shared firmware/include/tennisbot_safety.h without duplicating drive/LVC/watchdog logic.

#include <stdint.h>
#include "ballboy_protocol.h"
#include "tennisbot_safety.h"

namespace ballboy {

struct LaunchCmd {
  uint16_t target_rpm = 0;
  uint8_t feed_seq = 0;
  uint8_t mode_flags = 0;
  bool valid = false;
};

struct LaunchOut {
  uint16_t flywheel_rpm_cmd = 0;  // 0 = OFF; >0 = outward toss/roll (or intake pull when intake_pull_cmd=true)
  bool intake_pull_cmd = false;   // true = inward slow pickup @ 1150 RPM
  bool gate_open_for_pickup = false;  // true = DRV8871 homes motorized GT2 sled to rear KW11 switch (u=19 mm) for -8 deg pickup
  bool tilt_up_cmd = false;       // true = +26 deg nose-up launch; false = 0 deg park/roll (-8 deg when intake_pull_cmd=true)
  bool gate_fire_pulse = false;   // 1-tick trigger for motorized GT2 sled advance -> Exit IR active brake -> 6 mm backoff!
  bool fan_on = false;
  bool roll_mode = false;
};

struct LaunchTelem {
  uint16_t actual_rpm = 0;
  uint8_t ball_count = 0;
  uint8_t last_feed_seq_ack = 0;
  uint8_t status_flags = 0;
  uint8_t seq = 0;
};

enum class TiltTarget : uint8_t {
  Park = 0,
  Pickup = 1,
  Launch = 2,
};

#ifdef BALLBOY_PILOT_CRANK_KICKER
// Pilot #1C 2-ball internal crank-slider magazine capacity (keeps 100% BLE wire parity).
constexpr uint8_t kActiveMagazineCapacity = 2;
#else
constexpr uint8_t kActiveMagazineCapacity = proto::kMagazineCapacity;
#endif

class LauncherSafetyController {
 public:
  explicit LauncherSafetyController(bool usb_bench_mode = false)
      : safety_(usb_bench_mode, kActiveMagazineCapacity), usb_bench_mode_(usb_bench_mode) {
    // Explicit Rev 7.1 3S 18650 Li-ion profile (9900 mV cutoff / 10200 mV limp / 10500 mV recover).
    safety_.configure_battery_pack(11100, /*prefer_lifepo4_12v=*/false);
  }

  void configure_boot_voltage(uint16_t /*boot_vbat_mv*/) {
    // Rev 7.1 OP-COURT POCKET is hard-locked to 3S 18650 (9900 mV drive cutoff / 10200 mV limp /
    // 10500 mV recover). Passing nominal 11100 mV into SafetyController ensures a fresh
    // 12.60-12.85 V 3S pack with +1.5% ADC tolerance NEVER mis-latches 4S LiFePO4 (>12750 mV).
    safety_.configure_battery_pack(11100, /*prefer_lifepo4_12v=*/false);
  }

  /// Clears ONLY the BallBoy launcher jam latch (physical chassis button).
  /// Never spoofs on_drive_cmd or silently clears an active BLE ESTOP latch in SafetyController!
  void clear_jam() { jam_latched_ = false; }

  void set_ball_count(uint8_t count) {
    safety_.set_ball_count(count);
    last_ball_count_ = count;
  }

  tennisbot::SafetyController& safety() { return safety_; }
  const tennisbot::SafetyController& safety() const { return safety_; }

  /// Computes the desired tilt target for the CURRENT tick BEFORE step() evaluates tilt_settled,
  /// eliminating 1-tick stale premature gate fires when transitioning Park/Roll <-> Launch/Pickup.
  TiltTarget desired_tilt_target(uint32_t now_ms, bool chassis_paused = false) const {
    if (chassis_paused || limp_11v1_latched_ || jam_latched_) {
      return TiltTarget::Park;
    }
    const uint8_t base_sf = safety_.status_flags();
    const bool base_fault =
        (base_sf & (tennisbot::kStatusEstopLatched | tennisbot::kStatusLowBattLatched)) != 0;
    const bool launch_fresh =
        has_launch_cmd_ && last_launch_.valid && ((now_ms - last_launch_ms_) <= proto::kWatchdogMs);
    if (!launch_fresh || base_fault) {
      return TiltTarget::Park;
    }
    const bool req_intake = (last_launch_.mode_flags & proto::kLaunchFlagIntakePull) != 0;
    const bool req_arm = (last_launch_.mode_flags & proto::kLaunchFlagArm) != 0;
    const bool req_roll = (last_launch_.mode_flags & proto::kLaunchFlagRollMode) != 0;
    const bool req_tilt = (last_launch_.mode_flags & proto::kLaunchFlagTiltUp) != 0 && !req_roll;
    if (req_intake && !req_arm) {
      return (safety_.ball_count() < kActiveMagazineCapacity) ? TiltTarget::Pickup
                                                              : TiltTarget::Park;
    }
    if (req_arm && req_tilt) {
      return TiltTarget::Launch;
    }
    return TiltTarget::Park;
  }

  void on_drive_cmd(const uint8_t bytes[4], uint32_t now_ms) {
    last_drive_left_ = tennisbot::clamp_pct(static_cast<int8_t>(bytes[0]));
    last_drive_right_ = tennisbot::clamp_pct(static_cast<int8_t>(bytes[1]));
    last_drive_ms_ = now_ms;
    has_drive_cmd_ = true;
    safety_.on_ble_cmd(bytes, now_ms);
    last_ball_count_ = safety_.ball_count();
    if ((bytes[3] & tennisbot::kCmdFlagEstopClear) != 0 &&
        (bytes[3] & tennisbot::kCmdFlagEstopLatch) == 0) {
      jam_latched_ = false;
    }
  }

  bool on_launch_cmd(const uint8_t bytes[4], uint32_t now_ms) {
    const uint8_t expected = static_cast<uint8_t>(
        (bytes[0] ^ bytes[1] ^ bytes[2] ^ proto::kLaunchCmdChecksumXor) & 0xFFu);
    if (bytes[3] != expected) {
      return false;
    }
    uint32_t req_rpm = static_cast<uint32_t>(bytes[0]) * proto::kRpmWireScale;
    if (req_rpm > proto::kFlywheelMaxRpm) {
      req_rpm = proto::kFlywheelMaxRpm;
    }
    if (bytes[1] != last_feed_seq_ack_) {
      exit_ok_ = false;
    }
    last_launch_.target_rpm = static_cast<uint16_t>(req_rpm);
    last_launch_.feed_seq = bytes[1];
    last_launch_.mode_flags = bytes[2];
    last_launch_.valid = true;
    last_launch_ms_ = now_ms;
    has_launch_cmd_ = true;
    return true;
  }

  void on_ble_disconnect() {
    safety_.on_ble_disconnect();
    has_launch_cmd_ = false;
    has_drive_cmd_ = false;
    last_launch_ = LaunchCmd{};
    last_drive_left_ = 0;
    last_drive_right_ = 0;
    armed_active_ = false;
    tilted_up_ = false;
    last_intake_pull_ = false;
    awaiting_exit_ = false;
  }

  void step(uint32_t now_ms, uint16_t vbat_mv, uint8_t switch_mask, uint16_t measured_rpm,
            bool exit_ir_blocked, tennisbot::MotorOut* drive_out, LaunchOut* launch_out,
            bool intake_stall_fault = false, bool intake_ir_blocked = false,
            bool tilt_settled = true, bool chassis_paused = false, bool sled_homed = true) {
    // Strip kSwThroatIr so debris on BallBoy intake IR never triggers TennisBot's 550ms auto_unjam drive freeze!
    const tennisbot::MotorOut d_out =
        safety_.step(now_ms, vbat_mv, static_cast<uint8_t>(switch_mask & ~tennisbot::kSwThroatIr));
    if (drive_out) *drive_out = chassis_paused ? tennisbot::MotorOut{0, 0, 0} : d_out;
    if (intake_stall_fault) jam_latched_ = true;

    last_measured_rpm_ = measured_rpm;

    // 1. 3S 10.2V Toss Limp-Home (1000 ms sag dwell -> disables launcher/tilt while keeping drive live to park!)
    if (!usb_bench_mode_) {
      if (!limp_11v1_latched_) {
        if (vbat_mv < proto::kTossLimpMv) {
          if (!limp_sag_active_) {
            limp_sag_active_ = true;
            limp_sag_start_ms_ = now_ms;
          } else if ((now_ms - limp_sag_start_ms_) >= proto::kSagDwellMs) {
            limp_11v1_latched_ = true;
          }
        } else {
          limp_sag_active_ = false;
        }
      } else if (vbat_mv >= proto::kDriveRecoverMv) {
        limp_11v1_latched_ = false;
        limp_sag_active_ = false;
      }
    }

    // Track sensor edges cleanly even when paused so unpausing never sees a stale edge.
    const bool intake_rising = has_intake_ir_sample_ && intake_ir_blocked && !prev_intake_ir_;
    prev_intake_ir_ = intake_ir_blocked;
    has_intake_ir_sample_ = true;

    const bool exit_rising = has_exit_ir_sample_ && exit_ir_blocked && !prev_exit_ir_;
    prev_exit_ir_ = exit_ir_blocked;
    has_exit_ir_sample_ = true;

    // Physical chassis pause inhibits drive, launcher, intake counting, and exit-IR jam timer
    // BEFORE awaiting_exit_ can latch or time out into a fake JAM 1900 ms later!
    if (chassis_paused) {
      armed_active_ = false;
      tilted_up_ = false;
      last_intake_pull_ = false;
      awaiting_exit_ = false;
      drive_mutex_active_ = false;
      last_ball_count_ = safety_.ball_count();
      if (launch_out) *launch_out = LaunchOut{};
      return;
    }

    // Count BallBoy pickups ONLY when actively pulling inward with sled_homed & NOT launching!
    const bool intake_active_before = last_intake_pull_ && sled_homed && !jam_latched_ &&
                                      !limp_11v1_latched_ &&
                                      (safety_.ball_count() < kActiveMagazineCapacity);
    const bool intake_debounce_ok =
        !has_intake_counted_ || ((now_ms - last_intake_count_ms_) >= 180u);
    if (intake_rising && intake_active_before && !awaiting_exit_ && intake_debounce_ok) {
      const uint8_t cur_bc = safety_.ball_count();
      if (cur_bc < kActiveMagazineCapacity) {
        safety_.set_ball_count(static_cast<uint8_t>(cur_bc + 1u));
        last_intake_count_ms_ = now_ms;
        has_intake_counted_ = true;
      }
    }

    // 2. Exit IR confirmation window (rising edge within 1900 ms of shot -> ball_count-- + ExitOk; timeout -> Jam)
    if (awaiting_exit_) {
      if (exit_rising) {
        awaiting_exit_ = false;
        exit_ok_ = true;
        jam_latched_ = false;
        safety_.decrement_ball_count();
      } else if ((now_ms - last_shot_ms_) > proto::kExitConfirmWindowMs) {
        awaiting_exit_ = false;
        exit_ok_ = false;
        jam_latched_ = true;
      }
    }

    LaunchOut out{};
    last_ball_count_ = safety_.ball_count();
    const uint8_t base_sf = safety_.status_flags();
    const bool base_fault =
        (base_sf & (tennisbot::kStatusEstopLatched | tennisbot::kStatusLowBattLatched)) != 0;
    const bool launch_fresh =
        has_launch_cmd_ && last_launch_.valid && ((now_ms - last_launch_ms_) <= proto::kWatchdogMs);
    const bool drive_fresh =
        has_drive_cmd_ && ((now_ms - last_drive_ms_) <= proto::kWatchdogMs);

    const int abs_l = (last_drive_left_ < 0) ? -last_drive_left_ : last_drive_left_;
    const int abs_r = (last_drive_right_ < 0) ? -last_drive_right_ : last_drive_right_;
    const bool moving = (drive_fresh && ((abs_l > proto::kDriveMutexPct) || (abs_r > proto::kDriveMutexPct))) ||
                        (d_out.left_pct > proto::kDriveMutexPct) ||
                        (d_out.left_pct < -proto::kDriveMutexPct) ||
                        (d_out.right_pct > proto::kDriveMutexPct) ||
                        (d_out.right_pct < -proto::kDriveMutexPct);
    drive_mutex_active_ = moving;

    if (!launch_fresh || base_fault) {
      armed_active_ = false;
      tilted_up_ = false;
      last_intake_pull_ = false;
      if (launch_out) *launch_out = out;
      return;
    }

    out.fan_on = (last_launch_.mode_flags & proto::kLaunchFlagFanOn) != 0;
    const bool req_intake = (last_launch_.mode_flags & proto::kLaunchFlagIntakePull) != 0;
    const bool req_arm = (last_launch_.mode_flags & proto::kLaunchFlagArm) != 0;
    const bool req_roll = (last_launch_.mode_flags & proto::kLaunchFlagRollMode) != 0;
    const bool req_tilt = (last_launch_.mode_flags & proto::kLaunchFlagTiltUp) != 0 && !req_roll;

    // Intake pull mode tilts to -8 deg at 1150 RPM w/ escapement OPEN; stops cleanly at kActiveMagazineCapacity!
    // Gate last_intake_pull_ on sled_homed so intake IR never counts balls while sled is still homing!
    if (req_intake && !req_arm) {
      armed_active_ = false;
      tilted_up_ = false;
      const bool can_pull_more = (safety_.ball_count() < kActiveMagazineCapacity);
      if (!limp_11v1_latched_ && !jam_latched_ && can_pull_more) {
        out.intake_pull_cmd = true;
        out.gate_open_for_pickup = true;
        out.flywheel_rpm_cmd = proto::kFlywheelIntakeRpm;
      }
      last_intake_pull_ = out.intake_pull_cmd && sled_homed;
      if (launch_out) *launch_out = out;
      return;
    }
    last_intake_pull_ = false;

    // Toss / Roll mode: strictly blocked if moving, limp-home 10.2V, or jam latched.
    if (!req_arm || moving || limp_11v1_latched_ || jam_latched_) {
      armed_active_ = false;
      tilted_up_ = false;
      if (launch_out) *launch_out = out;
      return;
    }

    if (!armed_active_) {
      armed_active_ = true;
      arm_start_ms_ = now_ms;
    }

    out.roll_mode = req_roll;
    out.tilt_up_cmd = req_tilt;
    tilted_up_ = req_tilt;
    out.flywheel_rpm_cmd = req_roll
                               ? (last_launch_.target_rpm > proto::kFlywheelRollRpm
                                      ? proto::kFlywheelRollRpm
                                      : last_launch_.target_rpm)
                               : last_launch_.target_rpm;

    // Idempotent 1-ball feed: requires >= 700 ms arm dwell, >= 1200 ms cooldown,
    // spinning wheel (>= 92% target RPM to avoid short 6 m throws!), settled tilt, and new feed_seq.
    const bool arm_ready = (now_ms - arm_start_ms_) >= proto::kMinArmMs;
    const bool cooldown_ok = !has_fired_ || ((now_ms - last_shot_ms_) >= proto::kShotCooldownMs);
    const bool new_seq = (last_launch_.feed_seq != last_feed_seq_ack_);
    const bool wheel_spun_up =
        (out.flywheel_rpm_cmd > 0) &&
        (measured_rpm >= static_cast<uint16_t>((static_cast<uint32_t>(out.flywheel_rpm_cmd) * 92u) / 100u));
    if (arm_ready && cooldown_ok && new_seq && wheel_spun_up && tilt_settled && last_ball_count_ > 0) {
      out.gate_fire_pulse = true;
      last_feed_seq_ack_ = last_launch_.feed_seq;
      last_shot_ms_ = now_ms;
      has_fired_ = true;
      awaiting_exit_ = true;
      exit_ok_ = false;
    }

    if (launch_out) *launch_out = out;
  }

  LaunchTelem build_launch_telem() const {
    LaunchTelem t{};
    t.actual_rpm = last_measured_rpm_;
    t.ball_count = last_ball_count_;
    t.last_feed_seq_ack = last_feed_seq_ack_;
    uint8_t sf = 0;
    if (armed_active_) sf |= proto::kLaunchStatusArmed;
    if (tilted_up_) sf |= proto::kLaunchStatusTiltedUp;
    if (exit_ok_) sf |= proto::kLaunchStatusExitOk;
    if (jam_latched_) sf |= proto::kLaunchStatusJam;
    if (limp_11v1_latched_) sf |= proto::kLaunchStatusLimp11v1;
    if (drive_mutex_active_) sf |= proto::kLaunchStatusDriveMutex;
    t.status_flags = sf;
    t.seq = telem_seq_;
    return t;
  }

  void pack_launch_telem(uint8_t out[6]) {
    const LaunchTelem t = build_launch_telem();
    out[0] = static_cast<uint8_t>(t.actual_rpm & 0xFFu);
    out[1] = static_cast<uint8_t>((t.actual_rpm >> 8) & 0xFFu);
    out[2] = t.ball_count;
    out[3] = t.last_feed_seq_ack;
    out[4] = t.status_flags;
    out[5] = telem_seq_++;
  }

 private:
  tennisbot::SafetyController safety_;
  bool usb_bench_mode_ = false;

  LaunchCmd last_launch_{};
  bool has_launch_cmd_ = false;
  uint32_t last_launch_ms_ = 0;
  bool has_drive_cmd_ = false;
  uint32_t last_drive_ms_ = 0;
  int8_t last_drive_left_ = 0;
  int8_t last_drive_right_ = 0;

  bool armed_active_ = false;
  uint32_t arm_start_ms_ = 0;
  bool tilted_up_ = false;
  bool drive_mutex_active_ = false;

  uint8_t last_feed_seq_ack_ = 0;
  bool has_fired_ = false;
  uint32_t last_shot_ms_ = 0;
  bool awaiting_exit_ = false;
  bool has_exit_ir_sample_ = false;
  bool prev_exit_ir_ = false;
  bool has_intake_ir_sample_ = false;
  bool prev_intake_ir_ = false;
  bool has_intake_counted_ = false;
  uint32_t last_intake_count_ms_ = 0;
  bool exit_ok_ = false;
  bool jam_latched_ = false;
  bool last_intake_pull_ = false;

  bool limp_sag_active_ = false;
  uint32_t limp_sag_start_ms_ = 0;
  bool limp_11v1_latched_ = false;

  uint16_t last_measured_rpm_ = 0;
  uint8_t last_ball_count_ = 0;
  uint8_t telem_seq_ = 0;
};

}  // namespace ballboy
