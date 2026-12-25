// OP-COURT POCKET Rev 7.1 (Sub-$175 Full-Featured — Zero Feature Loss, 3S 18650, Direct-Drive, 18x M8 Nuts!)
//   - Transverse direct-drive JGA25-370 (50.5 mm bay, +1.5 mm wheel-to-wall, +1.25 mm wing-to-tire!)
//   - 18x M8 nuts (20.5 mm deep -> fits DIN 934 & ISO 4032!) + 6-slit snap-flex Ø16 steel ball caster!
//   - ONE Ø6 mm x 1.2 m fiberglass rod + printed snap-in X-brace & 99.15 mm lock-stays + shared Rev Z14d holder!
//   - Folded 380 x 260 x 190 mm | 22 zero-mirror watertight X1C STLs (<= 240 mm)

$fn = 48;

// --- Canonical Rev 7.1 Constants ---
MAGAZINE_CAPACITY  = 3;
BARREL_ID_MM       = 72.0;
BARREL_WALL_MM     = 3.0;
BARREL_OD_MM       = BARREL_ID_MM + 2 * BARREL_WALL_MM;  // 78.0 mm
BARREL_LEN_MM      = 294.0;                              // Trimmed 16 mm nose -> Ø60 flywheels (u=244..304) POP 10 mm proud!
BARREL_HALF_LEN_MM = 155.0;                              // Rear half u=0..155 (keeps exact 3-ball magazine & 528 mm sled belt!)
BARREL_FRONT_LEN_MM = BARREL_LEN_MM - BARREL_HALF_LEN_MM; // Front half u=155..294 (139.0 mm)

PIVOT_X_MM         = -16.0;
PIVOT_Z_MM         = 82.5;    // pod local Z = 70.5 mm (+5.8 mm funnel clearance @ -8 deg!)
PIVOT_U_MM         = 50.0;
PICKUP_TILT_DEG    = -8.0;
LAUNCH_TILT_DEG    = 26.0;

// Motorized GT2 Indexed Sled Constants (offset laterally to Y=-10.0 -> clears spine rod & Ø11 carriage!)
SLED_PULLEY_U_MM   = 254.0;   // 20T GT2 drive pulley @ (u=254, lx=-48.5, Y=-10.0 -> +2.6 mm clear of carriage!)
SLED_IDLER_U_MM    = 10.0;    // 20T GT2 rear idler   @ (u=10,  lx=-48.5, Y=-10.0 -> +2.6 mm clear of homed sled!)
SLED_BELT_Y_MM     = -10.0;   // Lateral offset outside |Y|<=5.5 carriage (zero rod interference!)
SLED_MOTOR_Y_FACE  = -20.0;   // JGA25-370 body Y=-70..-20 on SAME -Y side as pulley (native 12 mm shaft reaches Y=-8.0 -> ZERO Y=0 crossing!)
SLED_HOME_SW_U_MM  = 18.0;    // KW11 home limit switch pocket @ Y=-7.5 (touches sled side flag!)

// Chassis (Rev 7: 240 x 192 x 82 mm -> transverse 50 mm direct-drive JGA25-370, 0 bevels, fits X1C w/ 64 mm spare!)
POD_BASE_Z_MM      = 12.0;
POD_HEIGHT_MM      = 82.0;    // Top of base_pod = world Z 94.0 mm (lid 94..97 mm)
POD_LID_THICK_MM   = 3.0;
POD_X_MIN_MM       = -122.0;
POD_X_MAX_MM       = 118.0;   // 240.0 mm length exact
REAR_BAY_X_MIN_MM  = -119.0;
REAR_WALL_X_MM     = -88.5;
CHEEK_INNER_Y_MM   = 40.5;    // 1.5 mm clear of Ø78 barrel!
CHEEK_CAV_IN_Y     = 43.0;    // 50.5 mm clear pocket (43.0..93.5) fits 50.0 mm JGA25-370 can!
CHEEK_CAV_OUT_Y    = 93.5;
CHEEK_OUTER_Y_MM   = 96.0;    // 192.0 mm width (64 mm X1C margin!)

// Direct-Drive Transverse Front Wheels (+1.5 mm clear of 96.0 mm outer cheek walls!)
DRIVE_AXLE_X_MM    = 100.0;
REAR_CASTER_X_MM   = -100.0;
DRIVE_WHEEL_DIA_MM = 65.0;
DRIVE_WHEEL_W_MM   = 16.0;
TRACK_WIDTH_MM     = 211.0;   // Y=±105.5 mm -> wheel Y=±97.5..113.5 (+1.5 mm clear of pod wall!)
DRIVE_MOTOR_RPM    = 1000.0;

// Pinch / Launch Wheels + PARALLEL-AXIS GT2 6 mm Belt RS-390 Drive (50.0 mm CD!)
PINCH_U_MM         = 274.0;
PINCH_WHEEL_DIA_MM = 60.0;
PINCH_GAP_NOM_MM   = 60.0;
PINCH_GAP_WET_MM   = 64.0;
Y_WHEEL_MM         = PINCH_GAP_NOM_MM / 2 + PINCH_WHEEL_DIA_MM / 2; // 60.0 mm
COWL_SPLIT_LX      = -15.5;   // 31.0 mm wheel well (-15.5..+15.5) -> fits 26 wheel + 3 ring + 2 mm!
RS390_U_MM         = 224.0;   // Parallel lx axis, 50.0 mm behind PINCH_U=274 (16T->16T GT2 132 mm belt!)
RS390_Y_MM         = 60.0;

// Proud-Mouth Scalloped TPU Guard + Ground-Skimming Wings (rollers pop 10 mm proud of tube; outer bumpers @ u=306 guard net!)
FUNNEL_WIDTH_MM    = 122.0;
FUNNEL_DEPTH_MM    = 12.0;
WING_SPAN_MM       = 248.0;
WING_LEN_MM        = 84.0;
WING_H_MM          = 32.0;
WING_LX_MM         = 0.0;
WING_U_REAR        = 280.0;
WING_Y_REAR        = 118.0;   // Inner face 114.75 -> +1.25 mm clear outside 113.5 mm tire folded!
WING_U_TIP         = 374.0;
WING_Y_TIP         = 124.0;   // +6.0 mm positive outward flare beyond WING_Y_REAR (zero toe-in!)
WING_U_LATCH       = 297.0;
WING_Y_LATCH       = 65.5;
WING_L1            = sqrt(pow(WING_U_TIP - WING_U_REAR, 2) + pow(WING_Y_TIP - WING_Y_REAR, 2));
WING_L2            = sqrt(pow(WING_U_LATCH - WING_U_TIP, 2) + pow(WING_Y_LATCH - WING_Y_TIP, 2));
WING_ANG1_OPEN     = atan2(WING_Y_TIP - WING_U_REAR * 0 - WING_Y_REAR, WING_U_TIP - WING_U_REAR);
WING_ANG2_OPEN     = atan2(WING_Y_LATCH - WING_Y_TIP, WING_U_LATCH - WING_U_TIP);

// Exact Bounded DS3235 4-Bar Linkage (horn X in [-114.1, -90.5], 5.01x ratio @ -8 deg!)
SERVO_X_MM         = -101.0;
SERVO_Y_PLANE      = 23.5;
SERVO_Z_MM         = 64.0;    // pod local Z = 52.0 mm (tabs Z_loc=25..79 -> +3.0 mm clear of 82 lid!)
SERVO_HORN_R       = 14.0;
LEVER_U_MM         = 22.0;
LEVER_LX_MM        = 34.0;
TILT_SERVO_KGCM    = 31.0;

// Lowered Rock-Solid Tapered YZ Wishbone Mast (222 mm, -47 mm lower, 70% X-brace, 20 deg fold!)
YOKE_REAR_X_MM     = -74.0;
YOKE_FRONT_X_MM    = 66.0;
YOKE_PIVOT_Z_MM    = 102.0;
YOKE_REAR_Y_MM     = 66.0;
YOKE_FRONT_Y_MM    = 78.0;
MAST_TOP_Y_MM      = 60.0;
MAST_HEIGHT_MM     = 222.0;
CAMERA_PITCH_DOWN_DEG = 12.0;  // Tilts docked horizontal phone 12° down -> lens (91.7, 54.0, 289.1) mm, sky 29.8%!
LOCK_STAY_LEN_MM   = 104.54;   // Exact stay length locking phone adapter at +12.0° downward pitch (still folds to -90°!)
TRUSS_FOLD_DEG     = 20.0;
SPINE_LX_MM        = -47.5;   // Exposed Ø6.0 mm carbon spine rod axis (11.2 mm clear of brackets!)
SLED_GUIDE_LEN_MM  = 56.0;    // 56 mm anti-bind dorsal carriage (2*0.30*47.5/56 = 0.509 < 0.65!)
L_REAR_STRUT       = sqrt(pow(YOKE_FRONT_X_MM - YOKE_REAR_X_MM, 2) + pow(MAST_HEIGHT_MM - YOKE_PIVOT_Z_MM, 2));
TH_REAR_OPEN       = atan2(MAST_HEIGHT_MM - YOKE_PIVOT_Z_MM, YOKE_FRONT_X_MM - YOKE_REAR_X_MM);
L_FRONT_STRUT      = MAST_HEIGHT_MM - YOKE_PIVOT_Z_MM;

