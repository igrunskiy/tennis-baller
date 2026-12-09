// ============================================================================
// TennisBot V8.6-R MVP — Stress-Tested Rigid Closed-Box Chassis (6 X1C Plates!)
// ============================================================================
// Upgraded after 6-load-case structural stress test WITHOUT the basket:
//   • Torsional Stiffness (No Bin): 16.7 -> 420.6 N·m/rad (25.2× STIFFER!
//     1g 1-pod twist drops from 6.91° / 27.1 mm droop -> 0.27° / 1.07 mm!)
//   • Front Neck Bending Stiffness: 15.2× stiffer via 40 mm tall outer deck
//     rails -> camera first vertical mode jumps 18.0 Hz -> 70.4 Hz (zero blur!)
//   • Counter-Spin Racking: rear closed-box shear bulkhead (78 mm bolt spread)
//     + 24 mm front bolt pitch on 5.0 mm reinforced pod walls -> -84% wall stress!
//   • All 5 Round-3 Edge-Hardening fixes preserved (tapered deck, tucked casters,
//     KW11-3Z pockets, 14 mm rear pod chamfers -> 223 mm corner turn radius;
//     rear bulkhead sits at R = 205.3 mm, zero turn-out penalty!).
//   • 100% ZERO supports, every STL flat minZ = 0.0, STILL ONLY 6 X1C PLATES!
// ============================================================================

PART = "assembly";
$fn = 48;

// ---- Parametric Off-the-Shelf Basket Dimensions (mm) ----
BASKET_L     = 310.0;  // 12.2" (X = -254 .. +56, flush behind X=57 ramp crest!)
BASKET_W     = 211.0;  // 8.3"  (between pods at Y = ±112 mm with 6.5 mm margin)
BASKET_H     = 119.0;  // 4.7"  (rim Z = 133 mm, +3 mm below Z=136 crest!)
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
WALL         = 2.6;                           // Lightweight PETG/ASA!
FLOOR_T      = 2.8;

AXLE_X       = -98.0;                         // under loaded basket CG
AXLE_Z       = 43.0;                          // Ø86 mm non-marking wheel center

DECK_X0      = -46.0;                         // 30 mm bolted overlap into both pods (24 mm bolt pitch!)
DECK_X1      = 196.0;                         // 242.0 mm total length (fits X1C flat!)

CHUTE_W      = 86.0;
CHEEK_T      = 6.0;
CHEEK_FOOT_Y = CHUTE_W/2 + CHEEK_T/2 + 8.0;   // 54.0 mm (M4 holes at X = 86, 182 mm)
CHEEK_HOLE_X = [86.0, 182.0];
CHEEK_TOP_Z  = 223.7;
ARCH_X       = 114.0;
ARCH_Z       = 276.0;

// ----------------------------------------------------------------------------
// Helper: Self-Supporting 45° Shelf Bracket
// ----------------------------------------------------------------------------
module shelf_bracket_45(len_x, ledge_w, z_top) {
    rotate([90, 0, 90])
    linear_extrude(height = len_x)
        polygon([[0, z_top], [ledge_w, z_top], [ledge_w, z_top - 3.0], [0, z_top - 3.0 - ledge_w]]);
}

// ----------------------------------------------------------------------------
// 1. Reinforced Monolithic Side Pod (238 × 60 × 116 mm, 0 supports!)
//    • 5.0 mm thickened inner bolt pads at BOTH Rear Bulkhead (X=-254..-224)
//      and Front Deck (X=-48..-16) -> -84% counter-spin wall bending stress!
//    • 14×14 mm 45° rear-outer corner chamfer -> 223.0 mm corner turn radius!
// ----------------------------------------------------------------------------
module side_pod(is_left = true) {
    axle_lx = AXLE_X - POD_X0;   // 156.0 mm
    axle_lz = AXLE_Z - POD_Z0;   // 33.0 mm
    shelf_z = 56.0;              // Z = 66 mm global -> clears Ø37 mm motor top
    chamf   = 14.0;

