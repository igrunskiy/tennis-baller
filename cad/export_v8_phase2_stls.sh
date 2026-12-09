#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCAD="$SCRIPT_DIR/v8_chassis_full.scad"
OUT_DIR="$SCRIPT_DIR/stl_v8_phase2"
mkdir -p "$OUT_DIR"

# Remove obsolete V8.4 rigid outrigger/bridge STLs superseded by V8.5 folding feeder
rm -f "$OUT_DIR/front_outrigger_left.stl" "$OUT_DIR/front_outrigger_right.stl" "$OUT_DIR/front_intake_bridge.stl"

PARTS=(
  left_pod_5000mah
  right_pod_electronics
  basket_cradle_crossbar
  front_hinge_tower_left
  front_hinge_tower_right
  folding_feeder_tray
  caster_arch_mount
  feeder_hinge_arm
  left_battery_latch_lid
  right_elec_louver_lid
  elec_tray_insert
  phone_arch_u
  phone_mast_detent
  phone_fan_hood_4010
  dolly_wheel_bracket
  dolly_wheel_hub
  dolly_handle_mount
)

echo "Exporting ${#PARTS[@]} Phase 2 V8.5 STLs for Bambu Lab X1 Carbon..."
for part in "${PARTS[@]}"; do
  out="$OUT_DIR/${part}.stl"
  log="$(openscad -D "PART=\"${part}\"" -o "$out" "$SCAD" 2>&1)"
  simple="$(echo "$log" | grep -o 'Simple:[[:space:]]*[a-z]*' | tail -1 || true)"
  vols="$(echo "$log" | grep -o 'Volumes:[[:space:]]*[0-9]*' | tail -1 || true)"
  echo "  ✓ ${part}.stl | ${simple:-?} | ${vols:-?}"
  if [[ "$simple" != *"yes"* ]] || [[ "$vols" != *"2"* ]]; then
    echo "    [WARN] Manifold check needs inspection for ${part}:"
    echo "$log" | tail -12
  fi
done
echo "Done! All Phase 2 V8.5 STLs written to $OUT_DIR"
