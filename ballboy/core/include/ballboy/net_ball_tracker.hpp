#pragma once
// Dedicated 12 m net-span ball velocity tracker for BallBoy Mini (OP-COURT POCKET).
// Solves WorldMap's 5.6 m range cap and adds (vx, vy) speed estimation for rally-end detection.

#include <cmath>
#include <cstdint>
#include "ballboy/ballboy_protocol_consts.hpp"

namespace ballboy {

struct BallObs {
  float wx;      // Court X from net (m)
  float wy;      // Court Y from centerline (m)
  float range_m; // Distance from robot (m), up to 13.0 m
};

struct NetBallTrack {
  float wx = 0.0f;
  float wy = 0.0f;
  float vx = 0.0f;
  float vy = 0.0f;
  float anchor_wx = 0.0f;
  float anchor_wy = 0.0f;
  float first_settled_t = -1.0f;
  float last_seen_t = -1.0f;
  int obs_count = 0;
  bool active = false;
};

class NetBallTracker {
 public:
  static constexpr int kMaxTracks = 16;
  static constexpr float kMaxTrackRangeM = 15.0f;
  static constexpr float kAssocDistM = 1.10f;
  static constexpr float kStaleSec = 1.50f;
  static constexpr float kRollDecelMps2 = 0.06f * 9.81f;  // 0.5886 m/s^2 unified acrylic hardcourt friction
  static constexpr float kReboundMinSpeedMps = 0.20f;
  static constexpr float kReboundMaxSpeedMps = 2.20f;
  static constexpr float kReboundDeepGateM = 3.20f;
  static constexpr float kReboundNetMinXM = 0.05f;
  static constexpr float kReboundNetMaxXM = 2.20f;
  static constexpr float kReboundMinVxMps = 0.05f;

  void reset() {
    for (int i = 0; i < kMaxTracks; ++i) tracks_[i] = NetBallTrack{};
    last_fast_ball_t_ = -99.0f;
  }

