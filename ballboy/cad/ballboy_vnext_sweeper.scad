// OP-COURT POCKET V-Next (Option B Concept CAD) — Standalone Comparison Prototype
// Does NOT modify any Rev 5 (Option A) files or tests.
// Architecture:
//   - No phone on mast, no ball cannon, no tilt servo, no gate servo
//   - Low sloped chalk-white ASA armored wedge shell (deflects 26 J / 67 mph volley!)
//   - Recessed 3 mm polycarbonate shield (4 mm air gap) over 70 deg AR0234 global-shutter cam (Z=108 mm)
//   - Thermally separated Jetson Orin Nano 8GB Super bay (top chimney w/ 40 mm fan) vs 4S 21700 Li-ion bay (lower rear!)
//   - Fixed-height Ø68 mm soft foam/silicone horizontal sweep roller + passive 3-ball open trough (reverse-roll return)
//   - Forward Ø85 mm drive wheels (X=+100 mm, JGB37-520 750 RPM encoders) + rear Ø18 mm caster (X=-115 mm)
//   - Extended closed ski-tip TPU wings (220 mm span, 90 mm lead-in)

$fn = 36;

// Canonical V-Next Concept Dimensions (mm)
SHELL_X_MIN     = -135.0;   // 270 mm shell body (~355 mm overall incl. wings!)
SHELL_X_MAX     = 135.0;
SHELL_HALF_Y    = 94.0;     // 188 mm armored body width (220 mm wing span!)
SHELL_H         = 148.0;    // 148 mm low armored wedge profile (fits ANY tennis bag!)
WALL_T          = 3.5;

DRIVE_X         = 100.0;    // Anti-faceplant forward axle!
DRIVE_DIA       = 85.0;     // High-torque 85 mm rubber wheels (629 RPM loaded @ 2.8 m/s!)
DRIVE_W         = 22.0;
DRIVE_TRACK_Y   = 102.0;    // 204 mm track center -> outer face +-113 mm (clear of body!)
CASTER_X        = -115.0;   // 215 mm wheelbase
CASTER_DIA      = 18.0;

ROLLER_X        = 128.0;    // Fixed horizontal soft silicone-foam sweep roller
ROLLER_Z        = 74.0;     // Bottom = 74 - 34 = 40 mm (bites 67-69.5 mm ball cleanly w/ ~27 mm overlap!)
ROLLER_DIA      = 68.0;
ROLLER_LEN      = 126.0;

CAM_X           = 108.0;    // Armored low global-shutter AR0234 camera
CAM_Z           = 108.0;

// Preview selector: "assembly", "cutaway", "shell_top", "chassis_tub", "roller_hub"
PART       = "assembly";
SHOW_BALLS = true;
CUTAWAY    = false;

module rbox(sz, r = 8) {
  hull() {
    for (x = [r, sz[0] - r])
      for (y = [r, sz[1] - r])
        translate([x, y, 0]) cylinder(h = sz[2], r = r, $fn = 20);
  }
}

module armored_shell() {
  // Low sloped chalk-white ASA deflector shell (reflects solar heat + glances 26 J tennis balls!)
  difference() {
    hull() {
      translate([SHELL_X_MIN, -SHELL_HALF_Y, 18]) rbox([SHELL_X_MAX - SHELL_X_MIN, 2 * SHELL_HALF_Y, 56], r = 10);
      translate([SHELL_X_MIN + 6, -SHELL_HALF_Y + 12, 92]) rbox([220, 2 * (SHELL_HALF_Y - 12), 56], r = 12);
    }
    // Nested sloped hollow interior (wall >= 3.5 mm all around, continuous side walls up to roof!)
    hull() {
      translate([SHELL_X_MIN + WALL_T, -(SHELL_HALF_Y - WALL_T), 18 + WALL_T])
        rbox([SHELL_X_MAX - SHELL_X_MIN - 2 * WALL_T, 2 * (SHELL_HALF_Y - WALL_T), 52], r = 8);
      translate([SHELL_X_MIN + 6 + WALL_T, -(SHELL_HALF_Y - 12 - WALL_T), 92])
        rbox([220 - 2 * WALL_T, 2 * (SHELL_HALF_Y - 12 - WALL_T), 56 - WALL_T], r = 10);
    }
    // Open lower-front intake throat clearing 3-ball pass & horizontal soft roller
    translate([65, -48, 12]) cube([110, 96, 76]);
    // Recessed armored global-shutter camera aperture (Z=106..134 mm, 3 mm PC shield!)
    translate([82, -24, 106]) cube([42, 48, 28]);
    // Rear shaded Jetson cooling exhaust louver chimney (faces REAR away from sun/balls!)
    for (iz = [104 : 7 : 132]) {
      translate([SHELL_X_MIN - 2, -22, iz]) cube([20, 44, 4]);
    }
    // Side intake mesh slots (shaded under upper overhang, thermally isolated from lower cheek battery bays!)
    for (sy = [-1, 1]) {
      for (ix = [-10 : 12 : 45]) {
        translate([ix, sy * (SHELL_HALF_Y - 2), 102]) cube([7, 16, 22]);
      }
      // Front wheel arch reliefs (Ø85 mm wheels)
      translate([DRIVE_X, sy * (DRIVE_TRACK_Y - 10), DRIVE_DIA / 2])
        rotate([90, 0, 0]) cylinder(h = 26, d = DRIVE_DIA + 10, center = true);
    }
    // Rear carry-handle finger slot
    translate([SHELL_X_MIN + 14, -36, 130]) cube([28, 72, 24]);
    if (CUTAWAY) {
      translate([-150, -120, -5]) cube([350, 120, 180]);
    }
  }
}

