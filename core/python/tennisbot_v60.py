"""Thin zero-logic Python ctypes bridge to core/build/libtennisbot.so (V6.0 C++17 Brain)."""
from __future__ import annotations

import ctypes
import math
from pathlib import Path
from typing import List, Tuple

_LIB_PATH = Path(__file__).resolve().parents[1] / "build" / "libtennisbot.so"


class VisionBallC(ctypes.Structure):
    _fields_ = [("lx", ctypes.c_float), ("ly", ctypes.c_float), ("is_far", ctypes.c_uint8)]


class VisionLineC(ctypes.Structure):
    _fields_ = [("rho", ctypes.c_float), ("alpha", ctypes.c_float), ("cls", ctypes.c_uint8)]


class SensorInputC(ctypes.Structure):
    _fields_ = [
        ("t", ctypes.c_float),
        ("dt", ctypes.c_float),
        ("est_dv", ctypes.c_float),
        ("est_dth", ctypes.c_float),
        ("est_dlat", ctypes.c_float),
        ("tof_l", ctypes.c_float),
        ("tof_r", ctypes.c_float),
        ("radar_m", ctypes.c_float),
        ("net_lx", ctypes.c_float),
        ("basket_lx", ctypes.c_float),
        ("basket_ly", ctypes.c_float),
        ("kw_l", ctypes.c_uint8),
        ("kw_r", ctypes.c_uint8),
        ("wing_l_deg", ctypes.c_float),
        ("wing_r_deg", ctypes.c_float),
        ("ir_picked_total", ctypes.c_int32),
        ("balls", ctypes.POINTER(VisionBallC)),
        ("n_balls", ctypes.c_int32),
        ("lines", ctypes.POINTER(VisionLineC)),
        ("n_lines", ctypes.c_int32),
    ]


class PlanWaypointC(ctypes.Structure):
    _fields_ = [
        ("wx", ctypes.c_float),
        ("wy", ctypes.c_float),
        ("lx", ctypes.c_float),
        ("ly", ctypes.c_float),
        ("weight", ctypes.c_float),
        ("is_wall", ctypes.c_uint8),
        ("wp_type", ctypes.c_uint8),
    ]


class StepOutputC(ctypes.Structure):
    _fields_ = [
        ("v_cmd", ctypes.c_float),
        ("w_cmd", ctypes.c_float),
        ("roller_pwm", ctypes.c_int32),
        ("plan_epoch", ctypes.c_int32),
        ("phase", ctypes.c_uint8),
        ("chk_event", ctypes.c_uint8),
        ("chk_matched", ctypes.c_int32),
    ]


class StateSnapshotC(ctypes.Structure):
    _fields_ = [
        ("ekf_x", ctypes.c_float),
        ("ekf_y", ctypes.c_float),
        ("ekf_th", ctypes.c_float),
        ("ekf_sig_xy", ctypes.c_float),
        ("learned_xmax", ctypes.c_float),
        ("learned_yleft", ctypes.c_float),
        ("learned_yright", ctypes.c_float),
        ("coverage_pct", ctypes.c_float),
        ("n_tracked_balls", ctypes.c_int32),
        ("n_plan_wps", ctypes.c_int32),
        ("tour_idx", ctypes.c_int32),
        ("plan_epoch", ctypes.c_int32),
        ("n_chk_inview", ctypes.c_int32),
        ("n_chk_look", ctypes.c_int32),
        ("n_chk_fail", ctypes.c_int32),
        ("n_clamp", ctypes.c_int32),
        ("n_net_upd", ctypes.c_int32),
        ("n_corner_ops", ctypes.c_int32),
        ("n_miss_recov", ctypes.c_int32),
        ("n_cte_replan", ctypes.c_int32),
        ("phase", ctypes.c_uint8),
        ("basket_known", ctypes.c_uint8),
        ("basket_wx", ctypes.c_float),
        ("basket_wy", ctypes.c_float),
    ]


