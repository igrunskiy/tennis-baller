#!/usr/bin/env python3
"""
TennisBot Model & Inference Efficiency Monte Carlo Simulator (V8.8 Zero-Blindspot).

Runs three quantitative simulation suites to optimize vision model architecture,
input resolution, lens choice, and state/thermal/safety-aware inference scheduling:

  Suite A — 25-Run Monte Carlo Full-Court Cleanup (24 balls + crossing player)
            Measures balls/min, ANE calls/s, ANE compute duty (ms/s), Avg W,
            Wh/24 balls, honest non-oracle PersonGuard min clearance & P95 stop ms.
  Suite B — 45-Minute Direct-Sun Thermal Endurance (35°C ambient + solar soak)
            Measures peak skin °C, time in iOS thermalState serious/critical,
            45-min balls collected, and iPhone 13 battery % consumed (12.4 Wh).
  Suite C — Resolution & Hybrid CoreML-Rate Pareto Ablation Sweep
            Sweeps 4:3 resolutions (384x288 .. 768x576) and Hybrid CoreML rates
            (3 Hz .. 15 Hz) with & without Person-Alert Boost.

Physics & Hardware Models (30 Hz iPhone 13 camera/control tick):
  - Pinhole pixel-size logistic recall curve (CNN midpoint 4.6 px, YCbCr 2.8 px at
    320x240 with max reliable range 3.8 m) + motion-blur penalty during scan turns.
  - A15 Bionic Core ML FP16 ANE latency & power scaled by megapixels including
    ANE/DRAM clock tail overhead (10 ms tail @ 0.55 W):
      640x480: 9.2 ms active, 512x384: 6.1 ms, 416x416: 5.5 ms,
      640x192 far tile: 4.2 ms, 512x192 far tile: 3.4 ms, 320x240 YCbCr: 1.6 ms CPU.
  - Honest non-oracle PersonGuard: BOTH person_slow (<= 2.2 m) and 2-of-3 person_stop
    (<= 1.35 m) are driven exclusively by actual Core ML detections (never ground truth).

Run:
  python3 tools/sim_model_efficiency.py
"""

from __future__ import annotations

import math
import random
from dataclasses import dataclass
from typing import Dict, List, Optional, Tuple

BALL_DIAM_M = 0.067
MOUNT_H_M = 0.439
PITCH_DEG = 15.0
INTAKE_FWD_M = 0.178
CAPTURE_HALF_W = 0.206  # V8.8 Zero-Blindspot uniform-52mm wide ski funnel (±206 mm / 412 mm)
IPHONE13_BATTERY_WH = 12.41  # 3227 mAh @ 3.85 V


@dataclass(frozen=True)
class VisionPolicy:
    name: str
    near_w: int
    near_h: int
    far_w: int
    far_h: int
    hfov_deg: float
    near_infer_ms: float
    far_infer_ms: float
    near_power_w: float
    far_power_w: float
    # Scheduling rates (Hz) by FSM state
    chase_near_hz: float
    chase_far_hz: float
    scan_turn_near_hz: float
    scan_pause_near_hz: float
    scan_pause_far_tiles: int
    avoid_near_hz: float
    thermal_governor: bool = True
    early_exit_far_tiles: bool = False  # Skip far tiles if near ball seen; center tile first, stop on 1st hit
    hybrid_ycbcr_chase: bool = False    # 1.6 ms YCbCr @ 15 Hz during CHASE + CoreML @ chase_near_hz
    person_alert_boost: bool = False    # Snap CoreML to 15 Hz instantly when a person is seen <= 3.5 m


def _model_cost(w: int, h: int) -> Tuple[float, float]:
    """A15 Bionic FP16 YOLOX-Tiny latency (ms) & active ANE+DRAM power (W) from WxH."""
    mpix_ratio = (w * h) / (640.0 * 480.0)
    infer_ms = 2.4 + 6.8 * mpix_ratio
    power_w = 1.15 + 1.10 * (mpix_ratio ** 0.72)
    return round(infer_ms, 2), round(power_w, 2)


