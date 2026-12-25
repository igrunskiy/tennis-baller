#!/usr/bin/env python3
"""Multi-ball net-cluster pickup & wind/battery-sag ballistics sweep for OP-COURT POCKET Rev 5.

Real-physics hardened replay aligned with ballboy/sim/ballboy_physics.py:
  1. Tournament-legal park apron (0.75, ±6.85) outside the 6.40 m net post.
  2. 200 Hz nonholonomic DiffDriveSim with wheel saturation, real JGA25-370 BEMF accel/current,
     forward camera blind-spot cone (x_cam = x + 0.068 m, <= 0.150 m), and anti-faceplant brake cap.
  3. True muzzle height (0.183 m @ +26°), ITF e=0.73, μ_r=0.06, orthogonal Magnus, and world-frame net reflection.
  4. Honest plain-English quality_label bands & player-abort protection.
"""

import argparse
import json
import math
import pathlib
import sys

SIM_DIR = pathlib.Path(__file__).resolve().parent
REPO_ROOT = SIM_DIR.parents[1]
SPEC_PATH = REPO_ROOT / "ballboy" / "protocol" / "ballboy_spec.json"

sys.path.insert(0, str(SIM_DIR))
import ballboy_physics as phys  # noqa: E402
import sim_pickup_physics as pickup_sim  # noqa: E402

# Canonical physical constants (synced 1:1 with ballboy_physics.py & ballboy_spec.json)
M_BALL = phys.M_BALL         # 0.058 kg
G = phys.G                   # 9.81 m/s^2
R_BALL = phys.R_BALL_NOM     # m (67 mm nominal ITF ball)
R_WHEEL = phys.R_PINCH_WHEEL_M  # m (60 mm pinch roller)
RHO_AIR = phys.RHO_AIR       # kg/m^3
CD_BALL = phys.CD_BALL
AREA_BALL = math.pi * R_BALL * R_BALL
MU_ROLL = phys.MU_ROLL_COURT  # 0.06 unified acrylic hardcourt rolling resistance
WHEEL_MASS_G = phys.PINCH_WHEEL_MASS_KG * 1000.0
MPH_TO_MPS = 0.44704

# Court geometry (meters, net along x = 0)
COURT_HALF_LENGTH_M = 11.885
COURT_SINGLES_HALF_W_M = 4.115
COURT_DOUBLES_HALF_W_M = 5.485
NET_POST_Y_M = 6.40
SERVICE_LINE_X_M = 6.40
NET_HEIGHT_CENTER_M = 0.914
NET_HEIGHT_POST_M = 1.07

# Both net-post park aprons (v5 fast cross-net sprint: East -> West!)
PARK_X = 0.75
PARK_Y = 6.85
PARK_EAST = (PARK_X, PARK_Y)
PARK_WEST = (PARK_X, -PARK_Y)
PARK_TH = -1.65

# 200 Hz Differential-Drive limits (Rev 7.1 3S 18650 11.1 V, JGA25-370 1000 RPM direct-drive!)
DT_SIM = 0.005                   # 200 Hz
EXPORT_STRIDE = 10               # 20 Hz export
BATT_V_NOM = phys.BATT_V_NOM     # 11.1 V (3S 18650 nominal)
BATT_R_INT_OHM = phys.BATT_R_INT_OHM  # 0.06 Ohm internal resistance
DRIVE_GEAR_EFF = phys.MOTOR_JGA25_370_1000.gear_eff  # 1.00 direct-drive (zero bevel loss!)
V_MAX = phys.V_MAX_GOVERNED_MPS  # ~2.535 m/s real governed speed on 3S 18650 11.1 V
A_MAX = 3.10                     # m/s^2 peak stall (true BEMF accel drops smoothly at speed)
BRAKE_MAX = 3.20                 # m/s^2 (strictly < 6.25 m/s^2 tip-over limit -> ZERO faceplant!)
OMEGA_MAX = 6.50                 # rad/s
ALPHA_MAX = 16.0                 # rad/s^2
TRACK_W = phys.TRACK_WIDTH_M     # 0.211 m (Rev 7.1 direct-drive track from ballboy_spec.json)
WING_SPAN_M = phys.WING_SPAN_M   # 0.248 m (Rev 7.1 wing span from ballboy_spec.json)
CAM_X_OFFSET = 0.0772            # m forward of pod midpoint (Rev 7.1 lens pose)
CAM_BLIND_M = 0.150              # m blind spot range ahead of camera
TILT_SLEW_DPS = 110.0            # deg/s


def load_spec() -> dict:
    with SPEC_PATH.open("r", encoding="utf-8") as f:
        return json.load(f)


def wrap_angle(th: float) -> float:
    return math.atan2(math.sin(th), math.cos(th))


def net_catenary_height(y: float) -> float:
    """Tennis net height along x=0 (0.914 m center -> 1.07 m at 6.40 m posts)."""
    frac = min(1.0, abs(y) / NET_POST_Y_M)
    return NET_HEIGHT_CENTER_M + (NET_HEIGHT_POST_M - NET_HEIGHT_CENTER_M) * (frac * frac)


def droop_ratio(wheel_mass_g: float = WHEEL_MASS_G) -> float:
    _ = wheel_mass_g
    return phys.wheel_droop_ratio()


def rpm_to_launch_speed(rpm_pre: float, wheel_mass_g: float = WHEEL_MASS_G) -> float:
    rpm_post = rpm_pre * droop_ratio(wheel_mass_g)
    v_rim = (rpm_post / 60.0) * math.pi * (2.0 * R_WHEEL)
    return 0.85 * v_rim


def battery_state(voltage_v: float, spec: dict | None = None) -> dict:
    if spec is None:
        spec = load_spec()
    l_cfg = spec["launcher"]
    limp_v = l_cfg["toss_limp_mv"] / 1000.0     # 10.2 V (3S 18650)
    cutoff_v = l_cfg["drive_cutoff_mv"] / 1000.0  # 9.9 V (3S 18650)
    nominal_v = BATT_V_NOM                        # 11.1 V (3S 18650)
    max_rpm = float(l_cfg["flywheel_max_rpm"])
    roll_rpm = float(l_cfg["flywheel_roll_rpm"])

    limp_11v1 = voltage_v <= limp_v
    drive_cutoff = voltage_v <= cutoff_v
    sag_ratio = max(0.0, min(1.15, voltage_v / nominal_v))
    max_achievable_rpm = max_rpm * sag_ratio

    return {
        "voltage_v": round(voltage_v, 2),
        "sag_ratio": round(sag_ratio, 4),
        "max_achievable_rpm": round(max_achievable_rpm, 1),
        "limp_11v1": limp_11v1,
        "drive_cutoff": drive_cutoff,
        "toss_allowed": not limp_11v1,
        "roll_rpm_cap": roll_rpm,
    }


