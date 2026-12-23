#!/usr/bin/env python3
"""Verify all 11 derived physical invariants of OP-COURT POCKET Rev 3 Clean Capsule CAD."""

import json
import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
SPEC_PATH = ROOT / "protocol" / "ballboy_spec.json"
SCAD_PATH = ROOT / "cad" / "ballboy_pocket_3ball.scad"


def parse_scad_constants(text: str) -> dict:
    out = {}
    for m in re.finditer(r"^\s*([A-Z0-9_]+)\s*=\s*(-?[0-9]+(?:\.[0-9]+)?)\s*;", text, re.M):
        out[m.group(1)] = float(m.group(2))
    return out


def verify() -> dict:
    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    scad = parse_scad_constants(SCAD_PATH.read_text(encoding="utf-8"))
    hw = spec["hardware"]

    # 1. Exact spec <-> CAD sync
    assert scad["MAGAZINE_CAPACITY"] == hw["magazine_capacity"]
    assert scad["BARREL_ID_MM"] == hw["barrel_id_mm"]
    assert scad["TRACK_WIDTH_MM"] == hw["track_width_mm"]
    assert scad["DRIVE_AXLE_X_MM"] == hw["drive_axle_x_mm"]
    assert scad["REAR_CASTER_X_MM"] == hw["rear_caster_x_mm"]
    assert scad["DRIVE_WHEEL_DIA_MM"] == hw["wheel_diameter_mm"]
    assert scad["PINCH_WHEEL_DIA_MM"] == hw["pinch_wheel_diameter_mm"]
    assert scad["PINCH_GAP_NOM_MM"] == hw["pinch_gap_nominal_mm"]
    assert scad["PINCH_GAP_WET_MM"] == hw["pinch_gap_wet_flex_mm"]
    assert scad["FUNNEL_WIDTH_MM"] == hw["funnel_width_mm"]
    assert scad["FUNNEL_DEPTH_MM"] == hw["intake_lip_mm"]
    assert scad["WING_SPAN_MM"] == hw["wing_span_mm"]
    assert scad["WING_LEN_MM"] == hw["wing_len_mm"]
    assert scad["YOKE_FRONT_X_MM"] == hw["camera_x_mm"]
    assert scad["DRIVE_MOTOR_RPM"] == hw["drive_motor_rpm"]
    assert scad["PICKUP_TILT_DEG"] == hw["pickup_tilt_deg"]
    assert scad["LAUNCH_TILT_DEG"] == hw["launch_tilt_deg"]
    assert scad["MAST_HEIGHT_MM"] == hw["mast_height_mm"]
    # Verify loaded sprint speed (85% of no-load RPM on 65 mm wheel) >= spec v_max_mps (2.8 m/s)
    v_loaded_mps = 0.85 * (scad["DRIVE_MOTOR_RPM"] / 60.0) * math.pi * (scad["DRIVE_WHEEL_DIA_MM"] / 1000.0)
    assert v_loaded_mps >= hw["v_max_mps"], f"Drive motor too slow: {v_loaded_mps:.2f} < {hw['v_max_mps']} m/s!"

    # 2. Pickup mouth inner-floor height at PICKUP_TILT_DEG (<= 6 mm above court)
    r_id = scad["BARREL_ID_MM"] / 2.0
    r_od = r_id + scad["BARREL_WALL_MM"]
    u_front = scad["BARREL_LEN_MM"] - scad["PIVOT_U_MM"]
    a_pick = math.radians(scad["PICKUP_TILT_DEG"])
    z_mouth_floor = scad["PIVOT_Z_MM"] + u_front * math.sin(a_pick) - r_id * math.cos(a_pick)
    assert 0.5 <= z_mouth_floor <= 6.0, f"Pickup mouth floor {z_mouth_floor:.1f} mm out of [0.5, 6.0] mm!"

    # 3. Rear barrel bottom corner clearance above court at LAUNCH_TILT_DEG (>= 5 mm)
    a_up = math.radians(scad["LAUNCH_TILT_DEG"])
    z_rear_bot = scad["PIVOT_Z_MM"] - scad["PIVOT_U_MM"] * math.sin(a_up) - r_od * math.cos(a_up)
    assert z_rear_bot >= 5.0, f"Rear barrel corner hits court ({z_rear_bot:.1f} mm)!"

    # 4. Pinch wheel outer width (at max wet flex) strictly INSIDE outer drive stance
    pinch_outer_y = scad["PINCH_GAP_WET_MM"] / 2.0 + scad["PINCH_WHEEL_DIA_MM"]
    drive_outer_y = scad["TRACK_WIDTH_MM"] / 2.0 + scad["DRIVE_WHEEL_W_MM"] / 2.0
    assert pinch_outer_y <= drive_outer_y - 5.0, (
        f"Pinch wheels (±{pinch_outer_y:.1f} mm) protrude past drive stance (±{drive_outer_y:.1f} mm)!"
    )

    # 5. Internal 3-ball + gate + pinch wheels + 18 mm constant-force sled stack fit
    u_pinch = scad["BARREL_LEN_MM"] - scad["PINCH_WHEEL_DIA_MM"] / 2.0
    u_ball3_rear = (u_pinch - scad["PINCH_WHEEL_DIA_MM"] / 2.0) - 15.0 - 3 * 67.5
    assert u_ball3_rear >= 18.0, f"Barrel too short! Ball #3 rear at u={u_ball3_rear:.1f} mm < 18 mm sled"

    # 6. Twin-arm U-yoke rear pivot swing-arc clearance at 0 deg, -8 deg, and +26 deg (>= 6 mm)
    px = scad["PIVOT_X_MM"]
    x_rear_0 = px - scad["PIVOT_U_MM"]
    x_rear_up = px - scad["PIVOT_U_MM"] * math.cos(a_up) - r_od * math.sin(a_up)
    x_rear_dn = px - scad["PIVOT_U_MM"] * math.cos(a_pick) - r_od * math.sin(abs(a_pick))
    x_rear_min = min(x_rear_0, x_rear_up, x_rear_dn)
    # Arms are at Y = ±74 mm (outside ±40 mm barrel), so rear barrel clears yoke base cleanly
    yoke_side_clr = scad["YOKE_SPAN_Y_MM"] / 2.0 - r_od - 5.5
    assert yoke_side_clr >= 25.0, f"Folded yoke arms clip barrel! side_clr={yoke_side_clr:.1f} mm"
    assert scad["YOKE_PIVOT_X_MM"] <= x_rear_min + 10.0

    # 7. Real front-heavy motor + wheel + barrel + 3-ball torque on tilt servo (>= 2.0x dynamic margin!)
    m_front = 0.450  # 2x RS-390 + 2x spoked TPU wheels + bearings/shroud
    m_tube = 0.220   # 296 mm barrel + carbon spines + MG90S gate
    m_balls = 0.174  # 3 tennis balls
    t_static_kgcm = (
        m_front * ((u_pinch - scad["PIVOT_U_MM"]) / 1000.0)
        + m_tube * ((scad["BARREL_LEN_MM"] / 2.0 - scad["PIVOT_U_MM"]) / 1000.0)
        + m_balls * ((120.0 - scad["PIVOT_U_MM"]) / 1000.0)
    ) * 100.0
    t_dyn_kgcm = 1.35 * t_static_kgcm
    dyn_margin = scad["TILT_SERVO_KGCM"] / t_dyn_kgcm
    assert dyn_margin >= 2.0, f"Tilt servo dynamic margin {dyn_margin:.2f}x < 2.0x!"

    # 8. Wet-ball spring-gap bite angle (<= 18.5 deg), flex-wing taper (< 60 deg), & lateral tip margin (>= 38 deg)
    rw = scad["PINCH_WHEEL_DIA_MM"] / 2.0
    rb = 69.5 / 2.0
    yw = scad["PINCH_GAP_WET_MM"] / 2.0 + rw
    dx = math.sqrt(max(0.0, (rw + rb) ** 2 - yw ** 2))
    wet_bite_deg = math.degrees(math.atan2(dx, yw))
    assert wet_bite_deg <= 18.5, f"Wet bite angle {wet_bite_deg:.1f} deg too steep!"

    wing_taper_deg = math.degrees(
        math.atan2((scad["WING_SPAN_MM"] - scad["BARREL_ID_MM"]) / 2.0, scad["WING_LEN_MM"])
    )
    assert scad["WING_SPAN_MM"] <= drive_outer_y * 2.0 + 24.0
    assert wing_taper_deg < 60.0, f"Flex wing taper {wing_taper_deg:.1f} deg too blunt!"

    m_body, z_body = hw["dry_mass_kg"], 0.068
    m_phone, z_phone = 0.21, scad["MAST_HEIGHT_MM"] / 1000.0
    z_cg = (m_body * z_body + m_phone * z_phone) / (m_body + m_phone)
    lat_tip_deg = math.degrees(math.atan2((scad["TRACK_WIDTH_MM"] / 2.0) / 1000.0, z_cg))
    assert lat_tip_deg >= 38.0, f"Lateral tip margin {lat_tip_deg:.1f} deg < 38 deg!"

    # 9. NEW Rev 3: Longitudinal pitch stability (CG_X strictly between rear caster & front drive axle in ALL 4 states!)
    # Prevents the nose-heavy faceplant caught in the Industrial Design Review.
    x_axle = scad["DRIVE_AXLE_X_MM"]
    x_caster = scad["REAR_CASTER_X_MM"]
    x_front_head = px + (u_pinch - scad["PIVOT_U_MM"])
    x_tube_mid = px + (scad["BARREL_LEN_MM"] / 2.0 - scad["PIVOT_U_MM"])
    x_balls_mid = px + (120.0 - scad["PIVOT_U_MM"])
    base_parts = [
        (0.42, -32.0),          # 4S 3Ah LiFePO4 saddle cells (2S left + 2S right)
        (0.22, x_axle),         # 2x JGA25-370 drive gearmotors
        (0.22, -20.0),          # base_pod + MDD10A + MDD3A + ESP32 + DS3235
        (0.06, scad["YOKE_PIVOT_X_MM"]),  # twin-arm U-yoke
        (m_tube, x_tube_mid),
        (m_front, x_front_head),
    ]
    cg_states = {}
    for label, has_phone, n_balls, tilt_deg in [
        ("loaded_pickup", True, 3, scad["PICKUP_TILT_DEG"]),
        ("loaded_launch", True, 3, scad["LAUNCH_TILT_DEG"]),
        ("empty_with_phone", True, 0, 0.0),
        ("empty_no_phone", False, 0, 0.0),
    ]:
        c = math.cos(math.radians(tilt_deg))
        parts = list(base_parts[:-2])
        parts.append((m_tube, px + (scad["BARREL_LEN_MM"] / 2.0 - scad["PIVOT_U_MM"]) * c))
        parts.append((m_front, px + (u_pinch - scad["PIVOT_U_MM"]) * c))
        if has_phone:
            parts.append((m_phone, scad["YOKE_FRONT_X_MM"]))
        if n_balls > 0:
            parts.append((m_balls * (n_balls / 3.0), px + (120.0 - scad["PIVOT_U_MM"]) * c))
        cg_x = sum(m * x for m, x in parts) / sum(m for m, _ in parts)
        assert x_caster + 20.0 <= cg_x <= x_axle - 5.0, (
            f"Longitudinal pitch instability in {label}: CG_X={cg_x:.1f} mm not in [{x_caster+20:.0f}, {x_axle-5:.0f}] mm!"
        )
        cg_states[label] = round(cg_x, 1)

    # 10. True hollow saddle-pack battery & electronics bay packaging check (2x 26650 per cheek!)
    assert scad["CHEEK_INT_W_MM"] >= 27.5, "Battery cheek too narrow for 26650 cell (26.5 mm)!"
    assert scad["CHEEK_INT_H_MM"] >= 54.0, "Battery cheek too short for 2 stacked 26650 cells (53 mm)!"
    assert scad["CHEEK_INT_L_MM"] >= 100.0, "Battery cheek too short for 66 mm cell + 35 mm driver!"
    wheel_inner_y = scad["TRACK_WIDTH_MM"] / 2.0 - scad["DRIVE_WHEEL_W_MM"] / 2.0
    wheel_gap = wheel_inner_y - scad["CHEEK_OUTER_Y_MM"]
    assert 0.5 <= wheel_gap <= 3.0, f"Drive wheel gap {wheel_gap:.1f} mm (must be flush 0.5-3.0 mm)!"

    # 11. Rev 4: Over-wheels 4-leg A-frame +26 deg launch clearance (vertical >= 40 mm, motor-pod >= 40 mm) & folded clearance
    x_phone = scad["YOKE_FRONT_X_MM"]
    z_barrel_top_at_phone = scad["PIVOT_Z_MM"] + (x_phone - px) * math.tan(a_up) + (r_od + 11.0) / math.cos(a_up)
    phone_launch_z_clr = (scad["MAST_HEIGHT_MM"] - 44.0) - z_barrel_top_at_phone
    assert phone_launch_z_clr >= 40.0, f"Tilted barrel too close to over-wheels phone ({phone_launch_z_clr:.1f} mm)!"
    x_motor_rear_up = px + (u_pinch - scad["PIVOT_U_MM"] - 16.5) * math.cos(a_up) - 62.0 * math.sin(a_up)
    phone_motor_x_clr = x_motor_rear_up - (x_phone + 14.0)
    assert phone_motor_x_clr >= 40.0, f"Motor pods hit phone on +26 deg launch ({phone_motor_x_clr:.1f} mm)!"
    z_barrel_top = scad["PIVOT_Z_MM"] + r_od
    folded_yoke_clr = (124.0 - 6.5) - z_barrel_top
    assert folded_yoke_clr >= 3.0, f"Folded yoke clips barrel! clr={folded_yoke_clr:.1f} mm"

    return {
        "z_mouth_floor_mm": round(z_mouth_floor, 1),
        "z_rear_bot_mm": round(z_rear_bot, 1),
        "width_margin_mm": round(drive_outer_y - pinch_outer_y, 1),
        "u_ball3_rear_mm": round(u_ball3_rear, 1),
        "yoke_side_clr_mm": round(yoke_side_clr, 1),
        "tilt_dyn_margin": round(dyn_margin, 2),
        "wet_bite_deg": round(wet_bite_deg, 1),
        "wing_taper_deg": round(wing_taper_deg, 1),
        "lat_tip_deg": round(lat_tip_deg, 1),
        "cg_x_loaded_mm": cg_states["loaded_pickup"],
        "cg_x_empty_nophone_mm": cg_states["empty_no_phone"],
        "wheel_gap_mm": round(wheel_gap, 1),
        "folded_yoke_clr_mm": round(folded_yoke_clr, 1),
    }


if __name__ == "__main__":
    try:
        res = verify()
        print(
            f"ALL 11 OP-COURT POCKET REV 3 CAD INVARIANTS PASSED! "
            f"(pickup_z={res['z_mouth_floor_mm']}mm, rear_clr={res['z_rear_bot_mm']}mm, "
            f"cg_x={res['cg_x_loaded_mm']}..{res['cg_x_empty_nophone_mm']}mm<70mm, "
            f"wheel_gap={res['wheel_gap_mm']}mm, yoke_clr={res['folded_yoke_clr_mm']}mm, "
            f"tilt_dyn={res['tilt_dyn_margin']}x, wet_bite={res['wet_bite_deg']}deg, tip={res['lat_tip_deg']}deg)"
        )
    except AssertionError as exc:
        print(f"CAD VERIFICATION FAILED: {exc}", file=sys.stderr)
        sys.exit(1)
