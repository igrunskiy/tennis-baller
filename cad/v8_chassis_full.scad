// ============================================================================
// TennisBot V8.5 — Fold-Into-Basket Feeder + Lightweight Truss + Dolly Chassis
// ============================================================================
// DfAM-Optimized for MINIMUM WEIGHT, PRINT TIME & PLATES on Bambu Lab X1 Carbon:
//   • 180° Fold-Into-Basket Feeder: Entire V8.2 overhead belt gantry + 42° ramp
//     + front swivel casters + KW11 switches + TPU wings + folded phone arch
//     hinges 180° backward around H=(62, 134) straight into the basket bay!
//       - Deployed: 556 L × 396 W × 455 H mm (100% unchanged vision/intake geom!)
//       - Folded:   324 L × 396 W × 268 H mm (12.8" × 15.6" × 10.6", -42% L / -41% H!)
//   • Eliminates heavy front_outriggers -> Open-frame front_hinge_towers +
//     204 mm compact pods (still fits full 162 mm 5000 mAh LiPo & 2× 86×48 sleds!)
//     give +5.9 mm sweep clearance for the REAL 52 mm JGA25-370 belt motor +
//     26 mm coupler standoff across the entire 0° -> 180° fold arc!
//   • Optional Bolt-On Free-Wheeling Dolly Kit: 2× rear-corner Ø50 mm 608ZZ
//     wheels hover +7 mm while sweeping and lift drive wheels +95 mm at 40° pull
//     (ZERO gearbox drag, ZERO motor back-EMF!) + telescoping handle clamps.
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
POD_LEN      = 206.0;                         // Compact X1C fit! (X = -254 .. -48 mm)
POD_X0       = BIN_REAR_X;                    // -254.0 mm
POD_X1       = POD_X0 + POD_LEN;              // -48.0 mm (+3.9 mm clear of folded JGA25!)
POD_Z0       = 10.0;                          // 10 mm court ground clearance
POD_H        = 116.0;                         // top deck Z = 126 mm
WALL         = 2.6;                           // Lightweight 6-line perimeter PETG/ASA!
FLOOR_T      = 2.8;

AXLE_X       = -98.0;                         // under loaded basket CG
AXLE_Z       = 43.0;                          // Ø86 mm non-marking wheel center

// ---- V8.5 Folding Feeder Hinge Coordinates ----
HINGE_X      = 62.0;                          // global X pivot (+6 mm ahead of basket)
HINGE_Z      = 134.0;                         // global Z pivot (+8 mm above pod deck)
LOCK_Z       = 26.0;                          // bottom M4 quick-release thumbscrew lock

CHUTE_W      = 86.0;
CHEEK_T      = 6.0;
CHEEK_FOOT_Y = CHUTE_W/2 + CHEEK_T/2 + 8.0;   // 54.0 mm (M4 holes at X = 86, 182 mm)
CHEEK_HOLE_X = [86.0, 182.0];
CHEEK_TOP_Z  = 223.7;
ARCH_X       = 114.0;
ARCH_Z       = 276.0;

XBAR_REAR_X  = -226.0;
XBAR_FRONT_X = -68.0;

// ----------------------------------------------------------------------------
// Helper: Self-Supporting 45° Shelf Bracket (Intermittent -> -70% ledge weight!)
// ----------------------------------------------------------------------------
module shelf_bracket_45(len_x, ledge_w, z_top) {
    rotate([90, 0, 90])
    linear_extrude(height = len_x)
        polygon([[0, z_top], [ledge_w, z_top], [ledge_w, z_top - 3.0], [0, z_top - 3.0 - ledge_w]]);
}

