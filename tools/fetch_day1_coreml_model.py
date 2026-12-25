#!/usr/bin/env python3
"""
TennisBot Day-1 Pre-Trained Neural Network Exporter (100% Apache-2.0 YOLOX-Tiny -> Core ML FP16).

Downloads Megvii's official Apache-2.0 `yolox_tiny.pth` (COCO-80: detects `sports ball`,
`person`, plus court bags/benches/backpacks on Day 1!), verifies ADR-0006 license compliance,
loads weights strictly into a clean ANE-friendly PyTorch YOLOX-Tiny module, and exports an
iOS 16+ Apple Neural Engine `.mlpackage` configured for native Vision `VNCoreMLRequest` BGR
[0..255] input and `TennisBotVisionManager.swift`'s built-in YOLOX [8, 16, 32] grid decoder.

Usage (macOS or Linux with `pip install torch coremltools`):
  python3 tools/fetch_day1_coreml_model.py \\
      --out app_flutter/ios/Runner/TennisBotDetector.mlpackage

Then compile into Runner.app (`xcrun coremlcompiler compile ...`) or add to Xcode "Copy Bundle
Resources". Tab 1 (Vision Test) will automatically switch from `optic_yellow` to `coreml` (ANE)!
"""

from __future__ import annotations

import argparse
import math
import sys
import urllib.request
from pathlib import Path
from typing import Any, List, Tuple

from audit_edge_ops import audit_license, audit_ops, extract_ops

