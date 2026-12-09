# ADR-0005: Ball Pickup Mechanism Selection — V8 Twin-GT2 Overhead Flighted-Belt

- **Date:** 2026-12-08 (Revised & Accepted 2026-12-09)
- **Status:** Accepted

## Context
[ADR-0004](./0004-top-lift-out-deep-basket-unloading.md) requires lifting stationary `Ø 67.0 mm` (`58 g`) tennis balls vertically by **`~150 mm`** into the top of the deep lift-out basket reliably across dry/damp/worn balls and fence edges, while staying under the \$200 DIY budget and 3D-printable on the user's **Bambu Lab X1 Carbon (`256 × 256 × 256 mm`)**.

### Design History & Independent Review Findings
1. **V5 Single Slow Overhead Roller (Rejected):** Python vector checks proved clearance clipping, lip bounce, and inability to reach the `150 mm` crest.
2. **V6.1 Overhead Friction-Cord Belt + Swing-Arm (Superseded):** Continuous contact worked mathematically, but relied on rubber-on-felt friction and had 15+ moving parts (springs, swing-arm).
3. **V7 "Twin-Spin" Vertical Side Rollers (Rejected after Independent Review):** An independent skeptical review (`pickup_analysis_review.md`) proved V7 as drawn was blocked by `top_bridge`, failed launch-energy margin on 3S (`1.8–2.5 m/s` vs `2.4–3.1 m/s` needed after zero-spin rolling-onset loss), overloaded a single `TB6612FNG` channel, and was **grip-limited** even with faster motors unless squeezed to `~14 N` (noisy, finger/net hazard, grip-sensitive).
4. **Scoop-Flip Kinematic Cup (Runner-Up):** 1 motor, `6×` torque margin, voltage/friction independent, cheapest (`~\$10–\$13`), but relies on **passive** dustpan capture (unverified open-court risk), pauses `~0.7 s` per ball, and adds 2 limit switches + cup IR + pause state.

## Decision
Lock in **V8 Overhead Flighted-Belt** (`cad/v8_belt_assembly.scad`), placing a slow, positive-push flighted timing belt **above** a smooth `50.0°` slotted debris-shedding PETG ramp:
- **Belts (`2×` off-the-shelf `560-2GT-10`, `280` teeth, `560.0 mm`, ~\$5/pair):** Fiberglass-reinforced closed-loop timing belts running in parallel at `Y = ±21.0 mm` (`±16..26 mm`). Zero belt stretch, zero splicing, zero tracking drift.
- **Zero-Hole Flap Clamps & Self-Indexing `56T` Pulleys (`280 ÷ 5 = 56T` exact):**
  - `5×` soft **TPU 95A** swept paddles (`70 × 40 × 2.2 mm`, spaced every `56` teeth = `112.0 mm`) clamped across both belts by `3× M3×10` bolts at `Y = [-32, 0, +32 mm]` (**zero holes punched in belts!**) onto a rigid PETG 4-tooth saddle (`clamp_saddle_petg`).
  - `2×` `56T` GT2 pulleys (`D_pitch = 35.65 mm`, printed as `4×` support-free `pulley_56t_half` with `Ø 22 mm` recessed center hub clearing the center M3 nut by `+2.1 mm`). One single `12 × 3.2 mm` indexed pocket per pulley catches all 5 saddles automatically on every turn.
  - Exact pulley center-to-center distance: **`224.0 mm`** (`220–232 mm` via M4 jack-screw slotted idler tensioner at `P1`).
- **Drive & Bearings (Zero Gearbox Side-Load):** `1× JGA25-370 12V 150 RPM` (~`0.23 m/s` @ `10.0 V`, **`5.8×` torque margin** with 2 balls + `2×` drag) coupled via a `4 → 8 mm` rigid aluminum coupler to a `Ø 8 mm` steel shaft riding in `4× 608ZZ` bearings. Runs cleanly on a **single `TB6612FNG` channel** (`~0.3 A` running, `~1.2 A` stall).
- **Debris Shedding & Clearances:**
  - `P1` front idler sits `46.3 mm` off court (bearings stay out of grit); soft TPU flap tips clear the court by **`5.3 mm`** (passing over flat leaves/pine needles while raking `Ø 67 mm` balls).
  - `50.0°` PETG ramp uses 4 longitudinal rails with **`18 mm` open slots** so curled leaves, sand, and twigs fall through before reaching the basket.
  - Ramp stops flush at `X = 57 mm` (`1 mm` clear of `X = 56 mm` basket front rim), upper flap sweep clears basket rim by `38.9 mm`, and top phone arch sits at `X = 114, Z = 300 mm` — allowing **unobstructed straight-up basket lift-out**.

## Consequences
- **Active, continuous, multi-ball pickup** whose lift margin is completely independent of battery voltage (`10.0–12.6 V`), ball moisture, or felt wear.
- **Trivial firmware:** 1 DC motor ON/OFF + 1 crest IR break-beam counter (no limit switches, no homing, no dual-channel driver bridging).
- **Trade-offs accepted:** Permanent `~294 mm` front belt gantry (provides a high center vantage point for the `0.5x` camera with white PETG sun-shade visor) and ~20 minutes of pulley/belt/flap mechanical assembly (`~\$19` intake BOM).
- **Phase 1 Exit Gate:** Print the X1C bench rig (`cad/v8_belt_assembly.scad`) and verify **`≥ 95%` capture-to-basket across 50 balls** (dry-new, worn, and damp) at `10.0 V` before printing Phase 2 chassis pods.
