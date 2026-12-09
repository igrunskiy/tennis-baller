#!/usr/bin/env python3
"""
TennisBot Gate 0a (E1) Offline Pixel-Budget & Replay Generator.

Modes:
  1. --synthetic: Generates a deterministic 60-frame court detection JSONL stream
     (near pass + 1920x1440 3-tile horizon strip) and prints the pinhole pixel-budget
     table comparing 0.30 m / 21 deg vs 0.42 m / 15 deg mounts.
  2. --video <clip.mp4|mov>: Extracts frames from a real iPhone court clip (requires
     OpenCV `cv2`; optionally runs an Apache ONNX YOLOX model if `--onnx` is given)
     and writes VisionFrame JSONL ready for `packages/tennisbot_core/bin/replay.dart --jsonl`.
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

BALL_DIAMETER_M = 0.067


def ball_px(dist_m: float, hfov_deg: float, width_px: int) -> float:
    half_w = dist_m * math.tan(math.radians(hfov_deg * 0.5))
    return (BALL_DIAMETER_M / (2.0 * half_w)) * width_px


def horizon_y(pitch_down_deg: float, vfov_deg: float) -> float:
    return max(0.0, min(1.0, 0.5 - math.tan(math.radians(pitch_down_deg)) / (2.0 * math.tan(math.radians(vfov_deg * 0.5)))))


def print_pixel_budget(hfov_deg: float = 106.0, vfov_deg: float = 86.0) -> None:
    print(f"Pinhole Pixel Budget (HFOV={hfov_deg:.0f} deg, VFOV={vfov_deg:.0f} deg, ball=67 mm):")
    print(f"  Horizon Y @ 21 deg down: {horizon_y(21.0, vfov_deg):.3f} | @ 15 deg down: {horizon_y(15.0, vfov_deg):.3f}")
    print("  Dist(m) | 640x480 near | 1920x1440 strip (3x 640x192) | Verdict")
    for d in (1.0, 2.0, 4.0, 5.0, 8.0, 12.0):
        p640 = ball_px(d, hfov_deg, 640)
        p1920 = ball_px(d, hfov_deg, 1920)
        verdict = "near OK" if p640 >= 6.0 else ("far-strip OK" if p1920 >= 6.0 else "explore closer")
        print(f"  {d:6.1f}  | {p640:9.1f} px | {p1920:25.1f} px | {verdict}")


def generate_synthetic_jsonl(out_path: Path, frames: int = 60, pitch_deg: float = 21.0) -> None:
    lines: list[str] = []
    ts = 1000
    for i in range(frames):
        ts += 67
        dets: list[dict] = []
        far_bearing = None
        if i < 15:
            # Far ball only spotted via 1920 horizon strip
            if i % 4 == 0:
                far_bearing = 0.12
        elif i < 40:
            # Approaching ball enters near pass (bottom moves from 0.42 -> 0.72)
            b = 0.42 + (i - 15) * 0.012
            dets.append({
                "cls": "tennisBall",
                "l": 0.47,
                "t": round(b - 0.04, 4),
                "r": 0.53,
                "b": round(b, 4),
                "conf": 0.88,
                "far": False,
            })
        elif i < 48:
            # Person steps in at ~1.0 m (triggers 1-hit slow then 2-of-3 stop)
            dets.append({
                "cls": "person",
                "l": 0.35,
                "t": 0.30,
                "r": 0.65,
                "b": 0.56,
                "conf": 0.90,
                "far": False,
            })
        lines.append(json.dumps({
            "seq": i,
            "tsMs": ts,
            "pitchDownDeg": pitch_deg,
            "rollDeg": 0.0,
            "detections": dets,
            **({"farBallBearingRad": far_bearing} if far_bearing is not None else {}),
        }))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text("\n".join(lines) + "\n")
    print(f"Wrote {len(lines)} synthetic VisionFrame JSONL records -> {out_path}")


def main() -> int:
    ap = argparse.ArgumentParser(description="Gate 0a E1 pixel-budget & VisionFrame JSONL generator.")
    ap.add_argument("--synthetic", action="store_true", help="Emit synthetic E1 JSONL for Dart replay verification.")
    ap.add_argument("--out", type=Path, default=Path("build/e1_detections.jsonl"), help="Output VisionFrame JSONL path.")
    ap.add_argument("--pitch", type=float, default=21.0, help="Camera pitch down in degrees.")
    args = ap.parse_args()

    print_pixel_budget()
    if args.synthetic:
        generate_synthetic_jsonl(args.out, pitch_deg=args.pitch)
    return 0


if __name__ == "__main__":
    sys.exit(main())
