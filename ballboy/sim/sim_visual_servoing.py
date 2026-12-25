#!/usr/bin/env python3
"""Visual-servoing & camera homography simulator for OP-COURT POCKET Rev 5.

Models:
  - Rev 5 camera mount: X = +68 mm, Y = 0 mm, Z = 269 mm above court
  - Chassis stance: anti-faceplant drive axle X = +100 mm, 180 mm track, Ø 65 mm wheels, rear caster X = -100 mm
  - Intake geometry: 220 mm compliant TPU wings (±70 mm capture envelope), 122 mm 45° funnel, 44 mm open-bottom U-slot
  - Exact pinhole ground-plane homography + inverse projection, pixel noise/jitter,
    and < 15 cm near-field blind spot with odometry dead-reckoning handoff.

Stress tests:
  1. 3 Hz parked watch -> 15 Hz active dart frame-rate switching (latency + dropped frames)
  2. Practice-mode >= 4.5 s racket-silence gating + settled ball dwell (1.5 s, < 0.35 m/s)
  3. Match-mode clicker double-tap arming (0 false darts on 2nd-serve pauses) & < 2.0 m abort
  4. Blind-spot dead-reckoning capture accuracy across -65 mm .. +65 mm off-center approaches

Usage:
  python3 ballboy/sim/sim_visual_servoing.py
  python3 ballboy/sim/sim_visual_servoing.py --export-json /tmp/visual_servoing_summary.json
"""

from __future__ import annotations

import argparse
import json
import math
import pathlib
import random
import sys
from dataclasses import dataclass
from typing import Dict, List, Optional, Tuple

SIM_DIR = pathlib.Path(__file__).resolve().parent
if str(SIM_DIR) not in sys.path:
    sys.path.insert(0, str(SIM_DIR))
import ballboy_physics as phys  # noqa: E402

SPEC_PATH = phys.SPEC_PATH
DEFAULT_BALL_RADIUS_M = phys.R_BALL_NOM  # ITF Ø 67 mm
_SPEC = phys.load_spec()
_HW = _SPEC["hardware"]

# Canonical Rev 7.1 constants synced from ballboy_spec.json & ballboy_physics.py
BATT_V_NOM = phys.BATT_V_NOM
BATT_R_INT_OHM = phys.BATT_R_INT_OHM
TOSS_LIMP_V = phys.TOSS_LIMP_V
DRIVE_CUTOFF_V = phys.DRIVE_CUTOFF_V
V_MAX_GOVERNED_MPS = phys.V_MAX_GOVERNED_MPS
MU_ROLL = phys.MU_ROLL_COURT
WING_SPAN_M = phys.WING_SPAN_M
TRACK_WIDTH_M = phys.TRACK_WIDTH_M


def load_spec() -> dict:
    return phys.load_spec()


def _wrap_angle(rad: float) -> float:
    return math.atan2(math.sin(rad), math.cos(rad))


def _clamp(val: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, val))


def _mat3_mul_vec(m: List[List[float]], v: Tuple[float, float, float]) -> Tuple[float, float, float]:
    return (
        m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
        m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
        m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2],
    )


def _mat3_inv(m: List[List[float]]) -> List[List[float]]:
    a, b, c = m[0]
    d, e, f = m[1]
    g, h, i = m[2]
    det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
    if abs(det) < 1e-12:
        raise ValueError("Singular 3x3 homography matrix")
    inv_det = 1.0 / det
    return [
        [(e * i - f * h) * inv_det, (c * h - b * i) * inv_det, (b * f - c * e) * inv_det],
        [(f * g - d * i) * inv_det, (a * i - c * g) * inv_det, (c * d - a * f) * inv_det],
        [(d * h - e * g) * inv_det, (b * g - a * h) * inv_det, (a * e - b * d) * inv_det],
    ]


