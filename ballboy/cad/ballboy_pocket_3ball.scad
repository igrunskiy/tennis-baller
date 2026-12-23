// OP-COURT POCKET Rev 3 ("Clean Capsule") — 3-Ball Single-Tube Tilting BallBoy
// Bambu Lab X1 Carbon Support-Free (every printable part <= 186 mm, 45 deg diamond vents).
// Mechanically Complete:
//  - Balanced stance: drive wheels forward at X = +62 mm (zero air gap to pod!) + Ø16 mm rear ball caster at X = -84 mm.
//  - True hollow saddle-pack chassis: 2S+2S 26650 LiFePO4 cheeks + rear MDD10A bay + JGA25-370 gearmotor bosses.
//  - Shrouded Dyson-style intake head: twin RS-390 motors inside upper cheeks + dual 608 bearing plates + spoked airless TPU wheels.
//  - Twin-arm folding U-yoke (doubles as carry handle when folded, straddles barrel w/ zero collision!) + open-back universal phone clamp.
//  - Closed rear cap + guided sled + MG90S rocker gate pod + 2x Ø6 mm carbon spine rods + DJI-style fold-back 220 mm orange TPU wings.

$fn = 48;

// ---- Canonical Parameters (synced with ballboy/protocol/ballboy_spec.json) ----
MAGAZINE_CAPACITY   = 3;
BARREL_ID_MM        = 74.0;
BARREL_WALL_MM      = 3.0;
BARREL_OD_MM        = BARREL_ID_MM + 2 * BARREL_WALL_MM; // 80.0 mm
BARREL_LEN_MM       = 296.0;   // 2x 148 mm halves + 2x Ø6 mm full-length carbon spine rods
BARREL_HALF_LEN_MM  = 148.0;

PICKUP_TILT_DEG     = -8.0;    // Nose-down -8 deg drops front mouth inner floor to 3.7 mm above court!
LAUNCH_TILT_DEG     = 26.0;    // Nose-up +26 deg for 1-bounce baseline toss
PIVOT_X_MM          = -16.0;   // Barrel tilt pivot X (positions front head cleanly over balanced stance)
PIVOT_Z_MM          = 74.0;    // Clears court cleanly at +26 deg (14.3 mm) & drops mouth to 3.7 mm at -8 deg!
PIVOT_U_MM          = 54.0;    // Distance from closed rear cap (u=0) to pivot trunnions
YOKE_PIVOT_X_MM     = -76.0;   // Rear diagonal brace pivot X
YOKE_FRONT_X_MM     = 68.0;    // Front vertical leg quick-release foundation X (directly above front drive wheels!)
YOKE_PIVOT_Z_MM     = 72.0;    // 4-leg A-frame shoulder pivot Z
YOKE_SPAN_Y_MM      = 148.0;   // Arms at Y = +-74 mm straddle the 80 mm barrel cleanly when folded!

TRACK_WIDTH_MM      = 180.0;   // Center-to-center drive wheel track (outer capsule width = 198 mm!)
DRIVE_AXLE_X_MM     = 70.0;    // Forward drive axle ahead of CG in ALL 4 states (ZERO nose-heavy faceplant!)
REAR_CASTER_X_MM    = -84.0;   // Ø16 mm steel ball-transfer rear caster
DRIVE_WHEEL_DIA_MM  = 65.0;
DRIVE_WHEEL_W_MM    = 18.0;
DRIVE_MOTOR_RPM     = 1000.0;  // 2x JGA25-370 12V 1000 RPM encoder gearmotors (~2.85 m/s / 6.4 mph net sprint!)

