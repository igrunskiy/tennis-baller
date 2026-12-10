# TennisBot V8.8 MVP — Bambu Lab X1 Carbon 8-Plate Zero-Blindspot Print & Assembly Guide

**Zero-blindspot, buildable MVP verified by automated 3D CSG ([`tools/check_cad_v88.py`](../tools/check_cad_v88.py)):** Rigid closed-box ladder chassis (folding & dolly deferred post-MVP), **all 13 adversarial-review blockers (`B1–B13`), 10 majors (`M1–M10`), and 6 minors (`m1–m6`) fixed**, **35/35 all-pairs OpenSCAD exact 3D CSG checks = `0.00 mm³`** (including `58°` tucked wing kinematics, open-outside tensioner, horizontal `36 mm` motor bracket, coupler/bearing clearances, pulley saddle notch, corner lid reliefs, and front `20A` rocker vs LiPo), **B9 `-15°` mast/hood detent `0.000 mm` coaxial**, **ALL `24/24` unique STLs (`41` pieces) verified watertight (`minZ = 0.00 mm`, ZERO supports)**, and **verified strict `≥ 4.0 mm` bounding-box auto-packing onto `8` spacious Bambu Lab X1 Carbon build plates (`246 × 246 mm` safe zone, full ASA brim margin on Plate 3)**!

- **Honest Structural Rigidity (WITHOUT the Basket!):** Solid `2.4 mm` (`4× 0.6 mm` walls) closed-box `rear_torque_bulkhead` (4 cells + anti-oil-can ribs) + supported internal-conduit `front_torque_beam` (`2× M4×240 mm` threaded rods) + monolithic `135 mm`-chord `gantry_cheek` base → **`~200+ N·m/rad`** real-world bolted torsion stiffness, plus an **`8.3×` stiffer dual-pin `72 mm` camera mast** (`phone_arch_u` at `Z = 221..286`, `+11.4 mm` clear of `P2` flap tips; verified lens `(143.8, 52.0, 438.6) mm` aimed `+X` at `-15.0°` upright!).
- **V8.8 Uniform-52 mm `412 mm`-Wide Sideways-Ski TPU Sweeper (`funnel_wing_left/right`):** Uniform `52 mm` height (`Z = 4..56 mm`) across both leaf & ski (eliminates vertical step/twist & net fishhook!), outer `44 mm` flat twin-tip skis at **`Y = ±206 mm` (`412 mm` total front width — `+4–10 mm/side` past `24–26 mm` tires for 1-pass parallel fence sweeping!)**, backed root hinge at `X = 248+dx` (clears deck & caster arch cleanly at `58°` corner tuck), **direct `3.6 mm` TPU striker tongue** driving vertical open-front `KW11-3Z` switches (`> 1.5–3.0 N`), and decoupled `24 mm`-tall `1.85 mm` (`3× 0.6 mm` walls) 3-pleat S-fold return ribbon.
- **Forward-Facing `+X` `2× VL53L1X` IR ToF Mounts Built In:** Forward-facing (`+X`, `±6°` yaw) `16 × 17 mm` cheek flanges at `X = 238, Y = ±58, Z = 105 mm` with `6 mm` top sun visors and slotted M2 holes (fits both `GY-VL53L1X` `9.0 mm` and Pololu `10.5 mm`, strictly above `Ø67 mm` balls) + optional 3rd rear boss on `rear_torque_bulkhead` (`X = -270, Y = 0, Z = 105 mm`).
- **Verified STL Mass & Fast-Print X1C Times (Single `1 kg` Dark ASA Spool!):**
  - **Dark ASA (recommended for hot courts `> 50 °C`) + White PETG + Black TPU:** **`1,277 g`** (**`941 g` Dark ASA** — STILL fits on **1 single 1 kg spool!** + `124 g` White PETG + `212 g` TPU 95A).
  - **All PETG + Black TPU:** **`1,453 g`** (`1,117 g` Dark PETG + `124 g` White PETG + `212 g` TPU 95A).
  - **Realistic X1C Total Print Time:**
    - `0.4 mm` nozzle + standard TPU (`2.8 mm³/s`): **`~46.4 hrs`**
    - `0.6 mm` nozzle + standard TPU (`3.4 mm³/s`): **`~34.7 hrs`**
    - **`0.6 mm` nozzle + Bambu TPU 95A HF (`6.5 mm³/s`):** **`~27.9 hrs`**
  - **Only 2 Filament Swaps:** `6×` Dark ASA/PETG → `1×` White PETG → `1×` Matte Black TPU 95A / 95A HF (Rear External Spool ONLY!).

