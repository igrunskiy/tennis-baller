#!/usr/bin/env python3
"""MM-grade physical invariant & spec-parity verifier for ballboy_pocket_3ball.scad."""

import json
import math
import pathlib
import re
import sys

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
SCAD_PATH = REPO_ROOT / "ballboy" / "cad" / "ballboy_pocket_3ball.scad"
SPEC_PATH = REPO_ROOT / "ballboy" / "protocol" / "ballboy_spec.json"


def parse_scad_constants(text: str) -> dict:
    consts = {}
    for m in re.finditer(r"^([A-Z0-9_]+)\s*=\s*([0-9]+(?:\.[0-9]+)?)\s*;", text, re.MULTILINE):
        consts[m.group(1)] = float(m.group(2))
    return consts


def main() -> int:
    scad = parse_scad_constants(SCAD_PATH.read_text(encoding="utf-8"))
    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    hw = spec["hardware"]

    # 1. Spec parity check
    assert int(scad["MAGAZINE_CAPACITY"]) == hw["magazine_capacity"] == 3
    assert abs(scad["BARREL_LEN_MM"] - hw["folded_mm"][0]) < 1e-6
    assert abs(scad["TRACK_WIDTH_MM"] - hw["track_width_mm"]) < 1e-6
    assert abs(scad["LAUNCH_TILT_DEG"] - hw["launch_tilt_deg"]) < 1e-6
    assert abs(scad["MAST_HEIGHT_MM"] - hw["mast_height_mm"]) < 1e-6

    # 2. Bambu Lab X1 Carbon print-bed clearance (all parts <= 245 mm, actual max 145 mm)
    max_part = max(scad["BARREL_HALF_LEN_MM"], scad["FUNNEL_WIDTH_MM"], 140.0)
    assert max_part <= 245.0, f"Part {max_part} mm exceeds X1C 245 mm limit"

    # 3. Wet-ball clearance & spring-gap bite angle (<= 18.5 deg -> pulls wet dew mu=0.35 cleanly)
    wet_ball_mm = 69.5
    assert scad["BARREL_ID_MM"] >= wet_ball_mm + 4.0, "Barrel ID too tight for wet 69.5 mm balls"
    rw = scad["PINCH_WHEEL_DIA_MM"] / 2.0
    rb = wet_ball_mm / 2.0
    yw = scad["PINCH_GAP_WET_MM"] / 2.0 + rw
    dx = math.sqrt(max(0.0, (rw + rb) ** 2 - yw ** 2))
    wet_bite_deg = math.degrees(math.atan2(dx, yw))
    assert wet_bite_deg <= 18.5, f"Wet bite angle {wet_bite_deg:.1f} deg too steep!"

    # 4. +26 deg rear pivot ground clearance (>= 5 mm above court floor)
    r_od = (scad["BARREL_ID_MM"] + 2.0 * scad["BARREL_WALL_MM"]) / 2.0
    ang = math.radians(scad["LAUNCH_TILT_DEG"])
    z_rear_corner = scad["PIVOT_Z_MM"] - scad["PIVOT_U_MM"] * math.sin(ang) - r_od * math.cos(ang)
    assert z_rear_corner >= 5.0, f"Rear barrel corner hits court ({z_rear_corner:.1f} mm)!"

    # 5. DS3218 20 kg tilt servo torque margin (>= 2.0x static margin)
    barrel_mass_kg = 0.629
    lever_m = (172.0 - scad["PIVOT_U_MM"]) / 1000.0
    t_kgcm = (barrel_mass_kg * 9.81 * lever_m) / 0.0981
    assert 20.0 / t_kgcm >= 2.0, f"Tilt servo margin too low ({20.0/t_kgcm:.2f}x)"

    # 6. Lateral static tip margin with iPhone at MAST_HEIGHT_MM (>= 35 deg)
    m_body, z_body = hw["dry_mass_kg"], 0.070
    m_phone, z_phone = 0.21, scad["MAST_HEIGHT_MM"] / 1000.0
    z_cg = (m_body * z_body + m_phone * z_phone) / (m_body + m_phone)
    tip_deg = math.degrees(math.atan2((scad["TRACK_WIDTH_MM"] / 2000.0), z_cg))
    assert tip_deg >= 35.0, f"Lateral tip margin {tip_deg:.1f} deg < 35 deg"

    print(
        f"ALL 6 OP-COURT POCKET CAD INVARIANTS PASSED! "
        f"(max_part={max_part:.0f}mm, wet_bite={wet_bite_deg:.1f}deg, "
        f"rear_clr={z_rear_corner:.1f}mm, tilt_margin={20.0/t_kgcm:.2f}x, tip={tip_deg:.1f}deg)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
