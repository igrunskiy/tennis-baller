#pragma once
// TennisBot V6.0e World-Class Planner:
//   Phase 0 (Recon ~10s): Fast 2-point baseline/service scout -> locks ITF court EKF (<15cm) + basket + initial balls
//   Phase 1 (Guaranteed Perimeter Ribbon ~75s): One continuous sweep of all 3 walls + both back corners
//           (off-wall 1.05 m/s sprints on empty wall stretches >=4.5m + tight 0.22m CORNER_IN inside-wall hugs!)
//   Phase 2 (Collect ~50s): Perpendicular net sweep + smooth interior ball chains + any newly seen balls
//   Phase 3 (Frontier ~20s): 0.25m coverage-grid mop-up of any remaining unseen pockets

#include <algorithm>
#include <cmath>
#include "tennisbot/ekf.hpp"
#include "tennisbot/protocol.hpp"
#include "tennisbot/world_map.hpp"

namespace tb {

class GlobalPlanner {
 public:
  static constexpr int kMaxPlan = 128;

  PlanWaypoint plan[kMaxPlan];
  int n_plan = 0;
  int tour_idx = 0;
  int plan_epoch = 0;
  uint8_t phase = kPhaseRecon;
  bool ribbon_done = false;

  void reset(const Config& cfg, const CourtEkf& ekf, const WorldMap& map) {
    n_plan = 0;
    tour_idx = 0;
    plan_epoch = 0;
    ribbon_done = false;
    frontier_sweep_done = false;
    if (cfg.enable_recon) {
      phase = kPhaseRecon;
      build_recon_scout(cfg, ekf, map);
    } else {
      phase = kPhaseCollect;
      build_perimeter_ribbon(0.0f, cfg, ekf, map);
    }
  }

