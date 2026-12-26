#include <cassert>
#include <cmath>
#include <cstdio>

#include "ballboy/ballboy_brain.hpp"

extern "C" void bb_abi_sizes(size_t* cfg_sz, size_t* in_sz, size_t* out_sz);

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

static void test_explicit_remote_dart_only() {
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

  // Ball sits motionless for 2.0 s with no remote command -> MUST stay parked (3 Hz)!
  ballboy::BallBoyOutput out{};
  for (int i = 0; i <= 20; ++i) {
    in.t = i * 0.1f;
    out = brain.step(in);
    assert(out.phase == ballboy::kBbParkedWatch);
    assert(out.v_cmd == 0.0f);
    assert(out.requested_vision_hz == ballboy::proto::kWatchVisionHz);
  }

  // Explicit kRemoteClearOrCancel darts out immediately at 15 Hz!
  in.t = 2.1f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);
  assert(out.requested_vision_hz == ballboy::proto::kActiveVisionHz);
  assert(out.v_cmd > 0.0f);
  std::printf("PASS: test_explicit_remote_dart_only\n");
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
  in.balls = &net_ball;
  in.n_balls = 1;
  for (int i = 0; i <= 16; ++i) {
    in.t = i * 0.1f;
    brain.step(in);
  }
  in.t = 1.65f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  brain.step(in);
  assert(brain.phase == ballboy::kBbDartOut);

  // Person rushes within 1.5 m -> MUST abort dart, cut intake, and return to park!
  ballboy::PlayerObs rusher{1.0f, 3.0f, 0.0f, 1.5f, 1, 1};
  in.t = 1.7f;
  in.remote_cmd = ballboy::kRemoteNone;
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
      {2.5f, 3.0f, 0.1f, 3.0f, /*facing=*/0, /*in_own_court=*/1},
      {12.5f, 0.0f, 0.0f, 12.5f, /*facing=*/1, /*in_own_court=*/1},
  };
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.ball_count = 3;
  in.remote_cmd = ballboy::kRemoteBall;
  in.players = players;
  in.n_players = 2;

  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.target_rpm == ballboy::proto::kFlywheelBaselineRpm);
  assert(out.tilt_up == 1);
  assert(out.roll_mode == 0);
  assert(out.feed_seq == 1);

  // Confirm exit -> enters 5.0 s warm-hold keeping wheels spun up
  in.t = 1.2f;
  in.remote_cmd = ballboy::kRemoteNone;
  in.ball_count = 2;
  in.last_feed_seq_ack = 1;
  in.exit_confirmed = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbWarmHold);
  assert(out.target_rpm == ballboy::proto::kFlywheelBaselineRpm);

  // 2nd press during warm hold -> increments feed_seq to 2 immediately!
  in.t = 2.5f;
  in.exit_confirmed = 0;
  in.remote_cmd = ballboy::kRemoteBall;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 2);

  // If ONLY back-turned partner exists -> refuses toss and stays parked!
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);
  in.t = 1.0f;
  in.ball_count = 2;
  in.remote_cmd = ballboy::kRemoteBall;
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
  ballboy::PlayerObs close_player{4.5f, 3.0f, 0.0f, 4.2f, 1, 1};
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.ball_count = 2;
  in.remote_cmd = ballboy::kRemoteBall;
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
  //    and jam latches abort safely to ParkedWatch (#6).
  ballboy::BallBoyBrain brain;
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);

  ballboy::PlayerObs server{12.5f, 0.0f, 0.0f, 12.5f, 1, 1};
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.ball_count = 3;
  in.remote_cmd = ballboy::kRemoteBall;
  in.players = &server;
  in.n_players = 1;

  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 1);

  // Shot #1 exits cleanly (last_feed_seq_ack == 1, exit_confirmed == 1) -> enters WarmHold
  in.t = 1.8f;
  in.remote_cmd = ballboy::kRemoteNone;
  in.ball_count = 2;
  in.last_feed_seq_ack = 1;
  in.exit_confirmed = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbWarmHold);

  // Next tick without remote press -> MUST stay in WarmHold
  in.t = 1.9f;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbWarmHold);
  assert(out.feed_seq == 1);

  // Player presses kRemoteBall for Shot #2 while stale exit_confirmed==1 & ack==1 from Shot #1:
  in.t = 2.1f;
  in.remote_cmd = ballboy::kRemoteBall;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 2);

  in.t = 2.2f;
  in.remote_cmd = ballboy::kRemoteNone;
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