POLICIES: List[VisionPolicy] = [
    VisionPolicy(
        name="1. Baseline 640x480 15Hz Always-On",
        near_w=640, near_h=480, far_w=640, far_h=192, hfov_deg=106.0,
        near_infer_ms=9.2, far_infer_ms=4.2, near_power_w=2.25, far_power_w=1.55,
        chase_near_hz=15.0, chase_far_hz=3.75,
        scan_turn_near_hz=15.0, scan_pause_near_hz=15.0, scan_pause_far_tiles=1,
        avoid_near_hz=15.0, thermal_governor=False, early_exit_far_tiles=False,
    ),
    VisionPolicy(
        name="2. Adaptive 640x480 + EarlyExit",
        near_w=640, near_h=480, far_w=640, far_h=192, hfov_deg=106.0,
        near_infer_ms=9.2, far_infer_ms=4.2, near_power_w=2.25, far_power_w=1.55,
        chase_near_hz=10.0, chase_far_hz=0.0,
        scan_turn_near_hz=5.0, scan_pause_near_hz=15.0, scan_pause_far_tiles=3,
        avoid_near_hz=6.0, thermal_governor=True, early_exit_far_tiles=True,
        person_alert_boost=True,
    ),
    VisionPolicy(
        name="3. Native 4:3 512x384 Adaptive",
        near_w=512, near_h=384, far_w=512, far_h=192, hfov_deg=106.0,
        near_infer_ms=6.75, far_infer_ms=3.6, near_power_w=1.95, far_power_w=1.42,
        chase_near_hz=10.0, chase_far_hz=0.0,
        scan_turn_near_hz=5.0, scan_pause_near_hz=15.0, scan_pause_far_tiles=3,
        avoid_near_hz=6.0, thermal_governor=True, early_exit_far_tiles=True,
        person_alert_boost=True,
    ),
    VisionPolicy(
        name="4. Hybrid YCbCr(15Hz)+640x480(5Hz)",
        near_w=640, near_h=480, far_w=640, far_h=192, hfov_deg=106.0,
        near_infer_ms=9.2, far_infer_ms=4.2, near_power_w=2.25, far_power_w=1.55,
        chase_near_hz=5.0, chase_far_hz=0.0,
        scan_turn_near_hz=5.0, scan_pause_near_hz=15.0, scan_pause_far_tiles=3,
        avoid_near_hz=6.0, thermal_governor=True, early_exit_far_tiles=True,
        hybrid_ycbcr_chase=True, person_alert_boost=True,
    ),
    VisionPolicy(
        name="5. Hybrid YCbCr(15Hz)+512x384(5Hz)",
        near_w=512, near_h=384, far_w=512, far_h=192, hfov_deg=106.0,
        near_infer_ms=6.75, far_infer_ms=3.6, near_power_w=1.95, far_power_w=1.42,
        chase_near_hz=5.0, chase_far_hz=0.0,
        scan_turn_near_hz=5.0, scan_pause_near_hz=15.0, scan_pause_far_tiles=3,
        avoid_near_hz=6.0, thermal_governor=True, early_exit_far_tiles=True,
        hybrid_ycbcr_chase=True, person_alert_boost=True,
    ),
    VisionPolicy(
        name="6. Hybrid YCbCr(15Hz)+416x416(5Hz)",
        near_w=416, near_h=416, far_w=416, far_h=192, hfov_deg=106.0,
        near_infer_ms=6.23, far_infer_ms=3.3, near_power_w=1.88, far_power_w=1.35,
        chase_near_hz=5.0, chase_far_hz=0.0,
        scan_turn_near_hz=5.0, scan_pause_near_hz=15.0, scan_pause_far_tiles=3,
        avoid_near_hz=6.0, thermal_governor=True, early_exit_far_tiles=True,
        hybrid_ycbcr_chase=True, person_alert_boost=True,
    ),
    VisionPolicy(
        name="7. 1x Lens (68deg) 512x384 Hybrid",
        near_w=512, near_h=384, far_w=512, far_h=192, hfov_deg=68.0,
        near_infer_ms=6.75, far_infer_ms=3.6, near_power_w=1.95, far_power_w=1.42,
        chase_near_hz=5.0, chase_far_hz=0.0,
        scan_turn_near_hz=5.0, scan_pause_near_hz=15.0, scan_pause_far_tiles=3,
        avoid_near_hz=6.0, thermal_governor=True, early_exit_far_tiles=True,
        hybrid_ycbcr_chase=True, person_alert_boost=True,
    ),
]


def _recall_from_px(px: float, midpoint: float = 4.6, slope: float = 1.35) -> float:
    return 1.0 / (1.0 + math.exp(-slope * (px - midpoint)))


