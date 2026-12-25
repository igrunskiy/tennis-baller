#!/usr/bin/env python3
"""Unit tests for ballboy/sim/sim_net_rebound_intercept.py."""

import json
import math
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import sim_net_rebound_intercept as sim


class TestNetReboundIntercept(unittest.TestCase):
    def test_four_scenarios_physics_and_invariants(self):
        scenarios = sim.build_scenarios()
        self.assertEqual(
            set(scenarios.keys()),
            {"net_drop_slow_roll", "angled_cord_rebound", "deep_rebound_reject", "double_net_intercept"},
        )

        # Verify unified Rev 7.1 spec & MU_ROLL = 0.06
        self.assertAlmostEqual(sim.MU_ROLL, 0.06, places=4)
        self.assertAlmostEqual(sim.WING_SPAN_M, 0.248, places=4)
        self.assertAlmostEqual(sim.TRACK_W, 0.211, places=4)
        self.assertAlmostEqual(sim.V_MAX, 2.535, delta=0.02)

        # Active cross-net rebound scenarios — ALL gated by real C++ libballboy.so
        for name, expected_cleared, min_catch_v in (
            ("net_drop_slow_roll", 1, 0.20),
            ("angled_cord_rebound", 1, 0.20),
            ("double_net_intercept", 2, 0.15),
        ):
            sc = scenarios[name]
            m = sc["metrics"]
            self.assertFalse(m["rejected"])
            self.assertTrue(m["brain_triggered_dart"], f"Real C++ brain failed to trigger dart in {name}: {m}")
            self.assertGreater(m["brain_max_v_cmd"], 0.0, f"Real C++ brain did not command forward v in {name}: {m}")
            self.assertGreater(m["brain_steps_evaluated"], 0)
            self.assertEqual(m["balls_cleared"], expected_cleared)
            self.assertEqual(m["net_snag_mm"], 0.0)
            self.assertGreaterEqual(m["hops_before_catch"], 1)
            self.assertGreater(m["max_z_after_net_m"], 0.08)
            self.assertGreaterEqual(m["ball_speed_at_catch_mps"][-1], min_catch_v,
                                    f"Not moving at catch in {name}: {m['ball_speed_at_catch_mps']}")

            frames = sc["frames"]
            # Starts East, exits West
            self.assertGreater(frames[0]["ry"], 6.4)
            self.assertLess(frames[-1]["ry"], -6.4)
            self.assertLess(sc["exit_park_xy"][1], -6.4)

            for i, fr in enumerate(frames):
                self.assertGreaterEqual(fr["rth"], -math.pi - 1e-3)
                self.assertLessEqual(fr["rth"], math.pi + 1e-3)
                self.assertGreaterEqual(fr["rx"], 0.12, f"Net intrusion in {name} at t={fr['t']}: rx={fr['rx']}")
                if i > 0:
                    prev = frames[i - 1]
                    dt = round(fr["t"] - prev["t"], 4)
                    self.assertAlmostEqual(dt, 0.05, delta=0.011)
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

                    # Pickup gate: ball disappears ONLY when robot nose is <= 0.14 m and IN FRONT
                    if len(fr["live_balls"]) < len(prev["live_balls"]):
                        rem_ids = {b[0] for b in fr["live_balls"]}
                        gone = [b for b in prev["live_balls"] if b[0] not in rem_ids]
                        for _, bx, by, _, _ in gone:
                            d_prev = math.hypot(prev["rx"] - bx, prev["ry"] - by)
                            d_cur = math.hypot(fr["rx"] - bx, fr["ry"] - by)
                            rel_x = (bx - prev["rx"]) * math.cos(prev["rth"]) + (by - prev["ry"]) * math.sin(prev["rth"])
                            self.assertLessEqual(min(d_prev, d_cur), 0.18, f"Teleport scoop in {name}")
                            self.assertGreaterEqual(rel_x, -0.05, f"Rear scoop in {name}: rel_x={rel_x:.3f}")

        # Rejected fast/deep rebound scenario: REAL C++ brain MUST return v == 0, w == 0 across all steps!
        rej = scenarios["deep_rebound_reject"]
        rm = rej["metrics"]
        self.assertTrue(rm["rejected"])
        self.assertFalse(rm["brain_triggered_dart"])
        self.assertGreaterEqual(rm["brain_steps_evaluated"], 40)
        self.assertEqual(rm["brain_max_v_cmd"], 0.0, f"Real C++ brain commanded v!=0 on fast/deep rebound: {rm}")
        self.assertEqual(rm["brain_max_w_cmd"], 0.0, f"Real C++ brain commanded w!=0 on fast/deep rebound: {rm}")
        self.assertEqual(rm["balls_cleared"], 0)
        self.assertEqual(rm["peak_robot_mps"], 0.0)
        self.assertTrue(all(fr["spd"] == 0.0 and fr["phase"] == "HOLD_FAST" for fr in rej["frames"]))

    def test_export_json_compact_under_110kb(self):
        with tempfile.TemporaryDirectory() as tmp:
            out_path = pathlib.Path(tmp) / "net_rebound_replay_data.json"
            sim.export_replay_json(out_path)
            size_bytes = out_path.stat().st_size
            self.assertLess(size_bytes, 110 * 1024, f"JSON too large: {size_bytes} bytes")
            data = json.loads(out_path.read_text(encoding="utf-8"))
            self.assertEqual(data["meta"]["mode"], "net_rebound_intercept")
            self.assertEqual(len(data["scenarios"]), 4)


if __name__ == "__main__":
    unittest.main()
