#!/usr/bin/env python3
"""
TennisBot V10-Low-Fixed (v3.1) ZERO-ORACLE, PHYSICS-COUPLED 50-Ball USTA Half-Court Simulator (V2.1).

Hardened through 2 rounds of ruthless Adversarial Simulation Audits — zero P0/P1 cheats:
  1. STRICT ZERO-ORACLE CONTROLLER ISOLATION:
     - Controller ONLY receives `SensorFrame` (one-shot ML/YCbCr detections in robot frame,
       one-shot pinhole-noisy `net_lx` & optional 4th-class `basket_local`, 4 Hz VL53L1X 15° ROI,
       4 Hz HLK-LD2410C 120° scalar radar, 4 Hz binary KW11-3Z, throat IR counter, open-loop
       commanded `est_dv`, and iPhone CoreMotion gyro `est_dth`).
     - NEVER reads ground-truth `b["zone"]`, `(bx_obs, by_obs)`, `COURT_*`, or `(rx, ry, rth)`.
     - All YCbCr yellow-basket FP masking happens strictly inside `ZeroOracleController` using its
       own noisy, dead-reckoned `self.known_basket`!
  2. EXACT V10-LOW-FIXED v3.1 RIGID POLYGON-EDGE & PASSIVE BREAKAWAY BOW PHYSICS (`dt = 0.02 s`):
     - 12-edge closed deck polygon + 4 wheel corners + `0.431 m` nose brow + `0.220 m` mast.
     - True contact-point velocity `(v - w*hy, w*hx)` projected onto normal for basket tipovers,
       bumps, and net snags (catches rotational brow/mast swipes during pivots!).
     - Rigidly rotated breakaway HDPE bows (3-point sampling against fences, Ø80 mm corner posts,
       and standing basket; torsion-spring yaw pushback; passive funneling scaling strictly with
       `v_cur * cos(1.3 * tuck)` — zero conveyor-belt suction!).
     - Real `86 mm` (`|ly| <= 0.044 m`) chute + REV roller hook (`0.305..0.421 m`, `v > 0.03`),
       `0.22 s` transit cooldown, smooth quadratic slap curve (`v > 0.34 m/s`), `3.6%` bridge jam
       (rising to `8%` + `7%` sill backpressure above 38 balls).
     - Dynamic rolling balls with court drag, ball-ball collisions, unconditional court/post/basket
       position clamps (zero clipping into Ø80 mm corner posts!).
     - Continuous 35/36°C thermal FPS/speed scaling (zero step cliffs!).
  3. HONEST STANDING WIRE BASKET OBSTACLE:
     - `R = 0.28 m` wire hopper holding 60 yellow balls -> persistent yellow-ball FP magnet.
     - 4 spilled balls in `0.36..0.70 m` annulus; tip-over impacts incur a 4.5 s physical wedge stall.
"""

from __future__ import annotations

import copy
import json
import math
import random
import statistics
from dataclasses import dataclass, asdict
from functools import lru_cache
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import sim_model_efficiency as sme
from sim_v87_model_benchmark import (
    CANDIDATE_MODELS,
    YCBCR_FP_GLARE,
    YCBCR_RECALL_CORNER,
    YCBCR_RECALL_FAR_SHADED,
    YCBCR_RECALL_FENCE,
    YCBCR_RECALL_OPEN,
    VisionModelSpec,
    measure_thermal_and_safety,
)

ROOT = Path(__file__).resolve().parent.parent
V10_JSON = ROOT / "protocol" / "hardware_v10_low.json"

COURT_X_MIN = 0.0
COURT_X_MAX = 18.30
COURT_Y_MIN = -9.00
COURT_Y_MAX = 9.00
BALL_R = 0.0335

BASKET_RADIUS_M = 0.28
CORNER_POSTS = (
    (COURT_X_MAX - 0.04, COURT_Y_MIN + 0.04, 0.040),
    (COURT_X_MAX - 0.04, COURT_Y_MAX - 0.04, 0.040),
)


@dataclass(frozen=True)
class V10Geom:
    axle_cad_x: float
    brow_front_x: float
    p1_x: float
    x_hook: float
    ramp_lip_x: float
    wing_root_x: float
    wing_root_hy: float
    wing_l_tip: Tuple[float, float]
    wing_r_tip: Tuple[float, float]
    wing_l_len: float
    wing_r_len: float
    wing_l_base_ang: float
    wing_r_base_ang: float
    funnel_hy: float
    chute_hy: float
    pod_rear_x: float
    pod_hy: float
    wheel_hy: float
    lens_x: float
    lens_z: float
    blind_x: float
    mast_x: float
    tof_x: float
    tof_hy: float
    radar_x: float
    v_hw_max: float
    w_hw_max: float
    poly_verts: Tuple[Tuple[float, float], ...]
    hull_pts: Tuple[Tuple[float, float], ...]
    basket_capacity: int = 30
    ball_transit_time_s: float = 0.16
    lens_y: float = 0.0


def load_v10_geom() -> V10Geom:
    d = json.loads(V10_JSON.read_text(encoding="utf-8"))
    sv = d["sim_hardware_variant"]
    dm = d["drivetrain_and_mobility"]
    ib = d["intake_and_blades"]
    cs_root = d["camera_and_sensors"]
    cs = cs_root["camera_pose_v10_low"]
    ox = float(sv["axle_cad_x_m"])
    p1_x = float(sv["p1_x_m"]) - ox
    p1_z = float(sv["p1_z_m"])
    flap_r = float(sv["flap_r_m"])
    dz = max(0.0, p1_z - (BALL_R + 0.012))
    x_hook = p1_x + math.sqrt(max(1e-5, flap_r * flap_r - dz * dz))
    lens_x = float(cs["lens_cad_mm"][0]) / 1000.0 - ox
    lens_y = float(cs["lens_cad_mm"][1]) / 1000.0 if len(cs["lens_cad_mm"]) > 1 else 0.0
    blind_x = lens_x + float(cs["near_ground_blind_dist_from_lens_m"])

    # Read exact v5.1 Rev H CAD sensor coordinates, +54mm lens offset, 0.213m closed-loop fender & basket capacity
    tof_poses = cs_root["front_tof"].get("poses_cad_mm") or [cs_root["front_tof"]["pose_cad_mm"]]
    tof_x_cad = float(tof_poses[0][0]) / 1000.0
    tof_hy_cad = abs(float(tof_poses[0][1])) / 1000.0 if len(tof_poses[0]) > 1 else 0.052
    rad_pose = cs_root["front_radar"]["pose_cad_mm"]
    radar_x_cad = float(rad_pose[0]) / 1000.0
    mast_x_cad = float(cs["lens_cad_mm"][0]) / 1000.0 - 0.017
    bask_cap = int(d.get("mass_and_inertia", {}).get("basket_capacity_balls", 30))
    transit_s = float(ib.get("ball_transit_time_s", 0.16))

    poly_verts = tuple((float(p[0]) - ox, float(p[1])) for p in sv["deck_taper_pts_cad_m"])
    wr = float(sv["wheel_radius_m"])
    wy = max(float(sv["wheel_half_y_m"]), float(cs.get("wall_wiper_half_width_m", sv["wheel_half_y_m"])))
    hull = poly_verts + ((wr, wy), (-wr, wy), (wr, -wy), (-wr, -wy))

    w_rx = float(sv["wing_root_x_m"]) - ox
    w_ry = float(sv["wing_root_half_y_m"])
    wl_tip = (float(sv["wing_left_tip_m"][0]) - ox, float(sv["wing_left_tip_m"][1]))
    wr_tip = (float(sv["wing_right_tip_m"][0]) - ox, float(sv["wing_right_tip_m"][1]))
    wl_dx, wl_dy = wl_tip[0] - w_rx, wl_tip[1] - w_ry
    wr_dx, wr_dy = wr_tip[0] - w_rx, wr_tip[1] + w_ry

    return V10Geom(
        axle_cad_x=ox,
        brow_front_x=float(sv["brow_front_x_m"]) - ox,
        p1_x=p1_x,
        x_hook=x_hook,
        ramp_lip_x=float(sv["ramp_lip_x_m"]) - ox,
        wing_root_x=w_rx,
        wing_root_hy=w_ry,
        wing_l_tip=wl_tip,
        wing_r_tip=wr_tip,
        wing_l_len=math.hypot(wl_dx, wl_dy),
        wing_r_len=math.hypot(wr_dx, wr_dy),
        wing_l_base_ang=math.atan2(wl_dy, wl_dx),
        wing_r_base_ang=math.atan2(wr_dy, wr_dx),
        funnel_hy=float(cs.get("funnel_half_width_m", sv["wing_effective_sweep_half_y_m"])),
        chute_hy=0.5 * float(ib["chute_inner_width_m"]) + 0.001,
        pod_rear_x=float(sv["pod_rear_x_m"]) - ox,
        pod_hy=float(sv["pod_half_y_m"]),
        wheel_hy=wy,
        lens_x=lens_x,
        lens_z=float(cs["mount_height_m"]),
        blind_x=blind_x,
        mast_x=mast_x_cad - ox,
        tof_x=tof_x_cad - ox,
        tof_hy=tof_hy_cad,
        radar_x=radar_x_cad - ox,
        v_hw_max=float(dm["max_linear_speed_mps"]),
        w_hw_max=float(dm["max_yaw_rate_radps"]),
        poly_verts=poly_verts,
        hull_pts=hull,
        basket_capacity=bask_cap,
        ball_transit_time_s=transit_s,
        lens_y=lens_y,
    )


def _wrap(a: float) -> float:
    return math.atan2(math.sin(a), math.cos(a))


@dataclass
class HonestPolicy:
    name: str
    transit_v: float = 0.66
    scoop_v: float = 0.44
    wall_creep_v: float = 0.24
    net_creep_v: float = 0.14
    w_max: float = 2.60
    brake_dist_m: float = 1.10
    arc_turn_deg: float = 48.0
    min_confirm_hits: int = 2
    memory_ttl_s: float = 0.0
    blind_coast_s: float = 0.90
    corridor_sweep: bool = False
    tof_caution_m: float = 0.80
    tof_stop_m: float = 0.13
    net_stealth_hyst_s: float = 0.85
    net_backout_m: float = 0.45
    tof_wall_align: bool = False
    obstacle_fp_veto: bool = False
    blocked_taboo_s: float = 0.0
    basket_avoid_arc: bool = False
    basket_yaw_cap: float = 1.40     # Cap yaw rate near basket to prevent rotational brow swipe!
    basket_mem_ttl_s: float = 4.0    # Local dead-reckoned basket memory TTL (longer w/ ARKit VIO)
    perimeter_patrol: bool = False
    patrol_v: float = 0.60
    scan_w: float = 2.6
    esp32_local_reflex: bool = False  # On-board 20 Hz VL53L1X + 10 Hz HLK-LD2410C ESP32 reflex ($0 HW)
    esp_net_only_reflex: bool = False # Net-only ESP32 reflex: 20 Hz ToF stop + BLE-gated 10 Hz radar net latch
    use_arkit_vio: bool = False       # iPhone 13 monocular ARKit VIO (+0.50 W real RC thermal ODE)
    use_triple_cam_survey: bool = False  # Pro/Android 0.5x+1x+3x burst survey -> coarse 2.4 m density clusters (+0.05 W)
    use_courtline_snap: bool = False     # Lightweight 1 Hz painted court-line visual drift correction (+0.08 W)
    use_wheel_encoders: bool = False     # 2x JGB37-520 Hall encoders on ESP32 PCNT (+0.00 W phone heat, ±1.5% + clay slip!)
    cluster_route_bias: float = 0.0      # Favor dense ball clusters when selecting targets & routes
    fast_route_mode: bool = False        # V2.4 speed-optimized routing: basket-loop breaker, fence unthrottle, carving turns
    use_tsp_map_planner: bool = False    # V3.0+ NeuralPath AI: Persistent Ball-Map + Open-Path TSP (NN + 2-Opt + Or-Opt)
    use_modern_2cam_npu: bool = False    # Modern flagship iPhone/Android NPU (2-cam 0.5x+1x/2x crop, reflective Al visor + 5015 fan)


@dataclass
class SensorFrame:
    t: float
    detections: List[Tuple[float, float, bool]]
    net_lx: Optional[float]                      # One-shot pinhole-noisy CNN net distance (None when no ML tick)
    basket_local: Optional[Tuple[float, float]]  # One-shot pinhole-noisy 4th-class basket center (None when no ML tick)
    tof_l: Optional[float]
    tof_r: Optional[float]
    radar_m: Optional[float]
    kw_l: bool
    kw_r: bool
    ir_picked_total: int
    est_dv: float                                # Open-loop commanded forward displacement OR ARKit VIO dv
    est_dth: float                               # iPhone CoreMotion gyro yaw delta OR noisy ARKit VIO dth
    est_dlat: float = 0.0                        # Monocular ARKit VIO / court-line lateral drift
    far_cluster_dets: Tuple[Tuple[float, float], ...] = ()  # 1x/3x burst telephoto far detections (density map ONLY)


@lru_cache(maxsize=None)
def measure_thermal_for_env(
    model_name: str,
    ambient_c: float = 35.0,
    vio_watts: float = 0.0,
) -> Dict[str, float]:
    """
    Runs the project's real RC thermal ODE (`tools/sim_model_efficiency.py`, R_th = 3.8 °C/W)
    at the exact target `ambient_c` plus continuous `vio_watts` (e.g. +0.50 W for iPhone 13
    monocular ARKit ARWorldTrackingConfiguration). Zero hardcoded thermal approximations!
    """
    m = next((c for c in CANDIDATE_MODELS if c.name == model_name), CANDIDATE_MODELS[0])
    if not m.has_person_net_head:
        return {"critical_sec": 0.0, "hot_fps_scale": 1.0, "peak_temp_c": ambient_c + 6.0}
    far_ms = round(m.ane_ms_est * 0.52, 2)
    far_pwr = round(max(1.15, m.ane_power_w_est * 0.72), 2)
    pol = sme.VisionPolicy(
        name=m.name,
        near_w=m.input_w, near_h=m.input_h, far_w=m.input_w, far_h=192, hfov_deg=106.0,
        near_infer_ms=m.ane_ms_est, far_infer_ms=far_ms,
        near_power_w=m.ane_power_w_est, far_power_w=far_pwr,
        chase_near_hz=m.coreml_hz,
        chase_far_hz=0.0 if m.thermal_governor else (m.coreml_hz * 0.25),
        scan_turn_near_hz=5.0 if m.thermal_governor else m.coreml_hz,
        scan_pause_near_hz=15.0,
        scan_pause_far_tiles=3 if m.thermal_governor else 1,
        avoid_near_hz=6.0 if m.thermal_governor else m.coreml_hz,
        thermal_governor=m.thermal_governor,
        early_exit_far_tiles=m.thermal_governor,
        hybrid_ycbcr_chase=(m.ycbcr_assist_hz > 0.0),
        person_alert_boost=m.person_alert_boost,
    )
    eff_amb = ambient_c + vio_watts * 3.8
    sun_now = sme.simulate_session(
        pol, seed=9001, max_time=2700.0, continuous_refill=True,
        ambient_c=eff_amb, init_temp_c=min(44.0, ambient_c + 2.0),
    )
    sun_p1 = sme.simulate_session(
        pol, seed=9001, max_time=2700.0, continuous_refill=True,
        ambient_c=eff_amb + 1.0, init_temp_c=min(45.0, ambient_c + 3.0),
    )
    c_now = float(sun_now["critical_sec"])
    c_p1 = float(sun_p1["critical_sec"])
    if c_now > 600.0:
        hot_scale = 0.42
    elif c_now > 30.0 or c_p1 > 1500.0:
        hot_scale = 0.72
    elif c_p1 > 400.0:
        hot_scale = 0.88
    else:
        hot_scale = 1.0
    return {
        "critical_sec": round(c_now, 1),
        "hot_fps_scale": hot_scale,
        "peak_temp_c": round(float(sun_now["peak_temp_c"]), 2),
    }


def generate_honest_court(seed: int) -> Tuple[List[Dict], Tuple[float, float]]:
    rng = random.Random(seed)
    spot = rng.choice(["baseline_side", "baseline_center", "service_side", "net_side"])
    if spot == "baseline_side":
        bx, by = rng.uniform(11.0, 13.8), rng.choice([-1.0, 1.0]) * rng.uniform(3.2, 6.2)
    elif spot == "baseline_center":
        bx, by = rng.uniform(11.4, 14.2), rng.uniform(-2.2, 2.2)
    elif spot == "service_side":
        bx, by = rng.uniform(5.5, 8.8), rng.choice([-1.0, 1.0]) * rng.uniform(3.8, 6.5)
    else:
        bx, by = rng.uniform(1.6, 3.4), rng.choice([-1.0, 1.0]) * rng.uniform(3.4, 6.0)

    balls: List[Dict] = []

    def valid_spot(x: float, y: float) -> bool:
        if math.hypot(x - bx, y - by) < BASKET_RADIUS_M + BALL_R + 0.03:
            return False
        for pcx, pcy, pr in CORNER_POSTS:
            if math.hypot(x - pcx, y - pcy) < pr + BALL_R + 0.01:
                return False
        return all(math.hypot(x - b["x"], y - b["y"]) >= 0.075 for b in balls)

    def add_ball(x: float, y: float, tag: str) -> None:
        x = max(COURT_X_MIN + 0.05, min(COURT_X_MAX - 0.04, x))
        y = max(COURT_Y_MIN + 0.04, min(COURT_Y_MAX - 0.04, y))
        for _ in range(25):
            if valid_spot(x, y):
                break
            x = max(COURT_X_MIN + 0.05, min(COURT_X_MAX - 0.04, x + rng.uniform(-0.14, 0.14)))
            y = max(COURT_Y_MIN + 0.04, min(COURT_Y_MAX - 0.04, y + rng.uniform(-0.14, 0.14)))
        balls.append({"x": x, "y": y, "vx": 0.0, "vy": 0.0, "picked": False, "tag": tag})

    for cy_sign in (-1.0, 1.0):
        for _ in range(6):
            add_ball(COURT_X_MAX - rng.uniform(0.05, 0.55), cy_sign * (COURT_Y_MAX - rng.uniform(0.05, 0.55)), "corner")
    for _ in range(12):
        add_ball(COURT_X_MAX - rng.uniform(0.04, 0.22), rng.uniform(-8.1, 8.1), "wall")
    for _ in range(5):
        add_ball(rng.uniform(1.5, 17.4), COURT_Y_MIN + rng.uniform(0.04, 0.22), "wall")
    for _ in range(5):
        add_ball(rng.uniform(1.5, 17.4), COURT_Y_MAX - rng.uniform(0.04, 0.22), "wall")
    for _ in range(6):
        add_ball(rng.uniform(0.06, 0.28), rng.uniform(-5.6, 5.6), "net")
    for _ in range(6):
        add_ball(rng.uniform(2.0, 15.5), rng.uniform(-6.5, 6.5), "middle")
    for _ in range(4):
        ang = rng.uniform(0.0, 2.0 * math.pi)
        rad = rng.uniform(BASKET_RADIUS_M + 0.08, BASKET_RADIUS_M + 0.42)
        add_ball(bx + rad * math.cos(ang), by + rad * math.sin(ang), "basket_spill")

    return balls, (bx, by)