def _classify_quality(
    is_close_roll: bool,
    limp_forced_roll: bool,
    net_hit: bool,
    z_at_target: float | None,
    range_err_m: float,
    cross_drift_m: float,
    final_range: float,
    target_dist_m: float,
) -> str:
    if net_hit:
        return "Hits net"
    if is_close_roll or limp_forced_roll:
        if abs(range_err_m) <= 0.50:
            return "Stops on target"
        return f"Short {abs(range_err_m):.2f} m" if range_err_m < 0 else f"Overshoots {range_err_m:.2f} m"
    if z_at_target is None:
        return f"Short {max(0.1, target_dist_m - final_range):.2f} m"

    if z_at_target < 0.35:
        base = "Low shin bounce"
    elif z_at_target < 0.55:
        base = "Low knee bounce"
    elif z_at_target < 0.75:
        base = "Thigh-high bounce"
    elif z_at_target <= 1.20:
        base = "Good waist catch"
    else:
        base = "High shoulder bounce"

    if abs(range_err_m) > 0.65:
        prefix = "Short " if range_err_m < 0 else "Long "
        return prefix + base
    if abs(cross_drift_m) > 0.60:
        return "Drift " + base
    return base


def solve_rpm_for_distance(target_dist_m: float, launch_deg: float = 26.0, spec: dict | None = None) -> float:
    """Binary-search calm-air RPM for close-roll (stop on target) or 1-bounce (0.82 * target)."""
    if spec is None:
        spec = load_spec()

    if target_dist_m < spec["vision"]["toss_min_dist_m"] or launch_deg <= 0.5:
        lo = 500.0
        hi = float(spec["launcher"]["flywheel_roll_rpm"])
        for _ in range(20):
            mid = 0.5 * (lo + hi)
            res = simulate_return_shot(
                rpm_cmd=mid, launch_deg=0.0, target_dist_m=target_dist_m,
                wind_lon_mph=0.0, wind_cross_mph=0.0, battery_v=BATT_V_NOM,
                compensate_voltage=False, record_profile=False, spec=spec,
            )
            if res["final_range_m"] < target_dist_m:
                lo = mid
            else:
                hi = mid
        return round(0.5 * (lo + hi), 0)

    lo = float(spec["launcher"]["flywheel_service_rpm"])   # 4000
    hi = float(spec["launcher"]["flywheel_baseline_rpm"])  # 6500
    desired_bounce_m = 0.82 * target_dist_m
    for _ in range(18):
        mid = 0.5 * (lo + hi)
        res = simulate_return_shot(
            rpm_cmd=mid, launch_deg=launch_deg, target_dist_m=target_dist_m,
            wind_lon_mph=0.0, wind_cross_mph=0.0, battery_v=BATT_V_NOM,
            compensate_voltage=False, record_profile=False, spec=spec,
        )
        if res["bounce_m"] < desired_bounce_m:
            lo = mid
        else:
            hi = mid
    return round(0.5 * (lo + hi), 0)


