#!/usr/bin/env python3
"""Closed-loop match, aerodynamic toss, and 2-hour battery simulator for OP-COURT POCKET."""

import ctypes
import math
import pathlib
import subprocess

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
BUILD_DIR = pathlib.Path("/tmp/build_ballboy_core")
LIB_PATH = BUILD_DIR / "libballboy.so"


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
    ]


def _load_lib():
    if not LIB_PATH.exists():
        subprocess.run(
            ["cmake", "-S", str(REPO_ROOT / "ballboy" / "core"), "-B", str(BUILD_DIR)],
            check=True,
            capture_output=True,
        )
        subprocess.run(["cmake", "--build", str(BUILD_DIR)], check=True, capture_output=True)
    lib = ctypes.CDLL(str(LIB_PATH))
    lib.bb_create.restype = ctypes.c_void_p
    lib.bb_destroy.argtypes = [ctypes.c_void_p]
    lib.bb_default_config.argtypes = [ctypes.POINTER(BallBoyConfig)]
    lib.bb_reset.argtypes = [ctypes.c_void_p, ctypes.POINTER(BallBoyConfig)]
    lib.bb_set_park_pose.argtypes = [ctypes.c_void_p, ctypes.c_float, ctypes.c_float, ctypes.c_float]
    lib.bb_step.argtypes = [ctypes.c_void_p, ctypes.POINTER(BallBoyInput)]
    lib.bb_step.restype = BallBoyOutput
    return lib


