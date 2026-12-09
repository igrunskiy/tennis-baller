# TennisBot Mobile App & Simulation Sandbox — Requirements & Design Specification (v1.1)

- **Status:** **v1.1 Active (Post-Red-Team Revision — Decisions D1–D7 Locked)**
- **Updated:** 2026-12-09 (v1.0 drafted 2026-12-08)
- **Repository:** `igrunskiy/tennis-baller`
- **Authoritative Sources:** [Adversarial Review & Decisions §7](design-review-adversarial.md) · [ADR-0006](../memory/decisions/0006-vision-model-license-platform-hires.md) · [`protocol/tennisbot_spec.json`](../protocol/tennisbot_spec.json) · [Gate 0a iPhone Checks](gate0a-iphone-experiments.md) · [`packages/tennisbot_core`](../packages/tennisbot_core/)

> [!IMPORTANT]
> **v1.1 Delta (overrides v1.0 sections below where they differ):**
> 1. **Platform & License:** iOS first (baseline **iPhone 13, A15, iOS 16+**), permissive Apache/MIT/BSD code & weights only (**YOLOX-Tiny** default; **YOLOv9-MIT-P2** / **RTMDet-tiny** in E3; AGPL YOLO26/YOLOE and RF-DETR dropped).
> 2. **Resolution & Geometry:** `1920×1440` capture → `640×480` near pass (15 FPS) + `3× 640×192` IMU-horizon far-strip tiles (3–5 Hz). All FSM thresholds are in **ground metres** using per-frame IMU pitch/roll (replaces fixed `cy`/`bottom` magic numbers).
> 3. **Safety & FSM (`packages/tennisbot_core`):** Mode-scoped priority (`MANUAL` and `IDLE`/`PAUSED`/`BASKET_FULL`/`FAULT` cannot be hijacked by `person`), `250 ms` vision-freshness watchdog, 1-hit slow / 2-of-3 person stop + manual resume `< 0.8 m`, interruptible `blindCoast` suppressed near net, 1-tick instant zero on safety stops, 8 s net-ball blacklist, idempotent `reset_epoch` ack, latched software `ESTOP`, top-mounted main power switch (no dedicated E-stop/remote clicker in MVP).
> 4. **Scope & Build Order:** Layer A browser sim, Return-to-Cart, Coach 50, Tank Mode, and Mode 2.0 seams deferred. Gated order: Gate 0a (E1/E3/E5) + Gate 0b (hardware lock) → Gate 1 (full-res data) → Gate 2 (iOS MVP).

---

## 1. Executive Summary

This specification defines the complete **Product Requirements**, **UX Flows**, **On-Device Vision & 2026 Model Strategy**, **Flutter Control/BLE Architecture**, and **Two-Layer Model & Autonomy Simulation Sandbox** for the TennisBot mobile app (**iOS primary + Android parity** via Flutter).

### Key Architectural Highlights
1. **Single-Source Pure-Dart Core (`packages/tennisbot_core`):** Zero Flutter/platform imports. Houses the 12-state `BallChaseFsm`, `BallTracker`, `MotionSmoother`, and 4-byte `CMD` / 6-byte `TELEM` BLE codec — shared verbatim across the **iOS/Android Flutter app**, **Linux headless CI benchmarks (`dart test`)**, and the **browser interactive simulator (`dart compile js`)**.
2. **Thin In-Repo Native Vision Plugin (`packages/tennis_vision`, ~300 LOC Swift + ~350 LOC Kotlin):** Avoids known `0.5x` ultra-wide lock and preview-coupling bugs in off-the-shelf Flutter camera/YOLO plugins. Delivers direct `.builtInUltraWideCamera` / CameraX `0.5x` lock, hyperfocal AF + `-0.35 EV` outdoor AE, **zero-copy `CVPixelBuffer` → CoreML ANE (FP16)** and **LiteRT GPU (FP16)**, headless pure-black OLED mode, OS thermal monitoring, and a clean plug-in seam for Mode 2.0 (`Depth-Anything-V2-Small` + `ARKit`/`ARCore` VIO).
3. **Model-Agnostic Vision Pipeline + Pluggable Simulator Benchmark (`DetectorBackend`):** Benchmarks the top 3 verified 2026 candidates side-by-side in our simulator before locking production weights:
   - **`YOLO26n`** (Jan 2026, AGPL-3.0) — native NMS-free + DFL-free, **STAL** small-target assignment (`8–16 px` balls), ~3–6 ms on iOS ANE (supersedes `YOLO11n`).
   - **`RF-DETR Nano`** (ICLR 2026, **Apache-2.0**) — #1 commercial-safe contender (`48.0` COCO AP, NMS-free, ~22–26 ms on LiteRT GPU/NPU), with **`YOLOX-S` (Apache-2.0)** as pure-CNN thermal backup.
   - **`YOLOE-26n`** (zero-shot open-vocab) — Day-1 zero-training simulator baseline and 5× faster pre-labeler for your first 300–500 real court frames.
