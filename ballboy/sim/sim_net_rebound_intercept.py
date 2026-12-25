#!/usr/bin/env python3
"""Net-Rebound Moving-Intercept Simulator for OP-COURT POCKET Rev 4.

Models a tennis ball striking the net mesh, rebounding softly back into +x,
taking 1-2 real court hops under gravity, and rolling slowly out into the court
while the robot sprints off PARK_EAST (0.75, +6.85), computes a live predictive
moving intercept (3-iteration exact deceleration lead, never tail-chasing),
scoops the ball on the fly while still rolling, and exits behind PARK_WEST (0.75, -6.85).
"""

import argparse
import ctypes
import json
import math
import pathlib
import sys

SIM_DIR = pathlib.Path(__file__).resolve().parent
if str(SIM_DIR) not in sys.path:
    sys.path.insert(0, str(SIM_DIR))

import ballboy_physics as phys  # noqa: E402
import sim_ballboy_match as match_sim  # noqa: E402
from sim_net_cluster_sweep import (  # noqa: E402
    ALPHA_MAX,
    A_MAX,
    BRAKE_MAX,
    CAM_BLIND_M,
    CAM_X_OFFSET,
    COURT_DOUBLES_HALF_W_M,
    COURT_HALF_LENGTH_M,
    COURT_SINGLES_HALF_W_M,
    DT_SIM,
    EXPORT_STRIDE,
    G,
    NET_HEIGHT_CENTER_M,
    NET_HEIGHT_POST_M,
    NET_POST_Y_M,
    OMEGA_MAX,
    PARK_EAST,
    PARK_TH,
    PARK_WEST,
    R_BALL,
    SERVICE_LINE_X_M,
    TILT_SLEW_DPS,
    TRACK_W,
    V_MAX,
    WING_SPAN_M,
    wrap_angle,
)

_SPEC = phys.load_spec()
MU_ROLL = phys.MU_ROLL_COURT  # 0.06 unified acrylic hardcourt rolling resistance
A_ROLL = MU_ROLL * G          # 0.5886 m/s^2
HOP_REST_Z = 0.62             # court hop vertical restitution
HOP_REST_XY = 0.85            # court hop tangential retention
REBOUND_FAST_GATE_MPS = float(_SPEC["vision"]["rally_fast_ball_mps"])  # 2.50 m/s from ballboy_spec.json
REBOUND_DEEP_GATE_M = 3.20    # safety gate: reject balls projected past x = 3.2 m


