#!/usr/bin/env python3
"""
TennisBot Day-1 Pre-Trained Neural Network Exporter (100% Apache-2.0 YOLOX-Tiny -> Core ML FP16).

Downloads Megvii's official Apache-2.0 `yolox_tiny.onnx` (COCO-80: detects BOTH `sports ball`
and `person` on Day 1!), verifies ADR-0006 license + ANE op compliance, and exports an iOS 16+
Apple Neural Engine `.mlpackage` configured for native Vision `VNCoreMLRequest` BGR [0..255] input
and `TennisBotVisionManager.swift`'s built-in YOLOX [8, 16, 32] grid decoder + IoU NMS.

Usage (macOS or Linux with `pip install onnx coremltools`):
  python3 tools/fetch_day1_coreml_model.py \\
      --out app_flutter/ios/Runner/TennisBotDetector.mlpackage

Then open `app_flutter/ios/Runner.xcworkspace`, ensure `TennisBotDetector.mlpackage` is in the
Runner target's "Copy Bundle Resources", and hit Run (▶). Tab 1 (Vision Test) will automatically
switch from `optic_yellow` to `coreml` (ANE) — tap `Det: Auto / Yellow` to A/B compare live!
"""

from __future__ import annotations

import argparse
import math
import sys
import urllib.request
from pathlib import Path
from typing import List, Tuple

from audit_edge_ops import audit_license, audit_ops, extract_ops

OFFICIAL_YOLOX_TINY_URL = (
    "https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_tiny.onnx"
)
CODE_LICENSE = "Apache-2.0"
WEIGHTS_LICENSE = "Apache-2.0"
DEFAULT_STRIDES = (8, 16, 32)


def build_yolox_grids(
    input_w: int,
    input_h: int,
    strides: Tuple[int, ...] = DEFAULT_STRIDES,
) -> List[Tuple[int, int, int]]:
    """Builds exact (grid_x, grid_y, stride) lookup table matching TennisBotVisionManager.swift."""
    grids: List[Tuple[int, int, int]] = []
    for s in strides:
        gw = input_w // s
        gh = input_h // s
        for gy in range(gh):
            for gx in range(gw):
                grids.append((gx, gy, s))
    return grids


def decode_yolox_row(
    raw_cx: float,
    raw_cy: float,
    raw_w: float,
    raw_h: float,
    grid: Tuple[int, int, int],
    input_w: int,
    input_h: int,
) -> Tuple[float, float, float, float]:
    """Decodes one raw YOLOX output row into normalized (left, top, right, bottom) in [0..1]."""
    gx, gy, stride = grid
    cx = (raw_cx + gx) * stride / float(input_w)
    cy = (raw_cy + gy) * stride / float(input_h)
    bw = math.exp(min(6.0, raw_w)) * stride / float(input_w)
    bh = math.exp(min(6.0, raw_h)) * stride / float(input_h)
    return (
        max(0.0, min(1.0, cx - 0.5 * bw)),
        max(0.0, min(1.0, cy - 0.5 * bh)),
        max(0.0, min(1.0, cx + 0.5 * bw)),
        max(0.0, min(1.0, cy + 0.5 * bh)),
    )


def download_yolox_onnx(dest: Path, url: str = OFFICIAL_YOLOX_TINY_URL) -> Path:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 1_000_000:
        print(f"Using cached ONNX -> {dest} ({dest.stat().st_size / 1e6:.1f} MB)")
        return dest
    print(f"Downloading Apache-2.0 YOLOX-Tiny ONNX from {url} ...")
    urllib.request.urlretrieve(url, dest)
    print(f"Saved -> {dest} ({dest.stat().st_size / 1e6:.1f} MB)")
    return dest


def inspect_onnx_input(onnx_path: Path) -> Tuple[str, int, int]:
    import onnx  # type: ignore

    model = onnx.load(str(onnx_path))
    inp = model.graph.input[0]
    dims = [d.dim_value for d in inp.type.tensor_type.shape.dim]
    # Standard NCHW: [1, 3, H, W]
    h = dims[2] if len(dims) >= 4 and dims[2] > 0 else 416
    w = dims[3] if len(dims) >= 4 and dims[3] > 0 else 416
    return inp.name, int(w), int(h)