def _spawn_court_balls(rng: random.Random, n_balls: int) -> List[List[float]]:
    balls: List[List[float]] = []
    for i in range(n_balls):
        if i % 3 == 0:
            bx = rng.uniform(4.1, 5.25)
            by = rng.uniform(-4.0, 4.0)
        elif i % 3 == 1:
            bx = rng.uniform(-4.7, -2.5)
            by = rng.uniform(-4.3, 4.3)
        else:
            bx = rng.uniform(-2.5, 4.1)
            by = rng.uniform(-4.2, 4.2)
        balls.append([bx, by, 0.0])
    return balls


def simulate_session(
    policy: VisionPolicy,
    seed: int,
    n_balls: int = 24,
    max_time: float = 210.0,
    continuous_refill: bool = False,
    ambient_c: float = 35.0,
    init_temp_c: float = 36.5,
) -> Dict[str, float]:
    """
    Simulate a single cleanup (or 45-min continuous multi-basket sun-soak session)
    at 30 Hz camera/physics resolution with honest non-oracle PersonGuard.
    """
    rng = random.Random(seed)
    tan_h = math.tan(math.radians(policy.hfov_deg * 0.5))
    balls = _spawn_court_balls(rng, n_balls)

    rx, ry, rth = -1.5, 0.0, 0.0
    dt = 1.0 / 30.0  # 30 Hz native iPhone camera frame rate
    tail_j = 0.55 * 0.010  # 10 ms ANE/DRAM clock ramp-down tail per call (~5.5 mJ)

    # Moving crossing player (walks toward/across robot path to stress PersonGuard!)
    person_active = False
    person_x, person_y = 0.0, 0.0
    person_vx, person_vy = 0.0, 0.0
    person_timer = 14.0
    person_hits = [False, False, False]
    detected_person_dist: Optional[float] = None
    detected_person_t = -9.9
    min_person_clearance = 9.9
    person_stop_latencies: List[float] = []
    person_entered_zone_t: Optional[float] = None

    # Thermal & energy model (iPhone 13 outdoor sun + 4010 fan)
    skin_temp_c = init_temp_c
    peak_temp_c = init_temp_c
    base_sys_w = 1.65  # 30fps ISP + BLE + CoreMotion + black OLED
    energy_j = 0.0
    near_calls = 0
    far_calls = 0
    ycbcr_calls = 0
    ane_active_ms = 0.0
    fair_sec = 0.0
    serious_sec = 0.0
    critical_sec = 0.0

    # FSM state
    state = "scan"
    scan_pausing = False
    scan_phase_t = 0.0
    far_hint_bearing: Optional[float] = None
    far_hint_exp = 0.0
    last_ball_fwd: Optional[float] = None
    blind_t = 0.0

    next_coreml_t = -1.0
    next_ycbcr_t = -1.0
    next_far_t = 0.0
    far_round_robin = 0
    collected = 0
    sim_t = 0.0
    last_seen_near: Optional[Tuple[float, float, float]] = None

    # Tile azimuth bounds in normalized u = rel_r / (rel_f * tan_h) in [-1, 1]
    # Center-first order: tile 1 [-0.36, 0.36], tile 0 [-1.0, -0.30], tile 2 [0.30, 1.0]
    tile_spans = [(-0.36, 0.36), (-1.0, -0.30), (0.30, 1.0)]

    while sim_t < max_time and (continuous_refill or collected < n_balls):
        sim_t += dt

        if continuous_refill and all(b[2] > 0 for b in balls):
            balls = _spawn_court_balls(rng, n_balls)

        # Update/spawn crossing player: steps laterally across robot path 2.15 m ahead
        person_timer -= dt
        if person_timer <= 0:
            if not person_active:
                person_active = True
                person_x = rx + 2.15 * math.cos(rth) - 0.55 * math.sin(rth)
                person_y = ry + 2.15 * math.sin(rth) + 0.55 * math.cos(rth)
                # Walks laterally across robot's line of travel at 0.35 m/s (never rams a stopped bot)
                person_vx = 0.35 * math.sin(rth)
                person_vy = -0.35 * math.cos(rth)
                person_timer = 3.2
                person_entered_zone_t = None
                person_hits = [False, False, False]
                detected_person_dist = None
            else:
                person_active = False
                person_timer = 16.0
                person_entered_zone_t = None
                person_hits = [False, False, False]
                detected_person_dist = None
        elif person_active:
            person_x += person_vx * dt
            person_y += person_vy * dt

        # iOS thermalState mapping (calibrated to iPhone 13 outdoor enclosure + 4010 fan)
        if skin_temp_c >= 47.0:
            thermal_level = 3  # critical
            critical_sec += dt
        elif skin_temp_c >= 43.8:
            thermal_level = 2  # serious
            serious_sec += dt
        elif skin_temp_c >= 41.0:
            thermal_level = 1  # fair
            fair_sec += dt
        else:
            thermal_level = 0  # nominal

        gov_scale = 1.0
        if policy.thermal_governor:
            if thermal_level == 1:
                gov_scale = 0.85
            elif thermal_level == 2:
                gov_scale = 0.60
            elif thermal_level == 3:
                gov_scale = 0.0

        # Person-Alert Boost: if Core ML recently saw a person <= 3.5 m, snap back to 15 Hz!
        person_alert = (
            policy.person_alert_boost
            and detected_person_dist is not None
            and (sim_t - detected_person_t) <= 0.60
            and detected_person_dist <= 3.5
        )

        # Target near Core ML rate
        if state == "chase":
            want_near_hz = (15.0 if person_alert else policy.chase_near_hz) * gov_scale
            want_far_hz = policy.chase_far_hz * gov_scale
        elif state == "scan":
            base_scan_hz = policy.scan_pause_near_hz if scan_pausing else policy.scan_turn_near_hz
            want_near_hz = (15.0 if person_alert else base_scan_hz) * gov_scale
            want_far_hz = 0.0
        else:
            want_near_hz = (15.0 if person_alert else policy.avoid_near_hz) * gov_scale
            want_far_hz = 0.0

        run_near = (
            want_near_hz > 0.0
            and (sim_t - next_coreml_t) + 1e-6 >= (1.0 / max(1.0, want_near_hz))
            and thermal_level < 3
        )
        run_ycbcr = (
            policy.hybrid_ycbcr_chase
            and state == "chase"
            and (not run_near)
            and (sim_t - next_ycbcr_t) + 1e-6 >= (1.0 / 15.0)
            and thermal_level < 3
        )

        # --- Vision Inference Execution ---
        step_ane_j = 0.0
        saw_near_ball_this_frame = False

        # Compute ground-truth person relative pose (used ONLY inside camera sensor model)
        actual_person_dist: Optional[float] = None
        if person_active:
            pdx, pdy = person_x - rx, person_y - ry
            pf = pdx * math.cos(rth) + pdy * math.sin(rth)
            pr = -pdx * math.sin(rth) + pdy * math.cos(rth)
            pdist = math.hypot(pf - INTAKE_FWD_M, pr)
            if pf > 0.15 and abs(pr) < pf * tan_h:
                actual_person_dist = pdist
                min_person_clearance = min(min_person_clearance, pdist)
                if pdist <= 1.35 and person_entered_zone_t is None:
                    person_entered_zone_t = sim_t

        if run_near:
            near_calls += 1
            ane_active_ms += policy.near_infer_ms
            next_coreml_t = sim_t
            step_ane_j += policy.near_power_w * (policy.near_infer_ms / 1000.0) + tail_j

            # Person detection (Core ML only — 98% recall on person at <= 4 m)
            if actual_person_dist is not None and actual_person_dist <= 4.5 and rng.random() < 0.985:
                detected_person_dist = actual_person_dist
                detected_person_t = sim_t
                in_stop = actual_person_dist <= 1.35
            else:
                if (sim_t - detected_person_t) > 0.45:
                    detected_person_dist = None
                in_stop = False
            person_hits.append(in_stop)
            person_hits.pop(0)

            # Near-pass ball detection
            best_b = None
            best_d = 99.0
            for b in balls:
                if b[2] > 0:
                    continue
                dx, dy = b[0] - rx, b[1] - ry
                rel_f = dx * math.cos(rth) + dy * math.sin(rth)
                rel_r = -dx * math.sin(rth) + dy * math.cos(rth)
                if rel_f < 0.25 or rel_f > 7.5 or abs(rel_r) > rel_f * tan_h * 0.96:
                    continue
                px_w = (BALL_DIAM_M / (2.0 * rel_f * tan_h)) * policy.near_w
                eff_mid = 6.2 if (state == "scan" and not scan_pausing) else 4.6
                if rng.random() < _recall_from_px(px_w, midpoint=eff_mid):
                    d_int = math.hypot(rel_f - INTAKE_FWD_M, rel_r)
                    if d_int < best_d:
                        best_d = d_int
                        best_b = (rel_f - INTAKE_FWD_M, math.atan2(rel_r, rel_f), sim_t)
            if best_b is not None:
                last_seen_near = best_b
                saw_near_ball_this_frame = True
            elif last_seen_near is not None and (sim_t - last_seen_near[2]) > 0.25:
                last_seen_near = None

        elif run_ycbcr:
            ycbcr_calls += 1
            next_ycbcr_t = sim_t
            step_ane_j += 0.22 * 0.0016  # 1.6 ms CPU YCbCr, zero ANE!
            best_b = None
            best_d = 99.0
            for b in balls:
                if b[2] > 0:
                    continue
                dx, dy = b[0] - rx, b[1] - ry
                rel_f = dx * math.cos(rth) + dy * math.sin(rth)
                rel_r = -dx * math.sin(rth) + dy * math.cos(rth)
                if rel_f < 0.25 or rel_f > 3.8 or abs(rel_r) > rel_f * tan_h * 0.94:
                    continue
                px_w = (BALL_DIAM_M / (2.0 * rel_f * tan_h)) * 320.0
                if rng.random() < _recall_from_px(px_w, midpoint=2.8):
                    d_int = math.hypot(rel_f - INTAKE_FWD_M, rel_r)
                    if d_int < best_d:
                        best_d = d_int
                        best_b = (rel_f - INTAKE_FWD_M, math.atan2(rel_r, rel_f), sim_t)
            if best_b is not None:
                last_seen_near = best_b
                saw_near_ball_this_frame = True

        # Far-strip scheduling & execution (with Early-Exit Center-First!)
        tiles_to_run: List[Tuple[float, float]] = []
        if thermal_level < 3:
            if not policy.thermal_governor and policy.chase_far_hz > 0 and sim_t + 1e-6 >= next_far_t:
                tiles_to_run = [tile_spans[far_round_robin % 3]]
                far_round_robin += 1
                next_far_t = sim_t + (1.0 / policy.chase_far_hz)
            elif state == "scan" and scan_pausing and scan_phase_t < dt * 1.1:
                if not (policy.early_exit_far_tiles and saw_near_ball_this_frame):
                    n_tiles = policy.scan_pause_far_tiles if thermal_level < 2 else max(1, policy.scan_pause_far_tiles - 1)
                    tiles_to_run = tile_spans[:n_tiles]
            elif want_far_hz > 0 and sim_t + 1e-6 >= next_far_t:
                tiles_to_run = [tile_spans[far_round_robin % 3]]
                far_round_robin += 1
                next_far_t = sim_t + (1.0 / want_far_hz)

        if tiles_to_run:
            best_far = None
            best_fd = 99.0
            eff_w = policy.far_w * 2.85
            for u_min, u_max in tiles_to_run:
                far_calls += 1
                ane_active_ms += policy.far_infer_ms
                step_ane_j += policy.far_power_w * (policy.far_infer_ms / 1000.0) + tail_j
                tile_hit = None
                for b in balls:
                    if b[2] > 0:
                        continue
                    dx, dy = b[0] - rx, b[1] - ry
                    rel_f = dx * math.cos(rth) + dy * math.sin(rth)
                    rel_r = -dx * math.sin(rth) + dy * math.cos(rth)
                    if rel_f < 2.0 or rel_f > 9.5:
                        continue
                    u = rel_r / (rel_f * tan_h)
                    if u < u_min or u > u_max:
                        continue
                    px_w = (BALL_DIAM_M / (2.0 * rel_f * tan_h)) * eff_w
                    if rng.random() < _recall_from_px(px_w, midpoint=4.6):
                        if rel_f < best_fd:
                            best_fd = rel_f
                            tile_hit = math.atan2(rel_r, rel_f)
                if tile_hit is not None:
                    best_far = tile_hit
                    if policy.early_exit_far_tiles:
                        break  # Early-exit! No need to burn ANE on remaining tiles
            if best_far is not None:
                far_hint_bearing = best_far
                far_hint_exp = sim_t + 1.15

        # Total power & thermal ODE (35°C sun + 1.15 W solar + 4010 fan R_th = 3.8 °C/W)
        step_power_w = base_sys_w + (step_ane_j / dt)
        energy_j += step_power_w * dt
        t_eq = ambient_c + (step_power_w + 1.15) * 3.8
        skin_temp_c += ((t_eq - skin_temp_c) / 145.0) * dt
        if skin_temp_c > peak_temp_c:
            peak_temp_c = skin_temp_c

        # --- Honest Non-Oracle Autonomy Control Step ---
        person_stop = sum(person_hits) >= 2
        person_slow = (
            detected_person_dist is not None
            and (sim_t - detected_person_t) <= 0.45
            and detected_person_dist <= 2.2
        )
        if person_stop and person_entered_zone_t is not None:
            person_stop_latencies.append((sim_t - person_entered_zone_t) * 1000.0)
            person_entered_zone_t = None

        v_cmd, w_cmd, belt_on = 0.0, 0.0, False
        if thermal_level == 3 or person_stop:
            v_cmd, w_cmd = 0.0, 0.0
        else:
            near_valid = last_seen_near is not None and (sim_t - last_seen_near[2]) <= 0.25
            spd_cap = 0.35 if person_slow else 0.95
            if state == "blind":
                blind_t += dt
                v_cmd, w_cmd, belt_on = min(0.55, spd_cap), 0.0, True
                if blind_t >= 0.45:
                    state = "scan"
            elif near_valid:
                state = "chase"
                fwd_m, brg, _ = last_seen_near  # type: ignore
                last_ball_fwd = fwd_m
                v_cmd = min(0.62, spd_cap) if fwd_m < 0.70 else spd_cap
                w_cmd = max(-2.4, min(2.4, 3.2 * brg))
                belt_on = fwd_m < 1.2
            elif state == "chase" and last_ball_fwd is not None and last_ball_fwd <= 0.48:
                state = "blind"
                blind_t = 0.0
                last_ball_fwd = None
                v_cmd, w_cmd, belt_on = min(0.55, spd_cap), 0.0, True
            else:
                state = "scan"
                last_ball_fwd = None
                if far_hint_bearing is not None and sim_t <= far_hint_exp:
                    v_cmd = min(0.80, spd_cap)
                    w_cmd = max(-2.0, min(2.0, 2.8 * far_hint_bearing))
                else:
                    scan_phase_t += dt
                    if scan_pausing:
                        v_cmd, w_cmd = 0.0, 0.0
                        if scan_phase_t >= 0.20:
                            scan_pausing = False
                            scan_phase_t = 0.0
                    else:
                        v_cmd, w_cmd = 0.0, 1.55
                        if scan_phase_t >= 0.35:
                            scan_pausing = True
                            scan_phase_t = 0.0

        # Integrate V8.8 kinematics
        rth += w_cmd * dt
        rx = max(-5.0, min(5.1, rx + v_cmd * math.cos(rth) * dt))
        ry = max(-4.6, min(4.6, ry + v_cmd * math.sin(rth) * dt))

        # Ball pickup check (V8.8 ±206 mm wide-ski funnel)
        if belt_on:
            for b in balls:
                if b[2] > 0:
                    continue
                dx, dy = b[0] - rx, b[1] - ry
                rel_f = dx * math.cos(rth) + dy * math.sin(rth)
                rel_r = -dx * math.sin(rth) + dy * math.cos(rth)
                if 0.05 <= rel_f <= INTAKE_FWD_M + 0.14 and abs(rel_r) <= CAPTURE_HALF_W:
                    b[2] = 1.0
                    collected += 1
                    last_seen_near = None

    avg_w = energy_j / max(1.0, sim_t)
    wh_used = energy_j / 3600.0
    balls_per_min = collected / (sim_t / 60.0)
    ane_calls_per_sec = (near_calls + far_calls) / max(1.0, sim_t)
    ane_ms_per_sec = ane_active_ms / max(1.0, sim_t)
    p95_stop = 0.0
    if person_stop_latencies:
        s_lat = sorted(person_stop_latencies)
        p95_stop = s_lat[min(len(s_lat) - 1, int(0.95 * len(s_lat)))]
    return {
        "collected": float(collected),
        "time_sec": sim_t,
        "balls_per_min": balls_per_min,
        "avg_power_w": avg_w,
        "wh_used": wh_used,
        "wh_per_24_balls": wh_used * (24.0 / max(1, collected)),
        "battery_pct": (wh_used / IPHONE13_BATTERY_WH) * 100.0,
        "ane_calls_per_sec": ane_calls_per_sec,
        "ane_ms_per_sec": ane_ms_per_sec,
        "peak_temp_c": peak_temp_c,
        "fair_sec": fair_sec,
        "serious_sec": serious_sec,
        "critical_sec": critical_sec,
        "min_person_m": min_person_clearance,
        "p95_stop_ms": p95_stop,
    }


