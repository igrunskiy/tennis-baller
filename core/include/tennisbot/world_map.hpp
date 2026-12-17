#pragma once
// TennisBot V6.0 Court-Frame Persistent World Model + 0.25m Decaying Coverage Grid (Zero-Alloc C++17)

#include <algorithm>
#include <cmath>
#include <cstring>
#include "tennisbot/ekf.hpp"
#include "tennisbot/protocol.hpp"

namespace tb {

struct BallTrack {
  float wx = 0.0f, wy = 0.0f;
  float conf = 0.0f;
  int   hits = 0;
  float last_seen_t = 0.0f;
  float miss_t = 0.0f;
  uint8_t active = 0;
  uint8_t is_far_only = 0;
};

struct MicroTaboo {
  float wx = 0.0f, wy = 0.0f;
  float expire_t = 0.0f;
  uint8_t active = 0;
};

class WorldMap {
 public:
  static constexpr int kMaxTracks = 96;
  static constexpr int kMaxTaboos = 32;
  static constexpr float kCellM   = 0.25f;
  static constexpr int kGridX     = 76;  // 0 .. 19.0 m
  static constexpr int kGridY     = 76;  // -9.5 .. +9.5 m

  BallTrack  tracks[kMaxTracks];
  MicroTaboo taboos[kMaxTaboos];
  float      cov[kGridX][kGridY];  // 0.0 = unseen, 1.0 = thoroughly inspected

  bool  basket_known = false;
  float basket_wx = 0.0f;
  float basket_wy = 0.0f;
  float basket_best_r = 99.0f;

  int last_ir_total = 0;
  int verified_pickups = 0;

  void reset() {
    for (int i = 0; i < kMaxTracks; ++i) tracks[i] = BallTrack{};
    for (int i = 0; i < kMaxTaboos; ++i) taboos[i] = MicroTaboo{};
    std::memset(cov, 0, sizeof(cov));
    basket_known = false;
    basket_wx = basket_wy = 0.0f;
    basket_best_r = 99.0f;
    last_ir_total = 0;
    verified_pickups = 0;
  }

  static int gx(float wx) {
    int i = static_cast<int>(std::floor(wx / kCellM));
    return std::max(0, std::min(kGridX - 1, i));
  }
  static int gy(float wy) {
    int j = static_cast<int>(std::floor((wy + 9.5f) / kCellM));
    return std::max(0, std::min(kGridY - 1, j));
  }
  static float cell_cx(int ix) { return (ix + 0.5f) * kCellM; }
  static float cell_cy(int iy) { return (iy + 0.5f) * kCellM - 9.5f; }

  void update_basket(float blx, float bly, const CourtEkf& ekf) {
    if (blx < -80.0f || std::isnan(blx) || std::isnan(bly)) return;
    float wx, wy;
    ekf.to_court(blx, bly, wx, wy);
    if (wx < 0.5f || wx > ekf.fence_xmax - 0.4f || wy < ekf.fence_yright + 0.4f || wy > ekf.fence_yleft - 0.4f) {
      return;
    }
    const float r = std::hypot(blx, bly);
    if (!basket_known || (r < 4.5f && r < basket_best_r * 0.78f && std::hypot(wx - basket_wx, wy - basket_wy) >= 1.8f)) {
      basket_known = true;
      basket_wx = wx;
      basket_wy = wy;
      basket_best_r = r;
    } else if (std::hypot(wx - basket_wx, wy - basket_wy) < 1.8f) {
      // Weight closer sightings more strongly (pinhole range error ~ r^2)
      const float alpha = (r < 3.5f) ? 0.38f : ((r < 5.5f) ? 0.22f : 0.08f);
      basket_wx = (1.0f - alpha) * basket_wx + alpha * wx;
      basket_wy = (1.0f - alpha) * basket_wy + alpha * wy;
      if (r < basket_best_r) basket_best_r = r;
    }
    // Prune any ball tracks inside the standing basket skip ring (1.08 m -> zero unreachable spill-ball orbits!)
    for (int i = 0; i < kMaxTracks; ++i) {
      if (tracks[i].active && std::hypot(tracks[i].wx - basket_wx, tracks[i].wy - basket_wy) < 1.08f) {
        tracks[i].active = 0;
      }
    }
  }

  void add_taboo(float wx, float wy, float expire_t) {
    // Merge if already within 0.25 m
    for (int i = 0; i < kMaxTaboos; ++i) {
      if (taboos[i].active && std::hypot(taboos[i].wx - wx, taboos[i].wy - wy) < 0.28f) {
        taboos[i].expire_t = std::max(taboos[i].expire_t, expire_t);
        return;
      }
    }
    int slot = -1;
    float earliest = 1e9f;
    for (int i = 0; i < kMaxTaboos; ++i) {
      if (!taboos[i].active) { slot = i; break; }
      if (taboos[i].expire_t < earliest) { earliest = taboos[i].expire_t; slot = i; }
    }
    if (slot >= 0) {
      taboos[slot] = {wx, wy, expire_t, 1};
    }
  }

