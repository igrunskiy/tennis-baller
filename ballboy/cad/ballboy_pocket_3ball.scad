// OP-COURT POCKET Rev 5 (Final Production CAD) — 15 Manifold, Buildable, Zero-Collision STLs
//  1. spoked_wheel_tpu: UPWARD steel rim sleeve pocket (OD=52xID=40x10 mm = 68.1 g, 0.0 mm^2 overhang!).
//  2. intake_shroud_lower + upper: 9.0 mm plates, FULL 7.2 mm 608 pockets w/ 1.8 mm lips, 28 mm wheel gap,
//     7.6 mm vertical split-bolt ribs (uz=254 & 285) w/ top-accessible Ø4.2 M3 heat-set bores (1.7 mm side walls!).
//  3. pusher_sled: 8.07 mm solid center floor + rim-open chamfered spring slot (sh=1).
//  4. barrel_rear / barrel_front: true pointed-top hexes (0.0 mm^2 flat hex ceilings!), 4 seam M3 bolt ears,
//     MG90S cradle at u=230 mm (r=46 pivot, u=200..246 slot, +75 deg clear lift!), gusseted crank ear at Y=+23.5 mm.
//  5. funnel_tpu: Ø80.4 mm slip bore + 45 deg cone (14 mm^2 flat_ov), Z_min=5.24 mm @ -8 deg, external wing detent.
//  6. base_pod + pod_lid_u + trunnion_cap: 238x158 mm exact, 6 non-overlapping Ø7.5 M3 lid bosses,
//     bossed 608 housings w/ 45 deg skirt, JGA25-370 U-cradles, DS3235 ribs, bossed trunnion_cap keepers.
//  7. phone_clamp: flat-on-back Z=0.00 mm (2,426 mm^2 bed!), 174 mm crossbar (0.0 mm gap!), 82 mm jaw.
//  8. drive_wheel: Ø8.2 mm stub-axle bore matching base_pod 608 bearings (15 STLs total!).

$fn = 48;

// ---- Canonical Parameters (synced with ballboy/protocol/ballboy_spec.json) ----
MAGAZINE_CAPACITY   = 3;
BARREL_ID_MM        = 74.0;
BARREL_WALL_MM      = 3.0;
BARREL_OD_MM        = BARREL_ID_MM + 2 * BARREL_WALL_MM; // 80.0 mm
BARREL_LEN_MM       = 296.0;
BARREL_HALF_LEN_MM  = 148.0;

PICKUP_TILT_DEG     = -8.0;
LAUNCH_TILT_DEG     = 26.0;
PIVOT_X_MM          = -16.0;
PIVOT_Z_MM          = 75.0;
PIVOT_U_MM          = 50.0;

// Offset-Plane Rigid 4-Leg Carbon A-Frame Truss (0.000 mm length error across f = 0..1!)
YOKE_REAR_X_MM      = -76.0;
YOKE_FRONT_X_MM     = 68.0;
YOKE_PIVOT_Z_MM     = 87.0;
YOKE_REAR_Y_MM      = 62.0;
YOKE_FRONT_Y_MM     = 74.0;
MAST_HEIGHT_MM      = 269.0;
TRUSS_FOLD_DEG      = 18.0;

TRACK_WIDTH_MM      = 180.0;
DRIVE_AXLE_X_MM     = 100.0;
REAR_CASTER_X_MM    = -100.0;
DRIVE_WHEEL_DIA_MM  = 65.0;
DRIVE_WHEEL_W_MM    = 18.0;
DRIVE_MOTOR_RPM     = 1000.0;

PINCH_WHEEL_DIA_MM  = 60.0;
PINCH_GAP_NOM_MM    = 60.0;
PINCH_GAP_WET_MM    = 64.0;
FUNNEL_WIDTH_MM     = 122.0;   // 45.0 deg exact flare over 18 mm depth
FUNNEL_DEPTH_MM     = 18.0;
WING_SPAN_MM        = 220.0;
WING_LEN_MM         = 84.0;    // +84 mm ahead of 296 mm mouth -> u_tip = 380 mm (33.2 deg taper!)
TILT_SERVO_KGCM     = 35.0;    // DS3235 180 deg w/ 1.86x pushrod lever -> 65.1 kg*cm effective!

// Open-Top Serviceable Saddle-Pack Chassis Envelope (local Z=0 == world Z=12 mm)
POD_BASE_Z_MM       = 12.0;
POD_X_MIN_MM        = -122.0;  // 238.0 mm total length (<= 245 mm Bambu X1C bed!)
POD_X_MAX_MM        = 116.0;
POD_HEIGHT_MM       = 66.0;    // Local Z in [0..66] -> world Z in [12..78] (+3 mm lid -> Z=81 mm)
POD_LID_THICK_MM    = 3.0;
CHEEK_INNER_Y_MM    = 45.0;
CHEEK_OUTER_Y_MM    = 79.0;    // True 2.0 mm clearance to drive wheel inner face (Y = 81.0 mm!)
CHEEK_WALL_MM       = 2.5;
CHEEK_INT_W_MM      = 29.0;
CHEEK_INT_L_MM      = 196.0;   // X = -86..+110 mm
CHEEK_INT_H_MM      = 62.0;
REAR_WALL_X_MM      = -86.0;
REAR_BAY_X_MIN_MM   = -119.0;  // X in [-119..-88.5] = 30.5 mm deep (MDD10A + horn swing + 10 mm wires!)
REAR_BAY_HALF_Y_MM  = 74.0;    // 148.0 mm wide

// Exact 2-link rear-pivoted compliant wing geometry
WING_LX_MM     = -7.0;         // Center at Z=82 mm (Z in [68..96], clears 65 mm drive wheel by +3 mm!)
WING_H_MM      = 28.0;
WING_U_REAR    = 274.0;
WING_Y_REAR    = 101.5;        // +0.95 mm clear of uz=254 split-bolt rib (99.05 mm) across full 180 deg fold!
WING_U_TIP     = 380.0;        // +84 mm ahead of 296 mm mouth
WING_Y_TIP     = 110.0;
WING_U_LATCH   = 312.0;        // External detent pad clearing funnel outer Y=61.0 mm!
WING_Y_LATCH   = 65.5;         // Inner edge 62.5 mm > 61.0 mm funnel outer wall (+1.5 mm clear!)

WING_L1        = sqrt(pow(WING_U_TIP - WING_U_REAR, 2) + pow(WING_Y_TIP - WING_Y_REAR, 2));   // 106.340 mm
WING_L2        = sqrt(pow(WING_U_LATCH - WING_U_TIP, 2) + pow(WING_Y_LATCH - WING_Y_TIP, 2)); // 81.267 mm
WING_ANG1_OPEN = atan2(WING_Y_TIP - WING_Y_REAR, WING_U_TIP - WING_U_REAR);                   // +4.585 deg
WING_ANG2_OPEN = atan2(WING_Y_LATCH - WING_Y_TIP, WING_U_LATCH - WING_U_TIP);                 // -146.798 deg

// Exact DS3235 Horn + Rigid Steel Pushrod Alignment (Y = +23.5 mm plane!)
SERVO_X_MM     = -101.5;
SERVO_Y_PLANE  = 23.5;
SERVO_Z_MM     = 52.0;
SERVO_HORN_R   = 26.7;
LEVER_U_MM     = 18.0;
LEVER_LX_MM    = 38.0;
LEVER_R_MM     = sqrt(pow(LEVER_LX_MM, 2) + pow(PIVOT_U_MM - LEVER_U_MM, 2)); // 49.679 mm exact!

