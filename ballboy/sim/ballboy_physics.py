#!/usr/bin/env python3
"""Unified First-Principles True-SI Physics Engine for OP-COURT POCKET Rev 5 (Round 2 Hardened).

Single source of truth imported by:
  - ballboy/sim/sim_pickup_physics.py
  - ballboy/sim/sim_ballboy_match.py
  - ballboy/sim/sim_net_cluster_sweep.py
  - ballboy/cad/verify_ballboy_cad.py
  - ballboy/tools/build_3d_viewer.py

Every equation uses strict SI units (kg, m, s, N, N*m, J, rad/s, A, V) with zero
fake force multipliers, zero arbitrary velocity clamps, and zero teleport transitions.
"""

from __future__ import annotations

import dataclasses
import json
import math
import pathlib
from typing import Any, Dict, List, Optional, Tuple


SPEC_PATH = pathlib.Path(__file__).resolve().parents[1] / "protocol" / "ballboy_spec.json"


def load_spec() -> Dict[str, Any]:
    with SPEC_PATH.open("r", encoding="utf-8") as fh:
        return json.load(fh)


_SPEC = load_spec()
_HW = _SPEC["hardware"]
_LAUNCHER = _SPEC["launcher"]
_VISION = _SPEC["vision"]


# --- Canonical ITF Tennis Ball & Court Constants (SI) ---
G = 9.81                    # m/s^2
RHO_AIR = 1.225             # kg/m^3 (sea-level dry air, 15 C)
M_BALL = 0.058              # kg (ITF tennis ball mass)
R_BALL_NOM = 0.0335         # m (67.0 mm nominal; range 65.4 - 69.5 mm)
CD_BALL = 0.55              # tennis ball felt drag coefficient
E_COURT_BOUNCE = 0.73       # ITF hardcourt vertical restitution
TANG_BOUNCE_KEEP = 0.80     # hardcourt horizontal velocity retention on bounce
MU_ROLL_COURT = 0.06        # unified acrylic hardcourt rolling resistance coefficient
MU_TIRE_DRY = 0.85          # rubber tire on dry acrylic hardcourt
MU_TIRE_WET = 0.35          # wet dew surface friction
MU_TPU_GLIDE = 0.22         # smooth printed TPU 95A wing wall gliding friction

# --- Real Component Material / Stiffness Constants (SI) ---
K_WHEEL_TPU = 3500.0        # N/m (TPU 90A pinch wheel tire compliance)
K_BALL_RADIAL = 12000.0     # N/m (ITF ball slow radial compression)
K_PINCH_EFF = (K_WHEEL_TPU * K_BALL_RADIAL) / (K_WHEEL_TPU + K_BALL_RADIAL)  # 2709.7 N/m
C_PINCH = 12.0              # N*s/m
K_TPU_WING = 1200.0         # N/m (effective closed-triangle tensioned wing lateral stiffness)
C_TPU_WING = 6.0            # N*s/m
K_BARREL_WALL = 8000.0      # N/m (PETG barrel bore wall)
C_BARREL_WALL = 20.0        # N*s/m
K_NET_MESH = 80.0           # N/m (flexible lower hanging tennis net mesh)
C_NET_MESH = 3.0            # N*s/m

# --- Canonical Rev 7.1 Geometry Constants (meters, synced 1:1 with ballboy_spec.json) ---
BARREL_LEN_M = 0.310
BARREL_ID_HALF_M = (float(_HW["barrel_id_mm"]) / 1000.0) * 0.5
PIVOT_X_M = -0.016
PIVOT_Z_M = 0.0825
PIVOT_U_M = 0.050
U_PINCH_M = 0.274                 # 274 mm
U_MOUTH_M = BARREL_LEN_M          # 0.310 m
R_PINCH_WHEEL_M = (float(_HW["pinch_wheel_diameter_mm"]) / 1000.0) * 0.5  # 60 mm OD pinch wheel
GAP_NOM_M = float(_HW["pinch_gap_nominal_mm"]) / 1000.0
GAP_WET_FLEX_M = float(_HW["pinch_gap_wet_flex_mm"]) / 1000.0
Y_WHEEL_NOM_M = GAP_NOM_M * 0.5 + R_PINCH_WHEEL_M  # 0.060 m
WING_U_REAR_M = 0.280
WING_U_LATCH_M = 0.318
WING_Y_LATCH_M = 0.0655           # Physical detent peg molded on funnel_tpu!
WING_LEN_M = float(_HW["wing_len_mm"]) / 1000.0    # +84 mm ahead of 310 mm mouth -> u_tip = 394 mm
WING_U_TIP_M = U_MOUTH_M + WING_LEN_M
WING_SPAN_M = float(_HW["wing_span_mm"]) / 1000.0  # 248 mm Rev 7.1 total capture span (+-124 mm)
WING_Y_TIP_M = WING_SPAN_M * 0.5
WING_TIP_RADIUS_M = 0.003

