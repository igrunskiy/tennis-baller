# Hardware → Software Handoff: OP-COURT POCKET Rev 7 Sub-$175 Breakthrough (`2026-12-24`)

## Zero-Breaking-Change Summary (All Protocol Syncs Green!)
- **All-In DIY Price:** **`~$164–168` INCLUDING `$6` wall charger & `$20–24` filament** (`$144.00` hardware — **over 50% cheaper** than Rev 6.5 with **zero feature loss!**).
- **Zero BLE packet/opcode/UUID breaking changes.** Updated protocol constants synced automatically via `ballboy/tools/sync_ballboy_spec.py --write`:
  - **`track_width_mm`:** `194 → 211 mm` (transverse direct-drive wheels `|Y| = 97.5..113.5 mm`).
  - **`dry_mass_kg` / `loaded_mass_kg`:** synced in `ballboy/protocol/ballboy_spec.json` (`~2.25 / 2.63 kg`; live STL volume printed by `verify_ballboy_cad.py`).
  - **Battery Profile — Switched from `4S LiFePO4` → `3S 18650` High-Drain (`11.1 V` nom, `33.3 Wh`, `~4.2 h` runtime):**
    - `toss_limp_mv`: `11100 → 10200` (`3.40 V/cell` limp!)
    - `drive_cutoff_mv`: `10800 → 9900` (`3.30 V/cell` cutoff — matches shared `tennisbot_safety.h` `kBatteryCutoffMv`!)
    - `drive_recover_mv`: `11400 → 10500` (`3.50 V/cell` recover!)
    - **Flutter Tab 4 updated:** `app_flutter/lib/screens/ballboy_control_tab.dart:89` now shows `LOW BATTERY LIMP MODE (< 10.2 V)`.
- **Electronics Driver Swap (Zero ESP32 Pin Changes!):**
  - Drive wheels (`GPIO 25/26, 27/14`): `2× DRV8871` (`R_ILIM = 29 kΩ` → `2.2 A`), same `IN1/IN2` PWM truth table!
  - Pinch launchers (`GPIO 13/16, 32/33`): `1× XY-160D` dual `7 A / 15 A` MOSFET (`ENA/ENB` PWM ch `4..5` + complementary `IN1/IN2` phase; **wire motor B leads reversed!**).
  - Sled (`GPIO 18/4, 35`): unchanged `1× DRV8871` (`R_ILIM = 120 kΩ` → `0.53 A / ~32 N`) + `KW11`.
  - Tilt (`GPIO 17`): `DS3218 20 kg` (`100 kg·cm` @ `5.01×`, exact same `843 / 1186 / 2158 µs` pulses!).
- **Camera Optical Lens Pose (Unchanged from Rev 6.6!):**
  - Pod midpoint frame (`drive axle = +100.0 mm`, `rear caster = -100.0 mm`): **`(X_pod = +77.2, Y = +54.0, Z = +293.0 mm)`** (**`X_from_drive_axle = -22.8 mm`**!).
- **CAD & Viewer:** `22` zero-mirror watertight STLs in `ballboy/cad/stl_rev7/` (`.scad_sha256`!), `ballboy/docs/ballboy_rev7_3d_viewer.html` (zero WebGL).

## Rev 7.1 Pre-Print Safety & Reliability Patch
- **Welded `3S 18650` `XT60` Pack (`~$174–178` ALL-IN incl. optional `$3` PC guard & `$6` charger):** Deletes coil-spring holder (`50–150 mΩ/cell` brownout/fire risk).
- **Bidirectional `600 ms` Stall Guard (`main.cpp:306`):** Now cuts BOTH intake (`slew < -40`) AND forward toss/roll (`slew > +40`) when `rpm_est < 200` (`8/8` FW safety tests!).
- **Restored Sealed Steel `CY-16A` Caster (`$3`):** Deletes bare PETG `3.47 N` grit drag.
- **Outward Wing Flare (`wing_span_mm: 248.0`, `WING_Y_TIP = 124.0`):** Fixes `2 mm` toe-in.
- **Live-Play Phone Protection:** Recommend **Net-Post Safe Park** (`30 cm` behind net post during live rallies) + optional **`phone_z14_pc_guard.stl`** (`$3` `158 × 78 × 3 mm` clear PC!).
- **Flutter `Wind / Damp Trim` Slider (`-12% .. +12%`):** Live in `ballboy_control_tab.dart` & `ballboy_session.dart` (`tossTrimPct` scales `targetRpm`, clamped to `flywheelMaxRpm`).
- **Fixed `sim_ballboy_match.py`:** Updated `12.8 → 11.1 V` & `32.6 → 28.3 Wh` usable (`33.3 Wh × 0.85`).

## Cross-Team Sync Fixes (`2026-12-24` — Rev 7.1 ↔ Rev 6.4 Control & Apple Watch)
1. **Fixed `GPIO 35` Pin Collision in `ballboy/firmware/src/main.cpp`:** Both `kPinSledHomeSw` (Rev 6.5 motorized belt sled home switch) and `kPinChassisBtn` (Rev 6.4 physical `PAUSE / CLEAR JAM` button) were assigned to `GPIO 35`! Moved `kPinChassisBtn` to **`GPIO 36` (`VP`, input-only, ext `10 kΩ` pull-up, active-LOW)** — zero conflict with `kPinSledHomeSw` (`GPIO 35`) or any boot strapping pin.
2. **Fixed 2 Direct-BLE Protocol Bugs in `app_flutter/ios/BallBoyWatch/WatchBleFallback.swift`:**
   - `encodeLaunchCmd()` was emitting **5 bytes** (`[lo, hi, feedSeq, modeFlags, chk]`), which ESP32 `LaunchCmdCallbacks::onWrite()` (`v.size() == 4`) silently dropped! Fixed to the canonical **4-byte** packet `[rpm_div50_u8, feedSeq, modeFlags, chk]`.
   - `didUpdateValueFor` read `status_flags` from `data[3]` (`last_feed_seq_ack`) instead of **`data[4]`** (which would have falsely triggered Jam on toss #8 and Limp on toss #16!). Fixed to `data[4]`.
3. **Hardware Note on `GPIO 5` (`kPinStatusLed`):** `main.cpp` drives `GPIO 5` with simple `digitalWrite(HIGH/LOW)` blink patterns (no WS2812B serial protocol). Either pair `GPIO 5` with a plain 5 V bright 3-LED bar + tiny MOSFET (`~$1.50`), or let Hardware know if Software wants to add a WS2812B RGB driver.
4. **DONE — Rev 7.1 CAD/STL/BOM Updated w/ Court-Feedback Kit (`+$5.50` → `~$179–183` ALL-IN, or `~$176–180` w/o optional `$3` PC guard):**
   - `pod_lid_u`: Added `Ø12.4 mm` rear-left `PAUSE / CLEAR JAM` button hole (`-103.5, -74.0`, `GPIO 36 / VP`) + upward `85 dB` piezo acoustic grille & mount holes (`-103.5, -30.0`, `GPIO 15`) — zero servo/boss/folded-barrel clash, flat support-free print!
   - `phone_z14_sun_brim`: Added court-facing (`+X`) `5 V` 3-LED status bar ledge w/ zip-tie slots (`X <= 24.5 mm` → `0.0 mm` folded height penalty, `brim_clr` untouched at `+8.9 mm`, prints flat support-free!) + rear-left mast wire notch (`-17.5, -60.0`).
   - `BOM_SHOPPING_LIST.md`: Updated with `$5.50` court-feedback kit + `$0` Apple Watch / optional `+$12` 2-button wrist remote.

