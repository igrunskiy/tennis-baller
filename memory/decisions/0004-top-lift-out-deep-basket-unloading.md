# ADR-0004: Zero-Servo Deep Top Lift-Out Basket (32-Ball Solo / 50-Ball Coach)

- **Date:** 2026-12-08
- **Status:** Accepted

## Context
Early true-scale (`Ø 67.0 mm` ITF ball) CAD checks revealed that a low-profile single-layer ramp bin only holds **~8–10 balls** (~`2.7 L`) — far too few for practical court practice. Automated self-dumping mechanisms (linear actuators, tilting hoppers, motorized trapdoors) add cost, weight, failure points, and overlap with commercial patents (e.g., Tennibot `US11033780B2` automated transfer).

## Decision
Adopt a **0-servo, top lift-out removable deep honeycomb basket**:
- **32-ball Solo default:** `208 × 282 × 144 mm` (`~8.5–9.0 L`, accounting for `~265 cm³` loose-packed volume per `Ø 67 mm` ball; `~4.2 kg` loaded robot weight).
- **50-ball Coach option:** Parametric `COACH_50 = true` stretches basket to `380 mm` (`~13.5 L`).
- Balls are lifted `~150 mm` and **dropped into the open top** of the basket, completely eliminating roll-back/flap-blocking jams as the bin fills.
- When full, the robot drives to the user's regular tennis ball cart (`RETURN_TO_CART`) and chimes; the player lifts the basket straight up by its integrated handle and pours balls directly into the cart in `< 5 seconds`.
- Add `18–25 mm` slotted bottom drainage ribs so leaves/clay dust fall out while balls stay inside.

## Consequences
- Zero unloading actuators/servos, zero firmware complexity for dumping, and clean avoidance of automated ball-transfer patents.
- Forces the intake mechanism to lift balls **`~150 mm` vertically** (rather than rolling up a shallow 30 mm ramp), which directly governs the pickup mechanism architecture in [ADR-0005](./0005-pickup-mechanism-tradeoffs.md).
- Print bed constraint (`220 × 220 mm`) is satisfied by splitting the basket into `bin_front_half` and `bin_rear_half` joined with M3 bolts/heat-set inserts.
