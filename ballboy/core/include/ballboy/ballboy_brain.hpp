#pragma once
// OP-COURT POCKET (BallBoy Mini) C++17 Autonomy Brain.
// Composes shared core/include/tennisbot/ekf.hpp without modifying main TennisBot behavior.

#include <algorithm>
#include <cmath>
#include <cstdint>

#include "ballboy/ballboy_protocol_consts.hpp"
#include "ballboy/net_ball_tracker.hpp"
#include "tennisbot/ekf.hpp"
#include "tennisbot/protocol.hpp"

namespace ballboy {

enum BallBoyMode : uint8_t {
  kModeMatchSafe = 0,     // Clicker double-tap to dart; never interrupts 2nd serve
  kModePracticeAuto = 1,  // Auto-darts after >=4.5 s racket silence + settled net ball
};

enum BallBoyPhase : uint8_t {
  kBbParkedWatch = 0,
  kBbDartOut = 1,
  kBbScoopNet = 2,
  kBbReturnPark = 3,
  kBbAimPlayer = 4,
  kBbSpinupToss = 5,
  kBbWarmHold = 6,
  kBbPaused = 7,
  kBbFault = 8,
};

enum RemoteCmd : uint8_t {
  kRemoteNone = 0,
  kRemoteBall = 1,           // Toss 1 ball if ball_count > 0; smart auto-scoop if 0 & net ball visible
  kRemoteClearOrCancel = 2,  // Dart & scoop if parked; instant cancel -> kBbReturnPark if active
  kRemoteFreezeToggle = 3,   // Instant safe freeze toggle into/out of kBbPaused
};

enum BeaconState : uint8_t {
  kBeaconReady = 0,
  kBeaconTossWarn = 1,
  kBeaconScooping = 2,
  kBeaconBlocked = 3,
  kBeaconPaused = 4,
  kBeaconJam = 5,
};

enum ChirpEvent : uint8_t {
  kChirpNone = 0,
  kChirpFeedCatch = 1,
  kChirpTossWarn = 2,
  kChirpDartStart = 3,
  kChirpBlocked = 4,
  kChirpStop = 5,
};

struct PlayerObs {
  float wx;
  float wy;
  float bearing_rad;     // Robot-local bearing to player (0 = dead ahead)
  float dist_m;          // Estimated distance from robot (m)
  uint8_t facing_robot;  // 1 = facing court/robot, 0 = back turned
  uint8_t hand_raised;   // 1 = hand/racket raised >= 1.2 s
  uint8_t in_own_court;  // 1 = inside own half-court polygon (not opponent/adjacent court)
};

struct BallBoyConfig {
  float park_x;
  float park_y;
  float park_th;
  float cruise_v_mps;
  float approach_v_mps;
  float max_w_radps;
  uint8_t magazine_capacity;
  bool allow_visual_wave;
  float dart_timeout_s;
};

struct BallBoyInput {
  float t;
  float dt;
  float dv;                    // Wheel odometry forward delta (m)
  float dth;                   // Gyro/wheel yaw delta (rad)
  uint8_t ball_count;          // 0..3
  uint8_t mode;                // BallBoyMode
  uint8_t clicker_event;       // Legacy: 0=none, 1=single_toss, 2=double_dart, 3=long_pause
  uint8_t remote_cmd;          // Rev 6.4 2-button RemoteCmd (fits padding byte at offset 19)
  float secs_since_racket_hit; // Phone microphone acoustic silence (s)
  uint16_t actual_rpm;
  uint8_t exit_confirmed;      // 1 when LAUNCH_TELEM confirms ball exited
  uint8_t last_feed_seq_ack;   // Matches feed_seq for confirmed shot (#2)
  uint8_t jam_latched;         // 1 when LAUNCH_TELEM reports jam (#6)
  uint8_t limp_11v1;           // 1 when battery < 11.1 V limp-home latched
  const BallObs* balls;
  int32_t n_balls;
  const PlayerObs* players;
  int32_t n_players;
};

struct BallBoyOutput {
  float v_cmd;
  float w_cmd;
  uint8_t intake_pull;         // 1 = slow inward 1150 RPM -8 deg pickup
  uint16_t target_rpm;         // 0 = OFF; 1800..7800 outward toss/roll
  uint8_t tilt_up;             // 1 = +26 deg nose-up launch; 0 = 0 deg flat
  uint8_t roll_mode;           // 1 = flat gentle roll (< 5.0 m)
  uint8_t feed_seq;            // Increments by 1 per commanded shot
  uint8_t requested_vision_hz; // 3 Hz parked watch -> 15 Hz active
  uint8_t phase;               // BallBoyPhase
  uint8_t beacon_state;        // BeaconState (fits trailing padding byte)
  uint8_t chirp_event;         // ChirpEvent (fits trailing padding byte)
};

struct BallBoyStateSnapshot {
  float x;
  float y;
  float th;
  uint8_t phase;
  uint8_t ball_count;
  uint8_t feed_seq;
  uint8_t requested_vision_hz;
};

inline void default_config(BallBoyConfig* cfg) {
  if (!cfg) return;
  cfg->park_x = 1.80f;
  cfg->park_y = 5.80f;
  cfg->park_th = -2.10f;
  cfg->cruise_v_mps = 2.20f;
  cfg->approach_v_mps = 0.45f;
  cfg->max_w_radps = 2.40f;
  cfg->magazine_capacity = proto::kMagazineCapacity;
  cfg->allow_visual_wave = false;
  cfg->dart_timeout_s = 12.0f;
}

inline float wrap_pi(float a) {
  if (!std::isfinite(a)) return 0.0f;
  constexpr float kTwoPi = 6.28318530717958647692f;
  return std::remainder(a, kTwoPi);
}

class BallBoyBrain {
 public:
  BallBoyConfig cfg{};
  tb::Config tb_cfg_{};
  tb::CourtEkf ekf;
  NetBallTracker tracker;
  BallBoyPhase phase = kBbParkedWatch;

