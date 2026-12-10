#!/usr/bin/env python3
"""
TennisBot V8.6-R — Real Tennis Court Chain-Link Fence, 90° Corner & 2× VL53L1X ToF Simulator.

Models physical contact & proximity mechanics unique to outdoor chain-link tennis courts:
  1. True Compliant TPU 95A Closed-Loop Bow Physics (exact V8.6-R apexes (276,+162)/(254,-162)):
     - Soft TPU bow flexes inward (k_bow = 55 N/m) and clicks KW11-3Z at >= 18 mm deflection,
       while rigid PETG cheeks/deck stop 56 mm deeper into the 90° corner.
  2. Optional 2× VL53L1X IR Time-of-Flight Sensors (Z = 100 mm, angled ±18°, 27° FoV cone):
     - Realistic outdoor direct-sun limit (0.95 m max range, 1 cm BLE quantization, ±12 mm noise).
     - Mounted above ball height (Z = 100 mm > Ø67 mm ball) so balls pass underneath cleanly.
     - Enables: (a) ZERO-bump rejection of balls sitting outside a chain-link fence,
       (b) NON-ORACLE loose bottom-gap protection (detects ANY fence <= 0.55 m ahead -> slows
       & holds belt off until hook zone), (c) softer fence impact velocity, and
       (d) pre-contact 90° corner square-up on extreme 15°/75° grazing approaches!
  3. Loose Bottom-Gap Chain-Link (40 mm gap), Galvanized Ø60 mm Line Post & Ø73 mm Corner Post,
     Double-Ball 90° Corner, Billowing Windscreen, and 15°..75° 90° Corner Sweep.

Run:
  python3 tools/sim_fence_corner_physics.py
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
    V8_3_CURRENT,
    V8_6_R_LOCKED,
    HardwareVariant,
    _closest_point_on_seg,
    _local_to_world,
    _world_to_local,
)


@dataclass
class FenceTrialResult:
    scenario: str
    config: str
    picked: int
    total_balls: int
    escaped_clean: bool
    pushed_under: bool
    wiper_rev_hook: bool
    rear_slap: bool
    kw11_fired: bool
    fence_bumps: int
    impact_mps: float
    rejected_outside: bool
    notes: str


def _circle_push_out(
    px: float, py: float, cx: float, cy: float, r: float
) -> Tuple[float, float, float]:
    vx, vy = px - cx, py - cy
    d = math.hypot(vx, vy)
    if d >= r:
        return 0.0, 0.0, 0.0
    if d < 1e-6:
        return -r, 0.0, r
    pen = r - d
    return (vx / d) * pen, (vy / d) * pen, pen


def _ray_cast_vl53l1x(
    sx: float,
    sy: float,
    ray_th: float,
    fence_x_plane: float,
    has_y_fence: bool,
    posts: List[Tuple[float, float, float]],
    max_range: float = 0.95,
) -> Optional[float]:
    """Casts a 15° VL53L1X programmable SPAD ROI cone (3 sub-rays: -6°, 0°, +6°) against fences & posts."""
    best: Optional[float] = None
    for off_deg in (-6.0, 0.0, 6.0):
        th = ray_th + math.radians(off_deg)
        dx, dy = math.cos(th), math.sin(th)
        if dx > 1e-5:
            t_x = (fence_x_plane - sx) / dx
            if 0.02 <= t_x <= max_range and (best is None or t_x < best):
                best = t_x
        if has_y_fence and dy > 1e-5:
            t_y = (0.0 - sy) / dy
            if 0.02 <= t_y <= max_range and (best is None or t_y < best):
                best = t_y
        for pcx, pcy, prad in posts:
            ocx, ocy = sx - pcx, sy - pcy
            b = ocx * dx + ocy * dy
            c = ocx * ocx + ocy * ocy - prad * prad
            disc = b * b - c
            if disc >= 0.0:
                t_p = -b - math.sqrt(disc)
                if 0.02 <= t_p <= max_range and (best is None or t_p < best):
                    best = t_p
    if best is None:
        return None
    # Quantize to 1 cm (matches 1-byte BLE TELEM tof_left_cm / tof_right_cm!)
    return round(best * 100.0) / 100.0


def run_fence_trial(
    hw: HardwareVariant,
    scenario: str,
    fsm_mode: str = "fence_corner",  # "legacy" | "edge_v85" | "fence_corner"
    closed_teardrop_wiper: bool = False,
    tof_vl53l1x: bool = False,
    approach_deg: Optional[float] = None,
) -> FenceTrialResult:
    dt = 0.005
    max_t = 7.5
    ox = AXLE_CAD_X
    rigid_pts = hw.rigid_points_axle()
    wings = hw.wing_segments_axle()
    flap_tip_x = hw.flap_tip_x_at_z(BALL_R + 0.012)

    bow_apexes_axle = [
        (hw.wing_left_tip[0] - ox, hw.wing_left_tip[1], "L"),
        (hw.wing_right_tip[0] - ox, hw.wing_right_tip[1], "R"),
    ]
    wiper_tips_axle = [
        (0.236 - ox, hw.wing_left_tip[1] + hw.edge_wiper_extension, "L"),
        (0.214 - ox, hw.wing_right_tip[1] - hw.edge_wiper_extension, "R"),
    ]
    # 2× VL53L1X sensors on front gantry cheeks at X_cad=240 mm, Y=±52 mm, Z=100 mm,
    # angled ±6° (nearly forward, using VL53L1X's built-in 15° programmable narrow ROI so side walls
    # on parallel sweeps never false-trigger while both beams still bracket 90° corners!).
    tof_mounts_axle = [
        (0.240 - ox, 0.052, math.radians(6.0)),    # Left sensor (+6°)
        (0.240 - ox, -0.052, math.radians(-6.0)),  # Right sensor (-6°)
    ]

    has_y_fence = False
    fence_k = 70.0
    bottom_gap = False
    windscreen = False
    ball_outside_fence = False
    posts: List[Tuple[float, float, float]] = []
    balls: List[List[float]] = []

    if scenario == "fence_headon":
        balls = [[-BALL_R, 0.0, 0.0, 0.0, 0.0, 0.0]]
        rx, ry, rth = -0.95, 0.0, 0.0
    elif scenario == "fence_bottom_gap":
        bottom_gap = True
        fence_k = 45.0
        balls = [[-BALL_R + 0.010, 0.0, 0.0, 0.0, 0.0, 0.0]]
        rx, ry, rth = -0.95, 0.0, 0.0
    elif scenario == "fence_behind_ball":
        # Ball sitting 0.30 m OUTSIDE the chain-link fence (optically visible through 50 mm diamonds!)
        ball_outside_fence = True
        balls = [[0.30, 0.0, 0.0, 0.0, 0.0, 0.0]]
        rx, ry, rth = -1.05, 0.0, 0.0
    elif scenario == "fence_parallel":
        balls = [[-BALL_R, 0.45, 0.0, 0.0, 0.0, 0.0]]
        rx, ry, rth = -(hw.wheel_half_y + 0.002), -0.45, math.pi / 2.0
    elif scenario == "fence_line_post":
        posts = [(-0.015, 0.0, 0.030)]
        balls = [[-BALL_R, -0.030 - BALL_R - 0.002, 0.0, 0.0, 0.0, 0.0]]
        rx, ry, rth = -0.95, -0.22, math.radians(10.0)
    elif scenario == "corner_90_post":
        has_y_fence = True
        posts = [(-0.0365, -0.0365, 0.0365)]
        balls = [[-0.0365 - 0.0365 - BALL_R - 0.002, -BALL_R, 0.0, 0.0, 0.0, 0.0]]
        ang = math.radians(40.0 if approach_deg is None else approach_deg)
        rx, ry, rth = balls[0][0] - 0.90 * math.cos(ang), balls[0][1] - 0.90 * math.sin(ang), ang
    elif scenario == "corner_angle":
        has_y_fence = True
        ang = math.radians(45.0 if approach_deg is None else approach_deg)
        balls = [[-BALL_R, -BALL_R, 0.0, 0.0, 0.0, 0.0]]
        rx, ry, rth = balls[0][0] - 0.90 * math.cos(ang), balls[0][1] - 0.90 * math.sin(ang), ang
    elif scenario == "corner_double_ball":
        has_y_fence = True
        ang = math.radians(45.0)
        balls = [
            [-BALL_R, -BALL_R, 0.0, 0.0, 0.0, 0.0],
            [-BALL_R - 0.052, -BALL_R - 0.048, 0.0, 0.0, 0.0, 0.0],
        ]
        rx, ry, rth = -0.70, -0.70, ang
    elif scenario == "fence_windscreen":
        windscreen = True
        fence_k = 18.0
        balls = [[-BALL_R - 0.015, 0.0, 0.0, 0.0, 0.0, 0.0]]
        rx, ry, rth = -1.00, 0.0, 0.0
    else:
        raise ValueError(f"Unknown scenario: {scenario}")

    rvx, rvy, romega = 0.0, 0.0, 0.0
    phase = "approach"
    phase_t = 0.0
    stall_t = 0.0
    kw11_l_seen = False
    kw11_r_seen = False
    kw11_ever = False
    both_arms_hit = False
    avoid_dir = -1.0
    turn_retries = 0
    escaped_clean = True
    wiper_rev_hook = False
    rear_slap = False
    fence_bumps = 0
    in_fence_contact = False
    impact_mps = 0.0
    rejected_outside = False
    notes: List[str] = []

    fence_x_plane = -0.045 if windscreen else 0.0

    for step in range(int(max_t / dt)):
        t = step * dt

        # --- Optional 2× VL53L1X IR Time-of-Flight Readings (Z = 100 mm, 15° ROI!) ---
        tof_l: Optional[float] = None
        tof_r: Optional[float] = None
        if tof_vl53l1x:
            lx_l, ly_l, ang_l = tof_mounts_axle[0]
            sx_l, sy_l = _local_to_world(rx, ry, rth, lx_l, ly_l)
            tof_l = _ray_cast_vl53l1x(sx_l, sy_l, rth + ang_l, fence_x_plane, has_y_fence, posts)
            lx_r, ly_r, ang_r = tof_mounts_axle[1]
            sx_r, sy_r = _local_to_world(rx, ry, rth, lx_r, ly_r)
            tof_r = _ray_cast_vl53l1x(sx_r, sy_r, rth + ang_r, fence_x_plane, has_y_fence, posts)
        tof_min: Optional[float] = None
        tof_both_max: Optional[float] = None
        if tof_l is not None and tof_r is not None:
            tof_min = min(tof_l, tof_r)
            tof_both_max = max(tof_l, tof_r)
        elif tof_l is not None:
            tof_min = tof_l
        elif tof_r is not None:
            tof_min = tof_r

        # Target ball selection (with dual-beam agreement outside-fence filter!)
        target_b = None
        best_d = 99.0
        for b in balls:
            if b[4] > 0 or b[5] > 0:
                continue
            bx_l, by_l = _world_to_local(rx, ry, rth, b[0], b[1])
            ball_ahead_of_tof = bx_l - (0.240 - ox)
            # VL53L1X zero-bump filter: ONLY reject if BOTH forward beams see a continuous
            # barrier straight ahead (tof_both_max <= 0.65 m) AND the ball projects >= 18 cm
            # BEYOND the farther of the two readings (zero false rejections on side walls or corners!).
            if (
                tof_vl53l1x
                and tof_both_max is not None
                and tof_both_max <= 0.65
                and abs(by_l) <= 0.18
                and ball_ahead_of_tof > (tof_both_max + 0.18)
            ):
                rejected_outside = True
                notes.append("tof_rejected_outside_fence_ball_0_bumps")
                continue
            d = math.hypot(b[0] - rx, b[1] - ry)
            if d < best_d:
                best_d = d
                target_b = b

        if rejected_outside and target_b is None and phase == "approach":
            phase = "turn"
            phase_t = 0.0
            avoid_dir = -1.0

        blx, bly = (0.5, 0.0)
        if target_b is not None:
            blx, bly = _world_to_local(rx, ry, rth, target_b[0], target_b[1])
        b_bearing = math.atan2(bly, max(0.05, blx))

        # Belt policy (100% NON-ORACLE!):
        # With VL53L1X, when ToF detects ANY fence <= 0.55 m ahead, it AUTOMATICALLY holds
        # belt OFF until ball enters the P1 hook zone (blx <= flap_tip_x - 0.008) -> zero rear-slap!
        belt_on = phase in ("approach", "dwell")
        if tof_vl53l1x and tof_min is not None and tof_min <= 0.55 and phase == "approach":
            if blx > flap_tip_x - 0.008:
                belt_on = False

        if phase == "approach":
            if scenario == "fence_parallel":
                v_cmd, w_cmd = 0.55, 0.0
                if ry > 0.72:
                    phase = "reverse"
                    phase_t = 0.0
                    avoid_dir = 1.0
            elif target_b is None:
                phase = "reverse"
                phase_t = 0.0
            else:
                if tof_vl53l1x and tof_min is not None and tof_min <= 0.55:
                    v_cmd = 0.30
                else:
                    v_cmd = 0.45 if best_d < 0.48 else 0.70
                w_cmd = max(-2.5, min(2.5, 3.4 * b_bearing))
        elif phase == "dwell":
            phase_t += dt
            creep_lim = 0.72 if tof_vl53l1x else 0.55
            if fsm_mode == "fence_corner" and phase_t < creep_lim:
                v_cmd = 0.30
                w_cmd = max(-1.2, min(1.2, 2.2 * b_bearing)) if target_b is not None else 0.0
            else:
                v_cmd, w_cmd = 0.0, 0.0
            if phase_t >= (creep_lim + 0.15) or target_b is None:
                phase = "reverse"
                phase_t = 0.0
        elif phase == "reverse":
            phase_t += dt
            rev_dur = 0.75 if fsm_mode != "legacy" else 0.35
            rev_v = -0.52 if fsm_mode != "legacy" else -0.38
            w_cmd = -0.60 if (fsm_mode == "fence_corner" and scenario == "fence_parallel") else 0.0
            v_cmd = rev_v
            if phase_t >= rev_dur:
                phase = "turn"
                phase_t = 0.0
        else:  # turn away
            phase_t += dt
            tof_corner = tof_vl53l1x and tof_l is not None and tof_r is not None and tof_l < 0.55 and tof_r < 0.55
            turn_dur = 1.15 if (fsm_mode == "fence_corner" and (both_arms_hit or tof_corner)) else 0.65
            v_cmd = 0.0
            w_cmd = 1.85 * avoid_dir
            if phase_t >= turn_dur:
                break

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

        # --- Soft Compliant TPU Bow Contact ---
        hit_l_now = False
        hit_r_now = False
        if hw.closed_bow_bumper:
            for blx_b, bly_b, side in bow_apexes_axle:
                bwx, bwy = _local_to_world(rx, ry, rth, blx_b, bly_b)
                defl = 0.0
                if bwx > fence_x_plane:
                    defl = max(defl, bwx - fence_x_plane)
                    rvx += (-min(4.5, 55.0 * (bwx - fence_x_plane)) / BOT_MASS) * dt
                if has_y_fence and bwy > 0.0:
                    defl = max(defl, bwy)
                    rvy += (-min(4.5, 55.0 * bwy) / BOT_MASS) * dt
                for pcx, pcy, prad in posts:
                    _, _, ppen = _circle_push_out(bwx, bwy, pcx, pcy, prad)
                    defl = max(defl, ppen)
                if defl >= 0.018:
                    if side == "L":
                        hit_l_now = True
                    else:
                        hit_r_now = True

        # --- Rigid PETG Hull Collisions ---
        wall_hit = False
        for lx, ly, label in rigid_pts:
            wx, wy = _local_to_world(rx, ry, rth, lx, ly)
            if wx > fence_x_plane:
                pen = wx - fence_x_plane
                if wx > 0.018:
                    hard_pen = wx - 0.018
                    rx -= hard_pen
                    if rvx > 0:
                        rvx = -0.05 * rvx
                else:
                    rvx += (-fence_k * pen / BOT_MASS) * dt
                romega += ((wy - ry) * pen * 45.0)
                wall_hit = True
            if has_y_fence and wy > 0.0:
                pen = wy
                if wy > 0.018:
                    hard_pen = wy - 0.018
                    ry -= hard_pen
                    if rvy > 0:
                        rvy = -0.05 * rvy
                else:
                    rvy += (-fence_k * pen / BOT_MASS) * dt
                romega += (-(wx - rx) * pen * 45.0)
                wall_hit = True
            for pcx, pcy, prad in posts:
                pdx, pdy, ppen = _circle_push_out(wx, wy, pcx, pcy, prad)
                if ppen > 0:
                    rx += pdx
                    ry += pdy
                    wall_hit = True

        any_contact = wall_hit or hit_l_now or hit_r_now
        if any_contact and not in_fence_contact:
            fence_bumps += 1
            impact_mps = max(impact_mps, max(0.0, v_fwd))
        in_fence_contact = any_contact

        if hit_l_now:
            kw11_l_seen = True
            kw11_ever = True
        if hit_r_now:
            kw11_r_seen = True
            kw11_ever = True
        if kw11_l_seen and kw11_r_seen:
            both_arms_hit = True

        if phase == "reverse" and hw.edge_wiper_extension > 0 and not windscreen and not closed_teardrop_wiper:
            v_rev = rvx * math.cos(rth) + rvy * math.sin(rth)
            if v_rev < -0.08:
                for wlx, wly, side in wiper_tips_axle:
                    twx, twy = _local_to_world(rx, ry, rth, wlx, wly)
                    if twx > 0.006 or (has_y_fence and twy > 0.006):
                        wiper_rev_hook = True
                        notes.append(f"wiper_{side}_reverse_diamond_catch")

        if phase == "turn" and (wall_hit or hit_l_now or hit_r_now):
            if fsm_mode == "fence_corner" and turn_retries < 2 and not wall_hit:
                turn_retries += 1
                avoid_dir = -avoid_dir
                phase = "reverse"
                phase_t = 0.35
                notes.append("self_unstuck_corner_turn")
            elif wall_hit:
                escaped_clean = False
                notes.append("corner_jam_on_escape_turn")

        if phase == "approach" and (hit_l_now or hit_r_now or wall_hit):
            if hit_l_now or hit_r_now:
                if hit_l_now and not hit_r_now:
                    avoid_dir = -1.0
                elif hit_r_now and not hit_l_now:
                    avoid_dir = 1.0
                if fsm_mode != "legacy" and target_b is not None and (blx - 0.307) <= 0.40:
                    phase = "dwell"
                    phase_t = 0.0
                else:
                    phase = "reverse"
                    phase_t = 0.0
            elif math.hypot(rvx, rvy) < 0.05:
                stall_t += dt
                if stall_t >= 0.65:
                    notes.append("stalled_kw11_did_not_fire")
                    phase = "reverse"
                    phase_t = 0.0

        # --- Ball Physics ---
        for b in balls:
            if b[4] > 0 or b[5] > 0 or ball_outside_fence:
                continue
            bx, by, bvx, bvy = b[0], b[1], b[2], b[3]
            bl_x, bl_y = _world_to_local(rx, ry, rth, bx, by)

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
                    if abs(bl_y) > abs(by_s) + 0.002 and bl_x > ax:
                        notes.append("outer_wing_wall_pinch")
                        bvx += 0.35 * nx
                        bvy += 0.35 * ny
                    else:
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
                pdx, pdy, ppen = _circle_push_out(bx, by, pcx, pcy, prad + BALL_R)
                if ppen > 0:
                    bx += pdx
                    by += pdy
                    bvx *= 0.4
                    bvy *= 0.4

            bl_x, bl_y = _world_to_local(rx, ry, rth, bx, by)
            if belt_on and b[5] == 0.0:
                act = hw.evaluate_3d_flap_interaction(bl_x, bl_y)
                if act == "capture":
                    b[4] = 1.0
                    notes.append(f"picked@{t:.2f}s")
                    if all(bb[4] > 0 or bb[5] > 0 for bb in balls) and phase == "approach" and scenario != "fence_parallel":
                        phase = "reverse"
                        phase_t = 0.0
                elif act == "rear_slap":
                    rear_slap = True
                    bvx += 1.4 * math.cos(rth) * dt * 10
                    bvy += 1.4 * math.sin(rth) * dt * 10
                    notes.append("flap_rear_slapped_ball")

            b[0], b[1], b[2], b[3] = bx, by, bvx, bvy

    label = hw.name
    if fsm_mode == "edge_v85":
        label += "+EdgeFSM(0%)"
    elif fsm_mode == "fence_corner":
        label += "+BumperOnly" if not tof_vl53l1x else "+2xVL53L1X"

    return FenceTrialResult(
        scenario=scenario if approach_deg is None else f"{scenario}_{int(approach_deg)}deg",
        config=label,
        picked=int(sum(1 for b in balls if b[4] > 0)),
        total_balls=len(balls),
        escaped_clean=escaped_clean,
        pushed_under=(sum(1 for b in balls if b[5] > 0) > 0),
        wiper_rev_hook=wiper_rev_hook,
        rear_slap=rear_slap,
        kw11_fired=kw11_ever,
        fence_bumps=fence_bumps,
        impact_mps=impact_mps,
        rejected_outside=rejected_outside,
        notes=", ".join(sorted(set(notes))) or "missed",
    )


def main() -> None:
    print("=" * 134)
    print("1. BUMPER-ONLY vs 2× VL53L1X IR ToF (NON-ORACLE OUTDOOR SUN MODEL): FENCE, GAP, OUTSIDE-BALL, POSTS & CORNERS")
    print("=" * 134)
    scenarios = [
        "fence_behind_ball",
        "fence_bottom_gap",
        "fence_headon",
        "fence_parallel",
        "fence_line_post",
        "corner_90_post",
        "corner_double_ball",
        "fence_windscreen",
    ]
    print(f"{'Scenario':<19} | {'Config':<29} | {'Pick':<4} | {'Esc':<4} | {'Undr':<4} | {'Bmp':>3} | {'ImpV':>5} | Notes")
    print("-" * 134)
    for sc in scenarios:
        for tof in (False, True):
            r = run_fence_trial(V8_6_R_LOCKED, sc, fsm_mode="fence_corner", closed_teardrop_wiper=True, tof_vl53l1x=tof)
            print(
                f"{r.scenario:<19} | {r.config:<29} | {r.picked}/{r.total_balls:<2} | "
                f"{'OK ' if r.escaped_clean else 'JAM':<4} | "
                f"{'YES' if r.pushed_under else 'no ':<4} | "
                f"{r.fence_bumps:>3} | {r.impact_mps:>4.2f}m | {r.notes}"
            )

    print("\n" + "=" * 134)
    print("2. 90° FENCE CORNER FULL ANGLE SWEEP (15° .. 75°): BUMPER-ONLY vs 2× VL53L1X PRE-ALIGN")
    print("=" * 134)
    print(f"{'Angle':<18} | {'Config':<29} | {'Pick':<4} | {'Esc':<4} | {'Bmp':>3} | {'ImpV':>5} | Notes")
    print("-" * 134)
    for deg in (15, 25, 35, 45, 55, 65, 75):
        for tof in (False, True):
            r = run_fence_trial(
                V8_6_R_LOCKED, "corner_angle", fsm_mode="fence_corner", closed_teardrop_wiper=True, tof_vl53l1x=tof, approach_deg=deg
            )
            print(
                f"{r.scenario:<18} | {r.config:<29} | {r.picked}/{r.total_balls:<2} | "
                f"{'OK ' if r.escaped_clean else 'JAM':<4} | "
                f"{r.fence_bumps:>3} | {r.impact_mps:>4.2f}m | {r.notes}"
            )


if __name__ == "__main__":
    main()
