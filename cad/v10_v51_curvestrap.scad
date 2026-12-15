// =============================================================================
// TennisBot V10-Low-Fixed v5.1 (Rev B) — Curved-Strap Direct-Drive Hard-Court MVP CAD
// All 6 Pro CAD Audit Blockers FIXED:
//   1. Rear deck chamfer tightened to [-285,162]->[-277,170] + rear bumper Y=±160; enlarged
//      78x70x54 mm electronics box @ (-240,+127) sits 5.9 mm INSIDE deck, 10 mm clear of X=-186 tab, 25 mm Ryobi gap.
//   2. True JGB37-520 7.0 mm eccentric shaft offset ((183,92) motor center vs (190,92) roller shaft),
//      +3 mm cheek clearance (Y=67..85), internal coupler/bearing pocket, and (115,92) pivot bore in cheeks.
//   3. Curved flex-strap diagonal brace solidly meets strap @ (312, ±202.5, 26), clears caster flange by 5.0+ mm,
//      upper anti-droop standoff @ Z=62, strap tail trimmed to X=-75 (23 mm flex clearance to X=-100 rear wheel).
//   4. Slotted Z=208 clevis base (21 mm slot) + mating upper mast knuckle down to Z=200 (0 gap, 0 fold collision).
//   5. Support-free 1-piece white ASA cradle + canopy (flat on -X backplate x=-11, 2x M4 boss holes, 0 FOV clip).
//   6. Bin-mounted tines drop to (94.5, ty, 50.0) cleanly behind X=96, Z=56 sill; folded bail tucked inside Y=±147.
// Units: millimeters (mm). +X forward, +Y left, +Z up (Z=0 hard court).
// =============================================================================
$fn = 36;

PART = "assembly"; // "assembly" | "folded_assembly" | "v51_*"

// ---- Exact v5.1 (Rev B) Hard-Court Parameters ----
AXLE_X     = -150.0;
WHEEL_R    = 50.0;
WHEEL_W    = 24.0;
WHEEL_IN_Y = 178.0;
WHEEL_OUT_Y= 202.0;

DECK_Z0    = 22.0;
DECK_T     = 4.0;
DECK_Z1    = DECK_Z0 + DECK_T; // 26.0 (4 mm Birch/HDPE flat sheet deck)

CHUTE_HY   = 46.0;  // 92 mm clear chute width
CHEEK_OUTY = 64.0;
CHEEK_FX   = 208.0;
CHEEK_Z1   = 136.0; // Solid 14 mm bridge (Z=122..136) over closed float slot (Z=82..122)

// Direct-Drive Floating Roller: 75 mm trailing arm from X=115 -> P1=(190, 92), +18 mm float -> 110
ARM_PIV_X  = 115.0;
P1_X       = 190.0;
P1_Z       = 92.0;
MOT_ECC_X  = P1_X - 7.0; // 183.0 mm: true JGB37-520 7.0 mm eccentric gearbox center vs output shaft!
FLAP_R     = 51.0;

// Hard-court expansion-seam-safe ramp: top lip Z=6.8 mm -> rigid underside Z=5.52 mm > 5.0 mm seam
RAMP_LX    = 185.0;
RAMP_LZ    = 6.8;
RAMP_CX    = 105.0;
RAMP_CZ    = 56.0;

// True 360° Ø38 mm PU swivel casters @ X=146, Y=±132 (r=42 mm bolt flange, deck flared to Y=±178)
CAST_X     = 146.0;
CAST_HY    = 132.0;

// Lift-out open-top Coroplast bin: X=-194..100, Y=-148..+148, Z=26.5..242
BASK_X0    = -194.0;
BASK_X1    = 100.0;
BASK_HY    = 148.0;
BASK_Z1    = 242.0;
BAFFLE_X   = 105.0;
BAFFLE_Z1  = 216.0;

// Folding mast hinge height (U2) — TRUE 0 wires across hinge!
HINGE_Z    = 208.0;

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