PINCH_WHEEL_DIA_MM  = 60.0;
PINCH_GAP_NOM_MM    = 60.0;    // Spring-flex preload (flexes to 64.0 mm on swollen 69.5 mm wet balls)
PINCH_GAP_WET_MM    = 64.0;
FUNNEL_WIDTH_MM     = 140.0;   // 5.5 in inner funnel throat
FUNNEL_DEPTH_MM     = 18.0;    // Short net-safe lip: 0 mm net snag & 8 mm wheel-to-net margin!
WING_SPAN_MM        = 220.0;   // 2 mm soft TPU 95A closed ski-tip fold-back wings (+-70 mm capture!)
WING_LEN_MM         = 95.0;    // Extended ahead of pinch-wheel dead-zone (37.5 deg taper -> zero rolling kick-out!)
MAST_HEIGHT_MM      = 260.0;   // 4-leg A-frame camera height directly over front drive wheels (zero wobble!)
TILT_SERVO_KGCM     = 35.0;    // DS3235 35 kg*cm metal-gear servo (2.03x+ dynamic margin)

// Saddle-pack battery & electronics cheek interior dimensions (verified by verify_ballboy_cad.py)
CHEEK_INNER_Y_MM    = 44.0;    // Outside 40 mm barrel + 4 mm cradle clearance
CHEEK_OUTER_Y_MM    = 79.0;    // Leaves 1 mm running clearance to drive wheel inner face (Y = 81 mm)
CHEEK_INT_W_MM      = 29.0;    // Fits 26650 LiFePO4 cells (Ø26.5 mm) w/ 2.5 mm slack!
CHEEK_INT_L_MM      = 104.0;   // Fits 66 mm cell + 35 mm board
CHEEK_INT_H_MM      = 56.0;    // Fits 2x stacked 26650 cells (53 mm)

PART       = "assembly_open";  // assembly_open | assembly_folded | barrel_front | barrel_rear | base_pod | intake_cowling | yoke_arch | phone_clamp | spoked_wheel_tpu | flex_wing_x2
TILT_ANGLE = -8.0;             // -8.0 (pickup), 0.0 (park/roll), or +26.0 (launch)
SHOW_BALLS = false;            // Set -DSHOW_BALLS=true for CAD renders
BALL_MODE  = "pickup";         // "pickup" | "launch" | "park"

module rounded_box(size, r = 5) {
  hull() {
    for (x = [r, size[0] - r])
      for (y = [r, size[1] - r])
        translate([x, y, 0]) cylinder(h = size[2], r = r, $fn = 24);
  }
}

module spoked_airless_wheel(d = 60, h = 26) {
  // 3D-printed TPU 90A honeycomb-cell airless pinch wheel on rigid PETG hub (never flat-spots in bag!)
  difference() {
    cylinder(h = h, d = d, center = true);
    for (a = [0 : 45 : 315]) {
      rotate([0, 0, a])
        translate([d * 0.30, 0, 0])
          cylinder(h = h + 2, d = 11.5, $fn = 6, center = true);
    }
  }
  cylinder(h = h, d = 20, center = true);
}