static void test_net_parallel_sweep_stages_and_backs_out_cleanly() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);

  brain.ekf.x = 0.20f;
  brain.ekf.y = 2.00f;
  brain.ekf.th = -1.57f;
  brain.target_wx = 0.15f;
  brain.target_wy = 0.50f;
  brain.phase = ballboy::kBbDartOut;
  brain.dart_start_t = 0.0f;

  ballboy::BallBoyInput in{};
  in.t = 0.5f;
  in.dt = 0.05f;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);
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

  const float catch_speeds[3] = {0.5f, 1.5f, 2.5f};
  for (float spd : catch_speeds) {
    brain.reset(cfg);
    brain.set_park_pose(2.0f, 0.0f, 3.14159265f);
    ballboy::BallBoyInput in{};
    in.dt = 0.1f;
    in.ball_count = 0;

    ballboy::BallObs b0{0.0f, 0.0f, 2.0f};
    in.t = 0.0f;
    in.balls = &b0;
    in.n_balls = 1;
    auto out = brain.step(in);
    assert(out.phase == ballboy::kBbParkedWatch);
    assert(out.intake_pull == 0 && out.target_rpm == 0);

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
  assert(out.intake_pull == 0 && out.target_rpm == 0);
  std::printf("PASS: test_parked_feed_me_catch_speeds_and_rejection\n");
}

static void test_parked_catch_offcenter_and_safety_locks() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;

  const float offsets[2] = {0.055f, -0.055f};
  for (float y_off : offsets) {
    brain.reset(cfg);
    brain.set_park_pose(2.0f, 0.0f, 3.14159265f);
    ballboy::BallBoyInput in{};
    in.dt = 0.1f;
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

  // Player < 2.0 m away -> hard-locked (0 RPM, intake_pull=0)
  brain.reset(cfg);
  brain.set_park_pose(2.0f, 0.0f, 3.14159265f);
  ballboy::PlayerObs close_player{1.2f, 0.8f, 0.0f, 1.5f, 1, 1};
  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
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

  // Full tube (ball_count == 3) -> hard-locked (0 RPM)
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

  // Limp-home 11.1 V -> hard-locked (0 RPM)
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

  // Timeout 2.0 s without capture -> cleanly returns to 0 RPM, intake_pull=0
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

  brain.ekf.x = 0.25f;
  brain.ekf.y = 2.00f;
  brain.ekf.th = -1.57f;
  brain.target_wx = 0.12f;
  brain.target_wy = 1.00f;
  brain.phase = ballboy::kBbDartOut;
  brain.dart_start_t = 0.0f;

  ballboy::BallBoyInput in{};
  in.dt = 0.1f;

  ballboy::BallObs c0{0.12f, 1.00f, 1.0f};
  in.t = 0.1f;
  in.balls = &c0;
  in.n_balls = 1;
  brain.step(in);

  ballboy::BallObs c1{0.12f, 0.96f, 1.04f};
  in.t = 0.2f;
  in.balls = &c1;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);
  assert(std::fabs(brain.target_wx - 0.12f) < 0.02f);
  assert(std::fabs(brain.target_wy - (0.96f - 0.40f * 0.35f)) < 0.02f);
  assert(out.w_cmd > 0.1f);
  assert(out.intake_pull == 0);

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
  in.ball_count = 0;

  for (int i = 0; i < 4; ++i) {
    const float t = i * 0.1f;
    ballboy::BallObs rally{0.2f + i * 1.2f, 0.4f, 1.8f};
    in.t = t;
    in.balls = &rally;
    in.n_balls = 1;
    const auto out = brain.step(in);
    assert(out.phase == ballboy::kBbParkedWatch);
    assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f);
    assert(out.intake_pull == 0 && out.target_rpm == 0);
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
  in.ball_count = 0;

  ballboy::BallObs r0{0.25f, 1.80f, 4.29f};
  in.t = 0.0f;
  in.balls = &r0;
  in.n_balls = 1;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);

  // Triggered explicitly via kRemoteClearOrCancel
  ballboy::BallObs r1{0.325f, 1.80f, 4.26f};
  in.t = 0.1f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  in.balls = &r1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbDartOut);
  assert(out.requested_vision_hz == ballboy::proto::kActiveVisionHz);
  assert(brain.target_wx > 0.70f && brain.target_wx <= 0.88f);
  assert(std::fabs(brain.target_wy - 1.80f) < 0.02f);
  std::printf("PASS: test_net_rebound_moving_intercept_and_decel_lead\n");
}