4. **Two-Layer Simulation Sandbox:**
   - **Layer A:** Interactive browser court sandbox (top-down V7 kinematics + simulated `0.5x` `21°` camera view w/ YOLO bboxes & tracker IDs + pure-black OLED HUD + live `CMD`/`TELEM` byte monitor + noise/fault injectors + hot-reloaded tuning sliders).
   - **Layer B:** Real ONNX/TFLite/PyTorch model replay over synthetic & real court clips + 9 deterministic headless safety/collection scenarios (`S01`–`S09`) with automated pass/fail KPIs.

---

## 2. Product Requirements (PRD)

### 2.1 Personas & Core Workflows
| Persona | Setup | Core Workflow |
| :--- | :--- | :--- |
| **Solo Player** *(Primary)* | 32-ball solo basket, docked iPhone/Android on `17 mm` arm + `90°` USB-C + white PETG sun visor | Verify green Pre-Flight → tap **Start** → Pure-Black OLED HUD → *"Basket ready!"* at cart → lift & pour `< 5 s` → **Reset & Resume**. |
| **Coach (50-Ball)** | `COACH_50` basket (`48`-ball trigger), students on court | High-throughput drills with strict `person` hard-stop, thermal resilience, and rapid unloads. |
| **Builder / Bench-Tester** | Phase 1 intake rig or full chassis on bench (3S LiPo or USB `< 3.0 V`) | Connect BLE → **Manual & Bench Test** (`USB BENCH` badge) → verify motor polarity, V7 intake launch, reverse-unjam, `KW11-3Z` arms, and IR counter. |
| **ML Dataset Collector** | Docked phone (`0.5x`, `20–22°` down-tilt) on real courts | Capture 300–500 court frames (manual snap or 1–2 FPS + hard-example auto-capture) → prune locally → export ZIP via OS Share Sheet. |

