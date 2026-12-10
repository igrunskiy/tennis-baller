# TennisBot V8.7 MVP — Bambu Lab X1 Carbon 7-Plate Zero-Clash Print & Assembly Guide

**Zero-clash, buildable MVP verified by automated 3D CSG (`tools/check_cad_v87.py`):** Rigid closed-box ladder chassis (folding & dolly deferred post-MVP), **all 5 adversarial-review blockers (`B1–B5`) & printability defects fixed**, **19/19 all-pairs OpenSCAD exact 3D CSG checks = `0.00 mm³`**, **ALL `24/24` unique STLs (`41` pieces) CGAL-verified (`Simple: yes, Volumes: 2`, `minZ = 0.00 mm`, ZERO supports)**, and **verified strict `≥ 4.0 mm` bounding-box auto-packing onto `7` Bambu Lab X1 Carbon build plates (`246 × 246 mm` safe zone)**!

- **Honest Structural Rigidity (WITHOUT the Basket!):** Closed-box `rear_torque_bulkhead` + through-rod `front_torque_beam` (`2× M4×240 mm` threaded rods) + monolithic `135 mm`-chord `gantry_cheek` base → **`~176–198 N·m/rad`** real-world bolted torsion stiffness (**`~0.6°`** twist at `1 g`, `~10×` stiffer than open V8.6), plus a **`8.3×` stiffer dual-pin `72 mm` camera mast** (`phone_arch_u` raised to `72 mm`, `+10.1 mm` clear of `P2` flap tips; verified lens `(143.8, 52.0, 437.3) mm` aimed `+X` at `-15.0°` upright!).
- **V8.7-W Wide Lightweight Twin-Tip Sideways-Ski TPU Sweeper (`funnel_wing_left/right`):** Multi-height fast-print profile (`-29%` TPU, `-6.4 hrs`!): outer `55 mm` flat twin-tip skis stay **FULL `62 mm` tall (`Z = 4..66`, `2.4 mm` wall) at `Y = ±202 mm` (`404 mm` front width — `+6 mm/side` past `392 mm` drive tires for 1-pass parallel fence sweeping!)**; `38 mm`-tall tapered `7.2→6.0 mm` cantilever funnel leaf (`17.8°` inward roll, `~1.0–2.1 N @ 40 mm`, `~2.8–5.5 N @ 58°` corner tuck); `24 mm`-tall 3-pleat `1.6 mm` S-fold bellows (`~0.08 N`, aligned to `KW11-3Z` lever).
- **Round-5 Optional `2× VL53L1X` IR ToF Mounts Built In:** Recessed `5 mm` matte-black sun-shade bosses at `X = 240, Y = ±52, Z = 105 mm` (`±6°` outward, `0°` horizontal, strictly above `Ø67 mm` balls) + optional 3rd rear boss on `rear_torque_bulkhead` (`X = -270, Y = 0, Z = 105 mm`).
- **Optimized STL Mass & Fast-Print X1C Times (Single `1 kg` Dark Spool!):**
  - **All PETG + Black TPU:** **`1,277 g`** (`967 g` Dark PETG — fits on **1 single 1 kg spool!** + `119 g` White PETG + `191 g` TPU 95A).
  - **Dark ASA (recommended for hot courts `> 50 °C`) + White PETG + Black TPU:** **`1,125 g`** (**`814 g` Dark ASA** + `119 g` White PETG + `191 g` TPU 95A — **`-276 g / -18%` lighter!**).
  - **Realistic X1C Total Print Time:**
    - `0.4 mm` nozzle + standard TPU (`2.8 mm³/s`): **`~41.5 hrs`** (`-10.5 hrs` vs pre-optimization!)
    - `0.6 mm` nozzle + standard TPU (`3.4 mm³/s`): **`~31.0 hrs`**
    - **`0.6 mm` nozzle + Bambu TPU 95A HF (`6.5 mm³/s`):** **`~24.8 hrs`** *(prints the ENTIRE robot in ~1 day!)*
  - **Only 2 Filament Swaps:** `5×` Dark ASA/PETG → `1×` White PETG → `1×` Matte Black TPU 95A / 95A HF (Rear External Spool ONLY!).

