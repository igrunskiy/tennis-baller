#include <cassert>
#include <cmath>
#include <cstdio>

#include "ballboy/ballboy_brain.hpp"

static void test_net_ball_tracker_11_5m_and_velocity() {
  ballboy::NetBallTracker trk;
  // Track a ball 11.5 m away along the net (beyond WorldMap's 5.6 m cap!)
  for (int i = 0; i < 20; ++i) {
    const float t = i * 0.1f;
    ballboy::BallObs obs{1.2f, -5.2f, 11.5f};
    trk.update(t, &obs, 1);
  }
  const auto* settled = trk.best_settled_net_ball(2.0f);
  assert(settled != nullptr);
  assert(std::fabs(settled->wx - 1.2f) < 0.05f);
  assert(std::fabs(settled->wy - (-5.2f)) < 0.05f);
  assert(!trk.saw_fast_rally_ball(2.0f, 2.5f));

  // Now feed a fast rally ball moving at 8 m/s
  for (int i = 0; i < 5; ++i) {
    const float t = 2.1f + i * 0.1f;
    ballboy::BallObs obs{2.0f + i * 0.8f, 0.0f, 6.0f};
    trk.update(t, &obs, 1);
  }
  assert(trk.saw_fast_rally_ball(2.6f, 2.5f));
  std::printf("PASS: test_net_ball_tracker_11_5m_and_velocity\n");
}

static void test_first_serve_net_fault_and_modes() {
  ballboy::BallBoyBrain brain;
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -2.1f);

  ballboy::BallObs net_ball{0.8f, 2.0f, 3.9f};
  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.ball_count = 0;
  in.balls = &net_ball;
  in.n_balls = 1;

  // 1. Match Mode: ball sits motionless for 2.0 s -> MUST stay parked (3 Hz) & never interrupt 2nd serve!
  in.mode = ballboy::kModeMatchSafe;
  in.secs_since_racket_hit = 6.0f;
  ballboy::BallBoyOutput out{};
  for (int i = 0; i <= 20; ++i) {
    in.t = i * 0.1f;
    out = brain.step(in);
    assert(out.phase == ballboy::kBbParkedWatch);
    assert(out.v_cmd == 0.0f);
    assert(out.requested_vision_hz == ballboy::proto::kWatchVisionHz);
  }

  // Clicker double-tap (2) in Match Mode -> darts out immediately at 15 Hz!
  in.t = 2.1f;
  in.clicker_event = 2;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);
  assert(out.requested_vision_hz == ballboy::proto::kActiveVisionHz);
  assert(out.v_cmd > 0.0f);

  // 2. Practice Mode: racket hit 2.0 s ago (< 4.5 s silence) -> MUST stay parked!
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -2.1f);
  in.clicker_event = 0;
  in.mode = ballboy::kModePracticeAuto;
  in.secs_since_racket_hit = 2.0f;
  for (int i = 0; i <= 20; ++i) {
    in.t = i * 0.1f;
    out = brain.step(in);
    assert(out.phase == ballboy::kBbParkedWatch);
  }

  // Once silence reaches >= 4.5 s -> auto-darts out!
  in.t = 2.1f;
  in.secs_since_racket_hit = 4.6f;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);
  assert(out.requested_vision_hz == ballboy::proto::kActiveVisionHz);
  std::printf("PASS: test_first_serve_net_fault_and_modes\n");
}

static void test_mid_dart_abort_on_close_person() {
  ballboy::BallBoyBrain brain;
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -2.1f);

  ballboy::BallObs net_ball{0.8f, 2.0f, 3.9f};
  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.mode = ballboy::kModePracticeAuto;
  in.secs_since_racket_hit = 5.0f;
  in.balls = &net_ball;
  in.n_balls = 1;
  for (int i = 0; i <= 16; ++i) {
    in.t = i * 0.1f;
    brain.step(in);
  }
  assert(brain.phase == ballboy::kBbDartOut);

  // Person rushes within 1.5 m -> MUST abort dart, cut intake, and return to park!
  ballboy::PlayerObs rusher{1.0f, 3.0f, 0.0f, 1.5f, 1, 0, 1};
  in.t = 1.7f;
  in.players = &rusher;
  in.n_players = 1;
  const auto out = brain.step(in);
  assert(out.phase == ballboy::kBbReturnPark);
  assert(out.intake_pull == 0);
  std::printf("PASS: test_mid_dart_abort_on_close_person\n");
}

