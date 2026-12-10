# Working Memory (Short-Term)

- **Last Updated:** 2026-12-10 02:35 PST
- **Last Updated By:** Conversation `16aecaf4-76d1-4b79-b376-2900d7b4fac1` (V8.8 + V9-G3\* Apex-Peak) + `794875b5-bb2b-42a3-8571-e12f8eed8f56` (V8.8 Sync, Urgent Firmware Safety Fixes & 5-Seed Model Hill-Climb — 4-Round Adversarial `UNCONDITIONAL PASS`)

## Active Objective
**Software / Firmware / Sim Hill-Climb COMPLETE (`UNCONDITIONAL PASS` after 4-Round Adversarial Review):**
1. **Synced to Hardware Team's `V8.8 Zero-Blindspot` (`f0c7da1`) + Urgent `V9-G3*` Firmware Safety Fixes (`3903435`):**
   - Full 5-target spec sync (`JSON == Dart == Swift == C++ == Web`): `mount_height_m = 0.439`, `intake_forward_offset_m = 0.178`, `ramp_lip_forward_offset_m = 0.055`, `funnel_half_width_m = 0.206` (`412 mm`), `intake_lateral_offset_m = +0.052` (right-positive camera frame), `default_basket_capacity = 20`, `2× VL53L1X @ (238, ±58, 105) mm`, `esp32_watchdog_ms = 250`, plus backwards-compatible 6-byte `TELEM` bits (`kSwBasketOrStandOpen=8`, `kSwRadarClose=16`, `kSwCurrentBump=32`, `kStatusIrFouled=64`, `kStatusSwQuarantined=128`) and `CameraPose.v9ApexPeak()` preset.
   - **All 4 Urgent `SafetyController` Fixes Shipped & C++ Verified (`9/9` suites, `-Wall -Wextra -Werror`):** Leaf-on-IR never bricks drive (`kStatusIrFouled` + intake-only `chute_jam_latched_`), Net reel-in unjam abort + stalled-motor intake cut on active `KW11`/radar, `3000 ms` stuck-`KW11` quarantine (`1000 ms` auto-clear) + basket/radar interlocks, `250 ms` watchdog + `150/200 ms` drive slew ramp.
2. **Zero-Oracle V8.8 Wall/Corner Physics Hill-Climb (`tools/sim_v87_model_benchmark.py` + `tennisbot_multiball_edge_sim.html`):**
   - **14/14 (100%)** across all 5 TPU stiffness × friction combos (`k_θ = 0.59/0.88/1.18`, `μ = 0.12/0.45`); `W1` `4/4` all 5 angles (`1p, 6.1–6.2 s, 0° bend, 0 bumps` @ `65°/85°`), `W2` `4/4` all 5 corner angles (`15°–75°`), `W3` `3/3` all 5 post angles (`20°–70°`), `W4` `3/3, 0 pushed under` (`25°/45°`), `W5` `5/5` (`0` bumps), `N1` `5/5` (`0` snags vs `YCbCr 1/5`), `O1` `100%`. Interactive HTML visualizer verified 1:1 via 18-case headless Node.js run.
3. **5-Seed 8-Model Vision Benchmark Winner Locked (`docs/gate1-yolox-training-recipe.md`):**
   - **`#1 RTMDet-Tiny 512 (Hybrid)`** (`Apache-2.0` code + weights, `96.6` baseline / `98.0` `-5%` recall handicap / `96.8` equal-recall, `97.2 ± 1.9%` wall/corner, `100%` open, `5/5 W5`, `5/5 N1`, `0s / 478s` `35°C/36°C` critical). End-to-end Core ML `ct.ImageType` BGR export (`tools/export_yolox_coreml.py`) + ANE-padded strided `MLMultiArray` `cols == 7 / 84` Swift decoder (`TennisBotVisionManager.swift`) verified. Backup `#2`: **`YOLOX-Tiny 512 (Hybrid)`** (`94.6`, `Apache-2.0`).
   - Full Round 6 hardware confirmation written to [`memory/handoffs/2026-12-09-app-to-hardware.md`](handoffs/2026-12-09-app-to-hardware.md).

