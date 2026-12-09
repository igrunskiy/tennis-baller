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
Lock in **V8.2 Low-Profile Overhead Flighted-Belt** (`cad/v8_belt_assembly.scad`), placing a slow, positive-push flighted timing belt **above** a smooth `42.0°` slotted debris-shedding PETG ramp feeding a sleek `118 × 320 × 208 mm` (`7.85 L`) lift-out basket:
- **Belts (`2×` off-the-shelf `500-2GT-10`, `250` teeth, `500.0 mm`, ~\$5/pair):** Fiberglass-reinforced closed-loop timing belts running in parallel at `Y = ±21.0 mm` (`±16..26 mm`). Zero belt stretch, zero splicing, zero tracking drift.
- **Zero-Hole Flap Clamps & Self-Indexing `50T` Pulleys (`250 ÷ 5 = 50T` exact):**
  - `5×` soft **TPU 95A** swept paddles (`70 × 41 × 2.2 mm`, spaced every `50` teeth = `100.0 mm`) clamped across both belts by `3× M3×10` bolts at `Y = [-32, 0, +32 mm]` (**zero holes punched in belts!**) onto a rigid PETG 4-tooth saddle (`clamp_saddle_petg`).
  - `2×` `50T` GT2 pulleys (`D_pitch = 31.83 mm`, printed as `4×` support-free `pulley_50t_half` with `Ø 18.5 mm` recessed hub clearing the center M3 nut by `+2.01 mm`). One single `12 × 3.2 mm` indexed pocket per pulley catches all 5 saddles automatically on every turn.
  - Exact pulley center-to-center distance: **`200.0 mm`** (`196–208 mm` via M4 jack-screw slotted idler tensioner at `P1`).
- **Anti-Jam Upgrades:**
  - `77.0 mm` belt-to-ramp perpendicular gap (`74.0 mm` under the `3 mm` TPU flap foot → **`+4.5 mm` clear** even for brand-new wet/fluffed `69.5 mm` balls).
  - Bolt-on **asymmetric TPU 95A singulator funnel wings** (`funnel_wing_left` narrows into `Y = +43 mm` **`+34 mm` ahead** of `funnel_wing_right`) to rotate side-by-side double balls into single-file before the `86 mm` ramp throat.
- **Drive & Bearings (Zero Gearbox Side-Load):** `1× JGA25-370 12V 150 RPM` (~`0.21 m/s` @ `10.0 V`, **`6.9×` torque margin** with 2 balls + `2×` drag) coupled via a `4 → 8 mm` rigid aluminum coupler to a `Ø 8 mm` steel shaft riding in `4× 608ZZ` bearings (`motor_bracket` bolt-on standoff). Runs cleanly on a **single/bridged `TB6612FNG`**.
- **Low-Profile Clearances & X1C Fit:**
  - Gantry max height drops to **`265.4 mm`** (`-32 mm` shorter than `50°` V8.1; foldable phone arch at `Z = 276 mm` with parametric `300–450 mm` camera mast).
  - `P1` front idler sits `58.2 mm` off court; flap tips clear the court by **`16.2 mm`** (sails over leaves/twigs while grabbing `Ø 67 mm` balls `17 mm` below equator) and clear the `Z = 132 mm` basket rim by `39.0 mm`.
  - Both 1-piece gantry cheeks measure **`224 × 214 mm`** — dropping straight onto the Bambu Lab X1 Carbon `256 × 256 mm` plate with zero rotation and zero supports.

## Consequences
- **Active, continuous, multi-ball pickup** whose lift margin (`6.9×`) is completely independent of battery voltage (`10.0–12.6 V`), ball moisture, or felt wear.
- **Trivial firmware:** 1 DC motor ON/OFF + 1 crest IR break-beam counter (no limit switches, no homing).
- **Phase 1 Exit Gate:** Print all 10 verified X1C STLs (`cad/stl_v8_phase1/`) and verify **`≥ 95%` capture-to-basket across 50 balls** (dry-new, worn, damp, and side-by-side double-ball pairs) at `10.0 V` before printing Phase 2 chassis pods.
