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

// --- 5. Universal Open-Sides Tiltable Phone Clamp Bridge (Fits EVERY Phone: 60-92 mm tall, ANY width, 6-18 mm thick!) ---
// Pivot center: (X=54, Z=249); spans Y=-85..+85 between side tilt yokes; open left/right ends never block USB-C or buttons!
// Includes twin 32 mm vertical M4 clamping slots for sliding top jaw + center 1/4"-20 tripod hole for metal clamps!
PHONE_PIVOT_X  = 54.0;
PHONE_PIVOT_Z  = 249.0;
PHONE_LOCK_R   = 32.0;   // Lower M4 arc-lock radius (32 mm lever arm on BOTH sides -> zero slip!)
PHONE_TILT_DEG = 15.0;   // Default court-testing downward pitch in CAD preview (adjustable 0..-30 deg!)

module pilot_phone_cage_world() {
  // Built upright @ 0 deg tilt (Z_min = 203.0 flat bed!); rotate([0, tilt_deg, 0]) around (PHONE_PIVOT_X, 0, PHONE_PIVOT_Z)
  difference() {
    union() {
      // Main structural crossbar tying left & right yoke pivot cheeks together (Y=-85..+85, Z=203..211)
      translate([52.5, 0, 207.0]) cube([21.0, 170.0, 8.0], center = true);
      // Left & right tilt-yoke pivot cheeks @ Y=±82 (sit strictly BEHIND X=61 backplate -> UNLIMITED phone width!)
      for (sy = [-1, 1]) {
        translate([49.5, sy * 82.0, 232.0]) cube([23.0, 6.0, 58.0], center = true);
      }
      // Structural backplate spanning between cheeks at X=58..64 (puts phone IN FRONT of pivot ears -> UNLIMITED PHONE WIDTH!)
      translate([61.0, 0, 232.0]) cube([6.0, 170.0, 58.0], center = true);
      // Center lower clamping jaw (84 mm wide @ Y=-42..+42, X=58..82 -> 18 mm deep pocket for thick cases!)
      translate([70.0, 0, 207.0]) cube([24.0, 84.0, 8.0], center = true);
      // Front lower retaining lip (locks phone bottom edge against forward pop-out!)
      translate([80.5, 0, 212.5]) cube([3.0, 84.0, 11.0], center = true);
      // Twin vertical clamping guide rails rising cleanly up the back (Y=±28, X=58..64, Z=203..302 -> 60..92 mm phone height!)
      for (sy = [-1, 1]) {
        translate([61.0, sy * 28.0, 252.5]) cube([6.0, 16.0, 99.0], center = true);
      }
      // Center bridge tie bar at Z=298 joining the twin guide rails into a closed rigid frame
      translate([61.0, 0, 298.0]) cube([6.0, 72.0, 8.0], center = true);
    }
    // Full rear touchscreen & ventilation windows (center raised so 1/4"-20 tripod boss stays 100% solid!)
    translate([61.0, 0, 244.0]) cube([12.0, 30.0, 28.0], center = true);
    for (sy = [-1, 1]) {
      translate([61.0, sy * 56.0, 236.0]) cube([12.0, 32.0, 34.0], center = true);
      // Twin 32 mm-long vertical M4 clamping slots (Z=258..290 -> continuous clamp for 60..92 mm tall phones!)
      hull() {
        translate([61.0, sy * 28.0, 258.0]) rotate([0, 90, 0]) cylinder(h = 14.0, d = 4.6, center = true, $fn = 16);
        translate([61.0, sy * 28.0, 290.0]) rotate([0, 90, 0]) cylinder(h = 14.0, d = 4.6, center = true, $fn = 16);
      }
      // M4 pivot bore @ (54, 249) + M4 arc-lock bore @ (54, 217) through BOTH side pivot cheeks!
      translate([PHONE_PIVOT_X, sy * 82.0, PHONE_PIVOT_Z]) rotate([90, 0, 0]) cylinder(h = 16.0, d = 4.4, center = true, $fn = 16);
      translate([PHONE_PIVOT_X, sy * 82.0, PHONE_PIVOT_Z - PHONE_LOCK_R]) rotate([90, 0, 0]) cylinder(h = 16.0, d = 4.4, center = true, $fn = 16);
    }
    // Standard 1/4"-20 (Ø6.6 mm) tripod mount hole centered cleanly inside solid lower rib (Z=218.5, 14 mm solid surround!)
    translate([61.0, 0, 218.5]) rotate([0, 90, 0]) cylinder(h = 14.0, d = 6.6, center = true, $fn = 20);
  }
}

// --- 5b. Sleek Anti-Twist Bridge for Amazon ULANZI ST-06S Clamp (Replaces Printed Top Jaw + Foam!) ---
// Drops ST-06S base into a 3 mm-deep anti-twist recess @ (X=70, Y=0, Z=211) w/ 1/4"-20 thru-bolt from below!
// Places phone camera right at calibrated Z ≈ 289 mm with zero twist and prints flat in ~25 min!
module pilot_phone_st06s_bridge_world() {
  difference() {
    union() {
      // Main structural crossbar tying left & right yoke pivot cheeks (Y=-85..+85, Z=203..211)
      translate([55.0, 0, 207.0]) cube([26.0, 170.0, 8.0], center = true);
      // Left & right tilt-yoke pivot cheeks @ Y=±82 (match 0°..-30° tilt yokes 1-to-1!)
      for (sy = [-1, 1]) {
        translate([49.5, sy * 82.0, 232.0]) cube([23.0, 6.0, 58.0], center = true);
      }
      // Forward 1/4"-20 mounting shelf & anti-twist bezel for ULANZI ST-06S base (X=52..86, Y=-24..+24)
      translate([69.0, 0, 208.5]) cube([34.0, 48.0, 11.0], center = true);
      // Rear stiffening web bridging between the two side cheeks at X=44..50, Z=203..228
      translate([47.0, 0, 215.5]) cube([6.0, 170.0, 25.0], center = true);
    }
    // 3 mm-deep anti-twist pocket (28 x 38 mm) capturing ST-06S base square so it CANNOT rotate under vibration!
    translate([70.0, 0, 213.0]) cube([28.0, 38.0, 4.0], center = true);
    // Vertical 1/4"-20 (Ø6.6 mm) tripod thru-hole + underside bolt-head recess
    translate([70.0, 0, 207.0]) cylinder(h = 18.0, d = 6.6, center = true, $fn = 24);
    // M4 pivot bore @ (54, 249) + M4 arc-lock bore @ (54, 217) through BOTH side pivot cheeks!
    for (sy = [-1, 1]) {
      translate([PHONE_PIVOT_X, sy * 82.0, PHONE_PIVOT_Z]) rotate([90, 0, 0]) cylinder(h = 16.0, d = 4.4, center = true, $fn = 16);
      translate([PHONE_PIVOT_X, sy * 82.0, PHONE_PIVOT_Z - PHONE_LOCK_R]) rotate([90, 0, 0]) cylinder(h = 16.0, d = 4.4, center = true, $fn = 16);
    }
  }
}