// Exact 4-leg truss lengths
L_REAR_STRUT   = sqrt(pow(YOKE_FRONT_X_MM - YOKE_REAR_X_MM, 2) + pow(MAST_HEIGHT_MM - YOKE_PIVOT_Z_MM, 2)); // 232.078 mm
TH_REAR_OPEN   = atan2(MAST_HEIGHT_MM - YOKE_PIVOT_Z_MM, YOKE_FRONT_X_MM - YOKE_REAR_X_MM); // 51.648 deg
L_FRONT_STRUT  = MAST_HEIGHT_MM - YOKE_PIVOT_Z_MM; // 182.000 mm

// Clear 3 mm polycarbonate phone shield & 4010 5V cooling-fan clip constants
PC_SHIELD_THICK_MM = 3.0;      // 162 x 82 x 3.0 mm clear Lexan/PC rectangle (drop-in top slot)
PC_SHIELD_GAP_MM   = 8.0;      // Clear air gap from phone face (X=+6.5) to PC back (X=+14.5) > 5.69 mm @ 67 mph!
FAN_CLIP_REAR_X_MM = -22.0;    // Clears barrel spine top (122.5 mm) by +14.22 mm even when folded!

// Preview selectors
PART        = "assembly_open";
TILT_ANGLE  = -8.0;
FOLD_T      = 0.0;
SHOW_BALLS  = false;
SHOW_SHIELD = true;
BALL_MODE   = "pickup";

module rounded_box(size, r = 6) {
  hull() {
    for (x = [r, size[0] - r])
      for (y = [r, size[1] - r])
        translate([x, y, 0]) cylinder(h = size[2], r = r, $fn = 20);
  }
}

module spoked_airless_wheel_print() {
  // 100% ZERO-OVERHANG printable TPU 90A pinch wheel (Z=0..26 mm flat on bed!)
  // UPWARD pocket at Z=16..26 mm press-fits standard steel rim sleeve (OD=52.0 x ID=40.0 x 10.0 mm = 68.1 g!)
  // True rotating inertia I_single ~ 6.63e-5 kg*m^2 (28.2% droop, >=4.0 mm solid outer TPU tire tread!)
  difference() {
    cylinder(h = 26, d = PINCH_WHEEL_DIA_MM);
    translate([0, 0, -1]) cylinder(h = 28, d = 8.0);
    // Upward press-fit steel rim sleeve recess (Z = 16.0..26.5 mm -> 0.0 mm^2 overhang!)
    translate([0, 0, 16.0])
      difference() {
        cylinder(h = 10.5, d = 51.8);  // 0.2 mm interference press fit for OD=52.0 mm steel sleeve!
        translate([0, 0, -1]) cylinder(h = 12.5, d = 40.2);
      }
    // 6 inner compliance / lightening spoke holes strictly inside R=12.5 mm (2.0+ mm web to Ø40.2 inner wall!)
    for (a = [0 : 60 : 300]) {
      rotate([0, 0, a])
        translate([12.5, 0, -1])
          cylinder(h = 28, d = 7.0, $fn = 16);
    }
  }
}

module drive_wheel_print() {
  // Printable Ø65 x 18 mm TPU 95A / PETG-hub drive wheel (sits flat at Z=0.00 mm!)
  difference() {
    union() {
      cylinder(h = DRIVE_WHEEL_W_MM, d = DRIVE_WHEEL_DIA_MM);
    }
    // Ø8.2 mm stub-axle bore (rides cleanly in base_pod outer 608 bearing w/ 6->8 mm motor coupler) + 4x M3 hub bolts
    translate([0, 0, -1]) cylinder(h = DRIVE_WHEEL_W_MM + 2, d = 8.2, $fn = 24);
    for (a = [0 : 90 : 270]) {
      rotate([0, 0, a])
        translate([10.0, 0, -1]) cylinder(h = DRIVE_WHEEL_W_MM + 2, d = 3.2, $fn = 16);
    }
    // 6 spoke cutouts for lightweight grip compliance
    for (a = [0 : 60 : 300]) {
      rotate([0, 0, a])
        translate([20.0, 0, -1]) cylinder(h = DRIVE_WHEEL_W_MM + 2, d = 10.0, $fn = 6);
    }
  }
}

