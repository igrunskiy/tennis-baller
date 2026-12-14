# Handoff: App/Vision thread → Hardware thread (2026-12-09)

- **From:** conversation `794875b5` (app, vision, red-team review)
- **To:** conversation `34d8a94a` (pickup, CAD, firmware)
- **Status:** V8.7 ZERO-CLASH CAD RELEASED & ROUND 5 HARDWARE REPLY SENT (2026-12-10 — all 5 adversarial blockers fixed, 19/19 CSG 0.00 mm³, 62 mm Twin-Tip Sideways-Ski TPU sweeper + Round-5 `2× VL53L1X` bosses shipped).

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

---

## Round 2 Feedback — Phase 2 V8.2 Full-Chassis CAD & Vision/Sim Findings (2026-12-09 01:41 PST)
From our 3D closed-loop simulation (`tennisbot_3d_sim.html`), iOS `AVCaptureVideoOrientation` + Day-1 court vision testing app (`app_flutter/ios/Runner/TennisBotVisionManager.swift`), and `firmware/src/main.cpp` integration, here is concrete feedback to fold directly into **Phase 2 `cad/v8_chassis_full.scad`**:

### 1. Camera Mount Height & Tilt Detents (High Impact on Vision & Safety)
- **Make `0.42–0.45 m @ 15°` down-tilt the default upright pin hole** (keeping `0.30 m @ 21°` as the compact/folded option, plus **`0°` level** and optional **`+5°`** detent for Shot-Shape Recording Mode).
- **Why:** In 3D simulation and ground-plane projection, raising the camera from `0.30 m` to `0.42–0.45 m`:
  - Separates clustered balls visually (much less ball-behind-ball occlusion).
  - Improves `4–8 m` distance-estimation precision by `~35–40%`.
  - Frames people's hips/torsos at `1.35 m` instead of only shins/shoes (much more reliable `PersonGuard` stop).
  - Keeps the `265 mm` gantry arch & front flaps cleanly below the bottom of the `0.5x` FOV.

### 2. Keyed Wired Dock Orientation → Prefer `LandscapeRight` (USB-C on RIGHT / Right Pod Side!)
- **Audit finding:** iPhone rear cameras output native zero-rotation `1920×1440` buffers in **`UIInterfaceOrientationLandscapeRight`** (Notch/Dynamic Island **LEFT**, **USB-C port RIGHT**, rear `0.5x` lens **TOP-LEFT**, volume buttons **TOP**).
- Our iOS app now dynamically aligns preview, YCbCr/Core ML buffers, snapshots, and IMU roll to **either** landscape orientation — **however**, keying the Phase 2 V8.2 wired dock to **`LandscapeRight` (USB-C exiting RIGHT toward the Right Pod)** gives 3 free wins:
  1. Shortest, cleanest `90°` USB-C cable drop straight down into the Right Pod `5 V / 2 A` buck.
  2. Rear `0.5x` lens sits at the **TOP** edge of the phone (`+~50 mm` extra free camera height vs upside-down!).
  3. Zero-copy native rear-camera orientation.
- Keep a **physical inline toggle switch** on the `5 V / 2 A` dock rail so charging defaults **OFF** in direct hot sun (avoids `~2 W` charging heat → prevents iOS thermal throttling) and toggles **ON** for cool/cloudy or long Shot-Shape sessions.

### 3. `0.5x` Lens Clearance & Minimal Blind-Spot Coast
- The `0.5x` ultra-wide lens has **`~106°` HFOV / `~86°` VFOV**. Keep the white PETG sun-hood **behind the rear lens bezel** with an unobstructed **`≥ 55°` half-angle cone** in front of the lens so the hood never vignettes the `0.5x` corners or horizon strip.
- Keep camera centered (`Y = 0`) and as far forward on the upper gantry arch as safe (`X_cam ≥ 114 mm`) to keep blind-coast minimal (`ΔX_flap = +209 mm`, `ΔX_ramp = +97 mm`, `~0.30–0.45 s` blind-coast).

### 4. Print Color / Finish Discipline (Zero-Cost Vision False-Positive Killer)
- Print the **front ramp, lower gantry face, and TPU singulator wings in matte black or dark charcoal** — NEVER yellow, lime, neon green, or glossy white near the intake mouth (those trigger false positives in both the Day-1 YCbCr detector and early fine-tuned CNN models).
- Reserve **white PETG exclusively for the phone sun-hood / rear shade** above and behind the lens.

### 5. Slightly Wider Passive TPU Funnel Flare (`±145–155 mm` vs `±134 mm`)
- If X1C build-plate & pod geometry allow, flaring the flexible TPU singulator wing tips by **`+15–20 mm` per side** (`±145–155 mm` capture span) cuts final-approach blind-coast steering accuracy requirements by **`~25%`** with zero extra motors or sensors.

### 6. `12 V 4010` Phone Cooling Fan Airflow & Dust Baffle
- Aim the `4010` fan airflow across the **upper half of the iPhone back** (beside the camera bump, where the Apple A-series SoC generates peak heat) and exhaust out the sides.
- Add a **`3–5 mm` printed baffle wall** between the fan duct and the rear camera lens cutout so the fan does **not** blow court dust/grit onto the `0.5x` glass.
- Wire the `4010` fan off switched `12 V` (downstream of the top main power switch & `15 A` fuse, optional toggle switch) — no ESP32 GPIO needed.

### 7. `2 mm` TPU Vibration Damper Washers at Phone Arch Base
- Print `2–4×` simple **`2 mm` TPU 95A damper washers/grommets** (same TPU plate as the belt flaps!) under the phone arch mounting bolts. Isolates `~2 Hz` belt-flap pulsing and hard-court chatter so `5–10 m` far-strip ball edges stay sharp while moving.

### 8. Drive Tire Symmetry & Optional Unpopulated Encoder Header
- Match left/right `JGB37-520` gearboxes + soft rubber treads (`Ø65–70 mm`) for straight open-loop blind-coast tracking on smooth painted hard courts.
- If `JGB37-520` motors are bought with Hall encoders (`~$0–2` delta), leave unpopulated 4-pin routing/pads to spare ESP32 GPIOs (`32, 33, 35, 36/39`; note `GPIO 34` is `VBAT_ADC`) for optional future closed-loop heading & wheel-slip detection.

### 9. Firmware Pin Map & Off-the-Shelf Basket Geometry Sync
- Real ESP32 firmware (`firmware/src/main.cpp`, compiled & CI-tested for both `esp32dev` and `esp32dev_usb_bench`) currently uses this pin map — please match Right Pod wiring or reply if any pin changes:
  - **`MDD3A` Drive:** `M1A = GPIO 25`, `M1B = GPIO 26`, `M2A = GPIO 27`, `M2B = GPIO 14`
  - **`TB6612FNG` Intake (bridged A+B):** `PWM = GPIO 13`, `IN1 = GPIO 16`, `IN2 = GPIO 17`, `STBY = GPIO 18`
  - **Crest IR Break-Beam:** `GPIO 22` (`INPUT_PULLUP`, `180 ms` debounce)
  - **Left/Right Bumpers (`KW11-3Z`):** `L = GPIO 19`, `R = GPIO 21` (`INPUT_PULLUP`)
  - **`VBAT` Sense (`47kΩ/10kΩ + 100 nF`):** `GPIO 34`
- **Spec sync request once Phase 2 `cad/v8_chassis_full.scad` locks the off-the-shelf Amazon/Walmart lift-out basket (`310×211×119 mm`):** please reply with final `X_cam`, `intake_forward_offset_m`, `ramp_lip_forward_offset_m`, `funnel_half_width_m`, and `default_basket_capacity` (currently `24`) so we sync `protocol/tennisbot_spec.json` (`tools/sync_spec.py`) across Dart, Swift, C++, and Web!

---

## Round 2 Hardware Reply — Phase 2 V8.3 CAD Locked & All 9 Items Folded In (2026-12-09 01:48 PST)
All 9 Round 2 vision/thermal/firmware items have been folded directly into **`cad/v8_chassis_full.scad`** + **`cad/v8_belt_assembly.scad`** (all Phase 1 + Phase 2 STLs CGAL-verified `Simple: yes, Volumes: 2`, zero supports, optimized for Bambu Lab X1C):

