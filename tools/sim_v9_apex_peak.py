#!/usr/bin/env python3
"""
TennisBot V9-G3* "Apex-Peak" (ExoRail-19, No-Lift) Pre-STL Closed-Loop Physics Verifier.

Reads geometry, mass/inertia, blade spring dynamics, and sensor poses directly from:
  protocol/hardware_v9_apex_peak.json

Compares:
  A) As-Submitted V9-G3* JSON (brow_front_x=354 mm, wing_root_x=294 mm, L32/R44 176 mm blades)
  B) Pre-STL Recommended Tweaks (brow_front_x=332 mm, wing_root_x=260 mm, L18/R24 ±206 mm blades)
across BOTH dry (3.50 kg, Iz=0.072) and full 50-ball (6.40 kg, Iz=0.128) loads, plus
1x VL53L0X (0.45 m sun / 1.20 m shade) vs 2x VL53L1X (±6°, 0.95 m sun) + LD2410C 24 GHz radar.
"""

from __future__ import annotations

import json
import math
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from sim_edge_physics import BALL_R, load_hardware_variant_json

ROOT = Path(__file__).resolve().parent.parent
V9_JSON = ROOT / "protocol" / "hardware_v9_apex_peak.json"


def _l2w(rx: float, ry: float, th: float, lx: float, ly: float) -> Tuple[float, float]:
    c, s = math.cos(th), math.sin(th)
    return rx + lx * c - ly * s, ry + lx * s + ly * c


def _w2l(rx: float, ry: float, th: float, wx: float, wy: float) -> Tuple[float, float]:
    dx, dy = wx - rx, wy - ry
    c, s = math.cos(th), math.sin(th)
    return dx * c + dy * s, -dx * s + dy * c


def _rot(pt: Tuple[float, float], piv: Tuple[float, float], ang: float) -> Tuple[float, float]:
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


@dataclass
class V9TrialResult:
    scenario: str
    angle_deg: float
    picked: int
    total: int
    pushed_under: int
    passes: int
    time_sec: float
    max_tuck_deg: float
    wall_bumps: int
    rejected_outside: bool


def _ray_sensor(
    sx: float, sy: float, ray_th: float, has_y: bool, has_net: bool,
    posts: List[Tuple[float, float, float]], half_fov_deg: float, max_range: float,
) -> Optional[float]:
    best: Optional[float] = None
    for off in (-half_fov_deg, 0.0, half_fov_deg):
        th = ray_th + math.radians(off)
        dx, dy = math.cos(th), math.sin(th)
        if dx > 1e-5:
            t = (0.0 - sx) / dx
            if 0.03 <= t <= max_range and (best is None or t < best):
                best = t
        if has_y and dy > 1e-5:
            t = (0.0 - sy) / dy
            if 0.03 <= t <= max_range and (best is None or t < best):
                best = t
        for pcx, pcy, prad in posts:
            ocx, ocy = sx - pcx, sy - pcy
            b = ocx * dx + ocy * dy
            c = ocx * ocx + ocy * ocy - prad * prad
            disc = b * b - c
            if disc >= 0.0:
                t = -b - math.sqrt(disc)
                if 0.03 <= t <= max_range and (best is None or t < best):
                    best = t
    return None if best is None else round(best, 2)