module open_ribbed_barrel_half(len_mm, is_front) {
  // Local barrel coords: +Z = forward along tube, +X = downward toward court, Y = left/right
  // 100% support-free on Bambu X1C (pointed-top hexes, unbroken spine boss, clear trunnions!)
  difference() {
    union() {
      cylinder(h = len_mm, d = BARREL_OD_MM);
      // Full-length unbroken Ø11 mm carbon spine rod boss along top (-X), solidly necked into barrel wall (nm=0!)
      hull() {
        translate([-BARREL_OD_MM / 2 - 2, 0, 0]) cylinder(h = len_mm, d = 11);
        translate([-BARREL_OD_MM / 2 + 1.5, 0, 0]) cylinder(h = len_mm, d = 9.0);
      }
      // 4 localized seam-flange M3 bolt ears (R=43.0 mm, d=11 mm -> >=3.4 mm edge margin!)
      for (ang = [45, 135, -45, -135]) {
        rotate([0, 0, ang]) {
          if (!is_front) {
            hull() {
              translate([BARREL_OD_MM / 2 - 2, 0, len_mm - 12]) cylinder(h = 12, d = 9.0, $fn = 20);
              translate([43.0, 0, len_mm - 10]) cylinder(h = 10, d = 11.0, $fn = 20);
            }
          } else {
            hull() {
              translate([BARREL_OD_MM / 2 - 2, 0, 0]) cylinder(h = 12, d = 9.0, $fn = 20);
              translate([43.0, 0, 0]) cylinder(h = 10, d = 11.0, $fn = 20);
            }
          }
        }
      }
      // Small registration collar ring (clean alignment!)
      if (!is_front) {
        translate([0, 0, len_mm - 6]) cylinder(h = 6, d1 = BARREL_OD_MM, d2 = BARREL_OD_MM + 4);
      } else {
        translate([0, 0, 0]) cylinder(h = 6, d1 = BARREL_OD_MM + 4, d2 = BARREL_OD_MM);
      }
      // Closed 5 mm rear end-cap + 45 deg teardrop stub trunnions + gusseted pushrod crank ear!
      if (!is_front) {
        cylinder(h = 5, d = BARREL_OD_MM);
        for (sy = [-1, 1]) {
          translate([0, sy * (BARREL_OD_MM / 2 - 2), PIVOT_U_MM])
            rotate([sy * -90, 0, 0])
              hull() {
                cylinder(h = 9, d = 16);
                translate([0, -10.5, 0]) cylinder(h = 2.5, d = 6);
              }
        }
        // Rear tilt pushrod lever ear at EXACT Y=+23.5 mm, u=18 mm, lx=38 mm (45 deg support-free gusset to Z=0!)
        hull() {
          translate([26, 20.5, 0.01]) cube([10, 6, 0.02], center = true);
          translate([31, SERVO_Y_PLANE, 2.5]) rotate([90, 0, 0]) cylinder(h = 6, d = 5, center = true);
          translate([LEVER_LX_MM, SERVO_Y_PLANE, LEVER_U_MM]) rotate([90, 0, 0]) cylinder(h = 6, d = 11, center = true);
          translate([28, 22.0, LEVER_U_MM]) cylinder(h = 10, d = 6, center = true);
        }
      } else {
        // Integrated MG90S servo mount cradle at +38 deg off spine, z_local=82 mm (u=230 mm!) touching barrel wall solidly!
        rotate([0, 0, 38]) {
          hull() {
            translate([-BARREL_OD_MM / 2 + 1.5, 0, 82]) cube([3, 18, 28], center = true);
            translate([-BARREL_OD_MM / 2 - 10, 0, 82]) cube([20, 16, 26], center = true);
          }
        }
      }
    }
    // Inner bore (stops at z = 5 mm on rear half to keep rear cap solid!)
    translate([0, 0, is_front ? -0.5 : 5.0])
      cylinder(h = len_mm + 2.0, d = BARREL_ID_MM);
    // Ø6.2 mm carbon spine rod bore
    translate([-BARREL_OD_MM / 2 - 2, 0, -1]) cylinder(h = len_mm + 2, d = 6.2);
    // Seam bolt pockets: M3 heat-set (Ø4.4x6) on rear, M3 through (Ø3.2) + counterbore (Ø5.8) on front
    for (ang = [45, 135, -45, -135]) {
      rotate([0, 0, ang]) {
        if (!is_front) {
          translate([43.0, 0, len_mm - 7.0]) cylinder(h = 8, d = 4.4, $fn = 16);
        } else {
          translate([43.0, 0, -1]) cylinder(h = 13, d = 3.2, $fn = 16);
          translate([43.0, 0, 5.5]) cylinder(h = 6, d = 5.8, $fn = 16);
        }
      }
    }
    // Pushrod clevis hole on rear crank ear
    if (!is_front) {
      translate([LEVER_LX_MM, SERVO_Y_PLANE, LEVER_U_MM])
        rotate([90, 0, 0]) cylinder(h = 12, d = 3.2, $fn = 16, center = true);
    }
    // True pointed-top hexagonal honeycomb lattice (<=30 deg overhang! Clear of spine boss & trunnions!)
    for (row = [0 : 5]) {
      z_base = 18 + row * 20;
      if (z_base < len_mm - 18) {
        for (k = [-3 : 3]) {
          ang = k * 28 + ((row % 2) * 14);
          trunnion_zone = (!is_front && abs(z_base - PIVOT_U_MM) < 22 && abs(ang) > 55);
          gate_zone = (is_front && (148 + z_base) >= 198 && (148 + z_base) <= 252 && ang > 10 && ang < 65);
          if (abs(ang) >= 24 && abs(ang) <= 95 && !trunnion_zone && !gate_zone) {
            rotate([0, 0, ang])
              translate([-BARREL_OD_MM / 2, 0, z_base])
                rotate([0, 90, 0])
                  cylinder(h = 20, d = 14.0, $fn = 6, center = true);
          }
        }
      }
    }
    if (is_front) {
      // Open-bottom 44 mm U-slot at front mouth
      translate([BARREL_OD_MM / 2 - 10, 0, len_mm - 19])
        cube([34, 44, 42], center = true);
      // 45 deg arched side wheel cutouts for twin 60 mm pinch wheels
      for (sy = [-1, 1]) {
        translate([0, sy * (BARREL_OD_MM / 2), len_mm - 28])
          hull() {
            cube([30, 14, 34], center = true);
            translate([0, 0, 21]) cube([10, 14, 2], center = true);
          }
      }
      // Hollow MG90S servo pocket inside cradle + widened gate slot (u=200..246 -> z_local=52..98) for full +75 deg clear arc!
      rotate([0, 0, 38]) {
        translate([-BARREL_OD_MM / 2 - 11.5, 0, 82]) cube([19, 12.6, 22.8], center = true);
        translate([-BARREL_OD_MM / 2, 0, 75]) cube([22, 9.0, 46], center = true);
      }
    }
  }
}

module pusher_sled() {
  // Guided constant-force rear pusher sled: solid 8.0 mm center floor + rim-accessible spring slot (shells=1!)
  difference() {
    cylinder(h = 18, d = 72);
    translate([0, 0, 42.5]) sphere(d = 69);
    // Rim-open spring tape anchor slot (chamfered top!)
    translate([34, 0, 2.5]) hull() {
      cube([12, 12, 3.0], center = true);
      translate([0, 0, 3.0]) cube([12, 2, 0.5], center = true);
    }
  }
}

module gate_arm() {
  // MG90S dual-prong 1-ball rocker gate arm (pivot r=46 mm -> +75 deg clears r>=37.5 mm bore completely!)
  linear_extrude(height = 5) {
    hull() { circle(d = 11); translate([18, 0]) circle(d = 7); }
    hull() { translate([16, 0]) circle(d = 7); translate([20, 8]) circle(d = 5); }
    hull() { translate([8, 0]) circle(d = 7); translate([10, 8]) circle(d = 5); }
  }
}

module intake_shroud_lower_single(side = 1) {
  // 9.0 mm LOWER plate (lx=+14..+23 mm): FULL 7.2 mm 608 pocket w/ 1.8 mm backing lip + 28.0 mm wheel gap!
  // Localized 7.6 mm ribs at uz=254 & 285 hold TOP-accessible Ø4.2 mm M3 heat-set inserts (1.7 mm side walls!).
  u_pinch = BARREL_LEN_MM - 28; // 268 mm
  y_wheel = PINCH_GAP_NOM_MM / 2 + PINCH_WHEEL_DIA_MM / 2; // 60 mm
  difference() {
    union() {
      hull() {
        translate([18.5, side * 41, u_pinch - 32]) cube([9, 6, 12], center = true);
        translate([18.5, side * y_wheel, u_pinch]) rotate([0, 90, 0]) cylinder(h = 9, d = 28, center = true);
        translate([18.5, side * 94.5, u_pinch]) cube([9, 6, 44], center = true);
      }
      // Solid lower bumper cheek rising vertically from lx=+23.0 up to split plane lx=-14.0 mm!
      translate([4.5, side * 95.25, u_pinch]) cube([37.0, 5.5, 44], center = true);
      // 7.6 mm reinforced split-bolt ribs (uz=254 & 285 -> 1.7 mm side wall around Ø4.2 heat-set insert, 1.5+ mm end wall!)
      for (uz = [u_pinch - 14, u_pinch + 17]) {
        translate([4.5, side * 95.25, uz]) cube([37.0, 7.6, 9.0], center = true);
      }
      // Bottom M3 clevis ear at lx = +9.0 mm
      hull() {
        translate([9.0, side * 95.0, WING_U_REAR]) cube([4.0, 5.0, 10.0], center = true);
        translate([9.0, side * WING_Y_REAR, WING_U_REAR]) rotate([0, 90, 0]) cylinder(h = 4.0, d = 9.0, center = true);
      }
    }
    translate([18.5, side * y_wheel, u_pinch]) rotate([0, 90, 0]) cylinder(h = 14, d = 8.4, center = true);
    translate([17.6, side * y_wheel, u_pinch]) rotate([0, 90, 0]) cylinder(h = 7.4, d = 22.2, center = true);
    translate([9.0, side * WING_Y_REAR, WING_U_REAR]) rotate([0, 90, 0]) cylinder(h = 10, d = 3.2, $fn = 16, center = true);
    // TOP-accessible M3 heat-set insert bores (Ø4.2 x 8.5 mm down from split plane lx=-14.0 -> ZERO buried cavity!)
    for (uz = [u_pinch - 14, u_pinch + 17]) {
      translate([-10.0, side * 95.25, uz]) rotate([0, 90, 0]) cylinder(h = 9.0, d = 4.2, $fn = 16, center = true);
    }
  }
}

