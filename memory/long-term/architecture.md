# Long-Term Architecture & System Specs (v1.1 — Reconciled 2026-12-09)

> **Tier 3 (Long-Term Memory):** Canonical machine-readable protocol & geometry parameters live in [`protocol/tennisbot_spec.json`](../../protocol/tennisbot_spec.json) and are enforced across Dart, Swift, and C++ by `tools/sync_spec.py --check`.

## 1. System Overview
**TennisBot** is a lightweight, **under-\$200 DIY, 3D-printable autonomous tennis ball pickup robot** that uses the customer's own docked smartphone (**iOS first**, Android later — see [ADR-0006](../decisions/0006-vision-model-license-platform-hires.md)) as the camera, NPU vision brain, and autonomy controller, bridged over **BLE** to a cheap **ESP32** real-time motor/safety controller.

End-to-end loop (`15 Hz`, FSM ticks synchronously on each `VisionFrame`):
`Docked iPhone (0.5x Ultra-Wide 1920×1440, keyed landscape-left, IMU-tracked tilt)` → `Permissive CNN on Core ML ANE (640×480 near @15 Hz + 3× 640×192 IMU-horizon far strip @~3.75 Hz)` → `Mode-scoped pure-Dart BallChaseFsm (metre thresholds)` → `4-byte BLE CMD (1-slot latest-wins WRITE_NR)` → `ESP32-WROOM-32 (450 ms watchdog + 20 kHz silent PWM + local bump/IR/battery safety)` → `Differential Drive + V8 Flighted-Belt Intake` → `6-byte BLE TELEM (4 Hz)` → `Pure-Black OLED HUD + JSONL Flight Log`.

Unloading requires **zero servos**: balls drop into the top of a deep **removable lift-out honeycomb basket** (`~28–32` balls default) that lifts straight up and pours directly into a standard tennis ball cart.

---

## 2. Mobile App Stack & Vision/ML Pipeline (`app_flutter/` + `packages/tennisbot_core/`)
- **Framework:** **Flutter** (iOS first; baseline **iPhone 13, A15, iOS 16+** — see [ADR-0002](../decisions/0002-smartphone-brain-and-flutter-npu-stack.md) & [ADR-0006](../decisions/0006-vision-model-license-platform-hires.md)).
  - Native iOS bridges inside `app_flutter/ios/Runner/`:
    - `TennisBotBleManager.swift`: `CoreBluetooth` transport, reads `proto_ver` on connect, 1-slot latest-wins `.withoutResponse` writes.
    - `TennisBotVisionManager.swift`: headless `AVCaptureSession` (zero preview layer for pure-black OLED thermal savings), locks `.builtInUltraWideCamera` (`0.5x`) at `1920×1440`, `CoreMotion` gravity pitch/roll per frame, `VNCoreMLRequest` with `.scaleFill` (never `.centerCrop`), and `ProcessInfo.thermalState` monitoring.
  - Pure-Dart core (`packages/tennisbot_core/`, zero Flutter imports): BLE codec, IMU pinhole horizon & ground-metre projection, `PersonGuard`, `NetBlacklist`, mode-scoped `BallChaseFsm`, `MotionSmoother`, `FlightRecorder` (JSONL), `MotorPolarity`, and closed-loop scenario/video replay (`bin/replay.dart`).
- **Vision Model (Permissive Apache/MIT/BSD Code & Weights Only — ADR-0006):**
  - Pure CNNs only (100% Apple Neural Engine; AGPL YOLO26/YOLOE and deformable-attention RF-DETR/D-FINE rejected by `tools/audit_edge_ops.py`).
  - Gate 0a E3 shortlist: **YOLOX-Tiny** (Apache-2.0, default), **YOLOv9-t P2** (MIT stride-4 head, self-trained weights), **RTMDet-tiny** (Apache-2.0).
  - 3 MVP classes: `tennisBall`, `person` (including close-range legs/shoes), `tennisNet`. (`tennis_cart` / return-to-cart and optional **Sideline / Net-Post Shot-Shape Recording Mode** for ball-arc/net-clearance/bounce-depth analysis deferred post-MVP.)
