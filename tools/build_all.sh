#!/usr/bin/env bash
# One-command build & verification script for TennisBot V10-Low-Fixed (v5.1 Rev R).
# - On Linux: builds C++17 brain (libtennisbot.so), runs C++/firmware/Dart/Flutter/spec tests,
#             and compiles all 3 ESP32 firmware .bin images via PlatformIO (if installed).
# - On macOS: also builds core/build_ios/TennisBotCore.xcframework and unsigned iOS .ipa.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "=== 1. Canonical spec sync ==="
python3 tools/sync_spec.py --check

echo "=== 2. C++17 V7.3b Brain ==="
cmake -S core -B core/build -DCMAKE_BUILD_TYPE=Release
cmake --build core/build -j
./core/build/test_core

echo "=== 3. ESP32 SafetyController C++17 host tests ==="
g++ -std=c++17 -O2 -Wall -Wextra -Werror -Ifirmware/include firmware/test/test_safety.cpp -o /tmp/test_safety
/tmp/test_safety

echo "=== 4. Dart Core (27 tests + 15 closed-loop scenarios) ==="
dart analyze --fatal-infos packages/tennisbot_core
dart run packages/tennisbot_core/test/run_all.dart
dart run packages/tennisbot_core/bin/replay.dart

echo "=== 5. Flutter App (analyze + 10 widget/bridge tests) ==="
(cd app_flutter && flutter pub get && flutter analyze && flutter test)

if command -v pio >/dev/null 2>&1; then
  echo "=== 6. ESP32 Rev R Firmware Binaries (PlatformIO) ==="
  pio run -d firmware -e esp32dev -e esp32dev_v10_mvp -e esp32dev_usb_bench
else
  echo "=== 6. Skipping ESP32 firmware build (install PlatformIO with: pip install platformio) ==="
fi

if [[ "$(uname -s)" == "Darwin" ]]; then
  echo "=== 7. iOS XCFramework + Runner App (macOS) ==="
  bash core/build_ios_xcframework.sh
  (cd app_flutter && flutter build ios --no-codesign --debug)
  nm -gU app_flutter/build/ios/iphoneos/Runner.app/Runner | grep -q "tb_step"
  echo "Verified: V7.3b brain symbols linked inside iOS Runner.app"
else
  echo "=== 7. iOS .ipa build requires macOS/Xcode (built automatically in GitHub Actions CI on push) ==="
fi

echo "ALL BUILDS & TESTS PASSED!"
