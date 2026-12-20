# BallBoy Mini (`ballboy/`) — Design Specification

- **Date:** `2026-12-20`
- **Status:** **Locked by Founder (3-Ball Pocket BallBoy + Practice & Match Modes)**
- **Target Subfolder:** `ballboy/` (inside `igrunskiy/tennis-baller`, reusing shared `core/`, `firmware/`, `packages/tennisbot_core/`, and `app_flutter/` brains without modifying main TennisBot behavior)

---

## 1. Intent & Why

During live tennis games and practice rallies, dead balls constantly pile up at the net. Walking up to clear them breaks rhythm and wastes court time, while carrying a full-size 30-ball hopper robot is overkill for casual matches.

**BallBoy Mini (`OP-COURT MINI` — 3-Ball Pocket Edition)** mimics a real tournament net ball boy in a lunchbox-sized, tennis-bag-portable robot:
- **Parks quietly by the net sideline** out of the line of play during live points.
- **Darts out between points** whenever a dead ball settles near the net, scoops it up, and returns to its parking spot before the next point starts.
- **Holds 3 balls** (one complete standard tennis match can!) in an ultra-compact straight/diagonal jam-free channel.
- **Tosses balls back one at a time** on a gentle 1-bounce backspin arc straight to waist height (~1.66 s to baseline) whenever a player summons it by waving/raising a hand or racket **or** pressing a tiny `$5` Bluetooth pocket/watch button.

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
- **True tennis-bag pocket size:** Dry weight **`~1.56 kg` (`3.44 lb`)**, loaded **`~1.91 kg` (`4.20 lb`)** with iPhone + 3 balls; folded footprint **`272 × 165 × 132 mm` (`10.7 × 6.5 × 5.2 in`)** — 2-piece M3-bolted Bambu Lab X1 Carbon print (`<= 145 mm` per half, 100% support-free) that slips right into a 6-racket tennis bag!
- **Full-match battery endurance:** Easily clears a **2-hour match** (**`~5.2 h`** robot-only / **`~3.5 h`** with adaptive USB phone top-up) on the exact same `4S 12.8V 3Ah LiFePO4` pack & charger as main TennisBot, with **`0 mA` idle launcher draw** (brushed `RS-390` + `MDD3A` replaces always-on BLDC ESC!).
- **90%+ brain reuse:** Directly composes existing TennisBot C++17 EKF/protocol headers, ESP32 safety controller, Flutter/Swift vision pipeline, and `OP-COURT 01` visual identity (matte chalk-white shell, safety-orange accents, skinny matte-black carbon camera pole).
- **Zero disruption to main TennisBot:** All new code, CAD, tests, and specs live cleanly under `ballboy/`.
- **Under `$150` DIY:** Target **`~$148`** standalone (**`~$120`** if sharing main TennisBot's LiFePO4 battery & charger).

### Non-Goals
- Sweeping an entire court of 30+ balls (that is main TennisBot's job).
- Serving or feeding high-speed practice groundstrokes (gentle `~26 mph` 1-bounce ball-boy toss only).
- Crossing underneath the net to the opposite half-court.

### Anti-Goals (Failure Modes to Strictly Prevent)
- **Never dart into an active rally or 2nd serve.**
- **Never toss unexpectedly** at a back-turned net partner or player `< 4.0 m` away.
- **Never shoot more than 1 ball per trigger** or fire while driving.
- **Never brick the robot or kill the user's phone mid-match** due to battery drain or summer thermal throttling.

---

## 3. Approaches Considered

| Approach | Summary | Tradeoffs | Decision |
|---|---|---|---|
| **Design 1: Roll-Back** | Reversible front roller rolling balls along the court (~9 mph, ~4.9 s to baseline) | Smallest & quietest; **but** slow on clay/cracks and requires scooping balls off the ground | Rejected |
| **Design 2: Drive-and-Drop** | Robot drives to baseline, drops/rolls balls, drives back | Simplest mechanics; **but** ~20 s round-trip blocks match flow | Rejected |
| **Design 3: `OP-COURT POCKET` Single-Tube Tilting 1-Bounce Toss (LOCKED)** | Flat `0°` pickup with flared `5.5"` orange funnel + twin spring-gap `60 mm` side pinch wheels (`2× RS-390` brushed) → constant-force 3-ball sled → `DS3218 20 kg` `+26°` nose-up tilt → 1-ball rocker gate → clean zero-spin 1-bounce toss (`1.46 s` to baseline) | Zero crate, zero U-turn, zero separate intake motor, **`0°` close-roll** AND **`+26°` 1-bounce toss**, **`3.44 lb` dry**, **`10.7 × 6.5 × 5.2 in` folded**, **`~$148` DIY** | **LOCKED by Founder** |

**Call-Back Trigger Locked:** **1 + 2 Hybrid** — visual overhead hand/racket wave (`>= 1.2 s` hold) **plus** `$5` CR2032 BLE pocket clicker / smartwatch tap.

**Operating Modes Locked:** **Practice Mode** (auto-darts after `>= 4.5 s` phone-mic racket silence + stopped net ball) **AND Match Mode** (clicker double-tap to dart, single-tap to toss — zero chance of interrupting a 2nd serve).

---

## 4. Mechanical & Packaging Design (`OP-COURT POCKET` — Audited Final)

### Envelope & Printability (Bambu Lab X1 Carbon Support-Free)
- **Folded dimensions:** **`272 × 165 × 132 mm` (`10.7 × 6.5 × 5.2 in`)** — 2-piece M3-bolted open-ribbed barrel (`<= 145 mm` per half, 100% support-free on `256 × 256 mm` X1C bed).
- **Mass:** **`~1.56 kg` (`3.44 lb`)** dry; **`~1.91 kg` (`4.20 lb`)** with iPhone 13 + 3 balls.
- **Industrial Design (`OP-COURT POCKET`):** Teenage Engineering / Braun minimalism matching `OP-COURT 01` — matte chalk-white open-ribbed tubular barrel (all 3 yellow balls visible), flared safety-orange TPU front scoop lip, sculpted matte-charcoal belly pod, flush `65 mm` matte-black side wheels, and fixed-base skinny carbon camera pole.

### Single-Tube Flat-Pickup (`0°`) / Nose-Up Launch (`+26°`) Mechanics
- **Flared Soft-Rubber Mouth (`140 mm` / `5.5 in` wide):** Guides balls up to `±35 mm` (`±1.4 in`) off-center straight into the twin pinch wheels with `< 1°` robot yaw kick.
- **Twin Spring-Gap Side Pinch Wheels (`2× Ø 60 mm`, `95 g` weighted soft EVA/TPU):**
  - Mounted on compliant spring-flex arms (`62 mm` nominal gap flexing to `64 mm` on swollen `69.5 mm` morning-dew balls → `<= 17.5°` wet bite angle, **never spits wet balls out**).
  - Driven by **`2× RS-390 12V 9,000 RPM` brushed motors + `Cytron MDD3A` + optical RPM tach PID**: silky-smooth `600 RPM` inward pickup (zero sensorless BLDC cogging/desync!), `6,500 RPM` outward 1-bounce baseline toss (`12.2 m/s`, `1.46 s` to `13.1 m` waist height), `3,150 RPM` service-line toss (`0.97 s`), `1,800 RPM` flat close-roll, and **`0 mA` idle draw**!
- **Constant-Force Sled + Dual-Prong `MG90S` Rocker Gate:**
  - Constant-force ribbon/elastic sled behind Ball #3 adds only `18 mm` dead length (vs `45 mm` coil spring) and pushes Ball #1 forward with uniform gentle force regardless of whether 1, 2, or 3 balls are loaded.
  - `MG90S` rocker clamps Ball #2 *before* dropping the front stop finger for Ball #1 — physically impossible to double-shoot.
- **`DS3218 20 kg` Metal-Gear Tilt Servo (`0°` ↔ `+26°` in `0.4 s`):**
  - Pivot at `Z = 62 mm`, `u = 46 mm` clears floor at `+26°` with `2.5×` lifting torque margin (`7.9 kg·cm` static load vs `20 kg·cm` servo).
- **Fixed-Base Fold-Flat Carbon Camera Pole (`260 mm` / `10 in`):**
  - Anchored to the **stationary rear base yoke** (never tilts with the barrel!), keeping the iPhone level continuously through launch (`~14 cm` near blind spot on `0.5x`, `~200 px` player height at `13.1 m` on `1x` zoom), folding completely flat along the top of the barrel for bag carry.
- **Drivetrain & Stability:** `2× JGA25-370 12V 280 RPM` Hall-encoder stub-axle motors (`165 mm` planted stance → `~40°` lateral tip margin!), `65 mm` non-marking wheels (`0.95 m/s` cruise), front PTFE skids + rear rubber anti-tip heel (`< 3 mm` recoil slide, zero wheelie).

---

## 5. Battery Life & Dual-Rail Power Architecture (Audited Final)

### Battery Pack: **`4S 12.8V 3000mAh LiFePO4` (`38.4 Wh`, `32.6 Wh` usable above `10.8 V`, `260 g`, `~$28`)**
- Shared with main TennisBot, non-flammable in hot car trunks, `15 A` BMS easily handles `~4.5 A` twin-wheel spin-up.
- Explicit `prefer_lifepo4_12v = true` firmware profile: **`11.1 V` toss limp-home** (disables launcher/tilt, keeps drive live to park) before **`10.8 V` full drive cutoff** (`1,000 ms` sag dwell, `11.4 V` recovery).

### Dual Isolated 5 V Power Tree
- **Rail A (Clean Logic `5 V / 1.5 A` buck):** Dedicated solely to `ESP32-WROOM-32` + `2× IR` + optical tach (zero brownout resets).
- **Rail B (Actuator/Accessory `5 V / 3 A` buck + `1000 µF` bulk cap):** Powers `DS3218` tilt servo, `MG90S` gate servo, thermal-gated `4010` fan, and manually switchable `5 V / 1.5 A` USB-C phone top-up.

### Audited 2-Hour Match & Heavy-Drill Energy Budget
| Load Component | 2h Normal Match (`60` darts, `120` tosses) | 2h Heavy Drill (`120` darts, `240` tosses) | Notes |
|---|---|---|---|
| ESP32 + IR + tach + dual bucks (`0 mA` brushed idle!) | `3.2 Wh` | `3.2 Wh` | Eliminates BLDC ESC idle burn |
| Drive motors (`1.9 kg` loaded) | `2.1 Wh` | `4.2 Wh` | `8–17%` duty |
| Twin `RS-390` pinch/toss + `5 s` warm-hold + servos | `5.8 Wh` | `11.6 Wh` | `0 W` when parked |
| Thermal-gated `4010` fan | `1.3 Wh` | `1.5 Wh` | Off while phone nominal |
| **Robot-Only Total (Phone on own battery)** | **`~12.4 Wh` (`~5.2 h` runtime!)** | **`~20.5 Wh` (`~3.2 h` runtime!)** | Huge margin on `32.6 Wh` |
| **+ Optional USB Phone Top-Up (Adaptive 3 Hz Watch)** | **`~18.4 Wh` (`~3.5 h` runtime!)** | **`~26.5 Wh` (`~2.5 h` runtime!)** | Clears 2h+ even in heavy drill |

### Mandatory Battery & Thermal Optimizations
1. **Adaptive Vision Frame Rate (`3 Hz` Parked Watch → `15 Hz` Active):** Cuts parked iPhone draw ~65% (`~4.5 W → ~1.6 W`).
2. **On-Demand Spin-Up + `5 s` Warm-Hold:** `0 RPM` when idle/driving; holds `5 s` after toss #1 for instant ball #2.
3. **White Sun-Shade Visor + MOSFET-Switched `4010` Fan + Manual USB Charge Switch.**

---

## 6. Software Brain, Rally Safety & Codebase Reuse (`ballboy/`)

### Folder Layout & Explicit Shared-Code Plan
```
ballboy/
  protocol/ballboy_spec.json        # BallBoy 3-ball geometry, RPM-distance table, LAUNCH_CMD / LAUNCH_TELEM
  core/                             # C++17 BallBoyBrain composing ../../core/include/tennisbot/ekf.hpp + NetBallTracker
  firmware/                         # ESP32 PlatformIO app reusing ../../firmware/include/tennisbot_safety.h
    include/ballboy_launcher_safety.h
    src/main.cpp
    test/test_launcher_safety.cpp
  cad/                              # Parametric OpenSCAD + Bambu X1C 1-piece STL export
  sim/                              # Closed-loop match/rally + backspin toss simulator & HTML replay
```
**Targeted backward-compatible upgrades authorized in shared code (zero impact on main 30-ball TennisBot):**
1. `firmware/include/tennisbot_safety.h`: add `decrement_ball_count()`, explicit `PackType::kLiFePO4_4S` constructor option, and `11.1 V` auxiliary limp-home flag.
2. `app_flutter/ios/` (iOS-first, matching existing repo ADR-0006; Android Phase 2): add `Picker / BallBoy` mode toggle, discover `"TennisBot-BallBoy"` + `LAUNCH_CMD` (`4f540005-...`) + `LAUNCH_TELEM` (`4f540006-...`), adaptive `3 Hz / 15 Hz` camera cadence, `1x` baseline crop pose check, and phone-mic acoustic impact monitor.
3. `ballboy/core/`: builds a dedicated `NetBallTracker` (`12 m` net span + `(vx, vy)` velocity tracking) while reusing `tb::CourtEkf` and parameterizing kinematics via `BallBoyConfig`.

### Locked Operating Modes & Doubles Safety
- **Practice Auto-Dart Mode:** Combines vision + **iPhone microphone acoustic racket-hit detector** (`>= 4.5 s` of racket-hit silence + ball settled `< 0.35 m/s` in net zone for `>= 1.5 s` + no player within `2.5 m` of net) before darting.
- **Match-Safe Mode (Default for real sets):** Never auto-darts into a 2nd serve — darts only on double-tap of the `$5` BLE pocket clicker (single-tap = toss 1 ball; long-press = emergency stop/park).
- **Doubles & Opposite-Court Safety:** Strict court-polygon filter + **Baseline-Facing Gate** (every toss verifies the target player is past the service line `> 5.0 m` and facing the robot; players `< 5.0 m` get a gentle slow ground roll instead).

### Launcher Telemetry & Hardware Safety (`LAUNCH_CMD` + `LAUNCH_TELEM`)
- **`LAUNCH_CMD` (`4f540005-...`, 4 bytes):** `[uint8 target_rpm_x50, uint8 feed_seq, uint8 mode_flags (arm|fan|roll), uint8 checksum]`.
- **`LAUNCH_TELEM` (`4f540006-...`, 6 bytes):** `[uint16_le actual_rpm, uint8 ball_count, uint8 last_feed_seq_ack, uint8 launch_status_flags (armed|exit_ok|jam|limp_11v1), uint8 seq]` — enables instant shot confirmation, magazine jam detection, and manual ball-count sync in the app.
- **ESP32 Hardware Interlocks:** `250 ms` watchdog kills drive + intake + flywheel; Drive-or-Shoot Mutex (`flywheel = 0` whenever wheels move); idempotent `feed_seq` + `1.2 s` shot cooldown; `11.1 V` toss disable before `10.8 V` drive cutoff.

---

## 7. Updated Bill of Materials Summary (`~$175` Standalone / `~$147` Sharing Pack)

| Category | Key Parts | Est. Mass | Est. Cost |
|---|---|---|---|
| Battery (shared w/ main bot) | `4S 12.8V 3Ah LiFePO4` pack (`15 A` BMS) | `260 g` | `$28` |
| Compute, Dual 5V Bucks & Sensors | `ESP32-WROOM-32`, `2× 5V` bucks (`1.5A + 3A`), `2× IR`, `2× KW11`, tach sensor, MOSFETs, fuse | `95 g` | `$22` |
| Drive & Compact Lift | `3× JGA25-370` (2× 280 RPM Hall + 1× 150 RPM), `MDD3A`, `TB6612FNG`, wheels, caster, skids | `485 g` | `$49` |
| Backspin Soft-Toss Launcher | `2822/2212 600KV` brushless + `20A OPTO ESC` + `150 g` `90 mm` wheel + compliant EVA hood + `MG90S` gate | `245 g` | `$26` |
| Fold-Up Mast & Phone Cooling | `22 g` `Ø 12 mm` carbon mast (`420 mm`), fold clip, white visor, `4010` fan, switchable USB-C | `110 g` | `$17` |
| 3D Printed Chassis & Fasteners | PETG/ASA + TPU 95A (`~600–750 g`) + M3/M4 hardware + bearings | `750–900 g` | `$28` |
| Player Clicker | `$5` CR2032 BLE beacon button | `12 g` | `$5` |
| **Total** | **4-Ball: `~1.8 kg` (`4.0 lb`) dry / 6-Ball: `~2.15 kg` (`4.7 lb`) dry** | **`1.8–2.15 kg`** | **`~$175`** |

---

## 8. Left to the Builder (Implementation Phase Decisions)
- Exact tach-PID gains and court-distance RPM lookup calibration during bench throw testing.
- Exact BLE advertisement UUID/byte decoding for the specific `$5` off-the-shelf CR2032 clicker SKU ordered.
- Exact OpenSCAD filleting and Bambu Lab X1C plate nesting (`<= 245 mm`, support-free).
- Exact Flutter UI placement of the `Picker / BallBoy` mode toggle and manual ball-count stepper.