# --- Real Drivetrain, Mass Budget & Battery Constants (synced 1:1 with ballboy_spec.json) ---
TRACK_WIDTH_M = float(_HW["track_width_mm"]) / 1000.0    # 211 mm Rev 7.1 direct-drive track
DRIVE_AXLE_X_M = float(_HW["drive_axle_x_mm"]) / 1000.0
REAR_CASTER_X_M = float(_HW["rear_caster_x_mm"]) / 1000.0
DRIVE_WHEEL_R_M = (float(_HW["wheel_diameter_mm"]) / 1000.0) * 0.5  # 65 mm OD drive wheel
BATT_V_NOM = 11.1                 # 3S 18650 high-drain nominal (Molicel P28A / Samsung 30Q, 33.3 Wh)
BATT_R_INT_OHM = 0.06             # Ohm internal resistance (3x P28A + holder + 20A BMS + XT60)
TOSS_LIMP_V = float(_LAUNCHER["toss_limp_mv"]) / 1000.0       # 10.2 V (3S 18650)
DRIVE_CUTOFF_V = float(_LAUNCHER["drive_cutoff_mv"]) / 1000.0 # 9.9 V (3S 18650)
DRIVE_RECOVER_V = float(_LAUNCHER["drive_recover_mv"]) / 1000.0  # 10.5 V
ROBOT_MASS_DRY_KG = float(_HW["dry_mass_kg"])                 # 2.25 kg Rev 7.1 dry mass
ROBOT_MASS_LOADED_KG = float(_HW["loaded_mass_kg"])           # 2.63 kg loaded
ROBOT_CG_X_LOADED_M = 0.049       # verified by CAD mass budget (~51 mm behind axle!)
ROBOT_CG_Z_LOADED_M = 0.080       # flat loaded CG_Z (~0.108 m at +26 deg launch)


@dataclasses.dataclass(frozen=True)
class DcMotorSpec:
    name: str
    v_nom: float
    rpm_no_load: float
    r_ohm: float
    kt_nm_per_a: float
    gear_eff: float = 1.0
    i_limit_a: float = 10.0
    rotor_inertia_kgm2: float = 1.2e-6


# RS-390 12V (~9,500 RPM @ 12V; 1 motor per 10A channel on Cytron MDD10A Sign-Magnitude PWM+DIR!)
MOTOR_RS390_12V = DcMotorSpec(
    name="RS-390 12V 9500RPM",
    v_nom=12.0,
    rpm_no_load=9500.0,
    r_ohm=1.60,
    kt_nm_per_a=0.0121,
    gear_eff=1.0,
    i_limit_a=10.0,
    rotor_inertia_kgm2=1.2e-6,
)

# JGA25-370 12V 1000 RPM gearmotor (DIRECT-DRIVE transverse — ZERO bevel gears, gear_eff=1.00!)
MOTOR_JGA25_370_1000 = DcMotorSpec(
    name="JGA25-370 12V 1000RPM direct-drive",
    v_nom=12.0,
    rpm_no_load=float(_HW["drive_motor_rpm"]),
    r_ohm=5.45,
    kt_nm_per_a=0.080,
    gear_eff=1.00,           # Rev 7.1 direct-drive transverse shaft -> zero bevel loss!
    i_limit_a=2.2,           # hardware-limited via DRV8871 R_ILIM=29 kOhm!
    rotor_inertia_kgm2=4.5e-5,
)


