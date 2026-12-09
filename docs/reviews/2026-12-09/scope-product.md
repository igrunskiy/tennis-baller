# Scope & Product Red-Team (aedfa281) — received 07:59Z
Verdict: REJECT for immediate implementation (hardware-first gate violation).
- P-1 Crit: Phase 1A/1B before V7 pickup locked (10/10 dry/damp/wall). Fix: freeze beyond BLE manual deck until V7 passes.
- P-2 Crit: geometry magic numbers (cy<0.14, bottom>0.48/0.55/0.80/0.82, k1=-0.18, 0.55 s coast) assume exact 20–22° mount. Fix: 10 s horizon/floor calibration flow.
- P-3 Crit: AGPL YOLO26n/YOLOE-26n vs App Store. Fix: cut; default Apache-2.0 RF-DETR Nano / YOLOX-Tiny/S.
- P-4 High: sim over-engineered (15–20 pd). Fix: cut Layer A browser + 2x2; keep dart test + real-video replay.
- P-5 High: dual-OS native plugin + Mode 2.0 seams up front. Fix: one platform first; cut Depth/Pose seams.
- P-6 High: MVP bloat (21 FRs, 12 states, Coach 50, Tank mode, T0–T3, dataset ZIP). Fix: defer.
- P-7 High: no firmware flash/OTA, motor polarity wizard, protocol version byte; V5 name drift. Fix: add.
- P-8 High: hidden costs ($99/yr Apple, Mac CI, 2 phones). Fix: distribution plan (Android APK-first/TestFlight/AltStore).
- P-9 Med: untestable NFRs (45 min @30°C, 120 ms p95, 10:1). Fix: measurable bench checks.
- P-10 Med: no flight recorder. Fix: ring-buffer JSONL log, share sheet export.
- P-11 Low: Return-to-cart MVP. Fix: defer; pause+chime "Basket full".
Lean MVP ~16–22 pd vs 45–60 pd as written. ~7-state FSM (IDLE, MANUAL, PAUSED, SCAN, CHASE, WALL_AVOID, FAULT).
Build order: Gate0 mech+FW 10/10 pickup, lock ADR-0005 → Gate1 mounted-phone data 300+ frames, measure blind spot/pitch → Gate2 1 Apache model + lean core + native 1 OS, prove autonomous collection → Gate3 2nd OS, protocol handshake, calibration, flight logs; defer sim_web/RTC/Mode 2.0 until 25+ balls autonomous.
