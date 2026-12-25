#!/usr/bin/env python3
"""Render mathematically exact 29 cm / 12-deg / 4:3 moving-POV MP4 simulations
driven directly by the compiled C++17 BallBoyBrain + Rev71CameraModel.

Zero AI-hallucinated court plates: every pixel of court, net, winch crank,
player, and ball is projected through the exact Rev71CameraModel pinhole math
with 3D near-plane clipping (z_cam >= 0.12 m).
"""
from __future__ import annotations

import argparse
import json
import math
import pathlib
import random
import shutil
import subprocess
import sys
import tempfile
from typing import Any, Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT / "ballboy" / "sim"))

import ballboy_physics as phys
import sim_ballboy_closed_loop as sim

PHASE_LABELS = {
    0: ("PARKED & WATCHING", (59, 130, 246)),
    1: ("DARTING TO BALL", (6, 182, 212)),
    2: ("SCOOPING BALL", (16, 185, 129)),
    3: ("RETURNING TO POST", (245, 158, 11)),
    4: ("AIMING AT PLAYER", (139, 92, 246)),
    5: ("SPINUP & TOSS", (236, 72, 153)),
    6: ("WARM HOLD", (236, 72, 153)),
    7: ("PAUSED", (100, 116, 139)),
    8: ("SAFETY STOP", (239, 68, 68)),
}


def world_to_cam(
    cam: sim.Rev71CameraModel,
    rx: float,
    ry: float,
    rth: float,
    wx: float,
    wy: float,
    wz: float,
    pitch_delta_deg: float = 0.0,
) -> Tuple[float, float, float]:
    """Transform world (wx, wy, wz) -> camera (x_cam, y_cam, z_cam) matching Rev71CameraModel."""
    dx = wx - rx
    dy = wy - ry
    c, s = math.cos(rth), math.sin(rth)
    lx = c * dx + s * dy
    ly = -s * dx + c * dy
    cx = lx - cam.cam_x_m
    cy = ly - cam.cam_y_m
    yb = math.radians(cam.yaw_bias_deg)
    cy_b, sy_b = math.cos(yb), math.sin(yb)
    cx_r = cy_b * cx + sy_b * cy
    cy_r = -sy_b * cx + cy_b * cy
    dz = cam.cam_z_m - wz
    pitch = math.radians(cam.tilt_down_deg + pitch_delta_deg)
    cp, sp = math.cos(pitch), math.sin(pitch)
    z_cam = cx_r * cp + dz * sp
    y_cam = -cx_r * sp + dz * cp
    x_cam = -cy_r
    return (x_cam, y_cam, z_cam)


def cam_to_px(
    cam: sim.Rev71CameraModel, pt: Tuple[float, float, float], w: int, h: int
) -> Tuple[float, float]:
    sx = w / cam.width_px
    sy = h / cam.height_px
    u = (cam.width_px * 0.5 + cam.fx * (pt[0] / pt[2])) * sx
    v = (cam.height_px * 0.5 + cam.fy * (pt[1] / pt[2])) * sy
    return (u, v)


def clip_poly_near(pts: List[Tuple[float, float, float]], z_near: float = 0.12) -> List[Tuple[float, float, float]]:
    """Sutherland-Hodgman 3D polygon clip against z_cam >= z_near."""
    if not pts:
        return []
    out: List[Tuple[float, float, float]] = []
    n = len(pts)
    for i in range(n):
        a = pts[i]
        b = pts[(i + 1) % n]
        a_in = a[2] >= z_near
        b_in = b[2] >= z_near
        if a_in and b_in:
            out.append(b)
        elif a_in and not b_in:
            t = (z_near - a[2]) / (b[2] - a[2])
            out.append((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]), z_near))
        elif not a_in and b_in:
            t = (z_near - a[2]) / (b[2] - a[2])
            out.append((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]), z_near))
            out.append(b)
    return out


def clip_seg_near(
    a: Tuple[float, float, float], b: Tuple[float, float, float], z_near: float = 0.12
) -> Optional[Tuple[Tuple[float, float, float], Tuple[float, float, float]]]:
    a_in = a[2] >= z_near
    b_in = b[2] >= z_near
    if a_in and b_in:
        return (a, b)
    if not a_in and not b_in:
        return None
    t = (z_near - a[2]) / (b[2] - a[2])
    m = (a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]), z_near)
    return (a, m) if a_in else (m, b)


def net_z_at_y(y: float) -> float:
    """ITF net height: 1.07 m at Y=±6.40 m posts, sagging to 0.914 m at center Y=0."""
    u = min(1.0, abs(y) / 6.40)
    return 0.914 + (1.070 - 0.914) * (u * u)


