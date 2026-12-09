# TennisBot V8 — Bambu Lab X1 Carbon Phase 1 Print & Assembly Guide

All Phase 1 intake parts in [`v8_belt_assembly.scad`](./v8_belt_assembly.scad) are sized for the **Bambu Lab X1 Carbon (`256 × 256 × 256 mm`)** with **ZERO supports** and **ZERO exclusion-zone collisions**.

## Build Plate Grouping (~6–7 hrs total on X1C)

### Plate 1 — Structural PETG / ASA (`0.20 mm` Standard, 4 walls, 20% gyroid, 0 supports)
- `1× gantry_cheek_left.stl` (1-piece flat on bed)
- `1× gantry_cheek_right.stl` (1-piece flat on bed)
- `2× tension_block.stl`
- `1× motor_bracket.stl` (flat on motor faceplate)
- `1× slotted_ramp.stl` (upright on base, `50°` slope prints support-free)

### Plate 2 — Precision Drivetrain PETG / ASA (`0.16 mm` Optimal, 4 walls, 100% infill on saddles, 0 supports)
- `4× pulley_56t_half.stl` (makes `2×` `56T` indexed pulleys; print flat on outer flange)
- `5× clamp_saddle_petg.stl` (print teeth facing UP)

### Plate 3 — Flexible Flaps & Singulator Wings TPU 95A (`0.20 mm`, 2–3 walls, 15% infill, **Rear External Spool — DO NOT USE AMS!**)
- `5× flap_tpu.stl` (42 mm tall; print lying flat on side edge; slow volumetric flow to `3–4 mm³/s`)
- `1× funnel_wing_left.stl` (+34 mm staggered anti-jam singulator wing; flat on base)
- `1× funnel_wing_right.stl` (recessed catcher wing; flat on base)

> **Filament tip for summer car trunks:** Regular **PETG** works great for bench testing; if you leave the robot in a hot summer trunk (`> 55°C`), print Plates 1 & 2 in **ASA** or **PETG-CF** inside the X1C enclosure!

## Phase 1 Off-the-Shelf Hardware (~$19)
- `2×` **`560-2GT-10`** closed-loop fiberglass timing belts (`280` teeth, `10 mm` wide)
- `1×` **`JGA25-370` 12V 150 RPM** geared DC motor (`4 mm` D-shaft)
- `4×` **`608ZZ`** ball bearings (`8 × 22 × 7 mm`)
- `2×` **`Ø 8 mm × 120 mm`** smooth steel shafts (hardware store or linear rod)
- `1×` **`4 mm → 8 mm`** rigid aluminum shaft coupler
- Fasteners: `25× M3×10` bolts + `20× M3` nyloc nuts, `4× M3×20` bolts (for mating pulley halves), `2× M4×25` tensioner jack screws + `2× M4` nuts

## Bench Acceptance Test (Before Printing Phase 2 Chassis)
1. Bolt the cheeks onto a scrap board (`M4` holes in base feet), tension `P1` to `~224 mm` C-to-C, verify by hand that all 5 flaps drop cleanly into both pulley pockets.
2. Power the `150 RPM` motor at **`10.0 V`** (worst-case 3S LiPo near cutoff).
3. Feed **50 tennis balls** (mix of dry-new, worn, and damp) on open floor and against a wall.
4. **Pass gate:** **`≥ 95%`** climb cleanly over the `X = 57 mm` crest with zero stalls or belt skips.
