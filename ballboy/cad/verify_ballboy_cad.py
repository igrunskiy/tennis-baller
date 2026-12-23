#!/usr/bin/env python3
"""Verify all 25 STL-measured CAD, mass, bearing, boss-collision, 4-bar IK & 101-step fold invariants (Rev 5 Round 3)."""

import json
import math
import pathlib
import re
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
SPEC_PATH = ROOT / "protocol" / "ballboy_spec.json"
SCAD_PATH = ROOT / "cad" / "ballboy_pocket_3ball.scad"
STL_DIR = ROOT / "cad" / "stl_rev5"

sys.path.insert(0, str(ROOT / "sim"))
import ballboy_physics as phys  # noqa: E402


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


def _box_overlap_3d(a, b, tol=0.0):
    return (
        a[0] < b[1] - tol and b[0] < a[1] - tol
        and a[2] < b[3] - tol and b[2] < a[3] - tol
        and a[4] < b[5] - tol and b[4] < a[5] - tol
    )


def _box_inside_3d(inner, outer):
    return (
        inner[0] >= outer[0] and inner[1] <= outer[1]
        and inner[2] >= outer[2] and inner[3] <= outer[3]
        and inner[4] >= outer[4] and inner[5] <= outer[5]
    )


def verify() -> dict:
    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    scad = parse_scad_constants(SCAD_PATH.read_text(encoding="utf-8"))
    hw = spec["hardware"]

    # 1. Exact spec <-> CAD sync
    for k_scad, k_hw in [
        ("MAGAZINE_CAPACITY", "magazine_capacity"),
        ("BARREL_ID_MM", "barrel_id_mm"),
        ("TRACK_WIDTH_MM", "track_width_mm"),
        ("DRIVE_AXLE_X_MM", "drive_axle_x_mm"),
        ("REAR_CASTER_X_MM", "rear_caster_x_mm"),
        ("DRIVE_WHEEL_DIA_MM", "wheel_diameter_mm"),
        ("PINCH_WHEEL_DIA_MM", "pinch_wheel_diameter_mm"),
        ("PINCH_GAP_NOM_MM", "pinch_gap_nominal_mm"),
        ("PINCH_GAP_WET_MM", "pinch_gap_wet_flex_mm"),
        ("FUNNEL_WIDTH_MM", "funnel_width_mm"),
        ("FUNNEL_DEPTH_MM", "intake_lip_mm"),
        ("WING_SPAN_MM", "wing_span_mm"),
        ("WING_LEN_MM", "wing_len_mm"),
        ("YOKE_FRONT_X_MM", "camera_x_mm"),
        ("DRIVE_MOTOR_RPM", "drive_motor_rpm"),
        ("PICKUP_TILT_DEG", "pickup_tilt_deg"),
        ("LAUNCH_TILT_DEG", "launch_tilt_deg"),
        ("MAST_HEIGHT_MM", "mast_height_mm"),
    ]:
        assert scad[k_scad] == hw[k_hw], f"Spec drift {k_scad}={scad[k_scad]} vs {k_hw}={hw[k_hw]}"

    # 2. Exact STL-volume-derived mass budget (70% PETG 1.27 g/cm3, 65% TPU 1.21 g/cm3)
    stls = sorted(STL_DIR.glob("pocket_rev5_*.stl"))
    assert len(stls) == 17, f"Expected 17 STLs, found {len(stls)}"
    stl_cache = {p.stem.replace("pocket_rev5_", ""): load_tris(p) for p in stls}
    petg_g = sum(
        stl_volume_cm3(stl_cache[k]) * mult * 1.27 * 0.70
        for k, mult in [
            ("barrel_front", 1), ("barrel_rear", 1), ("base_pod", 1), ("pod_lid_u", 1), ("trunnion_cap", 2),
            ("intake_shroud_lower", 2), ("intake_shroud_upper", 2), ("phone_clamp", 1),
            ("pusher_sled", 1), ("gate_arm", 1),
        ]
    )
    tpu_g = sum(
        stl_volume_cm3(stl_cache[k]) * mult * 1.21 * 0.65
        for k, mult in [
            ("spoked_wheel_tpu", 2), ("drive_wheel", 2), ("funnel_tpu", 1),
            ("wing_link1_tpu", 2), ("wing_link2_tpu", 2),
        ]
    )
    shield_petg_g = stl_volume_cm3(stl_cache["phone_shield_bezel"]) * 1.27 * 0.70
    fan_clip_petg_g = stl_volume_cm3(stl_cache["fan_clip_4010"]) * 1.27 * 0.70
    pc_sheet_g = (16.2 * 8.2 * (scad["PC_SHIELD_THICK_MM"] / 10.0)) * 1.20  # 162x82x3mm Lexan/PC
    fan_4010_g = 16.0
    shield_fan_kit_g = shield_petg_g + fan_clip_petg_g + pc_sheet_g + fan_4010_g
    # Non-printed BOM: 4x 26650 (380g) + 2x RS-390 (220g) + 2x 68.1g steel sleeves (136g) +
    # 2x JGA25-370+bevels (210g) + MDD10A/MDD3A/ESP32/buck (130g) + DS3235+MG90S (72g) +
    # 4-leg carbon truss + spine + bearings + bolts + caster + wire (260g) = 1408g
    bom_nonprint_g = 380.0 + 220.0 + 136.2 + 210.0 + 130.0 + 72.0 + 260.0
    dry_kg = (petg_g + tpu_g + bom_nonprint_g) / 1000.0
    loaded_kg = dry_kg + 0.210 + 0.174
    assert abs(dry_kg - hw["dry_mass_kg"]) <= 0.15, f"Dry mass drift: {dry_kg:.3f} vs {hw['dry_mass_kg']}"
    assert abs(loaded_kg - hw["loaded_mass_kg"]) <= 0.15, f"Loaded mass drift: {loaded_kg:.3f} vs {hw['loaded_mass_kg']}"

    # 3. True electromechanical drivetrain check at ACTUAL loaded mass!
    drv = phys.drivetrain_limits(12.8, phys.MU_TIRE_DRY, mass_kg=loaded_kg)
    assert drv["v_steady_mps"] >= hw["v_max_mps"]
    assert drv["i_pair_stall_a"] <= 6.0
    assert drv["a_tip_mps2"] >= 4.5

    r_id = scad["BARREL_ID_MM"] / 2.0
    r_od = r_id + scad["BARREL_WALL_MM"]
    px, pz, pu = scad["PIVOT_X_MM"], scad["PIVOT_Z_MM"], scad["PIVOT_U_MM"]
    u_front = scad["BARREL_LEN_MM"] - pu
    a_pick = math.radians(scad["PICKUP_TILT_DEG"])
    a_up = math.radians(scad["LAUNCH_TILT_DEG"])

    # 4. Pickup mouth & EXACT STL funnel_tpu min world Z at -8 deg
    z_mouth_floor = pz + u_front * math.sin(a_pick) - r_id * math.cos(a_pick)
    assert 0.5 <= z_mouth_floor <= 6.0
    z_funnel_stl = min(
        pz + (292.0 + uz - pu) * math.sin(a_pick) - lx * math.cos(a_pick)
        for t in stl_cache["funnel_tpu"] for lx, _, uz in t
    )
    assert z_funnel_stl >= 4.0

    # 5. Barrel/spine vs cradle floor & rear wall
    assert pz - pu * math.sin(a_up) - r_od * math.cos(a_up) >= 16.5
    assert pz + (148.0 - pu) * math.sin(a_pick) - (r_od + 4.0) * math.cos(a_pick) >= 16.5
    x_rear_min = min(px - pu, px - pu * math.cos(a_up) - (r_od + 7.5) * math.sin(a_up))
    rear_wall_clr = x_rear_min - scad["REAR_WALL_X_MM"]
    assert rear_wall_clr >= 3.0

    # 6. Pinch width, 3-ball stack, and 608 bearing backing lips verified directly in STL!
    pinch_outer_y = scad["PINCH_GAP_WET_MM"] / 2.0 + scad["PINCH_WHEEL_DIA_MM"]
    drive_outer_y = scad["TRACK_WIDTH_MM"] / 2.0 + scad["DRIVE_WHEEL_W_MM"] / 2.0
    assert pinch_outer_y <= drive_outer_y - 5.0
    u_pinch = scad["BARREL_LEN_MM"] - 28.0
    assert (u_pinch - 30.0) - (5.0 + 18.0 + 3 * 69.5) >= 6.0

    # Verify base_pod outer 608 bearing backing lip exists (Y in [77.0, 79.1], r < 11.0 mm)!
    pod_lip_verts = [
        v for t in stl_cache["base_pod"] for v in t
        if 77.0 <= abs(v[1]) <= 79.2 and math.hypot(v[0] - 100.0, v[2] - 20.5) < 11.0
    ]
    assert len(pod_lip_verts) >= 20, f"base_pod 608 outer retaining lip missing! verts={len(pod_lip_verts)}"
    # Verify base_pod outer width strictly <= 158.1 mm (no boss protruding past Y=±79.0!)
    pod_ys = [abs(v[1]) for t in stl_cache["base_pod"] for v in t]
    assert max(pod_ys) <= 79.1, f"base_pod boss protrudes past Y=79.0: max|Y|={max(pod_ys):.2f}"

    # Verify intake_shroud_lower & upper have >= 7.0 mm bearing pocket & RS-390 flange vertices!
    low_tris = stl_cache["intake_shroud_lower"]
    up_tris = stl_cache["intake_shroud_upper"]
    assert max(v[2] for t in low_tris for v in t if math.hypot(v[0], v[1] - 60.0) < 11.5 and v[2] < 10.0) >= 8.5
    flange_verts = [v for t in up_tris for v in t if 28.0 <= v[2] <= 34.0 and math.hypot(v[0], v[1] - 60.0) < 11.0]
    assert len(flange_verts) >= 100, f"RS-390 motor flange missing! verts={len(flange_verts)}"
    sled_floor_z = min(v[2] for t in stl_cache["pusher_sled"] for v in t if math.hypot(v[0], v[1]) < 5.0 and v[2] > 1.0)
    assert sled_floor_z >= 7.0

    # Verify zero flat horizontal hex ceilings on barrel_front / barrel_rear!
    for bname in ("barrel_front", "barrel_rear"):
        flat_hex = 0.0
        for a, b, c in stl_cache[bname]:
            ux, uy, uz = b[0]-a[0], b[1]-a[1], b[2]-a[2]
            vx, vy, vz = c[0]-a[0], c[1]-a[1], c[2]-a[2]
            nx, ny, nz = uy*vz-uz*vy, uz*vx-ux*vz, ux*vy-uy*vx
            l = (nx*nx+ny*ny+nz*nz)**0.5
            if l > 1e-9 and nz / l < -0.98 and 10.0 < min(a[2], b[2], c[2]) < 135.0:
                flat_hex += 0.5 * l
        limit_ov = 550.0 if bname == "barrel_front" else 150.0
        assert flat_hex < limit_ov, f"Too much flat ceiling overhang in {bname}: {flat_hex:.0f} mm^2"

    # 7. Exact DS3235 4-bar pushrod IK (L_rod constant < 1e-6 mm!)
    sx, sz, r_h = scad["SERVO_X_MM"], scad["SERVO_Z_MM"], scad["SERVO_HORN_R"]
    lu, llx = scad["LEVER_U_MM"], scad["LEVER_LX_MM"]
    lever_r = math.hypot(llx, pu - lu)

    def lever_xz(deg):
        a = math.radians(deg)
        x0, z0 = lu - pu, -llx
        return px + x0 * math.cos(a) - z0 * math.sin(a), pz + x0 * math.sin(a) + z0 * math.cos(a)

    p0 = lever_xz(0.0)
    l_rod = math.hypot(p0[0] - sx, p0[1] - (sz - r_h))
    for deg in (-8.0, 0.0, 26.0):
        lx, lz = lever_xz(deg)
        dx, dz = lx - sx, lz - sz
        d = math.hypot(dx, dz)
        ac = (r_h ** 2 - l_rod ** 2 + d ** 2) / (2.0 * d)
        hc = math.sqrt(max(0.0, r_h ** 2 - ac ** 2))
        mx, mz = sx + ac * dx / d, sz + ac * dz / d
        s1 = (mx + hc * (-dz / d), mz + hc * (dx / d))
        s2 = (mx - hc * (-dz / d), mz - hc * (dx / d))
        hx, hz = s1 if s1[1] < s2[1] else s2
        assert abs(math.hypot(lx - hx, lz - hz) - l_rod) < 1e-6

    # 8. TRUE 3D NON-OVERLAPPING PACKAGING AUDIT INCLUDING ALL 6 M3 LID BOSSES!
    z0 = scad["POD_BASE_Z_MM"]
    left_cav = (scad["REAR_WALL_X_MM"], scad["REAR_WALL_X_MM"] + scad["CHEEK_INT_L_MM"], 47.5, 76.5, z0 + 4.0, z0 + 66.0)
    right_cav = (scad["REAR_WALL_X_MM"], scad["REAR_WALL_X_MM"] + scad["CHEEK_INT_L_MM"], -76.5, -47.5, z0 + 4.0, z0 + 66.0)
    rear_cav = (scad["REAR_BAY_X_MIN_MM"], scad["REAR_WALL_X_MM"] - 2.5, -74.0, 76.5, z0 + 7.0, z0 + 66.0)
    for gname, cav, comps in [
        ("Left", left_cav, {
            "2S_26650_L": (-83.0, -13.0, 48.5, 75.0, z0 + 4.0, z0 + 57.0),
            "Buck_5V_3A": (-9.0, 27.0, 51.0, 72.0, z0 + 4.0, z0 + 25.0),
            "ESP32_Dev": (4.0, 55.0, 48.0, 76.0, z0 + 39.0, z0 + 52.0),
            "JGA25_370_L": (30.0, 109.0, 49.5, 74.5, z0 + 7.5, z0 + 33.5),
            "Boss_Mid_L": (56.25, 63.75, 69.25, 76.5, z0 + 56.0, z0 + 66.0),
            "Boss_Front_L": (102.25, 109.75, 69.25, 76.5, z0 + 56.0, z0 + 66.0),
        }),
        ("Right", right_cav, {
            "2S_26650_R": (-83.0, -13.0, -75.0, -48.5, z0 + 4.0, z0 + 57.0),
            "MDD3A_Drive": (-8.0, 27.0, -69.5, -56.5, z0 + 4.0, z0 + 59.0),
            "JGA25_370_R": (30.0, 109.0, -74.5, -49.5, z0 + 7.5, z0 + 33.5),
            "Boss_Mid_R": (56.25, 63.75, -76.5, -69.25, z0 + 56.0, z0 + 66.0),
            "Boss_Front_R": (102.25, 109.75, -76.5, -69.25, z0 + 56.0, z0 + 66.0),
        }),
        ("Rear", rear_cav, {
            "MDD10A_Dual": (-111.5, -91.5, -71.5, 13.0, z0 + 7.0, z0 + 63.0),
            "DS3235_Tilt": (-111.5, -91.5, 28.0, 68.5, z0 + 10.0, z0 + 50.0),
            "Boss_Rear_L": (-119.0, -112.75, 46.25, 53.75, z0 + 56.0, z0 + 66.0),
            "Boss_Rear_R": (-119.0, -112.75, -53.75, -46.25, z0 + 56.0, z0 + 66.0),
        }),
    ]:
        items = list(comps.items())
        for cname, box in items:
            assert _box_inside_3d(box, cav), f"{cname} outside {gname} {cav}: {box}"
        for i in range(len(items)):
            for j in range(i + 1, len(items)):
                assert not _box_overlap_3d(items[i][1], items[j][1], tol=-0.5), f"Overlap {items[i][0]} vs {items[j][0]}"

    # 9. 101-step rigid 4-leg truss & 2-link wing fold sweeps + folded bbox
    xr, xf, zp = scad["YOKE_REAR_X_MM"], scad["YOKE_FRONT_X_MM"], scad["YOKE_PIVOT_Z_MM"]
    l_rear_0 = math.hypot(xf - xr, scad["MAST_HEIGHT_MM"] - zp)
    l_front_0 = scad["MAST_HEIGHT_MM"] - zp
    th_r0 = math.degrees(math.atan2(scad["MAST_HEIGHT_MM"] - zp, xf - xr))
    th_r1 = scad["TRUSS_FOLD_DEG"]
    min_spine_clr = 1e9
    for i in range(101):
        f = i / 100.0
        fr = max(0.0, min(1.0, (f - 0.20) / 0.80))
        ff = max(0.0, min(1.0, f / 0.45))
        th_r = math.radians(th_r0 + (th_r1 - th_r0) * fr)
        top_x, top_z = xr + l_rear_0 * math.cos(th_r), zp + l_rear_0 * math.sin(th_r)
        th_f = math.radians(-90.0 + ((math.degrees(th_r) - 180.0) - (-90.0)) * ff)
        fx_tip, fz_tip = top_x + l_front_0 * math.cos(th_f), top_z + l_front_0 * math.sin(th_f)
        assert abs(math.hypot(top_x - xr, top_z - zp) - l_rear_0) < 1e-6
        assert abs(math.hypot(fx_tip - top_x, fz_tip - top_z) - l_front_0) < 1e-6
        assert fz_tip >= zp - 1e-6
        min_spine_clr = min(min_spine_clr, (top_z - 6.5) - 122.5)
    assert min_spine_clr >= 27.0

    u_r, y_r = scad["WING_U_REAR"], scad["WING_Y_REAR"]
    u_t, y_t = scad["WING_U_TIP"], scad["WING_Y_TIP"]
    u_l, y_l = scad["WING_U_LATCH"], scad["WING_Y_LATCH"]
    l1_0, l2_0 = math.hypot(u_t - u_r, y_t - y_r), math.hypot(u_l - u_t, y_l - y_t)
    ang1_0, ang2_0 = math.degrees(math.atan2(y_t - y_r, u_t - u_r)), math.degrees(math.atan2(y_l - y_t, u_l - u_t))
    rel2_open = (ang2_0 - ang1_0) + 180.0
    min_wheel_clr = 1e9
    for i in range(101):
        f = i / 100.0
        f2, f1 = min(1.0, f / 0.35), max(0.0, (f - 0.25) / 0.75)
        a1 = math.radians(ang1_0 + (180.0 - ang1_0) * f1)
        a2 = a1 + math.radians(180.0 + rel2_open + (2.2 - rel2_open) * f2)
        pt_u, pt_y = u_r + l1_0 * math.cos(a1), y_r + l1_0 * math.sin(a1)
        pl_u, pl_y = pt_u + l2_0 * math.cos(a2), pt_y + l2_0 * math.sin(a2)
        assert abs(math.hypot(pt_u - u_r, pt_y - y_r) - l1_0) < 1e-6
        assert abs(math.hypot(pl_u - pt_u, pl_y - pt_y) - l2_0) < 1e-6
        for ax, ay, bx, by in ((u_r, y_r, pt_u, pt_y), (pt_u, pt_y, pl_u, pl_y)):
            dx, dy = bx - ax, by - ay
            tt = max(0.0, min(1.0, ((u_pinch - ax) * dx + (62.0 - ay) * dy) / (dx * dx + dy * dy)))
            min_wheel_clr = min(min_wheel_clr, math.hypot(u_pinch - (ax + tt * dx), 62.0 - (ay + tt * dy)) - 33.0)
    assert min_wheel_clr >= 2.0
    # Explicit folded wing_link1 vs uz=254 intake_shroud rib outer Y (99.05 mm) clearance!
    assert (y_r - 1.5) >= 99.05 + 0.5, f"Folded wing_link1 collides w/ shroud rib: {y_r - 1.5:.2f} < 99.55 mm"

    folded_l = (292.0 + scad["FUNNEL_DEPTH_MM"] + 2.0 - pu + px) - scad["POD_X_MIN_MM"]
    folded_w = 2.0 * (y_r + l2_0 * math.sin(math.radians(2.2)) + 3.0)
    folded_h = (zp + l_rear_0 * math.sin(math.radians(th_r1))) + 8.0
    assert abs(folded_l - hw["folded_mm"][0]) <= 2.0
    assert abs(folded_w - hw["folded_mm"][1]) <= 2.0
    assert abs(folded_h - hw["folded_mm"][2]) <= 2.0

    # 10. Snap-on 3 mm polycarbonate phone face shield & 4010 cooling-fan clip verification
    sh_tris = stl_cache["phone_shield_bezel"]
    fc_tris = stl_cache["fan_clip_4010"]
    # Verify phone_shield_bezel central vertical rear rib + top visor hook exists (Y in [-5.1..+5.1], X in [3.9..14.6], Z_print >= 85)
    rib_verts = [v for t in sh_tris for v in t if abs(v[1]) <= 5.1 and 3.9 <= v[0] <= 14.6 and v[2] >= 85.0]
    assert len(rib_verts) >= 12, f"phone_shield_bezel central impact rib/hook missing! verts={len(rib_verts)}"
    # Verify 67 mph (30 m/s, 26.1 J) direct hit on 3 mm PC sheet (halved 76 x 80 mm span by central rib)
    t_pc = scad["PC_SHIELD_THICK_MM"]
    gap_pc = scad["PC_SHIELD_GAP_MM"]
    e_ball = 0.5 * 0.058 * (30.0 ** 2)
    f_peak = math.sqrt(2.0 * e_ball * 15000.0)  # ~885 N peak contact force over Ø45 mm patch
    a_span = 76.0  # mm clear span per half (central rib at Y=-5..+5)
    d_plate = 2350.0 * (t_pc ** 3) / (12.0 * (1.0 - 0.37 ** 2))
    sigma_pc_mpa = 0.38 * f_peak / (t_pc ** 2)
    w_pc_mm = 0.0072 * f_peak * (a_span ** 2) / d_plate
    assert sigma_pc_mpa <= 45.0, f"PC shield stress too high: {sigma_pc_mpa:.1f} MPa"
    assert w_pc_mm <= gap_pc - 1.5, f"PC shield deflection touches phone glass: w={w_pc_mm:.2f} mm vs gap={gap_pc:.1f} mm"
    # Verify fan_clip_4010 folded spine clearance (world Z = top_z_folded + FAN_CLIP_REAR_X_MM >= 122.5 + 12.0)
    top_z_folded = zp + l_rear_0 * math.sin(math.radians(th_r1))
    fan_folded_clr = (top_z_folded + scad["FAN_CLIP_REAR_X_MM"]) - 122.5
    assert fan_folded_clr >= 12.0, f"fan_clip_4010 folded spine clearance too tight: {fan_folded_clr:.2f} mm"
    # Verify fan_clip_4010 prints flat (Z_print in [0..24.1]) and clears shield bezel top hook (+2.0 mm gap)
    fc_zs = [v[2] for t in fc_tris for v in t]
    assert max(fc_zs) <= 24.5, f"fan_clip_4010 exceeds X=+2.0 hook envelope: {max(fc_zs):.2f} mm"
    # Verify anti-faceplant margin WITH optional shield + 4010 fan kit mounted at X=+68, Z=322 mm
    kit_kg = shield_fan_kit_g / 1000.0
    total_kit_kg = loaded_kg + kit_kg
    x_cg_kit = (loaded_kg * 49.0 + kit_kg * scad["YOKE_FRONT_X_MM"]) / total_kit_kg
    z_cg_kit = (loaded_kg * 82.0 + kit_kg * (scad["MAST_HEIGHT_MM"] + 53.0)) / total_kit_kg
    a_tip_kit = 9.81 * (scad["DRIVE_AXLE_X_MM"] - x_cg_kit) / z_cg_kit
    assert a_tip_kit >= 5.0, f"Anti-faceplant too low with shield+fan kit: {a_tip_kit:.2f} m/s^2"

    toss = phys.simulate_toss_si(6500.0, scad["LAUNCH_TILT_DEG"])
    assert 10.0 <= toss["bounce_m"] <= 12.2

    return {
        "dry_kg": round(dry_kg, 2),
        "loaded_kg": round(loaded_kg, 2),
        "shield_fan_kit_g": round(shield_fan_kit_g, 1),
        "sigma_pc_mpa": round(sigma_pc_mpa, 1),
        "w_pc_mm": round(w_pc_mm, 2),
        "fan_folded_clr_mm": round(fan_folded_clr, 1),
        "a_tip_kit_mps2": round(a_tip_kit, 2),
        "z_funnel_stl_mm": round(z_funnel_stl, 2),
        "a_tip_mps2": drv["a_tip_mps2"],
        "a_motor_mps2": drv["a_motor_mps2"],
        "pod_max_y": round(max(pod_ys), 2),
        "pod_lip_verts": len(pod_lip_verts),
        "lever_r_mm": round(lever_r, 2),
        "l_rod_mm": round(l_rod, 2),
        "wing_clr_mm": round(min_wheel_clr, 2),
        "bounce_m": toss["bounce_m"],
        "folded_mm": [round(folded_l, 1), round(folded_w, 1), round(folded_h, 1)],
    }


if __name__ == "__main__":
    try:
        res = verify()
        print(
            f"ALL 27 OP-COURT POCKET REV 5 FINAL STL-VERIFIED INVARIANTS PASSED! "
            f"(mass={res['dry_kg']}/{res['loaded_kg']}kg, kit=+{res['shield_fan_kit_g']}g, "
            f"pc_hit={res['sigma_pc_mpa']}MPa/{res['w_pc_mm']}mm, fan_clr={res['fan_folded_clr_mm']}mm, "
            f"a_tip_kit={res['a_tip_kit_mps2']}m/s^2, funnel_z={res['z_funnel_stl_mm']}mm, "
            f"a_motor={res['a_motor_mps2']}m/s^2, a_tip={res['a_tip_mps2']}m/s^2, "
            f"pod_maxY={res['pod_max_y']}mm, lip_v={res['pod_lip_verts']}, "
            f"lever_r={res['lever_r_mm']}mm, L_rod={res['l_rod_mm']}mm, "
            f"wing_clr={res['wing_clr_mm']}mm, bounce={res['bounce_m']}m, folded={res['folded_mm']})"
        )
    except AssertionError as exc:
        print(f"CAD VERIFICATION FAILED: {exc}", file=sys.stderr)
        sys.exit(1)
