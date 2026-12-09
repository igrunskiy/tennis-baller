# Long-Term Architecture & System Specs

> **Tier 3 (Long-Term Memory):** Store stable technical specs here. Update when designs or protocols are agreed upon, and record *why* major choices were made in `memory/decisions/`.

## 1. System Overview
**TennisBot** is a lightweight, **under-\$200 DIY, 3D-printable autonomous tennis ball pickup robot** that uses the customer's own docked smartphone (**iOS & Android**) as the camera, NPU vision brain, and autonomy controller, bridged over **BLE** to a cheap **ESP32** real-time motor/safety controller.

End-to-end loop (`15 Hz`):
`Docked Smartphone (0.5x Ultra-Wide Camera, landscape, 20–22° down-tilt)` → `On-device NPU YOLOv11 (CoreML FP16 / LiteRT FP16)` → `4-State BallChaseFsm` → `4-byte BLE CMD (15 Hz)` → `ESP32-WROOM-32 (350 ms watchdog + 20 kHz silent PWM + local bump/IR reflexes)` → `Differential Drive + Intake Motors` → `6-byte BLE TELEM (4 Hz + instant switch/ball events)` → `Smartphone HUD`.

Unloading requires **zero servos**: balls drop into the top of a deep **removable lift-out honeycomb basket** (`32-ball solo` default, `50-ball coach` option) that lifts straight up and pours directly into a standard tennis ball cart.

---

## 2. Mobile App Stack & Vision/ML Pipeline
- **Framework:** **Flutter** (single codebase for **both iOS and Android**, required by user; see [ADR-0002](../decisions/0002-smartphone-brain-and-flutter-npu-stack.md)).
  - BLE transport: `flutter_blue_plus` (no pairing PIN needed).
  - Screen/thermal control: `wakelock_plus` + **pure-black OLED thermal-saver HUD** (only minimal telemetry text lit to prevent outdoor overheating).
  - Companion browser bench tester: single-file Web Bluetooth manual joystick (`web_controller/index.html`, Chrome on Desktop/Android or Bluefy on iOS).
- **Camera Pipeline:** Landscape orientation, `0.5x` ultra-wide rear lens tilted `20–22°` downward (mounted on a car-style telescoping arm with standard `17 mm` ball joint + \$4 spring phone clamp), capped at **15 FPS** to manage heat/battery.
- **Ball Recognition (Mode 1.0 — MVP):**
  - Model: Fine-tuned **`YOLOv11n` / `YOLOv11s`** (`imgsz = 640`) trained on ~300–500 labeled `0.5x` court frames with heavy outdoor HSV/shadow augmentation.
  - Export targets:
    - **iOS:** CoreML `.mlpackage` (`FP16`, built-in NMS) running on Apple Neural Engine (2nm A-series).
    - **Android:** TFLite / LiteRT `.tflite` (`FP16`) running on GPU / QNN / NNAPI.
  - 4 Detection Classes: `0: tennis_ball`, `1: person`, `2: tennis_net`, `3: tennis_cart`.
- **Autonomy State Machine (`BallChaseFsm`, pure Dart for offline unit testing):**
  - `PAUSED`: Immediate hard-stop (`0, 0, 0`) if `person` detected (`conf >= 0.45`, `bottom > 0.48`).
  - `SCAN`: Slow counter-spin (`±38%`) with intake **OFF** (silent, saves battery) until a ball is spotted; if `ballCount > 0` and no ball seen for `15 s` → `RETURN_TO_CART`.
  - `CHASE`: Closest/most-centered ball selected (`score = bottom - 0.25 * |cx - 0.5|`), proportional steering (`turn = (cx - 0.5) * kpTurn`, `kpTurn = 95`), slows to `72%` cruise when `bottom > 0.72` for clean throat centering, intake **ON**.
  - `WALL_GLIDE` / `AVOID_BACKOFF`: Triggered by `tennis_net` vision proximity (`bottom > 0.72`) or `KW11-3Z` arm micro-switch contact. Net hit → immediate `0.6 s` reverse (intake OFF so net never winds up) + `0.8 s` counter-spin `~120°`. Wall/fence hit → `1.2 s` gentle forward wall-glide so passive TPU arm funnels wall ball into intake, then peel away.
  - `RETURN_TO_CART` / `READY_AT_CART`: Triggered when IR `ballCount >= targetBallCapacity` (default `30`) or court clear `> 15 s`; spins to locate `tennis_cart` (or clip-on AprilTag), drives to `bottom > 0.82` / `area > 0.28`, stops and chimes *"Basket ready!"*.
- **Mode 2.0 Upgrades (Post-MVP, exploiting 2nm NPUs):**
  - Monocular depth (`Depth-Anything-V2-Small` FP16, ~7 ms on NPU) for 3D obstacle/fence distances without ultrasonic sensors.
  - Visual-Inertial Odometry (`ARKit` / `ARCore`) for local 2D ball mapping & exact return-to-cart out of line-of-sight.
  - Async small-VLM stuck recovery (single frame only if VIO stalls `> 4 s`).
  - NFC (`NTAG215`) dock auto-launch + offline voice Stop / \$3 BLE pocket clicker / Apple Watch & WearOS pause.