static void test_net_rebound_rejects_fast_and_deep_balls() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;

  // 1. Fast rebound (vx = 2.80 m/s) -> safely ignored even on kRemoteClearOrCancel!
  brain.reset(cfg);
  brain.set_park_pose(1.80f, 5.80f, -2.10f);
  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.ball_count = 0;
  ballboy::BallObs f0{0.25f, 1.80f, 4.29f};
  ballboy::BallObs f1{0.53f, 1.80f, 4.20f};
  in.t = 0.0f;
  in.balls = &f0;
  in.n_balls = 1;
  brain.step(in);
  in.t = 0.1f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  in.balls = &f1;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f);
  assert(out.intake_pull == 0 && out.target_rpm == 0);

  // 2. Deep rebound projected past x = 3.20 m -> safely ignored!
  brain.reset(cfg);
  brain.set_park_pose(1.80f, 5.80f, -2.10f);
  ballboy::BallObs d0{1.80f, 1.80f, 4.00f};
  ballboy::BallObs d1{1.99f, 1.80f, 4.01f};
  in.t = 0.0f;
  in.remote_cmd = ballboy::kRemoteNone;
  in.balls = &d0;
  brain.step(in);
  in.t = 0.1f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  in.balls = &d1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f);
  assert(out.intake_pull == 0 && out.target_rpm == 0);
  std::printf("PASS: test_net_rebound_rejects_fast_and_deep_balls\n");
}

static void test_remote_ball_toss_smart_scoop_cancel_freeze() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);

  // 1. kRemoteBall with ball_count > 0 -> tosses 1 ball
  ballboy::PlayerObs server{12.5f, 0.0f, 0.0f, 12.5f, 1, 1};
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.ball_count = 2;
  in.remote_cmd = ballboy::kRemoteBall;
  in.players = &server;
  in.n_players = 1;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 1);

  // 2. kRemoteBall with ball_count == 0 + settled net ball -> smart auto-scoop
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -2.1f);
  ballboy::BallObs net_ball{0.8f, 2.0f, 3.9f};
  in = ballboy::BallBoyInput{};
  in.dt = 0.1f;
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

  // 3. kRemoteClearOrCancel mid-dart -> instant cancel to kBbReturnPark
  in.t = 1.8f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbReturnPark);
  assert(out.target_rpm == 0 && out.intake_pull == 0);

  // 4. kRemoteClearOrCancel mid-spinup -> instant cancel to kBbReturnPark
  brain.phase = ballboy::kBbSpinupToss;
  brain.active_toss_rpm = 6500;
  in.t = 2.0f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbReturnPark);
  assert(out.target_rpm == 0 && out.tilt_up == 0);

  // 5. kRemoteFreezeToggle -> instant halt into kBbPaused, ignores kRemoteBall
  in.t = 2.1f;
  in.remote_cmd = ballboy::kRemoteFreezeToggle;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbPaused);
  assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f && out.target_rpm == 0 && out.tilt_up == 0);

  in.t = 2.2f;
  in.remote_cmd = ballboy::kRemoteBall;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbPaused && out.target_rpm == 0);

  in.t = 2.3f;
  in.remote_cmd = ballboy::kRemoteFreezeToggle;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  std::printf("PASS: test_remote_ball_toss_smart_scoop_cancel_freeze\n");
}