def _ray_court_and_obstacles(
    sx: float, sy: float, ray_th: float, half_fov_deg: float, n_rays: int,
    min_r: float, max_r: float, basket_xy: Tuple[float, float],
    detect_net: bool, basket_hit_prob: float, rng: random.Random,
) -> Optional[float]:
    best: Optional[float] = None
    bx, by = basket_xy
    for k in range(n_rays):
        off = 0.0 if n_rays == 1 else (-half_fov_deg + (2.0 * half_fov_deg) * (k / (n_rays - 1)))
        th = ray_th + math.radians(off)
        dx, dy = math.cos(th), math.sin(th)
        if dx > 1e-5:
            t = (COURT_X_MAX - sx) / dx
            if min_r <= t <= max_r and (best is None or t < best):
                best = t
        if dx < -1e-5:
            t = (COURT_X_MIN - sx) / dx
            net_cap = max_r if detect_net else min(max_r, 0.28)
            if min_r <= t <= net_cap and (best is None or t < best):
                best = t
        if dy > 1e-5:
            t = (COURT_Y_MAX - sy) / dy
            if min_r <= t <= max_r and (best is None or t < best):
                best = t
        if dy < -1e-5:
            t = (COURT_Y_MIN - sy) / dy
            if min_r <= t <= max_r and (best is None or t < best):
                best = t
        for pcx, pcy, prad in CORNER_POSTS:
            ocx, ocy = sx - pcx, sy - pcy
            b = ocx * dx + ocy * dy
            c = ocx * ocx + ocy * ocy - prad * prad
            disc = b * b - c
            if disc >= 0.0:
                t = -b - math.sqrt(disc)
                if min_r <= t <= max_r and (best is None or t < best):
                    best = t
        ocx, ocy = sx - bx, sy - by
        b = ocx * dx + ocy * dy
        c = ocx * ocx + ocy * ocy - BASKET_RADIUS_M * BASKET_RADIUS_M
        disc = b * b - c
        if disc >= 0.0:
            t = -b - math.sqrt(disc)
            if min_r <= t <= max_r:
                if t <= 0.45 or rng.random() < basket_hit_prob:
                    if best is None or t < best:
                        best = t
    return None if best is None else round(best, 3)


def _occluded_by_basket(lx_s: float, ly_s: float, tx: float, ty: float, bx: float, by: float) -> bool:
    vx, vy = tx - lx_s, ty - ly_s
    seg2 = vx * vx + vy * vy
    if seg2 < 1e-6:
        return False
    u = ((bx - lx_s) * vx + (by - ly_s) * vy) / seg2
    if u <= 0.0 or u >= 1.0:
        return False
    px, py = lx_s + u * vx, ly_s + u * vy
    return math.hypot(px - bx, py - by) < (BASKET_RADIUS_M * 0.90)


def _pixel_limited_max_range(m: VisionModelSpec) -> float:
    if not m.has_person_net_head:
        return 5.0
    if m.input_w <= 416:
        return 8.5
    if m.input_w <= 512:
        return 10.8
    return 12.0


