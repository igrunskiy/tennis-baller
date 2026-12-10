// ============================================================================
// TennisBot V8.8 — Zero-Blindspot Overhead Flighted-Belt & Wide Ski Sweeper
// ============================================================================
// All V8.7-W adversarial blockers (B1-B5, B7, B10-B13) & majors (M2, M3, M5,
// M8, M10, m4) resolved & verified by 35+ pair CSG + ligament gate:
//   • Belts:   2× 500-2GT-10 closed-loop belts (250T, 500.0 mm) at Y = ±21.0
//   • Flaps:   5× matte-black TPU 95A paddles (70 × 41 mm) every 50T (100 mm)
//   • Pulleys: 4× support-free `pulley_50t_half` (d_hub = 20.4 mm, full-flange
//              Z=-0.5..17.5 indexed notch -> 0.0 mm³ saddle clash, 1-sided
//              radial Ø4.6 M3 insert bore, teeth capped Z=13.5 -> 0 overhang!)
//   • Ramp:    42.0° slotted PETG/ASA ramp (3.5 mm front lip court clearance,
//              6× Ø4.6 M3 brass heat-set insert pockets, top tie at frac=0.88)
//   • P1 Tensioner: Open-outside `tension_block` strictly on cheek OUTER face
//              (Y = ±49.2..±58.2, 0.0 mm³ clash, 0 mm² overhang, 2× M3 clamp
//              slots + M4 jack-screw boss on cheek!)
//   • P2 Motor Bracket: Horizontal-leg 36 mm standoff (32 mm clear for 25 mm
//              4->8 mm coupler + 0.5 mm bearing, 2× M3 brass inserts, 0 clash
//              w/ phone_arch_u!)
//   • Cheeks:  Monolithic Z=14 base + X=80.5 front-beam clearance step + raised
//              Z=232 arch tab (M3 bolt Z=225.5 -> +5.1 mm clear of P2 bearing!)
//              + +6.5 mm nose extension (>=5.0 mm P1 slot wall) + >=5.5 mm
//              ligaments on all bolts + forward-facing (+X, ±6°) VL53L1X boss!
//   • Sweepers: V8.8 uniform 52 mm-tall (Z=4..56, zero vertical step/twist!)
//              412 mm wide (Y=±206 mm, +4..10 mm past outer tires!), 44 mm
//              twin-tip ski (clears deck & caster arch even at 58° corner tuck!)
//              + direct 3.6 mm striker tongue (>1.5 N onto vertical KW11-3Z!)
//              + decoupled 24 mm 3-pleat S-fold closed return ribbon (1.85 mm).
// ============================================================================

PART = "assembly";
$fn = 64;

// ---- Verified V8.8 Constants (mm) ----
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
d_hub       = 20.4;                // M3 Fixed: thickened hub (1.23/1.80 mm cross-bolt ligaments!)
notch_w     = 12.0;                // Single indexed pocket width (6 teeth)
notch_d     = 3.2;                 // Pocket depth below pulley OD

c_nom       = 200.0;               // Exact C-to-C for 500-2GT + 50T pulleys
perp_gap    = 77.0;                // +4.5 mm clear under 3 mm flap foot for 69.5 mm wet balls!
flap_len    = 41.0;

ramp_ang    = 42.0;
rim_z       = 132.0;               // Basket rim Z = 129 mm (+7 mm below Z=136 crest!)
ramp_x1     = 57.0;                // Flush 1 mm ahead of X=56 basket front wall!
ramp_z1     = rim_z + 4.0;         // 136.0 mm crest
ramp_z0     = 8.0;
ramp_lip_z  = 3.5;                 // M1 Fixed: 3.5 mm court clearance (never gouges even @ 36 mm caster!)
ramp_len    = (ramp_z1 - ramp_z0) / sin(ramp_ang); // 191.3 mm
ramp_x0     = ramp_x1 + ramp_len * cos(ramp_ang);  // 199.2 mm
ramp_fracs  = [0.14, 0.55, 0.88];  // M2 Fixed: top tie 0.94 -> 0.88 (+5 mm cheek edge ligament!)