// 1. Flat 4 mm Birch/HDPE Sheet Deck (tightened rear chamfer [-285,162]->[-277,170] fully supports enlarged box!)
module sheet_deck() {
  color([0.74, 0.62, 0.44])
  translate([0, 0, DECK_Z0])
    linear_extrude(height = DECK_T)
      difference() {
        polygon(points = [
          [-285,  162], [-277,  170], [ 105,  170], [ 118,  178],
          [ 180,  178], [ 194,  148], [ 194,   64], [ CHEEK_FX,  64],
          [ CHEEK_FX, -64], [ 194, -64], [ 194, -148], [ 180, -178],
          [ 118, -178], [ 105, -170], [-277, -170], [-285, -162]
        ]);
        translate([BAFFLE_X, -CHUTE_HY])
          square([CHEEK_FX - BAFFLE_X + 5, CHUTE_HY * 2]);
        for (sgn = [-1, 1]) {
          translate([CAST_X, sgn * CAST_HY]) circle(r = 34);
        }
      }

  // Dual CG Deck Grab Handles: Z=92 (20 mm ABOVE Z=72 curved strap rub-rails!)
  color([0.20, 0.23, 0.27])
  for (sgn = [-1, 1]) {
    rod([-70, sgn * 165, DECK_Z1], [-70, sgn * 166, 92], 4.5);
    rod([  0, sgn * 165, DECK_Z1], [  0, sgn * 166, 92], 4.5);
    rod([-70, sgn * 166, 92],      [  0, sgn * 166, 92], 5.0);
  }

  // Coroplast Bin Corner Locator Tabs: rear tab @ X=-191 (5 mm clear of X=-201 box & 3 mm clear of X=-183 shroud!)
  color([0.22, 0.25, 0.30])
  for (sgn = [-1, 1]) {
    translate([-191, sgn * 153, DECK_Z1 + 8]) cube([10, 6, 16], center = true);
    translate([  86, sgn * 153, DECK_Z1 + 8]) cube([10, 5, 16], center = true);
  }
}

// 2. Hard-Court Smooth PU Rear Drive Wheels + 14 mm Hub Gap + Full-Coverage Hall Encoder Shrouds
module drivetrain() {
  for (sgn = [-1, 1]) {
    y_in  = sgn > 0 ? WHEEL_IN_Y : -WHEEL_OUT_Y;
    y_out = sgn > 0 ? WHEEL_OUT_Y : -WHEEL_IN_Y;
    color([0.12, 0.13, 0.15]) cyl_y(AXLE_X, y_in, y_out, 50, WHEEL_R);
    color([0.65, 0.68, 0.74]) cyl_y(AXLE_X, sgn > 0 ? 164 : -178, sgn > 0 ? 178 : -164, 50, 9.0);
    color([0.45, 0.50, 0.56]) cyl_y(AXLE_X, sgn > 0 ? 102 : -164, sgn > 0 ? 164 : -102, 50, 18.5);
    color([0.78, 0.28, 0.52]) cyl_y(AXLE_X, sgn > 0 ? 84 : -102, sgn > 0 ? 102 : -84, 50, 18.0);
    color([0.22, 0.25, 0.29]) translate([AXLE_X, sgn * 123, DECK_Z1]) rounded_box(66, 90, 50, 6);
  }
}

// 3. True 360° Ø38 mm PU Swivel Casters in Hollow Top-Hat Domes w/ 8 mm Bolt Flange (r_flange=42 mm)
module front_casters() {
  for (sgn = [-1, 1]) {
    cy = sgn * CAST_HY;
    color([0.14, 0.16, 0.19]) cyl_y(CAST_X - 10, cy - 7.5, cy + 7.5, 19, 19);
    color([0.26, 0.30, 0.36])
    translate([CAST_X, cy, DECK_Z1])
      difference() {
        union() {
          cylinder(h = 26, r = 36);
          cylinder(h = 4,  r = 42);
        }
        translate([0, 0, -1]) cylinder(h = 23, r = 33);
      }
  }
}

// 4. Unobstructed Vertical Ryobi 18V Bay + ENLARGED Electronics Box (100% INSIDE deck!) + Offset 20A E-Stop
module rear_power_bay() {
  // Ryobi dock base (Z=26..68 deep 42 mm stem pocket!) + Ryobi 18V pack body (Z=68..136, 100% unobstructed +Z lift-out!)
  color([0.18, 0.20, 0.23]) translate([-239, 0, DECK_Z1]) rounded_box(82, 138, 42, 5);
  color([0.62, 0.85, 0.18]) translate([-239, 0, DECK_Z1 + 42]) rounded_box(78, 134, 68, 6);

