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
