#!/usr/bin/env python3
"""Regenerate the remaining 4 demo GIFs + 2 true-scale bag comparison PNGs to match Rev Z10."""
import math
import os
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw, ImageFont

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCAD = os.path.join(REPO, "cad", "v10_v51_curvestrap.scad")
IMG = os.path.join(REPO, "docs", "renders", "images")


def font(sz, bold=True):
    paths = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold
        else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for p in paths:
        if os.path.exists(p):
            return ImageFont.truetype(p, sz)
    return ImageFont.load_default()


# ---------------------------------------------------------------------------
# 1. ball_fill_75_topdrop.gif (Rev Z10 exact side cutaway)
# ---------------------------------------------------------------------------
def make_ball_fill_gif():
    W, H = 960, 650
    # World X in [-300, 340], Z in [-20, 560]
    def px(x, z):
        s = 0.88
        return (int(445 + (x - 20) * s), int(585 - z * s))

    def draw_hex_strip(d, x0, z0, x1, z1, r=9, col=(185, 192, 200)):
        step_x = r * 2.1
        step_z = r * 1.85
        j = 0
        z = z0 + r
        while z < z1 - r:
            x = x0 + r + (j % 2) * (step_x * 0.5)
            while x < x1 - r:
                pts = []
                for k in range(6):
                    a = math.radians(60 * k + 30)
                    pts.append(px(x + r * 0.68 * math.cos(a), z + r * 0.68 * math.sin(a)))
                d.polygon(pts, fill=col)
                x += step_x
            z += step_z
            j += 1

    # Ball rest positions in basket (Rev Z10: X=-251..79, 8° floor rolls balls rear->front stack)
    rest_slots = []
    for row in range(4):
        for col in range(5):
            bx = -212 + col * 64
            floor_z = 30 + (bx + 251) * math.tan(math.radians(8)) * 0.35
            bz = floor_z + 33 + row * 60
            rest_slots.append((bx, bz))

    def render_frame(active_idx, prog):
        im = Image.new("RGB", (W, H), (246, 248, 250))
        d = ImageDraw.Draw(im)
        # Court floor
        d.rectangle([0, px(0, 0)[1], W, H], fill=(82, 114, 148))
        d.line([0, px(0, 0)[1], W, px(0, 0)[1]], fill=(240, 245, 250), width=3)

        # Title
        d.text((28, 18), "How TennisBot Fills Balls — Top-Drop Belt (Rev Z10)", fill=(20, 24, 30), font=font(24))
        shown = min(active_idx * 3, 60)
        d.text((28, 50), f"Balls inside Ballport 80: ~{shown}   |   No front hole, no jamming — every ball gets the same easy push",
               fill=(75, 82, 92), font=font(15, bold=False))

        # Deck (X=-260..208, Z=23..26) — stubby rear!
        p0, p1 = px(-260, 26), px(208, 23)
        d.rectangle([p0[0], p0[1], p1[0], p1[1] + 2], fill=(48, 52, 60))
        # Wheel silhouette (-150, 57.5, r=57.5)
        wc = px(-150, 57.5)
        wr = int(57.5 * 1.25)
        d.ellipse([wc[0]-wr, wc[1]-wr, wc[0]+wr, wc[1]+wr], fill=(28, 30, 34), outline=(55, 60, 68), width=3)
        # Side battery silhouette (-80..70, Z=26..120, translucent behind cutaway)
        b0, b1 = px(-80, 120), px(70, 26)
        d.rectangle([b0[0], b0[1], b1[0], b1[1]], outline=(150, 158, 168), width=2)
        d.text((b0[0] + 10, b0[1] + 8), "Side battery", fill=(130, 138, 148), font=font(12, False))

        # Tourna Ballport 80 basket outline (X=-251..79, Z=26..331)
        k0, k1 = px(-251, 331), px(79, 26)
        d.rectangle([k0[0], k0[1], k1[0], k1[1]], fill=(230, 233, 238), outline=(28, 30, 36), width=5)
        # 8-deg slick HDPE floor insert
        fl0, fl1 = px(-245, 30), px(73, 75)
        d.line([fl0, fl1], fill=(255, 255, 255), width=7)
        d.line([fl0, fl1], fill=(120, 128, 140), width=2)
        # Handles locked UP (clipped softly at top)
        for hx in [-253.5, 81.5]:
            d.line([px(hx, 141), px(hx, 510)], fill=(30, 32, 36), width=4)

        # Elevator tower side wall (X=90..186, Z=136..418) with honeycomb
        t0, t1 = px(90, 418), px(186, 26)
        d.rectangle([t0[0], t0[1], t1[0], t1[1]], fill=(58, 64, 74))
        draw_hex_strip(d, 96, 40, 180, 400, r=13, col=(218, 224, 232))

        # Slick chute back wall (X=90..94, Z=26..339)
        c0, c1 = px(90, 339), px(94, 26)
        d.rectangle([c0[0], c0[1], c1[0], c1[1]], fill=(40, 44, 52))

        # Continuous orange soft-foam pinch belt (P2(168,152) -> P3(168,336), width 32)
        bl0, bl1 = px(152, 344), px(184, 144)
        d.rounded_rectangle([bl0[0], bl0[1], bl1[0], bl1[1]], radius=16, fill=(235, 98, 28))
        # Animated belt dashes
        off = int((prog * 48) % 24)
        for y in range(bl0[1] + off, bl1[1] - 6, 24):
            d.line([bl0[0] + 4, y, bl1[0] - 4, y], fill=(255, 165, 95), width=3)

        # Lower flap roller (P1=190, 92)
        rc = px(190, 92)
        d.ellipse([rc[0]-12, rc[1]-12, rc[0]+12, rc[1]+12], fill=(60, 65, 72))
        for k in range(2):
            a = prog * math.pi * 2 + k * math.pi
            rr = 42
            d.line([rc[0], rc[1], rc[0] + int(rr*math.cos(a)), rc[1] + int(rr*math.sin(a))], fill=(30, 32, 36), width=8)

        # White curved hood roof + soft TPU drop lip
        hood_pts = [px(184, 354), px(132, 422), px(92, 420), px(92, 412), px(132, 414), px(178, 350)]
        d.polygon(hood_pts, fill=(242, 244, 248), outline=(140, 148, 158))
        d.line([px(92, 418), px(36, 411)], fill=(235, 98, 28), width=5)
        d.text((px(36, 411)[0] - 10, px(36, 411)[1] - 24), "Soft rubbery flap", fill=(200, 72, 20), font=font(12, False))

        # Direct tower phone mount + cradle (NO separate mast bar!)
        ph_pts = [px(136, 434), px(174, 512), px(188, 505), px(150, 427)]
        d.polygon(ph_pts, fill=(245, 247, 250), outline=(80, 88, 98))
        d.line([px(164, 488), px(198, 504)], fill=(245, 247, 250), width=6)

        # Rested balls in basket
        for i in range(min(active_idx, len(rest_slots))):
            bx, bz = rest_slots[i]
            bc = px(bx, bz)
            br = int(31 * 1.25)
            d.ellipse([bc[0]-br, bc[1]-br, bc[0]+br, bc[1]+br], fill=(214, 232, 38), outline=(110, 125, 18), width=2)

        # Animated active ball traveling court -> roller -> pinch belt -> hood -> drop!
        path = [
            (285, 33), (205, 42), (165, 85), (124, 155), (124, 250),
            (124, 345), (110, 382), (65, 376), (12, 325), (-40, 230),
        ]
        seg = prog * (len(path) - 1)
        idx = min(int(seg), len(path) - 2)
        t = seg - idx
        ax = path[idx][0] + (path[idx+1][0] - path[idx][0]) * t
        az = path[idx][1] + (path[idx+1][1] - path[idx][1]) * t
        ac = px(ax, az)
        br = int(31 * 1.25)
        d.ellipse([ac[0]-br, ac[1]-br, ac[0]+br, ac[1]+br], fill=(224, 245, 48), outline=(60, 75, 10), width=3)

        # Orange net-glide arch
        arch_pts = [px(118, 179), px(176, 198), px(224, 198), px(253, 192), px(265, 156), px(197, 158)]
        d.line(arch_pts, fill=(235, 98, 28), width=5)

        return im

    frames = []
    for k in range(18):
        for s in range(3):
            frames.append(render_frame(k, s / 3.0))
    frames.extend([frames[-1]] * 8)
    out = os.path.join(IMG, "ball_fill_75_topdrop.gif")
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=95, loop=0, optimize=True)
    print("wrote", out, len(frames))


