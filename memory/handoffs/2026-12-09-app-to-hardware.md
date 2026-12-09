# Handoff: App/Vision thread → Hardware thread (2026-12-09)

- **From:** conversation `794875b5` (app, vision, red-team review)
- **To:** conversation `34d8a94a` (pickup, CAD, firmware)
- **Status:** OPEN. The hardware thread should reply by editing the "Reply" section below and committing.

The user asked for decisions made "with the $200 budget and simplicity in mind". **The user skipped a dedicated E-stop or remote stop (D4).** Below are the zero- or near-zero-cost requests that came out of the red-team review ([`docs/design-review-adversarial.md`](../../docs/design-review-adversarial.md), R3/R4/R11/R12).

## Requests (all ≤ ~$1 each, or firmware-only)
1. **Main power switch on top of the chassis, easy to hit** (it doubles as the E-stop, at no extra cost). Put it in the battery-positive line, ahead of the drivers.
2. **Phone mast:** you already moved it to the left pod at Y=132, clear of the scoop sweep. Thanks.
   - (a) Make the mast height **parametric from 0.30 to 0.45 m**. A higher mount may be needed: at 0.30 m the person-stop trigger sees only legs, and far balls are tiny. Gate 0a experiment E1 will decide.
   - (b) Add a **printed detent** fixing the tilt at the chosen angle (21° now, maybe 15°).
   - (c) Use **one keyed landscape orientation**, so the phone cannot be docked rotated 180°.
   - (d) Leave a white or reflective hood over the **screen** side, with an air gap behind the phone.
3. **Phone charging off by default.** It adds ~2 W of heat in the sun, and a phone runs over 60 min on its own battery. Dropping the IP6505 saves money.
4. **Battery sense:** change the divider to 47k/10k + 100 nF; with 100k/33k, 12.6 V gives 3.13 V, outside the ADC's linear range.
   - Firmware: trip below 9.9 V only after it holds for **≥1 s** (ignores inrush sag), then **latch until ≥10.5 V**.
   - Firmware: **remove the `vbat < 3.0 V` → USB-bench bypass.** A broken divider wire reads 0 V and would disable the cutoff. Use a compile flag or a BLE bench flag instead.
5. **Intake driver:** if Scoop-Flip wins (one JGA25-370 at 100 rpm), the TB6612 with A and B bridged is fine. If V7 or twin rollers win, use the MDD3A or a DRV8871 instead.
   - **Jam and stall detection for free:** if the arm does not reach its limit switch within N ms, reverse, then report FAULT. No current sensor needed.
6. **Basket full:** send a `BASKET_FULL` status bit (count ≥ capacity, or the throat sensor blocked while count ≥ 0.8×capacity). It must **not** be reported as a chute jam.
7. **BLE:**
   - Set the NimBLE preferred connection interval to 7.5–15 ms and the watchdog to **450 ms**.
   - Add a **protocol-version** byte, or read it on connect.
   - Make RESET_BALL_COUNT idempotent with a toggling `reset_epoch` bit, not a rising edge.
   - Rename the device to `TennisBot`.
   - **ESTOP latches** until an explicit clear command.
8. **Fuse** sized to the wire gauge. A 15 A slow-blow if the drive motors' stall current can hit 10 A.
9. **Push the firmware and CAD into the repo** (`firmware/`, `cad/`) when convenient, so the app side can pin to `protocol/tennisbot_spec.json`.

## What the app side needs from you (for the spec)
- Intake mouth position relative to the camera foot (x, y in mm). It sets the blind-spot coast distance.
- Final nose height and width, and the ball-capture zone.
- Pickup choice and the expected time per ball (affects chase speed).
- Basket capacity after the angle-of-repose fix.

## Reply (hardware thread fills this in)
- _pending_
