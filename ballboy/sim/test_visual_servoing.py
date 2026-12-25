#!/usr/bin/env python3
"""Unit tests for OP-COURT POCKET Rev 5 visual-servoing & camera simulator."""

import json
import pathlib
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import sim_visual_servoing as sim


class TestVisualServoing(unittest.TestCase):
    def test_rev4_camera_geometry_and_homography_round_trip(self):
        cam = sim.Rev4CameraModel()
        self.assertAlmostEqual(cam.x_m, 0.0772, places=4)
        self.assertAlmostEqual(cam.y_m, 0.0540, places=4)
        self.assertAlmostEqual(cam.z_m, 0.2930, places=4)
        self.assertLess(cam.optical_near_ground_m, 0.15)

        h_res = sim.evaluate_homography_accuracy(cam)
        self.assertLess(h_res["round_trip_max_err_mm"], 1e-5)
        self.assertGreater(h_res["jitter_err_mm_at_2_5m"], h_res["jitter_err_mm_at_0_3m"])

        # Inside < 15 cm blind spot -> invisible
        blind_obs = cam.observe_ball_body(cam.x_m + 0.12, 0.0, add_noise=False)
        self.assertFalse(blind_obs["visible"])
        self.assertEqual(blind_obs["reason"], "blind_spot")

        # Beyond blind spot -> visible and accurately unprojected
        vis_obs = cam.observe_ball_body(cam.x_m + 0.50, 0.04, add_noise=False)
        self.assertTrue(vis_obs["visible"])
        self.assertAlmostEqual(vis_obs["x_est_m"], cam.x_m + 0.50, places=5)
        self.assertAlmostEqual(vis_obs["y_est_m"], 0.04, places=5)

    def test_framerate_switching_3hz_to_15hz(self):
        res = sim.simulate_framerate_switching()
        self.assertTrue(res["passed"], f"Framerate switch failed: {res}")
        self.assertAlmostEqual(res["measured_watch_hz"], 3.0, delta=0.4)
        self.assertAlmostEqual(res["measured_active_attempted_hz"], 15.0, delta=0.6)
        self.assertGreaterEqual(res["measured_active_delivered_hz"], 12.0)
        self.assertEqual(res["lost_target_aborts"], 0)
        self.assertGreater(res["active_frames_dropped"], 0)

    def test_practice_mode_silence_gating_and_dwell(self):
        res = sim.simulate_practice_gating()
        self.assertTrue(res["passed"], f"Practice gating failed: {res}")
        self.assertEqual(res["false_darts_during_rally"], 0)
        self.assertTrue(res["dart_triggered"])
        self.assertGreaterEqual(res["silence_at_dart_s"], 4.5)
        self.assertGreaterEqual(res["dwell_at_dart_s"], 1.5)
        self.assertGreater(res["blocked_by_silence_ticks"], 0)
        self.assertGreater(res["blocked_by_speed_or_dwell_ticks"], 0)

    def test_match_mode_clicker_double_tap_and_player_abort(self):
        res = sim.simulate_match_clicker_and_abort()
        self.assertTrue(res["passed"], f"Match clicker/abort failed: {res}")
        self.assertEqual(res["false_darts_2nd_serve_pause"], 0)
        self.assertEqual(res["false_darts_single_tap"], 0)
        self.assertEqual(res["armed_on_double_tap_count"], 2)
        self.assertTrue(res["player_proximity_abort_triggered"])
        self.assertLessEqual(res["abort_reaction_ms"], 350.0)
        self.assertLessEqual(res["abort_stop_dist_m"], 0.18)

    def test_blind_spot_dead_reckoning_sweep(self):
        res = sim.simulate_blind_spot_sweep()
        self.assertTrue(res["passed"], f"Blind-spot sweep failed: {res}")
        self.assertEqual(res["total_cases"], 15)
        self.assertEqual(res["captured_count"], 15)
        self.assertEqual(res["capture_rate_pct"], 100.0)
        self.assertLessEqual(res["max_abs_lat_err_mm"], 70.0)
        for c in res["cases"]:
            self.assertTrue(c["entered_blind_spot"])
            self.assertTrue(c["captured"])

    def test_rev71_spec_sync_and_adversarial_outdoor_servoing(self):
        # 1) Verify Rev 7.1 single-source-of-truth spec sync
        spec = sim.load_spec()
        chassis = sim.Rev4Chassis()
        self.assertAlmostEqual(chassis.wing_span_m, spec["hardware"]["wing_span_mm"] / 1000.0, places=4)
        self.assertAlmostEqual(chassis.track_width_m, spec["hardware"]["track_width_mm"] / 1000.0, places=4)
        self.assertAlmostEqual(sim.BATT_V_NOM, 11.1, places=3)
        self.assertAlmostEqual(sim.BATT_R_INT_OHM, 0.06, places=4)
        self.assertAlmostEqual(sim.TOSS_LIMP_V, spec["launcher"]["toss_limp_mv"] / 1000.0, places=4)
        self.assertAlmostEqual(sim.DRIVE_CUTOFF_V, spec["launcher"]["drive_cutoff_mv"] / 1000.0, places=4)
        self.assertAlmostEqual(sim.MU_ROLL, 0.06, places=4)

        # 2) Verify uncompensated +-3 deg camera pitch shake actually perturbs unprojected range
        cam = sim.Rev4CameraModel()
        nom = cam.observe_ball_body(cam.x_m + 1.50, 0.0, add_noise=False, pitch_shake_deg=0.0)
        shaken = cam.observe_ball_body(cam.x_m + 1.50, 0.0, add_noise=False, pitch_shake_deg=3.0)
        self.assertTrue(nom["visible"] and shaken["visible"])
        self.assertGreater(abs(shaken["x_est_m"] - nom["x_est_m"]), 0.10, "Pitch shake had no homography effect")

        # 3) Run combined adversarial stress test: yellow shoes + 3-frame occlusion + +-3 deg pitch + yaw odom bias
        adv = sim.simulate_adversarial_visual_servoing()
        self.assertTrue(adv["passed"], f"Adversarial visual servoing failed: {adv}")
        self.assertEqual(adv["captured_count"], adv["total_cases"])
        self.assertGreater(adv["distractors_injected"], 0)
        self.assertEqual(adv["distractors_accepted"], 0)
        self.assertEqual(adv["distractors_rejected"], adv["distractors_injected"])
        self.assertGreaterEqual(adv["min_occluded_frames"], 3)
        self.assertLessEqual(adv["max_abs_lat_err_mm"], 70.0)

    def test_export_json_cli(self):
        script = pathlib.Path(__file__).resolve().parent / "sim_visual_servoing.py"
        with tempfile.TemporaryDirectory() as td:
            out_path = pathlib.Path(td) / "vs_summary.json"
            proc = subprocess.run(
                [sys.executable, str(script), "--export-json", str(out_path)],
                check=True,
                capture_output=True,
                text=True,
            )
            self.assertIn("Exported JSON summary", proc.stdout)
            data = json.loads(out_path.read_text(encoding="utf-8"))
            self.assertEqual(data["schema"], "ballboy_visual_servoing_v1")
            self.assertIn("blind_spot_sweep", data["scenarios"])
            self.assertIn("-65mm", data["scenarios"]["blind_spot_sweep"]["sample_traces"])
            self.assertIn("+65mm", data["scenarios"]["blind_spot_sweep"]["sample_traces"])


if __name__ == "__main__":
    unittest.main()
