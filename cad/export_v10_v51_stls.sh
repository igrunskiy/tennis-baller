#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCAD="$REPO_ROOT/cad/v10_v51_curvestrap.scad"
OUT_DIR="$REPO_ROOT/cad/stl_v10_v51"

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

PARTS=(
  v51_cheek_x2
  v51_direct_drive_swingarm_plus
  v51_guide_swingarm_minus
  v51_radar_tof_brow
  v51_caster_dome_x2
  v51_motor_encoder_shroud_x2
  v51_chassis_front_baffle
  v51_chassis_lower_sill_ramp
  v51_mast_portal_hinge_base
  v51_mast_upper_knuckle
  v51_mast_neck_arm
  v51_phone_cradle_canopy_white_asa
  v51_ryobi_dock_base
  v51_estop_electronics_box
  v51_rear_wheel_fender_x2
  v51_strap_standoff_x2
  v51_net_glide_arch_x2
  v51_rev_r_wing_hinge_sensor_x2
  v51_rev_r_tpu_corner_tip_x2
  v51_rev_z_elevator_plate_x2
  v51_rev_z_top_drop_hood
  v51_rev_z8_drop_lip
  v51_rev_z_mast_top_bridge
)

echo "Exporting ${#PARTS[@]} V10-Low v5.1 Rev Z8 STLs from $SCAD -> $OUT_DIR ..."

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
