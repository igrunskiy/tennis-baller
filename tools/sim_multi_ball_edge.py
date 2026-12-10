#!/usr/bin/env python3
"""
TennisBot V8.6-R — Multi-Ball Fence & 90° Corner Multi-Pass Approach-Angle Simulator.

Extends single-ball contact mechanics with:
  1. True Ball-to-Ball Elastic Collisions (Ø67 mm spheres, restitution e = 0.55) so sweeping
     a cluster scatters/pushes neighboring balls realistically along the fence or corner!
  2. Double-Ball Throat Bridging Audit: flags if 2 balls simultaneously reach the 86 mm P1
     throat side-by-side (verifies V8.6-R's +22 mm asymmetric singulator lead!).
  3. Full Multi-Pass Autonomous Clearing Loop (up to 32 s per run): after each pickup or
     bumper escape, the robot reverses, pivots, re-acquires remaining balls, and clears the
     entire 3-to-4-ball cluster!
  4. Sweeps 5 cluster geometries × 5 approach angles (0°..85° / 15°..75°):
     - A: 4-Ball Fence Line-Up (0°, 25°, 45°, 65°, 85°)
     - B: 3-Ball Tight Fence Triangle (0°, 25°, 45°, 65°, 80°)
     - C: 4-Ball 90° Corner Pile (15°, 30°, 45°, 60°, 75°)
     - D: 3-Ball 90° Corner + Ø73 mm Steel Post (20°, 35°, 45°, 55°, 70°)
     - E: 3-Ball Loose 40 mm Bottom-Gap Fence Cluster (0°, 25°, 45°, 65°) — BumperOnly vs 2xVL53L1X

Run:
  python3 tools/sim_multi_ball_edge.py
"""

from __future__ import annotations

import math
from dataclasses import dataclass
from typing import List, Optional, Tuple

from sim_edge_physics import (
    AXLE_CAD_X,
    BALL_R,
    BOT_IZ,
    BOT_MASS,
    V8_6_R_LOCKED,
    HardwareVariant,
    _closest_point_on_seg,
    _local_to_world,
    _world_to_local,
)
from sim_fence_corner_physics import _circle_push_out, _ray_cast_vl53l1x


@dataclass
class MultiBallResult:
    cluster: str
    angle_deg: float
    tof_enabled: bool
    picked: int
    total: int
    pushed_under: int
    passes: int
    time_sec: float
    throat_bridges: int
    max_impact_mps: float
    escaped_jams: int
    notes: str


def _spawn_cluster(cluster: str) -> Tuple[List[List[float]], bool, bool, List[Tuple[float, float, float]]]:
    """Returns (balls [x,y,vx,vy,picked,under], has_y_fence, bottom_gap, posts)."""
    r = BALL_R
    if cluster == "fence_line4":
        # 4 balls lined up along chain-link fence x = 0 (spaced 11–14 cm apart)
        balls = [
            [-r, -0.22, 0.0, 0.0, 0.0, 0.0],
            [-r, -0.09, 0.0, 0.0, 0.0, 0.0],
            [-r,  0.05, 0.0, 0.0, 0.0, 0.0],
            [-r,  0.19, 0.0, 0.0, 0.0, 0.0],
        ]
        return balls, False, False, []
    if cluster == "fence_tri3":
        # 3 touching balls wedged in a tight triangle right against chain-link fence
        balls = [
            [-r, -r * 1.05, 0.0, 0.0, 0.0, 0.0],
            [-r,  r * 1.05, 0.0, 0.0, 0.0, 0.0],
            [-r - r * 1.82, 0.0, 0.0, 0.0, 0.0, 0.0],
        ]
        return balls, False, False, []
    if cluster == "corner_pile4":
        # 4 balls piled into a 90° fence corner (apex + 2 wall flankers + 1 front ball)
        balls = [
            [-r, -r, 0.0, 0.0, 0.0, 0.0],
            [-r - 0.072, -r, 0.0, 0.0, 0.0, 0.0],
            [-r, -r - 0.072, 0.0, 0.0, 0.0, 0.0],
            [-r - 0.068, -r - 0.068, 0.0, 0.0, 0.0, 0.0],
        ]
        return balls, True, False, []
    if cluster == "corner_post3":
        # 3 balls wedged around a Ø73 mm (2-7/8") steel corner post in a 90° corner
        posts = [(-0.0365, -0.0365, 0.0365)]
        balls = [
            [-0.073 - r - 0.004, -r, 0.0, 0.0, 0.0, 0.0],
            [-r, -0.073 - r - 0.004, 0.0, 0.0, 0.0, 0.0],
            [-0.088, -0.088, 0.0, 0.0, 0.0, 0.0],
        ]
        return balls, True, False, posts
    if cluster == "fence_gap3":
        # 3 balls sitting along a loose 40 mm bottom-gap chain-link fence
        balls = [
            [-r + 0.009, -0.14, 0.0, 0.0, 0.0, 0.0],
            [-r + 0.009,  0.00, 0.0, 0.0, 0.0, 0.0],
            [-r + 0.009,  0.14, 0.0, 0.0, 0.0, 0.0],
        ]
        return balls, False, True, []
    if cluster == "open_scoop4":
        # 4 balls in open court arranged as two 16-18 cm side-by-side pairs fitting inside the 324 mm scoop!
        balls = [
            [-0.85, -0.085, 0.0, 0.0, 0.0, 0.0],
            [-0.78,  0.085, 0.0, 0.0, 0.0, 0.0],
            [-0.42, -0.075, 0.0, 0.0, 0.0, 0.0],
            [-0.36,  0.090, 0.0, 0.0, 0.0, 0.0],
        ]
        return balls, False, False, []
    raise ValueError(f"Unknown cluster: {cluster}")