def benchmark_all(runs_per_policy: int = 25) -> List[Dict[str, float]]:
    summaries = []
    for p in POLICIES:
        rows = [simulate_session(p, seed=2000 + s) for s in range(runs_per_policy)]
        avg = lambda k: sum(r[k] for r in rows) / len(rows)
        summaries.append({
            "name": p.name,  # type: ignore
            "collected": avg("collected"),
            "balls_per_min": avg("balls_per_min"),
            "ane_hz": avg("ane_calls_per_sec"),
            "ane_ms_s": avg("ane_ms_per_sec"),
            "avg_w": avg("avg_power_w"),
            "wh_per_24": avg("wh_per_24_balls"),
            "min_person_m": min(r["min_person_m"] for r in rows),
            "p95_stop_ms": max(r["p95_stop_ms"] for r in rows),
        })
    return summaries


def benchmark_thermal_endurance(duration_min: float = 45.0) -> List[Dict[str, float]]:
    """45-minute direct-sun (35°C) continuous multi-basket endurance stress test."""
    rows = []
    for p in POLICIES:
        r = simulate_session(
            p,
            seed=9901,
            n_balls=24,
            max_time=duration_min * 60.0,
            continuous_refill=True,
            ambient_c=35.0,
            init_temp_c=37.0,
        )
        r["name"] = p.name  # type: ignore
        rows.append(r)
    return rows