### 2.2 Functional Requirements (Summary)
- **Onboarding & Lifecycle (`FR-1..FR-3`):** Camera (`0.5x` check), BLE (`NSBluetoothAlwaysUsageDescription`, Android 12+ `BLUETOOTH_SCAN` `neverForLocation` + `BLUETOOTH_CONNECT`, zero location prompt), Audio permissions; first-run safety checklist (10A fuse, `5.00 V` `MP1584`, non-marking wheels/PU casters, sun visor); Landscape lock + `wakelock_plus` during active modes.
- **BLE Transport (`FR-4..FR-7`):** Scan by Service UUID `4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01` (matches `TennisBot` & legacy `TennisBot-V5`, no PIN); 15 Hz `WRITE_NR` 4-byte `CMD` with single-in-flight latest-wins conflation; 6-byte `TELEM` notify decode (`4 Hz` + switch/ball edges) + `1000 ms` stale-link watchdog; bounded reconnect always landing in **`PAUSED_USER`** (never auto-driving).
- **Autonomous Vision & Control (`FR-8..FR-10`):** Fixed `0.5x` ultra-wide 15 FPS capture → on-device CoreML/LiteRT FP16 inference (4 classes: `tennis_ball`, `person`, `tennis_net`, `tennis_cart`) → `BallTracker` → `BallChaseFsm`; collapsible Vision Debug Overlay that **auto-collapses after `15 s`** back to pure-black OLED.
- **Manual & Bench Test (`FR-11..FR-13`):** Spring-return virtual joystick + toggleable **Dual-Slider Tank Mode**; intake roller slider (`0..+100%`) with bench Hold/Latch; momentary **Reverse Unjam (`-80%`)**; **Reset Ball Count** (`CMD bit1`); live `L-ARM`, `R-ARM`, `IR`, `WATCHDOG`, `LOW_BATT`, `UNJAM`, `ESTOP`, `seq`, and `USB BENCH (< 3 V)` indicators.
- **Return-to-Cart & Unload (`FR-14..FR-15`):** Trigger on `ball_count >= targetBallCapacity` (`30` solo / `48` coach) or `ball_count > 0` with `> 15 s` empty scan; intake OFF; locate `tennis_cart` until `bottom > 0.82` or `area > 0.28` (or `20 s` fallback stop in place); chime *"Basket ready!"* + **Reset Count & Resume** (`CMD bit1` until `ball_count == 0`).
- **Safety, Thermal & Battery (`FR-16..FR-19`):** Tap-anywhere E-STOP/PAUSE on OLED HUD; hardware E-Stop (`GPIO 23`) lockout sync; OS thermal shedding (`T0 15 FPS` → `T1 10 FPS` → `T2 5 FPS + 60% drive cap` → `T3 Critical pause + camera stop`); pause drive during `TELEM.UNJAMMING` and fault on `>= 3` unjams in `15 s`; battery warn at `10.5 V`, hard lockout on `< 9.9 V` `LOW_BATT`.
- **Settings & Offline Capture (`FR-20..FR-21`):** Persistent local profiles (`Solo 32` / `Coach 50` / Custom, `kpTurn`, speeds, thresholds, `AUTO_UNJAM_EN`, audio); offline court frame capture (`640×480` JPEG + `manifest.jsonl` auto pre-labels) with local gallery pruning & `.zip` Share export.

### 2.3 Non-Functional Requirements
- **Thermal & Power (`NFR-1..NFR-2`):** Hard-cap inference at `15 FPS` (`<= 25 ms` NPU inference, `<= 40%` duty cycle), headless camera (unmount preview surface during run), `>= 90%` `#000000` pure-black OLED HUD → target `>= 45 min` continuous outdoor run under `30°C` sun with PETG visor + `5V/1–2A` USB-C.
- **Latency & Lifecycle (`NFR-3..NFR-4`):** `15 Hz ± 1 Hz` `CMD` TX (`<= 120 ms` p95 detection-to-command); foreground-only driving — on `AppLifecycleState.inactive/paused/detached`, fire immediate `3×` `[0,0,0,ESTOP]` burst (`350 ms` ESP32 watchdog as hardware backstop).
- **Sunlight UX & Offline Testability (`NFR-5..NFR-7`):** `>= 10:1` contrast, `>= 48–72 pt` tabular numerals readable at `3–5 m`, zero network/login dependency, 100% Linux headless testability of `packages/tennisbot_core`.

---

## 3. UX Information Architecture & Screen Flows