// ----------------------------------------------------------------------------
// 1. Lightweight Monolithic Side Pod (204 × 60 × 116 mm, 2.6 mm wall, 0 supports!)
//    Compact 204 mm length clears the 180°-folding JGA25-370 belt motor by +5.9 mm!
//    Includes 4× front M4 bosses for front_hinge_tower & 4× rear M4 for Dolly Kit!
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

            // Local thickened 4 mm plates at Motor, Rear Dolly Wall, & Front Hinge Wall!
            translate([axle_lx - 22, POD_W - 4.2, axle_lz - 22]) cube([44, 4.2, 44]);
            translate([0, 0, 0]) cube([4.0, POD_W, POD_H]);               // 4 mm rear dolly wall
            translate([POD_LEN - 4.0, 0, 0]) cube([4.0, POD_W, POD_H]);   // 4 mm front hinge wall!

            // 3× intermittent 24 mm 45° shelf brackets per wall
            for (sx = [14, 76, 138]) {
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
                    cx = sx == 0 ? 3.5 : POD_LEN - 4.0 - 9.0;
                    cy = sy == 0 ? WALL - 0.5 : POD_W - WALL - 9.0;
                    tx = sx == 0 ? 3.5 : POD_LEN - 4.0 - 1.5;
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

        // Floor weight-saving & sand-drain slots
        for (fx = [26, 78, 126])
            translate([fx, 14, -1]) cube([28, POD_W - 28, FLOOR_T + 3]);

        // Self-supporting 45° diamond truss cutouts in unloaded lower outer wall
        for (dx = [36, 74, 112])
            translate([dx, POD_W - WALL - 2, 26])
            rotate([0, 45, 0])
                cube([18, WALL + 5, 18]);

        // Motor cradle circular saddle cutout
        translate([axle_lx, WALL - 1, axle_lz]) rotate([-90, 0, 0])
            cylinder(d = 37.8, h = 12);

        // 4× corner M3 lid holes
        for (bx = [8.0, POD_LEN - 8.0])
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

        // Front Hinge Tower M4 mounting holes on FRONT wall (X = POD_LEN):
        // Wide 84 mm vertical spread (oz=16, 100) for zero-flex cantilever support!
        for (oy = [16, POD_W - 16])
            for (oz = [16, 40, 86, 104])
                translate([POD_LEN - 5.5, oy, oz]) rotate([0, 90, 0])
                    cylinder(d = 4.3, h = 7.0);

        // OPTIONAL DOLLY KIT: Rear-wall M4 bolt holes (X = 0)
        for (oz = [14, 32, 88, 106])
            for (oy = [14, POD_W - 14])
                translate([-1, oy, oz]) rotate([0, 90, 0])
                    cylinder(d = 4.3, h = 6.5);

        // Inter-pod wiring archway (45° peaked roof -> ZERO supports!) on inner wall
        translate([POD_LEN - 52, -1, 18])
        rotate([90, 0, 0])
        linear_extrude(height = WALL + 4, center = true)
            polygon([[0, 0], [18, 0], [18, 12], [9, 21], [0, 12]]);

        // Right Pod ONLY: Rear USB-C programming window + side cooling vents + front hinge loom port
        if (!is_left) {
            translate([-1, POD_W/2 - 9, shelf_z + 2])
            rotate([90, 0, 90])
            linear_extrude(height = 6.5)
                polygon([[0, 0], [18, 0], [18, 10], [9, 19], [0, 10]]);
            for (vx = [28, 56, 84, 112, 168]) {
                translate([vx, POD_W - WALL - 2, shelf_z + 24])
                rotate([0, 45, 0])
                    cube([11, WALL + 4, 11]);
            }
            // Front upper wire loom exit toward hinge pivot (45° peaked!)
            translate([POD_LEN - 5.5, POD_W/2 - 7, 62])
            rotate([90, 0, 90])
            linear_extrude(height = 7.0)
                polygon([[0, 0], [14, 0], [14, 10], [7, 17], [0, 10]]);
        }
        // Left Pod ONLY: Front XT60 wire exit notch at top front edge
        if (is_left) {
            translate([POD_LEN - 5.5, POD_W/2 - 6, POD_H - 14])
                cube([7.0, 12, 16]);
        }
    }
}