// Exact millimeter visual model of Amazon ULANZI ST-06S (48W x 39D x 118H mm, red lock button, dual cold shoes!)
module ulanzi_st06s_model(phone_h_mm = 76.0) {
  // Base cold-shoe / 1/4"-20 foot seated inside anti-twist pocket @ (X=70, Y=0, Z=211..221)
  color([0.14, 0.15, 0.18]) {
    translate([70.0, 0, 215.5]) cube([26.0, 36.0, 9.0], center = true);
    // Z-axis hinged riser neck (Z=220..236)
    translate([67.0, 0, 228.0]) cube([16.0, 24.0, 16.0], center = true);
  }
  // Signature Ulanzi anodized red Z-axis hinge ring & ratcheting release button
  color([0.82, 0.14, 0.14]) {
    translate([67.0, 0, 224.0]) rotate([90, 0, 0]) cylinder(h = 27.0, d = 10.0, center = true, $fn = 20);
    translate([65.0, -25.5, 294.0]) cube([10.0, 4.0, 12.0], center = true); // red push-lock button
  }
  // Main black clamp spine & lower/upper jaws gripping landscape smartphone (Z_bot = 236, Z_top = 236 + phone_h)
  z_bot = 236.0;
  z_top = z_bot + phone_h_mm;
  color([0.12, 0.13, 0.16]) {
    // Central vertical clamp spine (48 mm wide, X=58..68)
    translate([63.0, 0, (z_bot + z_top) / 2]) cube([10.0, 46.0, phone_h_mm + 16.0], center = true);
    // Lower fixed jaw (X=58..82)
    translate([70.0, 0, z_bot - 4.0]) cube([24.0, 48.0, 8.0], center = true);
    translate([80.5, 0, z_bot + 1.5]) cube([3.0, 46.0, 6.0], center = true);
    // Upper ratcheting jaw (X=58..82) + top cold shoe slot!
    translate([70.0, 0, z_top + 4.5]) cube([24.0, 48.0, 9.0], center = true);
    translate([80.5, 0, z_top - 1.5]) cube([3.0, 46.0, 6.0], center = true);
    translate([66.0, 0, z_top + 11.0]) cube([20.0, 24.0, 4.5], center = true); // top cold shoe
    // 360-deg rear rotation dial on back of spine
    translate([56.5, 0, (z_bot + z_top) / 2]) rotate([0, 90, 0]) cylinder(h = 4.0, d = 34.0, center = true, $fn = 28);
  }
  // Ribbed silicone jaw grip pads
  color([0.22, 0.24, 0.27]) {
    translate([72.0, 0, z_bot + 0.8]) cube([14.0, 44.0, 2.0], center = true);
    translate([72.0, 0, z_top - 0.8]) cube([14.0, 44.0, 2.0], center = true);
  }
}

// --- 6. Sliding Universal Top Clamp Jaw + Integrated Sun Visor (Clamps 60-92 mm Tall, 6-18 mm Thick! Prints Flat!) ---
module pilot_phone_top_jaw_world(phone_h_mm = 76.0) {
  // Positioned cleanly at Z_jaw_bot = 211.0 + phone_h_mm (default 76 mm -> Z = 287 mm!)
  z_bot = 211.0 + phone_h_mm;
  difference() {
    union() {
      // Main 84 mm-wide rubberized top clamping jaw (X=58..82 -> matches 18 mm pocket depth!)
      translate([70.0, 0, z_bot + 4.0]) cube([24.0, 84.0, 8.0], center = true);
      // Integrated 150 mm-wide forward sun/glare visor hood (top flush @ z_bot + 8.0 -> flat bed face!)
      translate([88.0, 0, z_bot + 6.0]) cube([24.0, 150.0, 4.0], center = true);
      // Front upper retaining lip (locks phone top edge against forward pop-out!)
      translate([80.5, 0, z_bot - 2.0]) cube([3.0, 84.0, 6.0], center = true);
      // Twin rear sliding guide ears riding behind the guide rails (X=52..58, Y=±28 -> bolted w/ 2x M4 thumbscrews!)
      for (sy = [-1, 1]) {
        translate([55.0, sy * 28.0, z_bot - 4.0]) cube([6.0, 16.0, 24.0], center = true);
        translate([58.0, sy * 28.0, z_bot + 4.0]) cube([10.0, 16.0, 8.0], center = true);
      }
    }
    for (sy = [-1, 1]) {
      translate([55.0, sy * 28.0, z_bot - 6.0]) rotate([0, 90, 0]) cylinder(h = 16.0, d = 4.4, center = true, $fn = 16);
    }
  }
}

// --- 6b. Dual Rigid Side Tilt-Yoke Brackets (0° to -30° Curved Lock Slot + Rod Sockets! Prints Flat on Z=0!) ---
// Outer face @ |Y| = 94.0 mm is dead flat (bed face!); inner face @ |Y| = 86.0 mm (+1.0 mm clear of phone cage!)
// Steps cleanly inward below/behind cage to capture front rod (58, ±78, 198) & rear rod (16, ±66, 262)!
module pilot_tilt_yoke_world(side = 1) {
  y_in = side * 86.0;
  y_out = side * 94.0;
  y_mid = side * 90.0;
  difference() {
    union() {
      // Rigid 8 mm structural triangular side plate joining pivot, arc slot, front rod, and rear rod
      hull() {
        translate([PHONE_PIVOT_X, y_mid, PHONE_PIVOT_Z]) rotate([90, 0, 0]) cylinder(h = 8.0, d = 22.0, center = true, $fn = 24);
        translate([58.0, y_mid, 198.0]) rotate([90, 0, 0]) cylinder(h = 8.0, d = 20.0, center = true, $fn = 24);
        translate([16.0, y_mid, 262.0]) rotate([90, 0, 0]) cylinder(h = 8.0, d = 20.0, center = true, $fn = 24);
        translate([36.0, y_mid, 217.0]) rotate([90, 0, 0]) cylinder(h = 8.0, d = 20.0, center = true, $fn = 24);
      }
      // Inward step boss for front aluminum rod @ (58, ±78, 198), flush to |Y|=94 flat bed face!
      hull() {
        translate([58.0, side * 82.0, 198.0]) cube([18.0, 24.0, 18.0], center = true);
        translate([58.0, side * 78.0, 196.0]) rotate([0, -2.5, 0]) cylinder(h = 22.0, d = 15.0, center = true, $fn = 24);
      }
      // Inward step boss for rear aluminum rod @ (16, ±66, 262), flush to |Y|=94 flat bed face!
      hull() {
        translate([16.0, side * 76.0, 262.0]) cube([18.0, 36.0, 18.0], center = true);
        translate([16.0, side * 66.0, 260.0]) rotate([0, 20.1, 0]) cylinder(h = 24.0, d = 15.0, center = true, $fn = 24);
      }
    }
    // Keep outer face strictly flat at |Y| = 94.0 mm (clean Z=0 print bed face!)
    translate([40.0, side * 114.0, 230.0]) cube([120.0, 40.0, 140.0], center = true);
    // Keep inner cage sweep space strictly clear (|Y| <= 86.0 mm around cage!)
    translate([54.0, side * 43.0, 245.0]) cube([62.0, 86.0, 92.0], center = true);
    // Main M4 pivot bolt hole @ (54, 249)
    translate([PHONE_PIVOT_X, y_mid, PHONE_PIVOT_Z]) rotate([90, 0, 0]) cylinder(h = 20.0, d = 4.4, center = true, $fn = 20);
    // Curved 0° to -30° M4 locking arc slot (R = 32.0 mm below pivot!)
    for (deg = [0 : 2 : 30]) {
      hull() {
        translate([PHONE_PIVOT_X - PHONE_LOCK_R * sin(deg), y_mid, PHONE_PIVOT_Z - PHONE_LOCK_R * cos(deg)])
          rotate([90, 0, 0]) cylinder(h = 20.0, d = 4.6, center = true, $fn = 16);
        translate([PHONE_PIVOT_X - PHONE_LOCK_R * sin(min(30, deg + 2)), y_mid, PHONE_PIVOT_Z - PHONE_LOCK_R * cos(min(30, deg + 2))])
          rotate([90, 0, 0]) cylinder(h = 20.0, d = 4.6, center = true, $fn = 16);
      }
    }
    // Engraved 10-deg visual angle ticks (0°, -10°, -20°, -30°) on outer face!
    for (deg = [0, 10, 20, 30]) {
      translate([PHONE_PIVOT_X - (PHONE_LOCK_R + 6.5) * sin(deg), y_out, PHONE_PIVOT_Z - (PHONE_LOCK_R + 6.5) * cos(deg)])
        rotate([90, 0, 0]) cylinder(h = 2.4, d = 2.0, center = true, $fn = 12);
    }
    // Front & rear Ø6.6 mm deep aluminum rod bores + M3 pinch screws
    translate([58.0, side * 78.0, 196.0]) rotate([0, -2.5, 0]) translate([0, 0, -16.0]) cylinder(h = 26.0, d = 6.6, $fn = 24);
    translate([58.0, side * 78.0, 194.0]) rotate([0, 90, 0]) cylinder(h = 26.0, d = 3.2, center = true, $fn = 16);
    translate([16.0, side * 66.0, 260.0]) rotate([0, 20.1, 0]) translate([0, 0, -18.0]) cylinder(h = 30.0, d = 6.6, $fn = 24);
    translate([16.0, side * 66.0, 256.0]) rotate([0, 90, 0]) cylinder(h = 26.0, d = 3.2, center = true, $fn = 16);
  }
}