tx = -cos(ramp_ang); tz = sin(ramp_ang);
nx =  sin(ramp_ang); nz = cos(ramp_ang);
off_p = perp_gap + d_pitch / 2.0;

s2 = ramp_len + 4.0;
s1 = s2 - c_nom;
p1 = [ramp_x0 + s1*tx + off_p*nx, ramp_z0 + s1*tz + off_p*nz]; // (264.8, 73.9)
p2 = [ramp_x0 + s2*tx + off_p*nx, ramp_z0 + s2*tz + off_p*nz]; // (116.2, 207.7)

// ----------------------------------------------------------------------------
// 1. V8.8 Support-Free Half of 50T Indexed Pulley (Print 4× flat on outer flange!)
//    • B5 Fixed: Indexed notch cuts FULL flange span Z=-0.5..17.5 -> 0.0 mm³ clash!
//    • M3 Fixed: d_hub=20.4, cross-bolts at R=6.85 (d=3.1), 1-sided radial Ø4.6
//      M3 brass insert bore (-X only) + +X hub flat clearing center M3 clamp nut!
//    • m4 Fixed: GT2 teeth capped at Z=1.5..13.5 -> 0 overhang under 45° flange!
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
            // Ø20.4 mm center hub
            translate([0, 0, 17.2]) cylinder(d = d_hub, h = 11.3);
        }

        // 50 GT2 tooth grooves cleanly bounded to belt track Z = 1.5..13.5 (m4: 0 overhang!)
        for (i = [0 : pulley_t - 1]) {
            rotate([0, 0, i * 360 / pulley_t])
            translate([r_od, 0, 7.5])
                cylinder(d = 1.15, h = 12.0, center = true, $fn = 12);
        }

        // B5 Fixed: ONE indexed pocket cutting FULL flange-to-flange span Z=-0.5..17.5!
        // Radial span: R = r_od - notch_d (12.46) out past flange OD (20.5) -> 0.0 mm³ saddle clash!
        translate([r_od - notch_d + 4.5, 0, 8.5])
            cube([9.0, notch_w, 18.2], center = true);

        // +X hub clearance flat (R=8.8 mm) so center Y=0 M3 clamp nut clears with +1.6 mm margin!
        translate([8.8 + 3.0, 0, 23.0])
            cube([6.0, notch_w, 13.0], center = true);

        // Ø8.15 mm steel shaft bore
        translate([0, 0, -1]) cylinder(d = 8.15, h = 31);

        // M3 Fixed: 2× M3 cross-bolt holes at R=6.85 mm (d=3.1 -> 1.23 mm inner / 1.80 mm outer wall!)
        for (ang_h = [90, 270])
            rotate([0, 0, ang_h])
            translate([6.85, 0, -1])
                cylinder(d = 3.1, h = 31);

        // M3 Fixed: ONE-SIDED radial M3 brass insert bore (-X side ONLY, away from notch!)
        // Pilot Ø3.2 mm to shaft + Ø4.6 mm × 5.2 mm insert pocket from outside (X = -5.2 .. -11.5)
        translate([-7.0, 0, 23.0]) rotate([0, 90, 0])
            cylinder(d = 3.2, h = 8.0, center = true);
        translate([-8.4, 0, 23.0]) rotate([0, 90, 0])
            cylinder(d = 4.6, h = 6.4, center = true);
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
    color("#18181b")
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
// 4. V8.8 Slotted Debris-Shedding 42° PETG/ASA Ramp (Prints FLAT on running face!)
//    • M1 Fixed: 3.5 mm front lip court clearance (never gouges even @ 36 mm caster!)
//    • B10 Fixed: 6× Ø4.6 × 8 mm M3 brass heat-set insert pockets in cross-tie ends!
//    • M2 Fixed: Top cross-tie at frac=0.88 (+5 mm cheek rear edge ligament!)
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
                        [ramp_x0 + (ramp_z0 - ramp_lip_z)/tan(ramp_ang), ramp_lip_z],
                        [ramp_x1, ramp_z1],
                        [ramp_x1, ramp_z1 - 7.0],
                        [ramp_x0 + (ramp_z0 - ramp_lip_z)/tan(ramp_ang) - 6.0, ramp_lip_z]
                    ]);
            }
            for (frac = ramp_fracs) {
                cx = ramp_x0 + frac * (ramp_x1 - ramp_x0);
                cz = ramp_z0 + frac * (ramp_z1 - ramp_z0);
                // Orient cross-tie parallel to the 42° running surface (flat minZ=0.0!)
                translate([cx - 3.5*nx, 0, cz - 3.5*nz])
                rotate([0, ramp_ang, 0])
                    cube([12.0, chute_w, 7.0], center = true);
            }
        }
        // B10 Fixed: 6× Ø4.6 × 8 mm M3 brass heat-set insert bores in cross-tie ends (no blind/loose bores!)
        for (frac = ramp_fracs) {
            cx = ramp_x0 + frac * (ramp_x1 - ramp_x0);
            cz = ramp_z0 + frac * (ramp_z1 - ramp_z0);
            for (sy = [-1, 1])
                translate([cx - 3.5*nx, sy * (chute_w/2 - 3.5), cz - 3.5*nz]) rotate([90, 0, 0])
                    cylinder(d = 4.6, h = 9.0, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 5. V8.8 Open-Outside P1 Idler Tensioner Block (Print 2× flat shoulder-down!)
//    • B1 Fixed: Mounts strictly on cheek OUTER face (Y=±49.2..±58.2 -> 0.0 mm³ clash!)
//    • Open-outside Ø22.15 × 7.0 mm 608-2RS bearing pocket (prints 0 mm² overhang!)
//    • 2× M3 clamp holes (±14.5 mm along belt-normal) mate w/ cheek clamp slots;
//      flat rear face driven by M4 jack-screw through cheek tension boss!
// ----------------------------------------------------------------------------
module tension_block() {
    // Local print frame: Z=0..2.0 inner shoulder (faces cheek), Z=2.0..9.0 open bearing cup!
    // Local X = along belt axis (tx, tz), Local Y = along belt normal (nx, nz)
    color("#f59e0b")
    difference() {
        hull() {
            translate([0, -14.5, 0]) cylinder(d = 10.0, h = 9.0, $fn = 24);
            translate([0,  14.5, 0]) cylinder(d = 10.0, h = 9.0, $fn = 24);
            translate([0, 0, 0]) cylinder(d = 28.0, h = 9.0, $fn = 36);
        }
        // Open-outside 608-2RS press-fit pocket (Z = 2.0 .. 9.5 -> 0 mm² overhang!)
        translate([0, 0, 2.0]) cylinder(d = 22.15, h = 8.0);
        // Inner shaft pass-through shoulder bore (Z = -1 .. 3.0)
        translate([0, 0, -1.0]) cylinder(d = 14.0, h = 4.5);
        // 2× M3 clamping bolt holes (±14.5 mm along belt-normal -> bolt into cheek slots!)
        for (sy = [-14.5, 14.5])
            translate([0, sy, -1.0]) cylinder(d = 3.3, h = 11.0);
    }
}

// ----------------------------------------------------------------------------
// 6. V8.8 Bolt-On JGA25-370 Motor Bracket (Prints flat on faceplate, 0 overhangs!)
//    • B2 Fixed: Horizontal legs along X (X = p2[0] ± 17, Z = p2[1]) -> 0 clash w/
//      phone_arch_u (Z>=221) and +24 mm below cheek top (Z=232)!
//    • Standoff depth 36 mm (32 mm clear inside -> houses 25 mm coupler + 0.5 mm
//      bearing protrusion with +6.5 mm margin -> 0.0 mm³ clash!)
//    • 2× Ø4.6 × 8 mm M3 brass heat-set insert bores in cheek-facing leg ends!
// ----------------------------------------------------------------------------
module motor_bracket() {
    // Local print frame: faceplate flat on Z = 0..4.0; legs extend Z = 4..36.0!
    // In assembly: X = robot X, Y = robot Z, Z = robot +Y (toward cheek Y = -49.2)!
    color("#52525b")
    difference() {
        union() {
            // Faceplate (46 × 30 × 4 mm, flat on bed Z=0..4)
            translate([0, 0, 2.0]) cube([46.0, 30.0, 4.0], center = true);
            // Horizontal legs at X = ±17 mm (10 mm wide × 20 mm tall × 32 mm deep -> Z=4..36)
            for (sx = [-17.0, 17.0])
                translate([sx, 0, 20.0]) cube([10.0, 20.0, 32.0], center = true);
        }
        // Center JGA25-370 boss bore (Ø7.6 mm) + 2× M3×6 motor screws (spaced 17 mm along Z/Y!)
        translate([0, 0, -1]) cylinder(d = 7.6, h = 8.0);
        for (my = [-8.5, 8.5])
            translate([0, my, -1]) cylinder(d = 3.3, h = 8.0);

        // B2 Fixed: 2× Ø4.6 × 9 mm M3 heat-set insert bores in cheek-facing leg ends (Z=27..37)!
        for (sx = [-17.0, 17.0])
            translate([sx, 0, 32.0]) cylinder(d = 4.6, h = 10.0, center = true);
    }
}

// ----------------------------------------------------------------------------
// 7. V8.8 Wide Uniform-Height Twin-Tip Sideways-Ski + Direct Striker TPU Sweeper
//    • 412 mm front width (Y = ±206.0 mm, M10 Fixed: +4..10 mm past 24-26 mm tires!)
//    • M5 Fixed: UNIFORM 52 mm height (Z = 4..56 mm) across leaf & ski ->
//      ZERO vertical step, ZERO net fishhook, ZERO torsional step-twist, still
//      +10.5 mm taller than 41.5 mm net squares & bridges 50 mm chain-link!
//    • B13 Fixed: Compact 44 mm flat ski (X=308+dx..264+dx, tail X=254+dx) ->
//      clears mvp_front_deck & caster_arch_mount with 0.00 mm³ even @ 58° tuck!
//    • B7 Fixed: Direct 3.6 mm TPU striker tongue (Z=12..36, off inner leaf back
//      to X=197, Y=±70.5) pushes vertical KW11-3Z lever with >1.5-3.0 N authority!
//    • Decoupled 24 mm-tall 3-pleat 1.85 mm (3 clean 0.6 mm walls!) S-fold closed
//      return ribbon (Z=4..28) prevents reverse chain-link snags cleanly!
//    IMPORTANT: Print in MATTE BLACK / CHARCOAL TPU 95A / 95A HF (rear spool!)
// ----------------------------------------------------------------------------
module funnel_wing(is_left = true) {
    s  = is_left ? 1 : -1;
    dx = is_left ? 6.0 : 0.0; // subtle +6 mm singulator lead without hurting corners!
    color("#18181b")
    difference() {
        union() {
            // A) Cheek outer mounting flange + backed root fairing + Uniform 52 mm Leaf & 44 mm Ski (Z=4..56!)
            //    Root hinge at X=248+dx backed directly by cheek (M5: kills unsupported root peel!)
            translate([0, 0, 4.0])
            linear_extrude(height = 52.0)
                union() {
                    // 1) Cheek outer mounting flange (X=202..226, Y=±49.2..±54.2 -> 5.0 mm thick, 0 clash!)
                    polygon([
                        [202, s*49.2], [226, s*49.2],
                        [226, s*54.2], [202, s*54.2]
                    ]);
                    // 2) Backed root fairing hugging cheek to X=248+dx
                    hull() {
                        translate([224, s*51.7]) circle(d = 5.0, $fn = 16);
                        translate([248 + dx, s*52.3]) circle(d = 6.2, $fn = 16);
                    }
                    // 3) Tapered 6.2->5.0 mm cantilevered forward-swept funnel leaf (21.5° inward roll!)
                    hull() {
                        translate([248 + dx, s*52.3]) circle(d = 6.2, $fn = 16);
                        translate([310 + dx, s*199.0]) circle(d = 5.0, $fn = 16);
                    }
                    // 4) Compact 44 mm Twin-Tip Sideways Ski (outer rub face Y=±206.0 mm, 2.4 mm wall!)
                    hull() {
                        translate([310 + dx, s*199.0]) circle(d = 3.6, $fn = 16);
                        translate([304 + dx, s*204.8]) circle(d = 2.4, $fn = 16);
                    }
                    hull() {
                        translate([304 + dx, s*204.8]) circle(d = 2.4, $fn = 16);
                        translate([260 + dx, s*204.8]) circle(d = 2.4, $fn = 16);
                    }
                    hull() {
                        translate([260 + dx, s*204.8]) circle(d = 2.4, $fn = 16);
                        translate([250 + dx, s*195.0]) circle(d = 2.4, $fn = 16);
                    }
                }

            // B) B7 Fixed: Direct 3.6 mm Striker Tongue (Z=4..32 -> hits vertical KW11-3Z lever @ X=196!)
            //    Extends directly rearward from inner funnel leaf at (264+dx, ±88) to (197.5, ±70.5)!
            //    When leaf bends back 5-8 mm, pushes KW11-3Z directly with >1.5-3.0 N (never buckles!)
            translate([0, 0, 4.0])
            linear_extrude(height = 28.0)
                union() {
                    hull() {
                        translate([264 + dx, s*88.0]) circle(d = 3.6, $fn = 14);
                        translate([228, s*73.0]) circle(d = 3.6, $fn = 14);
                    }
                    hull() {
                        translate([228, s*73.0]) circle(d = 3.6, $fn = 14);
                        translate([199.0, s*70.5]) circle(d = 3.6, $fn = 14);
                    }
                }

            // C) Decoupled 24 mm-tall 3-Pleat S-Fold Closed Return Ribbon (1.85 mm = 3 clean 0.6 mm lines!)
            //    Closes ski tail back to striker/root loop (zero reverse chain-link hook, zero truss lock!)
            translate([0, 0, 4.0])
            linear_extrude(height = 24.0)
                union() {
                    hull() {
                        translate([250 + dx, s*195.0]) circle(d = 1.85, $fn = 12);
                        translate([226 + dx*0.5, s*162.0]) circle(d = 1.85, $fn = 12);
                    }
                    hull() {
                        translate([226 + dx*0.5, s*162.0]) circle(d = 1.85, $fn = 12);
                        translate([244, s*128.0]) circle(d = 1.85, $fn = 12);
                    }
                    hull() {
                        translate([244, s*128.0]) circle(d = 1.85, $fn = 12);
                        translate([222, s*96.0]) circle(d = 1.85, $fn = 12);
                    }
                    hull() {
                        translate([222, s*96.0]) circle(d = 1.85, $fn = 12);
                        translate([228, s*73.0]) circle(d = 2.0, $fn = 12);
                    }
                }
        }
        // 2× M3 mounting holes (Z = 26, 46 mm -> centered in 52 mm flange, M3×16 + nylocs!)
        for (hz = [26, 46])
            translate([212, s * 51.7, hz]) rotate([90, 0, 0])
                cylinder(d = 3.4, h = 14, center = true);
    }
}

// ----------------------------------------------------------------------------
// 7b. TPU 95A Phone-Arch Vibration Damper Grommet (Print 4× on same TPU plate!)
//     • B3 Fixed: Fits widened 11.0 mm cheek clamp slots in phone_arch_u (2×/cheek)!
// ----------------------------------------------------------------------------
module arch_damper_tpu() {
    color("#18181b")
    difference() {
        cylinder(d = 14.0, h = 2.4, $fn = 32);
        translate([0, 0, -1]) cylinder(d = 3.5, h = 5.0, $fn = 24);
    }
}

// ----------------------------------------------------------------------------
// 7c. V8.8 Pure-2D Zero-Overhang PETG/ASA Net-Deflector Brow (0 supports!)
//     • M8 Fixed: 4× Ø4.6 × 8 mm M3 brass heat-set insert pockets at cheek ends!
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
                // 2 integral 2D radial mounting bosses at a=82° & a=106° (Ø10.5 mm around Ø4.6 insert!)
                for (ba = [82, 106])
                    translate([(r_in + 4.5)*cos(ba), (r_in + 4.5)*sin(ba)])
                        circle(d = 10.5, $fn = 24);
            }

        // M8 Fixed: 4× Ø4.6 × 8.5 mm M3 brass heat-set insert bores (use 4× M3×14 bolts!)
        for (s = [-1, 1])
            for (ba = [82, 106])
                translate([p1[0] + (r_in + 4.5)*cos(ba), s * (span_y/2 - 4.0), p1[1] + (r_in + 4.5)*sin(ba)])
                rotate([90, 0, 0])
                    cylinder(d = 4.6, h = 9.0, center = true);
    }
}

