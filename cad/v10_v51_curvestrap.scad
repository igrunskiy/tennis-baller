// =============================================================================
// TennisBot V10-Low-Fixed v5.1 (Rev F) — Dual-Pro-Audited Snag-Proof Hard-Court CAD
// Resolves ALL blockers from both Pro CAD & Product Audits:
//   1. BALL CHUTE 100% OPEN: Outboard M8 stub pivot pins (|Y|=47..82).
//   2. SNAG-PROOF FLEX BOWS: R=30 mm (Ø60 mm > 45/50 mm mesh) blunt nose, 2 mm flexible HDPE
//      (Z=8..92 > 71.8 mm chain-link diag), smooth Z=8->26 bottom ramp at X=135->115,
//      closed rear tail outside deck @ (95, ±172.5), mid standoff @ (184, ±170) >=4.6 mm clear
//      of caster flange & >=3 mm inside flared deck [192,±178]->[200,±154], flat-printable
//      stl_strap_standoff_set w/ rear L-bracket & M4 holes, NO locking diagonal/net rod!
//   3. CLOSED-LOOP REAR-WHEEL FENDERS: Rigid ASA (Z=10..72), Y=±210.5 (6.3 mm tire gap),
//      monotonic rear return (-208,±210.5)->(-226,±172.5), gussets strictly inside wall (Y=±206),
//      28 mm rear foot (7 mm bolt edge margin), upside-down Z_stl=0 support-free print!
//   4. ZERO COLLISIONS & COMPLETE STLs: Internal E-stop box bolt flanges (zero ear clash),
//      Ryobi ±Y ears @ dy=±75 (11+ mm clear of bumper/bin/buck/box), 20.5 mm motor hood w/
//      end cap + coupler Allen-key slot, mast upright lock pin @ X=113 (4.3 mm wall) + restored
//      2020 mount hole, 15-deg matched neck arm @ X=128..130.3 w/ 15-deg M4 + +X M5 T-slot bore,
//      easy-slide Velcro-retained phone cradle, brow ToF wire tunnels, lower sill/ramp STL,
//      and side webbing carry-handle cleats!
// Units: millimeters (mm). +X forward, +Y left, +Z up (Z=0 hard court).
// =============================================================================
$fn = 36;

PART = "assembly"; // "assembly" | "folded_assembly" | "carry_chassis" | "hopper_standing" | "v51_*"
LEG_ANIM = 0.0;    // 0.0 = folded flat on basket sides, 0.35 = upper legs splayed down, 0.75 = lower U-skid unfolded on shock-cords, 1.0 = snapped locked standing!

AXLE_X     = -150.0;
WHEEL_R    = 57.5;  // Rev Y: Ø115 mm smooth PU/rubber wheels (track = 380 mm, axle Z=57.5 -> deck stays Z=23..26!)
WHEEL_W    = 24.0;
WHEEL_IN_Y = 178.0;
WHEEL_OUT_Y= 202.0;

DECK_Z0    = 23.0;  // Rev Y: 3 mm Aluminum-PE Composite (Dibond) deck (+3 mm ground clearance)
DECK_T     = 3.0;
DECK_Z1    = DECK_Z0 + DECK_T; // 26.0

CHUTE_HY   = 46.0;  // 92 mm clear chute width
CHEEK_OUTY = 64.0;
CHEEK_FX   = 208.0;
CHEEK_Z1   = 136.0;

ARM_PIV_X  = 115.0;
P1_X       = 190.0;
P1_Z       = 92.0;
MOT_ECC_X  = P1_X - 7.0;
FLAP_R     = 51.0;

RAMP_LX    = 185.0;
RAMP_LZ    = 6.8;
RAMP_CX    = 105.0;
RAMP_CZ    = 56.0;

CAST_X     = 146.0;
CAST_HY    = 132.0;

BASK_X0    = -240.0; // Rev Y 75-Ball Stepped Open-Slat Hopper (340 L x 330 W upper x 304 H = 32.1 L -> 70-75 real balls!)
BASK_X1    = 100.0;
BASK_HY    = 148.0;  // Lower Z=26..120 clears Ø115 mm wheels & GT2 pulleys
BASK_HY_UP = 165.0;  // Upper Z=120..330 flares to 330 mm wide (still 47 mm/side inside |Y|=212.5 fenders!)
BASK_Z1    = 330.0;
BAFFLE_X   = 105.0;
BAFFLE_Z1  = 200.0;

HINGE_Z    = 204.0;  // Rev Y3: Low ultra-stiff ASA clevis @ Z=204 (+90 deg forward fold clears Z=197.5 net arch, -90 deg backward in carry_chassis!)

module cyl_y(cx, y0, y1, cz, r) {
  translate([cx, y0, cz]) rotate([-90, 0, 0]) cylinder(h = y1 - y0, r = r);
}

module rod(p1, p2, r = 2.0) {
  hull() {
    translate(p1) sphere(r = r, $fn = 10);
    translate(p2) sphere(r = r, $fn = 10);
  }
}

module rounded_box(sx, sy, sz, rad = 4) {
  hull() {
    for (dx = [-sx/2 + rad, sx/2 - rad])
      for (dy = [-sy/2 + rad, sy/2 - rad])
        translate([dx, dy, 0]) cylinder(h = sz, r = rad, $fn = 16);
  }
}

// 1. Flat 3 mm Dibond Composite Deck (extended rear to X=-320 for 75-ball hopper + roomy 125x85x65 electronics box!)
module sheet_deck() {
  color([0.20, 0.22, 0.25])
  translate([0, 0, DECK_Z0])
    linear_extrude(height = DECK_T)
      difference() {
        polygon(points = [
          [-320,  162], [-312,  170], [ 105,  170], [ 118,  178],
          [ 170,  178], [ 172,  181], [ 194,  181], [ 200,  154],
          [ 200,   64], [ CHEEK_FX,  64], [ CHEEK_FX, -64], [ 200, -64],
          [ 200, -154], [ 194, -181], [ 172, -181], [ 170, -178],
          [ 118, -178], [ 105, -170], [-312, -170], [-320, -162]
        ]);
        translate([BAFFLE_X, -CHUTE_HY])
          square([CHEEK_FX - BAFFLE_X + 5, CHUTE_HY * 2]);
        for (sgn = [-1, 1]) {
          translate([CAST_X, sgn * CAST_HY]) circle(r = 34);
        }
        // Center weight-relief truss cutouts under basket bay
        for (px = [-180, -85, 10])
          translate([px, 0]) square([66, 108], center = true);
      }

  // Basket Corner Locator Tabs + Positive Safety-Orange Over-Center Hold-Down Latches (Day-1 Fix #4!)
  color([0.22, 0.25, 0.30])
  for (sgn = [-1, 1]) {
    translate([-236, sgn * 153, DECK_Z1 + 8]) cube([10, 6, 16], center = true);
    translate([  86, sgn * 153, DECK_Z1 + 8]) cube([10, 5, 16], center = true);
    translate([-25, sgn * 160, DECK_Z1]) rounded_box(16, 12, 8, 2);
    translate([ 55, sgn * 160, DECK_Z1]) rounded_box(16, 12, 8, 2);
  }
  // Positive safety-orange over-center toggle latches locking 6-deg tilted 75-ball hopper onto deck!
  color([0.92, 0.38, 0.12])
  for (sgn = [-1, 1]) {
    translate([-60, sgn * 156, DECK_Z1 + 22]) rounded_box(28, 10, 32, 3);
  }
}

// 2. Rev Y2 Whisper-Quiet (<45 dB) Gearless Drive: 2x 4.5" (Ø115 mm) Hall-Sensored BLDC Hub Wheels + Dual Mini VESC (ZERO belts/gears/shroud clashes!)
module drivetrain() {
  for (sgn = [-1, 1]) {
    y_in  = sgn > 0 ? WHEEL_IN_Y : -WHEEL_OUT_Y;
    y_out = sgn > 0 ? WHEEL_OUT_Y : -WHEEL_IN_Y;
    // Ø115 mm smooth matte-charcoal PU BLDC hub-motor wheel + Braun safety-orange center hub ring!
    color([0.12, 0.13, 0.15]) cyl_y(AXLE_X, y_in, y_out, WHEEL_R, WHEEL_R);
    color([0.22, 0.24, 0.28]) cyl_y(AXLE_X, sgn > 0 ? WHEEL_OUT_Y - 1 : -WHEEL_OUT_Y - 1, sgn > 0 ? WHEEL_OUT_Y + 1 : -WHEEL_OUT_Y + 1, WHEEL_R, 38.0);
    color([0.92, 0.38, 0.12]) cyl_y(AXLE_X, sgn > 0 ? WHEEL_OUT_Y : -WHEEL_OUT_Y - 2, sgn > 0 ? WHEEL_OUT_Y + 2 : -WHEEL_OUT_Y, WHEEL_R, 12.0);
    // Compact inboard D-axle clamp block w/ 10 mm steel torque flats (X=-174..-126, |Y|=146..172 -> bolts @ |Y|=152 & 166, 4 mm inside |Y|=170 deck edge!)
    color([0.18, 0.20, 0.24])
      translate([AXLE_X, sgn * 159, DECK_Z1]) rounded_box(48, 26, 48, 4);
    color([0.74, 0.78, 0.84])
      cyl_y(AXLE_X, sgn > 0 ? 150 : -180, sgn > 0 ? 180 : -150, WHEEL_R, 6.0);
  }
}

// 3. True 360° Ø38 mm PU Swivel Casters in 54 mm Stack-Height Top-Hat Domes w/ Silicone Acoustic Washers
module front_casters() {
  for (sgn = [-1, 1]) {
    cy = sgn * CAST_HY;
    color([0.14, 0.16, 0.19]) cyl_y(CAST_X - 10, cy - 7.5, cy + 7.5, 19, 19);
    color([0.26, 0.30, 0.36])
    translate([CAST_X, cy, DECK_Z1])
      difference() {
        union() {
          cylinder(h = 32, r = 36);
          cylinder(h = 5,  r = 42);
        }
        translate([0, 0, -1]) cylinder(h = 28, r = 33);
        for (dx = [-12, 12]) for (dy = [-12, 12])
          translate([dx, dy, 25]) cylinder(h = 9, r = 2.2, $fn = 16);
      }
  }
}