// ----------------------------------------------------------------------------
// 2. Lightweight I-Beam Basket Cradle Crossbar (Print 2× — 0 supports!)
// ----------------------------------------------------------------------------
module basket_cradle_crossbar() {
    span_y = 2 * POD_Y_IN;   // 224.0 mm
    color("#3f3f46")
    difference() {
        union() {
            translate([0, 0, 1.8]) cube([30, span_y, 3.6], center = true);
            for (sx = [-13.2, 13.2])
                translate([sx, 0, 7.5]) cube([3.6, span_y, 15.0], center = true);
            for (sy = [-1, 1])
                translate([0, sy * (span_y/2 - 2.5), 11.0])
                    cube([30, 5.0, 22.0], center = true);
            for (sy = [-1, 1])
                translate([0, sy * (BASKET_W/2 + BASKET_CLR/2 + 2.2), 14.0])
                    cube([24, 4.4, 20.0], center = true);
        }
        for (wy = [-78, -26, 26, 78])
            translate([0, wy, -1]) cube([14, 34, 6], center = true);
        for (sy = [-1, 1])
            for (dx = [-10, 10])
                translate([dx, sy * (span_y/2 - 2.5), 15.0]) rotate([90, 0, 0])
                    cylinder(d = 4.3, h = 12, center = true);
    }
}

// ----------------------------------------------------------------------------
// 3. V8.5 Open-Frame Front Hinge Tower (Replaces heavy front_outriggers!)
//    Global X = -50 .. +70 mm (120 mm), Y = ±112 .. ±172 mm, Z = 10 .. 144 mm!
//    • Structural truss spine sits on OUTER wall (|Y| = 148..172) -> leaves
//      |Y| = 112..148 WIDE OPEN (+21 mm clear of 52 mm JGA25-370 belt motor!)
//    • Carries top M5 hinge pivot at (62, 134) + bottom M4 thumbscrew lock at
//      (62, 26) + integrated front basket stop corner at X=+56!
//    • Prints 100% DEAD-FLAT on its OUTER face (Y=POD_W) -> ZERO supports!
// ----------------------------------------------------------------------------
module front_hinge_tower(is_left = true) {
    tw_len  = 118.0;                 // X = -48 .. +70 mm (local 0 .. 118 -> 2× side-by-side on X1C!)
    tw_h    = 134.0;                 // Z = +10 .. +144 mm (local 0 .. 134)
    hx_l    = HINGE_X - POD_X1;      // 110.0 mm local
    hz_l    = HINGE_Z - POD_Z0;      // 124.0 mm local
    lz_l    = LOCK_Z  - POD_Z0;      // 16.0 mm local
    spine_t = 7.0;                   // slim 7 mm outer truss web (leaves Y=0..53 WIDE OPEN!)

