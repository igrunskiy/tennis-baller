# Session 2026-12-09 — Iterations 7–16 (V8.2 Lock, Full CI Green, Field Tools)

- **Conversation:** `794875b5-bb2b-42a3-8571-e12f8eed8f56`
- **Status:** Complete & verified **4/4 GitHub Actions CI green** across Linux, macOS-15 Xcode (`flutter build ios --no-codesign`), and PlatformIO ESP32 (`esp32dev` + `esp32dev_usb_bench`).

## Delivered in Iterations 7–16
- **V8.2 Low-Profile Geometry Synced:** Locked hardware thread's exact V8.2 dimensions (`+209 mm` active flap edge, `+97 mm` ramp lip, `±134 mm` singulator wings, `24`-ball default) into `protocol/tennisbot_spec.json`, `packages/tennisbot_core/lib/src/geometry.dart`, and `firmware/include/tennisbot_protocol.h`, enforced 5 ways by `tools/sync_spec.py --check` (`JSON == Dart == Swift == C++ == Web`).
- **Native iOS Field Capabilities (`app_flutter/ios/Runner/`):**
  - Hardware `<= 1/500 s` `activeMaxExposureDuration` shutter cap (kills scan blur, R13).
  - `AVSpeechSynthesizer` spoken court alerts (`Basket full`, `Person detected`, `Battery low`, `Emergency stop`) + firmware protocol mismatch gate.
  - Full-resolution `1920×1440` JPEG snapshot capture (`Documents/captures/` + `metadata.jsonl`, exposed via iOS Files app) + E5 45-min sun-soak thermal/battery logger.
  - Zero-dependency `SettingsStore` persisting DIY motor polarity, E1 mount height/pitch presets (`V8.2 Arch 0.30m / 21°` vs `Tall Mast 0.42m / 15°`), and basket capacity (`5/5` Flutter tests).
- **ESP32 Firmware (`firmware/`):** Arduino-ESP32 Core 2.x & 3.x compatible LEDC PWM (`ledcAttach`), `180 ms` IR ball-count debounce, instant `25 ms`-throttled BLE event notify on arm/ball/fault edges (`5/5` C++17 host tests + real PlatformIO Xtensa CI build).
- **Zero-Xcode Bench & Offline Tools:** `web_controller/index.html` (JS syntax checked in CI), `packages/tennisbot_core` expanded to `14/14` unit tests + `8/8` closed-loop scenarios (`S01`–`S08`), `tools/export_yolox_coreml.py` (`--attach-nms`), `tools/analyze_flight_log.py` (`4/4` Python tests), `docs/bringup-checklist.md`, and `docs/gate1-yolox-training-recipe.md`.

## Next (Physical Hardware & Court)
1. Follow `docs/bringup-checklist.md`: print V8.2 STLs, flash ESP32, bench-test via `web_controller/index.html`, deploy iOS app via Xcode.
2. Run Gate 0a (`E1`/`E3`/`E5`), collect Gate 1 full-res frames, fine-tune Apache-2.0 YOLOX-Tiny (`docs/gate1-yolox-training-recipe.md`), and bundle `TennisBotDetector.mlpackage`.