PART         = "assembly_open";
TILT_ANGLE   = -8.0;
FOLD_T       = 0.0;
SHOW_BALLS   = true;
SHOW_SHIELD  = true;
BALL_MODE    = "pickup";

module chamfered_box(sz, r = 10, c = 2.5) {
  hull() {
    translate([r, r, 0])
      linear_extrude(height = 0.01) offset(r = max(1, r - c)) square([sz[0] - 2*r, sz[1] - 2*r]);
    translate([r, r, c])
      linear_extrude(height = sz[2] - 2*c) offset(r = r) square([sz[0] - 2*r, sz[1] - 2*r]);
    translate([r, r, sz[2]])
      linear_extrude(height = 0.01) offset(r = max(1, r - c)) square([sz[0] - 2*r, sz[1] - 2*r]);
  }
}

module rbox(sz, r = 8) {
  hull() {
    for (x = [r, sz[0] - r])
      for (y = [r, sz[1] - r])
        translate([x, y, 0]) cylinder(h = sz[2], r = r, $fn = 20);
  }
}

// --- 1. Hardware-Store 18x M8 Hex-Nut Pinch Wheel (93.6 g steel/wheel, I=7.00e-5 kg*m^2!) ---
module spoked_wheel_tpu() {
  difference() {
    cylinder(h = 26, d = PINCH_WHEEL_DIA_MM);
    intersection() {
      translate([0, 0, -1]) cylinder(h = 28, d = 8.1, $fn = 24);
      translate([-4.5, -4.5, -1]) cube([7.5, 9.0, 28]);
    }
    // 6 symmetric hex pockets @ R=20.5 mm (13.25 mm AF, 20.5 mm deep -> fits BOTH 3x DIN 934 & ISO 4032 M8 nuts flush!)
    for (i = [0 : 5]) rotate([0, 0, i * 60]) {
      translate([20.5, 0, 5.5]) cylinder(h = 21.5, d = 15.3, $fn = 6);
    }
    // 3x M3 keeper bores at solid hub R=10.5 mm (strictly inside R=12.9 inner corner of M8 hex pockets!)
    for (i = [0 : 2]) rotate([0, 0, i * 120 + 30]) {
      translate([10.5, 0, 17.5]) cylinder(h = 10, d = 4.0, $fn = 16);
    }
  }
}

module sleeve_keeper_ring() {
  // Captive 3.0 mm clamp ring covering all 6 M8 nut pockets (OD56/ID16.5) w/ 3x M3 bolts @ R=10.5 mm!
  difference() {
    cylinder(h = 3.0, d = 56.0);
    translate([0, 0, -1]) cylinder(h = 5.0, d = 16.5);
    for (i = [0 : 2]) rotate([0, 0, i * 120 + 30]) {
      translate([10.5, 0, -1]) cylinder(h = 5.0, d = 3.2, $fn = 16);
    }
  }
}

// --- 2. Direct-Drive Transverse Wheel (Ø4.1 mm D-flat native JGA25-370 shaft, ZERO bevels!) ---
module drive_wheel_print() {
  difference() {
    cylinder(h = DRIVE_WHEEL_W_MM, d = DRIVE_WHEEL_DIA_MM);
    intersection() {
      translate([0, 0, -1]) cylinder(h = DRIVE_WHEEL_W_MM + 2, d = 4.2, $fn = 20);
      translate([-2.5, -2.5, -1]) cube([4.0, 5.0, DRIVE_WHEEL_W_MM + 2]);
    }
    for (i = [0 : 5]) rotate([0, 0, i * 60 + 30]) {
      translate([20.5, 0, -1]) cylinder(h = DRIVE_WHEEL_W_MM + 2, d = 9.0, $fn = 6);
    }
  }
}