  float target_wx = 0.0f;
  float target_wy = 0.0f;
  float aim_bearing_rad = 0.0f;
  float aim_dist_m = 13.1f;
  uint16_t active_toss_rpm = 0;
  uint8_t active_roll_mode = 0;
  uint8_t feed_seq = 0;
  uint8_t last_ball_count = 0;
  float warm_hold_until_t = -1.0f;
  float scoop_start_t = -1.0f;
  float dart_start_t = -1.0f;
  float spinup_start_t = -1.0f;
  bool wave_rearm_required = false;
  bool parked_catch_active = false;
  float parked_catch_start_t = -1.0f;
  uint8_t parked_catch_ball_count = 0;
  uint8_t last_vision_hz = proto::kWatchVisionHz;

  void reset(const BallBoyConfig& c) {
    BallBoyConfig def{};
    default_config(&def);
    cfg = c;
    if (!std::isfinite(cfg.park_x)) cfg.park_x = def.park_x;
    if (!std::isfinite(cfg.park_y)) cfg.park_y = def.park_y;
    cfg.park_th = std::isfinite(cfg.park_th) ? wrap_pi(cfg.park_th) : def.park_th;
    if (!std::isfinite(cfg.cruise_v_mps) || cfg.cruise_v_mps <= 0.0f) {
      cfg.cruise_v_mps = def.cruise_v_mps;
    }
    if (!std::isfinite(cfg.approach_v_mps) || cfg.approach_v_mps <= 0.0f) {
      cfg.approach_v_mps = def.approach_v_mps;
    }
    if (!std::isfinite(cfg.max_w_radps) || cfg.max_w_radps <= 0.0f) {
      cfg.max_w_radps = def.max_w_radps;
    }
    if (!std::isfinite(cfg.dart_timeout_s) || cfg.dart_timeout_s <= 0.0f) {
      cfg.dart_timeout_s = def.dart_timeout_s;
    }

    tb_cfg_ = tb::Config{};
    tb_cfg_.prior_x = cfg.park_x;
    tb_cfg_.prior_y = cfg.park_y;
    tb_cfg_.prior_th = cfg.park_th;
    tb_cfg_.map_xmax = tb::kNominalCourtXMax;
    tb_cfg_.map_ymax = tb::kNominalCourtYMax;
    tb_cfg_.q_scale = 1.5f;
    ekf.reset(tb_cfg_);
    tracker.reset();

    phase = kBbParkedWatch;
    target_wx = cfg.park_x;
    target_wy = cfg.park_y;
    aim_bearing_rad = 0.0f;
    aim_dist_m = 13.1f;
    active_toss_rpm = 0;
    active_roll_mode = 0;
    feed_seq = 0;
    last_ball_count = 0;
    warm_hold_until_t = -1.0f;
    scoop_start_t = -1.0f;
    dart_start_t = -1.0f;
    spinup_start_t = -1.0f;
    wave_rearm_required = false;
    parked_catch_active = false;
    parked_catch_start_t = -1.0f;
    parked_catch_ball_count = 0;
    last_vision_hz = proto::kWatchVisionHz;
  }

