# OP-COURT POCKET Rev 4 ("Clean Capsule") — Bambu Lab X1 Carbon Printing & Assembly Guide

- **Folded Size:** `315 × 198 × 128 mm` (`12.4 × 7.8 × 5.0 in`) with built-in 4-leg carbon carry handle
- **Dry Weight:** `~1.72 kg` (`3.79 lb`) / **Loaded (iPhone + 3 balls):** `~2.08 kg` (`4.58 lb`)
- **Supports Needed:** **ZERO** (every exported STL in [`stl_rev4/`](stl_rev4/) fits `<= 245 mm` on the `256 × 256 mm` X1C bed, using `60°` hex honeycomb & chamfered seams)

## Ready-to-Slice Print Plates (`0.4 mm` nozzle, `0.20 mm` layer, ~6.5 hrs total)

| Plate | Material | Ready-to-Slice STLs (`ballboy/cad/stl_rev4/`) | Est. Mass | Est. Time |
|---|---|---|---|---|
| **Plate 1** | Matte Chalk-White PETG / ASA | `pocket_rev4_barrel_front.stl`, `pocket_rev4_barrel_rear.stl`, `pocket_rev4_intake_shroud_x2.stl` (×2, mirror 2nd), `pocket_rev4_phone_clamp.stl` | `~210 g` | `~2.8 h` |
| **Plate 2** | Matte Charcoal PETG / ASA | `pocket_rev4_base_pod.stl` (`192 × 160 mm` hollow saddle-pack chassis) | `~180 g` | `~2.3 h` |
| **Plate 3** | Safety-Orange & Black **TPU 90A/95A** (rear external spool — never AMS!) | `pocket_rev4_spoked_wheel_tpu.stl` (×2 hex airless `60 mm` pinch wheels), `pocket_rev4_funnel_tpu.stl`, `pocket_rev4_flex_wing_tpu_x2.stl` (×2 `95 mm` closed ski-tip wings, mirror 2nd) | `~95 g` | `~1.3 h` |

## Key Mechanical Notes
- **I-Beam Honeycomb Barrel:** Thread a `290 mm` `Ø 6 mm` carbon rod through the top boss of `barrel_rear` + `barrel_front` and bolt the `45°` chamfered seam with `4× M3×10` bolts + heat-set inserts.
- **Fast Cross-Net Sprint Stance (`2.8 m/s` / `6.3 mph`, Zero Faceplant):** Mount **`2× JGA25-370 12V 1000 RPM`** encoder gearmotors in the forward axle bosses (`X = +70 mm`, flush with `base_pod`) and a `Ø 16 mm` steel ball-transfer caster at `X = -84 mm`.
- **True Saddle-Pack Packaging:** Slide `2× 26650` LiFePO4 cells into each left/right cheek (`4S 12.8V 3Ah` total), `Cytron MDD3A` + `ESP32` into the front cheek bays, and `Cytron MDD10A` (`10 A`) into the rear cross-bay behind the barrel.
- **Shrouded Pinch Head + `95 mm` Closed Ski-Tip Wings:** Mount `2× RS-390` motors vertically inside the upper motor pods with dual `608` bearings supporting each hex airless TPU wheel; closed ski-tip TPU wings extend `95 mm` (`37.5°` taper) for zero net snag on parallel sweep and zero sideways kick-out on fast rolling balls.
- **Over-Wheels 4-Leg Carry-Handle Truss:** Anchor `2×` vertical front carbon legs (`X = +68 mm`) in the orange quick-release latches and `2×` rear diagonal brace legs (`X = -76 mm`); unclip the front latches to fold flat into a rigid carry handle.
- Re-export all 8 STLs & verify bed fit: `bash ballboy/cad/export_ballboy_stls.sh`.
- Verify all 11 physical invariants: `python3 ballboy/cad/verify_ballboy_cad.py`.
