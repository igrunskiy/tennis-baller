#!/usr/bin/env python3
"""Closed-loop integration tests driving compiled C++ libballboy.so via sim_ballboy_match.py."""

import ctypes
import math
import pathlib
import sys
import unittest

SIM_DIR = pathlib.Path(__file__).resolve().parent
if str(SIM_DIR) not in sys.path:
    sys.path.insert(0, str(SIM_DIR))

import sim_ballboy_match as sim  # noqa: E402


class _BrainHarness:
    """Thin closed-loop test harness wrapping real libballboy.so with exact midpoint kinematics."""

    def __init__(self, park_x: float = 1.8, park_y: float = 5.8, park_th: float = -2.1):
        self.lib = sim._load_lib()
        self.h = self.lib.bb_create()
        self.cfg = sim.BallBoyConfig()
        self.lib.bb_default_config(ctypes.byref(self.cfg))
        self.lib.bb_reset(self.h, ctypes.byref(self.cfg))
        self.lib.bb_set_park_pose(self.h, park_x, park_y, park_th)
        self.rx = park_x
        self.ry = park_y
        self.rth = park_th
        self.t = 0.0
        self.prev_v = 0.0
        self.prev_w = 0.0

    def close(self) -> None:
        if self.h:
            self.lib.bb_destroy(self.h)
            self.h = None

    def step(
        self,
        dt: float = 0.05,
        *,
        ball_count: int = 0,
        mode: int = sim.MODE_MATCH_SAFE,
        remote_cmd: int = sim.REMOTE_NONE,
        secs_since_racket_hit: float = 6.0,
        limp_11v1: int = 0,
        balls: list[tuple[float, float]] | None = None,
        players: list[sim.PlayerObs] | None = None,
    ) -> sim.BallBoyOutput:
        self.t += dt
        b_list = []
        if balls:
            for bx, by in balls:
                b_list.append(sim.BallObs(bx, by, math.hypot(bx - self.rx, by - self.ry)))
        b_arr = (sim.BallObs * len(b_list))(*b_list) if b_list else None
        p_arr = (sim.PlayerObs * len(players))(*players) if players else None

        inp = sim.BallBoyInput(
            t=self.t,
            dt=dt,
            dv=self.prev_v * dt,
            dth=self.prev_w * dt,
            ball_count=ball_count,
            mode=mode,
            clicker_event=0,
            remote_cmd=remote_cmd,
            secs_since_racket_hit=secs_since_racket_hit,
            actual_rpm=0,
            exit_confirmed=0,
            last_feed_seq_ack=0,
            jam_latched=0,
            limp_11v1=limp_11v1,
            balls=b_arr,
            n_balls=len(b_list),
            players=p_arr,
            n_players=len(players) if players else 0,
        )
        out = self.lib.bb_step(self.h, ctypes.byref(inp))
        self.rx, self.ry, self.rth = sim._integrate_pose(self.rx, self.ry, self.rth, out.v_cmd, out.w_cmd, dt)
        self.prev_v, self.prev_w = out.v_cmd, out.w_cmd
        return out


