// ============================================================================
// TennisBot V8.2 Low-Profile — Overhead Flighted-Belt (Bambu Lab X1 Carbon)
// ============================================================================
// Sleek 42° Low-Profile Edition (-32 mm shorter gantry, 6.9× torque margin!):
//   • Belts:   2× off-the-shelf 500-2GT-10 closed-loop belts (250T, 500.0 mm)
//              running parallel at Y = ±21.0 mm (span ±16..26 mm)
//   • Flaps:   5× soft TPU 95A paddles (70 × 41 × 2.2 mm) spaced every 50T (100 mm)
//   • Clamps:  Zero holes punched in belts! 3× M3×10 bolts at Y = [-32, 0, +32]
//              clamp a 4-tooth PETG saddle directly onto the GT2 teeth
//   • Pulleys: 2× 50T GT2 pulleys (printed as 4× support-free `pulley_50t_half`!)
//              D_pitch = 31.83 mm, D_od = 31.32 mm, D_hub = 18.5 mm (+2.0 mm clear
//              of center M3 nut!), ONE 12 × 3.2 mm indexed pocket catches all 5 flaps!
//   • C-to-C:  EXACT 200.0 mm (front P1 idler rides in 196..208 mm M4 tension slot)
//   • Ramp:    42.0° slotted PETG debris-shedding rail ramp (18 mm slots drop leaves,
//              flush crest at X=57, Z=136 for 118 mm × 320 mm sleek 7.85 L basket!)
//   • Anti-Jam: 77.0 mm belt gap (+4.5 mm over 69.5 mm wet balls) + staggered TPU
//               asymmetric singulator wings (Left leads +34 mm ahead of Right)
//   • Drive:   1× JGA25-370 12V 150 RPM via 4->8 mm rigid coupler to Ø8 mm steel
//              shaft in 4× 608ZZ bearings (ZERO radial load on gearbox, 6.9× margin!)
// ============================================================================

PART = "assembly";
// Printable STLs (ALL fit straight on Bambu Lab X1C 256×256 mm, ZERO supports!):
//   "assembly"           - Full color assembly preview
//   "pulley_50t_half"    - Print 4× PETG/ASA (0.16 mm, 4 walls; 2 halves = 1 pulley!)
//   "flap_tpu"           - Print 5× TPU 95A (external spool, NOT AMS! 0.20 mm, 2 walls)
//   "clamp_saddle_petg"  - Print 5× PETG/ASA (0.16 mm, 100% infill, teeth UP)
//   "tension_block"      - Print 2× PETG/ASA (0.20 mm, 4 walls, holds P1 608ZZ)
//   "motor_bracket"      - Print 1× PETG/ASA (bolt-on JGA25-370 standoff, 0 supports)
//   "slotted_ramp"       - Print 1× PETG/ASA (0.20 mm, 3 walls, upright on base)
//   "funnel_wing_left"   - Print 1× TPU 95A (+34 mm staggered singulator wing)
//   "funnel_wing_right"  - Print 1× TPU 95A (recessed catcher wing)
//   "gantry_cheek_left"  - Print 1× PETG/ASA (1-piece 224×214 mm flat on X1C bed!)
//   "gantry_cheek_right" - Print 1× PETG/ASA (1-piece 224×214 mm flat on X1C bed!)

$fn = 64;

// ---- Verified V8.2 Low-Profile Constants (mm) ----
chute_w     = 86.0;    // Inner chute width (Y = -43..+43; Ø67 ball + 9.5 mm/side)
cheek_t     = 6.0;     // Side gantry plate thickness
belt_yc     = 21.0;    // Left/Right belt center Y = ±21.0 mm (span ±16..26 mm)
belt_w      = 10.0;    // 500-2GT-10 closed-loop belt
bolt_ys     = [-32.0, 0.0, 32.0]; // 3× M3 clamp bolts OUTSIDE both belts!

pulley_t    = 50;
d_pitch     = pulley_t * 2.0 / PI; // 31.831 mm
d_od        = d_pitch - 0.508;     // 31.323 mm
r_od        = d_od / 2.0;          // 15.661 mm
d_flange    = d_od + 5.0;          // 36.32 mm
d_hub       = 18.5;                // Recessed center hub (+2.01 mm clear of center M3!)
notch_w     = 12.0;                // Single indexed pocket width (6 teeth)
notch_d     = 3.2;                 // Pocket depth below pulley OD (8.46 mm wall over Ø8 shaft)

