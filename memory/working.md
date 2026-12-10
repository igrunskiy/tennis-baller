# Working Memory (Short-Term)

- **Last Updated:** 2026-12-10 00:00 PST
- **Last Updated By:** Conversation `16aecaf4-76d1-4b79-b376-2900d7b4fac1` (V8.7 CAD release) + `794875b5-bb2b-42a3-8571-e12f8eed8f56` (Iteration 30b)

## Active Objective
**Iteration 30b complete — Honest 100% Rigid (Non-Bending) Sweeper Physics & Hardware Trade-Study:**
1. **Critical Physical Discovery (User Catch — `40 mm`-tall 95A TPU sweepers will NOT fold `85–95 mm` like rubber):**
   - Exact rigid-body geometry proof (`x_axle + |y| <= 459.5 mm` required for `P1` belt flap at `412.1 mm` to reach a `90°` corner ball at `(-33.5, -33.5)`):
     - Chassis cheeks (`428.8 mm`), deck (`402.0 mm`), and tires (`239.0 mm`) **ALREADY FIT** into 90° corners!
     - **ONLY the rigid wide front sweepers** (`Right 514–517 mm`, `Left 536–539 mm`) wedge against both corner walls **`55–80 mm` short of the apex ball**!
   - **Verified 3-Way Hardware Benchmark (`tools/sim_multi_ball_edge.py` & `tennisbot_multiball_edge_sim.html`):**
     - **Current V8.6-R Rigid (`±205 mm`, NO bend — default in sim!):** `25/45 (55.6%)` — `8/8` open court, `13/16` fence line, `12/12` loose bottom-gap, but ONLY **`1/12` 90° corner pile** & **`3/9` corner post**!
     - **Compact Swept-Back Rigid (`±125 mm @ X=215 mm`, NO bend):** `36/45 (80.0%)` — `12/12` 90° corner pile, `9/9` corner post, `8/8` open court, but drops to `7/16` parallel fence (narrower than `±196 mm` tires).
     - **M3 Spring-Hinged Rigid Arms (`±205 mm`, rigid arms pivoting `0°–58°` on a `$0.50` vertical M3 pin + elastic return at `(204, ±44)`):** **`45/45 (100.0%)`** — `16/16` fence line (1-pass!), `12/12` 90° corner pile, `9/9` corner post, `8/8` open court! (Awaiting user decision before passing Round 6 CAD handoff to hardware thread.)
2. **Shipped:** `rigid_sweepers=True` default in `tools/sim_multi_ball_edge.py`, dual rigid+hinged assertions in `tools/test_tools.py` (`10/10` pass), and `Rigid (Real Print — NO Bend!)` [default] vs `M3 Spring-Hinged Rigid Arms` toggle in `tennisbot_multiball_edge_sim.html`.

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
- [x] **Complete TennisBot V8.7 Zero-Clash Buildable CAD + Twin-Tip Sideways-Ski Sweeper + 7-Plate X1C STLs DONE (2026-12-10):**
  - **Adversarial Review Fixes (`B1–B5` + `M1–M8`):** Fixed all 5 physical blockers from the 2-agent review of V8.6-R (`1"` PU swivel casters in `Ø46 mm` cutouts under open-top arches; `Ø39 mm` inner pod motor ports for `JGB37-520`; flat `Z=14` unified deck + open nose ramp bay + outboard `KW11` pockets; raised `72 mm` `phone_arch_u` `+10.1 mm` above `P2` flaps; through-going `2× M4×240 mm` threaded rods on `front_torque_beam`), plus monolithic `135 mm`-chord cheeks, `8.3×` stiffer dual-pin `72 mm` mast, integral yoke on upright `phone_fan_hood_4010`, sealed pod floors, and M3 pulley heat-set inserts.
  - **V8.7-W Wide Lightweight Sweeper (`funnel_wing_left/right`):** Multi-height fast-print profile (`-29%` TPU, `-6.4 hrs`): full `62 mm`-tall outer `55 mm` twin-tip skis (`2.4 mm` wall) at **`Y = ±202 mm` (`404 mm` front width — `+6 mm/side` past `392 mm` tires for 1-pass parallel fence sweeping!)**, `38 mm`-tall tapered `7.2→6.0 mm` cantilever leaf (`17.8°` inward roll, `~1.0–2.1 N @ 40 mm`, `~2.8–5.5 N @ 58°` corner tuck, `≤ 4.6%` strain), and `24 mm`-tall `1.6 mm` 3-pleat S-fold bellows (`~0.08 N`) to `KW11-3Z` striker.
  - **Round-5 `2× VL53L1X` Mounts Built In:** Recessed `5 mm` sun-shade bosses at `X = 240, Y = ±52, Z = 105 mm` (`±6°`) + optional 3rd rear boss on `rear_torque_bulkhead` (`X = -270, Y = 0, Z = 105 mm`).
  - **Print-Speed & Material Optimization (`-276 g / -18%` mass, single `1 kg` Dark spool!):** Thinned pod/bulkhead/beam/hood walls (`2.0–2.2 mm` closed boxes), added 3rd cheek truss cutout + upper pod `45°` diamonds + 2-cell rear bulkhead → **`1,277 g` All PETG+TPU** (**`1,125 g` Dark ASA [814 g = 1 spool!] + White PETG + TPU**); **`41.5 h`** (`0.4 mm`), **`31.0 h`** (`0.6 mm`), or **`24.8 h`** (`0.6 mm` + Bambu TPU 95A HF).
  - **Automated CAD Gate (`tools/check_cad_v87.py`):** **19/19** exact OpenSCAD 3D CSG checks **`0.00 mm³`**, exact camera lens **`(143.8, 52.0, 437.3) mm @ -15.0°` upright**, **24/24** unique STLs (`41` pieces) CGAL-verified (`Simple: yes, Volumes: 2`, `minZ = 0.00 mm`, zero supports), strict `≥ 4 mm` auto-packed into **`7` X1C plates**. Full drop-in spec written to [`memory/handoffs/2026-12-10-hardware-v87-to-app.md`](handoffs/2026-12-10-hardware-v87-to-app.md). See [`cad/README_X1C_PRINTING.md`](../cad/README_X1C_PRINTING.md).

