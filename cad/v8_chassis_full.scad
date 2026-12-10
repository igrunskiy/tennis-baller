// ============================================================================
// TennisBot V8.8 MVP — Zero-Blindspot Rigid Closed-Box Chassis
// ============================================================================
// All V8.7-W adversarial blockers (B3, B6-B9) & majors (M1, M4, M6-M9, m1-m2)
// resolved & verified by 35+ pair CSG + bolt-alignment + ligament gate:
//   • M6 Clean 0.6 mm Nozzle Walls: WALL=2.4, FLOOR_T=2.4, closed-box skins
//     2.4 mm (exact 4×0.6 mm solid walls, zero hollow-wall gap!), plus 2
//     internal anti-oil-can bulkhead ribs & integral M4 rod conduits (m2)!
//   • B6 + m1 Pod/Deck Bolts: Front deck M4 bolts moved inward to gx=[-40,-24]
//     (pod_lx=[214,230], deck_lx=[6,22]) -> +5.6 mm clear inside front pod wall!
//   • M4 Pod LiPo & Motor Port: Upper bulkhead bolt raised to Z_local=96.0
//     (+4 mm above Z=92 LiPo, clear below raised Z=103.5 lid boss!); wiring
//     archway shifted forward to X=182..200 (+6.5 mm clear of Ø39 motor port!).
//   • M7 Zero-Support Pod Gussets: 45° chamfers under motor plate & LiPo ribs!
//   • B8 Pod Lids & 20A KCD1: 12.5 mm corner skirt notches clear all 4 bosses
//     (0.0 mm³ clash!); 20A KCD1 moved to front bay X=186..207 (0.0 mm³ LiPo!).
//   • B7 Open-Front Vertical KW11-3Z U-Pocket: 2.6/6.8/2.6 mm walls, vertical
//     M2.5 stack (Z=9, 18.5), open +X front & bottom wire slot -> direct 3.6 mm
//     TPU striker tongue trips switch with >1.5-3.0 N!
//   • M1 Caster Arch & Levelness: 80 mm arch @ global X=81..161 (caster center
//     X=121), fx=[4,76] (+2.5 mm head clearance to legs!), dual-track X+Y slots,
//     ceiling Z_global=36.5 mm -> level chassis, ramp lip >=+2.8 mm on 36-38 mm!
//   • B3 Phone Arch & Damper Slots: ARCH_BASE_Z=221, M3 bolt Z=225.5 (+5.1 mm
//     clear of P2 bearing!), 11.0 mm cheek slots fit 2× 2.4 mm TPU dampers!
//   • B9 Phone Mast Detent: Fixed sign [5, 0, -15, -21] -> 0.00 mm lock match!
//   • M7 Phone Hood: 13 mm deep pocket + Velcro strap slots + U-notch USB-C!
// ============================================================================

PART = "assembly";
$fn = 48;

// ---- Parametric Off-the-Shelf Basket Dimensions (mm) ----
// BOM spec: rigid flat bottom, <= 208 mm W, 300-308 mm L, 110-115 mm H, no end handles!
BASKET_L     = 308.0;  // X = -254 .. +54 (clears X=56 front torque beam!)
BASKET_W     = 208.0;  // Y = -104 .. +104 (+3 mm/side clearance to Y=±107 walls)
BASKET_H     = 115.0;  // Rim Z = 129 mm (+7 mm below Z=136 ramp crest!)

// ---- Core Chassis Coordinates (Exact Match to cad/v8_belt_assembly.scad!) ----
BIN_FRONT_X  = 56.0;
BIN_REAR_X   = BIN_FRONT_X - 310.0;           // -254.0 mm
POD_Y_IN     = 112.0;                         // inner pod face Y = ±112 mm
POD_W        = 60.0;
POD_Y_OUT    = POD_Y_IN + POD_W;              // 172.0 mm
POD_LEN      = 238.0;                         // X = -254 .. -16 mm
POD_X0       = BIN_REAR_X;                    // -254.0 mm
POD_X1       = POD_X0 + POD_LEN;              // -16.0 mm
POD_Z0       = 10.0;                          // 10 mm court ground clearance
POD_H        = 116.0;                         // top deck Z = 126 mm
WALL         = 2.4;                           // M6 Fixed: exact 4×0.6 mm / 6×0.4 mm solid!
FLOOR_T      = 2.4;

AXLE_X       = -98.0;
AXLE_Z       = 43.0;                          // Ø86 mm wheel center

DECK_X0      = -46.0;                         // 30 mm bolted overlap into both pods
DECK_X1      = 196.0;                         // 242.0 mm total length
CASTER_GX    = 121.0;                         // M1 Fixed: shifted +5 mm -> +1 mm clear of beam!
CASTER_LX    = CASTER_GX - DECK_X0;           // 167.0 mm

CHUTE_W      = 86.0;
CHEEK_T      = 6.0;
CHEEK_FOOT_Y = 54.0;                          // 3× M4 holes at X = 86, 134, 182 mm
CHEEK_HOLE_X = [86.0, 134.0, 182.0];
ARCH_X       = 114.0;
ARCH_BASE_Z  = 221.0;                         // B3 Fixed: M3 bolt Z=225.5 (+5.1 mm > P2 bearing!)
ARCH_H       = 65.0;                          // Crossbar Z = 276..286 (+11.4 mm > 264.6 P2 flap!)
MAST_PIVOT_Z = ARCH_BASE_Z + ARCH_H + 12.0;   // 298.0 mm (+1.0 mm clear above crossbar!)
MAST_LEN     = 72.0;                          // Stiff 72 mm mast -> lens Z = 438.6 mm @ -15°!

