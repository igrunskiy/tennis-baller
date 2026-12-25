#!/usr/bin/env python3
"""Generate 4 crisp vector-to-PNG engineering diagrams for the OP-COURT POCKET Pilot #1 Assembly Manual."""

import pathlib
import subprocess
import tempfile

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "ballboy" / "docs" / "diagrams"
OUT_DIR.mkdir(parents=True, exist_ok=True)

CHROME = "/usr/bin/google-chrome"


def render_svg_to_png(svg_str: str, out_png: pathlib.Path, width: int, height: int) -> None:
    html = f"""<!DOCTYPE html>
<html><head><meta charset="utf-8"><style>
* {{ box-sizing: border-box; margin: 0; padding: 0; }}
html, body {{ width: {width}px; height: {height}px; overflow: hidden; background: #0f172a; font-family: 'DejaVu Sans', Arial, sans-serif; }}
</style></head><body>{svg_str}</body></html>"""
    with tempfile.TemporaryDirectory() as td:
        html_path = pathlib.Path(td) / "diagram.html"
        html_path.write_text(html, encoding="utf-8")
        subprocess.run(
            [
                CHROME,
                "--headless=new",
                "--disable-gpu",
                "--no-sandbox",
                "--hide-scrollbars",
                "--force-device-scale-factor=1.5",
                f"--window-size={width},{height}",
                f"--screenshot={out_png}",
                f"file://{html_path}",
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )


def make_plate_layouts_svg() -> tuple[str, int, int]:
    W, H = 1600, 960
    BED = 245.0
    # 6 Pilot #1 Fast-Track plates (1-color TPU; or split Plate 6 into 2 plates for 2-color TPU!)
    plates = [
        (
            "PLATE 1 — White PETG/ASA",
            "~7.5 hrs | Barrel + Upper Cowls + Brim",
            "#e2e8f0",
            "#334155",
            [
                ("barrel_front*", 0, 0, 102.5, 90.6, True, False),
                ("barrel_rear", 109, 0, 94.0, 94.0, False, False),
                ("cowl_up_L*", 0, 100, 92.5, 92.0, True, False),
                ("cowl_up_R*", 99, 100, 92.5, 92.0, True, False),
                ("sun_brim", 0, 198, 162.0, 43.0, False, False),
            ],
        ),
        (
            "PLATE 2 — White PETG/ASA",
            "~3.0 hrs | Phone Clamp + Lower Cowls",
            "#e2e8f0",
            "#334155",
            [
                ("phone_skeleton", 0, 0, 165.2, 85.5, False, False),
                ("pc_guard (SKIP)", 0, 92, 166.0, 86.0, False, True),
                ("fan_ring (OPT)", 0, 184, 85.2, 54.0, False, True),
                ("cowl_lo_L*", 172, 0, 62.0, 92.0, True, False),
                ("cowl_lo_R*", 172, 98, 62.0, 92.0, True, False),
            ],
        ),
        (
            "PLATE 3 — Charcoal PETG/ASA",
            "~7.0 hrs | Main Base Pod (0 supports)",
            "#475569",
            "#f8fafc",
            [
                ("base_pod (240 x 192 mm)", 0, 0, 240.0, 192.0, False, False),
                ("x_brace x2 (OPT)", 0, 199, 189.0, 10.0, False, True),
                ("x_brace #2 (OPT)", 0, 215, 189.0, 10.0, False, True),
                ("lock_1 (SKIP)", 0, 231, 109.2, 10.0, False, True),
                ("lock_2 (SKIP)", 116, 231, 109.2, 10.0, False, True),
            ],
        ),
        (
            "PLATE 4 — Charcoal PETG/ASA",
            "~1.0 hr | Flat Top Lid (3 mm, 0 supports)",
            "#475569",
            "#f8fafc",
            [
                ("pod_lid_u (240 x 192 mm, 3 mm flat)", 0, 0, 240.0, 192.0, False, False),
            ],
        ),
        (
            "PLATE 5 — Charcoal PETG/ASA",
            "~2.5 hrs | Sled + Adapter + Caps + Keepers",
            "#475569",
            "#f8fafc",
            [
                ("mast_adapter", 0, 0, 130.0, 72.5, False, False),
                ("pusher_sled*", 136, 0, 88.0, 70.0, True, False),
                ("keeper_1*", 0, 79, 56.0, 56.0, True, False),
                ("keeper_2*", 62, 79, 56.0, 56.0, True, False),
                ("cap_1", 126, 79, 36.0, 11.0, False, False),
                ("cap_2", 126, 98, 36.0, 11.0, False, False),
            ],
        ),
        (
            "PLATE 6 — TPU 90A/95A (External Spool!)",
            "~4.5 hrs | All 9 Flex Parts (1 Color) — or split to 2",
            "#f97316",
            "#0f172a",
            [
                ("funnel_tpu", 0, 0, 82.7, 137.0, False, False),
                ("drive_L", 89, 0, 65.0, 65.0, False, False),
                ("drive_R", 160, 0, 65.0, 65.0, False, False),
                ("flywheel_L*", 89, 71, 60.0, 60.0, True, False),
                ("flywheel_R*", 155, 71, 60.0, 60.0, True, False),
                ("wing1_L", 0, 144, 120.7, 6.5, False, False),
                ("wing1_R", 0, 157, 120.7, 6.5, False, False),
                ("wing2_L", 0, 170, 102.4, 6.5, False, False),
                ("wing2_R", 0, 183, 102.4, 6.5, False, False),
            ],
        ),
    ]

    els = []
    els.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">')
    els.append(f'<rect width="{W}" height="{H}" fill="#0f172a"/>')
    # Header
    els.append('<text x="40" y="44" fill="#f8fafc" font-size="25" font-weight="700">OP-COURT POCKET Rev 7.1 — Verified Bambu X1C Print Plates</text>')
    els.append('<text x="40" y="72" fill="#94a3b8" font-size="14.5">Exact 245 × 245 mm usable bed packing (≥ 6 mm clearance)  •  6 plates (1-color TPU) or 7 plates (2-color TPU)  •  ~25.5 hrs print time</text>')

    # Legend (clean right side, zero overlap)
    els.append('<rect x="1030" y="25" width="18" height="18" rx="3" fill="none" stroke="#f59e0b" stroke-width="3" stroke-dasharray="5,3"/>')
    els.append('<text x="1056" y="39" fill="#fbbf24" font-size="14" font-weight="700">* = Day-1 3-Hr Bench Test</text>')
    els.append('<rect x="1310" y="25" width="18" height="18" rx="3" fill="#1e293b" stroke="#64748b" stroke-width="2" stroke-dasharray="4,3"/>')
    els.append('<text x="1336" y="39" fill="#94a3b8" font-size="14">Skip for Early Pilot #1</text>')

    card_w, card_h = 490, 405
    scale = 1.24  # 245 mm * 1.24 = 303.8 px
    bed_px = BED * scale

    for idx, (title, sub, fill_col, txt_col, parts) in enumerate(plates):
        col = idx % 3
        row = idx // 3
        cx = 40 + col * 515
        cy = 100 + row * 420
        els.append(f'<rect x="{cx}" y="{cy}" width="{card_w}" height="{card_h}" rx="12" fill="#1e293b" stroke="#334155" stroke-width="2"/>')
        els.append(f'<text x="{cx+16}" y="{cy+28}" fill="#f8fafc" font-size="17" font-weight="700">{title}</text>')
        els.append(f'<text x="{cx+16}" y="{cy+48}" fill="#94a3b8" font-size="13">{sub}</text>')

        bx = cx + (card_w - bed_px) / 2
        by = cy + 62
        # Bed grid
        els.append(f'<rect x="{bx:.1f}" y="{by:.1f}" width="{bed_px:.1f}" height="{bed_px:.1f}" rx="6" fill="#0b1220" stroke="#475569" stroke-width="2"/>')
        for g in range(50, 245, 50):
            gp = g * scale
            els.append(f'<line x1="{bx+gp:.1f}" y1="{by:.1f}" x2="{bx+gp:.1f}" y2="{by+bed_px:.1f}" stroke="#1e293b" stroke-width="1"/>')
            els.append(f'<line x1="{bx:.1f}" y1="{by+gp:.1f}" x2="{bx+bed_px:.1f}" y2="{by+gp:.1f}" stroke="#1e293b" stroke-width="1"/>')
        els.append(f'<text x="{bx+bed_px-4:.1f}" y="{by+bed_px+16:.1f}" text-anchor="end" fill="#64748b" font-size="11">245 × 245 mm usable X1C bed</text>')

        for name, px, py, pw, ph, bench, skip in parts:
            rx = bx + px * scale
            ry = by + py * scale
            rw = pw * scale
            rh = ph * scale
            if skip:
                els.append(f'<rect x="{rx:.1f}" y="{ry:.1f}" width="{rw:.1f}" height="{rh:.1f}" rx="4" fill="#1e293b" stroke="#64748b" stroke-width="1.5" stroke-dasharray="4,3" opacity="0.8"/>')
                tcol = "#94a3b8"
            else:
                stroke = "#f59e0b" if bench else "#0ea5e9"
                sw = "2.5" if bench else "1.4"
                dash = ' stroke-dasharray="5,3"' if bench else ""
                els.append(f'<rect x="{rx:.1f}" y="{ry:.1f}" width="{rw:.1f}" height="{rh:.1f}" rx="4" fill="{fill_col}" stroke="{stroke}" stroke-width="{sw}"{dash} opacity="0.92"/>')
                tcol = txt_col
            if rh >= 16 and rw >= 38:
                fs = 11 if rw >= 80 else 9.5
                els.append(f'<text x="{rx+rw/2:.1f}" y="{ry+rh/2+4:.1f}" text-anchor="middle" fill="{tcol}" font-size="{fs}" font-weight="700">{name}</text>')
            else:
                els.append(f'<text x="{rx+rw+5:.1f}" y="{ry+rh/2+3.5:.1f}" fill="#cbd5e1" font-size="9.5">{name}</text>')

    els.append('</svg>')
    return "\n".join(els), W, H


def make_mechanical_diagram_svg() -> tuple[str, int, int]:
    W, H = 1600, 940
    els = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">']
    els.append(f'<rect width="{W}" height="{H}" fill="#0f172a"/>')
    els.append('<text x="40" y="46" fill="#f8fafc" font-size="28" font-weight="700">OP-COURT POCKET Rev 7.1 — Mechanical Assembly &amp; Cut Guide (Pilot #1 Fast-Track)</text>')
    els.append('<text x="40" y="74" fill="#94a3b8" font-size="16">Side-section view showing every motor, belt, pushrod, and fastener  •  Rigid mast bolts straight up for Pilot #1 (skip folding hinges for faster build!)</text>')

    # Left panel: Side Cutaway (exact proportions!)
    els.append('<rect x="40" y="96" width="980" height="585" rx="14" fill="#1e293b" stroke="#334155" stroke-width="2"/>')
    els.append('<text x="64" y="128" fill="#38bdf8" font-size="18" font-weight="700">1. SIDE CUTAWAY — DRIVE, TILT LINKAGE, BARREL &amp; PHONE MAST</text>')

    # Ground line
    gy = 610
    els.append(f'<line x1="80" y1="{gy}" x2="980" y2="{gy}" stroke="#38bdf8" stroke-width="2.5" stroke-dasharray="8,6"/>')
    els.append(f'<text x="975" y="{gy+22}" text-anchor="end" fill="#38bdf8" font-size="13">COURT SURFACE (Z = 0 mm)</text>')

    # Coordinate mapper: world X in [-160..+360], Z in [0..360] -> svg
    def sx(wx): return 320 + wx * 1.45
    def sz(wz): return gy - wz * 1.35

    # Base pod (X=-122..+118, Z=12..94)
    els.append(f'<rect x="{sx(-122):.1f}" y="{sz(94):.1f}" width="{240*1.45:.1f}" height="{82*1.35:.1f}" rx="10" fill="#334155" stroke="#94a3b8" stroke-width="2"/>')
    # Pod lid (Z=94..97)
    els.append(f'<rect x="{sx(-122):.1f}" y="{sz(98):.1f}" width="{240*1.45:.1f}" height="6" rx="2" fill="#64748b"/>')

    # Rear CY-16A steel ball caster (X=-100, Z=8, Ø16)
    els.append(f'<circle cx="{sx(-100):.1f}" cy="{sz(8):.1f}" r="{8*1.4:.1f}" fill="#cbd5e1" stroke="#475569" stroke-width="2"/>')
    els.append(f'<rect x="{sx(-114):.1f}" y="{sz(18):.1f}" width="{28*1.45:.1f}" height="10" rx="2" fill="#94a3b8"/>')

    # Front direct-drive wheel (X=+100, Z=32.5, Ø65)
    els.append(f'<circle cx="{sx(100):.1f}" cy="{sz(32.5):.1f}" r="{32.5*1.4:.1f}" fill="#0f172a" stroke="#f97316" stroke-width="4"/>')
    els.append(f'<circle cx="{sx(100):.1f}" cy="{sz(32.5):.1f}" r="11" fill="#f97316"/>')

    # DS3218 Servo inside rear bay (X=-101, Z=64) + 66.0 mm adjustable RC turnbuckle to barrel lever
    els.append(f'<rect x="{sx(-116):.1f}" y="{sz(82):.1f}" width="44" height="44" rx="4" fill="#0284c7" stroke="#7dd3fc" stroke-width="2"/>')
    els.append(f'<text x="{sx(-101):.1f}" y="{sz(62):.1f}" text-anchor="middle" fill="#ffffff" font-size="11" font-weight="700">DS3218</text>')
    # Barrel (drawn at 0 deg Park for clarity, u=0..310, pivot at X=-16, Z=82.5, u=50 -> X=-66..+244)
    bx0, bx1 = sx(-66), sx(244)
    bz_top, bz_bot = sz(82.5 + 39), sz(82.5 - 39)
    els.append(f'<rect x="{bx0:.1f}" y="{bz_top:.1f}" width="{bx1-bx0:.1f}" height="{bz_bot-bz_top:.1f}" rx="8" fill="#f1f5f9" stroke="#64748b" stroke-width="2.5" opacity="0.93"/>')
    # 3 Tennis balls inside barrel!
    for u_b in (58, 125, 192):
        wx_b = -66 + u_b
        els.append(f'<circle cx="{sx(wx_b):.1f}" cy="{sz(82.5):.1f}" r="{33.5*1.35:.1f}" fill="#bef264" stroke="#65a30d" stroke-width="2.5"/>')
    # Pivot trunnion
    els.append(f'<circle cx="{sx(-16):.1f}" cy="{sz(82.5):.1f}" r="9" fill="#f97316" stroke="#0f172a" stroke-width="2"/>')
    # 66 mm RC turnbuckle pushrod connecting servo (-101, 64) to barrel lever (-44, 48.5)
    els.append(f'<line x1="{sx(-101):.1f}" y1="{sz(64):.1f}" x2="{sx(-44):.1f}" y2="{sz(48.5):.1f}" stroke="#fbbf24" stroke-width="5" stroke-linecap="round"/>')
    els.append(f'<circle cx="{sx(-101):.1f}" cy="{sz(64):.1f}" r="4.5" fill="#fef08a"/>')
    els.append(f'<circle cx="{sx(-44):.1f}" cy="{sz(48.5):.1f}" r="4.5" fill="#fef08a"/>')

    # Spine rod + motorized pusher sled + 528 mm GT2 belt along top of barrel
    els.append(f'<line x1="{sx(-62):.1f}" y1="{sz(131):.1f}" x2="{sx(242):.1f}" y2="{sz(131):.1f}" stroke="#cbd5e1" stroke-width="6" stroke-linecap="round"/>')
    els.append(f'<line x1="{sx(-56):.1f}" y1="{sz(139):.1f}" x2="{sx(188):.1f}" y2="{sz(139):.1f}" stroke="#f97316" stroke-width="3.5" stroke-dasharray="6,3"/>')
    # Pusher sled
    els.append(f'<rect x="{sx(-54):.1f}" y="{sz(146):.1f}" width="46" height="58" rx="5" fill="#475569" stroke="#f97316" stroke-width="2.5"/>')
    # Sled motor + pulley
    els.append(f'<circle cx="{sx(188):.1f}" cy="{sz(135):.1f}" r="12" fill="#334155" stroke="#f97316" stroke-width="2.5"/>')

    # Inverted RS-390 + 132 mm GT2 belt + Spokes flywheel (u=224 & 274 -> X=158 & 208)
    els.append(f'<rect x="{sx(144):.1f}" y="{sz(106):.1f}" width="40" height="62" rx="5" fill="#1e293b" stroke="#94a3b8" stroke-width="2"/>')
    els.append(f'<text x="{sx(158):.1f}" y="{sz(80):.1f}" text-anchor="middle" fill="#e2e8f0" font-size="10" font-weight="700">RS-390</text>')
    els.append(f'<rect x="{sx(152):.1f}" y="{sz(116):.1f}" width="84" height="10" rx="4" fill="#f97316"/>')
    # Flywheel
    els.append(f'<rect x="{sx(196):.1f}" y="{sz(114):.1f}" width="34" height="72" rx="6" fill="#0f172a" stroke="#f97316" stroke-width="2.5"/>')
    # Funnel + flared ski-tip wing
    els.append(f'<polygon points="{sx(244):.1f},{sz(118):.1f} {sx(265):.1f},{sz(126):.1f} {sx(265):.1f},{sz(38):.1f} {sx(244):.1f},{sz(46):.1f}" fill="#f97316" opacity="0.9"/>')
    els.append(f'<polygon points="{sx(244):.1f},{sz(62):.1f} {sx(340):.1f},{sz(36):.1f} {sx(340):.1f},{sz(14):.1f} {sx(244):.1f},{sz(34):.1f}" fill="#fb923c" stroke="#c2410c" stroke-width="2"/>')

    # Rigid Pilot #1 Mast (rear leg -74..+60, front leg +66..+60, top Z=222)
    els.append(f'<line x1="{sx(-74):.1f}" y1="{sz(102):.1f}" x2="{sx(60):.1f}" y2="{sz(222):.1f}" stroke="#cbd5e1" stroke-width="8" stroke-linecap="round"/>')
    els.append(f'<line x1="{sx(66):.1f}" y1="{sz(102):.1f}" x2="{sx(60):.1f}" y2="{sz(222):.1f}" stroke="#cbd5e1" stroke-width="8" stroke-linecap="round"/>')
    # Phone + Rev Z14d white skeleton holder + sun brim
    els.append(f'<rect x="{sx(52):.1f}" y="{sz(315):.1f}" width="24" height="110" rx="5" fill="#0f172a" stroke="#f8fafc" stroke-width="3.5"/>')
    els.append(f'<rect x="{sx(40):.1f}" y="{sz(324):.1f}" width="64" height="8" rx="3" fill="#f8fafc"/>')

    # Crisp Callout Labels with leader lines
    callouts = [
        (sx(72), sz(315), 550, 175, "Rev Z14d Phone Clamp + Sun Brim (1-sec snap-latch)"),
        (sx(-10), sz(162), 85, 220, "Rigid Mast for Pilot #1 (2x 185 + 2x 121 mm aluminum)"),
        (sx(50), sz(135), 455, 255, "306 mm Spine + 528 mm GT2 Belt + Pusher Sled"),
        (sx(210), sz(114), 535, 310, "Weighted Flywheels (18x M8 ea) + 132 mm GT2 + RS-390"),
        (sx(305), sz(30), 625, 560, "Orange TPU Funnel + 248 mm Flared Wings"),
        (sx(100), sz(20), 430, 658, "Direct-Drive Front Wheels (2x JGA25-370 1000 RPM, 0 bevels!)"),
        (sx(-100), sz(8), 85, 658, "CY-16A Steel Rear Caster"),
        (sx(-75), sz(56), 85, 452, "DS3218 20kg Servo + 66.0 mm Adjustable RC Turnbuckle (-8° / 0° / +26°)"),
    ]
    for tx, ty, lx, ly, label in callouts:
        els.append(f'<line x1="{tx:.1f}" y1="{ty:.1f}" x2="{lx:.1f}" y2="{ly:.1f}" stroke="#fbbf24" stroke-width="1.5" stroke-dasharray="3,2"/>')
        els.append(f'<circle cx="{tx:.1f}" cy="{ty:.1f}" r="3.5" fill="#fbbf24"/>')
        els.append(f'<rect x="{lx-6:.1f}" y="{ly-16:.1f}" width="{len(label)*7.2+14:.1f}" height="24" rx="5" fill="#0f172a" stroke="#475569" stroke-width="1"/>')
        els.append(f'<text x="{lx+2:.1f}" y="{ly:.1f}" fill="#f8fafc" font-size="12.5" font-weight="700">{label}</text>')

    # Right Top Panel: 1-Rod Cut Guide
    els.append('<rect x="1040" y="96" width="520" height="275" rx="14" fill="#1e293b" stroke="#334155" stroke-width="2"/>')
    els.append('<text x="1064" y="128" fill="#38bdf8" font-size="18" font-weight="700">2. SINGLE Ø6 mm × 1.2 m ROD CUT GUIDE</text>')
    els.append('<text x="1064" y="152" fill="#94a3b8" font-size="13">Tip: Use Ø6 mm Aluminum rod + mini tubing cutter (zero fiberglass dust!)</text>')
    cuts = [
        ("1× Spine Rod", 306, "#f97316"),
        ("2× Rear Mast", 185, "#38bdf8"),
        ("2× Rear Mast #2", 185, "#38bdf8"),
        ("2× Front Mast", 121, "#a78bfa"),
        ("2× Front Mast #2", 121, "#a78bfa"),
        ("Spare", 282, "#334155"),
    ]
    rx = 1064
    ry = 185
    tot_w = 472.0
    for lbl, mm, col in cuts:
        cw = (mm / 1200.0) * tot_w
        els.append(f'<rect x="{rx:.1f}" y="{ry}" width="{cw-2:.1f}" height="38" rx="4" fill="{col}" stroke="#0f172a" stroke-width="1.5"/>')
        els.append(f'<text x="{rx+cw/2:.1f}" y="{ry+24}" text-anchor="middle" fill="#0f172a" font-size="11" font-weight="700">{mm}</text>')
        rx += cw
    els.append('<text x="1064" y="255" fill="#f8fafc" font-size="13.5" font-weight="700">Total Used: 918 mm  |  Leftover Spare: 282 mm</text>')
    els.append('<text x="1064" y="282" fill="#cbd5e1" font-size="13">•  1× 306 mm  — Barrel top pusher-sled guide rail</text>')
    els.append('<text x="1064" y="305" fill="#cbd5e1" font-size="13">•  2× 185 mm  — Left &amp; right rear mast legs</text>')
    els.append('<text x="1064" y="328" fill="#cbd5e1" font-size="13">•  2× 121 mm  — Left &amp; right front mast legs</text>')
    els.append('<text x="1064" y="354" fill="#fbbf24" font-size="13" font-weight="700">+ Tilt Pushrod: Screw $2 M2 RC Turnbuckle to 66.0 mm exact!</text>')

    # Right Bottom Panel: Flywheel Assembly (Zero-Epoxy Fast Pilot Tip!)
    els.append('<rect x="1040" y="390" width="520" height="291" rx="14" fill="#1e293b" stroke="#334155" stroke-width="2"/>')
    els.append('<text x="1064" y="422" fill="#38bdf8" font-size="18" font-weight="700">3. WEIGHTED FLYWHEEL STACK (×2 WHEELS)</text>')
    # Draw wheel cross-section circle w/ 6 hex pockets
    fcx, fcy = 1170, 545
    els.append(f'<circle cx="{fcx}" cy="{fcy}" r="88" fill="#0f172a" stroke="#f97316" stroke-width="5"/>')
    els.append(f'<circle cx="{fcx}" cy="{fcy}" r="22" fill="#334155" stroke="#cbd5e1" stroke-width="2.5"/>')
    els.append(f'<text x="{fcx}" y="{fcy+4}" text-anchor="middle" fill="#f8fafc" font-size="11" font-weight="700">Ø8 D</text>')
    import math
    for k in range(6):
        ang = math.radians(k * 60)
        px = fcx + 56 * math.cos(ang)
        py = fcy + 56 * math.sin(ang)
        els.append(f'<circle cx="{px:.1f}" cy="{py:.1f}" r="16" fill="#94a3b8" stroke="#f8fafc" stroke-width="2"/>')
        els.append(f'<text x="{px:.1f}" y="{py+4:.1f}" text-anchor="middle" fill="#0f172a" font-size="10" font-weight="700">3×M8</text>')
    els.append('<text x="1285" y="472" fill="#f8fafc" font-size="14" font-weight="700">Per Wheel (93.6 g steel):</text>')
    els.append('<text x="1285" y="498" fill="#cbd5e1" font-size="13">1. Press 3 stacked M8 steel hex</text>')
    els.append('<text x="1285" y="518" fill="#cbd5e1" font-size="13">   nuts into each of 6 pockets.</text>')
    els.append('<text x="1285" y="546" fill="#cbd5e1" font-size="13">2. Pilot #1 shortcut: wrap 1 thin</text>')
    els.append('<text x="1285" y="566" fill="#cbd5e1" font-size="13">   strip of tape around nut stack</text>')
    els.append('<text x="1285" y="586" fill="#cbd5e1" font-size="13">   for snug fit (ZERO epoxy wait!)</text>')
    els.append('<text x="1285" y="614" fill="#cbd5e1" font-size="13">3. Bolt sleeve_keeper_ring (3x M3)</text>')
    els.append('<text x="1285" y="634" fill="#cbd5e1" font-size="13">   to lock all 18 nuts solidly.</text>')
    els.append('<text x="1285" y="662" fill="#fbbf24" font-size="13" font-weight="700">4. Glue 2x Ø4 magnets 180° apart!</text>')

    # Bottom Strip: Pilot #1 vs Phase-2 Fast-Track Strip
    els.append('<rect x="40" y="700" width="1520" height="210" rx="14" fill="#1e293b" stroke="#f59e0b" stroke-width="2"/>')
    els.append('<text x="64" y="734" fill="#fbbf24" font-size="19" font-weight="700">4. PILOT #1 FAST-TRACK DECISIONS (HOW WE CUT BUILD TIME FROM ~12 HRS → ~5 HRS)</text>')
    cols = [
        ("SKIP FOR PILOT #1 (Add Later!)", "#94a3b8", [
            "• Folding mast hinges — bolt/zip-tie mast rigid upright",
            "• 3-LED bar, 85 dB piezo buzzer & rear Pause button",
            "• 5010 phone cooling fan (fine for cool test sessions)",
            "• Optional 3 mm clear polycarbonate phone guard",
        ]),
        ("SWAP TO ZERO-SOLDER (+$12)", "#38bdf8", [
            "• $3 ESP32 30-pin screw-terminal breakout shield",
            "• $10 MDD3A screw-terminal drive board (manual test btns!)",
            "• $1.50 pre-made 5:1 voltage sensor module (no resistors)",
            "• $4 pack of Wago 221 lever-nuts for 11.1 V / GND bus",
        ]),
        ("KEEP 100% UNCHANGED (CRITICAL)", "#4ade80", [
            "• Spot-welded 3S 18650 XT60 pack + 15 A fuse + rocker E-stop",
            "• XY-160D dual launcher driver (Motor B leads reversed!)",
            "• Motorized 528 mm GT2 pusher sled + KW11 home switch",
            "• Intake IR + Exit IR + Hall speed tach (required by FW)",
        ]),
    ]
    for i, (head, hcol, lines) in enumerate(cols):
        x0 = 64 + i * 500
        els.append(f'<text x="{x0}" y="768" fill="{hcol}" font-size="15" font-weight="700">{head}</text>')
        for j, ln in enumerate(lines):
            els.append(f'<text x="{x0}" y="{796 + j*26}" fill="#e2e8f0" font-size="13.5">{ln}</text>')

    els.append('</svg>')
    return "\n".join(els), W, H


def make_wiring_schematic_svg() -> tuple[str, int, int]:
    W, H = 1600, 960
    els = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">']
    els.append(f'<rect width="{W}" height="{H}" fill="#0f172a"/>')
    els.append('<text x="40" y="46" fill="#f8fafc" font-size="28" font-weight="700">OP-COURT POCKET Rev 7.1 — Zero-Solder Pilot #1 Wiring &amp; Power Bus Schematic</text>')
    els.append('<text x="40" y="74" fill="#94a3b8" font-size="16">Wago 221 lever-nuts + screw terminals cut wiring time from ~4.5 hrs → ~1.0 hr  •  Verify 5.00 V &amp; 6.00 V with multimeter BEFORE connecting ESP32!</text>')

    def box(x, y, w, h, title, lines, border="#38bdf8", fill="#1e293b", tcol="#f8fafc", dash=""):
        d = f' stroke-dasharray="{dash}"' if dash else ""
        els.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="10" fill="{fill}" stroke="{border}" stroke-width="2.5"{d}/>')
        els.append(f'<text x="{x+14}" y="{y+26}" fill="{tcol}" font-size="15" font-weight="700">{title}</text>')
        for i, ln in enumerate(lines):
            els.append(f'<text x="{x+14}" y="{y+48+i*20}" fill="#cbd5e1" font-size="12.5">{ln}</text>')

    # TOP ROW: POWER CHAIN
    box(40, 105, 225, 118, "3S 18650 XT60 Pack", ["Spot-welded 11.1 V nom", "3000 mAh / 20 A BMS", "(NO spring tray!)"], border="#ef4444", tcol="#fca5a5")
    box(305, 105, 200, 118, "Safety Chain", ["15 A Mini Blade Fuse", "→ Main Rocker E-Stop", "(20 AWG silicone wire)"], border="#f59e0b", tcol="#fcd34d")
    box(545, 105, 265, 118, "Wago 221 Lever-Nut Bus", ["1× 5-port Wago = +11.1 V", "1× 5-port Wago = GND", "Snap wires in — ZERO solder!"], border="#ef4444", fill="#2b161b", tcol="#fca5a5")

    # Power arrows
    els.append('<line x1="265" y1="164" x2="305" y2="164" stroke="#ef4444" stroke-width="5"/>')
    els.append('<line x1="505" y1="164" x2="545" y2="164" stroke="#ef4444" stroke-width="5"/>')

    # Power consumers (right side of top + middle row)
    box(860, 105, 330, 118, "6 V 5 A Servo Buck", ["Input: +11.1 V / GND from Wago", "CHECK 6.00 V ON MULTIMETER!", "Feeds DS3218 Tilt Servo ONLY"], border="#f59e0b", tcol="#fcd34d")
    box(1225, 105, 335, 118, "5 V 3 A Logic Buck", ["Input: +11.1 V / GND from Wago", "CHECK 5.00 V ON MULTIMETER!", "Feeds ESP32 VIN + IR / Hall Sensors"], border="#22c55e", tcol="#86efac")
    els.append('<line x1="810" y1="145" x2="860" y2="145" stroke="#ef4444" stroke-width="4"/>')
    els.append('<path d="M 810 145 L 835 145 L 835 92 L 1390 92 L 1390 105" fill="none" stroke="#ef4444" stroke-width="3.5"/>')

    # MIDDLE ROW: MOTOR DRIVERS & ACTUATORS
    box(40, 275, 360, 175, "XY-160D Dual Launcher Driver ($7)", [
        "Power: +11.1 V / GND (screw terminals)",
        "Out A → Left RS-390 pinch motor",
        "Out B → Right RS-390 (FLIP + / − LEADS!)",
        "Logic: ENA=GPIO 13, ENB=GPIO 32",
        "Phase: IN1/IN3=GPIO 16, IN2/IN4=GPIO 33",
        "Zero soldering — screw terminals!",
    ], border="#f97316", tcol="#fdba74")

    box(435, 275, 360, 175, "MDD3A Dual Wheel Driver ($10 Pilot)", [
        "Power: +11.1 V / GND (screw terminals)",
        "Out A → Left JGA25-370 1000 RPM",
        "Out B → Right JGA25-370 1000 RPM",
        "Logic: Left=GPIO 25/26, Right=GPIO 27/14",
        "Built-in manual test buttons on board!",
        "(Or 2x DRV8871 w/ 29 kΩ R_ILIM)",
    ], border="#38bdf8", tcol="#7dd3fc")

    box(830, 275, 355, 175, "DRV8871 Sled Driver ($2.50)", [
        "Power: +11.1 V / GND from Wago",
        "Out → JGA25-370 300 RPM sled motor",
        "Logic: IN1=GPIO 18, IN2=GPIO 4",
        "R_ILIM = 120 kΩ (~0.53 A / 32 N cap)",
        "(Only 1 tiny board to solder!)",
    ], border="#a78bfa", tcol="#ddd6fe")

    box(1220, 275, 340, 175, "DS3218 20kg Tilt Servo ($10)", [
        "Power: 6.00 V + GND from 6V Buck",
        "Signal: GPIO 17 (50 Hz PWM)",
        "Angles: -8° Pickup / 0° Park / +26° Toss",
        "Link: 66.0 mm adjustable RC turnbuckle",
        "Attach horn ONLY at 0° Park!",
    ], border="#f59e0b", tcol="#fcd34d")

    # Red +11.1V drop lines from Wago bus to drivers
    els.append('<path d="M 675 223 L 675 250 L 220 250 L 220 275" fill="none" stroke="#ef4444" stroke-width="3.5"/>')
    els.append('<path d="M 615 250 L 615 275" fill="none" stroke="#ef4444" stroke-width="3.5"/>')
    els.append('<path d="M 675 250 L 1005 250 L 1005 275" fill="none" stroke="#ef4444" stroke-width="3.5"/>')
    # 6V drop line from 6V buck to DS3218
    els.append('<path d="M 1025 223 L 1025 245 L 1390 245 L 1390 275" fill="none" stroke="#f59e0b" stroke-width="3.5"/>')

    # BOTTOM CENTER: ESP32 SCREW-TERMINAL BREAKOUT SHIELD
    els.append('<rect x="330" y="510" width="660" height="395" rx="14" fill="#0b1220" stroke="#22c55e" stroke-width="3"/>')
    els.append('<text x="660" y="543" text-anchor="middle" fill="#86efac" font-size="17" font-weight="700">ESP32-WROOM-32 + $3 SCREW-TERMINAL BREAKOUT SHIELD</text>')
    els.append('<text x="660" y="566" text-anchor="middle" fill="#94a3b8" font-size="12.5">Powered by 5.00 V Buck → VIN &amp; GND  •  All GND rails tied together (common ground!)</text>')

    left_pins = [
        ("GPIO 25", "Drive Left IN1 (MDD3A)", "#38bdf8"),
        ("GPIO 26", "Drive Left IN2 (MDD3A)", "#38bdf8"),
        ("GPIO 27", "Drive Right IN1 (MDD3A)", "#38bdf8"),
        ("GPIO 14", "Drive Right IN2 (MDD3A)", "#38bdf8"),
        ("GPIO 13", "Launcher ENA PWM (XY-160D)", "#f97316"),
        ("GPIO 16", "Launcher IN1/IN3 Dir", "#f97316"),
        ("GPIO 32", "Launcher ENB PWM (XY-160D)", "#f97316"),
        ("GPIO 33", "Launcher IN2/IN4 Dir", "#f97316"),
        ("GPIO 17", "DS3218 Tilt Servo Signal", "#f59e0b"),
    ]
    right_pins = [
        ("GPIO 18", "Pusher Sled IN1 (DRV8871)", "#a78bfa"),
        ("GPIO 4",  "Pusher Sled IN2 (DRV8871)", "#a78bfa"),
        ("GPIO 35", "KW11 Sled Home (+10k to 3.3V!)", "#f472b6"),
        ("GPIO 22", "Intake IR Beam (ball count)", "#4ade80"),
        ("GPIO 19", "Exit IR Beam (sled brake)", "#4ade80"),
        ("GPIO 21", "SS41 Hall Wheel Tach (2 PPR)", "#4ade80"),
        ("GPIO 34", "5:1 Battery Voltage Sensor", "#fbbf24"),
        ("GPIO 23", "Phase-2: 5010 Phone Fan", "#64748b"),
        ("GPIO 5/15/36", "Phase-2: LED / Piezo / Btn", "#64748b"),
    ]
    for i, (pin, desc, col) in enumerate(left_pins):
        py = 595 + i * 32
        els.append(f'<rect x="352" y="{py}" width="84" height="24" rx="4" fill="{col}"/>')
        els.append(f'<text x="394" y="{py+16}" text-anchor="middle" fill="#0f172a" font-size="12" font-weight="700">{pin}</text>')
        els.append(f'<text x="446" y="{py+16}" fill="#e2e8f0" font-size="13">{desc}</text>')

    for i, (pin, desc, col) in enumerate(right_pins):
        py = 595 + i * 32
        els.append(f'<rect x="665" y="{py}" width="96" height="24" rx="4" fill="{col}"/>')
        els.append(f'<text x="713" y="{py+16}" text-anchor="middle" fill="#0f172a" font-size="11.5" font-weight="700">{pin}</text>')
        tcol = "#94a3b8" if col == "#64748b" else "#e2e8f0"
        els.append(f'<text x="771" y="{py+16}" fill="{tcol}" font-size="13">{desc}</text>')

    # BOTTOM LEFT: 4 REQUIRED SENSORS
    box(40, 510, 260, 395, "4 Required Pilot Sensors", [
        "1. KW11 Home Switch (GPIO 35)",
        "   NO/COM to GND + 10k to 3.3V",
        "",
        "2. Intake IR Beam (GPIO 22)",
        "   5V/GND + OUT -> GPIO 22",
        "   Counts balls entering tube",
        "",
        "3. Exit IR Beam (GPIO 19)",
        "   5V/GND + OUT -> GPIO 19",
        "   Brakes sled after Ball #1!",
        "",
        "4. SS41 Hall Tach (GPIO 21)",
        "   5V/GND + OUT -> GPIO 21",
        "   Reads 2 magnets on flywheel",
        "",
        "5. 5:1 Voltage Module (GPIO 34)",
        "   Screw-in Vbat/GND -> S pin",
        "   (Replaces 56k/10k solder!)",
    ], border="#4ade80", tcol="#86efac")

    # BOTTOM RIGHT: SKIP FOR PILOT #1 (PHASE 2)
    box(1020, 510, 540, 200, "SKIP FOR PILOT #1 — ADD IN PHASE 2 (SAVES ~2 HRS!)", [
        "• 5010 Phone Cooling Fan (GPIO 23) — skip for cool pilot tests",
        "• 3-LED Status Bar (GPIO 5) — use phone/Watch screen first",
        "• 85 dB Active Piezo (GPIO 15) — grille already printed!",
        "• Rear 12 mm Pause Button (GPIO 36) — use main E-stop first",
        "All shell cutouts are ALREADY printed — zero reprinting later!",
    ], border="#64748b", fill="#141c2c", tcol="#94a3b8", dash="6,4")

    # CRITICAL BENCH SAFETY BOX
    box(1020, 730, 540, 175, "3 MUST-CHECK RULES BEFORE FIRST POWER-ON", [
        "1. MULTIMETER FIRST: Measure 5.00 V & 6.00 V before plugging in ESP32/servo.",
        "2. FLIP MOTOR B LEADS on XY-160D so BOTH flywheels throw balls OUTWARD.",
        "3. TEST NO-BALL FIRST: Verify Close Roll (1,800 RPM) spins outward and",
        "   sled stops cleanly on KW11 switch before feeding a real tennis ball!",
        "4. COMMON GROUND: Battery GND, both bucks, drivers, and ESP32 GND tied!",
    ], border="#ef4444", fill="#2b161b", tcol="#fca5a5")

    els.append('</svg>')
    return "\n".join(els), W, H


def make_timeline_svg() -> tuple[str, int, int]:
    W, H = 1600, 760
    els = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">']
    els.append(f'<rect width="{W}" height="{H}" fill="#0f172a"/>')
    els.append('<text x="40" y="46" fill="#f8fafc" font-size="27" font-weight="700">Work-Hour Estimate — Pilot #1 Fast-Track (~5.0 hrs) vs. Full Solder Build (~12.5 hrs)</text>')
    els.append('<text x="40" y="74" fill="#94a3b8" font-size="15.5">Hands-on human bench time only (unattended 3D printing runs overnight across 5–6 Bambu X1C plates = ~24–26 hrs printer time)</text>')

    stages = [
        ("1. Rod Cuts, Inserts & Prep",            1.5, 0.5, "Aluminum rod + tubing cutter + $2 RC turnbuckle (no wire bending)"),
        ("2. Weighted Flywheels (×2)",             1.8, 0.6, "Snug tape-wrap press-fit M8 nuts + keeper rings (no epoxy wait)"),
        ("3. 3-Ball Barrel, Belts & Sled",         2.2, 1.3, "Bolt barrel, 132 & 528 mm GT2 belts, inverted RS-390s & sensors"),
        ("4. Base Pod, Wheels & Tilt Servo",       1.5, 0.7, "Transverse direct-drive wheels (0 bevels), CY-16A caster, DS3218"),
        ("5. Electronics & Wiring",                4.0, 1.1, "Wago 221 lever-nuts + ESP32 screw shield + MDD3A + skip Phase-2"),
        ("6. Rigid Mast, Flash & Smoke Test",      1.5, 0.8, "Bolt mast rigid upright, snap phone holder, flash FW & test"),
    ]

    # Left chart
    els.append('<rect x="40" y="100" width="1520" height="450" rx="14" fill="#1e293b" stroke="#334155" stroke-width="2"/>')
    # Legend (plenty of spacing!)
    els.append('<rect x="860" y="118" width="18" height="14" rx="3" fill="#475569"/>')
    els.append('<text x="886" y="130" fill="#94a3b8" font-size="13.5" font-weight="700">Original Full Solder Build (12.5 hrs)</text>')
    els.append('<rect x="1220" y="118" width="18" height="14" rx="3" fill="#22c55e"/>')
    els.append('<text x="1246" y="130" fill="#86efac" font-size="13.5" font-weight="700">Pilot #1 Fast-Track (5.0 hrs)</text>')

    bar_x = 390
    px_per_hr = 132.0
    for i, (name, full_h, fast_h, why) in enumerate(stages):
        y = 158 + i * 62
        els.append(f'<text x="64" y="{y+26}" fill="#f8fafc" font-size="15.5" font-weight="700">{name}</text>')
        # Full bar
        fw = full_h * px_per_hr
        els.append(f'<rect x="{bar_x}" y="{y}" width="{fw:.1f}" height="18" rx="4" fill="#475569"/>')
        els.append(f'<text x="{bar_x+fw+8:.1f}" y="{y+14}" fill="#94a3b8" font-size="12.5" font-weight="700">{full_h:.1f} h</text>')
        # Fast bar
        pw = fast_h * px_per_hr
        els.append(f'<rect x="{bar_x}" y="{y+22}" width="{pw:.1f}" height="20" rx="4" fill="#22c55e"/>')
        els.append(f'<text x="{bar_x+pw+8:.1f}" y="{y+37}" fill="#86efac" font-size="13" font-weight="700">{fast_h:.1f} h</text>')
        # Why on right
        els.append(f'<text x="990" y="{y+26}" fill="#cbd5e1" font-size="13">{why}</text>')

    # Bottom Summary Cards
    cards = [
        ("HANDS-ON BENCH TIME", "4.5 – 5.5 Hours", "Comfortable single weekend afternoon\n(First-timer buffer included)", "#22c55e"),
        ("UNATTENDED 3D PRINTING", "~24 – 26 Hours", "5–6 Bambu X1C plates (1-color TPU)\nRun Plates 1 & 3 overnight!", "#38bdf8"),
        ("PILOT #1 TOTAL COST", "~$182 – $188 All-In", "Adds ~$12 zero-solder convenience,\nskips $13.50 Phase-2 extras!", "#f59e0b"),
        ("FIRST COURT TEST GOAL", "Pickup → Toss → Watch", "Prove real net scoop + 11 m toss\nBEFORE polishing folding & LEDs!", "#a78bfa"),
    ]
    for i, (k, val, desc, col) in enumerate(cards):
        cx = 40 + i * 386
        els.append(f'<rect x="{cx}" y="575" width="362" height="150" rx="12" fill="#1e293b" stroke="{col}" stroke-width="2.5"/>')
        els.append(f'<text x="{cx+18}" y="608" fill="{col}" font-size="13" font-weight="700">{k}</text>')
        els.append(f'<text x="{cx+18}" y="646" fill="#f8fafc" font-size="24" font-weight="700">{val}</text>')
        for j, dln in enumerate(desc.split("\n")):
            els.append(f'<text x="{cx+18}" y="{678+j*22}" fill="#cbd5e1" font-size="13">{dln}</text>')

    els.append('</svg>')
    return "\n".join(els), W, H


def main() -> None:
    jobs = [
        ("pilot_01_plate_layouts.png", make_plate_layouts_svg),
        ("pilot_02_mechanical_assembly.png", make_mechanical_diagram_svg),
        ("pilot_03_wiring_schematic.png", make_wiring_schematic_svg),
        ("pilot_04_work_hours_plan.png", make_timeline_svg),
    ]
    for fname, fn in jobs:
        svg, w, h = fn()
        out = OUT_DIR / fname
        render_svg_to_png(svg, out, w, h)
        print(f"Generated {out} ({out.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
