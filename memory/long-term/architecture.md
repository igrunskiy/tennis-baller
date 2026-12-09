# Long-Term Architecture & System Specs

> **Tier 3 (Long-Term Memory):** Store stable technical specs here. Update when designs or protocols are agreed upon, and record *why* major choices were made in `memory/decisions/`.

## 1. System Overview
*(TBD — populate with end-to-end flow: iPhone camera → ball detection/tracking → control loop → ball picker hardware.)*

## 2. iPhone App Stack & Modules
- **Framework:** *(TBD — e.g., Swift / SwiftUI, iOS minimum version)*
- **Camera Pipeline:** *(TBD — e.g., AVFoundation, target FPS & resolution)*
- **Ball Recognition & Tracking:** *(TBD — e.g., Vision / CoreML model, color/geometry fallback, multi-frame tracker, distance/bearing estimation)*
- **Control Loop / Autonomy Modes:** *(TBD — e.g., Manual joystick, Semi-auto target lock, Autonomous search & collect, Safety E-stop)*

## 3. Ball Picker Hardware
- **Controller / MCU:** *(TBD)*
- **Drive & Steering:** *(TBD — differential drive, Ackermann, motor driver, encoders)*
- **Ball Collection Mechanism:** *(TBD — roller, hopper, sensors)*
- **Power & Safety:** *(TBD — battery, watchdog timeout, emergency stop)*

## 4. Communication Protocol (iPhone ↔ Ball Picker)
- **Transport:** *(TBD — BLE GATT / Wi-Fi WebSocket / UDP / HTTP)*
- **Discovery / Pairing:** *(TBD — service UUIDs, mDNS, static AP IP)*
- **Command Schema (Phone → Picker):** *(TBD — e.g., linear/angular velocity, collector state, heartbeat/estop)*
- **Telemetry Schema (Picker → Phone):** *(TBD — e.g., battery, state, fault codes, sensor readings)*

## 5. Repository Structure
*(Update as directories like `ios/`, `firmware/`, `ml/`, `protocol/` are added.)*