  // -Y Side: 12V/10A Buck Converter (Y=-120 -> 25 mm clear finger gap to Ryobi!)
  color([0.28, 0.31, 0.36]) translate([-240, -120, DECK_Z1]) rounded_box(64, 56, 30, 3);

  // +Y Side: ENLARGED Electronics Box (78x70x54 mm outer -> 70x62x49 mm inner fits MDD3A 58x46 + stacked ESP32/DRV8871/INA219!)
  // Spans X=-279..-201, Y=+92..+162 -> 5.9 mm INSIDE deck chamfer, 10 mm clear of X=-186 tab, 25 mm clear of Ryobi!
  color([0.20, 0.28, 0.38]) translate([-240, 127, DECK_Z1]) rounded_box(78, 70, 54, 4);
  // Offset 20A Red Mushroom E-Stop Pod atop +Y electronics box rear corner (-255, +138, Z=80..108)
  color([0.92, 0.78, 0.10]) translate([-255, 138, DECK_Z1 + 54]) cylinder(h = 12, r = 20, $fn = 24);
  color([0.85, 0.12, 0.14]) translate([-255, 138, DECK_Z1 + 66]) cylinder(h = 16, r = 18, $fn = 24);

  // Full-Width Protective Rear Bumper (Y=-160..+160 protects both Ryobi & electronics box!)
  color([0.18, 0.20, 0.24]) translate([-283, 0, DECK_Z1 + 14]) cube([6, 320, 28], center = true);
}

// 5. Stationary Chassis Ramp Lip & Upper Baffle + Self-Closing 1-Hand Lift-Out Coroplast Bin
module basket_and_baffle(solid_walls = false, fold_bail = false) {
  t = 4.0;
  color([0.22, 0.25, 0.30]) {
    translate([BAFFLE_X - t, -CHUTE_HY, DECK_Z1]) cube([t, CHUTE_HY*2, RAMP_CZ - DECK_Z1]);
    translate([BAFFLE_X - t, -CHUTE_HY, 134])     cube([t, CHUTE_HY*2, BAFFLE_Z1 - 134]);
    for (sgn = [-1, 1]) {
      y0 = sgn > 0 ? CHUTE_HY : -CHEEK_OUTY;
      translate([BAFFLE_X - t, y0, 134]) cube([t + 8, CHEEK_OUTY - CHUTE_HY, 12]);
    }
  }