## Post-MVP Backlog (Optional Features)
- **Sideline / Net-Post Shot-Shape Recording Mode** *(requested 2026-12-09)*:
  - Robot drives to a safe sideline (preferred) or behind-net-post vantage point, brakes/locks wheels, pivots to frame the player/baseline/net, and records `60–120 fps` video (1x or 0.5x) for shot-shape analysis (ball arc, net clearance, bounce depth, spin/pace proxy, and swing mechanics), then resumes ball pickup between drills.
  - **Day-1 hardware READY:** `phone_mast_detent.stl` already ships with **`0°` & `+5°`** indexed detent holes alongside `-15°` & `-21°`!
  - **Safety note:** avoid dead-center front-of-net placement where hard groundstrokes can strike the phone; prefer sideline or behind the net post (or an optional clear polycarbonate bumper shield).
- **Return-to-Cart (`tennis_cart` class) & Android LiteRT port** (deferred post-MVP per ADR-0006).

## Next Actions
1. **App/Firmware/Sim thread (`794875b5`) — NEW V8.7-W WIDE-SKI HARDWARE HANDOFF READY:** Read [`memory/handoffs/2026-12-10-hardware-v87-to-app.md`](handoffs/2026-12-10-hardware-v87-to-app.md): sync `protocol/tennisbot_spec.json` (`mount_height_m = 0.437`, `intake_forward_offset_m = 0.178`, `ramp_lip_forward_offset_m = 0.062`, **`funnel_half_width_m = 0.202`, `wall_wiper_half_width_m = 0.202`**, `intake_lateral_offset_m = -0.052`, `default_basket_capacity = 20`) and benchmark V8.7-W's `404 mm` (`±202 mm`, `+6 mm/side > tires`) Twin-Tip Sideways-Ski (`k_θ ≈ 0.59–1.18 N·m/rad` tapered cantilever leaf + 3-pleat S-fold bellows + shipped `2× VL53L1X` bosses at `X=240, Y=±52, Z=105, ±6°`) in `tools/sim_multi_ball_edge.py`!
2. User physical bring-up: order Phase 1 BOM (`~$27–$42`, see `docs/BOM_SHOPPING_LIST.md`), print Stage 1 (`Plates 1, 2, 4, 5, 7` in `cad/README_X1C_PRINTING.md`) on Bambu Lab X1C, pass 50-ball pickup gate (`>= 95%` @ 10.0 V), then print Stage 2 (`Plates 3, 6`) & run Gate 0a iPhone court test (`docs/bringup-checklist.md`).

## Recent Session Handoffs
- [2026-12-09-iterations-17-to-20.md](sessions/2026-12-09-iterations-17-to-20.md) — Iterations 17–20: standalone iPhone Court Vision Test (live preview, dual-landscape sync, 320×240 BT.601-calibrated YCbCr ball detector, universal raw YOLOX Core ML + NMS decoder, funnel corridor HUD, voice coaching, unsigned `.ipa` CI artifact) + Round 2 Hardware Feedback (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-09-iterations-7-to-16.md](sessions/2026-12-09-iterations-7-to-16.md) — Iterations 7–16: V8.2 geometry sync, iOS `<=1/500s` shutter/voice/E1 full-res capture/E5 sun-soak/`SettingsStore`, ESP32 Core 3.x + IR debounce + instant notify, `8/8` scenarios, `4/4` CI green (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-09-iterations-1-to-6.md](sessions/2026-12-09-iterations-1-to-6.md) — Iterations 1–6: canonical spec sync, pure-Dart core + S01–S06 replay, iOS-first Flutter + native Swift BLE/Vision/IMU, ESP32 v1.1 firmware + C++ tests, CI (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-09-adversarial-review.md](sessions/2026-12-09-adversarial-review.md) — 4-agent red-team review of app spec v1.0: rejected, 20 consolidated findings, fact corrections, gated plan (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-08-app-requirements-design.md](sessions/2026-12-08-app-requirements-design.md) — 4-agent App & Simulation Sandbox Requirements & Design spec + 2026 visual model trade-study (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-08-initial-context.md](sessions/2026-12-08-initial-context.md) — Full initial design, competitor/patent check, V1→V7 physics & CAD iterations, pickup mechanism tradeoff analysis, and ESP32/Flutter/YOLO scaffolds (`34d8a94a-6772-4e21-a7c3-e8ca2e0e185a`).
