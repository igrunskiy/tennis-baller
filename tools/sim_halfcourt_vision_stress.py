#!/usr/bin/env python3
"""
TennisBot V10-Low-Fixed (v3.1) 50-Ball USTA Half-Court:
  1) 100-Court Stress Test of R16 Winner vs R00 Baseline (10,000 ball pickups)
  2) Head-to-Head 50-Court Vision Model Benchmark across all 8 permissive-license models
     (400 full 50-ball runs = 20,000 ball pickups!) with realistic per-model:
       - Effective far-tile detection range (320/416/512/640 px)
       - Zone-specific per-frame recall (open, far shaded, fence wire, corner shadow/post)
       - Core ML + YCbCr dual-cadence & 35°C/36°C summer-sun thermal throttle
       - Fence glare FP detours & net-class snag risk
"""

from __future__ import annotations

import math
import random
import statistics
from typing import Dict, List, Optional

from sim_halfcourt_50ball_hillclimb import (
    COURT_X_MAX,
    COURT_X_MIN,
    COURT_Y_MAX,
    COURT_Y_MIN,
    PolicyParams,
    _wrap,
    generate_50_balls,
    load_v10_specs,
    simulate_50ball_court,
)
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


def r16_winner_policy() -> PolicyParams:
    return PolicyParams(
        name="R16_Full_V10_Roller_Tempo",
        transit_v=0.74,
        open_scoop_v=0.72,
        wall_sweep_v=0.74,
        corner_v=0.34,
        net_v=0.28,
        w_max=3.90,
        corridor_sweep=True,
        use_memory_map=True,
        fov_scan_w=3.8,
        arc_turn_thresh_deg=65.0,
    )


def _model_max_range_m(m: VisionModelSpec) -> float:
    """Effective detection range with 106° HFOV + far-tile crop (YCbCr has no far-tile CNN)."""
    if not m.has_person_net_head:
        return 8.0
    if m.input_w <= 416:
        return 11.5
    if m.input_w <= 512:
        return 14.0
    return 16.5