> **CRITICAL Color & Fast-Print Slicing Tips:**
> - **Fastest Weekend Build (`~24.8 hrs` total):** Use a **`0.6 mm` hardened steel nozzle** (`0.28–0.30 mm` layer height, `2` walls on `2.0 mm` pod/beam shells = `1.2 mm` solid walls, `12%` gyroid infill, `0.20 mm` per-object on `pulley_50t_half` & `clamp_saddle_petg`) + **Bambu TPU 95A HF** on Plate 7 (`0.24 mm` layer height, `6.5–8 mm³/s` max volumetric speed).
> - **Outdoor Sun Warning:** On `> 50 °C` summer hard courts, print **Plates 1–5** in **Matte Black / Dark Charcoal ASA** (`45–55 °C` chamber, `100 °C` bed, `5 mm` brim on tall pods/bulkhead). PETG HF works for cool/indoor/evening courts.
> - **Vision Accuracy:** Keep **Plates 1–5** and **Plate 7 (TPU)** strictly **Matte Black or Dark Charcoal**; print **Plate 6** in **White PETG / ASA**.

---

## Verified 7-Plate X1C Build Schedule (`≥ 4 mm` Auto-Pack Clearance, ZERO Supports!)

| Plate | Material | Pcs | PETG | ASA\* | `0.4 mm` | `0.6 mm` | `0.6 + HF` | Exact STLs & Slicing Notes (`minZ = 0.00 mm`) |
| :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **Plate 1** | Dark ASA / PETG | `7` | `171 g` | `144 g` | `3.8 h` | `2.7 h` | `2.7 h` | `1× gantry_cheek_left` *(3 truss windows)* + `1× front_torque_beam` + `5× clamp_saddle_petg` *(per-object `0.16–0.20 mm`, `100%` infill on saddles)* |
| **Plate 2** | Dark ASA / PETG | `5` | `158 g` | `133 g` | `3.5 h` | `2.5 h` | `2.5 h` | `1× gantry_cheek_right` + `2× tension_block` *(vertical `608-2RS` bore)* + `2× caster_arch_mount` *(lightened `4.5 mm` open-top arches)* |
| **Plate 3** | Dark ASA / PETG | `5` | `375 g` | `316 g` | `8.1 h` | `5.5 h` | `5.5 h` | `1× left_pod_5000mah` + `1× right_pod_electronics` + `1× rear_torque_bulkhead` + `2× elec_tray_insert` *(`2.0 mm` skins + `45°` truss diamonds; `5 mm` brim for ASA)* |
| **Plate 4** | Dark ASA / PETG | `1` | `111 g` | `93 g` | `2.6 h` | `1.8 h` | `1.8 h` | `1× mvp_front_deck` *(`242 × 224 × 42 mm`, flat `Z = 14` floor, enlarged cutouts, `Ø46 mm` caster cutouts)* |
| **Plate 5** | Dark ASA / PETG | `8` | `152 g` | `128 g` | `4.7 h` | `3.3 h` | `3.3 h` | `1× slotted_ramp` *(flat on `42°` face!)* + `1× net_deflector_brow` + `1× phone_arch_u` + `4× pulley_50t_half` + `1× motor_bracket` *(per-object `0.16–0.20 mm` on pulleys)* |
| **Plate 6** | White PETG / ASA | `4` | `119 g` | `119 g` | `2.9 h` | `2.0 h` | `2.0 h` | `1× left_battery_latch_lid` + `1× right_elec_louver_lid` + `1× phone_fan_hood_4010` *(`2.0–2.2 mm` shade walls)* + `1× phone_mast_detent` |
| **Plate 7** | **Black TPU 95A / HF** | `11` | `191 g` | `191 g` | `15.9 h` | `13.2 h` | **`7.0 h`** | `1× funnel_wing_left` + `1× funnel_wing_right` *(multi-height `404 mm` wide skis!)* + `5× flap_tpu` + `4× arch_damper_tpu` *(**Rear External Spool ONLY, NOT AMS!**)* |
| **TOTAL** | **7 X1C Plates** | **`41`** | **`1,277 g`** | **`1,125 g`** | **`41.5 h`** | **`31.0 h`** | **`24.8 h`** | **`24/24` STLs CGAL-verified (`Simple: yes, Volumes: 2`), `19/19` CSG `0.00 mm³`, `0` supports!** |

*\*ASA column uses Dark ASA (`1.07 g/cm³`, total `814 g` — 1 single 1 kg spool!) for Plates 1–5 + White PETG (`1.27 g/cm³`) for Plate 6 + Black TPU 95A / 95A HF (`1.21 g/cm³`) for Plate 7.*

---

## Simple 2-Stage V8.7 MVP Build Order

