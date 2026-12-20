# OP-COURT POCKET — Bambu Lab X1 Carbon Printing & Assembly Guide

- **Folded Size:** `296 × 198 × 136 mm` (`11.6 × 7.8 × 5.4 in`)
- **Dry Weight:** `~1.68 kg` (`3.70 lb`) / **Loaded (iPhone + 3 balls):** `~2.03 kg` (`4.48 lb`)
- **Supports Needed:** **ZERO** (every part prints flat `<= 186 mm` on the `256 × 256 mm` X1C bed)

## Print Plates (`0.4 mm` nozzle, `0.20 mm` layer, ~6.0 hrs total)

| Plate | Material | Parts (`ballboy_pocket_3ball.scad`) | Est. Mass | Est. Time |
|---|---|---|---|---|
| **Plate 1** | Matte Chalk-White PETG / ASA | `barrel_front` (`148 mm`), `barrel_rear` (`148 mm`), `phone_visor` | `~200 g` | `~2.7 h` |
| **Plate 2** | Matte Charcoal PETG / ASA | `base_pod` (`186 mm`), `pinch_arm_x2` (×2), `60 mm` wheel hubs (×2) | `~170 g` | `~2.3 h` |
| **Plate 3** | Safety-Orange **TPU 95A** (rear external spool — never AMS!) | `funnel_tpu`, `flex_wing_x2` (×2, `2 mm` thick, `220 mm` span), rear anti-tip heel, wheel tires (×2) | `~75 g` | `~1.2 h` |

## Key Mechanical Notes
- Join `barrel_front` + `barrel_rear` with `4× M3×10` bolts + heat-set inserts.
- Use a **`DS3235 35 kg·cm` metal-gear tilt servo** (`-6°` pickup ↔ `0°` flat ↔ `+26°` launch, `2.03×` dynamic margin) and a **`Cytron MDD10A` (`10 A`)** driver for the twin `RS-390` pinch/toss wheels.
- Mount the `260 mm` `Ø 12 mm` carbon camera rod to the **stationary rear base yoke (`X = -82 mm`)** (`9.9 mm` clear of the rear barrel swing arc).
- Verify all 8 physical invariants after any CAD edit: `python3 ballboy/cad/verify_ballboy_cad.py`.
