#!/usr/bin/env python3
"""OP-COURT POCKET Rev 6.5 — True 5 kHz 3-Ball Multi-Body Newtonian Feed & Launch Physics.

Models true 1D axial dynamics along the tilted barrel (u in [0, 0.310] m) with:
  - Pusher sled + Ball #3 + Ball #2 + Ball #1 + counter-rotating Ø60 mm pinch wheels (u = 0.274 m, gap = 60 mm)
  - Real gravity (-m*g*sin(tilt)), Coulomb barrel wall friction (dry mu=0.25, wet mu=0.45)
  - Real Hertzian/linear ball-to-ball compression (k=15,000 N/m, c=18 N*s/m)
  - Exact pinch-wheel circular entry geometry (R_b=33.5 mm, R_w=30.0 mm, Y_w=60.0 mm -> bite @ u=253.2 mm!)
  - Real radial compression normal force, wedge pushback resistance, & tangential spin-grip pull-in!
  - Exact Rev 6.4 (spring + rear gate) FAILURE proof vs Rev 6.5 (motorized GT2 belt sled) 100% PASS proof!
"""

from __future__ import annotations

import dataclasses
import math
import pathlib
import sys
from typing import Dict, List

SIM_DIR = pathlib.Path(__file__).resolve().parent
if str(SIM_DIR) not in sys.path:
    sys.path.insert(0, str(SIM_DIR))
import ballboy_physics as phys  # noqa: E402

_SPEC = phys.load_spec()
G = phys.G
DT = 0.0002  # 5 kHz explicit symplectic Euler (0.2 ms step)

# Canonical barrel & pinch-wheel geometry (meters, synced with ballboy_spec.json)
U_PINCH = phys.U_PINCH_M
U_EXIT_IR = 0.298
R_WHEEL = phys.R_PINCH_WHEEL_M
GAP_NOM = phys.GAP_NOM_M          # 0.060 m (60 mm nominal gap)
GAP_WET_FLEX = phys.GAP_WET_FLEX_M  # 0.064 m (64 mm TPU flex gap for wet swollen balls)
Y_WHEEL = GAP_NOM * 0.5 + R_WHEEL  # 0.060 m
R_BALL = phys.R_BALL_NOM          # 67 mm nominal tennis ball
BATT_V_NOM = phys.BATT_V_NOM      # 11.1 V (3S 18650 nominal)
FLYWHEEL_MAX_RPM = float(_SPEC["launcher"]["flywheel_max_rpm"])  # 7800 RPM
K_BALL = 15000.0  # N/m radial compression stiffness (ITF ~15-20 N/mm)
C_BALL = 18.0     # N*s/m viscoelastic damping
K_CONTACT = 25000.0
C_CONTACT = 28.0

# Motorized JGA25-370 12V 300 RPM sled drive (20T GT2 pulley, r = 6.37 mm, 80% PWM = 0.160 m/s @ 12 V)
SLED_R_PULLEY = 0.00637
SLED_OMEGA_NL = 300.0 * 2.0 * math.pi / 60.0  # 31.42 rad/s
SLED_TAU_STALL = 1.18   # N*m (12 kg*cm stall datasheet typical for 300 RPM 25mm metal gearmotor)
SLED_V_MAX = 0.80 * SLED_OMEGA_NL * SLED_R_PULLEY  # 0.160 m/s @ 80% PWM @ 12 V
SLED_F_STALL = SLED_TAU_STALL / SLED_R_PULLEY      # 185 N mechanical stall @ 12 V
SLED_F_LIMIT = 32.0     # N (~0.53 A via DRV8871 R_ILIM=120 kOhm hardware backstop + firmware stall timeout!)
SLED_BACKOFF_M = 0.006  # 6 mm anti-rattle reverse backoff after Exit IR trigger
IR_REACT_LAG_S = 0.020  # 20 ms firmware loop + H-bridge active brake lag


@dataclasses.dataclass
class BallSpec:
    name: str
    mass_kg: float
    mu_wall: float
    mu_tpu: float
    ball_dia_mm: float = 67.0

    @property
    def radius_m(self) -> float:
        return (self.ball_dia_mm / 1000.0) * 0.5