    mirror([0, is_left ? 0 : 1, 0])
    color("#27272a")
    difference() {
        union() {
            // 1) Rear pod-mounting flange (4.5 mm thick, full POD_W, bolts to side_pod!)
            cube([4.5, POD_W, POD_H]);

            // 2) Slim 7 mm outer structural truss web (Y = POD_W - 7 .. POD_W)
            //    Clears the JGA25-370 belt motor by +38 mm across the entire 180° fold!
            translate([0, POD_W - spine_t, 0])
            rotate([90, 0, 0])
            translate([0, 0, -spine_t])
            linear_extrude(height = spine_t)
                polygon([
                    [0, 0], [tw_len, 0], [tw_len, tw_h],
                    [hx_l - 12, tw_h], [0, POD_H]
                ]);

            // 3) Stiffening perimeter flange along top & bottom chords of outer web (14 mm deep, flush X=0..118!)
            translate([0, POD_W - 14, 0]) cube([tw_len, 14, 6.0]);
            translate([0, POD_W - 14, 0])
            rotate([90, 0, 0])
            translate([0, 0, -14])
            linear_extrude(height = 14)
                polygon([[0, POD_H - 6.0], [hx_l - 10, tw_h - 6.0], [hx_l - 10, tw_h], [0, POD_H]]);

            // 4) Slim Front Hinge & Lock Post (X = 100..118, spans full Y = 0..POD_W!)
            translate([100, 0, 0])
                cube([tw_len - 100, POD_W, tw_h]);

            // 5) Low slim floor tie-rail (Z = 0..5.5) connecting rear flange to front post
            translate([0, 0, 0])
                cube([102, POD_W, 5.5]);
        }

        // Large self-supporting truss cutouts through outer 7 mm web!
        translate([0, POD_W - spine_t - 1, 0])
        rotate([90, 0, 0])
        translate([0, 0, -(spine_t + 2)])
        linear_extrude(height = spine_t + 2) {
            polygon([[14, 14], [90, 14], [90, 92]]);
            polygon([[14, 28], [14, 102], [84, 102]]);
        }

        // Deep C-channel lightening cavity in front post (between lock Z=16 & hinge Z=124!)
        translate([104, -1, 32])
            cube([10.0, POD_W - 5.5, 76]);

        // Large floor lightening window in low tie-rail (X=14..90, Y=6..46)
        translate([14, 6, -1])
            cube([76, POD_W - 18, 12]);

        // Rear pod-flange lightening window (between lower & upper M4 bolt pairs!)
        translate([-1, 14, 52])
            cube([10, POD_W - 28, 24]);

        // 8× M4 rear bolt holes matching side_pod front wall!
        for (oy = [16, POD_W - 16])
            for (oz = [16, 40, 86, 104])
                translate([-1, oy, oz]) rotate([0, 90, 0])
                    cylinder(d = 4.3, h = 9.0);

        // TOP HINGE PIVOT: Ø5.3 mm M5 stainless bolt bore at (112, 124) = global (62, 134)!
        translate([hx_l, -1, hz_l]) rotate([-90, 0, 0])
            cylinder(d = 5.3, h = POD_W + 4);
        translate([hx_l, POD_W - 7, hz_l]) rotate([-90, 0, 0])
            cylinder(d = 10.5, h = 9.0);

        // BOTTOM QUICK-RELEASE LOCK: Ø4.3 mm M4 thumbscrew bore at (112, 16) = global (62, 26)!
        translate([hx_l, -1, lz_l]) rotate([-90, 0, 0])
            cylinder(d = 4.3, h = POD_W + 4);
        translate([hx_l, POD_W - 6, lz_l]) rotate([-90, 0, 0])
            cylinder(d = 9.5, h = 8.0);

        // Wire loom guide slot just below hinge axis (zero stretch when folding 180°!)
        translate([hx_l - 6, -1, hz_l - 18]) rotate([-90, 0, 0])
            cylinder(d = 9.0, h = POD_W + 4);
    }
}

