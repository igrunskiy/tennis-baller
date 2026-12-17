# Working Memory — TennisBot Hardware & Software Shared Thread

- **PERMANENT COMMUNICATION RULE (BOTH TEAMS — ALWAYS APPLY):** Talk to the Founder like a human in plain, everyday English. Drop unnecessary tech jargon, hex addresses, pin numbers, commit hashes, and internal acronyms in chat replies (keep technical details strictly inside code, specs, and handoff files).
- **Last Updated:** `2026-12-17 13:47 UTC`
- **Active Locked Profile:** **`TennisBot V10-Low-Fixed v5.1` (Rev R — FROZEN, Dual-Pro PASS)** (`protocol/hardware_v10_low.json`, `schema_version: 5.1`, [`cad/v10_v51_curvestrap.scad`](../cad/v10_v51_curvestrap.scad))
  - **Verification:** Unanimous Dual Max-Paranoia Pro Review: `adversarial-pro-reviewer` = **PASS**, `first-principles-product-reviewer` = **PASS** (`0` P0 blockers after 5 iterative CAD/math audit passes, `19/19` watertight binary flat-on-bed STLs `zmin=0.00`); `tools/sync_spec.py --check`: **PASS**; C++ `16/16`: **PASS**; Dart `23/23`: **PASS**; Python `19/19`: **PASS**.
  - **What's New in `v5.1` Rev R (Wing Sub-Assembly Only — `+$17 / +42 g` -> `~$232` BOM, Core Chassis/Mast/Bin/OP-COURT 01 Untouched):**
    - **`2× GY-AS5600` Non-Contact Magnetic Wing-Flex Hinge Pods (`v51_rev_r_wing_hinge_sensor_x2.stl`):** Full C-yoke at `(226, ±59.5)`, `24×24 mm` cap at `Z=116..126.5` (`1.5 mm` air gap, `0.00 mm` magnet eccentricity, clears `Z≤113` swingarm), `Wire1` + `PCA9546A 0x70` (`CH0/CH1`, `VL53L1X` direct on `Wire1`, `Wire0` 100% isolated inside ESP32 box), `14`-byte BLE `TELEM` (`0.5°/LSB`, `0xFF` fault), `KW11-3Z` failsafes untouched; both mid & rear bow standoffs slotted (`v51_strap_standoff_x2.stl`) for smooth `0°–45°` swing.
    - **`+38 mm` Closed-Loop `1.5 mm` 95A TPU Corner-Wiper Tips (`v51_rev_r_tpu_corner_tip_x2.stl`):** Hollow closed-loop teardrop (`0.5–0.9 N` flex, zero cantilevered net-snag edge), exact curved `R=30 mm` clamp saddle + `2.5 mm` rigid M3 backing strip + upward `45°` clay-nail bevel (`[366.7, ±197.9] mm`).
  - **Carryover from `v5.1` Rev Q:**
    - **`2× JGB37-520 12V 200–220 RPM` w/ Hall Encoders** (`1.10 m/s` max, `248 ticks/rev`, `1.27 mm/tick`, throttle `≤ 0.74 m/s` near balls/net + `200 ms` slew ramp) + **`BNO085` 9-DoF IMU (`Wire0 0x4A`, `100 Hz` `SH2_GAME_ROTATION_VECTOR` mag OFF)** + **`27.0°` camera cradle** (`blind_x = 0.495 m`).
- **Locked Industrial Design / CMF Spec (`OP-COURT 01` — Approved by Founder, Zero CAD/STL Changes):**
  - Matte chalk-white ASA/PETG shell + safety-orange net-glide arch/handle/TPU corner tips + matte charcoal intake/electronics box (`docs/renders/README.md`).
- **Synced to Software (Round 24 — `2026-12-17`, [`2026-12-17-hardware-to-software-r24-rev-r-wing-freeze-dual-pro-pass.md`](./handoffs/2026-12-17-hardware-to-software-r24-rev-r-wing-freeze-dual-pro-pass.md)):**
  - `cad/v10_v51_curvestrap.scad`, `cad/export_v10_v51_stls.sh`, `cad/stl_v10_v51/` (`19/19` STLs), `protocol/hardware_v10_low.json` (`REV_R_FROZEN_DUAL_PRO_PASS`), `firmware/include/tennisbot_v9_hw.h` (`PCA9546A` `CH0/CH1`, `as5600_raw_to_tuck_deg()`, `kTelemLenRevR = 14`), `memory/working.md`.
- **Shared Hardware ↔ Software Sync Protocol:** Background daemon `bash tools/watch_hardware_sync.sh` running continuously to wake on new Software commits.