// --- 3. Barrel Halves (Motorized GT2 Sled Bracket, Rear Idler Fork @ Y=-10, Hollow KW11 Pocket) ---
module barrel_half_rev6(len_mm = BARREL_HALF_LEN_MM, is_front = false) {
  difference() {
    union() {
      cylinder(h = len_mm, d = BARREL_OD_MM);
      if (!is_front) {
        hull() {
          translate([SPINE_LX_MM, 0, 0]) cylinder(h = 10.0, d = 13.0);
          translate([-BARREL_OD_MM / 2 + 2.0, 0, 0]) cylinder(h = 10.0, d = 10.0);
        }
      } else {
        hull() {
          translate([SPINE_LX_MM, 0, len_mm - 12.0]) cylinder(h = 12.0, d = 13.0);
          translate([-BARREL_OD_MM / 2 + 2.0, 0, len_mm - 12.0]) cylinder(h = 12.0, d = 10.0);
        }
      }
      translate([-BARREL_OD_MM / 2 - 2.0, -5.5, 0]) cube([6.0, 11.0, len_mm]);
      for (ang = [55, 125, -55, -125]) {
        rotate([0, 0, ang]) {
          z_ear = is_front ? 0 : len_mm - 14;
          hull() {
            translate([42.5, 0, z_ear]) cylinder(h = 14, d = 10.5, $fn = 20);
            translate([37.5, 0, is_front ? 0 : len_mm - 20]) cylinder(h = 14, d = 8.0, $fn = 16);
          }
        }
      }
      if (!is_front) {
        cylinder(h = 5.0, d = BARREL_OD_MM);
        // Rear 20T GT2 idler fork offset to Y=-10.0 (straddles Y=-15.5..-4.5 -> clears Ø6 spine!)
        for (y_ear = [-15.5, -4.5]) {
          hull() {
            translate([SPINE_LX_MM - 1.0, y_ear, SLED_IDLER_U_MM]) rotate([90, 0, 0]) cylinder(h = 3.5, d = 10.0, center = true);
            translate([-BARREL_OD_MM / 2 + 2.0, y_ear, 5.0]) cube([8.0, 3.5, 10.0], center = true);
          }
        }
        // Grounded KW11 home limit-switch cradle @ u=18, Y=-8.0 (9.6 mm wide -> 1.7 mm side walls!)
        hull() {
          translate([-BARREL_OD_MM / 2 - 3.5, -8.0, SLED_HOME_SW_U_MM]) cube([9.0, 9.6, 16.0], center = true);
          translate([-BARREL_OD_MM / 2 + 1.0, -8.0, 5.0]) cube([8.0, 9.6, 10.0], center = true);
        }
        for (sy = [-1, 1]) {
          translate([0, sy * (BARREL_OD_MM / 2 - 1.5), PIVOT_U_MM])
            rotate([sy * -90, 0, 0]) cylinder(h = 9.5, d = 16.0);
        }
        hull() {
          translate([LEVER_LX_MM, SERVO_Y_PLANE, LEVER_U_MM])
            rotate([90, 0, 0]) cylinder(h = 6.0, d = 12.0, center = true);
          translate([26.0, SERVO_Y_PLANE, 22.0]) cube([10.0, 6.0, 14.0], center = true);
        }
      } else {
        // Transverse JGA25-370 faceplate on -Y side @ Y=-20..-14 (motor body Y=-70..-20 -> native 12 mm shaft drives Y=-10 pulley!)
        hull() {
          translate([SPINE_LX_MM - 1.0, SLED_MOTOR_Y_FACE + 3.0, SLED_PULLEY_U_MM - BARREL_HALF_LEN_MM])
            rotate([90, 0, 0]) cylinder(h = 6.0, d = 30.0, center = true);
          translate([-30.0, SLED_MOTOR_Y_FACE + 3.0, SLED_PULLEY_U_MM - BARREL_HALF_LEN_MM])
            cube([14.0, 6.0, 26.0], center = true);
        }
        // Solidly welded tail cradle ring @ Y=-48 (bridges onto Y=-24..-39 barrel cheek!)
        hull() {
          translate([SPINE_LX_MM - 1.0, -48.0, SLED_PULLEY_U_MM - BARREL_HALF_LEN_MM])
            rotate([90, 0, 0]) cylinder(h = 5.0, d = 29.0, center = true);
          translate([-20.0, -32.0, SLED_PULLEY_U_MM - BARREL_HALF_LEN_MM])
            cube([14.0, 5.0, 22.0], center = true);
        }
        // 45 deg-gusseted tie spine joining faceplate (Y=-17) & tail ring (Y=-48)
        hull() {
          translate([SPINE_LX_MM - 1.0, -32.5, SLED_PULLEY_U_MM - BARREL_HALF_LEN_MM - 13.5])
            cube([12.0, 34.0, 5.0], center = true);
          translate([-33.0, -32.5, SLED_PULLEY_U_MM - BARREL_HALF_LEN_MM - 10.0])
            cube([4.0, 34.0, 4.0], center = true);
        }
      }
    }
    translate([0, 0, is_front ? -1 : 5.0]) cylinder(h = len_mm + 3, d = BARREL_ID_MM);
    translate([SPINE_LX_MM, 0, -1]) cylinder(h = len_mm + 2, d = 6.2, $fn = 20);
    translate([-BARREL_OD_MM / 2 - 3.0, -2.6, is_front ? -1 : 9.8]) cube([16.0, 5.2, is_front ? len_mm - 10.8 : len_mm - 8.8], center = false);
    for (ang = [55, 125, -55, -125]) rotate([0, 0, ang]) {
      if (!is_front) {
        translate([42.5, 0, len_mm - 9]) cylinder(h = 10, d = 4.0, $fn = 16);
      } else {
        translate([42.5, 0, -1]) cylinder(h = 16, d = 3.2, $fn = 16);
        translate([42.5, 0, 6.0]) cylinder(h = 10, d = 6.4, $fn = 20);
      }
    }
    if (!is_front) {
      // Rear 20T idler Ø4.2 mm axle bore (centered on Y=-10.0 fork!)
      translate([SPINE_LX_MM - 1.0, SLED_BELT_Y_MM, SLED_IDLER_U_MM]) rotate([90, 0, 0]) cylinder(h = 18.0, d = 4.2, $fn = 16, center = true);
      // Hollow KW11 switch pocket (13.0 x 6.2 x 7.0 mm) + 2x M2 mount bores!
      translate([-BARREL_OD_MM / 2 - 5.0, -8.0, SLED_HOME_SW_U_MM]) cube([7.0, 6.2, 13.0], center = true);
      for (sz_sw = [-3.2, 3.2]) {
        translate([-BARREL_OD_MM / 2 - 3.5, -8.0, SLED_HOME_SW_U_MM + sz_sw]) rotate([90, 0, 0]) cylinder(h = 12.0, d = 2.2, $fn = 12, center = true);
      }
      translate([0, BARREL_OD_MM / 2 + 1, PIVOT_U_MM])
        rotate([90, 0, 0]) cylinder(h = 18, d = 10.0, $fn = 20, center = true);
      translate([LEVER_LX_MM, SERVO_Y_PLANE, LEVER_U_MM])
        rotate([90, 0, 0]) cylinder(h = 12, d = 3.2, $fn = 16, center = true);
    }
    for (row = [0 : 5]) {
      z_base = 22 + row * 21;
      if (z_base < len_mm - 20) {
        for (k = [-3 : 3]) {
          ang = k * 30 + ((row % 2) * 15);
          trun_z = (!is_front && abs(z_base - PIVOT_U_MM) < 22 && abs(ang) > 55);
          if (abs(ang) >= 26 && abs(ang) <= 95 && !trun_z) {
            rotate([0, 0, ang])
              translate([-BARREL_OD_MM / 2, 0, z_base])
                rotate([0, 90, 0]) cylinder(h = 20, d = 13.0, $fn = 6, center = true);
          }
        }
      }
    }
    if (is_front) {
      // JGA25-370 faceplate pilot (eccentric Ø8.8 mm @ Y=-20..-14) + 2x M3 + FULL OPEN Ø25.4 tail bore (Y=-62..-34!)
      translate([SPINE_LX_MM - 1.0, SLED_MOTOR_Y_FACE + 3.0, SLED_PULLEY_U_MM - BARREL_HALF_LEN_MM])
        rotate([90, 0, 0]) cylinder(h = 12.0, d = 8.8, $fn = 20, center = true);
      for (sz_m = [-8.5, 8.5]) {
        translate([SPINE_LX_MM - 1.0, SLED_MOTOR_Y_FACE + 3.0, SLED_PULLEY_U_MM - BARREL_HALF_LEN_MM + sz_m])
          rotate([90, 0, 0]) cylinder(h = 12.0, d = 3.2, $fn = 16, center = true);
      }
      translate([SPINE_LX_MM - 1.0, -48.0, SLED_PULLEY_U_MM - BARREL_HALF_LEN_MM])
        rotate([90, 0, 0]) cylinder(h = 28.0, d = 25.4, $fn = 28, center = true);
      translate([BARREL_OD_MM / 2 - 10, 0, len_mm - 16]) cube([34, 44, 36], center = true);
      // Wide-open front roller windows reaching past the barrel rim (u=250..294) so Ø60 flywheels POP 10 mm proud!
      for (sy = [-1, 1]) {
        translate([0, sy * (BARREL_OD_MM / 2), PINCH_U_MM - BARREL_HALF_LEN_MM + 4.0])
          cube([34, 22, 54], center = true);
      }
      for (u_ir = [248.0, 290.0]) {
        translate([0, 0, u_ir - BARREL_HALF_LEN_MM])
          rotate([90, 0, 0]) cylinder(h = BARREL_OD_MM + 6, d = 5.2, $fn = 16, center = true);
      }
    }
  }
}

// --- 4. Jam-Proof Guided Pusher Sled (56 mm Dorsal Carriage + Side GT2 Clamp @ Y=-10.0!) ---
module pusher_sled() {
  difference() {
    union() {
      difference() {
        cylinder(h = 18, d = 70);
        translate([0, 0, 42.5]) sphere(d = 69);
      }
      translate([-44.5, -1.9, 0]) cube([14.5, 3.8, SLED_GUIDE_LEN_MM]);
      translate([SPINE_LX_MM, 0, 0]) cylinder(h = SLED_GUIDE_LEN_MM, d = 11.0, $fn = 24);
      // Side clamp tab reaching Y=-10.0 (lower GT2 belt strand lx=-42.14, ZERO overlap w/ Ø11 carriage!)
      translate([-44.5, SLED_BELT_Y_MM - 2.5, SLED_GUIDE_LEN_MM - 10.0]) cube([6.0, 12.5, 10.0]);
    }
    translate([SPINE_LX_MM, 0, -1.0]) cylinder(h = SLED_GUIDE_LEN_MM + 2.0, d = 6.3, $fn = 24);
    for (uz_c = [SLED_GUIDE_LEN_MM - 7.0, SLED_GUIDE_LEN_MM - 3.0]) {
      translate([-41.5, SLED_BELT_Y_MM, uz_c]) rotate([90, 0, 0]) cylinder(h = 8.0, d = 2.4, $fn = 12, center = true);
    }
  }
}

// --- 6. Parallel-Axis GT2 Cowled Pinch Head (Proud Rollers + Slim Outer Net-Bumper Skis @ u=306!) ---
module intake_cowl_lower_side(side = 1) {
  y_w = Y_WHEEL_MM;
  difference() {
    intersection() {
      union() {
        // Half-collar clamp ring gripping barrel_front Ø78 mm OD cleanly up to u=294 nose
        intersection() {
          translate([0, 0, 248]) cylinder(h = 46, d = BARREL_OD_MM + 8.0);
          translate([0, side > 0 ? 0 : -50, 247]) cube([50, 50, 48]);
        }
        // Lower 9.0 mm 608 plate (lx = +15.5..+24.5 -> 31 mm wheel gap!)
        hull() {
          translate([20.0, side * 37.5, 256]) cube([9, 8, 36], center = true);
          translate([20.0, side * y_w, PINCH_U_MM]) rotate([0, 90, 0]) cylinder(h = 9, d = 28, center = true);
          translate([20.0, side * 86.0, PINCH_U_MM + 4.5]) cube([9, 8, 55], center = true);
        }
        // Slim outer net-bumper wall rising up to split plane lx=-15.5, extending to u=306 (+2 mm proud of outer roller rim!)
        translate([4.5, side * 87.0, PINCH_U_MM + 4.5]) cube([40.0, 9.6, 55], center = true);
        // Lower wing clevis ear straddling blade at lx=+16..+20 (Y=±118 -> +1.25 mm clear outside drive wheel!)
        hull() {
          translate([18.5, side * 88.0, WING_U_REAR]) cube([4.0, 8.0, 10.0], center = true);
          translate([18.5, side * WING_Y_REAR, WING_U_REAR]) rotate([0, 90, 0]) cylinder(h = 4.0, d = 9.0, center = true);
        }
      }
      // Strictly clipped to lx >= -15.5 AND lx <= +24.5 (flat bed face!)
      translate([COWL_SPLIT_LX, -125, 180]) cube([40.0, 250, 140]);
    }
    translate([0, 0, 246]) cylinder(h = 52, d = BARREL_OD_MM + 0.3);
    translate([0, side * y_w, PINCH_U_MM]) rotate([0, 90, 0]) cylinder(h = 31.0, d = 64.0, center = true);
    translate([0, 0, 290]) rotate([90, 0, 0]) cylinder(h = 110, d = 6.0, $fn = 16, center = true);
    translate([20.0, side * y_w, PINCH_U_MM]) rotate([0, 90, 0]) cylinder(h = 14, d = 8.4, center = true);
    translate([19.1, side * y_w, PINCH_U_MM]) rotate([0, 90, 0]) cylinder(h = 7.4, d = 22.2, center = true);
    for (uz = [254, 296]) translate([-11.0, side * 87.0, uz]) rotate([0, 90, 0]) cylinder(h = 9.5, d = 4.0, $fn = 16, center = true);
    translate([18.5, side * WING_Y_REAR, WING_U_REAR]) rotate([0, 90, 0]) cylinder(h = 10, d = 3.2, $fn = 16, center = true);
  }
}

