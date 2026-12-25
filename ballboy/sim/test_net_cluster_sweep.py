#!/usr/bin/env python3
"""Unit tests for v4 fast net-pickup-only ballboy/sim/sim_net_cluster_sweep.py."""

import json
import math
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import sim_net_cluster_sweep as sim


class TestNetClusterSweep(unittest.TestCase):
    def test_three_consecutive_net_ball_pickups_zero_snag(self):
        cluster = sim.simulate_net_cluster()
        self.assertEqual(cluster["total"], 3)
        self.assertEqual(cluster["passed"], 3)
        self.assertFalse(cluster["any_net_snag"])
        for b in cluster["balls"]:
            self.assertTrue(b["passed"], f"Pickup failed: {b}")
            self.assertEqual(b["net_snag_mm"], 0.0)
            self.assertEqual(b["funnel_lip_mm"], 18.0)
            self.assertEqual(b["pickup_tilt_deg"], -8.0)
            self.assertIsNotNone(b["t_capture_s"])
            self.assertLessEqual(b["t_capture_s"], 0.95)
        self.assertEqual(cluster["balls"][2]["pinch_gap_mm"], 64.0)

    def test_honest_quality_labels_match_height_bands(self):
        self.assertEqual(sim._classify_quality(False, False, False, 0.30, 0.0, 0.0, 8.0, 8.0), "Low shin bounce")
        self.assertEqual(sim._classify_quality(False, False, False, 0.45, 0.0, 0.0, 8.0, 8.0), "Low knee bounce")
        self.assertEqual(sim._classify_quality(False, False, False, 0.65, 0.0, 0.0, 8.0, 8.0), "Thigh-high bounce")
        self.assertEqual(sim._classify_quality(False, False, False, 0.90, 0.0, 0.0, 8.0, 8.0), "Good waist catch")
        self.assertEqual(sim._classify_quality(False, False, False, 1.30, 0.0, 0.0, 8.0, 8.0), "High shoulder bounce")
        self.assertEqual(sim._classify_quality(True, False, False, 0.03, 0.1, 0.0, 3.6, 3.5), "Stops on target")
        self.assertTrue(sim._classify_quality(True, False, False, 0.03, 0.8, 0.0, 4.3, 3.5).startswith("Overshoots"))

    def test_distance_solved_close_roll_stops_on_target(self):
        rpm_roll = sim.solve_rpm_for_distance(3.5, 0.0)
        self.assertLessEqual(rpm_roll, 1800.0)
        r = sim.simulate_return_shot(rpm_cmd=rpm_roll, launch_deg=0.0, target_dist_m=3.5, record_profile=True)
        self.assertEqual(r["mode"], "close_roll")
        self.assertEqual(r["launch_deg"], 0.0)
        self.assertLessEqual(abs(r["final_range_m"] - 3.5), 0.50)
        self.assertTrue(r["passed"], f"Close roll failed: {r}")

    def test_rev71_spec_sync_single_source_of_truth(self):
        spec = sim.load_spec()
        self.assertAlmostEqual(sim.WING_SPAN_M, spec["hardware"]["wing_span_mm"] / 1000.0, places=4)
        self.assertAlmostEqual(sim.TRACK_W, spec["hardware"]["track_width_mm"] / 1000.0, places=4)
        self.assertAlmostEqual(sim.BATT_V_NOM, 11.1, places=3)
        self.assertAlmostEqual(sim.BATT_R_INT_OHM, 0.06, places=4)
        self.assertAlmostEqual(sim.DRIVE_GEAR_EFF, 1.00, places=4)
        self.assertAlmostEqual(sim.MU_ROLL, 0.06, places=4)
        self.assertAlmostEqual(sim.V_MAX, 2.535, delta=0.02)
        b_limp = sim.battery_state(spec["launcher"]["toss_limp_mv"] / 1000.0, spec)
        self.assertTrue(b_limp["limp_11v1"])
        self.assertFalse(b_limp["drive_cutoff"])
        b_cut = sim.battery_state(spec["launcher"]["drive_cutoff_mv"] / 1000.0, spec)
        self.assertTrue(b_cut["drive_cutoff"])

    def test_three_single_ball_returns_nominal(self):
        shots = sim.simulate_three_returns(wind_lon_mph=0.0, wind_cross_mph=0.0, battery_v=sim.BATT_V_NOM)
        self.assertEqual(len(shots), 3)
        roll, service, baseline = shots
        self.assertEqual(roll["mode"], "close_roll")
        self.assertLessEqual(abs(roll["final_range_m"] - 3.5), 0.50)
        self.assertTrue(roll["passed"])

        for s in (service, baseline):
            self.assertEqual(s["mode"], "one_bounce")
            self.assertEqual(s["launch_deg"], 26.0)
            self.assertGreaterEqual(s["rpm_applied"], 3150.0)
            self.assertLessEqual(s["rpm_applied"], 6500.0)
            self.assertGreaterEqual(s["bounces"], 1)
            self.assertLess(s["bounce_m"], s["target_dist_m"])
            self.assertIsNotNone(s["arrival_z_m"])
            ts = [pt[0] for pt in s["traj"]]
            self.assertTrue(all(ts[i] < ts[i + 1] for i in range(len(ts) - 1)))

    def test_wind_and_battery_sag_sweep_bounds_and_limp_home(self):
        sweep = sim.run_sweep()
        self.assertEqual(sweep["total_runs"], 300)
        self.assertEqual(sweep["nominal_runs"], 180)
        self.assertEqual(sweep["limp_runs"], 120)

        self.assertGreaterEqual(sweep["nominal_pass_rate"], 0.90)
        self.assertEqual(sweep["limp_passed"], 120)
        self.assertEqual(sweep["limp_pass_rate"], 1.0)
        self.assertEqual(sweep["limp_11v1_inhibited_tosses"], 90)
        self.assertEqual(sweep["cutoff_10v8_count"], 60)

        self.assertLessEqual(sweep["close_roll_max_range_err_m"], 0.65)
        self.assertLessEqual(sweep["one_bounce_max_cross_drift_m"], 0.65)

    def test_v5_fast_cross_net_sprint_replay(self):
        with tempfile.TemporaryDirectory() as tmp:
            out_path = pathlib.Path(tmp) / "ballboy_replay_data.json"
            sim.export_replay_json(out_path)
            size_bytes = out_path.stat().st_size
            self.assertLess(size_bytes, 120 * 1024, f"Replay JSON too large: {size_bytes} bytes")

            data = json.loads(out_path.read_text(encoding="utf-8"))
            self.assertEqual(data["meta"]["version"], 5)
            self.assertEqual(data["meta"]["mode"], "cross_net_sprint")
            self.assertEqual(data["meta"]["sample_hz"], 20)
            _, py = data["meta"]["robot"]["park_xy"]
            self.assertGreaterEqual(abs(py), 6.5)

            expected = ("net_1ball_sprint", "net_3ball_sweep", "net_abort_retreat")
            for name in expected:
                self.assertIn(name, data["scenarios"])
                sc = data["scenarios"][name]
                self.assertEqual(sc["shots"], [])
                m = sc["metrics"]
                for k in ("round_trip_s", "peak_speed_mps", "balls_cleared", "net_snag_mm", "exit_clear_s"):
                    self.assertIn(k, m)
                self.assertEqual(m["net_snag_mm"], 0.0)
                min_pk = 1.90 if name == "net_abort_retreat" else 2.50
                self.assertGreaterEqual(m["peak_speed_mps"], min_pk, f"Too slow in {name}: {m['peak_speed_mps']} m/s")

                frames = sc["frames"]
                self.assertGreater(len(frames), 40)
                self.assertGreaterEqual(frames[0]["ry"], 6.4)
                if name in ("net_1ball_sprint", "net_3ball_sweep"):
                    self.assertLess(sc["exit_park_xy"][1], -6.4, f"{name} must exit behind PARK_WEST")
                    self.assertLess(frames[-1]["ry"], -6.4, f"{name} did not cross to PARK_WEST: ry={frames[-1]['ry']}")
                else:
                    self.assertGreater(frames[-1]["ry"], 6.4, f"{name} must retreat to PARK_EAST")

                for i, fr in enumerate(frames):
                    self.assertGreaterEqual(fr["rth"], -math.pi - 1e-3)
                    self.assertLessEqual(fr["rth"], math.pi + 1e-3)
                    for bx, _ in fr["b"]:
                        self.assertLessEqual(abs(bx), 1.2, f"Back-wall ball in {name}: x={bx}")

                    if i > 0:
                        prev = frames[i - 1]
                        dt = round(fr["t"] - prev["t"], 4)
                        self.assertAlmostEqual(dt, 0.05, delta=0.011, msg=f"Bad dt={dt} in {name}")
                        self.assertLessEqual(abs(fr["p_dist"] - prev["p_dist"]), 0.35, f"p_dist jump in {name}")

                        vx = (fr["rx"] - prev["rx"]) / dt
                        vy = (fr["ry"] - prev["ry"]) / dt
                        spd = math.hypot(vx, vy)
                        if spd > 0.25:
                            vel_th = math.atan2(vy, vx)
                            mid_th = math.atan2(
                                math.sin(prev["rth"]) + math.sin(fr["rth"]),
                                math.cos(prev["rth"]) + math.cos(fr["rth"]),
                            )
                            ang_err = abs(math.degrees(sim.wrap_angle(vel_th - mid_th)))
                            self.assertLess(ang_err, 20.0, f"Crab-walk in {name} at t={fr['t']}: {ang_err:.1f} deg")

                        if len(fr["b"]) < len(prev["b"]):
                            remaining = {tuple(pt) for pt in fr["b"]}
                            gone = [pt for pt in prev["b"] if tuple(pt) not in remaining]
                            for bx, by in gone:
                                d_prev = math.hypot(prev["rx"] - bx, prev["ry"] - by)
                                d_cur = math.hypot(fr["rx"] - bx, fr["ry"] - by)
                                rel_x = (bx - prev["rx"]) * math.cos(prev["rth"]) + (by - prev["ry"]) * math.sin(prev["rth"])
                                self.assertLessEqual(min(d_prev, d_cur), 0.14, f"Teleport scoop in {name}")
                                self.assertGreaterEqual(rel_x, -0.05, f"Rear scoop in {name}: rel_x={rel_x:.3f}")

            s1_fault = data["scenarios"]["net_1ball_sprint"]["rally_balls"][0]
            t_fault_end = s1_fault["traj"][-1][0]
            first_live = next(fr["t"] for fr in data["scenarios"]["net_1ball_sprint"]["frames"] if fr["b"])
            self.assertLessEqual(abs(first_live - t_fault_end), 0.06, "Fault ball disappearance gap!")
            self.assertEqual(data["scenarios"]["net_1ball_sprint"]["metrics"]["balls_cleared"], 1)
            self.assertEqual(data["scenarios"]["net_3ball_sweep"]["metrics"]["balls_cleared"], 3)
            self.assertTrue(data["scenarios"]["net_3ball_sweep"]["dew"])
            self.assertTrue(any(fr["phase"] == "ABORT_PLAYER" for fr in data["scenarios"]["net_abort_retreat"]["frames"]))


if __name__ == "__main__":
    unittest.main()
