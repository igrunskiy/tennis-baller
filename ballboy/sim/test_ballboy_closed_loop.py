#!/usr/bin/env python3
"""Unified fast (<2 s) closed-loop real-brain simulation test suite for OP-COURT POCKET Rev 7.2.

Replaces 5 redundant standalone Python simulators with direct closed-loop tests of
the ACTUAL compiled C++17 brain (`libballboy.so`), canonical `ballboy_spec.json`,
Rev 7.1 camera homography, and 5 kHz `ballboy_physics.py` Newtonian bench checks.
"""

from __future__ import annotations

import math
import unittest

import ballboy.sim.ballboy_physics as phys
import ballboy.sim.sim_ballboy_closed_loop as sim


class TestBallBoyClosedLoop(unittest.TestCase):
    def test_01_abi_sizes_and_spec_parity(self):
        spec = phys.load_spec()
        self.assertEqual(spec["hardware"]["track_width_mm"], 211)
        self.assertEqual(spec["hardware"]["wing_span_mm"], 248.0)
        self.assertEqual(spec["launcher"]["toss_limp_mv"], 10200)
        self.assertEqual(spec["launcher"]["drive_cutoff_mv"], 9900)
        self.assertEqual(spec["launcher"]["drive_recover_mv"], 10500)

        with sim.BallBoyCoreLib() as brain:
            cfg_sz, in_sz, out_sz = brain.abi_sizes()
            self.assertEqual((cfg_sz, in_sz, out_sz), (32, 56, 20))

    def test_02_rev71_camera_homography_blind_spot_and_distractor_rejection(self):
        cam = sim.Rev71CameraModel(pitch_shake_deg=3.0, yaw_bias_deg=1.5, px_noise_std=0.0)
        # Nominal unshaken projection accuracy at 2.5 m ahead of parked robot
        nom_cam = sim.Rev71CameraModel(pitch_shake_deg=0.0, yaw_bias_deg=0.0, px_noise_std=0.0)
        obs = nom_cam.observe_ball(rx=0.0, ry=0.0, rth=0.0, bwx=2.5, bwy=0.1)
        self.assertIsNotNone(obs)
        assert obs is not None
        self.assertAlmostEqual(obs.wx, 2.5, delta=0.02)
        self.assertAlmostEqual(obs.wy, 0.1, delta=0.02)

        # Near-intake blind spot (< 15 cm ahead of camera lens) returns None
        self.assertIsNone(cam.observe_ball(rx=0.0, ry=0.0, rth=0.0, bwx=0.15, bwy=0.0))

        # Yellow shoe (elongated aspect ratio) and oversized cone rejected; real ball kept
        r_exp = cam.fx * (phys.R_BALL_NOM / 3.0)
        filtered = cam.filter_distractors([
            {"id": 1, "aspect_ratio": 1.02, "range_m": 3.0, "radius_px": r_exp},          # real ball
            {"id": 2, "aspect_ratio": 2.35, "range_m": 3.0, "radius_px": r_exp * 2.1},    # yellow tennis shoe
            {"id": 3, "aspect_ratio": 1.05, "range_m": 3.0, "radius_px": r_exp * 2.8},    # yellow court cone
        ])
        self.assertEqual([c["id"] for c in filtered], [1])

    def test_03_closed_loop_camera_scoop_occlusion_and_baseline_toss(self):
        # 3-frame net occlusion + ±3° pitch shake + 1.5° yaw bias + real libballboy.so brain
        # Ball settles after 1.5 s (step 23) -> trigger CLEAR at step 26, BALL return at step 180
        cam = sim.Rev71CameraModel(pitch_shake_deg=3.0, yaw_bias_deg=1.5, px_noise_std=0.9)
        res = sim.run_closed_loop_scenario(
            balls=[sim.WorldBall(wx=0.45, wy=2.20)],
            players=[sim.WorldPlayer(wx=11.8, wy=1.5, facing_robot=1, in_own_court=1)],
            remote_schedule={50: sim.REMOTE_CLEAR_OR_CANCEL, 200: sim.REMOTE_BALL},
            duration_s=18.0,
            use_camera_model=True,
            camera=cam,
            occlusion_steps={65, 66, 67},
            seed=42,
        )
        self.assertEqual(res["caught_count"], 1, f"Failed camera-guided scoop: {res}")
        self.assertEqual(res["tossed_count"], 1, f"Failed baseline return toss: {res}")
        self.assertEqual(res["final_ball_count"], 0)
        self.assertGreaterEqual(res["max_target_rpm"], 5600)
        self.assertLessEqual(res["max_target_rpm"], 6500)
        self.assertIsNotNone(res["dart_roundtrip_s"])
        self.assertLess(res["dart_roundtrip_s"], 9.0)

        # Verify 1-bounce baseline, service, and close-roll SI trajectories
        base = phys.simulate_toss_si(6500.0, 26.0)
        svc = phys.simulate_toss_si(4000.0, 26.0)
        roll = phys.simulate_toss_si(1800.0, 0.0)
        self.assertGreater(base["bounce_m"], 10.5)
        self.assertLess(base["bounce_m"], 12.5)
        self.assertGreater(svc["bounce_m"], 4.0)
        self.assertLess(svc["bounce_m"], 6.0)
        self.assertGreater(roll["stop_m"], 2.8)

    def test_04_adversarial_far_net_y_minus_5_2_reachability(self):
        # Far opposite net corner (y = -5.2 m, ~22 m round-trip from park): must catch and return cleanly!
        res = sim.run_closed_loop_scenario(
            balls=[sim.WorldBall(wx=0.45, wy=-5.20)],
            players=[sim.WorldPlayer(wx=11.8, wy=1.0, facing_robot=1, in_own_court=1)],
            remote_schedule={26: sim.REMOTE_CLEAR_OR_CANCEL},
            duration_s=20.0,
        )
        self.assertEqual(res["caught_count"], 1, f"Far-net ball missed: {res}")
        self.assertEqual(res["final_phase"], sim.PHASE_PARKED_WATCH)
        self.assertIsNotNone(res["dart_roundtrip_s"])
        self.assertLess(res["dart_roundtrip_s"], 16.0)

    def test_05_unconditional_bystander_abort_dart_and_toss(self):
        # (a) Out-of-court bystander (in_own_court=0) steps within 1.4 m mid-dart -> instant abort!
        def dart_bystander(t: float, rx: float, ry: float, phase: int):
            if phase in (sim.PHASE_DART_OUT, sim.PHASE_SCOOP_NET):
                return sim.WorldPlayer(wx=rx + 1.1, wy=ry, facing_robot=0, in_own_court=0)
            return None

        res_dart = sim.run_closed_loop_scenario(
            balls=[sim.WorldBall(wx=0.45, wy=1.80)],
            players=[sim.WorldPlayer(wx=11.8, wy=1.5, facing_robot=1, in_own_court=1)],
            remote_schedule={26: sim.REMOTE_CLEAR_OR_CANCEL},
            duration_s=8.0,
            bystander_fn=dart_bystander,
        )
        self.assertTrue(res_dart["aborted_for_bystander"], f"Did not abort dart for bystander: {res_dart}")
        self.assertEqual(res_dart["caught_count"], 0)
        self.assertEqual(res_dart["final_phase"], sim.PHASE_PARKED_WATCH)

        # (b) Out-of-court bystander walks within 1.5 m while aiming/spinning up to toss -> instant disarm!
        def toss_bystander(t: float, rx: float, ry: float, phase: int):
            if phase in (sim.PHASE_AIM_PLAYER, sim.PHASE_SPINUP_TOSS):
                return sim.WorldPlayer(wx=rx + 1.2, wy=ry + 0.3, facing_robot=0, in_own_court=0)
            return None

        res_toss = sim.run_closed_loop_scenario(
            balls=[],
            players=[sim.WorldPlayer(wx=11.8, wy=1.5, facing_robot=1, in_own_court=1)],
            remote_schedule={3: sim.REMOTE_BALL},
            initial_ball_count=2,
            duration_s=4.0,
            bystander_fn=toss_bystander,
        )
        self.assertEqual(res_toss["tossed_count"], 0, f"Tossed despite <2.0m bystander: {res_toss}")
        self.assertEqual(res_toss["final_phase"], sim.PHASE_PARKED_WATCH)
        self.assertEqual(res_toss["last_out"].target_rpm, 0)

    def test_06_net_rebound_moving_intercept_and_fast_rally_reject(self):
        # (a) Slow net rebound (vx=+1.35 m/s, stops near x=1.9 m <= 3.2 m) -> intercepted!
        res_slow = sim.run_closed_loop_scenario(
            balls=[sim.WorldBall(wx=0.35, wy=2.40, vx=1.35, vy=0.0)],
            players=[sim.WorldPlayer(wx=11.8, wy=1.5, facing_robot=1, in_own_court=1)],
            remote_schedule={6: sim.REMOTE_CLEAR_OR_CANCEL},
            duration_s=10.0,
        )
        self.assertEqual(res_slow["caught_count"], 1, f"Failed slow net-rebound intercept: {res_slow}")
        self.assertEqual(res_slow["final_phase"], sim.PHASE_PARKED_WATCH)

        # (b) Fast/deep live rally shots (4.0 m/s & 12.0 m/s) -> brain refuses dart and stays parked!
        for fast_v in (4.0, 12.0):
            res_fast = sim.run_closed_loop_scenario(
                balls=[sim.WorldBall(wx=0.35, wy=2.40, vx=fast_v, vy=0.0)],
                players=[sim.WorldPlayer(wx=11.8, wy=1.5, facing_robot=1, in_own_court=1)],
                remote_schedule={6: sim.REMOTE_CLEAR_OR_CANCEL},
                duration_s=2.0,
            )
            self.assertEqual(
                res_fast["caught_count"],
                0,
                f"Dangerous dart into {fast_v} m/s live rally ball!",
            )
            self.assertNotIn(sim.PHASE_DART_OUT, res_fast["phases_seen"])

    def test_07_parked_passive_feed_me_catch_and_fast_ball_lock(self):
        # Compute a point 1.6 m dead ahead of the parked robot (park_x=1.80, park_y=5.80, park_th=-2.10)
        px, py, pth = 1.80, 5.80, -2.10
        fx, fy = math.cos(pth), math.sin(pth)

        # Gentle 1.2 m/s ball rolled straight toward parked robot mouth -> autonomous catch!
        res_feed = sim.run_closed_loop_scenario(
            balls=[sim.WorldBall(wx=px + 1.5 * fx, wy=py + 1.5 * fy, vx=-1.2 * fx, vy=-1.2 * fy)],
            players=[sim.WorldPlayer(wx=11.8, wy=1.5, facing_robot=1, in_own_court=1)],
            remote_schedule={},  # ZERO remote presses!
            duration_s=3.0,
        )
        self.assertTrue(res_feed["saw_intake_pull"], f"Parked Feed-Me did not spin intake: {res_feed}")
        self.assertEqual(res_feed["caught_count"], 1, f"Parked Feed-Me missed gentle ball: {res_feed}")

        # Fast 4.5 m/s live shot rolling toward parked robot -> hard-locked (intake_pull == 0)!
        res_fast = sim.run_closed_loop_scenario(
            balls=[sim.WorldBall(wx=px + 2.0 * fx, wy=py + 2.0 * fy, vx=-4.5 * fx, vy=-4.5 * fy)],
            players=[sim.WorldPlayer(wx=11.8, wy=1.5, facing_robot=1, in_own_court=1)],
            remote_schedule={},
            duration_s=1.0,
        )
        self.assertFalse(res_fast["saw_intake_pull"], "Parked Feed-Me triggered on >2.5 m/s ball!")

    def test_08_limp_home_10v2_and_freeze_estop_toggle(self):
        # Low-battery limp_11v1=1 blocks tossing completely
        res_limp = sim.run_closed_loop_scenario(
            balls=[],
            players=[sim.WorldPlayer(wx=11.8, wy=1.5, facing_robot=1, in_own_court=1)],
            remote_schedule={2: sim.REMOTE_BALL},
            initial_ball_count=2,
            limp_11v1=1,
            duration_s=2.0,
        )
        self.assertEqual(res_limp["max_target_rpm"], 0)
        self.assertEqual(res_limp["tossed_count"], 0)

        # Freeze toggle pauses robot mid-dart immediately
        res_freeze = sim.run_closed_loop_scenario(
            balls=[sim.WorldBall(wx=0.45, wy=2.20)],
            players=[sim.WorldPlayer(wx=11.8, wy=1.5, facing_robot=1, in_own_court=1)],
            remote_schedule={26: sim.REMOTE_CLEAR_OR_CANCEL, 32: sim.REMOTE_FREEZE_TOGGLE},
            duration_s=3.0,
        )
        self.assertIn(sim.PHASE_DART_OUT, res_freeze["phases_seen"])
        self.assertEqual(res_freeze["final_phase"], sim.PHASE_PAUSED)
        self.assertEqual(res_freeze["last_out"].v_cmd, 0.0)
        self.assertEqual(res_freeze["last_out"].target_rpm, 0)

    def test_09_5khz_newtonian_pickup_bench_and_3s_18650_runtime(self):
        cases = [
            dict(name="dry_center", ball_dia_mm=67.0, mu_wheel=phys.MU_TIRE_DRY, y_off_mm=0.0),
            dict(name="wet_dew", ball_dia_mm=69.5, mu_wheel=phys.MU_TIRE_WET, y_off_mm=15.0),
            dict(name="net_0mm_antisnag", ball_dia_mm=67.0, mu_wheel=phys.MU_TIRE_DRY, at_net=True, net_drag_n=0.6),
            dict(name="funnel_55mm", ball_dia_mm=67.0, mu_wheel=phys.MU_TIRE_DRY, y_off_mm=55.0),
            dict(name="wet_3rd_stack", ball_dia_mm=69.5, mu_wheel=phys.MU_TIRE_WET, n_existing=2),
            dict(name="rolling_catch_1_2mps", ball_dia_mm=67.0, ball_speed_toward_robot_mps=1.2),
        ]
        for kw in cases:
            out = phys.simulate_pickup_si(**kw)
            self.assertTrue(out["passed"], f"5 kHz Newtonian pickup failed for {kw['name']}: {out}")
            self.assertFalse(out["net_snag"], f"Net snag detected for {kw['name']}")

        runtime_h = sim.estimate_3s_18650_runtime_hours()
        self.assertGreaterEqual(runtime_h, 3.5)


if __name__ == "__main__":
    unittest.main()