  void update(float t, const BallObs* obs, int32_t n_obs, bool is_moving = false) {
    if (!std::isfinite(t)) return;
    // Expire stale tracks
    for (int i = 0; i < kMaxTracks; ++i) {
      if (tracks_[i].active && (t - tracks_[i].last_seen_t) > kStaleSec) {
        tracks_[i].active = false;
      }
    }
    if (!obs || n_obs <= 0) return;

    auto is_net_zone = [](float wx, float wy) -> bool {
      return (wx >= 0.0f && wx <= kReboundDeepGateM && std::fabs(wy) <= 5.60f);
    };

    // 1-to-1 globally greedy nearest-pair matching so two balls < 1.10 m apart near the net
    // NEVER overwrite the same track on the same frame or ping-pong into a fake >2.5 m/s speed spike.
    constexpr int32_t kMaxObsFrame = 32;
    const int32_t count = (n_obs > kMaxObsFrame) ? kMaxObsFrame : n_obs;
    bool obs_valid[kMaxObsFrame]{};
    bool obs_matched[kMaxObsFrame]{};
    bool track_matched[kMaxTracks]{};

    for (int32_t j = 0; j < count; ++j) {
      const BallObs& b = obs[j];
      if (!std::isfinite(b.wx) || !std::isfinite(b.wy) || !std::isfinite(b.range_m)) continue;
      if (b.range_m < 0.0f || b.range_m > kMaxTrackRangeM) continue;
      if (b.wx < -1.0f || b.wx > 14.5f || std::fabs(b.wy) > 6.80f) continue;
      obs_valid[j] = true;
    }

    // Repeatedly lock the globally closest valid (obs, active track) pair within gate.
    for (int iter = 0; iter < kMaxTracks; ++iter) {
      int best_j = -1;
      int best_i = -1;
      float best_d = 1e9f;
      for (int32_t j = 0; j < count; ++j) {
        if (!obs_valid[j] || obs_matched[j]) continue;
        const BallObs& b = obs[j];
        for (int i = 0; i < kMaxTracks; ++i) {
          if (!tracks_[i].active || track_matched[i]) continue;
          const float dt = t - tracks_[i].last_seen_t;
          const float range_gate = std::max(kAssocDistM, 0.22f * b.range_m);
          const float max_assoc = (dt > 0.02f) ? std::max(range_gate, 12.0f * dt) : range_gate;
          const float d = std::hypot(b.wx - tracks_[i].wx, b.wy - tracks_[i].wy);
          if (d < max_assoc && d < best_d) {
            best_d = d;
            best_j = j;
            best_i = i;
          }
        }
      }
      if (best_j < 0 || best_i < 0) break;

      obs_matched[best_j] = true;
      track_matched[best_i] = true;
      const BallObs& b = obs[best_j];
      NetBallTrack& tr = tracks_[best_i];
      const float dt = t - tr.last_seen_t;
      // Low-camera pinhole depth noise is <1.8 cm within 2.2 m even under driving bounce;
      // beyond 2.2 m (and growing as R^2/H past 4 m), smooth position & velocity during chassis motion.
      const float r_far = std::max(0.0f, b.range_m - 4.0f);
      float pos_alpha = (b.range_m <= 2.2f)
                            ? 1.0f
                            : (b.range_m <= 4.0f)
                                  ? (is_moving ? 0.45f : 1.0f)
                                  : std::clamp(1.0f / (1.0f + 0.25f * r_far * r_far), 0.08f, is_moving ? 0.30f : 1.0f);
      float vel_alpha = (b.range_m <= 2.2f)
                            ? 0.50f
                            : (b.range_m <= 4.0f)
                                  ? (is_moving ? 0.25f : 0.50f)
                                  : std::clamp(pos_alpha * 0.50f, 0.05f, 0.50f);
      const float new_wx = tr.wx + pos_alpha * (b.wx - tr.wx);
      const float new_wy = tr.wy + pos_alpha * (b.wy - tr.wy);
      if (dt > 0.02f) {
        const float raw_disp = std::hypot(b.wx - tr.wx, b.wy - tr.wy);
        const float ivx = (new_wx - tr.wx) / dt;
        const float ivy = (new_wy - tr.wy) / dt;
        const float raw_vx = (b.wx - tr.wx) / dt;
        const float raw_vy = (b.wy - tr.wy) / dt;
        // Expected 2-sigma single-frame homography jitter radius at range R (Z=289 mm)
        const float move_mult = is_moving ? 2.5f : 1.0f;
        const float jitter_step = move_mult * (0.06f + 0.012f * b.range_m + 0.008f * r_far * r_far);
        const float fast_disp_floor = std::max(0.22f, 2.2f * jitter_step);
        if (std::isfinite(ivx) && std::isfinite(ivy)) {
          if (tr.obs_count <= 1) {
            if (raw_disp >= fast_disp_floor && std::hypot(raw_vx, raw_vy) > proto::kRallyFastBallMps) {
              tr.vx = raw_vx;
              tr.vy = raw_vy;
            } else {
              tr.vx = ivx;
              tr.vy = ivy;
            }
          } else if ((!is_moving || b.range_m <= 4.5f) &&
                     raw_disp >= std::max(0.45f, 2.5f * jitter_step) &&
                     std::hypot(raw_vx, raw_vy) > (is_moving ? 5.0f : 3.5f)) {
            // Sudden high-speed rally shot entering track: respond quickly without far-range driving-bounce false trips
            tr.vx = 0.5f * tr.vx + 0.5f * raw_vx;
            tr.vy = 0.5f * tr.vy + 0.5f * raw_vy;
          } else {
            tr.vx = (1.0f - vel_alpha) * tr.vx + vel_alpha * ivx;
            tr.vy = (1.0f - vel_alpha) * tr.vy + vel_alpha * ivy;
          }
        }
      }
      tr.wx = new_wx;
      tr.wy = new_wy;
      tr.last_seen_t = t;
      tr.obs_count++;

      // Settled dwell uses anchor-circle containment (immune to zero-mean 15 Hz pixel jitter!)
      // while fast-rally check requires true filtered speed > kRallyFastBallMps AND displacement past jitter floor.
      const float move_settle_mult = is_moving ? 2.5f : 1.0f;
      const float settle_radius =
          move_settle_mult * std::max(0.14f, 0.032f * b.range_m + 0.0045f * b.range_m * b.range_m);
      const float anchor_drift = std::hypot(tr.wx - tr.anchor_wx, tr.wy - tr.anchor_wy);
      const float spd = std::hypot(tr.vx, tr.vy);
      const float fast_thresh = is_moving ? std::max(proto::kRallyFastBallMps, 4.0f) : proto::kRallyFastBallMps;
      if (spd > fast_thresh + 1e-3f && anchor_drift > settle_radius) {
        last_fast_ball_t_ = t;
        tr.anchor_wx = tr.wx;
        tr.anchor_wy = tr.wy;
        tr.first_settled_t = -1.0f;
      } else if (anchor_drift <= settle_radius) {
        if (tr.first_settled_t < 0.0f) tr.first_settled_t = t;
      } else {
        // Ball moved meaningfully away from anchor -> re-anchor & restart dwell timer
        tr.anchor_wx = tr.wx;
        tr.anchor_wy = tr.wy;
        tr.first_settled_t = (spd < proto::kBallSettledSpeedMps) ? t : -1.0f;
      }
    }

    // Spawn new tracks for unmatched valid observations.
    for (int32_t j = 0; j < count; ++j) {
      if (!obs_valid[j] || obs_matched[j]) continue;
      const BallObs& b = obs[j];
      int slot = -1;
      for (int i = 0; i < kMaxTracks; ++i) {
        if (!tracks_[i].active) {
          slot = i;
          break;
        }
      }
      // Priority eviction when full: prevent >16 out-of-zone / 1-frame noisy distractors
      // from starving real net-zone or near-robot balls.
      if (slot < 0) {
        const bool incoming_priority = is_net_zone(b.wx, b.wy) || (b.range_m <= 2.50f);
        int victim = -1;
        int best_rank = -1;
        float oldest_seen = 1e30f;
        for (int i = 0; i < kMaxTracks; ++i) {
          if (track_matched[i]) continue;
          const NetBallTrack& tr = tracks_[i];
          const bool tr_net = is_net_zone(tr.wx, tr.wy);
          const bool tr_stale_noise = ((t - tr.last_seen_t) > 0.05f) && (tr.obs_count <= 1);
          int rank = -1;
          if (incoming_priority && !tr_net && tr.obs_count <= 2) {
            rank = (tr.obs_count <= 1) ? 3 : 2;
          } else if (tr_stale_noise && (!tr_net || incoming_priority)) {
            rank = !tr_net ? 2 : 1;
          }
          if (rank > best_rank || (rank == best_rank && rank >= 0 && tr.last_seen_t < oldest_seen)) {
            best_rank = rank;
            oldest_seen = tr.last_seen_t;
            victim = i;
          }
        }
        slot = victim;
      }
      if (slot >= 0) {
        track_matched[slot] = true;
        tracks_[slot].active = true;
        tracks_[slot].wx = b.wx;
        tracks_[slot].wy = b.wy;
        tracks_[slot].anchor_wx = b.wx;
        tracks_[slot].anchor_wy = b.wy;
        tracks_[slot].vx = 0.0f;
        tracks_[slot].vy = 0.0f;
        tracks_[slot].first_settled_t = t;
        tracks_[slot].last_seen_t = t;
        tracks_[slot].obs_count = 1;
      }
    }
  }

