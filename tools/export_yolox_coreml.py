#!/usr/bin/env python3
"""
TennisBot Gate 0a (E3) Permissive CNN -> Core ML Exporter.

Exports a permissive Apache-2.0 / MIT ONNX detector (e.g. YOLOX-Tiny, RTMDet-tiny,
or YOLOv9-MIT-P2) to Apple Core ML `.mlpackage` (FP16, iOS 16+, compute_units=ALL)
for Xcode Performance Report benchmarking on iPhone 13+.

Automatically runs `tools/audit_edge_ops.py` first so non-permissive weights or
ANE-hostile ops (GridSample, DeformConv, NonZero, Loop) are blocked before export.

Usage (on macOS or Linux with `pip install onnx coremltools`):
  python3 tools/export_yolox_coreml.py \
      --onnx yolox_tiny.onnx \
      --code-license Apache-2.0 \
      --weights-license Apache-2.0 \
      --out build/TennisBotDetector_near_640x480.mlpackage
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path
from typing import Any, Dict, Tuple

from audit_edge_ops import audit_license, audit_ops, extract_ops


DEFAULT_CLASSES = ["tennis_ball", "person", "tennis_net"]

# Per-decoder ImageType preprocessing specs (consumed by Core ML ct.ImageType):
# - rtmdet: OpenMMLab RTMDet standard ImageNet BGR normalization
#           mean_bgr = [103.53, 116.28, 123.675], std_bgr = [57.375, 57.12, 58.395]
#           (single scalar scale uses mean std 57.63; per-channel bias = -mean_c / std_c)
# - yolox:  YOLOX-Tiny native BGR [0..255] unnormalized uint8 range
# - yolov9: YOLOv9-MIT RGB [0..1] normalization
DECODER_PREPROCESSING: Dict[str, Dict[str, Any]] = {
    "rtmdet": {
        "color_layout": "BGR",
        "scale": 1.0 / 57.63,
        "bias": [-103.53 / 57.375, -116.28 / 57.12, -123.675 / 58.395],
    },
    "yolox": {
        "color_layout": "BGR",
        "scale": 1.0,
        "bias": [0.0, 0.0, 0.0],
    },
    "yolov9": {
        "color_layout": "RGB",
        "scale": 1.0 / 255.0,
        "bias": [0.0, 0.0, 0.0],
    },
}


def get_decoder_preprocessing(decoder: str) -> Dict[str, Any]:
    """Return exact Core ML ImageType preprocessing config for `rtmdet`, `yolox`, or `yolov9`."""
    key = decoder.lower()
    if key not in DECODER_PREPROCESSING:
        raise ValueError(f"Unsupported decoder '{decoder}'. Expected one of {sorted(DECODER_PREPROCESSING)}.")
    cfg = DECODER_PREPROCESSING[key]
    return {
        "color_layout": cfg["color_layout"],
        "scale": float(cfg["scale"]),
        "bias": list(cfg["bias"]),
    }


def inspect_onnx_input(onnx_path: Path, default_h: int = 480, default_w: int = 640) -> Tuple[str, int, int]:
    """Inspect ONNX graph input 0 and return `(input_name, height, width)` for NCHW `(1, 3, H, W)`."""
    import onnx  # type: ignore

    model = onnx.load(str(onnx_path))
    inp = model.graph.input[0]
    dims = [d.dim_value for d in inp.type.tensor_type.shape.dim]
    h = int(dims[2]) if len(dims) >= 4 and dims[2] > 0 else default_h
    w = int(dims[3]) if len(dims) >= 4 and dims[3] > 0 else default_w
    return inp.name, h, w


def build_image_type(ct_module: Any, input_name: str, height: int, width: int, decoder: str) -> Any:
    """Construct `ct.ImageType` with the exact per-decoder color layout, scale, and bias."""
    prep = get_decoder_preprocessing(decoder)
    layout = ct_module.colorlayout.BGR if prep["color_layout"] == "BGR" else ct_module.colorlayout.RGB
    return ct_module.ImageType(
        name=input_name,
        shape=(1, 3, height, width),
        scale=prep["scale"],
        bias=prep["bias"],
        color_layout=layout,
    )


def export_coreml(
    onnx_path: Path,
    out_path: Path,
    fp16: bool = True,
    attach_nms: bool = False,
    decoder: str = "yolox",
    box_format: str = "cxcywh",
    iou_threshold: float = 0.45,
    conf_threshold: float = 0.30,
    raw_grids: bool = False,
    strides: str = "8,16,32",
) -> None:
    try:
        import coremltools as ct  # type: ignore
    except ImportError as exc:
        raise RuntimeError(
            "Core ML export requires `pip install coremltools` (run on macOS/Python 3.10-3.12)."
        ) from exc

    in_name, in_h, in_w = inspect_onnx_input(onnx_path)
    image_input = build_image_type(ct, in_name, in_h, in_w, decoder)
    precision = ct.precision.FLOAT16 if fp16 else ct.precision.FLOAT32
    mlmodel = ct.convert(
        str(onnx_path),
        source="onnx",
        inputs=[image_input],
        minimum_deployment_target=ct.target.iOS16,
        compute_precision=precision,
        compute_units=ct.ComputeUnit.ALL,
    )
    mlmodel.author = "TennisBot (ADR-0006 permissive CNN)"
    mlmodel.short_description = f"Near/Far tennis ball, person, and net detector ({decoder}, {in_w}x{in_h}, FP16 ANE)."
    mlmodel.user_defined_metadata["decoder"] = decoder
    mlmodel.user_defined_metadata["box_format"] = box_format
    mlmodel.user_defined_metadata["input_width"] = str(in_w)
    mlmodel.user_defined_metadata["input_height"] = str(in_h)
    mlmodel.user_defined_metadata["confidence_threshold"] = str(conf_threshold)
    mlmodel.user_defined_metadata["iou_threshold"] = str(iou_threshold)
    if raw_grids:
        mlmodel.user_defined_metadata["yolox_raw_grids"] = "true"
        mlmodel.user_defined_metadata["strides"] = strides
    if attach_nms:
        # Embed class labels consumed by TennisBotVisionManager.swift's built-in per-class NMS decoder
        mlmodel.user_defined_metadata["classes"] = ",".join(DEFAULT_CLASSES)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    mlmodel.save(str(out_path))
    print(f"Saved Core ML package -> {out_path} ({in_w}x{in_h}, decoder={decoder}, box_format={box_format}, raw_grids={raw_grids})")


def main() -> int:
    ap = argparse.ArgumentParser(
        description=(
            "Audit & export permissive CNN ONNX -> Core ML FP16 (iOS 16+) with ct.ImageType preprocessing "
            "(rtmdet: OpenMMLab ImageNet BGR scale=1/57.63; yolox: BGR [0..255]; yolov9: RGB [0..1])."
        )
    )
    ap.add_argument("--onnx", type=Path, required=True, help="Input ONNX model (or .json manifest with --dry-run)")
    ap.add_argument("--code-license", default="Apache-2.0")
    ap.add_argument("--weights-license", default="Apache-2.0")
    ap.add_argument("--out", type=Path, default=Path("build/TennisBotDetector.mlpackage"))
    ap.add_argument("--fp32", action="store_true", help="Export FP32 instead of FP16")
    ap.add_argument(
        "--decoder",
        choices=["yolox", "rtmdet", "yolov9"],
        default="yolox",
        help="Detector family (selects ImageType BGR/RGB normalization: rtmdet=ImageNet BGR, yolox=BGR 0..255, yolov9=RGB 0..1)",
    )
    ap.add_argument("--box-format", choices=["cxcywh", "xyxy"], default="cxcywh")
    ap.add_argument("--conf-threshold", type=float, default=0.30, help="Confidence threshold stored in model metadata")
    ap.add_argument("--iou-threshold", type=float, default=0.45, help="NMS IoU threshold stored in model metadata")
    ap.add_argument("--raw-grids", action="store_true", help="Mark output as raw undecoded YOLOX grids (sets yolox_raw_grids=true)")
    ap.add_argument("--strides", default="8,16,32", help="Comma-separated FPN strides when --raw-grids is enabled")
    ap.add_argument("--attach-nms", action="store_true", help="Embed class labels in model metadata for Swift decoder")
    ap.add_argument("--dry-run", action="store_true", help="Run license & ANE op gate without invoking coremltools")
    args = ap.parse_args()

    errors = audit_license(args.code_license, args.weights_license)
    ops = extract_ops(args.onnx)
    errors.extend(audit_ops(ops))
    if errors:
        print("EXPORT BLOCKED BY ADR-0006 AUDIT:")
        for e in errors:
            print(f"  - {e}")
        return 1

    print(f"Audit passed ({len(ops)} unique ops, code={args.code_license}, weights={args.weights_license}).")
    if args.dry_run:
        prep = get_decoder_preprocessing(args.decoder)
        print(f"Dry-run complete (coremltools skipped; decoder={args.decoder}, layout={prep['color_layout']}, scale={prep['scale']:.5f}).")
        return 0

    export_coreml(
        args.onnx,
        args.out,
        fp16=not args.fp32,
        attach_nms=args.attach_nms,
        decoder=args.decoder,
        box_format=args.box_format,
        iou_threshold=args.iou_threshold,
        conf_threshold=args.conf_threshold,
        raw_grids=args.raw_grids,
        strides=args.strides,
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
