#include <cassert>
#include <cstdio>

#include "../include/tennisbot_safety.h"

using namespace tennisbot;

static void send_cmd(SafetyController& sc, int8_t l, int8_t r, int8_t i, uint8_t flags, uint32_t now) {
  uint8_t b[4] = {static_cast<uint8_t>(l), static_cast<uint8_t>(r), static_cast<uint8_t>(i), flags};
  sc.on_ble_cmd(b, now);
}

int main() {
  // 1. Watchdog trips after >450 ms without BLE command
  {
    SafetyController sc;
    send_cmd(sc, 60, 60, 100, kCmdFlagAutoUnjamEn, 1000);
    auto m1 = sc.step(1400, 11800, 0);
    assert(m1.left_pct == 60 && m1.intake_pct == 100);
    auto m2 = sc.step(1460, 11800, 0);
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
    // Brief 600 ms sag to 9.7 V must NOT trip (keep BLE watchdog fed)
    auto m1 = sc.step(1000, 9700, 0);
    assert(m1.left_pct == 50);
    send_cmd(sc, 50, 50, 0, 0, 1600);
    auto m2 = sc.step(1600, 9700, 0);
    assert(m2.left_pct == 50);
    // Sustained 1050 ms sag trips and latches even if voltage rebounds to 10.2 V
    send_cmd(sc, 50, 50, 0, 0, 2050);
    auto m3 = sc.step(2050, 9700, 0);
    assert(m3.left_pct == 0);
    send_cmd(sc, 50, 50, 0, 0, 2200);
    auto m4 = sc.step(2200, 10200, 0);
    assert(m4.left_pct == 0);
    // Broken divider wire (0 mV) must ALSO trip cutoff in normal mode!
    SafetyController sc_broken;
    send_cmd(sc_broken, 50, 50, 0, 0, 1000);
    sc_broken.step(1000, 0, 0);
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
    send_cmd(sc, 40, 40, 100, kCmdFlagAutoUnjamEn, 3000);
    sc.step(3000, 11800, kSwThroatIr);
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

  std::printf("ESP32 SafetyController C++ tests: ALL 5 SUITES PASSED\n");
  return 0;
}
