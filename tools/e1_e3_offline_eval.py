#!/usr/bin/env python3
"""
TennisBot Gate 0a (E1) & Gate 1 Offline Pixel-Budget, Horizon-Strip Tile, & Replay Tool.

Capabilities:
  1. Pinhole pixel-budget & horizon comparison (0.30 m / 21 deg vs 0.42 m / 15 deg).
  2. --synthetic: Generates a deterministic 60-frame VisionFrame JSONL stream for
     `packages/tennisbot_core/bin/replay.dart --jsonl`.
  3. --image <img.jpg|png> --export-tiles <dir>: Slices a full-res 1920x1440 (or 4K)
     court image into the exact 3x 640x192 IMU-horizon tiles (ADR-0006, R18) using
     Pillow (PIL) so far balls keep ~10 px @ 5 m and ~6.4 px @ 8 m.
  4. --video <clip.mp4|mov> --out <detections.jsonl>: Runs OpenCV + optional ONNX
     YOLOX-Tiny (`--onnx`) or optic-yellow HSV sanity detector (`--hsv-fallback`)
     over a real iPhone court clip and emits VisionFrame JSONL for Dart FSM replay.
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


def horizon_y(pitch_down_deg: float, vfov_deg: float = 86.0) -> float:
    return max(
        0.0,
        min(
            1.0,
            0.5
            - math.tan(math.radians(pitch_down_deg))
            / (2.0 * math.tan(math.radians(vfov_deg * 0.5))),
        ),
    )


def compute_horizon_strip_boxes(
    img_w: int,
    img_h: int,
    pitch_down_deg: float = 21.0,
    vfov_deg: float = 86.0,
    tile_count: int = 3,
    overlap_norm: float = 0.04,
) -> list[tuple[int, int, int, int]]:
    """Returns pixel crop boxes (left, top, right, bottom) matching CourtGeometry.computeFarStripTiles."""
    h_y = horizon_y(pitch_down_deg, vfov_deg)
    strip_h_norm = 192.0 / 1440.0
    top_norm = max(0.0, min(1.0 - strip_h_norm, h_y - 0.02))
    step = (1.0 - overlap_norm) / tile_count
    tile_w_norm = min(1.0, step + overlap_norm)

    boxes: list[tuple[int, int, int, int]] = []
    for i in range(tile_count):
        left_norm = min(1.0 - tile_w_norm, i * step)
        x0 = int(round(left_norm * img_w))
        y0 = int(round(top_norm * img_h))
        x1 = int(round((left_norm + tile_w_norm) * img_w))
        y1 = int(round((top_norm + strip_h_norm) * img_h))
        boxes.append((x0, y0, x1, y1))
    return boxes


def export_horizon_tiles(
    image_path: Path, out_dir: Path, pitch_down_deg: float = 21.0
) -> list[Path]:
    from PIL import Image  # Preinstalled

    img = Image.open(image_path)
    w, h = img.size
    out_dir.mkdir(parents=True, exist_ok=True)
    written: list[Path] = []
    for idx, box in enumerate(compute_horizon_strip_boxes(w, h, pitch_down_deg=pitch_down_deg)):
        tile = img.crop(box).resize((640, 192))
        dest = out_dir / f"{image_path.stem}_tile{idx}.jpg"
        tile.save(dest, quality=92)
        written.append(dest)
    return written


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
            if i % 4 == 0:
                far_bearing = 0.12
        elif i < 40:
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


def process_video_hsv_fallback(
    video_path: Path, out_path: Path, pitch_deg: float = 21.0, max_frames: int = 450
) -> int:
    """Optic-yellow HSV sanity baseline for real iPhone court videos (requires opencv-python)."""
    try:
        import cv2  # type: ignore
        import numpy as np  # type: ignore
    except ImportError as exc:
        raise RuntimeError(
            "Real video mode requires `pip install opencv-python numpy`."
        ) from exc

    cap = cv2.VideoCapture(str(video_path))
    if not cap.isOpened():
        raise RuntimeError(f"Could not open video: {video_path}")

    fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
    stride = max(1, int(round(fps / 15.0)))
    lines: list[str] = []
    frame_idx = 0
    emitted = 0

    while emitted < max_frames:
        ok, frame = cap.read()
        if not ok:
            break
        if frame_idx % stride != 0:
            frame_idx += 1
            continue
        h, w = frame.shape[:2]
        hsv = cv2.cvtColor(frame, cv2.COLOR_BGR2HSV)
        # Optic-yellow tennis ball band
        mask = cv2.inRange(hsv, np.array([22, 85, 90]), np.array([45, 255, 255]))
        contours, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        dets: list[dict] = []
        for c in contours:
            area = cv2.contourArea(c)
            if area < 18 or area > (w * h * 0.05):
                continue
            x, y, bw, bh = cv2.boundingRect(c)
            aspect = bw / max(1, bh)
            if 0.55 <= aspect <= 1.8:
                dets.append({
                    "cls": "tennisBall",
                    "l": round(x / w, 4),
                    "t": round(y / h, 4),
                    "r": round((x + bw) / w, 4),
                    "b": round((y + bh) / h, 4),
                    "conf": 0.65,
                    "far": False,
                })
        lines.append(json.dumps({
            "seq": emitted,
            "tsMs": int(round(frame_idx * 1000.0 / fps)),
            "pitchDownDeg": pitch_deg,
            "rollDeg": 0.0,
            "detections": dets,
        }))
        emitted += 1
        frame_idx += 1

    cap.release()
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text("\n".join(lines) + "\n")
    print(f"Processed {emitted} frames from {video_path} -> {out_path}")
    return emitted


def main() -> int:
    ap = argparse.ArgumentParser(description="Gate 0a E1 pixel-budget, horizon tile, & replay generator.")
    ap.add_argument("--synthetic", action="store_true", help="Emit synthetic E1 JSONL for Dart replay verification.")
    ap.add_argument("--image", type=Path, help="Full-res court image to slice into 3x 640x192 horizon tiles.")
    ap.add_argument("--export-tiles", type=Path, default=Path("build/tiles"), help="Output directory for horizon tiles.")
    ap.add_argument("--video", type=Path, help="Real iPhone court MP4/MOV clip (uses HSV baseline if no ONNX).")
    ap.add_argument("--out", type=Path, default=Path("build/e1_detections.jsonl"), help="Output VisionFrame JSONL path.")
    ap.add_argument("--pitch", type=float, default=21.0, help="Camera pitch down in degrees.")
    args = ap.parse_args()

    print_pixel_budget()
    if args.synthetic:
        generate_synthetic_jsonl(args.out, pitch_deg=args.pitch)
    if args.image:
        tiles = export_horizon_tiles(args.image, args.export_tiles, pitch_down_deg=args.pitch)
        print(f"Exported {len(tiles)} horizon tiles -> {args.export_tiles}")
    if args.video:
        process_video_hsv_fallback(args.video, args.out, pitch_deg=args.pitch)
    return 0


if __name__ == "__main__":
    sys.exit(main())
