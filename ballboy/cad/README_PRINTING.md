# OP-COURT POCKET Rev 6.3 — Bambu Lab X1 Carbon Printing & Assembly Guide

- **Folded Capsule Size:** **`380 × 245 × 179 mm`** (`15.0 × 9.6 × 7.0 in`, incl. flush `side_fan_duct_4010` & wings outside `106 mm` tires!)
- **Dry / Loaded Weight:** **`2.57 kg` dry / `2.96 kg` loaded** (exact live STL-volume-derived mass verified by `python3 ballboy/cad/verify_ballboy_cad.py`!)
- **20 Zero-Mirror Watertight STLs in [`stl_rev6/`](stl_rev6/):** Every STL passes `shells = 1`, `0` non-manifold edges (`0.1 µm`), `Z_min = 0.00 mm`, solid bed adhesion (`198–21,228 mm²`), and `<= 240.0 mm` X1C bed fit. Explicit `_left` and `_right` cowls — **zero manual slicer mirroring!**
- **Slicer Note:** Enable **Tree Supports (on build plate only)** on `phone_cradle_rev6`, `barrel_front` (`35 mm` `MG90S` cradles), and `base_pod` (`CY-16A` pocket). `phone_shield_frame_rev6` prints 100% support-free (`3,985 mm²` bed, `0.0 mm²` overhang!). Use **`60 mm` `Ø8 mm` D-flat pinch shafts** (`lx = -35..+25`) for full `608` bearing + `GT2` pulley engagement.

## Ready-to-Slice Print Plates (`0.4 mm` nozzle, `0.20 mm` layer, 4 walls / 25% gyroid)

| Plate | Material | Ready-to-Slice STLs (`ballboy/cad/stl_rev6/`) | Max Footprint |
|---|---|---|---|
| **Plate 1** | Matte Chalk-White PETG / ASA | `barrel_front`, `barrel_rear`, `intake_cowl_lower_left`, `intake_cowl_lower_right`, `intake_cowl_upper_left`, `intake_cowl_upper_right`, `phone_shield_frame_rev6` | `180 × 92 mm` |
| **Plate 2** | Matte Charcoal PETG / ASA | `base_pod`, `pod_lid_u`, `trunnion_cap` (×2, flat on side), `sleeve_keeper_ring` (×2), `pusher_sled`, `escapement_rocker` (×2), `phone_cradle_rev6`, `side_fan_duct_4010` | `240 × 172 mm` |
| **Plate 3** | Safety-Orange & Black **TPU 90A/95A** (external spool) | `spoked_wheel_tpu` (×2), `drive_wheel` (×2), `funnel_tpu`, `wing_link1_tpu` (×2), `wing_link2_tpu` (×2) | `137 × 83 mm` |

## Hardware & Assembly Steps
1. **Grit-Sealed Dual-Bearing Drivetrain (`X = +100 mm`, `23.5 mm` Straddle):** Press **`4× 608-2RS`** bearings into the inner (`Y = ±52.0`) and outer (`Y = ±78.5`) open-chamber housings (`1.6 mm` solid opposite shoulders). Install **`1:1 M1 15T`** steel bevel pairs in the **`20.0 mm`** bevel chamber (`|Y| = 55.25..75.25`), fit `Ø8 mm` D-flat steel axles to **`drive_wheel`s** (`Y = ±97 mm`), and seat **`50 mm` `JGA25-370`** motors at `X = 35..85 mm`. Bolt **`CY-16A`** (`38 mm` pitch) using `M3` through-bolts into the rear cross-bay.
2. **Electronics & Dual-Buck Power (`base_pod`, Closed `2.5 mm` Front Walls):**
   - **Left Cheek (`Y = +47.0..+83.5`):** `2S 26650 LiFePO4` (`-83..-13`), `5 V 3 A` buck (`-9..+24`, lower), **`6.5 V 5 A` `DS3235` buck** (`-9..+24`, upper), `JGA25-370 L` (`+35..+85`, lower), **`ESP32 DevKit`** (`+27..+78`, upper).
   - **Right Cheek (`Y = -83.5..-47.0`):** `2S 26650 LiFePO4` (`Y = -75..-48.5`), **`4S 20 A BMS`** (`Y = -83..-75.5`), upright **`MDD3A`** (`48.3 × 43.2 × 13 mm` at `-10..+33.2`), `JGA25-370 R` (`+35..+85`).
   - **Rear Cross-Bay (`X = -119..-88.5`):** **`MDD10A`** (`84.5 × 62 × 20 mm` at `Z_loc = 7..69`) + **`DS3235 180° 35 kg`** bolted onto `Y`-facing `49.5 mm`-pitch tabs (`Z_loc = 27.25 & 76.75`, `14 mm` horn strictly inside `X ∈ [-114.1, -90.5]`, **`66.0 mm` pushrod**, **`5.01×` torque ratio**, `843 / 1186 / 2158 µs`!). Close `pod_lid_u` (`6× M3` into `Ø9.6 mm` heat-set bosses; `LidBoss_Rear_L` at `(-115.5, +76.5)`).
3. **Barrel, Open Side Spring Drum & Dual `MG90S` Gates (`ID = 72 mm`):** Route tilting wires through the hollow `Ø10 mm` right trunnion. Drop the **`3.5 N` constant-force spring drum** into the **open `+Y` side pod** (`u = 248, Y = +16`), pin with `M3` screw, route Dyneema cord down spine to **`pusher_sled`** (`[-37,-30]` tab). Mount **`2× MG90S`** single-finger gates at `28°` (`F = GPIO 18 u = 238.0`, `R = GPIO 4 u = 180.7` → **`9.98 mm` window!**) and `IR` break-beams (`u = 248 / 298`). Bolt **`trunnion_cap`s** flush inside stepped `Z_loc = 70.5 mm` pockets (**`0.00 mm` slop!**).
4. **Parallel-Axis `GT2 132 mm` Cowled Pinch Head:** Press **`68.1 g` steel sleeves** into `spoked_wheel_tpu` (`D-flat Ø8.1 mm` bore) and lock with **`sleeve_keeper_ring`** at solid **`R = 16.0 mm`** bolt circle (`3× M3`). Fit into **`31.0 mm`** cowl well (`lx = -15.5..+15.5`). Bolt **low-KV `RS-390` (`9,500–10,500 RPM`, `R >= 1.4 Ω`)** onto recessed **`4.0 mm` flange** (`u = 224`) driving `16T→16T` **`132 mm` `GT2 6 mm` belt (`50.0 mm` CD)** **above the flat upper deck (`lx = -25..-31`!)**, plus `SS41` Hall tach (`GPIO 21`). Slip **`funnel_tpu`** onto `barrel_front`, pin low wings (`lx = 0, h = 32 mm, Y_REAR = 110.5`, **`+1.25 mm` clear outside drive tires!**).
5. **Mast, Bridged `4.0 mm` Frameless PC Shield & Flush `4010` Fan:** Assemble tapered carbon mast + high corner gussets, bolt **`phone_cradle_rev6`** (`172 mm` clear jaw w/ rugged-case lips!) flush to flat-printed **`phone_shield_frame_rev6`** (`174 × 88 × 4.0 mm` clear PC, **4-edge clamped, no center rib!**), and mount open-face **`side_fan_duct_4010`** in `X-Z` plane at `Y = -92.5..-106.5 mm`.

Verify all 20 STLs & checks:
```bash
bash ballboy/cad/export_ballboy_stls.sh
python3 ballboy/cad/verify_ballboy_cad.py
```