def _select_sweep_corridor(
    rx: float,
    ry: float,
    rth: float,
    remaining: List[List[float]],
    scoop_half_w: float = 0.145,
) -> Tuple[float, float, float, int, List[float]]:
    """
    Mirrors BallChaseFsm.selectSweepTarget(): finds the highest-yield ball cluster fitting inside
    2 * scoop_half_w (290 mm safely inside V8.6-R's 324 mm bow / 410 mm wiper) and returns
    (aim_blx, aim_bly, aim_bearing, cluster_count, lead_ball).
    """
    local = []
    for b in remaining:
        lx, ly = _world_to_local(rx, ry, rth, b[0], b[1])
        d = math.hypot(b[0] - rx, b[1] - ry)
        local.append((d, lx, ly, b))
    local.sort(key=lambda item: item[0])
    nearest_d = local[0][0]
    max_w = scoop_half_w * 2.0

    best_cluster = [local[0]]
    best_score = -1e9
    best_min_y = local[0][2]
    best_max_y = local[0][2]
    best_min_x = local[0][1]
    best_max_x = local[0][1]

    for anchor_d, ax, _, _ in local:
        if anchor_d > nearest_d + 0.85:
            continue
        band = [it for it in local if (ax - 0.15) <= it[1] <= (ax + 1.15)]
        band.sort(key=lambda it: it[2])
        for i in range(len(band)):
            left_y = band[i][2]
            cl = [it for it in band[i:] if it[2] <= left_y + max_w + 1e-6]
            min_x = min(it[1] for it in cl)
            max_x = max(it[1] for it in cl)
            span_y = cl[-1][2] - cl[0][2]
            score = len(cl) * 1.45 - min_x * 0.65 - span_y * 0.15
            if score > best_score:
                best_score = score
                best_cluster = cl
                best_min_y = cl[0][2]
                best_max_y = cl[-1][2]
                best_min_x = min_x
                best_max_x = max_x

    aim_y = 0.5 * (best_min_y + best_max_y)
    aim_x = (0.65 * best_min_x + 0.35 * best_max_x) if len(best_cluster) >= 2 else best_min_x
    lead_ball = min(best_cluster, key=lambda it: it[1])[3]
    aim_bearing = math.atan2(aim_y, max(0.18, aim_x))
    return aim_x, aim_y, aim_bearing, len(best_cluster), lead_ball


