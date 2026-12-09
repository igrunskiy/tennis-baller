# Working Memory (Short-Term)

- **Last Updated:** 2026-12-09 00:14 PST
- **Last Updated By:** Conversation `794875b5-bb2b-42a3-8571-e12f8eed8f56`

## Active Objective
**App spec v1.0 REJECTED by 4-agent red team** ([`docs/design-review-adversarial.md`](../docs/design-review-adversarial.md)). Next: user sign-off on decisions D1–D7 there, then revise the spec to v1.1. Proposed gated plan: **Gate 0a** phone perception experiments E1–E7 on a tripod (pixel budget, mount height/tilt, model latency on device, thermal, legs-only person detection, net) **in parallel with Gate 0b** (lock the pickup + electrical fixes) → Gate 0c (lock mount, resolution, model; write `spec.json`) → Gate 1 (collect data) → Gate 2 (lean core + one OS + one Apache model) → Gate 3. Only `tennisbot_core` + `dart test` (thresholds in metres) is allowed before Gate 2.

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

## Resolved Questions
- [x] **Ball picker controller & drive:** ESP32-WROOM-32 + `Cytron MDD3A` differential counter-spin drive (`2× 12V JGB37-520` 100–130 RPM) + `TB6612FNG` intake driver (bridged A+B or `DRV8871` for twin motors).
- [x] **Communication link & protocol:** BLE GATT (`NimBLE-Arduino`, Service `4f540001-...`), 4-byte CMD @ 15 Hz, 6-byte TELEM @ 4 Hz, `350 ms` dead-man watchdog, `2 s` IR auto-reverse unjam, `9.9 V` 3S LiPo cutoff.
- [x] **Smartphone mounting & camera:** Mounted onboard on car-style telescoping `17 mm` arm (landscape `0.5x` ultra-wide, `20–22°` down-tilt), continuous `5V/1–2A` USB-C charging (`90°` plug) + white PETG sun-shade visor.
- [x] **Mobile app stack:** **Flutter** (both iOS & Android required) + thin native `packages/tennis_vision` plugin for `CoreML FP16` (iOS ANE) & `LiteRT FP16` (Android GPU/NPU) — see [ADR-0002](decisions/0002-smartphone-brain-and-flutter-npu-stack.md).
- [x] **Sensing & unloading:** Vision-only (NO ultrasonic, NO active side brushes) + `2×` passive TPU wall-wiper arms w/ `KW11-3Z` micro-switches + `1×` IR break-beam counter + 0-servo deep top lift-out basket (`32-ball` default / `50-ball` coach).

## Open Questions & Decisions Needed
- [ ] **App design sign-off. Use D1–D7 in [`docs/design-review-adversarial.md` §6](../docs/design-review-adversarial.md); this replaces spec §7:**
  - D1: gated re-sequence.
  - D2: model license (Apache-only recommended).
  - D3: first platform (Android APK first recommended).
  - D4: mandatory hardware E-stop + which remote stop.
  - D5: allow a higher or flatter phone mount.
  - D6: electrical fixes go to the hardware conversation.
  - D7: cut the Layer A browser sim from the MVP.
- [ ] **Hardware conversation inputs (from red-team R4/R11/R3):**
  - Latching NC E-stop on VM.
  - MDD3A/DRV8871 for the intake + 15 A slow-blow fuse + current sense.
  - Divider 47k/10k + 100 nF; 1 s sag dwell + 10.5 V latch; VBUS-sense bench mode.
  - Throat IR.
  - Phone mount: 21° detent, single keyed orientation, clear of the basket lift envelope, possibly ≥0.42 m high.
  - Reflective screen hood; charging off by default.
- [ ] **Final pickup mechanism lock-in:** The review downgraded V7 Twin-Spin to a conditional lead (blocked exit, launch speed too low at 10–11 V, wrong bite-angle claim, driver overload). Choose between: Scoop-Flip (B) or the hybrid feeder + flip (C) per the alternatives study, fixing V7 (A) and passing a bench test (≥95% of 50 dry/worn/damp balls at 10.0 V), switch to the V6.1 belt elevator, or reduce the 150 mm lift. ADR-0005 must be revised accordingly.
- [ ] **Repo code layout:** Migrate `/home/antigravity/tennis_bot_v1` firmware & CAD into `igrunskiy/tennis-baller`.

## Next Actions
1. Get user sign-off on D1–D7. Then revise `docs/app-requirements-and-design.md` to v1.1, reconcile `architecture.md` and the ADRs, and add ADR-0006 (model + license + plugin).
2. Gate 0a: write the E1–E7 phone experiment protocols and scripts (tripod at 0.30/0.45 m, 15°/21°; stock COCO; Xcode/LiteRT benchmarks). This needs the user's phone(s) and a court.
3. Gate 0b (hardware conversation): lock the pickup with a bench test, apply the R11 electrical fixes, and migrate the firmware/CAD into the repo.
4. Allowed now: `packages/tennisbot_core` (FSM, tracker, codec) with `dart test`, thresholds in metres, and the safety fixes R5/R9/R10/R14.

## Recent Session Handoffs
- [2026-12-09-adversarial-review.md](sessions/2026-12-09-adversarial-review.md) — 4-agent red-team review of app spec v1.0: rejected, 20 consolidated findings, fact corrections, gated plan (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-08-app-requirements-design.md](sessions/2026-12-08-app-requirements-design.md) — 4-agent App & Simulation Sandbox Requirements & Design spec + 2026 visual model trade-study (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-08-initial-context.md](sessions/2026-12-08-initial-context.md) — Full initial design, competitor/patent check, V1→V7 physics & CAD iterations, pickup mechanism tradeoff analysis, and ESP32/Flutter/YOLO scaffolds (`34d8a94a-6772-4e21-a7c3-e8ca2e0e185a`).