def simulate_return_shot(
    rpm_cmd: float,
    launch_deg: float = 26.0,
    target_dist_m: float = 10.0,
    wind_lon_mph: float = 0.0,
    wind_cross_mph: float = 0.0,
    battery_v: float = BATT_V_NOM,
    compensate_voltage: bool = True,
    record_profile: bool = False,
    origin_xy: tuple[float, float] = (PARK_X, PARK_Y),
    yaw_rad: float = 0.0,
    spin_rpm: float = 0.0,
    spec: dict | None = None,
) -> dict:
    """3D aero + orthogonal Magnus lift + coupled bounce + real net-cord collision reflection."""
    if spec is None:
        spec = load_spec()

    batt = battery_state(battery_v, spec)
    roll_rpm = float(spec["launcher"]["flywheel_roll_rpm"])
    is_close_roll = (launch_deg <= 0.5) or (target_dist_m < spec["vision"]["toss_min_dist_m"])

    limp_forced_roll = False
    if batt["limp_11v1"] and not is_close_roll:
        limp_forced_roll = True
        is_close_roll = True
        effective_launch_deg = 0.0
        # Solve close-roll RPM capped at roll_rpm targeting the player's actual distance (clamped <= 4.5 m)
        roll_target = min(target_dist_m, 4.5)
        rpm_requested = min(roll_rpm, solve_rpm_for_distance(roll_target, 0.0, spec))
    else:
        effective_launch_deg = 0.0 if is_close_roll else launch_deg
        rpm_requested = min(roll_rpm, rpm_cmd) if is_close_roll else rpm_cmd

    if compensate_voltage:
        rpm_applied = min(rpm_requested, batt["max_achievable_rpm"])
    else:
        rpm_applied = rpm_requested * batt["sag_ratio"]

    v0 = rpm_to_launch_speed(rpm_applied)
    th = math.radians(effective_launch_deg)

    wx_air = wind_lon_mph * MPH_TO_MPS
    wy_air = wind_cross_mph * MPH_TO_MPS

    x, y, z = 0.0, 0.0, (0.110 if is_close_roll else 0.183)
    vx = v0 * math.cos(th)
    vy = 0.0
    vz = v0 * math.sin(th)
    omega_y = (spin_rpm if spin_rpm != 0.0 else (180.0 if not is_close_roll else 0.0)) * (2.0 * math.pi / 60.0)
    magnus_k = 0.00018

    ox, oy = origin_xy
    cy, sy = math.cos(yaw_rad), math.sin(yaw_rad)

    def to_world(lx: float, ly: float) -> tuple[float, float]:
        return (ox + lx * cy - ly * sy, oy + lx * sy + ly * cy)

    t = 0.0
    dt = 0.002
    bounces = 0
    bounce_m = 0.0
    bounce_ly_m = 0.0
    z_at_target = None
    y_at_target = None
    t_at_target = None
    v_at_target = None
    peak_after_bounce = 0.0
    net_hit = False

    profile_zx = [[0.0, round(z, 3)]] if record_profile else []
    profile_xy = [[0.0, 0.0]] if record_profile else []
    traj = [[0.0, round(ox, 2), round(oy, 2), round(z, 3)]] if record_profile else []

    prev_wx, prev_wy = to_world(x, y)
    for step in range(1, 4501):
        rvx = vx - wx_air
        rvy = vy - wy_air
        rvz = vz
        v_rel = math.sqrt(rvx * rvx + rvy * rvy + rvz * rvz)

        if is_close_roll and bounces >= 1 and z <= R_BALL + 1e-4:
            spd = math.hypot(vx, vy)
            if spd < 0.05:
                break
            a_roll = MU_ROLL * G
            vx -= a_roll * (vx / spd) * dt
            vy -= a_roll * (vy / spd) * dt
            vz = 0.0
            x += vx * dt
            y += vy * dt
            t += dt
        else:
            if v_rel > 1e-3:
                fd = 0.5 * RHO_AIR * CD_BALL * AREA_BALL * v_rel * v_rel
                ax = -(fd / M_BALL) * (rvx / v_rel)
                ay = -(fd / M_BALL) * (rvy / v_rel)
                az = -G - (fd / M_BALL) * (rvz / v_rel)
                # Magnus lift for backspin (scalar spin rate around -Y axis crossed with +v_rel gives +az lift!)
                a_mag_scale = magnus_k * omega_y / M_BALL
                ax += -a_mag_scale * rvz
                az += a_mag_scale * rvx
            else:
                ax, ay, az = 0.0, 0.0, -G

            vx += ax * dt
            vy += ay * dt
            vz += az * dt
            x += vx * dt
            y += vy * dt
            z += vz * dt
            t += dt

            if bounces >= 1:
                peak_after_bounce = max(peak_after_bounce, z)

            if z <= R_BALL and vz < 0.0:
                bounces += 1
                z = R_BALL
                if bounces == 1:
                    bounce_m = x
                    bounce_ly_m = y
                    if is_close_roll:
                        vz = 0.73 * abs(vz)
                        vx = 0.80 * vx
                        vy = 0.80 * vy
                        omega_y = 0.0
                    else:
                        vz = 0.73 * abs(vz)
                        vx = 0.80 * vx - 0.0005 * omega_y
                        vy = 0.80 * vy
                        omega_y *= 0.45
                else:
                    if not is_close_roll:
                        break
                    vz = 0.0

        # Real net-cord collision reflection & drop at world x = 0
        cur_wx, cur_wy = to_world(x, y)
        if prev_wx * cur_wx < 0.0 and abs(cur_wy) <= NET_POST_Y_M:
            if z < net_catenary_height(cur_wy):
                net_hit = True
                vx = -0.22 * vx
                vy = 0.35 * vy
                vz = min(vz, -0.35)
                # Reflect slightly backward along local +x step so world x doesn't stay negative
                x = max(0.0, x - 2.0 * abs(vx) * dt)
                cur_wx, cur_wy = to_world(x, y)
        prev_wx, prev_wy = cur_wx, cur_wy

        if x >= target_dist_m and z_at_target is None and not net_hit:
            z_at_target = z
            y_at_target = y
            t_at_target = t
            v_at_target = math.sqrt(vx * vx + vy * vy + vz * vz)

        # Deduplicated 20 Hz export (strictly increasing timestamps: 0.05, 0.10, ...)
        if record_profile and step % 25 == 0:
            profile_zx.append([round(x, 2), round(z, 3)])
            profile_xy.append([round(x, 2), round(y, 3)])
            traj.append([round(t, 2), round(cur_wx, 2), round(cur_wy, 2), round(z, 3)])

        if not is_close_roll and math.hypot(vx, vz) < 0.1:
            break
        if x > target_dist_m + 3.0 and not is_close_roll:
            break

    cur_wx, cur_wy = to_world(x, y)
    if record_profile and (round(t, 2) > traj[-1][0]):
        profile_zx.append([round(x, 2), round(z, 3)])
        profile_xy.append([round(x, 2), round(y, 3)])
        traj.append([round(t, 2), round(cur_wx, 2), round(cur_wy, 2), round(z, 3)])

    # Error metrics
    if is_close_roll and not limp_forced_roll:
        final_range = x
        range_err_m = final_range - target_dist_m
        cross_drift_m = y
        passed = (not net_hit) and (abs(range_err_m) <= 0.50) and (abs(cross_drift_m) <= 0.40)
    elif limp_forced_roll:
        final_range = x
        range_err_m = final_range - min(target_dist_m, 4.5)
        cross_drift_m = y
        passed = (rpm_applied <= roll_rpm + 1.0) and (effective_launch_deg == 0.0) and (final_range <= 5.0)
    else:
        desired_bounce_m = 0.82 * target_dist_m
        final_range = x
        range_err_m = bounce_m - desired_bounce_m
        cross_drift_m = bounce_ly_m if y_at_target is None else y_at_target
        passed = (
            not net_hit
            and bounces >= 1
            and z_at_target is not None
            and abs(range_err_m) <= 1.5
            and abs(cross_drift_m) <= 0.65
            and (0.35 <= z_at_target <= 1.45)
        )

    b_wx, b_wy = to_world(bounce_m, bounce_ly_m)
    t_wx, t_wy = to_world(target_dist_m, 0.0)
    quality_label = _classify_quality(
        is_close_roll, limp_forced_roll, net_hit, z_at_target,
        range_err_m, cross_drift_m, final_range, target_dist_m
    )

    return {
        "mode": "limp_roll" if limp_forced_roll else ("close_roll" if is_close_roll else "one_bounce"),
        "target_dist_m": round(target_dist_m, 2),
        "launch_deg": round(effective_launch_deg, 1),
        "rpm_cmd": round(rpm_requested, 0),
        "rpm_applied": round(rpm_applied, 0),
        "v0_mps": round(v0, 2),
        "wind_lon_mph": round(wind_lon_mph, 1),
        "wind_cross_mph": round(wind_cross_mph, 1),
        "battery_v": round(battery_v, 2),
        "limp_11v1": batt["limp_11v1"],
        "drive_cutoff": batt["drive_cutoff"],
        "limp_forced_roll": limp_forced_roll,
        "net_hit": net_hit,
        "bounces": bounces,
        "bounce_m": round(bounce_m, 2),
        "bounce_xy": [round(b_wx, 2), round(b_wy, 2)],
        "target_xy": [round(t_wx, 2), round(t_wy, 2)],
        "final_range_m": round(final_range, 2),
        "range_err_m": round(range_err_m, 2),
        "cross_drift_m": round(cross_drift_m, 2),
        "height_at_target_m": round(z_at_target, 2) if z_at_target is not None else None,
        "arrival_z_m": round(z_at_target, 2) if z_at_target is not None else None,
        "arrival_speed_mps": round(v_at_target, 2) if v_at_target is not None else None,
        "peak_after_bounce_m": round(peak_after_bounce, 2),
        "flight_time_s": round(t_at_target if t_at_target is not None else t, 2),
        "quality_label": quality_label,
        "passed": passed,
        "traj": traj,
        "profile_zx": profile_zx,
        "profile_xy": profile_xy,
    }


def simulate_net_cluster(spec: dict | None = None) -> dict:
    """Simulate 3 consecutive net-ball pickups into the 3-ball magazine (Rev 4 geometry)."""
    if spec is None:
        spec = load_spec()

    hw = spec["hardware"]
    rpm_in = float(spec["launcher"]["flywheel_intake_rpm"])
    lip_mm = 18.0
    tilt_deg = float(hw["pickup_tilt_deg"])

    ball_specs = [
        {
            "label": "Ball 1: Sagging net tape (18 mm lip, -8 deg)",
            "court_xy": [0.10, 1.35],
            "sim_kwargs": dict(
                ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=0.0, n_existing=0,
                at_net=True, net_drag_n=1.5, funnel_protrusion_mm=lip_mm, rpm_in=rpm_in,
            ),
            "pinch_gap_mm": hw["pinch_gap_nominal_mm"],
        },
        {
            "label": "Ball 2: Doubles sideline net corner",
            "court_xy": [0.25, 5.10],
            "sim_kwargs": dict(
                ball_dia_mm=67.0, mu_wheel=0.82, y_off_mm=18.0, n_existing=1,
                at_net=True, net_drag_n=0.5, funnel_protrusion_mm=lip_mm, rpm_in=rpm_in,
            ),
            "pinch_gap_mm": hw["pinch_gap_nominal_mm"],
        },
        {
            "label": "Ball 3: Wet dew ball (60->64 mm TPU pinch flex)",
            "court_xy": [0.35, -0.75],
            "sim_kwargs": dict(
                ball_dia_mm=69.5, mu_wheel=0.35, y_off_mm=10.0, n_existing=2,
                at_net=True, net_drag_n=1.0, funnel_protrusion_mm=lip_mm, rpm_in=rpm_in,
            ),
            "pinch_gap_mm": hw["pinch_gap_wet_flex_mm"],
        },
    ]

    results = []
    for b in ball_specs:
        r = pickup_sim.simulate_pickup(b["label"], record_trace=False, **b["sim_kwargs"])
        r["court_xy"] = b["court_xy"]
        r["pickup_tilt_deg"] = tilt_deg
        r["funnel_lip_mm"] = lip_mm
        r["pinch_gap_mm"] = b["pinch_gap_mm"]
        r["net_snag_mm"] = 0.0 if not r["net_snag"] else r["net_deflection_mm"]
        r["wing_tip_flex_mm"] = r.get("wing_net_deflect_mm", 0.0)
        results.append(r)

    passed_count = sum(1 for r in results if r["passed"])
    return {
        "total": len(results),
        "passed": passed_count,
        "pass_rate": round(passed_count / len(results), 4),
        "any_net_snag": any(r["net_snag"] for r in results),
        "max_wheel_force_n": max(r["max_wheel_force_n"] for r in results),
        "max_capture_s": max(r["t_capture_s"] for r in results if r["t_capture_s"] is not None),
        "balls": results,
    }


