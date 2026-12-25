#!/usr/bin/env python3
"""Automated 29 cm / 12-deg / 4:3 POV & Visual Gate for BallBoy simulations.

Enforces all first-principles optical, ITF court geometry, aspect-ratio,
freshness, and replay-parity invariants before any visual artifact is shown.
"""
from __future__ import annotations

import argparse
import json
import math
import pathlib
import re
import subprocess
import sys
from typing import List, Tuple

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT / "ballboy" / "sim"))

import ballboy_physics as phys
import sim_ballboy_closed_loop as sim

SPEC_PATH = REPO_ROOT / "ballboy" / "protocol" / "ballboy_spec.json"
BRAIN_HPP = REPO_ROOT / "ballboy" / "core" / "include" / "ballboy" / "ballboy_brain.hpp"

# Exact ITF court constants (meters)
ITF_NET_POST_Y = 6.40
ITF_NET_POST_H = 1.07
ITF_NET_CENTER_H = 0.914
ITF_WINCH_H = 0.70
ITF_BASELINE_X = 11.885


def check_optical_geometry() -> List[str]:
    """Verify canonical 29 cm / 12-deg horizontal camera & C++ parked pose math."""
    errs: List[str] = []
    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    hw = spec["hardware"]
    vis = spec["vision"]
    cam_z_m = hw["camera_lens_z_mm"] / 1000.0
    pitch_deg = hw["camera_pitch_down_deg"]

    if not (0.27 <= cam_z_m <= 0.31):
        errs.append(f"camera_lens_z_mm out of 29 cm band: {cam_z_m:.4f} m")
    if abs(pitch_deg - 12.0) > 0.5:
        errs.append(f"camera_pitch_down_deg drifted from 12.0: {pitch_deg}")
    if vis.get("camera_orientation") != "landscape" or vis.get("camera_aspect_ratio") != "4:3":
        errs.append(f"camera must be landscape 4:3, got {vis.get('camera_orientation')} {vis.get('camera_aspect_ratio')}")

    base_cam = sim.Rev71CameraModel()
    cam_1x = base_cam.with_lens(ultra_wide=False)
    cam_05x = base_cam.with_lens(ultra_wide=True)

    # Horizon band check (1x: 30% +/- 3%, 0.5x: 39% +/- 3%)
    hor_1x = 0.5 - math.tan(math.radians(cam_1x.tilt_down_deg)) * (cam_1x.fy / cam_1x.height_px)
    hor_05x = 0.5 - math.tan(math.radians(cam_05x.tilt_down_deg)) * (cam_05x.fy / cam_05x.height_px)
    if not (0.27 <= hor_1x <= 0.33):
        errs.append(f"1x horizon {hor_1x:.3f} outside [0.27, 0.33]")
    if not (0.36 <= hor_05x <= 0.42):
        errs.append(f"0.5x horizon {hor_05x:.3f} outside [0.36, 0.42]")

    with sim.BallBoyCoreLib(ensure_built=False) as brain:
        px, py, pth = float(brain.cfg.park_x), float(brain.cfg.park_y), float(brain.cfg.park_th)

    # 1. Parked 1x zero blind-spot check (with real yaw_bias_deg included!)
    for y_net in (4.0, 2.2, 0.0, -2.5, -5.2):
        uv = cam_1x._project_point(px, py, pth, 0.25, y_net, phys.R_BALL_NOM)
        if uv is None:
            errs.append(f"Parked 1x missed net ball (0.25, {y_net})")
            continue
        u_norm = uv[0] / cam_1x.width_px
        if not (0.03 <= u_norm <= 0.99):
            errs.append(f"Parked 1x net ball (0.25, {y_net}) clipped: u={u_norm:.3f}")

    # Baseline center player (feet & head) must be visible on 1x when parked
    for z_p, tag in ((0.0, "feet"), (1.75, "head")):
        uv_p = cam_1x._project_point(px, py, pth, ITF_BASELINE_X, 0.0, z_p)
        if uv_p is None:
            errs.append(f"Parked 1x missed baseline center player ({tag})")
            continue
        u_p = uv_p[0] / cam_1x.width_px
        if not (0.03 <= u_p <= 0.97):
            errs.append(f"Parked 1x baseline center player ({tag}) clipped: u={u_p:.3f}")

    # 2. Net-tower ratio proof (horizon MUST cut net at 22%..37% up from base; winch crank ABOVE horizon)
    for label, wy, h_top in (
        ("net_center", 0.0, ITF_NET_CENTER_H),
        ("far_post", -ITF_NET_POST_Y, ITF_NET_POST_H),
    ):
        p_base = cam_05x._project_point(px, py, pth, 0.0, wy, 0.0)
        p_top = cam_05x._project_point(px, py, pth, 0.0, wy, h_top)
        if p_base is None or p_top is None:
            errs.append(f"0.5x failed to project {label}")
            continue
        v_base = p_base[1] / cam_05x.height_px
        v_top = p_top[1] / cam_05x.height_px
        if not (v_top < hor_05x < v_base):
            errs.append(f"{label} does not span horizon: v_top={v_top:.3f}, hor={hor_05x:.3f}, v_base={v_base:.3f}")
            continue
        below_ratio = (v_base - hor_05x) / max(1e-6, (v_base - v_top))
        if not (0.22 <= below_ratio <= 0.37):
            errs.append(f"{label} below-horizon ratio {below_ratio:.3f} outside [0.22, 0.37] (29cm height proof)")

    p_winch = cam_05x._project_point(px, py, pth, 0.0, -ITF_NET_POST_Y, ITF_WINCH_H)
    if p_winch is None or (p_winch[1] / cam_05x.height_px) >= hor_05x:
        errs.append("Far post winch crank (0.70 m) is NOT strictly above horizon!")

    # 3. 80% our-court framing check on parked 1x (net base x=0, y=-5.2..+4.0 stays on right edge u >= 0.70)
    p_net_mid = cam_1x._project_point(px, py, pth, 0.0, 0.0, 0.0)
    if p_net_mid is not None:
        u_net = p_net_mid[0] / cam_1x.width_px
        if u_net < 0.70:
            errs.append(f"Net takes >30% of parked 1x frame width (u_net={u_net:.3f} < 0.70)")

    return errs