```mermaid
flowchart TD
    Launch["App Launch"] --> Onboard{"First Run or\nMissing Perms?"}
    Onboard -- Yes --> Perm["Onboarding & Safety Checklist\n(0.5x Cam, BLE, Audio, Fuse/Visor)"]
    Perm --> PreFlight
    Onboard -- No --> PreFlight["(a) Connect & Pre-Flight Hub\n(BLE, 3S Batt, 20-22° Tilt, Sensor LEDs)"]

    PreFlight -- "Start Auto\n(BLE + Cam + Batt OK)" --> AutoHUD["(b) Autonomous Run\nPure-Black OLED HUD (#000000)"]
    PreFlight -- "Manual / Bench" --> Manual["(c) Manual Control & Bench Deck\n(Joystick/Tank, Intake, Unjam, LEDs)"]
    PreFlight -- "Settings" --> Settings["(d) Settings, Tuning &\nOffline Dataset Capture"]

    AutoHUD -- "Vision Pill\n(Auto-hides 15s)" --> VisionDbg["Collapsible Vision Debug Overlay"]
    VisionDbg -- "15s / Close" --> AutoHUD

    AutoHUD -- "Tap Anywhere /\nPerson / Fault" --> AutoPaused["PAUSED / FAULT Overlay\n(Hold 0.5s to Resume)"]
    AutoPaused -- "Hold Resume" --> AutoHUD
    AutoPaused -- "Exit" --> PreFlight

    AutoHUD -- "Full / Clear >15s\n→ At Cart" --> Unload["READY AT CART\nLift Basket & Pour (<5s)"]
    Unload -- "Reset Count & Resume" --> AutoHUD
    Unload -- "End Session" --> PreFlight
```

### Edge-Case Safety UX Summary
| Event | Robot / Firmware Action | App UX & Recovery |
| :--- | :--- | :--- |
| **Low Battery (`< 9.9 V`)** | Firmware cuts all PWM (`LOW_BATT`) | Full-screen dark-red cutoff alert, halts camera/NPU; unlocks when charged pack `>= 10.5 V` or USB bench `< 3.0 V` connected. |
| **Phone Thermal (`Serious` / `Critical`)** | `Serious`: normal drive (`10 FPS`); `Critical`: `(0,0,0)` | `Serious`: force-close vision overlay, throttle `15→10 FPS`, dim HUD, voice warn. `Critical`: stop `AVCaptureSession`/CameraX, cooling alert, require `30 s` at `<= Fair`. |
| **BLE Drop / `WATCHDOG_STOP`** | ESP32 cuts motors at `<= 350 ms` | High-contrast disconnect alert, auto-reconnect (`3×` over `15 s`), **always lands in `PAUSED_USER`**. |
| **Person Close (`bottom > 0.48`)** | Instant `[0,0,0]` bypassing slew limiter | Amber `PERSON PAUSED` + gentle double tone; resumes after `1.5–2.0 s` continuous clear (or manual tap if configured). |
| **Chute Jam (`IR > 2.0 s`)** | ESP32 reverses roller `550 ms` (`UNJAMMING`) | App holds drive `(0,0)` during unjam; `>= 3` unjams in `15 s` latches `FAULT(CHUTE_JAM)` with spoken alert. |

---

## 4. Vision & ML Pipeline Architecture + 2026 Model Trade-Study

### 4.1 Native Capture & Zero-Copy NPU Plugin (`packages/tennis_vision`)
Off-the-shelf Flutter `camera` and `ultralytics_yolo` plugins cannot reliably lock the physical `0.5x` ultra-wide lens (`flutter#173406`, `yolo-flutter-app#292`) and tie inference to a live GPU preview widget (defeating our black OLED thermal saver). We will build a thin in-repo plugin (~300 LOC Swift + ~350 LOC Kotlin):
- **iOS (`AVFoundation` + `Vision`/`CoreML`):** Direct physical `.builtInUltraWideCamera` (prevents virtual triple-cam silent zoom switching), 4:3 `1280×960` (preserves vertical FOV at `20–22°` down-tilt), SDR 8-bit, EIS OFF, hyperfocal AF lock (`lensPosition: 0.88`), `-0.35 EV` lower-court AE metering, `15 FPS` hardware duration + `alwaysDiscardsLateVideoFrames = true`, zero-copy `CVPixelBuffer` → `VNCoreMLRequest` on **Apple Neural Engine (FP16)**. Explicitly flips Vision's bottom-left origin to canonical top-left `[0, 1]` after un-letterboxing.
- **Android (`CameraX` + `Camera2Interop` + `LiteRT`):** Selects `0.5x` via `minZoomRatio <= 0.65` or widest physical rear camera ID (`getIntrinsicZoomRatio < 0.8` / HFOV calc), `STRATEGY_KEEP_ONLY_LATEST`, `CONTROL_AE_TARGET_FPS_RANGE (15, 15)`, `-0.35 EV`, hyperfocal AF lock, zero-copy `ImageProxy` → `com.google.ai.edge.litert` (`GpuDelegate` FP16).
- **Dart Bridge:** Emits only compact `VisionFrame` structs (`~300–600 B/frame @ 15 Hz`) over `EventChannel` — **zero pixel buffers cross into Dart**. Preview surface unmounts completely during autonomous runs.
- **Thermal Degradation Ladder (`ProcessInfo.thermalState` / `PowerManager.getThermalHeadroom` + battery temp fallback):**
  - `T0 Normal`: 15 FPS, 100% drive, OLED `#000000`
  - `T1 Warm`: 10 FPS, force light model, kill preview & dataset capture
  - `T2 Hot`: 5 FPS vision + **60% drive speed cap** (keeps `10 Hz` tracked `CMD` stream alive so `350 ms` watchdog never false-trips)
  - `T3 Critical`: 0 FPS, stop camera session, `(0,0,0)` safe pause, `30 s` cooldown hysteresis
