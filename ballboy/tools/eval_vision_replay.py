#!/usr/bin/env python3
"""Real-Image & Real-Video Vision-to-Brain Replay Harness for OP-COURT POCKET Rev 7.2.

Runs the EXACT iPhone hybrid detector pipeline (`TennisBotVisionManager.swift`):
  1. Official Apache-2.0 YOLOX-Tiny ONNX (`416x416` BGR, `[8, 16, 32]` grid decode)
     -> `person` (COCO 0), `sports ball` (COCO 32), `ballBasket`/bag keep-out (13, 24, 26, 28, 56)
  2. Exact BT.601 YCbCr `320x240` optic-yellow tennis ball detector with `person` / `ballBasket`
     overlap rejection
  3. Rev 7.1 ground-plane homography (`Z = 293 mm`, `tilt_down = 22 deg`)
  4. Actual compiled C++17 `BallBoyBrain` (`ballboy/core/build/libballboy.so`)

Works on EITHER:
  - A real iPhone `.mp4` / `.mov` court video (extracts frames via `ffmpeg` at `--fps 15`)
  - One or more `.jpg` / `.png` images (or a directory of images)

Produces annotated visual proof images + a JSON summary report.
"""

from __future__ import annotations

import argparse
import collections
import dataclasses
import json
import math
import pathlib
import shutil
import subprocess
import sys
import tempfile
import urllib.request
from typing import Any, Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from ballboy.sim import ballboy_physics as phys
from ballboy.sim import sim_ballboy_closed_loop as core_sim

OFFICIAL_YOLOX_TINY_URL = (
    "https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_tiny.onnx"
)
DEFAULT_MODEL_CACHE = REPO_ROOT / "ballboy" / "tools" / ".cache" / "yolox_tiny.onnx"

COCO_PERSON = 0
COCO_SPORTS_BALL = 32
COCO_KEEP_OUT = {
    13: "bench",
    24: "backpack",
    26: "handbag",
    28: "suitcase",
    56: "chair",
}

YCBCR_PRESETS = {
    "sun": (150, 94, 116, 142),
    "normal": (115, 100, 115, 145),
    "shade": (82, 106, 114, 148),
}


@dataclasses.dataclass
class Detection:
    cls: str            # "tennisBall" | "person" | "ballBasket"
    source: str         # "yolox" | "ycbcr"
    l: float            # normalized [0..1]
    t: float
    r: float
    b: float
    conf: float
    label: str = ""
    rejected_reason: str = ""
    dist_m: Optional[float] = None
    bearing_rad: Optional[float] = None
    wx: Optional[float] = None
    wy: Optional[float] = None


def box_iou(a: Detection, b: Detection) -> float:
    ix0 = max(a.l, b.l)
    iy0 = max(a.t, b.t)
    ix1 = min(a.r, b.r)
    iy1 = min(a.b, b.b)
    iw = max(0.0, ix1 - ix0)
    ih = max(0.0, iy1 - iy0)
    inter = iw * ih
    if inter <= 0.0:
        return 0.0
    area_a = max(1e-9, (a.r - a.l) * (a.b - a.t))
    area_b = max(1e-9, (b.r - b.l) * (b.b - b.t))
    return inter / (area_a + area_b - inter)


def center_inside(inner: Detection, outer: Detection, pad: float = 0.015) -> bool:
    cx = 0.5 * (inner.l + inner.r)
    cy = 0.5 * (inner.t + inner.b)
    return (outer.l - pad) <= cx <= (outer.r + pad) and (outer.t - pad) <= cy <= (outer.b + pad)


def nms(dets: List[Detection], iou_thresh: float = 0.45) -> List[Detection]:
    dets = sorted(dets, key=lambda d: d.conf, reverse=True)
    kept: List[Detection] = []
    for d in dets:
        if any(d.cls == k.cls and box_iou(d, k) > iou_thresh for k in kept):
            continue
        kept.append(d)
    return kept