static void test_adversarial_nan_inf_and_wrap_pi() {
  const float nan_v = std::nanf("");
  const float pinf = HUGE_VALF;
  const float ninf = -HUGE_VALF;

  assert(ballboy::wrap_pi(nan_v) == 0.0f);
  assert(ballboy::wrap_pi(pinf) == 0.0f);
  assert(ballboy::wrap_pi(ninf) == 0.0f);
  const float w_huge = ballboy::wrap_pi(1e9f);
  assert(std::isfinite(w_huge) && std::fabs(w_huge) <= 3.1415927f + 1e-4f);

  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  cfg.park_x = nan_v;
  cfg.cruise_v_mps = pinf;
  cfg.dart_timeout_s = ninf;
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  assert(std::isfinite(brain.cfg.park_x) && std::isfinite(brain.cfg.cruise_v_mps));
  assert(brain.cfg.dart_timeout_s >= 10.0f);

  brain.set_park_pose(nan_v, pinf, ninf);
  assert(std::isfinite(brain.ekf.x) && std::isfinite(brain.ekf.y) && std::isfinite(brain.ekf.th));

  ballboy::BallObs bad_balls[3] = {
      {nan_v, 1.0f, 3.0f},
      {1.0f, pinf, 3.0f},
      {1.0f, 1.0f, ninf},
  };
  ballboy::PlayerObs bad_players[2] = {
      {nan_v, 0.0f, nan_v, nan_v, 1, 1},
      {5.0f, 0.0f, pinf, pinf, 1, 1},
  };
  ballboy::BallBoyInput in{};
  in.t = nan_v;
  in.dt = pinf;
  in.dv = nan_v;
  in.dth = ninf;
  in.ball_count = 2;
  in.remote_cmd = ballboy::kRemoteBall;
  in.balls = bad_balls;
  in.n_balls = 3;
  in.players = bad_players;
  in.n_players = 2;

  auto out = brain.step(in);
  assert(std::isfinite(out.v_cmd) && std::isfinite(out.w_cmd));
  assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f && out.target_rpm == 0);

  in.t = 1.0f;
  out = brain.step(in);
  assert(std::isfinite(out.v_cmd) && std::isfinite(out.w_cmd));
  assert(std::isfinite(brain.ekf.x) && std::isfinite(brain.ekf.y) && std::isfinite(brain.ekf.th));
  assert(out.phase == ballboy::kBbParkedWatch && out.target_rpm == 0);
  std::printf("PASS: test_adversarial_nan_inf_and_wrap_pi\n");
}

static void test_adversarial_nullptr_with_nonzero_counts() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);

  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.ball_count = 2;
  in.remote_cmd = ballboy::kRemoteBall;
  in.balls = nullptr;
  in.n_balls = 12;
  in.players = nullptr;
  in.n_players = 7;

  const auto out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.v_cmd == 0.0f && out.w_cmd == 0.0f && out.target_rpm == 0);
  std::printf("PASS: test_adversarial_nullptr_with_nonzero_counts\n");
}

