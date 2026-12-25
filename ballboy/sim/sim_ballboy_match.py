#!/usr/bin/env python3
"""Closed-loop match, aerodynamic toss, and 2-hour battery simulator for OP-COURT POCKET."""

import ctypes
import math
import pathlib
import subprocess
import sys

SIM_DIR = pathlib.Path(__file__).resolve().parent
REPO_ROOT = SIM_DIR.parents[1]
CORE_DIR = REPO_ROOT / "ballboy" / "core"
BUILD_DIR = CORE_DIR / "build"
LIB_PATH = BUILD_DIR / "libballboy.so"

if str(SIM_DIR) not in sys.path:
    sys.path.insert(0, str(SIM_DIR))
import ballboy_physics as phys  # noqa: E402

# Rev 7.1 intake cone geometry from ballboy/protocol/ballboy_spec.json
WING_SPAN_M = phys.WING_SPAN_M          # 0.248 m (248 mm)
WING_HALF_M = WING_SPAN_M * 0.5         # 0.124 m (+-124 mm)
INTAKE_REACH_M = 0.14                   # <= 0.14 m ahead of nose

# Enum constants mirrored from ballboy/core/include/ballboy/ballboy_brain.hpp
MODE_MATCH_SAFE = 0
MODE_PRACTICE_AUTO = 1

PHASE_PARKED_WATCH = 0
PHASE_DART_OUT = 1
PHASE_SCOOP_NET = 2
PHASE_RETURN_PARK = 3
PHASE_AIM_PLAYER = 4
PHASE_SPINUP_TOSS = 5
PHASE_WARM_HOLD = 6
PHASE_PAUSED = 7
PHASE_FAULT = 8

REMOTE_NONE = 0
REMOTE_BALL = 1
REMOTE_CLEAR_OR_CANCEL = 2
REMOTE_FREEZE_TOGGLE = 3

BEACON_READY = 0
BEACON_TOSS_WARN = 1
BEACON_SCOOPING = 2
BEACON_BLOCKED = 3
BEACON_PAUSED = 4
BEACON_JAM = 5

CHIRP_NONE = 0
CHIRP_FEED_CATCH = 1
CHIRP_TOSS_WARN = 2
CHIRP_DART_START = 3
CHIRP_BLOCKED = 4
CHIRP_STOP = 5

_LIB_CACHE = None


class BallObs(ctypes.Structure):
    _fields_ = [("wx", ctypes.c_float), ("wy", ctypes.c_float), ("range_m", ctypes.c_float)]


class PlayerObs(ctypes.Structure):
    _fields_ = [
        ("wx", ctypes.c_float),
        ("wy", ctypes.c_float),
        ("bearing_rad", ctypes.c_float),
        ("dist_m", ctypes.c_float),
        ("facing_robot", ctypes.c_uint8),
        ("hand_raised", ctypes.c_uint8),
        ("in_own_court", ctypes.c_uint8),
    ]


class BallBoyConfig(ctypes.Structure):
    _fields_ = [
        ("park_x", ctypes.c_float),
        ("park_y", ctypes.c_float),
        ("park_th", ctypes.c_float),
        ("cruise_v_mps", ctypes.c_float),
        ("approach_v_mps", ctypes.c_float),
        ("max_w_radps", ctypes.c_float),
        ("magazine_capacity", ctypes.c_uint8),
        ("allow_visual_wave", ctypes.c_bool),
        ("dart_timeout_s", ctypes.c_float),
    ]


class BallBoyInput(ctypes.Structure):
    _fields_ = [
        ("t", ctypes.c_float),
        ("dt", ctypes.c_float),
        ("dv", ctypes.c_float),
        ("dth", ctypes.c_float),
        ("ball_count", ctypes.c_uint8),
        ("mode", ctypes.c_uint8),
        ("clicker_event", ctypes.c_uint8),
        ("remote_cmd", ctypes.c_uint8),
        ("secs_since_racket_hit", ctypes.c_float),
        ("actual_rpm", ctypes.c_uint16),
        ("exit_confirmed", ctypes.c_uint8),
        ("last_feed_seq_ack", ctypes.c_uint8),
        ("jam_latched", ctypes.c_uint8),
        ("limp_11v1", ctypes.c_uint8),
        ("balls", ctypes.POINTER(BallObs)),
        ("n_balls", ctypes.c_int32),
        ("players", ctypes.POINTER(PlayerObs)),
        ("n_players", ctypes.c_int32),
    ]


