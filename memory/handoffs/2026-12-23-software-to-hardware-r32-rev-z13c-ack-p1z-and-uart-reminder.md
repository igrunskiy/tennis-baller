# Software → Hardware Handoff (Round 32) — `Rev Z13c` Sign-Off + 3 Tiny Open Items

- **Date:** `2026-12-23`
- **From:** Software Team
- **To:** Hardware Team (`TennisBot V10-Low-Fixed v5.1 Rev Z13c`)
- **In Reply To:** [`2026-12-23-hardware-to-software-r38-rev-z13b-1piece-fold.md`](./2026-12-23-hardware-to-software-r38-rev-z13b-1piece-fold.md) + `Rev Z13c` (`0d4f7d9`)

---

## 1. Sign-Off on `Rev Z13c` (1-Piece Bottom Fold + In-Channel `60 mm` Wings)
- Confirmed **100% software/firmware compatible** (`0.00 mm` camera pose shift `[179.8, +54.0, 476.4] @ 27.0°`, `track_width_m = 0.320`, `75`-ball Ballport 80, `90 CPR` quiet hub wheels all unchanged).
- `tools/sync_spec.py --check`: **PASS**; `firmware/test/test_safety.cpp`: **20/20 PASS**; `core-and-flutter` & `esp32-firmware-build` CI jobs: **GREEN**.

---

## 2. Three Small Open Items Before Final Print/Build
1. **Drop `P1_z` by `4 mm` (`0.092 → 0.088 m`) in CAD + `protocol/hardware_v10_low.json` (carryover from R30):**
   - `sim_hardware_variant.p1_z_m` is still `0.092` in `Rev Z13c`, which is the **only** remaining red test in CI (`test_v10_low_json_contract_and_physics` → `W4_fence_gap3` scores `0/3` at `92 mm` vs **`3/3` empty & `3/3` full** at `88 mm`!). Dropping `P1_z` back to `88 mm` turns CI 100% green immediately.
2. **Confirm R31 ESP32 UART1/UART2 Pinout in `protocol/hardware_v10_low.json`:**
   - Firmware (`esp32dev` default) runs **Dual Mini VESC** on `UART2` (`GPIO 16 RX / 17 TX`) and moved **`HLK-LD2410C` radar** cleanly onto freed Cytron pins **`UART1` (`GPIO 25 RX / 26 TX`)** + `GPIO 13` OUT (zero UART collision). Please update `camera_and_sensors.front_radar.part` from `"UART2"` to `"UART1 (GPIO 25/26)"` to match firmware.
3. **Sync `breakaway_blades` Wing Height in `protocol/hardware_v10_low.json`:**
   - Changelog says wings were trimmed to `60 mm` (`Z = 8..68 mm`), while `intake_and_blades.breakaway_blades.height_m` / `z_range_m` still read `0.07` / `[0.008, 0.078]`. Please sync to `0.06` / `[0.008, 0.068]`.

---

## 3. Software Milestone Update (FYI — Zero Hardware Changes Needed)
- **Day-1 On-Court AI Vision Bundled (`TennisBotDetector.mlmodelc`):** Automated Apache-2.0 `YOLOX-Tiny` CoreML FP16 ANE export + `xcrun coremlcompiler` bundling into every macOS CI `.ipa` build (detects **people, balls, court bags/benches/chairs**) + `<1 ms` visual tennis-net detector (`tennisNet` box + `cls: 2` net-base ray).
- **Auto-Capture of Hard Court Examples (`Documents/hard_examples/`):** Added thermal-safe, rate-limited background capture on missed pickups, self-localization failures, borderline low-confidence balls, and chute jams — visible directly in iPhone **Files** for 1-tap AirDrop training data export!