def run_multi_ball_trial(
    cluster: str,
    angle_deg: float,
    tof_enabled: bool = True,
    sweep_priority: bool = True,
    rigid_sweepers: bool = True,
    hw: HardwareVariant = V8_6_R_LOCKED,
    max_t: float = 28.0,
) -> MultiBallResult:
    dt = 0.005
    ox = AXLE_CAD_X
    rigid_pts = list(hw.rigid_points_axle())
    wings = hw.wing_segments_axle()
    flap_tip_x = hw.flap_tip_x_at_z(BALL_R + 0.012)
    bow_apexes_axle = [
        (hw.wing_left_tip[0] - ox, hw.wing_left_tip[1], "L"),
        (hw.wing_right_tip[0] - ox, hw.wing_right_tip[1], "R"),
    ]
    if rigid_sweepers:
        # Non-bending sweeper wings: both bow apexes AND outer tips (if present) are rigid
        # and physically block/deflect the entire robot on fence, corner, or post contact!
        rigid_pts.extend([
            (hw.wing_left_tip[0] - ox, hw.wing_left_tip[1], "rigid_bow_L"),
            (hw.wing_right_tip[0] - ox, hw.wing_right_tip[1], "rigid_bow_R"),
        ])
        if hw.edge_wiper_extension > 0:
            rigid_pts.extend([
                (hw.wing_left_tip[0] - 0.040 - ox, hw.wing_left_tip[1] + hw.edge_wiper_extension, "rigid_tip_L"),
                (hw.wing_right_tip[0] - 0.040 - ox, hw.wing_right_tip[1] - hw.edge_wiper_extension, "rigid_tip_R"),
            ])
    tof_mounts_axle = [
        (0.240 - ox, 0.052, math.radians(6.0)),
        (0.240 - ox, -0.052, math.radians(-6.0)),
    ]

    balls, has_y_fence, bottom_gap, posts = _spawn_cluster(cluster)
    cx0 = sum(b[0] for b in balls) / len(balls)
    cy0 = sum(b[1] for b in balls) / len(balls)
    ang = math.radians(angle_deg)
    rx = min(-0.26, cx0 - 0.95 * math.cos(ang))
    ry = cy0 - 0.95 * math.sin(ang)
    if has_y_fence:
        ry = min(-0.26, ry)
    rth = math.atan2(cy0 - ry, cx0 - rx)

    rvx, rvy, romega = 0.0, 0.0, 0.0
    phase = "chase"
    phase_t = 0.0
    avoid_dir = -1.0
    kw11_l_seen = False
    kw11_r_seen = False
    both_hit = False
    turn_retries = 0
    passes = 1
    throat_bridges = 0
    bridge_cooldown = 0.0
    max_impact_mps = 0.0
    in_contact = False
    escaped_jams = 0
    dwell_ball_start = 0
    need_stepout = False
    parallel_sweeping = False
    zero_gain_passes = 0
    notes: List[str] = []

    for step in range(int(max_t / dt)):
        t = step * dt
        if bridge_cooldown > 0:
            bridge_cooldown -= dt

        remaining = [b for b in balls if b[4] == 0.0 and b[5] == 0.0]
        if not remaining:
            return MultiBallResult(
                cluster=cluster,
                angle_deg=angle_deg,
                tof_enabled=tof_enabled,
                picked=int(sum(1 for b in balls if b[4] > 0)),
                total=len(balls),
                pushed_under=int(sum(1 for b in balls if b[5] > 0)),
                passes=passes,
                time_sec=round(t, 2),
                throat_bridges=throat_bridges,
                max_impact_mps=round(max_impact_mps, 2),
                escaped_jams=escaped_jams,
                notes=", ".join(sorted(set(notes))) or "all_cleared",
            )

        # 2× VL53L1X ToF (±6°, 15° ROI)
        tof_l = tof_r = None
        if tof_enabled:
            sx_l, sy_l = _local_to_world(rx, ry, rth, tof_mounts_axle[0][0], tof_mounts_axle[0][1])
            tof_l = _ray_cast_vl53l1x(sx_l, sy_l, rth + tof_mounts_axle[0][2], 0.0, has_y_fence, posts)
            sx_r, sy_r = _local_to_world(rx, ry, rth, tof_mounts_axle[1][0], tof_mounts_axle[1][1])
            tof_r = _ray_cast_vl53l1x(sx_r, sy_r, rth + tof_mounts_axle[1][2], 0.0, has_y_fence, posts)
        tof_min = min(tof_l, tof_r) if (tof_l is not None and tof_r is not None) else (tof_l if tof_l is not None else tof_r)

        # Target aiming: Sweep-Prioritized Corridor Midpoint (default), falling back to single-ball
        # after a zero-gain bump so a Ø73 mm steel corner post between 2 balls never traps the midpoint!
        if sweep_priority and zero_gain_passes == 0:
            blx, bly, b_bearing, sweep_cnt, target_b = _select_sweep_corridor(rx, ry, rth, remaining)
            if sweep_cnt >= 2:
                notes.append(f"sweep_corridor_{sweep_cnt}b")
        else:
            target_b = min(
                remaining,
                key=lambda b: math.hypot(b[0] - rx, b[1] - ry)
                + 0.25 * abs(math.atan2(_world_to_local(rx, ry, rth, b[0], b[1])[1], max(0.05, _world_to_local(rx, ry, rth, b[0], b[1])[0]))),
            )
            blx, bly = _world_to_local(rx, ry, rth, target_b[0], target_b[1])
            b_bearing = math.atan2(bly, max(0.05, blx))
            sweep_cnt = 1

        # Parallel Wall-Sweep Priority: when 2+ remaining balls form a row along the fence AHEAD of the robot
        # (within 7.5 cm of x = 0, spanning >= 12 cm along Y, and ahead blx > 0.05), glide parallel at
        # rx = -0.210 m (tire 14 mm off fence, bow 48 mm clear so KW11 never interrupts!) while the
        # ±205 mm flexible TPU wiper peels EVERY ball along the fence into P1 in 1 continuous pass!
        fence_ahead = [
            b for b in remaining
            if b[0] > -0.075 and _world_to_local(rx, ry, rth, b[0], b[1])[0] > 0.05
        ]
        can_start_parallel = (
            len(fence_ahead) >= 2
            and (max(b[1] for b in fence_ahead) - min(b[1] for b in fence_ahead)) >= 0.12
        )
        can_hold_parallel = parallel_sweeping and len(fence_ahead) >= 1
        parallel_sweep_active = (
            sweep_priority
            and phase == "chase"
            and not has_y_fence
            and not bottom_gap
            and (can_start_parallel or can_hold_parallel)
            and abs(math.sin(rth)) >= 0.55
            and rx > -0.75
        )
        parallel_sweeping = parallel_sweep_active
        if parallel_sweep_active:
            dir_y = 1.0 if math.sin(rth) >= 0 else -1.0
            desired_th = (math.pi / 2.0) if dir_y > 0 else (-math.pi / 2.0)
            # Align-before-close for RIGID non-bending sweepers: stay wider while angled so the
            # rigid front bow doesn't clip the fence while turning, then glide at rx = -0.220 m
            # (15 mm fence clearance on ±205 mm rigid tip, still 18.5 mm behind -33.5 mm ball center!).
            x_target = (-0.220 - 0.35 * abs(math.cos(rth))) if rigid_sweepers else -0.214
            x_err = x_target - rx
            heading_err = math.atan2(math.sin(desired_th - rth), math.cos(desired_th - rth))
            b_bearing = heading_err - (dir_y * 2.4 * x_err)
            notes.append("parallel_wall_sweep_1pass")

        b_dist = math.hypot(target_b[0] - rx, target_b[1] - ry)

        # Belt policy (non-oracle!)
        belt_on = phase in ("chase", "dwell")
        if tof_enabled and tof_min is not None and tof_min <= 0.55 and phase == "chase" and not parallel_sweep_active:
            if blx > flap_tip_x - 0.008:
                belt_on = False

        # Control FSM with Proximity Approach Slowdown (matched to ~0.26 m/s belt flap speed!)
        v_cmd, w_cmd = 0.0, 0.0
        if phase == "chase":
            d_mouth = max(0.0, blx - 0.31)
            if parallel_sweep_active:
                v_cmd = 0.38
                w_cmd = max(-2.0, min(2.0, 3.0 * b_bearing))
            elif abs(b_bearing) > math.radians(38.0) and b_dist < 0.65:
                v_cmd = 0.0
                w_cmd = 2.0 if b_bearing > 0 else -2.0
            else:
                if tof_enabled and tof_min is not None and tof_min <= 0.55:
                    v_cmd = 0.24
                elif d_mouth <= 0.18:
                    v_cmd = 0.26
                elif d_mouth < 0.75:
                    v_cmd = 0.26 + ((d_mouth - 0.18) / 0.57) * (0.68 - 0.26)
                else:
                    v_cmd = 0.68
                w_cmd = max(-2.5, min(2.5, 3.4 * b_bearing))
        elif phase == "dwell":
            phase_t += dt
            creep_lim = 0.72 if tof_enabled else 0.55
            if phase_t < creep_lim:
                v_cmd = 0.26
                w_cmd = max(-1.2, min(1.2, 2.2 * b_bearing))
            else:
                v_cmd, w_cmd = 0.0, 0.0
            picked_now = int(sum(1 for b in balls if b[4] > 0))
            close_other = any(
                0.28 <= _world_to_local(rx, ry, rth, bb[0], bb[1])[0] <= 0.46
                and abs(_world_to_local(rx, ry, rth, bb[0], bb[1])[1]) <= 0.14
                for bb in remaining
            )
            if phase_t >= (creep_lim + 0.18) or (picked_now > dwell_ball_start and not close_other and phase_t >= 0.25):
                phase = "reverse"
                phase_t = 0.0
                if picked_now == dwell_ball_start:
                    # Failed angled fence or corner-post midpoint pass -> step out & switch to single-ball aim!
                    need_stepout = True
                    zero_gain_passes += 1
                    notes.append("stepout_perpendicular_reapproach")
                else:
                    need_stepout = False
                    zero_gain_passes = 0
        elif phase == "reverse":
            phase_t += dt
            v_cmd, w_cmd = -0.52, 0.0
            if phase_t >= (0.65 if need_stepout else 0.90):
                if need_stepout:
                    phase = "stepout_turn"
                else:
                    phase = "realign"
                phase_t = 0.0
                passes += 1
                kw11_l_seen = False
                kw11_r_seen = False
                both_hit = False
                turn_retries = 0
        elif phase == "stepout_turn":
            # Turn ~75° AWAY from the fence into open court
            phase_t += dt
            v_cmd, w_cmd = 0.0, 2.0 * avoid_dir
            if phase_t >= 0.65:
                phase = "stepout_fwd"
                phase_t = 0.0
        elif phase == "stepout_fwd":
            # Drive ~0.38 m out into open court so next approach to the fence ball is dead-perpendicular!
            phase_t += dt
            v_cmd, w_cmd = 0.58, 0.0
            if phase_t >= 0.65 or (tof_min is not None and tof_min < 0.35):
                need_stepout = False
                phase = "realign"
                phase_t = 0.0
        elif phase == "realign":
            phase_t += dt
            if abs(b_bearing) < math.radians(12.0) or phase_t > 1.6:
                phase = "chase"
                phase_t = 0.0
            else:
                v_cmd = 0.0
                w_cmd = max(-2.1, min(2.1, 3.0 * b_bearing))
        elif phase == "turn":
            phase_t += dt
            v_cmd = 0.0
            w_cmd = 1.85 * avoid_dir
            if phase_t >= 0.65:
                phase = "realign"
                phase_t = 0.0

        # Differential drive integration
        v_fwd = rvx * math.cos(rth) + rvy * math.sin(rth)
        fx_body = max(-26.0, min(26.0, (v_cmd - v_fwd) * 32.0))
        tau_z = max(-4.8, min(4.8, (w_cmd - romega) * 2.6))
        rvx += (fx_body * math.cos(rth) / BOT_MASS) * dt
        rvy += (fx_body * math.sin(rth) / BOT_MASS) * dt
        romega += (tau_z / BOT_IZ) * dt
        v_lat = -rvx * math.sin(rth) + rvy * math.cos(rth)
        lat_drag = max(-22.0, min(22.0, -v_lat * 28.0))
        rvx += (-lat_drag * math.sin(rth) / BOT_MASS) * dt
        rvy += (lat_drag * math.cos(rth) / BOT_MASS) * dt
        rx += rvx * dt
        ry += rvy * dt
        rth += romega * dt

        # Soft TPU bow & KW11-3Z
        hit_l = hit_r = False
        for blx_b, bly_b, side in bow_apexes_axle:
            bwx, bwy = _local_to_world(rx, ry, rth, blx_b, bly_b)
            defl = 0.0
            if bwx > 0.0:
                defl = max(defl, bwx)
                rvx += (-min(4.5, 55.0 * bwx) / BOT_MASS) * dt
            if has_y_fence and bwy > 0.0:
                defl = max(defl, bwy)
                rvy += (-min(4.5, 55.0 * bwy) / BOT_MASS) * dt
            for pcx, pcy, prad in posts:
                _, _, pp = _circle_push_out(bwx, bwy, pcx, pcy, prad)
                defl = max(defl, pp)
            if defl >= 0.018:
                if side == "L":
                    hit_l = True
                else:
                    hit_r = True

        # Rigid hull + (when rigid_sweepers=True) non-bending sweeper wing collisions
        wall_hit = False
        for lx, ly, tag in rigid_pts:
            wx, wy = _local_to_world(rx, ry, rth, lx, ly)
            is_sw = tag.startswith("rigid_")
            give = 0.002 if is_sw else 0.018
            if wx > 0.0:
                if wx > give:
                    rx -= (wx - give)
                    if rvx > 0:
                        rvx = -0.05 * rvx
                else:
                    rvx += (-70.0 * wx / BOT_MASS) * dt
                romega += ((wy - ry) * wx * 45.0)
                wall_hit = True
                if is_sw and tag.endswith("_L"):
                    hit_l = True
                elif is_sw and tag.endswith("_R"):
                    hit_r = True
            if has_y_fence and wy > 0.0:
                if wy > give:
                    ry -= (wy - give)
                    if rvy > 0:
                        rvy = -0.05 * rvy
                else:
                    rvy += (-70.0 * wy / BOT_MASS) * dt
                romega += (-(wx - rx) * wy * 45.0)
                wall_hit = True
                if is_sw and tag.endswith("_L"):
                    hit_l = True
                elif is_sw and tag.endswith("_R"):
                    hit_r = True
            for pcx, pcy, prad in posts:
                pdx, pdy, pp = _circle_push_out(wx, wy, pcx, pcy, prad)
                if pp > 0:
                    rx += pdx
                    ry += pdy
                    wall_hit = True
                    if is_sw and tag.endswith("_L"):
                        hit_l = True
                    elif is_sw and tag.endswith("_R"):
                        hit_r = True

        any_contact = wall_hit or hit_l or hit_r
        if any_contact and not in_contact:
            max_impact_mps = max(max_impact_mps, max(0.0, v_fwd))
        in_contact = any_contact
        if hit_l:
            kw11_l_seen = True
        if hit_r:
            kw11_r_seen = True
        if kw11_l_seen and kw11_r_seen:
            both_hit = True

        # Mid-turn self-unstick if bumper hits while realigning/turning
        if phase in ("realign", "turn") and (hit_l or hit_r or wall_hit):
            if turn_retries < 2:
                turn_retries += 1
                avoid_dir = -1.0 if hit_l else 1.0
                phase = "reverse"
                phase_t = 0.45  # extra ~0.47 s backup!
                notes.append("self_unstuck_realign")
            elif wall_hit:
                escaped_jams += 1

        # Trigger compliant-bow dwell when bumper clicks during chase
        if phase == "chase" and (hit_l or hit_r or wall_hit):
            if hit_l and not hit_r:
                avoid_dir = -1.0
            elif hit_r and not hit_l:
                avoid_dir = 1.0
            if (blx - 0.307) <= 0.45:
                phase = "dwell"
                phase_t = 0.0
                dwell_ball_start = int(sum(1 for b in balls if b[4] > 0))
            else:
                phase = "reverse"
                phase_t = 0.0

        # --- Ball-to-Body, Ball-to-Wing, Ball-to-Ball, Ball-to-Fence & 3D Flap Physics ---
        active = [b for b in balls if b[4] == 0.0 and b[5] == 0.0]

        # 1) Ball-to-Ball Elastic Collisions (Ø67 mm felt spheres, e = 0.45 at low court speed)
        for i in range(len(active)):
            for j in range(i + 1, len(active)):
                b1, b2 = active[i], active[j]
                dx, dy = b2[0] - b1[0], b2[1] - b1[1]
                d = math.hypot(dx, dy)
                min_d = 2.0 * BALL_R
                if 1e-6 < d < min_d:
                    nx, ny = dx / d, dy / d
                    ov = 0.5 * (min_d - d)
                    b1[0] -= nx * ov
                    b1[1] -= ny * ov
                    b2[0] += nx * ov
                    b2[1] += ny * ov
                    rvn = (b2[2] - b1[2]) * nx + (b2[3] - b1[3]) * ny
                    if rvn < 0:
                        imp = -0.5 * (1.0 + 0.45) * rvn
                        b1[2] -= imp * nx
                        b1[3] -= imp * ny
                        b2[2] += imp * nx
                        b2[3] += imp * ny

        # 2) Double-Ball Throat Bridging Check (+22 mm asymmetric singulator gentle stagger)
        throat_balls = []
        for b in active:
            lx_b, ly_b = _world_to_local(rx, ry, rth, b[0], b[1])
            if 0.295 <= lx_b <= 0.375 and abs(ly_b) <= 0.068:
                throat_balls.append((lx_b, ly_b, b))
        if len(throat_balls) >= 2 and bridge_cooldown <= 0.0:
            throat_balls.sort(key=lambda item: item[0])
            if abs(throat_balls[0][0] - throat_balls[1][0]) < 0.018:
                throat_bridges += 1
                bridge_cooldown = 0.40
                notes.append("double_ball_throat_bump")
                # Gentle singulator stagger (+0.08 m/s) instead of violent pinball kick
                b_back = throat_balls[1][2]
                b_back[2] += 0.08 * math.cos(rth)
                b_back[3] += 0.08 * math.sin(rth)

        # Solid robot body + tire + lower cheek perimeter at ball-equator height Z=33.5 mm
        # (Upper pulley nose X=281.8 mm sits at Z=62..91 mm above ball equator; at Z=33.5 mm
        # the TPU funnel wings bolt flush onto the cheek front at X=204..214 mm!)
        body_poly = [
            (0.2040 - ox,  0.044), (0.1960 - ox,  0.068),
            (0.1320 - ox,  0.112), (0.1320 - ox,  0.172), (0.0430,       0.172),
            (0.0430,       0.196), (-0.0430,      0.196), (-0.0430,      0.172),
            (-0.2400 - ox, 0.172), (-0.2540 - ox, 0.158), (-0.2540 - ox, -0.158),
            (-0.2400 - ox, -0.172), (-0.0430,     -0.172), (-0.0430,     -0.196),
            (0.0430,       -0.196), (0.0430,      -0.172), (0.1320 - ox, -0.172),
            (0.1320 - ox,  -0.112), (0.1960 - ox, -0.068), (0.2040 - ox, -0.044),
        ]
        n_poly = len(body_poly)
        c_th, s_th = math.cos(rth), math.sin(rth)

        # 3) Per-ball soft TPU wing, solid robot body, fence, post & 3D flap update
        for b in active:
            bx, by, bvx, bvy = b[0], b[1], b[2], b[3]

            # 3a) Soft 95A TPU funnel wings (very low restitution e=0.05 so balls glide inward!)
            for (ax, ay), (bx_s, by_s), _ in wings:
                wax, way = _local_to_world(rx, ry, rth, ax, ay)
                wbx, wby = _local_to_world(rx, ry, rth, bx_s, by_s)
                if wbx > 0.008:
                    wbx = 0.008
                if has_y_fence and wby > 0.008:
                    wby = 0.008
                cx, cy, d = _closest_point_on_seg(bx, by, wax, way, wbx, wby)
                if d < BALL_R + 0.003:
                    nx, ny = (bx - cx) / max(1e-6, d), (by - cy) / max(1e-6, d)
                    pen = (BALL_R + 0.003) - d
                    bx += nx * pen
                    by += ny * pen
                    vwx = rvx - romega * (cy - ry)
                    vwy = rvy + romega * (cx - rx)
                    v_rel_n = (bvx - vwx) * nx + (bvy - vwy) * ny
                    if v_rel_n < 0:
                        bvx -= 1.05 * v_rel_n * nx
                        bvy -= 1.05 * v_rel_n * ny
                        tx, ty = -ny, nx
                        v_rel_t = (bvx - vwx) * tx + (bvy - vwy) * ty
                        bvx -= 0.08 * v_rel_t * tx
                        bvy -= 0.08 * v_rel_t * ty

            # 3b) Solid Robot Body / Tires / Cheeks pushing balls (no ghosting through chassis!)
            lx_b, ly_b = _world_to_local(rx, ry, rth, bx, by)
            if -0.22 <= lx_b <= 0.44 and abs(ly_b) <= 0.25:
                inside = False
                px_prev, py_prev = body_poly[-1]
                best_d = 1e9
                best_cx, best_cy = 0.0, 0.0
                for k in range(n_poly):
                    px_cur, py_cur = body_poly[k]
                    if ((py_cur > ly_b) != (py_prev > ly_b)) and (
                        lx_b < (px_prev - px_cur) * (ly_b - py_cur) / (py_prev - py_cur + 1e-12) + px_cur
                    ):
                        inside = not inside
                    ex, ey, ed = _closest_point_on_seg(lx_b, ly_b, px_prev, py_prev, px_cur, py_cur)
                    if ed < best_d:
                        best_d = ed
                        best_cx, best_cy = ex, ey
                    px_prev, py_prev = px_cur, py_cur

                if inside or best_d < BALL_R:
                    if best_d > 1e-6:
                        nxl = (lx_b - best_cx) / best_d
                        nyl = (ly_b - best_cy) / best_d
                        if inside:
                            nxl, nyl = -nxl, -nyl
                    else:
                        nxl, nyl = (0.0, 1.0 if ly_b >= 0 else -1.0)
                    pen = (BALL_R + best_d) if inside else (BALL_R - best_d)
                    nxw = nxl * c_th - nyl * s_th
                    nyw = nxl * s_th + nyl * c_th
                    bx += nxw * pen
                    by += nyw * pen
                    cxw, cyw = _local_to_world(rx, ry, rth, best_cx, best_cy)
                    vhx = rvx - romega * (cyw - ry)
                    vhy = rvy + romega * (cxw - rx)
                    v_rel_n = (bvx - vhx) * nxw + (bvy - vhy) * nyw
                    if v_rel_n < 0:
                        # Low-restitution PETG/rubber body push (e = 0.08): smoothly pushes/rolls ball
                        bvx -= 1.08 * v_rel_n * nxw
                        bvy -= 1.08 * v_rel_n * nyw
                        tx, ty = -nyw, nxw
                        v_rel_t = (bvx - vhx) * tx + (bvy - vhy) * ty
                        bvx -= 0.14 * v_rel_t * tx
                        bvy -= 0.14 * v_rel_t * ty

            bx += bvx * dt
            by += bvy * dt
            bspd = math.hypot(bvx, bvy)
            if bspd > 1e-4:
                decel = min(bspd, 1.25 * dt)
                bvx -= (bvx / bspd) * decel
                bvy -= (bvy / bspd) * decel

            if bottom_gap:
                if bx > -BALL_R + 0.012:
                    if bvx > 0.32 or bx > 0.025:
                        b[5] = 1.0
                        notes.append("ball_pushed_under_fence")
                    else:
                        bvx += (-38.0 * (bx - (-BALL_R + 0.012))) * dt
            else:
                if bx > -BALL_R:
                    pen = bx - (-BALL_R)
                    if pen > 0.012:
                        bx = -BALL_R + 0.012
                        bvx = -0.20 * abs(bvx)
                    else:
                        bvx += (-180.0 * pen - 6.0 * bvx) * dt

            if has_y_fence and by > -BALL_R:
                pen = by - (-BALL_R)
                if pen > 0.012:
                    by = -BALL_R + 0.012
                    bvy = -0.20 * abs(bvy)
                else:
                    bvy += (-180.0 * pen - 6.0 * bvy) * dt

            for pcx, pcy, prad in posts:
                pdx, pdy, pp = _circle_push_out(bx, by, pcx, pcy, prad + BALL_R)
                if pp > 0:
                    bx += pdx
                    by += pdy
                    bvx *= 0.4
                    bvy *= 0.4

            bl_x, bl_y = _world_to_local(rx, ry, rth, bx, by)
            if belt_on and b[5] == 0.0:
                act = hw.evaluate_3d_flap_interaction(bl_x, bl_y)
                if act == "capture":
                    b[4] = 1.0
                elif act == "rear_slap":
                    # Realistic soft 95A TPU outer flap brush: gentle capped nudge (never rocket launch!)
                    v_rel_fwd = (bvx - rvx) * c_th + (bvy - rvy) * s_th
                    if bl_x > flap_tip_x + 0.010 and v_rel_fwd < 0.36:
                        bvx += 0.48 * c_th * dt * 10
                        bvy += 0.48 * s_th * dt * 10

            b[0], b[1], b[2], b[3] = bx, by, bvx, bvy

    return MultiBallResult(
        cluster=cluster,
        angle_deg=angle_deg,
        tof_enabled=tof_enabled,
        picked=int(sum(1 for b in balls if b[4] > 0)),
        total=len(balls),
        pushed_under=int(sum(1 for b in balls if b[5] > 0)),
        passes=passes,
        time_sec=round(max_t, 2),
        throat_bridges=throat_bridges,
        max_impact_mps=round(max_impact_mps, 2),
        escaped_jams=escaped_jams,
        notes=", ".join(sorted(set(notes))) or "timeout_partial",
    )