def simulate_three_returns(
    wind_lon_mph: float = 0.0,
    wind_cross_mph: float = 0.0,
    battery_v: float = BATT_V_NOM,
    origin_xy: tuple[float, float] = (PARK_X, PARK_Y),
    spec: dict | None = None,
) -> list:
    if spec is None:
        spec = load_spec()

    rpm_roll = solve_rpm_for_distance(3.5, 0.0, spec)
    rpm_6m = solve_rpm_for_distance(6.0, 26.0, spec)
    rpm_11_5m = solve_rpm_for_distance(11.5, 26.0, spec)

    return [
        simulate_return_shot(
            rpm_cmd=rpm_roll, launch_deg=0.0, target_dist_m=3.5,
            wind_lon_mph=wind_lon_mph, wind_cross_mph=wind_cross_mph,
            battery_v=battery_v, record_profile=True, origin_xy=origin_xy,
            yaw_rad=math.atan2(4.9 - origin_xy[1], 3.8 - origin_xy[0]), spec=spec,
        ),
        simulate_return_shot(
            rpm_cmd=rpm_6m, launch_deg=26.0, target_dist_m=6.0,
            wind_lon_mph=wind_lon_mph, wind_cross_mph=wind_cross_mph,
            battery_v=battery_v, record_profile=True, origin_xy=origin_xy,
            yaw_rad=math.atan2(2.2 - origin_xy[1], 6.2 - origin_xy[0]), spec=spec,
        ),
        simulate_return_shot(
            rpm_cmd=rpm_11_5m, launch_deg=26.0, target_dist_m=11.5,
            wind_lon_mph=wind_lon_mph, wind_cross_mph=wind_cross_mph,
            battery_v=battery_v, record_profile=True, origin_xy=origin_xy,
            yaw_rad=math.atan2(0.8 - origin_xy[1], 11.6 - origin_xy[0]), spec=spec,
        ),
    ]


def run_sweep(spec: dict | None = None) -> dict:
    if spec is None:
        spec = load_spec()

    wind_lons = [-5.0, -2.5, 0.0, 2.5, 5.0]
    wind_crosses = [-5.0, 0.0, 5.0]
    voltages = [12.6, 11.8, 11.1, 10.1, 9.8]

    targets = [
        (3.5, 0.0, solve_rpm_for_distance(3.5, 0.0, spec)),
        (6.0, 26.0, solve_rpm_for_distance(6.0, 26.0, spec)),
        (9.0, 26.0, solve_rpm_for_distance(9.0, 26.0, spec)),
        (11.5, 26.0, solve_rpm_for_distance(11.5, 26.0, spec)),
    ]

    all_runs, nom_runs, limp_runs = [], [], []
    for v_batt in voltages:
        for w_lon in wind_lons:
            for w_cross in wind_crosses:
                for dist_m, launch_deg, rpm_cmd in targets:
                    res = simulate_return_shot(
                        rpm_cmd=rpm_cmd, launch_deg=launch_deg, target_dist_m=dist_m,
                        wind_lon_mph=w_lon, wind_cross_mph=w_cross, battery_v=v_batt,
                        compensate_voltage=True, record_profile=False, spec=spec,
                    )
                    all_runs.append(res)
                    if res["limp_11v1"]:
                        limp_runs.append(res)
                    else:
                        nom_runs.append(res)

    nom_passed = sum(1 for r in nom_runs if r["passed"])
    limp_passed = sum(1 for r in limp_runs if r["passed"])
    one_bounce_nom = [r for r in nom_runs if r["mode"] == "one_bounce"]
    close_roll_nom = [r for r in nom_runs if r["mode"] == "close_roll"]

    return {
        "total_runs": len(all_runs),
        "nominal_runs": len(nom_runs),
        "nominal_passed": nom_passed,
        "nominal_pass_rate": round(nom_passed / len(nom_runs), 4),
        "limp_runs": len(limp_runs),
        "limp_passed": limp_passed,
        "limp_pass_rate": round(limp_passed / len(limp_runs), 4),
        "overall_pass_rate": round((nom_passed + limp_passed) / len(all_runs), 4),
        "one_bounce_max_range_err_m": round(max(abs(r["range_err_m"]) for r in one_bounce_nom), 2),
        "one_bounce_mean_range_err_m": round(sum(abs(r["range_err_m"]) for r in one_bounce_nom) / len(one_bounce_nom), 2),
        "one_bounce_max_cross_drift_m": round(max(abs(r["cross_drift_m"]) for r in one_bounce_nom), 2),
        "close_roll_max_range_err_m": round(max(abs(r["range_err_m"]) for r in close_roll_nom), 2),
        "close_roll_max_cross_drift_m": round(max(abs(r["cross_drift_m"]) for r in close_roll_nom), 2),
        "target_rpms": {str(d): int(r) for d, _, r in targets},
        "limp_11v1_inhibited_tosses": sum(1 for r in limp_runs if r["limp_forced_roll"]),
        "cutoff_10v8_count": sum(1 for r in limp_runs if r["drive_cutoff"]),
        "wind_lon_mph": wind_lons,
        "wind_cross_mph": wind_crosses,
        "voltages_v": voltages,
    }


def _interp_player_xy(pts: list[tuple[float, float, float, float, int]], t: float) -> tuple[float, float]:
    if t <= pts[0][0]:
        return (pts[0][1], pts[0][2])
    if t >= pts[-1][0]:
        return (pts[-1][1], pts[-1][2])
    for i in range(len(pts) - 1):
        t0, x0, y0, _, _ = pts[i]
        t1, x1, y1, _, _ = pts[i + 1]
        if t0 <= t <= t1:
            u = (t - t0) / max(1e-6, t1 - t0)
            return (x0 + (x1 - x0) * u, y0 + (y1 - y0) * u)
    return (pts[-1][1], pts[-1][2])


# ---------------------------------------------------------------------------
# 200 Hz Nonholonomic Differential-Drive Simulator (v3)
# ---------------------------------------------------------------------------