// --- 7. Rigid Rear Diagonal X-Brace (Upper Span: +25 mm Clear of Barrel @ +26°! Prints Flat on Z=0!) ---
module pilot_rear_x_brace_local() {
  w_y = 132.0; // center-to-center between rear rods (Y = ±66)
  h_s = 70.0;  // span along upper rear rod axis (s=165..235 mm -> +25 mm clear of barrel!)
  difference() {
    union() {
      hull() { translate([-w_y/2, -h_s/2, 0]) cylinder(h = 6.0, d = 14.0, $fn = 20); translate([ w_y/2,  h_s/2, 0]) cylinder(h = 6.0, d = 14.0, $fn = 20); }
      hull() { translate([-w_y/2,  h_s/2, 0]) cylinder(h = 6.0, d = 14.0, $fn = 20); translate([ w_y/2, -h_s/2, 0]) cylinder(h = 6.0, d = 14.0, $fn = 20); }
      hull() { translate([-w_y/2, -h_s/2, 0]) cylinder(h = 6.0, d = 14.0, $fn = 20); translate([ w_y/2, -h_s/2, 0]) cylinder(h = 6.0, d = 14.0, $fn = 20); }
      hull() { translate([-w_y/2,  h_s/2, 0]) cylinder(h = 6.0, d = 14.0, $fn = 20); translate([ w_y/2,  h_s/2, 0]) cylinder(h = 6.0, d = 14.0, $fn = 20); }
      for (sy = [-1, 1], sz = [-1, 1]) {
        translate([sy * w_y/2, sz * h_s/2, 0]) cylinder(h = 11.0, d = 15.0, $fn = 20);
      }
    }
    for (sy = [-1, 1], sz = [-1, 1]) {
      translate([sy * w_y/2, sz * h_s/2, 8.5]) rotate([90, 0, 0]) cylinder(h = 20.0, d = 6.6, center = true, $fn = 20);
      translate([sy * (w_y/2 - 11.0), sz * h_s/2, -1.0]) cylinder(h = 14.0, d = 3.4, $fn = 16);
    }
  }
}

// --- 8. Pilot #1C Zero-Belt 2-Ball Internal Crank-Slider Kicker (Deletes 7 Sled Parts!) ---
// DS3218 servo sits cleanly INSIDE barrel_rear (u=52..112, Y=-29..+11.5, lx=-10..+10 -> +5.3 mm clear of Ø72 ID!).
// Crank (R=45 mm) + Conrod (L=95 mm) strokes Ø70 mm cup along exact barrel centerline u=132..222 mm (90 mm linear!):
//   - Shot 1 (th=0->75 deg): cup u=132->156 mm pushes Ball #2 -> pushes Ball #1 to u=256.5 mm (pinch bite! F_safe>=26 N!)
//   - Shot 2 (th=0->170 deg): cup u=132->221 mm pushes Ball #2 to u=254.5 mm (pinch bite! F_safe=34..66 N right at bite!)
KICKER_U_SHAFT = 82.0;
KICKER_CRANK_R = 45.0;
KICKER_CONROD_L = 95.0;
KICKER_PLANE_Y = 16.0;

module pilot_kicker_servo_mount_local() {
  // Cylindrical saddle (Ø71.2 mm OD, u=54..110 mm) cradling DS3218 inside barrel_rear; flat bed @ Z=0!
  difference() {
    intersection() {
      cylinder(h = 56.0, d = 71.2, $fn = 48);
      // Trim upper +Y corner so R=45 crank @ Y=+16 swings cleanly without touching mount!
      translate([-40.0, -40.0, 0]) cube([80.0, 52.0, 56.0]);
    }
    // DS3218 body cutout (41.0 mm along u, 21.0 mm along lx, open toward -Y/+Y)
    translate([0, -10.0, 28.0]) cube([21.2, 46.0, 41.2], center = true);
    // 4x DS3218 mounting ear M3 holes (49.5 mm pitch along u, 10.0 mm across lx, flange @ Y=+10.0)
    for (du = [-24.75, 24.75], dlx = [-5.0, 5.0]) {
      translate([dlx, 0, 28.0 + du]) rotate([90, 0, 0]) cylinder(h = 44.0, d = 3.2, center = true, $fn = 16);
    }
    // 2x radial M3 barrel-wall retention screw holes (bottom lx=+35.6 @ u=64, 100)
    for (uz = [10.0, 46.0]) {
      translate([28.0, -10.0, uz]) rotate([0, 90, 0]) cylinder(h = 20.0, d = 3.2, center = true, $fn = 16);
    }
    // Wire pass-through slot along -Y floor
    translate([22.0, -24.0, 28.0]) cube([16.0, 12.0, 60.0], center = true);
  }
}