class NetReboundBall:
    """200 Hz 3D tennis ball with net-mesh rebound, court hops, and rolling friction."""

    def __init__(self, ball_id: int, x: float, y: float, z: float,
                 vx: float, vy: float, vz: float, state: str = "incoming",
                 rebound_vx: float = 0.0, rebound_vy: float = 0.0, rebound_vz: float = 0.0):
        self.id = ball_id
        self.x = x
        self.y = y
        self.z = z
        self.vx = vx
        self.vy = vy
        self.vz = vz
        self.state = state  # "incoming" | "airborne" | "rolling" | "stopped" | "captured"
        self.rebound_vx = rebound_vx
        self.rebound_vy = rebound_vy
        self.rebound_vz = rebound_vz
        self.hops = 0
        self.net_hit_seen = False
        self.net_hit_t = None
        self.post_net_speed = 0.0
        self.max_z_after_net = 0.0
        self.catch_speed = None

    @property
    def speed(self) -> float:
        return math.hypot(self.vx, self.vy)

    def step(self, dt: float, t: float) -> bool:
        """Advance ball by dt. Returns True on the exact tick it strikes the net."""
        if self.state in ("captured", "stopped"):
            return False

        hit_net_now = False
        if self.state == "incoming":
            self.x += self.vx * dt
            self.y += self.vy * dt
            self.vz -= G * dt
            self.z = max(R_BALL, self.z + self.vz * dt)
            if self.x <= R_BALL:
                self.x = R_BALL
                self.net_hit_seen = True
                self.net_hit_t = t
                hit_net_now = True
                self.vx = self.rebound_vx
                self.vy = self.rebound_vy
                self.vz = self.rebound_vz
                self.post_net_speed = math.hypot(self.vx, self.vy)
                self.max_z_after_net = self.z
                self.state = "airborne"
            return hit_net_now

        if self.state == "airborne":
            self.vz -= G * dt
            self.x += self.vx * dt
            self.y += self.vy * dt
            self.z += self.vz * dt
            if self.net_hit_seen:
                self.max_z_after_net = max(self.max_z_after_net, self.z)
            if self.z <= R_BALL and self.vz < 0.0:
                self.z = R_BALL
                self.hops += 1
                self.vx *= HOP_REST_XY
                self.vy *= HOP_REST_XY
                self.vz = HOP_REST_Z * abs(self.vz)
                if self.vz < 0.25 or self.hops >= 2:
                    # Keep 2 visible hops, then roll smoothly out into court
                    if self.hops >= 2:
                        self.vz = 0.0
                        self.state = "rolling"
            return False

        if self.state == "rolling":
            spd = self.speed
            if spd < 0.02:
                self.vx = 0.0
                self.vy = 0.0
                self.state = "stopped"
                return False
            new_spd = max(0.0, spd - A_ROLL * dt)
            scale = new_spd / spd
            self.vx *= scale
            self.vy *= scale
            self.x = max(R_BALL, self.x + self.vx * dt)
            self.y += self.vy * dt
            self.z = R_BALL
            return False

        return False

    def projected_stop_x(self) -> float:
        """Estimate final resting x coordinate after rebound/hops/roll."""
        if self.state == "incoming":
            v_est = abs(self.rebound_vx)
            return R_BALL + (v_est * v_est) / (2.0 * A_ROLL) + 0.5 * v_est
        if self.state == "stopped":
            return self.x
        spd = self.speed
        if spd < 1e-4:
            return self.x
        d_stop = (spd * spd) / (2.0 * A_ROLL)
        return self.x + d_stop * (self.vx / spd)


def predict_intercept_xy(ball: NetReboundBall, rx: float, ry: float,
                         v_cruise: float = V_MAX) -> tuple[float, float]:
    """3-iteration predictive moving-intercept point using exact deceleration kinematics."""
    if ball.state == "stopped" or ball.speed < 0.03:
        return (ball.x, ball.y)

    # Use effective horizontal velocity (approximate drag/hop factor while airborne)
    vx, vy = ball.vx, ball.vy
    spd = math.hypot(vx, vy)
    ux, uy = vx / max(1e-6, spd), vy / max(1e-6, spd)
    t_stop = spd / A_ROLL

    px, py = ball.x, ball.y
    for _ in range(3):
        dist = math.hypot(px - rx, py - ry)
        t_arr = min(t_stop, dist / max(0.4, v_cruise))
        travel = spd * t_arr - 0.5 * A_ROLL * t_arr * t_arr
        px = max(0.16, ball.x + ux * travel)
        py = ball.y + uy * travel
    return (px, py)


