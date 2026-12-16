# Hardware → Software Handoff R17 — TennisBot V10-Low v5.1 (Rev H, Dual Pro PASS + Full Rationale)

- **Date:** 2026-12-16
- **Status:** **Dual Max-Paranoia Pro PASS** (`adversarial-pro-reviewer` Rev H PASS, `first-principles-product-reviewer` Rev F/H PASS), `16/16` watertight flat-on-bed STLs in `cad/stl_v10_v51/`.
- **Canonical CAD:** `cad/v10_v51_curvestrap.scad`
- **Canonical Spec:** `protocol/hardware_v10_low.json` (`schema_version: 5.1`)
- **Verification:** `sync_spec.py --check` PASS, Dart `22/22` PASS, Python `19/19` PASS.

## 1. Already Applied & Verified in Repo (Pull `origin/main`)
- **`CameraPose.v10Low()` (`packages/tennisbot_core/lib/src/geometry.dart` + `protocol/hardware_v10_low.json` + `tools/sync_spec.py`):**
  - Updated to exact `v5.1` landscape iPhone rear `0.5x` lens pose: CAD `[163.4, +54.0, 462.1]` mm (`mountHeightM = 0.462`, `intakeForwardOffsetM = 0.027`, `rampLipForwardOffsetM = 0.022`, `intakeLateralOffsetM = +0.054`, `funnelHalfWidthM = 0.203`, `wallWiperHalfWidthM = 0.213`).
- **Front Brow ToF & Radar (`protocol/hardware_v10_low.json` + `tools/sim_halfcourt_v2_honest.py` + `tools/test_tools.py`):**
  - Dual `VL53L1X` ToF updated to `[[247.0, +24.0, 180.0], [247.0, -24.0, 180.0]]` mm (`tof_x = 0.397 m`, `tof_hy = 0.024 m` in axle frame).
  - Calibrated `pol.tof_stop_m = 0.175` (`eff_tof_stop = 0.136 m` → `0.533 m` clean fence-turn margin) in `v30_tsp_hall_policy`.
  - `HLK-LD2410C` radar at `[236.0, 0.0, 180.0]` mm; throat IR marked `present: false` (use INA219 + vision).

---

## 2. Complete Hardware Design Rationale (Why Every Subsystem Is Built This Way)

### A. Net & Fence Anti-Stuck Perimeter (Hardware ↔ Software Split)
- **`R=30 mm` (`Ø60 mm`) blunt nose & `Z=8..92 mm` height on front flex bows:** Tennis net squares are `~45 mm` and chain-link diamonds are `~50.8 mm` (`71.8 mm` diagonal). Earlier sharp noses (`~10–14 mm` radius) could poke into a mesh square and hook. `Ø60 mm` is physically wider than a mesh opening, and `84 mm` bow height exceeds the `71.8 mm` chain-link diagonal.
- **Hand-bendable `2 mm` HDPE strip + NO rigid locking diagonal strut:** Removing the diagonal compression rod makes the bow genuinely compliant on glancing fence hits (absorbs bumps instead of jamming or snapping standoffs).
- **Closed rear bow tail (`X=95`) + closed-loop rigid ASA rear-wheel fenders (`Z=10..72`, `Y=±210.5`):** Open rear wing tips and open-ended wheel guards act as **reverse harpoons** when backing up or pivoting along fences/nets. Wrapping a closed-loop fender around the entire rear wheel (`X=-50..-226`, `6.3 mm` tire gap) blocks both forward tire-pinch (`Z=10..26`) and reverse snagging.
  - *Software implication:* Max outer half-width is now **`0.213 m`** (`+11 mm` wider than the `0.202 m` tire) — respect `±0.213 m` in fence-hugging and escape turns.
- **No upper hoop above `Z=92 mm`:** Tying a rigid upper rod from the front bow to the `Z=180` radar brow locked the flex bow rigid. Therefore **hardware owns low-zone grazing (`Z=8..92`) and reverse wheel glides**, while **software owns upper-zone (`Z>92 mm`) sagging-net prevention** via vision net detection + `LD2410C` stealth-creep (`≤30%` drive, `50%` roller).

