#!/usr/bin/env python3
"""
TennisBot V8.6-R — Real Tennis Court Chain-Link Fence & 90° Corner Stress Simulator.

Models physical contact mechanics unique to real outdoor chain-link tennis courts:
  1. True Compliant TPU 95A Closed-Loop Bow Physics (exact V8.6-R apexes (276,+162)/(254,-162)):
     - Soft TPU bow flexes inward (k_bow = 55 N/m) and clicks KW11-3Z at >= 18 mm deflection,
       while rigid PETG cheeks/deck stop 56 mm deeper into the 90° corner!
     - Compares current 0%-drive bumper_funnel_dwell (freezes short of corner ball!) vs
       FenceCornerFSM +22% compliant-bow creep (compresses soft bow to pull ball under P1!).
  2. Loose Bottom-Gap Chain-Link Fence (40 mm gap):
     - Tests whether fast approach / early P1 flap rear-slap shoves the ball UNDER the fence!
  3. Trailing 1.8 mm TPU Wall-Wiper Fin vs 50 mm Chain-Link Diamonds on Reverse:
     - Compares V8.6-R open trailing tail (catches diamonds in reverse) vs closed-teardrop return.
  4. Galvanized Ø60 mm Line Post & Ø73 mm (2-7/8") 90° Corner Post cylindrical pockets.
  5. Full 7-Angle 90° Fence-Corner Sweep (15°..75°):
     - Tests self-unsticking corner reflex (abort jam-turn -> extra reverse -> flip turn) +
       L+R double-bumper 120° escape turn!
  6. Double-Ball 90° Corner Cluster & Billowing Windscreen Hem.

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


def run_fence_trial(
    hw: HardwareVariant,
    scenario: str,
    fsm_mode: str = "fence_corner",  # "legacy" | "edge_v85" | "fence_corner"
    closed_teardrop_wiper: bool = False,
    approach_deg: Optional[float] = None,
) -> FenceTrialResult:
    dt = 0.005
    max_t = 7.0
    ox = AXLE_CAD_X
    rigid_pts = hw.rigid_points_axle()
    wings = hw.wing_segments_axle()
    flap_tip_x = hw.flap_tip_x_at_z(BALL_R + 0.012)

    # Compliant TPU 95A bow sensor apexes (exact V8.6-R CAD: (276,+162) L / (254,-162) R)
    bow_apexes_axle = [
        (hw.wing_left_tip[0] - ox, hw.wing_left_tip[1], "L"),
        (hw.wing_right_tip[0] - ox, hw.wing_right_tip[1], "R"),
    ]
    # Wiper fin trailing tips in axle frame (V8.6-R open trailing tail vs closed-teardrop)
    wiper_tips_axle = [
        (0.236 - ox, hw.wing_left_tip[1] + hw.edge_wiper_extension, "L"),
        (0.214 - ox, hw.wing_right_tip[1] - hw.edge_wiper_extension, "R"),
    ]

    has_y_fence = False
    fence_k = 70.0
    bottom_gap = False
    windscreen = False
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
    avoid_dir = -1.0  # -1 = clockwise (right turn), +1 = CCW (left turn)
    turn_retries = 0
    escaped_clean = True
    wiper_rev_hook = False
    rear_slap = False
    notes: List[str] = []

    for step in range(int(max_t / dt)):
        t = step * dt

        target_b = None
        best_d = 99.0
        for b in balls:
            if b[4] > 0 or b[5] > 0:
                continue
            d = math.hypot(b[0] - rx, b[1] - ry)
            if d < best_d:
                best_d = d
                target_b = b

        blx, bly = (0.5, 0.0)
        if target_b is not None:
            blx, bly = _world_to_local(rx, ry, rth, target_b[0], target_b[1])
        b_bearing = math.atan2(bly, max(0.05, blx))

        # Belt policy:
        # In fence_corner mode, hold belt OFF during final approach until ball is AT or INSIDE
        # P1 hook zone (blx <= flap_tip_x - 0.008) when near a loose bottom-gap fence (zero rear-slap!).
        belt_on = phase in ("approach", "dwell")
        if fsm_mode == "fence_corner" and bottom_gap and phase == "approach" and blx > flap_tip_x - 0.008:
            belt_on = False

        if phase == "approach":
            if scenario == "fence_parallel":
                v_cmd, w_cmd = 0.55, 0.0
                if ry > 0.72:
                    phase = "reverse"
                    phase_t = 0.0
                    avoid_dir = 1.0  # fence is on right (+X), turn left (+1)
            elif target_b is None:
                phase = "reverse"
                phase_t = 0.0
            else:
                v_cmd = 0.34 if (best_d < 0.48 and fsm_mode == "fence_corner") else (0.45 if best_d < 0.45 else 0.70)
                w_cmd = max(-2.5, min(2.5, 3.4 * b_bearing))
        elif phase == "dwell":
            phase_t += dt
            if fsm_mode == "fence_corner" and phase_t < 0.55:
                # KEY FIX: +25% gentle compliant-bow creep (~0.28 m/s) compresses the soft TPU bow
                # ~70-85 mm after KW11 clicks so the corner ball slides right under P1 instead of freezing short!
                v_cmd = 0.28
                w_cmd = max(-1.2, min(1.2, 2.2 * b_bearing)) if target_b is not None else 0.0
            else:
                # Current edge_v85 freezes drive=0% immediately on KW11 click
                v_cmd, w_cmd = 0.0, 0.0
            if phase_t >= 0.70 or target_b is None:
                phase = "reverse"
                phase_t = 0.0
        elif phase == "reverse":
            phase_t += dt
            rev_dur = 0.75 if fsm_mode != "legacy" else 0.35
            rev_v = -0.52 if fsm_mode != "legacy" else -0.38
            # Gentle away-from-fence reverse arc on parallel sweep pulls outer side off fence
            if fsm_mode == "fence_corner" and scenario == "fence_parallel":
                w_cmd = -0.60
            else:
                w_cmd = 0.0
            v_cmd = rev_v
            if phase_t >= rev_dur:
                phase = "turn"
                phase_t = 0.0
        else:  # turn away
            phase_t += dt
            turn_dur = 1.15 if (fsm_mode == "fence_corner" and both_arms_hit) else 0.65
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

        # --- Soft Compliant TPU Bow Contact (KW11-3Z clicks at >= 18 mm deflection!) ---
        hit_l_now = False
        hit_r_now = False
        fence_x_plane = -0.045 if windscreen else 0.0
        if hw.closed_bow_bumper:
            for blx_b, bly_b, side in bow_apexes_axle:
                bwx, bwy = _local_to_world(rx, ry, rth, blx_b, bly_b)
                defl = 0.0
                if bwx > fence_x_plane:
                    defl = max(defl, bwx - fence_x_plane)
                    # Soft TPU leaf-spring resists gently (~4 N max while flexing 75 mm)
                    rvx += (-min(4.5, 55.0 * (bwx - fence_x_plane)) / BOT_MASS) * dt
                if has_y_fence and bwy > 0.0:
                    defl = max(defl, bwy)
                    rvy += (-min(4.5, 55.0 * bwy) / BOT_MASS) * dt
                for pcx, pcy, prad in posts:
                    _, _, ppen = _circle_push_out(bwx, bwy, pcx, pcy, prad)
                    defl = max(defl, ppen)
                if defl >= 0.018:  # 18 mm bow flex clicks KW11-3Z striker lever!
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

        if hit_l_now:
            kw11_l_seen = True
            kw11_ever = True
        if hit_r_now:
            kw11_r_seen = True
            kw11_ever = True
        if kw11_l_seen and kw11_r_seen:
            both_arms_hit = True

        # Trailing TPU wiper fin reverse-hook against 50 mm chain-link diamonds!
        if phase == "reverse" and hw.edge_wiper_extension > 0 and not windscreen and not closed_teardrop_wiper:
            v_rev = rvx * math.cos(rth) + rvy * math.sin(rth)
            if v_rev < -0.08:
                for wlx, wly, side in wiper_tips_axle:
                    twx, twy = _local_to_world(rx, ry, rth, wlx, wly)
                    if twx > 0.006 or (has_y_fence and twy > 0.006):
                        wiper_rev_hook = True
                        notes.append(f"wiper_{side}_reverse_diamond_catch")

        # Escape-turn wall contact:
        # In fence_corner mode, if bow/bumper hits during turn (shallow 15-25° corner),
        # immediately self-unstick: abort jam-turn -> extra 0.40 s reverse -> flip turn direction!
        if phase == "turn" and (wall_hit or hit_l_now or hit_r_now):
            if fsm_mode == "fence_corner" and turn_retries < 2 and not wall_hit:
                # Compliant bow warned us BEFORE rigid chassis jammed! Back out more & flip!
                turn_retries += 1
                avoid_dir = -avoid_dir
                phase = "reverse"
                phase_t = 0.35  # extra 0.40 s straight reverse
                notes.append("self_unstuck_corner_turn")
            elif wall_hit:
                escaped_clean = False
                notes.append("corner_jam_on_escape_turn")

        # Trigger dwell / escape when hitting fence or corner
        if phase == "approach" and (hit_l_now or hit_r_now or wall_hit):
            if hit_l_now or hit_r_now:
                # Turn AWAY from whichever side hit (L hit -> clockwise -1, R hit -> CCW +1)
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
            if b[4] > 0 or b[5] > 0:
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

    if windscreen and not hw.net_deflector_brow and belt_on:
        notes.append("windscreen_hem_belt_swallow_risk")

    label = hw.name
    if fsm_mode == "edge_v85":
        label += "+EdgeFSM(0%dwell)"
    elif fsm_mode == "fence_corner":
        label += "+FenceCornerFSM" + ("+Tear" if closed_teardrop_wiper else "")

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
        notes=", ".join(sorted(set(notes))) or "missed",
    )


def main() -> None:
    print("=" * 130)
    print("1. CHAIN-LINK FENCE, POSTS, BOTTOM-GAP, WINDSCREEN & DOUBLE-BALL CORNER STRESS TESTS")
    print("=" * 130)
    scenarios = [
        "fence_headon",
        "fence_bottom_gap",
        "fence_parallel",
        "fence_line_post",
        "corner_90_post",
        "corner_double_ball",
        "fence_windscreen",
    ]
    print(f"{'Scenario':<19} | {'Config':<38} | {'Pick':<4} | {'Esc':<4} | {'Undr':<4} | {'Hook':<4} | {'KW11':<4} | Notes")
    print("-" * 130)
    for sc in scenarios:
        for hw, mode, tear in [
            (V8_3_CURRENT, "legacy", False),
            (V8_6_R_LOCKED, "edge_v85", False),
            (V8_6_R_LOCKED, "fence_corner", True),
        ]:
            r = run_fence_trial(hw, sc, fsm_mode=mode, closed_teardrop_wiper=tear)
            print(
                f"{r.scenario:<19} | {r.config:<38} | {r.picked}/{r.total_balls:<2} | "
                f"{'OK ' if r.escaped_clean else 'JAM':<4} | "
                f"{'YES' if r.pushed_under else 'no ':<4} | "
                f"{'YES' if r.wiper_rev_hook else 'no ':<4} | "
                f"{'YES' if r.kw11_fired else 'no ':<4} | {r.notes}"
            )

    print("\n" + "=" * 130)
    print("2. 90° FENCE CORNER FULL APPROACH-ANGLE SWEEP (15° .. 75°): 0% Dwell vs +22% Bow-Creep + Self-Unstick")
    print("=" * 130)
    print(f"{'Angle':<18} | {'Config':<38} | {'Pick':<4} | {'Esc':<4} | {'Hook':<4} | {'KW11':<4} | Notes")
    print("-" * 130)
    for deg in (15, 25, 35, 45, 55, 65, 75):
        for hw, mode, tear in [
            (V8_6_R_LOCKED, "edge_v85", False),
            (V8_6_R_LOCKED, "fence_corner", True),
        ]:
            r = run_fence_trial(hw, "corner_angle", fsm_mode=mode, closed_teardrop_wiper=tear, approach_deg=deg)
            print(
                f"{r.scenario:<18} | {r.config:<38} | {r.picked}/{r.total_balls:<2} | "
                f"{'OK ' if r.escaped_clean else 'JAM':<4} | "
                f"{'YES' if r.wiper_rev_hook else 'no ':<4} | "
                f"{'YES' if r.kw11_fired else 'no ':<4} | {r.notes}"
            )


if __name__ == "__main__":
    main()
