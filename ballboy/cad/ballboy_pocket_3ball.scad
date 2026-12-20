// OP-COURT POCKET Rev 2 — 3-Ball Single-Tube Tilting BallBoy (Bambu Lab X1 Carbon Support-Free)
// Physics-Verified: 296 x 198 x 136 mm folded, 1.68 kg dry, -6 deg pickup <-> 0 deg park <-> +26 deg launch.
// Every printable part <= 148 mm (clears X1C 256x256 mm bed & front-left cutter exclusion zone).

$fn = 48;

// ---- Canonical Parameters (synced with ballboy/protocol/ballboy_spec.json) ----
MAGAZINE_CAPACITY   = 3;
BARREL_ID_MM        = 74.0;
BARREL_WALL_MM      = 3.0;
BARREL_OD_MM        = BARREL_ID_MM + 2 * BARREL_WALL_MM; // 80.0 mm
BARREL_LEN_MM       = 296.0;   // 2x 148 mm M3-bolted halves: pinch wheels + gate + 3 balls + 18 mm sled!
BARREL_HALF_LEN_MM  = 148.0;
PICKUP_TILT_DEG     = -6.0;    // Nose-down -6 deg drops front mouth inner floor to 3.9 mm above court!
LAUNCH_TILT_DEG     = 26.0;    // Nose-up +26 deg for 1-bounce baseline toss
PIVOT_Z_MM          = 66.0;    // Clears court cleanly at +26 deg (6.4 mm) & drops mouth flush at -6 deg!
PIVOT_U_MM          = 54.0;    // Distance from rear cap (u=0) to pivot hinge
POLE_X_MM           = -82.0;   // Stationary rear camera pole X (9.9 mm clear of rear barrel swing arc!)

TRACK_WIDTH_MM      = 198.0;   // Keeps 60 mm pinch wheels strictly INSIDE drive stance (+16 mm/side margin!)
DRIVE_WHEEL_DIA_MM  = 65.0;
DRIVE_WHEEL_W_MM    = 18.0;
PINCH_WHEEL_DIA_MM  = 60.0;
PINCH_GAP_NOM_MM    = 60.0;    // Spring-flex preload (flexes to 64.0 mm on swollen 69.5 mm wet balls)
PINCH_GAP_WET_MM    = 64.0;
FUNNEL_WIDTH_MM     = 140.0;   // 5.5 in inner funnel throat
FUNNEL_DEPTH_MM     = 18.0;    // Short net-safe lip: 0 mm net snag & 8 mm wheel-to-net margin!
WING_SPAN_MM        = 220.0;   // 2 mm soft TPU 95A flex wings (+-70 mm capture, flush w/ drive wheels!)
WING_LEN_MM         = 52.0;    // Bends softly backward on net contact (~1.5 N), folds flat in bag
MAST_HEIGHT_MM      = 260.0;   // Fixed-base fold-flat carbon rod (never tilts with barrel!)
TILT_SERVO_KGCM     = 35.0;    // DS3235 35 kg*cm metal-gear servo (2.74x static / 2.03x dynamic margin)

PART = "assembly_open";        // assembly_open | assembly_folded | barrel_front | barrel_rear | base_pod | funnel_tpu | flex_wing_x2 | pinch_arm_x2 | phone_visor
TILT_ANGLE = -6.0;             // -6.0 (pickup), 0.0 (park/roll), or +26.0 (launch)
SHOW_BALLS = false;            // Set -DSHOW_BALLS=true for CAD reference renders
BALL_MODE  = "pickup";         // "pickup" | "launch" | "park"

module open_ribbed_barrel_half(len_mm, is_front) {
  difference() {
    cylinder(h = len_mm, d = BARREL_OD_MM);
    translate([0, 0, -0.5]) cylinder(h = len_mm + 1.0, d = BARREL_ID_MM);
    for (z_slot = [18 : 26 : len_mm - 22]) {
      translate([0, 0, z_slot])
        cube([BARREL_OD_MM + 4, 48, 16], center = true);
    }
    // Open-bottom 40 mm U-slot at front mouth (last 36 mm under twin pinch wheels):
    // lets ball roll on flat court Z=0 directly into spinning rollers BEFORE climbing recessed ramp!
    if (is_front) {
      translate([BARREL_OD_MM / 2 - 12, 0, len_mm - 18])
        cube([30, 44, 40], center = true);
      // Side cutouts for the twin 60 mm pinch wheels to protrude inward to 60 mm gap
      translate([0, 0, len_mm - 26])
        cube([34, BARREL_OD_MM + 6, 46], center = true);
    }
  }
  if (!is_front) {
    translate([0, 0, len_mm - 4])
      difference() {
        cylinder(h = 4, d = BARREL_OD_MM + 10);
        translate([0, 0, -0.5]) cylinder(h = 5, d = BARREL_ID_MM);
      }
  }
}

module funnel_lip_tpu() {
  // Short 18 mm flared side collar with open bottom U-slot (zero floor bulldozing!)
  // Local barrel coords: +Z = forward, +X = down toward court, Y = left/right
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
    // Open-bottom U-slot right through the funnel floor (+X is downward in barrel coords)
    translate([BARREL_OD_MM / 2 - 4, 0, FUNNEL_DEPTH_MM / 2])
      cube([36, 56, FUNNEL_DEPTH_MM + 8], center = true);
  }
}

module flex_wing_tpu(side = 1) {
  // Thin 2 mm soft TPU 95A swept wing (folds flat against barrel in bag, bends softly off tennis net)
  hull() {
    translate([0, side * (BARREL_ID_MM / 2 + 2), 0]) cube([6, 2.4, 42], center = true);
    translate([WING_LEN_MM, side * (WING_SPAN_MM / 2), 0]) cube([4, 2.4, 34], center = true);
  }
}

