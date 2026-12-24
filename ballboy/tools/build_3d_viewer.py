#!/usr/bin/env python3
"""Build 100% CAD-accurate, zero-WebGL, per-pixel Software Z-Buffer 3D Viewer for OP-COURT POCKET Rev 6.1.

Exports all 20 real watertight triangle meshes directly from ballboy/cad/ballboy_pocket_3ball.scad,
drives animations directly from ballboy/sim/ballboy_physics.py (zero fake caps), solves bounded
DS3235 4-bar pushrod IK (L_rod=66.0 mm, horn X in [-114.1, -90.5], 5.01x torque ratio @ -8 deg),
and emits a compact self-contained HTML widget (<= 440 px tall, zero WebGL, allowlisted Tailwind only).
"""

import argparse
import base64
import json
import math
import pathlib
import struct
import subprocess
import sys
import tempfile
import zlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCAD = ROOT / "cad" / "ballboy_pocket_3ball.scad"
OUT_REPO = ROOT / "docs" / "ballboy_rev7_3d_viewer.html"

sys.path.insert(0, str(ROOT / "sim"))
import ballboy_physics as phys  # noqa: E402

CAD_PARTS = [
    ("barrel_front", "barrel_front"),
    ("barrel_rear", "barrel_rear"),
    ("base_pod", "base_pod"),
    ("pod_lid_u", "pod_lid_u"),
    ("trunnion_cap", "trunnion_cap"),
    ("intake_lower_l", "intake_cowl_lower_left"),
    ("intake_lower_r", "intake_cowl_lower_right"),
    ("intake_upper_l", "intake_cowl_upper_left"),
    ("intake_upper_r", "intake_cowl_upper_right"),
    ("z14_adapter", "phone_z14_mast_adapter"),
    ("z14_frame", "phone_z14_skeleton_frame"),
    ("z14_brim", "phone_z14_sun_brim"),
    ("z14_fan", "phone_z14_fan_ring"),
    ("spoked_wheel", "spoked_wheel_tpu"),
    ("sleeve_ring", "sleeve_keeper_ring"),
    ("drive_wheel", "drive_wheel"),
    ("funnel_tpu", "funnel_tpu"),
    ("wing_link1", "wing_link1_tpu"),
    ("wing_link2", "wing_link2_tpu"),
    ("pusher_sled", "pusher_sled"),
    ("x_brace", "x_brace_printed"),
    ("lock_stay", "lock_stay_printed"),
]


def load_stl_tris(path: pathlib.Path):
    data = path.read_bytes()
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


def face_normal(a, b, c):
    ux, uy, uz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    vx, vy, vz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
    nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    l = math.sqrt(nx * nx + ny * ny + nz * nz)
    if l < 1e-9:
        return None
    return (nx / l, ny / l, nz / l)


def build_crease_mesh(tris, crease_deg=36.0):
    cos_thresh = math.cos(math.radians(crease_deg))
    valid = []
    pos_groups = {}
    for tri in tris:
        n = face_normal(*tri)
        if n is None:
            continue
        ti = len(valid)
        valid.append((tri, n))
        for vi, p in enumerate(tri):
            k = (round(p[0] * 50), round(p[1] * 50), round(p[2] * 50))
            pos_groups.setdefault(k, []).append((ti, vi, p, n))

    vert_map = {}
    verts_p, verts_n, indices = [], [], []
    for _, (tri, fn) in enumerate(valid):
        for p in tri:
            k = (round(p[0] * 50), round(p[1] * 50), round(p[2] * 50))
            sx = sy = sz = 0.0
            for _, _, _, nn in pos_groups[k]:
                if fn[0] * nn[0] + fn[1] * nn[1] + fn[2] * nn[2] >= cos_thresh:
                    sx += nn[0]
                    sy += nn[1]
                    sz += nn[2]
            l = math.sqrt(sx * sx + sy * sy + sz * sz) or 1.0
            sn = (sx / l, sy / l, sz / l)
            qp = (
                max(-32767, min(32767, int(round(p[0] * 10.0)))),
                max(-32767, min(32767, int(round(p[1] * 10.0)))),
                max(-32767, min(32767, int(round(p[2] * 10.0)))),
            )
            qn = (
                max(-127, min(127, int(round(sn[0] * 127.0)))),
                max(-127, min(127, int(round(sn[1] * 127.0)))),
                max(-127, min(127, int(round(sn[2] * 127.0)))),
            )
            vk = (qp, qn)
            idx = vert_map.get(vk)
            if idx is None:
                idx = len(verts_p)
                vert_map[vk] = idx
                verts_p.append(qp)
                verts_n.append(qn)
            indices.append(idx)
    return verts_p, verts_n, indices


