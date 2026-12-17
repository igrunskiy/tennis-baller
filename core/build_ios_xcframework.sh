#!/usr/bin/env bash
# Builds TennisBotCore.xcframework (arm64 iOS device + arm64/x86_64 Simulator)
# from the frozen V7.3b C++17 core for linking into app_flutter/ios/Runner.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="$ROOT/build_ios"
rm -rf "$OUT"
mkdir -p "$OUT/iphoneos" "$OUT/iphonesimulator"

CXXFLAGS="-std=c++17 -O2 -I$ROOT/include -fvisibility=default -fno-exceptions"

xcrun --sdk iphoneos clang++ $CXXFLAGS -arch arm64 -mios-version-min=14.0 \
  -c "$ROOT/src/tennisbot_c_api.cpp" -o "$OUT/iphoneos/tennisbot_c_api.o"
xcrun --sdk iphoneos ar rcs "$OUT/iphoneos/libtennisbot.a" "$OUT/iphoneos/tennisbot_c_api.o"

xcrun --sdk iphonesimulator clang++ $CXXFLAGS -arch arm64 -mios-simulator-version-min=14.0 \
  -c "$ROOT/src/tennisbot_c_api.cpp" -o "$OUT/iphonesimulator/tennisbot_c_api_arm64.o"
xcrun --sdk iphonesimulator clang++ $CXXFLAGS -arch x86_64 -mios-simulator-version-min=14.0 \
  -c "$ROOT/src/tennisbot_c_api.cpp" -o "$OUT/iphonesimulator/tennisbot_c_api_x86_64.o"
lipo -create \
  "$OUT/iphonesimulator/tennisbot_c_api_arm64.o" \
  "$OUT/iphonesimulator/tennisbot_c_api_x86_64.o" \
  -output "$OUT/iphonesimulator/libtennisbot.a"

xcodebuild -create-xcframework \
  -library "$OUT/iphoneos/libtennisbot.a" -headers "$ROOT/include" \
  -library "$OUT/iphonesimulator/libtennisbot.a" -headers "$ROOT/include" \
  -output "$OUT/TennisBotCore.xcframework"

echo "Built $OUT/TennisBotCore.xcframework"