  bool is_taboo(float wx, float wy, float t, float radius = 0.35f) const {
    for (int i = 0; i < kMaxTaboos; ++i) {
      if (taboos[i].active && taboos[i].expire_t > t) {
        if (std::hypot(taboos[i].wx - wx, taboos[i].wy - wy) < radius) return true;
      }
    }
    return false;
  }

  void expire_taboos(float t) {
    for (int i = 0; i < kMaxTaboos; ++i) {
      if (taboos[i].active && taboos[i].expire_t <= t) taboos[i].active = 0;
    }
  }

  // Throat-IR / INA219 current-spike confirmation: delete balls physically ingested & reject wall-rub FPs!
  int on_ir_update(int ir_total, const CourtEkf& ekf, bool bumper_rub = false, bool has_vlock = false) {
    const int delta = ir_total - last_ir_total;
    if (delta <= 0) return 0;
    last_ir_total = ir_total;
    int verified = 0;
    for (int k = 0; k < delta; ++k) {
      int best = -1;
      float best_d = 0.95f;
      for (int i = 0; i < kMaxTracks; ++i) {
        if (!tracks[i].active) continue;
        float lx, ly;
        ekf.to_local(tracks[i].wx, tracks[i].wy, lx, ly);
        // Scooped ball was just ahead of or directly under the front chute
        if (lx > -0.35f && lx < 0.90f && std::fabs(ly) < 0.60f) {
          float d = std::hypot(lx - 0.25f, ly);
          if (d < best_d) { best_d = d; best = i; }
        }
      }
      if (best >= 0) {
        tracks[best].active = 0;
        ++verified;
      } else if (!bumper_rub || has_vlock) {
        ++verified;
      }
    }
    verified_pickups += verified;
    return verified;
  }