  void set_park_pose(float x, float y, float th) {
    if (!std::isfinite(x) || !std::isfinite(y) || !std::isfinite(th)) return;
    cfg.park_x = x;
    cfg.park_y = y;
    cfg.park_th = wrap_pi(th);
    ekf.x = x;
    ekf.y = y;
    ekf.th = cfg.park_th;
  }

  static uint16_t rpm_for_distance(float dist_m, uint8_t* out_roll_mode) {
    if (!std::isfinite(dist_m) || dist_m < proto::kTossMinDistM) {
      if (out_roll_mode) *out_roll_mode = 1;
      return proto::kFlywheelRollRpm;
    }
    if (out_roll_mode) *out_roll_mode = 0;
    if (dist_m <= 6.5f) return proto::kFlywheelServiceRpm;
    if (dist_m >= 12.5f) return proto::kFlywheelBaselineRpm;
    const float u = (dist_m - 6.5f) / (12.5f - 6.5f);
    const float rpm = static_cast<float>(proto::kFlywheelServiceRpm) +
                      u * static_cast<float>(proto::kFlywheelBaselineRpm - proto::kFlywheelServiceRpm);
    return static_cast<uint16_t>(std::min<float>(rpm, static_cast<float>(proto::kFlywheelMaxRpm)));
  }