module intake_cowl_upper_side(side = 1) {
  // Flat upper bearing & parallel-axis RS-390 deck (132 mm GT2 belt runs ABOVE deck at lx=-25..-31!)
  y_w = Y_WHEEL_MM;
  difference() {
    intersection() {
      union() {
        intersection() {
          translate([0, 0, 248]) cylinder(h = 46, d = BARREL_OD_MM + 8.0);
          translate([-50, side > 0 ? 0 : -50, 247]) cube([50, 50, 48]);
        }
        hull() {
          translate([-20.0, side * 37.5, 256]) cube([9, 8, 36], center = true);
          translate([-20.0, side * y_w, PINCH_U_MM]) rotate([0, 90, 0]) cylinder(h = 9, d = 28, center = true);
          translate([-20.0, side * y_w, RS390_U_MM]) rotate([0, 90, 0]) cylinder(h = 9, d = 33, center = true);
          translate([-20.0, side * 86.0, PINCH_U_MM + 4.5]) cube([9, 8, 55], center = true);
        }
        translate([-20.0, side * 87.0, PINCH_U_MM + 4.5]) cube([9.0, 9.6, 55], center = true);
        // Upper wing clevis ear strictly OUTSIDE blade at lx=-20..-16 (ZERO blade clash, Y=±118!)
        hull() {
          translate([-18.5, side * 88.0, WING_U_REAR]) cube([4.0, 8.0, 10.0], center = true);
          translate([-18.5, side * WING_Y_REAR, WING_U_REAR]) rotate([0, 90, 0]) cylinder(h = 4.0, d = 9.0, center = true);
        }
      }
      // Strictly clipped to lx <= -15.5 AND lx >= -24.5 (flat bed face!)
      translate([-24.5, -125, 180]) cube([9.0, 250, 140]);
    }
    translate([0, 0, 246]) cylinder(h = 52, d = BARREL_OD_MM + 0.3);
    translate([-42, 0, 274]) cube([24, 18, 60], center = true);
    translate([0, 0, 290]) rotate([90, 0, 0]) cylinder(h = 110, d = 6.0, $fn = 16, center = true);
    translate([-20.0, side * y_w, PINCH_U_MM]) rotate([0, 90, 0]) cylinder(h = 14, d = 8.4, center = true);
    translate([-19.1, side * y_w, PINCH_U_MM]) rotate([0, 90, 0]) cylinder(h = 7.4, d = 22.2, center = true);
    translate([-20.0, side * RS390_Y_MM, RS390_U_MM]) rotate([0, 90, 0]) cylinder(h = 14, d = 10.4, center = true);
    // Bottom-face 5 mm recessed motor-can seat (-20.5..-15.5, 4.0 mm flange @ -24.5..-20.5 -> shaft reaches -32.5 into GT2 pulley!)
    translate([-15.5, side * RS390_Y_MM, RS390_U_MM]) rotate([0, 90, 0]) cylinder(h = 10.0, d = 28.4, center = true);
    for (su = [-8.0, 8.0]) {
      translate([-20.0, side * RS390_Y_MM, RS390_U_MM + su]) rotate([0, 90, 0]) cylinder(h = 14, d = 2.8, $fn = 16, center = true);
    }
    translate([-20.0, side * (y_w - 15), PINCH_U_MM]) cube([14, 6, 8], center = true);
    for (uz = [254, 296]) translate([-20.0, side * 87.0, uz]) rotate([0, 90, 0]) cylinder(h = 16, d = 3.2, $fn = 16, center = true);
    translate([-18.5, side * WING_Y_REAR, WING_U_REAR]) rotate([0, 90, 0]) cylinder(h = 10, d = 3.2, $fn = 16, center = true);
  }
}

// --- 7. Slim Single-Shell Upper TPU Brow Arch (Leaves Both Spinning Rubber Rollers 100% Exposed & Proud!) ---
module funnel_lip_tpu() {
  union() {
    difference() {
      hull() {
        cylinder(h = 5, d = BARREL_OD_MM + 6.0);
        translate([0, 0, FUNNEL_DEPTH_MM - 2])
          scale([1.02, FUNNEL_WIDTH_MM / (BARREL_OD_MM + 6.0), 1.0])
            cylinder(h = 2, d = BARREL_OD_MM + 6.0);
      }
      translate([0, 0, -1]) cylinder(h = 6.1, d = BARREL_OD_MM + 0.4);
      translate([0, 0, 5.0]) cylinder(h = 2.5, d1 = BARREL_OD_MM + 0.4, d2 = BARREL_ID_MM);
      translate([0, 0, 7.4]) hull() {
        cylinder(h = 1.0, d = BARREL_ID_MM);
        translate([0, 0, FUNNEL_DEPTH_MM - 5.9])
          scale([1.02, (FUNNEL_WIDTH_MM - 8) / BARREL_ID_MM, 1.0]) cylinder(h = 2, d = BARREL_ID_MM);
      }
      // Trim below lx = -16.5 mm so the entire front mouth & both spinning Ø60 rollers sit 100% wide open & proud!
      translate([30.0, 0, FUNNEL_DEPTH_MM / 2]) cube([93.0, 150.0, FUNNEL_DEPTH_MM + 6], center = true);
    }
    for (sy = [-1, 1]) {
      hull() {
        translate([-22.0, sy * 44.0, 7.0]) cube([8, 8, 8], center = true);
        translate([-22.0, sy * WING_Y_LATCH, 7.0]) cylinder(h = 8, d = 6.0, center = true);
      }
      translate([-22.0, sy * WING_Y_LATCH, 7.0]) cylinder(h = 10, d = 6.0, center = true);
    }
  }
}

module wing_link_blade(len_mm, h_mm = WING_H_MM) {
  linear_extrude(height = h_mm) {
    hull() { circle(d = 6.5); translate([len_mm, 0]) circle(d = 6.5); }
  }
}

module wing_assembly_2link(side = 1, fold = 0.0) {
  f2 = min(1.0, fold / 0.35);
  f1 = max(0.0, (fold - 0.25) / 0.75);
  ang1 = side * (WING_ANG1_OPEN + (180.0 - WING_ANG1_OPEN) * f1);
  rel2_open = (WING_ANG2_OPEN - WING_ANG1_OPEN) + 180.0;
  // Folded tip opens 5.5 deg -> 8.4 mm separation > 6.5 mm blade thickness (ZERO self-overlap!)
  rel2 = 180.0 + side * (rel2_open + (5.5 - rel2_open) * f2);
  translate([WING_LX_MM + WING_H_MM / 2, side * WING_Y_REAR, WING_U_REAR])
    rotate([0, -90, 0]) rotate([0, 0, ang1]) {
      wing_link_blade(WING_L1, WING_H_MM);
      translate([WING_L1, 0, 0]) rotate([0, 0, rel2]) wing_link_blade(WING_L2, WING_H_MM);
    }
}

