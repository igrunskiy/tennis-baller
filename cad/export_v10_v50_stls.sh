#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCAD="$REPO_ROOT/cad/v10_v50_negotiated.scad"
OUT_DIR="$REPO_ROOT/cad/stl_v10_v50"

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

PARTS=(
  v50_cheek_x2
  v50_intake_motor_bracket
  v50_swingarm_x2
  v50_belt_grit_cap
  v50_radar_tof_brow
  v50_caster_dome_x2
  v50_motor_encoder_shroud_x2
  v50_chassis_front_baffle
  v50_mast_portal_hinge_base
  v50_phone_cradle_white_asa
  v50_phone_visor_white_asa
  v50_cg_grab_handle_x2
  v50_ryobi_dock_base
  v50_estop_electronics_box
)

echo "Exporting ${#PARTS[@]} V10-Low v5.0 STLs from $SCAD -> $OUT_DIR ..."

export_one() {
  local p="$1"
  local out="$OUT_DIR/${p}.stl"
  local log
  log=$(openscad --export-format binstl -D "PART=\"$p\"" -o "$out" "$SCAD" 2>&1)
  local simp vol
  simp=$(echo "$log" | grep -o "Simple: [a-z]*" | tail -1 || true)
  vol=$(echo "$log" | grep -o "Volumes: [0-9]*" | tail -1 || true)
  printf "  [STL] %-30s | %-12s | %s\n" "$p" "${simp:-?}" "${vol:-?}"
}

export -f export_one
export SCAD OUT_DIR

printf "%s\n" "${PARTS[@]}" | xargs -P "$(nproc)" -I{} bash -c 'export_one "$@"' _ {}

echo "Done: $(ls -1 "$OUT_DIR"/*.stl | wc -l) STLs exported."