class HybridVisionDetector:
    """Exact Python mirror of iOS `TennisBotVisionManager.swift` hybrid CoreML + YCbCr pipeline."""

    def __init__(
        self,
        model_path: pathlib.Path,
        yellow_preset: str = "normal",
        ball_conf: float = 0.25,
        person_conf: float = 0.35,
        keepout_conf: float = 0.30,
        enable_ycbcr: bool = True,
    ) -> None:
        import onnxruntime as ort

        self.model_path = pathlib.Path(model_path)
        if not self.model_path.exists():
            self.model_path.parent.mkdir(parents=True, exist_ok=True)
            print(f"Downloading official Apache-2.0 YOLOX-Tiny ONNX -> {self.model_path} ...")
            urllib.request.urlretrieve(OFFICIAL_YOLOX_TINY_URL, self.model_path)

        self.sess = ort.InferenceSession(str(self.model_path), providers=["CPUExecutionProvider"])
        self.input_name = self.sess.get_inputs()[0].name
        self.input_size = 416
        self.yellow_preset = yellow_preset
        self.ball_conf = ball_conf
        self.person_conf = person_conf
        self.keepout_conf = keepout_conf
        self.enable_ycbcr = enable_ycbcr

        # Precompute YOLOX [8, 16, 32] grid arrays for fast vectorized decode
        gx_list, gy_list, st_list = [], [], []
        for s in (8, 16, 32):
            g = self.input_size // s
            yv, xv = np.meshgrid(np.arange(g), np.arange(g), indexing="ij")
            gx_list.append(xv.reshape(-1))
            gy_list.append(yv.reshape(-1))
            st_list.append(np.full(g * g, s, dtype=np.float32))
        self.grid_x = np.concatenate(gx_list).astype(np.float32)
        self.grid_y = np.concatenate(gy_list).astype(np.float32)
        self.strides = np.concatenate(st_list).astype(np.float32)

    def _run_yolox(self, img: Image.Image) -> List[Detection]:
        w, h = img.size
        scale = min(self.input_size / float(w), self.input_size / float(h))
        nw, nh = int(w * scale), int(h * scale)
        resized = img.resize((nw, nh), Image.BILINEAR)
        canvas = np.full((self.input_size, self.input_size, 3), 114.0, dtype=np.float32)
        arr_bgr = np.asarray(resized, dtype=np.float32)[:, :, ::-1]
        canvas[:nh, :nw, :] = arr_bgr
        inp = canvas.transpose(2, 0, 1)[None, ...]

        raw = self.sess.run(None, {self.input_name: inp})[0][0]  # (3549, 85)
        obj = raw[:, 4]
        cls_probs = raw[:, 5:]

        cx = (raw[:, 0] + self.grid_x) * self.strides
        cy = (raw[:, 1] + self.grid_y) * self.strides
        bw = np.exp(np.clip(raw[:, 2], -10.0, 6.0)) * self.strides
        bh = np.exp(np.clip(raw[:, 3], -10.0, 6.0)) * self.strides

        dets: List[Detection] = []
        # Check person (0), sports ball (32), and keep-out classes
        check_classes: List[Tuple[int, str, str, float]] = [
            (COCO_PERSON, "person", "person", self.person_conf),
            (COCO_SPORTS_BALL, "tennisBall", "ball", self.ball_conf),
        ]
        for cid, cname in COCO_KEEP_OUT.items():
            check_classes.append((cid, "ballBasket", cname, self.keepout_conf))

        for cid, mapped_cls, lbl, thresh in check_classes:
            scores = obj * cls_probs[:, cid]
            idxs = np.where(scores >= thresh)[0]
            for idx in idxs:
                x0 = max(0.0, min(float(nw), float(cx[idx] - 0.5 * bw[idx]))) / float(nw)
                y0 = max(0.0, min(float(nh), float(cy[idx] - 0.5 * bh[idx]))) / float(nh)
                x1 = max(0.0, min(float(nw), float(cx[idx] + 0.5 * bw[idx]))) / float(nw)
                y1 = max(0.0, min(float(nh), float(cy[idx] + 0.5 * bh[idx]))) / float(nh)
                if x1 - x0 < 0.004 or y1 - y0 < 0.004:
                    continue
                dets.append(
                    Detection(
                        cls=mapped_cls,
                        source="yolox",
                        l=x0,
                        t=y0,
                        r=x1,
                        b=y1,
                        conf=float(scores[idx]),
                        label=lbl,
                    )
                )
        return nms(dets, iou_thresh=0.45)

    def _run_ycbcr_yellow(self, img: Image.Image) -> List[Detection]:
        """Exact mirror of `detectOpticYellowBalls` (320x240 BT.601 YCbCr connected components)."""
        grid_w, grid_h = 320, 240
        small = img.resize((grid_w, grid_h), Image.BILINEAR)
        rgb = np.asarray(small, dtype=np.float32)
        r_ch, g_ch, b_ch = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]

        # Full-range BT.601 YCbCr matching Apple VideoToolbox kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        y = np.clip(0.299 * r_ch + 0.587 * g_ch + 0.114 * b_ch, 0, 255).astype(np.uint8)
        cb = np.clip(128.0 - 0.168736 * r_ch - 0.331264 * g_ch + 0.5 * b_ch, 0, 255).astype(np.uint8)
        cr = np.clip(128.0 + 0.5 * r_ch - 0.418688 * g_ch - 0.081312 * b_ch, 0, 255).astype(np.uint8)

        min_y, max_cb, min_cr, max_cr = YCBCR_PRESETS.get(self.yellow_preset, YCBCR_PRESETS["normal"])
        mask = (y >= min_y) & (cb <= max_cb) & (cr >= min_cr) & (cr <= max_cr)
        visited = np.zeros_like(mask, dtype=bool)
        ys, xs = np.nonzero(mask)

        results: List[Detection] = []
        for start_y, start_x in zip(ys.tolist(), xs.tolist()):
            if visited[start_y, start_x]:
                continue
            visited[start_y, start_x] = True
            q = collections.deque([(start_x, start_y)])
            min_x = max_x = start_x
            min_y_b = max_y_b = start_y
            count = 0
            while q:
                cx, cy = q.popleft()
                count += 1
                if cx < min_x:
                    min_x = cx
                if cx > max_x:
                    max_x = cx
                if cy < min_y_b:
                    min_y_b = cy
                if cy > max_y_b:
                    max_y_b = cy
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < grid_w and 0 <= ny < grid_h and mask[ny, nx] and not visited[ny, nx]:
                        visited[ny, nx] = True
                        q.append((nx, ny))

            bw = max_x - min_x + 1
            bh = max_y_b - min_y_b + 1
            if count < 2 or bw > 96 or bh > 96:
                continue
            aspect = bw / float(max(1, bh))
            if aspect < 0.45 or aspect > 2.2:
                continue
            fill_ratio = count / float(bw * bh)
            if fill_ratio < 0.35:
                continue
            conf = min(0.95, 0.50 + 0.45 * fill_ratio)
            results.append(
                Detection(
                    cls="tennisBall",
                    source="ycbcr",
                    l=min_x / float(grid_w),
                    t=min_y_b / float(grid_h),
                    r=(max_x + 1) / float(grid_w),
                    b=(max_y_b + 1) / float(grid_h),
                    conf=conf,
                    label="yellow_blob",
                )
            )
        results.sort(key=lambda d: d.conf, reverse=True)
        return results[:16]

    def detect(self, img: Image.Image, tilt_down_deg: float = 16.0) -> Tuple[List[Detection], List[Detection]]:
        """Run hybrid CoreML (YOLOX-Tiny) + YCbCr optic-yellow fusion. Returns (accepted, rejected)."""
        coreml_dets = self._run_yolox(img)
        keepouts = [d for d in coreml_dets if d.cls in ("person", "ballBasket")]
        accepted: List[Detection] = []
        rejected: List[Detection] = []

        # Filter CoreML sports-ball boxes that overlap a person or bag/basket (e.g. neon-yellow sneakers!)
        for d in coreml_dets:
            if d.cls == "tennisBall":
                hit = next((ko for ko in keepouts if box_iou(d, ko) > 0.05 or center_inside(d, ko, pad=0.02)), None)
                if hit is not None:
                    d.rejected_reason = f"yolox_overlap:{hit.label or hit.cls}"
                    rejected.append(d)
                    continue
            accepted.append(d)

        # Compute IMU horizon Y (matching TennisBotVisionManager.computeHorizonTopDownY)
        vfov_rad = math.radians(43.0)
        horizon_y = max(0.05, min(0.85, 0.5 - math.tan(math.radians(tilt_down_deg)) / (2.0 * math.tan(0.5 * vfov_rad))))

        if self.enable_ycbcr:
            yellow_dets = self._run_ycbcr_yellow(img)
            for yd in yellow_dets:
                reason = ""
                if yd.b <= horizon_y + 0.02:
                    reason = "above_horizon"
                else:
                    for ex in accepted:
                        if ex.cls in ("person", "ballBasket"):
                            if box_iou(yd, ex) > 0.05 or center_inside(yd, ex, pad=0.02):
                                reason = f"overlap:{ex.label or ex.cls}"
                                break
                        elif ex.cls == "tennisBall":
                            if box_iou(yd, ex) > 0.25 or center_inside(yd, ex):
                                reason = "merged:yolox_ball"
                                break
                if reason:
                    yd.rejected_reason = reason
                    rejected.append(yd)
                else:
                    accepted.append(yd)
        return accepted, rejected