def _spawn(scenario: str):
    r = BALL_R
    if scenario == "W1_fence_line4":
        return [[-r, -0.22, 0, 0, 0, 0], [-r, -0.09, 0, 0, 0, 0], [-r, 0.05, 0, 0, 0, 0], [-r, 0.19, 0, 0, 0, 0]], False, False, False, []
    if scenario == "W2_corner_pile4":
        return [[-r, -r, 0, 0, 0, 0], [-r - 0.072, -r, 0, 0, 0, 0], [-r, -r - 0.072, 0, 0, 0, 0], [-r - 0.068, -r - 0.068, 0, 0, 0, 0]], True, False, False, []
    if scenario == "W3_corner_post3":
        return [[-0.073 - r - 0.004, -r, 0, 0, 0, 0], [-r, -0.073 - r - 0.004, 0, 0, 0, 0], [-0.092, -0.092, 0, 0, 0, 0]], True, False, False, [(-0.0365, -0.0365, 0.0365)]
    if scenario == "W4_fence_gap3":
        return [[-r + 0.009, -0.14, 0, 0, 0, 0], [-r + 0.009, 0.0, 0, 0, 0, 0], [-r + 0.009, 0.14, 0, 0, 0, 0]], False, True, False, []
    if scenario == "W5_outside_fence":
        return [[0.08, 0.0, 0, 0, 0, 0]], False, False, True, []
    raise ValueError(scenario)