  BallBoyOutput step(const BallBoyInput& in) {
    BallBoyOutput out{};
    out.feed_seq = feed_seq;
    out.requested_vision_hz = proto::kActiveVisionHz;
    out.beacon_state = kBeaconReady;
    out.chirp_event = kChirpNone;

    // 0. Sanitize non-finite clock input: fail safe to zero outputs without poisoning EKF/tracker.
    if (!std::isfinite(in.t)) {
      parked_catch_active = false;
      out.phase = phase;
      out.requested_vision_hz = proto::kWatchVisionHz;
      last_vision_hz = out.requested_vision_hz;
      return out;
    }

    // 1. Update shared CourtEkf odometry & 12 m NetBallTracker
    const float safe_dv = std::isfinite(in.dv) ? in.dv : 0.0f;
    const float safe_dth = std::isfinite(in.dth) ? in.dth : 0.0f;
    if (std::isfinite(in.dt) && in.dt > 0.0f) {
      ekf.predict(safe_dv, safe_dth, 0.0f, in.dt, tb_cfg_);
    }
    if (!std::isfinite(ekf.x) || !std::isfinite(ekf.y) || !std::isfinite(ekf.th)) {
      ekf.x = cfg.park_x;
      ekf.y = cfg.park_y;
      ekf.th = cfg.park_th;
    }
    const float safe_racket_silence =
        (std::isfinite(in.secs_since_racket_hit) && in.secs_since_racket_hit >= 0.0f)
            ? in.secs_since_racket_hit
            : 0.0f;

    tracker.update(in.t, in.balls, in.n_balls);

    // 2. Remote Freeze Toggle (or legacy clicker long-press) toggles Pause immediately
    const uint8_t effective_cmd =
        (in.remote_cmd != kRemoteNone) ? in.remote_cmd : in.clicker_event;
    const bool freeze_toggle = (effective_cmd == kRemoteFreezeToggle);
    bool just_paused = false;
    if (freeze_toggle) {
      if (phase == kBbPaused) {
        phase = kBbParkedWatch;
      } else {
        phase = kBbPaused;
        just_paused = true;
      }
    }

    if (phase == kBbPaused) {
      parked_catch_active = false;
      out.phase = phase;
      out.requested_vision_hz = proto::kWatchVisionHz;
      out.beacon_state = kBeaconPaused;
      out.chirp_event = just_paused ? kChirpStop : kChirpNone;
      last_vision_hz = out.requested_vision_hz;
      return out;
    }

    // 3. Limp-home 11.1 V guard: refuse new darts/tosses/catches, return to park if away
    if (in.limp_11v1 != 0) {
      parked_catch_active = false;
      const float dp = std::hypot(cfg.park_x - ekf.x, cfg.park_y - ekf.y);
      if (dp > 0.30f) {
        phase = kBbReturnPark;
      } else {
        phase = kBbParkedWatch;
        out.phase = phase;
        out.requested_vision_hz = proto::kWatchVisionHz;
        last_vision_hz = out.requested_vision_hz;
        return out;
      }
    }

    // Helper checks on players (null-safe + finite-safe)
    bool person_near_net = false;
    bool person_too_close_dart = false;
    bool any_hand_raised = false;
    const PlayerObs* best_toss_target = nullptr;
    float best_toss_score = -1e9f;

    if (in.players != nullptr && in.n_players > 0) {
      for (int32_t i = 0; i < in.n_players; ++i) {
        const PlayerObs& p = in.players[i];
        const bool dist_ok = std::isfinite(p.dist_m) && (p.dist_m >= 0.0f);
        const bool wx_ok = std::isfinite(p.wx);
        const bool bearing_ok = std::isfinite(p.bearing_rad);

        // Hard safety lock: < 2.0 m bystander abort & parked-catch lock applies REGARDLESS
        // of in_own_court (protects bystanders walking on the park apron outside court lines!).
        if (dist_ok && p.dist_m < proto::kPersonDartAbortM) {
          person_too_close_dart = true;
        }
        if (p.in_own_court == 0) continue;
        if (wx_ok && p.wx < proto::kPersonNetClearM) person_near_net = true;
        if (p.hand_raised != 0) any_hand_raised = true;

        // Baseline-Facing Gate: NEVER target a back-turned player (protects doubles net partner!)
        if (p.facing_robot != 0 && dist_ok && bearing_ok) {
          float score = (p.hand_raised ? 100.0f : 0.0f) + p.dist_m;
          if (score > best_toss_score) {
            best_toss_score = score;
            best_toss_target = &p;
          }
        }
      }
    }

    // Re-arm visual wave only once hand is lowered (prevents held wave firing whole magazine!)
    if (!any_hand_raised) {
      wave_rearm_required = false;
    }
    // Visual wave is strictly DISABLED in Match Mode (only PracticeAuto + cfg.allow_visual_wave).
    const bool wave_call =
        (in.mode == kModePracticeAuto) && cfg.allow_visual_wave &&
        (!wave_rearm_required) && (best_toss_target != nullptr && best_toss_target->hand_raised != 0);
    const bool click_toss = (effective_cmd == kRemoteBall);
    const bool click_dart = (effective_cmd == kRemoteClearOrCancel);
    const bool cancel_active = (in.remote_cmd == kRemoteClearOrCancel) &&
                               (phase == kBbDartOut || phase == kBbScoopNet ||
                                phase == kBbAimPlayer || phase == kBbSpinupToss);
    const float tol_rad = proto::kAimToleranceDeg * 3.14159265f / 180.0f;

    if (cancel_active) {
      parked_catch_active = false;
      phase = kBbReturnPark;
      out.target_rpm = 0;
      out.tilt_up = 0;
      out.intake_pull = 0;
      out.phase = phase;
      out.beacon_state = kBeaconReady;
      out.chirp_event = kChirpStop;
      last_vision_hz = out.requested_vision_hz;
      return out;
    }

    // 4. Main state machine
    switch (phase) {
      case kBbParkedWatch: {
        out.requested_vision_hz = proto::kWatchVisionHz;

        // Priority A: Player summon (kRemoteBall / legacy clicker / Practice-only wave) when balls > 0 & valid facing target
        // Hard muzzle safety lock: NEVER spin up or toss when ANY person is < 2.0 m away (even outside court lines)!
        if ((click_toss || wave_call) && in.ball_count > 0 && in.jam_latched == 0 &&
            !person_too_close_dart && best_toss_target != nullptr) {
          parked_catch_active = false;
          if (wave_call) wave_rearm_required = true;
          aim_bearing_rad = wrap_pi(best_toss_target->bearing_rad);
          aim_dist_m = best_toss_target->dist_m;
          active_toss_rpm = rpm_for_distance(aim_dist_m, &active_roll_mode);
          if (std::fabs(aim_bearing_rad) <= tol_rad) {
            phase = kBbSpinupToss;
            spinup_start_t = in.t;
            feed_seq = static_cast<uint8_t>(feed_seq + 1);
            out.feed_seq = feed_seq;
            out.target_rpm = active_toss_rpm;
            out.roll_mode = active_roll_mode;
            out.tilt_up = active_roll_mode ? 0 : 1;
            out.chirp_event = kChirpTossWarn;
          } else {
            phase = kBbAimPlayer;
          }
          out.beacon_state = kBeaconTossWarn;
          out.requested_vision_hz = proto::kActiveVisionHz;
          break;
        }

        const bool can_hold_more = (in.ball_count < cfg.magazine_capacity);

        // Priority A2: Parked "Feed Me" Catch for slow rolled balls (0.3-2.5 m/s, <=0.10 m lateral miss).
        // Hard safety lock: NEVER spin up for >2.5 m/s live rally balls, player <2.0 m away, full tube, or limp-home.
        const bool catch_safety_ok = can_hold_more && (in.limp_11v1 == 0) &&
                                     !person_too_close_dart &&
                                     !tracker.saw_fast_rally_ball(in.t, 0.5f);
        if (parked_catch_active) {
          const bool captured = (in.ball_count > parked_catch_ball_count);
          const bool timed_out = ((in.t - parked_catch_start_t) >= 2.0f);
          if (!catch_safety_ok || captured || timed_out) {
            parked_catch_active = false;
          } else {
            out.v_cmd = 0.0f;
            out.w_cmd = 0.0f;
            out.intake_pull = 1;
            out.target_rpm = proto::kFlywheelIntakeRpm;
            out.tilt_up = 0;
            out.requested_vision_hz = proto::kActiveVisionHz;
            out.beacon_state = kBeaconScooping;
            break;
          }
        } else if (catch_safety_ok) {
          const NetBallTrack* feed =
              tracker.best_incoming_feed_ball(in.t, ekf.x, ekf.y, ekf.th);
          if (feed != nullptr) {
            parked_catch_active = true;
            parked_catch_start_t = in.t;
            parked_catch_ball_count = in.ball_count;
            out.v_cmd = 0.0f;
            out.w_cmd = 0.0f;
            out.intake_pull = 1;
            out.target_rpm = proto::kFlywheelIntakeRpm;
            out.tilt_up = 0;
            out.requested_vision_hz = proto::kActiveVisionHz;
            out.beacon_state = kBeaconScooping;
            out.chirp_event = kChirpFeedCatch;
            break;
          }
        }

        // Priority B: Net ball dart (Match Mode = explicit remote cmd; Practice Mode = acoustic silence gate)
        // Smart auto-scoop: kRemoteBall with ball_count == 0 & visible net ball darts out automatically!
        // Accepts settled net balls OR slow rolling net-rebound balls (<=2.2 m/s, x_stop <= 3.2 m).
        const NetBallTrack* settled = tracker.best_settled_net_ball(in.t);
        const NetBallTrack* target_ball = settled ? settled : tracker.best_net_rebound_ball(in.t);
        const bool smart_auto_scoop = (in.remote_cmd == kRemoteBall) && (in.ball_count == 0) &&
                                      (in.jam_latched == 0);
        const bool practice_ready =
            (in.mode == kModePracticeAuto) &&
            (safe_racket_silence >= proto::kRacketSilenceMinSec) &&
            !tracker.saw_fast_rally_ball(in.t, 2.5f) &&
            !person_near_net;

        if (can_hold_more && !person_too_close_dart && target_ball != nullptr &&
            (click_dart || smart_auto_scoop || practice_ready)) {
          parked_catch_active = false;
          predict_decel_intercept(*target_ball, ekf.x, ekf.y, cfg.cruise_v_mps,
                                  &target_wx, &target_wy);
          last_ball_count = in.ball_count;
          dart_start_t = in.t;
          phase = kBbDartOut;
          out.requested_vision_hz = proto::kActiveVisionHz;
          out.beacon_state = kBeaconScooping;
          out.chirp_event = kChirpDartStart;
          drive_toward(target_wx, target_wy, cfg.cruise_v_mps, &out.v_cmd, &out.w_cmd);
        } else if (in.jam_latched != 0) {
          out.beacon_state = kBeaconJam;
          if (click_toss || click_dart) out.chirp_event = kChirpBlocked;
        } else if (click_toss || click_dart) {
          out.beacon_state = kBeaconBlocked;
          out.chirp_event = kChirpBlocked;
        }
        break;
      }

      case kBbDartOut: {
        if (person_too_close_dart || tracker.saw_fast_rally_ball(in.t, 1.0f) ||
            (in.t - dart_start_t) >= cfg.dart_timeout_s) {
          phase = kBbReturnPark;
          break;
        }
        // Slow-roll lead intercept: refresh tracked ball & lead creeping motion (0.10-0.65 m/s) by 0.35 s.
        refresh_lead_target(in.t);
        const float dist = std::hypot(target_wx - ekf.x, target_wy - ekf.y);
        // Anti-net-snag corridor: NEVER cruise parallel inside x < 0.55 m!
        // Stage on the safe x = 0.65 m lane until laterally aligned, then scoop perpendicular into the net.
        const bool near_net_ball = (target_wx < 0.50f);
        const bool need_stage = near_net_ball && (std::fabs(target_wy - ekf.y) > 0.25f);
        if (need_stage) {
          drive_toward(0.65f, target_wy, cfg.cruise_v_mps, &out.v_cmd, &out.w_cmd);
          out.intake_pull = 0;
        } else if (dist <= 0.65f) {
          phase = kBbScoopNet;
          scoop_start_t = in.t;
          drive_toward(target_wx, target_wy, cfg.approach_v_mps, &out.v_cmd, &out.w_cmd);
          out.intake_pull = 1;
        } else {
          const float v_cap = (dist < 1.0f) ? cfg.approach_v_mps : cfg.cruise_v_mps;
          drive_toward(target_wx, target_wy, v_cap, &out.v_cmd, &out.w_cmd);
          out.intake_pull = (dist < 1.0f) ? 1 : 0;
        }
        break;
      }

      case kBbScoopNet: {
        if (person_too_close_dart || tracker.saw_fast_rally_ball(in.t, 1.0f)) {
          phase = kBbReturnPark;
          break;
        }
        refresh_lead_target(in.t);
        out.intake_pull = 1;
        drive_toward(target_wx, target_wy, cfg.approach_v_mps * 0.6f, &out.v_cmd, &out.w_cmd);
        if (in.ball_count > last_ball_count || (in.t - scoop_start_t) >= 2.2f) {
          out.intake_pull = 0;
          out.v_cmd = 0.0f;
          out.w_cmd = 0.0f;
          phase = kBbReturnPark;
        }
        break;
      }

      case kBbReturnPark: {
        // Anti-net-snag reverse pull-out: if nose is near the net (x < 0.55 m) and facing the net,
        // back straight out into the safe lane BEFORE turning parallel toward park!
        if (ekf.x < 0.55f && std::cos(ekf.th) < -0.25f) {
          out.v_cmd = -0.35f;
          out.w_cmd = 0.0f;
          break;
        }
        const float dp = std::hypot(cfg.park_x - ekf.x, cfg.park_y - ekf.y);
        if (dp <= 0.25f) {
          const float dth = wrap_pi(cfg.park_th - ekf.th);
          if (std::fabs(dth) <= 0.12f) {
            phase = kBbParkedWatch;
            out.requested_vision_hz = proto::kWatchVisionHz;
          } else {
            out.w_cmd = std::clamp(2.5f * dth, -cfg.max_w_radps, cfg.max_w_radps);
          }
        } else {
          drive_toward(cfg.park_x, cfg.park_y, cfg.cruise_v_mps, &out.v_cmd, &out.w_cmd);
        }
        break;
      }

      case kBbAimPlayer: {
        if (person_too_close_dart || best_toss_target == nullptr || in.ball_count == 0 ||
            in.jam_latched != 0) {
          phase = kBbParkedWatch;
          out.w_cmd = 0.0f;
          out.target_rpm = 0;
          out.tilt_up = 0;
          if (person_too_close_dart) {
            out.beacon_state = kBeaconBlocked;
            out.chirp_event = kChirpBlocked;
          }
          break;
        }
        aim_bearing_rad = wrap_pi(best_toss_target->bearing_rad);
        aim_dist_m = best_toss_target->dist_m;
        active_toss_rpm = rpm_for_distance(aim_dist_m, &active_roll_mode);
        if (std::fabs(aim_bearing_rad) <= tol_rad) {
          phase = kBbSpinupToss;
          spinup_start_t = in.t;
          feed_seq = static_cast<uint8_t>(feed_seq + 1);
          out.feed_seq = feed_seq;
          out.target_rpm = active_toss_rpm;
          out.roll_mode = active_roll_mode;
          out.tilt_up = active_roll_mode ? 0 : 1;
        } else {
          out.w_cmd = std::clamp(2.8f * aim_bearing_rad, -cfg.max_w_radps, cfg.max_w_radps);
        }
        break;
      }

      case kBbSpinupToss: {
        // Abort safely on < 2.0 m bystander, jam, timeout (> 3.5 s), or target turning away / disappearing (#6)
        if (person_too_close_dart || in.jam_latched != 0 || (in.t - spinup_start_t) > 3.5f ||
            best_toss_target == nullptr) {
          phase = kBbParkedWatch;
          out.target_rpm = 0;
          out.tilt_up = 0;
          if (person_too_close_dart) {
            out.beacon_state = kBeaconBlocked;
            out.chirp_event = kChirpBlocked;
          }
          break;
        }
        out.target_rpm = active_toss_rpm;
        out.roll_mode = active_roll_mode;
        out.tilt_up = active_roll_mode ? 0 : 1;
        out.feed_seq = feed_seq;
        // Only accept exit confirmation matching THIS shot's feed_seq (#2)
        if (in.exit_confirmed != 0 && in.last_feed_seq_ack == feed_seq) {
          phase = kBbWarmHold;
          warm_hold_until_t = in.t + static_cast<float>(proto::kWarmHoldMs) / 1000.0f;
        }
        break;
      }

      case kBbWarmHold: {
        if (person_too_close_dart) {
          phase = kBbParkedWatch;
          out.target_rpm = 0;
          out.tilt_up = 0;
          out.beacon_state = kBeaconBlocked;
          out.chirp_event = kChirpBlocked;
        } else if ((click_toss || wave_call) && in.ball_count > 0 && in.jam_latched == 0 &&
                   best_toss_target != nullptr) {
          if (wave_call) wave_rearm_required = true;
          aim_bearing_rad = wrap_pi(best_toss_target->bearing_rad);
          aim_dist_m = best_toss_target->dist_m;
          active_toss_rpm = rpm_for_distance(aim_dist_m, &active_roll_mode);
          if (std::fabs(aim_bearing_rad) <= tol_rad) {
            phase = kBbSpinupToss;
            spinup_start_t = in.t;
            feed_seq = static_cast<uint8_t>(feed_seq + 1);
            out.feed_seq = feed_seq;
            out.target_rpm = active_toss_rpm;
            out.roll_mode = active_roll_mode;
            out.tilt_up = active_roll_mode ? 0 : 1;
          } else {
            phase = kBbAimPlayer;
          }
        } else if (in.t >= warm_hold_until_t || in.ball_count == 0 || in.jam_latched != 0) {
          phase = kBbReturnPark;
          out.target_rpm = 0;
          out.tilt_up = 0;
        } else {
          out.target_rpm = active_toss_rpm;
          out.roll_mode = active_roll_mode;
          out.tilt_up = active_roll_mode ? 0 : 1;
        }
        break;
      }

      default:
        phase = kBbParkedWatch;
        break;
    }

    if (!std::isfinite(out.v_cmd)) out.v_cmd = 0.0f;
    if (!std::isfinite(out.w_cmd)) out.w_cmd = 0.0f;

    out.phase = phase;
    if (in.jam_latched != 0) {
      out.beacon_state = kBeaconJam;
    } else if (phase == kBbPaused) {
      out.beacon_state = kBeaconPaused;
    } else if (phase == kBbSpinupToss || phase == kBbAimPlayer || phase == kBbWarmHold) {
      out.beacon_state = kBeaconTossWarn;
      if (phase == kBbSpinupToss && out.chirp_event == kChirpNone) {
        out.chirp_event = kChirpTossWarn;
      }
    } else if (phase == kBbDartOut || phase == kBbScoopNet) {
      out.beacon_state = kBeaconScooping;
    }
    last_vision_hz = out.requested_vision_hz;
    return out;
  }