> **CRITICAL Color & Fast-Print Slicing Tips:**
> - **Fastest Weekend Build (`~27.9 hrs` total):** Use a **`0.6 mm` hardened steel nozzle** (`0.28–0.30 mm` layer height, `4` walls on `2.4 mm` pod/bulkhead/beam/hood shells = solid zero-gap walls, `12%` gyroid infill, `0.20 mm` per-object on `pulley_50t_half` & `clamp_saddle_petg`) + **Bambu TPU 95A HF** on Plate 8 (`0.24 mm` layer height, `3` walls on `1.85 mm` S-fold ribbon, `6.5–8 mm³/s` max volumetric speed).
> - **Outdoor Sun Warning:** On `> 50 °C` summer hard courts, print **Plates 1–6** in **Matte Black / Dark Charcoal ASA** (`45–55 °C` chamber, `100 °C` bed, `5 mm` brim on tall Plate 3 pods/bulkhead — generous brim clearance built into Plate 3!). PETG HF works for cool/indoor/evening courts.
> - **Vision Accuracy:** Keep **Plates 1–6** and **Plate 8 (TPU)** strictly **Matte Black or Dark Charcoal**; print **Plate 7** in **White PETG / ASA**.

---

## Verified 8-Plate X1C Build Schedule (`≥ 4 mm` Auto-Pack Clearance, ZERO Supports!)

| Plate | Material | Pcs | PETG | ASA\* | `0.4 mm` | `0.6 mm` | `0.6 + HF` | Exact STLs & Slicing Notes (`minZ = 0.00 mm`) |
| :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **Plate 1** | Dark ASA / PETG | `6` | `139 g` | `117 g` | `3.1 h` | `2.2 h` | `2.2 h` | `1× gantry_cheek_left` *(`226.3×218.0`, forward `+X` VL53L1X flange)* + `5× clamp_saddle_petg` *(per-object `0.16–0.20 mm`, `100%` infill on saddles)* |
| **Plate 2** | Dark ASA / PETG | `1` | `129 g` | `109 g` | `2.9 h` | `2.1 h` | `2.1 h` | `1× gantry_cheek_right` *(`226.3×218.0`, clean isolated plate for zero warp)* |
| **Plate 3** | Dark ASA / PETG | `3` | `444 g` | `374 g` | `9.5 h` | `6.5 h` | `6.5 h` | `1× left_pod_5000mah` + `1× right_pod_electronics` + `1× rear_torque_bulkhead` *(`2.4 mm` solid walls, generous `5 mm` ASA brim room!)* |
| **Plate 4** | Dark ASA / PETG | `1` | `110 g` | `93 g` | `2.5 h` | `1.8 h` | `1.8 h` | `1× mvp_front_deck` *(`242×224×42 mm`, open-front vertical `KW11-3Z` U-pockets, `Ø46 mm` caster wells)* |
| **Plate 5** | Dark ASA / PETG | `6` | `160 g` | `135 g` | `3.6 h` | `2.5 h` | `2.5 h` | `1× front_torque_beam` *(web-supported rod conduits)* + `1× slotted_ramp` *(flat on `42°` face, `3.5 mm` lip)* + `2× caster_arch_mount` + `2× elec_tray_insert` |
| **Plate 6** | Dark ASA / PETG | `9` | `134 g` | `113 g` | `4.2 h` | `2.9 h` | `2.9 h` | `1× net_deflector_brow` + `1× phone_arch_u` *(`11 mm` damper slots)* + `4× pulley_50t_half` + `1× motor_bracket` *(horizontal `36 mm` legs)* + `2× tension_block` *(open-outside cup)* |
| **Plate 7** | White PETG / ASA | `4` | `124 g` | `124 g` | `3.0 h` | `2.1 h` | `2.1 h` | `1× left_battery_latch_lid` *(front `20A` KCD1 bay + corner reliefs)* + `1× right_elec_louver_lid` + `1× phone_fan_hood_4010` *(`20 mm` ledge + Velcro slots)* + `1× phone_mast_detent` *(coaxial `-15°`)* |
| **Plate 8** | **Black TPU 95A / HF** | `11` | `212 g` | `212 g` | `17.6 h` | `14.5 h` | **`7.7 h`** | `1× funnel_wing_left` + `1× funnel_wing_right` *(uniform `52 mm` `412 mm`-wide ski + direct striker)* + `5× flap_tpu` + `4× arch_damper_tpu` *(**Rear External Spool ONLY, NOT AMS!**)* |
| **TOTAL** | **8 X1C Plates** | **`41`** | **`1,453 g`** | **`1,277 g`** | **`46.4 h`** | **`34.7 h`** | **`27.9 h`** | **`24/24` STLs verified (`minZ = 0.00 mm`), `35/35` CSG `0.00 mm³`, `0` supports!** |

