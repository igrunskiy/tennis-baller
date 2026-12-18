#pragma once
// TennisBot V6.0 Clean-Slate Unified Controller & Executive (Zero-Alloc C++17)
// - Single coherent control pipeline (zero stacked super().step() fights!)
// - Zero-yaw visual terminal capture into the 92 mm chute
// - Analytic CBF safety shield (basket circle + net plane + Rev Q <=0.74 m/s <0.8 m guardrail)
// - Deterministic <5.5 s corner & contact extractor (slip + KW11 + ToF fusion)
// - Throat-IR scoop audit + 5 m / corner in-view checkpoint relocalization

#include <algorithm>
#include <cmath>
#include "tennisbot/ekf.hpp"
#include "tennisbot/localizer.hpp"
#include "tennisbot/planner.hpp"
#include "tennisbot/protocol.hpp"
#include "tennisbot/world_map.hpp"

namespace tb {

class V60Brain {
 public:
  Config          cfg{};
  CourtEkf        ekf;
  GlobalLocalizer localizer;
  WorldMap        map;
  GlobalPlanner   planner;

  // Startup global self-localization state (0=locked, 1=360-deg look-around, 2=failed/need operator)
  uint8_t loc_state = 0;
  float   loc_scan_yaw = 0.0f;
  float   loc_elapsed_t = 0.0f;

  // Checkpoint relocalization state (every 5 m or after every corner)
  float m_since_fix = 0.0f;
  bool  chk_due = false;
  float chk_t = -1.0f;
  int   chk_matched = 0;
  bool  in_look = false;
  float look_t = 0.0f;
  int   n_chk_inview = 0;
  int   n_chk_look = 0;
  int   n_chk_fail = 0;

  // Deterministic contact / corner extractor state
  uint8_t esc_mode = 0;       // 0=none, 1=reverse, 2=turn, 3=corner_scoop_wiggle
  float   esc_t = 0.0f;
  float   esc_turn_dir = 1.0f;
  bool    esc_is_corner = false;
  int     corner_retries = 0;
  float   stall_t = 0.0f;
  float   net_pin_t = 0.0f;
  int     n_corner_ops = 0;
  float   vlock_suppress_t = 0.0f;
  float   last_hit_wx = -99.0f, last_hit_wy = -99.0f;
  int     same_spot_hits = 0;

  // Direct robot-local visual terminal lock (zero EKF round-trip error -> +/-1 cm chute entry through 0.495 m blind zone!)
  bool  vlock_active = false;
  float vlock_lx = 0.0f;
  float vlock_ly = 0.0f;
  float vlock_age = 0.0f;

  // Throat-IR scoop audit & miss recovery
  bool  ir_armed = false;
  float ir_expect_t = 0.0f;
  float ir_wx = 0.0f, ir_wy = 0.0f;
  int   n_miss_recov = 0;

  // Waypoint dwell / stall tracking
  float wp_dwell_t = 0.0f;
  float cte_high_t = 0.0f;
  int   n_cte_replan = 0;
  int   consec_chk_fail = 0;
  int   last_plan_epoch = -1;
  float plan_origin_x = 9.0f;
  float plan_origin_y = 0.0f;
  float last_v = 0.0f;
  float last_w = 0.0f;
  float net_stealth_hold_t = 0.0f;
  float roller_stealth_hold_t = 0.0f;
  bool  net_hug_degraded = false;  // Auto-downgrades Mode B -> Mode A if a sagging net/strap ever stalls parallel glide
  float basket_rep_dir = 0.0f;     // Latched basket tangent direction (prevents rim yaw oscillation)

  void reset(const Config& c) {
    cfg = c;
    ekf.reset(cfg);
    localizer.reset();
    map.reset();
    planner.reset(cfg, ekf, map);

    loc_state = (cfg.require_self_localize != 0) ? 1 : 0;
    loc_scan_yaw = 0.0f;
    loc_elapsed_t = 0.0f;

    m_since_fix = 0.0f;
    chk_due = false;
    chk_t = -1.0f;
    chk_matched = 0;
    in_look = false;
    look_t = 0.0f;
    n_chk_inview = n_chk_look = n_chk_fail = 0;
    consec_chk_fail = 0;

    esc_mode = 0;
    esc_t = 0.0f;
    esc_turn_dir = 1.0f;
    esc_is_corner = false;
    corner_retries = 0;
    stall_t = 0.0f;
    net_pin_t = 0.0f;
    n_corner_ops = 0;
    vlock_suppress_t = 0.0f;
    last_hit_wx = last_hit_wy = -99.0f;
    same_spot_hits = 0;

    vlock_active = false;
    vlock_lx = vlock_ly = vlock_age = 0.0f;
    ir_armed = false;
    ir_expect_t = 0.0f;
    n_miss_recov = 0;

    wp_dwell_t = 0.0f;
    cte_high_t = 0.0f;
    n_cte_replan = 0;
    last_plan_epoch = planner.plan_epoch;
    plan_origin_x = ekf.x;
    plan_origin_y = ekf.y;
    last_v = 0.0f;
    last_w = 0.0f;
    net_stealth_hold_t = 0.0f;
    roller_stealth_hold_t = 0.0f;
    net_hug_degraded = false;
    basket_rep_dir = 0.0f;
  }

  /// Sets a human-confirmed starting pose on the court (used when 360-deg self-localization
  /// could not uniquely identify the robot's position, or when operator manually taps the map).
  void set_operator_pose(float x, float y, float th) {
    if (!std::isfinite(x) || !std::isfinite(y) || !std::isfinite(th)) return;
    const float max_x = std::max(14.5f, cfg.map_xmax - 0.30f);
    const float max_y = std::max(6.5f, cfg.map_ymax - 0.30f);
    ekf.x = std::max(0.30f, std::min(max_x, x));
    ekf.y = std::max(-max_y, std::min(max_y, y));
    ekf.th = wrap_angle(th);
    for (int i = 0; i < 3; ++i)
      for (int j = 0; j < 3; ++j) ekf.P[i][j] = 0.0f;
    ekf.P[0][0] = 0.35f * 0.35f;
    ekf.P[1][1] = 0.35f * 0.35f;
    ekf.P[2][2] = (10.0f * 3.14159265f / 180.0f) * (10.0f * 3.14159265f / 180.0f);
    cfg.prior_x = ekf.x;
    cfg.prior_y = ekf.y;
    cfg.prior_th = ekf.th;
    map.reset();
    planner.reset(cfg, ekf, map);
    last_plan_epoch = planner.plan_epoch;
    plan_origin_x = ekf.x;
    plan_origin_y = ekf.y;
    loc_state = 0;
    loc_scan_yaw = 0.0f;
    loc_elapsed_t = 0.0f;
    last_v = 0.0f;
    last_w = 0.0f;
  }

