#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCAD="$ROOT/cad/ballboy_pocket_3ball.scad"
OUT="$ROOT/cad/stl_rev7"
mkdir -p "$OUT"
rm -f "$OUT"/pocket_rev7_*.stl

PARTS=(
  "barrel_front"
  "barrel_rear"
  "base_pod"
  "pod_lid_u"
  "trunnion_cap"
  "intake_cowl_lower_left"
  "intake_cowl_lower_right"
  "intake_cowl_upper_left"
  "intake_cowl_upper_right"
  "spoked_wheel_tpu"
  "sleeve_keeper_ring"
  "drive_wheel"
  "funnel_tpu"
  "wing_link1_tpu"
  "wing_link2_tpu"
  "pusher_sled"
  "phone_z14_mast_adapter"
  "phone_z14_skeleton_frame"
  "phone_z14_sun_brim"
  "phone_z14_fan_ring"
  "x_brace_printed"
  "lock_stay_printed"
  "phone_z14_pc_guard"
)

for p in "${PARTS[@]}"; do
  dst="$OUT/pocket_rev7_${p}.stl"
  echo "Exporting $p -> $dst ..."
  openscad -o "$dst" -D "PART=\"$p\"" "$SCAD"
done
sha256sum "$SCAD" | awk '{print $1}' > "$OUT/.scad_sha256"

python3 - "$OUT" <<'PY'
import pathlib, struct, sys

out_dir = pathlib.Path(sys.argv[1])
stls = sorted(out_dir.glob("pocket_rev7_*.stl"))
assert len(stls) == 23, f"Expected 23 STLs, found {len(stls)}"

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
        n = struct.unpack("<I", data[80:84])[0]
        off = 84
        for _ in range(n):
            v = struct.unpack("<9f", data[off + 12 : off + 48])
            tris.append(((v[0], v[1], v[2]), (v[3], v[4], v[5]), (v[6], v[7], v[8])))
            off += 50
    return tris

def qv(v):
    return (round(v[0] * 10000), round(v[1] * 10000), round(v[2] * 10000))

def tri_area_normal(t):
    a, b, c = t
    ux, uy, uz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    vx, vy, vz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
    nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    l = (nx * nx + ny * ny + nz * nz) ** 0.5
    if l < 1e-12:
        return 0.0, (0.0, 0.0, 0.0)
    return 0.5 * l, (nx / l, ny / l, nz / l)

for p in stls:
    tris = load_tris(p)
    assert len(tris) > 10, f"Empty STL: {p.name}"
    parent = {}
    edge_cnt = {}
    bed_area = 0.0
    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    def union(a, b):
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[ra] = rb
    xs, ys, zs = [], [], []
    for t in tris:
        ks = [qv(v) for v in t]
        for v, k in zip(t, ks):
            xs.append(v[0]); ys.append(v[1]); zs.append(v[2])
            if k not in parent:
                parent[k] = k
        union(ks[0], ks[1])
        union(ks[1], ks[2])
        for i in range(3):
            e = (ks[i], ks[(i + 1) % 3])
            edge_cnt[e] = edge_cnt.get(e, 0) + 1
        area, n = tri_area_normal(t)
        if max(v[2] for v in t) < 0.08 and n[2] < -0.95:
            bed_area += area
    shells = len({find(k) for k in parent})
    bad_edges = sum(1 for (a, b), c in edge_cnt.items() if c != 1 or edge_cnt.get((b, a), 0) != 1)
    dx, dy, dz = max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)
    assert shells == 1, f"DISCONNECTED SHELLS in {p.name}: shells={shells}!"
    assert bad_edges == 0, f"NON-MANIFOLD in {p.name}: bad_edges={bad_edges}!"
    assert abs(min(zs)) < 0.08, f"Not seated on Z=0: {p.name} zmin={min(zs):.3f}"
    assert bed_area >= 40.0, f"Tiny bed contact: {p.name} bed_area={bed_area:.1f} mm^2"
    assert max(dx, dy) <= 245.0 and dz <= 245.0, (
        f"Exceeds X1C 245mm bed: {p.name} ({dx:.1f} x {dy:.1f} x {dz:.1f})"
    )
    print(f"OK  {p.name:40s} | {len(tris):5d}t | sh={shells} nm={bad_edges} bed={bed_area:7.0f}mm2 | {dx:5.1f}x{dy:5.1f}x{dz:5.1f}")

print("ALL 23 BAMBU X1C REV 7.1 STLS VERIFIED (1-SHELL, 0 NON-MANIFOLD, Z=0, BED CONTACT, <=245mm)!")
PY
