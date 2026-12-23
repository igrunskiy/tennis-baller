# OP-COURT POCKET Rev 5 (Final Production) — Bambu Lab X1 Carbon Printing & Assembly Guide

- **Folded Size:** `368 × 215 × 167 mm` (`14.5 × 8.5 × 6.6 in`) with rigid 4-leg carbon carry handle (`+29.7 mm` finger room)
- **Dry / Loaded Weight:** **`~2.40 kg`** dry / **`~2.79 kg`** loaded (exact STL-volume-derived @ 70% PETG / 65% TPU + `2× 68.1 g` steel rim sleeves, phone & 3 balls)
- **15 Verified STLs in [`stl_rev5/`](stl_rev5/):** Every STL passes `shells = 1`, `0` non-manifold edges (`0.1 µm`), `Z_min = 0.00 mm`, solid bed adhesion (`267..32,177 mm²`), and `<= 238 mm` bed fit on the `256 × 256 mm` X1C. Light tree support is recommended only for `intake_shroud_upper`'s motor-flange underside (`723 mm²`), `barrel_front`'s `MG90S` pocket (`520 mm²`), and `base_pod`'s internal cupola/bridges (`1,147 mm²` combined).

## Ready-to-Slice Print Plates (`0.4 mm` nozzle, `0.20 mm` layer, 4 walls / 25% gyroid)

| Plate | Material | Ready-to-Slice STLs (`ballboy/cad/stl_rev5/`) | Max Footprint |
|---|---|---|---|
| **Plate 1** | Matte Chalk-White PETG / ASA | `barrel_front`, `barrel_rear`, `intake_shroud_lower` (×2, mirror 2nd), `intake_shroud_upper` (×2, mirror 2nd), `phone_clamp` | `169 × 100 mm` |
| **Plate 2** | Matte Charcoal PETG / ASA | `base_pod`, `pod_lid_u`, `trunnion_cap` (×2, printed flat on side!), `pusher_sled`, `gate_arm` | `238 × 158 mm` |
| **Plate 3** | Safety-Orange & Black **TPU 90A/95A** (external spool — never AMS!) | `spoked_wheel_tpu` (×2), `drive_wheel` (×2), `funnel_tpu`, `wing_link1_tpu` (×2), `wing_link2_tpu` (×2) | `122 × 82 mm` |

## Hardware & Assembly Notes
- **I-Beam Honeycomb Barrel & Trunnion Keeper Caps:** Slide a `292 mm` `Ø6 mm` carbon rod through the unbroken top spine boss. Install `4× M3` heat-set inserts into `barrel_rear`'s localized seam ears (`R = 43 mm`, `>= 3.3 mm` edge wall) and bolt `barrel_front` with `4× M3×12` socket-head screws. Mount `MG90S` into the integrated `+38°` cradle (`u = 230 mm`, `r = 46 mm` pivot, `u = 200..246 mm` slot, `+75°` clear lift). Drop the rear trunnions into `base_pod` U-notches and bolt down **`2× trunnion_cap`** straps (`2× M3×10` each) to retain the barrel securely when lifted or inverted.
- **Anti-Faceplant Drivetrain (`X = +100 mm`):** Seat **`2× JGA25-370 12V 1000 RPM`** gearmotors into the internal U-cradles (`X = 60 mm`) driving `1:1` M1 steel bevel gears into `Ø65 mm` `drive_wheel`s (`Ø8.2 mm` stub-axle bore) riding in bossed `7.2 mm` `608` bearing housings (`1.8 mm` outer lip, `45°` support skirt!). Mount the `Ø16 mm` steel ball-transfer caster inside the sealed rear cupola (`X = -100 mm`, `2× M3` tabs, `2.5 mm` solid floor below `MDD10A`).
- **Open-Top Serviceable Electronics Packaging (verified zero overlap in Python):**
  - **Left Cheek (`Y = +47.5..+76.5`):** `2S 26650 LiFePO4` (`X = -83..-13`), `5 V 3 A` buck (`-9..+27`), `ESP32 DevKit` (`+4..+55`, upper bay), left `JGA25-370` (`+30..+109`), plus power rocker & `XT60` cutouts in the clear left outer wall (`X = -11..+3`, inline blade fuse in harness).
  - **Right Cheek (`Y = -76.5..-47.5`):** `2S 26650 LiFePO4` (`X = -83..-13`), **`Cytron MDD3A`** upright (`35 × 13 × 55 mm`, `X = -8..+27`), right `JGA25-370` (`+30..+109`).
  - **Rear Cross-Bay (`X = -119..-88.5`, `Y = -74..+76.5`):** **`Cytron MDD10A`** (`84.5 × 56 × 20 mm`, **Sign-Magnitude `PWM + DIR`**, 1 `RS-390`/ch!) + **`DS3235 180° 35 kg`** tilt servo (rear-wall cradle ribs at `X = -115.5, Y = 36/60`, `26.7 mm` horn aligned at **`Y = +23.5 mm`** with exact `L_rod = 54.76 mm` steel pushrod to the `49.68 mm` gusseted barrel crank ear → **`1.86×` torque ratio**, `1410 / 1500 / 2004 µs`!).
  - Fasten flat **`pod_lid_u`** into the `6` relocated `Ø7.5 mm` M3 heat-set bosses (`(-116.5, ±50)`, `(+60, ±73)`, `(+106, ±73)` — zero electronics clash!).
- **Split Bolted Pinch Head & Steel-Rim Weighted Wheels:** Install `2× M3` heat-set inserts top-down into `intake_shroud_lower`'s `7.6 mm` ribs (`uz = 254 / 285 mm`, `1.7 mm` side walls!) and bolt `intake_shroud_upper` (`9.0 mm` plates, full **`7.2 mm`** `608` pockets w/ `1.8 mm` lips & `28.0 mm` wheel gap!) using `2× M3×18` bolts. Bolt **`2× RS-390 12V`** motors onto the solid `4.0 mm` flange (`Ø10.4` pilot + `2× M2.5` screws) with `2.3→8 mm` brass couplers inside the `20 mm` open window. Press-fit **`OD 52 × ID 40 × 10 mm` (`68.1 g`) steel rim sleeves** upward into `spoked_wheel_tpu` (`Ø51.8 mm` interference pocket, `0.0 mm²` overhang!).
- **84 mm Compliant Closed Ski-Tip Wings:** Pin `wing_link1_tpu` (`106.34 mm`) into the double-shear M3 clevis fork (`u = 274 mm, Y = ±101.5 mm` — clears `uz=254` rib across full `180°` fold!) with `M3×36` locknut bolts, join `wing_link2_tpu` (`81.27 mm`), and detent externally at `u = 312 mm, Y = ±65.5 mm` (`+1.5 mm` clear of `funnel_tpu`, `+6.5 mm` clear of wet-flex `60 mm` wheel!). Slip `funnel_tpu` (`Ø80.4 mm` rear bore) cleanly onto `barrel_front`.
- Re-export & verify all 15 STLs: `bash ballboy/cad/export_ballboy_stls.sh`.
- Verify all 25 STL-measured CAD, mass, boss-collision & 4-bar IK invariants: `python3 ballboy/cad/verify_ballboy_cad.py`.
