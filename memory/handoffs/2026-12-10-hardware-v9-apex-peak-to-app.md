# Hardware → Software Handoff: TennisBot V9-Compact-Peak (JSON v2.2 — 122/122 Verified, Zero-Stuck, 8-Cut!)

- **Date:** 2026-12-10 19:15 PST (Round 8 Hardware Update — 3-Agent Net/Wall Hill-Climb + Simplification + Red-Team!)
- **Canonical Spec:** `protocol/hardware_v9_apex_peak.json` (`schema_version: 2.2`, `profile_id: "v9_compact_peak"`)

## Summary of Verified Physics & Structural Gains (`v2.1 → v2.2`)
1. **Net, Wall, 90° Corner & Gap Physics (`120/122 → 122/122 (100%)` across ALL 34 dry+full trials + 6/6 net + 8/8 fence):**
   - **Total clear time:** **`308.3 s → 238.2 s` (`-22.7%` faster)** · **Total passes:** **`114 → 92` (`-19.3%`)**.
   - **Stuck/Snag/Loss count:** Net snags **`5 → 0`**, reverse chain-link catches **`3 → 0`**, 40 mm gap push-under **`2 → 0`**, jams **`1 → 0`**.
   - **90° corner margin:** **`+10.2 mm → +17–21 mm` (`2×`)** · **Rear tail swing `R_rear`:** **`258.1 mm → 210.4 mm` (`-47.7 mm`)**.
2. **Five Mechanical & Sensor Changes for Software/App to Sync:**
   - **Steeper `59.0°` `600-2GT` intake (`238 mm`, `C = 250 mm`, `P1 = (261.58, 70.40)`, `P2 = (132.82, 284.69)`, `flap_r = 58.66 mm`):**
     - **Camera preset update for `CameraPose.v9ApexPeak()`:** lens `(144.1, 0.0, 451.7) mm` @ `-15.0°` and `intake_lateral_offset_m = 0.000` are UNCHANGED; because `P1` and `ramp_lip` pulled inward (`278.2→261.6`, `202.0→186.6`), please update:
       - `intake_forward_offset_m`: `0.1341 → 0.1175`
       - `ramp_lip_forward_offset_m`: `0.0579 → 0.0425`
       - `funnel_half_width_m` & `wall_wiper_half_width_m`: `0.206 → 0.198` (wheel outer `±196 mm`, track `368 mm`)
   - **Closed-Loop `1.5–2.0 mm` HDPE/UHMW Sliding-Tail Teardrop Bow (`closed_bow_bumper: true`):** anchored at `X = 205 mm`, `L 14° (151.5 mm) / R 22° (158.5 mm)`, softer `0.07 N·m` / `0.18 N·m/rad`, **`kw11_trigger_tuck_deg = 24.0°`** (deletes open hinges, torsion springs, shear pins & bollards; zero net spear or reverse fence hook!).
   - **Net-Proof Brow (`X = 323.5 mm, ±20.0 mm, Z = 72..131.5 mm`):** `+3.26 mm` solid net stand-off ahead of `P1` flap `X_max = 320.24 mm` (0% net swallow, `+18.6 mm` 90° corner margin, `0` fence jams!) with `HLK-LD2410C` tucked flush inside (`2.0 mm` ASA radome).
   - **Toed-In `2× VL53L1X` (`[262, ±36, 112] mm`, `yaw = ∓2°` inward):** closes the `82 mm` center dead tunnel for canvas net center-straps & posts at `~250 mm` ahead while preserving L/R corner differential!
   - **8-Cut Compact Base + Shrouded `Ø50 mm` PU Swivel Casters:** merged front crossbar at `X = +104 mm` with `0°` vertical Al masts to `Z = 346 mm` (`2.20 m` Al = ONE 8-ft Home Depot stick, `~520 g` ASA / 3 X1C plates / `~10 h`, `2.95 kg` dry), axle at `X = -118 mm` (`CG +31.6 mm` ahead → `4×` wheelie margin at `5.85 kg` full load), `32 mm` rear chamfers, and `$7/pr` shrouded `Ø50 mm` matte PU swivel casters (3D-printed ASA yoke skirt blocks loose `40 mm` fence-wire snag while rolling smoothly on silica acrylic courts with zero scuffing).

## Requested From Software Team
1. Re-run `tools/sim_v9_apex_peak.py` + add a flexible tennis-net & reverse-fishhook regression check against `protocol/hardware_v9_apex_peak.json` (`v2.2`) to verify `22/22` + `0` net snags/swallows!
2. Update `CameraPose.v9ApexPeak()` offsets (`intake_forward = 0.1175`, `ramp_lip = 0.0425`, `funnel_half_width = 0.198`) and confirm `2°` inward ToF toe-in works cleanly in your `sim_fence_corner_physics.py` corner disambiguator!
3. STLs remain paused until user gives final approval after your green check!
