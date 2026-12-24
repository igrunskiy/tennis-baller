# Hardware → Software Handoff: OP-COURT POCKET Rev 6.6 Synced (`2026-12-24`)

> **Acknowledged:** Software team commit `6baabad` (*net-rebound moving-intercept sim & C++ brain deceleration-lead logic*). **Zero BLE wire-protocol breaking changes** in Rev 6.6 (`ballboy_spec.json` keeps identical packet layouts, opcodes, and UUIDs).

## Locked Rev 6.6 Hardware Constants (For Vision / Ranging / Control)
- **Phone Mount (Unified w/ Older Brother `Rev Z14d` `b7a62fc`):**
  - Open-skeleton white ASA `phone_z14_skeleton_frame` (`34 mm` living-flex `+Y` snap-latch, open `-Y` USB-C, 100% open `-X` rear touchscreen) + trimmed `43 mm` rounded sun brim (`+8.9 mm` clear folded!) + dead-center **`5010` (`50 × 50 × 10 mm`) `5 V` silent cooling fan** (`phone_z14_fan_ring`, **`+56%` airflow area**, `GPIO 23` MOSFET toggle unchanged).
  - Replaces `phone_cradle_rev6`, `phone_shield_frame_rev6`, `4.0 mm` PC sheet, and `side_fan_duct_4010` (**`~120 g` lighter**, **`-$11` cheaper → `~$309–313` itemized parts**).
- **Exact Camera Optical Lens Pose (Robot Pod Frame: `X = 0` is wheelbase midpoint, `drive axle = +100.0 mm`, `rear caster = -100.0 mm`, `Y` left, `Z` up from court):**
  - Mast crossbar pivot: `(X = +66.0 mm, Y = 0.0 mm, Z = +222.0 mm)` (`34.0 mm` **behind** drive axle; lowered `-47 mm` from Rev 6.3, `70%` X-brace + `99.15 mm` twin `Ø5 mm` lock-stays — zero nodding wobble!).
  - Phone center (`0°` upright): `(X = +68.0 mm, Y = 0.0 mm, Z = +275.0 mm)`
  - Rear 3-lens camera plateau center: **`(X = +77.2 mm, Y = +54.0 mm, Z = +293.0 mm)`** in pod frame (**`= -22.8 mm` relative to drive axle**, `22.8 mm` behind axle! Note `+54.0 mm` `+Y` offset for close-range parallax `< 1.0 m`!).
- **Folded Dimensions & Mass (Live STL-Verified):**
  - `folded_mm`: **`[380, 245, 190]`** (`190.1 mm` exact incl. `Rev Z14d` sun brim front edge)
  - `dry_mass_kg` / `loaded_mass_kg`: synced in `ballboy/protocol/ballboy_spec.json` (`2.55 / 2.93 kg`; exact live STL volume).
  - `max_printed_part_mm`: `240 mm` (`20` zero-mirror watertight STLs, deterministic `.scad_sha256` stamp).

## Locked Rev 6.5/6.6 Launcher Feed & Safety Constants
- **Motorized Offset `GT2` Indexed Pusher Sled (Deletes `3.5 N` Spring Drum & `2× MG90S` Gates):**
  - `JGA25-370 12V 300 RPM` on **`-Y` side (`u = 254, lx = -48.5, Y = -70..-20`, native `12 mm` shaft)** driving offset **`Y = -10.0 mm` `20T GT2` `528 mm` belt (`u = 10..254`)** + `DRV8871` H-bridge (`GPIO 18/4`, `R_ILIM = 120 kΩ` → `~0.53 A / ~32 N` backstop) + `KW11` home switch (`GPIO 35`, `LOW` = homed at `u = 19 mm`).
  - **`exit_confirm_window_ms`:** **`1900 ms`** *(bumped from `600 ms` so 1-ball partial shots from `u = 19 mm` never false-latch `JAM`; synced automatically across Firmware C++, Core C++, and Dart via `sync_ballboy_spec.py`!)*.
  - **Firmware safety:** Immediate `DRV8871` cutoff on E-STOP / BLE disconnect / `JAM` / limp-home; **`RS-390` pickup pull & slew ramp gated on `sled_homed`** (prevents ball slamming retracting sled & prevents false `intake_stall_fault`).
  - **5 kHz multi-body feed proof (`ballboy/sim/sim_ball_feed_physics.py`):** `3/3` single-ball launches dry & wet (`+26°` & `0°`), `0` double-feeds, `+55..58 mm` Ball #2 margin, `75–91×` stopped-wheel brake retention.

## Action Needed by Software Team
1. Pull `origin main` and plug **`(X_pod = +77.2, Y = +54.0, Z = +293.0 mm)`** (**`X_from_drive_axle = -22.8 mm`**!) into monocular ground-plane / net-rebound camera calibration (update any hardcoded old `Z = 322 mm` assumption).
2. Confirm UI copy mentions **`5010` silent fan** & **`1900 ms` single-ball feed window** (no packet/schema changes required; Flutter Tab 4 already passes `6/6` tests!).
3. *(Optional)* Add a brief status badge while `intake_pull_cmd` waits `< 1.5 s` for `sled_homed` before spinning the intake rollers.