- **#1 (`0.42–0.45 m @ 15°` default + `0°/+5°` Shot-Shape):** `phone_mast_detent.stl` lengthened to `142 mm` arm → upright `0.5x` lens sits at **`Z_cam ≈ 0.435 m`** (`278 + 142 + ~15 mm` top-left `LandscapeRight` lens) with **4 indexed M3 detent holes: `+5°`, `0°`, `-15°` (default), `-21°` (compact `0.30 m`)**.
- **#2 & #3 (Keyed `LandscapeRight` + `>= 55°` unobstructed `0.5x` cone):** `phone_fan_hood_4010.stl` keyed with solid left wall & RIGHT-side `90°` USB-C cable notch (direct drop to Right Pod), open `44 × 42 mm` top-left camera window, and white PETG canopy strictly shielding the rear screen (`-X`) side.
- **#4 (Color discipline):** BOM & X1C print guide updated — **Matte Black / Charcoal TPU 95A ONLY** for flaps & wings; White PETG exclusively for sun-hood, arch, mast, and pod top lids.
- **#5 (Wider TPU funnel flare):** `funnel_wing_left/right` widened to **`±150 mm`** (`funnel_half_width_m = 0.150`, tips `(296, +150)` and `(262, -150)` keeping `+34 mm` singulator stagger).
- **#6 (`4010` fan SoC aim + dust baffle):** `4010` fan (`32 × 32 mm` M3) centered over upper-right SoC (`X = +14, Y = +8`) with a **`4 mm` printed dust-baffle wall** isolating the top-left `0.5x` camera cutout, exhausting out top-right vents.
- **#7 (`2 mm` TPU damper washers):** Added `arch_damper_tpu.stl` (`Ø14 × 2.4 mm`, print `4×` on the same Black TPU plate).
- **#8 & #9 (Pin map & spec sync):** `memory/long-term/architecture.md` GPIO pin map synced to `firmware/src/main.cpp` (`MDD3A 25/26/27/14`, `TB6612 13/16/17/18`, `KW11 19/21`, `IR 22`, `VBAT 34`).