def convert_to_coreml(
    onnx_path: Path,
    out_path: Path,
    fp16: bool = True,
    raw_grids: bool = True,
) -> None:
    try:
        import coremltools as ct  # type: ignore
    except ImportError as exc:
        raise RuntimeError(
            "Core ML export requires `pip install onnx coremltools` (Python 3.10-3.12)."
        ) from exc

    input_name, in_w, in_h = inspect_onnx_input(onnx_path)
    print(f"ONNX input '{input_name}': {in_w}x{in_h} (BGR [0..255], {len(build_yolox_grids(in_w, in_h))} grid cells)")

    image_input = ct.ImageType(
        name=input_name,
        shape=(1, 3, in_h, in_w),
        scale=1.0,
        bias=[0.0, 0.0, 0.0],
        color_layout=ct.colorlayout.BGR,
    )
    mlmodel = ct.convert(
        str(onnx_path),
        source="onnx",
        inputs=[image_input],
        minimum_deployment_target=ct.target.iOS16,
        compute_precision=ct.precision.FLOAT16 if fp16 else ct.precision.FLOAT32,
        compute_units=ct.ComputeUnit.ALL,
    )
    mlmodel.author = "TennisBot (Apache-2.0 Megvii YOLOX-Tiny Day-1 COCO)"
    mlmodel.short_description = (
        "Day-1 Apache-2.0 YOLOX-Tiny (COCO sports ball + person) for iOS 16+ ANE."
    )
    mlmodel.user_defined_metadata["license"] = "Apache-2.0"
    mlmodel.user_defined_metadata["layout"] = "coco80"
    mlmodel.user_defined_metadata["yolox_raw_grids"] = "true" if raw_grids else "false"
    mlmodel.user_defined_metadata["strides"] = ",".join(str(s) for s in DEFAULT_STRIDES)
    mlmodel.user_defined_metadata["input_width"] = str(in_w)
    mlmodel.user_defined_metadata["input_height"] = str(in_h)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    mlmodel.save(str(out_path))
    print(f"Exported Day-1 Core ML package -> {out_path}")
    print("Next step: open app_flutter/ios/Runner.xcworkspace, add TennisBotDetector.mlpackage to Runner target, and Run!")


def main() -> int:
    ap = argparse.ArgumentParser(
        description="Fetch & export Apache-2.0 Day-1 YOLOX-Tiny (COCO ball+person) -> Core ML FP16 (.mlpackage)."
    )
    ap.add_argument(
        "--onnx",
        type=Path,
        default=None,
        help="Optional local yolox_tiny.onnx path (skips GitHub download)",
    )
    ap.add_argument(
        "--cache",
        type=Path,
        default=Path("build/yolox_tiny.onnx"),
        help="Download cache path for official Megvii yolox_tiny.onnx",
    )
    ap.add_argument(
        "--out",
        type=Path,
        default=Path("app_flutter/ios/Runner/TennisBotDetector.mlpackage"),
        help="Output Core ML .mlpackage path",
    )
    ap.add_argument("--fp32", action="store_true", help="Export FP32 instead of FP16")
    ap.add_argument(
        "--decoded",
        action="store_true",
        help="Mark ONNX as already grid-decoded (sets yolox_raw_grids=false)",
    )
    ap.add_argument(
        "--dry-run",
        action="store_true",
        help="Verify license & grid decode math without downloading or calling coremltools",
    )
    args = ap.parse_args()

    errors = audit_license(CODE_LICENSE, WEIGHTS_LICENSE)
    if args.dry_run:
        grids_416 = build_yolox_grids(416, 416)
        grids_640 = build_yolox_grids(640, 480)
        assert len(grids_416) == 3549, f"Expected 3549 cells for 416x416, got {len(grids_416)}"
        assert len(grids_640) == 6300, f"Expected 6300 cells for 640x480, got {len(grids_640)}"
        if errors:
            print("LICENSE AUDIT FAILED:", errors)
            return 1
        print(
            f"Dry-run OK: Apache-2.0 verified, 416x416={len(grids_416)} cells, 640x480={len(grids_640)} cells."
        )
        return 0

    onnx_path = args.onnx if args.onnx is not None else download_yolox_onnx(args.cache)
    ops = extract_ops(onnx_path)
    errors.extend(audit_ops(ops))
    if errors:
        print("EXPORT BLOCKED BY ADR-0006 AUDIT:")
        for e in errors:
            print(f"  - {e}")
        return 1

    print(f"ADR-0006 audit PASSED ({len(ops)} unique ONNX ops, 100% Apache-2.0).")
    convert_to_coreml(onnx_path, args.out, fp16=not args.fp32, raw_grids=not args.decoded)
    return 0


if __name__ == "__main__":
    sys.exit(main())
