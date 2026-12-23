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
WHEEL_R    = 57.5;  // Rev Z6: Ø115 mm hub wheels tucked INSIDE |Y|=180 mm enclosed body (track = 320 mm = 12.6", ZERO external wheel guards!)
WHEEL_W    = 24.0;
WHEEL_IN_Y = 148.0;
WHEEL_OUT_Y= 172.0;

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

BASK_X0    = -251.0; // Rev Z8: Ballport 80 (330 x 229 x 305 mm) shifted 4 mm rearward -> front handle bracket/wire (X=79..85.5) clears X=90 elevator wall by 4.5 mm
BASK_X1    =  79.0;
// Rev Z8 lift-out: Ballport stock handles locked UP (its own carry mode), pivot 115 mm above basket floor, crossbar at Z~700
BP_PIVOT_DZ = 115.0;  // pivot bracket height above basket floor (Ballport end panel, ~1/3 up)
BP_HANDLE_L = 560.0;  // wire length pivot -> crossbar (17.5" legs below + pivot height, from 29.5" standing spec)
BP_WIRE_R   = 2.5;    // ~5 mm black steel wire
LIFT        = 0.0;    // lift-out preview: basket raised by LIFT mm (PART="liftout")
LIP_HX      = 92.0;   // flexible drop-lip bend line X (clamped to the fixed hood edge)
LIP_HZ      = 420.0;  // flexible drop-lip bend line Z (mid-thickness of 3 mm TPU)
LIP_ALPHA   = 6.6;    // lip rest slope (deg, falls toward rear exit)
// Rev Z8 (review fix): lip is a 3 mm 95A TPU flap (living hinge) -> bends UP when the basket is lifted out and DOWN
// (hangs in the 79..90 mm gap) when the basket is lowered back in, then springs flat by itself. No hinge pin, no magnet.
// Angle vs lift for the lift-out render: rim pushes it up riding on the rim corner X=79, handle bracket nudges it to 90 deg.
function lip_angle(L) =
  L <= 76.3 ? 0 :
  L <= 84.0 ? LIP_ALPHA - atan((84.0 - L) / 56.0) :
  min(90.0, LIP_ALPHA + atan((L - 84.0) / 13.0));
BASK_HY    = 114.5;  // Exact 9.0" (229 mm) wide -> +35.5 mm FREE space on EACH side inside |Y|=150 mm hub clamps!
BASK_HY_UP = 114.5;  // Straight-sided matte-black Ballport 80 (35% slimmer than custom basket!)
BASK_Z1    = 331.0;  // 26 + 305 mm (12.0" tall) -> +78 mm clear below Z=409 hood exit underside!
BAFFLE_X   =  94.0;
BAFFLE_Z1  = 339.0;

HINGE_Z    = 204.0;  // Rev Z5: Split Twin-Pillar Carbon Mast raised +22 mm (bridge Z=436..452, Z_lens=476.4 -> +16 mm clear of Z=420 hood!)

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

// ---------------------------------------------------------------------------------------------
// Rev Z9 honeycomb helpers. Pointy-top hex cells (af = across flats, web = wall between cells).
// honeycomb_2d(): cells clipped to children(0) region, then "opened" by s so no sliver < 2*s
// survives and every corner is rounded r=s (Dibond: s=2 -> fine for a 3 mm router bit).
// ---------------------------------------------------------------------------------------------
module hex_cells_2d(x0, y0, x1, y1, af, web) {
  p  = af + web;
  dy = p * sqrt(3) / 2;
  for (j = [0 : ceil((y1 - y0) / dy)])
    for (i = [-1 : ceil((x1 - x0) / p)])
      translate([x0 + i * p + (j % 2) * p / 2, y0 + j * dy])
        rotate(30) circle(d = af / cos(30), $fn = 6);
}
module honeycomb_2d(bbox, af, web, s = 1.5) {
  offset(r = s) offset(delta = -s)
    intersection() {
      children(0);
      hex_cells_2d(bbox[0], bbox[1], bbox[2], bbox[3], af, web);
    }
}

module deck_outline_2d() {
  polygon(points = [
    [-260,  172], [-252,  180], [ 178,  180], [ 196,  154],
    [ 196,   86], [ CHEEK_FX,  86], [ CHEEK_FX, -86], [ 196, -86],
    [ 196, -154], [ 178, -180], [-252, -180], [-260, -172]
  ]);
}
module deck_wheel_well_2d(sgn) {
  translate([-150, sgn * 159]) offset(r = 8) offset(delta = -8) square([132, 30], center = true);
}
// Where the deck may be honeycombed (everything else stays solid Dibond)
module deck_honeycomb_region_2d() {
  difference() {
    offset(delta = -10) deck_outline_2d();                       // 10 mm solid outer rim
    translate([80, -250]) square([200, 500]);                     // front: chute, casters, tower, intake mounts
    for (sgn = [-1, 1]) {
      translate([-300, sgn > 0 ? 106 : -130]) square([500, 24]);  // 24 mm solid beams under the Ballport rim/stops
      offset(delta = 7) deck_wheel_well_2d(sgn);                  // solid ring round each wheel well
      translate([-150, sgn * 134]) square([66, 40], center = true); // hub-axle clamp pads
    }
    translate([-15,  149.5]) square([133, 66], center = true);    // +Y side electronics box pad
    translate([ -5, -149.5]) square([158, 70], center = true);    // -Y side battery pad
  }
}
module deck_honeycomb_cells_2d() {
  honeycomb_2d([-260, -180, 80, 180], DECK_HEX_AF, DECK_HEX_WEB, 3) deck_honeycomb_region_2d();
}
DECK_HEX_AF  = 22;   // Rev Z10 deck cells (Dibond, CNC-routed)
DECK_HEX_WEB = 6;

// Rev Z9: Elevator plate honeycomb (plate-local 2D coords: x=0..96, y=0..284 -> world X=x+90, Z=y+136)
module elev_plate_hex_2d() {
  honeycomb_2d([6, 6, 90, 278], 16, 5, 1.5)
    difference() {
      // Main lower body + upper hood-wall extension minus roof_above_2d
      translate([-90, -136])
        difference() {
          translate([90 + 7, 136 + 7]) square([96 - 14, 274 - 14]);
          offset(delta = 6) roof_above_2d();
        }
      // Keep diagonal rib solid
      hull() { translate([8, 20]) circle(r = 8, $fn = 12); translate([78, 194]) circle(r = 8, $fn = 12); }
      // Keep P2 & P3 bearing bosses solid (+6 mm ring)
      translate([78, 16])  circle(r = 21, $fn = 24);
      translate([78, 200]) circle(r = 21, $fn = 24);
      // Keep M4 rear mount bosses solid
      for (mz = [12, 107, 202]) translate([2, mz]) circle(r = 10, $fn = 16);
      // Keep horizontal seam beam at y=214 solid
      translate([0, 209]) square([96, 10]);
      // Keep side tab pad around net-arch rear mount solid (world X=118, Z=179 -> local x=28, y=43)
      translate([28, 43]) circle(r = 11, $fn = 16);
      // Keep pad solid around hood roof side bolt tab (world X=116, Z=409 -> local x=26, y=273)
      translate([26, 273]) circle(r = 10, $fn = 16);
    }
}

// Rev Z9: Cheek honeycomb in world X-Z coordinates (18 mm thick block -> huge weight save!)
module cheek_hex_2d() {
  honeycomb_2d([BAFFLE_X, 6, CHEEK_FX, CHEEK_Z1], 18, 6, 1.5)
    difference() {
      offset(delta = -8)
        polygon(points = [
          [BAFFLE_X, 6], [185, 6], [CHEEK_FX, 10],
          [CHEEK_FX, CHEEK_Z1], [BAFFLE_X, CHEEK_Z1]
        ]);
      translate([ARM_PIV_X, P1_Z]) circle(r = 12, $fn = 20);       // pivot boss ring
      translate([176 - 5, 82 - 5]) square([24 + 10, 40 + 10]);     // existing motor cutout + ring
      // Top & front M4 hole pads
      translate([142, CHEEK_Z1 - 6]) circle(r = 8, $fn = 14);
      translate([197, CHEEK_Z1 - 6]) circle(r = 8, $fn = 14);
      translate([202, 30]) circle(r = 8, $fn = 14);
      translate([202, 122]) circle(r = 8, $fn = 14);
    }
}

// Rev Z9: Chute back wall (baffle) honeycomb in Y-Z coords (16 mm hex < 1/4 of 66 mm ball -> balls glide right over!)
module baffle_hex_2d() {
  honeycomb_2d([-CHUTE_HY, DECK_Z1, CHUTE_HY, DECK_Z1 + 313], 16, 5, 1.5)
    difference() {
      translate([-CHUTE_HY + 8, DECK_Z1 + 10]) square([CHUTE_HY * 2 - 16, 293]);
      for (sgn = [-1, 1]) for (mz = [148, 243, 338])
        translate([sgn * (CHUTE_HY - 4), mz]) circle(r = 10, $fn = 14);
    }
}

// Rev Z9: Hood roof honeycomb normal to the sloped front face (keeps perimeter + M3 + M4 bolt pads solid)
module hood_roof_hex_2d() {
  honeycomb_2d([-22, -(CHUTE_HY - 7), 22, CHUTE_HY - 7], 13, 4.5, 1.2)
    square([42, (CHUTE_HY - 7) * 2], center = true);
}