// --- 8. Rev 7 Grit-Sealed Base Pod (240 x 192 mm, Direct-Drive Transverse JGA25-370, Molded Ø16 Ball Caster!) ---
module base_pod_rev6() {
  pod_len = POD_X_MAX_MM - POD_X_MIN_MM; // 240.0 mm
  difference() {
    union() {
      difference() {
        translate([POD_X_MIN_MM, -CHEEK_OUTER_Y_MM, 0])
          chamfered_box([pod_len, 2 * CHEEK_OUTER_Y_MM, POD_HEIGHT_MM], r = 10, c = 2.5);
        translate([REAR_WALL_X_MM + 2.5, -CHEEK_INNER_Y_MM, -1])
          cube([208, 2 * CHEEK_INNER_Y_MM, POD_HEIGHT_MM + 4]);
        for (sy = [-1, 1]) {
          translate([REAR_WALL_X_MM + 2.5, sy > 0 ? CHEEK_CAV_IN_Y : -CHEEK_CAV_OUT_Y, 4.0])
            cube([201.5, CHEEK_CAV_OUT_Y - CHEEK_CAV_IN_Y, POD_HEIGHT_MM]);
          translate([-35.0, sy > 0 ? 41.0 : -52.0, 70.5]) cube([38.0, 11.0, 13.0]);
          translate([PIVOT_X_MM, sy * (CHEEK_INNER_Y_MM + 1.25), 70.5])
            rotate([90, 0, 0]) cylinder(h = 6, d = 16.4, center = true);
          translate([-87.5, sy * 68, 16]) rotate([0, 90, 0]) cylinder(h = 10, d = 16, $fn = 6, center = true);
        }
        translate([REAR_BAY_X_MIN_MM, -90.0, 7.0])
          cube([REAR_WALL_X_MM - REAR_BAY_X_MIN_MM, 180.0, POD_HEIGHT_MM]);
        translate([-88.5, SERVO_Y_PLANE, 46.0]) cube([8, 12, 48], center = true);
        // Restored sealed steel CY-16A ball-transfer pocket (Ø24.4 x 4.0 mm, 38 mm M3 thru-bolts — zero grit drag!)
        translate([REAR_CASTER_X_MM, 0, -1]) cylinder(h = 5.0, d = 24.4);
        for (sy = [-1, 1]) translate([REAR_CASTER_X_MM, sy * 19.0, -1]) cylinder(h = 10.0, d = 3.4, $fn = 16);
        for (iz = [58 : 6 : 74]) {
          translate([-124.0, -28, iz]) rotate([0, -35, 0]) cube([12, 56, 2.5]);
        }
        translate([-2, CHEEK_OUTER_Y_MM - 1, 56]) cube([14, 10, 10], center = true);
        translate([-2, CHEEK_OUTER_Y_MM - 1, 38]) cube([16, 10, 8], center = true);
      }
      // Transverse direct-drive JGA25-370 tail-support rings @ |Y|=55 mm (motor spans |Y|=44..94 mm, ZERO bevels!)
      for (sy = [-1, 1]) {
        difference() {
          hull() {
            translate([DRIVE_AXLE_X_MM, sy * 55.0, 20.5]) rotate([90, 0, 0]) cylinder(h = 6.0, d = 31.0, center = true);
            translate([DRIVE_AXLE_X_MM, sy * 55.0, 5.0])  cube([28.0, 6.0, 2.0], center = true);
          }
          translate([DRIVE_AXLE_X_MM, sy * 55.0, 20.5]) rotate([90, 0, 0]) cylinder(h = 10.0, d = 25.4, center = true);
        }
        // Stepped trunnion_cap M3 heat-set shoulders @ Z_loc=70.5 mm
        for (tx = [-29.0, -3.0]) {
          hull() {
            translate([tx, sy * 46.5, 62.5]) cylinder(h = 8.0, d = 9.6, $fn = 20);
            translate([tx, sy * 44.5, 56.0]) cylinder(h = 2.0, d = 4.0, $fn = 12);
          }
        }
        // 6x Ø9.6 mm M3 heat-set lid bosses
        hull() {
          translate([-115.5, sy > 0 ? 84.0 : -56.0, 72]) cylinder(h = 10, d = 9.6, $fn = 20);
          translate([-118.5, sy > 0 ? 84.0 : -56.0, 62]) cylinder(h = 4, d = 4.0, $fn = 12);
        }
        for (mx = [18, 111]) {
          hull() {
            translate([mx, sy * 88.5, 72]) cylinder(h = 10, d = 9.6, $fn = 20);
            translate([mx, sy * 92.0, 62]) cylinder(h = 4, d = 4.0, $fn = 12);
          }
        }
        // Tapered mast yoke bases grounded solidly to rear bulkhead & outer cheek walls
        hull() {
          translate([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, 80.0]) cube([14, 14, 4], center = true);
          translate([-85.0, sy * YOKE_REAR_Y_MM, 72.0]) cube([6, 14, 2], center = true);
        }
        hull() {
          translate([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, 80.0]) cube([14, 14, 4], center = true);
          translate([YOKE_REAR_X_MM, sy * 93.5, 76.0]) cube([14, 4, 4], center = true);
        }
        hull() {
          translate([YOKE_FRONT_X_MM, sy * YOKE_FRONT_Y_MM, 80.0]) cube([14, 12, 4], center = true);
          translate([YOKE_FRONT_X_MM, sy * 93.5, 74.0]) cube([14, 4, 4], center = true);
        }
        translate([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, 89.0]) cube([14, 14, 22], center = true);
        translate([YOKE_FRONT_X_MM, sy * YOKE_FRONT_Y_MM, 89.0]) cube([14, 12, 22], center = true);
      }
      // DS3218 Y-facing mounting-tab flange bosses (exact same 49.5 mm pitch as DS3235!)
      for (sz_h = [27.25, 76.75]) {
        hull() {
          translate([-107.0, 35.5, sz_h]) cube([24.0, 9.0, 9.0], center = true);
          translate([-117.5, 35.5, sz_h - 6.0]) cube([3.0, 9.0, 3.0], center = true);
        }
      }
    }
    for (sy = [-1, 1]) {
      // Transverse direct-drive JGA25-370 faceplate pilot (Ø8.5 mm) + 2x M3 (17 mm pitch) on outer cheek wall!
      translate([DRIVE_AXLE_X_MM, sy * 94.5, 20.5]) rotate([90, 0, 0]) cylinder(h = 10.0, d = 8.5, center = true);
      for (sz_m = [-8.5, 8.5]) {
        translate([DRIVE_AXLE_X_MM, sy * 94.5, 20.5 + sz_m]) rotate([90, 0, 0]) cylinder(h = 10.0, d = 3.2, $fn = 16, center = true);
      }
      translate([-115.5, sy > 0 ? 84.0 : -56.0, 73.5]) cylinder(h = 10, d = 4.0, $fn = 16);
      for (mx = [18, 111]) translate([mx, sy * 88.5, 73.5]) cylinder(h = 10, d = 4.0, $fn = 16);
      for (tx = [-29.0, -3.0]) translate([tx, sy * 46.5, 62.0]) cylinder(h = 10, d = 4.0, $fn = 16);
      translate([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, 90.0]) rotate([90, 0, 0]) cylinder(h = 20, d = 4.2, $fn = 16, center = true);
      translate([YOKE_FRONT_X_MM, sy * YOKE_FRONT_Y_MM, 90.0]) rotate([90, 0, 0]) cylinder(h = 20, d = 4.2, $fn = 16, center = true);
    }
    for (sz_h = [27.25, 76.75]) {
      translate([-101.0, 35.5, sz_h]) rotate([90, 0, 0]) cylinder(h = 12, d = 3.2, $fn = 16, center = true);
    }
  }
}

// --- 8b. Printed Snap-In X-Brace & Lock-Stay Struts (Deletes Ø4.5 & Ø5 Carbon Rods -> ONE Ø6 Fiberglass Rod!) ---
module printed_brace_strut(len_mm, w_mm = 7.5, h_mm = 4.5, hole_d = 4.2) {
  difference() {
    linear_extrude(height = h_mm) {
      hull() { circle(d = w_mm + 2.5); translate([len_mm, 0]) circle(d = w_mm + 2.5); }
    }
    translate([0, 0, -1]) cylinder(h = h_mm + 2, d = hole_d, $fn = 16);
    translate([len_mm, 0, -1]) cylinder(h = h_mm + 2, d = hole_d, $fn = 16);
  }
}

module trunnion_cap_geom() {
  difference() {
    translate([-18, -5, 0]) cube([36, 10, 11]);
    translate([0, 0, 11.0]) rotate([90, 0, 0]) cylinder(h = 14, d = 16.4, $fn = 24, center = true);
    for (tx = [-13.0, 13.0]) translate([tx, 0, -1]) cylinder(h = 14, d = 3.2, $fn = 16);
  }
}

module trunnion_cap_printable() {
  translate([0, 0, 5.0]) rotate([90, 0, 0]) trunnion_cap_geom();
}

