#include <cassert>
#include <cstdio>
#include <cstdint>

#include "ballboy_actuator_loop.h"
#include "ballboy_launcher_safety.h"

static void make_launch_pkt(uint8_t out[4], uint16_t rpm, uint8_t feed_seq, uint8_t flags) {
  const uint8_t b0 = static_cast<uint8_t>((rpm + 25u) / ballboy::proto::kRpmWireScale > 255u
                                              ? 255u
                                              : (rpm + 25u) / ballboy::proto::kRpmWireScale);
  out[0] = b0;
  out[1] = feed_seq;
  out[2] = flags;
  out[3] = static_cast<uint8_t>((out[0] ^ out[1] ^ out[2] ^ ballboy::proto::kLaunchCmdChecksumXor) & 0xFFu);
}

static void make_drive_pkt(uint8_t out[4], int8_t left, int8_t right, int8_t intake, uint8_t flags) {
  out[0] = static_cast<uint8_t>(left);
  out[1] = static_cast<uint8_t>(right);
  out[2] = static_cast<uint8_t>(intake);
  out[3] = flags;
}

static void test_checksum_rejection() {
  ballboy::LauncherSafetyController ctrl;
  uint8_t bad[4] = {130, 1, ballboy::proto::kLaunchFlagArm, 0x00};
  assert(!ctrl.on_launch_cmd(bad, 100));

  tennisbot::MotorOut drive{};
  ballboy::LaunchOut launch{};
  ctrl.step(120, 12800, 0, 0, false, &drive, &launch);
  assert(launch.flywheel_rpm_cmd == 0);
  assert(!launch.gate_fire_pulse);
  std::printf("PASS: test_checksum_rejection\n");
}

static void test_watchdog_and_rpm_cap() {
  ballboy::LauncherSafetyController ctrl;
  uint8_t drive_pkt[4], launch_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  // Request raw 255*50 = 12,750 RPM -> must clamp <= 7,800 RPM
  launch_pkt[0] = 255;
  launch_pkt[1] = 0;
  launch_pkt[2] = ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp;
  launch_pkt[3] = static_cast<uint8_t>((launch_pkt[0] ^ launch_pkt[1] ^ launch_pkt[2] ^
                                        ballboy::proto::kLaunchCmdChecksumXor) & 0xFFu);

  ctrl.on_drive_cmd(drive_pkt, 100);
  assert(ctrl.on_launch_cmd(launch_pkt, 100));

  tennisbot::MotorOut drive{};
  ballboy::LaunchOut launch{};
  ctrl.step(150, 12800, 0, 6500, false, &drive, &launch);
  assert(launch.flywheel_rpm_cmd == ballboy::proto::kFlywheelMaxRpm);
  assert(launch.tilt_up_cmd);

  // Watchdog expiry (> 250 ms after 100 ms) kills flywheel & tilt
  ctrl.step(400, 12800, 0, 6500, false, &drive, &launch);
  assert(launch.flywheel_rpm_cmd == 0);
  assert(!launch.gate_fire_pulse);
  assert(!launch.tilt_up_cmd);
  std::printf("PASS: test_watchdog_and_rpm_cap\n");
}