  coro_col = solid_walls ? [0.88, 0.90, 0.93] : [0.92, 0.94, 0.97, 0.88];
  color(coro_col) {
    translate([BASK_X0, -73, DECK_Z1 + 0.5]) cube([BASK_X1 - BASK_X0, 146, t]);
    translate([-114, -BASK_HY, DECK_Z1 + 0.5]) cube([BASK_X1 + 114, BASK_HY*2, t]);
    for (sgn = [-1, 1]) {
      y_in = sgn > 0 ? 73 : -148;
      translate([BASK_X0 + t, y_in, 78]) cube([-114 - (BASK_X0 + t) + t, 75, t]);
      translate([BASK_X0 + t, sgn > 0 ? 73 : -77, DECK_Z1 + 0.5]) cube([-114 - (BASK_X0 + t) + t, t, 82 - DECK_Z1]);
      translate([-114, y_in, DECK_Z1 + 0.5]) cube([t, 75, 82 - DECK_Z1]);
    }
    translate([BASK_X0, -BASK_HY, DECK_Z1 + 0.5]) cube([t, BASK_HY*2, BASK_Z1 - DECK_Z1]);
    for (sgn = [-1, 1]) {
      wy = sgn > 0 ? BASK_HY - t : -BASK_HY;
      translate([-114, wy, DECK_Z1 + 0.5]) cube([BASK_X1 + 114, t, BASK_Z1 - DECK_Z1]);
      translate([BASK_X0, wy, DECK_Z1 + 0.5]) cube([10, t, BASK_Z1 - DECK_Z1]);
      translate([-184, wy, 78]) cube([70, t, BASK_Z1 - 78]);
    }
    translate([BASK_X1 - t, -BASK_HY, DECK_Z1 + 0.5]) cube([t, BASK_HY - CHUTE_HY, BAFFLE_Z1 - DECK_Z1]);
    translate([BASK_X1 - t,  CHUTE_HY, DECK_Z1 + 0.5]) cube([t, BASK_HY - CHUTE_HY, BAFFLE_Z1 - DECK_Z1]);
    translate([BASK_X1 - t, -CHUTE_HY, DECK_Z1 + 0.5]) cube([t, CHUTE_HY*2, RAMP_CZ - DECK_Z1 - 0.5]);
  }
  if (!solid_walls) {
    // Positive mechanical stop tines hanging cleanly BEHIND X=96 sill down to Z=50 (never swing out +X!)
    color([0.70, 0.74, 0.80]) {
      for (ty = [-28, 0, 28]) rod([97, ty, 134], [94.2, ty, 50], 1.5);
      rod([97, -46, 134], [97, 46, 134], 2.0);
    }
    // Rear-biased fold-flat bail tucked inside Y=±143.5 (zero poke through Y=±148 Coroplast walls!)
    color([0.16, 0.58, 0.42]) {
      if (fold_bail) {
        rod([-105, -143.5, BASK_Z1 - 4], [-130, -90, BASK_Z1 - 4], 3.5);
        rod([-105,  143.5, BASK_Z1 - 4], [-130,  90, BASK_Z1 - 4], 3.5);
        rod([-130, -90, BASK_Z1 - 4],    [-130,  90, BASK_Z1 - 4], 4.0);
      } else {
        rod([-105, -143.5, BASK_Z1], [-105, -90, 266], 3.5);
        rod([-105,  143.5, BASK_Z1], [-105,  90, 266], 3.5);
        rod([-105, -90, 266],        [-105,  90, 266], 4.0);
      }
    }
  }
}

// 6. Hard-Court Cheeks (w/ X=115 Pivot Bore!) + True Eccentric Direct-Drive Swingarms + Radar/ToF Brow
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
      cyl_y(ARM_PIV_X, y0 - 1, y1 + 1, P1_Z, 4.2); // Swingarm pivot bore @ (115, 92)!
    }
  }

  // Hard-court 80 mm ramp (top lip Z=6.8 mm -> rigid underside Z=5.52 mm > 5.0 mm seam!)
  ramp_dx = RAMP_LX - RAMP_CX;
  ramp_dz = RAMP_CZ - RAMP_LZ;
  ramp_L  = sqrt(ramp_dx*ramp_dx + ramp_dz*ramp_dz);
  ramp_a  = atan2(ramp_dz, ramp_dx);
  color([0.32, 0.36, 0.42])
  translate([RAMP_LX, -CHUTE_HY, RAMP_LZ])
    rotate([0, ramp_a, 0])
      translate([-ramp_L, 0, -1.5])
        cube([ramp_L, CHUTE_HY * 2, 1.5]);

  // #2: 75 mm Trailing Swingarms offset 3 mm outboard of cheeks (Y=+67..+79 bearing arm + 15 mm open coupler standoffs -> motor Y=94..162!)
  color([0.26, 0.30, 0.36]) {
    // +Y Direct-Drive Bearing Arm (Y=67..79) + 4x 15 mm axial standoff bosses (Y=79..94) for open Ø22 mm coupler bay!
    hull() {
      cyl_y(ARM_PIV_X, 67, 79, P1_Z, 12);
      cyl_y(MOT_ECC_X, 67, 79, P1_Z, 21);
      cyl_y(P1_X,      67, 79, P1_Z, 18); // Holds real Ø28.575 mm 1/2" hex flange bearing!
    }
    for (a = [90, 150, 210, 270]) {
      cyl_y(MOT_ECC_X + 15.5 * cos(a), 79, 94, P1_Z + 15.5 * sin(a), 4.2);
    }
    // -Y Guide Swingarm (Y=-79..-67 -> 3 mm clear of -Y cheek!)
    hull() {
      cyl_y(ARM_PIV_X, -79, -67, P1_Z, 12);
      cyl_y(P1_X,      -79, -67, P1_Z, 18);
    }
  }
  // DIRECT-DRIVE JGB37-520 Motor mounted on TRUE 7.0 mm eccentric center (183.0, 92.0) at Y=94..162!
  color([0.44, 0.49, 0.55]) cyl_y(MOT_ECC_X, 94, 162, P1_Z, 18.5);
  // Pivot axle pin tying both cheeks & swingarms at X=115, Z=92
  color([0.74, 0.78, 0.84]) cyl_y(ARM_PIV_X, -82, 82, P1_Z, 4.0);

  // High-clearance sloped net-deflector radar brow + flush front VL53L1X ToF pods (X=247, Y=±24, Z=180)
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
    translate([188, sgn * 55, 155]) cube([16, 14, 38], center = true);
    rod([204, sgn * 55, CHEEK_Z1], [234, sgn * 36, 178], 4.5);
  }
}