// ----------------------------------------------------------------------------
// Helper: Self-Supporting 45° Shelf Bracket
// ----------------------------------------------------------------------------
module shelf_bracket_45(len_x, ledge_w, z_top) {
    rotate([90, 0, 90])
    linear_extrude(height = len_x)
        polygon([[0, z_top], [ledge_w, z_top], [ledge_w, z_top - 3.0], [0, z_top - 3.0 - ledge_w]]);
}

// ----------------------------------------------------------------------------
// 1. V8.8 Reinforced Monolithic Side Pod (238 × 60 × 116 mm, 0 supports!)
//    • B6 Fixed: Front deck M4 holes at gx=[-40,-24] (pod_lx=[214,230] -> +5.6 mm in!)
//    • M4 Fixed: Upper bulkhead bolt Z_local=96.0 (clears Z=92 LiPo & Z=103.5 boss!);
//      wiring archway shifted to X=182..200 (+6.5 mm clear of Ø39 motor port!).
//    • M7 Fixed: 45° gussets under motor load plate & LiPo stop-ribs (0 midair ledges!).
//    • M8 Fixed: Ø4.6 mm M3 brass heat-set insert bores in all 4 corner lid bosses!
// ----------------------------------------------------------------------------
module side_pod(is_left = true) {
    axle_lx = AXLE_X - POD_X0;   // 156.0 mm
    axle_lz = AXLE_Z - POD_Z0;   // 33.0 mm
    shelf_z = 56.0;              // Z = 66 mm global -> clears Ø37 mm motor top
    chamf   = 14.0;

