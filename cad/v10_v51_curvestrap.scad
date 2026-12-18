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
WHEEL_R    = 50.0;
WHEEL_W    = 24.0;
WHEEL_IN_Y = 178.0;
WHEEL_OUT_Y= 202.0;

DECK_Z0    = 20.0;
DECK_T     = 6.0;
DECK_Z1    = DECK_Z0 + DECK_T; // 26.0 (6 mm Birch/HDPE flat sheet deck)

CHUTE_HY   = 46.0;  // 92 mm clear chute width
CHEEK_OUTY = 64.0;
CHEEK_FX   = 208.0;
CHEEK_Z1   = 136.0;

ARM_PIV_X  = 115.0;
P1_X       = 190.0;
P1_Z       = 92.0;
MOT_ECC_X  = P1_X - 7.0; // 183.0 mm
FLAP_R     = 51.0;

RAMP_LX    = 185.0;
RAMP_LZ    = 6.8;
RAMP_CX    = 105.0;
RAMP_CZ    = 56.0;

CAST_X     = 146.0;
CAST_HY    = 132.0;

BASK_X0    = -194.0;
BASK_X1    = 100.0;
BASK_HY    = 148.0;
BASK_Z1    = 220.0;
BAFFLE_X   = 105.0;
BAFFLE_Z1  = 200.0;

HINGE_Z    = 234.0; // Rev S: -90 deg backward carry-handle fold clears Z=220 bin by 4 mm (lens stays exact Z=454.4!)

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

// 1. Flat 6 mm Birch/HDPE Sheet Deck (flared front corner [192,±178]->[200,±154])
module sheet_deck() {
  color([0.74, 0.62, 0.44])
  translate([0, 0, DECK_Z0])
    linear_extrude(height = DECK_T)
      difference() {
        polygon(points = [
          [-285,  162], [-277,  170], [ 105,  170], [ 118,  178],
          [ 170,  178], [ 172,  181], [ 194,  181], [ 200,  154],
          [ 200,   64], [ CHEEK_FX,  64], [ CHEEK_FX, -64], [ 200, -64],
          [ 200, -154], [ 194, -181], [ 172, -181], [ 170, -178],
          [ 118, -178], [ 105, -170], [-277, -170], [-285, -162]
        ]);
        translate([BAFFLE_X, -CHUTE_HY])
          square([CHEEK_FX - BAFFLE_X + 5, CHUTE_HY * 2]);
        for (sgn = [-1, 1]) {
          translate([CAST_X, sgn * CAST_HY]) circle(r = 34);
        }
      }

  // Coroplast Bin Corner Locator Tabs + Nylon Webbing Chassis Carry-Handle Cleats (X=-25..+55, Y=±160)
  color([0.22, 0.25, 0.30])
  for (sgn = [-1, 1]) {
    translate([-191, sgn * 153, DECK_Z1 + 8]) cube([10, 6, 16], center = true);
    translate([  86, sgn * 153, DECK_Z1 + 8]) cube([10, 5, 16], center = true);
    // Low-profile chassis webbing carry cleats (100 mm span, folds flat clear of bin & fenders!)
    translate([-25, sgn * 160, DECK_Z1]) rounded_box(16, 12, 8, 2);
    translate([ 55, sgn * 160, DECK_Z1]) rounded_box(16, 12, 8, 2);
  }
}

// 2. Hard-Court Smooth PU Rear Drive Wheels + Axle-Cutout Motor Shrouds w/ Deck Mounting Ears
module drivetrain() {
  for (sgn = [-1, 1]) {
    y_in  = sgn > 0 ? WHEEL_IN_Y : -WHEEL_OUT_Y;
    y_out = sgn > 0 ? WHEEL_OUT_Y : -WHEEL_IN_Y;
    color([0.12, 0.13, 0.15]) cyl_y(AXLE_X, y_in, y_out, 50, WHEEL_R);
    color([0.65, 0.68, 0.74]) cyl_y(AXLE_X, sgn > 0 ? 164 : -178, sgn > 0 ? 178 : -164, 50, 9.0);
    color([0.45, 0.50, 0.56]) cyl_y(AXLE_X, sgn > 0 ? 102 : -164, sgn > 0 ? 164 : -102, 50, 18.5);
    color([0.78, 0.28, 0.52]) cyl_y(AXLE_X, sgn > 0 ? 84 : -102, sgn > 0 ? 102 : -84, 50, 18.0);
    color([0.22, 0.25, 0.29])
    translate([AXLE_X, sgn * 123, DECK_Z1])
      difference() {
        union() {
          rounded_box(66, 90, 50, 6);
          for (dx = [-22, 22]) translate([dx, 0, 0]) rounded_box(16, 102, 5, 2);
        }
        translate([0, 0, -1]) rounded_box(58, 82, 46, 4);
        translate([0, sgn * 45, 24]) rotate([90, 0, 0]) cylinder(h = 16, r = 12, center = true);
      }
  }
}

// 3. True 360° Ø38 mm PU Swivel Casters in 54 mm Stack-Height Top-Hat Domes w/ Top Plate Bolt Holes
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

// 4. Unobstructed Vertical Ryobi 18V Bay (±Y Ears Clear of Bumper/Bin/Buck/Box) + 64 mm Tall E-Stop Box
module rear_power_bay() {
  color([0.18, 0.20, 0.23]) translate([-239, 0, DECK_Z1]) {
    rounded_box(82, 138, 42, 5);
    for (dx = [-25, 25]) translate([dx, 0, 0]) rounded_box(16, 162, 5, 2); // ±Y ears @ Y=±75 (11+ mm clear!)
  }
  color([0.62, 0.85, 0.18]) translate([-239, 0, DECK_Z1 + 42]) rounded_box(78, 134, 68, 6);

