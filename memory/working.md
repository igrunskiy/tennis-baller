# Working Memory (Short-Term)

- **Last Updated:** 2026-12-08
- **Last Updated By:** Initial setup conversation (`794875b5-bb2b-42a3-8571-e12f8eed8f56`)

## Active Objective
Bootstrap the `tennis-baller` iPhone app for tennis ball image recognition and ball picker control, incorporating prior context from conversation `34d8a94a-6772-4e21-a7c3-e8ca2e0e185a`.

## Current State
- Repository initialized with a 4-tier git-backed memory layout (`AGENTS.md`, `memory/`, `.agents/skills/memory-sync/`).
- No iOS app code or firmware/protocol implementation has been committed yet.

## Pending Catch-Up
- **Conversation `34d8a94a-6772-4e21-a7c3-e8ca2e0e185a`:** Needs to pull this repo, add its prior findings/decisions/specs into `memory/long-term/architecture.md`, `memory/long-term/conventions.md`, `memory/decisions/`, and a session handoff in `memory/sessions/`, update this file, and push to `origin main`.

## Open Questions & Decisions Needed
- [ ] **Ball picker hardware & controller:** Board/MCU (e.g., ESP32, Arduino, Raspberry Pi) and actuators (drive motors, steering, pickup roller/arm).
- [ ] **Communication link & protocol:** BLE (GATT characteristics) vs. Wi-Fi (WebSocket/HTTP/UDP), framing format, safety watchdog/estop behavior.
- [ ] **iPhone mounting & camera setup:** Mounted on picker vs. external/handheld; expected court surface & lighting conditions.
- [ ] **iOS app stack:** Native Swift/SwiftUI (`AVFoundation` + `Vision`/`CoreML` + `CoreBluetooth`/`Network`) vs. cross-platform (React Native / Expo).
- [ ] **Detection approach:** Classical HSV/color+circle baseline vs. on-device CoreML object detector (e.g., YOLO/MobileNet exported to `.mlpackage`) + tracker.

## Next Actions
1. Catch up prior context from `34d8a94a-6772-4e21-a7c3-e8ca2e0e185a` into `memory/` and push.
2. Finalize architecture & control protocol in `memory/long-term/architecture.md` (and ADRs in `memory/decisions/`).
3. Scaffold the iPhone app project, camera + ball detection pipeline, and ball picker controller client.

## Recent Session Handoffs
- *(None yet — add links to `memory/sessions/YYYY-MM-DD-<topic>.md` as sessions complete.)*
