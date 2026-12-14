#!/usr/bin/env python3
"""
TennisBot V9-G3* "Apex-Peak" (ExoRail-19, No-Lift) Zero-Oracle Closed-Loop Physics & Vision Verifier.

Reads ALL geometry, mass/inertia, drivetrain traction, breakaway HDPE blade spring dynamics,
and sensor poses directly from:
  protocol/hardware_v9_apex_peak.json (schema v2.1)

Zero-Oracle Guarantee:
  - Pure 1-bit binary KW11-3Z microswitches (fires at >= kw11_trigger_tuck_deg = 15.0 deg;
    controller NEVER reads continuous blade tuck angle).
  - Controller NEVER reads rigid-hull phys_hit, scenario flags (has_y, bottom_gap, has_net,
    is_outside), global fence x=0, or 360-deg X-ray ball positions.
  - Enforces exact centered 0.5x camera frustum (106 deg HFOV, 0.378 m near-ground blind spot
    from lens -> 0.632 m from drive axle) with short-term odometry track memory & glare-FP confirmation.
  - Uses 2x VL53L1X IR ToF (poses_cad_mm, ±6 deg yaw, 15 deg ROI, 0.95 m outdoor sun range) +
    HLK-LD2410C 24 GHz mmWave radar ((322, 0, 105) mm, 120 deg FOV, 0.60 m hw_veto_range) for
    non-oracle barrier rejection (including flexible tennis net mesh even on YCbCr-320!).
"""

from __future__ import annotations

import json
import math
import random
import statistics
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from sim_edge_physics import BALL_R, HardwareVariant, load_hardware_variant_json
from sim_v87_model_benchmark import (
    CANDIDATE_MODELS,
    VisionModelSpec,
    YCBCR_FP_GLARE,
    YCBCR_JITTER_M,
    YCBCR_RECALL_CORNER,
    YCBCR_RECALL_FAR_SHADED,
    YCBCR_RECALL_FENCE,
    YCBCR_RECALL_OPEN,
    YCBCR_RECALL_POST,
    measure_thermal_and_safety,
)

ROOT = Path(__file__).resolve().parent.parent
V9_JSON = ROOT / "protocol" / "hardware_v9_apex_peak.json"


@lru_cache(maxsize=4)
def _load_v9_contract(path_str: str = str(V9_JSON)) -> Tuple[Dict, HardwareVariant]:
    p = Path(path_str)
    data = json.loads(p.read_text(encoding="utf-8"))
    hw = load_hardware_variant_json(p)
    return data, hw


def _l2w(rx: float, ry: float, th: float, lx: float, ly: float) -> Tuple[float, float]:
    c, s = math.cos(th), math.sin(th)
    return rx + lx * c - ly * s, ry + lx * s + ly * c


def _w2l(rx: float, ry: float, th: float, wx: float, wy: float) -> Tuple[float, float]:
    dx, dy = wx - rx, wy - ry
    c, s = math.cos(th), math.sin(th)
    return dx * c + dy * s, -dx * s + dy * c


def _rot(pt: Tuple[float, float], piv: Tuple[float, float], ang: float) -> Tuple[float, float]:
    c, s = math.cos(ang), math.sin(ang)
    dx, dy = pt[0] - piv[0], pt[1] - piv[1]
    return piv[0] + dx * c - dy * s, piv[1] + dx * s + dy * c