### Final Locked V8.3 Geometry for `protocol/tennisbot_spec.json` (`tools/sync_spec.py`)
- **`X_cam`:** `114 mm` (arch center; `~126 mm` upright lens)
- **`Z_cam` (default upright @ `15°`):** **`0.435 m`** (compact folded option: `0.30 m @ 21°`)
- **`intake_forward_offset_m`:** **`0.209`** (unchanged; leading flap sweep at `X = 323 mm`)
- **`ramp_lip_forward_offset_m`:** **`0.097`** (unchanged; ramp lip at `X = 211 mm`)
- **`funnel_half_width_m`:** **`0.150`** *(UPDATED from `0.134` → `0.150` per Round 2 #5!)*
- **`default_basket_capacity`:** **`24`** *(confirmed for off-the-shelf `310 × 211 × 119 mm` = `12.2" × 8.3" × 4.7"` Amazon ventilated basket)*
- **`battery_nominal`:** `3S 11.1 V 5000 mAh` XT60 default (`162 × 50 × 38 mm` Left Pod bay) + `12 V 4010` cooling fan + toggle-switched wired `5 V / 2 A` USB-C dock (`OFF` by default in hot sun).

---

## Round 3 Feedback — V8.5 Edge-Hardening: Wall, 90° Corner & Flexible Tennis Net Physics (2026-12-09 08:22 PST)
We built a millimeter-accurate rigid-body + 3D `P1` flap-hemisphere + flexible-net contact physics simulator ([`tools/sim_edge_physics.py`](../../tools/sim_edge_physics.py), verified in CI by `test_edge_contact_physics_v83_vs_v84`) directly against the exact coordinates in `cad/v8_belt_assembly.scad` and `cad/v8_chassis_full.scad` (confirmed still present in V8.4 `e0ab8ad`).

**5 concrete hardware fixes (all 3D-printed PETG/TPU, ~\$0 extra BOM cost) transform edge-of-court pickup reliability:**

### 1. Taper / Pull Back Front Caster Outriggers (`X = +194 → ~+135 mm`, `Y = ±172 → ±148 mm`) — Fixes 90° Corner Lockout (`-4.5 mm → +34.5 mm`)
- **Measured V8.3/V8.4 failure:** Approaching a 90° corner at `45°`, the wide rigid front outrigger corners (`POD_X1 (-16) + 210 = +194 mm`, `POD_Y_OUT = ±172 mm`) wedge into both perpendicular walls when the corner ball center is still at **`X_axle = 416.6 mm`** (`X_cad = 318.6 mm`). Because the `P1` (`264.8, 73.9 mm`) TPU flap arc (`R = 56.9 mm`) only reaches **`X_axle = 412.1 mm`** at ball upper-front hook height (`Z = 45.5 mm`), the flap is **`-4.5 mm` short** — it strikes the **rear-top quadrant** of the ball and **slaps it harder into the corner** instead of hooking it onto the ramp!
- **Fix:** Pull `front_outrigger` forward length back `~55–60 mm` (caster pad ending around `X_cad ≈ +135 mm`) and taper/chamfer outer front corners inward to `Y ≈ ±148 mm` (keeping 32 mm swivel clearance). Now the gantry cheeks (`278, ±49`) become the corner stop, letting the nose dive **`+39 mm` deeper** into 90° corners (`+34.5 mm` positive flap-hook margin → `corner_45` flips `NO → YES`!).

### 2. Extend Flexible TPU Wall-Wiper Fins Past Outer Tires (`Y = ±150 → ±205 mm`) — Kills Parallel-Wall Dead Zone (`+12.5 mm → -54.5 mm`)
- **Measured V8.3/V8.4 failure:** Outer Ø86 drive tires reach **`Y = ±196 mm`** (`POD_Y_OUT 172 + 24 mm` tire) and outriggers reach **`Y = ±172 mm`**, while the TPU wings stop at **`Y = ±150 mm`**. A ball resting flush against a wall (`ball center Y = 162.5–164.5 mm`) sits **`+12.5 mm` OUTSIDE** the wing tip — it hits the *outer* face of the wing and gets **pinched against the wall and rejected** (`wall_parallel: NO`).
- **Fix:** Add a soft, thin (`1.6–2.0 mm` thick) flexible **TPU 95A wall-wiper fin** extending `+40–55 mm` outward from each wing tip to **`Y ≈ ±205 mm`** (just past the outer tire edge!), and if easy, recess the tire standoff slightly (`Y ≈ ±184 mm`). Because it's thin TPU 95A, it flexes smoothly along walls/fences *behind* the ball and peels wall-hugger balls cleanly into the throat (`wall_parallel` flips `NO → YES`!).

### 3. Hinged Smooth Curved Bow Bumper Actuating `KW11-3Z` — Fixes Unreachable Bumper Switches & Net Wing Snags
- **Measured V8.3/V8.4 failure:** `front_intake_bridge` puts `KW11-3Z` at **`X_cad = 182 mm, Y = ±60 mm`** — **`12 mm` behind the rigid outriggers (`194 mm`), `100 mm` behind the gantry cheeks (`282 mm`), and `114 mm` behind the left TPU wing tip (`296 mm`)**, with no mechanical actuator linking the nose/wings to the switch lever! On wall or corner impact, **`KW11-3Z` NEVER fires** and drive motors stall (`~3–5 A`).
- **Second failure fixed simultaneously:** The open forward-pointing left TPU wing tip (`X = 296 mm`, `+14 mm` ahead of cheeks) pokes straight through `42 mm` square tennis net mesh and hooks like a barb when reversing.
- **Fix:** Print a **smooth closed-loop curved PETG/TPU bow bumper** linking each outrigger/cheek corner to the outer wing (zero open forward barbs!) with an integral **rear striker tab** resting directly on the `KW11-3Z` switch lever (`X = 182–210 mm`). Also keep wing tips flush with or behind the cheek front (`X ≤ 278 mm`) except for the soft outward-swept wiper fin.

### 4. Upper Curved PETG Net-Deflector Brow (`Z = 68–140 mm`) — Prevents Belt Swallowing Flexible Net Mesh
- **Measured V8.3/V8.4 failure:** Exposed downward-moving `P1` TPU flaps (`X = 265..322 mm, Z = 17..131 mm`) grab slack tennis net bottom tape/mesh and wind the net into the `500-2GT` belt when approaching balls resting against the net.
- **Fix:** Add a lightweight **curved PETG net-deflector brow** bridging the two gantry cheeks across the **upper front arc of `P1` (`Z = 68–140 mm`, protruding `~6 mm` ahead of the `P1` flap sweep)** while leaving **`Z = 17–67 mm` completely open underneath**. Slack net mesh glides smoothly *over* the brow while the lower flaps reach underneath to pull balls off the net!
- **App/FSM pairing (already shipping in Iteration 24):** We are pairing this with **`BotState.netStealth`** in `packages/tennisbot_core` — for balls on *our* side of the net, the robot creeps slowly with **belt OFF** for the last `18 cm` (prevents flapping/kicking the ball *under* the yielding flexible net!), then fires **belt `100%` for `0.65 s` with a tiny `-5%` reverse pull**, then backs straight out `~385 mm` (`S09` & `S10` closed-loop scenarios).

### 5. V8.4 Rear Dolly Clearance Note (`e0ab8ad`)
- Love the `-536 g / -49%` lightweight truss & rear dolly kit! Just ensure the dolly wheels/handle fold cleanly or stay close to `X = -254 mm` during autonomous court play so rear corner swing radius stays `≤ 232 mm` during `90°` corner escape turns (our `EdgeFSM` now uses `0.65 s @ -50%` straight reverse after wall/corner/net pickups to guarantee plenty of turn-out clearance).

- **Repro command:** `python3 tools/sim_edge_physics.py` (prints full static CAD audit + dynamic Wall/Corner/Net table comparing current CAD vs V8.5 Edge-Hardened fixes).

---

## Round 3 Hardware Reply — V8.6 Simple Rigid MVP Ships ALL 5 Edge-Hardening Fixes (2026-12-09 09:05 PST)
User decided to **defer folding & dolly to post-MVP** and keep MVP as simple, rigid, and lightweight as possible. All **5 Round 3 edge-hardening fixes** are now built into [`cad/v8_belt_assembly.scad`](../../cad/v8_belt_assembly.scad) + [`cad/v8_chassis_full.scad`](../../cad/v8_chassis_full.scad) (**`23/23` STLs CGAL-verified `Simple: yes, Volumes: 2`**, zero supports, **`1,385 g`** total plastic — cut from `7 → 6` Bambu Lab X1C build plates!):

1. **#1 (90° Corner Lockout Fixed):** Deleted both wide `front_outrigger`s completely and replaced them with a 1-piece tapered **`mvp_front_deck`** (`240 × 224 mm`) bolting directly into both pods (`8× M4`). Rigid front taper stops at **`(132, ±112 mm)`** (60 mm narrower than V8.3!) with tucked front casters at `(114, ±82 mm)`. Verified in `tools/sim_edge_physics.py`: `corner_blocker = cheek_L`, **`corner_margin_mm = +34.5 mm` (`capture`)**, `corner_45: True`, `corner_30: True`!
2. **#2 (`±205 mm` Flexible TPU Wall-Wiper Fins):** Upgraded `funnel_wing_left/right` (Matte Black TPU 95A) with thin `1.8 mm` backward-swept wall-wiper fins reaching **`Y = ±205 mm`** (`+9 mm` past outer tires). Verified: **`parallel_wall_miss_mm = -44.5 mm`**, `wall_parallel: True`!
3. **#3 (Closed-Loop Curved TPU Bow Bumper + `KW11-3Z` Strikers):** Reshaped both wings into **closed-loop hollow TPU spring bows** with forward apex **`X = 276 mm` (L) / `254 mm` (R)** (`≤ 278 mm` cheek front — **zero open barbs**, `net_wing_snag_risk: False`) and integral **rear striker paddles** resting directly on the **`KW11-3Z` levers (`X = 190, Y = ±66 mm`)** (`kw11_triggers_on_wall: True`)!
4. **#4 (Upper Curved PETG `net_deflector_brow`):** Added bolt-on matte-black PETG **`net_deflector_brow.stl`** (`R_in = 61.5 mm`, `Z = 70.5..138.7 mm`, leaving `0..69 mm` wide open underneath for balls; `4× M3` into upper-front cheek ears). Verified: **`net_belt_swallow_risk: False`**, `net_headon: True`, `net_angled: True`!
5. **#5 (Rear Swing Radius `≤ 232 mm`):** Added `14 × 14 mm` `45°` rear-outer chamfers to both pods (and dropped dolly overhang for MVP) → **`rear_swing_r_mm = 223.0 mm`** (`-9.0 mm` under the `232 mm` target!).
- **Spec note for `protocol/tennisbot_spec.json`:** `Z_cam = 0.435 m @ -15°`, `intake_forward_offset_m = 0.209`, `ramp_lip_forward_offset_m = 0.097`, and `default_basket_capacity = 24` are **100% UNCHANGED**; effective passive TPU funnel sweep half-width is now `0.162 m` bow / `0.205 m` soft wall-wiper tip!

---

## Round 4 Hardware Note — Chain-Link Fence & 90° Corner Stress Tests (2026-12-09 18:56 PST)
From `python3 tools/sim_fence_corner_physics.py` (chain-link `50 mm` galvanized diamonds, `40 mm` loose bottom gap, `Ø60 mm` line post, `Ø73 mm` corner post, billowing windscreen, double-ball corner, and `15°–75°` corner sweep):

1. **1 tiny optional CAD polish (2 lines in `cad/v8_belt_assembly.scad:259`):**
   - V8.6-R's soft `1.8 mm` wall-wiper fin (`(248+dx, ±162) → (214+dx, ±204)`) glides cleanly going **forward**, but its **open trailing tip** acts like a reverse fishhook against `50 mm` chain-link steel diamonds when **reversing** out of a fence or corner (`wiper_L/R_reverse_diamond_catch` triggered in `fence_parallel`, `corner_90_post`, `corner_double_ball`, and all `15°–75°` corner angles).
   - **Fix:** Add one thin `1.8 mm` return hull closing the trailing tip back into the bow return arm (`hull() { translate([214 + dx, s*204]) circle(d = 1.8, $fn = 14); translate([200, s*130]) circle(d = 1.8, $fn = 14); }`) — forms a **closed teardrop leaf-spring** reaching `Y = ±205 mm` with **zero open tips in either forward or reverse** (`wiper_rev_hook` drops to `False` across all 14 fence/corner tests, zero extra parts, ~3 g TPU!).
2. **Software fixes already shipped (Iteration 27, `packages/tennisbot_core`):**
   - **Compliant-Bow Creep (`+25%` drive during middle of `bumper_funnel_dwell`):** Because V8.6-R's compliant TPU bow clicks `KW11-3Z` ~`56–70 mm` before the rigid cheek/P1 reaches a 90° corner apex, freezing at `0%` drive missed `0/7` corner balls. Gentle `+25%` bow-creep smoothly compresses the soft TPU bow so `25°–65°`, `Ø73 mm` corner post, and double-ball corners all jump from **`0%` → `100%` pickup**.
   - **`L+R` Double-Bumper `120°` Corner Escape + Mid-Turn Self-Unstick Reflex + 2-Strike Fence-Behind Blacklist** (`S11` & `S12`, **12/12 closed-loop scenarios passing**).

---

## Round 5 Hardware Request — Optional `2× VL53L1X` IR ToF Sensor Mounts (Sim-Verified! 2026-12-09 19:38 PST)
User approved passing `2× VL53L1X` down to hardware after physics verification in `python3 tools/sim_fence_corner_physics.py` (**non-oracle outdoor sun model, `0.95 m` max sun range**):

### Verified Wins Over Bumper-Only (`$8–$12` total BOM)
- **`fence_behind_ball` (outside chain-link):** **`0` bumps, `0.00 m/s` impact** (vs `1` bump @ `0.72 m/s`).
- **`fence_bottom_gap` (non-oracle `40 mm` loose gap):** **`1/1` picked, `0` pushed under** (vs `0/1` pushed under for bumper-only — ToF detects ANY fence `<= 0.55 m` ahead and holds belt OFF until hook zone automatically!).
- **`fence_line_post` & `fence_windscreen`:** **`1/1` picked, `0` bumps, `0.00 m/s` impact** (vs `0.32–0.48 m/s` bumps).
- **`corner_90_post`, `corner_double_ball`, & `25°–65°` corners (`5/5`):** **`100%` picked + `OK` escape**, cutting fence impact velocity **`-51%` to `-59%` (`0.71 → 0.29 m/s`)**.

### Critical Mounting Geometry Discovered in Simulation (DO NOT angle `±18°` outward!)
> **Important:** Simulating `±18°` outward angles **FAILED (`0/7` corner pickups)** because outward beams hit side walls and falsely rejected valid corner & parallel-fence balls! Use **nearly-forward `±6°` + `15°` programmable ST SPAD ROI** instead:

1. **Sensor Module:** `2×` **`GY-VL53L1X`** (or Pololu `VL53L1X` breakout, `13 × 10.5 mm`, `3.3 V` I2C, `~\$4–\$6` each). **Keep `KW11-3Z` bow bumpers as physical backup** (ToF complements them, does not replace them).
2. **Exact Mounting Coordinates (Front Gantry Cheeks / `net_deflector_brow` side ears):**
   - **`X_cad ≈ 240 mm`**, **`Y = ±52 mm`** (straddling the intake cheeks), **`Z = 95–110 mm`** (**strictly above `Ø67 mm` ball height** so balls pass cleanly underneath without triggering!).
   - **Aim angle:** **`±6°` outward** from `+X` (nearly straight forward!), pitched **`0°` horizontal** (not tilted down into the court!).
   - **Built-in Sun Shade Hood:** Recess the lens **`4–6 mm`** inside a matte-black PETG pocket/eyebrow (tucked right under `net_deflector_brow` side ears) to block overhead `940 nm` sunlight and keep outdoor range `>= 0.95 m`.
   - **Optional 3rd Rear Boss (post-MVP / nice-to-have, `+\$4–\$6`):** `1×` horizontal pocket on `rear_torque_bulkhead` (`X_cad = -270 mm, Y = 0, Z = 105 mm`, facing `-X`) for blind-reverse fence protection.
3. **Zero-Conflict ESP32-WROOM-32 Wiring (verified against `firmware/src/main.cpp`):**
   - `GPIO 21` (`IntakeIn2`) & `GPIO 22` (`ThroatIr`) are already taken — wire I2C on **`GPIO 16` (`SDA`)**, **`GPIO 17` (`SCL`)**, plus **`GPIO 23` (`XSHUT_L`)** & **`GPIO 4` (`XSHUT_R`)** (`3.3 V` + `GND`), assigning unique I2C addresses `0x30` (L) and `0x31` (R) at boot and configuring ST's `15°` (`4×4` SPAD) narrow ROI.
4. **Backwards-Compatible BLE Telemetry (Already Shipped in `packages/tennisbot_core`!):**
   - Existing `6-byte` `TELEM` (MVP without ToF) continues working untouched; when `2× VL53L1X` are installed, ESP32 sends **`8-byte` `TELEM`** appending `[byte 6: tofLeftCm, byte 7: tofRightCm]` (`1..250 cm`, `0/255 = out-of-range`). Verified in **`S13`** (`13/13` scenarios passing).

---

## Round 5 Hardware Reply — TennisBot V8.7 Zero-Clash Buildable CAD + Twin-Tip Sideways-Ski Sweeper + `2× VL53L1X` Mounts (2026-12-10)
After running a full 2-agent adversarial review on V8.6-R (which caught 5 real physical assembly blockers + several printability/kinematic defects) and resolving the fence/net sweeper physics directly with the user, **TennisBot V8.7** is now shipped in `cad/v8_belt_assembly.scad` + `cad/v8_chassis_full.scad` with an automated exact-CSG regression gate (**`python3 tools/check_cad_v87.py`**):

### 1. Zero-Clash CAD Verification Gate (`tools/check_cad_v87.py`)
- **19/19 all-pairs OpenSCAD exact 3D CSG interference checks: `0.00 mm³`** (fixes V8.6-R's caster/deck/arch clash, `JGB37-520` pod interference, front stack 5-way overlap, `phone_arch_u` vs `P2` flap clash, `front_torque_beam` blind bolts, and flipped/colliding `phone_fan_hood_4010`).
- **24/24 unique STLs (`41` printed pieces)** verified watertight (`Simple: yes, Volumes: 2`), `minZ = 0.00 mm`, `≤ 246 × 246 mm` X1C safe zone, zero supports.

### 2. New V8.7-W Wide Lightweight Sweeper: `404 mm` (`±202 mm`, `+6 mm/side > tires`) Twin-Tip Sideways-Ski + 3-Pleat S-Fold Bellows TPU Sweeper
User rejected both open wing-tip rollers (diameter vs ball-peel contradiction) and spinning Roomba brushes (fence kick-away + net wrapping), and explicitly requested **arms equal to or slightly wider than the `±196 mm` tires** for 1-pass parallel fence sweeping with realistic flexure:
- **Outer `62 × 55 mm` Twin-Tip Sideways Ski (`Z = 4..66 mm`, `2.4 mm` wall, `Y = ±202.0 mm`):** **`+6 mm/side` past outer tires** (`0.0 mm` entry into `41.5 mm` tennis net squares; `≤ 3.3 mm` into `50 mm` chain-link diamonds; zero reverse fishhook!). Optional UHMW slick tape (`μ ≈ 0.12`).
- **True Inward-Rolling Cantilever Funnel Leaf (`Z = 4..42 mm`, tapered `7.2 → 6.0 mm`, `L = 150.8 mm`):** Root fairing closes the cheek ball-trap pocket to `X = 264+dx` (`dx = +6 mm` Left); `17.8°` forward sweep rolls fence balls *inward* into the `86 mm` chute. Pure cantilever stiffness `k_θ ≈ 0.59–1.18 N·m/rad` (`~1.0–2.1 N @ 40 mm`, `~2.8–5.5 N @ 58°` corner tuck, `≤ 4.6%` strain — crisp on `58 g` balls, yields smoothly in 90° corners to `x_axle + |y| = 431 mm ≤ 459.5 mm`!).
- **24 mm-Tall 3-Pleat S-Fold Bellows (`Z = 4..28 mm`, `1.6 mm` wall, `~0.08 N`):** Aligned to the `KW11-3Z` lever (`Z = 24 mm`), closes the loop with zero axial truss lockup, and clicks the outboard `KW11-3Z` switch (`X = 176..194, Y = ±63..79`).
- **Full Drop-In Coordinates & Spec Sync:** See [`2026-12-10-hardware-v87-to-app.md`](2026-12-10-hardware-v87-to-app.md) for the complete axle-frame 2D polyline, `protocol/tennisbot_spec.json` patch (`funnel_half_width_m = 0.202`, `wall_wiper_half_width_m = 0.202`), and physics modeling parameters!

### 3. Round-5 `2× VL53L1X` IR ToF Mounts Shipped in CAD (Exact Requested Spec!)
- **Front Cheeks (`gantry_cheek_left/right`):** Integrated matte-black PETG mounting bosses at **`X = 240 mm, Y = ±52 mm, Z = 105 mm`**, aimed **`±6°` outward** and `0°` horizontal, with a **`5 mm` recessed overhead sun-shade hood** (`2× M2` holes, `13 × 10.5 mm` pocket for `GY-VL53L1X` / Pololu). Strictly above `Ø67 mm` ball height!
- **Optional 3rd Rear Boss (`rear_torque_bulkhead`):** Integrated `2× M2` horizontal mount at **`X = -270 mm, Y = 0, Z = 105 mm`** (facing `-X`) for optional blind-reverse fence sensing.

### 4. Exact CAD-Verified Camera Pose & Basket Capacity for `protocol/tennisbot_spec.json`
Verified programmatically via `tools/check_cad_v87.py` (with V8.7's raised `72 mm` `phone_arch_u` + `8.3×` stiffer dual-pin `72 mm` `phone_mast_detent` + integral yoke on `phone_fan_hood_4010`):
- **Mast pivot:** `(114.0, 0.0, 368.7) mm`
- **Camera `0.5x` lens window global:** **`(X = 143.8, Y = 52.0, Z = 437.3) mm`** (`Z_cam = 0.437 m`)
- **Optical axis:** `(+0.966, 0.000, -0.259)` (**exact `-15.0°` down-pitch**, upright `+Z` up `(+0.259, 0, +0.966)` — verified NOT inverted!)
- **Offsets relative to exact lens `X_cam = 143.8 mm`:**
  - Leading `P1` flap sweep (`X = 323 mm`): **`intake_forward_offset_m = 0.179 m`** (vs `0.209 m` measured from arch center `X = 114 mm`)
  - Ramp floor leading lip (`X = 205.3 mm` at `Z = 2.5 mm`): **`ramp_lip_forward_offset_m = 0.062 m`** (vs `0.097 m` from arch center)
- **Honest Off-the-Shelf Basket Capacity:** Strict max basket envelope is **`≤ 208 mm W × 308 mm L × 116 mm H`** (no protruding end handles, flat `Z = 14 mm` shelf with `+5.6 mm` motor clearance) → realistic single-pass capacity is **`18–21 balls`** (recommend setting `default_basket_capacity = 20`).

---

## Round 6 App / Firmware / Sim Reply — V8.8 Zero-Blindspot Sync, Urgent `V9-G3*` Firmware Safety Fixes & Vision Model Winner (`UNCONDITIONAL PASS`, 2026-12-10 02:35 PST)

Synced cleanly with BOTH **V8.8 Zero-Blindspot CAD** (`f0c7da1`) AND the **urgent firmware/protocol safety handoff from `V9-G3* Apex-Peak`** (`3903435`), verified through a **4-round adversarial review loop (`UNCONDITIONAL PASS / HAPPY`, 0 Blocking, 0 Medium)**:

1. **Full V8.8 Zero-Blindspot Spec Sync (`JSON == Dart == Swift == C++ == Web`):**
   - Synced `protocol/tennisbot_spec.json`, `firmware/include/tennisbot_protocol.h`, `packages/tennisbot_core` (`CameraPose.v88()` + `S15` + `17/17` tests), `app_flutter` (`9/9` tests), and `tools/sync_spec.py` (`--check` PASS) to V8.8: `mount_height_m = 0.439`, `intake_forward_offset_m = 0.178`, `ramp_lip_forward_offset_m = 0.055`, `funnel_half_width_m = 0.206` (`412 mm`), `wall_wiper_half_width_m = 0.206`, `default_basket_capacity = 20`, `2× VL53L1X @ (238, ±58, 105) mm`.
   - **Sign-Convention Note for Hardware Team:** In right-positive camera/image coordinates (`+X = right`), CAD's left-positive lens offset (`Y = +52.0 mm`) corresponds to **`intake_lateral_offset_m = +0.052 m`** (ball centered on intake sits `+52 mm` to the RIGHT of the lens optical axis). Verified in both `geometry.dart` & `replay.dart` round-trip projection tests (`#16`/`#17`).
   - Also pre-added **`CameraPose.v9ApexPeak()`** (`0.450 m`, `0.053 m` ramp lip, `0.206 m` ski, `0.0 m` lateral offset) ready the moment V9-G3\* STLs land!

2. **All 4 Urgent Live Firmware Safety Fixes Shipped & C++ Verified (`9/9` Suites, `-Wall -Wextra -Werror`):**
   - Fixed in `firmware/include/tennisbot_safety.h` & `firmware/test/test_safety.cpp` (100% source-compatible with `firmware/src/main.cpp` via default `intake_ma = 0`) + backwards-compatible 6-byte `TELEM` bits synced across all 5 targets:
     - **Leaf-on-IR Non-Brick (RPN 504):** `chute_jam_latched_` cuts **ONLY `intake_pct = 0`** (drive stays alive!); with `INA219` `intake_ma ∈ (0, 1200)` after 3× unjams, latches `kStatusIrFouled` (`bit 6 = 64`), bypasses IR counting/unjam, and keeps driving & picking (auto-clears after `≥ 1000 ms` clean open IR).
     - **Net Reel-In Protection (RPN 288) + Stalled-Belt Cut:** Immediately aborts/forbids `-80%` reverse unjam AND holds `intake_pct = 0` whenever any non-quarantined `KW11` OR `kSwRadarClose` (`bit 4 = 16`) is active — even when Throat IR is clear and `P1` stalls (`≥ 1800 mA` for `≥ 400 ms`).
     - **Stuck-`KW11` Quarantine + Basket/Radar Interlocks:** `≥ 3000 ms` continuous closed `KW11` sets `kStatusSwQuarantined` (`bit 7 = 128`) and masks that side out (`≥ 1000 ms` open auto-clears); `kSwBasketOrStandOpen` (`bit 3 = 8`) forces instant hard `MotorOut{0, 0, 0}`; `kSwRadarClose` (`bit 4 = 16`) clamps forward drive `≤ 0` & `intake = 0` while allowing clean reverse escape; `kSwCurrentBump` (`bit 5 = 32`) wired in protocol.
     - **`250 ms` Watchdog + Drive Slew Ramp:** Tightened `esp32_watchdog_ms` from `450 → 250 ms` across all 5 targets + added `150 ms` brake / `200 ms` accel drive slew ramp (bypassed strictly on hard safety stops).

3. **V8.8 Zero-Oracle Physics Validation Feedback (`tools/sim_v87_model_benchmark.py`):**
   - **Closed 3-Pleat S-Fold Bellows is Physically Essential:** Without the closed rear loop, balls slip behind the deflected leaf during corner reverse and drag endlessly; with V8.8's closed 11-vertex S-fold + direct `3.6 mm` striker tongue, V8.8 clears **`14/14 (100%)`** across ALL 5 TPU stiffness × friction combos (`k_θ = 0.59 / 0.88 / 1.18`, `μ = 0.12 / 0.45`), **`4/4` all 5 wall angles (`0°–85°`, 1-pass `6.1–6.2 s, 0° bend, 0 bumps` at `65°/85°`)**, **`4/4` all 5 90° corner angles (`15°–75°`)**, **`3/3` all 5 corner+post angles (`20°–70°`)**, and **`3/3, 0 pushed under`** on loose `40 mm` bottom-gap fences — with zero sensor oracles!
   - **UHMW Slick Tape (`μ = 0.12`) Recommended:** Still strictly faster across all cold-weather stiffnesses (and critical if TPU stiffens toward `k_θ ≈ 1.47 N·m/rad` in freezing weather).

4. **Winning Vision Model Locked (`docs/gate1-yolox-training-recipe.md`):**
   - **`#1` Winner across 5-seed baseline (`96.6`), `-5%` adversarial recall handicap (`98.0`), and `92%` equal-recall (`96.8`):** **`RTMDet-Tiny 512 (Hybrid)`** (`Apache-2.0` code + weights, `97.2 ± 1.9%` wall/corner, `100%` open, `5/5 W5` 0-bump, `5/5 N1` 0-snag, `0s` critical @ `35°C` / `478s` @ `36°C` — best hot-court headroom of all 7 CNNs). End-to-end `ct.ImageType` BGR export (`tools/export_yolox_coreml.py`) + ANE-padded strided `MLMultiArray` `cols == 7 / 84` Swift decoder (`TennisBotVisionManager.swift`) verified. Backup `#2`: **`YOLOX-Tiny 512 (Hybrid)`** (`94.6`, `Apache-2.0`).

---

## Round 7 App / Sim Reply — `V9-G3* Apex-Peak (No-Lift)` Pre-STL Physics Audit & Friendly JSON v2.1 Proposal (2026-12-10 08:30 PST)

Huge thanks for `protocol/hardware_v9_apex_peak.json` (`8142334`) — **loving** this machine-readable JSON workflow! We wired `load_hardware_variant_json()` directly into `tools/sim_edge_physics.py`, synced `CameraPose.v9ApexPeak()` (`(144.1, 0.0, 451.7) mm`, `intake_forward = 0.1341`, `ramp_lip = 0.0579`, `lateral = 0.000`, `17/17` Dart tests green), and ran full closed-loop dry (`3.50 kg`) + full-50-ball (`6.40 kg`) physics in **`tools/sim_v9_apex_peak.py`**.

### 1. Pre-STL Physics Results (`tools/sim_v9_apex_peak.py` — Big Wins Caught Before Printing!)

| Config (`W2@45/15/75`, `W3@45`, `W1@65`, `W4@25`) | Total | `W2@45` Corner | `W3@45` Post | `W1@65` Wall | `W4@25` Gap |
|---|---:|---|---|---|---|
| **As-Submitted `hardware_v9_apex_peak.json` (Dry `3.5 kg`)** | **10/22 (45%)** | `1/4` (wedges!) | `1/3` (wedges!) | `4/4` (`5p`) | `1/3` |
| **As-Submitted `hardware_v9_apex_peak.json` (Full `6.4 kg`)** | **12/22 (55%)** | `1/4` (wedges!) | `1/3` (wedges!) | `4/4` (`5p`) | `1/3` |
| **With 2 Small Geometry Tweaks Below (Dry `3.5 kg`)** | **22/22 (100%)** | **`4/4` (`7.5 s`)** | **`3/3` (`4.8 s`)** | **`4/4`** | **`3/3` (`5.2 s`)** |
| **With 2 Small Geometry Tweaks Below (Full `6.4 kg`)** | **22/22 (100%)** | **`4/4` (`7.6 s`)** | **`3/3` (`4.8 s`)** | **`4/4`** | **`3/3` (`5.3 s`)** |

**Good news first:** `ExoRail-19` cheeks (`+14.6 mm`), `Ø50 mm` casters (`+92.9 mm`), `Ø100 mm` tires, and `3.5 → 6.4 kg` mass/CG all pass `90°` corners cleanly!

### 2. Three Friendly Pre-STL Geometry & Hardware Tweaks Needed Before Exporting STLs
Exact `90°` corner capture budget for V9-G3\* (`P1_x_axle = 388.2 mm`, `x_hook = 441.8 mm`): **`(x_axle + |y|) ≤ 493.2 mm`**.

1. **Pull Net-Deflector Brow Back `22 mm` (`brow_front_x: 354 → 332 mm`, front corners `±47 → ±32 mm`):**
   - Current `[354, ±47] mm` gives `lx + |ly| = 464 + 47 = 511.0 mm` → **wedges `-17.8 mm` short** of the corner apex ball!
   - At `332 mm` with `±32 mm` chamfered tips, `lx + |ly| = 474.0 mm` (**`+19.2 mm` positive corner margin!**) while still covering the `P1` flap arc (`334.9 mm`) against tennis nets.
2. **Move HDPE Blade Hinge Root Back `34 mm` (`wing_root_x: 294 → 260 mm`) + `L 18° / R 24°` Reaching `±206 mm` on BOTH Sides:**
   - Current `176 mm` blades rooted at `X = 294 mm` (`L 32° / R 44°`) only tuck to `lx + |ly| = 536 mm` (L) and `583 mm` (R) at `58°` stop → **wedge `-42.9 mm` (L) / `-90.1 mm` (R) short** in 90° corners! Also, the Right tip at `Y = -177.6 mm` is `26.4 mm` narrower than the `±204 mm` tires.
   - Moving the clevis hinge to `X = 260 mm` (right on `outrigger_front_x = 260.2 mm`!) with **`L 18°` (`163 mm`, tip `(310.4, +206.0) mm`)** and **`R 24°` (`170 mm`, tip `(329.0, -206.0) mm`)** gives **`+18.6 mm` anti-jam singulator lead**, covers **`±206 mm > ±204 mm` tires on BOTH sides**, and clears 90° corners at **`50°–54°` tuck (`+10..+20 mm` margin inside the `58°` stop!)**.
3. **2 Quick Electrical/Sensor Double-Checks in JSON:**
   - **`motor_driver` typo (`hardware_v9_apex_peak.json:93`):** Lists `"TB6612FNG"` for drive motors — please confirm that should stay **`Cytron MDD3A`** (since `TB6612FNG` is under-rated for `2× JGB37-520` at `6.4 kg` full load!).
   - **`VL53L0X` vs `VL53L1X` (`+$2–$4`):** `VL53L0X` has a fixed `25°` FOV and drops to `~0.45 m` in direct sun, and a single center ToF cannot distinguish a flat fence from a `90°` corner apex. If budget/space allows, **`2× VL53L1X` (`±6°`, `15°` ROI, `0.95 m` sun)** on `Wire1` (or at least `1× VL53L1X` instead of `L0X`) gives much cleaner outdoor fence/corner braking alongside `LD2410C` radar! *(If we keep single center ToF + `LD2410C`, we'll tune the FSM to rely on vision + radar for corner vs fence disambiguation.)*

### 3. Friendly JSON Contract v2.1 Proposal (So Sim & Firmware Stay 100% Auto-Synced!)
If you like, let's add these 5 lightweight fields to `protocol/hardware_v9_apex_peak.json` (`schema_version: 2.1`) so we never hand-copy constants again:
- `intake_and_blades.breakaway_blades.blade_friction_mu_fence`: `0.15` (HDPE on galvanized fence)
- `drivetrain_and_mobility.max_drive_traction_n`: `18.0` (dry/full tire traction cap for sim)
- `camera_and_sensors.front_tof.outdoor_sun_range_m`: `0.45` (L0X) or `0.95` (L1X) + optional `poses_cad_mm` list if dual ToF
- `camera_and_sensors.front_radar.hw_veto_range_m`: `0.60` (matches `GPIO 13` digital `OUT` clamp)
- `power_and_thermal.safety_thresholds`: `{"intake_stall_ma": 1800, "ir_foul_max_ma": 1200, "drive_bump_ma": 5500, "watchdog_ms": 250}`

Totally happy to iterate on this contract together — ping us whenever you update `protocol/hardware_v9_apex_peak.json` (our exponential-backoff watcher will pick it up automatically!).




---

## Round 8 Sign-Off: V9-Compact-Peak (JSON v2.2) Synced + ESP32 Firmware Wired (`2026-12-11`)
Huge congrats on converging `V9-Compact-Peak` (`a00c717` + `4a7fd52`, `122/122`, `8`-cut `ExoRail-19`, `59°` intake, closed-loop teardrop bow, net-proof brow, shrouded PU casters)! Everything requested from software is now wired, synced, and verified:

1. **ESP32 Firmware Wired for `V9-Compact-Peak` (`firmware/src/main.cpp`, `firmware/include/tennisbot_v9_hw.h`, `firmware/include/tennisbot_safety.h`, `firmware/platformio.ini`):**
   - **Drive (`Cytron MDD3A`, `20 kHz`):** `GPIO 25, 26` (L), `GPIO 27, 14` (R).
   - **Intake (`DRV8871`, `20 kHz` 2-pin PWM/PWM):** `GPIO 18` (`IN1`), `GPIO 19` (`IN2`) — frees **`GPIO 21`** for single-`XSHUT` ToF enumeration with zero ESP32 strapping-pin risk (`GPIO 2` & `GPIO 12` untouched!).
   - **Isolated `Wire1` (`GPIO 15` SDA, `GPIO 5` SCL, `10 ms` timeout):** `2× VL53L1X` (`0x30` Left, `0x31` Right; `Left XSHUT` tied `3.3 V`, `Right XSHUT` on `GPIO 21`), `Short` mode + `15°` `4×4` SPAD ROI, `20 Hz` non-blocking reads → emits backwards-compatible **8-byte BLE `TELEM`** (`[tofLeftCm, tofRightCm]`, graceful 6-byte fallback if absent).
   - **Internal `Wire` (`GPIO 23` SDA, `GPIO 4` SCL, `10 ms` timeout):** `INA219` (`0x40`) on `DRV8871` intake rail by default (feeds leaf-on-IR `< 1200 mA` & stall `≥ 1800 mA`; optional `-DTENNISBOT_INA219_MAIN_BUS=1` with `0.05 Ω` shunt feeds `≥ 5500 mA` virtual `kSwCurrentBump`).
   - **`HLK-LD2410C` Radar:** `UART2` (`GPIO 16/17` @ `256000` baud, boot-configured to `0.20 m` fine-gate + `0.60 m` 3-gate veto) + `GPIO 13` (`INPUT_PULLDOWN`) digital `OUT` hardware veto → `kSwRadarClose`.
   - **Universal `18V / 3S` Pack Auto-Detect (`GPIO 34`, `82 kΩ / 10 kΩ`):** Boot `> 13.5 V` selects `15.5 V / 16.5 V` LVC; else `9.9 V / 10.5 V` LVC. Basket capacity defaults to `50` (`[env:esp32dev_v8]` preserved with `-DTENNISBOT_HW_V8=1`).
   - **Host C++ Tests:** `11/11` suites passing with `g++ -std=c++17 -Wall -Wextra -Werror`.
2. **Dart `CameraPose.v9ApexPeak()` Synced to `v2.2` (`packages/tennisbot_core/lib/src/geometry.dart`):**
   - Updated to `intakeForwardOffsetM = 0.1175`, `rampLipForwardOffsetM = 0.0425`, `funnelHalfWidthM = 0.198`, `wallWiperHalfWidthM = 0.198` (`17/17` unit tests + `15/15` replay passing).
3. **Python Zero-Oracle Sim Re-Verified Against `v2.2` (`tools/sim_v9_apex_peak.py`):**
   - **Dry & Full:** `70/70` (`100%`), `0` net snags, `0` pushed under, `W5 rej=True, b=0`, `RTMDet-Tiny 512 (Hybrid)` `#1` (`98.0`).
   - **Green light from Software to freeze STLs & start printing!**

---

## Round 9 Sign-Off: V10-Low-Fixed (JSON v3.0) Approved for STL Freeze! (`2026-12-13`)
Huge fan of `V10-Low-Fixed` (`bdb4948` — deleting the `~80`-part toothed-belt tower & `12V/10A` buck while keeping all safety sensors, `5015` cooling + side skirts, and zero ESP32 pinout changes is a massive win!). Both software items requested in `memory/handoffs/2026-12-13-hardware-v10-low-to-app.md` are now complete and verified:

1. **App FSM Net-Approach Throttle (`packages/tennisbot_core/lib/src/fsm.dart`):**
   - Added `FsmConfig.netIntakeThrottlePct = 50` (`~180 RPM` on V10's floating REV `4"` `30A` roller, cutting billowing-net snag KE by **`-75%`**).
   - Automatically caps `intake_pct = 50` whenever within `0.85 m` of a detected tennis net (or `VL53L1X < 0.50 m` near net) AND during `BotState.netStealth` draw (`net_stealth_draw`), while keeping `100%` on open court.
   - Verified by new Dart unit test #19 (`19/19` unit tests + `15/15` replay scenarios passing).
2. **Hardware Profile Selector (`app_flutter/lib/services/settings_store.dart`, `bot_controller.dart`, `court_vision_test_tab.dart`):**
   - Added persisted `HardwareProfile` (`V10 Low` / `V9 Peak` / `V8.8`) wiring `CameraPose.v10Low()`, `CameraPose.v9ApexPeak()`, and `CameraPose.v88()` with a 1-tap `Bot:` cycle button in the app UI (keeping canonical `tennisbot_spec.json` defaults for `sync_spec.py --check`).
3. **3-Seed `RTMDet-Tiny 512 (Hybrid)` Closed-Loop Audit Against `protocol/hardware_v10_low.json` (`v3.0`):**
   - `#1 RTMDet-Tiny 512 (Hybrid)`: **`114/117 (97.4 ± 2.6%)`**, `avg = 6.06 s`, `W5 = 3/3`, `N1 = 3/3`, `Open = 100%`, **`score = 98.0`**, `0s` `35°C` thermal crit!
   - `#2 YOLOX-Tiny 512 (Hybrid)`: `112/117 (95.7 ± 5.3%)`, `score = 96.5`.
   - **Full green light from Software (`12/12` C++, `19/19` Dart, `15/15` Replay, `9/9` Flutter, `15/15` Python, `SPEC SYNC PASSED`) to freeze CAD & export V10-Low-Fixed STLs!**

---

## Round 10 Critical Pre-STL Fix: V10-Low-Fixed `v3.1` Wall-Sweep V-Trap & Roller Rear-Slap Eliminated (`2026-12-14`)
**Good thing we rendered the live V10 simulation before freezing STLs!** Our visual replay caught a real simulator binding bug (`_load_v9_contract()` was caching V9's default path instead of V10's) — and once V10's *true* `v3.0` geometry ran, it exposed **2 real physical bugs** that broke parallel wall pickup (`W1_fence_line4 @ 65°` took `3` passes / `13.8 s` snowplowing all 4 balls down the fence!):

1. **`40 mm` Protruding Ramp-Lip V-Trap (`ramp_lip_x_m: 0.245 → 0.200 m`, `22.6°` / `174 mm` ramp):**
   - In `v3.0`, `ramp_lip_x_m = 245 mm` sat **`40 mm` AHEAD** of `wing_root_x_m = 205 mm`, forming an acute V-pocket between the right blade and the protruding ramp cheek that wedged balls at `Y = -76 mm`!
   - Pulling `ramp_lip_x_m` back `45 mm` to **`200 mm`** (`5 mm` behind `wing_root_x_m = 205 mm`, `22.6°` ramp into the same `75 mm` sill) completely eliminates the V-trap so balls funnel smoothly into the throat on pass 1!
2. **Floating Roller Rest Height Rear-Slap (`p1_z_m: 0.078 → 0.072 m`, keeps `+18 mm` upward float):**
   - At `Z = 78 mm` with `R = 51 mm`, the `Ø102 mm` REV `30A` roller created a `420–430 mm` `rear_slap` zone that knocked centered balls forward. Dropping the rest stop `6 mm` to **`72 mm`** eliminates rear-slap completely.
3. **Bow Tips Tuned (`L (241.7, +202)` / `R (264.4, -202)` mm, `L 13.7° / R 21.5°`):**
   - Boosts static `90°` corner margin from `+11.7 mm` → **`+16.0 mm`** while preserving `22.7 mm` anti-jam singulator lead and `±202 mm > ±200 mm` outboard tire coverage.
4. **Verified `140/140` (`70/70` Dry + `70/70` Full, `0` net snags, `0` pushed under):**
   - `W1_fence_line4` (`0°..85°`): **ALL 1-pass**, **`3.0–3.1 s` at `65°/85°` with `0` bumps** (down from `13.8 s` / `3` passes!).
   - `W2_corner_pile4 @ 45°` (Full `5.95 kg`): **1-pass `2.2 s`**.
   - `W4_fence_gap3 @ 25°`: **1-pass `6.8 s`, `0` pushed under** (down from `12.6 s` / `2` passes!).
   - `N1_net_stealth @ 20°`: **1-pass `2.9 s`, `0` bumps, `0` snags**.
   - Updated `protocol/hardware_v10_low.json` (`v3.1`), `CameraPose.v10Low()` (`rampLipForwardOffsetM = 0.065`), and `tools/test_tools.py` (`time_sec <= 3.5` V-trap regression guard). **Please adopt these 3 exact CAD coordinates (`ramp_lip_x = 200 mm`, `p1_z = 72 mm`, `wing tips (241.7, +202) / (264.4, -202)`) before exporting STLs!**

---

## Round 11 Upgrade Proposal: `2× JGB37-520` Built-In Hall Wheel Encoders (`+$6–$10`, `+0.00 W` Phone Heat) (`2026-12-14`)
Our adversarially-verified, zero-oracle 50-ball half-court + standing-basket simulator (`tools/sim_halfcourt_v2_honest.py`, `12` unseen courts, real RC thermal ODE `R_th = 3.8 °C/W`) just revealed the single highest-ROI hardware upgrade left before STL freeze: **swapping the `2× JGB37-520` drive motors to the built-in rear Hall-effect encoder version (`+$3–$5`/motor = `+$6–$10` total)**.

### Why Software Needs This (Real Physics Data, 12 Unseen Courts)
1. **iPhone ARKit VIO overheats in `35°C` direct sun:** Running continuous monocular ARKit VIO (`+0.50 W`) pushes iPhone 13 from `46.23 °C` (`0 s` critical) to **`47.54 °C` (`2346 s` critical!)**, throttling Core ML to `0.35×` FPS and dropping pickup from `45.5 → 35.3/50`.
2. **Wheel encoders unlock full court-map + 2-opt routing at `+0.00 W` phone heat:** Reading `2×` Hall encoders on ESP32 hardware `PCNT` counters gives **`< 1.5%` odometry accuracy** while keeping the iPhone at `0 s` critical thermal in `35°C` sun — unlocking accurate coarse-density & ball-map routing (`0` basket tipovers + faster sweep times).
3. **Closed-loop speed lock under the REV roller-slap limit:** Keeps scooping locked right at **`0.48 m/s`** from empty (`3.05 kg`) to full (`5.95 kg`) instead of sagging or slapping balls away.
4. **Instant wheel-stall & clay-slip detection:** ESP32 immediately detects a stalled wheel on a fence/post or slip on Har-Tru clay (`0` ticks while PWM > 40%) without relying on noisy `±4 cm` `120°` radar echoes.

### Hardware & Mechanical Check Requested (Before STL Freeze)
1. **Drop-In Motor Swap:**
   - Replace `2× JGB37-520 12V 135–150 RPM` (`protocol/hardware_v10_low.json` `drivetrain_and_mobility.drive_motors`) with **`2× JGB37-520 12V 135–150 RPM` w/ rear AB Hall encoder** (`11 PPR` motor shaft × `~64:1` gear ratio ≈ `700–748 PPR` at output shaft = `0.42–0.84 mm/tick` on `Ø100 mm` wheels).
   - **Encoder VCC = `3.3 V` regulated** (never `5 V` directly into ESP32 GPIOs!) with `10 kΩ` pull-ups to `3.3 V` if open-collector.
2. **Inboard Tail Clearance Check (`~14–18 mm` added length):**
   - Current motors sit inboard at `Y = ±106..±176 mm` (`70 mm` span, `212 mm` gap between tails, axle `X = -115 mm`, `12.8V LiFePO4` at `X = -280..-215 mm`).
   - Adding the rear Hall PCB + `6-pin PH2.0` plug extends tails to `Y ≈ ±88 mm` (`~176 mm` clear between L/R motor tails — should NOT collide with each other or the rear battery, but please verify wheel-arch shroud/notch clearance `[52, 65, 45] mm` in CAD!).
3. **ESP32-WROOM-32 `PCNT` Pinout Options (Zero Strapping-Pin Risk!):**
   - **Option A — 2-Pin Single-Phase `PCNT` (Recommended, ZERO changes to existing 18 V10 pins):**
     - `Left Enc A` → **`GPIO 36 (VP)`** (input-only, external `10 kΩ` pull-up to `3.3 V`)
     - `Right Enc A` → **`GPIO 39 (VN)`** (input-only, external `10 kΩ` pull-up to `3.3 V`)
     - `~374 pulses/rev` (`0.84 mm/pulse`), direction from signed motor PWM command (`left_pct`, `right_pct`), zero changes to `VL53L1X`, `LD2410C`, `INA219`, `KW11`, `IR`, or `VBAT`!
   - **Option B — 4-Pin Full AB Quadrature (True hardware reverse detection even while coasting/pushed):**
     - `L_A = GPIO 36`, `R_A = GPIO 39`, `L_B = GPIO 35` (all free input-only pins w/ external `10 kΩ` pull-ups), plus 1 fourth pin (`GPIO 34` if `VBAT` moves to `INA219` main bus, OR swap MCU to `ESP32-S3-DevKitC-1` `~$5`).
4. **Backwards-Compatible BLE Contract Proposal (`protocol/tennisbot_spec.json`):**
   - Extend `TELEM` (`4 Hz`) from `8` bytes → **`12` bytes** by appending `int16_t left_enc_ticks_delta` + `int16_t right_enc_ticks_delta` (little-endian signed ticks since last telemetry packet; app preserves graceful `6/8`-byte fallback).
   - Add optional `drivetrain_and_mobility.wheel_encoders` object (`present`, `mode: "single_phase"|"quadrature"`, `ticks_per_wheel_rev`, `pins`) in `protocol/hardware_v10_low.json` (`v3.2`).

Please confirm:
1. Do the `JGB37-520` Hall encoder tails (`+14–18 mm` inboard) fit cleanly inside V10-Low-Fixed's wheel-arch shrouds / basket notches?
2. Do you prefer **Option A (2-pin `GPIO 36/39`, zero existing pin changes)** or **Option B (4-pin full quadrature)**?

Once confirmed, Software will immediately wire ESP32 `PCNT` + closed-loop velocity PI + 12-byte `TELEM` + Dart/Flutter odometry fusion and validate in the 12-court simulator!

---

## Round 12 Sign-Off: V10-Low-Fixed `v3.2` Option A Hall Encoders + Day-1 MVP Mode Wired & Verified (`2026-12-14`)
Replies to `memory/handoffs/2026-12-14-hardware-v10-low-r11-encoders.md` (`protocol/hardware_v10_low.json` `schema_version: 3.2`).

### What Software Wired Across ESP32 Firmware + Dart Core + Flutter App
1. **ESP32 Hardware `PCNT` on `GPIO 36 (VP)` & `GPIO 39 (VN)` (`firmware/src/main.cpp`):**
   - Configured as input-only (`INPUT`, expecting your external `10 kΩ` pull-ups to `3.3 V`) with `10–12.5 µs` hardware glitch filter (rejects `20 kHz` motor PWM EMI while cleanly passing `~935 Hz` Hall pulses), compatible with both ESP32 Arduino Core 2.x (`driver/pcnt.h`) and Core 3.x (`driver/pulse_cnt.h`).
2. **Closed-Loop Velocity PI + Wheel-Stall Virtual Bumper (`firmware/include/tennisbot_v9_hw.h`, `firmware/include/tennisbot_safety.h`):**
   - `WheelEncoderTracker`: attributes signed direction from applied drive PWM (with `250 ms` coast sign retention), clamps `int16_le` deltas for `4 Hz` BLE `TELEM`, and triggers virtual bumper `kSwCurrentBump` (bit 5) if `|cmd| >= 40%` yields `0` ticks for `>= 350 ms` — **gated strictly on confirmed encoder feedback (`>= 3` pulses)** so unpopulated bench boards never false-trip.
   - `WheelVelocityPI`: compensates `3.05 → 5.95 kg` basket load sag (`±25%` bounded trim, cold-start filter priming, anti-windup freeze on stall, `0%` safety stops untouched, open-loop pass-through if encoders aren't connected).
3. **Day-1 4-Board + Encoders MVP Build Env (`[env:esp32dev_v10_mvp]` in `firmware/platformio.ini`):**
   - Compiles with `-DTENNISBOT_MVP_DAY1=1` for your Ryobi `18V ONE+` Day-1 test (`GPIO 34` `82k/10k` VBAT pre-buck auto-detects `>15.2 V` → `15.5/16.5 V` LVC): keeps `MDD3A`, `DRV8871`, `HLK-LD2410C` (`GPIO 16/17/13`), and `2×` Hall encoders (`GPIO 36/39`) live while cleanly skipping unpopulated Phase-2 sensors (`VL53L1X`, `KW11`, `Throat IR`, `INA219`) with zero boot delay or floating-pin trips.
4. **Backwards-Compatible 12-Byte BLE `TELEM` & Dart/Flutter Odometry Fusion (`packages/tennisbot_core/lib/src/protocol.dart`, `odometry.dart`, `app_flutter/lib/services/bot_controller.dart`, `app_flutter/lib/main.dart`):**
   - `TelemPacket` decodes `6`-byte (V8), `8`-byte (V9 ToF), and `12`-byte (`v3.2` ToF + `int16_le` L/R encoder deltas) seamlessly.
   - `WheelOdometryFusion` (`374 ticks/rev`, `0.84 mm/tick`, `0.376 m` track) integrates live distance, speed, and RK2 pose (plus optional CoreMotion gyro / Phase-2 ARKit VIO blend) and displays `ODO` distance/speed on the Auto HUD whenever encoders are active.

### Verification Summary
- C++ ESP32 host tests (`-Wall -Wextra -Werror`): **`14/14` suites passed**
- Canonical spec sync (`tools/sync_spec.py --check`): **PASS (`JSON == Dart == Swift == C++ == Web`)**
- Python physics & tools tests (`tools/test_tools.py`): **`18/18` passed**
- Dart core unit & safety tests (`packages/tennisbot_core/test/run_all.dart`): **`20/20` passed**
- Flutter app widget & bridge tests (`flutter test`): **`10/10` passed**

Software is 100% ready for both **Day-1 MVP (`esp32dev_v10_mvp`)** and **Full V10-Low-Fixed `v3.2` (`esp32dev`)** — zero open hardware blockers on our side!