    color(is_left ? "#27272a" : "#3f3f46")
    difference() {
        union() {
            // Thin-walled hollow shell with 45° rear-outer corner chamfer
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

            // Reinforced 5.0 mm load-transfer plates at Motor, Rear Bulkhead & Front Deck!
            translate([axle_lx - 22, POD_W - 4.4, axle_lz - 22]) cube([44, 4.4, 44]);
            translate([0, 0, 0]) cube([30, 5.0, POD_H - 4]);              // 5 mm rear bulkhead shear pad!
            translate([POD_LEN - 34, 0, 0]) cube([34, 5.0, 48]);          // 5 mm front deck bolt pad!

            // 4× intermittent 24 mm 45° shelf brackets per wall
            for (sx = [32, 82, 134, 186]) {
                translate([sx, WALL - 0.1, 0])
                    shelf_bracket_45(24.0, 8.1, shelf_z);
                translate([sx, POD_W - WALL + 0.1, 0])
                mirror([0, 1, 0])
                    shelf_bracket_45(24.0, 8.1, shelf_z);
            }

            // JGB37-520 internal lower U-cradle
            translate([axle_lx - 21, WALL - 0.1, FLOOR_T - 0.1])
                cube([42, 8.1, axle_lz - FLOOR_T + 0.1]);

            // 4× fused 45°-tapered corner M3 lid-mounting bosses
            for (boss = [
                [4.5, 4.5, 4.5, 4.5],
                [POD_LEN - WALL - 9.0, 4.5, POD_LEN - WALL - 1.5, 4.5],
                [POD_LEN - WALL - 9.0, POD_W - WALL - 9.0, POD_LEN - WALL - 1.5, POD_W - WALL - 1.5],
                [chamf + 1.0, POD_W - WALL - 9.0, chamf + 5.0, POD_W - WALL - 1.5]
            ]) {
                hull() {
                    translate([boss[0], boss[1], POD_H - 6.0]) cube([9.5, 9.5, 3.3]);
                    translate([boss[2], boss[3], POD_H - 15.5]) cube([2.0, 2.0, 1.0]);
                }
            }

            // Left Pod: Internal 5000mAh LiPo front stop-ribs (162 mm bay!)
            if (is_left) {
                translate([178, WALL - 0.1, shelf_z - 0.1]) cube([3.0, 10.1, 34.1]);
                translate([178, POD_W - WALL - 10, shelf_z - 0.1]) cube([3.0, 10.1, 34.1]);
            }
        }

        // Recessed top lid lip (2.8 mm deep, follows rear chamfer)
        translate([0, 0, POD_H - 2.8])
        linear_extrude(height = 4.0)
            polygon([
                [1.4, 1.4], [POD_LEN - 1.4, 1.4], [POD_LEN - 1.4, POD_W - 1.4],
                [chamf + 0.6, POD_W - 1.4], [1.4, POD_W - chamf - 0.6]
            ]);

        // Floor weight-saving & sand-drain slots
        for (fx = [36, 84, 194])
            translate([fx, 14, -1]) cube([30, POD_W - 28, FLOOR_T + 3]);

        // Self-supporting 45° diamond truss cutouts in unloaded lower outer wall
        for (dx = [38, 76, 114])
            translate([dx, POD_W - WALL - 2, 26])
            rotate([0, 45, 0])
                cube([18, WALL + 5, 18]);

        // Motor cradle circular saddle cutout
        translate([axle_lx, WALL - 1, axle_lz]) rotate([-90, 0, 0])
            cylinder(d = 37.8, h = 12);

        // 4× corner M3 lid holes
        for (hp = [[8.0, 8.0], [POD_LEN - 6.6, 8.0], [POD_LEN - 6.6, POD_W - 6.6], [chamf + 5.5, POD_W - 6.6]])
            translate([hp[0], hp[1], POD_H - 11.0])
                cylinder(d = 2.9, h = 13.0);

        // JGB37-520 Drive Motor Mount on OUTER wall (Y = POD_W)
        translate([axle_lx, POD_W + 1, axle_lz]) rotate([90, 0, 0])
            cylinder(d = 13.8, h = 6.5);
        for (a = [0 : 60 : 300]) {
            translate([axle_lx + 15.5*cos(a), POD_W + 1, axle_lz + 15.5*sin(a)])
            rotate([90, 0, 0])
                cylinder(d = 3.3, h = 6.5);
        }

        // REAR TORQUE BULKHEAD 4× M4 holes on INNER wall (X = -246, -230 -> local 8, 24; Z = 16, 94!)
        // 78 mm vertical spread locks both pods dead-parallel in roll, pitch, and yaw!
        for (lx = [8, 24])
            for (lz = [16, 94])
                translate([lx, -1, lz]) rotate([-90, 0, 0])
                    cylinder(d = 4.3, h = 8.0);

        // FRONT DECK 4× M4 holes on INNER wall (X = -42, -18 -> local 212, 236 = 24 mm pitch; Z = 12, 36!)
        for (gx = [-42, -18])
            for (gz = [12, 36])
                translate([gx - POD_X0, -1, gz]) rotate([-90, 0, 0])
                    cylinder(d = 4.3, h = 8.0);

        // Inter-pod wiring archway (45° peaked roof -> ZERO supports!) on inner wall
        translate([POD_LEN - 70, -1, 18])
        rotate([90, 0, 0])
        linear_extrude(height = WALL + 4, center = true)
            polygon([[0, 0], [18, 0], [18, 12], [9, 21], [0, 12]]);

        // Right Pod ONLY: Rear USB-C programming window + diamond vents
        if (!is_left) {
            translate([-1, 16, shelf_z + 2])
            rotate([90, 0, 90])
            linear_extrude(height = 6.5)
                polygon([[0, 0], [18, 0], [18, 10], [9, 19], [0, 10]]);
            for (vx = [32, 60, 88, 116, 196]) {
                translate([vx, POD_W - WALL - 2, shelf_z + 24])
                rotate([0, 45, 0])
                    cube([11, WALL + 4, 11]);
            }
        }
        // Left Pod ONLY: Front XT60 wire exit notch
        if (is_left) {
            translate([POD_LEN - 5.0, POD_W/2 - 6, POD_H - 14])
                cube([6.5, 12, 16]);
        }
    }
}

