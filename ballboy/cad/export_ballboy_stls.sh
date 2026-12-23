#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
SCAD="$ROOT/ballboy_pocket_3ball.scad"
OUT="$ROOT/stl_rev4"
mkdir -p "$OUT"

PARTS=(
  "barrel_front"
  "barrel_rear"
  "base_pod"
  "intake_shroud_x2"
  "phone_clamp"
  "spoked_wheel_tpu"
  "funnel_tpu"
  "flex_wing_tpu_x2"
)

for part in "${PARTS[@]}"; do
  echo "Exporting $part -> $OUT/pocket_rev4_${part}.stl ..."
  openscad -o "$OUT/pocket_rev4_${part}.stl" -D "PART=\"${part}\"" "$SCAD"
done

python3 - "$OUT" <<'PY'
import pathlib, struct, sys

out_dir = pathlib.Path(sys.argv[1])
stls = sorted(out_dir.glob("pocket_rev4_*.stl"))
assert len(stls) == 8, f"Expected 8 STLs, found {len(stls)}"

for p in stls:
    data = p.read_bytes()
    assert len(data) > 84, f"Empty STL: {p.name}"
    xs, ys, zs = [], [], []
    if data[:5] == b"solid" and b"vertex " in data[:512]:
        n_tri = 0
        for line in data.decode("utf-8", errors="ignore").splitlines():
            s = line.strip()
            if s.startswith("facet normal"):
                n_tri += 1
            elif s.startswith("vertex "):
                _, x, y, z = s.split()[:4]
                xs.append(float(x)); ys.append(float(y)); zs.append(float(z))
    else:
        n_tri = struct.unpack("<I", data[80:84])[0]
        off = 84
        for _ in range(n_tri):
            verts = struct.unpack("<9f", data[off + 12 : off + 48])
            xs.extend((verts[0], verts[3], verts[6]))
            ys.extend((verts[1], verts[4], verts[7]))
            zs.extend((verts[2], verts[5], verts[8]))
            off += 50
    assert n_tri > 20, f"Too few triangles in {p.name}: {n_tri}"
    dx, dy, dz = max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)
    assert dx <= 245.0 and dy <= 245.0 and dz <= 245.0, (
        f"{p.name} exceeds Bambu X1C 256 mm bed: {dx:.1f}x{dy:.1f}x{dz:.1f} mm"
    )
    print(f"OK  {p.name:34s} | {n_tri:5d} tris | {dx:5.1f} x {dy:5.1f} x {dz:5.1f} mm")

print("ALL 8 BAMBU X1C REV 4 STLS VERIFIED (<= 245 mm bed fit)!")
PY