class ConfigC(ctypes.Structure):
    _fields_ = [
        ("prior_x", ctypes.c_float),
        ("prior_y", ctypes.c_float),
        ("prior_th", ctypes.c_float),
        ("map_xmax", ctypes.c_float),
        ("map_ymax", ctypes.c_float),
        ("v_hw_max", ctypes.c_float),
        ("transit_v", ctypes.c_float),
        ("sprint_v", ctypes.c_float),
        ("wall_v", ctypes.c_float),
        ("ball_v", ctypes.c_float),
        ("corner_v", ctypes.c_float),
        ("hug_fence_m", ctypes.c_float),
        ("stepoff_m", ctypes.c_float),
        ("stepoff_min_leg", ctypes.c_float),
        ("q_scale", ctypes.c_float),
        ("basket_capacity", ctypes.c_int32),
        ("enable_recon", ctypes.c_uint8),
        ("enable_reloc", ctypes.c_uint8),
        ("enable_clamp", ctypes.c_uint8),
        ("learn_fences", ctypes.c_uint8),
        ("net_mode", ctypes.c_uint8),
        ("disable_stepoff", ctypes.c_uint8),
        ("require_self_localize", ctypes.c_uint8),
    ]


_LIB = None


def _load_lib():
    global _LIB
    if _LIB is None:
        lib = ctypes.CDLL(str(_LIB_PATH))
        lib.tb_create.restype = ctypes.c_void_p
        lib.tb_destroy.argtypes = [ctypes.c_void_p]
        lib.tb_default_config.argtypes = [ctypes.POINTER(ConfigC)]
        lib.tb_reset.argtypes = [ctypes.c_void_p, ctypes.POINTER(ConfigC)]
        lib.tb_set_operator_pose.argtypes = [ctypes.c_void_p, ctypes.c_float, ctypes.c_float, ctypes.c_float]
        lib.tb_step.argtypes = [ctypes.c_void_p, ctypes.POINTER(SensorInputC)]
        lib.tb_step.restype = StepOutputC
        lib.tb_get_plan.argtypes = [ctypes.c_void_p, ctypes.POINTER(PlanWaypointC), ctypes.c_int32]
        lib.tb_get_plan.restype = ctypes.c_int32
        lib.tb_get_state.argtypes = [ctypes.c_void_p, ctypes.c_float]
        lib.tb_get_state.restype = StateSnapshotC
        _LIB = lib
    return _LIB


