# Gate 1 — Apache-2.0 Vision Model Selection, Fine-Tuning & Horizon-Tile Recipe (V8.8)

- **License Guarantee (ADR-0006):** 100% Apache-2.0 (`RTMDet-Tiny` via `open-mmlab/mmdetection` OR `YOLOX-Tiny` via `Megvii-BaseDetection/YOLOX`, code + pretrained weights). Zero AGPL/GPL contamination; safe for App Store distribution.
- **Target Classes (3):** `0: tennis_ball`, `1: person` *(must include close-range legs/shoes at 0.4–1.5 m!)*, `2: tennis_net`.

## 0. Verified V8.8 Zero-Blindspot 5-Seed Closed-Loop Benchmark (`tools/sim_v87_model_benchmark.py`)
Evaluated across 8 permissive-license models on **TennisBot V8.8 Zero-Blindspot** (`412 mm` / `±206 mm` uniform-52 mm wide ski, `21.5°` inward-roll leaf, `2× VL53L1X @ (238, ±58, 105) mm`, `106°` HFOV + `0.50 m` nose blind spot, zero-oracle controller, honest dual-cadence Hybrid, and 45-min `35°C` + `36°C` summer-sun thermal endurance):

| Rank | Model | Lic/Wts | ANE\* | Wall/Corner (5-seed) | Avg Time | W5 Fence | N1 Net | Open | 35°C / 36°C Crit | Score |
|---|---|---|---:|---|---:|---:|---:|---:|---:|---:|
| **#1** | **RTMDet-Tiny 512 (Hybrid)** | **Ap2/Ap2** | **5.8 ms** | **209/215 (97.2 ± 1.9%)** | **8.4 s** | **5/5** | **5/5** | **100%** | **0s / 478s** | **96.6** |
| #2 | YOLOX-Tiny 512 (Hybrid) | Ap2/Ap2 | 6.8 ms | 204/215 (94.9 ± 1.9%) | 9.0 s | 5/5 | 5/5 | 100% | 0s / 902s | 94.6 |
| #3 | YOLOv9-MIT-T+P2 512 (Hyb) | MIT/Scratch | 8.9 ms | 207/215 (96.3 ± 2.1%) | 8.0 s | 5/5 | 5/5 | 100% | 0s / 1508s | 93.9 |
| #4 | RTMDet-Tiny 512 (10Hz ML) | Ap2/Ap2 | 5.8 ms | 207/215 (96.3 ± 2.1%) | 8.6 s | 5/5 | 5/5 | 98% | 0s / 1546s | 93.7 |
| #5 | YOLOX-S 512 (Hybrid) | Ap2/Ap2 | 11.4 ms | 208/215 (96.7 ± 1.3%) | 8.8 s | 5/5 | 5/5 | 100% | 0s / 2103s | 93.7 |
| #6 | YOLOX-Nano 416 (15Hz) | Ap2/Ap2 | 4.6 ms | 204/215 (94.9 ± 1.9%) | 9.9 s | 5/5 | 5/5 | 98% | 0s / 1886s | 91.6 |
| #7 | YOLOX-Tiny 640 (15Hz Base) | Ap2/Ap2 | 9.2 ms | 212/215 (98.6 ± 2.1%) | 8.6 s | 5/5 | 5/5 | 100% | 1368s / 2213s | 90.4 |
| #8 | YCbCr-320 (Classical) | MIT/N/A | 1.6 ms | 192/215 (89.3 ± 2.1%) | 10.0 s | 3/5 | 1/5 | 100% | 0s / 0s | 47.1 |