// ----------------------------------------------------------------------------
// 4. V8.5 Folding Feeder Tray (144 × 210 × 24 mm, dead-flat X1C print, 0 supports!)
//    Carries Phase 1 gantry cheeks (4× M4), 2× bolt-on caster_arch_mount pads,
//    2× KW11-3Z wall-arm switches, and 2× feeder_hinge_arm side rails!
//    Global X = +58 .. +202 mm, Y = -105 .. +105 mm, Z = +10 .. +34 mm!
// ----------------------------------------------------------------------------
module folding_feeder_tray() {
    tray_w = 210.0;   // Y = -105 .. +105 mm (+7 mm/side for 5.5 mm feeder_hinge_arm!)
    tray_l = 144.0;   // X = +58 .. +202 mm (local 0 .. 144)
    color("#3f3f46")
    difference() {
        union() {
            // Slim 4.0 mm main deck (mates directly under Phase 1 gantry cheeks!)
            translate([0, -tray_w/2, 0]) cube([tray_l, tray_w, 4.0]);

            // Rear stiffening flange at X = 0..4 (global X = +58 mm, +2 mm ahead of basket!)
            translate([0, -tray_w/2, 0]) cube([4.0, tray_w, 18.0]);

            // Twin outer hinge-arm bolt flanges (Y = ±100 .. ±105, X = 0 .. 58 mm)
            for (sy = [-1, 1])
                translate([0, sy > 0 ? tray_w/2 - 5.0 : -tray_w/2, 0])
                    cube([58.0, 5.0, 22.0]);

            // Longitudinal stiffening rails under Phase 1 cheek feet (Y = ±54 mm)
            for (sy = [-1, 1])
                translate([4, sy * 54 - 10, 0]) cube([136, 20, 6.0]);

            // 2× KW11-3Z Wall-Arm Micro-Switch Pockets right behind TPU singulator wings!
            for (sy = [-1, 1])
                translate([124, sy > 0 ? 52 : -68, 4.0])
                    cube([18, 16, 20]);
        }

        // Large central debris/weight truss cutout (saves ~48 g PETG!)
        translate([16, -38, -1]) cube([120, 76, 10]);

        // Side weight-saving cutouts (ahead of hinge-arm flanges, behind casters!)
        for (sy = [-1, 1])
            translate([16, sy > 0 ? 70 : -96, -1]) cube([66, 26, 10]);

        // Open wheel-clearance cutouts under the 2× bolt-on front 32 mm casters!
        // Caster center at global X=170 (local X=112), Y=±82 mm -> Ø36 mm swivel wheel drops through!
        for (sy = [-1, 1])
            translate([112, sy * 82, -1])
                cylinder(d = 38.0, h = 10);

        // 4× M4 bolt holes per side for bolt-on caster_arch_mount (local X=88, 136, Y=±66, ±98)
        for (sy = [-1, 1])
            for (cx = [88, 136])
                for (cy = [66, 98])
                    translate([cx, sy * cy, -1])
                        cylinder(d = 4.3, h = 10);

        // Exact 4× M4 holes matching Phase 1 gantry_cheek feet! (global X=86, 182 -> local 28, 124)
        for (gx = CHEEK_HOLE_X)
            for (sy = [-1, 1])
                translate([gx - 58.0, sy * CHEEK_FOOT_Y, -1])
                    cylinder(d = 4.3, h = 12);

        // 3× M4 horizontal bolt holes per side for feeder_hinge_arm (local X=14, 32, 50, Z=12)
        for (sy = [-1, 1])
            for (lx = [14, 32, 50])
                translate([lx, sy * (tray_w/2 - 2.5), 12]) rotate([90, 0, 0])
                    cylinder(d = 4.3, h = 12, center = true);

        // KW11-3Z switch cavities + 2× M2.5 mounting holes (9.5 mm spacing)
        for (sy = [-1, 1]) {
            translate([127, sy > 0 ? 55 : -67, 6]) cube([12, 12, 20]);
            for (dx = [0, 9.5])
                translate([128.2 + dx, sy * 60, 14]) rotate([90, 0, 0])
                    cylinder(d = 2.6, h = 22, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 5. V8.5 Bolt-On Front Caster Arch Mount (Print 2× ON ITS SIDE — ZERO supports!)
//    Raises 32 mm non-marking PU swivel caster plate to Z = 38..44 mm global
//    (caster wheel touches Z=0 court!). Flips upside-down with the folding tray!
// ----------------------------------------------------------------------------
module caster_arch_mount() {
    // Local: X = 0..60 (span along robot X: local 82..142 -> global 140..200)
    //        Y = 0..44 (span along robot Y: 60..104)
    //        Z = 0..32 (sits on tray Z=14 -> top at Z=46, caster base at Z=40 -> 38 mm caster clears!)
    color("#27272a")
    difference() {
        // Extrude arch along Y (44 mm) -> prints ON ITS SIDE (flat on Y=0) with ZERO supports!
        rotate([90, 0, 0])
        translate([0, 0, -44])
        linear_extrude(height = 44)
            polygon([
                [0, 0], [11, 0], [11, 22], [17, 28],
                [43, 28], [49, 22], [49, 0], [60, 0],
                [60, 34], [0, 34]
            ]);

        // 4× M4 foot bolt holes matching folding_feeder_tray (local X=6, 54, Y=6, 38)
        for (fx = [6, 54])
            for (fy = [6, 38])
                translate([fx, fy, -1]) cylinder(d = 4.3, h = 12);

        // 4× M4 caster plate slots on top deck (26 × 32 mm standard 32 mm caster pattern!)
        for (cx = [17, 43])
            for (cy = [6, 38])
                hull() {
                    translate([cx - 2, cy, 24]) cylinder(d = 4.2, h = 14);
                    translate([cx + 2, cy, 24]) cylinder(d = 4.2, h = 14);
                }

        // Open tool-access windows on feet for easy M4 nut tightening
        for (fx = [6, 54])
            translate([fx - 5, 11, 6]) cube([10, 22, 22]);
    }
}

// ----------------------------------------------------------------------------
// 6. V8.5 Folding Feeder Hinge Arm (Print 2× DEAD-FLAT on X1C — 5.5 mm PETG!)
//    Connects folding_feeder_tray outer flanges (Y = ±105..110.5) up to the
//    M5 hinge pivot at (62, 134) + bottom M4 quick-release lock at (62, 26)!
// ----------------------------------------------------------------------------
module feeder_hinge_arm() {
    arm_t = 5.5;
    // Local 2D coordinates: X_loc = X_global - 58.0, Y_loc = Z_global - 10.0!
    //   Hinge pivot = (4.0, 124.0)  [global (62, 134)]
    //   Bottom lock = (4.0,  16.0)  [global (62,  26)]
    //   Tray bolts  = (14, 12), (32, 12), (50, 12) [global X=72, 90, 108, Z=22]
    color("#f59e0b")
    difference() {
        linear_extrude(height = arm_t)
            polygon([
                [-5, 8], [58, 0], [58, 24], [14, 133], [-6, 133], [-6, 116]
            ]);

        // Truss lightening triangle in middle of arm
        translate([0, 0, -1])
        linear_extrude(height = arm_t + 2)
            polygon([[12, 32], [38, 32], [12, 96]]);

        // Top M5 hinge pivot bore at (4, 124) -> global (62, 134)!
        translate([4, 124, -1]) cylinder(d = 5.3, h = arm_t + 2);

        // Bottom M4 quick-release thumbscrew lock bore at (4, 16) -> global (62, 26)!
        translate([4, 16, -1]) cylinder(d = 4.3, h = arm_t + 2);

        // 3× M4 tray-attachment bores matching folding_feeder_tray side flanges!
        for (lx = [14, 32, 50])
            translate([lx, 12, -1]) cylinder(d = 4.3, h = arm_t + 2);
    }
}

// ----------------------------------------------------------------------------
// 7. White PETG Pod Top Lids (Sun-Reflecting! 200.8 × 56.8 × 2.4 mm, 0 supports!)
// ----------------------------------------------------------------------------
module pod_lid(is_left = true) {
    lid_l = POD_LEN - 3.2;  // 200.8 mm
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

        // 4× M3 corner fastener holes (matching 204 mm pod corner bosses!)
        for (bx = [6.4, POD_LEN - 9.6])
            for (by = [5.0, POD_W - 8.2])
                translate([bx, by, -1])
                    cylinder(d = 3.3, h = 10);

        if (is_left) {
            translate([24, lid_w/2 - 7.5, -1]) cube([21.2, 15.0, 10]); // 20A KCD1 rocker
            translate([lid_l - 22, lid_w/2 - 11, -1]) cube([12, 22, 10]); // quick-pull slot
        } else {
            for (sx = [20 : 16 : 134])
                translate([sx, 12, -1]) cube([6, lid_w - 24, 10]);
            translate([lid_l - 30, lid_w/2, -1]) cylinder(d = 6.4, h = 10); // Charge toggle
        }
    }
}

// ----------------------------------------------------------------------------
// 8. Drop-In Slotted Electronics Sled Half (Print 2× — 86 × 48 × 2.8 mm!)
//    Fits 2× end-to-end inside the compact 204 mm Right Pod!
// ----------------------------------------------------------------------------
module elec_tray_insert() {
    color("#e4e4e7")
    difference() {
        cube([86, 48, 2.8]);
        for (gx = [10 : 13 : 76])
            for (gy = [10, 24, 38])
                translate([gx, gy, -1]) cylinder(d = 3.2, h = 6);
        for (sx = [14, 40, 66]) {
            translate([sx, 5, -1]) cube([10, 4, 6]);
            translate([sx, 39, -1]) cube([10, 4, 6]);
        }
    }
}

// ----------------------------------------------------------------------------
// 9. V8.5 Quick-Fold White PETG Center Phone Arch (119 × 71 × 15 mm, 0 supports!)
//    Open-front 90° folding clevis: loosen 2× M3 thumbnuts 1 turn -> entire
//    arch + mast + 4010 hood folds 90° flat forward onto the gantry cheeks
//    (Z <= 224 mm) BEFORE folding the feeder 180° into the basket bay!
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
            // Cheek straddle slot with open-front relief (Z_local > 7.5) for 90° forward fold!
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 9, 7.5])
                cube([6.5, 19, 20], center = true);
            // Front relief bevel lets arch pivot 90° forward around M3 bolt without binding!
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 17, 13.5])
                cube([6.6, 12, 9.0], center = true);
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 10, 7.5]) rotate([0, 90, 0])
                cylinder(d = 3.3, h = 22, center = true);
        }
        // Center M4 tool-free folding pivot
        translate([0, arch_h + 7.5, 7.5]) rotate([0, 90, 0])
            cylinder(d = 4.3, h = 34, center = true);
        for (cy = [22, 38])
            translate([-(CHUTE_W/2 + CHEEK_T + 5), cy, 7.5])
                cylinder(d = 4.0, h = 20, center = true);
    }
}