static void test_doubles_back_turned_partner_and_warm_hold() {
  ballboy::BallBoyBrain brain;
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);

  // Partner A at 3.0 m facing AWAY; Server B at 12.5 m facing ROBOT in own court!
  ballboy::PlayerObs players[2] = {
      {2.5f, 3.0f, 0.1f, 3.0f, /*facing=*/0, /*hand_raised=*/0, /*in_own_court=*/1},
      {12.5f, 0.0f, 0.0f, 12.5f, /*facing=*/1, /*hand_raised=*/0, /*in_own_court=*/1},
  };
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.mode = ballboy::kModeMatchSafe;
  in.ball_count = 3;
  in.clicker_event = 1;  // single toss
  in.players = players;
  in.n_players = 2;

  auto out = brain.step(in);
  // Already aimed within 1.5 deg (bearing 0.0 rad) -> goes straight to spinup/toss at baseline RPM!
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.target_rpm == ballboy::proto::kFlywheelBaselineRpm);
  assert(out.tilt_up == 1);
  assert(out.roll_mode == 0);
  assert(out.feed_seq == 1);

  // Confirm exit -> enters 5.0 s warm-hold keeping wheels spun up
  in.t = 1.2f;
  in.clicker_event = 0;
  in.ball_count = 2;
  in.last_feed_seq_ack = 1;
  in.exit_confirmed = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbWarmHold);
  assert(out.target_rpm == ballboy::proto::kFlywheelBaselineRpm);

  // 2nd click during warm hold -> increments feed_seq to 2 immediately!
  in.t = 2.5f;
  in.exit_confirmed = 0;
  in.clicker_event = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 2);

  // If ONLY back-turned partner exists -> refuses toss and stays parked!
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);
  in.t = 1.0f;
  in.ball_count = 2;
  in.clicker_event = 1;
  in.players = &players[0];
  in.n_players = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.target_rpm == 0);
  assert(out.feed_seq == 0);
  std::printf("PASS: test_doubles_back_turned_partner_and_warm_hold\n");
}

static void test_close_roll_fallback_and_limp_home() {
  ballboy::BallBoyBrain brain;
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);

  // Calling player at 4.2 m (< 5.0 m) facing robot -> flat 0 deg gentle roll @ 1,800 RPM!
  ballboy::PlayerObs close_player{4.5f, 3.0f, 0.0f, 4.2f, 1, 0, 1};
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.mode = ballboy::kModeMatchSafe;
  in.ball_count = 2;
  in.clicker_event = 1;
  in.players = &close_player;
  in.n_players = 1;

  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.roll_mode == 1);
  assert(out.tilt_up == 0);
  assert(out.target_rpm == ballboy::proto::kFlywheelRollRpm);

  // Limp-home 11.1 V active -> refuses tosses & returns to parked 0 RPM
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);
  in.limp_11v1 = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.target_rpm == 0);
  std::printf("PASS: test_close_roll_fallback_and_limp_home\n");
}

