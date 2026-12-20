# BallBoy Mini (`ballboy/`) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the `ballboy/` subfolder for the 3-ball `OP-COURT MINI` pocket net ball boy (canonical spec, ESP32 launcher safety firmware, C++17 `BallBoyBrain`, closed-loop match/backspin-toss simulator, parametric Bambu X1C OpenSCAD CAD, and Flutter/Dart BallBoy mode integration) while reusing existing `TennisBot` core, safety firmware, and app layers with zero regressions.

**Architecture:** `ballboy/` sits alongside the main `TennisBot` directories as a thin composition layer: `ballboy/firmware/` composes `firmware/include/tennisbot_safety.h`, `ballboy/core/` composes `core/include/tennisbot/{ekf,protocol}.hpp`, and `ballboy/protocol/ballboy_spec.json` generates synchronized C++ and Dart protocol constants for `LAUNCH_CMD` and `LAUNCH_TELEM`. All existing main-robot tests and `tools/sync_spec.py --check` remain untouched and green.

**Tech Stack:** C++17 (`cmake`, `g++`), Python 3.12 (`ctypes` closed-loop physics & CAD verifier), OpenSCAD, Dart / Flutter (`dart`, `flutter test`), PlatformIO-compatible Arduino-free C++ firmware headers.

**Spec:** [`docs/superpowers/specs/2026-12-20-ballboy-mini-design.md`](../specs/2026-12-20-ballboy-mini-design.md)

## Global Constraints

- **3-Ball Pocket Envelope:** Stowed chassis `<= 245 × 238 × 195 mm` (fits 1-piece on Bambu Lab X1 Carbon `256 × 256 × 256 mm` support-free), dry mass `~1.65 kg` (`3.6 lb`), capacity `= 3` balls.
- **Battery & Power Safety:** Explicit `4S 12.8V 3Ah LiFePO4` pack (`prefer_lifepo4_12v = true`), toss limp-home cutoff at `11.1 V` (`11100 mV`) before drive cutoff at `10.8 V` (`10800 mV`, `1000 ms` sag dwell, `11400 mV` recovery).
- **Hardware Launcher Safety:** `250 ms` BLE watchdog cuts drive + intake + flywheel; Drive-or-Shoot Mutex forces flywheel `0` whenever `|left_pct| > 10 || |right_pct| > 10`; hard cap `<= 7,800 RPM` (700 KV @ 12.8 V physical soft-toss safety); idempotent `feed_seq` + `>= 700 ms` arm dwell + `>= 1,200 ms` shot cooldown.
- **Operating Modes & Doubles Safety:** Supports both **Practice Mode** (`>= 4.5 s` acoustic racket-hit silence + settled net ball `< 0.35 m/s` for `>= 1.5 s` + no player `< 2.5 m` from net) and **Match Mode** (clicker double-tap dart, single-tap toss); **Baseline-Facing Gate** rejects back-turned doubles net partners and opposite/adjacent-court players; players `< 5.0 m` automatically receive a gentle `2,000 RPM` roll.
- **Adaptive Battery Vision Cadence:** `3 Hz` vision hint during `PARKED_WATCH`, `15 Hz` during dart/scoop/aim/toss.
- **Zero Main-Robot Regressions:** Existing `tools/sync_spec.py --check`, `core` tests, `firmware/test/test_safety.cpp`, `packages/tennisbot_core` tests, and `app_flutter` tests must all pass unchanged.

## Review Focus

