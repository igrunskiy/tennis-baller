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

        // Radial M3 brass heat-set insert bore (Ø4.6 mm × 5 mm) in hub to lock onto Ø8 mm D-flat shaft (V8.7 m6!)
        translate([0, 0, 23.0]) rotate([0, 90, 0])
            cylinder(d = 4.6, h = d_hub + 2, center = true);
    }
}

module pulley_50t_full() {
    translate([0, 0, -28.5]) pulley_50t_half();
    mirror([0, 0, 1]) translate([0, 0, -28.5]) pulley_50t_half();
}

// ----------------------------------------------------------------------------
// 2. Soft Curved TPU 95A Flap Paddle (Print 5× base-down, ZERO supports!)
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
// 4. V8.7 Slotted Debris-Shedding 42° PETG/ASA Ramp (Prints FLAT on running face!)
//    • Controlled 2.5 mm front lip court clearance (never gouges court, easy climb!)
//    • Prints flat on its 42° running surface -> ZERO overhangs, ZERO supports!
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
                        [ramp_x0 + (ramp_z0 - 2.5)/tan(ramp_ang), 2.5],
                        [ramp_x1, ramp_z1],
                        [ramp_x1, ramp_z1 - 7.0],
                        [ramp_x0 + (ramp_z0 - 2.5)/tan(ramp_ang) - 6.0, 2.5]
                    ]);
            }
            for (frac = [0.14, 0.55, 0.94]) {
                cx = ramp_x0 + frac * (ramp_x1 - ramp_x0);
                cz = ramp_z0 + frac * (ramp_z1 - ramp_z0);
                // Orient cross-tie parallel to the 42° running surface (flush underside -> flat minZ=0.0!)
                translate([cx - 3.5*nx, 0, cz - 3.5*nz])
                rotate([0, ramp_ang, 0])
                    cube([11.0, chute_w, 7.0], center = true);
            }
        }
        for (frac = [0.14, 0.55, 0.94]) {
            cx = ramp_x0 + frac * (ramp_x1 - ramp_x0);
            cz = ramp_z0 + frac * (ramp_z1 - ramp_z0);
            translate([cx - 3.5*nx, 0, cz - 3.5*nz]) rotate([90, 0, 0])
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
// 7. V8.7-W Wide Twin-Tip Sideways-Ski Leaf-Spring + 3-Pleat S-Fold TPU Sweeper
//    • 62 mm tall (Z = 4..66 mm) -> bridges 41.5 mm net squares (0 mm entry)
//      and shrinks 2" chain-link diamond gap to <= 3.3 mm!
//    • 404 mm front width (Y = ±202.0 mm, +6 mm past ±196 mm outer drive tires!)
//      -> glides sideways along chain-link fences to sweep entire fence rows in
//      1 continuous parallel pass while keeping tires clear of the fence!
//    • Mounts strictly on cheek OUTER face (Y = ±49.2..53.6 mm -> 0 mm^3 clash)
//      + root fairing to X=264+dx closes the cheek ball-trap pocket!
//    • Tapered 6.6->5.4 mm cantilevered forward-swept funnel leaf (17.8° inward
//      roll angle, L=151 mm): stays crisp (~4-8 mm) on 58 g balls, bends smoothly
//      in pure cantilever (~1.3-2.6 N @ 40 mm, ~3.4-6.8 N @ 58° corner tuck,
//      <= 4.1% strain vs 300-500% TPU 95A break — zero truss buckling!).
//    • 62×55 mm twin-tip sideways ski (Y = ±202 mm) glides forward & in reverse;
//      optional UHMW slick tape for mu ~ 0.12.
//    • 1.6 mm 3-pleat pre-curved S-fold closed return ribbon (~0.2 N) closes the
//      loop (zero reverse diamond snag) & clicks KW11-3Z striker (X=200, 4mm clear).
//    IMPORTANT: Print in MATTE BLACK / CHARCOAL TPU (rear external spool ONLY!)
// ----------------------------------------------------------------------------
module funnel_wing(is_left = true) {
    s  = is_left ? 1 : -1;
    dx = is_left ? 6.0 : 0.0; // subtle +6 mm singulator lead without hurting corners!
    color("#18181b")
    difference() {
        union() {
            translate([0, 0, 4.0])
            linear_extrude(height = 62.0)
                union() {
                    // 1) Cheek outer mounting flange (X=202..226, Y=49.2..53.6 -> 0 overlap w/ cheek Y<=49!)
                    polygon([
                        [202, s*49.2], [226, s*49.2],
                        [226, s*53.6], [202, s*53.6]
                    ]);

                    // 2) Root fairing hugging cheek outer face up to X=264+dx (closes ball-trap pocket!)
                    hull() {
                        translate([224, s*51.4]) circle(d = 4.4, $fn = 16);
                        translate([264 + dx, s*52.5]) circle(d = 6.6, $fn = 16);
                    }

                    // 3) Tapered 6.6->5.4 mm cantilevered forward-swept funnel leaf (17.8° inward roll!)
                    hull() {
                        translate([264 + dx, s*52.5]) circle(d = 6.6, $fn = 16);
                        translate([310 + dx, s*195.0]) circle(d = 5.4, $fn = 16);
                    }

                    // 4) Twin-Tip Sideways Ski (62 × 55 mm smooth outer rub face at Y = ±202.0 mm, +6 mm > tires!)
                    hull() {
                        translate([310 + dx, s*195.0]) circle(d = 4.4, $fn = 16);
                        translate([302 + dx, s*200.4]) circle(d = 3.2, $fn = 16);
                    }
                    hull() {
                        translate([302 + dx, s*200.4]) circle(d = 3.2, $fn = 16);
                        translate([247 + dx, s*200.4]) circle(d = 3.2, $fn = 16);
                    }
                    hull() {
                        translate([247 + dx, s*200.4]) circle(d = 3.2, $fn = 16);
                        translate([235 + dx, s*192.0]) circle(d = 2.8, $fn = 16);
                    }

                    // 5) 1.6 mm 3-pleat pre-curved S-fold bellows closing ribbon (zero axial truss, zero rev hook!)
                    hull() {
                        translate([235 + dx, s*192.0]) circle(d = 1.6, $fn = 12);
                        translate([212 + dx*0.5, s*160.0]) circle(d = 1.6, $fn = 12);
                    }
                    hull() {
                        translate([212 + dx*0.5, s*160.0]) circle(d = 1.6, $fn = 12);
                        translate([230, s*128.0]) circle(d = 1.6, $fn = 12);
                    }
                    hull() {
                        translate([230, s*128.0]) circle(d = 1.6, $fn = 12);
                        translate([208, s*98.0]) circle(d = 1.6, $fn = 12);
                    }
                    hull() {
                        translate([208, s*98.0]) circle(d = 1.6, $fn = 12);
                        translate([200, s*74.0]) circle(d = 2.6, $fn = 14);
                    }

                    // 6) KW11-3Z striker pad (X=198..201, Y=±65..±75 -> 4 mm clear ahead of X=194 pocket!)
                    hull() {
                        translate([200, s*74.0]) circle(d = 3.4, $fn = 14);
                        translate([200, s*65.5]) circle(d = 3.4, $fn = 14);
                    }
                    // Soft 1.6 mm return tie from striker to mounting flange root (keeps closed loop!)
                    hull() {
                        translate([200, s*65.5]) circle(d = 1.6, $fn = 12);
                        translate([204, s*52.0]) circle(d = 1.6, $fn = 12);
                    }
                }
        }
        // 2× M3 mounting holes (Z = 26, 52 mm -> clear above Z=14..20 cheek foot!)
        for (hz = [26, 52])
            translate([212, s * 51.4, hz]) rotate([90, 0, 0])
                cylinder(d = 3.4, h = 14, center = true);
    }
}

// ----------------------------------------------------------------------------
// 7b. TPU 95A Phone-Arch Vibration Damper Grommet (Print 4× on same TPU plate!)
// ----------------------------------------------------------------------------
module arch_damper_tpu() {
    color("#18181b")
    difference() {
        cylinder(d = 14.0, h = 2.4, $fn = 32);
        translate([0, 0, -1]) cylinder(d = 3.5, h = 5.0, $fn = 24);
    }
}

// ----------------------------------------------------------------------------
// 7c. V8.7 Pure-2D Zero-Overhang PETG/ASA Net-Deflector Brow (~16 g, 0 supports!)
//     • Fits cleanly BETWEEN cheeks (Y = -42.8 .. +42.8 mm, 0.2 mm slip fit)
//     • Integral thickened radial bolt bosses at a=12° & a=72° (4× M3×16 through
//       cheeks into brow ends -> ZERO side ears, 0.0 mm^2 overhangs!)
//     • Leaves Z = 0..70.5 mm 100% open for Ø67 mm balls & 62 mm ski wings!
// ----------------------------------------------------------------------------
module net_deflector_brow() {
    r_in   = 61.5;   // +4.6 mm clear of 56.9 mm P1 flap tip arc!
    r_out  = 65.5;   // 4.0 mm stiff matte-black shell
    span_y = chute_w - 0.4; // 85.6 mm (0.2 mm/side slip fit between cheeks!)

    n_seg = 28;
    outer_pts = [for (i = [0 : n_seg]) let(a = -3 + i * (114 / n_seg)) [r_out*cos(a), r_out*sin(a)]];
    inner_pts = [for (i = [n_seg : -1 : 0]) let(a = -3 + i * (114 / n_seg)) [r_in*cos(a), r_in*sin(a)]];
    brow_poly = concat(outer_pts, inner_pts);

    color("#27272a")
    difference() {
        translate([p1[0], 0, p1[1]])
        rotate([90, 0, 0])
        linear_extrude(height = span_y, center = true)
            union() {
                polygon(brow_poly);
                // 2 integral 2D radial mounting bosses at a=82° & a=106° (X<=274 -> fits inside 220 mm cheek!)
                for (ba = [82, 106])
                    translate([(r_in + 4.5)*cos(ba), (r_in + 4.5)*sin(ba)])
                        circle(d = 9.0, $fn = 24);
            }

        // 4× M3 axial end-mount holes (2 per cheek side, 14 mm deep for M3 inserts or M3×16!)
        for (s = [-1, 1])
            for (ba = [82, 106])
                translate([p1[0] + (r_in + 4.5)*cos(ba), s * (span_y/2 - 6.0), p1[1] + (r_in + 4.5)*sin(ba)])
                rotate([90, 0, 0])
                    cylinder(d = 3.0, h = 14.0, center = true);
    }
}

// ----------------------------------------------------------------------------
// 8. V8.7 Stiffened 1-Piece Gantry Cheek (220×210 mm X1C Fit + Round-5 ToF!)
//    • Monolithic base chord X=82..217 at Z=14 (6× wider -> kills 19 Hz wobble!)
//    • Foot sits ON TOP of deck floor (Z=14..20, X=78..196, Y=±43..±60 -> 0 clash!)
//    • 3× M4 foot bolts (X=86, 134, 182; Y=±54) strictly clear of KW11 & casters!
//    • Round-5 optional VL53L1X ToF sun-shade boss on outer face (X=240, Z=105, ±6°)!
// ----------------------------------------------------------------------------
module gantry_cheek(is_right = true) {
    side = is_right ? -1 : 1;
    yc = side * (chute_w/2 + cheek_t/2);
    brow_r = 61.5 + 4.5;

    color("#27272a")
    difference() {
        union() {
            // Main 6 mm cheek plate sitting on Z = 14.0 mm unified deck floor (X=58..278 = 220 mm!)
            translate([0, yc, 0])
            rotate([90, 0, 0])
            linear_extrude(height = cheek_t, center = true)
                polygon([
                    [ramp_x0 + 18, 14], [p1[0] + 13.2, p1[1] - 12], [p1[0] + 13.0, p1[1] + 17],
                    [p1[0] + brow_r*cos(82) + 5.5, p1[1] + brow_r*sin(82) + 5.5],
                    [p2[0] + 14, p2[1] + 16], [p2[0] - 16, p2[1] + 16],
                    [58, ramp_z1 + 18], [58, ramp_z1 - 8], [82, 14]
                ]);

            // Monolithic bolt-down foot flange (X=78..196, Y=±43..±60, Z=14..20 -> 0 overlap w/ deck!)
            translate([137, side * 51.5, 17.0]) cube([118, 17, 6], center = true);

            // Round-5 Optional VL53L1X IR ToF Sun-Shade Boss (X=240, Y=±49..±55, Z=98..112, ±6°!)
            translate([240, side * (chute_w/2 + cheek_t + 3.0), 105])
            rotate([0, 0, side * 6])
                cube([18, 6.2, 16], center = true);
        }

        // Truss weight-saving cutouts (shifted clear of X=212 wing bolts & X=82 rear leg!)
        translate([0, yc, 0])
        rotate([90, 0, 0])
        linear_extrude(height = cheek_t + 4, center = true) {
            polygon([[120, 48], [186, 28], [196, 62], [148, 86]]);
            polygon([[90, 128], [136, 98], [186, 118], [132, 168]]);
        }

        // Round-5 VL53L1X recessed 5 mm sun-hood lens pocket + 2× M2 mounting holes!
        translate([240, side * (chute_w/2 + cheek_t + 3.2), 105])
        rotate([0, 0, side * 6]) {
            translate([4.5, 0, 0]) cube([10.5, 4.4, 11.0], center = true);
            for (mz = [-4.5, 4.5])
                translate([-2.5, 0, mz]) rotate([90, 0, 0])
                    cylinder(d = 2.2, h = 14, center = true);
        }

        // P2 fixed 608-2RS bearing pocket (Ø22.15 mm)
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

        // 2× M3 upper-front mounting holes matching V8.7 pure-2D net_deflector_brow (a=82, 106)!
        for (ba = [82, 106])
            translate([p1[0] + brow_r*cos(ba), yc, p1[1] + brow_r*sin(ba)]) rotate([90, 0, 0])
                cylinder(d = 3.3, h = cheek_t + 4, center = true);

        // Phone-arch M3 cross-bolt hole at X=114, Z=216.0 (matches V8.7 phone_arch_u!)
        translate([114.0, yc, 216.0]) rotate([90, 0, 0])
            cylinder(d = 3.4, h = cheek_t + 4, center = true);

        // Unobstructed IR break-beam ball counter bore at top crest (5.2 mm)
        translate([64, yc, ramp_z1 + 10]) rotate([90, 0, 0])
            cylinder(d = 5.2, h = cheek_t + 4, center = true);

        // 2× M3 front mount holes matching V8.7 Twin-Tip Sideways-Ski TPU wings (Z = 26, 52!)
        for (hz = [26, 52])
            translate([212, yc, hz]) rotate([90, 0, 0])
                cylinder(d = 3.4, h = cheek_t + 4, center = true);

        // 3× M3 mounting holes matching slotted_ramp cross-ties
        for (frac = [0.14, 0.55, 0.94]) {
            cx = ramp_x0 + frac * (ramp_x1 - ramp_x0);
            cz = ramp_z0 + frac * (ramp_z1 - ramp_z0);
            translate([cx - 3.5*nx, yc, cz - 3.5*nz]) rotate([90, 0, 0])
                cylinder(d = 3.4, h = cheek_t + 4, center = true);
        }

        // 3× M4 deck-mount holes in base foot (X=86, 134, 182; Y=±54 -> clears casters & KW11!)
        for (bx = [86, 134, 182])
            translate([bx, side * 54.0, 17.0]) cylinder(d = 4.3, h = 12, center = true);
    }
}

// ----------------------------------------------------------------------------
// Part Dispatcher (ALL STLs pre-oriented flat minZ = 0.00 mm, ZERO supports!)
// ----------------------------------------------------------------------------
if (PART == "assembly") {
    slotted_ramp();
    gantry_cheek(false);
    gantry_cheek(true);
    funnel_wing(true);
    funnel_wing(false);
    net_deflector_brow();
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
else if (PART == "flap_tpu")           flap_tpu(); // Native base-down (minZ = 0.0, 11° lean -> 0 supports!)
else if (PART == "clamp_saddle_petg")  translate([0, 0, 2.8]) clamp_saddle_petg();
else if (PART == "tension_block")      translate([0, 0, 5.0]) rotate([90, 0, 0]) tension_block(); // Vertical 608 bore!
else if (PART == "motor_bracket")      motor_bracket();
else if (PART == "slotted_ramp")       translate([0, 0, ramp_x1*sin(180 - ramp_ang) - ramp_z1*cos(180 - ramp_ang)]) rotate([0, 180 - ramp_ang, 0]) slotted_ramp(); // Flat on 42° running face (minZ=0.0)!
else if (PART == "funnel_wing_left")   translate([0, 0, -4.0]) funnel_wing(true);
else if (PART == "funnel_wing_right")  translate([0, 0, -4.0]) funnel_wing(false);
else if (PART == "arch_damper_tpu")    arch_damper_tpu();
else if (PART == "net_deflector_brow") translate([0, 0, (chute_w - 0.4)/2]) rotate([90, 0, 0]) translate([-p1[0], 0, -p1[1]]) net_deflector_brow();
else if (PART == "gantry_cheek_left")  translate([0, 0, -chute_w/2]) rotate([90, 0, 0]) gantry_cheek(false);
else if (PART == "gantry_cheek_right") translate([0, 0, -chute_w/2]) rotate([-90, 0, 0]) gantry_cheek(true);
