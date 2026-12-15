// =============================================================================
// TennisBot V10-Low-Fixed v5.0 (Rev D) — Negotiated Hard-Court MVP Master CAD
// All Pro CAD Audit blockers FIXED (0 collisions, 0 floating parts, 0 FOV clips):
//   1. Lower ASA cradle boss (lx=-18..-6) + neck arm (X=114..133, Z=405..421) -> 2.07 mm clear of iPhone OLED!
//   2. Lateral mast stays anchored at (106, ±166.5, 28) -> sits on deck, X_min=102>100 bin, 41.3 mm>40 mm clear of domes.
//   3. Tine crossbar at X=103, Z=134; U2 side thumb-knob at Y=+22; closed Z=78 Coroplast shroud pockets (|Y|=73..77).
//   4. Intake motor plate Y=82..86 (motor Y=86..154) -> 3.5 mm clear of Y=76..78.5 belt cap.
//   5. 2x VL53L1X ToF pods flush on front face of radar brow (X=247, Y=±24, Z=180) -> 100% unobstructed.
//   6. Rear-camera-forward (+X) white ASA cradle (+4 mm cased tolerance) + seated side 5015 blower + flared visor.
//   7. Dual CG grab handles at Z=92, exact 28.0 mm uniform wing flange, rub-rail ends X=-88, right-side-up Ryobi bay.
// Units: millimeters (mm). +X forward, +Y left, +Z up (Z=0 hard court).
// =============================================================================
$fn = 36;

PART = "assembly"; // "assembly" | "static_mesh" | "roller_mesh" | "folded_assembly"

// ---- Exact v5.0 (Rev B) Hard-Court Parameters ----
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

// Hard-court low-bog roller: rest P1_Z=92, +18 mm float -> 110 (max flap Z=161 < 170 brow)
P1_X       = 190.0;
P1_Z       = 92.0;
FLAP_R     = 51.0;

// Hard-court expansion-seam-safe ramp: top lip Z=6.8 mm -> rigid underside Z=5.52 mm > 5.0 mm seam
RAMP_LX    = 185.0;
RAMP_LZ    = 6.8;
RAMP_CX    = 105.0;
RAMP_CZ    = 56.0;

// True 360° Ø38 mm PU swivel casters @ X=146, Y=±132 (r=42 mm bolt flange, deck flared to Y=±178)
CAST_X     = 146.0;
CAST_HY    = 132.0;

WROOT_X    = CHEEK_FX;
WROOT_HY   = CHUTE_HY;
WTIP_X     = 342.0;
WTIP_HY    = 202.0;

// Lift-out open-top Coroplast bin: sits cleanly inside chassis bay X=-194..100, Y=-148..+148
BASK_X0    = -194.0;
BASK_X1    = 100.0;
BASK_HY    = 148.0;
BASK_Z1    = 242.0; // Tall open-top Coroplast walls (fold-flat bail -> true 242 mm trunk OAH!)
BAFFLE_X   = 105.0; // Stationary chassis-mounted front baffle & sill at X=101..105
BAFFLE_Z1  = 216.0;

// Folding mast hinge height (U2)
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

// 1. Flat 4 mm Birch/HDPE Sheet Deck + Open Chute Cutout + Ø68 mm Swivel Wells + Raised CG Handles (Z=92!)
module sheet_deck() {
  color([0.74, 0.62, 0.44])
  translate([0, 0, DECK_Z0])
    linear_extrude(height = DECK_T)
      difference() {
        polygon(points = [
          [-285,  135], [-250,  170], [ 105,  170], [ 118,  178],
          [ 180,  178], [ 194,  148], [ 194,   64], [ CHEEK_FX,  64],
          [ CHEEK_FX, -64], [ 194, -64], [ 194, -148], [ 180, -178],
          [ 118, -178], [ 105, -170], [-250, -170], [-285, -135]
        ]);
        translate([BAFFLE_X, -CHUTE_HY])
          square([CHEEK_FX - BAFFLE_X + 5, CHUTE_HY * 2]);
        for (sgn = [-1, 1]) {
          translate([CAST_X, sgn * CAST_HY]) circle(r = 34);
        }
      }