static void test_adversarial_aim_player_from_pm_90_deg() {
  const float bearings[2] = {1.5707963f, -1.5707963f};
  for (float start_bearing : bearings) {
    ballboy::BallBoyConfig cfg{};
    ballboy::default_config(&cfg);
    ballboy::BallBoyBrain brain;
    brain.reset(cfg);
    brain.set_park_pose(1.8f, 5.8f, -1.5f);

    float bearing = start_bearing;
    ballboy::BallBoyInput in{};
    in.dt = 0.05f;
    in.ball_count = 2;

    bool entered_aim = false;
    bool reached_spinup = false;
    for (int step = 0; step < 60; ++step) {
      in.t = step * in.dt;
      in.remote_cmd = (step == 0) ? ballboy::kRemoteBall : ballboy::kRemoteNone;
      ballboy::PlayerObs target{11.5f, 0.0f, bearing, 11.5f, 1, 1};
      in.players = &target;
      in.n_players = 1;
      const auto out = brain.step(in);
      if (step == 0) {
        assert(out.phase == ballboy::kBbAimPlayer);
        assert(out.target_rpm == 0);
        entered_aim = true;
      } else if (out.phase == ballboy::kBbAimPlayer) {
        assert((bearing > 0.0f && out.w_cmd > 0.0f) || (bearing < 0.0f && out.w_cmd < 0.0f));
        assert(std::fabs(out.w_cmd) <= cfg.max_w_radps + 1e-4f);
        bearing = ballboy::wrap_pi(bearing - out.w_cmd * in.dt);
        in.dth = out.w_cmd * in.dt;
      } else if (out.phase == ballboy::kBbSpinupToss) {
        assert(std::fabs(bearing) <= ballboy::proto::kAimToleranceDeg * 3.14159265f / 180.0f + 1e-4f);
        assert(out.feed_seq == 1);
        assert(out.target_rpm > 0);
        reached_spinup = true;
        break;
      }
    }
    assert(entered_aim && reached_spinup);
  }
  std::printf("PASS: test_adversarial_aim_player_from_pm_90_deg\n");
}

static void test_adversarial_off_court_bystander_abort_and_catch_lock() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -2.1f);

  ballboy::BallObs net_ball{0.8f, 2.0f, 3.9f};
  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.balls = &net_ball;
  in.n_balls = 1;
  for (int i = 0; i <= 16; ++i) {
    in.t = i * 0.1f;
    brain.step(in);
  }
  in.t = 1.65f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  brain.step(in);
  assert(brain.phase == ballboy::kBbDartOut);

  ballboy::PlayerObs apron_bystander{2.0f, 6.9f, 0.2f, 1.4f, 0, /*in_own_court=*/0};
  in.t = 1.7f;
  in.remote_cmd = ballboy::kRemoteNone;
  in.players = &apron_bystander;
  in.n_players = 1;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbReturnPark);
  assert(out.intake_pull == 0);

  brain.reset(cfg);
  brain.set_park_pose(2.0f, 0.0f, 3.14159265f);
  in = ballboy::BallBoyInput{};
  in.dt = 0.1f;
  in.ball_count = 0;
  in.players = &apron_bystander;
  in.n_players = 1;
  ballboy::BallObs b0{0.2f, 0.0f, 1.8f};
  ballboy::BallObs b1{0.32f, 0.0f, 1.68f};
  in.t = 0.0f;
  in.balls = &b0;
  in.n_balls = 1;
  brain.step(in);
  in.t = 0.1f;
  in.balls = &b1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.intake_pull == 0 && out.target_rpm == 0);
  std::printf("PASS: test_adversarial_off_court_bystander_abort_and_catch_lock\n");
}

static void test_adversarial_feed_seq_255_wrap() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);
  brain.feed_seq = 255;

  ballboy::PlayerObs server{12.5f, 0.0f, 0.0f, 12.5f, 1, 1};
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.ball_count = 3;
  in.remote_cmd = ballboy::kRemoteBall;
  in.players = &server;
  in.n_players = 1;

  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 0);

  in.t = 1.2f;
  in.remote_cmd = ballboy::kRemoteNone;
  in.exit_confirmed = 1;
  in.last_feed_seq_ack = 255;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);

  in.t = 1.4f;
  in.ball_count = 2;
  in.last_feed_seq_ack = 0;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbWarmHold);

  in.t = 2.0f;
  in.exit_confirmed = 0;
  in.remote_cmd = ballboy::kRemoteBall;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 1);
  std::printf("PASS: test_adversarial_feed_seq_255_wrap\n");
}