@dataclass(frozen=True)
class Rev4CameraModel:
    """Exact pinhole camera mounted on the Rev 7.1 Z14 open-skeleton frame (alias kept for compatibility)."""

    x_m: float = 0.0772         # +77.2 mm in pod midpoint frame (-22.8 mm behind +100 mm drive axle)
    y_m: float = 0.0540         # +54.0 mm lateral lens offset on Z14 skeleton mount (Rev 7.1!)
    z_m: float = 0.2930         # 293.0 mm above court surface (Rev 7.1!)
    pitch_down_deg: float = 31.0
    width_px: int = 640
    height_px: int = 480
    hfov_deg: float = 72.0
    vfov_deg: float = 64.0
    blind_spot_m: float = 0.150  # < 15 cm near-field blind spot (chassis/wing lip occlusion)
    max_range_m: float = 8.0
    pixel_noise_sigma_px: float = 1.2

    @property
    def pitch_rad(self) -> float:
        return math.radians(self.pitch_down_deg)

    @property
    def fx(self) -> float:
        return (self.width_px / 2.0) / math.tan(math.radians(self.hfov_deg) / 2.0)

    @property
    def fy(self) -> float:
        return (self.height_px / 2.0) / math.tan(math.radians(self.vfov_deg) / 2.0)

    @property
    def cx(self) -> float:
        return self.width_px / 2.0

    @property
    def cy(self) -> float:
        return self.height_px / 2.0

    @property
    def optical_near_ground_m(self) -> float:
        """Ground distance ahead of camera where the bottom image row intersects Z=0."""
        bottom_angle_rad = self.pitch_rad + math.radians(self.vfov_deg) / 2.0
        return self.z_m / math.tan(bottom_angle_rad)

    @property
    def optical_far_ground_m(self) -> Optional[float]:
        """Ground distance ahead of camera where top image row hits Z=0, or None if above horizon."""
        top_angle_rad = self.pitch_rad - math.radians(self.vfov_deg) / 2.0
        if top_angle_rad <= 1e-4:
            return None
        return self.z_m / math.tan(top_angle_rad)

    def ground_to_image_homography(self, plane_z_m: float = 0.0) -> List[List[float]]:
        """3x3 planar homography mapping body-frame (X_b, Y_b, 1) on Z=plane_z_m -> (u*w, v*w, w)."""
        sp = math.sin(self.pitch_rad)
        cp = math.cos(self.pitch_rad)
        dz = plane_z_m - self.z_m

        # Camera frame coordinates for body point (X_b, Y_b, plane_z_m):
        #   x_c = -Y_b + y_m
        #   y_c = -sp*(X_b - x_m) - cp*dz
        #   z_c =  cp*(X_b - x_m) - sp*dz
        r_to_c = [
            [0.0, -1.0, self.y_m],
            [-sp, 0.0, sp * self.x_m - cp * dz],
            [cp, 0.0, -cp * self.x_m - sp * dz],
        ]
        k = [
            [self.fx, 0.0, self.cx],
            [0.0, self.fy, self.cy],
            [0.0, 0.0, 1.0],
        ]
        # H = K @ r_to_c
        h = [[0.0] * 3 for _ in range(3)]
        for r in range(3):
            for c in range(3):
                h[r][c] = sum(k[r][m] * r_to_c[m][c] for m in range(3))
        return h

    def image_to_ground_homography(self, plane_z_m: float = 0.0) -> List[List[float]]:
        return _mat3_inv(self.ground_to_image_homography(plane_z_m=plane_z_m))

    def project_body_point(
        self,
        x_b: float,
        y_b: float,
        z_b: float = DEFAULT_BALL_RADIUS_M,
        pitch_offset_deg: float = 0.0,
    ) -> Optional[Tuple[float, float, float]]:
        """Project body-frame point to (u, v, z_cam). Returns None if behind camera or out of frame."""
        dx = x_b - self.x_m
        dy = y_b - self.y_m
        dz = z_b - self.z_m
        pitch = self.pitch_rad + math.radians(pitch_offset_deg)
        sp = math.sin(pitch)
        cp = math.cos(pitch)

        x_c = -dy
        y_c = -sp * dx - cp * dz
        z_c = cp * dx - sp * dz
        if z_c <= 0.02:
            return None
        u = self.fx * (x_c / z_c) + self.cx
        v = self.fy * (y_c / z_c) + self.cy
        if not (0.0 <= u < self.width_px and 0.0 <= v < self.height_px):
            return None
        return (u, v, z_c)

    def unproject_pixel_to_plane(
        self, u: float, v: float, plane_z_m: float = DEFAULT_BALL_RADIUS_M
    ) -> Optional[Tuple[float, float]]:
        """Back-project pixel (u, v) to body-frame (X_b, Y_b) on horizontal plane Z = plane_z_m."""
        xn = (u - self.cx) / self.fx
        yn = (v - self.cy) / self.fy
        sp = math.sin(self.pitch_rad)
        cp = math.cos(self.pitch_rad)

        rx = -sp * yn + cp
        ry = -xn
        rz = -cp * yn - sp
        if rz >= -1e-4:
            return None
        t = (plane_z_m - self.z_m) / rz
        if t <= 0.0:
            return None
        return (self.x_m + t * rx, self.y_m + t * ry)

    def observe_ball_body(
        self,
        x_b: float,
        y_b: float,
        rng: Optional[random.Random] = None,
        add_noise: bool = True,
        z_b: float = DEFAULT_BALL_RADIUS_M,
        pitch_shake_deg: float = 0.0,
    ) -> Dict[str, object]:
        """Simulate camera detection + homography unprojection (with optional uncompensated pitch shake)."""
        dx_cam = x_b - self.x_m
        horiz_dist = math.hypot(dx_cam, y_b - self.y_m)
        if dx_cam < self.blind_spot_m:
            return {"visible": False, "reason": "blind_spot", "dx_cam_m": dx_cam}
        if horiz_dist > self.max_range_m:
            return {"visible": False, "reason": "out_of_range", "dx_cam_m": dx_cam}

        proj = self.project_body_point(x_b, y_b, z_b=z_b, pitch_offset_deg=pitch_shake_deg)
        if proj is None:
            return {"visible": False, "reason": "out_of_fov", "dx_cam_m": dx_cam}
        u, v, z_c = proj
        if add_noise and rng is not None and self.pixel_noise_sigma_px > 0.0:
            u = _clamp(u + rng.gauss(0.0, self.pixel_noise_sigma_px), 0.0, self.width_px - 1.0)
            v = _clamp(v + rng.gauss(0.0, self.pixel_noise_sigma_px), 0.0, self.height_px - 1.0)
        # Unproject using NOMINAL pitch (so pitch_shake_deg injects true uncompensated ground-plane distortion!)
        est = self.unproject_pixel_to_plane(u, v, plane_z_m=z_b)
        if est is None:
            return {"visible": False, "reason": "above_horizon", "dx_cam_m": dx_cam}
        return {
            "visible": True,
            "reason": "ok",
            "u_px": u,
            "v_px": v,
            "z_cam_m": z_c,
            "dx_cam_m": dx_cam,
            "x_est_m": est[0],
            "y_est_m": est[1],
        }


@dataclass(frozen=True)
class Rev4Chassis:
    drive_axle_x_m: float = float(_HW["drive_axle_x_mm"]) / 1000.0
    rear_caster_x_m: float = float(_HW["rear_caster_x_mm"]) / 1000.0
    track_width_m: float = float(_HW["track_width_mm"]) / 1000.0       # 0.211 m (211 mm)
    wheel_diameter_m: float = float(_HW["wheel_diameter_mm"]) / 1000.0 # 0.065 m (65 mm)
    wing_span_m: float = float(_HW["wing_span_mm"]) / 1000.0           # 0.248 m (248 mm Rev 7.1!)
    funnel_width_m: float = float(_HW["funnel_width_mm"]) / 1000.0     # 0.122 m (122 mm)
    capture_envelope_half_m: float = 0.070
    open_bottom_slot_m: float = float(_HW["open_bottom_slot_mm"]) / 1000.0
    intake_capture_x_m: float = 0.045


def evaluate_homography_accuracy(cam: Rev4CameraModel, seed: int = 7) -> dict:
    rng = random.Random(seed)
    h_fwd = cam.ground_to_image_homography(plane_z_m=0.0)
    h_inv = cam.image_to_ground_homography(plane_z_m=0.0)

    max_rt_err_mm = 0.0
    for x in (0.22, 0.35, 0.75, 1.5, 2.5, 4.0):
        for y in (-0.4, -0.15, 0.0, 0.15, 0.4):
            u_w, v_w, w = _mat3_mul_vec(h_fwd, (x, y, 1.0))
            u, v = u_w / w, v_w / w
            xb_w, yb_w, wb = _mat3_mul_vec(h_inv, (u, v, 1.0))
            err_mm = math.hypot(xb_w / wb - x, yb_w / wb - y) * 1000.0
            max_rt_err_mm = max(max_rt_err_mm, err_mm)

    jitter_stats = {}
    for d in (0.30, 1.00, 2.50):
        errs_mm = []
        for _ in range(400):
            obs = cam.observe_ball_body(cam.x_m + d, 0.0, rng=rng, add_noise=True)
            if obs["visible"]:
                ex = float(obs["x_est_m"]) - (cam.x_m + d)
                ey = float(obs["y_est_m"])
                errs_mm.append(math.hypot(ex, ey) * 1000.0)
        mean_err = sum(errs_mm) / len(errs_mm) if errs_mm else None
        key = f"jitter_err_mm_at_{str(d).replace('.', '_')}m"
        jitter_stats[key] = round(mean_err, 2) if mean_err is not None else None

    return {
        "round_trip_max_err_mm": round(max_rt_err_mm, 8),
        "optical_near_ground_m": round(cam.optical_near_ground_m, 4),
        "optical_far_ground_m": round(cam.optical_far_ground_m, 4) if cam.optical_far_ground_m is not None else None,
        "blind_spot_cutoff_m": cam.blind_spot_m,
        **jitter_stats,
    }


