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
        self.assertEqual(hw["pickup_tilt_deg"], -8.0)
        self.assertEqual(hw["launch_tilt_deg"], 26.0)
        self.assertLessEqual(hw["folded_mm"][0], 390)
        self.assertLessEqual(hw["folded_mm"][1], 262)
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

    def test_firmware_gpio_uniqueness_detects_collision(self):
        import importlib.util
        import tempfile

        spec_mod = importlib.util.spec_from_file_location("sync_ballboy_spec", SYNC_SCRIPT)
        mod = importlib.util.module_from_spec(spec_mod)
        spec_mod.loader.exec_module(mod)

        # Real firmware main.cpp must have zero GPIO collisions
        self.assertEqual(mod.check_firmware_gpio_uniqueness(), [])

        # Synthetic duplicate GPIO 35 must fail loudly
        with tempfile.TemporaryDirectory() as td:
            bad_cpp = pathlib.Path(td) / "main.cpp"
            bad_cpp.write_text(
                "constexpr int kPinSledHomeSw = 35;\n"
                "constexpr int kPinChassisBtn = 35;\n",
                encoding="utf-8",
            )
            errs = mod.check_firmware_gpio_uniqueness(bad_cpp)
            self.assertEqual(len(errs), 1)
            self.assertIn("GPIO 35", errs[0])
            self.assertIn("kPinSledHomeSw", errs[0])
            self.assertIn("kPinChassisBtn", errs[0])

    def test_swift_watch_ble_wire_layout_check(self):
        import importlib.util
        import tempfile

        spec_mod = importlib.util.spec_from_file_location("sync_ballboy_spec", SYNC_SCRIPT)
        mod = importlib.util.module_from_spec(spec_mod)
        spec_mod.loader.exec_module(mod)

        spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
        self.assertEqual(mod.check_swift_parity(spec), [])

        # Mutate WatchBleFallback copy to 5-byte LAUNCH_CMD and swapped status_flags (data[3])
        with tempfile.TemporaryDirectory() as td:
            bad_watch = pathlib.Path(td) / "WatchBleFallback.swift"
            orig_watch = mod.SWIFT_WATCH_BLE.read_text(encoding="utf-8")
            mutated = orig_watch.replace(
                "return Data([b0, feedSeq, modeFlags, chk])",
                "return Data([lo, hi, feedSeq, modeFlags, chk])",
            ).replace("let flags = data[4]", "let flags = data[3]")
            bad_watch.write_text(mutated, encoding="utf-8")
            errs = mod.check_swift_parity(spec, watch_path=bad_watch)
            self.assertTrue(any("Data([b0, feedSeq, modeFlags, chk])" in e for e in errs))
            self.assertTrue(any("let flags = data[4]" in e for e in errs))


if __name__ == "__main__":
    unittest.main()
