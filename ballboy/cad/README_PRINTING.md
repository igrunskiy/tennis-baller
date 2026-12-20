# OP-COURT POCKET Rev 3 ("Clean Capsule") — Bambu Lab X1 Carbon Printing & Assembly Guide

- **Folded Size:** `315 × 198 × 128 mm` (`12.4 × 7.8 × 5.0 in`) with built-in twin-arm carry handle
- **Dry Weight:** `~1.72 kg` (`3.79 lb`) / **Loaded (iPhone + 3 balls):** `~2.08 kg` (`4.58 lb`)
- **Supports Needed:** **ZERO** (every part prints flat `<= 186 mm` on the `256 × 256 mm` X1C bed, using `45°` diamond vents & chamfered interlocking flanges)

## Print Plates (`0.4 mm` nozzle, `0.20 mm` layer, ~6.5 hrs total)

| Plate | Material | Parts (`ballboy_pocket_3ball.scad`) | Est. Mass | Est. Time |
|---|---|---|---|---|
| **Plate 1** | Matte Chalk-White PETG / ASA | `barrel_front` (`148 mm`), `barrel_rear` (`148 mm`, closed cap), `intake_cowling` (motor pods + wheel bumpers), `phone_clamp` (open-back universal jaw) | `~230 g` | `~3.0 h` |
| **Plate 2** | Matte Charcoal PETG / ASA | `base_pod` (`186 mm` hollow saddle-pack chassis), `yoke_arch` pivot hubs, `60 mm` rigid wheel hubs (×2) | `~185 g` | `~2.3 h` |
| **Plate 3** | Safety-Orange & Black **TPU 90A/95A** (rear external spool — never AMS!) | `spoked_wheel_tpu` (×2 airless `60 mm` pinch wheels), `funnel_tpu` open-bottom collar, `flex_wing_x2` (×2 DJI-style fold-back `220 mm` wings), drive tires (×2) | `~90 g` | `~1.2 h` |

## Key Mechanical Notes
- **I-Beam Barrel Spine:** Thread a `290 mm` `Ø 6 mm` carbon rod through the top boss of `barrel_rear` + `barrel_front` and bolt the `45°` chamfered seam with `4× M3×10` bolts + heat-set inserts.
- **Balanced Stance (Zero Faceplant):** Mount `2× JGA25-370` encoder gearmotors in the forward axle bosses (`X = +70 mm`, flush with `base_pod`) and a `Ø 16 mm` steel ball-transfer caster at `X = -84 mm`.
- **True Saddle-Pack Packaging:** Slide `2× 26650` LiFePO4 cells into each left/right cheek (`4S 12.8V 3Ah` total), `Cytron MDD3A` + `ESP32` into the front cheek bays, and `Cytron MDD10A` (`10 A`) into the rear cross-bay behind the barrel.
- **Shrouded Pinch Head:** Mount `2× RS-390` motors vertically inside the upper motor pods with dual `608` bearings supporting each spoked airless TPU wheel (zero radial load on motor shafts).
- **Twin-Arm Carry-Handle Yoke:** Bolt the `2× Ø 11 mm` carbon arms into the left/right rear shoulder detents (`X = -82 mm, Y = ±74 mm`); folds flat forward straddling the barrel (`3.3 mm` clear) with the open-back phone clamp flat on top.
- Verify all 11 physical invariants after any CAD edit: `python3 ballboy/cad/verify_ballboy_cad.py`.
