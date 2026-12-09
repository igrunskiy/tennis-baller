# ADR-0006: Vision Model License, Platform Order, and the High-Resolution Strategy

- **Date:** 2026-12-09
- **Status:** Accepted (license and platform). Proposed (exact model, pending Gate 0a experiment E3)
- **Inputs:** [`docs/design-review-adversarial.md`](../../docs/design-review-adversarial.md), user decisions of 2026-12-09

## Decisions
1. **Permissive licenses only (D2).** Code and weights must both be Apache-2.0, MIT or BSD. No AGPL or GPL (YOLO5/8/11/12/13/26, YOLOE, YOLO-World, YOLOv6) and no non-commercial weights (YOLO-NAS, FastVLM, DINOv3-based DEIMv2 sizes). Check the license **on the exact checkpoint file**, or train the weights ourselves.
2. **iOS first (D3).** Core ML on the Neural Engine. Android/LiteRT comes later.
   - The repo is public, so CI can build on free GitHub Actions macOS runners.
   - Installing on a device needs the user's Mac with Xcode. A free Apple ID works, but the app expires every 7 days; $99/yr is needed only for TestFlight or the App Store.
3. **The model must be CNN-only, so all of it runs on the Neural Engine.** Transformer and deformable-attention models are bench-only. RF-DETR is dropped as a primary (grid_sample, ANE FP16 bug #1692, native 384 px).
4. **Resolution comes from the input pipeline, not from switching to a bigger model.** One set of weights runs on two input shapes:
   - **Near pass:** the full frame at 640×480, every frame, 15 FPS. It handles balls within ~3 m, people, and the net.
   - **Far pass:** a full-resolution **horizon strip**. It is cropped around the horizon line from the IMU out of a 1920×1440 capture (4K is an option later) and cut into 3 tiles of 640×192 (or 1×1280×256). It runs at ~3–5 Hz, rotating through the tiles. It only gives a **heading** to explore toward; the near pass confirms the ball once it is close.
   - Ball size at 0.30 m height and 21° tilt (pinhole estimate): about 10 px at 5 m and 6.4 px at 8 m with the 1920 strip, against 3.4 px and 2.1 px with a 640 full frame.

## Model candidates for E3 (benchmark on the target iPhone with the Xcode Core ML performance report)
| Candidate | License (code / weights) | Why |
|---|---|---|
| **YOLOX-Tiny / Nano** (Megvii) | Apache / Apache | Baseline. Pure CNN, simple export, permissive weights |
| **YOLOv9-t/s with a P2 (stride-4) head** (MultimediaTechLab/YOLO, or LibreYOLO9P2) | MIT / MIT for the COCO checkpoints, still being audited | The stride-4 head targets 4–8 px objects. Train our own P2 weights; **do not** use the VisDrone checkpoint, which is CC-BY-NC |
| **RTMDet-tiny** (MMDetection, not MMYOLO) | Apache / Apache | Strong CNN for small objects |
| PP-PicoDet-S/M | Apache / Apache | Built for mobile. Fallback |

Default if E3 is close: **YOLOX-Tiny**, because it is the simplest to train and export. Pick the P2 variant only if E1/E3 show a clear gain on balls at 5–8 m.

## Rejected for now (simplicity)
- **AVCaptureMultiCamSession** (0.5x for near plus the 1x lens for far). It doubles ball pixels per degree, but costs extra thermal load and complexity. Reconsider only if the strip pass falls short.
- A classical HSV "optic yellow" blob pre-filter. Keep it only as a fallback for the far pass.

## Consequences
- Every threshold is in ground metres, using the per-frame IMU horizon and the camera pose from `protocol/tennisbot_spec.json`.
- The dataset is captured at full resolution, so strips can be cut for training.
- The SCAN state becomes "stop-and-look + explore toward the best far candidate".