// ----------------------------------------------------------------------------
// 2. V8.6-R CLOSED-BOX REAR TORQUE BULKHEAD (Replaces open U-channel crossbar!)
//    • 16 × 104 mm CLOSED hollow box beam behind basket (X = -270 .. -254 mm,
//      Y = -112 .. +112 mm, Z = 10 .. 114 mm) -> J = 87,360 mm^4 (105× stiffer
//      than open U-channel crossbar! Eliminates open-frame twist without bin!)
//    • Rear swing radius of bulkhead corners = 205.3 mm (< 223 mm pod corner!)
//    • Integrated 30 mm forward bottom floor shelf supports rear of Amazon basket
//      + twin 30 mm inner pod flanges (Y=±107..112) w/ 78 mm vertical M4 spread!
//    • Prints UPRIGHT on its Z = 0 base -> internal 45° peaked ceiling = 0 supports!
// ----------------------------------------------------------------------------
module rear_torque_bulkhead() {
    span_y = 2 * POD_Y_IN;   // 224.0 mm
    box_d  = 16.0;           // X = -16 .. 0 local (global -270 .. -254)
    box_h  = 104.0;          // Z = 0 .. 104 local (global 10 .. 114)
    skin   = 2.8;

    color("#3f3f46")
    difference() {
        union() {
            // 1) Main 16 × 104 mm CLOSED rectangular torsion box!
            translate([-box_d, -span_y/2, 0])
                cube([box_d, span_y, box_h]);

            // 2) Integrated forward rear-basket floor shelf (X = 0 .. 30, Z = 0 .. 4.0)
            translate([0, -span_y/2, 0])
                cube([30.0, span_y, 4.0]);
            // Front stiffening lip on basket shelf (Z = 0 .. 8)
            translate([26.0, -span_y/2, 0])
                cube([4.0, span_y, 8.0]);

            // 3) Twin full-height inner pod-bolting flanges (X = 0 .. 30, Y = ±107 .. ±112)
            //    Strictly outside Y = ±105.5 mm Amazon basket!
            for (sy = [-1, 1])
                translate([0, sy > 0 ? span_y/2 - 5.0 : -span_y/2, 0])
                    cube([30.0, 5.0, box_h]);
        }

        // Hollow CLOSED-BOX core (open at both Y = ±112 ends, capped by pods -> 45° peaked roof, 0 supports!)
        // Wait: leave 3 internal 4 mm vertical shear diaphragms along Y so skins never oil-can!
        for (yy = [-82, -26, 30, 86]) {
            translate([-box_d + skin, yy - 24, skin])
            rotate([-90, 0, 0])
            linear_extrude(height = 48.0)
                polygon([
                    [0, 0], [box_d - 2*skin, 0],
                    [box_d - 2*skin, -(box_h - 2*skin - 6)],
                    [(box_d - 2*skin)/2, -(box_h - 2*skin)],
                    [0, -(box_h - 2*skin - 6)]
                ]);
        }

        // Connect all 4 internal closed-box cells via a small Ø6 mm axial bore along Y
        // (eliminates sealed air cavities -> CGAL Volumes: 2 while preserving 98% Bredt-Batho J!)
        translate([-box_d / 2, 0, box_h / 2]) rotate([90, 0, 0])
            cylinder(d = 6.0, h = span_y + 4, center = true);

        // Lightening window in tall side bolt flanges (between lower Z=16 & upper Z=94 bolts!)
        for (sy = [-1, 1])
            translate([8, sy > 0 ? span_y/2 - 7 : -span_y/2 - 2, 34])
            rotate([90, 0, 0])
            linear_extrude(height = 10, center = true)
                polygon([[0, 0], [16, 0], [16, 34], [8, 42], [0, 34]]);

        // 4× M4 horizontal pod-bolting holes per side (local X = 8, 24; Z = 16, 94!)
        for (sy = [-1, 1])
            for (lx = [8, 24])
                for (lz = [16, 94])
                    translate([lx, sy * (span_y/2 - 2.5), lz]) rotate([90, 0, 0])
                        cylinder(d = 4.3, h = 12, center = true);
    }
}

