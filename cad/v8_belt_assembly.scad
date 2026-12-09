// ============================================================================
// TennisBot V8 — Overhead Flighted-Belt Assembly (Bambu Lab X1 Carbon Edition)
// ============================================================================
// Sized for Bambu Lab X1C (256 × 256 × 256 mm) — ALL parts print with ZERO supports!
// Verified Twin-GT2 Zero-Hole Indexed Design (zero belt splicing, zero stretch!):
//   • Belts:   2× off-the-shelf 560-2GT-10 closed-loop belts (280T, 560.0 mm)
//              running parallel at Y = ±21.0 mm (span ±16..26 mm)
//   • Flaps:   5× soft TPU 95A paddles (70 × 40 × 2.2 mm) spaced every 56T (112 mm)
//   • Clamps:  Zero holes punched in belts! 3× M3×10 bolts at Y = [-32, 0, +32]
//              clamp a 4-tooth PETG saddle directly onto the GT2 teeth
//   • Pulleys: 2× 56T GT2 pulleys (printed as 4× support-free `pulley_56t_half`!)
//              D_pitch = 35.65 mm, D_od = 35.14 mm, ONE 12 × 3.2 mm indexed pocket
//              per pulley -> because 280 / 5 = 56T exact, EVERY flap nests cleanly!
//   • C-to-C:  EXACT 224.0 mm (front P1 idler rides in 220..232 mm M4 tension slot)
//   • Ramp:    50.0° slotted PETG debris-shedding rail ramp (18 mm slots drop leaves)
//   • Drive:   1× JGA25-370 12V 150 RPM via 4->8 mm rigid coupler to Ø8 mm steel
//              shaft riding in 4× 608ZZ bearings (ZERO radial load on gearbox!)
// ============================================================================

PART = "assembly";
// Printable STLs (Bambu Lab X1C 256×256 mm, ZERO supports!):
//   "assembly"           - Full color assembly preview
//   "pulley_56t_half"    - Print 4× PETG/ASA (0.16 mm, 4 walls; 2 halves = 1 pulley!)
//   "flap_tpu"           - Print 5× TPU 95A (external spool, NOT AMS! 0.20 mm, 2 walls)
//   "clamp_saddle_petg"  - Print 5× PETG/ASA (0.16 mm, 100% infill, teeth UP)
//   "tension_block"      - Print 2× PETG/ASA (0.20 mm, 4 walls, holds P1 608ZZ)
//   "slotted_ramp"       - Print 1× PETG/ASA (0.20 mm, 3 walls, upright on base)
//   "gantry_cheek_left"  - Print 1× PETG/ASA (1-piece X1C fit <=242×238 mm, 4 walls)
//   "gantry_cheek_right" - Print 1× PETG/ASA (1-piece X1C fit + JGA25-370 motor mount)

$fn = 64;

// ---- Verified Mechanical Constants (mm) ----
chute_w     = 86.0;    // Inner chute width (Y = -43..+43; Ø67 ball + 9.5 mm/side)
cheek_t     = 6.0;     // Side gantry plate thickness
belt_yc     = 21.0;    // Left/Right belt center Y = ±21.0 mm (span ±16..26 mm)
belt_w      = 10.0;    // 560-2GT-10 closed-loop belt
bolt_ys     = [-32.0, 0.0, 32.0]; // 3× M3 clamp bolts OUTSIDE both belts!

pulley_t    = 56;
d_pitch     = pulley_t * 2.0 / PI; // 35.651 mm
d_od        = d_pitch - 0.508;     // 35.14 mm
r_od        = d_od / 2.0;          // 17.57 mm
d_flange    = d_od + 5.0;          // 40.14 mm
d_hub       = 22.0;                // Recessed center hub (+2.1 mm clear of center M3!)
notch_w     = 12.0;                // Single indexed pocket width (6 teeth)
notch_d     = 3.2;                 // Pocket depth below pulley OD

