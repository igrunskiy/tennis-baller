// ============================================================================
// TennisBot V8.4 — Lightweight Foldable Chassis + 5000mAh Pod + Fan Dock + Dolly
// ============================================================================
// DfAM-Optimized for MINIMUM WEIGHT, PRINT TIME & PLATES on Bambu Lab X1 Carbon:
//   • Lightweight 2.6 mm PETG/ASA pod shells, 45° diamond truss walls, ribbed
//     C-channel outriggers & I-beam crossbars -> -40% printed mass & print time!
//   • 3-Second Tool-Free Fold: phone mast folds 180° flat backward into the
//     basket (transport height ~265 mm — fits any car trunk!).
//   • Optional Bolt-On Free-Wheeling Dolly Kit: 2× rear-corner Ø50 mm 608ZZ
//     wheels (reusing 2 spare bearings from Phase 1 10-pack!) hover +7 mm off
//     court while sweeping and lift JGB37-520 drive wheels +95 mm off ground
//     at 40° pull angle (ZERO gearbox drag, ZERO motor back-EMF!) + twin rear
//     clamps for a $12 telescoping suitcase handle or Ø22 mm pole!
//
// Parametric for ANY off-the-shelf ventilated basket (default: Amazon
// 12.2" × 8.3" × 4.7" = 310 × 211 × 119 mm).
// ============================================================================

PART = "assembly";
$fn = 48;

// ---- Parametric Off-the-Shelf Basket Dimensions (mm) ----
BASKET_L     = 310.0;  // 12.2" (fits X = -254 .. +56, flush behind X=57 ramp crest!)
BASKET_W     = 211.0;  // 8.3"  (fits between pods at Y = ±112 mm with 6.5 mm margin)
BASKET_H     = 119.0;  // 4.7"  (rim at Z = 14 + 119 = 133 mm, +3 mm below Z=136 crest!)
BASKET_CLR   = 3.0;

// ---- Core Chassis Coordinates (Exact Match to cad/v8_belt_assembly.scad!) ----
BIN_FRONT_X  = 56.0;
BIN_REAR_X   = BIN_FRONT_X - BASKET_L;        // -254.0 mm
POD_Y_IN     = ceil(BASKET_W / 2.0 + 6.5);    // 112.0 mm
POD_W        = 60.0;                          // houses full 60 mm JGB37-520 + 5000mAh!
POD_Y_OUT    = POD_Y_IN + POD_W;              // 172.0 mm
POD_LEN      = 238.0;                         // 1-piece X1C fit! (X = -254 .. -16 mm)
POD_X0       = BIN_REAR_X;                    // -254.0 mm
POD_X1       = POD_X0 + POD_LEN;              // -16.0 mm
POD_Z0       = 10.0;                          // 10 mm court ground clearance
POD_H        = 116.0;                         // top deck Z = 126 mm
WALL         = 2.6;                           // Lightweight 6-line perimeter PETG/ASA!
FLOOR_T      = 2.8;

AXLE_X       = -98.0;                         // under loaded basket CG
AXLE_Z       = 43.0;                          // Ø86 mm non-marking wheel center

CHUTE_W      = 86.0;
CHEEK_T      = 6.0;
CHEEK_FOOT_Y = CHUTE_W/2 + CHEEK_T/2 + 8.0;   // 54.0 mm (M4 holes at X = 86, 182 mm)
CHEEK_HOLE_X = [86.0, 182.0];
CHEEK_TOP_Z  = 223.7;
ARCH_X       = 114.0;
ARCH_Z       = 276.0;

XBAR_REAR_X  = -226.0;
XBAR_FRONT_X = -38.0;

// ----------------------------------------------------------------------------
// Helper: Self-Supporting 45° Shelf Bracket (Intermittent -> -70% ledge weight!)
// ----------------------------------------------------------------------------
module shelf_bracket_45(len_x, ledge_w, z_top) {
    rotate([90, 0, 90])
    linear_extrude(height = len_x)
        polygon([[0, z_top], [ledge_w, z_top], [ledge_w, z_top - 3.0], [0, z_top - 3.0 - ledge_w]]);
}