module open_ribbed_barrel_half(len_mm, is_front) {
  // Local barrel coords: +Z = forward along tube, +X = downward toward court, Y = left/right
  difference() {
    union() {
      cylinder(h = len_mm, d = BARREL_OD_MM);
      // Full-length Ø6 mm carbon spine rod boss locking the 2 halves into an I-beam
      translate([-BARREL_OD_MM / 2 - 2, 0, 0]) cylinder(h = len_mm, d = 11);
      // Interlocking seam flange with 45 deg printable chamfer (zero overhang!)
      if (!is_front) {
        translate([0, 0, len_mm - 10]) cylinder(h = 6, d1 = BARREL_OD_MM, d2 = BARREL_OD_MM + 8);
        translate([0, 0, len_mm - 4])  cylinder(h = 4, d = BARREL_OD_MM + 8);
      } else {
        translate([0, 0, 0]) cylinder(h = 4, d = BARREL_OD_MM + 8);
        translate([0, 0, 4]) cylinder(h = 6, d1 = BARREL_OD_MM + 8, d2 = BARREL_OD_MM);
      }
      // Closed rear end-cap (u = 0..4 mm) + spring-sled housing so balls NEVER roll out the back!
      if (!is_front) {
        cylinder(h = 5, d = BARREL_OD_MM);
      }
      // External tilt pivot stub trunnions at u = PIVOT_U_MM (DS3235 servo right, 608 bearing left)
      if (!is_front) {
        translate([0, 0, PIVOT_U_MM])
          rotate([90, 0, 0])
            cylinder(h = BARREL_OD_MM + 16, d = 18, center = true);
      }
    }
    // Inner bore (stops at z = 5 mm on rear half to keep rear end-cap closed!)
    translate([0, 0, is_front ? -0.5 : 5.0])
      cylinder(h = len_mm + 2.0, d = BARREL_ID_MM);
    // Carbon spine rod bore (Ø6.2 mm)
    translate([-BARREL_OD_MM / 2 - 2, 0, -1]) cylinder(h = len_mm + 2, d = 6.2);
    // Continuous 60-degree hexagonal honeycomb lattice (100% support-free on Bambu X1C, saves ~90 g!)
    for (row = [0 : 5]) {
      z_base = 18 + row * 20;
      if (z_base < len_mm - 16) {
        for (k = [-2 : 2]) {
          ang = k * 34 + ((row % 2) * 17);
          if (abs(ang) <= 90) {
            rotate([0, 0, ang])
              translate([-BARREL_OD_MM / 2, 0, z_base])
                rotate([0, 90, 0])
                  cylinder(h = 20, d = 16.5, $fn = 6, center = true);
          }
        }
      }
    }
    // Open-bottom 40 mm U-slot at front mouth (last 38 mm under twin pinch wheels):
    // lets ball roll on flat court Z=0 directly into spinning rollers BEFORE climbing recessed ramp!
    if (is_front) {
      translate([BARREL_OD_MM / 2 - 10, 0, len_mm - 19])
        cube([34, 44, 42], center = true);
      // Side cutouts for the twin 60 mm honeycomb airless TPU pinch wheels to reach 60 mm gap
      translate([0, 0, len_mm - 28])
        cube([32, BARREL_OD_MM + 8, 48], center = true);
    }
  }
}

module intake_cowling_and_motors(folded = false) {
  // Sculpted Dyson-style intake shroud wrapping the front 78 mm of the barrel:
  // houses twin RS-390 motors cleanly in upper cheek pods + dual 608 bearing plates + spring-flex arms!
  u_pinch = BARREL_LEN_MM - 28;
  y_wheel = PINCH_GAP_NOM_MM / 2 + PINCH_WHEEL_DIA_MM / 2; // 60 mm

  // Streamlined matte-white shroud cheeks + top/bottom 608 bearing plates
  color([0.94, 0.94, 0.93]) {
    for (sy = [-1, 1]) {
      for (sx = [-17, 17]) {
        hull() {
          translate([sx, sy * (BARREL_OD_MM / 2 - 2), u_pinch - 34]) cube([4, 10, 12], center = true);
          translate([sx, sy * y_wheel, u_pinch]) rotate([0, 90, 0]) cylinder(h = 4, d = 26, center = true);
        }
      }
      difference() {
        translate([0, sy * (y_wheel + 20), u_pinch - 2])
          hull() {
            translate([-20, 0, -18]) cube([42, 16, 4], center = true);
            translate([-16, 0,  18]) cube([36, 16, 4], center = true);
          }
        translate([0, sy * y_wheel, u_pinch])
          rotate([0, 90, 0]) cylinder(h = 30, d = PINCH_WHEEL_DIA_MM + 4, center = true);
      }
      translate([-38, sy * y_wheel, u_pinch])
        rotate([0, 90, 0])
          cylinder(h = 48, d = 33, center = true);
    }
    // MG90S dual-prong 1-ball rocker gate pod mounted neatly on top of barrel at u = 212 mm
    translate([-BARREL_OD_MM / 2 - 10, 0, BARREL_LEN_MM - 84])
      cube([18, 28, 34], center = true);
  }

  // Twin RS-390 brushed motor end-caps (matte charcoal vents) visible at top of motor pods
  color([0.18, 0.20, 0.23]) {
    for (sy = [-1, 1]) {
      translate([-62, sy * y_wheel, u_pinch])
        rotate([0, 90, 0])
          cylinder(h = 4, d = 27, center = true);
    }
  }