*\*ANE latencies are analytical A15 FP16 pre-Gate-0a estimates; confirm on-device in Xcode Performance Report.*
- **Robustness ablations:** **`RTMDet-Tiny 512 (Hybrid)`** stays **#1** even under an adversarial `-5%` recall handicap (**98.0** vs 94.9 `#2`) AND under equal `92%` post-fine-tuning recall (**96.8** vs 94.9 `#2`), driven by `3.9 GFLOPs` CSPNeXt efficiency and best-in-class `36°C` hot-court thermal headroom (`478 s` vs `902–2213 s`).
- **Drop-in Backup (#2):** **`YOLOX-Tiny 512 (Hybrid)`** (`94.6`, Apache-2.0 code + weights, `0s` @ `35°C`, simplest PyTorch/ONNX training loop).

## 1. Collect Full-Resolution Court Frames (`>= 2,000` frames)
1. Use the in-app **Manual / Bench → Snap 1920×1440** button (or record `1920×1440` / 4K 4:3 clips on the docked V8.8 chassis at `Z = 0.439 m, -15°`).
2. Cover all failure modes flagged in [`docs/design-review-adversarial.md`](design-review-adversarial.md):
   - Balls at `0.4–2.5 m` (near pass) AND `4–10 m` (far horizon strip), on green, blue, clay, and sun/shadow transitions.
   - **Close-range legs/shoes/ankles** (`0.4–1.5 m`, adult + child height) so person-stop never collapses at `< 1 m`.
   - Balls resting **against and behind the tennis net**, flush against chain-link fences, and occluded by `Ø73 mm` corner steel posts.
3. Pull `captures/` + `metadata.jsonl` from the iOS **Files** app (`On My iPhone → TennisBot → captures/`).

## 2. Generate Horizon-Strip Crops for Far-Ball Training
Run [`tools/e1_e3_offline_eval.py`](../tools/e1_e3_offline_eval.py) on full-res frames so the model sees **both** `512×384` (or `640×480`) full frames AND `512×192` full-res horizon tiles during training:
```bash
for f in captures/*.jpg; do
  python3 tools/e1_e3_offline_eval.py --image "$f" --export-tiles dataset/tiles
done
```
*(Never train solely on downsampled low-res JPEGs — far balls shrink below 3 px and become hard negatives.)*

## 3. Train Apache-2.0 `RTMDet-Tiny` (Winner) or `YOLOX-Tiny` (Backup)
- **Primary (`#1` Winner — `RTMDet-Tiny 512×384`):** Start from official `rtmdet_tiny_8xb32-300e_coco.pth` (`Apache-2.0`), set `num_classes = 3`, input `(384, 512)` (exact multiple of `32`), mix 70% full-frame + 30% horizon-strip tiles, and export static ONNX (`opset=17`, output `[1, N, 7]` or `[1, 7, N]` with `xywh` or `xyxy` boxes).
- **Backup (`#2` — `YOLOX-Tiny 512×384`):** Clone `https://github.com/Megvii-BaseDetection/YOLOX` (`Apache-2.0`), start from official `yolox_tiny.pth`, set `num_classes = 3`, input `(384, 512)` (`4,032` grid cells vs `6,300` at `640×480`, `-36%` FLOPs), and export static ONNX (`opset=17`).

## 4. Audit & Export to Core ML FP16 (ANE)
```bash
# Primary (#1 Winner: RTMDet-Tiny 512x384, anchor-free no-objectness cols=7)
python3 tools/export_yolox_coreml.py \
  --onnx rtmdet_tiny_near_512x384.onnx \
  --decoder rtmdet \
  --box-format xyxy \
  --code-license Apache-2.0 \
  --weights-license Apache-2.0 \
  --out app_flutter/ios/Runner/TennisBotDetector.mlpackage

# Backup (#2: YOLOX-Tiny 512x384, objectness cols=8)
python3 tools/export_yolox_coreml.py \
  --onnx yolox_tiny_near_512x384.onnx \
  --decoder yolox \
  --code-license Apache-2.0 \
  --weights-license Apache-2.0 \
  --attach-nms \
  --out app_flutter/ios/Runner/TennisBotDetector.mlpackage
```
Verify in Xcode **Performance** tab on iPhone 13+: `>= 95%` ops on Neural Engine, `<= 10 ms` median latency, and zero wrong-box FP16 drift.

## 5. Runtime Efficiency Architecture (`TennisBotVisionManager.swift` + `tools/sim_model_efficiency.py`)
Monte Carlo court + 45-minute `35°C`/`36°C` direct-sun simulations (`python3 tools/sim_model_efficiency.py` & `tools/sim_v87_model_benchmark.py`) drove five runtime optimizations shipped directly in `TennisBotVisionManager.swift`:
1. **Hybrid CPU+ANE `CHASE` (`auto` mode):** `320×240` Swift YCbCr tracks the near ball at `15 Hz` (`< 1.8 ms` CPU) while Core ML runs at `5 Hz` — carrying forward fresh Core ML `person` + `tennisNet` boxes **and shadowed-corner `tennisBall` detections (`<= 250 ms`) whenever YCbCr returns empty**, cutting ANE compute duty **`-49%` to `-60%`**.
2. **Person-Alert Instant Boost:** Any Core ML `person` detection immediately overrides throttling back to **`15 Hz` Core ML** for `1.0 s`, keeping P95 `PersonGuard` 2-of-3 stop latency **`<= 150 ms`**.
3. **Early-Exit Center-First Far-Strip (`[1, 0, 2]`):** Runs **0** far tiles during `CHASE`/`SCAN_TURN`/`AVOID`/`IDLE`, bursts crisp stationary `scan_pause` frames only when near-pass saw no ball, and exits on the first tile hit.
4. **Smooth Thermal Governor:** Steps FPS (`1.0×` nominal → `0.85×` fair → `0.60×` serious with `>= 6 Hz` active freshness floor) + caps far tiles (`3 → 2 → 1`), keeping `35°C` `.critical` shutdown at **0 s** and delivering the lowest `36°C` hot-court throttling (`478 s` on `RTMDet-Tiny 512 Hybrid`).
5. **Idle Heartbeat (`2 Hz`):** Drops to `2 Hz` when paused/idle/manual (`-87%` idle ANE).

> **Zero-boilerplate Core ML loading:** `TennisBotVisionManager.swift` automatically handles NMS-wrapped `VNRecognizedObjectObservation` pipelines **AND** raw `MLMultiArray` tensors for **both** objectness models (`YOLOX`: `[1, N, 8]` / `[1, N, 85]`, raw `[8, 16, 32]` grids) **and** anchor-free no-objectness models (`RTMDet` / `YOLOv9`: `[1, N, 7]` / `[1, N, 84]` or transposed `[1, 7, N]` / `[1, 84, N]`, `xywh` or `xyxy`) with `MLMultiArray` bounds + `.isFinite` guards and built-in Swift per-class IoU NMS.
>
> **Want to test neural ball + person detection on Day 1 (before collecting court data)?** Run:
> ```bash
> python3 tools/fetch_day1_coreml_model.py --out app_flutter/ios/Runner/TennisBotDetector.mlpackage
> ```