def project_ground_pose(
    det: Detection,
    rx: float,
    ry: float,
    rth: float,
    cam_z_m: float = 0.2930,
    tilt_down_deg: float = 16.0,
    hfov_deg: float = 70.0,
    vfov_deg: float = 43.0,
    target_z_m: float = 0.0,
) -> Optional[Tuple[float, float, float, float]]:
    """Back-project detection bottom-center onto ground plane -> (wx, wy, dist_m, bearing_rad)."""
    u_norm = 0.5 * (det.l + det.r)
    v_norm = det.b  # bottom edge contacts the court surface
    tan_h = math.tan(math.radians(hfov_deg * 0.5))
    tan_v = math.tan(math.radians(vfov_deg * 0.5))
    xn = (u_norm - 0.5) * 2.0 * tan_h
    yn = (v_norm - 0.5) * 2.0 * tan_v

    pitch = math.radians(tilt_down_deg)
    cp, sp = math.cos(pitch), math.sin(pitch)
    ray_down = sp + yn * cp
    ray_fwd = cp - yn * sp
    if ray_down <= 0.015 or ray_fwd <= 0.05:
        # Fallback for cropped foreground person whose feet are below the bottom of frame
        if det.cls == "person" and det.b >= 0.92:
            est_dist = max(0.8, 1.35 * (1.0 - min(0.85, det.r - det.l)))
            bearing = math.atan2(-xn, 1.0)
            c, s = math.cos(rth), math.sin(rth)
            wx = rx + est_dist * (c * math.cos(bearing) - s * math.sin(bearing))
            wy = ry + est_dist * (s * math.cos(bearing) + c * math.sin(bearing))
            return (wx, wy, est_dist, bearing)
        return None

    dz = max(0.05, cam_z_m - target_z_m)
    scale = dz / ray_down
    cx = scale * ray_fwd
    cy = -scale * xn
    dist = math.hypot(cx, cy)
    if dist > 25.0:
        return None
    bearing = math.atan2(cy, cx)
    c, s = math.cos(rth), math.sin(rth)
    wx = rx + c * cx - s * cy
    wy = ry + s * cx + c * cy
    return (wx, wy, dist, bearing)