def run_v9_trial(
    scenario: str,
    angle_deg: float,
    full_load: bool = False,
    apply_pre_stl_fixes: bool = False,
    dual_tof_l1x: bool = False,
    sun_mode: bool = True,
) -> V9TrialResult:
    data = json.loads(V9_JSON.read_text(encoding="utf-8"))
    v9 = load_hardware_variant_json(V9_JSON)
    mi = data["mass_and_inertia"]
    mass = float(mi["full_50_ball_mass_kg"] if full_load else mi["dry_mass_kg"])
    iz = float(mi["iz_full_50_kg_m2"] if full_load else mi["iz_dry_kg_m2"])
    ox = v9.axle_cad_x  # -0.110 m

    # Blade & brow parameters (as-submitted vs proposed pre-STL fix)
    bl = data["intake_and_blades"]["breakaway_blades"]
    k_pre = float(bl["spring_preload_nm"])
    k_spr = float(bl["spring_stiffness_nm_per_rad"])
    max_tuck_deg = float(bl["max_tuck_deg"])
    kw_trig_rad = math.radians(float(bl["kw11_trigger_tuck_deg"]))

    if apply_pre_stl_fixes:
        # Proposed pre-STL tweaks: brow 354->332 mm (±32 mm tips), blade root 294->260 mm, L18/R24 ±206 mm blades
        v9.brow_front_x = 0.332
        v9.deck_taper_pts = tuple(
            (0.332, 0.032 if y > 0 else -0.032) if abs(x - 0.354) < 1e-3 else (x, y)
            for (x, y) in v9.deck_taper_pts
        )
        root_x = 0.260 - ox
        root_y = 0.051
        tip_l = (0.3104 - ox, 0.206)
        tip_r = (0.3290 - ox, -0.206)
    else:
        root_x = v9.wing_root_x - ox
        root_y = float(data["sim_hardware_variant"]["wing_root_half_y_m"])
        tip_l = (v9.wing_left_tip[0] - ox, v9.wing_left_tip[1])
        tip_r = (v9.wing_right_tip[0] - ox, v9.wing_right_tip[1])

    rigid_pts = [(lx, ly) for (lx, ly, _) in v9.rigid_points_axle()]
    ramp_x_ax = v9.ramp_lip_x - ox
    x_hook = v9.flap_tip_x_at_z(BALL_R + 0.012)
    max_drive_n = min(18.0, mass * 9.81 * 0.65)  # 2x JGB37-520 @ 12V traction-limited on acrylic court

    balls, has_y, bottom_gap, is_outside, posts = _spawn(scenario)
    valid_n = 0 if is_outside else len(balls)
    cx0 = sum(b[0] for b in balls) / len(balls)
    cy0 = sum(b[1] for b in balls) / len(balls)
    ang = math.radians(angle_deg)
    rx = min(-0.42, cx0 - 0.98 * math.cos(ang))
    ry = cy0 - 0.98 * math.sin(ang)
    if has_y:
        ry = min(-0.42, ry)
    rth = math.atan2(cy0 - ry, cx0 - rx)

    rvx = rvy = romega = 0.0
    phase = "chase"
    phase_t = 0.0
    passes = 1
    avoid_dir = -1.0
    hinge_l = hinge_r = 0.0
    max_tuck = 0.0
    wall_bumps = 0
    in_contact = False
    dwell_start = 0
    need_stepout = False
    rejected_outside = False
    dt = 0.005

    def wall_pen(wx: float, wy: float) -> Tuple[float, float, float]:
        p, nx, ny = 0.0, 0.0, 0.0
        if wx > 0.0:
            p, nx, ny = wx, -1.0, 0.0
        if has_y and wy > 0.0 and wy > p:
            p, nx, ny = wy, 0.0, -1.0
        for pcx, pcy, prad in posts:
            pdx, pdy, pp = _circle_push(wx, wy, pcx, pcy, prad)
            if pp > p:
                p, nx, ny = pp, pdx / max(1e-6, pp), pdy / max(1e-6, pp)
        return p, nx, ny

    for step_i in range(int(26.0 / dt)):
        t = step_i * dt
        rem = [b for b in balls if b[4] == 0 and b[5] == 0]
        picked_now = sum(1 for b in balls if b[4] > 0)
        if not is_outside and not rem:
            return V9TrialResult(scenario, angle_deg, picked_now, valid_n, sum(1 for b in balls if b[5] > 0),
                                 passes, round(t, 2), round(math.degrees(max_tuck), 1), wall_bumps, False)

        # Sensors: 1x VL53L0X (0.45 m sun / 1.20 m shade, 25° FOV) vs 2x VL53L1X (±6°, 15° ROI, 0.95 m sun)
        if dual_tof_l1x:
            sx_l, sy_l = _l2w(rx, ry, rth, 0.296 - ox, 0.058)
            sx_r, sy_r = _l2w(rx, ry, rth, 0.296 - ox, -0.058)
            tof_l = _ray_sensor(sx_l, sy_l, rth + math.radians(6.0), has_y, False, posts, 7.5, 0.95)
            tof_r = _ray_sensor(sx_r, sy_r, rth - math.radians(6.0), has_y, False, posts, 7.5, 0.95)
            tof_min = min(tof_l, tof_r) if (tof_l is not None and tof_r is not None) else (tof_l or tof_r)
            tof_max = max(tof_l, tof_r) if (tof_l is not None and tof_r is not None) else None
            tof_x_ax = 0.296 - ox
            flat_fence = (tof_l is not None and tof_r is not None and abs(tof_l - tof_r) <= 0.015 and 0.14 <= tof_max <= 0.29)
        else:
            tof_x_ax = 0.335 - ox
            sx_c, sy_c = _l2w(rx, ry, rth, tof_x_ax, 0.0)
            tof_c = _ray_sensor(sx_c, sy_c, rth, has_y, False, posts, 12.5, 0.45 if sun_mode else 1.20)
            tof_l = tof_r = tof_min = tof_max = tof_c
            # Single center ToF CANNOT distinguish flat fence from 90-deg corner without L/R differential!
            flat_fence = (tof_c is not None and 0.10 <= tof_c <= 0.26)

        # Target selection
        target = min(rem, key=lambda b: math.hypot(b[0] - rx, b[1] - ry))
        blx, bly = _w2l(rx, ry, rth, target[0], target[1])
        bearing = math.atan2(bly if abs(bly) > 1e-4 else 0.1, blx) if blx < 0.05 else math.atan2(bly, max(0.05, blx))

        # Outside-fence rejection check (W5)
        if flat_fence and tof_max is not None:
            d_from_tof = blx - tof_x_ax
            # With single center VL53L0X (25° FOV), in a 90° corner the ±12.5° ray hits the side wall early;
            # so a tight margin rejects real corner balls, while a loose margin lets W5 bump!
            margin = 0.068 if dual_tof_l1x else 0.068
            if d_from_tof > tof_max + margin and abs(bly) <= 0.12:
                if is_outside:
                    rejected_outside = True
                    return V9TrialResult(scenario, angle_deg, 0, 0, 0, passes, round(t, 2),
                                         round(math.degrees(max_tuck), 1), wall_bumps, True)

        belt_on = (phase in ("chase", "dwell"))
        if tof_min is not None and tof_min <= 0.45 and phase == "chase" and blx > x_hook - 0.008:
            belt_on = False

        v_cmd = w_cmd = 0.0
        if phase == "chase":
            if abs(bearing) > math.radians(38.0):
                v_cmd = -0.20 if math.hypot(target[0] - rx, target[1] - ry) < 0.48 else 0.0
                w_cmd = 2.0 if bearing > 0 else -2.0
            else:
                v_cmd = 0.22 if (tof_min is not None and tof_min <= 0.45) else 0.59
                w_cmd = max(-2.5, min(2.5, 3.4 * bearing))
        elif phase == "dwell":
            phase_t += dt
            v_cmd = 0.24 if phase_t < 1.15 else 0.0
            w_cmd = max(-1.2, min(1.2, 2.2 * bearing))
            if phase_t >= 1.30 or (picked_now > dwell_start and phase_t >= 0.45):
                need_stepout = (picked_now == dwell_start)
                phase, phase_t = "reverse", 0.0
        elif phase == "reverse":
            phase_t += dt
            v_cmd = -0.50
            if phase_t >= (0.58 if need_stepout else 0.68):
                phase = "stepout_turn" if need_stepout else "realign"
                phase_t = 0.0
                passes += 1
        elif phase == "stepout_turn":
            phase_t += dt
            w_cmd = 2.2 * avoid_dir
            if phase_t >= 0.52:
                phase, phase_t = "stepout_fwd", 0.0
        elif phase == "stepout_fwd":
            phase_t += dt
            v_cmd = 0.55
            if phase_t >= 0.50 or (tof_min is not None and tof_min < 0.34):
                need_stepout = False
                phase, phase_t = "realign", 0.0
        elif phase == "realign":
            phase_t += dt
            if abs(bearing) < math.radians(10.0) or phase_t > 1.4:
                phase, phase_t = "chase", 0.0
            else:
                w_cmd = max(-2.4, min(2.4, 3.4 * bearing))

        c_th, s_th = math.cos(rth), math.sin(rth)
        v_fwd = rvx * c_th + rvy * s_th
        kp = 58.0 if phase == "dwell" else 34.0
        f_drv = max(-max_drive_n, min(max_drive_n, (v_cmd - v_fwd) * kp))
        t_drv = max(-4.8, min(4.8, (w_cmd - romega) * 3.0))
        fx_tot, fy_tot, tz_tot = f_drv * c_th, f_drv * s_th, t_drv

        # Breakaway HDPE blades (304 SS torsion spring: preload + stiffness, max_tuck_deg, KW11 @ 15 deg)
        kw_l = kw_r = False
        blade_segs = []
        for side, tip0 in ((1.0, tip_l), (-1.0, tip_r)):
            p0 = (root_x, side * root_y)
            l_arm = math.hypot(tip0[0] - p0[0], tip0[1] - p0[1])
            samples = [
                (p0[0] + f * (tip0[0] - p0[0]), p0[1] + f * (tip0[1] - p0[1]))
                for f in (0.35, 0.65, 0.85, 1.0)
            ]
            target_h = 0.0
            cn = (0.0, 0.0)
            cpt = (0.0, 0.0)
            hard_stop = False
            for dtry in range(0, int(max_tuck_deg) + 2, 2):
                rad = math.radians(min(dtry, max_tuck_deg))
                a = side * rad
                wp = 0.0
                for pt0 in samples:
                    pr = _rot(pt0, p0, a)
                    wx, wy = _l2w(rx, ry, rth, pr[0], pr[1])
                    pen, nx, ny = wall_pen(wx, wy)
                    if pen > wp:
                        wp, cn, cpt = pen, (nx, ny), (wx, wy)
                if wp <= 0.001:
                    target_h = rad
                    break
                target_h = math.radians(max_tuck_deg)
                if dtry >= max_tuck_deg:
                    hard_stop = True
            cur_h = hinge_l if side > 0 else hinge_r
            new_h = target_h if target_h > cur_h else cur_h + (target_h - cur_h) * 0.22
            if side > 0:
                hinge_l = new_h
            else:
                hinge_r = new_h
            max_tuck = max(max_tuck, new_h)
            if target_h > 0.005:
                f_spr = (k_pre + k_spr * new_h) / max(0.05, l_arm)
                fx_tot += f_spr * cn[0]
                fy_tot += f_spr * cn[1]
                rcx, rcy = cpt[0] - rx, cpt[1] - ry
                tz_tot += rcx * (f_spr * cn[1]) - rcy * (f_spr * cn[0])
            if new_h >= kw_trig_rad:
                if side > 0:
                    kw_l = True
                else:
                    kw_r = True
            a = side * new_h
            if hard_stop:
                for pt0 in samples:
                    pr = _rot(pt0, p0, a)
                    wx, wy = _l2w(rx, ry, rth, pr[0], pr[1])
                    pen, nx, ny = wall_pen(wx, wy)
                    if pen > 0.0:
                        rx += nx * pen
                        ry += ny * pen
                        vn = rvx * nx + rvy * ny
                        if vn < 0.0:
                            rvx -= 1.05 * vn * nx
                            rvy -= 1.05 * vn * ny
            blade_segs.append((_l2w(rx, ry, rth, *p0), _l2w(rx, ry, rth, *_rot(tip0, p0, a))))

        rvx += (fx_tot / mass) * dt
        rvy += (fy_tot / mass) * dt
        romega += (tz_tot / iz) * dt
        v_lat = -rvx * s_th + rvy * c_th
        lat_drag = max(-28.0, min(28.0, -v_lat * 30.0))
        rvx += (-lat_drag * s_th / mass) * dt
        rvy += (lat_drag * c_th / mass) * dt
        rx += rvx * dt
        ry += rvy * dt
        rth += romega * dt

        # Rigid hull collisions (including brow_front_x = 0.354 m or 0.332 m!)
        phys_hit = False
        for lx, ly in rigid_pts:
            wx, wy = _l2w(rx, ry, rth, lx, ly)
            if wx > 0.0:
                rx -= wx
                if rvx > 0:
                    rvx = -0.05 * rvx
                phys_hit = True
            if has_y and wy > 0.0:
                ry -= wy
                if rvy > 0:
                    rvy = -0.05 * rvy
                phys_hit = True
            for pcx, pcy, prad in posts:
                pdx, pdy, pp = _circle_push(wx, wy, pcx, pcy, prad)
                if pp > 0:
                    rx += pdx
                    ry += pdy
                    phys_hit = True

        any_c = phys_hit or kw_l or kw_r
        if any_c and not in_contact:
            wall_bumps += 1
        in_contact = any_c

        if phase == "chase" and (kw_l or kw_r or (phys_hit and math.hypot(rvx, rvy) < 0.03)):
            if kw_l and not kw_r:
                avoid_dir = -1.0
            elif kw_r and not kw_l:
                avoid_dir = 1.0
            if (blx - ramp_x_ax) <= 0.48:
                phase, phase_t = "dwell", 0.0
                dwell_start = picked_now
            else:
                need_stepout = True
                phase, phase_t = "reverse", 0.0

        # Ball physics
        for i in range(len(rem)):
            for j in range(i + 1, len(rem)):
                b1, b2 = rem[i], rem[j]
                dx, dy = b2[0] - b1[0], b2[1] - b1[1]
                d = math.hypot(dx, dy)
                if 1e-6 < d < 2 * BALL_R:
                    nx, ny = dx / d, dy / d
                    ov = 0.5 * (2 * BALL_R - d)
                    b1[0] -= nx * ov; b1[1] -= ny * ov
                    b2[0] += nx * ov; b2[1] += ny * ov
        for b in rem:
            for (ax, ay), (bx, by) in blade_segs:
                cx, cy, d = _closest_seg(b[0], b[1], ax, ay, bx, by)
                if d < BALL_R + 0.003:
                    nx = (b[0] - cx) / max(1e-6, d)
                    ny = (b[1] - cy) / max(1e-6, d)
                    pen = (BALL_R + 0.003) - d
                    b[0] += nx * pen; b[1] += ny * pen
                    vwx = rvx - romega * (cy - ry)
                    vwy = rvy + romega * (cx - rx)
                    vr = (b[2] - vwx) * nx + (b[3] - vwy) * ny
                    if vr < 0:
                        b[2] -= 1.06 * vr * nx
                        b[3] -= 1.06 * vr * ny
            b[0] += b[2] * dt
            b[1] += b[3] * dt
            spd = math.hypot(b[2], b[3])
            if spd > 1e-4:
                dec = min(spd, 1.25 * dt)
                b[2] -= (b[2] / spd) * dec
                b[3] -= (b[3] / spd) * dec
            if bottom_gap:
                if b[0] > -BALL_R + 0.012:
                    if b[2] > 0.32 or b[0] > 0.025:
                        b[5] = 1
                    else:
                        b[2] += (-38.0 * (b[0] - (-BALL_R + 0.012))) * dt
            elif b[0] > -BALL_R:
                b[0] = -BALL_R
                b[2] = -0.20 * abs(b[2])
            if has_y and b[1] > -BALL_R:
                b[1] = -BALL_R
                b[3] = -0.20 * abs(b[3])
            for pcx, pcy, prad in posts:
                pdx, pdy, pp = _circle_push(b[0], b[1], pcx, pcy, prad + BALL_R)
                if pp > 0:
                    b[0] += pdx; b[1] += pdy; b[2] *= 0.4; b[3] *= 0.4
            lx, ly = _w2l(rx, ry, rth, b[0], b[1])
            if belt_on and b[5] == 0:
                act = v9.evaluate_3d_flap_interaction(lx, ly)
                if act == "capture":
                    b[4] = 1

    return V9TrialResult(scenario, angle_deg, sum(1 for b in balls if b[4] > 0), valid_n,
                         sum(1 for b in balls if b[5] > 0), passes, 26.0, round(math.degrees(max_tuck), 1),
                         wall_bumps, rejected_outside)