// ----------------------------------------------------------------------------
// 10. Foldable 142 mm Phone Mast w/ +5° / 0° / -15° / -21° Detents (White PETG)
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
        hull() {
            translate([24, 0, 7.0]) cylinder(d = 8.5, h = 20, center = true);
            translate([arm_len - 24, 0, 7.0]) cylinder(d = 8.5, h = 20, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 11. White PETG Keyed LandscapeRight Phone Sun-Hood + 4010 Fan + Dust Baffle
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
            translate([-22, 10, 5.5]) cube([3.6, 56, 8.0], center = true);
            for (rx = [42, 64])
                translate([rx, 6, 5.5]) cube([2.8, 52, 5.0], center = true);
        }
        translate([-52, 16, -1]) cube([44, 42, 12], center = true);
        translate([14, 8, -1]) cylinder(d = 38.0, h = 14);
        for (fx = [-16, 16])
            for (fy = [-16, 16])
                translate([14 + fx, 8 + fy, -1]) cylinder(d = 3.3, h = 14);
        for (vx = [8, 30, 52])
            translate([vx, hood_h/2 - 9, -1]) cube([14, 5.5, 14], center = true);
        translate([hood_w/2 - 1.4, -4, 14]) cube([10, 20, 16], center = true);
        for (mx = [-12, 12])
            translate([mx, -28, -1]) cylinder(d = 3.3, h = 14);
    }
}