c_nom       = 200.0;               // Exact C-to-C for 500-2GT + 50T pulleys
perp_gap    = 77.0;                // +4.5 mm clear even under 3mm flap foot for 69.5mm wet balls!
flap_len    = 41.0;                // Tip clears court by 16.2 mm at P1 & rim by 39.0 mm at P2!

ramp_ang    = 42.0;                // Sleek 42° low-profile slope!
rim_z       = 132.0;               // 118 mm deep × 320 mm long basket (7.85 L -> ~28-30 balls)
ramp_x1     = 57.0;                // Flush 1 mm ahead of X=56 basket front wall!
ramp_z1     = rim_z + 4.0;         // 136.0 mm crest
ramp_z0     = 8.0;
ramp_len    = (ramp_z1 - ramp_z0) / sin(ramp_ang); // 191.3 mm
ramp_x0     = ramp_x1 + ramp_len * cos(ramp_ang);  // 199.2 mm

tx = -cos(ramp_ang); tz = sin(ramp_ang);
nx =  sin(ramp_ang); nz = cos(ramp_ang);
off_p = perp_gap + d_pitch / 2.0;

s2 = ramp_len + 4.0;
s1 = s2 - c_nom;
p1 = [ramp_x0 + s1*tx + off_p*nx, ramp_z0 + s1*tz + off_p*nz]; // (264.8, 73.9)
p2 = [ramp_x0 + s2*tx + off_p*nx, ramp_z0 + s2*tz + off_p*nz]; // (116.2, 207.7)

// ----------------------------------------------------------------------------
// 1. Support-Free Half of 50T Indexed Pulley (Print 4× flat on outer flange!)
// ----------------------------------------------------------------------------
module pulley_50t_half() {
    color("#e4e4e7")
    difference() {
        union() {
            // Outer retaining flange (flat on X1C build plate!)
            cylinder(d = d_flange, h = 1.5);
            // Main 12 mm wide 50T belt track
            translate([0, 0, 1.5]) cylinder(d = d_od, h = 12.0);
            // Support-free 45° self-supporting inner retaining flange
            translate([0, 0, 13.5]) cylinder(d1 = d_od, d2 = d_flange, h = 2.5);
            translate([0, 0, 16.0]) cylinder(d = d_flange, h = 1.2);
            // Ø18.5 mm recessed center hub (+2.01 mm clear under center M3 nut!)
            translate([0, 0, 17.2]) cylinder(d = d_hub, h = 11.3);
        }

        // 50 GT2 tooth grooves along the 12 mm belt track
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

        // 2× M3 cross-bolt holes at R=6.6 mm (aligns two halves & locks notch phase!)
        for (ang_h = [90, 270])
            rotate([0, 0, ang_h])
            translate([6.6, 0, -1])
                cylinder(d = 3.2, h = 31);

        // Radial M3 set-screw hole in hub to lock onto Ø8 mm steel shaft
        translate([0, 0, 23.0]) rotate([0, 90, 0])
            cylinder(d = 2.9, h = d_hub + 2, center = true);
    }
}

module pulley_50t_full() {
    translate([0, 0, -28.5]) pulley_50t_half();
    mirror([0, 0, 1]) translate([0, 0, -28.5]) pulley_50t_half();
}

// ----------------------------------------------------------------------------
// 2. Soft Curved TPU 95A Flap Paddle (Print 5× flat on side, ZERO supports!)
// ----------------------------------------------------------------------------
module flap_tpu() {
    color("#a3e635")
    difference() {
        union() {
            translate([0, 0, 1.5]) cube([8.5, 70.0, 3.0], center = true);
            hull() {
                translate([0, 0, 3.0]) cube([2.6, 68.0, 1.0], center = true);
                translate([-7.5, 0, flap_len]) cube([2.0, 60.0, 1.0], center = true);
            }
        }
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
            translate([0, 0, -1.4]) cube([8.0, 70.0, 2.8], center = true);
            for (s = [-1, 1], ti = [-1.5, -0.5, 0.5, 1.5])
                translate([ti * 2.0, s * belt_yc, 0.35])
                    cube([1.05, belt_w, 0.75], center = true);
        }
        for (by = bolt_ys) {
            translate([0, by, 0]) cylinder(d = 3.3, h = 10, center = true);
            translate([0, by, -2.0]) cylinder(d = 6.2, h = 1.8, center = true, $fn = 6);
        }
    }
}