- **Pure-Dart `BallTracker` & Point Undistortion:**
  - Undistorts only detected box points (~10 pts/frame, `< 0.01 ms`, `k1 = -0.18`) for smooth `steerX` bearing + flat-court range sanity check (rejects yellow glare above horizon `cy < 0.14`).
  - Greedy IoU (`>= 0.20`) + center-distance fallback (crucial during `±38%` `SCAN` spins where tiny balls jump >1 diameter/frame); EMA smoothing (`α = 0.55` balls, `0.80` safety); `minHits = 2` for balls, **`minHits = 1` (zero delay) for `person` and `tennis_net`**; `maxAge = 4` missed frames; `+0.12` sticky-target hysteresis bonus.
  - **Net/Wall Sensor Fusion:** If `tennis_net` was seen at `bottom > 0.55` within the last `1.5 s` and a `KW11-3Z` arm switch trips, classify as **`AVOID_NET`** (roller OFF) instead of `WALL_GLIDE`.
- **Mode 2.0 Extension Seam:** `VisionFrame` includes optional `DepthSummary? depth` (`Depth-Anything-V2-Small` FP16 at 5 Hz on alternate frames sharing the same `CVPixelBuffer`) and `PoseEstimate? pose` (`ARKit` `ARFrame.capturedImage` / `ARCore` `SharedCamera`) with zero breaking changes to Mode 1.0 tests.

### 4.2 2026 Visual Model Comparison Matrix