def render_pov_frame(
    cam: sim.Rev71CameraModel,
    frame_data: List[Any],
    toss_arcs: List[Dict[str, Any]],
    w: int = 960,
    h: int = 720,
    pitch_delta_deg: float = 0.0,
) -> Image.Image:
    (
        t, rx, ry, rth, v_act, phase, is_wide, tilt_up,
        intake_on, b_count, rpm, balls, cam_balls, players, _toss_ev
    ) = frame_data

    # Exact horizon Y in pixels
    pitch_rad = math.radians(cam.tilt_down_deg + pitch_delta_deg)
    hor_norm = 0.5 - math.tan(pitch_rad) * (cam.fy / cam.height_px)
    hor_y = int(round(hor_norm * h))

    # Build fast sky + distant ground base array
    arr = np.zeros((h, w, 3), dtype=np.uint8)
    ys = np.arange(h, dtype=np.float32)
    sky_mask = ys < max(1, hor_y)
    if np.any(sky_mask):
        u_s = ys[sky_mask] / max(1, hor_y)
        arr[sky_mask, :, 0] = (92 + 98 * u_s)[:, None].astype(np.uint8)
        arr[sky_mask, :, 1] = (146 + 70 * u_s)[:, None].astype(np.uint8)
        arr[sky_mask, :, 2] = (206 + 38 * u_s)[:, None].astype(np.uint8)
    if hor_y < h:
        arr[max(0, hor_y):, :, :] = (46, 86, 62)  # outer surround base

    img = Image.fromarray(arr, mode="RGB")
    draw = ImageDraw.Draw(img, "RGBA")

    def proj_poly(world_pts: List[Tuple[float, float, float]]) -> Optional[List[Tuple[float, float]]]:
        cpts = [world_to_cam(cam, rx, ry, rth, wx, wy, wz, pitch_delta_deg) for wx, wy, wz in world_pts]
        clipped = clip_poly_near(cpts, 0.12)
        if len(clipped) < 3:
            return None
        return [cam_to_px(cam, p, w, h) for p in clipped]

    def draw_seg(
        p1: Tuple[float, float, float],
        p2: Tuple[float, float, float],
        color: Tuple[int, ...],
        width: int = 2,
    ) -> None:
        a = world_to_cam(cam, rx, ry, rth, *p1, pitch_delta_deg)
        b = world_to_cam(cam, rx, ry, rth, *p2, pitch_delta_deg)
        seg = clip_seg_near(a, b, 0.12)
        if seg is None:
            return
        pa = cam_to_px(cam, seg[0], w, h)
        pb = cam_to_px(cam, seg[1], w, h)
        draw.line([pa, pb], fill=color, width=width)

    # 1. Green outer hard-court apron + US-Open blue playing surface (both halves!)
    apron = proj_poly([(-15.5, -9.2, 0.0), (15.5, -9.2, 0.0), (15.5, 9.2, 0.0), (-15.5, 9.2, 0.0)])
    if apron:
        draw.polygon(apron, fill=(58, 114, 79, 255))

    blue_court = proj_poly([(-11.885, -5.485, 0.0), (11.885, -5.485, 0.0), (11.885, 5.485, 0.0), (-11.885, 5.485, 0.0)])
    if blue_court:
        draw.polygon(blue_court, fill=(38, 92, 146, 255))

    # 2. Perimeter dark-green stadium windscreen fence (Z=0..2.8 m)
    fence_walls = [
        ((15.5, -9.2, 0.0), (15.5, 9.2, 0.0), (15.5, 9.2, 2.8), (15.5, -9.2, 2.8)),
        ((-15.5, -9.2, 0.0), (15.5, -9.2, 0.0), (15.5, -9.2, 2.8), (-15.5, -9.2, 2.8)),
        ((-15.5, 9.2, 0.0), (15.5, 9.2, 0.0), (15.5, 9.2, 2.8), (-15.5, 9.2, 2.8)),
        ((-15.5, -9.2, 0.0), (-15.5, 9.2, 0.0), (-15.5, 9.2, 2.8), (-15.5, -9.2, 2.8)),
    ]
    for fw in fence_walls:
        poly = proj_poly(list(fw))
        if poly:
            draw.polygon(poly, fill=(24, 58, 42, 240), outline=(45, 84, 62, 255))

    # 3. Crisp white ITF court lines (both our court & far court!)
    line_col = (242, 246, 250, 245)
    for y_l in (-5.485, 5.485, -4.115, 4.115):
        draw_seg((-11.885, y_l, 0.002), (11.885, y_l, 0.002), line_col, 3)
    for x_l in (-11.885, 11.885):
        draw_seg((x_l, -5.485, 0.002), (x_l, 5.485, 0.002), line_col, 3)
    for x_s in (-6.40, 6.40):
        draw_seg((x_s, -4.115, 0.002), (x_s, 4.115, 0.002), line_col, 3)
    draw_seg((-6.40, 0.0, 0.002), (6.40, 0.0, 0.002), line_col, 3)
    # Center baseline ticks
    draw_seg((11.885, 0.0, 0.002), (11.685, 0.0, 0.002), line_col, 3)
    draw_seg((-11.885, 0.0, 0.002), (-11.685, 0.0, 0.002), line_col, 3)

    # 4. Full 3D Tennis Net (posts @ ±6.40 m, winch @ 0.70 m, semi-transparent mesh, white top tape, center strap)
    n_mesh = 26
    ys_net = [(-6.40 + 12.80 * i / n_mesh) for i in range(n_mesh + 1)]
    # Translucent dark net body polygon
    top_pts = [(0.0, yv, net_z_at_y(yv)) for yv in ys_net]
    bot_pts = [(0.0, yv, 0.02) for yv in reversed(ys_net)]
    net_poly = proj_poly(top_pts + bot_pts)
    if net_poly:
        draw.polygon(net_poly, fill=(18, 22, 28, 128))
    # Vertical net mesh cords
    for yv in ys_net:
        draw_seg((0.0, yv, 0.02), (0.0, yv, net_z_at_y(yv)), (25, 30, 36, 175), 1)
    # Horizontal net mesh cords
    for f_z in (0.15, 0.30, 0.45, 0.60, 0.75, 0.88):
        for i in range(n_mesh):
            y1, y2 = ys_net[i], ys_net[i + 1]
            draw_seg((0.0, y1, f_z * net_z_at_y(y1)), (0.0, y2, f_z * net_z_at_y(y2)), (25, 30, 36, 165), 1)
    # Bottom black tape + white center strap + thick white top tape
    draw_seg((0.0, -6.40, 0.02), (0.0, 6.40, 0.02), (15, 18, 22, 235), 3)
    draw_seg((0.0, 0.0, 0.0), (0.0, 0.0, 0.914), (245, 248, 250, 245), 4)
    for i in range(n_mesh):
        y1, y2 = ys_net[i], ys_net[i + 1]
        draw_seg((0.0, y1, net_z_at_y(y1)), (0.0, y2, net_z_at_y(y2)), (250, 252, 255, 255), 5)

    # Dark-green ITF net posts @ Y = ±6.40 m + silver winch crank @ Z = 0.70 m (ABOVE horizon!)
    for yp in (-6.40, 6.40):
        draw_seg((0.0, yp, 0.0), (0.0, yp, 1.07), (26, 78, 48, 255), 10)
        draw_seg((0.0, yp, 0.0), (0.0, yp, 1.07), (52, 118, 76, 255), 4)
        # Winch drum & handle at Z = 0.70 m
        s_dir = -1.0 if yp < 0 else 1.0
        draw_seg((0.0, yp, 0.70), (0.0, yp + s_dir * 0.14, 0.70), (200, 210, 220, 255), 5)
        draw_seg((0.0, yp + s_dir * 0.14, 0.70), (0.0, yp + s_dir * 0.14, 0.79), (225, 232, 240, 255), 3)

    # 5. 3D Tennis Balls (true balls + live toss arc) + C++ tracker detection boxes (drawn before close bystanders!)
    draw_balls: List[Tuple[float, float, float, bool]] = []
    for b in balls:
        if b[2] == 0:
            draw_balls.append((b[0], b[1], phys.R_BALL_NOM, False))
    for arc in toss_arcs:
        dt_a = t - arc["t0"]
        if 0.0 <= dt_a <= arc["dur"]:
            p = dt_a / arc["dur"]
            bx = arc["x0"] + arc["dist"] * p * math.cos(arc["th"])
            by = arc["y0"] + arc["dist"] * p * math.sin(arc["th"])
            bz = max(phys.R_BALL_NOM, 0.25 + 2.1 * math.sin(math.pi * p))
            draw_balls.append((bx, by, bz, True))

    proj_draw = []
    for bwx, bwy, bwz, is_toss in draw_balls:
        cp = world_to_cam(cam, rx, ry, rth, bwx, bwy, bwz, pitch_delta_deg)
        if cp[2] < 0.15:
            continue
        proj_draw.append((cp[2], bwx, bwy, bwz, is_toss, cp))
    proj_draw.sort(reverse=True, key=lambda x: x[0])

    for zc, bwx, bwy, bwz, is_toss, cp in proj_draw:
        px_b = cam_to_px(cam, cp, w, h)
        rad = max(3.5, (cam.fx * phys.R_BALL_NOM / zc) * (w / cam.width_px))
        cs = world_to_cam(cam, rx, ry, rth, bwx, bwy, 0.002, pitch_delta_deg)
        if cs[2] > 0.15:
            ps = cam_to_px(cam, cs, w, h)
            draw.ellipse([ps[0] - rad * 1.1, ps[1] - rad * 0.4, ps[0] + rad * 1.1, ps[1] + rad * 0.4], fill=(10, 18, 26, 135))
        draw.ellipse([px_b[0] - rad, px_b[1] - rad, px_b[0] + rad, px_b[1] + rad], fill=(216, 245, 42, 255), outline=(92, 112, 20, 255))
        draw.ellipse([px_b[0] - rad * 0.45, px_b[1] - rad * 0.55, px_b[0] + rad * 0.1, px_b[1] - rad * 0.05], fill=(246, 255, 165, 190))

    in_blind_spot = False
    for cb in cam_balls:
        if cb[5] == 1:
            in_blind_spot = True
            continue
        u_n, v_n, r_n, mwx, mwy, _ = cb
        bx, by = u_n * w, v_n * h
        br = max(9.0, r_n * w + 5.0)
        draw.rectangle([bx - br, by - br, bx + br, by + br], outline=(34, 211, 238, 255), width=2)
        dist_m = math.hypot(mwx - rx, mwy - ry)
        draw.text((bx + br + 4, by - 7), f"BALL {dist_m:.1f}m", fill=(34, 211, 238, 255))

    # 6. Standing Players / Bystanders (exact Z=0 feet -> Z=1.75 m head; drawn after far balls for clean near occlusion!)
    for p in players:
        pwx, pwy, in_court, seen, _, _ = p
        c_feet = world_to_cam(cam, rx, ry, rth, pwx, pwy, 0.0, pitch_delta_deg)
        c_head = world_to_cam(cam, rx, ry, rth, pwx, pwy, 1.75, pitch_delta_deg)
        if c_feet[2] < 0.25 or c_head[2] < 0.25:
            continue
        pf = cam_to_px(cam, c_feet, w, h)
        ph = cam_to_px(cam, c_head, w, h)
        bh = max(14.0, pf[1] - ph[1])
        bw = bh * 0.34
        cx_p = 0.5 * (pf[0] + ph[0])
        is_bys = (in_court == 0)
        draw.ellipse([cx_p - bw * 0.55, pf[1] - bh * 0.04, cx_p + bw * 0.55, pf[1] + bh * 0.04], fill=(12, 20, 28, 120))
        shirt = (220, 56, 56, 255) if is_bys else (238, 242, 248, 255)
        shorts = (30, 41, 59, 255)
        skin = (222, 180, 146, 255)
        draw.line([(cx_p - bw * 0.18, pf[1]), (cx_p - bw * 0.12, ph[1] + bh * 0.54)], fill=skin, width=max(2, int(bw * 0.16)))
        draw.line([(cx_p + bw * 0.18, pf[1]), (cx_p + bw * 0.12, ph[1] + bh * 0.54)], fill=skin, width=max(2, int(bw * 0.16)))
        draw.rectangle([cx_p - bw * 0.34, ph[1] + bh * 0.45, cx_p + bw * 0.34, ph[1] + bh * 0.62], fill=shorts)
        draw.rectangle([cx_p - bw * 0.38, ph[1] + bh * 0.18, cx_p + bw * 0.38, ph[1] + bh * 0.48], fill=shirt)
        hr = max(3.0, bh * 0.085)
        draw.ellipse([cx_p - hr, ph[1], cx_p + hr, ph[1] + 2 * hr], fill=skin)
        if seen == 1:
            bcol = (239, 68, 68, 255) if is_bys else (168, 85, 247, 255)
            draw.rectangle([cx_p - bw * 0.6, max(34, ph[1] - 4), cx_p + bw * 0.6, pf[1] + 2], outline=bcol, width=2)
            lbl_y = max(38, ph[1] - 20)
            if is_bys:
                draw.rectangle([cx_p - bw * 0.6, lbl_y - 2, cx_p - bw * 0.6 + 152, lbl_y + 16], fill=(220, 38, 38, 235))
                draw.text((cx_p - bw * 0.6 + 6, lbl_y + 1), "STOP: BYSTANDER <2m", fill=(255, 255, 255, 255))
            else:
                draw.text((cx_p - bw * 0.6, lbl_y), "PLAYER (BASELINE)", fill=(233, 213, 255, 255))

    # 7. Exact Hardware Foreground Geometry: 0.5x flared scoop wings (v > 0.82) / +26 deg launch barrel (v > 0.50)
    if tilt_up:
        by0 = int(0.50 * h)
        draw.polygon([(int(0.28 * w), h), (int(0.36 * w), by0), (int(0.64 * w), by0), (int(0.72 * w), h)], fill=(24, 30, 42, 235), outline=(71, 85, 105, 255))
        draw.text((int(0.38 * w), by0 + 14), "BARREL TILTED +26 deg (TOSSING)", fill=(248, 250, 252, 230))
    elif is_wide:
        wy0 = int(0.82 * h)
        wing_col = (24, 36, 44, 215) if not intake_on else (16, 62, 54, 215)
        edge_col = (16, 185, 129, 255) if intake_on else (100, 116, 139, 220)
        draw.polygon([(0, h), (0, wy0 + 20), (int(0.18 * w), wy0), (int(0.28 * w), h)], fill=wing_col, outline=edge_col)
        draw.polygon([(w, h), (w, wy0 + 20), (int(0.82 * w), wy0), (int(0.72 * w), h)], fill=wing_col, outline=edge_col)

    # 8. Dashed 12-deg Horizon Reference Line + Top Telemetry HUD
    for x0 in range(0, w, 16):
        draw.line([(x0, hor_y), (min(w, x0 + 8), hor_y)], fill=(250, 204, 21, 175), width=1)
    draw.text((int(w * 0.26), max(36, hor_y - 16)), f"HORIZON ({hor_norm*100:.0f}% from top | 12.0 deg down | H=28.9 cm)", fill=(250, 204, 21, 235))

    if in_blind_spot:
        draw.rectangle([w // 2 - 220, h - 46, w // 2 + 220, h - 14], fill=(220, 38, 38, 235))
        draw.text((w // 2 - 204, h - 36), "BALL IN 23 cm NOSE BLIND SPOT - PUSHING THROUGH TO SCOOP", fill=(255, 255, 255, 255))

    p_txt, p_col = PHASE_LABELS.get(phase, ("UNKNOWN", (100, 116, 139)))
    draw.rectangle([0, 0, w, 32], fill=(10, 15, 26, 220))
    active_hz = 15 if phase in (1, 2, 3, 4, 5, 6) else 3
    lens_str = f"0.5x (106 deg | {active_hz} Hz)" if is_wide else f"1x (70 deg | {active_hz} Hz)"
    draw.rectangle([8, 6, 188, 26], fill=(*p_col, 255))
    draw.text((16, 10), p_txt, fill=(255, 255, 255, 255))
    hud_r = f"t={t:4.1f}s | {lens_str} | v={v_act:.1f} m/s | Balls {b_count}/3 | 4:3 Calibrated 3D POV Sim"
    draw.text((200, 10), hud_r, fill=(226, 232, 240, 255))

    return img


def export_all_traces() -> List[Dict[str, Any]]:
    """Run all 4 real closed-loop scenarios through the compiled C++17 brain."""
    def record_scenario(key, label, subtitle, balls, players, remote_schedule, duration_s, bystander_fn=None, seed=7):
        dt = 1.0 / 15.0
        rng = random.Random(seed)
        base_cam = sim.Rev71CameraModel()
        v_batt = phys.BATT_V_NOM
        limits = phys.drivetrain_limits(v_batt=v_batt, mu_tire=phys.MU_TIRE_DRY)
        v_cap = limits["v_governed_max_mps"]
        a_brake = limits["a_brake_safe_mps2"]
        balls = [sim.WorldBall(b.wx, b.wy, b.vx, b.vy, b.captured) for b in balls]
        players = [sim.WorldPlayer(p.wx, p.wy, p.facing_robot, p.in_own_court) for p in players]

        frames = []
        toss_arcs = []
        with sim.BallBoyCoreLib() as brain:
            rx, ry, rth = float(brain.cfg.park_x), float(brain.cfg.park_y), float(brain.cfg.park_th)
            v_act, w_act, rpm_act = 0.0, 0.0, 0.0
            ball_count = 0
            last_feed_seq_ack = 0
            pending_feed_seq = 0
            spinup_timer = 0.0
            last_out = sim.BallBoyOutput()
            delayed_balls: List[sim.BallObs] = []
            delayed_players: List[sim.PlayerObs] = []
            run_pitch_bias = rng.uniform(-base_cam.static_pitch_bias_deg, base_cam.static_pitch_bias_deg)
            caught_count = 0
            tossed_count = 0
            aborted_bystander = False

            for step_idx in range(int(round(duration_s / dt))):
                t = step_idx * dt
                for b in balls:
                    if b.captured:
                        continue
                    spd = math.hypot(b.vx, b.vy)
                    if spd > 1e-4:
                        decel = phys.MU_ROLL_COURT * phys.G * dt
                        new_spd = max(0.0, spd - decel)
                        scale = new_spd / spd
                        b.vx *= scale
                        b.vy *= scale
                        b.wx += b.vx * dt
                        b.wy += b.vy * dt
                        if b.wx < 0.035:
                            b.wx = 0.035
                            b.vx = abs(b.vx) * 0.25

                driving_phase = last_out.phase in (sim.PHASE_DART_OUT, sim.PHASE_SCOOP_NET, sim.PHASE_RETURN_PARK)
                cam = base_cam.with_lens(ultra_wide=driving_phase)
                tilted_up = bool(last_out.tilt_up)

                eff_shake = cam.pitch_shake_deg * min(1.0, 0.06 + abs(v_act) / 1.5)
                pitch_j = rng.uniform(-eff_shake, eff_shake) if eff_shake > 0 else 0.0

                cur_obs_balls = []
                cam_balls_uv = []
                for b in balls:
                    if b.captured:
                        continue
                    uv = cam._project_point(rx, ry, rth, b.wx, b.wy, phys.R_BALL_NOM, pitch_jitter_deg=run_pitch_bias + pitch_j)
                    ob = cam.observe_ball(rx, ry, rth, b.wx, b.wy, rng=rng, pitch_jitter_deg=pitch_j, tilt_up=tilted_up, static_bias_deg=run_pitch_bias)
                    blind = False
                    if ob is None:
                        c, s = math.cos(rth), math.sin(rth)
                        lx = c * (b.wx - rx) + s * (b.wy - ry)
                        ly = -s * (b.wx - rx) + c * (b.wy - ry)
                        if 0.05 <= lx <= 0.65 and abs(ly) <= 0.45:
                            blind = True
                    if ob is not None and uv is not None:
                        cur_obs_balls.append(ob)
                        u_n = round(uv[0] / cam.width_px, 3)
                        v_n = round(uv[1] / cam.height_px, 3)
                        r_n = round((cam.fx * phys.R_BALL_NOM / max(0.25, ob.range_m)) / cam.width_px, 4)
                        cam_balls_uv.append([u_n, v_n, r_n, round(ob.wx, 2), round(ob.wy, 2), 0])
                    elif blind:
                        cam_balls_uv.append([0.5, 0.94, 0.04, round(b.wx, 2), round(b.wy, 2), 1])

                cur_players = list(players)
                if bystander_fn is not None:
                    extra = bystander_fn(t, rx, ry, rth, last_out.phase)
                    if extra is not None:
                        cur_players.append(extra)

                cur_obs_players = []
                cam_players_uv = []
                for p in cur_players:
                    po = cam.observe_player(rx, ry, rth, p, rng=rng, pitch_jitter_deg=pitch_j, tilt_up=tilted_up, static_bias_deg=run_pitch_bias)
                    seen = 1 if po is not None else 0
                    if po is not None:
                        cur_obs_players.append(po)
                    uvp = cam._project_point(rx, ry, rth, p.wx, p.wy, 0.85, pitch_jitter_deg=run_pitch_bias + pitch_j)
                    u_p = round(uvp[0] / cam.width_px, 3) if (uvp and seen) else -1
                    v_p = round(uvp[1] / cam.height_px, 3) if (uvp and seen) else -1
                    cam_players_uv.append([round(p.wx, 2), round(p.wy, 2), p.in_own_court, seen, u_p, v_p])

                obs_balls = delayed_balls
                obs_players = delayed_players
                delayed_balls = cur_obs_balls
                delayed_players = cur_obs_players

                exit_confirmed = 0
                toss_event = 0
                if last_out.target_rpm > 0 and not last_out.intake_pull:
                    rpm_act = min(float(last_out.target_rpm), rpm_act + 9000.0 * dt)
                    if last_out.feed_seq != last_feed_seq_ack:
                        if pending_feed_seq != last_out.feed_seq:
                            pending_feed_seq = last_out.feed_seq
                            spinup_timer = 0.0
                        if rpm_act >= 0.92 * last_out.target_rpm:
                            spinup_timer += dt
                        if spinup_timer >= 0.72 and ball_count > 0:
                            exit_confirmed = 1
                            last_feed_seq_ack = last_out.feed_seq
                            ball_count -= 1
                            tossed_count += 1
                            spinup_timer = 0.0
                            toss_event = 1
                            traj = phys.simulate_toss_si(float(max(1800, last_out.target_rpm)), 26.0 if last_out.tilt_up else 0.0)
                            bounce_d = traj["bounce_m"] if last_out.tilt_up else traj["stop_m"]
                            toss_arcs.append({
                                "t0": round(t, 2),
                                "x0": round(rx + 0.20 * math.cos(rth), 2),
                                "y0": round(ry + 0.20 * math.sin(rth), 2),
                                "th": round(rth, 3),
                                "dist": round(bounce_d, 2),
                                "dur": 1.15,
                            })
                else:
                    rpm_act = max(0.0, rpm_act - 8000.0 * dt)
                    spinup_timer = 0.0

                cmd = remote_schedule.get(step_idx, sim.REMOTE_NONE)
                prev_phase = last_out.phase
                out = brain.step(
                    t=t, dt=dt, dv=v_act * dt, dth=w_act * dt,
                    ball_count=ball_count, remote_cmd=cmd,
                    actual_rpm=int(round(rpm_act)),
                    exit_confirmed=exit_confirmed,
                    last_feed_seq_ack=last_feed_seq_ack,
                    jam_latched=0, limp_11v1=0,
                    balls=obs_balls, players=obs_players,
                )
                last_out = out
                if prev_phase in (sim.PHASE_DART_OUT, sim.PHASE_SCOOP_NET) and out.phase == sim.PHASE_RETURN_PARK and caught_count == 0:
                    if any(p.dist_m < 2.0 for p in obs_players):
                        aborted_bystander = True

                v_des = max(-v_cap, min(v_cap, float(out.v_cmd)))
                a_fwd = phys.drive_accel_at_speed(abs(v_act), v_batt=v_batt)
                v_act = min(v_des, v_act + max(0.5, a_fwd) * dt) if v_des > v_act else max(v_des, v_act - a_brake * dt)
                w_des = max(-2.8, min(2.8, float(out.w_cmd)))
                w_act += max(-12.0 * dt, min(12.0 * dt, w_des - w_act))
                rth = sim.wrap_pi(rth + w_act * dt)
                rx += v_act * math.cos(rth) * dt
                ry += v_act * math.sin(rth) * dt

                if out.intake_pull and ball_count < brain.cfg.magazine_capacity:
                    c, s = math.cos(rth), math.sin(rth)
                    for b in balls:
                        if b.captured:
                            continue
                        lx = c * (b.wx - rx) + s * (b.wy - ry)
                        ly = -s * (b.wx - rx) + c * (b.wy - ry)
                        rel_speed = math.hypot(b.vx - v_act * c, b.vy - v_act * s)
                        if 0.14 <= lx <= 0.36 and abs(ly) <= (phys.WING_SPAN_M * 0.5) and rel_speed <= 2.2:
                            b.captured = True
                            ball_count += 1
                            caught_count += 1

                frames.append([
                    round(t, 2), round(rx, 3), round(ry, 3), round(rth, 3),
                    round(v_act, 2), int(out.phase), 1 if driving_phase else 0,
                    1 if tilted_up else 0, int(out.intake_pull), int(ball_count),
                    int(out.target_rpm),
                    [[round(b.wx, 2), round(b.wy, 2), 1 if b.captured else 0] for b in balls],
                    cam_balls_uv, cam_players_uv, toss_event,
                ])

        return {
            "key": key, "label": label, "subtitle": subtitle,
            "duration_s": round(frames[-1][0], 2),
            "caught": caught_count, "tossed": tossed_count,
            "aborted": aborted_bystander, "toss_arcs": toss_arcs,
            "frames": frames,
        }

    def dart_bystander(t, rx, ry, rth, phase):
        if phase in (sim.PHASE_DART_OUT, sim.PHASE_SCOOP_NET) and t >= 3.0:
            return sim.WorldPlayer(wx=rx + 1.30 * math.cos(rth), wy=ry + 1.30 * math.sin(rth), facing_robot=0, in_own_court=0)
        return None

    return [
        record_scenario(
            "scoop_toss", "Pickup & Toss",
            "Parked beside net post on 1x (sees full net + baseline player), switches to 0.5x to dart & scoop, returns & tosses.",
            balls=[sim.WorldBall(wx=0.42, wy=2.20)],
            players=[sim.WorldPlayer(wx=11.885, wy=0.0, facing_robot=1, in_own_court=1)],
            remote_schedule={30: sim.REMOTE_CLEAR_OR_CANCEL, 175: sim.REMOTE_BALL},
            duration_s=15.0,
        ),
        record_scenario(
            "rolling_rebound", "Rolling Net Rebound",
            "Tracks ball rebounding off net at 1.35 m/s, predicts roll stop point, intercepts on 0.5x & returns to post.",
            balls=[sim.WorldBall(wx=0.35, wy=2.40, vx=1.35, vy=0.0)],
            players=[sim.WorldPlayer(wx=11.885, wy=0.0, facing_robot=1, in_own_court=1)],
            remote_schedule={8: sim.REMOTE_CLEAR_OR_CANCEL},
            duration_s=13.5,
        ),
        record_scenario(
            "far_net", "Far Corner (-5.2m)",
            "Spots ball 11.3 m away across the net despite ±0.35° tilt bias, sprints 22 m round-trip & scoops cleanly.",
            balls=[sim.WorldBall(wx=0.45, wy=-5.20)],
            players=[sim.WorldPlayer(wx=11.885, wy=0.0, facing_robot=1, in_own_court=1)],
            remote_schedule={45: sim.REMOTE_CLEAR_OR_CANCEL},
            duration_s=22.0,
        ),
        record_scenario(
            "bystander_abort", "Bystander Stop",
            "Person steps 1.3 m ahead of camera mid-dart — brain aborts immediately and returns to post.",
            balls=[sim.WorldBall(wx=0.45, wy=1.80)],
            players=[sim.WorldPlayer(wx=11.885, wy=0.0, facing_robot=1, in_own_court=1)],
            remote_schedule={35: sim.REMOTE_CLEAR_OR_CANCEL},
            duration_s=7.5,
            bystander_fn=dart_bystander,
        ),
    ]


def render_mp4_and_strip(sc: Dict[str, Any], out_dir: pathlib.Path) -> Tuple[pathlib.Path, pathlib.Path]:
    base_cam = sim.Rev71CameraModel()
    frames = sc["frames"]
    mp4_path = out_dir / f"rev72_pov_{sc['key']}.mp4"
    strip_path = out_dir / f"rev72_pov_{sc['key']}_strip.jpg"

    # Pick 4 representative states (Parked 1x, Mid-Sprint 0.5x, Scoop/Bystander, Toss/Return)
    p_indices = [5]
    dart_i = next((i for i, f in enumerate(frames) if f[5] == 1 and f[6] == 1 and abs(f[4]) > 1.0), len(frames) // 3)
    scoop_i = next((i for i, f in enumerate(frames) if f[5] == 2), next((i for i, f in enumerate(frames) if f[5] == 3), len(frames) // 2))
    toss_i = next((i for i, f in enumerate(frames) if f[5] == 5 and f[7] == 1), next((i for i, f in enumerate(frames) if f[5] in (4, 5)), max(0, len(frames) - 18)))
    pick_idxs = [p_indices[0], dart_i, scoop_i, toss_i]

    with tempfile.TemporaryDirectory() as td:
        tdp = pathlib.Path(td)
        saved_picks: Dict[int, Image.Image] = {}
        for idx, f in enumerate(frames):
            cam = base_cam.with_lens(ultra_wide=bool(f[6]))
            im = render_pov_frame(cam, f, sc["toss_arcs"], w=960, h=720)
            im.save(tdp / f"f_{idx:04d}.jpg", quality=88)
            if idx in pick_idxs:
                saved_picks[idx] = im.copy()

        ffmpeg = shutil.which("ffmpeg")
        if ffmpeg:
            subprocess.run(
                [
                    ffmpeg, "-y", "-framerate", "15",
                    "-i", str(tdp / "f_%04d.jpg"),
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "22",
                    str(mp4_path),
                ],
                check=True, capture_output=True, text=True,
            )

        # Build 2x2 4:3 keyframe strip (1280x960 = exact 4:3!)
        tw, th = 640, 480
        sheet = Image.new("RGB", (tw * 2, th * 2), (10, 14, 22))
        for pos, pidx in enumerate(pick_idxs):
            tile = saved_picks[pidx].resize((tw, th), Image.LANCZOS)
            sheet.paste(tile, ((pos % 2) * tw, (pos // 2) * th))
        sheet.save(strip_path, quality=92)

    return mp4_path, strip_path


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", type=pathlib.Path, required=True)
    ap.add_argument("--traces-out", type=pathlib.Path, required=True)
    args = ap.parse_args()

    args.out_dir.mkdir(parents=True, exist_ok=True)
    scenarios = export_all_traces()
    args.traces_out.parent.mkdir(parents=True, exist_ok=True)
    args.traces_out.write_text(json.dumps(scenarios, separators=(",", ":")), encoding="utf-8")

    for sc in scenarios:
        print(f"[trace] {sc['key']}: {len(sc['frames'])}f caught={sc['caught']} tossed={sc['tossed']} aborted={sc['aborted']}")
        if sc["key"] in ("scoop_toss", "rolling_rebound", "bystander_abort"):
            mp4, strip = render_mp4_and_strip(sc, args.out_dir)
            print(f"  -> {mp4.name} ({mp4.stat().st_size//1024} KB), {strip.name} ({strip.stat().st_size//1024} KB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
