#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
SCAD="$ROOT/ballboy_pocket_3ball.scad"
OUT="$ROOT/stl_rev5"
rm -rf "$ROOT/stl_rev4" "$OUT"
mkdir -p "$OUT"

PARTS=(
  "barrel_front"
  "barrel_rear"
  "base_pod"
  "pod_lid_u"
  "trunnion_cap"
  "intake_shroud_lower"
  "intake_shroud_upper"
  "phone_clamp"
  "phone_shield_bezel"
  "fan_clip_4010"
  "spoked_wheel_tpu"
  "drive_wheel"
  "funnel_tpu"
  "wing_link1_tpu"
  "wing_link2_tpu"
  "pusher_sled"
  "gate_arm"
)

for part in "${PARTS[@]}"; do
  echo "Exporting $part -> $OUT/pocket_rev5_${part}.stl ..."
  openscad -o "$OUT/pocket_rev5_${part}.stl" -D "PART=\"${part}\"" "$SCAD"
done

python3 - "$OUT" <<'PY'
import pathlib, struct, sys

out_dir = pathlib.Path(sys.argv[1])
stls = sorted(out_dir.glob("pocket_rev5_*.stl"))
assert len(stls) == 17, f"Expected 17 STLs, found {len(stls)}"

def load_tris(p: pathlib.Path):
    data = p.read_bytes()
    assert len(data) > 84, f"Empty STL: {p.name}"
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

def qv(v):
    return (round(v[0] * 10000), round(v[1] * 10000), round(v[2] * 10000))

def tri_area_normal(t):
    a, b, c = t
    ux, uy, uz = b[0]-a[0], b[1]-a[1], b[2]-a[2]
    vx, vy, vz = c[0]-a[0], c[1]-a[1], c[2]-a[2]
    nx, ny, nz = uy*vz - uz*vy, uz*vx - ux*vz, ux*vy - uy*vx
    l = (nx*nx + ny*ny + nz*nz) ** 0.5
    return 0.5 * l, (nx/l, ny/l, nz/l) if l > 1e-12 else (0, 0, 0)

def check_mesh(tris):
    parent = {}
    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    def union(a, b):
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[ra] = rb
    edge_cnt = {}
    bed_area = 0.0
    for tri in tris:
        ks = [qv(v) for v in tri]
        for k in ks:
            if k not in parent:
                parent[k] = k
        union(ks[0], ks[1]); union(ks[1], ks[2])
        for i in range(3):
            e = (ks[i], ks[(i+1)%3])
            edge_cnt[e] = edge_cnt.get(e, 0) + 1
        area, n = tri_area_normal(tri)
        if max(v[2] for v in tri) < 0.08 and n[2] < -0.95:
            bed_area += area
    shells = len({find(k) for k in parent})
    bad_edges = sum(1 for (a, b), c in edge_cnt.items() if c != 1 or edge_cnt.get((b, a), 0) != 1)
    return shells, bad_edges, bed_area

for p in stls:
    tris = load_tris(p)
    assert len(tris) > 20, f"Too few triangles in {p.name}: {len(tris)}"
    xs = [v[0] for t in tris for v in t]
    ys = [v[1] for t in tris for v in t]
    zs = [v[2] for t in tris for v in t]
    zmin = min(zs)
    dx, dy, dz = max(xs) - min(xs), max(ys) - min(ys), max(zs) - zmin
    shells, bad_edges, bed_area = check_mesh(tris)
    assert shells == 1, f"DISCONNECTED SHELLS in {p.name}: shells={shells}!"
    assert bad_edges == 0, f"NON-MANIFOLD/OPEN EDGES in {p.name}: bad={bad_edges}!"
    assert abs(zmin) < 0.08, f"NOT GROUNDED ON Z=0 in {p.name}: zmin={zmin:.3f} mm!"
    assert bed_area >= 20.0, f"INSUFFICIENT BED CONTACT AREA in {p.name}: {bed_area:.1f} mm^2!"
    assert dx <= 245.0 and dy <= 245.0 and dz <= 245.0, (
        f"{p.name} exceeds Bambu X1C bed: {dx:.1f}x{dy:.1f}x{dz:.1f} mm"
    )
    print(f"OK  {p.name:36s} | {len(tris):5d}t | sh={shells} nm={bad_edges} bed={bed_area:7.0f}mm2 | {dx:5.1f}x{dy:5.1f}x{dz:5.1f}")

print("ALL 17 BAMBU X1C REV 5 STLS VERIFIED (1-SHELL, 0 NON-MANIFOLD, Z=0, BED CONTACT, <=245mm)!")
PY
