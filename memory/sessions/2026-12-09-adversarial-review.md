# Session 2026-12-09 — Adversarial Design Review of App Spec v1.0

- **Conversation:** `794875b5-bb2b-42a3-8571-e12f8eed8f56`
- **Output:** [`docs/design-review-adversarial.md`](../../docs/design-review-adversarial.md) + raw reports in [`docs/reviews/2026-12-09/`](../../docs/reviews/2026-12-09/)

## What happened
- 4 read-only red-team agents, tiered by model: Safety & Robotics (pro), Vision & Mobile (inherit), Scope & Product (flash), Fact-Checker (flash).
- **All 4 rejected v1.0** for implementation. 20 deduplicated findings: 7 critical, 9 high.

## Key learnings (promote to long-term once accepted)
- **Pixel budget:** at 0.30 m / 21° / 0.5x, 4:3, 640 input, ball px = 8.2 @2 m, 3.4 @5 m, 2.1 @8 m. The horizon is at cy≈0.307. 1° of pitch = 4.9 px. Full-res horizon-strip tiles are needed for range.
- **Thresholds must be in ground metres**, with a per-frame IMU horizon. The camera pose belongs in `tennisbot_spec.json`.
- **The safety watchdog must cover vision freshness**, not only BLE arrival.
- **License:** YOLO26/YOLOE are AGPL. RF-DETR has `grid_sample` deformable attention, an iPhone ANE FP16 bug (#1692), and needs a 2-graph LiteRT split. Default to an Apache CNN (YOLOX).
- **Fact fixes:** YOLO26 is not 100% CNN (it has C2PSA); its NMS-free AP is 40.1. `US11033780B2` is individual-owned and expired (corrected in `conventions.md`). yolo-flutter-app PR #478 added `backWide` on Android.
- The perception experiments E1–E7 count as **hardware-gate work**, because they decide the mount height and tilt.

## Open
- User decisions D1–D7 (review §6).
- Hand the electrical/mount findings (R3/R4/R11/R12) to the hardware conversation `34d8a94a`.