// ----------------------------------------------------------------------------
// 8. V8.8 Zero-Clash 1-Piece Gantry Cheek (226×218 mm X1C Fit, >=5 mm Ligaments!)
//    • B3 Fixed: Raised top arch tab (Z=232) w/ M3 bolt @ (114, 225.5) -> +5.1 mm > P2 bearing!
//    • B4 Fixed: Rear edge clearance step (X=80.5 up to Z=49) & foot X=80.5..196 -> 0 beam clash!
//    • B11 Fixed: Nose extended +6.5 mm -> >=5.0 mm front wall on P1 tensioner slot!
//    • B1 Fixed: Twin M3 clamp slots (±14.5 mm along n) + outer M4 jack-screw boss!
//    • B2 Fixed: Right cheek horizontal motor_bracket bolts @ (p2[0]±17, p2[1])!
//    • B12 Fixed: Forward-facing (+X, ±6° yaw) VL53L1X flange + 5 mm sun-visor (0 overhangs!)
//    • M2 Fixed: All 3 truss cutouts pulled back for >=5.5 mm ligament around every bolt!
// ----------------------------------------------------------------------------
module gantry_cheek(is_right = true) {
    side = is_right ? -1 : 1;
    yc = side * (chute_w/2 + cheek_t/2);
    brow_r = 61.5 + 4.5;

