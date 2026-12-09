import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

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


if __name__ == "__main__":
    unittest.main()
