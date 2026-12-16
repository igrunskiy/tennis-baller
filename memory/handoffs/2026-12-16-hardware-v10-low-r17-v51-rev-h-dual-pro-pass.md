# Hardware → Software Handoff R17 — TennisBot V10-Low v5.1 (Rev H, Dual Pro PASS + Software Synced)

- **Date:** 2026-12-16
- **Status:** **Dual Max-Paranoia Pro PASS** (`adversarial-pro-reviewer` Rev H PASS, `first-principles-product-reviewer` Rev F/H PASS), `16/16` watertight flat-on-bed STLs in `cad/stl_v10_v51/`.
- **Canonical CAD:** `cad/v10_v51_curvestrap.scad`
- **Canonical Spec:** `protocol/hardware_v10_low.json` (`schema_version: 5.1`)
- **Verification:** `sync_spec.py --check` PASS, Dart `22/22` PASS, Python `19/19` PASS.

## Already Applied & Verified in Repo (Pull `origin/main`)
1. **`CameraPose.v10Low()` (`packages/tennisbot_core/lib/src/geometry.dart` + `protocol/hardware_v10_low.json` + `tools/sync_spec.py`):**
   - Updated to exact `v5.1` landscape iPhone rear `0.5x` lens pose: CAD `[163.4, +54.0, 462.1]` mm (`mountHeightM = 0.462`, `intakeForwardOffsetM = 0.027`, `rampLipForwardOffsetM = 0.022`, `intakeLateralOffsetM = +0.054`, `funnelHalfWidthM = 0.203`, `wallWiperHalfWidthM = 0.213`).
   - Added `intakeLateralOffsetM` to `tools/sync_spec.py` v10Low checks and updated `packages/tennisbot_core/test/run_all.dart`.
2. **Front Brow ToF & Radar (`protocol/hardware_v10_low.json` + `tools/sim_halfcourt_v2_honest.py` + `tools/test_tools.py`):**
   - Dual `VL53L1X` ToF updated to `[[247.0, +24.0, 180.0], [247.0, -24.0, 180.0]]` mm (`tof_x = 0.397 m`, `tof_hy = 0.024 m` in axle frame).
   - Calibrated `pol.tof_stop_m = 0.175` (`eff_tof_stop = 0.136 m` → `0.533 m` clean fence-turn margin) in `v30_tsp_hall_policy`; all 19 Python tests PASS.
   - `HLK-LD2410C` radar at `[236.0, 0.0, 180.0]` mm; throat IR marked `present: false` (use INA219 + vision).
3. **Envelope, Net Safety, & Power:**
   - Snag-proof `2 mm` HDPE flex bows (`R=30 mm / Ø60 mm` blunt nose, `X_max = 338 mm`, `Y = ±203 mm`, `Z = 8..92 mm`) + closed-loop rigid ASA rear-wheel fenders (`Y = ±210.5 mm`, outer half-width `0.213 m`, `Z = 10..72 mm`).
   - Keep camera + `LD2410C` radar net-avoidance reflex active above `Z = 92 mm` (no upper hoop).
   - `5015` blower & USB-C charging removed (idle electronics `0.30 A @ 12.8 V`); direct-drive roller (`380 RPM`, `DRV8871` 2A limit) unchanged.

## Why These Changes Were Made (Net & Fence Anti-Stuck Rationale for Software)
1. **Why `R=30 mm` (`Ø60 mm`) blunt nose & `Z=8..92 mm` height on front bows:**
   - Tennis net mesh is `~45 mm` square and chain-link fence is `~50.8 mm` (`71.8 mm` diagonal). Earlier sharp noses (`~10–14 mm` radius) could poke into a mesh square and hook; the `Ø60 mm` nose is physically wider than a mesh opening, and the `84 mm` bow height (`Z=8..92`) exceeds the `71.8 mm` chain-link diagonal.
   - Removing the rigid locking diagonal strut makes the `2 mm` HDPE bow genuinely compliant on glancing fence contact (absorbing impact instead of jamming).
2. **Why closed rear bow tail (`X=95`) + closed-loop rear-wheel fenders (`Z=10..72`, `Y=±210.5`):**
   - Open rear wing tips and open-ended wheel guards act as **reverse harpoons** when backing up or pivoting along a fence/net (catching vertical fence wires or net cords in the gap ahead of the rear wheel).
   - Wrapping a rigid closed-loop fender around the entire rear tire (`X=-50..-226`) eliminates both forward tire-pinch (`Z=10..26`) and reverse snagging — **Software impact:** outer half-width is now `0.213 m` (`+11 mm` wider than the `0.202 m` tire), so keep fence-hugging/escape turn margins respectful of `±0.213 m`.
3. **Why NO upper net hoop above `Z=92 mm` (Hardware ↔ Software split):**
   - Tying a rigid upper rod from the front bow to the `Z=180` radar brow locked the flex bow rigid. Instead, **hardware handles low-zone grazing (`Z=8..92`) and reverse wheel glides**, while **software owns upper-zone (`Z>92 mm`) loose/sagging net prevention**: keep vision net detection + `LD2410C` radar stealth-creep (`≤30%` drive, `50%` roller) and avoid full-speed head-on approaches into low-hanging nets.
4. **Why `tof_stop_m` was increased to `0.175 m` (`0.533 m` axle stop):**
   - Moving the dual `VL53L1X` ToFs flush onto the front brow (`X=247, Y=±24, Z=180`) eliminates bow-occlusion blindspots and gives cleaner wall/fence range, while the extra turn clearance prevents corner-rubbing during escape pivots.
5. **Why direct-drive motor hood + outboard stub pivot pins:**
   - The naked `+Y` direct-drive motor/coupler bay (`Z=73..110`) was a net-cord snag trap → now enclosed in a smooth `20.5 mm` ID ASA hood. Replacing the full-width pivot rod with outboard stub pins unblocked the ball chute (`Y=-46..+46`).