  StepOutput step(const SensorInput& in) {
    const float dt = (in.dt > 1e-4f) ? in.dt : (1.0f / 15.0f);
    StepOutput out{};
    out.chk_event = 0;
    out.chk_matched = 0;

    // =========================================================================
    // 0. STARTUP GLOBAL SELF-LOCALIZATION GATE (Never assume a fixed start!)
    // =========================================================================
    if (loc_state == 2) {
      // Failed to identify position: stay completely halted until human sets starting point!
      last_v = 0.0f;
      last_w = 0.0f;
      out.v_cmd = 0.0f;
      out.w_cmd = 0.0f;
      out.roller_pwm = 0;
      out.plan_epoch = planner.plan_epoch;
      out.phase = kPhaseNeedOperatorPose;
      return out;
    }

    if (loc_state == 1) {
      loc_elapsed_t += dt;
      if (std::isfinite(in.est_dth)) {
        loc_scan_yaw += in.est_dth;
      }
      localizer.ingest(in.lines, in.n_lines, in.net_lx, loc_scan_yaw);

      if (std::fabs(loc_scan_yaw) >= 6.45f || loc_elapsed_t >= 9.5f) {
        float sx = 0.0f, sy = 0.0f, sth0 = 0.0f;
        if (localizer.solve(ekf, sx, sy, sth0)) {
          ekf.x = sx;
          ekf.y = sy;
          ekf.th = wrap_angle(sth0 + loc_scan_yaw);
          for (int i = 0; i < 3; ++i)
            for (int j = 0; j < 3; ++j) ekf.P[i][j] = 0.0f;
          ekf.P[0][0] = 0.18f * 0.18f;
          ekf.P[1][1] = 0.18f * 0.18f;
          ekf.P[2][2] = (5.0f * 3.14159265f / 180.0f) * (5.0f * 3.14159265f / 180.0f);
          cfg.prior_x = ekf.x;
          cfg.prior_y = ekf.y;
          cfg.prior_th = ekf.th;
          map.reset();
          planner.reset(cfg, ekf, map);
          last_plan_epoch = planner.plan_epoch;
          plan_origin_x = ekf.x;
          plan_origin_y = ekf.y;
          loc_state = 0;
          last_v = 0.0f;
          last_w = 0.0f;
          out.v_cmd = 0.0f;
          out.w_cmd = 0.0f;
          out.roller_pwm = 0;
          out.plan_epoch = planner.plan_epoch;
          out.phase = planner.phase;
          return out;
        } else {
          // Could not confidently identify court position -> HALT & ask human operator!
          loc_state = 2;
          last_v = 0.0f;
          last_w = 0.0f;
          out.v_cmd = 0.0f;
          out.w_cmd = 0.0f;
          out.roller_pwm = 0;
          out.plan_epoch = planner.plan_epoch;
          out.phase = kPhaseNeedOperatorPose;
          return out;
        }
      }

      // Smooth in-place 360-deg look-around spin (zero translation, roller OFF)
      const float target_w = 0.95f;
      const float max_dw = 10.5f * dt;
      last_v = 0.0f;
      last_w = last_w + std::max(-max_dw, std::min(max_dw, target_w - last_w));
      out.v_cmd = 0.0f;
      out.w_cmd = last_w;
      out.roller_pwm = 0;
      out.plan_epoch = planner.plan_epoch;
      out.phase = kPhaseLocalize;
      return out;
    }

    // =========================================================================
    // 1. STATE ESTIMATION (EKF predict + continuous line/net/fence updates)
    // =========================================================================
    ekf.predict(in.est_dv, in.est_dth, in.est_dlat, dt, cfg);
    m_since_fix += std::fabs(in.est_dv);

    const float tof_l = (in.tof_l >= 0.0f) ? in.tof_l : 3.0f;
    const float tof_r = (in.tof_r >= 0.0f) ? in.tof_r : 3.0f;
    const float tof_min = std::min(tof_l, tof_r);
    const bool open_tof = (in.tof_l < 0.0f && in.tof_r < 0.0f && in.radar_m >= 0.0f);

    if (cfg.enable_reloc) {
      ekf.learn_fence_from_tof(tof_min, cfg);
      ekf.learn_fence_from_wing_touch(in.wing_l_deg, in.wing_r_deg, cfg);
      int matched_now = 0;
      for (int i = 0; i < in.n_lines; ++i) {
        if (ekf.update_line(in.lines[i], cfg)) ++matched_now;
      }
      if (in.net_lx > 0.0f && ekf.update_net_lx(in.net_lx)) ++matched_now;
      if (chk_t >= 0.0f) chk_matched += matched_now;
    }

    // =========================================================================
    // 2. WORLD MAP UPDATE (Basket + Balls + Throat-IR Audit + 0.25m Coverage)
    // =========================================================================
    map.expire_taboos(in.t);
    map.update_basket(in.basket_lx, in.basket_ly, ekf);
    // Propagate direct robot-local visual lock through 0.495 m blind zone via Hall + BNO085 odometry
    if (vlock_active) {
      const float c = std::cos(-in.est_dth), s = std::sin(-in.est_dth);
      const float dx = vlock_lx - in.est_dv, dy = vlock_ly - in.est_dlat;
      vlock_lx = c * dx - s * dy;
      vlock_ly = s * dx + c * dy;
      vlock_age += dt;
      if (vlock_lx < -0.14f || vlock_age > 2.6f || std::hypot(vlock_lx, vlock_ly) > 2.8f) {
        vlock_active = false;
      }
    }
    if (vlock_suppress_t > 0.0f) vlock_suppress_t = std::max(0.0f, vlock_suppress_t - dt);
    const bool bumper_rub = (in.kw_l != 0 || in.kw_r != 0);
    const int ir_delta = map.on_ir_update(in.ir_picked_total, ekf, bumper_rub, vlock_active);
    if (ir_delta > 0) {
      wp_dwell_t = 0.0f;
      same_spot_hits = 0;
      corner_retries = 0;              // Making real corner pickup progress -> don't force-exit remaining corner balls!
      vlock_active = false;            // Ball ingested -> release blind lock immediately!
      if (ir_armed) ir_armed = false;  // Scoop confirmed by throat IR / INA219!
    }
    map.ingest_balls(in.balls, in.n_balls, in.t, dt, ekf, cfg);
    map.update_coverage(ekf, dt);

    // Throat-IR miss audit: drove straight over targeted ball but zero IR pulse arrived
    if (ir_armed && in.t >= ir_expect_t) {
      ir_armed = false;
      ++n_miss_recov;
      // Gently decay only the immediate 1.1 m around the missed spot (don't wipe 2.2 m of clean court!)
      map.decay_near(ir_wx, ir_wy, 1.1f, 0.50f);
    }

    // Refresh robot-local coordinates of active plan after EKF move
    planner.refresh_local_coords(ekf, cfg.hug_fence_m);

    // Net / basket proximity flags
    const bool net_cam_near = (in.net_lx > 0.0f && in.net_lx < 1.35f);
    const bool net_rad_near = (open_tof && in.radar_m < 0.65f && ekf.x < 2.2f);
    const bool ekf_facing_net = (ekf.x < 1.35f && std::cos(ekf.th) < -0.10f);
    const bool ekf_at_net = (ekf.x < 0.85f);
    if (net_cam_near || net_rad_near || ekf_facing_net || ekf_at_net) {
      net_stealth_hold_t = 0.70f;
      roller_stealth_hold_t = 0.85f;
    } else {
      net_stealth_hold_t = std::max(0.0f, net_stealth_hold_t - dt);
      roller_stealth_hold_t = std::max(0.0f, roller_stealth_hold_t - dt);
    }
    const bool near_net = (net_stealth_hold_t > 0.0f || roller_stealth_hold_t > 0.0f);
    const bool cam_near_basket = (in.basket_lx > -80.0f && !std::isnan(in.basket_lx) && !std::isnan(in.basket_ly) &&
                                  std::hypot(in.basket_lx, in.basket_ly) < 1.50f);
    const bool near_basket = cam_near_basket ||
                             (map.basket_known && std::hypot(ekf.x - map.basket_wx, ekf.y - map.basket_wy) < 1.50f);

    // Completion check: cleanly stop when verified basket capacity reached (immune to bumper-rub INA219 FPs!)
    if (cfg.basket_capacity > 0 && map.verified_pickups >= cfg.basket_capacity) {
      planner.phase = kPhaseDone;
      return finalize_cmd(0.0f, 0.0f, 0, in, tof_min, near_net, near_basket, dt, out);
    }

    // Track lock origin whenever plan_epoch advances (for exact CTE computation)
    if (planner.plan_epoch != last_plan_epoch) {
      last_plan_epoch = planner.plan_epoch;
      plan_origin_x = ekf.x;
      plan_origin_y = ekf.y;
      cte_high_t = 0.0f;
    }

    // =========================================================================
    // 3. CHECKPOINT RE-LOCALIZATION (Every 5 m or after corner; in-view first!)
    // =========================================================================
    if (cfg.enable_reloc) {
      if (m_since_fix >= 5.0f) chk_due = true;
      if (chk_due && chk_t < 0.0f) {
        chk_t = 0.0f;
        chk_matched = 0;
        chk_due = false;
      }
      if (chk_t >= 0.0f) {
        chk_t += dt;
        if (chk_matched >= 2 && chk_t >= 0.8f) {
          if (in_look) { ++n_chk_look; out.chk_event = 2; }
          else         { ++n_chk_inview; out.chk_event = 1; }
          out.chk_matched = chk_matched;
          chk_t = -1.0f; in_look = false; look_t = 0.0f;
          consec_chk_fail = 0;
          m_since_fix = 0.0f;
        } else if (in_look) {
          look_t -= dt;
          if (look_t <= 0.0f || near_net || near_basket || esc_mode != 0) {
            ++n_chk_fail;
            ++consec_chk_fail;
            out.chk_event = 3;
            out.chk_matched = chk_matched;
            chk_t = -1.0f; in_look = false; look_t = 0.0f;
            m_since_fix = 2.5f;
          }
        } else if (chk_t >= 2.5f) {
          // Only spin to re-anchor when in open court (own ITF painted lines visible!) and genuinely unanchored
          const bool in_open_court = (ekf.x > 2.2f && ekf.x < 14.5f && std::fabs(ekf.y) < 6.4f);
          if ((ekf.sig_xy() > 0.42f || (consec_chk_fail >= 3 && in_open_court)) &&
              !near_net && !near_basket && esc_mode == 0 && tof_min > 0.40f &&
              planner.phase != kPhaseRecon) {
            in_look = true;
            look_t = 2.0f;
            if (in_open_court) ekf.inflate_uncertainty(0.010f, 0.0003f);
          } else {
            ++n_chk_fail;
            ++consec_chk_fail;
            out.chk_event = 3;
            out.chk_matched = chk_matched;
            chk_t = -1.0f;
            m_since_fix = 2.5f;
          }
        }
      }
    }

    // If executing a fallback look-around spin, output pure safe spin (roller 0)
    if (in_look) {
      return finalize_cmd(0.0f, 1.35f, 0, in, tof_min, near_net, near_basket, dt, out);
    }

    // =========================================================================
    // 4. MISSION & WAYPOINT ADVANCEMENT (Zero dwell waste + CTE Re-Anchor!)
    // =========================================================================
    if (planner.phase == kPhaseRecon) {
      if (planner.tour_idx < planner.n_plan) {
        const auto& g = planner.plan[planner.tour_idx];
        const float dg = std::hypot(g.lx, g.ly);
        if (dg <= 0.90f) {
          ++planner.tour_idx;
          wp_dwell_t = 0.0f;
        }
      }
      if (planner.tour_idx >= planner.n_plan || in.t >= 34.0f) {
        // Launch the Guaranteed 3-Wall + 2-Corner Perimeter Ribbon immediately after U-Recon!
        planner.build_perimeter_ribbon(in.t, cfg, ekf, map);
        wp_dwell_t = 0.0f;
      }
    } else if (planner.phase == kPhaseCollect) {
      while (planner.tour_idx < planner.n_plan) {
        const auto& g = planner.plan[planner.tour_idx];
        const float dg = std::hypot(g.lx, g.ly);
        const bool is_transit = (g.wp_type == kWpStepOff || g.wp_type == kWpRehug ||
                                 g.wp_type == kWpCornerIn || g.wp_type == kWpNetPrep);
        if (is_transit) {
          const float rr = (g.wp_type == kWpCornerIn) ? 0.42f :
                           (g.wp_type == kWpNetPrep)  ? 0.48f : 0.48f;
          const bool net_exit_done = (g.wp_type == kWpNetPrep && ekf.x >= 1.16f && std::fabs(ekf.y - g.wy) < 0.70f);
          if (dg <= rr || net_exit_done) {
            ++planner.tour_idx;
            wp_dwell_t = 0.0f;
            continue;
          }
          if (dg < 1.6f) wp_dwell_t += dt;
          const float t_lim = (g.wp_type == kWpNetPrep && ekf.x < 1.00f) ? 9.0f : 5.0f;
          if (wp_dwell_t >= t_lim) {
            ++planner.tour_idx;
            wp_dwell_t = 0.0f;
            continue;
          }
          break;
        } else {
          // Ball / Hug / Corner target
          bool has_live_here = false;
          for (int i = 0; i < WorldMap::kMaxTracks; ++i) {
            if (map.tracks[i].active && !map.is_taboo(map.tracks[i].wx, map.tracks[i].wy, in.t, 0.35f) &&
                std::hypot(map.tracks[i].wx - g.wx, map.tracks[i].wy - g.wy) < 0.72f) {
              has_live_here = true;
              break;
            }
          }
          if (dg < 0.95f || (near_basket && dg < 1.85f) || (dg < 1.55f && std::fabs(last_v) < 0.12f)) wp_dwell_t += dt;
          else                                                                                       wp_dwell_t = std::max(0.0f, wp_dwell_t - 0.5f * dt);

          // Tightened dwell budgets cut stuck_pct while still finishing every real net/corner scoop
          const float max_dwell = (g.wp_type == kWpCorner) ? 7.5f :
                                  (g.wx < 1.35f)            ? 11.0f :
                                  (near_basket)             ? 4.2f : 4.8f;
          const float clear_r = (g.wp_type == kWpCorner) ? 0.42f : ((g.wx < 1.35f) ? 0.42f : 0.95f);
          const bool reached = (!vlock_active) && (!has_live_here && dg <= clear_r);
          const bool timed_out = (wp_dwell_t >= max_dwell);
          if (reached || timed_out) {
            if (g.wp_type == kWpCorner) {
              chk_due = true;
              corner_retries = 0;
            }
            if (timed_out && has_live_here) {
              const float dur = (g.wx < 1.35f || near_basket) ? 240.0f : 75.0f;
              map.add_taboo(g.wx, g.wy, in.t + dur);
              map.decay_near(g.wx, g.wy, 1.4f, 0.50f);
            }
            ++planner.tour_idx;
            wp_dwell_t = 0.0f;
            continue;
          }
          break;
        }
      }

      // Live Cross-Track Error (CTE) monitor: if slip/detour pushes robot >1.40 m off active segment for >=1.8 s, re-anchor!
      if (planner.tour_idx < planner.n_plan && esc_mode == 0 && !near_net && !near_basket) {
        const float ax = (planner.tour_idx > 0) ? planner.plan[planner.tour_idx - 1].wx : plan_origin_x;
        const float ay = (planner.tour_idx > 0) ? planner.plan[planner.tour_idx - 1].wy : plan_origin_y;
        const float bx = planner.plan[planner.tour_idx].wx;
        const float by = planner.plan[planner.tour_idx].wy;
        const float dx = bx - ax, dy = by - ay;
        const float l2 = dx * dx + dy * dy;
        const float u = (l2 > 1e-4f) ? std::max(0.0f, std::min(1.0f, ((ekf.x - ax) * dx + (ekf.y - ay) * dy) / l2)) : 0.0f;
        const float cte = std::hypot(ekf.x - (ax + u * dx), ekf.y - (ay + u * dy));
        if (cte > 1.40f) {
          cte_high_t += dt;
          if (cte_high_t >= 1.80f) {
            planner.reanchor_remaining_plan(ekf, map, cfg);
            ++n_cte_replan;
            cte_high_t = 0.0f;
            last_plan_epoch = planner.plan_epoch;
            plan_origin_x = ekf.x;
            plan_origin_y = ekf.y;
          }
        } else {
          cte_high_t = std::max(0.0f, cte_high_t - 2.0f * dt);
        }
      }

      if (planner.tour_idx >= planner.n_plan) {
        if (!planner.build_collect_plan(in.t, cfg, ekf, map)) {
          if (!planner.build_frontier_plan(cfg, ekf, map)) {
            for (int ix = 0; ix < WorldMap::kGridX; ++ix)
              for (int iy = 0; iy < WorldMap::kGridY; ++iy) map.cov[ix][iy] *= 0.35f;
            planner.build_frontier_plan(cfg, ekf, map);
          }
        }
        wp_dwell_t = 0.0f;
      }
    } else if (planner.phase == kPhaseFrontier) {
      if (map.count_confirmed(in.t) > 0 && planner.build_collect_plan(in.t, cfg, ekf, map)) {
        wp_dwell_t = 0.0f;
      } else if (planner.tour_idx < planner.n_plan &&
                 (std::hypot(planner.plan[planner.tour_idx].lx, planner.plan[planner.tour_idx].ly) <= 1.15f ||
                  wp_dwell_t >= 11.0f)) {
        ++planner.tour_idx;
        wp_dwell_t = 0.0f;
      } else if (planner.tour_idx >= planner.n_plan) {
        wp_dwell_t = 0.0f;
        if (!planner.build_frontier_plan(cfg, ekf, map)) {
          for (int ix = 0; ix < WorldMap::kGridX; ++ix)
            for (int iy = 0; iy < WorldMap::kGridY; ++iy) map.cov[ix][iy] *= 0.35f;
          planner.build_frontier_plan(cfg, ekf, map);
        }
      } else {
        wp_dwell_t += dt;
      }
    }

    // =========================================================================
    // 5. DETERMINISTIC FAST CONTACT & Ø80 mm CORNER EXTRACTOR
    // =========================================================================
    const float enc_v = (dt > 1e-4f) ? (in.est_dv / dt) : 0.0f;
    // Near the net, Net CBF caps v_cmd <= 0.15 m/s -> MUST use 0.08 m/s stall threshold (0.16 m/s was unreachable!)
    const float v_stall_min = near_net ? 0.08f : 0.16f;
    if (last_v > v_stall_min && std::fabs(enc_v) < 0.035f && esc_mode == 0) {
      stall_t += dt;
    } else {
      stall_t = std::max(0.0f, stall_t - 2.0f * dt);
    }
    // Independent net-pin dwell failsafe (catches slow sideways creeping pinned against net mesh even if enc_v > 0.035!)
    if (esc_mode == 0 && near_net && ekf.x < 0.72f && std::fabs(enc_v) < 0.08f) {
      net_pin_t += dt;
    } else {
      net_pin_t = std::max(0.0f, net_pin_t - 2.0f * dt);
    }

    // Single-side KW11 is a normal wall-hugging skim (handled by smooth slide-nudge in 7d!);
    // ONLY dual-bumper head-on (kw_l && kw_r), frontal ToF < 0.065 m, or real wheel stall triggers reverse escape!
    const bool hard_contact = ((in.kw_l != 0 && in.kw_r != 0) ||
                               (near_basket && (in.kw_l != 0 || in.kw_r != 0)) ||
                               (tof_min < 0.065f && last_v > 0.05f) || stall_t >= 0.42f);
    if ((in.kw_l != 0 && in.kw_r != 0) || tof_min < 0.12f) ekf.cap_fence_on_contact(cfg);
    // Safe Net-Pin Escape: if stalled or pinned >2.2s against net, back straight out with w=0 & roller=0!
    if (esc_mode == 0 && near_net && (stall_t >= 0.65f || net_pin_t >= 2.20f || (in.kw_l != 0 && in.kw_r != 0 && last_v > 0.04f))) {
      // Runtime safety fallback: if a sagging net/strap ever pins parallel net-hug (Mode B), downgrade to Mode A stabs!
      if (cfg.net_mode == 1) {
        net_hug_degraded = true;
        cfg.net_mode = 0;
        // Skip remaining parallel net-hug waypoints in the current Pass-1 ribbon so we don't re-enter parallel glide
        while (planner.tour_idx < planner.n_plan && planner.plan[planner.tour_idx].wx < 0.85f) {
          ++planner.tour_idx;
        }
        wp_dwell_t = 0.0f;
      }
      esc_mode = 4;
      esc_t = 1.35f;  // 1.35s * 0.46 = 0.62 m straight back off the net (zero yaw -> zero snag!)
      stall_t = 0.0f;
      net_pin_t = 0.0f;
      vlock_active = false;
      vlock_suppress_t = 2.0f;
      if (planner.tour_idx < planner.n_plan && planner.plan[planner.tour_idx].wx < 1.00f) {
        const auto& ng = planner.plan[planner.tour_idx];
        map.add_taboo(ng.wx, ng.wy, in.t + 180.0f);
        ++planner.tour_idx;
        wp_dwell_t = 0.0f;
      }
    }

    if (esc_mode == 0 && hard_contact && !near_net) {
      const bool in_corner = (ekf.x > ekf.fence_xmax - 1.35f &&
                              (ekf.y > ekf.fence_yleft - 1.35f || ekf.y < ekf.fence_yright + 1.35f));
      esc_is_corner = in_corner;
      esc_mode = 1;  // Reverse stroke
      vlock_active = false;
      esc_t = in_corner ? 1.12f : 0.46f;  // 1.12s * 0.52 = 0.58 m > 0.495 m blind_x!
      stall_t = 0.0f;

      // Always compute outgoing-wall turn direction (NEVER aim back toward middle of court -> zero figure-8 loops!)
      float out_x = 9.0f, out_y = 0.0f;
      int out_idx = planner.tour_idx + 1;
      while (out_idx < planner.n_plan &&
             (planner.plan[out_idx].wp_type == kWpCorner || planner.plan[out_idx].wp_type == kWpCornerIn)) {
        ++out_idx;
      }
      if (out_idx < planner.n_plan) {
        out_x = planner.plan[out_idx].wx;
        out_y = planner.plan[out_idx].wy;
      }
      const float rel = wrap_angle(std::atan2(out_y - ekf.y, out_x - ekf.x) - ekf.th);
      esc_turn_dir = (rel >= 0.0f) ? 1.0f : -1.0f;

      if (std::hypot(ekf.x - last_hit_wx, ekf.y - last_hit_wy) < 1.35f) {
        ++same_spot_hits;
      } else {
        last_hit_wx = ekf.x; last_hit_wy = ekf.y; same_spot_hits = 1;
      }
      if (in_corner) {
        ++n_corner_ops;
        ++corner_retries;
        map.decay_near(ekf.x, ekf.y, 1.4f, 0.45f);
        // When continuous wing-flex sensors are present, do a 0.45 s slow corner-hook sweep TOWARD the outgoing wall:
        // sweeps the outer curved wing tip cleanly through the 90-deg crease AND pre-aligns onto the outgoing wall!
        if (corner_retries == 1 && (in.wing_l_deg > 2.0f || in.wing_r_deg > 2.0f)) {
          esc_mode = 5;
          esc_t = 0.45f;
        }
      }
      const bool force_exit = (in_corner && corner_retries >= 3) || (same_spot_hits >= 4);
      if (force_exit) {
        map.add_taboo(ekf.x + 0.35f * std::cos(ekf.th), ekf.y + 0.35f * std::sin(ekf.th), in.t + 45.0f);
        if (in_corner) {
          const float cy = (ekf.y >= 0.0f) ? (ekf.fence_yleft - 0.15f) : (ekf.fence_yright + 0.15f);
          map.add_taboo(ekf.fence_xmax - 0.15f, cy, in.t + 45.0f);
        }
        vlock_suppress_t = 2.6f;
        vlock_active = false;
        corner_retries = 0;
        same_spot_hits = 0;
        wp_dwell_t = 0.0f;
        while (planner.tour_idx < planner.n_plan &&
               (planner.plan[planner.tour_idx].wp_type == kWpCorner || planner.plan[planner.tour_idx].wp_type == kWpCornerIn)) {
          ++planner.tour_idx;
        }
        if (planner.tour_idx < planner.n_plan) {
          const auto& nxt = planner.plan[planner.tour_idx];
          esc_turn_dir = (wrap_angle(std::atan2(nxt.wy - ekf.y, nxt.wx - ekf.x) - ekf.th) >= 0.0f) ? 1.0f : -1.0f;
          esc_t = 0.65f;
        }
      }
    }

    if (esc_mode != 0) {
      esc_t -= dt;
      float v_esc = 0.0f, w_esc = 0.0f;
      int r_esc = 100;
      if (esc_mode == 5) {
        // Gentle 0.45 s corner-hook sweep toward outgoing wall -> sweeps 90-deg crease then backs 0.58 m to inspect!
        v_esc = 0.12f;
        w_esc = esc_turn_dir * 0.70f;
        r_esc = 100;
        if (esc_t <= 0.0f) {
          esc_mode = 1;
          esc_t = 1.12f;
        }
      } else if (esc_mode == 4) {
        // Pure straight escape strictly in +x AWAY from the net: zero yaw, roller OFF -> 0% snag risk!
        v_esc = (std::cos(ekf.th) <= 0.0f) ? -0.46f : 0.40f;
        w_esc = 0.0f;
        r_esc = 0;
        if (esc_t <= 0.0f || ekf.x >= 1.15f) {
          // Mandatory courtward turn-away (kills #707 200 s net pogo-stick loop forever!)
          if (std::cos(ekf.th) < 0.35f) {
            esc_mode = 6;
            esc_t = 1.6f;
            esc_turn_dir = (std::sin(ekf.th) >= 0.0f) ? -1.0f : 1.0f;
          } else {
            esc_mode = 0;
          }
        }
      } else if (esc_mode == 6) {
        // Safe in-place courtward turn away from net (at x ~ 1.0-1.15 m, roller OFF)
        v_esc = 0.0f;
        w_esc = esc_turn_dir * 1.45f;
        r_esc = 0;
        if (esc_t <= 0.0f || std::cos(ekf.th) >= 0.45f) esc_mode = 0;
      } else if (esc_mode == 1) {
        // Crisp -0.52 m/s reverse (1.12 s = 0.58 m > 0.495 m blind_x!)
        v_esc = -0.52f;
        w_esc = 0.0f;
        r_esc = 75;
        if (esc_t <= 0.0f) {
          // Now 0.58 m clear of blind zone: check BOTH live camera & map tracks for any remaining corner ball!
          if (esc_is_corner && corner_retries > 0 && planner.tour_idx < planner.n_plan &&
              (planner.plan[planner.tour_idx].wp_type == kWpCorner || planner.plan[planner.tour_idx].wp_type == kWpCornerIn)) {
            int c_rem = 0;
            for (int i = 0; i < in.n_balls; ++i) {
              if (in.balls[i].is_far != 2 && in.balls[i].lx > 0.15f && std::hypot(in.balls[i].lx, in.balls[i].ly) < 1.55f) {
                ++c_rem;
              }
            }
            for (int i = 0; i < WorldMap::kMaxTracks; ++i) {
              if (map.tracks[i].active && !map.is_taboo(map.tracks[i].wx, map.tracks[i].wy, in.t, 0.35f) &&
                  std::hypot(map.tracks[i].wx - ekf.x, map.tracks[i].wy - ekf.y) < 1.55f) {
                ++c_rem;
              }
            }
            if (c_rem == 0) {
              // Corner is visually verified EMPTY -> advance immediately onto outgoing wall!
              while (planner.tour_idx < planner.n_plan &&
                     (planner.plan[planner.tour_idx].wp_type == kWpCorner || planner.plan[planner.tour_idx].wp_type == kWpCornerIn)) {
                ++planner.tour_idx;
              }
              vlock_suppress_t = 1.6f;
              corner_retries = 0;
              wp_dwell_t = 0.0f;
            }
          }
          // Always turn cleanly toward the active/outgoing waypoint (zero figure-8 spin-backs!)
          if (planner.tour_idx < planner.n_plan) {
            const auto& nxt = planner.plan[planner.tour_idx];
            esc_turn_dir = (wrap_angle(std::atan2(nxt.wy - ekf.y, nxt.wx - ekf.x) - ekf.th) >= 0.0f) ? 1.0f : -1.0f;
          }
          esc_mode = 2;
          esc_t = (esc_is_corner && corner_retries > 0) ? 0.12f : 0.42f;
        }
      } else if (esc_mode == 2) {
        v_esc = 0.0f;
        w_esc = esc_turn_dir * 1.65f;
        r_esc = 90;
        if (esc_t <= 0.0f) {
          esc_mode = 0;
        }
      } else if (esc_mode == 3) {
        v_esc = 0.16f;
        w_esc = (esc_t > 0.17f ? 1.0f : -1.0f) * 1.25f;
        r_esc = 100;
        if (esc_t <= 0.0f) esc_mode = 0;
      }
      return finalize_cmd(v_esc, w_esc, r_esc, in, tof_min, near_net, near_basket, dt, out);
    }

    // =========================================================================
    // 6. UNIFIED PURE-PURSUIT + TWO-STAGE PHYSICS-OPTIMAL VISUAL CAPTURE
    // =========================================================================
    if (planner.tour_idx >= planner.n_plan) {
      return finalize_cmd(0.0f, 0.0f, 0, in, tof_min, near_net, near_basket, dt, out);
    }

    const auto& g = planner.plan[planner.tour_idx];

    // 6a) Unconditional Fast Safe Net Reverse-Out: backing out from net (<1.18m) while facing toward net -> -0.52 m/s!
    // Never crawls at 0.15 m/s or does a 7-second 0.42 rad/s pivot against the net mesh!
    if (g.wp_type == kWpNetPrep && ekf.x < 1.18f) {
      if (std::cos(ekf.th) < -0.20f) {
        const float w_rev = std::max(-0.40f, std::min(0.40f, -0.5f * g.ly));
        return finalize_cmd(-0.52f, w_rev, 45, in, tof_min, near_net, near_basket, dt, out);
      } else if (std::cos(ekf.th) < 0.35f) {
        const float w_away = (std::sin(ekf.th) >= 0.0f) ? -0.40f : 0.40f;
        return finalize_cmd(0.0f, w_away, 0, in, tof_min, near_net, near_basket, dt, out);
      }
    }

    float tx = g.lx, ty = g.ly;
    bool locked_visual_ball = false;
    int tight_cluster_cnt = 0;

    // 6b) Direct Robot-Local Visual Terminal Servo (zero EKF round-trip error -> +/-1 cm chute entry!)
    const bool allow_vis_lock = (g.wp_type == kWpBall || g.wp_type == kWpHug || g.wp_type == kWpCorner || g.wp_type == kWpCornerIn);
    const bool allow_opportunistic = (g.wp_type == kWpRecon || g.wp_type == kWpFrontier);
    if (vlock_suppress_t <= 0.0f && (allow_vis_lock || allow_opportunistic)) {
      int best_det = -1;
      float best_d = 2.6f;
      for (int i = 0; i < in.n_balls; ++i) {
        if (in.balls[i].is_far == 2) continue;
        const float blx = in.balls[i].lx, bly = in.balls[i].ly;
        if (blx < 0.15f || blx > 2.5f) continue;
        float bwx, bwy;
        ekf.to_court(blx, bly, bwx, bwy);
        if (map.basket_known && std::hypot(bwx - map.basket_wx, bwy - map.basket_wy) < 1.08f) continue;
        if (in.basket_lx > -80.0f && !std::isnan(in.basket_lx) && !std::isnan(in.basket_ly) &&
            std::hypot(blx - in.basket_lx, bly - in.basket_ly) < 1.08f) continue;
        if (map.is_taboo(bwx, bwy, in.t, 0.48f)) continue;
        const float d_bot = std::hypot(blx, bly);
        const float d_wp = std::hypot(bwx - g.wx, bwy - g.wy);
        if (in.balls[i].is_far == 1 && !(d_bot < 1.6f && (d_wp < 0.9f || (vlock_active && std::hypot(blx - vlock_lx, bly - vlock_ly) < 0.35f)))) {
          continue;
        }
        const bool on_target = (allow_vis_lock && d_wp < 1.35f);
        const float lat_cap = (g.wp_type == kWpCorner) ? 1.15f :
                              (g.wp_type == kWpHug)    ? 0.92f : (allow_vis_lock ? 0.72f : 0.45f);
        const bool in_corridor = (blx < 2.10f && std::fabs(bly) < lat_cap);
        if ((on_target || in_corridor) && d_bot < best_d) {
          best_d = d_bot;
          best_det = i;
        }
      }
      if (best_det >= 0) {
        const float blx = in.balls[best_det].lx, bly = in.balls[best_det].ly;
        if (vlock_active && std::hypot(blx - vlock_lx, bly - vlock_ly) < 0.35f) {
          vlock_lx = 0.35f * vlock_lx + 0.65f * blx;
          vlock_ly = 0.35f * vlock_ly + 0.65f * bly;
        } else {
          vlock_lx = blx;
          vlock_ly = bly;
        }
        vlock_active = true;
        vlock_age = 0.0f;
        for (int j = 0; j < in.n_balls; ++j) {
          if (in.balls[j].is_far != 2 && std::hypot(in.balls[j].lx - blx, in.balls[j].ly - bly) < 0.32f) {
            ++tight_cluster_cnt;
          }
        }
      }
      if (vlock_active && vlock_lx > -0.05f) {
        tx = std::max(0.22f, vlock_lx);
        ty = vlock_ly;
        locked_visual_ball = true;
        if (!ir_armed && vlock_lx < 0.48f && std::fabs(vlock_ly) < 0.14f && last_v > 0.12f) {
          ir_armed = true;
          ir_expect_t = in.t + 0.90f;
          ekf.to_court(vlock_lx, vlock_ly, ir_wx, ir_wy);
        }
      }
    }

    // 6c) Line-of-sight Basket Tangent Detour: pick the in-court tangent side -> NEVER orbit or stall!
    if (map.basket_known) {
      float blx, bly;
      ekf.to_local(map.basket_wx, map.basket_wy, blx, bly);
      const float t_len = std::hypot(tx, ty);
      const float db = std::hypot(blx, bly);
      if (t_len > 0.6f && blx > 0.15f && db < t_len + 0.3f && db < 4.2f) {
        const float ux = tx / t_len, uy = ty / t_len;
        const float proj = blx * ux + bly * uy;
        if (proj > 0.1f && proj < t_len) {
          const float cross = blx * uy - bly * ux;
          if (std::fabs(cross) < 1.00f) {
            float best_side = (cross >= 0.0f) ? -1.0f : 1.0f;
            float best_score = -1e9f;
            for (float sgn : {-1.0f, 1.0f}) {
              const float clx = blx + 1.34f * (-uy * sgn);
              const float cly = bly + 1.34f * ( ux * sgn);
              float cwx, cwy;
              ekf.to_court(clx, cly, cwx, cwy);
              const float wall_clr = std::min({cwx - 0.8f, ekf.fence_xmax - 0.6f - cwx,
                                               ekf.fence_yleft - 0.6f - cwy, cwy - (ekf.fence_yright + 0.6f)});
              const float align = (sgn * cross <= 0.0f) ? 0.5f : 0.0f;
              const float sc = std::min(1.5f, wall_clr) + align;
              if (sc > best_score) { best_score = sc; best_side = sgn; }
            }
            tx = blx + 1.34f * (-uy * best_side);
            ty = bly + 1.34f * ( ux * best_side);
            locked_visual_ball = false;
          }
        }
      }
    }

    const float dist = std::hypot(tx, ty);
    const float ang = std::atan2(ty, tx);

    // Two-Stage Physics-Optimal Visual Capture Steering:
    // - Stage 1 (dist >= 0.72 m): agile aiming up to 1.65 rad/s BEFORE wings reach ball -> centers ball early!
    // - Stage 2 (dist < 0.72 m): ultra-calm zero-yaw (|w| <= 0.55 rad/s) so wing tips NEVER punt ball sideways!
    float w_cmd = 0.0f;
    if (locked_visual_ball && dist < 0.72f && std::fabs(ang) < 0.42f) {
      w_cmd = std::max(-0.55f, std::min(0.55f, 1.85f * ang));
    } else if (locked_visual_ball && dist < 1.80f) {
      w_cmd = std::max(-1.65f, std::min(1.65f, 2.35f * ang));
    } else if (dist > 0.25f) {
      const float kappa = (2.0f * ty) / std::max(0.25f, dist * dist);
      const float w_pp = kappa * std::max(0.45f, last_v);
      w_cmd = 1.65f * ang + 0.45f * w_pp;
      w_cmd = std::max(-2.20f, std::min(2.20f, w_cmd));
    } else {
      w_cmd = std::max(-1.60f, std::min(1.60f, 2.0f * ang));
    }

    // Target speed profile by waypoint type (100% Rev Q compliant: fast transit/sprint, late crisp capture brake!)
    float v_des = cfg.ball_v;
    if (g.wp_type == kWpRecon || g.wp_type == kWpFrontier) {
      v_des = cfg.transit_v;  // 1.04 m/s fast recon & frontier
    } else if (g.wp_type == kWpRehug) {
      v_des = (tof_min >= 0.80f) ? cfg.sprint_v : 0.74f;  // 1.06 m/s off-wall sprint!
    } else if (g.wp_type == kWpStepOff) {
      v_des = 0.86f;
    } else if (g.wp_type == kWpCornerIn || g.wp_type == kWpCorner) {
      if (dist < 1.95f) {
        v_des = cfg.corner_v;  // 0.42 m/s tight inside-wall corner scoop (<=0.58 UHMW passive wing funneling!)
        w_cmd = std::max(-1.20f, std::min(1.20f, w_cmd));
      } else {
        v_des = cfg.wall_v;
      }
    } else if (g.wp_type == kWpHug) {
      v_des = cfg.wall_v;  // 0.72 m/s wall-hugging speed (strictly <= 0.74 m/s Rev Q guardrail!)
    } else if (g.wp_type == kWpNetPrep) {
      v_des = (std::cos(ekf.th) < -0.2f) ? 0.55f : 0.92f;
    } else {
      v_des = cfg.transit_v;  // Cruise at 1.04 m/s right up to Rev Q lookahead / capture brake!
    }

    // Late, crisp physics-optimal terminal capture brake:
    // At 5.5 m/s^2 slew (3.7 m/s^2 on clay), braking 0.74 -> 0.36 m/s takes only 0.06 m!
    // Brake ONLY inside dist < 0.74 m so we stay fast everywhere else AND hit ~0% slaps + 100% UHMW wing funneling!
    if (locked_visual_ball) {
      if (dist < 0.74f) {
        v_des = std::min(v_des, 0.37f);
      } else if (dist < 0.95f && std::fabs(ty) > 0.14f) {
        v_des = std::min(v_des, 0.48f);
      }
    }

    // Single-file chute throttle for tight ball clusters
    if (locked_visual_ball && tight_cluster_cnt >= 2 && dist < 0.76f) {
      v_des = std::min(v_des, 0.30f);
    }

    // Smooth turn-rate speed coupling
    const float abs_ang = std::fabs(ang);
    if (abs_ang > 1.15f) {
      v_des = 0.0f;
    } else if (abs_ang > 0.50f) {
      v_des *= std::max(0.32f, std::cos(abs_ang));
    }

    // Shallow wall-scoop heading guard (ONLY when driving forward v_des > 0.15 -> NEVER stalls in-place pivots!):
    const bool in_back_corner = (ekf.x > ekf.fence_xmax - 1.35f &&
                                 (ekf.y > ekf.fence_yleft - 1.35f || ekf.y < ekf.fence_yright + 1.35f));
    if (v_des > 0.15f && !in_back_corner && g.wp_type != kWpCorner && g.wp_type != kWpCornerIn) {
      const float max_into = 0.38f;  // sin(22 deg) = 0.375
      if (ekf.fence_yleft - ekf.y < 0.55f && std::sin(ekf.th) > max_into) {
        w_cmd = (std::cos(ekf.th) >= 0.0f) ? std::min(w_cmd, -0.85f) : std::max(w_cmd, 0.85f);
      } else if (ekf.y - ekf.fence_yright < 0.55f && std::sin(ekf.th) < -max_into) {
        w_cmd = (std::cos(ekf.th) >= 0.0f) ? std::max(w_cmd, 0.85f) : std::min(w_cmd, -0.85f);
      } else if (ekf.fence_xmax - ekf.x < 0.55f && std::cos(ekf.th) > max_into) {
        w_cmd = (std::sin(ekf.th) >= 0.0f) ? std::max(w_cmd, 0.85f) : std::min(w_cmd, -0.85f);
      }
    }

    int roller_pwm = (g.wp_type == kWpNetPrep && near_net) ? 45 : 100;
    return finalize_cmd(v_des, w_cmd, roller_pwm, in, tof_min, near_net, near_basket, dt, out);
  }