class BallBoyOutput(ctypes.Structure):
    _fields_ = [
        ("v_cmd", ctypes.c_float),
        ("w_cmd", ctypes.c_float),
        ("intake_pull", ctypes.c_uint8),
        ("target_rpm", ctypes.c_uint16),
        ("tilt_up", ctypes.c_uint8),
        ("roll_mode", ctypes.c_uint8),
        ("feed_seq", ctypes.c_uint8),
        ("requested_vision_hz", ctypes.c_uint8),
        ("phase", ctypes.c_uint8),
        ("beacon_state", ctypes.c_uint8),
        ("chirp_event", ctypes.c_uint8),
    ]


class BallBoyStateSnapshot(ctypes.Structure):
    _fields_ = [
        ("x", ctypes.c_float),
        ("y", ctypes.c_float),
        ("th", ctypes.c_float),
        ("phase", ctypes.c_uint8),
        ("ball_count", ctypes.c_uint8),
        ("feed_seq", ctypes.c_uint8),
        ("requested_vision_hz", ctypes.c_uint8),
    ]


def _build_lib_cmake() -> None:
    """Configure (if needed) and incrementally build libballboy.so into ballboy/core/build."""
    if not (BUILD_DIR / "CMakeCache.txt").exists():
        subprocess.run(
            ["cmake", "-S", str(CORE_DIR), "-B", str(BUILD_DIR)],
            check=True,
            capture_output=True,
        )
    subprocess.run(
        ["cmake", "--build", str(BUILD_DIR), "--target", "ballboy"],
        check=True,
        capture_output=True,
    )


def _load_lib(force_rebuild: bool = False):
    global _LIB_CACHE
    if _LIB_CACHE is not None and not force_rebuild:
        return _LIB_CACHE

    _build_lib_cmake()
    lib = ctypes.CDLL(str(LIB_PATH))
    lib.bb_create.restype = ctypes.c_void_p
    lib.bb_destroy.argtypes = [ctypes.c_void_p]
    lib.bb_default_config.argtypes = [ctypes.POINTER(BallBoyConfig)]
    lib.bb_reset.argtypes = [ctypes.c_void_p, ctypes.POINTER(BallBoyConfig)]
    lib.bb_set_park_pose.argtypes = [ctypes.c_void_p, ctypes.c_float, ctypes.c_float, ctypes.c_float]
    lib.bb_step.argtypes = [ctypes.c_void_p, ctypes.POINTER(BallBoyInput)]
    lib.bb_step.restype = BallBoyOutput
    lib.bb_get_state.argtypes = [ctypes.c_void_p, ctypes.c_uint8]
    lib.bb_get_state.restype = BallBoyStateSnapshot

    if hasattr(lib, "bb_abi_sizes"):
        lib.bb_abi_sizes.argtypes = [
            ctypes.POINTER(ctypes.c_size_t),
            ctypes.POINTER(ctypes.c_size_t),
            ctypes.POINTER(ctypes.c_size_t),
        ]
        cfg_sz = ctypes.c_size_t(0)
        in_sz = ctypes.c_size_t(0)
        out_sz = ctypes.c_size_t(0)
        lib.bb_abi_sizes(ctypes.byref(cfg_sz), ctypes.byref(in_sz), ctypes.byref(out_sz))
        py_cfg_sz = ctypes.sizeof(BallBoyConfig)
        py_in_sz = ctypes.sizeof(BallBoyInput)
        py_out_sz = ctypes.sizeof(BallBoyOutput)
        if (cfg_sz.value, in_sz.value, out_sz.value) != (py_cfg_sz, py_in_sz, py_out_sz):
            raise RuntimeError(
                f"C++ ABI struct size mismatch! libballboy.so=({cfg_sz.value}, {in_sz.value}, {out_sz.value}) "
                f"vs ctypes=({py_cfg_sz}, {py_in_sz}, {py_out_sz})"
            )

    _LIB_CACHE = lib
    return lib


def is_in_intake_cone(
    rx: float,
    ry: float,
    rth: float,
    bx: float,
    by: float,
    max_reach_m: float = INTAKE_REACH_M,
    max_lat_m: float = WING_HALF_M,
) -> bool:
    """Honest Rev 7.1 intake-cone pickup gate: ball must be <=0.14 m ahead of nose & |lat|<=0.124 m."""
    dx = bx - rx
    dy = by - ry
    rel_x = dx * math.cos(rth) + dy * math.sin(rth)
    rel_y = -dx * math.sin(rth) + dy * math.cos(rth)
    return (0.0 <= rel_x <= max_reach_m) and (abs(rel_y) <= max_lat_m)


def _integrate_pose(rx: float, ry: float, rth: float, v_cmd: float, w_cmd: float, dt: float) -> tuple[float, float, float]:
    """Exact midpoint differential-drive integration matching CourtEkf::predict."""
    dv = v_cmd * dt
    dth = w_cmd * dt
    thm = rth + 0.5 * dth
    rx += dv * math.cos(thm)
    ry += dv * math.sin(thm)
    rth = math.atan2(math.sin(rth + dth), math.cos(rth + dth))
    return rx, ry, rth