def main() -> None:
    suites = [
        ("fence_line4",  [0, 25, 45, 65, 85], True),
        ("fence_tri3",   [0, 25, 45, 65, 80], True),
        ("corner_pile4", [15, 30, 45, 60, 75], True),
        ("corner_post3", [20, 35, 45, 55, 70], True),
        ("fence_gap3",   [0, 25, 45, 65], False),  # Bumper-Only baseline on loose bottom gap
        ("fence_gap3",   [0, 25, 45, 65], True),   # 2x VL53L1X on loose bottom gap
    ]
    print("=" * 118)
    print("TennisBot V8.6-R — Multi-Ball Fence & 90° Corner Multi-Pass Approach-Angle Stress Suite")
    print("=" * 118)
    print(f"{'Cluster':<13} | {'Ang':>4} | {'Sensor':<11} | {'Pick':<4} | {'Undr':>4} | {'Pass':>4} | {'Time':>6} | {'Brdg':>4} | {'ImpV':>5} | Notes")
    print("-" * 118)
    tot_picked = 0
    tot_balls = 0
    for cluster, angles, tof in suites:
        for deg in angles:
            r = run_multi_ball_trial(cluster, deg, tof_enabled=tof)
            if tof:
                tot_picked += r.picked
                tot_balls += r.total
            sensor = "2xVL53L1X" if tof else "BumperOnly"
            print(
                f"{r.cluster:<13} | {r.angle_deg:>3.0f}° | {sensor:<11} | {r.picked}/{r.total:<2} | "
                f"{r.pushed_under:>4} | {r.passes:>4} | {r.time_sec:>5.1f}s | {r.throat_bridges:>4} | "
                f"{r.max_impact_mps:>4.2f}m | {r.notes}"
            )
    print("-" * 118)
    print(f"2× VL53L1X Overall Multi-Ball Clearing Rate: {tot_picked}/{tot_balls} ({100.0 * tot_picked / max(1, tot_balls):.1f}%)")


if __name__ == "__main__":
    main()