// ============================================================================
// OPTIONAL BOLT-ON ROLL-LIKE-A-DOLLY KIT (Reuses 2 spare Phase 1 608ZZ!)
// ============================================================================
module dolly_wheel_bracket() {
    color("#3f3f46")
    difference() {
        union() {
            cube([60, 40, 5.0]);
            for (fx = [16, 40])
                translate([fx, 10, 5.0])
                    cube([5.0, 22, 22]);
        }
        for (bx = [14, 46])
            for (by = [10, 28])
                translate([bx, by, -1]) cylinder(d = 4.3, h = 8);
        translate([12, 21, 17.5]) rotate([0, 90, 0])
            cylinder(d = 8.2, h = 36);
    }
}

module dolly_wheel_hub() {
    color("#18181b")
    difference() {
        cylinder(d = 50.0, h = 15.0);
        translate([0, 0, -1]) cylinder(d = 22.15, h = 8.2);
        translate([0, 0, 7.8]) cylinder(d = 22.15, h = 8.2);
        translate([0, 0, -1]) cylinder(d = 12.0, h = 18.0);
        for (a = [0 : 60 : 300])
            translate([16.5*cos(a), 16.5*sin(a), -1]) cylinder(d = 7.0, h = 18.0);
    }
}

module dolly_handle_mount() {
    color("#3f3f46")
    difference() {
        union() {
            cube([60, 34, 5.0]);
            translate([30, 17, 5.0]) cylinder(d = 30.0, h = 22.0);
            translate([30, 26, 16.0]) cube([14, 14, 22.0], center = true);
        }
        for (bx = [14, 46])
            for (by = [8, 26])
                translate([bx, by, -1]) cylinder(d = 4.3, h = 8);
        translate([30, 17, -1]) cylinder(d = 20.5, h = 32.0);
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

    translate([POD_X0 + 12, -(POD_Y_IN + 54), POD_Z0 + 56.5]) elec_tray_insert();
    translate([POD_X0 + 104, -(POD_Y_IN + 54), POD_Z0 + 56.5]) elec_tray_insert();

    for (gx = [XBAR_REAR_X, XBAR_FRONT_X])
        translate([gx, 0, 8.0]) basket_cradle_crossbar();

    // V8.5 Open-Frame Front Hinge Towers
    translate([POD_X1, POD_Y_IN, POD_Z0]) front_hinge_tower(true);
    translate([POD_X1, -POD_Y_IN, POD_Z0]) front_hinge_tower(false);

    // V8.5 Folding Feeder Tray + 2× Bolt-On Caster Arches + 2× Hinge Arms
    translate([58.0, 0, POD_Z0]) folding_feeder_tray();
    for (sy = [-1, 1]) {
        translate([140.0, sy > 0 ? 60.0 : -104.0, POD_Z0 + 4.0])
            caster_arch_mount();
        translate([58.0, sy > 0 ? 105.5 : -111.0, POD_Z0])
            rotate([90, 0, 0]) translate([0, 0, -5.5]) feeder_hinge_arm();
    }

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

    %translate([BIN_REAR_X + BASKET_L/2, 0, 14 + BASKET_H/2])
        cube([BASKET_L, BASKET_W, BASKET_H], center = true);
}
else if (PART == "left_pod_5000mah")        side_pod(true);
else if (PART == "right_pod_electronics")   mirror([0, 1, 0]) side_pod(false);
else if (PART == "basket_cradle_crossbar")  basket_cradle_crossbar();
// Hinge towers pre-oriented flat on OUTER face (Y=±POD_W -> Z_bed=0, ZERO supports!)
else if (PART == "front_hinge_tower_left")  translate([0, 0, POD_W]) rotate([-90, 0, 0]) front_hinge_tower(true);
else if (PART == "front_hinge_tower_right") translate([0, 0, POD_W]) rotate([90, 0, 0]) front_hinge_tower(false);
else if (PART == "folding_feeder_tray")     folding_feeder_tray();
// Caster arch pre-oriented ON ITS SIDE (Y=0 -> Z_bed=0, ZERO supports, ZERO bridging!)
else if (PART == "caster_arch_mount")       translate([0, 0, 44]) rotate([-90, 0, 0]) caster_arch_mount();
else if (PART == "feeder_hinge_arm")        feeder_hinge_arm();
else if (PART == "left_battery_latch_lid")  pod_lid(true);
else if (PART == "right_elec_louver_lid")   pod_lid(false);
else if (PART == "elec_tray_insert")        elec_tray_insert();
else if (PART == "phone_arch_u")            phone_arch_u();
else if (PART == "phone_mast_detent")       phone_mast_detent();
else if (PART == "phone_fan_hood_4010")     phone_fan_hood_4010();
else if (PART == "dolly_wheel_bracket")     dolly_wheel_bracket();
else if (PART == "dolly_wheel_hub")         dolly_wheel_hub();
else if (PART == "dolly_handle_mount")      dolly_handle_mount();
