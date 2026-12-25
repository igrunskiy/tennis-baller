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

// Import EXACT Rev 7.1 printable barrel, flywheels, cowls, sled, funnel, caps & Rev Z14d phone holder (zero duplication!)
use <ballboy_pocket_3ball.scad>

if (PART == "pilot_trunnion_block")  pilot_trunnion_block_print();
if (PART == "pilot_servo_mount")     pilot_servo_mount_print();
if (PART == "pilot_mast_foot_rear")  pilot_mast_foot(34.2);   // atan2(134, 197) = 34.2 deg forward lean!
if (PART == "pilot_mast_foot_front") pilot_mast_foot(-1.7);   // atan2(-6, 197)  = -1.7 deg nearly vertical!

// --- Helper sub-assemblies for 100% CAD-true 3D renders of all 4 build steps ---
module pilot_birch_deck() {
  // Exact 240 x 192 x 6 mm Baltic birch plywood deck (Z_world = 9.5..15.5 mm) w/ real Ø25 mm caster hole
  color([0.84, 0.72, 0.54]) difference() {
    translate([-122, -96, 9.5]) rbox([240, 192, 6.0], r = 6);
    translate([-100, 0, 8.0]) cylinder(h = 9.0, d = 25.0, $fn = 36);
    for (sy = [-1, 1]) translate([-100, sy * 19.0, 8.0]) cylinder(h = 9.0, d = 3.5, $fn = 16);
  }
}

module pilot_bought_drive_and_caster() {
  // Recessed CY-16A steel caster: flange bolted on deck top (Z=15.5), Ø16 mm steel ball protruding DOWN to Z=0.0!
  color([0.78, 0.80, 0.84]) {
    translate([-100, 0, 15.5]) hull() {
      for (sy = [-1, 1]) translate([0, sy * 19.0, 0]) cylinder(h = 2.0, d = 9.0, $fn = 16);
      cylinder(h = 2.0, d = 28.0, $fn = 28);
    }
    translate([-100, 0, 4.5]) cylinder(h = 11.5, d = 23.8, $fn = 28);
  }
  color([0.88, 0.90, 0.94]) translate([-100, 0, 8.0]) sphere(d = 16.0, $fn = 28);

  // Bought 25GA-370 12V gearmotors + silver metal L-brackets + bought Ø65 x 26 mm black rubber wheels!
  for (sy = [-1, 1]) {
    // Silver steel 25GA L-bracket bolted to deck top (Z = 15.5..48)
    color([0.75, 0.78, 0.82]) {
      translate([100, sy * 78.0, 17.0]) cube([26.0, 28.0, 3.0], center = true);
      translate([100, sy * 92.5, 31.5]) cube([26.0, 3.0, 32.0], center = true);
    }
    // 25GA-370 brushed cylindrical gearmotor (Ø25 x 50 mm, shaft @ Z = 32.5 mm!)
    color([0.62, 0.65, 0.70])
      translate([100, sy * 66.0, 32.5]) rotate([90, 0, 0]) cylinder(h = 50.0, d = 25.0, center = true, $fn = 28);
    color([0.16, 0.18, 0.22])
      translate([100, sy * 43.0, 32.5]) rotate([90, 0, 0]) cylinder(h = 6.0, d = 24.0, center = true, $fn = 24);
    // Brass 4 mm hex hub + bought Ø65 x 24 mm rubber tire (outer edge @ |Y| = 118 mm, bottom @ Z = 0.0!)
    color([0.85, 0.68, 0.22])
      translate([100, sy * 98.0, 32.5]) rotate([90, 0, 0]) cylinder(h = 10.0, d = 12.0, center = true, $fn = 6);
    color([0.10, 0.11, 0.13])
      translate([100, sy * 107.0, 32.5]) rotate([90, 0, 0]) cylinder(h = 22.0, d = 65.0, center = true, $fn = 36);
    color([0.32, 0.35, 0.40])
      translate([100, sy * 107.0, 32.5]) rotate([90, 0, 0]) cylinder(h = 23.0, d = 34.0, center = true, $fn = 24);
  }
}

