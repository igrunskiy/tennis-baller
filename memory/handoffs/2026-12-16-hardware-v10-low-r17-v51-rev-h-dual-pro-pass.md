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