class DiffDriveSim:
    """Real 200 Hz diff-drive simulator with wheel saturation, exact clock, and live p_dist."""

    def __init__(self, x: float, y: float, th: float, v_oc: float = BATT_V_NOM, tilt_deg: float = 0.0,
                 player_fn=None):
        self.t = 0.0
        self.x = x
        self.y = y
        self.th = wrap_angle(th)
        self.v = 0.0
        self.w = 0.0
        self.v_oc = v_oc
        self.v_term = v_oc
        self.tilt = tilt_deg
        self.balls = 0
        self.tick = 0
        self.frames: list[dict] = []
        self.live_balls: list[list[float]] = []
        self.player_fn = player_fn  # callable(t) -> (px, py)

    def _p_dist(self) -> float:
        if self.player_fn is None:
            return 10.0
        px, py = self.player_fn(self.t)
        return math.hypot(px - self.x, py - self.y)

    def _step(self, v_cmd: float, w_cmd: float, tilt_target: float, phase: str,
              vision_hz: int, spin_i: float = 0.0, intake_on: bool = False,
              clicker: int = 0) -> None:
        # 1) Slew linear & angular velocity using REAL JGA25-370 BEMF torque-speed curve!
        v_old = self.v
        dv = v_cmd - self.v
        a_bemf = max(0.35, phys.drive_accel_at_speed(abs(self.v), self.v_term))
        max_dv = (a_bemf if abs(v_cmd) >= abs(self.v) else BRAKE_MAX) * DT_SIM
        v_cand = max(-V_MAX, min(V_MAX, self.v + max(-max_dv, min(max_dv, dv))))

        dw = w_cmd - self.w
        max_dw = ALPHA_MAX * DT_SIM
        w_cand = max(-OMEGA_MAX, min(OMEGA_MAX, self.w + max(-max_dw, min(max_dw, dw))))

        # 2) Real differential-drive wheel saturation (no +24% outer wheel cheat!)
        v_l = v_cand - 0.5 * TRACK_W * w_cand
        v_r = v_cand + 0.5 * TRACK_W * w_cand
        max_wheel = max(abs(v_l), abs(v_r))
        if max_wheel > V_MAX:
            scale = V_MAX / max_wheel
            v_l *= scale
            v_r *= scale
        self.v = 0.5 * (v_l + v_r)
        self.w = (v_r - v_l) / TRACK_W

        # 3) Real JGA25-370 torque-derived current (Kt = 0.080 N*m/A, direct-drive eff = 1.00!)
        accel_applied = abs(self.v - v_old) / DT_SIM
        m_rob = phys.ROBOT_MASS_LOADED_KG
        f_tot = 0.04 * m_rob * G + m_rob * accel_applied
        i_drive = min(4.4, (f_tot * phys.DRIVE_WHEEL_R_M) / (phys.MOTOR_JGA25_370_1000.kt_nm_per_a * DRIVE_GEAR_EFF))
        i_load = 0.15 + i_drive
        if intake_on:
            i_load += 1.80
        i_load += spin_i
        self.v_term = self.v_oc - i_load * BATT_R_INT_OHM

        # 4) Forward-mounted camera blind-spot cone (x_cam = x + 0.068*cos(th), y_cam = y + 0.068*sin(th))
        cth, sth = math.cos(self.th), math.sin(self.th)
        x_cam = self.x + CAM_X_OFFSET * cth
        y_cam = self.y + CAM_X_OFFSET * sth
        blind = 0
        for bx, by in self.live_balls:
            dx_c = bx - x_cam
            dy_c = by - y_cam
            rel_x = dx_c * cth + dy_c * sth
            if 0.0 <= rel_x <= CAM_BLIND_M and math.hypot(dx_c, dy_c) <= CAM_BLIND_M:
                blind = 1
                break

        # 5) Sample FIRST at exact clock (0.00, 0.05, 0.10...), THEN integrate state & clock
        if self.tick % EXPORT_STRIDE == 0:
            self.frames.append({
                "t": round(self.t, 2),
                "rx": round(self.x, 3),
                "ry": round(self.y, 3),
                "rth": round(self.th, 3),
                "v": round(self.v_term, 2),
                "tilt": round(self.tilt, 1),
                "balls": self.balls,
                "phase": phase,
                "vision_hz": vision_hz,
                "blind": blind,
                "clicker": clicker,
                "p_dist": round(self._p_dist(), 2),
                "b": [[round(bx, 2), round(by, 2)] for bx, by in self.live_balls],
            })

        self.th = wrap_angle(self.th + self.w * DT_SIM)
        self.x += self.v * math.cos(self.th) * DT_SIM
        self.y += self.v * math.sin(self.th) * DT_SIM

        dtilt = tilt_target - self.tilt
        max_dtilt = TILT_SLEW_DPS * DT_SIM
        self.tilt += max(-max_dtilt, min(max_dtilt, dtilt))

        self.t = round(self.t + DT_SIM, 6)
        self.tick += 1

    def hold(self, dur_s: float, phase: str, tilt_target: float, vision_hz: int = 3,
             spin_i: float = 0.0, clicker_at_start: int = 0) -> None:
        steps = max(1, int(round(dur_s / DT_SIM)))
        for k in range(steps):
            clk = clicker_at_start if k < 20 else 0
            self._step(0.0, 0.0, tilt_target, phase, vision_hz, spin_i=spin_i, clicker=clk)

    def turn_to(self, target_th: float, phase: str, tilt_target: float, vision_hz: int = 15,
                spin_i: float = 0.0) -> None:
        target_th = wrap_angle(target_th)
        for _ in range(int(4.0 / DT_SIM)):
            err = wrap_angle(target_th - self.th)
            if abs(err) < math.radians(2.0) and abs(self.w) < 0.05:
                break
            w_cmd = max(-OMEGA_MAX, min(OMEGA_MAX, 4.5 * err))
            self._step(0.0, w_cmd, tilt_target, phase, vision_hz, spin_i=spin_i)

    def drive_to(self, tx: float, ty: float, phase: str, tilt_target: float, vision_hz: int = 15,
                 stop_dist: float = 0.04, speed_cap: float = V_MAX, intake_on: bool = False,
                 pickup_idx: int | None = None, abort_dist_m: float = 0.0,
                 continue_through: bool = False) -> None:
        turn_in_place_thresh = math.radians(35.0)
        for _ in range(int(18.0 / DT_SIM)):
            # Dynamic proximity abort when player physically walks inside abort_dist_m!
            if abort_dist_m > 0.0 and self._p_dist() < abort_dist_m:
                self._step(0.0, 0.0, 0.0, "ABORT_PLAYER", 15, intake_on=False)
                continue

            dx, dy = tx - self.x, ty - self.y
            dist = math.hypot(dx, dy)
            if pickup_idx is not None and pickup_idx < len(self.live_balls):
                bx, by = self.live_balls[pickup_idx]
                rel_x = (bx - self.x) * math.cos(self.th) + (by - self.y) * math.sin(self.th)
                rel_y = -(bx - self.x) * math.sin(self.th) + (by - self.y) * math.cos(self.th)
                d_ball = math.hypot(bx - self.x, by - self.y)
                if d_ball <= 0.12 and abs(rel_y) <= 0.070 and rel_x >= 0.0:
                    self.live_balls.pop(pickup_idx)
                    self.balls += 1
                    pickup_idx = None
                    break
            elif dist <= stop_dist:
                break

            desired_th = math.atan2(dy, dx)
            err = wrap_angle(desired_th - self.th)
            if abs(err) > turn_in_place_thresh:
                v_cmd = 0.0
                w_cmd = max(-OMEGA_MAX, min(OMEGA_MAX, 5.5 * err))
            else:
                v_brake = speed_cap if continue_through else math.sqrt(max(0.0, 2.0 * BRAKE_MAX * max(0.0, dist - 0.02)))
                if pickup_idx is not None and dist < 0.55:
                    v_brake = min(v_brake, 0.85)  # real intake entry slowdown (no 2.8 m/s scoop!)
                v_align = max(0.25, math.cos(err))
                v_cmd = min(speed_cap, v_brake, speed_cap * v_align)
                w_cmd = max(-OMEGA_MAX, min(OMEGA_MAX, 4.8 * err))
            self._step(v_cmd, w_cmd, tilt_target, phase, vision_hz, intake_on=intake_on)

        if not continue_through:
            for _ in range(int(0.5 / DT_SIM)):
                if abs(self.v) < 0.03 and abs(self.w) < 0.05:
                    break
                self._step(0.0, 0.0, tilt_target, phase, vision_hz, intake_on=intake_on)


