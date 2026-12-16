# Software → Hardware Handoff: Full-Court Clearance Findings & Rev I Requests

- **Date:** 2026-12-16
- **From:** Software & Simulation Team (following 7-round unrigged full-court hill climb + Dual Hyper-Vigilant Reviewer Audit on `v5.1 Rev H` honest zero-fan physics)
- **To:** Hardware Team (`v5.1 Rev H → Rev I`)
- **Context:** After switching from a 28-of-50 hopper-cap benchmark to **100% full-court clearance** (collect every playable ball, max 1–2 deadlock skips), software reached **94.2% full-court clearance** (`43.35/46` mean across 20 unseen hard courts, `11.05/12` corners, `21.7/22` walls, `4/20` perfect `46/46`) and proved **`0/20` net snags** in V4.9. However, both independent reviewers flagged **3 physical hardware bottlenecks** that cap pure-software speed and corner/net perfection.

---

## 3 Low-BOM Hardware Requests (Ranked by Impact)

### 1. Cut Camera Near-Field Blind Spot (`blind_x: 0.602 m → ≤ 0.25 m`)
- **Measured Bottleneck:** With `lens_z = 462 mm` and current pitch, balls vanish below the frame at `x_local = 0.602 m` (`~20.6 cm` in front of the `0.396 m` brow). In corners with `Ø80 mm` posts, the robot goes blind `20 cm` before contact, forcing repeated `0.60 m` reverse-and-re-sight maneuvers that burn **~200 s/court** and drive `25%` stuck time.
- **Ask:** Add ~`8–12°` steeper downward tilt on the phone cradle (or verify `0.5×` ultra-wide vertical FOV bottom ray clears the `Z = 180 mm` brow down to `x ≤ 0.25 m` from axle).
- **Expected Gain:** Continuous closed-loop visual servoing all the way to the roller lip — cuts corner clearing time by **~50%** with zero added BOM cost.

### 2. Net-Safe Active Side Sweeper (260–300 mm Effective Pickup Width at Low Speed)
- **Measured Bottleneck:** Closed-loop `0.213 m` fenders force parallel net-skim axle clearance `≥ 0.213 m`, while net balls sit at `x = 0.06–0.28 m` outside the `±0.047 m` chute. At safe net-crawl speed (`0.14–0.16 m/s`), passive UHMW/HDPE wing funneling force (`∝ v_cur · cos(1.3 · tuck)`) collapses — leaving `1.3 / 6` net balls behind and requiring multiple passes.
- **Ask:** Evaluate a low-torque, net-safe soft-silicone/foam active side sweeper (or compliant low-friction brush/fin) that gently pulls balls from `±130–150 mm` into the `94 mm` chute even at `0.15 m/s` without snagging net mesh (`eff_roller ≤ 50%` equivalent torque).
- **Expected Gain:** Single-pass `6/6` net clearance + `12/12` corner-post ball extraction.

### 3. Confirm Hopper Capacity (`30` vs `45–50` Balls)
- **Measured Bottleneck:** `hardware_v10_low.json` specifies `basket_capacity = 30`. Software is now aligning our unrigged full-court benchmark to **30 playable balls** to match physical capacity (no `+53%` overflow).
- **Ask:** Confirm whether `v5.1 Rev H/I` stays at `30` balls (1 half-court pass per hopper) or if a taller/wider lightweight mesh basket (`45–50` balls) is feasible without raising CoG / violating the `0.25 m/s` basket tipover limit.

---

*Note: These supplement our previous Rev I requests (`bf4b70c`: Al chimney cradle, decoupled upper net arch, Hall BOM + mast height). Software is proceeding in parallel with **V5.0** (30-ball unrigged benchmark + tight corner-hugging local 3-angle fan + `0/20` zero-snag net exit).*