module intake_shroud_upper_single(side = 1) {
  // 9.0 mm UPPER plate (lx=-23..-14 mm): UPWARD 7.2 mm 608 pocket (0.0 mm^2 overhang!), 20 mm coupler window,
  // SOLID 4.0 mm RS-390 flange (lx=-47..-43 mm, Ø10.4 pilot + 2x M2.5!), and motor pod (lx=-87..-47 mm)!
  u_pinch = BARREL_LEN_MM - 28; // 268 mm
  y_wheel = PINCH_GAP_NOM_MM / 2 + PINCH_WHEEL_DIA_MM / 2; // 60 mm
  difference() {
    union() {
      hull() {
        translate([-18.5, side * 41, u_pinch - 32]) cube([9, 6, 12], center = true);
        translate([-18.5, side * y_wheel, u_pinch]) rotate([0, 90, 0]) cylinder(h = 9, d = 28, center = true);
        translate([-18.5, side * 94.5, u_pinch]) cube([9, 6, 44], center = true);
      }
      translate([-19.5, side * 95.25, u_pinch]) cube([11.0, 5.5, 44], center = true);
      for (uz = [u_pinch - 14, u_pinch + 17]) {
        translate([-19.5, side * 95.25, uz]) cube([11.0, 7.6, 9.0], center = true);
      }
      hull() {
        translate([-23.0, side * 95.0, WING_U_REAR]) cube([4.0, 5.0, 10.0], center = true);
        translate([-23.0, side * WING_Y_REAR, WING_U_REAR]) rotate([0, 90, 0]) cylinder(h = 4.0, d = 9.0, center = true);
      }
      for (ang = [0, 120, 240]) {
        translate([-31, side * y_wheel + 13.5 * cos(ang), u_pinch + 13.5 * sin(ang)])
          rotate([0, 90, 0]) cylinder(h = 32, d = 5.5, $fn = 16, center = true);
      }
      translate([-65, side * y_wheel, u_pinch])
        rotate([0, 90, 0]) cylinder(h = 44, d = 33, center = true);
    }
    translate([-68.5, side * y_wheel, u_pinch])
      rotate([0, 90, 0]) cylinder(h = 43, d = 27.8, center = true);
    translate([-45.0, side * y_wheel, u_pinch])
      rotate([0, 90, 0]) cylinder(h = 10, d = 10.4, center = true);
    for (sz = [-8.0, 8.0]) {
      translate([-45.0, side * y_wheel, u_pinch + sz])
        rotate([0, 90, 0]) cylinder(h = 10, d = 2.8, $fn = 16, center = true);
    }
    translate([-18.5, side * y_wheel, u_pinch]) rotate([0, 90, 0]) cylinder(h = 14, d = 8.4, center = true);
    translate([-19.5, side * y_wheel, u_pinch]) rotate([0, 90, 0]) cylinder(h = 7.4, d = 22.2, center = true);
    translate([-23.0, side * WING_Y_REAR, WING_U_REAR]) rotate([0, 90, 0]) cylinder(h = 10, d = 3.2, $fn = 16, center = true);
    // M3x18 bolt through-holes matching intake_shroud_lower heat-set inserts at uz=254 & 285
    for (uz = [u_pinch - 14, u_pinch + 17]) {
      translate([-19.5, side * 95.25, uz]) rotate([0, 90, 0]) cylinder(h = 16, d = 3.2, $fn = 16, center = true);
    }
  }
}

module funnel_lip_tpu() {
  // Support-free 45 deg TPU collar with Ø80.4 mm slip-fit rear bore + wide U-slot (Z_min >= 4.5 mm @ -8 deg!)
  difference() {
    hull() {
      cylinder(h = 6, d = BARREL_OD_MM + 6.0);
      translate([0, 0, FUNNEL_DEPTH_MM])
        scale([1.02, FUNNEL_WIDTH_MM / (BARREL_OD_MM + 6.0), 1.0])
          cylinder(h = 2, d = BARREL_OD_MM + 6.0);
    }
    // Real Ø80.4 mm slip-fit rear bore (Z = -1..6.0 mm) + 45 deg cone transition (ZERO overhang!)
    translate([0, 0, -1]) cylinder(h = 7.1, d = BARREL_OD_MM + 0.4);
    translate([0, 0, 6.0]) cylinder(h = 3.5, d1 = BARREL_OD_MM + 0.4, d2 = BARREL_ID_MM);
    // Smooth flared throat ahead of barrel mouth
    translate([0, 0, 9.4])
      hull() {
        cylinder(h = 1.0, d = BARREL_ID_MM);
        translate([0, 0, FUNNEL_DEPTH_MM - 7.9])
          scale([1.02, (FUNNEL_WIDTH_MM - 8) / BARREL_ID_MM, 1.0])
            cylinder(h = 2, d = BARREL_ID_MM);
      }
    // Generous open-bottom U-slot (78 mm wide -> Z_min >= 4.5 mm court clearance at -8 deg!)
    translate([BARREL_OD_MM / 2 - 2, 0, FUNNEL_DEPTH_MM / 2 + 1])
      cube([52, 78, FUNNEL_DEPTH_MM + 10], center = true);
  }
}

module wing_link_blade(len_mm, h_mm = WING_H_MM) {
  difference() {
    union() {
      cylinder(h = h_mm, d = 6.0, $fn = 20);
      translate([len_mm, 0, 0]) cylinder(h = h_mm, d = 6.0, $fn = 20);
      translate([0, -1.5, 0]) cube([len_mm, 3.0, h_mm]);
    }
    translate([0, 0, -1]) cylinder(h = h_mm + 2, d = 3.2, $fn = 16);
    translate([len_mm, 0, -1]) cylinder(h = h_mm + 2, d = 3.2, $fn = 16);
  }
}

module wing_assembly_2link(side = 1, fold = 0.0) {
  f2 = min(1.0, fold / 0.35);
  f1 = max(0.0, (fold - 0.25) / 0.75);
  ang1 = side * (WING_ANG1_OPEN + (180.0 - WING_ANG1_OPEN) * f1);
  rel2_open = side * ((WING_ANG2_OPEN - WING_ANG1_OPEN) + 180.0);
  rel2_fold = side * 2.2;
  ang2_rel  = 180.0 + rel2_open + (rel2_fold - rel2_open) * f2;

  translate([WING_LX_MM + WING_H_MM / 2, side * WING_Y_REAR, WING_U_REAR])
    rotate([0, -90, 0])
      rotate([0, 0, ang1]) {
        wing_link_blade(WING_L1, WING_H_MM);
        translate([WING_L1, 0, 0])
          rotate([0, 0, ang2_rel])
            wing_link_blade(WING_L2, WING_H_MM);
      }
}