def compute_pinch_wheel_inertia_single() -> Tuple[float, float]:
    """Derive exact mass (kg) and I_zz (kg*m^2) from Rev 7 spoked_wheel_tpu:
      - 18x M8 steel hex nuts (3 stacked per 6 hex pockets @ R=20.5 mm, 5.2 g ea -> 93.6 g steel/wheel!)
      - TPU 90A body (rho_eff=950 kg/m^3, 4 walls + 60% infill): base annulus + outer rim + inner hub
      - RS-390 rotor + pulley inertia (~2.7e-6 kg*m^2)
    """
    m_ring = 18.0 * 0.0052  # 0.0936 kg (18x M8 steel hex nuts!)
    i_ring = m_ring * (0.0205 ** 2 + 0.5 * 0.0065 ** 2)  # 4.131e-5 kg*m^2 (+13% vs steel sleeve!)

    rho_tpu = 950.0
    m_base = math.pi * (0.030 ** 2 - 0.004 ** 2) * 0.016 * rho_tpu
    i_base = 0.5 * m_base * (0.030 ** 2 + 0.004 ** 2)
    m_rim = math.pi * (0.030 ** 2 - 0.026 ** 2) * 0.010 * rho_tpu
    i_rim = 0.5 * m_rim * (0.030 ** 2 + 0.026 ** 2)
    m_hub = (math.pi * (0.020 ** 2 - 0.004 ** 2) - 6.0 * math.pi * 0.0035 ** 2) * 0.010 * rho_tpu
    i_hub = 0.5 * m_hub * (0.020 ** 2 + 0.004 ** 2)
    # Subtract 6 spoke holes from base annulus (~16 mm tall at R=12.5 mm)
    m_holes_base = 6.0 * math.pi * (0.0035 ** 2) * 0.016 * rho_tpu
    i_holes_base = m_holes_base * (0.0125 ** 2 + 0.5 * 0.0035 ** 2)

    m_coupler = 0.018
    i_rot = MOTOR_RS390_12V.rotor_inertia_kgm2 + 1.5e-6
    m_tot = m_ring + m_base - m_holes_base + m_rim + m_hub + m_coupler
    i_tot = i_ring + i_base - i_holes_base + i_rim + i_hub + i_rot
    return m_tot, i_tot


PINCH_WHEEL_MASS_KG, I_PINCH_WHEEL_SINGLE = compute_pinch_wheel_inertia_single()


def drag_coeff_over_mass(ball_dia_mm: float = 67.0) -> float:
    r_b = (ball_dia_mm / 1000.0) * 0.5
    return 0.5 * RHO_AIR * CD_BALL * (math.pi * r_b * r_b) / M_BALL


def wheel_droop_ratio(i_single: float = I_PINCH_WHEEL_SINGLE) -> float:
    """Conservation of angular momentum droop for twin pinch wheels accelerating 1 ball."""
    i_tot = 2.0 * i_single
    return i_tot / (i_tot + M_BALL * (R_PINCH_WHEEL_M ** 2))


def drivetrain_limits(
    v_batt: float = BATT_V_NOM,
    mu_tire: float = MU_TIRE_DRY,
    mass_kg: float = ROBOT_MASS_LOADED_KG,
    cg_x_m: float = ROBOT_CG_X_LOADED_M,
    cg_z_m: float = ROBOT_CG_Z_LOADED_M,
) -> Dict[str, float]:
    """Derive TRUE top speed, motor+BEMF accel, grip limit, and anti-faceplant brake limit."""
    m = MOTOR_JGA25_370_1000
    v_nl_mps = (m.rpm_no_load * (v_batt / m.v_nom) / 60.0) * math.pi * (2.0 * DRIVE_WHEEL_R_M)
    f_rr = 0.04 * mass_kg * G
    # Paired load sees 2 * BATT_R_INT_OHM in series with each motor's winding resistance!
    i_stall_pair_each = min(m.i_limit_a, v_batt / (m.r_ohm + 2.0 * BATT_R_INT_OHM))
    t_stall_eff = m.kt_nm_per_a * i_stall_pair_each * m.gear_eff
    t_rr_per_wheel = (f_rr * DRIVE_WHEEL_R_M) * 0.5
    v_steady_mps = v_nl_mps * max(0.0, 1.0 - t_rr_per_wheel / max(1e-6, t_stall_eff))

    wheelbase = DRIVE_AXLE_X_M - REAR_CASTER_X_M
    w_front_frac = max(0.5, min(0.95, (cg_x_m - REAR_CASTER_X_M) / wheelbase))
    f_grip_max = mu_tire * w_front_frac * mass_kg * G
    f_motor_max = 2.0 * t_stall_eff / DRIVE_WHEEL_R_M
    a_motor_mps2 = max(0.0, (min(f_motor_max, f_grip_max) - f_rr) / mass_kg)

    # Anti-faceplant longitudinal pitch limit over forward drive axle
    a_tip_mps2 = G * max(0.0, DRIVE_AXLE_X_M - cg_x_m) / max(0.02, cg_z_m)
    a_brake_safe_mps2 = min(a_motor_mps2, 0.65 * a_tip_mps2)
    return {
        "v_no_load_mps": round(v_nl_mps, 3),
        "v_steady_mps": round(v_steady_mps, 3),
        "v_governed_max_mps": round(min(float(_HW["v_max_mps"]), v_steady_mps * 0.90), 3),
        "f_motor_max_n": round(f_motor_max, 2),
        "f_grip_max_n": round(f_grip_max, 2),
        "a_motor_mps2": round(a_motor_mps2, 2),
        "a_tip_mps2": round(a_tip_mps2, 2),
        "a_brake_safe_mps2": round(a_brake_safe_mps2, 2),
        "i_pair_stall_a": round(2.0 * i_stall_pair_each, 2),
    }


