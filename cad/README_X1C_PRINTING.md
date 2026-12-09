# TennisBot V8.4 — Bambu Lab X1 Carbon Lightweight 7-Plate Print & Assembly Guide

Every single part of **TennisBot V8.4 Lightweight** ([`v8_belt_assembly.scad`](./v8_belt_assembly.scad) + [`v8_chassis_full.scad`](./v8_chassis_full.scad)) is **CGAL-verified (`Simple: yes, Volumes: 2`)**, pre-oriented flat (`minZ = 0.0`), requires **ZERO supports**, and has been **scanline-verified zero-overlap** inside the **Bambu Lab X1 Carbon (`246 × 246 mm` safe area)**.

- **V8.4 Weight & Time Savings:** Core printed weight cut from `1,978 g → 1,442 g` (**`-536 g` / `-27%` plastic saved**) and X1C print time cut from `~51.6 hrs → ~26.4 hrs` (**`-49%` faster** via `2.6 mm` pod shells, `45°` diamond truss walls, ribbed C-channel outriggers, `3.6 mm` TPU wings, and `0.24 mm` Draft 3-wall 15% gyroid on structural plates!).
- **43 total printed pieces** (including all 6 parts of the **Optional `93 g` Free-Wheeling `608ZZ` Dolly Kit**) pack cleanly into the **exact same 7 build plates** (`5×` Dark PETG/ASA + `1×` White PETG/ASA + `1×` Matte Black TPU 95A — **only 2 filament swaps!**).
- **3-Second Tool-Free Fold:** Loosen 1 `M4` wingnut on `phone_mast_detent` and fold the mast `180°` flat back into the basket (**`265 mm` trunk height**).

> **CRITICAL Color Discipline (Vision Accuracy):**
> - Print Plates **1–5** and **Plate 7 (TPU)** in **Matte Black or Dark Charcoal** — *NEVER yellow, neon green, or lime near the intake mouth*, which causes false ball detections in Day-1 YCbCr & early CNN vision!
> - Print **Plate 6** in **White PETG / ASA** to reflect summer sun off the iPhone screen, `5000 mAh` LiPo, and ESP32.
> - **Summer car trunk tip:** Use **ASA** or **PETG-CF** inside the enclosed X1C if storing in hot summer trunks (`> 55°C`).

---

## Verified 7-Plate X1C Build Schedule (Zero Supports!)

### Plates 1–5 — Matte Black / Charcoal PETG or ASA (`0.24 mm` Draft, 3 walls, 15% gyroid — or `0.6 mm` nozzle @ `0.28 mm` for ~18 hrs total!)
*(Run all 5 plates back-to-back with zero spool swaps!)*

| Plate | Verified Pack Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 1** | `246 × 238 × 28 mm` | `1× gantry_cheek_left` + `4× pulley_50t_half` + `5× clamp_saddle_petg` + `2× tension_block` + `1× motor_bracket` *(13 parts)* | Plate default `0.20 mm`; set **per-object layer height `0.16 mm`** on `pulley_50t_half` & `clamp_saddle_petg` (`100%` infill on saddles, teeth UP!). |
| **Plate 2** | `246 × 238 × 16 mm` | `1× gantry_cheek_right` + `1× elec_tray_insert` + *(`2× dolly_wheel_hub` optional)* *(4 parts)* | Sled & optional `Ø50 mm` `608ZZ` dolly wheels nest into the cheek's open diagonal corners! |
| **Plate 3** | `240 × 200 × 116 mm` | `1× left_pod_5000mah` + `1× right_pod_electronics` + `2× basket_cradle_crossbar` *(4 parts)* | Both lightweight `238 mm` pods (`180 g` each, `2.6 mm` walls) + I-beam crossbars in 1 run. |
| **Plate 4** | `226 × 238 × 136 mm` | `1× front_intake_bridge` + `1× slotted_ramp` *(2 parts)* | Upright on flat bases; `42°` ramp rails print cleanly with 0 supports. |
| **Plate 5** | `212 × 222 × 38 mm` | `1× front_outrigger_left` + `1× front_outrigger_right` + `1× elec_tray_insert` + *(`2× dolly_wheel_bracket` + `2× dolly_handle_mount` optional)* *(7 parts)* | Ribbed C-channel outriggers are pre-flipped flat; optional rear dolly mounts tuck right next to them (0 extra plates!). |

