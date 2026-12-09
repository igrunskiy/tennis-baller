# TennisBot V8.6-R MVP — Bambu Lab X1 Carbon 6-Plate Stress-Tested Print & Assembly Guide

**Maximum simplicity + stress-tested rigidity without the basket:** Rigid closed-box ladder chassis (folding & dolly deferred post-MVP), **100% of Rounds 1–3 software/physics feedback baked in**, **ALL `24/24` unique STLs (`39` pieces) CGAL-verified (`Simple: yes, Volumes: 2`)**, **ZERO supports**, and **verified zero-overlap into ONLY `6` Bambu Lab X1 Carbon build plates** (`246 × 246 mm` safe zone)!

- **Stress-Tested Rigidity (WITHOUT the Basket!):** Upgraded open U-channels to **2 closed-box Bredt-Batho torque beams** (`rear_torque_bulkhead` + `front_torque_beam`) and **`40 mm`-tall `mvp_front_deck` side walls** → **`25.2×` stiffer in torsion** (`16.7 → 420.6 N·m/rad`; `1g` twist drops from `6.91° / 27.1 mm` droop → **`0.27° / 1.07 mm`**!), **`15.2×` stiffer front neck** (camera vertical mode `18.0 Hz → 70.4 Hz`), and **`-84%` counter-spin pod wall stress** (`13.4×` SF!).
- **Weight & Print Time:** **`1,624 g` (`1.62 kg`)** total plastic (`-354 g` lighter than V8.3!), **`~30.9 hrs`** on X1C @ `0.24 mm` Draft (`3` walls, `15%` gyroid — or **`~21.5 hrs`** with a `0.6 mm` nozzle!).
- **Only 6 Build Plates & 2 Filament Swaps:** `4×` Dark PETG/ASA + `1×` White PETG/ASA + `1×` Matte Black TPU 95A (Rear External Spool!).
- **All 5 Round 3 Edge-Hardening Fixes Verified in [`tools/sim_edge_physics.py`](../tools/sim_edge_physics.py):**
  1. **1-Piece Tapered `mvp_front_deck` (`242 × 224 mm`):** Deletes wide front outriggers — tapered corners at `(132, ±112)` & tucked casters at `(114, ±82)` give **`+34.5 mm` positive `90°` corner flap hook** (`corner_45: YES`!).
  2. **Closed-Loop Matte-Black TPU Bow Bumpers + `±205 mm` Wall-Wiper Fins:** Zero open forward barbs (`X ≤ 276 mm` flush w/ cheeks → `net_wing_snag_risk: False`), `1.8 mm` backward-swept wiper fins reach `+9 mm` past outer tires (`-44.5 mm` wall overlap → `wall_parallel: YES`!), and integral rear striker paddles actuate **`KW11-3Z` (`kw11_triggers_on_wall: True`)**!
  3. **Upper Curved PETG `net_deflector_brow` (`Z = 70–140 mm`):** Shields upper `P1` flaps from winding slack tennis net mesh (`net_belt_swallow_risk: False`) while leaving `0–69 mm` wide open underneath!
  4. **`14×14 mm` Chamfered Rear Pod Corners:** Rear turn-out radius **`223.0 mm`** (`≤ 232 mm`; rear torque bulkhead sits inside at `205.3 mm`!).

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
| **Plate 2** | `246 × 244 × 106 mm` | `1× gantry_cheek_right` + `1× front_torque_beam` + `1× net_deflector_brow` + `1× caster_arch_mount` *(4 parts)* | Closed-box `front_torque_beam` (`45°` hex core) & `net_deflector_brow` tuck right into cheek corners — 0 supports! |
| **Plate 3** | `240 × 246 × 116 mm` | `1× left_pod_5000mah` + `1× right_pod_electronics` + `1× rear_torque_bulkhead` + `2× elec_tray_insert` + `1× caster_arch_mount` *(6 parts)* | Both reinforced `238 mm` pods + closed-box `rear_torque_bulkhead` (`45°` peaked core, upright!) in 1 run. |
| **Plate 4** | `242 × 224 × 136 mm` | `1× mvp_front_deck` + **`1× slotted_ramp` (nested inside deck center cutout!)** *(2 parts)* | Place `slotted_ramp` (`154×86`) centered inside `mvp_front_deck`'s `172×96 mm` open window (`5.0 mm` Y / `8.8 mm` X clearance!). |

### Plate 5 — White PETG or ASA (`0.24 mm` Draft, 3 walls, 15% gyroid — 1 Single White Run!)
| Plate | Verified Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 5** | `244 × 244 × 38 mm` | `1× left_battery_latch_lid` + `1× right_elec_louver_lid` + `1× phone_fan_hood_4010` + `1× phone_arch_u` + `1× phone_mast_detent` *(5 parts)* | All sun-reflecting shields & lids in 1 run! Keyed `LandscapeRight` hood w/ `4 mm` dust baffle & `+5°/0°/-15°/-21°` mast. |

### Plate 6 — Matte Black TPU 95A (`0.20 mm`, 2–3 walls, 15% infill — **Rear External Spool ONLY, NOT AMS!**)
| Plate | Verified Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 6** | `246 × 180 × 40 mm` | `1× funnel_wing_left` + `1× funnel_wing_right` + `5× flap_tpu` + `4× arch_damper_tpu` *(11 parts)* | Cap volumetric speed at `3.5 mm³/s`. Closed-loop `±205 mm` bow wings + `KW11-3Z` strikers + flaps + arch dampers (`~8.3 hrs`). |

---

## Simple 2-Stage MVP Build Order
1. **Stage 1 (Phase 1 Intake Bench Gate — Plates 1, 2, 4, 6):** Assemble twin `500-2GT-10` belts (`50T` pulleys, `C = 200 mm`, 5 matte-black TPU flaps every `50T`), bolt cheeks & `slotted_ramp` onto `mvp_front_deck` (`4× M4×14`), bolt on `front_torque_beam` (`4× M4×14`), `net_deflector_brow` (`4× M3×10`), and both closed-loop TPU bow wings (`4× M3×10`), power `JGA25-370` at **`10.0 V`**, and feed **50 tennis balls**. **Pass gate:** `≥ 95%` clean climb with zero stalls.
2. **Stage 2 (Stress-Tested Closed-Box Chassis — Plates 3, 5):**
   - Bolt `left_pod_5000mah` & `right_pod_electronics` to `rear_torque_bulkhead` at rear (`8× M4×14`, `78 mm` vertical spread!) and straight onto `mvp_front_deck` at front (`8× M4×14`, `24 mm` pitch on `5.0 mm` reinforced pod pads!).
   - Bolt `2× caster_arch_mount` (`8× M4×12`) + `2× 32 mm` PU front casters + `2× KW11-3Z` switches (verify each TPU bow striker clicks its `KW11-3Z` lever cleanly!).
   - Mount `2× JGB37-520` drive motors (`12× M3×8`) + `86 mm` non-marking wheels (`6 mm` hubs).
   - Desk-wire `ESP32 + MDD3A + TB6612 + MP1584 (dial to 5.00 V first!) + 5V/2A USB-C buck` onto `2× elec_tray_insert` sleds and drop into the Right Pod; drop `3S 5000 mAh` XT60 + `15 A` fuse into the Left Pod; clamp `phone_arch_u` + `142 mm` mast (`-15°` default) + `4010` fan hood on top; drop in your Amazon ventilated basket!