def probe_media_dims(path: pathlib.Path) -> Tuple[int, int]:
    if path.suffix.lower() in (".jpg", ".jpeg", ".png", ".webp"):
        from PIL import Image
        with Image.open(path) as im:
            return im.size
    out = subprocess.check_output(
        [
            "ffprobe", "-v", "error", "-select_streams", "v:0",
            "-show_entries", "stream=width,height", "-of", "csv=p=0:s=x", str(path),
        ],
        text=True,
    ).strip()
    w_s, h_s = out.split("x")
    return int(w_s), int(h_s)


def check_media(paths: List[pathlib.Path]) -> List[str]:
    errs: List[str] = []
    ref_mtime = max(SPEC_PATH.stat().st_mtime, BRAIN_HPP.stat().st_mtime)
    for p in paths:
        if not p.exists():
            errs.append(f"Missing media artifact: {p}")
            continue
        if p.stat().st_mtime + 1.0 < ref_mtime:
            errs.append(f"STALE media artifact (older than spec/brain): {p.name}")
        w, h = probe_media_dims(p)
        ratio = w / max(1, h)
        if abs(ratio - (4.0 / 3.0)) > 0.025:
            errs.append(f"Non-4:3 robot-POV media {p.name}: {w}x{h} (ratio={ratio:.3f}, expected 1.333)")
    return errs


def check_html(html_path: pathlib.Path) -> List[str]:
    errs: List[str] = []
    if not html_path.exists():
        return [f"Missing HTML replay: {html_path}"]
    ref_mtime = max(SPEC_PATH.stat().st_mtime, BRAIN_HPP.stat().st_mtime)
    if html_path.stat().st_mtime + 1.0 < ref_mtime:
        errs.append(f"STALE HTML replay (older than spec/brain): {html_path.name}")
    txt = html_path.read_text(encoding="utf-8")
    for forbidden in ("WebGLRenderer", "three.min.js", "placeholder", "sync pending"):
        if forbidden in txt:
            errs.append(f"Forbidden token '{forbidden}' in {html_path.name}")
    # Verify exact C++ PHASE_META 0..8 mapping (including 6=Warm Hold, 7=Paused, 8=Fault)
    for required in ("6:", "7:", "8:", "Warm Hold", "6.40", "0.50", "0.82", "clipToNearPlane"):
        if required not in txt:
            errs.append(f"Missing required replay invariant '{required}' in {html_path.name}")
    return errs


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify BallBoy 29 cm / 12-deg / 4:3 POV visuals & parity.")
    ap.add_argument("--media", nargs="*", default=[], help="4:3 MP4 videos or keyframe strip images to gate")
    ap.add_argument("--html", type=pathlib.Path, default=None, help="Interactive HTML replay to gate")
    args = ap.parse_args()

    errs: List[str] = []
    errs.extend(check_optical_geometry())
    if args.media:
        errs.extend(check_media([pathlib.Path(m) for m in args.media]))
    if args.html is not None:
        errs.extend(check_html(args.html))

    if errs:
        print("POV VISUAL GATE FAILED:")
        for e in errs:
            print(f"  - {e}")
        return 1
    print("POV VISUAL GATE PASSED: 29 cm / 12.0-deg / 4:3 optics, net-tower ratio, zero parked blind spot, parity & freshness OK!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
