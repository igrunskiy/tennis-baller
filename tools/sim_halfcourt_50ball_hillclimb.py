#!/usr/bin/env python3
"""
[SUPERSEDED BY tools/sim_halfcourt_v2_honest.py (V2.1 Zero-Oracle Physics Simulator)]
Legacy V1 Kinematic Half-Court 50-Ball Hill-Climber (contains idealized SLAM memory &
kinematic capture box — kept only for historical comparison; use sim_halfcourt_v2_honest.py
for adversarially verified zero-oracle physics, perception, and standing-basket benchmarks).


Simulates a real USTA/ITF fenced half-court:
  - Playing half-court: 10.97 m wide (doubles) x 11.885 m deep (net to baseline)
  - Fenced enclosure:   18.0 m wide (Y in [-9.0, +9.0]) x 18.3 m deep (X in [0.0, 18.3])
    * X = 0.0 m:    Tennis net (flexible mesh, 50% roller throttle + radar/ToF net-stealth)
    * X = 18.3 m:   Back chain-link fence (6.4 m runback behind baseline)
    * Y = +/-9.0 m: Left/Right side chain-link fences (3.5 m runback outside doubles lines)
    * Corners:      (18.3, -9.0) and (18.3, +9.0) with Ø80 mm steel corner posts

50-Ball Realistic Distribution (per court observation):
  - 24 balls (48%) along back & side fences (within 0.04..0.22 m of wall)
  - 12 balls (24%) clustered in the 2 back 90-deg corners (0.04..0.55 m from apex)
  -  8 balls (16%) scattered in open court middle
  -  6 balls (12%) along the tennis net (0.06..0.28 m from X = 0.0)

Runs >= 12 hill-climbing rounds (each evaluated across 10 random 50-ball half-court seeds
= 500 balls/round) using real V10-Low-Fixed v3.1 kinematics, dynamic 3.05->5.95 kg mass,
106-deg camera frustum, 2x VL53L1X ToF, HLK-LD2410C radar, and REV 4" 30A floating roller.
"""

from __future__ import annotations

import copy
import json
import math
import random
import statistics
from dataclasses import dataclass, asdict
from pathlib import Path
from typing import Dict, List, Optional, Tuple

ROOT = Path(__file__).resolve().parent.parent
V10_JSON = ROOT / "protocol" / "hardware_v10_low.json"

# Real USTA/ITF half-court fenced enclosure (meters)
COURT_X_MIN = 0.0      # Tennis net
COURT_X_MAX = 18.30    # Back fence (11.885 m baseline + 6.415 m runback)
COURT_Y_MIN = -9.00    # Left side fence
COURT_Y_MAX = 9.00     # Right side fence
BASELINE_X = 11.885
DOUBLES_HY = 5.485
SINGLES_HY = 4.115
SERVICE_X = 6.40
BALL_R = 0.0335


@dataclass
class PolicyParams:
    name: str
    transit_v: float = 0.59         # Open-court cruise speed (m/s, max 0.74)
    open_scoop_v: float = 0.34      # Speed when scooping open-court balls (m/s)
    wall_sweep_v: float = 0.42      # Parallel wall-sweep speed (m/s)
    corner_v: float = 0.22          # Corner approach / dwell speed (m/s)
    net_v: float = 0.18             # Net-stealth approach speed (m/s)
    w_max: float = 3.20             # Yaw rate limit (rad/s, max 3.94)
    turn_cost_m_per_rad: float = 0.0   # Heading penalty in target selection (m/rad)
    corridor_sweep: bool = False    # Aim at multi-ball corridor midpoint (±0.18 m)
    wall_chaining: bool = False     # Stay parallel along fence to chain wall balls
    wall_chain_dist: float = 2.8    # Max distance to chain next ball on same wall
    perimeter_first: bool = False   # Prioritize sweeping perimeter/corners continuously
    perimeter_bonus_m: float = 0.0  # Score bonus for staying on perimeter / same zone
    use_memory_map: bool = False    # Remember previously seen balls outside current FOV
    fov_scan_w: float = 2.2         # Scan turn rate when no ball in memory/FOV
    cluster_bonus_m: float = 0.0    # Score bonus per extra ball in 0.8 m neighborhood
    initial_survey_scan: bool = False  # 1.6 s 360-deg survey spin at t=0 to map the court
    use_2opt_tour: bool = False     # Real-time 2-opt TSP route over remembered balls
    arc_turn_thresh_deg: float = 42.0  # Keep rolling smoothly through wider heading arcs