module pilot_deck_brackets_and_servo() {
  for (sy = [-1, 1]) {
    color([0.24, 0.27, 0.32]) translate([-16, sy * 46.5, DECK_Z_TOP]) pilot_trunnion_block_upright();
    color([0.96, 0.42, 0.10]) translate([-74, sy * 66.0, DECK_Z_TOP]) pilot_mast_foot(34.2);
    color([0.96, 0.42, 0.10]) translate([ 66, sy * 78.0, DECK_Z_TOP]) pilot_mast_foot(-1.7);
  }
  color([0.24, 0.27, 0.32]) translate([-101, 35.5, DECK_Z_TOP]) pilot_servo_mount_upright();
  // Blue/black DS3218 20kg tilt servo seated in cradle (shaft @ X=-101, Y=+23.5, Z=64.0)
  color([0.10, 0.38, 0.78]) translate([-101, 41.0, 64.0]) cube([20.0, 36.0, 40.0], center = true);
  color([0.12, 0.14, 0.18]) translate([-101, 25.0, 64.0]) cube([20.0, 6.0, 40.0], center = true);
  color([0.85, 0.88, 0.92]) translate([-101, 20.5, 64.0]) rotate([90, 0, 0]) cylinder(h = 5.0, d = 7.0, center = true, $fn = 20);
}

module pilot_exposed_electronics() {
  // Left Open Zone (X=-56..+49, Y=-93..-59): 3S 2200 mAh XT60 RC LiPo (105 x 34 x 24 mm)
  color([0.12, 0.28, 0.62]) translate([-3.5, -76.0, DECK_Z_TOP + 12.0]) cube([102.0, 34.0, 24.0], center = true);
  color([0.96, 0.78, 0.10]) translate([-58.0, -76.0, DECK_Z_TOP + 10.0]) cube([14.0, 16.0, 8.0], center = true); // yellow XT60
  // Rear-Left Open Zone (X=-118..-68, Y=-50..-20): ESP32 + green screw-terminal shield + fuse + rocker switch
  color([0.14, 0.56, 0.28]) translate([-94.0, -36.0, DECK_Z_TOP + 6.0]) cube([48.0, 34.0, 10.0], center = true);
  color([0.12, 0.14, 0.18]) translate([-94.0, -36.0, DECK_Z_TOP + 14.0]) cube([36.0, 22.0, 6.0], center = true);
  color([0.85, 0.16, 0.16]) translate([-106.0, -74.0, DECK_Z_TOP + 6.0]) cube([16.0, 12.0, 10.0], center = true); // 15A fuse
  color([0.12, 0.12, 0.14]) translate([-106.0, -88.0, DECK_Z_TOP + 7.0]) cube([18.0, 12.0, 14.0], center = true); // rocker E-stop
  // Right Open Zone (X=-55..+48, Y=+58..+94): 2x Wago 221 + MDD3A (blue) + XY-160D (black heatsink)
  color([0.96, 0.44, 0.08]) {
    translate([-46.0, 84.0, DECK_Z_TOP + 5.0]) cube([18.0, 14.0, 8.0], center = true); // Wago +11.1V
    translate([-46.0, 66.0, DECK_Z_TOP + 5.0]) cube([18.0, 14.0, 8.0], center = true); // Wago GND
  }
  color([0.12, 0.45, 0.82]) translate([-14.0, 76.0, DECK_Z_TOP + 6.0]) cube([38.0, 26.0, 10.0], center = true); // MDD3A
  color([0.14, 0.16, 0.20]) translate([ 28.0, 76.0, DECK_Z_TOP + 10.0]) cube([40.0, 32.0, 18.0], center = true); // XY-160D
  color([0.10, 0.36, 0.68]) {
    translate([40.0, -46.0, DECK_Z_TOP + 5.0]) cube([20.0, 14.0, 9.0], center = true); // 6V buck
    translate([16.0, -46.0, DECK_Z_TOP + 5.0]) cube([20.0, 14.0, 9.0], center = true); // 5V buck
  }
}