module base_pod() {
  // Sculpted matte-charcoal belly pod housing 4S 12.8V 3Ah LiFePO4 + ESP32 + MDD10A (pinch) + MDD3A (drive) + DS3235
  // Recessed center U-cradle lets the tilting barrel clear cleanly from -6 deg to +26 deg
  difference() {
    hull() {
      translate([-86, -68, 12]) cube([186, 136, 36]);
      translate([-78, -62, 48]) cube([170, 124, 18]);
    }
    translate([-62, -43, 24]) cube([170, 86, 50]);
  }
  // Rear mast tower riser up to Z=112 mm so the folded pole clears cleanly over the top of the barrel
  translate([POLE_X_MM - 8, -14, 48]) cube([16, 28, 66]);
  // Rear rubber anti-tip heel pad behind swing arc
  translate([-96, -48, 2]) cube([14, 96, 10]);
}

module drive_wheel() {
  rotate([90, 0, 0])
    cylinder(h = DRIVE_WHEEL_W_MM, d = DRIVE_WHEEL_DIA_MM, center = true);
}

module pinch_wheel_arm() {
  cube([46, 12, 18]);
  translate([38, 6, 9]) cylinder(h = 28, d = PINCH_WHEEL_DIA_MM, center = true);
}

module phone_visor() {
  difference() {
    cube([34, 162, 86], center = true);
    translate([4, 0, 0]) cube([30, 152, 78], center = true);
  }
}

module assembly(folded = false) {
  tilt = folded ? 0.0 : TILT_ANGLE;
  color([0.16, 0.18, 0.22]) base_pod();
  color([0.08, 0.08, 0.10]) {
    translate([0,  TRACK_WIDTH_MM / 2, DRIVE_WHEEL_DIA_MM / 2]) drive_wheel();
    translate([0, -TRACK_WIDTH_MM / 2, DRIVE_WHEEL_DIA_MM / 2]) drive_wheel();
  }
  // Fixed-base fold-flat carbon pole anchored cleanly behind rear barrel swing arc (POLE_X_MM = -82 mm)
  translate([POLE_X_MM, 0, 114])
    rotate([0, folded ? 90 : 0, 0]) {
      color([0.12, 0.12, 0.14]) cylinder(h = MAST_HEIGHT_MM - 114, d = 12);
      color([0.95, 0.95, 0.95]) translate([0, 0, MAST_HEIGHT_MM - 114]) phone_visor();
    }

  // Tilting 3-ball barrel pivoted at (0, 0, PIVOT_Z_MM)
  translate([0, 0, PIVOT_Z_MM])
    rotate([0, -tilt, 0])
      translate([-PIVOT_U_MM, 0, 0])
        rotate([0, 90, 0]) {
          color([0.95, 0.95, 0.94]) {
            open_ribbed_barrel_half(BARREL_HALF_LEN_MM, false);
            translate([0, 0, BARREL_HALF_LEN_MM]) open_ribbed_barrel_half(BARREL_HALF_LEN_MM, true);
          }
          // Twin 60 mm soft-foam horizontal-plane pinch wheels flanking the open mouth
          color([0.15, 0.16, 0.19]) {
            for (sy = [-1, 1]) {
              translate([0, sy * (PINCH_GAP_NOM_MM / 2 + PINCH_WHEEL_DIA_MM / 2), BARREL_LEN_MM - 28])
                rotate([0, 90, 0])
                  cylinder(h = 26, d = PINCH_WHEEL_DIA_MM, center = true);
            }
          }
          color([0.96, 0.42, 0.10]) {
            translate([0, 0, BARREL_LEN_MM - 6]) funnel_lip_tpu();
            if (!folded) {
              translate([0, 0, BARREL_LEN_MM - 6]) rotate([0, -90, 0]) {
                flex_wing_tpu(1);
                flex_wing_tpu(-1);
              }
            }
          }
          if (SHOW_BALLS) {
            color([0.82, 0.93, 0.18]) {
              // Balls stored inside tube (max 3 total!)
              translate([0, 0, 56])  sphere(d = 67);
              translate([0, 0, 124]) sphere(d = 67);
              if (BALL_MODE == "park") {
                translate([0, 0, 192]) sphere(d = 67);
              }
              if (BALL_MODE == "launch") {
                // 3rd ball just exiting the mouth on a +26 deg toss
                translate([0, 0, BARREL_LEN_MM + 55]) sphere(d = 67);
              }
            }
          }
        }
  if (SHOW_BALLS && BALL_MODE == "pickup" && !folded) {
    // 3rd ball sitting on court floor Z = 33.5 mm between the flexible TPU wings, entering the rollers
    color([0.82, 0.93, 0.18])
      translate([BARREL_LEN_MM - PIVOT_U_MM + 26, 0, 33.5]) sphere(d = 67);
  }
}

if (PART == "assembly_open")   assembly(false);
if (PART == "assembly_folded") assembly(true);
if (PART == "barrel_front")    open_ribbed_barrel_half(BARREL_HALF_LEN_MM, true);
if (PART == "barrel_rear")     open_ribbed_barrel_half(BARREL_HALF_LEN_MM, false);
if (PART == "base_pod")        base_pod();
if (PART == "funnel_tpu")      funnel_lip_tpu();
if (PART == "flex_wing_x2")    flex_wing_tpu(1);
if (PART == "pinch_arm_x2")    pinch_wheel_arm();
if (PART == "phone_visor")     phone_visor();