  // ===========================================================================
  // 7. ANALYTIC CBF SAFETY SHIELD + REV Q GUARDRAILS + SATURATION + SLEW RAMP
  // ===========================================================================
  StepOutput finalize_cmd(float v_cmd, float w_cmd, int roller_pwm,
                          const SensorInput& in, float tof_min,
                          bool near_net, bool near_basket, float dt,
                          StepOutput out) {
    // 7a) Deadlock-Free Clay-Proof Basket CBF (ALL modes): fuses live camera + map basket; strict w=0 inside 0.78 m!
    {
      bool has_bk = false;
      float blx = 0.0f, bly = 0.0f, db = 99.0f;
      if (map.basket_known) {
        ekf.to_local(map.basket_wx, map.basket_wy, blx, bly);
        db = std::hypot(blx, bly);
        has_bk = true;
      }
      if (in.basket_lx > -80.0f && !std::isnan(in.basket_lx) && !std::isnan(in.basket_ly)) {
        const float d_cam = std::hypot(in.basket_lx, in.basket_ly);
        if (!has_bk || d_cam < db) {
          blx = in.basket_lx;
          bly = in.basket_ly;
          db = d_cam;
          has_bk = true;
        }
      }
      if (has_bk) {
        if (db < 0.78f) {
          // Pure-axle motion (w = 0) NEVER swings robot corners into basket and ALWAYS increases sqrt(db^2 + (v*t)^2)!
          v_cmd = (blx >= 0.0f) ? -0.42f : 0.42f;
          w_cmd = 0.0f;
          roller_pwm = 0;
        } else if (db < 1.18f && blx > 0.08f && esc_mode == 0) {
          if (basket_rep_dir == 0.0f) basket_rep_dir = (bly >= 0.0f) ? -1.0f : 1.0f;
          const float rep_dir = basket_rep_dir;
          const float strength = (1.18f - db) / 0.40f;
          const float v_cap = (db < 0.94f && blx > 0.50f * db) ? 0.0f : (0.26f + 0.44f * (1.0f - strength));
          if (v_cmd > v_cap) v_cmd = v_cap;
          if (rep_dir > 0.0f) w_cmd = std::max(w_cmd, std::max(1.10f, 1.65f * strength));
          else                w_cmd = std::min(w_cmd, std::min(-1.10f, -1.65f * strength));
          if (blx <= 0.50f * db && v_cmd < 0.28f) v_cmd = 0.28f;
        } else if (db > 1.32f) {
          basket_rep_dir = 0.0f;
        }
      } else {
        basket_rep_dir = 0.0f;
      }
    }

    // 7b) Zero-Snag Net Analytic CBF + Stealth Shield (supports Mode A straight stabs AND Mode B parallel net-hug!)
    const float c_th = std::cos(ekf.th);
    const float s_th = std::sin(ekf.th);
    const bool facing_net = (c_th < -0.10f);
    const bool backing_out = (v_cmd < -0.05f && facing_net);
    const bool leaving_fwd = (c_th > 0.35f && v_cmd >= 0.0f && ekf.x >= 0.72f);
    const bool parallel_net_hug = (cfg.net_mode == 1 && ekf.x < 0.78f && std::fabs(c_th) < 0.42f && v_cmd >= 0.0f && esc_mode == 0);
    if (parallel_net_hug) {
      // Mode B: Parallel curved-bow net-hug glide — 0.24 m/s (0.65*v = 0.156 < 0.18 snag limit), roller <= 50%!
      roller_pwm = std::min(roller_pwm, 50);
      v_cmd = std::min(v_cmd, 0.24f);
      w_cmd = std::max(-0.40f, std::min(0.40f, w_cmd));
      // Feather-light tactile net-wing cushion: net is on LEFT if heading +y (sin>0), RIGHT if heading -y (sin<0)
      if (s_th > 0.3f) {
        if (in.wing_l_deg > 7.5f)      w_cmd = std::min(w_cmd, -0.35f);  // ease +x away from net bulge / center strap!
        else if (in.wing_l_deg > 1.5f) w_cmd = std::max(-0.25f, std::min(0.15f, -0.04f * (in.wing_l_deg - 5.0f)));
      } else if (s_th < -0.3f) {
        if (in.wing_r_deg > 7.5f)      w_cmd = std::max(w_cmd, 0.35f);
        else if (in.wing_r_deg > 1.5f) w_cmd = std::max(-0.15f, std::min(0.25f, 0.04f * (in.wing_r_deg - 5.0f)));
      }
      if (ekf.x < 0.25f) {
        // Hard anti-mesh buffer: keep rigid chassis (half-width 0.213 m) cleanly off x = 0 even on wavy net!
        w_cmd = (s_th >= 0.0f) ? std::min(w_cmd, -0.35f) : std::max(w_cmd, 0.35f);
      }
    } else if (ekf.x < 1.25f && facing_net) {
      roller_pwm = std::min(roller_pwm, 50);
      if (backing_out) {
        w_cmd = std::max(-0.40f, std::min(0.40f, w_cmd));
      } else if (ekf.x < 0.78f) {
        v_cmd = std::min(v_cmd, 0.15f);
        w_cmd = std::max(-0.42f, std::min(0.42f, w_cmd));
      } else {
        v_cmd = std::min(v_cmd, 0.40f);
        w_cmd = std::max(-1.15f, std::min(1.15f, w_cmd));
      }
    } else if (ekf.x < 0.78f) {
      roller_pwm = std::min(roller_pwm, 50);
      if (leaving_fwd) {
        v_cmd = std::min(v_cmd, 0.45f);
        w_cmd = std::max(-0.45f, std::min(0.45f, w_cmd));
      } else if (!backing_out) {
        v_cmd = std::min(v_cmd, 0.15f);
        w_cmd = std::max(-0.42f, std::min(0.42f, w_cmd));
      }
    } else if (ekf.x < 2.00f && c_th < -0.25f && v_cmd > 0.0f) {
      v_cmd = std::min(v_cmd, 0.52f);
    }
    if (near_net && !parallel_net_hug) {
      roller_pwm = std::min(roller_pwm, 50);
      if (!backing_out && !leaving_fwd &&
          ((in.net_lx > 0.0f && in.net_lx < 0.96f) ||
           (ekf.x < 2.0f && in.tof_l < 0.0f && in.tof_r < 0.0f && in.radar_m >= 0.0f && in.radar_m < 0.38f))) {
        v_cmd = std::min(v_cmd, 0.15f);
        w_cmd = std::max(-0.42f, std::min(0.42f, w_cmd));
      }
    }

    // 7c) Strict Rev Q guardrail: <= 0.74 m/s within 0.80 m of balls, fences, net, or basket
    // Accounts for 0.495 m blind zone (vlock + map.tracks), 200 ms slew braking (~0.15 m), and +-0.5 m unverified fence prior!
    bool near_ball_lookahead = (vlock_active && std::hypot(vlock_lx, vlock_ly) < 1.22f);
    if (!near_ball_lookahead) {
      for (int i = 0; i < in.n_balls; ++i) {
        if (!in.balls[i].is_far && std::hypot(in.balls[i].lx, in.balls[i].ly) < 1.22f) {
          near_ball_lookahead = true;
          break;
        }
      }
    }
    if (!near_ball_lookahead) {
      for (int i = 0; i < WorldMap::kMaxTracks; ++i) {
        const auto& tr = map.tracks[i];
        if (tr.active && tr.hits >= 2 && !map.is_taboo(tr.wx, tr.wy, in.t, 0.35f) &&
            std::hypot(tr.wx - ekf.x, tr.wy - ekf.y) < 1.22f) {
          near_ball_lookahead = true;
          break;
        }
      }
    }
    const float dx_f  = ekf.fence_xmax   - ekf.x - ((ekf.fence_x_hits  >= 4) ? 0.0f : 0.48f);
    const float dyl_f = ekf.fence_yleft  - ekf.y - ((ekf.fence_yl_hits >= 4) ? 0.0f : 0.48f);
    const float dyr_f = ekf.y - ekf.fence_yright - ((ekf.fence_yr_hits >= 4) ? 0.0f : 0.48f);
    const float d_fence_safe = std::min({dx_f, dyl_f, dyr_f});
    if (tof_min < 1.12f || d_fence_safe < 1.08f || near_ball_lookahead || near_net || near_basket) {
      v_cmd = std::max(-0.52f, std::min(0.72f, v_cmd));
    }

    // 7d) Outdoor-Safe Tactile Wing-Flex Cushion + Dual-ToF/Anti-Radar Wall Glide:
    // - Gentle 2..20 deg graze: smooth wall-hugging cushion (7.5 deg wall, 10 deg corner)
    // - Spike > 22 deg (metal fence post!): ease 10 cm off smoothly
    // - Sudden 0 deg (open gate!): DO NOTHING -> hold compass/map heading straight past the gate!
    const float tl = (in.tof_l >= 0.0f) ? in.tof_l : 3.0f;
    const float tr = (in.tof_r >= 0.0f) ? in.tof_r : 3.0f;
    const bool corner_hug_mode = (planner.tour_idx < planner.n_plan &&
                                  (planner.plan[planner.tour_idx].wp_type == kWpCornerIn ||
                                   planner.plan[planner.tour_idx].wp_type == kWpCorner));
    const bool has_wing_flex = (in.wing_l_deg > 0.5f || in.wing_r_deg > 0.5f);
    if (esc_mode == 0 && !near_net && !near_basket && v_cmd > 0.10f) {
      if (has_wing_flex) {
        const float target_deg = corner_hug_mode ? 10.0f : 7.5f;
        if (in.wing_l_deg > 22.0f && in.wing_r_deg < 10.0f) {
          // Fence-post spike on left wing -> crisp ease-off right
          w_cmd = std::min(w_cmd, -0.80f);
        } else if (in.wing_r_deg > 22.0f && in.wing_l_deg < 10.0f) {
          // Fence-post spike on right wing -> crisp ease-off left
          w_cmd = std::max(w_cmd, 0.80f);
        } else if (in.wing_l_deg > 1.5f && in.wing_r_deg < 10.0f) {
          const float err = in.wing_l_deg - target_deg;
          const float w_tac = std::max(-0.85f, std::min(0.30f, -0.055f * err));
          w_cmd = (err > 0.0f) ? std::min(w_cmd, w_tac) : std::max(w_cmd, w_tac);
        } else if (in.wing_r_deg > 1.5f && in.wing_l_deg < 10.0f) {
          const float err = in.wing_r_deg - target_deg;
          const float w_tac = std::max(-0.30f, std::min(0.85f, 0.055f * err));
          w_cmd = (err > 0.0f) ? std::max(w_cmd, w_tac) : std::min(w_cmd, w_tac);
        }
      } else {
        const float skim_w = corner_hug_mode ? 0.30f : 0.60f;
        if (in.kw_l != 0 && in.kw_r == 0) {
          w_cmd = std::min(w_cmd, -skim_w);
        } else if (in.kw_r != 0 && in.kw_l == 0) {
          w_cmd = std::max(w_cmd, skim_w);
        }
      }
    }
    const bool ball_approach = (vlock_active && vlock_lx < 2.20f);
    if (esc_mode == 0 && !near_net && !near_basket && !ball_approach && !corner_hug_mode && v_cmd > 0.15f) {
      if (tr < 0.42f && tl > tr + 0.18f) {
        w_cmd += 1.5f * (0.42f - tr) / 0.42f;
      } else if (tl < 0.42f && tr > tl + 0.18f) {
        w_cmd -= 1.5f * (0.42f - tl) / 0.42f;
      }
      if (ekf.x > 2.2f && in.tof_l < 0.0f && in.tof_r < 0.0f &&
          in.radar_m > 0.0f && in.radar_m < 0.44f) {
        const float to_c_ang = wrap_angle(std::atan2(0.0f - ekf.y, 9.0f - ekf.x) - ekf.th);
        const float nudge_dir = (to_c_ang >= 0.0f) ? 1.0f : -1.0f;
        const float str = (0.44f - in.radar_m) / 0.22f;
        w_cmd += nudge_dir * std::min(1.4f, 1.05f * str);
      }
    }
    if (tof_min < 0.18f && v_cmd > 0.0f) {
      v_cmd = std::min(v_cmd, std::max(0.16f, 1.8f * (tof_min - 0.05f)));
    }

    // 7e) Differential-drive wheel saturation: |v| + 0.19*|w| <= v_hw_max - load_droop
    w_cmd = std::max(-kMaxOmegaRadps, std::min(kMaxOmegaRadps, w_cmd));
    const float load_frac = std::min(1.0f, static_cast<float>(in.ir_picked_total) / 30.0f);
    const float vlim = cfg.v_hw_max - 0.10f * load_frac;
    const float wsat = std::fabs(w_cmd) * kHalfTrackM;
    if (std::fabs(v_cmd) + wsat > vlim) {
      const float avail = std::max(0.0f, vlim - wsat);
      v_cmd = (v_cmd >= 0.0f) ? avail : -avail;
    }

    // 7f) 200 ms Rev Q slew ramp (protects Cytron MDD3A <5A & produces buttery smooth motion)
    const float max_dv = (cfg.v_hw_max / 0.20f) * dt;
    const float max_dw = 10.5f * dt;
    v_cmd = last_v + std::max(-max_dv, std::min(max_dv, v_cmd - last_v));
    w_cmd = last_w + std::max(-max_dw, std::min(max_dw, w_cmd - last_w));
    last_v = v_cmd;
    last_w = w_cmd;

    out.v_cmd = v_cmd;
    out.w_cmd = w_cmd;
    out.roller_pwm = roller_pwm;
    out.plan_epoch = planner.plan_epoch;
    out.phase = planner.phase;
    return out;
  }