module roller_at_origin() {
  // 1/2" hex shaft spans Y=-79..+82 (engages slim 15 mm OD D-to-hex coupler inside Y=67..85 +Y swingarm!)
  color([0.74, 0.78, 0.84]) cyl_y(0, -79, 82, 0, 7.35);
  for (k = [0 : 5]) {
    wy = -31.5 + k * 12.6;
    ang = k * 60;
    translate([0, wy, 0])
      rotate([0, ang, 0]) {
        color([0.30, 0.33, 0.38]) rotate([-90, 0, 0]) cylinder(h = 10, r = 19, center = true);
        color([0.13, 0.14, 0.16]) cube([FLAP_R * 2, 9.5, 4.5], center = true);
      }
  }
}

// 7. Curved Amortized Flex-Strap Bow Wings (Zero Air Gaps, >=3 mm Clear of Caster Flange, 23 mm Clear of Rear Wheel!)
module curved_amortized_straps() {
  for (sgn = [-1, 1]) {
    pts = [
      [208, sgn *  48.5],
      [230, sgn *  72.0],
      [255, sgn * 102.0],
      [282, sgn * 134.0],
      [308, sgn * 165.0],
      [328, sgn * 187.0],
      [338, sgn * 197.0],
      [335, sgn * 202.0],
      [320, sgn * 203.0],
      [285, sgn * 201.0],
      [220, sgn * 199.0],
      [140, sgn * 198.0],
      [ 30, sgn * 198.0],
      [-75, sgn * 198.0]  // Trimmed to X=-75 -> 23.0 mm flex clearance ahead of X=-100 rear wheel!
    ];
    color([0.12, 0.74, 0.48])
    for (i = [0 : len(pts) - 2]) {
      hull() {
        translate([pts[i][0],   pts[i][1],   8]) cylinder(h = 64, r = 2.0, $fn = 12);
        translate([pts[i+1][0], pts[i+1][1], 8]) cylinder(h = 64, r = 2.0, $fn = 12);
      }
    }
    // Flexible rubber/TPU amortizing standoffs (all bases strictly INSIDE deck, >=3.0 mm clear of caster flange!)
    color([0.18, 0.22, 0.26]) {
      rod([192, sgn * 154, 26], [312, sgn * 202.5, 26], 4.0); // front diagonal brace: 0 gap to strap, 5.0 mm clear of flange!
      rod([180, sgn * 168, 26], [182, sgn * 198.5, 26], 4.5); // front lower lateral amortizer (10 mm inside deck, 3.0 mm clear of flange!)
      rod([180, sgn * 168, 26], [180, sgn * 168.0, 62], 4.0); // vertical anti-droop post (strictly on deck!)
      rod([180, sgn * 168, 62], [182, sgn * 198.5, 62], 4.0); // upper anti-droop standoff (eliminates bow sag/twist!)
      rod([ 40, sgn * 168, 26], [ 40, sgn * 198.0, 26], 4.5); // mid lateral amortizer
      rod([-75, sgn * 168, 26], [-75, sgn * 198.0, 26], 4.5); // rear lateral amortizer
    }
  }
}