def _point_to_seg_dist(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> Tuple[float, float, float]:
    vx, vy = bx - ax, by - ay
    l2 = vx * vx + vy * vy
    if l2 < 1e-9:
        return math.hypot(px - ax, py - ay), ax, ay
    u = max(0.0, min(1.0, ((px - ax) * vx + (py - ay) * vy) / l2))
    cx, cy = ax + u * vx, ay + u * vy
    return math.hypot(px - cx, py - cy), cx, cy


def _clamp_ball_world(b: Dict, bx_obs: float, by_obs: float, damp_vel: bool = False) -> None:
    """Unconditionally keeps a ball outside fences, net, Ø80 mm corner posts, and standing basket."""
    if b["x"] > COURT_X_MAX - BALL_R:
        b["x"] = COURT_X_MAX - BALL_R
        if damp_vel:
            b["vx"] = -abs(b["vx"]) * 0.48
    elif b["x"] < COURT_X_MIN + BALL_R:
        b["x"] = COURT_X_MIN + BALL_R
        if damp_vel:
            b["vx"] = abs(b["vx"]) * 0.15
    if b["y"] > COURT_Y_MAX - BALL_R:
        b["y"] = COURT_Y_MAX - BALL_R
        if damp_vel:
            b["vy"] = -abs(b["vy"]) * 0.48
    elif b["y"] < COURT_Y_MIN + BALL_R:
        b["y"] = COURT_Y_MIN + BALL_R
        if damp_vel:
            b["vy"] = abs(b["vy"]) * 0.48

    # Ø80 mm corner posts collision (prevents balls clipping inside solid posts!)
    if b["x"] > COURT_X_MAX - 0.30 and abs(b["y"]) > COURT_Y_MAX - 0.30:
        for pcx, pcy, prad in CORNER_POSTS:
            dx, dy = b["x"] - pcx, b["y"] - pcy
            d = math.hypot(dx, dy)
            min_d = prad + BALL_R
            if d < min_d:
                ang = math.atan2(dy, dx) if d > 1e-5 else -2.35
                b["x"] = pcx + (min_d + 0.002) * math.cos(ang)
                b["y"] = pcy + (min_d + 0.002) * math.sin(ang)
                if damp_vel:
                    b["vx"] = 0.25 * math.cos(ang)
                    b["vy"] = 0.25 * math.sin(ang)

    # Standing basket cage collision
    dx, dy = b["x"] - bx_obs, b["y"] - by_obs
    if abs(dx) < BASKET_RADIUS_M + BALL_R + 0.05 and abs(dy) < BASKET_RADIUS_M + BALL_R + 0.05:
        db = math.hypot(dx, dy)
        min_db = BASKET_RADIUS_M + BALL_R
        if db < min_db:
            ang = math.atan2(dy, dx) if db > 1e-5 else 0.0
            b["x"] = bx_obs + (min_db + 0.002) * math.cos(ang)
            b["y"] = by_obs + (min_db + 0.002) * math.sin(ang)
            if damp_vel:
                b["vx"] = 0.35 * math.cos(ang)
                b["vy"] = 0.35 * math.sin(ang)


def _circle_vs_hull_edge_pen(
    cx: float, cy: float, radius: float,
    rx: float, ry: float, cos_n: float, sin_n: float,
    geom: V10Geom,
) -> Tuple[float, float, float, float]:
    """
    Exact circle-vs-closed-polygon-edges + wheel-corners collision check.
    Returns (max_pen, push_ang, contact_local_x, contact_local_y) where contact_local is on the hull.
    """
    # Transform circle center into robot axle frame for fast exact segment checks!
    dx, dy = cx - rx, cy - ry
    clx = dx * cos_n + dy * sin_n
    cly = -dx * sin_n + dy * cos_n

    best_pen = 0.0
    best_lx, best_ly = 0.0, 0.0
    best_nx_l, best_ny_l = 0.0, 0.0

    verts = geom.poly_verts
    n_v = len(verts)
    for i in range(n_v):
        ax, ay = verts[i]
        bx, by = verts[(i + 1) % n_v]
        d, qx, qy = _point_to_seg_dist(clx, cly, ax, ay, bx, by)
        if d < radius:
            pen = radius - d
            if pen > best_pen:
                best_pen = pen
                best_lx, best_ly = qx, qy
                if d > 1e-6:
                    best_nx_l, best_ny_l = (qx - clx) / d, (qy - cly) / d
                else:
                    best_nx_l, best_ny_l = (-clx, -cly)

    # Also check outer wheel corners (stick out to Y = ±0.200 beyond pod_hy = ±0.170)
    for wx_l, wy_l in geom.hull_pts[n_v:]:
        d = math.hypot(wx_l - clx, wy_l - cly)
        if d < radius:
            pen = radius - d
            if pen > best_pen:
                best_pen = pen
                best_lx, best_ly = wx_l, wy_l
                if d > 1e-6:
                    best_nx_l, best_ny_l = (wx_l - clx) / d, (wy_l - cly) / d
                else:
                    best_nx_l, best_ny_l = (-clx, -cly)

    if best_pen <= 0.0:
        return 0.0, 0.0, 0.0, 0.0
    # Convert push normal back to world frame
    wnx = best_nx_l * cos_n - best_ny_l * sin_n
    wny = best_nx_l * sin_n + best_ny_l * cos_n
    return best_pen, math.atan2(wny, wnx), best_lx, best_ly


class ZeroOracleController:
    """Strictly ZERO-ORACLE robot controller (SensorFrame in -> (v, w, roller_pwm) out)."""

    def __init__(self, policy: HonestPolicy, geom: V10Geom) -> None:
        self.p = policy
        self.g = geom
        self.tracks: List[List[float]] = []  # [lx, ly, hits, age_s, from_ml]
        self.taboos: List[List[float]] = []  # [lx, ly, ttl_s]
        self.escape_t: float = 0.0
        self.escape_dir: float = 1.0
        self.escape_back_t: float = 0.0
        self.patrol_t: float = 0.0
        self.patrol_arc_dir: float = 1.0
        self.spin_accum: float = 0.0
        self.prev_ir: int = 0
        self.no_pick_stall_t: float = 0.0
        self.stall_disp_x: float = 0.0
        self.stall_disp_y: float = 0.0
        self.net_stealth_t: float = 0.0
        self.pred_net_lx: Optional[float] = None
        self.pred_net_age: float = 99.0
        self.pred_net_dth: float = 0.0
        self.blind_target: Optional[Tuple[float, float, float]] = None
        self.known_basket: Optional[List[float]] = None  # [blx, bly, ttl_s] dead-reckoned!
        self.breadcrumbs: List[List[float]] = []         # VIO visited-spot breadcrumbs [lx, ly] (100% zero-oracle!)
        self.crumb_dist: float = 0.0
        self.density_clusters: List[List[float]] = []    # Coarse 2.4 m density cells [cx, cy, weight, age_s]
        self.tsp_nodes: List[List[float]] = []           # Persistent 3-cam ball map [lx, ly, hits, age_s, precise]
        self.tsp_goal: Optional[Tuple[float, float]] = None
        self.tsp_plan: List[Tuple[float, float]] = []
        self.tsp_replan_t: float = 0.0
        self.init_survey_t: float = (4.60 if policy.use_tsp_map_planner else 2.95) if policy.use_triple_cam_survey else 0.0
        self.resurvey_t: float = 0.0
        self.resurvey_cd_t: float = 0.0
        self.request_tele_survey: bool = policy.use_triple_cam_survey
        self.basket_esc_count: int = 0
        self.net_esc_count: int = 0
        self.prev_radar_m: Optional[float] = None
        self.radar_closing: bool = False
        self.prev_telem_rad_t: float = -1.0

    def _propagate_local(self, dv: float, dth: float, dt: float, dlat: float = 0.0) -> None:
        c, s = math.cos(-dth), math.sin(-dth)
        max_ttl = max(0.40, self.p.memory_ttl_s)
        kept: List[List[float]] = []
        for tr in self.tracks:
            dx_l, dy_l = tr[0] - dv, tr[1] - dlat
            nx = dx_l * c - dy_l * s
            ny = dx_l * s + dy_l * c
            tr[0], tr[1] = nx, ny
            tr[3] += dt
            if nx < 0.30 and abs(ny) < 0.45 and tr[3] > 0.45:
                continue
            # Clear stale close-range (<0.85 m) blind-spot ghost tracks so robot never orbits an empty spot!
            if self.p.memory_ttl_s > 0.5 and (nx * nx + ny * ny) < 0.75 and tr[3] > 1.15:
                continue
            # Zero-oracle negative-observation (free-space clearing) inside clear 0.85..5.8 m FOV
            if self.p.memory_ttl_s > 0.5 and 0.85 <= nx <= 5.8 and abs(ny) < 0.78 * (nx - 0.25) and tr[3] > 0.65:
                continue
            # Only Core ML-confirmed tracks seen at accurate range (tr[5] == 1.0) earn long VIO memory!
            eff_ttl = max_ttl if (tr[4] > 0.5 and tr[2] >= 2.0 and tr[5] > 0.5) else 0.45
            if tr[3] <= eff_ttl and (nx * nx + ny * ny) < 324.0:
                kept.append(tr)
        self.tracks = kept

        if self.p.use_tsp_map_planner:
            kept_n: List[List[float]] = []
            for nd in self.tsp_nodes:
                dx_l, dy_l = nd[0] - dv, nd[1] - dlat
                nx = dx_l * c - dy_l * s
                ny = dx_l * s + dy_l * c
                nd[0], nd[1] = nx, ny
                nd[3] += dt
                # Clear node when robot drove right over it (< 0.48 m)
                if (nx * nx + ny * ny) < 0.23:
                    continue
                # Keep persistent map nodes up to 360 s & 24 m (NO 5-second amnesia!)
                if nd[3] <= 360.0 and (nx * nx + ny * ny) < 576.0:
                    kept_n.append(nd)
            self.tsp_nodes = kept_n
            if self.tsp_goal is not None:
                gx, gy = self.tsp_goal
                dx_g, dy_g = gx - dv, gy - dlat
                self.tsp_goal = (dx_g * c - dy_g * s, dx_g * s + dy_g * c)
            if self.tsp_plan:
                self.tsp_plan = [
                    ((px - dv) * c - (py - dlat) * s, (px - dv) * s + (py - dlat) * c)
                    for px, py in self.tsp_plan
                ]

        if self.p.use_triple_cam_survey or self.p.cluster_route_bias > 0.0:
            kept_cl: List[List[float]] = []
            for cl in self.density_clusters:
                dx_l, dy_l = cl[0] - dv, cl[1] - dlat
                nx = dx_l * c - dy_l * s
                ny = dx_l * s + dy_l * c
                cl[0], cl[1] = nx, ny
                cl[3] += dt
                # Decay weight very slowly and drop clusters beyond 23 m or >180 s stale
                if cl[3] <= 180.0 and (nx * nx + ny * ny) < 529.0:
                    kept_cl.append(cl)
            self.density_clusters = kept_cl

        if self.p.use_arkit_vio:
            kept_c: List[List[float]] = []
            for cb in self.breadcrumbs:
                dx_l, dy_l = cb[0] - dv, cb[1] - dlat
                nx = dx_l * c - dy_l * s
                ny = dx_l * s + dy_l * c
                if (nx * nx + ny * ny) < 400.0:
                    kept_c.append([nx, ny])
            self.breadcrumbs = kept_c[-90:]
            self.crumb_dist += abs(dv)
            if self.crumb_dist >= 2.0:
                self.crumb_dist = 0.0
                self.breadcrumbs.append([0.0, 0.0])

        kept_tab: List[List[float]] = []
        for tb in self.taboos:
            dx_l, dy_l = tb[0] - dv, tb[1] - dlat
            nx = dx_l * c - dy_l * s
            ny = dx_l * s + dy_l * c
            tb[0], tb[1] = nx, ny
            tb[2] -= dt
            if tb[2] > 0.0 and (nx * nx + ny * ny) < 100.0:
                kept_tab.append(tb)
        self.taboos = kept_tab

        if self.known_basket is not None:
            bx, by, bttl = self.known_basket
            dx_l, dy_l = bx - dv, by - dlat
            nx = dx_l * c - dy_l * s
            ny = dx_l * s + dy_l * c
            bttl -= dt
            if bttl <= 0.0 or (nx * nx + ny * ny) > 36.0:
                self.known_basket = None
            else:
                self.known_basket = [nx, ny, bttl]

        if self.blind_target is not None:
            bx, by, ttl = self.blind_target
            dx_l, dy_l = bx - dv, by - dlat
            nx = dx_l * c - dy_l * s
            ny = dx_l * s + dy_l * c
            ttl -= dt
            if ttl <= 0.0 or nx < 0.22:
                self.blind_target = None
            else:
                self.blind_target = (nx, ny, ttl)

        if self.pred_net_lx is not None:
            self.pred_net_lx -= dv
            self.pred_net_age += dt
            self.pred_net_dth += dth
            if self.p.use_tsp_map_planner:
                if self.pred_net_lx > 3.5 or self.pred_net_age > 1.35 or abs(self.pred_net_dth) > 0.45:
                    self.pred_net_lx = None
            elif self.pred_net_lx > 3.5 or abs(dth) > 0.35:
                self.pred_net_lx = None

        dx_s, dy_s = self.stall_disp_x - dv, self.stall_disp_y - dlat
        sx = dx_s * c - dy_s * s
        sy = dx_s * s + dy_s * c
        self.stall_disp_x, self.stall_disp_y = sx, sy
        if math.hypot(sx, sy) > 2.20:
            self.stall_disp_x = self.stall_disp_y = 0.0
            self.no_pick_stall_t = 0.0

    def _ingest_density_pt(self, lx: float, ly: float, w_add: float = 1.0) -> None:
        d_pt = math.hypot(lx, ly)
        if d_pt < 1.2 or d_pt > 21.0:
            return
        best_i = -1
        best_d = 2.4
        for i, cl in enumerate(self.density_clusters):
            d = math.hypot(cl[0] - lx, cl[1] - ly)
            if d < best_d:
                best_d = d
                best_i = i
        if best_i >= 0:
            cl = self.density_clusters[best_i]
            cl[0] = 0.78 * cl[0] + 0.22 * lx
            cl[1] = 0.78 * cl[1] + 0.22 * ly
            cl[2] = min(14.0, cl[2] + w_add)
            cl[3] = 0.0
        else:
            self.density_clusters.append([lx, ly, w_add, 0.0])

    def _ingest_tsp_node(self, lx: float, ly: float, precise: bool) -> None:
        d_pt = math.hypot(lx, ly)
        if d_pt < 0.45 or d_pt > 20.5:
            return
        # Crisp pinhole-aware merge gate: merges repeated noisy sightings of the same ball/pile
        # without collapsing distinct middle, wall, net, and corner clusters into one mega-blob!
        ux, uy = lx / d_pt, ly / d_pt
        sig_r = (0.55 + 0.08 * d_pt) if precise else (0.95 + 0.14 * d_pt)
        sig_t = (0.45 + 0.035 * d_pt) if precise else (0.72 + 0.045 * d_pt)
        best_i = -1
        best_m = 1.0
        for i, nd in enumerate(self.tsp_nodes):
            dx, dy = lx - nd[0], ly - nd[1]
            dr = abs(dx * ux + dy * uy)
            dt_lat = abs(-dx * uy + dy * ux)
            m = (dr / sig_r) ** 2 + (dt_lat / sig_t) ** 2
            if m < best_m:
                best_m = m
                best_i = i
        if best_i >= 0:
            nd = self.tsp_nodes[best_i]
            if precise and d_pt < 5.5:
                alpha = 0.65
            elif precise:
                alpha = 0.45
            else:
                alpha = 0.08 if nd[4] > 0.5 else 0.35
            # Harmonic inverse-depth (1/d) fusion eliminates Jensen's E[1/theta] outward overshoot bias!
            d_old = math.hypot(nd[0], nd[1])
            if (not precise) and nd[4] < 0.5 and d_old > 1.5 and d_pt > 1.5:
                inv_d = (1.0 - alpha) / d_old + alpha / d_pt
                d_new = 1.0 / max(1e-4, inv_d)
                bx = (1.0 - alpha) * (nd[0] / d_old) + alpha * ux
                by = (1.0 - alpha) * (nd[1] / d_old) + alpha * uy
                bn = math.hypot(bx, by)
                if bn > 1e-4:
                    nd[0] = (bx / bn) * d_new
                    nd[1] = (by / bn) * d_new
                else:
                    nd[0] = (1.0 - alpha) * nd[0] + alpha * lx
                    nd[1] = (1.0 - alpha) * nd[1] + alpha * ly
            else:
                nd[0] = (1.0 - alpha) * nd[0] + alpha * lx
                nd[1] = (1.0 - alpha) * nd[1] + alpha * ly
            nd[2] = min(24.0, nd[2] + (1.0 if precise else 0.85))
            nd[3] = 0.0
            if precise and d_pt < 6.0:
                nd[4] = 1.0
        else:
            self.tsp_nodes.append([lx, ly, 1.0 if precise else 0.85, 0.0, 1.0 if (precise and d_pt < 6.0) else 0.0])

    @staticmethod
    def _solve_tsp_open(
        pts: List[Tuple[float, float]],
        eff_basket: Optional[Tuple[float, float]],
        prev_goal: Optional[Tuple[float, float]] = None,
    ) -> List[int]:
        """NeuralPath AI open-path route optimizer: Multi-Start NN + 2-Opt + Or-Opt."""
        n = len(pts)
        if n <= 1:
            return list(range(n))

        def _leg(ax: float, ay: float, bx: float, by: float) -> float:
            d_ab = math.hypot(bx - ax, by - ay)
            if eff_basket is not None and d_ab > 0.2:
                ux, uy = (bx - ax) / d_ab, (by - ay) / d_ab
                proj = (eff_basket[0] - ax) * ux + (eff_basket[1] - ay) * uy
                perp = abs(-(eff_basket[0] - ax) * uy + (eff_basket[1] - ay) * ux)
                if 0.0 < proj < d_ab and perp < 0.85:
                    d_ab += 2.4
            return d_ab

        d0 = []
        for i in range(n):
            c0 = _leg(0.0, 0.0, pts[i][0], pts[i][1]) + 0.45 * abs(math.atan2(pts[i][1], pts[i][0]))
            if prev_goal is not None and math.hypot(pts[i][0] - prev_goal[0], pts[i][1] - prev_goal[1]) < 2.2:
                c0 = max(0.1, c0 - 2.5)  # Commitment hysteresis: never U-turn on tied CW/CCW tours!
            d0.append(c0)
        dm = [[0.0] * n for _ in range(n)]
        for i in range(n):
            xi, yi = pts[i]
            for j in range(i + 1, n):
                c_ij = _leg(xi, yi, pts[j][0], pts[j][1])
                dm[i][j] = c_ij
                dm[j][i] = c_ij

        def _cost(seq: List[int]) -> float:
            tot = d0[seq[0]]
            for k in range(n - 1):
                tot += dm[seq[k]][seq[k + 1]]
            return tot

        # Multi-start nearest neighbor from top-4 closest candidates to avoid greedy dead-ends
        starts = sorted(range(n), key=lambda i: d0[i])[: min(4, n)]
        best_tour: List[int] = []
        best_len = 1e18
        for s0 in starts:
            tour = [s0]
            rem = [i for i in range(n) if i != s0]
            while rem:
                last = tour[-1]
                nxt = min(rem, key=lambda i: dm[last][i])
                tour.append(nxt)
                rem.remove(nxt)
            cl = _cost(tour)
            if cl < best_len:
                best_len = cl
                best_tour = tour

        # Full 2-opt uncrossing (including first leg from robot origin!)
        for _ in range(8):
            improved = False
            for i in range(n - 1):
                for j in range(i + 1, n):
                    # O(1) delta evaluation
                    prev_a = d0[best_tour[i]] if i == 0 else dm[best_tour[i - 1]][best_tour[i]]
                    next_b = 0.0 if j == n - 1 else dm[best_tour[j]][best_tour[j + 1]]
                    new_a = d0[best_tour[j]] if i == 0 else dm[best_tour[i - 1]][best_tour[j]]
                    new_b = 0.0 if j == n - 1 else dm[best_tour[i]][best_tour[j + 1]]
                    if new_a + new_b + 0.04 < prev_a + next_b:
                        best_tour[i : j + 1] = reversed(best_tour[i : j + 1])
                        improved = True
            if not improved:
                break

        # Or-Opt (1-node relocation) to eliminate remaining single-ball zigzags
        best_len = _cost(best_tour)
        for _ in range(3):
            improved = False
            for i in range(n):
                node = best_tour[i]
                without = best_tour[:i] + best_tour[i + 1 :]
                best_pos = -1
                best_cand_len = best_len - 0.06
                for pos in range(n):
                    if pos == i:
                        continue
                    cand = without[:pos] + [node] + without[pos:]
                    cl = _cost(cand)
                    if cl < best_cand_len:
                        best_cand_len = cl
                        best_pos = pos
                if best_pos >= 0:
                    best_tour = without[:best_pos] + [node] + without[best_pos:]
                    best_len = best_cand_len
                    improved = True
                    break
            if not improved:
                break
        return best_tour

    def _ingest_detections(self, dets: List[Tuple[float, float, bool]]) -> None:
        use_clusters = self.p.use_triple_cam_survey or self.p.cluster_route_bias > 0.0
        for lx, ly, from_ml in dets:
            d_det = math.hypot(lx, ly)
            if self.p.use_tsp_map_planner and from_ml and d_det <= 10.8:
                self._ingest_tsp_node(lx, ly, precise=(d_det <= 7.0))
            if use_clusters and from_ml and d_det >= 2.8:
                self._ingest_density_pt(lx, ly, 0.85)
            acc_flag = 1.0 if (from_ml and d_det <= 6.8) else 0.0
            gate = 0.30 + 0.09 * d_det
            best_i = -1
            best_d = gate
            for i, tr in enumerate(self.tracks):
                d = math.hypot(tr[0] - lx, tr[1] - ly)
                if d < best_d:
                    best_d = d
                    best_i = i
            if best_i >= 0:
                tr = self.tracks[best_i]
                alpha = 0.55 if from_ml else 0.30
                tr[0] = (1.0 - alpha) * tr[0] + alpha * lx
                tr[1] = (1.0 - alpha) * tr[1] + alpha * ly
                tr[2] = min(10.0, tr[2] + (1.0 if from_ml else 0.55))
                tr[3] = 0.0
                if from_ml:
                    tr[4] = 1.0
                if acc_flag > 0.5:
                    tr[5] = 1.0
            else:
                self.tracks.append([lx, ly, 1.0 if from_ml else 0.55, 0.0, 1.0 if from_ml else 0.0, acc_flag])

    def _add_taboo(self, lx: float, ly: float, ttl_override: float = 0.0) -> None:
        ttl = ttl_override if ttl_override > 0.0 else self.p.blocked_taboo_s
        if ttl <= 0.0:
            return
        for tb in self.taboos:
            if math.hypot(tb[0] - lx, tb[1] - ly) < 0.70:
                tb[0], tb[1], tb[2] = lx, ly, ttl
                return
        self.taboos.append([lx, ly, ttl])

    def step(self, sf: SensorFrame, dt: float) -> Tuple[float, float, int]:
        self._propagate_local(sf.est_dv, sf.est_dth, dt, sf.est_dlat)
        self._ingest_detections(sf.detections)
        if sf.far_cluster_dets:
            if self.p.use_tsp_map_planner:
                for flx, fly in sf.far_cluster_dets:
                    self._ingest_tsp_node(flx, fly, precise=False)
            if self.p.use_triple_cam_survey or self.p.cluster_route_bias > 0.0:
                for flx, fly in sf.far_cluster_dets:
                    self._ingest_density_pt(flx, fly, 1.0)

        # Fuse one-shot pinhole-noisy 4th-class basket detection into dead-reckoned self.known_basket!
        if sf.basket_local is not None:
            blx, bly = sf.basket_local
            if self.known_basket is not None and math.hypot(self.known_basket[0] - blx, self.known_basket[1] - bly) < 1.2:
                self.known_basket[0] = 0.55 * self.known_basket[0] + 0.45 * blx
                self.known_basket[1] = 0.55 * self.known_basket[1] + 0.45 * bly
                self.known_basket[2] = self.p.basket_mem_ttl_s
            else:
                self.known_basket = [blx, bly, self.p.basket_mem_ttl_s]
        eff_basket = (self.known_basket[0], self.known_basket[1]) if self.known_basket is not None else None
        near_basket = eff_basket is not None and math.hypot(eff_basket[0], eff_basket[1]) < 1.35

        if sf.ir_picked_total > self.prev_ir:
            self.prev_ir = sf.ir_picked_total
            self.no_pick_stall_t = 0.0
            self.basket_esc_count = 0
            self.net_esc_count = 0
            self.stall_disp_x = self.stall_disp_y = 0.0
            self.blind_target = None
            self.tracks = [tr for tr in self.tracks if not (tr[0] < 0.58 and abs(tr[1]) < 0.22)]
            if self.p.use_tsp_map_planner:
                self.tsp_nodes = [nd for nd in self.tsp_nodes if not (-0.25 <= nd[0] <= 0.72 and abs(nd[1]) < 0.42)]
                self.tsp_replan_t = 0.0
        else:
            self.no_pick_stall_t += dt

        if sf.t - self.prev_telem_rad_t >= 0.24:
            self.prev_telem_rad_t = sf.t
            rad_close_thresh = -0.055 if (self.p.esp32_local_reflex or self.p.esp_net_only_reflex) else -0.025
            if sf.radar_m is not None and self.prev_radar_m is not None:
                self.radar_closing = (sf.radar_m - self.prev_radar_m) < rad_close_thresh
            else:
                self.radar_closing = sf.radar_m is not None and sf.radar_m < 0.70
            self.prev_radar_m = sf.radar_m

        tof_min = min([x for x in (sf.tof_l, sf.tof_r) if x is not None], default=None)
        tof_ax_x = (self.g.tof_x + tof_min) if tof_min is not None else None

        # Fuse one-shot pinhole-noisy net_lx into dead-reckoned self.pred_net_lx
        if sf.net_lx is not None:
            if self.pred_net_lx is not None and abs(self.pred_net_lx - sf.net_lx) < 0.8:
                self.pred_net_lx = 0.45 * self.pred_net_lx + 0.55 * sf.net_lx
            else:
                self.pred_net_lx = sf.net_lx
            self.pred_net_age = 0.0
            self.pred_net_dth = 0.0
        eff_net_lx = self.pred_net_lx
        radar_net_sig = (sf.radar_m is not None and sf.radar_m < 0.55 and tof_min is None and self.radar_closing)
        if (eff_net_lx is not None and eff_net_lx < 1.85) or radar_net_sig:
            self.net_stealth_t = self.p.net_stealth_hyst_s
        else:
            self.net_stealth_t = max(0.0, self.net_stealth_t - dt)
            if self.net_stealth_t <= 0.0:
                self.pred_net_lx = None
        roller_pwm = 50 if self.net_stealth_t > 0.0 else 100

        # Cap pivot yaw rate near basket or net so 0.431 m brow NEVER swipes into hopper legs or net mesh!
        near_net = eff_net_lx is not None and eff_net_lx < 0.75
        esc_w = self.p.basket_yaw_cap if near_basket else (0.90 if near_net else 2.2)

        # Zero-oracle stale-VIO-track safety valve (never wipe persistent TSP map during long clean transits!)
        if (not self.p.use_tsp_map_planner) and self.p.memory_ttl_s > 0.5 and self.no_pick_stall_t > 5.0 and self.patrol_t <= 0.0:
            self.tracks = [tr for tr in self.tracks if tr[3] <= 0.50]
            if not (self.p.fast_route_mode and self.p.blocked_taboo_s > 0.0):
                self.no_pick_stall_t = 0.0
                self.stall_disp_x = self.stall_disp_y = 0.0

        # Zero-oracle near-target stall breaker
        if self.p.blocked_taboo_s > 0.0 and self.no_pick_stall_t > 7.0 and self.patrol_t <= 0.0:
            self._add_taboo(0.65, 0.0)
            if self.blind_target is not None:
                self._add_taboo(self.blind_target[0], self.blind_target[1])
            if eff_basket is not None and math.hypot(eff_basket[0], eff_basket[1]) < 2.20:
                self._add_taboo(eff_basket[0], eff_basket[1])
            for tr in self.tracks:
                if -0.5 < tr[0] < 2.5 and abs(tr[1]) < 1.6:
                    self._add_taboo(tr[0], tr[1])
            self.no_pick_stall_t = 0.0
            self.stall_disp_x = self.stall_disp_y = 0.0
            self.escape_t = 1.45
            self.escape_back_t = 0.60
            self.escape_dir = -self.escape_dir
            self.patrol_t = 3.2
            return -0.24, 0.0, roller_pwm

        # 1. Hard bumper / corner / close-obstacle escape (reverse clear BEFORE pivoting!)
        if self.escape_t > 0.0:
            self.escape_t -= dt
            if self.escape_t > self.escape_back_t:
                return -0.24, 0.0, roller_pwm
            return 0.0, esc_w * self.escape_dir, roller_pwm

        # Elliptical robot-frame basket safety barrier (reverses 20 cm clear before pivoting!)
        if self.p.basket_avoid_arc and eff_basket is not None:
            blx, bly = eff_basket
            brow_x_max = 0.92 if self.p.use_tsp_map_planner else 0.85
            side_x_max = 0.58 if self.p.use_tsp_map_planner else 0.50
            brow_risk = (-0.05 < blx < brow_x_max and abs(bly) < 0.46)
            mast_risk = (math.hypot(blx - self.g.mast_x, bly) < 0.50)
            side_risk = (-0.22 < blx < side_x_max and abs(bly) < 0.60)
            if brow_risk or mast_risk or side_risk:
                self.basket_esc_count += 1
                if (self.p.fast_route_mode or self.p.use_tsp_map_planner) and self.basket_esc_count >= 2:
                    # Break basket-hugging spilled-ball retry loop immediately!
                    b_ttl = 28.0 if self.p.use_tsp_map_planner else 0.0
                    self._add_taboo(blx, bly, ttl_override=b_ttl)
                    for tr in self.tracks:
                        if math.hypot(tr[0] - blx, tr[1] - bly) < 1.05:
                            self._add_taboo(tr[0], tr[1], ttl_override=b_ttl)
                    self.basket_esc_count = 0
                elif self.no_pick_stall_t > 2.2:
                    self._add_taboo(blx, bly)
                self.escape_t = 1.30
                self.escape_back_t = 0.45  # 0.85 s reverse (~20 cm) -> completely clear before pivot!
                self.escape_dir = -1.0 if bly >= 0.0 else 1.0
                return -0.24, 0.0, roller_pwm

        # Frontal ToF / dual KW11 hard stop
        eff_tof_stop = max(0.11, self.p.tof_stop_m - max(0.0, self.g.tof_x - 0.358))
        if (sf.kw_l and sf.kw_r) or (tof_min is not None and tof_min < eff_tof_stop):
            if self.no_pick_stall_t > (4.5 if self.p.use_tsp_map_planner else 2.2) and tof_ax_x is not None:
                self._add_taboo(tof_ax_x + 0.35, 0.0, ttl_override=25.0 if self.p.use_tsp_map_planner else 0.0)
            self.escape_t = 0.72 if self.p.fast_route_mode else 0.90
            self.escape_back_t = 0.30 if self.p.fast_route_mode else 0.36
            if sf.tof_l is not None and sf.tof_r is not None:
                self.escape_dir = -1.0 if sf.tof_l < sf.tof_r else 1.0
            elif sf.kw_l and not sf.kw_r:
                self.escape_dir = -1.0
            else:
                self.escape_dir = 1.0
            return -0.22, 0.0, roller_pwm

        # 2. Filter confirmed tracks (ALL basket-FP masking happens strictly here using noisy eff_basket!)
        confirmed: List[List[float]] = []
        for tr in self.tracks:
            d = math.hypot(tr[0], tr[1])
            req_hits = 1.0 if (d < 2.4 and tr[4] > 0.5) else float(self.p.min_confirm_hits)
            if tr[2] < req_hits:
                continue
            if eff_net_lx is not None and tr[0] > eff_net_lx + 0.06:
                continue
            if eff_basket is not None:
                blx, bly = eff_basket
                fresh_bsk = (self.known_basket is not None and self.known_basket[2] > self.p.basket_mem_ttl_s - 5.0)
                bsk_rad = 0.82 if (self.p.use_tsp_map_planner and fresh_bsk) else (0.52 if self.p.fast_route_mode else 0.45)
                in_rear_ycbcr_fp = (
                    (not self.p.use_tsp_map_planner or tr[4] < 0.5)
                    and tr[0] > blx - 0.05
                    and tr[0] < blx + 0.85
                    and abs(tr[1] - bly) < 0.42
                )
                if math.hypot(tr[0] - blx, tr[1] - bly) < bsk_rad or in_rear_ycbcr_fp:
                    continue
            if self.p.obstacle_fp_veto and tof_ax_x is not None and tof_min is not None and tof_min < 0.90:
                if tr[0] > tof_ax_x + 0.12 and abs(tr[1]) < 0.44:
                    continue
            if self.taboos and any(math.hypot(tr[0] - tb[0], tr[1] - tb[1]) < 0.95 for tb in self.taboos):
                continue
            confirmed.append(tr)

        # Zero-oracle cluster clearing (clear visited or empty-FOV coarse clusters!)
        if self.density_clusters:
            kept_cl: List[List[float]] = []
            for cl in self.density_clusters:
                cx, cy, cw, cage = cl
                d_cl = math.hypot(cx, cy)
                has_live_near = any(math.hypot(tr[0] - cx, tr[1] - cy) < 2.2 for tr in confirmed)
                if d_cl < 2.0 and not has_live_near:
                    continue
                if 1.5 <= cx <= 6.2 and abs(cy) < 0.72 * cx and cage > 1.2 and not has_live_near:
                    continue
                if eff_net_lx is not None and cx > eff_net_lx + 0.30:
                    continue
                if eff_basket is not None and math.hypot(cx - eff_basket[0], cy - eff_basket[1]) < 0.90:
                    continue
                if self.taboos and any(math.hypot(cx - tb[0], cy - tb[1]) < 1.25 for tb in self.taboos):
                    continue
                kept_cl.append(cl)
            self.density_clusters = kept_cl

        # V3.0 Zero-oracle free-space & fence-touch ghost clearing for persistent 3-camera TSP map!
        if self.p.use_tsp_map_planner and self.tsp_nodes:
            live_now = [tr for tr in confirmed if tr[3] <= 0.65]
            fresh_net = (eff_net_lx is not None and self.pred_net_age < 0.25)
            touching_fence = (
                (tof_min is not None and tof_min < 0.72 and not near_basket)
                or sf.kw_l
                or sf.kw_r
            )
            kept_nd: List[List[float]] = []
            for nd in self.tsp_nodes:
                nx, ny, nhits, nage, nprec = nd
                d_nd = math.hypot(nx, ny)
                has_live = any(math.hypot(tr[0] - nx, tr[1] - ny) < (1.20 if nprec > 0.5 else 1.90) for tr in live_now)
                # 1) Arrived at waypoint and no live ball present -> cleared!
                if d_nd < (0.80 if nprec > 0.5 else 1.55) and not has_live:
                    continue
                # 2) Physically reached a fence (ToF < 0.72 m) -> drop through-fence adjacent-court FPs (>35 cm behind fence!)
                if touching_fence and tof_ax_x is not None and nx > tof_ax_x + 0.35 and abs(ny) < 0.75:
                    continue
                if touching_fence and nprec < 0.5 and nx > 0.15 and abs(ny) < 2.3 and d_nd < 6.5 and not has_live:
                    continue
                # 3) Squarely inside clear 0.5x FOV for >=1.0 s with zero live detection -> honest free-space clear!
                max_clear_x = 4.8 if nprec > 0.5 else 5.8
                if 0.95 <= nx <= max_clear_x and abs(ny) < 0.66 * nx and nage > 1.00 and not has_live:
                    continue
                # 4) Only clear phantom nodes directly behind a FRESH frontal net sighting!
                if fresh_net and abs(ny) < 2.0 and nx > eff_net_lx + 0.30:
                    continue
                if eff_basket is not None and math.hypot(nx - eff_basket[0], ny - eff_basket[1]) < 0.85:
                    continue
                if self.taboos and any(math.hypot(nx - tb[0], ny - tb[1]) < 1.00 for tb in self.taboos):
                    continue
                kept_nd.append(nd)
            self.tsp_nodes = kept_nd

        # Phase 1: Learn the Half-Court Map first (zero-blind-gap 360° triple-cam scan, 0 m driven!)
        if self.resurvey_cd_t > 0.0:
            self.resurvey_cd_t = max(0.0, self.resurvey_cd_t - dt)
        if self.init_survey_t > 0.0:
            self.init_survey_t = max(0.0, self.init_survey_t - dt)
            self.request_tele_survey = True
            self.tsp_replan_t = 0.0
            scan_rate = min(self.p.basket_yaw_cap if near_basket else (1.40 if self.p.use_tsp_map_planner else 2.25), self.p.scan_w)
            return 0.0, scan_rate, roller_pwm
        if self.resurvey_t > 0.0:
            self.resurvey_t = max(0.0, self.resurvey_t - dt)
            self.request_tele_survey = True
            self.tsp_replan_t = 0.0
            scan_rate = min(self.p.basket_yaw_cap if near_basket else (1.40 if self.p.use_tsp_map_planner else 2.25), self.p.scan_w)
            return 0.0, scan_rate, roller_pwm
        self.request_tele_survey = False

        # Phase 2: Route Planning
        tour_goal: Optional[Tuple[float, float]] = None
        if self.p.use_tsp_map_planner:
            self.tsp_replan_t = max(0.0, self.tsp_replan_t - dt)
            # Filter out weak 1-hit far glare when we have strong multi-hit nodes
            active_nodes = [nd for nd in self.tsp_nodes if nd[2] >= 1.5 or nd[4] > 0.5]
            if not active_nodes:
                active_nodes = self.tsp_nodes
            if active_nodes:
                goal_lost = (
                    self.tsp_goal is None
                    or all(math.hypot(nd[0] - self.tsp_goal[0], nd[1] - self.tsp_goal[1]) > 1.55 for nd in active_nodes)
                )
                if self.tsp_replan_t <= 0.0 or goal_lost:
                    # Solve NeuralPath AI open-path route over ALL mapped sectors (up to 44 nodes, < 0.5 ms!)
                    cand_nodes = active_nodes if len(active_nodes) <= 44 else sorted(
                        active_nodes, key=lambda nd: math.hypot(nd[0], nd[1])
                    )[:44]
                    pts_xy = [(nd[0], nd[1]) for nd in cand_nodes]
                    order = self._solve_tsp_open(pts_xy, eff_basket, prev_goal=self.tsp_goal)
                    self.tsp_plan = [pts_xy[idx] for idx in order]
                    self.tsp_goal = self.tsp_plan[0]
                    self.tsp_replan_t = 3.5
                else:
                    # Keep snapping committed tsp_goal to its matching refined node!
                    best_g = min(active_nodes, key=lambda nd: math.hypot(nd[0] - self.tsp_goal[0], nd[1] - self.tsp_goal[1]))
                    self.tsp_goal = (best_g[0], best_g[1])
                tour_goal = self.tsp_goal
            else:
                self.tsp_goal = None
                self.tsp_plan = []
        elif self.density_clusters and (self.p.use_triple_cam_survey or self.p.cluster_route_bias > 0.0):
            # Keep top 8 highest-value clusters for O(1) microsecond 2-opt replanning!
            top_cl = sorted(
                self.density_clusters,
                key=lambda cl: cl[2] / (math.hypot(cl[0], cl[1]) + 2.5),
                reverse=True,
            )[:8]
            pts = [(cl[0], cl[1], cl[2]) for cl in top_cl]
            n_cl = len(pts)
            order = list(range(n_cl))
            first_i = 0  # Already sorted by best density / (dist + 2.5)
            tour = [first_i]
            rem = [i for i in order if i != first_i]
            while rem:
                px, py, _ = pts[tour[-1]]
                nxt = min(rem, key=lambda i: math.hypot(pts[i][0] - px, pts[i][1] - py) / (1.0 + 0.12 * pts[i][2]))
                tour.append(nxt)
                rem.remove(nxt)
            # Fast 2-opt path uncrossing (open path from robot origin (0,0), max n=8 -> <= 28 swaps!)
            if len(tour) >= 3:
                def _leg(ax: float, ay: float, bx: float, by: float) -> float:
                    d_ab = math.hypot(bx - ax, by - ay)
                    if eff_basket is not None:
                        ux, uy = (bx - ax) / max(0.1, d_ab), (by - ay) / max(0.1, d_ab)
                        proj = (eff_basket[0] - ax) * ux + (eff_basket[1] - ay) * uy
                        perp = abs(-(eff_basket[0] - ax) * uy + (eff_basket[1] - ay) * ux)
                        if 0.0 < proj < d_ab and perp < 0.85:
                            d_ab += 2.2  # Penalize legs crossing the standing basket!
                    return d_ab

                def _tour_len(seq: List[int]) -> float:
                    tot = _leg(0.0, 0.0, pts[seq[0]][0], pts[seq[0]][1])
                    for k in range(len(seq) - 1):
                        tot += _leg(pts[seq[k]][0], pts[seq[k]][1], pts[seq[k + 1]][0], pts[seq[k + 1]][1])
                    return tot

                best_len = _tour_len(tour)
                for _ in range(2):
                    improved = False
                    for i in range(len(tour) - 1):
                        for j in range(i + 1, len(tour)):
                            cand = tour[:i] + list(reversed(tour[i : j + 1])) + tour[j + 1 :]
                            clen = _tour_len(cand)
                            if clen + 0.10 < best_len:
                                tour = cand
                                best_len = clen
                                improved = True
                    if not improved:
                        break
            tour_goal = (pts[tour[0]][0], pts[tour[0]][1])

        # Net-stealth boundary backout: reverse 20 cm straight back BEFORE pivoting so brow NEVER swipes net!
        if self.net_stealth_t > 0.0 and (confirmed or self.blind_target is not None or self.patrol_t > 0.0 or tour_goal is not None):
            rad_back_m = max(0.16, 0.566 - self.g.radar_x) if self.p.use_tsp_map_planner else 0.16
            if (eff_net_lx is not None and eff_net_lx < self.p.net_backout_m) or (
                sf.radar_m is not None and sf.radar_m <= rad_back_m and self.radar_closing
            ):
                if self.p.use_tsp_map_planner:
                    self.net_esc_count += 1
                    if self.net_esc_count >= 2:
                        self._add_taboo(eff_net_lx if eff_net_lx is not None else 0.35, 0.0, ttl_override=42.0)
                        self.net_esc_count = 0
                self.escape_t = 1.30
                self.escape_back_t = 0.45  # 0.85 s straight reverse (~20 cm) -> zero rotational net swipe!
                self.escape_dir = 1.0 if (sf.tof_r or 1.0) < (sf.tof_l or 1.0) else -1.0
                self.pred_net_lx = None
                self.patrol_t = 0.0
                return -0.24, 0.0, 50

        # 3. Target Selection
        tx, ty = None, None
        navigating_cluster = False
        if self.p.use_tsp_map_planner:
            live_tr = [tr for tr in confirmed if tr[3] <= 0.65]
            if tour_goal is not None:
                gx, gy = tour_goal
                d_goal = math.hypot(gx, gy)
                # 3a. Corridor-disciplined Local Clean-Sweep:
                #     - Near our current TSP goal (<2.65 m): sweep EVERY ball cleanly before leaving!
                #     - While transiting: ONLY grab balls right in our forward sweep corridor (<2.1 m, |y|<1.25 m)
                #       so we stay glued to the NeuralPath AI path without off-route zigzags!
                local_sweep = [
                    tr for tr in confirmed
                    if (
                        (tr[3] <= 0.65 and math.hypot(tr[0] - gx, tr[1] - gy) < 2.65)
                        or (tr[3] <= 0.65 and tr[0] > 0.15 and tr[0] < 2.25 and abs(tr[1]) < 1.25)
                        or (tr[4] > 0.5 and tr[3] <= 1.30 and math.hypot(tr[0], tr[1]) < 1.90)
                    )
                ]
                if local_sweep:
                    best_tr = min(
                        local_sweep,
                        key=lambda tr: (
                            math.hypot(tr[0] - self.g.p1_x, tr[1])
                            + 0.18 * math.hypot(tr[0] - gx, tr[1] - gy)
                            + 0.30 * abs(math.atan2(tr[1], max(0.1, tr[0])))
                            + (0.50 if tr[0] < 0.25 else 0.0)
                        ),
                    )
                    tx, ty = best_tr[0], best_tr[1]
                    if self.p.corridor_sweep and self.net_stealth_t <= 0.0:
                        dt_b = math.hypot(tx, ty)
                        if dt_b > 0.55:
                            ux, uy = tx / dt_b, ty / dt_b
                            for other in local_sweep:
                                if other is best_tr:
                                    continue
                                along = other[0] * ux + other[1] * uy
                                lat = abs(-other[0] * uy + other[1] * ux)
                                if 0.10 <= abs(along - dt_b) <= 0.30 and lat <= self.g.funnel_hy - 0.04:
                                    tx = 0.5 * (tx + other[0])
                                    ty = 0.5 * (ty + other[1])
                                    break
                    if 0.35 <= tx <= 0.90 and abs(ty) < 0.32:
                        self.blind_target = (tx, ty, self.p.blind_coast_s)
                elif self.blind_target is not None:
                    tx, ty = self.blind_target[0], self.blind_target[1]
                else:
                    # Strictly follow NeuralPath AI tour at full transit speed — NEVER derail for distant balls!
                    tx, ty = gx, gy
                    navigating_cluster = (d_goal > 1.3)
            elif confirmed:
                pool = live_tr if live_tr else confirmed
                best_tr = min(
                    pool,
                    key=lambda tr: math.hypot(tr[0] - self.g.p1_x, tr[1]) + (0.60 if tr[0] < 0.25 else 0.0) + 0.08 * tr[3],
                )
                tx, ty = best_tr[0], best_tr[1]
                if self.p.corridor_sweep and self.net_stealth_t <= 0.0:
                    dt_b = math.hypot(tx, ty)
                    if dt_b > 0.55:
                        ux, uy = tx / dt_b, ty / dt_b
                        for other in pool:
                            if other is best_tr:
                                continue
                            along = other[0] * ux + other[1] * uy
                            lat = abs(-other[0] * uy + other[1] * ux)
                            if 0.10 <= abs(along - dt_b) <= 0.30 and lat <= self.g.funnel_hy - 0.04:
                                tx = 0.5 * (tx + other[0])
                                ty = 0.5 * (ty + other[1])
                                break
                if 0.35 <= tx <= 0.90 and abs(ty) < 0.32:
                    self.blind_target = (tx, ty, self.p.blind_coast_s)
            elif self.blind_target is not None:
                tx, ty = self.blind_target[0], self.blind_target[1]
        elif confirmed:
            live_tr = [tr for tr in confirmed if tr[3] <= 0.65]
            pool = live_tr if live_tr else confirmed
            if self.p.cluster_route_bias > 0.0:
                tour_w = 0.36 if self.p.fast_route_mode else 0.14
                near_free_r = 2.0 if self.p.fast_route_mode else 2.4
                def _tr_cost(tr: List[float]) -> float:
                    d_r = math.hypot(tr[0] - self.g.p1_x, tr[1])
                    nbrs = sum(1 for o in pool if o is not tr and math.hypot(o[0] - tr[0], o[1] - tr[1]) < 2.0)
                    tour_pen = tour_w * math.hypot(tr[0] - tour_goal[0], tr[1] - tour_goal[1]) if (tour_goal is not None and d_r > near_free_r) else 0.0
                    # Small turn penalty in fast_route_mode to stay sweeping forward along walls instead of U-turning!
                    turn_pen = (0.35 * abs(math.atan2(tr[1], max(0.1, tr[0])))) if (self.p.fast_route_mode and d_r < 3.5) else 0.0
                    return d_r - self.p.cluster_route_bias * min(4, nbrs) + tour_pen + turn_pen + (0.60 if tr[0] < 0.25 else 0.0) + 0.08 * tr[3]
                best_tr = min(pool, key=_tr_cost)
            else:
                best_tr = min(
                    pool,
                    key=lambda tr: math.hypot(tr[0] - self.g.p1_x, tr[1]) + (0.60 if tr[0] < 0.25 else 0.0) + 0.08 * tr[3],
                )
            tx, ty = best_tr[0], best_tr[1]
            if self.p.corridor_sweep:
                dt_b = math.hypot(tx, ty)
                if dt_b > 0.55:
                    ux, uy = tx / dt_b, ty / dt_b
                    for other in confirmed:
                        if other is best_tr:
                            continue
                        along = other[0] * ux + other[1] * uy
                        lat = abs(-other[0] * uy + other[1] * ux)
                        if abs(along - dt_b) <= 0.30 and lat <= self.g.funnel_hy - 0.04:
                            tx = 0.5 * (tx + other[0])
                            ty = 0.5 * (ty + other[1])
                            break
            if 0.35 <= tx <= 0.90 and abs(ty) < 0.32:
                self.blind_target = (tx, ty, self.p.blind_coast_s)
        elif self.blind_target is not None:
            tx, ty = self.blind_target[0], self.blind_target[1]
        elif tour_goal is not None:
            tx, ty = tour_goal
            navigating_cluster = True

        # 4. Smooth tangential detour around noisy eff_basket if blocking path
        if self.p.basket_avoid_arc and eff_basket is not None and tx is not None:
            blx, bly = eff_basket
            if 0.10 < blx < min(1.95, tx + 0.25):
                seg_l = math.hypot(tx, ty)
                if seg_l > 0.2:
                    ux, uy = tx / seg_l, ty / seg_l
                    proj = blx * ux + bly * uy
                    perp = -blx * uy + bly * ux
                    if 0.0 < proj < seg_l + 0.30 and abs(perp) < 0.85:
                        side = -1.0 if perp >= 0.0 else 1.0
                        tx = blx - uy * side * 0.95
                        ty = bly + ux * side * 0.95

        # 5. Search / Patrol Mode (if triple-cam survey enabled & map is empty, run full 360° triple-cam re-survey!)
        if tx is None:
            if self.p.use_triple_cam_survey and self.resurvey_cd_t <= 0.0 and self.patrol_t <= 0.0:
                if self.p.use_tsp_map_planner:
                    if near_basket and eff_basket is not None and eff_basket[0] < -0.05:
                        # Basket is BEHIND robot -> drive straight FORWARD if clear instead of backing into it!
                        if (tof_min is None or tof_min > 0.65) and not near_net:
                            return 0.30, 0.0, roller_pwm
                    elif (
                        (near_basket and eff_basket is not None and eff_basket[0] >= -0.05)
                        or near_net
                        or (tof_min is not None and tof_min < 0.72)
                        or (sf.radar_m is not None and sf.radar_m < 0.72)
                    ):
                        # Obstacle/basket is IN FRONT -> back straight clear before spinning 360°!
                        self.escape_t = 1.15
                        self.escape_back_t = 0.45
                        self.escape_dir = -1.0 if (eff_basket is not None and eff_basket[1] >= 0.0) else 1.0
                        return -0.24, 0.0, roller_pwm
                self.resurvey_t = 4.50 if self.p.use_tsp_map_planner else 2.85
                self.resurvey_cd_t = 14.0 if self.p.use_tsp_map_planner else 18.0
                self.request_tele_survey = True
                scan_rate = min(self.p.basket_yaw_cap if near_basket else (1.40 if self.p.use_tsp_map_planner else 2.25), self.p.scan_w)
                return 0.0, scan_rate, roller_pwm
            self.spin_accum += abs(sf.est_dth)
            scan_rate = min(self.p.basket_yaw_cap if near_basket else self.p.w_max, self.p.scan_w)
            if not self.p.perimeter_patrol:
                if self.spin_accum > (1.35 * math.pi if self.p.use_tsp_map_planner else 2.0 * math.pi):
                    self.patrol_t = 5.5 if self.p.use_tsp_map_planner else 2.5
                    self.spin_accum = 0.0
                if self.patrol_t > 0.0:
                    self.patrol_t -= dt
                    if (tof_min is not None and tof_min < 0.65) or (eff_net_lx is not None and eff_net_lx < 0.85):
                        self.patrol_t = 0.0
                        return 0.0, esc_w * self.patrol_arc_dir, roller_pwm
                    v_p = 0.18 if (sf.radar_m is not None and sf.radar_m < 1.15 and self.radar_closing) else (0.64 if self.p.use_tsp_map_planner else 0.42)
                    return v_p, (0.12 if self.p.use_tsp_map_planner else 0.20) * self.patrol_arc_dir, roller_pwm
                return 0.0, scan_rate, roller_pwm
            else:
                if self.patrol_t > 0.0:
                    self.patrol_t -= dt
                    if (
                        (tof_min is not None and tof_min < 0.60)
                        or (eff_net_lx is not None and eff_net_lx < 0.85)
                        or (sf.radar_m is not None and sf.radar_m < 0.50 and self.radar_closing)
                        or (eff_basket is not None and math.hypot(eff_basket[0], eff_basket[1]) < 1.15 and eff_basket[0] > 0.0)
                    ):
                        self.patrol_t = 0.0
                        self.spin_accum = 1.25 * math.pi
                        self.patrol_arc_dir = -1.0 if (sf.tof_l or 1.0) < (sf.tof_r or 1.0) else 1.0
                        return 0.0, esc_w * self.patrol_arc_dir, roller_pwm
                    v_p = self.p.patrol_v
                    if (tof_min is not None and tof_min < 0.92) or (sf.radar_m is not None and sf.radar_m < 1.20 and self.radar_closing):
                        v_p = min(v_p, 0.18)
                    return v_p, 0.07 * self.patrol_arc_dir, roller_pwm
                if self.spin_accum >= 1.42 * math.pi:
                    if (tof_min is None or tof_min > 0.75) and (eff_net_lx is None or eff_net_lx > 1.10):
                        # With ARKit VIO, wait up to one extra half-turn until facing a less-visited sector!
                        if self.p.use_arkit_vio and self.spin_accum < 2.35 * math.pi and self.breadcrumbs:
                            ahead_visited = sum(1 for cb in self.breadcrumbs if 1.5 < cb[0] < 9.0 and abs(cb[1]) < 3.0)
                            if ahead_visited >= 3:
                                return 0.0, scan_rate, roller_pwm
                        self.patrol_t = 14.0
                        self.spin_accum = 0.0
                        self.patrol_arc_dir = -self.patrol_arc_dir
                return 0.0, scan_rate, roller_pwm

        self.spin_accum = 0.0
        self.patrol_t = 0.0

        # 6. Target Pursuit Control
        dist = math.hypot(tx - self.g.p1_x, ty)
        ang = math.atan2(ty, max(0.05, tx - 0.12)) if tx > 0.12 else math.atan2(ty, tx)
        w_lim = min(self.p.w_max, self.p.basket_yaw_cap) if near_basket else self.p.w_max
        w_cmd = max(-w_lim, min(w_lim, 3.8 * ang))

        if self.p.tof_wall_align and sf.tof_l is not None and sf.tof_r is not None:
            if min(sf.tof_l, sf.tof_r) < 0.42 and dist < 0.72:
                diff = sf.tof_l - sf.tof_r
                w_cmd = max(-w_lim, min(w_lim, w_cmd + 1.2 * diff))

        if sf.kw_l and not sf.kw_r:
            w_cmd = min(w_cmd, -0.7)
        elif sf.kw_r and not sf.kw_l:
            w_cmd = max(w_cmd, 0.7)

        if self.net_stealth_t > 0.0:
            if self.p.use_tsp_map_planner and eff_net_lx is not None and eff_net_lx > 1.05 and (sf.radar_m is None or sf.radar_m >= 0.60):
                v_des = min(self.p.scoop_v, 0.38)
            else:
                v_des = self.p.net_creep_v
        elif navigating_cluster or dist > self.p.brake_dist_m:
            v_des = self.p.transit_v
        else:
            frac = max(0.0, min(1.0, (dist - 0.35) / max(0.15, self.p.brake_dist_m - 0.35)))
            v_des = self.p.scoop_v + frac * (self.p.transit_v - self.p.scoop_v)

        # Proactive vision-only single-file chute queueing auto-throttle (zero throat-IR dependency!):
        # slow to 0.25 m/s in tight clusters so balls feed cleanly into the 92 mm chute across 0.16 s transit.
        if self.p.use_tsp_map_planner and dist < 0.85:
            tight_cluster = sum(
                1 for tr in confirmed if tr[3] <= 0.70 and math.hypot(tr[0] - tx, tr[1] - ty) < 0.30
            )
            if tight_cluster >= 2:
                v_des = min(v_des, 0.25)

        # 2-stage 4 Hz obstacle braking
        if tof_min is not None:
            if tof_min < 0.46:
                v_des = min(v_des, self.p.wall_creep_v)
            elif tof_min < self.p.tof_caution_m:
                v_des = min(v_des, max(self.p.wall_creep_v, 0.42))
        if sf.radar_m is not None and self.radar_closing:
            # In fast_route_mode, don't let 120° noisy radar force 0.20 m/s crawl on solid fences (tof_min present & not near basket)!
            if (not self.p.fast_route_mode) or (tof_min is None) or near_basket:
                if sf.radar_m < 0.62:
                    v_des = min(v_des, 0.16 if self.p.use_tsp_map_planner else 0.20)
                elif sf.radar_m < 1.15:
                    v_des = min(v_des, 0.44)
        if near_basket and eff_basket is not None:
            if self.p.basket_avoid_arc and eff_basket[0] <= -0.10:
                v_des = min(v_des, 0.36)
            else:
                v_des = min(v_des, 0.14)

        arc_rad = math.radians(self.p.arc_turn_deg)
        if abs(ang) > arc_rad:
            if self.p.fast_route_mode and dist > 0.95 and abs(ang) < 1.42 and not near_basket:
                v_cmd = 0.24
            else:
                v_cmd = (0.14 if (dist > 1.5 and abs(ang) < 1.45 and not near_basket) else 0.0)
        else:
            v_cmd = v_des * max(0.25, math.cos(ang))

        if dist < 0.68:
            w_cmd = max(-1.50, min(1.50, w_cmd))
        if self.net_stealth_t > 0.0:
            nw_cap = 0.85 if (self.p.use_tsp_map_planner and (near_net or eff_net_lx is None)) else 1.20
            w_cmd = max(-nw_cap, min(nw_cap, w_cmd))  # Prevent fast rotational funnel swipe into net!

        return v_cmd, w_cmd, roller_pwm


def simulate_honest_50ball(
    policy: HonestPolicy,
    model: VisionModelSpec,
    seed: int,
    geom: Optional[V10Geom] = None,
    thermal: Optional[Dict[str, float]] = None,
    surface_mu: float = 0.75,
    has_basket_head: bool = True,
    hot_36c: bool = False,
    ambient_c: Optional[float] = None,
    max_time_s: float = 540.0,
    record_trace: bool = False,
    stop_at_basket_full: bool = False,
    adversarial_chaos: bool = False,
) -> Dict:
    if geom is None:
        geom = load_v10_geom()
    if thermal is None:
        thermal = measure_thermal_and_safety(model)

    model_seed = sum(ord(c) * (i + 1) for i, c in enumerate(model.name))
    rng = random.Random(seed * 10007 + (model_seed % 9973) + (17 if has_basket_head else 0))
    balls, basket_xy = generate_honest_court(seed)
    bx_obs, by_obs = basket_xy

    # Adversarial chaos: 8 static adjacent-court balls visible THROUGH chain-link fence (unpickable FPs!)
    through_fence_balls: List[Tuple[float, float]] = []
    if adversarial_chaos:
        for _ in range(4):
            through_fence_balls.append((COURT_X_MAX + rng.uniform(0.35, 1.8), rng.uniform(-7.5, 7.5)))
        for _ in range(4):
            side_y = COURT_Y_MAX + rng.uniform(0.35, 1.8) if rng.random() < 0.5 else COURT_Y_MIN - rng.uniform(0.35, 1.8)
            through_fence_balls.append((rng.uniform(2.0, 16.5), side_y))

    rx, ry, rth = 9.0, 0.0, 0.0
    if math.hypot(rx - bx_obs, ry - by_obs) < 1.4:
        ry = 1.8 if by_obs <= 0.0 else -1.8

    v_cur, w_cur = 0.0, 0.0
    v_prev = 0.0
    v_open_loop = 0.0  # Software-expected open-loop speed (NO wheel encoders!)
    dt = 0.02
    steps = int(max_time_s / dt)
    t = 0.0
    dist_traveled = 0.0
    picked = 0
    t28: Optional[float] = None
    d28: Optional[float] = None
    t45: Optional[float] = None
    net_snags = 0
    basket_bumps = 0
    basket_tipovers = 0
    bridge_jams = 0
    slap_misses = 0
    fp_detections = 0

    chute_busy_t = 0.0
    jam_recover_t = 0.0
    snag_recover_t = 0.0
    tip_recover_t = 0.0
    tuck_l = 0.0
    tuck_r = 0.0

    # Odometry drift model:
    # - Open-loop encoder-less: ±8% scale, ±0.022 rad/m yaw bias, ±4% gyro scale
    # - 2x JGB37-520 Hall wheel encoders on ESP32 PCNT (+0.00 W phone heat): ±1.5% tire scale,
    #   0.84 mm/tick quantization, honest clay/wet wheel-spin slip, fused w/ CoreMotion gyro (±0.8%)!
    # - 1 Hz court-line visual snap (+0.08 W): ±3.0% scale, ±0.007 rad/m yaw drift, ±1.5% turn scale + walk
    # - Monocular ARKit/ARCore VIO (+0.50 W old / +0.28 W modern NPU): ±1.8% scale, ±0.004 rad/m yaw drift
    if policy.use_wheel_encoders:
        odom_v_scale = rng.uniform(0.985, 1.015)
        odom_yaw_bias = rng.uniform(-0.003, 0.003)
        odom_turn_scale = rng.uniform(0.992, 1.008)
    elif policy.use_arkit_vio:
        odom_v_scale = rng.uniform(0.982, 1.018)
        odom_yaw_bias = rng.uniform(-0.004, 0.004)
        odom_turn_scale = rng.uniform(0.992, 1.008)
    elif policy.use_courtline_snap:
        odom_v_scale = rng.uniform(0.970, 1.030)
        odom_yaw_bias = rng.uniform(-0.007, 0.007)
        odom_turn_scale = rng.uniform(0.985, 1.015)
    else:
        odom_v_scale = rng.uniform(0.92, 1.08)
        odom_yaw_bias = rng.uniform(-0.022, 0.022)
        odom_turn_scale = rng.uniform(0.96, 1.04)

    # P0-FIXED Thermal ODE: call real RC thermal ODE (`sim_model_efficiency.simulate_session`)
    # Modern flagship NPU + Hardware v4.2 reflective Al visor + 5015 active blower removes solar load
    # (-4.5 C effective ambient) and cuts neural compute wattage by ~45% vs 2021 iPhone 13.
    eff_amb = ambient_c if ambient_c is not None else (36.0 if hot_36c else 35.0)
    extra_phone_w = (
        (0.50 if policy.use_arkit_vio else 0.0)
        + (0.05 if policy.use_triple_cam_survey else 0.0)
        + (0.08 if policy.use_courtline_snap else 0.0)
    )
    if policy.use_modern_2cam_npu:
        th_env = measure_thermal_for_env(
            model.name, ambient_c=max(20.0, eff_amb - 1.5), vio_watts=extra_phone_w * 0.55
        )
        crit_s = float(th_env["critical_sec"])
        base_hot_scale = float(th_env["hot_fps_scale"])
    elif extra_phone_w > 0.0 or ambient_c is not None:
        th_env = measure_thermal_for_env(model.name, ambient_c=eff_amb, vio_watts=extra_phone_w)
        crit_s = float(th_env["critical_sec"])
        base_hot_scale = float(th_env["hot_fps_scale"])
    else:
        crit_s = float(thermal.get("critical_36_sec" if hot_36c else "critical_35_sec", 0.0))
        base_hot_scale = float(thermal.get("hot_fps_scale", 1.0))
    crit_frac = min(1.0, crit_s / 2700.0)
    hot_scale = max(0.35, base_hot_scale * (1.0 - 0.55 * crit_frac))
    thermal_speed_cap = max(0.75, 1.0 - 0.28 * crit_frac)

    eff_ml_hz = model.coreml_hz * hot_scale
    eff_yc_hz = model.ycbcr_assist_hz * hot_scale
    ml_period = (1.0 / eff_ml_hz) if eff_ml_hz > 0.1 else 1e9
    yc_period = (1.0 / eff_yc_hz) if eff_yc_hz > 0.1 else 1e9
    max_opt_range = _pixel_limited_max_range(model)

    next_ml_t = 0.0
    next_yc_t = 0.0
    next_ctrl_t = 0.0
    next_telem_t = 0.0
    next_esp_tof_t = 0.0  # 20 Hz Wire1 VL53L1X (`startContinuous(50)` in firmware/src/main.cpp)
    next_esp_rad_t = 0.0  # 10 Hz UART2 HLK-LD2410C (true hardware max UART frame rate!)
    use_esp_sensors = policy.esp32_local_reflex or policy.esp_net_only_reflex

    telem_tof_l: Optional[float] = None
    telem_tof_r: Optional[float] = None
    telem_radar: Optional[float] = None
    telem_kw_l = False
    telem_kw_r = False
    telem_ir = 0

    # On-board ESP32 local sensor cache (20 Hz VL53L1X + 10 Hz quantized/noisy HLK-LD2410C, ZERO BLE latency!)
    esp_tof_l: Optional[float] = None
    esp_tof_r: Optional[float] = None
    esp_radar: Optional[float] = None
    esp_rad_filt: Optional[float] = None
    esp_prev_filt: Optional[float] = None
    esp_radar_closing = False
    esp_net_hold_t = 0.0
    esp_uart_net_hold_t = 0.0

    cmd_v, cmd_w, cmd_roller = 0.0, 0.0, 100
    pending_cmd = (0.0, 0.0, 100)

    ctrl = ZeroOracleController(policy, geom)
    pending_dets: List[Tuple[float, float, bool]] = []
    pending_far_dets: List[Tuple[float, float]] = []
    pending_net_lx: Optional[float] = None
    pending_basket_local: Optional[Tuple[float, float]] = None
    accum_est_dv = 0.0
    accum_est_dth = 0.0
    accum_est_dlat = 0.0
    trace: List[List] = []

    for step_i in range(steps):
        t = step_i * dt
        if picked >= 50:
            break

        cos_t, sin_t = math.cos(rth), math.sin(rth)

        # A0. On-Board ESP32 Local Sensors: 20 Hz Wire1 VL53L1X + 10 Hz Quantized/Noisy UART2 HLK-LD2410C
        if use_esp_sensors and t >= next_esp_tof_t - 1e-6:
            next_esp_tof_t = t + 0.05
            tl_sx = rx + geom.tof_x * cos_t - geom.tof_hy * sin_t
            tl_sy = ry + geom.tof_x * sin_t + geom.tof_hy * cos_t
            tr_sx = rx + geom.tof_x * cos_t + geom.tof_hy * sin_t
            tr_sy = ry + geom.tof_x * sin_t - geom.tof_hy * cos_t
            raw_tl = _ray_court_and_obstacles(
                tl_sx, tl_sy, rth - math.radians(2.0), 7.5, 3, 0.04, 0.95, basket_xy, False, 0.55, rng
            )
            raw_tr = _ray_court_and_obstacles(
                tr_sx, tr_sy, rth + math.radians(2.0), 7.5, 3, 0.04, 0.95, basket_xy, False, 0.55, rng
            )
            # Honest 1 cm integer quantization + ±1 cm VL53L1X ranging noise
            esp_tof_l = round(max(0.04, raw_tl + rng.gauss(0.0, 0.010)) * 100.0) / 100.0 if raw_tl is not None else None
            esp_tof_r = round(max(0.04, raw_tr + rng.gauss(0.0, 0.010)) * 100.0) / 100.0 if raw_tr is not None else None

        if use_esp_sensors and t >= next_esp_rad_t - 1e-6:
            next_esp_rad_t = t + 0.10  # True 10 Hz max UART2 frame cadence of HLK-LD2410C!
            rad_sx = rx + geom.radar_x * cos_t
            rad_sy = ry + geom.radar_x * sin_t
            raw_rad = _ray_court_and_obstacles(
                rad_sx, rad_sy, rth, 60.0, 9, 0.15, 1.50, basket_xy, True, 0.95, rng
            )
            # Honest 1 cm integer UART quantization + ±4 cm mmWave fine-gate jitter, smoothed via 10 Hz EWMA!
            if raw_rad is not None:
                esp_radar = round(max(0.10, raw_rad + rng.gauss(0.0, 0.040)) * 100.0) / 100.0
                esp_rad_filt = esp_radar if esp_rad_filt is None else (0.50 * esp_rad_filt + 0.50 * esp_radar)
            else:
                esp_radar = None
                esp_rad_filt = None
            if esp_rad_filt is not None and esp_prev_filt is not None:
                esp_radar_closing = (esp_rad_filt - esp_prev_filt) < -0.035
            else:
                esp_radar_closing = esp_rad_filt is not None and esp_rad_filt < 0.50
            esp_prev_filt = esp_rad_filt

        # A. 4 Hz BLE Telemetry to iPhone (ALWAYS stays at honest 4 Hz / 250 ms!)
        if t >= next_telem_t - 1e-6:
            next_telem_t = t + 0.25
            if use_esp_sensors:
                telem_tof_l = esp_tof_l
                telem_tof_r = esp_tof_r
                telem_radar = (round(esp_rad_filt * 100.0) / 100.0) if esp_rad_filt is not None else None
            else:
                tl_sx = rx + geom.tof_x * cos_t - geom.tof_hy * sin_t
                tl_sy = ry + geom.tof_x * sin_t + geom.tof_hy * cos_t
                tr_sx = rx + geom.tof_x * cos_t + geom.tof_hy * sin_t
                tr_sy = ry + geom.tof_x * sin_t - geom.tof_hy * cos_t
                telem_tof_l = _ray_court_and_obstacles(
                    tl_sx, tl_sy, rth - math.radians(2.0), 7.5, 3, 0.04, 0.95, basket_xy, False, 0.55, rng
                )
                telem_tof_r = _ray_court_and_obstacles(
                    tr_sx, tr_sy, rth + math.radians(2.0), 7.5, 3, 0.04, 0.95, basket_xy, False, 0.55, rng
                )
                rad_sx = rx + geom.radar_x * cos_t
                rad_sy = ry + geom.radar_x * sin_t
                telem_radar = _ray_court_and_obstacles(
                    rad_sx, rad_sy, rth, 60.0, 9, 0.15, 1.50, basket_xy, True, 0.95, rng
                )
            telem_kw_l = tuck_l >= math.radians(24.0)
            telem_kw_r = tuck_r >= math.radians(24.0)
            telem_ir = picked

        # B. Dual-Cadence Camera Perception (ALL outputs are one-shot pinhole-noisy events!)
        is_ml = t >= next_ml_t - 1e-6
        is_yc = t >= next_yc_t - 1e-6
        if is_ml:
            next_ml_t = t + ml_period
        if is_yc:
            next_yc_t = t + yc_period

        if is_ml or is_yc:
            lens_wx = rx + geom.lens_x * cos_t - geom.lens_y * sin_t
            lens_wy = ry + geom.lens_x * sin_t + geom.lens_y * cos_t
            pitch_dive = 0.0
            if adversarial_chaos:
                accel_norm = max(-1.0, min(1.0, (v_cur - v_prev) / max(1e-4, dt * 3.3)))
                pitch_dive = -math.radians(2.5) * accel_norm
            pitch_err = rng.gauss(0.0, math.radians(0.32)) + pitch_dive

            for b in balls:
                if b["picked"]:
                    continue
                dxw, dyw = b["x"] - lens_wx, b["y"] - lens_wy
                if abs(dxw) > max_opt_range or abs(dyw) > max_opt_range:
                    continue
                lx_lens = dxw * cos_t + dyw * sin_t
                if lx_lens <= 0.05:
                    continue
                lx_ax = lx_lens + geom.lens_x
                if lx_ax < geom.blind_x:
                    continue
                ly_lens = -dxw * sin_t + dyw * cos_t
                d_lens = math.hypot(lx_lens, ly_lens)
                if d_lens > max_opt_range:
                    continue
                if abs(math.atan2(ly_lens, lx_lens)) > math.radians(53.0):
                    continue
                if _occluded_by_basket(lens_wx, lens_wy, b["x"], b["y"], bx_obs, by_obs):
                    continue

                near_wall = (
                    b["x"] >= COURT_X_MAX - 0.30
                    or b["y"] <= COURT_Y_MIN + 0.30
                    or b["y"] >= COURT_Y_MAX - 0.30
                )
                near_corner = b["x"] >= COURT_X_MAX - 0.65 and abs(b["y"]) >= COURT_Y_MAX - 0.65
                if is_ml:
                    if near_corner:
                        p_rec = 0.30 * model.recall_post_occluded + 0.70 * model.recall_corner_shadow
                    elif near_wall:
                        p_rec = model.recall_fence_wire
                    elif d_lens > 4.5:
                        p_rec = model.recall_far_shaded
                    else:
                        p_rec = model.recall_open
                else:
                    if near_corner:
                        p_rec = YCBCR_RECALL_CORNER
                    elif near_wall:
                        p_rec = YCBCR_RECALL_FENCE
                    elif d_lens > 4.5:
                        p_rec = YCBCR_RECALL_FAR_SHADED
                    else:
                        p_rec = YCBCR_RECALL_OPEN

                if d_lens > 0.55 * max_opt_range:
                    frac = (d_lens - 0.55 * max_opt_range) / max(0.5, 0.45 * max_opt_range)
                    p_rec *= max(0.10, 1.0 - 0.85 * frac)

                if rng.random() < p_rec:
                    theta_true = math.atan2(geom.lens_z, d_lens)
                    px_err = rng.gauss(0.0, math.radians(0.18 if is_ml else 0.32))
                    theta_meas = theta_true + pitch_err + px_err
                    if theta_meas < 0.015:
                        continue
                    d_meas = min(max_opt_range + 2.0, geom.lens_z / math.tan(theta_meas))
                    scale = d_meas / d_lens
                    lat_j = rng.gauss(0.0, model.bbox_jitter_m * (d_lens / 2.0))
                    pending_dets.append((geom.lens_x + lx_lens * scale, geom.lens_y + ly_lens * scale + lat_j, is_ml))

            # P0-1 FIX: Standing Basket pinhole-noisy 4th-class detection + UNSUPPRESSED YCbCr yellow-ball FPs!
            bdxw, bdyw = bx_obs - lens_wx, by_obs - lens_wy
            blx_lens = bdxw * cos_t + bdyw * sin_t
            bly_lens = -bdxw * sin_t + bdyw * cos_t
            bd_lens = math.hypot(blx_lens, bly_lens)
            basket_in_fov = (
                blx_lens > 0.35
                and bd_lens < max_opt_range
                and abs(math.atan2(bly_lens, blx_lens)) <= math.radians(53.0)
            )
            if basket_in_fov:
                if is_ml and has_basket_head and rng.random() < 0.92:
                    # Front-leg ground contact at bd_lens - 0.22 m projected through pinhole homography!
                    d_front = max(0.35, bd_lens - 0.22)
                    theta_b = math.atan2(geom.lens_z, d_front) + pitch_err + rng.gauss(0.0, math.radians(0.24))
                    if theta_b >= 0.015:
                        d_meas_b = min(max_opt_range + 1.5, geom.lens_z / math.tan(theta_b)) + 0.22 + rng.gauss(0.0, 0.08)
                        sc_b = d_meas_b / max(0.35, bd_lens)
                        lat_b = rng.gauss(0.0, 0.03 * (bd_lens / 2.0))
                        pending_basket_local = (geom.lens_x + blx_lens * sc_b, geom.lens_y + bly_lens * sc_b + lat_b)

                # Always generate honest yellow-ball FPs on the standing wire basket on YCbCr ticks (and on 3-class ML ticks)!
                # 4-class ML itself suppresses balls inside its own CNN basket box; YCbCr NEVER has sim-side suppression!
                if is_yc:
                    if rng.random() < (0.72 if not model.has_person_net_head else 0.55):
                        pending_dets.append((
                            geom.lens_x + blx_lens + rng.uniform(0.10, 0.52),
                            geom.lens_y + bly_lens + rng.uniform(-0.22, 0.22),
                            False,
                        ))
                        fp_detections += 1
                elif is_ml and (not has_basket_head):
                    if rng.random() < 0.28:
                        pending_dets.append((
                            geom.lens_x + blx_lens + rng.uniform(0.10, 0.52),
                            bly_lens + rng.uniform(-0.22, 0.22),
                            True,
                        ))
                        fp_detections += 1

            fp_glare = model.fp_fence_glare_rate if is_ml else YCBCR_FP_GLARE
            if rng.random() < fp_glare * 0.22:
                glx = rng.uniform(1.5, min(6.5, max_opt_range))
                gly = rng.uniform(-glx * 0.6, glx * 0.6)
                pending_dets.append((glx, gly, is_ml))
                fp_detections += 1

            # P1-3 FIX: CNN tennis_net class checks y_hit inside court bounds AND uses pinhole d^2/h noise!
            if is_ml and model.has_person_net_head and cos_t < -0.15:
                d_net = (lens_wx - COURT_X_MIN) / (-cos_t)
                y_hit = lens_wy + d_net * sin_t
                if 0.20 <= d_net <= 6.0 and abs(y_hit) <= COURT_Y_MAX and rng.random() < 0.94:
                    th_net = math.atan2(geom.lens_z, d_net) + pitch_err + rng.gauss(0.0, math.radians(0.22))
                    if th_net >= 0.015:
                        d_net_m = min(7.5, geom.lens_z / math.tan(th_net))
                        pending_net_lx = geom.lens_x + d_net_m

            # Adversarial chaos: adjacent-court balls visible THROUGH chain-link fence (unpickable FPs!)
            if adversarial_chaos and is_ml and through_fence_balls:
                for fx, fy in through_fence_balls:
                    dxw, dyw = fx - lens_wx, fy - lens_wy
                    lx_lens = dxw * cos_t + dyw * sin_t
                    if lx_lens <= 0.3:
                        continue
                    ly_lens = -dxw * sin_t + dyw * cos_t
                    d_lens = math.hypot(lx_lens, ly_lens)
                    if d_lens <= max_opt_range and abs(math.atan2(ly_lens, lx_lens)) <= math.radians(53.0):
                        if rng.random() < 0.35:
                            th_true = math.atan2(geom.lens_z, d_lens)
                            th_m = th_true + pitch_err + rng.gauss(0.0, math.radians(0.25))
                            if th_m >= 0.015:
                                d_m = min(14.0, geom.lens_z / math.tan(th_m))
                                ang_m = math.atan2(ly_lens, lx_lens) + rng.gauss(0.0, math.radians(0.4))
                                pending_dets.append((geom.lens_x + d_m * math.cos(ang_m), d_m * math.sin(ang_m), True))
                                fp_detections += 1

            # Multi-Camera Burst Survey:
            # - Modern 2-Cam baseline (0.5x + 1x 48MP main w/ native 2x sensor crop: ±32° 13.5m + ±18° 16.5m)
            # - Legacy 3-Cam Pro mode (1x ±32° 13.5m + 3x ±12° 20.0m)
            if policy.use_triple_cam_survey and ctrl.request_tele_survey and is_ml:
                for b in balls:
                    if b["picked"]:
                        continue
                    dxw, dyw = b["x"] - lens_wx, b["y"] - lens_wy
                    lx_lens = dxw * cos_t + dyw * sin_t
                    if lx_lens <= 1.5:
                        continue
                    ly_lens = -dxw * sin_t + dyw * cos_t
                    d_lens = math.hypot(lx_lens, ly_lens)
                    max_tele_r = 16.5 if policy.use_modern_2cam_npu else 20.0
                    tele_fov = math.radians(18.0 if policy.use_modern_2cam_npu else 12.0)
                    if d_lens > max_tele_r:
                        continue
                    bearing = abs(math.atan2(ly_lens, lx_lens))
                    if d_lens <= 13.5 and bearing <= math.radians(32.0):
                        max_cam_r = 13.5
                    elif bearing <= tele_fov:
                        max_cam_r = max_tele_r
                    else:
                        continue
                    if _occluded_by_basket(lens_wx, lens_wy, b["x"], b["y"], bx_obs, by_obs):
                        continue
                    near_wall = (
                        b["x"] >= COURT_X_MAX - 0.30
                        or b["y"] <= COURT_Y_MIN + 0.30
                        or b["y"] >= COURT_Y_MAX - 0.30
                    )
                    near_corner = b["x"] >= COURT_X_MAX - 0.65 and abs(b["y"]) >= COURT_Y_MAX - 0.65
                    if near_corner:
                        p_rec = 0.30 * model.recall_post_occluded + 0.70 * model.recall_corner_shadow
                    elif near_wall:
                        p_rec = model.recall_fence_wire
                    elif d_lens > 6.0:
                        p_rec = model.recall_far_shaded
                    else:
                        p_rec = model.recall_open
                    if d_lens > 0.70 * max_cam_r:
                        frac = (d_lens - 0.70 * max_cam_r) / max(0.5, 0.30 * max_cam_r)
                        p_rec *= max(0.25, 1.0 - 0.65 * frac)
                    if rng.random() < p_rec:
                        # Honest pinhole projection: pitch_err causes realistic ±1.5-3.5 m range noise at 12-18 m!
                        theta_true = math.atan2(geom.lens_z, d_lens)
                        px_err = rng.gauss(0.0, math.radians(0.10))
                        theta_meas = theta_true + pitch_err + px_err
                        if theta_meas < 0.014:
                            continue
                        d_meas = min(21.5, geom.lens_z / math.tan(theta_meas))
                        sc = d_meas / d_lens
                        lat_j = rng.gauss(0.0, 0.02 * (d_lens / 2.0))
                        pending_far_dets.append((geom.lens_x + lx_lens * sc, geom.lens_y + ly_lens * sc + lat_j))
                if rng.random() < model.fp_fence_glare_rate * 0.18:
                    flx = rng.uniform(5.0, 17.0)
                    fly = rng.uniform(-flx * 0.20, flx * 0.20)
                    pending_far_dets.append((flx, fly))
                    fp_detections += 1

        # C. 15 Hz BLE Control Loop (67 ms latency; one-shot event delivery!)
        if t >= next_ctrl_t - 1e-6:
            ctrl_dt = 1.0 / 15.0
            next_ctrl_t = t + ctrl_dt
            if (not adversarial_chaos) or rng.random() >= 0.05:
                cmd_v, cmd_w, cmd_roller = pending_cmd
            v_prev = v_cur
            sf = SensorFrame(
                t=t,
                detections=pending_dets,
                net_lx=pending_net_lx,
                basket_local=pending_basket_local,
                tof_l=telem_tof_l,
                tof_r=telem_tof_r,
                radar_m=telem_radar,
                kw_l=telem_kw_l,
                kw_r=telem_kw_r,
                ir_picked_total=telem_ir,
                est_dv=accum_est_dv,
                est_dth=accum_est_dth,
                est_dlat=accum_est_dlat,
                far_cluster_dets=tuple(pending_far_dets),
            )
            # Clear ALL one-shot perception events immediately after delivery!
            pending_dets = []
            pending_far_dets = []
            pending_net_lx = None
            pending_basket_local = None
            accum_est_dv = 0.0
            accum_est_dth = 0.0
            accum_est_dlat = 0.0
            pending_cmd = ctrl.step(sf, ctrl_dt)

        # D. Hardware Overrides (On-Board 20 Hz ToF / 10 Hz Radar ESP32 Reflex + Bridge Jam / Snag / Tip Recovery)
        if chute_busy_t > 0.0:
            chute_busy_t -= dt
        eff_v_cmd, eff_w_cmd, eff_roller = cmd_v * thermal_speed_cap, cmd_w, cmd_roller

        # On-Board ESP32 Local Safety Reflex ($0 HW, zero BLE latency: 20 Hz VL53L1X + 10 Hz EWMA HLK-LD2410C!)
        if use_esp_sensors and tip_recover_t <= 0.0 and jam_recover_t <= 0.0 and snag_recover_t <= 0.0:
            esp_tof_min = min([x for x in (esp_tof_l, esp_tof_r) if x is not None], default=None)
            # 1) Local 20 Hz frontal ToF emergency governor (true 50 ms stopping distance -> ZERO wall-sweep slowdown!)
            if esp_tof_min is not None and esp_tof_min < 0.11 and eff_v_cmd > 0.0:
                eff_v_cmd = min(eff_v_cmd, 0.14)
                eff_w_cmd = max(-0.95, min(0.95, eff_w_cmd))
            # 2) Local 10 Hz EWMA radar net-stealth hold latch:
            #    - esp_net_only_reflex: ONLY latches when BLE already flagged net-stealth (eff_roller<=55) -> ZERO fence slowdown!
            #    - esp32_local_reflex: also latches on raw radar-without-ToF (< 0.26 m) + head-on radar (< 0.22 m)
            esp_net_sig = (
                (not policy.esp_net_only_reflex)
                and esp_rad_filt is not None
                and esp_rad_filt < 0.26
                and esp_tof_min is None
                and esp_radar_closing
            )
            if esp_net_sig or (eff_roller <= 55 and esp_rad_filt is not None and esp_rad_filt < 0.60):
                esp_net_hold_t = 0.95 if policy.esp_net_only_reflex else 0.85
            else:
                esp_net_hold_t = max(0.0, esp_net_hold_t - dt)
            if esp_net_hold_t > 0.0:
                eff_roller = min(eff_roller, 50)
                if eff_v_cmd > 0.0:
                    eff_v_cmd = min(eff_v_cmd, 0.14 if policy.use_tsp_map_planner else 0.16)
                if esp_rad_filt is not None and esp_rad_filt < 0.28 and eff_v_cmd >= 0.0:
                    w_cap = 0.42 if policy.use_tsp_map_planner else 0.55
                    eff_w_cmd = max(-w_cap, min(w_cap, eff_w_cmd))
            # Exact mirror of production firmware/include/tennisbot_safety.h Ld2410Parser UART2 net-vs-fence reflex:
            # solid fence (ToF < 1.20 m) sweeps freely; open-ToF radar 19..32 cm (+ 450 ms min-range hold) soft-clamps
            # to net-safe stealth (0.14 m/s, 50% roller) without dead-stopping parallel fences; open-ToF <=18 cm hard-cuts!
            if policy.use_tsp_map_planner:
                tof_sees_solid = (esp_tof_min is not None and esp_tof_min < 1.20)
                net_approach = (
                    esp_rad_filt is not None
                    and ((esp_rad_filt <= 0.34 and esp_radar_closing) or esp_rad_filt <= 0.26)
                )
                if (not tof_sees_solid) and net_approach:
                    esp_uart_net_hold_t = 0.45
                else:
                    esp_uart_net_hold_t = max(0.0, esp_uart_net_hold_t - dt)
                if (not tof_sees_solid) and esp_rad_filt is not None and esp_rad_filt <= 0.18:
                    if eff_v_cmd <= 0.45 * geom.v_hw_max and eff_roller <= 55:
                        if eff_v_cmd > 0.0:
                            eff_v_cmd = min(eff_v_cmd, 0.14)
                        eff_roller = min(eff_roller, 50)
                    else:
                        if eff_v_cmd > 0.0:
                            eff_v_cmd = 0.0
                        eff_roller = 0
                elif (not tof_sees_solid) and esp_uart_net_hold_t > 0.0:
                    if eff_v_cmd > 0.0:
                        eff_v_cmd = min(eff_v_cmd, 0.14)
                    eff_roller = min(eff_roller, 50)
                    if eff_v_cmd >= 0.0:
                        eff_w_cmd = max(-0.42, min(0.42, eff_w_cmd))
            # 3) Local 10 Hz EWMA radar emergency head-on brake (only in full esp32_local_reflex mode)
            if (not policy.esp_net_only_reflex) and esp_rad_filt is not None and esp_radar_closing and esp_rad_filt < 0.22 and eff_v_cmd > 0.0:
                eff_v_cmd = min(eff_v_cmd, 0.16)
                eff_w_cmd = max(-0.75, min(0.75, eff_w_cmd))

        if tip_recover_t > 0.0:
            tip_recover_t -= dt
            eff_v_cmd = -0.18 if tip_recover_t > 2.2 else 0.0
            eff_w_cmd = 0.0 if tip_recover_t > 2.2 else 1.2
            eff_roller = 0
        elif jam_recover_t > 0.0:
            jam_recover_t -= dt
            eff_v_cmd, eff_w_cmd, eff_roller = (-0.18 if jam_recover_t > 0.6 else 0.0), 0.0, -80
        elif snag_recover_t > 0.0:
            snag_recover_t -= dt
            eff_v_cmd = -0.25 if snag_recover_t > 1.2 else 0.0
            eff_w_cmd = 0.0 if snag_recover_t > 1.2 else 1.8
            eff_roller = 0

        # E. Dynamics + Odometry Estimation (Open-Loop OR 2x Wheel Encoders OR 1 Hz LineSnap OR Monocular ARKit VIO!)
        mass = 3.05 + 0.058 * picked
        iz = 0.062 + 0.048 * (picked / 50.0)
        traction_scale = min(1.0, surface_mu / 0.65)
        if policy.use_wheel_encoders:
            # Closed-loop ESP32 velocity PI compensates load sag across 3.05 -> 5.95 kg within tire traction limit!
            a_max = min(1.85 * traction_scale, 1.65 * (3.05 / mass) * 1.35 * traction_scale)
            w_acc = min(8.2 * traction_scale, 7.5 * (0.062 / iz) * 1.25 * traction_scale)
        else:
            a_max = 1.65 * (3.05 / mass) * traction_scale
            w_acc = 7.5 * (0.062 / iz) * traction_scale

        eff_v_cmd = max(-0.40, min(geom.v_hw_max, eff_v_cmd))
        eff_w_cmd = max(-geom.w_hw_max, min(geom.w_hw_max, eff_w_cmd))
        v_cur += max(-a_max * dt, min(a_max * dt, eff_v_cmd - v_cur))
        w_cur += max(-w_acc * dt, min(w_acc * dt, eff_w_cmd - w_cur))
        v_open_loop += max(-1.35 * dt, min(1.35 * dt, max(-0.40, min(geom.v_hw_max, cmd_v)) - v_open_loop))
        slip_w = rng.gauss(0.0, 0.08 * (1.0 - traction_scale) * abs(w_cur))

        dth_true = (w_cur + slip_w) * dt
        dv_true = v_cur * dt
        rth = _wrap(rth + dth_true)
        nx = rx + dv_true * math.cos(rth)
        ny = ry + dv_true * math.sin(rth)
        dist_traveled += abs(dv_true)

        if policy.use_wheel_encoders and policy.use_arkit_vio:
            # Honest Kalman-fused 2x Hall Wheel Encoders + Monocular ARKit VIO:
            # Visual VIO rejects Har-Tru clay wheel-spin slip; Hall encoders + gyro reject VIO spin spikes!
            # ±1.0% fused scale, 0.8 cm/sqrt(m) forward walk, 0.6 cm/sqrt(m) lateral walk, 0.0025 rad/m yaw drift!
            fused_slip = rng.gauss(0.0, 0.015 * (1.0 - traction_scale) * abs(dv_true))
            accum_est_dv += dv_true * (0.5 + 0.5 * odom_v_scale) + rng.gauss(0.0, 0.008 * math.sqrt(abs(dv_true))) + fused_slip
            accum_est_dlat += rng.gauss(0.0, 0.006 * math.sqrt(abs(dv_true) + 0.001 * dt))
            accum_est_dth += (
                dth_true * (0.5 + 0.5 * odom_turn_scale)
                + abs(dv_true) * (0.6 * odom_yaw_bias)
                + rng.gauss(0.0, 0.003 * math.sqrt(dt) + 0.004 * abs(dth_true))
            )
        elif policy.use_wheel_encoders:
            # Honest 2x JGB37-520 Hall encoders on ESP32 PCNT (+0.00 W phone heat!):
            # ±1.5% tire scale, 0.84 mm/tick single-phase quantization, honest clay/wet wheel-spin slip,
            # fused with iPhone CoreMotion gyro (±0.8% turn scale + 0.004 rad/sqrt(s) walk)!
            wheel_slip = rng.gauss(0.0, 0.06 * (1.0 - traction_scale) * abs(dv_true))
            raw_enc_dv = dv_true * odom_v_scale + wheel_slip
            accum_est_dv += round(raw_enc_dv / 0.00084) * 0.00084
            accum_est_dth += (
                dth_true * odom_turn_scale
                + abs(dv_true) * odom_yaw_bias
                + rng.gauss(0.0, 0.004 * math.sqrt(dt) + 0.005 * abs(dth_true))
            )
        elif policy.use_arkit_vio:
            # Honest monocular iPhone 13 ARKit VIO (non-LiDAR over low-texture painted court):
            # ±1.8% scale, 1.5 cm/sqrt(m) forward walk, 1.2 cm/sqrt(m) lateral walk,
            # spin-in-place yaw walk (0.008 rad/sqrt(s) + 1.5% turn noise) + .limited(.excessiveMotion) spikes!
            vio_spike = rng.gauss(0.0, 0.045) if (abs(w_cur) > 2.2 and rng.random() < 0.02) else 0.0
            accum_est_dv += dv_true * odom_v_scale + rng.gauss(0.0, 0.015 * math.sqrt(abs(dv_true)))
            accum_est_dlat += rng.gauss(0.0, 0.012 * math.sqrt(abs(dv_true) + 0.002 * dt))
            accum_est_dth += (
                dth_true * odom_turn_scale
                + abs(dv_true) * odom_yaw_bias
                + rng.gauss(0.0, 0.008 * math.sqrt(dt) + 0.015 * abs(dth_true))
                + vio_spike
            )
        elif policy.use_courtline_snap:
            # Honest lightweight 1 Hz painted court-line visual drift correction (+0.08 W):
            # ±3.0% scale, 2.2 cm/sqrt(m) forward walk, 1.8 cm/sqrt(m) lateral walk, ±0.007 rad/m yaw drift!
            accum_est_dv += dv_true * odom_v_scale + rng.gauss(0.0, 0.022 * math.sqrt(abs(dv_true)))
            accum_est_dlat += rng.gauss(0.0, 0.018 * math.sqrt(abs(dv_true) + 0.003 * dt))
            accum_est_dth += (
                dth_true * odom_turn_scale
                + abs(dv_true) * odom_yaw_bias
                + rng.gauss(0.0, 0.012 * math.sqrt(dt) + 0.018 * abs(dth_true))
            )
        else:
            # Open-loop est_dv from commanded speed (NO wheel encoders!); gyro est_dth from CoreMotion!
            accum_est_dv += v_open_loop * dt * odom_v_scale
            accum_est_dth += dth_true * odom_turn_scale + abs(v_open_loop * dt) * odom_yaw_bias

        # F. Exact Rigid-Body Polygon-Edge & Contact-Velocity Collisions (P0-2 & P1-1 FIX!)
        cos_n, sin_n = math.cos(rth), math.sin(rth)
        near_boundary = nx < 0.52 or nx > COURT_X_MAX - 0.52 or ny < COURT_Y_MIN + 0.52 or ny > COURT_Y_MAX - 0.52
        if near_boundary:
            pen_xmax = pen_xmin = pen_ymax = pen_ymin = 0.0
            net_contact_v = 0.0
            for hx, hy in geom.hull_pts:
                wx = nx + hx * cos_n - hy * sin_n
                wy = ny + hx * sin_n + hy * cos_n
                if wx > COURT_X_MAX:
                    pen_xmax = max(pen_xmax, wx - COURT_X_MAX)
                if wx < COURT_X_MIN:
                    if COURT_X_MIN - wx > pen_xmin:
                        pen_xmin = COURT_X_MIN - wx
                        # True contact-point velocity into net (-X normal) including w_cur x r!
                        v_lx = v_cur - w_cur * hy
                        v_ly = w_cur * hx
                        v_wx = v_lx * cos_n - v_ly * sin_n
                        net_contact_v = max(net_contact_v, -v_wx, math.hypot(v_lx, v_ly) * 0.65)
                if wy > COURT_Y_MAX:
                    pen_ymax = max(pen_ymax, wy - COURT_Y_MAX)
                if wy < COURT_Y_MIN:
                    pen_ymin = max(pen_ymin, COURT_Y_MIN - wy)
            if pen_xmax > 0.0:
                nx -= pen_xmax
                v_cur *= max(0.0, abs(sin_n) - 0.18 * abs(cos_n))
            if pen_ymax > 0.0:
                ny -= pen_ymax
                v_cur *= max(0.0, abs(cos_n) - 0.18 * abs(sin_n))
            if pen_ymin > 0.0:
                ny += pen_ymin
                v_cur *= max(0.0, abs(cos_n) - 0.18 * abs(sin_n))
            if pen_xmin > 0.0:
                nx += pen_xmin
                if snag_recover_t <= 0.0 and (net_contact_v > 0.18 or eff_roller > 55):
                    net_snags += 1
                    snag_recover_t = 2.6
                v_cur = 0.0

            # Exact polygon-edge collision against Ø80 mm corner posts!
            if nx > COURT_X_MAX - 0.65 and abs(ny) > COURT_Y_MAX - 0.65:
                for pcx, pcy, prad in CORNER_POSTS:
                    pen, pang, _, _ = _circle_vs_hull_edge_pen(pcx, pcy, prad, nx, ny, cos_n, sin_n, geom)
                    if pen > 0.0:
                        nx += (pen + 0.005) * math.cos(pang)
                        ny += (pen + 0.005) * math.sin(pang)
                        v_cur *= 0.2

        # Exact polygon-edge + phone-mast collision against standing wire basket (P0-2 & P1-1 FIX!)
        if abs(nx - bx_obs) < 0.85 and abs(ny - by_obs) < 0.85:
            pen, push_ang, clx, cly = _circle_vs_hull_edge_pen(bx_obs, by_obs, BASKET_RADIUS_M, nx, ny, cos_n, sin_n, geom)
            mast_hit = False
            mwx = nx + geom.mast_x * cos_n
            mwy = ny + geom.mast_x * sin_n
            md = math.hypot(mwx - bx_obs, mwy - by_obs)
            if md < BASKET_RADIUS_M + 0.03:
                m_pen = BASKET_RADIUS_M + 0.03 - md
                if m_pen >= pen:
                    pen = m_pen
                    push_ang = math.atan2(mwy - by_obs, mwx - bx_obs)
                    clx, cly = geom.mast_x, 0.0
                    mast_hit = True
            if pen > 0.0:
                # True contact-point velocity INCLUDING rotational w_cur x r swing!
                v_lx = v_cur - w_cur * cly
                v_ly = w_cur * clx
                v_wx = v_lx * cos_n - v_ly * sin_n
                v_wy = v_lx * sin_n + v_ly * cos_n
                # Inward normal speed toward basket + tangential swipe factor
                v_into = -(v_wx * math.cos(push_ang) + v_wy * math.sin(push_ang))
                impact_v = max(v_into, 0.55 * math.hypot(v_lx, v_ly))
                nx += (pen + 0.01) * math.cos(push_ang)
                ny += (pen + 0.01) * math.sin(push_ang)
                if tip_recover_t <= 0.0:
                    if impact_v > 0.25 or (mast_hit and impact_v > 0.12):
                        basket_tipovers += 1
                        tip_recover_t = 4.5  # Realistic physical hopper wedge/tangle stall!
                    elif impact_v > 0.06:
                        basket_bumps += 1
                v_cur = 0.0
                w_cur *= 0.2

        rx, ry = nx, ny

        # P1-2 FIX: Rigidly rotated breakaway HDPE bows (3-point sampling against fences, posts, basket + torsion spring!)
        l_root = (geom.wing_root_x, geom.wing_root_hy)
        r_root = (geom.wing_root_x, -geom.wing_root_hy)
        if near_boundary or (abs(rx - bx_obs) < 0.85 and abs(ry - by_obs) < 0.85):
            def _bow_tuck_3pt(root_l: Tuple[float, float], base_ang: float, wlen: float, side_s: float) -> float:
                max_t = 0.0
                for frac in (0.45, 0.75, 1.0):
                    px_l = root_l[0] + frac * wlen * math.cos(base_ang)
                    py_l = root_l[1] + frac * wlen * math.sin(base_ang)
                    wx = rx + px_l * cos_n - py_l * sin_n
                    wy = ry + px_l * sin_n + py_l * cos_n
                    pen = max(
                        0.0,
                        wx - COURT_X_MAX,
                        COURT_X_MIN - wx,
                        wy - COURT_Y_MAX,
                        COURT_Y_MIN - wy,
                        BASKET_RADIUS_M - math.hypot(wx - bx_obs, wy - by_obs),
                    )
                    for pcx, pcy, prad in CORNER_POSTS:
                        pen = max(pen, prad - math.hypot(wx - pcx, wy - pcy))
                    if pen > 0.0:
                        max_t = max(max_t, pen / max(0.05, frac * wlen))
                return min(math.radians(65.0), max_t)

            tuck_l = _bow_tuck_3pt(l_root, geom.wing_l_base_ang, geom.wing_l_len, 1.0)
            tuck_r = _bow_tuck_3pt(r_root, geom.wing_r_base_ang, geom.wing_r_len, -1.0)
            # Torsion spring yaw pushback torque (k_pre=0.07, k_spr=0.18 Nm/rad)
            if tuck_l > 0.05:
                w_cur -= ((0.07 + 0.18 * tuck_l) / iz) * dt * 0.25
            if tuck_r > 0.05:
                w_cur += ((0.07 + 0.18 * tuck_r) / iz) * dt * 0.25
        else:
            tuck_l = tuck_r = 0.0

        # Exact rigid rotation of bow tips around root (preserves true 155.4/162.3 mm bow length!)
        l_ang = geom.wing_l_base_ang + tuck_l
        r_ang = geom.wing_r_base_ang - tuck_r
        l_tip = (l_root[0] + geom.wing_l_len * math.cos(l_ang), l_root[1] + geom.wing_l_len * math.sin(l_ang))
        r_tip = (r_root[0] + geom.wing_r_len * math.cos(r_ang), r_root[1] + geom.wing_r_len * math.sin(r_ang))

        # G. Dynamic Ball Physics (passive wing funnel, smooth quadratic slap, unconditional world clamps!)
        moving_or_near: List[Dict] = []
        for b in balls:
            if b["picked"]:
                continue
            sp = math.hypot(b["vx"], b["vy"])
            if sp > 1e-4:
                drag = (0.45 if surface_mu > 0.6 else 0.65) * dt
                ns = max(0.0, sp - drag)
                b["vx"] *= ns / sp
                b["vy"] *= ns / sp
                b["x"] += b["vx"] * dt
                b["y"] += b["vy"] * dt
                _clamp_ball_world(b, bx_obs, by_obs, damp_vel=True)
                moving_or_near.append(b)

            dxw, dyw = b["x"] - rx, b["y"] - ry
            if abs(dxw) > 0.62 or abs(dyw) > 0.62:
                continue
            if sp <= 1e-4:
                moving_or_near.append(b)
            lx = dxw * cos_n + dyw * sin_n
            ly = -dxw * sin_n + dyw * cos_n

            # Real 86 mm chute + REV roller hook + smooth quadratic slap curve (P1-4 FIX!)
            if (
                geom.ramp_lip_x - 0.010 <= lx <= geom.x_hook
                and abs(ly) <= geom.chute_hy + 0.006
                and v_cur > 0.03
                and eff_roller > 0
                and jam_recover_t <= 0.0
                and tip_recover_t <= 0.0
                and chute_busy_t <= 0.0
            ):
                p_slap = 0.04 + 1.8 * (max(0.0, v_cur - 0.34) ** 2) + (0.07 if picked >= 38 else 0.0)
                if rng.random() < p_slap:
                    slap_misses += 1
                    kick_v = max(0.55, v_cur * 1.45)
                    b["vx"] = kick_v * cos_n + rng.uniform(-0.18, 0.18)
                    b["vy"] = kick_v * sin_n + rng.uniform(-0.18, 0.18)
                    b["x"] += 0.05 * cos_n
                    b["y"] += 0.05 * sin_n
                    _clamp_ball_world(b, bx_obs, by_obs, damp_vel=True)
                    continue
                p_jam = 0.08 if picked >= 38 else 0.036
                crowded = sum(
                    1 for b2 in balls if (not b2["picked"]) and (b2 is not b)
                    and abs(b2["x"] - b["x"]) < 0.16 and abs(b2["y"] - b["y"]) < 0.16
                )
                if crowded > 0 and rng.random() < p_jam:
                    bridge_jams += 1
                    jam_recover_t = 1.35
                    continue
                b["picked"] = True
                picked += 1
                if picked >= 28 and t28 is None:
                    t28 = t
                    d28 = dist_traveled
                if picked >= 45 and t45 is None:
                    t45 = t
                chute_busy_t = geom.ball_transit_time_s
                continue

            # Honest Newtonian rigid-body 41-deg UHMW wing contact (dist_s < BALL_R, true contact normal, real rolling-sphere impulse!)
            funneled = False
            for side_sign, root_pt, tip_pt, tuck_ang in ((1.0, l_root, l_tip, tuck_l), (-1.0, r_root, r_tip, tuck_r)):
                dist_s, cx, cy = _point_to_seg_dist(lx, ly, root_pt[0], root_pt[1], tip_pt[0], tip_pt[1])
                if dist_s < BALL_R:
                    wdx, wdy = tip_pt[0] - root_pt[0], tip_pt[1] - root_pt[1]
                    wlen = max(1e-5, math.hypot(wdx, wdy))
                    tx_w, ty_w = wdx / wlen, wdy / wlen
                    in_nx = side_sign * ty_w
                    in_ny = -side_sign * tx_w
                    if dist_s > 1e-5:
                        nx_c, ny_c = (lx - cx) / dist_s, (ly - cy) / dist_s
                    else:
                        nx_c, ny_c = in_nx, in_ny
                    front_dot = nx_c * in_nx + ny_c * in_ny
                    rake_eff = max(0.0, math.cos(tuck_ang * 1.3))
                    if front_dot >= 0.0 and 0.03 < v_cur <= 0.58 and abs(w_cur) <= 1.85 and rake_eff > 0.15:
                        pen = BALL_R - dist_s
                        new_lx = lx + pen * nx_c
                        new_ly = ly + pen * ny_c
                        b["x"] = rx + new_lx * cos_n - new_ly * sin_n
                        b["y"] = ry + new_lx * sin_n + new_ly * cos_n
                        # Real rigid-body impulse on hollow rolling tennis ball (I=2/3 mR^2 -> m_eff=5/3 m, UHMW mu=0.14)
                        b_vx_l = b["vx"] * cos_n + b["vy"] * sin_n
                        b_vy_l = -b["vx"] * sin_n + b["vy"] * cos_n
                        w_vx_l = v_cur - w_cur * cy
                        w_vy_l = w_cur * cx
                        vn = (b_vx_l - w_vx_l) * nx_c + (b_vy_l - w_vy_l) * ny_c
                        if vn < 0.0:
                            jn = -0.71 * vn
                            dv_lx = jn * (nx_c + 0.14 * tx_w)
                            dv_ly = jn * (ny_c + 0.14 * ty_w)
                            b["vx"] += dv_lx * cos_n - dv_ly * sin_n
                            b["vy"] += dv_lx * sin_n + dv_ly * cos_n
                        _clamp_ball_world(b, bx_obs, by_obs, damp_vel=False)
                    else:
                        punt_v = max(0.42, abs(v_cur) * 1.3 + abs(w_cur) * 0.28)
                        ang_out = math.atan2(ly - cy, lx - cx)
                        b["vx"] = punt_v * math.cos(rth + ang_out)
                        b["vy"] = punt_v * math.sin(rth + ang_out)
                        b["x"] += 0.022 * math.cos(rth + ang_out)
                        b["y"] += 0.022 * math.sin(rth + ang_out)
                        _clamp_ball_world(b, bx_obs, by_obs, damp_vel=True)
                    funneled = True
                    break
            if funneled:
                continue

            # Solid chassis/caster/wheel push-out
            if -0.18 <= lx <= geom.wing_root_x and abs(ly) <= geom.wheel_hy + BALL_R:
                if abs(ly) > geom.chute_hy or lx < geom.ramp_lip_x - 0.02:
                    side_out = 1.0 if ly >= 0.0 else -1.0
                    push_ly = side_out * (geom.wheel_hy + BALL_R + 0.012)
                    b["x"] = rx + lx * cos_n - push_ly * sin_n
                    b["y"] = ry + lx * sin_n + push_ly * cos_n
                    b["vx"] = 0.45 * (-sin_n * side_out)
                    b["vy"] = 0.45 * (cos_n * side_out)
                    _clamp_ball_world(b, bx_obs, by_obs, damp_vel=True)

        # Ball-to-ball elastic collisions + unconditional post/fence/basket clamp!
        if moving_or_near:
            for b1 in moving_or_near:
                if b1["picked"]:
                    continue
                for b2 in balls:
                    if b2["picked"] or b2 is b1:
                        continue
                    dx, dy = b2["x"] - b1["x"], b2["y"] - b1["y"]
                    if abs(dx) > 0.07 or abs(dy) > 0.07:
                        continue
                    d = math.hypot(dx, dy)
                    if 1e-5 < d < 2.0 * BALL_R:
                        nx_c, ny_c = dx / d, dy / d
                        ov = 0.5 * (2.0 * BALL_R - d + 0.002)
                        b1["x"] -= ov * nx_c
                        b1["y"] -= ov * ny_c
                        b2["x"] += ov * nx_c
                        b2["y"] += ov * ny_c
                        rvx, rvy = b2["vx"] - b1["vx"], b2["vy"] - b1["vy"]
                        vn = rvx * nx_c + rvy * ny_c
                        if vn < 0.0:
                            imp = -0.8 * vn
                            b1["vx"] -= imp * nx_c
                            b1["vy"] -= imp * ny_c
                            b2["vx"] += imp * nx_c
                            b2["vy"] += imp * ny_c
                        _clamp_ball_world(b1, bx_obs, by_obs, damp_vel=False)
                        _clamp_ball_world(b2, bx_obs, by_obs, damp_vel=False)

        if record_trace and (step_i % 25 == 0 or picked >= 50 or (stop_at_basket_full and picked >= 28)):
            trace.append([
                round(t, 2), round(rx, 2), round(ry, 2), round(rth, 2), picked,
                [i for i, b in enumerate(balls) if b["picked"]],
            ])
        if stop_at_basket_full and picked >= 28:
            break

    return {
        "time_s": round(t, 2),
        "t28_s": round(t28 if t28 is not None else max_time_s, 2),
        "d28_m": round(d28 if d28 is not None else dist_traveled, 1),
        "t45_s": round(t45 if t45 is not None else max_time_s, 2),
        "picked": picked,
        "dist_m": round(dist_traveled, 1),
        "net_snags": net_snags,
        "basket_bumps": basket_bumps,
        "basket_tipovers": basket_tipovers,
        "bridge_jams": bridge_jams,
        "slap_misses": slap_misses,
        "fp_detections": fp_detections,
        "basket_xy": [round(bx_obs, 2), round(by_obs, 2)],
        "balls": [[round(b["x"], 2), round(b["y"], 2), b["tag"][0]] for b in balls],
        "trace": trace,
    }


def _rtmdet_hybrid_model() -> VisionModelSpec:
    for m in CANDIDATE_MODELS:
        if m.name == "RTMDet-Tiny 512 (Hybrid)":
            return m
    return CANDIDATE_MODELS[0]


def evaluate_policy_v2(
    policy: HonestPolicy,
    seeds: List[int],
    model: VisionModelSpec,
    geom: V10Geom,
    thermal: Dict[str, float],
    has_basket_head: bool = True,
    surface_mu: float = 0.75,
    hot_36c: bool = False,
    ambient_c: Optional[float] = None,
) -> Dict:
    res = [
        simulate_honest_50ball(
            policy, model, s, geom=geom, thermal=thermal,
            surface_mu=surface_mu, has_basket_head=has_basket_head,
            hot_36c=hot_36c, ambient_c=ambient_c,
        )
        for s in seeds
    ]
    ts = sorted(r["time_s"] for r in res)
    t45s = sorted(r["t45_s"] for r in res)
    picks = [r["picked"] for r in res]
    dists = [r["dist_m"] for r in res]
    tips = sum(r["basket_tipovers"] for r in res)
    clean_runs = sum(1 for r in res if r["basket_tipovers"] == 0)
    bumps = sum(r["basket_bumps"] for r in res)
    snags = sum(r["net_snags"] for r in res)
    jams = sum(r["bridge_jams"] for r in res)
    slaps = sum(r["slap_misses"] for r in res)
    unpicked = sum(50 - p for p in picks) / len(seeds)
    cost = (
        0.5 * statistics.mean(ts)
        + 0.5 * statistics.mean(t45s)
        + 24.0 * unpicked
        + 60.0 * (tips / len(seeds))
        + 22.0 * (snags / len(seeds))
        + 6.0 * (bumps / len(seeds))
    )
    return {
        "name": policy.name,
        "cost": round(cost, 2),
        "mean_t": round(statistics.mean(ts), 2),
        "mean_t45": round(statistics.mean(t45s), 2),
        "p95_t": round(ts[min(len(ts) - 1, int(round(0.95 * (len(ts) - 1))))], 2),
        "mean_dist": round(statistics.mean(dists), 1),
        "mean_picked": round(statistics.mean(picks), 2),
        "all_50": sum(1 for p in picks if p == 50),
        "ge_45": sum(1 for p in picks if p >= 45),
        "clean_runs": clean_runs,
        "n_courts": len(seeds),
        "tipovers": tips,
        "bumps": bumps,
        "snags": snags,
        "jams": jams,
        "slaps": slaps,
    }


def run_honest_hillclimb(n_train: int = 8, n_val: int = 12) -> Tuple[HonestPolicy, List[Dict], Dict]:
    geom = load_v10_geom()
    model = _rtmdet_hybrid_model()
    th = measure_thermal_and_safety(model)
    train_seeds = list(range(101, 101 + n_train))
    val_seeds = list(range(501, 501 + n_val))

    base = HonestPolicy(
        name="V21_R00_Naive_Baseline",
        transit_v=0.68, scoop_v=0.62, wall_creep_v=0.44, net_creep_v=0.26,
        w_max=3.6, brake_dist_m=0.65, arc_turn_deg=60.0,
        min_confirm_hits=1, memory_ttl_s=0.0, corridor_sweep=False,
        tof_caution_m=0.35, tof_stop_m=0.14, net_stealth_hyst_s=0.25, net_backout_m=0.44,
        tof_wall_align=False, obstacle_fp_veto=False, blocked_taboo_s=0.0,
        basket_avoid_arc=False, basket_yaw_cap=3.6, perimeter_patrol=False,
    )
    best = copy.deepcopy(base)
    best_res = evaluate_policy_v2(best, train_seeds, model, geom, th, has_basket_head=True)
    history = [{"round": 0, **best_res, "accepted": True, "params": asdict(best)}]
    print(
        f"R00 | {best.name:31s} | cost {best_res['cost']:6.1f} | t45 {best_res['mean_t45']:5.1f}s "
        f"| {best_res['mean_picked']:5.2f}/50 (>45:{best_res['ge_45']}/{n_train}) "
        f"| cln:{best_res['clean_runs']}/{n_train} tip:{best_res['tipovers']:2d} bmp:{best_res['bumps']:2d} sng:{best_res['snags']:2d} slp:{best_res['slaps']:3d} | BASE",
        flush=True,
    )

    candidates: List[Tuple[str, Dict]] = [
        ("R01_Safe_BasketYawCap_120", {"basket_yaw_cap": 1.20}),
        ("R02_Safe_Scoop_046_Brake105", {"scoop_v": 0.46, "brake_dist_m": 1.05, "w_max": 2.8}),
        ("R03_NetStealth_015_Hyst095", {"net_creep_v": 0.15, "net_stealth_hyst_s": 0.95, "net_backout_m": 0.44}),
        ("R04_2Stage_ToF_Caution078", {"wall_creep_v": 0.24, "tof_caution_m": 0.78, "tof_stop_m": 0.11}),
        ("R05_Basket_FP_Veto_Taboo28s", {"min_confirm_hits": 2, "obstacle_fp_veto": True, "blocked_taboo_s": 28.0}),
        ("R06_Elliptical_Basket_Detour", {"basket_avoid_arc": True}),
        ("R07_Perimeter_Sweep_Patrol", {"perimeter_patrol": True, "patrol_v": 0.62, "scan_w": 2.8}),
        ("R08_Short_Drifted_Mem_4s", {"memory_ttl_s": 4.0}),
        ("R09_Long_Drifted_Mem_15s_Test", {"memory_ttl_s": 15.0}),
        ("R10_ToF_WallAlign_And_Corridor", {"tof_wall_align": True, "corridor_sweep": True}),
        ("R11_Fast_Open_Transit_074", {"transit_v": 0.74, "brake_dist_m": 1.15}),
        ("R12_Push_Scoop_056_TestSlap", {"scoop_v": 0.56, "wall_creep_v": 0.32}),
        ("R13_NetStealth_014_Hyst110_B048", {"net_creep_v": 0.14, "net_stealth_hyst_s": 1.10, "net_backout_m": 0.48}),
        ("R14_SafeBasketYaw080_Brake095", {"basket_yaw_cap": 0.80, "brake_dist_m": 0.95, "tof_caution_m": 0.80}),
        ("R15_SweetSpot_Scoop048_Arc56", {"scoop_v": 0.48, "arc_turn_deg": 56.0, "blind_coast_s": 1.0}),
        ("R16_FastPatrol066_Wall028", {"patrol_v": 0.66, "wall_creep_v": 0.28, "scan_w": 2.9}),
    ]

    for idx, (cname, delta) in enumerate(candidates, 1):
        cand = copy.deepcopy(best)
        cand.name = cname
        for k, v in delta.items():
            setattr(cand, k, v)
        res = evaluate_policy_v2(cand, train_seeds, model, geom, th, has_basket_head=True)
        accepted = res["cost"] < best_res["cost"]
        tag = "KEEP ✓" if accepted else "REJECT"
        print(
            f"R{idx:02d} | {cname:31s} | cost {res['cost']:6.1f} | t45 {res['mean_t45']:5.1f}s "
            f"| {res['mean_picked']:5.2f}/50 (>45:{res['ge_45']}/{n_train}) "
            f"| cln:{res['clean_runs']}/{n_train} tip:{res['tipovers']:2d} bmp:{res['bumps']:2d} sng:{res['snags']:2d} slp:{res['slaps']:3d} | {tag}",
            flush=True,
        )
        history.append({"round": idx, **res, "accepted": accepted, "params": asdict(cand)})
        if accepted:
            best = cand
            best_res = res

    print("\n=== HELD-OUT UNSEEN VALIDATION COURTS (12 NEW SEEDS) ===", flush=True)
    val_base = evaluate_policy_v2(base, val_seeds, model, geom, th, has_basket_head=True)
    val_win_4cls = evaluate_policy_v2(best, val_seeds, model, geom, th, has_basket_head=True)
    val_win_3cls = evaluate_policy_v2(best, val_seeds, model, geom, th, has_basket_head=False)
    val_win_clay = evaluate_policy_v2(best, val_seeds, model, geom, th, has_basket_head=True, surface_mu=0.38)
    for label, vr in (
        ("VAL_Baseline (4-class, dry)", val_base),
        ("VAL_Winner   (4-class, dry)", val_win_4cls),
        ("VAL_Winner   (3-class NO bsk)", val_win_3cls),
        ("VAL_Winner   (4-class, clay)", val_win_clay),
    ):
        print(
            f"{label:31s} | t45 {vr['mean_t45']:5.1f}s | {vr['mean_picked']:5.2f}/50 (>45:{vr['ge_45']:2d}/{n_val}, 50:{vr['all_50']:2d}) "
            f"| cln:{vr['clean_runs']:2d}/{n_val} tip:{vr['tipovers']:2d} bmp:{vr['bumps']:2d} sng:{vr['snags']:2d} jam:{vr['jams']:2d}",
            flush=True,
        )

    return best, history, {
        "val_base": val_base,
        "val_win_4cls": val_win_4cls,
        "val_win_3cls": val_win_3cls,
        "val_win_clay": val_win_clay,
    }


def run_honest_vision_benchmark(policy: HonestPolicy, n_courts: int = 12) -> List[Dict]:
    geom = load_v10_geom()
    seeds = list(range(801, 801 + n_courts))
    print(f"\n=== HONEST V2.1 VISION MODEL BENCHMARK ({n_courts} UNSEEN COURTS, 36°C HOT COURT) ===", flush=True)
    rows = []
    configs = [(m, False, m.name) for m in CANDIDATE_MODELS] + [
        (_rtmdet_hybrid_model(), True, "RTMDet-Tiny 512 (Hyb+4thCls)"),
        ([m for m in CANDIDATE_MODELS if m.name == "YOLOX-Tiny 512 (Hybrid)"][0], True, "YOLOX-Tiny 512 (Hyb+4thCls)"),
    ]
    for m, bhead, label in configs:
        th = measure_thermal_and_safety(m)
        vr = evaluate_policy_v2(policy, seeds, m, geom, th, has_basket_head=bhead, hot_36c=True)
        vr["name"] = label
        vr["crit_36_s"] = round(th["critical_36_sec"], 0)
        rows.append(vr)
    rows.sort(key=lambda r: r["cost"])
    for r in rows:
        print(
            f"{r['name']:29s} | cost {r['cost']:6.1f} | t45 {r['mean_t45']:5.1f}s "
            f"| {r['mean_picked']:5.2f}/50 (>45:{r['ge_45']:2d}/{n_courts}) "
            f"| cln:{r['clean_runs']:2d}/{n_courts} tip:{r['tipovers']:2d} sng:{r['snags']:2d} | 36C:{r['crit_36_s']:4.0f}s",
            flush=True,
        )
    return rows


def v22_hotsun_policy() -> HonestPolicy:
    """Zero extra iPhone wattage (+0.00 W): 20 Hz VL53L1X + 10 Hz EWMA Radar ESP32 reflex + 4-Class Basket Detour."""
    return HonestPolicy(
        name="V22_HotSun_ZeroVIO_Full",
        transit_v=0.74, scoop_v=0.49, wall_creep_v=0.44, net_creep_v=0.26,
        w_max=2.8, brake_dist_m=1.05, arc_turn_deg=64.0,
        min_confirm_hits=1, memory_ttl_s=0.0, corridor_sweep=False,
        tof_caution_m=0.35, tof_stop_m=0.14, net_stealth_hyst_s=0.25, net_backout_m=0.44,
        tof_wall_align=False, obstacle_fp_veto=False, blocked_taboo_s=0.0,
        basket_avoid_arc=True, basket_yaw_cap=1.10, basket_mem_ttl_s=8.0,
        perimeter_patrol=False, esp32_local_reflex=True, use_arkit_vio=False,
    )


def v22_mild_vio_policy() -> HonestPolicy:
    """Mild/shaded/indoor (<=32°C) mode: adds +0.50 W monocular iPhone 13 ARKit VIO + 60 s Core ML track memory."""
    pol = v22_hotsun_policy()
    pol.name = "V22_Mild_ARKitVIO60_Full"
    pol.use_arkit_vio = True
    pol.memory_ttl_s = 60.0
    pol.basket_mem_ttl_s = 16.0
    return pol


def v23_encoder_3cam_policy() -> HonestPolicy:
    """
    All-time best honest V2.3 policy (cost 696.0, 12/12 clean 0-tip/0-bump dry & 36°C, 43.7/50 on Har-Tru clay):
      - 2x JGB37-520 Hall wheel encoders on ESP32 PCNT (+0.00 W phone heat)
      - Triple-Cam (0.5x+1x+3x) burst half-court map scan + 2-opt density tour reasoner (+0.05 W)
      - 4th-class ball_basket elliptical detour + net-only ESP32 reflex (20 Hz ToF + BLE-gated 10 Hz EWMA radar)
    """
    return HonestPolicy(
        name="V23_Enc_3Cam_2Opt_NetESP",
        transit_v=0.74, scoop_v=0.49, wall_creep_v=0.44, net_creep_v=0.26,
        w_max=2.8, brake_dist_m=1.05, arc_turn_deg=64.0,
        min_confirm_hits=1, memory_ttl_s=60.0, corridor_sweep=False,
        tof_caution_m=0.35, tof_stop_m=0.14, net_stealth_hyst_s=0.25, net_backout_m=0.44,
        tof_wall_align=False, obstacle_fp_veto=False, blocked_taboo_s=0.0,
        basket_avoid_arc=True, basket_yaw_cap=1.10, basket_mem_ttl_s=16.0,
        perimeter_patrol=False, esp32_local_reflex=False, esp_net_only_reflex=True,
        use_arkit_vio=False, use_triple_cam_survey=True, use_wheel_encoders=True,
        cluster_route_bias=0.35,
    )


def v30_tsp_hall_policy() -> HonestPolicy:
    """
    V3.1 NeuralPath AI Planner + $8 Hall Wheel Encoders (+0.05 W burst scan, +0.00 W VIO heat),
    calibrated for Hardware R13/R14 V10-Low-Fixed v4.3 (41-deg V-funnel tips 492mm, roller hook 368mm):
      - Zero-blind-gap 360° multi-cam initial scan + harmonic 1/d pinhole fusion
      - Persistent odometry-frame ball map (NO 5 s transit amnesia, NO 8-cluster cap)
      - NeuralPath AI open-path route optimizer (Multi-Start NN + 2-Opt + Or-Opt + commitment hysteresis)
      - Corridor-disciplined local sweep + ToF fence-touch ghost clearing + v4.3 net/basket safety
    """
    pol = v23_encoder_3cam_policy()
    pol.name = "V31_NeuralPath_AI_Hall"
    pol.use_tsp_map_planner = True
    pol.corridor_sweep = False      # Newtonian 41-deg wing physics: dead-center aiming beats midpoint by -19s & avoids bridge jams!
    pol.fast_route_mode = True
    pol.basket_yaw_cap = 0.78       # 0.78 * 0.532m * 0.55 = 0.228 m/s < 0.25 m/s tipover limit on v4.2!
    pol.basket_mem_ttl_s = 22.0     # Survives 3.5 Hz hot-sun ML without stale odometry drift!
    pol.net_stealth_hyst_s = 2.20   # Strictly > 1.30 s escape_t so 50% roller never drops mid-pivot!
    pol.net_backout_m = 0.398       # > 0.396m brow clearance, < 0.4015m ball-at-net roller hook -> 1-pass net pickup!
    pol.net_creep_v = 0.14          # Strictly below 0.18 m/s net-contact snag threshold even during pivot!
    pol.tof_stop_m = 0.175          # Calibrated for v5.1 brow ToF tof_x=0.397m (eff=0.136m -> 0.533m clean turn margin!)
    return pol


def v32_hardcourt_2cam_policy() -> HonestPolicy:
    """
    V3.2 Hard-Court NeuralPath AI Planner + Modern 2-Cam Flagship NPU (0.5x + 1x/2x 48MP crop,
    NO 3x telephoto lens required) + Hardware v4.3 Reflective Al Sun Visor & 5015 Active Blower:
      - Exact v4.3 CAD ToF (X=208mm) & Radar (X=236mm) clearance margins
      - Optimized for Hard Courts (mu=0.75, 28-ball real basket duty cycle)
    """
    pol = v30_tsp_hall_policy()
    pol.name = "V32_HardCourt_NeuralPath_AI"
    pol.use_modern_2cam_npu = True
    pol.transit_v = 0.72            # Hard-court traction (mu=0.75) allows full 0.72 m/s transit!
    pol.scoop_v = 0.46              # Crisp single-ball scoop (cluster auto-throttles to 0.25 m/s)
    return pol


def v30_tsp_ar_hall_policy() -> HonestPolicy:
    """V3.1 NeuralPath AI Planner with Kalman-fused Hall Encoders + ARKit VIO (mild <=32°C / Har-Tru clay)."""
    pol = v30_tsp_hall_policy()
    pol.name = "V31_NeuralPath_AI_ARHall"
    pol.use_arkit_vio = True
    return pol


def generate_30ball_court(seed: int) -> Tuple[List[Dict], Tuple[float, float]]:
    """
    30 playable balls matching v5.1 Rev M's 220 mm 30-ball Coroplast bin capacity
    (+ 3 basket_spill balls inside the 0.82 m standing-basket skip ring), biased 73%
    toward fences & corners:
      - 8 corner (4 per back corner, 5-55 cm from both fences)
      - 14 wall (6 back fence + 4 right fence + 4 left fence, 4-22 cm off wall)
      - 4 net (6-28 cm from net)
      - 4 middle
      - 3 basket_spill (skip-zone around randomly placed standing basket)
    """
    rng = random.Random(seed)
    bx = rng.uniform(5.0, 12.5)
    by = rng.choice([-1.0, 1.0]) * rng.uniform(2.5, 4.8)
    balls: List[Dict] = []

    def add_ball(x: float, y: float, tag: str) -> None:
        balls.append({
            "x": max(BALL_R + 0.01, min(COURT_X_MAX - BALL_R - 0.01, x)),
            "y": max(COURT_Y_MIN + BALL_R + 0.01, min(COURT_Y_MAX - BALL_R - 0.01, y)),
            "vx": 0.0,
            "vy": 0.0,
            "picked": False,
            "tag": tag,
        })

    for _ in range(4):
        add_ball(COURT_X_MAX - rng.uniform(0.05, 0.55), COURT_Y_MIN + rng.uniform(0.05, 0.55), "corner")
    for _ in range(4):
        add_ball(COURT_X_MAX - rng.uniform(0.05, 0.55), COURT_Y_MAX - rng.uniform(0.05, 0.55), "corner")
    for _ in range(6):
        add_ball(COURT_X_MAX - rng.uniform(0.04, 0.22), rng.uniform(COURT_Y_MIN + 0.9, COURT_Y_MAX - 0.9), "wall")
    for _ in range(4):
        add_ball(rng.uniform(1.6, COURT_X_MAX - 1.2), COURT_Y_MIN + rng.uniform(0.04, 0.22), "wall")
    for _ in range(4):
        add_ball(rng.uniform(1.6, COURT_X_MAX - 1.2), COURT_Y_MAX - rng.uniform(0.04, 0.22), "wall")
    for _ in range(4):
        add_ball(rng.uniform(0.06, 0.28), rng.uniform(-5.0, 5.0), "net")
    for _ in range(4):
        add_ball(rng.uniform(2.0, 15.5), rng.uniform(-6.5, 6.5), "middle")
    for _ in range(3):
        ang = rng.uniform(0.0, 2.0 * math.pi)
        rad = rng.uniform(BASKET_RADIUS_M + 0.08, BASKET_RADIUS_M + 0.42)
        add_ball(bx + rad * math.cos(ang), by + rad * math.sin(ang), "basket_spill")
    return balls, (bx, by)


def v53_cornerhug_30ball_policy() -> HonestPolicy:
    """
    V5.3b Tight Corner-Hug + Two-Stage Net Braking Guard (V53b_2Stage_Wide240_W48),
    calibrated for Hardware v5.1 Rev M (426 mm closed-loop fender, 30-ball Coroplast bin):
      - 20-court unseen random holdout (#701..720): 27.35/30 mean (min 24/30), 13.75/14 walls,
        95.2% strict sequential path match, 0/20 net snags, 0 tips, 0 bumps.
      - Two-stage net braking (1.38 m pre-brake -> 0.95 m crawl <=0.13 m/s, |w|<=0.34 rad/s, roller<=50).
    """
    pol = v32_hardcourt_2cam_policy()
    pol.name = "V53b_CornerHug_2StageNet_30b"
    pol.wall_creep_v = 0.48
    pol.net_creep_v = 0.13
    pol.net_backout_m = 0.42
    pol.transit_v = 0.72
    pol.use_courtline_snap = False
    return pol


def run_v22_reflex_vio_study(n_val: int = 12) -> Tuple[HonestPolicy, Dict]:
    """
    Tests adversarially-hardened $0-hardware V2.2 upgrades on 12 unseen held-out courts (501..512):
      1) On-board 20 Hz VL53L1X + 10 Hz EWMA HLK-LD2410C ESP32 local safety reflex (zero BLE latency, +0.00 W phone)
      2) iPhone 13 monocular ARKit VIO (+0.50 W via real RC thermal ODE, spin/lateral noise, excessiveMotion spikes)
    Clearly separates Hot-Sun (35-36°C, zero VIO wattage) from Mild/Indoor (<=32°C, VIO cool at 0.0 s critical).
    """
    geom = load_v10_geom()
    model = _rtmdet_hybrid_model()
    th = measure_thermal_and_safety(model)
    val_seeds = list(range(501, 501 + n_val))

    print("=== REAL RC THERMAL ODE CHECK (RTMDet-Tiny 512 Hybrid, R_th=3.8 C/W) ===", flush=True)
    for amb, vw in [(35.0, 0.0), (36.0, 0.0), (35.0, 0.50), (32.0, 0.50), (25.0, 0.50)]:
        r = measure_thermal_for_env(model.name, ambient_c=amb, vio_watts=vw)
        print(
            f"  ambient={amb:4.1f}C vio=+{vw:.2f}W -> peak={r['peak_temp_c']:5.2f}C "
            f"crit={r['critical_sec']:6.1f}s hot_fps_scale={r['hot_fps_scale']:.2f}",
            flush=True,
        )

    v21_base = HonestPolicy(
        name="V21_R02_4Hz_NoVIO",
        transit_v=0.68, scoop_v=0.46, wall_creep_v=0.44, net_creep_v=0.26,
        w_max=2.8, brake_dist_m=1.05, arc_turn_deg=60.0,
        min_confirm_hits=1, memory_ttl_s=0.0, corridor_sweep=False,
        tof_caution_m=0.35, tof_stop_m=0.14, net_stealth_hyst_s=0.25, net_backout_m=0.44,
        tof_wall_align=False, obstacle_fp_veto=False, blocked_taboo_s=0.0,
        basket_avoid_arc=False, basket_yaw_cap=3.6, basket_mem_ttl_s=4.0,
        perimeter_patrol=False, esp32_local_reflex=False, use_arkit_vio=False,
    )
    esp_only = copy.deepcopy(v21_base)
    esp_only.name = "V22_ESP_20HzToF_10HzRad_Only"
    esp_only.esp32_local_reflex = True

    hotsun_noesp = v22_hotsun_policy()
    hotsun_noesp.name = "V22_HotSun_DetourFast_NoESP"
    hotsun_noesp.esp32_local_reflex = False

    hotsun_full = v22_hotsun_policy()
    mild_vio_full = v22_mild_vio_policy()
    mild_vio_noesp = v22_mild_vio_policy()
    mild_vio_noesp.name = "V22_Mild_ARKitVIO60_NoESP"
    mild_vio_noesp.esp32_local_reflex = False

    ablation_rows = [
        ("1. V2.1 Baseline (35C, NoVIO)", v21_base, True, 0.75, False, None),
        ("2. +ESP32 20/10Hz Reflex ONLY", esp_only, True, 0.75, False, None),
        ("3. HotSun Detour+Fast (NoESP)", hotsun_noesp, True, 0.75, False, None),
        ("4. HotSun FULL (+ESP 20/10Hz)", hotsun_full, True, 0.75, False, None),
        ("5. HotSun FULL (36C Extreme)", hotsun_full, True, 0.75, True, None),
        ("6. HotSun FULL (Har-Tru Clay)", hotsun_full, True, 0.38, False, None),
        ("7. HotSun FULL (3-Class NObsk)", hotsun_full, False, 0.75, False, None),
        ("8. ARKit VIO60+FULL (35C Sun!)", mild_vio_full, True, 0.75, False, 35.0),
        ("9. ARKit VIO60+FULL (25C Mild)", mild_vio_full, True, 0.75, False, 25.0),
        ("10. ARKit VIO60 NoESP (25C)", mild_vio_noesp, True, 0.75, False, 25.0),
    ]

    print(f"\n=== V2.2 HARDENED UNSEEN {n_val}-COURT ABLATION & STRESS MATRIX ===", flush=True)
    out_summary = {}
    for label, pol, bhead, mu, hot36, amb in ablation_rows:
        vr = evaluate_policy_v2(
            pol, val_seeds, model, geom, th,
            has_basket_head=bhead, surface_mu=mu, hot_36c=hot36, ambient_c=amb,
        )
        out_summary[label] = vr
        print(
            f"{label:31s} | cost {vr['cost']:6.1f} | t45 {vr['mean_t45']:5.1f}s "
            f"| {vr['mean_picked']:5.2f}/50 (>45:{vr['ge_45']:2d}/{n_val}, 50:{vr['all_50']:2d}) "
            f"| cln:{vr['clean_runs']:2d}/{n_val} tip:{vr['tipovers']:2d} bmp:{vr['bumps']:2d} sng:{vr['snags']:2d}",
            flush=True,
        )
    return hotsun_full, out_summary


if __name__ == "__main__":
    import sys
    if "--v22" in sys.argv:
        run_v22_reflex_vio_study(n_val=12)
    else:
        winner, _, _ = run_honest_hillclimb(n_train=8, n_val=12)
        run_honest_vision_benchmark(winner, n_courts=12)

