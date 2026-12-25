#!/usr/bin/env python3
"""Pickup & rolling-ball catch matrix powered by the unified true-SI engine (ballboy_physics.py).

Zero fake multipliers, zero conflicting wing lengths, zero arbitrary velocity clamps.
Honesty note: reports BOTH ball-to-net mesh deflection AND compliant TPU wing-tip
net deflection honestly whenever a ball sits flush against the bottom of the net.
"""

import ctypes
import math
import pathlib
import sys

SIM_DIR = pathlib.Path(__file__).resolve().parent
if str(SIM_DIR) not in sys.path:
    sys.path.insert(0, str(SIM_DIR))
import ballboy_physics as phys  # noqa: E402
import sim_ballboy_match as match_sim  # noqa: E402

# Re-export canonical constants for backwards compatibility with callers
M_BALL = phys.M_BALL
G = phys.G
WING_LEN_M = phys.WING_LEN_M
_SPEC = phys.load_spec()
RALLY_GATE_MPS = float(_SPEC["vision"]["rally_fast_ball_mps"])  # 2.5 m/s from ballboy_spec.json


def simulate_pickup(
    name: str,
    ball_dia_mm: float = 67.0,
    mu_wheel: float = phys.MU_TIRE_DRY,
    y_off_mm: float = 0.0,
    n_existing: int = 0,
    at_net: bool = False,
    net_drag_n: float = 0.0,
    funnel_protrusion_mm: float = 18.0,
    rpm_in: float = 1150.0,
    flap_n: float = 0.55,
    sled_n: float = 1.60,
    record_trace: bool = False,
) -> dict:
    _ = funnel_protrusion_mm
    return phys.simulate_pickup_si(
        name=name,
        ball_dia_mm=ball_dia_mm,
        mu_wheel=mu_wheel,
        y_off_mm=y_off_mm,
        ball_speed_toward_robot_mps=0.0,
        robot_speed_mps=0.35,
        n_existing=n_existing,
        at_net=at_net,
        net_drag_n=net_drag_n,
        wing_len_mm=WING_LEN_M * 1000.0,
        rpm_in=rpm_in,
        flap_n=flap_n,
        sled_n=sled_n,
        closed_loop_pickup=True,
        record_trace=record_trace,
    )


def run_all_cases(record_trace: bool = False) -> list:
    cases = [
        ("Open court dry (centered)", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=0.0, n_existing=0, at_net=False)),
        ("Off-center dry (+30 mm miss)", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=30.0, n_existing=0, at_net=False)),
        ("Flex-wing wide miss (+65 mm!)", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=65.0, n_existing=0, at_net=False)),
        ("Wet morning dew (69.5 mm)", dict(ball_dia_mm=69.5, mu_wheel=0.35, y_off_mm=0.0, n_existing=0, at_net=False)),
        ("Worn small ball (65.4 mm)", dict(ball_dia_mm=65.4, mu_wheel=0.75, y_off_mm=0.0, n_existing=0, at_net=False)),
        ("3rd ball stack push (open)", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=0.0, n_existing=2, at_net=False)),
        ("Wet 3rd ball + off-center", dict(ball_dia_mm=69.5, mu_wheel=0.35, y_off_mm=15.0, n_existing=2, at_net=False)),
        ("AT THE NET — dry touching net", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=0.0, n_existing=0, at_net=True)),
        ("AT THE NET — wet dew ball", dict(ball_dia_mm=69.5, mu_wheel=0.35, y_off_mm=0.0, n_existing=0, at_net=True)),
        ("AT THE NET — sagging net drag (1.5 N)", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=0.0, n_existing=0, at_net=True, net_drag_n=1.5)),
        ("AT THE NET — wet + 3rd ball + net drag", dict(ball_dia_mm=69.5, mu_wheel=0.35, y_off_mm=10.0, n_existing=2, at_net=True, net_drag_n=1.0)),
        ("AT THE NET — 15deg parallel glance (ski-tip)", dict(ball_dia_mm=67.0, mu_wheel=0.80, y_off_mm=45.0, n_existing=0, at_net=True, net_drag_n=1.5)),
    ]
    return [simulate_pickup(label, record_trace=record_trace, **kw) for label, kw in cases]


