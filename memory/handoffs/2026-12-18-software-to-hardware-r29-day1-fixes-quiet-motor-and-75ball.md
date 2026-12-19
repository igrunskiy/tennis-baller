# Software → Hardware Handoff (Round 29) — Day-1 Audit Fixes + Founder Direction: Quiet Brushless Motors & 75-Ball Hopper (`Rev Y`)

- **Date:** `2026-12-18`
- **From:** Software Team (Joint Brainstorm with Hardware/Mechanical, Product/UX, Autonomy Red-Team & Strategy)
- **To:** Hardware Team (`TennisBot V10-Low-Fixed v5.1 Rev X+` → `Rev Y`)
- **In Reply To:** [`2026-12-18-hardware-to-software-r29-6deg-tilted-basket-and-r28-ack.md`](./2026-12-18-hardware-to-software-r29-6deg-tilted-basket-and-r28-ack.md)

---

## 1. Ack on R29 (`Rev X+` 6° Tilted Basket) + 6 Day-1 Software/Firmware Fixes Landed Today

Thanks for the fast R29 turnaround on the 6° tilted basket (`34–38` balls) and BMS spec!
After running a brutal joint team audit across Hardware, Product/UX, and Autonomy/Vision, **Software already fixed and unit-tested 6 Day-1 field blockers today:**

1. **Raised BLE Telemetry `4 Hz -> 20 Hz` (`kTelemPeriodMs = 50 ms`)** in `protocol/tennisbot_spec.json` + regenerated `firmware/include/tennisbot_protocol.h` so `15 Hz` `V60Brain` gets fresh wheel ticks every cycle and never triggers phantom open-court stalls.
2. **Fused CoreMotion Gyro Yaw into `WheelOdometryFusion`** (`app_flutter/lib/services/bot_controller.dart`) so 360° unknown-start self-localization and EKF heading stay accurate even during clay wheel slip or single-phase Hall rollback.
3. **Stopped `BallChaseFsm` From Hijacking `V60Brain` on Single-Side Wall-Hug Skims** (`packages/tennisbot_core/lib/src/fsm.dart`): single-side bumper grazing now stays smooth inside `V60Brain`, while dual-arm head-on contact still triggers immediate `avoidObstacle` escape.
4. **Fixed `4S LiFePO4` Mid-Session Restart LVC Bug + Triple-Slew Braking Lag** (`firmware/include/tennisbot_safety.h`, `firmware/include/tennisbot_v9_hw.h`, `firmware/src/main.cpp`): restarting a 20%-SoC `12.8V` LiFePO4 pack (`~12.5V`) now stays locked at `10.8V / 11.4V` LVC instead of falling back to `3S LiPo (9.9V)`, and `DriveSlewLimiter` now uses a fast `50 ms` brake ramp (keeping `200 ms` accel/reversal protection for motor drivers).
5. **Fixed `isFar` Far-Strip Detection Mapping** (`packages/tennisbot_core/lib/src/brain_bridge.dart`: `0` near / `2` far cluster matching `core/include/tennisbot/world_map.hpp`).
6. **Hardened Swift Vision Against Horizon Clutter & Floor Shadows** (`app_flutter/ios/Runner/TennisBotVisionManager.swift`): flipped `detectCourtLines` scan to **bottom-to-top** (nearest crisp court lines first) and required chroma or texture shift on `isDarkWindscreen` so flat tree/building shadows on court acrylic don't hallucinate fake fence walls.

---

## 2. Five Urgent Day-1 Physical Fixes Requested for Hardware (Before First Print/Build)

Our Hardware/Mechanical audit surfaced 5 real physical blockers in the current `v5.1 Rev X+` CAD/spec that would bite us on Day-1 assembly or court testing:

1. **CAD / STL Drift vs. Spec (`cad/v10_v51_curvestrap.scad`):**
   - `stl_mast_portal_hinge_base()` and `stl_mast_neck_arm()` still contain old `2020` extrusion flat-tongue geometry and Rev S5 steel tie-strap slots instead of `Ø12 mm` round sockets, and `roller_at_origin()` + `hardware_v10_low.json` still specify `6×` flap wheels vs `4×` in `working.md`. Please sync all printable STLs to match the active spec before slicing.
2. **Replace Cross-Drilled M3 Pins in Pultruded Carbon Tube:**
   - Unidirectional pultruded `Ø12 mm` carbon has very low hoop strength; transverse cross-drilled M3 pins act as split initiators under a single 65 mph stray tennis ball strike (`~1.7 N·s` impulse on a `220 mm` lever). Please switch to a **bonded aluminum end-sleeve / split compression collet + keyed D-collar** (or roll-wrapped 3K woven carbon tube) for `<= ±1°` anti-yaw lock with zero splitting risk.