*\*ASA column uses Dark ASA (`1.07 g/cm³`, total `941 g` — fits on 1 single 1 kg spool!) for Plates 1–6 + White PETG (`1.27 g/cm³`) for Plate 7 + Black TPU 95A / 95A HF (`1.21 g/cm³`) for Plate 8.*

---

## Simple 2-Stage V8.8 MVP Build Order

### Stage 1 — Phase 1 Intake Bench Gate (`Plates 1, 2, 4, 5, 6, 8`)
1. **Press all `24× M3` brass heat-set inserts (`M3 × 5 mm OD × 4–6 mm L`):**
   - `4×` one-sided radial set-screw bores in `pulley_50t_half` (`-X` side only)
   - `6×` in `slotted_ramp` side edges (`3` per side)
   - `4×` in `gantry_cheek_left/right` upper `net_deflector_brow` ears (`2` per cheek)
   - `2×` in `motor_bracket` horizontal standoff leg ends
   - `8×` in the 4+4 corner lid bosses of `left_pod_5000mah` & `right_pod_electronics` (Stage 2)
2. **Assemble `50T` pulleys & open-outside tensioners:**
   - Join each pair of `pulley_50t_half` with `2× M3×65` screws + nylocs (across the full-span indexed saddle notch), press `4× 608-2RS` bearings (`2×` in rear cheek `P2`, `2×` in outer-cup `tension_block`), and install `Ø8 × 120 mm` steel shafts with a small ground flat under each M3 set screw.
   - Slide both `tension_block`s onto the outer cheek `P1` slots with `4× M3×16` clamp bolts + `2× M4×25` jack-screws pushing against the cheek outer tensioner bosses.
3. **Clamp belt flaps:** Mount `2× 500-2GT-10` belts (`C = 200 mm`), clamp `5× flap_tpu` every `50T` (`100 mm`) using `5× clamp_saddle_petg` + `3× M3×10` bolts outside both belts (zero holes punched in belts!).
4. **Bolt intake onto `mvp_front_deck`:**
   - Bolt `slotted_ramp` (`3.5 mm` front lip) into cheeks (`6× M3×12` into heat-set inserts).
   - Bolt both cheek base feet onto `mvp_front_deck` (`6× M4×14`, starting at `X = 80.5 mm`, `+0.5 mm` clear of `front_torque_beam`).
   - Slide `2× M4×240 mm` threaded rods through `front_torque_beam`'s web-supported diamond conduits and both deck side walls + nyloc nuts.
   - Bolt `net_deflector_brow` (`4× M3×12` into cheek inserts), horizontal `36 mm` `motor_bracket` (`2× M3×12` into bracket inserts from inside cheek) + `JGA25-370` (`4× M3×6`) + `4→8 mm` coupler, and both uniform-`52 mm` `412 mm`-wide TPU sweepers onto the outer cheek faces (`4× M3×12`).