V_MAX_GOVERNED_MPS = drivetrain_limits(BATT_V_NOM, MU_TIRE_DRY)["v_governed_max_mps"]


def drive_accel_at_speed(v_mps: float, v_batt: float = BATT_V_NOM, mu_tire: float = MU_TIRE_DRY, mass_kg: float = ROBOT_MASS_LOADED_KG) -> float:
    """True JGA25-370 back-EMF-limited acceleration at current robot speed (m/s^2)."""
    m = MOTOR_JGA25_370_1000
    omega = v_mps / DRIVE_WHEEL_R_M
    ke = m.v_nom / ((m.rpm_no_load / 60.0) * 2.0 * math.pi)
    i_m = max(0.0, min(m.i_limit_a, (v_batt - ke * omega) / (m.r_ohm + 2.0 * BATT_R_INT_OHM)))
    f_m = 2.0 * (m.kt_nm_per_a * i_m * m.gear_eff) / DRIVE_WHEEL_R_M
    wheelbase = DRIVE_AXLE_X_M - REAR_CASTER_X_M
    w_front = max(0.5, min(0.95, (ROBOT_CG_X_LOADED_M - REAR_CASTER_X_M) / wheelbase))
    f_grip = mu_tire * w_front * mass_kg * G
    f_rr = 0.04 * mass_kg * G
    return (min(f_m, f_grip) - f_rr) / mass_kg


def simulate_toss_si(
    rpm_pre: float = 6500.0,
    launch_deg: float = 26.0,
    i_single: float = I_PINCH_WHEEL_SINGLE,
    slip_eff: float = 0.85,
    wind_head_mps: float = 0.0,
    ball_dia_mm: float = 67.0,
    record_trace: bool = False,
    dt_out: float = 0.02,
) -> Dict[str, Any]:
    """True SI aerodynamic drag + CAD-derived inertia droop + empirical felt-slip loss + 1-bounce trajectory."""
    r_b = (ball_dia_mm / 1000.0) * 0.5
    k_drag = drag_coeff_over_mass(ball_dia_mm)
    droop = wheel_droop_ratio(i_single)
    rpm_post = rpm_pre * droop
    v_rim_post = (rpm_post / 60.0) * math.pi * (2.0 * R_PINCH_WHEEL_M)
    v0 = slip_eff * v_rim_post

    th = math.radians(launch_deg)
    ca, sa = math.cos(th), math.sin(th)
    x_muzzle = PIVOT_X_M + (U_MOUTH_M - PIVOT_U_M) * ca
    z_muzzle = PIVOT_Z_M + (U_MOUTH_M - PIVOT_U_M) * sa

    gate_phase_s = 0.36
    x, z = x_muzzle, max(r_b, z_muzzle)
    vx, vz = v0 * ca, v0 * sa
    dt = 0.001
    t_flight = 0.0
    bounces = 0
    bounce_m = 0.0
    z_at_6_0 = None
    z_at_11_9 = None
    z_at_13_1 = None
    t_at_13_1 = None
    stop_m = 0.0
    trace: List[List[float]] = []

    if record_trace:
        n_gate = int(round(gate_phase_s / dt_out))
        for k in range(n_gate):
            f = k / max(1, n_gate)
            # Gate lifts fully to +75 deg (clears R=37 mm bore completely!)
            gate_deg = 75.0 * math.sin(min(1.0, f * 1.4) * math.pi * 0.5)
            u_front = 0.193 + f * (U_MOUTH_M - 0.193)
            adv = f * 0.067
            bx = (PIVOT_X_M + (u_front - PIVOT_U_M) * ca) * 1000.0
            bz = (PIVOT_Z_M + (u_front - PIVOT_U_M) * sa) * 1000.0
            trace.append([
                round(bx, 1), round(bz, 1),
                round((0.0585 + adv) * 1000.0, 1),
                round((0.1255 + adv) * 1000.0, 1),
                round((0.006 + adv) * 1000.0, 1),
                round(gate_deg, 1),
                round(x_muzzle, 3), round(z_muzzle, 3),
                round(k * dt_out, 3), 0.0,
            ])

    next_out_t = 0.0
    # Full 3.6 s recording for 0 deg roll so viewer shows complete gentle roll to rest!
    max_flight_s = (3.40 if launch_deg <= 1.0 else 2.20) if record_trace else 8.0
    out_stride_t = 0.03 if (record_trace and launch_deg <= 1.0) else dt_out
    steps = int(round(max_flight_s / dt))
    for _ in range(steps):
        if record_trace and t_flight + 1e-9 >= next_out_t and len(trace) < 140:
            gate_deg = max(0.0, 75.0 * (1.0 - t_flight / 0.16))
            trace.append([
                round(x * 1000.0, 1), round(z * 1000.0, 1),
                125.5, 192.5, 73.0, round(gate_deg, 1),
                round(x, 3), round(z, 3),
                round(gate_phase_s + t_flight, 3),
                round(math.hypot(vx, vz), 2),
            ])
            next_out_t += out_stride_t

        vrx = vx + wind_head_mps
        vrz = vz
        v_air = math.hypot(vrx, vrz)
        ax = -k_drag * v_air * vrx
        az = -G - k_drag * v_air * vrz
        vx += ax * dt
        vz += az * dt
        x += vx * dt
        z += vz * dt
        t_flight += dt

        if z <= r_b:
            z = r_b
            if vz < -0.35:
                bounces += 1
                if bounces == 1:
                    bounce_m = x
                vz = -vz * E_COURT_BOUNCE
                vx *= TANG_BOUNCE_KEEP
            else:
                vz = 0.0
                if vx > 0.0:
                    vx = max(0.0, vx - MU_ROLL_COURT * G * dt)
                elif vx < 0.0:
                    vx = min(0.0, vx + MU_ROLL_COURT * G * dt)
        if x >= 6.0 and z_at_6_0 is None:
            z_at_6_0 = z
        if x >= 11.885 and z_at_11_9 is None:
            z_at_11_9 = z
        if x >= 13.10 and z_at_13_1 is None:
            z_at_13_1 = z
            t_at_13_1 = t_flight
        if z <= r_b + 1e-4 and abs(vz) == 0.0 and abs(vx) < 0.04:
            stop_m = x
            if not record_trace:
                break
    if stop_m == 0.0:
        stop_m = x

    return {
        "v0_mps": round(v0, 2),
        "droop_pct": round((1.0 - droop) * 100.0, 1),
        "k_drag_per_m": round(k_drag, 5),
        "bounce_m": round(bounce_m, 2),
        "height_at_6_0m": round(z_at_6_0, 2) if z_at_6_0 is not None else None,
        "height_at_11_9m": round(z_at_11_9, 2) if z_at_11_9 is not None else None,
        "height_at_13_1m": round(z_at_13_1, 2) if z_at_13_1 is not None else None,
        "flight_time_s": round(t_at_13_1, 2) if t_at_13_1 is not None else None,
        "stop_m": round(stop_m, 2),
        "trace": trace,
    }


