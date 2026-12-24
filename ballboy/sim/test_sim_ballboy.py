#!/usr/bin/env python3
"""TDD tests for ballboy/sim/sim_ballboy_match.py."""

import pathlib
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))


class TestSimBallBoy(unittest.TestCase):
    def test_zero_spin_twin_wheel_toss_hits_baseline_waist_height(self):
        import sim_ballboy_match as sim

        res = sim.simulate_toss(rpm_pre=6500.0, launch_deg=26.0)
        self.assertGreaterEqual(res["bounce_m"], 9.0)
        self.assertLessEqual(res["bounce_m"], 11.6)
        self.assertIsNotNone(res["height_at_13_1m"])
        self.assertGreaterEqual(res["height_at_13_1m"], 0.50)
        self.assertLessEqual(res["height_at_13_1m"], 1.15)
        self.assertLessEqual(res["flight_time_s"], 1.8)

    def test_match_safe_and_practice_auto_closed_loop_and_battery(self):
        import sim_ballboy_match as sim

        m_res = sim.run_match_scenario("match_safe", n_points=20)
        self.assertEqual(m_res["rally_intrusions"], 0)
        self.assertEqual(m_res["back_turned_tosses"], 0)
        self.assertGreaterEqual(m_res["balls_picked"], 10)
        self.assertGreaterEqual(m_res["balls_tossed"], 10)
        self.assertLess(m_res["projected_2h_wh_robot_only"], 18.0)
        self.assertGreater(m_res["est_runtime_hours_robot_only"], 3.5)

        p_res = sim.run_match_scenario("practice_auto", n_points=20)
        self.assertEqual(p_res["rally_intrusions"], 0)
        self.assertEqual(p_res["back_turned_tosses"], 0)
        self.assertGreaterEqual(p_res["balls_picked"], 10)
        self.assertLess(p_res["avg_vision_hz"], 6.0)


if __name__ == "__main__":
    unittest.main()
