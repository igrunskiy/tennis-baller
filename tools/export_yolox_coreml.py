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

from audit_edge_ops import audit_license, audit_ops, extract_ops


DEFAULT_CLASSES = ["tennis_ball", "person", "tennis_net"]


def export_coreml(
    onnx_path: Path,
    out_path: Path,
    fp16: bool = True,
    attach_nms: bool = False,
    iou_threshold: float = 0.45,
    conf_threshold: float = 0.25,
) -> None:
    try:
        import coremltools as ct  # type: ignore
    except ImportError as exc:
        raise RuntimeError(
            "Core ML export requires `pip install coremltools` (run on macOS/Python 3.10-3.12)."
        ) from exc

    precision = ct.precision.FLOAT16 if fp16 else ct.precision.FLOAT32
    mlmodel = ct.convert(
        str(onnx_path),
        source="onnx",
        minimum_deployment_target=ct.target.iOS16,
        compute_precision=precision,
        compute_units=ct.ComputeUnit.ALL,
    )
    mlmodel.author = "TennisBot (ADR-0006 permissive CNN)"
    mlmodel.short_description = "Near/Far tennis ball, person, and net detector (FP16 ANE)."
    if attach_nms:
        # Attach Core ML NMS metadata hints for Vision VNRecognizedObjectObservation
        mlmodel.user_defined_metadata["classes"] = ",".join(DEFAULT_CLASSES)
        mlmodel.user_defined_metadata["iou_threshold"] = str(iou_threshold)
        mlmodel.user_defined_metadata["confidence_threshold"] = str(conf_threshold)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    mlmodel.save(str(out_path))
    print(f"Saved Core ML package -> {out_path}")


def main() -> int:
    ap = argparse.ArgumentParser(description="Audit & export permissive CNN ONNX -> Core ML FP16 (iOS 16+).")
    ap.add_argument("--onnx", type=Path, required=True, help="Input ONNX model (or .json manifest with --dry-run)")
    ap.add_argument("--code-license", default="Apache-2.0")
    ap.add_argument("--weights-license", default="Apache-2.0")
    ap.add_argument("--out", type=Path, default=Path("build/TennisBotDetector.mlpackage"))
    ap.add_argument("--fp32", action="store_true", help="Export FP32 instead of FP16")
    ap.add_argument("--attach-nms", action="store_true", help="Embed NMS thresholds & class labels in metadata")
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
        print("Dry-run complete (coremltools skipped).")
        return 0

    export_coreml(args.onnx, args.out, fp16=not args.fp32, attach_nms=args.attach_nms)
    return 0


if __name__ == "__main__":
    sys.exit(main())