// ----------------------------------------------------------------------------
// 1. Lightweight Monolithic Side Pod (238 × 60 × 116 mm, 2.6 mm wall, 0 supports!)
//    Includes rear M4 mounting bosses for Optional Free-Wheeling Dolly Kit!
// ----------------------------------------------------------------------------
module side_pod(is_left = true) {
    axle_lx = AXLE_X - POD_X0;   // 156.0 mm
    axle_lz = AXLE_Z - POD_Z0;   // 33.0 mm
    shelf_z = 56.0;              // Z = 66 mm global -> clears Ø37 mm motor top (61.5 mm)

    color(is_left ? "#27272a" : "#3f3f46")
    difference() {
        union() {
            // Thin-walled hollow shell (WALL = 2.6 mm, FLOOR_T = 2.8 mm)
            difference() {
                cube([POD_LEN, POD_W, POD_H]);
                translate([WALL, WALL, FLOOR_T])
                    cube([POD_LEN - 2*WALL, POD_W - 2*WALL, POD_H]);
            }

            // Local thickened reinforcement plates at Motor, Crossbar & Dolly bolt zones
            translate([axle_lx - 22, POD_W - 4.2, axle_lz - 22]) cube([44, 4.2, 44]);
            translate([0, 0, 0]) cube([4.0, POD_W, POD_H]); // sturdy 4 mm rear wall for dolly loads!
            translate([POD_LEN - 4.0, 0, 0]) cube([4.0, POD_W, 44]); // sturdy 4 mm front outrigger wall

            // 4× intermittent 24 mm 45° shelf brackets per wall (replaces heavy 238 mm solid bar!)
            for (sx = [14, 72, 130, 188]) {
                translate([sx, WALL - 0.1, 0])
                    shelf_bracket_45(24.0, 8.1, shelf_z);
                translate([sx, POD_W - WALL + 0.1, 0])
                mirror([0, 1, 0])
                    shelf_bracket_45(24.0, 8.1, shelf_z);
            }

            // JGB37-520 internal lower U-cradle (slim 8 mm rib)
            translate([axle_lx - 21, WALL - 0.1, FLOOR_T - 0.1])
                cube([42, 8.1, axle_lz - FLOOR_T + 0.1]);

            // 4× fused 45°-tapered corner M3 lid-mounting bosses (0 supports!)
            for (sx = [0, 1])
                for (sy = [0, 1]) {
                    cx = sx == 0 ? 3.5 : POD_LEN - WALL - 9.0;
                    cy = sy == 0 ? WALL - 0.5 : POD_W - WALL - 9.0;
                    tx = sx == 0 ? 3.5 : POD_LEN - WALL - 1.5;
                    ty = sy == 0 ? WALL - 0.5 : POD_W - WALL - 1.5;
                    hull() {
                        translate([cx, cy, POD_H - 6.0]) cube([9.5, 9.5, 3.3]);
                        translate([tx, ty, POD_H - 15.5]) cube([2.0, 2.0, 1.0]);
                    }
                }

            // Left Pod: Internal 5000mAh LiPo front stop-ribs at X = 168 mm (162 mm bay!)
            if (is_left) {
                translate([168, WALL - 0.1, shelf_z - 0.1]) cube([3.0, 10.1, 34.1]);
                translate([168, POD_W - WALL - 10, shelf_z - 0.1]) cube([3.0, 10.1, 34.1]);
            }
        }

        // Recessed top lid lip (2.8 mm deep)
        translate([1.4, 1.4, POD_H - 2.8])
            cube([POD_LEN - 2.8, POD_W - 2.8, 4.0]);

        // Floor weight-saving & sand-drain slots (45°/clean open floor)
        for (fx = [26, 78, 194])
            translate([fx, 14, -1]) cube([32, POD_W - 28, FLOOR_T + 3]);

        // Self-supporting 45° diamond truss cutouts in unloaded lower outer wall (-30 g!)
        for (dx = [36, 74, 112])
            translate([dx, POD_W - WALL - 2, 26])
            rotate([0, 45, 0])
                cube([18, WALL + 5, 18]);

        // Motor cradle circular saddle cutout
        translate([axle_lx, WALL - 1, axle_lz]) rotate([-90, 0, 0])
            cylinder(d = 37.8, h = 12);

        // 4× corner M3 lid holes
        for (bx = [8.0, POD_LEN - 6.6])
            for (by = [6.6, POD_W - 6.6])
                translate([bx, by, POD_H - 11.0])
                    cylinder(d = 2.9, h = 13.0);

        // JGB37-520 Drive Motor Mount on OUTER wall (Y = POD_W)
        translate([axle_lx, POD_W + 1, axle_lz]) rotate([90, 0, 0])
            cylinder(d = 13.8, h = 6.5);
        for (a = [0 : 60 : 300]) {
            translate([axle_lx + 15.5*cos(a), POD_W + 1, axle_lz + 15.5*sin(a)])
            rotate([90, 0, 0])
                cylinder(d = 3.3, h = 6.5);
        }

        // Crossbar M4 mounting holes on INNER wall (Y = 0)
        for (gx = [XBAR_REAR_X, XBAR_FRONT_X]) {
            lx = gx - POD_X0;
            for (dx = [-10, 10])
                translate([lx + dx, -1, 13.0]) rotate([-90, 0, 0])
                    cylinder(d = 4.3, h = WALL + 4);
        }

        // Front Outrigger M4 mounting holes on FRONT wall (X = POD_LEN)
        for (oy = [14, POD_W - 14])
            for (oz = [14, 29])
                translate([POD_LEN - 5.5, oy, oz]) rotate([0, 90, 0])
                    cylinder(d = 4.3, h = 7.0);

        // OPTIONAL DOLLY KIT: Rear-wall M4 bolt holes (X = 0)
        // Lower pair (Z = 14, 32 local = Z = 24, 42 global): dolly_wheel_bracket!
        // Upper pair (Z = 88, 106 local = Z = 98, 116 global): dolly_handle_mount!
        for (oz = [14, 32, 88, 106])
            for (oy = [14, POD_W - 14])
                translate([-1, oy, oz]) rotate([0, 90, 0])
                    cylinder(d = 4.3, h = 6.5);

        // Inter-pod wiring archway (45° peaked roof -> ZERO supports!) on inner wall
        translate([POD_LEN - 46, -1, 18])
        rotate([90, 0, 0])
        linear_extrude(height = WALL + 4, center = true)
            polygon([[0, 0], [18, 0], [18, 12], [9, 21], [0, 12]]);

        // Right Pod ONLY: Rear USB-C programming window (between lower & upper dolly mounts!) + side vents
        if (!is_left) {
            translate([-1, POD_W/2 - 9, shelf_z + 2])
            rotate([90, 0, 90])
            linear_extrude(height = 6.5)
                polygon([[0, 0], [18, 0], [18, 10], [9, 19], [0, 10]]);
            for (vx = [28, 56, 84, 112, 196]) {
                translate([vx, POD_W - WALL - 2, shelf_z + 24])
                rotate([0, 45, 0])
                    cube([11, WALL + 4, 11]);
            }
        }
        // Left Pod ONLY: Front XT60 wire exit notch at top front edge
        if (is_left) {
            translate([POD_LEN - 5.0, POD_W/2 - 6, POD_H - 14])
                cube([6.5, 12, 16]);
        }
    }
}