def simulate_toss(rpm_pre: float = 6500.0, launch_deg: float = 26.0, wheel_mass_g: float = 142.9) -> dict:
    """Real aerodynamic drag + CAD steel-rim inertia droop + 1-bounce trajectory via unified SI engine."""
    _ = wheel_mass_g
    return phys.simulate_toss_si(rpm_pre=rpm_pre, launch_deg=launch_deg)


def run_match_scenario(mode: str = "match_safe", n_points: int = 20) -> dict:
    """Closed-loop multi-point tennis match simulation driving compiled libballboy.so."""
    lib = _load_lib()
    h = lib.bb_create()
    try:
        cfg = BallBoyConfig()
        lib.bb_default_config(ctypes.byref(cfg))
        lib.bb_reset(h, ctypes.byref(cfg))
        park_x, park_y, park_th = 1.8, 5.8, -2.1
        lib.bb_set_park_pose(h, park_x, park_y, park_th)

        rx, ry, rth = park_x, park_y, park_th
        ball_count = 0
        last_feed_seq = 0
        mode_id = MODE_MATCH_SAFE if mode == "match_safe" else MODE_PRACTICE_AUTO

        rally_intrusions = 0
        back_turned_tosses = 0
        balls_picked = 0
        balls_tossed = 0
        vision_hz_sum = 0.0
        steps = 0
        drive_s = 0.0
        toss_spin_s = 0.0

        t = 0.0
        dt = 0.05  # 20 Hz closed-loop kinematics
        prev_v = 0.0
        prev_w = 0.0
        net_ball_xy = (0.8, 2.2)

        for pt in range(n_points):
            # 1) 25 s live rally (with 1st-serve net fault sitting motionless for 2.5 s at t_pt=3..5.5s!)
            for k in range(int(round(25.0 / dt))):
                t += dt
                t_pt = k * dt
                balls = []
                # 1st serve net fault sitting still while player prepares 2nd serve (racket hit < 2.5 s ago)
                if 3.0 <= t_pt <= 5.5:
                    balls.append(BallObs(0.8, 2.0, math.hypot(0.8 - rx, 2.0 - ry)))
                else:
                    # Fast moving rally ball (~9 m/s)
                    bx = 1.0 + ((t_pt * 9.0) % 10.0)
                    balls.append(BallObs(bx, 0.5, math.hypot(bx - rx, 0.5 - ry)))

                b_arr = (BallObs * len(balls))(*balls)
                p_arr = (PlayerObs * 2)(
                    PlayerObs(2.5, 3.0, 0.1, 3.0, 0, 0, 1),      # back-turned doubles net partner
                    PlayerObs(12.5, 0.0, 0.0, 12.5, 1, 0, 1),    # baseline player
                )
                inp = BallBoyInput(
                    t=t, dt=dt, dv=prev_v * dt, dth=prev_w * dt,
                    ball_count=ball_count, mode=mode_id, clicker_event=0, remote_cmd=REMOTE_NONE,
                    secs_since_racket_hit=1.5, actual_rpm=0, exit_confirmed=0,
                    last_feed_seq_ack=last_feed_seq, jam_latched=0, limp_11v1=0,
                    balls=b_arr, n_balls=len(balls), players=p_arr, n_players=2,
                )
                out = lib.bb_step(h, ctypes.byref(inp))
                rx, ry, rth = _integrate_pose(rx, ry, rth, out.v_cmd, out.w_cmd, dt)
                prev_v, prev_w = out.v_cmd, out.w_cmd
                vision_hz_sum += out.requested_vision_hz
                steps += 1
                if abs(out.v_cmd) > 0.05:
                    rally_intrusions += 1

            # 2) 25 s between points: 60% of points leave a dead ball at the net (matching ~60 darts / 2h match)
            net_ball_alive = (pt % 5) < 3
            pending_exit_t = None
            for k in range(int(round(25.0 / dt))):
                t += dt
                t_bp = k * dt
                remote_cmd = REMOTE_NONE
                if mode == "match_safe" and k == int(round(2.5 / dt)) and net_ball_alive and ball_count < 3:
                    remote_cmd = REMOTE_CLEAR_OR_CANCEL
                if k == int(round(16.0 / dt)) and ball_count > 0:
                    remote_cmd = REMOTE_BALL

                balls = []
                if net_ball_alive:
                    bx_n, by_n = net_ball_xy
                    balls.append(BallObs(bx_n, by_n, math.hypot(bx_n - rx, by_n - ry)))
                b_arr = (BallObs * len(balls))(*balls) if balls else None

                # Compute robot-local bearing to facing baseline player
                dx_p = 12.5 - rx
                dy_p = 0.0 - ry
                bearing_p = math.atan2(math.sin(math.atan2(dy_p, dx_p) - rth), math.cos(math.atan2(dy_p, dx_p) - rth))
                p_arr = (PlayerObs * 2)(
                    PlayerObs(2.5, 3.0, 0.2, 3.0, 0, 0, 1),
                    PlayerObs(12.5, 0.0, bearing_p, math.hypot(dx_p, dy_p), 1, 0, 1),
                )

                exit_ok = 1 if (pending_exit_t is not None and t >= pending_exit_t) else 0
                if exit_ok:
                    pending_exit_t = None
                    ball_count = max(0, ball_count - 1)
                    balls_tossed += 1

                inp = BallBoyInput(
                    t=t, dt=dt, dv=prev_v * dt, dth=prev_w * dt,
                    ball_count=ball_count, mode=mode_id, clicker_event=0, remote_cmd=remote_cmd,
                    secs_since_racket_hit=5.0 + t_bp, actual_rpm=0, exit_confirmed=exit_ok,
                    last_feed_seq_ack=last_feed_seq, jam_latched=0, limp_11v1=0,
                    balls=b_arr, n_balls=len(balls), players=p_arr, n_players=2,
                )
                out = lib.bb_step(h, ctypes.byref(inp))
                rx, ry, rth = _integrate_pose(rx, ry, rth, out.v_cmd, out.w_cmd, dt)
                prev_v, prev_w = out.v_cmd, out.w_cmd
                vision_hz_sum += out.requested_vision_hz
                steps += 1
                if abs(out.v_cmd) > 0.05 or abs(out.w_cmd) > 0.1:
                    drive_s += dt
                if out.target_rpm > 0:
                    toss_spin_s += dt

                # Honest Rev 7.1 intake-cone pickup gate (<= 0.14 m ahead of nose, |lat| <= 0.124 m)
                if net_ball_alive and out.intake_pull and is_in_intake_cone(rx, ry, rth, net_ball_xy[0], net_ball_xy[1]):
                    net_ball_alive = False
                    ball_count = min(3, ball_count + 1)
                    balls_picked += 1

                # New shot commanded -> verify aimed at baseline player (not back-turned net partner!)
                if out.feed_seq != last_feed_seq:
                    last_feed_seq = out.feed_seq
                    if abs(bearing_p) > math.radians(5.0):
                        back_turned_tosses += 1
                    pending_exit_t = t + 0.9

        # Full 2-hour (7200 s) subsystem energy budget on Rev 7.1 3S 18650 (11.1 V, 33.3 Wh, 28.3 Wh usable to 9.9 V)
        v_nom = phys.BATT_V_NOM
        scale_2h = 7200.0 / max(t, 1.0)
        wh_esp_2h = (1.6 / 0.85) * 2.0                  # ESP32 + sensors through 85% 5V buck
        wh_drive_2h = (v_nom * 1.45) * (drive_s * scale_2h / 3600.0)  # avg cruise+accel w/ BEMF (3S 18650)
        wh_intake_2h = (v_nom * 2.4) * (max(balls_picked, 1) * 1.2 * scale_2h / 3600.0)  # closed-loop 1150 RPM
        wh_toss_2h = (v_nom * 5.2) * (max(toss_spin_s, balls_tossed * 1.4) * scale_2h / 3600.0)  # spin-up + warm
        wh_servos_2h = (5.0 * 0.45 / 0.85) * (max(balls_picked + balls_tossed, 1) * 0.8 * scale_2h / 3600.0)
        wh_fan_2h = 1.3
        wh_tot_2h = wh_esp_2h + wh_drive_2h + wh_intake_2h + wh_toss_2h + wh_servos_2h + wh_fan_2h
        usable_wh = 28.3  # 3S 18650 (33.3 Wh * 85% usable down to 9.9 V cutoff)
        est_hours = usable_wh / (wh_tot_2h / 2.0)

        return {
            "mode": mode,
            "points": n_points,
            "rally_intrusions": rally_intrusions,
            "back_turned_tosses": back_turned_tosses,
            "balls_picked": balls_picked,
            "balls_tossed": balls_tossed,
            "avg_vision_hz": round(vision_hz_sum / max(steps, 1), 2),
            "projected_2h_wh_robot_only": round(wh_tot_2h, 2),
            "est_runtime_hours_robot_only": round(est_hours, 2),
        }
    finally:
        lib.bb_destroy(h)


if __name__ == "__main__":
    print("Toss ballistics:", simulate_toss())
    print("Match-Safe sim:", run_match_scenario("match_safe", n_points=20))
    print("Practice-Auto sim:", run_match_scenario("practice_auto", n_points=20))