  void ingest_balls(const VisionBall* balls, int n_balls, float t, float dt, CourtEkf& ekf, const Config& /*cfg*/) {
    bool matched[kMaxTracks] = {};

    for (int b = 0; b < n_balls; ++b) {
      const uint8_t kind = balls[b].is_far;  // 0=CoreML near, 1=YCbCr near, 2=far cluster
      if (kind == 2) continue;
      const float lx = balls[b].lx, ly = balls[b].ly;
      const float r = std::hypot(lx, ly);
      // Cap CoreML track spawning at 5.6 m (beyond 5.6 m pinhole tilt error >0.8m spawns phantom duplicate tracks!)
      if (r < 0.20f || r > (kind == 0 ? 5.6f : 3.0f)) continue;
      float wx, wy;
      ekf.to_court(lx, ly, wx, wy);
      // Reject out-of-court glare/through-fence false detections!
      if (wx < -0.25f || wx > std::max(ekf.fence_xmax, 18.4f) + 0.55f ||
          wy < std::min(ekf.fence_yright, -9.1f) - 0.55f || wy > std::max(ekf.fence_yleft, 9.1f) + 0.55f) {
        continue;
      }
      wx = std::max(0.05f, std::min(18.60f, wx));
      wy = std::max(-9.30f, std::min(9.30f, wy));
      const float bk_skip_r = (r > 2.2f) ? 1.22f : 1.08f;
      if (basket_known && std::hypot(wx - basket_wx, wy - basket_wy) < bk_skip_r) continue;

      const float gate = (r < 3.0f) ? 0.42f : 0.68f;
      int best = -1;
      float best_d = gate;
      for (int i = 0; i < kMaxTracks; ++i) {
        if (!tracks[i].active) continue;
        float d = std::hypot(tracks[i].wx - wx, tracks[i].wy - wy);
        if (d < best_d) { best_d = d; best = i; }
      }
      if (best >= 0) {
        auto& tr = tracks[best];
        matched[best] = true;
        // Closer sightings get higher weight (pinhole noise scales as r^2)
        const float a = (r < 2.2f) ? 0.65f : ((r < 4.0f) ? 0.40f : 0.20f);
        tr.wx = (1.0f - a) * tr.wx + a * wx;
        tr.wy = (1.0f - a) * tr.wy + a * wy;
        tr.hits += 1;
        tr.conf = std::min(12.0f, tr.conf + ((r < 4.0f) ? 1.5f : 0.9f));
        tr.last_seen_t = t;
        tr.miss_t = 0.0f;
      } else if (kind == 0) {  // Only CoreML spawns new persistent court tracks (zero YCbCr basket/glare ghosts!)
        int slot = -1;
        float low_c = 1e9f;
        for (int i = 0; i < kMaxTracks; ++i) {
          if (!tracks[i].active) { slot = i; break; }
          if (tracks[i].conf < low_c) { low_c = tracks[i].conf; slot = i; }
        }
        if (slot >= 0) {
          tracks[slot] = {wx, wy, 1.0f, 1, t, 0.0f, 1, 0};
          matched[slot] = true;
        }
      }
    }

    // Merge any duplicate tracks within 0.45 m of each other (collapses far-vs-near pinhole duplicates!)
    for (int i = 0; i < kMaxTracks; ++i) {
      if (!tracks[i].active) continue;
      for (int j = i + 1; j < kMaxTracks; ++j) {
        if (!tracks[j].active) continue;
        if (std::hypot(tracks[i].wx - tracks[j].wx, tracks[i].wy - tracks[j].wy) < 0.45f) {
          if (tracks[i].conf >= tracks[j].conf) {
            tracks[i].hits = std::max(tracks[i].hits, tracks[j].hits);
            tracks[j].active = 0;
          } else {
            tracks[j].hits = std::max(tracks[i].hits, tracks[j].hits);
            tracks[i].active = 0;
            break;
          }
        }
      }
    }

    // Body-pass clearing + negative observation decay for tracks inside clear FOV that were NOT seen
    for (int i = 0; i < kMaxTracks; ++i) {
      if (!tracks[i].active || matched[i]) continue;
      auto& tr = tracks[i];
      float lx, ly;
      ekf.to_local(tr.wx, tr.wy, lx, ly);
      // Physical invariant: a ball cannot sit inside/under the solid robot chassis!
      // Once the chute/body has passed over it (lx in [-0.25, 0.28], |ly| < 0.28), clear the old track.
      if (lx > -0.25f && lx < 0.28f && std::fabs(ly) < 0.28f && (t - tr.last_seen_t) > 0.25f) {
        tr.active = 0;
        continue;
      }
      const float r = std::hypot(lx, ly);
      const float ang = std::fabs(std::atan2(ly, lx));
      // Check basket occlusion
      bool occ = false;
      if (basket_known) {
        float blx, bly;
        ekf.to_local(basket_wx, basket_wy, blx, bly);
        const float rb = std::hypot(blx, bly);
        if (rb > 0.3f && rb < r && std::fabs(wrap_angle(std::atan2(bly, blx) - std::atan2(ly, lx))) < 0.22f) {
          occ = true;
        }
      }
      const bool on_edge = (tr.wx > ekf.fence_xmax - 0.9f || tr.wx < 1.1f ||
                            tr.wy > ekf.fence_yleft - 0.9f || tr.wy < ekf.fence_yright + 0.9f);
      if (!occ && lx > 0.70f && r < 4.6f && ang < 0.68f) {
        tr.miss_t += dt;
        const float clear_s = on_edge ? 0.75f : 0.45f;
        if (tr.miss_t >= clear_s) {
          tr.active = 0;
        }
      } else if (tr.is_far_only && (t - tr.last_seen_t) > 18.0f) {
        tr.active = 0;
      } else if (tr.hits < 2 && (t - tr.last_seen_t) > 2.0f) {
        tr.active = 0;
      }
    }
  }

  // Update 0.25m Bayesian coverage grid using reliable CoreML detection range (<=5.0 m) + basket occlusion
  void update_coverage(const CourtEkf& ekf, float dt) {
    const float max_r = 5.0f;
    const int ix0 = gx(ekf.x - max_r), ix1 = gx(ekf.x + max_r);
    const int iy0 = gy(ekf.y - max_r), iy1 = gy(ekf.y + max_r);
    const float c = std::cos(ekf.th), s = std::sin(ekf.th);

    float b_ang = 0.0f, b_r = 99.0f;
    if (basket_known) {
      float blx, bly;
      ekf.to_local(basket_wx, basket_wy, blx, bly);
      b_r = std::hypot(blx, bly);
      b_ang = std::atan2(bly, blx);
    }

    for (int ix = ix0; ix <= ix1; ++ix) {
      const float wx = cell_cx(ix);
      if (wx < 0.1f || wx > ekf.fence_xmax - 0.1f) continue;
      for (int iy = iy0; iy <= iy1; ++iy) {
        const float wy = cell_cy(iy);
        if (wy < ekf.fence_yright + 0.1f || wy > ekf.fence_yleft - 0.1f) continue;
        const float dx = wx - ekf.x, dy = wy - ekf.y;
        const float lx = c * dx + s * dy;
        if (lx < 0.55f || lx > max_r) continue;
        const float ly = -s * dx + c * dy;
        const float r = std::hypot(lx, ly);
        if (r > max_r) continue;
        const float ang = std::atan2(ly, lx);
        if (std::fabs(ang) > 0.78f) continue;  // ~45 deg half-FOV reliable detection cone
        // Basket occlusion shadow
        if (basket_known && b_r > 0.3f && b_r < r && std::fabs(wrap_angle(ang - b_ang)) < 0.20f) {
          continue;
        }
        const float gain = (r < 3.5f) ? (1.8f * dt) : (0.75f * dt);
        cov[ix][iy] = std::min(1.0f, cov[ix][iy] + gain);
      }
    }
  }