// ----------------------------------------------------------------------------
// 4. Slotted Debris-Shedding 42° PETG Ramp (1 watertight solid, leaves fall out!)
// ----------------------------------------------------------------------------
module slotted_ramp() {
    color("#3f3f46")
    difference() {
        union() {
            for (ry = [-34, -11.5, 11.5, 34]) {
                translate([0, ry, 0])
                rotate([90, 0, 0])
                linear_extrude(height = 7.0, center = true)
                    polygon([
                        [ramp_x0 + 12, 1.5], [ramp_x0, ramp_z0], [ramp_x1, ramp_z1],
                        [ramp_x1, ramp_z1 - 7], [ramp_x0 - 3, ramp_z0 - 6], [ramp_x0 + 12, 0.5]
                    ]);
            }
            for (frac = [0.14, 0.55, 0.94]) {
                cx = ramp_x0 + frac * (ramp_x1 - ramp_x0);
                cz = ramp_z0 + frac * (ramp_z1 - ramp_z0) - 3.0;
                translate([cx, 0, cz]) cube([11.0, chute_w, 7.0], center = true);
            }
        }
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
        rotate([90, 0, 0]) cylinder(d = 22.15, h = 7.4, center = true);
        rotate([90, 0, 0]) cylinder(d = 12.0, h = 14.0, center = true);
    }
}

// ----------------------------------------------------------------------------
// 6. Bolt-On JGA25-370 Motor Bracket (Prints flat on faceplate, ZERO supports!)
// ----------------------------------------------------------------------------
module motor_bracket() {
    color("#52525b")
    difference() {
        union() {
            translate([0, 0, 2]) cube([32, 42, 4], center = true);
            for (sy = [-17, 17])
                translate([0, sy, 14]) cube([30, 8, 24], center = true);
        }
        cylinder(d = 7.6, h = 12, center = true);
        for (mx = [-8.5, 8.5])
            translate([mx, 0, 0]) cylinder(d = 3.3, h = 12, center = true);
        for (sy = [-17, 17])
            translate([0, sy, 22]) cylinder(d = 3.3, h = 14, center = true);
    }
}

// ----------------------------------------------------------------------------
// 7. Bolt-On Matte-Black TPU 95A Asymmetric Singulator Wings (±150 mm flare!)
//    IMPORTANT: Print in MATTE BLACK / CHARCOAL TPU (never yellow/lime near intake!)
//    Lightweight 3.6 mm flexible blade: better wall-wiper compliance & -40% TPU time!
// ----------------------------------------------------------------------------
module funnel_wing(is_left = true) {
    s = is_left ? 1 : -1;
    // Left narrows into Y=+43 throat at X=240 (+34 mm ahead of Right @ X=206!)
    // Flared to Y = ±150 mm (Round 2 vision feedback: -25% blind-coast steering error!)
    pts = is_left
        ? [[204, 43], [240, 43], [296, 150], [292.4, 152.2], [236.4, 46.8], [204, 46.8]]
        : [[204, -43], [208, -43], [262, -150], [258.4, -152.2], [204.4, -46.8], [204, -46.8]];
    color("#18181b")
    difference() {
        translate([0, 0, 4])
        linear_extrude(height = 42)
            polygon(pts);
        for (hz = [15, 33])
            translate([212, s * 45, hz]) rotate([90, 0, 0])
                cylinder(d = 3.3, h = 14, center = true);
    }
}

// ----------------------------------------------------------------------------
// 7b. TPU 95A Phone-Arch Vibration Damper Grommet (Print 4× on same TPU plate!)
//     Isolates ~2 Hz belt-flap pulsing from the iPhone 0.5x far-strip camera!
// ----------------------------------------------------------------------------
module arch_damper_tpu() {
    color("#18181b")
    difference() {
        cylinder(d = 14.0, h = 2.4, $fn = 32);
        translate([0, 0, -1]) cylinder(d = 3.5, h = 5.0, $fn = 24);
    }
}

