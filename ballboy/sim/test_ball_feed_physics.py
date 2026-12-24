#!/usr/bin/env python3
"""Unit tests verifying Rev 6.4 uphill failure and Rev 6.5 motorized GT2 sled 100% 1-ball feed."""

import unittest

import ballboy.sim.sim_ball_feed_physics as feed


class TestBallFeedPhysics(unittest.TestCase):
    def test_rev64_rear_gate_fails_uphill(self):
        res = feed.simulate_rev64_failure(26.0, feed.DRY_BALL)
        self.assertFalse(res["launched"])
        self.assertGreater(res["rolled_back_mm"], 15.0)

    def test_stopped_pinch_wheels_block_balls_under_braking(self):
        for spec in (feed.DRY_BALL, feed.WET_BALL):
            ret = feed.brake_retention_check(spec, brake_decel_mps2=3.2)
            self.assertGreater(ret["safety_factor"], 20.0)

    def test_rev65_motorized_sled_launches_all_3_single_dry_and_wet(self):
        for tilt, rpm in ((26.0, 6500.0), (26.0, 4000.0), (0.0, 1800.0)):
            for spec in (feed.DRY_BALL, feed.WET_BALL):
                res = feed.simulate_motorized_sled_sequence(tilt, rpm, spec, n_balls=3)
                self.assertTrue(res["all_single_launched"], f"Failed on {tilt}, {rpm}, {spec.name}: {res}")
                self.assertEqual(res["double_feeds"], 0, f"Double feed on {tilt}, {rpm}, {spec.name}: {res}")
                for s in res["shots"]:
                    self.assertLess(s["peak_sled_N"], 16.0)
                    if s["shot"] < 3:
                        self.assertGreater(s["ball2_margin_mm"], 35.0, f"Ball #2 too close to nip: {s}")

    def test_partial_load_1_and_2_balls(self):
        for n in (1, 2):
            res = feed.simulate_motorized_sled_sequence(26.0, 6500.0, feed.WET_BALL, n_balls=n)
            self.assertTrue(res["all_single_launched"])
            self.assertEqual(res["double_feeds"], 0)


if __name__ == "__main__":
    unittest.main()
