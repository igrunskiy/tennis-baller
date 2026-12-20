# Session Handoff — `OP-COURT POCKET` (`ballboy/`) Launch

- **Date:** `2026-12-20`
- **Branch:** `feat/ballboy-mini`
- **Spec & Plan:** [`docs/superpowers/specs/2026-12-20-ballboy-mini-design.md`](../../docs/superpowers/specs/2026-12-20-ballboy-mini-design.md) & [`docs/superpowers/plans/2026-12-20-ballboy-mini.md`](../../docs/superpowers/plans/2026-12-20-ballboy-mini.md)

## Summary of Work & Decisions
- Brainstormed, adversarially audited, stress-tested, and built the **`ballboy/`** subfolder for **OP-COURT POCKET** — a 3-ball (`272 × 165 × 132 mm` folded, `1.56 kg / 3.44 lb` dry, `~$148` DIY) single-tube tilting net ball boy sharing main TennisBot's brains and `4S 12.8V 3Ah LiFePO4` battery ecosystem.
- **Hardware Architecture Locked:** Flat (`0°`) pickup via flared `140 mm` TPU funnel + twin spring-gap `60 mm` side pinch wheels (`2× RS-390` brushed, `0 mA` idle drain, `16.8°` wet-ball bite angle) → constant-force sled → `DS3218 20 kg` `+26°` nose-up tilt (`2.52×` torque margin) → dual-prong `MG90S` 1-ball rocker gate → fixed-base `260 mm` fold-flat carbon pole (`41.7°` lateral tip margin).
- **Software & Safety Built & Verified:**
  - `ballboy/protocol/ballboy_spec.json` + `sync_ballboy_spec.py --check` (C++ & Dart parity, shared main BLE service UUID).
  - `ballboy/firmware/` (`LauncherSafetyController` composing `firmware/include/tennisbot_safety.h`; added backward-compatible `decrement_ball_count()` / `set_ball_count()` to `SafetyController`).
  - `ballboy/core/` (`BallBoyBrain` + `12 m` `NetBallTracker` composing `core/include/tennisbot/ekf.hpp`; Practice acoustic-silence mode + Match clicker-only mode + Doubles facing gate + `3 Hz / 15 Hz` adaptive vision).
  - `ballboy/sim/` (closed-loop `ctypes` match/toss/battery simulator: `0` rally intrusions, `0` back-turned tosses, `~5+ h` robot-only runtime).
  - `ballboy/cad/` (parametric X1C support-free OpenSCAD `<= 145 mm` parts + 6-invariant verifier + printing guide).
  - `packages/tennisbot_core/` (`LaunchCmd` / `LaunchTelem` codec) + `app_flutter/lib/services/ballboy_session.dart`.

## Next Steps
- Merge `feat/ballboy-mini` into `main` once Founder reviews.
- Print `ballboy/cad/ballboy_pocket_3ball.scad` Plates 1–3 on Bambu Lab X1 Carbon and run the Hardware-First 10/10 wet+dry ball bench pickup & 1-bounce toss calibration gate.