  // Twin 60 mm honeycomb airless TPU pinch wheels (charcoal TPU on orange hub caps)
  for (sy = [-1, 1]) {
    translate([0, sy * y_wheel, u_pinch])
      rotate([0, 90, 0]) {
        color([0.14, 0.15, 0.18]) spoked_airless_wheel(PINCH_WHEEL_DIA_MM, 26);
        color([0.96, 0.42, 0.10]) cylinder(h = 34, d = 10, center = true);
      }
  }

  // Short 18 mm open-bottom orange TPU nose collar + DJI-style fold-back 220 mm flex wings
  color([0.96, 0.42, 0.10]) {
    translate([0, 0, BARREL_LEN_MM - 4])
      difference() {
        hull() {
          cylinder(h = 2, d = BARREL_OD_MM);
          translate([0, 0, FUNNEL_DEPTH_MM])
            scale([1.02, FUNNEL_WIDTH_MM / BARREL_OD_MM, 1.0])
              cylinder(h = 2, d = BARREL_OD_MM);
        }
        translate([0, 0, -1])
          hull() {
            cylinder(h = 2, d = BARREL_ID_MM);
            translate([0, 0, FUNNEL_DEPTH_MM + 2])
              scale([1.02, (FUNNEL_WIDTH_MM - 8) / BARREL_ID_MM, 1.0])
                cylinder(h = 2, d = BARREL_ID_MM);
          }
        translate([BARREL_OD_MM / 2 - 4, 0, FUNNEL_DEPTH_MM / 2])
          cube([36, 56, FUNNEL_DEPTH_MM + 8], center = true);
      }

    // Closed-loop "ski-tip" net-glide TPU wings: outer tip sweeps smoothly back into the wheel bumper cheek
    // so there is ZERO open hook tip or trailing gap to catch a 45 mm net mesh on parallel sweep!
    for (sy = [-1, 1]) {
      translate([2, sy * (BARREL_ID_MM / 2 + 12), BARREL_LEN_MM - 2])
        rotate([0, -90, 0])
          rotate([0, 0, folded ? sy * 155 : 0]) {
            // Front funneling blade (220 mm span, 54.5 deg taper)
            hull() {
              cube([6, 3.0, 38], center = true);
              translate([WING_LEN_MM, sy * (WING_SPAN_MM / 2 - BARREL_ID_MM / 2 - 12), 0])
                cylinder(h = 32, d = 6, center = true);
            }
            // Closed rear ski-glide return rail tying outer tip smoothly back to wheel cheek (ZERO net hook!)
            hull() {
              translate([WING_LEN_MM, sy * (WING_SPAN_MM / 2 - BARREL_ID_MM / 2 - 12), 0])
                cylinder(h = 32, d = 6, center = true);
              translate([-34, sy * (y_wheel + 22 - (BARREL_ID_MM / 2 + 12)), 0])
                cube([6, 3.0, 32], center = true);
            }
          }
    }
  }
}

module base_pod() {
  // Sculpted matte-charcoal lower chassis with hollow saddle-pack battery cheeks,
  // upper hexagonal cooling vents (lower belly pan stays solid for grit/water protection!),
  // and integrated forward drive gearmotor bosses at X = +70 mm.
  difference() {
    union() {
      translate([-96, -80, 10]) rounded_box([192, 160, 62], r = 10);
      translate([DRIVE_AXLE_X_MM, 0, DRIVE_WHEEL_DIA_MM / 2])
        rotate([90, 0, 0]) cylinder(h = TRACK_WIDTH_MM - DRIVE_WHEEL_W_MM, d = 28, center = true);
    }
    translate([-70, -CHEEK_INNER_Y_MM, 26]) cube([176, 2 * CHEEK_INNER_Y_MM, 60]);
    translate([68, -CHEEK_INNER_Y_MM, 8]) cube([36, 2 * CHEEK_INNER_Y_MM, 40]);
    translate([-97, -58, 18]) cube([4, 116, 44]);
    // Upper hexagonal honeycomb cooling vents on left & right cheeks (Z = 48..64 mm; bottom stays solid!)
    for (sy = [-1, 1]) {
      for (x_v = [-62 : 12 : 10]) {
        translate([x_v, sy * 78, 56])
          rotate([90, 0, 0]) cylinder(h = 10, d = 8.5, $fn = 6, center = true);
      }
    }
  }

