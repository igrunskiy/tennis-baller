#include <cassert>
#include <cstdio>

#include "../include/tennisbot_safety.h"
#include "../include/tennisbot_v9_hw.h"

using namespace tennisbot;

static void send_cmd(SafetyController& sc, int8_t l, int8_t r, int8_t i, uint8_t flags, uint32_t now) {
  uint8_t b[4] = {static_cast<uint8_t>(l), static_cast<uint8_t>(r), static_cast<uint8_t>(i), flags};
  sc.on_ble_cmd(b, now);
}

int main() {
  // 1. Watchdog trips after >250 ms without BLE command
  {
    SafetyController sc;
    send_cmd(sc, 60, 60, 100, kCmdFlagAutoUnjamEn, 1000);
    auto m1 = sc.step(1200, 11800, 0);
    assert(m1.left_pct == 60 && m1.intake_pct == 100);
    auto m2 = sc.step(1260, 11800, 0);
    assert(m2.left_pct == 0 && m2.right_pct == 0 && m2.intake_pct == 0);
    assert((sc.build_telemetry().status_flags & kStatusWatchdogStop) != 0);
  }

  // 2. ESTOP latches and NEVER auto-clears on bit0 == 0; requires explicit kCmdFlagEstopClear
  {
    SafetyController sc;
    send_cmd(sc, 50, 50, 100, kCmdFlagEstopLatch, 100);
    auto m1 = sc.step(120, 11800, 0);
    assert(m1.left_pct == 0);
    // Sending normal drive with bit0 == 0 must stay latched!
    send_cmd(sc, 50, 50, 100, kCmdFlagAutoUnjamEn, 150);
    auto m2 = sc.step(160, 11800, 0);
    assert(m2.left_pct == 0);
    assert((sc.build_telemetry().status_flags & kStatusEstopLatched) != 0);
    // Explicit clear unlatches
    send_cmd(sc, 0, 0, 0, kCmdFlagEstopClear, 200);
    sc.step(210, 11800, 0);
    assert((sc.build_telemetry().status_flags & kStatusEstopLatched) == 0);
  }

  // 3. Battery 1000 ms sag dwell + 10.5 V latch + NO broken-wire vbat<3V bypass (R11)
  {
    SafetyController sc;
    send_cmd(sc, 50, 50, 0, 0, 1000);
    // Brief 600 ms sag to 9.7 V must NOT trip (keep 250 ms BLE watchdog fed)
    auto m1 = sc.step(1200, 9700, 0);
    assert(m1.left_pct == 50);
    send_cmd(sc, 50, 50, 0, 0, 1400);
    sc.step(1400, 9700, 0);
    send_cmd(sc, 50, 50, 0, 0, 1600);
    auto m2 = sc.step(1600, 9700, 0);
    assert(m2.left_pct == 50);
    // Sustained >1000 ms sag (1200 -> 2250 ms) trips and latches even if voltage rebounds to 10.2 V
    for (uint32_t t = 1800; t <= 2200; t += 200) {
      send_cmd(sc, 50, 50, 0, 0, t);
      sc.step(t, 9700, 0);
    }
    send_cmd(sc, 50, 50, 0, 0, 2250);
    auto m3 = sc.step(2250, 9700, 0);
    assert(m3.left_pct == 0);
    send_cmd(sc, 50, 50, 0, 0, 2400);
    auto m4 = sc.step(2400, 10200, 0);
    assert(m4.left_pct == 0);
    // Broken divider wire (0 mV) must ALSO trip cutoff in normal mode!
    SafetyController sc_broken;
    send_cmd(sc_broken, 50, 50, 0, 0, 1000);
    sc_broken.step(1000, 0, 0);
    for (uint32_t t = 1200; t <= 2000; t += 200) {
      send_cmd(sc_broken, 50, 50, 0, 0, t);
      sc_broken.step(t, 0, 0);
    }
    send_cmd(sc_broken, 50, 50, 0, 0, 2100);
    auto mb = sc_broken.step(2100, 0, 0);
    assert(mb.left_pct == 0);
    assert((sc_broken.build_telemetry().status_flags & kStatusLowBattLatched) != 0);
  }

  // 4. Idempotent reset_epoch & full-basket vs chute-jam disambiguation (R11, R14)
  {
    SafetyController sc(false, 10);
    for (int i = 0; i < 8; i++) {
      send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, 1000 + i * 200);
      sc.step(1000 + i * 200, 11800, kSwThroatIr);
      sc.step(1050 + i * 200, 11800, 0);
    }
    // At 8/10 balls (80% cap), sustained throat block reports BASKET_FULL, NOT CHUTE_JAM
    for (uint32_t t = 3000; t <= 5000; t += 200) {
      send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, t);
      sc.step(t, 11800, kSwThroatIr);
    }
    send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, 5100);
    sc.step(5100, 11800, kSwThroatIr);
    auto t = sc.build_telemetry();
    assert((t.status_flags & kStatusBasketFull) != 0);
    assert((t.status_flags & kStatusChuteJam) == 0);

    // Toggle reset_epoch -> clears ball_count & echoes ack; repeated packet stays 0
    send_cmd(sc, 0, 0, 0, kCmdFlagResetEpoch, 5200);
    sc.step(5210, 11800, 0);
    auto t2 = sc.build_telemetry();
    assert(t2.ball_count == 0 && (t2.status_flags & kStatusResetEpochAck) != 0);
  }

  // 5. 180 ms IR ball-count debounce & instant urgent telemetry flagging
  {
    SafetyController sc;
    send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, 1000);
    sc.step(1000, 11800, 0);
    sc.build_telemetry();
    assert(!sc.has_urgent_telem());

    // First real ball at t=1050 -> increments count to 1 & flags urgent telem
    sc.step(1050, 11800, kSwThroatIr);
    assert(sc.has_urgent_telem());
    assert(sc.build_telemetry().ball_count == 1);
    assert(!sc.has_urgent_telem());

    // Flutter/bounce 40 ms later (t=1090) must NOT double-count!
    sc.step(1070, 11800, 0);
    sc.step(1090, 11800, kSwThroatIr);
    assert(sc.build_telemetry().ball_count == 1);

    // Second real ball >180 ms later (t=1300) increments to 2
    sc.step(1200, 11800, 0);
    send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, 1300);
    sc.step(1300, 11800, kSwThroatIr);
    assert(sc.build_telemetry().ball_count == 2);

    // Arm switch hit immediately sets urgent telem flag for low-latency bump reflex
    sc.step(1320, 11800, kSwLeftArm);
    assert(sc.has_urgent_telem());
  }

  // 6. Leaf-on-IR NEVER bricks drive; INA219 low current sets kStatusIrFouled & keeps drive+intake live,
  //    while real stall (or no-INA219 jam) latches kStatusChuteJam cutting ONLY intake_pct = 0!
  {
    // Part A: Leaf fouling IR (INA219 = 450 mA < 1200 mA -> belt spinning freely!)
    SafetyController sc_leaf;
    uint32_t t = 1000;
    MotorOut out{};
    for (int step = 0; step < 60; step++, t += 200) {
      send_cmd(sc_leaf, 60, 60, 100, kCmdFlagAutoUnjamEn, t);
      out = sc_leaf.step(t, 11800, kSwThroatIr, 450);
    }
    auto telem = sc_leaf.build_telemetry();
    assert((telem.status_flags & kStatusIrFouled) != 0);
    assert((telem.status_flags & kStatusChuteJam) == 0);
    assert(out.left_pct == 60 && out.right_pct == 60 && out.intake_pct == 100);
    const uint8_t count_before = telem.ball_count;
    // While ir_fouled_, toggling IR briefly (< 1000 ms) must NOT increment ball_count
    send_cmd(sc_leaf, 60, 60, 100, kCmdFlagAutoUnjamEn, t);
    sc_leaf.step(t, 11800, 0, 450);
    t += 200;
    send_cmd(sc_leaf, 60, 60, 100, kCmdFlagAutoUnjamEn, t);
    sc_leaf.step(t, 11800, kSwThroatIr, 450);
    assert(sc_leaf.build_telemetry().ball_count == count_before);
    // Clean IR open for >= 1000 ms auto-clears ir_fouled_
    for (int i = 0; i < 6; i++, t += 200) {
      send_cmd(sc_leaf, 60, 60, 100, kCmdFlagAutoUnjamEn, t);
      sc_leaf.step(t, 11800, 0, 450);
    }
    assert((sc_leaf.build_telemetry().status_flags & kStatusIrFouled) == 0);

    // Part B: Real belt stall (INA219 = 2100 mA >= 1800 mA for > 400 ms) -> latches kStatusChuteJam,
    // cuts ONLY intake_pct = 0 while DRIVE keeps running!
    SafetyController sc_stall;
    t = 1000;
    for (int step = 0; step < 30; step++, t += 200) {
      send_cmd(sc_stall, 55, 55, 100, kCmdFlagAutoUnjamEn, t);
      out = sc_stall.step(t, 11800, 0, 2100);
    }
    auto ts = sc_stall.build_telemetry();
    assert((ts.status_flags & kStatusChuteJam) != 0);
    assert(out.intake_pct == 0);
    assert(out.left_pct == 55 && out.right_pct == 55);
  }

  // 7. Net reel-in protection: abort/forbid reverse unjam (-80%) whenever KW11 or radar is active
  {
    SafetyController sc;
    uint32_t t = 1000;
    MotorOut out{};
    // Block IR for 2000 ms -> enters reverse unjam (-80%)
    for (int i = 0; i <= 10; i++, t += 200) {
      send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, t);
      out = sc.step(t, 11800, kSwThroatIr);
    }
    assert(out.intake_pct == -80);
    // KW11 arm switch activates against net -> MUST abort reverse unjam immediately!
    send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, t);
    out = sc.step(t, 11800, kSwThroatIr | kSwLeftArm);
    assert(out.intake_pct == 0);

    // Radar close active when IR reaches 2000 ms -> MUST forbid reverse unjam!
    SafetyController sc_radar;
    t = 1000;
    for (int i = 0; i <= 12; i++, t += 200) {
      send_cmd(sc_radar, 40, 40, 100, kCmdFlagAutoUnjamEn, t);
      out = sc_radar.step(t, 11800, kSwThroatIr | kSwRadarClose);
      assert(out.intake_pct == 0);
    }

    // Belt motor stalled (>=1800 mA for >=400 ms) against active KW11 (net snag, clear IR) -> MUST cut intake to 0!
    SafetyController sc_net_stall;
    t = 1000;
    for (int i = 0; i <= 3; i++, t += 200) {
      send_cmd(sc_net_stall, 40, 40, 100, kCmdFlagAutoUnjamEn, t);
      out = sc_net_stall.step(t, 11800, kSwLeftArm, 2100);
    }
    assert(out.intake_pct == 0);
  }

  // 8. Stuck-KW11 quarantine (>=3000 ms) + auto-clear (>=1000 ms open) + Basket interlock + Radar veto
  {
    SafetyController sc;
    uint32_t t = 1000;
    for (int i = 0; i <= 15; i++, t += 200) {
      send_cmd(sc, 50, 50, 100, kCmdFlagAutoUnjamEn, t);
      sc.step(t, 11800, kSwLeftArm);
    }
    auto tq = sc.build_telemetry();
    assert((tq.status_flags & kStatusSwQuarantined) != 0);
    assert((tq.switch_mask & kSwLeftArm) == 0); // Quarantined pin masked out of telemetry!

    // Release stuck left switch for >= 1000 ms -> quarantine auto-clears
    for (int i = 0; i < 6; i++, t += 200) {
      send_cmd(sc, 50, 50, 100, kCmdFlagAutoUnjamEn, t);
      sc.step(t, 11800, 0);
    }
    assert((sc.build_telemetry().status_flags & kStatusSwQuarantined) == 0);

    // Basket / kickstand open -> immediate hard MotorOut{0, 0, 0}
    send_cmd(sc, 80, 80, 100, kCmdFlagAutoUnjamEn, t);
    auto mb = sc.step(t, 11800, kSwBasketOrStandOpen);
    assert(mb.left_pct == 0 && mb.right_pct == 0 && mb.intake_pct == 0);

    // Radar close veto -> clamps forward drive <= 0 & intake=0 immediately, allows clean reverse!
    t += 200;
    send_cmd(sc, 70, 70, 100, kCmdFlagAutoUnjamEn, t);
    sc.step(t, 11800, 0);
    t += 50;
    send_cmd(sc, 70, 70, 100, kCmdFlagAutoUnjamEn, t);
    auto mr_fwd = sc.step(t, 11800, kSwRadarClose);
    assert(mr_fwd.left_pct == 0 && mr_fwd.right_pct == 0 && mr_fwd.intake_pct == 0);

    t += 100;
    send_cmd(sc, -50, -50, 100, kCmdFlagAutoUnjamEn, t);
    auto mr_rev = sc.step(t, 11800, kSwRadarClose);
    assert(mr_rev.left_pct == -50 && mr_rev.right_pct == -50 && mr_rev.intake_pct == 0);
  }

  // 9. 250 ms watchdog + 200 ms accel / 150 ms brake slew ramp + instant ESTOP/watchdog bypass
  {
    SafetyController sc;
    send_cmd(sc, 0, 0, 0, kCmdFlagAutoUnjamEn, 1000);
    sc.step(1000, 11800, 0);

    // Accel 0 -> 100% over 200 ms: +25% @ 50 ms, +50% @ 100 ms, +100% @ 200 ms
    send_cmd(sc, 100, 100, 0, kCmdFlagAutoUnjamEn, 1050);
    auto a1 = sc.step(1050, 11800, 0);
    assert(a1.left_pct == 25 && a1.right_pct == 25);
    send_cmd(sc, 100, 100, 0, kCmdFlagAutoUnjamEn, 1100);
    auto a2 = sc.step(1100, 11800, 0);
    assert(a2.left_pct == 50 && a2.right_pct == 50);
    send_cmd(sc, 100, 100, 0, kCmdFlagAutoUnjamEn, 1200);
    auto a3 = sc.step(1200, 11800, 0);
    assert(a3.left_pct == 100 && a3.right_pct == 100);

    // Brake 100% -> 0% over 150 ms: 50% @ 75 ms, 0% @ 150 ms
    send_cmd(sc, 0, 0, 0, kCmdFlagAutoUnjamEn, 1275);
    auto b1 = sc.step(1275, 11800, 0);
    assert(b1.left_pct == 50 && b1.right_pct == 50);
    send_cmd(sc, 0, 0, 0, kCmdFlagAutoUnjamEn, 1350);
    auto b2 = sc.step(1350, 11800, 0);
    assert(b2.left_pct == 0 && b2.right_pct == 0);

    // Ramp back up, then verify instant 1-tick bypass on 250 ms watchdog expiry
    send_cmd(sc, 80, 80, 100, kCmdFlagAutoUnjamEn, 1550);
    auto up = sc.step(1550, 11800, 0);
    assert(up.left_pct == 80);
    auto ok240 = sc.step(1790, 11800, 0);
    assert(ok240.left_pct == 80);
    auto trip260 = sc.step(1810, 11800, 0);
    assert(trip260.left_pct == 0 && trip260.right_pct == 0 && trip260.intake_pct == 0);
  }

  // 10. V9-Compact-Peak 18V/3S pack auto-detect LVC + INA219 virtual drive bump (kSwCurrentBump)
  {
    // 18V tool pack boot (19.6 V) -> LVC 15.5 V / recover 16.5 V
    SafetyController sc18(false, kV9BasketCapacity);
    sc18.configure_battery_pack(19600);
    assert(sc18.is_18v_pack());
    assert(sc18.batt_cutoff_mv() == 15500 && sc18.batt_recover_mv() == 16500);
    for (uint32_t t = 1000; t <= 2200; t += 200) {
      send_cmd(sc18, 60, 60, 100, kCmdFlagAutoUnjamEn, t);
      sc18.step(t, 15200, 0);
    }
    auto m_cut = sc18.step(2250, 15200, 0);
    assert(m_cut.left_pct == 0 && m_cut.intake_pct == 0);
    assert((sc18.build_telemetry().status_flags & kStatusLowBattLatched) != 0);
    // Rebound to 16.0 V stays latched; >= 16.5 V recovers
    send_cmd(sc18, 60, 60, 100, kCmdFlagAutoUnjamEn, 2400);
    assert(sc18.step(2400, 16000, 0).left_pct == 0);
    send_cmd(sc18, 60, 60, 100, kCmdFlagAutoUnjamEn, 2600);
    assert(sc18.step(2600, 16600, 0).left_pct > 0);
    assert((sc18.build_telemetry().status_flags & kStatusLowBattLatched) == 0);

    // 3S LiPo boot (12.1 V) -> LVC 9.9 V / recover 10.5 V
    SafetyController sc3s(false, kV9BasketCapacity);
    sc3s.configure_battery_pack(12100);
    assert(!sc3s.is_18v_pack());
    assert(sc3s.batt_cutoff_mv() == 9900 && sc3s.batt_recover_mv() == 10500);

    // INA219 virtual drive bump: total_ma >= 5500 mA for >= 250 ms sets kSwCurrentBump
    send_cmd(sc3s, 60, 60, 100, kCmdFlagAutoUnjamEn, 1000);
    sc3s.step(1000, 11800, 0, 0, 5600);
    assert((sc3s.build_telemetry().switch_mask & kSwCurrentBump) == 0);
    send_cmd(sc3s, 60, 60, 100, kCmdFlagAutoUnjamEn, 1200);
    sc3s.step(1200, 11800, 0, 0, 5600);
    assert((sc3s.build_telemetry().switch_mask & kSwCurrentBump) == 0);
    send_cmd(sc3s, 60, 60, 100, kCmdFlagAutoUnjamEn, 1300);
    sc3s.step(1300, 11800, 0, 0, 5600);
    assert(sc3s.has_urgent_telem());
    assert((sc3s.build_telemetry().switch_mask & kSwCurrentBump) != 0);
  }

  // 11. V9-Compact-Peak 8-byte ToF TELEM encoder, VL53L1X mm->cm clamp, 82k/10k ADC & LD2410C frames
  {
    TelemState ts{19450, kSwRadarClose, 12, kStatusResetEpochAck, 7};
    uint8_t buf8[8] = {};
    SafetyController::encode_telemetry_with_tof(
        ts, tof_mm_to_telem_cm(426, true), tof_mm_to_telem_cm(2900, true), buf8);
    assert(buf8[0] == (19450 & 0xFF) && buf8[1] == ((19450 >> 8) & 0xFF));
    assert(buf8[2] == kSwRadarClose && buf8[3] == 12);
    assert(buf8[4] == kStatusResetEpochAck && buf8[5] == 7);
    assert(buf8[6] == 43);  // 426 mm -> 43 cm
    assert(buf8[7] == 0);   // > 2500 mm -> 0 (OOR)
    assert(tof_mm_to_telem_cm(30, true) == 0);    // < 40 mm invalid
    assert(tof_mm_to_telem_cm(400, false) == 0);  // invalid/timeout

    // 82k/10k divider: 21.0 V -> 2282.6 mV at GPIO 34 -> ~21000 mV decoded
    const uint16_t vbat_21v = adc_mv_to_vbat_mv(2282.6f, kV9DividerRatio);
    assert(vbat_21v >= 20990 && vbat_21v <= 21010);

    // LD2410C frame header/trailer sanity
    assert(kLd2410CmdSetFineGate020m[0] == 0xFD && kLd2410CmdSetFineGate020m[6] == 0xAA);
    assert(kLd2410CmdSetVeto060m[6] == 0x60 && kLd2410CmdSetVeto060m[10] == 0x03 &&
           kLd2410CmdSetVeto060m[16] == 0x03);
  }

  // 12. V10-Low-Fixed 4S 12.8V LiFePO4 auto-detect (13.6-14.6 V full charge must NOT trip 18V LVC!)
  {
    SafetyController sc_lfp(false, kV9BasketCapacity);
    sc_lfp.configure_battery_pack(14200);
    assert(!sc_lfp.is_18v_pack());
    assert(sc_lfp.is_lifepo4_pack());
    assert(sc_lfp.batt_cutoff_mv() == 10800 && sc_lfp.batt_recover_mv() == 11400);
    // Nominal 12.8 V runs cleanly without false LVC
    for (uint32_t t = 1000; t <= 2400; t += 200) {
      send_cmd(sc_lfp, 60, 60, 100, kCmdFlagAutoUnjamEn, t);
      auto m_ok = sc_lfp.step(t, 12800, 0);
      assert(m_ok.intake_pct == 100);
      if (t > 1000) assert(m_ok.left_pct > 0);
    }
    assert((sc_lfp.build_telemetry().status_flags & kStatusLowBattLatched) == 0);
    // Sustained >1000 ms sag < 10.8 V trips & latches until >= 11.4 V
    for (uint32_t t = 2600; t <= 3800; t += 200) {
      send_cmd(sc_lfp, 60, 60, 100, kCmdFlagAutoUnjamEn, t);
      sc_lfp.step(t, 10600, 0);
    }
    assert(sc_lfp.step(3850, 10600, 0).left_pct == 0);
    assert((sc_lfp.build_telemetry().status_flags & kStatusLowBattLatched) != 0);
    send_cmd(sc_lfp, 60, 60, 100, kCmdFlagAutoUnjamEn, 4000);
    assert(sc_lfp.step(4000, 11100, 0).left_pct == 0);
    send_cmd(sc_lfp, 60, 60, 100, kCmdFlagAutoUnjamEn, 4200);
    assert(sc_lfp.step(4200, 11500, 0).left_pct > 0);
    assert((sc_lfp.build_telemetry().status_flags & kStatusLowBattLatched) == 0);
  }

  std::printf("ESP32 SafetyController C++ tests: ALL 12 SUITES PASSED\n");
  return 0;
}