def simulate_50ball_with_vision(
    policy: PolicyParams,
    model: VisionModelSpec,
    seed: int,
    v10: Dict,
    thermal: Dict[str, float],
    max_time_s: float = 420.0,
) -> Dict:
    """Closed-loop 50-ball half-court simulation with per-model perception & thermal realism."""
    rng = random.Random(seed * 7919 + hash(model.name) % 9973)
    dm = v10["drivetrain_and_mobility"]
    v_hw_max = float(dm["max_linear_speed_mps"])
    w_hw_max = float(dm["max_yaw_rate_radps"])
    funnel_hw = float(v10["sim_hardware_variant"]["wing_effective_sweep_half_y_m"])
    intake_x = float(v10["sim_hardware_variant"]["p1_x_m"]) - float(v10["sim_hardware_variant"]["axle_cad_x_m"])

    balls = generate_50_balls(seed)
    rx, ry, rth = 9.0, 0.0, 0.0
    v_cur, w_cur = 0.0, 0.0
    dt = 0.05  # 20 Hz control loop
    t = 0.0
    dist_traveled = 0.0
    picked = 0
    net_snags = 0
    glare_detours = 0
    dwell_t = 0.0
    escape_t = 0.0
    escape_turn_dir = 1.0
    ghost_fp: Optional[List[float]] = None  # [gx, gy, ttl_s]
    active_target_idx: Optional[int] = None

    max_range = _model_max_range_m(model)
    hot_scale = max(0.35, float(thermal.get("hot_fps_scale", 1.0)))
    # Models that hit .critical thermal state in 35°C sun also throttle transit speed (iOS safety)
    thermal_speed_cap = 0.80 if thermal.get("critical_35_sec", 0.0) > 60.0 else 1.0
    eff_ml_hz = model.coreml_hz * hot_scale
    eff_ycbcr_hz = model.ycbcr_assist_hz * hot_scale
    ml_period = (1.0 / eff_ml_hz) if eff_ml_hz > 0.1 else 1e9
    ycbcr_period = (1.0 / eff_ycbcr_hz) if eff_ycbcr_hz > 0.1 else 1e9
    next_ml_t = 0.0
    next_ycbcr_t = 0.0

    steps = int(max_time_s / dt)
    for step_i in range(steps):
        t = step_i * dt
        if picked >= 50:
            break

        # 1. Realistic dual-cadence vision tick (Core ML and/or YCbCr)
        is_ml = t >= next_ml_t - 1e-6
        is_yc = t >= next_ycbcr_t - 1e-6
        if is_ml:
            next_ml_t = t + ml_period
        if is_yc:
            next_ycbcr_t = t + ycbcr_period

        if is_ml or is_yc:
            for b in balls:
                if b["picked"] or b["seen"]:
                    continue
                dx, dy = b["x"] - rx, b["y"] - ry
                dist = math.hypot(dx, dy)
                if dist < 0.37 or dist > max_range:
                    continue
                if abs(_wrap(math.atan2(dy, dx) - rth)) > math.radians(53.0):
                    continue
                # Zone-specific per-frame recall
                z = b["zone"]
                if is_ml:
                    if z == "corner":
                        # 30% of corner balls are post-occluded, 70% corner shadow
                        p_rec = 0.30 * model.recall_post_occluded + 0.70 * model.recall_corner_shadow
                    elif z.startswith("wall"):
                        p_rec = model.recall_fence_wire
                    elif dist > 4.5:
                        p_rec = model.recall_far_shaded
                    else:
                        p_rec = model.recall_open
                else:
                    if z == "corner":
                        p_rec = YCBCR_RECALL_CORNER
                    elif z.startswith("wall"):
                        p_rec = YCBCR_RECALL_FENCE
                    elif dist > 4.5:
                        p_rec = YCBCR_RECALL_FAR_SHADED
                    else:
                        p_rec = YCBCR_RECALL_OPEN
                # Distance falloff past 65% of max_range
                if dist > 0.65 * max_range:
                    frac = (dist - 0.65 * max_range) / max(0.5, 0.35 * max_range)
                    p_rec *= max(0.20, 1.0 - 0.75 * frac)
                if rng.random() < p_rec:
                    b["seen"] = True

            # Transient fence-glare false positive (only when no active ghost)
            if ghost_fp is None:
                fp_rate = model.fp_fence_glare_rate if is_ml else YCBCR_FP_GLARE
                # Only triggers when looking near a fence (every frame weighted by 0.08 court glare duty)
                if rng.random() < fp_rate * 0.08:
                    gx = min(COURT_X_MAX - 0.08, max(COURT_X_MIN + 0.2, rx + math.cos(rth) * 3.0))
                    gy = min(COURT_Y_MAX - 0.08, max(COURT_Y_MIN + 0.08, ry + math.sin(rth) * 3.0))
                    # Longer persistence when no Core ML verifier (YCbCr-only)
                    ttl = 1.6 if not model.has_person_net_head else 0.55
                    ghost_fp = [gx, gy, ttl]
                    glare_detours += 1

        if ghost_fp is not None:
            ghost_fp[2] -= dt
            if ghost_fp[2] <= 0.0 or math.hypot(ghost_fp[0] - rx, ghost_fp[1] - ry) < 1.1:
                ghost_fp = None

        cand_idxs = [i for i, b in enumerate(balls) if (not b["picked"]) and b["seen"]]

        # 2. Dwell / Escape / Pursuit
        v_cmd = 0.0
        w_cmd = 0.0
        if dwell_t > 0.0:
            dwell_t -= dt
            v_cmd = 0.05
        elif escape_t > 0.0:
            escape_t -= dt
            if escape_t > 0.35:
                v_cmd = -0.35
            else:
                w_cmd = 2.4 * escape_turn_dir
        elif not cand_idxs and ghost_fp is None:
            # Spin to scan for unseen balls; if we already spun >3s with none seen, cruise toward center
            v_cmd = 0.35 if (step_i % 120) >= 65 else 0.0
            w_cmd = min(w_hw_max, policy.fov_scan_w) if v_cmd == 0.0 else 0.6
            active_target_idx = None
        else:
            if (step_i % 4 == 0) or (active_target_idx is None) or (active_target_idx not in cand_idxs):
                if cand_idxs:
                    active_target_idx = min(
                        cand_idxs,
                        key=lambda i: (balls[i]["x"] - rx) ** 2 + (balls[i]["y"] - ry) ** 2,
                    )
                else:
                    active_target_idx = None

            if active_target_idx is not None:
                tb = balls[active_target_idx]
                tx, ty = tb["x"], tb["y"]
                tz = tb["zone"]
                # Corridor midpoint sweep
                if policy.corridor_sweep:
                    d_t = math.hypot(tx - rx, ty - ry)
                    if d_t > 0.45:
                        ux, uy = (tx - rx) / d_t, (ty - ry) / d_t
                        best_pair = None
                        for j in cand_idxs:
                            if j == active_target_idx:
                                continue
                            b2 = balls[j]
                            px, py = b2["x"] - rx, b2["y"] - ry
                            along = px * ux + py * uy
                            if abs(along - d_t) <= 0.35:
                                lat = abs(-px * uy + py * ux)
                                if lat <= funnel_hw - 0.025:
                                    best_pair = (b2["x"], b2["y"])
                                    break
                        if best_pair is not None:
                            tx = 0.5 * (tx + best_pair[0])
                            ty = 0.5 * (ty + best_pair[1])
            else:
                tx, ty, tz = ghost_fp[0], ghost_fp[1], "wall_back"

            dx, dy = tx - rx, ty - ry
            dist = math.hypot(dx, dy)
            # Add realistic bbox jitter noise to steering heading
            jitter = rng.gauss(0.0, model.bbox_jitter_m / max(0.8, dist))
            err = _wrap(math.atan2(dy, dx) - rth + jitter)
            w_lim = min(w_hw_max, policy.w_max)
            w_cmd = max(-w_lim, min(w_lim, 4.8 * err))

            if dist > 0.95:
                v_des = policy.transit_v
            elif tz == "corner":
                v_des = policy.corner_v
            elif tz == "net":
                v_des = policy.net_v
            elif tz.startswith("wall"):
                v_des = policy.wall_sweep_v
            else:
                v_des = policy.open_scoop_v

            v_des = min(v_hw_max, v_des) * thermal_speed_cap
            arc_rad = math.radians(policy.arc_turn_thresh_deg)
            if abs(err) > arc_rad:
                v_cmd = 0.0
            else:
                v_cmd = v_des * max(0.25, math.cos(err))

        # 3. Dynamics & fence clamping
        mass = 3.05 + 0.058 * picked
        a_max = 1.65 * (3.05 / mass)
        v_cur += max(-a_max * dt, min(a_max * dt, v_cmd - v_cur))
        w_cur += max(-8.0 * dt, min(8.0 * dt, w_cmd - w_cur))
        rth = _wrap(rth + w_cur * dt)
        nx = rx + v_cur * math.cos(rth) * dt
        ny = ry + v_cur * math.sin(rth) * dt
        dist_traveled += abs(v_cur) * dt

        nx = max(COURT_X_MIN + 0.24, min(COURT_X_MAX - 0.24, nx))
        ny = max(COURT_Y_MIN + 0.24, min(COURT_Y_MAX - 0.24, ny))
        rx, ry = nx, ny

        # 4. Ball pickup check
        mx = rx + intake_x * math.cos(rth)
        my = ry + intake_x * math.sin(rth)
        cos_t, sin_t = math.cos(rth), math.sin(rth)
        picked_special = None
        for b in balls:
            if b["picked"]:
                continue
            bx, by = b["x"] - rx, b["y"] - ry
            lx = bx * cos_t + by * sin_t
            ly = -bx * sin_t + by * cos_t
            if (0.20 <= lx <= intake_x + 0.095) and (abs(ly) <= funnel_hw + 0.015):
                b["picked"] = True
                b["seen"] = True
                picked += 1
                if b["zone"] in ("corner", "net"):
                    picked_special = b["zone"]

        if picked_special == "corner":
            near_more = any((not b["picked"]) and math.hypot(b["x"] - mx, b["y"] - my) < 0.48 for b in balls)
            if not near_more:
                dwell_t = 0.25
                escape_t = 0.65
                escape_turn_dir = 1.0 if ry < 0 else -1.0
        elif picked_special == "net":
            # Without tennis_net class (YCbCr-320), 22% chance of net-mesh snag -> extra 2.5 s backout!
            if (not model.has_person_net_head) and rng.random() < 0.22:
                net_snags += 1
                dwell_t = 0.40
                escape_t = 2.10
                escape_turn_dir = 1.0 if ry > 0 else -1.0
            else:
                near_more = any(
                    (not b["picked"]) and b["zone"] == "net" and math.hypot(b["x"] - mx, b["y"] - my) < 0.42
                    for b in balls
                )
                if not near_more:
                    dwell_t = 0.30
                    escape_t = 0.60
                    escape_turn_dir = 1.0 if ry > 0 else -1.0

    return {
        "time_s": round(t, 2),
        "picked": picked,
        "dist_m": round(dist_traveled, 1),
        "net_snags": net_snags,
        "glare_detours": glare_detours,
    }


