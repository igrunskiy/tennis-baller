# Gate 1 — Apache-2.0 YOLOX-Tiny Fine-Tuning & Horizon-Tile Recipe

- **License Guarantee (ADR-0006):** 100% Apache-2.0 (`Megvii-BaseDetection/YOLOX`, code + pretrained weights). Zero AGPL/GPL contamination; safe for App Store distribution.
- **Target Classes (3):** `0: tennis_ball`, `1: person` *(must include close-range legs/shoes at 0.4–1.5 m!)*, `2: tennis_net`.

## 1. Collect Full-Resolution Court Frames (`>= 2,000` frames)
1. Use the in-app **Manual / Bench → Snap 1920×1440** button (or record `1920×1440` / 4K 4:3 clips on the docked V8.2 chassis).
2. Cover all failure modes flagged in [`docs/design-review-adversarial.md`](design-review-adversarial.md):
   - Balls at `0.4–2.5 m` (near pass) AND `4–10 m` (far horizon strip), on green, blue, clay, and sun/shadow transitions.
   - **Close-range legs/shoes/ankles** (`0.4–1.5 m`, adult + child height) so person-stop never collapses at `< 1 m`.
   - Balls resting **against and behind the tennis net** (labeled so `isBallBeyondOrInsideNet` rejects balls through the mesh).
3. Pull `captures/` + `metadata.jsonl` from the iOS **Files** app (`On My iPhone → TennisBot → captures/`).

## 2. Generate Horizon-Strip Crops for Far-Ball Training
Run [`tools/e1_e3_offline_eval.py`](../tools/e1_e3_offline_eval.py) on full-res frames so the model sees **both** `640×480` full frames AND `640×192` full-res horizon tiles during training:
```bash
for f in captures/*.jpg; do
  python3 tools/e1_e3_offline_eval.py --image "$f" --export-tiles dataset/tiles
done
```
*(Never train solely on downsampled 640×480 JPEGs — far balls shrink below 3 px and become hard negatives.)*

## 3. Train Apache-2.0 YOLOX-Tiny
1. Clone `https://github.com/Megvii-BaseDetection/YOLOX` (Apache-2.0) and start from official `yolox_tiny.pth` (Apache-2.0).
2. Set `num_classes = 3`, input scale `(480, 640)` (native 4:3 — zero 25% letterbox waste!), strong HSV/shadow/blur augmentation, and mix 70% full-frame `640×480` + 30% horizon-strip `640×192` tiles.
3. Export static ONNX (`opset=17`, no dynamic axes):
   - `yolox_tiny_near_640x480.onnx`
   - *(Optional separate input shape or shared model tested in E3)*

## 4. Audit & Export to Core ML FP16 (ANE)
```bash
python3 tools/export_yolox_coreml.py \
  --onnx yolox_tiny_near_640x480.onnx \
  --code-license Apache-2.0 \
  --weights-license Apache-2.0 \
  --attach-nms \
  --out app_flutter/ios/Runner/TennisBotDetector.mlpackage
```
Verify in Xcode **Performance** tab on iPhone 13+: `>= 95%` ops on Neural Engine, `<= 12 ms` median latency at `640×480`, and zero wrong-box FP16 drift.

> **Zero-boilerplate Core ML loading:** `TennisBotVisionManager.swift` automatically handles **both** NMS-wrapped `VNRecognizedObjectObservation` pipelines AND raw YOLOX `MLMultiArray` outputs (`[1, N, 8]` 3-class custom or `[1, N, 85]` COCO-80 where `0=person`, `32=sports ball`, including raw `[8, 16, 32]` stride grid decoding when `yolox_raw_grids=true`) with built-in Swift per-class IoU NMS.
>
> **Want to test neural ball + person detection on Day 1 (before collecting court data)?** Run:
> ```bash
> python3 tools/fetch_day1_coreml_model.py --out app_flutter/ios/Runner/TennisBotDetector.mlpackage
> ```
