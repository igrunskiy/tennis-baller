# ADR-0002: Customer Smartphone Brain & Cross-Platform Flutter + Native NPU Stack

- **Date:** 2026-12-08
- **Status:** Accepted

## Context
Commercial autonomous tennis ball pickers (SeekerBot 2.0 at \$999–\$1,499; Tennibot Rover at \$2,275–\$3,500) are expensive largely because they embed dedicated cameras, AI compute modules (Jetson/RPi + NPU), displays, and cellular/Wi-Fi UI hardware. Our hard target is **under \$200 DIY**, lightweight, and simple to build, while supporting **both iOS and Android** customers and taking full advantage of modern 2nm flagship smartphone NPUs.

## Decision
1. **Use the customer's own smartphone as the robot's sole camera, AI compute brain, and UI**, mounted on a car-style telescoping arm (`17 mm` ball joint + \$4 spring clamp, landscape `0.5x` ultra-wide, `20–22°` down-tilt) and continuously powered via a `12V → 5V/2A` USB-C buck (`IP6505`) + `15 cm 90°` USB-C cable.
2. **Use an ESP32-WROOM-32 as a dumb, real-time BLE bridge & safety microcontroller** (motor PWM, 350 ms dead-man watchdog, arm bump switches, IR ball counter, 3S battery ADC), communicating via a compact 4-byte CMD / 6-byte TELEM BLE GATT protocol (`NimBLE-Arduino`).
3. **Build the mobile app in Flutter** (`flutter_blue_plus` + native NPU inference plugins) exporting **YOLOv11n/s** to **CoreML FP16** (iOS Apple Neural Engine) and **LiteRT/TFLite FP16** (Android GPU/QNN/NNAPI), keeping `BallChaseFsm` in pure testable Dart.

## Consequences
- Cuts \$150–\$300+ of compute/camera/display BOM cost and delivers vastly superior 2nm NPU + `0.5x` HDR camera hardware for free.
- Single cross-platform Flutter app covers both iOS and Android without maintaining two separate state machines or UIs.
- Introduces an **outdoor smartphone thermal management requirement** (mitigated via 15 FPS inference cap, pure-black OLED HUD, moderate `5V/1–2A` charging, and a clip-on white PETG sun-shade visor).
- BLE link requires a strict firmware dead-man watchdog (`350 ms`) so phone crashes or BLE drops stop all motors immediately.
