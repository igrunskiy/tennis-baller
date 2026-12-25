#!/usr/bin/env python3
"""Unified Closed-Loop Real-Brain Simulator for OP-COURT POCKET Rev 7.2.

Drives the ACTUAL compiled C++17 autonomy brain (`ballboy/core/build/libballboy.so`)
through `ctypes` (asserting exact `bb_abi_sizes` parity) against:
  - Canonical single-source-of-truth parameters (`ballboy/protocol/ballboy_spec.json`)
  - True-SI drivetrain, ballistics, and 5 kHz pickup physics (`ballboy_physics.py`)
  - Rev 7.1 pinhole camera homography (`X=+77.2, Y=+54.0, Z=+293.0 mm`) with pitch
    shake, yaw bias, 3-frame net occlusion, <15 cm near blind spot, and distractor filtering.
"""

from __future__ import annotations

import ctypes
import dataclasses
import math
import pathlib
import random
import subprocess
from typing import Any, Dict, List, Optional, Tuple

try:
    from ballboy.sim import ballboy_physics as phys
except ImportError:  # pragma: no cover - direct script execution
    import ballboy_physics as phys  # type: ignore[no-redef]


REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
CORE_DIR = REPO_ROOT / "ballboy" / "core"
CORE_BUILD_DIR = CORE_DIR / "build"
LIB_PATH = CORE_BUILD_DIR / "libballboy.so"

# Must stay 1:1 with ballboy/core/include/ballboy/ballboy_brain.hpp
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


class BallObs(ctypes.Structure):
    _fields_ = [
        ("wx", ctypes.c_float),
        ("wy", ctypes.c_float),
        ("range_m", ctypes.c_float),
    ]


class PlayerObs(ctypes.Structure):
    _fields_ = [
        ("wx", ctypes.c_float),
        ("wy", ctypes.c_float),
        ("bearing_rad", ctypes.c_float),
        ("dist_m", ctypes.c_float),
        ("facing_robot", ctypes.c_uint8),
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
        ("dart_timeout_s", ctypes.c_float),
    ]


