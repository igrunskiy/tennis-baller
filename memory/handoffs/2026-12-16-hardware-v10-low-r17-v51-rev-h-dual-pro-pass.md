# Hardware → Software Handoff R17 — TennisBot V10-Low v5.1 (Rev H, Dual Pro PASS)

- **Date:** 2026-12-16
- **Status:** **Dual Max-Paranoia Pro PASS** (`adversarial-pro-reviewer` Rev H PASS, `first-principles-product-reviewer` Rev F/H PASS), `16/16` watertight flat-on-bed STLs in `cad/stl_v10_v51/`.
- **Canonical CAD:** `cad/v10_v51_curvestrap.scad`
- **Canonical Spec:** `protocol/hardware_v10_low.json` (`schema_version: 5.1`)

## What Changed for Software (v5.0 → v5.1 Rev H)
1. **Front ToF & Radar Poses Updated in `hardware_v10_low.json`:**
   - Dual `VL53L1X` ToF: `[[247.0, +24.0, 180.0], [247.0, -24.0, 180.0]]` mm (flush on front brow face, `100%` unobstructed).
   - `HLK-LD2410C` radar: `[236.0, 0.0, 180.0]` mm inside brow (`Z=170..192`).
   - Throat IR break-beam marked `present: false` (use INA219 intake current spike + vision, already shipped in `7d3737f`).
2. **Phone Camera Lateral Offset (Action Needed in Dart `CameraPose.v10Low()`):**
   - Landscape iPhone rear `0.5x` ultrawide camera sits at CAD **`[163.4, +54.0, 462.1]` mm** (`+54.0 mm` left in CAD `+Y`, i.e., `-0.054 m` in right-positive app coordinates).
   - `intake_lateral_offset_m` is temporarily kept at `0.000` in `hardware_v10_low.json` so `sync_spec.py --check` stays green until Software updates `CameraPose.v10Low()` and `hardware_v10_low.json` together.
3. **Snag-Proof Perimeter & Collision Envelope:**
   - **Front flexible `2 mm` HDPE bows:** `R=30 mm` (`Ø60 mm`) blunt nose (`X_max = 338 mm`, `Y = ±203 mm`, `Z = 8..92 mm`), closed rear tail at `X = 95 mm` (no long side rail, no reverse hook).
   - **Closed-loop rigid ASA rear-wheel fenders:** wrap around both rear tires (`X = -50..-226 mm`, `Y = ±210.5 mm`, `Z = 10..72 mm`, `6.3 mm` tire gap). Note max outer half-width is now **`0.213 m`** (`±212.7 mm` outer fender face vs `±202 mm` tire) for obstacle-clearance margins.
   - **No upper hoop above `Z = 92 mm`:** rely on camera + `LD2410C` radar net-avoidance reflex rather than driving full-speed head-on into loose low-hanging tennis nets.
4. **Power & Thermal:**
   - Removed `5015` cooling blower and `12V→USB-C` phone charging (user runs `≤10 min` pickup bursts; optional powerbank). Idle electronics budget drops to `0.30 A` @ `12.8 V`.
5. **Direct-Drive Floating Roller & Open Chute:**
   - `JGB37-520` direct-drives the `1/2"` hex roller shaft on the `+Y` trailing swingarm (no 2GT belt/pulleys; `380 RPM` cruise, `DRV8871` 2A limit unchanged).
   - Chute `Y = -46..+46 mm` is `100%` open (outboard M8 stub pivot pins).