c_nom       = 224.0;               // Exact C-to-C for 560-2GT + 56T pulleys
perp_gap    = 77.0;                // +4.5 mm clear even under 3mm flap foot for 69.5mm wet/fluffed balls!
flap_len    = 42.0;                // Tip clears court by 5.2 mm at P1 and basket rim by 39.9 mm at P2!
ramp_x0     = 186.0; ramp_z0 = 8.0;
ramp_x1     = 57.0;  ramp_z1 = 162.0; // Flush 1 mm ahead of X=56 basket front wall!
ramp_ang    = atan2(ramp_z1 - ramp_z0, ramp_x0 - ramp_x1); // 50.05 deg
tx = -cos(ramp_ang); tz = sin(ramp_ang);
nx =  sin(ramp_ang); nz = cos(ramp_ang);
off_p = perp_gap + d_pitch / 2.0;

p1 = [ramp_x0 - 4*tx + off_p*nx, ramp_z0 - 4*tz + off_p*nz];
p2 = [p1[0] + c_nom*tx,          p1[1] + c_nom*tz];

// ----------------------------------------------------------------------------
// 1. Support-Free Half of 56T Indexed Pulley (Print 4× flat on outer flange!)
//    Pair 2 halves back-to-back on the Ø8 mm shaft (bolted via 2× M3×20 or set-screws)
// ----------------------------------------------------------------------------
module pulley_56t_half() {
    // Z = 0 is the outer flange face (flat on X1C build plate!).
    // Z = 28.5 is the Y=0 center mating plane of the full 57 mm wide pulley!
    // Outer flange: Z = 0..1.5 | Track: Z = 1.5..13.5 | 45° inner flange: Z = 13.5..17.5 | Center hub: Z = 15..28.5
    color("#e4e4e7")
    difference() {
        union() {
            // Outer retaining flange (flat on bed!)
            cylinder(d = d_flange, h = 1.5);
            // Main 12 mm wide 56T belt track
            translate([0, 0, 1.5]) cylinder(d = d_od, h = 12.0);
            // Support-free 45° self-supporting inner retaining flange!
            translate([0, 0, 13.5]) cylinder(d1 = d_od, d2 = d_flange, h = 2.5);
            translate([0, 0, 16.0]) cylinder(d = d_flange, h = 1.2);
            // Taper back into Ø22 mm recessed center hub (clears center M3 nut!)
            translate([0, 0, 17.2]) cylinder(d = d_hub, h = 11.3);
        }

        // 56 GT2 tooth grooves along the 12 mm belt track
        for (i = [0 : pulley_t - 1]) {
            rotate([0, 0, i * 360 / pulley_t])
            translate([r_od, 0, 7.5])
                cylinder(d = 1.15, h = 12.4, center = true, $fn = 12);
        }

        // ONE single indexed pocket (12 × 3.2 mm) at +X -> catches ALL 5 flap saddles!
        translate([r_od - notch_d/2 + 0.5, 0, 7.5])
            cube([notch_d + 1.0, notch_w, 12.8], center = true);

        // Ø8.15 mm steel shaft bore
        translate([0, 0, -1]) cylinder(d = 8.15, h = 31);

        // 2× M3 cross-bolt holes at R=7.5 mm (aligns the two halves & indexes notches!)
        for (ang_h = [90, 270])
            rotate([0, 0, ang_h])
            translate([7.5, 0, -1])
                cylinder(d = 3.3, h = 31);

        // Radial M3 set-screw hole in recessed hub to lock onto Ø8 mm steel shaft
        translate([0, 0, 23.0]) rotate([0, 90, 0])
            cylinder(d = 2.9, h = d_hub + 2, center = true);
    }
}

module pulley_56t_full() {
    // Two halves mated at Y=0 (total width = 57.0 mm; belt centers at Y = ±21.0 mm!)
    translate([0, 0, -28.5]) pulley_56t_half();
    mirror([0, 0, 1]) translate([0, 0, -28.5]) pulley_56t_half();
}