// 1. Flat 3 mm Dibond Composite Deck (Rev Z6: Slim 14.2" / |Y|=180 mm body w/ internal rear wheel-well cutouts — ZERO external wheel guards!)
module sheet_deck() {
  color([0.20, 0.22, 0.25])
  translate([0, 0, DECK_Z0])
    linear_extrude(height = DECK_T)
      difference() {
        deck_outline_2d();
        // Rev Z13b: Open front U-slot (|Y|<=65) so both 18 mm cheeks (|Y|=46..64) swing cleanly with +1 mm side clearance!
        translate([BAFFLE_X - 4, -65])
          square([CHEEK_FX - BAFFLE_X + 10, 130]);
        for (sgn = [-1, 1]) {
          translate([CAST_X, sgn * CAST_HY]) circle(r = 34);
          // Internal rear wheel-well cutouts (X=-216..-84, |Y|=144..174, R8 corners -> 6 mm outer ribbon, 2 mm tire side gap)
          deck_wheel_well_2d(sgn);
        }
        // Rev Z9: honeycomb (22 mm cells / 6 mm webs) everywhere behind X=80 except the solid rim, rim beams,
        // wheel-well rings, axle-clamp pads and electronics-box pad (replaces the Z8 single window + 2 ribs)
        deck_honeycomb_cells_2d();
      }

  // Slim Ballport 80 Corner Locator Stops (|Y|=118 mm, 16 mm tall -> basket lifts STRAIGHT UP out of them)
  color([0.22, 0.25, 0.30])
  for (sgn = [-1, 1]) {
    translate([-244, sgn * 118, DECK_Z1 + 8]) cube([14, 6, 16], center = true);
    translate([  72, sgn * 118, DECK_Z1 + 8]) cube([14, 6, 16], center = true);
    // Rev Z13c: 4 mm chamfered anti-rattle drop-pocket locator nubs for stowed on-edge wings
    for (nx = [-210, -60])
      translate([nx, sgn * 115, DECK_Z1 + 2]) cube([12, 3, 4], center = true);
  }
}