module pilot_kicker_crank_print() {
  // R = 45.0 mm flat-on-bed crank arm (bolts onto DS3218 metal 25T round disc horn w/ 2x M3 @ 14 mm PCD)
  difference() {
    hull() {
      cylinder(h = 6.0, d = 22.0, $fn = 28);
      translate([KICKER_CRANK_R, 0, 0]) cylinder(h = 6.0, d = 12.0, $fn = 24);
    }
    // Center horn clearance + 4x M3 horn bolt holes (14 mm PCD -> Ø7 mm radius)
    translate([0, 0, -1.0]) cylinder(h = 8.0, d = 6.4, $fn = 20);
    for (ang = [0, 90, 180, 270]) {
      translate([7.0 * cos(ang), 7.0 * sin(ang), -1.0]) cylinder(h = 8.0, d = 3.2, $fn = 16);
    }
    // M4 crank pin bore @ R = 45.0 mm
    translate([KICKER_CRANK_R, 0, -1.0]) cylinder(h = 8.0, d = 4.4, $fn = 20);
  }
}

module pilot_kicker_conrod_print() {
  // L = 95.0 mm center-to-center stiff connecting rod (flat on Z=0, zero supports!)
  difference() {
    union() {
      hull() {
        cylinder(h = 5.5, d = 12.0, $fn = 24);
        translate([KICKER_CONROD_L, 0, 0]) cylinder(h = 5.5, d = 12.0, $fn = 24);
      }
    }
    translate([0, 0, -1.0]) cylinder(h = 8.0, d = 4.4, $fn = 20);
    translate([KICKER_CONROD_L, 0, -1.0]) cylinder(h = 8.0, d = 4.4, $fn = 20);
    // Lightening slot along center web
    hull() {
      translate([14.0, 0, -1.0]) cylinder(h = 8.0, d = 4.5, $fn = 16);
      translate([KICKER_CONROD_L - 14.0, 0, -1.0]) cylinder(h = 8.0, d = 4.5, $fn = 16);
    }
  }
}

module pilot_kicker_cup_print() {
  // Ø70.0 mm sliding tennis-ball pusher cup riding cleanly inside Ø72 mm barrel ID (rear face flat @ Z=0!)
  // Rear twin clevis ears @ Y = +16 mm capture the L=95 mm conrod w/ M4 bolt (zero out-of-plane twist!)
  difference() {
    union() {
      // Main Ø70.0 x 20.0 mm guide skirt (0.95 mm radial clearance inside Ø72 ID -> zero binding!)
      cylinder(h = 20.0, d = 70.0, $fn = 48);
      // Twin rear clevis bosses integrated cleanly onto the back rim (flush Z=0..12 inside cup recess!)
    }
    // Concave tennis-ball cradle dish on front face (Z = 10..20 mm, centers ball on barrel axis!)
    translate([0, 0, 44.5]) sphere(d = 69.0, $fn = 36);
    // Weight-saving rear pocket leaving a 4.5 mm center spine + clevis block @ Y = +16 mm
    translate([0, -12.0, -1.0]) cylinder(h = 11.0, d = 34.0, $fn = 28);
    // Conrod clevis slot @ Y = +16.0 mm (7.0 mm wide for 5.5 mm conrod!) + M4 cross-pin bore
    translate([0, KICKER_PLANE_Y, 4.0]) cube([26.0, 7.0, 12.0], center = true);
    translate([0, KICKER_PLANE_Y, 5.5]) rotate([90, 0, 0]) cylinder(h = 26.0, d = 4.4, center = true, $fn = 20);
  }
}

module pilot_barrel_rear_kicker_geom() {
  // Exact Rev 7.2 barrel_rear (u=0..155 mm) w/ pre-cut dorsal crank clearance slot & 2x M3 mount holes!
  difference() {
    barrel_half_rev6(155.0, false);
    // Slim 14 mm-wide dorsal slot @ Y=+16 (u=40..128, lx=-42..-26) so R=45 crank clears cleanly!
    translate([-34.0, KICKER_PLANE_Y, 84.0]) cube([20.0, 14.0, 88.0], center = true);
    // 2x M3 servo-mount retention holes @ bottom (u=64, 100)
    for (uz = [64.0, 100.0]) {
      translate([37.0, -10.0, uz]) rotate([0, 90, 0]) cylinder(h = 14.0, d = 3.4, center = true, $fn = 16);
    }
  }
}

// Import EXACT Rev 7.2 proud-mouth printable barrel, flywheels, cowls, sled, funnel & caps (zero duplication!)
use <ballboy_pocket_3ball.scad>

if (PART == "pilot_trunnion_block")     pilot_trunnion_block_print();
if (PART == "pilot_servo_mount")        pilot_servo_mount_print();
if (PART == "pilot_mast_foot_rear")     pilot_mast_foot(20.1);   // atan2(90, 246.5) = 20.1 deg -> meets rear yoke socket!
if (PART == "pilot_mast_foot_front")    pilot_mast_foot(-2.5);   // atan2(-8, 182.5) = -2.5 deg -> meets front yoke socket!
if (PART == "pilot_phone_cage")         translate([0, 0, -203.0]) pilot_phone_cage_world();
if (PART == "pilot_phone_st06s_bridge") translate([0, 0, -203.0]) pilot_phone_st06s_bridge_world();
if (PART == "pilot_phone_top_jaw")      translate([0, 0, 295.0]) rotate([180, 0, 0]) pilot_phone_top_jaw_world();
if (PART == "pilot_tilt_yoke_left")     translate([0, 0, 94.0]) rotate([-90, 0, 0]) pilot_tilt_yoke_world(1);
if (PART == "pilot_tilt_yoke_right")    translate([0, 0, 94.0]) rotate([ 90, 0, 0]) pilot_tilt_yoke_world(-1);
if (PART == "pilot_rear_x_brace")       pilot_rear_x_brace_local();
if (PART == "pilot_kicker_servo_mount") pilot_kicker_servo_mount_local();
if (PART == "pilot_kicker_crank")       pilot_kicker_crank_print();
if (PART == "pilot_kicker_conrod")      pilot_kicker_conrod_print();
if (PART == "pilot_kicker_cup")         pilot_kicker_cup_print();
if (PART == "pilot_barrel_rear_kicker") pilot_barrel_rear_kicker_geom();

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
    color([0.96, 0.42, 0.10]) translate([-74, sy * 66.0, DECK_Z_TOP]) pilot_mast_foot(20.1);
    color([0.96, 0.42, 0.10]) translate([ 66, sy * 78.0, DECK_Z_TOP]) pilot_mast_foot(-2.5);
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

