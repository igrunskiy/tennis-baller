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
  brain.reset(cfg);
  brain.set_park_pose(1.8f, 5.8f, -0.5f);

  ballboy::PlayerObs waver{12.5f, 0.0f, 0.0f, 12.5f, 1, /*hand_raised=*/1, 1};
  ballboy::BallBoyInput in{};
  in.t = 1.0f;
  in.dt = 0.1f;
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

int main() {
  test_net_ball_tracker_11_5m_and_velocity();
  test_first_serve_net_fault_and_modes();
  test_mid_dart_abort_on_close_person();
  test_doubles_back_turned_partner_and_warm_hold();
  test_close_roll_fallback_and_limp_home();
  test_review_safety_fixes();
  test_net_parallel_sweep_stages_and_backs_out_cleanly();
  std::printf("ALL 7 BALLBOY BRAIN TESTS PASSED!\n");
  return 0;
}