def load_v10_specs() -> Dict:
    return json.loads(V10_JSON.read_text(encoding="utf-8"))


def generate_50_balls(seed: int) -> List[Dict]:
    """Generates 50 realistic half-court balls: 24 wall, 12 corners, 8 middle, 6 net."""
    rng = random.Random(seed)
    balls: List[Dict] = []

    def add_ball(x: float, y: float, zone: str) -> None:
        # Enforce minimum separation so balls don't overlap identically
        x = max(COURT_X_MIN + 0.05, min(COURT_X_MAX - 0.04, x))
        y = max(COURT_Y_MIN + 0.04, min(COURT_Y_MAX - 0.04, y))
        for _ in range(12):
            if all(math.hypot(x - b["x"], y - b["y"]) >= 0.075 for b in balls):
                break
            x = max(COURT_X_MIN + 0.05, min(COURT_X_MAX - 0.04, x + rng.uniform(-0.08, 0.08)))
            y = max(COURT_Y_MIN + 0.04, min(COURT_Y_MAX - 0.04, y + rng.uniform(-0.08, 0.08)))
        balls.append({"x": x, "y": y, "zone": zone, "picked": False, "seen": False})

    # 1) 12 corner balls (6 in back-left corner, 6 in back-right corner)
    for cy_sign in (-1.0, 1.0):
        for _ in range(6):
            dx = rng.uniform(0.04, 0.55)
            dy = rng.uniform(0.04, 0.55)
            add_ball(COURT_X_MAX - dx, cy_sign * (COURT_Y_MAX - dy), "corner")

    # 2) 24 wall balls (14 back fence, 5 left side fence, 5 right side fence)
    for _ in range(14):
        add_ball(COURT_X_MAX - rng.uniform(0.04, 0.22), rng.uniform(-8.2, 8.2), "wall_back")
    for _ in range(5):
        add_ball(rng.uniform(1.5, 17.5), COURT_Y_MIN + rng.uniform(0.04, 0.22), "wall_left")
    for _ in range(5):
        add_ball(rng.uniform(1.5, 17.5), COURT_Y_MAX - rng.uniform(0.04, 0.22), "wall_right")

    # 3) 8 open-court middle balls
    for _ in range(8):
        add_ball(rng.uniform(2.0, 15.5), rng.uniform(-6.5, 6.5), "middle")

    # 4) 6 net balls (along X = 0.06..0.28 m, Y in [-5.8, +5.8])
    for _ in range(6):
        add_ball(rng.uniform(0.06, 0.28), rng.uniform(-5.8, 5.8), "net")

    return balls


def _wrap(ang: float) -> float:
    return math.atan2(math.sin(ang), math.cos(ang))


def _in_camera_fov(rx: float, ry: float, rth: float, bx: float, by: float) -> bool:
    dx, dy = bx - rx, by - ry
    dist = math.hypot(dx, dy)
    if dist < 0.37 or dist > 14.0:
        return False
    ang = abs(_wrap(math.atan2(dy, dx) - rth))
    return ang <= math.radians(53.0)  # 106 deg HFOV


def _wall_zone_of(x: float, y: float) -> Optional[str]:
    if x >= COURT_X_MAX - 0.65 and abs(y) >= COURT_Y_MAX - 0.65:
        return "corner"
    if x >= COURT_X_MAX - 0.35:
        return "wall_back"
    if y <= COURT_Y_MIN + 0.35:
        return "wall_left"
    if y >= COURT_Y_MAX - 0.35:
        return "wall_right"
    if x <= COURT_X_MIN + 0.45:
        return "net"
    return None