def _percentile(sorted_vals: List[float], p: float) -> float:
    idx = min(len(sorted_vals) - 1, max(0, int(round((p / 100.0) * (len(sorted_vals) - 1)))))
    return sorted_vals[idx]


def run_100_court_stress_test() -> Dict:
    v10 = load_v10_specs()
    seeds = list(range(1001, 1101))  # 100 independent random 50-ball half-courts
    r16 = r16_winner_policy()
    r00 = PolicyParams(name="R00_Baseline_Greedy_Nearest")

    print("=== PART 1: 100-COURT STRESS TEST (5,000 BALLS EACH) ===")
    summary = {}
    for pol in (r00, r16):
        res_list = [simulate_50ball_court(pol, s, v10) for s in seeds]
        ts = sorted(r["time_s"] for r in res_list)
        ds = [r["dist_m"] for r in res_list]
        ps = [r["picked"] for r in res_list]
        snags = sum(r["net_snags"] for r in res_list)
        all50 = sum(1 for p in ps if p == 50)
        summary[pol.name] = {
            "mean_s": round(statistics.mean(ts), 2),
            "std_s": round(statistics.stdev(ts), 2),
            "p50_s": round(_percentile(ts, 50), 2),
            "p90_s": round(_percentile(ts, 90), 2),
            "p95_s": round(_percentile(ts, 95), 2),
            "best_s": round(ts[0], 2),
            "worst_s": round(ts[-1], 2),
            "mean_dist_m": round(statistics.mean(ds), 1),
            "all_50_pct": all50,
            "net_snags": snags,
        }
        s = summary[pol.name]
        print(
            f"{pol.name:28s} | mean {s['mean_s']:6.2f} +/- {s['std_s']:5.2f}s "
            f"| p50 {s['p50_s']:6.2f}s | p95 {s['p95_s']:6.2f}s | range [{s['best_s']:.1f}, {s['worst_s']:.1f}]s "
            f"| 50/50: {s['all_50_pct']}/100 | snags: {s['net_snags']}"
        )
    return summary