class TestBallBoyMatchRealCore(unittest.TestCase):
    def test_abi_sizes_and_clean_cmake_build_path(self):
        self.assertEqual(sim.BUILD_DIR, sim.REPO_ROOT / "ballboy" / "core" / "build")
        self.assertEqual(sim.LIB_PATH, sim.BUILD_DIR / "libballboy.so")

        lib = sim._load_lib()
        self.assertTrue(hasattr(lib, "bb_abi_sizes"), "libballboy.so must export bb_abi_sizes")

        cfg_sz = ctypes.c_size_t(0)
        in_sz = ctypes.c_size_t(0)
        out_sz = ctypes.c_size_t(0)
        lib.bb_abi_sizes(ctypes.byref(cfg_sz), ctypes.byref(in_sz), ctypes.byref(out_sz))
        self.assertEqual(cfg_sz.value, ctypes.sizeof(sim.BallBoyConfig))
        self.assertEqual(in_sz.value, ctypes.sizeof(sim.BallBoyInput))
        self.assertEqual(out_sz.value, ctypes.sizeof(sim.BallBoyOutput))

        cfg = sim.BallBoyConfig()
        lib.bb_default_config(ctypes.byref(cfg))
        self.assertAlmostEqual(cfg.cruise_v_mps, 2.20, places=2)
        self.assertGreaterEqual(cfg.dart_timeout_s, 10.0)
        self.assertFalse(cfg.allow_visual_wave)

    def test_honest_intake_cone_rejects_700mm_and_rear_teleport(self):
        # Rev 7.1 wings: 248 mm span (+-0.124 m), <= 0.14 m ahead of nose
        self.assertAlmostEqual(sim.WING_SPAN_M, 0.248, places=4)
        self.assertAlmostEqual(sim.WING_HALF_M, 0.124, places=4)
        self.assertTrue(sim.is_in_intake_cone(0.0, 0.0, 0.0, 0.10, 0.12))
        self.assertTrue(sim.is_in_intake_cone(0.0, 0.0, 0.0, 0.14, -0.124))
        # Reject old 700 mm omnidirectional teleport distances, rear, and outside wings
        self.assertFalse(sim.is_in_intake_cone(0.0, 0.0, 0.0, 0.50, 0.0))
        self.assertFalse(sim.is_in_intake_cone(0.0, 0.0, 0.0, 0.15, 0.0))
        self.assertFalse(sim.is_in_intake_cone(0.0, 0.0, 0.0, -0.05, 0.0))
        self.assertFalse(sim.is_in_intake_cone(0.0, 0.0, 0.0, 0.10, 0.13))

    def test_match_safe_first_serve_fault_and_explicit_remote_dart(self):
        env = _BrainHarness()
        try:
            net_ball = (0.8, 2.2)
            baseline_player = [sim.PlayerObs(12.5, 0.0, 0.0, 12.5, 1, 0, 1)]

            # 1) 1st-serve fault sits still for 3.0 s during serve prep -> MUST stay parked in Match-Safe!
            for _ in range(60):
                out = env.step(
                    mode=sim.MODE_MATCH_SAFE,
                    secs_since_racket_hit=6.0,
                    balls=[net_ball],
                    players=baseline_player,
                )
                self.assertEqual(out.phase, sim.PHASE_PARKED_WATCH)
                self.assertEqual(out.v_cmd, 0.0)
                self.assertEqual(out.w_cmd, 0.0)

            # 2) Explicit REMOTE_CLEAR_OR_CANCEL triggers dart -> honest intake-cone pickup -> return park
            out = env.step(
                mode=sim.MODE_MATCH_SAFE,
                remote_cmd=sim.REMOTE_CLEAR_OR_CANCEL,
                secs_since_racket_hit=6.0,
                balls=[net_ball],
                players=baseline_player,
            )
            self.assertEqual(out.phase, sim.PHASE_DART_OUT)
            self.assertEqual(out.beacon_state, sim.BEACON_SCOOPING)
            self.assertEqual(out.chirp_event, sim.CHIRP_DART_START)

            captured = False
            returned_park = False
            ball_count = 0
            for _ in range(260):
                out = env.step(
                    mode=sim.MODE_MATCH_SAFE,
                    ball_count=ball_count,
                    secs_since_racket_hit=6.0,
                    balls=[] if captured else [net_ball],
                    players=baseline_player,
                )
                if not captured and out.intake_pull and sim.is_in_intake_cone(env.rx, env.ry, env.rth, *net_ball):
                    captured = True
                    ball_count = 1
                if captured and out.phase == sim.PHASE_PARKED_WATCH:
                    returned_park = True
                    break

            self.assertTrue(captured, "Failed to capture net ball inside honest Rev 7.1 intake cone")
            self.assertTrue(returned_park, "Failed to return to park after scoop")
        finally:
            env.close()

    def test_practice_auto_dart_waits_for_silence_and_dwell_then_scoops(self):
        env = _BrainHarness()
        try:
            net_ball = (0.8, 2.2)
            baseline_player = [sim.PlayerObs(12.5, 0.0, 0.0, 12.5, 1, 0, 1)]

            # 1) Racket silence < 4.5 s -> MUST hold even after ball has been stationary 2.0 s
            for _ in range(40):
                out = env.step(
                    mode=sim.MODE_PRACTICE_AUTO,
                    secs_since_racket_hit=3.0,
                    balls=[net_ball],
                    players=baseline_player,
                )
                self.assertEqual(out.phase, sim.PHASE_PARKED_WATCH)
                self.assertEqual(out.v_cmd, 0.0)

            # 2) Silence crosses >= 4.5 s -> auto-darts without remote cmd and captures honestly
            darted = False
            captured = False
            ball_count = 0
            for _ in range(260):
                out = env.step(
                    mode=sim.MODE_PRACTICE_AUTO,
                    ball_count=ball_count,
                    secs_since_racket_hit=5.0,
                    balls=[] if captured else [net_ball],
                    players=baseline_player,
                )
                if out.phase == sim.PHASE_DART_OUT:
                    darted = True
                if not captured and out.intake_pull and sim.is_in_intake_cone(env.rx, env.ry, env.rth, *net_ball):
                    captured = True
                    ball_count = 1
                if captured and out.phase == sim.PHASE_PARKED_WATCH:
                    break

            self.assertTrue(darted, "Practice-Auto failed to auto-dart after >=4.5 s silence + settled ball")
            self.assertTrue(captured, "Practice-Auto failed to capture ball honestly")
        finally:
            env.close()

    def test_player_proximity_abort_inside_and_outside_court_lines(self):
        for in_own_court in (1, 0):
            with self.subTest(in_own_court=in_own_court):
                env = _BrainHarness()
                try:
                    net_ball = (0.8, 2.2)
                    # Settle ball for 1.6 s
                    for _ in range(34):
                        env.step(mode=sim.MODE_MATCH_SAFE, balls=[net_ball])

                    # Command dart
                    out = env.step(
                        mode=sim.MODE_MATCH_SAFE,
                        remote_cmd=sim.REMOTE_CLEAR_OR_CANCEL,
                        balls=[net_ball],
                    )
                    self.assertEqual(out.phase, sim.PHASE_DART_OUT)

                    # Drive 0.5 s into dart
                    for _ in range(10):
                        out = env.step(mode=sim.MODE_MATCH_SAFE, balls=[net_ball])
                    self.assertEqual(out.phase, sim.PHASE_DART_OUT)

                    # Person steps within 1.5 m (< 2.0 m abort threshold), whether inside court OR on apron (in_own_court=0)!
                    bystander = [sim.PlayerObs(env.rx + 1.0, env.ry - 1.1, 0.2, 1.5, 1, 0, in_own_court)]
                    out = env.step(mode=sim.MODE_MATCH_SAFE, balls=[net_ball], players=bystander)
                    self.assertEqual(
                        out.phase,
                        sim.PHASE_RETURN_PARK,
                        f"Failed <2.0 m proximity abort when in_own_court={in_own_court}",
                    )
                finally:
                    env.close()

        # Also verify parked-catch safety lock refuses intake_pull when apron bystander (in_own_court=0) is < 2.0 m away
        env = _BrainHarness(park_x=0.0, park_y=0.0, park_th=0.0)
        try:
            bystander = [sim.PlayerObs(0.5, 1.2, 0.8, 1.3, 1, 0, 0)]
            for k in range(10):
                bx = 1.8 - k * 0.05 * 1.2  # 1.2 m/s gentle feed straight into mouth
                out = env.step(mode=sim.MODE_MATCH_SAFE, balls=[(bx, 0.0)], players=bystander)
                self.assertEqual(out.intake_pull, 0, "Parked catch must NOT spin up with <2.0 m bystander outside court lines")
                self.assertEqual(out.target_rpm, 0)
        finally:
            env.close()

    def test_far_net_reachability_from_park_y_5_80(self):
        env = _BrainHarness(park_x=1.8, park_y=5.8, park_th=-2.1)
        try:
            far_ball = (0.8, -5.2)  # ~11.05 m across full doubles net from park_y=+5.80 m
            # Settle ball for 1.6 s
            for _ in range(34):
                env.step(mode=sim.MODE_MATCH_SAFE, balls=[far_ball])

            out = env.step(
                mode=sim.MODE_MATCH_SAFE,
                remote_cmd=sim.REMOTE_CLEAR_OR_CANCEL,
                balls=[far_ball],
            )
            self.assertEqual(out.phase, sim.PHASE_DART_OUT)

            captured = False
            reached_scoop = False
            ball_count = 0
            t_start = env.t
            t_capture = None
            for _ in range(300):  # up to 15 s
                out = env.step(
                    mode=sim.MODE_MATCH_SAFE,
                    ball_count=ball_count,
                    balls=[] if captured else [far_ball],
                )
                if out.phase == sim.PHASE_SCOOP_NET:
                    reached_scoop = True
                if not captured and out.intake_pull and sim.is_in_intake_cone(env.rx, env.ry, env.rth, *far_ball):
                    captured = True
                    ball_count = 1
                    t_capture = env.t - t_start
                    break

            self.assertTrue(reached_scoop, "Far-net ball at y=-5.2 m never reached PHASE_SCOOP_NET (dart timed out!)")
            self.assertTrue(captured, "Far-net ball at y=-5.2 m was not captured inside honest Rev 7.1 intake cone")
            self.assertLess(t_capture, env.cfg.dart_timeout_s)
        finally:
            env.close()

    def test_limp_home_refuses_darts_tosses_and_returns_to_park(self):
        env = _BrainHarness()
        try:
            net_ball = (0.8, 2.2)
            baseline_player = [sim.PlayerObs(12.5, 0.0, 0.0, 12.5, 1, 0, 1)]

            # Settle net ball
            for _ in range(34):
                env.step(mode=sim.MODE_MATCH_SAFE, balls=[net_ball], players=baseline_player)

            # 1) While parked with limp_11v1=1: refuse dart AND refuse toss
            out_dart = env.step(
                mode=sim.MODE_MATCH_SAFE,
                remote_cmd=sim.REMOTE_CLEAR_OR_CANCEL,
                limp_11v1=1,
                balls=[net_ball],
                players=baseline_player,
            )
            self.assertEqual(out_dart.phase, sim.PHASE_PARKED_WATCH)
            self.assertEqual(out_dart.v_cmd, 0.0)
            self.assertEqual(out_dart.intake_pull, 0)

            out_toss = env.step(
                mode=sim.MODE_MATCH_SAFE,
                ball_count=2,
                remote_cmd=sim.REMOTE_BALL,
                limp_11v1=1,
                balls=[net_ball],
                players=baseline_player,
            )
            self.assertEqual(out_toss.phase, sim.PHASE_PARKED_WATCH)
            self.assertEqual(out_toss.target_rpm, 0)

            # 2) Dart away under healthy voltage, then trigger limp_11v1=1 mid-dart -> MUST return to park!
            out = env.step(
                mode=sim.MODE_MATCH_SAFE,
                remote_cmd=sim.REMOTE_CLEAR_OR_CANCEL,
                limp_11v1=0,
                balls=[net_ball],
                players=baseline_player,
            )
            self.assertEqual(out.phase, sim.PHASE_DART_OUT)
            for _ in range(20):
                out = env.step(mode=sim.MODE_MATCH_SAFE, limp_11v1=0, balls=[net_ball], players=baseline_player)
            self.assertGreater(math.hypot(env.rx - 1.8, env.ry - 5.8), 1.0)

            out_limp = env.step(mode=sim.MODE_MATCH_SAFE, limp_11v1=1, balls=[net_ball], players=baseline_player)
            self.assertEqual(out_limp.phase, sim.PHASE_RETURN_PARK)
            self.assertEqual(out_limp.target_rpm, 0)
            self.assertEqual(out_limp.intake_pull, 0)

            returned = False
            for _ in range(200):
                out = env.step(mode=sim.MODE_MATCH_SAFE, limp_11v1=1, balls=[net_ball], players=baseline_player)
                if out.phase == sim.PHASE_PARKED_WATCH:
                    returned = True
                    break
            self.assertTrue(returned, "Robot failed to limp home to park under limp_11v1=1")
            self.assertLessEqual(math.hypot(env.rx - 1.8, env.ry - 5.8), 0.35)
        finally:
            env.close()


if __name__ == "__main__":
    unittest.main()