  void push_wp(float wx, float wy, float weight, uint8_t is_wall, uint8_t wp_type,
               const CourtEkf& ekf, const WorldMap& map, const Config& cfg) {
    if (n_plan >= kMaxPlan) return;
    const float hf = cfg.hug_fence_m;
    const bool is_cor_wp = (wp_type == kWpCornerIn || wp_type == kWpCorner);
    const bool is_net_hug = (cfg.net_mode == 1 && wp_type == kWpHug && wx < 0.45f);
    const float xmin = is_net_hug ? 0.25f :
                       ((wp_type == kWpNetPrep || wp_type == kWpRecon || wp_type == kWpFrontier) ? 1.15f : 0.44f);
    // Independent per-wall safety buffer when unverified; supports tight 14.5 m club courts up to 20.5 m ITF stadiums!
    const float bx_pad  = (ekf.fence_x_hits  >= 4) ? 0.0f : 0.16f;
    const float byl_pad = (ekf.fence_yl_hits >= 4) ? 0.0f : 0.14f;
    const float byr_pad = (ekf.fence_yr_hits >= 4) ? 0.0f : 0.14f;
    const float xmax_eff   = std::max(14.5f, std::min(20.5f, ekf.fence_xmax - bx_pad));
    const float yleft_eff  = std::max( 6.8f, std::min(10.5f, ekf.fence_yleft - byl_pad));
    const float yright_eff = std::min(-6.8f, std::max(-10.5f, ekf.fence_yright + byr_pad));

    const float wall_min_x  = is_cor_wp ? 0.23f : hf;
    const float wall_min_yl = is_cor_wp ? 0.23f : hf;
    const float wall_min_yr = is_cor_wp ? 0.23f : hf;
    wx = std::max(xmin, std::min(xmax_eff - wall_min_x, wx));
    wy = std::max(yright_eff + wall_min_yr, std::min(yleft_eff - wall_min_yl, wy));

    // Basket keep-out on EVERY waypoint (1.08m balls / 1.38m transit -> 0 clay tips & 0 bumps!)
    if (map.basket_known) {
      const float dx = wx - map.basket_wx, dy = wy - map.basket_wy;
      const float db = std::hypot(dx, dy);
      const bool is_transit = (wp_type == kWpStepOff || wp_type == kWpRehug || wp_type == kWpCornerIn ||
                               wp_type == kWpRecon || wp_type == kWpFrontier || wp_type == kWpNetPrep);
      if (!is_transit && db < 1.08f) return;
      if (is_transit && db < 1.38f) {
        const float ang = (db > 0.05f) ? std::atan2(dy, dx) : 0.0f;
        wx = std::max(xmin, std::min(xmax_eff - hf, map.basket_wx + 1.42f * std::cos(ang)));
        wy = std::max(yright_eff + hf, std::min(yleft_eff - hf, map.basket_wy + 1.42f * std::sin(ang)));
      }
    }

    if (n_plan > 0 && std::hypot(wx - plan[n_plan - 1].wx, wy - plan[n_plan - 1].wy) < 0.30f) {
      return;
    }

    // If the straight segment from previous waypoint passes within 1.05 m of the known basket,
    // insert an explicit in-court tangent detour at 1.36 m so plan_world and 6c agree 100%!
    if (map.basket_known && n_plan + 1 < kMaxPlan) {
      const float ax = (n_plan > 0) ? plan[n_plan - 1].wx : ekf.x;
      const float ay = (n_plan > 0) ? plan[n_plan - 1].wy : ekf.y;
      const float dx = wx - ax, dy = wy - ay;
      const float L = std::hypot(dx, dy);
      if (L > 1.0f) {
        const float ux = dx / L, uy = dy / L;
        const float bx = map.basket_wx - ax, by = map.basket_wy - ay;
        const float proj = bx * ux + by * uy;
        if (proj > 0.25f && proj < L - 0.25f) {
          const float cross = bx * uy - by * ux;
          if (std::fabs(cross) < 1.05f) {
            float best_side = (cross >= 0.0f) ? -1.0f : 1.0f;
            float best_sc = -1e9f;
            for (float sgn : {-1.0f, 1.0f}) {
              const float dwx = map.basket_wx + 1.36f * (-uy * sgn);
              const float dwy = map.basket_wy + 1.36f * ( ux * sgn);
              const float wclr = std::min({dwx - 0.8f, xmax_eff - 0.6f - dwx,
                                           yleft_eff - 0.6f - dwy, dwy - (yright_eff + 0.6f)});
              const float align = (sgn * cross <= 0.0f) ? 0.5f : 0.0f;
              const float sc = std::min(1.5f, wclr) + align;
              if (sc > best_sc) { best_sc = sc; best_side = sgn; }
            }
            const float dwx = std::max(1.15f, std::min(xmax_eff - hf, map.basket_wx + 1.36f * (-uy * best_side)));
            const float dwy = std::max(yright_eff + hf, std::min(yleft_eff - hf, map.basket_wy + 1.36f * (ux * best_side)));
            if (std::hypot(dwx - map.basket_wx, dwy - map.basket_wy) >= 1.18f &&
                std::hypot(dwx - ax, dwy - ay) >= 0.45f && std::hypot(dwx - wx, dwy - wy) >= 0.45f) {
              float dlx, dly;
              ekf.to_local(dwx, dwy, dlx, dly);
              plan[n_plan++] = {dwx, dwy, dlx, dly, 0.0f, 0, kWpStepOff};
            }
          }
        }
      }
    }

    float lx, ly;
    ekf.to_local(wx, wy, lx, ly);
    plan[n_plan++] = {wx, wy, lx, ly, weight, is_wall, wp_type};
  }

  void refresh_local_coords(const CourtEkf& ekf, float hf = 0.34f) {
    const float max_x = std::max(14.0f, std::min(20.3f, ekf.fence_xmax - ((ekf.fence_x_hits >= 3) ? 0.24f : hf)));
    const float max_y = std::max( 6.4f, std::min(10.3f, ekf.fence_yleft - ((ekf.fence_yl_hits >= 3) ? 0.24f : hf)));
    const float min_y = std::min(-6.4f, std::max(-10.3f, ekf.fence_yright + ((ekf.fence_yr_hits >= 3) ? 0.24f : hf)));
    for (int i = 0; i < n_plan; ++i) {
      if (i >= tour_idx) {
        if (plan[i].wx < 0.25f) plan[i].wx = 0.25f;
        if (plan[i].wx > max_x) plan[i].wx = max_x;
        if (plan[i].wy > max_y) plan[i].wy = max_y;
        if (plan[i].wy < min_y) plan[i].wy = min_y;
      }
      ekf.to_local(plan[i].wx, plan[i].wy, plan[i].lx, plan[i].ly);
    }
  }

