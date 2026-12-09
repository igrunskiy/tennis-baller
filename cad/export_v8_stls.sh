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
  "gantry_cheek_left"
  "gantry_cheek_right"
)

for p in "${PARTS[@]}"; do
  echo "Exporting $p.stl..."
  openscad -D "PART=\"$p\"" -o "$OUT/$p.stl" "$SCAD"
done

ls -lh "$OUT"