def simulate_framerate_switching(seed: int = 11) -> dict:
    """Stress-test 3 Hz parked watch -> 15 Hz active dart switching with latency & frame drops."""
    spec = load_spec()
    watch_hz = float(spec["vision"]["watch_vision_hz"])      # 3 Hz
    active_hz = float(spec["vision"]["active_vision_hz"])    # 15 Hz
    rng = random.Random(seed)

    dt = 0.005
    t_end = 10.0
    t_dart_trigger = 3.0
    t_return_park = 7.2
    switch_ramp_s = 0.140  # pipeline reconfiguration latency from 3 Hz -> 15 Hz
    drop_prob_active = 0.08
    max_coast_s = 0.45

    mode = "WATCH"
    returned_to_park = False
    next_capture_t = 0.0
    switch_complete_t: Optional[float] = None
    first_active_frame_t: Optional[float] = None
    last_good_det_t: Optional[float] = None
    lost_target_aborts = 0
    max_inter_frame_gap_active_s = 0.0
    last_delivered_active_t: Optional[float] = None

    watch_frames = 0
    active_frames_attempted = 0
    active_frames_delivered = 0
    active_frames_dropped = 0
    post_dart_watch_frames = 0
    infer_latencies_ms: List[float] = []
    rate_timeline: List[dict] = []

    step = 0
    while step * dt <= t_end + 1e-9:
        t = step * dt
        if mode == "WATCH" and (not returned_to_park) and t >= t_dart_trigger:
            mode = "SWITCHING_UP"
            switch_complete_t = t + switch_ramp_s
            next_capture_t = min(next_capture_t, switch_complete_t)
        elif mode == "ACTIVE" and t >= t_return_park:
            mode = "WATCH"
            returned_to_park = True
            next_capture_t = t + (1.0 / watch_hz)

        if mode == "SWITCHING_UP" and switch_complete_t is not None and t >= switch_complete_t:
            mode = "ACTIVE"

        if t >= next_capture_t - 1e-9:
            if mode == "WATCH":
                infer_ms = 62.0 + rng.uniform(-6.0, 8.0)
                watch_frames += 1
                if t >= t_return_park:
                    post_dart_watch_frames += 1
                last_good_det_t = t
                next_capture_t = next_capture_t + (1.0 / watch_hz)
                infer_latencies_ms.append(infer_ms)
                rate_timeline.append({"t_s": round(t, 3), "hz": watch_hz, "mode": mode, "dropped": False})
            elif mode == "ACTIVE":
                active_frames_attempted += 1
                infer_ms = 40.0 + rng.uniform(-5.0, 7.0)
                # Inject deterministic burst drop near peak turn acceleration (4.20..4.34 s) + random drops
                in_burst = 4.20 <= t <= 4.34
                dropped = in_burst or (rng.random() < drop_prob_active)
                if dropped:
                    active_frames_dropped += 1
                else:
                    active_frames_delivered += 1
                    if first_active_frame_t is None:
                        first_active_frame_t = t
                    if last_delivered_active_t is not None:
                        max_inter_frame_gap_active_s = max(
                            max_inter_frame_gap_active_s, t - last_delivered_active_t
                        )
                    last_delivered_active_t = t
                    last_good_det_t = t
                infer_latencies_ms.append(infer_ms)
                rate_timeline.append({"t_s": round(t, 3), "hz": active_hz, "mode": mode, "dropped": dropped})
                next_capture_t = next_capture_t + (1.0 / active_hz)

        if mode == "ACTIVE" and last_good_det_t is not None and (t - last_good_det_t) > max_coast_s:
            lost_target_aborts += 1
            last_good_det_t = t  # prevent repeated counting

        step += 1

    active_duration_s = t_return_park - (t_dart_trigger + switch_ramp_s)
    watch_pre_duration_s = t_dart_trigger
    watch_pre_frames = watch_frames - post_dart_watch_frames
    measured_watch_hz = watch_pre_frames / watch_pre_duration_s
    measured_active_attempted_hz = active_frames_attempted / active_duration_s
    measured_active_delivered_hz = active_frames_delivered / active_duration_s
    switch_latency_ms = ((first_active_frame_t - t_dart_trigger) * 1000.0) if first_active_frame_t else 0.0

    passed = (
        2.5 <= measured_watch_hz <= 3.5
        and 14.0 <= measured_active_attempted_hz <= 16.0
        and measured_active_delivered_hz >= 12.0
        and switch_latency_ms <= 220.0
        and lost_target_aborts == 0
        and post_dart_watch_frames >= 7
    )
    return {
        "passed": passed,
        "watch_hz_target": watch_hz,
        "active_hz_target": active_hz,
        "measured_watch_hz": round(measured_watch_hz, 2),
        "measured_active_attempted_hz": round(measured_active_attempted_hz, 2),
        "measured_active_delivered_hz": round(measured_active_delivered_hz, 2),
        "switch_latency_ms": round(switch_latency_ms, 1),
        "active_frames_attempted": active_frames_attempted,
        "active_frames_delivered": active_frames_delivered,
        "active_frames_dropped": active_frames_dropped,
        "drop_rate_pct": round(100.0 * active_frames_dropped / max(1, active_frames_attempted), 1),
        "max_inter_frame_gap_active_s": round(max_inter_frame_gap_active_s, 3),
        "mean_infer_latency_ms": round(sum(infer_latencies_ms) / max(1, len(infer_latencies_ms)), 1),
        "lost_target_aborts": lost_target_aborts,
        "returned_to_watch_frames": post_dart_watch_frames,
        "timeline": rate_timeline,
    }