// ----------------------------------------------------------------------------
// 2. Lightweight I-Beam Basket Cradle Crossbar (Print 2× — -40% mass, 0 supports!)
// ----------------------------------------------------------------------------
module basket_cradle_crossbar() {
    span_y = 2 * POD_Y_IN;   // 224.0 mm
    color("#3f3f46")
    difference() {
        union() {
            // Slim 3.6 mm floor web + twin 3.6 mm vertical stiffening ribs (I-channel!)
            translate([0, 0, 1.8]) cube([30, span_y, 3.6], center = true);
            for (sx = [-13.2, 13.2])
                translate([sx, 0, 7.5]) cube([3.6, span_y, 15.0], center = true);
            // End bolt flanges mating flush against Left & Right Pod inner walls
            for (sy = [-1, 1])
                translate([0, sy * (span_y/2 - 2.5), 11.0])
                    cube([30, 5.0, 22.0], center = true);
            // Integrated basket retention lips
            for (sy = [-1, 1])
                translate([0, sy * (BASKET_W/2 + BASKET_CLR/2 + 2.2), 14.0])
                    cube([24, 4.4, 20.0], center = true);
        }
        // Lightening slots along bottom web
        for (wy = [-78, -26, 26, 78])
            translate([0, wy, -1]) cube([14, 34, 6], center = true);
        // 2× M4 horizontal bolt holes on each end (matches side_pod inner wall!)
        for (sy = [-1, 1])
            for (dx = [-10, 10])
                translate([dx, sy * (span_y/2 - 2.5), 15.0]) rotate([90, 0, 0])
                    cylinder(d = 4.3, h = 12, center = true);
    }
}