| Model & Variant | License | NMS-Free | COCO AP | Tiny Ball (`8–16 px`) | iOS CoreML ANE | Android LiteRT | Verdict |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- | :--- |
| **YOLO26n / YOLO26s** *(Ultralytics, Jan 2026)* | **AGPL-3.0** | **Yes** | **40.9 / 47+** | **High** (**STAL** small-target assignment) | **Excellent** (~3–6 ms, 100% CNN, no DFL/NMS) | **Excellent** (~6–12 ms) | **#1 Technical Leader** (upgrade over `YOLO11n`) |
| **RF-DETR Nano / Small** *(Roboflow, ICLR 2026)* | **Apache-2.0** *(Nano–Large)* | **Yes** | **48.0 / 53+** | **Very High** (DINOv2 global context) | **Good** (CoreML; verify ANE/GPU thermal mix) | **Good** (~22–26 ms GPU/Hexagon) | **#1 Apache-2.0 Commercial-Safe Leader** |
| **YOLOX-Tiny / YOLOX-S** | **Apache-2.0** | No | 32.8 / 40.5 | Good (`+P2` easy) | **Excellent** (~4–7 ms, 100% ANE) | **Excellent** | **Best Apache-2.0 Pure-CNN Thermal Backup** |
| **YOLO11n / YOLO11s** *(2024)* | AGPL-3.0 | No | 39.5 / 47.0 | Good | Excellent (~4–8 ms) | Excellent (~8–14 ms) | Proven baseline; superseded by `YOLO26n` |
| **YOLO12n** *(2025)* | AGPL-3.0 | No | 40.6 | Good | Poor–Fair (attention slows ANE) | Poor–Fair | **Skip for mobile** |
| **D-FINE / DEIM** *(2025)* | Apache-2.0 | Yes | 42.8–48.5 | High | Poor (`grid_sample` drops off ANE) | **Too slow** (150–450 ms LiteRT) | **Skip for smartphone** |
| **NanoDet-Plus / MobileNetV4-SSD** | Apache-2.0 | No | 28–34 | Weak `< 14 px` | Blazing (~1–3 ms) | Blazing (~2–4 ms) | Weak far-court ball/net recall |
| **YOLOE-26n** *(Open-Vocab)* | AGPL-3.0 | **Yes** | Zero-shot | Good | Excellent (baked prompt embeddings) | Excellent | **Day-1 zero-shot sim baseline + auto-labeler** |
| **Classical HSV/LAB + Circle** | Public Domain | N/A | Ball only | Fair on clean court; fails glare/shadows | `< 1 ms` CPU | `< 1 ms` CPU | Sim floor only (cannot detect `person`/`net`/`cart`) |

**Shortlist to Benchmark Head-to-Head in Simulator:**
1. **`YOLO26n`** (`640×640` + rectangular `640×480` 4:3 & `P2` stride-4 ablation) — primary speed + tiny-ball candidate.
2. **`RF-DETR Nano`** *(Apache-2.0)* + **`YOLOX-S`** *(Apache-2.0 backup)* — commercial-safe accuracy & thermal comparison.
3. **`YOLOE-26n`** *(zero-shot)* + **`Classical HSV`** — Day-1 zero-training baseline & automated court dataset pre-labeler.

*CI Gate (`tools/audit_edge_ops.py`):* Automatically audits exported ONNX/CoreML/LiteRT graphs for `GridSample`, `ScatterND`, `NonZero`, dynamic shapes, or `>4D` tensors before promoting any model to phone builds.

---

## 5. Flutter App Architecture, BLE Transport & Refined `BallChaseFsm`

### 5.1 Repository & Package Structure
```text
tennis-baller/
├── protocol/tennisbot_spec.json         # Single source of truth: UUIDs, bitmasks, safety timers, FSM defaults
├── packages/
│   ├── tennisbot_core/                  # PURE DART (0 Flutter imports): BleCodec, BallTracker, MotionSmoother, BallChaseFsm, 2D Sim
│   └── tennis_vision/                   # Thin native plugin: Swift (AVFoundation+CoreML) + Kotlin (CameraX+LiteRT)
├── app_flutter/                         # Production iOS + Android Flutter app (BLE transport, OLED HUD, Manual, Settings, Capture)
├── sim_web/                             # Layer A interactive browser sandbox (compiles tennisbot_core via dart compile js)
├── ml/                                  # Model training/export, DetectorBackend adapters, replay_yolo.py, audit_edge_ops.py
└── (firmware/, cad/, web_controller/)   # Migrated from staging when V7 pickup mechanism is locked
```