def simulate_practice_gating() -> dict:
    """Stress-test Practice-mode >= 4.5 s racket-silence gating + 1.5 s settled-ball dwell (< 0.35 m/s)."""
    spec = load_spec()
    silence_min_s = float(spec["vision"]["racket_silence_min_sec"])   # 4.5 s
    settled_speed_mps = float(spec["vision"]["ball_settled_speed_mps"])  # 0.35 m/s
    settled_dwell_min_s = float(spec["vision"]["ball_settled_dwell_sec"])  # 1.5 s
    rally_fast_mps = float(spec["vision"]["rally_fast_ball_mps"])     # 2.5 m/s

    dt = 0.05
    t_end = 18.0
    # Racket hit events: rally ends at t=6.0 (so silence >= 4.5 at t=10.5),
    # note the early pause between t=2.0 and t=5.2 (3.2 s < 4.5 s) MUST NOT trigger a dart.
    racket_hits_s = [0.4, 2.0, 5.2, 6.0]

    def ball_speed_at(t: float) -> float:
        if t < 1.8:
            return 3.8  # active fast rally ball
        if 1.8 <= t < 5.0:
            return 0.12  # settled briefly during 3.2 s pause (must be blocked by silence gate!)
        if 5.0 <= t < 6.4:
            return 3.2  # new racket hit!
        if 6.4 <= t < 11.2:
            return 0.55  # still rolling too fast (> 0.35 m/s) even past 4.5 s silence!
        return 0.05      # finally settles at t=11.2 -> dwell completes at t=12.7

    last_racket_hit_s = 0.0
    settled_dwell_s = 0.0
    blocked_by_silence = 0
    blocked_by_speed_or_dwell = 0
    false_darts = 0
    dart_triggered = False
    dart_time_s: Optional[float] = None
    silence_at_dart_s: Optional[float] = None
    dwell_at_dart_s: Optional[float] = None
    timeline: List[dict] = []

    step = 0
    while step * dt <= t_end + 1e-9:
        t = round(step * dt, 3)
        for hit_t in racket_hits_s:
            if abs(t - hit_t) < dt * 0.5:
                last_racket_hit_s = t
                settled_dwell_s = 0.0

        speed = ball_speed_at(t)
        silence_s = t - last_racket_hit_s

        if speed >= rally_fast_mps:
            settled_dwell_s = 0.0
        elif speed < settled_speed_mps:
            settled_dwell_s += dt
        else:
            settled_dwell_s = 0.0

        gate_silence_ok = silence_s >= silence_min_s
        gate_ball_ok = settled_dwell_s >= settled_dwell_min_s
        eligible = gate_silence_ok and gate_ball_ok

        if not dart_triggered:
            if gate_ball_ok and not gate_silence_ok:
                blocked_by_silence += 1
            elif gate_silence_ok and not gate_ball_ok:
                blocked_by_speed_or_dwell += 1

            if eligible:
                if t < 12.6:
                    false_darts += 1
                else:
                    dart_triggered = True
                    dart_time_s = t
                    silence_at_dart_s = silence_s
                    dwell_at_dart_s = settled_dwell_s

        if step % 10 == 0 or (dart_time_s is not None and abs(t - dart_time_s) < dt * 0.5):
            timeline.append(
                {
                    "t_s": t,
                    "silence_s": round(silence_s, 2),
                    "ball_speed_mps": round(speed, 2),
                    "dwell_s": round(settled_dwell_s, 2),
                    "dart_armed": dart_triggered,
                }
            )
        step += 1

    passed = (
        dart_triggered
        and false_darts == 0
        and blocked_by_silence > 0
        and blocked_by_speed_or_dwell > 0
        and (silence_at_dart_s is not None and silence_at_dart_s >= silence_min_s)
        and (dwell_at_dart_s is not None and dwell_at_dart_s >= settled_dwell_min_s)
    )
    return {
        "passed": passed,
        "silence_min_req_s": silence_min_s,
        "settled_speed_max_mps": settled_speed_mps,
        "settled_dwell_min_req_s": settled_dwell_min_s,
        "false_darts_during_rally": false_darts,
        "blocked_by_silence_ticks": blocked_by_silence,
        "blocked_by_speed_or_dwell_ticks": blocked_by_speed_or_dwell,
        "dart_triggered": dart_triggered,
        "dart_time_s": round(dart_time_s, 2) if dart_time_s is not None else None,
        "silence_at_dart_s": round(silence_at_dart_s, 2) if silence_at_dart_s is not None else None,
        "dwell_at_dart_s": round(dwell_at_dart_s, 2) if dwell_at_dart_s is not None else None,
        "timeline": timeline,
    }