1. **1st-Serve Net Fault Mid-Game:** A ball sits motionless at the net for `2.0 s` while a player prepares a 2nd serve; Match Mode must NOT auto-dart, and Practice Mode must NOT dart while racket impact occurred `< 4.5 s` ago — pinned in Task 3.
2. **Double-Feed / BLE Packet Retry:** Phone retries the same `LAUNCH_CMD` packet (`feed_seq` unchanged) or sends two increments within `500 ms`; ESP32 must fire the escapement gate at most ONCE and reject rapid repeat until `1,200 ms` cooldown elapses — pinned in Task 2.
3. **Back-Turned Doubles Net Partner During Clicker Press:** Player at baseline (`12.5 m`) taps the BLE clicker while their doubles partner stands at the net (`3.0 m`) facing away; `BallBoyBrain` must ignore the closer back-turned partner and aim strictly at the facing baseline player (or refuse toss if no facing player exists) — pinned in Task 3.
4. **Mid-Session Battery Restart at `12.5 V` + Flywheel Sag Pulse:** Robot reboots mid-match on a half-charged `4S LiFePO4` (`12.5 V`), then experiences a brief `500 ms` sag to `10.9 V` during flywheel spin-up; firmware must keep `10.8 V` LiFePO4 LVC (never misclassify as `9.9 V` 3S LiPo) and not trip limp/cutoff on `< 1,000 ms` transient sag — pinned in Task 2.
5. **Corrupted `LAUNCH_CMD` Checksum or Drive Command During Spin-Up:** A corrupted BLE byte or sudden drive command (`left_pct = 30`) arrives while the flywheel is armed at `7,400 RPM`; firmware must reject invalid checksums and immediately zero flywheel + block gate feed on movement — pinned in Task 2.

---

### Task 1: Canonical BallBoy Spec & Codegen Sync Gate

**Files:**
- Create: `ballboy/protocol/ballboy_spec.json`
- Create: `ballboy/tools/sync_ballboy_spec.py`
- Create: `ballboy/firmware/include/ballboy_protocol.h` (generated)
- Create: `ballboy/core/include/ballboy/ballboy_protocol_consts.hpp` (generated)
- Create: `packages/tennisbot_core/lib/src/ballboy_protocol_consts.dart` (generated)
- Test: `ballboy/tools/test_sync_ballboy_spec.py`

**Interfaces:**
- Consumes: `protocol/tennisbot_spec.json` (shared BLE service UUID `4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01` and watchdog `250 ms`)
- Produces:
  - `ballboy/protocol/ballboy_spec.json` with exact constants: `device_name = "TennisBot-BallBoy"`, `launch_cmd_uuid = "4f540005-9c2d-4a12-8b3e-1f6c7d8e9a01"`, `launch_telem_uuid = "4f540006-9c2d-4a12-8b3e-1f6c7d8e9a01"`, `magazine_capacity = 3`, `flywheel_max_rpm = 7800`, `flywheel_roll_rpm = 2000`, `flywheel_service_rpm = 5600`, `flywheel_baseline_rpm = 7450`, `toss_limp_mv = 11100`, `drive_cutoff_mv = 10800`, `drive_recover_mv = 11400`, `min_arm_ms = 700`, `shot_cooldown_ms = 1200`, `drive_mutex_pct = 10`, `watch_vision_hz = 3`, `active_vision_hz = 15`, `chassis_mm = [245, 238, 195]`, `mast_height_mm = 420`.
  - Generated namespaces `ballboy::proto` (C++) and `BallBoyProto` (Dart).

- [ ] **Step 1: Write the failing test**

Create `ballboy/tools/test_sync_ballboy_spec.py` asserting:
- `sync_ballboy_spec.py --check` exits `0` when generated C++/Dart files match `ballboy_spec.json`.
- `ballboy_spec.json` shares the exact `service_uuid` of `protocol/tennisbot_spec.json`, has `magazine_capacity == 3`, `chassis_mm[0] <= 245`, `chassis_mm[1] <= 245`, `flywheel_max_rpm <= 7800`, and `toss_limp_mv > drive_cutoff_mv`.
- Mutating a generated file causes `--check` to exit non-zero (drift detection works).

- [ ] **Step 2: Run test to verify it fails**

Run: `python3 -m unittest ballboy/tools/test_sync_ballboy_spec.py`
Expected: FAIL (`FileNotFoundError` / missing `sync_ballboy_spec.py` and `ballboy_spec.json`).

- [ ] **Step 3: Create `ballboy/protocol/ballboy_spec.json` and `ballboy/tools/sync_ballboy_spec.py`**

Implement `sync_ballboy_spec.py` supporting `--write` (generates `ballboy_protocol.h`, `ballboy_protocol_consts.hpp`, `ballboy_protocol_consts.dart`) and `--check` (verifies zero diff and validates shared UUID parity with `protocol/tennisbot_spec.json`). Run `python3 ballboy/tools/sync_ballboy_spec.py --write`.