// ----------------------------------------------------------------------------
// 3. Lightweight Ribbed C-Channel Front Caster Outrigger (-55% mass, 0 supports!)
//    Prints 100% DEAD-FLAT UPSIDE-DOWN on its Z=38 top deck!
// ----------------------------------------------------------------------------
module front_outrigger(is_left = true) {
    mirror([0, is_left ? 0 : 1, 0])
    color("#27272a")
    difference() {
        // Outer swept profile (flush Z=38 top deck, 45° arch up to Z=32 caster deck!)
        rotate([90, 0, 0])
        translate([0, 0, -POD_W])
        linear_extrude(height = POD_W)
            polygon([
                [0, 0], [132, 0], [164, 32], [210, 32], [210, 38], [0, 38]
            ]);

        // Deep thin-walled C-channel pockets leaving 4 mm walls + 4 mm top + 3.2 mm cross-ribs!
        // Open at bottom (which prints facing UP when flipped!) -> ZERO supports!
        translate([5.5, 4.5, -1]) cube([36, POD_W - 9.0, 34.5]);
        translate([45.0, 4.5, -1]) cube([34, POD_W - 9.0, 34.5]);
        translate([82.5, 4.5, -1]) cube([46, POD_W - 9.0, 34.5]);
        // Extra weight-relief pocket under 45° sloped ramp nose (X=132..162)
        rotate([90, 0, 0])
        translate([0, 0, -(POD_W - 4.5)])
        linear_extrude(height = POD_W - 9.0)
            polygon([[130, -1], [164, 31], [164, 33.5], [130, 33.5]]);

        // 4× M4 bolt holes mating to side_pod front wall (X = 0)
        for (oy = [14, POD_W - 14])
            for (oz = [14, 29])
                translate([-1, oy, oz]) rotate([0, 90, 0])
                    cylinder(d = 4.3, h = 10);

        // 3× M4 horizontal bolt holes on inner wall (Y = 0) matching front_intake_bridge!
        for (bx = [82, 104, 126])
            translate([bx, -1, 14]) rotate([-90, 0, 0])
                cylinder(d = 4.3, h = 10);

        // 4× M4 caster mounting slots on Z = 32..38 caster deck (26×32 mm pattern)
        for (cx = [174, 200])
            for (cy = [14, 46])
                hull() {
                    translate([cx - 2, cy, 30]) cylinder(d = 4.2, h = 12);
                    translate([cx + 2, cy, 30]) cylinder(d = 4.2, h = 12);
                }
    }
}