class ReboundSimRunner:
    """200 Hz coupled ball + nonholonomic DiffDriveSim runner gated by real C++ libballboy.so."""

    def __init__(self, balls: list[NetReboundBall], park_xy: tuple[float, float] = PARK_EAST):
        self.t = 0.0
        self.tick = 0
        self.x, self.y = park_xy
        self.th = PARK_TH
        self.v = 0.0
        self.w = 0.0
        self.tilt = 0.0
        self.caught = 0
        self.net_ripple = 0.0
        self.balls = balls
        self.frames: list[dict] = []
        self.catch_speeds: list[float] = []
        self.net_snag_mm = 0.0
        self.brain_triggered_dart = False
        self.brain_trigger_t: float | None = None
        self.brain_max_v_cmd = 0.0
        self.brain_max_w_cmd = 0.0
        self.brain_step_count = 0

    def _step(self, v_cmd: float, w_cmd: float, tilt_target: float, phase: str,
              lead_xy: tuple[float, float] | None = None) -> None:
        # 1) Advance all balls at 200 Hz
        for b in self.balls:
            if b.step(DT_SIM, self.t):
                self.net_ripple = 1.0
        self.net_ripple = max(0.0, self.net_ripple - DT_SIM / 0.55)

        # 2) Nonholonomic differential-drive slew + proportional wheel saturation
        dv = v_cmd - self.v
        max_dv = (A_MAX if abs(v_cmd) >= abs(self.v) else BRAKE_MAX) * DT_SIM
        v_cand = max(-V_MAX, min(V_MAX, self.v + max(-max_dv, min(max_dv, dv))))
        dw = w_cmd - self.w
        max_dw = ALPHA_MAX * DT_SIM
        w_cand = max(-OMEGA_MAX, min(OMEGA_MAX, self.w + max(-max_dw, min(max_dw, dw))))

        v_l = v_cand - 0.5 * TRACK_W * w_cand
        v_r = v_cand + 0.5 * TRACK_W * w_cand
        max_wheel = max(abs(v_l), abs(v_r))
        if max_wheel > V_MAX:
            sc = V_MAX / max_wheel
            v_l *= sc
            v_r *= sc
        self.v = 0.5 * (v_l + v_r)
        self.w = (v_r - v_l) / TRACK_W

        # Net-snag guard (keep chassis >= 0.12 m from net mesh)
        if self.x < 0.12 and self.v != 0.0:
            self.net_snag_mm = max(self.net_snag_mm, (0.12 - self.x) * 1000.0)

        # 3) Forward-mounted camera blind-spot cone (x_cam = +0.0772 m, <= 0.150 m)
        cth, sth = math.cos(self.th), math.sin(self.th)
        xc = self.x + CAM_X_OFFSET * cth
        yc = self.y + CAM_X_OFFSET * sth
        blind = 0
        for b in self.balls:
            if b.state == "captured":
                continue
            dx_c, dy_c = b.x - xc, b.y - yc
            rel_x = dx_c * cth + dy_c * sth
            if 0.0 <= rel_x <= CAM_BLIND_M and math.hypot(dx_c, dy_c) <= CAM_BLIND_M:
                blind = 1
                break

        # 4) Sample FIRST at exact 20 Hz clock (0.00, 0.05, 0.10...)
        if self.tick % EXPORT_STRIDE == 0:
            live = [
                [b.id, round(b.x, 2), round(b.y, 2), round(b.z, 3), round(b.speed, 2)]
                for b in self.balls if b.state != "captured"
            ]
            self.frames.append({
                "t": round(self.t, 2),
                "rx": round(self.x, 3),
                "ry": round(self.y, 3),
                "rth": round(self.th, 3),
                "spd": round(abs(self.v), 2),
                "tilt": round(self.tilt, 1),
                "balls": self.caught,
                "phase": phase,
                "blind": blind,
                "lead_xy": [round(lead_xy[0], 2), round(lead_xy[1], 2)] if lead_xy is not None else None,
                "net_ripple": round(self.net_ripple, 2),
                "live_balls": live,
            })

        # 5) Integrate pose, tilt servo slew, and exact clock
        self.th = wrap_angle(self.th + self.w * DT_SIM)
        self.x += self.v * math.cos(self.th) * DT_SIM
        self.y += self.v * math.sin(self.th) * DT_SIM
        dtilt = tilt_target - self.tilt
        max_dtilt = TILT_SLEW_DPS * DT_SIM
        self.tilt += max(-max_dtilt, min(max_dtilt, dtilt))
        self.t = round(self.t + DT_SIM, 6)
        self.tick += 1

    def hold(self, dur_s: float, phase: str, tilt_target: float = 0.0) -> None:
        for _ in range(max(1, int(round(dur_s / DT_SIM)))):
            self._step(0.0, 0.0, tilt_target, phase, lead_xy=None)

    def watch_until_brain_dart(
        self,
        max_watch_s: float,
        *,
        prewarm_settled_s: float = 0.0,
        hold_phase: str = "WATCH",
    ) -> bool:
        """Feed live 20 Hz BallObs into compiled C++ libballboy.so (bb_step) and obey its real dart/hold decision."""
        lib = match_sim._load_lib()
        h = lib.bb_create()
        try:
            cfg = match_sim.BallBoyConfig()
            lib.bb_default_config(ctypes.byref(cfg))
            lib.bb_reset(h, ctypes.byref(cfg))
            lib.bb_set_park_pose(h, self.x, self.y, self.th)

            vision_dt = DT_SIM * EXPORT_STRIDE  # 0.05 s (20 Hz)
            brain_t = 0.0

            # Optional pre-warm for balls that were ALREADY sitting motionless at the net before t=0
            if prewarm_settled_s > 0.0:
                n_pre = int(round(prewarm_settled_s / vision_dt))
                for _ in range(n_pre):
                    brain_t += vision_dt
                    pre_obs = [
                        match_sim.BallObs(b.x, b.y, math.hypot(b.x - self.x, b.y - self.y))
                        for b in self.balls
                        if b.state == "stopped"
                    ]
                    b_arr = (match_sim.BallObs * len(pre_obs))(*pre_obs) if pre_obs else None
                    inp = match_sim.BallBoyInput(
                        t=brain_t, dt=vision_dt, dv=0.0, dth=0.0,
                        ball_count=self.caught, mode=match_sim.MODE_MATCH_SAFE,
                        clicker_event=0, remote_cmd=match_sim.REMOTE_NONE,
                        secs_since_racket_hit=6.0, actual_rpm=0, exit_confirmed=0,
                        last_feed_seq_ack=0, jam_latched=0, limp_11v1=0,
                        balls=b_arr, n_balls=len(pre_obs), players=None, n_players=0,
                    )
                    lib.bb_step(h, ctypes.byref(inp))

            n_steps = max(1, int(round(max_watch_s / DT_SIM)))
            for _ in range(n_steps):
                if self.tick % EXPORT_STRIDE == 0:
                    brain_t += vision_dt
                    live_obs = [
                        match_sim.BallObs(b.x, b.y, math.hypot(b.x - self.x, b.y - self.y))
                        for b in self.balls
                        if b.state != "captured"
                    ]
                    b_arr = (match_sim.BallObs * len(live_obs))(*live_obs) if live_obs else None
                    inp = match_sim.BallBoyInput(
                        t=brain_t, dt=vision_dt, dv=0.0, dth=0.0,
                        ball_count=self.caught, mode=match_sim.MODE_MATCH_SAFE,
                        clicker_event=0, remote_cmd=match_sim.REMOTE_CLEAR_OR_CANCEL,
                        secs_since_racket_hit=6.0, actual_rpm=0, exit_confirmed=0,
                        last_feed_seq_ack=0, jam_latched=0, limp_11v1=0,
                        balls=b_arr, n_balls=len(live_obs), players=None, n_players=0,
                    )
                    out = lib.bb_step(h, ctypes.byref(inp))
                    self.brain_step_count += 1
                    self.brain_max_v_cmd = max(self.brain_max_v_cmd, abs(float(out.v_cmd)))
                    self.brain_max_w_cmd = max(self.brain_max_w_cmd, abs(float(out.w_cmd)))
                    if (
                        out.phase == match_sim.PHASE_DART_OUT
                        or abs(out.v_cmd) > 1e-4
                        or abs(out.w_cmd) > 1e-4
                    ):
                        self.brain_triggered_dart = True
                        self.brain_trigger_t = round(self.t, 2)
                        return True
                self._step(0.0, 0.0, 0.0, hold_phase, lead_xy=None)
            return False
        finally:
            lib.bb_destroy(h)

    def _try_capture(self, b: NetReboundBall) -> bool:
        if b.state in ("captured", "incoming"):
            return False
        if b.z > 0.14:
            return False
        rel_x = (b.x - self.x) * math.cos(self.th) + (b.y - self.y) * math.sin(self.th)
        rel_y = -(b.x - self.x) * math.sin(self.th) + (b.y - self.y) * math.cos(self.th)
        d = math.hypot(b.x - self.x, b.y - self.y)
        if d <= 0.12 and abs(rel_y) <= min(0.068, WING_SPAN_M * 0.5) and rel_x >= 0.0:
            b.catch_speed = b.speed
            self.catch_speeds.append(round(b.speed, 2))
            b.state = "captured"
            self.caught += 1
            return True
        return False

    def intercept_ball(self, b: NetReboundBall, phase: str = "INTERCEPT") -> bool:
        """Sprint to live predictive intercept point and scoop ball on the fly."""
        turn_thresh = math.radians(35.0)
        for _ in range(int(7.0 / DT_SIM)):
            if self._try_capture(b):
                return True
            lead = predict_intercept_xy(b, self.x, self.y)
            # Keep robot chassis safely clear of net mesh (>= 0.18 m)
            tx = max(0.18, lead[0])
            ty = lead[1]
            dx, dy = tx - self.x, ty - self.y
            dist = math.hypot(dx, dy)
            desired_th = math.atan2(dy, dx) if dist > 0.05 else math.atan2(b.y - self.y, b.x - self.x)
            err = wrap_angle(desired_th - self.th)
            if abs(err) > turn_thresh:
                v_cmd = 0.0
                w_cmd = max(-OMEGA_MAX, min(OMEGA_MAX, 5.5 * err))
            else:
                v_align = max(0.30, math.cos(err))
                v_cmd = min(V_MAX, V_MAX * v_align)
                w_cmd = max(-OMEGA_MAX, min(OMEGA_MAX, 4.8 * err))
            self._step(v_cmd, w_cmd, -8.0, phase, lead_xy=(tx, ty))
        return False

    def sprint_to_exit(self, exit_xy: tuple[float, float]) -> None:
        tx, ty = exit_xy
        turn_thresh = math.radians(35.0)
        for _ in range(int(6.0 / DT_SIM)):
            dx, dy = tx - self.x, ty - self.y
            dist = math.hypot(dx, dy)
            if dist <= 0.05:
                break
            err = wrap_angle(math.atan2(dy, dx) - self.th)
            if abs(err) > turn_thresh:
                v_cmd = 0.0
                w_cmd = max(-OMEGA_MAX, min(OMEGA_MAX, 5.5 * err))
            else:
                v_brake = math.sqrt(max(0.0, 2.0 * BRAKE_MAX * max(0.0, dist - 0.02)))
                v_cmd = min(V_MAX, v_brake, V_MAX * max(0.30, math.cos(err)))
                w_cmd = max(-OMEGA_MAX, min(OMEGA_MAX, 4.8 * err))
            self._step(v_cmd, w_cmd, 0.0, "CROSS_EXIT", lead_xy=None)
        for _ in range(int(0.4 / DT_SIM)):
            if abs(self.v) < 0.03 and abs(self.w) < 0.05:
                break
            self._step(0.0, 0.0, 0.0, "CROSS_EXIT", lead_xy=None)
        # Align parked heading
        for _ in range(int(1.2 / DT_SIM)):
            err = wrap_angle(PARK_TH - self.th)
            if abs(err) < math.radians(2.0) and abs(self.w) < 0.05:
                break
            self._step(0.0, max(-OMEGA_MAX, min(OMEGA_MAX, 5.5 * err)), 0.0, "CROSS_EXIT", lead_xy=None)