OFFICIAL_YOLOX_TINY_URL = (
    "https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_tiny.onnx"
)
OFFICIAL_YOLOX_TINY_PTH_URL = (
    "https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_tiny.pth"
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


def download_file(dest: Path, url: str, label: str) -> Path:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 1_000_000:
        print(f"Using cached {label} -> {dest} ({dest.stat().st_size / 1e6:.1f} MB)")
        return dest
    print(f"Downloading Apache-2.0 {label} from {url} ...")
    urllib.request.urlretrieve(url, dest)
    print(f"Saved -> {dest} ({dest.stat().st_size / 1e6:.1f} MB)")
    return dest


def download_yolox_onnx(dest: Path, url: str = OFFICIAL_YOLOX_TINY_URL) -> Path:
    return download_file(dest, url, "YOLOX-Tiny ONNX")


def build_yolox_tiny_pytorch(depth: float = 0.33, width: float = 0.375, num_classes: int = 80) -> Any:
    """Clean, 100% ANE-friendly pure PyTorch YOLOX-Tiny matching Megvii's official checkpoint keys."""
    import torch
    import torch.nn as nn

    class BaseConv(nn.Module):
        def __init__(self, in_c: int, out_c: int, k: int, s: int = 1):
            super().__init__()
            self.conv = nn.Conv2d(in_c, out_c, k, stride=s, padding=(k - 1) // 2, bias=False)
            self.bn = nn.BatchNorm2d(out_c, eps=1e-3, momentum=0.03)
            self.act = nn.SiLU(inplace=True)

        def forward(self, x: Any) -> Any:
            return self.act(self.bn(self.conv(x)))

    class Bottleneck(nn.Module):
        def __init__(self, in_c: int, out_c: int, shortcut: bool = True):
            super().__init__()
            self.conv1 = BaseConv(in_c, out_c, 1, 1)
            self.conv2 = BaseConv(out_c, out_c, 3, 1)
            self.use_add = shortcut and in_c == out_c

        def forward(self, x: Any) -> Any:
            y = self.conv2(self.conv1(x))
            return x + y if self.use_add else y

    class CSPLayer(nn.Module):
        def __init__(self, in_c: int, out_c: int, n: int = 1, shortcut: bool = True):
            super().__init__()
            mid = out_c // 2
            self.conv1 = BaseConv(in_c, mid, 1, 1)
            self.conv2 = BaseConv(in_c, mid, 1, 1)
            self.conv3 = BaseConv(2 * mid, out_c, 1, 1)
            self.m = nn.Sequential(*[Bottleneck(mid, mid, shortcut) for _ in range(n)])

        def forward(self, x: Any) -> Any:
            return self.conv3(torch.cat((self.m(self.conv1(x)), self.conv2(x)), dim=1))

    class SPPBottleneck(nn.Module):
        def __init__(self, in_c: int, out_c: int, kernels: Tuple[int, ...] = (5, 9, 13)):
            super().__init__()
            mid = in_c // 2
            self.conv1 = BaseConv(in_c, mid, 1, 1)
            self.m = nn.ModuleList([nn.MaxPool2d(k, stride=1, padding=k // 2) for k in kernels])
            self.conv2 = BaseConv(mid * (len(kernels) + 1), out_c, 1, 1)

        def forward(self, x: Any) -> Any:
            x = self.conv1(x)
            return self.conv2(torch.cat([x] + [pool(x) for pool in self.m], dim=1))

    class Focus(nn.Module):
        def __init__(self, in_c: int, out_c: int, k: int = 3):
            super().__init__()
            self.conv = BaseConv(in_c * 4, out_c, k, 1)

        def forward(self, x: Any) -> Any:
            tl = x[:, :, 0::2, 0::2]
            bl = x[:, :, 1::2, 0::2]
            tr = x[:, :, 0::2, 1::2]
            br = x[:, :, 1::2, 1::2]
            return self.conv(torch.cat((tl, bl, tr, br), dim=1))

    class CSPDarknet(nn.Module):
        def __init__(self) -> None:
            super().__init__()
            bc = int(width * 64)  # 24
            bd = max(round(depth * 3), 1)  # 1
            self.stem = Focus(3, bc, k=3)
            self.dark2 = nn.Sequential(BaseConv(bc, bc * 2, 3, 2), CSPLayer(bc * 2, bc * 2, n=bd))
            self.dark3 = nn.Sequential(
                BaseConv(bc * 2, bc * 4, 3, 2), CSPLayer(bc * 4, bc * 4, n=bd * 3)
            )
            self.dark4 = nn.Sequential(
                BaseConv(bc * 4, bc * 8, 3, 2), CSPLayer(bc * 8, bc * 8, n=bd * 3)
            )
            self.dark5 = nn.Sequential(
                BaseConv(bc * 8, bc * 16, 3, 2),
                SPPBottleneck(bc * 16, bc * 16),
                CSPLayer(bc * 16, bc * 16, n=bd, shortcut=False),
            )

        def forward(self, x: Any) -> Tuple[Any, Any, Any]:
            x = self.stem(x)
            x = self.dark2(x)
            d3 = self.dark3(x)
            d4 = self.dark4(d3)
            d5 = self.dark5(d4)
            return d3, d4, d5

    class YOLOPAFPN(nn.Module):
        def __init__(self) -> None:
            super().__init__()
            self.backbone = CSPDarknet()
            c3, c4, c5 = int(256 * width), int(512 * width), int(1024 * width)  # 96, 192, 384
            n = max(round(depth * 3), 1)
            self.upsample = nn.Upsample(scale_factor=2, mode="nearest")
            self.lateral_conv0 = BaseConv(c5, c4, 1, 1)
            self.C3_p4 = CSPLayer(c4 * 2, c4, n=n, shortcut=False)
            self.reduce_conv1 = BaseConv(c4, c3, 1, 1)
            self.C3_p3 = CSPLayer(c3 * 2, c3, n=n, shortcut=False)
            self.bu_conv2 = BaseConv(c3, c3, 3, 2)
            self.C3_n3 = CSPLayer(c3 * 2, c4, n=n, shortcut=False)
            self.bu_conv1 = BaseConv(c4, c4, 3, 2)
            self.C3_n4 = CSPLayer(c4 * 2, c5, n=n, shortcut=False)

        def forward(self, x: Any) -> Tuple[Any, Any, Any]:
            x2, x1, x0 = self.backbone(x)
            fpn0 = self.lateral_conv0(x0)
            f_out0 = self.C3_p4(torch.cat((self.upsample(fpn0), x1), dim=1))
            fpn1 = self.reduce_conv1(f_out0)
            pan_out2 = self.C3_p3(torch.cat((self.upsample(fpn1), x2), dim=1))
            p_out1 = self.bu_conv2(pan_out2)
            pan_out1 = self.C3_n3(torch.cat((p_out1, fpn1), dim=1))
            p_out0 = self.bu_conv1(pan_out1)
            pan_out0 = self.C3_n4(torch.cat((p_out0, fpn0), dim=1))
            return pan_out2, pan_out1, pan_out0

    class YOLOXHead(nn.Module):
        def __init__(self) -> None:
            super().__init__()
            in_ch = [int(256 * width), int(512 * width), int(1024 * width)]
            mid = int(256 * width)  # 96
            self.stems = nn.ModuleList([BaseConv(c, mid, 1, 1) for c in in_ch])
            self.cls_convs = nn.ModuleList(
                [nn.Sequential(BaseConv(mid, mid, 3, 1), BaseConv(mid, mid, 3, 1)) for _ in in_ch]
            )
            self.reg_convs = nn.ModuleList(
                [nn.Sequential(BaseConv(mid, mid, 3, 1), BaseConv(mid, mid, 3, 1)) for _ in in_ch]
            )
            self.cls_preds = nn.ModuleList([nn.Conv2d(mid, num_classes, 1, 1, 0) for _ in in_ch])
            self.reg_preds = nn.ModuleList([nn.Conv2d(mid, 4, 1, 1, 0) for _ in in_ch])
            self.obj_preds = nn.ModuleList([nn.Conv2d(mid, 1, 1, 1, 0) for _ in in_ch])

        def forward(self, feats: Tuple[Any, Any, Any]) -> Any:
            outputs = []
            for i, x in enumerate(feats):
                x = self.stems[i](x)
                cls_out = torch.sigmoid(self.cls_preds[i](self.cls_convs[i](x)))
                reg_feat = self.reg_convs[i](x)
                reg_out = self.reg_preds[i](reg_feat)
                obj_out = torch.sigmoid(self.obj_preds[i](reg_feat))
                # [B, 85, H, W] -> [B, H*W, 85] matching TennisBotVisionManager.swift raw grid decoder
                y = torch.cat((reg_out, obj_out, cls_out), dim=1)
                outputs.append(y.flatten(2).transpose(1, 2))
            return torch.cat(outputs, dim=1)

    class YOLOX(nn.Module):
        def __init__(self) -> None:
            super().__init__()
            self.backbone = YOLOPAFPN()
            self.head = YOLOXHead()

        def forward(self, x: Any) -> Any:
            return self.head(self.backbone(x))

    return YOLOX().eval()


def convert_pth_to_coreml(
    pth_path: Path,
    out_path: Path,
    input_w: int = 512,
    input_h: int = 384,
    fp16: bool = True,
) -> None:
    try:
        import coremltools as ct  # type: ignore
        import torch  # type: ignore
    except ImportError as exc:
        raise RuntimeError(
            "Core ML export requires `pip install torch coremltools` (Python 3.10-3.12)."
        ) from exc

    model = build_yolox_tiny_pytorch()
    ckpt = torch.load(str(pth_path), map_location="cpu", weights_only=False)
    state_dict = ckpt["model"] if isinstance(ckpt, dict) and "model" in ckpt else ckpt
    model.load_state_dict(state_dict, strict=True)
    model.eval()

    dummy = torch.zeros(1, 3, input_h, input_w)
    with torch.no_grad():
        sample_out = model(dummy)
    expected_cells = len(build_yolox_grids(input_w, input_h))
    if tuple(sample_out.shape) != (1, expected_cells, 85):
        raise RuntimeError(
            f"Unexpected YOLOX output shape {tuple(sample_out.shape)} (expected (1, {expected_cells}, 85))"
        )
    print(f"Verified YOLOX-Tiny PyTorch forward -> {tuple(sample_out.shape)} (BGR [0..255], {expected_cells} grid cells)")

    # PyTorch 2.6+ uses torch.export.export -> ATEN dialect via run_decompositions({}) for coremltools 8/9+.
    if hasattr(torch, "export") and hasattr(torch.export, "export"):
        exported = torch.export.export(model, (dummy,))
        if hasattr(exported, "run_decompositions"):
            exported = exported.run_decompositions({})
        traced_or_exported = exported
    else:
        traced_or_exported = torch.jit.trace(model, dummy)

    image_input = ct.ImageType(
        name="images",
        shape=(1, 3, input_h, input_w),
        scale=1.0,
        bias=[0.0, 0.0, 0.0],
        color_layout=ct.colorlayout.BGR,
    )
    mlmodel = ct.convert(
        traced_or_exported,
        inputs=[image_input],
        minimum_deployment_target=ct.target.iOS16,
        compute_precision=ct.precision.FLOAT16 if fp16 else ct.precision.FLOAT32,
        compute_units=ct.ComputeUnit.ALL,
    )
    mlmodel.author = "TennisBot (Apache-2.0 Megvii YOLOX-Tiny Day-1 COCO)"
    mlmodel.short_description = (
        "Day-1 Apache-2.0 YOLOX-Tiny (COCO sports ball, person & court bags/benches) for iOS 16+ ANE."
    )
    mlmodel.user_defined_metadata["license"] = "Apache-2.0"
    mlmodel.user_defined_metadata["layout"] = "coco80"
    mlmodel.user_defined_metadata["yolox_raw_grids"] = "true"
    mlmodel.user_defined_metadata["strides"] = ",".join(str(s) for s in DEFAULT_STRIDES)
    mlmodel.user_defined_metadata["input_width"] = str(input_w)
    mlmodel.user_defined_metadata["input_height"] = str(input_h)
    mlmodel.user_defined_metadata["confidence_threshold"] = "0.28"
    mlmodel.user_defined_metadata["iou_threshold"] = "0.45"

    out_path.parent.mkdir(parents=True, exist_ok=True)
    mlmodel.save(str(out_path))
    print(f"Exported Day-1 Core ML package -> {out_path} ({input_w}x{input_h}, FP16={fp16})")


def main() -> int:
    ap = argparse.ArgumentParser(
        description="Fetch & export Apache-2.0 Day-1 YOLOX-Tiny (COCO ball+person+bags) -> Core ML FP16 (.mlpackage)."
    )
    ap.add_argument(
        "--pth",
        type=Path,
        default=None,
        help="Optional local yolox_tiny.pth path (skips GitHub download)",
    )
    ap.add_argument(
        "--onnx",
        type=Path,
        default=None,
        help="Optional local yolox_tiny.onnx path for ADR-0006 op audit",
    )
    ap.add_argument(
        "--cache",
        type=Path,
        default=Path("build/yolox_tiny.pth"),
        help="Download cache path for official Megvii yolox_tiny.pth",
    )
    ap.add_argument(
        "--out",
        type=Path,
        default=Path("app_flutter/ios/Runner/TennisBotDetector.mlpackage"),
        help="Output Core ML .mlpackage path",
    )
    ap.add_argument("--width", type=int, default=512, help="Model input width (multiple of 32, default 512)")
    ap.add_argument("--height", type=int, default=384, help="Model input height (multiple of 32, default 384)")
    ap.add_argument("--fp32", action="store_true", help="Export FP32 instead of FP16")
    ap.add_argument(
        "--dry-run",
        action="store_true",
        help="Verify license & grid decode math without downloading or calling coremltools",
    )
    args = ap.parse_args()

    errors = audit_license(CODE_LICENSE, WEIGHTS_LICENSE)
    if args.dry_run:
        grids_416 = build_yolox_grids(416, 416)
        grids_512 = build_yolox_grids(512, 384)
        grids_640 = build_yolox_grids(640, 480)
        assert len(grids_416) == 3549, f"Expected 3549 cells for 416x416, got {len(grids_416)}"
        assert len(grids_512) == 4032, f"Expected 4032 cells for 512x384, got {len(grids_512)}"
        assert len(grids_640) == 6300, f"Expected 6300 cells for 640x480, got {len(grids_640)}"
        if errors:
            print("LICENSE AUDIT FAILED:", errors)
            return 1
        print(
            f"Dry-run OK: Apache-2.0 verified, 512x384={len(grids_512)} cells, 416x416={len(grids_416)} cells, 640x480={len(grids_640)} cells."
        )
        return 0

    if args.onnx is not None and args.onnx.exists():
        ops = extract_ops(args.onnx)
        errors.extend(audit_ops(ops))
    if errors:
        print("EXPORT BLOCKED BY ADR-0006 AUDIT:")
        for e in errors:
            print(f"  - {e}")
        return 1

    pth_path = args.pth if args.pth is not None else download_file(
        args.cache, OFFICIAL_YOLOX_TINY_PTH_URL, "YOLOX-Tiny PyTorch checkpoint"
    )
    convert_pth_to_coreml(
        pth_path,
        args.out,
        input_w=args.width,
        input_h=args.height,
        fp16=not args.fp32,
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
