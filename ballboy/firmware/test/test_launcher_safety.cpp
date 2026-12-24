#include <cassert>
#include <cstdio>
#include <cstdint>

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
  ctrl.set_ball_count(3);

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

  // Exit IR rising edge at 1050 ms (200 ms after fire < 600 ms window) -> ball_count 3 -> 2 + ExitOk!
  ctrl.on_drive_cmd(drive_pkt, 1050);
  ctrl.on_launch_cmd(launch_pkt, 1050);
  ctrl.step(1050, 12800, 0, 5800, true, &drive, &launch);
  const auto telem = ctrl.build_launch_telem();
  assert(telem.ball_count == 2);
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
  ctrl.set_ball_count(3);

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

  // Active pickup: 4 rising edges spaced >= 250 ms apart -> increments 0->1->2->3 and stops intake_pull at 3!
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
  assert(ctrl.build_launch_telem().ball_count == 3);
  assert(!launch.intake_pull_cmd);  // stops over-stuffing 4th ball!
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

int main() {
  test_checksum_rejection();
  test_watchdog_and_rpm_cap();
  test_drive_or_shoot_mutex();
  test_idempotent_feed_dwell_cooldown_and_exit_ir();
  test_lifepo4_mid_session_boot_sag_and_limp_home();
  test_stale_drive_watchdog_unlock_and_stationary_wheel_block();
  test_intake_ir_pickup_counting_without_auto_unjam();
  test_forward_toss_stall_cutoff();
  std::printf("ALL 8 BALLBOY LAUNCHER SAFETY TESTS PASSED!\n");
  return 0;
}