### B. Intake Roller, Direct-Drive, & Ball Chute
- **Direct-drive floating roller (`JGB37-520` @ `370–400 RPM` on `+Y` trailing `75 mm` swingarm):** Replaced the `2GT` belt/pulleys/grit-cap to cut part count, cost, and grit-wear failure points. Uses `1/2"` hex shaft (`11 mm` coupler engagement) and `R8-Hex` unflanged bearings.
  - *Software implication:* Roller speed (`380 RPM` cruise, `50%` net stealth) and `DRV8871` `2.0 A` stall limit are unchanged; soft **REV 4" 30A** flaps are mandatory (stiffer flaps stall the `0.52 Nm` motor).
- **Integrated `20.5 mm` ID ASA motor/coupler guard hood:** The naked `+Y` motor and coupler bay (`Z=73..110`) was a net-cord snag trap; enclosing it keeps cords off spinning parts.
- **Outboard M8 stub pivot pins (`|Y|=47..82`):** A full-width swingarm pivot rod previously cut straight across the `Y=-46..+46` chute and physically blocked `Ø67 mm` balls. Stub pins leave the chute `100%` open.
- **Hard-court ramp lip (`Z=6.8 mm` top / `5.52 mm` underside):** Clears `5 mm` outdoor acrylic expansion seams without catching.

### C. Sensors & Camera Mount
- **Flush front brow `VL53L1X` ToFs (`[247, ±24, 180]`) + `HLK-LD2410C` radar (`[236, 0, 180]`):** Moving ToFs flush onto the front brow face eliminates bow-occlusion blindspots and adds dedicated wire tunnels. `tof_stop_m` was bumped to `0.175 m` (`0.533 m` axle stop) for clean corner-free escape pivots.
- **Throat IR break-beam removed (`present: false`):** Outdoor sunlight blinds cheap IR break-beams; ball counting relies on **INA219 intake current spikes + phone vision** (already shipped in `7d3737f`).
- **Landscape iPhone rear `0.5x` ultrawide at CAD `[163.4, +54.0, 462.1]` mm (`15°` down):** Keeps the phone high enough for full court lookahead and `0.5x` close-in coverage; `+54.0 mm` left offset is compensated in `CameraPose.v10Low()` (`intakeLateralOffsetM = +0.054`).
- **Zero-fan white ASA easy-slide cradle + upright mast lock pin (`X=113, Z=218`):** User runs `≤10 min` pickup bursts between rallies/drills (not 2-hour continuous runs), so the `5015` cooling fan and `12V→USB-C` phone charger were removed to cut weight, wiring, and failure points (user can plug a powerbank if needed). White ASA reflects sun; `+Y`-open slide-in + Velcro strap prevents drops on the `15°` tilt; second `Ø5 mm` pin locks the mast rigid upright (no camera pitch drift on bumps) while still folding `90°` forward at `Z=208` with `0` wires across the hinge.

### D. Power, Battery Placement, & Electronics Box
- **Ryobi `18V ONE+` battery kept in rear bay (`X=-280..-198`, vertical `+Z` drop-in):** Explicitly evaluated placing the battery in front of the basket and rejected it — moving it forward drops rear drive-wheel traction from `~84%` to `~53%`, overloads front casters, and collides with the intake chute.
- **2-part open-top `64 mm` E-stop electronics box (`Y=+88..+154`) + bolt-on lid:** Deep enough for the `35 mm` internal E-stop switch body above the `58×46 mm` `MDD3A` + stacked `ESP32`/`DRV8871`/`INA219`, with top-down PCB drop-in and zero clash with the rear-wheel fender feet.
- **Power budget:** Dropping the `5015` fan lowers idle electronics draw to `~0.30 A @ 12.8 V`.

### E. Chassis, Drivetrain, & Lift-Out Bin
- **`6 mm` Birch/HDPE deck (`Z=20..26`) + `54 mm` caster domes:** Upgraded from `4 mm` so caster cutouts keep strong outer ligaments and accept proper M4 countersinks; `54 mm` dome clearance fits real `Ø38 mm` 360° PU swivel casters.
- **Self-closing 1-hand Coroplast bin (`30`-ball capacity):** Capped front wall above `Z=140` + `12 mm`-overlap one-way tines behind the `Z=56` sill + CG-balanced bail (`X=-42`) so lifting a full bin never dumps balls out the front.
- **Side webbing carry cleats (`4×`, `X=-25..+55, Y=±160`):** Replaced cramped `61 mm` rigid deck handles (which didn't fit fingers next to the bin) with fold-flat nylon webbing loops for trunk carry.