static void test_review_safety_fixes() {
  // 1. Adjacent-court sideline filter & 3 Hz fast-ball association (#7)
  ballboy::NetBallTracker trk;
  for (int i = 0; i < 20; ++i) {
    ballboy::BallObs adj{1.0f, 8.2f, 3.0f};  // outside |wy| <= 5.6 m doubles sideline
    trk.update(i * 0.1f, &adj, 1);
  }
  assert(trk.best_settled_net_ball(2.0f) == nullptr);

  // Fast ball at 3 Hz (dt = 0.33 s, moves 2.6 m per frame = 7.8 m/s) -> MUST trigger saw_fast_rally_ball!
  ballboy::BallObs f1{2.0f, 0.0f, 6.0f};
  ballboy::BallObs f2{4.6f, 0.0f, 7.0f};
  trk.update(3.00f, &f1, 1);
  trk.update(3.33f, &f2, 1);
  assert(trk.saw_fast_rally_ball(3.40f, 2.5f));

  // 2. Stale exit_confirmed from Shot #1 MUST NOT prematurely complete Shot #2 (#2),
  //    AND held hand_raised MUST NOT auto-fire Shot #2 without releasing hand first (#5)!
  ballboy::BallBoyBrain brain;
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  cfg.allow_visual_wave = true;  // Rev 6.4: visual wave is opt-in Practice-only
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);

  ballboy::PlayerObs waver{12.5f, 0.0f, 0.0f, 12.5f, 1, /*hand_raised=*/1, 1};
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.mode = ballboy::kModePracticeAuto;
  in.ball_count = 3;
  in.players = &waver;
  in.n_players = 1;

  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 1);

  // Shot #1 exits cleanly (last_feed_seq_ack == 1, exit_confirmed == 1) -> enters WarmHold
  in.t = 1.8f;
  in.ball_count = 2;
  in.last_feed_seq_ack = 1;
  in.exit_confirmed = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbWarmHold);

  // Next tick: player STILL has hand_raised == 1 -> MUST stay in WarmHold (NOT auto-fire Shot #2!)
  in.t = 1.9f;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbWarmHold);
  assert(out.feed_seq == 1);

  // Player clicks for Shot #2 while stale exit_confirmed==1 & last_feed_seq_ack==1 from Shot #1:
  // Shot #2 MUST stay in SpinupToss until last_feed_seq_ack == 2!
  in.t = 2.1f;
  in.clicker_event = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 2);

  in.t = 2.2f;
  in.clicker_event = 0;
  // Still stale ack=1, exit_confirmed=1 -> MUST stay in SpinupToss!
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);

  // Jam latched during SpinupToss (#6) -> MUST abort safely to ParkedWatch with 0 RPM!
  in.t = 2.4f;
  in.jam_latched = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.target_rpm == 0);
  std::printf("PASS: test_review_safety_fixes\n");
}

void test_net_parallel_sweep_stages_and_backs_out_cleanly() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);

  // Place robot near net (x = 0.20, y = 2.0) chasing a net ball at (0.15, 0.50):
  // MUST stage out toward x = 0.65 m (positive vx component) rather than scraping parallel along x = 0.15 m!
  brain.ekf.x = 0.20f;
  brain.ekf.y = 2.00f;
  brain.ekf.th = -1.57f;  // Facing -Y (parallel to net)
  brain.target_wx = 0.15f;
  brain.target_wy = 0.50f;
  brain.phase = ballboy::kBbDartOut;
  brain.dart_start_t = 0.0f;

  ballboy::BallBoyInput in{};
  in.t = 0.5f;
  in.dt = 0.05f;
  in.mode = ballboy::kModeMatchSafe;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);
  // Desired heading from (0.20, 2.00) to staging point (0.65, 0.50) has dx = +0.45 > 0 -> turns AWAY from net (w_cmd > 0)!
  assert(out.w_cmd > 0.1f);
  assert(out.intake_pull == 0);

  // After scooping right against the net (x = 0.18, facing net th = pi):
  // kBbReturnPark MUST back straight out (v_cmd < 0, w_cmd == 0) BEFORE spinning parallel!
  brain.ekf.x = 0.18f;
  brain.ekf.y = 0.50f;
  brain.ekf.th = 3.10f;
  brain.phase = ballboy::kBbReturnPark;
  in.t = 1.0f;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbReturnPark);
  assert(out.v_cmd < -0.20f);
  assert(std::fabs(out.w_cmd) < 1e-4f);
  std::printf("PASS: test_net_parallel_sweep_stages_and_backs_out_cleanly\n");
}

