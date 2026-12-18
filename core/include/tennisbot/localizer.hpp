#pragma once
// TennisBot Global 360-deg Court Self-Localizer (Zero-Alloc C++17)
// - Makes ZERO assumptions about where the robot starts on the court.
// - Accumulates deduplicated painted court lines (cls=0), fence bases (cls=1),
//   net lines (cls=2), and net forward rays (net_lx) during an in-place 360-deg look-around.
// - Solves global (x, y, th0) across the entire half-court via mod-90 heading extraction +
//   coarse-to-fine 2D grid search, enforcing strict multi-axis + uniqueness + residual gates.
// - If ambiguous or insufficient landmarks exist, returns false so the robot refuses to start
//   and asks the human operator to set the starting point on the court map.

#include <algorithm>
#include <cmath>
#include <cstdint>
#include "tennisbot/ekf.hpp"
#include "tennisbot/protocol.hpp"

namespace tb {

class GlobalLocalizer {
 public:
  static constexpr int kMaxLineObs = 96;
  static constexpr int kMaxNetRays = 32;
  static constexpr float kPi = 3.14159265f;

  struct ScanLineObs {
    float rho;
    float alpha0;      // Line normal bearing in start-of-spin frame (rad)
    float yaw_at_obs;  // Robot scan_yaw when observed (rad)
    uint8_t cls;       // 0=paint, 1=fence, 2=net
    uint8_t hits;
  };

  struct ScanNetRay {
    float net_lx;
    float yaw_at_obs;
    uint8_t hits;
  };

  struct Candidate {
    float x = 0.0f;
    float y = 0.0f;
    float th0 = 0.0f;
    float score = -1e9f;
    float mean_err = 9.9f;
    int distinct_x = 0;
    int distinct_y = 0;
    int distinct_total = 0;
    bool net_matched = false;
  };

  ScanLineObs line_obs[kMaxLineObs]{};
  int n_line_obs = 0;
  ScanNetRay net_rays[kMaxNetRays]{};
  int n_net_rays = 0;

  void reset() {
    n_line_obs = 0;
    n_net_rays = 0;
  }

  void ingest(const VisionLine* lines, int n_lines, float net_lx, float scan_yaw) {
    if (lines && n_lines > 0) {
      for (int i = 0; i < n_lines; ++i) {
        const auto& ln = lines[i];
        if (!std::isfinite(ln.rho) || !std::isfinite(ln.alpha)) continue;
        if (ln.rho < 0.05f || ln.rho > 14.0f || ln.cls > 2) continue;
        const float a0 = wrap_angle(ln.alpha + scan_yaw);

        // Deduplicate nearly identical line observations from consecutive camera frames
        bool merged = false;
        for (int j = 0; j < n_line_obs; ++j) {
          auto& ex = line_obs[j];
          if (ex.cls != ln.cls) continue;
          if (std::fabs(ex.rho - ln.rho) <= 0.24f &&
              std::fabs(wrap_angle(a0 - ex.alpha0)) <= 0.14f) {
            const float w = 1.0f / static_cast<float>(std::min<int>(ex.hits + 1, 6));
            ex.rho = (1.0f - w) * ex.rho + w * ln.rho;
            ex.alpha0 = wrap_angle(ex.alpha0 + w * wrap_angle(a0 - ex.alpha0));
            if (ex.hits < 20) ++ex.hits;
            merged = true;
            break;
          }
        }
        if (!merged && n_line_obs < kMaxLineObs) {
          line_obs[n_line_obs++] = {ln.rho, a0, scan_yaw, ln.cls, 1};
        }
      }
    }

    if (std::isfinite(net_lx) && net_lx >= 0.25f && net_lx <= 12.0f) {
      bool merged = false;
      for (int j = 0; j < n_net_rays; ++j) {
        auto& ex = net_rays[j];
        if (std::fabs(wrap_angle(scan_yaw - ex.yaw_at_obs)) <= 0.16f) {
          const float w = 1.0f / static_cast<float>(std::min<int>(ex.hits + 1, 6));
          ex.net_lx = (1.0f - w) * ex.net_lx + w * net_lx;
          if (ex.hits < 20) ++ex.hits;
          merged = true;
          break;
        }
      }
      if (!merged && n_net_rays < kMaxNetRays) {
        net_rays[n_net_rays++] = {net_lx, scan_yaw, 1};
      }
    }
  }