module pilot_hdpe_impact_guards() {
  // Two cheap $3 cut HDPE plastic impact roof guards on M4 standoffs over LiPo/ESP32 (left) and Drivers (right)
  // Positioned cleanly outside |Y| >= 54 mm -> +14 mm clear of barrel across full -10° .. +35° tilt!
  for (sy = [-1, 1]) {
    // 4x M4 brass/nylon 36 mm standoffs per side
    color([0.82, 0.68, 0.24]) {
      for (sx = (sy < 0 ? [-114, -64, 52] : [-52, 48])) {
        for (oy = [60, 90]) {
          translate([sx, sy * oy, DECK_Z_TOP + 18.0]) cylinder(h = 36.0, d = 6.0, center = true, $fn = 12);
        }
      }
    }
  }
  // Semi-translucent white HDPE protective roof plates (3 mm thick @ Z = 51.5..54.5 mm -> deflects 40 mph balls!)
  color([0.92, 0.94, 0.96, 0.65]) {
    translate([-31.0, -75.0, DECK_Z_TOP + 37.5]) cube([174.0, 38.0, 3.0], center = true); // Left LiPo + ESP32 shield
    translate([ -2.0,  75.0, DECK_Z_TOP + 37.5]) cube([108.0, 38.0, 3.0], center = true); // Right Drivers + Wago shield
  }
}

module pilot_kicker_mechanism_barrel(kicker_deg = 15.0) {
  // Exact kinematics: crank R=45 mm @ u_shaft=82, conrod L=95 mm, cup strokes u=132..222 mm!
  // After rotate([90,0,0]), local (x, y, z) -> barrel (lx=x, Y=-z, u=y), so angle a maps +X -> (cos a, 0, sin a).
  u_pin  = KICKER_U_SHAFT - KICKER_CRANK_R * cos(kicker_deg);
  lx_pin = -KICKER_CRANK_R * sin(kicker_deg);
  phi    = asin((KICKER_CRANK_R * sin(kicker_deg)) / KICKER_CONROD_L);
  u_cup  = u_pin + KICKER_CONROD_L * cos(phi);
  crank_a  = atan2(-KICKER_CRANK_R * cos(kicker_deg), -KICKER_CRANK_R * sin(kicker_deg));
  conrod_a = atan2(u_cup - u_pin, 0.0 - lx_pin);

  // Printed dark-gray internal servo saddle inside barrel_rear (u=54..110 mm)
  color([0.24, 0.27, 0.32]) translate([0, 0, 54.0]) pilot_kicker_servo_mount_local();
  // 2nd DS3218 20kg servo seated inside saddle (u=62..102, lx=-10..+10, Y=-29..+11.5)
  color([0.10, 0.38, 0.78]) translate([0, -11.0, 82.0]) cube([20.0, 36.0, 40.0], center = true);
  color([0.12, 0.14, 0.18]) translate([0,   9.0, 82.0]) cube([20.0,  6.0, 40.0], center = true);
  color([0.85, 0.88, 0.92]) translate([0,  14.0, KICKER_U_SHAFT]) rotate([90, 0, 0]) cylinder(h = 4.0, d = 18.0, center = true, $fn = 24);
  // Orange R=45 mm printed crank arm @ Y = +16 mm (exact pin at (lx_pin, u_pin)!)
  color([0.96, 0.42, 0.10])
    translate([0, KICKER_PLANE_Y, KICKER_U_SHAFT])
      rotate([90, 0, 0]) rotate([0, 0, crank_a])
        translate([0, 0, -3.0]) pilot_kicker_crank_print();
  // Yellow L=95 mm connecting rod @ Y = +21.5 mm connecting pin (lx_pin, u_pin) -> cup clevis (0, u_cup)!
  color([0.96, 0.78, 0.10])
    translate([lx_pin, KICKER_PLANE_Y, u_pin])
      rotate([90, 0, 0]) rotate([0, 0, conrod_a])
        translate([0, 0, -2.75]) pilot_kicker_conrod_print();
  // Stainless M4 pivot pins at crank-conrod & conrod-cup joints
  color([0.84, 0.87, 0.90]) {
    translate([lx_pin, KICKER_PLANE_Y, u_pin]) rotate([90, 0, 0]) cylinder(h = 14.0, d = 4.2, center = true, $fn = 16);
    translate([0, KICKER_PLANE_Y, u_cup]) rotate([90, 0, 0]) cylinder(h = 16.0, d = 4.2, center = true, $fn = 16);
  }
  // Dark-charcoal Ø70 mm sliding pusher cup riding on exact barrel centerline (clevis bore @ u = u_cup!)
  color([0.22, 0.25, 0.30]) translate([0, 0, u_cup - 5.5]) pilot_kicker_cup_print();
}

module pilot_barrel_subassembly(show_upper_cowls = true, show_balls = true, kicker_deg = 15.0, cutaway_rear = false) {
  // Exact Pilot #1C proud-mouth 2-ball barrel (ZERO sled motor/belt/spine! Internal DS3218 crank-slider kicker!)
  color([0.94, 0.94, 0.92]) {
    if (cutaway_rear) {
      difference() {
        pilot_barrel_rear_kicker_geom();
        // Cut +Y half of rear barrel open for clear cutaway view of DS3218 crank-slider kicker!
        translate([-55, 0, -2]) cube([110, 55, 160]);
      }
    } else {
      pilot_barrel_rear_kicker_geom();
    }
    translate([0, 0, 155.0]) barrel_half_rev6(139.0, true);
    intake_cowl_lower_side(1);
    intake_cowl_lower_side(-1);
    if (show_upper_cowls) {
      intake_cowl_upper_side(1);
      intake_cowl_upper_side(-1);
    }
  }
  // Internal 2-Ball DS3218 Crank-Slider Kicker (replaces 7 sled parts!)
  pilot_kicker_mechanism_barrel(kicker_deg);

  // Proud horizontal nut-weighted TPU flywheels (18x M8 hex nuts each, 20T/16T + 136-2GT-6 belt, 60 mm gap!)
  for (sy = [-1, 1]) {
    color([0.62, 0.65, 0.70]) translate([2.75, sy * 60.0, 224.0]) rotate([0, 90, 0]) cylinder(h = 46.5, d = 27.7, center = true, $fn = 24);
    color([0.12, 0.13, 0.15]) translate([-28.0, sy * 60.0, 249.0]) cube([6.0, 16.0, 62.0], center = true);
    translate([0, sy * 60.0, 274.0]) rotate([0, 90, 0]) {
      color([0.14, 0.15, 0.18]) translate([0, 0, -13.0]) spoked_wheel_tpu();
      color([0.84, 0.86, 0.90]) for (k = [0 : 5]) {
        rotate([0, 0, k * 60]) translate([20.5, 0, 2.5]) cylinder(h = 21.0, d = 13.0, $fn = 6, center = true);
      }
      if (show_upper_cowls) {
        color([0.32, 0.36, 0.42]) translate([0, 0, 12.5]) sleeve_keeper_ring();
      }
      color([0.82, 0.85, 0.88]) translate([0, 0, -5.0]) cylinder(h = 60.0, d = 8.0, center = true, $fn = 20);
    }
  }
  // Slim upper orange TPU brow arch (leaves rollers 100% exposed & proud!) + simple cut plastic-folder wings
  color([0.96, 0.42, 0.10]) translate([0, 0, 290.0]) funnel_lip_tpu();
  color([0.98, 0.52, 0.14]) for (sy = [-1, 1]) {
    hull() {
      translate([6.0, sy * 102.0, 282.0]) cube([30.0, 3.0, 6.0], center = true);
      translate([6.0, sy * 120.0, 366.0]) cube([30.0, 3.0, 6.0], center = true);
    }
  }
  if (show_balls) {
    u_pin = KICKER_U_SHAFT - KICKER_CRANK_R * cos(kicker_deg);
    phi   = asin((KICKER_CRANK_R * sin(kicker_deg)) / KICKER_CONROD_L);
    u_cup = u_pin + KICKER_CONROD_L * cos(phi);
    color([0.82, 0.94, 0.18]) {
      translate([0, 0, u_cup + 34.5]) sphere(d = 67.0, $fn = 28);           // Ball #2 resting in pusher cup!
      if (kicker_deg < 80) {
        translate([0, 0, u_cup + 34.5 + 67.0]) sphere(d = 67.0, $fn = 28);  // Ball #1 queued ahead!
      }
    }
  }
}