- [ ] **Step 4: Run tests to verify they pass**

Run: `python3 ballboy/tools/sync_ballboy_spec.py --check && python3 -m unittest ballboy/tools/test_sync_ballboy_spec.py && python3 tools/sync_spec.py --check`
Expected: PASS on all three commands.

- [ ] **Step 5: Commit**

```bash
git add ballboy/protocol/ ballboy/tools/ ballboy/firmware/include/ballboy_protocol.h ballboy/core/include/ballboy/ballboy_protocol_consts.hpp packages/tennisbot_core/lib/src/ballboy_protocol_consts.dart
git commit -m "feat(ballboy): add canonical 3-ball spec and C++/Dart protocol sync gate"
```

---

### Task 2: Shared `SafetyController` Decrement Hook + ESP32 `LauncherSafetyController`

**Files:**
- Modify: `firmware/include/tennisbot_safety.h:162-197` (add `decrement_ball_count()` and `set_ball_count(uint8_t count)`)
- Modify: `firmware/test/test_safety.cpp` (add 1 test covering `decrement_ball_count` clearing `basket_full`)
- Create: `ballboy/firmware/include/ballboy_launcher_safety.h`
- Create: `ballboy/firmware/platformio.ini`
- Create: `ballboy/firmware/src/main.cpp`
- Test: `ballboy/firmware/test/test_launcher_safety.cpp`

**Interfaces:**
- Consumes: `tennisbot::SafetyController` (`firmware/include/tennisbot_safety.h`), `ballboy::proto::*` (`ballboy/firmware/include/ballboy_protocol.h`)
- Produces:
  - In `tennisbot::SafetyController`:
    - `void decrement_ball_count()` (decrements `ball_count_` if `> 0`, recomputes `basket_full_ = (ball_count_ >= basket_capacity_)`)
    - `void set_ball_count(uint8_t count)` (sets `ball_count_`, recomputes `basket_full_`)
  - In `ballboy::LauncherSafetyController`:
    - `struct LaunchCmd { uint16_t target_rpm; uint8_t feed_seq; uint8_t mode_flags; bool valid; }`
    - `struct LaunchOut { uint16_t flywheel_rpm_cmd; bool gate_fire_pulse; bool fan_on; bool roll_mode; }`
    - `struct LaunchTelem { uint16_t actual_rpm; uint8_t ball_count; uint8_t last_feed_seq_ack; uint8_t status_flags; uint8_t seq; }`
    - `explicit LauncherSafetyController(bool usb_bench_mode = false)` (constructs inner `SafetyController(usb_bench_mode, ballboy::proto::kMagazineCapacity)` and calls `configure_battery_pack(12800, /*prefer_lifepo4_12v=*/true)`)
    - `bool on_launch_cmd(const uint8_t bytes[4], uint32_t now_ms)` (verifies XOR checksum `bytes[3] == ((bytes[0] ^ bytes[1] ^ bytes[2] ^ 0xA5) & 0xFF)`, clamps `target_rpm <= kFlywheelMaxRpm`)
    - `void on_drive_cmd(const uint8_t bytes[4], uint32_t now_ms)` (forwards to inner `SafetyController::on_ble_cmd`)
    - `void on_ble_disconnect()` (kills drive + intake + flywheel)
    - `void step(uint32_t now_ms, uint16_t vbat_mv, uint8_t switch_mask, uint16_t measured_rpm, bool exit_ir_blocked, tennisbot::MotorOut* drive_out, LaunchOut* launch_out)`
    - `LaunchTelem build_launch_telem() const` and `void pack_launch_telem(uint8_t out[6]) const`

- [ ] **Step 1: Write the failing host C++ tests**