module pod_lid_u_printable() {
  pod_len = POD_X_MAX_MM - POD_X_MIN_MM;
  difference() {
    translate([POD_X_MIN_MM, -CHEEK_OUTER_Y_MM, 0]) rbox([pod_len, 2 * CHEEK_OUTER_Y_MM, POD_LID_THICK_MM], r = 10);
    translate([REAR_WALL_X_MM + 2.5, -CHEEK_INNER_Y_MM, -1]) cube([208, 2 * CHEEK_INNER_Y_MM, POD_LID_THICK_MM + 2]);
    for (sy = [-1, 1]) {
      translate([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, 1.5]) cube([16, 16, 6], center = true);
      translate([YOKE_FRONT_X_MM, sy * YOKE_FRONT_Y_MM, 1.5]) cube([16, 14, 6], center = true);
      translate([PIVOT_X_MM, sy * 46.5, 1.5]) cube([38, 12, 6], center = true);
      translate([-115.5, sy > 0 ? 84.0 : -56.0, -1]) cylinder(h = 6, d = 3.2, $fn = 16);
      for (mx = [18, 111]) translate([mx, sy * 88.5, -1]) cylinder(h = 6, d = 3.2, $fn = 16);
    }
    // Rev 7.1 Court-Feedback Cutouts (100% flat-on-bed, zero supports, clear of servo/bosses/folded barrel!):
    // 1. 12 mm waterproof PAUSE / CLEAR JAM chassis push-button (GPIO 36 / VP) @ rear-left top deck (-103.5, -74.0)
    translate([-103.5, -74.0, -1]) cylinder(h = 6, d = 12.4, $fn = 32);
    // 2. 5V 85 dB active piezo buzzer (GPIO 15, Ø12 x 9.5 mm) upward acoustic grille + 2x zip-tie/flange holes @ (-103.5, -30.0)
    translate([-103.5, -30.0, -1]) cylinder(h = 6, d = 4.0, $fn = 20);
    for (ang = [0 : 60 : 300]) {
      translate([-103.5 + 4.5 * cos(ang), -30.0 + 4.5 * sin(ang), -1]) cylinder(h = 6, d = 2.2, $fn = 16);
    }
    for (dy_b = [-8.5, 8.5]) {
      translate([-103.5, -30.0 + dy_b, -1]) cylinder(h = 6, d = 2.6, $fn = 16);
    }
  }
}

// --- 9. Shared Older-Brother Rev Z14d Open-Skeleton Phone Holder + Dead-Center 5010 Fan (Rev 6.6!) ---
// 100% open air all 4 sides of the 5.0 mm SoC air gap, 1-second +Y living-flex snap-latch, zero screws to swap phone!
module rounded_box(sx, sy, sz, r = 3) {
  rr = min(r, sx / 2 - 0.1, sy / 2 - 0.1);
  hull() {
    for (x = [-sx / 2 + rr, sx / 2 - rr])
      for (y = [-sy / 2 + rr, sy / 2 - rr])
        translate([x, y, 0]) cylinder(h = sz, r = rr, center = true, $fn = 20);
  }
}

module phone_z14_mast_adapter() {
  // Flat-on-bed bridge adapter (back face clipped flat @ X=-11.0 -> ~2,700 mm^2 bed contact, 0 supports!)
  intersection() {
    translate([-11.0, -75.0, -20.0]) cube([30.0, 150.0, 95.0]);
    difference() {
      union() {
        for (sy = [-1, 1]) {
          translate([0, sy * 60.0, 0]) rotate([90, 0, 0]) cylinder(h = 10.0, d = 18.0, center = true);
          hull() {
            translate([-8.75, sy * 60.0, 29.0]) cube([4.5, 10.0, 58.0], center = true);
            translate([-3.0,  sy * 60.0,  4.0]) cube([10.0, 10.0, 8.0], center = true);
          }
          translate([-10.5, sy * 60.0, 58.0]) rotate([90, 0, 0]) cylinder(h = 10.0, d = 11.0, center = true);
        }
        translate([-8.75, 0, 18.0]) cube([4.5, 130.0, 12.0], center = true);
      }
      rotate([90, 0, 0]) cylinder(h = 140.0, d = 13.2, center = true);
      for (sy = [-1, 1]) {
        translate([-10.5, sy * 60.0, 58.0]) rotate([90, 0, 0]) cylinder(h = 14.0, d = 4.2, $fn = 16, center = true);
        translate([-8.75, sy * 18.0, 18.0]) rotate([0, 90, 0]) cylinder(h = 10.0, d = 4.0, $fn = 16, center = true);
      }
    }
  }
}

module phone_z14_skeleton_frame() {
  // Exact port of older brother cad/v10_v51_curvestrap.scad lines 820-860 (34 mm living-flex +Y snap-latch!)
  difference() {
    union() {
      translate([2.0, 0, -40.6]) cube([16.8, 159, 2.8], center = true);
      translate([9.3, 0, -38.8]) cube([2.2, 159, 6.4], center = true);
      translate([-5.3, 0, -35.5]) cube([2.4, 159, 13.0], center = true);
      translate([-5.3, 0,  39.8]) cube([2.4, 159, 7.2], center = true);
      translate([-5.3, -75.8, 1.0]) cube([2.4, 7.4, 85.0], center = true);
      translate([-5.3,  75.8, 1.0]) cube([2.4, 7.4, 85.0], center = true);
      translate([2.0, -78.3, -32.0]) cube([16.8, 2.4, 20.0], center = true);
      translate([2.0, -78.3,  33.0]) cube([16.8, 2.4, 20.5], center = true);
      translate([2.0,  78.3, -37.5]) cube([16.8, 2.4, 9.0], center = true);
      // 34 mm living-flex ASA springy snap-latch cantilever along +Y + inward nose + outward thumb-pull ear!
      translate([0.0,  78.6, -18.0]) cube([13.0, 2.2, 34.0], center = true);
      hull() {
        translate([2.0, 77.6, -11.0]) cube([15.0, 2.0, 10.0], center = true);
        translate([4.5, 74.8, -11.0]) cube([10.0, 1.8,  6.0], center = true);
      }
      hull() {
        translate([0.5, 78.6,  0.0]) cube([14.0, 2.2, 7.0], center = true);
        translate([2.5, 84.5,  3.5]) cube([10.0, 2.4, 5.5], center = true);
      }
      translate([-0.5, 78.3,  39.7]) cube([12.0, 2.4, 7.4], center = true);
      translate([2.0, 0, 41.4]) cube([16.8, 36, 4.0], center = true);
      translate([9.3, 0, 39.2]) cube([2.2, 36, 5.4], center = true);
    }
    for (sgn = [-1, 1]) {
      translate([-5.3, sgn * 18, -35]) rotate([0, 90, 0]) cylinder(h = 10, r = 2.2, center = true, $fn = 16);
      translate([-4.5, sgn * 18, -35]) rotate([0, 90, 0]) cylinder(h = 2.2, r = 3.8, center = true, $fn = 16);
    }
  }
}

module phone_z14_sun_brim() {
  // Featherweight 2.0 mm R12 white ASA sun brim (X in [-18.0, +22.5] = 40.5 mm depth -> 0 clip on 0.5x, +8.9 mm clear folded!)
  // + Rev 7.2 court-facing (+X) 5V 3-LED status bar ledge (X<=22.5 -> 187.6 mm folded height, prints flat Z=0!)
  difference() {
    union() {
      translate([2.25, 0, 43.2]) rounded_box(40.5, 162, 2.0, 12);
      // Rear backing wall & side retaining cheeks for 45-48 x 10 mm 5V 3-LED status bar facing +X court (12-15 m visibility)
      translate([16.5, 0, 48.2]) cube([2.4, 52.0, 8.2], center = true);
      for (sy_l = [-1, 1]) {
        translate([19.0, sy_l * 25.0, 48.2]) cube([7.0, 2.2, 8.2], center = true);
      }
    }
    // 2x zip-tie slots securing the 3-LED bar cleanly onto the backing wall + rear-left wire routing notch toward mast leg
    for (dy_z = [-16.0, 16.0]) {
      translate([16.5, dy_z, 48.2]) cube([6.0, 3.4, 3.2], center = true);
    }
    translate([-17.5, -60.0, 43.2]) cube([5.0, 4.5, 6.0], center = true);
  }
}

module phone_z14_fan_ring() {
  // Bare rounded 54x54x9.6 mm skeleton fan ring shifted -6.0 mm in Y (+Y outer edge=21 mm -> +7.8 deg clear of 0.5x UW lens!)
  translate([0, -6.0, 0]) {
    difference() {
      union() {
        translate([17.8, 0, 0]) rotate([0, 90, 0]) rounded_box(54.0, 54.0, 9.6, 7);
        for (dy = [-24.0, 24.0]) for (dz = [-24.0, 24.0])
          translate([10.5, dy, dz]) rotate([0, 90, 0]) cylinder(h = 6.0, r = 2.8, center = true, $fn = 14);
        for (dy = [-21.5, 21.5]) {
          translate([14.5, dy, -33.0]) cube([3.0, 4.5, 16.0], center = true);
          translate([11.8, dy, -40.2]) cube([8.0, 5.0, 2.8], center = true);
          translate([14.5, dy,  34.0]) cube([3.0, 4.5, 16.5], center = true);
          translate([11.8, dy,  42.2]) cube([8.0, 5.0, 2.8], center = true);
        }
      }
      translate([17.3, 0, 0]) cube([8.8, 50.4, 50.4], center = true);
      translate([22.0, 0, 0]) rotate([0, 90, 0]) cylinder(h = 4.0, r = 23.5, center = true, $fn = 32);
    }
    for (dz = [-12, 0, 12])
      translate([21.6, 0, dz]) cube([1.6, 50.4, 1.8], center = true);
  }
}