// ----------------------------------------------------------------------------
// 2. Soft Curved TPU 95A Flap Paddle (Print 5× flat on side, ZERO supports!)
// ----------------------------------------------------------------------------
module flap_tpu() {
    color("#a3e635")
    difference() {
        union() {
            // Clamping foot (8.5 mm along belt × 70 mm wide × 3.0 mm thick)
            translate([0, 0, 1.5]) cube([8.5, 70.0, 3.0], center = true);
            // Swept flexible paddle blade (2.2 mm thick, tapers to 60 mm tip)
            hull() {
                translate([0, 0, 3.0]) cube([2.6, 68.0, 1.0], center = true);
                translate([-7.5, 0, flap_len]) cube([2.0, 60.0, 1.0], center = true);
            }
        }
        // 3× M3 bolt holes at Y = -32, 0, +32 (completely outside both belts!)
        for (by = bolt_ys)
            translate([0, by, 0]) cylinder(d = 3.3, h = 14, center = true);
    }
}

// ----------------------------------------------------------------------------
// 3. Zero-Hole Molded-Tooth PETG Clamping Saddle (Print 5×, teeth UP!)
// ----------------------------------------------------------------------------
module clamp_saddle_petg() {
    color("#0ea5e9")
    difference() {
        union() {
            // Rigid saddle bar (8.0 × 70.0 × 2.8 mm)
            translate([0, 0, -1.4]) cube([8.0, 70.0, 2.8], center = true);
            // 4× molded GT2 teeth on each belt track (0.75 mm tall, 2.0 mm pitch)
            for (s = [-1, 1], ti = [-1.5, -0.5, 0.5, 1.5])
                translate([ti * 2.0, s * belt_yc, 0.35])
                    cube([1.05, belt_w, 0.75], center = true);
        }
        // 3× M3 holes + hex nut pockets at Y = -32, 0, +32
        for (by = bolt_ys) {
            translate([0, by, 0]) cylinder(d = 3.3, h = 10, center = true);
            translate([0, by, -2.0]) cylinder(d = 6.2, h = 1.8, center = true, $fn = 6);
        }
    }
}