  bool saw_fast_rally_ball(float t, float window_sec) const {
    if (!std::isfinite(t) || !std::isfinite(window_sec)) return false;
    return (t - last_fast_ball_t_) <= window_sec;
  }

  const NetBallTrack* best_settled_net_ball(float t) const {
    if (!std::isfinite(t)) return nullptr;
    const NetBallTrack* best = nullptr;
    float best_score = 1e9f;
    for (int i = 0; i < kMaxTracks; ++i) {
      const NetBallTrack& tr = tracks_[i];
      if (!tr.active) continue;
      if ((t - tr.last_seen_t) > 0.6f) continue;
      if (tr.wx < 0.0f || tr.wx > proto::kNetZoneMaxXM) continue;
      // Near/mid net strictly inside doubles sideline (5.60 m); far opposite post (wy < -4.5 m,
      // >10 m from +Y park) allows up to 6.50 m initial radial pitch-bias margin until robot closes in.
      const float max_wy = (tr.wy < -4.5f) ? 6.50f : 5.60f;
      if (std::fabs(tr.wy) > max_wy) continue;
      if (tr.first_settled_t < 0.0f) continue;
      if ((t - tr.first_settled_t) < proto::kBallSettledDwellSec) continue;
      const float score = std::fabs(tr.wx) + 0.25f * std::fabs(tr.wy);
      if (score < best_score) {
        best_score = score;
        best = &tr;
      }
    }
    return best;
  }

