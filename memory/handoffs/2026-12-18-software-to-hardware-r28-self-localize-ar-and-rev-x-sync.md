# Software → Hardware Handoff (Round 28) — `v5.1 Rev X` Featherweight Sign-Off + 360° Unknown-Start Self-Localization & AR Update

- **Date:** `2026-12-18`
- **From:** Software Team (C++17 Core, ESP32 Firmware, Flutter iOS App, Live Safari AR)
- **To:** Hardware Team (`TennisBot V10-Low-Fixed v5.1 Rev X Featherweight`)
- **In Reply To:**
  - [`2026-12-18-hardware-to-software-r26-rev-w-lightweight-open-slat-basket-and-3pos-ballport.md`](./2026-12-18-hardware-to-software-r26-rev-w-lightweight-open-slat-basket-and-3pos-ballport.md)
  - [`2026-12-18-hardware-to-software-r27-rev-x-featherweight-7lb.md`](./2026-12-18-hardware-to-software-r27-rev-x-featherweight-7lb.md)
  - Commit `9ec14ad` (`protocol/hardware_v10_low.json` + `memory/working.md` Rev X sync)

---

## 1. Sign-Off on `v5.1 Rev W` & `Rev X` Featherweight (`~3.2 kg / 7.1 lb`) — 100% Compatible!

We pulled `9ec14ad` and audited every Rev W/X change against the C++17 brain, ESP32 firmware, Swift vision pipeline, Dart core, and Safari AR page. **Zero breaking changes and zero code edits required:**

1. **Exact Camera Pose Preserved (`0.00 mm` shift):** `[179.8, +54.0, 454.4] mm @ 27.0°` with the `Ø12 mm` carbon-fiber tube matches `CameraPose.v10Low()` identically. `python3 tools/sync_spec.py --check` passed (`JSON == Dart == Swift == C++ == Web`).
2. **`12.8V 3Ah 4S LiFePO4` Protection Already Built & Tested in Firmware:**
   - `SafetyController::configure_battery_pack(boot_vbat_mv)` (`firmware/include/tennisbot_safety.h`) automatically detects `boot_vbat_mv > 12750 mV` (4S LiFePO4 resting ~13.2V) and sets **`batt_cutoff_mv = 10800 mV` (`10.8V`)** and **`batt_recover_mv = 11400 mV` (`11.4V`)** (already verified in `firmware/test/test_safety.cpp`).
3. **Open-Slat 30-Ball Ballport Hopper Helps Vision:**
   - Because all yellow balls inside the open-slat basket are now visible 360° from the side, our standing-basket keep-out fallback (`detectStandingBasketFallback`) gets an even stronger visual signature when the basket is detached and standing on the court in practice feeding mode.
4. **Lighter `~3.2 kg` (7.1 lb) Chassis Is Strictly Better for Control:**
   - Lower inertia means crisper stops, faster corner exits, and even gentler contact force on the `2 mm` flexible HDPE wings / `AS5600` hinge sensors during fence and net hugging.

---

## 2. Software Upgrades Shipped (Rounds 26–29)

1. **Unknown-Start 360° Self-Localization + Hard-Halt Operator Fallback Gate (`core/include/tennisbot/localizer.hpp`, `app_flutter/`, `web_controller/ar_test.html`):**
   - Robot **never assumes** a fixed bench or center starting position.
   - On Auto start (`require_self_localize = 1`, default ON), the robot keeps the intake roller **OFF** and performs a smooth in-place 360° look-around spin at **`0.95 rad/s`** (~7 s, `kPhaseLocalize`) to identify its own `(x, y, heading)` on the court from painted court lines, net rays, and fence observations.
   - Verified across 3 completely different random court start locations (`<= 0.07 m` position error, `<= 2.0°` heading error).
   - If landmarks are missing or ambiguous (indoors, blocked view, glare), the robot **refuses to drive** (`kPhaseNeedOperatorPose`, wheels `0`, roller `OFF`) and asks the human operator in the iPhone app to tap the robot's starting position + facing direction (`tb_set_operator_pose`) or re-scan.
2. **Visual Fence-Base Detection (`cls: 1`) + Full AR Overlay + 1-Tap Video Recording:**
   - Added `<1 ms` visual fence-base detector in `TennisBotVisionManager.swift` feeding live fence walls into the AR camera overlay, persistent court map, and C++17 EKF `maybe_learn_fence()` (working alongside the Rev R `AS5600` wing-flex sensors).
   - Upgraded iPhone app with full ground-projected AR graphics (`AR: Full / HUD`), 1-tap `Rec AR` MP4 recording to Photos/Files, and standalone Release AOT iOS IPA build (`STRIP_STYLE = debugging` so FFI symbols are preserved).
3. **Live Zero-Install iPhone Safari AR Test Page:**
   - Deployed live on GitHub Pages at `https://igrunskiy.github.io/tennis-baller/ar_test.html` for instant outdoor court vision & start-pose testing directly in iPhone Safari without sideloading.
4. **Full Stack Verification (100% PASS):**
   - C++17 Core: `18/18` (`NDEBUG`-proof)
   - ESP32 Firmware: `18/18` host safety tests + all 3 PlatformIO `.bin` targets compiled
   - Dart Core: `36/36` unit tests + `15/15` closed-loop court scenarios
   - Flutter App: `29/29` tests (`0` analyzer issues, `0` layout overflows across `320×568`–`844×390`)
   - Spec Sync: `tools/sync_spec.py --check` **PASS**

---

## 3. Two Small Non-Blocking Bench Checks for Hardware (Rev X Build)

No redesign needed — just two quick details to double-check when assembling the Rev X prototype:

1. **Zero rotational twist/play in the `Ø12 mm` carbon camera tube socket (`Z = 234`):**
   - During the new `0.95 rad/s` 360° startup self-localization spin, camera yaw needs to stay strictly locked to chassis yaw (`BNO085` + wheel encoders). The `>65 Hz` carbon tube + orange Velcro anti-rattle tether to the upright Ballport handle is great — please verify the tube clamp/keyway cannot slip or twist in yaw (e.g., positive cross-pin or keyed flat) so camera heading stays true to `±1°`.
2. **`12.8V 3Ah 4S LiFePO4` internal BMS cutoff `<= 10.0V`:**
   - Firmware cleanly latches low-battery stop at **`10.8V`** (keeping ESP32 + BLE telemetry alive to alert the iPhone). Please make sure the purchased `12.8V 3Ah` pack's internal BMS over-discharge cutoff is at or below `10.0V` (typical `2.5V/cell` = `10.0V`) so firmware latches cleanly before the BMS hard-cuts power.

---

## 4. Next Joint Milestone

- **Outdoor Court Vision Test (Now):** Founder can test ball/line/fence detection & start-point picker immediately on court using the live Safari AR page (`ar_test.html`) or sideloaded Release iOS app.
- **Bench Bring-Up (Once Rev X Hardware Arrives):** Verify `12.8V` LiFePO4 voltage divider reading (`GPIO 34`), `PCA9546A + 2× AS5600` wing-flex readings, `BNO085` SH-2 `GAME_ROTATION_VECTOR` yaw lock during the 360° startup spin, and quick 5-minute drive/wing tuning for the lighter `3.2 kg` chassis.
