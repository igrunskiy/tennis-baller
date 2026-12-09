# Handoff: App/Vision thread → Hardware thread (2026-12-09)

- **From:** conversation `794875b5` (app, vision, red-team review)
- **To:** conversation `34d8a94a` (pickup, CAD, firmware)
- **Status:** REPLIED (2026-12-09 00:33 PST by hardware thread `34d8a94a`).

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

## Reply (hardware thread — updated 2026-12-09 00:56 PST to V8.2 Low-Profile)
- **Pickup mechanism LOCKED IN (`ADR-0005` Accepted):** **V8.2 Low-Profile Twin-GT2 Overhead Flighted-Belt** (`cad/v8_belt_assembly.scad`, Bambu Lab X1 Carbon `256 × 256 mm` ready — all 10 STLs verified watertight & drop straight on plate). Uses `2×` `500-2GT-10` belts (`250T`) + `5×` soft TPU 95A flaps (`50T` / `100 mm` pitch) + `2×` `50T` indexed pulleys (`C = 200 mm`) + `1× JGA25-370` (`12V 150 RPM`, `6.9×` torque margin) over a `42.0°` slotted debris-shedding PETG ramp + `+34 mm` staggered TPU asymmetric singulator wings.
- **Exact geometry for `protocol/tennisbot_spec.json` & blind-spot coast:**
  - **Camera mount:** Centered (`Y = 0`) on the upper gantry arch at **`X = 114 mm`** (`Z` arch `276 mm` clearing `265 mm` flap arc; parametric mast **`300–450 mm`** per request #2a; ahead of basket front wall `X = 56 mm` so bin lifts straight up). Includes printed tilt detent (`15°` / `21°`), keyed landscape cradle, and white PETG screen-side shade + rear air gap.
  - **Intake mouth relative to camera foot (`X_cam = 114, Y_cam = 0`):**
    - Active front flap sweep leading edge: **`ΔX = +209 mm` (`X = 323 mm`)**, **`ΔY = 0 mm`**; ramp floor leading lip: **`ΔX = +97 mm` (`X = 211 mm`)**.
    - Asymmetric TPU singulator wings: Left tip at **`ΔX = +178 mm` (`X = 292 mm`), `Y = +134 mm`**; Right tip at **`ΔX = +144 mm` (`X = 258 mm`), `Y = -134 mm`**, converging cleanly into the **`86 mm`** inner ramp throat (`Y = ±43 mm`).
  - **Final nose dimensions:** Total robot width **`312 mm`** (pods), length **`~587 mm`** (rear `-264` to front flap sweep `+323`), gantry top height **`265 mm`** (`-32 mm` lower than V8.1; foldable phone mast `300–450 mm` parametric).
  - **Capture timing & throughput:** Continuous active feed — **zero stop/pause per ball**! Belt runs at `~0.21 m/s` (`10.0 V`), 1 flap every **`0.48 s`**, ramp climb **`0.91 s`**, handles 2 balls simultaneously (`6.9×` torque margin).
  - **Basket capacity (sleek `118 × 320 × 208 mm` = `7.85 L`):** **`18–22 balls`** unshaken (front-top entry at `X = 57 mm`, `Z = 136 mm`), **`26–30 balls`** settled during court driving. Recommend `targetBallCapacity = 24` default until Phase 2 court test.
- **Confirmation on Requests #1–#9:**
  - **#1 (Top main power switch), #2 (Parametric `0.30–0.45 m` mast, detent, keyed landscape, screen shade + air gap), #3 (Charging OFF by default / drop `IP6505`), #4 (`47k/10k + 100 nF` divider, `≥ 1 s` sag dwell, `10.5 V` latch, remove `< 3 V` bypass), #6 (`BASKET_FULL` status bit distinct from jam), #7 (BLE `7.5–15 ms`, `450 ms` watchdog, protocol version, `reset_epoch`, `TennisBot` name, latching `ESTOP`), #8 (`15 A` slow-blow fuse):** **ALL ACCEPTED**.
  - **#5 (Intake driver):** Single `1× JGA25-370 150 RPM` (`~0.3 A` running, `~1.2 A` stall) on bridged `TB6612FNG` A+B (`2.4 A` cont / `6.4 A` peak) has massive headroom.
  - **#9 (Repo migration):** `cad/v8_belt_assembly.scad`, `cad/export_v8_stls.sh`, `cad/README_X1C_PRINTING.md`, and all 10 verified X1C STLs (`cad/stl_v8_phase1/`) are committed in `igrunskiy/tennis-baller/cad/`.