  // Selects a slowly rolling net-rebound ball moving back into court (+x) near the net.
  // Hard safety locks: rejects >2.20 m/s rebounds (and anything >2.5 m/s live shots) and
  // any ball whose predicted deceleration stop point rolls past kReboundDeepGateM (3.20 m).
  const NetBallTrack* best_net_rebound_ball(float t) const {
    if (!std::isfinite(t)) return nullptr;
    if (saw_fast_rally_ball(t, 0.5f)) return nullptr;
    const NetBallTrack* best = nullptr;
    float best_score = 1e9f;
    for (int i = 0; i < kMaxTracks; ++i) {
      const NetBallTrack& tr = tracks_[i];
      if (!tr.active || tr.obs_count < 2) continue;
      if ((t - tr.last_seen_t) > 0.6f) continue;
      if (tr.wx < kReboundNetMinXM || tr.wx > kReboundNetMaxXM) continue;
      if (std::fabs(tr.wy) > 5.60f) continue;
      if (tr.vx <= kReboundMinVxMps) continue;

      const float spd = std::hypot(tr.vx, tr.vy);
      if (spd < kReboundMinSpeedMps || spd > kReboundMaxSpeedMps) continue;

      const float d_stop = (spd * spd) / (2.0f * kRollDecelMps2);
      const float x_stop = tr.wx + d_stop * (tr.vx / spd);
      if (x_stop > kReboundDeepGateM) continue;

      const float score = std::fabs(tr.wx) + 0.25f * std::fabs(tr.wy);
      if (score < best_score) {
        best_score = score;
        best = &tr;
      }
    }
    return best;
  }

  // Returns the soonest-arriving ball rolling toward the parked robot's intake mouth
  // within max_range_m (2.5 m), speed in [0.30, kRallyFastBallMps], and projected
  // lateral miss <= max_lat_miss_m (0.10 m inside the 220 mm closed ski-tip wings).
  const NetBallTrack* best_incoming_feed_ball(float t, float rx, float ry, float rth,
                                              float max_range_m = 2.50f,
                                              float max_lat_miss_m = 0.10f) const {
    if (!std::isfinite(t) || !std::isfinite(rx) || !std::isfinite(ry) || !std::isfinite(rth)) {
      return nullptr;
    }
    const float fx = std::cos(rth);
    const float fy = std::sin(rth);
    const float lx = -fy;
    const float ly = fx;
    const NetBallTrack* best = nullptr;
    float best_t_hit = 1e9f;

    for (int i = 0; i < kMaxTracks; ++i) {
      const NetBallTrack& tr = tracks_[i];
      if (!tr.active || tr.obs_count < 2) continue;
      if ((t - tr.last_seen_t) > 0.6f) continue;

      const float spd = std::hypot(tr.vx, tr.vy);
      if (spd < 0.30f || spd > proto::kRallyFastBallMps + 1e-3f) continue;

      const float dx = tr.wx - rx;
      const float dy = tr.wy - ry;
      const float dist = std::hypot(dx, dy);
      if (dist > max_range_m) continue;

      const float p_fwd = dx * fx + dy * fy;
      const float p_lat = dx * lx + dy * ly;
      const float v_fwd = tr.vx * fx + tr.vy * fy;
      const float v_lat = tr.vx * lx + tr.vy * ly;

      // Must be in front of intake and moving toward it.
      if (p_fwd < -0.05f || v_fwd >= -0.15f) continue;
      const float t_hit = std::max(0.0f, -p_fwd / v_fwd);
      const float miss_lat = std::fabs(p_lat + v_lat * t_hit);
      if (miss_lat > max_lat_miss_m) continue;

      if (t_hit < best_t_hit) {
        best_t_hit = t_hit;
        best = &tr;
      }
    }
    return best;
  }

  // Finds the nearest fresh track within max_dist_m for slow-roll lead intercept during dart/scoop.
  const NetBallTrack* find_nearest_track(float t, float wx, float wy,
                                         float max_dist_m = 1.00f) const {
    if (!std::isfinite(t) || !std::isfinite(wx) || !std::isfinite(wy)) return nullptr;
    const NetBallTrack* best = nullptr;
    float best_d = max_dist_m;
    for (int i = 0; i < kMaxTracks; ++i) {
      const NetBallTrack& tr = tracks_[i];
      if (!tr.active) continue;
      if ((t - tr.last_seen_t) > 0.6f) continue;
      const float spd = std::hypot(tr.vx, tr.vy);
      if (spd > proto::kRallyFastBallMps + 1e-3f) continue;
      const float d = std::hypot(tr.wx - wx, tr.wy - wy);
      if (d <= best_d) {
        best_d = d;
        best = &tr;
      }
    }
    return best;
  }

 private:
  NetBallTrack tracks_[kMaxTracks]{};
  float last_fast_ball_t_ = -99.0f;
};

}  // namespace ballboy
