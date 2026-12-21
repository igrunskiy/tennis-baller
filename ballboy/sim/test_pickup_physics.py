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
            max_t = 1.35 if ("+65 mm" in r["name"] or "parallel" in r["name"]) else 0.85
            self.assertLessEqual(r["t_capture_s"], max_t, f"Slow capture in {r['name']}: {r['t_capture_s']}s")


if __name__ == "__main__":
    unittest.main()