  // Decay coverage around a disturbance (corner scrape / wing-kick miss recovery) so escapees get re-checked
  void decay_near(float wx, float wy, float radius_m, float factor) {
    const int ix0 = gx(wx - radius_m), ix1 = gx(wx + radius_m);
    const int iy0 = gy(wy - radius_m), iy1 = gy(wy + radius_m);
    for (int ix = ix0; ix <= ix1; ++ix) {
      for (int iy = iy0; iy <= iy1; ++iy) {
        if (std::hypot(cell_cx(ix) - wx, cell_cy(iy) - wy) <= radius_m) {
          cov[ix][iy] *= factor;
        }
      }
    }
  }

  float coverage_pct(const CourtEkf& ekf) const {
    int seen = 0, tot = 0;
    const int ix0 = gx(0.4f), ix1 = gx(ekf.fence_xmax - 0.3f);
    const int iy0 = gy(ekf.fence_yright + 0.3f), iy1 = gy(ekf.fence_yleft - 0.3f);
    for (int ix = ix0; ix <= ix1; ++ix) {
      for (int iy = iy0; iy <= iy1; ++iy) {
        ++tot;
        if (cov[ix][iy] >= 0.45f) ++seen;
      }
    }
    return tot > 0 ? (100.0f * seen / tot) : 0.0f;
  }

  int count_confirmed(float t) const {
    int n = 0;
    for (int i = 0; i < kMaxTracks; ++i) {
      if (!tracks[i].active || tracks[i].hits < 2 || is_taboo(tracks[i].wx, tracks[i].wy, t)) continue;
      if (basket_known && std::hypot(tracks[i].wx - basket_wx, tracks[i].wy - basket_wy) < 1.08f) continue;
      ++n;
    }
    return n;
  }

  // Find best unseen court pocket (returns true if found, places vantage target into out_x, out_y)
  bool find_best_frontier(const CourtEkf& ekf, float& out_x, float& out_y) const {
    // Score 1.5 m x 1.5 m macro-blocks of unseen cells (prioritize walls/corners where balls collect!)
    float best_score = -1e9f;
    bool found = false;
    const float xmin = 1.1f, xmax = ekf.fence_xmax - 0.9f;
    const float ymin = ekf.fence_yright + 0.9f, ymax = ekf.fence_yleft - 0.9f;
    for (float bx = xmin; bx <= xmax; bx += 1.5f) {
      for (float by = ymin; by <= ymax; by += 1.5f) {
        if (basket_known && std::hypot(bx - basket_wx, by - basket_wy) < 1.3f) continue;
        int unseen = 0, tot = 0;
        for (int dx = -2; dx <= 2; ++dx) {
          for (int dy = -2; dy <= 2; ++dy) {
            int ix = gx(bx) + dx, iy = gy(by) + dy;
            if (ix < 0 || ix >= kGridX || iy < 0 || iy >= kGridY) continue;
            float cx = cell_cx(ix), cy = cell_cy(iy);
            if (cx < 0.2f || cx > ekf.fence_xmax - 0.2f || cy < ekf.fence_yright + 0.2f || cy > ekf.fence_yleft - 0.2f) continue;
            ++tot;
            if (cov[ix][iy] < 0.40f) ++unseen;
          }
        }
        if (tot == 0 || unseen < 4) continue;
        const float frac = static_cast<float>(unseen) / tot;
        const bool perimeter = (bx > ekf.fence_xmax - 2.4f || by > ekf.fence_yleft - 2.4f || by < ekf.fence_yright + 2.4f || bx < 2.2f);
        const float dist = std::hypot(bx - ekf.x, by - ekf.y);
        if (dist < 1.2f) continue;
        const float score = (perimeter ? 2.2f : 1.0f) * frac * 10.0f - 0.35f * dist;
        if (score > best_score) {
          best_score = score;
          // Stand 1.8 m inward from perimeter pocket so the 106 deg camera sweeps it cleanly
          out_x = std::max(1.2f, std::min(ekf.fence_xmax - 1.2f, bx));
          out_y = std::max(ekf.fence_yright + 1.2f, std::min(ekf.fence_yleft - 1.2f, by));
          found = true;
        }
      }
    }
    return found;
  }
};

}  // namespace tb
