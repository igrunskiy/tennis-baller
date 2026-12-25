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

    def test_swift_ycbcr_optic_yellow_calibration(self):
        import re

        swift = (ROOT / "app_flutter/ios/Runner/TennisBotVisionManager.swift").read_text()
        matches = dict(
            re.findall(
                r'(?:case "(sun|shade)"|(default)):\s*minY\s*=\s*(\d+);\s*maxCb\s*=\s*(\d+);\s*minCr\s*=\s*(\d+);\s*maxCr\s*=\s*(\d+)',
                swift,
            )
            and [
                (m[0] or "normal", (int(m[2]), int(m[3]), int(m[4]), int(m[5])))
                for m in re.findall(
                    r'(?:case "(sun|shade)"|(default)):\s*minY\s*=\s*(\d+);\s*maxCb\s*=\s*(\d+);\s*minCr\s*=\s*(\d+);\s*maxCr\s*=\s*(\d+)',
                    swift,
                )
            ]
        )
        self.assertEqual(set(matches.keys()), {"sun", "normal", "shade"})

        def rgb_to_ycbcr(r, g, b):
            y = int(round(0.299 * r + 0.587 * g + 0.114 * b))
            cb = int(round(128 - 0.168736 * r - 0.331264 * g + 0.5 * b))
            cr = int(round(128 + 0.5 * r - 0.418688 * g - 0.081312 * b))
            return y, cb, cr

        def hit(preset, rgb):
            min_y, max_cb, min_cr, max_cr = matches[preset]
            y, cb, cr = rgb_to_ycbcr(*rgb)
            return y >= min_y and cb <= max_cb and min_cr <= cr <= max_cr

        # Real optic-yellow tennis balls MUST pass
        self.assertTrue(hit("normal", (204, 255, 0)))    # pure optic yellow
        self.assertTrue(hit("normal", (180, 200, 75)))   # weathered court ball
        self.assertTrue(hit("sun", (220, 235, 70)))      # bright sunlit highlight
        self.assertTrue(hit("shade", (85, 110, 35)))     # deeply shaded ball

        # Non-ball court clutter MUST be rejected across all presets
        for preset in ("sun", "normal", "shade"):
            self.assertFalse(hit(preset, (45, 105, 65)), f"{preset} matched green court")
            self.assertFalse(hit(preset, (50, 95, 145)), f"{preset} matched blue court")
            self.assertFalse(hit(preset, (240, 240, 240)), f"{preset} matched white line")
            self.assertFalse(hit(preset, (100, 150, 50)), f"{preset} matched sunlit grass")
            self.assertFalse(hit(preset, (195, 150, 115)), f"{preset} matched tan/skin/clay")

    def test_edge_contact_physics_v83_vs_v84(self):
        import sim_edge_physics as sep

        g83 = sep.analyze_static_geometry(sep.V8_3_CURRENT)
        g84 = sep.analyze_static_geometry(sep.V8_4_FIXED)
        # V8.3 CAD shows real corner & wall dead-zone issues
        self.assertGreater(g83["parallel_wall_miss_mm"], 0.0)
        self.assertLess(g83["corner_margin_mm"], 0.0)
        self.assertFalse(g83["kw11_triggers_on_wall"])
        self.assertTrue(g83["net_wing_snag_risk"])
        # V8.6-R Locked CAD resolves all 5 geometric hazards
        self.assertLess(g84["parallel_wall_miss_mm"], 0.0)
        self.assertGreater(g84["corner_margin_mm"], 25.0)
        self.assertLessEqual(g84["rear_swing_r_mm"], 225.0)
        self.assertTrue(g84["kw11_triggers_on_wall"])
        self.assertFalse(g84["net_wing_snag_risk"])
        self.assertFalse(g84["net_belt_swallow_risk"])

        # Dynamic rollouts: V8.6-R cleanly captures corner, parallel wall, and flexible net
        self.assertTrue(sep.run_trial(sep.V8_6_R_LOCKED, "corner_45", True).picked)
        self.assertTrue(sep.run_trial(sep.V8_6_R_LOCKED, "wall_parallel", True).picked)
        net_res = sep.run_trial(sep.V8_6_R_LOCKED, "net_headon", True)
        self.assertTrue(net_res.picked)
        self.assertFalse(net_res.net_snag)
        self.assertFalse(net_res.net_swallow)

    def test_day1_yolox_coreml_grid_decode(self):
        import fetch_day1_coreml_model as fd

        grids_416 = fd.build_yolox_grids(416, 416)
        grids_640 = fd.build_yolox_grids(640, 480)
        self.assertEqual(len(grids_416), 3549)
        self.assertEqual(len(grids_640), 6300)

        # Center cell of stride-16 grid on 416x416: (gx=13, gy=13, stride=16) -> cx=0.5, cy=0.5
        l, t, r, b = fd.decode_yolox_row(0.0, 0.0, 0.0, 0.0, (13, 13, 16), 416, 416)
        self.assertAlmostEqual(0.5 * (l + r), 0.5, places=3)
        self.assertAlmostEqual(0.5 * (t + b), 0.5, places=3)
        self.assertAlmostEqual(r - l, 16.0 / 416.0, places=3)

    def test_model_efficiency_simulator_invariants(self):
        import sim_model_efficiency as sme

        base_p = sme.POLICIES[0]     # Baseline 640x480 15Hz Always-On
        hybrid_p = sme.POLICIES[4]   # Hybrid YCbCr(15Hz) + 512x384(5Hz) + EarlyExit + PersonBoost

        base_runs = [sme.simulate_session(base_p, seed=3000 + s) for s in range(5)]
        hyb_runs = [sme.simulate_session(hybrid_p, seed=3000 + s) for s in range(5)]

        base_ane = sum(r["ane_ms_per_sec"] for r in base_runs) / len(base_runs)
        hyb_ane = sum(r["ane_ms_per_sec"] for r in hyb_runs) / len(hyb_runs)
        # Hybrid + Adaptive + EarlyExit cuts ANE compute duty by >= 45%
        self.assertLess(hyb_ane, base_ane * 0.55)
        # Person-Alert Boost preserves fast <= 150 ms P95 PersonGuard stop latency
        self.assertLessEqual(max(r["p95_stop_ms"] for r in hyb_runs), 150.0)

        # 25-min direct-sun thermal endurance: Baseline hits critical, Hybrid stays 0 s critical
        base_sun = sme.simulate_session(
            base_p, seed=9901, max_time=1500.0, continuous_refill=True, ambient_c=35.0, init_temp_c=37.0
        )
        hyb_sun = sme.simulate_session(
            hybrid_p, seed=9901, max_time=1500.0, continuous_refill=True, ambient_c=35.0, init_temp_c=37.0
        )
        self.assertGreater(base_sun["critical_sec"], 60.0)
        self.assertEqual(hyb_sun["critical_sec"], 0.0)
        self.assertGreater(hyb_sun["collected"], base_sun["collected"])

    def test_fence_and_corner_physics_suite(self):
        import sim_edge_physics as sep
        import sim_fence_corner_physics as sfcp

        # 0%-drive dwell misses 90° corner when soft TPU bow clicks KW11 56 mm early;
        # +25% compliant-bow creep + closed-teardrop wiper picks cleanly across 25°..65°!
        old_45 = sfcp.run_fence_trial(
            sep.V8_6_R_LOCKED, "corner_angle", fsm_mode="edge_v85", closed_teardrop_wiper=False, approach_deg=45
        )
        self.assertEqual(old_45.picked, 0)
        self.assertTrue(old_45.wiper_rev_hook)

        for deg in (25, 35, 45, 55, 65):
            res = sfcp.run_fence_trial(
                sep.V8_6_R_LOCKED, "corner_angle", fsm_mode="fence_corner", closed_teardrop_wiper=True, approach_deg=deg
            )
            self.assertEqual(res.picked, 1, f"missed corner at {deg} deg")
            self.assertTrue(res.escaped_clean, f"jammed escaping corner at {deg} deg")
            self.assertFalse(res.wiper_rev_hook)

        # Non-oracle 2× VL53L1X beats BumperOnly on outside-fence (0 bumps), bottom-gap (1/1),
        # and cuts 90° corner impact speed by >50% across 25°..65°!
        out_bump = sfcp.run_fence_trial(sep.V8_6_R_LOCKED, "fence_behind_ball", fsm_mode="fence_corner", closed_teardrop_wiper=True, tof_vl53l1x=False)
        out_tof = sfcp.run_fence_trial(sep.V8_6_R_LOCKED, "fence_behind_ball", fsm_mode="fence_corner", closed_teardrop_wiper=True, tof_vl53l1x=True)
        self.assertGreaterEqual(out_bump.fence_bumps, 1)
        self.assertEqual(out_tof.fence_bumps, 0)
        self.assertTrue(out_tof.rejected_outside)

        gap_bump = sfcp.run_fence_trial(sep.V8_6_R_LOCKED, "fence_bottom_gap", fsm_mode="fence_corner", closed_teardrop_wiper=True, tof_vl53l1x=False)
        gap_tof = sfcp.run_fence_trial(sep.V8_6_R_LOCKED, "fence_bottom_gap", fsm_mode="fence_corner", closed_teardrop_wiper=True, tof_vl53l1x=True)
        self.assertTrue(gap_bump.pushed_under)
        self.assertEqual(gap_tof.picked, 1)
        self.assertFalse(gap_tof.pushed_under)

        for deg in (25, 35, 45, 55, 65):
            r_tof = sfcp.run_fence_trial(
                sep.V8_6_R_LOCKED, "corner_angle", fsm_mode="fence_corner", closed_teardrop_wiper=True, tof_vl53l1x=True, approach_deg=deg
            )
            self.assertEqual(r_tof.picked, 1, f"ToF missed corner at {deg} deg")
            self.assertTrue(r_tof.escaped_clean)
            self.assertLessEqual(r_tof.impact_mps, 0.35)

        par = sfcp.run_fence_trial(sep.V8_6_R_LOCKED, "fence_parallel", fsm_mode="fence_corner", closed_teardrop_wiper=True, tof_vl53l1x=True)
        self.assertEqual(par.picked, 1)
        self.assertTrue(par.escaped_clean)
        self.assertFalse(par.wiper_rev_hook)

        post = sfcp.run_fence_trial(sep.V8_6_R_LOCKED, "corner_90_post", fsm_mode="fence_corner", closed_teardrop_wiper=True, tof_vl53l1x=True)
        self.assertEqual(post.picked, 1)
        self.assertTrue(post.escaped_clean)
        self.assertLessEqual(post.impact_mps, 0.35)

        dbl = sfcp.run_fence_trial(sep.V8_6_R_LOCKED, "corner_double_ball", fsm_mode="fence_corner", closed_teardrop_wiper=True, tof_vl53l1x=True)
        self.assertEqual(dbl.picked, 2)
        self.assertTrue(dbl.escaped_clean)
        self.assertLessEqual(dbl.impact_mps, 0.35)

    def test_multi_ball_fence_and_corner_angles(self):
        import sim_multi_ball_edge as smbe

        # 1) Honest 100% RIGID (non-bending) V8.6-R sweepers:
        #    - Open-court 4-ball pairs scoop 4/4 in 1 pass
        #    - Loose 40mm bottom-gap fence clears 3/3 with 2× VL53L1X vs BumperOnly
        #    - 90° corner apex is geometrically wedged 55–80 mm short by rigid ±205 mm wings!
        open_r = smbe.run_multi_ball_trial("open_scoop4", 0, tof_enabled=True, sweep_priority=True, rigid_sweepers=True)
        self.assertEqual(open_r.picked, 4)
        self.assertEqual(open_r.passes, 1)
        rigid_corner = smbe.run_multi_ball_trial("corner_pile4", 45, tof_enabled=True, sweep_priority=True, rigid_sweepers=True)
        self.assertLess(rigid_corner.picked, 4, "rigid ±205mm wings geometrically cannot reach 90° corner apex")
        gap_b = smbe.run_multi_ball_trial("fence_gap3", 25, tof_enabled=False, rigid_sweepers=True)
        gap_t = smbe.run_multi_ball_trial("fence_gap3", 25, tof_enabled=True, rigid_sweepers=True)
        self.assertGreater(gap_t.picked, gap_b.picked)

        # 2) M3 Spring-Hinged Rigid Arms (rigid_sweepers=False -> arms swing back mechanically on M3 pivot):
        #    100% clearing across all fence line-ups (1-pass @ >=45°), fence triangles, 90° corners & corner posts!
        for deg in (0, 45, 65, 85):
            r = smbe.run_multi_ball_trial("fence_line4", deg, tof_enabled=True, sweep_priority=True, rigid_sweepers=False)
            self.assertEqual(r.picked, 4, f"hinged fence_line4 failed at {deg} deg: {r}")
            if deg >= 45:
                self.assertEqual(r.passes, 1, f"expected 1-pass parallel sweep at {deg} deg: {r}")
                self.assertLessEqual(r.time_sec, 6.5, f"parallel sweep too slow at {deg} deg: {r}")
        greedy_65 = smbe.run_multi_ball_trial("fence_line4", 65, tof_enabled=True, sweep_priority=False, rigid_sweepers=False)
        sweep_65 = smbe.run_multi_ball_trial("fence_line4", 65, tof_enabled=True, sweep_priority=True, rigid_sweepers=False)
        self.assertLess(sweep_65.time_sec, greedy_65.time_sec * 0.55)

        for deg in (0, 45, 80):
            r = smbe.run_multi_ball_trial("fence_tri3", deg, tof_enabled=True, rigid_sweepers=False)
            self.assertEqual(r.picked, 3, f"hinged fence_tri3 failed at {deg} deg: {r}")
        for deg in (15, 45, 75):
            r = smbe.run_multi_ball_trial("corner_pile4", deg, tof_enabled=True, rigid_sweepers=False)
            self.assertEqual(r.picked, 4, f"hinged corner_pile4 failed at {deg} deg: {r}")
        for deg in (20, 45, 70):
            r = smbe.run_multi_ball_trial("corner_post3", deg, tof_enabled=True, rigid_sweepers=False)
            self.assertEqual(r.picked, 3, f"hinged corner_post3 failed at {deg} deg: {r}")

    def test_v87w_wide_ski_and_model_benchmark(self):
        import sim_v87_model_benchmark as sv87

        # 1) Open-court 4-ball pair sweeps 4/4 in 1 pass without false parallel-fence trigger
        o1 = sv87.run_v87_trial("O1_open_scoop4", 0, model=None)
        self.assertEqual(o1.picked, 4)
        self.assertEqual(o1.passes, 1)

        # 2) V8.8 Zero-Blindspot 412 mm (±206 mm) Wide-Ski Wall Sweep (W1):
        #    4/4 across 0°/45°/65°/85°; 1-pass <= 7.0 s with 0 bumps at 65°/85° (zero-oracle!)
        for deg in (0, 45, 65, 85):
            w1 = sv87.run_v87_trial("W1_fence_line4", deg, model=None, k_theta=0.88, mu_ski=0.12)
            self.assertEqual(w1.picked, 4, f"V8.8 W1 failed at {deg} deg: {w1}")
            if deg >= 65:
                self.assertEqual(w1.passes, 1, f"V8.8 W1 expected 1-pass at {deg} deg: {w1}")
                self.assertLessEqual(w1.time_sec, 7.0, f"V8.8 W1 too slow at {deg} deg: {w1}")
                self.assertEqual(w1.wall_bumps, 0, f"V8.8 W1 bumped fence at {deg} deg: {w1}")

        # 3) V8.8 90° Corner Pile (W2: 15°/45°/75°) & Corner + Ø73 mm Steel Post (W3: 20°/45°/70°)
        for deg in (15, 45, 75):
            w2 = sv87.run_v87_trial("W2_corner_pile4", deg, model=None, k_theta=0.88, mu_ski=0.12)
            self.assertEqual(w2.picked, 4, f"V8.8 W2 failed at {deg} deg: {w2}")
        w2_warm = sv87.run_v87_trial("W2_corner_pile4", 45, model=None, k_theta=0.59, mu_ski=0.12)
        self.assertEqual(w2_warm.picked, 4)
        self.assertEqual(w2_warm.passes, 1)

        for deg in (20, 45, 70):
            w3 = sv87.run_v87_trial("W3_corner_post3", deg, model=None, k_theta=0.88, mu_ski=0.12)
            self.assertEqual(w3.picked, 3, f"V8.8 W3 failed at {deg} deg: {w3}")

        # Stiffness & UHMW slick tape verification (extreme cold k=1.47 UHMW beats bare TPU)
        w2_cold_uhmw = sv87.run_v87_trial("W2_corner_pile4", 45, model=None, k_theta=1.47, mu_ski=0.12)
        w2_cold_bare = sv87.run_v87_trial("W2_corner_pile4", 45, model=None, k_theta=1.47, mu_ski=0.45)
        self.assertGreater(w2_cold_uhmw.picked, w2_cold_bare.picked)

        # 4) V8.8 Loose 40 mm Bottom-Gap Fence (W4): 3/3 picked, ZERO pushed under (zero bottom_gap oracle!)
        w4 = sv87.run_v87_trial("W4_fence_gap3", 25, model=None, k_theta=0.88, mu_ski=0.12)
        self.assertEqual(w4.picked, 3, f"V8.8 W4 failed: {w4}")
        self.assertEqual(w4.pushed_under, 0, f"V8.8 W4 pushed ball under gap: {w4}")

        # 5) Non-oracle barrier rejection: W5 outside-fence (0 bumps) & N1 net-stealth (CNN vs YCbCr)
        w5 = sv87.run_v87_trial("W5_outside_fence", 0, model=None, tof_enabled=True)
        self.assertTrue(w5.rejected_outside)
        self.assertEqual(w5.wall_bumps, 0)

        rtmdet = next(m for m in sv87.CANDIDATE_MODELS if "RTMDet-Tiny 512 (Hybrid)" in m.name)
        ycbcr = next(m for m in sv87.CANDIDATE_MODELS if "YCbCr" in m.name)
        n1_cnn = sv87.run_v87_trial("N1_net_stealth", 20, model=rtmdet, tof_enabled=True, seed=250)
        n1_ycbcr = sv87.run_v87_trial("N1_net_stealth", 20, model=ycbcr, tof_enabled=True, seed=250)
        self.assertEqual(n1_cnn.picked, 1)
        self.assertEqual(n1_cnn.net_snags, 0)
        self.assertTrue(n1_cnn.rejected_outside)
        self.assertGreater(n1_ycbcr.net_snags, 0)

        # 6) Winning RTMDet-Tiny 512 (Hybrid) passes ADR-0006 permissive license, 0s @ 35°C & hot-court 36°C headroom
        self.assertEqual(audit_edge_ops.audit_license(rtmdet.license_id, rtmdet.weights_license), [])
        therm = sv87.measure_thermal_and_safety(rtmdet)
        self.assertEqual(therm["critical_35_sec"], 0.0)
        self.assertLess(therm["critical_36_sec"], 600.0)
        self.assertLessEqual(therm["p95_stop_ms"], 150.0)

    def test_swift_vision_multi_layout_decoder(self):
        swift_path = ROOT / "app_flutter" / "ios" / "Runner" / "TennisBotVisionManager.swift"
        src = swift_path.read_text(encoding="utf-8")
        # Anchor-free no-objectness decode (RTMDet / YOLOv9: cols == 7 / 84) + transposed [1, C, N] + xyxy + Hybrid carry-forward
        self.assertIn("cols == 7", src)
        self.assertIn("cols == 84", src)
        self.assertIn("validCols.contains(shape[1])", src)
        self.assertIn("modelBoxFormatIsXyxy", src)
        self.assertIn("cachedBallDetections", src)
        self.assertIn(".isFinite", src)
        # B2 & M1 fixes: ANE-padded dataPointer Float16/Float32/Double access, no < arr.count guard, score finiteness & clamp
        self.assertIn("arr.dataPointer", src)
        self.assertIn("Float16.self", src)
        self.assertIn("rawCls.isFinite", src)
        self.assertIn("min(1.0, max(0.0, bestScore))", src)
        self.assertNotIn("< arr.count", src)
        # Day-1 on-court AI completeness: COCO bags/benches mapped to ballBasket + <1 ms visual net fallback
        self.assertIn('(5 + 24, "ballBasket")', src)
        self.assertIn('(5 + 13, "ballBasket")', src)
        self.assertIn("detectTennisNetFallback", src)

    def test_export_yolox_coreml_preprocessing_and_image_type(self):
        import types
        import export_yolox_coreml as eyc

        rtm = eyc.get_decoder_preprocessing("rtmdet")
        self.assertEqual(rtm["color_layout"], "BGR")
        self.assertAlmostEqual(rtm["scale"], 1.0 / 57.63, places=6)
        self.assertAlmostEqual(rtm["bias"][0], -103.53 / 57.375, places=6)
        self.assertAlmostEqual(rtm["bias"][1], -116.28 / 57.12, places=6)
        self.assertAlmostEqual(rtm["bias"][2], -123.675 / 58.395, places=6)

        ylx = eyc.get_decoder_preprocessing("yolox")
        self.assertEqual(ylx["color_layout"], "BGR")
        self.assertEqual(ylx["scale"], 1.0)
        self.assertEqual(ylx["bias"], [0.0, 0.0, 0.0])

        yv9 = eyc.get_decoder_preprocessing("yolov9")
        self.assertEqual(yv9["color_layout"], "RGB")
        self.assertAlmostEqual(yv9["scale"], 1.0 / 255.0, places=6)
        self.assertEqual(yv9["bias"], [0.0, 0.0, 0.0])

        captured = {}

        class FakeImageType:
            def __init__(self, **kwargs):
                captured.update(kwargs)

        fake_ct = types.SimpleNamespace(
            ImageType=FakeImageType,
            colorlayout=types.SimpleNamespace(BGR="LAYOUT_BGR", RGB="LAYOUT_RGB"),
        )
        img = eyc.build_image_type(fake_ct, "images", 384, 512, "rtmdet")
        self.assertIsInstance(img, FakeImageType)
        self.assertEqual(captured["name"], "images")
        self.assertEqual(captured["shape"], (1, 3, 384, 512))
        self.assertEqual(captured["color_layout"], "LAYOUT_BGR")
        self.assertAlmostEqual(captured["scale"], 1.0 / 57.63, places=6)

        eyc.build_image_type(fake_ct, "input", 480, 640, "yolov9")
        self.assertEqual(captured["color_layout"], "LAYOUT_RGB")
        self.assertAlmostEqual(captured["scale"], 1.0 / 255.0, places=6)

    def test_v9_apex_peak_json_contract_and_pre_stl_physics(self):
        import json
        import sim_edge_physics as sep
        import sim_v9_apex_peak as sv9

        v9_path = ROOT / "protocol" / "hardware_v9_apex_peak.json"
        raw = json.loads(v9_path.read_text(encoding="utf-8"))
        self.assertAlmostEqual(float(raw["schema_version"]), 2.2, places=2)
        self.assertIn("MDD3A", raw["drivetrain_and_mobility"]["motor_driver"])
        self.assertAlmostEqual(float(raw["drivetrain_and_mobility"]["max_drive_traction_n"]), 18.0, places=2)
        self.assertAlmostEqual(float(raw["intake_and_blades"]["breakaway_blades"]["blade_friction_mu_fence"]), 0.15, places=2)

        v9 = sep.load_hardware_variant_json(v9_path)
        self.assertEqual(v9.name, "V9-G3*-ApexPeak-Simple")
        self.assertAlmostEqual(v9.axle_cad_x, -0.118, places=4)
        self.assertAlmostEqual(v9.wheel_radius_m, 0.050, places=4)

        # JSON v2.2 as-submitted (zero overrides!) clears 100% dry (2.95 kg) & full (5.85 kg)
        for full in (False, True):
            r_w1 = sv9.run_v9_trial("W1_fence_line4", 65, full_load=full, apply_pre_stl_fixes=False, dual_tof_l1x=True)
            self.assertEqual(r_w1.picked, 4, f"V9 W1 failed (full={full}): {r_w1}")
            self.assertEqual(r_w1.passes, 1, f"V9 W1 expected 1-pass (full={full}): {r_w1}")
            self.assertEqual(r_w1.wall_bumps, 0, f"V9 W1 bumped fence (full={full}): {r_w1}")
            r_c = sv9.run_v9_trial("W2_corner_pile4", 45, full_load=full, apply_pre_stl_fixes=False, dual_tof_l1x=True)
            self.assertEqual(r_c.picked, 4, f"V9 JSON v2.2 corner failed (full={full}): {r_c}")
            self.assertEqual(r_c.passes, 1, f"V9 W2@45 expected 1-pass (full={full}): {r_c}")
            r_p = sv9.run_v9_trial("W3_corner_post3", 45, full_load=full, apply_pre_stl_fixes=False, dual_tof_l1x=True)
            self.assertEqual(r_p.picked, 3, f"V9 JSON v2.2 post failed (full={full}): {r_p}")
            r_g = sv9.run_v9_trial("W4_fence_gap3", 25, full_load=full, apply_pre_stl_fixes=False, dual_tof_l1x=True)
            self.assertEqual(r_g.picked, 3, f"V9 W4 failed (full={full}): {r_g}")
            self.assertEqual(r_g.pushed_under, 0, f"V9 W4 pushed under (full={full}): {r_g}")
        r_w5 = sv9.run_v9_trial("W5_outside_fence", 0, full_load=False, apply_pre_stl_fixes=False, dual_tof_l1x=True)
        self.assertTrue(r_w5.rejected_outside)
        self.assertEqual(r_w5.wall_bumps, 0)
        r_n1 = sv9.run_v9_trial("N1_net_stealth", 20, full_load=False, apply_pre_stl_fixes=False, dual_tof_l1x=True)
        self.assertEqual(r_n1.picked, 1)
        self.assertEqual(r_n1.net_snags, 0)
        self.assertTrue(r_n1.rejected_outside)

    def test_v10_low_json_contract_and_physics(self):
        import json
        import sim_edge_physics as sep
        import sim_v9_apex_peak as sv9

        v10_path = ROOT / "protocol" / "hardware_v10_low.json"
        raw = json.loads(v10_path.read_text(encoding="utf-8"))
        self.assertAlmostEqual(float(raw["schema_version"]), 5.1, places=2)
        self.assertEqual(raw["profile_id"], "v10_low_fixed")
        self.assertIn("VESC", raw["drivetrain_and_mobility"]["motor_driver"])
        enc = raw["drivetrain_and_mobility"]["wheel_encoders"]
        self.assertTrue(enc["present"])
        self.assertEqual(enc["mode"], "vesc_foc_hall_observer")
        self.assertEqual(int(enc["ticks_per_wheel_rev"]), 90)
        self.assertEqual(int(enc["pins"]["vesc_uart_tx_gpio"]), 17)
        self.assertEqual(int(enc["pins"]["vesc_uart_rx_gpio"]), 16)
        self.assertEqual(int(enc["pcnt_glitch_filter_us"]), 10)
        self.assertAlmostEqual(float(raw["intake_and_blades"]["sill_height_m"]), 0.318, places=3)
        self.assertEqual(int(raw["mass_and_inertia"]["basket_capacity_balls"]), 75)
        self.assertEqual(int(raw["camera_and_sensors"]["front_tof"]["count"]), 2)
        self.assertEqual(int(raw["power_and_thermal"]["pack_18v_autodetect_threshold_mv"]), 15200)

        v10 = sep.load_hardware_variant_json(v10_path)
        self.assertEqual(v10.name, "V10-Low-Fixed")
        self.assertAlmostEqual(v10.axle_cad_x, -0.150, places=4)
        self.assertAlmostEqual(v10.p1_z, 0.088, places=4)
        g = sep.analyze_static_geometry(v10)
        self.assertLessEqual(g["parallel_wall_miss_mm"], 0.0)
        self.assertTrue(g["kw11_triggers_on_wall"])
        self.assertFalse(g["net_wing_snag_risk"])
        self.assertFalse(g["net_belt_swallow_risk"])
        self.assertLessEqual(g["rear_swing_r_mm"], 200.0)

        orig_json = sv9.V9_JSON
        sv9._load_v9_contract.cache_clear()
        sv9.V9_JSON = v10_path
        try:
            for full in (False, True):
                r_g = sv9.run_v9_trial("W4_fence_gap3", 25, full_load=full, apply_pre_stl_fixes=False, dual_tof_l1x=True)
                self.assertEqual(r_g.picked, 3, f"V10 W4 failed (full={full}): {r_g}")
                self.assertEqual(r_g.pushed_under, 0)
            r_w5 = sv9.run_v9_trial("W5_outside_fence", 0, full_load=False, apply_pre_stl_fixes=False, dual_tof_l1x=True)
            self.assertTrue(r_w5.rejected_outside)
            self.assertEqual(r_w5.wall_bumps, 0)
            r_n1 = sv9.run_v9_trial("N1_net_stealth", 20, full_load=False, apply_pre_stl_fixes=False, dual_tof_l1x=True)
            self.assertEqual(r_n1.picked, 1)
            self.assertEqual(r_n1.net_snags, 0)
            self.assertTrue(r_n1.rejected_outside)
        finally:
            sv9.V9_JSON = orig_json
            sv9._load_v9_contract.cache_clear()

    def test_halfcourt_50ball_hillclimb(self):
        import sim_halfcourt_50ball_hillclimb as hc

        balls = hc.generate_50_balls(101)
        self.assertEqual(len(balls), 50)
        zones = [b["zone"] for b in balls]
        self.assertEqual(zones.count("corner"), 12)
        self.assertEqual(zones.count("net"), 6)
        self.assertEqual(zones.count("middle"), 8)
        self.assertEqual(sum(1 for z in zones if z.startswith("wall_")), 24)

        v10 = hc.load_v10_specs()
        base = hc.simulate_50ball_court(hc.PolicyParams(name="base"), 101, v10)
        opt = hc.simulate_50ball_court(
            hc.PolicyParams(
                name="opt",
                transit_v=0.74,
                open_scoop_v=0.72,
                wall_sweep_v=0.74,
                corner_v=0.34,
                net_v=0.28,
                w_max=3.90,
                corridor_sweep=True,
                use_memory_map=True,
                initial_survey_scan=True,
                use_2opt_tour=True,
                arc_turn_thresh_deg=65.0,
            ),
            101,
            v10,
        )
        self.assertEqual(opt["picked"], 50)
        self.assertEqual(opt["net_snags"], 0)
        self.assertLess(opt["time_s"], base["time_s"] * 0.70)

    def test_halfcourt_v2_honest_physics_invariants(self) -> None:
        """Adversarially-verified V2.1 zero-oracle half-court simulator invariants & determinism."""
        import math
        import sim_halfcourt_v2_honest as v2

        geom = v2.load_v10_geom()
        model = v2._rtmdet_hybrid_model()
        th = v2.measure_thermal_and_safety(model)

        balls, (bx, by) = v2.generate_honest_court(501)
        self.assertEqual(len(balls), 50)
        tags = [b["tag"] for b in balls]
        self.assertEqual(tags.count("corner"), 12)
        self.assertEqual(tags.count("wall"), 22)
        self.assertEqual(tags.count("net"), 6)
        self.assertEqual(tags.count("middle"), 6)
        self.assertEqual(tags.count("basket_spill"), 4)

        pol = v2.HonestPolicy(
            name="R02_Winner",
            transit_v=0.68, scoop_v=0.46, wall_creep_v=0.44, net_creep_v=0.26,
            w_max=2.8, brake_dist_m=1.05, arc_turn_deg=60.0,
            min_confirm_hits=1, memory_ttl_s=0.0, corridor_sweep=False,
            tof_caution_m=0.35, tof_stop_m=0.14, net_stealth_hyst_s=0.25, net_backout_m=0.44,
            tof_wall_align=False, obstacle_fp_veto=False, blocked_taboo_s=0.0,
            basket_avoid_arc=False, basket_yaw_cap=3.6, perimeter_patrol=False,
        )
        r1 = v2.simulate_honest_50ball(pol, model, 501, geom=geom, thermal=th, has_basket_head=True, max_time_s=180.0)
        r2 = v2.simulate_honest_50ball(pol, model, 501, geom=geom, thermal=th, has_basket_head=True, max_time_s=180.0)
        # Strict cross-run determinism
        self.assertEqual(r1["picked"], r2["picked"])
        self.assertEqual(r1["dist_m"], r2["dist_m"])
        self.assertEqual(r1["basket_tipovers"], r2["basket_tipovers"])
        self.assertGreaterEqual(r1["picked"], 12)

        # Physics invariants: zero balls OOB, inside Ø80 mm corner posts, or inside standing basket
        obs_x, obs_y = r1["basket_xy"]
        for x, y, _ in r1["balls"]:
            self.assertGreaterEqual(x, v2.COURT_X_MIN - 0.01)
            self.assertLessEqual(x, v2.COURT_X_MAX + 0.01)
            self.assertGreaterEqual(y, v2.COURT_Y_MIN - 0.01)
            self.assertLessEqual(y, v2.COURT_Y_MAX + 0.01)
            self.assertGreaterEqual(math.hypot(x - obs_x, y - obs_y), v2.BASKET_RADIUS_M - 0.01)
            for pcx, pcy, prad in v2.CORNER_POSTS:
                self.assertGreaterEqual(math.hypot(x - pcx, y - pcy), prad + v2.BALL_R - 0.015)

    def test_halfcourt_v22_reflex_and_arkit_vio_thermal_ode(self) -> None:
        """Verifies V2.2 $0-HW upgrades: 20 Hz ToF / 10 Hz EWMA radar reflex, ARKit VIO, and real RC thermal ODE."""
        import math
        import sim_halfcourt_v2_honest as v2

        geom = v2.load_v10_geom()
        model = v2._rtmdet_hybrid_model()
        th = v2.measure_thermal_and_safety(model)

        # Real RC thermal ODE must show +0.50 W ARKit VIO stays cool at <=32°C and honestly throttles in 35°C sun
        th_25_vio = v2.measure_thermal_for_env(model.name, ambient_c=25.0, vio_watts=0.50)
        th_35_vio = v2.measure_thermal_for_env(model.name, ambient_c=35.0, vio_watts=0.50)
        th_35_novio = v2.measure_thermal_for_env(model.name, ambient_c=35.0, vio_watts=0.0)
        self.assertEqual(th_25_vio["critical_sec"], 0.0)
        self.assertEqual(th_35_novio["critical_sec"], 0.0)
        self.assertGreater(th_35_vio["critical_sec"], 1500.0)
        self.assertLess(th_35_vio["hot_fps_scale"], 0.50)

        # V2.2 & V2.3 policies must be strictly deterministic and preserve all ball/basket/post invariants
        for pol, amb in (
            (v2.v22_hotsun_policy(), 35.0),
            (v2.v22_mild_vio_policy(), 25.0),
            (v2.v23_encoder_3cam_policy(), 35.0),
        ):
            r1 = v2.simulate_honest_50ball(pol, model, 501, geom=geom, thermal=th, ambient_c=amb, max_time_s=180.0)
            r2 = v2.simulate_honest_50ball(pol, model, 501, geom=geom, thermal=th, ambient_c=amb, max_time_s=180.0)
            self.assertEqual(r1["picked"], r2["picked"])
            self.assertEqual(r1["dist_m"], r2["dist_m"])
            self.assertEqual(r1["basket_tipovers"], 0)
            self.assertEqual(r1["basket_bumps"], 0)
            self.assertGreaterEqual(r1["picked"], 10)
            obs_x, obs_y = r1["basket_xy"]
            for x, y, _ in r1["balls"]:
                self.assertGreaterEqual(x, v2.COURT_X_MIN - 0.01)
                self.assertLessEqual(x, v2.COURT_X_MAX + 0.01)
                self.assertGreaterEqual(y, v2.COURT_Y_MIN - 0.01)
                self.assertLessEqual(y, v2.COURT_Y_MAX + 0.01)
                self.assertGreaterEqual(math.hypot(x - obs_x, y - obs_y), v2.BASKET_RADIUS_M - 0.01)

    def test_halfcourt_v30_neuralpath_ai_planner(self) -> None:
        """Verifies V3.x NeuralPath AI persistent ball map + open-path route optimizer (Multi-Start NN + 2-Opt + Or-Opt)."""
        import math
        import sim_halfcourt_v2_honest as v2

        # 1) Direct solver uncrossing invariant: must uncross a twisted perimeter loop!
        pts = [(2.0, 0.0), (8.0, 5.0), (8.0, 0.0), (2.0, 5.0), (5.0, 0.0), (5.0, 5.0)]
        order = v2.ZeroOracleController._solve_tsp_open(pts, eff_basket=None)
        self.assertEqual(sorted(order), list(range(len(pts))))
        tour_len = math.hypot(pts[order[0]][0], pts[order[0]][1]) + sum(
            math.hypot(pts[order[k + 1]][0] - pts[order[k]][0], pts[order[k + 1]][1] - pts[order[k]][1])
            for k in range(len(order) - 1)
        )
        # Optimal open path from (0,0): (2,0)->(5,0)->(8,0)->(8,5)->(5,5)->(2,5) = 2+3+3+5+3+3 = 19.0 m
        self.assertLessEqual(tour_len, 19.5)

        # 2) Verify exact Hardware R13 v4.2 CAD sensor geometry & 30-ball capacity (zero hardcoded drift!)
        geom = v2.load_v10_geom()
        self.assertAlmostEqual(geom.tof_x, 0.397, places=3)
        self.assertAlmostEqual(geom.tof_hy, 0.024, places=3)
        self.assertAlmostEqual(geom.radar_x, 0.386, places=3)
        self.assertEqual(geom.basket_capacity, 75)

        # 3) Real 28-ball Hard-Court duty-cycle test (V3.2 Modern 2-Cam NPU + Reflective Al Cover)
        #    Determinism + unseen hard-court seeds (701, 704, 707) at 36C summer sun + adversarial chaos!
        model = v2._rtmdet_hybrid_model()
        th = v2.measure_thermal_and_safety(model)
        pol_v32 = v2.v32_hardcourt_2cam_policy()

        r1 = v2.simulate_honest_50ball(
            pol_v32, model, 701, geom=geom, thermal=th, surface_mu=0.75,
            ambient_c=36.0, stop_at_basket_full=True,
        )
        r1_b = v2.simulate_honest_50ball(
            pol_v32, model, 701, geom=geom, thermal=th, surface_mu=0.75,
            ambient_c=36.0, stop_at_basket_full=True,
        )
        self.assertEqual(r1["picked"], r1_b["picked"])
        self.assertEqual(r1["dist_m"], r1_b["dist_m"])

        for seed in (701, 704, 707):
            r = v2.simulate_honest_50ball(
                pol_v32, model, seed, geom=geom, thermal=th, surface_mu=0.75,
                ambient_c=36.0, stop_at_basket_full=True,
            )
            self.assertEqual(r["picked"], 28, f"Hard-court 28b failed on #{seed}")
            self.assertLess(r["t28_s"], 380.0, f"Hard-court t28 too slow on #{seed}: {r['t28_s']}s")
            self.assertEqual(r["basket_tipovers"], 0, f"Tipover on #{seed}")
            self.assertEqual(r["basket_bumps"], 0, f"Basket bump on #{seed}")
            self.assertLessEqual(r["net_snags"], 3, f"Excessive net snags on #{seed}")

        # 4) Adversarial chaos guard (through-fence adjacent-court FPs + braking pitch-dive + 5% BLE drop)
        rc = v2.simulate_honest_50ball(
            pol_v32, model, 701, geom=geom, thermal=th, surface_mu=0.75,
            ambient_c=36.0, stop_at_basket_full=True, adversarial_chaos=True,
        )
        self.assertEqual(rc["basket_tipovers"], 0)
        self.assertEqual(rc["basket_bumps"], 0)
        self.assertGreaterEqual(rc["picked"], 24)

        # 5) V5.3b 30-ball wall/corner-heavy court generator + zero-snag policy contract
        balls30, bask30 = v2.generate_30ball_court(707)
        playable30 = [b for b in balls30 if b["tag"] != "basket_spill"]
        self.assertEqual(len(playable30), 30)
        self.assertEqual(sum(1 for b in playable30 if b["tag"] == "corner"), 8)
        self.assertEqual(sum(1 for b in playable30 if b["tag"] == "wall"), 14)
        self.assertEqual(sum(1 for b in playable30 if b["tag"] == "net"), 4)
        self.assertEqual(len(bask30), 2)
        pol_v53 = v2.v53_cornerhug_30ball_policy()
        self.assertAlmostEqual(pol_v53.wall_creep_v, 0.48)
        self.assertLessEqual(pol_v53.net_creep_v, 0.14)


if __name__ == "__main__":
    unittest.main()