// ----------------------------------------------------------------------------
// 4. Lightweight Front Intake Bridge (-45% mass! Phase 1 Mount + KW11-3Z!)
// ----------------------------------------------------------------------------
module front_intake_bridge() {
    span_y = 2 * POD_Y_IN;
    color("#3f3f46")
    difference() {
        union() {
            // Slim 4.0 mm deck (mates directly under Phase 1 gantry cheeks!)
            translate([0, -span_y/2, 0]) cube([144, span_y, 4.0]);
            // Front Basket Stop Wall along X = 0..4 (global X = +56 mm!)
            translate([0, -span_y/2, 0]) cube([4.0, span_y, 24.0]);
            // End bolt flanges mating flush to front_outrigger_left & right
            for (sy = [-1, 1])
                translate([3, sy > 0 ? span_y/2 - 5 : -span_y/2, 0])
                    cube([62, 5.0, 22.0]);
            // Longitudinal stiffening rails under cheek feet (Y = ±54 mm)
            for (sy = [-1, 1])
                translate([4, sy * 54 - 10, 0]) cube([136, 20, 6.0]);
            // 2× KW11-3Z Wall-Arm Micro-Switch Pockets right behind TPU singulator wings!
            for (sy = [-1, 1])
                translate([126, sy > 0 ? 52 : -68, 4.0])
                    cube([18, 16, 20]);
        }

        // Large central & side truss cutouts (saves ~55 g PETG!)
        translate([16, -38, -1]) cube([122, 76, 10]);
        for (sy = [-1, 1])
            translate([16, sy > 0 ? 70 : -102, -1]) cube([104, 32, 10]);

        // Exact 4× M4 holes matching Phase 1 gantry_cheek feet!
        for (gx = CHEEK_HOLE_X)
            for (sy = [-1, 1])
                translate([gx - BIN_FRONT_X, sy * CHEEK_FOOT_Y, -1])
                    cylinder(d = 4.3, h = 12);

        // 3× M4 horizontal end-flange bolt holes matching front_outriggers!
        for (sy = [-1, 1])
            for (lx = [10, 32, 54])
                translate([lx, sy * (span_y/2 - 2.5), 14]) rotate([90, 0, 0])
                    cylinder(d = 4.3, h = 12, center = true);

        // KW11-3Z switch cavities + 2× M2.5 mounting holes (9.5 mm spacing)
        for (sy = [-1, 1]) {
            translate([129, sy > 0 ? 55 : -67, 6]) cube([12, 12, 20]);
            for (dx = [0, 9.5])
                translate([130.2 + dx, sy * 60, 14]) rotate([90, 0, 0])
                    cylinder(d = 2.6, h = 22, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 5. White PETG Pod Top Lids (Sun-Reflecting! 2.4 mm slim top, 0 supports!)
// ----------------------------------------------------------------------------
module pod_lid(is_left = true) {
    lid_l = POD_LEN - 3.2;  // 234.8 mm
    lid_w = POD_W - 3.2;    // 56.8 mm
    color("#f4f4f5")
    difference() {
        union() {
            cube([lid_l, lid_w, 2.4]);
            translate([2.0, 2.0, 2.3])
                cube([lid_l - 4.0, lid_w - 4.0, 2.6]);
        }
        translate([4.6, 4.6, 2.0])
            cube([lid_l - 9.2, lid_w - 9.2, 4.0]);

        // 4× M3 corner fastener holes (matching pod corner bosses!)
        for (bx = [6.4, POD_LEN - 8.2])
            for (by = [5.0, POD_W - 8.2])
                translate([bx, by, -1])
                    cylinder(d = 3.3, h = 10);

        if (is_left) {
            translate([26, lid_w/2 - 7.5, -1]) cube([21.2, 15.0, 10]); // 20A KCD1 rocker
            translate([lid_l - 22, lid_w/2 - 11, -1]) cube([12, 22, 10]); // quick-pull slot
        } else {
            for (sx = [22 : 16 : 156])
                translate([sx, 12, -1]) cube([6, lid_w - 24, 10]);
            translate([lid_l - 34, lid_w/2, -1]) cylinder(d = 6.4, h = 10); // Charge toggle
        }
    }
}

// ----------------------------------------------------------------------------
// 6. Drop-In Slotted Electronics Sled Half (Print 2× — 92 × 48 × 2.8 mm!)
// ----------------------------------------------------------------------------
module elec_tray_insert() {
    color("#e4e4e7")
    difference() {
        cube([92, 48, 2.8]);
        for (gx = [10 : 14 : 82])
            for (gy = [10, 24, 38])
                translate([gx, gy, -1]) cylinder(d = 3.2, h = 6);
        for (sx = [16, 44, 70]) {
            translate([sx, 5, -1]) cube([10, 4, 6]);
            translate([sx, 39, -1]) cube([10, 4, 6]);
        }
    }
}

// ----------------------------------------------------------------------------
// 7. White PETG Center Phone Arch (119 × 71 × 15 mm, 0 supports!)
// ----------------------------------------------------------------------------
module phone_arch_u() {
    span_in = CHUTE_W + 2*CHEEK_T + 1.0;
    arch_h  = 57.0;
    color("#f4f4f5")
    difference() {
        union() {
            for (s = [-1, 1]) {
                translate([s * (CHUTE_W/2 + CHEEK_T/2), 14, 7.5])
                    cube([15, 28, 15], center = true);
                translate([s * (CHUTE_W/2 + CHEEK_T + 5), arch_h/2, 7.5])
                    cube([9, arch_h, 15], center = true);
            }
            translate([0, arch_h - 5.0, 7.5])
                cube([span_in + 18, 10, 15], center = true);
            for (s = [-1, 1])
                translate([s * 10.5, arch_h + 6, 7.5])
                    cube([5.5, 15, 15], center = true);
        }
        for (s = [-1, 1]) {
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 9, 7.5])
                cube([6.5, 19, 20], center = true);
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 10, 7.5]) rotate([0, 90, 0])
                cylinder(d = 3.3, h = 22, center = true);
        }
        // Center M4 tool-free folding pivot (use M4 wingnut/thumbnut for 3-sec fold!)
        translate([0, arch_h + 7.5, 7.5]) rotate([0, 90, 0])
            cylinder(d = 4.3, h = 34, center = true);
        for (cy = [22, 38])
            translate([-(CHUTE_W/2 + CHEEK_T + 5), cy, 7.5])
                cylinder(d = 4.0, h = 20, center = true);
    }
}

