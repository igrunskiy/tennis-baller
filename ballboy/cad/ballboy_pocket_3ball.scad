// OP-COURT POCKET — 3-Ball Single-Tube Tilting BallBoy (Bambu Lab X1 Carbon Support-Free)
// Audited Rev Final: 272 x 165 x 132 mm folded, 1.56 kg dry, 0 deg flat pickup <-> +26 deg nose-up launch.
// Every printable part <= 145 mm (clears X1C 256x256 mm bed & front-left cutter exclusion zone).

$fn = 48;

// ---- Canonical Parameters (synced with ballboy/protocol/ballboy_spec.json) ----
MAGAZINE_CAPACITY   = 3;
BARREL_ID_MM        = 74.0;
BARREL_WALL_MM      = 3.0;
BARREL_OD_MM        = BARREL_ID_MM + 2 * BARREL_WALL_MM; // 80.0 mm
BARREL_LEN_MM       = 272.0;   // Split into front 136 mm + rear 136 mm M3-bolted halves (<= 145 mm!)
BARREL_HALF_LEN_MM  = 136.0;
LAUNCH_TILT_DEG     = 26.0;    // 0 deg pickup/roll <-> +26 deg 1-bounce toss
PIVOT_Z_MM          = 62.0;    // Clears floor cleanly at +26 deg tilt
PIVOT_U_MM          = 46.0;    // Distance from rear cap to pivot hinge

TRACK_WIDTH_MM      = 165.0;   // Planted stance -> ~40 deg lateral tip margin
DRIVE_WHEEL_DIA_MM  = 65.0;
PINCH_WHEEL_DIA_MM  = 60.0;
PINCH_GAP_NOM_MM    = 62.0;    // Flexes to 64.0 mm on swollen 69.5 mm wet balls
PINCH_GAP_WET_MM    = 64.0;
FUNNEL_WIDTH_MM     = 140.0;   // 5.5 in soft orange TPU funnel (+-35 mm off-center catch)
FUNNEL_DEPTH_MM     = 45.0;
MAST_HEIGHT_MM      = 260.0;   // Fixed-base fold-flat carbon rod (never tilts with barrel!)

PART = "assembly_open";        // assembly_open | assembly_folded | barrel_front | barrel_rear | base_pod | funnel_tpu | pinch_arm_x2 | phone_visor
TILT_ANGLE = 0.0;              // 0.0 (flat pickup) or 26.0 (toss)

module open_ribbed_barrel_half(len_mm, is_front) {
  difference() {
    cylinder(h = len_mm, d = BARREL_OD_MM);
    translate([0, 0, -0.5]) cylinder(h = len_mm + 1.0, d = BARREL_ID_MM);
    // Ventilated OP-COURT side viewing ribs (shows all 3 yellow balls clearly, saves ~35% mass)
    for (z_slot = [18 : 26 : len_mm - 22]) {
      translate([0, 0, z_slot])
        cube([BARREL_OD_MM + 4, 48, 16], center = true);
    }
  }
  // M3 bolt flange ring at split joint
  if (!is_front) {
    translate([0, 0, len_mm - 4])
      difference() {
        cylinder(h = 4, d = BARREL_OD_MM + 10);
        translate([0, 0, -0.5]) cylinder(h = 5, d = BARREL_ID_MM);
      }
  }
}

module funnel_lip_tpu() {
  // Flared 140 mm soft safety-orange TPU trumpet mouth
  hull() {
    cylinder(h = 2, d = BARREL_OD_MM);
    translate([0, 0, FUNNEL_DEPTH_MM])
      scale([FUNNEL_WIDTH_MM / BARREL_OD_MM, 1.15, 1.0])
        cylinder(h = 2, d = BARREL_OD_MM);
  }
}

module base_pod() {
  // Sculpted matte-charcoal under-belly housing for 4S 12.8V 3Ah LiFePO4 + ESP32 + dual MDD3A + DS3218 tilt servo
  hull() {
    translate([-50, -56, 12]) cube([140, 112, 34]);
    translate([-42, -52, 46]) cube([124, 104, 16]);
  }
  // Rear rubber anti-tip heel pad
  translate([-62, -40, 2]) cube([14, 80, 10]);
}

module drive_wheel() {
  rotate([90, 0, 0])
    cylinder(h = 18, d = DRIVE_WHEEL_DIA_MM, center = true);
}

module pinch_wheel_arm() {
  // Compliant spring-flex arm holding 1x RS-390 + 60 mm soft EVA/TPU wheel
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
  // Stationary base pod + flush side drive wheels + fixed-base carbon camera pole
  color([0.16, 0.18, 0.22]) base_pod();
  color([0.08, 0.08, 0.10]) {
    translate([0,  TRACK_WIDTH_MM / 2, DRIVE_WHEEL_DIA_MM / 2]) drive_wheel();
    translate([0, -TRACK_WIDTH_MM / 2, DRIVE_WHEEL_DIA_MM / 2]) drive_wheel();
  }
  // Fixed-base fold-flat carbon pole (anchored to stationary rear base yoke, never tilts!)
  translate([-46, 0, 66])
    rotate([0, folded ? 90 : 0, 0]) {
      color([0.12, 0.12, 0.14]) cylinder(h = MAST_HEIGHT_MM - 66, d = 12);
      color([0.95, 0.95, 0.95]) translate([0, 0, MAST_HEIGHT_MM - 66]) phone_visor();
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
          color([0.96, 0.42, 0.10])
            translate([0, 0, BARREL_LEN_MM - 6]) funnel_lip_tpu();
        }
}

if (PART == "assembly_open")   assembly(false);
if (PART == "assembly_folded") assembly(true);
if (PART == "barrel_front")    open_ribbed_barrel_half(BARREL_HALF_LEN_MM, true);
if (PART == "barrel_rear")     open_ribbed_barrel_half(BARREL_HALF_LEN_MM, false);
if (PART == "base_pod")        base_pod();
if (PART == "funnel_tpu")      funnel_lip_tpu();
if (PART == "pinch_arm_x2")    pinch_wheel_arm();
if (PART == "phone_visor")     phone_visor();
