# Session Handoff — Mobile App & Simulation Sandbox Requirements & Design

- **Date:** 2026-12-08 23:49 PST
- **Conversation ID:** `794875b5-bb2b-42a3-8571-e12f8eed8f56`
- **Repo Sync Target:** `igrunskiy/tennis-baller` (`origin/main`)

## Summary of Work & Discoveries
1. Pulled all shared context from `34d8a94a-6772-4e21-a7c3-e8ca2e0e185a` (`c68b31a`).
2. Ran a 4-specialist design team in parallel to produce the unified **App & Simulation Sandbox Requirements and Design Specification** ([`docs/app-requirements-and-design.md`](../../docs/app-requirements-and-design.md)):
   - **Product & UX:** 4 personas, 21 FRs, 7 NFRs, 4 state-driven screens (Pre-Flight w/ `20–22°` tilt check, Pure-Black OLED Thermal-Saver HUD w/ 15s auto-collapsing vision overlay, Manual/Tank Bench Deck, Settings/Offline Dataset Capture), and 6 safety/edge-case flows.
   - **Vision & ML + 2026 Visual Model Trade-Study:**
     - Recommended thin in-repo native plugin (`packages/tennis_vision`: ~300 LOC Swift + ~350 LOC Kotlin) to solve `0.5x` ultra-wide lock and headless OLED bugs in off-the-shelf Flutter camera/YOLO plugins, enabling zero-copy `CVPixelBuffer` → CoreML ANE (FP16) & LiteRT GPU (FP16).
     - Completed 2026 model trade-study: **`YOLO26n`** (Jan 2026, NMS-free/DFL-free, STAL small-target assignment, ~3–6 ms ANE, AGPL-3.0) strictly supersedes `YOLO11n`; **`RF-DETR Nano`** (ICLR 2026, Apache-2.0, 48.0 AP, ~22–26 ms LiteRT) is #1 commercial-safe contender (with `YOLOX-S` Apache-2.0 pure-CNN backup); **`YOLOE-26n`** unlocks Day-1 zero-shot simulation & 5× faster dataset pre-labeling; skip `YOLO12` and `D-FINE`/`DEIM` on smartphones due to ANE/LiteRT op fallbacks (`grid_sample` / attention).
     - Designed pluggable `DetectorBackend` + `tools/audit_edge_ops.py` ANE/LiteRT Op Linter.
   - **Control FSM & BLE:** Single-source pure-Dart `packages/tennisbot_core` (0 Flutter imports), 1-slot latest-wins BLE write conflation, symmetric 1000 ms telemetry watchdog, 12-state `BallChaseFsm` with 9-tier safety hierarchy, slew-rate wheelie/inrush guard (1-tick safety bypass), and `0.55 s` blind-spot capture coast.
   - **Two-Layer Simulation Sandbox:** Layer A browser court sandbox compiling exact `packages/tennisbot_core` via `dart compile js` (zero drift) + Layer B real ONNX model replay & 9-scenario headless regression suite (`S01`–`S09`).
3. Captured user preference for **subagent model/quota tiering** (`flash`/`flash_lite` for scaffolding, unit tests, lookups; `pro`/`inherit` for deep architecture, native NPU, safety verification) in `memory/long-term/conventions.md`.

## Artifacts / Files Touched
- `docs/app-requirements-and-design.md` (new unified spec)
- `memory/working.md`, `memory/long-term/conventions.md`, `memory/sessions/2026-12-08-app-requirements-design.md`

## Unresolved Issues & Exact Next Steps
1. Await user sign-off on the 5 open decisions in `docs/app-requirements-and-design.md` §7 (model license priority, iPhone test devices, safety UX defaults, firmware protocol alignment, build order).
2. Upon sign-off, spin up model-tiered implementation subagents (`flash` + `pro`) to build Phase 1A (`packages/tennisbot_core` + Layer A Interactive Browser Sandbox + Layer B 9-Scenario & ONNX Model Benchmark) and Phase 1B (`app_flutter` + `packages/tennis_vision`).