def _closest_seg(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> Tuple[float, float, float]:
    abx, aby = bx - ax, by - ay
    denom = abx * abx + aby * aby
    t = 0.0 if denom < 1e-12 else max(0.0, min(1.0, ((px - ax) * abx + (py - ay) * aby) / denom))
    cx, cy = ax + t * abx, ay + t * aby
    return cx, cy, math.hypot(px - cx, py - cy)


def _circle_push(px: float, py: float, cx: float, cy: float, r: float) -> Tuple[float, float, float]:
    vx, vy = px - cx, py - cy
    d = math.hypot(vx, vy)
    if d >= r:
        return 0.0, 0.0, 0.0
    if d < 1e-6:
        return -r, 0.0, r
    pen = r - d
    return (vx / d) * pen, (vy / d) * pen, pen


def _push_ball_out_of_poly_world(
    bx: float, by: float, bvx: float, bvy: float,
    poly_w: List[Tuple[float, float]],
    rx: float, ry: float, rvx: float, rvy: float, romega: float,
    radius: float, restitution: float, tang_damp: float,
) -> Tuple[float, float, float, float]:
    """Pushes ball outside a closed world-space polygon (chassis body + tires)."""
    n = len(poly_w)
    inside = False
    px_p, py_p = poly_w[-1]
    best_d, best_cx, best_cy = 1e9, 0.0, 0.0
    for k in range(n):
        px_c, py_c = poly_w[k]
        if ((py_c > by) != (py_p > by)) and (bx < (px_p - px_c) * (by - py_c) / (py_p - py_c + 1e-12) + px_c):
            inside = not inside
        ex, ey, ed = _closest_seg(bx, by, px_p, py_p, px_c, py_c)
        if ed < best_d:
            best_d, best_cx, best_cy = ed, ex, ey
        px_p, py_p = px_c, py_c
    if inside or best_d < radius:
        if best_d > 1e-6:
            nxw = (bx - best_cx) / best_d
            nyw = (by - best_cy) / best_d
        else:
            nxw, nyw = 1.0, 0.0
        if inside:
            nxw, nyw = -nxw, -nyw
        pen = (radius + best_d) if inside else (radius - best_d)
        bx += nxw * pen
        by += nyw * pen
        vhx = rvx - romega * (best_cy - ry)
        vhy = rvy + romega * (best_cx - rx)
        vrn = (bvx - vhx) * nxw + (bvy - vhy) * nyw
        if vrn < 0.0:
            bvx -= (1.0 + restitution) * vrn * nxw
            bvy -= (1.0 + restitution) * vrn * nyw
            tx, ty = -nyw, nxw
            vrt = (bvx - vhx) * tx + (bvy - vhy) * ty
            bvx -= tang_damp * vrt * tx
            bvy -= tang_damp * vrt * ty
    return bx, by, bvx, bvy


def _build_body_poly_axle(data: Dict, v9: HardwareVariant) -> List[Tuple[float, float]]:
    """Builds closed ground-level chassis + wheel polygon in axle frame from JSON v2.1."""
    ox = v9.axle_cad_x
    wr = v9.wheel_radius_m
    wy = v9.wheel_half_y
    ramp_x = v9.ramp_lip_x - ox
    chute_hy = 0.5 * float(data["intake_and_blades"]["chute_inner_width_m"]) + 0.001  # 0.044 m
    root_x = float(data["sim_hardware_variant"]["wing_root_x_m"]) - ox  # 0.370 m
    root_hy = float(data["sim_hardware_variant"]["wing_root_half_y_m"])  # 0.051 m
    cheek_hy = v9.cheek_half_y

    raw_pts = [(float(p[0]) - ox, float(p[1])) for p in data["sim_hardware_variant"]["deck_taper_pts_cad_m"]]
    left_deck = [p for p in raw_pts if p[1] > 0.0 and p[0] <= root_x + 1e-4]
    pod_rear_x = v9.pod_rear_x - ox
    pod_hy = v9.pod_half_y
    rear_ch = v9.rear_chamfer_m
    taper_front_x = min(p[0] for p in left_deck if p[0] > wr + 0.01)

    poly: List[Tuple[float, float]] = [
        (ramp_x, chute_hy),
        (root_x, root_hy),
        (root_x - 0.015, cheek_hy),
        (taper_front_x, cheek_hy),
        (taper_front_x, pod_hy),
        (wr, pod_hy),
        (wr, wy),
        (-wr, wy),
        (-wr, pod_hy),
        (pod_rear_x + rear_ch, pod_hy),
        (pod_rear_x, pod_hy - rear_ch),
        (pod_rear_x, -(pod_hy - rear_ch)),
        (pod_rear_x + rear_ch, -pod_hy),
        (-wr, -pod_hy),
        (-wr, -wy),
        (wr, -wy),
        (wr, -pod_hy),
        (taper_front_x, -pod_hy),
        (taper_front_x, -cheek_hy),
        (root_x - 0.015, -cheek_hy),
        (root_x, -root_hy),
        (ramp_x, -chute_hy),
    ]
    return poly


@dataclass
class V9TrialResult:
    scenario: str
    angle_deg: float
    picked: int
    total: int
    pushed_under: int
    passes: int
    time_sec: float
    max_tuck_deg: float
    wall_bumps: int
    rejected_outside: bool
    net_snags: int = 0
    max_spring_force_n: float = 0.0
    stalled: bool = False


def _ray_tof(
    sx: float, sy: float, ray_th: float, has_y: bool, has_net: bool,
    posts: List[Tuple[float, float, float]], half_fov_deg: float,
    min_range: float, max_range: float,
) -> Optional[float]:
    best: Optional[float] = None
    net_cap = min(max_range, 0.35) if has_net else max_range
    for off in (-half_fov_deg, 0.0, half_fov_deg):
        th = ray_th + math.radians(off)
        dx, dy = math.cos(th), math.sin(th)
        if dx > 1e-5:
            t = (0.0 - sx) / dx
            if min_range <= t <= net_cap and (best is None or t < best):
                best = t
        if has_y and dy > 1e-5:
            t = (0.0 - sy) / dy
            if min_range <= t <= max_range and (best is None or t < best):
                best = t
        for pcx, pcy, prad in posts:
            ocx, ocy = sx - pcx, sy - pcy
            b = ocx * dx + ocy * dy
            c = ocx * ocx + ocy * ocy - prad * prad
            disc = b * b - c
            if disc >= 0.0:
                t = -b - math.sqrt(disc)
                if min_range <= t <= max_range and (best is None or t < best):
                    best = t
    return None if best is None else round(best, 2)


def _ray_radar(
    sx: float, sy: float, ray_th: float, has_y: bool, has_net: bool,
    posts: List[Tuple[float, float, float]], half_fov_deg: float,
    min_range: float, max_range: float,
) -> Optional[float]:
    """HLK-LD2410C 24 GHz mmWave radar: detects solid fences, posts, AND flexible tennis net mesh!"""
    best: Optional[float] = None
    n_rays = 9
    for k in range(n_rays):
        off = -half_fov_deg + (2.0 * half_fov_deg) * (k / (n_rays - 1))
        th = ray_th + math.radians(off)
        dx, dy = math.cos(th), math.sin(th)
        if dx > 1e-5:
            t = (0.0 - sx) / dx
            if 0.0 < t <= max_range:
                tm = max(min_range, t)
                if best is None or tm < best:
                    best = tm
        if has_y and dy > 1e-5:
            t = (0.0 - sy) / dy
            if 0.0 < t <= max_range:
                tm = max(min_range, t)
                if best is None or tm < best:
                    best = tm
        for pcx, pcy, prad in posts:
            ocx, ocy = sx - pcx, sy - pcy
            b = ocx * dx + ocy * dy
            c = ocx * ocx + ocy * ocy - prad * prad
            disc = b * b - c
            if disc >= 0.0:
                t = -b - math.sqrt(disc)
                if 0.0 < t <= max_range:
                    tm = max(min_range, t)
                    if best is None or tm < best:
                        best = tm
    return None if best is None else round(best, 2)


def _spawn(scenario: str) -> Tuple[List[List[float]], bool, bool, bool, bool, List[Tuple[float, float, float]]]:
    """Returns (balls, has_y_fence, bottom_gap, is_outside_only, has_net, posts).
    Ball row: [x, y, vx, vy, picked, pushed_under, is_behind_barrier, is_far_shaded]
    """
    r = BALL_R
    if scenario == "W1_fence_line4":
        return [
            [-r, -0.22, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-r, -0.09, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-r,  0.05, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-r,  0.19, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
        ], False, False, False, False, []
    if scenario == "W2_corner_pile4":
        return [
            [-r, -r, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-r - 0.072, -r, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-r, -r - 0.072, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-r - 0.068, -r - 0.068, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
        ], True, False, False, False, []
    if scenario == "W3_corner_post3":
        posts = [(-0.0365, -0.0365, 0.0365)]
        return [
            [-0.073 - r - 0.004, -r, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-r, -0.073 - r - 0.004, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-0.092, -0.092, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
        ], True, False, False, False, posts
    if scenario == "W4_fence_gap3":
        return [
            [-r + 0.009, -0.14, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-r + 0.009,  0.00, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-r + 0.009,  0.14, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
        ], False, True, False, False, []
    if scenario == "W5_outside_fence":
        return [[0.08, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0]], False, False, True, False, []
    if scenario == "N1_net_stealth":
        return [
            [-r, -0.06, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [0.10, 0.08, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0],
        ], False, False, False, True, []
    if scenario == "O1_open_scoop4":
        return [
            [-2.85, -0.09, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-2.78,  0.09, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            [-1.95, -0.10, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0],
            [-1.88,  0.11, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0],
        ], False, False, False, False, []
    raise ValueError(f"Unknown scenario: {scenario}")


def _fit_collinear_ball_row(
    rx: float, ry: float, rth: float, obs_balls: List[Tuple[float, float, int]]
) -> Optional[Tuple[float, float, float, float, float, float]]:
    """
    100% NON-ORACLE collinear ball-row detector on confirmed odometry tracks.
    Requires >= 3 collinear balls (perp_rms <= 0.022 m, span >= 0.22 m).
    Returns (mx, my, tx, ty, nx_to_line, ny_to_line).
    """
    pts = [(ox, oy) for (ox, oy, _idx) in obs_balls if _w2l(rx, ry, rth, ox, oy)[0] > 0.02]
    if len(pts) < 3:
        return None
    mx = sum(p[0] for p in pts) / len(pts)
    my = sum(p[1] for p in pts) / len(pts)
    sxx = sum((p[0] - mx) ** 2 for p in pts)
    syy = sum((p[1] - my) ** 2 for p in pts)
    sxy = sum((p[0] - mx) * (p[1] - my) for p in pts)
    ang = 0.5 * math.atan2(2.0 * sxy, sxx - syy)
    tx, ty = math.cos(ang), math.sin(ang)
    if tx * math.cos(rth) + ty * math.sin(rth) < 0.0:
        tx, ty = -tx, -ty
    nx, ny = -ty, tx
    d_signed = (mx - rx) * nx + (my - ry) * ny
    if d_signed < 0.0:
        nx, ny = -nx, -ny
        d_signed = -d_signed
    projs = [(p[0] - mx) * tx + (p[1] - my) * ty for p in pts]
    perps = [(p[0] - mx) * nx + (p[1] - my) * ny for p in pts]
    span = max(projs) - min(projs)
    perp_rms = math.sqrt(sum(e * e for e in perps) / len(perps))
    if d_signed < 0.10 or d_signed > 0.98:
        return None
    if span < 0.22 or perp_rms > 0.022:
        return None
    return mx, my, tx, ty, nx, ny


def _select_sweep_corridor(
    rx: float, ry: float, rth: float, obs_balls: List[Tuple[float, float, int]], scoop_half_w: float = 0.145
) -> Tuple[float, float, float, int, Tuple[float, float]]:
    """Zero-oracle corridor aiming (±145 mm target window inside ±206 mm blades)."""
    local = []
    for bx, by, idx in obs_balls:
        lx, ly = _w2l(rx, ry, rth, bx, by)
        d = math.hypot(bx - rx, by - ry)
        local.append((d, lx, ly, bx, by, idx))
    local.sort(key=lambda it: it[0])
    near_d = local[0][0]
    max_w = scoop_half_w * 2.0
    best_cl = [local[0]]
    best_score = -1e9
    best_min_y = best_max_y = local[0][2]
    best_min_x = best_max_x = local[0][1]
    for ad, ax, _, _, _, _ in local:
        if ad > near_d + 0.45:
            continue
        band = sorted([it for it in local if (ax - 0.15) <= it[1] <= (ax + 0.55)], key=lambda it: it[2])
        for i in range(len(band)):
            ly0 = band[i][2]
            cl = [it for it in band[i:] if it[2] <= ly0 + max_w + 1e-6]
            min_x = min(it[1] for it in cl)
            max_x = max(it[1] for it in cl)
            span_y = cl[-1][2] - cl[0][2]
            score = len(cl) * 1.45 - min_x * 1.25 - span_y * 0.15
            if score > best_score:
                best_score = score
                best_cl = cl
                best_min_y, best_max_y = cl[0][2], cl[-1][2]
                best_min_x, best_max_x = min_x, max_x
    lead = min(best_cl, key=lambda it: (round(it[1], 2), it[2]))
    mid_y = 0.5 * (best_min_y + best_max_y)
    if len(best_cl) >= 2 and (best_max_y - best_min_y) > 0.10:
        aim_y = 0.62 * lead[2] + 0.38 * mid_y
    else:
        aim_y = mid_y
    aim_x = (0.65 * best_min_x + 0.35 * best_max_x) if len(best_cl) >= 2 else best_min_x
    if aim_x < 0.05:
        bearing = math.atan2(aim_y if abs(aim_y) > 1e-4 else 0.1, aim_x)
    else:
        bearing = math.atan2(aim_y, max(0.18, aim_x))
    return aim_x, aim_y, bearing, len(best_cl), (lead[3], lead[4])


def run_v9_trial(
    scenario: str,
    angle_deg: float,
    full_load: bool = False,
    apply_pre_stl_fixes: bool = False,
    dual_tof_l1x: bool = True,
    sun_mode: bool = True,
    model: Optional[VisionModelSpec] = None,
    seed: int = 42,
    hot_fps_scale: float = 1.0,
    radar_enabled: bool = True,
    max_t: float = 24.0,
    trace_out: Optional[List[Dict]] = None,
) -> V9TrialResult:
    """
    Runs a 100% zero-oracle closed-loop physics trial on V9-G3* Apex-Peak (JSON v2.1).
    Backwards-compatible with tools/test_tools.py.
    """
    rng = random.Random(seed)
    data, v9 = _load_v9_contract(str(V9_JSON))
    sv = data["sim_hardware_variant"]
    mi = data["mass_and_inertia"]
    dm = data["drivetrain_and_mobility"]
    bl = data["intake_and_blades"]["breakaway_blades"]
    cs = data["camera_and_sensors"]

    mass = float(mi["full_50_ball_mass_kg"] if full_load else mi["dry_mass_kg"])
    iz = float(mi["iz_full_50_kg_m2"] if full_load else mi["iz_dry_kg_m2"])
    ox = v9.axle_cad_x  # -0.110 m

    # Drivetrain limits from JSON v2.1
    v_max_hw = float(dm["max_linear_speed_mps"])      # 0.74 m/s
    v_cruise_hw = float(dm["cruise_speed_mps"])       # 0.59 m/s
    v_slow_hw = float(dm["slow_approach_speed_mps"])  # 0.22 m/s
    w_max_hw = float(dm["max_yaw_rate_radps"])        # 3.85 rad/s
    mu_court = float(dm["court_friction_mu"]["acrylic_hard_dry"])
    max_drive_n = min(float(dm["max_drive_traction_n"]), mass * 9.81 * mu_court)

    # Breakaway HDPE blade parameters from JSON v2.1
    k_pre = float(bl["spring_preload_nm"])            # 0.18 N*m
    k_spr = float(bl["spring_stiffness_nm_per_rad"])  # 0.45 N*m/rad
    mu_blade = float(bl["blade_friction_mu_fence"])   # 0.15
    max_tuck_deg = float(bl["max_tuck_deg"])          # 58.0 deg
    kw_trig_rad = math.radians(float(bl["kw11_trigger_tuck_deg"]))  # 15.0 deg
    root_x = float(sv["wing_root_x_m"]) - ox          # 0.370 m
    root_y = float(sv["wing_root_half_y_m"])          # 0.051 m
    tip_l = (float(sv["wing_left_tip_m"][0]) - ox, float(sv["wing_left_tip_m"][1]))
    tip_r = (float(sv["wing_right_tip_m"][0]) - ox, float(sv["wing_right_tip_m"][1]))
    funnel_half_w = float(sv["wing_effective_sweep_half_y_m"])  # 0.206 m

    # Camera frustum & blind-spot from JSON v2.1
    cam = cs.get("camera_pose_v10_low") or cs["camera_pose_v9_apex_peak"]
    cam_x_ax = (float(cam["lens_cad_mm"][0]) / 1000.0) - ox  # 0.2541 m
    cam_y_ax = float(cam["lens_cad_mm"][1]) / 1000.0         # 0.0000 m
    half_hfov_rad = math.radians(0.5 * float(cam["hfov_deg"]))  # 53.0 deg
    nose_blind_x_ax = cam_x_ax + float(cam["near_ground_blind_dist_from_lens_m"])  # 0.6321 m

    # Front ToF (2x VL53L1X) from JSON v2.1
    ftof = cs["front_tof"]
    tof_poses_mm = ftof["poses_cad_mm"]
    tof_yaws_deg = ftof["yaws_deg"]
    tof_half_fov = 0.5 * float(ftof["fov_deg"])
    tof_min_r = float(ftof["range_m"][0])
    tof_max_r = float(ftof["outdoor_sun_range_m"] if sun_mode else ftof["range_m"][1])
    tof_mounts = [
        ((float(tof_poses_mm[0][0]) / 1000.0) - ox, float(tof_poses_mm[0][1]) / 1000.0, math.radians(float(tof_yaws_deg[0]))),
        ((float(tof_poses_mm[1][0]) / 1000.0) - ox, float(tof_poses_mm[1][1]) / 1000.0, math.radians(float(tof_yaws_deg[1]))),
    ]
    tof_x_ax = tof_mounts[0][0]  # 0.388 m

    # Front mmWave radar (HLK-LD2410C) from JSON v2.1
    frad = cs["front_radar"]
    radar_x_ax = (float(frad["pose_cad_mm"][0]) / 1000.0) - ox  # 0.432 m
    radar_y_ax = float(frad["pose_cad_mm"][1]) / 1000.0         # 0.000 m
    radar_half_fov = 0.5 * float(frad["fov_deg"])               # 60.0 deg
    radar_min_r = float(frad["net_and_fence_detect_range_m"][0])
    radar_max_r = float(frad["net_and_fence_detect_range_m"][1])
    radar_veto_r = float(frad["hw_veto_range_m"])               # 0.60 m

    rigid_pts = [(lx, ly) for (lx, ly, _) in v9.rigid_points_axle()]
    body_poly_local = _build_body_poly_axle(data, v9)
    ramp_x_ax = v9.ramp_lip_x - ox
    x_hook = v9.flap_tip_x_at_z(BALL_R + 0.012)
    sweeper_tip_r = max(math.hypot(tip_l[0], tip_l[1]), math.hypot(tip_r[0], tip_r[1]))

    balls, has_y, bottom_gap, is_outside_only, has_net, posts = _spawn(scenario)
    valid_n = sum(1 for b in balls if b[6] == 0.0)
    cx0 = sum(b[0] for b in balls) / len(balls)
    cy0 = sum(b[1] for b in balls) / len(balls)
    ang = math.radians(angle_deg)
    spawn_d = 1.20 if scenario == "O1_open_scoop4" else 0.98
    rx = min(-0.42, cx0 - spawn_d * math.cos(ang))
    ry = cy0 - spawn_d * math.sin(ang)
    if has_y:
        ry = min(-0.42, ry)
    rth = math.atan2(cy0 - ry, cx0 - rx)

    dt = 0.005
    rvx = rvy = romega = 0.0
    phase = "chase"
    phase_t = 0.0
    passes = 1
    avoid_dir = -1.0
    hinge_l = hinge_r = 0.0
    max_tuck = 0.0
    max_spring_f = 0.0
    wall_bumps = 0
    net_snags = 0
    in_contact = False
    dwell_start = 0
    need_stepout = False
    zero_gain_passes = 0
    turn_retries = 0
    rejected_outside = False
    saw_barrier_rejection = False
    empty_after_reject_t = 0.0
    radar_mesh_net_latch = False
    stall_timer = 0.0
    ctrl_stall_t = 0.0
    stalled = False
    kw_l = kw_r = False

    # Parallel wall-sweep state (100% non-oracle)
    latched_line: Optional[Tuple[float, float, float, float, float, float]] = None
    latched_s_first = 0.0
    par_coast_t = 0.0
    par_stage_t = 0.0
    par_staged = False

    # Honest dual-cadence vision pipeline (Core ML @ coreml_hz + optional YCbCr @ 15 Hz)
    is_ideal = model is None
    if is_ideal:
        ml_period = 0.067
        ycbcr_period = 1e9
        ml_delay = 0.010
        ycbcr_delay = 0.008
        ml_fp = 0.0
        ml_jitter = 0.0
        can_detect_net = True
    else:
        ml_hz = model.coreml_hz * hot_fps_scale
        ml_period = (1.0 / max(1.0, ml_hz)) if model.coreml_hz > 0.0 else 1e9
        ycbcr_period = (1.0 / max(2.0, model.ycbcr_assist_hz * hot_fps_scale)) if model.ycbcr_assist_hz > 0.0 else 1e9
        ml_delay = (model.ane_ms_est / 1000.0) + 0.012
        ycbcr_delay = 0.008
        ml_fp = model.fp_fence_glare_rate if (scenario.startswith("W") or scenario.startswith("N") or scenario == "O1_open_scoop4") else 0.0
        ml_jitter = model.bbox_jitter_m
        can_detect_net = model.has_person_net_head

    def _recall_for_ball(b: List[float], use_ycbcr: bool) -> float:
        if is_ideal:
            return 1.0
        if use_ycbcr:
            if b[7] > 0:
                return YCBCR_RECALL_FAR_SHADED
            if scenario in ("W1_fence_line4", "W4_fence_gap3", "N1_net_stealth"):
                return YCBCR_RECALL_FENCE
            if scenario == "W2_corner_pile4":
                return YCBCR_RECALL_CORNER
            if scenario == "W3_corner_post3":
                return YCBCR_RECALL_POST
            return YCBCR_RECALL_OPEN
        assert model is not None
        if b[7] > 0:
            return model.recall_far_shaded
        if scenario in ("W1_fence_line4", "W4_fence_gap3", "N1_net_stealth"):
            return model.recall_fence_wire
        if scenario == "W2_corner_pile4":
            return model.recall_corner_shadow
        if scenario == "W3_corner_post3":
            return model.recall_post_occluded
        return model.recall_open

    def _in_camera_frustum(wx: float, wy: float) -> bool:
        """True if point sits inside 106 deg HFOV and beyond exact JSON 0.378 m lens blind spot."""
        lx_ax, ly_ax = _w2l(rx, ry, rth, wx, wy)
        if lx_ax < nose_blind_x_ax:
            return False
        lx_cam = lx_ax - cam_x_ax
        ly_cam = ly_ax - cam_y_ax
        if lx_cam <= 0.05:
            return False
        return abs(math.atan2(ly_cam, lx_cam)) <= half_hfov_rad

    next_ml_t = 0.0 if ml_period < 1e8 else 1e9
    next_ycbcr_t = 0.0 if ycbcr_period < 1e8 else 1e9
    obs_queue: List[Tuple[float, str, List[Tuple[float, float, int]], Optional[float]]] = []
    cached_ml_balls: List[Tuple[float, float, int]] = []
    cached_ml_time = -1.0
    latest_net_lx: Optional[float] = None
    latest_net_time = -1.0

    tracks: List[Dict] = []
    next_track_id = 1
    prev_intake_count = 0

    def wall_pen(wx: float, wy: float) -> Tuple[float, float, float]:
        p, nx, ny = 0.0, 0.0, 0.0
        if wx > 0.0:
            p, nx, ny = wx, -1.0, 0.0
        if has_y and wy > 0.0 and wy > p:
            p, nx, ny = wy, 0.0, -1.0
        for pcx, pcy, prad in posts:
            pdx, pdy, pp = _circle_push(wx, wy, pcx, pcy, prad)
            if pp > p:
                p, nx, ny = pp, pdx / max(1e-6, pp), pdy / max(1e-6, pp)
        return p, nx, ny

    for step_i in range(int(max_t / dt)):
        t = step_i * dt
        intake_count = int(sum(1 for b in balls if b[4] > 0))
        valid_rem = [b for b in balls if b[6] == 0.0 and b[4] == 0.0 and b[5] == 0.0]

        # Throat IR counter pulse removes nearest mouth-zone track
        picked_this_tick = intake_count > prev_intake_count
        if picked_this_tick and tracks:
            for _ in range(intake_count - prev_intake_count):
                if not tracks:
                    break
                best_tr = min(
                    tracks,
                    key=lambda tr: math.hypot(
                        _w2l(rx, ry, rth, tr["x"], tr["y"])[0] - x_hook,
                        _w2l(rx, ry, rth, tr["x"], tr["y"])[1],
                    ),
                )
                blx_m, bly_m = _w2l(rx, ry, rth, best_tr["x"], best_tr["y"])
                if math.hypot(blx_m - x_hook, bly_m) <= 0.34:
                    rx_rm, ry_rm = best_tr["x"], best_tr["y"]
                    tracks.remove(best_tr)
                    tracks = [
                        tr for tr in tracks
                        if not (not (tr["ml_hits"] >= 1 and tr["hits"] >= 2) and math.hypot(tr["x"] - rx_rm, tr["y"] - ry_rm) < 0.10)
                    ]
        if picked_this_tick:
            prev_intake_count = intake_count

        if not is_outside_only and not has_net and not valid_rem:
            return V9TrialResult(
                scenario, angle_deg, intake_count, valid_n,
                int(sum(1 for b in balls if b[5] > 0)), passes, round(t, 2),
                round(math.degrees(max_tuck), 1), wall_bumps, False,
                net_snags, round(max_spring_f, 2), stalled,
            )

        # --- Honest Dual-Cadence Vision Sampling ---
        if t >= next_ml_t:
            next_ml_t += ml_period
            frame_obs: List[Tuple[float, float, int]] = []
            for idx, b in enumerate(balls):
                if b[4] > 0 or b[5] > 0:
                    continue
                if not _in_camera_frustum(b[0], b[1]):
                    continue
                if rng.random() <= _recall_for_ball(b, use_ycbcr=False):
                    frame_obs.append((b[0] + rng.gauss(0.0, ml_jitter), b[1] + rng.gauss(0.0, ml_jitter), idx))
            if ml_fp > 0.0 and rng.random() < ml_fp * 0.30:
                fx_g, fy_g = _l2w(rx, ry, rth, rng.uniform(0.70, 1.40), rng.uniform(-0.30, 0.30))
                frame_obs.append((fx_g, fy_g, 99))
            net_lx: Optional[float] = None
            if has_net and can_detect_net and math.cos(rth) > 0.15 and rng.random() <= 0.96:
                d_net = (0.0 - rx) / math.cos(rth)
                if 0.40 <= d_net <= 3.0:
                    net_lx = d_net + rng.gauss(0.0, 0.015)
            obs_queue.append((t + ml_delay, "ml", frame_obs, net_lx))

        if t >= next_ycbcr_t:
            next_ycbcr_t += ycbcr_period
            frame_obs_y: List[Tuple[float, float, int]] = []
            for idx, b in enumerate(balls):
                if b[4] > 0 or b[5] > 0:
                    continue
                if not _in_camera_frustum(b[0], b[1]):
                    continue
                if rng.random() <= _recall_for_ball(b, use_ycbcr=True):
                    frame_obs_y.append((b[0] + rng.gauss(0.0, YCBCR_JITTER_M), b[1] + rng.gauss(0.0, YCBCR_JITTER_M), idx))
            if rng.random() < YCBCR_FP_GLARE * 0.30:
                fx_g, fy_g = _l2w(rx, ry, rth, rng.uniform(0.70, 1.40), rng.uniform(-0.30, 0.30))
                frame_obs_y.append((fx_g, fy_g, 99))
            obs_queue.append((t + ycbcr_delay, "ycbcr", frame_obs_y, None))

        has_hybrid = (not is_ideal) and (ml_period < 1e8) and (ycbcr_period < 1e8)
        obs_queue.sort(key=lambda q: q[0])
        while obs_queue and obs_queue[0][0] <= t:
            _, src, f_obs, f_net_lx = obs_queue.pop(0)
            if src == "ml":
                cached_ml_balls = f_obs
                cached_ml_time = t
                if f_net_lx is not None:
                    latest_net_lx = f_net_lx
                    latest_net_time = t
                eff_frame = f_obs
                eff_is_ml = True
            else:
                if not f_obs and (t - cached_ml_time) <= 0.25 and cached_ml_balls:
                    eff_frame = cached_ml_balls
                    eff_is_ml = True
                else:
                    eff_frame = f_obs
                    eff_is_ml = False

            used_tids = set()
            assoc_r = 0.048 if (is_ideal or eff_is_ml) else (0.085 if has_hybrid else 0.062)
            alpha = 0.50 if eff_is_ml else (0.14 if has_hybrid else 0.30)
            pairs = []
            for oi, (ox_b, oy_b, _idx) in enumerate(eff_frame):
                for ti, tr in enumerate(tracks):
                    d = math.hypot(tr["x"] - ox_b, tr["y"] - oy_b)
                    if d < assoc_r:
                        pairs.append((d, oi, ti))
            pairs.sort(key=lambda it: it[0])
            matched_obs = set()
            for _d, oi, ti in pairs:
                if oi in matched_obs or tracks[ti]["id"] in used_tids:
                    continue
                ox_b, oy_b, _idx = eff_frame[oi]
                tr = tracks[ti]
                tr["x"] = alpha * ox_b + (1.0 - alpha) * tr["x"]
                tr["y"] = alpha * oy_b + (1.0 - alpha) * tr["y"]
                tr["hits"] = min(12, tr["hits"] + 1)
                if eff_is_ml:
                    tr["ml_hits"] = min(12, tr["ml_hits"] + 1)
                tr["last_t"] = t
                matched_obs.add(oi)
                used_tids.add(tr["id"])
            for oi, (ox_b, oy_b, _idx) in enumerate(eff_frame):
                if oi not in matched_obs:
                    if has_hybrid and not eff_is_ml:
                        continue
                    tracks.append({
                        "x": ox_b, "y": oy_b,
                        "hits": 2 if is_ideal else 1,
                        "ml_hits": 2 if (is_ideal or eff_is_ml) else 0,
                        "last_t": t, "id": next_track_id, "behind_cnt": 0,
                    })
                    next_track_id += 1

        def _is_confirmed(tr: Dict) -> bool:
            if is_ideal:
                return tr["hits"] >= 2
            if has_hybrid:
                return (tr["ml_hits"] >= 1 and tr["hits"] >= 2) or tr["hits"] >= 3
            return tr["hits"] >= 2

        kept_tracks = []
        for tr in tracks:
            age = t - tr["last_t"]
            if not _is_confirmed(tr):
                if age <= 0.35:
                    kept_tracks.append(tr)
            else:
                lx_tr, _ = _w2l(rx, ry, rth, tr["x"], tr["y"])
                in_blind = (0.12 <= lx_tr < nose_blind_x_ax + 0.08)
                if age <= (3.8 if in_blind else 1.1):
                    kept_tracks.append(tr)
        tracks = kept_tracks
        if (t - latest_net_time) > 0.35:
            latest_net_lx = None

        # --- Zero-Oracle Sensors: 2x VL53L1X ToF + HLK-LD2410C 24 GHz mmWave Radar ---
        if dual_tof_l1x:
            sxl, syl = _l2w(rx, ry, rth, tof_mounts[0][0], tof_mounts[0][1])
            tof_l = _ray_tof(sxl, syl, rth + tof_mounts[0][2], has_y, has_net, posts, tof_half_fov, tof_min_r, tof_max_r)
            sxr, syr = _l2w(rx, ry, rth, tof_mounts[1][0], tof_mounts[1][1])
            tof_r = _ray_tof(sxr, syr, rth + tof_mounts[1][2], has_y, has_net, posts, tof_half_fov, tof_min_r, tof_max_r)
            tof_min = min(tof_l, tof_r) if (tof_l is not None and tof_r is not None) else (tof_l if tof_l is not None else tof_r)
            tof_max = max(tof_l, tof_r) if (tof_l is not None and tof_r is not None) else None
            flat_fence_tof = (
                tof_l is not None and tof_r is not None
                and abs(tof_l - tof_r) <= 0.015
                and 0.14 <= tof_max <= 0.29
            )
        else:
            sxc, syc = _l2w(rx, ry, rth, tof_x_ax, 0.0)
            tof_c = _ray_tof(sxc, syc, rth, has_y, has_net, posts, 12.5, tof_min_r, 0.45 if sun_mode else 1.20)
            tof_l = tof_r = tof_min = tof_max = tof_c
            flat_fence_tof = (tof_c is not None and 0.10 <= tof_c <= 0.26)

        radar_dist: Optional[float] = None
        if radar_enabled:
            rx_rad, ry_rad = _l2w(rx, ry, rth, radar_x_ax, radar_y_ax)
            radar_dist = _ray_radar(rx_rad, ry_rad, rth, has_y, has_net, posts, radar_half_fov, radar_min_r, radar_max_r)
            # Non-oracle mesh-net signature: radar detects a barrier at 0.36..0.58 m while VL53L1X IR sees NOTHING!
            # (At <= 0.58 m, solid chain-link fences are seen by VL53L1X out to 0.95 m even at 45 deg, whereas black net mesh is IR-stealthy > 0.35 m.)
            n_conf = sum(1 for tr in tracks if _is_confirmed(tr))
            if dual_tof_l1x and t >= 0.35 and radar_dist is not None and 0.25 <= radar_dist <= 0.52:
                if tof_min is None and latched_line is None and n_conf <= 2:
                    radar_mesh_net_latch = True
                elif tof_min is not None and tof_min > 0.38:
                    radar_mesh_net_latch = False
            elif radar_dist is None or radar_dist > 1.10:
                radar_mesh_net_latch = False

        # Effective non-oracle net/barrier depth in robot-local X
        eff_net_lx = latest_net_lx
        if eff_net_lx is None and radar_mesh_net_latch and radar_dist is not None and radar_dist <= radar_veto_r + 0.25:
            # Conservative obliquity projection from 1D mmWave range
            eff_net_lx = radar_x_ax + radar_dist / 0.96

        # First pass: check if ANY confirmed, non-net-rejected track exists in front of / at the fence
        has_front_track = False
        if flat_fence_tof and tof_max is not None:
            for tr in tracks:
                if not _is_confirmed(tr):
                    continue
                lx_t, _ = _w2l(rx, ry, rth, tr["x"], tr["y"])
                net_m = 0.005 if tr["behind_cnt"] >= 2 else 0.030
                if eff_net_lx is not None and lx_t > eff_net_lx + net_m:
                    continue
                d_tof_t = lx_t - tof_x_ax
                if 0.04 < d_tof_t <= tof_max + 0.035:
                    has_front_track = True
                    break

        # Non-oracle barrier rejection on confirmed tracks
        active_obs: List[Tuple[float, float, int]] = []
        rejected_any_this_tick = False
        for tr in tracks:
            if not _is_confirmed(tr):
                continue
            ox_b, oy_b, tid = tr["x"], tr["y"], tr["id"]
            lx_b, ly_b = _w2l(rx, ry, rth, ox_b, oy_b)
            net_m = 0.005 if tr["behind_cnt"] >= 2 else 0.030
            if eff_net_lx is not None and lx_b > eff_net_lx + net_m:
                tr["behind_cnt"] = min(20, tr["behind_cnt"] + 1)
                rejected_any_this_tick = True
                continue
            if flat_fence_tof and tof_max is not None and not has_front_track:
                d_from_tof = lx_b - tof_x_ax
                in_tof_cone = d_from_tof > 0.05 and abs(ly_b) <= max(0.11, 0.25 * d_from_tof)
                behind_margin = max(0.064, 0.206 * tof_max + 0.012)
                if in_tof_cone and (d_from_tof > tof_max + behind_margin or (tr["behind_cnt"] >= 2 and d_from_tof > tof_max + 0.025)):
                    tr["behind_cnt"] = min(20, tr["behind_cnt"] + 1)
                    rejected_any_this_tick = True
                    continue
                elif d_from_tof < tof_max + 0.020:
                    tr["behind_cnt"] = 0
            active_obs.append((ox_b, oy_b, tid))

        if rejected_any_this_tick:
            saw_barrier_rejection = True

        if not active_obs and saw_barrier_rejection and phase == "chase":
            empty_after_reject_t += dt
            if empty_after_reject_t >= 0.65:
                rejected_outside = True
                return V9TrialResult(
                    scenario, angle_deg, intake_count, valid_n,
                    int(sum(1 for b in balls if b[5] > 0)), passes, round(t, 2),
                    round(math.degrees(max_tuck), 1), wall_bumps, True,
                    net_snags, round(max_spring_f, 2), stalled,
                )
        else:
            empty_after_reject_t = 0.0

        # Target & corridor selection
        par_active = False
        par_side = 0.0
        h_err = 0.0
        e_lat = 0.0
        in_staging = False
        s_robot = 0.0
        if active_obs:
            if zero_gain_passes == 0:
                blx, bly, b_bearing, _, lead_xy = _select_sweep_corridor(rx, ry, rth, active_obs, scoop_half_w=0.145)
            else:
                best = min(active_obs, key=lambda it: math.hypot(it[0] - rx, it[1] - ry))
                blx, bly = _w2l(rx, ry, rth, best[0], best[1])
                b_bearing = math.atan2(bly if abs(bly) > 1e-4 else 0.1, blx) if blx < 0.05 else math.atan2(bly, max(0.05, blx))
                lead_xy = (best[0], best[1])
            b_dist = math.hypot(lead_xy[0] - rx, lead_xy[1] - ry)
        else:
            blx, bly, b_bearing, b_dist = 0.6, 0.0, 0.0, 0.6
            lead_xy = (rx + 0.6 * math.cos(rth), ry + 0.6 * math.sin(rth))

        # --- 100% NON-ORACLE 2-Phase Parallel Wall-Sweep ---
        if phase == "chase" and (active_obs or (latched_line is not None and (par_coast_t < 2.2 or par_stage_t < 2.4))):
            if active_obs:
                fit = _fit_collinear_ball_row(rx, ry, rth, active_obs)
                if fit is not None:
                    fmx, fmy, ftx, fty, fnx, fny = fit
                    fit_side = 1.0 if (-fty * fnx + ftx * fny) >= 0.0 else -1.0
                    tof_open_fit = tof_r if fit_side > 0 else tof_l
                    nearly_par_fit = abs(math.cos(rth) * ftx + math.sin(rth) * fty) > 0.88
                    if (not nearly_par_fit or tof_open_fit is None or tof_open_fit > 0.36) and abs(math.cos(rth) * fnx + math.sin(rth) * fny) < 0.94:
                        if latched_line is None:
                            latched_line = fit
                            on_f = [it for it in active_obs if abs((it[0] - fmx) * fnx + (it[1] - fmy) * fny) < 0.12]
                            latched_s_first = min((it[0] - fmx) * ftx + (it[1] - fmy) * fty for it in on_f) if on_f else 0.0
                            par_stage_t = 0.0
                            d0_init = (fmx - rx) * fnx + (fmy - ry) * fny
                            par_staged = (d0_init - (funnel_half_w - BALL_R + 0.005)) <= 0.28
                        else:
                            lm_mx, lm_my, lm_tx, lm_ty = latched_line[0], latched_line[1], latched_line[2], latched_line[3]
                            s_now_lm = (rx - lm_mx) * lm_tx + (ry - lm_my) * lm_ty
                            if len(active_obs) >= 3 and s_now_lm < latched_s_first - 0.58:
                                if ftx * lm_tx + fty * lm_ty > 0.92:
                                    latched_line = fit
                                    on_f = [it for it in active_obs if abs((it[0] - fmx) * fnx + (it[1] - fmy) * fny) < 0.12]
                                    if on_f:
                                        latched_s_first = min((it[0] - fmx) * ftx + (it[1] - fmy) * fty for it in on_f)
            if latched_line is not None:
                mx, my, tx, ty, lnx, lny = latched_line
                par_side = 1.0 if (-ty * lnx + tx * lny) >= 0.0 else -1.0
                tof_open = tof_r if par_side > 0 else tof_l
                nearly_par = abs(math.cos(rth) * tx + math.sin(rth) * ty) > 0.88
                d_line = (mx - rx) * lnx + (my - ry) * lny
                s_robot = (rx - mx) * tx + (ry - my) * ty
                d_target = funnel_half_w - BALL_R + 0.005  # 0.1775 m
                e_lat = d_line - d_target
                still_on = [
                    it for it in active_obs
                    if abs((it[0] - mx) * lnx + (it[1] - my) * lny) < 0.12
                    and _w2l(rx, ry, rth, it[0], it[1])[0] > 0.02
                ]
                # Stage well clear of sweeper_tip_r (0.485 m) for 0-bump spin clearance
                stage_off = max(0.32, sweeper_tip_r + 0.03 - d_target)
                gx_st = mx - (d_target + stage_off) * lnx + (latched_s_first - 1.28) * tx
                gy_st = my - (d_target + stage_off) * lny + (latched_s_first - 1.28) * ty
                if not par_staged:
                    if math.hypot(gx_st - rx, gy_st - ry) <= 0.10 or par_stage_t >= 2.6:
                        par_staged = True
                in_staging = not par_staged
                if in_staging:
                    par_stage_t += dt
                    par_coast_t = 0.0
                elif still_on or picked_this_tick:
                    par_coast_t = 0.0
                else:
                    par_coast_t += dt
                if (nearly_par and tof_open is not None and tof_open <= 0.34) or par_coast_t >= 2.2:
                    latched_line = None
                    par_coast_t = 0.0
                    par_stage_t = 0.0
                    par_staged = False
            if latched_line is not None:
                par_active = True
                mx, my, tx, ty, lnx, lny = latched_line
                des_th = math.atan2(ty, tx)
                if in_staging:
                    des_th_int = math.atan2(gy_st - ry, gx_st - rx)
                else:
                    ratio = max(-0.20, min(0.95, (funnel_half_w + e_lat) / 0.64))
                    phi_ski = math.asin(funnel_half_w / 0.64)
                    alpha_flare = max(-0.25, min(0.55, math.asin(ratio) - phi_ski))
                    des_th_int = des_th + par_side * alpha_flare
                h_err = math.atan2(math.sin(des_th_int - rth), math.cos(des_th_int - rth))
                b_bearing = h_err
        else:
            latched_line = None
            par_coast_t = 0.0
            par_stage_t = 0.0
            par_staged = False

        # Effective forward barrier distance (ToF + radar hw_veto clamp)
        barrier_min = tof_min
        if radar_enabled and radar_dist is not None and radar_dist <= radar_veto_r:
            rad_eq_tof = radar_dist + (radar_x_ax - tof_x_ax)
            if barrier_min is None or rad_eq_tof < barrier_min:
                barrier_min = rad_eq_tof

        belt_on = phase == "dwell" or (phase == "chase" and (bool(active_obs) or par_active))
        if barrier_min is not None and barrier_min <= 0.55 and phase == "chase" and not par_active:
            if blx > x_hook - 0.008:
                belt_on = False

        v_cmd = w_cmd = 0.0
        if phase == "chase":
            if not active_obs and not par_active:
                if saw_barrier_rejection and (picked_this_tick or (barrier_min is not None and barrier_min < 0.25)):
                    v_cmd, w_cmd = -0.35, 0.0
                else:
                    v_cmd = 0.0
                    w_cmd = 0.0 if saw_barrier_rejection else 1.6 * avoid_dir
            else:
                d_mouth = max(0.0, blx - ramp_x_ax)
                if par_active:
                    if abs(h_err) > math.radians(12.0):
                        v_cmd = 0.05
                        w_cmd = max(-2.8, min(2.8, 4.4 * h_err))
                    elif in_staging:
                        v_cmd = min(v_max_hw, 0.68)
                        w_cmd = max(-2.6, min(2.6, 4.2 * h_err))
                    elif e_lat <= 0.04 and abs(h_err) < math.radians(8.0) and s_robot >= latched_s_first + 0.05:
                        v_cmd = min(v_max_hw, 0.68)
                        w_cmd = max(-2.6, min(2.6, 4.4 * h_err))
                    elif s_robot >= latched_s_first - 0.48:
                        v_cmd = 0.30
                        w_cmd = max(-2.6, min(2.6, 4.4 * h_err))
                    else:
                        v_cmd = v_cruise_hw
                        w_cmd = max(-2.6, min(2.6, 4.4 * h_err))
                elif abs(b_bearing) > math.radians(38.0):
                    v_cmd = -0.22 if b_dist < 0.48 else 0.0
                    if abs(b_bearing) > math.radians(135.0):
                        w_cmd = 2.2 * avoid_dir
                    else:
                        w_cmd = 2.2 if b_bearing > 0 else -2.2
                else:
                    if eff_net_lx is not None and barrier_min is not None and barrier_min <= 0.28:
                        v_cmd = 0.14
                    elif barrier_min is not None and barrier_min <= 0.24:
                        v_cmd = v_slow_hw
                    elif barrier_min is not None and barrier_min <= 0.50:
                        v_cmd = v_slow_hw + ((barrier_min - 0.24) / 0.26) * (0.52 - v_slow_hw)
                    elif d_mouth <= 0.26:
                        v_cmd = 0.34
                    elif d_mouth < 0.72:
                        v_cmd = 0.34 + ((d_mouth - 0.26) / 0.46) * (v_max_hw - 0.34)
                    else:
                        v_cmd = v_max_hw
                    w_cmd = max(-2.8, min(2.8, 3.6 * b_bearing))
        elif phase == "dwell":
            phase_t += dt
            in_corner_wedge = (kw_l and kw_r) or (
                tof_l is not None and tof_r is not None and max(tof_l, tof_r) < 0.34 and abs(tof_l - tof_r) < 0.14
            )
            creep_lim = 1.15 if in_corner_wedge else 0.68
            if not active_obs and intake_count > dwell_start and saw_barrier_rejection:
                # Immediately back clear of barrier (e.g. N1 net after picking court-side ball -> 0 net snags!)
                phase, phase_t = "reverse", 0.20
                need_stepout = False
                zero_gain_passes = 0
                v_cmd, w_cmd = -0.50, 0.0
            else:
                if active_obs:
                    # Single-ball dwell aiming (never aim at midpoint of a corner post between 2 balls!)
                    near_d = min(active_obs, key=lambda it: math.hypot(it[0] - rx, it[1] - ry))
                    dlx, dly = _w2l(rx, ry, rth, near_d[0], near_d[1])
                    d_bear = math.atan2(dly, max(0.08, dlx))
                    dwell_w = max(-1.8, min(1.8, 3.8 * d_bear))
                elif tof_l is not None and tof_r is not None:
                    dwell_w = max(-0.9, min(0.9, 3.2 * (tof_l - tof_r)))
                else:
                    dwell_w = 0.0
                if phase_t < 0.14:
                    v_cmd = 0.18
                    w_cmd = max(-1.2, min(1.2, dwell_w))
                elif phase_t < creep_lim:
                    v_cmd = 0.30 if in_corner_wedge else 0.20
                    w_cmd = dwell_w
                else:
                    v_cmd = w_cmd = 0.0
                close_other = any(
                    0.24 <= _w2l(rx, ry, rth, ob[0], ob[1])[0] <= 0.62 and abs(_w2l(rx, ry, rth, ob[0], ob[1])[1]) <= 0.21
                    for ob in active_obs
                )
                done_early = (
                    intake_count > dwell_start
                    and not close_other
                    and (phase_t >= (0.68 if in_corner_wedge else 0.22))
                )
                if phase_t >= creep_lim + 0.06 or done_early:
                    phase, phase_t = "reverse", 0.0
                    if intake_count == dwell_start:
                        need_stepout = True
                        zero_gain_passes += 1
                    else:
                        need_stepout = False
                        zero_gain_passes = 0
        elif phase == "reverse":
            phase_t += dt
            v_cmd, w_cmd = -0.68, 0.0
            if phase_t >= (0.44 if need_stepout else 0.48):
                if not active_obs and saw_barrier_rejection:
                    phase = "chase"
                else:
                    phase = "stepout_turn" if need_stepout else "realign"
                phase_t = 0.0
                passes += 1
                turn_retries = 0
        elif phase == "stepout_turn":
            phase_t += dt
            v_cmd, w_cmd = 0.0, 3.2 * avoid_dir
            if phase_t >= 0.36:
                phase, phase_t = "stepout_fwd", 0.0
        elif phase == "stepout_fwd":
            phase_t += dt
            v_cmd, w_cmd = 0.72, 0.0
            if phase_t >= 0.36 or (tof_min is not None and tof_min < 0.34):
                need_stepout = False
                phase, phase_t = "realign", 0.0
        elif phase == "realign":
            phase_t += dt
            if not active_obs:
                if saw_barrier_rejection:
                    phase, phase_t = "chase", 0.0
                else:
                    v_cmd, w_cmd = 0.0, 2.4 * avoid_dir
                    if phase_t > 1.4:
                        phase, phase_t = "chase", 0.0
            elif abs(b_bearing) < math.radians(10.0) or phase_t > 1.0:
                phase, phase_t = "chase", 0.0
            else:
                v_cmd, w_cmd = 0.0, max(-3.4, min(3.4, 4.6 * b_bearing))

        w_cmd = max(-w_max_hw, min(w_max_hw, w_cmd))

        # Differential drive integration with exact JSON v2.1 traction limit (18.0 N)
        c_th, s_th = math.cos(rth), math.sin(rth)
        v_fwd = rvx * c_th + rvy * s_th
        kp = 58.0 if phase == "dwell" else 36.0
        f_drv = max(-max_drive_n, min(max_drive_n, (v_cmd - v_fwd) * kp))
        t_drv = max(-5.0, min(5.0, (w_cmd - romega) * 3.2))
        fx_tot, fy_tot, tz_tot = f_drv * c_th, f_drv * s_th, t_drv

        # --- Breakaway HDPE Blades (304 SS torsion spring + mu=0.15 rotational+translational slip + 58 deg hard stop) ---
        kw_l = kw_r = False
        blade_segs = []
        max_arm_force_tick = 0.0
        for side, tip0 in ((1.0, tip_l), (-1.0, tip_r)):
            p0 = (root_x, side * root_y)
            l_arm = math.hypot(tip0[0] - p0[0], tip0[1] - p0[1])
            samples = [
                (p0[0] + f * (tip0[0] - p0[0]), p0[1] + f * (tip0[1] - p0[1]))
                for f in (0.25, 0.50, 0.72, 0.88, 1.0)
            ]
            target_h = 0.0
            cn = (0.0, 0.0)
            cpt = (0.0, 0.0)
            hard_stop = False
            near_barrier = (rx > -0.55) or (has_y and ry > -0.55) or (len(posts) > 0 and rx > -0.65 and ry > -0.65)
            if near_barrier:
                for dtry in range(0, int(max_tuck_deg) + 2, 2):
                    rad = math.radians(min(dtry, max_tuck_deg))
                    a = side * rad
                    wp = 0.0
                    for pt0 in samples:
                        pr = _rot(pt0, p0, a)
                        wx, wy = _l2w(rx, ry, rth, pr[0], pr[1])
                        pen, nx, ny = wall_pen(wx, wy)
                        if pen > wp:
                            wp, cn, cpt = pen, (nx, ny), (wx, wy)
                    if wp <= 0.001:
                        target_h = rad
                        break
                    target_h = math.radians(max_tuck_deg)
                    if dtry >= max_tuck_deg:
                        hard_stop = True

            cur_h = hinge_l if side > 0 else hinge_r
            new_h = target_h if target_h > cur_h else cur_h + (target_h - cur_h) * 0.22
            if side > 0:
                hinge_l = new_h
            else:
                hinge_r = new_h
            if new_h > max_tuck:
                max_tuck = new_h

            if target_h > 0.005:
                f_spr = (k_pre + k_spr * new_h) / max(0.05, l_arm)
                max_arm_force_tick += f_spr
                if f_spr > max_spring_f:
                    max_spring_f = f_spr
                nx, ny = cn
                fx_tot += f_spr * nx
                fy_tot += f_spr * ny
                # Exact rotational + translational tangential blade-on-fence slip friction (mu=0.15)
                tx_f, ty_f = -ny, nx
                rcx, rcy = cpt[0] - rx, cpt[1] - ry
                v_pt_x = rvx - romega * rcy
                v_pt_y = rvy + romega * rcx
                vt = v_pt_x * tx_f + v_pt_y * ty_f
                if abs(vt) > 1e-3:
                    f_fric = mu_blade * f_spr
                    sgn = 1.0 if vt > 0.0 else -1.0
                    ffx, ffy = -f_fric * sgn * tx_f, -f_fric * sgn * ty_f
                    fx_tot += ffx
                    fy_tot += ffy
                    tz_tot += rcx * ffy - rcy * ffx
                # Exact 1.0 torque arm (zero fudge factor)
                tz_tot += rcx * (f_spr * ny) - rcy * (f_spr * nx)

            # Pure 1-bit binary KW11-3Z switch (>= 15.0 deg; ZERO continuous angle leak!)
            if new_h >= kw_trig_rad:
                if side > 0:
                    kw_l = True
                else:
                    kw_r = True

            a = side * new_h
            if hard_stop:
                for pt0 in samples:
                    pr = _rot(pt0, p0, a)
                    wx, wy = _l2w(rx, ry, rth, pr[0], pr[1])
                    pen, nx, ny = wall_pen(wx, wy)
                    if pen > 0.0:
                        rx += nx * pen
                        ry += ny * pen
                        vn = rvx * nx + rvy * ny
                        if vn < 0.0:
                            rvx -= 1.05 * vn * nx
                            rvy -= 1.05 * vn * ny
            blade_segs.append((_l2w(rx, ry, rth, *p0), _l2w(rx, ry, rth, *_rot(tip0, p0, a))))

        rvx += (fx_tot / mass) * dt
        rvy += (fy_tot / mass) * dt
        romega += (tz_tot / iz) * dt
        v_lat = -rvx * s_th + rvy * c_th
        lat_drag = max(-28.0, min(28.0, -v_lat * 30.0))
        rvx += (-lat_drag * s_th / mass) * dt
        rvy += (lat_drag * c_th / mass) * dt
        rx += rvx * dt
        ry += rvy * dt
        rth += romega * dt

        if phase == "dwell" and v_cmd > 0.15 and math.hypot(rvx, rvy) < 0.015 and max_arm_force_tick >= max_drive_n * 0.9:
            stall_timer += dt
            if stall_timer > 0.40:
                stalled = True
        else:
            stall_timer = 0.0

        # Non-oracle odometry/IMU stall detector (replaces phys_hit oracle!)
        if phase == "chase" and v_cmd > 0.12 and math.hypot(rvx, rvy) < 0.025:
            ctrl_stall_t += dt
        else:
            ctrl_stall_t = 0.0

        # Rigid hull physical collision (physics-only; NEVER exposed to controller!)
        phys_hit = False
        for lx, ly in rigid_pts:
            wx, wy = _l2w(rx, ry, rth, lx, ly)
            if wx > 0.0:
                rx -= wx
                if rvx > 0:
                    rvx = -0.05 * rvx
                phys_hit = True
            if has_y and wy > 0.0:
                ry -= wy
                if rvy > 0:
                    rvy = -0.05 * rvy
                phys_hit = True
            for pcx, pcy, prad in posts:
                pdx, pdy, pp = _circle_push(wx, wy, pcx, pcy, prad)
                if pp > 0:
                    rx += pdx
                    ry += pdy
                    phys_hit = True

        # Ground-truth audit metrics only
        any_c = phys_hit or kw_l or kw_r
        if any_c and not in_contact:
            wall_bumps += 1
            if has_net and intake_count >= valid_n:
                net_snags += 1
        in_contact = any_c

        # Controller contact trigger: ONLY binary KW11-3Z switches + odometry stall!
        if par_active:
            ctrl_kw_hit = (kw_r if par_side > 0 else kw_l) or (ctrl_stall_t > 0.35)
        else:
            ctrl_kw_hit = kw_l or kw_r or (ctrl_stall_t > 0.35)

        if phase == "realign" and (kw_l or kw_r) and turn_retries < 2:
            turn_retries += 1
            avoid_dir = -1.0 if kw_l else 1.0
            phase, phase_t = "reverse", 0.42
        if phase == "chase" and ctrl_kw_hit:
            ctrl_stall_t = 0.0
            if kw_l and not kw_r:
                avoid_dir = -1.0
            elif kw_r and not kw_l:
                avoid_dir = 1.0
            if (blx - ramp_x_ax) <= 0.50:
                phase, phase_t = "dwell", 0.0
                dwell_start = intake_count
            else:
                need_stepout = True
                phase, phase_t = "reverse", 0.0

        # --- Ball-to-Ball, Breakaway Blade, Solid Body Polygon, Fence & 3D Flap Physics ---
        active = [b for b in balls if b[4] == 0.0 and b[5] == 0.0]
        for i in range(len(active)):
            for j in range(i + 1, len(active)):
                b1, b2 = active[i], active[j]
                dx, dy = b2[0] - b1[0], b2[1] - b1[1]
                d = math.hypot(dx, dy)
                if 1e-6 < d < 2.0 * BALL_R:
                    nx, ny = dx / d, dy / d
                    ov = 0.5 * (2.0 * BALL_R - d)
                    b1[0] -= nx * ov; b1[1] -= ny * ov
                    b2[0] += nx * ov; b2[1] += ny * ov
                    rvn = (b2[2] - b1[2]) * nx + (b2[3] - b1[3]) * ny
                    if rvn < 0.0:
                        imp = -0.5 * 1.45 * rvn
                        b1[2] -= imp * nx; b1[3] -= imp * ny
                        b2[2] += imp * nx; b2[3] += imp * ny

        c_th, s_th = math.cos(rth), math.sin(rth)
        body_poly_world = [_l2w(rx, ry, rth, px, py) for px, py in body_poly_local]
        for b in active:
            bx, by, bvx, bvy = b[0], b[1], b[2], b[3]
            if b[6] == 0.0:
                for (ax, ay), (bx_s, by_s) in blade_segs:
                    cx, cy, d = _closest_seg(bx, by, ax, ay, bx_s, by_s)
                    if d < BALL_R + 0.003:
                        nx = (bx - cx) / max(1e-6, d)
                        ny = (by - cy) / max(1e-6, d)
                        pen = (BALL_R + 0.003) - d
                        bx += nx * pen; by += ny * pen
                        vwx = rvx - romega * (cy - ry)
                        vwy = rvy + romega * (cx - rx)
                        vr = (bvx - vwx) * nx + (bvy - vwy) * ny
                        if vr < 0.0:
                            bvx -= 1.06 * vr * nx
                            bvy -= 1.06 * vr * ny
                # Solid robot body + wheels polygon (balls NEVER ghost through chassis!)
                lxb, lyb = _w2l(rx, ry, rth, bx, by)
                if -0.26 <= lxb <= 0.46 and abs(lyb) <= 0.26:
                    bx, by, bvx, bvy = _push_ball_out_of_poly_world(
                        bx, by, bvx, bvy, body_poly_world, rx, ry, rvx, rvy, romega,
                        radius=BALL_R, restitution=0.08, tang_damp=0.14,
                    )

                bx += bvx * dt
                by += bvy * dt
                spd = math.hypot(bvx, bvy)
                if spd > 1e-4:
                    dec = min(spd, 1.25 * dt)
                    bvx -= (bvx / spd) * dec
                    bvy -= (bvy / spd) * dec
                if bottom_gap:
                    if bx > -BALL_R + 0.012:
                        if bvx > 0.32 or bx > 0.025:
                            b[5] = 1.0
                        else:
                            bvx += (-38.0 * (bx - (-BALL_R + 0.012))) * dt
                elif bx > -BALL_R:
                    pen = bx - (-BALL_R)
                    if pen > 0.012:
                        bx = -BALL_R + 0.012; bvx = -0.20 * abs(bvx)
                    else:
                        bvx += (-180.0 * pen - 6.0 * bvx) * dt
                if has_y and by > -BALL_R:
                    pen = by - (-BALL_R)
                    if pen > 0.012:
                        by = -BALL_R + 0.012; bvy = -0.20 * abs(bvy)
                    else:
                        bvy += (-180.0 * pen - 6.0 * bvy) * dt
                for pcx, pcy, prad in posts:
                    pdx, pdy, pp = _circle_push(bx, by, pcx, pcy, prad + BALL_R)
                    if pp > 0.0:
                        bx += pdx; by += pdy; bvx *= 0.4; bvy *= 0.4
                lx, ly = _w2l(rx, ry, rth, bx, by)
                if belt_on and b[5] == 0.0:
                    act = v9.evaluate_3d_flap_interaction(lx, ly)
                    if act == "capture":
                        b[4] = 1.0
                    elif act == "rear_slap":
                        v_rel_fwd = (bvx - rvx) * c_th + (bvy - rvy) * s_th
                        if v_fwd > 0.36 and lx > x_hook + 0.010 and v_rel_fwd < 0.36:
                            bvx += 0.48 * c_th * dt * 10
                            bvy += 0.48 * s_th * dt * 10
            b[0], b[1], b[2], b[3] = bx, by, bvx, bvy

        if trace_out is not None and (step_i % 8 == 0):
            trace_out.append({
                "t": round(t, 2),
                "x": round(rx, 4),
                "y": round(ry, 4),
                "th": round(rth, 4),
                "hl": round(hinge_l, 3),
                "hr": round(hinge_r, 3),
                "kl": int(kw_l),
                "kr": int(kw_r),
                "b": int(belt_on),
                "ph": phase,
                "tl": None if tof_l is None else round(tof_l, 3),
                "tr": None if tof_r is None else round(tof_r, 3),
                "rd": None if radar_dist is None else round(radar_dist, 3),
                "bl": [[round(bb[0], 3), round(bb[1], 3), int(bb[4]), int(bb[5]), int(bb[6])] for bb in balls],
            })

    return V9TrialResult(
        scenario, angle_deg, int(sum(1 for b in balls if b[4] > 0)), valid_n,
        int(sum(1 for b in balls if b[5] > 0)), passes, round(max_t, 2),
        round(math.degrees(max_tuck), 1), wall_bumps, rejected_outside,
        net_snags, round(max_spring_f, 2), stalled,
    )


def benchmark_v9_top_models(
    seeds: Tuple[int, ...] = (0, 1000, 2000),
    model_names: Tuple[str, ...] = (
        "RTMDet-Tiny 512 (Hybrid)",
        "YOLOX-Tiny 512 (Hybrid)",
        "YCbCr-320 (Classical)",
    ),
) -> List[Dict]:
    """3-seed closed-loop verification of top vision models on V9-G3* (Dry 3.5 kg & Full 6.4 kg)."""
    selected = [m for m in CANDIDATE_MODELS if m.name in model_names]
    w_cases = [
        ("W1_fence_line4", 45, False, False),
        ("W1_fence_line4", 65, True, False),
        ("W1_fence_line4", 85, False, True),
        ("W2_corner_pile4", 30, False, False),
        ("W2_corner_pile4", 45, True, False),
        ("W2_corner_pile4", 60, True, True),
        ("W3_corner_post3", 35, False, False),
        ("W3_corner_post3", 45, True, True),
        ("W3_corner_post3", 55, False, False),
        ("W4_fence_gap3", 25, False, False),
        ("W4_fence_gap3", 45, True, True),
    ]
    rows: List[Dict] = []
    for m in selected:
        therm = measure_thermal_and_safety(m)
        w_picked = w_total = 0
        seed_pcts: List[float] = []
        w_times: List[float] = []
        w5_hits = n1_hits = 0
        o_picked = o_total = 0
        for s_i, s_off in enumerate(seeds):
            sp = st = 0
            for idx, (sc, ang, full, hot) in enumerate(w_cases):
                h_scale = therm["hot_fps_scale"] if hot else 1.0
                r = run_v9_trial(
                    sc, ang, full_load=full, model=m,
                    seed=100 + s_off + idx, hot_fps_scale=h_scale,
                )
                sp += r.picked; st += r.total
                w_times.append(r.time_sec)
            w_picked += sp; w_total += st
            seed_pcts.append(100.0 * sp / st)

            w5 = run_v9_trial("W5_outside_fence", 0, full_load=(s_i % 2 == 1), model=m, seed=200 + s_i)
            if w5.rejected_outside and w5.wall_bumps == 0:
                w5_hits += 1

            n1 = run_v9_trial("N1_net_stealth", 20, full_load=(s_i % 2 == 1), model=m, seed=250 + s_i)
            if n1.picked == 1 and n1.net_snags == 0 and n1.rejected_outside:
                n1_hits += 1

            o1a = run_v9_trial("O1_open_scoop4", 0, full_load=False, model=m, seed=300 + s_i)
            o1b = run_v9_trial("O1_open_scoop4", 15, full_load=True, model=m, seed=350 + s_i, hot_fps_scale=therm["hot_fps_scale"])
            o_picked += o1a.picked + o1b.picked
            o_total += o1a.total + o1b.total

        n_seeds = len(seeds)
        wall_rate = w_picked / w_total
        wall_std = statistics.stdev(seed_pcts) if len(seed_pcts) > 1 else 0.0
        w5_rate = w5_hits / n_seeds
        n1_rate = n1_hits / n_seeds
        o_rate = o_picked / o_total
        avg_t = sum(w_times) / len(w_times)
        speed_norm = max(0.0, min(1.0, (20.0 - avg_t) / 14.0))

        person_ok = 1.0 if (m.has_person_net_head and therm["p95_stop_ms"] <= 150.0) else 0.0
        crit35_ok = max(0.0, 1.0 - (therm["critical_35_sec"] / 600.0))
        crit36_ok = max(0.0, 1.0 - (therm["critical_36_sec"] / 1800.0))
        headroom35_ok = max(0.0, min(1.0, (47.0 - therm["peak_temp_35_c"]) / 1.0))
        therm_ok = 0.50 * crit35_ok + 0.35 * crit36_ok + 0.15 * headroom35_ok
        ane_duty = m.ane_ms_est * max(1.0, m.coreml_hz)
        ane_eff = max(0.0, min(1.0, (120.0 - ane_duty) / 100.0))
        weights_ok = 1.0 if m.weights_license in ("Apache-2.0", "MIT") else 0.45

        wall_score = 65.0 * (0.68 * wall_rate + 0.12 * speed_norm + 0.10 * w5_rate + 0.10 * n1_rate)
        open_score = 20.0 * o_rate
        safety_score = 15.0 * (0.40 * person_ok + 0.35 * therm_ok + 0.15 * ane_eff + 0.10 * weights_ok)
        total_score = wall_score + open_score + safety_score
        if not m.has_person_net_head:
            total_score *= 0.60

        rows.append({
            "model": m,
            "therm": therm,
            "wall_picked": w_picked,
            "wall_total": w_total,
            "wall_pct": 100.0 * wall_rate,
            "wall_std": wall_std,
            "avg_w_time": avg_t,
            "w5_hits": w5_hits,
            "n1_hits": n1_hits,
            "n_seeds": n_seeds,
            "open_pct": 100.0 * o_rate,
            "total_score": total_score,
        })
    rows.sort(key=lambda r: r["total_score"], reverse=True)
    return rows


def main() -> None:
    suite = [
        ("W1_fence_line4", (0, 25, 45, 65, 85)),
        ("W2_corner_pile4", (15, 30, 45, 60, 75)),
        ("W3_corner_post3", (20, 35, 45, 55, 70)),
        ("W4_fence_gap3", (25, 45)),
        ("W5_outside_fence", (0,)),
        ("N1_net_stealth", (20,)),
        ("O1_open_scoop4", (0, 15)),
    ]
    print("=" * 124)
    print("TennisBot V9-G3* Apex-Peak (JSON v2.1) — Zero-Oracle Physics Suite (Dry 3.50 kg vs Full 6.40 kg)")
    print("=" * 124)
    for label, full in [("DRY  (3.50 kg, Iz=0.072)", False), ("FULL (6.40 kg, Iz=0.128)", True)]:
        print(f"\n--- {label} ---")
        tot_p = tot_b = 0
        for sc, angles in suite:
            parts = []
            for ang in angles:
                r = run_v9_trial(sc, ang, full_load=full)
                tot_p += r.picked; tot_b += r.total
                if sc == "W5_outside_fence":
                    parts.append(f"{ang}°:rej={r.rejected_outside},b={r.wall_bumps}({r.time_sec:.1f}s)")
                elif sc == "N1_net_stealth":
                    parts.append(f"{ang}°:{r.picked}/{r.total},snag={r.net_snags},rej={r.rejected_outside}({r.time_sec:.1f}s)")
                elif sc == "W4_fence_gap3":
                    parts.append(f"{ang}°:{r.picked}/{r.total},u={r.pushed_under}({r.passes}p,{r.time_sec:.1f}s)")
                else:
                    parts.append(f"{ang}°:{r.picked}/{r.total}({r.passes}p,{r.time_sec:.1f}s,b={r.wall_bumps})")
            print(f"  {sc:18s} | " + "  ".join(parts))
        print(f"  TOTAL PICKED: {tot_p}/{tot_b}")

    print("\n" + "=" * 124)
    print("V9-G3* N1_net_stealth Radar + Vision Audit (RTMDet-Tiny 512 Hybrid vs YCbCr-320)")
    print("=" * 124)
    for mname in ("RTMDet-Tiny 512 (Hybrid)", "YCbCr-320 (Classical)"):
        m = next(x for x in CANDIDATE_MODELS if x.name == mname)
        for label, full in [("Dry", False), ("Full", True)]:
            r = run_v9_trial("N1_net_stealth", 20, full_load=full, model=m, seed=250)
            print(f"  {mname:26s} ({label:4s}) | picked={r.picked}/{r.total} net_snags={r.net_snags} rej={r.rejected_outside} t={r.time_sec:.2f}s")

    print("\n" + "=" * 124)
    print("V9-G3* 3-Seed Closed-Loop Top-Model Verification (Dry 3.5 kg + Full 6.4 kg)")
    print("=" * 124)
    print(f"{'Rank':<4} | {'Model':<26} | {'Wall/Cnr (3-seed)':<19} | {'AvgT':>5} | {'W5':>3} | {'N1':>3} | {'Open':>4} | {'35C/36C Crit':>12} | {'SCORE':>5}")
    print("-" * 124)
    rows = benchmark_v9_top_models(seeds=(0, 1000, 2000))
    for i, r in enumerate(rows, 1):
        m: VisionModelSpec = r["model"]
        th = r["therm"]
        ctag = f"{th['critical_35_sec']:4.0f}s/{th['critical_36_sec']:4.0f}s"
        print(
            f"#{i:<3} | {m.name:<26} | "
            f"{r['wall_picked']:3d}/{r['wall_total']:3d} ({r['wall_pct']:4.1f}±{r['wall_std']:3.1f}%) | "
            f"{r['avg_w_time']:4.1f}s | {r['w5_hits']}/{r['n_seeds']} | {r['n1_hits']}/{r['n_seeds']} | "
            f"{r['open_pct']:3.0f}% | {ctag:>12} | {r['total_score']:5.1f}"
        )


if __name__ == "__main__":
    main()