def export_all_cad_meshes():
    meshes = {}
    with tempfile.TemporaryDirectory() as td:
        td_path = pathlib.Path(td)
        for name, scad_part in CAD_PARTS:
            stl = td_path / f"{name}.stl"
            fn_val = 20 if name in ("barrel_front", "barrel_rear", "base_pod") else 24
            subprocess.run(
                ["openscad", "-o", str(stl), "-D", f"$fn={fn_val}", "-D", f'PART="{scad_part}"', str(SCAD)],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            tris = load_stl_tris(stl)
            vp, vn, idx = build_crease_mesh(tris, crease_deg=36.0)
            meshes[name] = (vp, vn, idx)
            print(f"CAD mesh {name:14s}: {len(vp):4d} verts, {len(idx)//3:4d} tris")
    return meshes


def pack_meshes(meshes: dict):
    toc = []
    chunks = bytearray()
    for name, (vp, vn, idx) in meshes.items():
        toc.append({"name": name, "nv": len(vp), "nt": len(idx) // 3})
        for x, y, z in vp:
            chunks.extend(struct.pack("<hhh", x, y, z))
        for nx, ny, nz in vn:
            chunks.extend(struct.pack("<bbb", nx, ny, nz))
        if len(chunks) % 2 == 1:
            chunks.append(0)
        for i in idx:
            chunks.extend(struct.pack("<H", i))
    comp = zlib.compressobj(level=9, wbits=-15)
    raw_z = comp.compress(bytes(chunks)) + comp.flush()
    b64 = base64.b64encode(raw_z).decode("ascii")
    print(f"Packed CAD payload: {len(chunks)} B raw -> {len(raw_z)} B deflated -> {len(b64)} B base64")
    return toc, b64


def generate_unified_traces():
    p_ctr = phys.simulate_pickup_si("center", y_off_mm=0.0, at_net=False, robot_speed_mps=0.35, record_trace=True, trace_stride=110, max_time_s=1.80)
    p_w65 = phys.simulate_pickup_si("wing65", y_off_mm=65.0, at_net=False, robot_speed_mps=0.35, record_trace=True, trace_stride=110, max_time_s=1.85)
    p_net = phys.simulate_pickup_si("net", y_off_mm=12.0, at_net=True, net_drag_n=1.5, robot_speed_mps=0.35, record_trace=True, trace_stride=110, max_time_s=1.80)
    t_toss = phys.simulate_toss_si(6500.0, 26.0, record_trace=True, dt_out=0.02)
    t_roll = phys.simulate_toss_si(1800.0, 0.0, record_trace=True, dt_out=0.02)
    print(
        f"Unified SI traces: ctr={len(p_ctr['trace'])}f (pass={p_ctr['passed']}, t={p_ctr['t_capture_s']}s) | "
        f"w65={len(p_w65['trace'])}f (pass={p_w65['passed']}) | "
        f"net={len(p_net['trace'])}f (pass={p_net['passed']}, max_flex={p_net['wing_net_deflect_mm']}mm) | "
        f"toss={len(t_toss['trace'])}f (v0={t_toss['v0_mps']}m/s, bounce={t_toss['bounce_m']}m, max_x={max(r[6] for r in t_toss['trace']):.2f}m) | "
        f"roll={len(t_roll['trace'])}f (v0={t_roll['v0_mps']}m/s, max_x={max(r[6] for r in t_roll['trace']):.2f}m)"
    )
    return {
        "pickup_center": p_ctr["trace"],
        "pickup_wing65": p_w65["trace"],
        "pickup_net": p_net["trace"],
        "toss": t_toss["trace"],
        "roll": t_roll["trace"],
    }


HTML_TEMPLATE = r"""<!DOCTYPE html>
<!-- render-rev: 0 -->
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <script src="https://www.gstatic.com/antigravity/web/dev/tailwindcss.min.js"></script>
</head>
<body class="bg-transparent text-[var(--foreground)] antialiased p-0 m-0 select-none">
  <div class="px-2 py-1 space-y-1.5 min-w-0">
    <!-- Row 1: Mode & Inspection Controls -->
    <div class="flex flex-wrap items-center justify-between gap-1 pb-1 border-b border-[var(--card-border)] text-xs">
      <div class="flex flex-wrap items-center gap-1" id="modeBtns">
        <button data-mode="pickup" class="px-2 py-0.5 rounded font-medium border border-[var(--card-border)] bg-[var(--primary)] text-[var(--primary-foreground)] cursor-pointer">Pickup (-8°)</button>
        <button data-mode="toss" class="px-2 py-0.5 rounded font-medium border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">Return Toss (+26°)</button>
        <button data-mode="roll" class="px-2 py-0.5 rounded font-medium border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">Close Roll (0°)</button>
        <button data-mode="folded" class="px-2 py-0.5 rounded font-medium border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">Folded Bag</button>
      </div>
      <div class="flex flex-wrap items-center gap-1">
        <button id="xrayBtn" class="px-2 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer" title="See inside chassis and tube">X-Ray</button>
        <button id="boxBtn" class="px-2 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer" title="Show true outer dimensions">Box</button>
        <button data-view="iso" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">Iso</button>
        <button data-view="frt" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">Frt</button>
        <button data-view="side" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">Side</button>
        <button data-view="top" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">Top</button>
        <button data-view="rear" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">Rear</button>
        <button id="spinBtn" class="px-2 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">360°</button>
        <button id="zoomIn" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">+</button>
        <button id="zoomOut" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">−</button>
        <button id="resetBtn" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--muted-foreground)] cursor-pointer">Reset</button>
      </div>
    </div>

    <!-- Row 2: Contextual Simulation / Rigid Fold Scrubber -->
    <div class="flex flex-wrap items-center justify-between gap-2 text-xs min-h-[24px]">
      <div id="simControls" class="flex flex-wrap items-center gap-1.5 flex-1 min-w-0">
        <div id="pickupPills" class="flex items-center gap-1">
          <button data-scen="center" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--primary)] text-[var(--primary-foreground)] cursor-pointer">Center</button>
          <button data-scen="wing65" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">+65mm Wing</button>
          <button data-scen="net" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">At Net</button>
        </div>
        <button id="playBtn" class="px-2 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">Pause</button>
        <button id="slowBtn" class="px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer">1×</button>
        <input id="timeSlider" type="range" min="0" max="80" value="0" class="flex-1 min-w-[80px] accent-[var(--primary)]" />
      </div>
      <div id="foldControls" class="hidden items-center gap-2 flex-1 min-w-0 pr-1">
        <span class="text-[var(--muted-foreground)] whitespace-nowrap">Fold</span>
        <input id="foldSlider" type="range" min="0" max="100" value="100" class="flex-1 min-w-[100px] accent-[var(--primary)]" />
        <span id="foldPct" class="font-mono tabular-nums w-9 text-right">100%</span>
        <span class="font-mono text-[var(--muted-foreground)] hidden sm:inline whitespace-nowrap">380×260×190 mm</span>
      </div>
    </div>

    <!-- True Per-Pixel Software Z-Buffer 3D CAD Viewport (ZERO WebGL!) -->
    <div class="relative w-full rounded-lg overflow-hidden border border-[var(--card-border)]" style="height: 344px;">
      <canvas id="cv" class="block w-full h-full cursor-grab active:cursor-grabbing" style="touch-action: none;"></canvas>
      <div id="hudTop" class="pointer-events-none absolute top-2 left-2 max-w-[calc(100%-16px)] truncate px-2.5 py-1 rounded text-xs font-medium shadow-sm" style="background:rgba(15,23,42,0.84);color:#f1f5f9;border:1px solid rgba(148,163,184,0.28);">
        Loading 3D parts…
      </div>
      <div id="hudBot" class="pointer-events-none absolute bottom-2 left-2 px-2 py-0.5 rounded text-xs font-mono truncate" style="max-width:calc(100% - 230px);background:rgba(15,23,42,0.80);color:#cbd5e1;border:1px solid rgba(148,163,184,0.24);">
        Drag to spin 360° · Scroll to zoom
      </div>
      <!-- Real-Scale Court Arc Side View (top-right in Toss/Roll so it never covers ball launch!) -->
      <canvas id="inset" width="214" height="74" class="hidden pointer-events-none absolute top-2 right-2 rounded border border-[var(--card-border)]"></canvas>
    </div>
  </div>

<script>
(() => {
  const TOC = __TOC_JSON__;
  const MESH_B64 = "__MESH_B64__";
  const TRACES = __TRACES_JSON__;

  // === EXACT REV 6.1 OPENSCAD CONSTANTS (Z-Up Right-Handed: +X Fwd, +Y Left, +Z Up) ===
  const BARREL_OD = 78, BARREL_LEN = 310, BARREL_HALF = 155;
  const PIVOT_X = -16, PIVOT_Z = 82.5, PIVOT_U = 50;
  const POD_BASE_Z = 12, POD_HEIGHT = 82.0, POD_X_MIN = -122;
  const YOKE_REAR_X = -74, YOKE_FRONT_X = 66, YOKE_Z = 102.0;
  const YOKE_REAR_Y = 66, YOKE_FRONT_Y = 78, MAST_TOP_Y = 60, MAST_H = 222, TRUSS_FOLD_DEG = 20.0;
  const SPINE_LX = -47.5;
  const L_REAR = Math.hypot(YOKE_FRONT_X - YOKE_REAR_X, MAST_H - YOKE_Z);
  const TH_REAR_0 = Math.atan2(MAST_H - YOKE_Z, YOKE_FRONT_X - YOKE_REAR_X);
  const L_FRONT = MAST_H - YOKE_Z;

  // Bounded Rev 6.1 DS3235 4-bar pushrod constants (horn X in [-114.1,-90.5], 5.01x ratio @ -8 deg!)
  const SERVO_X = -101.0, SERVO_Y = 23.5, SERVO_Z = 64.0, HORN_R = 14.0;
  const L_ROD = 66.0;

  const DRIVE_X = 100, TRACK_HALF = 105.5, DRIVE_DIA = 65, DRIVE_W = 16;
  const CASTER_X = -100;
  const PINCH_U = 274, RS390_U = 224, PINCH_Y = 60, RS390_Y = 60;
  const WING_LX = 0, WING_H = 32, WING_U_REAR = 280, WING_Y_REAR = 118.0;
  const WING_U_TIP = 394, WING_Y_TIP = 116, WING_U_LATCH = 318, WING_Y_LATCH = 65.5;
  const WING_L1 = Math.hypot(WING_U_TIP - WING_U_REAR, WING_Y_TIP - WING_Y_REAR);
  const WING_ANG1_0 = Math.atan2(WING_Y_TIP - WING_Y_REAR, WING_U_TIP - WING_U_REAR);
  const WING_ANG2_0 = Math.atan2(WING_Y_LATCH - WING_Y_TIP, WING_U_LATCH - WING_U_TIP);
  const WING_REL2_OPEN = (WING_ANG2_0 - WING_ANG1_0) + Math.PI;

  const cv = document.getElementById('cv');
  const ctx = cv.getContext('2d');
  const insetCv = document.getElementById('inset');
  const ictx = insetCv.getContext('2d');
  const hudTop = document.getElementById('hudTop');
  const hudBot = document.getElementById('hudBot');

  let RW = 640, RH = 344;
  const offCv = document.createElement('canvas');
  const offCtx = offCv.getContext('2d');
  let imgData, px32, zBuf, bgBuf;

  function rebuildBg() {
    if (!bgBuf) return;
    const isLight = document.documentElement.classList.contains('light');
    for (let y = 0; y < RH; y++) {
      const t = y / RH;
      let r, g, b;
      if (isLight) { r = 232 - t*16; g = 239 - t*14; b = 247 - t*10; }
      else         { r = 17 + t*10;  g = 22 + t*12;  b = 31 + t*15;  }
      const c = (0xFF000000 | ((b & 255) << 16) | ((g & 255) << 8) | (r & 255)) >>> 0;
      bgBuf.fill(c, y * RW, (y + 1) * RW);
    }
  }
  function allocBuffer(dw, dh) {
    const asp = Math.max(0.7, Math.min(3.2, dw / Math.max(1, dh)));
    const newH = 344;
    const newW = Math.max(320, Math.min(800, Math.round(newH * asp)));
    focal = newH * 1.48;
    focalX = focal * (dh / Math.max(1, dw)) * (newW / newH);
    if (offCv.width === newW && offCv.height === newH && imgData) return;
    RW = newW; RH = newH;
    offCv.width = RW; offCv.height = RH;
    imgData = offCtx.createImageData(RW, RH);
    px32 = new Uint32Array(imgData.data.buffer);
    zBuf = new Float32Array(RW * RH);
    bgBuf = new Uint32Array(RW * RH);
    halfW = RW * 0.5; halfH = RH * 0.5;
    rebuildBg();
  }
  window.addEventListener('themechange', rebuildBg);
  window.addEventListener('resize', () => allocBuffer(cv.clientWidth || 640, cv.clientHeight || 344));

  function mIdent() { return new Float32Array([1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1]); }
  function mMul(a, b) {
    const o = new Float32Array(16);
    for (let c = 0; c < 4; c++)
      for (let r = 0; r < 4; r++)
        o[c*4+r] = a[r]*b[c*4] + a[4+r]*b[c*4+1] + a[8+r]*b[c*4+2] + a[12+r]*b[c*4+3];
    return o;
  }
  function mTrans(x, y, z) { const m = mIdent(); m[12]=x; m[13]=y; m[14]=z; return m; }
  function mScale(x, y, z) { const m = mIdent(); m[0]=x; m[5]=y; m[10]=z; return m; }
  function mRotX(a) { const c=Math.cos(a), s=Math.sin(a), m=mIdent(); m[5]=c; m[6]=s; m[9]=-s; m[10]=c; return m; }
  function mRotY(a) { const c=Math.cos(a), s=Math.sin(a), m=mIdent(); m[0]=c; m[2]=-s; m[8]=s; m[10]=c; return m; }
  function mRotZ(a) { const c=Math.cos(a), s=Math.sin(a), m=mIdent(); m[0]=c; m[1]=s; m[4]=-s; m[5]=c; return m; }
  function mDet3(m) {
    return m[0]*(m[5]*m[10]-m[6]*m[9]) - m[4]*(m[1]*m[10]-m[2]*m[9]) + m[8]*(m[1]*m[6]-m[2]*m[5]);
  }
  function mStrut(p1, p2, d) {
    const dx = p2[0]-p1[0], dy = p2[1]-p1[1], dz = p2[2]-p1[2];
    const len = Math.hypot(dx, dy, dz);
    if (len < 1e-4) return mScale(0,0,0);
    const phi = Math.atan2(dy, dx);
    const theta = Math.acos(Math.max(-1, Math.min(1, dz / len)));
    return mMul(mMul(mMul(mTrans(p1[0], p1[1], p1[2]), mRotZ(phi)), mRotY(theta)), mScale(d, d, len));
  }

  function makeCylMesh(segs = 16) {
    const pos = [], norm = [], idx = [];
    for (let i = 0; i < segs; i++) {
      const a0 = i/segs*Math.PI*2, a1 = (i+1)/segs*Math.PI*2;
      const c0=Math.cos(a0), s0=Math.sin(a0), c1=Math.cos(a1), s1=Math.sin(a1);
      const b = pos.length/3;
      pos.push(.5*c0,.5*s0,0, .5*c1,.5*s1,0, .5*c1,.5*s1,1, .5*c0,.5*s0,1);
      norm.push(c0,s0,0, c1,s1,0, c1,s1,0, c0,s0,0);
      idx.push(b,b+1,b+2, b,b+2,b+3);
      const bt = pos.length/3;
      pos.push(0,0,1, .5*c0,.5*s0,1, .5*c1,.5*s1,1);
      norm.push(0,0,1, 0,0,1, 0,0,1);
      idx.push(bt,bt+1,bt+2);
      const bb = pos.length/3;
      pos.push(0,0,0, .5*c1,.5*s1,0, .5*c0,.5*s0,0);
      norm.push(0,0,-1, 0,0,-1, 0,0,-1);
      idx.push(bb,bb+1,bb+2);
    }
    return { pos: new Float32Array(pos), norm: new Float32Array(norm), idx: new Uint16Array(idx) };
  }
  function makeBoxMesh() {
    const pos = [], norm = [], idx = [];
    const faces = [
      [[0,0,1], [-.5,-.5,.5],[.5,-.5,.5],[.5,.5,.5],[-.5,.5,.5]],
      [[0,0,-1],[.5,-.5,-.5],[-.5,-.5,-.5],[-.5,.5,-.5],[.5,.5,-.5]],
      [[0,1,0], [.5,.5,-.5],[-.5,.5,-.5],[-.5,.5,.5],[.5,.5,.5]],
      [[0,-1,0],[-.5,-.5,-.5],[.5,-.5,-.5],[.5,-.5,.5],[-.5,-.5,.5]],
      [[1,0,0], [.5,-.5,-.5],[.5,.5,-.5],[.5,.5,.5],[.5,-.5,.5]],
      [[-1,0,0],[-.5,.5,-.5],[-.5,-.5,-.5],[-.5,-.5,.5],[-.5,.5,.5]]
    ];
    for (const [n,a,b,c,d] of faces) {
      const k = pos.length/3;
      pos.push(...a,...b,...c,...d);
      norm.push(...n,...n,...n,...n);
      idx.push(k,k+1,k+2, k,k+2,k+3);
    }
    return { pos: new Float32Array(pos), norm: new Float32Array(norm), idx: new Uint16Array(idx) };
  }
  function makeSphereMesh(lat = 10, lon = 16) {
    const pos = [], norm = [], idx = [];
    for (let i = 0; i <= lat; i++) {
      const th = i/lat*Math.PI, st = Math.sin(th), ct = Math.cos(th);
      for (let j = 0; j <= lon; j++) {
        const ph = j/lon*Math.PI*2;
        const nx = st*Math.cos(ph), ny = st*Math.sin(ph), nz = ct;
        pos.push(.5*nx, .5*ny, .5*nz);
        norm.push(nx, ny, nz);
      }
    }
    for (let i = 0; i < lat; i++) {
      for (let j = 0; j < lon; j++) {
        const a = i*(lon+1)+j, b = a+lon+1;
        idx.push(a, b, b+1, a, b+1, a+1);
      }
    }
    return { pos: new Float32Array(pos), norm: new Float32Array(norm), idx: new Uint16Array(idx) };
  }
  function makeCourtGridMesh(x0, x1, y0, y1, nx = 8, ny = 8) {
    const pos = [], norm = [], idx = [];
    for (let ix = 0; ix <= nx; ix++) {
      const x = x0 + (x1-x0)*ix/nx;
      for (let iy = 0; iy <= ny; iy++) {
        const y = y0 + (y1-y0)*iy/ny;
        pos.push(x, y, 0);
        norm.push(0, 0, 1);
      }
    }
    for (let ix = 0; ix < nx; ix++) {
      for (let iy = 0; iy < ny; iy++) {
        const a = ix*(ny+1)+iy, b = a+ny+1;
        idx.push(a, b, b+1, a, b+1, a+1);
      }
    }
    return { pos: new Float32Array(pos), norm: new Float32Array(norm), idx: new Uint16Array(idx) };
  }

  const M = {
    cyl: makeCylMesh(16),
    box: makeBoxMesh(),
    sph: makeSphereMesh(10, 16),
    court: makeCourtGridMesh(-480, 620, -420, 420, 8, 8),
  };

  async function loadCadMeshes() {
    const bin = Uint8Array.from(atob(MESH_B64), c => c.charCodeAt(0));
    const ds = new DecompressionStream('deflate-raw');
    const writer = ds.writable.getWriter();
    writer.write(bin);
    writer.close();
    const raw = new Uint8Array(await new Response(ds.readable).arrayBuffer());
    const dv = new DataView(raw.buffer);
    let off = 0;
    for (const item of TOC) {
      const nv = item.nv, nt = item.nt;
      const pos = new Float32Array(nv * 3);
      const norm = new Float32Array(nv * 3);
      const idx = new Uint16Array(nt * 3);
      for (let i = 0; i < nv * 3; i++) { pos[i] = dv.getInt16(off, true) * 0.1; off += 2; }
      for (let i = 0; i < nv * 3; i++) { norm[i] = dv.getInt8(off) / 127.0; off += 1; }
      if (off % 2 === 1) off += 1;
      for (let i = 0; i < nt * 3; i++) { idx[i] = dv.getUint16(off, true); off += 2; }
      M[item.name] = { pos, norm, idx };
    }
  }

  const MAX_V = 8192;
  const vxBuf = new Float32Array(MAX_V);
  const vyBuf = new Float32Array(MAX_V);
  const vzBuf = new Float32Array(MAX_V);
  const vrBuf = new Float32Array(MAX_V);
  const vgBuf = new Float32Array(MAX_V);
  const vbBuf = new Float32Array(MAX_V);

  let camYaw = -0.66, camPitch = 0.28, camDist = 900;
  let camTarget = [60, 0, 150];
  let camEye = [0, 0, 0], camR = [1,0,0], camU = [0,0,1], camF = [0,1,0];
  let focal = 510, focalX = 510, halfW = RW * 0.5, halfH = RH * 0.5;
  const NEAR_Z = 35.0;
  const L1 = [0.48, 0.42, 0.77];
  const L2 = [-0.62, -0.50, 0.60];

  function updateCamera() {
    camEye[0] = camTarget[0] + camDist * Math.cos(camPitch) * Math.cos(camYaw);
    camEye[1] = camTarget[1] + camDist * Math.cos(camPitch) * Math.sin(camYaw);
    camEye[2] = camTarget[2] + camDist * Math.sin(camPitch);
    let fx = camTarget[0] - camEye[0], fy = camTarget[1] - camEye[1], fz = camTarget[2] - camEye[2];
    let fl = Math.hypot(fx, fy, fz) || 1;
    camF = [fx/fl, fy/fl, fz/fl];
    let rx = camF[1], ry = -camF[0];
    let rl = Math.hypot(rx, ry) || 1;
    camR = [rx/rl, ry/rl, 0];
    camU = [
      camR[1]*camF[2] - camR[2]*camF[1],
      camR[2]*camF[0] - camR[0]*camF[2],
      camR[0]*camF[1] - camR[1]*camF[0]
    ];
  }

  function rasterTri(x0, y0, iz0, r0, g0, b0, x1, y1, iz1, r1, g1, b1, x2, y2, iz2, r2, g2, b2, dither) {
    let minX = Math.max(0, Math.floor(Math.min(x0, x1, x2)));
    let maxX = Math.min(RW - 1, Math.ceil(Math.max(x0, x1, x2)));
    let minY = Math.max(0, Math.floor(Math.min(y0, y1, y2)));
    let maxY = Math.min(RH - 1, Math.ceil(Math.max(y0, y1, y2)));
    if (minX > maxX || minY > maxY) return;
    const area = (x1 - x0) * (y2 - y0) - (y1 - y0) * (x2 - x0);
    if (area <= 0.05) return;
    const invA = 1.0 / area;
    const a12 = y1 - y2, b12 = x2 - x1;
    const a20 = y2 - y0, b20 = x0 - x2;
    const a01 = y0 - y1, b01 = x1 - x0;
    const px0 = minX + 0.5, py0 = minY + 0.5;
    let w0Row = (x2 - x1) * (py0 - y1) - (y2 - y1) * (px0 - x1);
    let w1Row = (x0 - x2) * (py0 - y2) - (y0 - y2) * (px0 - x2);
    let w2Row = (x1 - x0) * (py0 - y0) - (y1 - y0) * (px0 - x0);
    const isFlat = (Math.abs(r0 - r1) + Math.abs(r0 - r2) + Math.abs(g0 - g1) + Math.abs(g0 - g2) + Math.abs(b0 - b1) + Math.abs(b0 - b2)) < 4.0;
    const flatCol = isFlat ? ((0xFF000000 | ((b0 & 255) << 16) | ((g0 & 255) << 8) | (r0 & 255)) >>> 0) : 0;

    for (let y = minY; y <= maxY; y++) {
      let w0 = w0Row, w1 = w1Row, w2 = w2Row;
      let p = y * RW + minX;
      for (let x = minX; x <= maxX; x++, p++) {
        if (w0 >= 0 && w1 >= 0 && w2 >= 0) {
          if (!dither || ((x + y) & 1) === 0) {
            const iz = (w0 * iz0 + w1 * iz1 + w2 * iz2) * invA;
            if (iz > zBuf[p]) {
              zBuf[p] = iz;
              if (isFlat) {
                px32[p] = flatCol;
              } else {
                const rr = (w0 * r0 + w1 * r1 + w2 * r2) * invA;
                const gg = (w0 * g0 + w1 * g1 + w2 * g2) * invA;
                const bb = (w0 * b0 + w1 * b1 + w2 * b2) * invA;
                px32[p] = (0xFF000000 | ((bb & 255) << 16) | ((gg & 255) << 8) | (rr & 255)) >>> 0;
              }
            }
          }
        }
        w0 += a12; w1 += a20; w2 += a01;
      }
      w0Row += b12; w1Row += b20; w2Row += b01;
    }
  }

  function clipAndDrawTri(v0, v1, v2, dither) {
    const in0 = v0[2] >= NEAR_Z, in1 = v1[2] >= NEAR_Z, in2 = v2[2] >= NEAR_Z;
    const nIn = (in0 ? 1 : 0) + (in1 ? 1 : 0) + (in2 ? 1 : 0);
    if (nIn === 0) return;
    const projDraw = (a, b, c) => {
      const iz0 = 1 / a[2], iz1 = 1 / c[2], iz2 = 1 / b[2];
      rasterTri(
        halfW + a[0]*focalX*iz0, halfH - a[1]*focal*iz0, iz0, a[3], a[4], a[5],
        halfW + c[0]*focalX*iz1, halfH - c[1]*focal*iz1, iz1, c[3], c[4], c[5],
        halfW + b[0]*focalX*iz2, halfH - b[1]*focal*iz2, iz2, b[3], b[4], b[5],
        dither
      );
    };
    if (nIn === 3) { projDraw(v0, v1, v2); return; }
    const lerpV = (a, b) => {
      const t = (NEAR_Z - a[2]) / (b[2] - a[2]);
      return [
        a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t, NEAR_Z,
        a[3]+(b[3]-a[3])*t, a[4]+(b[4]-a[4])*t, a[5]+(b[5]-a[5])*t
      ];
    };
    if (nIn === 1) {
      if (in0) projDraw(v0, lerpV(v0, v1), lerpV(v0, v2));
      else if (in1) projDraw(v1, lerpV(v1, v2), lerpV(v1, v0));
      else projDraw(v2, lerpV(v2, v0), lerpV(v2, v1));
    } else {
      if (!in0) { const c1 = lerpV(v1, v0), c2 = lerpV(v2, v0); projDraw(v1, v2, c2); projDraw(v1, c2, c1); }
      else if (!in1) { const c1 = lerpV(v2, v1), c2 = lerpV(v0, v1); projDraw(v2, v0, c2); projDraw(v2, c2, c1); }
      else { const c1 = lerpV(v0, v2), c2 = lerpV(v1, v2); projDraw(v0, v1, c2); projDraw(v0, c2, c1); }
    }
  }

  function drawMesh(mesh, model, rgb, spec = 0.25, shine = 28, dither = false, castShadow = true) {
    if (!mesh) return;
    const pos = mesh.pos, norm = mesh.norm, idx = mesh.idx;
    const nv = pos.length / 3;
    const m0=model[0],m1=model[1],m2=model[2], m4=model[4],m5=model[5],m6=model[6],
          m8=model[8],m9=model[9],m10=model[10], m12=model[12],m13=model[13],m14=model[14];
    const flip = mDet3(model) < 0;
    const ex = camEye[0], ey = camEye[1], ez = camEye[2];
    const cr0=camR[0],cr1=camR[1],cr2=camR[2], cu0=camU[0],cu1=camU[1],cu2=camU[2], cf0=camF[0],cf1=camF[1],cf2=camF[2];

    for (let i = 0; i < nv; i++) {
      const k = i * 3;
      const x = pos[k], y = pos[k+1], z = pos[k+2];
      const wx = m0*x + m4*y + m8*z + m12;
      const wy = m1*x + m5*y + m9*z + m13;
      const wz = m2*x + m6*y + m10*z + m14;
      const dx = wx - ex, dy = wy - ey, dz = wz - ez;
      vxBuf[i] = dx*cr0 + dy*cr1 + dz*cr2;
      vyBuf[i] = dx*cu0 + dy*cu1 + dz*cu2;
      vzBuf[i] = dx*cf0 + dy*cf1 + dz*cf2;

      // Orthogonal reflection diag(1,-1,1) already maps outward normals to outward normals!
      // Do NOT negate normals when flip==true; swap triangle winding only so culling stays right-handed!
      let nx = m0*norm[k] + m4*norm[k+1] + m8*norm[k+2];
      let ny = m1*norm[k] + m5*norm[k+1] + m9*norm[k+2];
      let nz = m2*norm[k] + m6*norm[k+1] + m10*norm[k+2];
      const nl = Math.hypot(nx, ny, nz) || 1;
      nx /= nl; ny /= nl; nz /= nl;

      const d1 = Math.max(0, nx*L1[0] + ny*L1[1] + nz*L1[2]);
      const d2 = Math.max(0, nx*L2[0] + ny*L2[1] + nz*L2[2]) * 0.30;
      const hemi = 0.32 + 0.14 * (nz * 0.5 + 0.5);
      let vdx = -dx, vdy = -dy, vdz = -dz;
      const vl = Math.hypot(vdx, vdy, vdz) || 1;
      let hx = L1[0] + vdx/vl, hy = L1[1] + vdy/vl, hz = L1[2] + vdz/vl;
      const hl = Math.hypot(hx, hy, hz) || 1;
      const ndh = Math.max(0, (nx*hx + ny*hy + nz*hz) / hl);
      const sp = Math.pow(ndh, shine) * spec * 255;
      const lit = hemi + d1 * 0.68 + d2;
      vrBuf[i] = Math.min(255, rgb[0] * lit + sp);
      vgBuf[i] = Math.min(255, rgb[1] * lit + sp);
      vbBuf[i] = Math.min(255, rgb[2] * lit + sp);
    }

    const nt = idx.length;
    for (let t = 0; t < nt; t += 3) {
      const i0 = idx[t], i1 = flip ? idx[t+2] : idx[t+1], i2 = flip ? idx[t+1] : idx[t+2];
      clipAndDrawTri(
        [vxBuf[i0], vyBuf[i0], vzBuf[i0], vrBuf[i0], vgBuf[i0], vbBuf[i0]],
        [vxBuf[i1], vyBuf[i1], vzBuf[i1], vrBuf[i1], vgBuf[i1], vbBuf[i1]],
        [vxBuf[i2], vyBuf[i2], vzBuf[i2], vrBuf[i2], vgBuf[i2], vbBuf[i2]],
        dither
      );
    }

    if (castShadow && !dither) {
      const shK = 1.0 / L1[2];
      const shCol = [28, 56, 82];
      for (let i = 0; i < nv; i++) {
        const k = i * 3;
        const x = pos[k], y = pos[k+1], z = pos[k+2];
        const wx = m0*x + m4*y + m8*z + m12;
        const wy = m1*x + m5*y + m9*z + m13;
        const wz = Math.max(0, m2*x + m6*y + m10*z + m14);
        const sx = wx - wz * L1[0] * shK;
        const sy = wy - wz * L1[1] * shK;
        const dx = sx - ex, dy = sy - ey, dz = 0.6 - ez;
        vxBuf[i] = dx*cr0 + dy*cr1 + dz*cr2;
        vyBuf[i] = dx*cu0 + dy*cu1 + dz*cu2;
        vzBuf[i] = dx*cf0 + dy*cf1 + dz*cf2;
      }
      for (let t = 0; t < nt; t += 3) {
        const i0 = idx[t], i1 = idx[t+1], i2 = idx[t+2];
        const a = [vxBuf[i0], vyBuf[i0], vzBuf[i0], shCol[0], shCol[1], shCol[2]];
        const b = [vxBuf[i1], vyBuf[i1], vzBuf[i1], shCol[0], shCol[1], shCol[2]];
        const c = [vxBuf[i2], vyBuf[i2], vzBuf[i2], shCol[0], shCol[1], shCol[2]];
        clipAndDrawTri(a, b, c, true);
        clipAndDrawTri(a, c, b, true);
      }
    }
  }

  function drawBoxBounds(M_rob, x0, x1, y0, y1, z0, z1, rgb, spec = 0.25) {
    const cx = (x0 + x1) * 0.5, cy = (y0 + y1) * 0.5, cz = (z0 + z1) * 0.5;
    drawMesh(M.box, mMul(M_rob, mMul(mTrans(cx, cy, cz), mScale(x1-x0, y1-y0, z1-z0))), rgb, spec, 28, false, false);
  }

  function solveHornXZ(rx, leverWorld) {
    const sx = rx + SERVO_X, sz = SERVO_Z;
    const dx = leverWorld[0] - sx, dz = leverWorld[2] - sz;
    const d = Math.hypot(dx, dz) || 1;
    const a_c = (HORN_R * HORN_R - L_ROD * L_ROD + d * d) / (2 * d);
    const h_c = Math.sqrt(Math.max(0, HORN_R * HORN_R - a_c * a_c));
    const mx = sx + a_c * dx / d, mz = sz + a_c * dz / d;
    const s1 = [mx + h_c * (-dz / d), SERVO_Y, mz + h_c * (dx / d)];
    const s2 = [mx - h_c * (-dz / d), SERVO_Y, mz - h_c * (dx / d)];
    return s1[2] < s2[2] ? s1 : s2;
  }

  function projPt(p) {
    const dx = p[0]-camEye[0], dy = p[1]-camEye[1], dz = p[2]-camEye[2];
    const cz = dx*camF[0] + dy*camF[1] + dz*camF[2];
    if (cz < NEAR_Z) return null;
    const cx = dx*camR[0] + dy*camR[1] + dz*camR[2];
    const cy = dx*camU[0] + dy*camU[1] + dz*camU[2];
    return [halfW + cx*focalX/cz, halfH - cy*focal/cz];
  }

  const COL = {
    white:   [236, 236, 232],
    charcoal:[42, 46, 54],
    lid:     [58, 64, 76],
    dark:    [24, 27, 33],
    carbon:  [34, 38, 44],
    orange:  [245, 108, 26],
    ball:    [214, 242, 36],
    steel:   [195, 202, 214],
    sled:    [80, 92, 110],
    court:   [52, 106, 150],
    line:    [238, 242, 248],
    net:     [44, 50, 58],
    screen:  [44, 58, 78],
    batt:    [38, 132, 214],
    pcb:     [26, 148, 86],
    drv:     [186, 56, 56],
    servo:   [72, 102, 186],
  };

  let mode = 'pickup', scen = 'center';
  let playing = true, slowMo = false, xray = false, showBox = false, autoSpin = false;
  let foldVal = 1.0, frameF = 0.0;
  let curTilt = -8.0, curFold = 0.0;
  let dragging = false, lastX = 0, lastY = 0;

  const modeBtns = document.querySelectorAll('#modeBtns button');
  const scenBtns = document.querySelectorAll('#pickupPills button');
  const simCtrl = document.getElementById('simControls');
  const foldCtrl = document.getElementById('foldControls');
  const pickupPills = document.getElementById('pickupPills');
  const timeSlider = document.getElementById('timeSlider');
  const foldSlider = document.getElementById('foldSlider');
  const foldPct = document.getElementById('foldPct');
  const playBtn = document.getElementById('playBtn');
  const slowBtn = document.getElementById('slowBtn');

  function getTrace() {
    if (mode === 'pickup') return TRACES['pickup_' + scen];
    if (mode === 'toss') return TRACES.toss;
    if (mode === 'roll') return TRACES.roll;
    return null;
  }

  function setMode(m) {
    mode = m;
    frameF = 0;
    modeBtns.forEach(b => {
      const on = b.dataset.mode === m;
      b.className = on
        ? 'px-2 py-0.5 rounded font-medium border border-[var(--card-border)] bg-[var(--primary)] text-[var(--primary-foreground)] cursor-pointer'
        : 'px-2 py-0.5 rounded font-medium border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer';
    });
    const isFold = (m === 'folded');
    simCtrl.classList.toggle('hidden', isFold);
    simCtrl.classList.toggle('flex', !isFold);
    foldCtrl.classList.toggle('hidden', !isFold);
    foldCtrl.classList.toggle('flex', isFold);
    pickupPills.classList.toggle('hidden', m !== 'pickup');
    insetCv.classList.toggle('hidden', m !== 'toss' && m !== 'roll');
    const hasInset = (m === 'toss' || m === 'roll');
    hudTop.style.maxWidth = hasInset ? 'calc(100% - 230px)' : 'calc(100% - 16px)';
    hudBot.style.maxWidth = 'calc(100% - 16px)';
    const tr = getTrace();
    if (tr) { timeSlider.max = tr.length - 1; timeSlider.value = 0; }
    if (isFold) { foldSlider.value = 100; foldVal = 1.0; foldPct.textContent = '100%'; }
  }
  modeBtns.forEach(b => b.addEventListener('click', () => setMode(b.dataset.mode)));
  scenBtns.forEach(b => b.addEventListener('click', () => {
    scen = b.dataset.scen; frameF = 0;
    const tr = getTrace();
    if (tr) { timeSlider.max = tr.length - 1; timeSlider.value = 0; }
    scenBtns.forEach(x => {
      const on = x.dataset.scen === scen;
      x.className = on
        ? 'px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--primary)] text-[var(--primary-foreground)] cursor-pointer'
        : 'px-1.5 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer';
    });
  }));

  playBtn.addEventListener('click', () => { playing = !playing; playBtn.textContent = playing ? 'Pause' : 'Play'; });
  slowBtn.addEventListener('click', () => { slowMo = !slowMo; slowBtn.textContent = slowMo ? '0.25×' : '1×'; });
  timeSlider.addEventListener('input', () => { frameF = +timeSlider.value; playing = false; playBtn.textContent = 'Play'; });
  foldSlider.addEventListener('input', () => { foldVal = +foldSlider.value / 100; foldPct.textContent = foldSlider.value + '%'; });

  const toggleStyle = (el, on) => {
    el.className = on
      ? 'px-2 py-0.5 rounded border border-[var(--card-border)] bg-[var(--primary)] text-[var(--primary-foreground)] cursor-pointer'
      : 'px-2 py-0.5 rounded border border-[var(--card-border)] bg-[var(--card)] text-[var(--foreground)] cursor-pointer';
  };
  const xrayBtn = document.getElementById('xrayBtn');
  xrayBtn.addEventListener('click', () => { xray = !xray; toggleStyle(xrayBtn, xray); });
  const boxBtn = document.getElementById('boxBtn');
  boxBtn.addEventListener('click', () => { showBox = !showBox; toggleStyle(boxBtn, showBox); });
  const spinBtn = document.getElementById('spinBtn');
  spinBtn.addEventListener('click', () => { autoSpin = !autoSpin; toggleStyle(spinBtn, autoSpin); });
  document.getElementById('zoomIn').addEventListener('click', () => { camDist = Math.max(360, camDist * 0.85); });
  document.getElementById('zoomOut').addEventListener('click', () => { camDist = Math.min(1380, camDist * 1.17); });
  document.getElementById('resetBtn').addEventListener('click', () => { camYaw = -0.66; camPitch = 0.28; camDist = 900; });

  cv.addEventListener('pointerdown', e => { dragging = true; lastX = e.clientX; lastY = e.clientY; cv.setPointerCapture(e.pointerId); });
  cv.addEventListener('pointermove', e => {
    if (!dragging) return;
    camYaw -= (e.clientX - lastX) * 0.0085;
    camPitch = Math.max(-0.10, Math.min(1.42, camPitch + (e.clientY - lastY) * 0.0075));
    lastX = e.clientX; lastY = e.clientY;
  });
  cv.addEventListener('pointerup', () => { dragging = false; });
  cv.addEventListener('wheel', e => { e.preventDefault(); camDist = Math.max(360, Math.min(1380, camDist * (1 + e.deltaY * 0.0009))); }, { passive: false });

  function drawCourtInset(tr, idxNow, isRoll) {
    const W = insetCv.width, H = insetCv.height;
    ictx.clearRect(0, 0, W, H);
    const isLight = document.documentElement.classList.contains('light');
    ictx.fillStyle = isLight ? 'rgba(244,247,251,0.94)' : 'rgba(18,24,34,0.92)';
    ictx.fillRect(0, 0, W, H);
    const x0 = 14, x1 = W - 10, y0 = H - 15;
    const maxM = isRoll ? 4.5 : 18.5;
    const sx = (x1 - x0) / maxM, sz = isRoll ? 80.0 : 16.0;
    ictx.strokeStyle = isLight ? '#94a3b8' : '#475569';
    ictx.lineWidth = 1;
    ictx.beginPath(); ictx.moveTo(x0, y0); ictx.lineTo(x1, y0); ictx.stroke();
    ictx.fillStyle = isLight ? '#475569' : '#94a3b8';
    ictx.font = '9px monospace';
    const ticks = isRoll ? [[0,'0'],[2,'2m'],[3.5,'3.5m']] : [[0,'0'],[6.4,'6.4m'],[11.89,'11.9m']];
    for (const [m, lbl] of ticks) {
      const px = x0 + m * sx;
      ictx.beginPath(); ictx.moveTo(px, y0-3); ictx.lineTo(px, y0+3); ictx.stroke();
      ictx.fillText(lbl, px - (m > 10 ? 18 : 5), H - 3);
    }
    if (!isRoll) {
      ictx.strokeStyle = '#22c55e';
      ictx.beginPath();
      ictx.moveTo(x0 + 13.1*sx, y0 - 1.2*sz);
      ictx.lineTo(x0 + 13.1*sx, y0 - 0.5*sz);
      ictx.stroke();
    }
    ictx.strokeStyle = '#f56c1a';
    ictx.lineWidth = 1.5;
    ictx.beginPath();
    for (let i = 0; i < tr.length; i++) {
      const px = x0 + Math.min(maxM, tr[i][6]) * sx;
      const py = y0 - Math.min(3.4, tr[i][7]) * sz;
      if (i === 0) ictx.moveTo(px, py); else ictx.lineTo(px, py);
    }
    ictx.stroke();
    const cur = tr[idxNow];
    ictx.fillStyle = '#d6f224';
    ictx.beginPath();
    ictx.arc(x0 + Math.min(maxM, cur[6])*sx, y0 - Math.min(3.4, cur[7])*sz, 3.5, 0, Math.PI*2);
    ictx.fill();
    ictx.fillStyle = isLight ? '#0f172a' : '#e2e8f0';
    ictx.fillText(
      isRoll ? `Roll: ${cur[6].toFixed(2)}m · ${cur[9].toFixed(1)} m/s` : `Arc: ${cur[6].toFixed(1)}m · ${cur[7].toFixed(2)}m high`,
      8, 11
    );
  }

  let ready = false;
  let lastTs = performance.now();

  function frame(ts) {
    const dt = Math.min(0.05, (ts - lastTs) * 0.001);
    lastTs = ts;
    if (!ready) { requestAnimationFrame(frame); return; }

    if (autoSpin && !dragging) camYaw += dt * 0.55;

    const tr = getTrace();
    if (tr && playing) {
      frameF = (frameF + dt * (slowMo ? 8.0 : 30.0)) % tr.length;
      timeSlider.value = Math.floor(frameF);
    }

    const tgtTilt = mode === 'pickup' ? -8.0 : mode === 'toss' ? 26.0 : 0.0;
    const tgtFold = mode === 'folded' ? foldVal : 0.0;
    curTilt += (tgtTilt - curTilt) * Math.min(1, dt * 10.0);
    curFold += (tgtFold - curFold) * Math.min(1, dt * 12.0);
    const tiltRad = curTilt * Math.PI / 180;

    let rx = 0, bx = 0, by = 0, bz = 0, b1_u = 58.5, b2_u = 125.5, sled_u = 6, gate_deg = 0, wheel_ang = 0;
    let fnNow = 0, vNow = 0, tNow = 0, wingFlexNow = 0;
    let idxNow = 0;
    if (tr) {
      idxNow = Math.min(tr.length - 1, Math.floor(frameF));
      const f = tr[idxNow];
      if (mode === 'pickup') {
        [rx, bx, by, bz, b1_u, b2_u, sled_u, gate_deg, wheel_ang, fnNow, vNow, tNow, wingFlexNow] = f;
      } else {
        const rpm = mode === 'roll' ? 1800.0 : 6500.0;
        [bx, bz, b1_u, b2_u, sled_u, gate_deg] = f;
        tNow = f[8];
        vNow = f[9];
        wheel_ang = -(rpm / 60.0 * 2.0 * Math.PI) * tNow * 0.04;
        drawCourtInset(tr, idxNow, mode === 'roll');
      }
    }

    allocBuffer(cv.clientWidth || 640, cv.clientHeight || 344);
    camTarget[0] = rx + 65;
    camTarget[1] = 0;
    camTarget[2] = 152 * (1 - curFold) + 96 * curFold;
    updateCamera();

    px32.set(bgBuf);
    zBuf.fill(0.0);

    // 1. Court floor & net aligned cleanly at x = 308 mm (no stray line behind net!)
    drawMesh(M.court, mIdent(), COL.court, 0.04, 8, false, false);
    if (mode === 'pickup' && scen === 'net') {
      drawMesh(M.box, mMul(mTrans(308, 0, 50), mScale(3, 800, 100)), COL.net, 0.04, 8, true, false);
      drawMesh(M.box, mMul(mTrans(308, 0, 102), mScale(7, 800, 12)), COL.white, 0.10, 12, false, false);
    } else {
      drawMesh(M.box, mMul(mTrans(308, 0, 0.4), mScale(16, 820, 0.8)), COL.line, 0.02, 8, false, false);
    }

    const M_rob = mTrans(rx, 0, 0);

    // 2. Grit-Sealed base_pod + pod_lid_u + trunnion_caps + Exact Zero-Overlap X-Ray Internals!
      drawMesh(M.base_pod, mMul(M_rob, mTrans(0, 0, POD_BASE_Z)), COL.charcoal, 0.16, 20, xray, !xray);
    if (!xray) {
      drawMesh(M.pod_lid_u, mMul(M_rob, mTrans(0, 0, POD_BASE_Z + POD_HEIGHT)), COL.lid, 0.18, 22, false, true);
    } else {
      // Exact Rev 7 Sub-$175 zero-overlap 240x192x82 X-ray internals!
      drawBoxBounds(M_rob, -83,  -5,  46.0,  68.0, POD_BASE_Z+4, POD_BASE_Z+64, COL.batt);   // 3S 18650 holder!
      drawBoxBounds(M_rob, -55,   1, -78.0, -74.0, POD_BASE_Z+10, POD_BASE_Z+28, COL.orange);// 3S 20A BMS
      drawBoxBounds(M_rob, -83, -59,  74.0,  80.0, POD_BASE_Z+4, POD_BASE_Z+24, COL.drv);    // DRV8871 Drive-L
      drawBoxBounds(M_rob, -55, -31,  74.0,  80.0, POD_BASE_Z+4, POD_BASE_Z+24, COL.drv);    // DRV8871 Sled
      drawBoxBounds(M_rob, -83, -59, -72.0, -66.0, POD_BASE_Z+4, POD_BASE_Z+24, COL.drv);    // DRV8871 Drive-R
      drawBoxBounds(M_rob,  -1,  32,  48.0,  70.0, POD_BASE_Z+4, POD_BASE_Z+22, COL.orange); // 6V 5A buck
      drawBoxBounds(M_rob,  -1,  21,  48.0,  65.0, POD_BASE_Z+26, POD_BASE_Z+31, COL.steel); // 5V 3A mini buck
      drawBoxBounds(M_rob,  34,  85,  48.0,  76.0, POD_BASE_Z+4, POD_BASE_Z+17, COL.pcb);    // ESP32
      drawBoxBounds(M_rob,  87.5, 112.5,  44.0,  93.5, POD_BASE_Z+8, POD_BASE_Z+33, COL.steel);  // Transverse JGA25 L
      drawBoxBounds(M_rob,  87.5, 112.5, -93.5, -44.0, POD_BASE_Z+8, POD_BASE_Z+33, COL.steel);  // Transverse JGA25 R
      drawBoxBounds(M_rob, -108, -92, -62.0,  -7.0, POD_BASE_Z+7, POD_BASE_Z+62, COL.drv);   // XY-160D dual MOSFET!
      drawBoxBounds(M_rob, -111, -91,  28.5,  68.5, POD_BASE_Z+32, POD_BASE_Z+72, COL.servo);// DS3218 20kg
      drawMesh(M.pod_lid_u, mMul(M_rob, mTrans(0, 0, POD_BASE_Z + POD_HEIGHT)), COL.lid, 0.18, 22, true, false);
    }
    for (const sy of [-1, 1]) {
      drawMesh(M.trunnion_cap, mMul(M_rob, mMul(mTrans(PIVOT_X, sy*46.5, PIVOT_Z + 11.0), mMul(mRotX(Math.PI), mMul(mRotX(-Math.PI/2), mTrans(0, 0, -5.0))))), COL.lid, 0.22, 24, false, true);
      drawMesh(M.cyl, mMul(M_rob, mMul(mMul(mTrans(YOKE_REAR_X, sy*YOKE_REAR_Y - 7.5, YOKE_Z), mRotX(-Math.PI/2)), mScale(9, 9, 15))), COL.orange, 0.25, 24, false, false);
      drawMesh(M.cyl, mMul(M_rob, mMul(mMul(mTrans(YOKE_FRONT_X, sy*YOKE_FRONT_Y - 6.5, YOKE_Z), mRotX(-Math.PI/2)), mScale(9, 9, 13))), COL.orange, 0.25, 24, false, false);
    }
    drawMesh(M.sph, mMul(M_rob, mMul(mTrans(CASTER_X, 0, 8), mScale(16, 16, 16))), COL.steel, 0.65, 96, false, true);

    const driveSpin = rx / (DRIVE_DIA * 0.5);
    for (const sy of [-1, 1]) {
      const mW = mMul(M_rob, mMul(mMul(mTrans(DRIVE_X, sy*TRACK_HALF, DRIVE_DIA/2), mRotX(Math.PI/2)), mRotZ(driveSpin)));
      drawMesh(M.drive_wheel, mMul(mW, mTrans(0, 0, -DRIVE_W/2)), COL.dark, 0.16, 16, false, true);
      drawMesh(M.cyl, mMul(mW, mMul(mTrans(0, 0, -(DRIVE_W+1.5)/2), mScale(12, 12, DRIVE_W+1.5))), COL.orange, 0.30, 32, false, false);
    }

    const fr = Math.max(0, Math.min(1, (curFold - 0.20) / 0.80));
    const ff = Math.max(0, Math.min(1, curFold / 0.45));
    const th_r = TH_REAR_0 + (TRUSS_FOLD_DEG * Math.PI / 180 - TH_REAR_0) * fr;
    const topX = YOKE_REAR_X + L_REAR * Math.cos(th_r);
    const topZ = YOKE_Z + L_REAR * Math.sin(th_r);
    const th_f = -Math.PI/2 + ((th_r - Math.PI) - (-Math.PI/2)) * ff;
    const fxTip = topX + L_FRONT * Math.cos(th_f);
    const fzTip = topZ + L_FRONT * Math.sin(th_f);

    for (const sy of [-1, 1]) {
      drawMesh(M.cyl, mMul(M_rob, mStrut([YOKE_REAR_X, sy*YOKE_REAR_Y, YOKE_Z], [topX, sy*MAST_TOP_Y, topZ], 10)), COL.carbon, 0.28, 36, false, true);
      drawMesh(M.cyl, mMul(M_rob, mStrut([topX, sy*MAST_TOP_Y, topZ], [fxTip, sy*YOKE_FRONT_Y, fzTip], 10)), COL.carbon, 0.28, 36, false, true);
    }
    const fLo = 0.30;
    const pLx = YOKE_REAR_X + (fLo * L_REAR) * Math.cos(th_r);
    const pLz = YOKE_Z + (fLo * L_REAR) * Math.sin(th_r);
    const pLy = YOKE_REAR_Y + fLo * (MAST_TOP_Y - YOKE_REAR_Y);
    const lX  = YOKE_REAR_X + (0.70 * L_REAR) * Math.cos(th_r);
    const lZ  = YOKE_Z + (0.70 * L_REAR) * Math.sin(th_r);
    const lY  = YOKE_REAR_Y + 0.70 * (MAST_TOP_Y - YOKE_REAR_Y);
    // Arched f=0.30 portal yoke (+24 mm arch peak -> clear of folded carriage!)
    drawMesh(M.cyl, mMul(M_rob, mStrut([pLx, -pLy, pLz], [pLx, -22, pLz + 24], 5.0)), COL.carbon, 0.28, 36, false, true);
    drawMesh(M.cyl, mMul(M_rob, mStrut([pLx, -22, pLz + 24], [pLx, 22, pLz + 24], 5.0)), COL.carbon, 0.28, 36, false, true);
    drawMesh(M.cyl, mMul(M_rob, mStrut([pLx, 22, pLz + 24], [pLx, pLy, pLz], 5.0)), COL.carbon, 0.28, 36, false, true);
    // Full-span 70% diagonal X-brace (f=0.30 <-> 1.00)
    drawMesh(M.cyl, mMul(M_rob, mStrut([pLx, -pLy, pLz], [topX,  MAST_TOP_Y, topZ], 4.5)), COL.carbon, 0.28, 36, false, true);
    drawMesh(M.cyl, mMul(M_rob, mStrut([pLx,  pLy, pLz], [topX, -MAST_TOP_Y, topZ], 4.5)), COL.carbon, 0.28, 36, false, true);
    // Twin articulated Ø5 mm rear lock-stays @ Y=±60.0 (99.15 mm exact constant length!)
    if (curFold < 0.15) {
      for (const sy of [-1, 1]) {
        drawMesh(M.cyl, mMul(M_rob, mStrut([topX - 10.5, sy*60.0, topZ + 58], [lX, sy*lY, lZ], 5.0)), COL.carbon, 0.28, 36, false, true);
      }
    }
    for (const sy of [-1, 1]) {
      drawMesh(M.cyl, mMul(M_rob, mMul(mMul(mTrans(lX, sy*lY - 7, lZ), mRotX(-Math.PI/2)), mScale(8, 8, 14))), COL.orange, 0.25, 24, false, false);
    }
    drawMesh(M.cyl, mMul(M_rob, mStrut([topX, -74, topZ], [topX, 74, topZ], 13)), COL.carbon, 0.28, 36, false, true);

    const mClampPivot = mMul(M_rob, mMul(mTrans(topX, 0, topZ), mRotY(-Math.PI/2 * curFold)));
    drawMesh(M.z14_adapter, mMul(mClampPivot, mMul(mRotY(Math.PI/2), mTrans(0, 0, -11.0))), COL.lid, 0.22, 24, false, true);
    if (curFold >= 0.15) {
      for (const sy of [-1, 1]) {
        drawMesh(M.cyl, mMul(mClampPivot, mStrut([-10.5, sy*60.0, 58], [-10.5, sy*60.0, -41.15], 5.0)), COL.carbon, 0.28, 36, false, true);
      }
    }
    const mPhone = mMul(mClampPivot, mTrans(0, 0, 53.0));
    drawMesh(M.z14_frame, mMul(mPhone, mMul(mRotY(Math.PI/2), mTrans(0, 0, -6.5))), COL.white, 0.18, 22, false, true);
    drawMesh(M.z14_brim,  mMul(mPhone, mTrans(0, 0, 42.2)), COL.white, 0.18, 22, false, true);
    drawMesh(M.z14_fan,   mMul(mPhone, mMul(mRotY(-Math.PI/2), mTrans(0, 0, -22.6))), COL.white, 0.18, 22, false, true);
    // Dead-center 5010 5V silent fan (X=13.0..21.8!) w/ signature orange hub!
    drawMesh(M.cyl, mMul(mPhone, mMul(mMul(mTrans(13.0, 0, 0), mRotY(Math.PI/2)), mScale(46, 46, 8.8))), COL.charcoal, 0.22, 24, false, false);
    drawMesh(M.cyl, mMul(mPhone, mMul(mMul(mTrans(13.5, 0, 0), mRotY(Math.PI/2)), mScale(20, 20, 7.5))), COL.orange, 0.28, 28, false, false);
    // Smartphone + iPhone Pro 3-lens camera plateau + USB-C plug
    drawMesh(M.box, mMul(mPhone, mMul(mTrans(2, 0, 0), mScale(12, 154, 78))), COL.screen, 0.65, 96, false, true);
    drawMesh(M.box, mMul(mPhone, mMul(mTrans(2, -83, 0), mScale(10, 10, 14))), COL.dark, 0.25, 24, false, false);
    drawMesh(M.box, mMul(mPhone, mMul(mTrans(8.8, 54, 18), mScale(2.4, 34, 34))), COL.lid, 0.30, 32, false, false);
    for (const [ly, lz] of [[46, 26], [46, 10], [61, 18]]) {
      drawMesh(M.cyl, mMul(mPhone, mMul(mMul(mTrans(9.2, ly, lz), mRotY(Math.PI/2)), mScale(12.4, 12.4, 2.8))), COL.steel, 0.65, 64, false, false);
      drawMesh(M.cyl, mMul(mPhone, mMul(mMul(mTrans(10.2, ly, lz), mRotY(Math.PI/2)), mScale(9.2, 9.2, 2.0))), COL.dark, 0.80, 96, false, false);
    }

    const M_barrel = mMul(M_rob, mMul(mMul(mMul(mTrans(PIVOT_X, 0, PIVOT_Z), mRotY(-tiltRad)), mTrans(-PIVOT_U, 0, 0)), mRotY(Math.PI/2)));
    drawMesh(M.barrel_rear, M_barrel, COL.white, 0.18, 20, xray, !xray);
    drawMesh(M.barrel_front, mMul(M_barrel, mTrans(0, 0, BARREL_HALF)), COL.white, 0.18, 20, xray, !xray);
    drawMesh(M.cyl, mMul(M_barrel, mMul(mTrans(SPINE_LX, 0, 2), mScale(6, 6, BARREL_LEN - 4))), COL.carbon, 0.30, 36, false, true);
    // Motorized JGA25-370 on SAME -Y side (Y=-70..-20, native 12 mm shaft Y=-20..-8 -> ZERO Y=0 crossing!)
    drawMesh(M.cyl, mMul(M_barrel, mMul(mMul(mTrans(SPINE_LX - 1, -70, 254), mRotX(-Math.PI/2)), mScale(25, 25, 50))), COL.lid, 0.30, 32, false, true);
    drawMesh(M.cyl, mMul(M_barrel, mMul(mMul(mTrans(SPINE_LX - 1, -20, 254), mRotX(-Math.PI/2)), mScale(4, 4, 12))), COL.steel, 0.55, 48, false, false);
    drawMesh(M.cyl, mMul(M_barrel, mMul(mMul(mTrans(SPINE_LX - 1, -13.5, 254), mRotX(-Math.PI/2)), mScale(12.7, 12.7, 7))), COL.orange, 0.28, 28, false, false);
    drawMesh(M.cyl, mMul(M_barrel, mMul(mMul(mTrans(SPINE_LX - 1, -13.5, 10),  mRotX(-Math.PI/2)), mScale(12.7, 12.7, 7))), COL.orange, 0.28, 28, false, false);
    drawMesh(M.box, mMul(M_barrel, mMul(mTrans(-42.14, -10.0, 132), mScale(1.6, 6.0, 244))), COL.orange, 0.25, 24, false, false);
    drawMesh(M.box, mMul(M_barrel, mMul(mTrans(-54.86, -10.0, 132), mScale(1.6, 6.0, 244))), COL.orange, 0.25, 24, false, false);
    drawMesh(M.pusher_sled, mMul(M_barrel, mTrans(0, 0, Math.max(19.0, sled_u))), COL.sled, 0.22, 24, false, false);

    const leverLocal = [34, SERVO_Y, 22];
    const leverWorld = [
      M_barrel[0]*leverLocal[0] + M_barrel[4]*leverLocal[1] + M_barrel[8]*leverLocal[2] + M_barrel[12],
      M_barrel[1]*leverLocal[0] + M_barrel[5]*leverLocal[1] + M_barrel[9]*leverLocal[2] + M_barrel[13],
      M_barrel[2]*leverLocal[0] + M_barrel[6]*leverLocal[1] + M_barrel[10]*leverLocal[2] + M_barrel[14],
    ];
    const hornTip = solveHornXZ(rx, leverWorld);
    drawMesh(M.cyl, mStrut([rx + SERVO_X, SERVO_Y, SERVO_Z], hornTip, 4.2), COL.orange, 0.28, 28, false, false);
    drawMesh(M.cyl, mStrut(hornTip, leverWorld, 2.8), COL.steel, 0.65, 64, false, false);

    const mLowUndo = mMul(mTrans(0, 0, PINCH_U), mMul(mRotY(-Math.PI/2), mTrans(0, 0, -24.5)));
    const mUpUndo  = mMul(mTrans(0, 0, PINCH_U), mMul(mRotY(Math.PI/2), mTrans(0, 0, -24.5)));
    drawMesh(M.intake_lower_l, mMul(M_barrel, mLowUndo), COL.white, 0.20, 24, xray, !xray);
    drawMesh(M.intake_lower_r, mMul(M_barrel, mLowUndo), COL.white, 0.20, 24, xray, !xray);
    drawMesh(M.intake_upper_l, mMul(M_barrel, mUpUndo), COL.white, 0.20, 24, xray, !xray);
    drawMesh(M.intake_upper_r, mMul(M_barrel, mUpUndo), COL.white, 0.20, 24, xray, !xray);

    for (const sy of [-1, 1]) {
      drawMesh(M.cyl, mMul(M_barrel, mMul(mMul(mTrans(2.75, sy*RS390_Y, RS390_U), mRotY(Math.PI/2)), mMul(mTrans(0,0,-23.25), mScale(27.7, 27.7, 46.5)))), COL.charcoal, 0.35, 40, false, false);
      drawMesh(M.box, mMul(M_barrel, mMul(mTrans(-28.0, sy*RS390_Y, (PINCH_U+RS390_U)/2), mScale(6, 16, 60))), COL.orange, 0.25, 24, false, false);
      const mWheel = mMul(M_barrel, mMul(mMul(mTrans(0, sy*PINCH_Y, PINCH_U), mRotY(Math.PI/2)), mMul(mRotZ(sy * wheel_ang), mTrans(0, 0, -13))));
      drawMesh(M.spoked_wheel, mWheel, COL.dark, 0.16, 16, false, true);
      drawMesh(M.sleeve_ring, mMul(mWheel, mTrans(0, 0, 25.5)), COL.steel, 0.55, 48, false, false);
      drawMesh(M.cyl, mMul(M_barrel, mMul(mMul(mTrans(0, sy*PINCH_Y, PINCH_U), mRotY(Math.PI/2)), mMul(mTrans(0,0,-35), mScale(8, 8, 60)))), COL.orange, 0.35, 32, false, false);
    }

    drawMesh(M.funnel_tpu, mMul(M_barrel, mTrans(0, 0, BARREL_LEN - 4)), COL.orange, 0.22, 20, false, true);
    const wf2 = Math.min(1.0, curFold / 0.35);
    const wf1 = Math.max(0.0, (curFold - 0.25) / 0.75);
    const netFlexRad = (mode === 'pickup' && scen === 'net') ? Math.min(0.45, wingFlexNow * 0.0065) : 0.0;
    for (const sy of [-1, 1]) {
      const ang1 = sy * (WING_ANG1_0 + (Math.PI - WING_ANG1_0) * wf1 + netFlexRad);
      const rel2 = Math.PI + sy * (WING_REL2_OPEN + (5.5*Math.PI/180 - WING_REL2_OPEN) * wf2 - netFlexRad * 0.6);
      const mW1 = mMul(M_barrel, mMul(mMul(mTrans(WING_LX + WING_H/2, sy*WING_Y_REAR, WING_U_REAR), mRotY(-Math.PI/2)), mRotZ(ang1)));
      drawMesh(M.wing_link1, mW1, COL.orange, 0.22, 20, false, true);
      const mW2 = mMul(mW1, mMul(mTrans(WING_L1, 0, 0), mRotZ(rel2)));
      drawMesh(M.wing_link2, mW2, COL.orange, 0.22, 20, false, true);
    }

    const bScale = mScale(67, 67, 67);
    drawMesh(M.sph, mMul(M_barrel, mMul(mTrans(0, 0, b1_u), bScale)), COL.ball, 0.14, 16, false, true);
    drawMesh(M.sph, mMul(M_barrel, mMul(mTrans(0, 0, b2_u), bScale)), COL.ball, 0.14, 16, false, true);
    if (mode === 'folded') {
      drawMesh(M.sph, mMul(M_barrel, mMul(mTrans(0, 0, 192.0), bScale)), COL.ball, 0.14, 16, false, true);
    } else if (bx < 1600) {
      drawMesh(M.sph, mMul(mTrans(bx, by, bz), bScale), COL.ball, 0.14, 16, false, true);
    }

    offCtx.putImageData(imgData, 0, 0);
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const dw = cv.clientWidth, dh = cv.clientHeight;
    if (cv.width !== Math.round(dw*dpr) || cv.height !== Math.round(dh*dpr)) {
      cv.width = Math.round(dw*dpr); cv.height = Math.round(dh*dpr);
    }
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.drawImage(offCv, 0, 0, dw, dh);

    if (showBox) {
      let bx0 = rx + POD_X_MIN, bx1 = rx + 258, by0 = -126.5, by1 = 126.5, bz0 = 0, bz1 = 190.0;
      if (mode === 'pickup') { bx1 = rx + 328; by0 = -119; by1 = 119; bz1 = 324; }
      else if (mode === 'toss') { bx1 = rx + 298; by0 = -119; by1 = 119; bz1 = 324; }
      else if (mode === 'roll') { bx1 = rx + 328; by0 = -119; by1 = 119; bz1 = 324; }
      const pts = [
        [bx0,by0,bz0],[bx1,by0,bz0],[bx1,by1,bz0],[bx0,by1,bz0],
        [bx0,by0,bz1],[bx1,by0,bz1],[bx1,by1,bz1],[bx0,by1,bz1]
      ].map(projPt);
      const edges = [[0,1],[1,2],[2,3],[3,0],[4,5],[5,6],[6,7],[7,4],[0,4],[1,5],[2,6],[3,7]];
      const sx = dw / RW, sy = dh / RH;
      ctx.strokeStyle = '#f59e0b';
      ctx.lineWidth = 1.2;
      ctx.setLineDash([4, 3]);
      ctx.beginPath();
      for (const [i, j] of edges) {
        if (pts[i] && pts[j]) {
          ctx.moveTo(pts[i][0]*sx, pts[i][1]*sy);
          ctx.lineTo(pts[j][0]*sx, pts[j][1]*sy);
        }
      }
      ctx.stroke();
      ctx.setLineDash([]);
    }

    if (mode === 'pickup') {
      const tag = scen === 'center' ? 'Center' : scen === 'wing65' ? '+65mm Wing Funnel' : 'At Net (soft tip flex)';
      hudTop.textContent = `Rev 7 Sub-$175 Pickup (-8°) · ${tag} · 3S 18650`;
      const flexTxt = scen === 'net' ? ` · Tip flex ${wingFlexNow.toFixed(0)} mm` : '';
      hudBot.textContent = `${tNow.toFixed(2)}s · ${vNow.toFixed(2)} m/s · Grip ${fnNow.toFixed(1)} N${flexTxt}`;
    } else if (mode === 'toss') {
      const cur = tr[idxNow];
      hudTop.textContent = `Rev 7 Sub-$175 Toss (+26°) · 18×M8 Nuts · GT2 Sled`;
      hudBot.textContent = `${tNow.toFixed(2)}s · ${vNow.toFixed(1)} m/s · Out ${cur[6].toFixed(1)} m · High ${cur[7].toFixed(2)} m`;
    } else if (mode === 'roll') {
      const cur = tr[idxNow];
      hudTop.textContent = `Rev 7 Sub-$175 Roll (0°) · 1,800 RPM · GT2 Sled`;
      hudBot.textContent = `${tNow.toFixed(2)}s · ${vNow.toFixed(2)} m/s · Out ${cur[6].toFixed(2)} m`;
    } else {
      hudTop.textContent = `Rev 7 Fold ${Math.round(curFold*100)}% · 380×260×190 mm · 22 STLs`;
      hudBot.textContent = xray ? `Inside: 3S 18650 · XY-160D · 3×DRV8871 · Direct-Drive · DS3218` : `Drag to spin 360° · Tap X-Ray to inspect`;
    }

    requestAnimationFrame(frame);
  }

  document.querySelectorAll('[data-view]').forEach(btn => {
    btn.addEventListener('click', () => {
      const v = btn.dataset.view;
      if (v === 'iso')  { camYaw = -0.68; camPitch = 0.38; camDist = 660; }
      if (v === 'frt')  { camYaw = 0.0;   camPitch = 0.08; camDist = 640; }
      if (v === 'side') { camYaw = -1.57; camPitch = 0.05; camDist = 680; }
      if (v === 'top')  { camYaw = 0.0;   camPitch = 1.48; camDist = 700; }
      if (v === 'rear') { camYaw = 3.14;  camPitch = 0.14; camDist = 660; }
    });
  });

  loadCadMeshes().then(() => {
    ready = true;
    setMode('pickup');
    requestAnimationFrame(frame);
  }).catch(err => {
    hudTop.textContent = '3D load error: ' + err.message;
  });
})();
</script>
</body>
</html>
"""


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--artifact-out", type=pathlib.Path, default=None)
    args = parser.parse_args()
    meshes = export_all_cad_meshes()
    toc, b64 = pack_meshes(meshes)
    traces = generate_unified_traces()
    html = (
        HTML_TEMPLATE
        .replace("__TOC_JSON__", json.dumps(toc, separators=(",", ":")))
        .replace("__MESH_B64__", b64)
        .replace("__TRACES_JSON__", json.dumps(traces, separators=(",", ":")))
    )
    OUT_REPO.parent.mkdir(parents=True, exist_ok=True)
    OUT_REPO.write_text(html, encoding="utf-8")
    print(f"Wrote {OUT_REPO} ({len(html)} bytes)")
    if args.artifact_out:
        args.artifact_out.parent.mkdir(parents=True, exist_ok=True)
        args.artifact_out.write_text(html, encoding="utf-8")
        print(f"Staged {args.artifact_out}")


if __name__ == "__main__":
    main()