### 5.2 BLE GATT Contract & Transport Safeguards
- **Exact Wire Protocol:** Service `4f540001-...`, `CMD` `4f540002-...` (`4 B`: `int8 left, int8 right, int8 roller, uint8 flags` @ 15 Hz `WRITE_NR`), `TELEM` `4f540003-...` (`6 B`: `uint16_le vbat_mv, uint8 switch_mask, uint8 ball_count, uint8 status_flags, uint8 seq` @ 4 Hz + edge notify).
- **1-Slot Latest-Wins Write Conflation:** Only 1 GATT write in flight at a time; newer 15 Hz commands overwrite `_pendingCmd` so a congested radio never plays back stale steering turns. Android requests `ConnectionPriority.high`.
- **Dual Watchdogs:** ESP32 `350 ms` dead-man stop (`5.2×` margin @ 15 Hz) + app-side `1000 ms` `TELEM` stale watchdog (`FAULT(LINK_STALE)`).
- **Protocol Edge-Case Safeguards:** Clamp `[-100, 100]` before `int8` encode (prevents C++ `abs(-128)` overflow); `RESET_BALL_COUNT` (`bit1`) pulsed until `ball_count == 0` (`500 ms` cap); `vbat_mv < 3000 && !lowBatt` recognized as `USB BENCH` mode; `seq` wraparound `(new - prev) & 0xFF` tracks packet drops.

### 5.3 12-State `BallChaseFsm` & Motion Smoothing
- **Strict 9-Tier Safety Priority (evaluated top-down every `66.7 ms` tick):**
  `1. ESTOP / Link Loss` > `2. FAULT / LOW_BATT / 3× Jam` > `3. PERSON Close (0,0,0 instant)` > `4. NET Keep-Out (roller=0 instant)` > `5. UNJAMMING` > `6. ARM_BUMP (WALL_GLIDE / Corner Escape)` > `7. BASKET_FULL (RETURN_TO_CART)` > `8. CHASE` > `9. SCAN (silent roller=0)`.
- **12 States:** `IDLE`, `MANUAL`, `PAUSED_USER`, `PAUSED_PERSON`, `SCAN`, `CHASE`, `WALL_GLIDE`, `AVOID_NET`, `UNJAMMING`, `RETURN_TO_CART`, `READY_AT_CART`, `FAULT`.
- **Real-Court Stability (`MotionSmoother`):**
  - Drive accel slew `220 %/s` (prevents V7 wheelies & 3S voltage sag), decel `450 %/s`, intake spin-up `300 %/s` (tames twin `JGA25-370` inrush). **Tier 1–4 safety stops bypass slew limiter for 1-tick zeroing.**
  - Turn-preserving differential mixer, `±0.04` steering deadband, `18%` gearmotor stiction floor.
  - **`0.55 s` Blind-Spot Capture Coast:** When a chased ball drops under the `20–22°` nose FOV (`lastBottom > 0.80`), drive straight `(55, 55, +100)` for `0.55 s` (cut short on `ball_count++`) so it cleanly enters the V7 rollers.
  - **`8.0 s` Chase-Stuck Recovery & `3×` Bump Corner Escape** so the bot never loops forever in fence corners.

---

## 6. Two-Layer Model & Autonomy Simulation Sandbox

### 6.1 Layer A — Interactive Visual Court & Policy Sandbox (`sim_web/`)
Compiles **`packages/tennisbot_core` via `dart compile js -O2`** so the browser executes the **exact production Dart tracker, smoother, FSM, and 4B/6B BLE codec** with zero logic drift.
- **4-Quadrant Live UI:**
  1. **Interactive Top-Down ITF Court (`18 × 14 m`):** Click to drop balls / Shift-click scatter 10 / Alt-click wall-flush balls; drag moving player or cart; visualize `0.5x` FOV frustum, V7 kinematics (`435 × 312 mm`, TPU arms, throat capture, IR chute flight & jam, 3S LiPo sag), and 1-click fault injectors (`Jam IR`, `Drop BLE 500ms`, `Drain Batt`, `Wet Court`, `Leaf FP`, `E-Stop`).
  2. **Simulated `0.5x` (`21°` Down-Tilt) Camera View:** Perspective court view with live YOLO boxes, tracker IDs, near-nose blind spot, occlusion, and threshold lines (`0.48 / 0.72 / 0.82`), plus controllable noise sliders (dropout %, jitter `σ`, glare/leaf FPs, `15/10/5 FPS` thermal lag, BLE latency/drop).
  3. **Pure-Black OLED HUD Replica + Live BLE Byte & `350 ms` Watchdog Monitor.**
  4. **Hot-Reloaded Tuning Panel** (`kpTurn`, speeds, capacities, thresholds) with **Export JSON** straight back into `protocol/tennisbot_spec.json`.

