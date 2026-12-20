#!/usr/bin/env python3
"""Rev Z8: render the Ballport 80 lift-out clearance animation (side view + zoomed drop-lip inset).

Usage: python3 tools/render_liftout_gif.py  ->  docs/renders/images/rev_z8_liftout.gif
"""
import os
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCAD = os.path.join(ROOT, "cad", "v10_v51_curvestrap.scad")
OUT = os.path.join(ROOT, "docs", "renders", "images", "rev_z8_liftout.gif")
LIFTS = list(range(0, 301, 15))
W, H = 1400, 1000
PX_MM = 0.97            # ortho scale at this camera (basket 330 mm -> 320 px)
X79_PX, Z0_PY = 815, 887  # basket front face X=79 and ground Z=0 in pixels


def px(x, z):
    return int(X79_PX + (x - 79) * PX_MM), int(Z0_PY - z * PX_MM)


def render(lift, tmp):
    out = os.path.join(tmp, f"f_{lift:03d}.png")
    subprocess.run([
        "openscad", "-o", out, f"--imgsize={W},{H}", "--colorscheme=Tomorrow", "--projection=o",
        "--camera=-40,-2600,400,-40,0,400", "-D", 'PART="liftout"', "-D", f"LIFT={lift}", SCAD,
    ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return out


def font(sz):
    for f in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
              "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"]:
        if os.path.exists(f):
            return ImageFont.truetype(f, sz)
    return ImageFont.load_default()


def main():
    with tempfile.TemporaryDirectory() as tmp:
        with ThreadPoolExecutor(max_workers=os.cpu_count() or 4) as ex:
            files = list(ex.map(lambda L: render(L, tmp), LIFTS))
        big, small = font(30), font(22)
        frames = []
        for lift, f in zip(LIFTS, files):
            im = Image.open(f).convert("RGB")
            d = ImageDraw.Draw(im)
            cx, cy = px(74, 458); cx += 60
            d.ellipse([cx - 55, cy - 55, cx + 55, cy + 55], outline=(230, 90, 30), width=5)
            d.line([cx + 40, cy - 40, 960, 340], fill=(230, 90, 30), width=4)
            d.text((960, 262), "Soft rubbery drop lip", fill=(200, 70, 20), font=big)
            d.text((960, 300), "bends out of the way,", fill=(70, 70, 70), font=small)
            d.text((960, 326), "springs back flat", fill=(70, 70, 70), font=small)
            d.text((30, 24), "Lift the basket straight up by its own handles", fill=(20, 20, 20), font=big)
            d.text((30, 64), f"Lifted: {lift / 10:.0f} cm   |   nothing in the way, no sliding, no tilting",
                   fill=(70, 70, 70), font=small)
            frames.append(im.resize((W * 3 // 4, H * 3 // 4), Image.LANCZOS))
        seq = frames + [frames[-1]] * 6 + frames[::-1] + [frames[0]] * 6
        seq = [fr.convert("P", palette=Image.ADAPTIVE, colors=128) for fr in seq]
        seq[0].save(OUT, save_all=True, append_images=seq[1:], duration=110, loop=0, optimize=True)
        print("wrote", OUT, len(seq), "frames")


if __name__ == "__main__":
    main()
