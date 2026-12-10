#!/usr/bin/env python3
"""
TennisBot V8.8 Zero-Blindspot Wide-Ski Cantilever Leaf-Spring Physics + Wall/Corner-Prioritized
Vision Model Closed-Loop Benchmark Suite (100% Non-Oracle Controller & Dual-Cadence Vision).

Models exact V8.8 Zero-Blindspot hardware geometry (f0c7da1, 35/35 CSG 0.00 mm³) from
cad/v8_belt_assembly.scad & memory/handoffs/2026-12-10-hardware-v87-to-app.md §4:
  - 52 mm uniform-height (Z=4..56 mm) Twin-Tip Sideways-Ski sweepers at Y = ±206 mm (412 mm, +4..10 mm/side > tires)
  - Tapered 6.2->5.0 mm cantilevered TPU 95A blade (21.5 deg inward-rolling funnel, root backed at x_axle=346+dx mm)
  - CLOSED decoupled 3-pleat S-fold return ribbon + direct 3.6 mm striker tongue polygon: zero rear ball-trapping!
  - Torsional spring stiffness k_theta in [0.59 (warm), 0.88 (nominal), 1.18 (cold)] N*m/rad, max corner tuck 58 deg
  - 6-point leaf+ski collision sampling, exact 1.0 moment arm, rotational ski slip friction mu_ski in {0.12, 0.45}
  - Hard 58-deg stop push-out + normal velocity cancellation against 13.5 N wheel traction limit (2.9 kg loaded mass)
  - 2x VL53L1X IR ToF at x_axle=336 (X_cad=238), Y=±58, Z=105 mm (±6 deg yaw, 15 deg ROI, 0.95 m sun range)
  - Exact LandscapeRight 0.5x camera lens at (143.8, +52.0, 438.6) mm @ -15.0 deg (106 deg HFOV, 0.50 m nose blind spot)

Zero-Oracle Guarantee:
  - Pure 1-bit binary KW11-3Z switches (direct striker tongue fires at >=5.5 deg; never reads continuous bend angle).
  - Never reads chassis rigid-hull wall_hit, scenario flags (has_y, bottom_gap, is_outside, has_net),
    global fence x=0, or 360-deg X-ray ball positions.
  - Enforces 106 deg camera HFOV + 0.50 m nose blind-spot with short-term odometry track memory (blind-coast)
    and glare-FP confirmation.
  - Net rejection uses robot-local camera depth (lx_b > latest_net_lx + 0.030).

Vision Benchmark Rigor:
  - Honest dual-cadence Hybrid pipeline matching TennisBotVisionManager.swift: Core ML ticks at coreml_hz
    (CNN recall/FP/jitter + tennis_net) while intermediate 15 Hz YCbCr ticks use true YCbCr shadow/post recall
    & glare FP rate, carrying forward fresh Core ML ball boxes (<=250 ms) when YCbCr returns empty.
  - Resolution-normalized COCO AP_small scaling (corrects 416^2 vs 640^2 native eval mismatch).
  - 45-min 35°C AND 36°C (+1°C hot-court margin) thermal endurance measured live via sim_model_efficiency.py.
  - Note: A15 Bionic ANE latencies & power are analytical pre-Gate-0a estimates (verify via Xcode Performance Report).
"""

from __future__ import annotations

from functools import lru_cache
import math
import random
import statistics
from dataclasses import dataclass
from typing import Dict, List, Optional, Tuple

from sim_edge_physics import AXLE_CAD_X, BALL_R, BOT_IZ, BOT_MASS
import sim_model_efficiency as sme

# Exact V8.8 Zero-Blindspot CAD constants (axle-centered: x_axle = X_cad - AXLE_CAD_X = X_cad + 0.098)
OX = AXLE_CAD_X  # -0.098 m
V88_BOT_MASS = 2.9  # kg loaded V8.8 chassis (1,277 g printed)
V88_BOT_IZ = BOT_IZ * (V88_BOT_MASS / BOT_MASS)
V87_P1_X_AXLE = 0.2648 - OX  # 0.3628 m
V87_P1_Z = 0.0739
V87_FLAP_R = 0.0569
V87_RAMP_X_AXLE = 0.1992 - OX  # 0.2972 m (V8.8 Z=3.5 mm raised lip)
V87_FLAP_HOOK_X = V87_P1_X_AXLE + math.sqrt(V87_FLAP_R**2 - (V87_P1_Z - (BALL_R + 0.012))**2)  # 0.4121 m
V87_CAM_X_AXLE = 0.1438 - OX  # 0.2418 m (LandscapeRight 0.5x lens @ Z=438.6 mm, mount_height_m=0.439)
V87_CAM_Y_AXLE = 0.0520       # +52 mm left in robot axle frame
V87_CAM_Z_MOUNT = 0.4386      # 0.439 m exact lens height (-15.0 deg pitch, 0.000 mm coaxial detent)
V87_NOSE_BLIND_X = 0.50       # 0.439 m @ -15 deg, 86 deg VFOV -> bottom edge hits court at x_axle ~ 0.50-0.51 m
V87_HALF_HFOV_RAD = math.radians(53.0)  # 106 deg HFOV
V88_TOF_X_AXLE = 0.2380 - OX  # 0.3360 m (V8.8 front 2x VL53L1X cheek flange)
V88_TOF_HALF_Y = 0.0580       # ±58 mm lateral ToF pose
V88_FUNNEL_HALF_W = 0.2060    # ±206 mm (412 mm total width, +4..10 mm/side past tires)

# Drive motor traction cap: 2x JGB37-520 @ 10.5V on acrylic court (~13.5 N total push force)
MAX_DRIVE_TRACTION_N = 13.5
KW11_TRIGGER_RAD = math.radians(5.5)  # V8.8 direct 3.6 mm striker tongue binary 1-bit closure (>= 5.5 deg)

# Classical 320x240 YCbCr reference parameters (also used for Hybrid intermediate frames!)
YCBCR_RECALL_OPEN = 0.92
YCBCR_RECALL_FENCE = 0.68
YCBCR_RECALL_CORNER = 0.56
YCBCR_RECALL_POST = 0.46
YCBCR_RECALL_FAR_SHADED = 0.62
YCBCR_FP_GLARE = 0.24
YCBCR_JITTER_M = 0.032


@dataclass(frozen=True)
class VisionModelSpec:
    name: str
    license_id: str
    weights_license: str
    input_w: int
    input_h: int
    params_m: float
    gflops_at_res: float
    coco_ap_small_native: float   # Published COCO AP_s (%) at native_eval_res
    native_eval_res: int          # Native COCO evaluation square resolution (416 or 640)
    policy: str
    ane_ms_est: float             # Analytical A15 FP16 ANE latency estimate (ms; verify in Xcode!)
    ane_power_w_est: float        # Analytical active ANE+DRAM power estimate (W)
    coreml_hz: float              # Active Core ML cadence during CHASE (Hz)
    ycbcr_assist_hz: float        # 0 if CoreML-only, else 15 Hz YCbCr intermediate tracker
    ane_ops_clean: bool           # Pure Core ML FP16 ANE compatible (no GridSample/DeformConv)
    swift_decoder_ready: bool     # Supported directly by TennisBotVisionManager.swift
    recall_open: float
    recall_far_shaded: float      # Shaded far open-court ball (~1.5-2.8 m)
    recall_fence_wire: float      # Ball flush against galvanized chain-link mesh
    recall_corner_shadow: float   # Ball in shadowed 90° corner apex
    recall_post_occluded: float   # Ball partially occluded by Ø73 mm corner post
    fp_fence_glare_rate: float    # Probability per Core ML frame of transient fence glare FP
    bbox_jitter_m: float          # 1-sigma ground-plane noise at 1.0 m
    has_person_net_head: bool     # Native 3-class (ball, person, tennis_net) head
    thermal_governor: bool        # Smooth thermal governor + early-exit far tiles
    person_alert_boost: bool      # Instant 15 Hz CoreML snap on person <= 3.5 m
    notes: str


def _normalize_aps_to_res(ap_s_native: float, native_res: int, w: int, h: int) -> float:
    """
    Normalizes published COCO AP_small from native_res^2 (416^2 or 640^2) to target W*H.
    Uses empirical small-object pixel-area scaling (+4.0 AP_s per e-fold of pixel area;
    matches YOLOX-Tiny 416^2 -> 640^2 ~+3.5 AP_s without penalizing 416-evaluated models).
    """
    area_ratio = (w * h) / float(native_res * native_res)
    return ap_s_native + 4.0 * math.log(max(0.25, area_ratio))


def _recall_from_norm_aps(ap_s_norm: float, difficulty: float) -> float:
    """
    Monotonic transfer-recall curve anchored to resolution-normalized COCO AP_small (%).
    difficulty: 0.0 (open near), 0.75 (shaded open far), 1.0 (fence wire),
                1.35 (shadowed 90° corner), 1.70 (Ø73 mm post occlusion).
    """
    eff_cap = max(0.20, min(1.15, ap_s_norm / 22.0))
    logit = 3.55 - difficulty * (1.75 - 0.85 * eff_cap)
    return round(1.0 / (1.0 + math.exp(-logit)), 3)


