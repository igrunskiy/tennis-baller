# TennisBot V8.5 — Bambu Lab X1 Carbon Fold-Into-Basket 7-Plate Print & Assembly Guide

Every single part of **TennisBot V8.5 Fold-Into-Basket** ([`v8_belt_assembly.scad`](./v8_belt_assembly.scad) + [`v8_chassis_full.scad`](./v8_chassis_full.scad)) is **CGAL-verified (`Simple: yes, Volumes: 2`)**, pre-oriented flat (`minZ = 0.0` on all Phase 2 STLs), requires **ZERO supports**, and has been **scanline-verified zero-overlap** inside the **Bambu Lab X1 Carbon (`246 × 246 mm` safe area)**.

- **180° Fold-Into-Basket Feeder (`324 × 396 × 268 mm` Carry-On Cube!):** The entire front V8.2 overhead belt gantry + `42°` slotted ramp + front swivel casters + `KW11-3Z` switches + TPU wings + `90°`-folded phone arch hinges **`180°` backward around `H = (62, 134)` straight into the empty basket bay** (`-42%` shorter from `556 mm → 324 mm`, `-41%` lower from `455 mm → 268 mm`!). Open-frame `front_hinge_tower` + compact `206 mm` pods give **`+3.9 mm` verified 1-degree sweep clearance** for the real `52 mm` `JGA25-370` belt motor + `26 mm` coupler standoff!
- **Lightweight + Zero Extra Plates:** Core printed weight is **`1,588 g`** (`~28.6 hrs` on X1C @ `0.24 mm` Draft 3-wall 15% gyroid; `~20 hrs` w/ `0.6 mm` nozzle), plus **`93 g` / `1.4 hrs`** for the **Optional Free-Wheeling `608ZZ` Rear Dolly Kit**.
- **47 total printed pieces** (`28` unique STLs) pack cleanly into the **exact same 7 build plates** (`5×` Dark PETG/ASA + `1×` White PETG/ASA + `1×` Matte Black TPU 95A — **only 2 filament swaps!**).

> **CRITICAL Color Discipline (Vision Accuracy):**
> - Print Plates **1–5** and **Plate 7 (TPU)** in **Matte Black or Dark Charcoal** — *NEVER yellow, neon green, or lime near the intake mouth*, which causes false ball detections in Day-1 YCbCr & early CNN vision!
> - Print **Plate 6** in **White PETG / ASA** to reflect summer sun off the iPhone screen, `5000 mAh` LiPo, and ESP32.
> - **Summer car trunk tip:** Use **ASA** or **PETG-CF** inside the enclosed X1C if storing in hot summer trunks (`> 55°C`).

---

## Verified 7-Plate X1C Build Schedule (Zero Supports!)

### Plates 1–5 — Matte Black / Charcoal PETG or ASA (`0.24 mm` Draft, 3 walls, 15% gyroid — or `0.6 mm` nozzle @ `0.28 mm` for ~20 hrs total!)
*(Run all 5 plates back-to-back with zero spool swaps!)*

| Plate | Verified Pack Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 1** | `246 × 238 × 28 mm` | `1× gantry_cheek_left` + `4× pulley_50t_half` + `5× clamp_saddle_petg` + `2× tension_block` + `1× motor_bracket` *(13 parts)* | Plate default `0.20 mm`; set **per-object layer height `0.16 mm`** on `pulley_50t_half` & `clamp_saddle_petg` (`100%` infill on saddles, teeth UP!). |
| **Plate 2** | `246 × 232 × 16 mm` | `1× gantry_cheek_right` + `1× elec_tray_insert` + *(`2× dolly_wheel_hub` optional)* *(4 parts)* | `86×48` PCB sled & optional `Ø50 mm` `608ZZ` dolly wheels nest into the cheek's open diagonal corners! |
| **Plate 3** | `226 × 240 × 116 mm` | `1× left_pod_5000mah` + `1× right_pod_electronics` + `2× basket_cradle_crossbar` + `2× caster_arch_mount` *(6 parts)* | Compact `206 mm` pods (`165 g` each, `2.6 mm` walls) + I-beam crossbars + side-printed caster arches (zero bridging!). |
| **Plate 4** | `236 × 238 × 136 mm` | `1× folding_feeder_tray` + `1× slotted_ramp` + `1× elec_tray_insert` + *(`2× dolly_handle_mount` optional)* *(5 parts)* | Sled #2 nests right inside `folding_feeder_tray`'s open central truss cutout; dolly handle clamps tuck next to the ramp! |
| **Plate 5** | `242 × 244 × 60 mm` | `1× front_hinge_tower_left` + `1× front_hinge_tower_right` + `2× feeder_hinge_arm` + *(`2× dolly_wheel_bracket` optional)* *(6 parts)* | Both open-frame hinge towers print dead-flat on their outer truss faces (`0` overhangs!); both hinge arms nest head-to-toe beside them. |

