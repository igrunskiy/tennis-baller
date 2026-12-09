# Working Memory (Short-Term)

- **Last Updated:** 2026-12-08 23:35 PST
- **Last Updated By:** Conversation `34d8a94a-6772-4e21-a7c3-e8ca2e0e185a`

## Active Objective
Finalize the mechanical pickup mechanism (evaluating cost/reliability tradeoffs with **V7 Twin-Spin** vertical compliant side rollers as leading candidate), then commit the full prototype codebase (ESP32 firmware, Flutter iOS/Android app, YOLOv11 export script, V7 OpenSCAD CAD) into `igrunskiy/tennis-baller` and begin Phase 1 bench validation.

## Current State
- **Memory catch-up complete:** All architecture specs, BLE GATT protocol, constraints, lessons learned, and 4 ADRs (`0002`–`0005`) from conversation `34d8a94a-6772-4e21-a7c3-e8ca2e0e185a` are consolidated into `memory/`.
- **Hardware & Software Prototype Ready in Staging (`/home/antigravity/tennis_bot_v1/`):**
  - ESP32 BLE bridge firmware (`firmware/tennis_bot_esp32/`), Web Bluetooth controller (`web_controller/index.html`), Flutter app scaffold + pure-Dart `BallChaseFsm` (`app_flutter/`), YOLOv11 CoreML/LiteRT export pipeline (`ml/train_export_yolo.py`), and V7 Twin-Spin OpenSCAD CAD (`tennis_bot_v7_twinspin.scad`) are written and verified, pending migration into `igrunskiy/tennis-baller`.
- **Just delivered:** Full cost/reliability tradeoff analysis across 6 pickup mechanisms + real-court missing-gotchas audit (wet balls, phone sun-shade/thermal throttling, court debris slots, non-marking PU casters, CG balance, pocket BLE pause button).

## Resolved Questions
- [x] **Ball picker controller & drive:** ESP32-WROOM-32 + `Cytron MDD3A` differential counter-spin drive (`2× 12V JGB37-520` 100–130 RPM) + `TB6612FNG` intake driver (bridged A+B or `DRV8871` for twin motors).
- [x] **Communication link & protocol:** BLE GATT (`NimBLE-Arduino`, Service `4f540001-...`), 4-byte CMD @ 15 Hz, 6-byte TELEM @ 4 Hz, `350 ms` dead-man watchdog, `2 s` IR auto-reverse unjam, `9.9 V` 3S LiPo cutoff.
- [x] **Smartphone mounting & camera:** Mounted onboard on car-style telescoping `17 mm` arm (landscape `0.5x` ultra-wide, `20–22°` down-tilt), continuous `5V/1–2A` USB-C charging (`90°` plug) + white PETG sun-shade visor.
- [x] **Mobile app stack:** **Flutter** (both iOS & Android required) + native `CoreML FP16` (iOS ANE) and `LiteRT/TFLite FP16` (Android GPU/NPU) — see [ADR-0002](decisions/0002-smartphone-brain-and-flutter-npu-stack.md).
- [x] **Detection approach:** Fine-tuned `YOLOv11n/s` (`640px`, 4 classes: `tennis_ball`, `person`, `tennis_net`, `tennis_cart`) @ 15 FPS + `BallChaseFsm` + Mode 2.0 `Depth-Anything-V2-Small` / VIO — see [ADR-0002](decisions/0002-smartphone-brain-and-flutter-npu-stack.md) & [ADR-0003](decisions/0003-vision-only-and-passive-bumper-sensing.md).
- [x] **Sensing & unloading:** Vision-only (NO ultrasonic, NO active side brushes) + `2×` passive TPU wall-wiper arms w/ `KW11-3Z` micro-switches + `1×` IR break-beam counter + 0-servo deep top lift-out basket (`32-ball` default / `50-ball` coach).

## Open Questions & Decisions Needed
- [ ] **Final pickup mechanism lock-in:** Confirm **V7 Twin-Spin** (`2×` vertical `Ø 76–80 mm` ribbed compliant TPU/EVA side rollers @ `800–1000 RPM` + quarter-pipe) vs. **High-RPM Flexible-Paddle Sweeper** vs. **V6.1 Overhead Belt** ([ADR-0005](decisions/0005-pickup-mechanism-tradeoffs.md)).
- [ ] **Intake motor driver sizing (if V7 locked):** Confirm bridging `TB6612FNG` A+B in parallel (`~2.4 A` continuous) vs. using a second `Cytron MDD3A` (`3 A/ch`, identical spare to drive driver) for the `2×` `800–1000 RPM` intake motors.
- [ ] **Repo code layout:** Confirm migrating `/home/antigravity/tennis_bot_v1` into `igrunskiy/tennis-baller` (`cad/`, `firmware/`, `app_flutter/`, `web_controller/`, `ml/`).

## Next Actions
1. Lock in pickup mechanism with user (apply V7 refinements if approved: `Ø 76–80 mm` ribbed TPU wheels for wet-ball bite, white PETG phone sun-shade visor, `20 mm` debris slots in basket floor, `30–35 mm` PU front casters, CG check over drive axle).
2. Migrate and commit firmware, Flutter app, Web Bluetooth tester, YOLO export script, and updated V7 OpenSCAD + `export_stls.sh` into `igrunskiy/tennis-baller`.
3. Add Dart unit tests for `BallChaseFsm` and `BotTelemetry` packet parsing, and wire live camera + `ultralytics_yolo` / CoreML+LiteRT inference into `app_flutter/lib/main.dart`.
4. Execute Phase 0 BOM order (~\$90–\$155) and Phase 1 intake-only bench test (10/10 dry + damp + wall balls).

## Recent Session Handoffs
- [2026-12-08-initial-context.md](sessions/2026-12-08-initial-context.md) — Full initial design, competitor/patent check, V1→V7 physics & CAD iterations, pickup mechanism tradeoff analysis, and ESP32/Flutter/YOLO scaffolds (`34d8a94a-6772-4e21-a7c3-e8ca2e0e185a`).