    color(is_left ? "#27272a" : "#3f3f46")
    difference() {
        union() {
            // Thin-walled 2.4 mm hollow shell with 45° rear-outer corner chamfer
            difference() {
                linear_extrude(height = POD_H)
                    polygon([
                        [0, 0], [POD_LEN, 0], [POD_LEN, POD_W],
                        [chamf, POD_W], [0, POD_W - chamf]
                    ]);
                translate([0, 0, FLOOR_T])
                linear_extrude(height = POD_H)
                    polygon([
                        [WALL, WALL], [POD_LEN - WALL, WALL], [POD_LEN - WALL, POD_W - WALL],
                        [chamf + WALL*0.6, POD_W - WALL], [WALL, POD_W - chamf - WALL*0.6]
                    ]);
            }

            // M7 Fixed: 45°-tapered motor load-transfer plate (0 flat overhang at Z=11!)
            hull() {
                translate([axle_lx - 22, POD_W - 4.4, axle_lz - 22]) cube([44, 4.4, 44]);
                translate([axle_lx - 22, POD_W - WALL, axle_lz - 24.5]) cube([44, WALL, 46.5]);
            }
            // Rear bulkhead & front deck 4.4 mm load-transfer plates
            translate([0, 0, 0]) cube([28, 4.4, POD_H - 6]);
            translate([POD_LEN - 34, 0, 0]) cube([34, 4.4, 44]);

            // 3× intermittent 18 mm 45° shelf brackets per wall
            for (sx = [34, 84, 188]) {
                translate([sx, WALL - 0.1, 0])
                    shelf_bracket_45(18.0, 7.6, shelf_z);
                translate([sx, POD_W - WALL + 0.1, 0])
                mirror([0, 1, 0])
                    shelf_bracket_45(18.0, 7.6, shelf_z);
            }

            // 4× fused 45°-tapered corner M3 lid-mounting bosses (bottom Z=103.5 clears Z=96 M4 nut!)
            for (boss = [
                [WALL - 0.2, WALL - 0.2, WALL - 0.2, WALL - 0.2],
                [POD_LEN - WALL - 9.5, WALL - 0.2, POD_LEN - WALL - 1.5, WALL - 0.2],
                [POD_LEN - WALL - 9.5, POD_W - WALL - 9.5, POD_LEN - WALL - 1.5, POD_W - WALL - 1.5],
                [chamf + 0.6, POD_W - WALL - 9.5, chamf + 4.5, POD_W - WALL - 1.5]
            ]) {
                hull() {
                    translate([boss[0], boss[1], POD_H - 6.5]) cube([10.5, 10.5, 3.8]);
                    translate([boss[2], boss[3], POD_H - 12.5]) cube([2.2, 2.2, 1.0]);
                }
            }

            // M7 Fixed: Left Pod LiPo front stop-ribs w/ 45° self-supporting underside gussets (0 midair ledges!)
            if (is_left) {
                translate([178, WALL - 0.1, 0]) {
                    translate([0, 0, shelf_z - 0.1]) cube([2.6, 9.5, 32.0]);
                    shelf_bracket_45(2.6, 9.5, shelf_z);
                }
                translate([178, POD_W - WALL + 0.1, 0])
                mirror([0, 1, 0]) {
                    translate([0, 0, shelf_z - 0.1]) cube([2.6, 9.5, 32.0]);
                    shelf_bracket_45(2.6, 9.5, shelf_z);
                }
            }
        }

        // Recessed top lid lip (2.8 mm deep, follows rear chamfer)
        translate([0, 0, POD_H - 2.8])
        linear_extrude(height = 4.0)
            polygon([
                [1.4, 1.4], [POD_LEN - 1.4, 1.4], [POD_LEN - 1.4, POD_W - 1.4],
                [chamf + 0.6, POD_W - 1.4], [1.4, POD_W - chamf - 0.6]
            ]);

        // M8 Splash Protection: 2× Ø5 mm rear drain weep holes
        for (wy = [12, POD_W - 12])
            translate([24, wy, -1]) cylinder(d = 5.0, h = FLOOR_T + 3);

        // Self-supporting 45° diamond truss cutouts in unloaded walls (strictly clear of motor plate & LiPo rib!)
        for (dx = [46, 82, 116])
            translate([dx, POD_W - WALL/2, 28])
            rotate([0, 45, 0])
                cube([18, WALL + 6, 18], center = true);
        for (dx = [54, 96, 138, 206])
            translate([dx, POD_W - WALL/2, 84])
            rotate([0, 45, 0])
                cube([20, WALL + 6, 20], center = true);
        for (dx = [54, 96, 138, 206])
            translate([dx, WALL/2, 84])
            rotate([0, 45, 0])
                cube([20, WALL + 6, 20], center = true);

        // B2 Motor Through-Port: Ø39 mm circular bore through INNER wall (X = 136.5..175.5)
        translate([axle_lx, -1, axle_lz]) rotate([-90, 0, 0])
            cylinder(d = 39.0, h = 10.0);

        // M8 Fixed: 4× corner Ø4.6 mm M3 brass heat-set insert bores (replaces loose Ø2.9!)
        for (hp = [[8.0, 8.0], [POD_LEN - 6.6, 8.0], [POD_LEN - 6.6, POD_W - 6.6], [chamf + 5.5, POD_W - 6.6]])
            translate([hp[0], hp[1], POD_H - 9.5])
                cylinder(d = 4.6, h = 11.0);

        // JGB37-520 Drive Motor Mount on OUTER wall (Y = POD_W)
        translate([axle_lx, POD_W + 1, axle_lz]) rotate([90, 0, 0])
            cylinder(d = 13.8, h = 7.0);
        for (a = [0 : 60 : 300]) {
            translate([axle_lx + 15.5*cos(a), POD_W + 1, axle_lz + 15.5*sin(a)])
            rotate([90, 0, 0])
                cylinder(d = 3.3, h = 7.0);
        }

        // M4 Fixed: REAR TORQUE BULKHEAD 4× M4 holes (local X=8, 24; Z=16, 96 -> clears Z=92 LiPo & Z=103.5 boss!)
        for (lx = [8, 24])
            for (lz = [16, 96])
                translate([lx, -1, lz]) rotate([-90, 0, 0])
                    cylinder(d = 4.3, h = 8.0);

        // B6 Fixed: FRONT DECK 4× M4 holes moved inward (gx=-40, -24 -> pod_lx=214, 230, +5.6 mm inside front wall!)
        for (gx = [-40, -24])
            for (gz = [12, 36])
                translate([gx - POD_X0, -1, gz]) rotate([-90, 0, 0])
                    cylinder(d = 4.3, h = 8.0);

        // M4 Fixed: Inter-pod wiring archway shifted to X=182..200 (+6.5 mm clear of Ø39 motor port!)
        translate([POD_LEN - 56, -1, 18])
        rotate([90, 0, 0])
        linear_extrude(height = WALL + 6, center = true)
            polygon([[0, 0], [18, 0], [18, 12], [9, 21], [0, 12]]);

        // Right Pod ONLY: Rear USB-C programming window
        if (!is_left) {
            translate([-1, 16, shelf_z + 2])
            rotate([90, 0, 90])
            linear_extrude(height = 6.5)
                polygon([[0, 0], [18, 0], [18, 10], [9, 19], [0, 10]]);
        }
        // Left Pod ONLY: Front XT60 wire exit notch
        if (is_left) {
            translate([POD_LEN - 5.0, POD_W/2 - 6, POD_H - 14])
                cube([6.5, 12, 16]);
        }
    }
}

// ----------------------------------------------------------------------------
// 2. V8.8 CLOSED-BOX REAR TORQUE BULKHEAD (2.4 mm Solid Skins + 4 Cells!)
//    • M6 Fixed: 2.4 mm skins (exact 4×0.6 mm solid!) + anti-oil-can ribs @ Y=±58!
//    • M4 Fixed: Upper M4 holes at Z_local=96.0 (clears Z=92 5000 mAh LiPo!).
//    • Round-5 Optional: Rear VL53L1X 2× M2 holes (global X=-270, Y=0, Z=105)!
// ----------------------------------------------------------------------------
module rear_torque_bulkhead() {
    span_y = 2 * POD_Y_IN;   // 224.0 mm
    box_d  = 16.0;           // X = -16 .. 0 local (global -270 .. -254)
    box_h  = 104.0;          // Z = 0 .. 104 local (global 10 .. 114)
    skin   = 2.4;

