# TennisBot V8.6 MVP — Bambu Lab X1 Carbon 6-Plate Edge-Hardened Print & Assembly Guide

**Maximum simplicity for MVP:** Rigid ladder chassis (folding & dolly deferred to post-MVP), **100% of Rounds 1–3 software/physics feedback baked in**, **ALL `23/23` unique STLs (`38` pieces) CGAL-verified (`Simple: yes, Volumes: 2`)**, **ZERO supports**, and **verified zero-overlap into ONLY `6` Bambu Lab X1 Carbon build plates** (`246 × 246 mm` safe zone)!

- **Weight & Print Time:** **`1,385 g` (`1.38 kg`)** total plastic (`-593 g` lighter than V8.3!), **`~27.3 hrs`** on X1C @ `0.24 mm` Draft (`3` walls, `15%` gyroid — or **`~19 hrs`** with a `0.6 mm` nozzle!).
- **Only 6 Build Plates & 2 Filament Swaps:** `4×` Dark PETG/ASA + `1×` White PETG/ASA + `1×` Matte Black TPU 95A (Rear External Spool!).
- **All 5 Round 3 Edge-Hardening Fixes Verified in [`tools/sim_edge_physics.py`](../tools/sim_edge_physics.py):**
  1. **1-Piece Tapered `mvp_front_deck` (`240 × 224 mm`):** Deletes heavy front outriggers & front crossbar — tapered corners at `(132, ±112)` & tucked casters at `(114, ±82)` give **`+34.5 mm` positive `90°` corner flap hook** (`corner_45: YES`!).
  2. **Closed-Loop Matte-Black TPU Bow Bumpers + `±205 mm` Wall-Wiper Fins:** Zero open forward barbs (`X ≤ 276 mm` flush w/ cheeks → `net_wing_snag_risk: False`), `1.8 mm` backward-swept wiper fins reach `+9 mm` past outer tires (`-44.5 mm` wall overlap → `wall_parallel: YES`!), and integral rear striker paddles actuate **`KW11-3Z` (`kw11_triggers_on_wall: True`)** on every wall hit!
  3. **Upper Curved PETG `net_deflector_brow` (`Z = 70–140 mm`):** Shields upper `P1` flaps from winding slack tennis net mesh (`net_belt_swallow_risk: False`) while leaving `0–69 mm` wide open underneath for balls!
  4. **`14×14 mm` Chamfered Rear Pod Corners:** Drops rear corner swing radius to **`223.0 mm`** (`≤ 232 mm` escape turn target!).

> **CRITICAL Color Discipline (Vision Accuracy):**
> - Print **Plates 1–4** and **Plate 6 (TPU)** in **Matte Black or Dark Charcoal** — *NEVER yellow, neon green, or lime near the intake mouth!*
> - Print **Plate 5** in **White PETG / ASA** to reflect summer sun off the iPhone screen, `5000 mAh` LiPo, and ESP32.

---

## Verified 6-Plate X1C Build Schedule (Zero Supports!)

### Plates 1–4 — Matte Black / Charcoal PETG or ASA (`0.24 mm` Draft, 3 walls, 15% gyroid)
*(Run all 4 dark plates back-to-back with zero spool swaps!)*

| Plate | Verified Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 1** | `244 × 240 × 28 mm` | `1× gantry_cheek_left` + `4× pulley_50t_half` + `5× clamp_saddle_petg` + `2× tension_block` + `1× motor_bracket` *(13 parts)* | Plate default `0.20 mm`; set **per-object `0.16 mm`** on `pulley_50t_half` & `clamp_saddle_petg` (`100%` infill on saddles, teeth UP!). |
| **Plate 2** | `246 × 214 × 44 mm` | `1× gantry_cheek_right` + `1× elec_tray_insert` + `1× caster_arch_mount` *(3 parts)* | Side-printed caster arch & PCB sled tuck cleanly into the cheek's open corners. |
| **Plate 3** | `240 × 238 × 116 mm` | `1× left_pod_5000mah` + `1× right_pod_electronics` + `1× basket_cradle_crossbar` + `1× net_deflector_brow` + `1× caster_arch_mount` + `1× elec_tray_insert` *(6 parts)* | Both chamfered `238 mm` pods (`172 g` each), rear I-beam crossbar, and the `P1` net-deflector brow in 1 run! |
| **Plate 4** | `240 × 224 × 136 mm` | `1× mvp_front_deck` + **`1× slotted_ramp` (nested inside deck center cutout!)** *(2 parts)* | Place `slotted_ramp` (`154×86`) centered inside `mvp_front_deck`'s `172×96 mm` open window (`5.0 mm` Y / `8.8 mm` X clearance all around!). |

### Plate 5 — White PETG or ASA (`0.24 mm` Draft, 3 walls, 15% gyroid — 1 Single White Run!)
| Plate | Verified Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 5** | `244 × 244 × 38 mm` | `1× left_battery_latch_lid` + `1× right_elec_louver_lid` + `1× phone_fan_hood_4010` + `1× phone_arch_u` + `1× phone_mast_detent` *(5 parts)* | All sun-reflecting shields & lids in 1 run! Keyed `LandscapeRight` hood w/ `4 mm` dust baffle & `+5°/0°/-15°/-21°` mast. |

### Plate 6 — Matte Black TPU 95A (`0.20 mm`, 2–3 walls, 15% infill — **Rear External Spool ONLY, NOT AMS!**)
| Plate | Verified Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 6** | `246 × 180 × 40 mm` | `1× funnel_wing_left` + `1× funnel_wing_right` + `5× flap_tpu` + `4× arch_damper_tpu` *(11 parts)* | Cap volumetric speed at `3.5 mm³/s`. Closed-loop `±205 mm` bow wings + `KW11-3Z` strikers + flaps + arch dampers in 1 TPU run (`~8.3 hrs`). |

---

## Simple 2-Stage MVP Build Order
1. **Stage 1 (Phase 1 Intake Bench Gate — Plates 1, 2, 4, 6):** Assemble twin `500-2GT-10` belts (`50T` pulleys, `C = 200 mm`, 5 matte-black TPU flaps every `50T`), bolt cheeks & `slotted_ramp` onto `mvp_front_deck` (`4× M4×14`), bolt on `net_deflector_brow` (`4× M3×10`) and both closed-loop TPU bow wings (`4× M3×10`), power `JGA25-370` at **`10.0 V`**, and feed **50 tennis balls**. **Pass gate:** `≥ 95%` clean climb with zero stalls.
2. **Stage 2 (Simple Rigid Ladder Chassis — Plates 3, 5):**
   - Bolt `left_pod_5000mah` & `right_pod_electronics` to `1× basket_cradle_crossbar` at rear (`4× M4×14`) and straight onto `mvp_front_deck` at front (`8× M4×14` — **zero outriggers, zero hinges!**).
   - Bolt `2× caster_arch_mount` (`8× M4×12`) + `2× 32 mm` PU front casters + `2× KW11-3Z` switches (verify each TPU bow striker clicks its `KW11-3Z` lever cleanly!).
   - Mount `2× JGB37-520` drive motors (`12× M3×8`) + `86 mm` non-marking wheels (`6 mm` hubs).
   - Desk-wire `ESP32 + MDD3A + TB6612 + MP1584 (dial to 5.00 V first!) + 5V/2A USB-C buck` onto `2× elec_tray_insert` sleds and drop into the Right Pod; drop `3S 5000 mAh` XT60 + `15 A` fuse into the Left Pod; clamp `phone_arch_u` + `142 mm` mast (`-15°` default) + `4010` fan hood on top; drop in your Amazon ventilated basket!