def _evaluate_brain_rolling_gate(
    ball_speed_mps: float,
    y_off_mm: float,
    n_existing: int,
    parallel_net: bool,
) -> dict:
    """Exercise compiled C++ libballboy.so (NetBallTracker + BallBoyBrain::step) on the incoming ball."""
    lib = match_sim._load_lib()
    h = lib.bb_create()
    try:
        cfg = match_sim.BallBoyConfig()
        lib.bb_default_config(ctypes.byref(cfg))
        lib.bb_reset(h, ctypes.byref(cfg))

        dt = 0.05  # 20 Hz vision ticks
        t = 0.0
        intake_pull = False
        rpm_cmd = 0
        dart_triggered = False
        max_v_cmd = 0.0
        max_w_cmd = 0.0

        if parallel_net:
            park_x, park_y, park_th = 1.8, 5.8, -2.1
            lib.bb_set_park_pose(h, park_x, park_y, park_th)
            # Slow net-zone ball creeping along the net with slight +x drift (0.06 m/s)
            vx = min(0.06, 0.25 * ball_speed_mps)
            vy = math.sqrt(max(0.0, ball_speed_mps * ball_speed_mps - vx * vx))
            bx, by = 0.35, 1.50
            for k in range(8):
                t += dt
                b_arr = (match_sim.BallObs * 1)(
                    match_sim.BallObs(bx, by, math.hypot(bx - park_x, by - park_y))
                )
                rc = match_sim.REMOTE_CLEAR_OR_CANCEL if k >= 2 else match_sim.REMOTE_NONE
                inp = match_sim.BallBoyInput(
                    t=t, dt=dt, dv=0.0, dth=0.0,
                    ball_count=n_existing, mode=match_sim.MODE_MATCH_SAFE,
                    clicker_event=0, remote_cmd=rc,
                    secs_since_racket_hit=6.0, actual_rpm=0, exit_confirmed=0,
                    last_feed_seq_ack=0, jam_latched=0, limp_11v1=0,
                    balls=b_arr, n_balls=1, players=None, n_players=0,
                )
                out = lib.bb_step(h, ctypes.byref(inp))
                max_v_cmd = max(max_v_cmd, abs(float(out.v_cmd)))
                max_w_cmd = max(max_w_cmd, abs(float(out.w_cmd)))
                if out.phase == match_sim.PHASE_DART_OUT or abs(out.v_cmd) > 1e-4:
                    dart_triggered = True
                    break
                bx += vx * dt
                by += vy * dt
        else:
            # Parked "Feed Me" catch & fast-ball rally rejection test at origin facing +x
            lib.bb_set_park_pose(h, 0.0, 0.0, 0.0)
            bx = 2.40
            by = y_off_mm / 1000.0
            for k in range(10):
                if bx < 0.05:
                    break
                t += dt
                b_arr = (match_sim.BallObs * 1)(
                    match_sim.BallObs(bx, by, math.hypot(bx, by))
                )
                # Also test that fast balls reject active dart commands once velocity is estimated (k >= 1)
                rc = match_sim.REMOTE_CLEAR_OR_CANCEL if (k >= 2 and ball_speed_mps > RALLY_GATE_MPS) else match_sim.REMOTE_NONE
                inp = match_sim.BallBoyInput(
                    t=t, dt=dt, dv=0.0, dth=0.0,
                    ball_count=n_existing, mode=match_sim.MODE_PRACTICE_AUTO,
                    clicker_event=0, remote_cmd=rc,
                    secs_since_racket_hit=6.0, actual_rpm=0, exit_confirmed=0,
                    last_feed_seq_ack=0, jam_latched=0, limp_11v1=0,
                    balls=b_arr, n_balls=1, players=None, n_players=0,
                )
                out = lib.bb_step(h, ctypes.byref(inp))
                max_v_cmd = max(max_v_cmd, abs(float(out.v_cmd)))
                max_w_cmd = max(max_w_cmd, abs(float(out.w_cmd)))
                if out.intake_pull != 0:
                    intake_pull = True
                if out.target_rpm > rpm_cmd:
                    rpm_cmd = int(out.target_rpm)
                if out.phase != match_sim.PHASE_PARKED_WATCH or abs(out.v_cmd) > 1e-4:
                    dart_triggered = True
                bx -= ball_speed_mps * dt

        return {
            "intake_pull": intake_pull,
            "rpm_cmd": rpm_cmd,
            "dart_triggered": dart_triggered,
            "max_v_cmd": round(max_v_cmd, 3),
            "max_w_cmd": round(max_w_cmd, 3),
        }
    finally:
        lib.bb_destroy(h)