static void test_adversarial_gt16_noisy_tracks() {
  ballboy::NetBallTracker trk;
  for (int f = 0; f < 22; ++f) {
    const float t = f * 0.1f;
    ballboy::BallObs obs[23]{};
    for (int k = 0; k < 22; ++k) {
      obs[k] = ballboy::BallObs{5.0f + 0.35f * static_cast<float>(k),
                                -4.0f + 0.3f * static_cast<float>((k + f) % 10),
                                7.5f};
    }
    obs[22] = ballboy::BallObs{0.85f, 1.40f, 4.5f};
    trk.update(t, obs, 23);
  }
  const auto* settled = trk.best_settled_net_ball(2.1f);
  assert(settled != nullptr);
  assert(std::fabs(settled->wx - 0.85f) < 0.05f);
  assert(std::fabs(settled->wy - 1.40f) < 0.05f);
  std::printf("PASS: test_adversarial_gt16_noisy_tracks\n");
}

static void test_adversarial_far_net_y_minus_5_2_reachability() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  assert(std::fabs(cfg.cruise_v_mps - 2.20f) < 1e-4f);
  assert(cfg.dart_timeout_s >= 10.0f);

  ballboy::BallBoyBrain brain;
  brain.reset(cfg);

  const float bx = 0.35f;
  const float by = -5.20f;
  const float dt = 0.05f;
  float rx = cfg.park_x;
  float ry = cfg.park_y;
  float rth = cfg.park_th;
  uint8_t balls = 0;

  ballboy::BallBoyInput in{};
  in.dt = dt;

  bool entered_dart = false;
  bool entered_scoop = false;
  bool captured = false;
  bool returned_park = false;
  float dart_start = -1.0f;
  float scoop_t = -1.0f;

  for (int step = 0; step < 500; ++step) {
    const float t = step * dt;
    in.t = t;
    in.ball_count = balls;
    // Trigger dart explicitly via kRemoteClearOrCancel once ball has settled (1.6 s)
    in.remote_cmd = (!entered_dart && t >= 1.6f) ? ballboy::kRemoteClearOrCancel
                                                 : ballboy::kRemoteNone;
    ballboy::BallObs b{bx, by, std::hypot(bx - rx, by - ry)};
    if (!captured) {
      in.balls = &b;
      in.n_balls = 1;
    } else {
      in.balls = nullptr;
      in.n_balls = 0;
    }
    const auto out = brain.step(in);
    const float dv = out.v_cmd * dt;
    const float dth = out.w_cmd * dt;
    rth = ballboy::wrap_pi(rth + dth);
    rx += dv * std::cos(rth);
    ry += dv * std::sin(rth);
    in.dv = dv;
    in.dth = dth;

    if (!entered_dart && out.phase == ballboy::kBbDartOut) {
      entered_dart = true;
      dart_start = t;
    }
    if (out.phase == ballboy::kBbScoopNet && !entered_scoop) {
      entered_scoop = true;
      scoop_t = t;
    }
    if (!captured && out.intake_pull == 1 && std::hypot(bx - rx, by - ry) <= 0.18f) {
      captured = true;
      balls = 1;
    }
    if (captured && out.phase == ballboy::kBbParkedWatch) {
      returned_park = true;
      break;
    }
  }
  assert(entered_dart);
  assert(entered_scoop);
  assert((scoop_t - dart_start) < cfg.dart_timeout_s);
  assert(captured);
  assert(returned_park);
  std::printf("PASS: test_adversarial_far_net_y_minus_5_2_reachability (dart=%.2fs)\n",
              scoop_t - dart_start);
}

static void test_abi_sizes_export() {
  size_t cfg_sz = 0, in_sz = 0, out_sz = 0;
  bb_abi_sizes(&cfg_sz, &in_sz, &out_sz);
  assert(cfg_sz == sizeof(ballboy::BallBoyConfig));
  assert(in_sz == sizeof(ballboy::BallBoyInput));
  assert(out_sz == sizeof(ballboy::BallBoyOutput));
  std::printf("PASS: test_abi_sizes_export (cfg=%zu in=%zu out=%zu)\n", cfg_sz, in_sz, out_sz);
}

