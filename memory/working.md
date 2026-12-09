# Working Memory (Short-Term)

- **Last Updated:** 2026-12-09 00:04 PST
- **Last Updated By:** Conversation `34d8a94a-6772-4e21-a7c3-e8ca2e0e185a`

## Active Objective
Finalize user sign-off on the **Mobile App & Simulation Sandbox Requirements & Design Specification** ([`docs/app-requirements-and-design.md`](../docs/app-requirements-and-design.md)), alongside locking the mechanical pickup mechanism (V7 Twin-Spin leading), then build Phase 1A (`packages/tennisbot_core` + 2-layer simulation sandbox + pluggable 2026 vision model benchmark) and Phase 1B (`app_flutter` + `packages/tennis_vision`).

## Current State
- **App & Simulation Sandbox Requirements & Design Complete (`docs/app-requirements-and-design.md`):**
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

## Resolved Questions
- [x] **Ball picker controller & drive:** ESP32-WROOM-32 + `Cytron MDD3A` differential counter-spin drive (`2× 12V JGB37-520` 100–130 RPM) + `TB6612FNG` intake driver (bridged A+B or `DRV8871` for twin motors).
- [x] **Communication link & protocol:** BLE GATT (`NimBLE-Arduino`, Service `4f540001-...`), 4-byte CMD @ 15 Hz, 6-byte TELEM @ 4 Hz, `350 ms` dead-man watchdog, `2 s` IR auto-reverse unjam, `9.9 V` 3S LiPo cutoff.
- [x] **Smartphone mounting & camera:** Mounted onboard on car-style telescoping `17 mm` arm (landscape `0.5x` ultra-wide, `20–22°` down-tilt), continuous `5V/1–2A` USB-C charging (`90°` plug) + white PETG sun-shade visor.
- [x] **Mobile app stack:** **Flutter** (both iOS & Android required) + thin native `packages/tennis_vision` plugin for `CoreML FP16` (iOS ANE) & `LiteRT FP16` (Android GPU/NPU) — see [ADR-0002](decisions/0002-smartphone-brain-and-flutter-npu-stack.md).
- [x] **Sensing & unloading:** Vision-only (NO ultrasonic, NO active side brushes) + `2×` passive TPU wall-wiper arms w/ `KW11-3Z` micro-switches + `1×` IR break-beam counter + 0-servo deep top lift-out basket (`32-ball` default / `50-ball` coach).

## Open Questions & Decisions Needed
- [ ] **App & Sandbox Design Sign-Off (`docs/app-requirements-and-design.md` §7):**
  - Vision model license priority (`YOLO26n` AGPL-3.0 vs `RF-DETR Nano` / `YOLOX-S` Apache-2.0) — benchmark all 3 in simulator first?
  - Approve `packages/tennis_vision` native plugin (iOS 16+ / Android 11+) & confirm primary iPhone test device(s).
  - Safety UX defaults: `person` auto-resume (`1.5–2 s`) vs manual resume; cart-not-found stop-in-place (`20 s`); pocket BLE button in MVP vs Mode 2.0.
  - Firmware protocol alignment (`TennisBot` name, rising-edge `RESET_BALL_COUNT`, auto-clear software `ESTOP`).
- [ ] **Final pickup mechanism lock-in:** The review downgraded V7 Twin-Spin to a conditional lead (blocked exit, launch speed too low at 10–11 V, wrong bite-angle claim, driver overload). Choose between: Scoop-Flip (B) or the hybrid feeder + flip (C) per the alternatives study, fixing V7 (A) and passing a bench test (≥95% of 50 dry/worn/damp balls at 10.0 V), switch to the V6.1 belt elevator, or reduce the 150 mm lift. ADR-0005 must be revised accordingly.
- [ ] **Repo code layout:** Migrate `/home/antigravity/tennis_bot_v1` firmware & CAD into `igrunskiy/tennis-baller`.

## Next Actions
1. Get user sign-off on `docs/app-requirements-and-design.md` §7 decisions (and add ADR-0006 for vision model & `packages/tennis_vision` once locked).
2. Execute **Phase 1A** with model-tiered subagents: `packages/tennisbot_core` + Layer A Interactive Browser Sandbox (`dart compile js`) + Layer B 9-scenario headless suite (`S01`–`S09`) + pluggable ONNX model bench (`YOLO26n` / `RF-DETR Nano` / `YOLOE-26n`).
3. Execute **Phase 1B**: `app_flutter/` + `packages/tennis_vision` (Swift CoreML + Kotlin LiteRT).
4. Execute hardware Phase 0/1: lock V7 CAD, migrate ESP32 firmware, bench-test 10/10 dry + damp + wall balls.

## Recent Session Handoffs
- [2026-12-08-app-requirements-design.md](sessions/2026-12-08-app-requirements-design.md) — 4-agent App & Simulation Sandbox Requirements & Design spec + 2026 visual model trade-study (`794875b5-bb2b-42a3-8571-e12f8eed8f56`).
- [2026-12-08-initial-context.md](sessions/2026-12-08-initial-context.md) — Full initial design, competitor/patent check, V1→V7 physics & CAD iterations, pickup mechanism tradeoff analysis, and ESP32/Flutter/YOLO scaffolds (`34d8a94a-6772-4e21-a7c3-e8ca2e0e185a`).