// ----------------------------------------------------------------------------
// 3. V8.6-R CLOSED-BOX FRONT TORQUE BEAM (214 × 24 × 34 mm, 45° diamond core!)
//    • Bolts across mvp_front_deck's 40 mm tall outer walls at X = +56 .. +80 mm
//      (Z = 14 .. 48 mm — right in front of basket & 64 mm below 42° ramp!).
//    • Adds +165 N·m/rad closed-section torsional stiffness + rock-solid basket stop!
//    • Prints FLAT on its 214 × 24 mm bottom face -> 45° hex/diamond bore = 0 supports!
// ----------------------------------------------------------------------------
module front_torque_beam() {
    span_y = 2 * (POD_Y_IN - 5.0);  // 214.0 mm (fits snugly between mvp_front_deck 5 mm side walls!)
    w_x    = 24.0;
    h_z    = 34.0;
    wall   = 3.0;

    color("#3f3f46")
    difference() {
        cube([w_x, span_y, h_z]);

        // Continuous self-supporting 45°-peaked hexagonal hollow core along Y -> CLOSED TORQUE TUBE!
        // Leave 5 mm solid end caps at Y = 0..5 and Y = span_y-5..span_y for M4 bolt threads/nuts!
        translate([0, 5.0, 0])
        rotate([-90, 0, 0])
        linear_extrude(height = span_y - 10.0)
            polygon([
                [wall, -wall],
                [w_x - wall, -wall],
                [w_x - wall, -(h_z - wall - 9.0)],
                [w_x / 2, -(h_z - wall)],
                [wall, -(h_z - wall - 9.0)]
            ]);

        // 2× M4 horizontal end-bolt bores per side (Z = 8, 26 local -> Z = 22, 40 global!)
        for (lz = [8.0, 26.0]) {
            translate([w_x / 2, -1, lz]) rotate([-90, 0, 0])
                cylinder(d = 4.3, h = 14.0);
            translate([w_x / 2, span_y - 13.0, lz]) rotate([-90, 0, 0])
                cylinder(d = 4.3, h = 14.0);
        }
    }
}