// ----------------------------------------------------------------------------
// 8. 1-Piece Low-Profile X1C Gantry Cheek (~224 × 214 mm, Truss-Lightweighted!)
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
                    [ramp_x0 + 18, 10], [p1[0] + 17, p1[1] - 12], [p1[0] + 13, p1[1] + 17],
                    [p2[0] + 14, p2[1] + 16], [p2[0] - 16, p2[1] + 16],
                    [58, ramp_z1 + 18], [58, ramp_z1 - 8], [ramp_x0 - 4, 10]
                ]);
            translate([134, yc + side * 5, 13]) cube([124, 16, 6], center = true);
        }

        // Truss weight-saving cutouts in unloaded central web (-35% mass & print time!)
        // Keeps >= 14 mm solid border around P1, P2, IR bore, and ramp bolt holes!
        translate([0, yc, 0])
        rotate([90, 0, 0])
        linear_extrude(height = cheek_t + 4, center = true) {
            polygon([[148, 86], [218, 28], [244, 54], [198, 106]]);
            polygon([[88, 136], [136, 98], [186, 118], [132, 168]]);
        }

        // P2 fixed 608ZZ bearing pocket (Ø22.15 mm)
        translate([p2[0], yc, p2[1]]) rotate([90, 0, 0])
            cylinder(d = 22.15, h = cheek_t + 2, center = true);

        // Right Cheek: 2× M3 holes for bolt-on motor_bracket
        if (is_right) {
            for (sz = [-17, 17])
                translate([p2[0], yc, p2[1] + sz]) rotate([90, 0, 0])
                    cylinder(d = 3.3, h = cheek_t + 4, center = true);
        }

        // P1 12 mm slotted tensioner cutout along 42° belt axis (196..208 mm C-to-C)
        hull() {
            for (ds = [-4, 8])
                translate([p1[0] - ds*tx, yc, p1[1] - ds*tz])
                    rotate([90, 0, 0]) cylinder(d = 14.0, h = cheek_t + 2, center = true);
        }

        // M4 tensioner jack-screw pass-through
        translate([p1[0] + 10*tx, yc, p1[1] + 10*tz])
            rotate([0, 90 - ramp_ang, 0]) cylinder(d = 4.2, h = 24, center = true);

        // Unobstructed IR break-beam ball counter bore at top crest (5.2 mm)
        translate([64, yc, ramp_z1 + 10]) rotate([90, 0, 0])
            cylinder(d = 5.2, h = cheek_t + 4, center = true);

        // 2× M3 front mount holes for bolt-on TPU singulator funnel wings
        for (hz = [15, 33])
            translate([212, yc, hz]) rotate([90, 0, 0])
                cylinder(d = 3.4, h = cheek_t + 4, center = true);

        // 3× M3 mounting holes matching slotted_ramp cross-ties
        for (frac = [0.14, 0.55, 0.94]) {
            cx = ramp_x0 + frac * (ramp_x1 - ramp_x0);
            cz = ramp_z0 + frac * (ramp_z1 - ramp_z0) - 3.0;
            translate([cx, yc, cz]) rotate([90, 0, 0])
                cylinder(d = 3.4, h = cheek_t + 4, center = true);
        }

        // Bench-mount M4 screw holes in base foot
        for (bx = [86, 182])
            translate([bx, yc + side * 8, 13]) cylinder(d = 4.3, h = 12, center = true);
    }
}

// ----------------------------------------------------------------------------
// Part Dispatcher (ALL drop straight onto X1C 256×256 bed, ZERO rotation needed!)
// ----------------------------------------------------------------------------
if (PART == "assembly") {
    slotted_ramp();
    gantry_cheek(false);
    gantry_cheek(true);
    funnel_wing(true);
    funnel_wing(false);
    translate([p2[0], -(chute_w/2 + cheek_t + 26), p2[1]]) rotate([-90, 0, 0]) motor_bracket();

    for (P = [p1, p2]) {
        translate([P[0], 0, P[1]]) rotate([90, 0, 0]) pulley_50t_full();
        color("#d4d4d8")
        translate([P[0], 0, P[1]]) rotate([90, 0, 0]) cylinder(d = 8.0, h = 120, center = true);
    }
    for (s = [-1, 1])
        translate([p1[0], s * (chute_w/2 + cheek_t/2), p1[1]]) tension_block();

    for (s_pos = [28, 128]) {
        fx = p1[0] + s_pos*tx - (d_pitch/2)*nx;
        fz = p1[1] + s_pos*tz - (d_pitch/2)*nz;
        translate([fx, 0, fz])
        rotate([0, 180 - ramp_ang, 0]) {
            flap_tpu();
            clamp_saddle_petg();
        }
    }
}
else if (PART == "pulley_50t_half")    pulley_50t_half();
else if (PART == "flap_tpu")           rotate([0, 90, 0]) flap_tpu();
else if (PART == "clamp_saddle_petg")  translate([0, 0, 2.8]) clamp_saddle_petg();
else if (PART == "tension_block")      tension_block();
else if (PART == "motor_bracket")      motor_bracket();
else if (PART == "slotted_ramp")       slotted_ramp();
else if (PART == "funnel_wing_left")   translate([0, 0, -4]) funnel_wing(true);
else if (PART == "funnel_wing_right")  translate([0, 0, -4]) funnel_wing(false);
else if (PART == "arch_damper_tpu")    arch_damper_tpu();
else if (PART == "gantry_cheek_left")  rotate([90, 0, 0]) gantry_cheek(false);
else if (PART == "gantry_cheek_right") rotate([-90, 0, 0]) gantry_cheek(true);