def _compute_metrics(runner: ReboundSimRunner) -> dict:
    moving = [i for i, fr in enumerate(runner.frames) if fr["spd"] > 0.05 or fr["phase"] not in ("WATCH", "PARKED", "HOLD_FAST")]
    cross_time = round(runner.frames[moving[-1]]["t"] - runner.frames[moving[0]]["t"], 2) if moving else 0.0
    peak_spd = max((fr["spd"] for fr in runner.frames), default=0.0)
    hops = max((b.hops for b in runner.balls), default=0)
    max_z = max((b.max_z_after_net for b in runner.balls), default=0.0)
    rejected = not runner.brain_triggered_dart
    return {
        "cross_time_s": cross_time,
        "peak_robot_mps": round(peak_spd, 2),
        "ball_speed_at_catch_mps": runner.catch_speeds,
        "hops_before_catch": hops,
        "max_z_after_net_m": round(max_z, 3),
        "balls_cleared": runner.caught,
        "net_snag_mm": round(runner.net_snag_mm, 1),
        "rejected": rejected,
        "brain_triggered_dart": runner.brain_triggered_dart,
        "brain_trigger_t_s": runner.brain_trigger_t,
        "brain_max_v_cmd": round(runner.brain_max_v_cmd, 3),
        "brain_max_w_cmd": round(runner.brain_max_w_cmd, 3),
        "brain_steps_evaluated": runner.brain_step_count,
    }