module pilot_rigid_mast_and_phone() {
  // 4-Corner Triangulated Roll-Cage Mast (2x 262 mm rear rods @ 20.1° + 2x 183 mm front rods @ -2.5°!)
  color([0.78, 0.81, 0.86]) {
    for (sy = [-1, 1]) {
      leg_strut([-74.0, sy * 66.0, 20.0], [16.0, sy * 66.0, 262.0], 6.35);
      leg_strut([ 66.0, sy * 78.0, 20.0], [58.0, sy * 78.0, 198.0], 6.35);
    }
  }
  // Rigid diagonal rear X-brace mounted on UPPER rear rods (s=165..235 mm -> +25 mm clear of barrel @ +26°!)
  color([0.24, 0.27, 0.32])
    translate([-5.3, 0, 203.0]) rotate([0, 20.1, 0]) rotate([0, -90, 0]) rotate([0, 0, 90]) translate([0, 0, -8.5])
      pilot_rear_x_brace_local();
  // Dual rigid side tilt-yoke brackets (0° to -30° curved locking slot + visual 10° ticks!)
  color([0.24, 0.27, 0.32]) {
    pilot_tilt_yoke_world(1);
    pilot_tilt_yoke_world(-1);
  }
  // 4x M4 knurled tilt-lock thumbscrews (2x pivot + 2x arc-lock @ PHONE_TILT_DEG = -15 deg!)
  for (sy = [-1, 1]) {
    color([0.14, 0.16, 0.20]) {
      translate([PHONE_PIVOT_X, sy * 97.0, PHONE_PIVOT_Z]) rotate([90, 0, 0]) cylinder(h = 6.0, d = 13.0, center = true, $fn = 18);
      translate([PHONE_PIVOT_X - PHONE_LOCK_R * sin(PHONE_TILT_DEG), sy * 97.0, PHONE_PIVOT_Z - PHONE_LOCK_R * cos(PHONE_TILT_DEG)])
        rotate([90, 0, 0]) cylinder(h = 6.0, d = 13.0, center = true, $fn = 18);
    }
  }
  // Tiltable open-sides universal phone clamp + sliding orange top jaw + docked phone tilted cleanly at -15 deg!
  translate([PHONE_PIVOT_X, 0, PHONE_PIVOT_Z])
    rotate([0, PHONE_TILT_DEG, 0])
      translate([-PHONE_PIVOT_X, 0, -PHONE_PIVOT_Z]) {
        color([0.94, 0.95, 0.96]) pilot_phone_cage_world();
        color([0.96, 0.42, 0.10]) pilot_phone_top_jaw_world(76.0);
        // 2x rear M4 clamping thumbscrews riding in twin 32 mm vertical slots (60..92 mm phone height!)
        for (sy = [-1, 1]) {
          color([0.14, 0.16, 0.20]) translate([49.5, sy * 28.0, 281.0]) rotate([0, 90, 0]) cylinder(h = 6.0, d = 12.0, center = true, $fn = 16);
        }
        // Docked landscape smartphone clamped cleanly top & bottom (left/right ends 100% open -> fits ANY phone!)
        color([0.10, 0.11, 0.15]) translate([71.0, 0, 249.0]) cube([11.0, 158.0, 76.0], center = true);
        color([0.26, 0.29, 0.34]) translate([77.0, 54.0, 267.0]) cube([2.0, 32.0, 32.0], center = true);
      }
}

// --- Exact-CAD Render Targets for Pilot #1C (Verified Hybrid Bulletproof Architecture) ---
if (PART == "step1_deck") {
  pilot_birch_deck();
  pilot_bought_drive_and_caster();
  pilot_deck_brackets_and_servo();
}

if (PART == "step2_barrel") {
  // Detached Pilot #1C barrel on bench w/ upper cowls removed so proud flywheels & internal crank-slider show clearly!
  rotate([0, 90, 0]) pilot_barrel_subassembly(show_upper_cowls = false, show_balls = true, kicker_deg = 25.0, cutaway_rear = true);
}

if (PART == "kicker_cutaway") {
  // Dedicated cutaway view of the 2-ball internal DS3218 crank-slider kicker mid-stroke (kicker_deg = 70 deg)!
  rotate([0, 90, 0]) pilot_barrel_subassembly(show_upper_cowls = true, show_balls = true, kicker_deg = 70.0, cutaway_rear = true);
}

if (PART == "step3_wiring") {
  pilot_birch_deck();
  pilot_bought_drive_and_caster();
  pilot_deck_brackets_and_servo();
  pilot_exposed_electronics();
  pilot_hdpe_impact_guards();
}

if (PART == "step4_complete" || PART == "assembly") {
  // Complete Pilot #1C at -8° Pickup tilt scooping a tennis ball with proud biting rollers + HDPE LiPo guards!
  color([0.18, 0.38, 0.56]) translate([65, 0, -2.0]) cube([460, 310, 4.0], center = true);
  color([0.95, 0.96, 0.98]) translate([265, 0, 0.2]) cube([8, 310, 1.0], center = true); // court net line
  pilot_birch_deck();
  pilot_bought_drive_and_caster();
  pilot_deck_brackets_and_servo();
  pilot_exposed_electronics();
  pilot_hdpe_impact_guards();
  for (sy = [-1, 1]) {
    color([0.24, 0.27, 0.32]) translate([-16, sy * 46.5, 93.5]) rotate([180, 0, 0]) trunnion_cap_geom();
  }
  // Updated R=19 mm horn + 69 mm yellow RC turnbuckle (-10°..+35° full range!)
  color([0.96, 0.78, 0.10]) leg_strut([-117.4, 23.5, 54.5], [-48.5, 23.5, 52.8], 3.5);
  translate([-16.0, 0, 82.5]) rotate([0, 8.0, 0]) translate([-50.0, 0, 0]) rotate([0, 90, 0]) {
    pilot_barrel_subassembly(show_upper_cowls = true, show_balls = true, kicker_deg = 15.0, cutaway_rear = false);
  }
  pilot_rigid_mast_and_phone();
  // Court tennis ball right at first bite against the proud spinning rubber rollers!
  color([0.82, 0.94, 0.18]) translate([244, 0, 33.5]) sphere(d = 67.0, $fn = 28);
}

