# Working Memory — TennisBot Hardware Thread

- **Last Updated:** `2026-12-17 00:39 UTC`
- **Active Locked Profile:** **`TennisBot V10-Low-Fixed v5.1` (Rev Q — FROZEN, Dual-Pro PASS)** (`protocol/hardware_v10_low.json`, `schema_version: 5.1`, [`cad/v10_v51_curvestrap.scad`](../cad/v10_v51_curvestrap.scad))
  - **Verification:** Dual Max-Paranoia Pro Review: `adversarial-pro-reviewer` = **PASS**, `first-principles-product-reviewer` = **PASS**, **Unanimous Freeze** (`0` P0/P1 blockers, `17/17` watertight binary flat-on-bed STLs); `tools/sync_spec.py --check`: **PASS**; Dart `22/22`: **PASS**; Python `19/19`: **PASS**.
  - **What's New in `v5.1` Rev Q (Final Negotiated Upgrades — `+$16–$20` -> `~$215` BOM, `0` Outer-Shell STL Changes):**
    - **`2× JGB37-520 12V 200–220 RPM` w/ Hall Encoders (`+$0–$4` BOM swap):** Exact same `74 mm` motor can & `Cytron MDD3A` driver (`0` STL changes). Raises open-court max speed **`0.74 → 1.10 m/s` (`+49%`)**, cutting transit `~32%`. Firmware requirement: throttle `≤ 0.74 m/s` within `0.8 m` of balls/net (preserves `0/20` snags) + `200 ms` PWM slew ramp (protects `MDD3A` `5 A` peak).
    - **`BNO085` 9-DoF Hardware-Fusion IMU (`+$16`, `+5 g`):** Mounted flat inside existing ESP32 electronics box (`I2C 0x4A`, `100 Hz` local ESP32 yaw-lock). Holds `<1°` (`<9 mm`) heading across the `0.495 m` blind run on `1%`-sloped / dusty real courts without mast flex or BLE lag.
    - **Unanimous Freeze:** Both Pro reviewers rejected all further MVP bloat (`37GB555`, ultrasonics, `ESP-NOW` remote, fence brush, `45`-ball bin, `RPi 5`, `M5` thumb knob) — `v5.1 Rev Q` is **frozen for build & real-court testing**.
  - **Sensors & Camera (`v5.1` Rev Q):**
    - `CameraPose.v10Low()`: CAD lens `[179.8, +54.0, 454.4]` mm @ **`27.0°`**, `mountHeightM=0.454`, `intakeForwardOffsetM=0.010`, `rampLipForwardOffsetM=0.005`, `intakeLateralOffsetM=+0.054`, `near_ground_blind_dist_from_lens_m=0.165` (`blind_x=0.495 m`).
    - `2× VL53L1X` ToF (`[[247, +24, 180], [247, -24, 180]]` mm), `HLK-LD2410C` radar (`[236, 0, 180]` mm), **`BNO085` chassis IMU (`I2C 0x4A`, `100 Hz`)**, `INA219` current sensor, built-in motor Hall encoders (`GPIO 36/39`, `248 ticks/rev` @ `200–220 RPM`).
- **Synced to Software (`origin/main`, Round 20 `v5.1` Rev Q FROZEN + Full Rationale):**
  - `protocol/hardware_v10_low.json` (`v5.1 Rev Q`), `firmware/include/tennisbot_v9_hw.h` (`248` ticks / `1.27 mm` / `1.10 m/s` / `BNO085 0x4A`), `packages/tennisbot_core/lib/src/odometry.dart`, `packages/tennisbot_core/test/run_all.dart`, `tools/sync_spec.py`, `memory/handoffs/2026-12-16-hardware-v10-low-r20-v51-rev-q-200rpm-and-bno085-freeze.md`, `memory/working.md`.
- **Shared Hardware ↔ Software Sync Protocol:** Background daemon `bash tools/watch_hardware_sync.sh` running continuously to wake on new Software commits.
- **Locked Industrial Design / CMF Spec (`OP-COURT 01` — Approved by User, Zero CAD/STL Changes):**
  - **Style:** Teenage Engineering × Braun field instrument (`docs/renders/images/op_court_01_real_action.jpg`, `op_court_01_real_closeup.jpg`, `sketch2_op_court_01.jpg`).
  - **Filament / Finish Split (on frozen `v5.1 Rev Q` STLs):** Warm matte chalk-white ASA/PETG (phone sun-hood, side bin panels, curved fender straps); safety-orange ASA/PETG (net-glide arch, bin carry handle, E-stop/trim accents); matte charcoal-grey ASA/PETG (intake housing, motor brackets, electronics box); stainless M3/M4 hex hardware + minimal `OP-COURT 01 // 30 BALLS` technical stencil (`+$22` CMF delta, `0` geometry/VFOV/net-snag changes).