# ---------------------------------------------------------------------------
# 2. basket_legs_fold_demo.gif (Exact OpenSCAD Ballport U-wire flip!)
# ---------------------------------------------------------------------------
def make_basket_legs_gif():
    angles = list(range(0, 173, 12)) + [172]
    scad_tpl = """
use <{scad}>
color([0.86, 0.89, 0.93]) translate([0, 0, -1]) cube([950, 950, 2], center = true);
// Basket raised linearly as handles flip down into legs so feet always meet the court cleanly
ang = {ang};
zp = 141.0;
drop = 548.0 * cos(180 - ang) + 6.5;
z_lift = max(26.0, drop) - 0.0;
translate([0, 0, ang < 85 ? 26 : (542.7 - zp + 6.5) * min(1, (ang - 85) / 87)]) {{
  basket_and_baffle(solid_walls = true, fold_bail = true, handles_up = false);
  ref_balls(active = false);
  translate([ 81.5, 0, zp]) rotate([0,  ang, 0]) ballport_u_handle_wire();
  translate([-253.5, 0, zp]) rotate([0, -ang, 0]) ballport_u_handle_wire();
}}
"""
    with tempfile.TemporaryDirectory() as tmp:
        def render_one(pair):
            i, ang = pair
            sp = os.path.join(tmp, f"f{i:02d}.scad")
            op = os.path.join(tmp, f"f{i:02d}.png")
            open(sp, "w").write(scad_tpl.format(scad=SCAD, ang=ang))
            subprocess.run([
                "openscad", "-o", op, "--imgsize=800,600", "--colorscheme=Tomorrow",
                "--camera=950,-1450,820,-80,0,340", sp
            ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return op

        with ThreadPoolExecutor(max_workers=os.cpu_count() or 4) as ex:
            files = list(ex.map(render_one, enumerate(angles)))

        frames = []
        for ang, f in zip(angles, files):
            im = Image.open(f).convert("RGB")
            d = ImageDraw.Draw(im)
            mode = "Handles UP (lift off robot)" if ang < 60 else ("Flipping down..." if ang < 160 else "Standing Hopper (~29\" tall)")
            d.text((22, 18), "Same U-Wire Piece: Handle ↔ Standing Leg", fill=(20, 24, 30), font=font(24))
            d.text((22, 50), f"Angle: {ang}°   |   {mode}", fill=(75, 82, 92), font=font(17, False))
            frames.append(im)
        seq = frames + [frames[-1]] * 8 + frames[::-1] + [frames[0]] * 8
        out = os.path.join(IMG, "basket_legs_fold_demo.gif")
        seq[0].save(out, save_all=True, append_images=seq[1:], duration=110, loop=0, optimize=True)
        print("wrote", out, len(seq))


# ---------------------------------------------------------------------------
# 3. fold_flat_wings_demo.gif (Rev Z10 honeycomb deck + side boxes + wing tuck)
# ---------------------------------------------------------------------------
def make_wings_gif():
    W, H = 900, 560
    def px(x, y):
        return (int(410 + x * 1.18), int(295 - y * 1.18))

    def draw_deck(d):
        pts = [(-260,172),(-252,180),(178,180),(196,154),(196,64),(208,64),(208,-64),(196,-64),(196,-154),(178,-180),(-252,-180),(-260,-172)]
        d.polygon([px(x, y) for x, y in pts], fill=(52, 56, 64))
        # Hex field
        r = 12
        j = 0
        y = -100
        while y <= 100:
            x = -240 + (j % 2) * (r * 1.1)
            while x <= 72:
                hp = [px(x + r*0.72*math.cos(math.radians(60*k+30)), y + r*0.72*math.sin(math.radians(60*k+30))) for k in range(6)]
                d.polygon(hp, fill=(235, 240, 246))
                x += r * 2.2
            y += r * 1.9
            j += 1
        # Wheel wells
        for sgn in (-1, 1):
            a, b = px(-216, sgn*174), px(-84, sgn*144)
            y0, y1 = min(a[1], b[1]), max(a[1], b[1])
            d.rounded_rectangle([a[0], y0, b[0], y1], radius=8, fill=(225, 230, 238))
            wc = px(-150, sgn*159)
            d.rectangle([wc[0]-65, wc[1]-12, wc[0]+65, wc[1]+12], fill=(28, 30, 34))
        # Side battery (-Y) & electronics (+Y)
        b0, b1 = px(-80, -114.5), px(70, -179.5)
        d.rectangle([b0[0], b0[1], b1[0], b1[1]], fill=(38, 42, 50), outline=(235, 98, 28), width=2)
        d.text((b0[0]+22, b0[1]+26), "Battery", fill=(235, 240, 246), font=font(13, False))
        e0, e1 = px(-77.5, 179.5), px(47.5, 119.5)
        d.rectangle([e0[0], e0[1], e1[0], e1[1]], fill=(44, 50, 60), outline=(140, 150, 165), width=2)
        ec = px(-15, 149.5)
        d.ellipse([ec[0]-14, ec[1]-14, ec[0]+14, ec[1]+14], fill=(215, 38, 40), outline=(235, 200, 35), width=3)
        # Chute + casters
        c0, c1 = px(94, 46), px(208, -46)
        d.rectangle([c0[0], c0[1], c1[0], c1[1]], fill=(225, 230, 238))
        for sgn in (-1, 1):
            cc = px(146, sgn*132)
            cr = int(34 * 1.18)
            d.ellipse([cc[0]-cr, cc[1]-cr, cc[0]+cr, cc[1]+cr], fill=(64, 70, 80))

    bow = [(226,59.5),(258,92),(294,126),(320,148),(334,166),(330,175),(318,179),(250,179),(184,179),(105,179)]
    def draw_wings(d, t):
        for sgn in (-1, 1):
            # Open: original position; Stowed: rotate 180 deg and translate (135, sgn*72)
            pts = []
            for x, y in bow:
                ox, oy = x, sgn * y
                sx, sy = 135 - x, sgn * 72 - sgn * y
                pts.append(px(ox + (sx - ox)*t, oy + (sy - oy)*t))
            d.line(pts, fill=(248, 250, 252), width=11)
            d.line(pts, fill=(110, 120, 134), width=3)
            # Orange tip
            d.ellipse([pts[4][0]-7, pts[4][1]-7, pts[4][0]+7, pts[4][1]+7], fill=(235, 98, 28))

    ts = [i / 14.0 for i in range(15)]
    frames = []
    for t in ts:
        im = Image.new("RGB", (W, H), (246, 248, 250))
        d = ImageDraw.Draw(im)
        d.text((26, 18), "Honeycomb Front Wings — Carry Stow Inside Deck (Rev Z10)", fill=(20, 24, 30), font=font(22))
        st = "Open Court Mode (24.6\" long)" if t < 0.05 else ("Tucked Inside Empty Bay (20.5\" carry)" if t > 0.95 else "Sliding off & nesting flat...")
        d.text((26, 48), st + "   |   Clears side battery & electronics cleanly", fill=(75, 82, 92), font=font(15, False))
        draw_deck(d)
        draw_wings(d, t)
        frames.append(im)
    seq = [frames[0]]*8 + frames + [frames[-1]]*12 + frames[::-1]
    out = os.path.join(IMG, "fold_flat_wings_demo.gif")
    seq[0].save(out, save_all=True, append_images=seq[1:], duration=75, loop=0, optimize=True)
    print("wrote", out, len(seq))


# ---------------------------------------------------------------------------
# 4. net_glide_arch_demo.gif (With Arch vs Without Arch side-by-side)
# ---------------------------------------------------------------------------
def make_net_arch_gif():
    W, H = 960, 480
    frames = []
    for i in range(28):
        t = i / 27.0
        im = Image.new("RGB", (W, H), (246, 248, 250))
        d = ImageDraw.Draw(im)
        d.text((26, 16), "Net-Glide Arch: Without vs. With (Rev Z10)", fill=(20, 24, 30), font=font(23))
        for side, has_arch in enumerate([False, True]):
            ox = 35 + side * 470
            d.rounded_rectangle([ox, 58, ox + 435, 445], radius=12, fill=(255, 255, 255), outline=(210, 218, 226), width=2)
            lbl = "WITHOUT Arch — net snags roller" if not has_arch else "WITH Arch — net glides cleanly over"
            col = (195, 52, 42) if not has_arch else (34, 130, 72)
            d.text((ox + 18, 72), lbl, fill=col, font=font(16))
            gy = 395
            d.line([ox + 18, gy, ox + 417, gy], fill=(90, 122, 156), width=4)
            rx = ox + 170 - int(t * 90)
            # Tower + hood (Rev Z10 bar-less)
            d.rectangle([rx - 15, gy - 255, rx + 42, gy - 14], fill=(58, 64, 74))
            d.rectangle([rx + 22, gy - 210, rx + 36, gy - 90], fill=(235, 98, 28))
            d.polygon([(rx+42,gy-215),(rx+10,gy-258),(rx-15,gy-258),(rx-15,gy-246),(rx+36,gy-210)], fill=(242,244,248), outline=(140,148,158))
            # Roller
            d.ellipse([rx+32, gy-78, rx+72, gy-38], fill=(40, 44, 52))
            if has_arch:
                d.line([(rx+10,gy-112),(rx+48,gy-126),(rx+86,gy-116),(rx+94,gy-96),(rx+46,gy-98)], fill=(235, 98, 28), width=6)
            # Hanging tennis net at x = ox + 290
            nx = ox + 290
            if not has_arch:
                ny_bot = gy - 22 - (28 if t > 0.4 else 0)
                if t > 0.45:
                    d.line([nx, 115, rx + 58, gy - 58], fill=(42, 46, 54), width=5)
                else:
                    d.line([nx, 115, nx, ny_bot], fill=(42, 46, 54), width=5)
            else:
                if t > 0.25:
                    lift = int(min(1, (t - 0.25) / 0.55) * 95)
                    d.line([nx, 115, nx - 55, gy - 26 - lift], fill=(42, 46, 54), width=5)
                else:
                    d.line([nx, 115, nx, gy - 24], fill=(42, 46, 54), width=5)
            # Ball on court
            bcx = ox + 300 if (not has_arch and t > 0.45) else rx + 85
            if has_arch and t > 0.65:
                bcx = rx + 28
                bcy = gy - 68 - int((t - 0.65) * 180)
            else:
                bcy = gy - 19
            d.ellipse([bcx-16, bcy-16, bcx+16, bcy+16], fill=(224, 244, 42), outline=(85, 100, 14), width=2)
        frames.append(im)
    seq = frames + [frames[-1]] * 10
    out = os.path.join(IMG, "net_glide_arch_demo.gif")
    seq[0].save(out, save_all=True, append_images=seq[1:], duration=85, loop=0, optimize=True)
    print("wrote", out, len(seq))


# ---------------------------------------------------------------------------
# 5 & 6. true_scale_vs_bag_top.png & true_scale_vs_bag_34.png (Rev Z10 vs 30" bag)
# ---------------------------------------------------------------------------
def make_bag_comparisons():
    # Top view: 1 px = 1 mm
    W, H = 980, 560
    im = Image.new("RGB", (W, H), (246, 248, 250))
    d = ImageDraw.Draw(im)
    d.text((28, 20), "True 1:1 Size Check — Rev Z10 vs. Standard 30\" 6-Racket Tennis Bag", fill=(20, 24, 30), font=font(23))
    d.text((28, 52), "TennisBot Rev Z10 is 5.4\" shorter open (9.5\" shorter in carry mode!) than a regular tennis bag.", fill=(75, 82, 92), font=font(15, False))

    s = 0.85
    # Bag: 762 mm x 267 mm (30" x 10.5")
    bx0, by0 = 150, 125
    d.rounded_rectangle([bx0, by0, bx0 + int(762*s), by0 + int(267*s*0.65)], radius=52, fill=(66, 74, 86), outline=(36, 40, 48), width=4)
    d.text((bx0 + 185, by0 + 62), "30.0\" × 10.5\" Tennis Bag", fill=(242, 245, 248), font=font(22))
    d.text((bx0 + 250, by0 + 96), "(762 × 267 mm)", fill=(200, 210, 222), font=font(15, False))

    # Robot Rev Z10 Open: 626 mm (X=-260..366) x 360 mm (|Y|=180)
    rx0, ry0 = 150, 315
    d.rounded_rectangle([rx0, ry0, rx0 + int(626*s), ry0 + int(360*s*0.58)], radius=18, fill=(235, 240, 246), outline=(235, 98, 28), width=4)
    # Basket inside
    d.rectangle([rx0 + int(9*s), ry0 + int(65*s*0.58), rx0 + int(339*s), ry0 + int(294*s*0.58)], fill=(32, 35, 42))
    d.text((rx0 + 48, ry0 + 82), "Ballport 80", fill=(242, 245, 248), font=font(16))
    # Tower
    d.rectangle([rx0 + int(350*s), ry0 + int(128*s*0.58), rx0 + int(446*s), ry0 + int(232*s*0.58)], fill=(60, 66, 76))
    d.text((rx0 + int(626*s) + 18, ry0 + 58), "24.6\" Open", fill=(200, 72, 20), font=font(22))
    d.text((rx0 + int(626*s) + 18, ry0 + 88), "14.2\" Wide", fill=(55, 62, 72), font=font(16, False))
    d.text((rx0 + int(626*s) + 18, ry0 + 112), "(5.4\" shorter than bag!)", fill=(34, 130, 72), font=font(15))
    # Dashed comparison line from bag right edge down
    bag_r = bx0 + int(762*s)
    d.line([bag_r, by0 + 150, bag_r, ry0 + 180], fill=(180, 50, 45), width=2)
    out_top = os.path.join(IMG, "true_scale_vs_bag_top.png")
    im.save(out_top)
    print("wrote", out_top)

    # 3/4 side-by-side composite using our fresh Rev Z10 CAD render + bag silhouette bar chart
    cad = Image.open(os.path.join(IMG, "rev_z_cad_open.png")).convert("RGB")
    im2 = Image.new("RGB", (1100, 620), (246, 248, 250))
    d2 = ImageDraw.Draw(im2)
    d2.text((28, 20), "Rev Z10 Size Summary vs. Standard 30\" Tennis Bag", fill=(20, 24, 30), font=font(24))
    cad_r = cad.resize((620, 465), Image.LANCZOS)
    im2.paste(cad_r, (28, 86))
    d2.rounded_rectangle([28, 86, 648, 551], radius=10, outline=(210, 218, 226), width=2)

    bars = [
        ("Tennis Bag Length", 30.0, (90, 100, 115)),
        ("Rev Z10 Open", 24.6, (235, 98, 28)),
        ("Rev Z10 Carry", 20.5, (34, 130, 72)),
        ("Rev Z10 Width", 14.2, (62, 118, 185)),
        ("Tennis Bag Width", 10.5, (145, 155, 168)),
    ]
    d2.text((685, 96), "Exact Outer Dimensions (inches)", fill=(30, 34, 42), font=font(18))
    y = 148
    for label, val, col in bars:
        d2.text((685, y), label, fill=(55, 62, 72), font=font(15, False))
        bw = int(val * 11.2)
        d2.rounded_rectangle([685, y + 24, 685 + bw, y + 52], radius=6, fill=col)
        d2.text((685 + bw + 10, y + 27), f"{val:.1f}\"", fill=(25, 30, 38), font=font(16))
        y += 74
    d2.text((685, 535), "Empty carry weight: ~9.5 lb", fill=(34, 130, 72), font=font(16))
    out_34 = os.path.join(IMG, "true_scale_vs_bag_34.png")
    im2.save(out_34)
    print("wrote", out_34)


if __name__ == "__main__":
    make_ball_fill_gif()
    make_basket_legs_gif()
    make_wings_gif()
    make_net_arch_gif()
    make_bag_comparisons()