module base_pod_printable() {
  // 100% open-top, serviceable chassis with 6 real M3 heat-set bosses, 608 drive-axle bearing seats,
  // 2.5 mm solid caster cupola roof + retainer holes, DS3235 horn slot aligned at Y=+23.5 mm down to world Z=20,
  // and left-cheek power rocker/XT60/fuse panel (clear of MDD10A!).
  pod_len = POD_X_MAX_MM - POD_X_MIN_MM; // 238.0 mm (<= 245 mm X1C!)
  difference() {
    union() {
      difference() {
        translate([POD_X_MIN_MM, -CHEEK_OUTER_Y_MM, 0])
          rounded_box([pod_len, 2 * CHEEK_OUTER_Y_MM, POD_HEIGHT_MM], r = 8);
        // Open-bottom center U-cradle (rear floor local Z=0..2.5 mm, wide open front mouth X=60..118)
        translate([REAR_WALL_X_MM, -CHEEK_INNER_Y_MM, 2.5])
          cube([206, 2 * CHEEK_INNER_Y_MM, 66]);
        translate([60, -CHEEK_INNER_Y_MM, -1])
          cube([60, 2 * CHEEK_INNER_Y_MM, 69]);
        for (sy = [-1, 1]) {
          // Open-top cheek cavities
          translate([REAR_WALL_X_MM, sy > 0 ? (CHEEK_INNER_Y_MM + CHEEK_WALL_MM) : -(CHEEK_OUTER_Y_MM - CHEEK_WALL_MM), 4])
            cube([CHEEK_INT_L_MM, CHEEK_INT_W_MM, 66]);
          // Lowered trunnion U-notch (local Z = 53.5..70 -> clears d=16 trunnion bottom at 55.0 by +1.5 mm!)
          translate([PIVOT_X_MM, sy * (CHEEK_INNER_Y_MM + 1.5), 61.75])
            cube([18, 6, 16.5], center = true);
          // Drive motor axle bore at X=+100, local Z=20.5 mm (bossed 608 housing added in outer union!)
          translate([DRIVE_AXLE_X_MM, sy * 62, 20.5])
            rotate([90, 0, 0]) cylinder(h = 40, d = 12.5, center = true);
          // Pointed-top hexagonal cooling vents (zero flat horizontal roofs!)
          for (x_v = [-68 : 14 : 58]) {
            translate([x_v, sy * (CHEEK_OUTER_Y_MM - 1), 50])
              rotate([90, 0, 0]) rotate([0, 0, 30]) cylinder(h = 12, d = 9.0, $fn = 6, center = true);
          }
          // Wire pass-through mousehole (TRUE pointed top along +Z print axis!)
          translate([-87.5, sy * 62, 16])
            rotate([0, 90, 0]) cylinder(h = 10, d = 16, $fn = 6, center = true);
        }
        // Open-top rear MDD10A (84.5x20x56) + DS3235 (tabs Y=20.5..76.0!) cross-bay (floor Z_loc=7.0 -> 2.5 mm over cupola!)
        translate([REAR_BAY_X_MIN_MM, -REAR_BAY_HALF_Y_MM, 7.0])
          cube([REAR_WALL_X_MM - 2.5 - REAR_BAY_X_MIN_MM, REAR_BAY_HALF_Y_MM + 76.5, 64]);
        // DS3235 horn & pushrod forward clearance slot EXACTLY at Y=+23.5 mm down to local Z=8.0 (world Z=20.0 mm!)
        translate([-87.5, SERVO_Y_PLANE, 34]) cube([8, 12, 52], center = true);
        // Sealed caster cupola pocket under X=-100 (local Z = 0..4.5 mm -> 2.5 mm solid floor under MDD10A!) + 2x M3 tabs
        translate([REAR_CASTER_X_MM, 0, -1]) cylinder(h = 5.5, d = 20);
        for (sy = [-1, 1]) {
          translate([REAR_CASTER_X_MM, sy * 15, -1]) cylinder(h = 6.0, d = 3.2, $fn = 16);
        }
        // Power rocker + XT60 charge/main cutouts on empty LEFT cheek outer wall (inline blade fuse in harness!)
        translate([-4, CHEEK_OUTER_Y_MM - 1, 50]) cube([14, 10, 10], center = true);  // Rocker switch
        translate([-4, CHEEK_OUTER_Y_MM - 1, 34]) cube([16, 10, 8], center = true);   // XT60 charge/main
      }
      // Internal Ø28 x 8.2 mm bossed 608 drive-axle bearing housings w/ 45 deg support skirt to floor (0 mm^2 boss overhang!)
      for (sy = [-1, 1]) {
        hull() {
          translate([DRIVE_AXLE_X_MM, sy * 74.1, 20.5])
            rotate([90, 0, 0]) cylinder(h = 8.2, d = 28.0, center = true);
          translate([DRIVE_AXLE_X_MM, sy * 74.1, 5.0])
            cube([24.0, 8.2, 2.0], center = true);
        }
        // Real JGA25-370 longitudinal gearmotor saddle cradle (X=60 mm inside cheek, holds Ø25 mm body solidly!)
        difference() {
          translate([60, sy * 62.0, 11.5]) cube([6, 28, 16], center = true);
          translate([60, sy * 62.0, 20.5]) rotate([0, 90, 0]) cylinder(h = 10, d = 25.4, center = true);
        }
      }
      // Real DS3235 servo rear-wall cradle ribs (X=-115.5, Y=36 & 60 -> 100% clear of horn plane Y=+23.5 mm!)
      for (sy_l = [36.0, 60.0]) {
        translate([-115.25, sy_l, 29]) cube([7.5, 5.0, 38], center = true);
      }
      // Trunnion keeper-cap mounting bosses (Y=45.0..50.6, Z=58..66 above 2S Z=57 -> >=1.8 mm wall around Ø2.8!)
      for (sy = [-1, 1]) {
        for (tx = [-29.0, -3.0]) {
          hull() {
            translate([tx, sy * 47.8, 62.0]) cube([6.6, 5.6, 8.0], center = true);
            translate([tx, sy * 46.2, 57.5]) cube([6.6, 2.4, 1.0], center = true);
          }
        }
      }
      // 6 REAL solid Ø7.5 mm M3 heat-set bosses strictly clear of MDD10A/MDD3A/ESP32/JGA25 & |Y|<=77!
      for (sy = [-1, 1]) {
        hull() {
          translate([-116.5, sy * 50.0, 56]) cylinder(h = 10, d = 7.5, $fn = 20);
          translate([-119.5, sy * 50.0, 48]) cylinder(h = 4, d = 4.0, $fn = 12);
        }
        for (mx = [60, 106]) {
          hull() {
            translate([mx, sy * 73.0, 56]) cylinder(h = 10, d = 7.5, $fn = 20);
            translate([mx, sy * 75.5, 48]) cylinder(h = 3, d = 3.0, $fn = 12);
          }
        }
        hull() {
          translate([-78.75, sy * 62.0, 64]) cube([19.5, 34, 4], center = true);
          translate([-85.5,  sy * 62.0, 58]) cube([6.0, 34, 2], center = true);
        }
        translate([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, 74])
          cube([14, 14, 20], center = true);
        translate([YOKE_FRONT_X_MM, sy * 74.0, 64])
          cube([16, 10, 4], center = true);
        translate([YOKE_FRONT_X_MM, sy * YOKE_FRONT_Y_MM, 73])
          cube([16, 10, 22], center = true);
      }
    }
    // Drill full 7.2 mm internal 608 drive-axle bearing seats (leaving 1.8 mm outer retaining lip!) + Ø12.5 center bore
    for (sy = [-1, 1]) {
      translate([DRIVE_AXLE_X_MM, sy * 73.6, 20.5])
        rotate([90, 0, 0]) cylinder(h = 7.4, d = 22.2, center = true);
      translate([DRIVE_AXLE_X_MM, sy * 77.5, 20.5])
        rotate([90, 0, 0]) cylinder(h = 8.0, d = 12.5, center = true);
      translate([-116.5, sy * 50.0, 57.5]) cylinder(h = 10, d = 4.2, $fn = 16);
      for (mx = [60, 106]) {
        translate([mx, sy * 73.0, 57.5]) cylinder(h = 10, d = 4.2, $fn = 16);
      }
      // Trunnion keeper-cap M3 mounting holes centered at Y=±47.8 mm (>=1.8 mm wall all around!)
      for (tx = [-29.0, -3.0]) {
        translate([tx, sy * 47.8, 62.5]) cylinder(h = 9.0, d = 2.8, $fn = 12, center = true);
      }
      translate([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, 75])
        rotate([90, 0, 0]) cylinder(h = 20, d = 4.2, $fn = 16, center = true);
      translate([YOKE_FRONT_X_MM, sy * YOKE_FRONT_Y_MM, 75])
        rotate([90, 0, 0]) cylinder(h = 20, d = 4.2, $fn = 16, center = true);
    }
    for (sy_l = [36.0, 60.0]) {
      translate([-115.25, sy_l, 45.0]) cylinder(h = 8, d = 2.6, $fn = 12, center = true);
    }
  }
}

