#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCAD="$REPO_ROOT/cad/v10_v51_curvestrap.scad"
OUT_DIR="$REPO_ROOT/cad/stl_v10_v51"

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

PARTS=(
  v51_cheek_x2
  v51_deck_hinge_clevis_x2
  v51_direct_drive_swingarm_plus
  v51_guide_swingarm_minus
  v51_radar_tof_brow
  v51_caster_dome_x2
  v51_motor_encoder_shroud_x2
  v51_chassis_front_baffle_lower
  v51_chassis_front_baffle_upper
  v51_chassis_lower_sill_ramp
  v51_phone_cradle_canopy_white_asa
  v51_estop_electronics_box
  v51_net_glide_arch_x2
  v51_rev_z16_wing_pivot_post_x2
  v51_rev_r_tpu_corner_tip_x2
  v51_rev_z_elevator_plate_lower_x2
  v51_rev_z_elevator_hood_cheek_x2
  v51_rev_z_top_drop_hood
  v51_rev_z8_drop_lip
  v51_rev_z9_tower_phone_mount
)

echo "Exporting ${#PARTS[@]} V10-Low v5.1 Rev Z16 X1C-Ready STLs from $SCAD -> $OUT_DIR ..."

export_one() {
  local p="$1"
  local out="$OUT_DIR/${p}.stl"
  openscad --export-format binstl -D "PART=\"$p\"" -o "$out" "$SCAD" >/dev/null 2>&1
  echo "  [STL] $p"
}

export -f export_one
export SCAD OUT_DIR

printf "%s\n" "${PARTS[@]}" | xargs -P "$(nproc)" -I{} bash -c 'export_one "$@"' _ {}
echo "Done: $(ls -1 "$OUT_DIR"/*.stl | wc -l) STLs exported."