---

## 3. Ball Picker Hardware
- **Chassis & Fabrication:**
  - Modular 3D-printable on user's **Bambu Lab X1 Carbon (`256 × 256 × 256 mm` enclosed CoreXY)** with **zero supports**; **PETG / ASA** (structural pods, slotted ramp, 1-piece gantry cheeks, split M3-bolted lift-out basket, white sun visor) + **TPU 95A** via external spool (flexible belt flaps, passive wall-wiper arms).
  - Target footprint (32-ball solo, V8): ~`531 × 312 × 300 mm` (center phone arch at `Z = 300 mm` ahead of basket so basket lifts straight up cleanly), ~`2.4 kg` empty / ~`4.3 kg` loaded (`~8.5–9.0 L` slotted-floor basket `208 × 282 × 144 mm`; `COACH_50` extends basket to `380 mm` for 50 balls).
  - Electronics split cleanly into twin sculpted side pods (`48 mm` wide): **Left Pod** = `3S LiPo` + Left drive motor; **Right Pod** = `ESP32` + motor drivers + bucks + Right drive motor.
- **Controller / MCU & Drivers:**
  - MCU: `ESP32-WROOM-32 DevKit` (PlatformIO + `NimBLE-Arduino`, `20 kHz` silent LEDC PWM).
  - Drive Driver: `Cytron MDD3A` (DIR + PWM per channel, 3A continuous / 5A peak).
  - Intake Driver: `TB6612FNG` single channel (`1.2 A` continuous / `3.2 A` peak — ample headroom for `1× JGA25-370 150 RPM` drawing `~0.3 A` running, with full bidirectional reverse-unjam).
- **Drive & Steering:**
  - Differential counter-spin zero-turn (0 steering servos): `2×` 12V `JGB37-520` (`100–130 RPM`) + `2×` `86 mm` **non-marking** light-gray rubber/silicone wheels + `2×` front `32 mm` non-marking PU swivel casters.
  - Drive axle positioned at `X = -82 mm` (directly beneath loaded basket CG to prevent wheelies or front-caster overload).
- **Sensing (Vision-Only — NO Ultrasonic, NO Active Side Brushes):**
  - `2×` passive flexible TPU front wall-wiper arms backed by `KW11-3Z` lever micro-switches (`INPUT_PULLUP`, active-LOW).
  - `1×` 5V IR break-beam pair across the top chute crest (`5.2 mm` bores at `X = 64, Z = 172`, completely unobstructed; counts collected balls + triggers jam detection if blocked `> 2.0 s`).
  - `1×` 3S LiPo voltage divider (`100kΩ` / `33kΩ` → `GPIO 34` ADC, ratio `4.0303`).
  - Optional physical top N.O. E-stop button (`GPIO 23`).
- **Ball Collection Mechanism (Locked In — V8 Overhead Flighted-Belt; see [ADR-0005](../decisions/0005-pickup-mechanism-tradeoffs.md)):**
  - `2×` off-the-shelf **`560-2GT-10`** closed-loop fiberglass timing belts (`280` teeth, `560 mm`, `Y = ±21.0 mm`) running **above** a `50.0°` slotted debris-shedding PETG rail ramp (`18 mm` open slots drop leaves/sand/twigs; stops flush at `X = 57 mm`, `1 mm` clear of `X = 56 mm` basket rim).
  - `5×` soft **TPU 95A** swept flaps (`70 × 40 × 2.2 mm`, spaced every `56T = 112.0 mm`) clamped with `3× M3×10` bolts at `Y = [-32, 0, +32 mm]` (**zero holes punched in belts**) onto rigid 4-tooth PETG saddles (`clamp_saddle_petg`).
  - `2×` `56T` indexed GT2 pulleys (`D_pitch = 35.65 mm`, printed as `4×` support-free `pulley_56t_half`, exact `C = 224.0 mm` w/ `220–232 mm` M4 jack-screw idler slot at `P1`) — a single `12 × 3.2 mm` pocket catches all 5 saddles cleanly on every turn.
  - Driven at upper pulley `P2` by `1× JGA25-370 12V 150 RPM` (`0.23 m/s` @ `10.0 V`, `5.8×` torque margin w/ 2 balls + `2×` drag) via a `4 → 8 mm` rigid aluminum coupler to a `Ø 8 mm` steel shaft in `4× 608ZZ` bearings (**zero radial load on gearbox**). Flap tips clear court by `5.3 mm` at `P1` and basket rim by `38.9 mm` at `P2`.
  - Printable CAD: [`cad/v8_belt_assembly.scad`](../../cad/v8_belt_assembly.scad).