  // -Y Side: 12V/10A Buck Converter (Y=-120)
  color([0.28, 0.31, 0.36]) translate([-240, -120, DECK_Z1]) rounded_box(64, 56, 30, 3);

  // +Y Side: 64 mm Tall Electronics Box (internal deck-bolt flanges -> strict Y=+88..+154 footprint, 0 fender clash!)
  color([0.20, 0.28, 0.38]) translate([-240, 121, DECK_Z1]) rounded_box(78, 66, 64, 4);
  color([0.92, 0.78, 0.10]) translate([-255, 132, DECK_Z1 + 64]) cylinder(h = 12, r = 20, $fn = 24);
  color([0.85, 0.12, 0.14]) translate([-255, 132, DECK_Z1 + 76]) cylinder(h = 16, r = 18, $fn = 24);

  // Full-Width Protective Rear Bumper (Y=-160..+160)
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
      // Rear-bolt flanges (X=101..109, Z=144..166) bolt horizontally (+X) into X=109 mast portal legs (100% open rear wrench access!)
      translate([BAFFLE_X - t, y0, 144]) cube([8, CHEEK_OUTY - CHUTE_HY, 22]);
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
    translate([BASK_X1 - t, -CHUTE_HY, 140])           cube([t, CHUTE_HY*2, BAFFLE_Z1 - 140]);
  }
  if (!solid_walls) {
    // Rev T: 12x12 mm aluminum perimeter top-rim frame (Z=208..220) — carries all leg & bail torque (0 Coroplast tearing!)
    color([0.74, 0.78, 0.82]) {
      for (sgn = [-1, 1])
        translate([BASK_X0, sgn > 0 ? BASK_HY - 2 : -BASK_HY - 10, BASK_Z1 - 12]) cube([BASK_X1 - BASK_X0, 12, 12]);
      translate([BASK_X0 - 4, -BASK_HY, BASK_Z1 - 12]) cube([10, BASK_HY * 2, 12]);
      translate([BASK_X1 - 6, -BASK_HY, BASK_Z1 - 12]) cube([10, BASK_HY * 2, 12]);
    }
    // Rev T: Self-closing one-way 2 mm HDPE gravity gate inside front chute window (X=95, Z=56..138 -> zero ball spill when lifted!)
    color([0.92, 0.38, 0.12]) {
      translate([94.5, -45, 56]) cube([2.0, 90, 82]);
      cyl_y(95.5, -46, 46, 138, 2.2); // Top gravity hinge pin
    }
    // Wire fingers at X=94.0->93.0 (X_max=95.5 < 96.0 Coroplast front wall -> 0.5 mm clear!)
    color([0.70, 0.74, 0.80]) {
      for (ty = [-28, 0, 28]) rod([94.0, ty, 138], [93.0, ty, 44], 1.5);
      rod([94.0, -46, 138], [94.0, 46, 138], 2.0);
    }
    color([0.16, 0.58, 0.42]) {
      if (fold_bail) {
        rod([-42, -143.5, BASK_Z1 - 4], [-72, -90, BASK_Z1 - 4], 3.5);
        rod([-42,  143.5, BASK_Z1 - 4], [-72,  90, BASK_Z1 - 4], 3.5);
        rod([-72, -90, BASK_Z1 - 4],    [-72,  90, BASK_Z1 - 4], 4.0);
      } else {
        rod([-42, -143.5, BASK_Z1], [-42, -90, BASK_Z1 + 24], 3.5);
        rod([-42,  143.5, BASK_Z1], [-42,  90, BASK_Z1 + 24], 3.5);
        rod([-42, -90, BASK_Z1 + 24], [-42,  90, BASK_Z1 + 24], 4.0);
      }
    }
    basket_folding_legs(anim = 0.0);
  }
}