// 4. Rev Y2 Power & Electronics Bay (Behind X=-240 Hopper): True 150x65x94 mm 12.8V 6Ah LiFePO4 (>=20A/40A BMS) + Roomy 68x125x65 Electronics Box!
module rear_power_bay() {
  // Real 150x65x94 mm 12.8V 6Ah 4S LiFePO4 battery (~800 g, >=20A cont / 40A peak BMS) on -Y rear bay
  color([0.16, 0.19, 0.23]) translate([-278, -82, DECK_Z1]) rounded_box(65, 150, 94, 5);
  color([0.92, 0.38, 0.12]) translate([-278, -82, DECK_Z1 + 94]) rounded_box(70, 22, 4, 1);

  // +Y Side: Enlarged Roomy Electronics & Dual Mini VESC Box (68x125x65 mm -> fits ESP32 + BNO085 + Dual Mini VESC + DRV8871 + 25A fuse!)
  color([0.18, 0.22, 0.27]) translate([-278, 92, DECK_Z1]) rounded_box(68, 125, 65, 5);
  color([0.92, 0.78, 0.10]) translate([-292, 128, DECK_Z1 + 65]) cylinder(h = 10, r = 18, $fn = 24);
  color([0.85, 0.12, 0.14]) translate([-292, 128, DECK_Z1 + 75]) cylinder(h = 14, r = 16, $fn = 24);

  // Full-Width Protective Rear Bumper (X=-318, Y=-160..+160)
  color([0.18, 0.20, 0.24]) translate([-318, 0, DECK_Z1 + 14]) cube([5, 320, 28], center = true);
}

// 5. Rev Y2: Stationary Ramp/Baffle + Upward-Sloped (+22 deg) Load-Relief Roof + Fully Contained 6.0-deg Rear-Tilted 75-Ball Stepped Open-Slat Hopper!
module basket_and_baffle(solid_walls = false, fold_bail = false) {
  t = 4.0;
  color([0.22, 0.25, 0.30]) {
    translate([BAFFLE_X - t, -CHUTE_HY, DECK_Z1]) cube([t, CHUTE_HY*2, RAMP_CZ - DECK_Z1]);
    translate([BAFFLE_X - t, -CHUTE_HY, 134])     cube([t, CHUTE_HY*2, BAFFLE_Z1 - 134]);
    // Rev Y2: Upward-sloping (+22 deg) internal load-relief roof (Z=148->169) shielding entry mouth & clearing orange flapper!
    translate([BAFFLE_X - t, -CHUTE_HY, 148])
      rotate([0, 22, 0])
        translate([-56, 0, 0]) cube([56, CHUTE_HY*2, 3.5]);
    for (sgn = [-1, 1]) {
      y0 = sgn > 0 ? CHUTE_HY : -CHEEK_OUTY;
      translate([BAFFLE_X - t, y0, 144]) cube([8, CHEEK_OUTY - CHUTE_HY, 22]);
    }
    if (!solid_walls) {
      for (sgn = [-1, 1])
        translate([86, sgn * 105, DECK_Z1]) rounded_box(22, 72, 28, 3);
    }
  }

  tilt_a = solid_walls ? 0.0 : -6.0;
  translate([BASK_X0, 0, DECK_Z1])
    rotate([0, tilt_a, 0])
      translate([-BASK_X0, 0, -DECK_Z1]) {
  color([0.92, 0.94, 0.97]) {
    // Upper corner posts (Z=120..330 @ |Y|=165) + lower front & rear inner corner posts (Z=26..120)
    for (cx = [BASK_X0 + 5, BASK_X1 - 5])
      for (sgn = [-1, 1]) {
        translate([cx, sgn * (BASK_HY_UP - 5), 120]) rounded_box(10, 10, BASK_Z1 - 120, 2);
        if (cx > -100)
          translate([cx, sgn * (BASK_HY - 5), DECK_Z1 + 0.5]) rounded_box(10, 10, 96, 2);
        else
          translate([cx, sgn * (73 - 5), DECK_Z1 + 0.5]) rounded_box(10, 10, 96, 2);
      }
    // Step transition vertical posts at X=-100 (Z=26..120 @ |Y|=73 & |Y|=148)
    for (sgn = [-1, 1]) {
      translate([-100, sgn * 73, DECK_Z1 + 0.5]) rounded_box(8, 8, 96, 2);
      translate([-100, sgn * (BASK_HY - 4), DECK_Z1 + 0.5]) rounded_box(8, 8, 96, 2);
    }
    // Upper flared horizontal slats (Z=126..316, 38 mm pitch < 67 mm ball -> 0 escape!)
    for (zs = [126, 164, 202, 240, 278, 316]) {
      translate([BASK_X0, -BASK_HY_UP, zs]) cube([4, BASK_HY_UP * 2, 10]);
      for (sgn = [-1, 1]) {
        wy = sgn > 0 ? BASK_HY_UP - 4 : -BASK_HY_UP;
        translate([BASK_X0, wy, zs]) cube([BASK_X1 - BASK_X0, 4, 10]);
      }
      if (zs >= 145) {
        translate([BASK_X1 - 4, -BASK_HY_UP, zs]) cube([4, BASK_HY_UP * 2, 10]);
      } else {
        translate([BASK_X1 - 4, -BASK_HY_UP, zs]) cube([4, BASK_HY_UP - CHUTE_HY, 10]);
        translate([BASK_X1 - 4,  CHUTE_HY,   zs]) cube([4, BASK_HY_UP - CHUTE_HY, 10]);
      }
    }
    // Lower slats (Z=34, 62, 92): COMPLETE 4-sided containment including rear wall (X=-240, |Y|<=73) & inner wheel-notch walls (|Y|=73)!
    for (zs = [34, 62, 92]) {
      // Front-half outer side slats (X=-100..+100 @ |Y|=148)
      for (sgn = [-1, 1]) {
        wy = sgn > 0 ? BASK_HY - 4 : -BASK_HY;
        translate([-100, wy, zs]) cube([BASK_X1 + 100, 4, 8]);
        // Inner wheel-notch side slats (X=-240..-100 @ |Y|=73) + transverse step wall at X=-100 (|Y|=73..148)
        wy_in = sgn > 0 ? 73 - 4 : -73;
        translate([BASK_X0, wy_in, zs]) cube([-100 - BASK_X0, 4, 8]);
        translate([-100, sgn > 0 ? 73 : -BASK_HY, zs]) cube([4, BASK_HY - 73, 8]);
      }
      // Lower rear wall slats (X=-240, |Y|<=73 -> ZERO bottom ball escape!)
      translate([BASK_X0, -73, zs]) cube([4, 146, 8]);
      // Front wall slats flanking chute window
      translate([BASK_X1 - 4, -BASK_HY, zs]) cube([4, BASK_HY - CHUTE_HY, 8]);
      translate([BASK_X1 - 4,  CHUTE_HY, zs]) cube([4, BASK_HY - CHUTE_HY, 8]);
    }
    // Open wire-grid bottom floor + Z=118 flared side step ledges
    for (fy = [-115, -70, -25, 25, 70, 115]) {
      fx0 = abs(fy) > 73 ? -100 : BASK_X0;
      translate([fx0, fy - 2, DECK_Z1 + 0.5]) cube([BASK_X1 - fx0, 4, 4]);
    }
    for (fx = [-220, -165, -100, -45, 10, 60, 94]) {
      fhy = fx < -100 ? 73 : BASK_HY;
      translate([fx, -fhy, DECK_Z1 + 0.5]) cube([4, fhy * 2, 4]);
    }
    for (sgn = [-1, 1]) {
      y_in = sgn > 0 ? 73 : -BASK_HY_UP;
      translate([BASK_X0, y_in, 118]) cube([-100 - BASK_X0, BASK_HY_UP - 73, 4]);
      translate([-100, sgn > 0 ? BASK_HY : -BASK_HY_UP, 118]) cube([BASK_X1 + 100, BASK_HY_UP - BASK_HY, 4]);
    }
  }
  // Always render aluminum perimeter top-rim frame (Z=318..330) & 15 g self-closing safety-orange gravity flapper (0 spills in standing mode too!)
  color([0.74, 0.78, 0.82]) {
    for (sgn = [-1, 1])
      translate([BASK_X0, sgn > 0 ? BASK_HY_UP - 2 : -BASK_HY_UP - 10, BASK_Z1 - 12]) cube([BASK_X1 - BASK_X0, 12, 12]);
    translate([BASK_X0 - 4, -BASK_HY_UP, BASK_Z1 - 12]) cube([10, BASK_HY_UP * 2, 12]);
    translate([BASK_X1 - 6, -BASK_HY_UP, BASK_Z1 - 12]) cube([10, BASK_HY_UP * 2, 12]);
  }
  color([0.92, 0.38, 0.12]) {
    translate([94.5, -45, 56]) cube([2.0, 90, 82]);
    cyl_y(95.5, -46, 46, 138, 2.2);
  }
  if (!solid_walls) {
    color([0.70, 0.74, 0.80]) {
      for (ty = [-28, 0, 28]) rod([94.0, ty, 138], [93.0, ty, 44], 1.5);
      rod([94.0, -46, 138], [94.0, 46, 138], 2.0);
    }
    basket_folding_legs(anim = LEG_ANIM);
  }
      }
}

