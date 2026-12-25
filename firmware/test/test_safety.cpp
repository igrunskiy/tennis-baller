#include <cassert>
#include <cstdio>

#include "../include/tennisbot_safety.h"
#include "../include/tennisbot_v9_hw.h"
#include "../include/tennisbot_vesc.h"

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

    // Explicit stealth creep (drive <= 45%, intake <= 55%) IS allowed (clamped <= 30% / 50%) so fences/nets are pickable!
    t += 100;
    send_cmd(sc, 35, 35, 50, kCmdFlagAutoUnjamEn, t);
    sc.step(t, 11800, kSwRadarClose);
    t += 200;
    send_cmd(sc, 35, 35, 50, kCmdFlagAutoUnjamEn, t);
    auto mr_creep = sc.step(t, 11800, kSwRadarClose);
    assert(mr_creep.left_pct == 30 && mr_creep.right_pct == 30 && mr_creep.intake_pct == 50);

    // Unthrottled roller (100%) even at low speed still hard-cuts to 0!
    t += 50;
    send_cmd(sc, 30, 30, 100, kCmdFlagAutoUnjamEn, t);
    auto mr_unthrot = sc.step(t, 11800, kSwRadarClose);
    assert(mr_unthrot.left_pct == 0 && mr_unthrot.right_pct == 0 && mr_unthrot.intake_pct == 0);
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

  // 13. V10-Low-Fixed v3.2 Option A Hall encoders (GPIO 36/39), 12-byte TELEM, stall bump & MVP fallback
  {
    WheelEncoderTracker enc;
    // Graceful unpopulated fallback: 0 ticks since boot -> NEVER reports live or false wheel stall!
    for (uint32_t t = 100; t <= 1200; t += 50) {
      enc.update(t, 0, 0, 65, 65);
      assert(!enc.has_encoder_feedback());
      assert(!enc.wheel_stalled());
    }

    // Forward, reverse, pivot, and <=250 ms coasting sign attribution
    enc.update(1300, 10, 12, 60, 60);    // +10, +12
    assert(enc.has_encoder_feedback());
    enc.update(1350, 4, 3, 0, 0);        // coast forward (+4, +3) within 250 ms
    enc.update(1400, 8, 9, -50, 50);     // pivot left (-8, +9)
    enc.update(1450, 2, 2, 0, 0);        // coast pivot (-2, +2) within 250 ms
    int16_t dl = 0, dr = 0;
    enc.consume_telem_deltas(dl, dr);
    assert(dl == (10 + 4 - 8 - 2));      // +4
    assert(dr == (12 + 3 + 9 + 2));      // +26

    // Reverse negative int16_le round-trip in 12-byte TELEM (with Day-1 MVP tof=0,0)
    enc.update(1500, 120, 95, -70, -70);
    enc.consume_telem_deltas(dl, dr);
    assert(dl == -120 && dr == -95);
    TelemState ts{18450, kSwRadarClose, 0, kStatusResetEpochAck, 11};
    uint8_t buf12[kTelemLenV32] = {};
    SafetyController::encode_telemetry_with_tof_and_enc(ts, 0, 0, dl, dr, buf12);
    assert(buf12[6] == 0 && buf12[7] == 0);
    const int16_t dec_l = static_cast<int16_t>(
        static_cast<uint16_t>(buf12[8]) | (static_cast<uint16_t>(buf12[9]) << 8));
    const int16_t dec_r = static_cast<int16_t>(
        static_cast<uint16_t>(buf12[10]) | (static_cast<uint16_t>(buf12[11]) << 8));
    assert(dec_l == -120 && dec_r == -95);

    // Saturation clamping to int16_t bounds
    enc.update(1600, 40000, 40000, -80, 80);
    enc.consume_telem_deltas(dl, dr);
    assert(dl == -32768 && dr == 32767);

    // Live encoder wheel-stall virtual bumper (>= 350 ms at |cmd| >= 40% with 0 ticks -> kSwCurrentBump)
    SafetyController sc_mvp(false, kV9BasketCapacity);
    sc_mvp.configure_battery_pack(19400);  // Ryobi 18V ONE+ MVP pack
    assert(sc_mvp.is_18v_pack());
    send_cmd(sc_mvp, 60, 60, 100, kCmdFlagAutoUnjamEn, 2000);
    sc_mvp.step(2000, 19200, 0, 0, 0, false);
    sc_mvp.build_telemetry();

    enc.update(2000, 0, 5, 60, 60);  // left wheel stalled at t=2000, right still rolling
    assert(!enc.wheel_stalled());
    enc.update(2300, 0, 5, 60, 60);  // 300 ms < 350 ms
    assert(!enc.wheel_stalled());
    enc.update(2360, 0, 5, 60, 60);  // 360 ms >= 350 ms -> stall!
    assert(enc.wheel_stalled());

    send_cmd(sc_mvp, 60, 60, 100, kCmdFlagAutoUnjamEn, 2360);
    sc_mvp.step(2360, 19200, 0, 0, 0, enc.wheel_stalled());
    assert(sc_mvp.has_urgent_telem());
    assert((sc_mvp.build_telemetry().switch_mask & kSwCurrentBump) != 0);

    // Resume ticks immediately clears stall
    enc.update(2400, 3, 5, 60, 60);
    assert(!enc.wheel_stalled());
  }

  // 14. WheelVelocityPI closed-loop load compensation & safety invariants
  {
    WheelVelocityPI pi;
    // Unpopulated encoders -> exact open-loop passthrough
    assert(pi.step_channel(55, 0, 10, false, false, true) == 55);
    assert(pi.step_channel(-40, 0, 10, false, false, false) == -40);

    // Heavy 75-ball load sag: cmd=50% (~187 ticks/s target on 90 CPR Hall hub), wheel only yields 1 tick / 10 ms (100 ticks/s)
    int8_t last_out = 50;
    for (int i = 0; i < 40; i++) {
      last_out = pi.step_channel(50, 1, 10, true, false, true);
    }
    assert(last_out > 55 && last_out <= 75);  // boosted smoothly, bounded by +25% max trim

    // 0% safety stop immediately returns 0% and resets integrator
    assert(pi.step_channel(0, 0, 10, true, false, true) == 0);
    // Fresh restart after reset starts near baseline without stale windup
    const int8_t fresh = pi.step_channel(50, 2, 10, true, false, true);
    assert(fresh >= 45 && fresh <= 60);

    // Never flips sign even on steep downhill overshoot
    const int8_t over = pi.step_channel(10, 40, 10, true, false, true);
    assert(over >= 1 && over <= 10);
    const int8_t over_rev = pi.step_channel(-10, -40, 10, true, false, false);
    assert(over_rev <= -1 && over_rev >= -10);

    // Stalled wheel freezes integrator (no runaway windup against wall)
    pi.reset();
    const int8_t s1 = pi.step_channel(50, 0, 10, true, true, true);
    int8_t s_after = s1;
    for (int i = 0; i < 100; i++) {
      s_after = pi.step_channel(50, 0, 10, true, true, true);
    }
    assert(s_after == s1);
  }

  // 15. HLK-LD2410C UART2 frame parser + Net-vs-Fence radar reflex + 450 ms min-range hold
  {
    Ld2410Parser parser;
    assert(!parser.is_live(100));
    assert(parser.distance_cm(100) == 0);

    // Build a valid 23-byte normal-mode LD2410C frame reporting 32 cm stationary/detected target
    auto feed_frame = [&](uint16_t dist_cm, uint8_t state, uint32_t t_ms) {
      const uint8_t frame[23] = {
          0xF4, 0xF3, 0xF2, 0xF1, 0x0D, 0x00, 0x02, 0xAA,
          state,
          static_cast<uint8_t>(dist_cm & 0xFF), static_cast<uint8_t>(dist_cm >> 8), 80,
          static_cast<uint8_t>(dist_cm & 0xFF), static_cast<uint8_t>(dist_cm >> 8), 90,
          static_cast<uint8_t>(dist_cm & 0xFF), static_cast<uint8_t>(dist_cm >> 8),
          0x55, 0x00, 0xF8, 0xF7, 0xF6, 0xF5,
      };
      for (uint8_t b : frame) parser.feed(b, t_ms);
    };

    // Feed garbage prefix + valid 32 cm frame
    parser.feed(0xDE, 100);
    parser.feed(0xAD, 100);
    feed_frame(32, 0x03, 100);
    assert(parser.is_live(100));
    assert(parser.distance_cm(100) == 32);

    // Staleness timeout after 500 ms
    assert(!parser.is_live(700));
    assert(parser.distance_cm(700) == 0);

    // Net-vs-Fence reflex in SafetyController:
    SafetyController sc(false, 30);
    // Solid fence: radar=32 cm AND ToF_L=40 cm -> full speed sweep allowed (no 22% crawl!)
    send_cmd(sc, 65, 65, 100, kCmdFlagAutoUnjamEn, 1000);
    MotorOut m_fence{};
    for (uint32_t t = 1010; t <= 1250; t += 10) {
      send_cmd(sc, 65, 65, 100, kCmdFlagAutoUnjamEn, t);
      m_fence = sc.step(t, 12800, kSwRadarClose, 350, 0, false, 32, 40, 0, true);
    }
    assert(m_fence.left_pct >= 60 && m_fence.intake_pct == 100);

    // See-through net (32 cm, ToF=0): soft-clamps to net-safe stealth (<=22% drive, 50% intake) without dead-stopping oblique fences
    send_cmd(sc, 65, 65, 100, kCmdFlagAutoUnjamEn, 1300);
    const MotorOut m_net_soft = sc.step(1300, 12800, kSwRadarClose, 350, 0, false, 32, 0, 0, true);
    assert(m_net_soft.left_pct <= 22 && m_net_soft.right_pct <= 22 && m_net_soft.intake_pct == 50);

    // Imminent <=18 cm collision with fast/100% cmd -> instant hard-cut!
    send_cmd(sc, 65, 65, 100, kCmdFlagAutoUnjamEn, 1350);
    const MotorOut m_net_cut = sc.step(1350, 12800, kSwRadarClose, 350, 0, false, 18, 0, 0, true);
    assert(m_net_cut.left_pct == 0 && m_net_cut.right_pct == 0 && m_net_cut.intake_pct == 0);

    // Min-range dropout (<15 cm -> radar_dist_cm=0) within 450 ms hold STILL protects net!
    send_cmd(sc, 35, 35, 50, kCmdFlagAutoUnjamEn, 1500);
    const MotorOut m_net_hold = sc.step(1500, 12800, 0, 350, 0, false, 0, 0, 0, true);
    assert(m_net_hold.left_pct <= 22 && m_net_hold.intake_pct == 50);
  }

  // 16. V10-Low v5.0 INA219 intake current-spike ball counter (throat IR dropped!)
  {
    SafetyController sc(false, 30);
    // Motor startup inrush (0..340 ms) MUST NOT count as a ball
    for (uint32_t t = 100; t <= 420; t += 20) {
      send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, t);
      const uint16_t ma = (t <= 240) ? 1200 : 340;
      sc.step(t, 12800, 0, ma);
    }
    assert(sc.build_telemetry().ball_count == 0);

    // Real 160 ms ball transit pulse (950 mA peak, <1800 mA stall) -> counts 1 ball!
    for (uint32_t t = 500; t <= 660; t += 20) {
      send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, t);
      sc.step(t, 12800, 0, 950);
    }
    send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, 680);
    sc.step(680, 12800, 0, 340);
    assert(sc.build_telemetry().ball_count == 1);

    // Hard stall (>=1800 mA) MUST NOT count as a ball
    for (uint32_t t = 1000; t <= 1160; t += 20) {
      send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, t);
      sc.step(t, 12800, 0, 1950);
    }
    send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, 1180);
    sc.step(1180, 12800, 0, 340);
    assert(sc.build_telemetry().ball_count == 1);

    // Dual-sensor bot (throat IR + INA219) MUST NOT double-count the same ball!
    send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, 1500);
    sc.step(1500, 12800, kSwThroatIr, 950);
    for (uint32_t t = 1520; t <= 1620; t += 20) {
      send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, t);
      sc.step(t, 12800, 0, 950);
    }
    send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, 1640);
    sc.step(1640, 12800, 0, 340);
    assert(sc.build_telemetry().ball_count == 2);
  }

  // Suite 17: Rev R 2x AS5600 wing-flex zero-tare, 0/360 wraparound, 0xFF fault, and 14-byte BLE TELEM
  {
    RevRWingFlexTracker wf(/*left_sign=*/1, /*right_sign=*/-1);
    assert(!wf.any_present());
    assert(wf.left_halfdeg() == kWingAngleFaultSentinel);
    assert(wf.right_halfdeg() == kWingAngleFaultSentinel);

    // Boot tare right near the 0/4095 wrap seam (4080 left, 20 right)
    wf.tare_left(4080, true);
    wf.tare_right(20, true);
    assert(wf.any_present());
    assert(wf.left_halfdeg() == 0 && wf.right_halfdeg() == 0);

    // Left deflects +10.0 deg across 4095 -> 0 wrap (~114 counts: (4080 + 114) % 4096 = 98)
    // Right deflects +24.0 deg in mirrored (-1) direction across 0 -> 4095 wrap (~273 counts: (20 - 273 + 4096) = 3843)
    wf.update_left(98, true);
    wf.update_right(3843, true);
    assert(wf.left_halfdeg() == 20);   // 10.0 deg = 20 * 0.5 deg
    assert(wf.right_halfdeg() == 48);  // 24.0 deg = 48 * 0.5 deg

    // Fault on right sensor emits 0xFF sentinel while left remains valid
    wf.update_right(0, false);
    assert(wf.left_halfdeg() == 20);
    assert(wf.right_halfdeg() == kWingAngleFaultSentinel);

    // Encode 14-byte Rev R BLE telemetry and verify byte-exact layout
    TelemState ts{12850, kSwLeftArm, 14, 0, 7};
    uint8_t buf[kTelemLenRevR] = {};
    SafetyController::encode_telemetry_rev_r(ts, 42, 0, -12, 18, wf.left_halfdeg(), wf.right_halfdeg(), buf);
    assert(buf[6] == 42 && buf[7] == 0);
    assert(buf[12] == 20 && buf[13] == kWingAngleFaultSentinel);
  }

  // Suite 18: Rev Q 200 ms accel / 50 ms fast-brake drive slew + 20 Hz BLE + LiFePO4 mid-session restart
  {
    assert(kTelemPeriodMs == 50);

    // Mid-session 4S LiFePO4 restart at 20% SoC (12.5 V < 12.75 V) MUST keep 10.8 V / 11.4 V LVC!
    SafetyController sc_lfp_low(false, kV9BasketCapacity);
    sc_lfp_low.configure_battery_pack(12500, true);
    assert(!sc_lfp_low.is_18v_pack());
    assert(sc_lfp_low.is_lifepo4_pack());
    assert(sc_lfp_low.batt_cutoff_mv() == 10800 && sc_lfp_low.batt_recover_mv() == 11400);
    // 18V pack still overrides prefer_lifepo4_12v
    sc_lfp_low.configure_battery_pack(19600, true);
    assert(sc_lfp_low.is_18v_pack());
    assert(sc_lfp_low.batt_cutoff_mv() == 15500);

    DriveSlewLimiter slew;
    int8_t l = 0, r = 0;
    // 100 ms accel step from 0 -> 100% caps at +50% (0.5 %/ms)
    slew.step(100, -100, 100, false, l, r);
    assert(l == 50 && r == -50);
    // Another 100 ms reaches full +/-100%
    slew.step(100, -100, 100, false, l, r);
    assert(l == 100 && r == -100);
    // Fast brake toward 0% completes in 50 ms (no stacked 200 ms lag!)
    slew.step(0, 0, 50, false, l, r);
    assert(l == 0 && r == 0);
    // Emergency stop cuts to 0% immediately (0 ms delay)
    slew.step(100, -100, 100, false, l, r);
    slew.step(100, -100, 10, true, l, r);
    assert(l == 0 && r == 0);
  }

  // Suite 19: Rev Z11 Dual Mini VESC CRC-16/XMODEM, binary framing, CAN forward & parser resilience
  {
    const uint8_t check_vec[9] = {'1', '2', '3', '4', '5', '6', '7', '8', '9'};
    assert(vesc_crc16(check_vec, 9) == 0x31C3);

    uint8_t frame[32];
    const size_t n_rpm = vesc_build_set_rpm(1868, /*forward_can=*/false, 1, frame, sizeof(frame));
    assert(n_rpm == 10);
    assert(frame[0] == 0x02 && frame[1] == 5 && frame[2] == kVescCommSetRpm && frame[9] == 0x03);

    VescPacketParser parser;
    // Feed leading garbage bytes -> parser recovers cleanly on real frame
    assert(!parser.feed(0xAA));
    assert(!parser.feed(0xFF));
    bool got = false;
    for (size_t i = 0; i < n_rpm; ++i) {
      got = parser.feed(frame[i]);
    }
    assert(got && parser.payload_len() == 5);
    assert(parser.payload()[0] == kVescCommSetRpm);
    assert(vesc_get_be32(&parser.payload()[1]) == 1868);

    // Corrupted CRC MUST be rejected
    frame[7] ^= 0x01;
    got = false;
    for (size_t i = 0; i < n_rpm; ++i) got = parser.feed(frame[i]);
    assert(!got);

    // CAN-forwarded Right hub command wraps inner payload with [COMM_FORWARD_CAN, can_id]
    const size_t n_can = vesc_build_set_rpm(-1868, /*forward_can=*/true, 1, frame, sizeof(frame));
    assert(n_can == 12);
    got = false;
    for (size_t i = 0; i < n_can; ++i) got = parser.feed(frame[i]);
    assert(got && parser.payload_len() == 7);
    assert(parser.payload()[0] == kVescCommForwardCan && parser.payload()[1] == 1);
    assert(parser.payload()[2] == kVescCommSetRpm && vesc_get_be32(&parser.payload()[3]) == -1868);
  }

  // Suite 20: Rev Z11 VescDualDriver FOC ERPM, active brake + park release, true 2-direction rollback & stall
  {
    auto make_values_frame = [](int32_t erpm, int32_t tach, int16_t vin_x10, int32_t motor_curr_x100,
                                uint8_t fault, uint8_t* out, size_t cap) -> size_t {
      uint8_t p[54] = {};
      p[0] = kVescCommGetValues;
      vesc_put_be32(&p[5], motor_curr_x100);
      vesc_put_be32(&p[23], erpm);
      p[27] = static_cast<uint8_t>((vin_x10 >> 8) & 0xFF);
      p[28] = static_cast<uint8_t>(vin_x10 & 0xFF);
      vesc_put_be32(&p[45], tach);
      vesc_put_be32(&p[49], tach >= 0 ? tach : -tach);
      p[53] = fault;
      return vesc_pack_frame(p, sizeof(p), out, cap);
    };

    VescDualDriver vesc(kVescRightCanId, /*invert_left=*/false, /*invert_right=*/true);
    // Unpopulated USB bench: no feedback -> NEVER false wheel stall
    assert(!vesc.has_feedback() && !vesc.wheel_stalled());

    // 100% forward -> Left +3737 ERPM direct, Right -3737 ERPM (mirrored hub!) over CAN ID 1
    uint8_t tx[32];
    const size_t n_drv = vesc.build_drive_frames(100, 100, false, 1000, tx, sizeof(tx));
    assert(n_drv == 22);  // 10B direct + 12B CAN-forwarded
    VescPacketParser p;
    size_t idx = 0;
    while (idx < n_drv && !p.feed(tx[idx++])) {}
    assert(p.payload_len() == 5 && p.payload()[0] == kVescCommSetRpm);
    const int32_t erpm_l = vesc_get_be32(&p.payload()[1]);
    assert(erpm_l >= 3730 && erpm_l <= 3745);
    while (idx < n_drv && !p.feed(tx[idx++])) {}
    assert(p.payload_len() == 7 && p.payload()[0] == kVescCommForwardCan && p.payload()[1] == 1);
    assert(p.payload()[2] == kVescCommSetRpm && vesc_get_be32(&p.payload()[3]) == -erpm_l);

    // Alternating poll + true 2-direction tachometer:
    // Baseline L=1000, R=-2000 (mirrored raw -> +2000 logical)
    uint8_t poll[16], rx[80];
    assert(vesc.build_next_poll_frame(1010, poll, sizeof(poll)) == 6);  // Left direct
    // In-flight poll suppresses premature second poll
    assert(vesc.build_next_poll_frame(1020, poll, sizeof(poll)) == 0);
    size_t n_rx = make_values_frame(900, 1000, 132, 150, 0, rx, sizeof(rx));
    for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], 1020);
    assert(vesc.build_next_poll_frame(1025, poll, sizeof(poll)) == 8);  // Right CAN
    n_rx = make_values_frame(-900, -2000, 132, 150, 0, rx, sizeof(rx));
    for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], 1030);
    int16_t dl = 99, dr = 99;
    vesc.consume_telem_deltas(dl, dr);
    assert(dl == 0 && dr == 0);  // First sample establishes baseline cleanly
    assert(vesc.has_feedback() && vesc.is_online(1035));
    assert(vesc.v_in_mv() == 13200 && vesc.total_motor_current_ma() == 3000);

    // Forward 1 full rev (+90 ticks L, raw -90 ticks R -> +90 logical R!)
    assert(vesc.build_next_poll_frame(1050, poll, sizeof(poll)) == 6);
    n_rx = make_values_frame(900, 1090, 132, 120, 0, rx, sizeof(rx));
    for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], 1055);
    assert(vesc.build_next_poll_frame(1060, poll, sizeof(poll)) == 8);
    n_rx = make_values_frame(-900, -2090, 132, 120, 0, rx, sizeof(rx));
    for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], 1065);
    vesc.consume_telem_deltas(dl, dr);
    assert(dl == 90 && dr == 90);

    // True 2-direction slope rollback: EVEN WHILE commanding forward, rolling backward reports NEGATIVE ticks!
    assert(vesc.build_next_poll_frame(1080, poll, sizeof(poll)) == 6);
    n_rx = make_values_frame(-120, 1078, 132, 50, 0, rx, sizeof(rx));  // -12 ticks L
    for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], 1085);
    assert(vesc.build_next_poll_frame(1090, poll, sizeof(poll)) == 8);
    n_rx = make_values_frame(120, -2078, 132, 50, 0, rx, sizeof(rx));  // raw +12 -> -12 logical R
    for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], 1095);
    vesc.consume_telem_deltas(dl, dr);
    assert(dl == -12 && dr == -12);

    // VESC reboot spike guard (tach resets 1078 -> 5000): must NOT inject huge bogus jump
    assert(vesc.build_next_poll_frame(1110, poll, sizeof(poll)) == 6);
    n_rx = make_values_frame(0, 5000, 132, 0, 0, rx, sizeof(rx));
    for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], 1115);
    vesc.consume_telem_deltas(dl, dr);
    assert(dl == 0);

    // Poll timeout recovery: if Right VESC fails to reply within 40 ms, next poll advances cleanly to Left
    assert(vesc.build_next_poll_frame(1120, poll, sizeof(poll)) == 8);  // Right CAN
    assert(vesc.build_next_poll_frame(1140, poll, sizeof(poll)) == 0);  // Still waiting (20 ms < 40 ms)
    assert(vesc.build_next_poll_frame(1165, poll, sizeof(poll)) == 6);  // Timed out -> Left direct!

    // Safety cut while spinning sends 8.0 A active brake, then releases to 0.0 duty after stop dwell
    n_rx = make_values_frame(800, 5000, 132, 0, 0, rx, sizeof(rx));
    for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], 1170);
    const size_t n_brk = vesc.build_drive_frames(50, 50, /*safety_cut=*/true, 1200, tx, sizeof(tx));
    assert(n_brk == 22);
    p.reset();
    idx = 0;
    while (idx < n_brk && !p.feed(tx[idx++])) {}
    assert(p.payload()[0] == kVescCommSetCurrentBrake && vesc_get_be32(&p.payload()[1]) == 8000);

    // Wheel stops (erpm = 0) and dwells >= 150 ms -> releases cleanly to 0% duty (zero park draw)
    assert(vesc.build_next_poll_frame(1210, poll, sizeof(poll)) == 8);  // Right
    assert(vesc.build_next_poll_frame(1260, poll, sizeof(poll)) == 6);  // Left after timeout
    n_rx = make_values_frame(0, 5000, 132, 0, 0, rx, sizeof(rx));
    for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], 1265);
    const size_t n_park = vesc.build_drive_frames(0, 0, /*safety_cut=*/true, 1400, tx, sizeof(tx));
    p.reset();
    idx = 0;
    while (idx < n_park && !p.feed(tx[idx++])) {}
    assert(p.payload()[0] == kVescCommSetDuty && vesc_get_be32(&p.payload()[1]) == 0);

    // Stall detection: >= 25% command with 0 erpm & 0 tach delta for >= 400 ms trips wheel_stalled()
    vesc.build_drive_frames(60, 60, false, 1500, tx, sizeof(tx));
    for (uint32_t t = 1520; t <= 2000; t += 45) {
      // Force Left poll cleanly after each 45 ms timeout
      if (vesc.build_next_poll_frame(t, poll, sizeof(poll)) == 8) {
        // Right timed out next step; feed Left reply on next step
        n_rx = make_values_frame(0, -2078, 132, 200, 0, rx, sizeof(rx));
        for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], t + 5);
      } else {
        n_rx = make_values_frame(0, 5000, 132, 200, 0, rx, sizeof(rx));
        for (size_t i = 0; i < n_rx; ++i) vesc.feed_rx_byte(rx[i], t + 5);
      }
    }
    assert(vesc.wheel_stalled());
  }

  // 21. Rev Z15 VESC 12A virtual-bump threshold + hard-safety-stop vs normal idle pause
  {
    SafetyController sc_z15(false, kV10BasketCapacity);
    sc_z15.configure_battery_pack(13100, true);
    sc_z15.set_drive_bump_ma(12000);
    assert(sc_z15.drive_bump_ma() == 12000);

    // Normal idle pause (0, 0, 0) with live BLE heartbeat is NOT a hard safety stop
    send_cmd(sc_z15, 0, 0, 0, kCmdFlagAutoUnjamEn, 1000);
    sc_z15.step(1050, 13100, 0, 0, 0);
    assert(!sc_z15.is_hard_safety_stop());

    // 8500 mA loaded acceleration for 400 ms must NOT false-trip virtual bumper on VESC
    send_cmd(sc_z15, 80, 80, 100, kCmdFlagAutoUnjamEn, 1100);
    sc_z15.step(1150, 13100, 0, 0, 8500);
    send_cmd(sc_z15, 80, 80, 100, kCmdFlagAutoUnjamEn, 1300);
    sc_z15.step(1550, 13100, 0, 0, 8500);
    assert((sc_z15.build_telemetry().switch_mask & kSwCurrentBump) == 0);

    // Sustained 12500 mA for >= 250 ms MUST trip virtual bumper
    send_cmd(sc_z15, 80, 80, 100, kCmdFlagAutoUnjamEn, 1600);
    sc_z15.step(1600, 13100, 0, 0, 12500);
    send_cmd(sc_z15, 80, 80, 100, kCmdFlagAutoUnjamEn, 1800);
    sc_z15.step(1860, 13100, 0, 0, 12500);
    assert((sc_z15.build_telemetry().switch_mask & kSwCurrentBump) != 0);

    // BLE E-stop latch IS a hard safety stop (commands 8A emergency VESC brake)
    send_cmd(sc_z15, 0, 0, 0, kCmdFlagEstopLatch, 1900);
    sc_z15.step(1910, 13100, 0, 0, 0);
    assert(sc_z15.is_hard_safety_stop());
  }

  std::printf("ESP32 SafetyController C++ tests: ALL 21 SUITES PASSED\n");
  return 0;
}