static void test_parked_feed_me_catch_speeds_and_rejection() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;

  // Head-on feeds at 0.5, 1.5, and 2.5 m/s MUST trigger parked catch (v=0, w=0, intake_pull=1, 1150 RPM).
  const float catch_speeds[3] = {0.5f, 1.5f, 2.5f};
  for (float spd : catch_speeds) {
    brain.reset(cfg);
    brain.set_park_pose(2.0f, 0.0f, 3.14159265f);  // Facing -X toward incoming ball at x < 2.0
    ballboy::BallBoyInput in{};
    in.dt = 0.1f;
    in.mode = ballboy::kModeMatchSafe;
    in.ball_count = 0;

    // Frame 0: ball 2.0 m ahead (x = 0.0)
    ballboy::BallObs b0{0.0f, 0.0f, 2.0f};
    in.t = 0.0f;
    in.balls = &b0;
    in.n_balls = 1;
    auto out = brain.step(in);
    assert(out.phase == ballboy::kBbParkedWatch);
    assert(out.intake_pull == 0);
    assert(out.target_rpm == 0);

    // Frame 1 (0.1 s later): ball moved +spd*0.1 m toward robot
    ballboy::BallObs b1{spd * 0.1f, 0.0f, 2.0f - spd * 0.1f};
    in.t = 0.1f;
    in.balls = &b1;
    out = brain.step(in);
    assert(out.phase == ballboy::kBbParkedWatch);
    assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f);
    assert(out.intake_pull == 1);
    assert(out.target_rpm == ballboy::proto::kFlywheelIntakeRpm);
    assert(out.tilt_up == 0);
  }

  // 4.0 m/s live shot straight at parked robot -> MUST be ignored (0 RPM, intake_pull=0)!
  brain.reset(cfg);
  brain.set_park_pose(2.0f, 0.0f, 3.14159265f);
  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.mode = ballboy::kModeMatchSafe;
  in.ball_count = 0;
  ballboy::BallObs f0{0.0f, 0.0f, 2.0f};
  ballboy::BallObs f1{0.4f, 0.0f, 1.6f};
  in.t = 0.0f;
  in.balls = &f0;
  in.n_balls = 1;
  auto out = brain.step(in);
  assert(out.intake_pull == 0 && out.target_rpm == 0);
  in.t = 0.1f;
  in.balls = &f1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.intake_pull == 0);
  assert(out.target_rpm == 0);
  std::printf("PASS: test_parked_feed_me_catch_speeds_and_rejection\n");
}

static void test_parked_catch_offcenter_and_safety_locks() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;

  // Off-center rolled feed (+55 mm and -55 mm projected lateral miss at 1.2 m/s) -> MUST catch!
  const float offsets[2] = {0.055f, -0.055f};
  for (float y_off : offsets) {
    brain.reset(cfg);
    brain.set_park_pose(2.0f, 0.0f, 3.14159265f);
    ballboy::BallBoyInput in{};
    in.dt = 0.1f;
    in.mode = ballboy::kModeMatchSafe;
    in.ball_count = 1;
    ballboy::BallObs b0{0.2f, y_off, 1.8f};
    ballboy::BallObs b1{0.32f, y_off, 1.68f};
    in.t = 0.0f;
    in.balls = &b0;
    in.n_balls = 1;
    brain.step(in);
    in.t = 0.1f;
    in.balls = &b1;
    auto out = brain.step(in);
    assert(out.phase == ballboy::kBbParkedWatch);
    assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f);
    assert(out.intake_pull == 1);
    assert(out.target_rpm == ballboy::proto::kFlywheelIntakeRpm);
  }

  // Player < 2.0 m away during 1.2 m/s feed -> hard-locked (0 RPM, intake_pull=0)!
  brain.reset(cfg);
  brain.set_park_pose(2.0f, 0.0f, 3.14159265f);
  ballboy::PlayerObs close_player{1.2f, 0.8f, 0.0f, 1.5f, 1, 0, 1};
  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.mode = ballboy::kModeMatchSafe;
  in.ball_count = 0;
  in.players = &close_player;
  in.n_players = 1;
  ballboy::BallObs b0{0.2f, 0.0f, 1.8f};
  ballboy::BallObs b1{0.32f, 0.0f, 1.68f};
  in.t = 0.0f;
  in.balls = &b0;
  in.n_balls = 1;
  brain.step(in);
  in.t = 0.1f;
  in.balls = &b1;
  auto out = brain.step(in);
  assert(out.intake_pull == 0 && out.target_rpm == 0);

  // Full tube (ball_count == 3) -> hard-locked (0 RPM)!
  brain.reset(cfg);
  brain.set_park_pose(2.0f, 0.0f, 3.14159265f);
  in.players = nullptr;
  in.n_players = 0;
  in.ball_count = 3;
  in.t = 0.0f;
  in.balls = &b0;
  brain.step(in);
  in.t = 0.1f;
  in.balls = &b1;
  out = brain.step(in);
  assert(out.intake_pull == 0 && out.target_rpm == 0);

  // Limp-home 11.1 V -> hard-locked (0 RPM)!
  brain.reset(cfg);
  brain.set_park_pose(2.0f, 0.0f, 3.14159265f);
  in.ball_count = 0;
  in.limp_11v1 = 1;
  in.t = 0.0f;
  in.balls = &b0;
  brain.step(in);
  in.t = 0.1f;
  in.balls = &b1;
  out = brain.step(in);
  assert(out.intake_pull == 0 && out.target_rpm == 0);

  // Timeout 2.0 s without capture -> cleanly returns to 0 RPM, intake_pull=0!
  brain.reset(cfg);
  brain.set_park_pose(2.0f, 0.0f, 3.14159265f);
  in.limp_11v1 = 0;
  in.ball_count = 0;
  in.t = 0.0f;
  in.balls = &b0;
  brain.step(in);
  in.t = 0.1f;
  in.balls = &b1;
  out = brain.step(in);
  assert(out.intake_pull == 1 && out.target_rpm == ballboy::proto::kFlywheelIntakeRpm);

  // No balls seen, advance past 2.0 s timeout (t = 2.1 s)
  in.balls = nullptr;
  in.n_balls = 0;
  in.t = 1.5f;
  out = brain.step(in);
  assert(out.intake_pull == 1 && out.target_rpm == ballboy::proto::kFlywheelIntakeRpm);
  in.t = 2.15f;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.intake_pull == 0 && out.target_rpm == 0);
  std::printf("PASS: test_parked_catch_offcenter_and_safety_locks\n");
}

