#!/usr/bin/env python3
"""TDD tests for ballboy/protocol/ballboy_spec.json and sync_ballboy_spec.py."""

import json
import pathlib
import subprocess
import sys
import unittest

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
SPEC_PATH = REPO_ROOT / "ballboy" / "protocol" / "ballboy_spec.json"
MAIN_SPEC_PATH = REPO_ROOT / "protocol" / "tennisbot_spec.json"
SYNC_SCRIPT = REPO_ROOT / "ballboy" / "tools" / "sync_ballboy_spec.py"
GENERATED_FILES = [
    REPO_ROOT / "ballboy" / "firmware" / "include" / "ballboy_protocol.h",
    REPO_ROOT / "ballboy" / "core" / "include" / "ballboy" / "ballboy_protocol_consts.hpp",
    REPO_ROOT / "packages" / "tennisbot_core" / "lib" / "src" / "ballboy_protocol_consts.dart",
]


class TestSyncBallBoySpec(unittest.TestCase):
    def test_spec_invariants_and_main_ble_parity(self):
        self.assertTrue(SPEC_PATH.exists(), f"Missing {SPEC_PATH}")
        spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
        main_spec = json.loads(MAIN_SPEC_PATH.read_text(encoding="utf-8"))

        self.assertEqual(spec["device_name"], "TennisBot-BallBoy")
        self.assertEqual(spec["ble"]["service_uuid"], main_spec["ble"]["service_uuid"])
        self.assertEqual(spec["ble"]["launch_cmd_uuid"], "4f540005-9c2d-4a12-8b3e-1f6c7d8e9a01")
        self.assertEqual(spec["ble"]["launch_telem_uuid"], "4f540006-9c2d-4a12-8b3e-1f6c7d8e9a01")
        self.assertEqual(spec["ble"]["watchdog_ms"], main_spec["ble"]["esp32_watchdog_ms"])

        hw = spec["hardware"]
        self.assertEqual(hw["magazine_capacity"], 3)
        self.assertEqual(hw["pickup_tilt_deg"], -6.0)
        self.assertEqual(hw["launch_tilt_deg"], 26.0)
        self.assertLessEqual(hw["folded_mm"][0], 300)
        self.assertLessEqual(hw["folded_mm"][1], 210)
        self.assertLessEqual(hw["max_printed_part_mm"], 245)

        l = spec["launcher"]
        self.assertLessEqual(l["flywheel_max_rpm"], 7800)
        self.assertLess(l["flywheel_roll_rpm"], l["flywheel_service_rpm"])
        self.assertLess(l["flywheel_service_rpm"], l["flywheel_baseline_rpm"])
        self.assertLessEqual(l["flywheel_baseline_rpm"], l["flywheel_max_rpm"])
        self.assertGreater(l["toss_limp_mv"], l["drive_cutoff_mv"])
        self.assertGreater(l["drive_recover_mv"], l["toss_limp_mv"])
        self.assertEqual(l["min_arm_ms"], 700)
        self.assertEqual(l["shot_cooldown_ms"], 1200)
        self.assertEqual(l["drive_mutex_pct"], 10)

        v = spec["vision"]
        self.assertEqual(v["watch_vision_hz"], 3)
        self.assertEqual(v["active_vision_hz"], 15)

    def test_sync_check_passes_and_detects_drift(self):
        self.assertTrue(SYNC_SCRIPT.exists(), f"Missing {SYNC_SCRIPT}")
        res = subprocess.run(
            [sys.executable, str(SYNC_SCRIPT), "--check"],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
        )
        self.assertEqual(res.returncode, 0, f"--check failed:\n{res.stdout}\n{res.stderr}")
        for f in GENERATED_FILES:
            self.assertTrue(f.exists(), f"Missing generated file {f}")

        # Verify drift detection fails non-zero when a generated file is mutated
        target = GENERATED_FILES[0]
        orig = target.read_text(encoding="utf-8")
        try:
            target.write_text(orig + "\n// drift\n", encoding="utf-8")
            drift = subprocess.run(
                [sys.executable, str(SYNC_SCRIPT), "--check"],
                cwd=str(REPO_ROOT),
                capture_output=True,
                text=True,
            )
            self.assertNotEqual(drift.returncode, 0, "Expected --check to fail on drifted file")
        finally:
            target.write_text(orig, encoding="utf-8")


if __name__ == "__main__":
    unittest.main()