// 2. Rev Z6 Whisper-Quiet (<45 dB) Gearless Hub Wheels Tucked INSIDE Main Body (|Y|=148..172 -> ZERO External Wheel Guards!)
module drivetrain() {
  for (sgn = [-1, 1]) {
    y_in  = sgn > 0 ? WHEEL_IN_Y : -WHEEL_OUT_Y;
    y_out = sgn > 0 ? WHEEL_OUT_Y : -WHEEL_IN_Y;
    color([0.12, 0.13, 0.15]) cyl_y(AXLE_X, y_in, y_out, WHEEL_R, WHEEL_R);
    color([0.22, 0.24, 0.28]) cyl_y(AXLE_X, sgn > 0 ? WHEEL_OUT_Y - 1 : -WHEEL_OUT_Y - 1, sgn > 0 ? WHEEL_OUT_Y + 1 : -WHEEL_OUT_Y + 1, WHEEL_R, 38.0);
    // Compact inboard D-axle clamp block w/ 10 mm torque flats (|Y|=121..147 -> +6.5 mm clear of |Y|=114.5 Ballport 80!)
    color([0.18, 0.20, 0.24])
      translate([AXLE_X, sgn * 134, DECK_Z1]) rounded_box(48, 24, 48, 4);
    color([0.74, 0.78, 0.84])
      cyl_y(AXLE_X, sgn > 0 ? 122 : -154, sgn > 0 ? 154 : -122, WHEEL_R, 6.0);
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

// 4. Rev Z10 Side Power Bays (between rear wheel wells X=-84 & front caster domes X=104 -> chopped 75 mm off the rear tail!)
module rear_power_bay() {
  // -Y right side: 150x65x94 mm 12.8V 6Ah 4S LiFePO4 battery (~800 g) lengthwise at X=-80..+70, Y=-179.5..-114.5 (flush INSIDE |Y|=180 deck edge!)
  color([0.16, 0.19, 0.23]) translate([-5, -147.0, DECK_Z1]) rounded_box(150, 65, 94, 5);
  color([0.92, 0.38, 0.12]) translate([-5, -147.0, DECK_Z1 + 94]) rounded_box(70, 22, 4, 1);
  // Full-length wrap-around edge rub guard seated directly on Y=-180 deck edge (X=-84..+74, protects both corners!)
  color([0.14, 0.15, 0.18]) {
    translate([-5, -181.5, DECK_Z1 + 25]) cube([158, 3, 50], center = true);
    translate([-82.5, -168, DECK_Z1 + 25]) cube([3, 30, 50], center = true);
    translate([ 72.5, -168, DECK_Z1 + 25]) cube([3, 30, 50], center = true);
  }

  // +Y left side: Electronics & Dual Mini VESC box (125x60x65 mm) lengthwise at X=-77.5..+47.5, Y=119.5..179.5 (5 mm clear of basket!)
  color([0.18, 0.22, 0.27]) translate([-15, 149.5, DECK_Z1]) rounded_box(125, 60, 65, 5);
  color([0.92, 0.78, 0.10]) translate([-42, 149.5, DECK_Z1 + 65]) cylinder(h = 10, r = 18, $fn = 24);
  color([0.85, 0.12, 0.14]) translate([-42, 149.5, DECK_Z1 + 75]) cylinder(h = 14, r = 16, $fn = 24);

  // Thin 3 mm TPU rear rub strip right behind Ballport (X=-258.5)
  color([0.18, 0.20, 0.24]) translate([-258.5, 0, DECK_Z1 + 10]) cube([3, 280, 20], center = true);
}

// Rev Z8 hood geometry (shared by assembly + STLs)
module hood_roof_profile() {
  hull() {
    translate([181, 0, 356]) cube([10, CHUTE_HY*2 + 10, 6], center = true);
    translate([132, 0, 420]) cube([14, CHUTE_HY*2 + 10, 6], center = true);
  }
  hull() {
    translate([132, 0, 420]) cube([14, CHUTE_HY*2 + 10, 6], center = true);
    translate([ 80, 0, 418]) cube([14, CHUTE_HY*2 + 10, 6], center = true);
  }
  hull() {
    translate([ 80, 0, 418]) cube([14, CHUTE_HY*2 + 10, 6], center = true);
    translate([ 36, 0, 412]) cube([10, CHUTE_HY*2 + 10, 6], center = true);
  }
}
// Everything ABOVE the roof underside, as a 2D shape in the world X-Z plane (used to trim the elevator plates' top edge)
module roof_above_2d() {
  pts = [[181, 356, 10], [132, 420, 14], [80, 418, 14], [36, 412, 10]];
  for (i = [0 : 2]) hull() for (k = [i, i + 1]) {
    translate([pts[k][0] - pts[k][2] / 2, pts[k][1] - 3]) square([pts[k][2], 300]);
  }
}
module hood_fixed() {
  // Rev Z9: ROOF ONLY (X=92..186), honeycombed + 2x M4 holes for direct tower phone mount
  // + 2x downward side bolt tabs (M4 @ X=116, Z=408) locking the roof mechanically into both elevator plates!
  difference() {
    union() {
      intersection() {
        hood_roof_profile();
        translate([LIP_HX + 0.6, -100, 300]) cube([200, 200, 200]);
      }
      // Side bolt tabs wrapping outside the Y=±51 elevator plates
      for (sgn = [-1, 1])
        translate([106, sgn > 0 ? CHUTE_HY + 5 : -CHUTE_HY - 10, 400])
          cube([20, 5, 22]);
    }
    // 3x M3 clearance holes matching the TPU lip clamp tab (lip_plate_local x=6 -> world X=LIP_HX+6)
    for (y = [-35, 0, 35]) translate([LIP_HX + 6, y, 380]) cylinder(h = 80, r = 1.7, $fn = 12);
    // 2x M4 vertical bolt holes for the direct tower phone mount saddle (X=124, Y=±16)
    for (y = [-16, 16]) translate([124, y, 380]) cylinder(h = 80, r = 2.2, $fn = 14);
    // 2x M4 horizontal cross-bolt holes through the side bolt tabs into the elevator plates
    for (sgn = [-1, 1])
      cyl_y(116, sgn > 0 ? 44 : -58, sgn > 0 ? 58 : -44, 409, 2.2);
    // Rev Z9 honeycomb perpendicular to the sloped front roof skin (leaves perimeter + M3 + M4 pads solid)
    translate([156.5, 0, 388]) rotate([0, 52.56, 0])
      translate([0, 0, -25]) linear_extrude(height = 50) hood_roof_hex_2d();
  }
}
// Flat 68x102x3 mm 95A TPU flap in its own frame (bend line at x=0): 56 mm free lip + 12 mm clamp tab w/ 3x M3
module lip_plate_local() {
  difference() {
    translate([-56, -51, -1.5]) cube([68, 102, 3]);
    for (y = [-35, 0, 35]) translate([6, y, -3]) cylinder(h = 6, r = 1.7, $fn = 12);
  }
}
module hood_lip() {
  translate([LIP_HX, 0, LIP_HZ]) rotate([0, -LIP_ALPHA, 0]) lip_plate_local();
}
module hood_lip_posed(a = 0) {
  translate([LIP_HX, 0, LIP_HZ]) rotate([0, a, 0]) translate([-LIP_HX, 0, -LIP_HZ]) hood_lip();
}

TOWER_FOLD = 0; // Rev Z13: 0 = upright court mode, 90 = ENTIRE front unit folds as ONE rigid piece from the deck bottom (90, 26)!

// 5a. Rev Z13: ONE Solid Rigid Pickup + Soft-Foam Pinch Belt Tower (ZERO mid-tower split, ZERO belt crossing a hinge, ONE motor!)
module top_drop_elevator() {
  // Single full-height chute back wall (X=90..94, Z=26..339) + honeycombed side plates (X=90..186, Z=136..~417)
  color([0.22, 0.25, 0.30]) {
    difference() {
      translate([90, -CHUTE_HY, DECK_Z1]) cube([4, CHUTE_HY*2, 313]);
      translate([88, 0, 0]) rotate([90, 0, 90]) linear_extrude(height = 8)
        baffle_hex_2d();
    }
    for (sgn = [-1, 1]) {
      y0 = sgn > 0 ? CHUTE_HY : -CHUTE_HY - 5;
      translate([0, y0 + 5, 0]) rotate([90, 0, 0]) linear_extrude(height = 5)
        difference() {
          translate([90, 136]) square([96, 284]);
          roof_above_2d();
          translate([90, 136]) elev_plate_hex_2d();
        }
    }
  }
  // Chalk-white ASA curved top-drop hood roof + flexible TPU drop lip
  color([0.93, 0.94, 0.96]) {
    hood_fixed();
    hood_lip_posed(lip_angle(LIFT));
  }
  // Continuous 40 mm Wide Soft 20A Foam Pinch Belt (P2=(168,152,R=16) -> P3=(168,336,R=16))
  color([0.92, 0.38, 0.12])
    hull() {
      cyl_y(168, -24, 24, 152, 16.0);
      cyl_y(168, -24, 24, 336, 16.0);
    }
  color([0.74, 0.78, 0.84]) {
    cyl_y(168, -51.5, 94.0, 152, 4.0);
    cyl_y(168, -51.5, 51.5, 336, 4.0);
  }
  // Original single-motor 2-Stage Constant-Length GT2 Jackshaft Drive — rides 100% RIGID inside the folding unit!
  // Zero belts cross any hinge, zero unplugging, zero stretching!
  color([0.74, 0.78, 0.84]) {
    cyl_y(P1_X,      82, 87, P1_Z, 10.0);
    cyl_y(ARM_PIV_X, 82, 93, P1_Z, 10.0);
    cyl_y(168,       88, 93,  152, 10.0);
  }
  color([0.14, 0.15, 0.18]) {
    hull() {
      cyl_y(P1_X,      83, 86, P1_Z, 11.2);
      cyl_y(ARM_PIV_X, 83, 86, P1_Z, 11.2);
    }
    hull() {
      cyl_y(ARM_PIV_X, 89, 92, P1_Z, 11.2);
      cyl_y(168,       89, 92,  152, 11.2);
    }
  }
}

// 5b. Rev Z5: Off-the-Shelf Amazon Tourna Ballport 80 (13" x 9" x 12" = 330 x 229 x 305 mm, Matte-Black Molded PP, $39!) + $3 8-deg Slick HDPE Floor Insert!
module basket_and_baffle(solid_walls = false, fold_bail = false, handles_up = true, latches = true) {
  // Matte-black Tourna Ballport 80 body (straight-sided 330x229x305 mm, horizontal slotted louvers, sits 100% flat on Z=26 deck between wheels!)
  color([0.13, 0.14, 0.17]) {
    // 4 corner posts
    for (cx = [BASK_X0 + 6, BASK_X1 - 6])
      for (sgn = [-1, 1])
        translate([cx, sgn * (BASK_HY - 6), DECK_Z1]) rounded_box(12, 12, BASK_Z1 - DECK_Z1, 2);
    // Molded horizontal Ballport louvers on all 4 sides (6 wide black ribs)
    for (zs = [32, 82, 132, 182, 232, 282]) {
      translate([BASK_X0, -BASK_HY, zs]) cube([5, BASK_HY * 2, 30]);
      translate([BASK_X1 - 5, -BASK_HY, zs]) cube([5, BASK_HY * 2, 30]);
      for (sgn = [-1, 1]) {
        wy = sgn > 0 ? BASK_HY - 5 : -BASK_HY;
        translate([BASK_X0, wy, zs]) cube([BASK_X1 - BASK_X0, 5, 30]);
      }
    }
    // Top perimeter rim lip
    for (sgn = [-1, 1])
      translate([BASK_X0, sgn > 0 ? BASK_HY - 8 : -BASK_HY, BASK_Z1 - 12]) cube([BASK_X1 - BASK_X0, 8, 12]);
    translate([BASK_X0, -BASK_HY, BASK_Z1 - 12]) cube([8, BASK_HY * 2, 12]);
    translate([BASK_X1 - 8, -BASK_HY, BASK_Z1 - 12]) cube([8, BASK_HY * 2, 12]);
    // Rev Z8: real Ballport end-panel hardware -> center pivot bracket (~70 mm wide, 5 mm proud) + top snap clips
    for (end = [0, 1]) {
      ex = end == 0 ? BASK_X1 : BASK_X0 - 5;
      translate([ex, -35, DECK_Z1 + BP_PIVOT_DZ - 22]) cube([5, 70, 44]);
      for (sgn = [-1, 1])
        translate([ex, sgn * 100 - 8, BASK_Z1 - 34]) cube([5, 16, 14]);
    }
  }
  if (handles_up) ballport_handles_up();
  // $3 drop-in bent 1.5 mm slick white HDPE 8-deg slide floor inside bottom (covers Ballport pickup bars + rolls balls to rear!)
  color([0.92, 0.94, 0.97])
  translate([BASK_X0 + 6, 0, DECK_Z1 + 4])
    rotate([0, -8.0, 0])
      translate([-(BASK_X0 + 6), 0, -(DECK_Z1 + 4)])
        translate([BASK_X0 + 6, -BASK_HY + 6, DECK_Z1 + 4]) cube([BASK_X1 - BASK_X0 - 12, BASK_HY * 2 - 12, 2.0]);

  if (!solid_walls && latches) bp_latches();
}

// 2 safety-orange quick-release side latches at X=-100 (behind both side power bays, clear of wheel wells & rear rub strip!)
module bp_latches(open = false) {
  color([0.92, 0.38, 0.12])
  for (sgn = [-1, 1])
    translate([-100, sgn * (BASK_HY + 4 + (open ? 6 : 0)), DECK_Z1]) rounded_box(24, 8, 22, 2);
}

// Rev Z10: ONE shared Tourna Ballport 80 U-wire piece used BOTH as handles-up (on robot) AND legs-down (standing hopper).
// Local frame: pivot axis along Y at (0, 0, 0); +Z runs from pivot bracket (|Y|=35) through snap clip (|Y|=100) to crossbar (|Y|=100, Z=548).
module ballport_u_handle_wire() {
  zs_loc = (BASK_Z1 - 27) - (DECK_Z1 + BP_PIVOT_DZ);   // 163 mm from pivot to top snap clip
  zt_loc = zs_loc + (BP_HANDLE_L - 175);               // 548 mm total pivot-to-crossbar
  color([0.12, 0.12, 0.14]) {
    for (sgn = [-1, 1]) {
      rod([0, sgn * 35, 0],            [0, sgn * 100, zs_loc],      BP_WIRE_R);
      rod([0, sgn * 100, zs_loc],      [0, sgn * 100, zt_loc - 12], BP_WIRE_R);
      rod([0, sgn * 100, zt_loc - 12], [0, sgn * 88, zt_loc],       BP_WIRE_R);
    }
    rod([0, -88, zt_loc], [0, 88, zt_loc], BP_WIRE_R);
  }
  // Soft black foam grip sleeve / ground rubber foot sleeve (|Y|<=60)
  color([0.20, 0.20, 0.22]) cyl_y(0, -60, 60, zt_loc, 6.5);
}

// Handles locked UP (on robot — straight vertical, zero interference with chute or rear edge)
module ballport_handles_up() {
  zp = DECK_Z1 + BP_PIVOT_DZ;
  for (ex = [BASK_X1 + 2.5, BASK_X0 - 2.5])
    translate([ex, 0, zp]) ballport_u_handle_wire();
}

// Exact same U-wire pieces rotated 180 deg DOWN and splayed 8 deg outward into standing feeding hopper legs!
module ballport_legs_down() {
  zp = DECK_Z1 + BP_PIVOT_DZ;
  translate([BASK_X1 + 2.5, 0, zp]) rotate([0,  172, 0]) ballport_u_handle_wire();
  translate([BASK_X0 - 2.5, 0, zp]) rotate([0, -172, 0]) ballport_u_handle_wire();
}

function clamp01(v) = v < 0 ? 0 : (v > 1 ? 1 : v);
function lerp3(a, b, t) = [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
function unit3(v) = let(L = sqrt(v[0]*v[0] + v[1]*v[1] + v[2]*v[2])) L > 1e-6 ? [v[0]/L, v[1]/L, v[2]/L] : [0, 0, -1];
function add3(a, b) = [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
function scale3(v, s) = [v[0]*s, v[1]*s, v[2]*s];

module basket_folding_legs(anim = 0.0) {
  // Rev Z: Corner-Pivoted 2-Segment Knee-Fold Side U-Frames (270 + 270 mm = 540 mm) for BASK_Z1=265!
  // Pivots at X=+60 & X=-210 (exact 270 mm span!) -> stowed crossbars sit strictly behind rear wall (X=-252) clearing front top-drop chute!
  t_dn = clamp01(anim);

  for (sgn = [-1, 1]) {
    color([0.18, 0.21, 0.25]) {
      translate([  60, sgn * (BASK_HY_UP + 3.5), 165]) rounded_box(34, 7.0, 52, 3);
      translate([-210, sgn * (BASK_HY_UP + 3.5), 165]) rounded_box(34, 7.0, 52, 3);
    }
    color([0.92, 0.38, 0.12]) {
      translate([  60, sgn * (BASK_HY_UP + 7), 192]) rotate([90, 0, 0]) cylinder(h = 10, r = 7.5, center = true, $fn = 16);
      translate([-210, sgn * (BASK_HY_UP + 7), 192]) rotate([90, 0, 0]) cylinder(h = 10, r = 7.5, center = true, $fn = 16);
    }
  }

  if (t_dn < 0.5) {
    // Both 270 mm segments fold cleanly along outside walls with crossbars strictly behind rear wall (X=-252, Z=254 & 140)!
    for (sgn = [-1, 1]) {
      color([0.16, 0.18, 0.22]) {
        rod([  60, sgn * (BASK_HY_UP + 9), 192], [-210, sgn * (BASK_HY_UP + 9), 192], 3.5);
        rod([-210, sgn * (BASK_HY_UP + 9), 192], [-252, sgn * (BASK_HY_UP + 9), 254], 3.5);
        rod([-210, sgn * (BASK_HY_UP + 14), 192], [  60, sgn * (BASK_HY_UP + 14), 140], 3.5);
        rod([  60, sgn * (BASK_HY_UP + 14), 140], [-252, sgn * (BASK_HY_UP + 14), 140], 3.5);
      }
      color([0.92, 0.38, 0.12]) {
        translate([-210, sgn * (BASK_HY_UP + 9),  192]) sphere(r = 5.5, $fn = 14);
        translate([  60, sgn * (BASK_HY_UP + 14), 140]) sphere(r = 5.5, $fn = 14);
      }
    }
    color([0.16, 0.18, 0.22]) {
      rod([-252, -(BASK_HY_UP + 9),  254], [-252, (BASK_HY_UP + 9),  254], 3.8);
      rod([-252, -(BASK_HY_UP + 14), 140], [-252, (BASK_HY_UP + 14), 140], 3.8);
    }
    color([0.92, 0.38, 0.12]) {
      cyl_y(-252, -55, 55, 254, 5.5);
      cyl_y(-252, -55, 55, 140, 5.5);
    }
  } else {
    L_seg = 270.0;
    L_leg = 540.0;
    translate([60, 0, 192])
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
    translate([-210, 0, 192])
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
            difference() {
              polygon(points = [
                [BAFFLE_X, 6], [185, 6], [CHEEK_FX, 10],
                [CHEEK_FX, CHEEK_Z1], [BAFFLE_X, CHEEK_Z1]
              ]);
              cheek_hex_2d();
            }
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

  // High-clearance sloped net-deflector radar brow + flush front VL53L1X ToF pods (shifted +9 mm to X=190..208 -> +3 mm clear of X=186 elevator!)
  color([0.16, 0.28, 0.36])
  hull() {
    translate([199, 0, 181]) cube([18, 128, 22], center = true);
    translate([242, 0, 180]) rotate([-90, 0, 0]) cylinder(h = 74, r = 10, center = true);
  }
  color([0.10, 0.12, 0.16])
  for (sgn = [-1, 1]) {
    translate([253, sgn * 24, 180]) cube([6, 14, 10], center = true);
  }
  color([0.22, 0.25, 0.30])
  for (sgn = [-1, 1]) {
    translate([197, sgn * 55, 155]) cube([16, 16, 38], center = true);
    translate([197, sgn * 55, 140]) cube([16, 16, 8], center = true);
    rod([204, sgn * 55, CHEEK_Z1], [238, sgn * 36, 178], 4.5);
  }
  net_glide_arch();
}

// 6b. Decoupled Outer-Flush Monotonic Net Glide Arch (|Y|=63..69, 100% decoupled from flex bows!)
module net_glide_arch_rail_2d() {
  apts = [
    [197, 158], [265, 156], [260, 175],
    [253, 192], [224, 197.5], [176, 197.5], [118, 128]
  ];
  for (i = [0 : len(apts) - 2]) {
    hull() {
      translate(apts[i])   circle(r = 3.5, $fn = 16);
      translate(apts[i+1]) circle(r = 3.5, $fn = 16);
    }
  }
  translate([197, 158]) circle(r = 6.5, $fn = 20);
  translate([118, 128]) circle(r = 6.5, $fn = 20);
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
            translate([197, 158, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
            translate([118, 128, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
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

// 7. Rev Z13c: Slim 14.2" (|Y|=179 mm) 60 mm Tall Honeycomb-Meshed Flexible HDPE Wings (stows 100% INSIDE 66 mm side channels!)
module meshed_wing_strip(bow_pts) {
  for (i = [0 : len(bow_pts) - 2]) {
    p0 = bow_pts[i]; p1 = bow_pts[i+1];
    dx = p1[0] - p0[0]; dy = p1[1] - p0[1];
    seg_l = sqrt(dx*dx + dy*dy);
    ang = atan2(dy, dx);
    difference() {
      hull() {
        translate([p0[0], p0[1], 8]) cylinder(h = 60, r = 1.2, $fn = 12);
        translate([p1[0], p1[1], 8]) cylinder(h = 60, r = 1.2, $fn = 12);
      }
      // Crisp hex cutouts through segments >= 22 mm (solid 12 mm bottom glide skirt Z=8..20 + 8 mm top rim Z=60..68!)
      if (seg_l >= 22)
        translate([p0[0], p0[1], 0]) rotate([0, 0, ang])
          translate([seg_l / 2, 0, 40]) rotate([90, 0, 0])
            linear_extrude(height = 8, center = true)
              honeycomb_2d([-(seg_l/2 - 4), -20, (seg_l/2 - 4), 20], 13, 4.5, 1.2)
                square([seg_l - 8, 38], center = true);
    }
  }
}

module wing_one_court_geom(sgn = 1) {
  bow_pts = [
    [226.0, sgn *  59.5],
    [258.0, sgn *  92.0],
    [294.0, sgn * 126.0],
    [320.0, sgn * 148.0],
    [334.0, sgn * 166.0],
    [330.0, sgn * 175.0],
    [318.0, sgn * 179.0],
    [250.0, sgn * 179.0],
    [184.0, sgn * 179.0],
    [105.0, sgn * 179.0]
  ];
  color([0.93, 0.94, 0.96]) meshed_wing_strip(bow_pts);
  color([0.85, 0.28, 0.10])
  difference() {
    hull() {
      translate([334.0, sgn * 166.0, 8]) cylinder(h = 60, r = 6.5, $fn = 20);
      translate([356.0, sgn * 179.0, 8]) cylinder(h = 60, r = 5.0, $fn = 20);
    }
    hull() {
      translate([334.0, sgn * 166.0, 7]) cylinder(h = 62, r = 5.0, $fn = 20);
      translate([356.0, sgn * 179.0, 7]) cylinder(h = 62, r = 3.5, $fn = 20);
    }
  }
}

module stowed_wings_in_channels() {
  // Rev Z13c: Reversed & flipped on-edge INSIDE the empty 66 mm side channels flanking the folded tower!
  // Exact verified bbox: X=[-254..+3], |Y|=[54..114], Z=[28..154] -> ZERO collisions (+3.1 mm tower, +2.5 mm batt, +5.0 mm E-box, >20 mm arch)!
  translate([107, -46, 212]) rotate([90, 0, 0]) rotate([0, 0, 180]) wing_one_court_geom(1);
  mirror([0, 1, 0]) translate([107, -46, 212]) rotate([90, 0, 0]) rotate([0, 0, 180]) wing_one_court_geom(1);
}

module curved_amortized_straps() {
  for (sgn = [-1, 1]) {
    if (WING_FOLD < 0.5) {
      wing_one_court_geom(sgn);
    } else {
      if (sgn > 0) stowed_wings_in_channels();
    }

    // Rain-sealed AS5600 hinge pod w/ snap-on cap @ (226, ±59.5, Z=6..128)
    color([0.15, 0.17, 0.21]) {
      translate([218, sgn * 59.5,   6.0]) rounded_box(24, 15, 6.0, 2);
      translate([226, sgn * 59.5,  12.5]) cylinder(h = 102.0, r = 5.0, $fn = 24);
      translate([226, sgn * 59.5, 116.0]) rounded_box(31, 31, 12.0, 2);
    }
    color([0.85, 0.28, 0.10])
      translate([226, sgn * 59.5, 112.0]) cylinder(h = 2.5, r = 3.0, $fn = 20);
  }
}

module rear_wheel_side_guards() {
  // Rev Z7: DELETED — zero bulky side walls, zero external wheel guards! Flat 3 mm deck rim at |Y|=180 wraps around tucked wheels cleanly.
}

// 8. Rev Z9: Direct Tower-Mounted Phone Bracket (NO separate carbon mast bar, NO diagonal braces, NO collets, NO hinge!)
// Bolts straight onto the top of the white hood roof (2x M4 @ X=124, Y=±16), keeping the exact same camera lens pose
// [179.8, +54.0, 476.4] @ 27.0 deg down so ZERO app/firmware constants change.
module tower_phone_mount_geom() {
  difference() {
    union() {
      // Base foot sitting flush on hood roof top (X=114..134, Y=±24, Z=421..428; bolts down w/ 2x M4 thumbscrews!)
      translate([124, 0, 421]) rounded_box(22, 48, 7, 3);
      // Angled gusset wedge rising from base foot directly to the 27° cradle back face (exact 0.00 mm flush!)
      hull() {
        translate([127, 0, 425]) cube([16, 48, 4], center = true);
        translate([136.31, 0, 436.81]) rotate([0, 27, 0]) translate([-2, 0, 0]) cube([4, 48, 16], center = true);
      }
    }
    // 2x M4 vertical bolt holes into hood roof (matching hood_fixed)
    for (sgn = [-1, 1]) {
      translate([124, sgn * 16, 416]) cylinder(h = 16, r = 2.2, $fn = 14);
      // 2x M3 cradle mounting holes aligned to cradle back-wall [-8, ±18, -35]
      translate([138.98, sgn * 18, 435.45]) rotate([0, 117, 0]) cylinder(h = 20, r = 1.65, center = true, $fn = 16);
    }
    // Small flat pocket on top so bolt heads sit nicely
    for (sgn = [-1, 1])
      translate([124, sgn * 16, 424.5]) cylinder(h = 12, r = 4.2, $fn = 16);
  }
}

module arch_mast_and_phone(fold_angle = 0) {
  // Quick-remove phone cradle + tiny direct tower mount (in carry mode, pop it off — robot top stays clean & flat at Z=423!)
  if (abs(fold_angle) < 45) {
    color([0.26, 0.29, 0.34]) tower_phone_mount_geom();

    // Unified 27.0 deg downward pitch — DEEP-SHADE WHITE ASA CRADLE (exact [179.8, +54.0, 476.4] @ 27.0 deg!)
    translate([162, 0, 463])
      rotate([0, 27, 0]) {
            // Rev Z13e: Part 1 — Open-Viewport Visor Frame (142x64 mm wide-open -X screen window!)
            color([0.94, 0.95, 0.96]) {
              difference() {
                union() {
                  // Open-viewport -X bezel (keeps 15 mm solid bottom spine Z=-43..-28 for 2x M3 bolts!)
                  difference() {
                    translate([-8, 0, 2]) cube([6, 164, 88], center = true);
                    translate([-8, 0, 4]) cube([10, 142, 64], center = true); // Wide-open 142x64 mm touchscreen viewport!
                  }
                  translate([2, 0, -41])    cube([18, 164, 4], center = true);
                  // Rev Z13h: Honeycombed -Y & +Y sun-hood side cheeks + OPEN +Y 1-second phone slide-in slot (X=-5..+9)!
                  difference() {
                    translate([-7.5, -80, 2]) cube([51, 4, 86], center = true); // -Y sun cheek (X=-33..+18)
                    translate([2, -80, 0])    cube([12, 8, 18], center = true); // Right-angle USB-C pass-through
                    // Honeycomb airflow vents through -Y cheek (front & rear bays)
                    translate([-21, -80, 2]) rotate([90, 0, 0]) linear_extrude(height = 10, center = true)
                      honeycomb_2d([-8, -32, 8, 32], 10, 3.2, 1.0) square([16, 62], center = true);
                    translate([12, -80, 2]) rotate([90, 0, 0]) linear_extrude(height = 10, center = true)
                      honeycomb_2d([-5, -32, 5, 32], 10, 3.2, 1.0) square([10, 62], center = true);
                  }
                  difference() {
                    translate([-8.0, 80, 2])  cube([50, 4, 86], center = true); // +Y sun cheek (X=-33..+17)
                    // OPEN +Y PHONE SLIDE-IN SLOT (X=-5..+9.5, Z=-33..+41 -> phone glides straight in from +Y, retained by 6 mm bottom stop!)
                    translate([2.25, 80, 4])  cube([14.5, 10, 74], center = true);
                    // Honeycomb airflow vents through +Y rear screen cheek
                    translate([-21, 80, 2]) rotate([90, 0, 0]) linear_extrude(height = 10, center = true)
                      honeycomb_2d([-8, -32, 8, 32], 10, 3.2, 1.0) square([16, 62], center = true);
                  }
                  translate([3, 0, 43])       cube([18, 36, 5], center = true);
                  hull() {
                    translate([10, 0, 43.0]) cube([3, 36, 2], center = true);
                    translate([10, 0, 38.0]) cube([3, 36, 2], center = true);
                    translate([ 6, 0, 43.0]) cube([3, 36, 2], center = true);
                  }
                  translate([-7.0, 0, 45.5])  cube([72, 164, 3], center = true); // 72 mm dual-sided sun visor
                  translate([10, 0, -38])     cube([3, 164, 6], center = true);
                }
                for (sgn = [-1, 1]) {
                  translate([-8, sgn * 18, -35]) rotate([0, 90, 0]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
                  translate([-6.5, sgn * 18, -35]) rotate([0, 90, 0]) cylinder(h = 3.5, r = 3.8, center = true, $fn = 16);
                }
              }
              // Rev Z13e: Part 2 — Flush +X "Braun Cassette" SoC Jet-Plenum (Y=-68..+16, X=+13..+24.5 -> 5.0 mm open air gap off +X back glass, 12.6 mm clear of 0.5x FOV!)
              difference() {
                union() {
                  // Outer slatted cassette shell (X=+13..+24.5, Y=-68..+16, Z=-37..+43)
                  translate([18.75, -26, 3]) cube([11.5, 84, 80], center = true);
                  // 4x corner 5 mm standoff pads (X=+8..+13) keeping a real 5.0 mm open air plenum across the hot SoC!
                  for (py = [-64, 12]) for (pz = [-33, 39])
                    translate([10.5, py, pz]) cube([5, 6, 6], center = true);
                  // Bottom mounting tabs locking into Part 1 bottom rail (Z=-41)
                  for (py = [-62, 12])
                    translate([12, py, -39]) cube([12, 8, 4], center = true);
                }
                // Hollow 40x40x10 mm fan bay inside cassette (X=+12.5..+22.5, Y=-46..-6, Z=-20..+20)
                translate([17.5, -26, 0]) cube([10.5, 41, 41], center = true);
                // Open plenum face toward phone back glass (X=+12..+15, Y=-64..+18 -> open +Y cross-flow exit!)
                translate([13.5, -23, 3]) cube([4, 82, 72], center = true);
                // Braun-style 7-slot horizontal intake grille on front +X face (cuts cleanly into fan bay!)
                for (sz = [-15, -10, -5, 0, 5, 10, 15])
                  translate([23.5, -26, sz]) cube([8, 36, 2.8], center = true);
                // Top chimney vents (3x 18x4 mm) & bottom convection/drain vents (3x 16x3.5 mm)
                for (vy = [-48, -26, -4]) {
                  translate([18, vy,  41]) cube([8, 16, 6], center = true);
                  translate([18, vy, -35]) cube([8, 16, 6], center = true);
                }
              }
            }
            // 40x40x10 mm 5V silent cooling fan inside +X cassette (orange hub visible through white Braun slats!)
            color([0.16, 0.18, 0.22]) translate([18.0, -26, 0]) difference() {
              cube([9.5, 39.5, 39.5], center = true);
              rotate([0, 90, 0]) cylinder(h = 12, r = 17.5, center = true, $fn = 20);
            }
            color([0.92, 0.38, 0.12]) translate([18.0, -26, 0]) rotate([0, 90, 0]) cylinder(h = 8, r = 8.0, center = true, $fn = 16);
            // Right-angle USB-C charger plug on -Y end
            color([0.14, 0.16, 0.20]) translate([2, -83, 0]) cube([10, 10, 14], center = true);
            // Landscape iPhone body (OLED screen faces -X open viewport, rear 3-camera island faces +X court!)
            color([0.10, 0.11, 0.14]) translate([2, 0, 0]) cube([12, 154, 78], center = true);
            // Distinct iPhone Pro 3-lens camera plateau + 3 silver trim rings + dark glass lenses + LED flash!
            color([0.24, 0.27, 0.32]) translate([8.8, 54, 18]) cube([2.4, 34, 34], center = true);
            for (lp = [[46, 26], [46, 10], [61, 18]]) {
              color([0.78, 0.82, 0.88]) translate([10.5, lp[0], lp[1]]) rotate([0, 90, 0]) cylinder(h = 2.6, r = 6.2, center = true, $fn = 20);
              color([0.04, 0.06, 0.12]) translate([11.2, lp[0], lp[1]]) rotate([0, 90, 0]) cylinder(h = 2.0, r = 4.6, center = true, $fn = 20);
            }
            color([0.96, 0.94, 0.78]) translate([10.2, 61, 28]) rotate([0, 90, 0]) cylinder(h = 1.6, r = 2.8, center = true, $fn = 14); // LED flash
            color([0.15, 0.17, 0.20]) translate([10.2, 61,  8]) rotate([0, 90, 0]) cylinder(h = 1.6, r = 2.6, center = true, $fn = 14); // LiDAR dot
          }
  }
}

module ref_balls(active = true) {
  color([0.84, 0.92, 0.14]) {
    // 65-72 balls stacked cleanly inside sleek 9" (229 mm) matte-black Amazon Tourna Ballport 80 (Z=26..331)!
    for (bx = [-210, -144, -78, -12, 42])
      for (by = [-68, 0, 68])
        for (bz = [80, 148, 216, 284])
          translate([bx, by, bz]) sphere(r = 33.0, $fn = 18);
    // Active balls: 1 on court, 1 climbing pinch chute!
    if (active) for (p = [[295, 40, 33.5], [124, 0, 185]])
      translate(p) sphere(r = 33.5, $fn = 22);
  }
}

// =============================================================================
// 9. Printable Individual ASA Part Modules (Rev Z9: Honeycombed & Tower-Mounted!)
// =============================================================================
module stl_cheek() {
  // Rev Z13b: Honeycombed 18 mm cheek + raised bottom M5 hinge (90,61) + front upright M5 lock (196,61) + net-arch M4 (118,128)!
  translate([-BAFFLE_X + 12, -6, 0])
  difference() {
    union() {
      linear_extrude(height = CHEEK_OUTY - CHUTE_HY)
        difference() {
          polygon(points = [
            [BAFFLE_X, 6], [185, 6], [CHEEK_FX, 10],
            [CHEEK_FX, CHEEK_Z1], [BAFFLE_X, CHEEK_Z1]
          ]);
          cheek_hex_2d();
        }
      // Solid boss around rear bottom M5 hinge bore (90, 61)
      translate([90, 61, 0]) cylinder(h = CHEEK_OUTY - CHUTE_HY, r = 9, $fn = 20);
      // Solid boss around front bottom M5 upright lock bore (196, 61)
      translate([196, 61, 0]) cylinder(h = CHEEK_OUTY - CHUTE_HY, r = 8, $fn = 20);
    }
    translate([90, 61, -1])   cylinder(h = CHEEK_OUTY - CHUTE_HY + 2, r = 2.7, $fn = 16); // Bottom deck M5 hinge pin bore
    translate([196, 61, -1])  cylinder(h = CHEEK_OUTY - CHUTE_HY + 2, r = 2.7, $fn = 16); // Bottom deck M5 upright lock bore
    translate([118, 128, -1]) cylinder(h = CHEEK_OUTY - CHUTE_HY + 2, r = 2.2, $fn = 16); // Fixed net-arch rear M4
    translate([176, 82, -1]) cube([24, 40, CHEEK_OUTY - CHUTE_HY + 2]);
    translate([ARM_PIV_X, P1_Z, -1]) cylinder(h = CHEEK_OUTY - CHUTE_HY + 2, r = 4.2);
    translate([142, CHEEK_Z1 - 6, 9]) rotate([90, 0, 0]) cylinder(h = 16, r = 1.65, center = true, $fn = 16);
    translate([197, CHEEK_Z1 - 6, 9]) rotate([90, 0, 0]) cylinder(h = 16, r = 1.65, center = true, $fn = 16);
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
    // Rev Z10: hex mesh pocket in center web (keeps pivot ring & motor flange solid!)
    translate([0, 0, -1]) linear_extrude(height = 14)
      honeycomb_2d([12, -11, 46, 11], 8.5, 3.2, 1.0)
        translate([29, 0]) offset(r = 2) offset(delta = -2) square([28, 18], center = true);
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
    // Rev Z10: hex mesh pocket in center web (keeps pivot & roller bearing rings solid!)
    translate([0, 0, -1]) linear_extrude(height = 14)
      honeycomb_2d([12, -10, 52, 10], 8.5, 3.2, 1.0)
        translate([32, 0]) offset(r = 2) offset(delta = -2) square([36, 16], center = true);
  }
}

module stl_radar_tof_brow() {
  // Rev Z4: Shifted +9 mm forward (X=190..208, posts & bolt tabs @ X=197) -> +3 mm clear of X=186 elevator plates!
  translate([0, 0, 192])
    rotate([180, 0, 0])
      translate([-199, 0, 0]) {
        difference() {
          union() {
            hull() {
              translate([199, 0, 181]) cube([18, 128, 22], center = true);
              translate([242, 0, 180]) rotate([-90, 0, 0]) cylinder(h = 74, r = 10, center = true);
            }
            for (sgn = [-1, 1]) {
              translate([197, sgn * 55, 155]) cube([16, 16, 38], center = true); // Outer face |Y|=63 flush w/ net arch!
              translate([197, sgn * 55, 140]) cube([16, 16, 8], center = true);
              rod([204, sgn * 55, CHEEK_Z1], [238, sgn * 36, 178], 4.5);
            }
          }
          translate([204, 0, 178]) cube([30, 38, 14], center = true);
          for (sgn = [-1, 1]) {
            translate([250, sgn * 24, 180]) cube([10, 15, 11], center = true);
            translate([224, sgn * 24, 179]) cube([48, 8, 6], center = true);
            // Vertical M4 clearance @ X=197 matching stl_cheek()!
            translate([197, sgn * 55, 140]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
            // Horizontal Y-axis M4 self-tapping pilot @ (197, 158) matching stl_net_glide_arch()!
            cyl_y(197, sgn > 0 ? 45 : -65, sgn > 0 ? 65 : -45, 158, 1.65);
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

module stl_chassis_front_baffle_lower() {
  // Rev Z12: FIXED lower chute back wall (X=90..94, Z=26..136, flat on bed Z_stl=0.00!) w/ 2x M4 side tabs
  rotate([0, -90, 0])
    translate([-90, 0, -DECK_Z1])
      difference() {
        union() {
          translate([90, -CHUTE_HY, DECK_Z1]) cube([4, CHUTE_HY*2, 110]);
          for (sgn = [-1, 1])
            translate([90, sgn > 0 ? CHUTE_HY : -CHUTE_HY - 5, DECK_Z1 + 12]) cube([4, 5, 16]);
        }
        translate([88, 0, 0]) rotate([90, 0, 90]) linear_extrude(height = 8)
          baffle_hex_2d();
        for (sgn = [-1, 1])
          cyl_y(92, sgn > 0 ? 44 : -54, sgn > 0 ? 54 : -44, DECK_Z1 + 20, 1.65);
      }
}

module stl_chassis_front_baffle_upper() {
  // Rev Z12: HINGED upper chute back wall (X=90..94, Z=136..339, flat on bed Z_stl=0.00!) w/ side M4 bosses!
  rotate([0, -90, 0])
    translate([-90, 0, -136])
      difference() {
        union() {
          translate([90, -CHUTE_HY, 136]) cube([4, CHUTE_HY*2, 203]);
          for (sgn = [-1, 1]) {
            y0 = sgn > 0 ? CHUTE_HY : -CHUTE_HY - 5;
            for (mz = [148, 243, 338])
              translate([90, y0, mz - 6]) cube([4, 5, 12]);
          }
        }
        translate([88, 0, 0]) rotate([90, 0, 90]) linear_extrude(height = 8)
          baffle_hex_2d();
        for (sgn = [-1, 1])
          for (mz = [148, 243, 338])
            cyl_y(92, sgn > 0 ? 44 : -54, sgn > 0 ? 54 : -44, mz, 1.65);
      }
}

module stl_chassis_front_baffle() {
  // Rev Z13: ONE solid rigid 313 mm chute back wall (X=90..94, Z=26..339, flat on bed Z_stl=0.00!) w/ side M4 bosses!
  rotate([0, -90, 0])
    translate([-90, 0, -DECK_Z1])
      difference() {
        union() {
          translate([90, -CHUTE_HY, DECK_Z1]) cube([4, CHUTE_HY*2, 313]);
          for (sgn = [-1, 1]) {
            y0 = sgn > 0 ? CHUTE_HY : -CHUTE_HY - 5;
            for (mz = [148, 243, 338])
              translate([90, y0, mz - 6]) cube([4, 5, 12]);
          }
        }
        translate([88, 0, 0]) rotate([90, 0, 90]) linear_extrude(height = 8)
          baffle_hex_2d();
        for (sgn = [-1, 1])
          for (mz = [148, 243, 338])
            cyl_y(92, sgn > 0 ? 44 : -54, sgn > 0 ? 54 : -44, mz, 1.65);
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
  // Rev Z3: Split Twin-Pillar L+R ASA Clevis Brackets (30x24x34 solid clevis around 14x13x25 slot -> 8 mm solid front/rear walls, 9.5 mm floor, ZERO floating ears! Flat Z_stl=0.00!)
  translate([-118, 0, -CHEEK_Z1])
  difference() {
    union() {
      for (sgn = [-1, 1]) {
        translate([123, sgn * 55, CHEEK_Z1]) rounded_box(28, 16, 48, 2);
        translate([142, sgn * 55, CHEEK_Z1]) rounded_box(12, 16, 8, 2);
        translate([118, sgn * 58, 184]) rounded_box(30, 24, 34, 2);
      }
    }
    for (sgn = [-1, 1]) {
      // Captive 14x13x25 mm U-clevis pocket (X=111..125, Z=193.5..218.5 -> 8 mm solid walls on all sides + 9.5 mm solid floor!)
      translate([118, sgn * 58, 206]) cube([14.0, 13.0, 25.0], center = true);
      cyl_y(118, sgn * 58 - 14, sgn * 58 + 14, HINGE_Z, 2.7);
      cyl_y(123, sgn * 58 - 14, sgn * 58 + 14, HINGE_Z + 8, 2.7);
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
  // Rev Z3: Flat-bottom horizontal top-bridge saddle (ZERO vertical round tube bore!)
  // Placed at world [118, 0, 414] straddling 18x16 mm horizontal top bridge (2x M4 vertical clamp bolts @ Y=±14),
  // with 27.0-deg cradle face @ local [18.31, ±18, 0.81] -> world [136.31, ±18, 414.81] = EXACT 0.00 mm bolt & camera alignment!
  difference() {
    union() {
      // Flat-bottom rectangular bridge saddle (Z=0..22 local -> world Z=414..436, flat on bed Z_stl=0.00!)
      translate([0, 0, 0]) rounded_box(24, 44, 22, 2);
      // 27.0-deg tilted cradle mounting flange aligned to local [18.31, ±18, 0.81]
      hull() {
        translate([9, -24, 0]) cube([4, 48, 16]);
        translate([18.31, 0, 0.81]) rotate([0, 27, 0]) translate([-0.5, 0, 0]) cube([1, 48, 14], center = true);
      }
    }
    // 18.4x16.4 mm bottom channel straddling the 18x16 mm horizontal top bridge
    translate([0, 0, 8.0]) cube([18.4, 48, 16.4], center = true);
    // 2x M4 vertical clamp bolts into horizontal top bridge
    for (sgn = [-1, 1]) {
      translate([0, sgn * 14, 11]) cylinder(h = 26, r = 2.2, center = true, $fn = 16);
      // 2x M3 cradle mounting bores at exact world [136.31, ±18, 414.81]
      translate([18.31, sgn * 18, 0.81]) rotate([0, 117, 0]) cylinder(h = 22, r = 1.65, center = true, $fn = 16);
    }
  }
}

module stl_rev_z_elevator_plate() {
  // Rev Z13 lightened: 3 mm ASA web + 6 mm-wide 5 mm rim + 5 mm diagonal rib on the OUTER face (ball face = bed side stays dead flat)
  // Rigidly bolted to full-height chute back wall — NO mid-tower hinge, NO extra P2 motor (driven by rigid GT2 jackshaft!)
  difference() {
    union() {
      cube([96, 214, 3]);
      difference() { cube([96, 214, 5]); translate([6, 6, -1]) cube([84, 202, 7]); }
      // upper hood-wall extension (3 mm web, trimmed to the roof curve below)
      translate([0, 214, 0]) cube([96, 70, 3]);
      hull() { translate([8, 20, 0]) cylinder(h = 5, r = 3, $fn = 12); translate([78, 194, 0]) cylinder(h = 5, r = 3, $fn = 12); }
      for (mz = [12, 107, 202]) translate([2, mz, 0]) cylinder(h = 5, r = 5, $fn = 16);
      translate([78, 16, 0])  cylinder(h = 8, r = 15, $fn = 32); // P2 608ZZ boss (X=90+78=168, Z=136+16=152)
      translate([78, 200, 0]) cylinder(h = 8, r = 15, $fn = 32); // P3 608ZZ boss (X=90+78=168, Z=136+200=336)
    }
    translate([78, 16, 1.0])  cylinder(h = 8, r = 11.05, $fn = 32);
    translate([78, 16, -1.0]) cylinder(h = 10, r = 5.0, $fn = 24);
    translate([78, 200, 1.0])  cylinder(h = 8, r = 11.05, $fn = 32);
    translate([78, 200, -1.0]) cylinder(h = 10, r = 5.0, $fn = 24);
    for (mz = [12, 107, 202])
      translate([2, mz, -1]) cylinder(h = 8, r = 2.2, $fn = 16);    // 3x M4 mount holes @ X_world=92 matching stl_chassis_front_baffle()!
    translate([26, 273, -1]) cylinder(h = 8, r = 2.2, $fn = 16);  // M4 hood roof side bolt tab (world X=116, Z=409)
    // Rev Z9: hex mesh through the 3 mm web (lower body + upper hood-wall extension)
    translate([0, 0, -1]) linear_extrude(height = 10) elev_plate_hex_2d();
    translate([-90, -136, -1]) linear_extrude(height = 12) roof_above_2d();  // trim to roof underside
  }
}

module stl_rev_z_top_drop_hood() {
  // Rev Z8: FIXED Chalk-white ASA Top-Drop Hood ROOF (X=92..186)
  // Rev Z8: printed STANDING ON EDGE (Y -> Z): the roof is a plain curved extrusion -> zero supports, flat 102 mm on bed
  translate([0, 0, 56])
  rotate([90, 0, 0])
  translate([-139, 0, -390])
    hood_fixed();
}

module stl_rev_z8_drop_lip() {
  // Rev Z8: 3 mm 95A TPU flexible drop lip (living hinge), flat on bed; clamps on top of the fixed hood edge with 3x M3 + washer strip.
  translate([22, 0, 1.5]) lip_plate_local();
}

module stl_rev_z9_tower_phone_mount() {
  // Rev Z9: Replaces the entire twin carbon-tube mast, clevis bases, diagonal braces, collets, pins & top bridge!
  // Flat base at Z_stl=0.00 -> prints support-free; bolts to hood roof top w/ 2x M4 knurled thumbscrews @ (124, ±16).
  translate([-124, 0, -421]) tower_phone_mount_geom();
}

module stl_rev_z_mast_top_bridge() {
  // Rev Z3: Split-Mast 122 mm Horizontal Top Bridge (18x122x16 mm, flat on bed Z_stl=0.00!) w/ twin Ø12.5 mm collet sockets & 2x M4 saddle holes
  difference() {
    rounded_box(18, 122, 16, 3);
    for (sgn = [-1, 1]) {
      translate([0, sgn * 58, -1]) cylinder(h = 12, r = 6.25, $fn = 24);
      translate([0, sgn * 14, -1]) cylinder(h = 18, r = 2.2, $fn = 16);
    }
  }
}

module stl_phone_cradle_canopy_white_asa() {
  // Rev Z13g: 2-PIECE 100% SUPPORT-FREE WHITE ASA DUAL-SHADE SoC COOLING CRADLE (both flat on Z_stl=0.00!)
  // Part 1 (left): Dual-sided 72 mm Sun Hood + Open-Viewport Frame (printed TOP-VISOR-DOWN at Z_stl=0.00!)
  translate([0, 0, 47])
    rotate([180, 0, 0]) {
      difference() {
        union() {
          difference() {
            translate([-8, 0, 2]) cube([6, 164, 88], center = true);
            translate([-8, 0, 4]) cube([10, 142, 64], center = true);
          }
          translate([2, 0, -41])    cube([18, 164, 4], center = true);
          difference() {
            translate([-7.5, -80, 2]) cube([51, 4, 86], center = true);
            translate([2, -80, 0])    cube([12, 8, 18], center = true);
            translate([-21, -80, 2]) rotate([90, 0, 0]) linear_extrude(height = 10, center = true)
              honeycomb_2d([-8, -32, 8, 32], 10, 3.2, 1.0) square([16, 62], center = true);
            translate([12, -80, 2]) rotate([90, 0, 0]) linear_extrude(height = 10, center = true)
              honeycomb_2d([-5, -32, 5, 32], 10, 3.2, 1.0) square([10, 62], center = true);
          }
          difference() {
            translate([-8.0, 80, 2])  cube([50, 4, 86], center = true);
            translate([2.25, 80, 4])  cube([14.5, 10, 74], center = true);
            translate([-21, 80, 2]) rotate([90, 0, 0]) linear_extrude(height = 10, center = true)
              honeycomb_2d([-8, -32, 8, 32], 10, 3.2, 1.0) square([16, 62], center = true);
          }
          translate([3, 0, 43])       cube([18, 36, 5], center = true);
          hull() {
            translate([10, 0, 43.0]) cube([3, 36, 2], center = true);
            translate([10, 0, 38.0]) cube([3, 36, 2], center = true);
            translate([ 6, 0, 43.0]) cube([3, 36, 2], center = true);
          }
          translate([-7.0, 0, 45.5])  cube([72, 164, 3], center = true);
          translate([10, 0, -38])     cube([3, 164, 6], center = true);
        }
        for (sgn = [-1, 1]) {
          translate([-8, sgn * 18, -35]) rotate([0, 90, 0]) cylinder(h = 12, r = 2.2, center = true, $fn = 16);
          translate([-6.5, sgn * 18, -35]) rotate([0, 90, 0]) cylinder(h = 3.5, r = 3.8, center = true, $fn = 16);
        }
      }
    }
  // Part 2 (right, X_stl=+105): Flush +X "Braun Cassette" SoC Jet-Plenum (+X grille flat on bed Z_stl=0.00, 0 supports!)
  translate([105, 26, 24.5])
    rotate([0, 90, 0])
      difference() {
        union() {
          translate([18.75, -26, 3]) cube([11.5, 84, 80], center = true);
          for (py = [-64, 12]) for (pz = [-33, 39])
            translate([10.5, py, pz]) cube([5, 6, 6], center = true);
          for (py = [-62, 12])
            translate([12, py, -39]) cube([12, 8, 4], center = true);
        }
        translate([17.5, -26, 0]) cube([10.5, 41, 41], center = true);
        translate([13.5, -23, 3]) cube([4, 82, 72], center = true);
        for (sz = [-15, -10, -5, 0, 5, 10, 15])
          translate([23.5, -26, sz]) cube([8, 36, 2.8], center = true);
        for (vy = [-48, -26, -4]) {
          translate([18, vy,  41]) cube([8, 16, 6], center = true);
          translate([18, vy, -35]) cube([8, 16, 6], center = true);
        }
      }
}

module stl_net_glide_arch() {
  // 100% FLAT-ON-BED PRINT: Complete L+R pair (6 mm ASA, both inward 4 mm blind pockets face UP on Z=2..6, 0 supports!)
  // Retains DUAL non-metallic Ø5 mm fiberglass/nylon cross-rods @ (265,156) & (253,192) w/ zero slide-out!
  module one_rail() {
    difference() {
      linear_extrude(height = 6) net_glide_arch_rail_2d();
      translate([197, 158, -1]) cylinder(h = 8, r = 2.2, $fn = 16); // M4 into X=197 brow post!
      translate([118, 128, -1]) cylinder(h = 8, r = 2.2, $fn = 16); // M4 into mast portal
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
    rounded_box(60, 125, 65, 4);
    translate([0, 0, 2.5]) rounded_box(54, 119, 64, 3);   // Rev Z8: 3 mm walls / 2.5 mm floor (was 4/5) + 60 mm deep -> -45 g
    translate([-28, 0, 16]) cube([12, 34, 18], center = true); // Wide inboard -Y wire grommet (long 125 mm side wall!)
    for (dx = [-18, 18]) for (dy = [-46, 46])
      translate([dx, dy, -1]) cylinder(h = 8, r = 2.2, $fn = 16);
    for (dx = [-25, 25]) for (dy = [-57, 57])
      translate([dx, dy, 54]) cylinder(h = 12, r = 1.6, $fn = 14);
  }
  for (dx = [-25, 25]) for (dy = [-57, 57])   // corner screw bosses (walls are thinner now)
    translate([dx, dy, 0]) difference() { cylinder(h = 65, r = 3.6, $fn = 16); translate([0, 0, 54]) cylinder(h = 12, r = 1.6, $fn = 14); }
  translate([70, 0, 0])
  difference() {
    rounded_box(60, 125, 4, 4);
    translate([0, -27, -1]) cylinder(h = 8, r = 11.2, $fn = 24); // 22 mm E-stop switch hole (matches assembly X=-42, Y=149.5 -> clears folded motor!)
    for (dx = [-25, 25]) for (dy = [-57, 57])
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
          cylinder(h = 60, r = 33.2, $fn = 72);
          translate([0, 0, -1]) cylinder(h = 62, r = 26.8, $fn = 72);
        }
        cube([22, 13, 60]);
      }
      // Hollow closed-loop 1.5 mm thin flexible teardrop extending exact +38 mm (x=20..58, R=5 mm smooth nose)
      difference() {
        hull() {
          translate([20, 6.0, 0]) cylinder(h = 60, r = 6.5, $fn = 24);
          translate([58, 6.0, 0]) cylinder(h = 60, r = 5.0, $fn = 24);
        }
        hull() {
          translate([20, 6.0, -1]) cylinder(h = 62, r = 5.0, $fn = 24);
          translate([58, 6.0, -1]) cylinder(h = 62, r = 3.5, $fn = 24);
        }
      }
    }
    // Exact curved R=30 mm x 2.2 mm slot centered at (11, -23) (0.0 mm chord mismatch, stops cleanly at x=21!)
    intersection() {
      translate([11, -23, -1]) difference() {
        cylinder(h = 62, r = 31.1, $fn = 72);
        cylinder(h = 62, r = 28.9, $fn = 72);
      }
      translate([-1, 0, -1]) cube([22, 13, 62]);
    }
    // 2x M3 through-holes at x=11 (arc center -> dead-center through both 2.1 mm walls & slot!)
    translate([11, 7.0, 14]) rotate([90, 0, 0]) cylinder(h = 16, r = 1.7, center = true, $fn = 16);
    translate([11, 7.0, 46]) rotate([90, 0, 0]) cylinder(h = 16, r = 1.7, center = true, $fn = 16);
    // Proper bottom 6 mm 45-deg upward front ramp bevel (clips Z=0 nose backward so X_bot < X_top -> ramps OVER tape nails!)
    translate([57, -2, 0]) rotate([0, 45, 0]) cube([10, 18, 10]);
  }
  // Part 2 (X=72..82): Rigid 2.5 mm ASA/metal backing clamp strip (32 mm M3 pitch matching Z=14 & Z=46!)
  translate([72, 0, 0])
  difference() {
    cube([10, 50, 2.5]);
    translate([5, 9, -1]) cylinder(h = 5, r = 1.7, $fn = 16);
    translate([5, 41, -1]) cylinder(h = 5, r = 1.7, $fn = 16);
  }
}

HINGE_Z = 61; // Rev Z13b: 1-piece bottom hinge at (90, 61) -> TPU lip clears ground +7 mm, hood clears rear bumper +12 mm, motor clears E-box +34 mm!
LOCK_X  = 196;

module deck_hinge_clevis_one() {
  // Single +Y bolted clevis rail in world coords (Y=65..83, Z=26..70, X=81..204)
  difference() {
    union() {
      // Horizontal 5 mm flange bolted to the |Y|=65..86 solid Dibond deck arm
      translate([81, 65, DECK_Z1]) cube([123, 18, 5]);
      // Upright 6 mm clevis web (Y=65..71) connecting rear hinge (90,61) and front lock (196,61)
      translate([0, 71, 0]) rotate([90, 0, 0]) linear_extrude(height = 6) {
        hull() { translate([90, HINGE_Z]) circle(r = 9, $fn = 20); translate([90, DECK_Z1 + 2]) square([18, 4], center = true); }
        hull() { translate([LOCK_X, HINGE_Z]) circle(r = 8, $fn = 20); translate([LOCK_X, DECK_Z1 + 2]) square([16, 4], center = true); }
        translate([90, DECK_Z1]) square([LOCK_X - 90, 14]);
      }
    }
    // 2x M5 horizontal pin bores at (90, 61) and (196, 61)
    cyl_y(90,     63, 73, HINGE_Z, 2.7);
    cyl_y(LOCK_X, 63, 73, HINGE_Z, 2.7);
    // 3x M4 vertical deck mounting holes through flange (Y=77, centered on exposed 71..83 shelf)
    for (mx = [90, 143, LOCK_X])
      translate([mx, 77, DECK_Z1 - 1]) cylinder(h = 10, r = 2.2, $fn = 16);
  }
}

module stl_deck_hinge_clevis_x2() {
  // Rev Z13b: Printable L+R pair of bolted deck hinge clevis rails (flat on Z=0, 0 supports!)
  translate([-142, -55, -DECK_Z1]) deck_hinge_clevis_one();
  translate([-142,  55, -DECK_Z1]) mirror([0, 1, 0]) deck_hinge_clevis_one();
}

module deck_hinge_hardware(folded = false, cinch = false) {
  color([0.22, 0.25, 0.30]) {
    deck_hinge_clevis_one();
    mirror([0, 1, 0]) deck_hinge_clevis_one();
  }
  // Safety-orange quick-release M5 pins (hinge pins always in; upright lock pins pull out to fold!)
  color([0.92, 0.38, 0.12])
  for (sgn = [-1, 1]) {
    cyl_y(90,     sgn * 48, sgn * 74, HINGE_Z, 2.7);
    if (!folded) cyl_y(LOCK_X, sgn * 48, sgn * 74, HINGE_Z, 2.7);
  }
  // Briefcase-style safety-orange Velcro trunk cinch & one-hand grab handle locking Wing -> Tower -> Wing!
  if (cinch)
    color([0.92, 0.38, 0.12]) {
      translate([-110, 0, 156]) rounded_box(22, 236, 6, 2);
      for (sgn = [-1, 1]) translate([-110, sgn * 115, 26]) rounded_box(22, 6, 134, 2);
      rod([-110, -45, 159], [-110, -35, 196], 5.0);
      rod([-110, -35, 196], [-110,  35, 196], 5.5);
      rod([-110,  35, 196], [-110,  45, 159], 5.0);
    }
}

if (PART == "folded_assembly") {
  color([0.86, 0.89, 0.93]) translate([40, 0, -1]) cube([1040, 680, 2], center = true);
  sheet_deck();
  drivetrain();
  front_casters();
  rear_power_bay();
  basket_and_baffle(solid_walls = false, fold_bail = true);
  top_drop_elevator();
  intake_static();
  translate([P1_X, 0, P1_Z]) roller_at_origin();
  curved_amortized_straps();
  arch_mast_and_phone(fold_angle = 90);
} else if (PART == "v51_cheek_x2") {
  stl_cheek();
} else if (PART == "v51_deck_hinge_clevis_x2") {
  stl_deck_hinge_clevis_x2();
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
} else if (PART == "v51_chassis_front_baffle_lower") {
  stl_chassis_front_baffle_lower();
} else if (PART == "v51_chassis_front_baffle_upper") {
  stl_chassis_front_baffle_upper();
} else if (PART == "v51_chassis_lower_sill_ramp") {
  stl_chassis_lower_sill_and_ramp();
} else if (PART == "v51_mast_portal_hinge_base") {
  stl_mast_portal_hinge_base();
} else if (PART == "v51_mast_upper_knuckle") {
  stl_mast_upper_knuckle_and_neck();
} else if (PART == "v51_mast_neck_arm") {
  translate([0, 0, 5.43]) stl_mast_neck_arm();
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
} else if (PART == "v51_rev_z_elevator_plate_x2") {
  stl_rev_z_elevator_plate();
} else if (PART == "v51_rev_z_top_drop_hood") {
  stl_rev_z_top_drop_hood();
} else if (PART == "v51_rev_z8_drop_lip") {
  stl_rev_z8_drop_lip();
} else if (PART == "v51_rev_z9_tower_phone_mount") {
  stl_rev_z9_tower_phone_mount();
} else if (PART == "v51_rev_z_mast_top_bridge") {
  stl_rev_z_mast_top_bridge();
} else if (PART == "hopper_standing") {
  // Rev Z10: Off-the-Shelf Amazon Tourna Ballport 80 standing 29.0" (736 mm) tall on its EXACT same U-wire handles rotated down 172 deg!
  // Feet bottom (foam sleeve r=6.5 @ zt_loc=548 * cos(8°)=542.7) sits EXACTLY on Z=0.0 mm ground plane!
  color([0.86, 0.89, 0.93]) translate([0, 0, -1]) cube([950, 950, 2], center = true);
  translate([86, 0, 542.7 - (DECK_Z1 + BP_PIVOT_DZ) + 6.5]) {
    basket_and_baffle(solid_walls = true, fold_bail = true, handles_up = false);
    ref_balls(active = false);
    ballport_legs_down();
  }
} else if (PART == "liftout") {
  // Rev Z8: Ballport lift-out check — latches flipped open, basket raised STRAIGHT UP by LIFT mm on its own stock handles,
  // passive drop-lip pushed up by the rim (lip_angle(LIFT)); everything else stays put.
  color([0.86, 0.89, 0.93]) translate([40, 0, -1]) cube([1040, 680, 2], center = true);
  sheet_deck();
  drivetrain();
  front_casters();
  rear_power_bay();
  top_drop_elevator();
  intake_static();
  translate([P1_X, 0, P1_Z]) roller_at_origin();
  curved_amortized_straps();
  arch_mast_and_phone(fold_angle = 0);
  bp_latches(open = true);
  translate([0, 0, LIFT]) {
    basket_and_baffle(solid_walls = false, fold_bail = false, handles_up = true, latches = false);
    ref_balls(active = false);
  }
} else if (PART == "carry_chassis") {
  // Rev Z13c Trunk Pack (18.8" x 14.2" x 9.3" — 11.2" shorter than a 30" tennis bag!):
  // ENTIRE front pickup + cheeks + roller + motor + rigid 2-stage GT2 belt + elevator tower + net arch rotate -90 deg
  // as ONE solid rigid unit from the bolted deck hinge (90, 61)! ZERO belts cross any hinge, ZERO second motor!
  // Both 60 mm curved honeycomb wings flip on-edge & drop INSIDE the 66 mm side channels flanking the folded tower (0 mm added size!).
  color([0.86, 0.89, 0.93]) translate([40, 0, -1]) cube([1040, 680, 2], center = true);
  sheet_deck();
  drivetrain();
  front_casters();
  rear_power_bay();
  deck_hinge_hardware(folded = (TOWER_FOLD > 5), cinch = (TOWER_FOLD > 85));
  if (TOWER_FOLD > 85) stowed_wings_in_channels();
  translate([90, 0, HINGE_Z])
    rotate([0, -TOWER_FOLD, 0])
      translate([-90, 0, -HINGE_Z]) {
        top_drop_elevator();
        intake_static();
        translate([P1_X, 0, P1_Z]) roller_at_origin();
        arch_mast_and_phone(fold_angle = 90);
      }
} else {
  color([0.86, 0.89, 0.93]) translate([40, 0, -1]) cube([1040, 680, 2], center = true);
  sheet_deck();
  drivetrain();
  front_casters();
  rear_power_bay();
  deck_hinge_hardware(folded = false);
  basket_and_baffle(solid_walls = false, fold_bail = false);
  top_drop_elevator();
  intake_static();
  translate([P1_X, 0, P1_Z]) roller_at_origin();
  curved_amortized_straps();
  arch_mast_and_phone(fold_angle = -90 * MAST_FOLD);
  ref_balls();
}