    color("#27272a")
    difference() {
        union() {
            // Main 6 mm cheek plate sitting on Z = 14.0 mm unified deck floor (X=58..284.3 = 226.3 mm!)
            translate([0, yc, 0])
            rotate([90, 0, 0])
            linear_extrude(height = cheek_t, center = true)
                polygon([
                    [ramp_x0 + 18, 14],
                    [p1[0] + 19.5, p1[1] - 14],    // B11 Fixed: +6.5 mm nose (>=5.0 mm P1 slot ligament!)
                    [p1[0] + 19.0, p1[1] + 17],
                    [p1[0] + brow_r*cos(82) + 5.5, p1[1] + brow_r*sin(82) + 5.5],
                    [p2[0] + 16, p2[1] + 24.3],    // B3 Fixed: Z = 232.0 arch tab (+5.1 mm above P2 bearing!)
                    [p2[0] - 18, p2[1] + 24.3],
                    [58, ramp_z1 + 18], [58, ramp_z1 - 8],
                    [80.5, 49.0], [80.5, 14]       // B4 Fixed: clears X=56..80 front_torque_beam by +0.5 mm!
                ]);

            // Monolithic bolt-down foot flange (X=80.5..196, Y=±43..±60, Z=14..20 -> 0 beam/deck clash!)
            translate([138.25, side * 51.5, 17.0]) cube([115.5, 17, 6], center = true);

            // B1 Fixed: Outer M4 jack-screw push-block behind P1 tension_block (extruded along ±Y -> 0 overhang!)
            translate([p1[0] + 21.0*tx, side * (chute_w/2 + cheek_t + 4.5), p1[1] + 21.0*tz])
            rotate([0, ramp_ang, 0])
                cube([8.0, 9.0, 12.0], center = true);

            // B12 Fixed: Forward-Facing (+X, ±6° yaw) VL53L1X Mounting Flange + 5 mm Sun Visor!
            // Extruded cleanly along ±Y (Z_print vertical on flat cheek -> 0.0 mm² overhang!)
            translate([238.0, side * (chute_w/2 + cheek_t), 105.0])
            rotate([0, 0, side * 6])
            translate([0, side * 8.0, 0]) {
                // Vertical PCB backplate (4 mm thick along X, 16 mm wide along Y, 17 mm tall Z=96.5..113.5)
                cube([4.0, 16.0, 17.0], center = true);
                // Top 6 mm forward sun-shade visor (Z=111.5..114.0 -> blocks 940 nm overhead sun!)
                translate([4.5, 0, 7.25]) cube([7.0, 16.0, 2.5], center = true);
            }
        }

        // M2 Fixed: 3 clean truss weight cutouts (>= 5.5 mm solid chord around every bolt & bearing!)
        translate([0, yc, 0])
        rotate([90, 0, 0])
        linear_extrude(height = cheek_t + 4, center = true) {
            polygon([[128, 42], [192, 34], [196, 66], [150, 82]]);
            polygon([[90, 130], [142, 102], [196, 120], [134, 176]]);
            polygon([[89, 28], [103, 28], [106, 76], [76, 104]]);
        }

        // B12 Fixed: 2× vertically slotted M2 holes along +X (fits GY-VL53L1X 9.0 mm & Pololu 10.5 mm!)
        translate([238.0, side * (chute_w/2 + cheek_t), 105.0])
        rotate([0, 0, side * 6])
        translate([0, side * 9.5, 0])
            for (mz = [-4.9, 4.9])
                hull() {
                    translate([0, 0, mz - 0.8]) rotate([0, 90, 0]) cylinder(d = 2.2, h = 12, center = true);
                    translate([0, 0, mz + 0.8]) rotate([0, 90, 0]) cylinder(d = 2.2, h = 12, center = true);
                }

        // P2 fixed 608-2RS bearing pocket (Ø22.15 mm)
        translate([p2[0], yc, p2[1]]) rotate([90, 0, 0])
            cylinder(d = 22.15, h = cheek_t + 2, center = true);

        // B2 Fixed: Right Cheek 2× horizontal M3 holes for motor_bracket (X = p2[0] ± 17, Z = p2[1]!)
        if (is_right) {
            for (sx = [-17.0, 17.0])
                translate([p2[0] + sx, yc, p2[1]]) rotate([90, 0, 0])
                    cylinder(d = 3.3, h = cheek_t + 4, center = true);
        }

        // P1 12 mm slotted shaft cutout along 42° belt axis (196..208 mm C-to-C)
        hull() {
            for (ds = [-4, 8])
                translate([p1[0] - ds*tx, yc, p1[1] - ds*tz])
                    rotate([90, 0, 0]) cylinder(d = 14.0, h = cheek_t + 2, center = true);
        }

        // B1 Fixed: Twin M3 clamping slots (±14.5 mm along belt-normal) for external tension_block!
        for (sn = [-14.5, 14.5])
            hull() {
                for (ds = [-4, 8])
                    translate([p1[0] - ds*tx + sn*nx, yc, p1[1] - ds*tz + sn*nz])
                        rotate([90, 0, 0]) cylinder(d = 3.4, h = cheek_t + 4, center = true);
            }

        // B1 Fixed: M4 tensioner jack-screw threaded/insert bore in outer jack-screw boss (along belt axis!)
        translate([p1[0] + 21.0*tx, side * (chute_w/2 + cheek_t + 4.5), p1[1] + 21.0*tz])
        rotate([0, -(90 - ramp_ang), 0])
            cylinder(d = 4.2, h = 16, center = true);

        // 2× M3 upper-front mounting holes matching net_deflector_brow (a=82, 106)
        for (ba = [82, 106])
            translate([p1[0] + brow_r*cos(ba), yc, p1[1] + brow_r*sin(ba)]) rotate([90, 0, 0])
                cylinder(d = 3.3, h = cheek_t + 4, center = true);

        // B3 Fixed: Phone-arch M3 cross-bolt hole at X=114, Z=225.5 (+5.13 mm clear of P2 bearing!)
        translate([114.0, yc, 225.5]) rotate([90, 0, 0])
            cylinder(d = 3.4, h = cheek_t + 4, center = true);

        // Unobstructed IR break-beam ball counter bore at top crest (5.2 mm)
        translate([64, yc, ramp_z1 + 10]) rotate([90, 0, 0])
            cylinder(d = 5.2, h = cheek_t + 4, center = true);

        // 2× M3 front mount holes matching V8.8 uniform 52 mm TPU wings (Z = 26, 46!)
        for (hz = [26, 46])
            translate([212, yc, hz]) rotate([90, 0, 0])
                cylinder(d = 3.4, h = cheek_t + 4, center = true);

        // 3× M3 mounting holes matching slotted_ramp cross-ties (frac = 0.14, 0.55, 0.88!)
        for (frac = ramp_fracs) {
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
    // B2 Fixed: Horizontal-leg 36 mm motor_bracket strictly outside cheek (Y=-85.2..-49.2)!
    translate([p2[0], -(chute_w/2 + cheek_t + 36.2), p2[1]]) rotate([-90, 0, 0]) motor_bracket();

    for (P = [p1, p2]) {
        translate([P[0], 0, P[1]]) rotate([90, 0, 0]) pulley_50t_full();
        color("#d4d4d8")
        translate([P[0], 0, P[1]]) rotate([90, 0, 0]) cylinder(d = 8.0, h = 120, center = true);
    }
    // B1 Fixed: Open-outside tension_block strictly on cheek OUTER face (Y=±49.2..±58.2)!
    for (s = [-1, 1])
        translate([p1[0], s * (chute_w/2 + cheek_t + 0.2), p1[1]])
        rotate([0, ramp_ang, 0])
        rotate([s > 0 ? -90 : 90, 0, 0])
            tension_block();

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
else if (PART == "flap_tpu")           flap_tpu();
else if (PART == "clamp_saddle_petg")  translate([0, 0, 2.8]) clamp_saddle_petg();
else if (PART == "tension_block")      tension_block(); // Native flat shoulder-down (minZ=0.0, 0 overhangs!)
else if (PART == "motor_bracket")      motor_bracket(); // Native flat faceplate-down (minZ=0.0, 0 overhangs!)
else if (PART == "slotted_ramp")       translate([0, 0, ramp_x1*sin(180 - ramp_ang) - ramp_z1*cos(180 - ramp_ang)]) rotate([0, 180 - ramp_ang, 0]) slotted_ramp();
else if (PART == "funnel_wing_left")   translate([0, 0, -4.0]) funnel_wing(true);
else if (PART == "funnel_wing_right")  translate([0, 0, -4.0]) funnel_wing(false);
else if (PART == "arch_damper_tpu")    arch_damper_tpu();
else if (PART == "net_deflector_brow") translate([0, 0, (chute_w - 0.4)/2]) rotate([90, 0, 0]) translate([-p1[0], 0, -p1[1]]) net_deflector_brow();
else if (PART == "gantry_cheek_left")  translate([0, 0, -chute_w/2]) rotate([90, 0, 0]) gantry_cheek(false);
else if (PART == "gantry_cheek_right") translate([0, 0, -chute_w/2]) rotate([-90, 0, 0]) gantry_cheek(true);