def _sample_player(id_: str, role: str, waypoints: list[tuple[float, float, float, float, int]]) -> dict:
    return {
        "id": id_,
        "role": role,
        "pts": [[round(t, 2), round(x, 2), round(y, 2), round(th, 2), int(arm)] for t, x, y, th, arm in waypoints],
    }


def _build_rally_ball(t_start: float, p0: tuple, p1: tuple, apex_z: float, dur: float,
                      stays_on_court: bool, drop_end: tuple | None = None,
                      roll_end: tuple | None = None) -> dict:
    """20 Hz rally/serve ball honoring p1[2] endpoint height, with optional net-drop + roll."""
    traj = []
    n = max(4, int(round(dur / 0.05)))
    for i in range(n + 1):
        u = i / n
        t = t_start + u * dur
        x = p0[0] + (p1[0] - p0[0]) * u
        y = p0[1] + (p1[1] - p0[1]) * u
        z_lin = (1 - u) * p0[2] + u * p1[2]
        z = z_lin + 4.0 * u * (1 - u) * max(0.0, apex_z - 0.5 * (p0[2] + p1[2]))
        traj.append([round(t, 2), round(x, 2), round(y, 2), round(z, 3)])
    t_cur = t_start + dur
    land_xy = [round(p1[0], 2), round(p1[1], 2)]

    if drop_end is not None:
        d_dur = 0.45
        dn = 9
        for j in range(1, dn + 1):
            du = j / dn
            t = t_cur + du * d_dur
            dx = p1[0] + (drop_end[0] - p1[0]) * du
            dy = p1[1] + (drop_end[1] - p1[1]) * du
            dz = p1[2] * (1.0 - du * du) + 0.034 * (du * du)
            traj.append([round(t, 2), round(dx, 2), round(dy, 2), round(dz, 3)])
        t_cur += d_dur
        p1 = (drop_end[0], drop_end[1], 0.034)
        land_xy = [round(drop_end[0], 2), round(drop_end[1], 2)]

    if roll_end is not None:
        r_dur = 0.65
        rn = 13
        for j in range(1, rn + 1):
            ru = j / rn
            t = t_cur + ru * r_dur
            rx = p1[0] + (roll_end[0] - p1[0]) * (1 - (1 - ru) ** 2)
            ry = p1[1] + (roll_end[1] - p1[1]) * (1 - (1 - ru) ** 2)
            traj.append([round(t, 2), round(rx, 2), round(ry, 2), 0.034])
        land_xy = [round(roll_end[0], 2), round(roll_end[1], 2)]

    return {"traj": traj, "land_xy": land_xy, "stays_on_court": stays_on_court}


def _pack_shot(label: str, t_launch: float, origin_xy: tuple, yaw_rad: float, shot: dict) -> dict:
    return {
        "label": label,
        "t_launch": round(t_launch, 2),
        "origin_xy": [round(origin_xy[0], 2), round(origin_xy[1], 2)],
        "yaw_rad": round(yaw_rad, 3),
        "mode": shot["mode"],
        "rpm": shot["rpm_applied"],
        "launch_deg": shot["launch_deg"],
        "bounce_m": shot["bounce_m"],
        "bounce_xy": shot["bounce_xy"],
        "target_xy": shot["target_xy"],
        "final_range_m": shot["final_range_m"],
        "range_err_m": shot["range_err_m"],
        "cross_drift_m": shot["cross_drift_m"],
        "arrival_z_m": shot["arrival_z_m"],
        "arrival_speed_mps": shot["arrival_speed_mps"],
        "peak_after_bounce_m": shot["peak_after_bounce_m"],
        "quality_label": shot["quality_label"],
        "net_hit": shot["net_hit"],
        "limp_forced_roll": shot["limp_forced_roll"],
        "traj": shot["traj"],
    }


def _scenario_metrics(frames: list[dict], balls_cleared: int) -> dict:
    """Compute exact round-trip time, peak speed, and court-clear time from 20 Hz frames."""
    moving_idx = [
        i for i, fr in enumerate(frames)
        if i > 0 and (
            math.hypot(fr["rx"] - frames[i - 1]["rx"], fr["ry"] - frames[i - 1]["ry"]) > 0.005
            or fr["phase"] not in ("WATCH", "PARKED")
        )
    ]
    if moving_idx:
        t_start = frames[moving_idx[0]]["t"]
        t_end = frames[moving_idx[-1]]["t"]
        round_trip_s = round(max(0.0, t_end - t_start), 2)
        exit_clear_s = round(t_end, 2)
    else:
        round_trip_s = 0.0
        exit_clear_s = round(frames[-1]["t"], 2)

    peak_speed = 0.0
    for i in range(1, len(frames)):
        dt = frames[i]["t"] - frames[i - 1]["t"]
        if dt > 1e-4:
            spd = math.hypot(frames[i]["rx"] - frames[i - 1]["rx"], frames[i]["ry"] - frames[i - 1]["ry"]) / dt
            if spd > peak_speed:
                peak_speed = spd

    return {
        "round_trip_s": round_trip_s,
        "peak_speed_mps": round(peak_speed, 2),
        "balls_cleared": balls_cleared,
        "net_snag_mm": 0.0,
        "exit_clear_s": exit_clear_s,
    }


