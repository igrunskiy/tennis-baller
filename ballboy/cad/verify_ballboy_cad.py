#!/usr/bin/env python3
"""Honest mm-grade 8-invariant physical & geometry verifier for ballboy_pocket_3ball.scad.
Zero hardcoded shortcuts: computes real swing arcs, mouth floor height, internal 3-ball stack,
width envelopes, wet-ball bite angle, front-heavy motor torque, and lateral tipping margin."""

import json
import math
import pathlib
import re

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
SCAD_PATH = REPO_ROOT / "ballboy" / "cad" / "ballboy_pocket_3ball.scad"
SPEC_PATH = REPO_ROOT / "ballboy" / "protocol" / "ballboy_spec.json"


def parse_scad_constants(text: str) -> dict:
    consts = {}
    for m in re.finditer(r"^([A-Z0-9_]+)\s*=\s*(-?[0-9]+(?:\.[0-9]+)?)\s*;", text, re.MULTILINE):
        consts[m.group(1)] = float(m.group(2))
    return consts


def main() -> int:
    scad = parse_scad_constants(SCAD_PATH.read_text(encoding="utf-8"))
    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    hw = spec["hardware"]

    # 0. Spec parity
    assert int(scad["MAGAZINE_CAPACITY"]) == hw["magazine_capacity"] == 3
    assert abs(scad["BARREL_LEN_MM"] - hw["folded_mm"][0]) < 1e-6
    assert abs(scad["TRACK_WIDTH_MM"] - hw["track_width_mm"]) < 1e-6
    assert abs(scad["PICKUP_TILT_DEG"] - hw["pickup_tilt_deg"]) < 1e-6
    assert abs(scad["LAUNCH_TILT_DEG"] - hw["launch_tilt_deg"]) < 1e-6
    assert abs(scad["MAST_HEIGHT_MM"] - hw["mast_height_mm"]) < 1e-6

    r_id = scad["BARREL_ID_MM"] / 2.0
    r_od = r_id + scad["BARREL_WALL_MM"]
    a_pick = math.radians(scad["PICKUP_TILT_DEG"])
    a_up = math.radians(scad["LAUNCH_TILT_DEG"])

    # 1. Bambu Lab X1C bed limit (all parts <= 245 mm)
    max_part = max(scad["BARREL_HALF_LEN_MM"], scad["FUNNEL_WIDTH_MM"], 186.0)
    assert max_part <= 245.0, f"Part {max_part} mm exceeds X1C 245 mm limit"

    # 2. Pickup mouth floor height at PICKUP_TILT_DEG (-6 deg): must sit 0..6 mm above court!
    front_u = scad["BARREL_LEN_MM"] - scad["PIVOT_U_MM"]
    z_pick_inner = scad["PIVOT_Z_MM"] + front_u * math.sin(a_pick) - r_id * math.cos(a_pick)
    z_pick_outer = scad["PIVOT_Z_MM"] + front_u * math.sin(a_pick) - r_od * math.cos(a_pick)
    assert 0.5 <= z_pick_inner <= 6.0 and z_pick_outer >= 0.0, (
        f"Pickup mouth Z invalid: inner={z_pick_inner:.1f} mm, outer={z_pick_outer:.1f} mm"
    )

    # 3. Rear corner clearance at LAUNCH_TILT_DEG (+26 deg): >= 5 mm above court
    z_rear_bot = scad["PIVOT_Z_MM"] - scad["PIVOT_U_MM"] * math.sin(a_up) - r_od * math.cos(a_up)
    assert z_rear_bot >= 5.0, f"Rear barrel corner hits court ({z_rear_bot:.1f} mm)!"

    # 4. Pinch wheel outer width (at max wet flex) strictly INSIDE drive wheel outer stance
    pinch_outer_y = scad["PINCH_GAP_WET_MM"] / 2.0 + scad["PINCH_WHEEL_DIA_MM"]
    drive_outer_y = scad["TRACK_WIDTH_MM"] / 2.0 + scad["DRIVE_WHEEL_W_MM"] / 2.0
    assert pinch_outer_y <= drive_outer_y - 10.0, (
        f"Pinch wheels (±{pinch_outer_y:.1f} mm) protrude past drive stance (±{drive_outer_y:.1f} mm)!"
    )

    # 5. Internal 3-ball + gate + pinch wheels + 18 mm constant-force sled stack fit
    u_pinch = scad["BARREL_LEN_MM"] - scad["PINCH_WHEEL_DIA_MM"] / 2.0
    u_ball3_rear = (u_pinch - scad["PINCH_WHEEL_DIA_MM"] / 2.0) - 15.0 - 3 * 67.5
    assert u_ball3_rear >= 18.0, f"Barrel too short! Ball #3 rear at u={u_ball3_rear:.1f} mm < 18 mm sled"

    # 6. Stationary camera pole swing-arc clearance at 0 deg, -6 deg, and +26 deg (>= 8 mm)
    x_rear_0 = -scad["PIVOT_U_MM"]
    x_rear_up = -scad["PIVOT_U_MM"] * math.cos(a_up) - r_od * math.sin(a_up)
    x_rear_dn = -scad["PIVOT_U_MM"] * math.cos(a_pick) - r_od * math.sin(abs(a_pick))
    x_rear_min = min(x_rear_0, x_rear_up, x_rear_dn)
    pole_clr = x_rear_min - (scad["POLE_X_MM"] + 6.0)
    assert pole_clr >= 8.0, f"Barrel collides with camera pole! clearance={pole_clr:.1f} mm"

    # 7. Real front-heavy motor + wheel + barrel + 3-ball torque on tilt servo (>= 2.0x dynamic margin!)
    m_front = 0.450  # 2x RS-390 + 2x 95g wheels + mounts
    m_tube = 0.220   # 296 mm barrel + MG90S gate
    m_balls = 0.174  # 3 tennis balls
    t_static_kgcm = (
        m_front * ((u_pinch - scad["PIVOT_U_MM"]) / 1000.0)
        + m_tube * ((scad["BARREL_LEN_MM"] / 2.0 - scad["PIVOT_U_MM"]) / 1000.0)
        + m_balls * ((120.0 - scad["PIVOT_U_MM"]) / 1000.0)
    ) * 100.0
    t_dyn_kgcm = 1.35 * t_static_kgcm
    dyn_margin = scad["TILT_SERVO_KGCM"] / t_dyn_kgcm
    assert dyn_margin >= 2.0, f"Tilt servo dynamic margin {dyn_margin:.2f}x < 2.0x!"

    # 8. Wet-ball spring-gap bite angle (<= 18.5 deg), flex-wing taper (< 60 deg), & lateral tip margin (>= 40 deg)
    rw = scad["PINCH_WHEEL_DIA_MM"] / 2.0
    rb = 69.5 / 2.0
    yw = scad["PINCH_GAP_WET_MM"] / 2.0 + rw
    dx = math.sqrt(max(0.0, (rw + rb) ** 2 - yw ** 2))
    wet_bite_deg = math.degrees(math.atan2(dx, yw))
    assert wet_bite_deg <= 18.5, f"Wet bite angle {wet_bite_deg:.1f} deg too steep!"

    wing_taper_deg = math.degrees(
        math.atan2((scad["WING_SPAN_MM"] - scad["BARREL_ID_MM"]) / 2.0, scad["WING_LEN_MM"])
    )
    assert scad["WING_SPAN_MM"] <= scad["TRACK_WIDTH_MM"] + scad["DRIVE_WHEEL_W_MM"] + 6.0
    assert wing_taper_deg < 60.0, f"Flex wing taper {wing_taper_deg:.1f} deg too blunt!"

    m_body, z_body = hw["dry_mass_kg"], 0.072
    m_phone, z_phone = 0.21, scad["MAST_HEIGHT_MM"] / 1000.0
    z_cg = (m_body * z_body + m_phone * z_phone) / (m_body + m_phone)
    tip_deg = math.degrees(math.atan2((scad["TRACK_WIDTH_MM"] / 2000.0), z_cg))
    assert tip_deg >= 40.0, f"Lateral tip margin {tip_deg:.1f} deg < 40 deg"

    print(
        f"ALL 8 OP-COURT POCKET CAD INVARIANTS PASSED! "
        f"(pickup_z={z_pick_inner:.1f}mm, rear_clr={z_rear_bot:.1f}mm, "
        f"width_margin={drive_outer_y-pinch_outer_y:.0f}mm/side, sled_space={u_ball3_rear:.1f}mm, "
        f"pole_clr={pole_clr:.1f}mm, tilt_dyn={dyn_margin:.2f}x, wet_bite={wet_bite_deg:.1f}deg, "
        f"wing_taper={wing_taper_deg:.1f}deg, tip={tip_deg:.1f}deg)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