static void test_adversarial_bystander_muzzle_fire_block_and_abort() {
  ballboy::BallBoyConfig cfg{};
  ballboy::default_config(&cfg);
  ballboy::BallBoyBrain brain;
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);

  ballboy::PlayerObs server_aligned{12.5f, 0.0f, 0.0f, 12.5f, 1, 1};
  ballboy::PlayerObs server_offset{12.5f, 0.0f, 0.8f, 12.5f, 1, 1};
  ballboy::PlayerObs bystander{2.0f, 6.8f, 0.0f, 1.0f, 0, /*in_own_court=*/0};
  ballboy::PlayerObs both_aligned[2] = {server_aligned, bystander};
  ballboy::PlayerObs both_offset[2] = {server_offset, bystander};

  // 1. Toss entry REFUSED from kBbParkedWatch when apron bystander is 1.0 m away!
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
  in.ball_count = 3;
  in.remote_cmd = ballboy::kRemoteBall;
  in.players = both_aligned;
  in.n_players = 2;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.target_rpm == 0 && out.tilt_up == 0 && out.feed_seq == 0);

  // 2. Mid-kBbAimPlayer ABORT when apron bystander walks to 1.0 m!
  in.t = 1.2f;
  in.players = &server_offset;
  in.n_players = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbAimPlayer);
  in.t = 1.3f;
  in.remote_cmd = ballboy::kRemoteNone;
  in.players = both_offset;
  in.n_players = 2;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.w_cmd == 0.0f && out.target_rpm == 0 && out.tilt_up == 0);

  // 3. Mid-kBbSpinupToss ABORT when apron bystander walks to 1.0 m!
  in.t = 2.0f;
  in.remote_cmd = ballboy::kRemoteBall;
  in.players = &server_aligned;
  in.n_players = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.target_rpm == ballboy::proto::kFlywheelBaselineRpm);
  assert(out.tilt_up == 1 && out.feed_seq == 1);

  in.t = 2.1f;
  in.remote_cmd = ballboy::kRemoteNone;
  in.players = both_aligned;
  in.n_players = 2;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.target_rpm == 0 && out.tilt_up == 0);

  // 4. Mid-kBbWarmHold ABORT (even while kRemoteBall is pressed!)
  in.t = 3.0f;
  in.remote_cmd = ballboy::kRemoteBall;
  in.players = &server_aligned;
  in.n_players = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss && out.feed_seq == 2);

  in.t = 3.2f;
  in.remote_cmd = ballboy::kRemoteNone;
  in.ball_count = 2;
  in.exit_confirmed = 1;
  in.last_feed_seq_ack = 2;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbWarmHold);
  assert(out.target_rpm == ballboy::proto::kFlywheelBaselineRpm);

  in.t = 3.3f;
  in.exit_confirmed = 0;
  in.remote_cmd = ballboy::kRemoteBall;
  in.players = both_aligned;
  in.n_players = 2;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.target_rpm == 0 && out.tilt_up == 0 && out.feed_seq == 2);
  std::printf("PASS: test_adversarial_bystander_muzzle_fire_block_and_abort\n");
}

static void test_multi_ball_close_net_cluster_plus_rebound_no_merge() {
  ballboy::NetBallTracker tracker;
  tracker.reset();

  // Two stationary balls sitting only 0.35 m apart near the net (< 1.10 m assoc gate!)
  // PLUS a slow rolling rebound passing nearby -> must NEVER merge, ping-pong, or trigger fast-rally lock!
  for (int i = 0; i < 30; ++i) {
    const float t = i * 0.1f;
    ballboy::BallObs obs[3] = {
        {0.25f, 2.50f, 3.60f},
        {0.30f, 2.85f, 3.30f},
        {0.30f + 0.09f * i, 3.25f, 3.10f},  // rolling slowly at 0.90 m/s
    };
    tracker.update(t, obs, 3);
  }
  assert(!tracker.saw_fast_rally_ball(2.9f, 2.0f));
  const auto* settled = tracker.best_settled_net_ball(2.9f);
  assert(settled != nullptr);
  assert(settled->wx >= 0.20f && settled->wx <= 0.35f);
  std::printf("PASS: test_multi_ball_close_net_cluster_plus_rebound_no_merge\n");
}