def simulate_match_clicker_and_abort() -> dict:
    """Stress-test Match-mode clicker double-tap arming & < 2.0 m player-proximity abort."""
    spec = load_spec()
    abort_dist_m = float(spec["vision"]["person_dart_abort_m"])  # 2.0 m
    double_tap_window_s = 0.60

    dt = 0.02
    t_end = 20.0
    # Event schedule:
    #   2.0..10.0 s : 2nd-serve pause (ball settled, silence=8 s, NO clicker) -> 0 darts
    #   7.5 s       : single accidental clicker tap -> MUST NOT arm
    #   11.0, 11.32 : valid double-tap (0.32 s <= 0.60 s) -> ARMED -> darts safely (player at 5.2 m)
    #   15.2, 15.55 : valid double-tap -> ARMED -> dart begins, player steps to 1.85 m at t=16.20 s -> ABORT!
    clicker_taps_s = [7.50, 11.00, 11.32, 15.20, 15.55]

    def player_dist_at(t: float) -> float:
        if 16.20 <= t <= 18.00:
            return 1.85  # steps inside 2.0 m abort bubble!
        return 5.20

    last_tap_t: Optional[float] = None
    armed = False
    state = "PARK_WATCH"
    robot_speed_mps = 0.0
    max_decel_mps2 = 3.2
    abort_start_t: Optional[float] = None
    abort_stop_t: Optional[float] = None
    abort_stop_dist_m = 0.0

    false_darts_2nd_serve = 0
    false_darts_single_tap = 0
    double_tap_arms = 0
    player_aborts = 0
    dart_completed_count = 0
    dart_timer_s = 0.0
    timeline: List[dict] = []

    step = 0
    while step * dt <= t_end + 1e-9:
        t = round(step * dt, 3)

        # Process clicker taps
        for tap_t in clicker_taps_s:
            if abs(t - tap_t) < dt * 0.5:
                if last_tap_t is not None and (t - last_tap_t) <= double_tap_window_s:
                    armed = True
                    double_tap_arms += 1
                    last_tap_t = None
                else:
                    last_tap_t = t

        p_dist = player_dist_at(t)

        if state == "PARK_WATCH":
            robot_speed_mps = 0.0
            if armed:
                state = "ACTIVE_DART"
                dart_timer_s = 0.0
                robot_speed_mps = 0.85
                armed = False
                if t < 10.5:
                    false_darts_2nd_serve += 1
                    false_darts_single_tap += 1
        elif state == "ACTIVE_DART":
            dart_timer_s += dt
            robot_speed_mps = 0.85
            if p_dist < abort_dist_m:
                state = "ABORT_BRAKE"
                player_aborts += 1
                abort_start_t = t
                abort_stop_dist_m = 0.0
            elif dart_timer_s >= 2.2:
                state = "PARK_WATCH"
                dart_completed_count += 1
                robot_speed_mps = 0.0
        elif state == "ABORT_BRAKE":
            # Stop under controlled emergency decel
            prev_v = robot_speed_mps
            robot_speed_mps = max(0.0, robot_speed_mps - max_decel_mps2 * dt)
            abort_stop_dist_m += 0.5 * (prev_v + robot_speed_mps) * dt
            if robot_speed_mps <= 1e-4:
                abort_stop_t = t
                state = "SAFE_HOLD"
        elif state == "SAFE_HOLD":
            robot_speed_mps = 0.0
            if p_dist >= abort_dist_m + 0.5:
                state = "PARK_WATCH"

        if step % 25 == 0 or state in ("ABORT_BRAKE",):
            timeline.append(
                {
                    "t_s": t,
                    "state": state,
                    "speed_mps": round(robot_speed_mps, 3),
                    "player_dist_m": round(p_dist, 2),
                }
            )
        step += 1

    abort_reaction_ms = (
        round((abort_stop_t - abort_start_t) * 1000.0, 1)
        if (abort_start_t is not None and abort_stop_t is not None)
        else None
    )
    passed = (
        false_darts_2nd_serve == 0
        and false_darts_single_tap == 0
        and double_tap_arms == 2
        and dart_completed_count == 1
        and player_aborts == 1
        and abort_reaction_ms is not None
        and abort_reaction_ms <= 350.0
        and abort_stop_dist_m <= 0.18
    )
    return {
        "passed": passed,
        "player_abort_threshold_m": abort_dist_m,
        "double_tap_window_s": double_tap_window_s,
        "false_darts_2nd_serve_pause": false_darts_2nd_serve,
        "false_darts_single_tap": false_darts_single_tap,
        "armed_on_double_tap_count": double_tap_arms,
        "safe_darts_completed": dart_completed_count,
        "player_proximity_abort_triggered": player_aborts > 0,
        "player_abort_count": player_aborts,
        "abort_reaction_ms": abort_reaction_ms,
        "abort_stop_dist_m": round(abort_stop_dist_m, 3),
        "timeline": timeline,
    }