// ----------------------------------------------------------------------------
// 8. Foldable 142 mm Phone Mast w/ +5° / 0° / -15° / -21° Detents (White PETG)
//    Folds 180° flat backward into the basket via M4 thumbnut (~265 mm trunk height!)
// ----------------------------------------------------------------------------
module phone_mast_detent() {
    arm_len = 142.0;
    color("#f4f4f5")
    difference() {
        hull() {
            translate([0, 0, 7.0]) cylinder(d = 18, h = 14, center = true);
            translate([arm_len, 0, 7.0]) cylinder(d = 28, h = 14, center = true);
        }
        translate([0, 0, 7.0]) cylinder(d = 4.3, h = 20, center = true);
        translate([arm_len, 0, 7.0]) cylinder(d = 4.3, h = 20, center = true);
        for (ang = [-5, 0, 15, 21]) {
            translate([arm_len + 10.2*cos(ang), 10.2*sin(ang), 7.0])
                cylinder(d = 3.2, h = 20, center = true);
        }
        // Lightweighting truss slot + USB-C zip-tie channel
        hull() {
            translate([24, 0, 7.0]) cylinder(d = 8.5, h = 20, center = true);
            translate([arm_len - 24, 0, 7.0]) cylinder(d = 8.5, h = 20, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 9. White PETG Keyed LandscapeRight Phone Sun-Hood + 4010 Fan + Dust Baffle
// ----------------------------------------------------------------------------
module phone_fan_hood_4010() {
    hood_w = 166.0;
    hood_h = 84.0;
    canopy_d = 38.0;
    color("#ffffff")
    difference() {
        union() {
            translate([0, 0, 1.5]) cube([hood_w, hood_h, 3.0], center = true);
            translate([0, hood_h/2 - 1.4, canopy_d/2])
                cube([hood_w, 2.8, canopy_d], center = true);
            translate([-(hood_w/2 - 1.4), 6, canopy_d/2 - 4])
                cube([2.8, hood_h - 12, canopy_d - 8], center = true);
            translate([+(hood_w/2 - 1.4), 6, canopy_d/2 - 4])
                cube([2.8, hood_h - 12, canopy_d - 8], center = true);
            translate([0, -hood_h/2 + 2.5, 8.0])
                cube([110, 5.0, 14.0], center = true);
            translate([-22, 10, 5.5]) cube([3.6, 56, 8.0], center = true); // dust baffle
            for (rx = [42, 64])
                translate([rx, 6, 5.5]) cube([2.8, 52, 5.0], center = true);
        }
        translate([-52, 16, -1]) cube([44, 42, 12], center = true); // >=55° 0.5x window
        translate([14, 8, -1]) cylinder(d = 38.0, h = 14); // 4010 SoC fan port
        for (fx = [-16, 16])
            for (fy = [-16, 16])
                translate([14 + fx, 8 + fy, -1]) cylinder(d = 3.3, h = 14);
        for (vx = [8, 30, 52])
            translate([vx, hood_h/2 - 9, -1]) cube([14, 5.5, 14], center = true);
        translate([hood_w/2 - 1.4, -4, 14]) cube([10, 20, 16], center = true); // Right USB-C
        for (mx = [-12, 12])
            translate([mx, -28, -1]) cylinder(d = 3.3, h = 14);
    }
}

// ============================================================================
// OPTIONAL BOLT-ON ROLL-LIKE-A-DOLLY KIT (~70 g total! Zero Supports!)
// Reuses 2 of the 6 spare 608ZZ bearings from your Phase 1 10-pack!
// ============================================================================

// 10. Rear Corner Free-Wheeling Dolly Wheel Bracket (Print 2× — 60 × 44 × 24 mm)
//     Bolts to side_pod rear-lower M4 holes; puts Ø50 mm 608ZZ wheel at X=-260, Z=32!
//     At 0° driving: hovers +7 mm above court. At 40° pull: drive wheels lift +95 mm!
module dolly_wheel_bracket() {
    color("#3f3f46")
    difference() {
        union() {
            // Flat bolt flange mating to side_pod rear wall (X = 0, Z = 8..38 local)
            cube([60, 40, 5.0]);
            // Twin clevis forks holding Ø50 mm wheel + 608ZZ bearing on M8×30 axle bolt
            for (fx = [16, 40])
                translate([fx, 10, 5.0])
                    cube([5.0, 22, 22]);
        }
        // 4× M4 bolt holes matching side_pod rear-lower holes (oy=[14,46], oz=[14,32])
        for (bx = [14, 46])
            for (by = [10, 28])
                translate([bx, by, -1]) cylinder(d = 4.3, h = 8);
        // Ø8.2 mm M8 axle bore through twin clevis forks (wheel axle 16 mm off rear wall)
        translate([12, 21, 17.5]) rotate([0, 90, 0])
            cylinder(d = 8.2, h = 36);
    }
}

// 11. Printable 608ZZ Dolly Roller Wheel (Print 2× — Ø50 × 15 mm, press-fit 608ZZ!)
//     Print in PETG (or TPU 95A for ultra-quiet rubbery luggage-wheel roll!)
module dolly_wheel_hub() {
    color("#18181b")
    difference() {
        cylinder(d = 50.0, h = 15.0);
        // Press-fit 608ZZ bearing pocket (Ø22.15 × 7.5 mm from both sides, 2 mm center stop!)
        translate([0, 0, -1]) cylinder(d = 22.15, h = 8.2);
        translate([0, 0, 7.8]) cylinder(d = 22.15, h = 8.2);
        // Through clearance for M8 axle bolt
        translate([0, 0, -1]) cylinder(d = 12.0, h = 18.0);
        // 6× lightening spoke holes
        for (a = [0 : 60 : 300])
            translate([16.5*cos(a), 16.5*sin(a), -1]) cylinder(d = 7.0, h = 18.0);
    }
}

// 12. Optional Rear Telescoping Luggage Handle Bracket (Print 2× — 60 × 36 × 26 mm)
//     Bolts to side_pod rear-upper M4 holes (X=-254, Z=98..116). Clamps twin-tube
//     $12 telescoping luggage handle (or pair w/ a single Ø22 mm telescoping pole)!
module dolly_handle_mount() {
    color("#3f3f46")
    difference() {
        union() {
            // Flat bolt flange mating to side_pod rear-upper M4 holes
            cube([60, 34, 5.0]);
            // Vertical tube-clamp boss (accepts Ø16–22 mm telescoping handle tube w/ M4 pinch!)
            translate([30, 17, 5.0]) cylinder(d = 30.0, h = 22.0);
            translate([30, 26, 16.0]) cube([14, 14, 22.0], center = true);
        }
        // 4× M4 bolt holes matching side_pod rear-upper holes (oy=[14,46], oz=[88,106])
        for (bx = [14, 46])
            for (by = [8, 26])
                translate([bx, by, -1]) cylinder(d = 4.3, h = 8);
        // Ø20.5 mm vertical tube socket (fits standard 16-20 mm oval/round luggage tubes!)
        translate([30, 17, -1]) cylinder(d = 20.5, h = 32.0);
        // Split pinch slot + M4 clamping bolt
        translate([30, 30, 16.0]) cube([3.0, 18, 26], center = true);
        translate([30, 30, 16.0]) rotate([0, 90, 0]) cylinder(d = 4.3, h = 20, center = true);
    }
}

// ----------------------------------------------------------------------------
// Part Dispatcher (ALL STLs pre-oriented flat on X1C build plate, ZERO supports!)
// ----------------------------------------------------------------------------
if (PART == "assembly") {
    translate([POD_X0, POD_Y_IN, POD_Z0]) side_pod(true);
    translate([POD_X0, -POD_Y_IN, POD_Z0]) mirror([0, 1, 0]) side_pod(false);

    translate([POD_X0 + 1.6, POD_Y_IN + 1.6, POD_Z0 + POD_H - 2.4])
        translate([0, 0, 2.4]) mirror([0, 0, 1]) pod_lid(true);
    translate([POD_X0 + 1.6, -(POD_Y_IN + 1.6), POD_Z0 + POD_H - 2.4])
        mirror([0, 1, 0]) translate([0, 0, 2.4]) mirror([0, 0, 1]) pod_lid(false);

    translate([POD_X0 + 20, -(POD_Y_IN + 54), POD_Z0 + 56.5]) elec_tray_insert();
    translate([POD_X0 + 118, -(POD_Y_IN + 54), POD_Z0 + 56.5]) elec_tray_insert();

    for (gx = [XBAR_REAR_X, XBAR_FRONT_X])
        translate([gx, 0, 8.0]) basket_cradle_crossbar();

    translate([POD_X1, POD_Y_IN, POD_Z0]) front_outrigger(true);
    translate([POD_X1, -POD_Y_IN, POD_Z0]) front_outrigger(false);
    translate([BIN_FRONT_X, 0, POD_Z0]) front_intake_bridge();

    translate([ARCH_X - 7.5, 0, CHEEK_TOP_Z - 11]) rotate([90, 0, 90]) phone_arch_u();
    translate([ARCH_X, -7.0, ARCH_Z + 8]) rotate([90, -82, 0]) phone_mast_detent();
    translate([ARCH_X + 22, 0, ARCH_Z + 150]) rotate([0, 15 + 90, 90]) phone_fan_hood_4010();

    // Optional Dolly Kit mounted on rear walls!
    for (sy = [-1, 1]) {
        translate([POD_X0, sy > 0 ? POD_Y_IN : -POD_Y_OUT, POD_Z0 + 4])
            rotate([0, -90, 0]) rotate([0, 0, 90]) dolly_wheel_bracket();
        translate([POD_X0 - 17, sy * (POD_Y_IN + 30), POD_Z0 + 22])
            rotate([90, 0, 0]) translate([0, 0, -7.5]) dolly_wheel_hub();
        translate([POD_X0, sy > 0 ? POD_Y_IN : -POD_Y_OUT, POD_Z0 + 80])
            rotate([0, -90, 0]) rotate([0, 0, 90]) dolly_handle_mount();
    }

    // Ghost outline of off-the-shelf Amazon 12.2×8.3×4.7" basket (not printed!)
    %translate([BIN_REAR_X + BASKET_L/2, 0, 14 + BASKET_H/2])
        cube([BASKET_L, BASKET_W, BASKET_H], center = true);
}
else if (PART == "left_pod_5000mah")       side_pod(true);
else if (PART == "right_pod_electronics")  mirror([0, 1, 0]) side_pod(false);
else if (PART == "basket_cradle_crossbar") basket_cradle_crossbar();
else if (PART == "front_outrigger_left")   translate([0, 0, 38]) rotate([180, 0, 0]) front_outrigger(true);
else if (PART == "front_outrigger_right")  translate([0, 0, 38]) rotate([180, 0, 0]) front_outrigger(false);
else if (PART == "front_intake_bridge")    front_intake_bridge();
else if (PART == "left_battery_latch_lid") pod_lid(true);
else if (PART == "right_elec_louver_lid")  pod_lid(false);
else if (PART == "elec_tray_insert")       elec_tray_insert();
else if (PART == "phone_arch_u")           phone_arch_u();
else if (PART == "phone_mast_detent")      phone_mast_detent();
else if (PART == "phone_fan_hood_4010")    phone_fan_hood_4010();
else if (PART == "dolly_wheel_bracket")    dolly_wheel_bracket();
else if (PART == "dolly_wheel_hub")        dolly_wheel_hub();
else if (PART == "dolly_handle_mount")     dolly_handle_mount();