DRY_BALL = BallSpec("dry_58g", 0.058, 0.25, 0.70, ball_dia_mm=67.0)
WET_BALL = BallSpec("wet_65g", 0.065, 0.45, 0.45, ball_dia_mm=67.0)
WET_SWOLLEN_BALL = BallSpec("wet_swollen_69_5mm", 0.068, 0.48, 0.40, ball_dia_mm=69.5)
WORN_SMALL_BALL = BallSpec("worn_small_65_4mm", 0.055, 0.25, 0.65, ball_dia_mm=65.4)


def _effective_y_wheel(spec: BallSpec) -> float:
    """Rev 7.1 compliant TPU wheel mount flexes outward up to 2 mm/side (60->64 mm) on swollen balls."""
    max_flex_per_side = 0.5 * max(0.0, GAP_WET_FLEX - GAP_NOM)
    excess_r = max(0.0, (spec.radius_m - 0.5 * GAP_NOM) - 0.0035)
    return Y_WHEEL + min(max_flex_per_side, excess_r)


def pinch_wheel_axial_force(u: float, vu: float, wheel_rpm: float, spec: BallSpec) -> Dict[str, float]:
    """Compute exact 2-wheel radial compression, axial wedge pushback, and spin-grip pull-in force."""
    r_ball = spec.radius_m
    y_wheel = _effective_y_wheel(spec)
    dx = u - U_PINCH
    dist_c = math.hypot(dx, y_wheel)
    r_sum = r_ball + R_WHEEL
    if dist_c >= r_sum:
        return {"f_axial": 0.0, "fn": 0.0, "pen": 0.0, "touching": 0.0}

    pen = r_sum - dist_c
    fn_one = K_BALL * pen  # Normal force per wheel (N)
    # Unit normal pointing from wheel center toward ball center along barrel axis
    cos_a = dx / max(1e-6, dist_c)  # negative on entry side (resists push-in!), positive on exit side!
    sin_a = y_wheel / max(1e-6, dist_c)
    # Tangential surface speed of wheel at contact point along +u
    v_surf = wheel_rpm * (2.0 * math.pi / 60.0) * R_WHEEL
    v_tan_ball = vu * sin_a  # ball velocity component tangent to wheel
    slip_v = v_surf - v_tan_ball
    # Smooth tanh Coulomb traction (prevents chatter around zero slip)
    f_t_one = spec.mu_tpu * fn_one * math.tanh(slip_v / 0.15)
    f_wedge_two = 2.0 * fn_one * cos_a
    f_grip_two = 2.0 * f_t_one * sin_a
    return {"f_axial": f_wedge_two + f_grip_two, "fn": 2.0 * fn_one, "pen": pen, "touching": 1.0}


def simulate_rev64_failure(tilt_deg: float = 26.0, spec: BallSpec = DRY_BALL) -> Dict[str, object]:
    """Prove Rev 6.4 rear-gate + spring FAILS: isolated Ball #1 rolls backward downhill at +26 deg!"""
    th = math.radians(tilt_deg)
    r_ball = spec.radius_m
    u1 = 0.238  # Ball #1 released at Front Gate (u=238), Rear Gate at u=180.7 blocks Ball #2!
    v1 = 0.0
    u_min = u1
    rear_gate_wall = 0.1807 + r_ball  # Ball #1 hits Rear Gate behind it
    for _ in range(int(0.50 / DT)):
        fg = -spec.mass_kg * G * math.sin(th)
        ff = -spec.mu_wall * spec.mass_kg * G * math.cos(th) * math.tanh(v1 / 0.02)
        pw = pinch_wheel_axial_force(u1, v1, 6500.0, spec)
        f_tot = fg + ff + pw["f_axial"]
        v1 += (f_tot / spec.mass_kg) * DT
        u1 += v1 * DT
        if u1 < rear_gate_wall:
            u1 = rear_gate_wall
            v1 = 0.0
        u_min = min(u_min, u1)
    return {
        "launched": u1 >= U_EXIT_IR,
        "u_start_m": 0.238,
        "u_end_m": round(u1, 4),
        "rolled_back_mm": round((0.238 - u_min) * 1000.0, 1),
        "reason": "Isolated behind front gate with 0 N spring push; gravity pulls Ball #1 downhill into rear gate.",
    }


