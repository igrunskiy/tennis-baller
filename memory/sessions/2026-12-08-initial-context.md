# Session Handoff — Initial Design, Physics Verification & Prototype Scaffolding

- **Date:** 2026-12-08
- **Conversation ID:** `34d8a94a-6772-4e21-a7c3-e8ca2e0e185a` (VM internal ID: `16aecaf4-76d1-4b79-b376-2900d7b4fac1`)
- **Repo Sync Target:** `igrunskiy/tennis-baller` (`origin/main`)

## Summary of Work & Discoveries
1. **Product Concept & Constraints Locked In:**
   - Designed an **under-\$200 DIY, 3D-printable (`220 × 220 mm` bed, PETG + TPU 95A, 0 supports)** autonomous tennis ball collector powered by the customer's own smartphone (**iOS + Android** via Flutter + CoreML/LiteRT on 2nm NPUs), mounted on a car-style expandable `17 mm` arm with continuous `5V/2A` USB-C charging.
   - Confirmed competitor landscape: **SeekerBot 2.0** (\$999–\$1,499, onboard compute/cameras, 6.5–8 kg, 50 balls, swap bins) and **Tennibot Rover** (\$2,275–\$3,500, 90 balls, front roller + removable tray; patents `US20240218863A1` & `US11033780B2`). Confirmed our phone-brain + reactive vision + manual lift-out basket cleanly avoids both patent families.
2. **Iterative True-Scale CAD & Physics Verification (V1 → V7):**
   - Caught & fixed 1:1 `Ø 67.0 mm` ball packing math (low 30 mm bin only held 8–10 balls → redesigned into deep `144 mm` top-drop removable basket for **32 balls solo / 50 balls coach**).
   - Ran Python exact vector-physics checks proving the **V5 slow single roller** failed clearance & crest-lift physics.
   - Designed & verified **V6/V6.1 overhead 3-cord belt elevator + coaxial spring-damped swing-arm** (mathematically solid, `0.00 mm` belt slack, `+54.7 mm` pre-lip bite, but 15+ moving parts and bulky `225 mm` nose).
   - User proposed **two side rollers** → verified **V7 "Twin-Spin"** (`2×` vertical `Ø 70 mm` compliant spoked TPU 95A rollers @ `800–1000 RPM`, `58 mm` gap → `α = 21.0°`, `μ_min = 0.38`, `206–322 mm` launch climb up `150 mm` quarter-pipe, `92 mm` nose, 0 belts/pulleys/bearings).
   - Completed full pickup mechanism tradeoff analysis (V7 Twin-Spin vs. V6.1 Belt vs. High-RPM Sweeper Drum vs. Passive Rolling Cage vs. Star-Wheel Scooper vs. Vacuum) and identified critical real-court gotchas (wet-ball friction margin, outdoor phone thermal throttling → white PETG sun visor, debris drainage ribs in basket, non-marking PU casters vs. ball casters, CG balance over drive axle, pocket BLE clicker, net-entanglement protection).
3. **Working Software & Firmware Scaffolds Authored (currently in `/home/antigravity/tennis_bot_v1`):**
   - **ESP32 BLE Firmware:** `firmware/tennis_bot_esp32/src/main.cpp` + `platformio.ini` + `WIRING.md` (NimBLE 4-byte CMD / 6-byte TELEM, 20 kHz silent PWM, 350 ms watchdog, 2× arm bump switches, IR ball counter + 2 s auto reverse-unjam, 9.9 V 3S cutoff). Compatible with V7 twin motors wired in parallel opposite-polarity.
   - **Web Bluetooth Bench Controller:** `web_controller/index.html` (Chrome / Bluefy).
   - **Flutter Cross-Platform App:** `app_flutter/pubspec.yaml`, `lib/ble/bot_ble_client.dart`, `lib/control/ball_chase_fsm.dart` (pure Dart 4-state FSM), `lib/main.dart` (OLED pure-black HUD).
   - **ML Training & Dual Export Pipeline:** `ml/train_export_yolo.py` (Ultralytics YOLOv11 → CoreML FP16 + TFLite/LiteRT FP16; syntax-verified).
   - **OpenSCAD CAD:** `tennis_bot_v7_twinspin.scad` (latest), plus V1–V6.1 drafts and `export_stls.sh`.
   - **Approved Prototype Plan:** `project_plan.md` (4-phase hardware-first roadmap; needs update from V5/V6 to final locked intake).

## Decisions Made
- [ADR-0002](../decisions/0002-smartphone-brain-and-flutter-npu-stack.md): Smartphone brain + continuous USB-C charging + Flutter cross-platform (CoreML + LiteRT) + ESP32 BLE bridge.
- [ADR-0003](../decisions/0003-vision-only-and-passive-bumper-sensing.md): Vision-only (no ultrasonic) + passive TPU wall arms w/ `KW11-3Z` micro-switches + IR break-beam counter.
- [ADR-0004](../decisions/0004-top-lift-out-deep-basket.md): Zero-servo top lift-out deep basket (`32-ball` default / `50-ball` coach).
- [ADR-0005](../decisions/0005-pickup-mechanism-tradeoffs.md): Pickup mechanism tradeoff analysis proposing **V7 Twin-Spin** (upgraded to `Ø 76–80 mm` ribbed compliant wheels for wet-ball margin) as the Phase 1 bench candidate.

## Unresolved Issues & Exact Next Steps
1. **Lock in final pickup mechanism** after user reviews the tradeoff analysis (V7 Twin-Spin vs. High-RPM Flexible-Paddle Sweeper vs. V6.1 Belt).
2. **Migrate prototype code into `igrunskiy/tennis-baller`** (`firmware/`, `app_flutter/`, `web_controller/`, `ml/`, `cad/`) and update `export_stls.sh`, `WIRING.md`, and `project_plan.md` for V7 (including `TB6612FNG` A+B parallel wiring or `DRV8871`, `Ø 76–80 mm` wet-grip wheels, white PETG phone sun visor, and basket debris slots).
3. **Wire live camera + NPU inference** (`ultralytics_yolo` / native CoreML & LiteRT) into `app_flutter/lib/main.dart` and add Dart unit tests for `BallChaseFsm` + BLE packet serialization.
4. **Phase 0/1 Hardware Bench Test:** Order ~\$90–\$155 BOM, print Phase 1 intake rig first, validate 10/10 dry + damp + wall tennis balls before printing full chassis.