## Current State
- **Red-team key findings (2026-12-09):**
  - At 640 px a ball is ≥8 px only within ~2 m (3.4 px at 5 m), so the effective detection radius is ~2.5 m.
  - The horizon sits at cy≈0.31, not 0.14. Use the IMU horizon and put thresholds in metres.
  - The person trigger at 0.89 m sees only legs.
  - There is no hardware E-stop. Make a latching NC switch on VM mandatory, add a remote stop in the MVP, and add a vision-freshness watchdog (250 ms).
  - Scope FSM tiers by mode. Make BLIND_COAST an FSM state. Fix the net livelock.
  - AGPL YOLO26/YOLOE clash with the App Store. RF-DETR uses grid_sample, has an iPhone ANE FP16 bug (#1692), and needs a 2-graph LiteRT split.
  - Default model: Apache CNN (YOLOX-S/Tiny).
  - The native plugin is 2.5–4.5k LOC, not 650.
  - Electrical issues R11: TB6612 under-rated, divider 100k/33k → 47k/10k, 1 s sag dwell, no `vbat<3V` bench bypass, current sense. These belong to the hardware conversation.
- **App & Simulation Sandbox Requirements & Design v1.0 (`docs/app-requirements-and-design.md`, superseded pending v1.1):**
  - Synthesized by 4-agent team (Product & UX, Vision & ML + 2026 Model Trade-Study, Control FSM & BLE, Simulation Sandbox).
  - Key upgrades over initial scaffold: thin native `packages/tennis_vision` plugin (fixes `0.5x` ultra-wide lock + headless black OLED + zero-copy CoreML ANE / LiteRT GPU), 2026 model benchmark shortlist (**`YOLO26n`** vs **`RF-DETR Nano` Apache-2.0** vs **`YOLOE-26n`** zero-shot), 12-state pure-Dart `BallChaseFsm` + 1-slot BLE conflation + `0.55 s` blind-spot coast, and a 2-layer interactive browser (`dart compile js`) + headless 9-scenario (`S01`–`S09`) & real ONNX model benchmark sandbox.
- **Hardware & Software Prototype Ready in Staging (`/home/antigravity/tennis_bot_v1/` in conversation `34d8a94a-...`):**
  - ESP32 BLE bridge firmware, Web Bluetooth controller, initial Flutter/YOLO scaffolds, and V7 Twin-Spin OpenSCAD CAD pending migration into `igrunskiy/tennis-baller`.
- **Memory & Quota Conventions:** 5-minute sync rule + hook active; subagent model tiering (`flash`/`flash_lite` vs `pro`/`inherit`) recorded in `memory/long-term/conventions.md`.
- **Independent review (2026-12-08 23:52) found that V7 as currently drawn would not work** (full report: VM artifact `pickup_analysis_review.md`; ADR-0005 not yet revised, waiting for the user's decision):
  1. In the CAD, `top_bridge` (X56–124, Z154–186, full width) sits over the chute exit and blocks the ball. The IR counter bore is buried inside it.
  2. Launch speed is too low on 3S (10–11.1 V): about 1.8–2.5 m/s, against the 2.4–3.1 m/s needed to clear the chute lip. The ball leaves the rollers with no spin and loses 35–40% of its energy as it starts rolling. The chute is drawn as straight segments and ends at 75°.
  3. Ø76–80 mm wheels at a 58 mm gap only reach a bite angle of ~20.2–20.4°, not 18°. Getting to 18° needs the gap opened to about 60 mm.
  4. Two motors on one TB6612 channel overload it. Bridge channels A and B, or use an MDD3A. "Zero firmware changes" is false: soft-start, stall sensing and a throat IR beam are all needed.
  5. The motor mounts are not attached to anything, and each wheel hangs on a 4 mm shaft with no lower bearing. The nose is really ~134 mm tall. The wall arms push balls into the pod nose, not the nip.
  6. The reliability scores, dB figure, thermal timing and wet-ball μ are unsourced estimates. The patent claims are not a freedom-to-operate opinion.
  - Reviewer recommendation: keep V7 only as a conditional lead, after fixes. The fallback should be the V6.1 belt elevator, not the paddle sweeper, because the paddle has the same 150 mm lift problem. Also check whether the 150 mm lift can be reduced.
- **Alternatives study (2026-12-09 00:03, VM artifact `pickup_alternatives_study.md` + `scratch/design_alternatives.py`):**
  - V7's throw is limited by grip, not motor speed: soft tread tops out at ~2.5 m/s dry and ~1.9 m/s damp at any rpm. A 1360 rpm motor plus a ~14 N pinch (k≈4 N/mm) gives 2.8–2.9 m/s. The speed needed is 1.9–2.33 m/s with a smooth 90° chute and a hood.
  - New option **B 'Scoop-Flip'**: passive TPU dustpan, and a cup on a 103 mm arm (pivot X85/Z117) flips 180° over the basket rim. It uses 1 JGA25-370 100 rpm motor and 2 limit switches, has 6× torque margin, takes 0.65–0.72 s per ball, costs ~$10–13, and works regardless of voltage or friction. Its main risk is passive capture.
  - Proposed path: bench-test B. If capture is below 95%, add low-speed V7 rollers as a feeder (option C). If that still fails, fall back to the V6.1 belt.
  - New gotcha (estimate, needs a test): front-top entry may fill only ~17–18 of 30 balls because of the angle of repose. Dropping a third of the way back gives ~22–23.
  - 3D preview rendered (VM artifact `scoop_flip_3d.html`). Clearance check at 0–190°: no collisions. The cup stays at Z ≥ 165 mm over the basket (rim 158). The phone mast moved to the left pod (Y=132), outside the arm's sweep band |Y| ≤ 45.
  - User asked how this compares with a flighted belt (belt with flaps). Unlike V6.1's friction cord pinch, the flaps push the ball, so lift does not depend on friction or voltage. Capture is active (a flexible flap sweeps the ball in), it runs continuously and handles back-to-back balls. Costs: a permanent ~230 mm front tower, ~2× the parts (2 shafts, 4 bearings, belt + 4–5 flaps, tensioner), ~$15–22. Verdict: the flighted belt is likely the better final product; Scoop-Flip is the cheaper and quicker one to test. Awaiting the user's choice.
  - Rendered overhead flighted-belt 3D preview (VM artifact `flighted_belt_3d.html`): 51.6° smooth PETG ramp (flush at X=57, 1 mm clear of X=56 basket rim for straight-up bin lift), 517.5 mm belt loop w/ 5 soft TPU flaps (103.5 mm pitch, 7.3 mm min court clearance, 36.5 mm rim clearance), 1× JGA25-370 150 rpm (6.4× torque margin @ 10 V w/ 2 balls, 0.21 m/s), center top phone arch at Z=300 (11.2 mm above flap arc) + white PETG sun visor + slotted basket floor.
  - **User approved overhead flighted-belt direction ('I love it')**; produced detailed mm-grade Twin-GT2 belt design (`belt_detailed_design.html` + `/home/antigravity/tennis_bot_v1/v8_belt_assembly.scad`): 2× `560-2GT-10` belts (280T) at Y=±21, 5 TPU 95A flaps @ 56T (112 mm), zero-hole 3× M3 bolt clamps at Y=[-32,0,+32] outside both belts, 2× `56T` indexed pulleys (C=224.0 mm, single 12×3.2 mm pocket catches all 5 flaps), slotted debris-shedding 50° PETG ramp, 608ZZ bearings + Ø8 mm steel shafts + 4→8 mm rigid coupler (zero radial load on JGA25-370 gearbox).

## Resolved Questions
- [x] **Ball picker controller & drive:** ESP32-WROOM-32 + `Cytron MDD3A` differential counter-spin drive (`2× 12V JGB37-520` 100–130 RPM) + `TB6612FNG` intake driver (bridged A+B or `DRV8871` for twin motors).
- [x] **Communication link & protocol:** BLE GATT (`NimBLE-Arduino`, Service `4f540001-...`), 4-byte CMD @ 15 Hz, 6-byte TELEM @ 4 Hz, `350 ms` dead-man watchdog, `2 s` IR auto-reverse unjam, `9.9 V` 3S LiPo cutoff.
- [x] **Smartphone mounting & camera:** Mounted onboard on car-style telescoping `17 mm` arm (landscape `0.5x` ultra-wide, `20–22°` down-tilt), continuous `5V/1–2A` USB-C charging (`90°` plug) + white PETG sun-shade visor.
- [x] **Mobile app stack:** **Flutter** (both iOS & Android required) + thin native `packages/tennis_vision` plugin for `CoreML FP16` (iOS ANE) & `LiteRT FP16` (Android GPU/NPU) — see [ADR-0002](decisions/0002-smartphone-brain-and-flutter-npu-stack.md).
- [x] **Sensing & unloading:** Vision-only (NO ultrasonic, NO active side brushes) + `2×` passive TPU wall-wiper arms w/ `KW11-3Z` micro-switches + `1×` IR break-beam counter + 0-servo deep top lift-out basket (`32-ball` default / `50-ball` coach).

## Open Questions & Decisions Needed
- [x] **App design decisions D1–D7 TAKEN (2026-12-09)**, see review §7 and [ADR-0006](decisions/0006-vision-model-license-platform-hires.md):
  - Permissive license only.
  - iOS first.
  - D4 skipped (no dedicated E-stop; top-mounted main power switch instead).
  - Mast height parametric 0.30–0.45 m.
  - Layer A sim cut.
  - Near pass + horizon-strip far pass.
  - Candidate models: YOLOX-Tiny (default), YOLOv9-MIT with a P2 head, RTMDet-tiny.
- [x] **Hardware thread replies** to [handoffs/2026-12-09-app-to-hardware.md](handoffs/2026-12-09-app-to-hardware.md) — Round 1 (00:33 PST) & **Round 2 (01:48 PST)**: folded all 9 vision/thermal/firmware items into V8.3 CAD (`Z_cam ≈ 0.435 m @ 15°` upright + `0°/+5°/-21°` detents, keyed `LandscapeRight` hood w/ `4 mm` dust baffle & `>=55°` lens cone, matte-black TPU, `±150 mm` funnel flare, `4×` TPU arch damper grommets, ESP32 pin map synced).
- [ ] **Which iPhone model(s)** the user will test on.
- [x] **Complete TennisBot V8.8 Zero-Blindspot Buildable CAD + Uniform-52 mm `412 mm` Ski + 8-Plate X1C STLs VERIFIED (2026-12-10):**
  - **Independent Adversarial Review Closure (`B1–B13`, `M1–M10`, `m1–m6`):** Fixed ALL 13 blockers, 10 majors, and 6 minors caught on V8.7-W (open-outside `tension_block`; horizontal `36 mm` `motor_bracket`; raised cheek arch tab `+5.13 mm > P2`; stepped cheek rear clearing `front_torque_beam`; full-span indexed `pulley_50t_half` notch + one-sided radial insert; shifted front pod/deck M4 bolts `+3.45 mm` clearance; open-front vertical `KW11-3Z` U-pockets + direct `3.6 mm` TPU striker tongue; relieved pod lids + front-bay `20A` KCD1 rocker clearing LiPo; coaxial `0.000 mm` `-15°` mast/hood detent; `3.5 mm` ramp lip `+2.81 mm` court clearance even on `36 mm` casters; `+6.5 mm` nose ligament; forward-facing `+X` `VL53L1X` cheek flanges w/ `6 mm` visors; uniform `52 mm` `412 mm`-wide ski clearing deck/arch at `58°` tuck; `2.4 mm` solid `4×0.6 mm` walls + web-supported rod conduits; `24× M3` brass inserts; `20 mm` hood ledge + Velcro slots).
  - **Automated V8.8 CAD Gate (`tools/check_cad_v88.py`):** **35/35** exact OpenSCAD 3D CSG pairs **`0.00 mm³`**, B9 `-15°` detent **`0.000 mm`**, exact camera lens **`(143.8, 52.0, 438.6) mm @ -15.0°` upright**, **4/4** bolt/levelness assertions **`PASS`**, **24/24** unique STLs (`41` pieces) verified (`minZ = 0.00 mm`, zero supports), strict `≥ 4 mm` auto-packed into **`8` spacious X1C plates** (**`1,277 g` Dark ASA [`941 g` = 1 single spool!] + White PETG [`124 g`] + Black TPU [`212 g`]**, **`27.9 h`** @ `0.6 mm + TPU HF`, or `1,453 g` All PETG+TPU). Full drop-in spec written to [`memory/handoffs/2026-12-10-hardware-v87-to-app.md`](handoffs/2026-12-10-hardware-v87-to-app.md). See [`cad/README_X1C_PRINTING.md`](../cad/README_X1C_PRINTING.md).

- [x] **4-Agent Hardware Design Hill-Climb CONVERGED — `TennisBot V9-G3* "Apex-Peak"` (`89.70 / 100` vs V8.8 `41.33 / 100`, 2026-12-10):**
  - **3-Round Evolutionary Optimization (`Gen 0: 41.33 → Gen 1: 78.94 → Gen 2: 87.12 → Gen 3*: 89.70`):** Proven **true local optimum** (`0/12` single-axis perturbations beat `G3*`), **`0/12` FMEA failure modes > RPN 70** (`Max RPN 576 → 64`, `-88.9%`), **`0` geometric clashes**, and **`80/82 (97.6%)`** (`100%` corners & posts!) in `tools/sim_multi_ball_edge.py`.
  - **Key Architecture Breakthroughs:** Elevated `Z=65..84 mm` `ExoRail-19` `19 mm` SQUARE Al tube (`10` cuts, `0` inserts, `2` screw lengths `M4×25`/`M3×10`, `2` jig-guided bolts, `$6` IP65 box) → **`3` X1C plates (`520 g` = 52% of 1 SINGLE Dark ASA spool + `$1` HVAC foil `95%` IR parasol, `0` TPU spool!), `9.4–9.6 h` print (`3.7 h` Stage-1 = `-81%`!), `~1.5 h` assembly**; `2× JGB37-520 135–150 RPM + Ø100 mm` PU wheels + `Ø50 mm` sealed `608-2RS` labyrinth casters (`+34.7 mm` 90° corner); `600-2GT 53°` w/ `6×` `2.0–2.4 mm` nylon-reinforced neoprene flaps (`130–160 RPM` `JGA25` + `1× DRV8871` on safe `12V` bus); `304 SS` coaxial torsion-spring breakaway HDPE blades (`Left 32°/Right 44°`); **`50`-ball waist-high `SkyHopper`** w/ over-center kickstand (`Tip_rear 36.2°`) & series NC lockout (`GPIO 35` ext `10kΩ`); external `12V/10A` waterproof buck (`18V` tool pack OR `3S`) + `82k/10k` VBAT + `15.5V` HW LVC; `LD2410C` 24 GHz radar (`UART2` + `GPIO 13` veto) + isolated `Wire1` (`GPIO 15/5`) center `VL53L1X` + `Wire` (`GPIO 23/4`) `INA219` + `$4` BLE clicker (`$136` Hybrid / `$178` US-Mix).
  - Full evolution log: [`memory/sessions/2026-12-10-hardware-hillclimb-evolution.md`](sessions/2026-12-10-hardware-hillclimb-evolution.md) · Software/Firmware handoff: [`memory/handoffs/2026-12-10-hardware-v9-apex-peak-to-app.md`](handoffs/2026-12-10-hardware-v9-apex-peak-to-app.md).
- [x] **Official `obra/superpowers` v7.0.2 Plugin Installed (`5239d90`):** All 15 workflow skills installed in `.agents/plugins/superpowers/`.

## Post-MVP Backlog (Optional Features)
- **Sideline / Net-Post Shot-Shape Recording Mode** *(requested 2026-12-09)*:
  - Robot drives to a safe sideline (preferred) or behind-net-post vantage point, brakes/locks wheels, pivots to frame the player/baseline/net, and records `60–120 fps` video (1x or 0.5x) for shot-shape analysis (ball arc, net clearance, bounce depth, spin/pace proxy, and swing mechanics), then resumes ball pickup between drills.
  - **Day-1 hardware READY:** `phone_mast_detent.stl` already ships with **`0°` & `+5°`** indexed detent holes alongside `-15°` & `-21°`!
  - **Safety note:** avoid dead-center front-of-net placement where hard groundstrokes can strike the phone; prefer sideline or behind the net post (or an optional clear polycarbonate bumper shield).
- **Return-to-Cart (`tennis_cart` class) & Android LiteRT port** (deferred post-MVP per ADR-0006).

## Next Actions
1. **App/Firmware/Sim thread (`794875b5`) — V8.8 SYNC + URGENT `SafetyController` FIXES DONE (`UNCONDITIONAL PASS`):**
   - Shipped & verified all 4 urgent `firmware/include/tennisbot_safety.h` fixes (`9/9` C++ suites), `250 ms` watchdog + backwards-compatible 6-byte `TELEM` bits across all 5 targets, `CameraPose.v88()` + `CameraPose.v9ApexPeak()`, `RTMDet-Tiny 512 (Hybrid)` `#1` vision winner + end-to-end Core ML/Swift pipeline, and Round 6 reply in [`memory/handoffs/2026-12-09-app-to-hardware.md`](handoffs/2026-12-09-app-to-hardware.md).
   - Ready to wire `firmware/src/main.cpp` hardware I2C/UART2 drivers (`INA219` `Wire.setTimeOut(10)`, `LD2410C` `GPIO 16/17/13`, `GPIO 35` series NC, `Wire1` `VL53L1X`) & `SUMMON_TO_PLAYER` once user picks V8.8 vs `V9-G3*`.
2. **Hardware thread (`16aecaf4`) — Ready for User Decision When Back:** Either print verified **V8.8** (`f0c7da1`, 8 plates ready today) OR generate full zero-clash OpenSCAD STLs for converged **`V9-G3* "Apex-Peak"`** (`3` plates, `9.4 h`, `520 g`, `$136` Hybrid, 50 balls, `Max RPN 64`).

## Recent Session Handoffs
- [2026-12-09-iterations-17-to-20.md](sessions/2026-12-09-iterations-17-to-20.md) — Iterations 17–20: standalone iPhone Court Vision Test (live preview, dual-landscape sync, 320×240 BT.601-calibrated YCbCr ball detector, universal raw YOLOX Core ML + NMS decoder, funnel corridor HUD, voice coaching, unsigned `.ipa` CI artifact) + Round 2 Hardware Feedback (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-09-iterations-7-to-16.md](sessions/2026-12-09-iterations-7-to-16.md) — Iterations 7–16: V8.2 geometry sync, iOS `<=1/500s` shutter/voice/E1 full-res capture/E5 sun-soak/`SettingsStore`, ESP32 Core 3.x + IR debounce + instant notify, `8/8` scenarios, `4/4` CI green (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-09-iterations-1-to-6.md](sessions/2026-12-09-iterations-1-to-6.md) — Iterations 1–6: canonical spec sync, pure-Dart core + S01–S06 replay, iOS-first Flutter + native Swift BLE/Vision/IMU, ESP32 v1.1 firmware + C++ tests, CI (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-09-adversarial-review.md](sessions/2026-12-09-adversarial-review.md) — 4-agent red-team review of app spec v1.0: rejected, 20 consolidated findings, fact corrections, gated plan (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-08-app-requirements-design.md](sessions/2026-12-08-app-requirements-design.md) — 4-agent App & Simulation Sandbox Requirements & Design spec + 2026 visual model trade-study (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-08-initial-context.md](sessions/2026-12-08-initial-context.md) — Full initial design, competitor/patent check, V1→V7 physics & CAD iterations, pickup mechanism tradeoff analysis, and ESP32/Flutter/YOLO scaffolds (`34d8a94a-6772-4e21-a7c3-e8ca2e0e185a`).