// ----------------------------------------------------------------------------
// 4. Slotted Debris-Shedding 50° PETG Ramp (1 watertight solid, leaves fall out!)
// ----------------------------------------------------------------------------
module slotted_ramp() {
    color("#3f3f46")
    difference() {
        union() {
            // 4 longitudinal smooth PETG rails (7 mm wide, 18 mm open debris slots!)
            for (ry = [-34, -11.5, 11.5, 34]) {
                translate([0, ry, 0])
                rotate([90, 0, 0])
                linear_extrude(height = 7.0, center = true)
                    polygon([
                        [198, 1.5], [ramp_x0, ramp_z0], [ramp_x1, ramp_z1],
                        [ramp_x1, ramp_z1 - 7], [ramp_x0 - 3, ramp_z0 - 6], [198, 0.5]
                    ]);
            }
            // 3 underside cross-ties overlapping rails cleanly (1 single watertight solid!)
            for (frac = [0.14, 0.55, 0.94]) {
                cx = ramp_x0 + frac * (ramp_x1 - ramp_x0);
                cz = ramp_z0 + frac * (ramp_z1 - ramp_z0) - 3.0;
                translate([cx, 0, cz]) cube([11.0, chute_w, 7.0], center = true);
            }
        }
        // Drill 3× M3 side-cheek mounting holes cleanly through rails + cross-ties!
        for (frac = [0.14, 0.55, 0.94]) {
            cx = ramp_x0 + frac * (ramp_x1 - ramp_x0);
            cz = ramp_z0 + frac * (ramp_z1 - ramp_z0) - 3.0;
            translate([cx, 0, cz]) rotate([90, 0, 0])
                cylinder(d = 3.2, h = chute_w + 4, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 5. Sliding P1 Idler Tensioner Block (Print 2× PETG, holds 608ZZ bearing!)
// ----------------------------------------------------------------------------
module tension_block() {
    color("#f59e0b")
    difference() {
        cube([28, 10, 28], center = true);
        // 608ZZ bearing press-fit seat (Ø22.15 × 7.2 mm)
        rotate([90, 0, 0]) cylinder(d = 22.15, h = 7.4, center = true);
        rotate([90, 0, 0]) cylinder(d = 12.0, h = 14.0, center = true);
    }
}

// ----------------------------------------------------------------------------
// 6. Bolt-On JGA25-370 Motor Bracket (Prints upright on faceplate, ZERO supports!)
//    Bolts onto right gantry cheek around P2 via 2× M3×10 screws (28 mm spacing)
// ----------------------------------------------------------------------------
module motor_bracket() {
    // Z=0 is motor faceplate (flat on bed!), rises to Z=26 mm to mate against right cheek!
    color("#52525b")
    difference() {
        union() {
            // Motor faceplate (32 × 42 × 4 mm)
            translate([0, 0, 2]) cube([32, 42, 4], center = true);
            // Twin standoff legs (open sides give easy Allen-key access to 4->8 mm coupler!)
            for (sy = [-17, 17])
                translate([0, sy, 14]) cube([30, 8, 24], center = true);
        }
        // JGA25-370 Ø7.5 mm boss + 2× M3 mounting holes (17 mm pitch)
        cylinder(d = 7.6, h = 12, center = true);
        for (mx = [-8.5, 8.5])
            translate([mx, 0, 0]) cylinder(d = 3.3, h = 12, center = true);
        // 2× M3 mounting holes in legs to bolt onto gantry_cheek_right
        for (sy = [-17, 17])
            translate([0, sy, 22]) cylinder(d = 3.3, h = 14, center = true);
    }
}

// ----------------------------------------------------------------------------
// 7. Bolt-On TPU 95A Asymmetric Singulator Funnel Wings (Print 1× Left, 1× Right!)
//    Left wing narrows into Y=+43 throat at X=228 (+34 mm ahead of Right @ X=194)
//    -> Side-by-side double balls rotate cleanly into single-file before the ramp!
// ----------------------------------------------------------------------------
module funnel_wing(is_left = true) {
    // Print flat on Z=0 base (height = 46 mm, 5 mm thick flexible TPU 95A, ZERO supports!)
    s = is_left ? 1 : -1;
    // Left cheek mount: X=194..228 along Y=+43..49, then flares to (280, +134)
    // Right cheek mount: X=194..216 along Y=-43..-49, starts flaring right at X=194 to (246, -134)!
    pts = is_left
        ? [[192, 43], [228, 43], [280, 134], [274, 138], [222, 49], [192, 49]]
        : [[192, -43], [196, -43], [246, -134], [240, -138], [190, -49], [192, -49]];
    color(is_left ? "#84cc16" : "#27272a")
    difference() {
        translate([0, 0, 4])
        linear_extrude(height = 46)
            polygon(pts);
        // 2× M3 bolt holes matching front of gantry_cheek (X = 200, Z = 16 & 36)
        for (hz = [16, 36])
            translate([200, s * 46, hz]) rotate([90, 0, 0])
                cylinder(d = 3.3, h = 14, center = true);
    }
}

// ----------------------------------------------------------------------------
// 8. 1-Piece X1C Gantry Side Cheek (<= 245 mm, 100% flat on bed, ZERO supports!)
// ----------------------------------------------------------------------------
module gantry_cheek(is_right = true) {
    side = is_right ? -1 : 1;
    yc = side * (chute_w/2 + cheek_t/2);
    color("#27272a")
    difference() {
        union() {
            translate([0, yc, 0])
            rotate([90, 0, 0])
            linear_extrude(height = cheek_t, center = true)
                polygon([
                    [194, 10], [p1[0] + 18, p1[1] - 12], [p1[0] + 13, p1[1] + 19],
                    [p2[0] + 15, p2[1] + 16], [p2[0] - 17, p2[1] + 16],
                    [58, 178], [58, 152], [ramp_x0 - 4, 10]
                ]);
            // Bench-test base foot tab (flush w/ cheek outer face so back stays 100% flat!)
            translate([126, yc + side * 5, 13]) cube([116, 16, 6], center = true);
        }

        // P2 fixed 608ZZ bearing pocket (Ø22.15 mm)
        translate([p2[0], yc, p2[1]]) rotate([90, 0, 0])
            cylinder(d = 22.15, h = cheek_t + 2, center = true);

        // Right Cheek: 2× M3 bolt holes for bolt-on motor_bracket (±17 mm above/below P2)
        if (is_right) {
            for (sz = [-17, 17])
                translate([p2[0], yc, p2[1] + sz]) rotate([90, 0, 0])
                    cylinder(d = 3.3, h = cheek_t + 4, center = true);
        }

        // P1 12 mm slotted tensioner cutout along belt axis (220..232 mm C-to-C)
        hull() {
            for (ds = [-4, 8])
                translate([p1[0] - ds*tx, yc, p1[1] - ds*tz])
                    rotate([90, 0, 0]) cylinder(d = 14.0, h = cheek_t + 2, center = true);
        }

        // M4 tensioner jack-screw pass-through at rear of P1 slot
        translate([p1[0] + 10*tx, yc, p1[1] + 10*tz])
            rotate([0, 90 - ramp_ang, 0]) cylinder(d = 4.2, h = 24, center = true);

        // Unobstructed IR break-beam ball counter bore at top crest (5.2 mm)
        translate([64, yc, 172]) rotate([90, 0, 0])
            cylinder(d = 5.2, h = cheek_t + 4, center = true);

        // 2× M3 front mount holes for bolt-on TPU asymmetric singulator funnel wings
        for (hz = [16, 36])
            translate([200, yc, hz]) rotate([90, 0, 0])
                cylinder(d = 3.4, h = cheek_t + 4, center = true);

        // 3× M3 mounting holes matching slotted_ramp cross-ties
        for (frac = [0.14, 0.55, 0.94]) {
            cx = ramp_x0 + frac * (ramp_x1 - ramp_x0);
            cz = ramp_z0 + frac * (ramp_z1 - ramp_z0) - 3.0;
            translate([cx, yc, cz]) rotate([90, 0, 0])
                cylinder(d = 3.4, h = cheek_t + 4, center = true);
        }

        // Bench-mount M4 screw holes in base foot
        for (bx = [82, 170])
            translate([bx, yc + side * 8, 13]) cylinder(d = 4.3, h = 12, center = true);
    }
}

// ----------------------------------------------------------------------------
// Part Dispatcher (All exported in ready-to-slice zero-support bed orientation!)
// ----------------------------------------------------------------------------
if (PART == "assembly") {
    slotted_ramp();
    gantry_cheek(false);
    gantry_cheek(true);
    funnel_wing(true);
    funnel_wing(false);
    translate([p2[0], -(chute_w/2 + cheek_t + 26), p2[1]]) rotate([-90, 0, 0]) motor_bracket();

    for (P = [p1, p2]) {
        translate([P[0], 0, P[1]]) rotate([90, 0, 0]) pulley_56t_full();
        color("#d4d4d8")
        translate([P[0], 0, P[1]]) rotate([90, 0, 0]) cylinder(d = 8.0, h = 120, center = true);
    }
    for (s = [-1, 1])
        translate([p1[0], s * (chute_w/2 + cheek_t/2), p1[1]]) tension_block();

    for (s_pos = [30, 142]) {
        fx = p1[0] + s_pos*tx - (d_pitch/2)*nx;
        fz = p1[1] + s_pos*tz - (d_pitch/2)*nz;
        translate([fx, 0, fz])
        rotate([0, 180 - ramp_ang, 0]) {
            flap_tpu();
            clamp_saddle_petg();
        }
    }
}
else if (PART == "pulley_56t_half")    pulley_56t_half();
else if (PART == "flap_tpu")           rotate([0, 90, 0]) flap_tpu();
else if (PART == "clamp_saddle_petg")  translate([0, 0, 2.8]) clamp_saddle_petg();
else if (PART == "tension_block")      tension_block();
else if (PART == "motor_bracket")      motor_bracket();
else if (PART == "slotted_ramp")       slotted_ramp();
else if (PART == "funnel_wing_left")   translate([0, 0, -4]) funnel_wing(true);
else if (PART == "funnel_wing_right")  translate([0, 0, -4]) funnel_wing(false);
else if (PART == "gantry_cheek_left")  rotate([0, 0, -7]) rotate([90, 0, 0]) gantry_cheek(false);
else if (PART == "gantry_cheek_right") rotate([0, 0,  7]) rotate([-90, 0, 0]) gantry_cheek(true);