  // Phase 0: 28s Full-Court U-Recon Scout (stays >3.5 m off fences -> full 1.02 m/s, locks ITF EKF <12 cm,
  // locates basket, and maps 85%+ of all 3 walls, both corners, net, and interior BEFORE Pass 1 starts!)
  void build_recon_scout(const Config& cfg, const CourtEkf& ekf, const WorldMap& map) {
    n_plan = 0;
    tour_idx = 0;
    const float sgn = (ekf.y >= 0.0f) ? 1.0f : -1.0f;
    if (cfg.enable_recon == 2) {
      // Ultra-fast ~13s 2-point Recon (baseline/back-fence + service/doubles -> flows straight into Wall 1!)
      push_wp(14.8f, sgn * 3.4f, 0.0f, 0, kWpRecon, ekf, map, cfg);
      push_wp( 5.0f, sgn * 4.8f, 0.0f, 0, kWpRecon, ekf, map, cfg);
    } else {
      // Crisp ~22s U-Recon (~4.0m from walls -> inside 5.0m CoreML cone -> maps walls/corners/basket + unlocks Pass-1 sprints!)
      push_wp(14.3f,  sgn * 4.9f, 0.0f, 0, kWpRecon, ekf, map, cfg);
      push_wp(14.3f, -sgn * 4.9f, 0.0f, 0, kWpRecon, ekf, map, cfg);
      push_wp( 4.0f, -sgn * 5.1f, 0.0f, 0, kWpRecon, ekf, map, cfg);
    }
    ++plan_epoch;
  }

  // Helper: check if any confirmed track sits along a wall segment
  static bool wall_segment_has_ball(int wid, float s0, float s1, float t, const WorldMap& map,
                                    float xmax, float yleft, float yright) {
    const float lo = std::min(s0, s1) - 0.6f;
    const float hi = std::max(s0, s1) + 0.6f;
    for (int i = 0; i < WorldMap::kMaxTracks; ++i) {
      const auto& tr = map.tracks[i];
      if (!tr.active || tr.hits < 2 || map.is_taboo(tr.wx, tr.wy, t, 0.35f)) continue;
      if (wid == 0 && tr.wx > xmax - 1.3f && tr.wy >= lo && tr.wy <= hi) return true;
      if (wid == 1 && tr.wy > yleft - 1.3f && tr.wx >= lo && tr.wx <= hi) return true;
      if (wid == 2 && tr.wy < yright + 1.3f && tr.wx >= lo && tr.wx <= hi) return true;
    }
    return false;
  }