module pilot_barrel_subassembly(show_upper_cowls = true, show_balls = true) {
  // Exact Rev 7.1 barrel coordinate frame (local +Z = along tube u = 0..310 mm, local -X = UP!)
  color([0.94, 0.94, 0.92]) {
    barrel_half_rev6(155.0, false);
    translate([0, 0, 155.0]) barrel_half_rev6(155.0, true);
    intake_cowl_lower_side(1);
    intake_cowl_lower_side(-1);
    if (show_upper_cowls) {
      intake_cowl_upper_side(1);
      intake_cowl_upper_side(-1);
    }
  }
  // 306 mm Ø6 mm silver aluminum top spine rod
  color([0.78, 0.80, 0.84]) translate([-47.5, 0, 2]) cylinder(h = 306.0, d = 6.0, $fn = 24);
  // Motorized JGA25-370 300 RPM sled motor on -Y side + 20T pulleys + open GT2 belt + pusher_sled
  color([0.24, 0.27, 0.32]) {
    translate([-48.5, -45.0, 254.0]) rotate([90, 0, 0]) cylinder(h = 50.0, d = 25.0, center = true, $fn = 24);
    translate([-48.5, -14.0, 254.0]) rotate([90, 0, 0]) cylinder(h = 12.0, d = 4.0, center = true, $fn = 16);
  }
  color([0.96, 0.42, 0.10]) {
    translate([-48.5, -10.0, 254.0]) rotate([90, 0, 0]) cylinder(h = 7.0, d = 12.7, center = true, $fn = 20);
    translate([-48.5, -10.0,  10.0]) rotate([90, 0, 0]) cylinder(h = 7.0, d = 12.7, center = true, $fn = 20);
    translate([-42.14, -10.0, 132.0]) cube([1.6, 6.0, 244.0], center = true);
    translate([-54.86, -10.0, 132.0]) cube([1.6, 6.0, 244.0], center = true);
  }
  color([0.28, 0.32, 0.38]) translate([0, 0, 19.0]) pusher_sled();

  // Horizontal nut-weighted TPU flywheels (18x M8 hex nuts each!), inverted RS-390 motors & 132 mm GT2 belts!
  for (sy = [-1, 1]) {
    color([0.62, 0.65, 0.70]) translate([2.75, sy * 60.0, 224.0]) rotate([0, 90, 0]) cylinder(h = 46.5, d = 27.7, center = true, $fn = 24);
    color([0.12, 0.13, 0.15]) translate([-28.0, sy * 60.0, 249.0]) cube([6.0, 16.0, 62.0], center = true);
    translate([0, sy * 60.0, 274.0]) rotate([0, 90, 0]) {
      color([0.14, 0.15, 0.18]) translate([0, 0, -13.0]) spoked_wheel_tpu();
      // 6x silver M8 steel nut stacks visible inside flywheel pockets!
      color([0.84, 0.86, 0.90]) for (k = [0 : 5]) {
        rotate([0, 0, k * 60]) translate([20.5, 0, 2.5]) cylinder(h = 21.0, d = 13.0, $fn = 6, center = true);
      }
      if (show_upper_cowls) {
        color([0.32, 0.36, 0.42]) translate([0, 0, 12.5]) sleeve_keeper_ring();
      }
      color([0.82, 0.85, 0.88]) translate([0, 0, -5.0]) cylinder(h = 60.0, d = 8.0, center = true, $fn = 20);
    }
  }
  // Orange TPU front entry funnel + simple flat cut plastic-sheet Pilot #1 wings bolted directly to cowl hinge ears!
  color([0.96, 0.42, 0.10]) translate([0, 0, 306.0]) funnel_lip_tpu();
  color([0.98, 0.52, 0.14]) for (sy = [-1, 1]) {
    hull() {
      translate([6.0, sy * 102.0, 282.0]) cube([30.0, 3.0, 6.0], center = true);
      translate([6.0, sy * 120.0, 386.0]) cube([30.0, 3.0, 6.0], center = true);
    }
  }
  if (show_balls) {
    color([0.82, 0.94, 0.18]) {
      translate([0, 0,  58.0]) sphere(d = 67.0, $fn = 28);
      translate([0, 0, 125.0]) sphere(d = 67.0, $fn = 28);
      translate([0, 0, 192.0]) sphere(d = 67.0, $fn = 28);
    }
  }
}