def _build_candidate_models() -> List[VisionModelSpec]:
    """8 Permissive-license vision candidates (ADR-0006: Apache-2.0 / MIT only)."""
    specs_raw = [
        # (name, lic, w_lic, w, h, params_m, gflops, ap_s_nat, nat_res, policy, ane_ms, pwr_w,
        #  ml_hz, ycbcr_hz, ane_clean, swift_ok, fp_glare, jitter, has_pnet, tgov, pboost, notes)
        (
            "YCbCr-320 (Classical)", "MIT", "N/A", 320, 240, 0.0, 0.01, 6.0, 320,
            "15Hz CPU-only", 1.6, 0.45, 0.0, 15.0, True, True, YCBCR_FP_GLARE, YCBCR_JITTER_M, False, True, False,
            "Zero person/net classes; fails net-mesh rejection & shadowed corner recall",
        ),
        (
            "YOLOX-Nano 416 (15Hz)", "Apache-2.0", "Apache-2.0", 416, 416, 0.91, 1.08, 10.0, 416,
            "15Hz Always-On", 4.6, 1.65, 15.0, 0.0, True, True, 0.055, 0.022, True, False, False,
            "Tiny 0.91M params, low AP_s (10.0% @ 416) limits corner-post crescent recall",
        ),
        (
            "YOLOX-Tiny 640 (15Hz Base)", "Apache-2.0", "Apache-2.0", 640, 480, 5.06, 11.4, 14.7, 416,
            "15Hz Always-On", 9.2, 2.25, 15.0, 0.0, True, True, 0.030, 0.012, True, False, False,
            "Strong when cool, but hits 35°C sun .critical thermal cliff (22+ min!)",
        ),
        (
            "YOLOX-Tiny 512 (Hybrid)", "Apache-2.0", "Apache-2.0", 512, 384, 5.06, 7.3, 14.7, 416,
            "Hybrid 15Hz YCbCr + 5Hz ML", 6.75, 1.95, 5.0, 15.0, True, True, 0.032, 0.015, True, True, True,
            "Apache-2.0 code+weights, simplest YOLOX export, strong 35/36°C thermal headroom",
        ),
        (
            "YOLOX-S 512 (Hybrid)", "Apache-2.0", "Apache-2.0", 512, 384, 9.00, 12.8, 23.2, 640,
            "Hybrid 15Hz YCbCr + 5Hz ML", 11.4, 2.55, 5.0, 15.0, True, True, 0.020, 0.012, True, True, True,
            "High capacity, but 12.8 GFLOPs / 2.55 W sits 0.3°C from 35°C thermal cliff (fails at 36°C)",
        ),
        (
            "RTMDet-Tiny 512 (Hybrid)", "Apache-2.0", "Apache-2.0", 512, 384, 4.89, 3.9, 22.9, 640,
            "Hybrid 15Hz YCbCr + 5Hz ML", 5.8, 1.82, 5.0, 15.0, True, True, 0.018, 0.012, True, True, True,
            "CSPNeXt 5x5 DWConv: 3.9 GFLOPs, best 35/36°C thermal headroom, Apache-2.0 code+weights, Swift cols=7 ready",
        ),
        (
            "RTMDet-Tiny 512 (10Hz ML)", "Apache-2.0", "Apache-2.0", 512, 384, 4.89, 3.9, 22.9, 640,
            "10Hz Pure CoreML + Gov", 5.8, 1.82, 10.0, 0.0, True, True, 0.018, 0.012, True, True, True,
            "Pure 10 Hz Core ML (zero YCbCr shadow drop or glare FP!), still 0s .critical at 35°C",
        ),
        (
            "YOLOv9-MIT-T+P2 512 (Hyb)", "MIT", "Scratch-Only", 512, 384, 2.40, 5.4, 24.0, 640,
            "Hybrid 15Hz YCbCr + 5Hz ML", 8.9, 2.20, 5.0, 15.0, True, True, 0.016, 0.011, True, True, True,
            "Stride-4 P2 head strong on occluded crescents, but official YOLOv9 weights are GPL-3.0 (train scratch only)",
        ),
    ]
    out: List[VisionModelSpec] = []
    for row in specs_raw:
        (
            name, lic, w_lic, w, h, pm, gf, aps_nat, nat_res, pol, ms, pwr, mhz, yhz,
            clean, swift_ok, fpg, jit, pnet, tgov, pbst, notes,
        ) = row
        if not pnet:
            r_open, r_far, r_wire, r_cnr, r_post = (
                YCBCR_RECALL_OPEN, YCBCR_RECALL_FAR_SHADED, YCBCR_RECALL_FENCE, YCBCR_RECALL_CORNER, YCBCR_RECALL_POST
            )
        else:
            ap_norm = _normalize_aps_to_res(aps_nat, nat_res, w, h)
            r_open = _recall_from_norm_aps(ap_norm, 0.0)
            r_far = _recall_from_norm_aps(ap_norm, 0.75)
            r_wire = _recall_from_norm_aps(ap_norm, 1.0)
            r_cnr = _recall_from_norm_aps(ap_norm, 1.35)
            r_post = _recall_from_norm_aps(ap_norm, 1.70)
        out.append(
            VisionModelSpec(
                name=name, license_id=lic, weights_license=w_lic,
                input_w=w, input_h=h, params_m=pm, gflops_at_res=gf,
                coco_ap_small_native=aps_nat, native_eval_res=nat_res,
                policy=pol, ane_ms_est=ms, ane_power_w_est=pwr, coreml_hz=mhz, ycbcr_assist_hz=yhz,
                ane_ops_clean=clean, swift_decoder_ready=swift_ok,
                recall_open=r_open, recall_far_shaded=r_far, recall_fence_wire=r_wire,
                recall_corner_shadow=r_cnr, recall_post_occluded=r_post,
                fp_fence_glare_rate=fpg, bbox_jitter_m=jit,
                has_person_net_head=pnet, thermal_governor=tgov, person_alert_boost=pbst, notes=notes,
            )
        )
    return out


CANDIDATE_MODELS: List[VisionModelSpec] = _build_candidate_models()


@lru_cache(maxsize=None)
def measure_thermal_and_safety(m: VisionModelSpec) -> Dict[str, float]:
    """
    Runs tools/sim_model_efficiency.py for 45 min in BOTH 35°C nominal summer sun
    AND 36°C (+1°C hot-court margin stress) + 3 court-safety seeds.
    """
    if not m.has_person_net_head:
        return {
            "p95_stop_ms": 999.0, "critical_35_sec": 0.0, "critical_36_sec": 0.0,
            "serious_35_sec": 0.0, "hot_fps_scale": 1.0, "peak_temp_35_c": 41.2,
        }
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
    sun35 = sme.simulate_session(pol, seed=9001, max_time=2700.0, continuous_refill=True, ambient_c=35.0, init_temp_c=37.0)
    sun36 = sme.simulate_session(pol, seed=9001, max_time=2700.0, continuous_refill=True, ambient_c=36.0, init_temp_c=38.0)
    stops = [sme.simulate_session(pol, seed=3100 + s)["p95_stop_ms"] for s in range(3)]
    c35 = sun35["critical_sec"]
    c36 = sun36["critical_sec"]
    if c35 > 600.0:
        hot_scale = 0.42
    elif c35 > 30.0 or c36 > 1500.0:
        hot_scale = 0.72
    elif c36 > 400.0:
        hot_scale = 0.88
    else:
        hot_scale = 1.0
    return {
        "p95_stop_ms": round(max(stops), 1),
        "critical_sec": round(c35, 1),
        "critical_35_sec": round(c35, 1),
        "critical_36_sec": round(c36, 1),
        "serious_35_sec": round(sun35["serious_sec"], 1),
        "hot_fps_scale": hot_scale,
        "peak_temp_35_c": round(sun35["peak_temp_c"], 2),
    }


def _l2w(rx: float, ry: float, th: float, lx: float, ly: float) -> Tuple[float, float]:
    c, s = math.cos(th), math.sin(th)
    return rx + lx * c - ly * s, ry + lx * s + ly * c


def _w2l(rx: float, ry: float, th: float, wx: float, wy: float) -> Tuple[float, float]:
    dx, dy = wx - rx, wy - ry
    c, s = math.cos(th), math.sin(th)
    return dx * c + dy * s, -dx * s + dy * c


def _rot_around(pt: Tuple[float, float], piv: Tuple[float, float], ang: float) -> Tuple[float, float]:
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
    """Pushes ball outside a closed world-space polygon (used for BOTH closed S-fold wings and chassis body)."""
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


def _ray_tof(sx: float, sy: float, ray_th: float, has_y: bool, has_net: bool, posts: List[Tuple[float, float, float]]) -> Optional[float]:
    best: Optional[float] = None
    for off_deg in (-6.0, 0.0, 6.0):
        th = ray_th + math.radians(off_deg)
        dx, dy = math.cos(th), math.sin(th)
        if dx > 1e-5:
            t = (0.0 - sx) / dx
            max_r = 0.45 if has_net else 0.95
            if 0.02 <= t <= max_r and (best is None or t < best):
                best = t
        if has_y and dy > 1e-5:
            t = (0.0 - sy) / dy
            if 0.02 <= t <= 0.95 and (best is None or t < best):
                best = t
        for pcx, pcy, prad in posts:
            ocx, ocy = sx - pcx, sy - pcy
            b = ocx * dx + ocy * dy
            c = ocx * ocx + ocy * ocy - prad * prad
            disc = b * b - c
            if disc >= 0.0:
                t = -b - math.sqrt(disc)
                if 0.02 <= t <= 0.95 and (best is None or t < best):
                    best = t
    return None if best is None else round(best, 2)


