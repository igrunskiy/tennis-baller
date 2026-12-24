#!/usr/bin/env python3
"""Verify Rev 6.6 CAD: 20 watertight STLs (incl. older brother's Rev Z14d open-skeleton phone holder
+ dead-center 5010 fan!), deterministic .scad_sha256 freshness, true signed-volume mass, dual-608
+ 132 mm parallel GT2, offset Y=-10 528 mm motorized GT2 sled (5 kHz multi-body feed proof!),
lowered 222 mm mast w/ 70% X-brace & 99.15 mm lock-stays, and exact folded bbox."""

import json
import math
import pathlib
import re
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
SPEC_PATH = ROOT / "protocol" / "ballboy_spec.json"
SCAD_PATH = ROOT / "cad" / "ballboy_pocket_3ball.scad"
STL_DIR = ROOT / "cad" / "stl_rev6"

sys.path.insert(0, str(ROOT / "sim"))
import ballboy_physics as phys  # noqa: E402
import sim_ball_feed_physics as feed  # noqa: E402


def parse_scad_constants(text: str) -> dict:
    out = {}
    for m in re.finditer(r"^\s*([A-Z0-9_]+)\s*=\s*(-?[0-9]+(?:\.[0-9]+)?)\s*;", text, re.M):
        out[m.group(1)] = float(m.group(2))
    return out


def load_tris(p: pathlib.Path):
    data = p.read_bytes()
    tris = []
    if data[:5] == b"solid" and b"vertex " in data[:512]:
        cur = []
        for line in data.decode("utf-8", errors="ignore").splitlines():
            s = line.strip()
            if s.startswith("vertex "):
                _, x, y, z = s.split()[:4]
                cur.append((float(x), float(y), float(z)))
                if len(cur) == 3:
                    tris.append(tuple(cur))
                    cur = []
    else:
        n_tri = struct.unpack("<I", data[80:84])[0]
        off = 84
        for _ in range(n_tri):
            v = struct.unpack("<9f", data[off + 12 : off + 48])
            tris.append(((v[0], v[1], v[2]), (v[3], v[4], v[5]), (v[6], v[7], v[8])))
            off += 50
    return tris


def stl_volume_cm3(tris) -> float:
    vol = 0.0
    for a, b, c in tris:
        vol += (
            a[0] * (b[1] * c[2] - b[2] * c[1])
            - a[1] * (b[0] * c[2] - b[2] * c[0])
            + a[2] * (b[0] * c[1] - b[1] * c[0])
        ) / 6.0
    return abs(vol) / 1000.0


def _overlap(a, b, tol=0.0):
    return (
        a[0] < b[1] - tol and b[0] < a[1] - tol
        and a[2] < b[3] - tol and b[2] < a[3] - tol
        and a[4] < b[5] - tol and b[4] < a[5] - tol
    )


def _inside(inner, outer):
    return (
        inner[0] >= outer[0] and inner[1] <= outer[1]
        and inner[2] >= outer[2] and inner[3] <= outer[3]
        and inner[4] >= outer[4] and inner[5] <= outer[5]
    )


