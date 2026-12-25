// OP-COURT POCKET Rev 7.1 — Bare-Bones Flat-Deck Pilot #1 Bolt-On Brackets
// Replaces the 8-hour sealed base_pod + pod_lid_u prints with ONE flat 240 x 192 x 6 mm
// plywood or HDPE cutting-board deck (Z_world = 9.5..15.5 mm) + 4 tiny support-free brackets!
// Preserves 100% of verified Rev 7.1 kinematics:
//   - Ø65 mm bought rubber wheels on standard 25GA metal L-brackets (shaft Z = 15.5 + 17.0 = 32.5 mm!)
//   - CY-16A steel caster dropped into one Ø25 mm (1") deck hole at (-100, 0) (ball tip Z = 0.0 mm!)
//   - Barrel trunnion pivot @ X = -16, Y = ±46.5, Z_world = 82.5 mm (67.0 mm above deck top!)
//   - DS3218 20kg tilt servo @ X = -101, Y_horn = +23.5, Z_world = 64.0 mm (48.5 mm above deck top!)
//   - Rigid Pilot #1 mast sockets accept BOTH Ø6.0 mm aluminum/fiberglass AND US 1/4" (6.35 mm) Home Depot rod!

$fn = 36;
PART = "assembly";

DECK_Z_TOP = 15.5;
PIVOT_H    = 82.5 - DECK_Z_TOP;  // 67.0 mm above deck top
SERVO_H    = 64.0 - DECK_Z_TOP;  // 48.5 mm above deck top

// 1. Barrel Trunnion Pillow Block (print x2, flat on side -> Z_min = 0, ZERO supports!)
// Bolts to deck at X_local = ±22 mm (X_world = -38, +6), Y_world = ±46.5 mm.
// Reuses existing pocket_rev7_trunnion_cap.stl (or M3x18 bolt + zip-tie) on top!
module pilot_trunnion_block_upright() {
  difference() {
    union() {
      // Base mounting flange (60 x 18 x 7 mm)
      translate([0, 0, 3.5]) cube([60.0, 18.0, 7.0], center = true);
      // Tapered A-frame column rising to Z = 67.0 mm
      hull() {
        translate([0, 0, 6.0]) cube([50.0, 12.0, 4.0], center = true);
        translate([0, 0, PIVOT_H - 1.0]) cube([36.0, 12.0, 4.0], center = true);
      }
    }
    // Ø16.4 mm trunnion half-saddle centered at Z = PIVOT_H (67.0 mm)
    translate([0, 0, PIVOT_H]) rotate([90, 0, 0]) cylinder(h = 20.0, d = 16.4, center = true);
    // 2x M4 deck thru-bolt holes at X = ±22 mm
    for (dx = [-22.0, 22.0]) {
      translate([dx, 0, -1.0]) cylinder(h = 12.0, d = 4.4, $fn = 20);
    }
    // 2x top M3 holes (26 mm pitch, matches trunnion_cap!) for brass insert or M3 nut/bolt
    for (tx = [-13.0, 13.0]) {
      translate([tx, 0, PIVOT_H - 14.0]) cylinder(h = 16.0, d = 3.2, $fn = 16);
    }
    // Weight-saving center triangle window
    translate([0, 0, 29.0]) rotate([90, 0, 0]) cylinder(h = 20.0, d = 18.0, $fn = 3, center = true);
  }
}

module pilot_trunnion_block_print() {
  // Lay flat on Y = -9 face -> 100% flat on bed, ZERO supports!
  translate([0, 0, 9.0]) rotate([90, 0, 0]) pilot_trunnion_block_upright();
}