def _eval_v87_flap(lx: float, ly: float) -> str:
    if abs(ly) > 0.044:
        return "no_contact"
    dist = math.hypot(lx - V87_P1_X_AXLE, BALL_R - V87_P1_Z)
    if dist > (V87_FLAP_R + BALL_R) or lx < V87_RAMP_X_AXLE - 0.025:
        return "no_contact"
    return "capture" if lx <= V87_FLAP_HOOK_X + 0.004 else "rear_slap"


def _spawn_v87_scenario(name: str) -> Tuple[List[List[float]], bool, bool, bool, bool, List[Tuple[float, float, float]]]:
    """Returns (balls, has_y_fence, bottom_gap, has_outside_only, has_net, posts).
    Ball row: [x, y, vx, vy, picked, pushed_under, is_behind_barrier, is_far_shaded]
    """
    r = BALL_R
    if name == "W1_fence_line4":
        return [[-r, -0.22, 0, 0, 0, 0, 0, 0], [-r, -0.09, 0, 0, 0, 0, 0, 0], [-r, 0.05, 0, 0, 0, 0, 0, 0], [-r, 0.19, 0, 0, 0, 0, 0, 0]], False, False, False, False, []
    if name == "W2_corner_pile4":
        return [[-r, -r, 0, 0, 0, 0, 0, 0], [-r - 0.072, -r, 0, 0, 0, 0, 0, 0], [-r, -r - 0.072, 0, 0, 0, 0, 0, 0], [-r - 0.068, -r - 0.068, 0, 0, 0, 0, 0, 0]], True, False, False, False, []
    if name == "W3_corner_post3":
        posts = [(-0.0365, -0.0365, 0.0365)]
        return [[-0.073 - r - 0.004, -r, 0, 0, 0, 0, 0, 0], [-r, -0.073 - r - 0.004, 0, 0, 0, 0, 0, 0], [-0.092, -0.092, 0, 0, 0, 0, 0, 0]], True, False, False, False, posts
    if name == "W4_fence_gap3":
        return [[-r + 0.009, -0.14, 0, 0, 0, 0, 0, 0], [-r + 0.009, 0.0, 0, 0, 0, 0, 0, 0], [-r + 0.009, 0.14, 0, 0, 0, 0, 0, 0]], False, True, False, False, []
    if name == "W5_outside_fence":
        return [[0.08, 0.0, 0, 0, 0, 0, 1, 0]], False, False, True, False, []
    if name == "N1_net_stealth":
        return [[-r, -0.06, 0, 0, 0, 0, 0, 0], [0.10, 0.08, 0, 0, 0, 0, 1, 0]], False, False, False, True, []
    if name == "O1_open_scoop4":
        # Open-court pairs placed >2.3 m clear of any fence: near pair + shaded far pair
        return [
            [-2.85, -0.09, 0, 0, 0, 0, 0, 0], [-2.78, 0.09, 0, 0, 0, 0, 0, 0],
            [-1.95, -0.10, 0, 0, 0, 0, 0, 1], [-1.88, 0.11, 0, 0, 0, 0, 0, 1],
        ], False, False, False, False, []
    raise ValueError(name)


