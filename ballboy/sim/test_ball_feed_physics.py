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

    def test_adversarial_wet_swollen_69_5mm_worn_65_4mm_and_10v5_3s_sag(self):
        # 1) Brake retention must hold even for worn small 65.4 mm and wet swollen 69.5 mm balls
        for spec in (feed.WORN_SMALL_BALL, feed.WET_SWOLLEN_BALL):
            ret = feed.brake_retention_check(spec, brake_decel_mps2=3.2)
            self.assertGreater(ret["safety_factor"], 15.0, f"Weak brake retention for {spec.name}: {ret}")

        # 2) Full 3-ball sequential launch under 10.5 V 3S sag across 69.5 mm wet swollen & 65.4 mm worn small balls
        for tilt, rpm in ((26.0, 6500.0), (26.0, 4000.0), (0.0, 1800.0)):
            for spec in (feed.WET_SWOLLEN_BALL, feed.WORN_SMALL_BALL):
                res = feed.simulate_motorized_sled_sequence(
                    tilt, rpm, spec, n_balls=3, battery_v=10.5
                )
                self.assertEqual(res["battery_v"], 10.5)
                self.assertAlmostEqual(res["ball_dia_mm"], spec.ball_dia_mm, places=1)
                self.assertTrue(
                    res["all_single_launched"],
                    f"Failed 10.5 V sag feed for {spec.name} @ {tilt}deg/{rpm}RPM: {res}",
                )
                self.assertEqual(
                    res["double_feeds"],
                    0,
                    f"Double-feed under 10.5 V sag for {spec.name}: {res}",
                )
                for s in res["shots"]:
                    self.assertLess(s["peak_sled_N"], feed.SLED_F_LIMIT, f"Sled jammed/hit limit: {s}")
                    if s["shot"] < 3:
                        self.assertGreater(s["ball2_margin_mm"], 30.0, f"Ball #2 too close to nip: {s}")


if __name__ == "__main__":
    unittest.main()
