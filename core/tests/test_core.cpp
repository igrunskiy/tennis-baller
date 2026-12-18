#include <cassert>
#include <cmath>
#include <cstdio>
#include "tennisbot/traj_exec.hpp"

int main() {
  tb::V60Brain brain;
  tb::Config cfg{};
  cfg.prior_x = 9.0f; cfg.prior_y = 0.0f; cfg.prior_th = 0.0f;
  cfg.map_xmax = 18.80f;  // +0.5 m wrong prior fence!
  cfg.map_ymax = 9.50f;
  cfg.v_hw_max = tb::kMaxSpeedMps;
  cfg.transit_v = tb::kCruiseSpeedMps;
  cfg.sprint_v = 1.02f;
  cfg.wall_v = 0.56f;
  cfg.ball_v = 0.62f;
  cfg.corner_v = 0.34f;
  cfg.hug_fence_m = 0.28f;
  cfg.stepoff_m = 0.78f;
  cfg.stepoff_min_leg = 3.8f;
  cfg.q_scale = 2.0f;
  cfg.enable_recon = 1;
  cfg.enable_reloc = 1;
  cfg.enable_clamp = 1;
  cfg.learn_fences = 1;
  brain.reset(cfg);

  // 1) U-Recon starts with 3 full-court scout waypoints
  assert(brain.planner.phase == tb::kPhaseRecon);
  assert(brain.planner.n_plan == 3);

  // 2) EKF converges from +0.35 m error using ITF painted baseline (11.885) & singles sideline (4.115)
  // True pose = (9.35, 0.25, 0.05)
  for (int k = 0; k < 15; ++k) {
    tb::VisionLine obs[2] = {
      {11.885f - 9.35f, -0.05f, 0},
      {4.115f - 0.25f, 1.5707963f - 0.05f, 0}
    };
    brain.ekf.update_line(obs[0], cfg);
    brain.ekf.update_line(obs[1], cfg);
  }
  assert(std::fabs(brain.ekf.x - 9.35f) < 0.08f);
  assert(std::fabs(brain.ekf.y - 0.25f) < 0.08f);
  assert(std::fabs(brain.ekf.th - 0.05f) < 0.04f);

  // 3) Dynamic fence learning pulls +0.5 m wrong map_xmax (18.80) toward true 18.30
  for (int k = 0; k < 12; ++k) {
    brain.ekf.x = 15.80f;
    tb::VisionLine fence_obs = {18.30f - 15.80f, -0.05f, 1};
    brain.ekf.maybe_learn_fence(fence_obs, cfg);
  }
  assert(std::fabs(brain.ekf.fence_xmax - 18.30f) < 0.16f);

  // 4) Net CBF caps roller <=50% within 1.35 m and speed <=0.14 m/s inside 0.72 m
  brain.ekf.x = 0.65f; brain.ekf.y = 0.0f; brain.ekf.th = 3.14f;
  tb::SensorInput in{};
  in.t = 1.0f; in.dt = 1.0f / 15.0f;
  in.tof_l = -1.0f; in.tof_r = -1.0f; in.radar_m = 0.30f; in.net_lx = 0.65f;
  in.basket_lx = -99.0f; in.basket_ly = 0.0f;
  tb::StepOutput out = brain.step(in);
  assert(out.roller_pwm <= 50);
  assert(out.v_cmd <= 0.15f);

  // 5) Clay-proof Basket CBF reverses with zero yaw swing when inside 0.78 m keep-out
  brain.ekf.x = 9.0f; brain.ekf.y = 0.0f; brain.ekf.th = 0.0f;
  brain.map.basket_known = true;
  brain.map.basket_wx = 9.65f; brain.map.basket_wy = 0.05f;
  in.t = 2.0f; in.net_lx = -1.0f; in.radar_m = -1.0f;
  out = brain.step(in);
  assert(out.v_cmd <= 0.0f);
  assert(std::fabs(out.w_cmd) < 0.05f);
  assert(out.roller_pwm == 0);

  // 6) Physical net barrier prevents negative-X EKF drift & uncertainty inflation unlocks recovery
  brain.ekf.x = 0.20f; brain.ekf.th = 3.14159f;
  brain.ekf.predict(0.50f, 0.0f, 0.0f, 0.067f, cfg);
  assert(brain.ekf.x >= 0.16f);
  const float sig0 = brain.ekf.sig_xy();
  brain.ekf.inflate_uncertainty(0.08f, 0.004f);
  assert(brain.ekf.sig_xy() > sig0);

  // 7) kPhaseDone stops robot cleanly when basket_capacity is reached
  cfg.basket_capacity = 30;
  brain.reset(cfg);
  in.t = 3.0f; in.ir_picked_total = 30;
  out = brain.step(in);
  assert(out.phase == tb::kPhaseDone);
  assert(std::fabs(out.v_cmd) < 1e-4f && std::fabs(out.w_cmd) < 1e-4f && out.roller_pwm == 0);

  // 8) Rev Q <=0.74 m/s guardrail triggers on close tracked ball even inside 0.495 m blind zone
  brain.reset(cfg);
  brain.planner.phase = tb::kPhaseCollect;
  brain.planner.n_plan = 1; brain.planner.tour_idx = 0;
  brain.planner.plan[0] = {12.0f, 0.0f, 3.0f, 0.0f, 1.0f, 0, tb::kWpFrontier};
  brain.ekf.x = 9.0f; brain.ekf.y = 0.0f; brain.ekf.th = 0.0f;
  brain.map.tracks[0] = tb::BallTrack{};
  brain.map.tracks[0].wx = 9.45f;
  brain.map.tracks[0].wy = 0.0f;
  brain.map.tracks[0].conf = 1.0f;
  brain.map.tracks[0].hits = 3;
  brain.map.tracks[0].last_seen_t = 4.0f;
  brain.map.tracks[0].active = 1;
  in.t = 4.0f; in.ir_picked_total = 0; in.n_balls = 0;
  for (int k = 0; k < 10; ++k) {
    in.t += in.dt;
    out = brain.step(in);
  }
  assert(out.v_cmd <= tb::kApproachCapMps + 1e-3f);

  // 9) P0-1 Regression Lock: net-pin stall escape triggers even when Net CBF caps last_v <= 0.15 m/s
  brain.reset(cfg);
  brain.planner.phase = tb::kPhaseCollect;
  brain.planner.n_plan = 1; brain.planner.tour_idx = 0;
  brain.planner.plan[0] = {0.44f, 0.0f, 0.16f, 0.0f, 1.0f, 0, tb::kWpBall};
  brain.map.tracks[0] = tb::BallTrack{};
  brain.map.tracks[0].wx = 0.44f; brain.map.tracks[0].wy = 0.0f;
  brain.map.tracks[0].conf = 1.0f; brain.map.tracks[0].last_seen_t = 5.0f;
  brain.map.tracks[0].hits = 3; brain.map.tracks[0].active = 1;
  brain.ekf.x = 0.60f; brain.ekf.y = 0.0f; brain.ekf.th = 3.14159f;
  in = tb::SensorInput{};
  in.t = 5.0f; in.dt = 1.0f / 15.0f; in.est_dv = 0.0f;
  in.tof_l = -1.0f; in.tof_r = -1.0f; in.radar_m = 0.25f; in.net_lx = 0.60f;
  in.basket_lx = -99.0f; in.basket_ly = 0.0f;
  bool escaped_net = false;
  for (int k = 0; k < 45; ++k) {
    in.t += in.dt;
    out = brain.step(in);
    if (out.v_cmd < -0.10f && std::fabs(out.w_cmd) < 0.05f && out.roller_pwm == 0) {
      escaped_net = true;
      break;
    }
  }
  assert(escaped_net);

  // 10) Mode B parallel curved-bow net-hug safety shield: roller <=50%, v <=0.24, eases +x on net bulge (>7.5 deg)
  cfg.net_mode = 1;
  cfg.enable_recon = 0;
  cfg.disable_stepoff = 1;
  brain.reset(cfg);
  brain.ekf.x = 0.27f; brain.ekf.y = 0.0f; brain.ekf.th = 1.5708f;  // heading +y parallel to net (net on left)
  brain.planner.phase = tb::kPhaseCollect;
  brain.planner.n_plan = 1; brain.planner.tour_idx = 0;
  brain.planner.plan[0] = {0.28f, 4.0f, 4.0f, 0.0f, 1.0f, 1, tb::kWpHug};
  in = tb::SensorInput{};
  in.t = 6.0f; in.dt = 1.0f / 15.0f; in.tof_l = -1.0f; in.tof_r = -1.0f;
  in.radar_m = 0.30f; in.net_lx = -1.0f; in.basket_lx = -99.0f;
  in.wing_l_deg = 9.5f;  // wavy net bulge flexing left wing
  out = brain.step(in);
  assert(out.roller_pwm <= 50);
  assert(out.v_cmd <= 0.24f + 1e-3f);
  assert(out.w_cmd < -0.10f);  // eases right (+x) away from net mesh

  // 11) Bench-start court-line glance + EKF covariance floor (4.2 cm prevents blind collapse on slow glides)
  cfg.prior_x = 1.85f; cfg.prior_y = 7.85f; cfg.prior_th = 0.0f;
  brain.reset(cfg);
  assert(brain.planner.n_plan >= 4);
  assert(brain.planner.plan[0].wx > 2.5f && brain.planner.plan[0].wy < 7.0f);  // diagonal glance into court
  for (int k = 0; k < 25; ++k) {
    tb::VisionLine ln = {std::fabs(5.485f - brain.ekf.y), -1.5708f, 0};
    brain.ekf.update_line(ln, cfg);
  }
  assert(brain.ekf.P[0][0] >= 0.042f * 0.042f - 1e-6f);
  assert(brain.ekf.P[1][1] >= 0.042f * 0.042f - 1e-6f);

  // 12) Basket-spill track suppression: detections within 1.08 m of basket never spawn confirmed Frontier targets
  brain.map.reset();
  brain.ekf.x = 7.0f; brain.ekf.y = 0.0f; brain.ekf.th = 0.0f;
  brain.map.update_basket(2.0f, 0.0f, brain.ekf);  // basket at (9.0, 0.0)
  tb::VisionBall spill[2] = {{2.55f, 0.10f, 0}, {1.60f, -0.20f, 0}};  // 0.56 m and 0.45 m from basket
  for (int k = 0; k < 4; ++k) {
    brain.map.ingest_balls(spill, 2, 10.0f + 0.1f * k, 0.067f, brain.ekf, cfg);
  }
  assert(brain.map.count_confirmed(10.5f) == 0);

  // 13) Runtime auto-fallback: net-pin stall during Mode B parallel net-hug downgrades run to Mode A (net_mode == 0)
  cfg.net_mode = 1;
  brain.reset(cfg);
  brain.ekf.x = 0.28f; brain.ekf.y = 0.0f; brain.ekf.th = 1.5708f;
  brain.planner.phase = tb::kPhaseCollect;
  brain.planner.n_plan = 2; brain.planner.tour_idx = 0;
  brain.planner.plan[0] = {0.28f, 3.5f, 3.5f, 0.0f, 1.0f, 1, tb::kWpHug};
  brain.planner.plan[1] = {1.25f, 5.5f, 5.5f, -1.0f, 0.0f, 0, tb::kWpNetPrep};
  in = tb::SensorInput{};
  in.t = 12.0f; in.dt = 1.0f / 15.0f; in.est_dv = 0.0f;
  in.tof_l = -1.0f; in.tof_r = -1.0f; in.radar_m = 0.26f; in.net_lx = -1.0f; in.basket_lx = -99.0f;
  for (int k = 0; k < 45; ++k) {
    in.t += in.dt;
    out = brain.step(in);
    if (brain.net_hug_degraded) break;
  }
  assert(brain.net_hug_degraded && brain.cfg.net_mode == 0);

  // 14) Crooked bench hand-placement (+28 deg off nominal): widened 12 deg heading prior still locks ITF lines!
  cfg.prior_x = 1.85f; cfg.prior_y = 7.85f; cfg.prior_th = 0.0f;
  brain.reset(cfg);
  const float true_x = 2.10f, true_y = 7.60f, true_th = 28.0f * 3.14159265f / 180.0f;
  for (int k = 0; k < 12; ++k) {
    // Doubles sideline y = 5.485 (normal -y -> -pi/2) & service line x = 6.400 (normal +x -> 0)
    tb::VisionLine l_dub = {true_y - 5.485f, -1.5707963f - true_th, 0};
    tb::VisionLine l_srv = {6.400f - true_x,  0.0f       - true_th, 0};
    brain.ekf.update_line(l_dub, cfg);
    brain.ekf.update_line(l_srv, cfg);
  }
  assert(std::fabs(brain.ekf.th - true_th) < 0.06f);
  assert(std::fabs(brain.ekf.x - true_x) < 0.12f);
  assert(std::fabs(brain.ekf.y - true_y) < 0.12f);

  // 15) Bumper-rub INA219 false-positive rejection: kw_l/kw_r rub without visual ball never inflates verified_pickups
  brain.map.reset();
  int d_rub = brain.map.on_ir_update(5, brain.ekf, /*bumper_rub=*/true, /*vlock_active=*/false);
  assert(d_rub == 0 && brain.map.verified_pickups == 0);
  int d_real = brain.map.on_ir_update(6, brain.ekf, /*bumper_rub=*/false, /*vlock_active=*/true);
  assert(d_real == 1 && brain.map.verified_pickups == 1);

  // 16) Unknown-start 360-deg self-localization from 3 completely different random court spots!
  auto check = [](bool ok, const char* msg) {
    if (!ok) {
      std::fprintf(stderr, "FAIL: %s\n", msg);
      std::exit(1);
    }
  };
  struct TestSpot { float x; float y; float th0; };
  const TestSpot spots[3] = {
    { 2.00f, -7.20f,  0.90f},  // Opposite (right) bench
    {13.50f,  3.20f, -2.40f},  // Back-left baseline runoff
    { 5.50f, -1.80f,  0.40f},  // Mid service box
  };
  float max_loc_pos_err = 0.0f;
  float max_loc_th_err = 0.0f;
  for (const auto& sp : spots) {
    tb::Config loc_cfg = cfg;
    loc_cfg.prior_x = 1.85f; loc_cfg.prior_y = 7.85f; loc_cfg.prior_th = 0.0f;  // intentionally WRONG prior!
    loc_cfg.require_self_localize = 1;
    brain.reset(loc_cfg);
    check(brain.snapshot(0.0f).phase == tb::kPhaseLocalize, "starts in kPhaseLocalize");

    float true_th = sp.th0;
    bool localized = false;
    for (int k = 0; k < 160; ++k) {
      tb::SensorInput sinp{};
      sinp.t = k * (1.0f / 15.0f);
      sinp.dt = 1.0f / 15.0f;
      sinp.tof_l = -1.0f; sinp.tof_r = -1.0f; sinp.radar_m = -1.0f;
      sinp.basket_lx = -99.0f; sinp.net_lx = -1.0f;

      sinp.est_dth = (k == 0) ? 0.0f : (0.95f * sinp.dt);
      true_th = tb::wrap_angle(true_th + sinp.est_dth);

      // Generate realistic in-FOV (106 deg, <= 8.5 m) court lines & net ray from TRUE unknown pose
      tb::VisionLine vis_lines[16]{};
      int n_vis = 0;
      for (int li = 0; li < tb::CourtEkf::kNumLines; ++li) {
        const auto& ln = brain.ekf.lines[li];
        if (ln.cls == 2) continue;
        float r_hat = ln.d - (ln.nx * sp.x + ln.ny * sp.y);
        float a_hat = std::atan2(ln.ny, ln.nx) - true_th;
        if (r_hat < 0.0f) { r_hat = -r_hat; a_hat += 3.14159265f; }
        a_hat = tb::wrap_angle(a_hat);
        const float signed_d = ln.d - (ln.nx * sp.x + ln.ny * sp.y);
        const float fx = sp.x + signed_d * ln.nx;
        const float fy = sp.y + signed_d * ln.ny;
        const float cx = std::max(std::min(ln.x0, ln.x1), std::min(std::max(ln.x0, ln.x1), fx));
        const float cy = std::max(std::min(ln.y0, ln.y1), std::min(std::max(ln.y0, ln.y1), fy));
        const float seg_dist = std::hypot(cx - sp.x, cy - sp.y);
        const float seg_brg = std::fabs(tb::wrap_angle(std::atan2(cy - sp.y, cx - sp.x) - true_th));
        if (r_hat >= 0.35f && seg_dist <= 8.5f && seg_brg <= 0.96f && n_vis < 16) {
          vis_lines[n_vis++] = {r_hat, a_hat, ln.cls};
        }
      }
      const float c_net = -std::cos(true_th);
      if (c_net > 0.35f) {
        const float nlx = sp.x / c_net;
        const float y_hit = sp.y + nlx * std::sin(true_th);
        if (nlx >= 0.30f && nlx <= 10.5f && std::fabs(y_hit) <= 6.4f) {
          sinp.net_lx = nlx;
        }
      }
      sinp.lines = vis_lines;
      sinp.n_lines = n_vis;

      out = brain.step(sinp);
      if (out.phase == tb::kPhaseLocalize) {
        check(std::fabs(out.v_cmd) < 1e-4f, "zero forward velocity during look-around");
        check(out.roller_pwm == 0, "roller off during look-around");
      } else {
        check(out.phase != tb::kPhaseNeedOperatorPose, "random court spot localized cleanly");
        localized = true;
        break;
      }
    }
    check(localized, "finished 360-deg self-localization");
    const float pos_err = std::hypot(brain.ekf.x - sp.x, brain.ekf.y - sp.y);
    const float th_err = std::fabs(tb::wrap_angle(brain.ekf.th - true_th));
    if (pos_err > max_loc_pos_err) max_loc_pos_err = pos_err;
    if (th_err > max_loc_th_err) max_loc_th_err = th_err;
    check(pos_err < 0.35f, "solved position within 35 cm of true unknown start");
    check(th_err < 0.15f, "solved heading within 8.5 deg of true unknown start");
  }

  // 17) Failed / ambiguous self-localization (indoor room, zero court lines) MUST HALT & ask operator!
  {
    tb::Config loc_cfg = cfg;
    loc_cfg.require_self_localize = 1;
    brain.reset(loc_cfg);
    bool halted_for_operator = false;
    for (int k = 0; k < 160; ++k) {
      tb::SensorInput sinp{};
      sinp.t = k * (1.0f / 15.0f);
      sinp.dt = 1.0f / 15.0f;
      sinp.tof_l = -1.0f; sinp.tof_r = -1.0f; sinp.radar_m = -1.0f;
      sinp.basket_lx = -99.0f; sinp.net_lx = -1.0f;
      sinp.est_dth = 0.95f * sinp.dt;
      out = brain.step(sinp);
      if (out.phase == tb::kPhaseNeedOperatorPose) {
        halted_for_operator = true;
        check(out.v_cmd == 0.0f && out.w_cmd == 0.0f && out.roller_pwm == 0, "hard halt when operator pose needed");
      }
    }
    check(halted_for_operator, "enters kPhaseNeedOperatorPose on zero landmarks");
    check(brain.snapshot(12.0f).phase == tb::kPhaseNeedOperatorPose, "snapshot reports kPhaseNeedOperatorPose");

    // 18) Human operator confirms starting position -> unlocks robot cleanly at exact pose!
    brain.set_operator_pose(12.0f, -3.5f, 3.14159f);
    check(std::fabs(brain.ekf.x - 12.0f) < 1e-3f, "operator X applied");
    check(std::fabs(brain.ekf.y - (-3.5f)) < 1e-3f, "operator Y applied");
    check(brain.snapshot(12.1f).phase != tb::kPhaseNeedOperatorPose, "operator pose clears halt");
    check(brain.snapshot(12.1f).phase != tb::kPhaseLocalize, "operator pose skips re-localize");
  }

  std::printf("libtennisbot C++17 unit tests: ALL 18 PASSED (learned_xmax=%.2f, yleft=%.2f, max_loc_err=%.2fm/%.1fdeg)\n",
              brain.ekf.fence_xmax, brain.ekf.fence_yleft, max_loc_pos_err, max_loc_th_err * 180.0f / 3.14159265f);
  return 0;
}