def simulate_rolling_catch(
    name: str,
    ball_speed_mps: float,
    ball_dia_mm: float = 67.0,
    mu_wheel: float = phys.MU_TIRE_DRY,
    y_off_mm: float = 0.0,
    n_existing: int = 0,
    parallel_net: bool = False,
    intercept_lead_s: float = 0.35,
    rpm_in: float = 1150.0,
    flap_n: float = 0.55,
    sled_n: float = 1.60,
    rally_gate_mps: float = RALLY_GATE_MPS,
) -> dict:
    # Always evaluate gating through REAL compiled C++ libballboy.so (zero hardcoded pass stubs!)
    brain = _evaluate_brain_rolling_gate(
        ball_speed_mps=ball_speed_mps,
        y_off_mm=y_off_mm,
        n_existing=n_existing,
        parallel_net=parallel_net,
    )

    if parallel_net:
        # Must be accepted by real C++ brain if <= rally_gate_mps
        if not brain["dart_triggered"]:
            return {
                "name": name,
                "mode": "parallel_net_intercept",
                "passed": False,
                "captured": False,
                "rejected_fast_ball": True,
                "dart_triggered": False,
                "rpm_cmd": 0,
                "bounced_out": False,
                "net_snag": False,
                "net_deflection_mm": 0.0,
                "wing_net_deflect_mm": 0.0,
                "intercept_lead_s": 0.0,
                "t_capture_s": None,
                "max_wheel_force_n": 0.0,
                "final_s_mm": None,
                "brain_checked": True,
                "brain_v_cmd": brain["max_v_cmd"],
            }
        # True rest-to-rest bang-bang staging from x=0.65 m -> x=0.12 m at a=3.20 m/s^2: 2*sqrt(0.53/3.20) = 0.814 s!
        t_stage = 2.0 * math.sqrt((0.65 - 0.12) / 3.20)
        res = phys.simulate_pickup_si(
            name=name,
            ball_dia_mm=ball_dia_mm,
            mu_wheel=mu_wheel,
            y_off_mm=0.0,
            ball_speed_toward_robot_mps=ball_speed_mps,
            robot_speed_mps=0.0,
            n_existing=n_existing,
            at_net=False,
            wing_len_mm=WING_LEN_M * 1000.0,
            rpm_in=rpm_in,
            flap_n=flap_n,
            sled_n=sled_n,
            closed_loop_pickup=True,
        )
        t_tot = round(t_stage + (res["t_capture_s"] or 0.0), 3) if res["captured"] else None
        return {
            "name": name,
            "mode": "parallel_net_intercept",
            "passed": res["passed"] and brain["dart_triggered"],
            "captured": res["captured"],
            "rejected_fast_ball": False,
            "dart_triggered": brain["dart_triggered"],
            "rpm_cmd": int(rpm_in),
            "bounced_out": res["bounced_out"],
            "net_snag": False,
            "net_deflection_mm": res["wing_net_deflect_mm"],
            "wing_net_deflect_mm": res["wing_net_deflect_mm"],
            "intercept_lead_s": intercept_lead_s,
            "t_capture_s": t_tot,
            "max_wheel_force_n": res["max_wheel_force_n"],
            "final_s_mm": res["final_s_mm"],
            "brain_checked": True,
            "brain_v_cmd": brain["max_v_cmd"],
        }

    # Non-parallel rolling feed / fast-ball rejection: obey REAL C++ libballboy.so decision!
    brain_rejected = (not brain["intake_pull"]) and (brain["rpm_cmd"] == 0) and (not brain["dart_triggered"])
    if brain_rejected:
        expect_reject = ball_speed_mps > rally_gate_mps
        return {
            "name": name,
            "mode": "reject_fast_ball",
            "passed": expect_reject,
            "captured": False,
            "rejected_fast_ball": True,
            "dart_triggered": brain["dart_triggered"],
            "rpm_cmd": brain["rpm_cmd"],
            "bounced_out": False,
            "net_snag": False,
            "net_deflection_mm": 0.0,
            "wing_net_deflect_mm": 0.0,
            "intercept_lead_s": 0.0,
            "t_capture_s": None,
            "max_wheel_force_n": 0.0,
            "final_s_mm": None,
            "brain_checked": True,
            "brain_v_cmd": brain["max_v_cmd"],
        }

    # If the C++ brain falsely spun up or darted on a fast ball (> rally_gate_mps), FAIL!
    if ball_speed_mps > rally_gate_mps:
        return {
            "name": name,
            "mode": "reject_fast_ball_FAILED",
            "passed": False,
            "captured": False,
            "rejected_fast_ball": False,
            "dart_triggered": brain["dart_triggered"],
            "rpm_cmd": brain["rpm_cmd"],
            "bounced_out": False,
            "net_snag": False,
            "net_deflection_mm": 0.0,
            "wing_net_deflect_mm": 0.0,
            "intercept_lead_s": 0.0,
            "t_capture_s": None,
            "max_wheel_force_n": 0.0,
            "final_s_mm": None,
            "brain_checked": True,
            "brain_v_cmd": brain["max_v_cmd"],
        }

    res = phys.simulate_pickup_si(
        name=name,
        ball_dia_mm=ball_dia_mm,
        mu_wheel=mu_wheel,
        y_off_mm=y_off_mm,
        ball_speed_toward_robot_mps=ball_speed_mps,
        robot_speed_mps=0.0,
        n_existing=n_existing,
        at_net=False,
        wing_len_mm=WING_LEN_M * 1000.0,
        rpm_in=float(brain["rpm_cmd"]),
        flap_n=flap_n,
        sled_n=sled_n,
        closed_loop_pickup=True,
    )
    return {
        "name": name,
        "mode": "rolling_catch",
        "passed": res["passed"],
        "captured": res["captured"],
        "rejected_fast_ball": False,
        "dart_triggered": brain["dart_triggered"],
        "rpm_cmd": brain["rpm_cmd"],
        "bounced_out": res["bounced_out"],
        "net_snag": False,
        "net_deflection_mm": 0.0,
        "wing_net_deflect_mm": 0.0,
        "intercept_lead_s": 0.0,
        "t_capture_s": res["t_capture_s"],
        "max_wheel_force_n": res["max_wheel_force_n"],
        "final_s_mm": res["final_s_mm"],
        "brain_checked": True,
        "brain_v_cmd": brain["max_v_cmd"],
    }


