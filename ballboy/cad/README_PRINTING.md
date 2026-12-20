# OP-COURT POCKET — Bambu Lab X1 Carbon Printing & Assembly Guide

- **Folded Size:** `272 × 165 × 132 mm` (`10.7 × 6.5 × 5.2 in`)
- **Dry Weight:** `~1.56 kg` (`3.44 lb`) / **Loaded (iPhone + 3 balls):** `~1.91 kg` (`4.20 lb`)
- **Supports Needed:** **ZERO** (every part prints flat `<= 145 mm` on the `256 × 256 mm` X1C bed)

## Print Plates (`0.4 mm` nozzle, `0.20 mm` layer, ~5.5 hrs total)

| Plate | Material | Parts (`ballboy_pocket_3ball.scad`) | Est. Mass | Est. Time |
|---|---|---|---|---|
| **Plate 1** | Matte Chalk-White PETG / ASA | `barrel_front`, `barrel_rear`, `phone_visor` | `~185 g` | `~2.5 h` |
| **Plate 2** | Matte Charcoal PETG / ASA | `base_pod`, `pinch_arm_x2` (×2), `60 mm` wheel hubs (×2) | `~145 g` | `~2.0 h` |
| **Plate 3** | Safety-Orange **TPU 95A** (rear external spool — never AMS!) | `funnel_tpu`, rear anti-tip heel, wheel tires (×2) | `~55 g` | `~1.0 h` |

## Key Mechanical Notes
- Join `barrel_front` + `barrel_rear` with `4× M3×10` bolts + heat-set inserts.
- Mount the `260 mm` `Ø 12 mm` carbon camera rod to the **stationary rear base yoke** (never onto the tilting barrel) so your iPhone stays level while the barrel tilts `+26°` for tossing.
- Verify all 6 physical invariants after any CAD edit: `python3 ballboy/cad/verify_ballboy_cad.py`.
