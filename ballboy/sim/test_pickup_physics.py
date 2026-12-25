#!/usr/bin/env python3
"""Unit tests for Newtonian contact-physics pickup simulator (open court + at the net)."""

import pathlib
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import sim_pickup_physics as sim


class TestPickupPhysics(unittest.TestCase):
    def test_all_12_newtonian_open_and_net_cases_pass(self):
        results = sim.run_all_cases(record_trace=False)
        self.assertEqual(len(results), 12)
        for r in results:
            self.assertTrue(r["passed"], f"Case failed: {r}")
            self.assertFalse(r["net_snag"], f"Net snag in {r['name']}")
            self.assertIsNotNone(r["t_capture_s"])
            max_t = 1.35 if ("+65 mm" in r["name"] or "parallel" in r["name"]) else (0.95 if ("Wet 3rd" in r["name"] or "wet + 3rd" in r["name"]) else 0.85)
            self.assertLessEqual(r["t_capture_s"], max_t, f"Slow capture in {r['name']}: {r['t_capture_s']}s")

    def test_rolling_ball_catch_5_case_matrix(self):
        results = sim.run_rolling_catch_cases()
        self.assertEqual(len(results), 9)
        by_name = {r["name"]: r for r in results}

        for r in results:
            self.assertTrue(r["passed"], f"Rolling catch case failed: {r}")
            self.assertTrue(r.get("brain_checked"), f"Case bypassed real libballboy.so: {r}")
            self.assertFalse(r["net_snag"], f"Net snag in {r['name']}")
            self.assertFalse(r["bounced_out"], f"Bounce-out in {r['name']}")

        # Rejected fast-ball cases (4.0 m/s & 12.0 m/s rally) verified by real compiled C++ libballboy.so
        for key in ("1d. Live shot 4.0 m/s (REJECT >2.5)", "5. Rally 12 m/s @ 0.4 m (REJECT)"):
            r = by_name[key]
            self.assertTrue(r["rejected_fast_ball"])
            self.assertFalse(r["captured"])
            self.assertFalse(r["dart_triggered"])
            self.assertEqual(r["rpm_cmd"], 0)
            self.assertEqual(r["brain_v_cmd"], 0.0)

        # Captured cases must engage pinch wheels (F_max > 5 N) and finish cleanly
        for r in results:
            if not r["rejected_fast_ball"]:
                self.assertTrue(r["captured"], f"Missed capture: {r['name']}")
                self.assertEqual(r["rpm_cmd"], 1150)
                self.assertGreater(r["max_wheel_force_n"], 5.0, f"No wheel contact in {r['name']}")
                self.assertIsNotNone(r["t_capture_s"])
                self.assertLessEqual(r["t_capture_s"], 1.2)

        # Net-parallel creep must lead intercept by 0.35 s with 0.0 mm net snag
        creep = by_name["3. Net-parallel creep 0.40 m/s (lead)"]
        self.assertEqual(creep["intercept_lead_s"], 0.35)
        self.assertEqual(creep["net_deflection_mm"], 0.0)


if __name__ == "__main__":
    unittest.main()