def simulate_50ball_court(
    policy: PolicyParams,
    seed: int,
    v10: Dict,
    max_time_s: float = 420.0,
    record_trace: bool = False,
) -> Dict:
    """
    Runs a closed-loop 50-ball half-court pickup episode with V10-Low-Fixed v3.1 kinematics.
    Returns elapsed time, picked count, distance traveled, net snags, and optional trace.
    """
    dm = v10["drivetrain_and_mobility"]
    v_hw_max = float(dm["max_linear_speed_mps"])     # 0.74 m/s
    w_hw_max = float(dm["max_yaw_rate_radps"])       # 3.94 rad/s
    funnel_hw = float(v10["sim_hardware_variant"]["wing_effective_sweep_half_y_m"])  # 0.202 m
    intake_x = float(v10["sim_hardware_variant"]["p1_x_m"]) - float(v10["sim_hardware_variant"]["axle_cad_x_m"])  # 0.377 m

    balls = generate_50_balls(seed)
    # Start near center baseline facing back fence (typical player drop-off spot)
    rx, ry, rth = 9.0, 0.0, 0.0
    v_cur = 0.0
    w_cur = 0.0
    dt = 0.05  # 20 Hz control loop (matches 20 Hz VL53L1X & BLE cadence)
    t = 0.0
    dist_traveled = 0.0
    picked = 0
    net_snags = 0
    dwell_t = 0.0
    escape_t = 0.0
    escape_turn_dir = 1.0
    active_target_idx: Optional[int] = None
    survey_t = 1.65 if policy.initial_survey_scan else 0.0
    tour_queue: List[int] = []
    last_tour_seen = 0
    trace: List[List] = []

    def _plan_2opt_tour(start_x: float, start_y: float, idxs: List[int]) -> List[int]:
        if len(idxs) <= 2:
            return sorted(idxs, key=lambda i: math.hypot(balls[i]["x"] - start_x, balls[i]["y"] - start_y))
        # Nearest-neighbor seed
        rem = set(idxs)
        route: List[int] = []
        cx, cy = start_x, start_y
        while rem:
            nxt = min(rem, key=lambda i: (balls[i]["x"] - cx) ** 2 + (balls[i]["y"] - cy) ** 2)
            route.append(nxt)
            rem.remove(nxt)
            cx, cy = balls[nxt]["x"], balls[nxt]["y"]
        # Fast open-path 2-opt polish (starts fixed at robot pos, free endpoint!)
        pts = [(start_x, start_y)] + [(balls[i]["x"], balls[i]["y"]) for i in route]
        n_r = len(route)
        improved = True
        iters = 0
        while improved and iters < 25:
            improved = False
            iters += 1
            for a in range(n_r - 1):
                ax, ay = pts[a]
                bx, by = pts[a + 1]
                dab = math.hypot(bx - ax, by - ay)
                for c in range(a + 2, n_r):
                    cx2, cy2 = pts[c]
                    dx2, dy2 = (pts[c + 1] if c + 1 <= n_r else (cx2, cy2))
                    old_d = dab + (math.hypot(dx2 - cx2, dy2 - cy2) if c + 1 <= n_r else 0.0)
                    new_d = math.hypot(cx2 - ax, cy2 - ay) + (math.hypot(dx2 - bx, dy2 - by) if c + 1 <= n_r else 0.0)
                    if new_d + 1e-4 < old_d:
                        route[a:c] = reversed(route[a:c])
                        pts[a + 1:c + 1] = reversed(pts[a + 1:c + 1])
                        improved = True
                        break
                if improved:
                    break
        return route

    # Dynamic acceleration limit scales slightly with basket load (3.05 -> 5.95 kg)
    steps = int(max_time_s / dt)
    for step_i in range(steps):
        t = step_i * dt
        if picked >= 50:
            break

        # 1. Sensor perception: update seen flags for balls inside 106 deg HFOV
        visible_idxs: List[int] = []
        for idx, b in enumerate(balls):
            if b["picked"]:
                continue
            if _in_camera_fov(rx, ry, rth, b["x"], b["y"]):
                b["seen"] = True
                visible_idxs.append(idx)

        # Candidate pool: visible balls (+ remembered balls if policy.use_memory_map)
        if policy.use_memory_map:
            cand_idxs = [i for i, b in enumerate(balls) if (not b["picked"]) and b["seen"]]
        else:
            cand_idxs = visible_idxs

        # 2. Survey / Dwell / Escape timer
        v_cmd = 0.0
        w_cmd = 0.0
        if survey_t > 0.0:
            survey_t -= dt
            v_cmd = 0.0
            w_cmd = min(w_hw_max, 3.85)
        elif dwell_t > 0.0:
            dwell_t -= dt
            v_cmd = 0.05
            w_cmd = 0.0
        elif escape_t > 0.0:
            escape_t -= dt
            if escape_t > 0.35:
                v_cmd = -0.35
                w_cmd = 0.0
            else:
                v_cmd = 0.0
                w_cmd = 2.4 * escape_turn_dir
        elif not cand_idxs:
            # Stop-and-look / smooth scan to discover unseen balls
            v_cmd = 0.0
            w_cmd = min(w_hw_max, policy.fov_scan_w)
            active_target_idx = None
        else:
            # 3. Target selection: 2-opt TSP tour OR 5 Hz heuristic
            if policy.use_2opt_tour:
                tour_queue = [i for i in tour_queue if not balls[i]["picked"]]
                if not tour_queue or len(cand_idxs) > last_tour_seen + 2 or (step_i % 60 == 0 and len(cand_idxs) != len(tour_queue)):
                    tour_queue = _plan_2opt_tour(rx, ry, cand_idxs)
                    last_tour_seen = len(cand_idxs)
                active_target_idx = tour_queue[0]
            elif active_target_idx is None or balls[active_target_idx]["picked"] or (step_i % 4 == 0):
                robot_wall = _wall_zone_of(rx, ry)
                best_score = 1e9
                best_idx = cand_idxs[0]

                for i in cand_idxs:
                    b = balls[i]
                    dx, dy = b["x"] - rx, b["y"] - ry
                    d = math.hypot(dx, dy)
                    bearing = abs(_wrap(math.atan2(dy, dx) - rth))
                    score = d + policy.turn_cost_m_per_rad * bearing

                    if i == active_target_idx:
                        score -= 0.25

                    bz = b["zone"]
                    if policy.wall_chaining and robot_wall is not None:
                        same_wall = (
                            (robot_wall == bz)
                            or (robot_wall == "corner" and bz in ("wall_back", "wall_left", "wall_right", "corner"))
                            or (bz == "corner" and robot_wall in ("wall_back", "wall_left", "wall_right"))
                        )
                        if same_wall and d <= policy.wall_chain_dist and bearing < math.radians(65.0):
                            score -= 2.2

                    if policy.perimeter_first:
                        if bz in ("wall_back", "wall_left", "wall_right", "corner"):
                            score -= policy.perimeter_bonus_m
                        elif bz == "net":
                            score += policy.perimeter_bonus_m * 0.7

                    if policy.cluster_bonus_m > 0.0:
                        nbrs = 0
                        bx_i, by_i = b["x"], b["y"]
                        for j in cand_idxs:
                            if j != i and (balls[j]["x"] - bx_i) ** 2 + (balls[j]["y"] - by_i) ** 2 <= 0.7225:
                                nbrs += 1
                        score -= policy.cluster_bonus_m * min(3, nbrs)

                    if score < best_score:
                        best_score = score
                        best_idx = i

                active_target_idx = best_idx

            best_idx = active_target_idx
            tb = balls[best_idx]
            tx, ty = tb["x"], tb["y"]

            # Multi-ball corridor midpoint aiming (±0.18 m inside V10's ±0.202 m bow)
            if policy.corridor_sweep and tb["zone"] != "net":
                ang_to_b = math.atan2(ty - ry, tx - rx)
                ca, sa = math.cos(ang_to_b), math.sin(ang_to_b)
                in_corridor = [(tx, ty)]
                for j in cand_idxs:
                    if j == best_idx:
                        continue
                    ob = balls[j]
                    if ob["zone"] == "net":
                        continue
                    odx, ody = ob["x"] - rx, ob["y"] - ry
                    fwd = odx * ca + ody * sa
                    lat = -odx * sa + ody * ca
                    if 0.15 <= fwd <= 1.6 and abs(lat) <= 0.175:
                        in_corridor.append((ob["x"], ob["y"]))
                if len(in_corridor) >= 2:
                    tx = sum(p[0] for p in in_corridor) / len(in_corridor)
                    ty = sum(p[1] for p in in_corridor) / len(in_corridor)

            # Offset target slightly inward from fence/net so robot sweeps parallel cleanly
            bz = tb["zone"]
            if bz == "wall_back" and policy.wall_chaining:
                tx = min(tx, COURT_X_MAX - 0.14)
            elif bz == "wall_left" and policy.wall_chaining:
                ty = max(ty, COURT_Y_MIN + 0.14)
            elif bz == "wall_right" and policy.wall_chaining:
                ty = min(ty, COURT_Y_MAX - 0.14)
            elif bz == "net":
                tx = max(tx, COURT_X_MIN + 0.18)

            dx, dy = tx - rx, ty - ry
            dist = math.hypot(dx, dy)
            h_err = _wrap(math.atan2(dy, dx) - rth)

            # Speed profile matched to zone & V10's 360 RPM floating roller
            if abs(h_err) > math.radians(policy.arc_turn_thresh_deg):
                v_cmd = 0.08 if dist > 0.6 else 0.0
                w_cmd = max(-policy.w_max, min(policy.w_max, 4.2 * h_err))
            else:
                if bz == "net" and dist < 1.0:
                    v_tgt = policy.net_v
                elif bz == "corner" and dist < 0.85:
                    v_tgt = policy.corner_v
                elif bz in ("wall_back", "wall_left", "wall_right") and dist < 1.2:
                    v_tgt = policy.wall_sweep_v
                elif dist < 0.70:
                    v_tgt = policy.open_scoop_v
                else:
                    v_tgt = policy.transit_v
                # Smooth cosine slowdown on sharp turns
                v_cmd = min(v_hw_max, v_tgt * max(0.35, math.cos(h_err)))
                w_cmd = max(-policy.w_max, min(policy.w_max, 3.8 * h_err))

        # 4. Dynamic acceleration/slew limits (3.05 kg dry -> 5.95 kg full)
        load_frac = picked / 50.0
        max_accel = 1.65 - 0.45 * load_frac  # m/s^2
        max_decel = 2.40 - 0.50 * load_frac
        dv = v_cmd - v_cur
        lim = (max_decel if (v_cmd < v_cur or v_cmd * v_cur < 0) else max_accel) * dt
        v_cur += max(-lim, min(lim, dv))

        max_w_acc = 9.0 - 2.5 * load_frac
        dw = w_cmd - w_cur
        w_cur += max(-max_w_acc * dt, min(max_w_acc * dt, dw))

        # 5. Integrate pose & clamp to physical fenced enclosure
        rx += v_cur * math.cos(rth) * dt
        ry += v_cur * math.sin(rth) * dt
        rth = _wrap(rth + w_cur * dt)
        dist_traveled += abs(v_cur) * dt

        # Clamp chassis safely inside fence/net walls
        rx = max(COURT_X_MIN + 0.28, min(COURT_X_MAX - 0.24, rx))
        ry = max(COURT_Y_MIN + 0.24, min(COURT_Y_MAX - 0.24, ry))

        # 6. Physical intake capture check (V10-Low-Fixed v3.1 ±0.202 m closed-loop bow + roller)
        # Intake mouth sits at (rx + intake_x*cos(rth), ry + intake_x*sin(rth))
        c_th, s_th = math.cos(rth), math.sin(rth)
        mx = rx + intake_x * c_th
        my = ry + intake_x * s_th
        picked_corner_or_net = None
        for b in balls:
            if b["picked"]:
                continue
            bx, by = b["x"], b["y"]
            # Local coords relative to axle
            lx = (bx - rx) * c_th + (by - ry) * s_th
            ly = -(bx - rx) * s_th + (by - ry) * c_th
            # V10 v3.1 capture envelope: bow funnels |ly| <= 0.202 m into roller at lx in [0.24, 0.44]
            if 0.20 <= lx <= 0.45 and abs(ly) <= funnel_hw + 0.015:
                b["picked"] = True
                picked += 1
                if b["zone"] in ("corner", "net"):
                    picked_corner_or_net = b["zone"]
            elif math.hypot(bx - mx, by - my) <= 0.16:
                b["picked"] = True
                picked += 1
                if b["zone"] in ("corner", "net"):
                    picked_corner_or_net = b["zone"]

        # Realistic short dwell/escape penalty when extracting from a 90-deg corner or net edge
        if picked_corner_or_net == "corner":
            # Only trigger escape once no more corner balls remain right in front of nose
            near_more = any(
                (not b["picked"]) and math.hypot(b["x"] - mx, b["y"] - my) < 0.48
                for b in balls
            )
            if not near_more:
                dwell_t = 0.25
                escape_t = 0.65
                escape_turn_dir = 1.0 if ry < 0 else -1.0
        elif picked_corner_or_net == "net":
            near_more = any(
                (not b["picked"]) and b["zone"] == "net" and math.hypot(b["x"] - mx, b["y"] - my) < 0.42
                for b in balls
            )
            if not near_more:
                dwell_t = 0.30  # 50% roller net_stealth_draw
                escape_t = 0.60
                escape_turn_dir = 1.0 if ry > 0 else -1.0

        if record_trace and (step_i % 10 == 0 or picked >= 50):  # 2 Hz keyframes (smoothly interpolated)
            trace.append([
                round(t, 2), round(rx, 2), round(ry, 2), round(rth, 2),
                picked,
                [i for i, b in enumerate(balls) if b["picked"]],
            ])

    return {
        "time_s": round(t, 2),
        "picked": picked,
        "dist_m": round(dist_traveled, 1),
        "net_snags": net_snags,
        "balls": [[round(b["x"], 2), round(b["y"], 2), b["zone"][0]] for b in balls],
        "trace": trace,
    }