def sweep_pareto() -> Tuple[List[Dict[str, float]], List[Dict[str, float]]]:
    """Suite C: Resolution sweep (4:3 native) + Hybrid CoreML rate sweep (with/without PersonBoost)."""
    res_rows = []
    for w, h in [(384, 288), (416, 416), (480, 360), (512, 384), (640, 480), (768, 576)]:
        ms, pw = _model_cost(w, h)
        fms, fpw = _model_cost(w, 192)
        p = VisionPolicy(
            name=f"{w}x{h}",
            near_w=w, near_h=h, far_w=w, far_h=192, hfov_deg=106.0,
            near_infer_ms=ms, far_infer_ms=fms, near_power_w=pw, far_power_w=fpw,
            chase_near_hz=5.0, chase_far_hz=0.0,
            scan_turn_near_hz=5.0, scan_pause_near_hz=15.0, scan_pause_far_tiles=3,
            avoid_near_hz=6.0, thermal_governor=True, early_exit_far_tiles=True,
            hybrid_ycbcr_chase=True, person_alert_boost=True,
        )
        runs = [simulate_session(p, seed=5000 + s) for s in range(15)]
        res_rows.append({
            "label": p.name,  # type: ignore
            "infer_ms": ms,
            "balls_per_min": sum(r["balls_per_min"] for r in runs) / len(runs),
            "ane_ms_s": sum(r["ane_ms_per_sec"] for r in runs) / len(runs),
            "avg_w": sum(r["avg_power_w"] for r in runs) / len(runs),
            "wh_per_24": sum(r["wh_per_24_balls"] for r in runs) / len(runs),
        })

    rate_rows = []
    for boost in (False, True):
        for hz in (3.0, 5.0, 7.5, 10.0, 15.0):
            p = VisionPolicy(
                name=f"512x384 @{hz:.1f}Hz ({'Boost' if boost else 'NoBoost'})",
                near_w=512, near_h=384, far_w=512, far_h=192, hfov_deg=106.0,
                near_infer_ms=6.75, far_infer_ms=3.6, near_power_w=1.95, far_power_w=1.42,
                chase_near_hz=hz, chase_far_hz=0.0,
                scan_turn_near_hz=min(5.0, hz), scan_pause_near_hz=15.0, scan_pause_far_tiles=3,
                avoid_near_hz=6.0, thermal_governor=True, early_exit_far_tiles=True,
                hybrid_ycbcr_chase=True, person_alert_boost=boost,
            )
            runs = [simulate_session(p, seed=6000 + s) for s in range(15)]
            rate_rows.append({
                "label": p.name,  # type: ignore
                "ane_hz": sum(r["ane_calls_per_sec"] for r in runs) / len(runs),
                "ane_ms_s": sum(r["ane_ms_per_sec"] for r in runs) / len(runs),
                "min_person_m": min(r["min_person_m"] for r in runs),
                "p95_stop_ms": max(r["p95_stop_ms"] for r in runs),
                "balls_per_min": sum(r["balls_per_min"] for r in runs) / len(runs),
            })
    return res_rows, rate_rows