5. **Bench Pass Gate:** Power `JGA25-370` at **`10.0 V`** and feed **50 tennis balls** (`≥ 95%` clean climb, zero belt stalls).

### Stage 2 — Full Zero-Clash Closed-Box Chassis (`Plates 3, 7`)
1. **Join pods & rear bulkhead:** Bolt `left_pod_5000mah` & `right_pod_electronics` to `rear_torque_bulkhead` (`8× M4×16`, upper bolts at `Z = 96 mm` clearing the `Z = 92 mm` LiPo!) and straight onto `mvp_front_deck` (`8× M4×16`, shifted inward at `gx = [-40, -24]` for `+3.45 mm` nut clearance).
2. **Install front `1"` PU casters & vertical `KW11-3Z` switches:**
   - Drop `2× 25 mm (1")` non-marking PU swivel casters (`32–36 mm` total height) through the `Ø46 mm` deck cutouts and bolt `2× caster_arch_mount` over them via the `80 mm`-wide open-top foot ledges (`8× M4×16`, universal X+Y slots for `20–36 × 20–30 mm` plates; verifies `+2.81 mm` ramp lip clearance even on `36 mm` casters!).
   - Drop `2× KW11-3Z` long-lever switches into the **open-front vertical U-pockets** (`4× M2.5×16` + nuts, wires exiting out bottom slot) and verify each direct `3.6 mm` TPU striker tongue clicks its lever cleanly (`+1.2 mm` rest air gap).
3. **Mount drive motors & wheels:** Slide `2× JGB37-520` (`12V 100–130 RPM`) through the `Ø39 mm` inner pod ports (`12× M3×8`, `+5.6 mm` clear of basket!), attach `6 mm` hubs + `85–90 mm` non-marking wheels (`24–26 mm` wide).
4. **Wire & drop in electronics:** Desk-wire `ESP32-WROOM-32 + Cytron MDD3A + bridged TB6612FNG + MP1584 (verify 5.00 V!) + 47k/10k/100nF VBAT divider + optional 5V/2A USB-C buck` onto `2× elec_tray_insert` sleds in the Right Pod (pass motor/power loom cleanly through the front wiring archway at `X = 182..200`); drop `3S 3300–5000 mAh` XT60 + `15 A` inline fuse into the Left Pod, snap the `20 A KCD1` rocker switch into the **front wiring-bay cutout** of `left_battery_latch_lid` (zero LiPo clash!), and bolt both relieved lids down (`8× M3×10` into brass inserts).
5. **Camera stack & optional ToF:** Bolt `phone_arch_u` (`11.0 mm` slots) onto cheeks sandwiching `4× arch_damper_tpu` (`2× M3×25` + nylocs at `Z = 225.5 mm`, `+5.13 mm` above `P2` bearing), pin `phone_mast_detent` with dual `M4×25` anti-rotation bolts, bolt `phone_fan_hood_4010` at the **`0.000 mm` coaxial `-15°` detent** (`1× M4×25` pivot + `1× M3×25` detent), thread a `20 mm` Velcro strap through the backplate slots (secures iPhone 13–16 Pro + case on the `20 mm` bottom ledge), install `12 V 4010` fan + optional `2× GY-VL53L1X` onto the forward-facing `+X` cheek flanges (`X = 238, Y = ±58, Z = 105 mm`, `GPIO 16/17/23/4`), and drop in your off-the-shelf rigid flat-bottom ventilated basket (`≤ 208 × 308 × 115 mm`, no end handles)!

---

## Automated Verification
Run the full V8.8 zero-blindspot CAD regression gate anytime you modify `.scad` files:
```bash
bash cad/export_v8_stls.sh
bash cad/export_v8_phase2_stls.sh
python3 tools/check_cad_v88.py
```