### Plate 6 — White PETG or ASA (`0.24 mm` Draft, 3 walls, 15% gyroid — 1 Single White Run!)
| Plate | Verified Pack Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 6** | `242 × 241 × 38 mm` | `1× left_battery_latch_lid` + `1× right_elec_louver_lid` + `1× phone_fan_hood_4010` + `1× phone_arch_u` + `1× phone_mast_detent` *(5 parts)* | All sun-reflecting shields & lids in 1 run! Open-front `90°`-folding `phone_arch_u` + keyed `LandscapeRight` hood w/ `4 mm` dust baffle & `+5°/0°/-15°/-21°` mast. |

### Plate 7 — Matte Black TPU 95A (`0.20 mm`, 2–3 walls, 15% infill — **Rear External Spool ONLY, NOT AMS!**)
| Plate | Verified Pack Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 7** | `246 × 148 × 42 mm` | `5× flap_tpu` + `1× funnel_wing_left` + `1× funnel_wing_right` + `4× arch_damper_tpu` *(11 parts)* | Cap volumetric speed to `3.5 mm³/s`. Slim `3.6 mm` `±150 mm` wings print in `~6.0 hrs`! |

---

## Smart 2-Stage Build Order (Bench-Test First!)
1. **Stage 1 (Phase 1 Intake Gate — Plates 1, 2, 4, 7):** Assemble the twin `500-2GT-10` belts (`50T` pulleys, `C = 200 mm`, 5 TPU flaps spaced every `50T = 100 mm`), bolt cheeks onto `folding_feeder_tray` (`4× M4×14`), power `JGA25-370` at **`10.0 V`**, and feed **50 tennis balls** (dry, worn, damp, and side-by-side pairs). **Pass gate:** `≥ 95%` climb cleanly over `X = 57 mm, Z = 136 mm` with zero stalls or belt skips.
2. **Stage 2 (V8.5 Folding Chassis + Optional Dolly — Plates 3, 5, 6):**
   - Bolt `left_pod_5000mah` & `right_pod_electronics` to `2× basket_cradle_crossbar` (`8× M4×14`), then bolt `front_hinge_tower_left/right` onto the front of both pods (`16× M4×14`).
   - Bolt `2× caster_arch_mount` (`8× M4×12`) + `2× 32 mm` PU front swivel casters + `2× KW11-3Z` switches + `2× feeder_hinge_arm` (`6× M4×14`) onto `folding_feeder_tray`.
   - Hang the complete feeder unit onto `front_hinge_tower_left/right` using **`2× M5×35 mm` stainless hinge bolts** + nylon washers + nyloc nuts at **`H = (62, 134)`**! Route the front wire loom (belt motor, crest IR, `KW11-3Z`, `4010` fan, `90°` USB-C) straight through the `Ø9 mm` hinge-axis loom slot so folding `180°` creates **zero wire stretch**.
   - Lock the feeder upright (`0°`) for court sweeping using **`2× M4×30 mm` knurled thumbscrews** at the bottom lock bores `(62, 26)`.
   - Mount `2× JGB37-520` drive motors (`12× M3×8`) + `86 mm` non-marking wheels (`6 mm` hubs), desk-wire `ESP32 + MDD3A + TB6612 + MP1584 (tuned 5.00 V!) + 5V/2A USB-C buck` onto `2× elec_tray_insert` sleds and drop into the Right Pod, drop `3S 5000 mAh` XT60 + `15 A` fuse into the Left Pod, clamp `phone_arch_u` onto cheek tops (`2× M3` wingnuts + `4× arch_damper_tpu`), and drop in your Amazon ventilated basket!

### 10-Second Fold-Into-Basket Transport Sequence
1. Lift the unlatched Amazon basket straight up (`1 sec`) to empty balls into your cart.
2. Loosen `2× M3` wingnuts on `phone_arch_u` (`1 turn`) and tilt the arch + folded mast `90°` flat forward onto the gantry cheeks (`2 sec`).
3. Unscrew `2× M4` knurled thumbscrews at the bottom of `front_hinge_tower` (`3 sec`).
4. Flip the **entire feeder + front casters** **`180°` backward into the empty basket bay** (`2 sec` — `JGA25-370` motor sweeps cleanly through the open tower bay with `+3.9 mm` pod clearance!).
5. Nest the Amazon basket upside-down on top (or carry separately), extend the optional telescoping handle, tilt `40°`, and **roll the `324 × 396 × 268 mm` carry-on cube off the court** on the free-wheeling `608ZZ` dolly wheels!