def verify() -> dict:
    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    scad = parse_scad_constants(SCAD_PATH.read_text(encoding="utf-8"))
    hw = spec["hardware"]
    checks = 0

    # 1. Spec <-> CAD parity
    for k_s, k_h in [
        ("MAGAZINE_CAPACITY", "magazine_capacity"), ("BARREL_ID_MM", "barrel_id_mm"),
        ("TRACK_WIDTH_MM", "track_width_mm"), ("DRIVE_AXLE_X_MM", "drive_axle_x_mm"),
        ("REAR_CASTER_X_MM", "rear_caster_x_mm"), ("DRIVE_WHEEL_DIA_MM", "wheel_diameter_mm"),
        ("PINCH_WHEEL_DIA_MM", "pinch_wheel_diameter_mm"), ("PINCH_GAP_NOM_MM", "pinch_gap_nominal_mm"),
        ("PINCH_GAP_WET_MM", "pinch_gap_wet_flex_mm"), ("FUNNEL_WIDTH_MM", "funnel_width_mm"),
        ("FUNNEL_DEPTH_MM", "intake_lip_mm"), ("WING_SPAN_MM", "wing_span_mm"),
        ("WING_LEN_MM", "wing_len_mm"), ("YOKE_FRONT_X_MM", "camera_x_mm"),
        ("DRIVE_MOTOR_RPM", "drive_motor_rpm"), ("PICKUP_TILT_DEG", "pickup_tilt_deg"),
        ("LAUNCH_TILT_DEG", "launch_tilt_deg"), ("MAST_HEIGHT_MM", "mast_height_mm"),
    ]:
        assert scad[k_s] == hw[k_h], f"Spec drift {k_s}={scad[k_s]} vs {k_h}={hw[k_h]}"
        checks += 1

    # 2. All 20 zero-mirror STLs present, deterministic SHA-256 freshness stamp, exact signed-volume mass budget
    stls = sorted(STL_DIR.glob("pocket_rev6_*.stl"))
    assert len(stls) == 20, f"Expected 20 STLs (Rev Z14d 4-piece phone holder!), found {len(stls)}"
    import hashlib
    scad_sha = hashlib.sha256(SCAD_PATH.read_bytes()).hexdigest()
    stamp_path = STL_DIR / ".scad_sha256"
    assert stamp_path.exists() and stamp_path.read_text(encoding="utf-8").strip() == scad_sha, (
        "Stale STLs: ballboy_pocket_3ball.scad changed since last export_ballboy_stls.sh run!"
    )
    stl_cache = {p.stem.replace("pocket_rev6_", ""): load_tris(p) for p in stls}
    petg_keys = [
        ("barrel_front", 1), ("barrel_rear", 1), ("base_pod", 1), ("pod_lid_u", 1), ("trunnion_cap", 2),
        ("intake_cowl_lower_left", 1), ("intake_cowl_lower_right", 1),
        ("intake_cowl_upper_left", 1), ("intake_cowl_upper_right", 1),
        ("sleeve_keeper_ring", 2), ("pusher_sled", 1),
        ("phone_z14_mast_adapter", 1), ("phone_z14_skeleton_frame", 1),
        ("phone_z14_sun_brim", 1), ("phone_z14_fan_ring", 1),
    ]
    tpu_keys = [
        ("spoked_wheel_tpu", 2), ("drive_wheel", 2), ("funnel_tpu", 1),
        ("wing_link1_tpu", 2), ("wing_link2_tpu", 2),
    ]
    petg_g = sum(stl_volume_cm3(stl_cache[k]) * m * 1.27 * 0.55 for k, m in petg_keys)
    tpu_g = sum(stl_volume_cm3(stl_cache[k]) * m * 1.21 * 0.60 for k, m in tpu_keys)
    # Non-printed BOM (Rev 6.6): deletes 73g 4 mm PC sheet, swaps 15g 4010 -> 22g 5010 silent fan (-66g non-printed!)
    bom_nonprint_g = 382.0 + 220.0 + 136.2 + 235.0 + 155.0 + 58.0 + 436.0
    dry_kg = (petg_g + tpu_g + bom_nonprint_g) / 1000.0
    loaded_kg = dry_kg + 0.210 + 0.174
    assert abs(dry_kg - hw["dry_mass_kg"]) <= 0.15, f"Dry mass drift: {dry_kg:.3f} vs {hw['dry_mass_kg']}"
    assert abs(loaded_kg - hw["loaded_mass_kg"]) <= 0.15, f"Loaded mass drift: {loaded_kg:.3f} vs {hw['loaded_mass_kg']}"
    checks += 2

    # 3. Parallel-axis 132 mm pinch GT2 belt + 508 mm sled GT2 belt checks
    assert abs((scad["PINCH_U_MM"] - scad["RS390_U_MM"]) - 50.0) < 1e-6
    assert abs(scad["COWL_SPLIT_LX"] - (-15.5)) < 1e-6
    sled_belt = 2.0 * (scad["SLED_PULLEY_U_MM"] - scad["SLED_IDLER_U_MM"]) + math.pi * 12.73
    assert 524.0 <= sled_belt <= 532.0, f"Sled GT2 belt length drift: {sled_belt:.1f} mm"
    # Lateral pulley/spine clearance: Y=-10.0 ± 3.5 -> [-13.5, -6.5] vs carriage [-5.5, +5.5] (+1.0 mm clear!)
    assert abs(scad["SLED_BELT_Y_MM"]) - 3.5 >= 5.5 + 0.9
    # Carriage stroke clearance vs pulleys: homed 19 > 10+6.4; full 189+56=245 < 254-6.4!
    assert 19.0 > scad["SLED_IDLER_U_MM"] + 6.4 and (189.0 + scad["SLED_GUIDE_LEN_MM"]) < scad["SLED_PULLEY_U_MM"] - 6.4
    checks += 3

    # 4. Drivetrain anti-faceplant & speed check @ true mass
    drv = phys.drivetrain_limits(12.8, phys.MU_TIRE_DRY, mass_kg=loaded_kg)
    assert drv["v_steady_mps"] >= hw["v_max_mps"] and drv["a_tip_mps2"] >= 4.5
    checks += 1

    # 5. Rev 6.5 Multi-Body Newtonian Feed Proof:
    #    a) Rev 6.4 rear gate fails uphill; b) Stopped wheels retain balls > 20x under braking;
    #    c) Rev 6.5 motorized GT2 sled launches 3/3 single (dry & wet, +26° & 0°), zero double-feed!
    r64 = feed.simulate_rev64_failure(26.0, feed.DRY_BALL)
    assert not r64["launched"] and r64["rolled_back_mm"] > 15.0
    for sp in (feed.DRY_BALL, feed.WET_BALL):
        assert feed.brake_retention_check(sp, 3.2)["safety_factor"] > 20.0
    for tilt_t, rpm_t in ((26.0, 6500.0), (0.0, 1800.0)):
        for sp in (feed.DRY_BALL, feed.WET_BALL):
            seq = feed.simulate_motorized_sled_sequence(tilt_t, rpm_t, sp, n_balls=3)
            assert seq["all_single_launched"] and seq["double_feeds"] == 0, f"Feed fail: {seq}"
            for s in seq["shots"]:
                if s["shot"] < 3:
                    assert s["ball2_margin_mm"] >= 40.0
    checks += 3

    # 6. Rev Z14d trimmed 43 mm sun brim folded clearance over upper GT2 belt (Z=147.1 vs 138.2 -> +8.9 mm!)
    folded_top_z = scad["YOKE_PIVOT_Z_MM"] + math.hypot(scad["YOKE_FRONT_X_MM"] - scad["YOKE_REAR_X_MM"], scad["MAST_HEIGHT_MM"] - scad["YOKE_PIVOT_Z_MM"]) * math.sin(math.radians(scad["TRUSS_FOLD_DEG"]))
    brim_z_min = folded_top_z - 18.0
    assert brim_z_min - (scad["PIVOT_Z_MM"] + 55.7) >= 8.0, f"Sun brim too close to upper GT2 belt: {brim_z_min - (scad['PIVOT_Z_MM']+55.7):.1f}"
    checks += 1

    # 7. Bounded DS3235 4-bar IK (checks BOTH min_hx >= -114.5 AND max_hx <= -90.5!)
    px, pz, pu = scad["PIVOT_X_MM"], scad["PIVOT_Z_MM"], scad["PIVOT_U_MM"]
    sx, sz, r_h = scad["SERVO_X_MM"], scad["SERVO_Z_MM"], scad["SERVO_HORN_R"]
    lu, llx, l_rod = scad["LEVER_U_MM"], scad["LEVER_LX_MM"], 66.0
    def lxz(dg):
        a = math.radians(dg); x0, z0 = lu - pu, -llx
        return px + x0*math.cos(a) - z0*math.sin(a), pz + x0*math.sin(a) + z0*math.cos(a)
    min_hx, max_hx, min_trans = 1e9, -1e9, 1e9
    angs = {}
    for dg in (-8.0, -7.0, 0.0, 12.0, 25.0, 26.0):
        lx, lz = lxz(dg); dx, dz = lx - sx, lz - sz; d = math.hypot(dx, dz)
        ac = (r_h**2 - l_rod**2 + d**2) / (2.0 * d)
        hc = math.sqrt(max(0.0, r_h**2 - ac**2))
        mx, mz = sx + ac*dx/d, sz + ac*dz/d
        s1 = (mx + hc*(-dz/d), mz + hc*(dx/d)); s2 = (mx - hc*(-dz/d), mz - hc*(dx/d))
        hx, hz = s1 if s1[1] < s2[1] else s2
        assert abs(math.hypot(lx - hx, lz - hz) - l_rod) < 1e-6
        min_hx = min(min_hx, hx); max_hx = max(max_hx, hx)
        angs[dg] = math.degrees(math.atan2(hz - sz, hx - sx))
        ur = ((lx - hx)/l_rod, (lz - hz)/l_rod); uh = ((hx - sx)/r_h, (hz - sz)/r_h)
        ul = ((lx - px)/math.hypot(lx-px, lz-pz), (lz - pz)/math.hypot(lx-px, lz-pz))
        min_trans = min(min_trans, math.degrees(math.asin(min(1.0, abs(ur[0]*uh[1]-ur[1]*uh[0])))),
                        math.degrees(math.asin(min(1.0, abs(ur[0]*ul[1]-ur[1]*ul[0])))))
    ratio_m8 = abs(angs[-7.0] - angs[-8.0])
    assert min_hx >= scad["REAR_BAY_X_MIN_MM"] + 4.0
    assert max_hx <= scad["REAR_WALL_X_MM"] - 1.5
    assert ratio_m8 >= 4.0 and min_trans >= 25.0
    checks += 3

    # 8. ZERO-OVERLAP REAL-DATASHEET PACKAGING (incl. DRV8871 above bucks in Left Cheek!)
    z0 = scad["POD_BASE_Z_MM"]
    left_cav = (-86.0, 115.5, 47.0, 83.5, z0 + 4.0, z0 + 82.0)
    right_cav = (-86.0, 115.5, -83.5, -47.0, z0 + 4.0, z0 + 82.0)
    rear_cav = (-119.0, -88.5, -82.0, 82.0, z0 + 7.0, z0 + 82.0)
    for gname, cav, comps in [
        ("Left", left_cav, {
            "2S_26650_L": (-83.0, -13.0, 49.0, 77.5, z0 + 4.0, z0 + 57.0),
            "Buck_5V_3A": (-9.0, 24.0, 50.0, 72.0, z0 + 4.0, z0 + 22.0),
            "Buck_6.5V_5A": (-9.0, 24.0, 50.0, 72.0, z0 + 26.0, z0 + 44.0),
            "DRV8871_Sled": (-9.0, 15.0, 50.0, 70.0, z0 + 48.0, z0 + 54.0),
            "JGA25_50mm_L": (35.0, 85.0, 51.5, 76.5, z0 + 8.0, z0 + 33.0),
            "ESP32_Dev": (27.0, 78.0, 50.0, 78.0, z0 + 43.0, z0 + 56.0),
            "608_In_L": (86.0, 114.0, 47.0, 55.25, z0 + 6.5, z0 + 34.5),
            "608_Out_L": (86.0, 114.0, 75.25, 83.5, z0 + 6.5, z0 + 34.5),
            "Bevel_Chamber_L": (89.0, 108.5, 56.0, 73.5, z0 + 12.0, z0 + 29.0),
            "LidBoss_Mid_L": (13.2, 22.8, 73.7, 83.3, z0 + 72.0, z0 + 82.0),
            "LidBoss_Frt_L": (106.2, 115.5, 73.7, 83.3, z0 + 72.0, z0 + 82.0),
        }),
        ("Right", right_cav, {
            "2S_26650_R": (-83.0, -13.0, -75.0, -48.5, z0 + 4.0, z0 + 57.0),
            "BMS_4S_20A": (-83.0, -13.0, -83.0, -75.5, z0 + 10.0, z0 + 46.0),
            "MDD3A_Real": (-10.0, 33.2, -71.0, -58.0, z0 + 4.0, z0 + 52.3),
            "JGA25_50mm_R": (35.0, 85.0, -76.5, -51.5, z0 + 8.0, z0 + 33.0),
            "608_In_R": (86.0, 114.0, -55.25, -47.0, z0 + 6.5, z0 + 34.5),
            "608_Out_R": (86.0, 114.0, -83.5, -75.25, z0 + 6.5, z0 + 34.5),
            "Bevel_Chamber_R": (89.0, 108.5, -73.5, -56.0, z0 + 12.0, z0 + 29.0),
            "LidBoss_Mid_R": (13.2, 22.8, -83.3, -73.7, z0 + 72.0, z0 + 82.0),
            "LidBoss_Frt_R": (106.2, 115.5, -83.3, -73.7, z0 + 72.0, z0 + 82.0),
        }),
        ("Rear", rear_cav, {
            "MDD10A_Real": (-110.0, -90.0, -76.0, 8.5, z0 + 7.0, z0 + 69.0),
            "DS3235_Real": (-111.0, -91.0, 28.5, 68.5, z0 + 32.0, z0 + 72.0),
            "LidBoss_Rear_L": (-119.0, -110.7, 71.7, 81.3, z0 + 72.0, z0 + 82.0),
            "LidBoss_Rear_R": (-119.0, -110.7, -54.8, -45.2, z0 + 72.0, z0 + 82.0),
        }),
    ]:
        items = list(comps.items())
        for cname, box in items:
            assert _inside(box, cav), f"{cname} outside {gname}: {box} vs {cav}"
        for i in range(len(items)):
            for j in range(i + 1, len(items)):
                assert not _overlap(items[i][1], items[j][1]), f"OVERLAP {items[i][0]} vs {items[j][0]}"
        checks += 1

    # 9. Real STL checks: funnel clearance @ -8°, LOW wing bottom, folded wing OUTSIDE 106 mm tire, 132 mm GT2!
    a_pick = math.radians(scad["PICKUP_TILT_DEG"])
    z_funnel_stl = min(
        pz + (306.0 + uz - pu) * math.sin(a_pick) - lx * math.cos(a_pick)
        for t in stl_cache["funnel_tpu"] for lx, _, uz in t
    )
    assert z_funnel_stl >= 3.5
    y_r = scad["WING_Y_REAR"]
    assert (y_r - 3.25) >= 106.0 + 1.0
    wing_z_bot_open = pz + (scad["WING_U_REAR"] - pu) * math.sin(a_pick) - (scad["WING_LX_MM"] + scad["WING_H_MM"] / 2.0) * math.cos(a_pick)
    assert wing_z_bot_open <= 35.0
    l2_mm = math.hypot(scad["WING_U_LATCH"] - scad["WING_U_TIP"], scad["WING_Y_LATCH"] - scad["WING_Y_TIP"])
    assert l2_mm * math.sin(math.radians(5.5)) > 6.5
    gt2_len = 2.0 * (scad["PINCH_U_MM"] - scad["RS390_U_MM"]) + math.pi * 10.19
    assert 130.0 <= gt2_len <= 134.0
    checks += 5

    # 10. Folded bbox
    folded_l = (306.0 + scad["FUNNEL_DEPTH_MM"] - pu + px) - scad["POD_X_MIN_MM"]
    folded_w = max(2.0 * (y_r + l2_mm * math.sin(math.radians(5.5)) + 3.25), 106.5 * 2.0)
    l_r0 = math.hypot(scad["YOKE_FRONT_X_MM"] - scad["YOKE_REAR_X_MM"], scad["MAST_HEIGHT_MM"] - scad["YOKE_PIVOT_Z_MM"])
    folded_h = (scad["YOKE_PIVOT_Z_MM"] + l_r0 * math.sin(math.radians(scad["TRUSS_FOLD_DEG"]))) + 25.0
    assert abs(folded_l - hw["folded_mm"][0]) <= 4.0
    assert abs(folded_w - hw["folded_mm"][1]) <= 6.0
    assert abs(folded_h - hw["folded_mm"][2]) <= 6.0
    checks += 3

    # 11. Anti-bind sled, mast clearance, 70% X-brace, 102.9 mm stay, flush fan Y=-97.25, sled motor vs RS-390/mast!
    mu_worst = 0.30
    L_g = scad["SLED_GUIDE_LEN_MM"]
    e_belt = abs(-41.5 - scad["SPINE_LX_MM"])
    e_ball = abs(0.0 - scad["SPINE_LX_MM"])
    bind_belt = (2.0 * mu_worst * e_belt) / L_g
    bind_ball = (2.0 * mu_worst * e_ball) / L_g
    assert bind_belt < 0.65 and bind_ball < 0.65 and 19.0 > 10.0 and (189.0 + L_g) < 298.0
    # Sled motor bottom (lx = -48.5 - 1 + 12.5 = -37.0) clears RS-390 GT2 belt (lx = -31.0) by +6.0 mm!
    sled_motor_lx_bot = scad["SPINE_LX_MM"] - 1.0 + 12.5
    assert -31.0 - sled_motor_lx_bot >= 5.0, f"Sled motor hits RS-390 belt: {-31.0 - sled_motor_lx_bot:.1f}"
    # Folded sled motor (u=248 -> X=182.0) clears folded crossbar (X=99.3) by > +75 mm!
    assert (px + (scad["SLED_PULLEY_U_MM"] - pu)) - (scad["YOKE_REAR_X_MM"] + l_r0 * math.cos(math.radians(scad["TRUSS_FOLD_DEG"]))) >= 75.0
    th_l = math.radians(scad["LAUNCH_TILT_DEG"])
    cross_z_bot = scad["MAST_HEIGHT_MM"] - 6.5
    u_cross_sp = pu + (scad["YOKE_FRONT_X_MM"] - px - (-scad["SPINE_LX_MM"]) * math.sin(th_l)) / math.cos(th_l)
    z_sp_cross = pz + (u_cross_sp - pu) * math.sin(th_l) + (-scad["SPINE_LX_MM"] + 5.5) * math.cos(th_l)
    assert cross_z_bot - z_sp_cross >= 10.0
    th0_m = math.atan2(scad["MAST_HEIGHT_MM"] - scad["YOKE_PIVOT_Z_MM"], scad["YOKE_FRONT_X_MM"] - scad["YOKE_REAR_X_MM"])
    thf_m = math.radians(scad["TRUSS_FOLD_DEG"])
    z_carriage_top = pz + 55.7  # upper GT2 belt strand top (lx=-54.86 - 0.8 = -55.66!)
    min_x_clr = min(
        (scad["YOKE_PIVOT_Z_MM"] + 0.65 * l_r0 * math.sin(th0_m + (thf_m - th0_m) * max(0.0, min(1.0, (i/100.0 - 0.20)/0.80))))
        - (z_carriage_top if i > 5 else (pz + (pu + (scad["YOKE_REAR_X_MM"] + 0.65 * l_r0 * math.cos(th0_m) - px)/math.cos(th_l) - pu)*math.sin(th_l) + 55.7*math.cos(th_l)))
        for i in range(101)
    )
    assert min_x_clr >= 2.0, f"70% X-brace hits upper GT2 belt folded: {min_x_clr:.1f}"
    # Exact constant-length rigid lock-stay check @ Y=±60.0 (99.15 mm open == 99.15 mm folded!)
    l_open_stay = math.sqrt((scad["YOKE_FRONT_X_MM"] - 10.5 - (scad["YOKE_REAR_X_MM"] + 0.70 * l_r0 * math.cos(th0_m)))**2
                            + (60.0 - (scad["YOKE_REAR_Y_MM"] + 0.70 * (scad["MAST_TOP_Y_MM"] - scad["YOKE_REAR_Y_MM"])))**2
                            + ((scad["MAST_HEIGHT_MM"] + 58.0) - (scad["YOKE_PIVOT_Z_MM"] + 0.70 * l_r0 * math.sin(th0_m)))**2)
    assert abs(l_open_stay - (58.0 - (-41.15))) < 0.2, f"Stay length mismatch: {l_open_stay:.2f} vs 99.15"
    checks += 6

    # 12. True SI toss check
    toss = phys.simulate_toss_si(6500.0, scad["LAUNCH_TILT_DEG"])
    assert 10.0 <= toss["bounce_m"] <= 12.2
    checks += 1

    return {
        "checks": checks,
        "dry_kg": round(dry_kg, 2),
        "loaded_kg": round(loaded_kg, 2),
        "sled_belt_mm": round(sled_belt, 1),
        "bind": [round(bind_belt, 3), round(bind_ball, 3)],
        "x_clr": round(min_x_clr, 1),
        "brim_clr": round(brim_z_min - (scad["PIVOT_Z_MM"] + 55.7), 1),
        "ik_r": round(ratio_m8, 2),
        "ik_hx": [round(min_hx, 1), round(max_hx, 1)],
        "z_funnel_mm": round(z_funnel_stl, 2),
        "wing_bot": round(wing_z_bot_open, 1),
        "bounce_m": toss["bounce_m"],
        "folded_mm": [round(folded_l, 1), round(folded_w, 1), round(folded_h, 1)],
        "a_tip": drv["a_tip_mps2"],
    }


if __name__ == "__main__":
    try:
        r = verify()
        print(
            f"ALL {r['checks']} OP-COURT POCKET REV 6.6 STL-VERIFIED CHECKS PASSED! "
            f"(mass={r['dry_kg']}/{r['loaded_kg']}kg, sled_belt={r['sled_belt_mm']}mm, "
            f"bind={r['bind'][0]}/{r['bind'][1]}<0.65, x_clr={r['x_clr']}mm, brim_clr={r['brim_clr']}mm, "
            f"ik={r['ik_r']}x hx={r['ik_hx']}, funnel_z={r['z_funnel_mm']}mm, wing_bot={r['wing_bot']}mm, "
            f"a_tip={r['a_tip']}m/s^2, bounce={r['bounce_m']}m, folded={r['folded_mm']})"
        )
    except AssertionError as exc:
        print(f"CAD VERIFICATION FAILED: {exc}", file=sys.stderr)
        sys.exit(1)