static void test_slow_roll_lead_intercept_and_net_safety() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);

  // Start in kBbDartOut near net (x = 0.25, y = 2.00) chasing a ball creeping at 0.40 m/s along -Y at x = 0.12 m.
  brain.ekf.x = 0.25f;
  brain.ekf.y = 2.00f;
  brain.ekf.th = -1.57f;
  brain.target_wx = 0.12f;
  brain.target_wy = 1.00f;
  brain.phase = ballboy::kBbDartOut;
  brain.dart_start_t = 0.0f;

  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.mode = ballboy::kModeMatchSafe;

  // Frame 0: ball at (0.12, 1.00)
  ballboy::BallObs c0{0.12f, 1.00f, 1.0f};
  in.t = 0.1f;
  in.balls = &c0;
  in.n_balls = 1;
  brain.step(in);

  // Frame 1: ball crept to (0.12, 0.96) -> vy = -0.40 m/s -> lead by 0.35 s => target_wy = 0.96 - 0.14 = 0.82!
  ballboy::BallObs c1{0.12f, 0.96f, 1.04f};
  in.t = 0.2f;
  in.balls = &c1;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);
  assert(std::fabs(brain.target_wx - 0.12f) < 0.02f);
  assert(std::fabs(brain.target_wy - (0.96f - 0.40f * 0.35f)) < 0.02f);
  // Anti-net-snag: still stages out toward x = 0.65 m (turns away from net: w_cmd > 0) with intake off!
  assert(out.w_cmd > 0.1f);
  assert(out.intake_pull == 0);

  // Reverse pull-out still intact when nose is close to net (x < 0.55 m, facing net)
  brain.ekf.x = 0.18f;
  brain.ekf.y = 0.82f;
  brain.ekf.th = 3.10f;
  brain.phase = ballboy::kBbReturnPark;
  in.t = 0.5f;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbReturnPark);
  assert(out.v_cmd < -0.20f);
  assert(std::fabs(out.w_cmd) < 1e-4f);
  std::printf("PASS: test_slow_roll_lead_intercept_and_net_safety\n");
}

static void test_live_rally_12mps_false_trigger_rejection() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  brain.set_park_pose(2.0f, 0.0f, 3.14159265f);

  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.mode = ballboy::kModePracticeAuto;
  in.secs_since_racket_hit = 10.0f;  // Even if mic silence elapsed!
  in.ball_count = 0;

  // 12 m/s rally ball passing 0.4 m beside parked robot
  for (int i = 0; i < 4; ++i) {
    const float t = i * 0.1f;
    ballboy::BallObs rally{0.2f + i * 1.2f, 0.4f, 1.8f};
    in.t = t;
    in.balls = &rally;
    in.n_balls = 1;
    const auto out = brain.step(in);
    assert(out.phase == ballboy::kBbParkedWatch);
    assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f);
    assert(out.intake_pull == 0);
    assert(out.target_rpm == 0);
  }
  std::printf("PASS: test_live_rally_12mps_false_trigger_rejection\n");
}