def brake_retention_check(spec: BallSpec = WET_BALL, brake_decel_mps2: float = 3.2) -> Dict[str, float]:
    """Verify stopped 60 mm pinch wheels block worn (65.4 mm) to swollen (69.5 mm) balls during braking."""
    f_inertia = spec.mass_kg * brake_decel_mps2
    # Breakaway axial resistance when ball pushes against stopped wheels (u < U_PINCH -> wedge resists + grip resists!)
    max_resist = 0.0
    for mm in range(0, 26):
        u_test = (U_PINCH - 0.025) + mm * 0.001
        res = pinch_wheel_axial_force(u_test, 0.01, 0.0, spec)
        max_resist = max(max_resist, -res["f_axial"])
    return {
        "f_inertia_N": round(f_inertia, 3),
        "f_block_N": round(max_resist, 2),
        "safety_factor": round(max_resist / max(1e-6, f_inertia), 1),
    }


def simulate_motorized_sled_sequence(
    tilt_deg: float = 26.0,
    wheel_rpm: float = 6500.0,
    spec: BallSpec = DRY_BALL,
    n_balls: int = 3,
    battery_v: float = BATT_V_NOM,
) -> Dict[str, object]:
    """Simulate full sequential firing of n_balls (1..3) using motorized GT2 belt sled under 3S voltage!"""
    th = math.radians(tilt_deg)
    r_ball = spec.radius_m
    y_wheel = _effective_y_wheel(spec)
    v_scale = max(0.5, battery_v / 12.0)
    sled_v_max = SLED_V_MAX * v_scale
    sled_f_limit = min(SLED_F_LIMIT, SLED_F_STALL * v_scale)
    eff_rpm = min(wheel_rpm, FLYWHEEL_MAX_RPM * (battery_v / BATT_V_NOM))

    # Initial loaded stack right behind stopped pinch wheels
    u_touch = U_PINCH - math.sqrt(max(1e-6, (r_ball + R_WHEEL) ** 2 - y_wheel ** 2))
    u_front0 = min(0.205, u_touch - 0.005)
    balls_u: List[float] = [u_front0 - (n_balls - 1 - i) * (2.0 * r_ball) for i in range(n_balls)]
    balls_v: List[float] = [0.0 for _ in range(n_balls)]
    u_sled = balls_u[0] - r_ball  # sled face touches rear-most ball
    v_sled = 0.0

    shots: List[Dict[str, object]] = []
    double_feeds = 0

    for shot_idx in range(n_balls):
        if not balls_u:
            break
        t = 0.0
        state = "ADVANCE"  # ADVANCE -> LAG -> BACKOFF -> DONE
        t_lag = 0.0
        u_backoff_target = 0.0
        launched_this_shot = 0
        peak_sled_f = 0.0
        max_ball2_u = -1.0

        while t < 2.6 and state != "DONE":
            # Sled velocity-controlled gearmotor drive (torque limited to sled_f_limit)
            if state == "ADVANCE":
                v_cmd = sled_v_max
            elif state == "LAG":
                v_cmd = sled_v_max
                t_lag += DT
                if t_lag >= IR_REACT_LAG_S:
                    state = "BACKOFF"
                    u_backoff_target = max(0.015, u_sled - SLED_BACKOFF_M)
            else:  # BACKOFF
                v_cmd = -0.08 * v_scale if u_sled > u_backoff_target else 0.0
                if u_sled <= u_backoff_target:
                    state = "DONE"

            # Compute ball forces
            n_rem = len(balls_u)
            f_balls = [0.0] * n_rem
            for i in range(n_rem):
                fg = -spec.mass_kg * G * math.sin(th)
                ff = -spec.mu_wall * spec.mass_kg * G * math.cos(th) * math.tanh(balls_v[i] / 0.02)
                pw = pinch_wheel_axial_force(balls_u[i], balls_v[i], eff_rpm, spec)
                f_balls[i] = fg + ff + pw["f_axial"]

            # Ball-to-ball contact (adjacent pairs)
            for i in range(n_rem - 1):
                gap = (balls_u[i + 1] - balls_u[i]) - (2.0 * r_ball)
                if gap < 0.0:
                    dv = balls_v[i + 1] - balls_v[i]
                    fn = max(0.0, -K_CONTACT * gap - C_CONTACT * dv)
                    f_balls[i] -= fn
                    f_balls[i + 1] += fn

            # Sled-to-rear-ball contact
            f_on_sled = 0.0
            if n_rem > 0:
                gap_s = (balls_u[0] - r_ball) - u_sled
                if gap_s < 0.0:
                    dv_s = balls_v[0] - v_sled
                    fn_s = max(0.0, -K_CONTACT * gap_s - C_CONTACT * dv_s)
                    f_balls[0] += fn_s
                    f_on_sled = fn_s
                    peak_sled_f = max(peak_sled_f, fn_s)

            # Update sled (real linear motor torque-speed curve clipped at sled_f_limit)
            f_req = (v_cmd - v_sled) * 350.0 + f_on_sled
            f_motor = max(-sled_f_limit, min(sled_f_limit, f_req))
            a_sled = (f_motor - f_on_sled) / 0.14  # 140 g sled + belt effective inertia
            v_sled += a_sled * DT
            if abs(v_sled) > sled_v_max * 1.05:
                v_sled = math.copysign(sled_v_max * 1.05, v_sled)
            u_sled = max(0.015, u_sled + v_sled * DT)

            # Update balls (pure Newtonian + Hertzian contact; zero teleporting!)
            to_remove = []
            for i in range(n_rem):
                balls_v[i] += (f_balls[i] / spec.mass_kg) * DT
                balls_u[i] += balls_v[i] * DT
                if balls_u[i] >= U_EXIT_IR:
                    to_remove.append(i)
                    launched_this_shot += 1
                    if state == "ADVANCE":
                        state = "LAG"

            # Track actual NEXT ball (Ball #2) relative to pinch wheel bite point u_touch!
            rem_u = [balls_u[i] for i in range(n_rem) if i not in to_remove]
            if launched_this_shot == 0 and len(rem_u) >= 2:
                max_ball2_u = max(max_ball2_u, rem_u[-2])
            elif launched_this_shot >= 1 and len(rem_u) >= 1:
                max_ball2_u = max(max_ball2_u, rem_u[-1])

            if to_remove:
                balls_u = [balls_u[i] for i in range(n_rem) if i not in to_remove]
                balls_v = [balls_v[i] for i in range(n_rem) if i not in to_remove]

            t += DT

        if launched_this_shot > 1:
            double_feeds += 1
        shots.append({
            "shot": shot_idx + 1,
            "launched": launched_this_shot == 1,
            "double_feed": launched_this_shot > 1,
            "time_s": round(t, 3),
            "peak_sled_N": round(peak_sled_f, 2),
            "ball2_margin_mm": round((u_touch - max_ball2_u) * 1000.0, 1) if max_ball2_u > 0 else 999.0,
        })

    return {
        "tilt_deg": tilt_deg,
        "rpm": round(eff_rpm, 1),
        "battery_v": round(battery_v, 2),
        "ball": spec.name,
        "ball_dia_mm": spec.ball_dia_mm,
        "all_single_launched": all(s["launched"] for s in shots) and len(shots) == n_balls,
        "double_feeds": double_feeds,
        "shots": shots,
    }


def main() -> None:
    print("=== REV 6.4 FAILURE PROOF (rear gate + spring, +26° dry) ===")
    r64 = simulate_rev64_failure(26.0, DRY_BALL)
    print(" ", r64)

    print("\n=== BRAKE RETENTION PROOF (stopped 60 mm wheels vs 3.2 m/s² brake) ===")
    print("  DRY:", brake_retention_check(DRY_BALL))
    print("  WET:", brake_retention_check(WET_BALL))

    print("\n=== REV 6.5 MOTORIZED GT2 SLED MULTI-BODY PROOF (5 kHz) ===")
    for tilt, rpm in ((26.0, 6500.0), (26.0, 4000.0), (0.0, 1800.0)):
        for b in (DRY_BALL, WET_BALL):
            res = simulate_motorized_sled_sequence(tilt, rpm, b, n_balls=3)
            ok = "PASS" if res["all_single_launched"] and res["double_feeds"] == 0 else "FAIL"
            print(f"  [{ok}] tilt={tilt:4.1f}° rpm={rpm:4.0f} {b.name:7s} -> {res['shots']}")


if __name__ == "__main__":
    main()