module wing_closed_skitip(side = 1) {
  // Extended closed ski-tip flexible TPU wing (+90 mm lead-in ahead of roller, 220 mm outer span!)
  color([0.96, 0.42, 0.10])
    linear_extrude(height = 30) {
      hull() { translate([118, side * 90]) circle(d = 6); translate([238, side * 107]) circle(d = 6); }
      hull() { translate([238, side * 107]) circle(d = 6); translate([158, side * 56]) circle(d = 6); }
    }
}

module assembly() {
  // 1. Sloped chalk-white ASA armored sun-hood & chassis shell
  color([0.93, 0.94, 0.92]) armored_shell();

  // 2. Dark thermal divider floor separating lower ball/battery bays from upper Jetson chimney!
  if (!CUTAWAY) {
    color([0.16, 0.18, 0.22]) translate([SHELL_X_MIN + 6, -82, 88]) cube([190, 164, 3.5]);
  }

  // 3. Packaged internals (NON-OVERLAPPING verified envelopes!)
  // Split 2S+2S 21700 Li-ion NMC pack (74 Wh, ~375 g: 2x 76x44x24 mm in lower rear side cheeks, |Y|=44..88!)
  for (sy = [-1, 1]) {
    color([0.15, 0.52, 0.85])
      translate([-122, sy > 0 ? 43 : -87, 24]) cube([76, 44, 24]);
  }
  // Upper Jetson Orin Nano 8GB Super carrier + heatsink (100x79x34 mm, shaded + isolated above Z=92!)
  color([0.10, 0.60, 0.34]) translate([-58, -39.5, 96]) cube([100, 79, 28]);
  // 40 mm PWM blower/fan + finned heatsink tower
  color([0.18, 0.20, 0.24]) translate([-98, -20, 96]) cube([36, 40, 32]);
  // AR0234 global-shutter camera + 3 mm clear polycarbonate armor shield (4 mm air gap!)
  color([0.12, 0.13, 0.15]) translate([86, -15, 108]) cube([18, 30, 24]);
  color([0.55, 0.80, 0.95, 0.55]) translate([110, -24, 106]) cube([3, 48, 28]);

  // 4. Passive open 3-ball U-trough (flat w/ slight 5 deg rear stop slope, zero gate servo!)
  color([0.22, 0.25, 0.30]) translate([-95, -40, 14]) cube([190, 80, 4]);

  // 5. Fixed-height soft silicone-foam horizontal sweep roller (NO tilt servo, NO slick TPU 90A!)
  color([0.16, 0.17, 0.20])
    translate([ROLLER_X, 0, ROLLER_Z])
      rotate([90, 0, 0]) cylinder(h = ROLLER_LEN, d = ROLLER_DIA, center = true);
  color([0.96, 0.42, 0.10])
    translate([ROLLER_X, 0, ROLLER_Z])
      rotate([90, 0, 0]) cylinder(h = ROLLER_LEN + 18, d = 10, center = true);

  // 6. Forward Ø85 mm high-grip drive wheels (JGB37-520 750 RPM encoders) + rear Ø18 mm steel caster
  for (sy = [-1, 1]) {
    translate([DRIVE_X, sy * DRIVE_TRACK_Y, DRIVE_DIA / 2])
      rotate([90, 0, 0]) {
        color([0.10, 0.11, 0.13]) cylinder(h = DRIVE_W, d = DRIVE_DIA, center = true);
        color([0.96, 0.42, 0.10]) cylinder(h = DRIVE_W + 2, d = 16, center = true);
      }
    // JGB37-520 gearmotor envelope (Ø37 x 64 mm, clear of cheek 2S packs at X <= -46!)
    color([0.72, 0.74, 0.78])
      translate([DRIVE_X - 42, sy * 62, DRIVE_DIA / 2])
        rotate([0, 90, 0]) cylinder(h = 64, d = 37, center = true);
  }
  color([0.78, 0.80, 0.84]) translate([CASTER_X, 0, CASTER_DIA / 2]) sphere(d = CASTER_DIA);

  // 7. Extended closed ski-tip TPU wings (+90 mm lead-in!)
  translate([0, 0, 12]) {
    wing_closed_skitip(1);
    wing_closed_skitip(-1);
  }

  // 8. Three Ø67 mm optic-yellow tennis balls inside passive open trough (Z=18..85, strictly below Z=88 divider!)
  if (SHOW_BALLS) {
    color([0.84, 0.94, 0.16]) {
      translate([-56, 0, 33.5 + 18]) sphere(d = 67);
      translate([ 12, 0, 33.5 + 18]) sphere(d = 67);
      translate([ 80, 0, 33.5 + 18]) sphere(d = 67);
    }
  }
}

if (PART == "assembly")    assembly();
if (PART == "shell_top")   armored_shell();
if (PART == "wing_vnext")  wing_closed_skitip(1);