### 6.2 Layer B — Pluggable Vision Model Benchmark & 9 Headless Scenarios (`ml/` + `dart test`)
- **Pluggable `DetectorBackend` (Python + ONNX Runtime):** Runs `YOLO26n`, `RF-DETR Nano`, `YOLOX-S`, `YOLOE-26n`, `Classical HSV`, and `Oracle` over identical synthetic court frames & recorded real phone clips → writes canonical `detections.jsonl` → replays deterministically through `packages/tennisbot_core` CLI. Supports **2×2 side-by-side split-screen comparison**!
- **Automated 9-Scenario Regression Suite (`dart test`, `< 5 s` in Linux CI):**
  `S01 open_scatter` (`>=19/20`, 0 SCAN roller ticks) · `S02 wall_flush` (`>=7/10`, 0 stalls) · `S03 net_proximity_collision` (`0` net entanglements, `roller==0`) · `S04 person_intrusion` (`<=80 ms` stop, `>=0.5 m` clearance) · `S05 chute_jam_unjam` (`2000±20 ms` → `550 ms` reverse) · `S06 ble_dropout_watchdog` (`<=370 ms` stop, reconnect → `PAUSED_USER`) · `S07 low_battery_cutoff` (`<9.9 V` latch, 0 chatter) · `S08 basket_full_return_to_cart` (`<=45 s` dock) · `S09 vision_noise_thermal_stress` (`5 FPS` + 15% dropout + jitter + leaf FPs → `>=85%` collection, `0` safety violations).

---

## 7. Decisions Needed Before Implementation

Please confirm your preferences on these **5 concise decisions** so we can lock the design and kick off the implementation team:

1. **Primary Vision Model & License Direction:**
   - **(Recommended)** Build the pluggable `DetectorBackend` and benchmark **`YOLO26n` (AGPL-3.0)** vs. **`RF-DETR Nano` (Apache-2.0)** vs. **`YOLOE-26n` (zero-shot)** head-to-head in the simulator first. *(Let us know if commercial Apache-2.0-only licensing is already a hard requirement, in which case we prioritize `RF-DETR Nano` + `YOLOX-S`.)*
2. **Native Vision Plugin (`packages/tennis_vision`) & Min OS Floor:**
   - **(Recommended)** Build the thin native Swift + Kotlin plugin directly (fixes `0.5x` lens lock, zero-copy ANE/LiteRT, headless OLED) targeting **iOS 16+ / Android 11 (API 30)+**. What exact iPhone model(s) will you test on?
3. **Safety UX Defaults:**
   - **Person-Pause Recovery:** Auto-resume after `1.5–2.0 s` person-clear dwell (with Settings toggle for Manual Resume), or Manual Resume by default?
   - **Cart-Not-Found Fallback (`RETURN_TO_CART`):** Stop in place and chime after `20 s` scan *(recommended baseline)*, plus optional printable AprilTag hook?
   - **Pocket Pause Button in MVP:** Defer to Mode 2.0 (keep MVP focused on tap-anywhere OLED HUD + physical `GPIO 23` E-stop), or include a BLE GATT pocket button hook in MVP?
4. **ESP32 Firmware Protocol Alignment:**
   - Confirm when migrating firmware: rename advertising `TennisBot-V5` → `TennisBot` (app scans by Service UUID `4f540001` so both work), make `RESET_BALL_COUNT` rising-edge triggered, and auto-clear software `ESTOP` when `bit0` returns to `0` (unless physical `GPIO 23` is held).
5. **Implementation Sequence:**
   - **(Recommended)** Start immediately with **Phase 1A: `packages/tennisbot_core` + Layer A Interactive Browser Sandbox + Layer B 9-Scenario Benchmark & Pluggable ONNX Model Bench**, then **Phase 1B: `app_flutter` + `packages/tennis_vision` (iOS CoreML + Android LiteRT)** in parallel.