  /// Evaluates a candidate start-of-spin pose (x, y, th0) against all accumulated scan observations.
  Candidate evaluate(const CourtEkf& ref_ekf, float x, float y, float th0) const {
    Candidate cand;
    cand.x = x;
    cand.y = y;
    cand.th0 = wrap_angle(th0);

    float total_score = 0.0f;
    float err_sum = 0.0f;
    int err_cnt = 0;
    uint32_t mask_x = 0;
    uint32_t mask_y = 0;
    bool net_hit = false;

    // 1. Score observed court/fence/net lines
    for (int i = 0; i < n_line_obs; ++i) {
      const auto& obs = line_obs[i];
      float best_s = 0.0f;
      float best_er = 9.9f;
      int best_idx = -1;

      const float w_cls = (obs.cls == 0) ? 2.6f : (obs.cls == 2 ? 2.2f : 0.9f);
      const float er_tol = (obs.cls == 1) ? 0.85f : 0.48f;
      const float er_sig = (obs.cls == 1) ? 0.38f : 0.20f;
      const float ea_tol = 0.22f;  // ~12.6 deg
      const float ea_sig = 0.10f;  // ~5.7 deg

      for (int idx = 0; idx < CourtEkf::kNumLines; ++idx) {
        const auto& ln = ref_ekf.lines[idx];
        if (ln.cls != obs.cls) continue;

        float r_hat = ln.d - (ln.nx * x + ln.ny * y);
        float a_hat = std::atan2(ln.ny, ln.nx) - cand.th0;
        if (r_hat < 0.0f) {
          r_hat = -r_hat;
          a_hat += kPi;
        }
        const float er = std::fabs(obs.rho - r_hat);
        const float ea = std::fabs(wrap_angle(obs.alpha0 - a_hat));
        if (er > er_tol || ea > ea_tol) continue;

        // Exact finite-segment visibility check: closest point on [x0..x1, y0..y1] must be within sight range!
        const float signed_d = ln.d - (ln.nx * x + ln.ny * y);
        const float fx = x + signed_d * ln.nx;
        const float fy = y + signed_d * ln.ny;
        const float cx = std::max(std::min(ln.x0, ln.x1), std::min(std::max(ln.x0, ln.x1), fx));
        const float cy = std::max(std::min(ln.y0, ln.y1), std::min(std::max(ln.y0, ln.y1), fy));
        if (std::hypot(cx - x, cy - y) > 9.5f) continue;

        const float z = 0.5f * ((er / er_sig) * (er / er_sig) + (ea / ea_sig) * (ea / ea_sig));
        const float s = w_cls * std::exp(-z);
        if (s > best_s) {
          best_s = s;
          best_er = er;
          best_idx = idx;
        }
      }

      if (best_idx >= 0) {
        total_score += best_s;
        err_sum += best_er;
        ++err_cnt;
        const auto& ln = ref_ekf.lines[best_idx];
        if (std::fabs(ln.nx) > 0.5f) {
          mask_x |= (1u << best_idx);
        } else {
          mask_y |= (1u << best_idx);
        }
        if (ln.cls == 2) net_hit = true;
      } else {
        // Mild penalty for unexplained painted lines or fences (prevents partial-subset false matches)
        if (obs.cls == 0) total_score -= 0.50f;
        else if (obs.cls == 1) total_score -= 0.65f;
      }
    }

    // 2. Score forward net-ray detections (net_lx along heading th0 + yaw_at_obs)
    for (int i = 0; i < n_net_rays; ++i) {
      const auto& nr = net_rays[i];
      const float th_r = wrap_angle(cand.th0 + nr.yaw_at_obs);
      const float c = -std::cos(th_r);
      if (c > 0.28f) {
        const float h = x / c;
        const float y_hit = y + nr.net_lx * std::sin(th_r);
        const float er = std::fabs(nr.net_lx - h);
        if (std::fabs(y_hit) <= 7.4f && er <= 0.80f) {
          const float s = 2.8f * std::exp(-0.5f * (er / 0.30f) * (er / 0.30f));
          total_score += s;
          err_sum += er;
          ++err_cnt;
          mask_x |= (1u << 10);
          net_hit = true;
        } else {
          total_score -= 0.8f;
        }
      } else {
        // Candidate says robot was facing AWAY from net when camera clearly saw net!
        total_score -= 2.2f;
      }
    }

    // 2b. Negative evidence: after a full 360-deg look-around, if the camera saw ZERO net,
    // the robot cannot be standing right in front of the net (breaks service-box vs baseline flip!)
    if (n_net_rays == 0 && x < 7.2f && std::fabs(y) < 6.8f) {
      total_score -= 2.6f;
    }

    auto popcnt = [](uint32_t m) {
      int c = 0;
      while (m) {
        c += (m & 1u);
        m >>= 1u;
      }
      return c;
    };

    cand.score = total_score;
    cand.mean_err = (err_cnt > 0) ? (err_sum / static_cast<float>(err_cnt)) : 9.9f;
    cand.distinct_x = popcnt(mask_x);
    cand.distinct_y = popcnt(mask_y);
    cand.distinct_total = cand.distinct_x + cand.distinct_y;
    cand.net_matched = net_hit;
    return cand;
  }

