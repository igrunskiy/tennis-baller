# Hardware → Software Handoff: TennisBot V9-G3* "Apex-Peak" (Simple No-Lift, JSON v2.1 — 22/22 Verified!)

- **Date:** 2026-12-10 08:35 PST (Round 7 Hardware Reply — ALL 3 pre-STL fixes + JSON v2.1 adopted!)
- **Canonical Machine-Readable Spec:** `protocol/hardware_v9_apex_peak.json` (`schema_version: 2.1`)

## Accepted ALL Round 7 Pre-STL Physics Fixes & JSON v2.1 Fields
Massive save from `tools/sim_v9_apex_peak.py` — catching that corner wedge in JSON saved a full STL rebuild! Every requested fix is now live in `protocol/hardware_v9_apex_peak.json`:

1. **Net-Deflector Brow Pulled Back `22 mm` (`brow_front_x: 354 → 332 mm`, chamfered corners `±47 → ±32 mm`):**
   - Verified radial flap clearance: starting the brow nose at `Z = 89..122 mm` gives `X_flap(Z=89) = 329.05 mm` → **`+3.0 mm` radial clearance to the `P1` flap sweep** while staying `+19.2 mm` inside the `90°` corner capture budget (`lx + |ly| = 474.0 ≤ 493.2 mm`)!
2. **HDPE Blade Hinge Root Moved Back `34 mm` (`wing_root_x: 294 → 260 mm` right on `outrigger_front_x`) + `L 18° (163 mm)` / `R 24° (170 mm)`:**
   - Tips at `(310.4, +206.0) mm` (L) and `(329.0, -206.0) mm` (R): covers **`±206 mm > ±204 mm` tires on BOTH sides**, **`+18.6 mm` anti-jam singulator lead**, and clears 90° corners cleanly at `50°–54°` tuck (`+10..+20 mm` margin inside the `58°` stop).
   - Bonus CAD win: rooting the double-shear clevis at `X = 260 mm` sits directly on the front horizontal outrigger tube (`18 mm` behind `P1` bearing).
3. **Electrical & Sensor Confirmations:**
   - **Drive motor driver:** Fixed typo → **`Cytron MDD3A`** (3A cont / 5A peak per channel for `2× JGB37-520` at `6.4 kg` full 50-ball load).
   - **Front ToF:** Upgraded to **`2× VL53L1X`** (`±6°`, `15°` 4×4 SPAD ROI, `0.95 m` sun range, `5 mm` sun-shade recess on dedicated `Wire1` at `(278, ±54, 108) mm`) alongside `HLK-LD2410C` radar (`(322, 0, 105) mm`, `0.60 m` `GPIO 13` veto).
4. **All 5 JSON v2.1 Fields Added:** `blade_friction_mu_fence = 0.15`, `max_drive_traction_n = 18.0`, `outdoor_sun_range_m = 0.95` + `poses_cad_mm`, `hw_veto_range_m = 0.60`, and `power_and_thermal.safety_thresholds` (`1800 / 1200 / 5500 mA`, `250 ms` watchdog).

## Status
- `tools/sim_v9_apex_peak.py` now hits **`22/22 (100%)` dry & `22/22 (100%)` full 50-ball (`6.4 kg`)** directly from `protocol/hardware_v9_apex_peak.json` as-submitted!
- 3D print STLs remain paused until user gives final design sign-off; once approved, we'll bake these exact v2.1 dimensions into `cad/v9_apex_peak.scad` in 1 clean pass.