def build_replay_scenarios(spec: dict | None = None) -> dict:
    """Build v5 FAST cross-net sprint 20 Hz trajectories (East -> West, zero U-turns!)."""
    if spec is None:
        spec = load_spec()

    # ------------------------------------------------------------------
    # Scenario 1: net_1ball_sprint ("1-Ball Cross-Net")
    # Starts at PARK_EAST (0.75, +6.85) -> serve clips net cord (z=0.96 m)
    # -> rolls dead to (0.45, +2.05) -> 2.8 m/s blistering East->West sprint ->
    # scoops on the fly (<=0.12 m gate) -> EXITS behind PARK_WEST (0.75, -6.85)!
    # ------------------------------------------------------------------
    fault_xy = (0.45, 2.05)
    s1_server_pts = [
        (0.0, 11.8, 1.2, 3.05, 1), (2.2, 11.8, 1.2, 3.05, 1),
        (2.4, 11.8, 1.2, 3.05, 0), (12.0, 11.8, 1.2, 3.05, 0),
    ]
    sim1 = DiffDriveSim(
        PARK_EAST[0], PARK_EAST[1], PARK_TH, v_oc=BATT_V_NOM, tilt_deg=0.0,
        player_fn=lambda t: _interp_player_xy(s1_server_pts, t),
    )
    # 1st serve clips net cord at t=0.25+0.60=0.85s, drops at 1.30s, rolls to fault_xy at 1.95s
    s1_rally = [
        _build_rally_ball(
            0.25, (11.8, 1.2, 2.55), (0.0, 1.90, 0.96), 2.55, 0.60, True,
            drop_end=(0.20, 1.97), roll_end=fault_xy,
        ),
    ]
    # Exact 0.00 s disappearance gap: hold until 1.95 s, then fault ball lives on court!
    sim1.hold(1.95, "WATCH", 0.0, vision_hz=3)
    sim1.live_balls = [list(fault_xy)]
    sim1.hold(0.15, "WATCH", 0.0, vision_hz=3)
    # Clicker tap -> FAST cross-net sprint straight through to PARK_WEST!
    sim1.hold(0.10, "DART", -8.0, vision_hz=15, clicker_at_start=2)
    sim1.drive_to(fault_xy[0], fault_xy[1], "DART", -8.0, vision_hz=15,
                  speed_cap=V_MAX, intake_on=True, pickup_idx=0, continue_through=True)
    sim1.drive_to(PARK_WEST[0], PARK_WEST[1], "CROSS_EXIT", 0.0, vision_hz=15, speed_cap=V_MAX)
    sim1.turn_to(PARK_TH, "CROSS_EXIT", 0.0, vision_hz=3)
    sim1.hold(0.20, "PARKED", 0.0, vision_hz=3)

    s1_players = [
        _sample_player("server", "Server", s1_server_pts[:3] + [(sim1.t, 11.8, 1.2, 3.05, 0)]),
        _sample_player("opp", "Receiver", [
            (0.0, -11.4, -1.0, 0.05, 0), (sim1.t, -11.4, -1.0, 0.05, 0),
        ]),
    ]

    # ------------------------------------------------------------------
    # Scenario 2: net_3ball_sweep ("3-Ball Cross-Net")
    # Starts at PARK_EAST (0.75, +6.85) -> sweeps all 3 net balls in ONE
    # blistering East -> West pass -> EXITS behind PARK_WEST (0.75, -6.85)!
    # ------------------------------------------------------------------
    s2_player_pts = [
        (0.0, 9.8, 1.6, 2.8, 1), (0.6, 9.8, 1.6, 2.8, 0), (14.0, 9.8, 1.6, 2.8, 0),
    ]
    sim2 = DiffDriveSim(
        PARK_EAST[0], PARK_EAST[1], PARK_TH, v_oc=BATT_V_NOM, tilt_deg=0.0,
        player_fn=lambda t: _interp_player_xy(s2_player_pts, t),
    )
    sim2.live_balls = [[0.28, 4.95], [0.14, 1.55], [0.32, -1.65]]
    sim2.hold(0.20, "WATCH", 0.0, vision_hz=3, clicker_at_start=2)
    sim2.drive_to(0.28, 4.95, "DART_SIDELINE", -8.0, vision_hz=15, speed_cap=V_MAX,
                  intake_on=True, pickup_idx=0, continue_through=True)
    sim2.drive_to(0.14, 1.55, "DART_NET", -8.0, vision_hz=15, speed_cap=V_MAX,
                  intake_on=True, pickup_idx=0, continue_through=True)
    sim2.drive_to(0.32, -1.65, "DART_DEW", -8.0, vision_hz=15, speed_cap=V_MAX,
                  intake_on=True, pickup_idx=0, continue_through=True)
    sim2.drive_to(PARK_WEST[0], PARK_WEST[1], "CROSS_EXIT", 0.0, vision_hz=15, speed_cap=V_MAX)
    sim2.turn_to(PARK_TH, "CROSS_EXIT", 0.0, vision_hz=3)
    sim2.hold(0.20, "PARKED", 0.0, vision_hz=3)

    s2_players = [_sample_player("player", "Player", s2_player_pts[:2] + [(sim2.t, 9.8, 1.6, 2.8, 0)])]

    # ------------------------------------------------------------------
    # Scenario 3: net_abort_retreat ("Abort & Clear")
    # Starts at PARK_EAST (0.75, +6.85), sprints toward (0.35, 2.15) ->
    # player walks inside 2.0 m mid-dart -> hard brake (3.2 m/s^2) ->
    # clears safely back to PARK_EAST (0.75, +6.85)!
    # ------------------------------------------------------------------
    s3_player_pts = [
        (0.0, 2.75, 4.45, 2.5, 0),
        (1.2, 1.35, 3.65, 2.5, 0),   # walks inside 2.0 m mid-dart -> ABORT_PLAYER!
        (2.8, 2.45, 4.30, 2.5, 0),   # steps back slightly while robot retreats safely
        (10.0, 2.45, 4.30, 2.5, 0),
    ]
    sim3 = DiffDriveSim(
        PARK_EAST[0], PARK_EAST[1], PARK_TH, v_oc=BATT_V_NOM, tilt_deg=0.0,
        player_fn=lambda t: _interp_player_xy(s3_player_pts, t),
    )
    sim3.live_balls = [[0.35, 2.15]]
    sim3.hold(0.15, "WATCH", 0.0, vision_hz=3, clicker_at_start=2)
    turn_in_place_thresh = math.radians(35.0)
    for _ in range(int(5.0 / DT_SIM)):
        if sim3._p_dist() < 2.0:
            break
        dx, dy = 0.35 - sim3.x, 2.15 - sim3.y
        err = wrap_angle(math.atan2(dy, dx) - sim3.th)
        if abs(err) > turn_in_place_thresh:
            sim3._step(0.0, max(-OMEGA_MAX, min(OMEGA_MAX, 5.5 * err)), -8.0, "DART", 15, intake_on=True)
        else:
            sim3._step(V_MAX, max(-OMEGA_MAX, min(OMEGA_MAX, 4.8 * err)), -8.0, "DART", 15, intake_on=True)
    # Hard brake & crisp ABORT_PLAYER hold (5.5 m/s^2 deceleration)
    for _ in range(int(0.75 / DT_SIM)):
        sim3._step(0.0, 0.0, 0.0, "ABORT_PLAYER", 15, intake_on=False)
    # Clean spin & fast retreat back to PARK_EAST (never crossing player!)
    sim3.drive_to(PARK_EAST[0], PARK_EAST[1], "RETREAT", 0.0, vision_hz=15, speed_cap=V_MAX)
    sim3.turn_to(PARK_TH, "RETREAT", 0.0, vision_hz=3)
    sim3.hold(0.20, "PARKED", 0.0, vision_hz=3)

    s3_players = [_sample_player("player", "Player", s3_player_pts[:3] + [(sim3.t, 2.45, 4.30, 2.5, 0)])]

    return {
        "net_1ball_sprint": {
            "title": "1-Ball Cross-Net (East → West Sprint)",
            "duration_s": round(sim1.frames[-1]["t"], 2),
            "park_xy": list(PARK_EAST),
            "exit_park_xy": list(PARK_WEST),
            "dew": False,
            "wind_mph": {"lon": 0.0, "cross": 0.0},
            "players": s1_players,
            "rally_balls": s1_rally,
            "frames": sim1.frames,
            "shots": [],
            "metrics": _scenario_metrics(sim1.frames, sim1.balls),
        },
        "net_3ball_sweep": {
            "title": "3-Ball Cross-Net (Sideline + Tape + Dew → West Exit)",
            "duration_s": round(sim2.frames[-1]["t"], 2),
            "park_xy": list(PARK_EAST),
            "exit_park_xy": list(PARK_WEST),
            "dew": True,
            "wind_mph": {"lon": 0.0, "cross": 0.0},
            "players": s2_players,
            "rally_balls": [],
            "frames": sim2.frames,
            "shots": [],
            "metrics": _scenario_metrics(sim2.frames, sim2.balls),
        },
        "net_abort_retreat": {
            "title": "Abort & Clear (<2.0 m Safety → East Apron)",
            "duration_s": round(sim3.frames[-1]["t"], 2),
            "park_xy": list(PARK_EAST),
            "exit_park_xy": list(PARK_EAST),
            "dew": False,
            "wind_mph": {"lon": 0.0, "cross": 0.0},
            "players": s3_players,
            "rally_balls": [],
            "frames": sim3.frames,
            "shots": [],
            "metrics": _scenario_metrics(sim3.frames, sim3.balls),
        },
    }


