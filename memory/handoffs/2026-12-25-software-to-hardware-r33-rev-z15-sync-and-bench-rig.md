# Software → Hardware Handoff R33 — `Rev Z15` Sync, P0 Firmware/Vision Fixes & Proto #1 Bench Gate

- **Date:** `2026-12-25`
- **From:** Software, Autonomy & Firmware Team
- **To:** Hardware / Mechanical Team (`TennisBot V10-Low-Fixed v5.1`)
- **Founder Scope Lock:** **Keep the 1-piece folding tower** (Founder explicitly wants to keep folding; fixed arms are OK if simpler/stiffer!). Strictly `TennisBot` (`ballboy/` untouched).

---

## 1. `Rev Z15` Sign-Off & What Software/Firmware Just Fixed

Awesome work on `Rev Z15` (`e09827e`) — keeping silent hub wheels, swapping to the reversible `25GA-370` (100% `DRV8871` reverse-unjam safe), restoring `1.5"` soft-rubber casters, smoothing the chute/hood/deck, cutting the 4 bloated nose I2C sensors, and updating the BOM (`~$470`).

We aligned **Software + Firmware + Spec** cleanly to `Rev Z15`:
1. **Synced `p1_z_m` in `protocol/hardware_v10_low.json` (`0.092 → 0.088 m`)** to match `cad/v10_v51_curvestrap.scad:43` (`P1_Z = 88.0`), turning `W4_fence_gap3` (`3/3` picked) and `tools/test_tools.py` **100% GREEN**.
2. **ESP32 `Rev Z15` Firmware Hardening (`firmware/src/main.cpp`, `tennisbot_safety.h`, `platformio.ini`):**
   - Fixed **KW11-3Z NC fail-safe polarity** (`-DTENNISBOT_KW11_NC=1`: `HIGH` = hit or broken wire; `LOW` = intact).
   - Disabled deleted `Wire1` (`VL53L1X` + `AS5600/PCA9546A`) via `-DTENNISBOT_REV_Z15_NO_WIRE1=1` (zero GPIO 15/5 strapping-pin risk, zero 60–80 ms I2C stalls).
   - Raised VESC virtual-bumper phase-current threshold `5500 → 12000 mA` (eliminates false bump trips during loaded acceleration), removed double-slew lag, wired `g_vesc.any_vesc_fault()`, and restricted `8.0 A` emergency brake strictly to hard safety faults/VESC faults (normal pauses use smooth `4.0 A` brake).
   - Added FreeRTOS `portMUX_TYPE` spinlock around `g_safety` (eliminates Core 0 NimBLE ↔ Core 1 `loop()` data race).
   - Added `LD2410C` ACK-verified boot config retry (up to 3 attempts) and initialized freed `GPIO 27` as `kPinUsbChargeEn` (`LOW` = charging OFF by default in hot sun).
3. **App, Brain & Vision P0 Fixes (`core/`, `packages/tennisbot_core/`, `app_flutter/`, `tools/`, `web_controller/`):**
   - Fixed `BallChaseFsm` **13.2 s silent brain kill** and **net-hug hijack** when `nativeBrainActive == true`.
   - Fixed **15 cm longitudinal camera projection bias** (`cameraForwardFromAxleM: 0.18 → 0.330 m`) + synced `core/include/tennisbot/protocol.hpp` & `native_brain_ffi.dart` to Rev Z15 hubs (`1.50 m/s`, `0.320 m` track).
   - Tagged YCbCr fallback blobs as `colorOnly: true` (`kind = 1`) so glare/yellow gear can never spawn persistent `WorldMap` tracks.
   - Switched Day-1 CoreML YOLOX-Tiny export default to **native 4:3 (`512×384`, `4,032` cells)** eliminating vertical box stretch.
   - Added iOS **10 s BLE scan timeout + auto-reconnect**, **`AVAudioSession` `.playback` + `.duckOthers`** for audible court voice alerts, **Cool Dimmed OLED** while driving, `startFastClear()` reactive start (pickleball-line immune), and synced `web_controller/ar_test.html` (`0.476 m` / `0.330 m`).

---

## 2. Four Concrete Mechanical Items to Check Before Cutting Proto #1 Plastic

Keeping the **1-piece folding tower** (Founder preference — fixed arms OK if simpler!), please verify/fix these 4 remaining CAD items discovered during our First-Principles audit:

1. **P0 — `25GA-370` Motor Collides With `P1` GT2 Pulley/Belt in SCAD (`cad/v10_v51_curvestrap.scad:394, 400, 614, 623`):**
   - Stage-1 GT2 pulley (`r = 10 mm`) sits at `Y = 82..87` (belt `Y = 83..86`), while the `25GA-370` collar (`Y = 79..87, r = 15 mm`) and motor body (`Y = 79..133, r = 12.5 mm`) intersect it directly. Please offset the motor mount outboard (e.g., `10–12 mm` spacer/boss clearing `Y = 87` by `>= 2 mm`) or move the Stage-1 pulley inboard/outboard so there is zero belt/collar interference.
2. **P0 — 2 Core STLs Exceed Bambu Lab X1C Bed (`256 × 256 mm`):**
   - `v51_chassis_front_baffle.stl` (`318.0 × 102.0 mm`) and `v51_rev_z_elevator_plate_x2.stl` (`99.0 × 280.5 mm`) both exceed `256 mm` even rotated diagonally.
   - Suggested fast fix: make the smooth front chute baffle a flat `$3` `3 mm` HDPE/UHMW strip (`92 × 313 mm`, zero print time!) and split `elevator_plate` with an overlapping bolted joint (`<= 245 mm` max per piece) or CNC-route from `3 mm` Dibond.
3. **P1 — Phone Clamp Mechanical Fasteners + Impact Protection:**
   - Currently `phone_z14_sun_brim()` and `phone_z14_fan_ring()` butt-joint onto `phone_z14_skeleton_frame()` without screw bosses/alignment tabs. Adding M3 bosses/tabs + an optional snap-on `3 mm` polycarbonate front impact shield (reusing `ballboy/`'s proven `phone_z14_pc_guard` concept!) protects the docked phone against stray 60 mph balls.
4. **P1 — `$45` Phase-0 Pinch-Belt Bench Gate Before Full Chassis Print:**
   - Because `sim_pybullet_v10_honest.py` has never simulated the top-drop `40 mm` foam pinch belt, please add a `±4 mm` slotted belt tensioner + flanged `P2/P3` pulleys + `8–12 mm` spring compliance on the pinch belt, and verify **60/60 mixed balls** (new, worn, damp, double-fed) into the Tourna Ballport 80 on a standalone intake bench rig before printing the full chassis or buying hub wheels!
   - *(Minor note: `protocol/hardware_v10_low.json` still lists `JGB37-520`, `Ø38×15` old caster notes, `basket_capacity_balls: 75` vs realistic `~60–65` level fill, and `70 mm` wing notes in sub-fields — good to tidy on the next CAD commit.)*