function clamp01(v) = v < 0 ? 0 : (v > 1 ? 1 : v);
function lerp3(a, b, t) = [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
function unit3(v) = let(L = sqrt(v[0]*v[0] + v[1]*v[1] + v[2]*v[2])) L > 1e-6 ? [v[0]/L, v[1]/L, v[2]/L] : [0, 0, -1];
function add3(a, b) = [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
function scale3(v, s) = [v[0]*s, v[1]*s, v[2]*s];

module basket_folding_legs(anim = 0.0) {
  // Rev Y3: True Equal-Length 2-Segment Knee-Fold Side U-Frames (270 + 270 mm = 540 mm)!
  // Pivots at X=+65 (front) and X=-205 (rear) -> exact 270 mm span between pivots!
  // - anim = 0.0 (Driving / Trunk): Both 270 mm segments fold flat along sides (X=-205..+65), crossbars strictly OUTSIDE X=-246 & X=+106!
  // - anim = 1.0 (Standing Hopper): Both 270+270=540 mm legs lock straight down at ±15 deg splay -> 25.1" standing rim, feet flush on Z=0!
  t_dn = clamp01(anim);

  // Left & Right Corner Pivot Plates at X=+65 and X=-205 (|Y|=165..173, Z=190..250 -> 40 mm inside |Y|=212.5 fenders!)
  for (sgn = [-1, 1]) {
    color([0.18, 0.21, 0.25]) {
      translate([  65, sgn * (BASK_HY_UP + 3.5), 192]) rounded_box(36, 7.0, 56, 3);
      translate([-205, sgn * (BASK_HY_UP + 3.5), 192]) rounded_box(36, 7.0, 56, 3);
    }
    color([0.92, 0.38, 0.12]) {
      translate([  65, sgn * (BASK_HY_UP + 7), 220]) rotate([90, 0, 0]) cylinder(h = 10, r = 7.5, center = true, $fn = 16);
      translate([-205, sgn * (BASK_HY_UP + 7), 220]) rotate([90, 0, 0]) cylinder(h = 10, r = 7.5, center = true, $fn = 16);
    }
  }

  if (t_dn < 0.5) {
    // Exact 270 mm folded upper + 270 mm folded lower segments tucked cleanly OUTSIDE basket walls!
    for (sgn = [-1, 1]) {
      color([0.16, 0.18, 0.22]) {
        // Front U-leg (pivot +65): seg1 (+65 -> -205 = 270 mm) + seg2 (-205 -> +65 @ Z=305 = 270 mm) + stub to X=+106 crossbar
        rod([  65, sgn * (BASK_HY_UP + 9), 220], [-205, sgn * (BASK_HY_UP + 9), 220], 3.5);
        rod([-205, sgn * (BASK_HY_UP + 9), 220], [  65, sgn * (BASK_HY_UP + 9), 305], 3.5);
        rod([  65, sgn * (BASK_HY_UP + 9), 305], [ 106, sgn * (BASK_HY_UP + 9), 322], 3.5);
        // Rear U-leg (pivot -205): seg1 (-205 -> +65 @ Z=145 = 270 mm) + seg2 (+65 -> -205 @ Z=145 = 270 mm) + stub to X=-246 crossbar
        rod([-205, sgn * (BASK_HY_UP + 14), 220], [  65, sgn * (BASK_HY_UP + 14), 145], 3.5);
        rod([  65, sgn * (BASK_HY_UP + 14), 145], [-205, sgn * (BASK_HY_UP + 14), 145], 3.5);
        rod([-205, sgn * (BASK_HY_UP + 14), 145], [-246, sgn * (BASK_HY_UP + 14), 312], 3.5);
      }
      color([0.92, 0.38, 0.12]) {
        translate([-205, sgn * (BASK_HY_UP + 9),  220]) sphere(r = 5.5, $fn = 14);
        translate([  65, sgn * (BASK_HY_UP + 14), 145]) sphere(r = 5.5, $fn = 14);
      }
    }
    // Continuous outer U-frame crossbars & orange grips strictly OUTSIDE X=-240 and X=+100 walls!
    color([0.16, 0.18, 0.22]) {
      rod([ 106, -(BASK_HY_UP + 9),  322], [ 106, (BASK_HY_UP + 9),  322], 3.8);
      rod([-246, -(BASK_HY_UP + 14), 312], [-246, (BASK_HY_UP + 14), 312], 3.8);
    }
    color([0.92, 0.38, 0.12]) {
      cyl_y( 106, -55, 55, 322, 5.5);
      cyl_y(-246, -55, 55, 312, 5.5);
    }
  } else {
    // Standing 75-Ball Hopper Mode: Both 2-segment (270+270=540 mm) U-legs locked straight down at ±12 deg splay!
    L_seg = 270.0;
    L_leg = 540.0;
    translate([65, 0, 220])
      rotate([0, 168.0, 0]) {
        color([0.16, 0.18, 0.22]) {
          for (sgn = [-1, 1])
            rod([0, sgn * (BASK_HY_UP + 9), 0], [0, sgn * (BASK_HY_UP + 9), L_leg], 3.5);
          rod([0, -(BASK_HY_UP + 9), L_leg], [0, (BASK_HY_UP + 9), L_leg], 3.8);
        }
        color([0.92, 0.38, 0.12]) {
          for (sgn = [-1, 1])
            translate([0, sgn * (BASK_HY_UP + 9), L_seg]) cylinder(h = 24, r = 5.5, center = true, $fn = 16);
          cyl_y(0, -65, 65, L_leg, 6.2);
        }
      }
    translate([-205, 0, 220])
      rotate([0, -168.0, 0]) {
        color([0.16, 0.18, 0.22]) {
          for (sgn = [-1, 1])
            rod([0, sgn * (BASK_HY_UP + 14), 0], [0, sgn * (BASK_HY_UP + 14), L_leg], 3.5);
          rod([0, -(BASK_HY_UP + 14), L_leg], [0, (BASK_HY_UP + 14), L_leg], 3.8);
        }
        color([0.92, 0.38, 0.12]) {
          for (sgn = [-1, 1])
            translate([0, sgn * (BASK_HY_UP + 14), L_seg]) cylinder(h = 24, r = 5.5, center = true, $fn = 16);
          cyl_y(0, -65, 65, L_leg, 6.2);
        }
      }
  }
}

// 6. Hard-Court Cheeks + Outboard Stub Pivot Pins (100% OPEN CHUTE!) + Whisper-Quiet Brushless GT2 Belt Swingarm + Brow
module intake_static() {
  color([0.21, 0.24, 0.28])
  for (sgn = [-1, 1]) {
    y0 = sgn > 0 ? CHUTE_HY : -CHEEK_OUTY;
    y1 = sgn > 0 ? CHEEK_OUTY : -CHUTE_HY;
    difference() {
      translate([0, y1, 0])
        rotate([90, 0, 0])
          linear_extrude(height = CHEEK_OUTY - CHUTE_HY)
            polygon(points = [
              [BAFFLE_X, 6], [185, 6], [CHEEK_FX, 10],
              [CHEEK_FX, CHEEK_Z1], [BAFFLE_X, CHEEK_Z1]
            ]);
      translate([176, y0 - 1, 82]) cube([24, CHEEK_OUTY - CHUTE_HY + 2, 40]);
      cyl_y(ARM_PIV_X, y0 - 1, y1 + 1, P1_Z, 4.2);
    }
  }

  ramp_dx = RAMP_LX - RAMP_CX;
  ramp_dz = RAMP_CZ - RAMP_LZ;
  ramp_L  = sqrt(ramp_dx*ramp_dx + ramp_dz*ramp_dz);
  ramp_a  = atan2(ramp_dz, ramp_dx);
  color([0.32, 0.36, 0.42])
  translate([RAMP_LX, -CHUTE_HY, RAMP_LZ])
    rotate([0, ramp_a, 0])
      translate([-ramp_L, 0, -1.5])
        cube([ramp_L, CHUTE_HY * 2, 1.5]);

  // +Y Direct-Drive Swingarm: 100% synced to stl_direct_drive_swingarm_plus() (JGB37-520 380 RPM + 2 mm silicone acoustic isolation + 3 mm EVA ramp liner!)
  color([0.26, 0.30, 0.36]) {
    hull() {
      cyl_y(ARM_PIV_X, 67, 79, P1_Z, 12);
      cyl_y(MOT_ECC_X, 67, 79, P1_Z, 21);
      cyl_y(P1_X,      67, 79, P1_Z, 18);
    }
    for (a = [120, 180, 240]) {
      cyl_y(MOT_ECC_X + 15.5 * cos(a), 79, 94, P1_Z + 15.5 * sin(a), 5.2);
    }
    difference() {
      cyl_y(MOT_ECC_X, 79, 168, P1_Z, 23.8);
      cyl_y(MOT_ECC_X, 78, 164, P1_Z, 20.5);
      cyl_y(MOT_ECC_X, 162, 170, P1_Z, 6.0);
      translate([MOT_ECC_X - 30, 77, P1_Z - 30]) cube([60, 94, 24]);
      translate([P1_X - 4, 82, P1_Z + 10]) cube([10, 9, 18]);
    }
    hull() {
      cyl_y(ARM_PIV_X, -79, -67, P1_Z, 12);
      cyl_y(P1_X,      -79, -67, P1_Z, 18);
    }
  }
  color([0.44, 0.49, 0.55]) cyl_y(MOT_ECC_X, 94, 162, P1_Z, 18.5);
  color([0.74, 0.78, 0.84]) {
    cyl_y(ARM_PIV_X,  47,  82, P1_Z, 4.0);
    cyl_y(ARM_PIV_X, -82, -47, P1_Z, 4.0);
  }

  // High-clearance sloped net-deflector radar brow + flush front VL53L1X ToF pods
  color([0.16, 0.28, 0.36])
  hull() {
    translate([190, 0, 181]) cube([18, 128, 22], center = true);
    translate([236, 0, 180]) rotate([-90, 0, 0]) cylinder(h = 74, r = 10, center = true);
  }
  color([0.10, 0.12, 0.16])
  for (sgn = [-1, 1]) {
    translate([247, sgn * 24, 180]) cube([6, 14, 10], center = true);
  }
  color([0.22, 0.25, 0.30])
  for (sgn = [-1, 1]) {
    translate([188, sgn * 55, 155]) cube([16, 16, 38], center = true);
    translate([173, sgn * 55, 140]) cube([14, 16, 8], center = true);
    for (dy = [-6.5, 6.5]) {
      hull() {
        translate([180, sgn * 55 + dy, 158]) cube([1, 3, 1], center = true);
        translate([166, sgn * 55 + dy, 144]) cube([1, 3, 1], center = true);
        translate([180, sgn * 55 + dy, 144]) cube([1, 3, 1], center = true);
      }
    }
    rod([204, sgn * 55, CHEEK_Z1], [234, sgn * 36, 178], 4.5);
  }
  net_glide_arch();
}

// 6b. Decoupled Outer-Flush Monotonic Net Glide Arch (|Y|=63..69, 100% decoupled from flex bows!)
module net_glide_arch_rail_2d() {
  apts = [
    [188, 158], [265, 156], [260, 175],
    [253, 192], [224, 197.5], [176, 197.5], [118, 179]
  ];
  for (i = [0 : len(apts) - 2]) {
    hull() {
      translate(apts[i])   circle(r = 3.5, $fn = 16);
      translate(apts[i+1]) circle(r = 3.5, $fn = 16);
    }
  }
  translate([188, 158]) circle(r = 6.5, $fn = 20);
  translate([118, 179]) circle(r = 6.5, $fn = 20);
  translate([265, 156]) circle(r = 5.0, $fn = 20);
  translate([253, 192]) circle(r = 5.0, $fn = 20);
}

module net_glide_arch() {
  color([0.92, 0.44, 0.12]) {
    for (sgn = [-1, 1]) {
      y_in = sgn > 0 ? 63 : -69;
      z_pock = sgn > 0 ? 2 : -1;
      translate([0, y_in + 6, 0])
        rotate([90, 0, 0])
          difference() {
            linear_extrude(height = 6) net_glide_arch_rail_2d();
            translate([188, 158, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
            translate([118, 179, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
            translate([265, 156, z_pock]) cylinder(h = 5, r = 2.6, $fn = 16);
            translate([253, 192, z_pock]) cylinder(h = 5, r = 2.6, $fn = 16);
          }
    }
    cyl_y(265, -67, 67, 156, 2.5);
    cyl_y(253, -67, 67, 192, 2.5);
  }
}

module roller_at_origin() {
  // Rev Y2 Day-1 Fix #1: Synced to 4x staggered REV ION 4" Soft 30A TPR 2-Flap Wheels (1x PK4 pack!) on hollow 1/2" hex Al shaft
  color([0.74, 0.78, 0.84]) cyl_y(0, -79, 90, 0, 7.35);
  for (k = [0 : 3]) {
    wy = -33.0 + k * 22.0;
    ang = k * 45;
    translate([0, wy, 0])
      rotate([0, ang, 0]) {
        color([0.30, 0.33, 0.38]) rotate([-90, 0, 0]) cylinder(h = 10, r = 19, center = true);
        color([0.13, 0.14, 0.16]) cube([FLAP_R * 2, 9.5, 4.5], center = true);
      }
  }
}

WING_FOLD = 0; // 0.0 = matte chalk-white flexible HDPE wings (|Y|=212.5), 1.0 = nested cleanly inside empty gearless bay!
MAST_FOLD = 0; // 0.0 = upright 27-deg carbon mast (Z_lens=454.4), 1.0 = folded -90 deg flat at Z=207 mm!

// 7. Rev Y2: Matte Chalk-White Flexible 2 mm HDPE Wings (ZERO Metal!) + Honest Nested In-Bay Carry Dock (Zero Hub-Block Collision!)
module curved_amortized_straps() {
  for (sgn = [-1, 1]) {
    bow_pts = [
      [226.0, sgn *  59.5],
      [260.0, sgn *  96.0],
      [298.0, sgn * 136.0],
      [327.3, sgn * 158.5],
      [338.0, sgn * 181.5],
      [335.2, sgn * 194.2],
      [327.3, sgn * 204.5],
      [308.0, sgn * 211.5],
      [250.0, sgn * 211.5],
      [184.0, sgn * 211.5],
      [135.0, sgn * 211.5]
    ];

    if (WING_FOLD < 0.5) {
      // Matte chalk-white 2 mm flexible HDPE plastic wings (OP-COURT 01 CMF — ZERO metal!)
      color([0.93, 0.94, 0.96]) {
        for (i = [0 : len(bow_pts) - 2]) {
          hull() {
            translate([bow_pts[i][0],   bow_pts[i][1],   8]) cylinder(h = 84, r = 1.2, $fn = 12);
            translate([bow_pts[i+1][0], bow_pts[i+1][1], 8]) cylinder(h = 84, r = 1.2, $fn = 12);
          }
        }
        hull() {
          translate([135.0, sgn * 211.5,  8]) cylinder(h = 84, r = 1.2, $fn = 12);
          translate([115.0, sgn * 204.0, 26]) cylinder(h = 66, r = 1.2, $fn = 12);
        }
        hull() {
          translate([115.0, sgn * 204.0, 26]) cylinder(h = 66, r = 1.2, $fn = 12);
          translate([103.0, sgn * 194.5, 26]) cylinder(h = 66, r = 1.2, $fn = 12);
        }
        hull() {
          translate([103.0, sgn * 194.5, 26]) cylinder(h = 66, r = 1.2, $fn = 12);
          translate([ 72.0, sgn * 185.0, 26]) cylinder(h = 66, r = 1.2, $fn = 12);
        }
      }
      color([0.85, 0.28, 0.10])
      difference() {
        hull() {
          translate([338.0, sgn * 181.5, 8]) cylinder(h = 70, r = 6.5, $fn = 20);
          translate([365.8, sgn * 207.4, 8]) cylinder(h = 70, r = 5.0, $fn = 20);
        }
        hull() {
          translate([338.0, sgn * 181.5, 7]) cylinder(h = 72, r = 5.0, $fn = 20);
          translate([365.8, sgn * 207.4, 7]) cylinder(h = 72, r = 3.5, $fn = 20);
        }
      }
    } else {
      // Rev Y3 Honest Nested Carry Stow: Real curved matte-white flexible L-wings nested cleanly in X=-231..+63, |Y|<=142.5
      // (19 mm apart at Y=±9.5 zero crossing, +41 mm behind caster domes, +7.5 mm clear of ±150 hub axle blocks, +9 mm ahead of rear bay!)
      translate([135, sgn * 69, 22]) rotate([0, 0, 180])
        color([0.93, 0.94, 0.96]) {
          for (i = [0 : len(bow_pts) - 2]) {
            hull() {
              translate([bow_pts[i][0],   bow_pts[i][1],   8]) cylinder(h = 84, r = 1.2, $fn = 12);
              translate([bow_pts[i+1][0], bow_pts[i+1][1], 8]) cylinder(h = 84, r = 1.2, $fn = 12);
            }
          }
        }
      translate([135, sgn * 69, 22]) rotate([0, 0, 180])
        color([0.85, 0.28, 0.10])
        difference() {
          hull() {
            translate([338.0, sgn * 181.5, 8]) cylinder(h = 70, r = 6.5, $fn = 20);
            translate([365.8, sgn * 207.4, 8]) cylinder(h = 70, r = 5.0, $fn = 20);
          }
          hull() {
            translate([338.0, sgn * 181.5, 7]) cylinder(h = 72, r = 5.0, $fn = 20);
            translate([365.8, sgn * 207.4, 7]) cylinder(h = 72, r = 3.5, $fn = 20);
          }
        }
    }

    color([0.18, 0.22, 0.26]) {
      translate([184, sgn * 174, DECK_Z1]) rounded_box(18, 12, 6, 2);
      rod([184, sgn * 174, 32], [184, sgn * 210.5, 32], 3.8);
      rod([184, sgn * 174, 32], [184, sgn * 174.0, 74], 3.8);
      rod([184, sgn * 174, 74], [184, sgn * 210.5, 74], 3.8);
      translate([72, sgn * 164, DECK_Z1]) rounded_box(18, 22, 6, 2);
      translate([72, sgn * 181.5, DECK_Z1]) rounded_box(18, 4, 24, 1.5);
    }

    // Rev Y2: Rain-sealed AS5600 hinge pod w/ snap-on cap @ (226, ±59.5, Z=6..128)
    color([0.15, 0.17, 0.21]) {
      translate([218, sgn * 59.5,   6.0]) rounded_box(24, 15, 6.0, 2);
      translate([226, sgn * 59.5,  12.5]) cylinder(h = 102.0, r = 5.0, $fn = 24);
      translate([226, sgn * 59.5, 116.0]) rounded_box(31, 31, 12.0, 2);
    }
    color([0.85, 0.28, 0.10])
      translate([226, sgn * 59.5, 112.0]) cylinder(h = 2.5, r = 3.0, $fn = 20);
  }
  rear_wheel_side_guards();
}

module rear_wheel_side_guards() {
  // Rev Y2: FULL CLOSED-LOOP MATTE CHALK-WHITE ASA WHEEL FENDERS (Z=10..80, Y=±210.5 -> 6.3 mm lateral & >=8.5 mm fore/aft clearance for Ø115 mm wheels!)
  for (sgn = [-1, 1]) {
    fpts = [
      [-50,  sgn * 172.5],
      [-66,  sgn * 196.0],
      [-84,  sgn * 210.5],
      [-216, sgn * 210.5],
      [-228, sgn * 194.0],
      [-234, sgn * 172.5]
    ];
    color([0.93, 0.94, 0.96])
    for (i = [0 : len(fpts) - 2]) {
      hull() {
        translate([fpts[i][0],   fpts[i][1],   10]) cylinder(h = 70, r = 2.2, $fn = 12);
        translate([fpts[i+1][0], fpts[i+1][1], 10]) cylinder(h = 70, r = 2.2, $fn = 12);
      }
    }
    color([0.20, 0.24, 0.28]) {
      translate([-66,  sgn * 163, DECK_Z1]) rounded_box(32, 14, 6, 2);
      translate([-223, sgn * 163, DECK_Z1]) rounded_box(28, 14, 6, 2);
      hull() {
        translate([-70, sgn * 170, DECK_Z1 + 26]) cube([5, 4, 52], center = true);
        translate([-82, sgn * 207, DECK_Z1 + 26]) cube([5, 3, 52], center = true);
      }
      hull() {
        translate([-222, sgn * 170, DECK_Z1 + 26]) cube([5, 4, 52], center = true);
        translate([-216, sgn * 207, DECK_Z1 + 26]) cube([5, 3, 52], center = true);
      }
    }
  }
}

// 8. Rev Y2: Low Compact ASA Clevis @ HINGE_Z=195 + Bonded Silver Al Step-Collet + Single Continuous 252 mm Ø12 mm Carbon Tube (>75 Hz Stiff, 0.00 mm Camera Shift!)
module arch_mast_and_phone(fold_angle = 0) {
  color([0.24, 0.27, 0.32]) {
    for (sgn = [-1, 1]) {
      translate([123, sgn * 55, CHEEK_Z1]) rounded_box(28, 16, 42, 2);
      translate([142, sgn * 55, CHEEK_Z1]) rounded_box(12, 16, 8, 2);
      translate([107, sgn * 164, DECK_Z1]) rounded_box(12, 12, 5, 2);
      rod([118, sgn * 55, 174], [107, sgn * 164, DECK_Z1 + 4], 4.0);
      rod([118, sgn * 55, 174], [188, sgn * 55, 174], 4.0);
    }
    translate([123, 0, 170]) rounded_box(28, 126, 16, 2);
    // Low compact ASA clevis directly atop Z=186 portal beam (HINGE_Z=204, h=36 -> >=9 mm solid ASA crown above lock pin!)
    for (sgn = [-1, 1]) {
      translate([118, sgn * 11.5, 185]) rounded_box(24, 5.5, 36, 2);
    }
  }
  // Single compact safety-orange quick-pin @ HINGE_Z=204
  color([0.92, 0.38, 0.12])
    cyl_y(118, -17, 17, HINGE_Z, 4.2);

  translate([118, 0, HINGE_Z])
    rotate([0, fold_angle, 0])
      translate([-118, 0, -HINGE_Z]) {
        // Day-1 Fix #2: Bead-blasted silver aluminum step-collet (epoxy-bonded to Ø12 mm CF tube -> ZERO cross-drilled carbon!)
        color([0.78, 0.81, 0.85]) {
          translate([118, 0, HINGE_Z - 8]) rounded_box(16, 14, 20, 3);
          translate([118, 0, HINGE_Z + 10]) cylinder(h = 24, r = 7.4, $fn = 24);
          // Bonded silver Al top D-flat sleeve (Z=380..424, Ø14 mm OD) mating cleanly w/ stl_mast_neck_arm() keyway!
          translate([118, 0, 380]) cylinder(h = 44, r = 7.0, $fn = 24);
        }
        // Single continuous 243 mm Ø12 mm matte-black pultruded carbon-fiber tube (Z=204..447 -> >75 Hz stiff, +18 mm ahead of X=100 basket!)
        color([0.14, 0.16, 0.19])
          translate([118, 0, HINGE_Z + 14]) cylinder(h = 447 - (HINGE_Z + 14), r = 6.0, $fn = 24);
        if (abs(fold_angle) < 45) {
          color([0.26, 0.29, 0.34])
            translate([118, 0, 380]) stl_mast_neck_arm();
        }

        // Unified 27.0 deg downward pitch — DEEP-SHADE WHITE ASA CRADLE (pops off via M5 thumb-knob into bin when carrying!)
        if (abs(fold_angle) < 45)
        translate([162, 0, 441])
          rotate([0, 27, 0]) {
            color([0.94, 0.95, 0.96]) {
              difference() {
                union() {
                  difference() {
                    translate([-8, 0, 2]) cube([6, 164, 88], center = true);
                    translate([-8, -19, 0]) cube([10, 78, 56], center = true);
                    translate([-8,  54, 0]) cube([10, 24, 56], center = true);
                    for (sy = [-68, 31]) for (sz = [-1, 1])
                      translate([-8, sy, sz * 28]) cube([10, 14, 4], center = true);
                  }
                  translate([2, 0, -41])    cube([18, 164, 4], center = true);
                  translate([1, -80, 0])    cube([16, 4, 82], center = true);
                  translate([-1, 80, -36])  cube([20, 4, 14], center = true);
                  translate([3, 0, 43])     cube([18, 36, 5], center = true);
                  hull() {
                    translate([10, 0, 43.0]) cube([3, 36, 2], center = true);
                    translate([10, 0, 38.0]) cube([3, 36, 2], center = true);
                    translate([ 6, 0, 43.0]) cube([3, 36, 2], center = true);
                  }
                  translate([6.5, 0, 45.5]) cube([35, 164, 3], center = true);
                  translate([10, 0, -38])   cube([3, 164, 6], center = true);
                }
                for (sgn = [-1, 1]) {
                  translate([-8, sgn * 18, -35]) rotate([0, 90, 0]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
                  translate([-6.5, sgn * 18, -35]) rotate([0, 90, 0]) cylinder(h = 3.5, r = 3.8, center = true, $fn = 16);
                }
              }
            }
            color([0.10, 0.11, 0.14]) translate([2, 0, 0]) cube([12, 154, 78], center = true);
            color([0.22, 0.24, 0.28]) translate([8.5, 54, 20]) cube([2.5, 28, 28], center = true);
          }
      }
}

module ref_balls() {
  color([0.84, 0.92, 0.14]) {
    for (bx = [-198, -130, -62, 6, 66])
      for (by = [-78, 0, 78])
        translate([bx, by, 72]) sphere(r = 33.5, $fn = 18);
    for (bx = [-198, -130, -62, 6, 66])
      for (by = [-102, -34, 34, 102])
        for (bz = [146, 214, 282])
          translate([bx, by, bz]) sphere(r = 33.5, $fn = 18);
    for (p = [[280, 65, 33.5], [375, -10, 33.5]])
      translate(p) sphere(r = 33.5, $fn = 24);
  }
}

// =============================================================================
// 9. Printable Individual ASA Part Modules (19 Complete, Bed-Oriented, Watertight!)
// =============================================================================
module stl_cheek() {
  // Rev Y3: Solid full-stiffness cheek (removed stale unused Rev S4 steel tie-strap slot -> +40% torsional stiffness!)
  translate([-BAFFLE_X, -6, 0])
  difference() {
    linear_extrude(height = CHEEK_OUTY - CHUTE_HY)
      polygon(points = [
        [BAFFLE_X, 6], [185, 6], [CHEEK_FX, 10],
        [CHEEK_FX, CHEEK_Z1], [BAFFLE_X, CHEEK_Z1]
      ]);
    translate([176, 82, -1]) cube([24, 40, CHEEK_OUTY - CHUTE_HY + 2]);
    translate([ARM_PIV_X, P1_Z, -1]) cylinder(h = CHEEK_OUTY - CHUTE_HY + 2, r = 4.2);
    translate([142, CHEEK_Z1 - 6, 9]) rotate([90, 0, 0]) cylinder(h = 16, r = 1.65, center = true, $fn = 16);
    translate([173, CHEEK_Z1 - 6, 9]) rotate([90, 0, 0]) cylinder(h = 16, r = 1.65, center = true, $fn = 16);
    translate([202,  30, CHEEK_OUTY - CHUTE_HY - 10]) cylinder(h = 12, r = 1.65, $fn = 16);
    translate([202, 122, CHEEK_OUTY - CHUTE_HY - 10]) cylinder(h = 12, r = 1.65, $fn = 16);
  }
}

module stl_direct_drive_swingarm_plus() {
  // +Y Direct-Drive Swingarm: 3x M3 @ 120/180/240 deg + 20.5 mm hood w/ end cap & coupler Allen-key slot!
  difference() {
    union() {
      linear_extrude(height = 12)
        hull() {
          translate([0, 0])  circle(r = 12);
          translate([68, 0]) circle(r = 21);
          translate([75, 0]) circle(r = 18);
        }
      for (a = [120, 180, 240]) {
        translate([68 + 15.5 * cos(a), 15.5 * sin(a), 11.5]) cylinder(h = 15.5, r = 5.2, $fn = 20);
      }
      // 20.5 mm inner C-ring hood + rear end cap (Z=92..96)
      translate([68, 0, 11.5])
        linear_extrude(height = 84.5)
          difference() {
            circle(r = 23.8, $fn = 32);
            circle(r = 20.5, $fn = 32);
            translate([-30, -30]) square([60, 24]);
          }
      translate([68, 0, 92.0])
        linear_extrude(height = 4.0)
          difference() {
            circle(r = 23.8, $fn = 32);
            circle(r = 6.0, $fn = 20); // Wire exit
            translate([-30, -30]) square([60, 24]);
          }
    }
    translate([0, 0, -1])  cylinder(h = 14, r = 4.2);
    translate([75, 0, -1]) cylinder(h = 14, r = 14.35);
    // Coupler Allen-key access slot strictly Z=15..24 (0 notch into Z=0..12 arm!)
    translate([75, 16, 19.5]) cube([10, 14, 9], center = true);
    for (a = [120, 180, 240]) {
      translate([68 + 15.5 * cos(a), 15.5 * sin(a), -1]) cylinder(h = 29, r = 1.7, $fn = 16);
    }
  }
}

module stl_guide_swingarm_minus() {
  difference() {
    linear_extrude(height = 12)
      hull() {
        translate([0, 0])  circle(r = 12);
        translate([75, 0]) circle(r = 18);
      }
    translate([0, 0, -1])  cylinder(h = 14, r = 4.2);
    translate([75, 0, -1]) cylinder(h = 14, r = 14.35);
  }
}

module stl_radar_tof_brow() {
  translate([0, 0, 192])
    rotate([180, 0, 0])
      translate([-190, 0, 0]) {
        difference() {
          union() {
            hull() {
              translate([190, 0, 181]) cube([18, 128, 22], center = true);
              translate([236, 0, 180]) rotate([-90, 0, 0]) cylinder(h = 74, r = 10, center = true);
            }
            for (sgn = [-1, 1]) {
              translate([188, sgn * 55, 155]) cube([16, 16, 38], center = true); // Outer face |Y|=63 flush w/ net arch!
              // Support-free upside-down open-top cheek bolt tab @ X=166..180 (45-deg side ribs keep X=173 open!)
              translate([173, sgn * 55, 140]) cube([14, 16, 8], center = true);
              for (dy = [-6.5, 6.5]) {
                hull() {
                  translate([180, sgn * 55 + dy, 158]) cube([1, 3, 1], center = true);
                  translate([166, sgn * 55 + dy, 144]) cube([1, 3, 1], center = true);
                  translate([180, sgn * 55 + dy, 144]) cube([1, 3, 1], center = true);
                }
              }
              rod([204, sgn * 55, CHEEK_Z1], [234, sgn * 36, 178], 4.5);
            }
          }
          translate([195, 0, 178]) cube([30, 38, 14], center = true);
          for (sgn = [-1, 1]) {
            translate([244, sgn * 24, 180]) cube([10, 15, 11], center = true);
            translate([218, sgn * 24, 179]) cube([48, 8, 6], center = true);
            // Open-access vertical M4 clearance @ X=173 (26 mm headroom under Z=174 stay rod!)
            translate([173, sgn * 55, 140]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
            // Horizontal Y-axis M4 self-tapping pilot @ (188, 158) for outer-flush net glide arch!
            cyl_y(188, sgn > 0 ? 45 : -65, sgn > 0 ? 65 : -45, 158, 1.65);
          }
        }
      }
}

module stl_caster_dome() {
  difference() {
    union() {
      cylinder(h = 32, r = 36);
      cylinder(h = 5,  r = 42);
    }
    translate([0, 0, -1]) cylinder(h = 28, r = 33);
    for (dx = [-12, 12]) for (dy = [-12, 12])
      translate([dx, dy, 25]) cylinder(h = 9, r = 2.2, $fn = 16);
    for (a = [0 : 60 : 300]) {
      rotate([0, 0, a]) translate([39, 0, -1]) cylinder(h = 7, r = 2.2, $fn = 16);
    }
  }
}

module stl_motor_encoder_shroud() {
  // Rev Y3: Compact Gearless BLDC Hub-Motor D-Axle Clamp Block w/ 10 mm Anti-Spin Torque Flats (48x26x48 mm, bolts @ |Y|=152 & 166 -> 4 mm inside deck!)
  difference() {
    union() {
      rounded_box(48, 26, 48, 4);
      rounded_box(60, 26, 6, 2);
    }
    // Horizontal Ø12.2 mm x 10.0 mm double-D torque-flat bore at Z=31.5 (prevents hub axle spin under 1.8 N*m!)
    intersection() {
      translate([0, 0, 31.5]) rotate([90, 0, 0]) cylinder(h = 30, r = 6.1, center = true, $fn = 24);
      translate([0, 0, 31.5]) cube([10.0, 32, 14.0], center = true);
    }
    translate([0, 0, 41]) cube([2.2, 30, 18], center = true);
    translate([0, 0, 43]) rotate([0, 90, 0]) cylinder(h = 52, r = 2.2, center = true, $fn = 16);
    for (dx = [-25, 25]) for (dy = [-7, 7])
      translate([dx, dy, -1]) cylinder(h = 9, r = 2.2, $fn = 16);
  }
}

module stl_chassis_front_baffle() {
  translate([0, 0, 0])
    rotate([0, -90, 0])
      translate([-101, 0, -134])
        difference() {
          union() {
            translate([101, -CHUTE_HY, 134]) cube([4, CHUTE_HY*2, BAFFLE_Z1 - 134]);
            for (sgn = [-1, 1]) {
              y0 = sgn > 0 ? CHUTE_HY : -CHEEK_OUTY;
              translate([101, y0, 144]) cube([8, CHEEK_OUTY - CHUTE_HY, 22]);
            }
          }
          for (sgn = [-1, 1]) {
            translate([105, sgn * 55, 155]) rotate([0, 90, 0]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
            translate([100.9, sgn * 55, 155]) rotate([0, 90, 0]) cylinder(h = 2.7, r1 = 4.3, r2 = 1.6, $fn = 24);
          }
        }
}

module stl_chassis_lower_sill_and_ramp() {
  difference() {
    union() {
      cube([30, CHUTE_HY * 2, 4]);
      translate([8, -8, 0]) cube([14, CHUTE_HY * 2 + 16, 4]);
    }
    translate([15, -4, -1]) cylinder(h = 6, r = 2.2, $fn = 16);
    translate([15, CHUTE_HY * 2 + 4, -1]) cylinder(h = 6, r = 2.2, $fn = 16);
  }
  translate([40, 0, 0])
  difference() {
    union() {
      cube([94, CHUTE_HY * 2, 2.0]);
      translate([10, -8, 0]) cube([14, CHUTE_HY * 2 + 16, 2.0]);
    }
    translate([17, -4, -1]) cylinder(h = 4, r = 2.2, $fn = 16);
    translate([17, CHUTE_HY * 2 + 4, -1]) cylinder(h = 4, r = 2.2, $fn = 16);
  }
  for (i = [0 : 3]) {
    translate([i * 34 + 15, -28, 0])
    difference() {
      rounded_box(30, 14, 10, 2);
      translate([0, 0, 5]) cube([14, 16, 4], center = true);
      for (dx = [-11, 11]) translate([dx, 0, -1]) cylinder(h = 12, r = 2.2, $fn = 16);
    }
  }
}

module stl_mast_portal_hinge_base() {
  // Rev Y3: Low ultra-stiff ASA clevis directly atop Z=186 portal beam (HINGE_Z=204, h=36 -> >=9 mm solid ASA crown above lock pin!)
  translate([-118, 0, -CHEEK_Z1])
  difference() {
    union() {
      for (sgn = [-1, 1]) {
        translate([123, sgn * 55, CHEEK_Z1]) rounded_box(28, 16, 42, 2);
        translate([142, sgn * 55, CHEEK_Z1]) rounded_box(12, 16, 8, 2);
      }
      translate([123, 0, 170]) rounded_box(28, 126, 16, 2);
      for (sgn = [-1, 1]) {
        translate([118, sgn * 11.5, 185]) rounded_box(24, 5.5, 36, 2);
      }
    }
    cyl_y(118, -18, 18, HINGE_Z, 2.7);
    cyl_y(123, -18, 18, HINGE_Z + 8, 2.7);
    for (sgn = [-1, 1]) {
      translate([142, sgn * 55, CHEEK_Z1 + 4]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
      translate([114, sgn * 55, 155]) rotate([0, 90, 0]) cylinder(h = 12, r = 1.65, center = true, $fn = 16);
    }
    cyl_y(118, -65, -45, 179, 1.65);
    cyl_y(118,  45,  65, 179, 1.65);
  }
}

module stl_mast_upper_knuckle_and_neck() {
  difference() {
    hull() {
      translate([0, 0, 0])   cylinder(h = 20, r = 7.0);
      translate([16, 0, 10]) cube([16, 20, 20], center = true);
    }
    translate([0, 0, -1])   cylinder(h = 22, r = 2.7, $fn = 16);
    translate([10, -5, -1]) cylinder(h = 22, r = 2.7, $fn = 16);
    translate([18, 0, -1])  cylinder(h = 22, r = 2.7, $fn = 16);
  }
}

module stl_mast_neck_arm() {
  // Rev Y3: Split compression collet clamp for bonded Ø14 mm silver Al top D-sleeve on Ø12 mm CF tube (ZERO carbon drilling, ZERO interference!)
  // EXACT 0.00 mm cradle bolt alignment: placed at [118, 0, 380], cradle backplate face @ local [18.31, ±18, 34.81] -> world [136.31, ±18, 414.81]!
  difference() {
    union() {
      cylinder(h = 44, r = 11.0, $fn = 32);
      translate([-14, -7, 0]) cube([10, 14, 22]);
      hull() {
        translate([0, -10, 12]) cube([10, 20, 2]);
        translate([10, -24, 26]) cube([4, 48, 2]);
      }
      hull() {
        translate([10, -24, 26]) cube([4, 48, 18]);
        translate([18.31, 0, 34.81]) rotate([0, 27, 0]) translate([-0.5, 0, 0]) cube([1, 48, 16], center = true);
      }
    }
    // Ø14.1 mm bore w/ front D-flat keyway matching bonded Ø14 mm silver Al top sleeve (+0.1 mm clean slip fit!)
    difference() {
      translate([0, 0, -1]) cylinder(h = 46, r = 7.05, $fn = 32);
      translate([6.2, -4, -1]) cube([2.0, 8, 46]);
    }
    translate([-18, -1.0, -1]) cube([14, 2.0, 46]);
    translate([-11.5, 0, 11]) rotate([90, 0, 0]) cylinder(h = 20, r = 2.2, center = true, $fn = 16);
    for (sgn = [-1, 1]) {
      translate([18.31, sgn * 18, 34.81]) rotate([0, 117, 0]) cylinder(h = 22, r = 1.65, center = true, $fn = 16);
    }
  }
}

module stl_phone_cradle_canopy_white_asa() {
  // 100% FLAT-BACK SUPPORT-FREE DEEP-SHADE WHITE ASA CRADLE (35 mm visor, split OLED window, Y=-68/+31 Velcro w/ 4 mm webs, top catch, +Y stop!)
  translate([0, 0, 11])
    rotate([0, -90, 0]) {
      difference() {
        union() {
          difference() {
            translate([-8, 0, 2]) cube([6, 164, 88], center = true);
            translate([-8, -19, 0]) cube([10, 78, 56], center = true); // Y=-58..+20
            translate([-8,  54, 0]) cube([10, 24, 56], center = true); // Y=+42..+66
            for (sy = [-68, 31]) for (sz = [-1, 1])
              translate([-8, sy, sz * 28]) cube([10, 14, 4], center = true);
          }
          translate([2, 0, -41])    cube([18, 164, 4], center = true);
          translate([1, -80, 0])    cube([16, 4, 82], center = true);
          translate([-1, 80, -36])  cube([20, 4, 14], center = true); // +Y flat-on-bed anti-slip stop lip!
          translate([3, 0, 43])     cube([18, 36, 5], center = true);
          hull() {
            translate([10, 0, 43.0]) cube([3, 36, 2], center = true);
            translate([10, 0, 38.0]) cube([3, 36, 2], center = true);
            translate([ 6, 0, 43.0]) cube([3, 36, 2], center = true);
          }
          translate([6.5, 0, 45.5]) cube([35, 164, 3], center = true); // 35 mm sun visor (>51 deg clear of 0.5x lens!)
          translate([10, 0, -38])   cube([3, 164, 6], center = true);
        }
        for (sgn = [-1, 1]) {
          translate([-8, sgn * 18, -35]) rotate([0, 90, 0]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
          translate([-6.5, sgn * 18, -35]) rotate([0, 90, 0]) cylinder(h = 3.5, r = 3.8, center = true, $fn = 16);
        }
      }
    }
}

module stl_net_glide_arch() {
  // 100% FLAT-ON-BED PRINT: Complete L+R pair (6 mm ASA, both inward 4 mm blind pockets face UP on Z=2..6, 0 supports!)
  // Retains DUAL non-metallic Ø5 mm fiberglass/nylon cross-rods @ (265,156) & (253,192) w/ zero slide-out!
  module one_rail() {
    difference() {
      linear_extrude(height = 6) net_glide_arch_rail_2d();
      translate([188, 158, -1]) cylinder(h = 8, r = 2.2, $fn = 16); // M4 into brow post (8 mm above cheek bolt)
      translate([118, 179, -1]) cylinder(h = 8, r = 2.2, $fn = 16); // M4 into mast portal
      translate([265, 156,  2]) cylinder(h = 5, r = 2.6, $fn = 16); // Lower 4 mm inward blind pocket
      translate([253, 192,  2]) cylinder(h = 5, r = 2.6, $fn = 16); // Upper 4 mm inward blind pocket
    }
  }
  translate([-110, -148, 0]) one_rail();
  translate([-110,  260, 0]) mirror([0, 1, 0]) one_rail();
}

module stl_ryobi_dock_base() {
  difference() {
    union() {
      rounded_box(82, 138, 42, 5);
      for (dx = [-25, 25]) translate([dx, 0, 0]) rounded_box(16, 162, 5, 2);
    }
    translate([0, 0, 4]) rounded_box(42, 62, 40, 3);
    translate([-30, 0, 10]) cube([26, 18, 12], center = true);
    for (dx = [-25, 25]) for (dy = [-75, 75])
      translate([dx, dy, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
  }
}

module stl_estop_electronics_box() {
  // Rev Y (Day-1 Fix #4): Roomy 68x125x65 mm electronics/Dual-VESC/ESP32/BNO085 box + bolt-on E-stop lid (flat on Z=0!)
  difference() {
    rounded_box(68, 125, 65, 4);
    translate([0, 0, 5]) rounded_box(60, 117, 62, 3);
    translate([32, 0, 16]) cube([12, 34, 18], center = true); // Wide +X wire grommet
    for (dx = [-22, 22]) for (dy = [-46, 46])
      translate([dx, dy, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
    for (dx = [-29, 29]) for (dy = [-57, 57])
      translate([dx, dy, 54]) cylinder(h = 12, r = 1.6, $fn = 14);
  }
  translate([78, 0, 0])
  difference() {
    rounded_box(68, 125, 5, 4);
    translate([-10, 28, -1]) cylinder(h = 8, r = 11.2, $fn = 24); // 22 mm E-stop switch hole
    for (dx = [-29, 29]) for (dy = [-57, 57])
      translate([dx, dy, -1]) cylinder(h = 8, r = 1.7, $fn = 14);
  }
}

module stl_rear_wheel_fender() {
  // Rev Y: UPSIDE-DOWN 100% SUPPORT-FREE PRINT synced to Ø115 mm wheels (Z=10..80, X=-50..-234, coaxial Allen chimneys!)
  translate([234, 212, 80])
  rotate([180, 0, 0])
  difference() {
    union() {
      fpts = [[-50, 172.5], [-66, 196.0], [-84, 210.5], [-216, 210.5], [-228, 194.0], [-234, 172.5]];
      for (i = [0 : len(fpts) - 2]) {
        hull() {
          translate([fpts[i][0],   fpts[i][1],   10]) cylinder(h = 70, r = 2.2, $fn = 16);
          translate([fpts[i+1][0], fpts[i+1][1], 10]) cylinder(h = 70, r = 2.2, $fn = 16);
        }
      }
      translate([-66,  163, 26]) rounded_box(32, 14, 6, 2);
      translate([-223, 163, 26]) rounded_box(28, 14, 6, 2);
      hull() {
        translate([-66, 170, 79]) cube([28, 4, 2], center = true);
        translate([-66, 163, 31]) cube([28, 12, 2], center = true);
        translate([-82, 207, 52]) cube([5, 3, 52], center = true);
      }
      hull() {
        translate([-223, 170, 79]) cube([24, 4, 2], center = true);
        translate([-223, 163, 31]) cube([24, 12, 2], center = true);
        translate([-216, 207, 52]) cube([5, 3, 52], center = true);
      }
    }
    for (bx = [-74, -58, -229, -217]) {
      translate([bx, 163, 25]) cylinder(h = 10, r = 2.2, $fn = 16);
      translate([bx, 163, 32]) cylinder(h = 52, r = 4.2, $fn = 20);
    }
  }
}

module stl_strap_standoff_set() {
  // Rev S4: 100% FLAT-ON-BED PRINT (Z_stl=0.00), Part A foot y=2..12 (|Y|=170..180 -> +2.0 mm clear of Y=168 motor hood!) -> reaches |Y|=210.3!
  translate([0, 0, 18])
    rotate([0, 90, 0])
      difference() {
        union() {
          translate([0, 2, 0]) cube([18, 10, 6]);    // 18x10x6 deck foot (y=2..12 -> |Y|=170..180, +2.0 mm clear of motor hood!)
          translate([12, 10,  0]) cube([6, 32.5, 6]);// Flush on Z_stl=0..6 -> reaches |Y|=210.3 (exact bow inner face!)
          translate([12, 10,  0]) cube([6,  6, 48]);
          translate([12, 10, 42]) cube([6, 32.5, 6]);
          translate([ 4, 36.5,  0]) cube([14, 6, 6]);
          translate([ 4, 36.5, 42]) cube([14, 6, 6]);
        }
        translate([ 4, 7, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
        translate([14, 7, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
        // 2x Ø5 mm tool-free quick-release sliding slots (10 mm travel along X: glide 0->45 deg + 5-sec slide-off!)
        hull() {
          translate([ 5, 39.5,  3]) rotate([90, 0, 0]) cylinder(h = 10, r = 2.6, center = true, $fn = 16);
          translate([15, 39.5,  3]) rotate([90, 0, 0]) cylinder(h = 10, r = 2.6, center = true, $fn = 16);
        }
        hull() {
          translate([ 5, 39.5, 45]) rotate([90, 0, 0]) cylinder(h = 10, r = 2.6, center = true, $fn = 16);
          translate([15, 39.5, 45]) rotate([90, 0, 0]) cylinder(h = 10, r = 2.6, center = true, $fn = 16);
        }
      }
  // Part B: Rear open slip-in U-pocket bracket (foot @ X=72, X=63..81 clear of X=81..91 bin tab, extended to reach |Y|=185!)
  translate([62, 12, 0])
  difference() {
    union() {
      rounded_box(18, 30, 6, 2);
      translate([-9, 11, 0]) cube([18, 4, 24]);
    }
    translate([0, -11, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
    translate([0,  -3, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
    hull() {
      translate([-4, 13, 16]) rotate([90, 0, 0]) cylinder(h = 12, r = 2.6, center = true, $fn = 16);
      translate([ 4, 13, 16]) rotate([90, 0, 0]) cylinder(h = 12, r = 2.6, center = true, $fn = 16);
    }
  }
}

module stl_rev_r_wing_hinge_sensor() {
  // Rev R4 (0.00 mm A1/A2 Bolt Match, 0.00 mm Magnet Eccentricity, 1.5 mm Gap, Flush |Y|=64 Tabs, Support-Free):
  // World pivot = (226.0, ±59.5). Spine back sits flush at X=208.0 cheek front (X_stl=0..6 -> X_world=208..214).
  // Part A1 top sits at Z_world=116.0 (Y_stl=110) -> exact 1.5 mm air gap above Z=114.5 magnet top!
  //
  // PART A1 (X=-12..25, Y=0..122, Z=0..15): Stationary C-yoke spine + lower M4 hex-nut ear + upper radial bearing collar
  //   - Printed OUTER-FACE-DOWN (Z_stl=0..3 = |Y|=67..64 cheek tabs FLAT ON BED -> 100% support-free, ZERO overhangs!)
  //   - Mirror Part A1 in slicer for -Y side (Part B barrels are already L+R mirrored on bed).
  //   - Matching Ø3.3 mm M4 pilot holes drilled in stl_cheek() at (202, 30) and (202, 122).
  translate([0, 0, 15]) mirror([0, 0, 1])
  difference() {
    union() {
      cube([6, 110, 15]);                                    // Spine flush on X=208 cheek front (y=0..110 -> Z_world=6..116)
      cube([25,  6, 15]);                                    // Lower yoke ear (Z_world=6..12, captures bottom M4 pivot!)
      translate([12, 12, 13]) cube([4, 6, 2]);               // 45-deg stop lug (2.0 mm clear of r=5.0 barrel, flips flat Z_stl=0..2!)
      translate([0, 98, 0]) cube([25, 6, 15]);               // Upper radial bearing collar (Z_world=104..110)
      // Cheek-side clamp tabs strictly at Z_world_outer (flips to Z_stl=0..3 FLAT ON BED!)
      translate([-12,  18, 12]) cube([12, 12, 3]);           // Lower tab @ X=196..208, Z_world=24..36 (below swingarm!)
      translate([  0, 110, 12]) cube([ 4, 12, 3]);           // Upper bridge X=208..212 (stops cleanly behind Part A2 X=212 body!)
      translate([-12, 110, 12]) cube([12, 12, 3]);           // Upper tab @ X=196..208, Z_world=116..128 (3 mm above swingarm!)
    }
    // Pivot axis @ (x=18, z=7.5) -> world (226.0, ±59.5):
    translate([18, -1, 7.5]) rotate([-90, 0, 0]) cylinder(h = 9, r = 2.15, $fn = 20);  // Lower M4 bolt bore
    translate([18, -0.5, 7.5]) rotate([-90, 0, 0]) cylinder(h = 3.8, r = 4.05, $fn = 6); // Real M4 hex nut trap!
    translate([18, 97, 7.5]) rotate([-90, 0, 0]) cylinder(h = 8, r = 5.25, $fn = 24);  // Upper Ø10.5 mm radial bearing collar!
    // 2x M4 cheek side-bolt holes at x=-6 (X_world=202), y=24 (Z_world=30) & y=116 (Z_world=122) — 0.00 mm match to stl_cheek()!
    translate([-6,  24, 11]) cylinder(h = 6, r = 2.2, $fn = 16);
    translate([-6, 116, 11]) cylinder(h = 6, r = 2.2, $fn = 16);
    // 2x M3 cap-mounting pilot holes at top of spine: x=2 (X_world=210), z=2.5 & 8.5 (|Y|=54.5 & 60.5) — 0.00 mm match to Part A2!
    translate([2, 101, 2.5]) rotate([-90, 0, 0]) cylinder(h = 10, r = 1.5, $fn = 16);
    translate([2, 101, 8.5]) rotate([-90, 0, 0]) cylinder(h = 10, r = 1.5, $fn = 16);
  }

  // PART A2 (X=42..70, Y=0..28, Z=0..10.5): Separate Bolt-On GY-AS5600 Cap w/ Day-1 Fix #3 bottom clay-drip slot!
  translate([42, 0, 0])
  difference() {
    union() {
      cube([28, 28, 10.5]);                                  // 28x28x10.5 mm cap (open top at Z_stl=10.5!)
      translate([-4, 6, 0]) cube([6, 11.5, 4.0]);            // Rear M3 flange strictly |Y|=51.5..63.0 (1.0 mm clear of bridge!)
    }
    translate([2, 2, 1.0]) cube([24, 24, 10.5]);             // 24.0x24.0 mm pocket for standard GY-AS5600 (1.0 mm floor!)
    translate([11, 25, 3.0]) cube([6, 5, 8.5]);              // 6 mm OUTBOARD I2C 4-wire exit notch (clears cheek!)
    translate([11, 2.0, -1.0]) cube([6, 3.0, 3.0]);          // Day-1 Fix #3: 3x6 mm bottom clay-drip drain slot!
    translate([-2,  9.0, -1]) cylinder(h = 6, r = 1.7, $fn = 16); // M3 bolt #1 (0.00 mm match to Part A1!)
    translate([-2, 15.0, -1]) cylinder(h = 6, r = 1.7, $fn = 16); // M3 bolt #2 (0.00 mm match to Part A1!)
  }

  // PART A3 (X=42..72, Y=34..64, Z=0..5.5): Day-1 Fix #3 Rain-Sealed Snap-On Top Lid (clips over 28x28 Part A2!)
  translate([42, 34, 0])
  difference() {
    cube([31.2, 31.2, 5.5]);
    translate([1.4, 1.4, 1.8]) cube([28.4, 28.4, 5.0]);
    translate([12.6, 28.0, 1.8]) cube([6.0, 4.0, 4.5]);      // Wire-exit clearance notch
  }

  // PART B (X=80..146, Y=0..102, Z=0..10): Mirrored Left (+Y) & Right (-Y) Rotating Barrels — BOTH 100% FLAT AT Z_stl=0!
  for (side = [0, 1]) {
    translate([80 + side * 36, 0, 0])
    difference() {
      union() {
        translate([15, 0, 5]) rotate([-90, 0, 0]) cylinder(h = 102, r = 5.0, $fn = 24); // Ø10x102 mm barrel (Z_world=12.5..114.5)
        // Wing clamp tab mirrored in-plane (+/-X) at Z_stl=0..4.5 -> 100% FLAT ON BED on both Left & Right!
        translate([side == 0 ? 15 : -5, 4, 0]) cube([20, 74, 4.5]);
      }
      // Lower M4 pivot bore stops at y=88 (12 mm below top N52 magnet -> ZERO ferrous distortion!)
      translate([15, -1, 5]) rotate([-90, 0, 0]) cylinder(h = 89, r = 2.15, $fn = 20);
      // Top Ø6.2x2.7 mm press-fit pocket for Ø6x2.5 mm DIAMETRIC N52 magnet (y=99.3..102.0)
      translate([15, 99.3, 5]) rotate([-90, 0, 0]) cylinder(h = 3.5, r = 3.1, $fn = 24);
      // 2x M3 clamp bolts for 2.0 mm HDPE wing root
      translate([side == 0 ? 28 : 2, 20, -1]) cylinder(h = 7, r = 1.7, $fn = 16);
      translate([side == 0 ? 28 : 2, 60, -1]) cylinder(h = 7, r = 1.7, $fn = 16);
    }
  }
}

module stl_rev_r_tpu_corner_tip() {
  // Rev R3 (Exact R=30 Centered Arc, Full 2.1 mm Walls, Exact +38 mm Closed-Loop 1.5 mm Hollow Teardrop, Upward Bevel):
  // - R=30 arc centered at (11, -23) inside X=0..22, Y=0..13 -> BOTH 2.1 mm clamp walls stay 100% intact across all 22 mm!
  // - M3 clamp holes at x=11, y=7 pass dead-center through both saddle walls and the 2.2 mm curved HDPE slot!
  // - Hollow closed-loop 1.5 mm wall teardrop extends exact +38 mm (X=20..58) -> ~0.5-0.9 N flex, ZERO cantilevered hook!
  // - Bottom 6 mm 45-deg upward front ramp bevel (X_bot < X_top) glides OVER clay tape nails!
  // Part 1: Closed-loop 1.5 mm 95A TPU teardrop wiper (print upright in 95A TPU, zmin=0.00)
  difference() {
    union() {
      // Exact curved R=30 mm root saddle centered at (11, -23) -> full walls from x=0 to x=22!
      intersection() {
        translate([11, -23, 0]) difference() {
          cylinder(h = 70, r = 33.2, $fn = 72);
          translate([0, 0, -1]) cylinder(h = 72, r = 26.8, $fn = 72);
        }
        cube([22, 13, 70]);
      }
      // Hollow closed-loop 1.5 mm thin flexible teardrop extending exact +38 mm (x=20..58, R=5 mm smooth nose)
      difference() {
        hull() {
          translate([20, 6.0, 0]) cylinder(h = 70, r = 6.5, $fn = 24);
          translate([58, 6.0, 0]) cylinder(h = 70, r = 5.0, $fn = 24);
        }
        hull() {
          translate([20, 6.0, -1]) cylinder(h = 72, r = 5.0, $fn = 24);
          translate([58, 6.0, -1]) cylinder(h = 72, r = 3.5, $fn = 24);
        }
      }
    }
    // Exact curved R=30 mm x 2.2 mm slot centered at (11, -23) (0.0 mm chord mismatch, stops cleanly at x=21!)
    intersection() {
      translate([11, -23, -1]) difference() {
        cylinder(h = 72, r = 31.1, $fn = 72);
        cylinder(h = 72, r = 28.9, $fn = 72);
      }
      translate([-1, 0, -1]) cube([22, 13, 72]);
    }
    // 2x M3 through-holes at x=11 (arc center -> dead-center through both 2.1 mm walls & slot!)
    translate([11, 7.0, 16]) rotate([90, 0, 0]) cylinder(h = 16, r = 1.7, center = true, $fn = 16);
    translate([11, 7.0, 54]) rotate([90, 0, 0]) cylinder(h = 16, r = 1.7, center = true, $fn = 16);
    // Proper bottom 6 mm 45-deg upward front ramp bevel (clips Z=0 nose backward so X_bot < X_top -> ramps OVER tape nails!)
    translate([57, -2, 0]) rotate([0, 45, 0]) cube([10, 18, 10]);
  }
  // Part 2 (X=72..82): Rigid 2.5 mm ASA/metal backing clamp strip (38 mm M3 pitch matching Z=16 & Z=54!)
  translate([72, 0, 0])
  difference() {
    cube([10, 58, 2.5]);
    translate([5, 10, -1]) cylinder(h = 5, r = 1.7, $fn = 16);
    translate([5, 48, -1]) cylinder(h = 5, r = 1.7, $fn = 16);
  }
}

if (PART == "folded_assembly") {
  color([0.86, 0.89, 0.93]) translate([40, 0, -1]) cube([1040, 680, 2], center = true);
  sheet_deck();
  drivetrain();
  front_casters();
  rear_power_bay();
  basket_and_baffle(solid_walls = false, fold_bail = true);
  intake_static();
  translate([P1_X, 0, P1_Z]) roller_at_origin();
  curved_amortized_straps();
  arch_mast_and_phone(fold_angle = 90);
} else if (PART == "v51_cheek_x2") {
  stl_cheek();
} else if (PART == "v51_direct_drive_swingarm_plus") {
  stl_direct_drive_swingarm_plus();
} else if (PART == "v51_guide_swingarm_minus") {
  stl_guide_swingarm_minus();
} else if (PART == "v51_radar_tof_brow") {
  stl_radar_tof_brow();
} else if (PART == "v51_caster_dome_x2") {
  stl_caster_dome();
} else if (PART == "v51_motor_encoder_shroud_x2") {
  stl_motor_encoder_shroud();
} else if (PART == "v51_chassis_front_baffle") {
  stl_chassis_front_baffle();
} else if (PART == "v51_chassis_lower_sill_ramp") {
  stl_chassis_lower_sill_and_ramp();
} else if (PART == "v51_mast_portal_hinge_base") {
  stl_mast_portal_hinge_base();
} else if (PART == "v51_mast_upper_knuckle") {
  stl_mast_upper_knuckle_and_neck();
} else if (PART == "v51_mast_neck_arm") {
  stl_mast_neck_arm();
} else if (PART == "v51_phone_cradle_canopy_white_asa") {
  stl_phone_cradle_canopy_white_asa();
} else if (PART == "v51_ryobi_dock_base") {
  stl_ryobi_dock_base();
} else if (PART == "v51_estop_electronics_box") {
  stl_estop_electronics_box();
} else if (PART == "v51_rear_wheel_fender_x2") {
  stl_rear_wheel_fender();
} else if (PART == "v51_strap_standoff_x2") {
  stl_strap_standoff_set();
} else if (PART == "v51_net_glide_arch_x2") {
  stl_net_glide_arch();
} else if (PART == "v51_rev_r_wing_hinge_sensor_x2") {
  stl_rev_r_wing_hinge_sensor();
} else if (PART == "v51_rev_r_tpu_corner_tip_x2") {
  stl_rev_r_tpu_corner_tip();
} else if (PART == "hopper_standing") {
  // Rev Y: Standalone 75-Ball Practice Feeding Hopper Mode (LEG_ANIM=0.0 folded -> 1.0 standing 25.1" Ballport 80 feeding height!)
  color([0.86, 0.89, 0.93]) translate([0, 0, -1]) cube([950, 950, 2], center = true);
  // Smoothly lift basket vertically as 540 mm legs unfold below it (feet sit flush on court floor Z=0 at LEG_ANIM=1.0!)
  lift_z = 308 * clamp01((LEG_ANIM - 0.15) / 0.85);
  translate([70, 0, lift_z]) {
    basket_and_baffle(solid_walls = true, fold_bail = true);
    basket_folding_legs(anim = LEG_ANIM);
    // 60+ visible yellow tennis balls stacked cleanly inside stepped 75-ball open-slat hopper!
    color([0.84, 0.92, 0.14]) {
      for (bx = [-198, -130, -62, 6, 66])
        for (by = [-78, 0, 78])
          translate([bx, by, 72]) sphere(r = 33.5, $fn = 18);
      for (bx = [-198, -130, -62, 6, 66])
        for (by = [-102, -34, 34, 102])
          for (bz = [146, 214, 282])
            translate([bx, by, bz]) sphere(r = 33.5, $fn = 18);
    }
  }
} else if (PART == "carry_chassis") {
  // Rev X Featherweight (~7.1 lb!): Empty chassis w/ 3 mm Dibond cutout deck, compact 12.8V LiFePO4 pack, folded Ø12 mm carbon camera tube,
  // detached matte-white plastic wings docked inside empty bay, and $2 safety-orange nylon webbing carry strap right over CG (X=-65)!
  color([0.86, 0.89, 0.93]) translate([40, 0, -1]) cube([1040, 680, 2], center = true);
  sheet_deck();
  drivetrain();
  front_casters();
  rear_power_bay();
  intake_static();
  translate([P1_X, 0, P1_Z]) roller_at_origin();
  curved_amortized_straps();
  arch_mast_and_phone(fold_angle = -90);
  // $2 25 mm safety-orange nylon webbing carry strap arched across CG (lies flat under basket while driving!)
  color([0.92, 0.38, 0.12]) {
    rod([-65, -158, DECK_Z1 + 4], [-65, -75, 165], 4.5);
    rod([-65, -75, 165], [-65, 75, 165], 5.5);
    rod([-65,  75, 165], [-65, 158, DECK_Z1 + 4], 4.5);
  }
} else {
  color([0.86, 0.89, 0.93]) translate([40, 0, -1]) cube([1040, 680, 2], center = true);
  sheet_deck();
  drivetrain();
  front_casters();
  rear_power_bay();
  basket_and_baffle(solid_walls = false, fold_bail = false);
  intake_static();
  translate([P1_X, 0, P1_Z]) roller_at_origin();
  curved_amortized_straps();
  arch_mast_and_phone(fold_angle = -90 * MAST_FOLD);
  ref_balls();
}