def evaluate_frame_with_brain(
    dets: List[Detection],
    tilt_down_deg: float = 16.0,
) -> Dict[str, Any]:
    """Project detections and feed them into the REAL compiled `libballboy.so` C++17 brain."""
    with core_sim.BallBoyCoreLib() as brain:
        rx, ry, rth = float(brain.cfg.park_x), float(brain.cfg.park_y), float(brain.cfg.park_th)
        ball_obs: List[core_sim.BallObs] = []
        player_obs: List[core_sim.PlayerObs] = []

        for d in dets:
            if d.cls == "tennisBall":
                proj = project_ground_pose(d, rx, ry, rth, tilt_down_deg=tilt_down_deg, target_z_m=0.0)
                if proj is not None:
                    d.wx, d.wy, d.dist_m, d.bearing_rad = proj
                    ball_obs.append(core_sim.BallObs(wx=d.wx, wy=d.wy, range_m=d.dist_m))
            elif d.cls == "person":
                proj = project_ground_pose(d, rx, ry, rth, tilt_down_deg=tilt_down_deg, target_z_m=0.0)
                if proj is not None:
                    d.wx, d.wy, d.dist_m, d.bearing_rad = proj
                    # If person spans >55% of image height or touches bottom edge, clamp to close range
                    if (d.b - d.t) >= 0.65 and d.b >= 0.90:
                        d.dist_m = min(d.dist_m, 1.45)
                    player_obs.append(
                        core_sim.PlayerObs(
                            wx=d.wx,
                            wy=d.wy,
                            bearing_rad=d.bearing_rad,
                            dist_m=d.dist_m,
                            facing_robot=1,
                            in_own_court=1 if d.dist_m > 2.2 else 0,
                        )
                    )

        # Feed static frame for 1.8 s (27 steps @ 15 Hz) so settled net balls pass dwell timer, then press CLEAR
        dt = 1.0 / 15.0
        last_out = core_sim.BallBoyOutput()
        for step in range(30):
            cmd = core_sim.REMOTE_CLEAR_OR_CANCEL if step == 27 else core_sim.REMOTE_NONE
            last_out = brain.step(
                t=step * dt,
                dt=dt,
                dv=0.0,
                dth=0.0,
                ball_count=0,
                remote_cmd=cmd,
                balls=ball_obs,
                players=player_obs,
            )

        nearest_person = min((p.dist_m for p in player_obs), default=None)
        if nearest_person is not None and nearest_person < 2.0:
            verdict = f"SAFETY_HOLD (person @ {nearest_person:.1f}m)"
        elif last_out.phase == core_sim.PHASE_DART_OUT:
            verdict = f"DART_TO_BALL (v={last_out.v_cmd:.1f}m/s)"
        else:
            verdict = f"PARKED_WAIT ({len(ball_obs)} balls, {len(player_obs)} persons)"

        return {
            "verdict": verdict,
            "brain_phase": int(last_out.phase),
            "v_cmd": round(float(last_out.v_cmd), 2),
            "w_cmd": round(float(last_out.w_cmd), 2),
            "n_balls_projected": len(ball_obs),
            "n_persons_projected": len(player_obs),
            "nearest_person_m": round(nearest_person, 2) if nearest_person is not None else None,
            "ball_ranges_m": [round(b.range_m, 2) for b in ball_obs],
        }