static void test_pilot1c_2ball_config_and_open_loop_toss_timing() {
  ballboy::BallBoyConfig cfg{};
  ballboy::pilot1c_config(&cfg);
  assert(cfg.magazine_capacity == 2);

  ballboy::BallBoyBrain brain;
  brain.reset(cfg);

  // 1. With 2 balls loaded (full Pilot #1C magazine), Clear/Scoop & Parked Catch MUST NOT pull a 3rd ball!
  ballboy::BallObs net_ball{0.25f, 1.50f, 4.60f};
  ballboy::BallBoyInput in{};
  in.dt = 0.1f;
  in.ball_count = 2;
  in.balls = &net_ball;
  in.n_balls = 1;
  for (int i = 0; i < 6; ++i) {
    in.t = i * 0.1f;
    brain.step(in);
  }
  in.t = 0.6f;
  in.remote_cmd = ballboy::kRemoteClearOrCancel;
  auto out = brain.step(in);
  assert(out.phase == ballboy::kBbParkedWatch);
  assert(out.intake_pull == 0);

  // 2. Shot #1 in Pilot #1C open-loop timing: kMinArmMs (0.70 s) + 0.46 s synthetic exit = 1.16 s (< 3.5 s timeout!)
  ballboy::PlayerObs baseline_player{11.5f, 0.0f, 0.0f, 12.6f, 1, 1};
  in.balls = nullptr;
  in.n_balls = 0;
  in.players = &baseline_player;
  in.n_players = 1;
  in.t = 1.0f;
  in.remote_cmd = ballboy::kRemoteBall;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 1);
  assert(out.tilt_up == 1);

  // Still spinning/kicking at t = 2.00 s (1.00 s elapsed) -> stays in kBbSpinupToss
  in.t = 2.00f;
  in.remote_cmd = ballboy::kRemoteNone;
  in.actual_rpm = 6500;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);

  // Synthetic ExitOk arrives at t = 2.16 s (1.16 s elapsed) -> transitions to kBbWarmHold!
  in.t = 2.16f;
  in.ball_count = 1;
  in.exit_confirmed = 1;
  in.last_feed_seq_ack = 1;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbWarmHold);

  // 3. Back-to-back Shot #2 during WarmHold (5.0 s window): fires after 1.20 s cooldown + 0.46 s synthetic exit!
  in.t = 2.30f;
  in.exit_confirmed = 0;
  in.remote_cmd = ballboy::kRemoteBall;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbSpinupToss);
  assert(out.feed_seq == 2);

  // Synthetic ExitOk arrives at t = 3.36 s (1.06 s elapsed < 3.5 s) -> magazine now 0 -> ReturnPark!
  in.t = 3.36f;
  in.remote_cmd = ballboy::kRemoteNone;
  in.ball_count = 0;
  in.exit_confirmed = 1;
  in.last_feed_seq_ack = 2;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbWarmHold);
  in.t = 3.46f;
  in.exit_confirmed = 0;
  out = brain.step(in);
  assert(out.phase == ballboy::kBbReturnPark);
  std::printf("PASS: test_pilot1c_2ball_config_and_open_loop_toss_timing\n");
}

int main() {
  test_net_ball_tracker_11_5m_and_velocity();
  test_explicit_remote_dart_only();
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
  test_remote_ball_toss_smart_scoop_cancel_freeze();
  test_adversarial_nan_inf_and_wrap_pi();
  test_adversarial_nullptr_with_nonzero_counts();
  test_adversarial_aim_player_from_pm_90_deg();
  test_adversarial_off_court_bystander_abort_and_catch_lock();
  test_adversarial_feed_seq_255_wrap();
  test_adversarial_gt16_noisy_tracks();
  test_adversarial_far_net_y_minus_5_2_reachability();
  test_abi_sizes_export();
  test_adversarial_bystander_muzzle_fire_block_and_abort();
  test_multi_ball_close_net_cluster_plus_rebound_no_merge();
  test_pilot1c_2ball_config_and_open_loop_toss_timing();
  std::printf("ALL 25 BALLBOY BRAIN TESTS PASSED!\n");
  return 0;
}