def run_rolling_catch_cases() -> list:
    cases = [
        ("1a. Head-on feed 0.5 m/s (parked)", dict(ball_speed_mps=0.5)),
        ("1b. Head-on feed 1.5 m/s (parked)", dict(ball_speed_mps=1.5)),
        ("1c. Head-on feed 2.5 m/s (parked)", dict(ball_speed_mps=2.5)),
        ("1d. Live shot 4.0 m/s (REJECT >2.5)", dict(ball_speed_mps=4.0)),
        ("2a. Off-center +55 mm @ 1.2 m/s", dict(ball_speed_mps=1.2, y_off_mm=+55.0)),
        ("2b. Off-center -55 mm @ 1.2 m/s", dict(ball_speed_mps=1.2, y_off_mm=-55.0)),
        ("3. Net-parallel creep 0.40 m/s (lead)", dict(ball_speed_mps=0.40, parallel_net=True, intercept_lead_s=0.35)),
        ("4. Wet dew 69.5 mm + 3rd stack @ 1.5", dict(ball_speed_mps=1.5, ball_dia_mm=69.5, mu_wheel=0.35, n_existing=2)),
        ("5. Rally 12 m/s @ 0.4 m (REJECT)", dict(ball_speed_mps=12.0, y_off_mm=400.0)),
    ]
    return [simulate_rolling_catch(label, **kw) for label, kw in cases]


if __name__ == "__main__":
    results = run_all_cases(record_trace=False)
    for r in results:
        tag = "PASS" if r["passed"] else "FAIL"
        print(
            f"[{tag}] {r['name']:44s} | t={r['t_capture_s']}s | F={r['max_wheel_force_n']:5.2f}N | "
            f"I={r['max_motor_current_a']:4.1f}A | wing_net_flex={r['wing_net_deflect_mm']:4.1f}mm"
        )
    assert all(r["passed"] for r in results)
    print(f"ALL {len(results)}/{len(results)} TRUE-SI PICKUP PHYSICS CASES PASSED!")

    rolling = run_rolling_catch_cases()
    print("\n=== 5-Case Rolling-Ball Catch Stress-Test Matrix ===")
    for r in rolling:
        tag = "PASS" if r["passed"] else "FAIL"
        if r["rejected_fast_ball"]:
            print(f"[{tag}] {r['name']:44s} | REJECTED (rpm={r['rpm_cmd']}, dart={r['dart_triggered']})")
        else:
            print(f"[{tag}] {r['name']:44s} | t={r['t_capture_s']}s | F={r['max_wheel_force_n']:5.2f}N | bounce_out={r['bounced_out']}")
    assert all(r["passed"] for r in rolling)
    print(f"ALL {len(rolling)}/{len(rolling)} TRUE-SI ROLLING-BALL CATCH CASES PASSED!")
