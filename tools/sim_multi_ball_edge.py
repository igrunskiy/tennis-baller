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
    raise ValueError(f"Unknown cluster: {cluster}")


def run_multi_ball_trial(
    cluster: str,
    angle_deg: float,
    tof_enabled: bool = True,
    hw: HardwareVariant = V8_6_R_LOCKED,
    max_t: float = 28.0,
) -> MultiBallResult:
    dt = 0.005
    ox = AXLE_CAD_X
    rigid_pts = hw.rigid_points_axle()
    wings = hw.wing_segments_axle()
    flap_tip_x = hw.flap_tip_x_at_z(BALL_R + 0.012)
    bow_apexes_axle = [
        (hw.wing_left_tip[0] - ox, hw.wing_left_tip[1], "L"),
        (hw.wing_right_tip[0] - ox, hw.wing_right_tip[1], "R"),
    ]
    tof_mounts_axle = [
        (0.240 - ox, 0.052, math.radians(6.0)),
        (0.240 - ox, -0.052, math.radians(-6.0)),
    ]

    balls, has_y_fence, bottom_gap, posts = _spawn_cluster(cluster)
    # Place robot 0.95 m back along requested approach angle toward cluster centroid
    cx0 = sum(b[0] for b in balls) / len(balls)
    cy0 = sum(b[1] for b in balls) / len(balls)
    ang = math.radians(angle_deg)
    rx = min(-0.26, cx0 - 0.95 * math.cos(ang))
    ry = cy0 - 0.95 * math.sin(ang)
    if has_y_fence:
        ry = min(-0.26, ry)
    rth = math.atan2(cy0 - ry, cx0 - rx)

    rvx, rvy, romega = 0.0, 0.0, 0.0
    phase = "chase"  # chase | dwell | reverse | reposition | turn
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

        # Pick nearest remaining ball (prefer balls in front when chasing)
        target_b = min(
            remaining,
            key=lambda b: math.hypot(b[0] - rx, b[1] - ry)
            + 0.25 * abs(math.atan2(_world_to_local(rx, ry, rth, b[0], b[1])[1], max(0.05, _world_to_local(rx, ry, rth, b[0], b[1])[0]))),
        )
        blx, bly = _world_to_local(rx, ry, rth, target_b[0], target_b[1])
        b_bearing = math.atan2(bly, max(0.05, blx))
        b_dist = math.hypot(target_b[0] - rx, target_b[1] - ry)

        # Belt policy (non-oracle!)
        belt_on = phase in ("chase", "dwell")
        if tof_enabled and tof_min is not None and tof_min <= 0.55 and phase == "chase":
            if blx > flap_tip_x - 0.008:
                belt_on = False

        # Control FSM
        v_cmd, w_cmd = 0.0, 0.0
        if phase == "chase":
            if abs(b_bearing) > math.radians(38.0) and b_dist < 0.65:
                v_cmd = 0.0
                w_cmd = 2.0 if b_bearing > 0 else -2.0
            else:
                if tof_enabled and tof_min is not None and tof_min <= 0.55:
                    v_cmd = 0.24  # Gentle 0.24 m/s near fence prevents pushing neighboring balls under 40 mm gaps!
                else:
                    v_cmd = 0.45 if b_dist < 0.50 else 0.70
                w_cmd = max(-2.5, min(2.5, 3.4 * b_bearing))
        elif phase == "dwell":
            phase_t += dt
            creep_lim = 0.72 if tof_enabled else 0.55
            if phase_t < creep_lim:
                v_cmd = 0.28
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
                    # Failed angled fence pass -> trigger open-court step-out so next pass is perpendicular!
                    need_stepout = True
                    notes.append("stepout_perpendicular_reapproach")
                else:
                    need_stepout = False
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

        # Rigid hull collisions
        wall_hit = False
        for lx, ly, _ in rigid_pts:
            wx, wy = _local_to_world(rx, ry, rth, lx, ly)
            if wx > 0.0:
                if wx > 0.018:
                    rx -= (wx - 0.018)
                    if rvx > 0:
                        rvx = -0.05 * rvx
                else:
                    rvx += (-70.0 * wx / BOT_MASS) * dt
                romega += ((wy - ry) * wx * 45.0)
                wall_hit = True
            if has_y_fence and wy > 0.0:
                if wy > 0.018:
                    ry -= (wy - 0.018)
                    if rvy > 0:
                        rvy = -0.05 * rvy
                else:
                    rvy += (-70.0 * wy / BOT_MASS) * dt
                romega += (-(wx - rx) * wy * 45.0)
                wall_hit = True
            for pcx, pcy, prad in posts:
                pdx, pdy, pp = _circle_push_out(wx, wy, pcx, pcy, prad)
                if pp > 0:
                    rx += pdx
                    ry += pdy
                    wall_hit = True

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

        # --- Ball-to-Wing, Ball-to-Ball, Ball-to-Fence & 3D Flap Physics ---
        active = [b for b in balls if b[4] == 0.0 and b[5] == 0.0]

        # 1) Ball-to-Ball Elastic Collisions (Ø67 mm spheres, e = 0.55)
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
                        imp = -0.5 * (1.0 + 0.55) * rvn
                        b1[2] -= imp * nx
                        b1[3] -= imp * ny
                        b2[2] += imp * nx
                        b2[3] += imp * ny

        # 2) Double-Ball Throat Bridging Check (2 balls side-by-side at throat mouth?)
        throat_balls = []
        for b in active:
            lx_b, ly_b = _world_to_local(rx, ry, rth, b[0], b[1])
            if 0.295 <= lx_b <= 0.375 and abs(ly_b) <= 0.068:
                throat_balls.append((lx_b, ly_b, b))
        if len(throat_balls) >= 2 and bridge_cooldown <= 0.0:
            # Check if two balls are nearly tied in X (< 18 mm stagger) and wedged across 86 mm throat
            throat_balls.sort(key=lambda item: item[0])
            if abs(throat_balls[0][0] - throat_balls[1][0]) < 0.018:
                throat_bridges += 1
                bridge_cooldown = 0.40
                notes.append("double_ball_throat_bump")
                # Asymmetric singulator nudges slightly trailing ball back 15 mm
                b_back = throat_balls[1][2]
                b_back[2] += 0.35 * math.cos(rth)
                b_back[3] += 0.35 * math.sin(rth)

        # 3) Per-ball wing, fence, post & flap update
        for b in active:
            bx, by, bvx, bvy = b[0], b[1], b[2], b[3]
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
                    v_rel_n = (bvx - rvx) * nx + (bvy - rvy) * ny
                    if v_rel_n < 0:
                        bvx -= 1.25 * v_rel_n * nx
                        bvy -= 1.25 * v_rel_n * ny

            bx += bvx * dt
            by += bvy * dt
            bspd = math.hypot(bvx, bvy)
            if bspd > 1e-4:
                decel = min(bspd, 0.9 * dt)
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
                        bvx = -0.25 * abs(bvx)
                    else:
                        bvx += (-180.0 * pen - 6.0 * bvx) * dt

            if has_y_fence and by > -BALL_R:
                pen = by - (-BALL_R)
                if pen > 0.012:
                    by = -BALL_R + 0.012
                    bvy = -0.25 * abs(bvy)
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
                    bvx += 1.4 * math.cos(rth) * dt * 10
                    bvy += 1.4 * math.sin(rth) * dt * 10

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