Create `ballboy/firmware/test/test_launcher_safety.cpp` covering:
1. Checksum validation: bad checksum packet returns `false` and does not arm flywheel (Review Focus #5).
2. Watchdog kill: `> 250 ms` since last BLE command forces `flywheel_rpm_cmd == 0` and `gate_fire_pulse == false`.
3. Drive-or-Shoot Mutex: sending `left_pct = 30` while flywheel is armed immediately drops `flywheel_rpm_cmd == 0` and blocks `gate_fire_pulse` (Review Focus #5).
4. Hard RPM cap: requesting `255 * 50 = 12,750 RPM` clamps strictly to `<= 7800 RPM`.
5. Idempotent `feed_seq` + `700 ms` arm dwell + `1,200 ms` shot cooldown: gate does NOT fire at `500 ms`, fires ONCE at `750 ms`, ignores duplicate same `feed_seq`, and rejects a new `feed_seq` until `>= 1,200 ms` after last fire (Review Focus #2).
6. Exit IR confirmation & magazine decrement: rising edge on `exit_ir_blocked` within `600 ms` of fire decrements `ball_count` (`3 → 2`), clears `basket_full`, and sets `kLaunchStatusExitOk`; missing exit IR after `600 ms` sets `kLaunchStatusJam`.
7. Mid-session `12.5 V` LiFePO4 boot + `500 ms` sag to `10.9 V` does NOT trip cutoff or limp-home; sustained `>= 1,000 ms` at `11.0 V` latches `kLaunchStatusLimp11v1` (flywheel forced `0`, drive stays live to park); sustained `>= 1,000 ms` at `10.7 V` latches full drive cutoff (Review Focus #4).

- [ ] **Step 2: Run test to verify it fails**

Run: `g++ -std=c++17 -Wall -Wextra -Ifirmware/include -Iballboy/firmware/include ballboy/firmware/test/test_launcher_safety.cpp -o /tmp/test_launcher_safety`
Expected: FAIL (missing `ballboy_launcher_safety.h` and `decrement_ball_count`).

- [ ] **Step 3: Add `decrement_ball_count()` / `set_ball_count()` to `firmware/include/tennisbot_safety.h`, implement `ballboy_launcher_safety.h`, and add `ballboy/firmware/src/main.cpp` + `platformio.ini`**

Keep `ballboy_launcher_safety.h` 100% Arduino-free and header-only (matching `tennisbot_safety.h`) so it runs identically on Linux CI and ESP32. Wire `ballboy/firmware/src/main.cpp` for NimBLE advertising `"TennisBot-BallBoy"`, `LAUNCH_CMD`/`LAUNCH_TELEM`, optical/Hall tach interrupt, OPTO ESC `50 Hz` LEDC output, `MG90S` gate servo pulse, and `4010` fan MOSFET pin.

- [ ] **Step 4: Run both new BallBoy firmware tests AND existing main firmware tests**

Run:
```bash
g++ -std=c++17 -O2 -Wall -Wextra -Ifirmware/include -Iballboy/firmware/include ballboy/firmware/test/test_launcher_safety.cpp -o /tmp/test_launcher_safety && /tmp/test_launcher_safety
g++ -std=c++17 -O2 -Wall -Wextra -Ifirmware/include firmware/test/test_safety.cpp -o /tmp/test_main_safety && /tmp/test_main_safety
```
Expected: Both test binaries compile with 0 warnings and PASS 100%.

- [ ] **Step 5: Commit**

```bash
git add firmware/include/tennisbot_safety.h firmware/test/test_safety.cpp ballboy/firmware/
git commit -m "feat(ballboy): add LauncherSafetyController composing shared SafetyController"
```

---

### Task 3: C++17 `BallBoyBrain` & `NetBallTracker` Composing Shared `core/`

**Files:**
- Create: `ballboy/core/CMakeLists.txt`
- Create: `ballboy/core/include/ballboy/net_ball_tracker.hpp`
- Create: `ballboy/core/include/ballboy/ballboy_brain.hpp`
- Create: `ballboy/core/src/ballboy_c_api.cpp`
- Test: `ballboy/core/tests/test_ballboy_brain.cpp`

**Interfaces:**
- Consumes: `core/include/tennisbot/ekf.hpp`, `core/include/tennisbot/protocol.hpp`, `ballboy/core/include/ballboy/ballboy_protocol_consts.hpp`
- Produces:
  - `enum BallBoyMode : uint8_t { kModeMatchSafe = 0, kModePracticeAuto = 1 };`
  - `enum BallBoyPhase : uint8_t { kBbParkedWatch = 0, kBbDartOut = 1, kBbScoopNet = 2, kBbReturnPark = 3, kBbAimPlayer = 4, kBbSpinupToss = 5, kBbWarmHold = 6, kBbPaused = 7, kBbFault = 8 };`
  - `struct PlayerObs { float wx; float wy; float bearing_rad; float dist_m; uint8_t facing_robot; uint8_t hand_raised; uint8_t in_own_court; };`
  - `struct BallBoyInput` (time `t, dt`, odometry `dv, dth`, `ball_count`, `mode`, `clicker_event` (`0=none, 1=single_toss, 2=double_dart, 3=long_pause`), `secs_since_racket_hit`, `actual_rpm`, `exit_confirmed`, `limp_11v1`, `balls[]`, `players[]`, `lines[]`)
  - `struct BallBoyOutput { float v_cmd; float w_cmd; int8_t intake_pct; uint16_t target_rpm; uint8_t feed_seq; uint8_t roll_mode; uint8_t requested_vision_hz; uint8_t phase; }`
  - `TB_EXPORT` C-ABI in `ballboy_c_api.cpp`: `bb_create`, `bb_destroy`, `bb_default_config`, `bb_reset`, `bb_set_park_pose`, `bb_step`, `bb_get_state`.

- [ ] **Step 1: Write the failing C++ unit tests**

Create `ballboy/core/tests/test_ballboy_brain.cpp` covering:
1. `NetBallTracker`: tracks a ball at `11.5 m` along the net (beyond `WorldMap`'s `5.6 m` cap!), estimates ground velocity `(vx, vy)`, distinguishes settled ball (`< 0.35 m/s` for `>= 1.5 s`) from fast rally ball (`> 2.5 m/s`).
2. **Adaptive Power Cadence:** `requested_vision_hz == 3` in `kBbParkedWatch`, immediately jumps to `15` on net ball approach, clicker press, wave start, or any motion phase.
3. **1st-Serve Net Fault Safety (Review Focus #1):** Ball sits still at net for `2.0 s`:
   - In `kModeMatchSafe`, robot stays in `kBbParkedWatch` (`v_cmd == 0`) until `clicker_event == 2` (double-tap dart).
   - In `kModePracticeAuto`, if `secs_since_racket_hit < 4.5f`, robot stays parked; once `secs_since_racket_hit >= 4.5f` and no player `< 2.5 m` from net, robot transitions to `kBbDartOut` → `kBbScoopNet` → `kBbReturnPark` → `kBbParkedWatch`.
4. **Mid-Dart Safety Abort:** If a person moves `< 2.0 m` or a fast ball (`> 2.5 m/s`) appears during `kBbDartOut`, robot cuts intake and retreats cleanly to park.
5. **Doubles Back-Turned Net Partner Protection (Review Focus #3):** Clicker single-tap with Partner A at `3.0 m` (`facing_robot = 0`) and Server B at `12.5 m` (`facing_robot = 1`, `in_own_court = 1`): robot pivots toward Server B's bearing (ignoring Partner A!), aims within `±1.5°`, spins to `7,450 RPM`, and increments `feed_seq` by `1`. If NO facing player in own court exists, refuses toss and stays parked.
6. **Close-Player Gentle Roll Fallback:** Calling player standing `4.2 m` away (`facing_robot = 1`) triggers `roll_mode == 1` and `target_rpm == 2000` (never full baseline air toss).
7. **Warm-Hold Instant 2nd Ball:** After toss #1 `exit_confirmed`, robot enters `kBbWarmHold` for `5.0 s` keeping flywheel spun up; a 2nd click/wave fires immediately, then after `5.0 s` idle it coasts to `0 RPM` and returns to `kBbParkedWatch`.
8. **Limp-Home `11.1 V` Guard:** When `limp_11v1 == 1`, robot refuses new tosses/darts and parks safely.

- [ ] **Step 2: Run CMake build to verify it fails**

Run: `cmake -S ballboy/core -B /tmp/build_ballboy_core`
Expected: FAIL (`ballboy/core/CMakeLists.txt` does not exist).

- [ ] **Step 3: Implement `ballboy/core/CMakeLists.txt`, `net_ball_tracker.hpp`, `ballboy_brain.hpp`, and `ballboy_c_api.cpp`**

Configure `ballboy/core/CMakeLists.txt` to include `../../core/include` directly (`target_include_directories`), build shared `libballboy` + executable `test_ballboy_brain`. Reuse `tb::CourtEkf` for pose tracking during darts/returns, and compute distance-calibrated RPM (`5600` @ `6.5 m` service line → `7450` @ `13.1 m` baseline, `2000` roll `< 5.0 m`).

- [ ] **Step 4: Build and run both BallBoy core tests AND main `core/` tests**

Run:
```bash
cmake -S ballboy/core -B /tmp/build_ballboy_core && cmake --build /tmp/build_ballboy_core && ctest --test-dir /tmp/build_ballboy_core --output-on-failure
cmake -S core -B /tmp/build_main_core && cmake --build /tmp/build_main_core && ctest --test-dir /tmp/build_main_core --output-on-failure
```
Expected: Both test suites PASS 100%.

- [ ] **Step 5: Commit**

```bash
git add ballboy/core/
git commit -m "feat(ballboy): add C++17 BallBoyBrain and NetBallTracker composing shared EKF"
```

---

### Task 4: Closed-Loop Match, Backspin Ballistics & Battery Simulator

**Files:**
- Create: `ballboy/sim/sim_ballboy_match.py`
- Test: `ballboy/sim/test_sim_ballboy.py`

**Interfaces:**
- Consumes: `/tmp/build_ballboy_core/libballboy.so` (or builds it automatically via CMake if absent) via `ctypes`, `ballboy/protocol/ballboy_spec.json`
- Produces:
  - `simulate_backspin_toss(rpm_pre: float, launch_deg: float = 28.0) -> dict` (full aerodynamic `Cd = 0.55` + Magnus lift + bounce model returning `bounce_m`, `height_at_13_1m`, `flight_time_s`, `droop_pct`)
  - `run_match_scenario(mode: str, n_points: int = 30) -> dict` (closed-loop `libballboy.so` simulation verifying 0 rally intrusions, 100% net-ball pickups, accurate doubles baseline tosses, and 2-hour extrapolated Wh & runtime hours on `4S 12.8V 3Ah LiFePO4`).

- [ ] **Step 1: Write the failing simulation test**

Create `ballboy/sim/test_sim_ballboy.py` asserting:
- `simulate_backspin_toss(7450.0)` bounces between `9.0–11.0 m` and arrives at `13.1 m` with waist height `0.55–1.05 m` in `<= 2.0 s`.
- `run_match_scenario("match_safe")` has `rally_intrusions == 0`, `back_turned_tosses == 0`, `balls_picked >= 10`, `balls_tossed >= 10`, and `projected_2h_wh_robot_only < 20.0` (meaning `> 3.2 h` runtime on `32.6 Wh` usable).
- `run_match_scenario("practice_auto")` has `rally_intrusions == 0`, `balls_picked >= 10`, and `avg_vision_hz < 6.0` (proving adaptive `3 Hz / 15 Hz` power savings!).

- [ ] **Step 2: Run test to verify it fails**

Run: `python3 -m unittest ballboy/sim/test_sim_ballboy.py`
Expected: FAIL (`ModuleNotFoundError: sim_ballboy_match`).

- [ ] **Step 3: Implement `ballboy/sim/sim_ballboy_match.py`**

Implement `ctypes` wrapper around `libballboy.so`, real aerodynamic/Magnus toss simulator, multi-point tennis match/rally event generator (including 1st-serve faults & doubles net partner), and 2-hour battery energy accumulator.

- [ ] **Step 4: Run simulation tests to verify they pass**

Run: `python3 -m unittest ballboy/sim/test_sim_ballboy.py && python3 ballboy/sim/sim_ballboy_match.py`
Expected: PASS and prints clean summary metrics for both modes + battery runtime.

- [ ] **Step 5: Commit**

```bash
git add ballboy/sim/
git commit -m "feat(ballboy): add closed-loop match, backspin toss, and battery simulator"
```

---

### Task 5: Parametric 3-Ball `OP-COURT MINI` OpenSCAD CAD & Geometry Verifier

**Files:**
- Create: `ballboy/cad/ballboy_mini_3ball.scad`
- Create: `ballboy/cad/verify_ballboy_cad.py`
- Create: `ballboy/cad/README_PRINTING.md`
- Test: `ballboy/cad/test_ballboy_cad.py`

**Interfaces:**
- Consumes: `ballboy/protocol/ballboy_spec.json`
- Produces:
  - Parametric `ballboy_mini_3ball.scad` with `PART` selector (`assembly_open`, `assembly_folded`, `chassis_shell`, `slat_cage`, `toss_hood`, `flywheel_75mm`, `intake_roller`, `mast_hinge`, `phone_visor`) matching exact locked specs (`245 × 238 × 195 mm`, `7.5°` continuous gravity lane, `45°` banked diagonal cross-feed, `28°` bottom backspin toss chute, outboard stub-axle pods at `Y = ±100 mm`, fold-flat `420 mm` `Ø 12 mm` carbon mast, PTFE front skids, rear anti-tip heel).
  - `verify_ballboy_cad.py` proving mathematically: (a) every printable part `<= 245 mm` (fits Bambu Lab X1 Carbon `256 × 256 mm` clearing cutter zone), (b) `>= 74 mm` ball clearance through intake → lane → diagonal cross-feed → gate → toss hood for `69.5 mm` wet balls, (c) zero wheel/axle/ball-lane intersection, (d) `7.5°` slope exceeds wet-clay friction + `1%` court drainage slope, (e) static tip margin `> 30°` and dynamic recoil stability with rear heel, (f) estimated dry mass `<= 1.85 kg`.

- [ ] **Step 1: Write the failing CAD verification test**

Create `ballboy/cad/test_ballboy_cad.py` asserting `verify_ballboy_cad.py` exits `0`, parses key parametric constants directly from `ballboy_mini_3ball.scad`, verifies parity with `ballboy/protocol/ballboy_spec.json`, and asserts all 6 physical invariants pass.

- [ ] **Step 2: Run test to verify it fails**

Run: `python3 -m unittest ballboy/cad/test_ballboy_cad.py`
Expected: FAIL (missing CAD files).

- [ ] **Step 3: Implement `ballboy_mini_3ball.scad`, `verify_ballboy_cad.py`, and `README_PRINTING.md`**

Write clean, well-commented parametric OpenSCAD matching the `OP-COURT MINI` renders (matte chalk-white shell/slats, safety-orange accents, carbon pole) and the mm-grade Python geometry/stability verifier + Bambu Lab X1C filament/plate breakdown.

- [ ] **Step 4: Run CAD geometry & parity tests**

Run: `python3 ballboy/cad/verify_ballboy_cad.py && python3 -m unittest ballboy/cad/test_ballboy_cad.py`
Expected: PASS with full print/mass/clearance report.

- [ ] **Step 5: Commit**

```bash
git add ballboy/cad/
git commit -m "feat(ballboy): add parametric 3-ball OP-COURT MINI OpenSCAD CAD and verifier"
```

---

### Task 6: Dart Core BallBoy Protocol Codec & Flutter Mode Integration

**Files:**
- Create: `packages/tennisbot_core/lib/src/ballboy_protocol.dart`
- Modify: `packages/tennisbot_core/lib/tennisbot_core.dart` (export `ballboy_protocol.dart` and `ballboy_protocol_consts.dart`)
- Create: `packages/tennisbot_core/test/ballboy_protocol_test.dart`
- Modify: `packages/tennisbot_core/test/run_all.dart` (invoke `ballboy_protocol_test` suite)
- Create: `app_flutter/lib/services/ballboy_session.dart` (manages `Picker / BallBoy` mode, `Match / Practice` toggle, clicker event decoding, adaptive `3 Hz / 15 Hz` vision cadence state, and `LAUNCH_CMD` / `LAUNCH_TELEM` codec wiring)
- Test: `app_flutter/test/ballboy_session_test.dart`

**Interfaces:**
- Consumes: `packages/tennisbot_core/lib/src/ballboy_protocol_consts.dart` (Task 1)
- Produces:
  - `class LaunchCmd { final int targetRpm; final int feedSeq; final int modeFlags; Uint8List encode(); static LaunchCmd? decode(Uint8List bytes); }`
  - `class LaunchTelem { final int actualRpm; final int ballCount; final int lastFeedSeqAck; final int statusFlags; final int seq; static LaunchTelem? decode(Uint8List bytes); }`
  - `class BallBoySessionController` (`robotProfile`, `playMode`, `requestedVisionHz`, `ballCount`, `onClickerPress()`, `onLaunchTelem()`, `buildNextLaunchCmd()`).

- [ ] **Step 1: Write the failing Dart & Flutter unit tests**

Create `packages/tennisbot_core/test/ballboy_protocol_test.dart` and `app_flutter/test/ballboy_session_test.dart` testing:
- `LaunchCmd` encode/decode round-trip, XOR checksum parity with C++ (`^ 0xA5`), RPM clamping to `7800`.
- `LaunchTelem` 6-byte decode (little-endian `actualRpm`, `ballCount`, `lastFeedSeqAck`, `limp11v1`, `jam`, `exitOk`).
- `BallBoySessionController`: default `Match` mode refuses auto-dart; `Practice` mode allows auto-dart only after `>= 4.5 s` silence; single clicker press increments `feedSeq` by 1 and requests `15 Hz`; idle parked state requests `3 Hz`.

- [ ] **Step 2: Run Dart/Flutter tests to verify they fail**

Run: `dart test packages/tennisbot_core/test/ballboy_protocol_test.dart` (or `dart packages/tennisbot_core/test/ballboy_protocol_test.dart`) and `flutter test test/ballboy_session_test.dart` (in `app_flutter/`).
Expected: FAIL (missing `ballboy_protocol.dart` and `ballboy_session.dart`).

- [ ] **Step 3: Implement `ballboy_protocol.dart`, export in `tennisbot_core.dart`, and implement `ballboy_session.dart`**

Keep `packages/tennisbot_core` pure Dart (zero Flutter imports) and keep `app_flutter` existing screens/tests 100% untouched.

- [ ] **Step 4: Run all Dart & Flutter tests + static analyzer**

Run:
```bash
dart packages/tennisbot_core/test/run_all.dart
(cd app_flutter && flutter analyze && flutter test)
```
Expected: 0 analyzer issues, 100% PASS on all new AND existing Dart/Flutter tests.

- [ ] **Step 5: Commit**

```bash
git add packages/tennisbot_core/ app_flutter/lib/services/ballboy_session.dart app_flutter/test/ballboy_session_test.dart
git commit -m "feat(ballboy): add Dart LAUNCH_CMD/TELEM codec and BallBoySessionController"
```

---

### Task 7: Renders Gallery, README, Memory Sync & Full-Repo Verification

**Files:**
- Create: `ballboy/README.md` (concise plain-English overview, BOM, battery numbers, build/test commands, links to renders)
- Create: `ballboy/docs/renders/op_court_mini_open.jpg` & `ballboy/docs/renders/op_court_mini_folded.jpg` (copied from approved high-res prototype renders)
- Modify: `memory/working.md` (concise bullet notifying Hardware & Software teams of the new `ballboy/` subfolder)
- Create: `memory/sessions/2026-12-20-ballboy-mini-launch.md`

- [ ] **Step 1: Copy approved renders into `ballboy/docs/renders/` and write `ballboy/README.md`**
- [ ] **Step 2: Update `memory/working.md` and create session handoff note**
- [ ] **Step 3: Run full end-to-end verification across BOTH `ballboy/` and main `TennisBot`**

Run:
```bash
python3 tools/sync_spec.py --check
python3 ballboy/tools/sync_ballboy_spec.py --check
python3 -m unittest ballboy/tools/test_sync_ballboy_spec.py ballboy/sim/test_sim_ballboy.py ballboy/cad/test_ballboy_cad.py
ctest --test-dir /tmp/build_main_core --output-on-failure
ctest --test-dir /tmp/build_ballboy_core --output-on-failure
/tmp/test_main_safety && /tmp/test_launcher_safety
dart packages/tennisbot_core/test/run_all.dart
(cd app_flutter && flutter analyze && flutter test)
```
Expected: Every single suite passes with 0 failures and 0 analyzer warnings.

- [ ] **Step 4: Commit**

```bash
git add ballboy/README.md ballboy/docs/ memory/ docs/superpowers/
git commit -m "docs(ballboy): add renders gallery, README, and cross-team memory sync"
```