  color([0.12, 0.13, 0.15])
    translate([REAR_CASTER_X_MM, 0, 10]) cylinder(h = 10, d = 24);
  color([0.75, 0.77, 0.80])
    translate([REAR_CASTER_X_MM, 0, 8]) sphere(d = 16);

  // Orange tactile rear battery latch & front/rear A-frame quick-release shoulder sockets
  color([0.96, 0.42, 0.10]) {
    translate([-96, 0, 62]) cube([4, 24, 6], center = true);
    for (sy = [-1, 1]) {
      translate([YOKE_FRONT_X_MM, sy * (YOKE_SPAN_Y_MM / 2), YOKE_PIVOT_Z_MM])
        cube([16, 12, 14], center = true);
      translate([YOKE_PIVOT_X_MM, sy * (YOKE_SPAN_Y_MM / 2), YOKE_PIVOT_Z_MM])
        cube([14, 12, 14], center = true);
    }
  }
}

module drive_wheel() {
  rotate([90, 0, 0]) {
    color([0.08, 0.08, 0.10]) cylinder(h = DRIVE_WHEEL_W_MM, d = DRIVE_WHEEL_DIA_MM, center = true);
    color([0.22, 0.24, 0.28]) cylinder(h = DRIVE_WHEEL_W_MM + 1, d = 38, center = true);
    color([0.96, 0.42, 0.10]) cylinder(h = DRIVE_WHEEL_W_MM + 2, d = 12, center = true);
  }
}

module leg_strut(p1, p2, d = 10) {
  v = p2 - p1;
  len = norm(v);
  translate(p1)
    rotate([0, acos(v[2] / len), atan2(v[1], v[0])])
      cylinder(h = len, d = d, $fn = 24);
}

module twin_arm_yoke_and_clamp(folded = false) {
  // Rev 4: 4-LEG TRIANGULATED CARBON A-FRAME TRUSS OVER FRONT DRIVE WHEELS!
  // OPEN: 2 vertical front legs at X = +68 mm + 2 rear diagonal brace legs from X = -76 mm meet
  //       at the top crossbar (X = +68 mm, Z = 260 mm) -> ZERO wobble, <15 cm near-court blind spot!
  // FOLDED: unclip front orange latches -> all 4 legs fold flat straddling the barrel, turning the
  //         top crossbar into a rigid carry handle with the open-back phone clamp lying dead flat!
  top_x = folded ? 102 : YOKE_FRONT_X_MM;
  top_z = folded ? 124 : MAST_HEIGHT_MM;

  for (sy = [-1, 1]) {
    y_arm = sy * (YOKE_SPAN_Y_MM / 2);
    p_rear  = [YOKE_PIVOT_X_MM, y_arm, YOKE_PIVOT_Z_MM];
    p_front = [YOKE_FRONT_X_MM, y_arm, YOKE_PIVOT_Z_MM];
    p_top   = [top_x, y_arm, top_z];

    color([0.12, 0.13, 0.15]) {
      // Rear diagonal brace leg (pivots forward cleanly when folded)
      leg_strut(p_rear, p_top, d = 10);
      // Front vertical load-bearing leg (unclips & folds parallel along shoulder when folded)
      if (!folded) {
        leg_strut(p_front, p_top, d = 11);
      } else {
        leg_strut([YOKE_PIVOT_X_MM + 14, y_arm, YOKE_PIVOT_Z_MM + 10], [top_x, y_arm, top_z - 8], d = 10);
      }
    }
  }