static void test_net_rebound_moving_intercept_and_decel_lead() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  brain.set_park_pose(1.80f, 5.80f, -2.10f);

  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.mode = ballboy::kModePracticeAuto;
  in.secs_since_racket_hit = 5.0f;  // Acoustic silence met
  in.ball_count = 0;

  // Frame 0: ball rebounds off net at (0.25, 1.80)
  ballboy::BallObs r0{0.25f, 1.80f, 4.29f};
  in.t = 0.0f;
  in.balls = &r0;
  in.n_balls = 1;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);

  // Frame 1 (0.1 s later): ball rolled +0.075 m in +x -> vx = 0.75 m/s, x_stop ≈ 0.68 m (<= 3.20 m)
  ballboy::BallObs r1{0.325f, 1.80f, 4.26f};
  in.t = 0.1f;
  in.balls = &r1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);
  assert(out.requested_vision_hz == ballboy::proto::kActiveVisionHz);
  // Decel lead MUST aim AHEAD of current ball position (0.325 m), near 0.325 + 0.75^2 / (2*0.7848) ≈ 0.683 m!
  assert(brain.target_wx > 0.55f && brain.target_wx <= 0.75f);
  assert(std::fabs(brain.target_wy - 1.80f) < 0.02f);
  std::printf("PASS: test_net_rebound_moving_intercept_and_decel_lead\n");
}

static void test_net_rebound_rejects_fast_and_deep_balls() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;

  // 1. Fast rebound (vx = 2.80 m/s > 2.5 m/s live-rally lock) -> MUST stay parked!
  brain.reset(cfg);
  brain.set_park_pose(1.80f, 5.80f, -2.10f);
  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.mode = ballboy::kModePracticeAuto;
  in.secs_since_racket_hit = 6.0f;
  in.ball_count = 0;
  ballboy::BallObs f0{0.25f, 1.80f, 4.29f};
  ballboy::BallObs f1{0.53f, 1.80f, 4.20f};  // vx = 2.80 m/s
  in.t = 0.0f;
  in.balls = &f0;
  in.n_balls = 1;
  brain.step(in);
  in.t = 0.1f;
  in.balls = &f1;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f);
  assert(out.intake_pull == 0 && out.target_rpm == 0);

  // 2. Moderate rebound projected to roll deep past x = 3.20 m (vx = 1.90 m/s from x = 1.80 m -> x_stop ≈ 4.10 m)
  brain.reset(cfg);
  brain.set_park_pose(1.80f, 5.80f, -2.10f);
  ballboy::BallObs d0{1.80f, 1.80f, 4.00f};
  ballboy::BallObs d1{1.99f, 1.80f, 4.01f};  // vx = 1.90 m/s -> d_stop = 2.30 m -> x_stop = 4.29 m > 3.20 m
  in.t = 0.0f;
  in.balls = &d0;
  brain.step(in);
  in.t = 0.1f;
  in.balls = &d1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f);
  assert(out.intake_pull == 0 && out.target_rpm == 0);
  std::printf("PASS: test_net_rebound_rejects_fast_and_deep_balls\n");
}

static void test_rev64_match_mode_ignores_hand_wave() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  cfg.allow_visual_wave = true;  // Even if enabled, Match Mode MUST strictly ignore hand waves!
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);

  ballboy::PlayerObs waver{12.5f, 0.0f, 0.0f, 12.5f, 1, /*hand_raised=*/1, 1};
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.mode = ballboy::kModeMatchSafe;
  in.ball_count = 3;
  in.players = &waver;
  in.n_players = 1;

  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.target_rpm == 0);
  assert(out.feed_seq == 0);
  std::printf("PASS: test_rev64_match_mode_ignores_hand_wave\n");
}