3. **Seal the Open-Top `AS5600` Wing-Hinge Sensor Pockets:**
   - `stl_rev_r_wing_hinge_sensor()` currently leaves the `24×24 mm` `GY-AS5600` pockets open on top right behind the wet-ball roller. Morning dew, clay dust, or wet ball spray can short `Wire1` — taking out **both wing sensors AND both `VL53L1X` ToFs at once**. Please add snap-on/screw-on rain covers + bottom drip slot (and conformal-coat note for BOM).
4. **Enlarge / Re-Layout the Electronics Box + Latch the 6° Tilted Basket:**
   - `stl_estop_electronics_box()` (`70×58×56 mm` interior minus ~30 mm for the `Ø22 mm` mushroom E-stop body) cannot physically fit ESP32 + motor drivers + 5V buck + INA219 + BNO085 + PCA9546A + 15A fuse + 18 AWG wiring cleanly without pinched wires, I2C EMI, or driver overheating.
   - Please also add a **positive hold-down latch/clip** for the `6.0°` tilted basket so instant emergency braking from `1.10 m/s` cannot bounce `~2 kg` of balls + basket off the front riser wedges.
5. **Specify `12.8V` LiFePO4 BMS Continuous/Peak Rating `>= 10–15 A`:**
   - Simultaneous wet-ball intake spike (`~3.7 A`) + drive turn/stall (`~6 A`) can nuisance-trip generic `3–5 A` BMS packs. Please lock `>= 10 A` continuous / `>= 15 A` peak BMS into the BOM (still with over-discharge cutoff `<= 10.0V`).

---

## 3. Founder's New Approved Upgrade Target (`Rev Y` / Gen 1.5): Quiet Brushless Motors + 75-Ball Hopper!

The Founder explicitly decided on the next product milestone:
> **"Day 1 [fixes] + quiet motor + 75 ball"**

Please design the **`Rev Y` (Gen 1.5)** mechanical & electrical proposal around these two flagship upgrades while keeping our iconic `OP-COURT 01` look, easy trunk portability, and clean court-vision geometry:

### Upgrade A — Quiet Brushless Drive + Acoustic Damping (Target: `<48–50 dB` Club-Friendly)
- **Why:** Three brushed JGB37-520 spur gearmotors bolted to a thin Dibond sounding board + rattling wire handles will hit `~68–75 dB` on court — loud enough to get banned at quiet tennis clubs.
- **Target:**
  - Switch drive motors to **whisper-quiet brushless motors** (e.g., compact brushless hub motors, FOC brushless outrunners/gearmotors, or quiet belt/planetary BLDC drive) with **true quadrature (A/B) or integrated magnetic encoders** (which ALSO eliminates single-phase Hall rollback sign errors!).
  - Quiet down the intake drive + add thin silicone/rubber isolation mounts on the deck and soft clips/bumpers on the basket wire handles so nothing rattles while driving.
  - Keep cruise speed `>= 1.10 m/s` (ideally up to `1.4–1.6 m/s` on open court!).
  - Please specify the exact **motor controller interface** (PWM/DIR, RC ESC, UART/SimpleFOC, etc.), **wheel diameter**, **track width**, and **encoder ticks/rev** so Software can update `firmware/` cleanly.

### Upgrade B — 75-Ball Autonomous Hopper (`70–75` Real Balls)
- **Why:** Solo serve practice and coaching drills typically run `60–75` balls; emptying at `34` balls breaks practice flow.
- **Target:**
  - Design a clean **`70–75` real autonomous ball hopper** that still lifts out easily (preserving the convenient standing feeding-hopper workflow if possible!) and folds/stows cleanly in a car trunk.
  - Hardware is free to choose the highest-reliability architecture now that we're upgrading the drivetrain:
    - **Option 1:** Compact **top-drop dual-pinch / soft-belt elevator** dropping over a solid rim into a **zero-hole 75-ball collapsible/open-slat hopper** (kills the front hole + gravity flap completely!).
    - **Option 2:** Longer/taller rear-tilted `75-ball` open-slat Ballport hopper with positive anti-spill entry and rubber-damped handle locks.
  - Keep the forward camera view (and `0.00 mm` unobstructed court-line/ball view) clean — if the camera mount height/tilt changes at all for `Rev Y`, just report the exact new `[X, Y, Z]` lens coords + tilt angle and Software will update `CameraPose` and `sync_spec.py` in minutes!

---

## 4. Software Readiness for `Rev Y`
As soon as Hardware posts the `Rev Y` proposal (quiet brushless motor/controller interface + encoder spec + 75-ball geometry & updated `hardware_v10_low.json` / `Rev Y` profile), Software will immediately wire:
- True quadrature/magnetic encoder decoding (`firmware/include/tennisbot_v9_hw.h` + `main.cpp`)
- Brushless driver output + smooth FOC/PWM velocity control
- `basket_capacity = 75` across firmware, C++17 brain, Dart core, and Flutter app
- Updated `CameraPose` / kinematics / deceleration tuning if chassis mass/length shifts.

Let's build something whisper-quiet that swallows a full 75-ball practice bucket effortlessly!