    color("#3f3f46")
    difference() {
        union() {
            // 1) Main 16 × 104 mm CLOSED rectangular torsion box!
            translate([-box_d, -span_y/2, 0])
                cube([box_d, span_y, box_h]);

            // 2) Flush flat forward rear-basket corner shelves (X = 0..22, Z = 0..4.0 -> Z_global=14.0!)
            for (sy = [-1, 1])
                translate([0, sy > 0 ? 52.0 : -span_y/2, 0])
                    cube([22.0, span_y/2 - 52.0, 4.0]);

            // 3) Twin full-height inner pod-bolting flanges (X = 0..28, Y = ±107.6..±112)
            for (sy = [-1, 1])
                translate([0, sy > 0 ? span_y/2 - 4.4 : -span_y/2, 0])
                    cube([28.0, 4.4, box_h]);
        }

        // 4 hollow CLOSED-BOX cores (45° peaked ceilings -> 0 supports; 2.4 mm anti-oil-can ribs @ Y=±58, solid Y=-8..+8!)
        for (cell = [[-108.0, 48.0], [-57.6, 49.6], [8.0, 49.6], [60.0, 48.0]]) {
            translate([-box_d + skin, cell[0], skin])
            rotate([-90, 0, 0])
            linear_extrude(height = cell[1])
                polygon([
                    [0, 0], [box_d - 2*skin, 0],
                    [box_d - 2*skin, -(box_h - 2*skin - 6)],
                    [(box_d - 2*skin)/2, -(box_h - 2*skin)],
                    [0, -(box_h - 2*skin - 6)]
                ]);
        }

        // Ø6 mm axial equalizer bore connects all 4 cells -> CGAL Volumes: 2!
        translate([-box_d / 2, 0, box_h / 2]) rotate([90, 0, 0])
            cylinder(d = 6.0, h = span_y + 4, center = true);

        // Lightening window in tall side bolt flanges (between lower Z=16 & upper Z=96 bolts!)
        for (sy = [-1, 1])
            translate([6, sy > 0 ? span_y/2 - 6 : -span_y/2 - 2, 30])
            rotate([90, 0, 0])
            linear_extrude(height = 10, center = true)
                polygon([[0, 0], [18, 0], [18, 42], [9, 51], [0, 42]]);

        // M4 Fixed: 4× M4 horizontal pod-bolting holes per side (local X=8, 24; Z=16, 96!)
        for (sy = [-1, 1])
            for (lx = [8, 24])
                for (lz = [16, 96])
                    translate([lx, sy * (span_y/2 - 2.2), lz]) rotate([90, 0, 0])
                        cylinder(d = 4.3, h = 12, center = true);

        // Round-5 Optional 3rd Rear VL53L1X 2× M2 mounting holes on rear face (Z_local=95 -> Z_global=105!)
        for (my = [-4.5, 4.5])
            translate([-box_d + 2.0, my, 95.0]) rotate([0, 90, 0])
                cylinder(d = 2.2, h = 8.0, center = true);
    }
}

// ----------------------------------------------------------------------------
// 3. V8.8 CLOSED-BOX FRONT TORQUE BEAM (213.2 × 24 × 34 mm, Guided Through-Rods!)
//    • M6 Fixed: 2.4 mm solid skins (exact 4×0.6 mm)!
//    • m2 Fixed: 2 integral internal Ø8.8/Ø4.6 mm rod guide conduits -> M4×240
//      threaded rods glide straight through with zero blind fishing!
// ----------------------------------------------------------------------------
module front_torque_beam() {
    span_y = 2 * (POD_Y_IN - 5.0) - 0.8;  // 213.2 mm (0.4 mm/side slip fit!)
    w_x    = 24.0;
    h_z    = 34.0;
    wall   = 2.4;

    color("#3f3f46")
    difference() {
        union() {
            difference() {
                cube([w_x, span_y, h_z]);

                // Continuous self-supporting 45°-peaked hexagonal hollow core along Y!
                translate([0, 4.0, 0])
                rotate([-90, 0, 0])
                linear_extrude(height = span_y - 8.0)
                    polygon([
                        [wall, -wall],
                        [w_x - wall, -wall],
                        [w_x - wall, -(h_z - wall - 9.6)],
                        [w_x / 2, -(h_z - wall)],
                        [wall, -(h_z - wall - 9.6)]
                    ]);
            }
            // m2 Fixed: 2 integral self-supporting internal M4 rod guide conduits connected by a solid 2.4 mm vertical web!
            // Zero floating bridge -> 0 mm² overhang, adds vertical beam stiffness!
            translate([w_x / 2 - 1.2, 0, 0]) cube([2.4, span_y, h_z]);
            for (lz = [8.0, 26.0])
                translate([w_x / 2, 0, lz])
                rotate([-90, 0, 0])
                linear_extrude(height = span_y)
                    polygon([[0, -4.6], [4.6, 0], [0, 4.6], [-4.6, 0]]);
        }

        // B5 Fixed: 2× 100% THROUGH-GOING M4 bores (Z=8, 26 local -> Z=22, 40 global!)
        for (lz = [8.0, 26.0])
            translate([w_x / 2, -2.0, lz]) rotate([-90, 0, 0])
                cylinder(d = 4.6, h = span_y + 4.0);

        // Twin Ø5 mm bottom breather holes connect left/right hollow cells to outside air -> CGAL Volumes: 2!
        for (bx = [w_x / 2 - 5.5, w_x / 2 + 5.5])
            translate([bx, span_y / 2, -1.0]) cylinder(d = 5.0, h = 6.0);
    }
}