def simulate_toss(rpm_pre: float = 6500.0, launch_deg: float = 26.0, wheel_mass_g: float = 142.9) -> dict:
    """Real aerodynamic drag + CAD steel-rim inertia droop + 1-bounce trajectory via unified SI engine."""
    _ = wheel_mass_g
    import sys as _sys
    _sim_dir = str(pathlib.Path(__file__).resolve().parent)
    if _sim_dir not in _sys.path:
        _sys.path.insert(0, _sim_dir)
    import ballboy_physics as _phys
    return _phys.simulate_toss_si(rpm_pre=rpm_pre, launch_deg=launch_deg)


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
        mode_id = 0 if mode == "match_safe" else 1

        rally_intrusions = 0
        back_turned_tosses = 0
        balls_picked = 0
        balls_tossed = 0
        vision_hz_sum = 0.0
        steps = 0
        drive_s = 0.0
        toss_spin_s = 0.0

        t = 0.0
        dt = 0.1
        prev_v = 0.0
        prev_w = 0.0

        for pt in range(n_points):
            # 1) 25 s live rally (with 1st-serve net fault sitting motionless for 2.0 s at t_pt=3..5s!)
            for k in range(250):
                t += dt
                t_pt = k * dt
                balls = []
                # 1st serve net fault sitting still while player prepares 2nd serve (racket hit < 2.5 s ago)
                if 3.0 <= t_pt <= 5.5:
                    balls.append(BallObs(0.8, 2.0, math.hypot(0.8 - rx, 2.0 - ry)))
                else:
                    # Fast moving rally ball
                    bx = 1.0 + ((k * 0.9) % 10.0)
                    balls.append(BallObs(bx, 0.5, math.hypot(bx - rx, 0.5 - ry)))

                b_arr = (BallObs * len(balls))(*balls)
                p_arr = (PlayerObs * 2)(
                    PlayerObs(2.5, 3.0, 0.1, 3.0, 0, 0, 1),      # back-turned doubles net partner
                    PlayerObs(12.5, 0.0, 0.0, 12.5, 1, 0, 1),    # baseline player
                )
                inp = BallBoyInput(
                    t=t, dt=dt, dv=prev_v * dt, dth=prev_w * dt,
                    ball_count=ball_count, mode=mode_id, clicker_event=0,
                    secs_since_racket_hit=1.5, actual_rpm=0, exit_confirmed=0,
                    last_feed_seq_ack=last_feed_seq, jam_latched=0, limp_11v1=0,
                    balls=b_arr, n_balls=len(balls), players=p_arr, n_players=2,
                )
                out = lib.bb_step(h, ctypes.byref(inp))
                rx += out.v_cmd * math.cos(rth) * dt
                ry += out.v_cmd * math.sin(rth) * dt
                rth += out.w_cmd * dt
                prev_v, prev_w = out.v_cmd, out.w_cmd
                vision_hz_sum += out.requested_vision_hz
                steps += 1
                if abs(out.v_cmd) > 0.05:
                    rally_intrusions += 1

            # 2) 25 s between points: 60% of points leave a dead ball at the net (matching ~60 darts / 2h match)
            net_ball_alive = (pt % 5) < 3
            pending_exit_t = None
            for k in range(250):
                t += dt
                t_bp = k * dt
                click = 0
                if mode == "match_safe" and k == 25 and net_ball_alive and ball_count < 3:
                    click = 2  # double-tap dart
                if k == 160 and ball_count > 0:
                    click = 1  # single-tap toss

                balls = []
                if net_ball_alive:
                    balls.append(BallObs(0.8, 2.2, math.hypot(0.8 - rx, 2.2 - ry)))
                b_arr = (BallObs * len(balls))(*balls) if balls else None

                # Compute robot-local bearing to facing baseline player
                dx_p = 12.5 - rx
                dy_p = 0.0 - ry
                bearing_p = math.atan2(dy_p, dx_p) - rth
                while bearing_p > math.pi:
                    bearing_p -= 2 * math.pi
                while bearing_p < -math.pi:
                    bearing_p += 2 * math.pi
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
                    ball_count=ball_count, mode=mode_id, clicker_event=click,
                    secs_since_racket_hit=5.0 + t_bp, actual_rpm=0, exit_confirmed=exit_ok,
                    last_feed_seq_ack=last_feed_seq, jam_latched=0, limp_11v1=0,
                    balls=b_arr, n_balls=len(balls), players=p_arr, n_players=2,
                )
                out = lib.bb_step(h, ctypes.byref(inp))
                rx += out.v_cmd * math.cos(rth) * dt
                ry += out.v_cmd * math.sin(rth) * dt
                rth += out.w_cmd * dt
                prev_v, prev_w = out.v_cmd, out.w_cmd
                vision_hz_sum += out.requested_vision_hz
                steps += 1
                if abs(out.v_cmd) > 0.05 or abs(out.w_cmd) > 0.1:
                    drive_s += dt
                if out.target_rpm > 0:
                    toss_spin_s += dt

                # Scoop completion when robot reaches net ball with intake active
                if net_ball_alive and out.intake_pull and math.hypot(0.8 - rx, 2.2 - ry) < 0.70:
                    net_ball_alive = False
                    ball_count = min(3, ball_count + 1)
                    balls_picked += 1

                # New shot commanded -> verify aimed at baseline player (not back-turned net partner!)
                if out.feed_seq != last_feed_seq:
                    last_feed_seq = out.feed_seq
                    if abs(bearing_p) > math.radians(5.0):
                        back_turned_tosses += 1
                    pending_exit_t = t + 0.9

        # Full 2-hour (7200 s) subsystem energy budget on 4S 12.8V 3Ah LiFePO4 (32.6 Wh usable)
        scale_2h = 7200.0 / max(t, 1.0)
        wh_esp_2h = (1.6 / 0.85) * 2.0                  # ESP32 + sensors through 85% 5V buck
        wh_drive_2h = (11.1 * 1.45) * (drive_s * scale_2h / 3600.0)  # avg cruise+accel w/ BEMF (3S 18650!)
        wh_intake_2h = (11.1 * 2.4) * (max(balls_picked, 1) * 1.2 * scale_2h / 3600.0)  # closed-loop 1150 RPM
        wh_toss_2h = (11.1 * 5.2) * (max(toss_spin_s, balls_tossed * 1.4) * scale_2h / 3600.0)  # spin-up + warm
        wh_servos_2h = (5.0 * 0.45 / 0.85) * (max(balls_picked + balls_tossed, 1) * 0.8 * scale_2h / 3600.0)
        wh_fan_2h = 1.3
        wh_tot_2h = wh_esp_2h + wh_drive_2h + wh_intake_2h + wh_toss_2h + wh_servos_2h + wh_fan_2h
        usable_wh = 28.3  # 3S 18650 (33.3 Wh * 85% usable down to 9.9 V cutoff!)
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
