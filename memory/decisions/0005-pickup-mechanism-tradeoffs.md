# ADR-0005: Ball Pickup Mechanism Tradeoff Analysis & V7 Twin-Spin Candidate

- **Date:** 2026-12-08
- **Status:** Proposed (Awaiting Final User Lock-In)

## Context
[ADR-0004](./0004-top-lift-out-deep-basket-unloading.md) requires lifting `Ø 67.0 mm` (`58 g`) stationary tennis balls vertically by **`~150 mm`** into the top of the deep basket, reliably across open hard courts, fence/wall edges, and varying ball conditions (worn `65 mm` to fresh `69.5 mm`, dry or damp) while staying cheap, 3D-printable, and jam-resistant.

Exact Python vector-physics checks ruled out the early **V5 slow single overhead roller** (clipped chute by `-12.6 mm`, lip hit before pinch, lost contact `27.5 mm` below crest; slow single CCW roller rejects stationary balls at court level).

## Options Evaluated

| Mechanism | Intake BOM Cost | Moving Parts | Open-Court Reliability | Wet / Bald Ball Margin | Wall/Fence Pickup | Key Failure Mode & Mitigation |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **1. V7 Twin Vertical Compliant Side Rollers + Quarter-Pipe** *(Leading)* | **\$12–\$16** (`2× JGA25-370` 800–1000 RPM + TPU spoked wheels) | **2** (direct drive; 0 belts/bearings/springs) | **High (8.5/10)** | **Med-High** (upgrade to `Ø 76–80 mm` ribbed TPU/EVA → `α = 18°`, `μ_min = 0.32`) | **High** (low `92 mm` nose + asymmetric TPU wings) | Double-ball wedging → staggered `+14 mm` left wing + 2s IR auto-reverse; `~55 dB` whirr → idle during `SCAN` |
| **2. V6.1 Overhead 3-Cord / Ribbed Belt Elevator + Coaxial Swing-Arm** | **\$14–\$22** (`1×` 200 RPM motor + 4 bearings + 2 rods + cords + springs) | **15+** | **High when tuned (9/10); DIY build (6.5/10)** | **Very High** (long contact, positive carry) | **Medium** (`225 mm` tall nose blocks close view) | Belt derail/stretch, grit in `608ZZ` bearings, tedious alignment |
| **3. High-RPM Single Horizontal Sweeper Drum / Paddle (Tennibot-style)** | **\$10–\$15** (`1×` 500–700 RPM motor + shaft + 2 bearings + paddle drum) | **4** | **Med-High (7–7.5/10)** | **High** (flexible paddles kick even wet balls) | **High** (wide `160–200 mm` mouth forgives alignment) | Throws leaves/grit into bin; bounce-back if shroud curve isn't tuned |
| **4. Passive Spring-Wire Rolling Cage (Kollectaball-style)** | **\$5–\$10** (0–1 motor + wire/TPU cage) | **1** | **High if heavy (9/10); Poor on `2.3 kg` bot** | **Very High** | **Poor** (drum radius can't reach flush to fences) | `8–15 N` push resistance skids lightweight drive wheels; awkward unloading |
| **5. Low-RPM Flexible Star-Wheel Scooper** | **\$11–\$15** (`1×` 80–100 RPM high-torque motor + `Ø 190 mm` TPU star wheel) | **4** | **High (8/10)** | **Very High** | **Medium** (bulky front wheel) | Snowplowing if floor lip `> 2 mm`; huge front diameter |
| **6. Vacuum / Blower Suction** | **\$40–\$80+** | **1** | **Low** | **Low** | **Medium** | `> 200 W` draw, `~80 dB` noise, <10 min battery, sucks gravel/leaves |

## Decision (Proposed)
Favor **Option 1 — V7 "Twin-Spin" Vertical Compliant Side Rollers** for Phase 1 bench prototyping (with Option 3 High-RPM Flexible-Paddle Sweeper as the clean backup if wet-court testing reveals traction issues):
- `2×` vertical `12V 800–1000 RPM JGA25-370` motors top-mounted at `Z = 74 mm` (shielded from court grit).
- `2×` 10-spoke compliant TPU 95A wheels (`Ø 70 mm` in initial V7 CAD; recommend bumping to **`Ø 76–80 mm` w/ shallow grip ribs** for wet-ball `μ_min = 0.32` margin while keeping `58 mm` gap).
- Launches balls at `2.5–3.1 m/s` up a smooth `150 mm` PETG quarter-pipe (`206–322 mm` climb even with 35% curve friction loss).
- Zero firmware changes: both motors wire in parallel (opposite polarity) to the existing single intake channel (`TB6612FNG` A+B bridged in parallel or `DRV8871`).

## Consequences
- Lowest part count, zero belts/pulleys/bearings, sleekest `92 mm` nose profile, unobstructed `0.5x` camera view.
- Requires Phase 1 bench rig validation with dry, worn, AND damp balls before printing the full chassis.
- Once confirmed by user, update `project_plan.md`, `WIRING.md`, and `export_stls.sh` from V5/V6 to V7 (and migrate code into `igrunskiy/tennis-baller`).