- **Power Tree & Phone Charging:**
  - `3S 11.1V 3300mAh LiPo` (XT60) → `10A` inline blade fuse → Main Rocker Switch →
    - `Cytron MDD3A VIN` (drive motors)
    - `TB6612FNG VM` (intake motor(s))
    - `MP1584` 5V buck (tuned to `5.00V` w/ multimeter) → `ESP32 VIN` + `IR Break-Beam 5V` (`ESP32 3V3` → `TB6612 VCC/STBY`)
    - `IP6505` `12V → 5V/2A` USB-C buck → `15 cm 90°` USB-C cable → Docked Smartphone (prefer `5V/1–2A` moderate charge + white PETG sun-shade visor to prevent outdoor thermal throttling)
    - `100kΩ / 33kΩ` voltage divider → `GPIO 34` (3S low-battery cutoff at `9.9 V` = `3.3 V/cell`).
- **ESP32 GPIO Pin Map:**
  - Left Drive (`MDD3A`): `L_PWM = GPIO 25`, `L_DIR = GPIO 26`
  - Right Drive (`MDD3A`): `R_PWM = GPIO 27`, `R_DIR = GPIO 14`
  - Intake (`TB6612FNG`): `ROLL_PWM = GPIO 18`, `ROLL_IN1 = GPIO 19`, `ROLL_IN2 = GPIO 21`
  - Arm Switches: `SW_LEFT = GPIO 32`, `SW_RIGHT = GPIO 33` (NO → GPIO, COM → GND)
  - IR Break-Beam: `IR_BEAM = GPIO 22` (active-LOW)
  - Optional E-Stop: `ESTOP_BTN = GPIO 23` (active-LOW)
  - Battery ADC: `VBAT_ADC = GPIO 34`

---

## 4. Communication Protocol (Smartphone ↔ ESP32)
- **Transport:** **BLE GATT** (`NimBLE-Arduino`, `ESP_PWR_LVL_P9`, no pairing PIN).
- **Advertising Name:** `TennisBot-V5` *(rename to `TennisBot` once repo firmware is committed)*.
- **UUIDs:**
  - Service: `4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01`
  - `CMD` Characteristic (`WRITE | WRITE_NR`): `4f540002-9c2d-4a12-8b3e-1f6c7d8e9a01`
  - `TELEM` Characteristic (`READ | NOTIFY`): `4f540003-9c2d-4a12-8b3e-1f6c7d8e9a01`
- **Command Packet (`CMD`, Phone → ESP32, 4 bytes @ 10–20 Hz, `withoutResponse`):**
  - `[0] int8  left_pct` (`-100..+100`)
  - `[1] int8  right_pct` (`-100..+100`)
  - `[2] int8  roller_pct` (`-100..+100`; negative = reverse unjam)
  - `[3] uint8 flags` (`bit0`: `ESTOP`, `bit1`: `RESET_BALL_COUNT`, `bit2`: `AUTO_UNJAM_EN`)
- **Telemetry Packet (`TELEM`, ESP32 → Phone, 6 bytes @ 4 Hz + instant on switch/ball edge):**
  - `[0..1] uint16_le vbat_mv` (filtered battery voltage in mV, e.g., `11420` = `11.42 V`)
  - `[2]    uint8     switch_mask` (`bit0`: `LEFT_ARM`, `bit1`: `RIGHT_ARM`, `bit2`: `IR_BLOCKED`)
  - `[3]    uint8     ball_count` (`0..255`, debounced `180 ms`)
  - `[4]    uint8     status_flags` (`bit0`: `WATCHDOG_STOP`, `bit1`: `LOW_BATT`, `bit2`: `UNJAMMING`, `bit3`: `ESTOP`)
  - `[5]    uint8     seq` (wrapping sequence counter)
- **Safety Invariants (Firmware-Enforced):**
  - **Dead-man Watchdog (`350 ms`):** If no `CMD` packet arrives for `> 350 ms` or BLE disconnects, all motors stop immediately.
  - **Auto Reverse-Unjam:** If `AUTO_UNJAM_EN` is set and IR break-beam stays blocked `> 2000 ms`, ESP32 reverses intake roller for `550 ms`.
  - **Low-Battery Cutoff:** Cuts motor outputs below `9900 mV` (`3.3 V/cell` on 3S LiPo; ignored `< 3000 mV` for USB bench testing).

---

## 5. Repository Structure
- Currently `igrunskiy/tennis-baller` holds the tiered memory system (`AGENTS.md`, `memory/`, `.agents/`).
- Initial prototype code (ESP32 firmware, Flutter app scaffold, Web Bluetooth controller, YOLOv11 export script, and V1–V7 OpenSCAD models) currently exists in the devbox staging directory `/home/antigravity/tennis_bot_v1/` and is ready to be migrated into `firmware/`, `app_flutter/`, `web_controller/`, `ml/`, and `cad/` inside this repository once the final pickup mechanism is locked in.
