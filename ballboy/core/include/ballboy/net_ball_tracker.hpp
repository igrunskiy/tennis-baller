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
  float first_settled_t = -1.0f;
  float last_seen_t = -1.0f;
  bool active = false;
};

class NetBallTracker {
 public:
  static constexpr int kMaxTracks = 16;
  static constexpr float kMaxTrackRangeM = 13.0f;
  static constexpr float kAssocDistM = 1.10f;
  static constexpr float kStaleSec = 1.50f;

  void reset() {
    for (int i = 0; i < kMaxTracks; ++i) tracks_[i] = NetBallTrack{};
    last_fast_ball_t_ = -99.0f;
  }

  void update(float t, const BallObs* obs, int32_t n_obs) {
    // Expire stale tracks
    for (int i = 0; i < kMaxTracks; ++i) {
      if (tracks_[i].active && (t - tracks_[i].last_seen_t) > kStaleSec) {
        tracks_[i].active = false;
      }
    }
    if (!obs || n_obs <= 0) return;

    for (int32_t j = 0; j < n_obs; ++j) {
      const BallObs& b = obs[j];
      if (b.range_m < 0.0f || b.range_m > kMaxTrackRangeM) continue;

      int best = -1;
      float best_d = 1e9f;
      for (int i = 0; i < kMaxTracks; ++i) {
        if (!tracks_[i].active) continue;
        const float dt = t - tracks_[i].last_seen_t;
        const float max_assoc = (dt > 0.02f) ? std::max(kAssocDistM, 12.0f * dt) : kAssocDistM;
        const float d = std::hypot(b.wx - tracks_[i].wx, b.wy - tracks_[i].wy);
        if (d < max_assoc && d < best_d) {
          best_d = d;
          best = i;
        }
      }

      if (best >= 0) {
        NetBallTrack& tr = tracks_[best];
        const float dt = t - tr.last_seen_t;
        if (dt > 0.02f) {
          const float ivx = (b.wx - tr.wx) / dt;
          const float ivy = (b.wy - tr.wy) / dt;
          tr.vx = 0.5f * tr.vx + 0.5f * ivx;
          tr.vy = 0.5f * tr.vy + 0.5f * ivy;
        }
        tr.wx = b.wx;
        tr.wy = b.wy;
        tr.last_seen_t = t;
        const float spd = std::hypot(tr.vx, tr.vy);
        if (spd > proto::kRallyFastBallMps) {
          last_fast_ball_t_ = t;
          tr.first_settled_t = -1.0f;
        } else if (spd < proto::kBallSettledSpeedMps) {
          if (tr.first_settled_t < 0.0f) tr.first_settled_t = t;
        } else {
          tr.first_settled_t = -1.0f;
        }
      } else {
        for (int i = 0; i < kMaxTracks; ++i) {
          if (!tracks_[i].active) {
            tracks_[i].active = true;
            tracks_[i].wx = b.wx;
            tracks_[i].wy = b.wy;
            tracks_[i].vx = 0.0f;
            tracks_[i].vy = 0.0f;
            tracks_[i].first_settled_t = t;
            tracks_[i].last_seen_t = t;
            break;
          }
        }
      }
    }
  }

  bool saw_fast_rally_ball(float t, float window_sec) const {
    return (t - last_fast_ball_t_) <= window_sec;
  }

  const NetBallTrack* best_settled_net_ball(float t) const {
    const NetBallTrack* best = nullptr;
    float best_score = 1e9f;
    for (int i = 0; i < kMaxTracks; ++i) {
      const NetBallTrack& tr = tracks_[i];
      if (!tr.active) continue;
      if ((t - tr.last_seen_t) > 0.6f) continue;
      if (tr.wx < 0.0f || tr.wx > proto::kNetZoneMaxXM) continue;
      if (std::fabs(tr.wy) > 5.60f) continue;  // Strictly inside own doubles sidelines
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

 private:
  NetBallTrack tracks_[kMaxTracks]{};
  float last_fast_ball_t_ = -99.0f;
};

}  // namespace ballboy