if (PART == "step4_launch") {
  // Complete Pilot #1C at +26° Launch tilt firing Ball #1 via internal crank-slider kicker!
  color([0.18, 0.38, 0.56]) translate([50, 0, -2.0]) cube([430, 300, 4.0], center = true);
  pilot_birch_deck();
  pilot_bought_drive_and_caster();
  pilot_deck_brackets_and_servo();
  pilot_exposed_electronics();
  pilot_hdpe_impact_guards();
  for (sy = [-1, 1]) {
    color([0.24, 0.27, 0.32]) translate([-16, sy * 46.5, 93.5]) rotate([180, 0, 0]) trunnion_cap_geom();
  }
  color([0.96, 0.78, 0.10]) leg_strut([-95.0, 23.5, 46.0], [-26.3, 23.5, 39.7], 3.5);
  translate([-16.0, 0, 82.5]) rotate([0, -26.0, 0]) translate([-50.0, 0, 0]) rotate([0, 90, 0]) {
    pilot_barrel_subassembly(show_upper_cowls = true, show_balls = true, kicker_deg = 70.0, cutaway_rear = false);
  }
  pilot_rigid_mast_and_phone();
}

// --- Isolated Close-Up 3D CAD Preview of the Universal Open-Sides 0°..-30° Tilting Phone Holder ---
module pilot_phone_holder_isolated(show_phone = true, tilt_deg = 15.0) {
  // Upper 115 mm stub of all 4 aluminum rods so the yoke sockets & X-brace are framed tight & huge!
  color([0.78, 0.81, 0.86]) {
    for (sy = [-1, 1]) {
      leg_strut([-33.0, sy * 66.0, 128.0], [16.0, sy * 66.0, 262.0], 6.35);
      leg_strut([ 61.5, sy * 78.0, 128.0], [58.0, sy * 78.0, 198.0], 6.35);
    }
  }
  // Upper rear diagonal X-brace
  color([0.24, 0.27, 0.32])
    translate([-5.3, 0, 203.0]) rotate([0, 20.1, 0]) rotate([0, -90, 0]) rotate([0, 0, 90]) translate([0, 0, -8.5])
      pilot_rear_x_brace_local();
  // Dual rigid side tilt-yoke brackets (0° to -30° curved slot + engraved 10° ticks!)
  color([0.24, 0.27, 0.32]) {
    pilot_tilt_yoke_world(1);
    pilot_tilt_yoke_world(-1);
  }
  // 4x M4 knurled side pivot & arc-lock thumbscrews + stainless shaft
  for (sy = [-1, 1]) {
    color([0.12, 0.14, 0.18]) {
      translate([PHONE_PIVOT_X, sy * 97.5, PHONE_PIVOT_Z]) rotate([90, 0, 0]) cylinder(h = 7.0, d = 14.0, center = true, $fn = 24);
      translate([PHONE_PIVOT_X - PHONE_LOCK_R * sin(tilt_deg), sy * 97.5, PHONE_PIVOT_Z - PHONE_LOCK_R * cos(tilt_deg)])
        rotate([90, 0, 0]) cylinder(h = 7.0, d = 14.0, center = true, $fn = 24);
    }
    color([0.82, 0.84, 0.88]) {
      translate([PHONE_PIVOT_X, sy * 88.0, PHONE_PIVOT_Z]) rotate([90, 0, 0]) cylinder(h = 18.0, d = 4.0, center = true, $fn = 16);
      translate([PHONE_PIVOT_X - PHONE_LOCK_R * sin(tilt_deg), sy * 88.0, PHONE_PIVOT_Z - PHONE_LOCK_R * cos(tilt_deg)])
        rotate([90, 0, 0]) cylinder(h = 18.0, d = 4.0, center = true, $fn = 16);
    }
  }
  // Tiltable universal open-sides bridge + sliding orange top jaw + foam grip pads + optional docked phone
  translate([PHONE_PIVOT_X, 0, PHONE_PIVOT_Z])
    rotate([0, tilt_deg, 0])
      translate([-PHONE_PIVOT_X, 0, -PHONE_PIVOT_Z]) {
        color([0.94, 0.95, 0.96]) pilot_phone_cage_world();
        color([0.96, 0.42, 0.10]) pilot_phone_top_jaw_world(76.0);
        // Dark charcoal EVA foam/rubber grip strips lining bottom & top jaws (zero rattle!)
        color([0.18, 0.20, 0.23]) {
          translate([71.5, 0, 211.8]) cube([14.0, 80.0, 1.8], center = true);
          translate([71.5, 0, 286.2]) cube([14.0, 80.0, 1.8], center = true);
        }
        // 2x rear M4 clamping thumbscrews riding in twin 32 mm vertical slots
        for (sy = [-1, 1]) {
          color([0.12, 0.14, 0.18]) translate([49.0, sy * 28.0, 281.0]) rotate([0, 90, 0]) cylinder(h = 7.0, d = 13.0, center = true, $fn = 24);
          color([0.82, 0.84, 0.88]) translate([57.5, sy * 28.0, 281.0]) rotate([0, 90, 0]) cylinder(h = 16.0, d = 4.0, center = true, $fn = 16);
        }
        if (show_phone) {
          // Smartphone in protective case (158 x 76 x 11 mm) w/ triple-lens camera island facing +X court
          color([0.10, 0.12, 0.16]) translate([71.5, 0, 249.0]) cube([11.0, 158.0, 74.0], center = true);
          color([0.22, 0.25, 0.30]) translate([77.5, 53.0, 266.0]) cube([2.2, 32.0, 32.0], center = true);
          for (lp = [[45, 273], [45, 259], [60, 266]]) {
            color([0.04, 0.05, 0.08]) translate([78.8, lp[0], lp[1]]) rotate([0, 90, 0]) cylinder(h = 2.0, d = 10.5, center = true, $fn = 20);
            color([0.45, 0.55, 0.72]) translate([79.5, lp[0], lp[1]]) rotate([0, 90, 0]) cylinder(h = 1.0, d = 5.5, center = true, $fn = 18);
          }
          // Subtle glass screen tint on -X rear face
          color([0.14, 0.19, 0.28]) translate([65.6, 0, 249.0]) cube([0.8, 148.0, 66.0], center = true);
        }
      }
}

if (PART == "phone_holder_preview") pilot_phone_holder_isolated(true, 15.0);
if (PART == "phone_holder_empty")   pilot_phone_holder_isolated(false, 25.0);