### Stage 1 — Phase 1 Intake Bench Gate (`Plates 1, 2, 4, 5, 7`)
1. **Press brass inserts & assemble `50T` pulleys:** Heat-set `4× M3` brass inserts into the `Ø4.6 mm` set-screw bores of `pulley_50t_half`, join each pair with `2× M3×60` screws + nylocs, press `4× 608-2RS` sealed bearings (`2×` in rear cheek `P2`, `2×` in `tension_block`), and install `Ø8 × 120 mm` steel shafts (grind a tiny flat on each shaft for the M3 set screw!).
2. **Clamp belt flaps:** Mount `2× 500-2GT-10` belts (`C = 200 mm`), clamp `5× flap_tpu` every `50T` (`100 mm`) using `5× clamp_saddle_petg` + `3× M3×10` bolts outside both belts (zero holes punched in belts!).
3. **Bolt intake onto `mvp_front_deck`:**
   - Bolt `slotted_ramp` between `gantry_cheek_left/right` (`6× M3×10`).
   - Bolt both cheek base feet onto `mvp_front_deck` (`6× M4×14`, at `X = 86, 134, 182`, `Y = ±54`).
   - Slide `2× M4×240 mm` threaded rods through `front_torque_beam` and both deck side walls + nyloc nuts (compresses the closed-box front beam with zero blind fasteners!).
   - Bolt `net_deflector_brow` (`4× M3×10`), `motor_bracket` + `JGA25-370` + `4→8 mm` coupler (`4× M3×10`), and both V8.7 `62 mm` Twin-Tip Sideways-Ski TPU sweepers onto the **outer cheek faces** (`4× M3×10`, optional UHMW glide tape on outer ski faces).
4. **Bench Pass Gate:** Power `JGA25-370` at **`10.0 V`** and feed **50 tennis balls** (`≥ 95%` clean climb, zero belt stalls).

### Stage 2 — Full Zero-Clash Closed-Box Chassis (`Plates 3, 6`)
1. **Join pods & rear bulkhead:** Bolt `left_pod_5000mah` & `right_pod_electronics` to `rear_torque_bulkhead` (`8× M4×14`, `Z = 16..88 mm` — clears LiPo pack cleanly!) and straight onto `mvp_front_deck` (`8× M4×14`).
2. **Install front `1"` PU casters & `KW11-3Z` switches:**
   - Drop `2× 25 mm (1")` non-marking PU swivel casters through the `Ø46 mm` deck cutouts and bolt `2× caster_arch_mount` over them via the open-top foot ledges (`8× M4×12`, verify full `360°` swivel!).
   - Mount `2× KW11-3Z` long-lever switches into the outboard deck pockets (`4× M2.5×16` + nuts) and verify each TPU S-fold striker paddle clicks its lever cleanly with `~3–4 mm` rest clearance.
3. **Mount drive motors & wheels:** Slide `2× JGB37-520` (`12V 100–130 RPM`) through the V8.7 `Ø39 mm` inner pod ports (`12× M3×8`, `+5.6 mm` clear of basket!), attach `6 mm` hubs + `85–90 mm` non-marking wheels.
4. **Wire & drop in electronics:** Desk-wire `ESP32-WROOM-32 + Cytron MDD3A + bridged TB6612FNG + MP1584 (verify 5.00 V!) + 47k/10k/100nF VBAT divider + optional 5V/2A USB-C buck` onto `2× elec_tray_insert` sleds and drop into the Right Pod; drop `3S 3300–5000 mAh` XT60 + `15 A` inline fuse + top `20 A` rocker switch into the Left Pod.
5. **Camera stack & optional ToF:** Bolt `phone_arch_u` onto cheeks with `4× arch_damper_tpu` (`4× M3×16`), pin the `72 mm` `phone_mast_detent` with **dual M4 anti-rotation bolts**, bolt `phone_fan_hood_4010` integral yoke at the **`-15°` default detent** (`1× M4` pivot + `1× M3` detent), install `12 V 4010` fan + optional `2× GY-VL53L1X` in the cheek sun-shade bosses (`X = 240, Y = ±52, Z = 105 mm`, `GPIO 16/17/23/4`), and drop in your off-the-shelf ventilated basket (`≤ 208 × 308 × 116 mm`, no end handles)!

---

## Automated Verification
Run the full CAD regression gate anytime you modify `.scad` files:
```bash
bash cad/export_v8_stls.sh
bash cad/export_v8_phase2_stls.sh
python3 tools/check_cad_v87.py
```