- **Mode-Scoped Autonomy & Safety (`BallChaseFsm`):**
  - States: `idle`, `manual`, `pausedUser`, `pausedPerson`, `scan`, `chase`, `blindCoast`, `avoidObstacle`, `basketFull`, `fault`.
  - **Mode scoping:** `manual` enforces only ESTOP, BLE link, and low battery (bench testing never hijacked by `person`). `idle`, `pausedUser`, `basketFull`, and `fault` hard-lock `(0, 0, 0)` with no auto-resume.
  - **Vision-freshness watchdog (`250 ms`):** halts immediately to `fault(visionStale)` if camera/NPU stalls even while BLE stays alive.
  - **Person guard:** slows to `<= 30%` on 1 hit (`<= 2.2 m`), stops on **2-of-3 hits** (`<= 1.35 m`), requires **manual-only resume** if a person came within `<= 0.80 m`.
  - **Net & blind-coast safety:** balls overlapping/beyond a detected net are filtered; net-adjacent balls blacklisted for `8 s` to prevent livelock; `blindCoast` is an interruptible FSM state suppressed whenever a net was seen within `2.0 s`; 1-tick instant zero on safety transitions.
  - **Stop-and-look scan + far-strip explore:** pauses `200 ms` between turn steps to avoid motion blur; steers steadily toward `farBallBearingRad` hints (900 ms TTL) to fetch distant balls; pauses after `>= 2` full rotations on an empty court.

---

## 3. Ball Picker Hardware & Firmware (`firmware/`)
- **Chassis & Fabrication:**
  - Modular 3D-printable on user's **Bambu Lab X1 Carbon (`256 × 256 × 256 mm` enclosed CoreXY)** with **zero supports**; **PETG / ASA** (structural pods, slotted ramp, 1-piece `224 × 214 mm` gantry cheeks, split M3-bolted lift-out basket, white screen shade) + **TPU 95A** via external spool (flexible belt flaps, asymmetric singulator wings).
  - Target footprint (V8.2 Low-Profile): ~`587 × 312 × 265 mm` gantry (`-32 mm` lower than V8.1; foldable center phone arch at `X = 114 mm, Z = 276 mm` with parametric `300–450 mm` camera mast ahead of basket front wall `X = 56 mm` so bin lifts straight up cleanly), ~`2.4 kg` empty / ~`4.2 kg` loaded (`7.85 L` slotted-floor basket `208 × 320 × 118 mm`; `targetBallCapacity = 24` default per honest repose estimate).
  - Electronics split cleanly into twin sculpted side pods (`48 mm` wide): **Left Pod** = `3S LiPo` + Left drive motor; **Right Pod** = `ESP32` + motor drivers + buck + Right drive motor.
- **Controller / MCU & Drivers:**
  - MCU: `ESP32-WROOM-32 DevKit` (`firmware/platformio.ini` + `NimBLE-Arduino`, `20 kHz` silent LEDC PWM).
  - Drive Driver: `Cytron MDD3A` (`3 A` continuous / `5 A` peak per channel).
  - Intake Driver: `TB6612FNG` bridged A+B (`2.4 A` cont / `6.4 A` peak — massive headroom for single `1× JGA25-370 150 RPM` drawing `~0.3 A` running / `~1.2 A` stall, with full bidirectional reverse-unjam).
- **Drive & Steering:**
  - Differential counter-spin zero-turn (0 steering servos): `2×` 12V `JGB37-520` (`100–130 RPM`) + `2×` `86 mm` **non-marking** light-gray rubber/silicone wheels + `2×` front `32 mm` non-marking PU swivel casters; drive axle at `X = -98 mm` beneath loaded `320 mm` basket CG.
- **Sensing (Vision-Only — NO Ultrasonic, NO Active Side Brushes):**
  - `2×` passive flexible TPU front wall-wiper/singulator arms backed by `KW11-3Z` lever micro-switches (`INPUT_PULLUP`, active-LOW).
  - `1×` 5V IR break-beam pair across the top chute crest (`5.2 mm` bores at `X = 64, Z = 146`, unobstructed; counts collected balls + `BASKET_FULL` / chute-block detection).
  - `1×` 3S LiPo voltage divider (**`47kΩ / 10kΩ` + `100 nF` cap** → `GPIO 34`, `12.6 V → 2.21 V` inside ESP32 ADC1 linear band).