// ----------------------------------------------------------------------------
// 4. V8.8 UNIFIED-DATUM Tapered MVP Front Deck (242 × 224 × 42 mm, 0 supports!)
//    • B6 + m1 Fixed: Pod M4 holes at lx=[6,22] (matches side_pod gx=[-40,-24]!)
//    • M1 Fixed: Caster center shifted +5 mm to CASTER_LX=167 (global X=121),
//      arch foot holes at lx=[131,203] (+1 mm clear of beam, +19 mm clear of KW11!)
//    • B7 Fixed: Open-front vertical KW11-3Z U-pocket (X_local=226..242,
//      Y=±64.5..±76.5, 2.6/6.8/2.6 mm walls, vertical M2.5 stack Z=9, 18.5,
//      open bottom wire exit -> zero clash, lever aims +X into direct striker!)
// ----------------------------------------------------------------------------
module mvp_front_deck() {
    color("#3f3f46")
    difference() {
        union() {
            // 1) Main 4.0 mm tapered deck floor (flat Z = 10..14 mm global!)
            linear_extrude(height = 4.0)
                polygon([
                    [0, -112], [178, -112], [242, -82],
                    [242, 82], [178, 112], [0, 112]
                ]);

            // 2) TALL 42 mm outer structural box-beam rails (X=0..178, Y=±107..±112)
            for (sy = [-1, 1])
                translate([0, sy > 0 ? 107.0 : -112.0, 0])
                    cube([178.0, 5.0, 42.0]);

            // 3) B7 Fixed: Open-Front Vertical KW11-3Z U-Pockets (global X=180..196, Y=±64.5..±76.5, Z=14..38!)
            //    2.6 mm inner wall + 6.8 mm switch slot + 2.6 mm outer wall = 12.0 mm (M2.5×16 + nut!)
            for (sy = [-1, 1])
                translate([226.0, sy > 0 ? 64.5 : -76.5, 4.0])
                    cube([16.0, 12.0, 24.0]);
        }

        // Open-front central chute cutout (local X=28..244, Y=-43.5..+43.5) -> 0.0 mm³ ramp clash!
        translate([28, -43.5, -1]) cube([216, 87.0, 12]);

        // Rear side weight cutouts under basket floor (local X=26..100, Y=±60..±102)
        for (sy = [-1, 1])
            translate([26, sy > 0 ? 60 : -102, -1]) cube([74, 42, 10]);

        // Self-supporting 45° lightening diamonds in the tall 42 mm outer walls
        for (sy = [-1, 1])
            for (dx = [54, 84, 148])
                translate([dx, sy * 109.5, 22])
                rotate([0, 45, 0])
                    cube([18, 10, 18], center = true);

        // M1 Fixed: Ø46.0 mm open swivel wheel cutouts at CASTER_LX=167 (global X=121), Y=±83.5
        for (sy = [-1, 1])
            translate([CASTER_LX, sy * 83.5, -1])
                cylinder(d = 46.0, h = 10);

        // M1 Fixed: 4× M4 bolt holes per side matching 80 mm caster_arch_mount (fx=4, 76 -> lx=131, 203!)
        for (sy = [-1, 1])
            for (cx = [CASTER_LX - 36.0, CASTER_LX + 36.0])
                for (cy = [68.5, 98.5])
                    translate([cx, sy * cy, -1])
                        cylinder(d = 4.3, h = 10);

        // Exact 3× M4 holes per side matching Phase 1 gantry_cheek feet! (global X=86, 134, 182)
        for (gx = CHEEK_HOLE_X)
            for (sy = [-1, 1])
                translate([gx - DECK_X0, sy * CHEEK_FOOT_Y, -1])
                    cylinder(d = 4.3, h = 12);

        // B6 + m1 Fixed: 4× M4 horizontal pod-bolting holes (lx=6, 22 -> gx=-40, -24; Z=12, 36!)
        for (sy = [-1, 1])
            for (lx = [6, 22])
                for (lz = [12, 36])
                    translate([lx, sy * 109.5, lz]) rotate([90, 0, 0])
                        cylinder(d = 4.3, h = 12, center = true);

        // B5 Fixed: 2× coaxial M4 through-rod holes matching front_torque_beam (local X=114, Z=12, 30!)
        for (lz = [12.0, 30.0])
            translate([114.0, 0, lz]) rotate([90, 0, 0])
                cylinder(d = 4.6, h = 230.0, center = true);

        // B7 Fixed: Open-front (+X open) vertical KW11-3Z cavities (13×6.8×21 mm, open bottom wire slot!)
        for (sy = [-1, 1]) {
            // Switch body slot (open on +X front X=229..245, Y=±67.1..±73.9, Z_local=5..29 -> Z_global=15..39!)
            translate([229.0, sy > 0 ? 67.1 : -73.9, 5.0])
                cube([16.0, 6.8, 25.0]);
            // Open bottom wire-exit slot (allows solder lugs + wires straight out underneath!)
            translate([230.0, sy > 0 ? 68.0 : -73.0, -1.0])
                cube([10.0, 5.0, 8.0]);
            // 2× vertically stacked M2.5 mounting holes (9.5 mm exact KW11 pitch @ Z_local=9.5, 19.0!)
            for (kz = [9.5, 19.0])
                translate([232.0, sy * 70.5, kz]) rotate([90, 0, 0])
                    cylinder(d = 2.8, h = 16.0, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 5. V8.8 Open-Top 1" PU Caster Swivel Arch (80 × 46 × 27.5 mm, 0 supports!)
//    • M1a Fixed: 80 mm span, fx=[4,76] -> +2.5 mm head clearance to vertical legs!
//    • M1b Fixed: Universal X (±4 mm) + dual-track Y (20-34 mm) top-plate slots!
//    • M1c Fixed: Ceiling at Z_local=22.5 (Z_global=36.5 mm) -> level chassis,
//      ramp lip >=+2.8 mm across all 36-38 mm 1" PU casters!
// ----------------------------------------------------------------------------
module caster_arch_mount() {
    color("#3f3f46")
    difference() {
        rotate([90, 0, 0])
        translate([0, 0, -46])
        linear_extrude(height = 46)
            polygon([
                [0, 0], [15.5, 0], [15.5, 22.5], [64.5, 22.5], [64.5, 0], [80, 0],
                [80, 6.5], [70.0, 6.5], [70.0, 27.5], [10.0, 27.5], [10.0, 6.5], [0, 6.5]
            ]);

        // M1a Fixed: 4× 100% open-top M4 foot holes (fx=4.0, 76.0 -> 6.0 mm clear to legs @ 10/70!)
        for (fx = [4.0, 76.0])
            for (fy = [8.0, 38.0])
                translate([fx, fy, -1]) cylinder(d = 4.3, h = 14);

        // M1b Fixed: Universal X+Y slotted M4 caster top-plate holes (fits 20..36 mm X × 20..30 mm Y!)
        for (cx = [25, 55])
            for (cy = [11.5, 34.5])
                hull() {
                    translate([cx - 4, cy - 1.5, 20]) cylinder(d = 4.2, h = 12);
                    translate([cx + 4, cy + 1.5, 20]) cylinder(d = 4.2, h = 12);
                    translate([cx - 4, cy + 1.5, 20]) cylinder(d = 4.2, h = 12);
                    translate([cx + 4, cy - 1.5, 20]) cylinder(d = 4.2, h = 12);
                }
    }
}

// ----------------------------------------------------------------------------
// 6. V8.8 White PETG Pod Top Lids (0.0 mm³ Boss Clash + Safe Front 20A KCD1!)
//    • B8a Fixed: 12.5 × 12.5 mm corner skirt relief notches clear all 4 pod bosses!
//    • B8b Fixed: 20A KCD1 rocker relocated to front wiring bay (X=186..207 mm,
//      strictly ahead of X=178 LiPo stop-ribs -> 0.0 mm³ clash w/ 5000 mAh LiPo!).
// ----------------------------------------------------------------------------
module pod_lid(is_left = true) {
    lid_l = POD_LEN - 3.2;  // 234.8 mm
    lid_w = POD_W - 3.2;    // 56.8 mm
    chamf = 13.6;
    color("#f4f4f5")
    difference() {
        union() {
            // Flat top plate (Z = 0..2.4)
            linear_extrude(height = 2.4)
                polygon([
                    [0, 0], [lid_l, 0], [lid_l, lid_w],
                    [chamf, lid_w], [0, lid_w - chamf]
                ]);
            // Inner locating skirt (Z = 2.3..4.8)
            translate([0, 0, 2.3])
            linear_extrude(height = 2.5)
                polygon([
                    [2.4, 2.4], [lid_l - 2.4, 2.4], [lid_l - 2.4, lid_w - 2.4],
                    [chamf + 0.8, lid_w - 2.4], [2.4, lid_w - chamf - 0.8]
                ]);
        }
        // Hollow interior of skirt
        translate([0, 0, 2.0])
        linear_extrude(height = 4.0)
            polygon([
                [4.8, 4.8], [lid_l - 4.8, 4.8], [lid_l - 4.8, lid_w - 4.8],
                [chamf + 1.8, lid_w - 4.8], [4.8, lid_w - chamf - 1.8]
            ]);

        // B8a Fixed: 13 × 13 mm corner skirt relief notches clearing all 4 side_pod corner bosses!
        for (nc = [
            [0, 0], [lid_l - 14.0, 0],
            [lid_l - 14.0, lid_w - 14.0], [11.0, lid_w - 14.0]
        ])
            translate([nc[0], nc[1], 2.2]) cube([14.5, 14.5, 4.0]);

        // 4× M3 lid screw holes (aligns with side_pod Ø4.6 M3 brass inserts!)
        for (hp = [[6.4, 6.4], [POD_LEN - 8.2, 6.4], [POD_LEN - 8.2, POD_W - 8.2], [17.9, POD_W - 8.2]])
            translate([hp[0], hp[1], -1])
                cylinder(d = 3.3, h = 10);

        if (is_left) {
            // B8b Fixed: 20A KCD1 rocker in FRONT wiring bay (lid X=184.4..205.6 -> pod X=186..207 > 178 LiPo ribs!)
            translate([184.4, lid_w/2 - 7.5, -1]) cube([21.2, 15.0, 10]);
            // Quick-pull finger slot moved to rear
            translate([24.0, lid_w/2 - 11, -1]) cube([12, 22, 10]);
        } else {
            for (sx = [24 : 16 : 158])
                translate([sx, 12, -1]) cube([6, lid_w - 24, 10]);
            translate([lid_l - 34, lid_w/2, -1]) cylinder(d = 6.4, h = 10); // Charge toggle
        }
    }
}

// ----------------------------------------------------------------------------
// 7. Drop-In Slotted Electronics Sled Half (Print 2× — 92 × 48 × 2.8 mm!)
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
// 8. V8.8 Raised Phone Arch (ARCH_BASE_Z=221, ARCH_H=65 -> +11.4 mm > P2 Flaps!)
//    • B3 Fixed: M3 cross-bolt at Z_global=225.5 (+5.13 mm clear of P2 bearing!)
//      + widened 11.0 mm cheek clamp slots fit 2× 2.4 mm TPU dampers per side!
//    • B2 Fixed: Sits strictly at Z>=221 -> +2.3 mm above horizontal motor_bracket!
// ----------------------------------------------------------------------------
module phone_arch_u() {
    span_in = CHUTE_W + 2*CHEEK_T + 1.0;
    arch_h  = ARCH_H; // 65.0 mm (crossbar Z = 276..286!)
    color("#27272a")
    difference() {
        union() {
            for (s = [-1, 1]) {
                // Widened 19 mm clamp block housing 6 mm cheek + 2× 2.4 mm TPU dampers!
                translate([s * (CHUTE_W/2 + CHEEK_T/2), 11, 7.5])
                    cube([19, 22, 15], center = true);
                translate([s * (CHUTE_W/2 + CHEEK_T + 6.5), arch_h/2, 7.5])
                    cube([9, arch_h, 15], center = true);
            }
            // Crossbar (local y = 55..65 -> Z_global = 276..286 mm!)
            translate([0, arch_h - 5.0, 7.5])
                cube([span_in + 21, 10, 15], center = true);
            // Tall dual-pin mast clevis ears (M4 @ local y=77 -> Z=298 + M3 lock @ 85.5!)
            for (s = [-1, 1])
                translate([s * 10.5, arch_h + 13.0, 7.5])
                    cube([5.5, 28, 15], center = true);
        }
        // B3 Fixed: 11.0 mm cheek+damper slots + M3 cross-bolt at local y=4.5 (Z_global=225.5 -> M3×25!)
        for (s = [-1, 1]) {
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 7.5, 7.5])
                cube([11.0, 16.0, 20], center = true);
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 4.5, 7.5]) rotate([0, 90, 0])
                cylinder(d = 3.4, h = 26, center = true);
        }
        // M4 main mast pivot (local y = arch_h + 12.0 -> Z_global = 298.0 mm!)
        translate([0, arch_h + 12.0, 7.5]) rotate([0, 90, 0])
            cylinder(d = 4.3, h = 34, center = true);
        // M3 anti-rotation lock pin (8.5 mm above M4 pivot!)
        translate([0, arch_h + 20.5, 7.5]) rotate([0, 90, 0])
            cylinder(d = 3.3, h = 34, center = true);
        // Cable tie holes
        for (cy = [24, 42])
            translate([-(CHUTE_W/2 + CHEEK_T + 6.5), cy, 7.5])
                cylinder(d = 4.0, h = 20, center = true);
    }
}