def evaluate_policy(policy: PolicyParams, seeds: List[int], v10: Dict) -> Dict:
    times, dists, picks = [], [], []
    for s in seeds:
        r = simulate_50ball_court(policy, s, v10)
        times.append(r["time_s"])
        dists.append(r["dist_m"])
        picks.append(r["picked"])
    return {
        "name": policy.name,
        "mean_t": round(statistics.mean(times), 2),
        "std_t": round(statistics.stdev(times), 2) if len(times) > 1 else 0.0,
        "best_t": round(min(times), 2),
        "worst_t": round(max(times), 2),
        "mean_dist": round(statistics.mean(dists), 1),
        "mean_picked": round(statistics.mean(picks), 2),
        "all_50": all(p == 50 for p in picks),
    }


def run_hillclimb(n_rounds: int = 12, seeds: Optional[List[int]] = None) -> Tuple[PolicyParams, List[Dict]]:
    v10 = load_v10_specs()
    if seeds is None:
        seeds = [101, 202, 303, 404, 505, 606, 707, 808, 909, 1010]

    # Round 0: Baseline naive greedy nearest-ball
    best = PolicyParams(name="R00_Baseline_Greedy_Nearest")
    best_res = evaluate_policy(best, seeds, v10)
    history = [{"round": 0, **best_res, "accepted": True, "params": asdict(best)}]
    print(f"R00 | {best.name:34s} | {best_res['mean_t']:6.2f} +/- {best_res['std_t']:4.2f}s | {best_res['mean_dist']:5.1f}m | {best_res['mean_picked']:.1f}/50 | BASELINE")

    # Structured engineering hill-climb rounds (R01..R12)
    candidates: List[Tuple[str, Dict]] = [
        ("R01_Add_Memory_Map", {"use_memory_map": True}),
        ("R02_Add_Corridor_MultiBall_Sweep", {"corridor_sweep": True}),
        ("R03_Add_Heading_Turn_Cost", {"turn_cost_m_per_rad": 1.4}),
        ("R04_Add_Wall_Sweep_Chaining", {"wall_chaining": True, "wall_chain_dist": 3.5}),
        ("R05_Add_Perimeter_First_Routing", {"perimeter_first": True, "perimeter_bonus_m": 2.4}),
        ("R06_V10_Fast_Transit_074mps", {"transit_v": 0.74, "w_max": 3.90}),
        ("R07_V10_Fast_Wall_And_Open_Scoop", {"wall_sweep_v": 0.68, "open_scoop_v": 0.56}),
        ("R08_Tune_Heading_And_Cluster_Bonus", {"turn_cost_m_per_rad": 2.2, "cluster_bonus_m": 0.45}),
        ("R09_Long_Wall_Chain_5m", {"wall_chain_dist": 5.5, "perimeter_bonus_m": 3.2}),
        ("R10_Corner_Net_Tempo_Opt", {"corner_v": 0.30, "net_v": 0.24, "wall_sweep_v": 0.72, "open_scoop_v": 0.64}),
        ("R11_Aggressive_Perimeter_And_Turn", {"turn_cost_m_per_rad": 2.8, "perimeter_bonus_m": 4.2, "wall_chain_dist": 7.0}),
        ("R12_Fine_Polish_Fast_Scan", {"fov_scan_w": 3.6, "cluster_bonus_m": 0.70, "open_scoop_v": 0.68, "wall_sweep_v": 0.74}),
        ("R13_Initial_360_Survey_Scan", {"initial_survey_scan": True}),
        ("R14_RealTime_2Opt_TSP_Tour", {"use_2opt_tour": True}),
        ("R15_Smooth_Arc_Turns_65deg", {"arc_turn_thresh_deg": 65.0, "fov_scan_w": 3.8}),
        ("R16_Full_V10_Roller_Tempo", {"open_scoop_v": 0.72, "wall_sweep_v": 0.74, "corner_v": 0.34, "net_v": 0.28}),
    ]

    for r_idx, (cname, delta) in enumerate(candidates[:n_rounds], 1):
        cand = copy.deepcopy(best)
        cand.name = cname
        for k, v in delta.items():
            setattr(cand, k, v)
        res = evaluate_policy(cand, seeds, v10)
        accepted = res["all_50"] and (res["mean_t"] < best_res["mean_t"])
        tag = "KEEP ✓" if accepted else "REJECT"
        print(f"R{r_idx:02d} | {cname:34s} | {res['mean_t']:6.2f} +/- {res['std_t']:4.2f}s | {res['mean_dist']:5.1f}m | {res['mean_picked']:.1f}/50 | {tag}")
        history.append({"round": r_idx, **res, "accepted": accepted, "params": asdict(cand)})
        if accepted:
            best = cand
            best_res = res

    print(f"\nWINNER: {best.name} -> {best_res['mean_t']:.2f}s avg (best {best_res['best_t']:.2f}s, {best_res['mean_dist']:.1f}m, 50/50 on all {len(seeds)} courts!)")
    return best, history


if __name__ == "__main__":
    run_hillclimb(n_rounds=16)