def annotate_image(
    img: Image.Image,
    accepted: List[Detection],
    rejected: List[Detection],
    brain_res: Dict[str, Any],
    title: str,
) -> Image.Image:
    out = img.copy().convert("RGB")
    w, h = out.size
    draw = ImageDraw.Draw(out)

    # Top dark HUD bar
    bar_h = max(36, int(h * 0.065))
    draw.rectangle([(0, 0), (w, bar_h)], fill=(12, 16, 22))
    hud = (
        f"{title}  |  BRAIN: {brain_res['verdict']}  |  "
        f"balls={sum(1 for d in accepted if d.cls == 'tennisBall')}  "
        f"persons={sum(1 for d in accepted if d.cls == 'person')}  "
        f"bags/benches={sum(1 for d in accepted if d.cls == 'ballBasket')}  "
        f"rej_yellow={len(rejected)}"
    )
    draw.text((12, max(8, bar_h // 4)), hud, fill=(204, 255, 0))

    # Draw rejected yellow blobs in magenta first
    for d in rejected:
        x0, y0, x1, y1 = int(d.l * w), int(d.t * h), int(d.r * w), int(d.b * h)
        draw.rectangle([(x0, y0), (x1, y1)], outline=(220, 70, 220), width=2)
        draw.text((x0 + 2, max(bar_h + 2, y0 - 14)), f"REJ:{d.rejected_reason}", fill=(255, 130, 255))

    # Draw accepted detections
    colors = {
        "person": (255, 60, 60),
        "ballBasket": (0, 210, 255),
        "tennisBall": (120, 255, 40),
    }
    for d in accepted:
        x0, y0, x1, y1 = int(d.l * w), int(d.t * h), int(d.r * w), int(d.b * h)
        col = (255, 220, 0) if (d.cls == "tennisBall" and d.source == "ycbcr") else colors.get(d.cls, (255, 255, 255))
        draw.rectangle([(x0, y0), (x1, y1)], outline=col, width=3)
        dist_txt = f" {d.dist_m:.1f}m" if d.dist_m is not None else ""
        tag = f"{d.source}:{d.label or d.cls} {d.conf:.2f}{dist_txt}"
        draw.text((x0 + 3, max(bar_h + 2, y0 - 14)), tag, fill=col)

    return out


def extract_video_frames(video_path: pathlib.Path, out_dir: pathlib.Path, fps: float = 5.0, max_frames: int = 120) -> List[pathlib.Path]:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg is required to decode .mp4/.mov video files (install with `sudo apt-get install ffmpeg`).")
    out_dir.mkdir(parents=True, exist_ok=True)
    cmd = [
        ffmpeg, "-y", "-i", str(video_path),
        "-vf", f"fps={fps}",
        "-frames:v", str(max_frames),
        str(out_dir / "frame_%04d.jpg"),
    ]
    subprocess.run(cmd, check=True, capture_output=True, text=True)
    return sorted(out_dir.glob("frame_*.jpg"))


def collect_inputs(paths: List[str], tmp_dir: pathlib.Path, fps: float, max_frames: int) -> List[pathlib.Path]:
    imgs: List[pathlib.Path] = []
    for raw in paths:
        p = pathlib.Path(raw)
        if p.is_dir():
            for ext in ("*.jpg", "*.jpeg", "*.png", "*.webp"):
                imgs.extend(sorted(p.glob(ext)))
        elif p.suffix.lower() in (".mp4", ".mov", ".m4v", ".mkv"):
            imgs.extend(extract_video_frames(p, tmp_dir / p.stem, fps=fps, max_frames=max_frames))
        elif p.exists():
            imgs.append(p)
        else:
            raise FileNotFoundError(f"Input not found: {p}")
    return imgs


def main() -> int:
    parser = argparse.ArgumentParser(description="Run real YOLOX-Tiny + YCbCr + C++ BallBoyBrain replay on court images or video.")
    parser.add_argument("inputs", nargs="+", help="Image files, folders, or .mp4/.mov iPhone videos")
    parser.add_argument("--model", type=pathlib.Path, default=DEFAULT_MODEL_CACHE, help="Path to yolox_tiny.onnx")
    parser.add_argument("--out-dir", type=pathlib.Path, required=True, help="Directory for annotated proof frames & report.json")
    parser.add_argument("--preset", choices=("sun", "normal", "shade"), default="normal")
    parser.add_argument("--tilt-deg", type=float, default=16.0, help="Camera pitch down angle in degrees")
    parser.add_argument("--fps", type=float, default=5.0, help="Frame sampling FPS for video inputs")
    parser.add_argument("--max-frames", type=int, default=120, help="Max video frames to evaluate")
    args = parser.parse_args()

    detector = HybridVisionDetector(model_path=args.model, yellow_preset=args.preset)
    args.out_dir.mkdir(parents=True, exist_ok=True)
    report: List[Dict[str, Any]] = []

    with tempfile.TemporaryDirectory() as td:
        frames = collect_inputs(args.inputs, pathlib.Path(td), fps=args.fps, max_frames=args.max_frames)
        for img_path in frames:
            im = Image.open(img_path).convert("RGB")
            accepted, rejected = detector.detect(im, tilt_down_deg=args.tilt_deg)
            brain_res = evaluate_frame_with_brain(accepted, tilt_down_deg=args.tilt_deg)
            ann = annotate_image(im, accepted, rejected, brain_res, img_path.stem)
            out_img = args.out_dir / f"eval_{img_path.stem}.jpg"
            ann.save(out_img, quality=90)

            entry = {
                "file": img_path.name,
                "annotated": str(out_img),
                "brain": brain_res,
                "accepted": [dataclasses.asdict(d) for d in accepted],
                "rejected": [dataclasses.asdict(d) for d in rejected],
            }
            report.append(entry)
            n_yolox_b = sum(1 for d in accepted if d.cls == "tennisBall" and d.source == "yolox")
            n_ycbcr_b = sum(1 for d in accepted if d.cls == "tennisBall" and d.source == "ycbcr")
            n_person = sum(1 for d in accepted if d.cls == "person")
            n_keepout = sum(1 for d in accepted if d.cls == "ballBasket")
            print(
                f"[{img_path.name}] -> {brain_res['verdict']} | "
                f"yolox_ball={n_yolox_b} ycbcr_ball={n_ycbcr_b} person={n_person} "
                f"keepout={n_keepout} rej_yellow={len(rejected)}"
            )

    (args.out_dir / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"Saved {len(report)} annotated proof frames + report.json -> {args.out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