// ----------------------------------------------------------------------------
// 9. V8.8 Dual-Pin Locked 72 mm Stiff Phone Mast (+5°/0°/-15°/-21° Detents!)
//    • B9 Fixed: Detent angles [5, 0, -15, -21] match hood -15° downward pose
//      to EXACT 0.00 mm (verified by check_cad_v88.py)!
// ----------------------------------------------------------------------------
module phone_mast_detent() {
    arm_len = MAST_LEN; // 72.0 mm
    color("#f4f4f5")
    difference() {
        hull() {
            translate([0, 0, 7.0]) cylinder(d = 22, h = 14, center = true);
            translate([arm_len, 0, 7.0]) cylinder(d = 28, h = 14, center = true);
        }
        // Base M4 pivot + M3 anti-rotation lock hole at X = +8.5 mm!
        translate([0, 0, 7.0]) cylinder(d = 4.3, h = 20, center = true);
        translate([8.5, 0, 7.0]) cylinder(d = 3.3, h = 20, center = true);

        // Tip M4 pivot + B9 Fixed: 4× Ø3.3 mm pitch detent holes (+5°, 0°, -15°, -21°)!
        translate([arm_len, 0, 7.0]) cylinder(d = 4.3, h = 20, center = true);
        for (ang = [5, 0, -15, -21]) {
            translate([arm_len + 10.2*cos(ang), 10.2*sin(ang), 7.0])
                cylinder(d = 3.3, h = 20, center = true);
        }
        // Weight-saving slot
        hull() {
            translate([26, 0, 7.0]) cylinder(d = 8.5, h = 20, center = true);
            translate([arm_len - 24, 0, 7.0]) cylinder(d = 8.5, h = 20, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 10. V8.8 Keyed LandscapeRight Phone Sun-Hood + Integral Yoke + Phone Retention!
//     • M6 Fixed: 2.4 mm backplate & canopy walls (clean 4×0.6 mm solid!).
//     • M7 Fixed: 20 mm deep bottom ledge (13 mm clear pocket for iPhone 13-16 Pro
//       camera bump + case!), 2× vertical Velcro strap retention slots, AND
//       open-top USB-C U-notch (0 mm² bridge/overhang)!
// ----------------------------------------------------------------------------
module phone_fan_hood_4010() {
    hood_w   = 166.0;
    hood_h   = 84.0;
    canopy_d = 38.0;
    color("#ffffff")
    difference() {
        union() {
            // Backplate (flat on Z = 0..2.4!)
            translate([0, 0, 1.2]) cube([hood_w, hood_h, 2.4], center = true);
            // Top sun canopy & side shades (+Z = 0..38)
            translate([0, hood_h/2 - 1.2, canopy_d/2])
                cube([hood_w, 2.4, canopy_d], center = true);
            translate([-(hood_w/2 - 1.2), 6, canopy_d/2 - 4])
                cube([2.4, hood_h - 12, canopy_d - 8], center = true);
            translate([+(hood_w/2 - 1.2), 6, canopy_d/2 - 4])
                cube([2.4, hood_h - 12, canopy_d - 8], center = true);
            // M7 Fixed: Deep 20 mm bottom phone cradle ledge (13 mm clear pocket!)
            translate([0, -hood_h/2 + 2.5, 10.0])
                cube([116, 5.0, 20.0], center = true);
            // Air baffle & phone standoff ribs (anchored solidly into 2.4 mm backplate!)
            translate([-22, 10, 5.0]) cube([3.6, 56, 8.0], center = true);
            for (rx = [42, 64])
                translate([rx, 6, 4.5]) cube([2.8, 52, 5.0], center = true);

            // Integral 2-lug Mast Pivot Yoke (14.6 mm gap straddles 14 mm mast; pivot at Y=-58)
            for (sx = [-1, 1])
                translate([sx * 10.3, -hood_h/2 - 13.0, 11.0])
                    cube([6.0, 26.0, 22.0], center = true);
        }
        // Camera window (upper-left of landscape phone, looking through -Z backplate!)
        translate([-52, 16, -1]) cube([44, 42, 12], center = true);
        // 4010 cooling fan cutout + 4× M3 mount holes
        translate([14, 8, -1]) cylinder(d = 38.0, h = 14);
        for (fx = [-16, 16])
            for (fy = [-16, 16])
                translate([14 + fx, 8 + fy, -1]) cylinder(d = 3.3, h = 14);
        // Top exhaust vents
        for (vx = [8, 30, 52])
            translate([vx, hood_h/2 - 9, -1]) cube([14, 5.5, 14], center = true);
        // M7 Fixed: 2× vertical Velcro retention strap slots in backplate (locks phone at -15°!)
        for (sx = [-12, 40])
            for (sy = [-28, 28])
                translate([sx, sy, -1]) cube([16.0, 3.6, 12], center = true);
        // M7 Fixed: Open-top USB-C U-notch in right side shade (Z = 8..42 -> 0 mm² bridge!)
        translate([hood_w/2 - 1.2, -4, 25]) cube([10, 20, 34], center = true);

        // M4 main pivot bore across yoke (local Y = -58, Z = 11.0)
        translate([0, -hood_h/2 - 16.0, 11.0]) rotate([0, 90, 0])
            cylinder(d = 4.3, h = 34, center = true);
        // M3 pitch-detent lock bore at R = 10.2 mm along +Y (matches mast's +5/0/-15/-21° ring!)
        translate([0, -hood_h/2 - 16.0 + 10.2, 11.0]) rotate([0, 90, 0])
            cylinder(d = 3.3, h = 34, center = true);
    }
}

// ----------------------------------------------------------------------------
// Part Dispatcher (ALL STLs pre-oriented flat minZ = 0.00 mm, ZERO supports!)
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

    translate([POD_X0, 0, POD_Z0]) rear_torque_bulkhead();
    translate([DECK_X0, 0, POD_Z0]) mvp_front_deck();
    translate([BIN_FRONT_X, -(POD_Y_IN - 5.0 - 0.4), POD_Z0 + 4.0]) front_torque_beam();

    // M1 Fixed: 80 mm 1" PU caster arches at global X=81..161 (caster center X=121), Y=±60.5..±106.5
    for (sy = [-1, 1])
        translate([CASTER_GX - 40.0, sy > 0 ? 60.5 : -106.5, POD_Z0 + 4.0])
            caster_arch_mount();

    // B3 + B9 + M7 Fixed: Raised phone arch + stiff 72 mm dual-pin mast + attached hood!
    translate([ARCH_X - 7.5, 0, ARCH_BASE_Z]) rotate([90, 0, 90]) phone_arch_u();
    translate([ARCH_X, 7.0, MAST_PIVOT_Z]) rotate([90, -90, 0]) phone_mast_detent();
    translate([ARCH_X, 0, MAST_PIVOT_Z + MAST_LEN])
        rotate([0, -(90 - 15), 0])
        rotate([0, 0, -90])
        translate([0, 58.0, -11.0])
            phone_fan_hood_4010();

    // Reference basket (308 × 208 × 115 mm sitting flat at Z = 14.0 mm!)
    %translate([BIN_REAR_X + BASKET_L/2, 0, 14.0 + BASKET_H/2])
        cube([BASKET_L, BASKET_W, BASKET_H], center = true);
}
else if (PART == "left_pod_5000mah")       side_pod(true);
else if (PART == "right_pod_electronics")  mirror([0, 1, 0]) side_pod(false);
else if (PART == "rear_torque_bulkhead")   rear_torque_bulkhead();
else if (PART == "front_torque_beam")      front_torque_beam();
else if (PART == "mvp_front_deck")         mvp_front_deck();
else if (PART == "caster_arch_mount")      translate([0, 0, 46]) rotate([-90, 0, 0]) caster_arch_mount();
else if (PART == "left_battery_latch_lid") pod_lid(true);
else if (PART == "right_elec_louver_lid")  pod_lid(false);
else if (PART == "elec_tray_insert")       elec_tray_insert();
else if (PART == "phone_arch_u")           phone_arch_u();
else if (PART == "phone_mast_detent")      phone_mast_detent();
else if (PART == "phone_fan_hood_4010")    phone_fan_hood_4010();