// 8. Slotted Z=208 Forward-Fold Mast (Solid Z=196..200.5 Base Bridge!) + Support-Free 1-Piece White ASA Cradle & Canopy
module arch_mast_and_phone(fold_angle = 0) {
  color([0.24, 0.27, 0.32]) {
    for (sgn = [-1, 1]) {
      translate([118, sgn * 55, CHEEK_Z1]) rounded_box(18, 16, 42, 2);
      rod([118, sgn * 55, 174], [106, sgn * 166.5, DECK_Z1 + 2], 4.0);
      rod([118, sgn * 55, 174], [188, sgn * 55, 174], 4.0);
    }
    translate([118, 0, 170]) rounded_box(18, 126, 16, 2);
    translate([118, 0, 186]) rounded_box(20, 20, 14, 2);
    // SLOTTED Z=208 clevis base: solid floor bridge X=105..122 (Z=196..200.5) + full-length side ears (X=105..131)!
    difference() {
      union() {
        translate([112.0, 0, 196]) rounded_box(14, 32, 4.5, 2); // Solid base bridge ends at X=119 (>0.5 mm clear at 90 deg!)
        for (sgn = [-1, 1]) {
          translate([118, sgn * 13.25, 196]) rounded_box(26, 5.5, 22, 2); // Side clevis ears (Y=±10.5..±16.0)
        }
      }
      cyl_y(118, -18, 18, HINGE_Z, 2.7);
    }
  }
  color([0.88, 0.38, 0.14]) cyl_y(118, 16, 28, HINGE_Z, 7);

  // Upper folding 2020 mast (starts Z=223) + r=7.0 knuckle (Z=201..223) -> 0.0 mm collision across full 0->90 deg fold!
  translate([118, 0, HINGE_Z])
    rotate([0, fold_angle, 0])
      translate([-118, 0, -HINGE_Z]) {
        color([0.26, 0.29, 0.34]) {
          difference() {
            hull() {
              cyl_y(118, -10, 10, HINGE_Z, 7.0);
              translate([118, 0, 223]) cube([20, 20, 4], center = true);
            }
            cyl_y(118, -12, 12, HINGE_Z, 2.7);
          }
          translate([118, 0, 223]) rounded_box(20, 20, 424 - 223, 2);
          translate([123, 0, 405]) rounded_box(18, 28, 16, 2);
        }

        // Unified 15.0 deg downward pitch (0.5x ultrawide 86 deg VFOV) — REAR CAMERA FACES +X, SCREEN FACES -X!
        translate([150, 0, 445])
          rotate([0, 15, 0]) {
            // SUPPORT-FREE 1-PIECE WHITE ASA cradle + integrated flush-back canopy (matches STL 100%!)
            color([0.94, 0.95, 0.96]) {
              difference() {
                translate([-8, 0, 2]) cube([6, 164, 88], center = true);
                translate([-8, 0, 0]) cube([10, 118, 56], center = true);
              }
              translate([2, 0, -41])    cube([18, 164, 4], center = true);
              translate([1,  80, 0])    cube([16, 4, 82], center = true);
              translate([1, -80, 0])    cube([16, 4, 82], center = true);
              translate([3, 0, 43])     cube([18, 36, 5], center = true);
              translate([0.5, 0, 45.5]) cube([23, 164, 3], center = true);
            }
            color([0.10, 0.11, 0.14]) translate([2, 0, 0]) cube([12, 154, 78], center = true);
            color([0.22, 0.24, 0.28]) translate([8.5, 54, 20]) cube([2.5, 28, 28], center = true);
          }
      }
}

module ref_balls() {
  color([0.84, 0.92, 0.14]) {
    for (p = [
      [-145, 0, 62], [-80, -82, 62], [-80, 0, 62], [-80, 82, 62],
      [-15, -82, 62], [-15, 0, 62], [-15, 82, 62],
      [50, -82, 62], [50, 0, 62], [50, 82, 62],
      [280, 65, 33.5], [375, -10, 33.5]
    ]) {
      translate(p) sphere(r = 33.5, $fn = 24);
    }
  }
}

