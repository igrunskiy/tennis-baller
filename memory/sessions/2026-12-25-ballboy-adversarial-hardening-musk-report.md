# OP-COURT POCKET Rev 7.1 — Adversarial Hardening & Musk 5-Step Mental Model Report

- **Date:** 2026-12-25
- **Swarm:** `core-fw-fix`, `app-watch-fix`, `sim-hardener`, `first-principles`, `qa-auditor`
- **Grade Jump:** **`D-` (FAIL) → `A-` (`91/100`, 0 P0 holes, 94 automated assertions passing)**

## 1. All P0/P1 Bugs Fixed & Independently Verified (`qa-auditor` PASS)
1. **GitHub CI (`.github/workflows/ci.yml`):** Added `ballboy-ci` (spec sync, C++ CMake+CTest, `g++ -Werror` firmware host tests, Dart wire test, all Python sim tests) + PlatformIO `esp32dev_ballboy` & `esp32dev_ballboy_usb_bench` builds.
2. **Flutter/iOS Real BLE Launch Wiring (`app_flutter/`):** Added `LAUNCH_CMD` (`4f540005`) & `LAUNCH_TELEM` (`4f540006`) to `TennisBotBleManager.swift`, `IosBleTransport`, `BotController` (`15 Hz` keepalive), and `main.dart` — verified via real transport integration tests without fake `onSendLaunchCmd` mocks (`19/19` Flutter/Watch/iOS tests PASS, `flutter analyze` clean).
3. **Apple Watch Direct BLE Keepalive (`WatchBleFallback.swift` + `sync_ballboy_spec.py`):** Added `100 ms` (`10 Hz`) keepalive timer clearing the `250 ms` watchdog / `700 ms` arm dwell and extended `sync_ballboy_spec.py --check` to verify Swift UUIDs/flags/XOR parity (`PASS`).
4. **Firmware Bugs & Host Testability (`ballboy/firmware/`):** Extracted Arduino-free `ballboy_actuator_loop.h` and fixed 4 live hardware bugs + rollover bugs:
   - Tilt target updated *before* `tilt_settled` check (zero 1-tick premature gate fire).
   - `chassis_paused` passed directly into `LauncherSafetyController::step()` (zero fake `1900 ms` JAM) and `clear_jam()` never silently clears BLE `ESTOP`.
   - `last_intake_pull_` gated on `sled_homed` + rising-edge Exit IR brake on `SLED_ADVANCE`.
   - Hard-locked Rev 7.1 `3S 18650` thresholds (`9.9 / 10.2 / 10.5 V`) so `12.60–12.85 V` never mis-latches `4S LiFePO4`.
   - Fixed `uint32_t` rollover bugs in piezo chirp, reversal coast, and stall timer (`15/15` host tests PASS).
5. **C++ Brain Safety & Reachability (`ballboy/core/`):** Guarded `nullptr` / `NaN` / `±inf`, replaced `wrap_pi` with `std::remainder`, enforced unconditional `< 2.0 m` bystander abort (`in_own_court=0`) across dart, catch, **AND toss (`kBbAimPlayer`/`kBbSpinupToss`/`kBbWarmHold`)**, reconciled `cruise_v_mps = 2.20` + `12.0 s` dart timeout so far-net `y = -5.2 m` is reachable (`5.65 s`), exported `bb_abi_sizes` (`cfg=32, in=64, out=20`), and expanded to `26/26` C++ tests PASS.
6. **Real Brain-Linked Simulators (`ballboy/sim/`):** Fixed `sim_ballboy_match.py` ctypes ABI + `bb_abi_sizes` check + fresh CMake build + honest Rev 7.1 `248 mm` intake cone (`test_ballboy_match.py` added); killed hardcoded stubs in `sim_net_rebound_intercept.py` and `sim_pickup_physics.py` (both now call real `libballboy.so`); unified Rev 7.1 `ballboy_spec.json` constants (`248 mm` wings, `211 mm` track, `11.1 V` 3S, `MU_ROLL=0.06`) + added wet/worn `10.5 V` feed and yellow-shoe/occlusion/pitch/yaw-bias vision sweeps (`32/32` sim tests PASS).

## 2. Co-Signed Musk 5-Step Mental Model Report (`first-principles` × `qa-auditor`)
- **Step 1 (Make Requirements Less Dumb):** Kill 4 overlapping remote paths (`Practice-Auto` `4.5 s` silence, `allow_visual_wave`, legacy `clicker_event`, and `WatchBleFallback.swift` — which NimBLE single-connection blocks while the docked phone is paired and which bypasses `< 2.0 m` phone-vision safety); hard-lock `3S 18650` (done); drop redundant C++/Flutter `BeaconState`/`ChirpEvent` plumbing; test the `+26°` cannon acoustically before committing to it.
- **Step 2 (Delete vs. Safety-Proven Keep):**
  - **DELETE (Rev 7.2):** `WatchBleFallback.swift`, `Practice-Auto`, `allow_visual_wave`, legacy `clicker_event`, C++/Flutter `BeaconState`/`ChirpEvent` plumbing, and `5` of `7` redundant Python sims (`4,559` LOC → `2` files max, `< 2 s` CI).
  - **KEEP (Physics/Safety-Proven):** `250 ms` BLE watchdog, unconditional `< 2.0 m` bystander abort (dart + catch + toss), `600 ms` bidirectional stall guard, welded `XT60` `3S` pack, `$1.50` phone-independent `GPIO 36` pause button + `90 dBA` pre-toss piezo/LED (PC guard blocks touchscreen / `95°F` sun freezes iOS), and `+26°` cannon + GT2 sled **until Day-2 physical dBA blind test** (`> 68–70 dBA @ 10 m` → Rev 8 quiet-roller pivot `-$50`, `-450 g`).
- **Step 3 (Simplify):** One spec (`ballboy_spec.json`), one trigger (`remote_cmd`), two sim files max, `$0` Net-Post Safe Park + optional `$3` PC guard.
- **Step 4 (Accelerate Cycle Time):** Freeze CAD/sims NOW; run the **3-hour 20% Bench Gate** (print ONLY `spoked_wheel_tpu` ×2 + `barrel_front` + `pusher_sled` + `intake_cowl` to test `M8` vibration, `6,500 RPM` dBA @ `10 m`, `69.5 mm` wet sled load, and `12 A` `XT60` sag before printing the other 18 STLs).
- **Step 5 (Automate):** GitHub `ballboy-ci` + PlatformIO builds (live!) + 65-second pre-court suite (`60 s` USB HIL self-test + `5 s` real iPhone→ESP32 BLE GATT `LAUNCH_CMD`/`LAUNCH_TELEM` echo).