def main() -> None:
    print("=" * 124)
    print("SUITE A: TennisBot V8.8 — 25-Run Monte Carlo Cleanup Efficiency (30 Hz sim, Non-Oracle PersonGuard)")
    print("=" * 124)
    results = benchmark_all(runs_per_policy=25)
    print(
        f"{'Policy':<35} | {'Balls':>5} | {'B/min':>5} | {'ANE Hz':>6} | {'ANE ms/s':>8} | "
        f"{'Avg W':>5} | {'Wh/24b':>6} | {'MinPers':>7} | {'P95Stp':>6}"
    )
    print("-" * 124)
    base_ms = results[0]["ane_ms_s"]
    base_bpm = results[0]["balls_per_min"]
    for r in results:
        ane_cut = (1.0 - r["ane_ms_s"] / base_ms) * 100.0
        spd_d = (r["balls_per_min"] / base_bpm - 1.0) * 100.0
        print(
            f"{r['name']:<35} | {r['collected']:>5.1f} | {r['balls_per_min']:>5.2f} | "
            f"{r['ane_hz']:>6.1f} | {r['ane_ms_s']:>7.1f}ms | {r['avg_w']:>5.2f} | "
            f"{r['wh_per_24']:>6.3f} | {r['min_person_m']:>6.2f}m | {r['p95_stop_ms']:>5.0f}ms"
            f"  (ANE {ane_cut:+.0f}%, Spd {spd_d:+.0f}%)"
        )

    print("\n" + "=" * 124)
    print("SUITE B: 45-Minute Direct-Sun Thermal Endurance (35°C ambient + solar soak, iPhone 13 12.41 Wh)")
    print("=" * 124)
    print(
        f"{'Policy':<35} | {'45m Balls':>9} | {'Peak°C':>6} | {'Serious':>7} | {'Crit':>6} | "
        f"{'Avg W':>5} | {'Batt %':>6} | {'ANE ms/s':>8}"
    )
    print("-" * 124)
    for r in benchmark_thermal_endurance(45.0):
        print(
            f"{r['name']:<35} | {r['collected']:>9.0f} | {r['peak_temp_c']:>5.1f}° | "
            f"{r['serious_sec']:>6.0f}s | {r['critical_sec']:>5.0f}s | "
            f"{r['avg_power_w']:>5.2f} | {r['battery_pct']:>5.1f}% | {r['ane_ms_per_sec']:>7.1f}ms"
        )

    res_rows, rate_rows = sweep_pareto()
    print("\n" + "=" * 100)
    print("SUITE C1: Resolution Pareto Curve (Hybrid YCbCr 15Hz + CoreML 5Hz + EarlyExit + PersonBoost)")
    print("=" * 100)
    print(f"{'Resolution':<12} | {'Infer ms':>8} | {'B/min':>6} | {'ANE ms/s':>8} | {'Avg W':>6} | {'Wh/24b':>7}")
    print("-" * 100)
    for r in res_rows:
        print(
            f"{r['label']:<12} | {r['infer_ms']:>7.2f} | {r['balls_per_min']:>6.2f} | "
            f"{r['ane_ms_s']:>7.1f}ms | {r['avg_w']:>6.2f} | {r['wh_per_24']:>7.3f}"
        )

    print("\n" + "=" * 100)
    print("SUITE C2: Hybrid CoreML Rate vs PersonGuard Safety (NoBoost vs Person-Alert Boost)")
    print("=" * 100)
    print(f"{'Schedule':<28} | {'ANE Hz':>6} | {'ANE ms/s':>8} | {'MinPers':>7} | {'P95Stp':>7} | {'B/min':>6}")
    print("-" * 100)
    for r in rate_rows:
        print(
            f"{r['label']:<28} | {r['ane_hz']:>6.1f} | {r['ane_ms_s']:>7.1f}ms | "
            f"{r['min_person_m']:>6.2f}m | {r['p95_stop_ms']:>6.0f}ms | {r['balls_per_min']:>6.2f}"
        )


if __name__ == "__main__":
    main()