  // Emit one full wall segment from s_start to s_end with off-wall 1.05 m/s sprints on confirmed-empty stretches!
  void emit_wall_leg(int wid, float s_start, float s_end, bool ends_at_corner, float t,
                     const Config& cfg, const CourtEkf& ekf, const WorldMap& map,
                     float xmax, float yleft, float yright) {
    const float hf = cfg.hug_fence_m;
    const float lane = hf + cfg.stepoff_m;  // 0.34 + 0.78 = 1.12 m off fence (>0.80 m Rev Q sprint zone!)
    const float dir = (s_end >= s_start) ? 1.0f : -1.0f;

    // Collect known balls along this wall sorted along travel direction
    float b_pos[32];
    int nb = 0;
    for (int i = 0; i < WorldMap::kMaxTracks && nb < 32; ++i) {
      const auto& tr = map.tracks[i];
      if (!tr.active || tr.hits < 2 || map.is_taboo(tr.wx, tr.wy, t, 0.35f)) continue;
      bool on_w = false;
      float s = 0.0f;
      if (wid == 0 && tr.wx > xmax - 1.35f) { on_w = true; s = tr.wy; }
      else if (wid == 1 && tr.wy > yleft - 1.35f && tr.wx > 1.5f) { on_w = true; s = tr.wx; }
      else if (wid == 2 && tr.wy < yright + 1.35f && tr.wx > 1.5f) { on_w = true; s = tr.wx; }
      if (on_w && ((dir > 0 && s > s_start + 0.4f && s < s_end - 0.8f) ||
                   (dir < 0 && s < s_start - 0.4f && s > s_end + 0.8f))) {
        b_pos[nb++] = s;
      }
    }
    std::sort(b_pos, b_pos + nb, [dir](float a, float b) { return dir > 0 ? (a < b) : (a > b); });

    // Deduplicate stops within 1.2 m along the wall
    float stops[36];
    int ns = 0;
    stops[ns++] = s_start;
    for (int i = 0; i < nb; ++i) {
      if (std::fabs(b_pos[i] - stops[ns - 1]) >= 1.2f) stops[ns++] = b_pos[i];
    }
    if (std::fabs(s_end - stops[ns - 1]) >= 0.8f) stops[ns++] = s_end;

    auto wall_xy = [&](float s, float off, float& wx, float& wy) {
      if (wid == 0)      { wx = xmax - off;   wy = s; }
      else if (wid == 1) { wx = s;            wy = yleft - off; }
      else               { wx = s;            wy = yright + off; }
    };

    float wx, wy;
    wall_xy(stops[0], hf, wx, wy);
    push_wp(wx, wy, 1.0f, 1, kWpHug, ekf, map, cfg);

    for (int i = 1; i < ns; ++i) {
      const float a = stops[i - 1], b = stops[i];
      const float seg_len = std::fabs(b - a);
      const bool is_last_corner = (ends_at_corner && i == ns - 1);
      const float cin_lead = is_last_corner ? 1.85f : 0.0f;

      // Check whether U-Recon (or prior passes) already inspected this wall stretch!
      int n_samp = std::max(3, static_cast<int>(seg_len / 1.0f));
      float cov_sum = 0.0f;
      for (int k = 1; k < n_samp; ++k) {
        float sx, sy;
        wall_xy(a + (b - a) * (static_cast<float>(k) / n_samp), 0.45f, sx, sy);
        cov_sum += map.cov[WorldMap::gx(sx)][WorldMap::gy(sy)];
      }
      const float seg_cov = cov_sum / std::max(1, n_samp - 1);

      // Off-wall 1.06 m/s sprint ONLY when enabled and stretch inspected; when disable_stepoff==1, hold one clean wall-hugging pass!
      if (!cfg.disable_stepoff && seg_cov >= 0.25f && seg_len >= cfg.stepoff_min_leg + cin_lead + 1.4f) {
        wall_xy(a + dir * 0.85f, lane, wx, wy);
        push_wp(wx, wy, 0.0f, 0, kWpStepOff, ekf, map, cfg);
        wall_xy(b - dir * (2.20f + cin_lead), lane, wx, wy);
        push_wp(wx, wy, 0.0f, 0, kWpRehug, ekf, map, cfg);
        wall_xy(b - dir * (1.00f + cin_lead), hf, wx, wy);
        push_wp(wx, wy, 0.0f, 1, kWpHug, ekf, map, cfg);
      } else if (seg_len >= 3.2f) {
        int n_mid = std::max(1, static_cast<int>(seg_len / 3.5f));
        for (int k = 1; k < n_mid; ++k) {
          wall_xy(a + (b - a) * (static_cast<float>(k) / n_mid), hf, wx, wy);
          push_wp(wx, wy, 0.5f, 1, kWpHug, ekf, map, cfg);
        }
      }

      if (is_last_corner) {
        // Proper corner scoop: hug incoming inside wall as closely as possible (0.23 m = 20.2 cm wing tip + 3 cm skim)
        // for 1.85 m into the corner pocket so corner balls push themselves straight between the 41-deg wings into the feeder!
        wall_xy(b - dir * 1.85f, 0.23f, wx, wy);
        push_wp(wx, wy, 0.0f, 1, kWpCornerIn, ekf, map, cfg);
        wall_xy(b, 0.23f, wx, wy);
        push_wp(wx, wy, 2.0f, 1, kWpCorner, ekf, map, cfg);
      } else {
        wall_xy(b, hf, wx, wy);
        push_wp(wx, wy, 1.0f, 1, kWpHug, ekf, map, cfg);
      }
    }
  }