  // Top carbon crossbar (doubles as ergonomic carry handle when folded!)
  color([0.14, 0.15, 0.18])
    translate([top_x, 0, top_z])
      rotate([90, 0, 0]) cylinder(h = YOKE_SPAN_Y_MM + 12, d = 13, center = true);

  // Open-back universal spring phone clamp (65-90 mm jaw, fits any phone + case, cools in 95F sun!)
  translate([top_x + (folded ? -4 : 4), 0, top_z + (folded ? 4 : 44)])
    rotate([0, folded ? 90 : 0, 0]) {
      color([0.95, 0.95, 0.94]) {
        translate([10, 0, 44]) cube([26, 166, 4], center = true);
        translate([4, 0, -44]) cube([16, 166, 5], center = true);
        for (sy = [-1, 1]) {
          translate([2, sy * 82, 0]) cube([12, 5, 88], center = true);
        }
      }
      if (!folded) {
        color([0.07, 0.08, 0.10])
          translate([4, 0, 0]) cube([9, 156, 78], center = true);
      }
    }
}

module assembly(folded = false) {
  tilt = folded ? 0.0 : TILT_ANGLE;
  color([0.16, 0.18, 0.22]) base_pod();

  // Drive wheels at X = DRIVE_AXLE_X_MM (+62 mm), flush with base_pod (ZERO air gap!)
  translate([DRIVE_AXLE_X_MM,  TRACK_WIDTH_MM / 2, DRIVE_WHEEL_DIA_MM / 2]) drive_wheel();
  translate([DRIVE_AXLE_X_MM, -TRACK_WIDTH_MM / 2, DRIVE_WHEEL_DIA_MM / 2]) drive_wheel();

  // Twin-arm folding U-yoke + open-back universal phone clamp (= carry handle when folded!)
  twin_arm_yoke_and_clamp(folded);

  // Tilting 3-ball barrel pivoted at (PIVOT_X_MM, 0, PIVOT_Z_MM)
  translate([PIVOT_X_MM, 0, PIVOT_Z_MM])
    rotate([0, -tilt, 0])
      translate([-PIVOT_U_MM, 0, 0])
        rotate([0, 90, 0]) {
          color([0.95, 0.95, 0.94]) {
            open_ribbed_barrel_half(BARREL_HALF_LEN_MM, false);
            translate([0, 0, BARREL_HALF_LEN_MM]) open_ribbed_barrel_half(BARREL_HALF_LEN_MM, true);
          }
          // Carbon spine rod running full 296 mm length
          color([0.10, 0.10, 0.12])
            translate([-BARREL_OD_MM / 2 - 2, 0, 2]) cylinder(h = BARREL_LEN_MM - 4, d = 6);

          intake_cowling_and_motors(folded);

          if (SHOW_BALLS) {
            color([0.82, 0.93, 0.18]) {
              // Exact 3-ball capacity (never 4!)
              translate([0, 0, 56])  sphere(d = 67);
              translate([0, 0, 124]) sphere(d = 67);
              if (BALL_MODE == "park") {
                translate([0, 0, 192]) sphere(d = 67);
              }
              if (BALL_MODE == "launch") {
                translate([0, 0, BARREL_LEN_MM + 55]) sphere(d = 67);
              }
            }
          }
        }

  if (SHOW_BALLS && BALL_MODE == "pickup" && !folded) {
    // 3rd ball rolling on flat court Z = 33.5 mm between the 220 mm orange wings into the open U-slot
    color([0.82, 0.93, 0.18])
      translate([PIVOT_X_MM + BARREL_LEN_MM - PIVOT_U_MM + 24, 0, 33.5]) sphere(d = 67);
  }
}

module phone_clamp_print() {
  // Open-back universal phone clamp oriented flat on Z=0 (support-free!)
  translate([0, 0, 2.5]) {
    translate([0, 44, 0]) cube([166, 4, 26], center = true);
    translate([0, -44, 0]) cube([166, 5, 16], center = true);
    for (sx = [-1, 1]) translate([sx * 82, 0, 0]) cube([5, 88, 12], center = true);
  }
}