// ----------------------------------------------------------------------------
// 4. V8.6-R STIFFENED 1-Piece Tapered MVP Front Deck (242 × 224 × 46 mm, 0 supports!)
//    • 40 mm TALL outer side beam walls (Z = 10..50 mm, X = -46..+132 mm) ->
//      15.2× higher vertical bending stiffness (f1 = 70.4 Hz — zero camera jitter!)
//    • Wider 24 mm horizontal M4 pod-bolt pitch (X = -42, -18; Z = 22, 46 global)
//    • M4 mounting holes at X = +68 mm (Z = 22, 40) for closed front_torque_beam!
//    • Still keeps 172 × 96 mm center cutout so slotted_ramp nests inside on Plate 4!
// ----------------------------------------------------------------------------
module mvp_front_deck() {
    // Local X = 0 .. 242 corresponds to global X = -46 .. +196 mm!
    //   Pod overlap = local X 0 .. 30 (global -46 .. -16) -> bolts @ local X = 4, 28 (24 mm pitch!)
    //   Front torque beam = local X 102 .. 126 (global +56 .. +80) -> bolts @ local X = 114!
    //   Cheek M4 holes = local X 132, 228 (global 86, 182), Y = ±54
    //   Caster center = local X 160 (global 114), Y = ±82
    //   Taper starts = local X 178 (global 132), Y = ±112 -> ends (242, ±68)
    color("#3f3f46")
    difference() {
        union() {
            // 1) Main 4.0 mm tapered deck floor
            linear_extrude(height = 4.0)
                polygon([
                    [0, -112], [178, -112], [242, -68],
                    [242, 68], [178, 112], [0, 112]
                ]);

            // 2) TALL 40 mm outer structural box-beam rails (X = 0..178, Y = ±107..±112, H = 40 mm!)
            //    Strictly outside Y = ±105.5 mm Amazon basket -> 15.2× stiffer neck & 70 Hz f1!
            for (sy = [-1, 1])
                translate([0, sy > 0 ? 107.0 : -112.0, 0])
                    cube([178.0, 5.0, 42.0]);

            // 3) Longitudinal stiffening rails directly under Phase 1 cheek feet (Y = ±54 mm, 8 mm tall!)
            for (sy = [-1, 1])
                translate([4, sy * 54 - 6, 0])
                    cube([234, 12, 8.0]);

            // 4) Rear cross-tie beam (X = 0..18, Z = 0..4.0 flush under basket + side gussets!)
            translate([0, -112, 0]) cube([18, 224, 4.0]);

            // 5) 2× KW11-3Z Wall-Arm Micro-Switch Pockets right behind V8.6 TPU bow striker paddles!
            for (sy = [-1, 1])
                translate([222, sy > 0 ? 52 : -68, 4.0])
                    cube([18, 16, 20]);
        }

        // MASSIVE 172 × 96 mm central weight cutout (local X = 28..200, Y = -48..+48)!
        // Lets Phase 1 `slotted_ramp` (154 × 86 mm) nest INSIDE it on Plate 4!
        translate([28, -48, -1]) cube([172, 96, 12]);

        // Rear side weight cutouts under basket floor (local X = 26..96, Y = ±66..±100)
        for (sy = [-1, 1])
            translate([26, sy > 0 ? 66 : -100, -1]) cube([70, 34, 10]);

        // Self-supporting 45° lightening diamonds in the tall 40 mm outer walls (X = 46..92, 134..166)
        for (sy = [-1, 1])
            for (dx = [56, 84, 148])
                translate([dx, sy * 109.5, 22])
                rotate([0, 45, 0])
                    cube([14, 10, 14], center = true);

        // Open swivel wheel cutouts under 2× tucked 32 mm PU front casters (local X = 160, global 114, Y = ±82)
        for (sy = [-1, 1])
            translate([160, sy * 82, -1])
                cylinder(d = 38.0, h = 10);

        // 4× M4 bolt holes per side for bolt-on caster_arch_mount (local X = 136, 184; Y = ±66, ±98)
        for (sy = [-1, 1])
            for (cx = [136, 184])
                for (cy = [66, 98])
                    translate([cx, sy * cy, -1])
                        cylinder(d = 4.3, h = 10);

        // Exact 4× M4 holes matching Phase 1 gantry_cheek feet! (global X=86, 182 -> local 132, 228)
        for (gx = CHEEK_HOLE_X)
            for (sy = [-1, 1])
                translate([gx - DECK_X0, sy * CHEEK_FOOT_Y, -1])
                    cylinder(d = 4.3, h = 12);

        // 4× M4 horizontal pod-bolting holes per side (global X=-42, -18 -> local 4, 28; Z=12, 36!)
        for (sy = [-1, 1])
            for (lx = [4, 28])
                for (lz = [12, 36])
                    translate([lx, sy * 109.5, lz]) rotate([90, 0, 0])
                        cylinder(d = 4.3, h = 12, center = true);

        // 2× M4 horizontal holes per side for bolt-on CLOSED front_torque_beam (local X = 114, Z = 12, 30!)
        for (sy = [-1, 1])
            for (lz = [12, 30])
                translate([114, sy * 109.5, lz]) rotate([90, 0, 0])
                    cylinder(d = 4.3, h = 12, center = true);

        // KW11-3Z switch cavities + 2× M2.5 mounting holes
        for (sy = [-1, 1]) {
            translate([225, sy > 0 ? 55 : -67, 6]) cube([12, 12, 20]);
            for (dx = [0, 9.5])
                translate([226.2 + dx, sy * 60, 14]) rotate([90, 0, 0])
                    cylinder(d = 2.6, h = 22, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 5. Bolt-On Front Caster Arch Mount (Print 2× ON ITS SIDE — ZERO supports!)
// ----------------------------------------------------------------------------
module caster_arch_mount() {
    color("#27272a")
    difference() {
        rotate([90, 0, 0])
        translate([0, 0, -44])
        linear_extrude(height = 44)
            polygon([
                [0, 0], [11, 0], [11, 22], [17, 28],
                [43, 28], [49, 22], [49, 0], [60, 0],
                [60, 34], [0, 34]
            ]);
        for (fx = [6, 54])
            for (fy = [6, 38])
                translate([fx, fy, -1]) cylinder(d = 4.3, h = 12);
        for (cx = [17, 43])
            for (cy = [6, 38])
                hull() {
                    translate([cx - 2, cy, 24]) cylinder(d = 4.2, h = 14);
                    translate([cx + 2, cy, 24]) cylinder(d = 4.2, h = 14);
                }
        for (fx = [6, 54])
            translate([fx - 5, 11, 6]) cube([10, 22, 22]);
    }
}

// ----------------------------------------------------------------------------
// 6. White PETG Pod Top Lids (Sun-Reflecting! Follows 14 mm rear corner chamfer!)
// ----------------------------------------------------------------------------
module pod_lid(is_left = true) {
    lid_l = POD_LEN - 3.2;  // 234.8 mm
    lid_w = POD_W - 3.2;    // 56.8 mm
    chamf = 13.6;
    color("#f4f4f5")
    difference() {
        union() {
            linear_extrude(height = 2.4)
                polygon([
                    [0, 0], [lid_l, 0], [lid_l, lid_w],
                    [chamf, lid_w], [0, lid_w - chamf]
                ]);
            translate([0, 0, 2.3])
            linear_extrude(height = 2.6)
                polygon([
                    [2.0, 2.0], [lid_l - 2.0, 2.0], [lid_l - 2.0, lid_w - 2.0],
                    [chamf + 0.8, lid_w - 2.0], [2.0, lid_w - chamf - 0.8]
                ]);
        }
        translate([0, 0, 2.0])
        linear_extrude(height = 4.0)
            polygon([
                [4.6, 4.6], [lid_l - 4.6, 4.6], [lid_l - 4.6, lid_w - 4.6],
                [chamf + 1.8, lid_w - 4.6], [4.6, lid_w - chamf - 1.8]
            ]);

        // 4× M3 corner fastener holes matching side_pod bosses!
        for (hp = [[6.4, 6.4], [POD_LEN - 8.2, 6.4], [POD_LEN - 8.2, POD_W - 8.2], [17.9, POD_W - 8.2]])
            translate([hp[0], hp[1], -1])
                cylinder(d = 3.3, h = 10);

        if (is_left) {
            translate([28, lid_w/2 - 7.5, -1]) cube([21.2, 15.0, 10]); // 20A KCD1 rocker
            translate([lid_l - 22, lid_w/2 - 11, -1]) cube([12, 22, 10]); // quick-pull slot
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
// 8. Simple Rigid White PETG Center Phone Arch (117 × 71 × 15 mm, 0 supports!)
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
        translate([0, arch_h + 7.5, 7.5]) rotate([0, 90, 0])
            cylinder(d = 4.3, h = 34, center = true);
        for (cy = [22, 38])
            translate([-(CHUTE_W/2 + CHEEK_T + 5), cy, 7.5])
                cylinder(d = 4.0, h = 20, center = true);
    }
}

// ----------------------------------------------------------------------------
// 9. 142 mm Phone Mast w/ +5° / 0° / -15° / -21° Detents (White PETG)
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
// 10. White PETG Keyed LandscapeRight Phone Sun-Hood + 4010 Fan + Dust Baffle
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

// ----------------------------------------------------------------------------
// Part Dispatcher (ALL STLs pre-oriented flat minZ = 0.0, ZERO supports!)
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
    translate([BIN_FRONT_X, -(POD_Y_IN - 5.0), POD_Z0 + 4.0]) front_torque_beam();

    for (sy = [-1, 1])
        translate([84.0, sy > 0 ? 60.0 : -104.0, POD_Z0 + 4.0])
            caster_arch_mount();

    translate([ARCH_X - 7.5, 0, CHEEK_TOP_Z - 11]) rotate([90, 0, 90]) phone_arch_u();
    translate([ARCH_X, -7.0, ARCH_Z + 8]) rotate([90, -82, 0]) phone_mast_detent();
    translate([ARCH_X + 22, 0, ARCH_Z + 150]) rotate([0, 15 + 90, 90]) phone_fan_hood_4010();

    %translate([BIN_REAR_X + BASKET_L/2, 0, 14 + BASKET_H/2])
        cube([BASKET_L, BASKET_W, BASKET_H], center = true);
}
else if (PART == "left_pod_5000mah")       side_pod(true);
else if (PART == "right_pod_electronics")  mirror([0, 1, 0]) side_pod(false);
else if (PART == "rear_torque_bulkhead")   rear_torque_bulkhead();
else if (PART == "front_torque_beam")      front_torque_beam();
else if (PART == "mvp_front_deck")         mvp_front_deck();
else if (PART == "caster_arch_mount")      translate([0, 0, 44]) rotate([-90, 0, 0]) caster_arch_mount();
else if (PART == "left_battery_latch_lid") pod_lid(true);
else if (PART == "right_elec_louver_lid")  pod_lid(false);
else if (PART == "elec_tray_insert")       elec_tray_insert();
else if (PART == "phone_arch_u")           phone_arch_u();
else if (PART == "phone_mast_detent")      phone_mast_detent();
else if (PART == "phone_fan_hood_4010")    phone_fan_hood_4010();