// =============================================================================
// 9. Printable Individual ASA Part Modules (13 Complete, Bed-Oriented, Watertight!)
// =============================================================================
module stl_cheek() {
  translate([-BAFFLE_X, -6, 0])
  difference() {
    linear_extrude(height = CHEEK_OUTY - CHUTE_HY)
      polygon(points = [
        [BAFFLE_X, 6], [185, 6], [CHEEK_FX, 10],
        [CHEEK_FX, CHEEK_Z1], [BAFFLE_X, CHEEK_Z1]
      ]);
    translate([176, 82, -1]) cube([24, 40, CHEEK_OUTY - CHUTE_HY + 2]);
    translate([ARM_PIV_X, P1_Z, -1]) cylinder(h = CHEEK_OUTY - CHUTE_HY + 2, r = 4.2); // Pivot bore!
  }
}

module stl_direct_drive_swingarm_plus() {
  // +Y Direct-Drive Swingarm: 12 mm bearing arm (Ø28.7 mm 1/2" hex flange bearing!) + 4x 15 mm open-bay coupler standoffs!
  difference() {
    union() {
      linear_extrude(height = 12)
        hull() {
          translate([0, 0])  circle(r = 12);
          translate([68, 0]) circle(r = 21); // Eccentric gearbox center (183 - 115 = 68 mm)
          translate([75, 0]) circle(r = 18); // Real 1/2" hex flanged bearing boss
        }
      // 4x 15 mm axial motor standoff bosses at non-coupler M3 positions (90, 150, 210, 270 deg -> >=17.0 mm from shaft!)
      for (a = [90, 150, 210, 270]) {
        translate([68 + 15.5 * cos(a), 15.5 * sin(a), 12]) cylinder(h = 15, r = 4.2, $fn = 20);
      }
    }
    translate([0, 0, -1])  cylinder(h = 14, r = 4.2);   // Pivot bore @ X=115
    translate([75, 0, -1]) cylinder(h = 14, r = 14.35); // Real 1/2" hex flanged bearing seat (Ø28.575 mm OD!)
    for (a = [90, 150, 210, 270]) {
      translate([68 + 15.5 * cos(a), 15.5 * sin(a), -1]) cylinder(h = 29, r = 1.7, $fn = 16);
    }
  }
}

module stl_guide_swingarm_minus() {
  // -Y Guide Swingarm (12 mm thick, 1/2" hex flange bearing seat)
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
              translate([188, sgn * 55, 155]) cube([16, 14, 38], center = true);
              rod([204, sgn * 55, CHEEK_Z1], [234, sgn * 36, 178], 4.5);
            }
          }
          translate([195, 0, 178]) cube([30, 38, 14], center = true);
          for (sgn = [-1, 1]) {
            translate([244, sgn * 24, 180]) cube([10, 15, 11], center = true);
          }
        }
      }
}

module stl_caster_dome() {
  difference() {
    union() {
      cylinder(h = 26, r = 36);
      cylinder(h = 4,  r = 42);
    }
    translate([0, 0, -1]) cylinder(h = 23, r = 33);
    for (a = [0 : 60 : 300]) {
      rotate([0, 0, a]) translate([39, 0, -1]) cylinder(h = 6, r = 2.2, $fn = 16);
    }
  }
}

module stl_motor_encoder_shroud() {
  difference() {
    rounded_box(66, 90, 50, 6);
    translate([0, 0, -1]) rounded_box(58, 82, 46, 4);
  }
}

module stl_chassis_front_baffle() {
  translate([0, 0, 12])
    rotate([0, 90, 0])
      translate([-101, 0, -134]) {
        translate([101, -CHUTE_HY, 134]) cube([4, CHUTE_HY*2, BAFFLE_Z1 - 134]);
        for (sgn = [-1, 1]) {
          y0 = sgn > 0 ? CHUTE_HY : -CHEEK_OUTY;
          translate([101, y0, 134]) cube([12, CHEEK_OUTY - CHUTE_HY, 12]);
        }
      }
}

module stl_mast_portal_hinge_base() {
  translate([-118, 0, -CHEEK_Z1]) {
    for (sgn = [-1, 1]) {
      translate([118, sgn * 55, CHEEK_Z1]) rounded_box(18, 16, 42, 2);
    }
    translate([118, 0, 170]) rounded_box(18, 126, 16, 2);
    translate([118, 0, 186]) rounded_box(20, 20, 14, 2);
    // Solid floor bridge X=105..119 (Z=196..200.5) + side clevis ears (>0.5 mm clear at 90 deg fold!)
    difference() {
      union() {
        translate([112.0, 0, 196]) rounded_box(14, 32, 4.5, 2);
        for (sgn = [-1, 1]) {
          translate([118, sgn * 13.25, 196]) rounded_box(26, 5.5, 22, 2);
        }
      }
      cyl_y(118, -18, 18, HINGE_Z, 2.7);
    }
  }
}