// --- 10. Lowered 222 mm YZ Mast: 70% Full-Span X-Brace + Arched Portal + 104.54 mm 12-deg Lock-Stays + Rev Z14d! ---
module leg_strut(p1, p2, d = 10) {
  v = p2 - p1; len = norm(v);
  translate(p1) rotate([0, acos(v[2] / len), atan2(v[1], v[0])]) cylinder(h = len, d = d, $fn = 24);
}

module mast_and_phone_rev6(fold = 0.0) {
  fr = max(0.0, min(1.0, (fold - 0.20) / 0.80));
  ff = max(0.0, min(1.0, fold / 0.45));
  th_r = TH_REAR_OPEN + (TRUSS_FOLD_DEG - TH_REAR_OPEN) * fr;
  top_x = YOKE_REAR_X_MM + L_REAR_STRUT * cos(th_r);
  top_z = YOKE_PIVOT_Z_MM + L_REAR_STRUT * sin(th_r);
  th_f = -90.0 + ((th_r - 180.0) - (-90.0)) * ff;
  fx_tip = top_x + L_FRONT_STRUT * cos(th_f);
  fz_tip = top_z + L_FRONT_STRUT * sin(th_f);

  f_lo = 0.30;
  p_lx = YOKE_REAR_X_MM + (f_lo * L_REAR_STRUT) * cos(th_r);
  p_lz = YOKE_PIVOT_Z_MM + (f_lo * L_REAR_STRUT) * sin(th_r);
  p_ly = YOKE_REAR_Y_MM + f_lo * (MAST_TOP_Y_MM - YOKE_REAR_Y_MM);
  l_x = YOKE_REAR_X_MM + (0.70 * L_REAR_STRUT) * cos(th_r);
  l_z = YOKE_PIVOT_Z_MM + (0.70 * L_REAR_STRUT) * sin(th_r);
  l_y = YOKE_REAR_Y_MM + 0.70 * (MAST_TOP_Y_MM - YOKE_REAR_Y_MM);

  // Deployed phone pitch (+12.0 deg down -> folds smoothly to -90.0 deg flat!)
  phone_rot_y = CAMERA_PITCH_DOWN_DEG * (1.0 - fold) - 90.0 * fold;
  stay_top_x = top_x + (-10.5) * cos(phone_rot_y) + 58.0 * sin(phone_rot_y);
  stay_top_z = top_z - (-10.5) * sin(phone_rot_y) + 58.0 * cos(phone_rot_y);

  color([0.12, 0.13, 0.15]) {
    for (sy = [-1, 1]) {
      leg_strut([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, YOKE_PIVOT_Z_MM], [top_x, sy * MAST_TOP_Y_MM, top_z], 10);
      leg_strut([top_x, sy * MAST_TOP_Y_MM, top_z], [fx_tip, sy * YOKE_FRONT_Y_MM, fz_tip], 10);
    }
    leg_strut([p_lx, -p_ly, p_lz], [p_lx, -22, p_lz + 24], 5.0);
    leg_strut([p_lx, -22, p_lz + 24], [p_lx, 22, p_lz + 24], 5.0);
    leg_strut([p_lx, 22, p_lz + 24], [p_lx, p_ly, p_lz], 5.0);
    leg_strut([p_lx, -p_ly, p_lz], [top_x,  MAST_TOP_Y_MM, top_z], 4.5);
    leg_strut([p_lx,  p_ly, p_lz], [top_x, -MAST_TOP_Y_MM, top_z], 4.5);
    // Exact constant-length 104.54 mm rear lock-stays locking phone at +12.0 deg downward pitch!
    if (fold < 0.15) {
      for (sy = [-1, 1]) {
        leg_strut([stay_top_x, sy * 60.0, stay_top_z], [l_x, sy * l_y, l_z], 5.0);
      }
    }
  }
  color([0.14, 0.15, 0.18])
    translate([top_x, 0, top_z]) rotate([90, 0, 0]) cylinder(h = 148, d = 13, center = true);
  color([0.96, 0.42, 0.10]) {
    for (sy = [-1, 1]) translate([l_x, sy * l_y, l_z]) rotate([90, 0, 0]) cylinder(h = 14, d = 8, center = true);
  }

  translate([top_x, 0, top_z]) rotate([0, phone_rot_y, 0]) {
    color([0.22, 0.25, 0.30]) phone_z14_mast_adapter();
    if (fold >= 0.15) {
      color([0.12, 0.13, 0.15]) {
        for (sy = [-1, 1]) leg_strut([-10.5, sy * 60.0, 58.0], [-10.5, sy * 60.0, 58.0 - LOCK_STAY_LEN_MM], 5.0);
      }
    }
    translate([0, 0, 53.0]) {
      color([0.94, 0.95, 0.96]) {
        phone_z14_skeleton_frame();
        if (SHOW_SHIELD) {
          phone_z14_sun_brim();
          phone_z14_fan_ring();
        }
      }
      if (SHOW_SHIELD) {
        // Shifted 50x50x10 mm (5010) 5V silent fan @ Y=-6.0 mm (zero 0.5x lens clip!)
        color([0.16, 0.18, 0.22]) translate([17.2, -6.0, 0]) difference() {
          cube([9.0, 49.5, 49.5], center = true);
          rotate([0, 90, 0]) cylinder(h = 12, r = 22.5, center = true, $fn = 24);
        }
        color([0.92, 0.38, 0.12]) translate([17.2, -6.0, 0]) rotate([0, 90, 0]) cylinder(h = 7.5, r = 10.0, center = true, $fn = 20);
      }
      // Landscape smartphone + iPhone Pro 3-lens camera plateau + right-angle USB-C plug
      color([0.10, 0.11, 0.14]) translate([2, 0, 0]) cube([12, 154, 78], center = true);
      color([0.14, 0.16, 0.20]) translate([2, -83, 0]) cube([10, 10, 14], center = true);
      color([0.24, 0.27, 0.32]) translate([8.8, 54, 18]) cube([2.4, 34, 34], center = true);
      for (lp = [[46, 26], [46, 10], [61, 18]]) {
        color([0.78, 0.82, 0.88]) translate([10.5, lp[0], lp[1]]) rotate([0, 90, 0]) cylinder(h = 2.6, r = 6.2, center = true, $fn = 20);
        color([0.04, 0.06, 0.12]) translate([11.2, lp[0], lp[1]]) rotate([0, 90, 0]) cylinder(h = 2.0, r = 4.6, center = true, $fn = 20);
      }
    }
  }
}

module assembly_rev6(fold_param = 0.0) {
  tilt = (fold_param > 0.05) ? 0.0 : TILT_ANGLE;
  color([0.16, 0.18, 0.22]) translate([0, 0, POD_BASE_Z_MM]) base_pod_rev6();
  color([0.22, 0.25, 0.30]) translate([0, 0, POD_BASE_Z_MM + POD_HEIGHT_MM]) pod_lid_u_printable();
  for (sy = [-1, 1]) {
    color([0.22, 0.25, 0.30])
      translate([PIVOT_X_MM, sy * 46.5, PIVOT_Z_MM + 11.0]) rotate([180, 0, 0]) trunnion_cap_geom();
    color([0.96, 0.42, 0.10]) {
      translate([YOKE_REAR_X_MM, sy * YOKE_REAR_Y_MM, YOKE_PIVOT_Z_MM]) rotate([90, 0, 0]) cylinder(h = 15, d = 9, center = true);
      translate([YOKE_FRONT_X_MM, sy * YOKE_FRONT_Y_MM, YOKE_PIVOT_Z_MM]) rotate([90, 0, 0]) cylinder(h = 13, d = 9, center = true);
    }
    translate([DRIVE_AXLE_X_MM, sy * TRACK_WIDTH_MM / 2, DRIVE_WHEEL_DIA_MM / 2]) rotate([90, 0, 0]) {
      color([0.08, 0.08, 0.10]) translate([0, 0, -DRIVE_WHEEL_W_MM / 2]) drive_wheel_print();
      color([0.96, 0.42, 0.10]) cylinder(h = DRIVE_WHEEL_W_MM + 1.5, d = 12, center = true);
    }
  }
  color([0.76, 0.78, 0.82]) translate([REAR_CASTER_X_MM, 0, 8]) sphere(d = 16);
  mast_and_phone_rev6(fold_param);