- **Ball Collection Mechanism (Locked In — V8.2 Low-Profile Overhead Flighted-Belt; see [ADR-0005](../decisions/0005-pickup-mechanism-tradeoffs.md)):**
  - `2×` off-the-shelf **`500-2GT-10`** closed-loop fiberglass timing belts (`250` teeth, `500 mm`, `Y = ±21.0 mm`) running **above** a `42.0°` slotted debris-shedding PETG rail ramp (`18 mm` open slots; stops flush at `X = 57 mm, Z = 136 mm`, `1 mm` clear of `X = 56, Z = 132` basket rim).
  - `5×` soft **TPU 95A** swept flaps (`70 × 41 × 2.2 mm`, spaced every `50T = 100.0 mm`) clamped with `3× M3×10` bolts at `Y = [-32, 0, +32 mm]` (**zero holes punched in belts**) onto rigid 4-tooth PETG saddles (`clamp_saddle_petg`).
  - `2×` `50T` indexed GT2 pulleys (`D_pitch = 31.83 mm`, printed as `4×` support-free `pulley_50t_half`, exact `C = 200.0 mm` w/ `196–208 mm` M4 jack-screw idler slot at `P1`); `77 mm` belt gap (`+4.5 mm` clear over `69.5 mm` wet balls) + `+34 mm` staggered TPU asymmetric singulator funnel wings (`funnel_wing_left` / `funnel_wing_right`).
  - Driven at upper pulley `P2` by `1× JGA25-370 12V 150 RPM` (`0.21 m/s` @ `10.0 V`, **`6.9×` torque margin** w/ 2 balls + `2×` drag, 1 flap every `0.48 s`, continuous feed) via `4 → 8 mm` rigid aluminum coupler (`motor_bracket`) to `Ø 8 mm` steel shaft in `4× 608ZZ` bearings (**zero radial load on gearbox**).
  - Printable CAD + all 10 verified X1C STLs: [`cad/v8_belt_assembly.scad`](../../cad/v8_belt_assembly.scad), [`cad/README_X1C_PRINTING.md`](../../cad/README_X1C_PRINTING.md).
- **Power Tree & Phone Thermal:**
  - `3S 11.1V 5000mAh LiPo` *(default, XT60, `≤ 158 × 50 × 36 mm` in Left Pod; ~70–145 min runtime)* → **`15 A` slow-blow fuse** → **Top-Mounted Main Power Switch** (doubles as instant physical cutoff) →
    - `Cytron MDD3A VIN` (drive motors)
    - `TB6612FNG VM` (intake motor)
    - `MP1584` 5V buck (tuned to `5.00 V` w/ multimeter) → `ESP32 VIN` + `IR Break-Beam 5V` (`ESP32 3V3` → `TB6612 VCC/STBY`)
    - **`12 V 40×40×10 mm` (4010) brushless phone cooling fan** (`~0.10 A`, direct off switched 3S rail) mounted in white PETG sun-shade hood blowing across the phone backplate (~4–5× forced convection).
    - **Switchable wired `5 V / 2 A` USB-C hold-charging dock** (`12 V → 5 V` buck + `90°` short cable + manual SPST cutoff toggle switch for extreme heat days; never Qi wireless).
    - `47kΩ / 10kΩ` + `100 nF` divider → `GPIO 34` (`9.9 V` cutoff after `≥ 1 s` sag dwell, latches until `≥ 10.5 V`).
- **ESP32 GPIO Pin Map (Synced w/ `firmware/src/main.cpp`):**
  - Left Drive (`MDD3A`): `M1A = GPIO 25`, `M1B = GPIO 26`
  - Right Drive (`MDD3A`): `M2A = GPIO 27`, `M2B = GPIO 14`
  - Intake (`TB6612FNG`, bridged A+B): `PWM = GPIO 13`, `IN1 = GPIO 16`, `IN2 = GPIO 17`, `STBY = GPIO 18`
  - Arm Switches (`KW11-3Z`): `SW_LEFT = GPIO 19`, `SW_RIGHT = GPIO 21` (`INPUT_PULLUP`, active-LOW)
  - Throat IR Break-Beam: `IR_BEAM = GPIO 22` (`INPUT_PULLUP`, `180 ms` debounce)
  - Battery ADC (`47kΩ/10kΩ + 100 nF`): `VBAT_ADC = GPIO 34`
  - Optional future drive Hall encoders (unpopulated pads): `GPIO 32, 33, 35, 36/39`