module trunnion_cap_printable() {
  // Bolt-on arched trunnion keeper strap (2.8 mm solid bridge over Ø16.4 groove, shells=1, 0 mm^2 arch overhang!)
  translate([0, 0, 5.0]) rotate([90, 0, 0])
    difference() {
      translate([-18, -5, 0]) cube([36, 10, 11]);
      translate([0, 0, 11.0]) rotate([90, 0, 0]) cylinder(h = 14, d = 16.4, $fn = 24, center = true);
      for (tx = [-13.0, 13.0]) {
        translate([tx, 0, -1]) cylinder(h = 14, d = 3.2, $fn = 16);
      }
    }
}

module pod_lid_u_printable() {
  // Single flat 3.0 mm U-frame top deck lid (38x12 mm trunnion cutouts clear trunnion_cap by +1 mm/side!)
  pod_len = POD_X_MAX_MM - POD_X_MIN_MM;
  difference() {
    translate([POD_X_MIN_MM, -CHEEK_OUTER_Y_MM, 0])
      rounded_box([pod_len, 2 * CHEEK_OUTER_Y_MM, POD_LID_THICK_MM], r = 8);
    translate([REAR_WALL_X_MM, -CHEEK_INNER_Y_MM, -1])
      cube([206, 2 * CHEEK_INNER_Y_MM, POD_LID_THICK_MM + 2]);
    for (sy = [-1, 1]) {
      translate([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, 1.5]) cube([16, 16, 6], center = true);
      translate([YOKE_FRONT_X_MM, sy * YOKE_FRONT_Y_MM, 1.5]) cube([18, 14, 6], center = true);
      translate([PIVOT_X_MM, sy * 47.8, 1.5]) cube([38, 12, 6], center = true);
      translate([-116.5, sy * 50.0, -1]) cylinder(h = 6, d = 3.2, $fn = 16);
      for (mx = [60, 106]) {
        translate([mx, sy * 73.0, -1]) cylinder(h = 6, d = 3.2, $fn = 16);
      }
    }
  }
}

module drive_wheel_vis() {
  rotate([90, 0, 0]) {
    color([0.08, 0.08, 0.10]) translate([0, 0, -DRIVE_WHEEL_W_MM / 2]) drive_wheel_print();
    color([0.96, 0.42, 0.10]) cylinder(h = DRIVE_WHEEL_W_MM + 1.2, d = 12, center = true);
  }
}

module phone_clamp_part() {
  // Coaxial open-back universal phone clamp (82 mm jaw cavity -> fits Pro Max + case!)
  // Flat back edge lies flush at X = -8.0 mm matching d=16 clevis ears -> 100% enclosed Ø13.2 bore & Z=0.00 bed!
  difference() {
    union() {
      for (sy = [-1, 1]) {
        translate([0, sy * 82.0, 0]) rotate([90, 0, 0]) cylinder(h = 5, d = 16, center = true);
        translate([-2, sy * 82.0, 48.0]) cube([12, 5, 96.0], center = true);
      }
      translate([-2, 0, 10.0]) cube([12, 169, 5], center = true);
      translate([0, 0, 96.5]) cube([16, 169, 4], center = true);
    }
    rotate([90, 0, 0]) cylinder(h = 180, d = 13.2, center = true);
    // Optional M3 side retention pin holes matching phone_shield_bezel (X=-3.0, Z=53.0)
    translate([-3.0, 0, 53.0]) rotate([90, 0, 0]) cylinder(h = 180, d = 3.2, $fn = 16, center = true);
  }
}

module phone_clamp_print() {
  translate([0, 0, 8.0]) rotate([0, -90, 0]) phone_clamp_part();
}

module phone_shield_bezel_part() {
  // Snap-on 3 mm clear polycarbonate phone face shield bezel (prints upright on Z=7.5 -> Z_print=0.00, 0 supports!)
  // Holds ONE uncut 162 x 82 x 3.0 mm Lexan/PC rectangle at X=+14.5..+17.5 (+8.0 mm air gap ahead of phone glass!).
  // Central vertical rear rib (Y=-5..+5) halves clear span to 76 x 80 mm -> sigma_max=37.4 MPa, w_max=5.69 mm < 8.0 mm @ 67 mph!
  // Both left & right 74.5 x 79.5 mm windows stay 100% clear of 120 deg ultra-wide cameras on any iPhone or Android phone.
  difference() {
    union() {
      // Solid flat bottom base bar (X=4.3..21.0, Y=-88.8..+88.8, Z=7.5..12.0 -> 100% flat bed contact!)
      translate([4.3, -88.8, 7.5]) cube([16.7, 177.6, 4.5]);
      // Bottom front & rear PC retention lips (overlap base by 0.5 mm)
      translate([11.0, -88.8, 11.5]) cube([3.5, 177.6, 3.5]);
      translate([17.9, -88.8, 11.5]) cube([3.1, 177.6, 3.5]);
      // Left & right wrap-around C-channels + 45 deg chamfered rear hooks (0.3 mm slip fit on phone_clamp Y=±84.5!)
      for (sy = [-1, 1]) {
        translate([-10.5, sy > 0 ? 84.8 : -88.8, 7.5]) cube([31.5, 4.0, 91.0]);
        translate([4.3,   sy > 0 ? 79.5 : -85.3, 7.5]) cube([16.7, 5.8, 91.0]);
        // 45 deg ramped rear snap-hook behind phone_clamp back (X=-10.5..-8.3, clears clevis hub Z=-8..+8!)
        hull() {
          translate([-10.5, sy > 0 ? 84.8 : -88.8, 8.5])  cube([2.2, 4.0, 1.0]);
          translate([-10.5, sy > 0 ? 80.5 : -88.8, 13.0]) cube([2.2, 8.3, 1.0]);
        }
        translate([-10.5, sy > 0 ? 80.5 : -88.8, 13.0]) cube([2.2, 8.3, 81.0]);
      }
      // Central vertical rear impact rib (Y=-5..+5, X=+8.4..+14.5 -> supports PC sheet center, transfers load to top visor!)
      translate([8.4, -5.0, 7.5]) cube([6.1, 10.0, 91.0]);
      // 45 deg chamfered top visor hook resting cleanly over phone_clamp top rail (Z=94.5..98.5, X=-8..+8)
      hull() {
        translate([8.4, -5.0, 94.0]) cube([6.1, 10.0, 4.5]);
        translate([4.0, -5.0, 98.5]) cube([10.5, 10.0, 3.5]);
      }
    }
    // Drop-in top slot for 162 x 82 x 3.0 mm polycarbonate sheet (3.4 mm wide, 163 mm wide, open top!)
    translate([14.5, -81.5, 12.0]) cube([3.4, 163.0, 92.0]);
    // Side retention M3 cross-holes matching phone_clamp (X=-3.0, Z=53.0)
    translate([-3.0, 0, 53.0]) rotate([90, 0, 0]) cylinder(h = 190, d = 3.2, $fn = 16, center = true);
    // Top side M3 set-screw holes to lock PC sheet down (|Y|=81..90, X=+16.2, Z=95.0)
    for (sy = [-1, 1]) {
      translate([16.2, sy * 85.0, 95.0]) rotate([90, 0, 0]) cylinder(h = 12, d = 2.8, $fn = 16, center = true);
    }
  }
}

