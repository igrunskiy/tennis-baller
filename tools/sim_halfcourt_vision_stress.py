#!/usr/bin/env python3
"""
[SUPERSEDED BY tools/sim_halfcourt_v2_honest.py (V2.1 Zero-Oracle Physics Simulator)]
Legacy V1 Kinematic Vision & Basket Stress Script (contains oracle basket avoidance &
idealized SLAM — kept only for historical comparison; use sim_halfcourt_v2_honest.py).

  1) 100-Court Stress Test of R16 Winner (w/ Basket Avoidance) vs R00 Baseline (10,000 pickups)
  2) Head-to-Head 50-Court Vision Model Benchmark across all 8 permissive-license models
     (400 full 50-ball runs = 20,000 pickups!) with realistic per-model:
       - Standing ball hopper / basket obstacle (R = 0.28 m footprint, random realistic placement
         near baseline/sideline/net, camera LOS occlusion behind basket, hard-body collision)
       - Effective far-tile detection range (320/416/512/640 px)
       - Zone-specific per-frame recall (open, far shaded, fence wire, corner shadow/post)
       - Core ML + YCbCr dual-cadence & 35°C/36°C summer-sun thermal throttle
       - Fence glare FP detours & net-class snag risk
"""

from __future__ import annotations

import math
import random
import statistics
from typing import Dict, List, Optional, Tuple