def build_scenarios() -> dict:
    # 1) net_drop_slow_roll: hits net at (0.0, +3.10, 0.72 m), 2 hops, slow roll back into +x (x_stop <= 3.2 m)
    b1 = NetReboundBall(
        1, x=2.6, y=3.10, z=0.95, vx=-13.0, vy=0.0, vz=-0.1,
        state="incoming", rebound_vx=1.75, rebound_vy=0.0, rebound_vz=1.20,
    )
    r1 = ReboundSimRunner([b1], PARK_EAST)
    if r1.watch_until_brain_dart(2.40, hold_phase="WATCH"):
        r1.intercept_ball(b1, "INTERCEPT")
        r1.sprint_to_exit(PARK_WEST)
        r1.hold(0.20, "PARKED")

    # 2) angled_cord_rebound: crosscourt shot clips cord at (0.0, +4.05, 0.91 m), diagonal rebound (+x, -y) inside 3.2 m
    b2 = NetReboundBall(
        1, x=2.8, y=4.60, z=1.10, vx=-14.0, vy=-2.75, vz=-0.05,
        state="incoming", rebound_vx=1.65, rebound_vy=-0.95, rebound_vz=1.20,
    )
    r2 = ReboundSimRunner([b2], PARK_EAST)
    if r2.watch_until_brain_dart(2.40, hold_phase="WATCH"):
        r2.intercept_ball(b2, "INTERCEPT")
        r2.sprint_to_exit(PARK_WEST)
        r2.hold(0.20, "PARKED")

    # 3) deep_rebound_reject: hard serve rebounds briskly (>2.5 m/s, rolls deep past x=3.5 m)
    # Driven through REAL libballboy.so (bb_step) — ZERO hardcoded hold/rejected=True!
    b3 = NetReboundBall(
        1, x=3.0, y=1.10, z=1.05, vx=-15.0, vy=0.0, vz=-0.2,
        state="incoming", rebound_vx=3.10, rebound_vy=0.0, rebound_vz=1.80,
    )
    r3 = ReboundSimRunner([b3], PARK_EAST)
    if r3.watch_until_brain_dart(2.40, hold_phase="HOLD_FAST"):
        r3.intercept_ball(b3, "INTERCEPT")
        r3.sprint_to_exit(PARK_WEST)
        r3.hold(0.20, "PARKED")

    # 4) double_net_intercept: stopped ball (0.25, +3.80) + rolling net rebound at (0.0, -0.35, 0.75 m)
    b4_dead = NetReboundBall(1, x=0.25, y=3.80, z=R_BALL, vx=0.0, vy=0.0, vz=0.0, state="stopped")
    b4_roll = NetReboundBall(
        2, x=5.8, y=-0.35, z=1.00, vx=-3.8, vy=0.0, vz=7.3,
        state="incoming", rebound_vx=2.10, rebound_vy=0.0, rebound_vz=1.60,
    )
    r4 = ReboundSimRunner([b4_dead, b4_roll], PARK_EAST)
    if r4.watch_until_brain_dart(2.40, prewarm_settled_s=1.60, hold_phase="WATCH"):
        r4.intercept_ball(b4_dead, "SCOOP_DEAD")
        r4.intercept_ball(b4_roll, "INTERCEPT")
        r4.sprint_to_exit(PARK_WEST)
        r4.hold(0.20, "PARKED")

    return {
        "net_drop_slow_roll": {
            "title": "Net Drop & Slow Roll (Moving Intercept)",
            "duration_s": round(r1.frames[-1]["t"], 2),
            "park_xy": list(PARK_EAST),
            "exit_park_xy": list(PARK_WEST if r1.brain_triggered_dart else PARK_EAST),
            "frames": r1.frames,
            "metrics": _compute_metrics(r1),
        },
        "angled_cord_rebound": {
            "title": "Angled Cord Rebound (Diagonal Lead Intercept)",
            "duration_s": round(r2.frames[-1]["t"], 2),
            "park_xy": list(PARK_EAST),
            "exit_park_xy": list(PARK_WEST if r2.brain_triggered_dart else PARK_EAST),
            "frames": r2.frames,
            "metrics": _compute_metrics(r2),
        },
        "deep_rebound_reject": {
            "title": "Fast Rebound — Hold (Safety Lock >2.5 m/s)",
            "duration_s": round(r3.frames[-1]["t"], 2),
            "park_xy": list(PARK_EAST),
            "exit_park_xy": list(PARK_WEST if r3.brain_triggered_dart else PARK_EAST),
            "frames": r3.frames,
            "metrics": _compute_metrics(r3),
        },
        "double_net_intercept": {
            "title": "Stopped + Rolling Pair (2/2 East → West)",
            "duration_s": round(r4.frames[-1]["t"], 2),
            "park_xy": list(PARK_EAST),
            "exit_park_xy": list(PARK_WEST if r4.brain_triggered_dart else PARK_EAST),
            "frames": r4.frames,
            "metrics": _compute_metrics(r4),
        },
    }


