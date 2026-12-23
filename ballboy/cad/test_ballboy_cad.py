#!/usr/bin/env python3
"""TDD tests for OP-COURT POCKET OpenSCAD CAD and mm-grade geometry verifier."""

import pathlib
import subprocess
import sys
import unittest

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
SCAD_PATH = REPO_ROOT / "ballboy" / "cad" / "ballboy_pocket_3ball.scad"
VERIFY_SCRIPT = REPO_ROOT / "ballboy" / "cad" / "verify_ballboy_cad.py"
README_PATH = REPO_ROOT / "ballboy" / "cad" / "README_PRINTING.md"


class TestBallBoyCad(unittest.TestCase):
    def test_cad_files_exist_and_verify_passes(self):
        self.assertTrue(SCAD_PATH.exists(), f"Missing {SCAD_PATH}")
        self.assertTrue(VERIFY_SCRIPT.exists(), f"Missing {VERIFY_SCRIPT}")
        self.assertTrue(README_PATH.exists(), f"Missing {README_PATH}")
        res = subprocess.run(
            [sys.executable, str(VERIFY_SCRIPT)],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
        )
        self.assertEqual(res.returncode, 0, f"CAD verifier failed:\n{res.stdout}\n{res.stderr}")
        self.assertIn("ALL 25 OP-COURT POCKET REV 5 FINAL STL-VERIFIED INVARIANTS PASSED", res.stdout)


if __name__ == "__main__":
    unittest.main()