### Plate 6 — White PETG or ASA (`0.24 mm` Draft, 3 walls, 15% gyroid — 1 Single White Run!)
| Plate | Verified Pack Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 6** | `244 × 244 × 38 mm` | `1× left_battery_latch_lid` + `1× right_elec_louver_lid` + `1× phone_fan_hood_4010` + `1× phone_arch_u` + `1× phone_mast_detent` *(5 parts)* | All sun-reflecting shields & lids in 1 run! Keyed `LandscapeRight` hood w/ `4 mm` dust baffle & `+5°/0°/-15°/-21°` foldable mast. |

### Plate 7 — Matte Black TPU 95A (`0.20 mm`, 2–3 walls, 15% infill — **Rear External Spool ONLY, NOT AMS!**)
| Plate | Verified Pack Footprint | Exact STLs & Quantities | Slicing Notes |
| :---: | :---: | :--- | :--- |
| **Plate 7** | `246 × 148 × 42 mm` | `5× flap_tpu` + `1× funnel_wing_left` + `1× funnel_wing_right` + `4× arch_damper_tpu` *(11 parts)* | Cap volumetric speed to `3.5 mm³/s`. Slim `3.6 mm` `±150 mm` wings cut TPU time from `9.8 hrs → 6.0 hrs`! |

---

## Smart 2-Stage Build Order (Bench-Test First!)
1. **Stage 1 (Phase 1 Intake Gate — Plates 1, 2, 4, 7):** Assemble the twin `500-2GT-10` belts (`50T` pulleys, `C = 200 mm`, 5 TPU flaps spaced every `50T = 100 mm`), bolt cheeks to `front_intake_bridge` (or a scrap board), power `JGA25-370` at **`10.0 V`**, and feed **50 tennis balls** (dry, worn, damp, and side-by-side pairs). **Pass gate:** `≥ 95%` climb cleanly over `X = 57 mm, Z = 136 mm` with zero stalls or belt skips.
2. **Stage 2 (Full V8.3 Chassis — Plates 3, 5, 6):**
   - Bolt `left_pod_5000mah` & `right_pod_electronics` to both `basket_cradle_crossbar` rails (`8× M4×14`), bolt `front_outrigger_left/right` (`8× M4×14`) + `front_intake_bridge` (`6× M4×14`), and mount the `32 mm` PU front swivel casters + `KW11-3Z` wall-arm switches.
   - Mount `2× JGB37-520` drive motors (`6× M3×8` per side) + `86 mm` non-marking wheels (`6 mm` hubs).
   - Wire `ESP32 + MDD3A + TB6612FNG + MP1584 + 5V/2A USB-C buck` comfortably on your desk onto the `2× elec_tray_insert` sleds, then drop them straight onto the Right Pod's `45°` internal ledges (follow pin map in [`memory/long-term/architecture.md`](../memory/long-term/architecture.md)).
   - Drop your `3S 5000 mAh` XT60 pack into the Left Pod (`162 × 50 × 38 mm` bay), snap the `20 A` main power rocker into `left_battery_latch_lid`, and mount the `Charge ON/OFF` toggle in `right_elec_louver_lid`.
   - Clamp `phone_arch_u` onto the Phase 1 cheek tops with `4× arch_damper_tpu` grommets, pin `phone_mast_detent` upright at **`15°` default (`Z_cam ≈ 0.435 m`)** (or `0°/+5°` for Shot-Shape Mode), bolt the **`12 V 4010` cooling fan** (`4× M3×14`) onto `phone_fan_hood_4010`, and drop your Amazon ventilated basket into the cradle!