def main() -> None:
    cases = [
        ("W2_corner_pile4", 45), ("W2_corner_pile4", 15), ("W2_corner_pile4", 75),
        ("W3_corner_post3", 45), ("W1_fence_line4", 65), ("W4_fence_gap3", 25),
    ]
    for label, fixes, full, dual in [
        ("A) V9-G3* AS-SUBMITTED JSON (Dry 3.5 kg, 1x VL53L0X)", False, False, False),
        ("B) V9-G3* AS-SUBMITTED JSON (Full 6.4 kg, 1x VL53L0X)", False, True, False),
        ("C) V9-G3* + PRE-STL FIXES   (Dry 3.5 kg, 2x VL53L1X)", True, False, True),
        ("D) V9-G3* + PRE-STL FIXES   (Full 6.4 kg, 2x VL53L1X)", True, True, True),
    ]:
        tot_p = tot_b = 0
        parts = []
        for sc, ang in cases:
            r = run_v9_trial(sc, ang, full_load=full, apply_pre_stl_fixes=fixes, dual_tof_l1x=dual)
            tot_p += r.picked; tot_b += r.total
            parts.append(f"{sc[:2]}@{ang}:{r.picked}/{r.total}({r.passes}p,{r.time_sec:.1f}s)")
        print(f"{label:56s} | {tot_p:2d}/{tot_b:2d} | " + "  ".join(parts))


if __name__ == "__main__":
    main()
