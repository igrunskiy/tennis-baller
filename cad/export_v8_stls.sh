#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SCAD="$SCRIPT_DIR/v8_belt_assembly.scad"
OUT="$SCRIPT_DIR/stl_v8_phase1"
mkdir -p "$OUT"

rm -f "$OUT"/*.stl

PARTS=(
  "pulley_50t_half"
  "flap_tpu"
  "clamp_saddle_petg"
  "tension_block"
  "motor_bracket"
  "slotted_ramp"
  "funnel_wing_left"
  "funnel_wing_right"
  "arch_damper_tpu"
  "net_deflector_brow"
  "gantry_cheek_left"
  "gantry_cheek_right"
)

echo "Exporting ${#PARTS[@]} Phase 1 V8.8 Zero-Blindspot STLs..."
for p in "${PARTS[@]}"; do
  log="$(openscad -D "PART=\"$p\"" -o "$OUT/$p.stl" "$SCAD" 2>&1)"
  simple="$(echo "$log" | grep -o 'Simple:[[:space:]]*[a-z]*' | tail -1 || true)"
  vols="$(echo "$log" | grep -o 'Volumes:[[:space:]]*[0-9]*' | tail -1 || true)"
  echo "  ✓ ${p}.stl | ${simple:-?} | ${vols:-?}"
  if [[ "$simple" != *"yes"* ]] || [[ "$vols" != *"2"* ]]; then
    echo "    [WARN] Manifold check needs inspection for ${p}:"
    echo "$log" | tail -10
  fi
done