static void test_rev64_remote_ball_toss_and_smart_auto_scoop() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);

  // 1. ball_count > 0 -> tosses 1 ball + TossWarn beacon/chirp
  ballboy::PlayerObs server{12.5f, 0.0f, 0.0f, 12.5f, 1, 0, 1};
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.mode = ballboy::kModeMatchSafe;
  in.ball_count = 2;
  in.remote_cmd = ballboy::kRemoteBall;
  in.players = &server;
  in.n_players = 1;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.beacon_state == ballboy::kBeaconTossWarn);
  assert(out.chirp_event == ballboy::kChirpTossWarn);
  assert(out.feed_seq == 1);

  // 2. ball_count == 0 + settled net ball visible -> smart auto-scoop (kBbDartOut)
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -2.1f);
  ballboy::BallObs net_ball{0.8f, 2.0f, 3.9f};
  in = ballboy::BallBoyInput{};
  in.dt = 0.1f;
  in.mode = ballboy::kModeMatchSafe;
  in.ball_count = 0;
  in.balls = &net_ball;
  in.n_balls = 1;
  for (int i = 0; i <= 16; ++i) {
    in.t = i * 0.1f;
    brain.step(in);
  }
  in.t = 1.7f;
  in.remote_cmd = ballboy::kRemoteBall;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);
  assert(out.beacon_state == ballboy::kBeaconScooping);
  assert(out.chirp_event == ballboy::kChirpDartStart);
  std::printf("PASS: test_rev64_remote_ball_toss_and_smart_auto_scoop\n");
}

static void test_rev64_remote_clear_or_cancel() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -2.1f);

  ballboy::BallObs net_ball{0.8f, 2.0f, 3.9f};
  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.mode = ballboy::kModeMatchSafe;
  in.ball_count = 0;
  in.balls = &net_ball;
  in.n_balls = 1;
  for (int i = 0; i <= 16; ++i) {
    in.t = i * 0.1f;
    brain.step(in);
  }
  // Parked -> darts out
  in.t = 1.7f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);

  // Mid-dart -> instant cancel back to kBbReturnPark, 0 RPM, Stop chirp
  in.t = 1.8f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbReturnPark);
  assert(out.target_rpm == 0);
  assert(out.intake_pull == 0);
  assert(out.chirp_event == ballboy::kChirpStop);

  // Mid-spinup -> instant cancel back to kBbReturnPark, 0 RPM
  brain.phase = ballboy::kBbSpinupToss;
  brain.active_toss_rpm = 6500;
  in.t = 2.0f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbReturnPark);
  assert(out.target_rpm == 0);
  assert(out.tilt_up == 0);
  assert(out.chirp_event == ballboy::kChirpStop);
  std::printf("PASS: test_rev64_remote_clear_or_cancel\n");
}

static void test_rev64_remote_freeze_and_jam_beacon() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -2.1f);

  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.mode = ballboy::kModeMatchSafe;
  in.ball_count = 2;
  in.remote_cmd = ballboy::kRemoteFreezeToggle;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbPaused);
  assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f);
  assert(out.target_rpm == 0 && out.tilt_up == 0);
  assert(out.beacon_state == ballboy::kBeaconPaused);
  assert(out.chirp_event == ballboy::kChirpStop);

  // kRemoteBall while paused MUST be safely ignored
  in.t = 1.1f;
  in.remote_cmd = ballboy::kRemoteBall;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbPaused);
  assert(out.target_rpm == 0);

  // Unfreeze and assert Jam beacon when jam_latched == 1
  in.t = 1.2f;
  in.remote_cmd = ballboy::kRemoteFreezeToggle;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);

  in.t = 1.3f;
  in.remote_cmd = ballboy::kRemoteBall;
  in.jam_latched = 1;
  out = brain.step(in);
  assert(out.beacon_state == ballboy::kBeaconJam);
  assert(out.chirp_event == ballboy::kChirpBlocked);
  std::printf("PASS: test_rev64_remote_freeze_and_jam_beacon\n");
}

int main() {
  test_net_ball_tracker_11_5m_and_velocity();
  test_first_serve_net_fault_and_modes();
  test_mid_dart_abort_on_close_person();
  test_doubles_back_turned_partner_and_warm_hold();
  test_close_roll_fallback_and_limp_home();
  test_review_safety_fixes();
  test_net_parallel_sweep_stages_and_backs_out_cleanly();
  test_parked_feed_me_catch_speeds_and_rejection();
  test_parked_catch_offcenter_and_safety_locks();
  test_slow_roll_lead_intercept_and_net_safety();
  test_live_rally_12mps_false_trigger_rejection();
  test_net_rebound_moving_intercept_and_decel_lead();
  test_net_rebound_rejects_fast_and_deep_balls();
  test_rev64_match_mode_ignores_hand_wave();
  test_rev64_remote_ball_toss_and_smart_auto_scoop();
  test_rev64_remote_clear_or_cancel();
  test_rev64_remote_freeze_and_jam_beacon();
  std::printf("ALL 17 BALLBOY BRAIN TESTS PASSED!\n");
  return 0;
}