def _fit_collinear_ball_row(
    rx: float, ry: float, rth: float, obs_balls: List[Tuple[float, float, int]], has_wall_tof: bool = False
) -> Optional[Tuple[float, float, float, float, float, float]]:
    """
    100% NON-ORACLE line detector on confirmed observed ball tracks (odometry frame).
    Requires >=3 collinear balls (perp_rms <= 0.022 m, span >= 0.22 m) so arbitrary 2-ball pairs
    (e.g. across a tennis net in N1 or open-court pairs in O1) never falsely trigger parallel wall-sweep.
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
    if d_signed < 0.10 or d_signed > 0.95:
        return None
    if span < 0.22 or perp_rms > 0.022:
        return None
    return mx, my, tx, ty, nx, ny


def _select_sweep_corridor(rx: float, ry: float, rth: float, obs_balls: List[Tuple[float, float, int]], scoop_half_w: float = 0.145):
    """V8.7-W corridor aiming (±145 mm target window inside ±202 mm skis to avoid throat bridging)."""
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


@dataclass
class V87TrialResult:
    scenario: str
    angle_deg: float
    picked: int
    total_valid: int
    pushed_under: int
    passes: int
    time_sec: float
    max_bend_deg: float
    max_spring_force_n: float
    wall_bumps: int
    net_snags: int
    rejected_outside: bool
    stalled: bool


def run_v87_trial(
    scenario: str,
    angle_deg: float,
    model: Optional[VisionModelSpec] = None,
    k_theta: float = 0.88,   # V8.8 N*m/rad (0.59 warm, 0.88 nominal, 1.18 cold TPU 95A)
    mu_ski: float = 0.12,    # 0.12 UHMW slick tape, 0.45 bare TPU 95A
    tof_enabled: bool = True,
    seed: int = 42,
    hot_fps_scale: float = 1.0,
    recall_override: Optional[float] = None,
    recall_delta: float = 0.0,
    max_t: float = 24.0,
) -> V87TrialResult:
    rng = random.Random(seed)
    dt = 0.005
    balls, has_y, bottom_gap, is_outside_only, has_net, posts = _spawn_v87_scenario(scenario)
    valid_balls_n = sum(1 for b in balls if b[6] == 0)
    cx0 = sum(b[0] for b in balls) / len(balls)
    cy0 = sum(b[1] for b in balls) / len(balls)
    ang = math.radians(angle_deg)
    rx = min(-0.36, cx0 - 0.95 * math.cos(ang))
    ry = cy0 - 0.95 * math.sin(ang)
    if has_y:
        ry = min(-0.36, ry)
    rth = math.atan2(cy0 - ry, cx0 - rx)

    rvx = rvy = romega = 0.0
    phase = "chase"
    phase_t = 0.0
    avoid_dir = -1.0
    passes = 1
    dwell_start_intake = 0
    need_stepout = False
    latched_line: Optional[Tuple[float, float, float, float, float, float]] = None
    latched_s_first: float = 0.0
    par_side: float = 0.0  # +1 left wall, -1 right wall (non-oracle from fitted ball line)
    par_coast_t: float = 0.0
    par_stage_t: float = 0.0
    par_staged: bool = False
    zero_gain_passes = 0
    turn_retries = 0
    hinge_l = hinge_r = 0.0
    max_bend_rad = 0.0
    max_spring_f = 0.0
    wall_bumps = 0
    net_snags = 0
    in_contact = False
    rejected_outside = False
    saw_barrier_rejection = False
    empty_after_reject_t = 0.0
    stall_timer = 0.0
    ctrl_stall_t = 0.0
    stalled = False
    kw_l = kw_r = False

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
        if recall_override is not None:
            base = recall_override
        elif b[7] > 0:
            base = model.recall_far_shaded  # type: ignore[union-attr]
        elif scenario in ("W1_fence_line4", "W4_fence_gap3", "N1_net_stealth"):
            base = model.recall_fence_wire  # type: ignore[union-attr]
        elif scenario == "W2_corner_pile4":
            base = model.recall_corner_shadow  # type: ignore[union-attr]
        elif scenario == "W3_corner_post3":
            base = model.recall_post_occluded  # type: ignore[union-attr]
        else:
            base = model.recall_open  # type: ignore[union-attr]
        return max(0.10, min(0.995, base + recall_delta))

    def _in_camera_frustum(wx: float, wy: float) -> bool:
        """True if point sits inside 106 deg HFOV and beyond the 0.50 m nose blind spot."""
        lx_ax, ly_ax = _w2l(rx, ry, rth, wx, wy)
        if lx_ax < V87_NOSE_BLIND_X:
            return False
        lx_cam = lx_ax - V87_CAM_X_AXLE
        ly_cam = ly_ax - V87_CAM_Y_AXLE
        if lx_cam <= 0.05:
            return False
        return abs(math.atan2(ly_cam, lx_cam)) <= V87_HALF_HFOV_RAD

    next_ml_t = 0.0 if ml_period < 1e8 else 1e9
    next_ycbcr_t = 0.0 if ycbcr_period < 1e8 else 1e9
    obs_queue: List[Tuple[float, str, List[Tuple[float, float, int]], Optional[float]]] = []
    cached_ml_balls: List[Tuple[float, float, int]] = []
    cached_ml_time = -1.0
    latest_net_lx: Optional[float] = None
    latest_net_time = -1.0

    # Short-term odometry track memory (handles 0.30..0.50 m nose blind-spot + glare-FP confirmation!)
    tracks: List[Dict] = []
    next_track_id = 1
    prev_intake_count = 0

    # V8.8 Zero-Blindspot Rigid chassis hull vertices (axle-centered)
    rigid_hull = [
        (-0.254 - OX, 0.158), (-0.240 - OX, 0.172), (-0.254 - OX, -0.158), (-0.240 - OX, -0.172),
        (-0.270 - OX, 0.112), (-0.270 - OX, -0.112),
        (0.043, 0.196), (-0.043, 0.196), (0.043, -0.196), (-0.043, -0.196),
        (0.132 - OX, 0.112), (0.132 - OX, -0.112), (0.196 - OX, 0.082), (0.196 - OX, -0.082),
        (0.278 - OX, 0.049), (0.278 - OX, -0.049),
    ]
    body_poly_local = [
        (V87_RAMP_X_AXLE, 0.044), (0.1960 - OX, 0.082), (0.1320 - OX, 0.112),
        (0.1320 - OX, 0.172), (0.0430, 0.172), (0.0430, 0.196), (-0.0430, 0.196), (-0.0430, 0.172),
        (-0.2400 - OX, 0.172), (-0.2540 - OX, 0.158), (-0.2540 - OX, -0.158), (-0.2400 - OX, -0.172),
        (-0.0430, -0.172), (-0.0430, -0.196), (0.0430, -0.196), (0.0430, -0.172),
        (0.1320 - OX, -0.172), (0.1320 - OX, -0.112), (0.1960 - OX, -0.082), (V87_RAMP_X_AXLE, -0.044),
    ]
    tof_mounts = [
        (V88_TOF_X_AXLE, V88_TOF_HALF_Y, math.radians(6.0)),
        (V88_TOF_X_AXLE, -V88_TOF_HALF_Y, math.radians(-6.0)),
    ]

    def wall_pen(wx: float, wy: float) -> Tuple[float, float, float]:
        pen = 0.0
        nx, ny = 0.0, 0.0
        if wx > 0.0:
            pen = wx
            nx, ny = -1.0, 0.0
        if has_y and wy > pen:
            pen = wy
            nx, ny = 0.0, -1.0
        for pcx, pcy, prad in posts:
            pdx, pdy, pp = _circle_push(wx, wy, pcx, pcy, prad)
            if pp > pen:
                pen = pp
                nx, ny = pdx / max(1e-6, pp), pdy / max(1e-6, pp)
        return pen, nx, ny

    for step in range(int(max_t / dt)):
        t = step * dt
        intake_count = int(sum(1 for b in balls if b[4] > 0))
        valid_rem = [b for b in balls if b[6] == 0 and b[4] == 0.0 and b[5] == 0.0]

        # When intake photo-interrupter increments, remove the nearest mouth-zone track (and close noise ghosts)!
        picked_this_tick = intake_count > prev_intake_count
        if picked_this_tick and tracks:
            for _ in range(intake_count - prev_intake_count):
                if not tracks:
                    break
                best_tr = min(
                    tracks,
                    key=lambda tr: math.hypot(
                        _w2l(rx, ry, rth, tr["x"], tr["y"])[0] - V87_FLAP_HOOK_X,
                        _w2l(rx, ry, rth, tr["x"], tr["y"])[1],
                    ),
                )
                blx_m, bly_m = _w2l(rx, ry, rth, best_tr["x"], best_tr["y"])
                if math.hypot(blx_m - V87_FLAP_HOOK_X, bly_m) <= 0.30:
                    rx_rm, ry_rm = best_tr["x"], best_tr["y"]
                    tracks.remove(best_tr)
                    tracks = [
                        tr for tr in tracks
                        if not (not (tr["ml_hits"] >= 1 and tr["hits"] >= 2) and math.hypot(tr["x"] - rx_rm, tr["y"] - ry_rm) < 0.10)
                    ]
        if picked_this_tick:
            prev_intake_count = intake_count

        if not is_outside_only and not has_net and not valid_rem:
            return V87TrialResult(scenario, angle_deg, intake_count, valid_balls_n,
                                  int(sum(1 for b in balls if b[5] > 0)), passes, round(t, 2),
                                  round(math.degrees(max_bend_rad), 1), round(max_spring_f, 2),
                                  wall_bumps, net_snags, rejected_outside, stalled)

        # --- Honest Dual-Cadence Vision Sampling (with 106° HFOV & 0.50 m nose blind spot) ---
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
                # Transient fence-glare FP inside camera frustum
                fx_g, fy_g = _l2w(rx, ry, rth, rng.uniform(0.65, 1.35), rng.uniform(-0.30, 0.30))
                frame_obs.append((fx_g, fy_g, 99))
            # Robot-local net depth (if net is visible ahead in camera frame)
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
                fx_g, fy_g = _l2w(rx, ry, rth, rng.uniform(0.65, 1.35), rng.uniform(-0.30, 0.30))
                frame_obs_y.append((fx_g, fy_g, 99))
            obs_queue.append((t + ycbcr_delay, "ycbcr", frame_obs_y, None))

        # Deliver latency-delayed frames & update odometry track memory (matching Swift Hybrid carry-forward!)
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
                # Matches TennisBotVisionManager.swift: if YCbCr finds 0 balls in shadowed corner,
                # carry forward fresh Core ML ball detections (<= 0.25 s old)
                if not f_obs and (t - cached_ml_time) <= 0.25 and cached_ml_balls:
                    eff_frame = cached_ml_balls
                    eff_is_ml = True
                else:
                    eff_frame = f_obs
                    eff_is_ml = False
            # 1-to-1 per-frame nearest-neighbor track association:
            # Core ML uses 0.048 m (< 67 mm ball dia) to keep 72 mm corner balls 100% distinct;
            # noisy YCbCr (sigma=32 mm) uses 0.085 m 1-to-1 update and never spawns duplicate tracks within 0.12 m of an existing track!
            used_tids = set()
            assoc_r = 0.048 if (is_ideal or eff_is_ml) else (0.085 if has_hybrid else 0.060)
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
                        # In Hybrid mode, YCbCr is a high-rate tracker for Core ML tracks; Core ML spawns new tracks cleanly!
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

        # Expire stale tracks:
        #  - Unconfirmed glare FPs expire after 0.35 s
        #  - Confirmed tracks in the 0.15..0.58 m nose blind-spot persist up to 3.8 s (blind-coast while funneling)
        #  - Confirmed tracks inside camera FOV that weren't re-detected expire after 1.1 s
        kept_tracks = []
        for tr in tracks:
            age = t - tr["last_t"]
            if not _is_confirmed(tr):
                if age <= 0.35:
                    kept_tracks.append(tr)
            else:
                lx_tr, _ = _w2l(rx, ry, rth, tr["x"], tr["y"])
                in_blind = (0.15 <= lx_tr < V87_NOSE_BLIND_X + 0.08)
                if age <= (3.8 if in_blind else 1.1):
                    kept_tracks.append(tr)
        tracks = kept_tracks
        if (t - latest_net_time) > 0.35:
            latest_net_lx = None

        # 2x VL53L1X ToF (±6 deg, 15 deg ROI, V8.8 pose x_axle=336 mm, Y=±58 mm, Z=105 mm)
        tof_l = tof_r = None
        if tof_enabled:
            sxl, syl = _l2w(rx, ry, rth, tof_mounts[0][0], tof_mounts[0][1])
            tof_l = _ray_tof(sxl, syl, rth + tof_mounts[0][2], has_y, has_net, posts)
            sxr, syr = _l2w(rx, ry, rth, tof_mounts[1][0], tof_mounts[1][1])
            tof_r = _ray_tof(sxr, syr, rth + tof_mounts[1][2], has_y, has_net, posts)
        tof_min = min(tof_l, tof_r) if (tof_l is not None and tof_r is not None) else (tof_l if tof_l is not None else tof_r)
        tof_max = max(tof_l, tof_r) if (tof_l is not None and tof_r is not None) else None
        # Close-range square flat-fence geometry (0.14 <= tof_max <= 0.29 m, |tof_l - tof_r| <= 0.015 m):
        # On V8.8's 116 mm ToF baseline (Y=±58 mm), |tof_l - tof_r| <= 0.015 m verifies perpendicular flat-fence
        # geometry within ~7.4 deg; at tof_max <= 0.29 m, a 90° corner apex sits <= 0.186*tof_max + 0.005 m behind
        # the ±12° outer ROI hit (<= +59 mm), while an outside-fence ball (+80 mm beyond fence) sits > +68 mm (0 bumps!).
        flat_fence_tof = (
            tof_l is not None and tof_r is not None
            and abs(tof_l - tof_r) <= 0.015
            and 0.14 <= tof_max <= 0.29
        )

        # First pass: check if ANY confirmed, non-net-rejected track exists in front of / at the fence!
        # Only reject a track as behind-fence via ToF when NO other confirmed track is closer than tof_max.
        has_front_track = False
        if tof_enabled and flat_fence_tof and tof_max is not None:
            for tr in tracks:
                if not _is_confirmed(tr):
                    continue
                lx_t, _ = _w2l(rx, ry, rth, tr["x"], tr["y"])
                if latest_net_lx is not None and lx_t > latest_net_lx + 0.030:
                    continue
                d_tof_t = lx_t - V88_TOF_X_AXLE
                if 0.04 < d_tof_t <= tof_max + 0.035:
                    has_front_track = True
                    break

        # Non-oracle barrier rejection on confirmed tracks:
        active_obs: List[Tuple[float, float, int]] = []
        rejected_any_this_tick = False
        for tr in tracks:
            if not _is_confirmed(tr):
                continue
            ox_b, oy_b, tid = tr["x"], tr["y"], tr["id"]
            lx_b, ly_b = _w2l(rx, ry, rth, ox_b, oy_b)
            if latest_net_lx is not None and lx_b > latest_net_lx + 0.030:
                tr["behind_cnt"] = min(20, tr["behind_cnt"] + 1)
                rejected_any_this_tick = True
                continue
            if tof_enabled and flat_fence_tof and tof_max is not None and not has_front_track:
                d_from_tof = lx_b - V88_TOF_X_AXLE
                in_tof_cone = d_from_tof > 0.05 and abs(ly_b) <= max(0.11, 0.25 * d_from_tof)
                behind_margin = max(0.062, 0.186 * tof_max + 0.014)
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
            if empty_after_reject_t >= 0.70:
                rejected_outside = True
                return V87TrialResult(scenario, angle_deg, intake_count, valid_balls_n,
                                      int(sum(1 for b in balls if b[5] > 0)), passes, round(t, 2),
                                      round(math.degrees(max_bend_rad), 1), round(max_spring_f, 2),
                                      wall_bumps, net_snags, True, stalled)
        else:
            empty_after_reject_t = 0.0

        par_active = False
        par_side = 0.0
        h_err = 0.0
        e_lat = 0.0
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

        # 100% NON-ORACLE Parallel Wall-Sweep (V8.8 ±206 mm wide ski + 21.5 deg roll slope):
        # Phase A (staging): drive via wheel odometry to (d_target + 0.24, s_first - 0.68) well clear of the fence
        #   and 0.68 m BEFORE ball #1 so the robot finishes flaring to parallel BEFORE hitting ball #1.
        # Phase B (flare & glide): clean ski-corner flare (R_eff=0.54 m) onto d_target -> 1-pass sweep, 0 pushed under!
        if phase == "chase" and (active_obs or (latched_line is not None and (par_coast_t < 2.2 or par_stage_t < 2.2))):
            if active_obs:
                ball_near_tof_wall = tof_min is not None and abs((blx - V88_TOF_X_AXLE) - tof_min) <= 0.22
                fit = _fit_collinear_ball_row(rx, ry, rth, active_obs, has_wall_tof=ball_near_tof_wall)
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
                            par_staged = (d0_init - (V88_FUNNEL_HALF_W - BALL_R + 0.005)) <= 0.28
                        else:
                            # Only refine latched_line BEFORE the sweeper reaches ball #1 (never fit onto rolling/peeling balls!)
                            lm_mx, lm_my, lm_tx, lm_ty = latched_line[0], latched_line[1], latched_line[2], latched_line[3]
                            s_now_lm = (rx - lm_mx) * lm_tx + (ry - lm_my) * lm_ty
                            if len(active_obs) >= 3 and s_now_lm < latched_s_first - 0.55:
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
                # 0.1775 m: sweeps outer ±206 mm ski rub face flush along fence (0 mm gap -> zero ball slip-around,
                # <= 2 deg light rub on W4, 0 deg on W1, preserving full V8.8 21.5-deg inward roll slope!)
                d_target = V88_FUNNEL_HALF_W - BALL_R + 0.005
                e_lat = d_line - d_target
                still_on = [
                    it for it in active_obs
                    if abs((it[0] - mx) * lnx + (it[1] - my) * lny) < 0.12
                    and _w2l(rx, ry, rth, it[0], it[1])[0] > 0.02
                ]
                # Stage at d_target + 0.31 m (0.488 m > 0.457 m V8.8 sweeper tip radius -> 0-bump 360-deg spin clearance!)
                gx_st = mx - (d_target + 0.31) * lnx + (latched_s_first - 1.25) * tx
                gy_st = my - (d_target + 0.31) * lny + (latched_s_first - 1.25) * ty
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
                    # Balls rolling forward inside the 0.50 m blind-spot funnel: keep gliding cleanly to finish capture!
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
                    # Phase A (one-shot): drive to staging point (d_target + 0.24, s_first - 1.25) well clear of fence
                    des_th_int = math.atan2(gy_st - ry, gx_st - rx)
                else:
                    # Phase B: clean ski-corner flare law (R_eff=0.62 m -> 0-bump convergence, full +21.5 deg inward roll!)
                    ratio = max(-0.20, min(0.95, (V88_FUNNEL_HALF_W + e_lat) / 0.62))
                    phi_ski = math.asin(V88_FUNNEL_HALF_W / 0.62)
                    alpha_flare = max(-0.25, min(0.55, math.asin(ratio) - phi_ski))
                    des_th_int = des_th + par_side * alpha_flare
                h_err = math.atan2(math.sin(des_th_int - rth), math.cos(des_th_int - rth))
                b_bearing = h_err
        else:
            latched_line = None
            par_coast_t = 0.0
            par_stage_t = 0.0
            par_staged = False

        belt_on = phase == "dwell" or (phase == "chase" and (bool(active_obs) or par_active))
        if tof_enabled and tof_min is not None and tof_min <= 0.55 and phase == "chase" and not par_active:
            if blx > V87_FLAP_HOOK_X - 0.008:
                belt_on = False

        v_cmd = w_cmd = 0.0
        if phase == "chase":
            if not active_obs and not par_active:
                v_cmd = 0.0
                w_cmd = 0.0 if saw_barrier_rejection else 1.6 * avoid_dir
            else:
                d_mouth = max(0.0, blx - 0.31)
                if par_active:
                    if abs(h_err) > math.radians(12.0):
                        v_cmd = 0.05
                        w_cmd = max(-2.6, min(2.6, 4.4 * h_err))
                    elif in_staging:
                        v_cmd = 0.64
                        w_cmd = max(-2.5, min(2.5, 4.2 * h_err))
                    elif e_lat <= 0.04 and abs(h_err) < math.radians(8.0) and s_robot >= latched_s_first + 0.05:
                        # Balls already peeled off fence into V8.8 21.5-deg funnel: accelerate to 0.64 m/s to vacuum cleanly!
                        v_cmd = 0.64
                        w_cmd = max(-2.5, min(2.5, 4.4 * h_err))
                    elif s_robot >= latched_s_first - 0.48:
                        # Gentle 0.30 m/s peel through initial fence balls (zero ball-to-ball carom push-under!)
                        v_cmd = 0.30
                        w_cmd = max(-2.5, min(2.5, 4.4 * h_err))
                    else:
                        v_cmd = 0.54
                        w_cmd = max(-2.5, min(2.5, 4.4 * h_err))
                elif abs(b_bearing) > math.radians(38.0):
                    v_cmd = -0.22 if b_dist < 0.46 else 0.0
                    if abs(b_bearing) > math.radians(135.0):
                        w_cmd = 2.0 * avoid_dir
                    else:
                        w_cmd = 2.0 if b_bearing > 0 else -2.0
                else:
                    if tof_enabled and tof_min is not None and tof_min <= 0.50:
                        v_cmd = 0.20
                    elif d_mouth <= 0.26:
                        v_cmd = 0.30
                    elif d_mouth < 0.72:
                        v_cmd = 0.30 + ((d_mouth - 0.26) / 0.46) * (0.72 - 0.30)
                    else:
                        v_cmd = 0.72
                    w_cmd = max(-2.5, min(2.5, 3.4 * b_bearing))
        elif phase == "dwell":
            phase_t += dt
            in_corner_wedge = (kw_l and kw_r) or (
                tof_l is not None and tof_r is not None and max(tof_l, tof_r) < 0.34 and abs(tof_l - tof_r) < 0.14
            )
            creep_lim = 1.25 if in_corner_wedge else 0.72
            if not active_obs and intake_count > dwell_start_intake and saw_barrier_rejection:
                # Immediately back clear of barrier (e.g. N1 net after picking court-side ball -> 0 net snags!)
                phase, phase_t = "reverse", 0.20
                need_stepout = False
                zero_gain_passes = 0
                v_cmd, w_cmd = -0.50, 0.0
            else:
                if active_obs:
                    dwell_w = max(-1.2, min(1.2, 2.2 * b_bearing))
                elif tof_l is not None and tof_r is not None:
                    # Symmetric ToF centering inside blind spot (e.g. 90° corner bisector)
                    dwell_w = max(-0.8, min(0.8, 3.0 * (tof_l - tof_r)))
                else:
                    dwell_w = 0.0
                if phase_t < 0.14:
                    v_cmd = 0.16
                    w_cmd = max(-1.0, min(1.0, dwell_w))
                elif phase_t < creep_lim:
                    v_cmd = 0.30 if in_corner_wedge else 0.20
                    w_cmd = dwell_w
                else:
                    v_cmd = w_cmd = 0.0
                close_other = any(
                    0.24 <= _w2l(rx, ry, rth, ob[0], ob[1])[0] <= 0.56 and abs(_w2l(rx, ry, rth, ob[0], ob[1])[1]) <= 0.20
                    for ob in active_obs
                )
                done_early = (
                    intake_count > dwell_start_intake
                    and not close_other
                    and (phase_t >= (0.85 if in_corner_wedge else 0.30))
                )
                if phase_t >= creep_lim + 0.15 or done_early:
                    phase, phase_t = "reverse", 0.0
                    if intake_count == dwell_start_intake:
                        need_stepout = True
                        zero_gain_passes += 1
                    else:
                        need_stepout = False
                        zero_gain_passes = 0
        elif phase == "reverse":
            phase_t += dt
            v_cmd, w_cmd = -0.52, 0.0
            if phase_t >= (0.55 if need_stepout else 0.65):
                if not active_obs and saw_barrier_rejection:
                    phase = "chase"
                else:
                    phase = "stepout_turn" if need_stepout else "realign"
                phase_t = 0.0
                passes += 1
                turn_retries = 0
        elif phase == "stepout_turn":
            phase_t += dt
            v_cmd, w_cmd = 0.0, 2.2 * avoid_dir
            if phase_t >= 0.50:
                phase, phase_t = "stepout_fwd", 0.0
        elif phase == "stepout_fwd":
            phase_t += dt
            v_cmd, w_cmd = 0.58, 0.0
            if phase_t >= 0.48 or (tof_min is not None and tof_min < 0.34):
                need_stepout = False
                phase, phase_t = "realign", 0.0
        elif phase == "realign":
            phase_t += dt
            if not active_obs:
                if saw_barrier_rejection:
                    phase, phase_t = "chase", 0.0
                else:
                    v_cmd, w_cmd = 0.0, 1.8 * avoid_dir
                    if phase_t > 1.6:
                        phase, phase_t = "chase", 0.0
            elif abs(b_bearing) < math.radians(10.0) or phase_t > 1.4:
                phase, phase_t = "chase", 0.0
            else:
                v_cmd, w_cmd = 0.0, max(-2.4, min(2.4, 3.4 * b_bearing))

        # Differential drive integration with REAL 13.5 N motor/tire traction cap
        c_th, s_th = math.cos(rth), math.sin(rth)
        v_fwd = rvx * c_th + rvy * s_th
        kp_drive = 58.0 if phase == "dwell" else 32.0
        f_drive = max(-MAX_DRIVE_TRACTION_N, min(MAX_DRIVE_TRACTION_N, (v_cmd - v_fwd) * kp_drive))
        t_drive = max(-4.2, min(4.2, (w_cmd - romega) * 2.6))
        fx_tot = f_drive * c_th
        fy_tot = f_drive * s_th
        tz_tot = t_drive

        # --- V8.8 Zero-Blindspot Cantilever Leaf-Spring Torsional Dynamics + Decoupled 3-Pleat S-Fold + Striker ---
        kw_l = kw_r = False
        wing_polys_world: List[List[Tuple[float, float]]] = []
        max_arm_force_tick = 0.0

        for side in (1.0, -1.0):
            dx = 0.006 if side > 0 else 0.0
            # Exact V8.8 Zero-Blindspot sweeper (f0c7da1): root at (346+dx, 52.3s) -> 21.5 deg inward roll slope,
            # outer rub face at ±206.0 mm (412 mm), compact 44 mm flat ski, uniform 52 mm height (Z=4..56 mm)
            p0 = (0.346 + dx, side * 0.0523)
            p1_0 = (0.408 + dx, side * 0.1990)
            p2_0 = (0.402 + dx, side * 0.2048)
            p3_0 = (0.358 + dx, side * 0.2048)
            p4_0 = (0.348 + dx, side * 0.1950)
            # Outer rub face (±0.2060 m) + 6 sample points along leaf & ski so Ø73 mm post never slips between vertices
            p2_rub = (0.402 + dx, side * V88_FUNNEL_HALF_W)
            p23_rub = (0.380 + dx, side * V88_FUNNEL_HALF_W)
            p3_rub = (0.358 + dx, side * V88_FUNNEL_HALF_W)
            p01_1 = (p0[0] + 0.35 * (p1_0[0] - p0[0]), p0[1] + 0.35 * (p1_0[1] - p0[1]))
            p01_2 = (p0[0] + 0.70 * (p1_0[0] - p0[0]), p0[1] + 0.70 * (p1_0[1] - p0[1]))
            sample_pts = (p01_1, p01_2, p1_0, p2_rub, p23_rub, p3_rub)
            l_arm = math.hypot(p2_0[0] - p0[0], p2_0[1] - p0[1])  # 0.1625 m exact cantilever moment arm

            target_h = 0.0
            contact_n = (0.0, 0.0)
            contact_pt = (0.0, 0.0)
            hard_stop_hit = False
            near_barrier = (rx > -0.49) or (has_y and ry > -0.49) or (len(posts) > 0 and rx > -0.60 and ry > -0.60)
            if near_barrier:
                for deg_try in range(0, 60, 2):
                    rad = math.radians(deg_try)
                    a = side * rad
                    worst_p = 0.0
                    for pt0 in sample_pts:
                        pr = _rot_around(pt0, p0, a)
                        wx, wy = _l2w(rx, ry, rth, pr[0], pr[1])
                        pen, nx, ny = wall_pen(wx, wy)
                        if pen > worst_p:
                            worst_p = pen
                            contact_n = (nx, ny)
                            contact_pt = (wx, wy)
                    if worst_p <= 0.001:
                        target_h = rad
                        break
                    target_h = math.radians(58.0)
                    if deg_try == 58:
                        hard_stop_hit = True

            cur_h = hinge_l if side > 0 else hinge_r
            new_h = target_h if target_h > cur_h else (cur_h + (target_h - cur_h) * 0.22)
            if side > 0:
                hinge_l = new_h
            else:
                hinge_r = new_h
            if new_h > max_bend_rad:
                max_bend_rad = new_h

            if target_h > 0.005:
                f_spring = (k_theta * new_h) / l_arm
                max_arm_force_tick += f_spring
                if f_spring > max_spring_f:
                    max_spring_f = f_spring
                nx, ny = contact_n
                fx_tot += f_spring * nx
                fy_tot += f_spring * ny
                # Exact rotational + translational tangential ski slip velocity
                tx, ty = -ny, nx
                rcx, rcy = contact_pt[0] - rx, contact_pt[1] - ry
                v_pt_x = rvx - romega * rcy
                v_pt_y = rvy + romega * rcx
                vt = v_pt_x * tx + v_pt_y * ty
                if abs(vt) > 1e-3:
                    f_fric = mu_ski * f_spring
                    sgn = 1.0 if vt > 0 else -1.0
                    ffx, ffy = -f_fric * sgn * tx, -f_fric * sgn * ty
                    fx_tot += ffx
                    fy_tot += ffy
                    tz_tot += rcx * ffy - rcy * ffx
                # Exact physical normal yaw moment arm (1.0, no fudge factor!)
                tz_tot += rcx * (f_spring * ny) - rcy * (f_spring * nx)

            # Pure 1-bit binary KW11-3Z microswitch (V8.8 direct 3.6 mm striker tongue fires at >= 5.5 deg; ZERO angle leak!)
            if new_h >= KW11_TRIGGER_RAD:
                if side > 0:
                    kw_l = True
                else:
                    kw_r = True

            # Closed V8.8 sweeper polygon INCLUDING decoupled 3-pleat S-fold return ribbon + direct striker tongue
            # (zero rear ball-trapping at all bend angles 0..58 deg!)
            a = side * new_h
            w_root_back = _l2w(rx, ry, rth, 0.297, side * 0.0514)
            w0 = _l2w(rx, ry, rth, p0[0], p0[1])
            w1 = _l2w(rx, ry, rth, *_rot_around(p1_0, p0, a))
            w2 = _l2w(rx, ry, rth, *_rot_around(p2_rub, p0, a))
            w3 = _l2w(rx, ry, rth, *_rot_around(p3_rub, p0, a))
            w4 = _l2w(rx, ry, rth, *_rot_around(p4_0, p0, a))
            sf1 = _l2w(rx, ry, rth, *_rot_around((0.324 + 0.5 * dx, side * 0.162), p0, 0.55 * a))
            sf2 = _l2w(rx, ry, rth, *_rot_around((0.342, side * 0.128), p0, 0.35 * a))
            sf3 = _l2w(rx, ry, rth, *_rot_around((0.320, side * 0.096), p0, 0.20 * a))
            sf4 = _l2w(rx, ry, rth, 0.326, side * 0.073)
            w_kw = _l2w(rx, ry, rth, 0.297, side * 0.0705)
            wing_polys_world.append([w_root_back, w0, w1, w2, w3, w4, sf1, sf2, sf3, sf4, w_kw])

            # Hard 58-deg mechanical corner-tuck stop: push out ALL penetrating points + cancel wall-normal velocity!
            if hard_stop_hit:
                for pt0 in sample_pts:
                    pr = _rot_around(pt0, p0, a)
                    wx, wy = _l2w(rx, ry, rth, pr[0], pr[1])
                    pen, nx, ny = wall_pen(wx, wy)
                    if pen > 0.0:
                        rx += nx * pen
                        ry += ny * pen
                        vn = rvx * nx + rvy * ny
                        if vn < 0.0:
                            rvx -= 1.05 * vn * nx
                            rvy -= 1.05 * vn * ny

        # Integrate chassis with real cantilever spring & friction forces (V8.8 loaded mass 2.9 kg)
        rvx += (fx_tot / V88_BOT_MASS) * dt
        rvy += (fy_tot / V88_BOT_MASS) * dt
        romega += (tz_tot / V88_BOT_IZ) * dt
        v_lat = -rvx * s_th + rvy * c_th
        lat_drag = max(-22.0, min(22.0, -v_lat * 28.0))
        rvx += (-lat_drag * s_th / V88_BOT_MASS) * dt
        rvy += (lat_drag * c_th / V88_BOT_MASS) * dt
        rx += rvx * dt
        ry += rvy * dt
        rth += romega * dt

        if phase == "dwell" and v_cmd > 0.15 and math.hypot(rvx, rvy) < 0.015 and max_arm_force_tick >= MAX_DRIVE_TRACTION_N * 0.9:
            stall_timer += dt
            if stall_timer > 0.40:
                stalled = True
        else:
            stall_timer = 0.0

        # Non-oracle odometry/IMU stall detector (replaces wall_hit oracle for controller!)
        if phase == "chase" and v_cmd > 0.12 and math.hypot(rvx, rvy) < 0.025:
            ctrl_stall_t += dt
        else:
            ctrl_stall_t = 0.0

        # Rigid chassis hull physical collision vs fences/net/posts (physics-only; NEVER exposed to controller!)
        phys_wall_hit = False
        for lx, ly in rigid_hull:
            wx, wy = _l2w(rx, ry, rth, lx, ly)
            if wx > 0.0:
                if wx > 0.010:
                    rx -= (wx - 0.010)
                    if rvx > 0:
                        rvx = -0.05 * rvx
                else:
                    rvx += (-70.0 * wx / V88_BOT_MASS) * dt
                romega += (wy - ry) * wx * 45.0
                phys_wall_hit = True
            if has_y and wy > 0.0:
                if wy > 0.010:
                    ry -= (wy - 0.010)
                    if rvy > 0:
                        rvy = -0.05 * rvy
                else:
                    rvy += (-70.0 * wy / V88_BOT_MASS) * dt
                romega += -(wx - rx) * wy * 45.0
                phys_wall_hit = True
            for pcx, pcy, prad in posts:
                pdx, pdy, pp = _circle_push(wx, wy, pcx, pcy, prad)
                if pp > 0:
                    rx += pdx
                    ry += pdy
                    phys_wall_hit = True

        # Telemetry metrics (ground-truth audit only)
        phys_any_c = phys_wall_hit or kw_l or kw_r
        if phys_any_c and not in_contact:
            wall_bumps += 1
            if has_net and intake_count >= valid_balls_n:
                net_snags += 1
        in_contact = phys_any_c

        # Controller contact trigger: ONLY binary KW11-3Z switches + odometry stall!
        # During parallel wall-glide, mask ONLY the fence-side KW11 (light ski glide expected);
        # opposite KW11, forward ToF < 0.36 m, or odometry stall triggers immediate exit!
        if par_active:
            ctrl_kw_hit = (kw_r if par_side > 0 else kw_l) or (ctrl_stall_t > 0.35)
        else:
            ctrl_kw_hit = kw_l or kw_r or (ctrl_stall_t > 0.35)

        if phase == "realign" and (kw_l or kw_r) and turn_retries < 2:
            turn_retries += 1
            avoid_dir = -1.0 if kw_l else 1.0
            phase, phase_t = "reverse", 0.45
        if phase == "chase" and ctrl_kw_hit:
            ctrl_stall_t = 0.0
            if kw_l and not kw_r:
                avoid_dir = -1.0
            elif kw_r and not kw_l:
                avoid_dir = 1.0
            if (blx - V87_RAMP_X_AXLE) <= 0.48:
                phase, phase_t = "dwell", 0.0
                dwell_start_intake = intake_count
            else:
                # Premature side-wall hit (e.g. shallow 15°/75° corner approach): step out to square up!
                need_stepout = True
                phase, phase_t = "reverse", 0.0

        # --- Ball-to-Ball, Closed S-Fold Wing Polygon, Solid Body, Fence & 3D Flap Physics ---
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
                    if rvn < 0:
                        imp = -0.5 * 1.45 * rvn
                        b1[2] -= imp * nx; b1[3] -= imp * ny
                        b2[2] += imp * nx; b2[3] += imp * ny

        c_th, s_th = math.cos(rth), math.sin(rth)
        body_poly_world = [_l2w(rx, ry, rth, px, py) for px, py in body_poly_local]
        for b in active:
            bx, by, bvx, bvy = b[0], b[1], b[2], b[3]
            if b[6] == 0:
                # Closed V8.7-W sweeper + 3-pleat S-fold bellows polygon collision (zero rear ball-trapping!)
                for wpoly in wing_polys_world:
                    bx, by, bvx, bvy = _push_ball_out_of_poly_world(
                        bx, by, bvx, bvy, wpoly, rx, ry, rvx, rvy, romega,
                        radius=BALL_R + 0.003, restitution=0.05, tang_damp=0.08,
                    )
                # Solid robot body + tires
                lxb, lyb = _w2l(rx, ry, rth, bx, by)
                if -0.22 <= lxb <= 0.42 and abs(lyb) <= 0.25:
                    bx, by, bvx, bvy = _push_ball_out_of_poly_world(
                        bx, by, bvx, bvy, body_poly_world, rx, ry, rvx, rvy, romega,
                        radius=BALL_R, restitution=0.08, tang_damp=0.14,
                    )

                bx += bvx * dt; by += bvy * dt
                bspd = math.hypot(bvx, bvy)
                if bspd > 1e-4:
                    dec = min(bspd, 1.25 * dt)
                    bvx -= (bvx / bspd) * dec; bvy -= (bvy / bspd) * dec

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
                    if pp > 0:
                        bx += pdx; by += pdy; bvx *= 0.4; bvy *= 0.4

                bl_x, bl_y = _w2l(rx, ry, rth, bx, by)
                if belt_on and b[5] == 0.0:
                    act = _eval_v87_flap(bl_x, bl_y)
                    if act == "capture":
                        b[4] = 1.0
                    elif act == "rear_slap":
                        v_rel_fwd = (bvx - rvx) * c_th + (bvy - rvy) * s_th
                        if v_fwd > 0.36 and bl_x > V87_FLAP_HOOK_X + 0.010 and v_rel_fwd < 0.36:
                            bvx += 0.48 * c_th * dt * 10
                            bvy += 0.48 * s_th * dt * 10

            b[0], b[1], b[2], b[3] = bx, by, bvx, bvy

    return V87TrialResult(scenario, angle_deg, int(sum(1 for b in balls if b[4] > 0)), valid_balls_n,
                          int(sum(1 for b in balls if b[5] > 0)), passes, round(max_t, 2),
                          round(math.degrees(max_bend_rad), 1), round(max_spring_f, 2),
                          wall_bumps, net_snags, rejected_outside, stalled)


def benchmark_all_models(
    seeds: Tuple[int, ...] = (0, 1000, 2000, 3000, 4000),
    recall_override: Optional[float] = None,
    handicap_model: Optional[str] = None,
    handicap_delta: float = 0.0,
) -> List[Dict]:
    """
    Wall/Corner-Prioritized V8.8 Zero-Blindspot Vision Model Benchmark (5-seed statistical suite):
      65% Wall/Fence/90°-Corner/Net Pickup & Rejection (W1..W5 + N1 across all seeds)
      20% Open-Court Multi-Ball Sweep w/ Far Shaded Pair (O1 across all seeds)
      15% Safety + 35°C/36°C Thermal Headroom + ANE Efficiency + License Readiness
    """
    rows: List[Dict] = []
    w_cases = [
        ("W1_fence_line4", 45, 0.88, 0.12, False),
        ("W1_fence_line4", 65, 0.88, 0.45, False),  # bare TPU mu=0.45 stress
        ("W1_fence_line4", 85, 0.88, 0.12, True),   # hot 35°C sun derating
        ("W2_corner_pile4", 30, 0.59, 0.12, False), # warm soft TPU
        ("W2_corner_pile4", 45, 0.88, 0.12, False), # nominal TPU
        ("W2_corner_pile4", 45, 1.18, 0.45, True),  # worst-case COLD TPU + bare mu=0.45 + hot sun
        ("W2_corner_pile4", 60, 0.88, 0.12, False),
        ("W3_corner_post3", 35, 0.88, 0.12, False),
        ("W3_corner_post3", 45, 0.88, 0.12, True),
        ("W3_corner_post3", 55, 1.18, 0.12, False),
        ("W4_fence_gap3", 25, 0.88, 0.12, False),
        ("W4_fence_gap3", 45, 0.88, 0.12, True),
    ]
    for m in CANDIDATE_MODELS:
        therm = measure_thermal_and_safety(m)
        delta = handicap_delta if (handicap_model and m.name == handicap_model) else 0.0
        rec_ov = recall_override if (recall_override is not None and m.has_person_net_head) else None

        w_picked = w_total = 0
        seed_wall_pcts: List[float] = []
        w_times: List[float] = []
        w5_hits = n1_hits = 0
        o_picked = o_total = 0
        max_f = 0.0

        for s_i, s_off in enumerate(seeds):
            sp = st = 0
            for idx, (sc, ang, kt, mu, hot) in enumerate(w_cases):
                h_scale = therm["hot_fps_scale"] if hot else 1.0
                res = run_v87_trial(
                    sc, ang, model=m, k_theta=kt, mu_ski=mu, tof_enabled=True,
                    seed=100 + s_off + idx, hot_fps_scale=h_scale,
                    recall_override=rec_ov, recall_delta=delta,
                )
                sp += res.picked; st += res.total_valid
                w_times.append(res.time_sec)
                max_f = max(max_f, res.max_spring_force_n)
            w_picked += sp; w_total += st
            seed_wall_pcts.append(100.0 * sp / st)

            # Multi-seed W5 outside-fence, N1 net-stealth, and O1 open+far-shaded!
            w5 = run_v87_trial("W5_outside_fence", 0, model=m, tof_enabled=True, seed=200 + s_i)
            if w5.rejected_outside and w5.wall_bumps == 0:
                w5_hits += 1

            n1 = run_v87_trial("N1_net_stealth", 20, model=m, tof_enabled=True, seed=250 + s_i)
            if n1.picked == 1 and n1.net_snags == 0 and n1.rejected_outside:
                n1_hits += 1

            o1_a = run_v87_trial("O1_open_scoop4", 0, model=m, seed=300 + s_i, recall_override=rec_ov, recall_delta=delta)
            o1_b = run_v87_trial("O1_open_scoop4", 15, model=m, seed=350 + s_i, hot_fps_scale=therm["hot_fps_scale"], recall_override=rec_ov, recall_delta=delta)
            o_picked += o1_a.picked + o1_b.picked
            o_total += o1_a.total_valid + o1_b.total_valid

        n_seeds = len(seeds)
        wall_pick_rate = w_picked / w_total
        wall_std = statistics.stdev(seed_wall_pcts) if len(seed_wall_pcts) > 1 else 0.0
        w5_rate = w5_hits / n_seeds
        n1_rate = n1_hits / n_seeds
        o_rate = o_picked / o_total
        avg_w_time = sum(w_times) / len(w_times)
        speed_norm = max(0.0, min(1.0, (20.0 - avg_w_time) / 14.0))

        # Safety, 35°C+36°C Thermal Headroom, ANE Efficiency & License Readiness (15 pts)
        person_ok = 1.0 if (m.has_person_net_head and therm["p95_stop_ms"] <= 150.0) else 0.0
        crit35_ok = max(0.0, 1.0 - (therm["critical_35_sec"] / 600.0))
        crit36_ok = max(0.0, 1.0 - (therm["critical_36_sec"] / 1800.0))
        headroom35_ok = max(0.0, min(1.0, (47.0 - therm["peak_temp_35_c"]) / 1.0))
        therm_ok = 0.50 * crit35_ok + 0.35 * crit36_ok + 0.15 * headroom35_ok
        ane_duty = m.ane_ms_est * max(1.0, m.coreml_hz)
        ane_eff = max(0.0, min(1.0, (120.0 - ane_duty) / 100.0))
        weights_ok = 1.0 if m.weights_license in ("Apache-2.0", "MIT") else 0.45

        wall_corner_score = 65.0 * (0.68 * wall_pick_rate + 0.12 * speed_norm + 0.10 * w5_rate + 0.10 * n1_rate)
        open_score = 20.0 * o_rate
        safety_thermal_score = 15.0 * (0.40 * person_ok + 0.35 * therm_ok + 0.15 * ane_eff + 0.10 * weights_ok)
        total_score = wall_corner_score + open_score + safety_thermal_score
        if not m.has_person_net_head:
            total_score *= 0.60  # Hard safety disqualifier: cannot ship autonomous mode without PersonGuard!

        rows.append({
            "model": m,
            "therm": therm,
            "wall_picked": w_picked,
            "wall_total": w_total,
            "wall_pct": 100.0 * wall_pick_rate,
            "wall_std": wall_std,
            "avg_w_time": avg_w_time,
            "w5_hits": w5_hits,
            "n1_hits": n1_hits,
            "n_seeds": n_seeds,
            "open_pct": 100.0 * o_rate,
            "max_spring_f": max_f,
            "wall_score": wall_corner_score,
            "total_score": total_score,
        })
    rows.sort(key=lambda r: r["total_score"], reverse=True)
    return rows


def main() -> None:
    print("=" * 136)
    print("TennisBot V8.8 Zero-Blindspot Wide-Ski Cantilever Leaf-Spring — Hardware Stiffness & Friction Audit (Ideal Vision, Zero-Oracle)")
    print("=" * 136)
    for label, kt, mu in [
        ("Warm TPU (k=0.59) + UHMW (mu=0.12)", 0.59, 0.12),
        ("Nominal TPU (k=0.88) + UHMW (mu=0.12)", 0.88, 0.12),
        ("Nominal TPU (k=0.88) + Bare TPU (mu=0.45)", 0.88, 0.45),
        ("Cold TPU (k=1.18) + UHMW (mu=0.12)", 1.18, 0.12),
        ("Cold TPU (k=1.18) + Bare TPU (mu=0.45)", 1.18, 0.45),
    ]:
        parts = []
        tot_p = tot_b = 0
        for sc, ang in [("W1_fence_line4", 65), ("W2_corner_pile4", 45), ("W3_corner_post3", 45), ("W4_fence_gap3", 25)]:
            r = run_v87_trial(sc, ang, model=None, k_theta=kt, mu_ski=mu)
            tot_p += r.picked; tot_b += r.total_valid
            parts.append(f"{sc[:2]}:{r.picked}/{r.total_valid}({r.passes}p,{r.time_sec:.1f}s,{r.max_bend_deg:.0f}°,{r.max_spring_force_n:.1f}N)")
        print(f"  {label:42s} | {tot_p:2d}/{tot_b:2d} | " + "  ".join(parts))

    print("\n" + "=" * 136)
    print("TennisBot V8.8 Zero-Blindspot — 8-Model Closed-Loop Benchmark (5 Seeds, Dual-Cadence Hybrid, 35°C+36°C Thermal; ANE ms = Pre-Gate-0a Est.)")
    print("=" * 136)
    print(f"{'Rank':<4} | {'Model':<26} | {'Lic/Wts':<8} | {'ANE*':>5} | {'Wall/Cnr (5-seed)':<19} | {'AvgT':>5} | {'W5':>3} | {'N1':>3} | {'Open':>4} | {'35C/36C Crit':>12} | {'SCORE':>5}")
    print("-" * 136)
    base_rows = benchmark_all_models(seeds=(0, 1000, 2000, 3000, 4000))
    for i, r in enumerate(base_rows, 1):
        m: VisionModelSpec = r["model"]
        th = r["therm"]
        wtag = "Ap2/Ap2" if (m.license_id == "Apache-2.0" and m.weights_license == "Apache-2.0") else f"{m.license_id[:3]}/{m.weights_license[:4]}"
        ctag = f"{th['critical_35_sec']:4.0f}s/{th['critical_36_sec']:4.0f}s"
        print(
            f"#{i:<3} | {m.name:<26} | {wtag:<8} | {m.ane_ms_est:4.1f}m | "
            f"{r['wall_picked']:3d}/{r['wall_total']:3d} ({r['wall_pct']:4.1f}±{r['wall_std']:3.1f}%) | "
            f"{r['avg_w_time']:4.1f}s | {r['w5_hits']}/{r['n_seeds']} | {r['n1_hits']}/{r['n_seeds']} | "
            f"{r['open_pct']:3.0f}% | {ctag:>12} | {r['total_score']:5.1f}"
        )

    print("\n" + "=" * 136)
    print("Sensitivity & Post-Fine-Tuning Ablation Check (2-seed audit)")
    print("=" * 136)
    top_name = base_rows[0]["model"].name
    adv_rows = benchmark_all_models(seeds=(0, 1000), handicap_model=top_name, handicap_delta=-0.05)
    eq_rows = benchmark_all_models(seeds=(0, 1000), recall_override=0.92)
    print(f"  Adversarial -5% recall handicap on #1 ({top_name}):")
    for i, r in enumerate(adv_rows[:4], 1):
        print(f"    #{i} {r['model'].name:<26} SCORE={r['total_score']:5.1f} (Wall={r['wall_pct']:4.1f}%, Open={r['open_pct']:3.0f}%, 35C/36C={r['therm']['critical_35_sec']:.0f}s/{r['therm']['critical_36_sec']:.0f}s)")
    print("  Equal-Recall (92% all CNNs post court fine-tuning):")
    for i, r in enumerate(eq_rows[:4], 1):
        print(f"    #{i} {r['model'].name:<26} SCORE={r['total_score']:5.1f} (Wall={r['wall_pct']:4.1f}%, Open={r['open_pct']:3.0f}%, ANE*={r['model'].ane_ms_est:.1f}ms, 36C_Crit={r['therm']['critical_36_sec']:.0f}s)")


if __name__ == "__main__":
    main()