def _barrel_xz(u_m: float, tilt_deg: float = -8.0) -> Tuple[float, float]:
    a = math.radians(tilt_deg)
    return (
        PIVOT_X_M + (u_m - PIVOT_U_M) * math.cos(a),
        PIVOT_Z_M + (u_m - PIVOT_U_M) * math.sin(a),
    )


def simulate_pickup_si(
    name: str = "pickup",
    ball_dia_mm: float = 67.0,
    mu_wheel: float = MU_TIRE_DRY,
    y_off_mm: float = 0.0,
    ball_speed_toward_robot_mps: float = 0.0,
    robot_speed_mps: float = 0.35,
    n_existing: int = 0,
    at_net: bool = False,
    net_drag_n: float = 0.0,
    wing_len_mm: float = WING_LEN_M * 1000.0,
    rpm_in: float = 1150.0,
    flap_n: float = 0.55,
    sled_n: float = 3.50,
    closed_loop_pickup: bool = True,
    record_trace: bool = False,
    trace_stride: int = 110,
    max_time_s: float = 1.85,
) -> Dict[str, Any]:
    """True 5 kHz Newtonian SI rigid-body + RS-390 electromechanical + pack-sag pickup simulator.
    Identical geometry whether record_trace is True or False.
    """
    r_b = (ball_dia_mm / 1000.0) * 0.5
    s_latch = WING_U_LATCH_M - U_PINCH_M                       # +0.044 m
    y_latch = WING_Y_LATCH_M                                   # +0.0655 m
    s_tip = (U_MOUTH_M + wing_len_mm / 1000.0) - U_PINCH_M     # +0.112 m for 84 mm wing
    y_tip = WING_Y_TIP_M                                       # +0.110 m

    x_pinch_rel, _ = _barrel_xz(U_PINCH_M, -8.0)
    sin_tilt = math.sin(math.radians(8.0))

    # UNIFIED geometry (identical whether record_trace=True or False!)
    rx = -0.220
    net_x = 0.308
    if at_net:
        bx = net_x - r_b
    elif ball_speed_toward_robot_mps > 0.0:
        entry_gap = 0.112 if ball_speed_toward_robot_mps <= 0.65 else 0.180
        bx = rx + x_pinch_rel + entry_gap
    else:
        bx = 0.260

    by = y_off_mm / 1000.0
    bvx = -ball_speed_toward_robot_mps
    bvy = 0.0
    v_rob = robot_speed_mps if not (ball_speed_toward_robot_mps > 0.0) else 0.0

    omega_cmd = (rpm_in / 60.0) * 2.0 * math.pi
    omega_w = omega_cmd
    motor = MOTOR_RS390_12V

    dt = 0.0002
    n_steps = int(round(max_time_s / dt))

    wheel_hit = False
    captured = False
    bounced_out = False
    net_roller_snag = False
    t_capture: Optional[float] = None
    max_wheel_force_n = 0.0
    max_motor_current_a = 0.0
    min_rpm = rpm_in
    ball_net_deflect_mm = 0.0
    max_wing_net_deflect_mm = 0.0
    wheel_ang_vis = 0.0

    b1_u, b2_u, sled_u = 0.0585, 0.1255, 0.006
    bz = r_b
    trace: List[List[float]] = []

    du_w = s_tip - s_latch
    dy_w = y_tip - y_latch
    seg_len2 = du_w * du_w + dy_w * dy_w
    seg_len = math.sqrt(seg_len2)
    nx_in_w = dy_w / seg_len
    ny_in_w = -du_w / seg_len
    i_prev = 0.0

    for step in range(n_steps):
        t = step * dt
        x_pinch = rx + x_pinch_rel
        s = bx - x_pinch

        # Smooth acceleration-limited robot velocity controller (<= 3.0 m/s^2, real predictive braking!)
        if at_net:
            d_brake = (v_rob * v_rob) / (2.0 * 2.8) if v_rob > 0.0 else 0.0
            if s < -0.015:
                v_tgt = -0.22
            elif (x_pinch + R_PINCH_WHEEL_M + d_brake) >= net_x - 0.008:
                v_tgt = 0.0
            else:
                v_tgt = robot_speed_mps
        elif captured:
            v_tgt = 0.0
        else:
            v_tgt = robot_speed_mps
        dv_max = 3.0 * dt
        if v_tgt > v_rob + dv_max:
            v_rob += dv_max
        elif v_tgt < v_rob - dv_max:
            v_rob -= dv_max
        else:
            v_rob = v_tgt

        rx += v_rob * dt
        x_pinch = rx + x_pinch_rel
        s = bx - x_pinch
        vs = bvx - v_rob

        # Instantaneous net overlap & compliant TPU blade reaction (capped at 2.5 N Euler buckling!)
        inst_wing_ov_mm = 0.0
        if at_net:
            if (x_pinch + R_PINCH_WHEEL_M) > net_x - 0.003:
                net_roller_snag = True
            tip_ov = (x_pinch + s_tip) - net_x
            if tip_ov > 0.0:
                inst_wing_ov_mm = tip_ov * 1000.0
                max_wing_net_deflect_mm = max(max_wing_net_deflect_mm, inst_wing_ov_mm)
                # Compliant net/wing pushback resists forward velocity softly (capped by 2.5 N TPU buckling!)
                f_wing_buck = min(2.5, K_NET_MESH * tip_ov)
                if v_rob > 0.0:
                    v_rob = max(0.0, v_rob - (f_wing_buck / ROBOT_MASS_LOADED_KG) * dt)

        fx, fy = 0.0, 0.0

        # 1. Court rolling resistance
        spd = math.hypot(bvx, bvy)
        if spd > 1e-4:
            fr = MU_ROLL_COURT * M_BALL * G
            fx -= fr * (bvx / spd)
            fy -= fr * (bvy / spd)

        # 2. Compliant lower tennis net mesh contact
        if at_net and (bx + r_b) > net_x:
            pen_net = (bx + r_b) - net_x
            ball_net_deflect_mm = max(ball_net_deflect_mm, pen_net * 1000.0)
            fx -= max(0.0, K_NET_MESH * pen_net + C_NET_MESH * max(0.0, bvx))
        if at_net and net_drag_n > 0.0 and bx > net_x - 0.085 and bvx < -0.01:
            fx += net_drag_n

        # 3. Finite-segment TPU 95A wing contact (interior + rounded rear latch corner + rounded tip!)
        if abs(by) > 1e-5:
            sgn = 1.0 if by >= 0.0 else -1.0
            ay = abs(by)
            t_proj = max(0.0, min(1.0, ((s - s_latch) * du_w + (ay - y_latch) * dy_w) / seg_len2))
            cx = s_latch + t_proj * du_w
            cy = y_latch + t_proj * dy_w
            if 0.0 < t_proj < 1.0:
                d_in = (s - cx) * nx_in_w + (ay - cy) * ny_in_w
                if -r_b < d_in < r_b:
                    pen = r_b - d_in
                    vn = vs * nx_in_w + (sgn * bvy) * ny_in_w
                    fn = max(0.0, K_TPU_WING * pen - C_TPU_WING * vn)
                    fx += fn * nx_in_w
                    fy += fn * (sgn * ny_in_w)
                    tx_w = -du_w / seg_len
                    ty_w = -sgn * dy_w / seg_len
                    vt = vs * tx_w + bvy * ty_w
                    ft = MU_TPU_GLIDE * fn * math.tanh(-vt / 0.03)
                    fx += ft * tx_w
                    fy += ft * ty_w
            else:
                # Rounded end-cap contact at both t_proj==0.0 (latch) and t_proj==1.0 (ski tip!)
                dxw, dyw = s - cx, ay - cy
                dist = math.hypot(dxw, dyw)
                if 1e-5 < dist < (r_b + WING_TIP_RADIUS_M):
                    nx, ny = dxw / dist, dyw / dist
                    pen = (r_b + WING_TIP_RADIUS_M) - dist
                    vn = vs * nx + (sgn * bvy) * ny
                    fn = max(0.0, K_TPU_WING * pen - C_TPU_WING * vn)
                    fx += fn * nx
                    fy += fn * (sgn * ny)
                    tx_c, ty_c = -ny, sgn * nx
                    vt = vs * tx_c + bvy * ty_c
                    ft = MU_TPU_GLIDE * fn * math.tanh(-vt / 0.03)
                    fx += ft * tx_c
                    fy += ft * ty_c

        # 4. Twin 60 mm TPU 90A hex pinch wheels with real steel-rim inertia & Coulomb slip
        total_drag_torque = 0.0
        v_rim = omega_w * R_PINCH_WHEEL_M
        wheel_fn_tick = 0.0
        for sy in (-1.0, 1.0):
            ds = s
            dy = by - sy * Y_WHEEL_NOM_M
            dist = math.hypot(ds, dy)
            pen = (R_PINCH_WHEEL_M + r_b) - dist
            if pen > 0.0 and dist > 1e-5:
                wheel_hit = True
                nx, ny = ds / dist, dy / dist
                vn = vs * nx + bvy * ny
                fn = max(0.0, K_PINCH_EFF * pen - C_PINCH * vn)
                wheel_fn_tick = max(wheel_fn_tick, fn)
                max_wheel_force_n = max(max_wheel_force_n, fn)
                fx += fn * nx
                fy += fn * ny
                tx = ny if sy > 0 else -ny
                ty = -nx if sy > 0 else nx
                v_ball_t = vs * tx + bvy * ty
                f_t = mu_wheel * fn * math.tanh((v_rim - v_ball_t) / 0.05)
                fx += f_t * tx
                fy += f_t * ty
                total_drag_torque += abs(f_t) * R_PINCH_WHEEL_M

        # 5. Real RS-390 dynamics WITH battery pack R_int sag!
        v_bus = max(9.5, BATT_V_NOM - 2.0 * i_prev * BATT_R_INT_OHM)
        if closed_loop_pickup:
            err_w = omega_cmd - omega_w
            v_cmd = max(0.0, min(v_bus - 0.3, 2.2 + 0.25 * err_w))
        else:
            v_cmd = 0.22 * v_bus
        i_motor = max(0.0, min(motor.i_limit_a, (v_cmd - motor.kt_nm_per_a * omega_w) / motor.r_ohm))
        i_prev = i_motor
        max_motor_current_a = max(max_motor_current_a, i_motor)
        t_motor = motor.kt_nm_per_a * i_motor
        t_viscous = 0.003 * (omega_w / max(1.0, omega_cmd))
        omega_w = max(0.0, omega_w + ((t_motor - total_drag_torque * 0.5 - t_viscous) / I_PINCH_WHEEL_SINGLE) * dt)
        rpm_now = omega_w * 60.0 / (2.0 * math.pi)
        min_rpm = min(min_rpm, rpm_now)
        wheel_ang_vis += omega_w * dt * 0.14

        # 6. Barrel inner wall + real -8 deg ramp gravity component
        if s < -0.005:
            if abs(by) + r_b > BARREL_ID_HALF_M:
                sgn = 1.0 if by >= 0.0 else -1.0
                pen = (abs(by) + r_b) - BARREL_ID_HALF_M
                fy -= sgn * max(0.0, K_BARREL_WALL * pen + C_BARREL_WALL * (sgn * bvy))
            fx += M_BALL * G * sin_tilt

        # 7. 1-way anti-spill flap + constant-force pusher sled stack push
        if -0.055 < s < -0.020:
            fx += flap_n
        if s < -0.035 and n_existing > 0 and vs < 0.01:
            fx += sled_n + 0.15 * n_existing

        # 8. Real spring-damper backstop inside barrel at u = 0.194 m (displacement proportional to n_existing!)
        u_ball_now = U_PINCH_M + s
        if u_ball_now < 0.194:
            pen_stack = 0.194 - u_ball_now
            fx += max(0.0, 2200.0 * pen_stack - 22.0 * vs)
            comp = min(0.010, pen_stack * 0.65)
            b2_u = 0.1255 - comp * (0.8 if n_existing >= 2 else 0.0)
            b1_u = 0.0585 - comp * (0.9 if n_existing >= 1 else 0.0)
            sled_u = 0.006 - min(0.005, comp * 0.5)
        else:
            b2_u, b1_u, sled_u = 0.1255, 0.0585, 0.006

        # 9. Smooth effective-mass blend (zero sudden 3x discontinuity!)
        blend_m = max(0.0, min(1.0, (-0.025 - s) / 0.020))
        m_eff = M_BALL * (1.0 + n_existing * blend_m)
        bvx += (fx / m_eff) * dt
        bvy += (fy / m_eff) * dt
        bx += bvx * dt
        by += bvy * dt

        # Smooth continuous ramp transition into barrel axis (zero 11.44 mm Z-step!)
        if s <= 0.020:
            _, z_ramp = _barrel_xz(max(0.193, min(U_MOUTH_M, U_PINCH_M + s)), -8.0)
            z_tgt = max(r_b, z_ramp)
            w_ramp = max(0.0, min(1.0, (0.020 - s) / 0.035))
            bz = r_b * (1.0 - w_ramp) + z_tgt * w_ramp
        else:
            bz = r_b

        if not captured and s <= -0.068:
            captured = True
            t_capture = t
            if not record_trace:
                break

        if not captured and wheel_hit and s > 0.22 and vs > 0.15:
            bounced_out = True
            break

        if record_trace and step % trace_stride == 0:
            trace.append([
                round(rx * 1000.0, 1),
                round(bx * 1000.0, 1),
                round(by * 1000.0, 1),
                round(bz * 1000.0, 1),
                round(b1_u * 1000.0, 1),
                round(b2_u * 1000.0, 1),
                round(sled_u * 1000.0, 1),
                0.0,
                round(wheel_ang_vis, 2),
                round(wheel_fn_tick, 1),
                round(math.hypot(bvx, bvy), 2),
                round(t, 3),
                round(inst_wing_ov_mm, 1),
            ])

    return {
        "name": name,
        "passed": captured and not net_roller_snag and not bounced_out,
        "captured": captured,
        "bounced_out": bounced_out,
        "net_snag": net_roller_snag,
        "t_capture_s": round(t_capture, 3) if t_capture is not None else None,
        "max_wheel_force_n": round(max_wheel_force_n, 2),
        "max_motor_current_a": round(max_motor_current_a, 2),
        "min_rpm": round(min_rpm, 0),
        "ball_net_deflect_mm": round(ball_net_deflect_mm, 1),
        "wing_net_deflect_mm": round(max_wing_net_deflect_mm, 1),
        "net_deflection_mm": round(max(ball_net_deflect_mm, max_wing_net_deflect_mm), 1),
        "final_s_mm": round(s * 1000.0, 1),
        "trace": trace,
    }


if __name__ == "__main__":
    print(f"CAD pinch wheel: m={PINCH_WHEEL_MASS_KG*1000:.1f}g, I_single={I_PINCH_WHEEL_SINGLE:.3e} kg*m^2, droop={(1-wheel_droop_ratio())*100:.1f}%")
    print(f"Drivetrain dry ({BATT_V_NOM}V):", drivetrain_limits(BATT_V_NOM, MU_TIRE_DRY))
    print(f"Drivetrain wet ({BATT_V_NOM}V):", drivetrain_limits(BATT_V_NOM, MU_TIRE_WET))
    print(f"Drivetrain limp ({TOSS_LIMP_V}V):", drivetrain_limits(TOSS_LIMP_V, MU_TIRE_DRY))
    print("Toss (+26°, 6500 RPM):", {k: v for k, v in simulate_toss_si(6500, 26).items() if k != "trace"})
    print("Svc  (+26°, 4000 RPM):", {k: v for k, v in simulate_toss_si(4000, 26).items() if k != "trace"})
    print("Roll (0°, 1800 RPM):  ", {k: v for k, v in simulate_toss_si(1800, 0).items() if k != "trace"})
