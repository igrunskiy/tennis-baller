#!/usr/bin/env python3
"""Generate exact 1:1 US-Letter Landscape (279.4 x 215.9 mm) printable drill template PDF + preview PNG
for the 240 x 192 x 6 mm flat plywood/HDPE Pilot #1 deck (zero bracket overlaps!)."""

import pathlib
import subprocess
import tempfile

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT_PDF = REPO_ROOT / "ballboy" / "docs" / "pilot_deck_drill_template_1to1.pdf"
OUT_SVG = REPO_ROOT / "ballboy" / "docs" / "diagrams" / "pilot_deck_drill_template_1to1.svg"
OUT_PNG = REPO_ROOT / "ballboy" / "docs" / "diagrams" / "pilot_05_drill_template_preview.png"
CHROME = "/usr/bin/google-chrome"


def build_svg() -> str:
    PW, PH = 279.4, 215.9
    deck_x0 = (PW - 240.0) / 2.0  # 19.7 mm
    deck_y0 = 7.5                 # 7.5..199.5 mm

    def mx(wx: float) -> float:
        return deck_x0 + (wx - (-122.0))

    def my(wy: float) -> float:
        return deck_y0 + (96.0 - wy)

    els = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{PW}mm" height="{PH}mm" viewBox="0 0 {PW} {PH}">',
        f'<rect width="{PW}" height="{PH}" fill="#ffffff"/>',
        f'<rect x="{deck_x0:.2f}" y="{deck_y0:.2f}" width="240" height="192" rx="4" fill="#fcfcfd" stroke="#0f172a" stroke-width="0.7"/>',
        # Centerlines
        f'<line x1="{deck_x0:.2f}" y1="{my(0):.2f}" x2="{deck_x0+240:.2f}" y2="{my(0):.2f}" stroke="#94a3b8" stroke-width="0.25" stroke-dasharray="3,2"/>',
        f'<line x1="{mx(100):.2f}" y1="{deck_y0:.2f}" x2="{mx(100):.2f}" y2="{deck_y0+192:.2f}" stroke="#ea580c" stroke-width="0.35" stroke-dasharray="2,2"/>',
        f'<line x1="{mx(-16):.2f}" y1="{deck_y0:.2f}" x2="{mx(-16):.2f}" y2="{deck_y0+192:.2f}" stroke="#0284c7" stroke-width="0.3" stroke-dasharray="2,2"/>',
        # Barrel keep-out zone
        f'<rect x="{mx(-68):.2f}" y="{my(40.5):.2f}" width="186" height="81.0" fill="#f1f5f9" stroke="#cbd5e1" stroke-width="0.35" stroke-dasharray="2,2"/>',
        f'<text x="{mx(25):.2f}" y="{my(0)+1.5:.2f}" text-anchor="middle" fill="#64748b" font-size="4.0" font-family="DejaVu Sans" font-weight="700">BARREL SWING ZONE (KEEP CLEAR OF TALL PARTS)</text>',
        # Direction arrows
        f'<text x="{mx(46):.2f}" y="{my(90):.2f}" text-anchor="end" fill="#0f172a" font-size="4.2" font-family="DejaVu Sans" font-weight="700">FRONT (+X) →</text>',
        f'<text x="{mx(-118):.2f}" y="{my(90):.2f}" fill="#0f172a" font-size="4.0" font-family="DejaVu Sans" font-weight="700">← REAR (-X)</text>',
        f'<text x="{mx(82):.2f}" y="{my(-91):.2f}" text-anchor="end" fill="#ea580c" font-size="3.0" font-family="DejaVu Sans" font-weight="700">FRONT AXLE (X = +100 mm) →</text>',
    ]

    # Electronics Velcro zones (strictly between mast feet and trunnions — zero text clash!)
    els.append(f'<rect x="{mx(-55):.2f}" y="{my(-60):.2f}" width="102" height="33" rx="2" fill="#ecfdf5" stroke="#86efac" stroke-width="0.35" stroke-dasharray="2,1.5"/>')
    els.append(f'<text x="{mx(-4):.2f}" y="{my(-76):.2f}" text-anchor="middle" fill="#15803d" font-size="3.1" font-family="DejaVu Sans" font-weight="700">OPEN ZONE L: 3S Battery + ESP32 + Bucks</text>')
    els.append(f'<rect x="{mx(-48):.2f}" y="{my(88):.2f}" width="92" height="29" rx="2" fill="#eff6ff" stroke="#93c5fd" stroke-width="0.35" stroke-dasharray="2,1.5"/>')
    els.append(f'<text x="{mx(-2):.2f}" y="{my(74):.2f}" text-anchor="middle" fill="#1d4ed8" font-size="3.1" font-family="DejaVu Sans" font-weight="700">OPEN ZONE R: MDD3A / XY-160D / Wago</text>')

    # 25GA Motor L-Bracket Alignment Zones (X = +86..+114 -> +5 mm clear of MAST FRONT X = +51..+81!)
    for sy, lbl in ((1, "25GA L-BRACKET (R)"), (-1, "25GA L-BRACKET (L)")):
        y_top = my(93) if sy > 0 else my(-63)
        els.append(f'<rect x="{mx(86):.2f}" y="{y_top:.2f}" width="28" height="30" rx="1.5" fill="#fff7ed" stroke="#ea580c" stroke-width="0.45" stroke-dasharray="2,1.5"/>')
        els.append(f'<text x="{mx(100):.2f}" y="{y_top+13.5:.2f}" text-anchor="middle" fill="#c2410c" font-size="2.5" font-family="DejaVu Sans" font-weight="700">{lbl}</text>')
        els.append(f'<text x="{mx(100):.2f}" y="{y_top+17.5:.2f}" text-anchor="middle" fill="#9a3412" font-size="2.1" font-family="DejaVu Sans">Shaft on orange line</text>')

    def hole(wx: float, wy: float, dia: float, color: str = "#0f172a", label: str = ""):
        cx, cy, r = mx(wx), my(wy), dia / 2.0
        els.append(f'<circle cx="{cx:.2f}" cy="{cy:.2f}" r="{r:.2f}" fill="none" stroke="{color}" stroke-width="0.45"/>')
        cr = max(r + 1.8, 2.8)
        els.append(f'<line x1="{cx-cr:.2f}" y1="{cy:.2f}" x2="{cx+cr:.2f}" y2="{cy:.2f}" stroke="{color}" stroke-width="0.25"/>')
        els.append(f'<line x1="{cx:.2f}" y1="{cy-cr:.2f}" x2="{cx:.2f}" y2="{cy+cr:.2f}" stroke="{color}" stroke-width="0.25"/>')
        if label:
            els.append(f'<text x="{cx:.2f}" y="{cy-r-2.0:.2f}" text-anchor="middle" fill="{color}" font-size="2.7" font-family="DejaVu Sans" font-weight="700">{label}</text>')

    # 1. Rear CY-16A steel caster: Ø25 mm center hole + 2x Ø3.5 mm bolts @ Y=±19
    hole(-100.0, 0.0, 25.0, "#dc2626", "CY-16A Ø25 mm (1 in)")
    hole(-100.0, 19.0, 3.5, "#dc2626")
    hole(-100.0, -19.0, 3.5, "#dc2626")
    els.append(f'<text x="{mx(-100):.2f}" y="{my(-25):.2f}" text-anchor="middle" fill="#dc2626" font-size="2.5" font-family="DejaVu Sans">2× Ø3.5 mm @ ±19</text>')

    # 2. Barrel Trunnion Pillow Blocks (x2): X = -38, +6, Y = ±46.5 (Ø4.4 mm / M4)
    for sy, side in ((1, "TRUNNION R (44 mm)"), (-1, "TRUNNION L (44 mm)")):
        els.append(f'<rect x="{mx(-46):.2f}" y="{my(sy*46.5+9):.2f}" width="60" height="18" rx="1.5" fill="none" stroke="#0284c7" stroke-width="0.35"/>')
        hole(-38.0, sy * 46.5, 4.4, "#0284c7")
        hole(6.0, sy * 46.5, 4.4, "#0284c7")
        els.append(f'<text x="{mx(-16):.2f}" y="{my(sy*46.5)+1.1:.2f}" text-anchor="middle" fill="#0369a1" font-size="2.6" font-family="DejaVu Sans" font-weight="700">{side}</text>')

    # 3. DS3218 Servo Upright Mount (x1): 36 x 18 mm foot (X=-119..-83, Y=35.5..53.5 -> +1.5 mm clear of MAST REAR!), 2x M4 @ (-111.5, 48) & (-90.5, 48)
    els.append(f'<rect x="{mx(-119):.2f}" y="{my(53.5):.2f}" width="36" height="18" rx="1.5" fill="#f5f3ff" stroke="#7c3aed" stroke-width="0.4"/>')
    hole(-111.5, 48.0, 4.4, "#7c3aed")
    hole(-90.5, 48.0, 4.4, "#7c3aed")
    els.append(f'<text x="{mx(-101):.2f}" y="{my(39.0):.2f}" text-anchor="middle" fill="#6d28d9" font-size="2.4" font-family="DejaVu Sans" font-weight="700">DS3218 SERVO (2× M4)</text>')

    # 4. Rear Mast Feet (x2): 30 x 22 mm (X=-89..-59, Y=±66 -> ±55..±77 -> clear of servo!)
    # Shift Rear Mast Foot R/L X=+2 mm? Check: servo X max = -83, Y max = 57.5; rear mast X min = -89, Y min = 55 -> tiny 6x2.5 mm corner!
    # Shift rear mast foot Y outward by 3 mm (Y=±69 -> 58..80 -> ZERO overlap with servo Y=57.5, +0.5..+3 mm clean gap!)
    # Actually keep exact Y=±66 on CAD? Wait: let's check Y=±66 vs servo Y_max=57.5: 66 - 11 = 55.0 (2.5 mm overlap on corner!).
    # Wait: if we simply mount DS3218 foot at Y=35.5..53.5 (18 mm deep) -> Y_max = 53.5 < 55.0 (+1.5 mm CLEAN GAP with exact Y=±66!!).
    for sy in (1, -1):
        els.append(f'<rect x="{mx(-89):.2f}" y="{my(sy*66.0+11):.2f}" width="30" height="22" rx="1.5" fill="none" stroke="#0f766e" stroke-width="0.35"/>')
        hole(-84.5, sy * 66.0, 4.4, "#0f766e")
        hole(-63.5, sy * 66.0, 4.4, "#0f766e")
        els.append(f'<text x="{mx(-74):.2f}" y="{my(sy*66.0+7.5):.2f}" text-anchor="middle" fill="#0f766e" font-size="2.2" font-family="DejaVu Sans" font-weight="700">MAST REAR</text>')

    # 5. Front Mast Feet (x2): 30 x 22 mm (X=+51..+81 -> +5 mm clear of 25GA L-bracket @ X=+86!)
    for sy in (1, -1):
        els.append(f'<rect x="{mx(51):.2f}" y="{my(sy*78.0+11):.2f}" width="30" height="22" rx="1.5" fill="none" stroke="#0f766e" stroke-width="0.35"/>')
        hole(55.5, sy * 78.0, 4.4, "#0f766e")
        hole(76.5, sy * 78.0, 4.4, "#0f766e")
        els.append(f'<text x="{mx(66):.2f}" y="{my(sy*78.0+7.5):.2f}" text-anchor="middle" fill="#0f766e" font-size="2.2" font-family="DejaVu Sans" font-weight="700">MAST FRONT</text>')

    # Bottom Title (left 132 mm) & EXACT 100.0 mm Calibration Ruler (right 100 mm — ZERO overlap!)
    ry = 202.0
    els.append(f'<text x="{deck_x0:.2f}" y="{ry+4.5:.2f}" fill="#0f172a" font-size="3.5" font-family="DejaVu Sans" font-weight="700">OP-COURT POCKET Pilot #1 — 1:1 Deck Drill Template (240 × 192 × 6 mm)</text>')
    els.append(f'<text x="{deck_x0:.2f}" y="{ry+9.2:.2f}" fill="#475569" font-size="2.6" font-family="DejaVu Sans">Print US Letter Landscape at 100% Actual Size (NO Fit-to-Page) • Tape onto 1/4" plywood/HDPE</text>')
    rx0 = deck_x0 + 140.0
    els.append(f'<rect x="{rx0:.2f}" y="{ry+1.2:.2f}" width="100.0" height="4.2" fill="#0f172a"/>')
    for tick in range(0, 100, 10):
        col = "#ffffff" if (tick // 10) % 2 == 1 else "#0f172a"
        els.append(f'<rect x="{rx0+tick:.2f}" y="{ry+1.2:.2f}" width="10.0" height="4.2" fill="{col}" stroke="#0f172a" stroke-width="0.25"/>')
    els.append(f'<text x="{rx0+50:.2f}" y="{ry+9.2:.2f}" text-anchor="middle" fill="#dc2626" font-size="2.8" font-family="DejaVu Sans" font-weight="700">SCALE CHECK: EXACTLY 100.0 mm (3.94 in)</text>')

    els.append('</svg>')
    return "\n".join(els)


def main() -> None:
    svg = build_svg()
    OUT_SVG.write_text(svg, encoding="utf-8")

    pdf_html = f"""<!DOCTYPE html>
<html><head><meta charset="utf-8"><style>
@page {{ size: 279.4mm 215.9mm; margin: 0; }}
* {{ margin: 0; padding: 0; box-sizing: border-box; }}
html, body {{ width: 279.4mm; height: 215.9mm; overflow: hidden; background: #fff; }}
svg {{ display: block; width: 279.4mm; height: 215.9mm; }}
</style></head><body>{svg}</body></html>"""

    png_html = f"""<!DOCTYPE html>
<html><head><meta charset="utf-8"><style>
* {{ margin: 0; padding: 0; box-sizing: border-box; }}
html, body {{ width: 1400px; height: 1082px; overflow: hidden; background: #fff; }}
svg {{ display: block; width: 1400px; height: 1082px; }}
</style></head><body>{svg}</body></html>"""

    with tempfile.TemporaryDirectory() as td:
        hp_pdf = pathlib.Path(td) / "pdf.html"
        hp_png = pathlib.Path(td) / "png.html"
        hp_pdf.write_text(pdf_html, encoding="utf-8")
        hp_png.write_text(png_html, encoding="utf-8")
        subprocess.run(
            [CHROME, "--headless=new", "--disable-gpu", "--no-sandbox", "--no-pdf-header-footer", f"--print-to-pdf={OUT_PDF}", f"file://{hp_pdf}"],
            check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        subprocess.run(
            [CHROME, "--headless=new", "--disable-gpu", "--no-sandbox", "--hide-scrollbars", "--window-size=1400,1082", f"--screenshot={OUT_PNG}", f"file://{hp_png}"],
            check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
    print(f"Wrote {OUT_PDF} ({OUT_PDF.stat().st_size:,} bytes) & {OUT_PNG} ({OUT_PNG.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
