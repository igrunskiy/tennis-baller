# Hardware → Software Handoff (Round 32 — `2026-12-20`)

**Locked Hardware Profile:** `TennisBot V10-Low-Fixed v5.1` (**`Rev Z5`** — **Amazon Tourna Ballport 80 Edition**, `22/22` watertight STLs `zmin = 0.00`)
**Supersedes:** R31 (`Rev Z4` custom 352 mm white basket)

---

## 1. What Changed & Why (Founder Decision + Dual-Pro Audit)
- The Founder decided our custom `352 mm` wide basket looked too bulky and chose to mount an off-the-shelf **\$39 Amazon Tourna Ballport 80** (`13" × 9" × 12"` = `330 × 229 × 305 mm`, matte-black molded polypropylene, `29.5"` standing height on wire U-legs) instead!
- **35% slimmer:** Sits `100%` flat on the `Z = 26 mm` deck right between the rear hub-wheel clamps (`|Y| = 114.5 mm` vs `±150 mm` clamps -> `+35.5 mm` open deck space per side, zero custom basket fabrication!).
- **Dual-Pro Physical Fixes Included in `Rev Z5`:**
  1. **Camera Mast Raised `+22 mm` (`Z_lens = 454.4 → 476.4 mm`):** Because the Ballport 80 sits at `Z_rim = 331 mm` (`+13 mm` taller than `Rev Z4`), the top-drop hood moved up to `Z = 420 mm` (`+78 mm` exit clearance above rim). Raising the twin carbon pillars + white ASA phone cradle by `+22 mm` keeps the cradle bottom at `Z = 425.6 mm` (`+5.6 mm` clear of the hood -> ZERO collision!) and gives slightly better court look-ahead.
  2. **\$3 Drop-In `8°` Slick HDPE Floor Insert:** Covers the Ballport's open bottom pickup bars (prevents balls dropping into deck truss cutouts) and rolls dropped balls smoothly rearward (`~65–72` honest autonomous balls per run).
  3. **Quick-Pin Leg Clevises:** Bolt-on quick-pin side clips let the stock `20.5"` Ballport steel wire legs pop on/off in 2 seconds at the bench without chewing out the factory plastic sockets.

---

## 2. Software Team Action Item (ONLY 1 Small Constant!)
- **Camera Mount Height (`+22 mm`):** `camera_pose_v10_low.mount_height_m` updated from **`0.454 m` → `0.476 m`** (`lens_cad_mm: [179.8, 54.0, 476.4]`, pitch still `27.0°`, lateral offset still `+0.054 m`).
- Run `python3 tools/sync_spec.py` (already run & verified by Hardware in this commit — `SPEC SYNC PASSED` across JSON, Dart, Swift, C++, and Web!).
- **Everything else unchanged:** Hub-motor drivetrain (`90 CPR` Hall + VESC `UART 250 Hz`), `AS5600` wing pods, `BNO085`, `VL53L1X` ToF, `12.8V 6Ah 4S LiFePO4` battery, and all 18 C++ safety tests are `100%` unchanged!