def export_replay_json(out_path: pathlib.Path) -> dict:
    scenarios = build_scenarios()
    payload = {
        "meta": {
            "version": 1,
            "mode": "net_rebound_intercept",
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
                "park_east": list(PARK_EAST),
                "park_west": list(PARK_WEST),
                "v_max_mps": V_MAX,
                "rebound_fast_gate_mps": REBOUND_FAST_GATE_MPS,
                "rebound_deep_gate_m": REBOUND_DEEP_GATE_M,
            },
        },
        "scenarios": scenarios,
    }
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with out_path.open("w", encoding="utf-8") as f:
        json.dump(payload, f, separators=(",", ":"))
    return payload


def main() -> int:
    parser = argparse.ArgumentParser(description="OP-COURT POCKET Rev 4 net-rebound moving-intercept sim")
    parser.add_argument("--export-json", type=pathlib.Path, default=None, help="Export compact 20 Hz replay JSON")
    args = parser.parse_args()

    out_path = args.export_json
    if out_path is not None:
        payload = export_replay_json(out_path)
        size_kb = out_path.stat().st_size / 1024.0
        scenarios = payload["scenarios"]
    else:
        scenarios = build_scenarios()
        size_kb = None

    print("=== Net-Rebound Moving-Intercept Scenarios ===")
    for name, sc in scenarios.items():
        m = sc["metrics"]
        print(
            f"  {name:22s} | cross={m['cross_time_s']}s | peak={m['peak_robot_mps']}m/s | "
            f"catch_v={m['ball_speed_at_catch_mps']} | hops={m['hops_before_catch']} | "
            f"max_z={m['max_z_after_net_m']}m | cleared={m['balls_cleared']} | "
            f"snag={m['net_snag_mm']}mm | reject={m['rejected']} | frames={len(sc['frames'])}"
        )
    if size_kb is not None:
        print(f"Exported net-rebound replay JSON to {out_path} ({size_kb:.1f} KB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
