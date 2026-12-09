# Session 2026-12-09 — Iterations 1–6 (Core, iOS App/Swift Bridge, Replay, Firmware, CI)

- **Conversation:** `794875b5-bb2b-42a3-8571-e12f8eed8f56`
- **Decisions Locked:** D1–D7 ([ADR-0006](../decisions/0006-vision-model-license-platform-hires.md), [`docs/design-review-adversarial.md` §7](../../docs/design-review-adversarial.md)); baseline **iPhone 13 (A15, iOS 16+)**; permissive Apache/MIT CNNs only (`YOLOX-Tiny` default, `YOLOv9-t P2`, `RTMDet-tiny`).

## Delivered & Verified
1. **Canonical Spec & Sync:** `protocol/tennisbot_spec.json` + `tools/sync_spec.py` (enforces JSON == Dart == Swift == C++ with zero drift).
2. **Pure-Dart Core (`packages/tennisbot_core/`):** BLE codec + idempotent `ResetEpochController`, IMU pinhole horizon & metre projection + `3× 640×192` far-strip tiling, `PersonGuard` (1-hit slow, 2-of-3 stop, `<0.8m` manual resume), `NetBlacklist`, mode-scoped `BallChaseFsm` + `MotionSmoother`, `FlightRecorder` (JSONL), `MotorPolarity`, 9/9 unit tests, and 6/6 deterministic closed-loop scenarios (`bin/replay.dart`, which caught & fixed a far-strip TTL spinning bug in S04) + real-video JSONL replay.
3. **iOS-First Flutter App (`app_flutter/`):** Pure-black OLED Auto HUD + Manual/Bench tab + `MockBotTransport` + native Swift `TennisBotBleManager.swift` (`CoreBluetooth` 1-slot latest-wins) & `TennisBotVisionManager.swift` (headless `0.5x` `1920×1440`, `CoreMotion` IMU, `VNCoreMLRequest` `.scaleFill`, rotating 3-tile far strip, thermal monitor) registered in `project.pbxproj` (`IPHONEOS_DEPLOYMENT_TARGET = 16.0`), `Info.plist` keyed landscape-left. `flutter analyze` clean, 3/3 tests passing.
4. **ESP32 Firmware (`firmware/`):** PlatformIO config (`esp32dev` + explicit `esp32dev_usb_bench` env), generated `tennisbot_protocol.h`, Arduino-free `tennisbot_safety.h` (450 ms watchdog, latched ESTOP, `reset_epoch`, 1000 ms battery sag dwell + 10.5 V latch, no `vbat<3V` bypass, `BASKET_FULL` vs `CHUTE_JAM` disambiguation), `src/main.cpp` aligned to `architecture.md` GPIO pin map + V8 single-motor flighted belt, and 4/4 C++17 host tests passing under `-Wall -Wextra -Werror`.
5. **Gate 0a Tools & Docs:** `docs/gate0a-iphone-experiments.md` (E1/E3/E5), `tools/audit_edge_ops.py` (license + ANE op gate), `tools/e1_e3_offline_eval.py`, reconciled `memory/long-term/architecture.md` to v1.1, and `.github/workflows/ci.yml` (Linux + macOS `flutter build ios --no-codesign`).

## Next
- Check GitHub Actions `ios-build-check` on macOS-15 runner and fix any Swift compiler quirks if Xcode flags any.
- Await hardware thread reply to `memory/handoffs/2026-12-09-app-to-hardware.md` (V8 camera-to-intake offset & basket capacity) and user's Gate 0a E1/E3/E5 phone results.