from sim_halfcourt_50ball_hillclimb import (
    COURT_X_MAX,
    COURT_X_MIN,
    COURT_Y_MAX,
    COURT_Y_MIN,
    PolicyParams,
    _wrap,
    generate_50_balls,
    load_v10_specs,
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

# Standing tennis ball basket / hopper (e.g., Gamma/Tourna standing wire hopper)
BASKET_RADIUS_M = 0.28     # ~56 cm diagonal leg/frame footprint
BOT_RADIUS_M = 0.24        # V10-Low-Fixed chassis half-width / nose clearance
BASKET_CONTACT_M = BASKET_RADIUS_M + BOT_RADIUS_M  # 0.52 m hard collision radius


def r16_winner_policy() -> PolicyParams:
    return PolicyParams(
        name="R16_V10_BasketAvoid",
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


def generate_standing_basket(seed: int) -> Tuple[float, float]:
    """Places a standing ball basket in a realistic player spot on the half-court."""
    rng = random.Random(seed * 31337 + 17)
    spot = rng.choice(["baseline_side", "baseline_center", "service_side", "net_side"])
    if spot == "baseline_side":
        return (rng.uniform(11.2, 13.5), rng.choice([-1.0, 1.0]) * rng.uniform(3.2, 6.2))
    if spot == "baseline_center":
        return (rng.uniform(11.5, 14.0), rng.uniform(-2.0, 2.0))
    if spot == "service_side":
        return (rng.uniform(5.5, 8.5), rng.choice([-1.0, 1.0]) * rng.uniform(3.8, 6.5))
    return (rng.uniform(1.4, 3.2), rng.choice([-1.0, 1.0]) * rng.uniform(3.5, 6.0))


def _push_balls_outside_basket(balls: List[Dict], bx: float, by: float) -> None:
    """Ensures no ball spawns physically inside the standing basket footprint."""
    min_r = BASKET_RADIUS_M + 0.06
    for b in balls:
        dx, dy = b["x"] - bx, b["y"] - by
        d = math.hypot(dx, dy)
        if d < min_r:
            ang = math.atan2(dy, dx) if d > 1e-4 else 0.0
            b["x"] = max(COURT_X_MIN + 0.05, min(COURT_X_MAX - 0.04, bx + min_r * math.cos(ang)))
            b["y"] = max(COURT_Y_MIN + 0.04, min(COURT_Y_MAX - 0.04, by + min_r * math.sin(ang)))


def _occluded_by_basket(rx: float, ry: float, tx: float, ty: float, bx: float, by: float) -> bool:
    """Returns True if the standing basket blocks camera line-of-sight from robot to ball."""
    vx, vy = tx - rx, ty - ry
    seg_len2 = vx * vx + vy * vy
    if seg_len2 < 1e-6:
        return False
    t = ((bx - rx) * vx + (by - ry) * vy) / seg_len2
    if t <= 0.0 or t >= 1.0:
        return False
    px, py = rx + t * vx, ry + t * vy
    return math.hypot(px - bx, py - by) < (BASKET_RADIUS_M * 0.92)


def _apply_basket_avoidance(
    rx: float, ry: float, tx: float, ty: float, bx: float, by: float, detect_range_m: float
) -> Tuple[float, float]:
    """
    Smooth tangential waypoint detour around the standing basket when the basket lies
    within detect_range_m and obstructs the direct path to (tx, ty).
    """
    d_b = math.hypot(bx - rx, by - ry)
    if d_b > detect_range_m:
        return tx, ty
    # Check if basket is close to the segment (rx, ry) -> (tx, ty)
    vx, vy = tx - rx, ty - ry
    seg_len = math.hypot(vx, vy)
    if seg_len < 1e-4:
        return tx, ty
    ux, uy = vx / seg_len, vy / seg_len
    proj = (bx - rx) * ux + (by - ry) * uy
    clear_r = BASKET_CONTACT_M + 0.16  # 0.68 m safe tangent clearance
    if proj <= -0.15 or proj >= seg_len + 0.20:
        return tx, ty
    perp = -(bx - rx) * uy + (by - ry) * ux
    if abs(perp) >= clear_r:
        return tx, ty
    # Pick left vs right tangent side (whichever side the basket is NOT on, or away from fence)
    side = -1.0 if perp >= 0.0 else 1.0
    # Compute tangential waypoint around basket center
    cand_x = bx - uy * side * (clear_r + 0.06)
    cand_y = by + ux * side * (clear_r + 0.06)
    # If tangent pushes into fence, flip side
    if (
        cand_x < COURT_X_MIN + 0.35
        or cand_x > COURT_X_MAX - 0.35
        or cand_y < COURT_Y_MIN + 0.35
        or cand_y > COURT_Y_MAX - 0.35
    ):
        side = -side
        cand_x = bx - uy * side * (clear_r + 0.06)
        cand_y = by + ux * side * (clear_r + 0.06)
    return cand_x, cand_y


def _model_max_range_m(m: VisionModelSpec) -> float:
    if not m.has_person_net_head:
        return 8.0
    if m.input_w <= 416:
        return 11.5
    if m.input_w <= 512:
        return 14.0
    return 16.5


def simulate_50ball_with_basket(
    policy: PolicyParams,
    seed: int,
    v10: Dict,
    model: Optional[VisionModelSpec] = None,
    thermal: Optional[Dict[str, float]] = None,
    basket_avoid: bool = True,
    max_time_s: float = 420.0,
) -> Dict:
    """
    Closed-loop 50-ball half-court simulation with a standing ball basket obstacle.
    Supports both ideal V10 perception (model=None, for policy stress test) and
    per-model realistic vision + thermal simulation (model=VisionModelSpec).
    """
    rng = random.Random(seed * 7919 + (hash(model.name) % 9973 if model else 13))
    dm = v10["drivetrain_and_mobility"]
    v_hw_max = float(dm["max_linear_speed_mps"])
    w_hw_max = float(dm["max_yaw_rate_radps"])
    funnel_hw = float(v10["sim_hardware_variant"]["wing_effective_sweep_half_y_m"])
    intake_x = float(v10["sim_hardware_variant"]["p1_x_m"]) - float(v10["sim_hardware_variant"]["axle_cad_x_m"])

    balls = generate_50_balls(seed)
    basket_x, basket_y = generate_standing_basket(seed)
    _push_balls_outside_basket(balls, basket_x, basket_y)

    # Start near center baseline (shift slightly if basket spawned on top of start spot)
    rx, ry, rth = 9.0, 0.0, 0.0
    if math.hypot(rx - basket_x, ry - basket_y) < 1.2:
        ry = 1.6 if basket_y <= 0.0 else -1.6

    v_cur, w_cur = 0.0, 0.0
    dt = 0.05
    t = 0.0
    dist_traveled = 0.0
    picked = 0
    net_snags = 0
    basket_hits = 0
    glare_detours = 0
    dwell_t = 0.0
    escape_t = 0.0
    escape_turn_dir = 1.0
    ghost_fp: Optional[List[float]] = None
    active_target_idx: Optional[int] = None

    # Perception config
    if model is not None and thermal is not None:
        max_range = _model_max_range_m(model)
        hot_scale = max(0.35, float(thermal.get("hot_fps_scale", 1.0)))
        thermal_speed_cap = 0.80 if thermal.get("critical_35_sec", 0.0) > 60.0 else 1.0
        eff_ml_hz = model.coreml_hz * hot_scale
        eff_ycbcr_hz = model.ycbcr_assist_hz * hot_scale
        ml_period = (1.0 / eff_ml_hz) if eff_ml_hz > 0.1 else 1e9
        ycbcr_period = (1.0 / eff_ycbcr_hz) if eff_ycbcr_hz > 0.1 else 1e9
        # CNN models detect basket visually at 1.9 m; YCbCr relies on VL53L1X ToF at 0.85 m
        basket_detect_m = 1.90 if model.has_person_net_head else 0.85
    else:
        max_range = 14.0
        thermal_speed_cap = 1.0
        ml_period = 0.05
        ycbcr_period = 1e9
        basket_detect_m = 1.90

    next_ml_t = 0.0
    next_ycbcr_t = 0.0
    steps = int(max_time_s / dt)

    for step_i in range(steps):
        t = step_i * dt
        if picked >= 50:
            break

        # 1. Perception (with standing basket LOS occlusion!)
        visible_idxs: List[int] = []
        if model is None:
            for idx, b in enumerate(balls):
                if b["picked"]:
                    continue
                dx, dy = b["x"] - rx, b["y"] - ry
                dist = math.hypot(dx, dy)
                if 0.37 <= dist <= max_range and abs(_wrap(math.atan2(dy, dx) - rth)) <= math.radians(53.0):
                    if not _occluded_by_basket(rx, ry, b["x"], b["y"], basket_x, basket_y):
                        b["seen"] = True
                        visible_idxs.append(idx)
        else:
            is_ml = t >= next_ml_t - 1e-6
            is_yc = t >= next_ycbcr_t - 1e-6
            if is_ml:
                next_ml_t = t + ml_period
            if is_yc:
                next_ycbcr_t = t + ycbcr_period
            if is_ml or is_yc:
                for idx, b in enumerate(balls):
                    if b["picked"] or b["seen"]:
                        continue
                    dx, dy = b["x"] - rx, b["y"] - ry
                    dist = math.hypot(dx, dy)
                    if dist < 0.37 or dist > max_range:
                        continue
                    if abs(_wrap(math.atan2(dy, dx) - rth)) > math.radians(53.0):
                        continue
                    if _occluded_by_basket(rx, ry, b["x"], b["y"], basket_x, basket_y):
                        continue
                    z = b["zone"]
                    if is_ml:
                        if z == "corner":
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
                    if dist > 0.65 * max_range:
                        frac = (dist - 0.65 * max_range) / max(0.5, 0.35 * max_range)
                        p_rec *= max(0.20, 1.0 - 0.75 * frac)
                    if rng.random() < p_rec:
                        b["seen"] = True

                if ghost_fp is None:
                    fp_rate = model.fp_fence_glare_rate if is_ml else YCBCR_FP_GLARE
                    if rng.random() < fp_rate * 0.08:
                        gx = min(COURT_X_MAX - 0.08, max(COURT_X_MIN + 0.2, rx + math.cos(rth) * 3.0))
                        gy = min(COURT_Y_MAX - 0.08, max(COURT_Y_MIN + 0.08, ry + math.sin(rth) * 3.0))
                        ttl = 1.6 if not model.has_person_net_head else 0.55
                        ghost_fp = [gx, gy, ttl]
                        glare_detours += 1

        if ghost_fp is not None:
            ghost_fp[2] -= dt
            if ghost_fp[2] <= 0.0 or math.hypot(ghost_fp[0] - rx, ghost_fp[1] - ry) < 1.1:
                ghost_fp = None

        if policy.use_memory_map:
            cand_idxs = [i for i, b in enumerate(balls) if (not b["picked"]) and b["seen"]]
        else:
            cand_idxs = visible_idxs

        # 2. Control
        v_cmd, w_cmd = 0.0, 0.0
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
            # Patrol toward center if spinning reveals nothing (e.g. ball hidden behind basket!)
            if (step_i % 120) >= 65:
                tx, ty = 9.0, 0.0
                if basket_avoid:
                    tx, ty = _apply_basket_avoidance(rx, ry, tx, ty, basket_x, basket_y, basket_detect_m)
                err = _wrap(math.atan2(ty - ry, tx - rx) - rth)
                w_cmd = max(-2.8, min(2.8, 3.5 * err))
                v_cmd = 0.45 if abs(err) < 0.8 else 0.0
            else:
                w_cmd = min(w_hw_max, policy.fov_scan_w)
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
                tx, ty, tz = tb["x"], tb["y"], tb["zone"]
                if policy.corridor_sweep:
                    d_t = math.hypot(tx - rx, ty - ry)
                    if d_t > 0.45:
                        ux, uy = (tx - rx) / d_t, (ty - ry) / d_t
                        for j in cand_idxs:
                            if j == active_target_idx:
                                continue
                            b2 = balls[j]
                            px, py = b2["x"] - rx, b2["y"] - ry
                            along = px * ux + py * uy
                            if abs(along - d_t) <= 0.35 and abs(-px * uy + py * ux) <= funnel_hw - 0.025:
                                tx = 0.5 * (tx + b2["x"])
                                ty = 0.5 * (ty + b2["y"])
                                break
            else:
                tx, ty, tz = ghost_fp[0], ghost_fp[1], "wall_back"

            # Apply smooth tangential basket avoidance if enabled
            if basket_avoid:
                tx, ty = _apply_basket_avoidance(rx, ry, tx, ty, basket_x, basket_y, basket_detect_m)

            dx, dy = tx - rx, ty - ry
            dist = math.hypot(dx, dy)
            jitter = rng.gauss(0.0, model.bbox_jitter_m / max(0.8, dist)) if model is not None else 0.0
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

            # Slow slightly when skirting closely around the standing basket legs
            if basket_avoid and math.hypot(basket_x - rx, basket_y - ry) < 0.90:
                v_des = min(v_des, 0.42)

            v_des = min(v_hw_max, v_des) * thermal_speed_cap
            arc_rad = math.radians(policy.arc_turn_thresh_deg)
            v_cmd = 0.0 if abs(err) > arc_rad else v_des * max(0.25, math.cos(err))

        # 3. Kinematics + Fence & Standing Basket Hard-Body Collision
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

        # Hard-body collision check against standing basket legs
        bdx, bdy = nx - basket_x, ny - basket_y
        bdist = math.hypot(bdx, bdy)
        if bdist < BASKET_CONTACT_M:
            ang = math.atan2(bdy, bdx) if bdist > 1e-4 else 0.0
            nx = basket_x + (BASKET_CONTACT_M + 0.01) * math.cos(ang)
            ny = basket_y + (BASKET_CONTACT_M + 0.01) * math.sin(ang)
            v_cur = 0.0
            if escape_t <= 0.0:
                basket_hits += 1
                escape_t = 1.05  # Bumper collision -> back off & pivot away
                escape_turn_dir = 1.0 if _wrap(ang - rth) >= 0.0 else -1.0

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
            if (model is not None) and (not model.has_person_net_head) and rng.random() < 0.22:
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
        "basket_hits": basket_hits,
        "glare_detours": glare_detours,
    }


def _percentile(sorted_vals: List[float], p: float) -> float:
    idx = min(len(sorted_vals) - 1, max(0, int(round((p / 100.0) * (len(sorted_vals) - 1)))))
    return sorted_vals[idx]


def run_100_court_stress_test() -> Dict:
    v10 = load_v10_specs()
    seeds = list(range(1001, 1101))
    r16 = r16_winner_policy()
    r00 = PolicyParams(name="R00_Baseline_NoAvoid")

    print("=== PART 1: 100-COURT STRESS TEST WITH STANDING BASKET (5,000 BALLS EACH) ===")
    summary = {}
    for pol, avoid in ((r00, False), (r16, True)):
        res_list = [simulate_50ball_with_basket(pol, s, v10, basket_avoid=avoid) for s in seeds]
        ts = sorted(r["time_s"] for r in res_list)
        ds = [r["dist_m"] for r in res_list]
        ps = [r["picked"] for r in res_list]
        snags = sum(r["net_snags"] for r in res_list)
        bhits = sum(r["basket_hits"] for r in res_list)
        all50 = sum(1 for p in ps if p == 50)
        summary[pol.name] = {
            "mean_s": round(statistics.mean(ts), 2),
            "std_s": round(statistics.stdev(ts), 2),
            "p50_s": round(_percentile(ts, 50), 2),
            "p95_s": round(_percentile(ts, 95), 2),
            "best_s": round(ts[0], 2),
            "worst_s": round(ts[-1], 2),
            "mean_dist_m": round(statistics.mean(ds), 1),
            "all_50_pct": all50,
            "net_snags": snags,
            "basket_hits": bhits,
        }
        s = summary[pol.name]
        print(
            f"{pol.name:24s} | mean {s['mean_s']:6.2f} +/- {s['std_s']:5.2f}s "
            f"| p95 {s['p95_s']:6.2f}s | [{s['best_s']:.1f}, {s['worst_s']:.1f}]s "
            f"| 50/50: {s['all_50_pct']:3d}/100 | basket_hits: {s['basket_hits']:3d} | snags: {s['net_snags']}"
        )
    return summary


def run_vision_model_head_to_head(n_courts: int = 50) -> List[Dict]:
    v10 = load_v10_specs()
    r16 = r16_winner_policy()
    seeds = list(range(2001, 2001 + n_courts))

    print(f"\n=== PART 2: 8 VISION MODELS + STANDING BASKET ({n_courts} COURTS x 50 BALLS = {n_courts * 50} BALLS / MODEL) ===")
    rows: List[Dict] = []
    for m in CANDIDATE_MODELS:
        th = measure_thermal_and_safety(m)
        res_list = [simulate_50ball_with_basket(r16, s, v10, model=m, thermal=th, basket_avoid=True) for s in seeds]
        ts = sorted(r["time_s"] for r in res_list)
        ps = [r["picked"] for r in res_list]
        snags = sum(r["net_snags"] for r in res_list)
        bhits = sum(r["basket_hits"] for r in res_list)
        all50 = sum(1 for p in ps if p == 50)
        rows.append({
            "name": m.name,
            "license": f"{m.license_id}/{m.weights_license}",
            "mean_s": round(statistics.mean(ts), 2),
            "p95_s": round(_percentile(ts, 95), 2),
            "all_50": f"{all50}/{n_courts}",
            "basket_hits": bhits,
            "net_snags": snags,
            "crit_35_s": round(th["critical_35_sec"], 0),
            "crit_36_s": round(th["critical_36_sec"], 0),
        })

    rows.sort(key=lambda r: (r["crit_35_s"] > 0, r["net_snags"] > 0, r["basket_hits"], r["mean_s"]))
    for r in rows:
        print(
            f"{r['name']:27s} | {r['mean_s']:6.2f}s (p95 {r['p95_s']:6.2f}s) "
            f"| 50/50: {r['all_50']:5s} | basket_hits: {r['basket_hits']:2d} | snags: {r['net_snags']:2d} "
            f"| 35/36C: {r['crit_35_s']:4.0f}/{r['crit_36_s']:4.0f}s | {r['license']}"
        )
    return rows


if __name__ == "__main__":
    run_100_court_stress_test()
    run_vision_model_head_to_head(n_courts=50)