  BallBoyStateSnapshot snapshot(uint8_t ball_count) const {
    return BallBoyStateSnapshot{ekf.x, ekf.y, ekf.th, static_cast<uint8_t>(phase),
                                ball_count, feed_seq, last_vision_hz};
  }

 private:
  // 3-iteration deceleration-aware moving-intercept predictor (matches sim_net_rebound_intercept.py).
  // Uses rolling deceleration a_roll = 0.08 * 9.81 m/s^2 for balls in [0.10, 2.20] m/s inside the net zone.
  // Preserves the 0.35 s short linear lead for slow net-parallel creeping balls (vx <= 0.05, spd <= 0.65).
  static void predict_decel_intercept(const NetBallTrack& tr, float rx, float ry, float v_cruise,
                                      float* out_wx, float* out_wy) {
    const float spd = std::hypot(tr.vx, tr.vy);
    float px = tr.wx;
    float py = tr.wy;
    if (spd >= 0.10f && spd <= NetBallTracker::kReboundMaxSpeedMps &&
        tr.wx <= proto::kNetZoneMaxXM) {
      if (spd <= 0.65f && tr.vx <= NetBallTracker::kReboundMinVxMps) {
        px = tr.wx + tr.vx * 0.35f;
        py = tr.wy + tr.vy * 0.35f;
      } else {
        const float ux = tr.vx / spd;
        const float uy = tr.vy / spd;
        const float t_stop = spd / NetBallTracker::kRollDecelMps2;
        const float v_est = std::max(0.40f, v_cruise);
        for (int iter = 0; iter < 3; ++iter) {
          const float dist = std::hypot(px - rx, py - ry);
          const float t_arr = std::min({t_stop, dist / v_est, 2.50f});
          const float travel =
              spd * t_arr - 0.5f * NetBallTracker::kRollDecelMps2 * t_arr * t_arr;
          px = tr.wx + ux * travel;
          py = tr.wy + uy * travel;
        }
      }
    }
    if (out_wx) *out_wx = std::clamp(px, 0.0f, NetBallTracker::kReboundDeepGateM);
    if (out_wy) *out_wy = std::clamp(py, -5.60f, 5.60f);
  }

  void refresh_lead_target(float t) {
    const NetBallTrack* tr = tracker.find_nearest_track(t, target_wx, target_wy, 1.00f);
    if (!tr) return;
    predict_decel_intercept(*tr, ekf.x, ekf.y, cfg.cruise_v_mps, &target_wx, &target_wy);
  }

  void drive_toward(float gx, float gy, float v_max, float* v_out, float* w_out) const {
    const float dx = gx - ekf.x;
    const float dy = gy - ekf.y;
    if (!std::isfinite(dx) || !std::isfinite(dy) || !std::isfinite(v_max)) {
      *v_out = 0.0f;
      *w_out = 0.0f;
      return;
    }
    const float dist = std::hypot(dx, dy);
    const float desired_th = std::atan2(dy, dx);
    const float err = wrap_pi(desired_th - ekf.th);
    *w_out = std::clamp(2.4f * err, -cfg.max_w_radps, cfg.max_w_radps);
    const float align = std::max(0.0f, std::cos(err));
    *v_out = std::clamp(dist * 1.4f, 0.15f, v_max) * align;
  }
};

}  // namespace ballboy
