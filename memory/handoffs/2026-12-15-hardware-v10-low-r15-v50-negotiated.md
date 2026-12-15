# Hardware Handoff R15: TennisBot V10-Low-Fixed v5.0 (Negotiated Hard-Court MVP)

- **Date:** 2026-12-15
- **Status:** **PRO CAD PASS** (`adversarial-pro-reviewer` Rev D: 0 blockers, 0 collisions, 0 floating parts, 0 FOV clips) + **Dual-Reviewer Product/Engineering Consensus** (`~$219` marginal BOM / `~$240–$260` zero-stock Amazon cart, down `~$70` from `v4.3`).
- **CAD Master (SCAD only — STLs NOT exported until user says `"Freeze & Build STLs"`):** [`cad/v10_v50_negotiated.scad`](../../cad/v10_v50_negotiated.scad)

## What Changed in v5.0 vs v4.3
1. **D1 (Sensors):** Kept `2× VL53L1X` ToF (now mounted flush on front face of radar brow `X=247, Y=±24, Z=180`, 100% unobstructed), `HLK-LD2410C` radar, and `INA219` current sensor. Dropped sunlight-prone throat IR break-beam.
2. **D2 (Intake Roller & Float):** Kept `$5` `2GT` belt + `+18 mm` floating swingarms (`P1_Z=92 mm`, `roller_floating_travel_m=0.018 m`) + added snap-on grit/fuzz belt cap (`Y=76..78.5`, `3.5 mm` clear of outboard motor plate `Y=82..86`). PyBullet confirms soft `REV 4" 30A` flaps (`~450 N/m`) are required on the `0.52 Nm` motor (stiff `60A+` stalls).
3. **D3 (Open-Top Funnel Wings):** Replaced full `Z=76` roof plates with a uniform `28.0 mm` upper perimeter flange for open-top hand access to casters and intake motor.
4. **D4 (Self-Closing 1-Hand Lift-Out Coroplast Bin):** Detached ALL mast stays from the basket (`lateral stays -> (106, ±166.5, 28)` on deck, `forward stays -> (188, ±55, 174)` on brow posts). Replaced printed basket + fabric hood with a `$4` scored/folded open-top `4 mm` Coroplast bin (`Z=26.5..242`) with closed `Z=78` motor-shroud pockets (`|Y|=73..77`, zero floor holes), **bin-mounted `56 mm` lower front sill + 1-way gravity tines (`X=98, Z=56..134`)** that lift with the bin and swing shut against the sill, and a **rear-biased fold-flat top bail handle (`X=-105`)** that naturally tilts the bin `~10°` backward on lift. Stationary chassis upper front baffle (`Z=134..216`) stays strictly at `X>=101`.
5. **U1/U3 (Rear-Camera-Forward White ASA Cradle + 5015 Cooling):** Mounted iPhone rear-camera-forward (`+X`, `15°` downward pitch, `0.5x` ultrawide unobstructed) with open `-X` OLED viewing/cooling window, `+4 mm` cased-iPhone tolerance, top flip-clip, flared `≤10 mm` sun visor (zero FOV clip), side-mounted `5015` blower seated on the `+Y` ASA frame, and `$3` isolated `12V→USB-C` phone power buck off the E-stop bus.
6. **U2 (`Z=208` Forward-Fold Mast):** Mast folds `90°` forward cleanly over the `Z=192` brow and `Z=216` baffle (`242.5 mm` true folded OAH with bail folded; side-mounted `M5` thumb-knob at `Y=+22`; zero wires crossing hinge).
7. **U4 (Ryobi Bay, Offset E-Stop & CG Handles):** Right-side-up Ryobi `18V ONE+` pack lifts straight `+Z` with `25 mm` lateral finger clearance; `20A` E-stop pod offset outboard at `(-238, +118, Z=60..88)`; dual CG grab handles raised to `Z=92` (`9 mm` clear above `Z=78` rub-rails).

## Software Impact
- **Camera pose unchanged** (`15°` down, `0.5x` ultrawide, `Z=0.445 m`, `X=+0.150 m` — `+15 mm` forward offset vs `v4.3`, negligible vs `413 mm` near edge).
- **Basket capacity remains `30` balls** (`v10Low`).
- **Throat IR dropped:** Firmware/app should rely on `INA219` intake current spike + vision confirmation instead of a throat IR pulse.