def run_vision_model_head_to_head(n_courts: int = 50) -> List[Dict]:
    v10 = load_v10_specs()
    r16 = r16_winner_policy()
    seeds = list(range(2001, 2001 + n_courts))

    print(f"\n=== PART 2: 8 VISION MODELS HEAD-TO-HEAD ({n_courts} COURTS x 50 BALLS = {n_courts * 50} BALLS / MODEL) ===")
    rows: List[Dict] = []
    for m in CANDIDATE_MODELS:
        th = measure_thermal_and_safety(m)
        res_list = [simulate_50ball_with_vision(r16, m, s, v10, th) for s in seeds]
        ts = sorted(r["time_s"] for r in res_list)
        ps = [r["picked"] for r in res_list]
        snags = sum(r["net_snags"] for r in res_list)
        all50 = sum(1 for p in ps if p == 50)
        row = {
            "name": m.name,
            "license": f"{m.license_id}/{m.weights_license}",
            "mean_s": round(statistics.mean(ts), 2),
            "p95_s": round(_percentile(ts, 95), 2),
            "best_s": round(ts[0], 2),
            "worst_s": round(ts[-1], 2),
            "all_50": f"{all50}/{n_courts}",
            "mean_picked": round(statistics.mean(ps), 2),
            "net_snags": snags,
            "crit_35_s": round(th["critical_35_sec"], 0),
            "crit_36_s": round(th["critical_36_sec"], 0),
            "hot_fps": round(th["hot_fps_scale"], 2),
        }
        rows.append(row)

    rows.sort(key=lambda r: (r["crit_35_s"] > 0, r["net_snags"] > 0, r["mean_s"]))
    for r in rows:
        print(
            f"{r['name']:27s} | {r['mean_s']:6.2f}s (p95 {r['p95_s']:6.2f}s) "
            f"| 50/50: {r['all_50']:5s} | snags: {r['net_snags']:2d} "
            f"| 35C crit: {r['crit_35_s']:4.0f}s | 36C crit: {r['crit_36_s']:4.0f}s | {r['license']}"
        )
    return rows


if __name__ == "__main__":
    run_100_court_stress_test()
    run_vision_model_head_to_head(n_courts=50)
