# TennisBot (`tennis-baller`)

Under-\$200 DIY, 3D-printable autonomous tennis-ball pickup robot using a docked iPhone (Flutter + native CoreBluetooth + headless Core ML ANE / CoreMotion IMU) bridged over BLE to an ESP32-WROOM-32 motor & safety controller.

## Repository Layout

| Path | Purpose |
| :--- | :--- |
| [`protocol/tennisbot_spec.json`](./protocol/tennisbot_spec.json) | Single source of truth for BLE UUIDs, bitmasks, camera pose, and metre-based safety thresholds |
| [`packages/tennisbot_core/`](./packages/tennisbot_core/) | Pure-Dart BLE codec, IMU pinhole geometry, mode-scoped safety FSM, JSONL `FlightRecorder`, `MotorPolarity`, unit tests, and closed-loop `S01`–`S06` + video replay CLI |
| [`app_flutter/`](./app_flutter/) | Lean iOS-first Flutter app (pure-black OLED Auto HUD + Manual/Bench deck) + native Swift `CoreBluetooth` & headless `0.5x`/IMU/Core ML `.scaleFill` managers (`ios/Runner/`) |
| [`firmware/`](./firmware/) | ESP32-WROOM-32 PlatformIO NimBLE firmware (`src/main.cpp`), generated protocol header, Arduino-free `tennisbot_safety.h`, and host C++17 safety tests |
| [`tools/`](./tools/) | `sync_spec.py` (JSON == Dart == Swift == C++ drift verifier), `audit_edge_ops.py` (Apache/MIT license & ANE op gate), `e1_e3_offline_eval.py` (Gate 0a pixel budget & replay JSONL) |
| [`docs/`](./docs/) | v1.1 spec, adversarial red-team review, and Gate 0a iPhone test checklist (`E1`, `E3`, `E5`) |

## Quick Verification

```bash
# 1. Verify canonical spec sync across JSON, Dart, Swift, and C++
python3 tools/sync_spec.py --check

# 2. Run pure-Dart unit tests + closed-loop S01-S06 court scenarios
cd packages/tennisbot_core && dart analyze --fatal-infos && dart run test/run_all.dart && dart run bin/replay.dart

# 3. Run Flutter app analyzer & widget/bridge tests
cd app_flutter && flutter pub get && flutter analyze && flutter test

# 4. Run ESP32 SafetyController C++17 host tests
g++ -std=c++17 -Wall -Wextra -Werror -Ifirmware/include firmware/test/test_safety.cpp -o /tmp/test_safety && /tmp/test_safety
```

## Shared Multi-Conversation Memory
This repository uses a git-backed tiered memory system so multiple Antigravity conversations stay in sync:
- **[`AGENTS.md`](./AGENTS.md)** — Tier 1 always-on core memory & 5-minute sync protocol.
- **[`memory/working.md`](./memory/working.md)** — Tier 2 short-term working memory.
- **[`memory/long-term/`](./memory/long-term/)** — Tier 3 architecture & conventions.
- **[`memory/decisions/`](./memory/decisions/)** — Tier 4 ADRs (`0001`–`0006`).
- **[`memory/handoffs/`](./memory/handoffs/)** — Cross-thread handoffs between app/vision and hardware threads.