function clamp01(v) = v < 0 ? 0 : (v > 1 ? 1 : v);
function lerp3(a, b, t) = [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
function unit3(v) = let(L = sqrt(v[0]*v[0] + v[1]*v[1] + v[2]*v[2])) L > 1e-6 ? [v[0]/L, v[1]/L, v[2]/L] : [0, 0, -1];
function add3(a, b) = [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
function scale3(v, s) = [v[0]*s, v[1]*s, v[2]*s];

module basket_folding_legs(anim = 0.0) {
  // Rev U: Exact 3-Stage Kinematic Paired Shock-Corded U-Legs (5 sec unfold, 0 wobble, 0 clay-grit jam, 0 motor clash!)
  // - anim 0.00->0.35: Front (Z=206, -X) & Rear (Z=186, +X) 265 mm upper aluminum legs swing 90 deg down into 11 deg outward splay stops!
  // - anim 0.35->0.75: Rigid lower aluminum U-skid (2x lower legs + bottom foot-skid bar) swings down 180 deg on bright orange 4 mm internal shock-cords!
  // - anim 0.75->1.00: Internal bungee auto-snaps stepped metal ferrules 28 mm straight up into upper tubes (click-click! 764 mm / 30.1" rim height!)
  t1 = clamp01(anim / 0.35);
  t2 = clamp01((anim - 0.35) / 0.40);
  t3 = clamp01((anim - 0.75) / 0.25);

  for (sgn = [-1, 1]) {
    // 1. Permanently riveted orange corner hinge blocks on 12x12 mm aluminum top rim (staggered 20 mm in Z -> 0 overlap when folded!)
    pf0 = [  84, sgn * 154, 206];
    pr0 = [-178, sgn * 154, 186];
    color([0.92, 0.38, 0.12]) {
      translate([pf0[0], pf0[1], pf0[2]]) cube([18, 13, 16], center = true);
      translate([pr0[0], pr0[1], pr0[2]]) cube([18, 13, 16], center = true);
      // Mid-side orange snap-clip retaining folded legs cleanly at 1.10 m/s
      translate([-47, sgn * 154, 152]) cube([20, 12, 16], center = true);
    }

    // 2. Stage 1: Front & Rear 265 mm upper legs swing smoothly along exact spherical arc (L=265 mm) from horizontal -> 11 deg splayed down
    df_fold = [-1.0, 0.0, 0.0];
    df_open = unit3([ 55.0, sgn * 55.0, -254.0]);
    df_cur  = unit3(lerp3(df_fold, df_open, t1));
    pf_m    = add3(pf0, scale3(df_cur, 265.0));

    dr_fold = [ 1.0, 0.0, 0.0];
    dr_open = unit3([-55.0, sgn * 55.0, -254.0]);
    dr_cur  = unit3(lerp3(dr_fold, dr_open, t1));
    pr_m    = add3(pr0, scale3(dr_cur, 265.0));

    color([0.76, 0.80, 0.84]) {
      rod(pf0, pf_m, 6.2);
      rod(pr0, pr_m, 6.2);
    }
    // Orange ferrule collar rings at lower ends of upper tubes
    color([0.92, 0.38, 0.12]) {
      translate(pf_m) sphere(r = 7.6, $fn = 16);
      translate(pr_m) sphere(r = 7.6, $fn = 16);
    }

    // 3. Stage 2 & 3: Rigid Lower Aluminum U-Skid (2x 295 mm lower legs + bottom horizontal foot-skid bar + black rubber court feet)
    // Folded rest pose tucked cleanly flat at Z=128..162, |Y|=156 (52 mm ABOVE Z=76 motor shrouds!)
    gap = 34.0 * (1.0 - t3); // 34 mm visible shock-cord gap before Stage 3 bungee auto-snap!
    pf_lo_open_top = add3(pf_m, scale3(df_open, gap));
    pr_lo_open_top = add3(pr_m, scale3(dr_open, gap));
    pf_lo_open_bot = add3(pf_lo_open_top, scale3(df_open, 295.0));
    pr_lo_open_bot = add3(pr_lo_open_top, scale3(dr_open, 295.0));

    // When t1 ramps 0->1, folded U-skid rides outward smoothly; as t2 ramps 0->1, it flips 180 deg down into alignment!
    pf_lo_fold_top = [-155, sgn * (157 + 18 * t1), 156 - 20 * t1];
    pr_lo_fold_top = [  65, sgn * (157 + 18 * t1), 156 - 20 * t1];
    pf_lo_fold_bot = [-155, sgn * (157 + 18 * t1), 124 - 20 * t1];
    pr_lo_fold_bot = [  65, sgn * (157 + 18 * t1), 124 - 20 * t1];

    pf_lt = lerp3(pf_lo_fold_top, pf_lo_open_top, t2);
    pr_lt = lerp3(pr_lo_fold_top, pr_lo_open_top, t2);
    pf_lb = lerp3(pf_lo_fold_bot, pf_lo_open_bot, t2);
    pr_lb = lerp3(pr_lo_fold_bot, pr_lo_open_bot, t2);

    // Bright safety-orange 4 mm internal shock-cords visibly tethering upper leg tips to lower U-skid ferrules!
    if (t3 < 0.98) {
      color([1.0, 0.32, 0.05]) {
        rod(pf_m, pf_lt, 2.4);
        rod(pr_m, pr_lt, 2.4);
      }
      // Stepped silver plug-in metal ferrules protruding 16 mm from top of lower U-skid
      color([0.60, 0.64, 0.68]) {
        rod(pf_lt, lerp3(pf_lt, pf_m, 0.45), 4.2);
        rod(pr_lt, lerp3(pr_lt, pr_m, 0.45), 4.2);
      }
    }

    // Rigid Lower Aluminum U-Skid (left/right closed trapezoid — ZERO front-to-back wobble!)
    color([0.76, 0.80, 0.84]) {
      rod(pf_lt, pf_lb, 5.8);
      rod(pr_lt, pr_lb, 5.8);
      rod(pf_lb, pr_lb, 5.8); // Permanent rigid bottom aluminum foot-skid bar!
    }
    // Non-slip black rubber court feet on the foot-skid corners
    color([0.14, 0.16, 0.19]) {
      translate(pf_lb) sphere(r = 10.0, $fn = 16);
      translate(pr_lb) sphere(r = 10.0, $fn = 16);
    }
  }
}

// 6. Hard-Court Cheeks + Outboard Stub Pivot Pins (100% OPEN CHUTE!) + Direct-Drive Swingarms + Hood + Brow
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

  // +Y Direct-Drive Swingarm: 3x M3 @ 120/180/240 deg + 20.5 mm inner hood w/ end cap & coupler access slot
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
      cyl_y(MOT_ECC_X, 78, 164, P1_Z, 20.5); // 2.0 mm radial motor gap, 4.5 mm coupler gap!
      cyl_y(MOT_ECC_X, 162, 170, P1_Z, 6.0); // Rear motor wire exit in end cap
      translate([MOT_ECC_X - 30, 77, P1_Z - 30]) cube([60, 94, 24]);
      translate([P1_X - 4, 82, P1_Z + 10]) cube([10, 9, 18]); // Coupler Allen-key access slot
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
    translate([173, sgn * 55, 140]) cube([14, 16, 8], center = true); // Open-top cheek bolt tab @ X=173 (26 mm headroom!)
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
//     18.4 deg monotonic rearward slope (265,156)->(253,192) = 0 C-hook, 0 lower overhang;
//     Z=197.5 brow-bypass plateau (Z_bot=194.0 -> 2.0 mm above Z=192 brow, 53 mm outboard of folded mast!);
//     DUAL non-metallic Ø5 mm fiberglass/nylon rods @ (265,156) & (253,192) (37.9 mm span < 45 mm net mesh!)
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
  translate([188, 158]) circle(r = 6.5, $fn = 20); // Brow post mount boss (8 mm above Z=150 cheek bolt!)
  translate([118, 179]) circle(r = 6.5, $fn = 20); // Mast portal mount boss (4.8 mm below Z=186!)
  translate([265, 156]) circle(r = 5.0, $fn = 20); // Lower blind pocket boss (2.4 mm wall, +3.14 deg VFOV clear!)
  translate([253, 192]) circle(r = 5.0, $fn = 20); // Upper blind pocket boss (2.4 mm wall, +3.36 deg VFOV clear!)
}

module net_glide_arch() {
  color([0.92, 0.44, 0.12]) {
    for (sgn = [-1, 1]) {
      y_in = sgn > 0 ? 63 : -69;
      z_pock = sgn > 0 ? 2 : -1; // Opens INWARD (|Y|=63..67) on both sides; sealed 2 mm outer cap @ |Y|=67..69!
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
    // Dual non-metallic fiberglass/nylon Ø5 mm cross-rods seated inside inward blind pockets (|Y|=-67..+67)
    cyl_y(265, -67, 67, 156, 2.5);
    cyl_y(253, -67, 67, 192, 2.5);
  }
}

module roller_at_origin() {
  color([0.74, 0.78, 0.84]) cyl_y(0, -79, 90, 0, 7.35);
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

WING_FOLD = 0; // 0.0 = court-ready flush-width bows (|Y|=212.5), 1.0 = 5-sec slide-off bows stowed inside basket (-5.0" shorter!)
MAST_FOLD = 0; // 0.0 = upright 27-deg camera mast (Z_lens=454.4), 1.0 = folded -90 deg BACKWARD into 20 kg carry-handle catch!

// 7. Rev S2 Flush-Width (|Y|=212.5 mm) Curved HDPE Bows + 5-Sec Slide-Off Basket Stow (0 collisions, 0 length cheat!)
module curved_amortized_straps() {
  for (sgn = [-1, 1]) {
    // Full flush-width curved closed-loop bow (|Y|=211.5 -> 212.7 mm outer face = exact flush rub-line with rear fenders!)
    bow_pts = [
      [226.0, sgn *  59.5], // Clips onto Part B bayonet @ (226, ±59.5) (AS5600 hinge stays permanently mounted!)
      [260.0, sgn *  96.0],
      [298.0, sgn * 136.0],
      [327.3, sgn * 158.5],
      [338.0, sgn * 181.5], // Blunt R=30 nose (shifted +8.5 mm -> flush |Y|=212.7!)
      [335.2, sgn * 194.2],
      [327.3, sgn * 204.5],
      [308.0, sgn * 211.5],
      [250.0, sgn * 211.5],
      [184.0, sgn * 211.5], // Mid standoff captive thumb-latch @ (184, ±211.5)
      [135.0, sgn * 211.5]
    ];

    if (WING_FOLD < 0.5) {
      color([0.12, 0.74, 0.48]) {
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
      // Rev S2: Flush +38 mm closed-loop 1.5 mm thin 95A TPU corner teardrop (|Y|_outer=212.4 mm — flush inside rear fender!)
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
      // Rev U: 2-Piece Carry In-Bay Wing Dock — after lifting full 30-ball basket out first, both detached wings drop vertically
      // into slim matte-charcoal slots INSIDE the empty basket bay (|Y|=115..140, X=-160..+90, Z=30..114) flanking the folded handle!
      // Zero wings inside ball basket, zero front overhang, zero side protrusions!
      color([0.18, 0.21, 0.25]) {
        translate([-125, sgn * 128, DECK_Z1]) rounded_box(24, 24, 18, 3);
        translate([  55, sgn * 128, DECK_Z1]) rounded_box(24, 24, 18, 3);
      }
      translate([-35, sgn * 128, 32])
        color([0.12, 0.74, 0.48])
          rounded_box(250, 18, 82, 6);
      translate([-168, sgn * 128, 36])
        color([0.85, 0.28, 0.10])
          rounded_box(32, 12, 70, 5);
    }

    // Stiffened mid standoff @ (184, ±174 -> ±211.5, 40.5 mm reach, 12 mm foot) + rear slip-in U-pocket @ (72, ±185)
    color([0.18, 0.22, 0.26]) {
      translate([184, sgn * 174, DECK_Z1]) rounded_box(18, 12, 6, 2);
      rod([184, sgn * 174, 32], [184, sgn * 210.5, 32], 3.8);
      rod([184, sgn * 174, 32], [184, sgn * 174.0, 74], 3.8);
      rod([184, sgn * 174, 74], [184, sgn * 210.5, 74], 3.8);
      translate([72, sgn * 164, DECK_Z1]) rounded_box(18, 22, 6, 2);
      translate([72, sgn * 181.5, DECK_Z1]) rounded_box(18, 4, 24, 1.5);
    }

    // Rev R5/U: Full C-yoke non-contact AS5600 hinge @ (226, ±59.5, Z=6..126.5) — stays permanently mounted when bow slides off!
    color([0.15, 0.17, 0.21]) {
      translate([218, sgn * 59.5,   6.0]) rounded_box(24, 15, 6.0, 2);
      translate([226, sgn * 59.5,  12.5]) cylinder(h = 102.0, r = 5.0, $fn = 24);
      translate([226, sgn * 59.5, 116.0]) rounded_box(28, 28, 10.5, 2);
    }
    color([0.85, 0.28, 0.10])
      translate([226, sgn * 59.5, 112.0]) cylinder(h = 2.5, r = 3.0, $fn = 20);
  }
  rear_wheel_side_guards();
}

module rear_wheel_side_guards() {
  // FULL CLOSED-LOOP RIGID ASA OUTER WHEEL FENDERS (Z=10..72, Y=±210.5 -> 6.3 mm tire clearance!)
  // Monotonic rear return (-208,±210.5)->(-226,±172.5), symmetric ±Y gussets solidly inside wall!
  for (sgn = [-1, 1]) {
    fpts = [
      [-50,  sgn * 172.5],
      [-68,  sgn * 196.0],
      [-90,  sgn * 210.5],
      [-208, sgn * 210.5],
      [-220, sgn * 194.0],
      [-226, sgn * 172.5]
    ];
    color([0.12, 0.74, 0.48])
    for (i = [0 : len(fpts) - 2]) {
      hull() {
        translate([fpts[i][0],   fpts[i][1],   10]) cylinder(h = 62, r = 2.2, $fn = 12);
        translate([fpts[i+1][0], fpts[i+1][1], 10]) cylinder(h = 62, r = 2.2, $fn = 12);
      }
    }
    color([0.20, 0.24, 0.28]) {
      translate([-66,  sgn * 163, DECK_Z1]) rounded_box(32, 14, 6, 2);
      translate([-215, sgn * 163, DECK_Z1]) rounded_box(28, 14, 6, 2);
      hull() {
        translate([-72, sgn * 170, DECK_Z1 + 23]) cube([5, 4, 46], center = true);
        translate([-86, sgn * 207, DECK_Z1 + 23]) cube([5, 3, 46], center = true);
      }
      hull() {
        translate([-214, sgn * 170, DECK_Z1 + 23]) cube([5, 4, 46], center = true);
        translate([-208, sgn * 207, DECK_Z1 + 23]) cube([5, 3, 46], center = true);
      }
    }
  }
}

// 8. Rev U: 2-Piece Carry Pure-Cantilever Briefcase Mast (ZERO Rear U-Arch! 15x15 Square Steel Tube Crossbeam + 30 mm Pin Spacing + 0.00 mm Camera Shift)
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
    // Rev U: Zero Rear U-Arch! 100% Continuous Anti-Torsion Steel Cantilever Load Path for 5.5 kg empty chassis (3x shock = 162 N):
    // - 2x vertical 12x3 mm steel tie-straps @ X=128 (Z=20..186) + outboard under-deck compression L-feet (|Y|=63..77, Z=17..20)
    // - 15x15x1.5 mm closed square steel tube crossbeam @ Z=186..201 (>25x torsional stiffness vs flat bar!)
    // - 2x 26x3.0 mm steel clevis plates (X=105..131, |Y|=13.0, Z=201..274) w/ 30 mm vertical M5 pin spacing ((118,234) & (118,264))!
    color([0.72, 0.76, 0.80]) {
      translate([128.0, 0, 186.0]) rounded_box(15, 126, 15.0, 1.5); // 15x15 square steel tube crossbeam (Z=186..201)
      for (sgn = [-1, 1]) {
        translate([128.0, sgn * 54.0, DECK_Z0])     rounded_box(12, 3.0, 166, 1);
        translate([128.0, sgn * 70.0, DECK_Z0 - 3]) rounded_box(16, 14, 3.0, 1);
        translate([118.0, sgn * 12.5, 201.0])       rounded_box(28, 3.0, 73.0, 1.5); // Tall steel clevis Z=201..274!
      }
    }
  }
  // Dual M5 quick-release steel lock pins spaced 30 mm apart (zero ASA knuckle, direct metal-to-metal shear!)
  color([0.88, 0.38, 0.14]) {
    cyl_y(118, -18, 18, HINGE_Z, 5.0);        // Lower pivot pin @ Z=234
    cyl_y(118, -18, 18, HINGE_Z + 30.0, 5.0); // Upper upright lock pin @ Z=264 (folded lock pin @ X=148, Z=234!)
  }

  translate([118, 0, HINGE_Z])
    rotate([0, fold_angle, 0])
      translate([-118, 0, -HINGE_Z]) {
        color([0.76, 0.80, 0.84]) {
          // Rev U: Solid-core-plugged 2020 aluminum bar runs straight down to Z=224 (no ASA knuckle!) up to Z=459 (+35 mm for balanced CG grip!)
          // Upright camera lens remains at EXACT [179.8, 54.0, 454.4] @ 27.0 deg (0.00 mm shift!)
          translate([118, 0, HINGE_Z - 10]) rounded_box(20, 20, 459 - (HINGE_Z - 10), 2);
          if (abs(fold_angle) < 45)
            color([0.26, 0.29, 0.34])
              translate([128, 0, 380]) stl_mast_neck_arm();
        }
        // Ergonomic safety-orange U-channel briefcase grip (Z_upright=355..450 -> sits over empty chassis CG when folded -90 deg!)
        // Leaves +X T-slot open for Z=380 phone neck arm!
        color([0.92, 0.38, 0.12])
          translate([115, 0, 355]) rounded_box(18, 26, 95, 4);

        // Unified 27.0 deg downward pitch — DEEP-SHADE WHITE ASA CRADLE (pops off via M5 thumb-knob into bin when carrying!)
        if (abs(fold_angle) < 45)
        translate([162, 0, 441])
          rotate([0, 27, 0]) {
            color([0.94, 0.95, 0.96]) {
              difference() {
                union() {
                  difference() {
                    translate([-8, 0, 2]) cube([6, 164, 88], center = true);
                    // Split wide-open -X OLED/breeze window leaving 22 mm vertical bridge (Y=+20..+42) for Y=+31 Velcro (4.0 mm webs, 0 neck overlap!)
                    translate([-8, -19, 0]) cube([10, 78, 56], center = true); // Y=-58..+20
                    translate([-8,  54, 0]) cube([10, 24, 56], center = true); // Y=+42..+66
                    // Velcro slots: -Y @ Y=-68, +Y @ Y=+31 (Y=+24..+38 -> 0.00 mm overlap w/ Y=±24 neck arm, >11 mm clear of 0.5x lens!)
                    for (sy = [-68, 31]) for (sz = [-1, 1])
                      translate([-8, sy, sz * 28]) cube([10, 14, 4], center = true);
                  }
                  translate([2, 0, -41])    cube([18, 164, 4], center = true);
                  translate([1, -80, 0])    cube([16, 4, 82], center = true);
                  translate([-1, 80, -36])  cube([20, 4, 14], center = true); // +Y flat-on-bed anti-slip stop lip!
                  translate([3, 0, 43])     cube([18, 36, 5], center = true);
                  // Support-free 45-deg top-center 3 mm downward retaining lip (prevents forward phone pitch at 27 deg!)
                  hull() {
                    translate([10, 0, 43.0]) cube([3, 36, 2], center = true);
                    translate([10, 0, 38.0]) cube([3, 36, 2], center = true);
                    translate([ 6, 0, 43.0]) cube([3, 36, 2], center = true);
                  }
                  // Extended 35 mm deep white ASA sun visor (X=-11..+24 -> shades rear glass, >51 deg clear of 0.5x lens!)
                  translate([6.5, 0, 45.5]) cube([35, 164, 3], center = true);
                  translate([10, 0, -38])   cube([3, 164, 6], center = true);
                }
                // Outboard Y=±18 M4 cradle mounting holes (8 mm clear of 2020 mast, matches stl_mast_neck_arm()!)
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
// 9. Printable Individual ASA Part Modules (17 Complete, Bed-Oriented, Watertight!)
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
    translate([ARM_PIV_X, P1_Z, -1]) cylinder(h = CHEEK_OUTY - CHUTE_HY + 2, r = 4.2);
    // Open-access top M4 self-tapping pilot holes (Ø3.3 mm) for mast portal tab (X=142) & brow post tab (X=173)!
    translate([142, CHEEK_Z1 - 6, 9]) rotate([90, 0, 0]) cylinder(h = 16, r = 1.65, center = true, $fn = 16);
    translate([173, CHEEK_Z1 - 6, 9]) rotate([90, 0, 0]) cylinder(h = 16, r = 1.65, center = true, $fn = 16);
    // Rev R4: 2x M4 side-mount pilot holes (Ø3.3 mm) for C-yoke hinge tabs at (202, Z=30) & (202, Z=122) — clear of swingarm!
    translate([202,  30, CHEEK_OUTY - CHUTE_HY - 10]) cylinder(h = 12, r = 1.65, $fn = 16);
    translate([202, 122, CHEEK_OUTY - CHUTE_HY - 10]) cylinder(h = 12, r = 1.65, $fn = 16);
    // Rev S4: 13x3.5 mm vertical steel tie-strap pass-through slot @ X=121.5..134.5 (+2.3 mm clear of X=119.2 pivot bore, +5.3 mm clear of X=142 bolt!)
    translate([121.5, 5, 6.25]) cube([13, 134, 3.5]);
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
  difference() {
    union() {
      rounded_box(66, 90, 50, 6);
      for (dx = [-22, 22]) translate([dx, 0, 0]) rounded_box(16, 102, 5, 2);
    }
    translate([0, 0, -1]) rounded_box(58, 82, 46, 4);
    translate([0, 45, 24]) rotate([90, 0, 0]) cylinder(h = 16, r = 12, center = true);
    for (dx = [-22, 22]) for (dy = [-47, 47])
      translate([dx, dy, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
  }
}

module stl_chassis_front_baffle() {
  // 100% FLAT-ON-BED PRINT: 4 mm baffle plate lies flat on Z_stl=0..4, rear-bolt flanges grow Z_stl=0..8 w/ horizontal M4 holes!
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
            // Horizontal +X M4 clearance hole + support-free 45-deg flush countersink (X=101.0 -> 1.0 mm clear of lift-out bin!)
            translate([105, sgn * 55, 155]) rotate([0, 90, 0]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
            translate([100.9, sgn * 55, 155]) rotate([0, 90, 0]) cylinder(h = 2.7, r1 = 4.3, r2 = 1.6, $fn = 24);
          }
        }
}

module stl_chassis_lower_sill_and_ramp() {
  // Lower sill + 80 mm ramp w/ side cheek-mounting ears (M4) + ALL 4x 30 mm slotted webbing carry cleats (dx=±11 M4)!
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
  translate([-118, 0, -CHEEK_Z1])
  difference() {
    union() {
      for (sgn = [-1, 1]) {
        translate([123, sgn * 55, CHEEK_Z1]) rounded_box(28, 16, 42, 2);
        // Open-top front cheek-bolt tab @ X=136..148 (X=142 M4 bolt -> 5.3 mm clear of X=128 tie-strap slot!)
        translate([142, sgn * 55, CHEEK_Z1]) rounded_box(12, 16, 8, 2);
      }
      translate([123, 0, 170]) rounded_box(28, 126, 16, 2);
      translate([118, 0, 186]) rounded_box(20, 20, HINGE_Z - 186 - 10, 2);
      translate([112.0, 0, HINGE_Z - 12]) rounded_box(14, 32, 4.5, 2);
      for (sgn = [-1, 1]) {
        translate([118, sgn * 13.25, HINGE_Z - 12]) rounded_box(26, 5.5, 22, 2);
        translate([124.0, sgn * 13.25, HINGE_Z + 6]) rounded_box(14, 5.5, 12, 2);
      }
    }
    cyl_y(118, -18, 18, HINGE_Z, 2.7);
    cyl_y(123, -18, 18, HINGE_Z + 10, 2.7);
    for (sgn = [-1, 1]) {
      // Open-top vertical M4 clearance @ X=142 into cheek pilot!
      translate([142, sgn * 55, CHEEK_Z1 + 4]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
      // Horizontal +X M4 self-tapping pilot (Ø3.3 mm) @ (X=108..120, Y=±55, Z=155) for rear baffle flange!
      translate([114, sgn * 55, 155]) rotate([0, 90, 0]) cylinder(h = 12, r = 1.65, center = true, $fn = 16);
      // Rev S5: 13x3.5 mm vertical steel tie-strap full-through slot @ X=128 (X=121.5..134.5, Z=135..187, +1.5 mm clear of X=120 baffle screw!)
      translate([128.0, sgn * 54.0, 161]) cube([13, 3.5, 52], center = true);
    }
    // Rev S5: 15x128x3.5 mm horizontal steel bridge-bar seat notch @ X=120.5..135.5, Z=185.75..189.25 (0 mm solid clash w/ 20x20 ASA tower!)
    translate([128.0, 0, 187.5]) cube([15, 128, 3.5], center = true);
    // Horizontal Y-axis M4 self-tapping pilots (Ø3.3 mm) @ (118, 179) for outer-flush net glide arch!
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
  // Stepped T-tongue 27.0 deg downward-pitch neck mount (100% flat on Z_stl=0, support-free, 0.00 mm assembly match!)
  // - Lower 0 deg vertical mast tongue (Z_stl=0..16, Y=±10): M5 @ (3,0,8) has flat bolt seat, 5.3 mm walls, 9.7 mm below shelf!
  // - Upper 27.0 deg outboard flange (Z_stl=24..44, Y=±24): M4 self-tapping pilots (r=1.65) @ (8.31,±18,34.81), 3.11 mm roof wall!
  difference() {
    union() {
      // Lower 0 deg vertical M5 tongue (X=0..6, Y=-10..+10, Z=0..16)
      translate([0, -10, 0]) cube([6, 20, 16]);
      // True 45.0-deg support-free flare transition (Z=12..26, dY=14 mm -> 45.0 deg, 0.29 mm clear behind cradle backplate!)
      hull() {
        translate([0, -10, 12]) cube([6, 20, 1]);
        translate([0, -24, 26]) cube([4, 48, 1]);
      }
      // Upper 27.0 deg tilted cradle mount block (flush with Z_stl=44 / Z_world=424 mast top!)
      hull() {
        translate([0, -24, 26]) cube([4, 48, 18]);
        // Exact cradle backplate face (passes through bolt point (8.31, ±18, 34.81) at 27.0 deg!)
        translate([8.31, 0, 34.81]) rotate([0, 27, 0]) translate([-0.5, 0, 0]) cube([1, 48, 16], center = true);
      }
    }
    // Lower 0 deg M5 bolt bore (flat seat, 5.3 mm solid bottom/top walls, open +X wrench access!)
    translate([3, 0, 8]) rotate([0, 90, 0]) cylinder(h = 12, r = 2.7, center = true, $fn = 20);
    // Upper outboard Y=±18 M4 self-tapping ASA pilots (Ø3.3 mm, 8 mm clear of 2020 mast, 3.11 mm solid roof wall!)
    for (sgn = [-1, 1]) {
      translate([8.31, sgn * 18, 34.81]) rotate([0, 117, 0]) cylinder(h = 22, r = 1.65, center = true, $fn = 16);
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
  // 2-PART OPEN-TOP BOX + BOLT-ON E-STOP LID (printed flat side-by-side on Z=0, solid M3 walls @ ±31,±29!)
  difference() {
    rounded_box(78, 66, 59, 4);
    translate([0, 0, 5]) rounded_box(70, 58, 56, 3);
    translate([36, 0, 14]) cube([12, 24, 16], center = true);
    for (dx = [-28, 28]) for (dy = [-22, 22])
      translate([dx, dy, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
    for (dx = [-31, 31]) for (dy = [-29, 29])
      translate([dx, dy, 48]) cylinder(h = 12, r = 1.6, $fn = 14); // Solid wall clear of r=3 inner corner!
  }
  translate([86, 0, 0])
  difference() {
    rounded_box(78, 66, 5, 4);
    translate([-15, 11, -1]) cylinder(h = 8, r = 11.2, $fn = 24);
    for (dx = [-31, 31]) for (dy = [-29, 29])
      translate([dx, dy, -1]) cylinder(h = 8, r = 1.7, $fn = 14);
  }
}

module stl_rear_wheel_fender() {
  // UPSIDE-DOWN 100% SUPPORT-FREE PRINT w/ coaxial Ø8.4 mm drop-in Allen/socket chimneys above all 4 M4 holes!
  translate([226, 212, 72])
  rotate([180, 0, 0])
  difference() {
    union() {
      fpts = [[-50, 172.5], [-68, 196.0], [-90, 210.5], [-208, 210.5], [-220, 194.0], [-226, 172.5]];
      for (i = [0 : len(fpts) - 2]) {
        hull() {
          translate([fpts[i][0],   fpts[i][1],   10]) cylinder(h = 62, r = 2.2, $fn = 16);
          translate([fpts[i+1][0], fpts[i+1][1], 10]) cylinder(h = 62, r = 2.2, $fn = 16);
        }
      }
      translate([-66,  163, 26]) rounded_box(32, 14, 6, 2);
      translate([-215, 163, 26]) rounded_box(28, 14, 6, 2);
      hull() {
        translate([-66, 170, 71]) cube([28, 4, 2], center = true);
        translate([-66, 163, 31]) cube([28, 12, 2], center = true);
        translate([-86, 207, 49]) cube([5, 3, 46], center = true);
      }
      hull() {
        translate([-215, 170, 71]) cube([24, 4, 2], center = true);
        translate([-215, 163, 31]) cube([24, 12, 2], center = true);
        translate([-208, 207, 49]) cube([5, 3, 46], center = true);
      }
    }
    // 4x M4 bolt holes + coaxial Ø8.4 mm vertical Allen-wrench drop-in chimneys (Z=32..75)!
    for (bx = [-74, -58, -221, -209]) {
      translate([bx, 163, 25]) cylinder(h = 10, r = 2.2, $fn = 16);
      translate([bx, 163, 32]) cylinder(h = 44, r = 4.2, $fn = 20);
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

  // PART A2 (X=42..70, Y=0..28, Z=0..10.5): Separate Bolt-On GY-AS5600 Cap (printed OPEN-TOP upright -> ZERO bridges!)
  //   - Pocket center (14, 14) aligns to pivot (226.0, ±59.5) -> body spans X_world=212..240 (4.0 mm clear of X=208 cheek!).
  //   - Rear flange X_A2=-4..0, Y_A2=6..17.5 spans X_world=208..212, |Y|=51.5..63.0 (1.0 mm clear of |Y|=64..67 Part A1 bridge!).
  //   - M3 holes @ (-2, 9.0) & (-2, 15.0) = X_world=210, |Y|=54.5 & 60.5 (0.00 mm match, 3.5 mm clear of |Y|=64 for M3 cap head!).
  //   - Wire exit notch faces OUTBOARD (+Y wall) into open air above Z<=113 swingarm!
  translate([42, 0, 0])
  difference() {
    union() {
      cube([28, 28, 10.5]);                                  // 28x28x10.5 mm cap (open top at Z_stl=10.5!)
      translate([-4, 6, 0]) cube([6, 11.5, 4.0]);            // Rear M3 flange strictly |Y|=51.5..63.0 (1.0 mm clear of bridge!)
    }
    translate([2, 2, 1.0]) cube([24, 24, 10.5]);             // 24.0x24.0 mm pocket for standard GY-AS5600 (1.0 mm floor!)
    translate([11, 25, 3.0]) cube([6, 5, 8.5]);              // 6 mm OUTBOARD I2C 4-wire exit notch (clears cheek!)
    translate([-2,  9.0, -1]) cylinder(h = 6, r = 1.7, $fn = 16); // M3 bolt #1 (0.00 mm match to Part A1!)
    translate([-2, 15.0, -1]) cylinder(h = 6, r = 1.7, $fn = 16); // M3 bolt #2 (0.00 mm match to Part A1!)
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
  arch_mast_and_phone(fold_angle = -90);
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
  // Rev U: Standalone 30-Ball Practice Feeding Hopper Mode (LEG_ANIM=0.0 folded -> 1.0 standing 30.1" waist height!)
  color([0.86, 0.89, 0.93]) translate([0, 0, -1]) cube([950, 950, 2], center = true);
  // Smoothly lift basket vertically as legs unfold below it (so feet stay right on the court floor at Z=0!)
  lift_z = 20 + 515 * clamp01((LEG_ANIM - 0.15) / 0.85);
  translate([47, 0, lift_z]) {
    basket_and_baffle(solid_walls = true, fold_bail = true);
    color([0.74, 0.78, 0.82]) {
      for (sgn = [-1, 1])
        translate([BASK_X0, sgn > 0 ? BASK_HY - 2 : -BASK_HY - 10, BASK_Z1 - 12]) cube([BASK_X1 - BASK_X0, 12, 12]);
      translate([BASK_X0 - 4, -BASK_HY, BASK_Z1 - 12]) cube([10, BASK_HY * 2, 12]);
      translate([BASK_X1 - 6, -BASK_HY, BASK_Z1 - 12]) cube([10, BASK_HY * 2, 12]);
    }
    color([0.92, 0.38, 0.12]) {
      translate([94.5, -45, 56]) cube([2.0, 90, 82]);
      cyl_y(95.5, -46, 46, 138, 2.2);
    }
    basket_folding_legs(anim = LEG_ANIM);
    color([0.84, 0.92, 0.14]) {
      for (bx = [-145, -80, -15, 50])
        for (by = [-82, 0, 82])
          for (bz = [115, 178])
            translate([bx, by, bz]) sphere(r = 33.5, $fn = 20);
    }
  }
} else if (PART == "carry_chassis") {
  // Rev U: 2-Piece Carry Empty Robot Chassis (NO rear U-arch! Cantilevered -90 deg briefcase handle + detached wings docked inside empty bay!)
  color([0.86, 0.89, 0.93]) translate([40, 0, -1]) cube([1040, 680, 2], center = true);
  sheet_deck();
  drivetrain();
  front_casters();
  rear_power_bay();
  intake_static();
  translate([P1_X, 0, P1_Z]) roller_at_origin();
  curved_amortized_straps();
  arch_mast_and_phone(fold_angle = -90);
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