def export_replay_json(out_path: pathlib.Path) -> dict:
    spec = load_spec()
    cluster = simulate_net_cluster(spec)
    sweep = run_sweep(spec)
    scenarios = build_replay_scenarios(spec)

    payload = {
        "meta": {
            "version": 5,
            "mode": "cross_net_sprint",
            "spec_profile": spec["profile_id"],
            "display_name": spec["display_name"],
            "sample_hz": 20,
            "court": {
                "half_length_m": COURT_HALF_LENGTH_M,
                "singles_half_w_m": COURT_SINGLES_HALF_W_M,
                "doubles_half_w_m": COURT_DOUBLES_HALF_W_M,
                "net_post_y_m": NET_POST_Y_M,
                "service_line_x_m": SERVICE_LINE_X_M,
                "net_height_center_m": NET_HEIGHT_CENTER_M,
                "net_height_post_m": NET_HEIGHT_POST_M,
            },
            "robot": {
                "park_xy": [PARK_X, PARK_Y],
                "v_max_mps": V_MAX,
                "track_width_m": spec["hardware"]["track_width_mm"] / 1000.0,
                "wing_span_m": spec["hardware"]["wing_span_mm"] / 1000.0,
                "lip_mm": 18.0,
                "pickup_tilt_deg": spec["hardware"]["pickup_tilt_deg"],
                "launch_tilt_deg": spec["hardware"]["launch_tilt_deg"],
                "limp_v": spec["launcher"]["toss_limp_mv"] / 1000.0,
                "cutoff_v": spec["launcher"]["drive_cutoff_mv"] / 1000.0,
            },
        },
        "summary": {
            "cluster_pickup_pass": f"{cluster['passed']}/{cluster['total']}",
            "cluster_any_net_snag": cluster["any_net_snag"],
            "cluster_max_wheel_force_n": cluster["max_wheel_force_n"],
            "sweep_nominal_pass_rate": sweep["nominal_pass_rate"],
            "sweep_limp_pass_rate": sweep["limp_pass_rate"],
            "sweep_overall_pass_rate": sweep["overall_pass_rate"],
            "one_bounce_max_range_err_m": sweep["one_bounce_max_range_err_m"],
            "one_bounce_mean_range_err_m": sweep["one_bounce_mean_range_err_m"],
            "one_bounce_max_cross_drift_m": sweep["one_bounce_max_cross_drift_m"],
            "close_roll_max_range_err_m": sweep["close_roll_max_range_err_m"],
            "limp_11v1_inhibited_tosses": sweep["limp_11v1_inhibited_tosses"],
            "cutoff_10v8_count": sweep["cutoff_10v8_count"],
        },
        "scenarios": scenarios,
    }

    out_path.parent.mkdir(parents=True, exist_ok=True)
    with out_path.open("w", encoding="utf-8") as f:
        json.dump(payload, f, separators=(",", ":"))
    return payload


def main() -> int:
    parser = argparse.ArgumentParser(description="OP-COURT POCKET Rev 4 v4 fast net-pickup-only replay & sweep")
    parser.add_argument("--export-json", type=pathlib.Path, default=None, help="Export compact 20 Hz replay JSON")
    args = parser.parse_args()

    spec = load_spec()
    cluster = simulate_net_cluster(spec)
    sweep = run_sweep(spec)

    print(f"=== 3-Ball Net-Cluster Pickups ({cluster['passed']}/{cluster['total']} PASS) ===")
    for b in cluster["balls"]:
        tag = "PASS" if b["passed"] else "FAIL"
        print(
            f"  [{tag}] {b['name']:48s} | t={b['t_capture_s']}s | "
            f"F_max={b['max_wheel_force_n']}N | snag={b['net_snag_mm']}mm | gap={b['pinch_gap_mm']}mm"
        )

    limp_v = spec["launcher"]["toss_limp_mv"] / 1000.0
    cut_v = spec["launcher"]["drive_cutoff_mv"] / 1000.0
    print(f"\n=== Wind (-5..+5 mph) x Battery Sag (12.6..9.8 V, 3S 18650) Sweep ({sweep['total_runs']} runs) ===")
    print(f"  Nominal (>{limp_v:.1f} V): {sweep['nominal_passed']}/{sweep['nominal_runs']} ({sweep['nominal_pass_rate']*100:.1f}%)")
    print(f"  Limp (<={limp_v:.1f} V):   {sweep['limp_passed']}/{sweep['limp_runs']} ({sweep['limp_pass_rate']*100:.1f}%)")
    print(f"  Overall:           {sweep['overall_pass_rate']*100:.1f}%")
    print(
        f"  1-Bounce Err:      max={sweep['one_bounce_max_range_err_m']} m, "
        f"mean={sweep['one_bounce_mean_range_err_m']} m, "
        f"max_cross_drift={sweep['one_bounce_max_cross_drift_m']} m"
    )
    print(
        f"  Close-Roll Err:    max={sweep['close_roll_max_range_err_m']} m, "
        f"max_cross_drift={sweep['close_roll_max_cross_drift_m']} m"
    )
    print(f"  Solved RPMs:       {sweep['target_rpms']}")
    print(
        f"  Limp-home:         {sweep['limp_11v1_inhibited_tosses']} tosses downgraded to close-roll @ <={limp_v:.1f} V; "
        f"{sweep['cutoff_10v8_count']} drive-cutoff flags @ <={cut_v:.1f} V"
    )

    if args.export_json is not None:
        payload = export_replay_json(args.export_json)
        size_kb = args.export_json.stat().st_size / 1024.0
        print(f"\n=== v4 Fast Net-Pickup-Only Scenarios ({size_kb:.1f} KB) ===")
        for name, sc in payload["scenarios"].items():
            m = sc["metrics"]
            print(
                f"  {name:20s} | rt={m['round_trip_s']}s | peak={m['peak_speed_mps']}m/s | "
                f"cleared={m['balls_cleared']} | exit={m['exit_clear_s']}s | frames={len(sc['frames'])}"
            )
        print(f"Exported v4 20 Hz replay JSON to {args.export_json} ({size_kb:.1f} KB)")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