class V60NativeController:
    """Drop-in ZeroOracleController replacement backed 100% by C++17 libtennisbot.so."""

    def __init__(self, policy, geom, prior_xyth: Tuple[float, float, float], map_xmax: float, map_ymax: float, **cfg_overrides):
        self.lib = _load_lib()
        self.handle = self.lib.tb_create()
        self.cfg = ConfigC()
        self.lib.tb_default_config(ctypes.byref(self.cfg))
        self.cfg.prior_x = float(prior_xyth[0])
        self.cfg.prior_y = float(prior_xyth[1])
        self.cfg.prior_th = float(prior_xyth[2])
        self.cfg.map_xmax = float(map_xmax)
        self.cfg.map_ymax = float(map_ymax)
        self.cfg.v_hw_max = float(getattr(geom, "v_hw_max", 1.10))
        self.cfg.require_self_localize = 0  # explicit prior supplied by simulator unless overridden
        for k, v in cfg_overrides.items():
            if hasattr(self.cfg, k):
                setattr(self.cfg, k, v)
        self.lib.tb_reset(self.handle, ctypes.byref(self.cfg))

        # Attributes inspected by simulate_honest_50ball for logging/replay
        self.request_tele_survey = True
        self.plan_epoch = 0
        self.latest_plan_local: List[List[float]] = []
        self.court_log: List[List[float]] = []
        self.line_fix_log: List[List] = []
        self._next_log_t = 0.0
        self._plan_buf = (PlanWaypointC * 128)()
        self._ball_buf = (VisionBallC * 96)()
        self._line_buf = (VisionLineC * 32)()
        self._sync_plan()
        self.plan_epoch = 1

    def __del__(self):
        if getattr(self, "handle", None):
            try:
                self.lib.tb_destroy(self.handle)
            except Exception:
                pass
            self.handle = None

    def _sync_plan(self):
        n = self.lib.tb_get_plan(self.handle, self._plan_buf, 128)
        loc = []
        for i in range(n):
            p = self._plan_buf[i]
            # Map V6.0 extended types cleanly for replay renderer (keep 0..5 + 6/7/8 mapped cleanly)
            typ = int(p.wp_type)
            if typ == 6:    # RECON -> render as open transit (0) or step-off
                typ = 0
            elif typ == 7:  # FRONTIER -> open transit
                typ = 0
            elif typ == 8:  # NET_PREP -> step-off
                typ = 2
            loc.append([float(p.lx), float(p.ly), float(p.weight), float(p.is_wall), typ])
        self.latest_plan_local = loc

    def step(self, sf, dt: float = 1.0 / 15.0):
        nb = 0
        for det in sf.detections:
            if nb >= 96:
                break
            self._ball_buf[nb].lx = float(det[0])
            self._ball_buf[nb].ly = float(det[1])
            is_ml = bool(det[2]) if len(det) > 2 else True
            self._ball_buf[nb].is_far = 0 if is_ml else 1
            nb += 1
        for fdet in getattr(sf, "far_cluster_dets", ()) or ():
            if nb >= 96:
                break
            self._ball_buf[nb].lx = float(fdet[0])
            self._ball_buf[nb].ly = float(fdet[1])
            self._ball_buf[nb].is_far = 2
            nb += 1

        nl = 0
        for ln in getattr(sf, "lines", ()) or ():
            if nl >= 32:
                break
            self._line_buf[nl].rho = float(ln[0])
            self._line_buf[nl].alpha = float(ln[1])
            self._line_buf[nl].cls = int(ln[2])
            nl += 1

        inp = SensorInputC()
        inp.t = float(sf.t)
        inp.dt = float(dt)
        inp.est_dv = float(sf.est_dv)
        inp.est_dth = float(sf.est_dth)
        inp.est_dlat = float(getattr(sf, "est_dlat", 0.0))
        inp.tof_l = float(sf.tof_l) if sf.tof_l is not None else -1.0
        inp.tof_r = float(sf.tof_r) if sf.tof_r is not None else -1.0
        inp.radar_m = float(sf.radar_m) if sf.radar_m is not None else -1.0
        inp.net_lx = float(sf.net_lx) if sf.net_lx is not None else -1.0
        if sf.basket_local is not None:
            inp.basket_lx = float(sf.basket_local[0])
            inp.basket_ly = float(sf.basket_local[1])
        else:
            inp.basket_lx = -99.0
            inp.basket_ly = 0.0
        inp.kw_l = 1 if sf.kw_l else 0
        inp.kw_r = 1 if sf.kw_r else 0
        inp.wing_l_deg = float(getattr(sf, "wing_l_deg", 0.0))
        inp.wing_r_deg = float(getattr(sf, "wing_r_deg", 0.0))
        inp.ir_picked_total = int(sf.ir_picked_total)
        inp.balls = self._ball_buf
        inp.n_balls = nb
        inp.lines = self._line_buf
        inp.n_lines = nl

        out = self.lib.tb_step(self.handle, ctypes.byref(inp))
        if int(out.plan_epoch) != self.plan_epoch:
            self._sync_plan()
            self.plan_epoch = int(out.plan_epoch)

        if out.chk_event != 0:
            kind = {1: "inview", 2: "look", 3: "fail"}.get(int(out.chk_event), "fail")
            self.line_fix_log.append([round(float(sf.t), 2), kind, int(out.chk_matched)])

        if sf.t >= self._next_log_t:
            self._next_log_t = sf.t + 0.5
            st = self.lib.tb_get_state(self.handle, float(sf.t))
            self.court_log.append([
                round(float(sf.t), 2),
                round(float(st.ekf_x), 3),
                round(float(st.ekf_y), 3),
                round(float(st.ekf_th), 4),
                round(float(st.ekf_sig_xy), 3),
            ])
        return float(out.v_cmd), float(out.w_cmd), int(out.roller_pwm)

    def state(self, t: float) -> StateSnapshotC:
        return self.lib.tb_get_state(self.handle, float(t))