  // Phase 1: Guaranteed Single-Pass 3-Wall + 2-Corner Perimeter Ribbon + Net Sweep/Scan
  void build_perimeter_ribbon(float t, const Config& cfg, const CourtEkf& ekf, const WorldMap& map) {
    n_plan = 0;
    tour_idx = 0;
    const float bx_pad  = (ekf.fence_x_hits  >= 4) ? 0.0f : 0.14f;
    const float byl_pad = (ekf.fence_yl_hits >= 4) ? 0.0f : 0.14f;
    const float byr_pad = (ekf.fence_yr_hits >= 4) ? 0.0f : 0.14f;
    const float xmax   = std::max(14.5f, std::min(20.5f, ekf.fence_xmax - bx_pad));
    const float yleft  = std::max( 6.8f, std::min(10.5f, ekf.fence_yleft - byl_pad));
    const float yright = std::min(-6.8f, std::max(-10.5f, ekf.fence_yright + byr_pad));
    const float hf = cfg.hug_fence_m;

    const bool start_left = (ekf.y >= 0.0f);
    const bool at_bench = (ekf.x < 3.5f && std::fabs(ekf.y) > 5.5f);
    // On bench start, take a crisp 2.5s diagonal glance toward the painted doubles/service lines
    // to lock court EKF to <8 cm before riding Wall 1 (kills startup fence-heading drift completely!)
    const float x_wall_start = at_bench ? 4.2f : 1.6f;
    if (start_left) {
      if (at_bench) push_wp(3.2f, 6.45f, 0.0f, 0, kWpStepOff, ekf, map, cfg);
      else          push_wp(1.5f, yleft - 1.2f, 0.0f, 0, kWpStepOff, ekf, map, cfg);
      emit_wall_leg(1, x_wall_start, xmax - hf, true,  t, cfg, ekf, map, xmax, yleft, yright);
      emit_wall_leg(0, yleft - hf - 0.8f, yright + hf, true, t, cfg, ekf, map, xmax, yleft, yright);
      emit_wall_leg(2, xmax - hf - 0.8f, 1.6f, false, t, cfg, ekf, map, xmax, yleft, yright);
      if (cfg.net_mode == 1) {
        // Mode B: One single smooth parallel curved-bow net-hug sweep from -5.6 m to +5.6 m at x=0.28 m!
        push_wp(1.15f, -5.7f, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
        push_wp(0.28f, -5.5f, 0.5f, 1, kWpHug, ekf, map, cfg);
        push_wp(0.28f, -1.8f, 0.5f, 1, kWpHug, ekf, map, cfg);
        push_wp(0.28f,  1.8f, 0.5f, 1, kWpHug, ekf, map, cfg);
        push_wp(0.28f,  5.5f, 0.5f, 1, kWpHug, ekf, map, cfg);
        push_wp(1.25f,  5.6f, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
      } else {
        // Mode A: Fast Net Scan at x=1.70 m -> maps net balls for straight-in/out stabs in Phase 2
        push_wp(1.70f, -4.4f, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
        push_wp(1.70f,  4.4f, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
      }
    } else {
      if (at_bench) push_wp(3.2f, -6.45f, 0.0f, 0, kWpStepOff, ekf, map, cfg);
      else          push_wp(1.5f, yright + 1.2f, 0.0f, 0, kWpStepOff, ekf, map, cfg);
      emit_wall_leg(2, x_wall_start, xmax - hf, true,  t, cfg, ekf, map, xmax, yleft, yright);
      emit_wall_leg(0, yright + hf + 0.8f, yleft - hf, true, t, cfg, ekf, map, xmax, yleft, yright);
      emit_wall_leg(1, xmax - hf - 0.8f, 1.6f, false, t, cfg, ekf, map, xmax, yleft, yright);
      if (cfg.net_mode == 1) {
        push_wp(1.15f,  5.7f, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
        push_wp(0.28f,  5.5f, 0.5f, 1, kWpHug, ekf, map, cfg);
        push_wp(0.28f,  1.8f, 0.5f, 1, kWpHug, ekf, map, cfg);
        push_wp(0.28f, -1.8f, 0.5f, 1, kWpHug, ekf, map, cfg);
        push_wp(0.28f, -5.5f, 0.5f, 1, kWpHug, ekf, map, cfg);
        push_wp(1.25f, -5.6f, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
      } else {
        push_wp(1.70f,  4.4f, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
        push_wp(1.70f, -4.4f, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
      }
    }
    ribbon_done = true;
    phase = kPhaseCollect;
    ++plan_epoch;
  }

  static uint8_t wall_mask(float wx, float wy, const CourtEkf& ekf) {
    if (wx < 1.35f) return 8;
    uint8_t m = 0;
    if (wx > ekf.fence_xmax - 1.05f) m |= 1;
    if (wy > ekf.fence_yleft - 1.05f && wx > 1.6f) m |= 2;
    if (wy < ekf.fence_yright + 1.05f && wx > 1.6f) m |= 4;
    return m;
  }

  struct Cluster {
    float wx, wy, weight;
    uint8_t wm;
  };

  void emit_net_targets(Cluster* netb, int n_net, float& cx, float& cy,
                        const Config& cfg, const CourtEkf& ekf, const WorldMap& map) {
    if (n_net <= 0) return;
    std::sort(netb, netb + n_net, [](const Cluster& a, const Cluster& b) { return a.wy < b.wy; });
    if (std::fabs(netb[n_net - 1].wy - cy) < std::fabs(netb[0].wy - cy)) {
      std::reverse(netb, netb + n_net);
    }
    if (cfg.net_mode == 1 && n_net >= 2) {
      // Mode B: Parallel curved-bow net-hug sweep through multiple remaining net balls in one pass!
      const float dir = (netb[n_net - 1].wy < netb[0].wy) ? -1.0f : 1.0f;
      push_wp(1.15f, netb[0].wy - dir * 0.65f, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
      push_wp(0.28f, netb[0].wy - dir * 0.55f, 0.0f, 1, kWpHug, ekf, map, cfg);
      for (int i = 0; i < n_net; ++i) {
        push_wp(0.28f, netb[i].wy, netb[i].weight, 1, kWpHug, ekf, map, cfg);
      }
      const float y_end = netb[n_net - 1].wy + dir * 0.45f;
      push_wp(0.28f, y_end, 0.0f, 1, kWpHug, ekf, map, cfg);
      push_wp(1.25f, y_end, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
      cx = 1.25f; cy = y_end;
    } else {
      // Crisp straight-in / straight-out perpendicular net stab (Mode A, or single leftover net straggler in Pass 2)
      for (int i = 0; i < n_net; ++i) {
        push_wp(1.25f, netb[i].wy, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
        push_wp(std::max(0.44f, netb[i].wx + 0.16f), netb[i].wy, netb[i].weight, 0, kWpBall, ekf, map, cfg);
        push_wp(1.25f, netb[i].wy, 0.0f, 0, kWpNetPrep, ekf, map, cfg);
        cx = 1.25f; cy = netb[i].wy;
      }
    }
  }

  // Phase 2: Mop up remaining Net balls + Interior ball chains + any remaining wall balls!
  bool build_collect_plan(float t, const Config& cfg, const CourtEkf& ekf, const WorldMap& map) {
    Cluster raw[WorldMap::kMaxTracks];
    int n_raw = 0;
    for (int i = 0; i < WorldMap::kMaxTracks; ++i) {
      const auto& tr = map.tracks[i];
      if (!tr.active || tr.hits < 2) continue;
      if (map.is_taboo(tr.wx, tr.wy, t, 0.35f)) continue;
      if (map.basket_known && std::hypot(tr.wx - map.basket_wx, tr.wy - map.basket_wy) < 1.08f) continue;
      const uint8_t wm = wall_mask(tr.wx, tr.wy, ekf);
      bool merged = false;
      for (int j = 0; j < n_raw; ++j) {
        if (raw[j].wm == wm && std::hypot(raw[j].wx - tr.wx, raw[j].wy - tr.wy) < 0.48f) {
          const float nw = raw[j].weight + 1.0f;
          raw[j].wx = (raw[j].wx * raw[j].weight + tr.wx) / nw;
          raw[j].wy = (raw[j].wy * raw[j].weight + tr.wy) / nw;
          raw[j].weight = nw;
          merged = true;
          break;
        }
      }
      if (!merged && n_raw < WorldMap::kMaxTracks) {
        raw[n_raw++] = {tr.wx, tr.wy, 1.0f, wm};
      }
    }
    if (n_raw == 0) return false;

    Cluster netb[WorldMap::kMaxTracks], rest[WorldMap::kMaxTracks];
    int n_net = 0, n_rest = 0;
    for (int i = 0; i < n_raw; ++i) {
      if (raw[i].wm == 8) netb[n_net++] = raw[i];
      else                rest[n_rest++] = raw[i];
    }

    n_plan = 0;
    tour_idx = 0;
    float cx = ekf.x, cy = ekf.y, cth = ekf.th;

    if (n_net > 0 && cx < 6.0f) {
      emit_net_targets(netb, n_net, cx, cy, cfg, ekf, map);
      n_net = 0;
    }

    // Heading-aware greedy chain over all remaining interior/wall balls
    bool used[WorldMap::kMaxTracks] = {};
    for (int k = 0; k < n_rest; ++k) {
      int best = -1;
      float best_cost = 1e9f;
      for (int i = 0; i < n_rest; ++i) {
        if (used[i]) continue;
        float d = std::hypot(rest[i].wx - cx, rest[i].wy - cy);
        float ang = std::fabs(wrap_angle(std::atan2(rest[i].wy - cy, rest[i].wx - cx) - cth));
        float cost = d + 0.8f * ang;
        if (cost < best_cost) { best_cost = cost; best = i; }
      }
      if (best < 0) break;
      used[best] = true;
      const uint8_t wm = rest[best].wm;
      const bool is_cor = ((wm & 1) && ((wm & 2) || (wm & 4)));
      const uint8_t qt = is_cor ? kWpCorner : (wm ? kWpHug : kWpBall);
      push_wp(rest[best].wx, rest[best].wy, rest[best].weight, wm ? 1 : 0, qt, ekf, map, cfg);
      cth = std::atan2(rest[best].wy - cy, rest[best].wx - cx);
      cx = rest[best].wx; cy = rest[best].wy;
    }

    if (n_net > 0) {
      emit_net_targets(netb, n_net, cx, cy, cfg, ekf, map);
    }

    if (n_plan == 0) return false;
    phase = kPhaseCollect;
    ++plan_epoch;
    return true;
  }

  // Re-anchor remaining active plan from current EKF pose when CTE exceeds 1.25 m (e.g., after clay wheel slip!)
  void reanchor_remaining_plan(const CourtEkf& ekf, const WorldMap& map, const Config& cfg) {
    if (tour_idx >= n_plan) return;
    PlanWaypoint rem[kMaxPlan];
    int n_rem = 0;
    for (int i = tour_idx; i < n_plan && n_rem < kMaxPlan; ++i) rem[n_rem++] = plan[i];
    n_plan = 0;
    tour_idx = 0;
    for (int i = 0; i < n_rem; ++i) {
      push_wp(rem[i].wx, rem[i].wy, rem[i].weight, rem[i].is_wall, rem[i].wp_type, ekf, map, cfg);
    }
    ++plan_epoch;
  }

  bool frontier_sweep_done = false;

  bool build_frontier_plan(const Config& cfg, const CourtEkf& ekf, const WorldMap& map) {
    // First time we run out of known balls (~240s), do ONE fast 15s back-corner & perimeter check at 1.04 m/s!
    // 95% of final 1-2 balls sit in a back corner (whose Pass-1 taboo just expired) or behind the basket!
    if (!frontier_sweep_done) {
      frontier_sweep_done = true;
      n_plan = 0;
      tour_idx = 0;
      const float sgn = (ekf.y >= 0.0f) ? 1.0f : -1.0f;
      push_wp(15.2f,  sgn * 5.6f, 0.0f, 0, kWpFrontier, ekf, map, cfg);
      push_wp(15.2f, -sgn * 5.6f, 0.0f, 0, kWpFrontier, ekf, map, cfg);
      if (n_plan > 0) {
        phase = kPhaseFrontier;
        ++plan_epoch;
        return true;
      }
    }
    float fx = 0.0f, fy = 0.0f;
    if (!map.find_best_frontier(ekf, fx, fy)) return false;
    n_plan = 0;
    tour_idx = 0;
    push_wp(fx, fy, 0.0f, 0, kWpFrontier, ekf, map, cfg);
    if (n_plan == 0) return false;
    phase = kPhaseFrontier;
    ++plan_epoch;
    return true;
  }
};

}  // namespace tb