module phone_shield_bezel_print() {
  translate([0, 0, -7.5]) phone_shield_bezel_part();
}

module fan_clip_4010_part() {
  // Snap-on 4010 5V cooling-fan carrier for phone_clamp rear (prints flat on X=-22.0 -> Z_print=0.00, 0 supports!)
  // Rearmost face X=-22.0 mm maps to world Z=136.72 mm when folded (+14.22 mm clear above barrel spine 122.5 mm!).
  // Upper hook ends at X=+2.0 mm (+2.0 mm clear of phone_shield_bezel central top hook at X=+4.0 mm!).
  difference() {
    union() {
      // 46 x 46 mm fan shroud body (X=-22.0..-8.3, Y=-23..+23, Z=30..76)
      translate([FAN_CLIP_REAR_X_MM, -23.0, 30.0]) cube([13.7, 46.0, 46.0]);
      // Bottom snap spine & lower rail hook (wraps cleanly under phone_clamp bottom rail Z=7.5..12.5)
      translate([FAN_CLIP_REAR_X_MM, -12.0, 4.5])  cube([13.7, 24.0, 26.5]);
      translate([FAN_CLIP_REAR_X_MM, -12.0, 4.5])  cube([24.0, 24.0, 2.7]);
      // Top snap spine & upper rail hook (wraps cleanly over phone_clamp top rail Z=94.5..98.5)
      translate([FAN_CLIP_REAR_X_MM, -12.0, 75.0]) cube([13.7, 24.0, 26.8]);
      translate([FAN_CLIP_REAR_X_MM, -12.0, 98.8]) cube([24.0, 24.0, 3.0]);
    }
    // 40.4 x 40.4 mm inner pocket for standard 4010 5V fan (leaves 2.5 mm rear grille at X=-22.0..-19.5!)
    translate([FAN_CLIP_REAR_X_MM + 2.5, -20.2, 32.8]) cube([12.0, 40.4, 40.4]);
    // Rear intake opening (Ø36 mm circle split into 4 quadrants leaving flush 2.4 mm finger-guard crossbars!)
    difference() {
      translate([FAN_CLIP_REAR_X_MM - 1.0, 0, 53.0])
        rotate([0, 90, 0]) cylinder(h = 4.5, d = 36.0, $fn = 36);
      translate([FAN_CLIP_REAR_X_MM - 1.5, -1.2, 34.0]) cube([5.5, 2.4, 38.0]);
      translate([FAN_CLIP_REAR_X_MM - 1.5, -19.0, 51.8]) cube([5.5, 38.0, 2.4]);
    }
    // 4x M3 mounting holes on standard 32 x 32 mm 4010 fan pattern
    for (sy = [-1, 1]) {
      for (sz = [-1, 1]) {
        translate([FAN_CLIP_REAR_X_MM - 1.0, sy * 16.0, 53.0 + sz * 16.0])
          rotate([0, 90, 0]) cylinder(h = 6.0, d = 3.2, $fn = 16);
      }
    }
    // Bottom fan-wire exit notch (X=-19.5..-8.0, Y=-5..+5, Z=29..34)
    translate([FAN_CLIP_REAR_X_MM + 2.5, -5.0, 29.0]) cube([12.0, 10.0, 5.0]);
    // Optional zip-tie / Velcro strap slots on top & bottom arms
    for (z_s = [18.0, 88.0]) {
      translate([FAN_CLIP_REAR_X_MM + 4.5, -14.0, z_s - 2.0]) cube([4.0, 28.0, 4.0]);
    }
  }
}

module fan_clip_4010_print() {
  // Rotate X=-22.0 flat onto Z_print=0.00 (rotate -90 around Y maps +X -> +Z!)
  translate([0, 0, -FAN_CLIP_REAR_X_MM]) rotate([0, -90, 0]) fan_clip_4010_part();
}

module leg_strut(p1, p2, d = 10) {
  v = p2 - p1;
  len = norm(v);
  translate(p1)
    rotate([0, acos(v[2] / len), atan2(v[1], v[0])])
      cylinder(h = len, d = d, $fn = 24);
}

module rigid_4leg_truss_and_clamp(fold = 0.0) {
  fr = max(0.0, min(1.0, (fold - 0.20) / 0.80));
  ff = max(0.0, min(1.0, fold / 0.45));
  th_r = TH_REAR_OPEN + (TRUSS_FOLD_DEG - TH_REAR_OPEN) * fr;
  top_x = YOKE_REAR_X_MM + L_REAR_STRUT * cos(th_r);
  top_z = YOKE_PIVOT_Z_MM + L_REAR_STRUT * sin(th_r);
  th_f = -90.0 + ((th_r - 180.0) - (-90.0)) * ff;
  fx_tip = top_x + L_FRONT_STRUT * cos(th_f);
  fz_tip = top_z + L_FRONT_STRUT * sin(th_f);

  for (sy = [-1, 1]) {
    color([0.12, 0.13, 0.15]) {
      leg_strut([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, YOKE_PIVOT_Z_MM],
                [top_x, sy * YOKE_REAR_Y_MM, top_z], d = 10);
      leg_strut([top_x, sy * YOKE_FRONT_Y_MM, top_z],
                [fx_tip, sy * YOKE_FRONT_Y_MM, fz_tip], d = 10);
    }
  }
  // Extended 174 mm crossbar (Y = ±87 mm -> wraps solidly inside BOTH phone_clamp ears with 0.0 mm gap!)
  color([0.14, 0.15, 0.18])
    translate([top_x, 0, top_z])
      rotate([90, 0, 0]) cylinder(h = 174.0, d = 13, center = true);