static void test_drive_or_shoot_mutex() {
  ballboy::LauncherSafetyController ctrl;
  uint8_t drive_pkt[4], launch_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  make_launch_pkt(launch_pkt, 6500, 0,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  ctrl.on_drive_cmd(drive_pkt, 100);
  assert(ctrl.on_launch_cmd(launch_pkt, 100));

  tennisbot::MotorOut drive{};
  ballboy::LaunchOut launch{};
  ctrl.step(150, 12800, 0, 6400, false, &drive, &launch);
  assert(launch.flywheel_rpm_cmd == 6500);

  // Sudden drive command (left_pct = 30 > 10% mutex) MUST immediately zero flywheel & block fire
  make_drive_pkt(drive_pkt, 30, 30, 0, 0);
  make_launch_pkt(launch_pkt, 6500, 1,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  ctrl.on_drive_cmd(drive_pkt, 900);
  assert(ctrl.on_launch_cmd(launch_pkt, 900));
  ctrl.step(920, 12800, 0, 6400, false, &drive, &launch);
  assert(launch.flywheel_rpm_cmd == 0);
  assert(!launch.gate_fire_pulse);
  assert(!launch.tilt_up_cmd);
  assert((ctrl.build_launch_telem().status_flags & ballboy::proto::kLaunchStatusDriveMutex) != 0);
  std::printf("PASS: test_drive_or_shoot_mutex\n");
}

static void test_idempotent_feed_dwell_cooldown_and_exit_ir() {
  ballboy::LauncherSafetyController ctrl;
  ctrl.set_ball_count(ballboy::kActiveMagazineCapacity);

  uint8_t drive_pkt[4], launch_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  make_launch_pkt(launch_pkt, 6500, 0,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);

  tennisbot::MotorOut drive{};
  ballboy::LaunchOut launch{};
  ctrl.on_drive_cmd(drive_pkt, 100);
  assert(ctrl.on_launch_cmd(launch_pkt, 100));
  ctrl.step(100, 12800, 0, 0, false, &drive, &launch);

  // Request feed_seq = 1 at 500 ms (only 400 ms armed < 700 ms min_arm_ms) -> MUST NOT FIRE yet
  make_launch_pkt(launch_pkt, 6500, 1,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  ctrl.on_drive_cmd(drive_pkt, 500);
  assert(ctrl.on_launch_cmd(launch_pkt, 500));
  ctrl.step(500, 12800, 0, 6200, false, &drive, &launch);
  assert(!launch.gate_fire_pulse);

  // At 850 ms (750 ms armed >= 700 ms) -> FIRES ONCE!
  ctrl.on_drive_cmd(drive_pkt, 850);
  assert(ctrl.on_launch_cmd(launch_pkt, 850));
  ctrl.step(850, 12800, 0, 6450, false, &drive, &launch);
  assert(launch.gate_fire_pulse);
  assert(ctrl.build_launch_telem().last_feed_seq_ack == 1);

  // Duplicate retry of same feed_seq = 1 -> MUST NOT fire again
  ctrl.on_drive_cmd(drive_pkt, 950);
  assert(ctrl.on_launch_cmd(launch_pkt, 950));
  ctrl.step(950, 12800, 0, 6000, false, &drive, &launch);
  assert(!launch.gate_fire_pulse);

  // Exit IR rising edge at 1050 ms (200 ms after fire < 600 ms window) -> ball_count decrements + ExitOk!
  ctrl.on_drive_cmd(drive_pkt, 1050);
  ctrl.on_launch_cmd(launch_pkt, 1050);
  ctrl.step(1050, 12800, 0, 5800, true, &drive, &launch);
  const auto telem = ctrl.build_launch_telem();
  assert(telem.ball_count == static_cast<uint8_t>(ballboy::kActiveMagazineCapacity - 1u));
  assert((telem.status_flags & ballboy::proto::kLaunchStatusExitOk) != 0);
  assert((telem.status_flags & ballboy::proto::kLaunchStatusJam) == 0);
  assert((ctrl.safety().build_telemetry().status_flags & tennisbot::kStatusBasketFull) == 0);

  // Rapid feed_seq = 2 at 1400 ms (550 ms after fire < 1200 ms cooldown) -> MUST NOT fire yet
  make_launch_pkt(launch_pkt, 6500, 2,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  ctrl.on_drive_cmd(drive_pkt, 1400);
  assert(ctrl.on_launch_cmd(launch_pkt, 1400));
  ctrl.step(1400, 12800, 0, 6450, false, &drive, &launch);
  assert(!launch.gate_fire_pulse);

  // After cooldown at 2100 ms (1250 ms after 850 ms) -> fires feed_seq = 2!
  ctrl.on_drive_cmd(drive_pkt, 2100);
  assert(ctrl.on_launch_cmd(launch_pkt, 2100));
  ctrl.step(2100, 12800, 0, 6450, false, &drive, &launch);
  assert(launch.gate_fire_pulse);
  assert(ctrl.build_launch_telem().last_feed_seq_ack == 2);

  // Missing exit IR for > 1900 ms (4100 ms) -> latches Jam flag!
  ctrl.on_drive_cmd(drive_pkt, 4100);
  ctrl.on_launch_cmd(launch_pkt, 4100);
  ctrl.step(4100, 12800, 0, 6450, false, &drive, &launch);
  assert((ctrl.build_launch_telem().status_flags & ballboy::proto::kLaunchStatusJam) != 0);
  std::printf("PASS: test_idempotent_feed_dwell_cooldown_and_exit_ir\n");
}

static void test_lifepo4_mid_session_boot_sag_and_limp_home() {
  ballboy::LauncherSafetyController ctrl;
  // Rev 7 3S 18650 Li-ion profile (11.1 V nominal -> 9.9 V cutoff / 10.2 V limp / 10.5 V recover!)
  ctrl.configure_boot_voltage(11100);
  assert(!ctrl.safety().is_lifepo4_pack());
  assert(ctrl.safety().batt_cutoff_mv() == 9900);

  uint8_t drive_pkt[4], launch_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  make_launch_pkt(launch_pkt, 6500, 0,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);

  tennisbot::MotorOut drive{};
  ballboy::LaunchOut launch{};
  // Brief 500 ms sag to 10.0 V during spin-up -> MUST NOT trip limp or drive cutoff
  ctrl.on_drive_cmd(drive_pkt, 100);
  ctrl.on_launch_cmd(launch_pkt, 100);
  ctrl.step(100, 10000, 0, 3000, false, &drive, &launch);
  ctrl.on_drive_cmd(drive_pkt, 600);
  ctrl.on_launch_cmd(launch_pkt, 600);
  ctrl.step(600, 10000, 0, 5000, false, &drive, &launch);
  assert((ctrl.build_launch_telem().status_flags & ballboy::proto::kLaunchStatusLimp11v1) == 0);
  assert(launch.flywheel_rpm_cmd == 6500);

  // Sustained >= 1000 ms at 10.1 V -> trips 10.2 V limp-home (flywheel = 0, drive STILL LIVE to park!)
  make_drive_pkt(drive_pkt, 40, 40, 0, 0);
  ctrl.on_drive_cmd(drive_pkt, 1200);
  ctrl.on_launch_cmd(launch_pkt, 1200);
  ctrl.step(1200, 10100, 0, 0, false, &drive, &launch);
  assert((ctrl.build_launch_telem().status_flags & ballboy::proto::kLaunchStatusLimp11v1) != 0);
  assert(launch.flywheel_rpm_cmd == 0);
  assert(drive.left_pct > 0);  // Drive stays alive to park!

  // Sustained >= 1000 ms at 9.8 V -> full 3S drive cutoff latches!
  ctrl.on_drive_cmd(drive_pkt, 1300);
  ctrl.step(1300, 9800, 0, 0, false, &drive, &launch);
  ctrl.on_drive_cmd(drive_pkt, 2400);
  ctrl.step(2400, 9800, 0, 0, false, &drive, &launch);
  assert(drive.left_pct == 0 && drive.right_pct == 0);
  assert((ctrl.safety().build_telemetry().status_flags & tennisbot::kStatusLowBattLatched) != 0);
  std::printf("PASS: test_3s_18650_boot_sag_and_limp_home\n");
}

static void test_stale_drive_watchdog_unlock_and_stationary_wheel_block() {
  ballboy::LauncherSafetyController ctrl;
  ctrl.set_ball_count(ballboy::kActiveMagazineCapacity);

  uint8_t drive_pkt[4], launch_pkt[4];
  tennisbot::MotorOut drive{};
  ballboy::LaunchOut launch{};

  // 1. Send a non-zero drive packet at t=100, then stop sending drive packets (>250ms later at t=500)
  make_drive_pkt(drive_pkt, 40, 40, 0, 0);
  ctrl.on_drive_cmd(drive_pkt, 100);
  ctrl.step(120, 12800, 0, 0, false, &drive, &launch);

  // At t=500, drive watchdog has expired (d_out == 0) -> launcher MUST NOT remain locked out!
  make_launch_pkt(launch_pkt, 6500, 0,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  assert(ctrl.on_launch_cmd(launch_pkt, 500));
  ctrl.step(500, 12800, 0, 0, false, &drive, &launch);
  assert(launch.flywheel_rpm_cmd == 6500);
  assert((ctrl.build_launch_telem().status_flags & ballboy::proto::kLaunchStatusDriveMutex) == 0);

  // 2. After >= 700ms arm dwell (t=1300), request feed_seq=1 while measured_rpm == 0 (stalled wheel) -> MUST NOT FIRE!
  make_launch_pkt(launch_pkt, 6500, 1,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  assert(ctrl.on_launch_cmd(launch_pkt, 1300));
  ctrl.step(1300, 12800, 0, 0, false, &drive, &launch);
  assert(!launch.gate_fire_pulse);

  // At 5500 RPM (~84.6% < 92%), gate MUST stay closed to avoid short throws!
  assert(ctrl.on_launch_cmd(launch_pkt, 1350));
  ctrl.step(1350, 12800, 0, 5500, false, &drive, &launch);
  assert(!launch.gate_fire_pulse);

  // Once wheel actually reaches >= 92% target RPM (6050 RPM) -> fires cleanly!
  assert(ctrl.on_launch_cmd(launch_pkt, 1400));
  ctrl.step(1400, 12800, 0, 6050, false, &drive, &launch);
  assert(launch.gate_fire_pulse);
  std::printf("PASS: test_stale_drive_watchdog_unlock_and_stationary_wheel_block\n");
}

static void test_intake_ir_pickup_counting_without_auto_unjam() {
  ballboy::LauncherSafetyController ctrl;
  uint8_t drive_pkt[4];
  uint8_t pick_pkt[4];
  make_drive_pkt(drive_pkt, 50, 50, 0, 0);
  pick_pkt[0] = 0; pick_pkt[1] = 0; pick_pkt[2] = ballboy::proto::kLaunchFlagIntakePull;
  pick_pkt[3] = static_cast<uint8_t>((pick_pkt[0] ^ pick_pkt[1] ^ pick_pkt[2] ^ ballboy::proto::kLaunchCmdChecksumXor) & 0xFFu);
  tennisbot::MotorOut drive{};
  ballboy::LaunchOut launch{};

  // Parked debris rising edge MUST NOT add phantom ammo!
  ctrl.step(50, 12800, 0, 0, false, &drive, &launch, false, true);
  assert(ctrl.build_launch_telem().ball_count == 0);
  ctrl.step(100, 12800, 0, 0, false, &drive, &launch, false, false);

  // Active pickup: 4 rising edges spaced >= 250 ms apart -> caps at kActiveMagazineCapacity (2 on Pilot #1C, 3 on Rev 7.2) and stops intake_pull!
  uint32_t t = 150;
  for (int i = 0; i < 4; ++i) {
    assert(ctrl.on_launch_cmd(pick_pkt, t));
    ctrl.on_drive_cmd(drive_pkt, t);
    ctrl.step(t, 12800, 0, 0, false, &drive, &launch, false, false);
    t += 50;
    assert(ctrl.on_launch_cmd(pick_pkt, t));
    ctrl.on_drive_cmd(drive_pkt, t);
    ctrl.step(t, 12800, 0, 0, false, &drive, &launch, false, true);
    t += 220;
  }
  assert(ctrl.build_launch_telem().ball_count == ballboy::kActiveMagazineCapacity);
  assert(!launch.intake_pull_cmd);  // stops over-stuffing past magazine capacity!
  // Sustained blockage for 2500 ms (leaf debris) MUST NOT freeze drive motors via TennisBot auto_unjam!
  for (int k = 0; k < 25; ++k) {
    t += 100;
    ctrl.on_drive_cmd(drive_pkt, t);
    ctrl.step(t, 12800, tennisbot::kSwThroatIr, 0, false, &drive, &launch, false, true);
    assert(drive.left_pct > 0 && drive.right_pct > 0);
  }
  std::printf("PASS: test_intake_ir_pickup_counting_without_auto_unjam\n");
}

static void test_forward_toss_stall_cutoff() {
  ballboy::LauncherSafetyController ctrl;
  ctrl.configure_boot_voltage(11100);
  ctrl.set_ball_count(2);

  uint8_t drive_pkt[4], launch_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  make_launch_pkt(launch_pkt, 6500, 0,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  tennisbot::MotorOut drive{};
  ballboy::LaunchOut launch{};
  ctrl.on_drive_cmd(drive_pkt, 100);
  ctrl.on_launch_cmd(launch_pkt, 100);
  // Forward stall fault (stuck wet ball during toss -> slew_pct > 40, rpm < 200 for >= 600 ms) latches JAM & cuts power!
  ctrl.step(100, 11100, 0, 0, false, &drive, &launch, /*intake_stall_fault=*/true, false, true);
  assert((ctrl.build_launch_telem().status_flags & ballboy::proto::kLaunchStatusJam) != 0);
  assert(launch.flywheel_rpm_cmd == 0);
  std::printf("PASS: test_forward_toss_stall_cutoff\n");
}

static void test_tilt_settle_order_no_1tick_premature_fire() {
  ballboy::LauncherSafetyController ctrl;
  ctrl.configure_boot_voltage(12600);
  ctrl.set_ball_count(ballboy::kActiveMagazineCapacity);
  ballboy::BallBoyActuatorLoop loop;

  uint8_t drive_pkt[4], roll_pkt[4], lob_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  make_launch_pkt(roll_pkt, 1800, 0,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagRollMode);
  make_launch_pkt(lob_pkt, 6500, 1,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);

  // 1. Arm in flat Roll mode (1186 us) for 800 ms so arm_ready == true while tilt_us_now == 1186 us.
  uint32_t t = 100;
  for (int i = 0; i < 80; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(roll_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12200;
    in.rpm_est = 6500;
    in.sled_homed = true;
    const auto out = loop.step(ctrl, in);
    assert(!out.launch_out.gate_fire_pulse);
    assert(out.tilt_us == ballboy::kTiltParkUs);
  }

  // 2. Switch immediately to +26 deg Launch (2158 us) with new feed_seq=1 and full RPM:
  //    Bug (a) fix: MUST NOT fire on tick 1 (stale 1186 us)! Must wait until tilt_us within +-40 us of 2158 us!
  bool fired = false;
  uint16_t fire_tilt_us = 0;
  for (int i = 0; i < 80; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(lob_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12200;
    in.rpm_est = 6500;
    in.sled_homed = true;
    const auto out = loop.step(ctrl, in);
    if (i == 0) {
      assert(!out.tilt_settled);
      assert(!out.launch_out.gate_fire_pulse);
    }
    if (out.launch_out.gate_fire_pulse) {
      assert(!fired);
      fired = true;
      fire_tilt_us = out.tilt_us;
      assert(out.tilt_settled);
      assert(fire_tilt_us >= ballboy::kTiltLaunchUs - ballboy::kTiltSettleTolUs);
    }
  }
  assert(fired);
  std::printf("PASS: test_tilt_settle_order_no_1tick_premature_fire (fire_tilt=%u us)\n",
              fire_tilt_us);
}

static void test_chassis_pause_no_false_jam_and_estop_preserved() {
  ballboy::LauncherSafetyController ctrl;
  ctrl.set_ball_count(3);
  ballboy::BallBoyActuatorLoop loop;

  uint8_t drive_pkt[4], launch_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  make_launch_pkt(launch_pkt, 6500, 1,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);

  // 1. Press physical chassis button to pause BEFORE firing, then hold armed+feed_seq=1 for 2600 ms!
  uint32_t t = 100;
  for (int i = 0; i < 260; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(launch_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 6500;
    in.sled_homed = true;
    in.chassis_btn_pressed = (i == 0);
    const auto out = loop.step(ctrl, in);
    assert(out.chassis_paused);
    assert(out.drive_out.left_pct == 0 && out.drive_out.right_pct == 0);
    assert(out.pinch_pct == 0);
    assert(!out.launch_out.gate_fire_pulse);
    assert((out.launch_status & ballboy::proto::kLaunchStatusJam) == 0);
  }
  // feed_seq=1 was never consumed while paused!
  assert(ctrl.build_launch_telem().last_feed_seq_ack == 0);

  // 2. Unpause, fire shot, then pause MID-SHOT while awaiting_exit_ is active -> MUST NOT latch JAM 1900 ms later!
  bool shot_fired = false;
  for (int i = 0; i < 120; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(launch_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 6500;
    in.sled_homed = true;
    in.chassis_btn_pressed = (i == 0);  // Unpause
    const auto out = loop.step(ctrl, in);
    if (out.launch_out.gate_fire_pulse) {
      shot_fired = true;
      break;
    }
  }
  assert(shot_fired);
  t += 10;
  for (int i = 0; i < 220; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(launch_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 6500;
    in.sled_homed = true;
    in.chassis_btn_pressed = (i == 0);  // Pause mid-shot!
    const auto out = loop.step(ctrl, in);
    assert(out.chassis_paused);
    assert(out.sled_state == ballboy::SledState::Idle);
    assert((out.launch_status & ballboy::proto::kLaunchStatusJam) == 0);
  }

  // 3. Latch BOTH BLE ESTOP and launcher JAM, then press physical chassis button:
  //    MUST clear JAM ONLY and NEVER silently clear BLE ESTOP!
  uint8_t estop_pkt[4];
  make_drive_pkt(estop_pkt, 0, 0, 0, tennisbot::kCmdFlagEstopLatch);
  ctrl.on_drive_cmd(estop_pkt, t);
  tennisbot::MotorOut d_tmp{};
  ballboy::LaunchOut l_tmp{};
  ctrl.step(t, 12000, 0, 0, false, &d_tmp, &l_tmp, /*intake_stall_fault=*/true);
  assert((ctrl.build_launch_telem().status_flags & ballboy::proto::kLaunchStatusJam) != 0);
  assert((ctrl.safety().status_flags() & tennisbot::kStatusEstopLatched) != 0);

  t += 20;
  ballboy::ActuatorInputs btn_in{};
  btn_in.now_ms = t;
  btn_in.vbat_mv = 12000;
  btn_in.sled_homed = true;
  btn_in.chassis_btn_pressed = true;
  const auto after_clr = loop.step(ctrl, btn_in);
  assert((after_clr.launch_status & ballboy::proto::kLaunchStatusJam) == 0);
  assert((ctrl.safety().status_flags() & tennisbot::kStatusEstopLatched) != 0);
  assert(after_clr.drive_out.left_pct == 0 && after_clr.drive_out.right_pct == 0);
  assert(after_clr.pinch_pct == 0);
  std::printf("PASS: test_chassis_pause_no_false_jam_and_estop_preserved\n");
}

#ifndef BALLBOY_PILOT_CRANK_KICKER
static void test_bidirectional_600ms_stall_timer() {
  ballboy::LauncherSafetyController ctrl;
  ctrl.set_ball_count(1);
  ballboy::BallBoyActuatorLoop loop;

  uint8_t drive_pkt[4], toss_pkt[4], pick_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  make_launch_pkt(toss_pkt, 6500, 0,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  make_launch_pkt(pick_pkt, 0, 0, ballboy::proto::kLaunchFlagIntakePull);

  // 1. Forward toss stall: slew_pct > +40% with rpm_est = 0 -> trips JAM at >= 600 ms!
  uint32_t t = 100;
  uint32_t over40_start = 0;
  bool fwd_tripped = false;
  for (int i = 0; i < 120; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(toss_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 11500;
    in.rpm_est = 0;
    in.sled_homed = true;
    const auto out = loop.step(ctrl, in);
    if (over40_start == 0 && loop.slew_pct() > 40.0f) {
      over40_start = t + 10;  // Next tick is first stall-guard sample with |slew_pct| > 40
    }
    if (out.stall_fault_triggered) {
      assert(over40_start > 0);
      assert((t - over40_start) >= ballboy::kStallGuardMs);
      assert((out.launch_status & ballboy::proto::kLaunchStatusJam) != 0);
      assert(out.pinch_pct == 0);
      fwd_tripped = true;
      break;
    }
    assert((out.launch_status & ballboy::proto::kLaunchStatusJam) == 0);
  }
  assert(fwd_tripped);

  // 2. Clear jam via physical button, then test REVERSE intake stall (slew_pct < -40%, rpm_est = 0)!
  t += 20;
  {
    ballboy::ActuatorInputs clr_in{};
    clr_in.now_ms = t;
    clr_in.vbat_mv = 11500;
    clr_in.sled_homed = true;
    clr_in.chassis_btn_pressed = true;
    const auto out = loop.step(ctrl, clr_in);
    assert((out.launch_status & ballboy::proto::kLaunchStatusJam) == 0);
  }
  // Wait 200 ms so coast/spin_dir clears cleanly
  t += 200;
  uint32_t rev_over40_start = 0;
  bool rev_tripped = false;
  for (int i = 0; i < 140; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(pick_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 11500;
    in.rpm_est = 0;
    in.sled_homed = true;
    const auto out = loop.step(ctrl, in);
    if (rev_over40_start == 0 && loop.slew_pct() < -40.0f) {
      rev_over40_start = t + 10;
    }
    if (out.stall_fault_triggered) {
      assert(rev_over40_start > 0);
      assert((t - rev_over40_start) >= ballboy::kStallGuardMs);
      assert((out.launch_status & ballboy::proto::kLaunchStatusJam) != 0);
      assert(out.pinch_pct == 0);
      rev_tripped = true;
      break;
    }
  }
  assert(rev_tripped);
  std::printf("PASS: test_bidirectional_600ms_stall_timer\n");
}
#endif

static void test_xy160d_150ms_reversal_coast_dead_time() {
  ballboy::LauncherSafetyController ctrl;
  ctrl.set_ball_count(1);
  ballboy::BallBoyActuatorLoop loop;

  uint8_t drive_pkt[4], toss_pkt[4], pick_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  make_launch_pkt(toss_pkt, 6500, 0,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  make_launch_pkt(pick_pkt, 0, 0, ballboy::proto::kLaunchFlagIntakePull);

  // Spin forward (+dir)
  uint32_t t = 100;
  for (int i = 0; i < 20; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(toss_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 4000;
    in.sled_homed = true;
    const auto out = loop.step(ctrl, in);
    assert(out.pinch_pct > 0);
  }

  // Sudden reversal to intake (-dir): MUST hold pinch_pct == 0 for full 150 ms dead-time!
  const uint32_t rev_t0 = t;
  bool resumed_neg = false;
  for (int i = 0; i < 25; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(pick_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 1000;
    in.sled_homed = true;
    const auto out = loop.step(ctrl, in);
    if ((t - rev_t0) < ballboy::kReversalCoastMs) {
      assert(out.pinch_pct == 0);
    } else if (out.pinch_pct < 0) {
      resumed_neg = true;
    }
  }
  assert(resumed_neg);

  // Sudden reversal back to forward (+dir): MUST hold pinch_pct == 0 for full 150 ms dead-time!
  const uint32_t fwd_t0 = t;
  bool resumed_pos = false;
  for (int i = 0; i < 25; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(toss_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 1000;
    in.sled_homed = true;
    const auto out = loop.step(ctrl, in);
    if ((t - fwd_t0) < ballboy::kReversalCoastMs) {
      assert(out.pinch_pct == 0);
    } else if (out.pinch_pct > 0) {
      resumed_pos = true;
    }
  }
  assert(resumed_pos);
  std::printf("PASS: test_xy160d_150ms_reversal_coast_dead_time\n");
}

#ifndef BALLBOY_PILOT_CRANK_KICKER
static void test_sled_fsm_homing_and_fouled_exit_ir() {
  ballboy::LauncherSafetyController ctrl;
  ctrl.set_ball_count(3);
  ballboy::BallBoyActuatorLoop loop;

  uint8_t drive_pkt[4], lob_pkt[4], pick_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  make_launch_pkt(lob_pkt, 6500, 1,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  make_launch_pkt(pick_pkt, 0, 0, ballboy::proto::kLaunchFlagIntakePull);

  // 1. Normal SLED_ADVANCE -> rising Exit IR -> BRAKE (20 ms) -> BACKOFF (75 ms) -> IDLE!
  uint32_t t = 100;
  bool saw_advance = false;
  for (int i = 0; i < 100; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(lob_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 6500;
    in.sled_homed = false;
    const auto out = loop.step(ctrl, in);
    if (out.sled_state == ballboy::SledState::Advance) {
      assert(out.sled_in1 == 204 && out.sled_in2 == 0);
      saw_advance = true;
      break;
    }
  }
  assert(saw_advance);

  // Rising edge on Exit IR -> immediate BRAKE (255, 255) for 20 ms -> BACKOFF (0, 102) for 75 ms -> IDLE
  t += 10;
  {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(lob_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 6500;
    in.exit_ir_blocked = true;
    in.sled_homed = false;
    const auto out = loop.step(ctrl, in);
    assert(out.sled_state == ballboy::SledState::Brake);
    assert(out.sled_in1 == 255 && out.sled_in2 == 255);
    assert(ctrl.build_launch_telem().ball_count == 2);
  }
  t += 10;
  {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(lob_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 6500;
    in.exit_ir_blocked = false;
    in.sled_homed = false;
    const auto out = loop.step(ctrl, in);
    assert(out.sled_state == ballboy::SledState::Brake);  // only 10 ms < 20 ms
  }
  t += 10;
  {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(lob_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 6500;
    in.exit_ir_blocked = false;
    in.sled_homed = false;
    const auto out = loop.step(ctrl, in);
    assert(out.sled_state == ballboy::SledState::Backoff);
    assert(out.sled_in1 == 0 && out.sled_in2 == 102);
  }
  t += 75;
  {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(lob_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 6500;
    in.sled_homed = false;
    const auto out = loop.step(ctrl, in);
    assert(out.sled_state == ballboy::SledState::Idle);
    assert(out.sled_in1 == 0 && out.sled_in2 == 0);
  }

  // 2. HOMING + sled_homed gating of last_intake_pull_:
  //    While sled_homed == false, sled runs Homing (0, 160), pinch_pct == 0, AND intake IR rising edge
  //    MUST NOT increment ball_count!
  t += 200;  // Clear coast dead-time
  for (int i = 0; i < 6; ++i, t += 40) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(pick_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 0;
    in.sled_homed = false;
    in.intake_ir_blocked = (i % 2 == 1);  // Rising edges while NOT homed!
    const auto out = loop.step(ctrl, in);
    assert(out.sled_state == ballboy::SledState::Homing);
    assert(out.sled_in1 == 0 && out.sled_in2 == 160);
    assert(out.pinch_pct == 0);
    assert(ctrl.build_launch_telem().ball_count == 2);  // Zero phantom count!
  }
  // Once sled_homed == true, homing completes and intake pull counts 2 -> 3 cleanly!
  t += 40;
  ctrl.on_drive_cmd(drive_pkt, t);
  assert(ctrl.on_launch_cmd(pick_pkt, t));
  {
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 0;
    in.sled_homed = true;
    in.intake_ir_blocked = false;
    const auto out = loop.step(ctrl, in);
    assert(out.sled_state == ballboy::SledState::Idle);
    assert(out.pinch_pct < 0);
  }
  t += 200;
  ctrl.on_drive_cmd(drive_pkt, t);
  assert(ctrl.on_launch_cmd(pick_pkt, t));
  {
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 1150;
    in.sled_homed = true;
    in.intake_ir_blocked = true;
    loop.step(ctrl, in);
    assert(ctrl.build_launch_telem().ball_count == 3);
  }

  // 3. Pre-blocked / fouled Exit IR BEFORE SLED_ADVANCE:
  //    MUST NOT brake prematurely on tick 1 or desync ball_count; times out cleanly at 1900 ms into JAM!
  t += 200;
  make_launch_pkt(lob_pkt, 6500, 2,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  bool fouled_adv_started = false;
  uint32_t fouled_adv_t0 = 0;
  bool fouled_jammed = false;
  for (int i = 0; i < 320; ++i, t += 10) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(lob_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 6500;
    in.exit_ir_blocked = true;  // Permanently fouled / pre-blocked!
    in.sled_homed = false;
    const auto out = loop.step(ctrl, in);
    if (!fouled_adv_started && out.sled_state == ballboy::SledState::Advance) {
      fouled_adv_started = true;
      fouled_adv_t0 = t;
    }
    if (fouled_adv_started && (t - fouled_adv_t0) < 1850u) {
      assert(out.sled_state == ballboy::SledState::Advance);  // Never prematurely braked!
      assert(ctrl.build_launch_telem().ball_count == 3);       // Never desynced ball_count!
    }
    if ((out.launch_status & ballboy::proto::kLaunchStatusJam) != 0) {
      assert(out.sled_state == ballboy::SledState::Idle);
      assert(ctrl.build_launch_telem().ball_count == 3);
      fouled_jammed = true;
      break;
    }
  }
  assert(fouled_adv_started && fouled_jammed);
  std::printf("PASS: test_sled_fsm_homing_and_fouled_exit_ir\n");
}
#endif

static void test_uint32_millis_wraparound() {
  ballboy::LauncherSafetyController ctrl;
  ctrl.set_ball_count(ballboy::kActiveMagazineCapacity);
  ballboy::BallBoyActuatorLoop loop;

  uint8_t drive_pkt[4], lob_pkt[4], pick_pkt[4];
  make_drive_pkt(drive_pkt, 0, 0, 0, 0);
  make_launch_pkt(lob_pkt, 6500, 1,
                  ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
  make_launch_pkt(pick_pkt, 0, 0, ballboy::proto::kLaunchFlagIntakePull);

  // Start 64 ms before uint32_t rollover (0xFFFFFFFF -> 0x00000000) so the 90 ms TossWarn chirp crosses 0!
  uint32_t t = 0xFFFFFFC0u;
  // 1. Trigger TossWarn chirp across rollover & verify piezo stays active across 0x00000000!
  bool saw_chirp_before_wrap = false;
  bool saw_chirp_after_wrap = false;
  bool shot_fired = false;
  uint32_t fire_t = 0;

  for (int i = 0; i < 120; ++i, t += 10u) {
    ctrl.on_drive_cmd(drive_pkt, t);
    assert(ctrl.on_launch_cmd(lob_pkt, t));
    ballboy::ActuatorInputs in{};
    in.now_ms = t;
    in.vbat_mv = 12000;
    in.rpm_est = 6500;
    in.sled_homed = false;
    const auto out = loop.step(ctrl, in);
    if (t >= 0xFFFFFFC0u && out.piezo_on) saw_chirp_before_wrap = true;
    if (t < 0x00000050u && out.piezo_on) saw_chirp_after_wrap = true;
    if (out.launch_out.gate_fire_pulse) {
      shot_fired = true;
      fire_t = t;
      break;
    }
  }
  assert(saw_chirp_before_wrap && saw_chirp_after_wrap);
  assert(shot_fired);
  // Arm dwell >= 700 ms across rollover (0xFFFFFFC0 + 700 = 0x0000027C)
  assert((fire_t - 0xFFFFFFC0u) >= ballboy::proto::kMinArmMs);

  // 2. Test 150 ms XY-160D reversal coast dead-time directly across a fresh wraparound!
  ballboy::LauncherSafetyController ctrl2;
  ctrl2.set_ball_count(1);
  ballboy::BallBoyActuatorLoop loop2;
  uint32_t tw = 0xFFFFFF40u;
  for (int i = 0; i < 10; ++i, tw += 10u) {
    ctrl2.on_drive_cmd(drive_pkt, tw);
    assert(ctrl2.on_launch_cmd(lob_pkt, tw));
    ballboy::ActuatorInputs in{};
    in.now_ms = tw;
    in.vbat_mv = 12000;
    in.rpm_est = 4000;
    in.sled_homed = true;
    const auto out = loop2.step(ctrl2, in);
    assert(out.pinch_pct > 0);
  }
  // Now tw = 0xFFFFFFA4 (92 ms before rollover); reverse to intake -> coast MUST span across 0x00000000!
  const uint32_t coast_t0 = tw;
  bool coast_held_after_wrap = false;
  bool resumed_after_coast = false;
  for (int i = 0; i < 25; ++i, tw += 10u) {
    ctrl2.on_drive_cmd(drive_pkt, tw);
    assert(ctrl2.on_launch_cmd(pick_pkt, tw));
    ballboy::ActuatorInputs in{};
    in.now_ms = tw;
    in.vbat_mv = 12000;
    in.rpm_est = 1000;
    in.sled_homed = true;
    const auto out = loop2.step(ctrl2, in);
    if ((tw - coast_t0) < ballboy::kReversalCoastMs) {
      assert(out.pinch_pct == 0);
      if (tw < 0x00001000u) coast_held_after_wrap = true;
    } else if (out.pinch_pct < 0) {
      resumed_after_coast = true;
    }
  }
  assert(coast_held_after_wrap && resumed_after_coast);
  std::printf("PASS: test_uint32_millis_wraparound\n");
}

static void test_3s_18650_12850mv_boot_never_mislatches_lifepo4() {
  // Fresh 3S 18650 pack (12.60 V) with +1.5..+2% ADC tolerance reads 12790-12850 mV at boot!
  const uint16_t boot_voltages[3] = {12600, 12790, 12850};
  for (uint16_t vboot : boot_voltages) {
    ballboy::LauncherSafetyController ctrl;
    ctrl.configure_boot_voltage(vboot);
    assert(!ctrl.safety().is_lifepo4_pack());
    assert(!ctrl.safety().is_18v_pack());
    assert(ctrl.safety().batt_cutoff_mv() == ballboy::proto::kDriveCutoffMv);    // 9900 mV
    assert(ctrl.safety().batt_recover_mv() == ballboy::proto::kDriveRecoverMv);  // 10500 mV

    uint8_t drive_pkt[4], launch_pkt[4];
    make_drive_pkt(drive_pkt, 40, 40, 0, 0);
    make_launch_pkt(launch_pkt, 6500, 0,
                    ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
    tennisbot::MotorOut drive{};
    ballboy::LaunchOut launch{};

    // Sustained 10.4 V (below 4S LiFePO4 10.8 V cutoff, ABOVE 3S 10.2 V limp!) MUST stay fully live!
    ctrl.on_drive_cmd(drive_pkt, 100);
    ctrl.step(100, 10400, 0, 0, false, &drive, &launch);
    ctrl.on_drive_cmd(drive_pkt, 1500);
    ctrl.step(1500, 10400, 0, 0, false, &drive, &launch);
    assert((ctrl.safety().status_flags() & tennisbot::kStatusLowBattLatched) == 0);
    assert((ctrl.build_launch_telem().status_flags & ballboy::proto::kLaunchStatusLimp11v1) == 0);
    assert(drive.left_pct > 0);
  }
  std::printf("PASS: test_3s_18650_12850mv_boot_never_mislatches_lifepo4\n");
}

static void test_ble_reset_epoch_zeros_ball_count() {
  ballboy::LauncherSafetyController ctrl;
  ctrl.set_ball_count(ballboy::kActiveMagazineCapacity);
  assert(ctrl.build_launch_telem().ball_count == ballboy::kActiveMagazineCapacity);

  // Toggle kCmdFlagResetEpoch (0 -> 1) over standard 4-byte drive CMD packet:
  // MUST immediately zero safety_.ball_count() AND LAUNCH_TELEM.ball_count!
  uint8_t reset_pkt[4];
  make_drive_pkt(reset_pkt, 0, 0, 0, tennisbot::kCmdFlagResetEpoch);
  ctrl.on_drive_cmd(reset_pkt, 100);
  assert(ctrl.safety().ball_count() == 0);
  assert(ctrl.build_launch_telem().ball_count == 0);

  // Subsequent same-epoch packet does NOT re-reset after picking up 1 ball (idempotent!)
  ctrl.set_ball_count(1);
  ctrl.on_drive_cmd(reset_pkt, 150);
  assert(ctrl.build_launch_telem().ball_count == 1);

  // Toggling reset_epoch back (1 -> 0) resets ball_count to 0 again!
  make_drive_pkt(reset_pkt, 0, 0, 0, 0);
  ctrl.on_drive_cmd(reset_pkt, 200);
  assert(ctrl.safety().ball_count() == 0);
  assert(ctrl.build_launch_telem().ball_count == 0);
  std::printf("PASS: test_ble_reset_epoch_zeros_ball_count\n");
}

#ifdef BALLBOY_PILOT_CRANK_KICKER
static void test_pilot1c_crank_kicker_2ball_open_loop_and_voltage_comp() {
  assert(ballboy::kActiveMagazineCapacity == 2);

  // Test across fresh 3S pack (12.85 V & worst-case +3% ADC 13.10 V) AND low 3S pack (10.40 V)!
  // Open-loop eff_rpm MUST NOT drop below 92% wheel_spun_up on fresh packs!
  const uint16_t pack_voltages[3] = {13100, 12850, 10400};
  for (uint16_t vbat : pack_voltages) {
    ballboy::LauncherSafetyController ctrl;
    ctrl.configure_boot_voltage(vbat);
    ctrl.set_ball_count(2);
    ballboy::BallBoyActuatorLoop loop;

    uint8_t drive_pkt[4], shot1_pkt[4], shot2_pkt[4];
    make_drive_pkt(drive_pkt, 0, 0, 0, 0);
    make_launch_pkt(shot1_pkt, 6500, 1,
                    ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
    make_launch_pkt(shot2_pkt, 6500, 2,
                    ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);

    uint32_t t = 100;
    bool shot1_fired = false;
    bool shot1_confirmed = false;
    uint32_t shot1_t = 0;
    uint16_t shot1_kicker_us = 0;
    bool shot1_retracted = false;

    for (int i = 0; i < 160; ++i, t += 10) {
      ctrl.on_drive_cmd(drive_pkt, t);
      assert(ctrl.on_launch_cmd(shot1_pkt, t));
      ballboy::ActuatorInputs in{};
      in.now_ms = t;
      in.vbat_mv = vbat;
      in.rpm_est = 0;           // Hall tach omitted on Pilot #1C!
      in.exit_ir_blocked = false;  // Exit IR omitted on Pilot #1C!
      in.sled_homed = true;
      const auto out = loop.step(ctrl, in);
      if (out.launch_out.gate_fire_pulse) {
        assert(!shot1_fired);
        shot1_fired = true;
        shot1_t = t;
        shot1_kicker_us = out.kicker_us;
      }
      if (shot1_fired && !shot1_confirmed &&
          (out.launch_status & ballboy::proto::kLaunchStatusExitOk) != 0) {
        shot1_confirmed = true;
        assert((t - shot1_t) >= ballboy::kKickerExitSyntheticMs);
        assert((t - shot1_t) <= ballboy::kKickerExitSyntheticMs + 20u);
        assert(ctrl.build_launch_telem().ball_count == 1);
      }
      if (shot1_confirmed && out.kicker_us == ballboy::kKickerRestUs) {
        shot1_retracted = true;
        break;
      }
    }
    assert(shot1_fired);
    assert(shot1_kicker_us == ballboy::kKickerShot1Us);
    assert(shot1_confirmed);
    assert(shot1_retracted);
    assert((ctrl.build_launch_telem().status_flags & ballboy::proto::kLaunchStatusJam) == 0);

    // Back-to-back Shot #2 (stays armed in WarmHold -> waits for 1200 ms cooldown -> fires Shot #2!)
    bool shot2_fired = false;
    bool shot2_confirmed = false;
    uint16_t shot2_kicker_us = 0;
    for (int i = 0; i < 200; ++i, t += 10) {
      ctrl.on_drive_cmd(drive_pkt, t);
      assert(ctrl.on_launch_cmd(shot2_pkt, t));
      ballboy::ActuatorInputs in{};
      in.now_ms = t;
      in.vbat_mv = vbat;
      in.rpm_est = 0;
      in.exit_ir_blocked = false;
      in.sled_homed = true;
      const auto out = loop.step(ctrl, in);
      if (out.launch_out.gate_fire_pulse) {
        assert(!shot2_fired);
        shot2_fired = true;
        shot2_kicker_us = out.kicker_us;
      }
      if (shot2_fired && (out.launch_status & ballboy::proto::kLaunchStatusExitOk) != 0) {
        shot2_confirmed = true;
        assert(ctrl.build_launch_telem().ball_count == 0);
        break;
      }
    }
    assert(shot2_fired);
    assert(shot2_kicker_us == ballboy::kKickerShot2Us);
    assert(shot2_confirmed);
  }

  // Mid-kick ESTOP MUST immediately retract kicker to Rest and NEVER emit phantom ExitOk!
  {
    ballboy::LauncherSafetyController ctrl;
    ctrl.set_ball_count(2);
    ballboy::BallBoyActuatorLoop loop;
    uint8_t drive_pkt[4], estop_pkt[4], shot_pkt[4];
    make_drive_pkt(drive_pkt, 0, 0, 0, 0);
    make_drive_pkt(estop_pkt, 0, 0, 0, tennisbot::kCmdFlagEstopLatch);
    make_launch_pkt(shot_pkt, 6500, 1,
                    ballboy::proto::kLaunchFlagArm | ballboy::proto::kLaunchFlagTiltUp);
    uint32_t t = 100;
    bool fired = false;
    for (int i = 0; i < 100; ++i, t += 10) {
      ctrl.on_drive_cmd(drive_pkt, t);
      ctrl.on_launch_cmd(shot_pkt, t);
      ballboy::ActuatorInputs in{};
      in.now_ms = t;
      in.vbat_mv = 12600;
      in.sled_homed = true;
      const auto out = loop.step(ctrl, in);
      if (out.launch_out.gate_fire_pulse) {
        fired = true;
        break;
      }
    }
    assert(fired);
    t += 50;
    for (int i = 0; i < 60; ++i, t += 10) {
      ctrl.on_drive_cmd(estop_pkt, t);
      ctrl.on_launch_cmd(shot_pkt, t);
      ballboy::ActuatorInputs in{};
      in.now_ms = t;
      in.vbat_mv = 12600;
      in.sled_homed = true;
      const auto out = loop.step(ctrl, in);
      assert(out.kicker_us == ballboy::kKickerRestUs);
      assert((out.launch_status & ballboy::proto::kLaunchStatusExitOk) == 0);
      assert(ctrl.build_launch_telem().ball_count == 2);
    }
  }
  std::printf("PASS: test_pilot1c_crank_kicker_2ball_open_loop_and_voltage_comp\n");
}
#endif

int main() {
  test_checksum_rejection();
  test_watchdog_and_rpm_cap();
  test_drive_or_shoot_mutex();
  test_idempotent_feed_dwell_cooldown_and_exit_ir();
  test_lifepo4_mid_session_boot_sag_and_limp_home();
  test_stale_drive_watchdog_unlock_and_stationary_wheel_block();
  test_intake_ir_pickup_counting_without_auto_unjam();
  test_forward_toss_stall_cutoff();
  test_tilt_settle_order_no_1tick_premature_fire();
  test_chassis_pause_no_false_jam_and_estop_preserved();
#ifndef BALLBOY_PILOT_CRANK_KICKER
  test_bidirectional_600ms_stall_timer();
#endif
  test_xy160d_150ms_reversal_coast_dead_time();
#ifndef BALLBOY_PILOT_CRANK_KICKER
  test_sled_fsm_homing_and_fouled_exit_ir();
#endif
  test_uint32_millis_wraparound();
  test_3s_18650_12850mv_boot_never_mislatches_lifepo4();
  test_ble_reset_epoch_zeros_ball_count();
#ifdef BALLBOY_PILOT_CRANK_KICKER
  test_pilot1c_crank_kicker_2ball_open_loop_and_voltage_comp();
  std::printf("ALL 15 PILOT #1C BALLBOY LAUNCHER & CRANK-KICKER TESTS PASSED!\n");
#else
  std::printf("ALL 16 BALLBOY LAUNCHER & ACTUATOR SAFETY TESTS PASSED!\n");
#endif
  return 0;
}