  /// Solves global start-of-spin court pose (out_x, out_y, out_th0).
  /// Returns true ONLY when multi-axis evidence is strong, accurate, and unambiguously unique.
  bool solve(const CourtEkf& ref_ekf, float& out_x, float& out_y, float& out_th0) const {
    if (n_line_obs + n_net_rays < 3) return false;

    // Step 1: Extract exact court orientation modulo 90 deg from observed line normals
    float sin4 = 0.0f, cos4 = 0.0f;
    float w_ang = 0.0f;
    for (int i = 0; i < n_line_obs; ++i) {
      const float w = (line_obs[i].cls == 0) ? 3.0f : 1.0f;
      sin4 += w * std::sin(4.0f * line_obs[i].alpha0);
      cos4 += w * std::cos(4.0f * line_obs[i].alpha0);
      w_ang += w;
    }

    float th_cands[16]{};
    int n_th = 0;
    if (w_ang >= 3.0f && std::hypot(sin4, cos4) > 0.25f * w_ang) {
      const float base = -0.25f * std::atan2(sin4, cos4);
      for (int k = 0; k < 4; ++k) {
        th_cands[n_th++] = wrap_angle(base + k * (0.5f * kPi));
      }
    } else {
      for (int k = 0; k < 16; ++k) {
        th_cands[n_th++] = wrap_angle(-kPi + k * (2.0f * kPi / 16.0f));
      }
    }

    // Step 2: Coarse 2D grid search over entire half-court, retaining top 8 distinct peaks
    const float max_x = std::max(14.5f, ref_ekf.fence_xmax - 0.35f);
    const float min_y = std::min(-6.5f, ref_ekf.fence_yright + 0.35f);
    const float max_y = std::max(6.5f, ref_ekf.fence_yleft - 0.35f);

    static constexpr int kTopK = 8;
    Candidate peaks[kTopK]{};
    int n_peaks = 0;

    for (int ti = 0; ti < n_th; ++ti) {
      const float th0 = th_cands[ti];
      for (float x = 0.6f; x <= max_x; x += 0.35f) {
        for (float y = min_y; y <= max_y; y += 0.35f) {
          const Candidate c = evaluate(ref_ekf, x, y, th0);
          if (c.score < 2.0f) continue;

          // Merge into existing nearby peak or insert into top-K list
          int near_idx = -1;
          for (int p = 0; p < n_peaks; ++p) {
            if (std::hypot(c.x - peaks[p].x, c.y - peaks[p].y) < 1.15f &&
                std::fabs(wrap_angle(c.th0 - peaks[p].th0)) < 0.45f) {
              near_idx = p;
              break;
            }
          }
          if (near_idx >= 0) {
            if (c.score > peaks[near_idx].score) peaks[near_idx] = c;
          } else if (n_peaks < kTopK) {
            peaks[n_peaks++] = c;
          } else {
            int worst = 0;
            for (int p = 1; p < kTopK; ++p) {
              if (peaks[p].score < peaks[worst].score) worst = p;
            }
            if (c.score > peaks[worst].score) peaks[worst] = c;
          }
        }
      }
    }

    if (n_peaks == 0) return false;

    // Step 3: Fine local refinement around every top coarse peak
    Candidate refined[kTopK]{};
    for (int p = 0; p < n_peaks; ++p) {
      Candidate best = peaks[p];
      for (int dti = -3; dti <= 3; ++dti) {
        const float th_try = wrap_angle(peaks[p].th0 + dti * (2.0f * kPi / 180.0f));
        for (float dx = -0.35f; dx <= 0.36f; dx += 0.10f) {
          const float x_try = std::max(0.30f, std::min(max_x, peaks[p].x + dx));
          for (float dy = -0.35f; dy <= 0.36f; dy += 0.10f) {
            const float y_try = std::max(min_y, std::min(max_y, peaks[p].y + dy));
            const Candidate c = evaluate(ref_ekf, x_try, y_try, th_try);
            if (c.score > best.score) best = c;
          }
        }
      }
      refined[p] = best;
    }

    // Pick best pose P1 and best DISTINCT runner-up P2 (>= 1.2 m or >= 25 deg apart)
    int best_i = 0;
    for (int p = 1; p < n_peaks; ++p) {
      if (refined[p].score > refined[best_i].score) best_i = p;
    }
    const Candidate& p1 = refined[best_i];

    float second_score = -1e9f;
    for (int p = 0; p < n_peaks; ++p) {
      if (p == best_i) continue;
      if (std::hypot(refined[p].x - p1.x, refined[p].y - p1.y) >= 1.20f ||
          std::fabs(wrap_angle(refined[p].th0 - p1.th0)) >= 0.45f) {
        if (refined[p].score > second_score) second_score = refined[p].score;
      }
    }

    // Also explicitly test the 180-deg court-flipped twin so we NEVER accept a 180-deg flip!
    const Candidate twin = evaluate(ref_ekf, 11.885f - p1.x, -p1.y, wrap_angle(p1.th0 + kPi));
    if (std::hypot(twin.x - p1.x, twin.y - p1.y) >= 1.0f ||
        std::fabs(wrap_angle(twin.th0 - p1.th0)) >= 0.45f) {
      if (twin.score > second_score) second_score = twin.score;
    }

    // Step 4: Strict Honest Acceptance Gate (never guess if ambiguous!)
    const bool axes_ok = (p1.distinct_x >= 1 && p1.distinct_y >= 1 && p1.distinct_total >= 3);
    const bool score_ok = (p1.score >= 5.2f);
    const bool margin_ok = (second_score < -1e8f) || ((p1.score - second_score) >= 1.25f);
    const bool err_ok = (p1.mean_err <= 0.32f);

    if (!axes_ok || !score_ok || !margin_ok || !err_ok) {
      return false;
    }

    out_x = p1.x;
    out_y = p1.y;
    out_th0 = p1.th0;
    return true;
  }
};

}  // namespace tb