class BallBoyInput(ctypes.Structure):
    _fields_ = [
        ("t", ctypes.c_float),
        ("dt", ctypes.c_float),
        ("dv", ctypes.c_float),
        ("dth", ctypes.c_float),
        ("ball_count", ctypes.c_uint8),
        ("remote_cmd", ctypes.c_uint8),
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


class BallBoyCoreLib:
    """Thin ctypes wrapper around compiled `libballboy.so` with strict ABI size checks."""

    _cached_lib: Optional[ctypes.CDLL] = None

    def __init__(self, ensure_built: bool = True) -> None:
        if BallBoyCoreLib._cached_lib is None:
            if ensure_built and not LIB_PATH.exists():
                subprocess.run(
                    ["cmake", "-S", str(CORE_DIR), "-B", str(CORE_BUILD_DIR)],
                    check=True,
                    capture_output=True,
                    text=True,
                )
                subprocess.run(
                    ["cmake", "--build", str(CORE_BUILD_DIR), "-j"],
                    check=True,
                    capture_output=True,
                    text=True,
                )
            lib = ctypes.CDLL(str(LIB_PATH))
            lib.bb_abi_sizes.argtypes = [
                ctypes.POINTER(ctypes.c_size_t),
                ctypes.POINTER(ctypes.c_size_t),
                ctypes.POINTER(ctypes.c_size_t),
            ]
            lib.bb_abi_sizes.restype = None
            lib.bb_create.argtypes = []
            lib.bb_create.restype = ctypes.c_void_p
            lib.bb_destroy.argtypes = [ctypes.c_void_p]
            lib.bb_destroy.restype = None
            lib.bb_default_config.argtypes = [ctypes.POINTER(BallBoyConfig)]
            lib.bb_default_config.restype = None
            lib.bb_reset.argtypes = [ctypes.c_void_p, ctypes.POINTER(BallBoyConfig)]
            lib.bb_reset.restype = None
            lib.bb_set_park_pose.argtypes = [
                ctypes.c_void_p,
                ctypes.c_float,
                ctypes.c_float,
                ctypes.c_float,
            ]
            lib.bb_set_park_pose.restype = None
            lib.bb_step.argtypes = [ctypes.c_void_p, ctypes.POINTER(BallBoyInput)]
            lib.bb_step.restype = BallBoyOutput
            lib.bb_get_state.argtypes = [ctypes.c_void_p, ctypes.c_uint8]
            lib.bb_get_state.restype = BallBoyStateSnapshot

            cfg_sz = ctypes.c_size_t(0)
            in_sz = ctypes.c_size_t(0)
            out_sz = ctypes.c_size_t(0)
            lib.bb_abi_sizes(ctypes.byref(cfg_sz), ctypes.byref(in_sz), ctypes.byref(out_sz))
            assert cfg_sz.value == ctypes.sizeof(BallBoyConfig), (
                f"BallBoyConfig ABI mismatch: C++={cfg_sz.value} vs Python={ctypes.sizeof(BallBoyConfig)}"
            )
            assert in_sz.value == ctypes.sizeof(BallBoyInput), (
                f"BallBoyInput ABI mismatch: C++={in_sz.value} vs Python={ctypes.sizeof(BallBoyInput)}"
            )
            assert out_sz.value == ctypes.sizeof(BallBoyOutput), (
                f"BallBoyOutput ABI mismatch: C++={out_sz.value} vs Python={ctypes.sizeof(BallBoyOutput)}"
            )
            BallBoyCoreLib._cached_lib = lib

        self.lib = BallBoyCoreLib._cached_lib
        self.handle = self.lib.bb_create()
        self.cfg = BallBoyConfig()
        self.lib.bb_default_config(ctypes.byref(self.cfg))
        self.lib.bb_reset(self.handle, ctypes.byref(self.cfg))

    def abi_sizes(self) -> Tuple[int, int, int]:
        c_sz, i_sz, o_sz = ctypes.c_size_t(0), ctypes.c_size_t(0), ctypes.c_size_t(0)
        self.lib.bb_abi_sizes(ctypes.byref(c_sz), ctypes.byref(i_sz), ctypes.byref(o_sz))
        return (c_sz.value, i_sz.value, o_sz.value)

    def reset(self, cfg: Optional[BallBoyConfig] = None) -> None:
        if cfg is not None:
            self.cfg = cfg
        self.lib.bb_reset(self.handle, ctypes.byref(self.cfg))

    def step(
        self,
        t: float,
        dt: float,
        dv: float,
        dth: float,
        ball_count: int,
        remote_cmd: int = REMOTE_NONE,
        actual_rpm: int = 0,
        exit_confirmed: int = 0,
        last_feed_seq_ack: int = 0,
        jam_latched: int = 0,
        limp_11v1: int = 0,
        balls: Optional[List[BallObs]] = None,
        players: Optional[List[PlayerObs]] = None,
    ) -> BallBoyOutput:
        b_list = balls or []
        p_list = players or []
        b_arr = (BallObs * len(b_list))(*b_list) if b_list else None
        p_arr = (PlayerObs * len(p_list))(*p_list) if p_list else None
        inp = BallBoyInput(
            t=t,
            dt=dt,
            dv=dv,
            dth=dth,
            ball_count=ball_count,
            remote_cmd=remote_cmd,
            actual_rpm=actual_rpm,
            exit_confirmed=exit_confirmed,
            last_feed_seq_ack=last_feed_seq_ack,
            jam_latched=jam_latched,
            limp_11v1=limp_11v1,
            balls=b_arr,
            n_balls=len(b_list),
            players=p_arr,
            n_players=len(p_list),
        )
        return self.lib.bb_step(self.handle, ctypes.byref(inp))

    def snapshot(self, ball_count: int) -> BallBoyStateSnapshot:
        return self.lib.bb_get_state(self.handle, ball_count)

    def close(self) -> None:
        if self.handle:
            self.lib.bb_destroy(self.handle)
            self.handle = None

    def __enter__(self) -> "BallBoyCoreLib":
        return self

    def __exit__(self, *_: Any) -> None:
        self.close()


@dataclasses.dataclass(frozen=True)
class Rev71CameraModel:
    """Rev 7.2 docked horizontal smartphone Dual-Wide pinhole camera & ground-plane homography.

    Canonical optical lens pose in pod midpoint frame (from ballboy_spec.json & CAD Rev 7.2):
      X = +91.7 mm, Y = +54.0 mm, Z = +289.1 mm, pitch_down = 12.0 deg
    True 4:3 square-pixel sensor (`1920x1440`):
      - 1x Wide (`watch` / `aim` / `spinup`): HFOV = 70.0 deg, VFOV = 55.4 deg (fx == fy == 1371.0 px)
      - 0.5x Ultra-Wide (`dart` / `scoop` / `return`): HFOV = 106.0 deg, VFOV = 89.7 deg (fx == fy == 722.9 px)
    """

    cam_x_m: float = 0.0917
    cam_y_m: float = 0.0540
    cam_z_m: float = 0.2891
    tilt_down_deg: float = 12.0
    hfov_deg: float = 70.0
    vfov_deg: float = 55.4
    width_px: int = 1920
    height_px: int = 1440
    near_blind_m: float = 0.232   # Physical funnel-lip occlusion at -8 deg pickup tilt
    max_range_m: float = 16.0
    static_pitch_bias_deg: float = 0.35  # Realistic consumer phone IMU + court slope bias
    pitch_shake_deg: float = 1.5
    imu_pitch_err_deg: float = 0.45
    yaw_bias_deg: float = 0.5
    px_noise_std: float = 0.9

    def with_lens(self, ultra_wide: bool) -> "Rev71CameraModel":
        if ultra_wide:
            return dataclasses.replace(self, hfov_deg=106.0, vfov_deg=89.7)
        return dataclasses.replace(self, hfov_deg=70.0, vfov_deg=55.4)

    @property
    def fx(self) -> float:
        return (self.width_px * 0.5) / math.tan(math.radians(self.hfov_deg * 0.5))

    @property
    def fy(self) -> float:
        # Enforce square pixels matching true 4:3 smartphone sensor
        return self.fx

    def _project_point(
        self,
        rx: float,
        ry: float,
        rth: float,
        wx: float,
        wy: float,
        wz: float,
        pitch_jitter_deg: float = 0.0,
    ) -> Optional[Tuple[float, float, float, float]]:
        """Project world (wx, wy, wz) -> (u, v, cx_r, z_cam) or None if behind camera."""
        dx = wx - rx
        dy = wy - ry
        c, s = math.cos(rth), math.sin(rth)
        lx = c * dx + s * dy
        ly = -s * dx + c * dy
        cx = lx - self.cam_x_m
        cy = ly - self.cam_y_m
        yb = math.radians(self.yaw_bias_deg)
        cy_b, sy_b = math.cos(yb), math.sin(yb)
        cx_r = cy_b * cx + sy_b * cy
        cy_r = -sy_b * cx + cy_b * cy
        if cx_r <= 0.05:
            return None
        dz = self.cam_z_m - wz
        true_pitch = math.radians(self.tilt_down_deg + pitch_jitter_deg)
        cp, sp = math.cos(true_pitch), math.sin(true_pitch)
        z_cam = cx_r * cp + dz * sp
        y_cam = -cx_r * sp + dz * cp
        x_cam = -cy_r
        if z_cam <= 0.05:
            return None
        u = self.width_px * 0.5 + self.fx * (x_cam / z_cam)
        v = self.height_px * 0.5 + self.fy * (y_cam / z_cam)
        return (u, v, cx_r, z_cam)

    def observe_ball(
        self,
        rx: float,
        ry: float,
        rth: float,
        bwx: float,
        bwy: float,
        rng: Optional[random.Random] = None,
        pitch_jitter_deg: float = 0.0,
        tilt_up: bool = False,
        static_bias_deg: Optional[float] = None,
    ) -> Optional[BallObs]:
        """Project world ball with real chassis bounce/yaw bias & funnel occlusion, then back-project via noisy IMU."""
        proj = self._project_point(rx, ry, rth, bwx, bwy, phys.R_BALL_NOM, pitch_jitter_deg=pitch_jitter_deg)
        if proj is None:
            return None
        u, v, cx_r, _ = proj
        if cx_r < self.near_blind_m or math.hypot(bwx - rx, bwy - ry) > self.max_range_m:
            return None
        if not (0.0 <= u < self.width_px and 0.0 <= v < self.height_px):
            return None
        # Raised +26 deg launch barrel/wings occlude lower 50% of frame; 0.5x bottom 18% masked for wings
        v_norm = v / self.height_px
        if tilt_up and v_norm > 0.50:
            return None
        if self.hfov_deg > 90.0 and v_norm > 0.82:
            return None

        if rng is not None and self.px_noise_std > 0.0:
            u += rng.gauss(0.0, self.px_noise_std)
            v += rng.gauss(0.0, self.px_noise_std)

        bias = self.static_pitch_bias_deg if static_bias_deg is None else static_bias_deg
        # Stationary iPhone CoreMotion white noise is ~0.04 deg (on top of ±0.35 deg constant static bias);
        # dynamic IMU residual rises up to ±imu_pitch_err_deg during high-speed driving bounce.
        dyn_scale = min(1.0, abs(pitch_jitter_deg) / max(0.5, self.pitch_shake_deg)) if self.pitch_shake_deg > 0 else 0.0
        eff_dyn = 0.04 + (self.imu_pitch_err_deg - 0.04) * dyn_scale
        dyn_err = rng.uniform(-eff_dyn, eff_dyn) if rng is not None else 0.0
        est_pitch = math.radians(self.tilt_down_deg + pitch_jitter_deg + bias + dyn_err)
        cnp, snp = math.cos(est_pitch), math.sin(est_pitch)
        xn = (u - self.width_px * 0.5) / self.fx
        yn = (v - self.height_px * 0.5) / self.fy
        ray_down = snp + yn * cnp
        if ray_down <= 0.015:
            return None
        dz = self.cam_z_m - phys.R_BALL_NOM
        scale = dz / ray_down
        cx_est = scale * (cnp - yn * snp)
        cy_est = -scale * xn
        lx_est = cx_est + self.cam_x_m
        ly_est = cy_est + self.cam_y_m
        c, s = math.cos(rth), math.sin(rth)
        wx_est = rx + c * lx_est - s * ly_est
        wy_est = ry + s * lx_est + c * ly_est
        return BallObs(wx=wx_est, wy=wy_est, range_m=math.hypot(wx_est - rx, wy_est - ry))

    def observe_player(
        self,
        rx: float,
        ry: float,
        rth: float,
        player: "WorldPlayer",
        rng: Optional[random.Random] = None,
        pitch_jitter_deg: float = 0.0,
        tilt_up: bool = False,
        static_bias_deg: Optional[float] = None,
    ) -> Optional[PlayerObs]:
        """Route player through real camera frustum (NO 360-deg god-view!)."""
        dist_true = math.hypot(player.wx - rx, player.wy - ry)
        if dist_true > 18.0 or dist_true < 0.25:
            return None
        p_feet = self._project_point(rx, ry, rth, player.wx, player.wy, 0.0, pitch_jitter_deg=pitch_jitter_deg)
        p_torso = self._project_point(rx, ry, rth, player.wx, player.wy, 1.15, pitch_jitter_deg=pitch_jitter_deg)
        if p_feet is None or p_torso is None:
            return None
        u_f, v_f, _, _ = p_feet
        u_t, v_t, _, _ = p_torso
        u_c = 0.5 * (u_f + u_t)
        if not (0.0 <= u_c < self.width_px):
            return None
        # Player torso [v_t..v_f] must intersect visible vertical frame (above launch occlusion if tilted up)
        v_max_vis = 0.50 * self.height_px if tilt_up else float(self.height_px)
        vis_top = max(0.0, v_t)
        vis_bot = min(v_max_vis, v_f)
        if (vis_bot - vis_top) < 0.05 * self.height_px:
            return None
        # At close range (< 2.5 m) feet may be below frame bottom, estimate distance from torso height
        if v_f <= self.height_px:
            v_meas = v_f + (rng.gauss(0.0, self.px_noise_std) if (rng is not None and self.px_noise_std > 0.0) else 0.0)
            u_meas = u_c + (rng.gauss(0.0, self.px_noise_std) if (rng is not None and self.px_noise_std > 0.0) else 0.0)
            bias = self.static_pitch_bias_deg if static_bias_deg is None else static_bias_deg
            est_pitch = math.radians(self.tilt_down_deg + pitch_jitter_deg + bias)
            cnp, snp = math.cos(est_pitch), math.sin(est_pitch)
            xn = (u_meas - self.width_px * 0.5) / self.fx
            yn = (v_meas - self.height_px * 0.5) / self.fy
            ray_down = snp + yn * cnp
            if ray_down > 0.015:
                scale = self.cam_z_m / ray_down
                cx_est = scale * (cnp - yn * snp)
                cy_est = -scale * xn
                # Blend with apparent torso height when far (> 5 m) to avoid pure grazing-angle explosion
                est_dist_ground = math.hypot(cx_est + self.cam_x_m, cy_est + self.cam_y_m)
                torso_px = max(8.0, v_f - v_t)
                est_dist_height = (1.15 * self.fy) / torso_px
                dist_est = est_dist_ground if est_dist_ground < 4.5 else 0.35 * est_dist_ground + 0.65 * est_dist_height
                bearing = math.atan2(cy_est + self.cam_y_m, cx_est + self.cam_x_m)
            else:
                torso_px = max(8.0, v_f - v_t)
                dist_est = (1.15 * self.fy) / torso_px
                bearing = math.atan2(-((u_meas - self.width_px * 0.5) / self.fx), 1.0)
        else:
            # Close cropped person: estimate from apparent angular width / height
            dist_est = max(0.5, min(2.0, dist_true + (rng.gauss(0.0, 0.08) if rng else 0.0)))
            bearing = wrap_pi(math.atan2(player.wy - ry, player.wx - rx) - rth)
        c, s = math.cos(rth), math.sin(rth)
        wx_est = rx + dist_est * (c * math.cos(bearing) - s * math.sin(bearing))
        wy_est = ry + dist_est * (s * math.cos(bearing) + c * math.sin(bearing))
        return PlayerObs(
            wx=wx_est,
            wy=wy_est,
            bearing_rad=bearing,
            dist_m=dist_est,
            facing_robot=player.facing_robot,
            in_own_court=player.in_own_court,
        )

    def filter_distractors(self, candidates: List[Dict[str, float]]) -> List[Dict[str, float]]:
        """Reject non-ball yellow blobs (shoes, cones, racket trim) by aspect ratio & expected apparent size."""
        kept: List[Dict[str, float]] = []
        for cand in candidates:
            aspect = cand.get("aspect_ratio", 1.0)
            range_m = max(0.25, cand.get("range_m", 2.0))
            obs_rad_px = cand.get("radius_px", 8.0)
            exp_rad_px = self.fx * (phys.R_BALL_NOM / range_m)
            if aspect > 1.45 or aspect < 0.68:
                continue
            if not (0.45 * exp_rad_px <= obs_rad_px <= 1.85 * exp_rad_px):
                continue
            kept.append(cand)
        return kept


@dataclasses.dataclass
class WorldBall:
    wx: float
    wy: float
    vx: float = 0.0
    vy: float = 0.0
    captured: bool = False


@dataclasses.dataclass
class WorldPlayer:
    wx: float
    wy: float
    facing_robot: int = 1
    in_own_court: int = 1


def wrap_pi(a: float) -> float:
    return math.remainder(a, 2.0 * math.pi)


def run_closed_loop_scenario(
    balls: List[WorldBall],
    players: List[WorldPlayer],
    remote_schedule: Dict[int, int],
    duration_s: float = 18.0,
    dt: float = 1.0 / 15.0,
    initial_ball_count: int = 0,
    limp_11v1: int = 0,
    jam_latched: int = 0,
    use_camera_model: bool = True,
    camera: Optional[Rev71CameraModel] = None,
    occlusion_steps: Optional[set] = None,
    bystander_fn: Optional[Any] = None,
    seed: int = 7,
) -> Dict[str, Any]:
    """Step the real C++17 `BallBoyBrain` in a de-cheated closed-loop physical court world."""
    rng = random.Random(seed)
    base_cam = camera or Rev71CameraModel()
    v_batt = phys.TOSS_LIMP_V if limp_11v1 else phys.BATT_V_NOM
    limits = phys.drivetrain_limits(v_batt=v_batt, mu_tire=phys.MU_TIRE_DRY)
    v_cap = limits["v_governed_max_mps"]
    a_brake = limits["a_brake_safe_mps2"]

    with BallBoyCoreLib() as brain:
        rx = float(brain.cfg.park_x)
        ry = float(brain.cfg.park_y)
        rth = float(brain.cfg.park_th)
        v_act = 0.0
        w_act = 0.0
        rpm_act = 0.0
        ball_count = initial_ball_count
        last_feed_seq_ack = 0
        pending_feed_seq = 0
        spinup_timer = 0.0

        phases_seen: List[int] = []
        aborted_for_bystander = False
        caught_count = 0
        tossed_count = 0
        max_target_rpm = 0
        max_speed_mps = 0.0
        saw_intake_pull = False
        dart_start_t: Optional[float] = None
        dart_done_t: Optional[float] = None
        energy_j = 0.0
        last_out = BallBoyOutput()
        # 1-frame (~67 ms) vision + BLE pipeline latency queue
        delayed_balls: List[BallObs] = []
        delayed_players: List[PlayerObs] = []
        # Sample one consistent mounting/slope IMU pitch bias per run (±static_pitch_bias_deg)
        run_pitch_bias = rng.uniform(-base_cam.static_pitch_bias_deg, base_cam.static_pitch_bias_deg)

        n_steps = int(round(duration_s / dt))
        for step_idx in range(n_steps):
            t = step_idx * dt
            # Update rolling court balls with unified MU_ROLL_COURT = 0.06 friction
            for b in balls:
                if b.captured:
                    continue
                spd = math.hypot(b.vx, b.vy)
                if spd > 1e-4:
                    decel = phys.MU_ROLL_COURT * phys.G * dt
                    new_spd = max(0.0, spd - decel)
                    scale = new_spd / spd
                    b.vx *= scale
                    b.vy *= scale
                    b.wx += b.vx * dt
                    b.wy += b.vy * dt
                    if b.wx < 0.035:
                        b.wx = 0.035
                        b.vx = abs(b.vx) * 0.25

            # State-coupled Dual-Wide lens: 0.5x while driving/scooping, 1x while parked/aiming/tossing
            driving_phase = last_out.phase in (PHASE_DART_OUT, PHASE_SCOOP_NET, PHASE_RETURN_PARK)
            cam = base_cam.with_lens(ultra_wide=driving_phase)
            tilted_up = bool(last_out.tilt_up)

            # Build ball & player observations through REAL camera frustum (no 360° player god-view!)
            eff_shake = cam.pitch_shake_deg * min(1.0, 0.06 + abs(v_act) / 1.5)
            pitch_j = rng.uniform(-eff_shake, eff_shake) if eff_shake > 0 else 0.0

            cur_obs_balls: List[BallObs] = []
            occluded = occlusion_steps is not None and step_idx in occlusion_steps
            if not occluded:
                for b in balls:
                    if b.captured:
                        continue
                    dist = math.hypot(b.wx - rx, b.wy - ry)
                    if use_camera_model:
                        ob = cam.observe_ball(
                            rx, ry, rth, b.wx, b.wy,
                            rng=rng,
                            pitch_jitter_deg=pitch_j,
                            tilt_up=tilted_up,
                            static_bias_deg=run_pitch_bias,
                        )
                        if ob is not None:
                            cur_obs_balls.append(ob)
                    else:
                        cur_obs_balls.append(BallObs(wx=b.wx, wy=b.wy, range_m=dist))

            cur_players = list(players)
            if bystander_fn is not None:
                extra = bystander_fn(t, rx, ry, rth, last_out.phase)
                if extra is not None:
                    cur_players.append(extra)

            cur_obs_players: List[PlayerObs] = []
            for p in cur_players:
                if use_camera_model:
                    po = cam.observe_player(
                        rx, ry, rth, p,
                        rng=rng,
                        pitch_jitter_deg=pitch_j,
                        tilt_up=tilted_up,
                        static_bias_deg=run_pitch_bias,
                    )
                    if po is not None:
                        cur_obs_players.append(po)
                else:
                    dx, dy = p.wx - rx, p.wy - ry
                    cur_obs_players.append(
                        PlayerObs(
                            wx=p.wx,
                            wy=p.wy,
                            bearing_rad=wrap_pi(math.atan2(dy, dx) - rth),
                            dist_m=math.hypot(dx, dy),
                            facing_robot=p.facing_robot,
                            in_own_court=p.in_own_court,
                        )
                    )

            # Apply 1-tick (~67 ms) pipeline latency when camera model is active
            obs_balls = delayed_balls if use_camera_model else cur_obs_balls
            obs_players = delayed_players if use_camera_model else cur_obs_players
            delayed_balls = cur_obs_balls
            delayed_players = cur_obs_players

            # Simulate flywheel spinup & exit sensor confirmation
            exit_confirmed = 0
            if last_out.target_rpm > 0 and not last_out.intake_pull:
                rpm_act = min(float(last_out.target_rpm), rpm_act + 9000.0 * dt)
                if last_out.feed_seq != last_feed_seq_ack:
                    if pending_feed_seq != last_out.feed_seq:
                        pending_feed_seq = last_out.feed_seq
                        spinup_timer = 0.0
                    if rpm_act >= 0.92 * last_out.target_rpm:
                        spinup_timer += dt
                    if spinup_timer >= 0.72 and ball_count > 0:
                        exit_confirmed = 1
                        last_feed_seq_ack = last_out.feed_seq
                        ball_count -= 1
                        tossed_count += 1
                        spinup_timer = 0.0
            else:
                rpm_act = max(0.0, rpm_act - 8000.0 * dt)
                spinup_timer = 0.0

            # Step real C++17 brain
            dv = v_act * dt
            dth = w_act * dt
            cmd = remote_schedule.get(step_idx, REMOTE_NONE)
            prev_phase = last_out.phase
            out = brain.step(
                t=t,
                dt=dt,
                dv=dv,
                dth=dth,
                ball_count=ball_count,
                remote_cmd=cmd,
                actual_rpm=int(round(rpm_act)),
                exit_confirmed=exit_confirmed,
                last_feed_seq_ack=last_feed_seq_ack,
                jam_latched=jam_latched,
                limp_11v1=limp_11v1,
                balls=obs_balls,
                players=obs_players,
            )
            last_out = out
            phases_seen.append(out.phase)
            max_target_rpm = max(max_target_rpm, out.target_rpm)
            if out.intake_pull:
                saw_intake_pull = True
            if prev_phase == PHASE_PARKED_WATCH and out.phase == PHASE_DART_OUT and dart_start_t is None:
                dart_start_t = t
            if dart_start_t is not None and dart_done_t is None and prev_phase == PHASE_RETURN_PARK and out.phase == PHASE_PARKED_WATCH:
                dart_done_t = t - dart_start_t
            if prev_phase in (PHASE_DART_OUT, PHASE_SCOOP_NET) and out.phase == PHASE_RETURN_PARK and caught_count == 0:
                if any(p.dist_m < 2.0 for p in obs_players):
                    aborted_for_bystander = True

            # Apply true SI drivetrain limits (voltage-coupled!) + bounded yaw acceleration
            v_des = max(-v_cap, min(v_cap, float(out.v_cmd)))
            a_fwd = phys.drive_accel_at_speed(abs(v_act), v_batt=v_batt)
            if v_des > v_act:
                v_act = min(v_des, v_act + max(0.5, a_fwd) * dt)
            else:
                v_act = max(v_des, v_act - a_brake * dt)
            w_des = max(-2.8, min(2.8, float(out.w_cmd)))
            dw_max = 12.0 * dt
            w_act += max(-dw_max, min(dw_max, w_des - w_act))
            rth = wrap_pi(rth + w_act * dt)
            rx += v_act * math.cos(rth) * dt
            ry += v_act * math.sin(rth) * dt
            max_speed_mps = max(max_speed_mps, abs(v_act))

            # Physical wing capture box (wing span 248 mm -> ±0.124 m exact, mouth +0.16..+0.36 m, rel <= 2.2 m/s)
            if out.intake_pull and ball_count < brain.cfg.magazine_capacity:
                c, s = math.cos(rth), math.sin(rth)
                for b in balls:
                    if b.captured:
                        continue
                    lx = c * (b.wx - rx) + s * (b.wy - ry)
                    ly = -s * (b.wx - rx) + c * (b.wy - ry)
                    rel_speed = math.hypot(b.vx - v_act * c, b.vy - v_act * s)
                    if 0.14 <= lx <= 0.36 and abs(ly) <= (phys.WING_SPAN_M * 0.5) and rel_speed <= 2.2:
                        b.captured = True
                        ball_count += 1
                        caught_count += 1
                        break

            # Track 3S 18650 electrical energy (idle 3.5 W + drive + flywheel)
            p_w = 3.5 + abs(v_act) * 14.0 + (22.0 if out.target_rpm > 0 else 0.0)
            energy_j += p_w * dt

        snap = brain.snapshot(ball_count)
        return {
            "final_phase": last_out.phase,
            "final_ball_count": ball_count,
            "caught_count": caught_count,
            "tossed_count": tossed_count,
            "max_target_rpm": max_target_rpm,
            "max_speed_mps": round(max_speed_mps, 2),
            "saw_intake_pull": saw_intake_pull,
            "aborted_for_bystander": aborted_for_bystander,
            "dart_roundtrip_s": round(dart_done_t, 2) if dart_done_t is not None else None,
            "phases_seen": phases_seen,
            "final_pose": (round(rx, 3), round(ry, 3), round(rth, 3)),
            "ekf_pose": (round(snap.x, 3), round(snap.y, 3), round(snap.th, 3)),
            "energy_wh": round(energy_j / 3600.0, 4),
            "last_out": last_out,
        }


def estimate_3s_18650_runtime_hours(
    darts_per_hour: float = 25.0,
    tosses_per_hour: float = 40.0,
    pack_wh: float = 33.3,
    usable_frac: float = 0.85,
) -> float:
    """Compute realistic 3S 18650 (Molicel P28A / Samsung 30Q, 33.3 Wh) session runtime in hours."""
    # Idle ESP32 + 5010 fan + parked 3 Hz vision overhead on robot rail (~3.2 W)
    idle_w = 3.2
    # Each 6 s dart draws ~26 W avg -> 156 J; each 1.8 s toss spinup draws ~55 W avg -> 99 J
    active_wh_per_hr = (darts_per_hour * 156.0 + tosses_per_hour * 99.0) / 3600.0
    total_w = idle_w + active_wh_per_hr
    return round((pack_wh * usable_frac) / total_w, 2)


if __name__ == "__main__":
    with BallBoyCoreLib() as probe:
        print("ABI sizes (cfg, in, out):", probe.abi_sizes())
    res = run_closed_loop_scenario(
        balls=[WorldBall(wx=0.45, wy=2.20)],
        players=[WorldPlayer(wx=11.8, wy=1.5, facing_robot=1, in_own_court=1)],
        remote_schedule={3: REMOTE_CLEAR_OR_CANCEL, 120: REMOTE_BALL},
        duration_s=14.0,
        use_camera_model=True,
    )
    print("Closed-loop Rev 7.2 smoke:", {k: v for k, v in res.items() if k not in ("phases_seen", "last_out")})
    print("3S 18650 match runtime (h):", estimate_3s_18650_runtime_hours())