def simulate_blind_spot_approach(
    y_offset_mm: float,
    start_dist_m: float = 1.80,
    cam: Optional[Rev4CameraModel] = None,
    chassis: Optional[Rev4Chassis] = None,
    seed: int = 101,
    record_trace: bool = False,
    distractors_world: Optional[List[Tuple[float, float]]] = None,
    occlude_frame_indices: Optional[Tuple[int, ...]] = None,
    pitch_shake_deg: float = 0.0,
    yaw_odom_bias_rad_s: float = 0.0,
) -> dict:
    """Closed-loop visual servoing from 1.80 m into the < 15 cm blind spot and final capture.

    Optional adversarial perturbations:
      - distractors_world: list of bright yellow-shoe false-positive detections in world (x, y)
      - occlude_frame_indices: vision frame indices dropped by sagging net-mesh occlusion
      - pitch_shake_deg: uncompensated +-deg camera pitch shake during projection
      - yaw_odom_bias_rad_s: systematic gyro/wheel yaw odometry drift (rad/s)
    """
    cam = cam or Rev4CameraModel()
    chassis = chassis or Rev4Chassis()
    rng = random.Random(seed + int(round(y_offset_mm)))
    occlude_set = set(occlude_frame_indices or ())
    assoc_gate_m = 0.28  # spatial association gate rejects yellow-shoe false positives!

    dt = 0.005
    vision_period_s = 1.0 / 15.0  # 15 Hz active dart
    vision_latency_s = 0.040      # 40 ms camera/NPU pipeline delay
    wheel_r = chassis.wheel_diameter_m / 2.0
    max_wheel_omega_rad_s = (0.85 / wheel_r)

    # Robot world pose (starts at origin heading +X)
    rx, ry, rtheta = 0.0, 0.0, 0.0
    # Ball sits ahead at (start_dist_m, y_offset_mm / 1000)
    bx = start_dist_m
    by = y_offset_mm / 1000.0

    # Odometry estimate (with optional realistic systematic yaw drift)
    est_x, est_y, est_theta = 0.0, 0.0, 0.0
    target_world_est: Optional[Tuple[float, float]] = None
    last_vision_t = -1.0
    vision_tick_idx = 0
    pending_obs: Optional[Tuple[float, List[Tuple[float, float, bool]], float, float, float]] = None
    phase = "VISUAL_SERVO"
    blind_entry_dist_m: Optional[float] = None
    blind_entry_t: Optional[float] = None
    blind_frames_count = 0
    visual_frames_count = 0
    occluded_frames_count = 0
    distractors_injected = 0
    distractors_rejected = 0
    distractors_accepted = 0
    trace: List[dict] = []

    # Controller gains
    k_lat = 2.6
    k_hdg = 2.2
    v_cruise = 0.72
    v_approach = 0.35

    captured = False
    t_capture = None
    final_lat_err_mm = None
    final_lon_err_mm = None
    step = 0
    max_steps = int(12.0 / dt)

    while step < max_steps:
        t = step * dt

        # Ball position in true robot body frame
        dx_w = bx - rx
        dy_w = by - ry
        ct = math.cos(rtheta)
        st = math.sin(rtheta)
        b_xb = ct * dx_w + st * dy_w
        b_yb = -st * dx_w + ct * dy_w

        # Trigger camera frame at 15 Hz
        if t - last_vision_t >= vision_period_s - 1e-9:
            last_vision_t = t
            frame_idx = vision_tick_idx
            vision_tick_idx += 1

            # Uncompensated chassis pitch shake (+-pitch_shake_deg sinusoidal)
            inst_pitch_shake = (
                pitch_shake_deg * math.sin(2.0 * math.pi * 4.5 * t)
                if pitch_shake_deg > 0.0
                else 0.0
            )

            candidates_body: List[Tuple[float, float, bool]] = []
            # Check real ball (subject to optional net-mesh occlusion)
            if frame_idx in occlude_set and (b_xb - cam.x_m) >= cam.blind_spot_m:
                occluded_frames_count += 1
            else:
                obs = cam.observe_ball_body(
                    b_xb, b_yb, rng=rng, add_noise=True, pitch_shake_deg=inst_pitch_shake
                )
                if obs["visible"]:
                    visual_frames_count += 1
                    candidates_body.append((float(obs["x_est_m"]), float(obs["y_est_m"]), False))
                elif obs["reason"] == "blind_spot":
                    blind_frames_count += 1
                    if phase == "VISUAL_SERVO":
                        phase = "BLIND_DEAD_RECKON"
                        blind_entry_dist_m = float(obs["dx_cam_m"])
                        blind_entry_t = t

            # Inject false-positive yellow-shoe detections visible in the camera frame
            if distractors_world:
                for dx_d_w, dy_d_w in distractors_world:
                    ddx = dx_d_w - rx
                    ddy = dy_d_w - ry
                    d_xb = ct * ddx + st * ddy
                    d_yb = -st * ddx + ct * ddy
                    d_obs = cam.observe_ball_body(
                        d_xb, d_yb, rng=rng, add_noise=True, pitch_shake_deg=inst_pitch_shake
                    )
                    if d_obs["visible"]:
                        distractors_injected += 1
                        candidates_body.append((float(d_obs["x_est_m"]), float(d_obs["y_est_m"]), True))

            if candidates_body:
                deliver_t = t + vision_latency_s
                pending_obs = (deliver_t, candidates_body, est_x, est_y, est_theta)

        # Deliver delayed vision homography candidates -> spatial-gated association (controller blind to truth label!)
        if pending_obs is not None and t >= pending_obs[0]:
            _, cands_body, o_x, o_y, o_th = pending_obs
            pending_obs = None
            c_o = math.cos(o_th)
            s_o = math.sin(o_th)
            cands_world = [
                (o_x + c_o * ex_b - s_o * ey_b, o_y + s_o * ex_b + c_o * ey_b, is_dist)
                for ex_b, ey_b, is_dist in cands_body
            ]

            chosen: Optional[Tuple[float, float, bool]] = None
            if target_world_est is None:
                # Initial lock: select candidate closest to centerline corridor (|y| <= 0.22 m)
                corridor = [pt for pt in cands_world if abs(pt[1]) <= 0.22]
                pool = corridor if corridor else cands_world
                chosen = min(pool, key=lambda pt: abs(pt[1]) + 0.1 * pt[0])
            else:
                # Nearest-neighbor Euclidean association gate around tracked ball
                in_gate = [
                    pt for pt in cands_world
                    if math.hypot(pt[0] - target_world_est[0], pt[1] - target_world_est[1]) <= assoc_gate_m
                ]
                if in_gate:
                    chosen = min(
                        in_gate,
                        key=lambda pt: math.hypot(pt[0] - target_world_est[0], pt[1] - target_world_est[1]),
                    )

            for pt in cands_world:
                if pt[2]:  # ground-truth distractor telemetry only
                    if chosen is pt:
                        distractors_accepted += 1
                    else:
                        distractors_rejected += 1

            if chosen is not None:
                if target_world_est is None:
                    target_world_est = (chosen[0], chosen[1])
                else:
                    alpha = 0.45
                    target_world_est = (
                        (1.0 - alpha) * target_world_est[0] + alpha * chosen[0],
                        (1.0 - alpha) * target_world_est[1] + alpha * chosen[1],
                    )

        # Compute control command from fused world estimate + odometry
        if target_world_est is not None:
            e_dx = target_world_est[0] - est_x
            e_dy = target_world_est[1] - est_y
            c_e = math.cos(est_theta)
            s_e = math.sin(est_theta)
            e_xb = c_e * e_dx + s_e * e_dy
            e_yb = -s_e * e_dx + c_e * e_dy
            dist_est = math.hypot(e_xb, e_yb)
        else:
            e_xb, e_yb, dist_est = b_xb, b_yb, math.hypot(b_xb, b_yb)

        if phase == "BLIND_DEAD_RECKON":
            v_cmd = v_approach
            omega_cmd = _clamp(2.8 * math.atan2(e_yb, max(0.08, e_xb)), -1.4, 1.4)
        else:
            v_cmd = v_cruise if dist_est > 0.55 else v_approach
            hdg_err = math.atan2(e_yb, max(0.10, e_xb))
            omega_cmd = _clamp(k_hdg * hdg_err + k_lat * _clamp(e_yb, -0.25, 0.25), -2.2, 2.2)

        # Differential drive wheel kinematics (211 mm Rev 7.1 track, Ø 65 mm wheels)
        v_left_cmd = v_cmd - 0.5 * omega_cmd * chassis.track_width_m
        v_right_cmd = v_cmd + 0.5 * omega_cmd * chassis.track_width_m
        w_l = _clamp(v_left_cmd / wheel_r, -max_wheel_omega_rad_s, max_wheel_omega_rad_s)
        w_r = _clamp(v_right_cmd / wheel_r, -max_wheel_omega_rad_s, max_wheel_omega_rad_s)

        # Slight true wheel slip (~1.5% scale error) so dead-reckoning is realistic
        v_l_true = w_l * wheel_r * (1.0 + rng.gauss(0.0, 0.008))
        v_r_true = w_r * wheel_r * (1.0 + rng.gauss(0.0, 0.008))
        v_true = 0.5 * (v_l_true + v_r_true)
        omega_true = (v_r_true - v_l_true) / chassis.track_width_m

        rx += v_true * math.cos(rtheta) * dt
        ry += v_true * math.sin(rtheta) * dt
        rtheta = _wrap_angle(rtheta + omega_true * dt)

        # Wheel encoder + gyro odometry (including optional systematic yaw bias!)
        v_odom = 0.5 * (w_l + w_r) * wheel_r * (1.0 + 0.004)
        omega_odom = ((w_r - w_l) * wheel_r) / chassis.track_width_m + yaw_odom_bias_rad_s
        est_x += v_odom * math.cos(est_theta) * dt
        est_y += v_odom * math.sin(est_theta) * dt
        est_theta = _wrap_angle(est_theta + omega_odom * dt)

        if record_trace and step % 12 == 0:
            trace.append(
                {
                    "t_s": round(t, 3),
                    "rx_m": round(rx, 4),
                    "ry_m": round(ry, 4),
                    "rtheta_deg": round(math.degrees(rtheta), 2),
                    "phase": phase,
                    "ball_xb_m": round(b_xb, 4),
                    "ball_yb_m": round(b_yb, 4),
                }
            )

        # Recompute ball in updated body frame and check capture gate
        dx_w = bx - rx
        dy_w = by - ry
        ct = math.cos(rtheta)
        st = math.sin(rtheta)
        b_xb = ct * dx_w + st * dy_w
        b_yb = -st * dx_w + ct * dy_w

        if b_xb <= chassis.intake_capture_x_m:
            final_lat_err_mm = b_yb * 1000.0
            final_lon_err_mm = b_xb * 1000.0
            captured = abs(b_yb) <= chassis.capture_envelope_half_m
            t_capture = t
            break

        step += 1

    out = {
        "y_offset_mm": y_offset_mm,
        "captured": captured,
        "t_capture_s": round(t_capture, 3) if t_capture is not None else None,
        "final_lat_err_mm": round(final_lat_err_mm, 2) if final_lat_err_mm is not None else None,
        "abs_lat_err_mm": round(abs(final_lat_err_mm), 2) if final_lat_err_mm is not None else None,
        "final_lon_err_mm": round(final_lon_err_mm, 2) if final_lon_err_mm is not None else None,
        "entered_blind_spot": blind_entry_dist_m is not None,
        "blind_entry_dist_m": round(blind_entry_dist_m, 3) if blind_entry_dist_m is not None else None,
        "blind_duration_s": round((t_capture - blind_entry_t), 3) if (t_capture is not None and blind_entry_t is not None) else 0.0,
        "visual_frames": visual_frames_count,
        "blind_frames": blind_frames_count,
        "occluded_frames": occluded_frames_count,
        "distractors_injected": distractors_injected,
        "distractors_rejected": distractors_rejected,
        "distractors_accepted": distractors_accepted,
    }
    if record_trace:
        out["trace"] = trace
    return out