  // Dual CG Deck Grab Handles (U4): raised to Z=92 (14 mm ABOVE Z=78 rub-rail!), X=-70..0, Y=±166
  // Clear of rear wheel (X=-100, 30 mm), basket (Y=±148, 13.5 mm), rub-rail (Z=78, +14 mm above), and mast stays (X=96)!
  color([0.20, 0.23, 0.27])
  for (sgn = [-1, 1]) {
    rod([-70, sgn * 165, DECK_Z1], [-70, sgn * 166, 92], 4.5);
    rod([  0, sgn * 165, DECK_Z1], [  0, sgn * 166, 92], 4.5);
    rod([-70, sgn * 166, 92],      [  0, sgn * 166, 92], 5.0);
  }

  // Coroplast Bin Corner Locator Tabs (symmetrically outside Y=±148, front tab at X=86 clear of X=106 stays!)
  color([0.22, 0.25, 0.30])
  for (sgn = [-1, 1]) {
    translate([-192, sgn * 153, DECK_Z1 + 8]) cube([10, 6, 16], center = true);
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

// 4. Unobstructed Vertical Ryobi 18V ONE+ Bay (Right-Side-Up Stem Down!) + OFFSET 20A E-Stop Pod (U4)
// Ryobi pack occupies X=-278..-200, Y=-67..+67, Z=50..118 -> 100% clear +Z lift-out + 24 mm side finger clearance!
module rear_power_bay() {
  // Ryobi dock base (Z=26..50, receives downward stem!) + Ryobi 18V battery pack body (Z=50..118, clean flat top!)
  color([0.18, 0.20, 0.23]) translate([-239, 0, DECK_Z1]) rounded_box(82, 138, 24, 5);
  color([0.62, 0.85, 0.18]) translate([-239, 0, DECK_Z1 + 24]) rounded_box(78, 134, 68, 6);

  // -Y Side (shifted outboard to Y=-118 -> 24 mm clear finger gap to Ryobi squeeze latches!): 12V/10A + Isolated USB-C
  color([0.28, 0.31, 0.36]) translate([-238, -118, DECK_Z1]) rounded_box(60, 52, 30, 3);
  color([0.18, 0.42, 0.56]) translate([-238, -118, DECK_Z1 + 30]) rounded_box(42, 28, 14, 2);

  // +Y Side (Y=+118 -> 24 mm clear finger gap!): Electronics Box + OFFSET 20A Red Mushroom E-Stop Pod
  color([0.20, 0.28, 0.38]) translate([-238, 118, DECK_Z1]) rounded_box(62, 52, 34, 4);
  color([0.92, 0.78, 0.10]) translate([-238, 118, DECK_Z1 + 34]) cylinder(h = 12, r = 20, $fn = 24);
  color([0.85, 0.12, 0.14]) translate([-238, 118, DECK_Z1 + 46]) cylinder(h = 16, r = 18, $fn = 24);

  // Protective Rear Bumper (low Z=26..54 so vertical battery lift-out is 100% open)
  color([0.18, 0.20, 0.24]) translate([-283, 0, DECK_Z1 + 14]) cube([6, 260, 28], center = true);
}

// 5. Stationary Chassis Ramp Lip & Upper Baffle + Self-Closing 1-Hand Lift-Out Coroplast Bin (Rear-Biased Handle!)
module basket_and_baffle(solid_walls = false, fold_bail = false) {
  t = 4.0;
  // Stationary chassis ramp-end lip (Z=26..56) & upper front baffle (Z=134..216) strictly X>=101 (zero +Z bin interference!)
  color([0.22, 0.25, 0.30]) {
    translate([BAFFLE_X - t, -CHUTE_HY, DECK_Z1]) cube([t, CHUTE_HY*2, RAMP_CZ - DECK_Z1]);
    translate([BAFFLE_X - t, -CHUTE_HY, 134])     cube([t, CHUTE_HY*2, BAFFLE_Z1 - 134]);
    for (sgn = [-1, 1]) {
      y0 = sgn > 0 ? CHUTE_HY : -CHEEK_OUTY;
      translate([BAFFLE_X - t, y0, 134]) cube([t + 8, CHEEK_OUTY - CHUTE_HY, 12]);
    }
  }

  // Lift-Out Open-Top Scored/Folded 4 mm Coroplast Bin (X=-194..100, Y=-148..+148, Z=26.5..242)
  // CLOSED Z=78 motor-shroud pockets + BIN-MOUNTED 56 mm lower front sill & 1-way gravity tines (zero balls fall out!)
  coro_col = solid_walls ? [0.88, 0.90, 0.93] : [0.92, 0.94, 0.97, 0.88];
  color(coro_col) {
    // Center floor (|Y|<=73) + front full-width floor
    translate([BASK_X0, -73, DECK_Z1 + 0.5]) cube([BASK_X1 - BASK_X0, 146, t]);
    translate([-114, -BASK_HY, DECK_Z1 + 0.5]) cube([BASK_X1 + 114, BASK_HY*2, t]);
    // CLOSED folded Coroplast pockets over rear motor shrouds (inner walls |Y|=73..77 -> 1.0 mm clear of |Y|=78 shrouds!)
    for (sgn = [-1, 1]) {
      y_in = sgn > 0 ? 73 : -148;
      translate([BASK_X0 + t, y_in, 78]) cube([-114 - (BASK_X0 + t) + t, 75, t]);
      translate([BASK_X0 + t, sgn > 0 ? 73 : -77, DECK_Z1 + 0.5]) cube([-114 - (BASK_X0 + t) + t, t, 82 - DECK_Z1]);
      translate([-114, y_in, DECK_Z1 + 0.5]) cube([t, 75, 82 - DECK_Z1]);
    }
    // Rear wall (tall Z=26.5..242)
    translate([BASK_X0, -BASK_HY, DECK_Z1 + 0.5]) cube([t, BASK_HY*2, BASK_Z1 - DECK_Z1]);
    // Left & Right outer side walls (notched cleanly over motor shrouds Z=78..242)
    for (sgn = [-1, 1]) {
      wy = sgn > 0 ? BASK_HY - t : -BASK_HY;
      translate([-114, wy, DECK_Z1 + 0.5]) cube([BASK_X1 + 114, t, BASK_Z1 - DECK_Z1]);
      translate([BASK_X0, wy, DECK_Z1 + 0.5]) cube([10, t, BASK_Z1 - DECK_Z1]);
      translate([-184, wy, 78]) cube([70, t, BASK_Z1 - 78]);
    }
    // Front side cheek walls flanking 92 mm entry (Z=26.5..216) + BIN-MOUNTED 56 mm lower front sill (Z=26.5..56)!
    translate([BASK_X1 - t, -BASK_HY, DECK_Z1 + 0.5]) cube([t, BASK_HY - CHUTE_HY, BAFFLE_Z1 - DECK_Z1]);
    translate([BASK_X1 - t,  CHUTE_HY, DECK_Z1 + 0.5]) cube([t, BASK_HY - CHUTE_HY, BAFFLE_Z1 - DECK_Z1]);
    translate([BASK_X1 - t, -CHUTE_HY, DECK_Z1 + 0.5]) cube([t, CHUTE_HY*2, RAMP_CZ - DECK_Z1 - 0.5]);
  }
  // Bin-mounted 1-way gravity anti-rollback tines (X=98, Z=56..134 -> lifts WITH bin & swings shut against 56 mm sill!)
  if (!solid_walls) {
    color([0.70, 0.74, 0.80]) {
      for (ty = [-28, 0, 28]) rod([98, ty, 134], [97, ty, 56], 1.6);
      rod([98, -46, 134], [98, 46, 134], 2.0);
    }
  }

  // Rear-Biased Fold-Flat 1-Hand Top Bail Handle (anchored at X=-105 -> naturally tilts bin ~10 deg back on lift!)
  if (!solid_walls) {
    color([0.16, 0.58, 0.42]) {
      if (fold_bail) {
        rod([-105, -BASK_HY + 2, BASK_Z1 - 4], [-130, -90, BASK_Z1 - 4], 4.0);
        rod([-105,  BASK_HY - 2, BASK_Z1 - 4], [-130,  90, BASK_Z1 - 4], 4.0);
        rod([-130, -90, BASK_Z1 - 4],          [-130,  90, BASK_Z1 - 4], 4.5);
      } else {
        rod([-105, -BASK_HY + 2, BASK_Z1], [-105, -90, 266], 4.0);
        rod([-105,  BASK_HY - 2, BASK_Z1], [-105,  90, 266], 4.0);
        rod([-105, -90, 266],              [-105,  90, 266], 4.5);
      }
    }
  }
}

// 6. Hard-Court Chamfered Cheeks + Float Slot + Outboard Motor (Y=86..154, 3.5 mm clear of belt cap!) + Front ToF Pods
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
      translate([176, y0 - 1, 82])
        cube([24, CHEEK_OUTY - CHUTE_HY + 2, 40]);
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

  // Fixed JGB37-520 intake motor shifted +4 mm outboard (plate Y=82..86, motor Y=86..154 -> 3.5 mm clear of belt cap!)
  color([0.44, 0.49, 0.55]) cyl_y(146, 86, 154, P1_Z, 18.5);
  color([0.74, 0.78, 0.84]) cyl_y(146, 62, 86, P1_Z, 4.0);
  color([0.28, 0.32, 0.38]) {
    translate([118, 64, 70]) cube([14, 4, 44]);     // cheek bolt flange
    translate([118, 64, 70]) cube([6, 22, 44]);     // rear corner gusset tying Y=64 -> Y=86
    difference() {
      translate([122, 82, 70]) cube([46, 4, 44]);   // motor face plate @ Y=82..86 (3.5 mm clear of Y=78.5 belt cap!)
      cyl_y(146, 80, 88, P1_Z, 9.0);
    }
  }

  // Dual symmetrical pivoting swingarms + Snap-On Grit/Fuzz Belt Cap (Y=76..78.5, 3.5 mm clear of Y=82 motor plate!)
  color([0.26, 0.30, 0.36])
  for (sgn = [-1, 1]) {
    y0 = sgn > 0 ? 64 : -76;
    y1 = sgn > 0 ? 76 : -64;
    hull() {
      cyl_y(146, y0, y1, P1_Z, 14);
      cyl_y(P1_X, y0, y1, P1_Z, 13);
    }
  }
  color([0.14, 0.62, 0.44])
  hull() {
    cyl_y(146, 76, 78.5, P1_Z, 15.5);
    cyl_y(P1_X, 76, 78.5, P1_Z, 14.5);
  }

  // High-clearance sloped net-deflector radar brow + UNOBSTRUCTED front-face VL53L1X ToF pods (X=246, Y=±24, Z=180!)
  color([0.16, 0.28, 0.36])
  hull() {
    translate([190, 0, 181]) cube([18, 128, 22], center = true);
    translate([236, 0, 180]) rotate([-90, 0, 0]) cylinder(h = 74, r = 10, center = true);
  }
  // 2x VL53L1X ToF sensor pods flush on FRONT FACE of radar brow (100% unobstructed forward line of sight!)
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
  color([0.74, 0.78, 0.84]) cyl_y(0, -76, 76, 0, 7.35);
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

// 7. UHMW-Lined Funnel Wings (41°, flush at Y=±46!) + Uniform 28 mm Upper Flange (D3) + Rub-Rails ending X=-88
module emerald_funnel_bows() {
  for (sgn = [-1, 1]) {
    color([0.12, 0.74, 0.48]) {
      pts = [
        [WROOT_X,       sgn * (WROOT_HY + 2.5)], // Inner face at exact Y=±46.0 (0 mm chute intrusion!)
        [WTIP_X,        sgn * WTIP_HY],
        [WTIP_X - 18,   sgn * WTIP_HY],
        [145,           sgn * 196],
        [-88,           sgn * 198]               // Ends X=-88 -> 12 mm clearance to X=-100 rear wheel!
      ];
      for (i = [0 : len(pts) - 2]) {
        hull() {
          translate([pts[i][0],   pts[i][1],   8]) cylinder(h = 70, r = 2.5, $fn = 14);
          translate([pts[i+1][0], pts[i+1][1], 8]) cylinder(h = 70, r = 2.5, $fn = 14);
        }
      }
    }
    color([0.18, 0.22, 0.26]) {
      rod([192, sgn * 148, 26], [WTIP_X - 18, sgn * (WTIP_HY - 5), 26], 4.0);
      rod([202, sgn * 64,  26], [275, sgn * 144, 26], 4.0);
      rod([40,  sgn * 168, 28], [40,  sgn * 195, 28], 4.5);
      rod([-82, sgn * 168, 28], [-82, sgn * 195, 28], 4.5);
      rod([178, sgn * 165, DECK_Z1], [178, sgn * 165, 76], 4.0);
    }
    // D3: Exact uniform 28.0 mm perpendicular-width upper perimeter flange along 41° wing & outer nose
    color([0.14, 0.56, 0.38])
    translate([0, 0, 76])
      linear_extrude(height = 3.0)
        polygon(points = [
          [WROOT_X,     sgn * (WROOT_HY + 2.5)],
          [WTIP_X,      sgn * WTIP_HY],
          [WTIP_X - 18, sgn * WTIP_HY],
          [178,         sgn * 196],
          [178,         sgn * 168],
          [280.4,       sgn * 174.0],
          [WROOT_X,     sgn * 91.0]
        ]);
  }
}

// 8. Independent Portal Mast + Z=208 Fold Hinge (Side Knob!) + Rear-Camera-Forward White ASA Cradle + Side 5015 Blower
module arch_mast_and_phone(fold_angle = 0) {
  color([0.24, 0.27, 0.32]) {
    for (sgn = [-1, 1]) {
      translate([118, sgn * 55, CHEEK_Z1]) rounded_box(18, 16, 42, 2);
      // D4: Lateral stays anchored at (106, ±166.5, 28) -> sits cleanly on deck, X_min=102>100 bin, 41.3 mm>40 mm clear of domes!
      rod([118, sgn * 55, 174], [106, sgn * 166.5, DECK_Z1 + 2], 4.0);
      // D4: Forward pitch stays anchored to brow posts (188, ±55, 174)
      rod([118, sgn * 55, 174], [188, sgn * 55, 174], 4.0);
    }
    translate([118, 0, 170]) rounded_box(18, 126, 16, 2);
    translate([118, 0, 186]) rounded_box(20, 20, HINGE_Z - 186, 2);
    translate([118, 0, HINGE_Z - 6]) rounded_box(26, 30, 16, 3);
  }
  // U2: Side-mounted M5 thumb-knob at Y=+22 (ZERO collision with X=101..105 baffle or X<=100 bin lift-out!)
  color([0.88, 0.38, 0.14]) cyl_y(118, 15, 28, HINGE_Z, 7);

  // Upper folding 2020 mast + Rear-Camera-Forward Phone Cradle (solidly bonded via lower ASA frame neck arm!)
  translate([118, 0, HINGE_Z])
    rotate([0, fold_angle, 0])
      translate([-118, 0, -HINGE_Z]) {
        color([0.26, 0.29, 0.34]) {
          translate([118, 0, HINGE_Z + 4]) rounded_box(20, 20, 424 - HINGE_Z - 4, 2);
          // Solid horizontal neck arm X=114..133, Z=405..421 (lx=-6.07 at front -> 2.07 mm clear of -4.0 iPhone OLED!)
          translate([123.5, 0, 405]) rounded_box(19, 28, 16, 2);
        }

        // Unified 15.0 deg downward pitch (0.5x ultrawide 86 deg VFOV) — REAR CAMERA FACES +X, SCREEN FACES -X!
        translate([150, 0, 445])
          rotate([0, 15, 0]) {
            // U1: Open-back WHITE ASA perimeter cradle (+4 mm cased iPhone: 156x79x13 mm)
            color([0.94, 0.95, 0.96]) {
              difference() {
                translate([-8, 0, 2]) cube([6, 164, 88], center = true);
                // Open center window (lets you tap/view the -X OLED screen AND vents heat!)
                translate([-8, 0, 0]) cube([10, 118, 56], center = true);
              }
              // Solid lower mounting boss tying lx=-18..-6, lz=-43..-27 directly into X=114..133 horizontal neck arm!
              translate([-12, 0, -35]) cube([12, 32, 16], center = true);
              // Rigid bottom L-ledge + cased-iPhone side stops + top mechanical flip-clip latch
              translate([2, 0, -41])   cube([18, 164, 4], center = true);
              translate([1,  80, 0])   cube([16, 4, 82], center = true);
              translate([1, -80, 0])   cube([16, 4, 82], center = true);
              translate([3, 0, 43])    cube([18, 36, 5], center = true);
            }

            // Landscape cased iPhone: OLED screen at x=-4 (-X), REAR 0.5x ultrawide camera face at x=+8 (+X, 100% open!)
            color([0.10, 0.11, 0.14]) translate([2, 0, 0]) cube([12, 154, 78], center = true);
            color([0.22, 0.24, 0.28]) translate([8.5, 54, 20]) cube([2.5, 28, 28], center = true);

            // U3: White flared sun visor (<=10 mm forward projection, +25 deg upward tilt -> >73 deg clearance, 0 FOV clip!)
            color([0.95, 0.96, 0.97]) {
              translate([4, 0, 46]) rotate([0, -25, 0]) cube([20, 166, 2.5], center = true);
              // Side-mounted 5015 blower seated DIRECTLY onto solid +Y ASA frame (lx=-18 -> -25.5..-10.5 overlaps lx=-11..-5!)
              translate([-18, 56, 0]) cube([15, 50, 50], center = true);
            }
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
// 9. Printable Individual ASA Part Modules (Bed-Oriented at Z=0, Single-Volume)
// =============================================================================
module stl_cheek(sgn = 1) {
  // Lay flat on outer face for zero-support printing of closed +18 mm float slot!
  translate([-BAFFLE_X, -6, 0])
  difference() {
    linear_extrude(height = CHEEK_OUTY - CHUTE_HY)
      polygon(points = [
        [BAFFLE_X, 6], [185, 6], [CHEEK_FX, 10],
        [CHEEK_FX, CHEEK_Z1], [BAFFLE_X, CHEEK_Z1]
      ]);
    translate([176, 82, -1]) cube([24, 40, CHEEK_OUTY - CHUTE_HY + 2]);
  }
}

module stl_intake_motor_bracket() {
  // 2-leg outboard motor L-bracket lying on Z=0 base
  translate([-118, -64, -70]) {
    translate([118, 64, 70]) cube([14, 4, 44]);
    translate([118, 64, 70]) cube([6, 22, 44]);
    difference() {
      translate([122, 82, 70]) cube([46, 4, 44]);
      cyl_y(146, 80, 88, P1_Z, 9.0);
    }
  }
}

module stl_swingarm() {
  // Symmetrical 44 mm swingarm (print 2x: +Y belt-guard & -Y guide)
  difference() {
    linear_extrude(height = 12)
      hull() {
        translate([0, 0])  circle(r = 14);
        translate([44, 0]) circle(r = 13);
      }
    translate([0, 0, -1])  cylinder(h = 14, r = 4.2);  // pivot shaft bore
    translate([44, 0, -1]) cylinder(h = 14, r = 7.5);  // 1/2" hex bearing bore
  }
}

module stl_belt_grit_cap() {
  // Snap-on 2GT belt grit/fuzz shield cap (2.5 mm thick, flat on bed)
  linear_extrude(height = 2.5)
    hull() {
      translate([0, 0])  circle(r = 15.5);
      translate([44, 0]) circle(r = 14.5);
    }
}

module stl_radar_tof_brow() {
  // High-clearance radar brow + flush front VL53L1X ToF pockets + vertical brow posts (upside-down on top face!)
  translate([0, 0, 192])
    rotate([180, 0, 0])
      translate([-190, 0, 0]) {
        hull() {
          translate([190, 0, 181]) cube([18, 128, 22], center = true);
          translate([236, 0, 180]) rotate([-90, 0, 0]) cylinder(h = 74, r = 10, center = true);
        }
        for (sgn = [-1, 1]) {
          translate([188, sgn * 55, 155]) cube([16, 14, 38], center = true);
          rod([204, sgn * 55, CHEEK_Z1], [234, sgn * 36, 178], 4.5);
        }
      }
}

module stl_caster_dome() {
  // Hollow top-hat swivel caster dome w/ r=42 mm bolt flange (print 2x, flat on flange!)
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
  // Full-coverage rear drive motor + Hall encoder shroud (print 2x, open bottom on bed!)
  difference() {
    rounded_box(66, 90, 50, 6);
    translate([0, 0, -1]) rounded_box(58, 82, 46, 4);
  }
}

module stl_chassis_front_baffle() {
  // Stationary chassis upper front baffle (Z=134..216) w/ cheek tie flanges (flat on bed!)
  translate([0, 0, 4])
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
  // Lower mast portal arch + Z=208 forward-fold clevis base (upright on Z=136 cheek feet!)
  translate([-118, 0, -CHEEK_Z1]) {
    for (sgn = [-1, 1]) {
      translate([118, sgn * 55, CHEEK_Z1]) rounded_box(18, 16, 42, 2);
    }
    translate([118, 0, 170]) rounded_box(18, 126, 16, 2);
    translate([118, 0, 186]) rounded_box(20, 20, HINGE_Z - 186, 2);
    difference() {
      translate([118, 0, HINGE_Z - 6]) rounded_box(26, 30, 16, 3);
      cyl_y(118, -18, 18, HINGE_Z, 2.7); // M5 hinge pivot bolt bore
    }
  }
}

module stl_phone_cradle_white_asa() {
  // Rear-camera-forward open-back WHITE ASA cased-iPhone cradle + lower mounting boss (flat on -X backplate!)
  translate([0, 0, 18])
    rotate([0, 90, 0]) {
      difference() {
        translate([-8, 0, 2]) cube([6, 164, 88], center = true);
        translate([-8, 0, 0]) cube([10, 118, 56], center = true);
      }
      translate([-12, 0, -35]) cube([12, 32, 16], center = true);
      translate([2, 0, -41])   cube([18, 164, 4], center = true);
      translate([1,  80, 0])   cube([16, 4, 82], center = true);
      translate([1, -80, 0])   cube([16, 4, 82], center = true);
      translate([3, 0, 43])    cube([18, 36, 5], center = true);
    }
}

module stl_phone_visor_white_asa() {
  // Non-clipping flared WHITE ASA sun visor (flat on bed!)
  translate([0, 0, 1.25]) cube([20, 166, 2.5], center = true);
}

module stl_cg_grab_handle() {
  // Raised Z=92 CG deck grab handle (print 2x, laid flat on side!)
  translate([35, 0, 5])
    rotate([-90, 0, 0]) {
      rod([-70, 0, 0],  [-70, 0, 66], 4.5);
      rod([  0, 0, 0],  [  0, 0, 66], 4.5);
      rod([-70, 0, 66], [  0, 0, 66], 5.0);
    }
}

module stl_ryobi_dock_base() {
  // Rear Ryobi 18V ONE+ stem dock base (flat on bed!)
  difference() {
    rounded_box(82, 138, 24, 5);
    translate([0, 0, 6]) rounded_box(42, 62, 20, 3); // stem pocket
  }
}

module stl_estop_electronics_box() {
  // Offset +Y waterproof electronics enclosure w/ 22 mm E-stop top bore
  difference() {
    rounded_box(62, 52, 34, 4);
    translate([0, 0, -1]) rounded_box(54, 44, 30, 3);
    translate([0, 0, 28]) cylinder(h = 10, r = 11.2, $fn = 24); // standard 22 mm E-stop panel cutout
  }
}

if (PART == "static_mesh") {
  sheet_deck();
  drivetrain();
  front_casters();
  rear_power_bay();
  basket_and_baffle(solid_walls = true, fold_bail = true);
  intake_static();
  emerald_funnel_bows();
  arch_mast_and_phone(fold_angle = 0);
} else if (PART == "roller_mesh") {
  roller_at_origin();
} else if (PART == "folded_assembly") {
  color([0.86, 0.89, 0.93]) translate([40, 0, -1]) cube([1040, 680, 2], center = true);
  sheet_deck();
  drivetrain();
  front_casters();
  rear_power_bay();
  basket_and_baffle(solid_walls = false, fold_bail = true);
  intake_static();
  translate([P1_X, 0, P1_Z]) roller_at_origin();
  emerald_funnel_bows();
  arch_mast_and_phone(fold_angle = 90);
} else if (PART == "v50_cheek_x2") {
  stl_cheek(1);
} else if (PART == "v50_intake_motor_bracket") {
  stl_intake_motor_bracket();
} else if (PART == "v50_swingarm_x2") {
  stl_swingarm();
} else if (PART == "v50_belt_grit_cap") {
  stl_belt_grit_cap();
} else if (PART == "v50_radar_tof_brow") {
  stl_radar_tof_brow();
} else if (PART == "v50_caster_dome_x2") {
  stl_caster_dome();
} else if (PART == "v50_motor_encoder_shroud_x2") {
  stl_motor_encoder_shroud();
} else if (PART == "v50_chassis_front_baffle") {
  stl_chassis_front_baffle();
} else if (PART == "v50_mast_portal_hinge_base") {
  stl_mast_portal_hinge_base();
} else if (PART == "v50_phone_cradle_white_asa") {
  stl_phone_cradle_white_asa();
} else if (PART == "v50_phone_visor_white_asa") {
  stl_phone_visor_white_asa();
} else if (PART == "v50_cg_grab_handle_x2") {
  stl_cg_grab_handle();
} else if (PART == "v50_ryobi_dock_base") {
  stl_ryobi_dock_base();
} else if (PART == "v50_estop_electronics_box") {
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
  emerald_funnel_bows();
  arch_mast_and_phone(fold_angle = 0);
  ref_balls();
}