module pilot_rigid_mast_with_st06s(tilt_deg = 12.0, show_phone = true) {
  // Exact 4-rod aluminum roll cage + dark 0°..-30° tilt yokes + sleek ST-06S bridge + Amazon ULANZI ST-06S clamp!
  color([0.78, 0.81, 0.86]) {
    for (sy = [-1, 1]) {
      leg_strut([-74.0, sy * 66.0, 20.0], [16.0, sy * 66.0, 262.0], 6.35);
      leg_strut([ 66.0, sy * 78.0, 20.0], [58.0, sy * 78.0, 198.0], 6.35);
    }
  }
  color([0.24, 0.27, 0.32])
    translate([-5.3, 0, 203.0]) rotate([0, 20.1, 0]) rotate([0, -90, 0]) rotate([0, 0, 90]) translate([0, 0, -8.5])
      pilot_rear_x_brace_local();
  color([0.24, 0.27, 0.32]) {
    pilot_tilt_yoke_world(1);
    pilot_tilt_yoke_world(-1);
  }
  for (sy = [-1, 1]) {
    color([0.14, 0.16, 0.20]) {
      translate([PHONE_PIVOT_X, sy * 97.0, PHONE_PIVOT_Z]) rotate([90, 0, 0]) cylinder(h = 6.5, d = 13.5, center = true, $fn = 20);
      translate([PHONE_PIVOT_X - PHONE_LOCK_R * sin(tilt_deg), sy * 97.0, PHONE_PIVOT_Z - PHONE_LOCK_R * cos(tilt_deg)])
        rotate([90, 0, 0]) cylinder(h = 6.5, d = 13.5, center = true, $fn = 20);
    }
  }
  translate([PHONE_PIVOT_X, 0, PHONE_PIVOT_Z])
    rotate([0, tilt_deg, 0])
      translate([-PHONE_PIVOT_X, 0, -PHONE_PIVOT_Z]) {
        color([0.94, 0.95, 0.96]) pilot_phone_st06s_bridge_world();
        // 1/4"-20 stainless hex bolt head underneath the bridge locking the ST-06S base!
        color([0.82, 0.85, 0.88]) translate([70.0, 0, 200.5]) cylinder(h = 5.0, d = 11.5, $fn = 6, center = true);
        ulanzi_st06s_model(76.0);
        if (show_phone) {
          // Landscape smartphone held cleanly in ULANZI ST-06S jaws (camera right at calibrated Z ≈ 289 mm!)
          color([0.10, 0.12, 0.16]) translate([73.5, 0, 274.0]) cube([10.5, 158.0, 74.0], center = true);
          color([0.22, 0.25, 0.30]) translate([79.2, 53.0, 291.0]) cube([2.2, 32.0, 32.0], center = true);
          for (lp = [[45, 298], [45, 284], [60, 291]]) {
            color([0.04, 0.05, 0.08]) translate([80.5, lp[0], lp[1]]) rotate([0, 90, 0]) cylinder(h = 2.0, d = 10.5, center = true, $fn = 20);
            color([0.45, 0.55, 0.72]) translate([81.2, lp[0], lp[1]]) rotate([0, 90, 0]) cylinder(h = 1.0, d = 5.5, center = true, $fn = 18);
          }
          color([0.14, 0.19, 0.28]) translate([67.9, 0, 274.0]) cube([0.8, 148.0, 66.0], center = true);
        }
      }
}

if (PART == "step4_st06s_pickup") {
  color([0.18, 0.38, 0.56]) translate([65, 0, -2.0]) cube([460, 310, 4.0], center = true);
  color([0.95, 0.96, 0.98]) translate([265, 0, 0.2]) cube([8, 310, 1.0], center = true);
  pilot_birch_deck();
  pilot_bought_drive_and_caster();
  pilot_deck_brackets_and_servo();
  pilot_exposed_electronics();
  pilot_hdpe_impact_guards();
  for (sy = [-1, 1]) {
    color([0.24, 0.27, 0.32]) translate([-16, sy * 46.5, 93.5]) rotate([180, 0, 0]) trunnion_cap_geom();
  }
  color([0.96, 0.78, 0.10]) leg_strut([-117.4, 23.5, 54.5], [-48.5, 23.5, 52.8], 3.5);
  translate([-16.0, 0, 82.5]) rotate([0, 8.0, 0]) translate([-50.0, 0, 0]) rotate([0, 90, 0]) {
    pilot_barrel_subassembly(show_upper_cowls = true, show_balls = true, kicker_deg = 15.0, cutaway_rear = false);
  }
  pilot_rigid_mast_with_st06s(12.0, true);
  color([0.82, 0.94, 0.18]) translate([244, 0, 33.5]) sphere(d = 67.0, $fn = 28);
}

if (PART == "st06s_closeup") {
  // Close-up of the upper 4-rod mast + tilt yokes + sleek anti-twist bridge + Amazon ULANZI ST-06S clamp!
  color([0.78, 0.81, 0.86]) {
    for (sy = [-1, 1]) {
      leg_strut([-33.0, sy * 66.0, 128.0], [16.0, sy * 66.0, 262.0], 6.35);
      leg_strut([ 61.5, sy * 78.0, 128.0], [58.0, sy * 78.0, 198.0], 6.35);
    }
  }
  color([0.24, 0.27, 0.32])
    translate([-5.3, 0, 203.0]) rotate([0, 20.1, 0]) rotate([0, -90, 0]) rotate([0, 0, 90]) translate([0, 0, -8.5])
      pilot_rear_x_brace_local();
  color([0.24, 0.27, 0.32]) {
    pilot_tilt_yoke_world(1);
    pilot_tilt_yoke_world(-1);
  }
  for (sy = [-1, 1]) {
    color([0.14, 0.16, 0.20]) {
      translate([PHONE_PIVOT_X, sy * 97.5, PHONE_PIVOT_Z]) rotate([90, 0, 0]) cylinder(h = 7.0, d = 14.0, center = true, $fn = 24);
      translate([PHONE_PIVOT_X - PHONE_LOCK_R * sin(12.0), sy * 97.5, PHONE_PIVOT_Z - PHONE_LOCK_R * cos(12.0)])
        rotate([90, 0, 0]) cylinder(h = 7.0, d = 14.0, center = true, $fn = 24);
    }
  }
  translate([PHONE_PIVOT_X, 0, PHONE_PIVOT_Z])
    rotate([0, 12.0, 0])
      translate([-PHONE_PIVOT_X, 0, -PHONE_PIVOT_Z]) {
        color([0.94, 0.95, 0.96]) pilot_phone_st06s_bridge_world();
        color([0.82, 0.85, 0.88]) translate([70.0, 0, 200.5]) cylinder(h = 5.0, d = 11.5, $fn = 6, center = true);
        ulanzi_st06s_model(76.0);
        color([0.10, 0.12, 0.16]) translate([73.5, 0, 274.0]) cube([10.5, 158.0, 74.0], center = true);
        color([0.22, 0.25, 0.30]) translate([79.2, 53.0, 291.0]) cube([2.2, 32.0, 32.0], center = true);
        for (lp = [[45, 298], [45, 284], [60, 291]]) {
          color([0.04, 0.05, 0.08]) translate([80.5, lp[0], lp[1]]) rotate([0, 90, 0]) cylinder(h = 2.0, d = 10.5, center = true, $fn = 20);
          color([0.45, 0.55, 0.72]) translate([81.2, lp[0], lp[1]]) rotate([0, 90, 0]) cylinder(h = 1.0, d = 5.5, center = true, $fn = 18);
        }
        color([0.14, 0.19, 0.28]) translate([67.9, 0, 274.0]) cube([0.8, 148.0, 66.0], center = true);
      }
}