---

## 4. Communication Protocol (`protocol/tennisbot_spec.json`, `protocol_version = 1`)
- **Transport:** BLE GATT (`NimBLE-Arduino`, advertising name `TennisBot`, preferred connection interval `7.5–15 ms`, no pairing PIN).
- **UUIDs:**
  - Service: `4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01`
  - `CMD` (`WRITE | WRITE_NR`): `4f540002-9c2d-4a12-8b3e-1f6c7d8e9a01`
  - `TELEM` (`NOTIFY`): `4f540003-9c2d-4a12-8b3e-1f6c7d8e9a01`
  - `PROTO_VER` (`READ`, 1 byte `0x01`): `4f540004-9c2d-4a12-8b3e-1f6c7d8e9a01`
- **Command Packet (`CMD`, 4 bytes @ ~15 Hz):** `[int8 left_pct, int8 right_pct, int8 intake_pct, uint8 flags]`
  - `flags`: `bit0` `ESTOP_LATCH`, `bit1` `RESET_EPOCH` (idempotent toggle), `bit2` `AUTO_UNJAM_EN`, `bit3` `ESTOP_CLEAR`.
- **Telemetry Packet (`TELEM`, 6 bytes @ 4 Hz):** `[uint16_le vbat_mv, uint8 switch_mask, uint8 ball_count, uint8 status_flags, uint8 seq]`
  - `switch_mask`: `bit0` `LEFT_ARM`, `bit1` `RIGHT_ARM`, `bit2` `THROAT_IR`.
  - `status_flags`: `bit0` `ESTOP_LATCHED`, `bit1` `WATCHDOG_STOP`, `bit2` `LOW_BATT_LATCHED`, `bit3` `CHUTE_JAM`, `bit4` `BASKET_FULL`, `bit5` `RESET_EPOCH_ACK`.
- **Firmware Safety Invariants (`firmware/include/tennisbot_safety.h`, tested in CI):**
  - **Dead-man Watchdog (`450 ms`):** stops all motors on BLE timeout or disconnect.
  - **Latched ESTOP:** latches on `ESTOP_LATCH`; clears only on explicit `ESTOP_CLEAR`.
  - **Low-Battery Sag Dwell & Latch:** trips `< 9900 mV` only after sustained `1000 ms` dwell, latches until `>= 10500 mV`. No `vbat < 3 V` broken-wire bypass (USB bench uses explicit PlatformIO env `esp32dev_usb_bench` with `-DTENNISBOT_USB_BENCH=1`).
  - **Basket-Full vs Jam Disambiguation:** sustained `> 2 s` throat IR block at `>= 80%` capacity sets `BASKET_FULL` (not `CHUTE_JAM`); below 80% runs up to 3× `550 ms` reverse unjam before latching `CHUTE_JAM`.

---

## 5. Repository Structure
- `protocol/tennisbot_spec.json` — single source of truth for UUIDs, bitmasks, camera pose, and safety constants.
- `packages/tennisbot_core/` — pure-Dart BLE codec, IMU geometry, safety FSM, `FlightRecorder`, `MotorPolarity`, unit tests, and closed-loop `S01`–`S06` + video JSONL replay CLI (`bin/replay.dart`).
- `app_flutter/` — lean iOS-first Flutter app + native Swift `CoreBluetooth` & headless `0.5x`/IMU/Core ML `.scaleFill` managers (`ios/Runner/`).
- `firmware/` — ESP32-WROOM-32 PlatformIO NimBLE firmware (`src/main.cpp`), generated protocol header, host-testable `tennisbot_safety.h`, and C++17 unit tests (`test/test_safety.cpp`).
- `tools/` — `sync_spec.py` (protocol sync & drift gate), `audit_edge_ops.py` (permissive license + ANE op gate), `e1_e3_offline_eval.py` (Gate 0a pixel-budget & VisionFrame JSONL generator).
- `docs/` — v1.1 app spec, adversarial design review + raw red-team reports, Gate 0a iPhone experiment guide.
- `memory/` — tiered shared memory (`working.md`, `long-term/`, `decisions/`, `handoffs/`, `sessions/`).
