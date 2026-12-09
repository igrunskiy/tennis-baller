import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import analyze_flight_log  # noqa: E402
import audit_edge_ops  # noqa: E402
import e1_e3_offline_eval  # noqa: E402
import sync_spec  # noqa: E402


class TestTools(unittest.TestCase):
    def test_canonical_spec_is_in_sync_across_all_5_targets(self):
        spec = json.loads((ROOT / "protocol" / "tennisbot_spec.json").read_text())
        self.assertEqual(sync_spec.check_sync(spec), [])

    def test_license_and_ane_op_auditor(self):
        self.assertEqual(audit_edge_ops.audit_license("Apache-2.0", "MIT"), [])
        self.assertTrue(len(audit_edge_ops.audit_license("AGPL-3.0", "Apache-2.0")) > 0)
        self.assertTrue(len(audit_edge_ops.audit_license("Apache-2.0", "CC-BY-NC-4.0")) > 0)
        self.assertEqual(audit_edge_ops.audit_ops({"Conv", "Relu", "MaxPool", "Concat"}), [])
        self.assertTrue(len(audit_edge_ops.audit_ops({"Conv", "GridSample"})) > 0)

    def test_pixel_budget_and_horizon_strip_slicing(self):
        self.assertGreater(e1_e3_offline_eval.ball_px(5.0, 106.0, 1920), 9.0)
        self.assertLess(e1_e3_offline_eval.ball_px(5.0, 106.0, 640), 4.0)
        h21 = e1_e3_offline_eval.horizon_y(21.0, 86.0)
        self.assertTrue(0.27 < h21 < 0.33)

        from PIL import Image

        with tempfile.TemporaryDirectory() as td:
            img_path = Path(td) / "court.jpg"
            Image.new("RGB", (1920, 1440), (30, 90, 60)).save(img_path)
            tiles = e1_e3_offline_eval.export_horizon_tiles(img_path, Path(td) / "tiles")
            self.assertEqual(len(tiles), 3)
            for t in tiles:
                with Image.open(t) as im:
                    self.assertEqual(im.size, (640, 192))

    def test_flight_log_and_sun_soak_analyzers(self):
        flight_rows = [
            {"t": 1000, "s": "scan", "f": "none", "l": 35, "r": -35, "i": 0, "cf": 4, "vb": 11800, "bc": 0},
            {"t": 1067, "s": "chase", "f": "none", "l": 60, "r": 60, "i": 100, "cf": 4, "vb": 11650, "bc": 1},
            {"t": 1134, "s": "fault", "f": "visionStale", "l": 0, "r": 0, "i": 0, "cf": 4, "vb": 11700, "bc": 1},
        ]
        fs = analyze_flight_log.summarize_flight_log(flight_rows)
        self.assertEqual(fs["entries"], 3)
        self.assertEqual(fs["balls_gained"], 1)
        self.assertEqual(fs["vbat_min_mv"], 11650)
        self.assertEqual(fs["faults"]["visionStale"], 1)

        soak_rows = [
            {"t": 0, "thermal": 0, "batt": 95, "pitch": 21.0},
            {"t": 2700000, "thermal": 1, "batt": 70, "pitch": 21.1},
        ]
        ss = analyze_flight_log.summarize_sun_soak(soak_rows)
        self.assertTrue(ss["pass_e5"])
        self.assertEqual(ss["max_thermal"], "fair")
        self.assertEqual(ss["battery_drop_pct"], 25)


if __name__ == "__main__":
    unittest.main()