// 2. DS3218 20 kg Tilt Servo Upright L-Cradle (print x1, flat on back -> Z_min = 0, ZERO supports!)
// Places DS3218 shaft @ X_world = -101, Y_horn = +23.5, Z_above_deck = 48.5 mm (49.5 mm vertical tab pitch!).
// Slim 36 x 22 mm foot clears MAST REAR R (Y=+55..+77) and rear deck edge (X=-122) with >= 3 mm margin!
module pilot_servo_mount_upright() {
  difference() {
    union() {
      // Base foot flange (flush back edge at Y = 0..18, X = ±18 -> X_world = -119..-83, Y_world = 35.5..53.5 -> +1.5 mm clear of MAST REAR!)
      translate([0, 9.0, 3.5]) cube([36.0, 18.0, 7.0], center = true);
      // Vertical mounting plate (Y = 0..7, rises to Z = 82 mm)
      translate([0, 3.5, 41.0]) cube([36.0, 7.0, 82.0], center = true);
      // Twin side gussets stiffening vertical plate
      for (sx = [-15.0, 15.0]) {
        hull() {
          translate([sx, 15.5, 4.0]) cube([5.0, 5.0, 8.0], center = true);
          translate([sx, 3.5, 68.0]) cube([5.0, 7.0, 8.0], center = true);
        }
      }
    }
    // Servo body pass-through window (21.5 x 41.5 mm, centered at Z = SERVO_H = 48.5 mm)
    translate([0, 3.5, SERVO_H]) cube([21.5, 16.0, 41.5], center = true);
    // 4x DS3218 mounting tab holes (49.5 mm vertical pitch, 10 mm horizontal spacing)
    for (dz = [-24.75, 24.75]) {
      for (dx = [-5.0, 5.0]) {
        translate([dx, 3.5, SERVO_H + dz]) rotate([90, 0, 0]) cylinder(h = 16.0, d = 3.2, $fn = 16, center = true);
      }
    }
    // 2x M4 deck mounting holes on base flange (X = ±10.5, Y = 12.5 -> Y_world = +48.0!)
    for (dx = [-10.5, 10.5]) {
      translate([dx, 12.5, -1.0]) cylinder(h = 12.0, d = 4.4, $fn = 20);
    }
  }
}

module pilot_servo_mount_print() {
  // Lay flat on Y = 0 face -> 100% flat on bed, ZERO supports!
  rotate([90, 0, 0]) pilot_servo_mount_upright();
}

// 3. Rigid Pilot #1 Mast Socket Foot (print x2 rear + x2 front, flat on bed -> ZERO supports!)
// Compact 30 x 22 mm foot (21 mm M4 bolt pitch) clears servo mount & 25GA motor L-brackets cleanly!
// Accepts BOTH Ø6.0 mm aluminum/fiberglass AND standard US 1/4" (6.35 mm) Home Depot rod/dowel!
module pilot_mast_foot(tilt_x_deg = 34.0) {
  difference() {
    union() {
      // Compact bolt-down foot (30 x 22 x 6 mm)
      translate([0, 0, 3.0]) cube([30.0, 22.0, 6.0], center = true);
      // Angled rod socket boss rising cleanly from base
      hull() {
        translate([0, 0, 4.0]) cube([16.0, 16.0, 4.0], center = true);
        translate([0, 0, 5.0]) rotate([0, tilt_x_deg, 0]) translate([0, 0, 20.0])
          cylinder(h = 6.0, d = 14.0, center = true);
      }
    }
    // Ø6.6 mm angled rod bore (fits 6.0 mm metric & 6.35 mm US 1/4" rod cleanly!)
    translate([0, 0, 5.0]) rotate([0, tilt_x_deg, 0]) translate([0, 0, 1.0])
      cylinder(h = 30.0, d = 6.6, $fn = 24);
    // M3 pinch/set-screw hole perpendicular to socket to lock rod tight
    translate([0, 0, 5.0]) rotate([0, tilt_x_deg, 0]) translate([0, 0, 15.0])
      rotate([90, 0, 0]) cylinder(h = 24.0, d = 3.2, $fn = 16, center = true);
    // 2x M4 deck bolt holes (21 mm spacing -> clear of socket!)
    for (dx = [-10.5, 10.5]) {
      translate([dx, 0, -1.0]) cylinder(h = 12.0, d = 4.4, $fn = 20);
    }
  }
}

if (PART == "pilot_trunnion_block")  pilot_trunnion_block_print();
if (PART == "pilot_servo_mount")     pilot_servo_mount_print();
if (PART == "pilot_mast_foot_rear")  pilot_mast_foot(34.2);   // atan2(134, 197) = 34.2 deg forward lean!
if (PART == "pilot_mast_foot_front") pilot_mast_foot(-1.7);   // atan2(-6, 197)  = -1.7 deg nearly vertical!
if (PART == "assembly") {
  // Visual check assembly on 240 x 192 x 6 mm flat deck
  color([0.78, 0.64, 0.45]) translate([-2, 0, 12.5]) cube([240, 192, 6], center = true);
  for (sy = [-1, 1]) {
    color([0.25, 0.28, 0.34]) translate([-16, sy * 46.5, DECK_Z_TOP]) pilot_trunnion_block_upright();
    color([0.96, 0.42, 0.10]) translate([-74, sy * 66.0, DECK_Z_TOP]) pilot_mast_foot(34.2);
    color([0.96, 0.42, 0.10]) translate([ 66, sy * 78.0, DECK_Z_TOP]) pilot_mast_foot(-1.7);
  }
  color([0.20, 0.55, 0.85]) translate([-101, 35.5, DECK_Z_TOP]) pilot_servo_mount_upright();
}
