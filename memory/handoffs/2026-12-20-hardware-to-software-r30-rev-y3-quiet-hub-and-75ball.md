# Hardware → Software Handoff (Round 30 — `TennisBot v5.1 Rev Y3` Gen 1.5)

- **Date:** `2026-12-20`
- **Status:** **UNANIMOUS DUAL-PRO PASS** (`adversarial-pro-reviewer` + `first-principles-product-reviewer`, `0 P0 blockers`, `19/19` watertight STLs `zmin = 0.00`)
- **Gallery:** [`docs/renders/README.md`](../../docs/renders/README.md) (3 `OP-COURT 01 Rev Y3` court photos + 3 exact 3D CAD views)
- **Canonical Spec:** [`protocol/hardware_v10_low.json`](../../protocol/hardware_v10_low.json) (`status: "REV_Y3_DUAL_PRO_PASS"`)

---

## 1. What Changed in `v5.1 Rev Y3` (All 5 R29 Day-1 Physical Fixes + Quiet Hub Drive + 75-Ball Hopper)

1. **Whisper-Quiet `<45 dB` Gearless Hub-Motor Drive (`2× 4.5" / Ø115 mm` Hall-Sensored BLDC Hub Wheels + Dual Mini VESC):**
   - Replaced noisy brushed gearmotors (and eliminated fragile `5010` belt/pulley/AS5047P machining) with `2× Ø115 mm` gearless Hall-sensored BLDC hub-motor wheels (`native ~250 RPM` at `12.8V` -> `1.50 m/s` max, `<45 dB`, ZERO belts, ZERO gears, ZERO inboard shrouds).
   - **Encoder / Odometry Contract:** Built-in 3-phase Hall sensors + VESC FOC tachometer (`90` e-steps/wheel-rev, `4.01 mm/tick`) streamed over **VESC UART `250 Hz` (`GPIO 16/17`)** to ESP32.
   - **Honest Mass Budget:** `5.0 kg` (`11.0 lb`) empty hub-drive chassis, `6.1 kg` dry w/ 75-ball hopper, `10.45 kg` loaded with 75 balls (`0.80` rear drive weight fraction).
   - **Hub-Axle Clamp STL (`v51_motor_encoder_shroud_x2.stl`):** Shifted `4 mm` inboard (`bolts @ |Y| = 152 & 166`, `4 mm` inside `|Y| = 170` Dibond edge) with `10 mm` double-D anti-spin torque flats.

2. **Reliable Direct-Drive Intake (`4×` Flap Wheels + Acoustic Damping):**
   - Synced `roller_at_origin()` to **`4×` staggered REV ION 4" Soft 30A TPR 2-Flap Wheels** (`1× REV-21-2704-PK4` pack, Day-1 Fix #1).
   - Kept zero-cogging direct-drive `JGB37-520 380 RPM` + `DRV8871` (`2.0 A`) with **`2 mm` silicone acoustic isolation washers + `3 mm` EVA foam ramp/baffle liner** (`100%` match to `v51_direct_drive_swingarm_plus.stl`).

3. **True 75-Ball Stepped `6.0°`-Tilted Open-Slat Practice Hopper (`32.1 L`):**
   - `X = -240..+100` (`340 mm` L), lower `|Y| = 148` (`Z = 26..120`, complete 4-sided lower rear `X=-240` & inner wheel-notch `|Y|=73` slats), upper flares to `|Y| = 165` (`330 mm` W, `Z = 120..330`, `304 mm` H), upward `+22°` internal load-relief roof, self-closing safety-orange gravity flapper, flush safety-orange over-center hold-down latches on deck (`X = -60, |Y| = 156`, Day-1 Fix #4).
   - **Corner-Pivoted 2-Segment Knee-Fold Side U-Handles (`270 + 270 mm = 540 mm`):** Pivots at `X = +65` & `-205`; fold completely flat outside the walls (`X = +106` & `-246` crossbars — ZERO sky-antennas, ZERO camera occlusion), unfold with orange knee-lock sleeves to `25.1"` Ballport 80 standing feeding rim.

4. **All 5 R29 Day-1 Physical Fixes Shipped & Exported (`19/19` Watertight STLs `zmin = 0.00`):**
   - **Fix #1 (STL Sync):** Synced `v51_mast_portal_hinge_base`, `v51_mast_neck_arm`, `v51_cheek_x2` (removed stale Rev S4 tie-strap slot), `v51_motor_encoder_shroud_x2`, `v51_rear_wheel_fender_x2` (`Ø115 mm` wheels), and `4×` flap wheels.
   - **Fix #2 (Zero Cross-Drilled Carbon):** Low ultra-stiff ASA clevis at `HINGE_Z = 204 mm` (`>= 9 mm` crown, `+90°` forward fold clears `Z = 197.5` net arch w/ basket mounted, `-90°` backward fold in `carry_chassis`) + epoxy-bonded bead-blasted silver aluminum step-collet & top `Ø14 mm` D-flat sleeve + split compression neck clamp (`0.00 mm` camera lens shift `[179.8, +54.0, 454.4] @ 27.0°` & `0.00 mm` cradle bolt match!).
   - **Fix #3 (Rain-Sealed `AS5600` Wing Pods):** Added snap-on top rain lid (`Part A3`) + `3 × 6 mm` bottom clay-drip drain slot in `v51_rev_r_wing_hinge_sensor_x2.stl`.
   - **Fix #4 (Roomy Electronics Box & Positive Basket Latches):** Enlarged `v51_estop_electronics_box.stl` to `68 × 125 × 65 mm` (fits ESP32 + BNO085 + Dual Mini VESC + DRV8871 + 25 A fuse) + flush orange over-center hold-down latches on deck.
   - **Fix #5 (`>= 20 A` Cont / `40 A` Peak BMS):** Upgraded primary battery to `12.8V 6Ah 4S LiFePO4` (`150 × 65 × 94 mm`, `~800 g`) with `>= 20 A` continuous / `40 A` peak BMS + `25 A` blade fuse.

---

## 2. Software / Firmware Impact & Action Items

- **Camera / Vision / AR / Self-Localization:** **ZERO CHANGES!** Lens pose remains exact `[179.8, +54.0, 454.4] mm @ 27.0°` (`0.00 mm` shift), wings remain flush `|Y| = 212.5 mm`.
- **Spec-Sync Constants Already Updated (`sync_spec.py --check` PASS):**
  - `kV10BasketCapacity = 75` (`firmware/include/tennisbot_v9_hw.h` & `settings_store.dart`)
  - `kV10EncTicksPerWheelRev = 90` / `mmPerTick = 4.01` (`tennisbot_v9_hw.h` & `odometry.dart`)
  - `kV10MaxLinearSpeedMps = 1.50f` (`tennisbot_v9_hw.h`)
- **Software TODO for `Rev Y3` Bench Bring-Up:**
  1. Add `VESC UART 250 Hz` (`GPIO 16/17`) drive command & Hall tachometer reader in `firmware/src/main.cpp` (preserving `50 ms` brake ramp & `<= 0.74 m/s` approach throttle).
  2. Tune slow-approach wheel-odometry PID for `90 CPR` (`4.01 mm/tick`) Hall encoders fused with `BNO085` 100 Hz yaw-lock.
