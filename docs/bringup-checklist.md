# TennisBot V8.2 — End-to-End Hardware, Firmware & iPhone Bring-Up Checklist

## 0. Test Ball Detection & Steering Vectors on iPhone Today (No Robot Needed)
- **Option A — macOS with Xcode (recommended):**
  1. Plug in your iPhone (`iOS 16+`) and run:
     ```bash
     cd app_flutter && flutter pub get && open ios/Runner.xcworkspace
     ```
  2. Select your Apple ID under **Runner → Signing & Capabilities** (free Apple ID works for 7-day local installs) and hit **Run (▶)**.
- **Option B — Windows/macOS without Xcode (Sideloadly / AltStore):**
  1. Open the latest green **CI** run on GitHub Actions → download **`TennisBot-iOS-unsigned-ipa`** (`TennisBot-unsigned.ipa`).
  2. Drag `TennisBot-unsigned.ipa` into **Sideloadly** or **AltStore** with your free Apple ID to install on your iPhone.
- **Optional Day-1 Neural Network (Ball + Person Detection, 100% Apache-2.0):**
  Want real neural-network detection of BOTH **`sports ball`** AND **`person`** on Day 1 (before fine-tuning)? Run one command on your Mac/Linux box before opening Xcode:
  ```bash
  pip install onnx coremltools
  python3 tools/fetch_day1_coreml_model.py --out app_flutter/ios/Runner/TennisBotDetector.mlpackage
  ```
  Then add `TennisBotDetector.mlpackage` to the **Runner** target in Xcode (`Copy Bundle Resources`) and hit **Run (▶)**. Tab 1 automatically upgrades to **`coreml` (ANE)** — tap **`Det: Auto / Yellow`** on court to A/B compare live!
- **On the court (Tab 1: Vision Test opens by default):**
  - Tap **Start Cam** — the built-in Day-1 `320×240` optic-yellow detector runs immediately at `< 2 ms` (or Core ML ANE if `TennisBotDetector.mlpackage` is bundled).
  - Hold the iPhone in **either landscape orientation** (both `LandscapeRight` and `LandscapeLeft` auto-align preview, boxes, and IMU roll!) at `~0.44 m / 15°` (V8.6-R upright default) or `~0.30 m / 21°` compact.
  - Watch the live **cyan IMU horizon**, **green `324 mm` V8.6-R intake funnel corridor**, **bounding boxes with distance (m) & pixel width**, and the **glowing steering vector arrow** (`← TURN LEFT / ↑ MOVE STRAIGHT / → TURN RIGHT` + `L/R/Belt %`).
  - Tap **Voice** to hear hands-free `"Left / Straight / Right"` cues while holding the phone near ground level.
  - Tap **Lens: 0.5x / 1x**, **Light: normal / sun / shade**, **Det: Yellow / Auto**, and **Spd: 85%** live, and **Snap 1920** to save full-res frames into the iOS **Files** app (`On My iPhone → TennisBot → captures/`).

## 1. Flash & Bench-Test the ESP32 (Zero Xcode Needed)
1. Install PlatformIO CLI (`pip install platformio` or VS Code PlatformIO extension).
2. **USB-only bench test (no LiPo connected):**
   ```bash
   pio run -d firmware -e esp32dev_usb_bench -t upload
   ```
   *(Uses compile-time `-DTENNISBOT_USB_BENCH=1`; production firmware never bypasses LiPo cutoff on a broken wire.)*
3. **Production LiPo firmware (mandatory before attaching 3S LiPo):**
   ```bash
   pio run -d firmware -e esp32dev -t upload
   ```
4. Verify BLE & motor polarity before mounting wheels/belt:
   - Open [`web_controller/index.html`](../web_controller/index.html) in Chrome (Desktop/Android) or Bluefy (iOS).
   - Tap **Connect BLE** → confirm **`CONNECTED v1`** (`TennisBot`, `4f540001-...`).
   - Confirm `TELEM` shows realistic battery voltage (`47kΩ/10kΩ + 100 nF` divider on `GPIO 34`).
   - Tap **FWD**, **LEFT**, **RIGHT**, and **+100% Intake**; verify direction and use **ESTOP LATCH / CLEAR ESTOP**.

## 2. Mechanical Bench Gate (V8.2 Low-Profile Flighted Belt)
- Print all 10 STLs from [`cad/stl_v8_phase1/`](../cad/stl_v8_phase1/) following [`cad/README_X1C_PRINTING.md`](../cad/README_X1C_PRINTING.md).
- Verify top-mounted main power switch cuts `12 V` to `MDD3A` and `TB6612FNG`, and `15 A` slow-blow fuse is inline on `B+`.
- **Pass gate:** 10/10 dry + damp + wall-adjacent balls lifted cleanly over the `42°` slotted ramp into the `24`-ball basket at `10.0 V`, with crest IR (`GPIO 22`) incrementing `ball_count` in `TELEM`.

## 3. Deploy the iOS App (`app_flutter/`) to iPhone 13+
1. On macOS with Xcode installed:
   ```bash
   cd app_flutter && flutter pub get && open ios/Runner.xcworkspace
   ```
2. Select your Apple ID under **Signing & Capabilities** (free Apple ID works for 7-day local installs; \$99/yr only for TestFlight/App Store).
3. Run on your iPhone (`iOS 16+`).

## 4. Run Gate 0a Field Checks (`E1`, `E3`, `E5`)
Full details in [`docs/gate0a-iphone-experiments.md`](gate0a-iphone-experiments.md):
- **E1 (Pixel budget & mount height):** Open **Manual / Bench → Snap 1920×1440** on a tripod at `0.30 m / 21°` and `0.42 m / 15°` with balls at `1–12 m` and a person at `0.8 m` & `1.5 m`. Pull images + `metadata.jsonl` from the iOS **Files** app (`On My iPhone → TennisBot → captures/`). Slice far-strip tiles with:
  ```bash
  python3 tools/e1_e3_offline_eval.py --image court.jpg --export-tiles build/tiles
  ```
- **E3 (Permissive CNN Core ML speed):** Export Apache-2.0 **YOLOX-Tiny** (or MIT **YOLOv9-t P2** / Apache **RTMDet-tiny**) via:
  ```bash
  python3 tools/export_yolox_coreml.py --onnx yolox_tiny.onnx --code-license Apache-2.0 --weights-license Apache-2.0
  ```
  Open the `.mlpackage` in Xcode **Performance** tab on your iPhone (target `>= 95%` ANE, `<= 12 ms` at `640×480`).
- **E5 (45-min sun soak):** In direct sun (**phone NOT charging**), tap **Start E5 Sun Soak** in **Manual / Bench** for 45 min, then **Copy E5 Log**.

## 5. Bundle Trained Model & Autonomous Court Test
1. Drop the compiled winning Core ML model into `app_flutter/ios/Runner/` as **`TennisBotDetector.mlpackage`** (Xcode compiles it to `TennisBotDetector.mlmodelc`, automatically loaded by `TennisBotVisionManager.swift` with `.scaleFill` + 3-tile horizon strip).
2. Dock phone in the keyed landscape-left cradle (verify `TILT 21°` pill is green in **Auto HUD**), tap **Connect → START AUTO**.
3. After each test run, tap the **Copy JSONL log** icon on **Auto HUD** to inspect every FSM transition, `CMD`, and `TELEM` tick.