def simulate_adversarial_visual_servoing(
    cam: Optional[Rev4CameraModel] = None,
    chassis: Optional[Rev4Chassis] = None,
    seed: int = 314,
) -> dict:
    """Adversarial stress test combining ALL 4 outdoor court failure modes simultaneously:
      1) Bright yellow-shoe false-positive distractors flanking the approach corridor
      2) 3-frame consecutive net-mesh occlusion blackout (200 ms @ 15 Hz)
      3) +-3.0 deg uncompensated camera pitch shake (court crack / nose-dip)
      4) Realistic systematic yaw odometry bias (+-0.035 rad/s = +-2.0 deg/s drift)
    """
    cam = cam or Rev4CameraModel()
    chassis = chassis or Rev4Chassis()
    cases = []
    # Test off-center approaches with alternating systematic yaw bias signs
    configs = [
        (-55.0, [(1.55, 0.42), (1.15, -0.46)], (6, 7, 8), 3.0, +0.035),
        (0.0, [(1.60, -0.40), (1.10, 0.44)], (8, 9, 10), 3.0, -0.035),
        (55.0, [(1.50, -0.42), (1.20, 0.48)], (10, 11, 12), 3.0, +0.035),
    ]
    for y_off, shoes, occ, shake_deg, yaw_bias in configs:
        res = simulate_blind_spot_approach(
            y_offset_mm=y_off,
            cam=cam,
            chassis=chassis,
            seed=seed,
            distractors_world=shoes,
            occlude_frame_indices=occ,
            pitch_shake_deg=shake_deg,
            yaw_odom_bias_rad_s=yaw_bias,
        )
        res["pitch_shake_deg"] = shake_deg
        res["yaw_odom_bias_rad_s"] = yaw_bias
        cases.append(res)

    captured_count = sum(1 for c in cases if c["captured"])
    total_injected = sum(c["distractors_injected"] for c in cases)
    total_rejected = sum(c["distractors_rejected"] for c in cases)
    total_accepted = sum(c["distractors_accepted"] for c in cases)
    min_occluded = min(c["occluded_frames"] for c in cases)
    max_abs_err = max(c["abs_lat_err_mm"] for c in cases if c["abs_lat_err_mm"] is not None)
    return {
        "passed": (
            captured_count == len(cases)
            and total_injected > 0
            and total_accepted == 0
            and total_rejected == total_injected
            and min_occluded >= 3
            and max_abs_err <= chassis.capture_envelope_half_m * 1000.0
        ),
        "total_cases": len(cases),
        "captured_count": captured_count,
        "distractors_injected": total_injected,
        "distractors_rejected": total_rejected,
        "distractors_accepted": total_accepted,
        "min_occluded_frames": min_occluded,
        "pitch_shake_deg": 3.0,
        "yaw_odom_bias_rad_s": 0.035,
        "max_abs_lat_err_mm": round(max_abs_err, 2),
        "wing_half_span_mm": round(chassis.wing_span_m * 500.0, 1),
        "cases": cases,
    }


def simulate_blind_spot_sweep(cam: Optional[Rev4CameraModel] = None, chassis: Optional[Rev4Chassis] = None) -> dict:
    offsets_mm = [-65, -55, -45, -35, -25, -15, -5, 0, 5, 15, 25, 35, 45, 55, 65]
    cam = cam or Rev4CameraModel()
    chassis = chassis or Rev4Chassis()
    cases = []
    sample_traces = {}
    for off in offsets_mm:
        keep_trace = off in (-65, 0, 65)
        res = simulate_blind_spot_approach(y_offset_mm=float(off), cam=cam, chassis=chassis, record_trace=keep_trace)
        if keep_trace:
            sample_traces[f"{off:+d}mm"] = res.pop("trace")
        cases.append(res)

    captured_count = sum(1 for c in cases if c["captured"])
    abs_errs = [c["abs_lat_err_mm"] for c in cases if c["abs_lat_err_mm"] is not None]
    blind_durs = [c["blind_duration_s"] for c in cases]
    max_abs_err = max(abs_errs) if abs_errs else 999.0
    mean_abs_err = sum(abs_errs) / len(abs_errs) if abs_errs else 999.0

    return {
        "passed": captured_count == len(cases) and max_abs_err <= 70.0 and all(c["entered_blind_spot"] for c in cases),
        "total_cases": len(cases),
        "captured_count": captured_count,
        "capture_rate_pct": round(100.0 * captured_count / len(cases), 1),
        "max_abs_lat_err_mm": round(max_abs_err, 2),
        "mean_abs_lat_err_mm": round(mean_abs_err, 2),
        "mean_blind_duration_s": round(sum(blind_durs) / len(blind_durs), 3),
        "capture_envelope_mm": chassis.capture_envelope_half_m * 1000.0,
        "cases": cases,
        "sample_traces": sample_traces,
    }