  translate([PIVOT_X_MM, 0, PIVOT_Z_MM]) rotate([0, -tilt, 0]) translate([-PIVOT_U_MM, 0, 0]) rotate([0, 90, 0]) {
    color([0.93, 0.93, 0.91]) {
      barrel_half_rev6(BARREL_HALF_LEN_MM, false);
      translate([0, 0, BARREL_HALF_LEN_MM]) barrel_half_rev6(BARREL_FRONT_LEN_MM, true);
      intake_cowl_lower_side(1);
      intake_cowl_lower_side(-1);
      intake_cowl_upper_side(1);
      intake_cowl_upper_side(-1);
    }
    color([0.10, 0.10, 0.12]) translate([SPINE_LX_MM, 0, 2]) cylinder(h = BARREL_LEN_MM - 4, d = 6);
    // Motorized JGA25-370 on SAME -Y side (Y=-70..-20, native 12 mm shaft reaches Y=-8.0 -> ZERO Y=0 crossing!)
    color([0.22, 0.25, 0.30]) {
      translate([SPINE_LX_MM - 1.0, SLED_MOTOR_Y_FACE - 25.0, SLED_PULLEY_U_MM])
        rotate([90, 0, 0]) cylinder(h = 50.0, d = 25.0, center = true);
      translate([SPINE_LX_MM - 1.0, SLED_MOTOR_Y_FACE + 6.0, SLED_PULLEY_U_MM])
        rotate([90, 0, 0]) cylinder(h = 12.0, d = 4.0, center = true);
    }
    color([0.96, 0.42, 0.10]) {
      translate([SPINE_LX_MM - 1.0, SLED_BELT_Y_MM, SLED_PULLEY_U_MM]) rotate([90, 0, 0]) cylinder(h = 7.0, d = 12.7, center = true);
      translate([SPINE_LX_MM - 1.0, SLED_BELT_Y_MM, SLED_IDLER_U_MM])  rotate([90, 0, 0]) cylinder(h = 7.0, d = 12.7, center = true);
      translate([-42.14, SLED_BELT_Y_MM, (SLED_PULLEY_U_MM + SLED_IDLER_U_MM) / 2]) cube([1.6, 6.0, SLED_PULLEY_U_MM - SLED_IDLER_U_MM], center = true);
      translate([-54.86, SLED_BELT_Y_MM, (SLED_PULLEY_U_MM + SLED_IDLER_U_MM) / 2]) cube([1.6, 6.0, SLED_PULLEY_U_MM - SLED_IDLER_U_MM], center = true);
    }
    color([0.30, 0.34, 0.40]) translate([0, 0, 19]) pusher_sled();
    for (sy = [-1, 1]) {
      // INVERTED RS-390 seated in bottom recess (lx=-20.5..+26.0 -> shaft UP to -32.5 into 132 mm GT2 pulley! ZERO clash!)
      color([0.18, 0.20, 0.23]) translate([2.75, sy * RS390_Y_MM, RS390_U_MM]) rotate([0, 90, 0]) cylinder(h = 46.5, d = 27.7, center = true);
      color([0.96, 0.42, 0.10]) translate([-28.0, sy * RS390_Y_MM, (PINCH_U_MM + RS390_U_MM) / 2]) cube([6, 16, 60], center = true); // 132 mm GT2 belt
      translate([0, sy * Y_WHEEL_MM, PINCH_U_MM]) rotate([0, 90, 0]) {
        color([0.14, 0.15, 0.18]) translate([0, 0, -13]) spoked_wheel_tpu();
        color([0.75, 0.78, 0.82]) translate([0, 0, 12.5]) sleeve_keeper_ring();
        color([0.96, 0.42, 0.10]) translate([0, 0, -5]) cylinder(h = 60, d = 8, center = true); // spans lx=-35..+25 (full lower 608 + GT2!)
      }
    }
    color([0.96, 0.42, 0.10]) {
      translate([0, 0, BARREL_LEN_MM - 4]) funnel_lip_tpu();
      wing_assembly_2link(1, fold_param);
      wing_assembly_2link(-1, fold_param);
    }
    if (SHOW_BALLS) {
      color([0.82, 0.93, 0.18]) {
        translate([0, 0, 58.0]) sphere(d = 67);
        translate([0, 0, 125.0]) sphere(d = 67);
        if (BALL_MODE == "park")   translate([0, 0, 192.0]) sphere(d = 67);
        if (BALL_MODE == "launch") translate([0, 0, BARREL_LEN_MM + 52]) sphere(d = 67);
      }
    }
  }
  if (SHOW_BALLS && BALL_MODE == "pickup" && fold_param < 0.05) {
    color([0.82, 0.93, 0.18]) translate([PIVOT_X_MM + BARREL_LEN_MM - PIVOT_U_MM + 24, 0, 33.5]) sphere(d = 67);
  }
}

// Standalone Zero-Mirror X1C Flat-on-Bed Export Targets (ALL 22 REV 7 STLs, Z_min = 0.00 mm, <= 240 mm!)
if (PART == "assembly_open")            assembly_rev6(FOLD_T);
if (PART == "assembly_folded")          assembly_rev6(1.0);
if (PART == "barrel_front")             barrel_half_rev6(BARREL_FRONT_LEN_MM, true);
if (PART == "barrel_rear")              barrel_half_rev6(BARREL_HALF_LEN_MM, false);
if (PART == "base_pod")                 base_pod_rev6();
if (PART == "pod_lid_u")                pod_lid_u_printable();
if (PART == "trunnion_cap")             trunnion_cap_printable();
if (PART == "intake_cowl_lower_left")   translate([0, 0, 24.5]) rotate([0, 90, 0]) translate([0, 0, -PINCH_U_MM]) intake_cowl_lower_side(1);
if (PART == "intake_cowl_lower_right")  translate([0, 0, 24.5]) rotate([0, 90, 0]) translate([0, 0, -PINCH_U_MM]) intake_cowl_lower_side(-1);
if (PART == "intake_cowl_upper_left")   translate([0, 0, 24.5]) rotate([0, -90, 0]) translate([0, 0, -PINCH_U_MM]) intake_cowl_upper_side(1);
if (PART == "intake_cowl_upper_right")  translate([0, 0, 24.5]) rotate([0, -90, 0]) translate([0, 0, -PINCH_U_MM]) intake_cowl_upper_side(-1);
if (PART == "spoked_wheel_tpu")         spoked_wheel_tpu();
if (PART == "sleeve_keeper_ring")       sleeve_keeper_ring();
if (PART == "drive_wheel")              drive_wheel_print();
if (PART == "funnel_tpu")               funnel_lip_tpu();
if (PART == "wing_link1_tpu")           wing_link_blade(WING_L1, WING_H_MM);
if (PART == "wing_link2_tpu")           wing_link_blade(WING_L2, WING_H_MM);
if (PART == "pusher_sled")              pusher_sled();
if (PART == "phone_z14_mast_adapter")   translate([0, 0, 11.0]) rotate([0, -90, 0]) phone_z14_mast_adapter();
if (PART == "phone_z14_skeleton_frame") translate([0, 0,  6.5]) rotate([0, -90, 0]) phone_z14_skeleton_frame();
if (PART == "phone_z14_sun_brim")       translate([0, 0, -42.2]) phone_z14_sun_brim();
if (PART == "phone_z14_fan_ring")       translate([0, 0, 22.6]) rotate([0,  90, 0]) phone_z14_fan_ring();
// Optional 1-pc snap-on clear 3 mm PC front/camera guard (prints flat on Z=0, shells=1, 0 supports!)
module phone_z14_pc_guard() {
  difference() {
    union() {
      cube([166.0, 86.0, 4.6]);
      // Side clip rails wrapping Z14d sun brim & bottom rail edges for tool-free snap-on during live rallies
      translate([25.0, 0.0, 4.5]) cube([116.0, 4.5, 3.0]);
      translate([25.0, 81.5, 4.5]) cube([116.0, 4.5, 3.0]);
    }
    translate([8.0, 8.0, -1.0]) cube([150.0, 70.0, 7.0]);   // wide-open optical viewport (zero camera block!)
    translate([4.0, 4.0, 1.2]) cube([158.0, 78.0, 3.8]);    // recessed 3.0 mm PC sheet pocket (158 x 78 mm!)
  }
}

if (PART == "x_brace_printed")          printed_brace_strut(179.0, 7.5, 4.5, 4.2);
if (PART == "lock_stay_printed")        printed_brace_strut(LOCK_STAY_LEN_MM, 7.5, 5.0, 4.2);
if (PART == "phone_z14_pc_guard")       phone_z14_pc_guard();