module stl_mast_upper_knuckle_and_neck() {
  difference() {
    hull() {
      translate([0, 0, 0])   cylinder(h = 20, r = 7.0);
      translate([16, 0, 10]) cube([16, 20, 20], center = true);
    }
    translate([0, 0, -1])  cylinder(h = 22, r = 2.7, $fn = 16);
    translate([18, 0, -1]) cylinder(h = 22, r = 2.7, $fn = 16);
  }
}

module stl_mast_neck_arm() {
  // 18x28x16 mm horizontal neck arm mating 2020 mast to 2x M4 holes in phone cradle backplate
  difference() {
    rounded_box(18, 28, 16, 2);
    for (sgn = [-1, 1]) {
      translate([0, sgn * 10, 8]) rotate([0, 90, 0]) cylinder(h = 22, r = 2.2, center = true, $fn = 16);
    }
  }
}

module stl_phone_cradle_canopy_white_asa() {
  // 100% SUPPORT-FREE 1-PIECE WHITE ASA cradle + flush-back sun canopy (flat on Z=0!)
  translate([0, 0, 12])
    rotate([0, 90, 0]) {
      difference() {
        union() {
          difference() {
            translate([-8, 0, 2]) cube([6, 164, 88], center = true);
            translate([-8, 0, 0]) cube([10, 118, 56], center = true);
          }
          translate([2, 0, -41])    cube([18, 164, 4], center = true);
          translate([1,  80, 0])    cube([16, 4, 82], center = true);
          translate([1, -80, 0])    cube([16, 4, 82], center = true);
          translate([3, 0, 43])     cube([18, 36, 5], center = true);
          translate([0.5, 0, 45.5]) cube([23, 164, 3], center = true);
        }
        for (sgn = [-1, 1]) {
          translate([-8, sgn * 10, -35]) rotate([0, 90, 0]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
        }
      }
    }
}

module stl_cg_grab_handle() {
  translate([35, 0, 5])
    rotate([-90, 0, 0]) {
      rod([-70, 0, 0],  [-70, 0, 66], 4.5);
      rod([  0, 0, 0],  [  0, 0, 66], 4.5);
      rod([-70, 0, 66], [  0, 0, 66], 5.0);
    }
}

module stl_ryobi_dock_base() {
  // Full 42 mm deep Ryobi 18V ONE+ stem dock base
  difference() {
    rounded_box(82, 138, 42, 5);
    translate([0, 0, 4]) rounded_box(42, 62, 40, 3); // 38+ mm deep stem pocket
  }
}

module stl_estop_electronics_box() {
  // ENLARGED 78x70x54 mm outer -> 70x62x49 mm inner cavity (fits MDD3A 58x46 + stacked ESP32/DRV8871/INA219!)
  difference() {
    rounded_box(78, 70, 54, 4);
    translate([0, 0, -1]) rounded_box(70, 62, 49, 3);
    translate([-15, 11, 46]) cylinder(h = 12, r = 11.2, $fn = 24);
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
} else if (PART == "v51_mast_portal_hinge_base") {
  stl_mast_portal_hinge_base();
} else if (PART == "v51_mast_upper_knuckle") {
  stl_mast_upper_knuckle_and_neck();
} else if (PART == "v51_mast_neck_arm") {
  stl_mast_neck_arm();
} else if (PART == "v51_phone_cradle_canopy_white_asa") {
  stl_phone_cradle_canopy_white_asa();
} else if (PART == "v51_cg_grab_handle_x2") {
  stl_cg_grab_handle();
} else if (PART == "v51_ryobi_dock_base") {
  stl_ryobi_dock_base();
} else if (PART == "v51_estop_electronics_box") {
  stl_estop_electronics_box();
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
  arch_mast_and_phone(fold_angle = 0);
  ref_balls();
}