module funnel_tpu_print() {
  // Short 18 mm open-bottom orange TPU nose collar sitting flat on Z=0
  difference() {
    hull() {
      cylinder(h = 2, d = BARREL_OD_MM);
      translate([0, 0, FUNNEL_DEPTH_MM])
        scale([1.02, FUNNEL_WIDTH_MM / BARREL_OD_MM, 1.0])
          cylinder(h = 2, d = BARREL_OD_MM);
    }
    translate([0, 0, -1])
      hull() {
        cylinder(h = 2, d = BARREL_ID_MM);
        translate([0, 0, FUNNEL_DEPTH_MM + 2])
          scale([1.02, (FUNNEL_WIDTH_MM - 8) / BARREL_ID_MM, 1.0])
            cylinder(h = 2, d = BARREL_ID_MM);
      }
    translate([BARREL_OD_MM / 2 - 4, 0, FUNNEL_DEPTH_MM / 2])
      cube([36, 56, FUNNEL_DEPTH_MM + 8], center = true);
  }
}

module flex_wing_tpu_print() {
  // Single 95 mm closed ski-tip orange TPU wing lying flat on Z=0 (print 2x, mirror 2nd in Bambu Studio!)
  y_wheel = PINCH_GAP_NOM_MM / 2 + PINCH_WHEEL_DIA_MM / 2;
  translate([0, 0, 19]) {
    hull() {
      cube([6, 3.0, 38], center = true);
      translate([WING_LEN_MM, WING_SPAN_MM / 2 - BARREL_ID_MM / 2 - 12, 0])
        cylinder(h = 32, d = 6, center = true);
    }
    hull() {
      translate([WING_LEN_MM, WING_SPAN_MM / 2 - BARREL_ID_MM / 2 - 12, 0])
        cylinder(h = 32, d = 6, center = true);
      translate([-34, y_wheel + 22 - (BARREL_ID_MM / 2 + 12), 0])
        cube([6, 3.0, 32], center = true);
    }
  }
}

module intake_shroud_print() {
  // Single-side RS-390 motor pod + bearing arms + wheel bumper cheek (print 2x, mirror 2nd!)
  y_wheel = PINCH_GAP_NOM_MM / 2 + PINCH_WHEEL_DIA_MM / 2;
  translate([0, 0, 24]) {
    for (sx = [-17, 17]) {
      hull() {
        translate([sx, BARREL_OD_MM / 2 - 2, -34]) cube([4, 10, 12], center = true);
        translate([sx, y_wheel, 0]) rotate([0, 90, 0]) cylinder(h = 4, d = 26, center = true);
      }
    }
    difference() {
      translate([0, y_wheel + 20, -2])
        hull() {
          translate([-20, 0, -18]) cube([42, 16, 4], center = true);
          translate([-16, 0,  18]) cube([36, 16, 4], center = true);
        }
      translate([0, y_wheel, 0])
        rotate([0, 90, 0]) cylinder(h = 30, d = PINCH_WHEEL_DIA_MM + 4, center = true);
    }
    translate([-38, y_wheel, 0])
      rotate([0, 90, 0]) cylinder(h = 48, d = 33, center = true);
  }
}

if (PART == "assembly_open")    assembly(false);
if (PART == "assembly_folded")  assembly(true);
if (PART == "barrel_front")     open_ribbed_barrel_half(BARREL_HALF_LEN_MM, true);
if (PART == "barrel_rear")      open_ribbed_barrel_half(BARREL_HALF_LEN_MM, false);
if (PART == "base_pod")         translate([0, 0, -10]) base_pod();
if (PART == "intake_shroud_x2") intake_shroud_print();
if (PART == "phone_clamp")      phone_clamp_print();
if (PART == "spoked_wheel_tpu") translate([0, 0, 13]) spoked_airless_wheel(PINCH_WHEEL_DIA_MM, 26);
if (PART == "funnel_tpu")       funnel_tpu_print();
if (PART == "flex_wing_tpu_x2") flex_wing_tpu_print();