module pilot_rigid_mast_and_phone() {
  top_x = 60.0;
  top_z = 222.0;
  // Exact 4 straight silver aluminum rods (2x 238 mm rear + 2x 198 mm front) seated in orange deck sockets!
  color([0.78, 0.81, 0.86]) {
    for (sy = [-1, 1]) {
      leg_strut([-74.0, sy * 66.0, 20.0], [top_x, sy * 60.0, top_z], 6.35);
      leg_strut([ 66.0, sy * 78.0, 20.0], [top_x, sy * 60.0, top_z], 6.35);
    }
    translate([top_x, 0, top_z]) rotate([90, 0, 0]) cylinder(h = 148.0, d = 13.0, center = true, $fn = 24);
  }
  // Shared Rev Z14d white open-skeleton phone clamp + sun brim + landscape smartphone
  translate([top_x, 0, top_z]) {
    color([0.24, 0.27, 0.32]) phone_z14_mast_adapter();
    translate([0, 0, 53.0]) {
      color([0.94, 0.95, 0.96]) {
        phone_z14_skeleton_frame();
        phone_z14_sun_brim();
      }
      color([0.10, 0.11, 0.15]) translate([2, 0, 0]) cube([11, 154, 78], center = true);
      color([0.24, 0.27, 0.32]) translate([8.5, 54, 18]) cube([2.2, 34, 34], center = true);
    }
  }
}

// --- 4 Progressive Exact-CAD Render Targets for the Assembly Manual ---
if (PART == "step1_deck") {
  pilot_birch_deck();
  pilot_bought_drive_and_caster();
  pilot_deck_brackets_and_servo();
}

if (PART == "step2_barrel") {
  // Detached barrel on bench with upper motor cowls removed so horizontal nut-weighted flywheels & GT2 belts are 100% clear!
  rotate([0, 90, 0]) pilot_barrel_subassembly(show_upper_cowls = false, show_balls = true);
}

if (PART == "step3_wiring") {
  pilot_birch_deck();
  pilot_bought_drive_and_caster();
  pilot_deck_brackets_and_servo();
  pilot_exposed_electronics();
}

if (PART == "step4_complete" || PART == "assembly") {
  // Complete Flat-Deck Pilot #1 at -8° Pickup tilt scooping a tennis ball on court!
  color([0.18, 0.38, 0.56]) translate([60, 0, -2.0]) cube([620, 420, 4.0], center = true);
  color([0.95, 0.96, 0.98]) translate([295, 0, 0.2]) cube([10, 420, 1.0], center = true); // court net line
  pilot_birch_deck();
  pilot_bought_drive_and_caster();
  pilot_deck_brackets_and_servo();
  pilot_exposed_electronics();
  // Barrel seated in trunnion blocks @ -8 deg pickup tilt + trunnion caps + 66 mm yellow RC turnbuckle!
  for (sy = [-1, 1]) {
    color([0.24, 0.27, 0.32]) translate([-16, sy * 46.5, 93.5]) rotate([180, 0, 0]) trunnion_cap_geom();
  }
  color([0.96, 0.78, 0.10]) leg_strut([-101, 23.5, 52.0], [-44, 23.5, 48.5], 3.5); // 66 mm RC turnbuckle
  translate([-16.0, 0, 82.5]) rotate([0, 8.0, 0]) translate([-50.0, 0, 0]) rotate([0, 90, 0]) {
    pilot_barrel_subassembly(show_upper_cowls = true, show_balls = true);
  }
  pilot_rigid_mast_and_phone();
  // Court tennis ball right in front of the orange funnel & wings!
  color([0.82, 0.94, 0.18]) translate([268, 0, 33.5]) sphere(d = 67.0, $fn = 28);
}