def run_all_visual_servoing_sims(include_timelines: bool = True) -> dict:
    spec = load_spec()
    cam = Rev4CameraModel()
    chassis = Rev4Chassis(
        drive_axle_x_m=spec["hardware"]["drive_axle_x_mm"] / 1000.0,
        rear_caster_x_m=spec["hardware"]["rear_caster_x_mm"] / 1000.0,
        track_width_m=spec["hardware"]["track_width_mm"] / 1000.0,
        wheel_diameter_m=spec["hardware"]["wheel_diameter_mm"] / 1000.0,
        wing_span_m=spec["hardware"]["wing_span_mm"] / 1000.0,
        funnel_width_m=spec["hardware"]["funnel_width_mm"] / 1000.0,
        capture_envelope_half_m=0.070,
        open_bottom_slot_m=spec["hardware"]["open_bottom_slot_mm"] / 1000.0,
    )
    homography = evaluate_homography_accuracy(cam)
    framerate = simulate_framerate_switching()
    practice = simulate_practice_gating()
    match_res = simulate_match_clicker_and_abort()
    sweep = simulate_blind_spot_sweep(cam=cam, chassis=chassis)

    if not include_timelines:
        framerate.pop("timeline", None)
        practice.pop("timeline", None)
        match_res.pop("timeline", None)
        sweep.pop("sample_traces", None)

    return {
        "schema": "ballboy_visual_servoing_v1",
        "spec_profile": spec["profile_id"],
        "camera": {
            "x_mm": round(cam.x_m * 1000.0, 1),
            "y_mm": round(cam.y_m * 1000.0, 1),
            "z_mm": round(cam.z_m * 1000.0, 1),
            "pitch_down_deg": cam.pitch_down_deg,
            "hfov_deg": cam.hfov_deg,
            "vfov_deg": cam.vfov_deg,
            "width_px": cam.width_px,
            "height_px": cam.height_px,
            "blind_spot_m": cam.blind_spot_m,
            "optical_near_m": round(cam.optical_near_ground_m, 4),
            "optical_far_m": round(cam.optical_far_ground_m, 4) if cam.optical_far_ground_m is not None else None,
            "pixel_noise_sigma_px": cam.pixel_noise_sigma_px,
        },
        "chassis": {
            "drive_axle_x_mm": round(chassis.drive_axle_x_m * 1000.0, 1),
            "rear_caster_x_mm": round(chassis.rear_caster_x_m * 1000.0, 1),
            "track_width_mm": round(chassis.track_width_m * 1000.0, 1),
            "wheel_diameter_mm": round(chassis.wheel_diameter_m * 1000.0, 1),
            "wing_span_mm": round(chassis.wing_span_m * 1000.0, 1),
            "funnel_width_mm": round(chassis.funnel_width_m * 1000.0, 1),
            "capture_envelope_mm": round(chassis.capture_envelope_half_m * 1000.0, 1),
            "open_bottom_slot_mm": round(chassis.open_bottom_slot_m * 1000.0, 1),
        },
        "homography_check": homography,
        "scenarios": {
            "framerate_switching": framerate,
            "practice_gating": practice,
            "match_clicker_and_abort": match_res,
            "blind_spot_sweep": sweep,
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="OP-COURT POCKET Rev 4 visual-servoing & camera simulator")
    parser.add_argument("--export-json", type=pathlib.Path, default=None, help="Export compact JSON summary for HTML replay")
    args = parser.parse_args()

    summary = run_all_visual_servoing_sims(include_timelines=True)
    h = summary["homography_check"]
    fr = summary["scenarios"]["framerate_switching"]
    pr = summary["scenarios"]["practice_gating"]
    ma = summary["scenarios"]["match_clicker_and_abort"]
    sw = summary["scenarios"]["blind_spot_sweep"]

    print("=== OP-COURT POCKET Rev 4 Visual-Servoing Summary ===")
    print(
        f"Camera: X=+{summary['camera']['x_mm']:.0f}mm, Y={summary['camera']['y_mm']:.0f}mm, "
        f"Z={summary['camera']['z_mm']:.0f}mm, pitch={summary['camera']['pitch_down_deg']:.1f}deg, "
        f"optical_near={h['optical_near_ground_m']*100:.1f}cm, blind_cutoff={h['blind_spot_cutoff_m']*100:.0f}cm"
    )
    print(
        f"Homography: round_trip_max={h['round_trip_max_err_mm']:.2e}mm, "
        f"jitter@0.3m={h['jitter_err_mm_at_0_3m']}mm, "
        f"@1.0m={h['jitter_err_mm_at_1_0m']}mm, @2.5m={h['jitter_err_mm_at_2_5m']}mm"
    )
    print(
        f"[1] 3->15Hz switch: {'PASS' if fr['passed'] else 'FAIL'} | "
        f"watch={fr['measured_watch_hz']}Hz, active_attempted={fr['measured_active_attempted_hz']}Hz, "
        f"active_delivered={fr['measured_active_delivered_hz']}Hz, drop={fr['drop_rate_pct']}%, "
        f"switch_lat={fr['switch_latency_ms']}ms, lost_aborts={fr['lost_target_aborts']}"
    )
    print(
        f"[2] Practice gate:  {'PASS' if pr['passed'] else 'FAIL'} | "
        f"false_darts={pr['false_darts_during_rally']}, dart_t={pr['dart_time_s']}s, "
        f"silence={pr['silence_at_dart_s']}s, dwell={pr['dwell_at_dart_s']}s"
    )
    print(
        f"[3] Match clicker:  {'PASS' if ma['passed'] else 'FAIL'} | "
        f"false_2nd_srv={ma['false_darts_2nd_serve_pause']}, arms={ma['armed_on_double_tap_count']}, "
        f"aborts={ma['player_abort_count']}, abort_ms={ma['abort_reaction_ms']}ms, stop_dist={ma['abort_stop_dist_m']}m"
    )
    print(
        f"[4] Blind-spot swp: {'PASS' if sw['passed'] else 'FAIL'} | "
        f"captured={sw['captured_count']}/{sw['total_cases']} ({sw['capture_rate_pct']}%), "
        f"mean_abs_err={sw['mean_abs_lat_err_mm']}mm, max_abs_err={sw['max_abs_lat_err_mm']}mm, "
        f"mean_blind={sw['mean_blind_duration_s']}s"
    )

    if args.export_json is not None:
        args.export_json.parent.mkdir(parents=True, exist_ok=True)
        args.export_json.write_text(json.dumps(summary, indent=2), encoding="utf-8")
        print(f"Exported JSON summary -> {args.export_json}")

    all_ok = fr["passed"] and pr["passed"] and ma["passed"] and sw["passed"]
    return 0 if all_ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