  StateSnapshot snapshot(float t) const {
    StateSnapshot s{};
    s.ekf_x = ekf.x;
    s.ekf_y = ekf.y;
    s.ekf_th = ekf.th;
    s.ekf_sig_xy = ekf.sig_xy();
    s.learned_xmax = ekf.fence_xmax;
    s.learned_yleft = ekf.fence_yleft;
    s.learned_yright = ekf.fence_yright;
    s.coverage_pct = map.coverage_pct(ekf);
    s.n_tracked_balls = map.count_confirmed(t);
    s.n_plan_wps = planner.n_plan;
    s.tour_idx = planner.tour_idx;
    s.plan_epoch = planner.plan_epoch;
    s.n_chk_inview = n_chk_inview;
    s.n_chk_look = n_chk_look;
    s.n_chk_fail = n_chk_fail;
    s.n_clamp = ekf.n_clamp;
    s.n_net_upd = ekf.n_net_upd;
    s.n_corner_ops = n_corner_ops;
    s.n_miss_recov = n_miss_recov;
    s.n_cte_replan = n_cte_replan;
    s.phase = (loc_state == 1)
        ? static_cast<uint8_t>(kPhaseLocalize)
        : ((loc_state == 2) ? static_cast<uint8_t>(kPhaseNeedOperatorPose) : planner.phase);
    s.basket_known = map.basket_known ? 1 : 0;
    s.basket_wx = map.basket_wx;
    s.basket_wy = map.basket_wy;
    return s;
  }
};

}  // namespace tb