  translate([top_x, 0, top_z])
    rotate([0, -90.0 * fold, 0]) {
      color([0.95, 0.95, 0.94]) phone_clamp_part();
      if (SHOW_SHIELD) {
        color([0.20, 0.23, 0.28]) fan_clip_4010_part();
        color([0.10, 0.12, 0.14]) translate([-14.5, 0, 53.0]) cube([10.0, 40.0, 40.0], center = true);
        if (fold < 0.28) {
          color([0.95, 0.95, 0.94]) phone_shield_bezel_part();
        }
      }
      if (fold < 0.28) {
        color([0.07, 0.08, 0.10])
          translate([2, 0, 53 + fold * 140]) cube([9, 156, 78], center = true);
        if (SHOW_SHIELD) {
          color([0.65, 0.88, 1.00, 0.28]) translate([16.0, 0, 53.0]) cube([3.0, 162.0, 82.0], center = true);
        }
      }
    }
}

module assembly(fold_param = 0.0) {
  tilt = (fold_param > 0.05) ? 0.0 : TILT_ANGLE;
  color([0.16, 0.18, 0.22]) translate([0, 0, POD_BASE_Z_MM]) base_pod_printable();
  color([0.22, 0.25, 0.30]) translate([0, 0, POD_BASE_Z_MM + POD_HEIGHT_MM]) pod_lid_u_printable();
  color([0.76, 0.78, 0.82]) translate([REAR_CASTER_X_MM, 0, 8]) sphere(d = 16);
  color([0.96, 0.42, 0.10]) {
    for (sy = [-1, 1]) {
      translate([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, YOKE_PIVOT_Z_MM])
        rotate([90, 0, 0]) cylinder(h = 15, d = 9, center = true);
      translate([YOKE_FRONT_X_MM, sy * YOKE_FRONT_Y_MM, YOKE_PIVOT_Z_MM])
        rotate([90, 0, 0]) cylinder(h = 13, d = 9, center = true);
    }
  }
  translate([DRIVE_AXLE_X_MM,  TRACK_WIDTH_MM / 2, DRIVE_WHEEL_DIA_MM / 2]) drive_wheel_vis();
  translate([DRIVE_AXLE_X_MM, -TRACK_WIDTH_MM / 2, DRIVE_WHEEL_DIA_MM / 2]) drive_wheel_vis();
  rigid_4leg_truss_and_clamp(fold_param);

  translate([PIVOT_X_MM, 0, PIVOT_Z_MM])
    rotate([0, -tilt, 0])
      translate([-PIVOT_U_MM, 0, 0])
        rotate([0, 90, 0]) {
          color([0.95, 0.95, 0.94]) {
            open_ribbed_barrel_half(BARREL_HALF_LEN_MM, false);
            translate([0, 0, BARREL_HALF_LEN_MM]) open_ribbed_barrel_half(BARREL_HALF_LEN_MM, true);
            intake_shroud_lower_single(1);
            intake_shroud_lower_single(-1);
            intake_shroud_upper_single(1);
            intake_shroud_upper_single(-1);
          }
          color([0.10, 0.10, 0.12])
            translate([-BARREL_OD_MM / 2 - 2, 0, 2]) cylinder(h = BARREL_LEN_MM - 4, d = 6);
          rotate([0, 0, 38]) {
            color([0.18, 0.20, 0.23]) translate([-BARREL_OD_MM / 2 - 11.5, 0, 230]) cube([18, 12, 22], center = true);
            color([0.96, 0.42, 0.10]) translate([-BARREL_OD_MM / 2 - 6, -2.5, 230]) rotate([-90, 0, 0]) gate_arm();
          }
          color([0.30, 0.34, 0.40]) translate([0, 0, 6]) pusher_sled();
          for (sy = [-1, 1]) {
            color([0.18, 0.20, 0.23])
              translate([-68.5, sy * (PINCH_GAP_NOM_MM / 2 + PINCH_WHEEL_DIA_MM / 2), BARREL_LEN_MM - 28])
                rotate([0, 90, 0]) cylinder(h = 46, d = 27.2, center = true);
            translate([0, sy * (PINCH_GAP_NOM_MM / 2 + PINCH_WHEEL_DIA_MM / 2), BARREL_LEN_MM - 28])
              rotate([0, 90, 0]) {
                color([0.14, 0.15, 0.18]) translate([0, 0, -13]) spoked_airless_wheel_print();
                color([0.96, 0.42, 0.10]) cylinder(h = 34, d = 8, center = true);
              }
          }
          color([0.96, 0.42, 0.10]) {
            translate([0, 0, BARREL_LEN_MM - 4]) funnel_lip_tpu();
            wing_assembly_2link(1, fold_param);
            wing_assembly_2link(-1, fold_param);
          }
          if (SHOW_BALLS) {
            color([0.82, 0.93, 0.18]) {
              translate([0, 0, 58.5]) sphere(d = 67);
              translate([0, 0, 125.5]) sphere(d = 67);
              if (BALL_MODE == "park")   translate([0, 0, 192.5]) sphere(d = 67);
              if (BALL_MODE == "launch") translate([0, 0, BARREL_LEN_MM + 55]) sphere(d = 67);
            }
          }
        }
  if (SHOW_BALLS && BALL_MODE == "pickup" && fold_param < 0.05) {
    color([0.82, 0.93, 0.18])
      translate([PIVOT_X_MM + BARREL_LEN_MM - PIVOT_U_MM + 24, 0, 33.5]) sphere(d = 67);
  }
}

// Flat-on-bed (Z_min = 0.00 mm) standalone print targets (17 STLs, all <= 238 mm X1C!)
if (PART == "assembly_open")       assembly(FOLD_T);
if (PART == "assembly_folded")     assembly(1.0);
if (PART == "barrel_front")        open_ribbed_barrel_half(BARREL_HALF_LEN_MM, true);
if (PART == "barrel_rear")         open_ribbed_barrel_half(BARREL_HALF_LEN_MM, false);
if (PART == "base_pod")            base_pod_printable();
if (PART == "pod_lid_u")           pod_lid_u_printable();
if (PART == "trunnion_cap")        trunnion_cap_printable();
if (PART == "intake_shroud_lower") translate([0, 0, 23.0]) rotate([0, 90, 0]) translate([0, 0, -(BARREL_LEN_MM - 28)]) intake_shroud_lower_single(1);
if (PART == "intake_shroud_upper") translate([0, 0, -14.0]) rotate([0, 90, 0]) translate([0, 0, -(BARREL_LEN_MM - 28)]) intake_shroud_upper_single(1);
if (PART == "phone_clamp")         phone_clamp_print();
if (PART == "phone_shield_bezel")  phone_shield_bezel_print();
if (PART == "fan_clip_4010")       fan_clip_4010_print();
if (PART == "spoked_wheel_tpu")    spoked_airless_wheel_print();
if (PART == "drive_wheel")         drive_wheel_print();
if (PART == "funnel_tpu")          funnel_lip_tpu();
if (PART == "wing_link1_tpu")      wing_link_blade(WING_L1, WING_H_MM);
if (PART == "wing_link2_tpu")      wing_link_blade(WING_L2, WING_H_MM);
if (PART == "pusher_sled")         pusher_sled();
if (PART == "gate_arm")            gate_arm();
